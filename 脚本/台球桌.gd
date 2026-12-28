extends Node3D
## 七球自由练习。桌面内二维等质量球连续细分步进；实体模型跟随球坐标。
## 不使用随机进球、奖励赌金或锁定玩家。所有数据只属于本次练习。
const Spot:=preload("res://脚本/人生互动.gd")
const R:=.036
const HALF:=Vector2(.66,1.30)
const P_HIT:=.090
const TABLE_Y:=.84
const COLORS:=["f4f0de","e9b928","245bc7","d84140","6d3ca0","e87d26","31915d","191b20"]
const HOLES:=[Vector2(-.66,-1.30),Vector2(.66,-1.30),Vector2(-.66,0),Vector2(.66,0),Vector2(-.66,1.30),Vector2(.66,1.30)]
var player:Player
var balls:Array[Dictionary]=[]
var models:Array[MeshInstance3D]=[]
var top:StaticBody3D
var cue:Node3D
var shaft:MeshInstance3D
var tip:MeshInstance3D
var guide:Array[MeshInstance3D]=[]
var board:Label3D
var active:=false
var charging:=false
var power:=0.0
var phase:=0.0
var direction:=Vector2(0,-1)
var pockets:=0
var strokes:=0
var scratches:=0
var accumulator:=0.0
var scratch:=false
var complete:=false
var sound:=Callable()
var stroke_anim:=0.0
var shot_start:=Vector2.ZERO
const TABLE_LAYER:=1<<19

func mat(c:Color,rough:=.7)->StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=c
	m.roughness=rough
	return m

func cube(parent:Node3D,at:Vector3,size:Vector3,m:Material)->MeshInstance3D:
	var q:=MeshInstance3D.new()
	var b:=BoxMesh.new()
	b.size=size
	q.mesh=b
	q.material_override=m
	q.layers=TABLE_LAYER
	parent.add_child(q)
	q.position=at
	return q

func cylinder(parent:Node3D,at:Vector3,r:float,h:float,m:Material)->MeshInstance3D:
	var q:=MeshInstance3D.new()
	var b:=CylinderMesh.new()
	b.top_radius=r
	b.bottom_radius=r
	b.height=h
	b.radial_segments=24
	q.mesh=b
	q.material_override=m
	q.layers=TABLE_LAYER
	parent.add_child(q)
	q.position=at
	return q

func setup(p:Player,ring:=Callable())->void:
	player=p
	sound=ring
	name="七球练习桌"
	var wood:=mat(Color("543829"),.38)
	var edge:=mat(Color("2a2225"),.35)
	var felt:=mat(Color("236f61"),.95)
	var cushion:=mat(Color("17463f"),.85)
	var metal:=mat(Color("b0a28f"),.3)
	var black:=mat(Color("111419"),.9)
	var ivory:=mat(Color("e7dbbf"),.4)
	# 桌面独立暖光，不改变商场既有霓虹和其他设施照明。
	for z in [-.68,.68]:
		cylinder(self,Vector3(0,3.62,z),.014,2.05,metal)
		cube(self,Vector3(0,2.57,z),Vector3(.55,.15,.43),edge)
		cube(self,Vector3(0,2.49,z),Vector3(.46,.025,.34),ivory)
		var light:=OmniLight3D.new()
		light.position=Vector3(0,2.39,z)
		light.omni_range=3.0
		light.light_energy=.65
		light.light_color=Color("fff0d3")
		light.light_cull_mask=TABLE_LAYER
		add_child(light)
	for x in [-.53,.53]:
		for z in [-1.08,1.08]:
			cube(self,Vector3(x,.34,z),Vector3(.17,.68,.18),wood)
			cylinder(self,Vector3(x,.045,z),.105,.09,edge)
			cube(self,Vector3(x,.58,z),Vector3(.19,.09,.20),metal)
	cube(self,Vector3(0,.68,0),Vector3(1.52,.25,2.84),wood)
	cube(self,Vector3(0,.80,0),Vector3(1.45,.08,2.72),edge)
	cube(self,Vector3(0,TABLE_Y-.02,0),Vector3(1.36,.04,2.64),felt)
	for x in [-1,1]:
		for z in [-.68,.68]:
			cube(self,Vector3(x*.718,TABLE_Y+.045,z),Vector3(.12,.10,1.10),wood)
			cube(self,Vector3(x*.665,TABLE_Y+.035,z),Vector3(.04,.07,1.10),cushion)
		for z in [-1,1]:
			cube(self,Vector3(x*.37,TABLE_Y+.045,z*1.365),Vector3(.53,.10,.12),wood)
			cube(self,Vector3(x*.37,TABLE_Y+.035,z*1.305),Vector3(.53,.07,.04),cushion)
	for h in HOLES:
		cylinder(self,Vector3(h.x,TABLE_Y+.003,h.y),.079,.013,black)
		cylinder(self,Vector3(h.x,.785,h.y),.085,.08,edge)
		# 底下可见的球袋接球位，台面约束与黑圆真实对应。
		cylinder(self,Vector3(h.x,.64,h.y),.085,.14,black)
	for x in [-.716,.716]:
		for j in [-.98,-.65,-.32,.32,.65,.98]:
			var sight:=cube(self,Vector3(x,TABLE_Y+.098,j),Vector3(.025,.006,.025),ivory)
			sight.rotation.y=PI/4
	for z in [-1.365,1.365]:
		for x in [-.38,0,.38]:
			var sight:=cube(self,Vector3(x,TABLE_Y+.098,z),Vector3(.025,.006,.025),ivory)
			sight.rotation.y=PI/4
	cylinder(self,Vector3(0,TABLE_Y+.001,.69),.008,.003,ivory)
	cylinder(self,Vector3(0,TABLE_Y+.001,-.60),.008,.003,ivory)
	var solid:=StaticBody3D.new()
	add_child(solid)
	var col:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=Vector3(1.52,.86,2.86)
	col.shape=shape
	col.position.y=.43
	solid.add_child(col)
	# 互动层略高于皮筋，真实准星点在台面上，不挡玩家碰撞。
	top=Spot.make(self,Vector3(0,TABLE_Y+.005,0),Vector3(1.48,.14,2.80),"",interact)
	top.words=prompt
	cue=Node3D.new()
	add_child(cue)
	shaft=cylinder(cue,Vector3(0,0,.62),.011,1.20,mat(Color("caa877"),.35))
	shaft.rotation.x=PI/2
	var grip:=cylinder(cue,Vector3(0,0,1.03),.018,.42,edge)
	grip.rotation.x=PI/2
	tip=cylinder(cue,Vector3(0,0,.018),.009,.036,mat(Color("78aeb8")))
	tip.rotation.x=PI/2
	for i in 18:
		var dot:=cylinder(self,Vector3.ZERO,.009,.005,mat(Color("b8d4ca"),.75))
		guide.append(dot)
	board=Label3D.new()
	board.name="台球规则计分牌"
	board.text="七球台球 · 免费练习"
	board.font=preload("res://资源/字体.tres")
	board.font_size=42
	board.pixel_size=.0035
	board.modulate=Color("e4eadb")
	board.outline_size=6
	board.position=Vector3(0,2.83,0)
	board.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	add_child(board)
	# 球帽颜色、质感和光点不同；球不是桌面贴图。
	for i in 8:
		var m:=MeshInstance3D.new()
		var q:=SphereMesh.new()
		q.radius=R
		q.height=R*2
		q.radial_segments=20
		q.rings=10
		m.mesh=q
		m.material_override=mat(Color(COLORS[i]),.24)
		m.layers=TABLE_LAYER
		add_child(m)
		models.append(m)
		if i>0:
			var disk:=cylinder(m,Vector3(0,R*.96,0),.015,.004,ivory)
			var n:=Label3D.new()
			n.text=str(i)
			n.font_size=22
			n.pixel_size=.001
			n.modulate=Color("15191b")
			n.outline_size=0
			n.rotation.x=-PI/2
			n.position=Vector3(0,R*1.04,0)
			m.add_child(n)
	rack()
	refresh()

func rack()->void:
	balls.clear()
	balls.append({"p":Vector2(0,.69),"v":Vector2.ZERO,"in":false})
	for row in 4:
		for i in row+1:
			if balls.size()>=8:break
			balls.append({"p":Vector2((i-row*.5)*(R*2+.003),-.58-row*(R*1.78+.003)),"v":Vector2.ZERO,"in":false})
	pockets=0
	strokes=0
	scratches=0
	scratch=false
	complete=false
	stroke_anim=0.0
	for m in models:m.rotation=Vector3.ZERO
	charging=false
	power=0.0
	update_models()

func near_player()->bool:
	if not is_instance_valid(player) or player.locked or player.flying or player.riding or player.baby or player.held:return false
	var at:=to_local(player.global_position)
	return absf(at.y)<.85 and absf(at.x)<2.1 and absf(at.z)<2.70

func prompt()->String:
	if not active:return "台球 · 免费练习（E 开局）"
	if moving():return "球滚动中 · 等球停稳"
	if complete:return "七球清台！%d 杆 · E 重开"%strokes
	if charging:return ("第二次 E 击球 · 力度 %d%%"%roundi(power*100)) if behind(direction) else "绕到白球后侧再击球"
	return "对准球或袋口 · E 蓄力 · %d/7 进袋"%pockets

func interact()->void:
	if not near_player():return
	if not active or complete:
		rack()
		active=true
		refresh()
		return
	if moving():return
	if not charging:
		charging=true
		phase=0.0
		power=.12
		refresh()
		return
	if not update_aim():return
	strike(direction,power)

func update_aim()->bool:
	if not is_instance_valid(player):return false
	var origin:=to_local(player.cam.global_position)
	var d:=global_basis.inverse()*(-player.cam.global_basis.z)
	if absf(d.y)<.001:return false
	var t:float=(TABLE_Y+R-origin.y)/d.y
	if t<=0:return false
	var hit:=origin+d*t
	var dir:Vector2=Vector2(hit.x,hit.z)-balls[0].p
	if dir.length()<.04:
		dir=Vector2(d.x,d.z)
	if dir.length()<.01:return false
	direction=dir.normalized()
	return true

func behind(dir:Vector2)->bool:
	if not is_instance_valid(player):return false
	var at:=to_local(player.global_position)
	var line:Vector2=balls[0].p-Vector2(at.x,at.z)
	return line.dot(dir)>-.08

func strike(dir:Vector2,force:float)->bool:
	if not active or not charging or moving() or not near_player():return false
	if dir.length()<.5 or not behind(dir.normalized()):return false
	direction=dir.normalized()
	shot_start=balls[0].p
	stroke_anim=.14
	balls[0].v=direction*lerpf(.24,4.2,clampf(force,0,1))
	charging=false
	strokes+=1
	if sound.is_valid():sound.call(184.0,.07,global_position,.11,.4)
	refresh()
	return true

func moving()->bool:
	for b in balls:
		if not b["in"] and (b.v as Vector2).length()>.015:return true
	return false

func _physics_process(dt:float)->void:tick(dt)

func tick(dt:float)->void:
	if active and not near_player():
		active=false
		rack()
		refresh()
		return
	if not active:return
	stroke_anim=maxf(0.0,stroke_anim-dt)
	if charging:
		# 三角形往复力度条；可改变视线或随时走开，不冻结人物。
		phase=fposmod(phase+dt*.72,2.0)
		power=.10+.90*(phase if phase<1 else 2-phase)
	if not moving() and not complete:
		update_aim()
		if scratch: respot()
	accumulator=minf(accumulator+dt,.1)
	while accumulator>=1.0/240.0:
		advance(1.0/240.0)
		accumulator-=1.0/240.0
	if not moving() and scratch:respot()
	if pockets>=7 and not moving():complete=true
	update_models()
	refresh()

func advance(dt:float)->void:
	for i in balls.size():
		var b:=balls[i]
		if b["in"]:continue
		var v:Vector2=b.v
		if v.length()<=.015:
			b.v=Vector2.ZERO
			continue
		b.p+=v*dt
		var speed:=maxf(0.0,v.length()-.54*dt)
		b.v=v.normalized()*speed
		for pocket in HOLES:
			if (b.p as Vector2).distance_to(pocket)<P_HIT:
				b["in"]=true
				b.v=Vector2.ZERO
				if i==0:
					scratch=true
					scratches+=1
				else:pockets+=1
				break
		if b["in"]:continue
		var pos:Vector2=b.p
		v=b.v
		for ax in 2:
			var cap:float=HALF[ax]-R
			if absf(pos[ax])>cap:
				pos[ax]=signf(pos[ax])*cap
				if v[ax]*pos[ax]>0:v[ax]=-v[ax]*.81
		b.p=pos
		b.v=v
	for i in balls.size():
		if balls[i]["in"]:continue
		for j in range(i+1,balls.size()):
			if balls[j]["in"]:continue
			var a:=balls[i]
			var b:=balls[j]
			var delta:Vector2=b.p-a.p
			var d:=delta.length()
			if d>=R*2 or d<=.000001:continue
			var n:=delta/d
			var shift:=n*(R*2-d)*.5
			a.p-=shift
			b.p+=shift
			var rel:float=(a.v-b.v).dot(n)
			if rel>0:
				var imp:=n*(rel*.95)
				a.v-=imp
				b.v+=imp

func respot()->void:
	for z in [.69,.45,.85,.1,-.15,-.4,1.0]:
		for x in [0.0,-.20,.20,-.4,.4]:
			var at:=Vector2(x,z)
			var free:=true
			for i in range(1,balls.size()):
				if not balls[i]["in"] and (balls[i].p as Vector2).distance_to(at)<R*2+.01:free=false
			if free:
				balls[0].p=at
				balls[0].v=Vector2.ZERO
				balls[0]["in"]=false
				scratch=false
				return

func update_models()->void:
	for i in models.size():
		var b:=balls[i]
		models[i].visible=not b["in"]
		var to:=Vector3(b.p.x,TABLE_Y+R,b.p.y)
		var delta:=to-models[i].position
		delta.y=0
		if delta.length()>.0001 and delta.length()<.20:
			models[i].rotate(Vector3.UP.cross(delta).normalized(),delta.length()/R)
		models[i].position=to

func refresh()->void:
	if not is_instance_valid(board):return
	board.text="七球练习　免费\n%d/7 进袋 · %d 杆 · 白球入袋 %d"%[pockets,strokes,scratches]
	if charging:
		var count:=roundi(power*12)
		board.text+="\n力度 "+("■".repeat(count))+("·".repeat(12-count))
	elif complete:board.text+="\n清台完成！E 重开"
	elif not active:board.text+="\n对准台面按 E"
	else:board.text+="\nE 蓄力 / 再按 E 击球"
	var show:=active and not moving() and not complete and not scratch
	cue.visible=show or stroke_anim>0
	for dot in guide:dot.hide()
	if stroke_anim>0:
		var offset:=lerpf(.012,.16,stroke_anim/.14)
		cue.position=Vector3(shot_start.x-direction.x*offset,TABLE_Y+R,shot_start.y-direction.y*offset)
		cue.rotation.y=atan2(-direction.x,-direction.y)
		return
	if not show:return
	var at:Vector2=balls[0].p
	var setback:=.045+power*.13 if charging else .045
	cue.position=Vector3(at.x-direction.x*setback,TABLE_Y+R,at.y-direction.y*setback)
	cue.rotation.y=atan2(-direction.x,-direction.y)
	for i in guide.size():
		var q:=at+direction*(.09+i*.065)
		if absf(q.x)>HALF.x-R or absf(q.y)>HALF.y-R:break
		if balls.slice(1).any(func(b):return not b["in"] and (b.p as Vector2).distance_to(q)<R*2):break
		guide[i].position=Vector3(q.x,TABLE_Y+.008,q.y)
		guide[i].show()
