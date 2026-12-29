extends DriveVehicle
## 厂子库房里的叉车：真开。Q 举叉、C 落叉。叉落到底，对正栈板开进去，举起来就带走；落到底就放下。车头（货叉）朝 +X。
const Entity := preload("res://脚本/制造业实体.gd")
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
	# 腰线、发动机舱检修盖、踏板、护顶架与操作区，全部是原车架附属美术。
	for z: float in [-0.525,0.525]:
		Entity.bevel(s,Vector3(-0.73,0.64,z),Vector3(0.50,0.37,0.028),0.012,Shaper.INDUSTRIAL_PAINT,tint.darkened(0.12))
		for i in 6: Entity.b(s,Vector3(-0.88+i*0.064,0.68,z+signf(z)*0.018),Vector3(0.025,0.19,0.010),Shaper.INDUSTRIAL_POLYMER,DARK)
		Entity.b(s,Vector3(0.05,0.46,z),Vector3(0.58,0.075,0.13),Shaper.INDUSTRIAL_STEEL,Color("737e82"))
		for k in 6: Entity.b(s,Vector3(-0.17+k*0.085,0.50,z),Vector3(0.035,0.022,0.12),Shaper.INDUSTRIAL_POLYMER,DARK)
		s.path([Vector3(-0.90,1.1,z*0.87),Vector3(-0.90,1.95,z*0.87),Vector3(0.60,1.95,z*0.87),Vector3(0.60,1.11,z*0.87)],0.025,10,Shaper.INDUSTRIAL_STEEL,DARK)
		Entity.bevel(s,Vector3(0.59,1.17,z*0.8),Vector3(0.11,0.13,0.14),0.013,Shaper.INDUSTRIAL_POLYMER,DARK)
		Entity.b(s,Vector3(0.65,1.17,z*0.8),Vector3(0.013,0.09,0.10),Shaper.GLOSS,Color("e9deb8"))
	# 方向盘外缘、仪表、扶手、坐垫，不更换驾驶相机。
	s.push(Transform3D(Basis(Vector3.BACK,0.35),Vector3(0.25,1.30,0)))
	s.lathe(Vector3.ZERO,[[0.12,0],[0.145,0],[0.155,0.012],[0.145,0.024],[0.12,0.024],[0.12,0]],24,Shaper.INDUSTRIAL_POLYMER,DARK)
	for a: float in [0,TAU/3,TAU*2/3]: s.tube(Vector3.ZERO,Vector3(cos(a)*0.13,0.01,sin(a)*0.13),0.012,0.012,8,Shaper.INDUSTRIAL_POLYMER,DARK,true)
	s.pop()
	for z: float in [-0.28,0.28]:
		Entity.bevel(s,Vector3(-0.43,1.16,z),Vector3(0.40,0.12,0.08),0.018,Shaper.INDUSTRIAL_POLYMER,DARK)
	for i in 3:
		s.tube(Vector3(0.37,1.0,-0.32+i*0.082),Vector3(0.32,1.21,-0.32+i*0.082),0.014,0.014,8,Shaper.INDUSTRIAL_STEEL,Color("aab3b8"),true)
		s.ell(Vector3(0.32,1.21,-0.32+i*0.082),Vector3(0.025,0.027,0.025),10,6,Shaper.INDUSTRIAL_POLYMER,DARK)
	# 货架导向轮、链槽和油缸外观依附原固定门架。
	for z: float in [-0.23,0.23]:
		s.tube(Vector3(0.80,0.30,z),Vector3(0.80,2.16,z),0.043,0.043,16,Shaper.INDUSTRIAL_STEEL,Color("a2acaf"),true)
		for y: float in [0.48,2.02]: Entity.b(s,Vector3(0.86,y,z),Vector3(0.105,0.08,0.11),Shaper.INDUSTRIAL_STEEL,DARK)
	# 防护顶架上的双工作灯
	for side: float in [-1,1]:
		var p := Vector3(0.66,2.14,side*0.39)
		s.tube(p-Vector3.RIGHT*0.11,p+Vector3.RIGHT*0.065,0.088,0.105,12,Shaper.METAL,DARK,true)
		s.tube(p+Vector3.RIGHT*0.065,p+Vector3.RIGHT*0.083,0.084,0.071,12,Shaper.CHROME,Color("b3bdc4"),true,Shaper.GLOSS,Color("fff2bf"))
	var body := MeshInstance3D.new()
	body.name = "车身"
	body.mesh = s.mesh()
	frame.add_child(body)
	if _tyre==null:
		s = Shaper.quick()
		s.tube(Vector3(0,0,-0.1),Vector3(0,0,0.1),0.27,0.27,32,Shaper.INDUSTRIAL_POLYMER,Color("212527"),true)
		s.tube(Vector3(0,0,-0.11),Vector3(0,0,0.11),0.13,0.13,24,Shaper.INDUSTRIAL_STEEL,Color("a9b1b4"),true)
		for i in 24:
			var a := i*TAU/24
			s.push(Transform3D(Basis(Vector3.BACK,a),Vector3.ZERO))
			Entity.b(s,Vector3(0.262,0,0),Vector3(0.017,0.045,0.18),Shaper.INDUSTRIAL_POLYMER,Color("303638"))
			s.pop()
		for side: float in [-1,1]:
			for i in 6:
				var a := i*TAU/6
				s.tube(Vector3(cos(a)*0.085,sin(a)*0.085,side*0.112),Vector3(cos(a)*0.085,sin(a)*0.085,side*0.121),0.014,0.014,10,Shaper.INDUSTRIAL_STEEL,DARK,true)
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
