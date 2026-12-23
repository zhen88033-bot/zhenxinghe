extends SceneTree
## 从车尾到车头，依次给出横截面的纵向位置、高度、半宽。
##   Godot --path . --headless --script res://工具/跑车.gd [-- comet | -- solar]
const S := preload("res://工具/造型.gd")
const K := preload("res://脚本/车饰.gd")
# 在 -- 后传入 comet 或 solar，分别生成流星或逐日。
var solar := "solar" in OS.get_cmdline_user_args()
var comet := "comet" in OS.get_cmdline_user_args()
var variant_name := "逐日" if solar else ("流星" if comet else "跑车")
var paint := Color("ff8908") if solar else (Color("087af5") if comet else Color("df2922"))
const BLACK := Color("191b23")
const RIM := Color("d1b885")
var s := Shaper.new(88)
var mat := S.METAL  # box() 用的材质
var profile := [
	Vector3(-2.13,0.69,0.85), Vector3(-1.8,0.79,0.96),
	Vector3(-1.28,0.82,0.97), Vector3(-0.72,0.74,0.91),
	Vector3(0.68,0.71,0.9), Vector3(1.26,0.75,0.97),
	Vector3(1.78,0.68,0.94), Vector3(2.14,0.51,0.83)]

func _initialize() -> void:
	exterior()
	interior()
	save_mesh("车身")
	wheel()
	save_mesh("轮")
	quit()

## 车身某处的半宽
func half(x: float) -> float:
	for i in profile.size()-1:
		var a: Vector3 = profile[i]
		var b: Vector3 = profile[i+1]
		if x <= b.x: return lerpf(a.z, b.z, clampf((x-a.x)/(b.x-a.x), 0, 1))
	return profile[-1].z

# 车身横截面从轮井内壁经门槛、肩线收至机盖。轮拱按车轴位置加密采样。
func section(x: float, h: float, d: float, cabin: bool) -> Array[Vector3]:
	var w := half(x)
	var dx := absf(absf(x)-1.31)
	var flare := 1.0-smoothstep(0.12,0.58,dx)
	var bottom := 0.23
	if dx<=0.36501:
		bottom = 0.33+sqrt(maxf(0.0,0.365*0.365-dx*dx))
	var shoulder := h+0.065*flare
	var width := w+0.038*flare
	var inner := 0.76 if cabin else 0.0
	return [
		Vector3(x,bottom,0.67*d),
		Vector3(x,bottom,(width-0.035)*d),
		Vector3(x,lerpf(bottom,shoulder,0.16),(width-0.012)*d),
		Vector3(x,lerpf(bottom,shoulder,0.64),width*d),
		Vector3(x,shoulder-0.036,(width-0.009)*d),
		Vector3(x,shoulder-0.009,(width-0.038)*d),
		Vector3(x,shoulder,(width-0.081)*d),
		Vector3(x,h,0.76*d),
		Vector3(x,h,inner*d)]

func bodywork(d: float) -> void:
	for i in profile.size()-1:
		var a: Vector3 = profile[i]
		var b: Vector3 = profile[i+1]
		var cuts: Array[float] = [a.x,b.x]
		for axle: float in [-1.31,1.31]:
			for k in 25:
				var x := axle+0.365*cos(PI*k/24)
				if k==0 or k==24:
					var foot := x+signf(x-axle)*0.004
					if foot>a.x and foot<b.x: cuts.append(foot)
				if x>a.x and x<b.x: cuts.append(x)
		cuts.sort()
		var prev := section(a.x,a.y,d,i==3)
		for j in range(1,cuts.size()):
			var x := cuts[j]
			var row := section(x,lerpf(a.y,b.y,inverse_lerp(a.x,b.x,x)),d,i==3)
			for k in (7 if i==3 else 8):
				var normal := (row[k]-prev[k]).cross(prev[k+1]-prev[k]).normalized()*d
				s.quad(prev[k],row[k],row[k+1],prev[k+1],normal,S.GLOSS,S.dim(paint,0.55) if k<2 else paint)
			prev = row
	# 保险杠端面和轮井背板
	for end: float in [-1,1]:
		var tip: Vector3 = profile[0 if end<0 else -1]
		var edge := section(tip.x,tip.y,d,false)
		for k in range(1,7):
			s.quad(Vector3(tip.x,edge[k].y,0),edge[k],edge[k+1],Vector3(tip.x,edge[k+1].y,0),Vector3.RIGHT*end,S.GLOSS,paint)
		box(1.31*end,0.46,0.65*d,0.86,0.46,0.035,BLACK)
		var lip := []
		for k in 25:
			var angle := PI*k/24
			var x := end*1.31+0.368*cos(angle)
			var flare := 1.0-smoothstep(0.12,0.58,absf(x-end*1.31))
			lip.append(Vector3(x,0.33+0.368*sin(angle),d*(half(x)+0.038*flare-0.029)))
		s.path(lip,0.012,6,S.PLAIN,BLACK)

func exterior() -> void:
	mat = S.PAINT
	for d: float in [-1,1]:
		bodywork(d)
		# 导风口、横向叶片和前唇
		box(2.145,0.322,0.635*d,0.024,0.138,0.275,BLACK)
		for i in 3:
			box(2.16,0.28+i*0.036,0.635*d,0.018,0.012,0.24,Color("444954"))
		box(2.09,0.234,d*0.655,0.2,0.018,0.38,paint)
		# 引擎盖两侧的散热鳍片
		if not solar:
			for i in 4:
				var x := 1.33+i*0.085
				var top := 0.75-(x-1.26)*0.07/0.52
				box(x,top+0.003,d*0.52,0.049,0.016,0.255-i*0.022,BLACK)
		box(0,0.26,d*0.906,1.82,0.038,0.076,BLACK)
		box(0,0.246,d*0.946,1.74,0.012,0.01,paint)
	box(0,0.25,0,4.2,0.14,1.23,BLACK)
	box(0,0.46,0,1.42,0.33,0.16,BLACK)
	box(2.09,0.21,0,0.14,0.07,1.76,BLACK)
	box(2.14,0.36,0,0.03,0.19,0.94,BLACK)
	for i in 4: box(2.158,0.3+i*0.042,0,0.012,0.012,0.9,Color("2c2f38"))
	for z: float in [-0.3,-0.15,0,0.15,0.3]: box(2.16,0.36,z,0.01,0.17,0.01,Color("2c2f38"))
	box(-2.13,0.36,0,0.05,0.22,1.58,BLACK)
	# 扩散器导流片、尾标、车牌
	if not comet:
		for i in 5: box(-2.05,0.2,-0.4+i*0.2,0.2,0.07,0.02,BLACK)
	K.badge(s, Vector3(-2.137,0.6,0), Vector3.LEFT, 0.034, RIM)
	K.badge(s, Vector3(2.0,0.579,0), Vector3(0.17,0.36,0).normalized(), 0.04, RIM)
	K.plate(s, Vector3(2.172,0.33,0), 1)
	K.plate(s, Vector3(-2.168,0.39,0), -1, K.PLATE_BLUE, true)
	if solar:
		# 双层尾翼、侧进气口和前翼片。
		box(-1.93,1.05,0,0.34,0.05,1.88,BLACK)
		box(-2.04,1.21,0,0.19,0.04,1.88,BLACK)
		for d: float in [-1,1]:
			box(-1.94,1.13,d*0.94,0.44,0.26,0.04,paint)
			box(-0.23,0.48,d*0.92,0.83,0.28,0.05,BLACK)
			for i in 3:
				box(-0.54+i*0.12,0.48,d*0.95,0.035,0.25,0.025,paint)
				box(1.08+i*0.19,0.735,d*0.49,0.09,0.05,0.35,BLACK)
			box(1.96,0.28,d*0.89,0.39,0.05,0.16,BLACK)
	elif comet:
		var white := Color("f5faff")
		box(-1.96,1.14,0,0.32,0.06,1.91,BLACK)
		for d: float in [-1,1]:
			box(-1.96,1.14,d*0.94,0.39,0.19,0.04,paint)
			box(0,0.32,d*0.91,1.42,0.055,0.035,white)
			box(0.15,0.49,d*0.91,0.62,0.24,0.04,BLACK)
			for i in 4:
				box(-2.1,0.22,d*(0.1+i*0.19),0.16,0.16,0.03,BLACK)
			# 两道白色条纹贴合引擎盖和车尾的坡度。
			for i in [0,1,2,4,5,6]:
				var a: Vector3 = profile[i]
				var b: Vector3 = profile[i+1]
				s.hexa([Vector3(a.x,a.y,0.04*d),Vector3(a.x,a.y,0.19*d),
					Vector3(b.x,b.y,0.19*d),Vector3(b.x,b.y,0.04*d),
					Vector3(a.x,a.y+0.006,0.04*d),Vector3(a.x,a.y+0.006,0.19*d),
					Vector3(b.x,b.y+0.006,0.19*d),Vector3(b.x,b.y+0.006,0.04*d)],S.GLOSS,white)
	else:
		box(-1.96,0.96,0,0.23,0.055,1.91,BLACK)
		K.panel(s, Vector3(-1.96,0.991,0), Vector3.UP, 0.04, 0.5, Color("ff2316"), S.GLOW, 0.6)  # 尾翼上的高位刹车灯
	# 风挡和框
	box(0.21,1.32,0,0.054,0.044,1.52,BLACK)
	s.glass(Vector3(0.885,0.725,-0.8),Vector3(0.885,0.725,0.8),Vector3(0.22,1.305,0.72),Vector3(0.22,1.305,-0.72),Vector3(0.6,0.69,0).normalized())
	box(0.89,0.72,0,0.05,0.02,1.6,BLACK)
	for d: float in [-1,1]:
		var n := Vector3(0,0,d)
		box(-1.93,0.93 if comet or solar else 0.84,d*0.53,0.09,0.4 if comet or solar else 0.2,0.05,BLACK)
		box(0,0.22,d*0.87,1.9,0.09,0.13,BLACK)
		box(-0.47,0.64,d*0.91,0.19,0.026,0.025,BLACK)
		box(-0.47,0.62,d*0.905,0.15,0.02,0.01,Color("0c0d10"))
		# 后视镜：镜座、镜壳、镜片、转向灯
		box(0.59,0.76,d*0.88,0.05,0.15,0.05,BLACK)
		box(0.59,0.84,d*0.97,0.12,0.09,0.22,paint)
		box(0.52,0.84,d*0.97,0.022,0.065,0.18,RIM)
		box(0.507,0.84,d*0.97,0.004,0.055,0.16,Color("8fa0ad"))
		K.panel(s, Vector3(0.64,0.8,d*1.081), n, 0.06, 0.012, Color("ffa21c"), S.GLOW, 0.5)
		s.tube(Vector3(0.89,0.71,d*0.82),Vector3(0.21,1.32,d*0.74),0.034,0.027,8,S.METAL,BLACK)
		# 门缝、侧转向灯、油箱盖
		for q in [[-0.66,0.27,-0.66,0.735],[0.6,0.27,0.6,0.715],[-0.66,0.27,0.6,0.27]]:
			K.seam(s, Vector3(q[0],q[1],d*half(q[0])), Vector3(q[2],q[3],d*half(q[2])), n)
		K.panel(s, Vector3(1.6,0.71,d*(half(1.6)+0.003)), n, 0.06, 0.018, Color("ffa21c"), S.GLOW, 0.6)
		if d < 0:
			K.disc(s, Vector3(-1.5,0.74,-half(-1.5)-0.003), Vector3.FORWARD, 0.036, S.dim(paint,0.85), S.GLOSS, 0.0, 16)
			K.ring(s, Vector3(-1.5,0.74,-half(-1.5)-0.004), Vector3.FORWARD, 0.036, 0.003, Color("0c0d10"), S.PLAIN, 16)
		s.tube(Vector3(-2,0.34,d*0.61),Vector3(-2.18,0.34,d*0.61),0.074,0.074,16,S.CHROME,RIM,true,S.PLAIN,BLACK)
		K.ring(s, Vector3(-2.181,0.34,d*0.61), Vector3.LEFT, 0.06, 0.006, Color("3a3226"), S.PLAIN, 16)
		lamp(2.15,0.47,d*0.64,0.31,Color("e7f6ff"))
		for z: float in [0.56, 0.72]: K.ring(s, Vector3(2.166,0.47,d*z), Vector3.RIGHT, 0.026, 0.004, Color("b5c3cc"), S.CHROME, 14)
		K.panel(s, Vector3(2.153,0.41,d*0.64), Vector3.RIGHT, 0.28, 0.012, Color("f4fbff"), S.GLOW, 0.5)
		lamp(-2.14,0.59,d*0.49,0.63,Color("ff2316"))
		K.panel(s, Vector3(-2.156,0.59,d*0.49), Vector3.LEFT, 0.12, 0.03, Color("fff6e8"), S.GLOW, 0.25)  # 倒车灯
	mat = S.METAL

func interior() -> void:
	mat = S.PAINT
	var leather := Color("26262b") if comet or solar else Color("903631")
	var trim := paint if comet or solar else Color("e8d6b5")
	# 地毯、门槛、门板
	box(0,0.326,0,1.42,0.012,1.5,Color("1e1f24"))
	for d: float in [-1,1]:
		K.door_card(s, -0.68, 0.62, 0.36, 0.72, d*0.76, -d, BLACK, trim)
		box(-0.02,0.735,d*0.79,1.36,0.012,0.06,Color("2a2c33"))
		box(-0.02,0.742,d*0.79,1.2,0.003,0.02,K.CHROME)
		# 跑车座椅、安全带
		K.seat(s, Vector3(-0.13,0.52,d*0.43), 0.54, leather, trim, true, 0.26, 0.58, 0.5)
		K.belt(s, Vector3(-0.66,0.79,d*0.7), Vector3(-0.2,0.5,d*0.71))
		# 防滚架
		var hoop := []
		for i in 9:
			var a := PI*i/8
			hoop.append(Vector3(-0.78,0.77+sin(a)*0.42,d*0.43-cos(a)*0.2))
		s.path(hoop,0.024,8,S.CHROME,Color("3b3e45") if comet or solar else Color("c7cbd0"))
	# 仪表台：主体、软垫、缝线
	box(0.62,0.7,0,0.34,0.2,1.5,BLACK)
	box(0.6,0.808,0,0.36,0.018,1.46,Color("22242c"))
	box(0.432,0.802,0,0.004,0.004,1.42,trim)
	box(0.47,0.64,0,0.1,0.06,1.4,Color("15161b"))
	# 仪表罩：转速表居中，两侧时速、油量
	box(0.56,0.85,-0.43,0.12,0.12,0.38,BLACK)
	box(0.53,0.916,-0.43,0.18,0.02,0.4,Color("22242c"))
	K.gauge(s, Vector3(0.497,0.85,-0.43), Vector3.LEFT, 0.058, 0.18, Color("ffe2b8") if solar else Color("cfe6ff"))
	K.gauge(s, Vector3(0.499,0.845,-0.545), Vector3.LEFT, 0.042, 0.3)
	K.gauge(s, Vector3(0.499,0.845,-0.315), Vector3.LEFT, 0.042, 0.72)
	# 换挡拨片、转向柱、启动键
	for z: float in [-1,1]:
		box(0.47,0.83,-0.43+z*0.15,0.01,0.13,0.05,K.CHROME)
	K.column(s, Vector3(0.41,0.79,-0.43))
	K.disc(s, Vector3(0.447,0.71,-0.2), Vector3.LEFT, 0.018, Color("ff3020"), S.GLOW, 0.5, 14)
	K.ring(s, Vector3(0.446,0.71,-0.2), Vector3.LEFT, 0.02, 0.004, K.CHROME, S.CHROME, 14)
	# 中控屏、空调钮、出风口
	K.screen(s, Vector3(0.44,0.73,0.03), 0.2, 0.11, Color("ffb35a") if solar else Color("6cc6ff"), -0.18)
	for i in 3: s.tube(Vector3(0.425,0.64,-0.07+i*0.07),Vector3(0.405,0.64,-0.07+i*0.07),0.016,0.014,12,S.CHROME,K.CHROME,true,S.PLAIN,BLACK)
	for z: float in [-0.15,0.17]: K.vent(s, Vector3(0.448,0.775,z), Vector3.LEFT, 0.032)
	for d: float in [-1,1]: K.vent(s, Vector3(0.448,0.75,d*0.66), Vector3.LEFT, 0.038)
	K.panel(s, Vector3(0.449,0.68,0.43), Vector3.LEFT, 0.42, 0.006, trim, S.PAINT, 0.0)  # 副驾饰条
	# 中央通道：换挡、驾驶模式旋钮、扶手
	K.shifter(s, Vector3(0.22,0.627,0), true, Color("16171c"))
	K.disc(s, Vector3(0.04,0.628,0), Vector3.UP, 0.03, Color("2a2c33"), S.PLAIN, 0.0, 16)
	K.ring(s, Vector3(0.04,0.632,0), Vector3.UP, 0.03, 0.006, trim, S.CHROME, 16)
	box(-0.3,0.665,0,0.36,0.07,0.17,Color("23242a"))
	box(-0.3,0.701,0,0.34,0.003,0.006,trim)
	K.pedals(s, 0.72, 0.332, -0.43)
	K.mirror(s, Vector3(0.2,1.23,0))
	mat = S.METAL

func wheel() -> void:
	mat = S.PLAIN
	s.tube(Vector3(0,0,-0.13),Vector3(0,0,0.13),0.33,0.33,36,S.PLAIN,Color("111216"),true)
	for d: float in [-1,1]:
		s.tube(Vector3.ZERO,Vector3(0,0,d*0.134),0.25,0.25,36,S.METAL,BLACK,true)
		K.ring(s, Vector3(0,0,d*0.13), Vector3(0,0,d), 0.25, 0.007, RIM, S.CHROME, 36)
		K.ring(s, Vector3(0,0,d*0.128), Vector3(0,0,d), 0.295, 0.004, Color("2a2b30"), S.PLAIN, 36)
		var hub := Vector3(0,0,d*0.14)
		var alloy := Color("ad8252") if not comet else Color("93a6b8")
		var n := Vector3(0,0,d)
		K.disc(s, n*0.135, n, 0.18, Color("53565e"), S.METAL, 0.0, 32)
		K.ring(s, n*0.138, n, 0.232, 0.009, alloy, S.CHROME, 40)
		for i in 5:
			var a := i*TAU/5
			var fork := hub+Vector3(cos(a),sin(a),0)*0.105
			s.tube(hub,fork,0.034,0.024,8,S.CHROME,alloy)
			for delta: float in [-0.18,0.18]:
				var tip := hub+Vector3(cos(a+delta),sin(a+delta),0)*0.237
				s.tube(fork,tip,0.018,0.011,8,S.CHROME,alloy)
		s.tube(hub,hub+Vector3(0,0,d*0.02),0.053,0.053,12,S.GLOSS,paint,true)
		K.hub_bolts(s, d, 0.075, 0.142, 5)
	mat = S.METAL

func box(x: float,y: float,z: float,w: float,h: float,l: float,c: Color) -> void:
	s.box(x-w/2,y-h/2,z-l/2,x+w/2,y+h/2,z+l/2,mat,c)

func lamp(x: float,y: float,z: float,width: float,c: Color) -> void:
	box(x,y,z,0.025,0.094,width+0.04,BLACK)
	for q in [0,1,2,0,2,3]:
		s.v(Vector3(x+signf(x)*0.014,y+(0.024 if q<2 else -0.024),z+(-0.5 if q in [0,3] else 0.5)*width),Vector3.RIGHT*signf(x),c,S.GLOW,0.85)

func save_mesh(part: String) -> void:
	var err := ResourceSaver.save(s.mesh(),"res://资源/网格/物件_%s_%s.res" % [variant_name, part],ResourceSaver.FLAG_COMPRESS)
	if err != OK: push_error(error_string(err))
	s = Shaper.new(88)
