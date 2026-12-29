extends "res://脚本/地铁车厢.gd"

const TEAL := "128579"
const GOLD := "ffbc46"
const WHITE := "e5ede9"
const GLASS := "214459"

func solid(parent: Node3D, p: Vector3, size: Vector3, tint: String) -> void:
	box(parent,p,size,tint)
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	col.shape = BoxShape3D.new()
	col.shape.size = size
	body.position = p
	body.collision_layer = 1 | 32
	body.add_child(col)
	parent.add_child(body)

class Stop extends StaticBody3D:
	var title: String
	var menu: Callable
	func prompt() -> String:
		return title+"  ·  出行"
	func use() -> void:
		menu.call()

func signpost(parent: Node3D, at: Vector3, title: String, lines: String, menu: Callable, yaw := 0.0) -> void:
	var stop := Stop.new()
	stop.title = title
	stop.menu = menu
	stop.rotation.y = yaw
	stop.collision_layer = 2 | DriveVehicle.CROWD_MASK
	var board := CollisionShape3D.new()
	board.shape = BoxShape3D.new()
	board.shape.size = Vector3(4.4,2.7,0.5)
	board.position.y = 1.5
	stop.add_child(board)
	parent.add_child(stop)
	stop.position = at
	for x in [-2,2]:
		box(stop,Vector3(x,1.5,0),Vector3(0.09,3,0.09),SILVER)
	box(stop,Vector3(0,3,0.4),Vector3(5,0.16,1.4),TEAL)
	box(stop,Vector3(0,2.25,0),Vector3(4,1.25,0.09),INK)
	for side in [-1,1]:
		sign_text(stop,Vector3(0,2.3,side*0.06),title+"\n"+lines+"    P 乘车",0.005,side<0)
	for x in [-1.3,1.3]:
		box(stop,Vector3(x,0.22,0.15),Vector3(0.09,0.44,0.35),SILVER)
	box(stop,Vector3(0,0.46,0.15),Vector3(3,0.13,0.5),"b8885a")

func garage(parent: Node3D, at: Vector3) -> void:
	var garage_root := Node3D.new()
	parent.add_child(garage_root)
	garage_root.position = at
	for floor_id in [-1,0,1,2]:
		var level := Node3D.new()
		garage_root.add_child(level)
		level.position.y = floor_id*5.5
		var tint: String = [TEAL,BLUE,"995343","8051ac"][floor_id]
		solid(level,Vector3(0,-0.15,0),Vector3(32,0.3,26),"69737a")
		solid(level,Vector3(0,1,-12.8),Vector3(32,2,0.4),INK)
		if floor_id != 0: solid(level,Vector3(0,1,12.8),Vector3(32,2,0.4),INK)
		for side in [-1,1]:
			solid(level,Vector3(side*15.8,1,0),Vector3(0.4,2,26),SILVER)
			for z in [-11,0,11]:
				solid(level,Vector3(13*side,2.6,z),Vector3(0.7,5.2,0.7),WHITE)
				box(level,Vector3(13*side,1.4,z),Vector3(0.74,0.68,0.74),tint)
			for z in range(-10,11,4):
				box(level,Vector3(side*9,0.012,z),Vector3(6,0.02,0.1),WHITE)
			box(level,Vector3(6*side,4.95,0),Vector3(0.18,0.08,22),"fffada")
		box(level,Vector3(0,4,12.8),Vector3(32,1.4,0.2),tint)
		sign_text(level,Vector3(0,4,13),"P    星华停车楼    "+["1F","2F","3F","B1"][floor_id],0.014)
		sign_text(level,Vector3(0,1.4,-12.5),"车辆升降机    P 选层    "+["1F","2F","3F","B1"][floor_id],0.008)
	solid(garage_root,Vector3(0,16.3,0),Vector3(32,0.3,26),SILVER)

func bike(electric: bool) -> DriveVehicle:
	var v := DriveVehicle.new()
	v.model = "共享电动车" if electric else "共享单车"
	v.name = v.model
	v.collision_layer = 3
	v.pedal = not electric
	v.max_speed = 7 if electric else 5
	v.acceleration = 2 if electric else 1.4
	v.lamp_position = Vector3(0.7,1,0)
	var frame := Node3D.new()
	frame.name = "车架"
	v.add_child(frame)
	var wheel_mesh := _bike_wheel(electric)
	for x in [-0.61,0.61]:
		var wheel := MeshInstance3D.new()
		wheel.mesh = wheel_mesh
		wheel.name = "前轮" if x>0 else "后轮"
		wheel.position = Vector3(x,0.34,0)
		frame.add_child(wheel)
		wheel.rotation.x = PI/2
	var body := MeshInstance3D.new()
	body.name = "车身"
	body.mesh = _bike_body(electric)
	frame.add_child(body)
	var eye := Marker3D.new()
	eye.name = "眼睛"
	eye.position = Vector3(-0.13,1.62,0)
	frame.add_child(eye)
	var shape := CollisionShape3D.new()
	shape.name = "形状"
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(1.85,1.1,0.54)
	shape.position.y = 0.61
	v.add_child(shape)
	var sound := AudioStreamPlayer3D.new()
	sound.name = "声音"
	v.add_child(sound)
	return v

const Bikes := preload("res://脚本/两轮车.gd")

## 轮子：原点在轴心，轴是 y（装上后绕 x 转 90°）。单车细辐条，电动车铸铝轮，后轮带轮毂电机
func _bike_wheel(electric: bool) -> Mesh:
	var s := Bikes.new()
	var turn := Basis(Vector3.RIGHT,-PI/2)
	if electric:
		s.surf_rolls = false
		s.push(Transform3D(turn,Vector3.ZERO))
		s._cast(Vector3.ZERO,Vector3.BACK,0.34,0.085,true)
	else:
		turn = turn.scaled(Vector3.ONE*0.34/Bikes.BIKE_R)
		s.push(Transform3D(turn,turn*Vector3(0,-Bikes.BIKE_R,0)))
		s._spoked(0.0,false,true)
	s.pop()
	return s._body_mesh()

## 车身：车架、车把、车筐、挡泥板、链罩、曲柄、座、锁和二维码。车头朝 +x
func _bike_body(electric: bool) -> Mesh:
	var s := Bikes.new()
	var C := preload("res://脚本/车饰.gd")
	var paint := Color(TEAL if electric else GOLD)
	var dark := Color("23262c")
	var steel := Color("c3c8cc")
	var head := Vector3(0.5,0.98,0)
	# 车架：低跨的下管、立管、后叉、前叉
	s._bend([head, Vector3(0.38,0.66,0), Vector3(0.18,0.4,0), Vector3(-0.02,0.34,0)], 0.03 if electric else 0.024, 10, Shaper.GLOSS, paint)
	s._bend([Vector3(-0.02,0.34,0), Vector3(-0.12,0.6,0), Vector3(-0.2,0.84,0)], 0.024, 10, Shaper.GLOSS, paint)
	s.tube(head + Vector3(0.02,0.04,0), head + Vector3(0.07,-0.16,0), 0.032, 0.032, 12, Shaper.GLOSS, paint, true)
	for z: float in [-0.055, 0.055]:
		s.tube(Vector3(-0.02,0.34,z*0.6), Vector3(-0.61,0.34,z), 0.013, 0.011, 6, Shaper.GLOSS, paint)
		s.tube(Vector3(-0.18,0.78,z*0.4), Vector3(-0.61,0.34,z), 0.012, 0.011, 6, Shaper.GLOSS, paint)
		s.tube(head + Vector3(0.07,-0.16,z*0.4), Vector3(0.61,0.34,z), 0.016, 0.013, 8, Shaper.CHROME, steel)
	# 车把、把套、刹把、车铃
	s.tube(head + Vector3(0.02,0.04,0), Vector3(0.47,1.12,0), 0.016, 0.016, 8, Shaper.CHROME, steel)
	s._bend([Vector3(0.4,1.13,-0.3), Vector3(0.46,1.14,-0.16), Vector3(0.47,1.13,0), Vector3(0.46,1.14,0.16), Vector3(0.4,1.13,0.3)], 0.012, 8, Shaper.CHROME, steel)
	for k: float in [-1, 1]:
		s.tube(Vector3(0.42,1.132,k*0.24), Vector3(0.39,1.128,k*0.33), 0.019, 0.019, 8, Shaper.PAINT, dark, true)
		s.path([Vector3(0.45,1.14,k*0.17), Vector3(0.48,1.13,k*0.22), Vector3(0.46,1.11,k*0.3)], 0.006, 4, Shaper.PAINT, dark)
	C.disc(s, Vector3(0.46,1.165,-0.13), Vector3.UP, 0.026, steel, Shaper.CHROME, 0.0, 14)
	s.tube(Vector3(0.46,1.14,-0.13), Vector3(0.46,1.165,-0.13), 0.026, 0.026, 14, Shaper.CHROME, steel)
	# 车筐和车灯
	var basket := Vector3(0.72,0.98,0)
	s._basket(basket + Vector3(0,0.005,0), Vector3(0.165,0.105,0.18))
	s.tube(head + Vector3(0.04,-0.04,0), basket + Vector3(-0.15,-0.05,0), 0.01, 0.01, 6, Shaper.PAINT, dark)
	s.ell(basket + Vector3(0.18,-0.12,0), Vector3(0.035,0.035,0.045), 12, 8, Shaper.PAINT, dark)
	C.disc(s, basket + Vector3(0.214,-0.12,0), Vector3.RIGHT, 0.03, Color("fff6dc"), Shaper.GLOW, 0.8, 14)
	# 前筐识别牌和反光条，车灯留在下方。
	s.pod(basket+Vector3(.173,.018,0),Vector3(.012,.059,.125),Shaper.GLOSS,paint,.38,12,6)
	for d: float in [-1,1]:
		s.pod(basket+Vector3(.186,.015,d*.057),Vector3(.006,.012,.042),Shaper.GLOSS,Color("fff3ce"),.5,8,4)
		s.path([Vector3(.42,1.13,d*.18),Vector3(.53,1.05,d*.21),Vector3(.54,.88,d*.135),Vector3(.55,.82,d*.025)],.004,5,Shaper.PLAIN,dark)
	# 挡泥板
	s._fender(Vector3(0.61,0.34,0), 0.392, 25, 153, 0.042, Shaper.GLOSS, Color("e8e6df"))
	s._fender(Vector3(-0.61,0.34,0), 0.392, 21, 172, 0.042, Shaper.GLOSS, Color("e8e6df"))
	# 链罩、牙盘、曲柄和脚踏（电动车是踏板）
	if electric:
		s.pod(Vector3(0.14,0.4,0), Vector3(0.255,0.02,0.142), Shaper.PAINT, dark, 0.3, 16, 5)
		for i in 5: C.box(s, Vector3(-0.04 + i*0.09,0.42,0), Vector3(0.05,0.006,0.24), Shaper.PLAIN, Color("3c4048"))
		s.pod(Vector3(-0.16,0.62,0), Vector3(0.175,0.155,0.098), Shaper.GLOSS, paint, 0.28, 20, 10)
		C.box(s, Vector3(-0.16,0.62,0.097), Vector3(0.2,0.08,0.004), Shaper.PLAIN, Color("f4f6f6"))
		C.box(s, Vector3(-0.16,0.62,-0.097), Vector3(0.2,0.08,0.004), Shaper.PLAIN, Color("f4f6f6"))
		C.panel(s, Vector3(-0.07,0.7,0.1), Vector3.BACK, 0.03, 0.012, Color("3dff8a"), Shaper.SCREEN, 0.8)
		s.tube(Vector3(-0.61,0.34,0), Vector3(-0.61,0.34,0.08), 0.1, 0.1, 18, Shaper.PAINT, dark, true)
	else:
		# 全包链罩，两头圆
		s.pod(Vector3(-0.31,0.345,0.072), Vector3(0.36,0.075,0.018), Shaper.GLOSS, Shaper.dim(paint, 0.85), 0.55, 24, 8)
		C.disc(s, Vector3(-0.02,0.34,0.095), Vector3.BACK, 0.085, steel, Shaper.CHROME, 0.0, 24)
		C.disc(s, Vector3(-0.02,0.34,0.097), Vector3.BACK, 0.06, Shaper.dim(paint, 0.85), Shaper.GLOSS, 0.0, 24)
		for z: float in [-1, 1]:
			var foot := Vector3(-0.02,0.34,0) + Vector3(cos(0.6*z), sin(0.6*z)*z, 0)*0.15 + Vector3(0,0,z*0.11)
			s.tube(Vector3(-0.02,0.34,z*0.1), foot, 0.012, 0.01, 6, Shaper.CHROME, steel)
			s._pedal(foot + Vector3(0,0,z*0.05))
	# 座和座杆
	s.tube(Vector3(-0.2,0.84,0), Vector3(-0.24,0.92,0), 0.014, 0.014, 8, Shaper.CHROME, steel)
	s._saddle(Vector3(-0.25,0.955,0), 0.14, 0.098)
	# 后货架、智能锁和太阳能板、尾灯、二维码
	for z: float in [-1, 1]:
		s.path([Vector3(-0.3,0.7,z*0.06), Vector3(-0.38,0.72,z*0.08), Vector3(-0.8,0.72,z*0.08)], 0.009, 6, Shaper.CHROME, steel)
		s.tube(Vector3(-0.7,0.72,z*0.08), Vector3(-0.61,0.36,z*0.06), 0.008, 0.008, 6, Shaper.CHROME, steel)
	s.pod(Vector3(-0.58,0.77,0), Vector3(0.152,0.046,0.087), Shaper.GLOSS, Color("f2f3f1"), 0.2, 20, 8)
	C.panel(s, Vector3(-0.58,0.816,0), Vector3.UP, 0.15, 0.22, Color("1a2f5a"), Shaper.CHROME, 0.0)
	for i in 4: C.box(s, Vector3(-0.58,0.818,-0.06 + i*0.04), Vector3(0.21,0.002,0.003), Shaper.PLAIN, Color("8aa0c0"))
	C.panel(s, Vector3(-0.735,0.77,0), Vector3.LEFT, 0.12, 0.035, Color("ff2a1c"), Shaper.GLOW, 0.8)
	for d: float in [-1, 1]:
		var qr := Vector3(-0.58,0.77,d*0.087)
		C.panel(s, qr, Vector3(0,0,d), 0.075, 0.075, Color("ffffff"), Shaper.PAINT, 0.0)
		for i in 25:
			if (i * 7 + i / 5 * 3) % 3 == 0 or i in [0, 4, 20]:
				C.box(s, qr + Vector3((i % 5 - 2)*0.013, (i / 5 - 2)*0.013, d*0.001), Vector3(0.012,0.012,0.002), Shaper.PLAIN, Color("15171a"))
	if electric:
		# 仪表屏、后视镜、尾牌
		s.push(Transform3D(Basis(Vector3.BACK, -0.5), Vector3(0.45,1.18,0)))
		C.box(s, Vector3.ZERO, Vector3(0.02,0.07,0.12), Shaper.PAINT, dark)
		C.panel(s, Vector3(-0.011,0,0), Vector3.LEFT, 0.1, 0.05, Color("7ee7ff"), Shaper.SCREEN, 0.6)
		s.pop()
		for k: float in [-1, 1]:
			s.path([Vector3(0.45,1.14,k*0.2), Vector3(0.44,1.3,k*0.24), Vector3(0.43,1.36,k*0.27)], 0.006, 4, Shaper.PAINT, dark)
			s.ell(Vector3(0.43,1.39,k*0.28), Vector3(0.015,0.04,0.06), 10, 6, Shaper.PAINT, dark)
			C.disc(s, Vector3(0.414,1.39,k*0.28), Vector3.LEFT, 0.035, Color("9fb4c4"), Shaper.CHROME, 0.0, 12)
		C.box(s, Vector3(-0.8,0.6,0), Vector3(0.01,0.11,0.17), Shaper.PAINT, Color("f2f3f1"))
		for i in 3: C.box(s, Vector3(-0.806,0.6,-0.05 + i*0.05), Vector3(0.002,0.06,0.02), Shaper.PLAIN, Color("1f5a3a"))
	# 脚撑
	s.tube(Vector3(-0.15,0.34,0.07), Vector3(-0.3,0.03,0.14), 0.01, 0.009, 6, Shaper.CHROME, steel)
	return s._body_mesh()

func coach(kind: String, title: String) -> Node3D:
	var body := Node3D.new()
	if kind == "出租车":
		var ride := preload("res://脚本/街车驾驶.gd")
		var car := ride.dressed("出租")
		car.set_instance_shader_parameter("crew",1.0)
		car.set_instance_shader_parameter("bare",1.0)
		ride.furnish(car,"出租")
		body.add_child(car)
		return body
	if kind == "飞机":
		var fuselage := MeshInstance3D.new()
		fuselage.mesh = CapsuleMesh.new()
		fuselage.mesh.material = finish(WHITE)
		fuselage.rotation.x = PI/2
		fuselage.scale = Vector3(3.8,15,3.8)
		body.add_child(fuselage)
		for side in [-1,1]:
			box(body,Vector3(side*7,0,1),Vector3(15,0.32,3),SILVER).rotation.y = -side*0.4
			box(body,Vector3(side*3,0,12),Vector3(6,0.2,2),TEAL).rotation.y = -side*0.4
			var engine := MeshInstance3D.new()
			engine.mesh = CylinderMesh.new()
			engine.mesh.material = finish(BLUE)
			engine.rotation.x = PI/2
			engine.scale = Vector3(1.7,1.75,1.7)
			engine.position = Vector3(side*5,-1.1,-1)
			body.add_child(engine)
			for i in range(-7,8):
				box(body,Vector3(side*1.88,0.13,i),Vector3(0.06,0.33,0.42),GLASS)
			box(body,Vector3(side*1.88,-0.26,0),Vector3(0.06,0.23,15),TEAL)
			box(body,Vector3(side*1.43,0.5,-10.0),Vector3(0.26,0.58,1.3),GLASS).rotation.y = side*0.2
		box(body,Vector3(0,2.2,12),Vector3(0.2,4,3),TEAL).rotation.x = 0.42
		return body
	if kind=="公交":
		var shell := MeshInstance3D.new()
		const Coach := preload("res://脚本/公交造型.gd")
		var kit := Coach.assemble(shell)
		Coach.destination(kit.signs,"",title)
		shell.set_instance_shader_parameter("coat",Color(TEAL))
		shell.scale = Vector3(1,1,10.0/11.2)
		body.add_child(shell)
		return body
	var paint := "305841" if kind == "普速" else WHITE
	var length := 22
	box(body,Vector3(0,1.7,0),Vector3(2.5,2.72,length),paint)
	box(body,Vector3(0,2,0),Vector3(2.52,1.19,length+0.04),GLASS)
	box(body,Vector3(0,1.28,0),Vector3(2.54,0.16,length+0.06),GOLD if kind == "普速" else BLUE)
	box(body,Vector3(0,3.1,0),Vector3(2.5,0.14,length),WHITE)
	for i in 2:
		box(body,Vector3(0,3.28,6*i-3),Vector3(2,0.32,4.5),SILVER)
	for side in [-1,1]:
		box(body,Vector3(side*1.265,0.7,0),Vector3(0.045,0.3,length),BLUE if kind=="高铁" else GOLD)
	for car_id in [1,2,3]:
		var z: float = car_id*22.4
		box(body,Vector3(0,1.7,z-11.2),Vector3(2.1,2.5,0.5),INK)
		box(body,Vector3(0,1.7,z),Vector3(2.5,2.72,22),paint)
		box(body,Vector3(0,3.1,z),Vector3(2.5,0.14,22),WHITE)
		for side in [-1,1]:
			box(body,Vector3(side*1.25,1.3,z),Vector3(0.04,0.18,22),BLUE if kind=="高铁" else GOLD)
			for window in range(-9,10,2):
				box(body,Vector3(side*1.25,2.1,z+window),Vector3(0.05,0.86,1.6),GLASS)
			for bogie in [-8,8]:
				box(body,Vector3(side,0.4,z+bogie),Vector3(0.42,0.76,3),INK)
	if kind == "高铁":
		# 从驾驶室向前收窄的车鼻、双灯和倾斜风挡
		var nose := Bikes.new()
		nose._hull([[-14.12,.83,.001,.001],[-14.1,.83,.16,.12],[-13.94,.86,.62,.28],[-13.55,.95,1.00,.44],[-12.42,1.15,1.18,.70],[-11.2,1.49,1.25,1.11],[-10.6,1.62,1.25,1.37]],Color(WHITE),Shaper.GLOSS,24,.72)
		nose.pod(Vector3(0,1.17,-13.78),Vector3(.735,.112,.147),Shaper.GLOSS,Color(INK),.55,20,8)
		for d: float in [-1,1]:
			nose.pod(Vector3(.48*d,1.17,-13.89),Vector3(.15,.048,.046),Shaper.GLOSS,Color("fff4de"),.6,12,6)
		var front := MeshInstance3D.new()
		front.mesh = nose._body_mesh()
		body.add_child(front)
		box(body,Vector3(0,2.20,-11.89),Vector3(1.98,.086,1.58),GLASS).rotation.x = -.56
	else:
		box(body,Vector3(0,2,-11.04),Vector3(.065,1.18,.065),paint)
		box(body,Vector3(0,2.6,-11.08),Vector3(2.46,.08,.33),INK)
		box(body,Vector3(0,.47,-11.08),Vector3(2.46,.25,.22),INK)
		box(body,Vector3(0,.86,-11.04),Vector3(1.12,.43,.09),INK)
		for i in 4: box(body,Vector3(0,.71+i*.10,-11.1),Vector3(1.02,.026,.035),SILVER)
		for d in [-1,1]:
			box(body,Vector3(d*1.12,1.9,-11.10),Vector3(.047,1.21,.06),GOLD)
			box(body,Vector3(d*.89,.84,-11.025),Vector3(.56,.38,.04),INK)
	for side in [-1,1]:
		for z in range(-length/2+1,length/2,2):
			box(body,Vector3(side*1.27,2,z),Vector3(0.04,1.25,0.09),paint)
		for end in [-1,1]:
			var wheel := MeshInstance3D.new()
			wheel.mesh = CylinderMesh.new()
			wheel.mesh.material = finish("242833")
			wheel.rotation.z = PI/2
			wheel.scale.y = 0.12
			wheel.position = Vector3(side*1.19,0.5,end*(length*0.5-1.9))
			body.add_child(wheel)
		box(body,Vector3(side*0.89,0.86,-length*0.5),Vector3(0.46,0.22,0.1),"fffbce")
		sign_text(body,Vector3(0,2.8,side*(length*0.5+0.05)),title,0.0035,side<0)
	return body

func airport(parent: Node3D, at: Vector3) -> Node3D:
	var port := Node3D.new()
	port.name = "素塔机场场区"
	parent.add_child(port)
	port.position = at
	var apron := box(port,Vector3(0,-0.04,-75),Vector3(350,0.1,270),"78848a")
	apron.visibility_range_end = 2800
	for x in range(-135,136,9):
		box(port,Vector3(x,0.03,26),Vector3(4,0.02,0.22),WHITE)
	for x in [-55,55]:
		for z in range(12,60,4):
			box(port,Vector3(x,0.04,z),Vector3(22,0.02,0.15),WHITE)
	preload("res://脚本/机场建筑.gd").build(port)
	box(port,Vector3(64,16,-35),Vector3(5,32,5),SILVER)
	box(port,Vector3(64,32,-35),Vector3(12,5,12),GLASS)
	box(port,Vector3(0,0.12,-130),Vector3(1800,0.12,46),"434a51").visibility_range_end = 3500
	for x in range(-880,880,30):
		box(port,Vector3(x,0.2,-130),Vector3(14,0.05,0.6),WHITE)
	# G 既有机场搭手机型与原坐标保留，不参与新旅客航班。
	var plane := coach("飞机","")
	port.add_child(plane)
	plane.name = "待引导客机"
	plane.position = Vector3(-66,2,-8)
	return port
