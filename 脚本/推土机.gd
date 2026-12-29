extends "res://脚本/装载机.gd"
## 煤场的推土机：真开。C 落铲、Q 抬铲，铲贴着地往前拱，煤就堆在铲前头跟着走，抬起来就撂在那儿。车头朝 +X。
## 上车、不算自家车这些跟装载机一样；平时老段开着的那台也用这两张网格，见 煤场.gd。
const HEAVY := 6.5                         # 铲前头最多拱几吨
static var _hull: Mesh
static var _plate: Mesh

static func hull() -> Mesh:
	if _hull: return _hull
	var s := Shaper.quick()
	for z: float in [-1.25,0.75]:
		s.box(-2.0,0.1,z,1.7,0.95,z+0.5,Shaper.PLAIN,Color("26282a"))
		for k in 9: s.box(-1.95+k*0.42,0.06,z-0.03,-1.75+k*0.42,1.0,z+0.53,Shaper.METAL,Color("4a4d50"))
	s.box(-1.8,0.7,-0.75,1.6,1.7,0.75,Shaper.CAR_PAINT,YELLOW)
	s.box(-1.7,1.7,-0.75,0.1,1.8,0.75,Shaper.METAL,DARK)
	for x: float in [-1.65,-0.0]:
		for z: float in [-0.75,0.67]: s.box(x,1.8,z,x+0.08,3.1,z+0.08,Shaper.METAL,DARK)
	s.box(-1.8,3.1,-0.9,0.25,3.2,0.9,Shaper.CAR_PAINT,YELLOW)
	s.box(-1.4,1.8,-0.3,-0.9,2.1,0.3,Shaper.CLOTH,DARK)
	s.tube(Vector3(0.9,1.7,0.4),Vector3(0.9,2.7,0.4),0.06,0.06,8,Shaper.METAL,DARK,true)
	# 履带外露的驱动轮、导向轮和支重轮
	for d: float in [-1,1]:
		for x: float in [-1.55,-0.93,-0.38,0.17,0.72,1.30]:
			var r := 0.39 if absf(x)>1 else 0.24
			var p := Vector3(x,0.12+r,1.246*d)
			var n := Vector3.BACK*d
			s.tube(p,p+n*0.056,r,r,20,Shaper.PLAIN,DARK,true)
			s.tube(p+n*0.055,p+n*0.078,r*0.78,r*0.70,18,Shaper.METAL,YELLOW,true)
			s.tube(p+n*0.078,p+n*0.105,r*0.36,r*0.3,12,Shaper.METAL,DARK,true)
		for j in 7: s.box(0.3+j*0.16,1.1,d*0.75-0.017,0.36+j*0.16,1.57,d*0.75+0.017,Shaper.PLAIN,DARK)
	# 防护顶架上的双工作灯
	for side: float in [-1,1]:
		var p := Vector3(0.23,3.14,side*0.67)
		s.tube(p-Vector3.RIGHT*0.11,p+Vector3.RIGHT*0.065,0.088,0.105,12,Shaper.METAL,DARK,true)
		s.tube(p+Vector3.RIGHT*0.065,p+Vector3.RIGHT*0.083,0.084,0.071,12,Shaper.CHROME,Color("b3bdc4"),true,Shaper.GLOSS,Color("fff2bf"))
	_hull = s.mesh()
	return _hull

static func plate() -> Mesh:
	if _plate: return _plate
	var s := Shaper.quick()
	for k in 4: s.box(2.3+absf(k-1.5)*0.06,0.05+k*0.32,-1.75,2.42+absf(k-1.5)*0.06,0.38+k*0.32,1.75,Shaper.METAL,YELLOW)
	for z: float in [-1.0,0.9]: s.box(-0.2,0.45,z,2.35,0.62,z+0.1,Shaper.METAL,YELLOW)
	_plate = s.mesh()
	return _plate

func _build() -> void:
	name = "推土机"
	model = "推土机"
	collision_layer = 3
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	max_speed = 2.8
	back_speed = 3.2
	acceleration = 1.8
	braking = 7.0
	grip = 3.0
	chase = 3.2
	lamp_position = Vector3(1.0,2.6,0)
	var cs := CollisionShape3D.new()
	cs.name = "形状"
	cs.shape = BoxShape3D.new()
	cs.shape.size = Vector3(4.4,2.6,2.6)
	cs.position = Vector3(0.1,1.65,0)
	add_child(cs)
	var sound := AudioStreamPlayer3D.new()
	sound.name = "声音"
	sound.stream = load("res://资源/声音/engine.wav")
	add_child(sound)
	var frame := Node3D.new()
	frame.name = "车架"
	add_child(frame)
	var body := MeshInstance3D.new()
	body.name = "车身"
	body.mesh = hull()
	frame.add_child(body)
	var s := Shaper.quick()
	s.tube(Vector3(0,0,-0.28),Vector3(0,0,0.28),0.4,0.4,16,Shaper.METAL,Color("3a3d40"),true)
	var roller := s.mesh()
	for i in 4:   # 履带里的轮子，底盘照它们找地面
		var hub := Node3D.new()
		hub.name = "转向%d"%i
		hub.position = Vector3(1.2 if i<2 else -1.5,0.5,1.0 if i%2 else -1.0)
		frame.add_child(hub)
		var w := MeshInstance3D.new()
		w.name = ["左前轮","右前轮","左后轮","右后轮"][i]
		w.mesh = roller
		hub.add_child(w)
	frame.add_child(_arm)
	_arm.add_child(_bucket)
	var blade_ := MeshInstance3D.new()
	blade_.mesh = plate()
	_bucket.add_child(blade_)
	_heap.mesh = Tipper.mound(Vector2(1.0,1.8),1.6,[Color("2b2a2c"),Color("1f1e21"),Color("3a383a")],8,10)
	_heap.position = Vector3(3.0,0.02,0)
	_arm.add_child(_heap)
	_rock.hide()
	_arm.add_child(_rock)
	var eye_ := Marker3D.new()
	eye_.name = "眼睛"
	eye_.position = Vector3(-1.0,2.72,0)
	frame.add_child(eye_)
	_pose()

func prompt() -> String: return "开推土机"
func _turn_wheels() -> void: pass

func _pose() -> void:
	_arm.position.y = lift*0.9
	_heap.visible = load_t>0.1
	_heap.scale = Vector3.ONE*lerpf(0.35,1.1,clampf(load_t/HEAVY,0,1))

## 铲前头那堆煤的当中，世界坐标
func front_at() -> Vector3: return to_global(Vector3(3.0,0,0))
