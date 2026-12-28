extends RefCounted
## 合批布置矿区的步行标线、设备围护和工作照明。
const Parts := preload("res://脚本/楼房细部.gd")
const INK := Color("353f43")
const STEEL := Color("758085")
const AMBER := Color("d9a64d")
const PALE := Color("e9dcb7")
const RUST := Color("885b43")
const STRATA := [Color("736354"),Color("9c8470"),Color("594e49"),Color("ae9a81")]
const CHECKS := {
	"B3": ["机架停用铭牌","封样批号牌"],
	"B4": ["矿层露头标记","轨端止挡牌"],
	"B5": ["铜矿脉标记","金色样层标记"],
	"B6": ["岩心深度挂牌","排水刻度尺"],
	"B7": ["泉眼水位尺","泉边温度计"],
}
const READINGS := {
	"B3": ["停用封签 03","封样批次 27"],
	"B4": ["赤铁矿 · 二层","北端止挡 · 03"],
	"B5": ["铜矿 · 绿锈带","金色样层 · C2"],
	"B6": ["岩心段 · 12–14 m","池面 · II 格"],
	"B7": ["水位 · 第三格","泉温 · 19 ℃"],
}

static func walkway(s: Shaper, a: Vector3, b: Vector3, width: float, tint: Color) -> void:
	var half := a.distance_to(b)*0.5
	var yaw := atan2(b.x-a.x,b.z-a.z)
	var p := (a+b)*0.5
	s.at(p.x,p.y,p.z,yaw)
	s.box(-width*0.5,0,-half,width*0.5,0.012,half,Shaper.CONCRETE,tint)
	for x: float in [-width*0.5,width*0.5]:
		s.box(x-0.027,0.013,-half,x+0.027,0.022,half,Shaper.PAINT,PALE)
	for j in range(1,ceili(half/1.2)*2):
		var z := -half+j*1.2
		if z+0.36>=half: break
		s.box(-0.026,0.014,z,0.026,0.020,z+0.36,Shaper.PAINT,PALE)
	s.pop()

static func rail(s: Shaper, a: Vector3, b: Vector3) -> void:
	var n := ceili(a.distance_to(b)/2.4)
	if n==0: return
	for j in n+1:
		var p := a.lerp(b,j/float(n))
		s.tube(p,p+Vector3.UP,0.045,0.045,8,Shaper.METAL,AMBER)
		s.box(p.x-0.09,p.y,p.z-0.1,p.x+0.09,p.y+0.055,p.z+0.1,Shaper.METAL,INK)
	for h: float in [0.44,0.91]: s.tube(a+Vector3.UP*h,b+Vector3.UP*h,0.034,0.034,8,Shaper.METAL,STEEL)

static func light_head(s: Shaper, p: Vector3, col: Color) -> void:
	s.at(p.x,p.y,p.z)
	s.box(-0.29,-0.01,-0.16,0.29,0.16,0.16,Shaper.METAL,INK)
	Parts.lit(s,-0.23,-0.035,-0.12,0.23,-0.006,0.12,col,2.3)
	s.pop()

static func mast(s: Shaper, p: Vector3, height: float, col: Color) -> void:
	s.at(p.x,p.y,p.z)
	s.solid_box(-0.24,0,-0.24,0.24,0.16,0.24,Shaper.CONCRETE,Color("777873"))
	s.tube(Vector3.ZERO,Vector3(0,height,0),0.078,0.057,10,Shaper.METAL,STEEL)
	s.tube(Vector3(0,height-0.17,0),Vector3(0,height,0.54),0.046,0.046,8,Shaper.METAL,STEEL)
	light_head(s,Vector3(0,height,0.54),col)
	s.pop()

static func strata(s: Shaper, at: Vector3, width: float, h: float, seed_: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	for row in 4:
		var shift := (0.5 if row%2==0 else -0.5)*width*0.075
		for j in 4:
			var rx := width*0.138*rng.randf_range(0.91,1.18)
			var y := row*h*0.24+rng.randf_range(0,0.018)
			var p := at+Vector3(-width*0.36+j*width*0.24+shift,y,rng.randf_range(-0.09,0.12))
			var depth := rng.randf_range(0.37,0.61)
			var top := h*rng.randf_range(0.23,0.29)
			var shade: Color = STRATA[row].lightened(rng.randf_range(0,0.12))
			s.hexa([
				p+Vector3(-rx,0,-depth),p+Vector3(rx,0,-depth),
				p+Vector3(rx*0.83,0,depth*0.76),p+Vector3(-rx,0,depth),
				p+Vector3(-rx*0.78,top,-depth),p+Vector3(rx*0.88,top,-depth*0.9),
				p+Vector3(rx*0.62,top*0.86,depth),p+Vector3(-rx,top*0.91,depth*0.75),
			],Shaper.PLAIN,shade)

static func check_marker(s: Shaper, p: Vector3, i: int) -> void:
	s.at(p.x,p.y,p.z)
	s.box(-0.19,0,-0.15,0.19,0.09,0.15,Shaper.CONCRETE,STEEL)
	s.box(-0.035,0,-0.045,0.035,1.07,0.045,Shaper.METAL,STEEL)
	s.box(-0.58,0.85,-0.06,0.58,1.30,0.06,Shaper.PAINT,INK)
	s.box(-0.58,0.85,0.062,0.58,0.903,0.070,Shaper.PAINT,AMBER if i==0 else Color("65a3ad"))
	s.pop()

static func site(s: Shaper, code: String, tint: Color) -> void:
	walkway(s,Vector3(0,0.018,7.93),Vector3(0,0.018,-2.25),1.65,Color("6b7673"))
	for x: float in [-3.2,3.2]:
		walkway(s,Vector3(0,0.019,-2.25),Vector3(x,0.019,-2.25),1.26,Color("6b7673"))
	for x: float in [-6.65,6.65]:
		mast(s,Vector3(x,0,-0.6),3.45,Color("ffe5b9"))
	for x: float in [-6.5,6.5]:
		for j in 5:
			s.box(x-0.20,0.023,6.9-j*0.28,x+0.20,0.036,7.00-j*0.28,Shaper.METAL,INK)
	match code:
		"B3":
			rail(s,Vector3(-6.45,0,-5.86),Vector3(-4.95,0,-5.86))
			rail(s,Vector3(4.95,0,-5.86),Vector3(6.45,0,-5.86))
			for x: float in [-6.45,6.45]:
				s.path([Vector3(x,0.16,-5.8),Vector3(x,0.16,-3.1),Vector3(x,0.63,-3.1)],0.10,10,Shaper.PAINT,tint)
				s.tube(Vector3(x,0.22,-4.55),Vector3(x,0.76,-4.55),0.06,0.06,10,Shaper.METAL,STEEL)
			# 两个带箍的小储罐和跨管分开样瓶台、抽油机台。
			for x: float in [-0.83,0.83]:
				s.solid_box(x-0.76,0,-7.66,x+0.76,0.16,-6.08,Shaper.CONCRETE,STEEL)
				s.lathe(Vector3(x,0.16,-6.87),[[0.62,0],[0.69,0.18],[0.69,1.7],[0.58,1.93],[0.28,2.02],[0,2.02]],20,Shaper.METAL,Color("939d94"))
				for y: float in [0.46,1.65]:
					s.lathe(Vector3(x,y,-6.87),[[0.7,0],[0.7,0.085]],20,Shaper.PAINT,tint)
			s.path([Vector3(-0.83,2.13,-6.87),Vector3(-0.83,2.48,-6.87),Vector3(0.83,2.48,-6.87),Vector3(0.83,2.13,-6.87)],0.09,10,Shaper.PAINT,AMBER)
			rail(s,Vector3(-1.75,0,-5.94),Vector3(1.75,0,-5.94))
		"B4":
			strata(s,Vector3(0,0,-7.45),5.35,2.4,431)
			for x: float in [-5.9,5.9]: strata(s,Vector3(x,0,-7.35),2.1,1.5,436)
			rail(s,Vector3(2.5,0,-6.0),Vector3(5.15,0,-6.0))
		"B5":
			for x: float in [-5.33,-2.26]: strata(s,Vector3(x,0,-3.3),1.16,2.8,540)
			strata(s,Vector3(-3.80,2.55,-3.40),3.48,0.38,521)
			for z: float in [-3.1,-4.6,-6.15,-7.75]: light_head(s,Vector3(-3.8,2.34,z),Color("f1d898"))
		"B6":
			for j in 5:
				var w := lerpf(0.56,0.17,j/4.0)
				s.path([Vector3(4.6-w,j,-6.41),Vector3(4.6+w-0.07,j+1,-6.41-j*0.1)],0.039,7,Shaper.METAL,STEEL)
			for z: float in [-7.3,-6.85,-6.40]:
				s.tube(Vector3(-6.05,0.19,z),Vector3(-4.6,0.19,z),0.11,0.11,10,Shaper.METAL,RUST,true)
			for j in 4:
				var x := -2.3+j*0.48
				s.tube(Vector3(x,0.19,-7.25),Vector3(x,0.19,-5.95),0.15,0.15,12,Shaper.METAL,STEEL,true)
				s.tube(Vector3(x,0.19,-6.02),Vector3(x,0.19,-5.94),0.155,0.155,12,Shaper.PAINT,tint)
			for z: float in [-6.9,-6.23]:
				s.box(-2.65,0.01,z-0.05,-0.50,0.12,z+0.05,Shaper.WOOD,RUST)
			rail(s,Vector3(4.02,0,-5.85),Vector3(6.39,0,-5.85))
		"B7":
			for x: float in [-5,5]:
				strata(s,Vector3(x,0,-7.7),2.3,1.1,738)
				s.path([Vector3(x+0.52,0.63,-7.75),Vector3(x+0.52,0.63,-7.32),Vector3(x+0.52,0.56,-7.32)],0.043,10,Shaper.METAL,STEEL)
				s.box(x-1.08,0.018,-5.96,x+1.08,0.039,-5.53,Shaper.SLAB,Color("828070"))
			s.solid_box(-1.28,0,-7.83,1.28,0.26,-5.25,Shaper.SLAB,Color("aaa18a"))
			s.lathe(Vector3(0,0.26,-6.54),[[1.03,0],[1.03,0.35],[0.90,0.42],[0.76,0.42],[0.75,0.18],[0,0.18]],24,Shaper.BRICK,Color("807862"))
			s.tube(Vector3(0,0.48,-6.54),Vector3(0,0.50,-6.54),0.75,0.75,24,Shaper.GLOSS,Color("6a9f9c"),true)
			s.lathe(Vector3(0,0.50,-6.54),[[0.18,0],[0.14,0.06],[0.095,0.41],[0.13,0.48],[0,0.49]],18,Shaper.SATIN_STEEL,STEEL)
			for x: float in [-1.16,1.16]:
				s.solid_box(x-0.035,0,-7.77,x+0.035,2.61,-7.69,Shaper.WOOD,RUST)
				s.solid_box(x-0.035,0,-5.34,x+0.035,2.61,-5.26,Shaper.WOOD,RUST)
			s.box(-1.42,2.60,-8.0,1.42,2.7,-5.1,Shaper.CORRUGATED,tint.darkened(0.1))

static func dust(at: Vector3, color: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = at
	p.emitting = false
	p.amount = 14
	p.lifetime = 1.25
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.4,0.12,0.3)
	p.direction = Vector3(0.38,1,0.15)
	p.spread = 38
	p.gravity = Vector3(0,0.18,0)
	p.initial_velocity_min = 0.28
	p.initial_velocity_max = 0.85
	p.scale_amount_min = 0.33
	p.scale_amount_max = 1.1
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE*0.75
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(color,0.46)
	var gradient := Gradient.new()
	gradient.set_color(0,Color(1,1,1,0.5))
	gradient.set_color(1,Color(1,1,1,0))
	p.color_ramp = gradient
	m.vertex_color_use_as_albedo = true
	var radial := GradientTexture2D.new()
	radial.fill = GradientTexture2D.FILL_RADIAL
	radial.fill_from = Vector2(0.5,0.5)
	radial.fill_to = Vector2(1,0.5)
	radial.gradient = Gradient.new()
	radial.gradient.set_color(0,Color.WHITE)
	radial.gradient.set_color(1,Color(1,1,1,0))
	m.albedo_texture = radial
	quad.material = m
	p.mesh = quad
	return p
