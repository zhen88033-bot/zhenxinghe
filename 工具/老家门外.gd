extends SceneTree
## Godot --headless --script res://工具/老家门外.gd
## 53168–53232 夜景。沿用东院局部坐标，照片看不清的棚深、邻院跨度按现有巷口估算。
const S := preload("res://工具/造型.gd")
const LIME := Color("e6ddc8")
const RED := Color("a53e2e")
const STEEL := Color("90989b")
const BASE := Color("948e83")
const DARK := Color("434442")
var street := Node3D.new()

func _initialize() -> void:
	street.name = "老家门外"
	_front()
	_array()
	_neighbours()
	_lamp(18.67, 12.85, 0)
	_lamp(29.25, 19.6, PI)
	_own(street)
	var scene := PackedScene.new()
	var err := scene.pack(street)
	if err == OK:
		err = ResourceSaver.save(scene, "res://场景/老家门外.scn", ResourceSaver.FLAG_COMPRESS)
	street.free()
	quit(err)

func _own(parent: Node) -> void:
	for child in parent.get_children():
		child.owner = street
		_own(child)

func _rod(s: Shaper, a: Vector3, b: Vector3, r := 0.035, c := STEEL) -> void:
	s.tube(a, b, r, r, 6, S.METAL, c)

func _front() -> void:
	var s := S.new(53214)
	# 抹灰停在原有春联后面，保留原门洞与两扇门的回转范围。
	s.wall_x(0.15, 18.13, 14.119, 0.03, 0, 3.37, [[10.99, 13.63, 0, 2.42]], S.PLASTER, LIME)
	for span in [[0.15, 10.98], [13.64, 18.13]]:
		s.box(span[0], 0, 14.12, span[1], 0.29, 14.17, S.CONCRETE, BASE)
	s.box(-0.09, 3.31, 14.12, 18.39, 3.55, 14.415, S.METAL, RED)
	for x: float in [10.81, 13.81]:
		s.box(x-0.14, 0, 14.13, x+0.14, 0.42, 14.44, S.CONCRETE, BASE)
		s.box(x-0.15, 0.42, 14.13, x+0.15, 0.48, 14.45, S.CONCRETE, S.C.conc)
		s.box(x-0.12, 2.43, 14.13, x+0.12, 2.78, 14.39, S.CONCRETE, BASE)
	s.box(10.48, 2.76, 14.09, 14.14, 2.88, 14.8, S.CONCRETE, S.C.conc)
	s.box(10.45, 2.87, 14.08, 14.17, 2.92, 14.83, S.CONCRETE, BASE)
	# 挂笺挂在雨棚前沿，门扇往外开时从底下过，碰不着。
	for i in 5:
		var x := 11.08 + 0.55*i
		var col: Color = [Color("389273"), RED, Color("e4bb53"), RED, Color("389273")][i]
		s.box(x, 2.745, 14.77, x+0.26, 2.76, 14.79, S.WOOD, S.C.wood_dark)
		s.box(x, 2.59, 14.78, x+0.26, 2.75, 14.8, S.CLOTH, col)
		for j in 6:
			s.box(x+j*0.044, s.rnd(2.53,2.57), 14.78, x+j*0.044+0.034, 2.59, 14.8, S.CLOTH, col)
	# 粮房东山墙及菜园外墙
	s.wall_z(-7.3, 10.02, 18.155, 0.06, 0, 2.04, [], S.PLASTER, LIME)
	s.box(18.08, 1.94, -7.3, 18.21, 2.1, 10.02, S.METAL, RED)
	s.box(18.11, 0, -7.3, 18.22, 0.29, 14.14, S.CONCRETE, BASE)
	s.box(18.09, 0, 9.87, 18.15, 2.73, 14.134, S.PLASTER, LIME)
	s.quad(Vector3(18.15,2.72,14.134),Vector3(18.15,3.4,14.134),Vector3(18.15,2.78,9.87),Vector3(18.15,2.72,9.87),Vector3.RIGHT,S.PLASTER,LIME)
	_rod(s, Vector3(18.38,2.75,9.46), Vector3(18.38,3.48,14.4), 0.092, RED)
	# 门旁码柴的木架
	for x: float in [15.12,16.55]:
		for z: float in [14.35,14.96]:
			_rod(s,Vector3(x,0,z),Vector3(x,0.95,z),0.047,S.C.wood_dark)
	for i in 42:
		var a := Vector3(14.9+s.rnd(-0.23,0.22), 0.09+0.112*(i/6), 14.38+0.095*(i%6))
		var b := a+Vector3(s.rnd(1.52,2.31),s.rnd(-0.06,0.19),s.rnd(-0.14,0.14))
		s.tube(a,b,0.057,0.034,6,S.WOOD,s.vary(S.C.wood_dark,0.32),true,S.WOOD,S.C.wood_light)
		if i%3==0: _rod(s,a.lerp(b,0.67),b+Vector3(-0.12,0.28,0.14),0.019,S.C.wood_dark)
	s.col(15,0,14.24,16.8,0.91,15.02)
	street.add_child(s.build("南房外檐与柴架"))

# 两排朝南的斜板。屋面与檩条用同一倾角，柱下保留穿行空间。
func _array() -> void:
	var s := S.new(53227)
	# 东端让出逐日和破晓的停车位。
	s.at(-5,0,0)
	for z: float in [21.4,31.4]:
		s.at(0,0,z)
		for x: float in [-16,-11,-6,-1,4,9,14]:
			for d: float in [0,4,8]:
				var h := 5.45-0.25*d
				s.box(x-0.14,0,d-0.14,x+0.14,0.28,d+0.14,S.CONCRETE,BASE)
				_rod(s,Vector3(x,0,d),Vector3(x,h,d),0.064)
				s.col(x-0.09,0,d-0.09,x+0.09,h,d+0.09)
				for side in [-1,1]:
					if absf(x+side+1)>15: continue
					_rod(s,Vector3(x,h-1.24,d),Vector3(x+side*1.17,h-0.08,d),0.039)
			_rod(s,Vector3(x,5.4,0),Vector3(x,3.4,8),0.07)
			_rod(s,Vector3(x,4.94,0),Vector3(x,2.94,8),0.05)
			for i in 8:
				var a := Vector3(x,4.94-0.25*i,i)
				_rod(s,a,a+Vector3(0,0.335,0.5),0.025)
				_rod(s,a+Vector3(0,0.335,0.5),a+Vector3(0,-0.25,1),0.025)
		for d in 9:
			var y := 5.48-0.25*d
			s.box(-16.45,y-0.058,d-0.04,14.45,y+0.058,d+0.04,S.METAL,STEEL)
		s.push(Transform3D(Basis(Vector3.RIGHT,atan(0.25)),Vector3(0,5.54,0)))
		s.solid_box(-16.5,0,-0.45,14.5,0.08,8.7,S.METAL,Color("23334c"))
		for i in 32:
			s.box(i-16.52,-0.024,-0.45,i-16.48,0.092,8.7,S.METAL,STEEL)
		for i in 6:
			var d := i*1.83-0.45
			s.box(-16.52,-0.024,d-0.02,14.52,0.092,d+0.02,S.METAL,STEEL)
		s.pop()
		s.pop()
	# 汇流柜、走线管和东侧围网
	s.solid_box(13.41,0,22,14.33,0.32,22.75,S.CONCRETE,BASE)
	s.box(13.52,0.32,22.09,14.21,2.18,22.67,S.METAL,Color("c1c0af"))
	s.col(13.52,0.32,22.09,14.21,2.18,22.67)
	for y in [0.43,1.42]:
		s.box(13.58,y,22.06,14.15,y+0.63,22.09,S.METAL,STEEL)
		for j in 5: s.box(13.66,y+0.07*j+0.1,22.04,14.06,y+0.07*j+0.12,22.06,S.METAL,DARK)
	_rod(s,Vector3(14,2,22.35),Vector3(14,5.16,22.35),0.048,DARK)
	_fence(s,15.55,20.5,8,PI/2)
	_fence(s,-14.45,20.5,8,0)
	_fence(s,12.55,20.5,1,0)
	s.pop()
	street.add_child(s.build("场面光伏棚"))

func _fence(s: Shaper,x: float,z: float,count: int,yaw: float) -> void:
	s.at(x,0,z,-yaw)
	for i in count+1:
		_rod(s,Vector3(i*3,0,0),Vector3(i*3,1.37,0),0.045,DARK)
	for h in [0.15,0.65,1.15]:
		_rod(s,Vector3(0,h,0),Vector3(count*3,h,0),0.012,DARK)
	for i in count*6:
		for h in [0.15,0.65]:
			for sign_dir in [-1,1]:
				var a := Vector3(i*0.5+0.25,h+0.25,0)
				var b := Vector3(0.25,sign_dir*0.25,0)
				_rod(s,a-b,a+b,0.005,DARK)
	s.col(-0.04,0,-0.04,count*3+0.04,1.2,0.04)
	s.pop()

func _neighbours() -> void:
	var s := S.new(53184)
	# 对街已有红砖房，沿现有山墙和院界收边，不封邻院大门。
	s.at(30.79,0,4.4,-atan(11.1/1.0))
	s.box(0,0,-0.06,11.1,2.14,0.055,S.PLASTER,LIME)
	s.box(0,0,-0.08,11.1,0.28,0.08,S.CONCRETE,BASE)
	s.box(0,2.06,-0.15,11.1,2.25,0.13,S.TILE,RED)
	for i in 56:
		_rod(s,Vector3(i*0.2,2.24,-0.16),Vector3(i*0.2,2.24,0.16),0.061,RED)
	s.pop()
	s.at(30.38,0,15.93,-atan2(6.6,0.47))
	s.box(0,0,-0.05,6.6,2.22,0.06,S.PLASTER,LIME)
	s.box(0,0,-0.05,6.6,0.28,0.08,S.CONCRETE,BASE)
	for side in [0,1]:
		var a := Vector3(6.6*side,2.2,0.06)
		var b := Vector3(3.3,3.15,0.06)
		s.quad(a,b,Vector3(3.3,2.19,0.06),Vector3(3.3,2.19,0.06),Vector3.BACK,S.PLASTER,LIME)
		_rod(s,a,b,0.078,RED)
	s.box(1.1,0.36,0.06,2.34,1.31,0.55,S.METAL,S.C.white)
	s.col(1.1,0,0.06,2.34,1.31,0.55)
	s.tube(Vector3(1.61,0.83,0.55),Vector3(1.61,0.83,0.58),0.4,0.4,24,S.METAL,DARK,true)
	for i in range(-5,6):
		var r := sqrt(0.16-pow(i*0.07,2))
		_rod(s,Vector3(1.61-r,0.83+i*0.07,0.59),Vector3(1.61+r,0.83+i*0.07,0.59),0.012)
	for x in [1.26,2.19]:
		s.box(x,0,0.14,x+0.08,0.36,0.51,S.METAL,STEEL)
	s.path([Vector3(2.3,0.71,0.32),Vector3(2.68,0.71,0.15),Vector3(2.68,1.77,0.13),Vector3(4.8,1.66,0.12)],0.027,6,S.METAL,DARK)
	s.box(4.65,1.41,0.06,5,1.83,0.24,S.METAL,BASE)
	s.pop()
	# 隔街红棚，藏在院墙后
	s.solid_box(33,0,-3,40,3.38,3.3,S.CORRUGATED,RED)
	s.gable(32.7,40.3,3.6,3.42,0.15,4.56,-3.3,3.42,Color("536271"))
	for x in [33.07,39.93]:
		s.gable_end(x,0.14,3.6,3.42,0.15,4.56,-3.3,3.42,3.3,-3,3.3,RED)
	street.add_child(s.build("对街邻院"))

func _lamp(x: float,z: float,yaw: float) -> void:
	var s := S.new()
	s.tube(Vector3.ZERO,Vector3(0,7.6,0),0.155,0.092,10,S.CONCRETE,S.C.conc,true)
	s.col(-0.14,0,-0.14,0.14,7.6,0.14)
	_rod(s,Vector3(0,5.84,0),Vector3(1.59,6.61,0),0.052)
	_rod(s,Vector3(0,6.47,0),Vector3(1.48,6.56,0),0.032)
	s.box(1.36,6.52,-0.18,2.09,6.64,0.18,S.METAL,DARK)
	var uv := Vector2(6,0)
	s.quad(Vector3(1.4,6.51,-0.15),Vector3(2,6.51,-0.15),Vector3(2,6.51,0.15),Vector3(1.4,6.51,0.15),Vector3.DOWN,S.GLOW,Color("e4faff"),PackedVector2Array([uv,uv,uv,uv]))
	_rod(s,Vector3(0,4.54,0),Vector3(0.72,4.54,0))
	var pole := s.build("巷口路灯" if yaw == 0 else "对街路灯")
	pole.position = Vector3(x,0,z)
	pole.rotation.y = yaw
	street.add_child(pole,true)
	_light(pole,Vector3(1.72,6.39,0),Color("d6f3ff"),4.8,13)
	s = S.new()
	for i in 16:
		var a := i*TAU/16
		var b := (i+1)*TAU/16
		for j in 6:
			var pts := []
			for k in [j,j+1]:
				var r := 0.13+0.205*sin(PI*k/6)
				for angle in [a,b]:
					pts.append(Vector3(r*cos(angle),k*0.09,r*sin(angle)))
			s.quad(pts[0],pts[1],pts[3],pts[2],Vector3(cos(a),0,sin(a)),S.GLOW,Color("ff1423"),PackedVector2Array([uv,uv,uv,uv]))
		_rod(s,Vector3(0.12*cos(a),0,0.12*sin(a)),Vector3(0.13*cos(a),-0.73,0.13*sin(a)),0.015,RED)
	for h in [-0.06,0.54]:
		s.tube(Vector3(0,h,0),Vector3(0,h+0.07,0),0.145,0.145,12,S.METAL,Color("f6bf40"),true)
	var lantern := s.build("红灯笼")
	lantern.position = Vector3(0.61,3.94,0)
	pole.add_child(lantern)
	_light(lantern,Vector3(0,0.24,0),Color("ff2436"),1.7,4.6)

func _light(parent: Node3D, p: Vector3, tint: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.position = p
	light.light_color = tint
	light.light_energy = energy
	light.omni_range = reach
	light.distance_fade_enabled = true
	light.distance_fade_begin = 85
	parent.add_child(light)

