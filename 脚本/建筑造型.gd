extends RefCounted
## 局部原点在单元门，正面朝 +Z。
const P := Shaper.PLAIN
const SUN := Color("f4ae2d")
const BLUE := Color("236785")
const BRICK := Color("bd603b")
const DARK := Color("344553")
const WHITE := Color("f6eedb")
const SLAB := Color("aca9a3")

static func block(s: Shaper, at: Vector3, size: Vector3, color: Color, solid := false) -> void:
	var a := at-size/2
	var b := at+size/2
	if solid: s.solid_box(a.x,a.y,a.z,b.x,b.y,b.z,P,color)
	else: s.box(a.x,a.y,a.z,b.x,b.y,b.z,P,color)

static func part(parent: Node3D, title: String, at: Vector3, size: Vector3, color: Color, solid := false) -> MeshInstance3D:
	var s := Shaper.quick()
	block(s,Vector3.ZERO,size,color,solid)
	var m := s.build(title)
	parent.add_child(m)
	m.position = at
	return m

static func beam(s: Shaper, a: Vector3, b: Vector3, r := 0.055, color := SUN) -> void:
	s.tube(a,b,r,r,6,P,color,true)

static func ladder(s: Shaper, h: float) -> void:
	for x: float in [-0.38,0.38]: beam(s,Vector3(x,0,0),Vector3(x,h+1,0))
	for i in ceili(h*3): beam(s,Vector3(-0.38,i/3.0,0),Vector3(0.38,i/3.0,0),0.035)

static func house(levels: int, finished: int) -> MeshInstance3D:
	var s := Shaper.quick()
	s.solid_box(-8,0,-10,8,0.08,0.2,P,SLAB)
	for i in levels:
		s.at(0,i*3,0)
		s.solid_box(-8.2,2.88,-10.2,8.2,3,0.2,P,SLAB if i>=finished else WHITE)
		for x in [-7.85,-3,3,7.85]:
			for z in [-9.85,-0.18]: block(s,Vector3(x,1.44,z),Vector3(0.3,2.88,0.3),SLAB,true)
		if i<finished:
			var tint := Color("eed6ae") if i>0 else Color("cc8a66")
			if levels==6 and finished==6:
				s.wall_x(-8,8,-9.9,0.2,0,2.88,[[-0.82,0.82,0,2.26]],P,tint)
				_stairs(s,i)
				# 住户的一桌两凳，靠窗留出从前门到后楼梯的通道。
				block(s,Vector3(4.8,0.78,-2.4),Vector3(1.64,0.09,0.85),BRICK,true)
				for side in [-1,1]:
					block(s,Vector3(4.8+side*0.65,0.38,-2.4),Vector3(0.1,0.76,0.68),DARK,true)
					block(s,Vector3(4.8,0.27,-2.4+side),Vector3(0.62,0.48,0.48),BLUE,true)
			else: s.solid_box(-8,0,-10,8,2.88,-9.8,P,tint)
			for x in [-8,8]: block(s,Vector3(x,1.44,-5),Vector3(0.2,2.88,10),tint,true)
			s.wall_x(-8,8,0,0.22,0,2.88,[[-6.9,-4,0.84,2.42],[-1,1,0 if i==0 else 0.84,2.42],[4,6.9,0.84,2.42]],P,tint)
			for x: float in [-5.45,0,5.45]:
				if x==0 and i==0: continue
				var w := 2.9 if x else 2.0
				block(s,Vector3(x,1.63,0),Vector3(w,1.58,0.09),Color("537789"),true)
				block(s,Vector3(x,0.82,0.11),Vector3(w+0.3,0.12,0.4),WHITE)
				for k in [-1,0,1]: block(s,Vector3(x+k*w/2,1.63,0.09),Vector3(0.07,1.6,0.08),WHITE)
				block(s,Vector3(x,2,0.09),Vector3(w,0.07,0.08),WHITE)
		else:
			for x in range(-8,9,2):
				beam(s,Vector3(x,0,0.7),Vector3(x,3.6,0.7))
				beam(s,Vector3(x,0,0.7),Vector3(x+2,3,0.7),0.03)
			for y in [1,2,3]: beam(s,Vector3(-8,y,0.7),Vector3(8,y,0.7),0.045,BLUE)
		s.pop()
	return s.build("住宅")

## 楼后折返楼梯，整层平台接后门，半层平台转向。
static func _stairs(s: Shaper, level: int) -> void:
	s.solid_box(-2,-0.14,-11.8,2,0.01,-9.8,P,SLAB)
	for x in [-2,2]: block(s,Vector3(x,0.5,-10.95),Vector3(0.08,1,1.7),BLUE,true)
	if level==5:
		block(s,Vector3(-1,0.5,-11.8),Vector3(2,1,0.08),BLUE,true)
		return
	for i in 9:
		var h := (i+1)/6.0
		var z := -11.8-i*0.3
		s.solid_box(-2,h-0.21,z-0.3,-0.06,h,z,P,SLAB)
		s.solid_box(0.06,3-h-0.21,z-0.3,2,3-h,z,P,SLAB)
		for x in [-2,2]:
			var y := h if x<0 else 3-h
			block(s,Vector3(x,y+0.49,z-0.15),Vector3(0.07,1,0.3),BLUE,true)
	s.solid_box(-2,1.32,-16,2,1.5,-14.5,P,SLAB)
	block(s,Vector3(0,2,-16),Vector3(4,1,0.08),BLUE,true)
	for x in [-2,2]: block(s,Vector3(x,2,-15.25),Vector3(0.08,1,1.5),BLUE,true)

static func tower(parent: Node3D) -> Node3D:
	var s := Shaper.quick()
	block(s,Vector3(0,0.2,0),Vector3(3,0.4,3),SLAB,true)
	for i in 4:
		s.at(0,0,0,i*PI/2)
		beam(s,Vector3(-0.75,0,0.75),Vector3(-0.75,24,0.75),0.1)
		for j in 16:
			var x := 0.75 if j%2 else -0.75
			beam(s,Vector3(x,j*1.5,0.75),Vector3(-x,j*1.5+1.5,0.75))
			beam(s,Vector3(x,j*1.5,0.75),Vector3(-x,j*1.5,0.75))
		s.pop()
	s.at(0,0,1.55)
	ladder(s,21)
	s.pop()
	block(s,Vector3(0,20.9,0),Vector3(4,0.2,3),DARK,true)
	for x in [-1.9,1.9]:
		block(s,Vector3(x,21.5,0),Vector3(0.1,1,3),SUN,true)
	block(s,Vector3(0,21.5,-1.45),Vector3(4,1,0.1),SUN,true)
	parent.add_child(s.build("塔身"))
	s = Shaper.quick()
	for z: float in [-0.6,0.6]:
		for y in [0,1]: beam(s,Vector3(-7,y,z),Vector3(21,y,z),0.09)
		for i in range(-7,21):
			beam(s,Vector3(i,1-abs(i%2),z),Vector3(i+1,abs(i%2),z))
			beam(s,Vector3(i,0,z),Vector3(i,0,-z))
		beam(s,Vector3(-6,1,z),Vector3(0,5,0),0.04,DARK)
		beam(s,Vector3(0,5,0),Vector3(18,1,z),0.04,DARK)
		beam(s,Vector3(0,5,0),Vector3(0,0,z),0.09)
	block(s,Vector3(-5.6,-0.5,0),Vector3(2.5,1.4,1.9),SLAB)
	block(s,Vector3(1.7,-1,0),Vector3(1.5,2,1.6),BLUE)
	block(s,Vector3(1.7,-0.75,0),Vector3(1.6,1.1,1.7),Color("96cddd"))
	var arm := s.build("起重臂")
	parent.add_child(arm)
	arm.position.y = 24
	return arm

static func roller() -> Node3D:
	var s := Shaper.quick()
	block(s,Vector3(-0.65,0.88,0),Vector3(2.3,0.66,1.7),SUN)
	block(s,Vector3(-1.3,1.29,0),Vector3(0.9,0.25,1.6),DARK)
	for z: float in [-0.87,0.87]:
		s.tube(Vector3(-1,0.56,z*0.65),Vector3(-1,0.56,z),0.56,0.56,20,P,DARK,true)
		block(s,Vector3(0.92,0.68,z),Vector3(1.65,0.2,0.11),SUN)
		for x: float in [-0.65,0.43]: block(s,Vector3(x,2,z),Vector3(0.09,2,0.09),DARK)
	s.tube(Vector3(1.28,0.7,-0.81),Vector3(1.28,0.7,0.81),0.7,0.7,32,P,SLAB,true)
	block(s,Vector3(-0.14,3,0),Vector3(1.7,0.14,2.1),SUN)
	block(s,Vector3(-0.36,1.46,0),Vector3(0.6,0.25,0.68),DARK)
	block(s,Vector3(-0.65,1.78,0),Vector3(0.15,0.7,0.68),DARK)
	return s.build("压路机")
