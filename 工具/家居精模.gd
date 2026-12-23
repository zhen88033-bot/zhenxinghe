extends RefCounted
## 屋里近看也经得住的物件：洁具、灶具、家电、沙发、床、桌椅，还有架子上的零碎。
## 前半截是几样通用的造型（弯管、旋转体、曲面、枕头、铺盖、门板、开了洞的台面），后半截是一件件东西。
## 除非另外说明，物件背靠 z=0 的墙、朝 +z，x=0 是正中，y=0 是地面。
const S := preload("res://工具/造型.gd")
const Shapes := preload("res://工具/家居造型.gd")
const WHITE := Color("eef0ee")
const INK := Color("262b31")
const STEEL := Color("c3c8ca")
const IVORY := Color("f9eed9")
const GOLD := Color("ce9643")
const RED := Color("bc5040")
const JADE := Color("458882")

# ───────── 通用造型 ─────────
## 让局部的 y 轴朝着 dir，画横着的旋转体用；用完 pop()
static func axis(s: Shaper, o: Vector3, dir: Vector3) -> void:
	var y := dir.normalized()
	var x := (Vector3.RIGHT if absf(y.x) < .9 else Vector3.BACK).cross(y).normalized()
	s.push(Transform3D(Basis(x, y, x.cross(y)), o))

## 光滑的旋转体，带棱的地方自动断开。profile：[[半径, 高], …]，外壁从下往上、内壁从上往下写。sx、sz 压成椭圆
static func turn(s: Shaper, o: Vector3, profile: Array, sides: int, mat: int, c: Color, sx := 1.0, sz := 1.0) -> void:
	var n := profile.size() - 1
	var slope := []
	for j in n: slope.append(Vector2(profile[j + 1][1] - profile[j][1], profile[j][0] - profile[j + 1][0]).normalized())
	var ring := []
	for i in sides + 1:
		var t := float(i) / sides * TAU
		ring.append(Vector2(cos(t), sin(t)))
	for j in n:
		var a: Vector2 = slope[j]
		var b := a
		if j > 0 and a.dot(slope[j - 1]) > .55: a = (a + slope[j - 1]).normalized()
		if j < n - 1 and b.dot(slope[j + 1]) > .55: b = (b + slope[j + 1]).normalized()
		var r0: float = profile[j][0]
		var y0: float = profile[j][1]
		var r1: float = profile[j + 1][0]
		var y1: float = profile[j + 1][1]
		for i in sides:
			var p: Vector2 = ring[i]
			var q: Vector2 = ring[i + 1]
			# 中心那一圈挤成一点，换个角起笔，免得头一个三角形是空的
			if r0 < .0005:
				s.patch(o + Vector3(q.x * r1 * sx, y1, q.y * r1 * sz), o + Vector3(p.x * r1 * sx, y1, p.y * r1 * sz), o + Vector3(0, y0, 0), o + Vector3(0, y0, 0),
					Vector3(q.x * b.x / sx, b.y, q.y * b.x / sz), Vector3(p.x * b.x / sx, b.y, p.y * b.x / sz), Vector3(0, a.y, 0), Vector3(0, a.y, 0), c, mat)
				continue
			s.patch(o + Vector3(p.x * r0 * sx, y0, p.y * r0 * sz), o + Vector3(q.x * r0 * sx, y0, q.y * r0 * sz), o + Vector3(q.x * r1 * sx, y1, q.y * r1 * sz), o + Vector3(p.x * r1 * sx, y1, p.y * r1 * sz),
				Vector3(p.x * a.x / sx, a.y, p.y * a.x / sz), Vector3(q.x * a.x / sx, a.y, q.y * a.x / sz), Vector3(q.x * b.x / sx, b.y, q.y * b.x / sz), Vector3(p.x * b.x / sx, b.y, p.y * b.x / sz), c, mat)

## 一圈圆环，躺在 xz 面上
static func hoop(s: Shaper, o: Vector3, R: float, r: float, sides: int, mat: int, c: Color, sx := 1.0, sz := 1.0) -> void:
	var p := []
	for i in 7:
		var t := -i * TAU / 6
		p.append([R - cos(t) * r, sin(t) * r])
	turn(s, o, p, sides, mat, c, sx, sz)

## 折线的拐角磨圆
static func rounded(pts: Array, r: float, n := 3) -> Array:
	var q := [pts[0]]
	for i in range(1, pts.size() - 1):
		var p: Vector3 = pts[i]
		var a: Vector3 = p + (pts[i - 1] - p).limit_length(minf(r, p.distance_to(pts[i - 1]) * .49))
		var b: Vector3 = p + (pts[i + 1] - p).limit_length(minf(r, p.distance_to(pts[i + 1]) * .49))
		for j in n + 1:
			var t := float(j) / n
			q.append(a.lerp(p, t).lerp(p.lerp(b, t), t))
	q.append(pts[-1])
	return q

## 弯管：沿着点走，接头不断、两头封口。soft 大于 0 时在点之间插出这么多段圆滑的弯；r1 是末端粗细
static func hose(s: Shaper, pts: Array, r: float, sides: int, mat: int, c: Color, soft := 0, r1 := -1.0) -> void:
	var q := pts
	if soft > 0 and pts.size() > 2:
		q = []
		for i in pts.size() - 1:
			for j in soft: q.append((pts[i] as Vector3).cubic_interpolate(pts[i + 1], pts[maxi(i - 1, 0)], pts[mini(i + 2, pts.size() - 1)], float(j) / soft))
		q.append(pts[-1])
	var n := q.size()
	var u := Vector3.ZERO
	var last := []
	for i in n:
		var d: Vector3 = (q[mini(i + 1, n - 1)] - q[maxi(i - 1, 0)]).normalized()
		if i == 0: u = (Vector3.RIGHT if absf(d.y) > .9 else Vector3.UP).cross(d).normalized()
		else: u = (u - d * u.dot(d)).normalized()
		var w := d.cross(u)
		var k := r if r1 < 0 else lerpf(r, r1, float(i) / (n - 1))
		var now := []
		for j in sides + 1:
			var t := float(j) / sides * TAU
			var m := u * cos(t) + w * sin(t)
			now.append([q[i] + m * k, m])
		if i:
			for j in sides: s.patch(last[j][0], last[j + 1][0], now[j + 1][0], now[j][0], last[j][1], last[j + 1][1], now[j + 1][1], now[j][1], c, mat)
		if i == 0 or i == n - 1:
			for j in sides:
				for p: Vector3 in [q[i], now[j][0], now[j + 1][0]]: s.v(p, d if i else -d, c, mat)
		last = now

## 曲面：f(u, v) 给出位置，法线自己算，整张面朝着 eye（away 时背着它）
static func sheet(s: Shaper, us: Array, vs: Array, f: Callable, eye: Vector3, away: bool, mat: int, c: Color) -> void:
	var nu := us.size()
	var nv := vs.size()
	var p := PackedVector3Array()
	for v in vs:
		for u in us: p.append(f.call(u, v))
	var n := PackedVector3Array()
	var facing := 0.0
	for j in nv:
		for i in nu:
			var at := p[j * nu + i]
			var m := (p[j * nu + mini(i + 1, nu - 1)] - p[j * nu + maxi(i - 1, 0)]).cross(p[mini(j + 1, nv - 1) * nu + i] - p[maxi(j - 1, 0) * nu + i])
			m = m.normalized() if m.length_squared() > 1e-14 else (eye - at).normalized()
			facing += m.dot(eye - at)
			n.append(m)
	if (facing < 0) != away:
		for i in n.size(): n[i] = -n[i]
	for j in nv - 1:
		for i in nu - 1:
			var a := j * nu + i
			var b := a + nu
			s.patch(p[a], p[a + 1], p[b + 1], p[b], n[a], n[a + 1], n[b + 1], n[b], c, mat)

static func steps(a: float, b: float, n: int) -> Array:
	return range(n + 1).map(func(i): return lerpf(a, b, float(i) / n))

## 枕头、靠垫：平躺在原点，中间鼓、四角尖、边上收进去，压着一圈滚边
static func pillow(s: Shaper, w: float, l: float, t: float, mat: int, c: Color, trim := Color(0, 0, 0, 0)) -> void:
	var line := [-1.0, -.92, -.7, -.36, 0.0, .36, .7, .92, 1.0]
	var spot := func(u: float, v: float) -> Vector2: return Vector2(w / 2 * u * (1 - .075 * (1 - v * v)), l / 2 * v * (1 - .075 * (1 - u * u)))
	for k: float in [-1, 1]:
		sheet(s, line, line, func(u: float, v: float) -> Vector3:
			var q: Vector2 = spot.call(u, v)
			return Vector3(q.x, k * t / 2 * pow(maxf(0, (1 - u * u) * (1 - v * v)), .42) * (1 + .05 * sin(u * 7 + v * 4)), q.y), Vector3.ZERO, true, mat, c)
	var edge := []
	for q in [[0, -1], [1, 1], [0, 1], [1, -1]]:
		for i in 6:
			var m := (float(i) / 6 * 2 - 1) * (1 if q == [0, -1] or q == [1, 1] else -1)
			var e: Vector2 = spot.call(m, float(q[1])) if q[0] == 0 else spot.call(float(q[1]), m)
			edge.append(Vector3(e.x, 0, e.y))
	edge.append(edge[0])
	hose(s, edge, .0045, 5, mat, trim if trim.a > 0 else S.dim(c, .82))

## 铺在床上的被子：顶面有压痕，三面垂下来，边上起波浪。half 是半宽，z0 是床头那边，z1 是床尾
static func blanket(s: Shaper, x: float, half: float, z0: float, z1: float, top: float, hang: float, mat: int, c: Color, wave := .012, r := .05) -> void:
	var arc := r * PI / 2
	var over := [arc * .35, arc * .7, arc, arc + hang * .4, arc + hang * .75, arc + hang]
	var a := half - r
	var b := z1 - r
	var us := over.map(func(q): return -a - q)
	us.reverse()
	us.append_array(steps(-a, a, 9))
	us.append_array(over.map(func(q): return a + q))
	var vs := [z0, z0 + .008, z0 + .03]
	vs.append_array(steps(z0 + .03, b, 8).slice(1))
	vs.append_array(over.map(func(q): return b + q))
	var drop := func(o: float) -> float: return r * (1 - cos(o / r)) if o < arc else r + o - arc
	var out := func(o: float) -> float: return r * sin(o / r) if o < arc else r
	sheet(s, us, vs, func(u: float, v: float) -> Vector3:
		var ox := maxf(absf(u) - a, 0)
		var oz := maxf(v - b, 0)
		var y: float = top - maxf(drop.call(ox), drop.call(oz))
		var flat := 1.0 - minf(1, (ox + oz) / arc)
		y += flat * (.005 * sin(u * 8.0 + v * 5.0) + .004 * sin(u * 5.0 - v * 13.0 + 1.0))
		y -= .034 * pow(clampf(1 - (v - z0) / .03, 0, 1), 2)
		var sway := wave * minf(1, maxf(0, ox - arc) / hang)
		var foot := wave * minf(1, maxf(0, oz - arc) / hang)
		return Vector3(x + signf(u) * (minf(absf(u), a) + out.call(ox) + sway * sin(v * 21.0 + x)), y, minf(v, b) + out.call(oz) + foot * sin(u * 19.0)),
		Vector3(x, top - .5, (z0 + z1) / 2), true, mat, c)

## 软垫边上的滚边：平放的一圈圆角方框
static func welt(s: Shaper, x0: float, z0: float, x1: float, z1: float, y: float, r: float, c: Color, thick := .006) -> void:
	var p := []
	for q in 4:
		var o := Vector3([x1 - r, x0 + r, x0 + r, x1 - r][q], y, [z1 - r, z1 - r, z0 + r, z0 + r][q])
		for i in 4: p.append(o + Vector3(cos((q + i / 3.0) * PI / 2), 0, sin((q + i / 3.0) * PI / 2)) * r)
	p.append(p[0])
	hose(s, p, thick, 5, S.CLOTH, c)

## 上粗下细的方腿
static func leg(s: Shaper, x: float, z: float, y0: float, y1: float, a: float, b: float, c: Color, dx := 0.0, dz := 0.0) -> void:
	var p := []
	for q in [[y0, a, dx, dz], [y1, b, 0.0, 0.0]]:
		for e in [[-1, -1], [1, -1], [1, 1], [-1, 1]]: p.append(Vector3(x + q[2] + e[0] * q[1], q[0], z + q[3] + e[1] * q[1]))
	s.hexa(p, S.WOOD, c)

## 柜门：四边框、中间凹下去一块。背面在 z，厚 t
static func front(s: Shaper, x0: float, y0: float, x1: float, y1: float, z: float, t: float, mat: int, c: Color, rail := .05, sunk := .007) -> void:
	var f := z + t
	var e := .003
	rail = minf(rail, minf(x1 - x0, y1 - y0) * .28)
	var rows := [[0.0, z], [0.0, f - e], [e, f], [rail, f], [rail + .006, f - sunk]]
	var last := []
	for k in rows.size():
		var i: float = rows[k][0]
		var now := [Vector3(x0 + i, y0 + i, rows[k][1]), Vector3(x1 - i, y0 + i, rows[k][1]), Vector3(x1 - i, y1 - i, rows[k][1]), Vector3(x0 + i, y1 - i, rows[k][1])]
		if k:
			for j in 4:
				var side: Vector3 = [Vector3.DOWN, Vector3.RIGHT, Vector3.UP, Vector3.LEFT][j]
				var n: Vector3 = [side, (side + Vector3.BACK), Vector3.BACK, (Vector3.BACK - side)][k - 1]
				s.quad(last[j], last[(j + 1) % 4], now[(j + 1) % 4], now[j], n.normalized(), mat, c if k != 4 else S.dim(c, .8))
		last = now
	s.quad(last[0], last[1], last[2], last[3], Vector3.BACK, mat, S.dim(c, 1.03))

## 横拉手或竖拉手：两个脚、一根圆杆。a、b 是两头贴着门面的位置
static func pull(s: Shaper, a: Vector3, b: Vector3, c: Color, out := .028, r := .0055) -> void:
	var o := Vector3(0, 0, out)
	var d := (b - a).normalized() * .012
	for p: Vector3 in [a, b]: hose(s, [p, p + o], r * .85, 6, S.CHROME, c)
	hose(s, [a - d + o, b + d + o], r, 8, S.CHROME, c)

## 台面上开的洞：洞边是 |x/a|^e+|z/b|^e=1，e=2 是椭圆，越大越方
static func _mouth(t: float, a: float, b: float, e: float) -> Vector2:
	var d := Vector2(cos(t), sin(t))
	return d / pow(pow(absf(d.x) / a, e) + pow(absf(d.y) / b, e), 1 / e)

static func slab(s: Shaper, x0: float, z0: float, x1: float, z1: float, y0: float, y1: float, o: Vector2, a: float, b: float, e: float, mat: int, c: Color) -> void:
	var r := .006
	var turns := steps(0, TAU, 36)
	for q in [Vector2(x0 + r, z0 + r), Vector2(x1 - r, z0 + r), Vector2(x1 - r, z1 - r), Vector2(x0 + r, z1 - r)]: turns.append(fposmod((q - o).angle(), TAU))
	turns.sort()
	var last := []
	for t: float in turns:
		var d := Vector2(cos(t), sin(t))
		var far := INF
		if absf(d.x) > 1e-6: far = minf(far, ((x1 - r if d.x > 0 else x0 + r) - o.x) / d.x)
		if absf(d.y) > 1e-6: far = minf(far, ((z1 - r if d.y > 0 else z0 + r) - o.y) / d.y)
		var p := o + _mouth(t, a, b, e)
		var q := o + d * far
		var now := [Vector3(p.x, y1, p.y), Vector3(q.x, y1, q.y)]
		if last: s.quad(last[0], last[1], now[1], now[0], Vector3.UP, mat, c)
		last = now
	# 四周的立面，上沿磨圆
	var box := [Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)]
	for i in 4:
		var p: Vector2 = box[i]
		var q: Vector2 = box[(i + 1) % 4]
		var n: Vector3 = [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT][i]
		var pi: Vector2 = p + Vector2(r if p.x < o.x else -r, r if p.y < o.y else -r)
		var qi: Vector2 = q + Vector2(r if q.x < o.x else -r, r if q.y < o.y else -r)
		s.quad(Vector3(p.x, y0, p.y), Vector3(q.x, y0, q.y), Vector3(q.x, y1 - r, q.y), Vector3(p.x, y1 - r, p.y), n, mat, c)
		s.patch(Vector3(p.x, y1 - r, p.y), Vector3(q.x, y1 - r, q.y), Vector3(qi.x, y1, qi.y), Vector3(pi.x, y1, pi.y), n, n, Vector3.UP, Vector3.UP, c, mat)

## 嵌在洞里的盆。rows：[[占洞口几成, 高], …] 从沿口往盆底写
static func bowl_in(s: Shaper, o: Vector3, a: float, b: float, e: float, rows: Array, mat: int, c: Color) -> void:
	sheet(s, steps(0, TAU, 32), range(rows.size()), func(t: float, j: int) -> Vector3:
		var q: Vector2 = _mouth(t, a, b, e) * float(rows[j][0])
		return o + Vector3(q.x, rows[j][1], q.y), o + Vector3(0, .5, 0), false, mat, c)

# ───────── 卫生间 ─────────
static func toilet(s: Shaper) -> void:
	var c := Color("f3f3ef")
	var z := .42
	# 座身和坐圈
	turn(s, Vector3(0, 0, z), [[.135, 0], [.14, .012], [.125, .03], [.112, .11], [.118, .19], [.15, .27], [.188, .34], [.2, .375], [.196, .392], [.165, .396], [.15, .38], [.13, .32], [.085, .25], [.05, .215], [0, .21]], 28, S.GLOSS, c, .93, 1.24)
	Shapes.cushion(s, -.115, .0, .07, .115, .37, .36, .05, S.GLOSS, c)
	turn(s, Vector3(0, .25, z), [[.082, 0], [0, .001]], 20, S.GLOSS, Color("b8d3d8"), .93, 1.2)
	turn(s, Vector3(0, .398, z), [[.128, .004], [.13, 0], [.198, 0], [.204, .008], [.196, .019], [.166, .023], [.136, .019], [.128, .004]], 28, S.GLOSS, WHITE, .93, 1.24)
	# 掀起来的盖子，靠着水箱
	s.push(Transform3D(Basis(Vector3.RIGHT, PI / 2 - .13), Vector3(0, .655, .262)))
	turn(s, Vector3.ZERO, [[0, -.009], [.19, -.009], [.2, -.003], [.198, .005], [.18, .01], [0, .012]], 28, S.GLOSS, WHITE, .92, 1.18)
	s.pop()
	for x: float in [-.075, .075]:
		axis(s, Vector3(x - .02, .425, .222), Vector3.RIGHT)
		turn(s, Vector3.ZERO, [[0, 0], [.012, 0], [.012, .04], [0, .04]], 10, S.CHROME, STEEL)
		s.pop()
		turn(s, Vector3(signf(x) * .118, .012, .5), [[.014, 0], [.012, .012], [0, .016]], 10, S.GLOSS, WHITE)
	# 水箱、盖子、双按钮
	Shapes.cushion(s, -.19, .385, .055, .19, .775, .225, .03, S.GLOSS, c)
	Shapes.cushion(s, -.205, .772, .05, .205, .81, .24, .014, S.GLOSS, WHITE)
	turn(s, Vector3(0, .809, .145), [[.034, 0], [.034, .005], [.03, .007], [0, .007]], 20, S.CHROME, STEEL)
	s.box(-.0012, .8155, .117, .0012, .8172, .173, S.PLAIN, INK)
	# 角阀和进水软管
	hose(s, [Vector3(-.27, .16, .05), Vector3(-.27, .16, .1)], .011, 8, S.CHROME, STEEL)
	turn(s, Vector3(-.27, .145, .1), [[0, 0], [.014, 0], [.014, .035], [0, .038]], 10, S.CHROME, STEEL)
	hose(s, [Vector3(-.27, .18, .1), Vector3(-.275, .27, .115), Vector3(-.21, .33, .13), Vector3(-.15, .385, .14)], .007, 7, S.CHROME, STEEL, 4)

## 滚筒洗衣机，60 见方、86 高，正面在 z=.3
static func washer(s: Shaper) -> void:
	var c := Color("eceeee")
	for x: float in [-.24, .24]:
		for z: float in [-.23, .23]: turn(s, Vector3(x, 0, z), [[.024, 0], [.024, .012], [.014, .016], [.014, .03]], 12, S.PLAIN, INK)
	Shapes.bevel(s, -.3, .025, -.3, .3, .832, .3, .012, S.GLOSS, c)
	Shapes.bevel(s, -.302, .836, -.302, .302, .86, .306, .008, S.GLOSS, WHITE)
	# 控制面板：洗涤剂盒、旋钮、显示屏、一排按键
	s.box(-.292, .697, .2995, .292, .7, .3012, S.PLAIN, Color("8d9496"))
	Shapes.bevel(s, -.283, .714, .298, -.112, .82, .3065, .006, S.GLOSS, WHITE)
	Shapes.bevel(s, -.25, .722, .304, -.145, .738, .312, .003, S.GLOSS, Color("c9cfd1"))
	Shapes.bevel(s, .075, .728, .298, .283, .81, .304, .004, S.GLOSS, INK)
	Shapes.glow_quad(s, Vector3(.095, .764, .3046), Vector3(.16, .764, .3046), Vector3(.16, .794, .3046), Vector3(.095, .794, .3046), Vector3.BACK, .7, Color("79d5e0"))
	for i in 5: Shapes.bevel(s, .094 + i * .036, .738, .302, .116 + i * .036, .749, .3065, .002, S.GLOSS, Color("aab1b4"))
	axis(s, Vector3(-.018, .768, .3), Vector3.BACK)
	turn(s, Vector3.ZERO, [[.05, 0], [.05, .003], [.038, .004], [.036, .022], [.031, .026], [0, .026]], 28, S.CHROME, STEEL)
	s.box(-.0025, .026, .006, .0025, .0275, .03, S.PLAIN, INK)
	s.pop()
	# 舱门：外圈、铰链、把手、凹进去的胶圈和鼓出来的玻璃
	axis(s, Vector3(0, .405, .3), Vector3.BACK)
	turn(s, Vector3.ZERO, [[.236, 0], [.234, .014], [.222, .027], [.196, .034], [.176, .03], [.17, .02]], 40, S.GLOSS, Color("d3d8da"))
	turn(s, Vector3.ZERO, [[.171, .021], [.161, .014], [.154, .014]], 40, S.PLAIN, INK)
	turn(s, Vector3.ZERO, [[.158, .012], [.146, .03], [.11, .043], [.06, .049], [0, .051]], 36, S.GLOSS, Color("2c4552"))
	s.pop()
	Shapes.cushion(s, .183, .36, .322, .213, .45, .343, .009, S.GLOSS, Color("9aa3a7"))
	for y: float in [.3, .49]: Shapes.bevel(s, -.262, y, .299, -.216, y + .03, .322, .004, S.CHROME, STEEL)
	# 底下的检修盖
	s.box(-.292, .118, .2995, .292, .12, .301, S.PLAIN, Color("a7adaf"))
	Shapes.bevel(s, .165, .045, .298, .265, .105, .304, .004, S.GLOSS, WHITE)

## 洗手柜：开了洞的台面、下凹的瓷盆、龙头、两扇门、镜子和搁杯子的玻璃板。瓷砖墙面在 z=.05
static func vanity(s: Shaper, tint: Color, wood: Color, trim: Color) -> void:
	for x: float in [-.235, .235]:
		for z: float in [.1, .48]: turn(s, Vector3(x, 0, z), [[.013, 0], [.018, .01], [.018, .1]], 10, S.CHROME, STEEL)
	s.box(-.262, .09, .055, .262, .765, .515, S.PAINT, S.dim(tint, .92), {py = null})
	for i in 2:
		var x := -.258 + i * .26
		front(s, x, .1, x + .256, .755, .515, .018, S.PAINT, tint, .045)
		pull(s, Vector3(-.03 + i * .06, .5, .533), Vector3(-.03 + i * .06, .6, .533), trim)
	var o := Vector2(0, .315)
	var a := .195
	var b := .15
	slab(s, -.275, .05, .275, .545, .77, .8, o, a, b, 2.3, S.QUARTZ, Color("f0ede6"))
	bowl_in(s, Vector3(o.x, .8, o.y), a, b, 2.3, [[1.05, 0], [1.045, .008], [1.0, .011], [.955, .004], [.9, -.03], [.76, -.085], [.5, -.115], [.12, -.126], [0, -.127]], S.GLOSS, WHITE)
	turn(s, Vector3(0, .674, o.y), [[.026, 0], [.024, .004], [.012, .003], [0, .006]], 16, S.CHROME, STEEL)
	axis(s, Vector3(0, .77, .178), Vector3(0, .3, 1))
	turn(s, Vector3.ZERO, [[.013, 0], [.011, .004], [.007, .001], [0, .001]], 12, S.CHROME, STEEL)
	s.pop()
	# 单把龙头
	turn(s, Vector3(0, .8, .115), [[.028, 0], [.027, .006], [.02, .012], [.0185, .075], [.02, .08], [.02, .1], [.015, .108], [0, .109]], 18, S.CHROME, STEEL)
	hose(s, [Vector3(0, .862, .12), Vector3(0, .925, .15), Vector3(0, .957, .2), Vector3(0, .95, .243), Vector3(0, .93, .25)], .0125, 10, S.CHROME, STEEL, 4, .011)
	hose(s, [Vector3(0, .9, .113), Vector3(0, .935, .085), Vector3(0, .95, .06)], .006, 7, S.CHROME, STEEL, 3, .008)
	# 香皂碟
	turn(s, Vector3(-.215, .8, .13), [[.03, 0], [.045, .012], [.041, .013], [.028, .004], [0, .004]], 18, S.GLOSS, WHITE, 1.0, .75)
	Shapes.cushion(s, -.243, .806, .115, -.187, .826, .147, .009, S.GLOSS, Color("d9b878"))
	# 镜子
	front(s, -.245, 1.14, .245, 1.76, .052, .02, S.CHROME, STEEL, .014, .006)
	s.quad(Vector3(-.224, 1.161, .0665), Vector3(.224, 1.161, .0665), Vector3(.224, 1.739, .0665), Vector3(-.224, 1.739, .0665), Vector3.BACK, S.CHROME, Color("dfe8ea"))
	# 搁板、小栏杆、漱口杯
	Shapes.bevel(s, -.26, 1.076, .052, .26, 1.086, .18, .003, S.GLOSS, Color("bcd6d6"))
	for x: float in [-.23, .23]: Shapes.bevel(s, x - .01, 1.055, .052, x + .01, 1.078, .15, .003, S.CHROME, STEEL)
	hose(s, rounded([Vector3(-.25, 1.086, .06), Vector3(-.25, 1.11, .06), Vector3(-.25, 1.11, .172), Vector3(.25, 1.11, .172), Vector3(.25, 1.11, .06), Vector3(.25, 1.086, .06)], .02), .0035, 6, S.CHROME, STEEL)
	for i in 3:
		var p := Vector3(-.17 + i * .15, 1.086, .115)
		var tone: Color = [tint, IVORY, trim][i]
		turn(s, p, [[.03, 0], [.033, .004], [.037, .088], [.034, .09], [.03, .008], [0, .008]], 18, S.GLOSS, tone)
		var up := p + Vector3(.008, .01, 0)
		var tip := p + Vector3(.034, .165, .006)
		hose(s, [up, up.lerp(tip, .5) + Vector3(.004, 0, 0), tip], .0036, 6, S.GLOSS, [RED, JADE, Color("5e7897")][i], 3)
		s.push(Transform3D(Basis(Vector3.BACK, -.17), tip))
		Shapes.bevel(s, -.005, -.004, -.0045, .005, .024, .0045, .002, S.GLOSS, WHITE)
		Shapes.bevel(s, -.016, .001, -.0042, -.005, .022, .0042, .002, S.PLAIN, Color("dfe9ee"))
		s.pop()
	hose(s, [Vector3(.225, 1.093, .12), Vector3(.185, 1.095, .125)], .011, 8, S.GLOSS, Color("e9f0f2"), 0, .013)

## 花洒：墙在 +x 边 x=.055，水往 -x 出
static func shower(s: Shaper) -> void:
	for z: float in [-.075, .075]:      # 冷热水接口和墙上的护罩
		axis(s, Vector3(.052, 1.0, z), Vector3.LEFT)
		turn(s, Vector3.ZERO, [[.032, 0], [.03, .008], [.014, .014], [.014, .06]], 16, S.CHROME, STEEL)
		s.pop()
	hose(s, [Vector3(-.012, 1.0, -.1), Vector3(-.012, 1.0, .1)], .023, 14, S.CHROME, STEEL)
	hose(s, [Vector3(-.03, 1.02, 0), Vector3(-.055, 1.05, 0), Vector3(-.115, 1.062, 0)], .011, 8, S.CHROME, STEEL, 3, .007)
	hose(s, [Vector3(-.03, .985, .04), Vector3(-.1, .98, .04), Vector3(-.125, .95, .04)], .011, 8, S.CHROME, STEEL, 3)
	hose(s, rounded([Vector3(-.012, 1.02, -.035), Vector3(-.012, 2.12, -.035), Vector3(-.36, 2.12, -.035), Vector3(-.36, 2.06, -.035)], .07, 5), .0105, 10, S.CHROME, STEEL)
	for y: float in [1.2, 1.9]: hose(s, [Vector3(.055, y, -.035), Vector3(-.01, y, -.035)], .009, 8, S.CHROME, STEEL)
	turn(s, Vector3(-.36, 2.03, -.035), [[0, 0], [.108, 0], [.112, .004], [.108, .01], [.03, .017], [.016, .04]], 32, S.CHROME, STEEL)
	for q in [[1, 0.0], [8, .035], [14, .066], [20, .094]]:     # 出水的胶粒
		for i in q[0]: s.ell(Vector3(-.36 + q[1] * cos(i * TAU / q[0]), 2.029, -.035 + q[1] * sin(i * TAU / q[0])), Vector3(.0035, .003, .0035), 5, 2, S.PLAIN, INK)
	# 手持花洒插在架子上，软管垂一个弯
	Shapes.bevel(s, -.04, 1.55, -.05, -.004, 1.59, -.02, .006, S.CHROME, STEEL)
	hose(s, [Vector3(-.045, 1.5, -.035), Vector3(-.05, 1.6, -.035), Vector3(-.075, 1.7, -.035)], .011, 9, S.CHROME, STEEL, 3, .013)
	axis(s, Vector3(-.075, 1.715, -.035), Vector3(-1, -.55, 0))
	turn(s, Vector3.ZERO, [[.012, -.018], [.034, -.008], [.046, .006], [.044, .013], [0, .013]], 20, S.CHROME, STEEL)
	turn(s, Vector3.ZERO, [[.036, .0135], [0, .0145]], 18, S.PLAIN, Color("6e777b"))
	s.pop()
	hose(s, [Vector3(-.045, 1.5, -.035), Vector3(-.05, 1.2, -.06), Vector3(-.06, .72, -.1), Vector3(-.055, .5, -.05), Vector3(-.045, .62, .0), Vector3(-.02, .975, .0)], .0065, 7, S.CHROME, STEEL, 6)

static func basin(s: Shaper, r: float, h: float, c: Color) -> void:
	turn(s, Vector3.ZERO, [[0, 0], [r * .64, 0], [r * .68, .008], [r * .97, h * .94], [r * 1.05, h * .97], [r * 1.05, h], [r * .97, h + .004], [r * .94, h * .95], [r * .64, .012], [0, .011]], 28, S.GLOSS, c)

# ───────── 厨房 ─────────
## 整条灶台，坐标以水池正中为 x=0。a、b 是台面两头，stove 是灶眼的位置，narrow 是地方小、吊柜要收窄，rack 是墙上空着、能装挂杆
static func kitchen(s: Shaper, a: float, b: float, stove: float, level: int, wood: Color, fabric: Color, trim: Color, narrow: bool, rack: bool) -> void:
	var skin := wood.lightened(.14) if level < 2 else Color("efe6d6")
	var mat := S.VENEER if level < 2 else S.PAINT
	var body := wood if level < 2 else IVORY
	s.box(a + .01, 0, .03, b - .01, .1, .535, S.METAL, INK)                   # 踢脚往里收
	s.box(a, .09, .02, b, .822, .58, S.WOOD, body, {py = null})
	var n := maxi(2, roundi((b - a) / .5))
	var w := (b - a) / n
	for i in n:
		var x := a + i * w
		if stove > x and stove < x + w:     # 灶底下是三层抽屉
			for q in [[.1, .355], [.361, .6], [.606, .8]]:
				front(s, x + .003, q[0], x + w - .003, q[1], .58, .02, mat, skin, .038)
				pull(s, Vector3(x + w / 2 - .06, q[1] - .055, .6), Vector3(x + w / 2 + .06, q[1] - .055, .6), trim)
			continue
		front(s, x + .003, .1, x + w - .003, .8, .58, .02, mat, skin)
		var hx := x + w - .03 if i % 2 == 0 else x + .03
		pull(s, Vector3(hx, .6, .6), Vector3(hx, .72, .6), trim)
	# 台面、挡水条、墙砖
	var top := S.QUARTZ if level else S.CONCRETE
	slab(s, a - .005, .02, b + .012, .632, .822, .87, Vector2(0, .33), .25, .185, 9.0, top, IVORY)
	Shapes.bevel(s, a, .87, .012, b, .9, .034, .004, top, IVORY)
	s.box(a, .9, .001, b, 1.5, .012, S.WALL_TILE, Color("eef0ec"))
	s.box(a, 1.5, .001, b, 1.51, .016, S.CHROME, STEEL)
	# 水槽：翻边、圆角、下水口、滤篮
	bowl_in(s, Vector3(0, .87, .33), .25, .185, 9.0, [[1.055, .0], [1.05, .003], [1.0, .003], [.985, -.008], [.965, -.15], [.93, -.17], [.5, -.176], [0, -.178]], S.CHROME, S.dim(STEEL, .92))
	turn(s, Vector3(0, .693, .33), [[.045, 0], [.042, .004], [.034, .003], [.03, -.002], [0, -.002]], 20, S.CHROME, STEEL)
	for i in 6: s.ell(Vector3(.018 * cos(i * TAU / 6), .6925, .33 + .018 * sin(i * TAU / 6)), Vector3(.004, .002, .004), 6, 2, S.PLAIN, INK)
	# 鹅颈龙头
	turn(s, Vector3(0, .87, .085), [[.027, 0], [.026, .006], [.018, .012], [.0165, .07], [.012, .08]], 18, S.CHROME, STEEL)
	hose(s, [Vector3(0, .94, .085), Vector3(0, 1.1, .085), Vector3(0, 1.175, .11), Vector3(0, 1.2, .165), Vector3(0, 1.175, .22), Vector3(0, 1.09, .24)], .0105, 10, S.CHROME, STEEL, 4)
	hose(s, [Vector3(0, 1.09, .24), Vector3(0, 1.06, .243)], .0135, 10, S.CHROME, STEEL)
	hose(s, [Vector3(.014, .925, .085), Vector3(.05, .945, .085), Vector3(.085, .975, .088)], .006, 7, S.CHROME, STEEL, 3, .0045)
	# 灶具
	s.push(Transform3D(Basis.IDENTITY, Vector3(stove, .87, .33)))
	hob(s)
	s.pop()
	_wok(s, Vector3(stove - .17, .909, .315))
	_pot(s, Vector3(stove + .17, .909, .315))
	for i in 3:
		var p := Vector3(stove + minf(.37, b - stove - .055) - i * .115, .87, .085)
		_jar(s, p, .043, .15, [fabric, IVORY, trim][i], wood)
	# 吊柜和油烟机
	var k := .68 if narrow else 1.0
	Shapes.bevel(s, -.4 * k, 1.52, .002, .4 * k, 2.27, .32, .004, S.WOOD, wood)
	for i in 2:
		var x := (-.397 + i * .398) * k
		front(s, x, 1.525, x + .394 * k, 2.265, .32, .019, S.PAINT if level else S.VENEER, IVORY if level else skin)
		var hx := (-.03 + i * .06)
		pull(s, Vector3(hx, 1.56, .339), Vector3(hx, 1.67, .339), trim)
	s.push(Transform3D(Basis.IDENTITY, Vector3(stove, 1.65, 0)))
	hood(s)
	s.pop()
	# 吊柜底下的沥碗架
	for z: float in [.05, .25]: hose(s, [Vector3(-.35 * k, 1.275, z), Vector3(.35 * k, 1.275, z)], .005, 6, S.CHROME, STEEL)
	for i in 15: hose(s, [Vector3(lerpf(-.34, .34, i / 14.0) * k, 1.279, .045), Vector3(lerpf(-.34, .34, i / 14.0) * k, 1.279, .255)], .0025, 5, S.CHROME, STEEL)
	for x: float in [-.35 * k, .35 * k]: hose(s, rounded([Vector3(x, 1.4, .012), Vector3(x, 1.275, .05), Vector3(x, 1.275, .25), Vector3(x, 1.32, .26)], .02), .005, 6, S.CHROME, STEEL)
	for i in 3:
		s.push(Transform3D(Basis.IDENTITY, Vector3((-.22 + i * .22) * k, 1.282, .15)))
		for j in i % 2 + 1:
			s.push(Transform3D(Basis.IDENTITY, Vector3(0, j * .026, 0)))
			bowl(s, .07, .06, [IVORY, fabric, WHITE][i])
			s.pop()
		s.pop()
	# 挂杆：汤勺、锅铲、漏勺
	if rack and stove > .9:
		var x0 := .44
		var x1 := stove - .4
		hose(s, [Vector3(x0, 1.38, .045), Vector3(x1, 1.38, .045)], .006, 8, S.CHROME, STEEL)
		for x: float in [x0 + .015, x1 - .015]: hose(s, [Vector3(x, 1.38, .012), Vector3(x, 1.38, .045)], .005, 6, S.CHROME, STEEL)
		for i in 3:
			var x := lerpf(x0 + .045, x1 - .045, i / 2.0)
			hose(s, [Vector3(x, 1.386, .046), Vector3(x, 1.392, .058), Vector3(x, 1.36, .062), Vector3(x, 1.355, .05)], .0022, 5, S.CHROME, STEEL, 3)
			hose(s, [Vector3(x, 1.36, .058), Vector3(x, 1.27, .058)], .0075, 7, S.WOOD, wood.darkened(.2))
			hose(s, [Vector3(x, 1.27, .058), Vector3(x, 1.13, .056)], .0035, 6, S.CHROME, STEEL)
			if i == 1: Shapes.bevel(s, x - .034, 1.05, .053, x + .034, 1.135, .057, .002, S.CHROME, STEEL)
			else:
				axis(s, Vector3(x, 1.1, .046), Vector3.BACK)
				turn(s, Vector3.ZERO, [[0, 0], [.022, .004], [.036, .022], [.034, .022], [.02, .007], [0, .004]], 16, S.CHROME, STEEL)
				s.pop()

## 两眼燃气灶，原点是台面上灶具正中
static func hob(s: Shaper) -> void:
	Shapes.bevel(s, -.352, 0, -.222, .352, .007, .222, .003, S.CHROME, STEEL)
	Shapes.bevel(s, -.346, .004, -.216, .346, .015, .216, .004, S.GLOSS, Color("15181c"))
	for x: float in [-.17, .17]:
		var o := Vector3(x, .015, -.015)
		turn(s, o, [[.088, 0], [.086, .003], [.06, .001], [.056, .001]], 28, S.CHROME, STEEL)
		turn(s, o, [[.05, 0], [.048, .014], [.034, .018], [.03, .013], [.024, .013], [.022, .02], [0, .021]], 24, S.METAL, Color("5b5549"))
		for i in 4:       # 四个爪的锅架
			var d := Vector3(cos(i * PI / 2 + PI / 4), 0, sin(i * PI / 2 + PI / 4))
			hose(s, rounded([o + d * .108, o + d * .112 + Vector3(0, .024, 0), o + d * .05 + Vector3(0, .02, 0)], .012, 2), .0055, 6, S.METAL, INK)
		hoop(s, o + Vector3(0, .004, 0), .108, .005, 28, S.METAL, INK)
		turn(s, Vector3(x * .32, .015, .17), [[.025, 0], [.024, .004], [.019, .006], [.018, .022], [.015, .025], [0, .025]], 20, S.CHROME, Color("aeb4b7"))
		s.box(x * .32 - .002, .04, .155, x * .32 + .002, .0412, .17, S.PLAIN, RED)

static func hood(s: Shaper) -> void:
	var c := Color("b9bfc2")
	Shapes.bevel(s, -.36, 0, .02, .36, .062, .5, .006, S.SATIN_STEEL, c)
	s.hexa([Vector3(-.352, .06, .49), Vector3(.352, .06, .49), Vector3(.352, .06, .02), Vector3(-.352, .06, .02), Vector3(-.17, .25, .3), Vector3(.17, .25, .3), Vector3(.17, .25, .02), Vector3(-.17, .25, .02)], S.SATIN_STEEL, c)
	Shapes.bevel(s, -.17, .24, .02, .17, .96, .3, .005, S.SATIN_STEEL, S.dim(c, 1.04))
	s.box(-.172, .58, .02, .172, .583, .302, S.PLAIN, Color("6f7679"))
	Shapes.bevel(s, -.12, .016, .497, .12, .046, .503, .002, S.GLOSS, INK)
	for i in 4: Shapes.bevel(s, -.072 + i * .036, .024, .502, -.05 + i * .036, .038, .506, .002, S.CHROME, STEEL)
	# 底下的油网和两盏小灯
	for x: float in [-.34, .01]:
		s.box(x, -.004, .06, x + .33, .001, .4, S.METAL, Color("6d7477"))
		for i in 11: s.box(x + .012, -.007, .075 + i * .029, x + .318, -.004, .088 + i * .029, S.CHROME, STEEL)
	for x: float in [-.2, .2]: Shapes.glow_quad(s, Vector3(x - .035, -.0015, .425), Vector3(x + .035, -.0015, .425), Vector3(x + .035, -.0015, .465), Vector3(x - .035, -.0015, .465), Vector3.DOWN, .8, Color("fff1d8"))

static func _wok(s: Shaper, o: Vector3) -> void:
	turn(s, o, [[0, 0], [.045, .002], [.1, .026], [.142, .066], [.16, .098], [.164, .1], [.163, .104], [.156, .102], [.138, .069], [.096, .03], [.04, .007], [0, .006]], 32, S.METAL, Color("30343a"))
	hose(s, [o + Vector3(-.1, .088, .12), o + Vector3(-.135, .108, .165), o + Vector3(-.165, .118, .2)], .008, 8, S.METAL, Color("30343a"), 3)
	hose(s, [o + Vector3(-.16, .117, .194), o + Vector3(-.22, .13, .262)], .012, 10, S.WOOD, Color("6b4428"), 0, .015)

static func _pot(s: Shaper, o: Vector3) -> void:
	turn(s, o, [[0, 0], [.108, 0], [.116, .006], [.118, .118], [.124, .122], [.124, .126], [.114, .126]], 32, S.CHROME, STEEL)
	turn(s, o, [[.122, .127], [.121, .132], [.09, .147], [.045, .157], [0, .16]], 32, S.CHROME, Color("d6dadb"))
	turn(s, o, [[.009, .158], [.009, .17], [.021, .174], [.022, .183], [.016, .189], [0, .19]], 16, S.PLAIN, INK)
	for k: float in [-1, 1]: hose(s, rounded([o + Vector3(k * .115, .098, -.035), o + Vector3(k * .152, .1, -.035), o + Vector3(k * .152, .1, .035), o + Vector3(k * .115, .098, .035)], .018), .006, 7, S.PLAIN, INK)

static func _jar(s: Shaper, o: Vector3, r: float, h: float, c: Color, lid: Color) -> void:
	turn(s, o, [[0, 0], [r * .9, 0], [r, .008], [r, h * .78], [r * .86, h * .86], [r * .86, h * .9]], 20, S.GLOSS, c)
	turn(s, o, [[r * .97, h * .88], [r, h * .9], [r, h * 1.06], [r * .9, h * 1.1], [0, h * 1.11]], 20, S.WOOD, lid)
	turn(s, o, [[r * 1.012, h * .2], [r * 1.012, h * .58]], 20, S.PLAIN, IVORY)
	turn(s, o, [[r * 1.016, h * .44], [r * 1.016, h * .5]], 20, S.PLAIN, S.dim(c, .55))

static func bowl(s: Shaper, r: float, h: float, c: Color) -> void:
	turn(s, Vector3.ZERO, [[r * .42, 0], [r * .44, h * .12], [r * .52, h * .16], [r * .8, h * .5], [r * .97, h * .92], [r, h], [r * .96, h], [r * .92, h * .92], [r * .75, h * .54], [r * .42, h * .25], [0, h * .22]], 24, S.GLOSS, c)
	hoop(s, Vector3(0, h * .8, 0), r * .925, .0012, 24, S.GLOSS, Color("5a7fa6"))

static func plate(s: Shaper, r: float, c: Color) -> void:
	turn(s, Vector3.ZERO, [[r * .55, 0], [r * .56, .006], [r * .75, .013], [r, .03], [r * .985, .033], [r * .74, .019], [r * .62, .012], [0, .011]], 28, S.GLOSS, c)
	hoop(s, Vector3(0, .0275, 0), r * .9, .0012, 28, S.GLOSS, Color("5a7fa6"))

## 冰箱的一扇门，轴在 x=0，往 -x 伸出去，背面 z=0
static func fridge_door(s: Shaper, w: float, y0: float, y1: float, c: Color) -> void:
	s.box(-w + .008, y0 + .008, -.012, -.008, y1 - .008, .002, S.PLAIN, Color("8a9194"))        # 门封条
	Shapes.bevel(s, -w, y0, 0, 0, y1, .046, .01, S.GLOSS, c)

# ───────── 桌椅 ─────────
static func table(s: Shaper, r: float, wood: Color) -> void:
	Shapes.bevel(s, -r, .702, -r, r, .73, r, .007, S.WOOD, wood)
	for q in [[-r + .06, -r + .045, r - .06, -r + .065], [-r + .06, r - .065, r - .06, r - .045], [-r + .045, -r + .06, -r + .065, r - .06], [r - .065, -r + .06, r - .045, r - .06]]:
		s.box(q[0], .635, q[1], q[2], .703, q[3], S.WOOD, wood.darkened(.14))
	for a: float in [-1, 1]:
		for b: float in [-1, 1]: leg(s, a * (r - .055), b * (r - .055), 0, .702, .017, .027, wood.darkened(.06))

## 靠背椅，坐的人朝 -z。座面 44 高
static func chair(s: Shaper, wood: Color, cloth: Color) -> void:
	var dark := wood.darkened(.1)
	Shapes.bevel(s, -.185, .418, -.18, .185, .44, .18, .008, S.WOOD, wood)
	Shapes.cushion(s, -.168, .435, -.162, .168, .468, .15, .014, S.CLOTH, cloth, .012)
	welt(s, -.168, -.162, .168, .15, .452, .02, S.dim(cloth, .78), .004)
	for x: float in [-.155, .155]:
		leg(s, x, -.15, 0, .418, .012, .018, dark, signf(x) * .012, -.012)
		leg(s, x, .155, 0, .418, .012, .018, dark, signf(x) * .012, .03)
		hose(s, [Vector3(x, .42, .162), Vector3(x, .64, .176), Vector3(x * .97, .875, .215)], .0145, 8, S.WOOD, dark, 3, .012)
		hose(s, [Vector3(x * 1.04, .2, -.155), Vector3(x * 1.04, .2, .17)], .008, 6, S.WOOD, dark)
		s.box(x - .012, .365, -.14, x + .012, .418, .145, S.WOOD, dark)
	s.box(-.145, .365, -.162, .145, .418, -.142, S.WOOD, dark)
	s.box(-.145, .365, .145, .145, .418, .165, S.WOOD, dark)
	hose(s, [Vector3(-.16, .24, 0), Vector3(.16, .24, 0)], .008, 6, S.WOOD, dark)
	# 靠背上三道弯过去的横档
	for q in [[.8, .068, .203], [.69, .034, .186], [.6, .034, .175]]:
		for k: float in [-1, 1]:
			sheet(s, steps(-.152, .152, 6), [0.0, 1.0], func(u: float, v: float) -> Vector3: return Vector3(u, q[0] + v * q[1], q[2] + v * .012 + .02 * (1 - pow(u / .152, 2)) + k * .007), Vector3(0, q[0], q[2] - k), k < 0, S.WOOD, wood)
		for v in 2:
			sheet(s, steps(-.152, .152, 6), [-1.0, 1.0], func(u: float, w: float) -> Vector3: return Vector3(u, q[0] + v * q[1], q[2] + v * .012 + .02 * (1 - pow(u / .152, 2)) + w * .007), Vector3(0, q[0] + (v * 2 - 1), q[2]), false, S.WOOD, wood)

## 一人份的碗筷，人坐在 +z 那边
static func setting(s: Shaper, cloth: Color) -> void:
	turn(s, Vector3.ZERO, [[.112, 0], [.112, .003], [0, .003]], 28, S.CLOTH, cloth)
	s.push(Transform3D(Basis.IDENTITY, Vector3(0, .003, 0)))
	bowl(s, .066, .058, WHITE)
	s.pop()
	s.ell(Vector3(0, .047, 0), Vector3(.055, .019, .055), 14, 6, S.PLAIN, Color("f7f5ee"))
	for x: float in [.088, .1]: hose(s, [Vector3(x, .009, -.1), Vector3(x + .004, .009, .1)], .0022, 6, S.WOOD, Color("5b3421"), 0, .0036)
	Shapes.bevel(s, .078, .002, -.07, .112, .007, -.058, .002, S.GLOSS, WHITE)

## 写字台：左边三个抽屉，右边放得进腿，底下塞着一张圆凳
static func desk(s: Shaper, wood: Color, trim: Color, cloth: Color) -> void:
	Shapes.bevel(s, -.51, .722, -.205, .51, .75, .232, .006, S.WOOD, wood)
	s.box(-.49, 0, -.195, -.13, .723, .19, S.VENEER, wood)
	for i in 3:
		var y := .055 + i * .222
		front(s, -.487, y, -.133, y + .217, .19, .018, S.VENEER, wood.lightened(.09), .03, .004)
		pull(s, Vector3(-.36, y + .15, .208), Vector3(-.26, y + .15, .208), trim, .022, .0045)
	Shapes.bevel(s, .462, 0, -.195, .49, .723, .2, .004, S.VENEER, wood)
	s.box(-.13, .3, -.195, .462, .723, -.178, S.VENEER, wood.darkened(.12))
	s.box(-.13, .66, .14, .462, .723, .158, S.WOOD, wood.darkened(.08))
	var o := Vector3(.17, 0, .035)
	turn(s, o, [[0, .4], [.135, .4], [.145, .408], [.145, .422], [.138, .43]], 24, S.WOOD, wood)
	turn(s, o, [[.136, .428], [.14, .44], [.13, .452], [.07, .457], [0, .458]], 24, S.CLOTH, cloth)
	for i in 4:
		var d := Vector3(cos(i * PI / 2 + PI / 4), 0, sin(i * PI / 2 + PI / 4))
		hose(s, [o + d * .15, o + d * .11 + Vector3(0, .402, 0)], .01, 8, S.WOOD, wood.darkened(.1), 0, .014)
	hoop(s, o + Vector3(0, .15, 0), .135, .006, 20, S.WOOD, wood.darkened(.1))

## 台式电脑，桌面在 y
static func computer(s: Shaper, y: float) -> void:
	Shapes.bevel(s, -.285, y + .105, -.135, .285, y + .435, -.112, .005, S.GLOSS, INK)
	Shapes.bevel(s, -.2, y + .16, -.155, .2, y + .37, -.13, .012, S.PLAIN, INK)
	s.quad(Vector3(-.277, y + .123, -.1112), Vector3(.277, y + .123, -.1112), Vector3(.277, y + .427, -.1112), Vector3(-.277, y + .427, -.1112), Vector3.BACK, S.GLOSS, Color("1a2c36"))
	Shapes.glow_quad(s, Vector3(.262, y + .112, -.1115), Vector3(.268, y + .112, -.1115), Vector3(.268, y + .115, -.1115), Vector3(.262, y + .115, -.1115), Vector3.BACK, 1.2, Color("66e08a"))
	hose(s, [Vector3(0, y + .01, -.15), Vector3(0, y + .12, -.16), Vector3(0, y + .24, -.15)], .016, 10, S.METAL, INK, 3)
	turn(s, Vector3(0, y, -.12), [[.095, 0], [.095, .005], [.088, .009], [.02, .013], [0, .013]], 28, S.GLOSS, INK, 1.15, .72)
	# 键盘：四排键和一根空格
	s.push(Transform3D(Basis(Vector3.RIGHT, .05), Vector3(-.03, y + .004, .1)))
	Shapes.bevel(s, -.205, 0, -.066, .205, .014, .066, .005, S.PLAIN, Color("2f353b"))
	for j in 4:
		for i in 14: s.box(-.196 + i * .0282, .014, -.057 + j * .0245, -.172 + i * .0282, .0195, -.037 + j * .0245, S.PLAIN, Color("4a525a") if (i + j) % 13 else Color("8b9297"), {ny = null})
	s.box(-.08, .014, .041, .07, .0195, .06, S.PLAIN, Color("4a525a"), {ny = null})
	s.pop()
	s.box(.2, y, .02, .37, y + .003, .18, S.CLOTH, Color("39505c"))
	Shapes.cushion(s, .262, y + .003, .055, .318, y + .033, .148, .014, S.PLAIN, INK)
	s.box(.2885, y + .029, .06, .2915, y + .035, .085, S.PLAIN, Color("8b9297"))
	hose(s, [Vector3(.29, y + .01, .055), Vector3(.3, y + .006, -.02), Vector3(.22, y + .006, -.1), Vector3(.12, y + .006, -.17)], .0022, 5, S.PLAIN, INK, 4)

# ───────── 沙发、床、电视 ─────────
## 布沙发：x 从 -1.19 到 1.19，背靠 z=.24；style 是靠背高低和扣子数
static func sofa(s: Shaper, style: int, cloth: Color, wood: Color, accent: Color) -> void:
	var dark := S.dim(cloth, .72)
	var high := .05 * style
	Shapes.cushion(s, -1.0, .1, .28, 1.0, .37, 1.055, .02, S.CLOTH, cloth.darkened(.14))
	hose(s, [Vector3(-.96, .115, 1.057), Vector3(.96, .115, 1.057)], .005, 5, S.CLOTH, dark)
	Shapes.cushion(s, -1.0, .3, .24, 1.0, .80 + high, .40, .06, S.CLOTH, cloth.darkened(.06))
	for x: float in [-1.09, 1.09]:
		for z: float in [.34, 1.02]: turn(s, Vector3(x, 0, z), [[.014, 0], [.017, .006], [.026, .1]], 12, S.WOOD, wood.darkened(.3))
		# 扶手：身子、卷过来的顶、正面的滚边
		var a := .59 + .04 * style
		Shapes.cushion(s, x - .1, .09, .27, x + .1, a - .02, 1.09, .035, S.CLOTH, cloth)
		Shapes.cushion(s, x - .115, a - .13, .262, x + .115, a + .015, 1.1, .068, S.CLOTH, cloth, .006)
		s.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(x, 0, 1.086)))
		welt(s, -.082, .115, .082, a - .15, 0, .03, dark, .005)
		s.pop()
	for i in 3:
		var x := (i - 1) * .655
		var w := .325
		Shapes.cushion(s, x - w, .345, .36, x + w, .485, 1.11, .05, S.CLOTH, cloth, .026)
		for y: float in [.364, .468]: welt(s, x - w + .011, .4, x + w - .011, 1.099, y, .045, dark)
		var top: float = .87 + high
		s.push(Transform3D(Basis(Vector3.RIGHT, -.09), Vector3(x, .47, .335)))
		var t := top - .47
		Shapes.cushion(s, -w, 0, 0, w, t, .185, .07, S.CLOTH, cloth.lightened(.05))
		# 靠背正面鼓起来，扣子处凹下去
		var pits := []
		for j in style + 1: pits.append(Vector2((j - style * .5) * .2, t * .56))
		sheet(s, steps(-w + .06, w - .06, 12), steps(.06, t - .06, 8), func(u: float, v: float) -> Vector3:
			var e := (1 - pow(u / (w - .06), 2)) * (1 - pow((v - t / 2) / (t / 2 - .06), 2))
			var dip := 0.0
			for q: Vector2 in pits: dip = maxf(dip, exp(-pow(Vector2(u, v).distance_to(q) / .045, 2)))
			return Vector3(u, v, .185 + .03 * pow(maxf(e, 0), .6) - .026 * dip), Vector3(0, t / 2, -1), true, S.CLOTH, cloth.lightened(.05))
		for q: Vector2 in pits: s.ell(Vector3(q.x, q.y, .191), Vector3(.012, .012, .006), 10, 4, S.CLOTH, dark)
		s.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO))
		welt(s, -w + .02, .02, w - .02, t - .02, -.166, .05, dark)
		s.pop()
		s.pop()
	for x: float in [-.76, .76]:
		s.push(Transform3D(Basis(Vector3.UP, -signf(x) * .35) * Basis(Vector3.RIGHT, PI / 2 - .3), Vector3(x, .672, .66)))
		pillow(s, .4, .38, .15, S.CLOTH, accent)
		s.pop()
	# 搭在扶手上的毯子
	var throw := accent.lerp(IVORY, .45)
	var arm := .605 + .04 * style
	sheet(s, [-.36, -.24, -.12, -.03, .03, .1, .17, .2, .24, .33, .46], steps(.6, .92, 7), func(u: float, v: float) -> Vector3:
		var hang := maxf(absf(u - .085) - .1, 0)
		var x := 1.09 + clampf(u - .085, -.1, .1) * 1.22 + signf(u - .085) * minf(hang, .012)
		return Vector3(x, arm + .012 - hang * 1.0 - .012 * pow(absf(u - .085) / .1, 2) * float(hang == 0) - .012 * float(hang > 0), v + .012 * sin(u * 9 + v * 3)), Vector3(1.09, .3, .76), true, S.CLOTH, throw)

## 双人床，x 是正中，床头在 z=.3。style 是床头分几块软包
static func bed(s: Shaper, x: float, level: int, style: int, wood: Color, cloth: Color, quilt: Color) -> void:
	var dark := wood.darkened(.12)
	for k: float in [-1, 1]:
		Shapes.bevel(s, x + k * .915 - .018, .24, .32, x + k * .915 + .018, .385, 2.5, .007, S.WOOD, wood)
		for z: float in [.36, 2.45]: leg(s, x + k * .88, z, 0, .26, .02, .032, dark)
	Shapes.bevel(s, x - .93, .24, 2.475, x + .93, .4, 2.51, .007, S.WOOD, wood)
	for i in 9: s.box(x - .9, .285, .42 + i * .24, x + .9, .305, .52 + i * .24, S.WOOD, wood.lightened(.2))
	s.box(x - .03, .235, .33, x + .03, .285, 2.48, S.WOOD, dark)
	# 床垫、滚边、床单
	Shapes.cushion(s, x - .895, .315, .335, x + .895, .492, 2.465, .04, S.CLOTH, IVORY, .004)
	for y: float in [.336, .47]: welt(s, x - .892, .34, x + .892, 2.462, y, .05, S.dim(IVORY, .86))
	# 床头：木框托着一块块软包
	if level:
		Shapes.bevel(s, x - .95, .2, .235, x + .95, 1.09, .305, .01, S.WOOD, wood)
	var n: int = [2, 4, 6][style]
	var w := 1.82 / n
	for i in n:
		var a := x - .91 + i * w
		Shapes.cushion(s, a + .003, .5, .3, a + w - .003, 1.06, .4, .035, S.CLOTH, cloth)
		if n < 6:
			for q in [[.38], [.3, .7]][int(n == 2)]: s.ell(Vector3(a + w * (q if n == 2 else .5), .8, .4), Vector3(.012, .012, .005), 10, 4, S.CLOTH, S.dim(cloth, .7))
	for u: float in [-.45, .45]:
		s.push(Transform3D(Basis(Vector3.UP, u * .09) * Basis(Vector3.RIGHT, .13), Vector3(x + u, .562, .68)))
		pillow(s, .76, .47, .19, S.CLOTH, IVORY)
		s.pop()
	blanket(s, x, .955, .97, 2.545, .558, .19, S.QUILT, quilt)
	blanket(s, x, .962, .965, 1.24, .568, .17, S.CLOTH, IVORY, .009)

## 电视柜（中间的抽屉另外画）和电视，朝 +z，墙在 z=.06
static func tv_stand(s: Shaper, wood: Color, trim: Color) -> void:
	Shapes.bevel(s, -.665, .468, .065, .665, .5, .418, .006, S.WOOD, wood)
	for x: float in [-.65, -.224, .206, .632]: s.box(x, .075, .075, x + .018, .47, .392, S.VENEER, wood)
	s.box(-.65, .072, .075, .65, .092, .395, S.VENEER, wood)
	s.box(-.65, .092, .075, .65, .47, .085, S.VENEER, wood.darkened(.3))
	for x: float in [-.6, .6]:
		for z: float in [.12, .36]: leg(s, x, z, 0, .073, .013, .02, wood.darkened(.25))
	for i in [0, 2]:
		var x: float = (i - 1) * .426
		front(s, x - .208, .096, x + .208, .464, .398, .02, S.VENEER, wood.lightened(.1), .034, .005)
		pull(s, Vector3(x - .055, .39, .418), Vector3(x + .055, .39, .418), trim, .024)

static func television(s: Shaper, tv: float, crt: bool) -> void:
	var y0 := .56
	var y1 := .575 + tv * 1.25
	if crt:
		Shapes.cushion(s, -tv, .505, .1, tv, .5 + tv * 1.5, .42, .03, S.GLOSS, INK)
		Shapes.cushion(s, -tv * .7, .54, .065, tv * .7, .46 + tv * 1.4, .16, .04, S.PLAIN, INK)
		sheet(s, steps(-tv * .88, tv * .88, 8), steps(y0 + .01, .56 + tv * 1.18, 6), func(u: float, v: float) -> Vector3:
			return Vector3(u, v, .421 + .012 * (1 - pow(u / (tv * .88), 2)) * (1 - pow((v - .56 - tv * .6) / (tv * .6), 2))), Vector3(0, .8, -2), true, S.GLOSS, Color("1b2f39"))
		for i in 4: s.box(tv * .4 + i * .02, .52, .419, tv * .4 + .012 + i * .02, .53, .424, S.PLAIN, STEEL)
		for k: float in [-1, 1]: hose(s, [Vector3(k * .02, .5 + tv * 1.5, .24), Vector3(k * .2, .72 + tv * 1.5, .2)], .003, 5, S.CHROME, STEEL, 0, .0018)
		return
	Shapes.bevel(s, -tv, y0, .218, tv, y1 + .012, .2465, .004, S.GLOSS, INK)
	Shapes.bevel(s, -tv * .72, y0 + .03, .165, tv * .72, y0 + tv * .85, .222, .016, S.PLAIN, INK)
	s.quad(Vector3(-tv + .01, y0 + .018, .2472), Vector3(tv - .01, y0 + .018, .2472), Vector3(tv - .01, y1 + .003, .2472), Vector3(-tv + .01, y1 + .003, .2472), Vector3.BACK, S.GLOSS, Color("16242d"))
	s.box(-.02, y0 + .006, .246, .02, y0 + .011, .2475, S.CHROME, STEEL)
	Shapes.glow_quad(s, Vector3(tv - .04, y0 + .007, .2475), Vector3(tv - .034, y0 + .007, .2475), Vector3(tv - .034, y0 + .011, .2475), Vector3(tv - .04, y0 + .011, .2475), Vector3.BACK, 1.4, Color("ff5a48"))
	for k: float in [-1, 1]:      # 八字脚
		var o := Vector3(k * tv * .7, y0 + .01, .225)
		for z: float in [.115, .375]: hose(s, rounded([o, o + Vector3(k * .008, -.035, (z - .225) * .5), Vector3(o.x + k * .02, .506, z)], .02), .0075, 8, S.METAL, INK)
	# 机顶盒、天线似的线
	Shapes.bevel(s, -.11, .502, .27, .08, .532, .385, .005, S.GLOSS, INK)
	Shapes.glow_quad(s, Vector3(.03, .513, .3858), Vector3(.062, .513, .3858), Vector3(.062, .522, .3858), Vector3(.03, .522, .3858), Vector3.BACK, 1.0, Color("6fe0a0"))
	hose(s, [Vector3(-.05, .512, .27), Vector3(-.03, .506, .17), Vector3(.05, .52, .13), Vector3(.06, .62, .17)], .003, 5, S.PLAIN, INK, 4)

# ───────── 墙上、地上的小东西 ─────────
## 五孔插座，正中在原点
static func socket(s: Shaper) -> void:
	Shapes.bevel(s, -.043, -.043, 0, .043, .043, .009, .003, S.GLOSS, Color("f2f0ea"))
	Shapes.bevel(s, -.036, -.036, .006, .036, .036, .0105, .002, S.GLOSS, WHITE)
	for x: float in [-.011, .011]: s.box(x - .0018, .012, .0105, x + .0018, .024, .0109, S.PLAIN, INK)
	for q in [[0.0, -.007, 0.0], [-.012, -.024, .5], [.012, -.024, -.5]]:
		s.push(Transform3D(Basis(Vector3.BACK, q[2]), Vector3(q[0], q[1], .0105)))
		s.box(-.0016, -.005, 0, .0016, .005, .0004, S.PLAIN, INK)
		s.pop()

## 门的执手：底板、弯把、锁眼。轴心在原点，把手朝 -x，门面朝 +z（z=0）。另一面绕 x 轴翻过去画，up 给 -1，锁眼还在下头
static func lever(s: Shaper, c: Color, up: float) -> void:
	Shapes.bevel(s, -.021, -.118, 0, .021, .118, .008, .003, S.CHROME, c)
	turn_z(s, Vector3(0, 0, .007), [[.017, 0], [.016, .004], [.011, .006], [.011, .034]], 14, S.CHROME, c)
	hose(s, [Vector3(0, 0, .035), Vector3(-.012, 0, .043), Vector3(-.045, .003 * up, .044), Vector3(-.09, 0, .043), Vector3(-.122, -.007 * up, .038)], .0095, 9, S.CHROME, c, 3, .0075)
	turn_z(s, Vector3(0, -.075 * up, .008), [[.0095, 0], [.009, .003], [0, .003]], 14, S.CHROME, S.dim(c, .8))
	s.box(-.0014, -.075 * up - .006, .011, .0014, -.075 * up + .006, .0114, S.PLAIN, INK)
	for y: float in [-.104, .104]: turn_z(s, Vector3(0, y, .008), [[.004, 0], [0, .0015]], 8, S.CHROME, S.dim(c, .75))

static func turn_z(s: Shaper, o: Vector3, profile: Array, sides: int, mat: int, c: Color) -> void:
	axis(s, o, Vector3.BACK)
	turn(s, Vector3.ZERO, profile, sides, mat, c)
	s.pop()

## 防盗门的一面：压出来的线条、猫眼、反锁旋钮、合页。门面 z=0 朝 +z；lock 是锁那边的 x，另一头是合页
static func steel_door(s: Shaper, w: float, h: float, lock: float, c: Color, trim: Color) -> void:
	var a := .1 if lock > w / 2 else .15
	var b := w - .25 + a
	for q in [[.1, .92], [1.02, h - .11]]:
		front(s, a, q[0], b, q[1], 0, .007, S.GLOSS, S.dim(c, 1.12), .02, .005)
		front(s, a + .07, q[0] + .07, b - .07, q[1] - .07, .001, .009, S.GLOSS, S.dim(c, 1.18), .016, .004)
	turn_z(s, Vector3((a + b) / 2, 1.5, .006), [[.017, 0], [.016, .004], [.01, .006], [.007, .003], [0, .003]], 16, S.CHROME, trim)
	Shapes.bevel(s, lock - .03, 1.18, 0, lock + .03, 1.31, .014, .004, S.CHROME, trim)
	turn_z(s, Vector3(lock, 1.245, .013), [[.018, 0], [.017, .006], [0, .007]], 16, S.CHROME, trim)
	Shapes.bevel(s, lock - .005, 1.228, .018, lock + .005, 1.262, .031, .003, S.CHROME, S.dim(trim, .85))
	Shapes.bevel(s, .02, .012, 0, w - .02, .05, .006, .002, S.CHROME, Color("8f9294"))
	var hinge := .004 if lock > w / 2 else w - .004
	for y: float in [.28, 1.0, 1.72]: hose(s, [Vector3(hinge, y, .012), Vector3(hinge, y + .12, .012)], .011, 8, S.CHROME, S.dim(STEEL, .55))

## 门套：一圈起线的木线条，两个上角斜着对缝。洞在 z=0 的墙面上朝 +z
static func architrave(s: Shaper, x0: float, x1: float, top: float, mat: int, c: Color) -> void:
	var shape := [[-.012, 0.0], [-.012, .010], [-.006, .016], [.010, .016], [.016, .011], [.040, .013], [.046, .019], [.056, .019], [.062, .014], [.062, 0.0]]
	for i in shape.size() - 1:
		var a: float = shape[i][0]
		var b: float = shape[i + 1][0]
		var za: float = shape[i][1]
		var zb: float = shape[i + 1][1]
		var n := Vector2(za - zb, b - a).normalized()      # 离洞口越远为正
		s.quad(Vector3(x0 - a, 0, za), Vector3(x0 - a, top + a, za), Vector3(x0 - b, top + b, zb), Vector3(x0 - b, 0, zb), Vector3(-n.x, 0, n.y), mat, c)
		s.quad(Vector3(x1 + a, 0, za), Vector3(x1 + a, top + a, za), Vector3(x1 + b, top + b, zb), Vector3(x1 + b, 0, zb), Vector3(n.x, 0, n.y), mat, c)
		s.quad(Vector3(x0 - a, top + a, za), Vector3(x1 + a, top + a, za), Vector3(x1 + b, top + b, zb), Vector3(x0 - b, top + b, zb), Vector3(0, n.x, n.y), mat, c)

## 踢脚线：上沿起一道圆线。墙面 z=0 朝 +z
static func skirting(s: Shaper, x0: float, x1: float, h: float, c: Color) -> void:
	var shape := [[0.0, .013], [h - .022, .013], [h - .014, .008], [h - .005, .008], [h, .003], [h, 0.0]]
	for i in shape.size() - 1:
		var a: Array = shape[i]
		var b: Array = shape[i + 1]
		s.quad(Vector3(x0, a[0], a[1]), Vector3(x1, a[0], a[1]), Vector3(x1, b[0], b[1]), Vector3(x0, b[0], b[1]), Vector3(0, a[1] - b[1], b[0] - a[0]).normalized(), S.VENEER, c)

## 拖鞋一只，脚尖朝 +z，长 24
static func slipper(s: Shaper, c: Color) -> void:
	turn(s, Vector3.ZERO, [[0, 0], [.105, 0], [.115, .006], [.115, .016], [.106, .021], [0, .019]], 20, S.CLOTH, S.dim(c, .55), .42, 1.05)
	sheet(s, steps(0, PI, 8), [0.0, .25, .5, .75, .92, 1.0], func(t: float, v: float) -> Vector3:
		var z := lerpf(.005, .118, v)
		var half := .046 * sqrt(maxf(0.0, 1.0 - pow(z / .122, 2)))
		return Vector3(cos(t) * half * 1.06, .018 + sin(t) * lerpf(.05, .018, v), z), Vector3(0, .0, .05), true, S.CLOTH, c)

## 收起来的长柄伞，挂在 (0,0,0) 的钩子上往下垂
static func umbrella(s: Shaper, c: Color, wood: Color) -> void:
	hose(s, [Vector3(.055, -.05, 0), Vector3(.05, .0, 0), Vector3(.02, .02, 0), Vector3(-.005, -.005, 0), Vector3(-.005, -.17, 0)], .0085, 9, S.WOOD, wood, 4)
	turn(s, Vector3(-.005, -.2, 0), [[.012, 0], [.0125, .035], [.009, .04]], 12, S.CHROME, GOLD)
	sheet(s, steps(0, TAU, 32), [0.0, .05, .2, .45, .7, .9, 1.0], func(t: float, v: float) -> Vector3:
		var r := lerpf(.034, .008, v) * (1 + .22 * cos(t * 8 + v * 5)) * (1.0 if v > .02 else .6)
		return Vector3(-.005 + cos(t) * r, lerpf(-.2, -.88, v), sin(t) * r), Vector3(-.005, -.5, 0), true, S.CLOTH, c)
	hoop(s, Vector3(-.005, -.38, 0), .031, .004, 14, S.CLOTH, S.dim(c, .7))
	hose(s, [Vector3(-.005, -.86, 0), Vector3(-.005, -.94, 0)], .0045, 7, S.CHROME, STEEL, 0, .003)

## 老式暖壶，38 高
static func thermos(s: Shaper, c: Color) -> void:
	turn(s, Vector3.ZERO, [[0, 0], [.074, 0], [.081, .008], [.081, .022], [.078, .026], [.078, .215], [.081, .219], [.081, .232], [.07, .25], [.048, .285], [.036, .3], [.034, .325]], 28, S.GLOSS, c)
	for y: float in [.022, .222]: hoop(s, Vector3(0, y, 0), .0795, .0035, 28, S.CHROME, STEEL)
	turn(s, Vector3.ZERO, [[.0375, .318], [.04, .322], [.039, .372], [.034, .38], [0, .381]], 22, S.CHROME, STEEL)
	hose(s, [Vector3(0, .235, .074), Vector3(0, .248, .115), Vector3(0, .2, .138), Vector3(0, .12, .13), Vector3(0, .09, .078)], .0075, 8, S.GLOSS, INK, 4)
	s.ell(Vector3(.05, .13, .06), Vector3(.02, .03, .006), 10, 5, S.GLOSS, GOLD)

# ───────── 架子上的零碎 ─────────
## 占地 1×1、高不过 1.4 的单位模型，由 住家陈设.gd 缩放摆放
static func model(s: Shaper, k: String, c: Color, wood: Color) -> void:
	match k:
		"瓶", "泵", "酒", "奶":
			var tall := 1.0 if k != "酒" else 1.12
			var neck := .82 if k != "酒" else .68
			turn(s, Vector3.ZERO, [[0, 0], [.25, 0], [.275, .03], [.275, neck * .72], [.25, neck * .84], [.13, neck], [.105, neck + .04], [.105, tall - .07]], 22, S.GLOSS, c)
			turn(s, Vector3.ZERO, [[.281, .16], [.281, .5]], 22, S.PLAIN, IVORY if c != IVORY else JADE)
			turn(s, Vector3.ZERO, [[.284, .38], [.284, .43]], 22, S.PLAIN, GOLD if c != GOLD else RED)
			for i in 3: turn(s, Vector3.ZERO, [[.284, .22 + i * .045], [.284, .235 + i * .045]], 22, S.PLAIN, INK)
			match k:
				"泵":
					turn(s, Vector3.ZERO, [[.13, .9], [.135, .92], [.135, 1.0], [.06, 1.03], [.045, 1.05], [.045, 1.2]], 14, S.PLAIN, WHITE)
					Shapes.bevel(s, -.1, 1.19, -.07, .1, 1.26, .07, .02, S.PLAIN, WHITE)
					hose(s, [Vector3(.08, 1.225, 0), Vector3(.2, 1.225, 0), Vector3(.27, 1.16, 0)], .032, 7, S.PLAIN, WHITE, 3, .024)
				"奶":
					turn(s, Vector3.ZERO, [[.15, .9], [.155, .92], [.155, 1.02], [.13, 1.04]], 18, S.PLAIN, JADE)
					turn(s, Vector3.ZERO, [[.13, 1.04], [.1, 1.1], [.05, 1.15], [.045, 1.21], [.03, 1.24], [0, 1.245]], 16, S.PLAIN, GOLD)
				_: turn(s, Vector3.ZERO, [[.118, tall - .11], [.122, tall - .1], [.122, tall + .02], [.11, tall + .04], [0, tall + .04]], 16, S.GLOSS if k == "瓶" else S.WOOD, WHITE if k == "瓶" else Color("7a4a30"))
		"书":
			for i in 5:
				var w := .155 + .02 * (i * 3 % 4)
				var tall := .8 + (i * 7 % 4) * .08
				var tone: Color = [RED, IVORY, c, INK, JADE][i]
				s.push(Transform3D(Basis(Vector3.BACK, 0.0 if i < 4 else .1), Vector3(-.48 + i * .19, 0, 0)))
				s.box(.014, .015, -.33, w - .014, tall - .02, .3, S.PLAIN, Color("efe7d2"))
				for x: float in [0.0, w - .016]: s.box(x, 0, -.35, x + .016, tall, .31, S.CLOTH, tone)
				Shapes.cushion(s, 0, 0, .28, w, tall, .35, .025, S.CLOTH, tone, 0.0, 2)
				for y: float in [tall - .2, tall - .15, .12]: s.box(.022, y, .3496, w - .022, y + .016, .353, S.PLAIN, GOLD)
				s.box(w * .3, tall * .36, .3496, w * .7, tall * .62, .353, S.PLAIN, S.dim(GOLD, 1.1))
				s.pop()
		"报":
			for i in 4:
				s.push(Transform3D(Basis(Vector3.UP, [.04, -.05, .02, -.02][i]), Vector3(0, i * .062, 0)))
				Shapes.cushion(s, -.45, 0, -.34, .45, .058, .34, .027, S.PLAIN, [Color("dcd6c8"), Color("e6e1d6"), Color("d8d2c4"), Color("ebe7dd")][i], 0.0, 2)
				s.pop()
			s.box(-.36, .2445, -.29, .3, .2465, -.2, S.PLAIN, INK)
			s.box(-.36, .2445, -.15, -.03, .2465, .12, S.PLAIN, Color("8d9496"))
			for i in 7: s.box(.02, .2445, -.15 + i * .058, .37, .2465, -.125 + i * .058, S.PLAIN, Color("6b7073"))
			for i in 2: s.box(-.36, .2445, .17 + i * .058, -.03, .2465, .195 + i * .058, S.PLAIN, Color("6b7073"))
		"叠":
			for i in 3:
				s.push(Transform3D(Basis(Vector3.UP, [.05, -.07, .03][i]), Vector3(0, i * .098, 0)))
				s.box(-.41, .01, -.325, .4, .078, .325, S.PLAIN, Color("f1ebda"))
				for y: float in [0.0, .078]: Shapes.bevel(s, -.43, y, -.34, .42, y + .014, .34, .006, S.PLAIN, [JADE, IVORY, c][i])
				Shapes.cushion(s, -.45, 0, -.34, -.405, .092, .34, .02, S.PLAIN, [JADE, IVORY, c][i].darkened(.12), 0.0, 2)
				s.pop()
			s.box(-.16, .2885, -.18, .2, .291, .02, S.PLAIN, IVORY)
		"布":
			for i in 3:
				var tone: Color = [IVORY, c, c.lightened(.25)][i]
				Shapes.cushion(s, -.45 + i * .02, i * .13, -.35, .45 - i * .025, .125 + i * .13, .36, .06, S.CLOTH, tone, .015)
				hose(s, [Vector3(-.4 + i * .02, .064 + i * .13, .356), Vector3(.4 - i * .025, .064 + i * .13, .356)], .008, 4, S.CLOTH, S.dim(tone, .7))
			for x: float in [-.3, .3]: s.box(x - .012, .388, -.3, x + .012, .4, .3, S.CLOTH, S.dim(c, .8))
		"相", "奖", "画":
			s.push(Transform3D(Basis(Vector3.RIGHT, -.1), Vector3(0, .012, .06)))
			front(s, -.46, 0, .46, 1.08, -.05, .075, S.WOOD, wood, .06, .02)
			s.decal(Vector3(0, .54, .0075), .8, .95, S.AT.picture if k == "相" else (S.AT.plaque if k == "奖" else S.AT.flower))
			s.pop()
			s.push(Transform3D(Basis(Vector3.RIGHT, .32), Vector3(0, .7, -.1)))
			Shapes.bevel(s, -.07, -.735, -.02, .07, 0, 0, .006, S.WOOD, wood.darkened(.3))
			s.pop()
		"花", "盆", "土":
			var clay := c.lerp(Color("b0613f"), .5)
			turn(s, Vector3.ZERO, [[0, 0], [.33, 0], [.38, .05], [.36, .055], [.3, .03]], 22, S.PAINT, clay.darkened(.12))
			turn(s, Vector3.ZERO, [[.23, .03], [.25, .045], [.34, .4], [.39, .405], [.4, .42], [.4, .49], [.385, .5], [.35, .5], [.335, .45]], 22, S.PAINT, clay)
			turn(s, Vector3.ZERO, [[.345, .455], [.2, .475], [0, .485]], 16, S.SOIL, Color("4f3a2a"))
			if k == "土":
				for i in 3: s.leaf(Vector3(.05, .47, 0), Vector3(cos(i * 2.1), 1.6, sin(i * 2.1)), .2, .09, Color("7ba05a"), 0)
				return
			for i in 13:
				var a := i * 2.4
				var up := .35 + (i * 5 % 7) * .16
				var out := .22 + (i % 4) * .05
				s.leaf(Vector3(cos(a) * .06, .47, sin(a) * .06), Vector3(cos(a), up * 1.7, sin(a)), minf(.42 + .05 * (i % 4), .44), out * .52, Color("4c7f45").lightened(.05 * (i % 4)), 0)
			if k == "花":
				for i in 4:
					var tip := Vector3(cos(i * 1.7 + .4) * (.12 + .05 * i), 1.02 + (i * 3 % 4) * .07, sin(i * 1.7 + .4) * (.12 + .05 * i))
					hose(s, [Vector3(0, .47, 0), tip * Vector3(.6, .75, .6), tip], .012, 5, S.PLAIN, Color("5f8a4a"), 3)
					for j in 6:
						var d := Vector3(cos(j * TAU / 6), .55, sin(j * TAU / 6))
						s.leaf(tip, d, .13, .1, RED.lightened(.08 * (j % 2)), 0)
					s.ell(tip + Vector3.UP * .02, Vector3(.035, .03, .035), 8, 4, S.PLAIN, GOLD)
		"罐":
			turn(s, Vector3.ZERO, [[0, 0], [.29, 0], [.32, .03], [.32, .56], [.3, .6]], 24, S.GLOSS, c)
			turn(s, Vector3.ZERO, [[.33, .58], [.335, .6], [.335, .69], [.31, .72], [.1, .74], [0, .74]], 24, S.GLOSS, c.darkened(.18))
			turn(s, Vector3.ZERO, [[.05, .73], [.045, .77], [.075, .8], [.07, .84], [0, .86]], 14, S.CHROME, GOLD)
			turn(s, Vector3.ZERO, [[.325, .16], [.325, .44]], 24, S.PLAIN, IVORY if c != IVORY else GOLD)
			for y: float in [.13, .45]: turn(s, Vector3.ZERO, [[.327, y], [.327, y + .02]], 24, S.PLAIN, GOLD if c != GOLD else INK)
		"茶", "水壶":
			turn(s, Vector3.ZERO, [[0, 0], [.2, 0], [.22, .025], [.31, .14], [.345, .28], [.32, .42], [.22, .53], [.17, .55]], 26, S.GLOSS, c)
			turn(s, Vector3.ZERO, [[.19, .545], [.19, .565], [.14, .605], [.05, .63], [.035, .65], [.06, .69], [.045, .725], [0, .735]], 20, S.GLOSS, c.lightened(.12))
			hose(s, [Vector3(-.27, .2, 0), Vector3(-.38, .28, 0), Vector3(-.42, .44, 0), Vector3(-.49, .55, 0)], .085, 10, S.GLOSS, c, 4, .035)
			if k == "茶": hose(s, [Vector3(.27, .43, 0), Vector3(.4, .47, 0), Vector3(.47, .36, 0), Vector3(.43, .22, 0), Vector3(.31, .16, 0)], .032, 8, S.GLOSS, c, 4)
			else: hose(s, [Vector3(.22, .5, 0), Vector3(.2, .85, 0), Vector3(0, .95, 0), Vector3(-.2, .85, 0), Vector3(-.22, .5, 0)], .026, 8, S.PLAIN, INK, 4)
		"杯", "笔":
			var tall := .62
			turn(s, Vector3.ZERO, [[0, 0], [.24, 0], [.275, .03], [.3, .2], [.305, tall - .02], [.295, tall], [.275, tall - .01], [.27, .2], [.24, .06], [0, .05]], 26, S.GLOSS, c)
			for y: float in [.12, .5]: turn(s, Vector3.ZERO, [[.308, y], [.309, y + .02]], 26, S.GLOSS, IVORY if c != IVORY else GOLD)
			if k == "杯":
				hose(s, [Vector3(.28, .5, 0), Vector3(.42, .5, 0), Vector3(.48, .36, 0), Vector3(.42, .2, 0), Vector3(.28, .15, 0)], .034, 8, S.GLOSS, c, 4)
				turn(s, Vector3.ZERO, [[.272, .46], [0, .462]], 22, S.GLOSS, Color("7a4a26"))
			else:
				for i in 5:
					var a := i * 1.27
					var foot := Vector3(cos(a) * -.1, .07, sin(a) * -.1)
					var tip := Vector3(cos(a) * .2, .95 + (i * 3 % 5) * .07, sin(a) * .2)
					hose(s, [foot, tip], .027, 6, S.PLAIN, [GOLD, RED, JADE, INK, Color("5e7897")][i])
					hose(s, [tip, tip + (tip - foot).normalized() * .07], .024, 6, S.PLAIN, [Color("e6c69a"), WHITE, Color("e6c69a"), STEEL, Color("e6c69a")][i], 0, .004)
		"壶":
			turn(s, Vector3.ZERO, [[0, 0], [.26, 0], [.29, .03], [.29, .84], [.27, .9], [.2, .95]], 24, S.GLOSS, c)
			turn(s, Vector3.ZERO, [[.21, .93], [.215, .95], [.21, 1.16], [.17, 1.2], [0, 1.21]], 22, S.CHROME, STEEL)
			for y: float in [.06, .82]: turn(s, Vector3.ZERO, [[.294, y], [.294, y + .035]], 24, S.CHROME, STEEL)
			hose(s, [Vector3(.27, .8, 0), Vector3(.41, .78, 0), Vector3(.45, .6, 0), Vector3(.41, .36, 0), Vector3(.28, .32, 0)], .036, 8, S.PLAIN, INK, 4)
		"纸":
			turn(s, Vector3.ZERO, [[.11, .02], [.11, 0], [.33, 0], [.345, .02], [.345, .64], [.33, .66], [.11, .66], [.11, .02]], 28, S.PLAIN, Color("f5f2ea"))
			turn(s, Vector3.ZERO, [[.118, .655], [.106, .655], [.106, .01]], 18, S.PLAIN, Color("b08a5c"))
			for i in 4: hoop(s, Vector3(0, .6605, 0), .16 + i * .045, .002, 24, S.PLAIN, Color("ddd8cc"))
			Shapes.bevel(s, -.02, .05, .338, .34, .64, .35, .004, S.PLAIN, Color("f5f2ea"))
		"灯":
			turn(s, Vector3.ZERO, [[0, 0], [.3, 0], [.32, .02], [.3, .05], [.1, .09], [.06, .13], [.1, .26], [.13, .38], [.09, .52], [.035, .58], [.03, .8]], 24, S.GLOSS, c if c != IVORY else JADE)
			turn(s, Vector3.ZERO, [[.46, .7], [.27, 1.24], [.262, 1.24], [.452, .7]], 28, S.CLOTH, IVORY)
			hoop(s, Vector3(0, .705, 0), .458, .011, 28, S.CLOTH, GOLD)
			hoop(s, Vector3(0, 1.235, 0), .267, .009, 24, S.CLOTH, GOLD)
			s.ell(Vector3(0, .9, 0), Vector3(.09, .12, .09), 12, 7, S.GLOSS, Color("fff3d6"))
			hose(s, [Vector3(.15, .8, 0), Vector3(.15, .62, 0)], .006, 4, S.CHROME, GOLD)
			s.ell(Vector3(.15, .61, 0), Vector3.ONE * .02, 6, 4, S.CHROME, GOLD)
		"碗", "菜", "果":
			turn(s, Vector3.ZERO, [[.2, 0], [.21, .04], [.24, .06], [.38, .2], [.46, .33], [.465, .35], [.44, .35], [.36, .225], [.22, .1], [0, .09]], 28, S.GLOSS, c)
			hoop(s, Vector3(0, .32, 0), .452, .006, 28, S.GLOSS, GOLD if c != GOLD else IVORY)
			if k == "碗": return
			for i in 6:
				var p := Vector3(.22 * cos(i * 1.257), .3, .22 * sin(i * 1.257)) if i < 5 else Vector3(0, .43, 0)
				if k == "菜": s.ell(p, Vector3(.17, .13, .17), 12, 6, S.PLAIN, [Color("5e8a43"), RED, Color("7ea352")][i % 3], .1)
				else:
					var tone: Color = [RED, Color("dd9434"), Color("b9b04a")][i % 3]
					s.push(Transform3D(Basis(Vector3(cos(i), 0, sin(i)), .3), p))
					turn(s, Vector3(0, -.13, 0), [[0, .02], [.06, 0], [.13, .06], [.155, .14], [.13, .23], [.07, .265], [.02, .25], [0, .235]], 16, S.GLOSS, tone)
					hose(s, [Vector3(0, .11, 0), Vector3(.02, .17, 0)], .009, 5, S.WOOD, Color("5b3a20"))
					s.pop()
		"篮":
			for j in 6: hoop(s, Vector3(0, .03 + j * .055, 0), .3 + j * .027, .028, 24, S.STRAW, Color("b98a4e").lightened(.06 * (j % 2)))
			turn(s, Vector3.ZERO, [[.29, .012], [0, .014]], 18, S.STRAW, Color("a87a44"))
			for i in 16:
				var d := Vector3(cos(i * TAU / 16), 0, sin(i * TAU / 16))
				hose(s, [d * .315 + Vector3(0, .0, 0), d * .465 + Vector3(0, .33, 0)], .013, 5, S.STRAW, Color("9a6e3c"))
			hoop(s, Vector3(0, .345, 0), .45, .034, 26, S.STRAW, Color("9a6e3c"))
			hose(s, [Vector3(-.45, .33, 0), Vector3(-.36, .85, 0), Vector3(0, 1.08, 0), Vector3(.36, .85, 0), Vector3(.45, .33, 0)], .03, 8, S.STRAW, Color("9a6e3c"), 4)
			for i in 5: s.ell(Vector3(.2 * cos(i * 1.257), .31, .2 * sin(i * 1.257)), Vector3(.14, .13, .14), 12, 6, S.GLOSS, [RED, GOLD, JADE][i % 3])
		"锅":
			turn(s, Vector3.ZERO, [[0, 0], [.34, 0], [.39, .04], [.405, .5], [.425, .52], [.425, .545], [.39, .545]], 30, S.GLOSS, c)
			turn(s, Vector3.ZERO, [[.418, .548], [.41, .57], [.3, .65], [.12, .69], [0, .695]], 30, S.GLOSS, c.lightened(.1))
			turn(s, Vector3.ZERO, [[.04, .69], [.035, .74], [.08, .77], [.08, .8], [.05, .83], [0, .835]], 16, S.PLAIN, INK)
			for q: float in [-1, 1]: hose(s, rounded([Vector3(q * .39, .43, -.1), Vector3(q * .49, .44, -.1), Vector3(q * .49, .44, .1), Vector3(q * .39, .43, .1)], .05), .02, 7, S.PLAIN, INK)
		"饭锅":
			Shapes.cushion(s, -.4, .02, -.4, .4, .52, .4, .13, S.GLOSS, IVORY)
			Shapes.cushion(s, -.39, .49, -.39, .39, .74, .39, .12, S.GLOSS, c, .02)
			for q: float in [-.25, .25]: turn(s, Vector3(q, 0, .2), [[.04, 0], [.04, .03]], 10, S.PLAIN, INK)
			Shapes.bevel(s, -.17, .14, .39, .17, .43, .415, .02, S.GLOSS, INK)
			Shapes.glow_quad(s, Vector3(-.12, .31, .4155), Vector3(.12, .31, .4155), Vector3(.12, .39, .4155), Vector3(-.12, .39, .4155), Vector3.BACK, .6, Color("ffb35a"))
			for i in 3: Shapes.bevel(s, -.12 + i * .09, .19, .413, -.06 + i * .09, .25, .425, .008, S.PLAIN, WHITE)
			Shapes.bevel(s, -.07, .68, .34, .07, .73, .42, .015, S.CHROME, STEEL)
			hose(s, [Vector3(-.37, .55, -.05), Vector3(-.3, .84, -.05), Vector3(0, .9, -.05), Vector3(.3, .84, -.05), Vector3(.37, .55, -.05)], .024, 8, S.PLAIN, INK, 4)
			turn(s, Vector3(.0, .75, -.24), [[.05, 0], [.05, .03], [.02, .035], [0, .02]], 12, S.PLAIN, INK)
		"车":
			Shapes.cushion(s, -.47, .1, -.22, .47, .33, .22, .07, S.GLOSS, c)
			s.hexa([Vector3(-.3, .32, .19), Vector3(.24, .32, .19), Vector3(.24, .32, -.19), Vector3(-.3, .32, -.19), Vector3(-.2, .54, .15), Vector3(.12, .54, .15), Vector3(.12, .54, -.15), Vector3(-.2, .54, -.15)], S.GLOSS, Color("2c4552"))
			Shapes.bevel(s, -.21, .53, -.16, .13, .56, .16, .012, S.GLOSS, c)
			for x: float in [-.29, .28]:
				for z: float in [-1, 1]:
					axis(s, Vector3(x, .115, z * .19), Vector3(0, 0, z))
					turn(s, Vector3.ZERO, [[.1, 0], [.115, .015], [.115, .05], [.1, .062], [.07, .062], [.066, .05]], 20, S.PLAIN, INK)
					turn(s, Vector3.ZERO, [[.068, .05], [.02, .058], [0, .062]], 14, S.CHROME, STEEL)
					s.pop()
			for z: float in [-.14, .14]:
				s.ell(Vector3(-.465, .24, z), Vector3(.014, .035, .04), 10, 5, S.GLOSS, Color("fff0c0"))
				s.ell(Vector3(.465, .24, z), Vector3(.012, .03, .035), 10, 5, S.GLOSS, RED)
			for x: float in [-.48, .455]: Shapes.bevel(s, x, .11, -.2, x + .025, .16, .2, .008, S.CHROME, STEEL)
		"球":
			s.ell(Vector3(0, .42, 0), Vector3.ONE * .42, 24, 14, S.GLOSS, c)
			for a: float in [0.0, PI / 2]:
				s.push(Transform3D(Basis(Vector3.RIGHT, .5) * Basis(Vector3.BACK, a), Vector3(0, .42, 0)))
				turn(s, Vector3.ZERO, [[.4215, -.03], [.423, 0], [.4215, .03]], 28, S.GLOSS, GOLD if c != GOLD else IVORY)
				s.pop()
		"仪":
			turn(s, Vector3.ZERO, [[0, 0], [.27, 0], [.29, .02], [.27, .05], [.07, .08], [.045, .11], [.045, .2]], 24, S.WOOD, wood)
			s.push(Transform3D(Basis(Vector3.BACK, .4), Vector3(0, .69, 0)))
			var arc := []
			for i in 13: arc.append(Vector3(sin(PI + i * PI / 12) * .455, cos(PI + i * PI / 12) * .455, 0))
			hose(s, arc, .018, 7, S.CHROME, GOLD)
			s.ell(Vector3.ZERO, Vector3.ONE * .4, 26, 15, S.GLOSS, Color("4a86b0"))
			for q in [[.3, .4, .17], [1.0, .1, .2], [1.5, .55, .24], [2.2, .3, .19], [3.4, .45, .2], [3.7, -.35, .16], [5.0, -.2, .15], [5.6, .6, .15]]:     # 几块陆地
				var d := Vector3(cos(q[1]) * cos(q[0]), sin(q[1]), cos(q[1]) * sin(q[0]))
				axis(s, d * .385, d)
				turn(s, Vector3.ZERO, [[q[2], -.03 - q[2] * .1], [q[2] * .7, .004], [q[2] * .3, .018], [0, .02]], 9, S.PLAIN, [Color("8fae62"), Color("cdb46a")][int(q[0] * 3) % 2], 1.0, .75)
				s.pop()
			s.pop()
		"遥控", "计算器", "电话":
			Shapes.bevel(s, -.22, 0, -.48, .22, .085, .48, .025, S.PLAIN, INK if k != "电话" else IVORY)
			if k == "遥控": turn(s, Vector3(-.12, .085, -.38), [[.045, 0], [.04, .014], [0, .016]], 14, S.PLAIN, RED)
			else: s.box(-.17, .085, -.41, .17, .089, -.16, S.GLOSS, Color("9fb59a") if k == "计算器" else JADE, {ny = null})
			for i in 12:
				var x: float = (i % 3 - 1) * .125
				var z := i / 3 * .135 - .03
				if k == "遥控": turn(s, Vector3(x, .085, z), [[.04, 0], [.036, .012], [0, .014]], 10, S.PLAIN, STEEL)
				else: Shapes.bevel(s, x - .045, .083, z - .045, x + .045, .112, z + .045, .01, S.PLAIN, WHITE if i % 5 else GOLD)
			if k == "遥控":
				hoop(s, Vector3(0, .087, -.21), .1, .014, 18, S.PLAIN, STEEL)
			if k == "电话":
				hose(s, [Vector3(-.34, .2, -.4), Vector3(-.34, .235, -.2), Vector3(-.34, .235, .2), Vector3(-.34, .2, .4)], .055, 9, S.GLOSS, RED, 3)
				for z: float in [-.38, .38]: turn(s, Vector3(-.34, .06, z), [[.09, 0], [.1, .02], [.1, .09], [.06, .16]], 14, S.GLOSS, RED)
				Shapes.bevel(s, -.42, 0, -.46, -.23, .07, .46, .02, S.PLAIN, IVORY)
				var coil := []
				for i in 48: coil.append(Vector3(-.4 + .022 * cos(i * 1.05), .03 + .022 * sin(i * 1.05), .47) + Vector3(i * .006, 0, .012 * sin(i * .13)))
				hose(s, coil, .006, 4, S.PLAIN, RED)
		"刀":
			s.push(Transform3D(Basis(Vector3.RIGHT, -.14), Vector3(0, .03, 0)))
			Shapes.bevel(s, -.4, 0, -.17, .4, .6, .17, .025, S.WOOD, wood)
			for i in 4:
				var x := -.28 + i * .19
				s.box(x - .05, .601, -.012, x + .05, .604, .012, S.PLAIN, INK)
				s.box(x - .045, .6, -.007, x + .045, .68, .007, S.CHROME, STEEL)
				Shapes.cushion(s, x - .036, .67, -.036, x + .036, 1.04 + .05 * (i % 2), .036, .022, S.PLAIN, INK, 0.0, 2)
				for y: float in [.76, .92]: s.ell(Vector3(x, y, .036), Vector3(.012, .012, .004), 8, 3, S.CHROME, STEEL)
			s.pop()
		"镜":
			turn(s, Vector3.ZERO, [[0, 0], [.27, 0], [.29, .02], [.26, .05], [.05, .08], [.03, .12], [.028, .34], [.05, .37]], 24, S.CHROME, GOLD)
			s.push(Transform3D(Basis(Vector3.RIGHT, -.16), Vector3(0, .8, 0)))
			turn_z(s, Vector3.ZERO, [[0, -.03], [.4, -.03], [.435, -.015], [.44, .01], [.425, .03], [.4, .03], [.395, .015]], 32, S.CHROME, GOLD)
			turn_z(s, Vector3.ZERO, [[.4, .014], [0, .0145]], 32, S.CHROME, Color("dfe8ea"))
			s.pop()
		"包", "袋":
			Shapes.cushion(s, -.46, 0, -.28, .46, .76, .28, .12, S.CLOTH, c, .02)
			Shapes.cushion(s, -.35, .07, .25, .35, .44, .34, .045, S.CLOTH, c.darkened(.1))
			hose(s, [Vector3(-.3, .4, .343), Vector3(.3, .4, .343)], .012, 5, S.CHROME, STEEL)
			hose(s, [Vector3(-.4, .775, 0), Vector3(.4, .775, 0)], .014, 5, S.PLAIN, INK)
			for z: float in [-.16, .16]: hose(s, [Vector3(-.2, .58, z * 1.75), Vector3(-.2, .84, z), Vector3(-.12, 1.02, z * .7), Vector3(.12, 1.02, z * .7), Vector3(.2, .84, z), Vector3(.2, .58, z * 1.75)], .022, 6, S.CLOTH, S.dim(c, .6), 4)
			for x: float in [-.2, .2]: Shapes.bevel(s, x - .035, .54, .275, x + .035, .61, .295, .008, S.CHROME, GOLD)
		"盒", "药":
			Shapes.bevel(s, -.46, 0, -.34, .46, .36, .34, .025, S.GLOSS if k == "药" else S.PAINT, c)
			Shapes.bevel(s, -.475, .37, -.355, .475, .52, .355, .03, S.GLOSS if k == "药" else S.PAINT, c.lightened(.08))
			Shapes.bevel(s, -.07, .3, .34, .07, .45, .368, .012, S.CHROME, STEEL if k == "药" else GOLD)
			if k == "药":
				turn_z(s, Vector3(-.24, .19, .34), [[.12, 0], [.115, .008], [0, .008]], 22, S.PLAIN, WHITE)
				s.box(-.265, .11, .348, -.215, .27, .352, S.PLAIN, RED)
				s.box(-.32, .165, .348, -.16, .215, .352, S.PLAIN, RED)
				hose(s, rounded([Vector3(-.14, .52, 0), Vector3(-.14, .62, 0), Vector3(.14, .62, 0), Vector3(.14, .52, 0)], .05), .02, 7, S.PLAIN, INK)
			else: s.box(.14, .1, .34, .38, .25, .343, S.PLAIN, IVORY if c != IVORY else JADE)
		"纸巾":
			Shapes.cushion(s, -.46, 0, -.3, .46, .38, .3, .05, S.PAINT, c if c != IVORY else JADE)
			turn(s, Vector3(0, .381, 0), [[.24, 0], [.23, .004], [.2, .001], [0, .001]], 24, S.PLAIN, INK, 1.0, .35)
			for q in [[0.0, .0], [.9, .018]]:
				sheet(s, steps(-1, 1, 8), steps(0, 1, 5), func(u: float, v: float) -> Vector3: return Vector3(u * lerpf(.11, .25, v) + q[1], .36 + v * (.34 + .06 * cos(u * 3)), .055 * sin(u * 5 + q[0] + v) * (.3 + v) + q[1]), Vector3(0, .5, -3), true, S.CLOTH, Color("fbfaf6"))
		"收音机":
			Shapes.cushion(s, -.47, 0, -.2, .47, .56, .2, .05, S.WOOD, wood)
			Shapes.bevel(s, -.42, .045, .19, .42, .515, .212, .015, S.PLAIN, IVORY)
			for i in 4: turn_z(s, Vector3(-.2, .28, .212), [[.18 - i * .042, 0], [.172 - i * .042, .01], [.15 - i * .042, .002]], 26, S.PLAIN, INK)
			s.box(.03, .33, .21, .38, .46, .2165, S.GLOSS, Color("e8d49a"))
			for i in 9: s.box(.05 + i * .038, .36, .2166, .054 + i * .038, .4 + .02 * (i % 2), .218, S.PLAIN, INK)
			s.box(.2, .34, .2166, .206, .45, .2185, S.PLAIN, RED)
			for x: float in [.11, .3]: turn_z(s, Vector3(x, .17, .212), [[.07, 0], [.065, .035], [.055, .042], [0, .042]], 20, S.CHROME, GOLD)
			hose(s, rounded([Vector3(-.34, .55, 0), Vector3(-.34, .67, 0), Vector3(.34, .67, 0), Vector3(.34, .55, 0)], .06), .022, 7, S.PLAIN, INK)
			hose(s, [Vector3(.4, .55, -.12), Vector3(.47, 1.15, -.12)], .009, 5, S.CHROME, STEEL, 0, .005)
		"箱":
			Shapes.cushion(s, -.48, 0, -.32, .48, .56, .32, .05, S.CLOTH, c)
			for y: float in [.27, .295]: welt(s, -.483, -.323, .483, .323, y, .06, STEEL if y > .28 else INK, .006)
			for x: float in [-.3, .3]:
				s.box(x - .035, .003, .318, x + .035, .557, .328, S.PLAIN, Color("6b4428"))
				s.box(x - .035, .557, -.27, x + .035, .567, .27, S.PLAIN, Color("6b4428"))
				Shapes.bevel(s, x - .045, .24, .322, x + .045, .33, .34, .008, S.CHROME, GOLD)
			hose(s, rounded([Vector3(-.12, .4, .32), Vector3(-.12, .4, .39), Vector3(.12, .4, .39), Vector3(.12, .4, .32)], .04), .018, 7, S.PLAIN, Color("6b4428"))
			for x: float in [-.47, .47]:
				for y: float in [.03, .53]: s.ell(Vector3(x, y, .3), Vector3(.03, .04, .035), 9, 5, S.CHROME, GOLD)
		"包裹":
			Shapes.bevel(s, -.46, 0, -.34, .46, .52, .34, .012, S.PAINT, Color("b98f5c"))
			s.box(-.06, .5195, -.342, .06, .523, .342, S.GLOSS, Color("d9bd8a"))
			for z: float in [-.343, .3405]: s.box(-.06, .33, z, .06, .521, z + .0025, S.GLOSS, Color("d9bd8a"))
			s.box(.12, .521, -.22, .4, .524, .02, S.PLAIN, WHITE)
			for i in 9: s.box(.14 + i * .026, .524, -.09, .148 + i * .026 + .006 * (i % 2), .5255, -.02, S.PLAIN, INK)
			for i in 3: s.box(.14, .524, -.195 + i * .028, .36 - i * .04, .5255, -.182 + i * .028, S.PLAIN, INK)
		_: push_error("未知陈设 " + k)

# ───────── 成排的书 ─────────
## 一格书，从 a 摆到 b，书脊朝 +z、在 z=0；格子里高 h。k 换着花样
static func books(s: Shaper, a: float, b: float, h: float, k: int, tones: Array) -> void:
	var x := a
	while x < b - .06:
		var w := .02 + .009 * (k * 7 % 4)
		var tall := h * (.68 + .065 * (k * 3 % 5))
		var tone: Color = tones[k % tones.size()]
		var back := .002 * (k * 5 % 6)
		if k % 9 == 8:      # 隔一阵子有几本横着摞
			for i in 3: Shapes.cushion(s, x, i * .031, -.05, minf(x + .19, b), .03 + i * .031, -back, .008, S.CLOTH, tones[(k + i) % tones.size()], 0.0, 1)
			x += .2
			k += 1
			continue
		s.push(Transform3D(Basis(Vector3.BACK, .12 if k % 11 == 5 else 0.0), Vector3(x + (.03 if k % 11 == 5 else 0.0), 0, 0)))
		Shapes.cushion(s, 0, 0, -.05, w, tall, -back, .006, S.CLOTH, tone, 0.0, 1)
		for y: float in [tall * .12, tall * .84]: s.quad(Vector3(.004, y, .0008 - back), Vector3(w - .004, y, .0008 - back), Vector3(w - .004, y + .005, .0008 - back), Vector3(.004, y + .005, .0008 - back), Vector3.BACK, S.PLAIN, GOLD)
		if k % 3: s.quad(Vector3(w * .28, tall * .42, .0008 - back), Vector3(w * .72, tall * .42, .0008 - back), Vector3(w * .72, tall * .72, .0008 - back), Vector3(w * .28, tall * .72, .0008 - back), Vector3.BACK, S.PLAIN, IVORY if k % 2 else GOLD)
		s.pop()
		x += w + (.036 if k % 11 == 5 else .0015)
		k += 1

## 单人木床
static func cot(s: Shaper, x: float, wood: Color, quilt: Color) -> void:
	for k: float in [-1, 1]:
		Shapes.bevel(s, x + k * .49 - .015, .23, .32, x + k * .49 + .015, .37, 2.28, .006, S.WOOD, wood)
		for z: float in [.33, 2.27]: leg(s, x + k * .47, z, 0, .3, .02, .027, wood.darkened(.1))
	Shapes.bevel(s, x - .505, .2, .3, x + .505, .92, .33, .01, S.WOOD, wood)
	for i in 3: Shapes.bevel(s, x - .42 + i * .29, .56, .328, x - .16 + i * .29, .86, .338, .006, S.VENEER, wood.lightened(.12))
	Shapes.bevel(s, x - .505, .2, 2.27, x + .505, .5, 2.3, .01, S.WOOD, wood)
	Shapes.cushion(s, x - .475, .3, .34, x + .475, .462, 2.26, .035, S.CLOTH, IVORY)
	welt(s, x - .472, .345, x + .472, 2.257, .442, .04, S.dim(IVORY, .86))
	s.push(Transform3D(Basis(Vector3.RIGHT, .12), Vector3(x, .525, .62)))
	pillow(s, .68, .42, .16, S.CLOTH, IVORY)
	s.pop()
	blanket(s, x, .512, .95, 2.262, .528, .15, S.QUILT, quilt, .01)
	blanket(s, x, .518, .945, 1.14, .537, .13, S.CLOTH, IVORY, .008)
