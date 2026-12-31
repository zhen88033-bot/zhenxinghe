extends "res://脚本/推土机.gd"
## 两种履带车共用底盘。吊球受驱动摆动，锤头往复冲击，只有工作行程检测接触。
var crane := false
var cycle := 0.0
var last_stroke := -1
var tip_node := Node3D.new()
var rod := MeshInstance3D.new()
var work := Callable()
const ORANGE := Color("ed6b22")
const STEEL := Color("858e94")

func setup(ball: bool, strike: Callable) -> void:
	crane = ball
	work = strike
	_build()
	model = "铁球吊车" if crane else "破碎锤挖掘机"
	name = model
	chase = 6.5 if crane else 4.5
	max_speed = 8
	back_speed = 4
	acceleration = 3.5
	_bucket.hide()
	_heap.hide()
	_arm.add_child(tip_node)
	get_node("车架").add_child(rod)
	var s := Shaper.quick()
	var paint := YELLOW if crane else ORANGE
	var length := 9.0 if crane else 4.0
	for sign_z in [-1,1]:
		var z: float = sign_z*0.24
		if crane:
			for y: float in [-0.28,0.28]:
				s.box(0,y-0.05,z-0.05,length,y+0.05,z+0.05,Shaper.METAL,paint)
			for i in 12:
				var y := 0.28 if i%2 else -0.28
				s.tube(Vector3(i*0.75,y,z),Vector3((i+1)*0.75,-y,z),0.045,0.045,6,Shaper.METAL,paint)
				s.tube(Vector3(i*0.75,y,-0.24),Vector3(i*0.75,y,0.24),0.05,0.05,6,Shaper.METAL,DARK)
		else:
			s.box(0,-0.28,z-0.06,4,0.28,z+0.06,Shaper.CAR_PAINT,paint)
			s.tube(Vector3(0,0.36,z),Vector3(3.9,0.36,z),0.045,0.045,8,Shaper.METAL,DARK)
	for x: float in [0.0,length]:
		s.tube(Vector3(x,0,-0.4),Vector3(x,0,0.4),0.32,0.32,16,Shaper.METAL,DARK,true)
		s.tube(Vector3(x,0,-0.42),Vector3(x,0,0.42),0.14,0.14,16,Shaper.METAL,STEEL,true)
	_part(_arm,s)
	s = Shaper.quick()
	if crane:
		s.tube(Vector3.ZERO,Vector3.DOWN*5,0.044,0.044,10,Shaper.METAL,DARK)
		s.tube(Vector3.DOWN*4.12,Vector3.DOWN*4.55,0.12,0.23,12,Shaper.METAL,ORANGE,true)
		var profile := []
		for i in 21: profile.append([0.82*sin(i*PI/20),-0.82*cos(i*PI/20)])
		s.lathe(Vector3.DOWN*5,profile,32,Shaper.METAL,Color("363941"))
	else:
		s.box(-0.28,-1.44,-0.23,0.28,0.1,0.23,Shaper.CAR_PAINT,ORANGE)
		s.box(-0.06,-1.58,-0.31,1.24,-1.0,0.31,Shaper.METAL,DARK)
		for i in 4: s.box(i*0.25,-1.61,-0.33,i*0.25+0.14,-0.98,0.33,Shaper.CAR_PAINT,YELLOW)
		s.tube(Vector3(1.24,-1.29,0),Vector3(2.08,-1.29,0),0.16,0.06,12,Shaper.METAL,STEEL,true)
	_part(tip_node,s)
	s = Shaper.quick()
	s.tube(Vector3.ZERO,Vector3.RIGHT*0.58,0.14,0.14,12,Shaper.METAL,paint,true)
	s.tube(Vector3.RIGHT*0.58,Vector3.RIGHT,0.085,0.085,12,Shaper.METAL,STEEL,true)
	rod.mesh = s.mesh()
	_pose()

func _part(parent: Node3D,s: Shaper) -> void:
	var part := MeshInstance3D.new()
	part.mesh = s.mesh()
	parent.add_child(part)

func prompt() -> String: return "驾驶"+model

func _pose() -> void:
	if not rod.mesh: return
	_arm.position = Vector3(0.54,1.86,-0.36)
	var angle := lerpf(0.49,1.24,lift) if crane else lerpf(0.02,1.18,lift)
	_arm.rotation.z = angle
	tip_node.position.x = 9.0 if crane else 4.0
	var swing := sin(cycle*TAU)*tip*0.91
	tip_node.rotation.z = -angle+(swing if crane else swing*0.16)
	rod.position = Vector3(1.25,1.08,-0.36)
	var delta := _arm.transform*Vector3(2.64,-0.28,0)-rod.position
	rod.rotation.z = atan2(delta.y,delta.x)
	rod.scale.x = delta.length()

func drive(gas: float,turn: float,brake: bool,dt: float,boost := false) -> void:
	super(gas,turn,brake,dt,boost)
	var active := rider and rider._key(KEY_R)>0
	if active or tip>0: cycle += dt*(0.53 if crane else 3.6)
	else:
		cycle = 0
		last_stroke = -1
	_pose()
	if not active or last_stroke==floori(cycle): return
	var phase := fposmod(cycle,1.0)
	if phase>0.29 and phase<0.75: return
	var point := tip_node.to_global(Vector3.DOWN*5 if crane else Vector3(2.08,-1.29,0))
	if work.call(point,crane):
		last_stroke = floori(cycle)
