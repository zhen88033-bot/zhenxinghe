extends Shaper
## 能开的车的弧面车身：给几条控制线，拼出连续的侧面、肩线、引擎盖，灯、格栅、饰条都贴着这张面走。
## 车头朝 +X，单位米。皮卡.gd、跑车.gd 用它；切车门的 cut() 消防车也用。
var ends := Vector2(-2.13, 2.15)    ## 车尾、车头
var tops := []                      ## [x, 肩高] 肩线
var decks := []                     ## [x, 中线高] 引擎盖、后盖中间的高度
var wides := []                     ## [x, 半宽]
var sides := []                     ## [y, 半宽打几折] 侧面的起伏
var nose := []                      ## [y, 往里缩多少] 车头侧影
var rump := []
var round_front := 4.0              ## 俯视时车头两角多方，越大越方
var round_rear := 5.0
var base := 0.23                    ## 下沿离地
var axles := [-1.31, 1.31]
var hub := 0.33                     ## 轮心高
var arch := 0.365                   ## 轮拱半径
var flare := 0.03                   ## 轮拱往外鼓多少
var lip := Vector2(0.10, 0.07)      ## 肩部圆角：横、竖
var crown := Vector2(0.35, 0.80)    ## 肩高在这段横向距离里落到中线高
var holes := []                     ## [x0, x1, 里沿] 敞开的地方：座舱、货斗
var paint := Color.WHITE
var under := Color("191b23")        ## 下沿那一圈
const M := 12
const A := 7
const D := 5
const E := 9

static func curve(q: Array, x: float) -> float:
	if x <= q[0][0]: return q[0][1]
	for i in q.size() - 1:
		if x > q[i + 1][0]: continue
		var a: Array = q[maxi(i - 1, 0)]
		var b: Array = q[i]
		var c: Array = q[i + 1]
		var d: Array = q[mini(i + 2, q.size() - 1)]
		var h: float = c[0] - b[0]
		var mid: float = (c[1] - b[1]) / h
		var m0: float = (c[1] - a[1]) / maxf(c[0] - a[0], 1e-4)
		var m1: float = (d[1] - b[1]) / maxf(d[0] - b[0], 1e-4)
		m0 = 0.0 if m0 * mid <= 0 else signf(m0) * minf(absf(m0), 2.5 * absf(mid))
		m1 = 0.0 if m1 * mid <= 0 else signf(m1) * minf(absf(m1), 2.5 * absf(mid))
		var u: float = (x - b[0]) / h
		var v_ := u * u
		var w := v_ * u
		return b[1] * (2 * w - 3 * v_ + 1) + m0 * h * (w - 2 * v_ + u) + c[1] * (3 * v_ - 2 * w) + m1 * h * (w - v_)
	return q[-1][1]

func _swell(x: float) -> float:
	var near := 9.0
	for a: float in axles: near = minf(near, absf(x - a))
	return 1.0 - smoothstep(arch * 0.35, arch * 1.65, near)

func _plan(x: float) -> float:
	var xm := (ends.x + ends.y) / 2
	var u := absf((x - xm) / ((ends.y - ends.x) / 2))
	var n := round_front if x > xm else round_rear
	return curve(wides, x) * pow(maxf(0.0, 1 - pow(minf(u, 0.9985), n)), 1 / n)

func _bottom(x: float) -> float:
	var y := base
	for a: float in axles:
		var dx := absf(x - a)
		if dx < arch + 0.0005: y = maxf(y, hub + sqrt(maxf(0, arch * arch - dx * dx)))
	return y

func _back(x: float, y: float) -> float:
	var f := 1 - smoothstep(0.0, 0.55, ends.y - x)
	var r := 1 - smoothstep(0.0, 0.55, x - ends.x)
	return (-curve(nose, y) * f if f > 0 and nose else 0.0) + (curve(rump, y) * r if r > 0 and rump else 0.0)

## 侧面：高 y 处离中线多远
func side_z(x: float, y: float) -> float:
	var z := _plan(x) * curve(sides, y)
	var d := 9.0
	for a: float in axles: d = minf(d, Vector2(x - a, y - hub).length() - arch)
	return z + flare * exp(-pow(maxf(d, 0) / (arch * 0.42), 2)) * _plan(x) / curve(wides, x)

func side_at(x: float, y: float, d: float, lift := 0.0) -> Vector3:
	var e := 0.006
	var p := Vector3(x + _back(x, y), y, side_z(x, y) * d)
	if lift == 0: return p
	return p + side_n(x, y, d) * lift

func side_n(x: float, y: float, d: float) -> Vector3:
	var e := 0.008
	var dx := side_at(x + e, y, 1) - side_at(x - e, y, 1)
	var dy := side_at(x, y + e, 1) - side_at(x, y - e, 1)
	var n := dx.cross(dy).normalized()
	if n.z < 0: n = -n
	return Vector3(n.x, n.y, n.z * d)

## 肩部圆角到了车头车尾收窄的地方跟着缩，不然中间会挤出两个疙瘩
func _lip(x: float) -> Vector2: return lip * smoothstep(0.20, 0.85, _plan(x) / curve(wides, x))

func _shoulder(x: float) -> float: return curve(tops, x) + 0.0

## 上面：离中线 z 处多高
func top_y(x: float, z: float) -> float:
	var t := _shoulder(x)
	var r := _lip(x)
	var zs := side_z(x, t - r.y)
	z = absf(z)
	var c := zs - r.x
	if z > c:
		var k := clampf((z - c) / maxf(r.x, 1e-4), 0, 1)
		return t - r.y + r.y * sqrt(maxf(0, 1 - k * k))
	var k2 := smoothstep(crown.x, crown.y, z / (curve(wides, x) * 0.9))
	return lerpf(curve(decks, x), t, k2)

func top_at(x: float, z: float, lift := 0.0) -> Vector3:
	var y := top_y(x, z)
	var p := Vector3(x + _back(x, y), y, z)
	if lift == 0: return p
	var e := 0.01
	var n := (Vector3(0, top_y(x, z + e) - top_y(x, z - e), 2 * e)).cross(Vector3(2 * e, top_y(x + e, z) - top_y(x - e, z), 0)).normalized()
	return p + (n if n.y > 0 else -n) * lift

## 车头（1）、车尾（-1）迎面看去，横 z、高 y 处的点
func face_at(end: int, z: float, y: float, lift := 0.0) -> Vector3:
	var p := _face(end, z, y)
	if lift == 0: return p
	var e := 0.008
	var n := (_face(end, z + e, y) - _face(end, z - e, y)).cross(_face(end, z, y + e) - _face(end, z, y - e)).normalized()
	return p + (n if n.x * end > 0 else -n) * lift

func _face(end: int, z: float, y: float) -> Vector3:
	var xm := (ends.x + ends.y) / 2
	var l := (ends.y - ends.x) / 2
	var n := round_front if end > 0 else round_rear
	var x: float = ends.y - 0.1 if end > 0 else ends.x + 0.1
	for i in 3:   # 半宽随 x 变，迭代两下
		var w := curve(wides, x) * curve(sides, y)
		x = xm + end * l * pow(maxf(0.0, 1 - pow(minf(absf(z) / w, 0.999), n)), 1 / n)
	return Vector3(x + _back(x, y), y, z)

func _zin(x: float) -> float:
	for h: Array in holes:
		if x > h[0] - 0.001 and x < h[1] + 0.001: return h[2]
	return 0.0

func _row(x: float) -> PackedVector3Array:
	var r := PackedVector3Array()
	var t := _shoulder(x)
	var e := _lip(x)
	var ys := t - e.y
	var yb := minf(_bottom(x), ys - 0.004)
	for k in M + 1: r.append(side_at(x, lerpf(yb, ys, float(k) / M), 1))
	var zs := side_z(x, ys)
	for k in range(1, A + 1):
		var a := PI / 2 * k / A
		var y := ys + e.y * sin(a)
		r.append(Vector3(x + _back(x, y), y, zs - e.x * (1 - cos(a))))
	var c := maxf(zs - e.x, 0.0)
	var mid := 0.0
	for h: Array in holes: mid = maxf(mid, h[2])
	if mid == 0.0: mid = 0.42
	mid = minf(mid, c)
	for k in range(1, D + 1): r.append(top_at(x, lerpf(c, mid, float(k) / D)))
	for k in range(1, E + 1): r.append(top_at(x, lerpf(mid, 0, float(k) / E)))
	return r

## 整张车身面。cuts 是另外要有竖边的地方（敞口两头、车门前后缝）
func hull(cuts := []) -> void:
	var xs := cuts.duplicate()
	var n := ceili((ends.y - ends.x) / 0.07)
	for i in n + 1: xs.append(lerpf(ends.x, ends.y, float(i) / n))
	for i in 12:
		var u := 0.20 * pow(i / 11.0, 2.2)
		xs.append_array([ends.x + u, ends.y - u])
	for a: float in axles:
		for i in 29: xs.append(a + arch * cos(PI * i / 28))
		for q: float in [-1, 1]: xs.append(a + q * (arch + 0.0012))
	for h: Array in holes: xs.append_array([h[0], h[1]])
	xs.sort()
	var keep := []
	for x: float in xs:
		if keep.is_empty() or x - keep[-1] > 0.001: keep.append(x)
	var rows := []
	for x: float in keep: rows.append(_row(x))
	var norms := []
	for i in rows.size():
		var line := PackedVector3Array()
		var row: PackedVector3Array = rows[i]
		var lo: PackedVector3Array = rows[maxi(i - 1, 0)]
		var hi: PackedVector3Array = rows[mini(i + 1, rows.size() - 1)]
		for k in row.size():
			if k < M or k <= M + A and _lip(keep[i]).x < 0.012:   # 收到头的那几圈没有圆角，几个点叠在一起
				line.append(side_n(keep[i], row[k].y, 1))
				continue
			var up := row[mini(k + 1, row.size() - 1)] - row[k - 1]
			if k == row.size() - 1: up = Vector3(0, 0, -1)
			var nn := (hi[k] - lo[k]).cross(up).normalized()
			var out := Vector3(0, 1, 0.3)
			line.append(nn if nn.dot(out) >= 0 else -nn)
		norms.append(line)
	for d: float in [-1, 1]:
		var f := Vector3(1, 1, d)
		for i in rows.size() - 1:
			var a: PackedVector3Array = rows[i]
			var b: PackedVector3Array = rows[i + 1]
			var last := a.size() - 1
			if _zin((keep[i] + keep[i + 1]) / 2) > 0: last = M + A + D
			for k in last:
				if a[k].distance_squared_to(a[k + 1]) + b[k].distance_squared_to(b[k + 1]) < 1e-8: continue
				patch(a[k] * f, b[k] * f, b[k + 1] * f, a[k + 1] * f, norms[i][k] * f, norms[i + 1][k] * f, norms[i + 1][k + 1] * f, norms[i][k + 1] * f, paint, CAR_PAINT)
			# 下沿翻进去的一圈，轮拱里头是黑的
			var q0 := a[0] * f
			var q1 := b[0] * f
			var in_ := Vector3(0, 0, -0.16 * d)
			quad(q0, q1, q1 + in_, q0 + in_, Vector3(0, -1, 0), PLAIN, under)
		for end: int in [0, rows.size() - 1]:
			var r: PackedVector3Array = rows[end]
			var way := Vector3.RIGHT * (1 if end else -1)
			for k in r.size() - 1:
				var flat := Vector3(1, 1, 0)   # 中线上的朝向就是边上的去掉左右那一份，接着才没有折痕
				patch(r[k] * f, r[k + 1] * f, r[k + 1] * flat, r[k] * flat, norms[end][k] * f, norms[end][k + 1] * f, (norms[end][k + 1] * flat + way * 0.02).normalized(), (norms[end][k] * flat + way * 0.02).normalized(), paint, CAR_PAINT)

# ───────── 贴着面的零件 ─────────
## f(u, w) 给点，u、w 都是 0..1。light 是灯有多亮
func sheet(f: Callable, nu: int, nw: int, mat: int, col: Color, light := 0.0) -> void:
	var g := func(u: float, w: float) -> Array:
		var e := 0.02
		var p: Vector3 = f.call(u, w)
		var n: Vector3 = (f.call(minf(u + e, 1), w) - f.call(maxf(u - e, 0), w)).cross(f.call(u, minf(w + e, 1)) - f.call(u, maxf(w - e, 0))).normalized()
		return [p, n if n.dot(p - Vector3(p.x * 0.55, 0.45, 0)) >= 0 else -n]
	for i in nu:
		for k in nw:
			var q := [g.call(float(i) / nu, float(k) / nw), g.call(float(i + 1) / nu, float(k) / nw), g.call(float(i + 1) / nu, float(k + 1) / nw), g.call(float(i) / nu, float(k + 1) / nw)]
			for j: int in [0, 1, 2, 0, 2, 3]: v(q[j][0], q[j][1], col, mat, light)

## 侧面一块：x0..x1，下沿、上沿可以是数，也可以是随 0..1 变的函数
func on_side(d: float, x0: float, x1: float, lo, hi, lift: float, mat: int, col: Color, light := 0.0, nu := 10) -> void:
	sheet(func(u: float, w: float): return side_at(lerpf(x0, x1, u), lerpf(_at(lo, u), _at(hi, u), w), d, lift), nu, 3, mat, col, light)

func on_top(x0: float, x1: float, z0, z1, lift: float, mat: int, col: Color, nu := 10, light := 0.0) -> void:
	sheet(func(u: float, w: float): return top_at(lerpf(x0, x1, u), lerpf(_at(z0, u), _at(z1, u), w), lift), nu, 4, mat, col, light)

func on_face(end: int, z0: float, z1: float, lo, hi, lift: float, mat: int, col: Color, light := 0.0, nu := 10, nw := 3) -> void:
	sheet(func(u: float, w: float): return face_at(end, lerpf(z0, z1, u), lerpf(_at(lo, u), _at(hi, u), w), lift), nu, nw, mat, col, light)

static func _at(q, u: float) -> float: return q.call(u) if q is Callable else float(q)

## 一道缝，pts 是贴着面的点
func groove(pts: Array, w := 0.0035, col := Color("0a0b0d")) -> void: path(pts, w, 4, PLAIN, col)

## 弧形风挡。a、b 是下沿、上沿中点，wa、wb 是半宽，bow 是两边往后收多少
func screen(a: Vector3, b: Vector3, wa: float, wb: float, bow: float, frame := 0.0, col := Color.BLACK) -> void:
	var f := func(u: float, w: float) -> Vector3:
		var z := lerpf(-1, 1, u)
		return a.lerp(b, w) + Vector3(-bow * z * z * signf(a.x - b.x) * lerpf(1, 0.6, w), 0, z * lerpf(wa, wb, w))
	sheet(f, 14, 4, -1, C.alu)
	if frame == 0: return
	for w: float in [0, 1]:
		var line := []
		for i in 15: line.append(f.call(i / 14.0, w))
		path(line, frame, 8, CAR_PAINT if col == paint else GLOSS, col)
	for u: float in [0, 1]:
		var line := []
		for i in 5: line.append(f.call(u, i / 4.0))
		path(line, frame * 1.25, 8, CAR_PAINT if col == paint else GLOSS, col)

# ───────── 轮子 ─────────
## 胎面带花纹的轮胎，胎肩是圆的。面朝 ±Z
func tyre(r: float, half: float, rim: float, blocks: int, col := Color("18191b")) -> void:
	var pro := [[rim, half * 0.90], [lerpf(rim, r, 0.35), half * 1.0], [lerpf(rim, r, 0.72), half * 0.99], [lerpf(rim, r, 0.92), half * 0.90], [r - 0.004, half * 0.76], [r, half * 0.55]]
	for d: float in [-1, 1]:
		for j in pro.size() - 1: _band(pro[j][0], pro[j][1] * d, pro[j + 1][0], pro[j + 1][1] * d, 48, PLAIN, col)
		for t: float in [0.45, 0.62]:
			var q := lerpf(rim, r, t)
			_band(q, half * 1.004 * d, q + 0.005, half * 1.008 * d, 40, PLAIN, Color("2b2c2f"))
	_band(r, -half * 0.55, r, half * 0.55, 48, PLAIN, dim(col, 0.8))
	for i in blocks:   # 花纹块
		var a := i * TAU / blocks
		for q: Array in [[-0.60, 0.0, 0.26], [-0.20, 0.35, 0.30], [0.20, 0.0, 0.30], [0.60, 0.35, 0.26]]:
			push(Transform3D(Basis(Vector3.BACK, a + q[1] * TAU / blocks), Vector3.ZERO))
			var w: float = PI * r / blocks * 0.72
			box(r - 0.004, -w, (q[0] - q[2] / 2) * half, r + 0.004, w, (q[0] + q[2] / 2) * half, PLAIN, col)
			pop()

func _band(r0: float, z0: float, r1: float, z1: float, sides_: int, mat: int, col: Color) -> void:
	var n2 := Vector2(absf(z1 - z0), absf(r1 - r0) * signf(z0 + z1) if z0 + z1 != 0 else 0.0).normalized()
	for i in sides_:
		var a := TAU * i / sides_
		var b := TAU * (i + 1) / sides_
		var u := Vector3(cos(a), sin(a), 0)
		var w := Vector3(cos(b), sin(b), 0)
		var na := (u * n2.x + Vector3(0, 0, n2.y)).normalized()
		var nb := (w * n2.x + Vector3(0, 0, n2.y)).normalized()
		patch(u * r0 + Vector3(0, 0, z0), w * r0 + Vector3(0, 0, z0), w * r1 + Vector3(0, 0, z1), u * r1 + Vector3(0, 0, z1), na, nb, nb, na, col, mat)

## 刹车盘，藏在辐条后头。卡钳会跟着轮子转，就不做了
func disc_brake_flat(d: float, z: float, r: float) -> void:
	tube(Vector3(0, 0, d * (z - 0.012)), Vector3(0, 0, d * z), r, r, 36, CHROME, Color("6d7278"), true)
	tube(Vector3(0, 0, d * z), Vector3(0, 0, d * (z + 0.006)), r * 0.52, r * 0.50, 24, GLOSS, Color("2a2c30"), true)
	for i in 24:
		var a := i * TAU / 24
		var q := Vector3(cos(a), sin(a), 0) * r * (0.68 + 0.09 * (i % 3))
		tube(q + Vector3(0, 0, d * z), q + Vector3(0, 0, d * (z + 0.0012)), 0.0042, 0.0042, 6, PLAIN, Color("17181a"), true)

# ───────── 切车门 ─────────
## 把 s 里落在门框里的面切出来。poly 是从侧面看的凸多边形 [(x, y), …]，只切 z*d 在 deep..far 之间的；返回门那一半
static func cut(s: Shaper, poly: PackedVector2Array, d: float, deep: float, far := 9.0) -> Shaper:
	var leaf_: Shaper = (load("res://工具/车身.gd") as GDScript).new(7)
	leaf_.raw = s.raw
	var mid := Vector2.ZERO
	for p in poly: mid += p / poly.size()
	var planes := []   # 法线朝门里，(n, 偏移)
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var n := (b - a).orthogonal().normalized()
		if n.dot(mid - a) < 0: n = -n
		planes.append([Vector3(n.x, n.y, 0), n.dot(a)])
	planes.append([Vector3(0, 0, d), deep])
	planes.append([Vector3(0, 0, -d), -far])
	for key: String in s.surf:
		var g: Dictionary = s.surf[key]
		var stay := {p = PackedVector3Array(), n = PackedVector3Array(), c = PackedColorArray(), u = PackedVector2Array(), s = PackedVector2Array()}
		var go := {p = PackedVector3Array(), n = PackedVector3Array(), c = PackedColorArray(), u = PackedVector2Array(), s = PackedVector2Array()}
		for t in range(0, g.p.size(), 3):
			var tri := []
			for i in 3: tri.append([g.p[t + i], g.n[t + i], g.c[t + i], g.u[t + i], g.s[t + i]])
			var out := false
			for q: Array in planes:
				if (tri[0][0] as Vector3).dot(q[0]) <= q[1] + 1e-5 and (tri[1][0] as Vector3).dot(q[0]) <= q[1] + 1e-5 and (tri[2][0] as Vector3).dot(q[0]) <= q[1] + 1e-5: out = true
			if out:
				_add(stay, tri)
				continue
			for q: Array in planes:
				var in_ := []
				var off := []
				for i in tri.size():
					var a: Array = tri[i]
					var b: Array = tri[(i + 1) % tri.size()]
					var da: float = (a[0] as Vector3).dot(q[0]) - q[1]
					var db: float = (b[0] as Vector3).dot(q[0]) - q[1]
					if da >= 0: in_.append(a)
					if da <= 0: off.append(a)
					if da * db < 0:
						var k := da / (da - db)
						var m := [a[0].lerp(b[0], k), a[1].lerp(b[1], k).normalized(), a[2], a[3].lerp(b[3], k), a[4].lerp(b[4], k)]
						in_.append(m)
						off.append(m)
				_add(stay, off)
				tri = in_
				if tri.size() < 3: break
			_add(go, tri)
		s.surf[key] = stay
		if go.p.size(): leaf_.surf[key] = go
	return leaf_

static func _add(g: Dictionary, f: Array) -> void:
	for i in range(1, f.size() - 1):
		if (f[i][0] - f[0][0]).cross(f[i + 1][0] - f[0][0]).length_squared() < 1e-14: continue
		for q: Array in [f[0], f[i], f[i + 1]]:
			g.p.append(q[0])
			g.n.append(q[1])
			g.c.append(q[2])
			g.u.append(q[3])
			g.s.append(q[4])

## 切完以后给门洞和门边补上厚度：沿多边形一圈，从 deep 到车身表面。edges 是要补哪几条边（空的全补）
static func jamb(s: Shaper, leaf_: Shaper, poly: PackedVector2Array, d: float, deep: float, col: Color, edges := []) -> void:
	for i in poly.size():
		if edges and not i in edges: continue
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var way := (b - a).normalized()
		var long := a.distance_to(b)
		var n := maxi(1, ceili(long / 0.05))
		var far := PackedFloat32Array()
		far.resize(n + 1)
		far.fill(0.0)
		for key: String in leaf_.surf:
			if key == "glass": continue
			for p: Vector3 in leaf_.surf[key].p:
				var q := Vector2(p.x, p.y) - a
				if absf(q.cross(way)) > 0.0015: continue
				var k := q.dot(way) / long * n
				if k < -0.01 or k > n + 0.01: continue
				for j: int in [floori(k), ceili(k)]:
					if j >= 0 and j <= n and absf(k - j) < 0.8: far[j] = maxf(far[j], p.z * d)
		var have := []   # 中间漏掉的格子拿两边的补，两头没有面的地方不补
		for k in n + 1: if far[k] > 0: have.append(k)
		if have.is_empty(): continue
		for k in range(have[0], have[-1]):
			if far[k] == 0: far[k] = far[k - 1]
		for k in n:
			var p := a.lerp(b, float(k) / n)
			var q := a.lerp(b, float(k + 1) / n)
			if minf(far[k], far[k + 1]) < deep + 0.004: continue
			var nn := Vector3(way.y, -way.x, 0)
			for one: Shaper in [s, leaf_]:
				one.quad(Vector3(p.x, p.y, deep * d), Vector3(q.x, q.y, deep * d), Vector3(q.x, q.y, (far[k + 1] - 0.004) * d), Vector3(p.x, p.y, (far[k] - 0.004) * d), nn, GLOSS, col)
