extends "res://脚本/四轮车.gd"
## 车头朝 +X。铲面与轮拱连成一体，内饰和开门机构沿用双排座驾驶室。
const INK := Color("151c24")
const GUN := Color("344251")
const PLATE := Color("53616b")
const ORANGE := Color("f36a14")
const AMBER := Color("ffb32c")
const SILVER := Color("a8b5be")
const WHITE := Color("ddf6ff")
const RUBBER := Color("202127")
const PAINT := Shaper.CAR_PAINT
const METAL := Shaper.INDUSTRIAL_STEEL
const BLACK := Shaper.PLAIN
const R := .545
const RAKE := -.305
var _beacons: Array[MeshInstance3D] = []
var _tail: MeshInstance3D

func _init() -> void:
	name = "楔形铲车"
	model = name
	max_speed = 40
	acceleration = 6
	grip = 7
	braking = 11
	back_speed = 4
	chase = 3
	collision_layer = 3
	motion_mode = MOTION_MODE_FLOATING
	trim_kind = "越野"
	trim_glass = [Vector3(.944,1.16,0),Vector3(-.52,.56,0)]
	lamp_position = Vector3(1.98,1.15,0)
	var cs := CollisionShape3D.new()
	cs.name = "形状"
	var box := BoxShape3D.new()
	box.size = Vector3(6.98,1.57,2.72)
	cs.shape = box
	cs.position = Vector3(1.08,1.035,0)
	add_child(cs)
	var sound := AudioStreamPlayer3D.new()
	sound.name = "声音"
	sound.stream = preload("res://资源/声音/engine.wav")
	sound.position = Vector3(-1.6,1,0)
	add_child(sound)
	var frame := Node3D.new()
	frame.name = "车架"
	add_child(frame)
	var eye_ := Marker3D.new()
	eye_.name = "眼睛"
	eye_.position = Vector3(-.02,1.35,-.37)
	frame.add_child(eye_)
	var s := Shaper.quick()
	_hull(s)
	_blade(s)
	for d in [-1,1]:
		s.xf = Transform3D(Basis.from_scale(Vector3(1,1,d)),Vector3.ZERO)
		_flank(s)
	_mesh(frame,"车身",s.mesh())
	var tyre := _tyre()
	for d: int in [-1,1]:
		var side := "左" if d<0 else "右"
		var pivot := Node3D.new()
		pivot.name = side+"转向"
		pivot.position = Vector3(1.55,R,d*1.055)
		frame.add_child(pivot)
		_mesh(pivot,side+"前轮",tyre)
		_mesh(frame,side+"后轮",tyre).position = Vector3(-1.55,R,d*1.055)
		var flash := Shaper.quick()
		for i in 3:
			flash.box(.21,1.887,.47+i*.098,.30,1.967,.55+i*.098,Shaper.GLOW,AMBER)
		var light := _lit(frame,side+"警灯",flash,AMBER,3.8)
		light.scale.z = d
		light.hide()
		_beacons.append(light)
	var brake := Shaper.quick()
	for d in [-1,1]:
		brake.xf = Transform3D(Basis.from_scale(Vector3(1,1,d)),Vector3.ZERO)
		brake.box(-2.397,.91,.54,-2.38,.98,1.22,Shaper.GLOW,Color("ff2711"))
	_tail = _lit(frame,"制动灯",brake,Color("ff2810"),2.5)
	_tail.hide()
	var leds := Shaper.quick()
	for i in 8:
		var z := i*.112-.444
		leds.box(.29,1.856,z,.306,1.943,z+.094,BLACK,WHITE)
	for d in [-1,1]:
		leds.xf = Transform3D(Basis.from_scale(Vector3(1,1,d)),Vector3.ZERO)
		for i in 4:
			leds.box(2.07,1.082,.86+i*.11,2.084,1.178,.945+i*.11,BLACK,WHITE)
	_lit(frame,"日行灯",leds,WHITE,1.6)

func _lit(frame: Node3D,title: String,s: Shaper,tint: Color,power: float) -> MeshInstance3D:
	var m := _mesh(frame,title,s.mesh())
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.emission_enabled = true
	mat.emission = tint
	mat.emission_energy_multiplier = power
	m.material_override = mat
	return m

func _ready() -> void:
	super()
	for d in [-1,1]:
		var leaf: Node3D = doors[float(d)].leaf
		var s := Shaper.quick()
		s.xf = Transform3D(Basis.from_scale(Vector3(1,1,d)),-leaf.position)
		_door(s)
		_mesh(leaf,"外甲",s.mesh())

func _mesh(parent: Node3D,title: String,mesh: Mesh) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = title
	m.mesh = mesh
	parent.add_child(m)
	return m

func _life_state() -> Dictionary: return {}
func apply_paint(_blue: bool) -> void: pass

func mount(p: Player,smooth := true) -> void:
	var own: String = p.life.data.car
	var had: bool = p.life.data.fleet.has(model)
	super(p,smooth)
	p.life.data.car = own
	if not had: p.life.data.fleet.erase(model)

func release() -> void:
	super()
	for m in _beacons: m.hide()
	_tail.hide()

func drive(gas: float,turn: float,brake: bool,dt: float,boost := false) -> void:
	var before := absf(speed)
	super(gas,turn,brake,dt,boost)
	_tail.visible = brake or absf(speed)<.4 or before-absf(speed)>dt*4
	var phase := (Time.get_ticks_msec()/110)%8
	for i in 2: _beacons[i].visible = phase/4==i and phase%2==0

# 驾驶室和后机舱。折面板的点按外轮廓依次排列。
func _hull(s: Shaper) -> void:
	s.box(-2.26,.32,-.78,1.84,.76,.78,METAL,INK)
	s.box(1.84,.32,-.71,2.74,.55,.71,METAL,INK)
	s.box(-2.33,.67,-.88,-.18,1.13,.88,PAINT,GUN)
	s.box(-2.29,1.1,-.88,-.56,1.245,.88,METAL,INK)
	# 机盖低于后窗，给车内后视镜留出视线。
	s.box(-1.46,1.65,-.84,-.5,1.72,.84,PAINT,GUN)
	s.glass(Vector3(-1.44,1.245,-.82),Vector3(-1.44,1.245,.82),Vector3(-1.44,1.65,.82),Vector3(-1.44,1.65,-.82),Vector3.LEFT)
	s.box(-1.53,1.705,-.925,.41,1.783,.925,PAINT,ORANGE)
	s.box(-1.4,1.784,-.76,.32,1.82,.76,METAL,INK)
	s.box(.18,1.82,-.79,.29,1.98,.79,BLACK,INK)
	for i in 4: s.box(-1.38+i*.38,1.82,-.71,-1.29+i*.38,1.84,.71,METAL,GUN)
	s.glass(Vector3(.99,1.1,-.88),Vector3(.99,1.1,.88),Vector3(.36,1.716,.78),Vector3(.36,1.716,-.78),Vector3(1,1,0))
	s.tube(Vector3(.99,1.1,0),Vector3(.36,1.716,0),.025,.025,6,METAL,INK)
	s.box(-2.36,.68,-1.28,-2.2,1.1,1.28,PAINT,GUN)
	s.box(-2.39,.42,-1.29,-2.17,.65,1.29,METAL,INK)
	for i in 9:
		var x := -2.28+i*.087
		s.box(x,1.24,-.72,x+.045,1.285,.72,METAL,PLATE)
	for i in 5:
		s.box(-2.36,.77+i*.11,-.48,-2.29,.813+i*.11,.48,METAL,PLATE)
	s.box(-2.389,.79,-.425,-2.365,1.02,.425,BLACK,INK)
	for i in 7:
		s.box(-2.397,.8,-.36+i*.11,-2.39,1.01,-.32+i*.11,METAL,SILVER)

func _flank(s: Shaper) -> void:
	var mirror := s.xf
	# 轮眉和铲肩
	for x: float in [-1.55,1.55]:
		s.tube(Vector3(x,R,0),Vector3(x,R,1),.13,.13,12,METAL,INK,true)
		for i in 5:
			var angle := (i-2)*.49
			s.xf = mirror*Transform3D(Basis(Vector3.BACK,angle),Vector3(x,R,0))
			s.box(-.173,.618,.76,.173,.69,1.36,PAINT,GUN)
			s.box(-.176,.662,1.315,.176,.722,1.39,PAINT,ORANGE)
			s.box(-.175,.594,1.342,.175,.655,1.37,BLACK,INK)
		s.xf = mirror
	s.box(-.91,.32,.7,.94,.5,1.17,METAL,INK)
	s.box(-.83,.305,1.16,.88,.395,1.27,METAL,SILVER)
	for i in 11: s.box(-.79+i*.15,.394,1,-.72+i*.15,.414,1.245,BLACK,INK)
	s.box(-.95,.48,.8,-.17,1.13,1.02,PAINT,GUN)
	s.box(-1.59,1.095,.825,-.18,1.72,.935,PAINT,GUN)
	for i in 5:
		s.box(-.83,1.15+i*.104,.93,-.32,1.203+i*.104,.973,BLACK,INK)
		s.box(-.85,1.19+i*.104,.94,-.3,1.211+i*.104,1,METAL,PLATE)
	s.box(-.26,.505,.91,-.177,1.732,1.036,PAINT,ORANGE)
	s.tube(Vector3(.97,1.06,.905),Vector3(.36,1.735,.81),.074,.074,8,PAINT,ORANGE,true)
	s.tube(Vector3(-.23,1.74,.835),Vector3(.37,1.74,.835),.056,.056,8,METAL,INK,true)
	# 加高进气格栅、带隔热套的双排气筒、尾部护角
	var foot := Vector3(-1.2,1.2,1.05)
	s.tube(foot,foot+Vector3.UP*.81,.102,.102,16,METAL,SILVER,true)
	s.tube(foot,foot+Vector3.UP*.55,.133,.133,16,METAL,GUN,true)
	for i in 6:
		var p := foot+Vector3.UP*(.055+i*.088)
		s.tube(p,p+Vector3.UP*.022,.141,.141,16,METAL,PLATE,true)
	var top := foot+Vector3.UP*.81
	s.ell(top,Vector3(.111,.111,.111),16,10,METAL,SILVER)
	s.tube(top,top+Vector3(-.185,.095,0),.11,.117,16,METAL,SILVER,true,BLACK,INK)
	s.box(-2.335,1.066,.77,-1.54,1.35,.934,PAINT,GUN)
	s.box(-2.29,1.24,.725,-1.42,1.38,.82,METAL,GUN)
	s.box(-2.33,1.356,.77,-1.52,1.426,.935,PAINT,ORANGE)
	for i in 5:
		s.box(-2.286+i*.128,1.13,.936,-2.23+i*.128,1.32,.965,BLACK,INK)
	s.tube(Vector3(-2.4,.525,.56),Vector3(-2.4,.36,.56),.038,.038,8,PAINT,AMBER,true)
	s.tube(Vector3(-2.4,.525,.72),Vector3(-2.4,.36,.72),.038,.038,8,PAINT,AMBER,true)
	s.tube(Vector3(-2.4,.36,.52),Vector3(-2.4,.36,.76),.038,.038,8,PAINT,AMBER,true)
	s.box(-2.385,.89,.51,-2.36,1.005,1.25,Shaper.GLOSS,Color("cc220e"))
	s.box(-2.42,.46,.75,-2.385,.61,1.19,PAINT,ORANGE)
	s.box(.205,1.865,.462,.293,1.969,.762,Shaper.GLOSS,AMBER)
	s.box(1.02,.74,.72,1.99,1.12,.805,PAINT,GUN)
	s.box(1.02,1.105,.763,1.99,1.17,1.194,PAINT,GUN)
	s.box(1.96,1.035,.83,2.07,1.212,1.305,BLACK,INK)
	s.box(1.87,1.211,.815,2.089,1.25,1.316,PAINT,ORANGE)
	for i in 3:
		s.box(-.77+i*.163,.57,1.023,-.687+i*.163,.96,1.049,METAL,PLATE)

func _door(s: Shaper) -> void:
	s.box(-.159,.483,.85,.854,1.094,1.001,PAINT,GUN)
	s.box(-.15,.551,.998,.847,.706,1.037,PAINT,ORANGE)
	s.box(-.12,.735,1,.82,.984,1.016,METAL,PLATE)
	s.box(-.09,.916,1.016,.146,.966,1.054,BLACK,INK)
	# 车队模版喷号 07
	for x: float in [.31,.416,.598]:
		s.box(x,.775,1.017,x+.036,.945,1.021,BLACK,WHITE)
	for y: float in [.775,.911]:
		s.box(.345,y,1.017,.417,y+.034,1.021,BLACK,WHITE)
	s.box(.49,.911,1.017,.598,.945,1.021,BLACK,WHITE)
	for x: float in [-.08,.761]:
		for y: float in [.594,.785,.949]:
			s.tube(Vector3(x,y,1.012),Vector3(x,y,1.045),.016,.016,6,METAL,SILVER,true)
	s.glass(Vector3(-.15,1.09,.943),Vector3(.86,1.09,.943),Vector3(.351,1.694,.816),Vector3(-.15,1.694,.816),Vector3(0,.2,1))
	s.tube(Vector3(-.134,1.07,.953),Vector3(-.134,1.704,.82),.043,.043,6,METAL,INK,true)
	s.tube(Vector3(.715,1.107,.91),Vector3(.683,1.264,1.188),.03,.03,8,METAL,INK,true)
	s.box(.6,1.225,1.126,.732,1.39,1.306,PAINT,ORANGE)
	s.box(.591,1.244,1.14,.6,1.371,1.295,Shaper.CHROME,SILVER)

func _blade(s: Shaper) -> void:
	# 斜板坐标从风挡下沿指向路面。中间留低槽，左右肩部承力。
	var slope := Transform3D(Basis(Vector3.BACK,RAKE),Vector3(.91,1.218,0))
	s.xf = slope
	s.box(-.03,-.156,-1.16,3.817,0,1.16,METAL,GUN)
	s.box(.05,.001,-.46,3.736,.022,.46,BLACK,INK)
	for d in [-1,1]:
		var mirror := Transform3D(Basis.from_scale(Vector3(1,1,d)),Vector3.ZERO)
		s.xf = mirror
		s.tube(Vector3(1.75,.54,.68),Vector3(3.76,.231,1.12),.105,.072,10,METAL,SILVER,true)
		s.tube(Vector3(1.76,.54,.68),Vector3(2.92,.364,.94),.137,.124,10,METAL,INK,true)
		s.box(.79,.55,.7,1.122,1.115,.944,PAINT,GUN)
		s.xf = mirror*slope
		s.box(.02,0,.51,3.72,.025,1.14,PAINT,PLATE)
		for z: float in [.483,.809,1.133]:
			s.box(.08,.015,z-.032,3.708,.061,z+.032,METAL,SILVER)
		s.box(.035,-.135,1.153,3.73,.094,1.324,PAINT,ORANGE)
		s.box(.041,-.102,1.325,3.701,.013,1.347,METAL,INK)
		for i in 9:
			var p := Vector3(.22+i*.402,-.044,1.346)
			s.tube(p,p+Vector3.BACK*.016,.033,.026,6,METAL,SILVER,true)
		for i in 3:
			var x := .43+i*.58
			s.quad(Vector3(x,.024,0),Vector3(x-.24,.024,.42),Vector3(x-.039,.024,.42),Vector3(x+.201,.024,0),Vector3.UP,PAINT,ORANGE)
		s.box(3.33,.03,.005,3.674,.052,1.123,BLACK,INK)
		for i in 4:
			var z := .022+i*.262
			s.quad(Vector3(3.34,.054,z),Vector3(3.34,.054,z+.134),Vector3(3.668,.054,z+.235),Vector3(3.668,.054,z+.101),Vector3.UP,PAINT,AMBER)
	s.xf = slope
	s.box(3.73,-.079,-1.37,3.874,.051,1.37,METAL,SILVER)
	for i in 15:
		var p := Vector3(3.806,.05,-1.26+.18*i)
		s.tube(p,p+Vector3.UP*.008,.022,.022,6,METAL,INK,true)
	s.xf = Transform3D.IDENTITY

func _tyre() -> Mesh:
	var s := Shaper.quick()
	s.tube(Vector3(0,0,-.212),Vector3(0,0,.212),.518,.518,36,BLACK,RUBBER,true)
	for d in [-1,1]:
		var mirror := Transform3D(Basis.from_scale(Vector3(1,1,d)),Vector3.ZERO)
		s.xf = mirror
		s.tube(Vector3(0,0,.204),Vector3(0,0,.247),.516,.466,36,BLACK,RUBBER,true)
		s.tube(Vector3(0,0,.247),Vector3(0,0,.269),.35,.323,36,METAL,PLATE,true,BLACK,INK)
		s.tube(Vector3(0,0,.269),Vector3(0,0,.278),.307,.307,36,PAINT,ORANGE,true)
		s.tube(Vector3(0,0,.278),Vector3(0,0,.284),.279,.279,32,BLACK,INK,true)
		s.tube(Vector3(0,0,.281),Vector3(0,0,.335),.166,.125,12,METAL,PLATE,true)
		s.tube(Vector3(0,0,.334),Vector3(0,0,.35),.09,.09,8,PAINT,ORANGE,true)
		for i in 28:
			s.xf = mirror*Transform3D(Basis(Vector3.BACK,(i+.17*d)*TAU/28),Vector3.ZERO)
			s.box(-.039,.492,.006,.048,R,.213,BLACK,Color("15181c"))
			s.box(-.034,.423,.21,.038,.511,.243,BLACK,Color("171a1f"))
		for i in 8:
			s.xf = mirror*Transform3D(Basis(Vector3.BACK,i*TAU/8),Vector3.ZERO)
			s.box(-.033,.14,.282,.033,.283,.3,METAL,GUN)
			s.tube(Vector3(0,.201,.3),Vector3(0,.201,.317),.021,.021,6,METAL,SILVER,true)
	return s.mesh()
