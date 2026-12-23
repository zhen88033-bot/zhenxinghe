extends SceneTree
## 运行一次生成皮卡的三个网格。车头朝 +X，驾驶位在 -Z 侧。
##   Godot --path . --headless --script res://工具/皮卡.gd
## 方向盘网格四轮车都在用，改了它跑车、破晓也会跟着变。
const S := preload("res://工具/造型.gd")
const K := preload("res://脚本/车饰.gd")
const PAINT := Color("397674")
const TRIM := Color("efe0bb")
const DARK := Color("262930")
const STEEL := Color("aeb5b6")
const CABIN := Color("3d3b37")   # 仪表台、门板
const LEATHER := Color("724839")
var s := Shaper.new(62)
var mat := S.METAL  # box() 用的材质：车壳 METAL，车里 PAINT

func _initialize() -> void:
	exterior()
	interior()
	save_mesh("车身")
	wheel()
	save_mesh("轮")
	steering_wheel()
	save_mesh("方向盘")
	quit()

func exterior() -> void:
	# 底盘、轮拱之间的门板、引擎盖和货斗
	box(0, 0.48, 0, 4.38, 0.28, 1.34, DARK)
	box(0, 0.82, 0, 4.4, 0.2, 1.8, PAINT)
	box(0, 0.58, 0, 1.86, 0.29, 1.8, PAINT)
	box(1.6, 0.96, 0, 1.2, 0.1, 1.78, PAINT)          # 引擎盖，后缘到风挡根
	box(0.79, 0.94, 0, 0.42, 0.04, 1.7, DARK)         # 防火墙下沿
	box(-1.38, 0.93, 0, 1.45, 0.04, 1.64, DARK)
	box(-2.16, 1.04, 0, 0.08, 0.24, 1.78, PAINT)
	box(-2.21, 1.08, 0, 0.03, 0.05, 0.3, DARK)
	box(-0.62, 1.07, 0, 0.08, 0.3, 1.74, PAINT)
	box(0.08, 1.78, 0, 1.54, 0.09, 1.81, TRIM)
	box(2.21, 0.83, 0, 0.04, 0.31, 0.94, DARK)
	for i in 4: box(2.24, 0.73+i*0.065, 0, 0.02, 0.018, 0.9, STEEL)
	for x: float in [-0.3, 0.0, 0.3]: box(2.245, 0.83, x, 0.02, 0.24, 0.018, STEEL)
	K.badge(s, Vector3(2.258, 0.83, 0), Vector3.RIGHT, 0.055, TRIM)
	# 引擎盖上两道棱、前风挡下的导流槽
	for z: float in [-0.42, 0.42]: box(1.62, 1.013, z, 1.1, 0.006, 0.05, S.dim(PAINT, 0.88))
	box(1.06, 1.015, 0, 0.1, 0.012, 1.6, DARK)
	for i in 12: box(1.06, 1.022, -0.66+i*0.12, 0.07, 0.004, 0.02, Color("15171b"))
	# 风挡、后窗
	s.glass(Vector3(1.115, 1.03, -0.82), Vector3(1.115, 1.03, 0.82), Vector3(0.775, 1.733, 0.81), Vector3(0.775, 1.733, -0.81), Vector3(0.9, 0.44, 0).normalized())
	s.glass(Vector3(-0.6, 1.22, -0.78), Vector3(-0.6, 1.22, 0.78), Vector3(-0.6, 1.733, 0.78), Vector3(-0.6, 1.733, -0.78), Vector3.LEFT)
	box(-0.62, 1.228, 0, 0.05, 0.016, 1.6, DARK)
	box(-0.62, 1.725, 0, 0.05, 0.016, 1.6, DARK)
	K.panel(s, Vector3(-0.705, 1.79, 0), Vector3.LEFT, 0.3, 0.035, Color("ff2a1c"), S.GLOW, 0.7)  # 高位刹车灯
	box(-0.69, 1.79, 0, 0.03, 0.045, 0.34, DARK)
	for d: float in [-1,1]:
		var n := Vector3(0, 0, d)
		box(d*2.14, 0.51, 0, 0.26, 0.18, 1.88, STEEL)
		box(d*2.275, 0.51, 0, 0.012, 0.03, 1.86, DARK)
		box(d*1.96, 0.64, 0, 0.46, 0.18, 1.79, PAINT)
		box(-1.38, 1.04, d*0.86, 1.5, 0.24, 0.08, PAINT)
		box(-1.38, 1.165, d*0.86, 1.52, 0.02, 0.11, DARK)    # 货斗护栏
		box(0, 0.85, d*0.904, 4.38, 0.07, 0.015, TRIM)
		box(-0.42, 0.965, d*0.9, 0.21, 0.04, 0.04, STEEL)
		box(-0.42, 0.965, d*0.912, 0.012, 0.012, 0.01, DARK)  # 锁孔
		box(-0.59, 1.39, d*0.84, 0.13, 0.76, 0.09, TRIM)
		s.tube(Vector3(1.13,1,d*0.85), Vector3(0.76,1.76,d*0.84), 0.047,0.047,8,S.METAL,TRIM)
		# 车门上半截、侧窗、窗框胶条
		box(0.28, 1.06, d*0.88, 1.6, 0.28, 0.04, PAINT)
		s.glass(Vector3(-0.525, 1.2, d*0.872), Vector3(1.03, 1.2, d*0.872), Vector3(0.78, 1.733, d*0.872), Vector3(-0.525, 1.733, d*0.872), n)
		box(0.25, 1.205, d*0.9, 1.55, 0.016, 0.02, DARK)
		s.tube(Vector3(-0.525, 1.2, d*0.875), Vector3(-0.525, 1.733, d*0.875), 0.012, 0.012, 4, S.PLAIN, DARK)
		# 门缝
		for q in [[Vector3(-0.55, 0.45, 0), Vector3(-0.55, 1.2, 0)], [Vector3(0.93, 0.45, 0), Vector3(0.93, 1.2, 0)], [Vector3(-0.55, 0.45, 0), Vector3(0.93, 0.45, 0)]]:
			K.seam(s, q[0] + Vector3(0, 0, d*0.9), q[1] + Vector3(0, 0, d*0.9), n)
		# 后视镜
		box(0.92, 1.2, d*0.99, 0.1, 0.16, 0.21, DARK)
		box(0.86, 1.2, d*0.99, 0.025, 0.13, 0.18, STEEL)
		box(0.98, 1.2, d*0.9, 0.05, 0.04, 0.12, DARK)
		K.panel(s, Vector3(0.94, 1.17, d*1.096), n, 0.08, 0.018, Color("ffa21c"), S.GLOW, 0.5)
		# 踏板、轮眉、挡泥皮
		box(0.0, 0.41, d*0.98, 1.84, 0.045, 0.17, DARK)
		for i in 5: box(-0.72+i*0.36, 0.436, d*0.98, 0.26, 0.008, 0.11, STEEL)
		for x: float in [-0.6, 0.6]: box(x, 0.46, d*0.92, 0.06, 0.08, 0.1, DARK)
		for x: float in [-1.34, 1.34]:
			var arc := []
			for i in 25:
				var a := deg_to_rad(8 + i*164.0/24)
				var ray := Vector3(cos(a),sin(a),0)
				var center := Vector3(x,0.35,d*0.915)
				arc.append(center+ray*0.424)
				if i>0:
					var start: Vector3 = arc[i-1]
					var finish: Vector3 = arc[i]
					var outer := center+ray*0.477-n*0.013
					var last := center+(start-center)*0.477/0.424-n*0.013
					s.quad(start,finish,outer,last,n,S.GLOSS,PAINT)
					s.quad(start,finish,finish-n*0.16,start-n*0.16,-ray,S.PLAIN,DARK)
				if i%4==0:
					K.disc(s,center+ray*0.458,n,0.009,STEEL,S.CHROME,0.0,8)
			s.path(arc, 0.019, 6, S.PLAIN, DARK)
		for x: float in [0.9, -1.8]: box(x, 0.42, d*0.83, 0.012, 0.24, 0.2, Color("1a1a1b"))
		# 货斗：轮包、地板筋、绑绳钩
		box(-1.34, 1.01, d*0.72, 0.84, 0.12, 0.2, S.dim(PAINT, 0.85))
		for x: float in [-1.9, -0.85]: box(x, 1.09, d*0.815, 0.05, 0.03, 0.02, STEEL)
		# 油箱盖、侧灯
		if d < 0:
			K.panel(s, Vector3(-0.78, 0.81, -0.912), Vector3.FORWARD, 0.15, 0.12, S.dim(PAINT, 0.92), S.PAINT, 0.0)
			for q in [[Vector3(-0.855,0.75,0),Vector3(-0.705,0.75,0)],[Vector3(-0.855,0.87,0),Vector3(-0.705,0.87,0)],[Vector3(-0.855,0.75,0),Vector3(-0.855,0.87,0)],[Vector3(-0.705,0.75,0),Vector3(-0.705,0.87,0)]]:
				K.seam(s, q[0] + Vector3(0,0,-0.912), q[1] + Vector3(0,0,-0.912), Vector3.FORWARD)
		K.panel(s, Vector3(1.95, 0.8, d*0.903), n, 0.08, 0.03, Color("ffa21c"), S.GLOW, 0.6)
		K.panel(s, Vector3(-2.0, 0.8, d*0.903), n, 0.08, 0.03, Color("ff2a1c"), S.GLOW, 0.6)
		# 灯
		box(2.21, 0.85, d*0.67, 0.04, 0.28, 0.36, DARK)
		lens(Vector3(2.24,0.85,d*0.67), Vector3.RIGHT, 0.115, Color("fff0cc"))
		K.ring(s, Vector3(2.242,0.85,d*0.67), Vector3.RIGHT, 0.12, 0.008, STEEL)
		var lamp_center := Vector3(2.246,0.85,d*0.67)
		K.disc(s,lamp_center,Vector3.RIGHT,0.091,Color("283341"),S.GLOSS,0.0,32)
		K.ring(s,lamp_center,Vector3.RIGHT,0.094,0.008,TRIM,S.CHROME,32)
		lens(lamp_center+Vector3.RIGHT*0.004,Vector3.RIGHT,0.061,Color("fff0cc"))
		K.ring(s,lamp_center+Vector3.RIGHT*0.006,Vector3.RIGHT,0.061,0.005,STEEL)
		K.disc(s,lamp_center+Vector3(0.008,0.022,-0.018),Vector3.RIGHT,0.013,Color.WHITE,S.GLOSS)
		K.panel(s, Vector3(2.242, 0.72, d*0.67), Vector3.RIGHT, 0.3, 0.03, Color("ffa21c"), S.GLOW, 0.5)
		lens(Vector3(2.283,0.51,d*0.72), Vector3.RIGHT, 0.045, Color("fff6d8"))
		K.ring(s, Vector3(2.284,0.51,d*0.72), Vector3.RIGHT, 0.05, 0.006, STEEL)
		box(-2.215, 0.83, d*0.76, 0.03, 0.26, 0.22, DARK)
		lens(Vector3(-2.232,0.86,d*0.76), Vector3.LEFT, 0.083, Color("ed3020"))
		K.panel(s, Vector3(-2.232, 0.74, d*0.76), Vector3.LEFT, 0.16, 0.03, Color("ffa21c"), S.GLOW, 0.5)
		K.panel(s, Vector3(-2.232, 0.775, d*0.76), Vector3.LEFT, 0.16, 0.025, Color("fff6e8"), S.GLOW, 0.3)
	# 尾门把手、尾门字、后保险杠踏板、排气、拖钩、天线
	K.seam(s, Vector3(-2.2, 0.93, -0.88), Vector3(-2.2, 0.93, 0.88), Vector3.LEFT)
	for i in 6: box(-2.203, 1.0, -0.3+i*0.12, 0.006, 0.05, 0.08, STEEL)
	for i in 5: box(-2.28, 0.6, -0.2+i*0.1, 0.03, 0.006, 0.05, DARK)
	K.plate(s, Vector3(2.28, 0.51, 0), 1)
	K.plate(s, Vector3(-2.285, 0.51, 0), -1, K.PLATE_BLUE, true)
	s.tube(Vector3(-1.9, 0.38, 0.55), Vector3(-2.3, 0.38, 0.55), 0.035, 0.035, 12, S.CHROME, STEEL, true, S.PLAIN, Color("101010"))
	box(-2.3, 0.4, -0.35, 0.1, 0.07, 0.07, DARK)
	s.tube(Vector3(1.05, 1.0, 0.86), Vector3(0.9, 1.72, 0.88), 0.004, 0.0025, 4, S.METAL, DARK)

func interior() -> void:
	mat = S.PAINT
	# 地板、脚垫、后围
	box(0.2, 0.925, 0, 1.55, 0.012, 1.7, Color("2b2b2a"))
	box(-0.56, 1.07, 0, 0.03, 0.3, 1.66, CABIN)
	# 中央扶手箱、挡把、手刹
	box(0.2, 0.97, 0, 0.6, 0.09, 0.18, CABIN)
	box(0.2, 1.016, 0, 0.58, 0.004, 0.16, Color("2d2c2a"))
	K.shifter(s, Vector3(0.42, 1.02, 0), false, Color("2b2b2b"))
	K.handbrake(s, Vector3(0.12, 1.02, 0))
	for z: float in [-0.04, 0.04]: K.disc(s, Vector3(-0.02, 1.019, z), Vector3.UP, 0.03, Color("111111"), S.PLAIN, 0.0, 12)
	# 两只座椅、安全带
	for d: float in [-1, 1]:
		K.seat(s, Vector3(-0.02, 1.12, d*0.43), 0.54, LEATHER, Color("d7c3a0"), false, 0.18, 0.46, 0.4)
		K.belt(s, Vector3(-0.56, 1.56, d*0.79), Vector3(-0.22, 1.04, d*0.7))
		K.door_card(s, -0.5, 1.0, 0.94, 1.2, d*0.86, -d, CABIN, K.CHROME)
		K.visor(s, Vector3(0.74, 1.72, d*0.42), 0.36, Color("cbbd9c"))
	# 仪表台：台面、软垫、手套箱
	box(0.88, 1.06, 0, 0.34, 0.18, 1.72, CABIN)
	box(0.86, 1.155, 0, 0.36, 0.03, 1.72, S.dim(CABIN, 0.8))
	box(0.83, 0.98, 0, 0.22, 0.06, 1.6, S.dim(CABIN, 0.85))
	K.panel(s, Vector3(0.709, 1.06, 0.44), Vector3.LEFT, 0.36, 0.1, S.dim(CABIN, 1.12), S.PAINT, 0.0)
	box(0.706, 1.09, 0.44, 0.006, 0.018, 0.08, K.CHROME)
	# 仪表罩和两只表
	box(0.78, 1.15, -0.43, 0.12, 0.13, 0.42, CABIN)
	box(0.76, 1.222, -0.43, 0.16, 0.016, 0.44, S.dim(CABIN, 0.7))
	K.gauge(s, Vector3(0.718, 1.15, -0.52), Vector3.LEFT, 0.058, 0.25)
	K.gauge(s, Vector3(0.718, 1.15, -0.34), Vector3.LEFT, 0.058, 0.12, Color("fff1cf"))
	for i in 4: K.panel(s, Vector3(0.717, 1.098, -0.47+i*0.03), Vector3.LEFT, 0.014, 0.01, [Color("ff3a20"),Color("ffb020"),Color("3aff6a"),Color("3a9bff")][i], S.GLOW, 0.4)
	# 中控：收音机、旋钮、出风口
	K.screen(s, Vector3(0.712, 1.06, 0), 0.18, 0.07, Color("ffbb55"))
	for z: float in [-0.12, 0.12]:
		s.tube(Vector3(0.7, 1.06, z), Vector3(0.68, 1.06, z), 0.018, 0.016, 12, S.CHROME, K.CHROME, true)
		K.vent_box(s, Vector3(0.71, 1.12, z*0.55), 0.1, 0.04)
	for d: float in [-1, 1]: K.vent(s, Vector3(0.712, 1.11, d*0.74), Vector3.LEFT, 0.04)
	K.column(s, Vector3(0.55, 1.11, -0.43))
	K.pedals(s, 0.88, 0.93, -0.43, true)
	# 车顶：后视镜、顶灯、拉手
	K.mirror(s, Vector3(0.765, 1.63, 0))
	box(0.12, 1.728, 0, 0.18, 0.012, 0.12, Color("d9d3c2"))
	K.panel(s, Vector3(0.12, 1.721, 0), Vector3.DOWN, 0.15, 0.09, Color("fff4d8"), S.GLOW, 0.25)
	for d: float in [-1, 1]: box(-0.1, 1.7, d*0.78, 0.18, 0.02, 0.02, CABIN)

func wheel() -> void:
	mat = S.PLAIN
	s.tube(Vector3(0,0,-0.115),Vector3(0,0,0.115),0.35,0.35,32,S.PLAIN,Color("19191b"),true)
	for i in 32:  # 越野胎的花纹块
		var a := i*TAU/32
		for z: float in [-0.06, 0.06]:
			s.push(Transform3D(Basis(Vector3.BACK, a + (0.05 if z > 0 else 0.0)), Vector3.ZERO))
			box(0.355, 0, z, 0.014, 0.045, 0.07, Color("161617"))
			s.pop()
	for d: float in [-1,1]:
		s.tube(Vector3.ZERO,Vector3(0,0,d*0.12),0.21,0.21,24,S.METAL,STEEL,true)
		var normal := Vector3(0,0,d)
		K.ring(s,normal*0.12,normal,0.21,0.013,TRIM,S.CHROME,32)
		K.disc(s,normal*0.127,normal,0.082,DARK,S.GLOSS,0.0,24)
		K.hub_bolts(s,d,0.059,0.13,6)
		for i in 6:
			var a := Vector3(cos(i*TAU/6),sin(i*TAU/6),0)*0.135
			s.tube(a,a+Vector3(0,0,d*0.125),0.038,0.038,8,S.PLAIN,DARK,true)
		K.ring(s, Vector3(0,0,d*0.117), Vector3(0,0,d), 0.29, 0.006, Color("2c2c2e"), S.PLAIN, 32)
		s.tube(Vector3(0,0,d*0.12), Vector3(0,0,d*0.135), 0.045, 0.04, 14, S.CHROME, STEEL, true)
		s.tube(Vector3(0.19,0.05,d*0.12), Vector3(0.2,0.055,d*0.145), 0.006, 0.006, 5, S.PLAIN, DARK)  # 气门嘴

func steering_wheel() -> void:
	mat = S.PAINT
	var ring := []
	for i in 41: ring.append(Vector3(0,cos(i*TAU/40),sin(i*TAU/40))*0.18)
	s.path(ring,0.021,8,S.PAINT,Color("222326"))
	for k: float in [-1, 1]:  # 拇指位
		s.tube(Vector3(0,0.04,k*0.165), Vector3(0,0.1,k*0.15), 0.025, 0.024, 8, S.PAINT, Color("1c1d20"))
		s.tube(Vector3(0.005,0,k*0.05), Vector3(0.005,-0.01,k*0.17), 0.014, 0.012, 8, S.PAINT, DARK)
		box(-0.012, -0.008, k*0.11, 0.006, 0.03, 0.05, Color("3a3d42"))  # 多功能按键
		for i in 3: box(-0.016, -0.018+i*0.012, k*0.11, 0.004, 0.006, 0.012, Color("c8ccd0"))
	for k: float in [-1, 1]:
		s.tube(Vector3(0.005,-0.04,k*0.025), Vector3(0.005,-0.172,k*0.03), 0.012, 0.012, 6, S.PAINT, DARK)
	# 喇叭盖、车标、转向柱
	box(0.012, -0.005, 0, 0.05, 0.11, 0.12, Color("24262a"))
	box(-0.016, -0.005, 0, 0.006, 0.09, 0.1, Color("2c2e33"))
	K.badge(s, Vector3(-0.02, 0.0, 0), Vector3.LEFT, 0.022)
	s.tube(Vector3(0.03,-0.005,0), Vector3(0.09,-0.005,0), 0.03, 0.035, 10, S.PAINT, DARK)

func box(x: float,y: float,z: float,w: float,h: float,l: float,c: Color) -> void:
	s.box(x-w/2,y-h/2,z-l/2,x+w/2,y+h/2,z+l/2,mat,c)

func lens(o: Vector3,n: Vector3,r: float,c: Color) -> void:
	var u := n.cross(Vector3.UP)
	for i in 20:
		s.v(o,n,c,S.GLOW,0.8)
		for j in [i,i+1]:
			var a: float = j*TAU/20
			s.v(o+(u*cos(a)+Vector3.UP*sin(a))*r,n,c,S.GLOW,0.8)

func save_mesh(part: String) -> void:
	var err := ResourceSaver.save(s.mesh(),"res://资源/网格/物件_皮卡_%s.res" % part,ResourceSaver.FLAG_COMPRESS)
	if err != OK: push_error(error_string(err))
	s = Shaper.new(62)
