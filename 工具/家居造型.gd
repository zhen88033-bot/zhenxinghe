extends RefCounted
const S := preload("res://工具/造型.gd")
const WHITE := Color("e9e9e7")

static func soft_box(s: Shaper, x0: float, y0: float, z0: float, x1: float, y1: float, z1: float, r: float, mat: int, c: Color) -> void:
	s.hexa([Vector3(x0 + r, y0, z1 - r), Vector3(x1 - r, y0, z1 - r), Vector3(x1 - r, y0, z0 + r), Vector3(x0 + r, y0, z0 + r),
		Vector3(x0, y0 + r, z1), Vector3(x1, y0 + r, z1), Vector3(x1, y0 + r, z0), Vector3(x0, y0 + r, z0)], mat, c)
	s.box(x0, y0 + r, z0, x1, y1 - r, z1, mat, c, {py = null, ny = null})
	s.hexa([Vector3(x0, y1 - r, z1), Vector3(x1, y1 - r, z1), Vector3(x1, y1 - r, z0), Vector3(x0, y1 - r, z0),
		Vector3(x0 + r, y1, z1 - r), Vector3(x1 - r, y1, z1 - r), Vector3(x1 - r, y1, z0 + r), Vector3(x0 + r, y1, z0 + r)], mat, c)

static func bottle(s: Shaper, x: float, y: float, z: float, r: float, h: float, c: Color, cap := WHITE, label := Color(0, 0, 0, 0)) -> void:
	var o := Vector3(x, y, z)
	s.lathe(o, [[0.001, 0], [r, 0.004], [r, h * 0.62], [r * 0.45, h * 0.80], [r * 0.40, h * 0.84]], 10, S.GLOSS, c)
	s.tube(o + Vector3(0, h * 0.84, 0), o + Vector3(0, h, 0), r * 0.46, r * 0.44, 8, S.GLOSS, cap, true)
	if label.a > 0: s.tube(o + Vector3(0, h * 0.16, 0), o + Vector3(0, h * 0.5, 0), r * 1.03, r * 1.03, 10, S.GLOSS, label)

static var _molds := {}

## 重复的物件只造一次：make 在原点造好存下来，以后按 s 现在的摆法整块盖上去。key 要把颜色、尺寸都写进去
static func stamp(s: Shaper, key: String, make: Callable) -> void:
	if not _molds.has(key):
		var fresh := S.new()
		make.call(fresh)
		_molds[key] = fresh
	var m: Shaper = _molds[key]
	var turn := Transform3D(s.xf.basis, Vector3.ZERO)
	for k: String in m.surf:
		if not s.surf.has(k): s.surf[k] = {p = PackedVector3Array(), n = PackedVector3Array(), c = PackedColorArray(), u = PackedVector2Array(), s = PackedVector2Array()}
		var from: Dictionary = m.surf[k]
		var to: Dictionary = s.surf[k]
		to.p.append_array(s.xf * (from.p as PackedVector3Array))
		to.n.append_array(turn * (from.n as PackedVector3Array))
		to.c.append_array(from.c)
		to.u.append_array(from.u)
		to.s.append_array(from.s)
	for q in m.solids: s.solids.append([s.xf * q[0], q[1]])

static var _round_n := PackedVector3Array()   # 圆角方块每个顶点的法线、属于哪个角
static var _round_k := PackedVector3Array()

static func _round() -> void:
	const N := 3
	var ring := []
	for q in 4:
		for i in N + 1:
			var a := (q + float(i) / N) * PI / 2
			ring.append([Vector2(cos(a), sin(a)), Vector2([1, -1, -1, 1][q], [1, 1, -1, -1][q])])
	var rows := []
	for q in 2:
		for i in N + 1: rows.append([(q - 1 + float(i) / N) * PI / 2, -1.0 if q == 0 else 1.0])
	for j in rows.size() - 1:
		for i in ring.size():
			var c := []
			for e in [[j, i], [j, i + 1], [j + 1, i + 1], [j + 1, i]]:
				var row: Array = rows[e[0]]
				var k: Array = ring[e[1] % ring.size()]
				c.append([Vector3(cos(row[0]) * k[0].x, sin(row[0]), cos(row[0]) * k[0].y), Vector3(k[1].x, row[1], k[1].y)])
			for tri in [[0, 1, 2], [0, 2, 3]]:
				# 三个顶点在方块上的位置（角的边长取 1、圆角取 .5）决定正反面；挤成一条线的不要
				var p: Array = tri.map(func(v): return c[v][1] + c[v][0] * .5)
				var face: Vector3 = (p[1] - p[0]).cross(p[2] - p[0])
				if face.length() < 1e-5: continue
				for v in [tri[0], tri[2], tri[1]] if face.dot(c[tri[0]][0] + c[tri[1]][0] + c[tri[2]][0]) > 0 else tri:
					_round_n.append(c[v][0])
					_round_k.append(c[v][1])

## 软包：四面圆角、面子微微鼓起的方块，沙发垫、枕头、被子用。r 是圆角，puff 是顶面中间鼓多高
static func cushion(s: Shaper, x0: float, y0: float, z0: float, x1: float, y1: float, z1: float, r: float, mat: int, c: Color, puff := 0.0) -> void:
	if _round_n.is_empty(): _round()
	var o := Vector3(x0 + x1, y0 + y1, z0 + z1) / 2
	var half := Vector3(x1 - x0, y1 - y0, z1 - z0) / 2
	r = minf(r, minf(half.x, minf(half.y, half.z)) - .001)
	var core := half - Vector3.ONE * r
	var n := _round_n.size()
	var p := PackedVector3Array()
	p.resize(n)
	for i in n: p[i] = o + core * _round_k[i] + _round_n[i] * r
	var to := s._surface(mat)
	to.p.append_array(s.xf * p)
	to.n.append_array(Transform3D(s.xf.basis, Vector3.ZERO) * _round_n)
	var tint := PackedColorArray()
	tint.resize(n)
	tint.fill(Color(c, mat / 255.0))
	to.c.append_array(tint)
	var blank := PackedVector2Array()
	blank.resize(n)
	to.u.append_array(blank)
	to.s.append_array(blank)
	# 顶上、底下两张平面；顶面分格鼓起来
	var lo := o - Vector3(core.x, half.y, core.z)
	s.quad(lo, lo + Vector3(core.x * 2, 0, 0), lo + Vector3(core.x * 2, 0, core.z * 2), lo + Vector3(0, 0, core.z * 2), Vector3.DOWN, mat, c)
	var cells := 4 if puff > 0 else 1
	var top := []
	for j in cells + 1:
		for i in cells + 1:
			var a := float(i) / cells
			var b := float(j) / cells
			var fa := sin(a * PI)
			var fb := sin(b * PI)
			top.append([o + Vector3((a * 2 - 1) * core.x, half.y + puff * fa * fb, (b * 2 - 1) * core.z),
				Vector3(-puff * PI * cos(a * PI) * fb / maxf(core.x * 2, .01), 1, -puff * PI * fa * cos(b * PI) / maxf(core.z * 2, .01)).normalized()])
	for j in cells:
		for i in cells:
			var q := j * (cells + 1) + i
			var a: Array = top[q]
			var b: Array = top[q + 1]
			var d: Array = top[q + cells + 2]
			var e: Array = top[q + cells + 1]
			s.patch(a[0], b[0], d[0], e[0], a[1], b[1], d[1], e[1], c, mat)

## 垂着的布帘：一道道圆褶，越往下越散开
static func drape(s: Shaper, x0: float, x1: float, y0: float, y1: float, z: float, folds: int, deep: float, c: Color) -> void:
	var n := folds * 6
	var last := []
	for i in n + 1:
		var t := float(i) / n
		var a := t * folds * TAU
		var x := lerpf(x0, x1, t)
		var k := deep * (.8 + .2 * sin(t * 23.0))
		var slope := k * cos(a) * folds * TAU / (x1 - x0)
		var now := [Vector3(x, y0, z + sin(a) * k), Vector3(x, y1, z + sin(a) * k * .62), Vector3(-slope, 0, 1).normalized()]
		if i: s.patch(last[0], now[0], now[1], last[1], last[2], now[2], now[2], last[2], c, S.CLOTH)
		last = now

## 亮着的灯面，朝 n。GLOW 的亮度记在 UV.x 里，box、tube 不带 UV，画不亮
static func glow_quad(s: Shaper, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, power: float, tint: Color) -> void:
	var uv := Vector2(power, 0)
	s.quad(a, b, c, d, n, S.GLOW, tint, PackedVector2Array([uv, uv, uv, uv]))

static func glow_box(s: Shaper, x0: float, y0: float, z0: float, x1: float, y1: float, z1: float, power: float, tint: Color) -> void:
	glow_quad(s, Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x0, y0, z1), Vector3.DOWN, power, tint)
	glow_quad(s, Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1), Vector3.BACK, power, tint)
	glow_quad(s, Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x0, y1, z0), Vector3.FORWARD, power, tint)
	glow_quad(s, Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x0, y1, z0), Vector3.LEFT, power, tint)
	glow_quad(s, Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3.RIGHT, power, tint)

## 圆吸顶灯的亮罩：扣在 y 高处、往下鼓
static func glow_dome(s: Shaper, o: Vector3, r: float, drop: float, sides: int, power: float, tint: Color) -> void:
	s.push(Transform3D(Basis.IDENTITY, o))
	stamp(s, "灯罩%s" % [[r, drop, sides, power, tint]], _dome.bind(Vector3.ZERO, r, drop, sides, power, tint))
	s.pop()

static func _dome(s: Shaper, o: Vector3, r: float, drop: float, sides: int, power: float, tint: Color) -> void:
	var rows := [[1.0, 0.0], [.94, .55], [.7, .88], [0.0, 1.0]]
	for j in rows.size() - 1:
		for i in sides:
			var p := []
			for q in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				var t := float(q[0]) / sides * TAU
				p.append(o + Vector3(cos(t) * r * rows[q[1]][0], -drop * rows[q[1]][1], sin(t) * r * rows[q[1]][0]))
			var m: Vector3 = ((p[0] + p[1] + p[2] + p[3]) / 4 - o + Vector3.DOWN * .02).normalized()
			glow_quad(s, p[0], p[1], p[2], p[3], m, power, tint)

## 模压室内门扇：木皮门板、上下两块凹槽框、合页，两面一样
static func panel_door(s: Shaper, w: float, h: float, c: Color) -> void:
	s.box(0, 0, -.02, w, h, .02, S.VENEER, c)
	for k: float in [-1, 1]:
		for q in [[.16, h * .44], [h * .5, h - .14]]:
			var a := .13
			var b := w - .13
			for e in [[a, q[0], b, q[0] + .028], [a, q[1] - .028, b, q[1]], [a, q[0], a + .028, q[1]], [b - .028, q[0], b, q[1]]]:
				s.box(e[0], e[1], minf(.02 * k, .029 * k), e[2], e[3], maxf(.02 * k, .029 * k), S.VENEER, S.dim(c, .86))
			s.box(a + .06, q[0] + .06, minf(.02 * k, .025 * k), b - .06, q[1] - .06, maxf(.02 * k, .025 * k), S.VENEER, S.dim(c, 1.04))
	for y: float in [.22, h - .3]: s.box(-.006, y, -.024, .012, y + .1, .024, S.CHROME, Color("b9bdbf"))

## 门洞的筒子板和两面的贴脸。洞在一面沿 x 的墙上，墙中线 z，墙厚 th
static func casing(s: Shaper, x0: float, x1: float, top: float, z: float, th: float, c: Color) -> void:
	var t := th / 2 + .016
	s.box(x0, 0, z - t, x0 + .012, top, z + t, S.VENEER, c)
	s.box(x1 - .012, 0, z - t, x1, top, z + t, S.VENEER, c)
	s.box(x0, top - .012, z - t, x1, top, z + t, S.VENEER, c)
	for k: float in [-1, 1]:
		var a := minf(z + th / 2 * k, z + t * k)
		var b := maxf(z + th / 2 * k, z + t * k)
		s.box(x0 - .06, 0, a, x0 + .001, top + .06, b, S.VENEER, c)
		s.box(x1 - .001, 0, a, x1 + .06, top + .06, b, S.VENEER, c)
		s.box(x0, top - .001, a, x1, top + .06, b, S.VENEER, c)

## 柱式暖气片，沿 x 摆，背靠 z=0 的墙朝 +z
static func radiator(s: Shaper, x0: float, x1: float, y0: float, y1: float, c: Color) -> void:
	var n := maxi(3, roundi((x1 - x0) / .075))
	for i in n:
		s.at(lerpf(x0, x1, (i + .5) / n), 0, .065)
		stamp(s, "暖气柱%s" % [[y0, y1, c]], func(m: Shaper): m.tube(Vector3(0, y0, 0), Vector3(0, y1, 0), .026, .026, 8, S.GLOSS, c, true))
		s.pop()
	for y: float in [y0 + .03, y1 - .03]: s.tube(Vector3(x0 - .06, y, .065), Vector3(x1 + .02, y, .065), .019, .019, 8, S.GLOSS, c, true)
	s.tube(Vector3(x0 - .06, 0, .065), Vector3(x0 - .06, y1 - .03, .065), .014, .014, 8, S.GLOSS, c)
	s.tube(Vector3(x0 - .06, y1 - .03, .065), Vector3(x0 - .06, y1 - .03, .125), .02, .024, 8, S.GLOSS, Color("d9dcdd"), true)
