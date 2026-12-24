extends Node3D
const Care := preload("res://脚本/诊疗.gd")
const Spot := preload("res://脚本/人生互动.gd")
const Actor := preload("res://脚本/旅人.gd")
const ROOMS := ["产房","儿科","内科","体检室","骨科","急诊外科","手术室","复苏室"]
const WHITE := Color("f3f2e9")
const GREEN := Color("12777a")
const BLUE := Color("324e62")
const RED := Color("bb3946")
const ALU := Color("c9ced0")
const Parts := preload("res://脚本/楼房细部.gd")
const MINT := Color("a7d7ce")
const Art := preload("res://脚本/医院陈设.gd")
const TINTS: Array[Color] = [Color("c47180"),Color("d79545"),GREEN,BLUE,Color("4f7d4a"),RED,Color("3a6f96"),Color("6f5f9a")]
const INSIDE := AABB(Vector3(-23.95,.0,-9.95),Vector3(47.9,3.7,19.9))
const LAYER := 1<<13   ## 院内单独一层：窗都是磨砂的，太阳月亮不照这一层，免得穿墙漏进来
const NEAR := 62.0   ## 多近才摆出院内的东西，米
var s := Shaper.quick()
var light := preload("res://脚本/室内光.gd").new()
var hall := Node3D.new()       ## 院内：离得远整个藏起来
var rooms: Array[Node3D] = []  ## 八间诊室的家什，从门口看不见的不画
var people := []               ## {node, yaw, seat}：医护和候诊的人，seat 是 [椅排, 座]，站着的是空的
var places := {}               ## 每一步在哪儿，「请到这里」挂在那儿
var calls: Array[Label3D] = []
var pointer: Label3D
var near := true
var seat := []                 ## 玩家坐着的 [椅排, 座]
var _sat := 0.0
var _set := false
var _look := 0.0
var _turn := 0.0
var _told := ""
var _number := 0
var _todo := []
var _bench_body: StaticBody3D
var life: Control
var birth := Marker3D.new()
var entry := Marker3D.new()

func setup(controller: Control) -> void:
	life = controller
	name = "附属医院"
	life.world.hospital = self
	position = Vector3(-1090,0,248)
	rotation.y = .25
	life.world.city.clear_site(transform,Vector2(50,28))  # 临街的门脸留着
	add_child(birth)
	add_child(entry)
	birth.name = "产房婴儿床"
	birth.position = Vector3(-21,.91,-5)
	entry.name = "门诊入口"
	entry.position = Vector3(0,.2,15)
	life.hud.atlas.places[name] = life.hud.atlas.flat(entry.global_position)
	hall.name = "院内"
	add_child(hall)
	hall.add_child(light)
	light.room(INSIDE,Vector3(0,1.7,5.6),.42,.42,.35)
	_building()
	add_child(s.build("门诊住院楼"))
	_sheet = hall
	s = Shaper.quick()
	_inside()
	_lobby()
	_fit("大厅",hall)
	_seats()
	for i in ROOMS.size():
		var room := Node3D.new()
		room.name = ROOMS[i]
		hall.add_child(room)
		rooms.append(room)
		_sheet = room
		s = Shaper.quick()
		_clinic(i)
		_fit("家什",room)
	s = null
	_inner(hall)
	for sun: Light3D in [life.world.day_night.sunlight,life.world.day_night.starlight]: sun.light_cull_mask &= ~LAYER
	_sheet = hall
	pointer = _sign(0,2,0,"请到这里\n▼",.17,Color("ff9d2e"))
	pointer.outline_size = 10
	pointer.outline_modulate = Color("2a1c10")
	pointer.hide()

var _sheet: Node3D   # 牌子挂在谁下面
func _fit(title: String,to: Node3D) -> void:
	var mi := s.build(title)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(mi)

func _sign(x: float,y: float,z: float,words: String,h: float,ink := WHITE) -> Label3D:
	var l := Label3D.new()
	l.font = preload("res://资源/字体.tres")
	l.text = words
	l.font_size = 64
	l.outline_size = 2
	l.pixel_size = h/64
	l.position = Vector3(x,y,z)
	l.modulate = ink
	l.visibility_range_end = maxf(36,h*280)
	_sheet.add_child(l)
	return l

func _building() -> void:
	s.solid_box(-25,-.12,-11,25,.08,-10,Shaper.FLOOR_TILE,Color("9d9b94"))
	s.solid_box(-25,-.12,10.1,25,.08,15,Shaper.FLOOR_TILE,Color("9d9b94"))   # 门前的石材平台
	s.wall_x(-24,24,-10,.24,0,3.8,[],Shaper.PAINT,WHITE)
	s.wall_x(-24,24,10,.24,0,3.8,[[-2.6,2.6,0,3.1]],Shaper.QUARTZ,WHITE)
	for x in [-24,24]: s.wall_z(-10,10,x,.24,0,3.8,[],Shaper.PAINT,WHITE)
	s.solid_box(-24.3,3.7,-10.3,24.3,8,10.3,Shaper.CONCRETE,Color("aaa89d"))
	s.solid_box(-20,8,-10,20,32,6,Shaper.CONCRETE,Color("b5a895"))
	_walls()
	for x: float in [-6.0,6.0]:  # 楼梯间的竖条
		s.box(x-.3,8,6,x+.3,30.9,6.55,Shaper.GLOSS,WHITE)
	s.box(-14,31,6,14,34,6.35,Shaper.METAL,BLUE)
	for y: float in [30.94,33.96]: s.box(-14.1,y,5.95,14.1,y+.08,6.45,Shaper.CHROME,ALU)
	var word := Parts.letters("云岫医科大学附属医院",1.75,WHITE)
	word.position = Vector3(0,32.5,6.45)
	add_child(word)
	# 落客雨棚：铝板檐、玻璃顶、筒灯
	s.box(-10,3.25,10,10,3.4,14,Shaper.GLOSS,WHITE)
	Parts.lit(s,-10.1,3.2,13.9,10.1,4.05,14.1,GREEN,.85,Shaper.SCREEN)
	for x: float in [-10.1,9.96]: s.box(x,3.2,10,x+.14,4.05,14,Shaper.GLOSS,GREEN)
	for y: float in [3.16,4.03]: s.box(-10.14,y,13.88,10.14,y+.05,14.16,Shaper.CHROME,ALU)
	for i in 6:
		for z: float in [11.2,12.9]: Parts.lit(s,-7.9+i*3,3.22,z-.14,-7.1+i*3,3.26,z+.14,Color("f4f8ff"),2.4)
	for i in ROOMS.size(): Art.window(s,i*6-21.35,i*6-19.6,1.5,2.45,-10.12,-1)   # 诊室后窗，跟里头对着
	word = Parts.letters("门 诊 大 厅",.62,WHITE,240)
	word.position = Vector3(0,3.64,14.14)
	add_child(word)
	_roof()
	for side in [-1,1]:
		s.solid_box(side*9-.18,0,13,side*9+.18,3.3,13.36,Shaper.METAL,WHITE)
		# 入口两侧花池与常绿灌木
		s.at(side*16,0,13.6)
		s.solid_box(-4,.08,-.75,4,.54,.75,Shaper.CONCRETE,BLUE)
		s.box(-4.05,.54,-.8,4.05,.64,.8,Shaper.QUARTZ,WHITE)
		for j in 11:
			s.ell(Vector3(j*.68-3.4,.84,0),Vector3(.55,.43,.56),10,5,Shaper.PLAIN,Color("346755") if j%2 else Color("507a53"))
		s.pop()
		for i in 7:
			var x: float = side*(4.4+i*2.85)
			Parts.lit(s,x-1.34,.55,10.12,x+1.34,3.12,10.16,Color("dfeaf0"),-.4)
			for q in [[-1.38,-1.3],[-.04,.04],[1.3,1.38]]: s.box(x+q[0],.5,10.12,x+q[1],3.16,10.24,Shaper.GLOSS,WHITE)
			for y: float in [.5,2.56,3.12]: s.box(x-1.38,y,10.12,x+1.38,y+.07,10.24,Shaper.GLOSS,WHITE)
			s.box(x-1.3,1.02,10.16,x+1.3,1.14,10.17,Shaper.PLAIN,MINT)  # 防撞条
			s.box(x-1.43,.38,10.12,x+1.43,.5,10.34,Shaper.QUARTZ,WHITE)
			s.box(x-1.43,.08,10.12,x+1.43,.38,10.2,Shaper.QUARTZ,Color("7d8487"))
		s.at(side*13,1.9,10.25)
		Parts.lit(s,-.23,-.94,0,.23,.94,.1,RED,.9,Shaper.SCREEN)
		Parts.lit(s,-.94,-.23,0,.94,.23,.11,RED,.9,Shaper.SCREEN)
		s.pop()

# 裙楼和住院塔楼的外墙：带形窗、窗间铝板、遮阳板、空调机位，四面都做
func _walls() -> void:
	# [在哪一面, 墙离中心, 墙中点, 半宽, 从第几层, 到第几层]
	for q in [[0.0,10.3,0.0,24.3,0,1],[PI,10.3,0.0,24.3,0,1],[PI/2,24.3,0.0,10.3,0,1],[-PI/2,24.3,0.0,10.3,0,1],
			[0.0,6.0,0.0,20.0,1,8],[PI,10.0,0.0,20.0,1,8],[PI/2,20.0,2.0,8.0,1,8],[-PI/2,20.0,-2.0,8.0,1,8]]:
		s.push(Transform3D(Basis(Vector3.UP,q[0]),Vector3.ZERO))
		s.at(q[2],0,q[1])
		var w: float = q[3]
		var n := maxi(2,floori((w*2-1.6)/2.0))
		var step := (w*2-1.6)/n
		for f in range(q[4],q[5]):
			var y: float = f*3.5+4.5
			s.box(-w+.8,y-.1,0,w-.8,y+2.2,.04,Shaper.GLOSS,Color("56676f"),{nz=null})
			s.box(-w+.5,y+2.2,0,w-.5,y+2.3,.5,Shaper.GLOSS,WHITE,{nz=null})   # 遮阳板
			s.box(-w+.5,y-.2,0,w-.5,y-.1,.2,Shaper.GLOSS,WHITE,{nz=null})     # 窗台
			s.box(-w,y-.62,0,w,y-.58,.03,Shaper.METAL,Color("7d8487"),{nz=null})
			for i in n:
				var x := -w+.8+(i+.5)*step
				var lit := (i*7+f*3+int(q[0]*2))%5
				s.box(x-step*.42,y,.04,x+step*.42,y+2.1,.07,Shaper.GLOSS,[Color("34505d"),Color("2c4350"),Color("3a5866"),Color("2c4350"),Color("6d828a")][lit],{nz=null})
				if (i*5+f*7+int(q[0]))%3: Parts.lit(s,x-step*.4,y+.04,.05,x+step*.4,y+2.06,.074,Color("ffe6bd") if (i+f)%4 else Color("e4eef8"),-.25-.12*((i*3+f)%4))
				if lit==4: s.box(x-step*.42,y+.7+(i%3)*.3,.07,x+step*.42,y+2.1,.075,Shaper.CORRUGATED,Color("cfd3cc"),{nz=null})  # 放下来的百叶
				if lit==1: s.box(x-step*.42,y,.07,x-step*.22,y+2.1,.078,Shaper.CLOTH,MINT,{nz=null})
				for k: float in [-.44,0.0,.44]: s.box(x+step*k-.025,y-.1,.04,x+step*k+.025,y+2.2,.13,Shaper.GLOSS,ALU,{nz=null})
				s.box(x-step*.42,y+1.5,.04,x+step*.42,y+1.55,.11,Shaper.GLOSS,ALU,{nz=null})
				if (i+f)%6==2: s.box(x-.38,y-.95,.02,x+.38,y-.3,.34,Shaper.GLOSS,Color("d9d9d2"))
		for x: float in [-w,w-.5]: s.box(x,(3.7 if q[4]==0 else 8.0),0,x+.5,(8.0 if q[4]==0 else 32.0),.16,Shaper.QUARTZ,WHITE,{nz=null})
		var top := 8.0 if q[4]==0 else 32.0
		for k in [[-.5,-.2,.14],[-.2,.1,.34],[.7,.82,.12]]: s.box(-w-.1,top+k[0],-.3,w+.1,top+k[1],k[2],Shaper.CONCRETE,WHITE)
		s.box(-w,top+.1,-.3,w,top+.7,.02,Shaper.CONCRETE,Color("b5a895"))
		s.pop()
		s.pop()

# 楼顶：电梯机房、水箱、风机，正中一块停直升机的坪
func _roof() -> void:
	s.box(-17,32,-8,-10,35.4,-2,Shaper.CONCRETE,Color("b5a895"))
	s.box(-17.2,35.4,-8.2,-9.8,35.7,-1.8,Shaper.CONCRETE,WHITE)
	for i in 10: s.box(-15.6,33+i*.2,-2,-11.4,33.1+i*.2,-1.94,Shaper.METAL,BLUE)
	s.tube(Vector3(-13.5,35.7,-5),Vector3(-13.5,42,-5),.1,.04,8,Shaper.METAL,ALU)
	for k: float in [-1,1]:
		s.tube(Vector3(15,32.3,-4+k*2.2),Vector3(15,34.2,-4+k*2.2),.95,.95,20,Shaper.CHROME,ALU,true)
		s.tube(Vector3(15,34.2,-4+k*2.2),Vector3(15,34.5,-4+k*2.2),.95,.12,20,Shaper.CHROME,ALU)
	s.tube(Vector3(2,32.0,-2),Vector3(2,32.9,-2),6.2,6.2,40,Shaper.CONCRETE,Color("6d7274"),true)
	s.tube(Vector3(2,32.9,-2),Vector3(2,32.93,-2),5.4,5.4,40,Shaper.PLAIN,Color("e4e6e0"),true)
	s.tube(Vector3(2,32.93,-2),Vector3(2,32.95,-2),5.0,5.0,40,Shaper.CONCRETE,Color("4e5a5e"),true)
	for x: float in [.6,3.0]: s.box(x,32.95,-4.2,x+.45,32.97,.2,Shaper.PLAIN,WHITE)
	s.box(1.0,32.95,-2.22,3.1,32.97,-1.78,Shaper.PLAIN,WHITE)
	for i in 5:  # 裙楼顶上的风冷机组
		s.at(-19+i*9.5,8,8.2)
		s.box(-1.5,.2,-.8,1.5,1.7,.8,Shaper.GLOSS,Color("d9d9d2"))
		for x: float in [-.75,.75]: s.tube(Vector3(x,1.7,0),Vector3(x,1.82,0),.55,.6,20,Shaper.METAL,BLUE,true)
		for k in 8: s.box(-1.4,.35+k*.16,.8,1.4,.42+k*.16,.83,Shaper.METAL,Color("8d9396"))
		s.pop()

func _inner(node: Node) -> void:
	for g: GeometryInstance3D in node.find_children("*","GeometryInstance3D",true,false): g.layers = LAYER

## 屋里照不到太阳，人不用再往阴影图里画一遍
func _shade(person: Node3D) -> void:
	_inner(person)
	for mi: GeometryInstance3D in person.find_children("*","GeometryInstance3D",true,false): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## 医护：近处才动，看不见就藏起来。站在台子后头，有人走近了转过来看着
func _staff(x: float,z: float,coat: Color) -> void:
	var person := Actor.new()
	person.gear = false
	person.long_hair = int(absf(x))%2==0
	person.hair = BLUE if coat == MINT else Color("432f2b")
	person.coat = coat
	person.grown("护士" if coat == MINT and person.long_hair else "医生", person.long_hair, hash([x,z]), 35)
	person.position = Vector3(x,.08,z)
	add_child(person)
	person.rotation.y = PI
	person.ready.connect(func():
		person.pose(PI,0,0,false,false)
		_shade(person),CONNECT_ONE_SHOT)
	people.append({node=person,yaw=PI,seat=[]})

func _station(x: float,z: float,title: String,action: String,color: Color) -> void:
	var clinic := ROOMS.find(action)
	if clinic>=0: Art.desk(s,x,z,color)
	elif action=="服药": Art.water(s,x,z)
	else: Art.counter(s,x,z,color)
	_sign(x,.5 if clinic>=0 else .65,z+(.35 if clinic>=0 else .43),title,.17 if clinic>=0 else .18,color.darkened(.35) if clinic>=0 else WHITE)
	Spot.make(self,Vector3(x,.08,z),Vector3(2.35,1.95,1.1),title,_use.bind(action))
	places[action] = Vector3(x,2.02,z+.3) if clinic<0 else Vector3(clinic*6-21,2.3,-.78)
	if action!="服药": _staff(x+.32,z-.88,WHITE if clinic>=0 else MINT)

func _light(x: float,z: float,energy: float,reach: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(x,3.1,z)
	lamp.omni_range = reach
	lamp.omni_attenuation = .8
	lamp.light_energy = energy
	lamp.light_specular = .25
	lamp.light_color = Color("fff7e9")
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 34
	lamp.distance_fade_length = 6
	lamp.add_to_group("自管灯")   # 院里的灯白天也开着，不归路灯那一套管
	hall.add_child(lamp)
	light.lamp(lamp,.55)

## 隔墙、吊顶、墙裙和门：不管站在哪间都可能看见，整个一块
func _inside() -> void:
	s.solid_box(-25,-.12,-10,25,.08,10.1,Shaper.FLOOR_TILE,Color("d9d8d0"))
	var lamps := []
	for x: float in [-20.4,-14.4,-8.4,-2.4,3.6,9.6,15.6,21.6]:
		for z: float in [2.3,7.0]: lamps.append(Vector2(x-.6,z))
	Art.ceiling(s,-23.88,-.92,23.88,9.88,lamps)
	for x: float in [-19,-9.5,0,9.5,19]: _light(x,6.6,1.5,10)
	Art.guides(s,TINTS)
	for q in [[-23.88,-2.6],[2.6,23.88]]: Art.skirt(s,true,9.88,q[0],q[1],-1,GREEN,false)
	for k: float in [-1.0,1.0]: Art.skirt(s,false,k*23.88,-.92,9.88,-k,GREEN)
	for i in ROOMS.size():
		var x := i*6-21.0
		var tint: Color = TINTS[i]
		var wall := Color("f1efe7")
		if i: s.wall_z(-10,-1,x-3,.16,0,3.7,[],Shaper.PAINT,wall)
		s.wall_x(x-3,x+3,-1,.16,0,3.7,[[x-1,x+1,0,2.55]],Shaper.PAINT,Color("f1efe7"))
		s.box(x-2.92,.08,-9.9,x+2.92,3.7,-9.87,Shaper.PAINT,wall)
		Art.door(s,x,tint)
		Art.ceiling(s,x-2.92,-9.88,x+2.92,-1.08,[Vector2(x+.6,-7.3),Vector2(x-.6,-3.2)] if i!=6 else [Vector2(x-1.4,-7.3),Vector2(x+1.4,-7.3)])
		_light(x,-5.0,1.4,6.5)
		Art.skirt(s,true,-9.87,x-2.92,x+2.92,1,tint,false)
		for k: float in [-1.0,1.0]:
			Art.skirt(s,false,x+k*2.92,-9.87,-1.08,-k,tint)
			Art.skirt(s,true,-1.08,x+(1.06 if k>0 else -2.92),x+(2.92 if k>0 else -1.06),-1,tint,false)
			Art.skirt(s,true,-.92,x+(2.05 if k>0 else -3.0),x+(3.0 if k>0 else -1.06),1,GREEN)
		Art.window(s,x-.35,x+1.4,1.5,2.45,-9.87,1)
		_sign(x,3.0,-.8,"0%d   %s" % [i+1,ROOMS[i]],.3)
		_sign(x+.5,2.84,-9.84,ROOMS[i],.26,tint)

func _lobby() -> void:
	_station(-4,5,"挂号分诊  ¥5","挂号",GREEN)
	_station(4,5,"处方取药  ¥8","药房",GREEN)
	_station(8,5,"饮水服药","服药",BLUE)
	Art.backdrop(s)
	_sign(-4.55,1.98,2.83,"挂号分诊",.3,GREEN)
	Art.pharmacy(s)
	# 总导向牌：吊杆挂着的灯箱
	Parts.lit(s,-6,2.62,5,6,3.2,5.12,GREEN,.7,Shaper.SCREEN)
	for y: float in [2.59,3.2]: s.box(-6.03,y,4.98,6.03,y+.03,5.14,Shaper.CHROME,ALU)
	for x: float in [-5,0,5]: s.tube(Vector3(x,3.2,5.06),Vector3(x,Art.TOP,5.06),.012,.012,6,Shaper.CHROME,ALU)
	_sign(0,2.91,5.14,"← 01 产房  02 儿科  03 内科  04 体检    |    05 骨科  06 急诊  07 手术  08 复苏 →",.23)
	for side: float in [-1.0,1.0]:
		for i in range(1,7): Art.window(s,side*(4.4+i*2.85)-1.2,side*(4.4+i*2.85)+1.2,1.45,2.72,9.88,-1)
		# 叫号屏，坐着正好看得见
		var x := side*15.8
		s.box(x-1.7,2.86,9.74,x+1.7,3.5,9.88,Shaper.GLOSS,Color("2a3136"))
		Parts.lit(s,x-1.64,2.92,9.735,x+1.64,3.44,9.74,Color("071410"),.5,Shaper.SCREEN)
		var l := _sign(x,3.18,9.72,"",.17,Color("ff9a5c"))
		l.rotation.y = PI
		calls.append(l)
		Art.plant(s,side*23.3,9.3)
		Art.plant(s,side*23.3,-.3,1.1)
	for i in 2: Art.kiosk(s,-3.7-i*.95,GREEN)
	_sign(-4.17,2.26,9.36,"自助挂号 · 打印报告",.13,GREEN).rotation.y = PI
	for i in 2: Art.wheelchair(s,3.6+i*.85,9.2,PI)

func _seats() -> void:
	var made := Shaper.quick()
	Art.benches(made)
	var mi := made.build("候诊椅")
	hall.add_child(mi)
	_bench_body = mi.get_node("碰撞")
	for b in Art.BENCHES.size():
		var at := Vector3(Art.BENCHES[b][0],.08,Art.BENCHES[b][1])
		Spot.make(self,at,Vector3(3.3,.92,.62),"坐下候诊",_sit.bind(b))

func _clinic(i: int) -> void:
	var x := i*6-21
	var title: String = ROOMS[i]
	var tint: Color = TINTS[i]
	if i!=6:
		Art.bed(s,x-1.88,-6.9,tint)
		Art.bedhead(s,x-1.88)
		Art.curtain(s,x-1.03,-9.3,-4.7,tint.lerp(Color("eef4f1"),.62))
	Art.vitals(s,x-2.55,-8.5)
	if i!=3: Art.drip(s,x-1.0 if i!=6 else x-.95,-8.2 if i!=6 else -5.4)
	if not i in [0,6]: Art.stool(s,x-.2,-6.2,tint)
	var label: String = ["办理出院","儿科就诊 ¥12","内科就诊 ¥12","综合体检 ¥80","骨科就诊 ¥12","急诊就诊 ¥12","确认手术 ¥30","术后观察"][i]
	_station(x+.62,-7.12,label,title,tint)
	if i==0: Art.bed(s,x,-5,Color("f1bdb6"),false)
	if i==6: Art.bed(s,x,-4.2,GREEN)
	Art.room(s,i,x,tint)

# ───────── 远近、走动、候诊 ─────────
func _process(dt: float) -> void:
	if life==null: return
	_look -= dt
	if _look<=0:
		_look = .25
		_choose()
	if seat: _sitting(dt)
	if not near: return
	var cam := get_viewport().get_camera_3d()
	if cam==null: return
	var eye := to_local(cam.global_position)
	var mine := _room_of(eye)
	for i in rooms.size(): rooms[i].visible = mine==i or mine<0 and _sees(eye,Vector3(i*6-21,1,-1.0),2.6)
	var you := to_local(life.player.global_position)
	for q in people:
		var a: Node3D = q.node
		var seen := _sees(eye,a.position,.6)
		if a.visible!=seen:
			a.visible = seen
			a.process_mode = PROCESS_MODE_INHERIT if seen else PROCESS_MODE_DISABLED
		if not seen: continue
		var gap := you-a.position
		if gap.length()>12 or q.seat: continue
		var want := PI
		if Vector2(gap.x,gap.z).length()<4.5: want = PI+clampf(angle_difference(PI,atan2(-gap.x,-gap.z)),-.75,.75)
		q.yaw = lerp_angle(q.yaw,want,1-exp(-dt*4))
		a.pose(q.yaw,0,0,false,false)

## 人在院里：影子只画近处的，街上的反射也停下
func indoors(p: Vector3) -> bool: return INSIDE.has_point(to_local(p))

## 站在哪间诊室里，-1 是大厅或者外头
func _room_of(p: Vector3) -> int:
	return clampi(floori((p.x+24)/6),0,7) if p.z<-1.1 and p.z>-10 and absf(p.x)<24 and p.y<3.7 else -1

## 从 eye 看不看得见 at：只看隔墙和大门挡不挡，两点连线过墙时得正好从门洞里穿过去。slack 是放宽多少米，人和门都有宽度
func _sees(eye: Vector3,at: Vector3,slack: float) -> bool:
	if eye.z<=10 and (absf(eye.x)>24.2 or eye.z< -10): return false
	var own := _room_of(eye)
	var its := _room_of(at)
	if own>=0 and its==own: return true
	if own>=0 and its>=0: return false
	if own>=0 or its>=0:
		var door := (own if own>=0 else its)*6-21
		var u := (-1-eye.z)/(at.z-eye.z)
		if absf(lerpf(eye.x,at.x,u)-door)>1+slack: return false
	if eye.z>10:
		var u := (10-eye.z)/(at.z-eye.z)
		if absf(lerpf(eye.x,at.x,u))>2.6+slack: return false
	return true

## 一秒四次：离得远整个院内都收起来；近了摆上候诊的人；叫号屏和「请到这里」跟着就诊单走
func _choose() -> void:
	var gap: float = to_local(life.player.global_position).length() if life.world.in_city else INF
	var on: bool = gap<(NEAR+8 if near else NEAR)
	if on!=near or not _set:
		_set = true
		near = on
		hall.visible = on
		light.process_mode = PROCESS_MODE_INHERIT if on else PROCESS_MODE_DISABLED
		for q in people:
			q.node.visible = on
			q.node.process_mode = PROCESS_MODE_INHERIT if on else PROCESS_MODE_DISABLED
		if on: _todo = _waiting()
		else: _empty()
	if not on: return
	if _todo: _patient(_todo.pop_front())   # 一次只来一个，进门不卡
	var visit: Dictionary = life.player.life.data.get("visit",{})
	var to := Care.next(visit)
	pointer.visible = not visit.is_empty() and places.has(to)
	if pointer.visible: pointer.position = places[to]+Vector3.UP*.05*sin(Time.get_ticks_msec()*.004)
	_turn -= .25
	if _turn>0 and to==_told: return
	_told = to
	_turn = 7.0
	_number += 1
	var dept := 1+_number*3%5   # 儿科到急诊轮着叫
	var words := "请 A%03d 号到 %02d %s" % [20+_number%900,dept+1,ROOMS[dept]]
	if not visit.is_empty():
		var spot := ROOMS.find(to)
		words += "\n请 %s 到 %s" % [life.s.name if life.active() else "您",("%02d %s" % [spot+1,to]) if spot>=0 else {"药房":"大厅药房取药","服药":"饮水处服药"}.get(to,to)]
	for l in calls: l.text = words

## 这会儿谁在候诊：[衣裳, 椅排, 座]。白天人多，夜里就一两个
func _waiting() -> Array:
	var rng := RandomNumberGenerator.new()
	var hour: float = life.day.hour
	rng.seed = hash([life.day.date,floori(hour/2)])
	var out := []
	var used := {}
	var guests := [8,10,11,6,7]
	for k in (5 if hour>8 and hour<17.5 else 1):
		var q := [guests[k],rng.randi_range(0,Art.BENCHES.size()-1),rng.randi_range(0,4)]
		if used.has([q[1],q[2]]): continue
		used[[q[1],q[2]]] = true
		out.append(q)
	return out

func _patient(q: Array) -> void:
	var folk = life.world.city._details.interiors.folk   # 衣裳借沿街店里做好的，不另做
	if folk==null or folk.kept.is_empty() or seat==[q[1],q[2]]: return
	var a: Node3D = folk.person(q[0])
	hall.add_child(a)
	a.position = Art.chair(q[1],q[2])+Vector3(0,-.35,.02)
	_shade(a)
	a.sit(PI,-.3)
	a.head.rotation = Vector3(-.12 if q[0]%2 else .05,(q[2]-2)*.12,0)
	people.append({node=a,yaw=PI,seat=[q[1],q[2]]})

func _empty() -> void:
	_todo = []
	for q in people.duplicate():
		if q.seat:
			people.erase(q)
			q.node.queue_free()

func _taken(b: int,i: int) -> bool: return people.any(func(q): return q.seat==[b,i])

## 坐到准星指着的那一座上；有人就挑旁边最近的空座。迈一步就起身
func _sit(b: int) -> void:
	var p: Player = life.player
	if p.baby or p.held or p.riding or p.flying or p.locked: return
	var at := to_local(p.ray.get_collision_point() if p.ray.is_colliding() else p.global_position)
	var order := range(5).filter(func(i): return not _taken(b,i))
	if order.is_empty(): return life.hud.say("这一排坐满了")
	order.sort_custom(func(i,j): return absf(Art.chair(b,i).x-at.x)<absf(Art.chair(b,j).x-at.x))
	stand()
	seat = [b,order[0]]
	_sat = 0.0
	p.add_collision_exception_with(_bench_body)
	p.global_position = to_global(Art.chair(b,seat[1])+Vector3.UP*.02)
	p.velocity = Vector3.ZERO
	p.shop_seated = true
	var board := Vector3(signf(Art.chair(b,seat[1]).x)*15.8,0,9.7)-Art.chair(b,seat[1])   # 抬头就是叫号屏
	p.look_to(global_rotation.y+atan2(-board.x,-board.z),.3)
	p.reset_physics_interpolation()
	life.hud.say("坐着等叫号 · 迈一步就起身")

func stand() -> void:
	if not seat: return
	var p: Player = life.player
	var at := Art.chair(seat[0],seat[1])
	seat = []
	p.shop_seated = false
	p.remove_collision_exception_with(_bench_body)
	if p.global_position.distance_to(to_global(at))<1.5 and not p.riding:
		p.global_position = to_global(at+Vector3(0,.02,.72))
		p.reset_physics_interpolation()

func _sitting(dt: float) -> void:
	_sat += dt
	if _sat<.15: return
	var p: Player = life.player
	if p.locked or p.flying or p.riding or p.held or Vector2(p.velocity.x,p.velocity.z).length()>.4 or p.global_position.distance_to(to_global(Art.chair(seat[0],seat[1])))>.5: return stand()
	if p.life.data.enabled: p.life.change(3,dt*.35)

func _use(action: String) -> void:
	var d: Dictionary = life.player.life.data
	if action=="产房":
		if life.active() and life.household and life.household.nurse.trip.stage != "": return life.household.nurse.trip.discharge()
		if life.active(): life.go_home_with("家人陪你出院，回到了家")
		else: life.hud.say("产房 · 新生儿出院处")
		return
	if action=="体检室":
		if not life.active(): life.hud.say("人生模式可查看体检报告")
		elif d.cash<80: life.hud.say("体检需要 ¥80")
		else:
			life.open()
			life.check_up()
		return
	if not d.enabled and not life.active():
		life.hud.say("按 I 开启生存玩法后使用服务")
		return
	var before := Care.next(d.get("visit",{}))
	var words := Care.visit(d,life.years() if life.active() else 18.0,action,life.day.date)
	if before == action and before != Care.next(d.get("visit",{})):
		life.day.advance_time({"手术室":2.0,"复苏室":1.0}.get(action,.15))
		if life.active(): life._apply_age()
	life.hud.say(words,6)
