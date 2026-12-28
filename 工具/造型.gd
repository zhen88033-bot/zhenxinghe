class_name Shaper
extends RefCounted
const Cover := preload("res://脚本/加载幕.gd")
## 造型工具：用几行代码造墙、坡屋顶、窗、门、家具和植物，材质和两个院子完全一致。
##
## 坐标：x 向东，y 向上，z 向南，单位是米。用法：
##     var s := Shaper.new()
##     s.wall_x(0, 4, 0, 0.26, 0, 2.5, [[1.5, 2.5, 0, 2.1]], Shaper.BRICK, Shaper.C.brick)  # 留一个门洞
##     s.gable(-0.3, 4.3, 0.5, 2.5, -2, 3.6, -4.5, 2.5, Shaper.C.tile)                       # 人字坡屋顶
##     add_child(s.build("小屋"))   # 得到带碰撞的 MeshInstance3D
## 名字带 solid 的、墙和屋顶自带碰撞；别的东西用 col() 自己加一个碰撞盒。

# 材质编号，与 着色器/材质.gdshaderinc 一致
enum {PLAIN, BRICK, PLASTER, TILE, EARTH, WOOD, PLANK, METAL, LEAF, PAVE, CERAMIC, GLOW, ATLAS, STRAW, WOOL, CONCRETE, SOIL, TERRAIN, CLOTH, CORRUGATED, FLAT_TILE,
	GLOSS, WALL_TILE, FLOOR_TILE, GREY_WOOD, PAINT, SCREEN, QUILT, QUARTZ, CHROME, PICTURE,  # 这一行是楼房里的；PICTURE 用 资源/贴图/家贴画.png
	SLAB, KERB, BLIND, LAWN, TRACK,  # 城里的步道砖、路缘石、盲道、球场草皮、塑胶跑道，画法在 着色器/地面.gdshaderinc
	YARD_BRICK, FACADE, BARK, END_GRAIN, SATIN_STEEL,  # 老家院砖、门脸、树皮、木材端面、拉丝钢
	BOARD, TERRAZZO, OLD_WALL, WAINSCOT, VENEER, RUG, FROST,  # 居民楼里的：拼装木地板、水磨石、楼道旧墙皮、墙裙漆（UV.y 是离地几成高）、门和柜子的木皮、地毯、透天光的毛玻璃
	CAR_PAINT, INDUSTRIAL_PAINT, INDUSTRIAL_POLYMER, INDUSTRIAL_STEEL, INDUSTRIAL_FLOOR, PAPER_KRAFT, INDUSTRIAL_EPOXY, INDUSTRIAL_PANEL, INDUSTRIAL_ASPHALT}  # 49–56：制造业专用；既有编号不变

const C := {
	brick = Color("aa705a"), brick2 = Color("9c6650"), white = Color("e4e0d6"), lime = Color("dcd6c6"), tile = Color("a05c47"), tile2 = Color("8a5846"),
	wood = Color("8a6440"), wood_dark = Color("5d4029"), wood_light = Color("b08a5c"), conc = Color("9c978c"), iron = Color("8e2a22"), steel = Color("9aa0a4"),
	blue = Color("2d5c96"), green = Color("3f7566"), straw = Color("c9a55c"), soil = Color("6b4c33"), black = Color("26221f"), alu = Color("c4c8ca"),
	leaf = Color("5f8a3a"), leaf_dark = Color("416b2c"), leaf_yellow = Color("8fa347"), corn = Color("6c9440"), red = Color("c22f20")}

## 贴画在 资源/贴图/贴画.png 里的位置（像素：x, y, 宽, 高）
const AT := {
	couplet_r = Rect2(0, 0, 96, 640), couplet_l = Rect2(100, 0, 96, 640), couplet_top = Rect2(200, 0, 420, 96), fu = Rect2(200, 100, 200, 200),
	calendar = Rect2(420, 100, 200, 260), picture = Rect2(640, 0, 300, 200), plaque = Rect2(640, 210, 380, 90), quilt = Rect2(0, 650, 370, 370),
	flower = Rect2(400, 400, 220, 220), couplet_r2 = Rect2(640, 330, 96, 640), couplet_l2 = Rect2(740, 330, 96, 640), quilt2 = Rect2(380, 650, 250, 370),
	couplet_top2 = Rect2(200, 310, 180, 60)}

## 自家两个院子摆在村子的哪里：院子自己的坐标（原点在共墙正中）-> 村子里的坐标。位置写在 工具/数据/村子.json 的 home 里
static func home_xf() -> Transform3D:
	var h: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://工具/数据/村子.json")).home
	return Transform3D(Basis(Vector3.UP, -deg_to_rad(h.turn)), Vector3(h.at[0], 0, h.at[1]))

const SURFACES := {solid = "实体", two = "叶与布", atlas = "贴画", glass = "玻璃", home = "家贴画"}

var surf := {}   # 表面名 -> {p, n, c, u, s}
var solids := [] # [Transform3D, 尺寸]
var xf := Transform3D.IDENTITY
var _stack: Array[Transform3D] = []
# 攒着的顶点，满三个出一个三角形
var _vp := PackedVector3Array()
var _vn := PackedVector3Array()
var _vc := PackedColorArray()
var _vu := PackedVector2Array()
var _vs := PackedFloat32Array()
var _seed := 20240817

var raw := false   # 网格不合并重复的顶点，直接交给显卡：当场搭的小东西用，省下大半时间；要存盘的别用

func _init(random_seed := 20240817) -> void:
	_seed = random_seed

## 游戏里走到跟前才搭的东西用这个，见 raw
static func quick(random_seed := 20240817) -> Shaper:
	var s := Shaper.new(random_seed)
	s.raw = true
	return s

# ───────── 随机 ─────────
func rf() -> float:
	_seed = (_seed + 0x6D2B79F5) & 0xFFFFFFFF
	var t := ((_seed ^ (_seed >> 15)) * (1 | _seed)) & 0xFFFFFFFF
	t = ((t + (((t ^ (t >> 7)) * (61 | t)) & 0xFFFFFFFF)) & 0xFFFFFFFF) ^ t
	return float(t ^ (t >> 14)) / 4294967296.0

func rnd(a: float, b: float) -> float:
	return a + (b - a) * rf()

## 颜色随机深浅一点
func vary(c: Color, a: float) -> Color:
	return dim(c, 1 + rnd(-a, a))

static func dim(c: Color, k: float) -> Color:
	return Color(clampf(c.r * k, 0, 1), clampf(c.g * k, 0, 1), clampf(c.b * k, 0, 1))

# ───────── 位置 ─────────
## 之后画的东西都先经过 t；用完要 pop()
func push(t: Transform3D) -> void:
	_stack.push_back(xf)
	xf = xf * t

func pop() -> void:
	xf = _stack.pop_back()

func at(x: float, y: float, z: float, yaw := 0.0) -> void:
	push(Transform3D(Basis(Vector3.UP, yaw), Vector3(x, y, z)))

# ───────── 基本形状 ─────────
# 进村时要拼几百万个顶点，这几个函数最费时：不建临时数组，也不重复算同一个顶点。
func _surface(mat: int) -> Dictionary:
	if Cover.busy and OS.get_thread_caller_id()==OS.get_main_thread_id(): Cover.tick()  # 店铺陈设会在别的线程里搭
	var k := "glass" if mat < 0 else ("two" if mat == LEAF or mat == CLOTH else ("atlas" if mat == ATLAS else ("home" if mat == PICTURE else "solid")))
	if not surf.has(k):
		surf[k] = {p = PackedVector3Array(), n = PackedVector3Array(), c = PackedColorArray(), u = PackedVector2Array(), s = PackedVector2Array()}
	return surf[k]

func v(p: Vector3, n: Vector3, c: Color, mat: int, u := 0.0, w := 0.0, sway := 0.0) -> void:
	_vp.append(xf * p)
	_vn.append((xf.basis * n).normalized())
	_vc.append(Color(c, maxi(mat, 0) / 255.0))
	_vu.append(Vector2(u, w))
	_vs.append(sway)
	if _vp.size() < 3:
		return
	var s := _surface(mat)
	# Godot 以顺时针为正面
	var flip := (_vp[1] - _vp[0]).cross(_vp[2] - _vp[0]).dot(_vn[0]) > 0
	for i: int in [0, 2, 1] if flip else [0, 1, 2]:
		s.p.append(_vp[i])
		s.n.append(_vn[i])
		s.c.append(_vc[i])
		s.u.append(_vu[i])
		s.s.append(Vector2(_vs[i], 0))
	_vp.clear()
	_vn.clear()
	_vc.clear()
	_vu.clear()
	_vs.clear()

## 四个角各有法线的一块面，拆成 0 1 2、0 2 3 两个三角形，和逐个 v() 的结果一样
func patch(a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3, color: Color, mat: int) -> void:
	var t := xf.basis
	_patch(xf * a, xf * b, xf * c, xf * d, (t * na).normalized(), (t * nb).normalized(), (t * nc).normalized(), (t * nd).normalized(),
		color, mat, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, 0.0)

func _patch(a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3,
		color: Color, mat: int, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2, sway: float) -> void:
	var s := _surface(mat)
	var p: PackedVector3Array = s.p
	var n: PackedVector3Array = s.n
	var u: PackedVector2Array = s.u
	p.append(a)
	n.append(na)
	u.append(ua)
	if (b - a).cross(c - a).dot(na) > 0:
		p.append(c); p.append(b)
		n.append(nc); n.append(nb)
		u.append(uc); u.append(ub)
	else:
		p.append(b); p.append(c)
		n.append(nb); n.append(nc)
		u.append(ub); u.append(uc)
	p.append(a)
	n.append(na)
	u.append(ua)
	if (c - a).cross(d - a).dot(na) > 0:
		p.append(d); p.append(c)
		n.append(nd); n.append(nc)
		u.append(ud); u.append(uc)
	else:
		p.append(c); p.append(d)
		n.append(nc); n.append(nd)
		u.append(uc); u.append(ud)
	var tint := Color(color, maxi(mat, 0) / 255.0)
	var colors: PackedColorArray = s.c
	var sways: PackedVector2Array = s.s
	var bend := Vector2(sway, 0)
	for i in 6:
		colors.append(tint)
		sways.append(bend)

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, mat: int, color: Color, uv := PackedVector2Array(), sway := 0.0) -> void:
	if n == Vector3.ZERO:
		n = (b - a).cross(d - a).normalized()
	var q := (xf.basis * n).normalized()
	if uv.is_empty():
		_patch(xf * a, xf * b, xf * c, xf * d, q, q, q, q, color, mat, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, sway)
	else:
		_patch(xf * a, xf * b, xf * c, xf * d, q, q, q, q, color, mat, uv[0], uv[1], uv[2], uv[3], sway)

func glass(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	quad(a, b, c, d, n, -1, C.alu)

## 方块。faces 可以单独指定某一面：{px = [材质, 颜色]}，给 null 就不画那面。px/nx 东西，py/ny 上下，pz/nz 南北
func box(x0: float, y0: float, z0: float, x1: float, y1: float, z1: float, mat: int, c: Color, faces := {}) -> void:
	if faces.is_empty():
		quad(Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x1, y0, z1), Vector3.RIGHT, mat, c)
		quad(Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x0, y1, z0), Vector3.LEFT, mat, c)
		quad(Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3.UP, mat, c)
		quad(Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x0, y0, z1), Vector3.DOWN, mat, c)
		quad(Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1), Vector3.BACK, mat, c)
		quad(Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y0, z0), Vector3.FORWARD, mat, c)
		return
	for f in [
			["px", Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x1, y0, z1), Vector3.RIGHT],
			["nx", Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x0, y1, z0), Vector3.LEFT],
			["py", Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3.UP],
			["ny", Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x0, y0, z1), Vector3.DOWN],
			["pz", Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1), Vector3.BACK],
			["nz", Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y0, z0), Vector3.FORWARD]]:
		var m := mat
		var q := c
		if faces.has(f[0]):
			if faces[f[0]] == null:
				continue
			m = faces[f[0]][0]
			q = faces[f[0]][1]
		quad(f[1], f[2], f[3], f[4], f[5], m, q)

## 八个角随意的块：p[0..3] 底面一圈，p[4..7] 顶面一圈
func hexa(p: Array, mat: int, c: Color) -> void:
	var m := Vector3.ZERO
	for q: Vector3 in p:
		m += q / 8
	for q in [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]:
		var a: Vector3 = p[q[0]]
		var b: Vector3 = p[q[1]]
		var d: Vector3 = p[q[2]]
		var e: Vector3 = p[q[3]]
		var n := (d - a).cross(e - b).normalized()
		if n.dot(a - m) < 0:
			n = -n
		quad(a, b, d, e, n, mat, c)

## 圆管或圆台，从 a 到 b；capped 时封口
func tube(a: Vector3, b: Vector3, r0: float, r1: float, sides: int, mat: int, c: Color, capped := false, cap_mat := -2, cap_color := Color(0, 0, 0, 0)) -> void:
	var d := (b - a).normalized()
	var u := (Vector3.RIGHT if absf(d.y) > 0.9 else Vector3.UP).cross(d).normalized()
	var w := d.cross(u)
	var n1 := u * cos(0.0) + w * sin(0.0)
	for i in sides:
		var n0 := n1
		n1 = u * cos(float(i + 1) / sides * TAU) + w * sin(float(i + 1) / sides * TAU)
		patch(a + n0 * r0, a + n1 * r0, b + n1 * r1, b + n0 * r1, n0, n1, n1, n0, c, mat)
		if capped:
			var m := mat if cap_mat == -2 else cap_mat
			var e := c if cap_color.a == 0 else cap_color
			for k: Vector3 in [a, a + n0 * r0, a + n1 * r0]:
				if m == END_GRAIN and r0 > 0:
					v(k, -d, e, m, (k-a).dot(u)/r0, (k-a).dot(w)/r0)
				else:
					v(k, -d, e, m)
			for k: Vector3 in [b, b + n0 * r1, b + n1 * r1]:
				if m == END_GRAIN and r1 > 0:
					v(k, d, e, m, (k-b).dot(u)/r1, (k-b).dot(w)/r1)
				else:
					v(k, d, e, m)

func path(pts: Array, r: float, sides: int, mat: int, c: Color) -> void:
	for i in pts.size() - 1:
		tube(pts[i], pts[i + 1], r, r, sides, mat, c)

## 椭球；amp 让表面凹凸不平
func ell(o: Vector3, r: Vector3, sides: int, rings: int, mat: int, c: Color, amp := 0.0) -> void:
	var t := xf.basis
	var p := PackedVector3Array()
	var q := PackedVector3Array()
	for j in rings + 1:
		var b := float(j) / rings * PI - PI / 2
		for i in sides + 1:
			var a := float(i) / sides * TAU
			var n := Vector3(cos(b) * cos(a), sin(b), cos(b) * sin(a))
			var k := 1 + amp * sin(n.x * 9 + n.y * 7 + 2) * sin(n.z * 8 + n.y * 5)
			p.append(xf * (o + n * r * k))
			q.append((t * (n / r).normalized()).normalized())
	for j in rings:
		for i in sides:
			var e := j * (sides + 1) + i
			var f := e + sides + 1
			_patch(p[e], p[e + 1], p[f + 1], p[f], q[e], q[e + 1], q[f + 1], q[f], c, mat, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, 0.0)

## 旋转体（缸、碗、瓶）。profile：[[半径, 高度], …] 从下往上
func lathe(o: Vector3, profile: Array, sides: int, mat: int, c: Color) -> void:
	for j in profile.size() - 1:
		var r0: float = profile[j][0]
		var y0: float = profile[j][1]
		var r1: float = profile[j + 1][0]
		var y1: float = profile[j + 1][1]
		var l := Vector2(y1 - y0, r0 - r1).length()
		if l == 0:
			l = 1
		for i in sides:
			var p := []
			for q in [[i, r0, y0], [i + 1, r0, y0], [i + 1, r1, y1], [i, r1, y1]]:
				var t := float(q[0]) / sides * TAU
				p.append([o + Vector3(cos(t) * q[1], q[2], sin(t) * q[1]), Vector3(cos(t) * (y1 - y0) / l, (r0 - r1) / l, sin(t) * (y1 - y0) / l)])
			patch(p[0][0], p[1][0], p[2][0], p[3][0], p[0][1], p[1][1], p[2][1], p[3][1], c, mat)

## 叶片，从 p 往 d 方向长：沿叶脉微微对折，叶尖下垂。cuts 是分段数，1 段给树叶，2 段给近处的菜
func leaf(p: Vector3, d: Vector3, l: float, w: float, c: Color, sway := 0.4, cuts := 2) -> void:
	d = d.normalized()
	var s := d.cross(Vector3.UP)
	s = Vector3.RIGHT if s.length() < 0.1 else s.normalized()
	var n := s.cross(d).normalized()
	if n.y < 0:
		n = -n
	n = (n + Vector3(0, 0.35, 0)).normalized()
	for q in Refine.leaf(p, p + d * l, s * w, n, cuts):
		v(q[0], q[1], c, LEAF, q[2].x, q[2].y, sway)

## 弯垂的长叶（玉米、葱、草）
func blade(p: Vector3, yaw: float, l: float, w: float, up: float, droop: float, c: Color, sway := 0.5, seg := 3) -> void:
	var d := Vector3(cos(yaw), 0, sin(yaw))
	var side := Vector3(-d.z, 0, d.x)
	var q := p
	var a := up
	var st := l / seg
	for i in seg:
		var w0 := w * (0.6 if i == 0 else 1 - float(i) / seg * 0.6)
		var w1 := 0.004 if i == seg - 1 else w * (1 - float(i + 1) / seg * 0.6)
		var e := q + d * cos(a) * st + Vector3.UP * sin(a) * st
		var n := (d * -sin(a) + Vector3.UP * (cos(a) + 0.2)).normalized()
		var s0 := sway * i / seg
		var s1 := sway * (i + 1) / seg
		var e0 := side * w0 / 2
		var e1 := side * w1 / 2
		for k in [[q + e0, s0], [q - e0, s0], [e - e1, s1], [q + e0, s0], [e - e1, s1], [e + e1, s1]]:
			v(k[0], n, c, LEAF, 0, 0, k[1])
		q = e
		a -= droop

## 贴画：region 用 AT 里的；face 朝向 s/n/e/w，u 是平放朝上
func decal(o: Vector3, w: float, h: float, region: Rect2, face := "s", rot := 0.0) -> void:
	var x: Vector3 = {s = Vector3.RIGHT, n = Vector3.LEFT, e = Vector3.FORWARD, w = Vector3.BACK, u = Vector3.RIGHT}[face]
	var y := Vector3.FORWARD if face == "u" else Vector3.UP
	var n: Vector3 = {s = Vector3.BACK, n = Vector3.FORWARD, e = Vector3.RIGHT, w = Vector3.LEFT, u = Vector3.UP}[face]
	var a := region.position / 1024
	var b := region.end / 1024
	var p: Array[Vector3] = []
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var r := Vector2(q.x * w / 2, q.y * h / 2).rotated(rot)
		p.append(o + x * r.x + y * r.y)
	quad(p[0], p[1], p[2], p[3], n, ATLAS, Color.WHITE, PackedVector2Array([Vector2(a.x, b.y), b, Vector2(b.x, a.y), a]))

# ───────── 碰撞 ─────────
func col(x0: float, y0: float, z0: float, x1: float, y1: float, z1: float) -> void:
	var a := Vector3(x0, y0, z0)
	var b := Vector3(x1, y1, z1)
	solids.append([xf * Transform3D(Basis.IDENTITY, (a + b) / 2), (b - a).abs()])

func solid_box(x0: float, y0: float, z0: float, x1: float, y1: float, z1: float, mat: int, c: Color, faces := {}) -> void:
	box(x0, y0, z0, x1, y1, z1, mat, c, faces)
	col(x0, y0, z0, x1, y1, z1)

# ───────── 房屋 ─────────
## 东西走向的墙。openings：[[起, 止, 洞底, 洞顶], …] 从小到大
func wall_x(x0: float, x1: float, z: float, th: float, y0: float, y1: float, openings: Array, mat: int, c: Color, faces := {}) -> void:
	for q in _wall_parts(x0, x1, y0, y1, openings):
		solid_box(q[0], q[2], z - th / 2, q[1], q[3], z + th / 2, mat, c, faces)

## 南北走向的墙
func wall_z(z0: float, z1: float, x: float, th: float, y0: float, y1: float, openings: Array, mat: int, c: Color, faces := {}) -> void:
	for q in _wall_parts(z0, z1, y0, y1, openings):
		solid_box(x - th / 2, q[2], q[0], x + th / 2, q[3], q[1], mat, c, faces)

func _wall_parts(a0: float, a1: float, y0: float, y1: float, openings: Array) -> Array:
	var r := []
	var t := a0
	for o in openings:
		r.append_array([[t, o[0], y0, y1], [o[0], o[1], y0, o[2]], [o[0], o[1], o[3], y1]])
		t = o[1]
	r.append([t, a1, y0, y1])
	return r.filter(func(q): return q[1] - q[0] > 0.001 and q[3] - q[2] > 0.001)

## 墙头的水泥压顶
func cap(x0: float, z0: float, x1: float, z1: float, y: float) -> void:
	box(x0, y, z0, x1, y + 0.07, z1, CONCRETE, C.conc)

## 瓦坡：o 为檐口一角，U 沿檐口，V 沿坡向上
func slope(o: Vector3, U: Vector3, V: Vector3, c: Color, th := 0.1, mat := TILE, solid := true) -> void:
	var N := U.cross(V).normalized()
	if N.y < 0:
		N = -N
	var nu := U.length()
	var nv := V.length()
	var du := U / nu
	var amp := 0.028 if mat == TILE else 0.012
	var seg := ceili(nu / 0.2 - 0.0001) * 6
	for i in seg:
		var p := []
		for q in [[i, 0], [i + 1, 0], [i + 1, 1], [i, 1]]:
			var f := float(q[0]) / seg
			var w := f * nu / 0.2 * TAU
			p.append([o + U * f + V * q[1] + N * amp * cos(w), (N + du * amp * TAU / 0.2 * sin(w)).normalized(), f * nu, nv * q[1]])
		for k in [0, 1, 2, 0, 2, 3]:
			v(p[k][0], p[k][1], c, mat, p[k][2], p[k][3])
		var d := N * -0.045
		quad(p[0][0], p[1][0], p[1][0] + d, p[0][0] + d, -V.normalized(), PLAIN, dim(c, 0.7))
	var t := N * -0.035
	var e := N * -th
	hexa([o + t, o + U + t, o + U + V + t, o + V + t, o + e, o + U + e, o + U + V + e, o + V + e], WOOD, C.wood_dark)
	if solid:
		solids.append([xf * Transform3D(Basis(du, N, du.cross(N)), o + U / 2 + V / 2 - N * th / 2), Vector3(nu, th, nv)])

## 人字坡屋顶：南檐 (zs, ys)，屋脊 (zr, yr)，北檐 (zn, yn)
func gable(x0: float, x1: float, zs: float, ys: float, zr: float, yr: float, zn: float, yn: float, c: Color) -> void:
	slope(Vector3(x0, ys, zs), Vector3(x1 - x0, 0, 0), Vector3(0, yr - ys, zr - zs), c)
	slope(Vector3(x0, yn, zn), Vector3(x1 - x0, 0, 0), Vector3(0, yr - yn, zr - zn), c)
	tube(Vector3(x0, yr + 0.01, zr), Vector3(x1, yr + 0.01, zr), 0.09, 0.09, 8, PLAIN, dim(c, 0.75), true)

## 山墙尖：把 y0 以上、屋顶以下补满；za 是北墙，zb 是南墙
func gable_end(x: float, th: float, zs: float, ys: float, zr: float, yr: float, zn: float, yn: float, y0: float, za: float, zb: float, c: Color) -> void:
	var top := func(z: float) -> float:
		return (lerpf(yr, ys, (z - zr) / (zs - zr)) if z > zr else lerpf(yr, yn, (z - zr) / (zn - zr))) - 0.11
	var a := x - th / 2
	var b := x + th / 2
	for q in [[zr, za], [zb, zr]]:
		var h0: float = top.call(q[0])
		var h1: float = top.call(q[1])
		hexa([Vector3(a, y0, q[0]), Vector3(b, y0, q[0]), Vector3(b, y0, q[1]), Vector3(a, y0, q[1]),
			Vector3(a, h0, q[0]), Vector3(b, h0, q[0]), Vector3(b, h1, q[1]), Vector3(a, h1, q[1])], BRICK, c)

## 朝南的窗，带玻璃；给了 curtain 颜色就挂两片窗帘
func window_s(x0: float, x1: float, y0: float, y1: float, z: float, c: Color, panes := 3, curtain := Color(0, 0, 0, 0), sill_overhang := 0.06) -> void:
	var t := 0.05
	var d := 0.04
	box(x0 - sill_overhang, y0 - 0.07, z - 0.17, x1 + sill_overhang, y0, z + 0.21, CONCRETE, C.white)
	box(x0, y0, z - d, x0 + t, y1, z + d, METAL, c)
	box(x1 - t, y0, z - d, x1, y1, z + d, METAL, c)
	box(x0, y1 - t, z - d, x1, y1, z + d, METAL, c)
	box(x0, y0, z - d, x1, y0 + t, z + d, METAL, c)
	for i in range(1, panes):
		var x := lerpf(x0, x1, float(i) / panes)
		box(x - t * 0.5, y0, z - d * 0.8, x + t * 0.5, y1, z + d * 0.8, METAL, c)
	var ym := lerpf(y0, y1, 0.72)
	box(x0, ym - 0.02, z - d * 0.8, x1, ym + 0.02, z + d * 0.8, METAL, c)
	glass(Vector3(x0, y0, z), Vector3(x1, y0, z), Vector3(x1, y1, z), Vector3(x0, y1, z), Vector3.BACK)
	col(x0, y0, z - 0.05, x1, y1, z + 0.05)
	if curtain.a == 0:
		return
	var zz := z - 0.24
	for s in 2:
		var a := x1 - (x1 - x0) * 0.2 if s else x0 - 0.08
		var b := x1 + 0.08 if s else x0 + (x1 - x0) * 0.2
		for i in 26:
			var u := i / 26.0
			var w := (i + 1) / 26.0
			var xa := lerpf(a, b, u)
			var xb := lerpf(a, b, w)
			var za := zz + 0.028 * sin(u * 26 * 1.25)
			var zb := zz + 0.028 * sin(w * 26 * 1.25)
			var n := Vector3(-0.028 * 1.25 * 26 / (b - a) * cos((u + w) / 2 * 26 * 1.25), 0, 1).normalized()
			quad(Vector3(xa, y0 - 0.15, za), Vector3(xb, y0 - 0.15, zb), Vector3(xb, y1 + 0.1, zb), Vector3(xa, y1 + 0.1, za), n, CLOTH, curtain)
	tube(Vector3(x0 - 0.15, y1 + 0.1, zz), Vector3(x1 + 0.15, y1 + 0.1, zz), 0.014, 0.014, 6, METAL, C.steel)

## 门两边的春联
func couplets(x0: float, x1: float, z: float, y: float, second := false) -> void:
	decal(Vector3(x0 - 0.17, y, z), 0.2, 1.35, AT.couplet_r2 if second else AT.couplet_r)
	decal(Vector3(x1 + 0.17, y, z), 0.2, 1.35, AT.couplet_l2 if second else AT.couplet_l)

# ───────── 门扇（铰链在原点，往 +x 伸）─────────
func leaf_glass(w: float, h: float, c: Color, fu := false) -> void:
	var t := 0.03
	box(0, 0, -t, w, h, t, METAL, c, {pz = null, nz = null})
	for s: int in [1, -1]:
		var front := s > 0
		var z := t * s
		var n := Vector3(0, 0, s)
		quad(Vector3(0, 0, z), Vector3(w, 0, z), Vector3(w, h, z), Vector3(0, h, z), n, METAL, c)
		box(0.1, 0.12, t if front else -t - 0.012, w - 0.1, h * 0.40, t + 0.012 if front else -t, METAL, vary(c, 0.1))
		z += s * 0.004
		quad(Vector3(0.12, h * 0.46, z), Vector3(w - 0.12, h * 0.46, z), Vector3(w - 0.12, h - 0.12, z), Vector3(0.12, h - 0.12, z), n, GLOW, Color("e0a860"),
			PackedVector2Array([Vector2(0.16, 0), Vector2(0.16, 0), Vector2(0.10, 0), Vector2(0.10, 0)]))
		box(w * 0.5 - 0.012, h * 0.46, t if front else -t - 0.012, w * 0.5 + 0.012, h - 0.12, t + 0.012 if front else -t, METAL, c)
		box(w - 0.075, h * 0.42, t if front else -t - 0.05, w - 0.05, h * 0.42 + 0.14, t + 0.05 if front else -t, METAL, C.steel)
	if fu:
		decal(Vector3(w / 2, h * 0.72, t + 0.014), 0.34, 0.34, AT.fu, "s", PI / 4)

func leaf_plank(w: float, h: float, c: Color) -> void:
	box(0, 0, -0.02, w, h, 0.02, PLANK, c)
	for y: float in [0.25, h / 2, h - 0.25]:
		box(0.04, y - 0.05, 0.02, w - 0.04, y + 0.05, 0.045, WOOD, dim(c, 0.8))
		box(0.04, y - 0.05, -0.045, w - 0.04, y + 0.05, -0.02, WOOD, dim(c, 0.8))
	box(w - 0.1, h * 0.48, -0.07, w - 0.07, h * 0.48 + 0.14, 0.07, METAL, C.black)

## 红漆大门的一扇；ring_right：门环在右边
func leaf_gate(w: float, h: float, ring_right: bool) -> void:
	var k := dim(C.iron, 0.75)
	var g := Color("c99a3a")
	box(0, 0, -0.03, w, h, 0.03, METAL, C.iron)
	for z: float in [-0.045, 0.03]:
		box(0, 0, z, w, 0.07, z + 0.015, METAL, k)
		box(0, h - 0.07, z, w, h, z + 0.015, METAL, k)
		box(0, h * 0.5, z, w, h * 0.5 + 0.05, z + 0.015, METAL, k)
	for i in 5:
		for j in 4:
			ell(Vector3(0.2 + i * (w - 0.4) / 4, 0.28 + j * 0.28, 0.035), Vector3(0.03, 0.03, 0.022), 6, 4, METAL, g)
	ell(Vector3(w - 0.14 if ring_right else 0.14, h * 0.46 + 0.08, 0.05), Vector3(0.065, 0.065, 0.03), 10, 6, METAL, g)
	decal(Vector3(w / 2, h * 0.76, 0.034), 0.55, 0.55, AT.fu, "s", PI / 4)

func leaf_fence(w: float, h: float) -> void:
	for y: float in [0.18, h * 0.52, h - 0.22]:
		box(0, y - 0.035, -0.022, w, y + 0.035, 0.022, WOOD, C.wood_light)
	for i in 10:
		var x := 0.05 + (w - 0.1) * i / 9
		var t := h - 0.02 + 0.05 * sin(i * 2.1)
		box(x - 0.032, 0.05, 0.022, x + 0.032, t, 0.044, WOOD, vary(C.wood_light, 0.15))
		hexa([Vector3(x - 0.032, t, 0.022), Vector3(x + 0.032, t, 0.022), Vector3(x + 0.032, t, 0.044), Vector3(x - 0.032, t, 0.044),
			Vector3(x - 0.004, t + 0.05, 0.022), Vector3(x + 0.004, t + 0.05, 0.022), Vector3(x + 0.004, t + 0.05, 0.044), Vector3(x - 0.004, t + 0.05, 0.044)], WOOD, C.wood_light)
	tube(Vector3(0.08, 0.2, -0.03), Vector3(w - 0.08, h - 0.24, -0.03), 0.022, 0.022, 6, WOOD, C.wood)

# ───────── 植物 ─────────
func corn(x: float, z: float, s := 1.0) -> void:
	var h := rnd(1.75, 2.25) * s
	var c := vary(C.corn, 0.2)
	var a0 := rnd(0, 6.3)
	tube(Vector3(x, 0, z), Vector3(x + rnd(-0.05, 0.05), h, z + rnd(-0.05, 0.05)), 0.016, 0.008, 4, LEAF, c)
	for i in 9:
		blade(Vector3(x, 0.25 + i * h * 0.085, z), a0 + i * PI + rnd(-0.5, 0.5), rnd(0.55, 0.85) * s, 0.075, rnd(0.9, 1.15), rnd(0.55, 0.85), vary(c, 0.15), 0.55, 4)
	for i in 5:
		blade(Vector3(x, h - 0.02, z), rnd(0, 6.3), 0.26, 0.012, 1.2, 0.2, Color("b59a55"), 0.6, 2)
	ell(Vector3(x + cos(a0 + 1) * 0.05, h * 0.47, z + sin(a0 + 1) * 0.05), Vector3(0.035, 0.12, 0.035), 6, 5, LEAF, C.leaf_yellow)

## 一丛矮株：半径 r，高 h，n 片叶子，可以结 fruits 个果
func bush(x: float, z: float, r: float, h: float, n: int, c: Color, fruits := 0, fruit_color := Color.RED, fruit_size := 0.035) -> void:
	for i in n:
		var a := rnd(0, 6.3)
		var q := sqrt(rf()) * r
		var y := rnd(0.1, 1) * h * (1 - 0.4 * q / r)
		leaf(Vector3(x + cos(a) * q * 0.5, y * 0.8, z + sin(a) * q * 0.5), Vector3(cos(a), rnd(-0.2, 0.7), sin(a)), rnd(0.12, 0.22), rnd(0.07, 0.12), vary(c, 0.25), 0.25)
	for i in fruits:
		var a := rnd(0, 6.3)
		var y := rnd(0.2, 0.8) * h
		ell(Vector3(x + cos(a) * r * 0.75, y, z + sin(a) * r * 0.75), Vector3(fruit_size, fruit_size * 1.05, fruit_size), 7, 5, METAL, vary(fruit_color, 0.15))

func tomato(x: float, z: float) -> void:
	for s: int in [-1, 1]:
		tube(Vector3(x + s * 0.2, 0, z), Vector3(x, 1.35, z), 0.011, 0.009, 4, WOOD, C.wood_light)
	var ripe := rf() < 0.75
	bush(x, z, 0.28, 1.15, 44, C.leaf, 7, C.red if ripe else Color("8fae45"), 0.04)

func cabbage(x: float, z: float) -> void:
	var c := vary(Color("8fb06a"), 0.15)
	ell(Vector3(x, 0.18, z), Vector3(0.12, 0.11, 0.12), 9, 6, LEAF, Color("b7cc8c"))
	for i in 11:
		var a := i * 2.4
		leaf(Vector3(x + cos(a) * 0.04, 0.1, z + sin(a) * 0.04), Vector3(cos(a), rnd(0.35, 0.8), sin(a)), rnd(0.26, 0.34), 0.23, vary(c, 0.15), 0.08)

func scallion(x: float, z: float) -> void:
	for i in 6:
		blade(Vector3(x + rnd(-0.03, 0.03), 0.05, z + rnd(-0.03, 0.03)), rnd(0, 6.3), rnd(0.32, 0.5), 0.018, rnd(1.2, 1.5), rnd(0.02, 0.2), vary(Color("5f9a5a"), 0.2), 0.2, 2)

## 向日葵，花盘朝 facing
func sunflower(x: float, z: float, facing: float) -> void:
	var h := rnd(1.9, 2.4)
	tube(Vector3(x, 0, z), Vector3(x, h, z), 0.022, 0.014, 5, LEAF, C.leaf)
	for i in 9:
		leaf(Vector3(x, 0.35 + i * h * 0.075, z), Vector3(cos(i * 2.4), 0.15, sin(i * 2.4)), rnd(0.26, 0.36), 0.22, vary(C.leaf, 0.2), 0.35)
	var d := Vector3(cos(facing), -0.45, sin(facing)).normalized()
	push(Transform3D(Basis(Vector3.UP, -facing) * Basis(Vector3.BACK, -0.42), Vector3(x, h, z) + d * 0.05))
	tube(Vector3.ZERO, Vector3(0.035, 0, 0), 0.12, 0.11, 14, STRAW, Color("5a3d22"), true)
	for i in 18:
		var a := i / 18.0 * TAU
		var s := Vector3(0, sin(a), cos(a))
		var t := Vector3(0, cos(a), -sin(a))
		quad(s * 0.1 + t * 0.02, s * 0.17 + t * 0.03, s * 0.23 + Vector3(0.02, 0, 0), s * 0.17 - t * 0.03, Vector3.RIGHT, LEAF, Color("e2ab2c"))
	pop()

## 黄瓜、豆角架
func trellis(x0: float, z0: float, x1: float, z1: float, c: Color, fruit_r: float) -> void:
	var l := sqrt((x1 - x0) * (x1 - x0) + (z1 - z0) * (z1 - z0))
	var n := roundi(l / 0.45)
	var dx := (x1 - x0) / l
	var dz := (z1 - z0) / l
	for i in n + 1:
		var x := lerpf(x0, x1, float(i) / n)
		var z := lerpf(z0, z1, float(i) / n)
		for s: int in [-1, 1]:
			tube(Vector3(x - dz * s * 0.28, 0, z + dx * s * 0.28), Vector3(x + dz * s * 0.04, 1.75, z - dx * s * 0.04), 0.011, 0.009, 4, WOOD, C.wood_light)
	tube(Vector3(x0, 1.66, z0), Vector3(x1, 1.66, z1), 0.011, 0.011, 4, WOOD, C.wood_light)
	for i in ceili(l * 150):
		var t := rf()
		var y := rnd(0.05, 1.72)
		var s := -1 if rf() < 0.5 else 1
		var w := 0.28 * (1 - y / 1.75) * s
		leaf(Vector3(lerpf(x0, x1, t) - dz * w, y, lerpf(z0, z1, t) + dx * w), Vector3(rnd(-1, 1) - dz * s, rnd(-0.6, 0.3), rnd(-1, 1) + dx * s), rnd(0.11, 0.2), rnd(0.10, 0.16), vary(c, 0.25), 0.3)
	for i in ceili(l * 3):
		var t := rf()
		var y := rnd(0.4, 1.3)
		var s := -1 if rf() < 0.5 else 1
		var w := 0.3 * (1 - y / 1.75) * s
		var p := Vector3(lerpf(x0, x1, t) - dz * w, y, lerpf(z0, z1, t) + dx * w)
		tube(p, p - Vector3(0, 0.24, 0), fruit_r, fruit_r * 0.7, 5, LEAF, Color("4c7a35"))

## 杨树，高 h，n 片叶子（近处约 1800，远处 90 就够）
func poplar(x: float, z: float, h: float, n: int) -> void:
	var c := vary(Color("567a3c"), 0.15)
	var bark := Color("a39c8a")
	tube(Vector3(x, -0.2, z), Vector3(x + rnd(-0.2, 0.2), h * 0.95, z), 0.17 * h / 14, 0.02, 8, WOOD, bark)
	col(x - 0.16, 0, z - 0.16, x + 0.16, h * 0.5, z + 0.16)
	if n > 200:
		for i in 16:
			var t := 0.22 + i / 16.0 * 0.6
			var a := i * 2.4
			var l := (1 - t) * 1.9 + 0.4
			tube(Vector3(x, h * t, z), Vector3(x + cos(a) * l * 0.6, h * t + l * 1.4, z + sin(a) * l * 0.6), 0.04 * (1 - t) + 0.012, 0.006, 4, WOOD, bark)
	for i in n:
		var t := pow(rf(), 0.8)
		var r := sin(t * 2.7 + 0.35) * h * 0.105 + 0.12
		var a := rnd(0, 6.3)
		var q := r * sqrt(rnd(0.15, 1))
		var s := rnd(0.8, 1.3) if n < 200 else (rnd(0.45, 0.7) if n < 900 else rnd(0.28, 0.46))
		leaf(Vector3(x + cos(a) * q, h * (0.2 + t * 0.82), z + sin(a) * q), Vector3(cos(a) + rnd(-0.6, 0.6), rnd(-0.8, 0.6), sin(a) + rnd(-0.6, 0.6)), s, s * 0.85, vary(c, 0.28), 0.8, 1)

# ───────── 交出成品 ─────────
## 网格的数组先算好（合并顶点最费时间），不碰显卡，可以放在别的线程里。之后 mesh() 只管提交
var _arrays := []   # [表面名, 数组]
func ready_arrays() -> void:
	for k: String in SURFACES:
		if not surf.has(k): continue
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = surf[k].p
		a[Mesh.ARRAY_NORMAL] = surf[k].n
		a[Mesh.ARRAY_COLOR] = surf[k].c
		a[Mesh.ARRAY_TEX_UV] = surf[k].u
		a[Mesh.ARRAY_TEX_UV2] = surf[k].s
		var st := SurfaceTool.new()
		st.create_from_arrays(a)
		st.index()
		st.optimize_indices_for_cache()
		_arrays.append([k, st.commit_to_arrays()])

func mesh() -> ArrayMesh:
	var am := ArrayMesh.new()
	if _arrays:
		for q in _arrays:
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q[1])
			am.surface_set_material(am.get_surface_count() - 1, load("res://资源/%s.tres" % SURFACES[q[0]]))
			am.surface_set_name(am.get_surface_count() - 1, SURFACES[q[0]])
		return am
	for k: String in SURFACES:
		if not surf.has(k):
			continue
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = surf[k].p
		a[Mesh.ARRAY_NORMAL] = surf[k].n
		a[Mesh.ARRAY_COLOR] = surf[k].c
		a[Mesh.ARRAY_TEX_UV] = surf[k].u
		a[Mesh.ARRAY_TEX_UV2] = surf[k].s
		if raw:
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			var last := am.get_surface_count() - 1
			am.surface_set_material(last, load("res://资源/%s.tres" % SURFACES[k]))
			am.surface_set_name(last, SURFACES[k])
			continue
		var st := SurfaceTool.new()
		st.create_from_arrays(a)
		st.index()
		st.optimize_indices_for_cache()
		st.set_material(load("res://资源/%s.tres" % SURFACES[k]))
		st.commit(am)
		am.surface_set_name(am.get_surface_count() - 1, SURFACES[k])
	return am

## 做成一个物件（带碰撞）
func build(name: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = mesh()
	if not solids.is_empty():
		var sb := StaticBody3D.new()
		sb.name = "碰撞"
		mi.add_child(sb)
		for q in solids:
			var cs := CollisionShape3D.new()
			var b := BoxShape3D.new()
			b.size = q[1].max(Vector3.ONE * 0.01)
			cs.shape = b
			cs.transform = q[0]
			sb.add_child(cs, true)
	return mi

## 把画好的门扇做成能开关的门；w、h 是门扇大小，angle 是打开的角度
func build_door(title: String, w: float, h: float, angle: float) -> Door:
	var d := Door.new()
	d.name = title
	d.title = title
	d.open_angle = angle
	d.sync_to_physics = false
	d.collision_layer = 3
	d.collision_mask = 0
	var mi := MeshInstance3D.new()
	mi.name = "门扇"
	mi.mesh = mesh()
	d.add_child(mi)
	var cs := CollisionShape3D.new()
	cs.name = "形状"
	var b := BoxShape3D.new()
	b.size = Vector3(w, h, 0.1)
	cs.shape = b
	cs.position = Vector3(w / 2, h / 2, 0)
	d.add_child(cs)
	var s := AudioStreamPlayer3D.new()
	s.name = "声音"
	s.stream = load("res://资源/声音/door.wav")
	s.volume_db = -4
	s.position = cs.position
	d.add_child(s)
	return d
