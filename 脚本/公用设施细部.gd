extends RefCounted
## 所有静态小件并入站房原有批次，不给阀门、仪表或走道增设碰撞。
const Parts := preload("res://脚本/楼房细部.gd")
const STEEL := Shaper.INDUSTRIAL_STEEL
const PAINT := Shaper.INDUSTRIAL_PAINT
const IRON := Color("364957")
const ZINC := Color("b6c2c5")
const GOLD := Color("efac32")
const BLUE := Color("216a91")
const RED := Color("b83e2a")
const F := 0.06

static func pipe(s: Shaper, a: Vector3, b: Vector3, r: float, c := ZINC) -> void:
	s.tube(a,b,r,r,10,STEEL,c,true)

static func collar(s: Shaper, p: Vector3, axis: Vector3, r: float) -> void:
	var d := axis*r*0.25
	pipe(s,p-d,p+d,r*1.38,ZINC)
	pipe(s,p-d*0.18,p+d*0.18,r*1.4,IRON)

static func turbine(s: Shaper) -> void:
	# 环氧检修带、地脚、分缸法兰及紧固件
	for z: float in [38.25,43.75]:
		s.box(22.9,F+0.01,z-0.055,45.6,F+0.019,z+0.055,Shaper.PLAIN,GOLD)
		s.box(23.45,F+0.01,z-0.37,45.05,F+0.015,z+0.37,Shaper.INDUSTRIAL_FLOOR,IRON)
		for k in 33:
			var x := 23.5+k*0.65
			s.box(x,F+0.016,z-0.36,x+0.035,F+0.02,z+0.36,STEEL,ZINC)
	for x: float in [23.1,45.4]:
		s.box(x,F+0.011,38.26,x+0.1,F+0.02,43.74,Shaper.PLAIN,GOLD)
	for q in [[24.68,0.78],[26.5,0.96],[27.31,1.0],[28.9,1.36],[29.2,1.55],[31.42,1.55],[32.28,0.9]]:
		s.at(q[0],F+2.1,41)
		var r: float = q[1]+0.09
		s.tube(Vector3.LEFT*0.08,Vector3.RIGHT*0.08,r,r,32,PAINT,Color("286755"),true)
		for i in 16:
			var p := Vector3(0,sin(i*TAU/16),cos(i*TAU/16))*(r-0.05)
			s.tube(p-Vector3.RIGHT*0.12,p+Vector3.RIGHT*0.12,0.046,0.046,6,STEEL,ZINC,true)
		s.pop()
	for x: float in [25.6,28.2,30.3]:
		for y: float in [4.2,5.3]: collar(s,Vector3(x,y,41),Vector3.UP,0.4 if x>30 else 0.32)
	for x: float in [24.1,33,41.5,44.2]:
		s.box(x-0.45,1.06,40.17,x+0.45,1.18,41.83,STEEL,IRON)
		s.box(x-0.39,2.32,40.26,x+0.39,2.45,41.74,STEEL,ZINC)
		for dx: float in [-0.27,0.27]:
			s.lathe(Vector3(x+dx,2.45,41.6),[[0.065,0],[0.065,0.07],[0,0.07]],6,STEEL,IRON)
	for y: float in [1.27,1.49]:
		pipe(s,Vector3(23.8,y,42.78),Vector3(44.3,y,42.78),0.055,Color("c48241"))
		for x: float in [24,28,32,36,40,44]:
			collar(s,Vector3(x,y,42.78),Vector3.RIGHT,0.055)
			s.box(x-0.04,1.06,42.7,x+0.04,1.56,42.76,STEEL,IRON)
	# 护栏在三个读表位留缺口
	for span in [[25.4,32.2],[33.8,40.2],[41.8,44.5]]:
		for y: float in [0.56,1.05]: pipe(s,Vector3(span[0],y,43.6),Vector3(span[1],y,43.6),0.035,GOLD)
		for x: float in span: pipe(s,Vector3(x,F,43.6),Vector3(x,1.05,43.6),0.04,GOLD)
	for y: float in [0.56,1.05]: pipe(s,Vector3(24,y,38.4),Vector3(44.5,y,38.4),0.035,GOLD)
	for x: float in [22,29,36,43]:
		s.box(x,9.7,34.25,x+0.18,10,47.75,STEEL,IRON)
		for z: float in [36,45]:
			pipe(s,Vector3(x,7.6,z),Vector3(x,9.8,z),0.035,IRON)
			s.lathe(Vector3(x,7.5,z),[[0.47,0],[0.17,0.32],[0.17,0.48],[0,0.48]],12,STEEL,IRON)
			Parts.lit(s,x-0.29,7.47,z-0.29,x+0.29,7.51,z+0.29,Color("ffe8ba"),2.0)

static func substation(s: Shaper) -> void:
	# 双排桁架，悬垂串上端接横梁，底端分相引到主变
	s.box(-56.15,9.9,-46.12,-23.85,10.08,-45.88,STEEL,IRON)
	for k in 24:
		var x := -56+k*4.0/3
		pipe(s,Vector3(x,8.92,-46),Vector3(x+0.67,9.95,-46),0.065)
		pipe(s,Vector3(x+0.67,9.95,-46),Vector3(x+1.34,8.92,-46),0.065)
	for k in 9:
		var x := -54.0+k*3.6
		pipe(s,Vector3(x,7.74,-46),Vector3(x,8.8,-46),0.038,IRON)
		var tx := -47.0 if k<3 else -33.0
		if k<3 or k>=6:
			var end := Vector3(tx+k%3-1,F+3.68,-40.3)
			s.path([Vector3(x,7.78,-46),Vector3(lerpf(x,end.x,0.55),5.3,-43.6),end,end-Vector3.UP*0.45],0.036,6,STEEL,IRON)
		else:
			pipe(s,Vector3(x,7.76,-46),Vector3(x,7.76,-49.6),0.035,IRON)
			pipe(s,Vector3(x,F,-49.6),Vector3(x,7.76,-49.6),0.085,IRON)
	for x: float in [-47,-33]:
		s.at(x,F,-40)
		s.box(-1.85,2.68,-1.1,1.85,2.8,1.1,STEEL,IRON)
		for dx: float in [-1.2,1.2]:
			s.box(dx-0.065,2.8,0.45,dx+0.065,3.05,0.75,STEEL,IRON)
			collar(s,Vector3(dx,3.2,0.6),Vector3.RIGHT,0.25)
		for y: float in [0.65,2.35]:
			pipe(s,Vector3(-1.6,y,1.67),Vector3(1.6,y,1.67),0.09,IRON)
		s.box(-1.14,2.04,1.81,1.14,2.65,1.92,PAINT,Color("f4e8c5"))
		for k in 3:
			pipe(s,Vector3(k-1,2.78,-0.3),Vector3(k-1,3.76,-0.3),0.048,IRON)
			pipe(s,Vector3(k-1,3.61,-0.3),Vector3(k-1,3.72,-0.3),0.1,[GOLD,Color("3c9462"),RED][k])
		s.pop()
	# 电缆沟沿主变区外绕行
	for k in 44:
		s.box(-55+k,F,-35.5,-54.02+k,F+0.025,-34.5,Shaper.CONCRETE,Color("798284"))
	for x: float in [-42,-15]:
		s.box(x-1.65,1.07,-24.06,x+1.65,1.73,-23.958,PAINT,Color("fff3cf"))

static func filter_hall(s: Shaper) -> void:
	for x: float in [38.2,44.5,50.3,56.5,62.6,69.6]:
		s.box(x-0.1,4.18,-30.8,x+0.1,4.31,-12.5,STEEL,BLUE)
		for k in 6:
			var z := -30.6+k*3
			pipe(s,Vector3(x,4.25,z),Vector3(x,4.99,z+1.5),0.055)
			pipe(s,Vector3(x,4.99,z+1.5),Vector3(x,4.25,z+3),0.055)
		Parts.lit(s,x-0.1,4.1,-16,x+0.1,4.18,-14,Color("daefff"),1.5)
	for x: float in [44.5,56.5]:
		for y: float in [1.4,1.88]:
			pipe(s,Vector3(x-4.6,y,-29.3),Vector3(x+4.6,y,-29.3),0.04,BLUE)
		for k in 5:
			pipe(s,Vector3(x-4.6+k*2.3,1,-29.3),Vector3(x-4.6+k*2.3,1.9,-29.3),0.035,BLUE)
		for dx: float in [-3,0,3]:
			s.path([Vector3(x+dx,3.3,-30.8),Vector3(x+dx,3.3,-28),Vector3(x+dx,0.7,-28)],0.14,12,PAINT,BLUE)
			collar(s,Vector3(x+dx,2.4,-28),Vector3.UP,0.14)
	for z: float in [-19.2,-18.7]:
		for i in 10:
			var x := 39.6+i*2.46
			collar(s,Vector3(x,0.41,z),Vector3.RIGHT,0.18)
			s.box(x-0.16,F,z-0.23,x+0.16,0.21,z+0.23,STEEL,IRON)
	s.box(38,F+0.005,-17.96,62.5,F+0.014,-17.87,Shaper.PLAIN,GOLD)
	for x: float in [38.2,50.3,62.6,69.6]:
		s.box(x-0.17,F,-12.77,x+0.17,1.45,-12.43,PAINT,BLUE)
		for y: float in [1.05,1.26]: s.box(x-0.18,y,-12.78,x+0.18,y+0.09,-12.42,PAINT,GOLD)

static func clarifier(parent: Node3D, s: Shaper, p: Vector3, r: float, mat: ShaderMaterial) -> void:
	var water := MeshInstance3D.new()
	var disk := CylinderMesh.new()
	disk.top_radius = 1.0
	water.scale = Vector3(r-0.35,1,r-0.35)
	disk.bottom_radius = disk.top_radius
	disk.radial_segments = 64
	disk.height = 0.02
	disk.material = mat
	water.mesh = disk
	water.position = p+Vector3.UP*1.13
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(water)
	s.lathe(p,[[r+0.015,0.22],[r+0.015,0.46],[r,0.46]],44,PAINT,BLUE)
	s.lathe(p,[[r+0.015,1.31],[r+0.015,1.51],[r-0.36,1.51]],44,PAINT,BLUE)
	for k in 22:
		s.at(p.x,0,p.z,k*TAU/22)
		s.box(-0.12,0,r-0.08,0.12,1.31,r+0.16,Shaper.CONCRETE,Color("989e9c"))
		s.pop()

static func bridge(s: Shaper, r: float) -> void:
	s.lathe(Vector3(0,2.32,0),[[0.52,0],[0.52,0.28],[0.35,0.33],[0.35,0.72],[0,0.72]],16,PAINT,BLUE)
	s.box(-0.38,1.56,r-0.65,0.38,2.2,r-0.15,PAINT,BLUE)
	for x: float in [-0.48,0.48]:
		pipe(s,Vector3(x,3.27,0),Vector3(x,3.27,r-0.1),0.035,GOLD)
		for i in 5: pipe(s,Vector3(x,2.3,i*(r-0.1)/4),Vector3(x,3.27,i*(r-0.1)/4),0.03,GOLD)
		for k in 8:
			var z := k*(r-0.1)/8
			pipe(s,Vector3(x,2.2,z),Vector3(x,1.65,z+0.5),0.045,BLUE)
			pipe(s,Vector3(x,1.65,z+0.5),Vector3(x,2.2,z+(r-0.1)/8),0.045,BLUE)
		pipe(s,Vector3(x,1.65,0),Vector3(x,1.65,r-0.1),0.06,BLUE)

static func solar(parent: Node3D, s: Shaper, p: Vector3, mesh: PlaneMesh) -> void:
	var glass := MeshInstance3D.new()
	glass.mesh = mesh
	glass.transform = Transform3D(Basis(Vector3.RIGHT,0.5),p).translated_local(Vector3.UP*0.016)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(glass)
	for dx: float in [-1.8,1.8]:
		s.at(p.x+dx,F,p.z)
		s.box(-0.24,0,-0.84,0.24,0.16,0.77,Shaper.CONCRETE,Color("969388"))
		pipe(s,Vector3(0,0.14,-0.6),Vector3(0,0.71,0.55),0.045)
		pipe(s,Vector3(0,1.35,-0.72),Vector3(0,0.62,0.68),0.05)
		s.pop()
	for dx: float in [-0.3,0.3]:
		s.box(p.x+dx-0.035,F,p.z-0.13,p.x+dx+0.035,F+0.28,p.z,STEEL,IRON)
	s.box(p.x-0.42,F+0.27,p.z-0.22,p.x+0.42,F+0.8,p.z+0.1,PAINT,IRON)
	s.path([p+Vector3(-1,-0.17,0),p+Vector3(-0.7,-0.65,0),p+Vector3(0,-0.45,0)],0.025,6,Shaper.PLAIN,IRON)

static func heat(s: Shaper) -> void:
	s.at(-112,0,-19)
	# 管卡、压力表支管和泵组回水
	s.box(0.14,F+0.011,0.14,10.86,F+0.018,8.86,Shaper.INDUSTRIAL_EPOXY,Color("738988"))
	for x: float in [3.85,7.15]:
		s.box(x,0.08,4.6,x+0.08,0.085,8.87,Shaper.PLAIN,GOLD)
	for x: float in [2,4.6]:
		for dx: float in [-0.33,0.33]:
			for y: float in [0.48,1.82]:
				pipe(s,Vector3(x+dx,y,1.56),Vector3(x+dx,y,3.52),0.033)
		for dx: float in [-0.24,0.24]:
			for y: float in [0.51,1.66]: collar(s,Vector3(x+dx,y,3.62),Vector3.BACK,0.07)
	for x: float in [7.4,9.4]:
		for k in 8:
			var dx := x-0.48+k*0.095
			pipe(s,Vector3(dx,0.71,1.9),Vector3(dx+0.032,0.71,1.9),0.297,Color("246251"))
		s.path([Vector3(x+0.45,0.71,1.9),Vector3(x+0.45,0.71,2.85),Vector3(x+0.45,0.71,3.1),Vector3(x+0.45,F,3.1)],0.11,10,PAINT,BLUE)
		collar(s,Vector3(x+0.45,0.71,2.63),Vector3.BACK,0.11)
		collar(s,Vector3(x+0.45,1.43,1.9),Vector3.UP,0.07)
	for y: float in [0.32,1.01,1.81,2.71]: collar(s,Vector3(5.8,y,5.2),Vector3.UP,0.09)
	pipe(s,Vector3(5.8,1.76,5.2),Vector3(6.4,1.76,5.2),0.035)
	pipe(s,Vector3(6.4,1.76,5.2),Vector3(6.4,1.76,5.3),0.035)
	for x: float in [1.1,3.3,6.8,10.3]:
		s.box(x,2.6,3.65,x+0.06,3.6,3.72,STEEL,IRON)
		s.box(x,2.6,3.65,x+0.06,2.67,4.12,STEEL,IRON)
	for y: float in [2.8,3.1]:
		s.box(2.84,y-0.11,3.96,3.62,y+0.11,4.09,PAINT,RED if y>3 else BLUE)
	s.box(0.13,0.08,0.13,10.86,1.17,0.16,Shaper.WALL_TILE,Color("c7d5cd"))
	s.pop()

static func home(s: Shaper, x: float, z: float, cloth: Color) -> void:
	s.at(x,0,z)
	# 灶台的釉面砖、吊柜、烟机和暖色工作灯
	s.box(0.12,0.9,0.121,3.34,2.52,0.14,Shaper.WALL_TILE,Color("dce2d6"))
	s.box(0.12,1.57,0.14,3.34,1.64,0.15,Shaper.CERAMIC,cloth)
	for i in 5:
		var u := 0.32+i*0.574
		s.box(u,0.14,0.75,u+0.56,0.84,0.774,Shaper.VENEER,cloth.lightened(0.26))
		s.box(u+0.15,0.72,0.775,u+0.4,0.75,0.81,STEEL,IRON)
	for u: float in [0.96,1.36,2.65]:
		s.box(u,1.86,0.14,u+0.39,2.52,0.52,Shaper.VENEER,Color("c99a68"))
		s.box(u+0.29,1.92,0.52,u+0.32,2.11,0.55,STEEL,IRON)
	s.box(1.98,1.97,0.15,2.4,2.99,0.49,Shaper.SATIN_STEEL,ZINC)
	s.box(1.76,1.85,0.15,2.64,2.03,0.69,STEEL,IRON)
	s.box(1.78,1.88,0.69,2.62,1.98,0.7,Shaper.SATIN_STEEL,ZINC)
	Parts.lit(s,1.88,1.84,0.52,2.49,1.85,0.59,Color("fff1ca"),1.5)
	for u: float in [2,2.36]:
		for dx: float in [-0.115,0.115]: s.box(u+dx-0.009,0.98,0.34,u+dx+0.009,1.019,0.52,STEEL,IRON)
		s.lathe(Vector3(u,0.98,0.61),[[0.033,0],[0.033,0.026],[0,0.026]],10,STEEL,ZINC)
	s.lathe(Vector3(2,1.17,0.43),[[0.134,0],[0.075,0.025],[0.024,0.025],[0.024,0.06],[0,0.06]],16,STEEL,IRON)
	s.box(2.11,1.09,0.405,2.31,1.13,0.455,Shaper.GLOSS,IRON)
	for i in 3:
		var u := 2.77+i*0.145
		s.lathe(Vector3(u,0.9,0.36),[[0.059,0],[0.059,0.16],[0.032,0.19],[0,0.19]],12,Shaper.GLOSS,[cloth,Color("efe1c8"),Color("885239")][i])
		pipe(s,Vector3(u,1.09,0.36),Vector3(u,1.13,0.36),0.039,GOLD)
	# 燃气入户管、铜活接及计数器
	pipe(s,Vector3(0.52,1.95,0.23),Vector3(0.52,3,0.23),0.022,GOLD)
	for y: float in [1.36,1.48]:
		s.lathe(Vector3(0.7,y-0.026,0.23),[[0.032,0],[0.032,0.052],[0,0.052]],6,STEEL,Color("bd873d"))
	for i in 6:
		var u := 0.518+i*0.028
		s.box(u,1.753,0.335,u+0.019,1.806,0.339,Shaper.PLAIN,RED if i>3 else Color("e4dfc9"))
		s.box(u+0.005,1.763,0.339,u+0.014,1.796,0.34,Shaper.PLAIN,IRON)
	# 窗台、护墙、成组暖气联箱
	s.box(0.14,F,6.84,1.2,0.83,6.88,Shaper.WAINSCOT,Color("bba487"))
	s.box(2.31,F,6.84,7.47,0.83,6.88,Shaper.WAINSCOT,Color("bba487"))
	s.box(3.48,0.9,6.66,6.52,0.95,7.16,Shaper.QUARTZ,Color("c8bcaa"))
	for y: float in [0.26,0.74]: pipe(s,Vector3(3.85,y,6.71),Vector3(6.16,y,6.71),0.044,ZINC)
	pipe(s,Vector3(3.24,2.52,6.68),Vector3(6.82,2.52,6.68),0.023,IRON)
	for u: float in [3.28,6.3]:
		for i in 6:
			s.box(u+i*0.075,0.94,6.56+0.023*(i%2),u+i*0.075+0.078,2.52,6.61,Shaper.CLOTH,cloth.lightened(0.06*(i%2)))
	s.pop()


static func weather_mast(parent: Node3D, s: Shaper, base: Vector3) -> MeshInstance3D:
	s.at(base.x,base.y,base.z)
	s.solid_box(-0.46,0,-0.46,0.46,0.25,0.46,Shaper.CONCRETE,Color("a2a49f"))
	pipe(s,Vector3.ZERO,Vector3.UP*5.7,0.076,ZINC)
	for i in 4:
		pipe(s,Vector3.UP*(1+i),Vector3.UP*(1.45+i),0.08,RED)
	s.box(-0.32,0.72,-0.2,0.32,1.45,0.24,PAINT,Color("e6e7da"))
	s.box(-0.26,1.14,0.24,0.26,1.36,0.25,Shaper.GLOSS,IRON)
	pipe(s,Vector3(0,4.75,0),Vector3(1.2,4.75,0),0.04,IRON)
	for i in 7:
		s.lathe(Vector3(1.1,4.27+i*0.07,0),[[0.24,0],[0.19,0.06],[0,0.06]],12,PAINT,Color("ecebe4"))
	s.pop()
	var cups := Shaper.quick()
	for k in 3:
		cups.at(0,0,0,k*TAU/3)
		pipe(cups,Vector3.ZERO,Vector3.RIGHT*0.58,0.024,IRON)
		cups.push(Transform3D(Basis(Vector3.RIGHT,PI/2),Vector3(0.58,0,0)))
		cups.lathe(Vector3.ZERO,[[0,-0.15],[0.12,-0.1],[0.16,0],[0.14,0],[0.11,-0.07],[0,-0.12]],12,PAINT,GOLD)
		cups.pop()
		cups.pop()
	var rotor := cups.build("观测风杯")
	rotor.position = base+Vector3.UP*5.7
	parent.add_child(rotor)
	return rotor
