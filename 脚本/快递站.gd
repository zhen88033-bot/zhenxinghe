extends Node3D
## 枕星驿站：星华广场西北角、星华大街边上。快递到这儿等人来取，外卖骑手在门口等单，去商场那三家店的货由门口的无人配送车送。
## 坐标是站里自己的：z 朝马路为正，原点在门口正中的地面。取件码是 货架-层-号，货架从左往右数，层从下往上数。
const Carry := preload("res://脚本/搬货.gd")
const Actor := preload("res://脚本/旅人.gd")
const Parts := preload("res://脚本/楼房细部.gd")
const Bikes := preload("res://脚本/两轮车.gd")
const Sound := preload("res://脚本/东院生气.gd")
const NAME := "枕星驿站"
const SITE := Transform3D(Basis(Vector3(-0.935897,0,0.352274),Vector3.UP,Vector3(-0.352274,0,-0.935897)),Vector3(-175,0,72))
const TOP := 0.18
const W := 6.0       # 半宽
const D := 8.0       # 深
const H := 3.5
const ORANGE := Color("e07b2a")
const NAVY := Color("2b3346")
const PALE := Color("eeece4")
const GREY := Color("a3a9ad")
const GATE := Vector3(3.3,TOP,-1.9)     # 出库仪
const ROBOT := Vector3(-4.6,0.16,2.6)   # 无人配送车停这儿
const KEEPER := Vector3(4.6,TOP,-3.4)

var system
var player: Player
var slots := {}          # 取件码 -> [箱子, 把手]
var keeper: Actor
var _beep: AudioStreamPlayer3D
var _pose := 0.0
var _awake := true

func _init() -> void:
	name = NAME

static func lot() -> Transform3D: return SITE*Transform3D(Basis.IDENTITY,Vector3(0,0,-D/2+1.2))

func build() -> void:
	var s := Shaper.new(71)
	s.solid_box(-W-0.4,-0.2,-D-0.4,W+0.4,TOP,3.6,Shaper.SLAB,Color("b7b3a8"))
	s.at(0,TOP,0)
	s.box(-W,0,-D,W,0.012,0,Shaper.FLOOR_TILE,Color("d6d2c6"))
	s.wall_x(-W,W,-0.1,0.2,0,H,[[-5.4,-1.3,0.5,2.7],[-0.9,0.9,0,2.5],[1.3,5.4,0.5,2.7]],Shaper.PAINT,PALE)
	s.wall_x(-W,W,-D+0.1,0.2,0,H,[],Shaper.PAINT,PALE)
	for x: float in [-W+0.1,W-0.1]: s.wall_z(-D+0.2,-0.2,x,0.2,0,H,[],Shaper.PAINT,PALE)
	for q in [[-5.4,-1.3],[1.3,5.4]]:
		s.glass(Vector3(q[0],0.5,-0.1),Vector3(q[1],0.5,-0.1),Vector3(q[1],2.7,-0.1),Vector3(q[0],2.7,-0.1),Vector3.BACK)
		s.col(q[0],0.5,-0.13,q[1],2.7,-0.07)
		for k in 4: s.box(lerpf(q[0],q[1]-0.06,k/3.0),0.5,-0.15,lerpf(q[0],q[1]-0.06,k/3.0)+0.06,2.7,-0.05,Shaper.PAINT,NAVY)
	s.solid_box(-W-0.25,H,-D-0.25,W+0.25,H+0.25,0.25,Shaper.CONCRETE,Color("c5c2ba"))
	s.box(-W-0.05,2.78,0.0,W+0.05,3.72,0.22,Shaper.PAINT,ORANGE)
	s.box(-W-0.05,2.7,0.0,W+0.05,2.78,0.26,Shaper.GLOSS,NAVY)
	s.solid_box(-W-0.1,2.62,0.2,W+0.1,2.7,1.5,Shaper.PAINT,NAVY)
	# 三排货架，靠后墙；层从下往上
	for r in 3:
		var x := rack_x(r)
		for e: float in [-1.45,1.4]: for z: float in [-7.7,-7.05]: s.box(x+e,0,z,x+e+0.05,2.35 if z<-7.5 else 2.75,z+0.05,Shaper.PAINT,NAVY)
		for t in 3: s.box(x-1.45,0.3+t*0.68,-7.7,x+1.45,0.34+t*0.68,-7.0,Shaper.PAINT,GREY)
		s.box(x-1.45,2.4,-7.05,x+1.45,2.75,-7.0,Shaper.PAINT,ORANGE)
		s.col(x-1.45,0,-7.7,x+1.45,2.2,-7.3)
	# 墙裙、后墙外头的色带和高窗
	for x: float in [-W+0.2,W-0.21]: s.box(x,0,-D+0.2,x+0.01,1.1,-0.2,Shaper.PAINT,ORANGE.lightened(0.55))
	s.box(-W,2.9,-D-0.02,W,3.2,-D,Shaper.PAINT,ORANGE)
	s.box(-W,0,-D-0.02,W,0.5,-D,Shaper.CONCRETE,GREY)
	for x: float in [-4.0,0.0,4.0]:
		s.box(x-0.95,1.65,-D-0.05,x+0.95,2.6,-D-0.02,Shaper.PAINT,NAVY)
		s.box(x-0.87,1.73,-D-0.06,x+0.87,2.52,-D-0.05,Shaper.GLOSS,Color("7f9fae"))
	s.box(-5.6,0.02,-3.1,1.9,0.022,-3.0,Shaper.PLAIN,ORANGE)   # 取件排队线
	# 柜台、电脑、秤；出库仪
	s.solid_box(3.9,0,-2.9,5.7,0.98,-2.2,Shaper.WOOD,Color("a97c50"))
	s.box(3.85,0.98,-2.95,5.75,1.03,-2.15,Shaper.PAINT,PALE)
	s.box(4.9,1.12,-2.5,5.5,1.52,-2.46,Shaper.PLAIN,Color("16181b"))
	s.box(4.92,1.14,-2.515,5.48,1.5,-2.5,Shaper.SCREEN,Color("7fc4d8"))
	s.box(4.0,1.03,-2.8,4.5,1.1,-2.35,Shaper.METAL,GREY)
	s.solid_box(GATE.x-0.22,0,GATE.z-0.2,GATE.x+0.22,1.05,GATE.z+0.2,Shaper.PAINT,ORANGE)
	s.box(GATE.x-0.2,1.05,GATE.z-0.02,GATE.x+0.2,1.5,GATE.z+0.03,Shaper.PLAIN,Color("16181b"))
	s.box(GATE.x-0.18,1.08,GATE.z-0.035,GATE.x+0.18,1.47,GATE.z-0.02,Shaper.SCREEN,Color("8fd6a0"))
	# 门口：骑手的板凳、快递柜
	s.solid_box(1.8,0,1.9,3.4,0.42,2.3,Shaper.WOOD,Color("a97c50"))
	s.solid_box(-3.4,0,0.05,-1.6,2.0,0.6,Shaper.PAINT,PALE)
	for i in 4: for j in 5: s.box(-3.36+i*0.44,0.1+j*0.38,0.6,-2.96+i*0.44,0.45+j*0.38,0.615,Shaper.GLOSS,NAVY if (i+j)%3 else ORANGE)
	s.pop()
	add_child(s.build("站房"))
	var words := Parts.letters("枕 星 驿 站",0.62,Color("fff6dc"),260)
	add_child(words)
	words.position = Vector3(0,TOP+3.0,0.24)
	Carry.text(self,"取件请扫码出库",GATE+Vector3(0,1.62,-0.03),0.13,NAVY,PI)
	Carry.text(self,"收 件   寄 件   外 卖 自 提",Vector3(0,TOP+2.95,-0.22),0.26,NAVY,PI)
	for r in 3:
		Carry.text(self,"%d 号架" % (r+1),Vector3(rack_x(r),TOP+2.5,-6.99),0.24,Color.WHITE)
		for t in 3: for n in 4: _slot("%d-%d-%02d" % [r+1,t+1,n+1],slot_at(r,t,n))
	Carry.handle(self,GATE,Vector3(0.6,1.6,0.6),_scan_words,_scan)
	keeper = Actor.new()
	keeper.gear = false
	keeper.grown("物流员",true,29,34,false)
	add_child(keeper)
	keeper.position = KEEPER
	for g: Node in keeper.find_children("*","GeometryInstance3D",true,false): g.visibility_range_end = 60
	Carry.handle(self,KEEPER,Vector3(0.7,1.85,0.7),func() -> String: return system.keeper_words() if system else "",func() -> void: system.ask_keeper())
	for i in 2:   # 门口停着的外卖车
		var bike := MeshInstance3D.new()
		bike.mesh = Bikes.machine("踏板",false)
		bike.set_instance_shader_parameter("coat",Color("f2b51d"))
		add_child(bike)
		bike.position = Vector3(3.8+i*0.95,TOP,2.6)
		bike.rotation.y = 0.35
		bike.visibility_range_end = 120
		var crate := MeshInstance3D.new()
		crate.mesh = Bikes.crate()
		crate.set_instance_shader_parameter("coat",Color("f2b51d"))
		bike.add_child(crate)
	for x: float in [-3,3]:
		var l := OmniLight3D.new()
		l.position = Vector3(x,TOP+3.1,-4)
		l.omni_range = 7
		l.light_energy = 1.5
		l.light_color = Color("fff4e2")
		l.distance_fade_enabled = true
		l.distance_fade_begin = 60
		l.distance_fade_length = 20
		add_child(l)
	_beep = AudioStreamPlayer3D.new()
	_beep.stream = _tone()
	_beep.unit_size = 4
	_beep.position = GATE+Vector3.UP
	add_child(_beep)
	_zone()

func _zone() -> void:
	var a := Area3D.new()
	a.name = NAME
	a.add_to_group("地名",true)
	a.collision_layer = 0
	a.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(W*2+4,10,D+7)
	cs.shape = box
	a.add_child(cs)
	add_child(a)
	a.position = Vector3(0,4,-2.5)

static func _tone() -> AudioStreamWAV:
	var rate := 16000
	var out := PackedFloat32Array()
	for i in int(rate*0.22):
		var t := float(i)/rate
		out.append(sin(TAU*(1320.0 if t<0.1 else 1760.0)*t)*sin(PI*fposmod(t,0.11)/0.11)*0.5)
	return Sound._pack(out,rate,false)

static func rack_x(r: int) -> float: return -4.1+r*3.3
static func slot_at(r: int, t: int, n: int) -> Vector3: return Vector3(rack_x(r)-1.05+n*0.7,TOP+0.34+t*0.68,-7.3)

func _slot(code: String, at: Vector3) -> void:
	var box := Carry.carton(code)
	add_child(box)
	box.position = at
	box.scale = Vector3.ONE*0.92
	slots[code] = [box,Carry.handle(self,at,Vector3(0.5,0.42,0.6),_slot_words.bind(code),_take.bind(code))]

func inside(p: Vector3) -> bool:
	var q := to_local(p)
	return absf(q.x)<W and q.z<0 and q.z>-D and q.y>-1 and q.y<H+1

func _mine(code: String) -> Dictionary:
	for q in system.parcels: if q.code==code and q.state=="到站": return q
	return {}

func _slot_words(code: String) -> String:
	if not system or not slots[code][0].visible: return ""
	var q := _mine(code)
	return "别人的快递  ·  "+code if q.is_empty() else "拿起你的快递  ·  "+code

func _take(code: String) -> void:
	var q := _mine(code)
	if q.is_empty():
		system.say("这件不是你的。你的取件码："+system.codes() if system.codes() else "这儿没有你的快递，手机「网购」里能下单",4)
		return
	var why: String = system.carry.take({kind="快递",title="你的快递",tag=code,q=q,scanned=false,down_words="",down=func() -> void: pass})
	if why: system.say(why,3)
	else: system.say("到门口的出库仪扫一下码",3)
	refresh()

func _scan_words() -> String:
	if not system or system.carry.held.get("kind","")!="快递" or system.carry.held.scanned: return ""
	return "扫码出库"

func _scan() -> void:
	var h: Dictionary = system.carry.held
	if h.get("kind","")!="快递": return
	h.scanned = true
	h.q.state = "取走"
	h.down_words = "拆开快递"
	h.down = system.unbox
	_beep.play()
	system.say("嘀——出库成功。拿到哪儿都行，按 E 拆开",4)

## 架上摆哪些：你的到站的，加上每天换一批的别人的
func refresh() -> void:
	if not system: return
	var mine := {}
	for q in system.parcels: mine[q.code] = q.state
	for code: String in slots:
		var on: bool = mine[code]=="到站" if mine.has(code) else absi(hash([code,system.world.day_night.date]))%10<6
		if system.carry.held.get("kind","")=="快递" and system.carry.held.tag==code: on = false
		slots[code][0].visible = on

func _physics_process(dt: float) -> void:
	if not system: return
	var far := to_local(player.global_position).length()
	var near: bool = system.world.in_city and far<140
	if near!=_awake:
		_awake = near
		keeper.visible = near
		if near: refresh()
	if not near: return
	var h: Dictionary = system.carry.held
	if h.get("kind","")=="快递" and not h.scanned and not inside(player.global_position):
		system.carry.clear()
		refresh()
		_beep.play()
		system.say("站长：哎，还没扫码！我先给你放回架上了",4)
	_pose -= dt
	if _pose>0 or far>60: return
	_pose = 0.05
	keeper.pose(0.4 if far<4 else PI,0,0,false,false)
	keeper.reach(1,Vector3(0.16,1.12,-0.4))
