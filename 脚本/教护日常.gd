extends Node3D
## 日常业务与玩家正式试工互斥。实物册由同一人/玩家带到收件人；不评价医学读数，不改变健康存档。
const Course := preload("res://脚本/小学课程.gd")
const Art := preload("res://脚本/教护陈设.gd")
const Carry := preload("res://脚本/手上动作/搬.gd")
const Spot := preload("res://脚本/人生互动.gd")
const CELL := .25
var unit
var player: Player
var care := false
var worker: Node3D
var visitor: Node3D
var packet: Node3D
var carry
var pickup: StaticBody3D
var delivery: StaticBody3D
var packet_label: Label3D
var state_label: Label3D
var phase := "进场"
var timer := 0.0
var total := 0
var day_key := -1
var helped := 0
var returned := 0
var active_pupil := -1
var exercise: Array = []
var exercise_checked := false
var recipient := Vector3.ZERO
var source := Vector3.ZERO
var door := Vector3.ZERO
var visitor_goal := Vector3.ZERO
var visitor_door := Vector3.ZERO
var worker_target := Vector3.ZERO
var worker_path: Array[Vector3] = []
var visitor_path: Array[Vector3] = []
var animation := 0.0
var player_help := false
var initialized := false
var suspended := false
var route_attempts := 0
var route_stops := 0
var _space: PhysicsDirectSpaceState3D
var _shape := CapsuleShape3D.new()
var _bounds := Rect2()
var _cells := {}
var _seen := {}
var _queue: Array[Vector2i] = []
var _start_cell := Vector2i.ZERO

func setup(owner) -> void:
	unit=owner
	player=unit.player
	care=unit.care
	name="日常交接"
	unit.add_child(self)
	worker=unit._person(true,"护理助理" if care else "教学助理",32,56873)
	worker.name="日常值班人员"
	worker.position=Vector3(-.45,0,-1.45) if care else Vector3(-3.85,0,-.43)
	worker.hide()
	if care:
		visitor=unit._person(false,"会计",36,56874)
		visitor.name="日常登记来访者"
		visitor.hide()
	var s:=Shaper.quick()
	Art.notebook(s,Color("739eab") if care else Color("c8aa6d"),"来访登记" if care else "练习册")
	packet=s.build("同一份日常交接册")
	add_child(packet)
	packet_label=unit._word("来访登记" if care else "练习册",Vector3(0,.044,0),.055,Color("304c59"),0,packet)
	packet_label.rotation.x=-PI/2
	packet.hide()
	carry=Carry.new()
	add_child(carry)
	carry.player=player
	carry.build()
	carry.hold=Vector3(0,-.56,.52)
	carry.grip=.09
	pickup=Spot.make(self,Vector3.ZERO,Vector3(.30,.18,.30),"",take_packet)
	pickup.words=func() -> String: return "帮忙带这份登记册" if care else "帮忙送这本练习册"
	delivery=Spot.make(self,Vector3.ZERO,Vector3(.30,.18,.30),"",hand_packet)
	delivery.words=func() -> String: return "交给来访者登记处" if care else "交给等候的学生"
	state_label=unit._word("",Vector3(2.64,2.30,-6.15) if care else Vector3(-4.77,2.15,-5.35),.067,Color("395f65"),-PI/2 if care else PI/2)
	state_label.name="日常交接进度"
	state_label.hide()
	_shape.radius=.20
	_shape.height=1.55
	_bounds=Rect2(Vector2(-2.5,-9.5),Vector2(5.0,8.2)) if care else Rect2(Vector2(-4.6,-10.3),Vector2(9.2,10.0))
	door=Vector3(-.45,0,-1.45) if care else Vector3(-3.85,0,-.43)
	# 纸册是额外真实物件，原六步备课/体检卡片仍归职业任务管理。
	source=unit.objects["体检记录" if care else "备课册"].position
	if care:
		visitor_door=Vector3(.45,0,-1.45)
		# 前右墙两个小登记托架，不占原体检设备、药品、患者治疗椅及柜台。
		var shelf:=Shaper.quick()
		for z:float in [-4.1,-2.45]:
			shelf.solid_box(2.22,.88,z-.24,2.77,.95,z+.24,Shaper.METAL,Color("6d9a9e"))
			shelf.box(2.70,.69,z-.20,2.77,.88,z+.20,Shaper.METAL,Color("68818b"))
		add_child(shelf.build("文书交接托架"))
		unit._word("待交登记册",Vector3(2.71,1.28,-4.1),.075,Color("355e60"),-PI/2)
		unit._word("来访文书交接",Vector3(2.71,1.28,-2.45),.075,Color("355e60"),-PI/2)
		source=Vector3(2.49,.95,-4.1)
	else: source+=Vector3(.04,0,-.29)
	pickup.position=source
	_controls(false,false)
	player.life.restored.connect(reset)

func _controls(get_: bool, give_: bool) -> void:
	pickup.collision_layer=2 if get_ else 0
	delivery.collision_layer=2 if give_ else 0

func _clear(at: Vector3) -> bool:
	var q:=PhysicsShapeQueryParameters3D.new()
	q.shape=_shape
	q.transform=Transform3D(Basis.IDENTITY,unit.to_global(at+Vector3.UP*.84))
	q.collision_mask=1
	q.exclude=[player.get_rid()]
	return _space.intersect_shape(q,1).is_empty()

func _pos(c: Vector2i) -> Vector3:
	var p:=_bounds.position+Vector2(c)*CELL
	return Vector3(p.x,.025,p.y)

func _cell(p: Vector3) -> Vector2i:
	return Vector2i(((Vector2(p.x,p.z)-_bounds.position)/CELL).round())

func _open(c: Vector2i) -> bool:
	if c.x<0 or c.y<0 or c.x>floori(_bounds.size.x/CELL) or c.y>floori(_bounds.size.y/CELL): return false
	if not _cells.has(c): _cells[c]=_clear(_pos(c))
	return _cells[c]

## 班室真实胶囊碰撞寻路，最近可走点必须离交接家具不远。无路则等待，不瞬移完成。
func plan(from: Vector3,to: Vector3,reach:=1.50) -> Array[Vector3]:
	route_attempts+=1
	_space=player.get_world_3d().direct_space_state
	_cells.clear()
	_seen.clear()
	_queue.clear()
	var hint:=_cell(from)
	var best:=INF
	var found:=false
	for x in range(-3,4):
		for y in range(-3,4):
			var c:=hint+Vector2i(x,y)
			if not _open(c): continue
			var gap:=_pos(c).distance_to(from)
			if gap<best and gap<.64:
				best=gap;_start_cell=c;found=true
	if not found: route_stops+=1;return []
	_queue.append(_start_cell)
	_seen[_start_cell]=_start_cell
	var i:=0
	var end:=_start_cell
	var gap_best:=INF
	while i<_queue.size():
		var c:=_queue[i];i+=1
		var at:=_pos(c)
		var d:=Vector2(at.x-to.x,at.z-to.z).length()
		if d<gap_best:
			gap_best=d;end=c
		if d<.38: break
		for delta in [Vector2i.RIGHT,Vector2i.LEFT,Vector2i.UP,Vector2i.DOWN]:
			var n:Vector2i=c+delta
			if _seen.has(n) or not _open(n) or not _clear(at.lerp(_pos(n),.5)): continue
			_seen[n]=c
			_queue.append(n)
	if gap_best>reach:
		route_stops+=1
		return []
	var path:Array[Vector3]=[_pos(end)]
	while end!=_start_cell:
		end=_seen[end];path.push_front(_pos(end))
	return path

func _near(a: Vector3,b: Vector3,r:=1.7) -> bool:
	return unit.to_global(a).distance_to(unit.to_global(b))<r

func _path_to(actor:Node3D,goal:Vector3,reach:=1.50) -> Array[Vector3]:
	return plan(actor.position,goal,reach)

func _walk(actor: Node3D,path: Array[Vector3],dt:float) -> bool:
	if path.is_empty(): return true
	var target:=path[0]
	var d:=target-actor.position
	d.y=0
	if d.length()<.055:
		path.pop_front()
		return path.is_empty()
	var step:=d.normalized()*minf(d.length(),dt*1.15)
	var at:=actor.position+step
	var to_player:Vector3=unit.to_local(player.global_position)
	if at.distance_to(to_player)<.62 and at.distance_to(to_player)<actor.position.distance_to(to_player): return false
	# 路径生成后门口出现实物障碍，也停下重新验证，避免穿墙。
	if not _clear(at): return false
	actor.position=at
	actor.position.y=.025
	animation+=dt*5.5
	actor.pose(atan2(-step.x,-step.z),0,animation,false,false,false,false,false,Vector3(0,0,-1.15))
	return false

func _choose() -> void:
	active_pupil=-1 if care else total%unit.pupils.size()
	exercise_checked=false
	if not care:
		exercise=Course.lesson("数学",1,17+total*13+posmod(day_key,31))
		fact_paper()
	if care:
		# 模拟登记移交：不触碰原体检仪器、不给诊疗建议。
		recipient=Vector3(2.49,.95,-2.45)
		visitor_goal=Vector3(1.4,0,-1.95)
	else:
		recipient=unit.objects["作业%d"%active_pupil].position+Vector3(.10,.035,.18)
	delivery.position=recipient
	packet.position=source
	packet.rotation=Vector3.ZERO
	packet.show()
	packet_label.text=("登记" if care else "练习")+" %02d"%(total+1)
	worker_path=_path_to(worker,source)
	if worker_path.is_empty(): phase="等待通路";timer=0;return
	phase="取册"
	timer=0.0
	if care:
		visitor.position=visitor_door
		visitor.show()
		visitor_path=_path_to(visitor,visitor_goal,.8)
		if visitor_path.is_empty(): phase="等待通路";timer=0.0

func fact_paper() -> void:
	if care or active_pupil<0 or exercise.is_empty() or unit.post.piece: return
	unit.facts[active_pupil].text=str(exercise[2] if exercise_checked else exercise[3])+(" ✓" if exercise_checked else " ?")
	if unit.board: unit.board.text=str(exercise[0])+"\n"+str(exercise[1])

func _start() -> void:
	_space=player.get_world_3d().direct_space_state
	worker.position=door
	worker.show()
	state_label.show()
	initialized=true
	_choose()

func _hold() -> void:
	packet.global_transform=worker.global_transform*Transform3D(Basis.IDENTITY,Vector3(0,.91,-.47))
	for i in 2: worker.reach(i,Vector3((i*2-1)*.10,1.06,-.49))

func picking() -> bool: return phase=="待取册" and not suspended
func should_raise(i:int) -> bool: return not care and not suspended and i==active_pupil and phase in ["待取册","送册"]
func should_receive(i:int) -> bool: return not care and not suspended and i==active_pupil and phase=="交流"

func take_packet() -> void:
	if not picking() or unit.post.piece or is_instance_valid(player.spare) or player.held or player.riding or player.flying or not _near(unit.to_local(player.global_position),source,2.6): return
	player_help=true
	phase="玩家送册"
	carry.take(packet,func():return "E退回日常交接册",return_packet,return_packet,player.stride)
	_controls(false,true)

func _release_hand() -> void:
	if carry.thing==packet:
		if player.spare==carry:
			var speed:float=player.stride
			carry.free_hands()
			player.stride=speed
		else: carry.thing=null

func return_packet() -> void:
	if phase!="玩家送册": return
	_release_hand()
	returned+=1
	player_help=false
	packet.position=source;packet.rotation=Vector3.ZERO
	phase="待取册";timer=0
	_controls(true,false)

func hand_packet() -> void:
	if phase!="玩家送册" or player.spare!=carry or not _near(unit.to_local(player.global_position),recipient,2.4): return
	_release_hand()
	if care and not visitor_path.is_empty():
		# 访客还没实际走到接收点，交接册留在收发处等他。
		phase="等访客"
	else: phase="交流"
	packet.position=recipient;packet.rotation=Vector3.ZERO
	timer=0
	_controls(false,false)

func suspend(hide_actors:=false) -> void:
	if suspended:
		if hide_actors:
			worker.hide()
			if visitor: visitor.hide()
		return
	if phase=="玩家送册": return_packet()
	suspended=true
	_controls(false,false)
	packet.hide();state_label.hide()
	if hide_actors:
		worker.hide()
		if visitor: visitor.hide()

func reset() -> void:
	_release_hand()
	_controls(false,false)
	initialized=false
	suspended=false
	phase="进场";timer=0
	total=0;helped=0;returned=0;day_key=-1
	player_help=false
	packet.hide();worker.hide();state_label.hide()
	if visitor: visitor.hide()

func update(dt:float,on:bool) -> void:
	if not on or not unit.boss_in() or unit.post.piece:
		suspend(not on or not unit.boss_in());return
	if suspended:
		suspended=false
		# 真实玩家任务退出后，原日常材料和同行者从停下的位置继续。
		if initialized:
			worker.show();packet.show();state_label.show()
			fact_paper()
			if visitor and phase!="完成": visitor.show()
	if day_key!=unit.world.day_night.date:
		reset()
		day_key=unit.world.day_night.date
	if not initialized:
		_start();return
	timer+=dt
	if care and visitor_path and phase not in ["离场","完成","等待通路","回桌"]: _walk(visitor,visitor_path,dt)
	match phase:
		"等待通路":
			if timer>=4: _choose()
		"取册":
			if _walk(worker,worker_path,dt): phase="待取册";timer=0;_controls(true,false)
		"待取册":
			if timer>=4:
				worker_path=_path_to(worker,recipient)
				if worker_path.is_empty(): phase="等待通路";timer=0;_controls(false,false);return
				phase="送册";timer=0;_controls(false,false);_hold()
		"送册":
			if _walk(worker,worker_path,dt):
				packet.position=recipient;packet.rotation=Vector3.ZERO
				phase="等访客" if care and not visitor_path.is_empty() else "交流";timer=0
			else: _hold()
		"玩家送册":
			if player.spare!=carry or not _near(unit.to_local(player.global_position),door,22): return_packet()
		"等访客":
			if visitor_path.is_empty(): phase="交流";timer=0
		"交流":
			if care and visitor:
				visitor.pose(atan2(-(recipient.x-visitor.position.x),-(recipient.z-visitor.position.z)),0,0,false,false)
				visitor.reach(1,Vector3(.15,1.1,-.45))
			if timer>=2.5:
				# 玩家/同事只核对游戏文书的交接，不出医学结论。
				packet_label.text="已登记" if care else "已订正"
				exercise_checked=true
				fact_paper()
				worker_path=_path_to(worker,recipient)
				if worker_path.is_empty(): phase="等待通路";timer=0;return
				phase="收回";timer=0
		"收回":
			if _walk(worker,worker_path,dt):
				worker_path=_path_to(worker,source)
				if worker_path.is_empty(): phase="等待通路";timer=0;return
				phase="回桌";timer=0
				if care:
					visitor_path=_path_to(visitor,visitor_door,.7)
					if visitor_path.is_empty(): phase="等待通路";timer=0
		"回桌":
			var a:=_walk(worker,worker_path,dt)
			_hold()
			if care and visitor_path: _walk(visitor,visitor_path,dt)
			if a and (not care or visitor_path.is_empty()):
				packet.position=source;packet.rotation=Vector3.ZERO
				total+=1
				if player_help: helped+=1
				player_help=false
				phase="完成";timer=0
				if visitor: visitor.hide() # 已实际回到原门口；下轮同一角色再入场。
		"完成":
			if timer>=5: _choose()
	_controls(phase=="待取册",phase=="玩家送册")
	state_label.text=("来访文书" if care else "课堂练习")+" · "+phase+"\n今日交接 %d  协作 %d"%[total,helped]
