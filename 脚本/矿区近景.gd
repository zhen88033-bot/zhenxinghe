extends RefCounted
## 与现有设备轮廓配合的接地细节；路印和沟盖只画表面。
const Tread := preload("res://着色器/矿区车辙.gdshader")
const DARK := Color("454443")
const IRON := Color("646b69")
const CONCRETE := Color("918a7b")
const TIMBER := Color("807051")
const DRY_GRASS := [Color("76794e"),Color("8b8755"),Color("646f46")]

static func tracks(owner: Node3D, points: Array[Vector3], width: float, color: Color) -> void:
	var vertices := PackedVector3Array()
	var coords := PackedVector2Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var walked := 0.0
	for i in points.size():
		if i>0: walked += points[i-1].distance_to(points[i])
		var tangent := points[mini(i+1,points.size()-1)]-points[maxi(0,i-1)]
		var edge := tangent.cross(Vector3.UP).normalized()*width*0.5
		for k in 2:
			vertices.append(points[i]+edge*(k*2-1))
			normals.append(Vector3.UP)
			coords.append(Vector2(k,walked))
		if i>0:
			var j := (i-1)*2
			indices.append_array([j,j+2,j+1,j+1,j+2,j+3])
	for i in coords.size(): coords[i].y /= walked
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = coords
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var material := ShaderMaterial.new()
	material.shader = Tread
	material.set_shader_parameter("deposit",color)
	material.set_shader_parameter("route_length",walked)
	mesh.surface_set_material(0,material)
	var strip := MeshInstance3D.new()
	strip.name = "地面车辙"
	strip.mesh = mesh
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	strip.visibility_range_end = 130
	owner.add_child(strip)

static func drainage(s: Shaper, a: Vector3, b: Vector3, size: float, covered: bool) -> void:
	var p := (a+b)*0.5
	var h := a.distance_to(b)*0.5
	var d := size*0.5
	s.at(p.x,p.y,p.z,atan2(b.x-a.x,b.z-a.z))
	s.box(-d,0,-h,d,0.014,h,Shaper.CONCRETE,CONCRETE)
	s.box(-d*0.71,0.015,-h+0.02,d*0.71,0.019,h-0.02,Shaper.METAL,DARK)
	if covered:
		for j in floori(2*h/0.17):
			var z := -h+0.055+j*0.17
			s.box(-d*0.74,0.02,z,d*0.74,0.034,z+0.058,Shaper.SATIN_STEEL,IRON)
	else:
		for x: float in [-d*0.61,d*0.61]:
			s.box(x-0.031,0.018,-h,x+0.031,0.052,h,Shaper.KERB,CONCRETE.lightened(0.09))
	s.pop()

static func quarry(s: Shaper) -> void:
	drainage(s,Vector3(51.66,0.044,-29.9),Vector3(51.66,0.044,21.7),0.44,false)
	for z: float in [-30.9,-18.4,7.4,20.2]:
		drainage(s,Vector3(51.66,0.058,z-0.68),Vector3(51.66,0.058,z+0.68),0.48,true)
	# 设备底座落到铺面上，留下可见的底板、锚栓和检修格栅。
	for x: float in [38.78,49.17]:
		for z: float in [-39.48,-32.58]:
			_foot(s,Vector3(x,3.40,z),0.22)
	for z: float in [-27.9,-23.3,-18.6]:
		s.box(50.71,0.016,z-0.43,51.23,0.13,z+0.43,Shaper.CONCRETE,CONCRETE)
		for j in 4:
			s.box(50.75,0.131,z-0.40+j*0.21,51.19,0.144,z-0.32+j*0.21,Shaper.METAL,IRON)
	# 采坑边缘的碎石与筛分细料，范围离开车道和洒水区。
	for i in 52:
		var z := -39.1+s.rf()*49.5
		var x := s.rnd(55.0,57.9)
		var r := s.rnd(0.11,0.49)
		_stone(s,Vector3(x,r*0.27,z),r,[Color("a49a86"),Color("b3a28c"),Color("887e72")][i%3])

static func coal(s: Shaper) -> void:
	drainage(s,Vector3(17.1,0.091,-68.6),Vector3(47.0,0.091,-68.6),0.38,true)
	drainage(s,Vector3(-34.2,0.085,-60.6),Vector3(9.5,0.085,-60.6),0.45,false)
	# 轨端接缝与轨侧散料留在既有铁轨和护栏之外。
	for i in 106:
		var x := s.rnd(-48.0,48.0)
		if absf(x-15.0)<2.7: continue
		var r := s.rnd(0.035,0.135)
		var z := s.rnd(-72.6,-70.9)
		_stone(s,Vector3(x,0.11,z),r,[Color("434140"),Color("58514b"),Color("363638")][i%3])
	for x: float in [27.82,34.18]:
		for z: float in [-55.48,-52.92]: _foot(s,Vector3(x,0.12,z),0.16)

static func _foot(s: Shaper, p: Vector3, half: float) -> void:
	s.box(p.x-half,p.y,p.z-half,p.x+half,p.y+0.044,p.z+half,Shaper.SATIN_STEEL,IRON)
	for x: float in [-0.69,0.69]:
		for z: float in [-0.69,0.69]:
			var a := p+Vector3(x*half,0.044,z*half)
			s.tube(a,a+Vector3.UP*0.025,0.025,0.025,6,Shaper.METAL,DARK,true)

static func _stone(s: Shaper,p: Vector3,r: float,tint: Color) -> void:
	s.at(p.x,p.y,p.z,s.rnd(-PI,PI))
	s.ell(Vector3.ZERO,Vector3(r,r*s.rnd(0.45,0.70),r*s.rnd(0.72,1.21)),6,4,Shaper.EARTH,tint,0.30)
	s.pop()

static func remote(s: Shaper, code: String, color: Color) -> void:
	for x: float in [-6.84,6.84]:
		drainage(s,Vector3(x,0.012,0.23),Vector3(x,0.012,7.71),0.23,true)
	match code:
		"B3":
			var steel := Color("646d66")
			s.box(-1.73,0.025,-6.12,1.73,0.11,-5.88,Shaper.CONCRETE,CONCRETE)
			for x: float in [-1.74,1.74]:
				s.box(x-0.08,0.02,-7.63,x+0.08,0.13,-5.88,Shaper.CONCRETE,CONCRETE)
				_foot(s,Vector3(x,0.12,-6.0),0.11)
			for x: float in [-5.75,5.75]:
				s.at(x,0,-5.92)
				s.box(-0.53,0.015,-0.24,0.53,0.15,0.20,Shaper.CONCRETE,steel)
				for k in 5:
					var d := -0.40+k*0.20
					s.box(d,0.152,-0.18,d+0.055,0.165,0.16,Shaper.METAL,IRON)
				s.pop()
		"B4":
			for i in 26:
				var r := s.rnd(0.05,0.19)
				_stone(s,Vector3(s.rnd(-6.21,6.22),r*0.31,s.rnd(-7.20,-6.41)),r,[Color("8f6252"),Color("9d7d68"),Color("674c4a")][i%3])
			for x: float in [3.01,4.59]:
				s.box(x-0.046,0.016,-7.18,x+0.046,0.067,-4.99,Shaper.KERB,CONCRETE)
		"B5":
			for x: float in [-4.77,-2.87]:
				drainage(s,Vector3(x,0.019,-7.67),Vector3(x,0.019,-3.25),0.19,false)
				for i in 11:
					var r := s.rnd(0.042,0.10)
					_stone(s,Vector3(x+s.rnd(-0.12,0.08),r*0.32,s.rnd(-7.29,-3.92)),r,Color("746852"))
			for z: float in [-3.1,-4.6,-6.15,-7.74]:
				for x: float in [-4.93,-2.67]: _foot(s,Vector3(x,0.012,z),0.12)
		"B6":
			for x: float in [-5.92,-0.54]:
				for z: float in [-7.76,-6.14]: _foot(s,Vector3(x,0.014,z),0.17)
			for j in 3:
				_core_crate(s,Vector3(-3.92+j*1.43,0,-7.34),color)
		"B7":
			for x: float in [-1.16,1.16]:
				for z: float in [-7.72,-5.31]:
					s.box(x-0.11,0.018,z-0.11,x+0.11,0.144,z+0.11,Shaper.SLAB,Color("968c79"))
			for x: float in [-6.61,6.61]:
				_planter(s,Vector3(x,0,5.67))

static func _core_crate(s: Shaper,p: Vector3,tint: Color) -> void:
	s.at(p.x,p.y,p.z)
	s.box(-0.44,0.05,-0.235,0.44,0.43,0.235,Shaper.WOOD,TIMBER)
	for z: float in [-0.21,0.21]:
		s.box(-0.46,0.015,z-0.026,0.46,0.07,z+0.026,Shaper.WOOD,TIMBER.darkened(0.25))
	for x: float in [-0.35,0.35]:
		s.box(x-0.047,0.032,-0.242,x+0.047,0.453,0.242,Shaper.WOOD,TIMBER.lightened(0.23))
	s.box(-0.16,0.26,0.236,0.16,0.358,0.243,Shaper.PAINT,tint)
	s.pop()

static func _planter(s: Shaper,p: Vector3) -> void:
	s.at(p.x,p.y,p.z)
	s.box(-0.26,0.012,-0.83,0.26,0.26,0.83,Shaper.SLAB,CONCRETE)
	s.box(-0.21,0.25,-0.77,0.21,0.273,0.77,Shaper.SOIL,Color("6c6551"))
	for j in 28:
		var a := Vector3(s.rnd(-0.18,0.18),0.27,s.rnd(-0.73,0.73))
		var b := a+Vector3(s.rnd(-0.16,0.16),s.rnd(0.13,0.40),s.rnd(-0.17,0.17))
		var axis := Vector3(s.rnd(0.014,0.038),0,s.rnd(-0.024,0.024))
		for q in [a-axis,a+axis,b]: s.v(q,Vector3.UP,DRY_GRASS[j%3],Shaper.LEAF)
	s.pop()
