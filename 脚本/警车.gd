extends "res://脚本/街车驾驶.gd"
## 派出所的巡逻车：能自己开出去。车头朝 +X，驾驶位在 -Z 侧。车身用街车那辆轿车的模型，装配、车门、车灯都在 街车驾驶.gd。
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
var by_hand := false   # 开车的人自己按了警笛开关，站里、所里就不再替他管，下车为止
var allowed := Callable()   # 不许开时返回为什么，许开返回空串
var _bar: Array[StandardMaterial3D] = []
var _flash: Array[OmniLight3D] = []
var _howl: AudioStreamPlayer3D
var _blink := 0.0
static var _kits := {}
static var _wail: AudioStreamWAV

static func make() -> CharacterBody3D:
	var car: CharacterBody3D = load("res://脚本/警车.gd").new()
	car.fit(NAME,"轿车",parked())
	return car

## 只摆着看的那一辆，车头朝 -Z
static func parked() -> MeshInstance3D:
	if _kits.is_empty():
		_kits.all = _stripes([-1.0,1.0],[[-1.0,-0.92],[0.18,0.98]],true)
		_kits.left = _stripes([-1.0],[[-0.88,0.14]],false)   # 前门上的那段跟着门走
		_kits.right = _stripes([1.0],[[-0.88,0.14]],false)
	var car := MeshInstance3D.new()
	car.mesh = Models.car(Color("f3f4f3"),false)
	for key in _kits:
		var kit := MeshInstance3D.new()
		kit.mesh = _kits[key]
		kit.visibility_range_end = 220
		car.add_child(kit)
		if key=="all": continue
		var side := -1.0 if key=="left" else 1.0
		kit.name = "门左贴" if side<0 else "门右贴"
		var l := Label3D.new()
		l.font = FONT
		l.text = "警 察"
		l.font_size = 64
		l.outline_size = 0
		l.pixel_size = 0.2/64
		l.modulate = WHITE
		l.double_sided = false
		l.visibility_range_end = 44
		kit.add_child(l)
		l.position = Vector3(side*0.925,0.61,-0.34)
		l.rotation.y = side*PI/2
	return car

static func _stripes(sides: Array, spans: Array, roof: bool) -> Mesh:
	var s := Shaper.quick()
	for side: float in sides:   # 腰上一道蓝，跟着车身鼓一点
		for q in spans: s.box(side*0.905-0.012,0.52,q[0],side*0.905+0.012,0.7,q[1],Shaper.GLOSS,NAVY)
	if roof:
		s.box(-0.5,1.45,0.1,0.5,1.5,0.4,Shaper.PLAIN,DARK)
		Parts.lit(s,-0.56,1.5,0.12,-0.08,1.62,0.38,Color("d8322c"),0.7,Shaper.SCREEN)
		Parts.lit(s,0.08,1.5,0.12,0.56,1.62,0.38,Color("2f63d8"),0.7,Shaper.SCREEN)
		s.box(-0.08,1.5,0.14,0.08,1.6,0.36,Shaper.GLOSS,WHITE)
	return s.mesh()

func _ready() -> void:
	super()
	for d: float in doors:
		var kit: Node3D = $车架/车身.get_node("门左贴" if d<0 else "门右贴")
		kit.reparent(doors[d].leaf,false)
		kit.transform = Transform3D(TURN.basis,-doors[d].leaf.position)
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
	super(dt)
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
	by_hand = false
	siren = false

## 后座上的人：a 是 旅人，坐进来跟着车走
func carry(a: Node3D) -> void:
	a.reparent(_frame,false)
	a.position = SEAT-Vector3.UP*0.83*a.scale.y
	a.sit(-PI/2)
	a.show()
