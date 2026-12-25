extends SceneTree
## 皮卡的车身、两扇门、轮子和方向盘。车头朝 +X，驾驶位在 -Z 侧。内饰另由 工具/车内.gd 生成，改了车身要接着跑它。
##   Godot --path . --headless --script res://工具/皮卡.gd
## 这里的方向盘只有生活公交还在用，别的车用内饰里带的。
const S := preload("res://工具/造型.gd")
const K := preload("res://脚本/车饰.gd")
const Body := preload("res://工具/车身.gd")
const PAINT := Color("397674")
const TRIM := Color("efe0bb")
const DARK := Color("262930")
const MESH := Color("0d0e11")
const STEEL := Color("b4babb")
const BELT := 1.205
const DOOR := [Vector2(-0.55, 0.47), Vector2(0.90, 0.47), Vector2(0.90, 1.4), Vector2(-0.55, 1.4)]
const DEEP := 0.802
var s := Body.new(62)

func _initialize() -> void:
	exterior()
	s = Body.new(62)
	wheel()
	save_mesh(s, "轮")
	s = Body.new(62)
	steering_wheel()
	save_mesh(s, "方向盘")
	quit()

func shape() -> void:
	s.paint = PAINT
	s.under = DARK
	s.base = 0.47
	s.hub = 0.35
	s.arch = 0.424
	s.axles = [-1.34, 1.34]
	s.flare = 0.036
	s.ends = Vector2(-2.22, 2.24)
	s.tops = [[-2.22, 1.165], [-0.63, 1.168], [-0.52, BELT], [1.0, BELT], [1.10, 1.09], [1.22, 1.055], [1.7, 1.035], [2.12, 1.0], [2.24, 0.975]]
	s.decks = [[-2.22, 1.165], [-0.6, 1.165], [1.0, 1.10], [1.10, 1.035], [1.6, 1.022], [2.10, 0.992], [2.24, 0.972]]
	s.wides = [[-2.22, 0.90], [-1.34, 0.908], [0.0, 0.902], [1.34, 0.908], [2.24, 0.892]]
	s.sides = [[0.45, 0.965], [0.56, 0.988], [0.70, 0.996], [0.835, 1.0], [0.95, 0.992], [1.2, 0.968]]
	s.nose = [[0.45, 0.05], [0.6, 0.02], [0.7, 0.0], [0.92, 0.0], [1.0, 0.03]]
	s.rump = [[0.45, 0.03], [0.6, 0.0], [1.0, 0.0], [1.2, 0.008]]
	s.round_front = 11.0
	s.round_rear = 18.0
	s.lip = Vector2(0.036, 0.034)
	s.crown = Vector2(0.62, 0.92)
	s.holes = [[-2.15, -0.70, 0.79], [-0.56, 1.04, 0.80]]

func exterior() -> void:
	shape()
	s.hull([-0.55, 0.90])
	flanks()
	var doors := []
	for d: float in [-1, 1]:
		var leaf_ := Body.cut(s, DOOR, d, DEEP)
		Body.jamb(s, leaf_, DOOR, d, DEEP, DARK, [0, 1, 3])
		door(leaf_, d)
		doors.append(leaf_)
	under()
	front()
	rear()
	cab()
	bed()
	save_mesh(s, "车身")
	save_mesh(doors[0], "门左")
	save_mesh(doors[1], "门右")

func flanks() -> void:
	for d: float in [-1, 1]:
		# 腰上一道奶油色，上下压着亮条
		s.on_side(d, -2.10, 2.06, 0.838, 0.905, 0.0022, S.CAR_PAINT, TRIM, 0, 60)
		for y: float in [0.832, 0.906]: s.on_side(d, -2.10, 2.06, y, y + 0.006, 0.0045, S.CHROME, STEEL, 0, 60)
		s.on_side(d, -0.90, 0.90, 0.475, 0.555, 0.004, S.PLAIN, DARK, 0, 20)   # 下裙防石子的黑漆
		# 轮眉：黑色的一圈，铆钉压着
		for x: float in s.axles:
			var lo := func(u: float, k: float) -> Vector3:
				var a := lerpf(0.30, PI - 0.30, u)
				var r: float = s.arch + 0.002 + 0.052 * k
				var p: Vector3 = s.side_at(x + cos(a) * r, minf(s.hub + sin(a) * r, 1.1), d, 0.0)
				return p + Vector3(0, 0, d * (0.022 - 0.012 * k))
			s.sheet(lo, 30, 3, S.PLAIN, DARK)
			for i in 9:
				var p: Vector3 = lo.call((i + 0.5) / 9.0, 0.55)
				K.disc(s, p + Vector3(0, 0, d * 0.002), Vector3(0, 0, d), 0.007, STEEL, S.CHROME, 0.0, 10)
		# 侧灯
		s.on_side(d, 1.97, 2.06, 0.74, 0.775, 0.006, S.GLOW, Color("ffa21c"), 0.6, 3)
		s.on_side(d, -2.09, -2.0, 0.74, 0.775, 0.006, S.GLOW, Color("ff2a1c"), 0.6, 3)

## 门：把手、后视镜、呢槽和窗框
func door(q: Body, d: float) -> void:
	var n := Vector3(0, 0, d)
	var h: Vector3 = s.side_at(-0.39, 0.985, d)
	q.box(h.x - 0.09, h.y - 0.026, minf(h.z, h.z + d * 0.004), h.x + 0.09, h.y + 0.026, maxf(h.z, h.z + d * 0.004), S.GLOSS, DARK)
	q.path([h + Vector3(-0.075, 0.004, d * 0.004), h + Vector3(-0.07, 0.004, d * 0.030), h + Vector3(0.07, 0.004, d * 0.030), h + Vector3(0.075, 0.004, d * 0.004)], 0.010, 10, S.CHROME, STEEL)
	K.disc(q, h + Vector3(0.105, 0.0, d * 0.004), n, 0.011, STEEL, S.CHROME, 0.0, 14)
	q.box(-0.53, BELT - 0.004, minf(d * 0.852, d * 0.882), 0.90, BELT + 0.012, maxf(d * 0.852, d * 0.882), S.PLAIN, DARK)   # 玻璃下头的胶条
	# 三角窗框和后视镜
	q.path([Vector3(0.62, BELT, d * 0.872), Vector3(0.63, 1.728, d * 0.872)], 0.008, 8, S.CHROME, STEEL)
	for y: float in [1.235, 1.335]: q.path([Vector3(0.82, y - 0.02, d * 0.875), Vector3(0.80, y + 0.005, d * 0.965)], 0.008, 8, S.CHROME, STEEL)
	q.push(Transform3D(Basis(Vector3.UP, d * -0.10), Vector3(0.80, 1.29, d * 1.035)))
	q.sheet(func(u: float, w: float):
		var a: float = TAU * u
		var k := cos(PI / 2 * w)
		return Vector3(0.012 + 0.055 * sin(PI / 2 * w), sin(a) * 0.098 * pow(k, 0.45), cos(a) * 0.075 * pow(k, 0.45)), 24, 8, S.CHROME, STEEL)
	q.box(0.004, -0.092, -0.069, 0.016, 0.092, 0.069, S.GLOSS, DARK)
	q.box(0.0, -0.084, -0.062, 0.005, 0.084, 0.062, S.CHROME, Color("93a5b3"))
	q.pop()

func under() -> void:
	s.box(-2.1, 0.40, -0.62, 2.1, 0.60, 0.62, S.PLAIN, DARK)
	s.box(-2.1, 0.52, -0.80, -0.55, 0.90, 0.80, S.PLAIN, DARK)
	for d: float in [-1, 1]:
		for x: float in s.axles:
			s.push(Transform3D(Basis.IDENTITY, Vector3(x, s.hub, 0)))
			for i in 20:
				var a := -0.1 + (PI + 0.2) * i / 20
				var b := -0.1 + (PI + 0.2) * (i + 1) / 20
				var p := Vector3(cos(a), sin(a), 0) * (s.arch + 0.002)
				var q := Vector3(cos(b), sin(b), 0) * (s.arch + 0.002)
				s.quad(p + Vector3(0, 0, d * 0.60), q + Vector3(0, 0, d * 0.60), q + Vector3(0, 0, d * 0.86), p + Vector3(0, 0, d * 0.86), -(p + q).normalized(), S.PLAIN, Color("111214"))
				s.quad(Vector3(0, 0, d * 0.60), p + Vector3(0, 0, d * 0.60), q + Vector3(0, 0, d * 0.60), Vector3(0, 0, d * 0.60), Vector3(0, 0, d), S.PLAIN, Color("111214"))
			s.pop()
		# 门槛：防滑亮条
		s.box(-0.55, 0.455, minf(d * 0.60, d * 0.865), 0.90, 0.475, maxf(d * 0.60, d * 0.865), S.GLOSS, DARK)
		s.quad(Vector3(-0.55, 0.475, d * 0.801), Vector3(0.90, 0.475, d * 0.801), Vector3(0.90, 0.935, d * 0.801), Vector3(-0.55, 0.935, d * 0.801), Vector3(0, 0, d), S.GLOSS, DARK)
		s.box(-0.50, 0.925, minf(d * 0.80, d * 0.862), 0.86, 0.936, maxf(d * 0.80, d * 0.862), S.CHROME, STEEL)
		# 圆管踏板
		s.path([Vector3(-0.86, 0.50, d * 0.86), Vector3(-0.80, 0.415, d * 0.985), Vector3(0.82, 0.415, d * 0.985), Vector3(0.88, 0.50, d * 0.86)], 0.032, 14, S.CHROME, STEEL)
		for x: float in [-0.35, 0.40]:
			s.box(x - 0.17, 0.442, d * 0.985 - 0.045, x + 0.17, 0.452, d * 0.985 + 0.045, S.PLAIN, DARK)
			for i in 5: s.box(x - 0.15 + i * 0.066, 0.452, d * 0.985 - 0.036, x - 0.125 + i * 0.066, 0.457, d * 0.985 + 0.036, S.PLAIN, Color("35383e"))
		for x: float in [-0.5, 0.5]: s.tube(Vector3(x, 0.50, d * 0.80), Vector3(x, 0.42, d * 0.97), 0.016, 0.016, 8, S.PLAIN, DARK)
		# 挡泥皮
		for x: float in [-1.83, 0.875]: s.box(x - 0.005, 0.27, d * 0.80 - 0.10, x + 0.005, 0.50, d * 0.80 + 0.10, S.PLAIN, Color("17181a"))

## 顺着车头、车尾弯过去的保险杠。pro 是一圈截面 [(往外, 高)]
func bumper(end: int, pro: Array, mat: int, col: Color, w := 0.885) -> void:
	s.sheet(func(u: float, k: float):
		var z := lerpf(-w, w, u)
		var q: Vector2 = Body_along(pro, k)
		return s.face_at(end, z, 0.60) + Vector3(end * q.x, q.y - 0.60, 0), 36, 16, mat, col)
	for d: float in [-1, 1]:   # 绕到侧面的两头
		s.sheet(func(u: float, k: float):
			var q: Vector2 = Body_along(pro, k)
			var from: Vector3 = s.face_at(end, d * w, 0.60)
			var bend := sin(u * PI / 2)
			q = q.lerp(Vector2(0.03, 0.52), pow(u, 6))   # 收成圆头
			return Vector3(lerpf(from.x + end * q.x, end * 1.93, u), q.y, from.z + d * (q.x * bend + (0.882 - w) * smoothstep(0, 0.7, u))), 14, 16, mat, col)

static func Body_along(pts: Array, t: float) -> Vector2:
	var n := pts.size()
	var i := mini(floori(t * n), n - 1)
	return (pts[i] as Vector2).lerp(pts[(i + 1) % n], t * n - i)

func front() -> void:
	# 整块黑底格栅，奶油色边框，两盏圆灯嵌在两头
	s.on_face(1, -0.80, 0.80, 0.665, 0.955, 0.007, S.PLAIN, MESH, 0, 90, 8)
	var rim := []
	for i in 61:
		var z := lerpf(-0.80, 0.80, i / 60.0)
		rim.append(s.face_at(1, z, 0.958, 0.010))
	for i in 9: rim.append(s.face_at(1, 0.805, lerpf(0.945, 0.675, i / 8.0), 0.010))
	for i in 61: rim.append(s.face_at(1, lerpf(0.80, -0.80, i / 60.0), 0.662, 0.010))
	for i in 9: rim.append(s.face_at(1, -0.805, lerpf(0.675, 0.945, i / 8.0), 0.010))
	rim.append(rim[0])
	s.path(rim, 0.012, 8, S.CAR_PAINT, TRIM)
	for i in 6: s.on_face(1, -0.52, 0.52, 0.700 + i * 0.040, 0.712 + i * 0.040, 0.022, S.CHROME, STEEL, 0, 16, 1)
	for z: float in [-0.34, -0.17, 0.17, 0.34]: s.on_face(1, z - 0.005, z + 0.005, 0.69, 0.93, 0.026, S.CHROME, STEEL, 0, 1, 6)
	K.badge(s, s.face_at(1, 0, 0.808, 0.034), Vector3.RIGHT, 0.055, TRIM)
	for d: float in [-1, 1]:
		var p: Vector3 = s.face_at(1, d * 0.655, 0.812, 0.0)
		var n := Vector3.RIGHT
		s.tube(p + n * -0.01, p + n * 0.030, 0.134, 0.128, 40, S.CHROME, STEEL)
		K.ring(s, p + n * 0.030, n, 0.126, 0.009, STEEL, S.CHROME, 40)
		K.disc(s, p + n * 0.010, n, 0.122, Color("39424c"), S.CHROME, 0.0, 40)
		s.sheet(func(u: float, w: float): return p + n * (0.012 + 0.026 * (1 - w * w)) + Vector3(0, sin(TAU * u), cos(TAU * u)) * 0.112 * w, 36, 6, S.GLOW, Color("fff0cc"), 0.8)
		for i in 7:   # 灯玻璃上的竖棱
			var z := -0.084 + i * 0.028
			var y := sqrt(0.108 * 0.108 - z * z)
			s.box(p.x + 0.033, p.y - y, p.z + z - 0.0016, p.x + 0.0365, p.y + y, p.z + z + 0.0016, S.GLOSS, Color("d9d2bd"))
		s.on_face(1, d * 0.54, d * 0.77, 0.618, 0.648, 0.012, S.GLOW, Color("ffa21c"), 0.5, 8, 2)
	# 保险杠：镀铬、中间一条胶
	var pro := [Vector2(0.0, 0.60), Vector2(0.075, 0.592), Vector2(0.105, 0.555), Vector2(0.098, 0.52), Vector2(0.105, 0.485), Vector2(0.075, 0.448), Vector2(0.0, 0.44)]
	bumper(1, pro, S.CHROME, STEEL, 0.852)
	s.sheet(func(u: float, k: float): return s.face_at(1, lerpf(-0.86, 0.86, u), 0.60) + Vector3(0.106, lerpf(-0.102, -0.058, k), 0), 30, 1, S.PLAIN, DARK)
	for d: float in [-1, 1]:
		for z: float in [d * 0.34]: s.box(2.24, 0.42, z - 0.028, 2.36, 0.64, z + 0.028, S.CHROME, STEEL)   # 羊角
		var f: Vector3 = s.face_at(1, d * 0.62, 0.60) + Vector3(0.112, -0.08, 0)
		K.disc(s, f, Vector3.RIGHT, 0.036, Color("fff6d8"), S.GLOW, 0.7, 24)
		K.ring(s, f, Vector3.RIGHT, 0.038, 0.005, STEEL, S.CHROME, 24)
	K.plate(s, Vector3(2.36, 0.52, 0), 1)
	# 引擎盖：两条加强筋、缝、进气栅、喷水嘴
	for d: float in [-1, 1]:
		var seam := []
		for i in 21: seam.append(s.top_at(lerpf(1.16, 2.16, i / 20.0), d * 0.735, 0.001))
		s.groove(seam)
		s.sheet(func(u: float, w: float):
			var x := lerpf(1.24, 2.10, u)
			var z := d * lerpf(0.20, 0.44, w)
			return s.top_at(x, z, 0.0005 + 0.016 * pow(sin(PI * w), 0.7) * smoothstep(0, 0.12, u) * smoothstep(1, 0.88, u)), 24, 8, S.CAR_PAINT, PAINT)
		K.disc(s, s.top_at(1.20, d * 0.22, 0.004), Vector3.UP, 0.010, DARK, S.PLAIN, 0.0, 10)
	s.on_top(1.10, 1.175, -0.70, 0.70, 0.004, S.PLAIN, MESH, 3)
	for i in 23: s.on_top(1.11, 1.165, -0.66 + i * 0.06 - 0.012, -0.66 + i * 0.06 + 0.012, 0.007, S.GLOSS, DARK, 1)
	var line := []
	for i in 25: line.append(s.top_at(2.155, lerpf(-0.735, 0.735, i / 24.0), 0.001))
	s.groove(line)

func rear() -> void:
	# 尾门：缝、压出来的一块、把手、车名
	for d: float in [-1, 1]:
		s.groove([s.face_at(-1, d * 0.655, 0.66, 0.001), s.face_at(-1, d * 0.655, 1.16, 0.001)])
		s.on_face(-1, d * 0.70, d * 0.845, 0.70, 1.06, 0.004, S.GLOSS, DARK, 0, 5, 6)
		s.on_face(-1, d * 0.712, d * 0.833, 0.895, 1.045, 0.010, S.GLOW, Color("d8261a"), 0.55, 4, 4)
		s.on_face(-1, d * 0.712, d * 0.833, 0.815, 0.885, 0.010, S.GLOW, Color("ff9a1c"), 0.45, 4, 2)
		s.on_face(-1, d * 0.712, d * 0.833, 0.715, 0.805, 0.010, S.GLOW, Color("f3ede0"), 0.25, 4, 2)
		for i in 7: s.on_face(-1, d * 0.710, d * 0.835, 0.73 + i * 0.045, 0.734 + i * 0.045, 0.014, S.GLOSS, Color("5a120e") if i > 3 else Color("8a8478"), 0, 2, 1)
	s.groove([s.face_at(-1, -0.655, 0.665, 0.001), s.face_at(-1, 0.655, 0.665, 0.001)])
	s.on_face(-1, -0.58, 0.58, 0.72, 0.80, 0.008, S.CAR_PAINT, S.dim(PAINT, 0.9), 0, 6, 2)
	s.on_face(-1, -0.60, 0.60, 0.838, 0.905, 0.006, S.CAR_PAINT, TRIM, 0, 6, 2)
	s.on_face(-1, -0.11, 0.11, 1.0, 1.085, 0.004, S.GLOSS, MESH, 0, 3, 2)
	s.box(-2.250, 1.045, -0.085, -2.225, 1.068, 0.085, S.CHROME, STEEL)
	var pro := [Vector2(0.0, 0.60), Vector2(0.10, 0.592), Vector2(0.13, 0.57), Vector2(0.125, 0.50), Vector2(0.10, 0.455), Vector2(0.0, 0.44)]
	bumper(-1, pro, S.CHROME, STEEL)
	s.sheet(func(u: float, k: float): return s.face_at(-1, lerpf(-0.74, 0.74, u), 0.60) + Vector3(-lerpf(0.02, 0.095, k), -0.004 - 0.003 * k, 0), 20, 1, S.PLAIN, DARK)
	for i in 14: s.box(-2.315, 0.595, -0.70 + i * 0.1, -2.245, 0.600, -0.65 + i * 0.1, S.PLAIN, Color("3a3d43"))
	K.plate(s, Vector3(-2.365, 0.525, 0), -1, K.PLATE_BLUE, true)
	s.tube(Vector3(-1.9, 0.36, 0.50), Vector3(-2.34, 0.35, 0.50), 0.036, 0.038, 16, S.CHROME, STEEL, true, S.PLAIN, Color("101010"))
	s.box(-2.40, 0.38, -0.33, -2.24, 0.42, -0.25, S.PLAIN, DARK)
	s.ell(Vector3(-2.385, 0.455, -0.29), Vector3(0.026, 0.026, 0.026), 14, 9, S.CHROME, STEEL)

func cab() -> void:
	# 车顶：四边圆下来的一整块，前头出一点檐
	var roof := func(u: float, w: float) -> Vector3:
		var a := lerpf(-1, 1, u)
		var b := lerpf(-1, 1, w)
		var ex := 1 - pow(absf(b), 14) * 0.02
		var y := 1.755 + 0.085 * pow(maxf(0, 1 - pow(absf(a), 6)), 0.5) * pow(maxf(0, 1 - pow(absf(b), 7)), 0.5)
		return Vector3(0.075 + a * 0.765 * ex, y, b * 0.868 * (1 - 0.02 * pow(absf(a), 10)))
	s.sheet(roof, 30, 26, S.CAR_PAINT, TRIM)
	s.sheet(func(u: float, w: float):
		var q: Vector3 = roof.call(u, w)
		return Vector3(q.x, 1.7545, q.z), 1, 1, S.PLAIN, S.dim(TRIM, 0.75))
	var drip := []
	for i in 61:
		var t: float = i / 60.0 * 4
		var k: float = fposmod(t, 1.0)
		drip.append((roof.call(k, 0.0) if t < 1 else (roof.call(1.0, k) if t < 2 else (roof.call(1 - k, 1.0) if t < 3 else roof.call(0.0, 1 - k)))) + Vector3(0, -0.002, 0))
	s.path(drip, 0.011, 8, S.CHROME, STEEL)
	for i in 3:   # 车顶三道筋
		var z := -0.42 + i * 0.42
		s.sheet(func(u: float, w: float): return Vector3(lerpf(-0.52, 0.66, u), 1.838 + 0.009 * sin(PI * w) * smoothstep(0, 0.08, u) * smoothstep(1, 0.92, u) - 0.006 * pow(absf(lerpf(-1, 1, u)), 6), z + lerpf(-0.05, 0.05, w)), 12, 5, S.CAR_PAINT, TRIM)
	# 风挡：弧一点，胶条压边
	s.screen(Vector3(1.105, 1.035, 0), Vector3(0.775, 1.755, 0), 0.80, 0.775, 0.02, 0.012, DARK)
	for d: float in [-1, 1]:
		s.path([Vector3(1.10, 1.03, d * 0.835), Vector3(0.94, 1.38, d * 0.828), Vector3(0.775, 1.765, d * 0.818)], 0.036, 12, S.CAR_PAINT, TRIM)
		s.ell(Vector3(1.10, 1.045, d * 0.835), Vector3(0.05, 0.04, 0.04), 14, 8, S.CAR_PAINT, PAINT)
		# 后立柱：外圆里平
		s.sheet(func(u: float, w: float):
			var a := lerpf(-PI / 2, PI / 2, u)
			return Vector3(-0.622 + sin(a) * 0.072, lerpf(1.16, 1.765, w), d * (0.815 + cos(a) * 0.052 - 0.006 * w)), 10, 2, S.CAR_PAINT, TRIM)
		s.box(-0.685, 1.17, minf(d * 0.79, d * 0.83), -0.560, 1.76, maxf(d * 0.79, d * 0.83), S.PLAIN, S.dim(TRIM, 0.9))
		for i in 4: s.box(-0.655 + i * 0.020, 1.52, d * 0.866 - 0.004, -0.645 + i * 0.020, 1.66, d * 0.866 + 0.004, S.PLAIN, DARK)
	# 后墙、后窗、高位刹车灯
	s.box(-0.70, 0.92, -0.84, -0.565, 1.20, 0.84, S.CAR_PAINT, PAINT)
	s.box(-0.685, 1.20, -0.80, -0.595, 1.235, 0.80, S.CAR_PAINT, TRIM)
	s.box(-0.685, 1.68, -0.80, -0.595, 1.76, 0.80, S.CAR_PAINT, TRIM)
	s.glass(Vector3(-0.625, 1.225, -0.79), Vector3(-0.625, 1.225, 0.79), Vector3(-0.625, 1.69, 0.79), Vector3(-0.625, 1.69, -0.79), Vector3.LEFT)
	for y: float in [1.235, 1.682]: s.tube(Vector3(-0.63, y, -0.79), Vector3(-0.63, y, 0.79), 0.009, 0.009, 6, S.PLAIN, DARK)
	K.panel(s, Vector3(-0.690, 1.72, 0), Vector3.LEFT, 0.30, 0.026, Color("ff2a1c"), S.GLOW, 0.7)
	# 天线
	s.tube(Vector3(1.16, 1.05, 0.80), Vector3(1.0, 1.95, 0.83), 0.0045, 0.002, 6, S.PLAIN, DARK)

func bed() -> void:
	var c := S.dim(PAINT, 0.72)
	s.box(-2.15, 0.90, -0.80, -0.68, 0.935, 0.80, S.PLAIN, Color("2a2c30"))
	for i in 11: s.box(-2.12, 0.935, -0.72 + i * 0.144 - 0.032, -0.72, 0.947, -0.72 + i * 0.144 + 0.032, S.PLAIN, Color("33363b"))
	s.quad(Vector3(-2.15, 0.93, -0.79), Vector3(-2.15, 0.93, 0.79), Vector3(-2.15, 1.165, 0.79), Vector3(-2.15, 1.165, -0.79), Vector3.RIGHT, S.CAR_PAINT, c)
	for d: float in [-1, 1]:
		s.quad(Vector3(-2.15, 0.93, d * 0.79), Vector3(-0.70, 0.93, d * 0.79), Vector3(-0.70, 1.165, d * 0.79), Vector3(-2.15, 1.165, d * 0.79), Vector3(0, 0, -d), S.CAR_PAINT, c)
		# 轮包、护栏、绑绳钩
		s.sheet(func(u: float, w: float): return Vector3(-1.34 - cos(PI * u) * 0.44, 0.93 + 0.13 * pow(sin(PI * u), 0.55), d * lerpf(0.79, 0.60, w)), 16, 2, S.CAR_PAINT, c)
		s.sheet(func(u: float, w: float): return Vector3(-1.34 - cos(PI * u) * 0.44, 0.93 + 0.13 * pow(sin(PI * u), 0.55) * w, d * 0.60), 16, 2, S.CAR_PAINT, c)
		s.box(-2.16, 1.166, minf(d * 0.785, d * 0.872), -0.69, 1.180, maxf(d * 0.785, d * 0.872), S.PLAIN, DARK)
		for x: float in [-1.95, -1.42, -0.90]: s.path([Vector3(x - 0.04, 1.09, d * 0.79), Vector3(x - 0.03, 1.10, d * 0.755), Vector3(x + 0.03, 1.10, d * 0.755), Vector3(x + 0.04, 1.09, d * 0.79)], 0.007, 8, S.CHROME, STEEL)
	# 防滚架，上头四盏射灯
	var hoop := [Vector3(-0.80, 1.17, -0.80), Vector3(-0.80, 1.70, -0.78), Vector3(-0.80, 1.83, -0.70), Vector3(-0.80, 1.90, -0.56), Vector3(-0.80, 1.90, 0.56), Vector3(-0.80, 1.83, 0.70), Vector3(-0.80, 1.70, 0.78), Vector3(-0.80, 1.17, 0.80)]
	s.path(hoop, 0.030, 14, S.CHROME, STEEL)
	for p: Vector3 in hoop.slice(1, -1): s.ell(p, Vector3.ONE * 0.030, 12, 8, S.CHROME, STEEL)
	for d: float in [-1, 1]:
		s.path([Vector3(-0.80, 1.68, d * 0.78), Vector3(-1.50, 1.18, d * 0.82)], 0.024, 12, S.CHROME, STEEL)
		for z: float in [0.20, 0.50]:
			var o := Vector3(-0.77, 1.985, d * z)
			s.tube(o + Vector3(-0.03, -0.075, 0), o + Vector3(-0.02, -0.02, 0), 0.010, 0.010, 8, S.PLAIN, DARK)
			s.tube(o + Vector3(-0.055, 0, 0), o + Vector3(0.02, 0, 0), 0.045, 0.068, 24, S.PLAIN, DARK, true)
			K.disc(s, o + Vector3(0.022, 0, 0), Vector3.RIGHT, 0.058, Color("ffedc0"), S.GLOW, 0.45, 24)
			K.ring(s, o + Vector3(0.022, 0, 0), Vector3.RIGHT, 0.062, 0.006, STEEL, S.CHROME, 24)
	# 油箱盖
	K.disc(s, s.side_at(-0.80, 1.02, -1, 0.004), Vector3.FORWARD, 0.055, S.dim(PAINT, 0.9), S.CAR_PAINT, 0.0, 28)
	K.ring(s, s.side_at(-0.80, 1.02, -1, 0.004), Vector3.FORWARD, 0.055, 0.003, DARK, S.PLAIN, 28)

func wheel() -> void:
	s.tyre(0.35, 0.118, 0.212, 22)
	s.tube(Vector3(0, 0, -0.10), Vector3(0, 0, 0.10), 0.214, 0.214, 36, S.PLAIN, DARK)
	for d: float in [-1, 1]:
		var n := Vector3(0, 0, d)
		s.disc_brake_flat(d, 0.05, 0.150)
		K.ring(s, n * 0.108, n, 0.210, 0.011, STEEL, S.CHROME, 44)
		# 钢圈：中间鼓、开八个窗，奶油色
		var pro := [[0.205, 0.088], [0.190, 0.080], [0.168, 0.084]]
		for j in 2: s._band(pro[j][0], pro[j][1] * d, pro[j + 1][0], pro[j + 1][1] * d, 44, S.CAR_PAINT, TRIM)
		for i in 8:
			s.push(Transform3D(Basis(Vector3.BACK, i * TAU / 8), Vector3.ZERO))
			s.hexa([Vector3(0.095, -0.030, d * 0.070), Vector3(0.172, -0.044, d * 0.060), Vector3(0.172, 0.044, d * 0.060), Vector3(0.095, 0.030, d * 0.070),
				Vector3(0.095, -0.028, d * 0.100), Vector3(0.172, -0.040, d * 0.086), Vector3(0.172, 0.040, d * 0.086), Vector3(0.095, 0.028, d * 0.100)], S.CAR_PAINT, TRIM)
			s.pop()
		s.tube(n * 0.06, n * 0.102, 0.105, 0.098, 32, S.CAR_PAINT, TRIM, true)
		s.tube(n * 0.10, n * 0.130, 0.052, 0.046, 24, S.CHROME, STEEL, true)
		K.disc(s, n * 0.1306, n, 0.030, PAINT, S.GLOSS, 0.0, 20)
		K.hub_bolts(s, d, 0.074, 0.104, 6)

func steering_wheel() -> void:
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
	s.box(x-w/2,y-h/2,z-l/2,x+w/2,y+h/2,z+l/2,S.PAINT,c)

func save_mesh(q: S, part: String) -> void:
	var err := ResourceSaver.save(q.mesh(),"res://资源/网格/物件_皮卡_%s.res" % part,ResourceSaver.FLAG_COMPRESS)
	if err != OK: push_error(error_string(err))
