extends SceneTree
## 三辆敞篷跑车的车身、两扇门和轮子。内饰另由 工具/车内.gd 生成，改了车身要接着跑它。
##   Godot --path . --headless --script res://工具/跑车.gd [-- comet | -- solar]
const S := preload("res://工具/造型.gd")
const K := preload("res://脚本/车饰.gd")
const Body := preload("res://工具/车身.gd")
# 在 -- 后传入 comet 或 solar，分别生成流星或逐日。
var solar := "solar" in OS.get_cmdline_user_args()
var comet := "comet" in OS.get_cmdline_user_args()
var variant_name := "逐日" if solar else ("流星" if comet else "跑车")
var paint := Color("ff8908") if solar else (Color("087af5") if comet else Color("df2922"))
const BLACK := Color("191b23")
const MESH := Color("0c0d10")
const RIM := Color("d1b885")
const GLASS := Color("20262e")
const DOOR := [Vector2(-0.66, 0.27), Vector2(0.60, 0.27), Vector2(0.60, 0.95), Vector2(-0.66, 0.95)]
const DEEP := 0.757
var trim := RIM if not comet else Color("b9c6d4")
var s := Body.new(88)

func _initialize() -> void:
	exterior()
	s = Body.new(88)
	wheel()
	save_mesh(s, "轮")
	quit()

func shape() -> void:
	s.paint = paint
	s.under = BLACK
	s.ends = Vector2(-2.14, 2.15)
	s.tops = [[-2.14,0.68],[-1.95,0.755],[-1.31,0.845],[-0.78,0.765],[-0.3,0.738],[0.6,0.735],[0.95,0.765],[1.31,0.792],[1.70,0.745],[2.0,0.65],[2.15,0.585]]
	s.decks = [[-2.14,0.68],[-1.9,0.745],[-1.35,0.785],[-0.74,0.742],[0.68,0.722],[0.95,0.722],[1.35,0.705],[1.70,0.672],[2.0,0.625],[2.15,0.583]]
	s.wides = [[-2.14,0.93],[-1.31,0.985],[-0.62,0.935],[0.1,0.918],[0.65,0.93],[1.31,0.975],[2.15,0.92]]
	s.sides = [[0.2,0.955],[0.29,0.972],[0.40,0.955],[0.52,0.966],[0.64,1.0],[0.72,0.992],[0.82,0.975]]
	s.nose = [[0.2,0.07],[0.27,0.01],[0.34,0.0],[0.43,0.03],[0.52,0.10],[0.6,0.18]]
	s.rump = [[0.2,0.14],[0.34,0.05],[0.44,0.0],[0.60,0.015],[0.70,0.05]]
	s.round_front = 3.6
	s.round_rear = 5.5
	s.crown = Vector2(0.40, 0.88)
	s.holes = [[-0.72, 0.68, 0.76]]
	if solar:   # 更低更宽，前后轮包更鼓
		s.wides = [[-2.14,0.95],[-1.31,1.0],[-0.62,0.93],[0.1,0.91],[0.65,0.93],[1.31,0.985],[2.15,0.93]]
		s.nose = [[0.2,0.02],[0.27,0.0],[0.34,0.02],[0.43,0.07],[0.52,0.15],[0.6,0.23]]
		s.flare = 0.038

func exterior() -> void:
	shape()
	s.hull([-0.66, 0.60])
	flanks()
	var doors := []
	for d: float in [-1, 1]:
		var leaf_ := Body.cut(s, DOOR, d, DEEP)
		Body.jamb(s, leaf_, DOOR, d, DEEP, BLACK, [0, 1, 3])
		mirror(leaf_, d)
		doors.append(leaf_)
	under()
	front()
	rear()
	top()
	save_mesh(s, "车身")
	save_mesh(doors[0], "门左")
	save_mesh(doors[1], "门右")

## 侧面：导风口、把手、饰条，切门之前画，跨着门缝的跟着门走
func flanks() -> void:
	for d: float in [-1, 1]:
		s.on_side(d, -0.92, 0.90, 0.235, 0.285, 0.006, S.GLOSS, BLACK, 0, 24)   # 下裙
		s.on_side(d, -0.92, 0.90, 0.287, 0.293, 0.007, S.CHROME, trim, 0, 24)
		# 前轮后面的出风口
		s.on_side(d, 0.665, 0.90, func(u: float): return 0.42 + 0.05 * u, func(u: float): return 0.60 - 0.02 * u, 0.003, S.PLAIN, MESH, 0, 6)
		for i in 3: s.on_side(d, 0.69 + i * 0.065, 0.715 + i * 0.065, 0.45, 0.585, 0.010, S.GLOSS, trim if i == 0 else BLACK, 0, 2)
		# 把手：一道槽，一根弹出式把手
		s.on_side(d, -0.58, -0.40, 0.625, 0.662, 0.002, S.PLAIN, MESH, 0, 5)
		s.on_side(d, -0.565, -0.415, 0.634, 0.652, 0.008, S.CHROME, trim, 0, 5)
		if comet or solar:   # 后轮前头的大进气口，切到门上
			s.on_side(d, -0.90, -0.30, func(u: float): return 0.37 + 0.09 * u, func(u: float): return 0.62 - 0.10 * u, 0.003, S.PLAIN, MESH, 0, 14)
			for i in 3: s.on_side(d, -0.88, -0.36, func(u: float): return 0.42 + i * 0.06 + 0.02 * u, func(u: float): return 0.428 + i * 0.06 + 0.02 * u, 0.010, S.GLOSS, paint if solar else BLACK, 0, 10)
		if comet:
			s.on_side(d, -0.90, 0.62, 0.315, 0.350, 0.004, S.CAR_PAINT, Color("f5faff"), 0, 20)
			s.on_side(d, -0.90, 0.62, 0.358, 0.366, 0.004, S.CAR_PAINT, Color("f5faff"), 0, 20)

func mirror(q: Body, d: float) -> void:
	q.path([Vector3(0.52, 0.725, d * 0.90), Vector3(0.535, 0.80, d * 0.94), Vector3(0.545, 0.832, d * 1.00)], 0.013, 8, S.GLOSS, BLACK)
	q.ell(Vector3(0.565, 0.845, d * 1.045), Vector3(0.075, 0.048, 0.105), 20, 12, S.CAR_PAINT, paint)
	q.box(0.500, 0.808, d * 1.045 - 0.088, 0.512, 0.884, d * 1.045 + 0.088, S.GLOSS, BLACK)
	q.box(0.496, 0.815, d * 1.045 - 0.080, 0.500, 0.877, d * 1.045 + 0.080, S.CHROME, Color("93a5b3"))
	K.panel(q, Vector3(0.60, 0.842, d * 1.146), Vector3(0.4, 0, d).normalized(), 0.05, 0.010, Color("ffa21c"), S.GLOW, 0.5)

func under() -> void:
	s.box(-2.02, 0.20, -0.66, 2.0, 0.27, 0.66, S.PLAIN, BLACK)
	for d: float in [-1, 1]:
		s.box(-0.93, 0.21, minf(d * 0.60, d * 0.90), 0.93, 0.24, maxf(d * 0.60, d * 0.90), S.PLAIN, BLACK)
		for x: float in s.axles: well(x, d, 0.58)
		# 门洞底下的门槛
		s.box(-0.66, 0.255, minf(d * 0.70, d * 0.865), 0.60, 0.275, maxf(d * 0.70, d * 0.865), S.GLOSS, BLACK)
		s.box(-0.45, 0.2755, d * 0.815 - 0.02, 0.40, 0.279, d * 0.815 + 0.02, S.CHROME, trim)
	# 前铲
	for d: float in [-1, 1]:
		s.sheet(func(u: float, w: float):
			var p: Vector3 = s.face_at(1, d * lerpf(0.0, 0.80, u), 0.232)
			return p + Vector3(lerpf(-0.18, 0.045 + (0.035 if comet or solar else 0.0), w), -0.012, 0), 14, 2, S.GLOSS, BLACK)
		if solar or comet:   # 前唇两头翘起来的小翼
			for i in (2 if solar else 1):
				var y := 0.30 + i * 0.075
				s.sheet(func(u: float, w: float): return s.side_at(lerpf(1.80, 1.96, u), y + 0.03 * (1 - u), d, 0.075 * w), 5, 2, S.GLOSS, BLACK)

func well(x: float, d: float, inner: float) -> void:
	s.push(Transform3D(Basis.IDENTITY, Vector3(x, s.hub, 0)))
	for i in 22:
		var a := -0.35 + (PI + 0.7) * i / 22
		var b := -0.35 + (PI + 0.7) * (i + 1) / 22
		var p := Vector3(cos(a), sin(a), 0) * (s.arch + 0.002)
		var q := Vector3(cos(b), sin(b), 0) * (s.arch + 0.002)
		s.quad(p + Vector3(0, 0, d * inner), q + Vector3(0, 0, d * inner), q + Vector3(0, 0, d * 0.86), p + Vector3(0, 0, d * 0.86), -(p + q).normalized(), S.PLAIN, Color("101114"))
		s.quad(Vector3(0, 0, d * inner), p + Vector3(0, 0, d * inner), q + Vector3(0, 0, d * inner), Vector3(0, 0, d * inner), Vector3(0, 0, d), S.PLAIN, Color("101114"))
	s.pop()

func front() -> void:
	# 下面一张大嘴，里头横格
	var hi := func(z: float) -> float: return 0.395 - 0.05 * pow(z / 0.52, 2)
	s.on_face(1, -0.54, 0.54, func(u: float): return 0.262, func(u: float): return hi.call(lerpf(-0.54, 0.54, u)), 0.004, S.PLAIN, MESH, 0, 22)
	for i in 4:
		var y := 0.283 + i * 0.026
		s.on_face(1, -0.52, 0.52, y, y + 0.007, 0.011, S.GLOSS, Color("33363e"), 0, 20, 1)
	var rim := []
	for i in 31:
		var z := lerpf(-0.545, 0.545, i / 30.0)
		rim.append(s.face_at(1, z, hi.call(z) + 0.004, 0.006))
	s.path(rim, 0.0065, 8, S.CHROME, trim)
	for d: float in [-1, 1]:
		# 两侧进气口和刀片
		s.on_face(1, d * 0.60, d * 0.80, func(u: float): return 0.262 + 0.02 * u, func(u: float): return 0.375 + 0.03 * u, 0.004, S.PLAIN, MESH, 0, 10)
		for i in 2: s.on_face(1, d * 0.61, d * 0.79, func(u: float): return 0.300 + i * 0.036 + 0.02 * u, func(u: float): return 0.307 + i * 0.036 + 0.02 * u, 0.013, S.GLOSS, paint if solar else BLACK, 0, 8, 1)
		# 大灯：往外挑的一条，黑底、两颗透镜、底下一道日行灯
		var a := 0.44
		var b := 0.862
		var lo := func(u: float): return 0.418 + 0.050 * pow(u, 1.6)
		var up := func(u: float): return 0.452 + 0.082 * pow(u, 1.3) - 0.045 * pow(u, 8)
		s.on_face(1, d * a, d * b, func(u: float): return lo.call(u) - 0.006, func(u: float): return up.call(u) + 0.006, 0.0025, S.PLAIN, MESH, 0, 18)
		s.on_face(1, d * a, d * b, lo, up, 0.005, S.GLOSS, GLASS, 0, 18)
		s.on_face(1, d * (a + 0.012), d * (b - 0.010), func(u: float): return lo.call(u) + 0.004, func(u: float): return lo.call(u) + 0.013, 0.0075, S.GLOW, Color("f1f8ff"), 0.8, 18, 1)
		for k in 2:
			var z := 0.585 + k * 0.115
			var u0: float = (z - a) / (b - a)
			var y: float = (lo.call(u0) + up.call(u0)) / 2 + 0.007
			var p := s.face_at(1, d * z, y, 0.006)
			var n := (s.face_at(1, d * z, y, 0.02) - p).normalized()
			K.disc(s, p, n, 0.021, Color("8b949c"), S.CHROME, 0.0, 24)
			K.disc(s, p + n * 0.002, n, 0.0165, Color("e7f6ff"), S.GLOW, 0.9, 24)
			K.ring(s, p + n * 0.003, n, 0.0175, 0.0025, Color("c6d0d8"), S.CHROME, 24)
		# 侧转向灯
		s.on_side(d, 1.78, 1.86, 0.50, 0.518, 0.004, S.GLOW, Color("ffa21c"), 0.5, 3)
	var tip := s.top_at(1.985, 0, 0.003)
	K.badge(s, tip, (s.top_at(1.985, 0, 0.02) - tip).normalized(), 0.040, trim)
	K.plate(s, s.face_at(1, 0, 0.325, 0.022), 1)

func rear() -> void:
	# 尾部一块黑面板，灯带从头通到尾
	s.on_face(-1, -0.84, 0.84, 0.505, 0.605, 0.003, S.GLOSS, MESH, 0, 26)
	for i in 5: s.on_face(-1, -0.42, 0.42, 0.517 + i * 0.019, 0.522 + i * 0.019, 0.008, S.GLOSS, Color("2c2f38"), 0, 14, 1)
	for d: float in [-1, 1]:
		if comet:   # 流星：两只圆灯
			for z: float in [0.55, 0.735]:
				var p := s.face_at(-1, d * z, 0.556, 0.006)
				var n := (s.face_at(-1, d * z, 0.556, 0.02) - p).normalized()
				K.disc(s, p, n, 0.043, Color("4a0b0c"), S.GLOSS, 0.0, 28)
				K.ring(s, p + n * 0.003, n, 0.034, 0.0055, Color("ff2316"), S.GLOW, 28)
				K.disc(s, p + n * 0.003, n, 0.014, Color("fff6e8") if z < 0.6 else Color("ff7a1c"), S.GLOW, 0.3, 18)
		else:
			s.on_face(-1, d * 0.46, d * 0.83, 0.532, 0.590, 0.006, S.GLOSS, Color("4a0b0c"), 0, 12)
			s.on_face(-1, d * 0.47, d * 0.82, 0.572, 0.583, 0.009, S.GLOW, Color("ff2316"), 0.95, 12, 1)
			s.on_face(-1, d * 0.47, d * 0.82, 0.538, 0.547, 0.009, S.GLOW, Color("ff2316"), 0.8, 12, 1)
			for i in 6: s.on_face(-1, d * (0.485 + i * 0.054), d * (0.505 + i * 0.054), 0.549, 0.570, 0.009, S.GLOW, Color("fff6e8") if i == 0 else (Color("ff9a1c") if i > 3 else Color("ff2316")), 0.35, 1, 1)
		# 出风口、扩散器
		s.on_face(-1, d * 0.60, d * 0.85, 0.36, 0.44, 0.004, S.PLAIN, MESH, 0, 8)
		for z: float in [0.40, 0.52]:
			s.tube(Vector3(-1.95, 0.325, d * z), Vector3(-2.165, 0.325, d * z), 0.050, 0.052, 24, S.CHROME, trim if solar else Color("aeb4ba"), true, S.PLAIN, Color("08080a"))
			K.ring(s, Vector3(-2.166, 0.325, d * z), Vector3.LEFT, 0.049, 0.0055, Color("d8dcdf"), S.CHROME, 24)
	s.on_face(-1, -0.80, 0.80, 0.232, 0.345, 0.003, S.PLAIN, MESH, 0, 22)
	for i in 7:
		var z := -0.60 + i * 0.20
		s.hexa([Vector3(-1.80, 0.17, z - 0.007), Vector3(-1.80, 0.17, z + 0.007), Vector3(-2.13, 0.19, z + 0.007), Vector3(-2.13, 0.19, z - 0.007),
			Vector3(-1.80, 0.26, z - 0.007), Vector3(-1.80, 0.26, z + 0.007), Vector3(-2.13, 0.315, z + 0.007), Vector3(-2.13, 0.315, z - 0.007)], S.GLOSS, BLACK)
	K.badge(s, s.face_at(-1, 0, 0.640, 0.004), Vector3(-1, 0.25, 0).normalized(), 0.032, trim)
	K.plate(s, s.face_at(-1, 0, 0.43, 0.020), -1, K.PLATE_BLUE, true)
	wing()

func _foil(x: float, y: float, w: float, deep: float, thick: float, col: Color, mat: int, tilt := 0.10) -> void:
	# 机翼截面，两头略往下弯
	var f := func(u: float, k: float) -> Vector3:
		var z := lerpf(-w, w, k)
		var a := TAU * u
		var px := cos(a) * deep / 2
		var py := sin(a) * thick / 2 * (0.65 + 0.35 * cos(a + 0.4))
		return Vector3(x + px, y + py - px * tilt - 0.03 * pow(absf(z) / w, 4), z)
	for i in 18:
		for k in 14:
			var q := [f.call(i / 18.0, k / 14.0), f.call((i + 1) / 18.0, k / 14.0), f.call((i + 1) / 18.0, (k + 1) / 14.0), f.call(i / 18.0, (k + 1) / 14.0)]
			var n := func(u: float) -> Vector3: return Vector3(cos(TAU * u) * 0.25, sin(TAU * u), 0).normalized()
			s.patch(q[0], q[1], q[2], q[3], n.call(i / 18.0), n.call((i + 1) / 18.0), n.call((i + 1) / 18.0), n.call(i / 18.0), col, mat)

func wing() -> void:
	if not solar and not comet:
		_foil(-1.98, 0.925, 0.86, 0.26, 0.030, paint, S.CAR_PAINT, 0.16)
		for d: float in [-1, 1]:
			s.hexa([Vector3(-2.0, 0.72, d * 0.50 - 0.012), Vector3(-2.0, 0.72, d * 0.50 + 0.012), Vector3(-1.84, 0.74, d * 0.50 + 0.012), Vector3(-1.84, 0.74, d * 0.50 - 0.012),
				Vector3(-2.05, 0.92, d * 0.54 - 0.010), Vector3(-2.05, 0.92, d * 0.54 + 0.010), Vector3(-1.94, 0.915, d * 0.54 + 0.010), Vector3(-1.94, 0.915, d * 0.54 - 0.010)], S.GLOSS, BLACK)
		K.panel(s, Vector3(-2.115, 0.945, 0), Vector3.LEFT, 0.62, 0.010, Color("ff2316"), S.GLOW, 0.6)
		return
	var y := 1.10 if comet else 1.03
	_foil(-1.99, y, 0.93, 0.34, 0.040, BLACK, S.GLOSS, 0.20)
	if solar: _foil(-2.12, y + 0.17, 0.93, 0.17, 0.028, BLACK, S.GLOSS, 0.45)
	for d: float in [-1, 1]:
		# 鹅颈支架
		s.path([Vector3(-1.72, 0.76, d * 0.46), Vector3(-1.78, y - 0.04, d * 0.47), Vector3(-1.86, y + 0.045, d * 0.47), Vector3(-1.98, y + 0.02, d * 0.47)], 0.017, 10, S.GLOSS, BLACK)
		var e := [Vector3(-2.20, y - 0.11, 0), Vector3(-1.80, y - 0.07, 0), Vector3(-1.82, y + 0.05, 0), Vector3(-2.21, y + (0.25 if solar else 0.10), 0)]
		var p := []
		for q: float in [d * 0.925 - 0.008, d * 0.925 + 0.008]: for c: Vector3 in e: p.append(Vector3(c.x, c.y, q))
		s.hexa(p, S.CAR_PAINT, paint)
	K.panel(s, Vector3(-2.176, y + 0.03, 0), Vector3.LEFT, 0.5, 0.009, Color("ff2316"), S.GLOW, 0.6)

func top() -> void:
	for d: float in [-1, 1]:
		# 机盖缝、散热口
		var line := []
		for i in 21:
			var x := lerpf(0.98, 1.93, i / 20.0)
			line.append(s.top_at(x, d * (0.66 - 0.16 * pow(i / 20.0, 2)), 0.001))
		s.groove(line)
		var z0 := func(u: float): return d * (0.24 + 0.03 * u)
		var z1 := func(u: float): return d * (0.46 - 0.02 * u)
		s.on_top(1.22, 1.52, z0, z1, 0.002, S.PLAIN, MESH)
		for i in 4: s.on_top(1.235 + i * 0.072, 1.275 + i * 0.072, z0, z1, 0.012, S.GLOSS, BLACK if not solar else Color("2a2c33"), 3)
		if solar:   # 轮包上的百叶
			for i in 4: s.on_top(1.15 + i * 0.075, 1.195 + i * 0.075, d * 0.72, d * 0.86, 0.008, S.GLOSS, BLACK, 3)
		if comet:
			for q in [[0.95, 2.02], [-2.06, -0.80]]:
				s.on_top(q[0], q[1], d * 0.045, d * 0.185, 0.0025, S.CAR_PAINT, Color("f5faff"), 26)
		# 座椅后头的整流罩
		s.sheet(func(u: float, w: float):
			var a: float = PI * w
			var k := 1 - pow(u, 1.7)
			return Vector3(lerpf(-0.80, -1.62, u), 0.735 + 0.20 * sin(a) * k + 0.02 * u, d * 0.43 - cos(a) * lerpf(0.215, 0.15, u)), 14, 14, S.CAR_PAINT, paint)
		s.sheet(func(u: float, w: float): return Vector3(-0.80, 0.735 + 0.20 * sin(PI * u) * w, d * 0.43 - cos(PI * u) * 0.215 * w), 14, 3, S.GLOSS, BLACK)
	var seam := []
	for i in 17: seam.append(s.top_at(1.93, lerpf(-0.50, 0.50, i / 16.0), 0.001))
	s.groove(seam)
	# 后盖中间的散热百叶
	for i in 6: s.on_top(-1.62 + i * 0.12, -1.55 + i * 0.12, -0.17, 0.17, 0.006, S.GLOSS, BLACK, 2)
	# 油箱盖
	var cap_ := s.side_at(-1.42, 0.765, -1, 0.004)
	K.disc(s, cap_, s.side_n(-1.42, 0.765, -1), 0.036, trim, S.CHROME, 0.0, 24)
	# 风挡
	s.screen(Vector3(0.885, 0.722, 0), Vector3(0.22, 1.305, 0), 0.80, 0.72, 0.045, 0.019, BLACK)
	s.on_top(0.88, 0.955, -0.74, 0.74, 0.003, S.PLAIN, MESH, 3)

func wheel() -> void:
	s.tyre(0.33, 0.125, 0.248, 26)
	var alloy := Color("b98a50") if not comet else Color("9fb1c2")
	if solar: alloy = Color("2f3239")
	s.tube(Vector3(0, 0, -0.11), Vector3(0, 0, 0.11), 0.250, 0.250, 40, S.PLAIN, Color("26282d"))
	for d: float in [-1, 1]:
		var n := Vector3(0, 0, d)
		s.disc_brake_flat(d, 0.055, 0.185)
		K.ring(s, n * 0.115, n, 0.246, 0.010, alloy, S.CHROME, 48)
		K.ring(s, n * 0.100, n, 0.232, 0.007, S.dim(alloy, 0.7), S.CHROME, 48)
		var many := 10 if not comet else 14
		for i in many:   # 双辐：一对对往外张开，外高里低
			var a: float = (i + (0.22 if i % 2 else -0.22) * (0.0 if comet else 1.0)) * TAU / many
			var u := Vector3(cos(a), sin(a), 0)
			var w := Vector3(-sin(a), cos(a), 0)
			var p := []
			for q in [[0.045, 0.088, 0.013], [0.238, 0.106, 0.0095]]:
				for z: float in [q[1] - 0.030, q[1]]:
					for k: float in [-1, 1]: p.append(u * q[0] + w * k * q[2] * (1.0 if z == q[1] else 0.6) + n * z)
			s.hexa([p[0], p[1], p[5], p[4], p[2], p[3], p[7], p[6]], S.CHROME, alloy)
		s.tube(n * 0.05, n * 0.100, 0.060, 0.050, 24, S.CHROME, alloy, true)
		s.tube(n * 0.100, n * 0.106, 0.030, 0.027, 20, S.GLOSS, paint, true)
		K.hub_bolts(s, d, 0.042, 0.101, 5)

func save_mesh(q: S, part: String) -> void:
	var err := ResourceSaver.save(q.mesh(), "res://资源/网格/物件_%s_%s.res" % [variant_name, part], ResourceSaver.FLAG_COMPRESS)
	if err != OK: push_error(error_string(err))
