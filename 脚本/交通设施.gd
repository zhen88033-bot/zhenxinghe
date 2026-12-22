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
		sign_text(level,Vector3(0,4,13),"P    新华停车楼    "+["1F","2F","3F","B1"][floor_id],0.014)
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

## 轮子：原点在轴心，轴是 y（装上后绕 x 转 90°）。单车细辐条，电动车五根粗辐条加轮毂电机
func _bike_wheel(electric: bool) -> ArrayMesh:
	var s := Shaper.new(91 if electric else 90)
	var tire := 0.05 if electric else 0.03
	var r := 0.34 - tire
	var ring := []
	for i in 13:
		var a := -PI/2 + i*TAU/12
		ring.append([r + cos(a)*tire, sin(a)*tire])
	s.lathe(Vector3.ZERO, ring, 28, Shaper.PLAIN, Color("1e1f22"))
	var rim := r - tire*0.8
	s.lathe(Vector3.ZERO, [[rim - 0.025, -0.014], [rim, -0.016], [rim + 0.004, 0.0], [rim, 0.016], [rim - 0.025, 0.014], [rim - 0.025, -0.014]], 28, Shaper.CHROME, Color("c3c8cc"))
	if electric:
		s.lathe(Vector3.ZERO, [[0.0, -0.05], [0.09, -0.05], [0.1, -0.03], [0.1, 0.03], [0.09, 0.05], [0.0, 0.05]], 20, Shaper.PAINT, Color("2a2d33"))
		for i in 5:
			var a := i*TAU/5
			s.tube(Vector3(cos(a)*0.09, 0, sin(a)*0.09), Vector3(cos(a)*(rim - 0.02), 0, sin(a)*(rim - 0.02)), 0.018, 0.012, 6, Shaper.PAINT, Color(TEAL))
	else:
		s.lathe(Vector3.ZERO, [[0.0, -0.04], [0.025, -0.04], [0.025, 0.04], [0.0, 0.04]], 10, Shaper.CHROME, Color("c3c8cc"))
		for i in 24:
			var a := i*TAU/24
			var side := -1.0 if i % 2 else 1.0
			s.tube(Vector3(cos(a + 0.4*side)*0.025, side*0.03, sin(a + 0.4*side)*0.025), Vector3(cos(a)*(rim - 0.02), 0, sin(a)*(rim - 0.02)), 0.0025, 0.0025, 3, Shaper.CHROME, Color("d4d8db"))
	return s.mesh()

## 车身：车架、车把、车筐、挡泥板、链罩、曲柄、座、锁和二维码。车头朝 +x
func _bike_body(electric: bool) -> ArrayMesh:
	var s := Shaper.new(92 if electric else 93)
	var C := preload("res://脚本/车饰.gd")
	var paint := Color(TEAL if electric else GOLD)
	var dark := Color("23262c")
	var steel := Color("c3c8cc")
	var head := Vector3(0.5,0.98,0)
	# 车架：低跨的下管、立管、后叉、前叉
	s.path([head, Vector3(0.38,0.66,0), Vector3(0.18,0.4,0), Vector3(-0.02,0.34,0)], 0.03 if electric else 0.024, 10, Shaper.GLOSS, paint)
	s.path([Vector3(-0.02,0.34,0), Vector3(-0.12,0.6,0), Vector3(-0.2,0.84,0)], 0.024, 10, Shaper.GLOSS, paint)
	s.tube(head + Vector3(0.02,0.04,0), head + Vector3(0.07,-0.16,0), 0.032, 0.032, 12, Shaper.GLOSS, paint, true)
	for z: float in [-0.055, 0.055]:
		s.tube(Vector3(-0.02,0.34,z*0.6), Vector3(-0.61,0.34,z), 0.013, 0.011, 6, Shaper.GLOSS, paint)
		s.tube(Vector3(-0.18,0.78,z*0.4), Vector3(-0.61,0.34,z), 0.012, 0.011, 6, Shaper.GLOSS, paint)
		s.tube(head + Vector3(0.07,-0.16,z*0.4), Vector3(0.61,0.34,z), 0.016, 0.013, 8, Shaper.CHROME, steel)
	# 车把、把套、刹把、车铃
	s.tube(head + Vector3(0.02,0.04,0), Vector3(0.47,1.12,0), 0.016, 0.016, 8, Shaper.CHROME, steel)
	s.path([Vector3(0.4,1.13,-0.3), Vector3(0.46,1.14,-0.16), Vector3(0.47,1.13,0), Vector3(0.46,1.14,0.16), Vector3(0.4,1.13,0.3)], 0.012, 8, Shaper.CHROME, steel)
	for k: float in [-1, 1]:
		s.tube(Vector3(0.42,1.132,k*0.24), Vector3(0.39,1.128,k*0.33), 0.019, 0.019, 8, Shaper.PAINT, dark, true)
		s.path([Vector3(0.45,1.14,k*0.17), Vector3(0.48,1.13,k*0.22), Vector3(0.46,1.11,k*0.3)], 0.006, 4, Shaper.PAINT, dark)
	C.disc(s, Vector3(0.46,1.165,-0.13), Vector3.UP, 0.026, steel, Shaper.CHROME, 0.0, 14)
	s.tube(Vector3(0.46,1.14,-0.13), Vector3(0.46,1.165,-0.13), 0.026, 0.026, 14, Shaper.CHROME, steel)
	# 车筐和车灯
	var basket := Vector3(0.72,0.98,0)
	for y: float in [-0.1, 0.0, 0.11]:
		var w := 0.15 if y < 0 else 0.17
		s.path([basket + Vector3(-w,y,-0.18), basket + Vector3(w,y,-0.18), basket + Vector3(w,y,0.18), basket + Vector3(-w,y,0.18), basket + Vector3(-w,y,-0.18)], 0.006, 4, Shaper.PAINT, Color("2b2e34"))
	for i in 7:
		var z := -0.18 + i*0.06
		for x: float in [-1, 1]: s.tube(basket + Vector3(x*0.15,-0.1,z), basket + Vector3(x*0.17,0.11,z), 0.004, 0.004, 3, Shaper.PAINT, Color("2b2e34"))
	for i in 5:
		var x := -0.12 + i*0.06
		for z: float in [-1, 1]: s.tube(basket + Vector3(x,-0.1,z*0.18), basket + Vector3(x*1.13,0.11,z*0.18), 0.004, 0.004, 3, Shaper.PAINT, Color("2b2e34"))
	C.box(s, basket + Vector3(0,-0.105,0), Vector3(0.3,0.008,0.36), Shaper.PAINT, Color("2b2e34"))
	s.tube(head + Vector3(0.04,-0.04,0), basket + Vector3(-0.15,-0.05,0), 0.01, 0.01, 6, Shaper.PAINT, dark)
	s.ell(basket + Vector3(0.18,-0.12,0), Vector3(0.035,0.035,0.045), 12, 8, Shaper.PAINT, dark)
	C.disc(s, basket + Vector3(0.214,-0.12,0), Vector3.RIGHT, 0.03, Color("fff6dc"), Shaper.GLOW, 0.8, 14)
	# 挡泥板
	for x: float in [-0.61, 0.61]:
		var arc := []
		for i in 9:
			var a := deg_to_rad((25.0 if x > 0 else 15.0) + i*(16.0 if x > 0 else 18.0))
			arc.append(Vector3(x + cos(a)*0.39*(-1 if x < 0 else 1), 0.34 + sin(a)*0.39, 0))
		for i in arc.size() - 1:
			s.hexa([arc[i] + Vector3(0,0,-0.04), arc[i+1] + Vector3(0,0,-0.04), arc[i+1] + Vector3(0,0,0.04), arc[i] + Vector3(0,0,0.04),
				arc[i] + Vector3(0,0.012,-0.04), arc[i+1] + Vector3(0,0.012,-0.04), arc[i+1] + Vector3(0,0.012,0.04), arc[i] + Vector3(0,0.012,0.04)], Shaper.GLOSS, Color("e8e6df"))
	# 链罩、牙盘、曲柄和脚踏（电动车是踏板）
	if electric:
		C.box(s, Vector3(0.14,0.4,0), Vector3(0.5,0.035,0.28), Shaper.PAINT, dark)
		for i in 5: C.box(s, Vector3(-0.04 + i*0.09,0.42,0), Vector3(0.05,0.006,0.24), Shaper.PLAIN, Color("3c4048"))
		C.box(s, Vector3(-0.16,0.62,0), Vector3(0.34,0.3,0.19), Shaper.GLOSS, paint)
		C.box(s, Vector3(-0.16,0.62,0.097), Vector3(0.2,0.08,0.004), Shaper.PLAIN, Color("f4f6f6"))
		C.box(s, Vector3(-0.16,0.62,-0.097), Vector3(0.2,0.08,0.004), Shaper.PLAIN, Color("f4f6f6"))
		C.panel(s, Vector3(-0.07,0.7,0.1), Vector3.BACK, 0.03, 0.012, Color("3dff8a"), Shaper.SCREEN, 0.8)
		s.tube(Vector3(-0.61,0.34,0), Vector3(-0.61,0.34,0.08), 0.1, 0.1, 18, Shaper.PAINT, dark, true)
	else:
		C.box(s, Vector3(-0.3,0.36,0.075), Vector3(0.64,0.17,0.03), Shaper.GLOSS, Shaper.dim(paint, 0.85))
		C.disc(s, Vector3(-0.02,0.34,0.095), Vector3.BACK, 0.09, Shaper.dim(paint, 0.85), Shaper.GLOSS, 0.0, 18)
		for z: float in [-1, 1]:
			var foot := Vector3(-0.02,0.34,0) + Vector3(cos(0.6*z), sin(0.6*z)*z, 0)*0.15 + Vector3(0,0,z*0.11)
			s.tube(Vector3(-0.02,0.34,z*0.1), foot, 0.012, 0.01, 6, Shaper.CHROME, steel)
			C.box(s, foot + Vector3(0,0,z*0.05), Vector3(0.09,0.025,0.09), Shaper.PAINT, dark)
	# 座和座杆
	s.tube(Vector3(-0.2,0.84,0), Vector3(-0.24,0.92,0), 0.014, 0.014, 8, Shaper.CHROME, steel)
	s.ell(Vector3(-0.27,0.94,0), Vector3(0.15,0.045,0.1), 14, 8, Shaper.PAINT, dark)
	s.ell(Vector3(-0.17,0.94,0), Vector3(0.08,0.035,0.05), 12, 6, Shaper.PAINT, dark)
	# 后货架、智能锁和太阳能板、尾灯、二维码
	for z: float in [-1, 1]:
		s.path([Vector3(-0.3,0.7,z*0.06), Vector3(-0.38,0.72,z*0.08), Vector3(-0.8,0.72,z*0.08)], 0.009, 6, Shaper.CHROME, steel)
		s.tube(Vector3(-0.7,0.72,z*0.08), Vector3(-0.61,0.36,z*0.06), 0.008, 0.008, 6, Shaper.CHROME, steel)
	C.box(s, Vector3(-0.58,0.77,0), Vector3(0.3,0.09,0.17), Shaper.GLOSS, Color("f2f3f1"))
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
	return s.mesh()

func coach(kind: String, title: String) -> Node3D:
	var body := Node3D.new()
	if kind == "出租车":
		var car := MeshInstance3D.new()
		car.mesh = preload("res://脚本/街景造型.gd").car(Color(GOLD),false)
		body.add_child(car)
		box(body,Vector3(0,1.55,0),Vector3(0.84,0.24,0.32),TEAL)
		sign_text(body,Vector3(0,1.55,0.17),"TAXI",0.0025)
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
	var bus := kind == "公交"
	var paint := TEAL if bus else ("305841" if kind == "普速" else WHITE)
	var length := 10 if bus else 22
	box(body,Vector3(0,1.7,0),Vector3(2.5,2.72,length),paint)
	box(body,Vector3(0,2,0),Vector3(2.52,1.19,length+0.04),GLASS)
	box(body,Vector3(0,1.28,0),Vector3(2.54,0.16,length+0.06),GOLD if kind == "普速" else BLUE)
	box(body,Vector3(0,3.1,0),Vector3(2.5,0.14,length),WHITE)
	if bus:
		box(body,Vector3(0,3.28,0.2),Vector3(1.95,0.28,4.3),SILVER)
		for z in range(-1,2):
			box(body,Vector3(0,3.43,z),Vector3(1.65,0.04,0.56),"637584")
		box(body,Vector3(0,0.35,5),Vector3(2.5,0.2,0.12),INK)
		box(body,Vector3(0,0.7,5),Vector3(0.5,0.18,0.08),GOLD)
		for side in [-1,1]:
			box(body,Vector3(side*1.04,0.83,5.01),Vector3(0.22,0.54,0.1),"da3836")
			box(body,Vector3(side*1.44,2.22,-4.92),Vector3(0.26,0.42,0.2),INK)
			box(body,Vector3(side*1.25,2.5,-4.92),Vector3(0.54,0.12,0.13),INK)
		for z in [-3.92,1.2]:
			for dz in [-0.36,0.36]:
				box(body,Vector3(1.29,1.48,z+dz),Vector3(0.055,2.42,0.68),INK)
				box(body,Vector3(1.33,1.6,z+dz),Vector3(0.03,1.93,0.54),"426779")
		for i in 4:
			box(body,Vector3(0,0.86+i*0.09,5.02),Vector3(1.28,0.045,0.06),GLASS)
	else:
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
		box(body,Vector3(0,1.44,-12),Vector3(2.45,1.44,4),WHITE).rotation.x = -0.35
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

func airport(parent: Node3D, at: Vector3) -> void:
	var port := Node3D.new()
	parent.add_child(port)
	port.position = at
	var apron := box(port,Vector3(0,-0.04,-75),Vector3(350,0.1,270),"78848a")
	apron.visibility_range_end = 2800
	for x in range(-135,136,9):
		box(port,Vector3(x,0.03,26),Vector3(4,0.02,0.22),WHITE)
	for x in [-55,55]:
		for z in range(12,60,4):
			box(port,Vector3(x,0.04,z),Vector3(22,0.02,0.15),WHITE)
	for x in [-29,0,29]:
		box(port,Vector3(x,2.7,-8.5),Vector3(12,5.4,1),INK)
		for dx in [-3,-1,1,3]:
			box(port,Vector3(x+dx,2.3,-7.93),Vector3(1.87,4.5,0.15),"558096")
		box(port,Vector3(x,5.5,-6.5),Vector3(14,0.36,6),SILVER)
		for dx in [-6,6]:
			box(port,Vector3(x+dx,2.75,-4.5),Vector3(0.3,5.5,0.3),WHITE)
	for y in [3,6,11]:
		box(port,Vector3(0,y,-9),Vector3(94,0.12,0.6),SILVER)
	solid(port,Vector3(0,6,-24),Vector3(94,12,29),GLASS)
	box(port,Vector3(0,12,-20),Vector3(102,1,42),WHITE)
	for i in range(-44,45,4):
		box(port,Vector3(i,6,-9),Vector3(0.26,12,0.7),SILVER)
	sign_text(port,Vector3(0,9,-8),"呼和浩特白塔机场    HET",0.052)
	box(port,Vector3(64,16,-35),Vector3(5,32,5),SILVER)
	box(port,Vector3(64,32,-35),Vector3(12,5,12),GLASS)
	box(port,Vector3(0,0.12,-130),Vector3(1800,0.12,46),"434a51").visibility_range_end = 3500
	for x in range(-880,880,30):
		box(port,Vector3(x,0.2,-130),Vector3(14,0.05,0.6),WHITE)
	var plane := coach("飞机","")
	port.add_child(plane)
	plane.position = Vector3(-66,2,-8)
