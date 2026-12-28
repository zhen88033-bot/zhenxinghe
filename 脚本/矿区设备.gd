extends RefCounted
## 近处看得见的机械结构。固定件合入场地原有网格，活动件随各自设备移动。
const Mine := preload("res://脚本/矿区陈设.gd")
const DARK := Color("303d41")
const STEEL := Color("879494")
const RAIL := Color("e3a138")
const OXIDE := Color("7a4731")

static func hopper(s: Shaper, center: Vector3) -> void:
	s.at(center.x,0,center.z)
	for side: float in [-1,1]:
		s.at(0,0,0,0 if side>0 else PI)
		# 加劲肋、围檩和沿料斗侧面的检修平台
		for y: float in [6.62,8.16]:
			s.box(-2.91,y,-2.71,2.91,y+0.12,2.71,Shaper.METAL,DARK)
		for i in 7:
			var x := (i-3)*0.90
			s.box(x-0.045,6.67,2.6,x+0.045,8.17,2.68,Shaper.PAINT,OXIDE)
			s.tube(Vector3(x,6.62,2.63),Vector3(x*0.21,4.13,0.62),0.053,0.053,6,Shaper.METAL,OXIDE)
		s.box(-3.52,6.45,-2.77,-2.66,6.60,2.77,Shaper.SATIN_STEEL,DARK)
		Mine.rail(s,Vector3(-3.47,6.6,-2.73),Vector3(-3.47,6.6,2.73))
		for z: float in [-2.4,2.4]:
			s.tube(Vector3(-2.6,4.88,z),Vector3(-3.43,6.46,z),0.07,0.07,8,Shaper.METAL,DARK)
			for i in 4:
				var y := 0.24+i*0.34
				s.box(-2.77,y,z-0.17,-2.43,y+0.17,z+0.17,Shaper.PAINT,RAIL)
		s.pop()
	s.box(-0.81,4.04,-0.81,0.81,4.21,0.81,Shaper.METAL,DARK)
	s.pop()
	# 破碎机基础的拼缝、压顶和竖向承重墩。
	for x: float in [38.24,41.8,45.7,49.76]:
		s.box(x-0.21,0,-30.02,x+0.21,3.36,-29.78,Shaper.CONCRETE,Color("746e61"))
	for y: float in [0.19,1.68,3.21]:
		s.box(37.96,y,-40.04,50.04,y+0.12,-29.96,Shaper.CONCRETE,Color("6e665c"))
	for x: float in [40.64,47.36]:
		s.box(x-0.1,3.4,-31.55,x+0.1,6.63,-31.35,Shaper.METAL,DARK)
	Mine.light_head(s,Vector3(39.5,8.52,-32.1),Color("ffdfb3"))

static func flywheel() -> MeshInstance3D:
	var s := Shaper.quick()
	s.tube(Vector3(-0.13,0,0),Vector3(0.39,0,0),0.32,0.32,20,Shaper.SATIN_STEEL,DARK,true)
	for j in 8:
		s.push(Transform3D(Basis(Vector3.RIGHT,j*TAU/8),Vector3.ZERO))
		s.box(-0.075,0.31,-0.074,0.04,1.27,0.074,Shaper.PAINT,OXIDE)
		s.tube(Vector3(-0.106,1.12,0),Vector3(-0.07,1.12,0),0.056,0.056,6,Shaper.METAL,STEEL,true)
		s.pop()
	var wheel := s.build("破碎机飞轮")
	wheel.position = Vector3(39.69,5.2,-34.8)
	wheel.visibility_range_end = 115
	return wheel

static func bridge(s: Shaper) -> void:
	# 行走梁的外侧翼缘、腹板和角撑，全部避开抓斗行程。
	for side: float in [-1,1]:
		var x := side*3.2
		for y: float in [12.28,13.52]:
			s.box(x-0.42,y,-86.07,x+0.42,y+0.11,-53.93,Shaper.PAINT,DARK)
		for i in 17:
			var z := -85.86+i*1.98
			s.box(x-0.39,12.38,z,x+0.39,13.53,z+0.086,Shaper.PAINT,Color("ac6a21"))
		for z: float in [-83.5,-62.5]:
			var dz := signf(-73-z)
			var knee := Vector3(side*3.56,7.2,z+dz*0.73)
			s.tube(knee,Vector3(x,12.39,z+dz*5.1),0.14,0.14,8,Shaper.METAL,RAIL)
			s.tube(knee,Vector3(x,12.39,z-dz*2.1),0.13,0.13,8,Shaper.METAL,RAIL)
			for i in 4:
				var a := Vector3(side*4,0.4,z).lerp(Vector3(x,12.5,z+dz*1.3),0.05+i*0.043)
				s.tube(a,a+Vector3.UP*0.22,0.362,0.361,8,Shaper.PAINT,DARK)
	# 吊车司机室的观察窗、窗框、遮阳檐
	s.box(-2.71,11.92,-66.16,-0.69,12.06,-63.84,Shaper.PAINT,DARK)
	s.box(-2.61,10.72,-64.01,-0.79,11.85,-63.97,Shaper.GLOSS,Color("294653"))
	s.box(-0.82,10.72,-65.97,-0.77,11.85,-64.02,Shaper.GLOSS,Color("294653"))
	s.box(-1.74,10.71,-64,-1.66,11.87,-63.94,Shaper.PAINT,STEEL)
	for i in 13:
		var x := -3.25+i*0.5
		s.box(x,12.48,-54.01,x+0.24,12.88,-53.98,Shaper.PAINT,DARK)

static func sock(owner: Node3D, s: Shaper, base: Vector3) -> void:
	var pole := base+Vector3.UP*4.42
	s.tube(base,pole,0.065,0.036,10,Shaper.METAL,STEEL,true)
	for dy: float in [-0.23,0.23]:
		s.tube(pole,pole+Vector3(0.36,dy,0),0.015,0.015,6,Shaper.METAL,DARK)
	var cloth := CylinderMesh.new()
	cloth.height = 1.72
	cloth.top_radius = 0.23
	cloth.bottom_radius = 0.106
	cloth.cap_top = false
	cloth.cap_bottom = false
	cloth.radial_segments = 16
	cloth.rings = 19
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://着色器/矿区风向袋.gdshader")
	cloth.material = mat
	var bag := MeshInstance3D.new()
	bag.name = "风向袋"
	bag.mesh = cloth
	bag.rotation.z = PI/2
	bag.position = pole+Vector3.RIGHT*1.22
	bag.extra_cull_margin = 0.7
	bag.visibility_range_end = 130
	owner.add_child(bag)

static func station(owner: Node3D,s: Shaper,code: String) -> void:
	match code:
		"B3","B6":
			sock(owner,s,Vector3(-6.79,0,-7.61))
			if code=="B3":
				for x: float in [-0.83,0.83]:
					s.box(x-0.24,1.04,-6.21,x+0.24,1.36,-6.16,Shaper.PAINT,DARK)
					for j in 3:
						s.box(x-0.18,1.10+j*0.08,-6.157,x+0.14-j*0.05,1.13+j*0.08,-6.15,Shaper.PAINT,RAIL)
			else:
				s.box(3.92,3.27,-7.65,5.28,3.39,-6.35,Shaper.METAL,DARK)
				for z: float in [-7.59,-6.41]:
					Mine.rail(s,Vector3(3.96,3.39,z),Vector3(5.24,3.39,z))
				for x: float in [5.23,5.57]:
					s.tube(Vector3(x,0.04,-6.51),Vector3(x,3.98,-6.51),0.026,0.026,8,Shaper.PAINT,RAIL)
				for j in 13:
					var y := 0.23+j*0.29
					s.tube(Vector3(5.23,y,-6.51),Vector3(5.57,y,-6.51),0.019,0.019,7,Shaper.METAL,STEEL)
		"B4":
			# 沿露头架设防落石钢网，底部留出取样视线。
			for i in 7:
				var x := -6.0+2*i
				s.box(x-0.057,0,-6.91,x+0.057,3.34,-6.79,Shaper.METAL,DARK)
				s.box(x-0.075,3.16,-6.94,x+0.075,3.35,-6.76,Shaper.PAINT,RAIL)
				if i==6: break
				for j in 5:
					var y := 2.19+j*0.24
					s.tube(Vector3(x,y,-6.81),Vector3(x+2,y,-6.81),0.018,0.018,6,Shaper.METAL,STEEL)
				for j in 7:
					var a := x+(j+1)*0.25
					s.tube(Vector3(a,2.19,-6.81),Vector3(a,3.15,-6.81),0.012,0.012,5,Shaper.METAL,STEEL)
			Mine.light_head(s,Vector3(0,3.04,-6.62),Color("ffd398"))
		"B5":
			for side: float in [-1,1]:
				var x := -3.8+side*1.04
				var frames := [-3.1,-4.6,-6.15,-7.75]
				for i in frames.size():
					var z: float = frames[i]
					if i+1<frames.size():
						for y: float in [1.76,1.87]:
							s.path([Vector3(x,y,z),Vector3(x,y-0.12,z-0.76),Vector3(x,y,frames[i+1])],0.022,7,Shaper.PAINT,DARK if y<1.8 else OXIDE)
					s.box(x-0.057,1.67,z-0.09,x+0.057,1.96,z+0.09,Shaper.METAL,STEEL)
					for y: float in [1.71,1.92]:
						s.tube(Vector3(x,y,z),Vector3(x-side*0.078,y,z),0.03,0.03,6,Shaper.METAL,DARK,true)
		"B7":
			_garden(s)

static func _garden(s: Shaper) -> void:
	# 石池后的竹篱，避开两侧接水处。
	for side: float in [-1,1]:
		s.at(side*2.72,0,-7.8)
		for y: float in [0.34,1.26]:
			s.tube(Vector3(-1.24,y,0),Vector3(1.24,y,0),0.056,0.056,8,Shaper.WOOD,OXIDE,true)
		for i in 16:
			var x := -1.17+i*0.156
			s.tube(Vector3(x,0,-0.06),Vector3(x,1.53+0.08*sin(i*2.3),-0.06),0.065,0.057,8,Shaper.WOOD,Color("ab925f"),true)
		for i in 6:
			var p := Vector3(-1+i*0.4,0,-0.14)
			var h := 2.34+0.83*sin(i*2.4+side)
			var tip := p+Vector3(0.34*cos(i*1.8),h,0)
			s.tube(p,tip,0.038,0.019,8,Shaper.WOOD,Color("67733e"))
			for j in 5:
				var a := p.lerp(tip,0.57+0.10*j)
				var b := a+Vector3(0.36*(-1 if j%2 else 1),0.19,0.13)
				s.tube(a,b,0.014,0.006,5,Shaper.WOOD,Color("526538"))
				for k in 4:
					var stem := a.lerp(b,0.42+0.19*k)
					var end := stem+Vector3(0.25*cos(k*2.5+i),-0.21,0.17*sin(k*2.5+i))
					s.tube(stem,end,0.046,0.002,4,Shaper.LEAF,Color("56733b").lightened(0.045*k))
		s.pop()
