extends Shaper
## 所有人共用的二次元造型：曲面工具、脸、眼睛、头发、帽子，和旅人、同学、路人穿的衣服鞋子。
## 爸妈和爷爷奶奶的行头在 亲人造型.gd。面朝 -Z，原点在脚底；φ 是绕身体的角度，0 在正前方，往 +X 转。
## 整个人只用一种材质 资源/人物.tres（着色器/人物.gdshader，带描边），一份网格就一个表面。
const SKIN := 40    # 这四个编号只有人物的着色器认识
const HAIR := 41
const EYE := 42
const DETAIL := 43  # 眉毛、嘴、缝线：不描边
const INK := Color("262033")
const SOLE := Color("f1ebdf")
const GOLD := Color("ffc571")
const WHITE := Color("f2efe8")
const BLACK := Color("23242c")
const STEEL := Color("b9bec4")
const SKULL := Vector3(0, 1.595, -.008)
const SKULL_R := Vector3(.146, .165, .15)
const EYE_AT := Vector3(.058, 1.535, -.15)  # 眼睛的转轴，左边的 x 取负
const SHUT := .031   # 眼睛睁开时节点的 scale.y，和 旅人.gd 一致
const UPPER := .155  # 上臂、小臂的放大倍数，和 旅人.gd 的 reach() 一致
const LOWER := .129
const IRIS := ["67463a","564038","745640","3d5a78","4a6a58","6b4a7a"]
const GIRLS := ["长直发","双马尾","马尾","波波头","长直发"]
const BOYS := ["碎发","偏分","碎发","短碎发"]

var look := {}
var trunk: Array   # 身体的轮廓：[高度, 半宽, 半深, 前后]
var face_rows: Array
var fine := true   # 路人用粗一档的网格

func _init() -> void:
	super()
	person(Color("edb58d"), Color("382635"), false)

## 不走档案的普通人：给肤色、发色、男女，其余用 more 补
func person(skin: Color, hair: Color, woman: bool, more := {}) -> void:
	var pick := absi(hash([skin.to_html(), hair.to_html(), woman]))
	var l := {"skin":skin, "hair":hair, "woman":woman, "age":18, "tired":false, "beard":"", "gear":[], "wealth":1, "temper":pick / 7 % 4, "seed":pick % 1000,
		"jaw":.94 if woman else 1.0, "nose":.8, "hat":"", "hat_color":WHITE, "accent":Color("e76735"), "build":1.0, "belly":0.0, "eyes":1.06, "iris":Color(IRIS[pick / 31 % 3]),
		"style":(GIRLS[pick % GIRLS.size()] if woman else BOYS[pick % BOYS.size()])}
	l.merge(more, true)
	fit(l)

func fit(l: Dictionary) -> void:
	look = l
	trunk = _trunk()
	var j: float = l.jaw
	# 下巴收尖，脸颊往上才宽
	face_rows = [[1.389, .010, .014, -.088], [1.396, .030 * j, .036, -.078], [1.410, .054 * j, .062, -.064], [1.432, .080 * j, .090, -.049], [1.460, .104 * j, .114, -.037],
		[1.495, .124 * (.5 + j * .5), .133, -.027], [1.545, .140, .146, -.015], [1.595, .146, .15, -.008]]
	for a in [15, 30, 45, 58, 70, 80, 88]:
		var e := deg_to_rad(a)
		face_rows.append([SKULL.y + SKULL_R.y * sin(e), SKULL_R.x * cos(e), SKULL_R.z * cos(e), SKULL.z])

# ───────── 顶点 ─────────
# 顶点共用、直接写成带索引的网格，比 造型.gd 一个角一个角地拼快得多。
var _p := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _u := PackedVector2Array()
var _w := PackedVector2Array()
var _i := PackedInt32Array()

func _patch(a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3,
		color: Color, mat: int, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2, _sway: float) -> void:
	if Cover.busy: Cover.tick()
	var k := _p.size()
	var tint := Color(color, maxi(mat, 0) / 255.0)
	_p.append(a); _p.append(b); _p.append(c); _p.append(d)
	_n.append(na); _n.append(nb); _n.append(nc); _n.append(nd)
	_u.append(ua); _u.append(ub); _u.append(uc); _u.append(ud)
	for i in 4:
		_c.append(tint)
		_w.append(Vector2.ZERO)
	_quad(k, k + 1, k + 2, k + 3)

func _quad(a: int, b: int, c: int, d: int) -> void:
	var o := _p[a]
	var out := _n[a] + _n[c]
	# Godot 以顺时针为正面
	if (_p[b] - o).cross(_p[c] - o).dot(out) > 0 or (_p[c] - o).cross(_p[d] - o).dot(out) > 0:
		_i.append(a); _i.append(c); _i.append(b)
		_i.append(a); _i.append(d); _i.append(c)
	else:
		_i.append(a); _i.append(b); _i.append(c)
		_i.append(a); _i.append(c); _i.append(d)

func v(p: Vector3, n: Vector3, c: Color, mat: int, u := 0.0, w := 0.0, _sway := 0.0) -> void:
	_p.append(xf * p)
	_n.append((xf.basis * n).normalized())
	_c.append(Color(c, maxi(mat, 0) / 255.0))
	_u.append(Vector2(u, w))
	_w.append(Vector2.ZERO)
	_loose += 1
	if _loose < 3: return
	_loose = 0
	var k := _p.size() - 3
	var flip := (_p[k + 1] - _p[k]).cross(_p[k + 2] - _p[k]).dot(_n[k]) > 0
	_i.append(k)
	_i.append(k + 2 if flip else k + 1)
	_i.append(k + 1 if flip else k + 2)
var _loose := 0

## 一整片网格：rows 是一排排的点，normals 对应，tint 给了就逐点上色，否则 columns 是一列一个颜色
func grid(rows: Array, normals: Array, color: Color, mat: int, closed: bool, tint := [], columns := PackedColorArray()) -> void:
	if Cover.busy: Cover.tick()
	var first := _p.size()
	var n: int = rows[0].size()
	var id := maxi(mat, 0) / 255.0
	var flat := Color(color, id)
	var turned := xf.basis
	for j in rows.size():
		var row: PackedVector3Array = rows[j]
		var line: PackedVector3Array = normals[j]
		_p.append_array(xf * row)
		for i in n:
			_n.append((turned * line[i]).normalized())
			_u.append(Vector2.ZERO)
			_w.append(Vector2.ZERO)
			_c.append(Color(tint[j][i], id) if tint else (Color(columns[i], id) if columns else flat))
	for j in rows.size() - 1:
		var a := first + j * n
		for i in (n if closed else n - 1):
			var k := (i + 1) % n
			_quad(a + i, a + k, a + n + k, a + n + i)

func ell(o: Vector3, r: Vector3, sides: int, rings: int, mat: int, c: Color, amp := 0.0) -> void:
	var rows := []
	var normals := []
	for j in rings + 1:
		var b := float(j) / rings * PI - PI / 2
		var row := PackedVector3Array()
		var line := PackedVector3Array()
		for i in sides:
			var a := float(i) / sides * TAU
			var q := Vector3(cos(b) * cos(a), sin(b), cos(b) * sin(a))
			row.append(o + q * r * (1 + amp * sin(q.x * 9 + q.y * 7 + 2) * sin(q.z * 8 + q.y * 5)))
			line.append((q / r).normalized())
		rows.append(row)
		normals.append(line)
	grid(rows, normals, c, mat, true)

func tube(a: Vector3, b: Vector3, r0: float, r1: float, sides: int, mat: int, c: Color, capped := false, cap_mat := -2, cap_color := Color(0, 0, 0, 0)) -> void:
	var d := (b - a).normalized()
	var u := (Vector3.RIGHT if absf(d.y) > .9 else Vector3.UP).cross(d).normalized()
	var w := d.cross(u)
	var line := PackedVector3Array()
	var low := PackedVector3Array()
	var high := PackedVector3Array()
	for i in sides:
		var q := u * cos(i * TAU / sides) + w * sin(i * TAU / sides)
		line.append(q)
		low.append(a + q * r0)
		high.append(b + q * r1)
	grid([low, high], [line, line], c, mat, true)
	if not capped: return
	var m := mat if cap_mat == -2 else cap_mat
	var e := c if cap_color.a == 0 else cap_color
	for q in [[a, low, -d], [b, high, d]]:
		var middle := PackedVector3Array()
		var face := PackedVector3Array()
		for i in sides:
			middle.append(q[0])
			face.append(q[2])
		grid([middle, q[1]], [face, face], e, m, true)

func mesh() -> ArrayMesh:
	var am := ArrayMesh.new()
	if _i.is_empty(): return am
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _p
	a[Mesh.ARRAY_NORMAL] = _n
	a[Mesh.ARRAY_COLOR] = _c
	a[Mesh.ARRAY_TEX_UV] = _u
	a[Mesh.ARRAY_TEX_UV2] = _w
	a[Mesh.ARRAY_INDEX] = _i
	var far := {}
	if _i.size() > 4500:  # 离远了引擎自动换成面少的一档，描边那一遍也跟着省
		var maker := ImporterMesh.new()
		maker.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
		maker.generate_lods(60, -1, [])
		# 嘴、缝线这些细条一简化就断，所以误差放大几倍再交给引擎，近处不换
		for k in maker.get_surface_lod_count(0): far[maker.get_surface_lod_size(0, k) * 4] = maker.get_surface_lod_indices(0, k)
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], far)
	am.surface_set_material(0, load("res://资源/人物.tres"))
	am.surface_set_name(0, "人物")
	return am

## 从脚底向上放样，每层为高度、半宽、半深、前后偏移
func form(rows: Array, color: Color, count := 12, mat := CLOTH) -> void:
	var pts := []
	var normals := []
	for j in rows.size():
		var row: Array = rows[j]
		var lo: Array = rows[maxi(0, j - 1)]
		var hi: Array = rows[mini(rows.size() - 1, j + 1)]
		var points := PackedVector3Array()
		var line := PackedVector3Array()
		for i in count:
			var x := cos(TAU * i / count)
			var z := sin(TAU * i / count)
			points.append(Vector3(x * row[1], row[0], row[3] + z * row[2]))
			var up := Vector3(x * (hi[1] - lo[1]), hi[0] - lo[0], hi[3] - lo[3] + z * (hi[2] - lo[2]))
			line.append(up.cross(Vector3(-z * row[1], 0, x * row[2])).normalized())
		pts.append(points)
		normals.append(line)
	grid(pts, normals, color, mat, true)

func _trunk() -> Array:
	var rows: Array
	if look.woman:
		rows = [[.7, .1, .08, 0], [.745, .17, .114, 0], [.8, .19, .128, 0], [.88, .183, .124, 0], [.98, .152, .108, 0], [1.07, .158, .115, -.005],
			[1.17, .176, .134, -.014], [1.26, .186, .113, -.003], [1.325, .158, .087, 0], [1.365, .088, .069, 0], [1.4, .058, .058, 0], [1.425, .053, .055, 0]]
	else:
		rows = [[.7, .1, .08, 0], [.745, .168, .11, 0], [.8, .186, .122, 0], [.88, .184, .121, 0], [.97, .176, .118, 0], [1.08, .188, .125, 0],
			[1.19, .205, .13, -.004], [1.28, .212, .116, 0], [1.335, .178, .093, 0], [1.372, .104, .075, 0], [1.4, .068, .067, 0], [1.425, .061, .063, 0]]
	for r in rows:
		var fat: float = lerpf(1.0, look.build, smoothstep(1.4, 1.25, r[0]))
		var paunch: float = look.belly * exp(-pow((r[0] - .96) / .13, 2))
		r[1] = r[1] * fat + paunch * .35
		r[2] = r[2] * fat + paunch * .5
		r[3] -= paunch * .5
	return rows

# ───────── 曲面 ─────────

## 一张光滑的面。rows 从下往上，每排的点按 φ 增大排，正面朝外
func sheet(rows: Array, color: Color, mat := PLAIN, closed := false, strand := 0.0, tint := [], given := []) -> void:
	var n: int = rows[0].size()
	var m := rows.size()
	var normals := []
	for j in m:
		var line := PackedVector3Array()
		var lo: PackedVector3Array = rows[maxi(0, j - 1)]
		var hi: PackedVector3Array = rows[mini(m - 1, j + 1)]
		var row: PackedVector3Array = rows[j]
		for i in n:
			var a := (i + n - 1) % n if closed else maxi(0, i - 1)
			var b := (i + 1) % n if closed else mini(n - 1, i + 1)
			var q := (hi[i] - lo[i]).cross(row[b] - row[a])
			line.append(q.normalized() if q.length_squared() > 1e-14 else (Vector3.UP if j else Vector3.DOWN))
		normals.append(line)
	var columns := PackedColorArray()
	if strand:
		for i in n: columns.append(color.lightened(strand * (.5 + .5 * sin(i * 2.4 + sin(i * 1.3) * 2))))
	grid(rows, given if given else normals, color, mat, closed, tint, columns)

## 在轮廓上取某一高度的 [半宽, 半深, 前后]
func at_y(rows: Array, y: float) -> Vector3:
	var i := 0
	while i < rows.size() - 2 and y > rows[i + 1][0]: i += 1
	var a: Array = rows[i]
	var b: Array = rows[i + 1]
	var p: Array = rows[maxi(0, i - 1)]
	var q: Array = rows[mini(rows.size() - 1, i + 2)]
	var h: float = b[0] - a[0]
	var t := clampf((y - a[0]) / h, 0, 1)
	var out := Vector3.ZERO
	for k in 3:
		var va: float = a[k + 1]
		var vb: float = b[k + 1]
		var ta: float = (vb - p[k + 1]) / maxf(.0001, b[0] - p[0]) * h
		var tb: float = (q[k + 1] - va) / maxf(.0001, q[0] - a[0]) * h
		out[k] = va * (2 * t * t * t - 3 * t * t + 1) + ta * (t * t * t - 2 * t * t + t) + vb * (3 * t * t - 2 * t * t * t) + tb * (t * t * t - t * t)
	return Vector3(maxf(out.x, .001), maxf(out.y, .001), out.z)

func spot(rows: Array, phi: float, y: float, off := 0.0) -> Vector3:
	var r := at_y(rows, y)
	return Vector3(sin(phi) * (r.x + off), y, r.z - cos(phi) * (r.y + off))

## 正面（或背面）离中线 x 处的点
func front(x: float, y: float, off := 0.0, rows := trunk, back := false) -> Vector3:
	var r := at_y(rows, y)
	var phi := asin(clampf(x / (r.x + off), -1, 1))
	return spot(rows, PI - phi if back else phi, y, off)

func steps(y0: float, y1: float, gap := .02) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var n := maxi(1, ceili((y1 - y0) / gap))
	for i in n + 1: out.append(lerpf(y0, y1, float(i) / n))
	return out

func loft(rows: Array, color: Color, mat := PLAIN, sides := 24, gap := .02) -> void:
	shell(rows, rows[0][0], rows[-1][0], 0, color, mat, Callable(), sides, gap)

## 裹在轮廓外面的一层。gap(y) 是前面敞开的半宽，不给就是合着的
func shell(rows: Array, y0: float, y1: float, off: float, color: Color, mat := CLOTH, open := Callable(), sides := 28, gap := .025) -> void:
	var out := []
	for y in steps(y0, y1, gap):
		var line := PackedVector3Array()
		if open.is_valid():
			var r := at_y(rows, y)
			var g := asin(clampf(float(open.call(y)) / (r.x + off), 0, 1))
			for i in sides + 1: line.append(spot(rows, lerpf(g, TAU - g, float(i) / sides), y, off))
		else:
			for i in sides: line.append(spot(rows, TAU * i / sides, y, off))
		out.append(line)
	sheet(out, color, mat, not open.is_valid())

## 贴在身前（或背后）的一片，half(y) 是半宽
func panel(y0: float, y1: float, half: Callable, off: float, color: Color, mat := CLOTH, back := false, rows := trunk) -> void:
	var out := []
	for y in steps(y0, y1):
		var r := at_y(rows, y)
		var g := asin(clampf(float(half.call(y)) / (r.x + off), 0, 1))
		var line := PackedVector3Array()
		for i in 13: line.append(spot(rows, (PI if back else 0.0) + lerpf(-g, g, i / 12.0), y, off))
		out.append(line)
	sheet(out, color, mat)

## 贴着身体的小方块：口袋、胸牌、补丁
func tag(x: float, y: float, w: float, h: float, off: float, color: Color, mat := CLOTH, back := false, rows := trunk) -> void:
	var out := []
	for j in 4:
		var line := PackedVector3Array()
		for i in 5:
			var u := x + (i / 4.0 - .5) * w * (-1 if back else 1)
			line.append(front(u, y + (j / 3.0 - .5) * h, off, rows, back))
		out.append(line)
	sheet(out, color, mat)

func pocket(x: float, y: float, w: float, h: float, off: float, color: Color) -> void:
	tag(x, y, w + .008, h + .008, off, color.darkened(.3))
	tag(x, y, w, h, off + .003, color)
	tag(x, y + h * .4, w + .006, h * .26, off + .006, color.darkened(.12))

## 一根顺滑的细绳：缝线、领圈、链子、眉毛。r1 不给就是一样粗
func seam(points: Array, r: float, color: Color, mat := PLAIN, r1 := -1.0) -> void:
	var curve := points if points.size() > 8 or points.size() < 3 else []
	if curve.is_empty():
		for i in points.size() - 1:
			for k in 4: curve.append((points[i] as Vector3).cubic_interpolate(points[i + 1], points[maxi(0, i - 1)], points[mini(points.size() - 1, i + 2)], k / 4.0))
		curve.append(points[-1])
	if mat != SKIN and mat != HAIR and r < .0075 or mat == GLOSS and r < .004: mat = DETAIL
	var out := []
	var side := Vector3.ZERO
	var last := curve.size() - 1
	for i in curve.size():
		var t: Vector3 = (curve[mini(i + 1, last)] - curve[maxi(0, i - 1)]).normalized()
		side = (side if side else (Vector3.UP if absf(t.y) < .8 else Vector3.RIGHT)).slide(t).normalized()
		var up := t.cross(side)
		var k := r if r1 < 0 else lerpf(r, r1, i / float(last))
		if i == 0 or i == last: k *= .55
		var row := PackedVector3Array()
		var n := 5 if r < .006 else 8
		for a in n: row.append(curve[i] + (side * cos(a * TAU / n) + up * sin(a * TAU / n)) * k)
		out.append(row)
	sheet(out, color, mat, true)

## 一条竖着贴在身上的宽带子
func strap(x: float, w: float, y0: float, y1: float, off: float, color: Color, mat := CLOTH, back := false) -> void:
	var out := []
	for y in steps(y0, y1):
		var line := PackedVector3Array()
		for i in 5: line.append(front(x + (i / 4.0 - .5) * w * (-1 if back else 1), y, off + (.004 if i > 0 and i < 4 else 0.0), trunk, back))
		out.append(line)
	sheet(out, color, mat)

func buttons(y0: float, y1: float, n: int, off: float, color: Color, x := 0.0) -> void:
	for i in n: ell(front(x, lerpf(y0, y1, i / maxf(1, n - 1)), off), Vector3(.007, .007, .004), 8, 4, GLOSS, color)

# ───────── 头 ─────────

func skin_at(x: float, y: float, off := 0.0) -> Vector3: return front(x, y, off, face_rows) + Vector3.FORWARD * _relief(x, y)

func _bell(x: float, y: float, cx: float, cy: float, w: float, h: float) -> float: return exp(-pow((x - cx) / w, 2) - pow((y - cy) / h, 2))

## 脸上的起伏只留一个小鼻尖和一点下巴，别的都是平顺的
func _relief(x: float, y: float) -> float:
	var big: float = look.nose
	return big * (.0125 * _bell(x, y, 0, 1.4965, .0095, .0105) + .004 * _bell(x, y, 0, 1.515, .008, .02)) + .0022 * _bell(x, y, 0, 1.447, .02, .008) + .003 * _bell(x, y, 0, 1.405, .026, .014)

## 皮肤颜色跟着位置走：腮红、鼻头、眼袋、胡茬，边缘都是化开的
func _tone(x: float, y: float) -> Color:
	var a := absf(x)
	var c: Color = look.skin
	c = c.lerp(Color("ea5a52"), (.50 if look.woman else .34) * _bell(a, y, .088, 1.487, .024, .013) + .16 * _bell(x, y, 0, 1.497, .010, .008))
	c = c.darkened((.12 if look.tired or look.age > 50 else 0.0) * _bell(a, y, .057, 1.497, .02, .006) + .16 * _bell(x, y, 0, 1.4865, .009, .0035))
	if look.beard == "胡茬":
		var chin := smoothstep(1.436 + a * .45, 1.418 + a * .45, y) + .8 * _bell(x, y, 0, 1.471, .030, .006)
		c = c.lerp(look.hair, .25 * clampf(chin, 0, 1) * smoothstep(1.385, 1.4, y))
	return c

func _face() -> void:
	var ys := steps(1.389, 1.412, .0077)
	ys.append_array(steps(1.42, 1.58, .008 if fine else .0125))
	ys.append_array(steps(1.605, 1.759, .031))
	var n := 60 if fine else 40
	var pts := []
	var tint := []
	var normals := []
	for y in ys:
		var line := PackedVector3Array()
		var tones := PackedColorArray()
		var soft := PackedVector3Array()
		var r := at_y(face_rows, y)
		for i in n:
			var u := i * 2.0 / n
			if u > 1: u -= 2
			var phi := PI * (.32 * u + .68 * u * u * u)
			var q := Vector3(sin(phi) * r.x, y, r.z - cos(phi) * r.y)
			if absf(phi) < 1.4 and y < 1.6:
				tones.append(_tone(q.x, y))
				q.z -= _relief(q.x, y)
			else: tones.append(look.skin)
			line.append(q)
			# 脸的明暗按一个大椭球来算，鼻子、下巴不会投出碎影子
			var round_n := ((q - Vector3(0, 1.545, .01)) / Vector3(.0225, .040, .0225)).normalized()
			soft.append(round_n.lerp(Vector3(round_n.x, -.9, round_n.z), .55 * smoothstep(1.415, 1.389, y)).normalized())
		pts.append(line)
		tint.append(tones)
		normals.append(soft)
	sheet(pts, look.skin, SKIN, true, 0.0, tint, normals)

## 贴在脸上的一只眼睛，画法在 人物.gdshader。squash 不为 1 时顶点按它放大，由节点的 scale.y 压回来，好让节点管眨眼。
## at 是节点的位置，用放好以后的坐标
func eye(side: int, at := Vector3.ZERO, squash := 1.0) -> void:
	var size: float = look.get("eyes", .94 if look.woman else .86)
	var kind := 2 if look.age > 55 else (0 if look.woman or look.age < 20 else 1)
	var wide := .0415 * size
	var high: float = [.0425, .034, .030][kind] * size
	var first := _p.size()
	var tint := Color(look.get("iris", Color(IRIS[int(look.seed) % 3])), EYE / 255.0)
	for j in 7:
		for i in 7:
			var u := i / 3.0 - 1
			var w := j / 3.0 - 1
			var p := xf * front(side * (EYE_AT.x + u * wide), EYE_AT.y + w * high, .0028, face_rows) - at
			_p.append(Vector3(p.x, p.y / squash, p.z))
			_n.append((xf.basis * Vector3(side * .12, .05, -1)).normalized())
			_c.append(tint)
			_u.append(Vector2(u, w))
			_w.append(Vector2(kind + fmod(float(look.seed) * .137, .9), side * (1 if squash == 1.0 else 2)))
	for j in 6:
		for i in 6:
			var a := first + j * 7 + i
			_quad(a, a + 1, a + 8, a + 7)

func scalp(deg: float, y: float, off := 0.0) -> Vector3:
	var phi := deg_to_rad(deg)
	var e := asin(clampf((y - SKULL.y) / SKULL_R.y, -1, 1))
	return SKULL + Vector3(sin(phi) * cos(e) * (SKULL_R.x + off), sin(e) * (SKULL_R.y + off), -cos(phi) * cos(e) * (SKULL_R.z + off))

func skull(eyes := false) -> void:
	var skin: Color = look.skin
	var woman: bool = look.woman
	var old: float = smoothstep(38, 66, look.age)
	_face()
	loft([[1.31, .052 if woman else .062, .054 if woman else .062, .004], [1.4, .044 if woman else .056, .048 if woman else .056, .002], [1.47, .05, .058, .002]], skin, SKIN, 16, .04)
	for side in [-1, 1]:
		ell(Vector3(side * .143, 1.522, -.004), Vector3(.016, .034, .023), 10, 7, SKIN, skin)
		ell(Vector3(side * .153, 1.524, -.014), Vector3(.007, .021, .012), 8, 5, DETAIL, skin.darkened(.12).lerp(Color("d57060"), .3))
		if eyes: eye(side)
		_brow(side)
		if old > .25: seam([skin_at(side * .034, 1.486, .0012), skin_at(side * .045, 1.468, .0012), skin_at(side * .046, 1.452, .0012)], .0011 + old * .0007, skin.darkened(.14 + .08 * old))
		if old > .5:
			for j in 2: seam([skin_at(side * .098, 1.532 - j * .009, .001), skin_at(side * .112, 1.535 - j * .016, .001)], .0013, skin.darkened(.2))
	if old > .6:
		for j in 2: seam([skin_at(-.04, 1.618 + j * .014, .001), skin_at(0, 1.621 + j * .014, .001), skin_at(.04, 1.618 + j * .014, .001)], .0013, skin.darkened(.15))
	if not "闭口" in look.gear: _mouth()  # 小宝宝的嘴会动，另外装
	_beard()
	if "眼镜" in look.gear: _glasses()
	if "耳环" in look.gear:
		for side in [-1, 1]: ell(Vector3(side * .147, 1.48, -.008), Vector3(.007, .009, .007), 10, 6, GLOSS, Color("f0e6d2") if look.wealth < 2 else GOLD)

func _brow(side: int) -> void:
	var woman: bool = look.woman
	var rise: Array = [[.0, .005, -.002], [.002, .007, .001], [.0, .003, .0], [-.004, .004, .003]][look.temper]
	var pts := []
	for i in 6:
		var u := i / 5.0
		pts.append(skin_at(side * lerpf(.030, .086, u), 1.588 + lerpf(rise[0], rise[2], u) + sin(u * PI) * rise[1], .0025))
	seam(pts, .0022 if woman else .0036, look.hair.darkened(.1), PLAIN, .001 if woman else .0016)

func _mouth() -> void:
	var lip: Color = Color("b5473f") if look.woman else look.skin.darkened(.12).lerp(Color("a04c40"), .55)
	if look.woman and look.wealth == 0: lip = lip.lerp(look.skin, .35)
	var w := .019
	var curve: float = [.0045, .007, .002, .0005][look.temper]  # 爱花草的温和、好客的爱笑、爱读书的安静、爱整洁的抿着嘴
	var y := 1.4535
	var line := []
	for i in 9:
		var u := i / 4.0 - 1
		line.append(skin_at(u * w * (1.25 if look.temper == 1 else 1.0), y + curve * u * u, .002))
	if look.temper == 1:  # 咧嘴笑，露着牙
		var low := []
		for i in 9:
			var u := i / 4.0 - 1
			low.append(skin_at(u * w * 1.2, y + curve * u * u - .0125 * (1 - u * u) - .001, .002))
		sheet([PackedVector3Array(low), PackedVector3Array(line)], Color("a8423c"), DETAIL)
		seam(low, .0012, lip.darkened(.3))
	else:
		var under := []
		for i in 9:
			var u := i / 4.0 - 1
			under.append(skin_at(u * w * .72, y - .0052 * (1 - u * u * .8) + curve * u * u * .5, .0005))
		seam(under, .0021 if look.woman else .0009, lip.lightened(.12))
	seam(line, .0017, lip.darkened(.42))

func _beard() -> void:
	match look.beard:
		"八字胡":
			for side in [-1, 1]:
				for i in 4: tube(skin_at(side * i * .009, 1.474 - i * i * .0011, .003), skin_at(side * (i + 1) * .009, 1.474 - (i + 1) * (i + 1) * .0011, .003), .0068 - i * .0012, .0056 - i * .0012, 8, HAIR, look.hair)
		"山羊胡":
			for side in [-1, 1]: seam([skin_at(0, 1.474, .002), skin_at(side * .02, 1.47, .002), skin_at(side * .032, 1.456, .002)], .005, look.hair)
			for i in 5: tube(skin_at((i - 2) * .009, 1.416, .0), Vector3((i - 2) * .006, 1.362, -.147), .011, .003, 7, HAIR, look.hair.lightened(.04 * (i % 2)))

func _glasses() -> void:
	var c: Color = [INK, Color("8c6a35"), Color("4b2f2a")][look.seed % 3]
	var square: bool = not look.woman or look.temper == 2
	for side in [-1, 1]:
		var rim := []
		for j in 21:
			var a := j * TAU / 20
			var px := signf(cos(a)) * pow(absf(cos(a)), .55 if square else 1.0)
			var py := signf(sin(a)) * pow(absf(sin(a)), .55 if square else 1.0)
			rim.append(Vector3(.058 * side + .042 * px, 1.533 + .034 * py, -.182 + absf(.058 + side * .042 * px) * .15))
		seam(rim, .0026, c, GLOSS)
		seam([Vector3(.1 * side, 1.542, -.166), Vector3(.148 * side, 1.542, -.07), Vector3(.151 * side, 1.536, -.005)], .003, c, GLOSS)
	seam([Vector3(-.016, 1.536, -.18), Vector3(0, 1.541, -.184), Vector3(.016, 1.536, -.18)], .003, c, GLOSS)

# ───────── 头发 ─────────

## 贴着头皮的一层。line 是 [角度, 发际线高度] 的列表（0 是额头正中），bulk 是厚度，top 是头顶另外加的蓬松
func cap_hair(line: Array, bulk: float, top := 0.0, ripple := .0025, waves := 23, lean := 0.0) -> void:
	var n := 52 if fine else 34
	if covered():
		bulk = minf(bulk, .01)
		top = 0
		ripple = .001
	var out := []
	for j in 13:
		var s := j / 12.0
		var row := PackedVector3Array()
		for i in n:
			var deg := i * 360.0 / n
			if deg > 180: deg -= 360
			var edge := _line(line, absf(deg)) + .004 * sin(i * 3.7) + lean * clampf(1 - absf(deg) / 60, 0, 1) * deg / 60
			var e0 := asin(clampf((edge - SKULL.y) / SKULL_R.y, -1, 1))
			var e := lerpf(e0, PI / 2, s)
			var phi := deg_to_rad(i * 360.0 / n)
			var thick := .002 + (bulk + top * maxf(0, sin(e))) * smoothstep(-.02, .16, s) + ripple * sin(phi * waves + s * 4) * (1 - s) * smoothstep(0, .1, s)
			row.append(SKULL + Vector3(sin(phi) * cos(e) * (SKULL_R.x + thick), sin(e) * (SKULL_R.y + thick), -cos(phi) * cos(e) * (SKULL_R.z + thick)))
		out.append(row)
	sheet(out, look.hair, HAIR, true, .05)

## 帽子把头顶整个扣住了
func covered() -> bool: return not look.hat in ["", "护士帽"]

func _line(line: Array, deg: float) -> float:
	for i in line.size() - 1:
		if deg <= line[i + 1][0]: return lerpf(line[i][1], line[i + 1][1], smoothstep(line[i][0], line[i + 1][0], deg))
	return line[-1][1]

## 一束头发，沿几个点扫过去：根部宽，中段最饱满，末梢收成尖
func lock(points: Array, width: float, thick: float, tint := 0.0) -> void:
	if covered() and points.any(func(q): return q.y > 1.69): return
	var curve := PackedVector3Array()
	var cuts := 5 if fine else 3
	for i in points.size() - 1:
		for k in cuts:
			curve.append((points[i] as Vector3).cubic_interpolate(points[i + 1], points[maxi(0, i - 1)], points[mini(points.size() - 1, i + 2)], k / float(cuts)))
	curve.append(points[-1])
	var out := []
	var last := curve.size() - 1
	for i in curve.size():
		var t := (curve[mini(i + 1, last)] - curve[maxi(0, i - 1)]).normalized()
		var up := (curve[i] - Vector3(0, minf(curve[i].y, SKULL.y), SKULL.z)).slide(t).normalized()
		var side := t.cross(up)
		var u := i / float(last)
		var k := minf(1, .55 + 1.6 * u) * pow(maxf(0, 1 - pow(u, 2.4)), .75) + .004
		var row := PackedVector3Array()
		for a in 8: row.append(curve[i] + side * cos(a * TAU / 8) * width * k + up * sin(a * TAU / 8) * thick * k)
		out.append(row)
	sheet(out, look.hair.lightened(tint), HAIR, true)

## 垂下来的长发：从后脑勺往下，里外两面
func curtain(rows: Array, from: float, amp := .004, waves := 15) -> void:
	for inner in [false, true]:
		var out := []
		for y in steps(rows[0][0], rows[-1][0], .02):
			var line := PackedVector3Array()
			for i in 37:
				var phi := deg_to_rad(lerpf(from, 360 - from, (36 - i if inner else i) / 36.0))
				line.append(spot(rows, phi, y, (-.014 if inner else 0.0) + amp * sin(phi * waves + y * 9)))
			out.append(line)
		sheet(out, look.hair.darkened(.18 if inner else 0.0), HAIR, false, 0.0 if inner else .05)

const SHORT := [[0, 1.672], [38, 1.664], [58, 1.61], [72, 1.545], [84, 1.538], [100, 1.57], [122, 1.5], [180, 1.463]]
const LADY := [[0, 1.678], [35, 1.66], [62, 1.59], [80, 1.545], [110, 1.52], [180, 1.47]]

func hairdo() -> void:
	var style: String = look.style
	var hat := covered()
	if hat and not look.woman and style in ["碎发", "背头"]: style = "短碎发"
	var bits := RandomNumberGenerator.new()
	bits.seed = look.seed
	match style:
		"平头": cap_hair(SHORT, .007, .006, .001, 40)
		"寸头", "短碎发":
			cap_hair(SHORT, .013, .02, .002, 40)
			_bangs(7, 11.5, 1.622, .020, 5, .7)
			_nape(6, 1.474)
		"偏分":
			cap_hair(SHORT, .016, .022, .003, 19, .006)
			for i in 6:
				var d := -30 + i * 15.0
				lock([scalp(-26 + i * 4, 1.752, .022), scalp(d * .8, 1.722, .040), scalp(d + 10, 1.662, .036), scalp(d + 21, 1.606 - .003 * absf(i - 2), .021)], .029, .013, .035 * (i % 2))
			lock([scalp(-30, 1.75, .022), scalp(-44, 1.70, .034), scalp(-56, 1.62, .026), scalp(-62, 1.575, .018)], .026, .013)
			_sides(1.50)
			_nape(7, 1.462)
		"背头":
			cap_hair(SHORT, .014, .02, .0035, 26)
			for i in 7: lock([scalp((i - 3) * 13, 1.668, .008), scalp((i - 3) * 14, 1.715, .030), scalp((i - 3) * 22, 1.754, .020), scalp((i - 3) * 30 + 180, 1.70, .010)], .024, .013, .03 * (i % 2))
			_nape(6, 1.468)
		"碎发":
			cap_hair(SHORT, .018, .026, .005, 17)
			_bangs(7, 14, 1.594, .029, 7, 1)
			for i in 9:  # 头顶翘起来的几撮
				var d := i * 40.0 + 12
				lock([scalp(d, 1.752, .014), scalp(d + 12, 1.728, .046), scalp(d + 26, 1.672, .056 + bits.randf_range(0, .010))], .030, .016, .035 * (i % 3))
			_sides(1.488)
			_nape(8, 1.452)
		"胎发":
			cap_hair([[0, 1.69], [45, 1.675], [70, 1.60], [90, 1.56], [180, 1.50]], .010, .010, .002, 20)
			for i in 5: lock([scalp((i - 2) * 9, 1.752, .010), scalp((i - 2) * 15 + 5, 1.72, .028), scalp((i - 2) * 17 + 14, 1.652, .016)], .026, .011, .03 * (i % 2))
			lock([scalp(0, 1.758, .006), Vector3(.008, 1.80, -.02), Vector3(.034, 1.808, -.034)], .014, .010)
		"秃顶": cap_hair([[0, 1.752], [45, 1.742], [70, 1.62], [80, 1.548], [100, 1.57], [122, 1.5], [180, 1.466]], .009, 0, .002, 26)
		"短发":
			cap_hair(LADY, .02, .02, .003, 17)
			for i in 6: lock([scalp(26 - i * 3, 1.750, .022), scalp(12 - i * 11, 1.717, .040), scalp(-8 - i * 12, 1.65 - i * .008, .028), scalp(-16 - i * 13, 1.602 - i * .006, .018)], .027, .012, .03 * (i % 2))
			for side in [-1, 1]:
				for i in 4: lock([scalp(side * (58 + i * 14), 1.70, .022), scalp(side * (68 + i * 14), 1.60, .034), scalp(side * (72 + i * 14), 1.50, .032), scalp(side * (64 + i * 14), 1.452, .022)], .026, .012, .03 * (i % 2))
			_nape(6, 1.448)
		"波波头":
			cap_hair(LADY, .02, .016, .002, 17)
			curtain([[1.408, .13, .115, .018], [1.43, .152, .137, .012], [1.5, .168, .16, 0], [1.6, .17, .17, -.006], [1.66, .158, .158, -.008]], 66, .003)
			_bangs(7, 14.5, 1.592, .031, 0, .35)
			for side in [-1, 1]: lock([scalp(side * 52, 1.71, .024), Vector3(side * .160, 1.60, -.085), Vector3(side * .160, 1.48, -.080), Vector3(side * .128, 1.405, -.092)], .030, .013)
		"长直发":
			cap_hair(LADY, .02, .016, .002, 17)
			var fall := [[1.17, .1, .045, .135], [1.24, .125, .06, .122], [1.35, .14, .085, .085], [1.45, .15, .125, .035], [1.55, .164, .16, 0], [1.66, .158, .158, -.008]]
			curtain(fall, 78, .003)
			_tips(fall, 9, 84, 1.30, .17, .034)
			_bangs(7, 14, 1.594, .030, 3, .6)
			_framing(1.36)
		"双马尾":
			cap_hair(LADY, .018, .016, .003, 24)
			_bangs(7, 14, 1.594, .030, 3, .7)
			_framing(1.40)
			for side in [-1, 1]:
				var knot := Vector3(side * .150, 1.668, .062)
				ell(knot, Vector3(.022, .024, .024), 12, 8, CLOTH, look.accent)
				for i in 2: ell(knot + Vector3(side * .012, .020 * (i * 2 - 1), .016), Vector3(.012, .024, .016), 10, 6, CLOTH, look.accent.lightened(.1))
				for i in 5:
					var a := i * TAU / 5
					var off := Vector3(cos(a), 0, sin(a))
					lock([knot, knot + Vector3(side * .060, .006, .02) + off * .020, knot + Vector3(side * .092, -.13, .034) + off * .030, knot + Vector3(side * .074, -.29 - .03 * (i % 3), .020) + off * .016], .034, .026, .03 * (i % 2))
		"卷发", "大波浪":
			var long: bool = style == "大波浪"
			cap_hair(LADY, .026, .024, .004, 13)
			var wave := [[1.20, .135, .07, .115], [1.30, .150, .088, .092], [1.38, .168, .118, .05], [1.47, .170, .145, .02], [1.56, .178, .17, 0], [1.66, .162, .162, -.008]] if long else [[1.36, .140, .125, .03], [1.42, .168, .150, .014], [1.5, .180, .168, .004], [1.6, .180, .176, -.006], [1.68, .160, .160, -.008]]
			curtain(wave, 74, .008, 11)
			for i in 13:  # 一卷一卷垂着的发束，左右扭着
				var phi := deg_to_rad(lerpf(66, 294, i / 12.0))
				var low := (1.16 if long else 1.335) + .018 * (i % 3)
				var pts := []
				for k in 7:
					var y := lerpf(1.64, low, k / 6.0)
					pts.append(spot(wave, phi + .085 * (1 if k % 2 else -1), maxf(y, wave[0][0]), .012 + .014 * (k % 2)) + Vector3.UP * minf(0, y - wave[0][0]))
				lock(pts, .032, .020, .035 * (i % 3))
			for i in 7:
				var d := (i - 2) * 15.0
				lock([scalp(d * .4 - 10, 1.752, .024), scalp(d * .8, 1.726, .046), scalp(d + 9, 1.665, .046), scalp(d + 1, 1.624, .034), scalp(d + 14, 1.594, .018)], .030, .015, .035 * (i % 3))
			_framing(1.40 if long else 1.45, .012)
		"马尾":
			cap_hair(LADY, .015, .014, .003, 24)
			_bangs(6, 15, 1.596, .029, 8, .8)
			_framing(1.42)
			var tie := scalp(180, 1.68, .034)
			ell(tie, Vector3(.030, .030, .024), 12, 8, CLOTH, look.accent)
			for i in 7:
				var x := (i - 3) * .017
				lock([tie, tie + Vector3(x, .030, .055), tie + Vector3(x * 1.7, -.10, .094), tie + Vector3(x * 1.3, -.24, .066), tie + Vector3(x * .5, -.36 - .02 * (i % 3), .040)], .030, .026, .03 * (i % 2))
		"丸子头":
			cap_hair(LADY, .014, .013, .003, 24)
			_part()
			ell(scalp(180, 1.66, .045), Vector3(.056, .052, .048), 16, 10, HAIR, look.hair.lightened(.03), .07)
			tube(scalp(180, 1.655, .004), scalp(180, 1.66, .03), .042, .04, 14, CLOTH, look.accent)
		"低髻":
			cap_hair([[0, 1.682], [35, 1.664], [62, 1.592], [80, 1.55], [110, 1.52], [180, 1.462]], .013, .014, .003, 24)
			_part()
			ell(Vector3(0, 1.478, .137), Vector3(.054, .045, .036), 16, 10, HAIR, look.hair.lightened(.02), .07)
			seam([Vector3(-.045, 1.487, .158), Vector3(0, 1.482, .177), Vector3(.045, 1.487, .158)], .006, look.accent, GLOSS)
		"麻花辫":
			cap_hair(LADY, .015, .014, .003, 24)
			_part()
			for i in 9:
				var u := i / 8.0
				ell(Vector3(.09 + .035 * sin(u * 2.4), 1.455 - u * .29, lerpf(.06, -.13, smoothstep(0, .55, u))) + Vector3(.008 * (i % 2 * 2 - 1), 0, 0), Vector3(.030, .027, .026) * (1 - u * .25), 10, 7, HAIR, look.hair.lightened(.04 * (i % 2)))
			ell(Vector3(.113, 1.14, -.135), Vector3(.017, .012, .017), 10, 6, CLOTH, look.accent)
			ell(Vector3(.113, 1.112, -.135), Vector3(.015, .026, .015), 10, 6, HAIR, look.hair)
	if look.woman and "发卡" in look.gear and not hat:  # 爱花草的人头上别一朵小花
		var at := scalp(-56, 1.655, .036)
		for i in 5: ell(at + Vector3(-.004, .013 * sin(i * TAU / 5), .013 * cos(i * TAU / 5)), Vector3(.007, .011, .011), 8, 5, PLAIN, look.accent.lightened(.2))
		ell(at + Vector3(-.009, 0, 0), Vector3(.006, .007, .007), 8, 5, PLAIN, GOLD)

## 刘海：n 束，隔 gap 度一束，垂到 low；lean 往一边偏几度，messy 是长短参差的程度
func _bangs(n: int, gap: float, low: float, width: float, lean: float, messy: float) -> void:
	for i in n:
		var d := (i - (n - 1) * .5) * gap
		var tip := low - .014 * smoothstep(20, 46, absf(d)) + messy * .012 * sin(i * 2.3 + float(look.seed))
		if covered(): lock([scalp(d * .95, 1.678, .004), scalp(d, 1.645, .018), scalp(d + lean, minf(tip, 1.60), .016)], width * .95, .010, .03 * (i % 2))
		else: lock([scalp(d * .35, 1.754, .012), scalp(d * .75, 1.722, .034), scalp(d, 1.664, .034), scalp(d + lean, tip, .018)], width, .012, .03 * (i % 2))

## 鬓角
func _sides(low: float) -> void:
	for side in [-1, 1]:
		for i in 2: lock([scalp(side * (62 + i * 12), 1.688, .020), scalp(side * (70 + i * 11), 1.60, .026), Vector3(side * (.140 + .006 * i), low + .014 * i, -.078 + .03 * i)], .022, .011, .03 * i)

## 后脖颈的发尾
func _nape(n: int, low: float) -> void:
	for i in n:
		var d := lerpf(112, 248, i / (n - 1.0))
		lock([scalp(d, 1.66, .016), scalp(d, 1.56, .028), scalp(d + 5 * (i % 2 * 2 - 1), low + .010 * (i % 2), .030)], .034, .013, .03 * (i % 2))

## 脸两边垂下来的长鬓发
func _framing(low: float, curl := 0.0) -> void:
	for side in [-1, 1]:
		lock([scalp(side * 56, 1.688 if covered() else 1.715, .022), Vector3(side * .158, 1.60, -.082), Vector3(side * (.156 + curl), 1.50, -.086), Vector3(side * (.142 - curl), lerpf(1.50, low, .55), -.092), Vector3(side * .128, low, -.098)], .022, .012, .03)

## 长发末梢的一排尖
func _tips(rows: Array, n: int, from: float, start: float, drop: float, width: float) -> void:
	for i in n:
		var phi := deg_to_rad(lerpf(from, 360 - from, i / (n - 1.0)))
		var end: Vector3 = spot(rows, phi, rows[0][0], .004)
		lock([spot(rows, phi, start + .06, -.004), spot(rows, phi, start, .003), end, end + Vector3(0, start - rows[0][0] - drop - .02 * (i % 2), 0)], width, .014, .03 * (i % 2))

## 从头顶分开，梳到两边耳后
func _part() -> void:
	if covered():
		_bangs(6, 15, 1.602, .028, 6, .5)
		_framing(1.44)
		return
	_framing(1.43)
	for side in [-1, 1]:  # 额前往两边撇的两绺
		lock([scalp(-12, 1.752, .016), scalp(-12 + side * 20, 1.712, .036), scalp(-6 + side * 38, 1.645, .032), scalp(-3 + side * 56, 1.585, .018)], .036, .012, .02)
	for side in [-1, 1]:
		for i in 5: lock([scalp(-12 + side * 3, 1.748 - i * .012, .02), scalp(-12 + side * (30 + i * 7), 1.725 - i * .015, .03), scalp(side * (56 + i * 6), 1.655 - i * .008, .024), scalp(side * (82 + i * 4), 1.56 - i * .004, .018)], .026, .012, .025 * (i % 2))

# ───────── 帽子 ─────────

func headwear() -> void:
	var c: Color = look.hat_color
	var dome := func(low: float, r: float, high: float, col: Color, mat: int) -> void:
		loft([[low, SKULL_R.x + r, SKULL_R.z + r, -.008], [low + (high - low) * .35, (SKULL_R.x + r) * .97, (SKULL_R.z + r) * .97, -.006], [low + (high - low) * .7, (SKULL_R.x + r) * .77, (SKULL_R.z + r) * .77, -.004],
			[low + (high - low) * .92, (SKULL_R.x + r) * .42, (SKULL_R.z + r) * .42, 0], [high, .004, .004, 0]], col, mat, 32, .015)
	match look.hat:
		"安全帽", "矿帽":
			dome.call(1.655, .024, 1.81, c, GLOSS)
			brim(1.655, .024, .018, .062, c.darkened(.06), GLOSS)
			for x in [-.03, 0, .03]: seam([Vector3(x, 1.758, -.128), Vector3(x, 1.796, -.06), Vector3(x, 1.807, 0), Vector3(x, 1.796, .055), Vector3(x, 1.758, .12)], .008, c.lightened(.06), GLOSS)
			for side in [-1, 1]: seam([Vector3(side * .152, 1.65, -.03), Vector3(side * .137, 1.48, -.055), Vector3(side * .05, 1.383, -.095), Vector3(0, 1.374, -.1)], .004, INK)
			if look.hat == "矿帽":
				tube(Vector3(0, 1.715, -.165), Vector3(0, 1.715, -.208), .034, .038, 16, GLOSS, BLACK, true)
				ell(Vector3(0, 1.715, -.209), Vector3(.029, .029, .009), 16, 6, GLOW, Color("fff1c0"))
				seam([Vector3(.03, 1.73, -.17), Vector3(.12, 1.752, -.08), Vector3(.13, 1.74, .06), Vector3(.05, 1.67, .175)], .005, BLACK, GLOSS)
		"警帽", "保安帽", "司机帽":
			shell([[1.655, .166, .17, -.008], [1.705, .17, .174, -.008]], 1.655, 1.705, 0, c.darkened(.35), CLOTH)
			loft([[1.7, .17, .174, -.008], [1.725, .19, .194, -.01], [1.752, .212, .216, -.012], [1.768, .205, .209, -.012], [1.785, .12, .12, -.01], [1.79, .004, .004, -.01]], c, CLOTH, 36, .008)
			brim(1.66, .02, -.002, .07, BLACK, GLOSS)
			seam([Vector3(-.13, 1.682, -.13), Vector3(-.07, 1.68, -.174), Vector3(0, 1.68, -.187), Vector3(.07, 1.68, -.174), Vector3(.13, 1.682, -.13)], .005, GOLD if look.hat != "司机帽" else STEEL, GLOSS)
			ell(Vector3(0, 1.728, -.2), Vector3(.018, .022, .008), 14, 8, GLOSS, GOLD if look.hat == "警帽" else STEEL)
			if look.hat == "警帽": ell(Vector3(0, 1.729, -.207), Vector3(.009, .011, .005), 10, 6, GLOSS, Color("b83432"))
		"棒球帽":
			dome.call(1.65, .02, 1.788, c, CLOTH)
			brim(1.652, .018, -.004, .085, c.darkened(.22), CLOTH)
			ell(Vector3(0, 1.788, 0), Vector3(.01, .006, .01), 8, 5, CLOTH, c.darkened(.22))
			tag(0, 1.7, .06, .034, .02, WHITE, CLOTH, false, [[1.65, .166, .17, -.008], [1.71, .158, .162, -.006], [1.75, .13, .13, 0]])
		"头盔":
			dome.call(1.6, .036, 1.825, c, GLOSS)
			shell([[1.525, .165, .15, .02], [1.6, .182, .186, -.008]], 1.525, 1.61, .001, c.darkened(.08), GLOSS, func(_y): return .14)
			for side in [-1, 1]: seam([Vector3(side * .165, 1.56, -.03), Vector3(side * .13, 1.45, -.06), Vector3(side * .04, 1.38, -.1), Vector3(0, 1.374, -.103)], .005, INK)
			panel(1.63, 1.68, func(_y): return .12, .004, Color("33475c"), GLOSS, false, [[1.6, .182, .186, -.008], [1.7, .175, .178, -.006]])
		"厨师帽":
			shell([[1.65, .164, .168, -.006], [1.73, .168, .172, -.004]], 1.65, 1.73, 0, WHITE, CLOTH)
			for i in 12: ell(Vector3(.09 * cos(i * TAU / 12), 1.785, .09 * sin(i * TAU / 12)), Vector3(.09, .07, .05), 12, 8, CLOTH, WHITE.darkened(.03 * (i % 2)))
			ell(Vector3(0, 1.815, 0), Vector3(.12, .055, .12), 14, 8, CLOTH, WHITE)
		"头巾":
			dome.call(1.655, .032, 1.808, c, CLOTH)
			tube(Vector3(0, 1.672, -.008), Vector3(0, 1.645, -.008), .172, .176, 28, CLOTH, c.darkened(.18))
			for i in 14: ell(scalp(i * 77.0, 1.69 + (i % 3) * .02, .029), Vector3.ONE * .009, 8, 5, CLOTH, WHITE)
			for side in [-1, 1]: lock_cloth([Vector3(0, 1.61, .175), Vector3(side * .04, 1.56, .205), Vector3(side * .055, 1.49, .195)], c)
			ell(Vector3(0, 1.62, .178), Vector3(.024, .02, .016), 10, 6, CLOTH, c.darkened(.12))
		"护士帽":
			loft([[1.725, .125, .09, .02], [1.75, .132, .1, .02], [1.803, .118, .088, .022], [1.812, .004, .004, .022]], WHITE, CLOTH, 28, .01)
			tag(0, 1.764, .16, .009, .003, Color("4a86b8"), CLOTH, false, [[1.725, .125, .09, .02], [1.75, .132, .1, .02], [1.803, .118, .088, .022]])
		"毛线帽":
			dome.call(1.645, .025, 1.8, c, CLOTH)
			shell([[1.625, .172, .176, -.008], [1.68, .175, .179, -.008]], 1.625, 1.68, .003, c.darkened(.15), CLOTH)
			for i in 40: tube(spot([[1.625, .178, .182, -.008], [1.68, .181, .185, -.008]], i * TAU / 40, 1.63), spot([[1.625, .178, .182, -.008], [1.68, .181, .185, -.008]], i * TAU / 40, 1.676), .004, .004, 4, CLOTH, c.darkened(.05))

func lock_cloth(points: Array, c: Color) -> void:
	for i in points.size() - 1: tube(points[i], points[i + 1], .012 + i * .006, .018 + i * .006, 8, CLOTH, c, true)

## 帽檐：side 是四周伸出多少，ahead 是正前方伸出多少
func brim(y: float, base: float, side: float, ahead: float, c: Color, mat: int) -> void:
	for under in [false, true]:
		var rows := [PackedVector3Array(), PackedVector3Array()]
		for i in 33:
			var phi := (TAU * i / 32) if side > 0 else lerpf(-1.25, 1.25, i / 32.0)
			var out := side + (ahead - side) * pow(maxf(0, cos(phi)), 1.5)
			for k in 2:
				var r := base + (maxf(out, 0) if k == 0 else -.004)
				rows[k].append(Vector3(sin(phi) * (SKULL_R.x + r), y - (.016 * maxf(0, cos(phi)) if k == 0 else 0.0) - (.005 if under else 0.0), -.008 - cos(phi) * (SKULL_R.z + r)))
		if under:
			rows.reverse()
			sheet(rows, c.darkened(.2), mat)
		else: sheet(rows, c, mat)

# ───────── 衣服 ─────────

func hem(y: float, off: float, c: Color, h := .022) -> void: shell(trunk, y, y + h, off, c, CLOTH)

## 立领拉链外套：肩上一块拼色，两条滚边，斜插袋
func jacket(coat: Color) -> void:
	var trim := coat.darkened(.28)
	var pale := coat.lerp(Color.WHITE, .72 if coat.get_luminance() < .5 else .0) if coat.get_luminance() < .5 else coat.darkened(.16)
	var n := 28 if fine else 22
	var gap := .025 if fine else .04
	shell(trunk, .775, 1.272, .016, coat, CLOTH, Callable(), n, gap)
	shell(trunk, 1.262, 1.387, .0185, pale, CLOTH, Callable(), n, .014)
	shell(trunk, 1.250, 1.264, .0195, trim, DETAIL, Callable(), n)
	shell(trunk, .752, .796, .0195, trim, CLOTH, Callable(), n)
	shell(trunk, .770, .776, .0205, pale, DETAIL, Callable(), n)
	loft([[1.360, .084, .078, 0], [1.375, .078, .078, 0], [1.408, .074, .076, -.002], [1.424, .073, .075, -.004], [1.427, .062, .064, -.002]], trim, CLOTH, 20, .02)
	# 拉链
	panel(.756, 1.352, func(_y): return .0075, .0215, STEEL, DETAIL)
	tag(0, 1.296, .013, .030, .027, GOLD, GLOSS)
	for side in [-1, 1]:
		seam([front(side * .080, .872, .0185), front(side * .125, .965, .0185)], .0042, trim)
		seam([front(side * .086, .872, .0215), front(side * .131, .965, .0215)], .0020, pale)
	if fine: seam([front(-.088, 1.196, .0205), front(-.069, 1.196, .0205), front(-.050, 1.196, .0205)], .0025, pale)

func boot(base: float) -> void:
	at(0, base, 0)
	var upper := Color("5a4348")
	loft([[0, .040, .112, -.048], [.004, .054, .140, -.048], [.028, .055, .142, -.048], [.032, .044, .115, -.048]], SOLE, CLOTH, 22, .008)
	loft([[.013, .0555, .1425, -.048], [.018, .0555, .1425, -.048]], Color("d8644a"), DETAIL, 22, .008)
	loft([[.028, .051, .136, -.048], [.050, .051, .134, -.046], [.072, .048, .112, -.030], [.092, .046, .080, -.004], [.120, .048, .060, .016], [.158, .054, .062, .016], [.164, .045, .052, .016]], upper, CLOTH, 22, .012)
	loft([[.146, .0555, .0635, .016], [.164, .0565, .0645, .016]], upper.lightened(.22), CLOTH, 20, .012)
	ell(Vector3(0, .040, -.150), Vector3(.040, .022, .036), 12, 7, CLOTH, SOLE)
	for i in 4:
		var y := .073 + i * .0125
		var z := -.128 + i * .024
		seam([Vector3(-.022, y, z), Vector3(0, y + .008, z - .001), Vector3(.022, y, z)], .0032, SOLE)
	for side in [-1, 1]: seam([Vector3(side * .050, .045, -.062), Vector3(side * .050, .072, -.018), Vector3(side * .048, .050, .030)], .0045, SOLE)
	pop()

func trousers(pants: Color, split: bool) -> void:
	loft([[-.468, .012, .014, 0], [-.45, .046, .050, 0], [-.4, .064, .068, 0], [-.3, .071, .077, 0], [-.12, .084, .090, 0], [0, .086, .094, 0], [.07, .060, .070, 0]], pants, CLOTH, 20 if fine else 14, .04)
	seam([Vector3(.0725, -.32, 0), Vector3(.0845, -.12, 0), Vector3(.0865, 0, 0)], .0022, pants.lightened(.22))
	if not split: shin(pants, -.4, .846)

func shin(pants: Color, offset: float, height: float) -> void:
	at(0, offset, 0)
	loft([[-.318, .056, .064, .004], [-.29, .062, .070, .002], [-.14, .064, .074, .004], [-.03, .063, .069, 0], [.02, .059, .063, 0], [.06, .014, .016, 0]], pants, CLOTH, 20 if fine else 14, .035)
	loft([[-.322, .0585, .0665, .004], [-.300, .0625, .0705, .003]], pants.darkened(.22), CLOTH, 20 if fine else 14, .02)
	pop()
	if height > 0: boot(-height)

func pack(leather: Color) -> void:
	var edge := leather.darkened(.36)
	for side in [-1, 1]:
		var x: float = side * .115
		strap(x, .042, 1.0, 1.325, .025, edge)
		strap(x, .042, 1.18, 1.325, .025, edge, CLOTH, true)
		seam([front(x, 1.318, .026), Vector3(x, 1.372, -.040), Vector3(x, 1.384, .012), Vector3(x, 1.366, .062), front(x, 1.318, .026, trunk, true)], .0205, edge, CLOTH)
		seam([front(x, 1.004, .028), spot(trunk, side * 1.25, .945, .030), spot(trunk, side * 2.0, .93, .036)], .0100, edge, CLOTH)
		tag(x, 1.13, .050, .026, .033, GOLD, GLOSS)
	loft([[.855, .01, .01, .21], [.866, .140, .070, .21], [.89, .170, .096, .21], [.96, .184, .107, .21], [1.18, .182, .104, .21], [1.25, .158, .088, .21], [1.283, .10, .055, .21], [1.29, .01, .01, .21]], leather, CLOTH, 26, .03)
	loft([[1.116, .186, .108, .214], [1.13, .190, .112, .215], [1.215, .187, .108, .215], [1.268, .150, .084, .215], [1.292, .07, .04, .215], [1.298, .001, .001, .215]], leather.lightened(.16), CLOTH, 26, .02)
	loft([[1.110, .187, .109, .214], [1.120, .190, .112, .214]], edge, DETAIL, 26, .02)
	# 前袋、搭扣、提手和星形布章
	loft([[.905, .02, .01, .30], [.915, .105, .040, .305], [.94, .116, .050, .305], [1.03, .114, .048, .305], [1.055, .098, .036, .305], [1.062, .02, .01, .305]], leather.darkened(.10), CLOTH, 20, .02)
	seam([Vector3(-.096, 1.028, .338), Vector3(0, 1.032, .357), Vector3(.096, 1.028, .338)], .0035, GOLD, CLOTH)
	for x in [-.085, .085]:
		box(x - .012, 1.070, .296, x + .012, 1.225, .322, CLOTH, edge)
		box(x - .018, 1.085, .312, x + .018, 1.118, .327, GLOSS, GOLD)
	seam([Vector3(-.055, 1.27, .200), Vector3(-.042, 1.325, .200), Vector3(.042, 1.325, .200), Vector3(.055, 1.27, .200)], .010, edge, CLOTH)
	ell(Vector3(0, 1.172, .318), Vector3(.040, .040, .009), 18, 5, CLOTH, INK)
	for i in 5:
		var d := Vector3(sin(i * TAU / 5), cos(i * TAU / 5), 0)
		tube(Vector3(0, 1.172, .327), Vector3(0, 1.172, .327) + d * .029, .010, .001, 6, DETAIL, GOLD)

func scarf() -> void:
	var orange := Color("e76735")
	var n := 28 if fine else 20
	loft([[1.318, .115, .108, 0], [1.332, .150, .135, -.002], [1.358, .162, .148, -.004], [1.384, .150, .140, -.004], [1.396, .12, .115, -.002]], orange.darkened(.12), CLOTH, n, .012)
	loft([[1.366, .125, .118, -.002], [1.380, .148, .140, -.006], [1.402, .152, .145, -.010], [1.422, .138, .134, -.008], [1.430, .10, .10, -.002]], orange, CLOTH, n, .012)
	for y in [1.392, 1.410]: loft([[y, .1525, .1455, -.010], [y + .005, .1520, .1450, -.010]], orange.lightened(.25), DETAIL, n, .01)

func fringe() -> void:
	var orange := Color("e76735")
	push(Transform3D(Basis(Vector3.BACK, -.24), Vector3(0, 0, .012)))
	ell(Vector3(0, 0, .010), Vector3(.054, .040, .038), 14, 8, CLOTH, orange)
	# 垂下来的一截，中间微微鼓起，两边往后收
	for back in [false, true]:
		var out := []
		for j in 9:
			var y := -.28 + j * .035
			var line := PackedVector3Array()
			for i in 7:
				var u := (i / 3.0 - 1) * (-1 if back else 1)
				line.append(Vector3(u * (.046 - .008 * smoothstep(-.1, 0, y)), y, (.010 if back else -.020 + .012 * u * u) + .004 * sin(y * 30)))
			out.append(line)
		sheet(out, orange.darkened(.15 if back else 0.0), CLOTH)
	for y in [-.262, -.238]: box(-.045, y, -.024, .045, y + .009, -.012, DETAIL, GOLD)
	for i in 7:
		var x := (i - 3) * .0135
		seam([Vector3(x, -.274, -.006), Vector3(x * 1.05, -.300, -.008), Vector3(x * 1.1, -.322, -.004)], .0062, orange, CLOTH, .002)
	pop()

func sleeve(coat: Color, lower: bool) -> void:
	# 旅人的手臂按关节距离伸缩，局部 Y 正方向指向手腕。
	var n := 20
	if not lower:
		loft([[-.49, .01, .01, 0], [-.482, .17, .17, 0], [-.45, .31, .31, 0], [-.3775, .405, .405, 0], [-.2, .42, .42, 0], [.1, .405, .405, 0], [.3775, .37, .37, 0], [.46, .30, .30, 0], [.51, .16, .16, 0], [.52, .01, .01, 0]], coat, CLOTH, n, .05)
		var pale := coat.lerp(Color.WHITE, .72) if coat.get_luminance() < .5 else coat.darkened(.16)
		for q in [-.012, .012]: seam([Vector3(.418, -.30, q * 6), Vector3(.424, -.1, q * 6), Vector3(.408, .15, q * 6), Vector3(.375, .38, q * 6)], .012, pale, DETAIL)
		return
	loft([[-.525, .01, .01, 0], [-.515, .19, .19, 0], [-.46, .37, .37, 0], [-.36, .440, .440, 0], [-.1, .435, .435, 0], [.2, .400, .400, 0], [.34, .385, .385, 0]], coat, CLOTH, n, .05)
	loft([[.29, .400, .400, 0], [.32, .420, .420, 0], [.41, .385, .385, 0], [.425, .30, .30, 0]], coat.darkened(.28), CLOTH, n, .03)

## 手：掌心朝里，四指并拢微微弯着，拇指在前
func hand(side: int, skin: Color) -> void:
	ell(Vector3(0, .018, 0), Vector3(.023, .044, .036), 12, 8, SKIN, skin)
	tube(Vector3(0, .075, 0), Vector3(0, .02, 0), .026, .024, 10, SKIN, skin)
	for j in 4:
		var z := (j - 1.5) * .0165
		var long: float = [.056, .064, .060, .046][j]
		seam([Vector3(0, .004, z), Vector3(-side * .003, -.020 - long * .35, z * 1.04), Vector3(-side * .012, -.018 - long, z * .96)], .0098, skin, SKIN, .0066)
	seam([Vector3(-side * .006, .036, -.024), Vector3(-side * .015, .008, -.044), Vector3(-side * .020, -.022, -.047)], .0115, skin, SKIN, .0074)
