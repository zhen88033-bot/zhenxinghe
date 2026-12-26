extends DriveVehicle
## 厂子库房里的叉车：真开。Q 举叉、C 落叉。叉落到底，对正栈板开进去，举起来就带走；落到底就放下。车头（货叉）朝 +X。
const DARK := Color("2b2e31")
const FORK := 1.75         # 叉上的货正中离车心多远
var lift := 0.0            # 米
var load_: Node3D          # 叉着的栈板
var allowed := Callable()
var _mast := Node3D.new()
static var _tyre: Mesh

static func make(tint: Color) -> CharacterBody3D:
	var c: CharacterBody3D = load("res://脚本/叉车.gd").new()
	c._build(tint)
	return c

func _build(tint: Color) -> void:
	name = "叉车"
	model = "叉车"
	collision_layer = 3
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	max_speed = 3.4
	back_speed = 2.6
	acceleration = 2.0
	braking = 7.0
	grip = 3.0
	lamp_position = Vector3(0.6,1.9,0)
	var cs := CollisionShape3D.new()
	cs.name = "形状"
	var box := BoxShape3D.new()
	box.size = Vector3(2.0,1.9,1.15)
	cs.shape = box
	cs.position = Vector3(-0.1,1.15,0)
	add_child(cs)
	var sound := AudioStreamPlayer3D.new()
	sound.name = "声音"
	sound.stream = load("res://资源/声音/engine.wav")
	sound.volume_db = -10
	add_child(sound)
	var frame := Node3D.new()
	frame.name = "车架"
	add_child(frame)
	var s := Shaper.quick()
	s.box(-1.1,0.28,-0.52,-0.35,1.0,0.52,Shaper.CAR_PAINT,tint)
	s.box(-0.35,0.28,-0.52,0.75,0.55,0.52,Shaper.CAR_PAINT,tint)
	s.box(-1.14,0.35,-0.45,-1.1,0.9,0.45,Shaper.METAL,DARK)
	s.box(-0.62,1.0,-0.26,-0.12,1.1,0.26,Shaper.CLOTH,DARK)
	s.box(-0.72,1.1,-0.26,-0.62,1.55,0.26,Shaper.CLOTH,DARK)
	s.box(0.45,0.55,-0.4,0.7,1.1,0.4,Shaper.PLAIN,DARK)
	s.tube(Vector3(0.45,1.05,0),Vector3(0.25,1.3,0),0.02,0.02,8,Shaper.METAL,DARK,true)
	for z: float in [-0.48,0.44]:
		s.box(-0.95,1.0,z,-0.89,2.15,z+0.04,Shaper.METAL,DARK)
		s.box(0.62,0.55,z,0.68,2.15,z+0.04,Shaper.METAL,DARK)
	for k in 5: s.box(-0.95+k*0.38,2.12,-0.5,-0.87+k*0.38,2.17,0.5,Shaper.METAL,DARK)
	for z: float in [-0.34,0.26]: s.box(0.82,0.12,z,0.92,2.35,z+0.08,Shaper.METAL,Color("4a4f54"))
	s.box(0.82,2.27,-0.34,0.92,2.35,0.34,Shaper.METAL,Color("4a4f54"))
	s.ell(Vector3(-0.9,2.24,0),Vector3(0.07,0.07,0.07),10,6,Shaper.GLOSS,Color("ff9a2c"))
	var body := MeshInstance3D.new()
	body.name = "车身"
	body.mesh = s.mesh()
	frame.add_child(body)
	if _tyre==null:
		s = Shaper.quick()
		s.tube(Vector3(0,0,-0.1),Vector3(0,0,0.1),0.27,0.27,18,Shaper.PLAIN,Color("1d1d1f"),true)
		s.tube(Vector3(0,0,-0.11),Vector3(0,0,0.11),0.13,0.13,10,Shaper.METAL,Color("c9ced0"),true)
		_tyre = s.mesh()
	for i in 4:
		var hub := Node3D.new()
		hub.name = "转向%d"%i
		hub.position = Vector3(0.5 if i<2 else -0.75,0.27,0.5 if i%2 else -0.5)
		frame.add_child(hub)
		var w := MeshInstance3D.new()
		w.name = ["左前轮","右前轮","左后轮","右后轮"][i]
		w.mesh = _tyre
		hub.add_child(w)
	s = Shaper.quick()
	s.box(0.92,0.1,-0.45,0.98,0.75,0.45,Shaper.METAL,Color("55595e"))
	for z: float in [-0.3,0.2]: s.box(0.98,0.05,z,2.15,0.09,z+0.1,Shaper.METAL,Color("8a9095"))
	var fork := MeshInstance3D.new()
	fork.mesh = s.mesh()
	_mast.add_child(fork)
	frame.add_child(_mast)
	var eye_ := Marker3D.new()
	eye_.name = "眼睛"
	eye_.position = Vector3(-0.3,1.85,0)
	frame.add_child(eye_)

func prompt() -> String: return "开叉车"
func use() -> void:
	var why: String = allowed.call() if allowed.is_valid() else ""
	if why=="": super()
	else: (get_tree().get_first_node_in_group("玩家") as Player).notice.emit(why)

## 厂里的车，不算玩家自己的
func _life_state() -> Dictionary: return {}
func apply_paint(_blue: bool) -> void: pass
func mount(p: Player, smooth := true) -> void:
	var own: String = p.life.data.car
	var had: bool = p.life.data.fleet.has(model)
	super(p,smooth)
	p.life.data.car = own
	if not had: p.life.data.fleet.erase(model)

# 叉车是后轮转向
func _turn_wheels() -> void:
	for i in 2: get_node("车架/转向%d"%(i+2)).rotation.y = -steer

func drive(gas: float, turn: float, brake: bool, dt: float, boost := false) -> void:
	super(gas,turn,brake,dt,boost)
	fuel = 100
	condition = 100
	if rider: lift = clampf(lift+(rider._key(KEY_Q)-rider._key(KEY_C))*dt*0.6,0,1.6)
	_mast.position.y = lift
	if load_: load_.global_transform = _mast.global_transform*Transform3D(Basis.IDENTITY,Vector3(FORK,0,0))

func tip() -> Vector3: return global_transform*Vector3(FORK,0,0)

## 叉子有没有插正这块栈板
func fits(p: Node3D) -> bool:
	var d := global_transform.affine_inverse()*p.global_position
	var turn := absf(wrapf(p.global_rotation.y-global_rotation.y,-PI/4,PI/4))   # 四面都能进叉
	return absf(d.x-FORK)<0.4 and absf(d.z)<0.28 and turn<0.3

func park(at_: Transform3D) -> void:
	super(at_)
	lift = 0
	_mast.position.y = 0
	load_ = null
