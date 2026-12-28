extends DriveVehicle
## 场站公交。沿用自驾车的物理，车身和乘客区来自道路公交的同一套网格。
const Body := preload("res://脚本/公交造型.gd")
const Fleet := preload("res://脚本/公交.gd")
const TURN := Basis(Vector3.UP,-PI/2)
const DRIVER := Vector3(4.46,0.86,-0.68)

var _body := MeshInstance3D.new()
var _steering := MeshInstance3D.new()
var _chime := AudioStreamPlayer3D.new()
var _visual: Dictionary
var _passengers: Array[Node3D] = []
var _cabin: Array[SpotLight3D] = []

func _init() -> void:
	model = "公交车"
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_layer = 3
	max_speed = 19.0
	back_speed = 4.0
	acceleration = 2.8
	grip = 7.5
	chase = 5.5
	near_side = 1.0
	lamp_position = Vector3(Body.HALF,0.75,0)

	var shape := CollisionShape3D.new()
	var hull := BoxShape3D.new()
	hull.size = Vector3(Body.HALF*2,2.78,Body.WIDE*2)
	shape.name = "形状"
	shape.shape = hull
	shape.position.y = 0.25+hull.size.y/2
	add_child(shape)

	var sound := AudioStreamPlayer3D.new()
	sound.name = "声音"
	sound.stream = preload("res://资源/声音/engine.wav")
	sound.position = Vector3(-3.7,0.7,0)
	add_child(sound)

	var frame := Node3D.new()
	frame.name = "车架"
	add_child(frame)
	_body.name = "车身"
	_body.basis = TURN
	frame.add_child(_body)
	_visual = Body.assemble(_body)
	_body.set_instance_shader_parameter("plate",400.0)
	reset_route()

	for axle: float in Body.AXLES:
		for side: float in [-1,1]:
			var hub := MeshInstance3D.new()
			hub.name = ("左" if side<0 else "右")+("前轮" if axle<0 else "后轮")
			hub.position = Vector3(-axle,Body.R,side*(Body.WIDE-0.11))
			frame.add_child(hub)

	var view := Marker3D.new()
	view.name = "眼睛"
	view.position = DRIVER+Vector3(0.02,0.71,0)
	frame.add_child(view)
	_steering.mesh = preload("res://资源/网格/物件_皮卡_方向盘.res")
	_steering.position = Vector3(4.92,1.05,DRIVER.z)
	frame.add_child(_steering)

	_chime.stream = Fleet._chime()
	_chime.position = Vector3(3.7,2.1,0)
	_chime.unit_size = 5
	_chime.max_distance = 45
	_chime.volume_db = -9
	frame.add_child(_chime)

func _ready() -> void:
	super()
	for i in 4:
		var seat: Array = Body.SEATS[i]
		var passenger := preload("res://脚本/旅人.gd").new()
		passenger.grown(["会计","公务员","护士","大学老师"][i],i%2==0,31+i,26+i*9,false)
		_body.add_child(passenger)
		passenger.position = Vector3(seat[0],Body.FLOOR+Body.SIT-0.79*passenger.scale.y,seat[1])
		passenger.sit(0)
		passenger.hide()
		_passengers.append(passenger)

func _turn_wheels() -> void:
	if wheels: _visual.wheels.set_instance_shader_parameter("wheel_angle",-wheels[0].rotation.z)
	_steering.rotation.x = steer*2.4

func perch() -> Array: return [DRIVER,Body.FLOOR,_steering]

func set_route(line: Dictionary, goal: String) -> void:
	_body.set_instance_shader_parameter("coat",Fleet.coat_for(line))
	Body.destination(_visual.signs,line.n,goal)

func reset_route() -> void:
	_body.set_instance_shader_parameter("coat",Color("1d8a5a"))
	Body.destination(_visual.signs,"","星华公交场站")
	report("")

func report(words: String, chime := false) -> void:
	Body.next_stop(_visual.signs,words)
	if chime: _chime.play()

func open_doors(amount: float) -> void:
	Body.open_doors(_visual,amount)

func set_lamp(v: bool) -> void:
	super(v)
	cabin_lights(v)

func cabin_lights(on: bool) -> void:
	if on and _cabin.is_empty():
		_cabin = Body.cabin_lamps()
		for light in _cabin: _body.add_child(light)
	for light in _cabin: light.visible = on

func show_passengers(count: int) -> void:
	for i in _passengers.size(): _passengers[i].visible = i<count
