extends "res://脚本/人物造型.gd"
## 大人的精细模型：爸妈和爷爷奶奶用。关节位置和旅人一致，所以抱孩子、下蹲、数落这些动作都能共用。
## 穿什么、长什么样由 父母造型.gd 给的 look 决定。面朝 -Z，原点在脚底；φ 是绕身体的角度，0 在正前方，往 +X 转。
const SKULL := Vector3(0, 1.595, -.008)
const SKULL_R := Vector3(.146, .165, .15)
const WHITE := Color("f2efe8")
const BLACK := Color("23242c")
const STEEL := Color("b9bec4")
const UPPER := .155  # 上臂、小臂的放大倍数，和 旅人.gd 的 reach() 一致
const LOWER := .129

var look: Dictionary
var trunk: Array   # 身体的轮廓：[高度, 半宽, 半深, 前后]
var face_rows: Array

func _init(l := {}) -> void:
	super()
	look = l
	if l.is_empty(): return
	trunk = _trunk()
	var j: float = l.jaw
	face_rows = [[1.383, .012, .02, -.075], [1.391, .046 * j, .05, -.066], [1.413, .078 * j, .083, -.053], [1.45, .108 * j, .114, -.037],
		[1.495, .13 * (.5 + j * .5), .134, -.026], [1.545, .142, .146, -.015], [1.595, .146, .15, -.008]]
	for a in [15, 30, 45, 58, 70, 80, 88]:
		var e := deg_to_rad(a)
		face_rows.append([SKULL.y + SKULL_R.y * sin(e), SKULL_R.x * cos(e), SKULL_R.z * cos(e), SKULL.z])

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
func sheet(rows: Array, color: Color, mat := PLAIN, closed := false, strand := 0.0, tint := []) -> void:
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
	for j in m - 1:
		var p0: PackedVector3Array = rows[j]
		var p1: PackedVector3Array = rows[j + 1]
		for i in (n if closed else n - 1):
			var k := (i + 1) % n
			if tint:
				for q in [[j, i], [j, k], [j + 1, k], [j, i], [j + 1, k], [j + 1, i]]: v(rows[q[0]][q[1]], normals[q[0]][q[1]], tint[q[0]][q[1]], mat)
				continue
			var c := color if strand == 0 else color.lightened(strand * (.5 + .5 * sin(i * 2.4 + sin(i * 1.3) * 2)))
			patch(p0[i], p0[k], p1[k], p1[i], normals[j][i], normals[j][k], normals[j + 1][k], normals[j + 1][i], c, mat)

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
		var n := 6 if r < .006 else 10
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

## 脸上的起伏：鼻梁、鼻头、鼻翼、眼窝、颧骨、嘴唇、下巴
func _relief(x: float, y: float) -> float:
	var a := absf(x)
	var big: float = look.nose
	return big * (.0095 * exp(-pow(x / .0085, 2)) * smoothstep(1.585, 1.535, y) * smoothstep(1.508, 1.522, y) + .013 * _bell(x, y, 0, 1.523, .0125, .0115) + .006 * _bell(a, y, .0135, 1.518, .007, .0075)) \
		- .0045 * _bell(a, y, .054, 1.556, .024, .018) + .003 * _bell(a, y, .078, 1.512, .028, .022) + .0035 * _bell(x, y, 0, 1.471, .024, .01) + .005 * _bell(x, y, 0, 1.418, .032, .02)

## 皮肤颜色跟着位置走：腮红、鼻头、眼袋、胡茬，边缘都是化开的
func _tone(x: float, y: float) -> Color:
	var a := absf(x)
	var c: Color = look.skin
	c = c.lerp(Color("dc6a58"), (.34 if look.woman else .2) * _bell(a, y, .088, 1.506, .024, .017) + .12 * _bell(x, y, 0, 1.522, .016, .012))
	c = c.darkened(.1 * _bell(a, y, .056, 1.572, .026, .01) + (.14 if look.tired or look.age > 50 else .04) * _bell(a, y, .055, 1.53, .02, .007) + .1 * _bell(x, y, 0, 1.508, .013, .005))
	if look.beard == "胡茬":
		var chin := smoothstep(1.462 + a * .45, 1.44 + a * .45, y) + .8 * _bell(x, y, 0, 1.494, .032, .008)
		c = c.lerp(look.hair, .25 * clampf(chin, 0, 1) * smoothstep(1.385, 1.4, y))
	return c

func _face() -> void:
	var ys := steps(1.383, 1.4, .006)
	ys.append_array(steps(1.408, 1.59, .0065))
	ys.append_array(steps(1.61, 1.759, .02))
	var n := 64
	var pts := []
	var tint := []
	for y in ys:
		var line := PackedVector3Array()
		var tones := PackedColorArray()
		for i in n:
			var u := i * 2.0 / n
			if u > 1: u -= 2
			var phi := PI * (.32 * u + .68 * u * u * u)
			var q := spot(face_rows, phi, y)
			if absf(phi) < 1.4 and y < 1.6:
				tones.append(_tone(q.x, y))
				q.z -= _relief(q.x, y)
			else: tones.append(look.skin)
			line.append(q)
		pts.append(line)
		tint.append(tones)
	sheet(pts, look.skin, PLAIN, true, 0.0, tint)

func scalp(deg: float, y: float, off := 0.0) -> Vector3:
	var phi := deg_to_rad(deg)
	var e := asin(clampf((y - SKULL.y) / SKULL_R.y, -1, 1))
	return SKULL + Vector3(sin(phi) * cos(e) * (SKULL_R.x + off), sin(e) * (SKULL_R.y + off), -cos(phi) * cos(e) * (SKULL_R.z + off))

func skull() -> void:
	var skin: Color = look.skin
	var woman: bool = look.woman
	var old: float = smoothstep(38, 66, look.age)
	_face()
	loft([[1.31, .055 if woman else .064, .057 if woman else .064, .002], [1.4, .049 if woman else .06, .053 if woman else .06, -.004], [1.48, .056, .064, -.004]], skin, PLAIN, 18, .03)
	for side in [-1, 1]:
		ell(Vector3(side * .148, 1.525, -.008), Vector3(.017, .036, .024), 12, 8, PLAIN, skin)
		ell(Vector3(side * .158, 1.527, -.018), Vector3(.008, .022, .012), 8, 6, PLAIN, skin.darkened(.18))
		var x: float = side * .056
		# 眼皮、眉毛
		var lid := []
		for i in 7:
			var u := (i / 6.0 - .5) * 2
			lid.append(skin_at(x + u * .021, 1.571 - u * u * .008 - (u * side) * .002, .003))
		seam(lid, .0034 if woman else .0026, INK)
		if woman:
			seam([skin_at(x + side * .02, 1.563, .003), skin_at(x + side * .028, 1.569, .003)], .002, INK)
		if old > .3 or look.tired: seam([skin_at(x - .015, 1.531, .001), skin_at(x, 1.527, .001), skin_at(x + .015, 1.531, .001)], .0016, skin.darkened(.17))
		_brow(side)
		# 法令纹和眼角
		if old > .25: seam([skin_at(side * .034, 1.505, .0008), skin_at(side * .046, 1.488, .0008), skin_at(side * .049, 1.47, .0008)], .0016 + old * .0008, skin.darkened(.14 + .08 * old))
		if old > .5:
			for j in 2: seam([skin_at(side * .088, 1.552 - j * .009, .001), skin_at(side * .105, 1.555 - j * .016, .001)], .0014, skin.darkened(.2))
	if old > .6:
		for j in 2: seam([skin_at(-.045, 1.628 + j * .014, .001), skin_at(0, 1.631 + j * .014, .001), skin_at(.045, 1.628 + j * .014, .001)], .0014, skin.darkened(.15))
	_mouth()
	_beard()
	if "眼镜" in look.gear: _glasses()
	if "耳环" in look.gear:
		for side in [-1, 1]: ell(Vector3(side * .152, 1.482, -.012), Vector3(.007, .009, .007), 10, 6, GLOSS, Color("f0e6d2") if look.wealth < 2 else GOLD)

func _brow(side: int) -> void:
	var woman: bool = look.woman
	var rise: Array = [[.0, .006, .0], [.003, .01, .004], [.001, .004, .002], [-.004, .005, .004]][look.temper]
	var pts := []
	for i in 6:
		var u := i / 5.0
		pts.append(skin_at(side * lerpf(.03, .086, u), 1.594 + lerpf(rise[0], rise[2], u) + sin(u * PI) * rise[1], .002))
	seam(pts, .0036 if woman else .0058, look.hair.darkened(.1), PLAIN, .0016 if woman else .003)

func _mouth() -> void:
	var lip: Color = Color("b5473f") if look.woman else look.skin.darkened(.12).lerp(Color("a04c40"), .55)
	if look.woman and look.wealth == 0: lip = lip.lerp(look.skin, .35)
	var w := .027
	var curve: float = [.007, .01, .003, .001][look.temper]  # 爱花草的温和、好客的爱笑、爱读书的安静、爱整洁的抿着嘴
	var y := 1.474
	var line := []
	for i in 9:
		var u := i / 4.0 - 1
		line.append(skin_at(u * w * (1.25 if look.temper == 1 else 1.0), y + curve * u * u, .002))
	if look.temper == 1:  # 咧嘴笑，露着牙
		var low := []
		for i in 9:
			var u := i / 4.0 - 1
			low.append(skin_at(u * w * 1.2, y + curve * u * u - .013 * (1 - u * u) - .001, .002))
		sheet([PackedVector3Array(low), PackedVector3Array(line)], Color("f6efe4"), GLOSS)
		seam(low, .0032, lip)
	else:
		var under := []
		for i in 9:
			var u := i / 4.0 - 1
			under.append(skin_at(u * w * .72, y - .0058 * (1 - u * u * .8) + curve * u * u * .5, .0005))
		seam(under, .0042 if look.woman else .0032, lip.lightened(.08))
	seam(line, .0032, lip.darkened(.16))

func _beard() -> void:
	match look.beard:
		"八字胡":
			for side in [-1, 1]:
				for i in 4: tube(skin_at(side * i * .009, 1.496 - i * i * .0011, .003), skin_at(side * (i + 1) * .009, 1.496 - (i + 1) * (i + 1) * .0011, .003), .0068 - i * .0012, .0056 - i * .0012, 8, PLAIN, look.hair)
		"山羊胡":
			for side in [-1, 1]: seam([skin_at(0, 1.496, .002), skin_at(side * .02, 1.492, .002), skin_at(side * .032, 1.478, .002)], .005, look.hair)
			for i in 5: tube(skin_at((i - 2) * .009, 1.424, .0), Vector3((i - 2) * .006, 1.362, -.147), .011, .003, 7, PLAIN, look.hair.lightened(.04 * (i % 2)))

func _glasses() -> void:
	var c: Color = [INK, Color("8c6a35"), Color("4b2f2a")][look.seed % 3]
	var square: bool = not look.woman or look.temper == 2
	for side in [-1, 1]:
		var rim := []
		for j in 21:
			var a := j * TAU / 20
			var px := signf(cos(a)) * pow(absf(cos(a)), .55 if square else 1.0)
			var py := signf(sin(a)) * pow(absf(sin(a)), .55 if square else 1.0)
			rim.append(Vector3(.058 * side + .037 * px, 1.55 + .027 * py, -.183 + absf(.058 + side * .037 * px) * .12))
		seam(rim, .0032, c, GLOSS)
		seam([Vector3(.095 * side, 1.558, -.171), Vector3(.151 * side, 1.558, -.07), Vector3(.155 * side, 1.55, -.005)], .003, c, GLOSS)
	seam([Vector3(-.021, 1.553, -.18), Vector3(0, 1.558, -.183), Vector3(.021, 1.553, -.18)], .003, c, GLOSS)

# ───────── 头发 ─────────

## 贴着头皮的一层。line 是 [角度, 发际线高度] 的列表（0 是额头正中），bulk 是厚度，top 是头顶另外加的蓬松
func cap_hair(line: Array, bulk: float, top := 0.0, ripple := .0025, waves := 23, lean := 0.0) -> void:
	var n := 56
	if covered():
		bulk = minf(bulk, .01)
		top = 0
		ripple = .001
	var out := []
	for j in 17:
		var s := j / 16.0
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
	sheet(out, look.hair, PLAIN, true, .05)

## 帽子把头顶整个扣住了
func covered() -> bool: return not look.hat in ["", "护士帽"]

func _line(line: Array, deg: float) -> float:
	for i in line.size() - 1:
		if deg <= line[i + 1][0]: return lerpf(line[i][1], line[i + 1][1], smoothstep(line[i][0], line[i + 1][0], deg))
	return line[-1][1]

## 一缕头发，沿几个点扫过去，两头收细
func lock(points: Array, width: float, thick: float, tint := 0.0) -> void:
	if covered() and points.any(func(q): return q.y > 1.69): return
	var curve := []
	for i in points.size() - 1:
		for k in 5:
			curve.append((points[i] as Vector3).cubic_interpolate(points[i + 1], points[maxi(0, i - 1)], points[mini(points.size() - 1, i + 2)], k / 5.0))
	curve.append(points[-1])
	var out := []
	for i in curve.size():
		var t: Vector3 = (curve[mini(i + 1, curve.size() - 1)] - curve[maxi(0, i - 1)]).normalized()
		var up: Vector3 = (curve[i] - SKULL).slide(t).normalized()
		var side := t.cross(up)
		var k := sin(lerpf(.35, PI - .04, i / float(curve.size() - 1)))
		var row := PackedVector3Array()
		for a in 10: row.append(curve[i] + side * cos(a * TAU / 10) * width * k + up * sin(a * TAU / 10) * thick * k)
		out.append(row)
	sheet(out, look.hair.lightened(tint), PLAIN, true)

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
		sheet(out, look.hair.darkened(.18 if inner else 0.0), PLAIN, false, 0.0 if inner else .05)

const SHORT := [[0, 1.672], [38, 1.664], [58, 1.61], [72, 1.545], [84, 1.538], [100, 1.57], [122, 1.5], [180, 1.463]]
const LADY := [[0, 1.678], [35, 1.66], [62, 1.59], [80, 1.545], [110, 1.52], [180, 1.47]]

func hairdo() -> void:
	var style: String = look.style
	var hat: bool = look.hat != ""
	if hat and not look.woman and style != "秃顶": style = "平头"
	var bits := RandomNumberGenerator.new()
	bits.seed = look.seed
	match style:
		"平头": cap_hair(SHORT, .007, .006, .001, 40)
		"寸头": cap_hair(SHORT, .012, .02, .0015, 40)
		"偏分":
			cap_hair(SHORT, .014, .022, .003, 19, .006)
			for i in 6: lock([scalp(-38 + i * 3, 1.735 - i * .004, .03), scalp(-14 + i * 11, 1.722 - i * .007, .038), scalp(14 + i * 9, 1.682 - i * .011, .02)], .021, .014, .03 * (i % 2))
		"背头":
			cap_hair(SHORT, .014, .02, .0035, 26)
			for i in 7: lock([scalp((i - 3) * 13, 1.672, .006), scalp((i - 3) * 14, 1.715, .034), scalp((i - 3) * 22, 1.756, .036)], .018, .012, .03 * (i % 2))
		"碎发":
			cap_hair(SHORT, .016, .026, .005, 17)
			for i in 11:
				var d := (i - 5) * 13.0
				lock([scalp(d * .6, 1.75, .028), scalp(d + 5, 1.708, .034), scalp(d + bits.randf_range(-6, 9), 1.642 + absf(d) * .0002 + bits.randf_range(-.006, .012), .012)], .02, .013, .035 * (i % 3))
		"秃顶": cap_hair([[0, 1.752], [45, 1.742], [70, 1.62], [80, 1.548], [100, 1.57], [122, 1.5], [180, 1.466]], .009, 0, .002, 26)
		"短发":
			cap_hair(LADY, .02, .02, .003, 17)
			for i in 6: lock([scalp(32 - i * 3, 1.738, .03), scalp(10 - i * 11, 1.713, .036), scalp(-8 - i * 12, 1.65 - i * .013, .017)], .02, .012, .03 * (i % 2))
			for side in [-1, 1]:
				for i in 3: lock([scalp(side * (62 + i * 11), 1.66, .022), scalp(side * (72 + i * 11), 1.58, .024), scalp(side * (70 + i * 12), 1.505, .014)], .018, .011, .03 * (i % 2))
		"波波头":
			cap_hair(LADY, .02, .016, .002, 17)
			curtain([[1.408, .13, .115, .018], [1.43, .152, .137, .012], [1.5, .168, .16, 0], [1.6, .17, .17, -.006], [1.66, .158, .158, -.008]], 62, .003)
			_bangs(1.622)
		"长直发":
			cap_hair(LADY, .02, .016, .002, 17)
			curtain([[1.17, .1, .045, .135], [1.24, .125, .06, .122], [1.35, .14, .085, .085], [1.45, .15, .125, .035], [1.55, .164, .16, 0], [1.66, .158, .158, -.008]], 72, .003)
			_part()
		"卷发":
			cap_hair(LADY, .026, .024, .004, 13)
			for i in 75:
				var d := 60 + (i % 15) * 17.0 + (i / 15) * 7
				var y := 1.41 + (i / 15) * .046 + .01 * sin(i * 2.0)
				ell(scalp(d, maxf(y, 1.5), .028) + Vector3.UP * minf(0, y - 1.5), Vector3(.03, .031, .03), 12, 8, PLAIN, look.hair.lightened(.03 * (i % 3)), .1)
			for i in 34: ell(scalp(-95 + fmod(i * 11.5, 190), 1.675 + .035 * (i / 17) + .008 * sin(i * 1.7), .024), Vector3(.029, .028, .024), 12, 8, PLAIN, look.hair.lightened(.03 * (i % 3)), .1)
		"大波浪":
			cap_hair(LADY, .024, .024, .003, 15)
			curtain([[1.14, .11, .055, .13], [1.2, .15, .075, .118], [1.29, .148, .085, .095], [1.38, .172, .12, .05], [1.47, .164, .145, .02], [1.56, .176, .17, 0], [1.66, .162, .162, -.008]], 66, .009, 11)
			_part()
		"马尾":
			cap_hair(LADY, .015, .014, .003, 24)
			_part()
			var tie := scalp(180, 1.64, .04)
			ell(tie, Vector3(.027, .027, .02), 12, 8, CLOTH, look.accent)
			for i in 5: lock([tie, tie + Vector3((i - 2) * .02, .012, .055), tie + Vector3((i - 2) * .026, -.12, .075), tie + Vector3((i - 2) * .012, -.27, .035)], .026, .024, .03 * (i % 2))
		"丸子头":
			cap_hair(LADY, .014, .013, .003, 24)
			_part()
			ell(scalp(180, 1.66, .045), Vector3(.056, .052, .048), 16, 10, PLAIN, look.hair.lightened(.03), .07)
			tube(scalp(180, 1.655, .004), scalp(180, 1.66, .03), .042, .04, 14, CLOTH, look.accent)
		"低髻":
			cap_hair([[0, 1.682], [35, 1.664], [62, 1.592], [80, 1.55], [110, 1.52], [180, 1.462]], .013, .014, .003, 24)
			_part()
			ell(Vector3(0, 1.478, .137), Vector3(.054, .045, .036), 16, 10, PLAIN, look.hair.lightened(.02), .07)
			seam([Vector3(-.045, 1.487, .158), Vector3(0, 1.482, .177), Vector3(.045, 1.487, .158)], .006, look.accent, GLOSS)
		"麻花辫":
			cap_hair(LADY, .015, .014, .003, 24)
			_part()
			for i in 9:
				var u := i / 8.0
				ell(Vector3(.09 + .035 * sin(u * 2.4), 1.455 - u * .29, lerpf(.06, -.13, smoothstep(0, .55, u))) + Vector3(.008 * (i % 2 * 2 - 1), 0, 0), Vector3(.026, .023, .024) * (1 - u * .25), 10, 7, PLAIN, look.hair.lightened(.04 * (i % 2)))
			ell(Vector3(.113, 1.14, -.135), Vector3(.017, .012, .017), 10, 6, CLOTH, look.accent)
			ell(Vector3(.113, 1.112, -.135), Vector3(.015, .026, .015), 10, 6, PLAIN, look.hair)
	if look.woman and "发卡" in look.gear and not hat:  # 爱花草的人头上别一朵小花
		var at := scalp(-56, 1.655, .036)
		for i in 5: ell(at + Vector3(-.004, .013 * sin(i * TAU / 5), .013 * cos(i * TAU / 5)), Vector3(.007, .011, .011), 8, 5, PLAIN, look.accent.lightened(.2))
		ell(at + Vector3(-.009, 0, 0), Vector3(.006, .007, .007), 8, 5, PLAIN, GOLD)

func _bangs(low: float) -> void:
	if covered(): return
	for i in 9:
		var d := (i - 4) * 13.0
		lock([scalp(d * .5, 1.745, .026), scalp(d * .9, 1.705, .032), scalp(d, low + absf(d) * .0002, .012)], .022, .01, .025 * (i % 2))

## 从头顶分开，梳到两边耳后
func _part() -> void:
	if covered(): return
	for side in [-1, 1]:
		for i in 5: lock([scalp(-12 + side * 3, 1.748 - i * .012, .02), scalp(-12 + side * (30 + i * 7), 1.725 - i * .015, .03), scalp(side * (56 + i * 6), 1.655 - i * .008, .024), scalp(side * (80 + i * 4), 1.575 - i * .004, .018)], .02, .01, .025 * (i % 2))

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

func collar(c: Color, tip := .05, off := .012, open := .012) -> void:
	for side in [-1, 1]:
		var rows := []
		for j in 6:
			var h := j / 5.0
			var line := PackedVector3Array()
			for i in 15:
				var u := i / 14.0
				var near := 1 - (u if side > 0 else 1 - u)  # 1 在前面
				var k := smoothstep(.6, 1.0, near)
				var phi: float = lerpf(open / .06, PI, u) if side > 0 else lerpf(PI, TAU - open / .06, u)
				var low := 1.364 - tip * k - .004 * near
				line.append(spot(trunk, phi + side * .22 * k * (1 - h), lerpf(low, 1.404 - .012 * near, h), lerpf(off + .002, .007, h) + (.005 if off > .01 else .001) * sin(h * PI)))
			rows.append(line)
		sheet(rows, c, CLOTH)

## 圆领、毛衣领口的一圈
func neckline(c: Color, y := 1.372, thick := .009) -> void:
	var ring := []
	for i in 33: ring.append(spot(trunk, PI + i * TAU / 32, y - .014 * maxf(0, -cos(i * TAU / 32)), .004))
	seam(ring, thick, c, CLOTH)

func necktie(c: Color, low := .98) -> void:
	tag(0, 1.352, .034, .032, .02, c.darkened(.12))
	panel(low, 1.34, func(y): return .013 + .015 * smoothstep(1.32, low + .05, y) - .026 * smoothstep(low + .035, low, y), .015, c)
	for i in 5: seam([front(-.02, 1.03 + i * .055, .018), front(.018, 1.055 + i * .055, .018)], .0025, c.lightened(.35))

## 敞开的外套：领口往下到 stop 是翻领
func open_coat(c: Color, y0: float, stop: float, lapel: float, wide := .02, mat := CLOTH) -> void:
	var gap := func(y): return maxf(wide * smoothstep(1.0, .8, y), lerpf(.004, .062, smoothstep(stop, 1.36, y)))
	shell(trunk, y0, 1.385, .016, c, mat, gap)
	for side in [-1, 1]:
		var rows := []
		for y in steps(stop, 1.375, .02):
			var g: float = gap.call(y)
			var u := smoothstep(stop, 1.3, y) * smoothstep(1.42, 1.33, y)
			var a := front(side * g, y, .021)
			var b := front(side * (g + lapel * u + .003), y, .026)
			rows.append(PackedVector3Array([a, a.lerp(b, .5), b]) if side > 0 else PackedVector3Array([b, a.lerp(b, .5), a]))
		sheet(rows, c.lightened(.06), mat)
		seam([front(side * (gap.call(1.3) + lapel * .55), 1.3, .028), front(side * (gap.call(1.315) + lapel + .006), 1.315, .028)], .003, c.darkened(.3))
	collar(c.lightened(.04), .0, .03, .05)

func hem(y: float, off: float, c: Color, h := .022) -> void: shell(trunk, y, y + h, off, c, CLOTH)

func shirt(c: Color, y0 := .93, placket := true) -> void:
	shell(trunk, y0, 1.39, .006, c, CLOTH)
	collar(c.lightened(.05), .05, .006 if look.top == "西装" else .012)
	if placket:
		panel(y0, 1.36, func(_y): return .013, .009, c.lightened(.04))
		buttons(y0 + .04, 1.33, 6, .011, c.darkened(.45) if c.v > .6 else WHITE)

func belt(c := BLACK) -> void:
	shell(trunk, .915, .943, .011, c, GLOSS)
	tag(0, .929, .042, .032, .016, STEEL if look.wealth < 2 else GOLD, GLOSS)

func garment() -> void:
	var c: Color = look.color
	var inner: Color = look.inner
	var pants: Color = look.pants
	var dark := c.darkened(.22)
	shell(trunk, .7, .945, .002, pants, CLOTH)
	loft([[1.3, .06, .06, 0], [1.36, .06, .06, 0], [1.425, .052 if look.woman else .061, .055 if look.woman else .062, 0]], look.skin, PLAIN, 16, .03)
	match look.top:
		"衬衫", "短袖衬衫":
			shirt(c)
			belt(Color("4a2f24") if look.wealth else BLACK)
			tag(-.095, 1.19, .07, .075, .01, c.lightened(.06))
			seam([front(-.13, 1.222, .013), front(-.06, 1.222, .013)], .002, dark)
		"制服":
			shirt(c)
			belt()
			for side in [-1, 1]:
				pocket(side * .1, 1.18, .072, .072, .01, c)
				box(side * .175 - .035, 1.332, -.028, side * .175 + .035, 1.346, .028, CLOTH, look.trim)
				for k in 2: box(side * .16 + side * k * .02 - .004, 1.345, -.024, side * .16 + side * k * .02 + .004, 1.35, .024, GLOSS, GOLD if look.job == "警察" else STEEL)
			tag(.1, 1.245, .05, .015, .014, STEEL, GLOSS)
			tag(-.1, 1.245, .055, .014, .014, look.trim)
		"夹克", "工装", "皮夹克":
			var mat := GLOSS if look.top == "皮夹克" else CLOTH
			shell(trunk, .93, 1.385, .005, inner, CLOTH)
			if look.top == "工装": collar(inner.lightened(.05), .03, .006)
			else: neckline(inner.darkened(.12), 1.378, .006)
			open_coat(c, .8, 1.24, .034, .004, mat)
			hem(.79, .021, dark, .04)
			seam([front(0, .8, .026), front(0, .95, .025), front(0, 1.1, .025), front(0, 1.235, .025)], .0045, STEEL, GLOSS)
			if look.top == "工装":
				for side in [-1, 1]:
					pocket(side * .11, 1.17, .08, .082, .018, c)
					pocket(side * .11, .91, .1, .1, .018, c)
			else:
				for side in [-1, 1]:
					seam([front(side * .085, .87, .022), front(side * .135, .97, .02)], .006, dark, mat)
					seam([front(side * .02, 1.215, .02), front(side * .12, 1.225, .019), front(side * .18, 1.21, .019)], .003, dark, mat)
			tag(0, 1.21, .3, .008, .019, dark, CLOTH, true)
		"西装":
			shirt(inner, .93)
			belt()
			open_coat(c, .75, 1.07, .042, .035)
			buttons(1.0, 1.055, 2, .023, c.darkened(.4), .012)
			for side in [-1, 1]:
				tag(side * .115, .905, .1, .035, .021, c.lightened(.05))
			tag(-.105, 1.2, .065, .013, .02, c.lightened(.08))
			if look.temper == 3: tag(-.105, 1.214, .045, .022, .021, WHITE)
		"圆领":
			shell(trunk, .82, 1.385, .009, c, CLOTH)
			hem(.812, .012, dark)
			neckline(dark)
		"毛衣":
			shell(trunk, .84, 1.385, .013, c, CLOTH)
			hem(.822, .017, dark, .04)
			neckline(dark, 1.374, .013)
			for x in [-.1, -.035, .035, .1]:  # 麻花针
				for i in 13: ell(front(x + .007 * (i % 2 * 2 - 1), .885 + i * .031, .013), Vector3(.012, .02, .006), 8, 5, CLOTH, c.lightened(.07))
		"开衫":
			shell(trunk, .84, 1.385, .006, inner, CLOTH)
			hem(.832, .009, inner.darkened(.12))
			neckline(inner.darkened(.12))
			var gap := func(y): return .02 + .034 * smoothstep(1.02, 1.34, y) + .03 * smoothstep(.98, .78, y)
			shell(trunk, .77, 1.38, .016, c, CLOTH, gap)
			for side in [-1, 1]:
				var edge := []
				for y in steps(.77, 1.36, .035): edge.append(front(side * (gap.call(y) + .004), y, .019))
				seam(edge, .008, dark, CLOTH)
				tag(side * .115, .87, .08, .075, .02, c.lightened(.06))
			buttons(.93, 1.1, 3, .024, WHITE, .035)
		"翻领衫":
			shell(trunk, .83, 1.385, .009, c, CLOTH)
			hem(.822, .012, dark)
			collar(look.trim, .034, .016)
			panel(1.24, 1.36, func(_y): return .014, .013, look.trim)
			buttons(1.26, 1.33, 3, .016, WHITE)
			tag(-.1, 1.21, .036, .026, .013, look.trim)
		"卫衣":
			shell(trunk, .84, 1.385, .015, c, CLOTH)
			hem(.82, .02, dark, .04)
			panel(.865, .99, func(y): return .115 - .04 * smoothstep(.9, .99, y), .02, c.darkened(.09))
			for side in [-1, 1]:
				seam([front(side * .04, 1.352, .024), front(side * .043, 1.29, .021), front(side * .038, 1.215, .02)], .0042, WHITE, CLOTH)
			form([[1.33, .11, .1, .03], [1.36, .135, .12, .04], [1.4, .125, .115, .045], [1.41, .085, .075, .03]], dark, 24)
		"大褂":
			shell(trunk, .9, 1.385, .006, inner, CLOTH)
			collar(inner.lightened(.06), .036, .006)
			var tails := [[.5, .235, .19, 0], [.62, .222, .175, 0], [.76, .205, .15, 0], [.86, .198 * look.build, .14 * look.build + look.belly * .5, -look.belly * .5]]
			shell(tails, .5, .86, .002, c, CLOTH, func(y): return .012 + .05 * smoothstep(.8, .5, y))
			open_coat(c, .84, 1.13, .04, .008)
			buttons(.88, 1.1, 4, .022, c.darkened(.25), .016)
			for side in [-1, 1]: pocket(side * .12, .885, .095, .1, .02, c)
			pocket(-.1, 1.17, .066, .066, .02, c)
			seam([front(-.115, 1.17, .028), front(-.115, 1.225, .028)], .004, Color("2c4f9a"), GLOSS)
			seam([front(-.1, 1.17, .028), front(-.1, 1.22, .028)], .004, Color("b83a34"), GLOSS)
		"刷手服":
			shell(trunk, .79, 1.375, .012, c, CLOTH)
			hem(.782, .015, dark)
			panel(1.26, 1.385, func(y): return .004 + .046 * smoothstep(1.26, 1.37, y), .0135, look.skin, PLAIN)
			for side in [-1, 1]:
				seam([front(0, 1.255, .015), front(side * .028, 1.31, .015), front(side * .05, 1.37, .014), spot(trunk, side * 1.6, 1.392, .012)], .007, look.trim, CLOTH)
				pocket(side * .1, .87, .085, .085, .014, c)
			pocket(-.095, 1.17, .064, .064, .013, c)
		"棉马甲":
			shell(trunk, .84, 1.385, .008, inner, CLOTH)
			collar(inner.darkened(.1), .02, .016)
			var puff := trunk.duplicate(true)
			shell(puff, .8, 1.33, .022, c, CLOTH, func(_y): return .012)
			for i in 6:
				var ring := []
				for k in 25: ring.append(spot(puff, lerpf(.08, TAU - .08, k / 24.0), .835 + i * .092, .022))
				seam(ring, .008, c.darkened(.1), CLOTH)
			for side in [-1, 1]: tag(side * .115, .91, .07, .07, .029, c.lightened(.06))
		"棉袄":  # 对襟盘扣
			shell(trunk, .78, 1.385, .018, c, CLOTH)
			hem(.77, .023, dark)
			form([[1.36, .1, .09, 0], [1.375, .085, .083, 0], [1.415, .073, .074, 0], [1.42, .06, .06, 0]], dark, 20)
			seam([front(0, .79, .02), front(0, 1.0, .02), front(0, 1.2, .02), front(0, 1.35, .02)], .004, dark)
			for i in 5:
				var y := .86 + i * .11
				seam([front(-.045, y, .021), front(.045, y, .021)], .0045, look.trim, CLOTH)
				ell(front(0, y, .024), Vector3(.009, .009, .007), 8, 5, CLOTH, look.trim)
		"连衣裙":
			shell(trunk, .72, 1.36, .008, c, CLOTH)
			panel(1.28, 1.385, func(y): return .02 + .04 * smoothstep(1.28, 1.37, y), .0095, look.skin, PLAIN)
			for side in [-1, 1]: seam([front(0, 1.275, .012), front(side * .024, 1.285, .012), front(side * .055, 1.345, .011), spot(trunk, side * 1.6, 1.38, .01)], .006, look.trim, CLOTH)
			shell(trunk, .955, .985, .013, look.trim, CLOTH)
			ell(front(-.08, .968, .016), Vector3(.028, .018, .01), 10, 6, CLOTH, look.trim.darkened(.1))
			if look.temper == 0:
				for i in 34: ell(spot(trunk, i * 2.4, .76 + fmod(i * .137, .5), .009), Vector3(.009, .009, .004), 7, 4, CLOTH, look.trim.lightened(.2))
	for g in look.gear: _wear(g)
	if look.wealth == 0 and look.top in ["工装", "夹克", "圆领"]:  # 补过的衣裳
		tag(.12, .985, .055, .05, .022, c.lerp(Color("8a8577"), .4))
		for i in 4: seam([front(.092, .97 + i * .011, .025), front(.099, .97 + i * .011, .025)], .0015, WHITE)

func _wear(g: String) -> void:
	var t: Color = look.trim
	match g:
		"围裙", "皮围裙":
			var mat := GLOSS if g == "皮围裙" else CLOTH
			panel(1.02, 1.27, func(y): return .115 - .035 * smoothstep(1.1, 1.27, y), .028, t, mat)
			var skirt := [[.52, .2, .165, -.02], [.7, .2, .15, -.01], [.86, .2, .14 + look.belly, -.005], [1.03, .195, .128 + look.belly, -.002]]
			panel(.52, 1.03, func(_y): return .155, .012, t, mat, false, skirt)
			for side in [-1, 1]:
				seam([front(side * .075, 1.262, .03), front(side * .072, 1.33, .026), spot(trunk, side * 1.5, 1.385, .02), spot(trunk, PI, 1.39, .02)], .008, t.darkened(.2), CLOTH)
			var tie := []
			for i in 15: tie.append(spot(trunk, lerpf(.95, TAU - .95, i / 14.0), 1.0, .025))
			seam(tie, .008, t.darkened(.2), CLOTH)
			for side in [-1, 1]: ell(spot(trunk, PI + side * .16, .995, .03), Vector3(.03, .018, .012), 10, 6, CLOTH, t.darkened(.2))
			tag(0, .845, .17, .1, .017, t.darkened(.1), mat, false, skirt)
		"反光背心":
			shell(trunk, .82, 1.36, .027, t, CLOTH, func(y): return .006 + .06 * smoothstep(1.12, 1.35, y))
			for y in [.9, 1.05]:
				shell(trunk, y, y + .042, .03, Color("dfe4e2"), GLOSS, func(_y): return .008)
			for side in [-1, 1]:
				for back in [false, true]: strap(side * .115, .03, 1.09, 1.33, .03, Color("dfe4e2"), GLOSS, back)
		"工牌":
			for side in [-1, 1]: seam([spot(trunk, side * 1.4, 1.378, .02), front(side * .07, 1.29, .032), front(side * .03, 1.18, .032), front(0, 1.12, .032)], .004, look.accent, CLOTH)
			tag(0, 1.075, .062, .085, .034, WHITE, GLOSS)
			tag(-.012, 1.085, .026, .034, .037, look.accent.lightened(.3))
			tag(0, 1.05, .046, .006, .037, INK)
		"胸牌":
			tag(.095, 1.225, .062, .024, .03, GOLD if look.wealth else WHITE, GLOSS)
			tag(.095, 1.225, .044, .006, .033, INK)
		"听诊器":
			for side in [-1, 1]: seam([spot(trunk, side * 2.4, 1.392, .024), spot(trunk, side * 1.5, 1.382, .026), front(side * .075, 1.29, .034), front(side * .04, 1.17, .034), front(0, 1.12, .034)], .0055, Color("2d3d52"), GLOSS)
			seam([front(0, 1.12, .034), front(.03, 1.05, .034), front(.07, 1.02, .034)], .0055, Color("2d3d52"), GLOSS)
			ell(front(.078, 1.012, .036), Vector3(.02, .02, .008), 14, 6, CHROME, STEEL)
		"领带": necktie(look.trim if look.top == "制服" else look.accent)
		"领结":
			for side in [-1, 1]: ell(front(side * .022, 1.355, .024), Vector3(.02, .014, .009), 10, 6, CLOTH, look.accent)
			ell(front(0, 1.355, .028), Vector3(.008, .009, .008), 8, 5, CLOTH, look.accent.darkened(.2))
		"丝巾":
			var ring := []
			for i in 21: ring.append(spot(trunk, PI + i * TAU / 20, 1.388 + .012 * cos(i * TAU / 20), .012))
			seam(ring, .014, look.accent, CLOTH)
			for side in [-1, 1]: lock_cloth([front(0, 1.365, .024), front(side * .035, 1.325, .032), front(side * .05, 1.28, .03)], look.accent.lightened(.08))
			ell(front(0, 1.368, .026), Vector3(.017, .016, .013), 10, 6, CLOTH, look.accent.darkened(.12))
		"毛巾":
			for side in [-1, 1]:
				strap(side * .088, .05, 1.1, 1.345, .034, WHITE)
				for k in 2: strap(side * .088, .051, 1.115 + k * .022, 1.123 + k * .022, .0355, Color("5a8fc0"))
			shell(trunk, 1.335, 1.4, .03, WHITE, CLOTH, func(_y): return .066)
		"软尺":
			for side in [-1, 1]:
				seam([spot(trunk, PI, 1.392, .02), spot(trunk, side * 1.6, 1.38, .026), front(side * .078, 1.28, .034), front(side * .075, 1.15, .032), front(side * .08, 1.02 + side * .04, .032)], .0065, Color("efcf45"), GLOSS)
		"腰包":
			shell(trunk, .9, .925, .026, BLACK, CLOTH)
			ell(front(.03, .895, .045), Vector3(.095, .052, .036), 16, 9, CLOTH, look.accent.darkened(.45))
			seam([front(-.05, .915, .074), front(.03, .92, .083), front(.11, .915, .07)], .003, STEEL, GLOSS)
		"工具腰带":
			shell(trunk, .895, .93, .026, Color("6d4a2c"), GLOSS)
			for side in [-1, 1]: ell(spot(trunk, side * 1.15, .865, .035), Vector3(.034, .06, .045), 12, 8, GLOSS, Color("7d5836"))
			tube(spot(trunk, 1.15, .88, .045), spot(trunk, 1.15, .98, .045), .011, .011, 8, GLOSS, Color("d84a2c"), true)
			tube(spot(trunk, 1.4, .88, .045), spot(trunk, 1.4, .965, .045), .008, .008, 8, METAL, STEEL, true)
			tube(spot(trunk, -1.15, .88, .045), spot(trunk, -1.15, .975, .045), .01, .01, 8, GLOSS, Color("e8b52c"), true)
		"对讲机":
			var at := front(-.13, 1.17, .034)
			box(at.x - .018, at.y - .04, at.z - .012, at.x + .018, at.y + .035, at.z + .012, GLOSS, BLACK)
			tube(at + Vector3(.01, .035, 0), at + Vector3(.01, .085, 0), .004, .003, 6, GLOSS, BLACK, true)
		"钥匙":
			ell(spot(trunk, -.95, .915, .024), Vector3(.012, .012, .006), 10, 5, CHROME, STEEL)
			for i in 4: tube(spot(trunk, -.95, .91, .028), spot(trunk, -1.0 + i * .05, .855, .03), .003, .005, 5, GLOSS, GOLD if i % 2 else STEEL, true)
		"梳剪":
			box(-.115, .86, -.205, -.095, .955, -.195, GLOSS, BLACK)
			for side in [-1, 1]:
				tube(Vector3(-.065, .87, -.2), Vector3(-.065 + side * .012, .95, -.2), .003, .003, 5, CHROME, STEEL)
				ell(Vector3(-.065 + side * .014, .962, -.2), Vector3(.009, .012, .004), 10, 5, GLOSS, Color("c23a30"))
		"金链":
			for i in 19:
				var x := (i - 9) * .0085
				ell(front(x, 1.27 + x * x * 13, .024), Vector3(.0075, .0075, .006), 8, 5, METAL, GOLD)
		"项链":
			for i in 21:
				var x := (i - 10) * .0062
				ell(front(x, 1.318 + x * x * 13, .014), Vector3.ONE * .0048, 8, 5, GLOSS, Color("f3ead8") if look.wealth == 2 else STEEL)
		"胸花":
			for i in 6: ell(front(-.115 + .011 * cos(i * TAU / 6), 1.245 + .011 * sin(i * TAU / 6), .03), Vector3(.009, .009, .006), 8, 5, CLOTH, look.accent.lightened(.15))
			ell(front(-.115, 1.245, .036), Vector3(.006, .006, .005), 8, 5, CLOTH, GOLD)
		"钢笔":
			for k in 2: seam([front(-.115 + k * .016, 1.185, .026), front(-.115 + k * .016, 1.235, .026)], .0038, [Color("1d2d55"), GOLD][k], GLOSS)
		"老花镜":  # 挂在胸口
			for side in [-1, 1]: seam([front(side * .062, 1.35, .02), front(side * .04, 1.22, .024)], .0022, GOLD, GLOSS)
			for side in [-1, 1]:
				var rim := []
				for i in 13: rim.append(front(side * .03 + .022 * cos(i * TAU / 12), 1.195 + .017 * sin(i * TAU / 12), .028))
				seam(rim, .0025, GOLD, GLOSS)
		"围巾":
			loft([[1.335, .13, .12, 0], [1.36, .128, .12, 0], [1.39, .105, .105, 0], [1.415, .072, .074, 0]], look.accent, CLOTH, 24, .012)
			panel(1.08, 1.35, func(_y): return .036, .032, look.accent.darkened(.08))
			for i in 7: tube(front((i - 3) * .011, 1.085, .034), front((i - 3) * .011, 1.05, .036), .004, .003, 5, CLOTH, look.accent)

# ───────── 胳膊、腿、鞋 ─────────

func _unit(rows: Array, w: float) -> Array: return rows.map(func(r): return [r[0], r[1] / w, r[1] / w, 0])

## 半截或整截袖子。局部 Y 正方向指向手腕
func arm(lower: bool) -> void:
	var c: Color = look.sleeve
	var b: float = look.build * (.88 if look.woman else 1.0)
	var fat := func(rows: Array) -> Array: return rows.map(func(r): return [r[0], r[1] * b])
	var w := LOWER if lower else UPPER
	if not lower:
		var bare: bool = look.sleeves == "短"
		if bare: loft(_unit(fat.call([[0, .054], [.2, .053], [.3775, .049], [.45, .042], [.5, .022], [.51, .001]]), w), look.skin, PLAIN, 18, .05)
		loft(_unit(fat.call([[-.49, .001], [-.482, .024], [-.45, .044], [-.3775, .06], [-.2, .064], [.05, .064], [.16, .066]] if bare else
			[[-.49, .001], [-.482, .024], [-.45, .044], [-.3775, .06], [-.2, .062], [.1, .06], [.3775, .055], [.46, .046], [.51, .024], [.52, .001]]), w), c, CLOTH, 20, .04)
		if bare: loft(_unit(fat.call([[.13, .067], [.17, .068]]), w), c.darkened(.2), CLOTH, 20, .02)
		if "红袖章" in look.gear:
			loft(_unit([[-.18, .074 * b], [.14, .07 * b]], w), Color("cc2f28"), CLOTH, 20, .08)
			for y in [-.18, .12]: loft(_unit([[y, .076 * b], [y + .03, .076 * b]], w), GOLD, CLOTH, 20, .03)
		return
	loft(_unit(fat.call([[-.52, .001], [-.51, .022], [-.45, .042], [-.36, .05], [-.1, .048], [.2, .04], [.42, .034], [.5, .033]]), w), look.skin, PLAIN, 18, .05)
	if look.sleeves == "长":
		loft(_unit(fat.call([[-.525, .001], [-.515, .025], [-.46, .047], [-.36, .055], [-.1, .054], [.2, .048], [.4, .045]]), w), c, CLOTH, 20, .04)
		loft(_unit(fat.call([[.29, .049], [.4, .047]]), w), look.cuff, CLOTH, 20, .05)
		if "袖套" in look.gear:
			loft(_unit(fat.call([[-.42, .054], [-.38, .063], [-.1, .064], [.25, .058], [.36, .051]]), w), look.trim.darkened(.1), CLOTH, 20, .04)
			for y in [-.43, .34]: loft(_unit(fat.call([[y, .056], [y + .035, .056]]), w), look.trim.darkened(.35), CLOTH, 20, .03)
	elif look.sleeves == "挽":
		loft(_unit(fat.call([[-.525, .001], [-.515, .025], [-.46, .048], [-.36, .056], [-.2, .056]]), w), c, CLOTH, 20, .04)
		loft(_unit(fat.call([[-.23, .059], [-.17, .061], [-.12, .059]]), w), look.cuff, CLOTH, 20, .03)

func palm(side: int) -> void:
	push(Transform3D(Basis.from_scale(Vector3.ONE * (.82 if look.woman else .94)), Vector3(0, .004, 0)))
	hand(side, look.skin if not "手套" in look.gear else Color("d8d2c0"))
	pop()
	if side < 0 and "手表" in look.gear:
		tube(Vector3(0, .042, 0), Vector3(0, .062, 0), .038, .04, 16, GLOSS, Color("4a3426") if look.wealth < 2 else GOLD)
		tube(Vector3(-.036, .052, 0), Vector3(-.044, .052, 0), .015, .014, 14, GLOSS, GOLD if look.wealth == 2 else STEEL, true)
		tube(Vector3(-.0445, .052, 0), Vector3(-.0452, .052, 0), .011, .011, 14, GLOSS, WHITE, true)
	if side > 0 and "手镯" in look.gear:
		tube(Vector3(0, .046, 0), Vector3(0, .056, 0), .039, .04, 18, GLOSS, Color("6fae86") if look.wealth < 2 else GOLD)

func thigh() -> void:
	var b: float = lerpf(1, look.build, .7)
	var c: Color = look.pants
	var hip: float = at_y(trunk, .82).x - .109  # 大腿根不能比胯还宽，不然会戳出衣摆
	if look.legs == "裙":
		c = look.skin.lerp(Color("5a4742"), .28)  # 丝袜
		loft([[-.46, .03, .034, 0], [-.42, .05, .053, 0], [-.3, .062, .066, 0], [.02, minf(.078, hip), .085, 0]], c, PLAIN, 18, .05)
		return
	loft([[-.468, .012, .014, 0], [-.45, .044 * b, .048 * b, 0], [-.4, .062 * b, .066 * b, 0], [-.3, .068 * b, .074 * b, 0], [-.12, minf(.089 * b, hip + .006), .096 * b, 0], [0, hip, .108 * b, 0], [.07, hip * .75, .09 * b, 0]], c, CLOTH, 22, .03)
	if look.knees != "":
		var leg := [[-.45, .06 * b, .066 * b, 0], [-.3, .069 * b, .075 * b, 0], [-.2, .076 * b, .084 * b, 0]]
		tag(0, -.345, .072, .09, .005, c.lerp(Color("9a927e"), .45) if look.knees == "补丁" else BLACK, CLOTH if look.knees == "补丁" else GLOSS, false, leg)

## 站着时裙子是整幅的，挂在身上；蹲下时换成跟着两条大腿走的两片
func skirt(split: bool) -> void:
	var c: Color = look.skirt
	var rows := [[-.37, .09, .1, 0], [-.3, .093, .104, 0], [-.12, .1, .114, 0], [.03, .095, .12, 0]]
	if not split:
		var hip := at_y(trunk, .8)
		rows = [[.44, hip.x * 1.2, hip.y * 1.36, 0], [.56, hip.x * 1.13, hip.y * 1.24, 0], [.7, hip.x * 1.05, hip.y * 1.1, 0]]
		for y in [.8, .88, .96]:
			var q := at_y(trunk, y)
			rows.append([y, q.x + .005, q.y + .005, q.z])
	var out := []
	for y in steps(rows[0][0], rows[-1][0], .03):
		var line := PackedVector3Array()
		for i in 60: line.append(spot(rows, i * TAU / 60, y, 0.0 if split else .006 * sin(i * TAU / 60 * 15) * smoothstep(.74, .46, y)))
		out.append(line)
	sheet(out, c, CLOTH, true)
	shell(rows, rows[0][0], rows[0][0] + .02, .002 if split else .008, c.darkened(.18), CLOTH)

func calf() -> void:
	var c: Color = look.pants
	if look.legs == "裙":
		loft([[-.33, .036, .04, .002], [-.25, .04, .045, .006], [-.13, .053, .06, .012], [0, .051, .054, 0], [.05, .02, .02, 0]], look.skin.lerp(Color("5a4742"), .28), PLAIN, 18, .03)
		return
	var wide: float = {"直筒": .062, "收腿": .05, "阔腿": .086}[look.legs]
	loft([[-.335, wide, wide * 1.12, -.004], [-.29, wide, wide * 1.1, 0], [-.14, lerpf(.062, wide, .5), .072, .004], [-.03, .062, .068, 0], [.02, .058, .062, 0], [.06, .014, .016, 0]], c, CLOTH, 22, .025)
	if look.legs == "收腿": loft([[-.325, .052, .058, 0], [-.29, .053, .059, 0]], c.darkened(.2), CLOTH, 20, .02)
	elif look.wealth and look.top in ["西装", "衬衫", "制服"]: seam([Vector3(0, -.32, -wide * 1.12 - .004), Vector3(0, -.15, -.071), Vector3(0, 0, -.067)], .0025, c.lightened(.1))

func shoe() -> void:
	at(0, -.11, 0)
	var c: Color = look.shoe_color
	var foot := func(sole: Color, h: float, toe: float, mat: int, lace: bool) -> void:
		loft([[0, .04, .11, -.045], [.003, .05 * toe, .134, -.045], [h, .051 * toe, .136, -.045], [h + .003, .04, .1, -.045]], sole, GLOSS, 26, .006)
		loft([[h, .047 * toe, .13, -.045], [h + .02, .048 * toe, .13, -.045], [h + .042, .045, .112, -.03], [h + .062, .042, .08, -.002], [.105, .04, .056, .018], [.13, .042, .054, .018]], c, mat, 26, .012)
		if lace:
			for i in 4: seam([Vector3(-.018, .058 + i * .009, -.115 + i * .021), Vector3(0, .066 + i * .0095, -.114 + i * .021), Vector3(.018, .058 + i * .009, -.115 + i * .021)], .0032, WHITE if mat == CLOTH else c.darkened(.4))
	match look.shoes:
		"皮鞋":
			foot.call(BLACK, .018, .96, GLOSS, true)
			seam([Vector3(-.043, .045, -.09), Vector3(0, .058, -.118), Vector3(.043, .045, -.09)], .0025, c.darkened(.35))
		"运动鞋":
			foot.call(WHITE, .026, 1.06, CLOTH, true)
			for side in [-1, 1]: seam([Vector3(side * .046, .04, -.05), Vector3(side * .045, .062, -.01), Vector3(side * .044, .045, .03)], .0045, look.accent)
		"胶鞋":  # 解放鞋
			foot.call(Color("3a3029"), .02, 1.05, CLOTH, true)
			loft([[.016, .054, .137, -.045], [.034, .054, .137, -.045]], Color("7c6a45"), GLOSS, 26, .01)
			ell(Vector3(0, .04, -.143), Vector3(.041, .022, .036), 14, 8, GLOSS, Color("6d5c3c"))
		"工靴":
			foot.call(Color("2c2724"), .03, 1.1, GLOSS, true)
			loft([[.085, .049, .062, .012], [.125, .05, .06, .014], [.15, .052, .062, .014]], c, GLOSS, 22, .012)
		"雨靴":
			foot.call(c.darkened(.35), .024, 1.1, GLOSS, false)
			loft([[.08, .049, .06, .012], [.13, .052, .06, .012], [.25, .068, .075, .008], [.262, .07, .078, .008]], c, GLOSS, 22, .02)
		"布鞋":
			loft([[0, .04, .11, -.045], [.003, .05, .134, -.045], [.016, .05, .135, -.045]], WHITE, CLOTH, 26, .006)
			loft([[.014, .047, .13, -.045], [.034, .046, .126, -.043], [.052, .04, .1, -.025], [.058, .036, .088, -.012]], c, CLOTH, 26, .01)
			loft([[.04, .036, .1, -.03], [.066, .036, .07, -.006], [.12, .037, .046, .012]], WHITE, CLOTH, 20, .015)
		"高跟鞋":
			tube(Vector3(0, 0, .062), Vector3(0, .05, .056), .011, .02, 10, GLOSS, c, true)
			loft([[0, .034, .06, -.112], [.012, .04, .072, -.108], [.03, .038, .098, -.06], [.052, .034, .105, -.03]], c, GLOSS, 24, .008)
			loft([[.03, .033, .09, -.04], [.065, .034, .07, -.012], [.12, .036, .042, .008]], look.skin.lerp(Color("5a4742"), .28) if look.legs == "裙" else look.skin, PLAIN, 20, .015)
		"拖鞋":
			loft([[0, .045, .12, -.045], [.004, .052, .138, -.045], [.024, .052, .138, -.045], [.027, .02, .05, -.045]], c.darkened(.2), CLOTH, 26, .008)
			loft([[.024, .046, .124, -.045], [.045, .043, .105, -.035], [.075, .036, .065, -.008], [.12, .036, .045, .008]], WHITE, CLOTH, 22, .015)
			ell(Vector3(0, .04, -.112), Vector3(.054, .035, .062), 16, 9, CLOTH, c)
	pop()

## 眼珠：在 旅人.gd 里按 .031 压扁，眨眼时再压成一条线
func eyeball() -> void:
	var k := 1.0 if look.woman else .88
	ell(Vector3.ZERO, Vector3(.0155 * k, .56 * k, .01), 14, 10, PLAIN, INK)
	ell(Vector3(0, -.12, -.0035), Vector3(.0115 * k, .37 * k, .0082), 12, 8, PLAIN, Color("7a4a36"))
	ell(Vector3(0, .02, -.0065), Vector3(.008, .29, .0065), 10, 6, PLAIN, INK)
	ell(Vector3(-.0042, .2, -.0118), Vector3(.0038, .12, .0028), 8, 5, PLAIN, Color.WHITE)
