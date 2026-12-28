extends "res://脚本/农活.gd"
## 奶牛牧场：北边是运动场，南边是奶厅。换上工装，开栏门把牛赶进来，擦洗、套杯、看着奶柱往上涨，流细了摘杯，放牛回去。
## 隔几天有母牛生小牛，跟着它使劲的时候往外拉，松劲的时候歇着。
const Truck := preload("res://脚本/运奶车.gd")
const Hire := preload("res://脚本/农场招工.gd")
const YARD := Rect2(-12,-37,24,16)
const LANE := Rect2(-1.6,-22,3.2,5)
const HALL := Rect2(-11.4,-17.5,22.8,3.6)
const STALLS := [-7.5,-2.5,2.5,7.5]
const STALL_Z := -8.6
const GATE := Vector3(-1.5,0,-21)
const HERD := 6
const FLOW := 26.0           ## 一头牛挤多少秒
const TANK := Vector3(13.6,0,-8)
const PEN := Vector3(-15.5,0,-9)
const GAUGE := Vector3(12.72,0,-6.18)
var _tank_column: MeshInstance3D
var _tank_readout: Label3D
var _tank_kg := -1
var _care_board: Label3D
var _clean_spot: StaticBody3D
var _water_spot: StaticBody3D
var _feed_prop: MeshInstance3D
var _feed_trough: MeshInstance3D

class Cow:
	var node: Node3D
	var head: Node3D
	var tail: Node3D
	var legs := []
	var at := Vector2.ZERO
	var yaw := 0.0
	var phase := 0.0
	var speed := 0.0
	var goal := Vector2.INF
	var wait := 0.0
	var stall := -1
	var road: Array[Vector2] = []
	var flick := 0.0

var boss: Person
var cows: Array[Cow] = []
var open := 0.0              # 栏门开了几成
var want_open := false
var _gate: Node3D
var stalls := []             # 每个牛位：{cow, step, t, over, jar, cups, handle}
var truck := Truck.new()
var driver: Person
var job := Hire.new()
var _birth := {}             # 正生的：{t, out, stage}
var _calf: Array = []
var _dam: Array = []
var _calf_spot: StaticBody3D
var _kids := []
var _phase := 0.0

func build() -> void:
	reach = 40
	job.setup(self,"奶牛牧场","牧场工","乌兰",{"ask":["想在牧场干？跟牛打过交道没有？","那好说，牛认人，手轻点就行。","不怕，牛比人老实。","先挤一头我看看？"],
		"pitch":"赶牛、擦洗、套杯，奶罐车来了接个管。底薪四十五，挤一头另算一头，当天结",
		"trial":"把北边栏门打开，绕到牛后头赶一头进来，擦洗、套杯，奶流细了再摘"})
	farm.jobs["牧场"] = job
	var s := Shaper.new(951)
	s.box(-12.4,0,-17.6,12.4,0.04,-3.4,Shaper.CONCRETE,Color("9a978d"),{ny=null})
	s.box(YARD.position.x,0,YARD.position.y,YARD.end.x,0.025,YARD.end.y+3.4,Shaper.SOIL,Color("7d684c"),{ny=null})
	Dress.track(self,Rect2(YARD.position,YARD.size+Vector2(0,3.4)),0.026,Color("8b755b"),Vector4(1.75,0.31,0,0.75))
	# 奶厅：两头砖墙，南面半墙，北面敞着，彩钢顶
	for x: float in [-12.3,12.3]: s.solid_box(x-0.13,0,-17.6,x+0.13,3.4,-3.4,Shaper.BRICK,Shaper.C.brick,{px=[Shaper.PLASTER,Color("e6e4da")],nx=[Shaper.PLASTER,Color("e6e4da")]})
	s.wall_x(-12.2,12.2,-3.5,0.24,0,3.4,[[-10.5,-7,1.1,2.6],[-4.5,-1.5,1.1,2.6],[-0.8,0.8,0,2.4],[1.5,4.5,1.1,2.6],[7,10.5,1.1,2.6]],Shaper.PLASTER,Color("e6e4da"))
	s.gable(-12.8,12.8,-2.8,3.3,-10.5,5.2,-18.2,3.3,Color("4d7fa8"))
	for x: float in [-12.3,12.3]: s.gable_end(x,0.26,-2.8,3.3,-10.5,5.2,-18.2,3.3,3.35,-17.6,-3.4,Color("e6e4da"))
	for x: float in [-8,-4,4,8]: s.solid_box(x-0.09,0,-17.7,x+0.09,3.4,-17.5,Shaper.METAL,Color("8a9498"))
	# 门式桁架和檐沟在敞开的北侧能看见。
	for x: float in [-11.8,-8,-4,0,4,8,11.8]:
		var low := Vector3(x,3.23,-17.58)
		var high := Vector3(x,4.92,-10.5)
		var south := Vector3(x,3.23,-3.49)
		s.path([low,high,south],0.053,6,Shaper.SATIN_STEEL,Color("89908a"))
		s.tube(low,south,0.045,0.045,7,Shaper.METAL,Color("767e78"))
		for ratio: float in [0.28,0.72]:
			var a := low.lerp(south,ratio)
			s.tube(a,high,0.032,0.032,6,Shaper.SATIN_STEEL,Color("79817a"))
	s.tube(Vector3(-12.75,3.26,-18.17),Vector3(12.75,3.26,-18.17),0.095,0.095,12,Shaper.SATIN_STEEL,Color("777c76"))
	for x: float in [-12.24,12.24]:
		s.path([Vector3(x,3.25,-18.17),Vector3(x,2.91,-17.89),Vector3(x,0.17,-17.89),Vector3(x,0.10,-18.39)],0.057,9,Shaper.SATIN_STEEL,Color("858982"))
	for k in 4: s.box(-10+k*6,2.95,-10.1,-8.4+k*6,3.0,-9.9,Shaper.GLOW,Color("fff4e2"))
	# 洗净的操作面、带坡的通行地和排水格栅。
	s.box(-11.95,0,-11.8,11.95,0.048,-7.15,Shaper.FLOOR_TILE,Color("a8afa5"),{ny=null})
	s.box(-11.95,0,-6.4,11.95,0.047,-4.05,Shaper.SLAB,Color("8f9e97"),{ny=null})
	Dress.drain(s,Vector3(-11.79,0.047,-11.95),23.58)
	for x in STALLS:
		for side: float in [-1.0,1.0]:
			s.box(x+side*1.08-0.035,0.049,-10.8,x+side*1.08+0.035,0.051,-7.3,Shaper.PAINT,Dress.CREAM,{ny=null})
		Dress.lamp(self,Vector3(x,2.88,-9.9),5.9,1.20,Color("e5f2eb"))
	Dress.lamp(self,PEN+Vector3(0,2.42,0),4.1,0.72)
	# 四个牛位：两边栏杆、颈枷、食槽
	for x: float in STALLS:
		for e: float in [-0.95,0.95]:
			for y: float in [0.55,1.05]: s.tube(Vector3(x+e,y,STALL_Z-1.4),Vector3(x+e,y,STALL_Z+1.0),0.03,0.03,8,Shaper.METAL,Color("a8b0b4"))
			for z: float in [-1.4,1.0]: s.tube(Vector3(x+e,0,STALL_Z+z),Vector3(x+e,1.12,STALL_Z+z),0.035,0.035,8,Shaper.METAL,Color("a8b0b4"),true)
		Art.trough(s,Vector3(x-0.85,0,STALL_Z+1.35),Vector3(x+0.85,0.5,STALL_Z+1.95))
		for i in 30: s.blade(Vector3(x+s.rnd(-0.75,0.75),0.4,STALL_Z+s.rnd(1.45,1.85)),s.rnd(0,TAU),0.2,0.01,0.6,0.5,s.vary(Color("8a9a4a"),0.2),0,2)
		# 奶柱的架子
		s.tube(Vector3(x+1.3,0,STALL_Z-0.75),Vector3(x+1.3,1.9,STALL_Z-0.75),0.03,0.03,8,Shaper.METAL,Color("a8b0b4"),true)
		s.tube(Vector3(x+1.3,0.86,STALL_Z-0.75),Vector3(x+1.3,0.92,STALL_Z-0.75),0.12,0.12,14,Shaper.CHROME,Color("c8d0d4"),true)
		s.tube(Vector3(x+1.3,1.62,STALL_Z-0.75),Vector3(x+1.3,1.68,STALL_Z-0.75),0.12,0.12,14,Shaper.CHROME,Color("c8d0d4"),true)
	s.tube(Vector3(-11,2.3,STALL_Z-0.75),Vector3(TANK.x,2.3,STALL_Z-0.75),0.04,0.04,10,Shaper.CHROME,Color("c8d0d4"))
	# 奶罐
	s.tube(TANK+Vector3(0,0.95,-1.8),TANK+Vector3(0,0.95,1.8),0.75,0.75,24,Shaper.CHROME,Color("c8d0d4"),true)
	for z: float in [-1.2,1.2]: s.box(TANK.x-0.5,0,TANK.z+z-0.08,TANK.x+0.5,0.35,TANK.z+z+0.08,Shaper.METAL,Art.IRON)
	s.col(TANK.x-0.75,0,TANK.z-1.85,TANK.x+0.75,1.7,TANK.z+1.85)
	# 南头的液位架与车尾接管位留出间距，可从场院读数。
	s.at(GAUGE.x,0,GAUGE.z)
	s.box(-0.33,0.32,-0.095,0.33,1.61,0.065,Shaper.METAL,Dress.STEEL)
	s.box(-0.293,0.38,0.066,0.293,1.55,0.074,Shaper.WALL_TILE,Color("bbc2b5"))
	for i in 7:
		var y := 0.47+i*0.152
		s.box(0.06,y,0.075,0.16+(0.06 if i%2==0 else 0.0),y+0.014,0.085,Shaper.METAL,Dress.STEEL)
	for x in [-0.25,0.25]:
		s.box(x-0.04,0,-0.064,x+0.04,0.5,0.115,Shaper.SATIN_STEEL,Art.IRON)
	s.pop()
	# 运动场围栏、草料、水槽
	for q in [[YARD.position,Vector2(YARD.position.x,YARD.end.y)],[YARD.position,Vector2(YARD.end.x,YARD.position.y)],[Vector2(YARD.end.x,YARD.position.y),YARD.end],[Vector2(YARD.position.x,YARD.end.y),Vector2(-1.6,YARD.end.y)],[Vector2(1.6,YARD.end.y),YARD.end]]: Art.fence(s,q[0],q[1],1.35)
	for x: float in [-1.6,1.6]: Art.fence(s,Vector2(x,-21),Vector2(x,-17.6),1.35)
	Art.trough(s,Vector3(-8,0,-36.4),Vector3(-1,0.6,-35.6))
	s.quad(Vector3(-7.9,0.52,-36.3),Vector3(-1.1,0.52,-36.3),Vector3(-1.1,0.52,-35.7),Vector3(-7.9,0.52,-35.7),Vector3.UP,Shaper.GLOSS,Color("4f6a70"))
	for i in 5:
		s.push(Transform3D(Basis(Vector3.RIGHT,PI/2),Vector3(16+1.35*(i%3),0.62+1.1*(i/3),-14+0.1*(i%2))))
		s.tube(Vector3(0,-0.6,0),Vector3(0,0.6,0),0.62,0.62,16,Shaper.STRAW,s.vary(Art.STRAW,0.08),true)
		s.pop()
	s.col(15.3,0,-14.7,19.4,1.3,-13.3)
	# 产房：三面矮墙、厚草垫；旁边一圈小牛栏
	s.at(PEN.x,0,PEN.z)
	s.box(-2.6,0,-2.6,2.6,0.12,2.6,Shaper.STRAW,Art.STRAW)
	s.solid_box(-2.8,0,-2.8,2.8,1.4,-2.6,Shaper.PLANK,Color("8a6a48"))
	s.solid_box(-2.8,0,-2.6,-2.6,1.4,2.6,Shaper.PLANK,Color("8a6a48"))
	for x: float in [-2.7,2.7]: for z: float in [-2.7,2.6]: s.solid_box(x-0.07,0,z-0.07,x+0.07,2.6,z+0.07,Shaper.WOOD,Art.WOOD)
	s.solid_box(-3.1,2.6,-3.1,3.1,2.7,3.0,Shaper.METAL,Color("4d7fa8"))
	s.pop()
	for q in [[Vector2(-20,-19),Vector2(-14,-19)],[Vector2(-20,-19),Vector2(-20,-14)],[Vector2(-14,-19),Vector2(-14,-14)],[Vector2(-20,-14),Vector2(-14,-14)]]: Art.fence(s,q[0],q[1],1.0)
	# 挂工装的钩子
	s.box(-3.6,1.5,-3.72,-2.0,1.58,-3.66,Shaper.WOOD,Art.WOOD)
	for i in 3: s.box(-3.5+i*0.5,0.75,-3.86,-3.12+i*0.5,1.5,-3.72,Shaper.CLOTH,Color("5c7a56"))
	put(s,"牧场",0)
	sign_("奶　　厅",Vector3(0,2.85,-3.36),0.55,Color("2f5f86"),0,90)
	_gate = Node3D.new()
	add_child(_gate)
	_gate.position = GATE
	_gate.add_child(Art.show(Art.gate(3.0),90))
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	cs.shape.size = Vector3(3.0,1.3,0.1)
	cs.position = Vector3(1.5,0.65,0)
	wall.add_child(cs)
	_gate.add_child(wall)
	spot(Vector3(1.5,0.1,0),Vector3(3.0,1.2,0.4),func() -> String: return "关上栏门" if want_open else "打开栏门，放牛进奶厅",func() -> void:
		want_open = not want_open
		Foley.play(_gate,Foley.WOOD),_gate)
	spot(Vector3(-2.8,0.6,-3.85),Vector3(1.7,1.1,0.4),func() -> String: return job.post.locker_words() if farm.duty=="牧场" or not job.post.hiring() else "乌兰的工装　先跟她谈",func() -> void: farm.wear("牧场"))
	for i in STALLS.size(): _stall(i)
	for i in HERD:
		var c := Cow.new()
		var made := Art.make_cow(i)
		c.node = made[0]
		c.head = made[1]
		c.legs = made[2]
		c.tail = made[3]
		c.at = YARD.position+Vector2(4+(i%3)*7.5,4+(i/3)*7)
		c.yaw = i*1.7
		add_child(c.node)
		cows.append(c)
		var body := AnimatableBody3D.new()   # 牛是实的，人挤不过去
		body.sync_to_physics = false
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3(0.7,1.4,1.9)
		shape.position.y = 0.75
		body.add_child(shape)
		c.node.add_child(body)
	_calf_spot = spot(PEN+Vector3(0.0,0.1,1.2),Vector3(1.6,1.0,1.4),_birth_words,_birth_use)
	truck.setup(self)
	_tank_gauge()
	_care_station()
	refresh()

func _tank_gauge() -> void:
	var s := Shaper.quick(954)
	s.box(-0.043,0,0.0,0.043,0.91,0.03,Shaper.PAINT,Color("438997"))
	_tank_column = put(s,"奶罐液位",55)
	_tank_column.position = GAUGE+Vector3(-0.045,0.47,0.091)
	plaque("待运奶量",GAUGE+Vector3(0,1.53,0.087),0.127,0.61,Color("39717b"))
	_tank_readout = sign_("",GAUGE+Vector3(0,0.32,0.10),0.122,Color("eff4e7"),0,35)
	_update_tank_gauge()

func _update_tank_gauge() -> void:
	var kg := maxi(0,roundi(float(book().milk.tank)+Book.Supply.available(player.life,"farm_milk","milk_raw")))
	if kg==_tank_kg: return
	_tank_kg = kg
	_tank_column.scale.y = clampf(kg/(Book.COW*HERD*2),0.01,1.0)
	_tank_readout.text = "%d 公斤"%kg

func _stall(i: int) -> void:
	var x: float = STALLS[i]
	var jar := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = 0.1
	tube.bottom_radius = 0.1
	tube.height = 0.7
	var g := StandardMaterial3D.new()
	g.albedo_color = Color(0.85,0.93,0.96,0.24)
	g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	g.roughness = 0.05
	tube.material = g
	jar.mesh = tube
	add_child(jar)
	jar.position = Vector3(x+1.3,1.27,STALL_Z-0.75)
	var fill := MeshInstance3D.new()
	var white := CylinderMesh.new()
	white.top_radius = 0.09
	white.bottom_radius = 0.09
	white.height = 1
	var w := StandardMaterial3D.new()
	w.albedo_color = Color("f6f2e6")
	white.material = w
	fill.mesh = white
	fill.hide()
	add_child(fill)
	var cups := Art.show(Art.kept("奶杯",func(s: Shaper) -> void:
		for a: float in [-0.08,0.08]: for b: float in [-0.09,0.09]:
			s.tube(Vector3(a,0.46,b),Vector3(a*0.9,0.3,b*0.9),0.026,0.028,10,Shaper.CHROME,Color("c8d0d4"),true)
			s.path([Vector3(a*0.9,0.3,b*0.9),Vector3(a*0.5,0.2,b*0.5),Vector3(0,0.22,0)],0.01,6,Shaper.PLAIN,Color("1d1f22"))
		s.tube(Vector3(0,0.17,0),Vector3(0,0.25,0),0.07,0.07,14,Shaper.CHROME,Color("c8d0d4"),true)
		s.path([Vector3(0,0.19,0),Vector3(0.5,0.1,-0.1),Vector3(1.05,0.3,-0.3),Vector3(1.28,0.88,-0.42)],0.016,7,Shaper.PLAIN,Color("1d1f22"))),30)
	cups.hide()
	add_child(cups)
	var lamp_s := Shaper.quick(953)
	lamp_s.box(-0.14,-0.14,-0.055,0.14,0.14,0.055,Shaper.METAL,Dress.STEEL)
	var lamp_at := Vector3(x+1.3,1.91,STALL_Z-0.75)
	put(lamp_s,"奶位信号盒",48).position = lamp_at
	var signal_mesh := SphereMesh.new()
	signal_mesh.radius = 0.075
	signal_mesh.height = 0.15
	var signal_node := MeshInstance3D.new()
	signal_node.mesh = signal_mesh
	var signal_mat := StandardMaterial3D.new()
	signal_mat.roughness = 0.48
	signal_mat.emission_enabled = true
	signal_mat.emission_energy_multiplier = 0.6
	signal_node.material_override = signal_mat
	add_child(signal_node)
	signal_node.position = lamp_at+Vector3(0,0,0.075)
	var q := {cow=null,step=0,t=0.0,over=0.0,fill=fill,cups=cups,kick=false,signal_mat=signal_mat,signal_state=-1}
	_stall_signal(q)
	q.handle = spot(Vector3(x+0.55,0.3,STALL_Z-0.3),Vector3(0.75,0.85,1.1),_milk_words.bind(i),_milk_use.bind(i))
	stalls.append(q)

func staff() -> void:
	boss = person("乌兰",true,"农工",38,Vector3(3.2,0.04,-5.0),PI,func() -> String: return boss_words("乌兰") if book().owed.get("乌兰",0)>0 else job.words(),func() -> void:
		if not settle(boss): job.post.meet())
	job.paper(Vector3(5.75,1.65,-3.36),0,"招　工","牧场工　满十八岁\n底薪 45　挤一头算一头\n进奶厅找乌兰")
	driver = person("老胡",false,"搬家师傅",49,Vector3(19.9,0.03,-1.0),PI/2,func() -> String: return "跟老胡说话",func() -> void:
		farm.say("老胡：一天两趟，往水岸乳品厂送。五十多公里，奶可不等人",5))
	driver.shift = Vector2(0,24)
	driver.here = func() -> bool: return truck.state=="停"

func hint() -> String:
	if truck.state=="停" and truck.step!="完": return {"接":"奶罐车到了。罐子南头钩子上有奶管，拿去接到车尾","开":"接牢了，回奶罐那头开阀","灌":"看着数，到一百就关阀","拔":"去车尾把奶管拔下来","挂":"奶管挂回钩子上，别拖地上"}[truck.step]
	if _due(): return "西头产房那头要生了，快过去搭把手！"
	if range(cows.size()).all(_milked): return "这一轮都挤完了，%s"%("下午四点后再挤第二遍" if farm.day.hour<16 else "明早再来")
	return "把北边栏门打开，绕到牛后头往奶厅赶。进了牛位先擦洗，再套杯"

# ───────── 挤奶 ─────────
func _round() -> String: return "早奶" if farm.day.hour<16 else "晚奶"
func _milked(i: int) -> bool: return i in today().get(_round(),[])

func _milk_words(i: int) -> String:
	var q: Dictionary = stalls[i]
	if q.cow==null or q.step==0: return ""
	if q.step==4 and farm.empty(): return "解开颈枷，放它回去"
	if not farm.on("牧场"): return "换了工装才能碰牛"
	if not farm.empty(): return ""
	match q.step:
		1: return farm.bar("擦洗乳房") if farm.holding(q.handle) else "按住　拿温毛巾擦洗"
		2: return "套上奶杯"
		3: return "奶流得正旺　%d 成"%floori(q.t/FLOW*10) if q.t<FLOW else "奶流细了　摘杯"
	return ""

func _milk_use(i: int) -> void:
	var q: Dictionary = stalls[i]
	if q.cow==null or not farm.empty() or q.step!=4 and not farm.on("牧场"): return    # 试工只挤一头，挤完也得放它走
	match q.step:
		1: farm.hold(q.handle,2.2,func() -> void: q.step = 2,func(_k: int) -> void: Foley.play(self,Foley.SPLASH,-14.0,1.3,q.handle.position),0.7)
		2:
			q.step = 3
			q.t = 0.0
			q.over = 0.0
			q.kick = false
			q.cups.show()
			Foley.play(self,Foley.PUMP,-10.0,1.2,q.handle.position)
		3:
			if q.t<FLOW: return farm.say("还没挤净呢，奶柱还在涨")
			_unhook(i)
		4: _release(i)

func _unhook(i: int) -> void:
	var q: Dictionary = stalls[i]
	q.cups.hide()
	q.step = 4
	var k := cows.find(q.cow)
	var t := today()
	if not t.has(_round()): t[_round()] = []
	if k in t[_round()]: return
	t[_round()].append(k)
	var kg:=Book.DairyCare.collect(book(),farm.day.date)
	book().milk.tank += kg
	farm.owe("乌兰","挤完一头，%d公斤"%kg if not q.kick else "杯挂久了，牛烦得踢了一脚，这头算一半",0.55*(0.5 if q.kick else 1.0),1.3)

func _release(i: int) -> void:
	var q: Dictionary = stalls[i]
	var c: Cow = q.cow
	c.stall = -1
	c.road = [Vector2(STALLS[i],-13),Vector2(STALLS[i],-15.6),Vector2(0,-16.2),Vector2(0,-23.5)]
	q.cow = null
	q.step = 0
	q.fill.hide()
	want_open = true

func _stall_signal(q: Dictionary) -> void:
	# 黄：待擦洗/套杯。蓝：正在集奶。绿：可摘杯或解枷。
	var stage: int = 4 if q.step==3 and q.t>=FLOW else q.step
	if stage==q.signal_state: return
	q.signal_state = stage
	var color := [Color("3a413e"),Color("ecaf54"),Color("ecaf54"),Color("54a6d1"),Color("77bc72")][stage] as Color
	q.signal_mat.albedo_color = color
	q.signal_mat.emission = color if stage>0 else Color.BLACK

func _tick_stall(i: int, dt: float) -> void:
	var q: Dictionary = stalls[i]
	_stall_signal(q)
	if q.step==3:
		q.t = minf(q.t+dt,FLOW)
		q.fill.show()
		var h: float = 0.03+0.62*q.t/FLOW
		q.fill.scale = Vector3(1,h,1)
		q.fill.position = Vector3(STALLS[i]+1.3,0.92+h/2,STALL_Z-0.75)
		if q.t>=FLOW:
			q.over += dt
			if q.over>18:
				q.kick = true
				q.cow.flick = 1.0
				Foley.play(self,Foley.HIT,-8.0,1.0,q.handle.position)
				_unhook(i)
	if q.cow: q.cups.position = Vector3(q.cow.at.x,0,q.cow.at.y-0.43)

# ───────── 牛 ─────────
func _tick_cow(i: int, dt: float) -> void:
	var c := cows[i]
	var me := Vector2(mine().x,mine().z)
	var away := c.at-me
	var goal := Vector2.INF
	var pace := 0.0
	if c.road:
		goal = c.road[0]
		pace = 1.25
		if c.at.distance_to(goal)<0.25:
			c.road.pop_front()
			if c.road.is_empty():
				if c.stall>=0 and stalls[c.stall].step==0:
					stalls[c.stall].step = 1
					Foley.animal(c.node,Foley.MOO,0.94+0.03*(i%5))
				elif c.stall<0: c.wait = 6.0
			goal = Vector2.INF
	elif c.stall>=0: pass
	elif HALL.has_point(c.at) or LANE.has_point(c.at) and c.at.y>-19.5:   # 进了奶厅，自己认牛位
		var free := -1
		for k in stalls.size(): if stalls[k].cow==null: free = k
		if free>=0 and not _milked(i) and farm.on("牧场"):
			c.stall = free
			stalls[free].cow = c
			c.road = [Vector2(STALLS[free],-15.4),Vector2(STALLS[free],STALL_Z)]
		else: c.road = [Vector2(0,-16.6),Vector2(0,-24)]
	elif away.length()<4.2 and farm.on("牧场") and not _milked(i) and farm.empty():   # 你一靠近就往前挪；栏门开着就往门口走
		pace = 1.5
		goal = c.at+away.normalized()*2.5
		if want_open and me.y<c.at.y+0.5: goal = Vector2(0,-19) if absf(c.at.x)<1.3 and c.at.y>-24 else Vector2(0,-22.6)
		c.wait = 1.5
	else:
		c.wait -= dt
		if c.wait<0:
			c.wait = randf_range(5,14)
			if c.wait > 12.5: Foley.animal(c.node,Foley.MOO,0.94+0.03*(i%5))
			c.goal = YARD.grow(-1.8).position+Vector2(randf(),randf())*YARD.grow(-1.8).size if randf()<0.6 else Vector2.INF
		if c.goal.is_finite():
			if c.at.distance_to(c.goal)<0.4: c.goal = Vector2.INF
			else:
				goal = c.goal
				pace = 0.6
	c.speed = move_toward(c.speed,pace if goal.is_finite() else 0.0,dt*1.6)
	if goal.is_finite() and c.speed>0.02:
		var d := goal-c.at
		var turn := atan2(-d.x,-d.y)
		c.yaw = rotate_toward(c.yaw,turn,dt*1.9)
		var step := d.limit_length(c.speed*dt)*clampf(cos(angle_difference(c.yaw,turn))+0.15,0.05,1)
		var to := c.at+step
		for o in cows:
			if o==c or c.road: continue
			var gap := to-o.at
			if gap.length()<1.7: to += gap.normalized()*(1.7-gap.length())*0.3
		if c.road or _free(to): c.at = to
		elif _free(Vector2(to.x,c.at.y)): c.at.x = to.x
		elif _free(Vector2(c.at.x,to.y)): c.at.y = to.y
		else: c.goal = Vector2.INF
		c.phase += dt*c.speed*2.6
	elif c.stall>=0: c.yaw = rotate_toward(c.yaw,PI,dt*2.0)
	c.flick = maxf(0,c.flick-dt*2)
	c.node.position = Vector3(c.at.x,0.03,c.at.y)
	c.node.rotation.y = c.yaw
	var swish := pow(0.5+0.5*sin(farm.clock*0.63+i*2.4),8)
	c.tail.rotation.z = sin(farm.clock*6.4+i)*swish*0.55
	c.tail.rotation.x = 0.10*sin(c.phase)+0.12*swish
	var sw := minf(1,c.speed)*0.42
	for k in 4: c.legs[k].rotation.x = sin(c.phase+[0.0,PI,PI,0.0][k])*sw+(0.9*c.flick if k==2 else 0.0)
	var graze: bool = c.stall>=0 and c.road.is_empty() or c.wait>4 and c.speed<0.05
	c.head.rotation.x = lerpf(c.head.rotation.x,-0.5+0.08*sin(farm.clock*3+i) if graze else 0.05*sin(farm.clock+i),1-exp(-dt*2))
	c.head.rotation.y = 0.12*sin(farm.clock*0.7+i*2.0)

func _free(p: Vector2) -> bool:
	return YARD.grow(-1.0).has_point(p) or want_open and Rect2(-0.9,-23,1.8,7).has_point(p)

func tick(dt: float) -> void:
	_update_tank_gauge()
	_update_care_board()
	open = move_toward(open,float(want_open),dt*1.4)
	_gate.rotation.y = open*1.75
	for i in cows.size(): _tick_cow(i,dt)
	for i in stalls.size(): _tick_stall(i,dt)
	_tick_birth(dt)
	truck.tick(dt)

func leave() -> void:
	truck.leave()
	for i in stalls.size():
		var q: Dictionary = stalls[i]
		if q.cow:
			q.cow.stall = -1
			q.cow.road.clear()
			q.cow.at = YARD.get_center()+Vector2(i*3-4,0)
		q.cow = null
		q.step = 0
		q.fill.hide()
		q.cups.hide()
	for c in cows: if not YARD.has_point(c.at):
		c.at = YARD.get_center()
		c.road.clear()
	want_open = false
	if _birth and _birth.stage!="完": _birth = {}

# ───────── 接生 ─────────
## 每四天一头，早上八点到晚上八点之间
func _due() -> bool: return farm.day.date%4==0 and farm.day.hour>=8 and farm.day.hour<20 and not today().get("接生",false)

func refresh() -> void:
	_update_tank_gauge()
	for k in _kids: k[0].queue_free()
	_kids.clear()
	for i in mini(book().calves,4):
		var made := Art.make_cow(i+1,0.5)
		add_child(made[0])
		made[0].position = Vector3(-18.6+1.3*i,0.02,-16.5+1.2*(i%2))
		made[0].rotation.y = i*1.9
		_kids.append(made)

func _pushing() -> bool: return fposmod(_phase,5.2)<2.7

func _birth_words() -> String:
	if not _due() or _dam.is_empty(): return ""
	if not farm.empty(): return "腾出手来"
	if _birth.get("stage","")=="擦": return farm.bar("拿干草擦身子") if farm.holding(_calf_spot) else "按住　拿干草给小牛擦干"
	var word := "母牛在使劲" if _pushing() else "母牛在喘气　先松手"
	return "%s　%s"%["往外拉" if _pushing() else "歇一歇",word]

func _birth_use() -> void:
	if not _due() or not farm.empty(): return
	if _birth.get("stage","")=="擦":
		farm.hold(_calf_spot,2.6,_born,func(_k: int) -> void: Foley.play(self,Foley.SWEEP,-12.0,1.4,PEN),0.5)
	elif _birth.is_empty(): _birth = {out=0.0,stage="拉",told=false}

func _tick_birth(dt: float) -> void:
	_phase += dt
	for i in _kids.size():
		var k: Array = _kids[i]
		k[1].rotation.x = -0.35*maxf(0,sin(farm.clock*0.5+i*2))
		k[1].rotation.y = 0.3*sin(farm.clock*0.8+i)
	var due := _due()
	if due and _dam.is_empty():
		_dam = Art.make_cow(2)
		add_child(_dam[0])
		_dam[0].position = PEN+Vector3(0,-0.5,-0.6)
		_dam[0].rotation = Vector3(0,0,0.12)
		for l in _dam[2]:
			l.scale.y = 0.45
			l.rotation.z = 0.5
		_calf = Art.make_cow(1,0.45)
		add_child(_calf[0])
		_calf[0].hide()
		if farm.on("牧场"): farm.say("乌兰在喊：产房那头要生了，来个人！",5)
	elif not due and _dam:
		_dam[0].queue_free()
		_calf[0].queue_free()
		_dam = []
		_calf = []
		_birth = {}
	if _dam.is_empty(): return
	var push := _pushing()
	_dam[0].scale = Vector3.ONE*(1+0.02*sin(farm.clock*(9 if push else 3)))
	_dam[1].rotation.x = -0.25 if push else -0.6
	if _birth.is_empty() or _birth.stage!="拉": return
	if farm.pressing() and player.target==_calf_spot:
		if push:
			_birth.out += dt/7.5
			_birth.told = false
		else:
			_birth.out = maxf(0,_birth.out-dt*0.05)
			if not _birth.told:
				_birth.told = true
				farm.say("乌兰：别硬拽！等它使劲再拉",3)
	_calf[0].visible = _birth.out>0.02
	_calf[0].position = PEN+Vector3(0,0.02,0.1+0.95*_birth.out)
	_calf[0].rotation = Vector3(0,PI,0.0)
	for l in _calf[2]: l.rotation.x = 1.2
	if _birth.out>=1:
		_birth.stage = "擦"
		farm.say("出来了！是头小花牛　快拿干草给它擦干",4)

func _born() -> void:
	Foley.play(self,Foley.MOO,-10.0,1.55,PEN,&"Yard")
	today()["接生"] = true
	book().calves = mini(book().calves+1,99)
	_birth = {}
	farm.owe("乌兰","小牛站起来了，晃晃悠悠找奶吃",1.8,1.6)
	refresh()

func coop_need() -> bool:
	return Book.DairyCare.status(book(),farm.day.date).feed<2 and not farm.on("牧场") and cows.any(func(c): return c.stall<0 and c.road.is_empty() and YARD.has_point(c.at))

func coop_perform(_assisted: bool) -> bool:
	if not coop_need(): return false
	# 饲草是在运动场的外侧饲喂位送到，不影响玩家正在奶厅赶牛、挤奶。
	_feed_cows()
	return Book.DairyCare.record(book(),farm.day.date,"feed")

func _feed_cows()->void:
	for i in cows.size():
		var c := cows[i]
		if c.stall>=0 or not c.road.is_empty() or not YARD.has_point(c.at): continue
		c.goal = Vector2(-10.0+float(i%2)*2.1,-28.2-float(i/2)*2.1)
		c.wait = 12.0
	Foley.play(self,Foley.CLOTH,-10.0,0.9,Vector3(-12.2,0,-29.4))

# 实景养护：付费饲草搬到料槽、运动场水槽、奶厅排水口清洁。
func _care_station() -> void:
	var s:=Shaper.quick()
	s.box(14.0,0,-16.8,15.2,.2,-15.8,Shaper.WOOD,Art.WOOD)
	s.box(13.9,.2,-16.7,15.3,1.7,-16.5,Shaper.WOOD,Art.WOOD)
	Art.trough(s,Vector3(-11.3,0,-29.6),Vector3(-9.7,.5,-28.5))
	put(s,"牧场饲料架",43)
	_feed_prop=Art.show(Art.load_mesh("草"),40)
	add_child(_feed_prop);_feed_prop.position=Vector3(14.6,.2,-16.1)
	_feed_trough=Art.show(Art.load_mesh("草"),40)
	add_child(_feed_trough);_feed_trough.position=Vector3(-10.5,.33,-29.05);_feed_trough.scale=Vector3(1.5,.5,1.5)
	_care_board=sign_("",Vector3(14.6,1.4,-16.44),.11,Color("fff0ca"),0,40)
	spot(Vector3(14.6,.2,-16.1),Vector3(1.15,1.0,.75),_feed_words,_buy_feed)
	spot(Vector3(-10.5,.1,-28.9),Vector3(1.1,.65,1.1),func()->String:return "把饲草放进料槽" if farm.holds("牧场饲草") else "",_feed_use)
	_water_spot=spot(Vector3(-4.5,.2,-35.4),Vector3(1.4,.75,.4),func()->String:return farm.bar("添满水槽") if farm.holding(_water_spot) else "按住　添满水槽" if farm.empty() and not Book.DairyCare.status(book(),farm.day.date).water else "",func()->void:
		farm.hold(_water_spot,2.0,func()->void:_care_done("water"),func(_k:int)->void:Foley.play(self,Foley.SPLASH),.5))
	_clean_spot=spot(Vector3(10.9,.1,-12),Vector3(.8,.65,.45),func()->String:return farm.bar("清理奶厅排水沟") if farm.holding(_clean_spot) else "按住　清理奶厅排水沟" if farm.empty() and not Book.DairyCare.status(book(),farm.day.date).clean else "",func()->void:
		farm.hold(_clean_spot,2.5,func()->void:_care_done("clean"),func(_k:int)->void:Foley.play(self,Foley.SWEEP),.5))
	_update_care_board()

func _feed_words()->String:
	var r:=Book.DairyCare.status(book(),farm.day.date)
	if not farm.empty():return ""
	if r.paid:return "今日自费草料已领"
	if r.feed>=2:return "今日饲草已足"
	return "购买一袋饲草 ¥%d"%Book.DairyCare.FEED_COST

func _buy_feed()->void:
	var r:=Book.DairyCare.status(book(),farm.day.date)
	if not farm.empty() or r.paid or r.feed>=2 or player.life.data.cash<Book.DairyCare.FEED_COST:return
	if not farm.take({kind="牧场饲草",title="自费牧场饲草",mesh=Art.load_mesh("草"),two=true,feed_day=farm.day.date}):return
	if not Book.DairyCare.buy(book(),farm.day.date,player.life):farm.clear()

func _feed_use()->void:
	if not farm.holds("牧场饲草"):return
	if farm.hand.get("feed_day",-1)!=farm.day.date or not Book.DairyCare.record(book(),farm.day.date,"feed"):
		farm.clear();farm.say("已过期或饲槽已满，不能追加养护。");return
	farm.clear()
	_feed_cows()
	farm.say("饲料已添，下一头实际挤奶按恢复后的牛群状态产奶。")

func _care_done(what:String)->void:
	if Book.DairyCare.record(book(),farm.day.date,what):farm.say("照料完成，牛群状态已有恢复。")

func _update_care_board()->void:
	if not _care_board:return
	var r:=Book.DairyCare.status(book(),farm.day.date)
	_feed_prop.visible=not r.paid and r.feed<2
	_feed_trough.visible=r.feed>0
	var words:="牧场养护 %d%%　每头 %dkg\n饲草 %d/2　清洁 %s　饮水 %s\n累计投入 ¥%d　产奶 %dkg"%[r.health,Book.DairyCare.yield_kg(book(),farm.day.date),r.feed,"已做" if r.clean else "待做","已做" if r.water else "待做",r.spent,r.produced]
	if _care_board.text!=words:_care_board.text=words
