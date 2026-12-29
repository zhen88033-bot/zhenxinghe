extends Node3D
## 原 city.items 是唯一所有权账；实体拿起只是预览，放置成功才改原位置/旋转。
const Carry:=preload("res://脚本/搬货.gd")
const SIZE:={"茶几":Vector3(.96,.47,.44),"矮凳":Vector3(.44,.47,.44),"地毯":Vector3(1.4,.025,.94),"落地灯":Vector3(.45,1.62,.45),"盆栽":Vector3(.48,.90,.48),"纸鸢摆件":Vector3(.68,1.22,.34)}
# 以场景「家」节点为原点，保护真实门洞和至少约0.7m的主通行路径。
const ROOMS:=[Rect2(.04,.04,2.82,3.27),Rect2(3.06,.04,3.07,3.27),Rect2(6.21,2.04,3.05,1.27),Rect2(8.28,.04,3.22,1.80),Rect2(9.46,1.90,2.04,.81)]
const ROUTE:=[Rect2(2.20,2.40,1.25,.85),Rect2(3.02,2.64,5.36,.70),Rect2(7.02,2.00,1.31,1.42),Rect2(8.34,1.65,.86,1.00),Rect2(3.46,.0,.75,2.64)]
# 床、柜、桌等既有固定物件；额外由实际墙体/碰撞形状检查补齐。
const FIXED:=[Rect2(0,0,2.28,1.98),Rect2(2.32,0,.58,2.00),Rect2(4.14,.20,2.00,1.84),Rect2(8.34,2.95,.96,.40)]
var home:Node3D
var city
var player:Player
var base:Node3D
var index:=-1
var source:Array=[]
var unit:Node3D
var ghost:Node3D
var marker:MeshInstance3D
var mat:StandardMaterial3D
var candidate:=Vector3.ZERO
var yaw:=0
var reason:="未选择"
var at_floor:=false
var _preview_t:=0.0
var old_layer:=2

func setup(h:Node3D,c)->void:
	home=h;city=c;player=c.world.player;base=h.get_node("家")
	name="实体家具布置"
	home.add_child(self)

func active()->bool:return index>=0
func available()->bool:
	return is_instance_valid(player) and city.housed() and city.world.in_city and home.at_home(player.global_position) and not player.baby and not player.held and not player.riding and not player.flying and not player.locked

func floor_y()->float:return base.position.y+.008
func footprint(what:String,at:Vector3,turn:int)->Rect2:
	var s:Vector3=SIZE[what]
	var w:=Vector2(s.x,s.z) if turn%2==0 else Vector2(s.z,s.x)
	var p:=Vector2(at.x-base.position.x,at.z-base.position.z)
	return Rect2(p-w*.5,w)

func geometry_reason(what:String,at:Vector3,turn:int,skip:=-1)->String:
	if not SIZE.has(what) or not at.is_finite() or absf(at.y-floor_y())>.06:return "只能放在本层地面"
	var rect:=footprint(what,at,turn)
	if not ROOMS.any(func(r):return r.encloses(rect.grow(.025))):return "超出房间或跨越墙体"
	for r:Rect2 in FIXED:
		if r.intersects(rect.grow(.025)):return "别压住床或固定家具"
	if what!="地毯":
		for r:Rect2 in ROUTE:
			if r.intersects(rect.grow(.025)):return "留出门口和日常通道"
	for i in city.a.items.size():
		if i==skip:continue
		var other:Array=city.a.items[i]
		if footprint(other[0],other[1],other[2]).intersects(rect.grow(.025)):return "与另一件家具有重叠"
	return ""

func placement_reason(what:String,at:Vector3,turn:int,skip:=-1,check_feet:=true)->String:
	var why:=geometry_reason(what,at,turn,skip)
	if why!="":return why
	if check_feet and what!="地毯":
		var local:=home.to_local(player.global_position)
		if footprint(what,at,turn).grow(.24).has_point(Vector2(local.x-base.position.x,local.z-base.position.z)):return "请先往旁边退一步"
	var s:Vector3=SIZE[what]
	var shape:=BoxShape3D.new()
	shape.size=Vector3(s.x+.04,maxf(.22,s.y-.04),s.z+.04)
	var q:=PhysicsShapeQueryParameters3D.new()
	q.shape=shape
	q.transform=Transform3D(home.global_basis*Basis(Vector3.UP,turn*PI*.5),home.to_global(at+Vector3.UP*(shape.size.y*.5+.07)))
	q.collision_mask=1
	var excluded:Array[RID]=[player.get_rid()]
	if skip>=0 and skip<city.decor.get_child_count():
		var node:Node3D=city.decor.get_child(skip)
		var body=node.get_node_or_null("家具交互")
		if body is CollisionObject3D:excluded.append(body.get_rid())
	q.exclude=excluded
	if not get_world_3d().direct_space_state.intersect_shape(q,8).is_empty():return "这里有墙、门或固定物件"
	return ""

func refresh()->void:
	cancel()
	if not city.housed():return
	for i in mini(city.a.items.size(),city.decor.get_child_count()):
		var item:Array=city.a.items[i];var node:Node3D=city.decor.get_child(i)
		var s:Vector3=SIZE[item[0]]
		var h:=Carry.handle(node,Vector3.ZERO,Vector3(s.x,maxf(.08,s.y),s.z),_words.bind(i),begin.bind(i))
		h.name="家具交互"
		# 原老档可能把家具摆在墙和通道里；保留所有权，坏位置只给可搬走的交互层，不堵路。
		if item[0]!="地毯" and placement_reason(item[0],item[1],item[2],i,false)=="":h.collision_layer=3

func _words(i:int)->String:
	if not available() or active() or is_instance_valid(player.spare) or i<0 or i>=city.a.items.size():return ""
	return "拿起"+city.a.items[i][0]+"，重新摆放"

func begin(i:int)->bool:
	if _words(i)=="" or i>=city.decor.get_child_count():return false
	unit=city.decor.get_child(i)
	if unit.global_position.distance_to(player.global_position)>2.8:return false
	index=i;source=city.a.items[i].duplicate(true);yaw=source[2];candidate=source[1];at_floor=false
	ghost=Node3D.new();add_child(ghost)
	for ch in unit.get_children():
		if ch is MeshInstance3D:
			var part:MeshInstance3D=ch.duplicate()
			ghost.add_child(part)
	unit.hide()
	old_layer=unit.get_node("家具交互").collision_layer
	unit.get_node("家具交互").set_deferred("collision_layer",0)
	mat=StandardMaterial3D.new();mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.albedo_color=Color(.9,.2,.2,.42)
	marker=MeshInstance3D.new()
	var mesh:=BoxMesh.new();var s:Vector3=SIZE[source[0]];mesh.size=Vector3(s.x,.025,s.z)
	marker.mesh=mesh;marker.material_override=mat;ghost.add_child(marker)
	marker.position.y=.03
	player.spare=self
	_set_preview(candidate)
	city.world.notice.emit("对准地面移动预览，R旋转，E放下，Q取消")
	return true

func _set_preview(p:Vector3)->void:
	candidate=p;candidate.y=floor_y()
	ghost.position=candidate;ghost.rotation.y=yaw*PI*.5
	reason=placement_reason(source[0],candidate,yaw,index) if at_floor else "请看向地面"
	mat.albedo_color=Color(.16,.85,.36,.44) if reason=="" else Color(.95,.22,.14,.53)

func _aim_floor()->void:
	var from:=player.cam.global_position
	var dir:Vector3=-player.cam.global_basis.z
	var plane:=home.to_global(Vector3(0,floor_y(),0)).y
	at_floor=dir.y<-.05
	if not at_floor:
		reason="请看向地面";ghost.hide();return
	var dist:float=(plane-from.y)/dir.y
	if dist<=0 or dist>6.0:
		at_floor=false;reason="请靠近地面放置点";ghost.hide();return
	var p:=home.to_local(from+dir*dist)
	var v:=home.to_local(player.global_position)-p
	if Vector2(v.x,v.z).length()>2.5:
		at_floor=false;reason="请靠近地面放置点";ghost.hide();return
	# 准星不能穿墙取得另一房间的落点。
	var query:=PhysicsRayQueryParameters3D.create(from,home.to_global(p+Vector3.UP*.06),1,[player.get_rid()])
	var body=unit.get_node_or_null("家具交互")
	if body is CollisionObject3D:query.exclude=[player.get_rid(),body.get_rid()]
	if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		at_floor=false;reason="请看向可达地面";ghost.hide();return
	ghost.show()
	p.x=snappedf(p.x,.05);p.z=snappedf(p.z,.05)
	_set_preview(p)

func _physics_process(dt:float)->void:
	if not active():return
	if not available() or player.spare!=self or not is_instance_valid(unit) or index>=city.a.items.size() or city.a.items[index]!=source:cancel();return
	_preview_t-=dt
	if _preview_t<=0:_preview_t=.07;_aim_floor()

func over(d:Node3D)->bool:return active() and not d is Door
func prompt()->String:
	return ("E 放下" if reason=="" else reason)+"　R旋转　Q取消" if active() else ""
func use()->void:
	if not active():return
	_aim_floor()
	commit_preview()
func rotate_preview()->void:
	if not active():return
	yaw=(yaw+1)%4;_set_preview(candidate)
func _input(e:InputEvent)->void:
	if not active() or not available():return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode==KEY_R:rotate_preview();get_viewport().set_input_as_handled()
		elif e.physical_keycode in [KEY_Q,KEY_ESCAPE]:cancel();get_viewport().set_input_as_handled()
func commit_preview()->bool:
	if not active() or not available() or not at_floor or index>=city.a.items.size() or city.a.items[index]!=source:return false
	reason=placement_reason(source[0],candidate,yaw,index)
	if reason!="":city.world.notice.emit(reason);return false
	var item:Array=city.a.items[index]
	item[1]=candidate;item[2]=yaw
	cancel()
	city.sync()
	return true
func cancel()->void:
	if index<0:return
	if is_instance_valid(unit):
		unit.show()
		var h=unit.get_node_or_null("家具交互")
		if h:h.set_deferred("collision_layer",old_layer)
	if is_instance_valid(ghost):ghost.queue_free()
	if is_instance_valid(player) and player.spare==self:player.spare=null
	index=-1;source=[];unit=null;ghost=null;marker=null;at_floor=false

# 手机只购买。不允许旧的“移/转”跳过同一实体预览与审核。
func purchase_point(what:String)->Vector3:
	if not available() or active() or not SIZE.has(what) or city.a.items.size()>=40:return Vector3.INF
	var at:=home.to_local(player.global_position);at.y=floor_y()
	# 最靠近玩家的空地，购买成功后真实送达；没有合法位置就不扣钱。
	var candidates:Array[Vector3]=[]
	for x in range(-10,11):
		for z in range(-10,11):
			candidates.append(at+Vector3(x*.15,0,z*.15))
	candidates.sort_custom(func(a,b):return a.distance_squared_to(at)<b.distance_squared_to(at))
	for p in candidates:
		if placement_reason(what,p,0)=="":return p
	return Vector3.INF
