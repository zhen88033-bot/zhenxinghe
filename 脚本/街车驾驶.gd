extends "res://脚本/四轮车.gd"
## 路上那些车，玩家自己开的样子：车身、牌照、颜色和车流里那辆一样，里头换成能操作的内饰，两扇前门能开。
## 车头朝 +X，驾驶位在 -Z 侧。街车模型车头朝 -Z，挂上去时转了半个直角。警车也从这儿来。
const Vehicle := preload("res://脚本/街车造型.gd")
const TURN := Transform3D(Basis(Vector3.UP,-PI/2),Vector3.ZERO)
## 极速、加速、抓地
const PACE := {"轿车":[36.0,4.2,7.5],"出租":[33.0,3.8,7.0],"越野":[36.0,4.0,7.0],"两厢":[33.0,4.6,7.5],"面包":[28.0,2.9,6.0],"货车":[25.0,2.3,5.5],"警车":[28.0,4.4,7.5]}
var style := ""            # 车型表里的名字
var _skins: Array[MeshInstance3D] = []
var _last := 0.0
var _brake := 0.0

## 做一辆。title 是 轿车、出租、越野、两厢、面包、货车
static func of(title: String, coat := Color(0,0,0,0), trim := Color(0,0,0,0), plate := 7.0) -> CharacterBody3D:
	var car: CharacterBody3D = load("res://脚本/街车驾驶.gd").new()
	car.fit(title,"轿车" if title=="出租" else title,dressed(title,coat,trim,plate))
	return car

## 只要车身：上好漆，出租车带顶灯
static func dressed(title: String, coat := Color(0,0,0,0), trim := Color(0,0,0,0), plate := 7.0) -> MeshInstance3D:
	var q := Vehicle.model(title)
	var body := MeshInstance3D.new()
	body.mesh = q.mesh
	if coat.a==0:
		coat = Color("f2b23c") if title=="出租" else Color("2c4a78")
		if title=="出租": trim = Color("2f8f86")
	body.set_instance_shader_parameter("coat",coat)
	body.set_instance_shader_parameter("trim",trim)
	body.set_instance_shader_parameter("plate",plate)
	if title=="出租":
		var dome := MeshInstance3D.new()
		dome.mesh = Vehicle.taxi_sign()
		dome.position = Vector3(0,q.roof+0.014,0.12)
		body.add_child(dome)
		for back: float in [-1,1]:
			var l := Label3D.new()
			l.font = preload("res://资源/字体.tres")
			l.text = "出租"
			l.font_size = 64
			l.outline_size = 0
			l.pixel_size = 0.0016
			l.modulate = Color("16211f")
			l.double_sided = false
			l.visibility_range_end = 60
			l.position = Vector3(0,q.roof+0.075,0.12+back*0.082)
			l.rotation.y = 0.0 if back>0 else PI
			body.add_child(l)
	return body

## 坐车时看见的内饰：挂在车头朝 -Z 的车身底下，只摆着，不能操作
static func furnish(body: Node3D, title: String) -> Node3D:
	var room: Node3D = load("res://物件/车内_%s.scn"%title).instantiate()
	room.process_mode = Node.PROCESS_MODE_DISABLED
	room.transform = TURN.affine_inverse()
	body.add_child(room)
	var lamp_ := room.find_child("灯片",true,false)
	if lamp_: lamp_.hide()
	return room

## 装配：车身、碰撞、轮心、眼睛、声音
func fit(title: String, shape_: String, body: MeshInstance3D) -> void:
	name = title
	model = title
	style = shape_
	trim_kind = title
	collision_layer = 3
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var t: Dictionary = Vehicle.STYLES[shape_]
	var pace: Array = PACE[title]
	max_speed = pace[0]
	acceleration = pace[1]
	grip = pace[2]
	back_speed = 4.0
	braking = 11.0
	chase = maxf(0,t.half-2.35)*2
	lamp_position = Vector3(t.half-0.05,0.65 if t.half<2.8 else 0.72,0)
	var q := Vehicle.model(shape_)
	trim_glass = [TURN*(q.glass[0] as Vector3),TURN.basis*(q.glass[1] as Vector3)]
	var tall: float = 2.55 if shape_=="货车" else q.roof
	var cs := CollisionShape3D.new()
	cs.name = "形状"
	var box := BoxShape3D.new()
	box.size = Vector3(t.half*2-0.1,tall-0.25,t.wide*2-0.02)
	cs.shape = box
	cs.position = Vector3(0,0.25+box.size.y/2,0)
	add_child(cs)
	var sound := AudioStreamPlayer3D.new()
	sound.name = "声音"
	sound.stream = load("res://资源/声音/engine.wav")
	sound.position = Vector3(1.6,0.7,0)
	add_child(sound)
	var frame := Node3D.new()
	frame.name = "车架"
	add_child(frame)
	body.name = "车身"
	body.transform = TURN
	body.set_instance_shader_parameter("bare",1.0)
	frame.add_child(body)
	# 轮子画在车身网格里，由着色器转；这四个空节点只给 车辆.gd 量轴距
	for i in 4:
		var wheel := MeshInstance3D.new()
		wheel.name = ["左前轮","右前轮","左后轮","右后轮"][i]
		wheel.position = Vector3(-t.axles[i>>1],t.r,(t.wide-0.11)*(1 if i%2 else -1))
		frame.add_child(wheel)
	var eye_ := Marker3D.new()
	eye_.name = "眼睛"
	eye_.position = Vector3(-t.seats[0]-0.02,t.sit+0.67,-0.37)
	frame.add_child(eye_)

func _ready() -> void:
	super()
	var body: MeshInstance3D = $车架/车身
	for d: float in doors:
		# 门扇画的是同一张车身，着色器只留下门那一块；关着时车身自己就是整的，不画
		var skin := MeshInstance3D.new()
		skin.mesh = body.mesh
		for key in ["coat","trim","plate"]: skin.set_instance_shader_parameter(key,body.get_instance_shader_parameter(key))
		skin.set_instance_shader_parameter("leaf",-1.0 if d<0 else -2.0)
		skin.set_instance_shader_parameter("bare",1.0)
		var leaf: Node3D = doors[d].leaf
		leaf.add_child(skin)
		skin.transform = Transform3D(TURN.basis,-leaf.position)
		skin.hide()
		_skins.append(skin)
		doors[d].moved.connect(func(v: float) -> void:
			skin.visible = v>0
			body.set_instance_shader_parameter("leaf",(1.0 if doors[-1.0].at>0 else 0.0)+(2.0 if doors[1.0].at>0 else 0.0)))

func _process(dt: float) -> void:
	if not rider: return
	var body: MeshInstance3D = $车架/车身
	# 里头坐着玩家，不画假司机，只亮灯
	body.set_instance_shader_parameter("crew",0.3)
	body.set_instance_shader_parameter("glow",1.0 if lamp else 0.05)
	_brake = 0.15 if absf(speed)<absf(_last)-dt*4 else maxf(0,_brake-dt)
	_last = speed
	var lit := 1 if _brake>0 else 0
	if cabin and cabin.hazard: lit |= 6
	elif absf(_steer_input)>0.6 and absf(speed)<9: lit |= 2 if _steer_input>0 else 4
	body.set_instance_shader_parameter("signal",float(lit))

func release() -> void:
	super()
	$车架/车身.set_instance_shader_parameter("crew",0.0)
	$车架/车身.set_instance_shader_parameter("signal",0.0)

## 不是玩家自家的车，不进车队记录
func _life_state() -> Dictionary: return {}

func mount(p: Player, smooth := true) -> void:
	var own: String = p.life.data.car
	var had: bool = p.life.data.fleet.has(model)
	super(p,smooth)
	p.life.data.car = own
	if not had: p.life.data.fleet.erase(model)

func apply_paint(_blue: bool) -> void: pass

func _turn_wheels() -> void:
	if wheels: for m: MeshInstance3D in [$车架/车身]+_skins:
		m.set_instance_shader_parameter("wheel_angle",-wheels[0].rotation.z)
		m.set_instance_shader_parameter("steer",steer)
