extends Shaper
## 车内饰的造型零件：软包、缝线、座椅、仪表台、表盘、门板、方向盘、挡把、后视镜。材质画在 着色器/车内.gdshader。
## 车头朝 +X，y 向上，驾驶位在 -Z 侧，单位米。工具/车内.gd 用它把各车的内饰拼好存成 物件/车内_*.scn。
const FONT := preload("res://资源/庆科黄油体.ttf")
const SURFACE := preload("res://资源/车内.tres")
const M_SOFT := 0      # 搪塑软塑料
const M_HIDE := 1      # 皮
const M_PERF := 2      # 打孔皮
const M_CARPET := 3
const M_THREAD := 4    # 缝线，UV.x 是走了多长
const M_SATIN := 5     # 拉丝金属
const M_PIANO := 6     # 钢琴黑
const M_WOOD := 7
const M_CARBON := 8
const M_BACK := 9      # 开了车灯才亮的背光，UV.x 是多亮
const M_LCD := 10      # 一直亮的屏
const M_LINER := 11    # 顶棚布
const M_RUBBER := 12
const M_PAINT := 13
const M_WEB := 14      # 安全带
const M_SUEDE := 16    # 翻毛皮

const BLACK := Color("1c1d21")
const STEEL := Color("c4c8cc")

func _surface(mat: int) -> Dictionary:
	var k := "glass" if mat < 0 else "solid"
	if not surf.has(k):
		surf[k] = {p = PackedVector3Array(), n = PackedVector3Array(), c = PackedColorArray(), u = PackedVector2Array(), s = PackedVector2Array()}
	return surf[k]

## 收成网格，换上车内的材质。room 是挡光的三角面（车身、别的内饰），给了就烘遮蔽
func finish(room := PackedVector3Array()) -> ArrayMesh:
	if surf.has("solid"): _bake(room)
	var m := mesh()
	for i in m.get_surface_count():
		if m.surface_get_name(i) == "实体": m.surface_set_material(i, SURFACE)
	return m

## 每个顶点往外撒一把射线，看多少被挡住
func _bake(room: PackedVector3Array) -> void:
	var p: PackedVector3Array = surf.solid.p
	var n: PackedVector3Array = surf.solid.n
	var out := PackedVector2Array()
	out.resize(p.size())
	if room.is_empty():
		out.fill(Vector2(0, 0.8))
		surf.solid.s = out
		return
	var solid := TriangleMesh.new()
	solid.create_from_faces(p + room)
	var fan: Array[Vector3] = []
	for i in 28:   # 按余弦撒开的半球
		var r := sqrt((i + 0.5) / 28.0)
		var a := i * 2.399963
		fan.append(Vector3(cos(a) * r, sin(a) * r, sqrt(1.0 - r * r)))
	var known := {}
	for i in p.size():
		var key := Vector3i((p[i] * 400).round()) * 64 + Vector3i((n[i] * 6).round())
		if not known.has(key):
			var z := n[i]
			var x := (Vector3.UP if absf(z.y) < 0.9 else Vector3.RIGHT).cross(z).normalized()
			var y := z.cross(x)
			var open := 0.0
			for d in fan:
				var way := x * d.x + y * d.y + z * d.z
				var from := p[i] + z * 0.004
				var hit := solid.intersect_ray(from, way)
				if hit.is_empty(): open += 1.0
				else: open += 0.62 * smoothstep(0.06, 0.95, from.distance_to(hit.position))
			known[key] = clampf(open / fan.size() * 1.25, 0, 1)
		out[i] = Vector2(0, known[key])
	surf.solid.s = out

# ───────── 基本形状 ─────────
static func _ticks(h: float, r: float, n: int) -> PackedFloat32Array:
	var t := PackedFloat32Array()
	for k in [2, 1]: t.append(-(h - r) - r * tan(PI / 8 * k))
	for i in n + 1: t.append(lerpf(-(h - r), h - r, float(i) / n))
	for k in [1, 2]: t.append(h - r + r * tan(PI / 8 * k))
	return t

## 圆角方块，中心在原点，能捏。n 是三个方向各分几段；bend(点) 返回捏过的位置；paint(点, 法线) 返回 [材质, 颜色]
func blob(size: Vector3, r: float, n: Vector3i, paint: Callable, bend := Callable()) -> void:
	var h := size / 2
	r = minf(r, minf(h.x, minf(h.y, h.z)) * 0.98)
	var core := h - Vector3.ONE * r
	for axis in 3:
		var a := (axis + 1) % 3
		var b := (axis + 2) % 3
		var ta := _ticks(h[a], r, n[a])
		var tb := _ticks(h[b], r, n[b])
		for side: float in [-1, 1]:
			var flat := PackedVector3Array()
			var ps := PackedVector3Array()
			var ns := PackedVector3Array()
			for u in ta:
				for w in tb:
					var q := Vector3.ZERO
					q[axis] = h[axis] * side
					q[a] = u
					q[b] = w
					var inner := q.clamp(-core, core)
					var d := (q - inner).normalized()
					var at_ := inner + d * r
					flat.append(at_)
					if bend.is_valid():
						var o: Vector3 = bend.call(at_)
						var e := 0.0015
						var j := Basis((bend.call(at_ + Vector3(e, 0, 0)) - o) / e, (bend.call(at_ + Vector3(0, e, 0)) - o) / e, (bend.call(at_ + Vector3(0, 0, e)) - o) / e)
						if absf(j.determinant()) > 1e-5: d = (j.inverse().transposed() * d).normalized()
						at_ = o
					ps.append(at_)
					ns.append(d)
			var w := tb.size()
			for i in ta.size() - 1:
				for k in w - 1:
					var q0 := i * w + k
					var q1 := q0 + 1
					var q2 := q0 + w + 1
					var q3 := q0 + w
					var look: Array = paint.call((flat[q0] + flat[q2]) / 2, (ns[q0] + ns[q2]).normalized())
					patch(ps[q0], ps[q1], ps[q2], ps[q3], ns[q0], ns[q1], ns[q2], ns[q3], look[1], look[0])

## 软角方块
func pad(c: Vector3, size: Vector3, r: float, mat: int, col: Color, n := Vector3i.ONE) -> void:
	push(Transform3D(Basis.IDENTITY, c))
	blob(size, r, n, func(_p, _n): return [mat, col])
	pop()

## 参数曲面 f(u, v)，u、v 都是 0..1。toward 是大概朝哪边，用来定正反
func skin(f: Callable, nu: int, nv: int, mat: int, col: Color, toward: Vector3) -> void:
	var ps := PackedVector3Array()
	var ns := PackedVector3Array()
	var e := 0.004
	for i in nu + 1:
		for k in nv + 1:
			var u := float(i) / nu
			var w := float(k) / nv
			ps.append(f.call(u, w))
			var du: Vector3 = f.call(minf(u + e, 1), w) - f.call(maxf(u - e, 0), w)
			var dw: Vector3 = f.call(u, minf(w + e, 1)) - f.call(u, maxf(w - e, 0))
			var d := du.cross(dw).normalized()
			ns.append(d if d.dot(toward) >= 0 else -d)
	for i in nu:
		for k in nv:
			var q := i * (nv + 1) + k
			patch(ps[q], ps[q + 1], ps[q + nv + 2], ps[q + nv + 1], ns[q], ns[q + 1], ns[q + nv + 2], ns[q + nv + 1], col, mat)

## 顺着一串点缝一道线，n 是面朝哪儿
func thread(pts: Array, n: Vector3, col: Color, w := 0.0035) -> void:
	var far := 0.0
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var l := a.distance_to(b)
		if l < 1e-5: continue
		var side := n.cross(b - a).normalized() * w / 2
		var up := n * 0.0016
		quad(a - side + up, b - side + up, b + side + up, a + side + up, n, M_THREAD, col,
			PackedVector2Array([Vector2(far, 0), Vector2(far + l, 0), Vector2(far + l, 1), Vector2(far, 1)]))
		far += l

## 折线上取一点，拐弯处走圆
static func along(pts: Array, t: float) -> Vector2:
	var n := pts.size() - 1
	var i := clampi(floori(t * n), 0, n - 1)
	var f := t * n - i
	var a: Vector2 = pts[maxi(i - 1, 0)]
	var b: Vector2 = pts[i]
	var c: Vector2 = pts[i + 1]
	var d: Vector2 = pts[mini(i + 2, n)]
	return b.cubic_interpolate(c, a, d, f)

static func right_of(n: Vector3) -> Vector3:
	return n.cross(Vector3.UP).normalized() * -1.0 if absf(n.y) < 0.95 else Vector3.BACK

## 字，正面朝 n，size 是字高
func text(what: String, c: Vector3, n: Vector3, size: float, col: Color, mat := M_BACK, light := 1.0, up := Vector3.ZERO) -> void:
	var t := TextMesh.new()
	t.font = FONT
	t.text = what
	t.font_size = 32
	t.pixel_size = size / 24.0
	t.depth = 0.0
	t.curve_step = 6
	var x := right_of(n)
	if up == Vector3.ZERO: up = n.cross(x).normalized()
	else: x = up.cross(n).normalized()
	var a := t.get_mesh_arrays()
	if a.is_empty() or a[Mesh.ARRAY_VERTEX] == null: return
	var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ids = a[Mesh.ARRAY_INDEX]
	var many: int = ids.size() if ids != null and ids.size() else p.size()
	for i in many:
		var q := p[ids[i] if ids != null and ids.size() else i]
		v(c + x * q.x + up * q.y + n * 0.0008, n, col, mat, light)

func disc(o: Vector3, n: Vector3, r: float, mat: int, col: Color, light := 0.0, sides := 28) -> void:
	var x := right_of(n)
	var y := n.cross(x)
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		v(o, n, col, mat, light)
		v(o + (x * cos(a) + y * sin(a)) * r, n, col, mat, light)
		v(o + (x * cos(b) + y * sin(b)) * r, n, col, mat, light)

func ring(o: Vector3, n: Vector3, r: float, t: float, mat: int, col: Color, sides := 32) -> void:
	var x := right_of(n)
	var y := n.cross(x)
	var pts := []
	for i in sides + 1: pts.append(o + (x * cos(TAU * i / sides) + y * sin(TAU * i / sides)) * r)
	path(pts, t, 6, mat, col)

func plate(c: Vector3, n: Vector3, w: float, h: float, mat: int, col: Color, light := 0.0) -> void:
	var x := right_of(n) * w / 2
	var y := n.cross(x).normalized() * h / 2
	var uv := Vector2(light, 0)
	quad(c - x - y, c + x - y, c + x + y, c - x + y, n, mat, col, PackedVector2Array([uv, uv, uv, uv]))

# ───────── 座椅 ─────────
## at_ 是坐垫顶面正中，面朝 +X。look: main 皮色、insert 中间、stitch 缝线、mat 中间的料子。sport 时靠背连着头枕
func seat(at_: Vector3, w: float, look: Dictionary, sport: bool, recline: float, depth: float, back: float) -> void:
	var main: Color = look.main
	var insert: Color = look.insert
	var stitch: Color = look.stitch
	var fill: int = look.get("mat", M_PERF)
	var hw := w / 2
	var edge := 0.56
	push(Transform3D(Basis.IDENTITY, at_))
	# 滑轨、座盆
	for z: float in [-1, 1]:
		pad(Vector3(0, -0.185, z * (hw - 0.09)), Vector3(depth * 1.05, 0.02, 0.04), 0.006, M_SATIN, Color("6a6e74"))
		pad(Vector3(-0.02, -0.125, z * (hw + 0.002)), Vector3(depth * 0.8, 0.075, 0.035), 0.016, M_SOFT, BLACK, Vector3i(4, 1, 1))
	pad(Vector3(0, -0.13, 0), Vector3(depth * 0.86, 0.07, w * 0.86), 0.02, M_SOFT, BLACK)
	pad(Vector3(depth * 0.16, -0.115, -(hw + 0.024)), Vector3(0.1, 0.02, 0.016), 0.007, M_SATIN, STEEL)
	pad(Vector3(-depth * 0.2, -0.115, -(hw + 0.024)), Vector3(0.026, 0.055, 0.016), 0.007, M_SATIN, STEEL)
	# 坐垫：两边鼓、中间窝、前沿垂下去，中间横着压几道
	var bol := 0.062 if sport else 0.034
	var thick := 0.13
	var cushion := func(p: Vector3) -> Vector3:
		var s := absf(p.z) / hw
		var t := p.x / depth
		var k := clampf((p.y + thick / 2) / thick, 0, 1)
		var y := bol * smoothstep(edge, 0.80, s) * (1.0 - 0.5 * smoothstep(0.2, 0.5, t)) - 0.014 * (1 - smoothstep(0.0, edge, s))
		y -= 0.045 * smoothstep(0.26, 0.52, t) - 0.012 * smoothstep(-0.1, 0.3, t)
		if s < edge: y -= 0.007 * pow(absf(cos(PI * p.x / 0.075)), 14) * smoothstep(edge, edge - 0.08, s)
		y -= 0.010 * exp(-pow((s - edge) / 0.035, 2))
		return Vector3(p.x, p.y + y * k, p.z * (1.0 + 0.03 * k))
	push(Transform3D(Basis.IDENTITY, Vector3(0, -thick / 2, 0)))
	blob(Vector3(depth, thick, w), 0.045, Vector3i(24, 1, 20), func(p: Vector3, n: Vector3):
		return [fill, insert] if absf(p.z) < hw * edge and n.y > 0.4 else [M_HIDE, main], cushion)
	for z: float in [-1, 1]:
		for off: float in [-0.012, 0.012]:
			var line := []
			for i in 19: line.append(cushion.call(Vector3(lerpf(-depth * 0.42, depth * 0.44, i / 18.0), thick / 2, z * (hw * edge + off))))
			thread(line, Vector3.UP, stitch)
	pop()
	# 靠背
	push(Transform3D(Basis(Vector3.BACK, recline), Vector3(-depth / 2 + 0.03, -0.02, 0)))
	var tall := back + (0.24 if sport else 0.0)
	var bx := 0.13
	var lean := func(p: Vector3) -> Vector3:
		var q := (p.y + tall / 2) / tall
		var s := absf(p.z) / hw
		var k := clampf((p.x + bx / 2) / bx, 0, 1)
		var up := q * tall / back   # 1 是肩膀
		var x := (0.085 if sport else 0.042) * smoothstep(edge, 0.82, s) * smoothstep(-0.1, 0.25, up) * smoothstep(1.02, 0.62, up)
		x += 0.018 * exp(-pow((up - 0.28) / 0.2, 2)) * (1 - smoothstep(0.1, edge, s))
		if s < edge and up < 0.93: x -= 0.007 * pow(absf(cos(PI * p.y / 0.075)), 14) * smoothstep(edge, edge - 0.08, s)
		x -= 0.010 * exp(-pow((s - edge) / 0.035, 2)) * smoothstep(1.0, 0.9, up)
		var wide := lerpf(1.0, 0.90, smoothstep(0.55, 1.0, up))
		if sport: wide *= lerpf(1.0, 0.60, smoothstep(0.90, 1.12, up)) * lerpf(1.0, 0.86, smoothstep(1.15, 1.4, up))
		if sport: x += 0.022 * smoothstep(1.08, 1.25, up)
		return Vector3(p.x + x * k, p.y, p.z * wide)
	push(Transform3D(Basis.IDENTITY, Vector3(-0.045, tall / 2, 0)))
	blob(Vector3(bx, tall, w), 0.048, Vector3i(1, 32 if sport else 24, 20), func(p: Vector3, n: Vector3):
		return [fill, insert] if absf(p.z) < hw * edge and n.x > 0.4 and (p.y + tall / 2) < back * 0.95 else [M_HIDE, main], lean)
	for z: float in [-1, 1]:
		for off: float in [-0.012, 0.012]:
			var line := []
			for i in 21: line.append(lean.call(Vector3(bx / 2, lerpf(-tall / 2 + 0.06, -tall / 2 + back * 0.93, i / 20.0), z * (hw * edge + off))))
			thread(line, Vector3.RIGHT, stitch)
	if sport:
		for z: float in [-1, 1]:   # 穿安全带的孔
			var c: Vector3 = lean.call(Vector3(bx / 2, -tall / 2 + back * 1.03, z * 0.075))
			pad(c, Vector3(0.012, 0.055, 0.05), 0.005, M_PIANO, BLACK)
			pad(c + Vector3(0.004, 0, 0), Vector3(0.008, 0.036, 0.032), 0.003, M_SOFT, Color("08080a"))
	pop()
	# 背壳
	pad(Vector3(-0.118, back * 0.47, 0), Vector3(0.022, back * 0.86, w * 0.84), 0.010, M_CARBON if sport else M_SOFT, Color("2b2d33"), Vector3i(1, 4, 4))
	if not sport:
		for z: float in [-0.07, 0.07]: tube(Vector3(-0.045, back - 0.03, z), Vector3(-0.04, back + 0.07, z), 0.006, 0.006, 10, M_SATIN, STEEL)
		push(Transform3D(Basis(Vector3.BACK, -0.08), Vector3(-0.035, back + 0.135, 0)))
		blob(Vector3(0.10, 0.16, w * 0.54), 0.045, Vector3i(2, 6, 8), func(_p, _n): return [M_HIDE, main],
			func(p: Vector3): return p + Vector3(-0.018 * pow(p.z / (w * 0.27), 2), 0, 0))
		thread([Vector3(0.051, 0.0, -w * 0.2), Vector3(0.053, 0.0, 0), Vector3(0.051, 0.0, w * 0.2)], Vector3.RIGHT, stitch)
		pop()
	pop()
	pop()

## 收着的安全带，加上座位边的插扣。top 是导向环，low 是地上的固定点，side 是插扣在哪边（+1 往 +Z）
func belt(top: Vector3, low: Vector3, buckle: Vector3, col := Color("34363b")) -> void:
	pad(top, Vector3(0.05, 0.05, 0.024), 0.01, M_SOFT, BLACK)
	pad(top + Vector3(0, -0.012, 0), Vector3(0.056, 0.012, 0.034), 0.005, M_SATIN, STEEL)
	var d := (low - top).normalized()
	var x := d.cross(Vector3.BACK).normalized() * 0.023
	for z: float in [-1, 1]:
		quad(top - x + Vector3(0, 0, z * 0.001), top + x + Vector3(0, 0, z * 0.001), low + x + Vector3(0, 0, z * 0.001), low - x + Vector3(0, 0, z * 0.001), Vector3(0, 0, z), M_WEB, col)
	var tongue := top.lerp(low, 0.42)
	pad(tongue, Vector3(0.06, 0.028, 0.012), 0.005, M_SOFT, BLACK)
	pad(tongue + Vector3(0.035, -0.012, 0), Vector3(0.036, 0.022, 0.004), 0.0018, M_SATIN, STEEL)
	tube(buckle + Vector3(-0.02, -0.1, 0), buckle, 0.008, 0.008, 8, M_SOFT, BLACK)
	pad(buckle, Vector3(0.036, 0.07, 0.026), 0.008, M_SOFT, BLACK)
	pad(buckle + Vector3(0, 0.032, 0), Vector3(0.024, 0.012, 0.018), 0.004, M_SOFT, Color("c8352a"))

# ───────── 仪表台 ─────────
## 一段仪表台的皮：pts 是侧面看的轮廓 (x, y)，z0..z1 横着拉过去；wide 是半宽，wrap 是两头往车里弯多少
func run(pts: Array, z0: float, z1: float, wide: float, wrap: float, mat: int, col: Color, nz := 24) -> void:
	skin(func(u, w):
		var q := along(pts, u)
		var z := lerpf(z0, z1, w)
		return Vector3(q.x - wrap * pow(absf(z) / wide, 3), q.y, z), maxi(3, (pts.size() - 1) * 4), nz, mat, col, Vector3(-1, 0.4, 0))

func seam_along(q: Vector2, z0: float, z1: float, wide: float, wrap: float, n: Vector3, col: Color) -> void:
	var line := []
	for i in 33:
		var z := lerpf(z0, z1, i / 32.0)
		line.append(Vector3(q.x - wrap * pow(absf(z) / wide, 3), q.y, z))
	thread(line, n, col)

## 表盘。面朝 -X，nums 是一圈数字，red 是从第几成开始红。指针另做，转角见 车内饰.gd
func dial(o: Vector3, r: float, nums: Array, unit: String, red := 2.0, face := Color("e9f1fa")) -> void:
	var n := Vector3.LEFT
	disc(o, n, r * 1.08, M_SOFT, Color("0d0e11"), 0, 36)
	ring(o + n * 0.003, n, r * 1.09, 0.0045, M_SATIN, STEEL, 36)
	var steps := (nums.size() - 1) * 5
	for i in steps + 1:
		var t := float(i) / steps
		var a := deg_to_rad(-135.0 + 270.0 * t)
		var d := Vector3(0, cos(a), sin(a))
		var side := Vector3(0, -sin(a), cos(a)) * (0.0016 if i % 5 == 0 else 0.0008)
		var from := o + n * 0.0015 + d * r * (0.82 if i % 5 == 0 else 0.90)
		var to := o + n * 0.0015 + d * r * 0.98
		var uv := Vector2(1.2, 0)
		quad(from - side, from + side, to + side, to - side, n, M_BACK, Color("ff4a30") if t >= red else face, PackedVector2Array([uv, uv, uv, uv]))
	for i in nums.size():
		var a := deg_to_rad(-135.0 + 270.0 * i / (nums.size() - 1))
		text(str(nums[i]), o + n * 0.0015 + Vector3(0, cos(a), sin(a)) * r * 0.66, n, r * (0.17 if nums.size() < 11 else 0.14), face, M_BACK, 1.1)
	if unit: text(unit, o + n * 0.0015 + Vector3(0, -r * 0.42, 0), n, r * 0.13, Shaper.dim(face, 0.75), M_BACK, 0.9)

## 指针，原点在轴上，朝上就是半程
func needle(r: float, col := Color("ff5a34")) -> void:
	var x := -0.006
	var uv := Vector2(1.6, 0)
	for d: float in [-1, 1]:
		quad(Vector3(x, -r * 0.16, 0), Vector3(x + 0.001, -r * 0.16, d * 0.0028), Vector3(x + 0.001, r * 0.86, d * 0.0007), Vector3(x, r * 0.86, 0), Vector3(-1, 0, d * 0.4).normalized(), M_LCD, col, PackedVector2Array([uv, uv, uv, uv]))
	tube(Vector3(0, 0, 0), Vector3(-0.011, 0, 0), r * 0.13, r * 0.11, 20, M_SOFT, Color("17181b"), true)

## 表上头的遮光罩：一截半圆拱，x0 是朝人的一沿，x1 是里头
func hood(c: Vector3, x0: float, x1: float, w: float, h: float, mat: int, col: Color, stitch: Color) -> void:
	var arch := func(u: float, k: float) -> Vector3:
		var a := PI * u
		return Vector3(0, c.y + pow(sin(a), 0.62) * h * k, c.z - signf(cos(a)) * pow(absf(cos(a)), 0.75) * w * k)
	skin(func(u, w_): return arch.call(u, 1.0) + Vector3(lerpf(x0, x1, w_), -0.03 * w_ * w_, 0), 26, 5, mat, col, Vector3(0, 1, 0))
	skin(func(u, w_): return arch.call(u, 0.90) + Vector3(lerpf(x0, x1, w_), -0.03 * w_ * w_, 0), 26, 3, M_SOFT, Color("121316"), Vector3(0, -1, 0))
	var lip := []
	var line := []
	for i in 27:
		lip.append(arch.call(i / 26.0, 0.95) + Vector3(x0, 0, 0))
		if i > 2 and i < 24: line.append(arch.call(i / 26.0, 1.004) + Vector3(x0 + 0.02, 0.001, 0))
	path(lip, h * 0.05 + 0.002, 8, mat, col)
	thread(line, Vector3.UP, stitch)

## 圆出风口，面朝 -X
func turbine(o: Vector3, r: float, trim: Color) -> void:
	var n := Vector3.LEFT
	disc(o + n * 0.001, n, r, M_SOFT, Color("0b0c0e"))
	ring(o + n * 0.004, n, r, 0.006, M_SATIN, trim, 32)
	for i in 9:
		var a := TAU * i / 9
		var d := Vector3(0, cos(a), sin(a))
		var side := Vector3(-0.006, -sin(a) * 0.006, cos(a) * 0.006)
		quad(o + n * 0.003 + d * r * 0.26 - side, o + n * 0.003 + d * r * 0.26 + side, o + n * 0.003 + d * r * 0.94 + side, o + n * 0.003 + d * r * 0.94 - side, Vector3(-1, -sin(a), cos(a)).normalized(), M_SOFT, Color("3a3d43"))
	tube(o, o + n * 0.012, r * 0.27, r * 0.22, 18, M_SATIN, trim, true)

## 方出风口，面朝 -X
func louver(c: Vector3, w: float, h: float, trim: Color) -> void:
	pad(c + Vector3(0.004, 0, 0), Vector3(0.014, h + 0.014, w + 0.014), 0.006, M_SATIN, trim)
	plate(c + Vector3(-0.0035, 0, 0), Vector3.LEFT, w, h, M_SOFT, Color("0b0c0e"))
	for i in 5:
		push(Transform3D(Basis(Vector3.BACK, 0.35), c + Vector3(-0.007, -h / 2 + h * (i + 0.5) / 5, 0)))
		pad(Vector3.ZERO, Vector3(0.012, 0.0025, w * 0.97), 0.001, M_SOFT, Color("3a3d43"))
		pop()
	pad(c + Vector3(-0.013, 0, 0), Vector3(0.008, 0.014, 0.012), 0.003, M_SATIN, trim)

## 旋钮，朝 -X
func knob(o: Vector3, r: float, trim: Color) -> void:
	tube(o, o + Vector3(-0.018, 0, 0), r, r * 0.9, 24, M_SATIN, trim, true)
	for i in 12:
		var a := TAU * i / 12
		var d := Vector3(0, cos(a), sin(a)) * r
		tube(o + d * 0.99, o + Vector3(-0.017, 0, 0) + d * 0.92, 0.0012, 0.0012, 4, M_SOFT, BLACK)
	plate(o + Vector3(-0.0186, r * 0.6, 0), Vector3.LEFT, 0.002, r * 0.5, M_BACK, Color.WHITE, 1.4)

func key(c: Vector3, n: Vector3, w: float, h: float, what: String, col := Color("dfe6ee")) -> void:
	var x := right_of(n)
	push(Transform3D(Basis(n, n.cross(x), x), c))
	pad(Vector3.ZERO, Vector3(0.008, h, w), 0.0025, M_PIANO, Color("202227"))
	pop()
	if what: text(what, c + n * 0.0042, n, h * 0.52, col)

# ───────── 门板 ─────────
## 门里侧。贴在 z 处，inward 是朝车里的方向；x0..x1、y0..y1 是门板范围
func door_card(x0: float, x1: float, y0: float, y1: float, z: float, inward: float, look: Dictionary) -> void:
	var l := x1 - x0
	var h := y1 - y0
	var arm := 0.50   # 扶手在门板的几成高
	var bulge := func(x: float, y: float) -> float:
		var a := (x - x0) / l
		var b := (y - y0) / h
		var d := 0.012 + 0.010 * smoothstep(0.86, 1.0, b)
		d += 0.050 * exp(-pow((b - arm) / 0.085, 4)) * smoothstep(0.03, 0.16, a) * smoothstep(0.93, 0.72, a)
		d += 0.022 * exp(-pow((b - 0.13) / 0.12, 4)) * smoothstep(0.1, 0.2, a) * smoothstep(0.72, 0.62, a)
		return d - 0.010 * smoothstep(0.03, 0.0, a) - 0.010 * smoothstep(0.97, 1.0, a)
	var n := Vector3(0, 0, inward)
	for q in [[0.0, 0.30, M_SOFT, look.low], [0.30, 0.62, M_HIDE, look.main], [0.62, 0.86, look.get("mat", M_PERF), look.insert], [0.86, 1.0, M_SOFT, look.top]]:
		skin(func(u, w): return Vector3(lerpf(x0, x1, w), y0 + h * lerpf(q[0], q[1], u), z + inward * bulge.call(lerpf(x0, x1, w), y0 + h * lerpf(q[0], q[1], u))), 9, 30, q[2], q[3], n)
	for b: float in [0.635, 0.845]:
		var line := []
		for i in 25:
			var x := lerpf(x0 + 0.03, x1 - 0.03, i / 24.0)
			line.append(Vector3(x, y0 + h * b, z + inward * bulge.call(x, y0 + h * b)))
		thread(line, n, look.stitch)
	# 氛围灯、饰条
	var strip := []
	for i in 21:
		var x := lerpf(x0 + 0.05, x1 - 0.05, i / 20.0)
		strip.append(Vector3(x, y0 + h * 0.86, z + inward * (bulge.call(x, y0 + h * 0.86) + 0.001)))
	path(strip, 0.0032, 6, M_SATIN, look.trim)
	for i in 20:
		var a: Vector3 = strip[i] + Vector3(0, -0.006, inward * 0.0012)
		var b: Vector3 = strip[i + 1] + Vector3(0, -0.006, inward * 0.0012)
		var uv := Vector2(1.1, 0)
		quad(a - Vector3(0, 0.0016, 0), b - Vector3(0, 0.0016, 0), b + Vector3(0, 0.0016, 0), a + Vector3(0, 0.0016, 0), n, M_BACK, look.glow, PackedVector2Array([uv, uv, uv, uv]))
	# 开门把手
	var hx := x1 - l * 0.17
	var hy := y0 + h * 0.74
	pad(Vector3(hx, hy, z + inward * 0.014), Vector3(0.115, minf(0.045, h * 0.13), 0.010), 0.005, M_SOFT, Color("0f1013"))
	pad(Vector3(hx, hy, z + inward * 0.026), Vector3(0.09, minf(0.018, h * 0.06), 0.010), 0.005, M_SATIN, look.trim)
	# 车窗按钮，嵌在扶手上
	var ax := x0 + l * 0.60
	var top := z + inward * 0.050
	pad(Vector3(ax, y0 + h * (arm + 0.075) + 0.004, top), Vector3(0.11, 0.008, 0.03), 0.003, M_PIANO, BLACK)
	for i in 2: pad(Vector3(ax - 0.022 + i * 0.044, y0 + h * (arm + 0.075) + 0.010, top), Vector3(0.026, 0.007, 0.016), 0.003, M_SATIN, Color("5a5e66"))
	# 喇叭网：一圈圈小孔
	var sr := minf(0.062, h * 0.17)
	var o := Vector3(x1 - l * 0.13, y0 + h * 0.24, z + inward * (bulge.call(x1 - l * 0.13, y0 + h * 0.24) + 0.003))
	disc(o, n, sr, M_SOFT, Color("2c2e33"))
	ring(o, n, sr, 0.003, M_SATIN, look.trim, 28)
	for k in range(1, 5):
		for i in k * 6:
			var a := TAU * i / (k * 6)
			disc(o + n * 0.0008 + Vector3(cos(a), sin(a), 0) * sr * k / 5.0, n, sr * 0.055, M_SOFT, Color("060607"), 0, 6)

# ───────── 方向盘 ─────────
## 面朝 -X，圆心在原点
func wheel(r: float, look: Dictionary, flat: bool) -> void:
	var rim := func(a: float) -> Vector3:
		var p := Vector3(0, cos(a), sin(a)) * r
		if flat: p.y = maxf(p.y, -r * 0.80)
		return p
	var last := []
	for i in 65: last.append(rim.call(TAU * i / 64))
	path(last, 0.0155, 12, M_HIDE, look.main)
	for side: float in [-1, 1]:   # 三点九点的握把换一种皮
		var grip := []
		for i in 13: grip.append(rim.call(side * lerpf(0.75, 1.75, i / 12.0)))
		path(grip, 0.0172, 12, M_PERF, look.insert)
	var line := []
	for i in 65: line.append(rim.call(TAU * i / 64) * 0.93 + Vector3(-0.012, 0, 0))
	thread(line, Vector3.LEFT, look.stitch)
	pad(Vector3(-0.001, r, 0), Vector3(0.034, 0.034, 0.012), 0.006, M_HIDE, look.stitch)   # 正中的标记
	# 辐条
	for side: float in [-1, 1]:
		blob_between(Vector3(0.012, -0.004, side * 0.045), Vector3(0.004, 0.0, side * (r - 0.008)), 0.016, 0.046, M_PIANO, BLACK)
		blob_between(Vector3(0.008, 0.012, side * 0.05), Vector3(0.0, 0.016, side * (r - 0.012)), 0.010, 0.008, M_SATIN, look.trim)
		for i in 2:
			for k in 2: key(Vector3(-0.003, -0.012 + i * 0.016, side * (r * 0.52 + k * 0.024)), Vector3.LEFT, 0.020, 0.012, [["－", "＋"], ["◀", "▶"]][i][k] if side > 0 else [["R", "V"], ["M", "OK"]][i][k])
	for side: float in [-1, 1]:
		blob_between(Vector3(0.012, -0.045, side * 0.018), Vector3(0.002, -r * (0.80 if flat else 0.97) + 0.006, side * 0.026), 0.012, 0.016, M_SATIN, look.trim)
	# 气囊盖
	blob(Vector3(0.05, 0.115, 0.135), 0.022, Vector3i(1, 6, 6), func(_p, _n): return [M_HIDE, look.main],
		func(p: Vector3): return Vector3(p.x - 0.010 * (1 - pow(p.y / 0.06, 2)) * (1 - pow(p.z / 0.07, 2)), p.y, p.z * (1.0 + p.y * 2.2)))
	ring(Vector3(-0.037, 0.004, 0), Vector3.LEFT, 0.019, 0.0024, M_SATIN, STEEL, 24)
	for side: float in [-1, 1]: tube(Vector3(-0.037, -0.006, side * 0.011), Vector3(-0.037, 0.014, 0), 0.0022, 0.0022, 6, M_SATIN, STEEL)
	# 背后的换挡拨片和转向柱
	for side: float in [-1, 1]:
		if flat: pad(Vector3(0.030, 0.03, side * r * 0.66), Vector3(0.005, 0.105, 0.045), 0.002, M_SATIN, look.trim, Vector3i(1, 2, 1))
		if flat: text("+" if side > 0 else "-", Vector3(0.027, 0.055, side * r * 0.66), Vector3.LEFT, 0.018, BLACK, M_SOFT)
	tube(Vector3(0.02, 0, 0), Vector3(0.10, 0, 0), 0.036, 0.044, 20, M_SOFT, BLACK)

## 两点之间一根扁圆条，t 厚（沿 X）、h 高
func blob_between(a: Vector3, b: Vector3, t: float, h: float, mat: int, col: Color) -> void:
	var d := b - a
	var z := d.normalized()
	var y := z.cross(Vector3.RIGHT).normalized()
	push(Transform3D(Basis(y.cross(z), y, z), (a + b) / 2))
	blob(Vector3(t, h, d.length()), minf(t, h) * 0.45, Vector3i(1, 1, 3), func(_p, _n): return [mat, col])
	pop()

## 拨杆，原点在转向柱边上，往 side 那边伸
func stalk(side: float, look: Dictionary) -> void:
	tube(Vector3.ZERO, Vector3(-0.02, 0.012, side * 0.095), 0.0075, 0.0065, 12, M_SOFT, BLACK)
	pad(Vector3(-0.022, 0.0135, side * 0.112), Vector3(0.018, 0.018, 0.040), 0.007, M_SOFT, BLACK)
	pad(Vector3(-0.0225, 0.014, side * 0.131), Vector3(0.019, 0.019, 0.005), 0.002, M_SATIN, look.trim)
	plate(Vector3(-0.0318, 0.0135, side * 0.112), Vector3.LEFT, 0.012, 0.0035, M_BACK, Color.WHITE, 1.2)

## 踏板，原点在上头的轴上，板子垂在下面 drop 处
func pedal(w: float, h: float, drop: float, trim: Color) -> void:
	tube(Vector3.ZERO, Vector3(-0.05, -drop + h * 0.5, 0), 0.008, 0.007, 10, M_SATIN, Color("55585e"))
	push(Transform3D(Basis(Vector3.BACK, -0.35), Vector3(-0.055, -drop, 0)))
	pad(Vector3.ZERO, Vector3(0.010, h, w), 0.004, M_SATIN, trim)
	for i in 4: pad(Vector3(-0.006, h * (-0.33 + i * 0.22), 0), Vector3(0.006, h * 0.10, w * 0.78), 0.0025, M_SOFT, BLACK)
	pop()

## 挡把，原点在座上
func lever(tall: float, auto: bool, look: Dictionary) -> void:
	tube(Vector3.ZERO, Vector3(0, tall, 0), 0.0075, 0.006, 14, M_SATIN, STEEL)
	if auto:
		push(Transform3D(Basis.IDENTITY, Vector3(0, tall, 0)))
		blob(Vector3(0.050, 0.085, 0.042), 0.018, Vector3i(3, 4, 3), func(p: Vector3, _n): return [M_SATIN, look.trim] if p.y < -0.026 else [M_HIDE, look.main],
			func(p: Vector3): return Vector3(p.x * (1.0 + p.y * 5.0) - 0.008 * p.y / 0.04, p.y, p.z * (1.0 + p.y * 2.0)))
		thread([Vector3(-0.030, -0.018, 0), Vector3(-0.036, 0.01, 0), Vector3(-0.037, 0.03, 0)], Vector3.LEFT, look.stitch)
		pop()
	else:
		ell(Vector3(0, tall + 0.012, 0), Vector3(0.025, 0.027, 0.025), 22, 14, M_WOOD, look.wood)
		text("1 3 5", Vector3(0, tall + 0.0405, -0.004), Vector3.UP, 0.006, Color("f3ecd8"), M_SOFT, 0, Vector3.RIGHT)
		text("2 4 R", Vector3(-0.009, tall + 0.0395, -0.004), Vector3.UP, 0.006, Color("f3ecd8"), M_SOFT, 0, Vector3.RIGHT)

## 皮防尘套，原点在台面上
func boot(col: Color, stitch: Color, r := 0.05, tall := 0.062) -> void:
	skin(func(u, w):
		var a: float = w * TAU
		var k := pow(1.0 - u, 0.7)
		var rr := lerpf(0.012, r, k) * (1.0 + 0.07 * cos(a * 4) * sin(u * PI))
		return Vector3(cos(a) * rr * 1.15, u * tall, sin(a) * rr * 0.85), 8, 28, M_HIDE, col, Vector3(0, 0.02, 0))
	ring(Vector3(0, 0.002, 0), Vector3.UP, r * 1.02, 0.005, M_SATIN, STEEL, 28)

func handbrake(look: Dictionary) -> void:
	blob_tube([Vector3(0.02, 0, 0), Vector3(-0.09, 0.012, 0)], 0.012, M_SATIN, Color("55585e"))
	blob_tube([Vector3(-0.085, 0.012, 0), Vector3(-0.15, 0.018, 0), Vector3(-0.215, 0.020, 0)], 0.0165, M_HIDE, look.main)
	thread([Vector3(-0.09, 0.0285, 0), Vector3(-0.15, 0.0345, 0), Vector3(-0.21, 0.0365, 0)], Vector3.UP, look.stitch)
	tube(Vector3(-0.215, 0.020, 0), Vector3(-0.232, 0.021, 0), 0.008, 0.007, 14, M_SATIN, STEEL, true)

func blob_tube(pts: Array, r: float, mat: int, col: Color) -> void: path(pts, r, 14, mat, col)

## 后视镜壳，镜面朝 -X；镜面本身另放一块
func mirror_shell(w: float, h: float) -> void:
	tube(Vector3(0.05, 0.085, 0), Vector3(0.018, 0.0, 0), 0.007, 0.009, 12, M_SOFT, BLACK)
	blob(Vector3(0.034, h + 0.016, w + 0.016), 0.014, Vector3i(1, 2, 8), func(_p, _n): return [M_PIANO, BLACK],
		func(p: Vector3): return p + Vector3(0.010 * (1 - pow(p.z / (w / 2 + 0.01), 2)) * float(p.x > 0), 0, 0))
	pad(Vector3(-0.012, -h / 2 - 0.012, 0), Vector3(0.014, 0.012, 0.03), 0.004, M_SOFT, BLACK)

## 遮阳板，原点在转轴上，板子收着时往 -X 伸
func visor(w: float, deep: float, col: Color, stitch: Color) -> void:
	tube(Vector3(0, 0, -w / 2 - 0.02), Vector3(0, 0, w / 2 + 0.02), 0.005, 0.005, 10, M_SATIN, STEEL)
	pad(Vector3(-deep / 2, -0.004, 0), Vector3(deep, 0.016, w), 0.0075, M_LINER, col, Vector3i(3, 1, 5))
	pad(Vector3(-deep * 0.52, -0.0135, 0), Vector3(deep * 0.52, 0.004, w * 0.42), 0.0018, M_SOFT, Shaper.dim(col, 0.8))
	var e := Vector3(-deep + 0.012, -0.0122, 0)
	thread([e + Vector3(0, 0, -w * 0.46), e, e + Vector3(0, 0, w * 0.46)], Vector3.DOWN, stitch)

## 拨动开关，原点在面板上，往上翘
func toggle(cap: Color) -> void:
	tube(Vector3.ZERO, Vector3(0, 0.034, 0), 0.0042, 0.0032, 12, M_SATIN, STEEL)
	ell(Vector3(0, 0.036, 0), Vector3(0.006, 0.006, 0.006), 14, 9, M_SATIN, cap)

## 纸杯咖啡，原点在杯底
func cup() -> void:
	lathe(Vector3.ZERO, [Vector2(0.0, 0.001), Vector2(0.026, 0.001), Vector2(0.034, 0.092)], 24, M_SOFT, Color("e9e2d2"))
	lathe(Vector3.ZERO, [Vector2(0.0295, 0.030), Vector2(0.0330, 0.068)], 24, M_CARPET, Color("a9794c"))
	lathe(Vector3.ZERO, [Vector2(0.036, 0.090), Vector2(0.036, 0.098), Vector2(0.031, 0.104), Vector2(0.0, 0.103)], 24, M_SOFT, Color("5a3a28"))

## 中央通道：两侧包皮，前高后低。c 是中心
func blob_console(c: Vector3, size: Vector3, look: Dictionary) -> void:
	push(Transform3D(Basis.IDENTITY, c))
	blob(size, 0.022, Vector3i(10, 3, 5), func(_p, n: Vector3): return [M_SOFT, look.low] if n.y > 0.6 else [M_HIDE, look.main])
	pop()
	for d: float in [-1, 1]: thread([c + Vector3(-size.x * 0.45, size.y * 0.30, d * size.z / 2), c + Vector3(size.x * 0.40, size.y * 0.30, d * size.z / 2)], Vector3(0, 0, d), look.stitch)
