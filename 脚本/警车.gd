extends "res://脚本/四轮车.gd"
## 派出所的巡逻车：能自己开出去。车头朝 +X，驾驶位在 -Z 侧。车身用街车那辆轿车的模型，它车头朝 -Z，挂上去时转了半个直角。
const Models := preload("res://脚本/街景造型.gd")
const Parts := preload("res://脚本/楼房细部.gd")
const Sound := preload("res://脚本/东院生气.gd")
const FONT := preload("res://资源/字体.tres")
const NAME := "警车"
const NAVY := Color("1f3f77")
const DARK := Color("2a3038")
const WHITE := Color("eceeec")
const SEAT := Vector3(-0.9,0.5,0.36)   # 后排右边的坐垫

var siren := false: set = set_siren
var allowed := Callable()   # 不许开时返回为什么，许开返回空串
var _bar: Array[StandardMaterial3D] = []
var _flash: Array[OmniLight3D] = []
var _howl: AudioStreamPlayer3D
var _blink := 0.0
var _last := 0.0
var _brake := 0.0
static var _kit: Mesh
static var _wail: AudioStreamWAV

static func make() -> CharacterBody3D:
	var car: CharacterBody3D = load("res://脚本/警车.gd").new()
	car.model = NAME
	car.collision_layer = 3
	car.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	car.max_speed = 28.0
	car.back_speed = 4.0
	car.grip = 7.5
	car.acceleration = 4.4
	car.braking = 11.0
	car.lamp_position = Vector3(2.3,0.65,0)
	var cs := CollisionShape3D.new()
	cs.name = "形状"
	var box := BoxShape3D.new()
	box.size = Vector3(4.6,1.2,1.8)
	cs.shape = box
	cs.position = Vector3(0,0.85,0)
	car.add_child(cs)
	var sound := AudioStreamPlayer3D.new()
	sound.name = "声音"
	sound.stream = load("res://资源/声音/engine.wav")
	sound.position = Vector3(1.6,0.7,0)
	car.add_child(sound)
	var frame := Node3D.new()
	frame.name = "车架"
	car.add_child(frame)
	var body := parked()
	body.name = "车身"
	body.rotation.y = -PI/2
	frame.add_child(body)
	# 轮子画在车身网格里，由着色器转；这四个空节点只给 车辆.gd 量轴距
	for q in [["左前轮",1.42,-0.8],["右前轮",1.42,0.8],["左后轮",-1.38,-0.8],["右后轮",-1.38,0.8]]:
		var wheel := MeshInstance3D.new()
		wheel.name = q[0]
		wheel.position = Vector3(q[1],0.335,q[2])
		frame.add_child(wheel)
	var eye := Marker3D.new()
	eye.name = "眼睛"
	eye.position = Vector3(-0.02,1.17,-0.37)
	frame.add_child(eye)
	return car

## 只摆着看的那一辆，车头朝 -Z
static func parked() -> MeshInstance3D:
	if not _kit:
		var s := Shaper.quick()
		for side: float in [-1,1]:   # 腰上一道蓝，跟着车身鼓一点
			for q in [[-1.0,-0.92],[-0.88,0.14],[0.18,0.98]]:
				s.box(side*0.905-0.012,0.52,q[0],side*0.905+0.012,0.7,q[1],Shaper.GLOSS,NAVY)
		s.box(-0.5,1.45,0.1,0.5,1.5,0.4,Shaper.PLAIN,DARK)
		Parts.lit(s,-0.56,1.5,0.12,-0.08,1.62,0.38,Color("d8322c"),0.7,Shaper.SCREEN)
		Parts.lit(s,0.08,1.5,0.12,0.56,1.62,0.38,Color("2f63d8"),0.7,Shaper.SCREEN)
		s.box(-0.08,1.5,0.14,0.08,1.6,0.36,Shaper.GLOSS,WHITE)
		_kit = s.mesh()
	var car := MeshInstance3D.new()
	car.mesh = Models.car(Color("f3f4f3"),false)
	var kit := MeshInstance3D.new()
	kit.mesh = _kit
	kit.visibility_range_end = 220
	car.add_child(kit)
	for side: float in [-1,1]:
		var l := Label3D.new()
		l.font = FONT
		l.text = "警 察"
		l.font_size = 64
		l.outline_size = 0
		l.pixel_size = 0.2/64
		l.modulate = WHITE
		l.double_sided = false
		l.visibility_range_end = 44
		car.add_child(l)
		l.position = Vector3(side*0.925,0.61,-0.34)
		l.rotation.y = side*PI/2
	return car

func _ready() -> void:
	super()
	for i in 2:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("d92a20") if i==0 else Color("2456d8")
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = 5.0
		_bar.append(m)
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.28,0.13,0.5)
		box.material = m
		mi.mesh = box
		mi.position = Vector3(-0.25,1.56,(i*2-1)*0.32)
		_frame.add_child(mi)
		var l := OmniLight3D.new()
		l.light_color = m.albedo_color
		l.light_energy = 3.0
		l.omni_range = 11
		l.position = Vector3(0,0.5,0)
		mi.add_child(l)
		mi.hide()
		_flash.append(l)
	_howl = AudioStreamPlayer3D.new()
	_howl.stream = _siren_sound()
	_howl.unit_size = 12
	_howl.max_distance = 240
	_howl.volume_db = -13
	_howl.position = Vector3(0,1.6,0)
	add_child(_howl)

static func _siren_sound() -> AudioStreamWAV:
	if _wail: return _wail
	var rate := 16000
	var out := PackedFloat32Array()
	var ph := 0.0
	var n := rate*6/5
	for i in n:   # 比消防车急：一秒多一个来回
		ph += TAU*(1000.0-350.0*cos(TAU*i/n))/rate
		out.append(sin(ph)+0.3*sin(ph*2)+0.15*sin(ph*3))
	_wail = Sound._pack(out,rate,true)
	return _wail

func set_siren(v: bool) -> void:
	if siren==v: return
	siren = v
	if not _howl: return
	if v: _howl.play()
	else:
		_howl.stop()
		for l in _flash: l.get_parent().hide()

func _process(dt: float) -> void:
	var body: MeshInstance3D = $车架/车身
	if rider:
		# 第一人称坐在司机的位置上，不画司机，只亮灯
		body.set_instance_shader_parameter("crew",1.0 if rider.third_person else 0.3)
		body.set_instance_shader_parameter("glow",1.0 if lamp else 0.05)
		_brake = 0.15 if absf(speed)<absf(_last)-dt*4 else maxf(0,_brake-dt)
		body.set_instance_shader_parameter("signal",1.0 if _brake>0 else 0.0)
	_last = speed
	if not siren: return
	_blink = fposmod(_blink+dt*2.8,1.0)
	for i in 2: _flash[i].get_parent().visible = (_blink<0.5)==(i==0) and fposmod(_blink*2,1.0)<0.78

func prompt() -> String: return "驾驶警车"

func use() -> void:
	var why: String = allowed.call() if allowed.is_valid() else ""
	if why=="": super()
	else: (get_tree().get_first_node_in_group("玩家") as Player).notice.emit(why)

func release() -> void:
	super()
	siren = false
	$车架/车身.set_instance_shader_parameter("crew",0.0)
	$车架/车身.set_instance_shader_parameter("signal",0.0)

## 所里的车不是玩家自家的，不进车队记录
func _life_state() -> Dictionary: return {}

func mount(p: Player, smooth := true) -> void:
	var own: String = p.life.data.car
	var had: bool = p.life.data.fleet.has(NAME)
	super(p,smooth)
	p.life.data.car = own
	if not had: p.life.data.fleet.erase(NAME)

func apply_paint(_blue: bool) -> void: pass

func _turn_wheels() -> void:
	if wheels: $车架/车身.set_instance_shader_parameter("wheel_angle",-wheels[0].rotation.z)

## 后座上的人：a 是 旅人，坐进来跟着车走
func carry(a: Node3D) -> void:
	a.reparent(_frame,false)
	a.position = SEAT-Vector3.UP*0.83*a.scale.y
	a.sit(-PI/2)
	a.show()
