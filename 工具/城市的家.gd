extends SceneTree
# 照着 参考图片/城市的家 的照片造城市里的家：一栋 18 层高层、会走的电梯、13 层的屋里。
#   Godot --path . --headless --script res://工具/城市的家.gd
# 生成 场景/城市的家.tscn 和 资源/网格/城家_*.res，可以反复跑；会冲掉在编辑器里对这个场景做的改动。
#
# 平面图坐标：x 向东，z 向南，原点在卧室西北角的墙里皮，y 从本层地面算起。从东到西：
#   厨房 8.24..11.54 │ 卫生间 6.29..8.14，南边是入户门厅 │ 客厅 3.02..6.17，北边接阳台 │ 卧室 0..2.9
# 屋里南北 0..3.35。窗都朝北，卧室的窗朝西，入户门在南墙上。照片里没拍到的阳台、楼道、门厅是编的。

const S := preload("res://工具/造型.gd")
const OUT := "res://场景/城市的家.tscn"
const PLAN := Vector3(-14.46, 0, -7.01)   # 平面图原点在楼里的位置；楼的原点在占地正中
const SITE := Vector3(4723.1, 0, -4399.3) # 在市区的哪儿：新华广场东北 6.4 公里
const YAW := 3.4
const FH := 2.95
const G := 0.2                            # 一层地面比外面高一点
const FLOORS := 18
const HOME_FLOOR := 13
const X0 := -0.24
const X1 := 29.16
const Z0 := -0.24
const Z1 := 14.26
const TOP := 2.68                         # 屋里净高
const LOW := 2.4                          # 厨房、卫生间吊顶

const WALL := Color("cfd6de")             # 浅蓝灰的墙漆
const WHITE := Color("e9e9e7")
const CEIL := Color("e6e7e8")
const TILE := Color("dccfbc")
const FLOOR := Color("dccba6")
const GREY := Color("80776b")             # 灰木纹板
const DOOR := Color("5a1c22")
const FRAME := Color("431519")
const PINE := Color("d09a4c")
const SKIRT := Color("2e1513")
const PIPE := Color("d8d1bf")
const FACE := Color("ac9078")             # 外墙，和旁边几栋一个色
const BASE := Color("6e675e")
const INK := Color("1b1c1f")

var at: Dictionary
var root_node: Node3D
var home: Node3D
var s: Shaper
var noise := FastNoiseLite.new()

func _initialize() -> void:
	at = JSON.parse_string(FileAccess.get_file_as_string("res://工具/数据/家贴画.json"))
	noise.seed = 4
	noise.frequency = 1.0
	root_node = Node3D.new()
	root_node.name = "城市的家"
	root_node.set_script(load("res://脚本/城市的家.gd"))
	root_node.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(YAW)), SITE)
	home = Node3D.new()
	home.name = "家"
	home.position = PLAN + Vector3(0, floor_y(HOME_FLOOR), 0)
	root_node.add_child(home)
	for f in [_building, _ground_floor, _corridor, _lift, _walls, _doors, _living, _hall, _bedroom, _kitchen, _bathroom, _balcony, _lamps, _probes, _zones]: f.call()
	_own(root_node)
	var ps := PackedScene.new()
	ps.pack(root_node)
	print("保存 ", error_string(ResourceSaver.save(ps, OUT)))
	root_node.free()
	quit()

func floor_y(n: int) -> float: return G + (n - 1) * FH

func _own(n: Node) -> void:
	for c in n.get_children():
		c.owner = root_node
		_own(c)

func _save(m: Mesh, nm: String) -> Mesh:
	var p := "res://资源/网格/城家_%s.res" % nm
	ResourceSaver.save(m, p, ResourceSaver.FLAG_COMPRESS)
	m.take_over_path(p)
	return m

func _put(parent: Node3D, nm: String, q: Shaper, pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := q.build(nm)
	mi.mesh = _save(mi.mesh, nm)
	mi.position = pos
	parent.add_child(mi)
	return mi

# ───────── 画法 ─────────
## 贴画：四个角从左下逆时针。k 是（多光滑，自己发多亮的光，深浅）
func pic(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, nm: String, k := Color(0.1, 0, 1), part := Rect2(0, 0, 1, 1)) -> void:
	var r: Array = at[nm]
	var o := (Vector2(r[0], r[1]) + part.position * Vector2(r[2], r[3])) / 2048
	var e := (Vector2(r[0], r[1]) + part.end * Vector2(r[2], r[3])) / 2048
	s.quad(a, b, c, d, n, S.PICTURE, k, PackedVector2Array([Vector2(o.x, e.y), e, Vector2(e.x, o.y), o]))

## 一张贴画正对着某个方向：s 南 n 北 e 东 w 西 u 朝上（字头朝北）
func card(o: Vector3, w: float, h: float, nm: String, face := "s", k := Color(0.1, 0, 1), part := Rect2(0, 0, 1, 1)) -> void:
	var x: Vector3 = {s = Vector3.RIGHT, n = Vector3.LEFT, e = Vector3.FORWARD, w = Vector3.BACK, u = Vector3.RIGHT}[face] * w / 2
	var y := (Vector3.FORWARD if face == "u" else Vector3.UP) * h / 2
	var n: Vector3 = {s = Vector3.BACK, n = Vector3.FORWARD, e = Vector3.RIGHT, w = Vector3.LEFT, u = Vector3.UP}[face]
	pic(o - x - y, o + x - y, o + x + y, o - x + y, n, nm, k, part)

func card_uv(nm: String, u: float, v: float) -> Vector2:
	var r: Array = at[nm]
	return Vector2(r[0] + u * r[2], r[1] + v * r[3]) / 2048

## 一片有起伏的面：f(u, v) 给出位置，nm 空着就用素色
func surface(nu: int, nv: int, f: Callable, n_up: Vector3, mat: int, c: Color, nm := "", part := Rect2(0, 0, 1, 1)) -> void:
	var p := []
	for j in nv + 1:
		for i in nu + 1: p.append(f.call(float(i) / nu, float(j) / nv))
	var nr := []
	for j in nv + 1:
		for i in nu + 1:
			var a: Vector3 = p[j * (nu + 1) + mini(i + 1, nu)] - p[j * (nu + 1) + maxi(i - 1, 0)]
			var b: Vector3 = p[mini(j + 1, nv) * (nu + 1) + i] - p[maxi(j - 1, 0) * (nu + 1) + i]
			var n := a.cross(b).normalized()
			nr.append(n if n.dot(n_up) >= 0 else -n)
	for j in nv:
		for i in nu:
			for q in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]:
				var k: int = q[1] * (nu + 1) + q[0]
				var uv := Vector2.ZERO
				if nm: uv = card_uv(nm, part.position.x + part.size.x * q[0] / nu, part.position.y + part.size.y * q[1] / nv)
				s.v(p[k], nr[k], Color(0.05, 0, 1) if nm else c, S.PICTURE if nm else mat, uv.x, uv.y)

## 枕头：中间鼓，四边收
func pillow(w: float, d: float, t: float, nm: String, c := Color.WHITE, back := Color("d9d6dc")) -> void:
	for side: float in [1.0, -1.0]:
		surface(8, 8, func(u: float, v: float) -> Vector3:
			var e := pow(maxf((1 - pow(absf(u * 2 - 1), 3)) * (1 - pow(absf(v * 2 - 1), 3)), 0), 0.45)
			return Vector3((u - 0.5) * w * (0.94 + 0.06 * e), t / 2 + side * t / 2 * e, (v - 0.5) * d * (0.94 + 0.06 * e)),
			Vector3.UP * side, S.CLOTH, c if side > 0 else back, nm if side > 0 else "")

## 随手堆着的被子、衣服
func heap(x0: float, z0: float, x1: float, z1: float, y: float, h: float, off: float, nm: String, c := Color.WHITE, part := Rect2(0, 0, 1, 1)) -> void:
	surface(22, 22, func(u: float, v: float) -> Vector3:
		var r := Vector2(u * 2 - 1, v * 2 - 1)
		var edge := 1.0 + 0.22 * noise.get_noise_2d(r.angle() * 1.1 + off, off)
		var e := clampf((1 - r.length() * 0.82 / edge) * 3.0, 0, 1)
		var bump := 0.62 + 0.55 * noise.get_noise_2d(u * 2.6 + off, v * 2.6) + 0.22 * absf(noise.get_noise_2d(u * 5.5, v * 5.5 + off))
		return Vector3(lerpf(x0, x1, 0.5 + r.x * 0.5 * edge * (0.85 + 0.15 * e)), y + h * smoothstep(0, 1, e) * bump, lerpf(z0, z1, 0.5 + r.y * 0.5 * edge * (0.85 + 0.15 * e))),
		Vector3.UP, S.CLOTH, c, nm, part)

## 一道布：从 o 往 dir 挂，宽 w 高 h，褶子朝 n 起伏
func drape(o: Vector3, dir: Vector3, w: float, h: float, folds: float, amp: float, n: Vector3, nm: String, c := Color.WHITE, part := Rect2(0, 0, 1, 1)) -> void:
	surface(int(folds * 8), 6, func(u: float, v: float) -> Vector3:
		var k := amp * (0.8 + 0.5 * v) * (sin(u * folds * TAU) + 0.35 * sin(u * folds * 2.3 * TAU + 1.0) * v)
		return o + dir * (u * w) + Vector3.DOWN * (v * h) + n * k, n, S.CLOTH, c, nm, part)

## 倒角的方块，家电、靠垫用
func soft_box(x0: float, y0: float, z0: float, x1: float, y1: float, z1: float, r: float, mat: int, c: Color) -> void:
	s.hexa([Vector3(x0 + r, y0, z1 - r), Vector3(x1 - r, y0, z1 - r), Vector3(x1 - r, y0, z0 + r), Vector3(x0 + r, y0, z0 + r),
		Vector3(x0, y0 + r, z1), Vector3(x1, y0 + r, z1), Vector3(x1, y0 + r, z0), Vector3(x0, y0 + r, z0)], mat, c)
	s.box(x0, y0 + r, z0, x1, y1 - r, z1, mat, c, {py = null, ny = null})
	s.hexa([Vector3(x0, y1 - r, z1), Vector3(x1, y1 - r, z1), Vector3(x1, y1 - r, z0), Vector3(x0, y1 - r, z0),
		Vector3(x0 + r, y1, z1 - r), Vector3(x1 - r, y1, z1 - r), Vector3(x1 - r, y1, z0 + r), Vector3(x0 + r, y1, z0 + r)], mat, c)

func bottle(x: float, y: float, z: float, r: float, h: float, c: Color, cap := WHITE, label := Color(0, 0, 0, 0)) -> void:
	var o := Vector3(x, y, z)
	s.lathe(o, [[0.001, 0], [r, 0.004], [r, h * 0.62], [r * 0.45, h * 0.80], [r * 0.40, h * 0.84]], 10, S.GLOSS, c)
	s.tube(o + Vector3(0, h * 0.84, 0), o + Vector3(0, h, 0), r * 0.46, r * 0.44, 8, S.GLOSS, cap, true)
	if label.a > 0: s.tube(o + Vector3(0, h * 0.16, 0), o + Vector3(0, h * 0.5, 0), r * 1.03, r * 1.03, 10, S.GLOSS, label)

func pump(x: float, y: float, z: float, r: float, h: float, c: Color, cap: Color) -> void:
	bottle(x, y, z, r, h, c, cap)
	s.tube(Vector3(x, y + h, z), Vector3(x, y + h + 0.03, z), 0.005, 0.005, 6, S.GLOSS, cap)
	s.box(x - 0.03, y + h + 0.03, z - 0.009, x + 0.012, y + h + 0.042, z + 0.009, S.GLOSS, cap)

func jar(x: float, y: float, z: float, r: float, h: float, c: Color, cap: Color) -> void:
	s.tube(Vector3(x, y, z), Vector3(x, y + h * 0.8, z), r, r, 12, S.GLOSS, c, true)
	s.tube(Vector3(x, y + h * 0.8, z), Vector3(x, y + h, z), r * 1.03, r * 1.03, 12, S.GLOSS, cap, true)

func basin(o: Vector3, r: float, h: float, c: Color, inner := Color(0, 0, 0, 0)) -> void:
	s.lathe(o, [[0.001, 0.004], [r * 0.72, 0], [r * 0.98, h * 0.94], [r * 1.06, h], [r * 1.04, h * 0.97]], 24, S.GLOSS, c)
	s.lathe(o, [[r * 0.94, h * 0.95], [r * 0.69, 0.012], [0.001, 0.014]], 24, S.GLOSS, c if inner.a == 0 else inner)

func slipper(x: float, z: float, yaw: float, c: Color) -> void:
	s.at(x, 0, z, yaw)
	s.ell(Vector3(0, 0.014, 0), Vector3(0.048, 0.014, 0.135), 12, 4, S.GLOSS, c)
	s.ell(Vector3(0, 0.032, 0.045), Vector3(0.05, 0.034, 0.065), 12, 6, S.GLOSS, S.dim(c, 0.85))
	s.pop()

## 开关底座、插座
func socket(o: Vector3, face: String, w := 0.086) -> void:
	var n: Vector3 = {s = Vector3.BACK, n = Vector3.FORWARD, e = Vector3.RIGHT, w = Vector3.LEFT}[face]
	var t := Vector3(absf(n.z), 0, absf(n.x)) * w / 2 + Vector3(0, w / 2, 0) + n.abs() * 0.006
	s.box(o.x - t.x, o.y - t.y, o.z - t.z, o.x + t.x, o.y + t.y, o.z + t.z, S.GLOSS, WHITE)

## 套着花椅套的餐椅，脸朝 +z
func chair(x: float, z: float, yaw: float) -> void:
	s.at(x, 0, z, yaw)
	for q in [[-0.17, -0.17], [0.17, -0.17], [-0.17, 0.17], [0.17, 0.17]]: s.tube(Vector3(q[0] * 1.08, 0, q[1] * 1.08), Vector3(q[0], 0.44, q[1]), 0.013, 0.018, 8, S.WOOD, Color("4a2a20"))
	s.box(-0.2, 0.42, -0.2, 0.2, 0.46, 0.2, S.CLOTH, Color("cdbfa4"))
	surface(8, 8, func(u: float, v: float) -> Vector3: return Vector3((u - 0.5) * 0.43, 0.465 + 0.03 * sin(u * PI) * sin(v * PI), (v - 0.5) * 0.43), Vector3.UP, S.CLOTH, WHITE, "chair")
	for q in [[Vector3(-0.215, 0.465, 0.215), Vector3.RIGHT, Vector3.BACK], [Vector3(0.215, 0.465, 0.215), Vector3.FORWARD, Vector3.RIGHT], [Vector3(-0.215, 0.465, -0.215), Vector3.BACK, Vector3.LEFT]]:
		drape(q[0], q[1], 0.43, 0.13, 4, 0.008, q[2], "frill")
	for k: float in [-0.17, 0.17]: s.tube(Vector3(k, 0.44, -0.19), Vector3(k, 0.9, -0.27), 0.015, 0.013, 8, S.WOOD, Color("4a2a20"))
	for side: float in [1.0, -1.0]:
		surface(6, 8, func(u: float, v: float) -> Vector3: return Vector3((u - 0.5) * 0.41, 0.93 - v * 0.42, -0.275 + v * 0.07 + side * (0.016 + 0.014 * sin(u * PI))), Vector3.BACK * side, S.CLOTH, WHITE, "chair")
	drape(Vector3(-0.205, 0.53, -0.18), Vector3.RIGHT, 0.41, 0.07, 4, 0.006, Vector3.BACK, "frill")
	s.pop()

## 一盆植物：绿萝垂下来，别的一丛
func pot(o: Vector3, r: float, h: float, c: Color) -> void:
	s.lathe(o, [[r * 0.72, 0], [r, h * 0.92], [r * 1.1, h * 0.93], [r * 1.1, h], [r * 0.9, h], [r * 0.85, h * 0.85], [0.001, h * 0.85]], 16, S.GLOSS, c)

func ivy(o: Vector3, n: int, r: float) -> void:
	for i in n:
		var a := s.rnd(0, TAU)
		var e := s.rnd(0.2, 1.0)
		var p := o + Vector3(cos(a) * r * e * 0.6, s.rnd(0.02, 0.17) * (1.2 - e), sin(a) * r * e * 0.6)
		s.tube(o, p, 0.002, 0.0016, 3, S.LEAF, Color("5f7f3a"))
		s.leaf(p, Vector3(cos(a), s.rnd(-0.5, 0.3), sin(a)), s.rnd(0.07, 0.11), s.rnd(0.06, 0.085), s.vary(Color("447a33"), 0.25), 0.0, 1)

func vine(pts: Array) -> void:
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		s.tube(a, b, 0.0025, 0.0025, 4, S.LEAF, Color("6a7f3c"))
		for k in maxi(1, roundi(a.distance_to(b) / 0.055)):
			var p := a.lerp(b, s.rf())
			s.leaf(p, Vector3(s.rnd(-1, 1), s.rnd(-1.1, 0.0), s.rnd(0.1, 1)), s.rnd(0.06, 0.1), s.rnd(0.05, 0.075), s.vary(Color("447a33"), 0.25), 0.0, 1)

## 会发光的灯具：s 里画的全部算灯罩，k 是多亮
func glowing(q: Shaper, k: float) -> void:
	var u: PackedVector2Array = q.surf.solid.u
	u.fill(Vector2(k, 0))
	q.surf.solid.u = u

# ───────── 楼的外面 ─────────
## 四面墙各有一个自己的坐标：x 沿着墙，z 朝外
func _side(nm: String) -> Transform3D:
	match nm:
		"n": return Transform3D(Basis(Vector3.LEFT, Vector3.UP, Vector3.FORWARD), Vector3(X1, 0, Z0))
		"w": return Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), Vector3(X0, 0, Z0))
		"e": return Transform3D(Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT), Vector3(X1, 0, Z1))
	return Transform3D(Basis.IDENTITY, Vector3(X0, 0, Z1))

## 别人家的窗：凹进去的玻璃和白框。lit 是晚上多亮
func _pane(a: float, b: float, y0: float, y1: float, depth: float, lit: float) -> void:
	var warm := s.vary(Color("ffc98c") if s.rf() < 0.6 else Color("e8eeff"), 0.06)
	var uv := PackedVector2Array([Vector2(lit, 0), Vector2(lit, 0), Vector2(lit * 0.8, 0), Vector2(lit * 0.8, 0)])
	s.quad(Vector3(a, y0, -depth), Vector3(b, y0, -depth), Vector3(b, y1, -depth), Vector3(a, y1, -depth), Vector3.BACK, S.GLOW, warm, uv)
	for q in [[a, y0, a, y1], [b, y0, b, y1], [a, y0, b, y0], [a, y1, b, y1], [(a + b) / 2, y0, (a + b) / 2, y1], [a, lerpf(y0, y1, 0.68), b, lerpf(y0, y1, 0.68)]]:
		s.box(q[0] - 0.03, q[1] - 0.03, -depth, q[2] + 0.03, q[3] + 0.03, -depth + 0.03, S.GLOSS, WHITE, {nz = null})

func _facade(nm: String, length: float, holes: Array) -> void:
	s.push(_side(nm))
	var y0 := floor_y(2) - 0.2
	var y1 := floor_y(FLOORS + 1) + 0.9
	var u := 0.0
	for i in holes.size() + 1:
		var e: float = holes[i][0] if i < holes.size() else length
		s.quad(Vector3(u, y0, 0), Vector3(e, y0, 0), Vector3(e, y1, 0), Vector3(u, y1, 0), Vector3.BACK, S.PAINT, FACE)
		if i == holes.size(): break
		var h: Array = holes[i]
		u = h[1]
		var from := y0
		for f in range(2, FLOORS + 1):
			var y := floor_y(f)
			s.quad(Vector3(h[0], from, 0), Vector3(h[1], from, 0), Vector3(h[1], y + h[2], 0), Vector3(h[0], y + h[2], 0), Vector3.BACK, S.PAINT, FACE)
			from = y + h[3]
			if f == HOME_FLOOR and h.size() > 4: continue
			var d := 0.12
			s.quad(Vector3(h[0], y + h[2], -d), Vector3(h[1], y + h[2], -d), Vector3(h[1], y + h[2], 0), Vector3(h[0], y + h[2], 0), Vector3.UP, S.PAINT, FACE)
			s.quad(Vector3(h[0], from, -d), Vector3(h[1], from, -d), Vector3(h[1], from, 0), Vector3(h[0], from, 0), Vector3.DOWN, S.PAINT, FACE)
			for q in [[h[0], 1.0], [h[1], -1.0]]: s.quad(Vector3(q[0], y + h[2], -d), Vector3(q[0], y + h[2], 0), Vector3(q[0], from, 0), Vector3(q[0], from, -d), Vector3(q[1], 0, 0), S.PAINT, FACE)
			_pane(h[0], h[1], y + h[2], from, d, s.rnd(0.5, 1.1) if s.rf() < 0.42 else 0.0)
			if h[2] > 0.5 and s.rf() < 0.22:  # 空调外机
				s.box(h[0] + 0.1, y + 0.12, 0, h[0] + 0.9, y + 0.66, 0.32, S.GLOSS, Color("cfcfc8"))
				s.tube(Vector3(h[0] + 0.42, y + 0.39, 0.32), Vector3(h[0] + 0.42, y + 0.39, 0.33), 0.21, 0.21, 16, S.GLOSS, Color("6d7072"), true)
		s.quad(Vector3(h[0], from, 0), Vector3(h[1], from, 0), Vector3(h[1], y1, 0), Vector3(h[0], y1, 0), Vector3.BACK, S.PAINT, FACE)
	s.pop()

## 封起来的阳台，一层摞一层；home_floor 那层留给家里自己画玻璃
func _balconies(nm: String, a: float, b: float, home_floor: int) -> void:
	s.push(_side(nm))
	for f in range(1, FLOORS + 1):
		var y := floor_y(f)
		s.box(a, y - 0.16, 0, b, y, 1.3, S.PAINT, Color("b9b2a4"))
		for q in [[a, 1.2, b, 1.3], [a, 0.0, a + 0.1, 1.2], [b - 0.1, 0.0, b, 1.2]]: s.box(q[0], y, q[1], q[2], y + 0.9, q[3], S.PAINT, FACE)
		for x: float in [a, lerpf(a, b, 0.333), lerpf(a, b, 0.667), b - 0.06]: s.box(x, y + 0.9, 1.22, x + 0.06, y + FH - 0.16, 1.28, S.GLOSS, WHITE)
		s.box(a, y + 2.0, 1.22, b, y + 2.05, 1.28, S.GLOSS, WHITE)
		if f == home_floor: continue
		var lit := s.rnd(0.25, 0.7) if s.rf() < 0.38 else 0.0
		var warm := Color("ffcf9a")
		var uv := PackedVector2Array([Vector2(lit, 0), Vector2(lit, 0), Vector2(lit, 0), Vector2(lit, 0)])
		for q in [[Vector3(a, 0, 1.24), Vector3(b, 0, 1.24), Vector3.BACK], [Vector3(a + 0.02, 0, 0), Vector3(a + 0.02, 0, 1.24), Vector3.LEFT], [Vector3(b - 0.02, 0, 1.24), Vector3(b - 0.02, 0, 0), Vector3.RIGHT]]:
			var lo := Vector3(0, y + 0.9, 0)
			var hi := Vector3(0, y + FH - 0.16, 0)
			s.quad(q[0] + lo, q[1] + lo, q[1] + hi, q[0] + hi, q[2], S.GLOW, warm, uv)
	var roof := floor_y(FLOORS + 1)
	s.box(a, roof - 0.16, 0, b, roof, 1.3, S.PAINT, Color("b9b2a4"))
	s.pop()

func _building() -> void:
	s = S.new(91)
	# 每个窗洞是 [起, 止, 窗台, 窗顶, 是不是家里的]。北墙从东往西数，把平面图的 x 换过去
	var north := [[25.6, 27.2, 0.9, 2.3], [22.9, 23.4, 0.9, 2.3], [19.4, 21.2, 0.0, 2.2], [16.4, 17.6, 0.9, 2.3], [13.2, 14.6, 0.9, 2.3],
		[10.35, 10.85, 1.05, 2.2, true], [8.95, 9.4, 1.05, 2.2, true], [7.1, 7.6, 1.05, 2.2, true], [3.45, 5.55, 0.0, 2.2, true]]
	_facade("n", X1 - X0, north.map(func(q): return [X1 - q[1], X1 - q[0]] + q.slice(2)))
	_facade("w", Z1 - Z0, [[0.94, 2.64, 0.75, 2.2, true], [5.9, 7.4, 0.9, 2.3], [10.4, 12.0, 0.9, 2.3]])
	_facade("e", Z1 - Z0, [[2.0, 3.6, 0.9, 2.3], [6.4, 7.0, 0.9, 2.3], [10.6, 12.2, 0.9, 2.3]])
	_facade("s", X1 - X0, [[1.6, 3.4, 0.9, 2.3], [5.2, 7.4, 0.0, 2.2], [9.4, 11.0, 0.9, 2.3], [13.8, 15.2, 0.9, 2.3], [18.2, 19.8, 0.9, 2.3], [22.0, 24.2, 0.0, 2.2], [26.0, 27.8, 0.9, 2.3]])
	_balconies("n", X1 - 6.27, X1 - 2.92, HOME_FLOOR)
	_balconies("n", X1 - 21.95, X1 - 18.65, 0)
	_balconies("s", 4.6, 8.0, 0)
	_balconies("s", 21.4, 24.8, 0)
	# 一层的石头墙裙；北面正中留单元门
	var y2 := floor_y(2) - 0.2
	for q in [["w", 0.0, Z1 - Z0], ["e", 0.0, Z1 - Z0], ["s", 0.0, X1 - X0], ["n", 0.0, X1 - 10.6], ["n", X1 - 9.0, X1 - X0]]:
		s.push(_side(q[0]))
		s.quad(Vector3(q[1], 0, 0.03), Vector3(q[2], 0, 0.03), Vector3(q[2], y2, 0.03), Vector3(q[1], y2, 0.03), Vector3.BACK, S.PLASTER, BASE)
		s.box(q[1], y2 - 0.08, 0, q[2], y2, 0.08, S.PAINT, Color("b9b2a4"))
		var n := int((q[2] - q[1]) / 4.2)
		for i in n:
			var c := lerpf(q[1], q[2], (i + 0.5) / n)
			if q[0] == "n" and absf(X1 - c - 10) < 4.2: continue
			_pane(c - 0.7, c + 0.7, G + 0.9, G + 2.2, -0.035, s.rnd(0.5, 1.0) if s.rf() < 0.4 else 0.0)
		s.pop()
	s.push(_side("n"))
	s.quad(Vector3(X1 - 10.6, G + 2.3, 0.03), Vector3(X1 - 9.0, G + 2.3, 0.03), Vector3(X1 - 9.0, y2, 0.03), Vector3(X1 - 10.6, y2, 0.03), Vector3.BACK, S.PLASTER, BASE)
	s.pop()
	# 楼顶
	var r := floor_y(FLOORS + 1)
	s.quad(Vector3(X0, r, Z0), Vector3(X1, r, Z0), Vector3(X1, r, Z1), Vector3(X0, r, Z1), Vector3.UP, S.CONCRETE, Color("7c7870"))
	for q in [[X0, Z0, X1, Z0 + 0.2], [X0, Z1 - 0.2, X1, Z1], [X0, Z0, X0 + 0.2, Z1], [X1 - 0.2, Z0, X1, Z1]]:
		s.box(q[0], r, q[1], q[2], r + 0.9, q[3], S.PAINT, FACE, {ny = null, pz = [S.PAINT, FACE]})
	s.box(8.6, r, 4.4, 14.2, r + 3.2, 9.0, S.PAINT, FACE)
	# 门前的台子、雨棚
	s.box(X0, 0, -4.6, X1, 0.1, Z0, S.PAVE, Color("8f887c"))
	s.col(X0, -0.3, -4.6, X1, 0.1, Z0)
	s.box(8.2, 2.62, -1.9, 11.4, 2.78, Z0, S.PAINT, Color("b9b2a4"))
	s.box(8.2, 2.50, -1.92, 11.4, 2.84, -1.86, S.GLOSS, Color("6c2420"))
	for x: float in [8.35, 11.25]: s.tube(Vector3(x, 0.1, -1.75), Vector3(x, 2.62, -1.75), 0.06, 0.06, 12, S.CHROME, Color("a9adb0"))
	# 碰撞：楼里不能走的地方是实心的
	var low := floor_y(HOME_FLOOR) - 0.2
	for q in [[X0, 0, Z0, 7.0, low, Z1], [12.4, 0, Z0, X1, low, Z1], [7.0, 0, 7.4, 12.4, low, Z1], [7.0, 0, 5.43, 9.6, low, 7.4], [11.8, 0, 5.43, 12.4, low, 7.4], [7.0, G + 2.7, Z0, 12.4, low, 5.43],
			[2.92, 0, -1.54, 6.27, low, Z0], [18.65, 0, -1.54, 21.95, r, Z0], [4.36, 0, Z1, 7.76, r, Z1 + 1.3], [21.16, 0, Z1, 24.56, r, Z1 + 1.3]]: s.col(q[0], q[1], q[2], q[3], q[4], q[5])
	var y := floor_y(HOME_FLOOR)
	for q in [[11.66, Z0, X1, 3.59], [17.5, 3.59, X1, Z1], [X0, 3.59, 4.5, Z1], [4.5, 5.43, 9.6, Z1], [11.8, 5.43, 17.5, Z1], [9.6, 7.4, 11.8, Z1]]: s.col(q[0], low, q[1], q[2], y + 2.75, q[3])
	s.col(X0, y + 2.75, Z0, X1, r, Z1)
	s.col(2.92, y + 2.79, -1.54, 6.27, r, Z0)
	s.col(8.6, r, 4.4, 14.2, r + 3.2, 9.0)
	_put(root_node, "楼", s, PLAN)

# ───────── 一层门厅、13 层楼道 ─────────
func _flat_door(x: float, z: float, yaw: float) -> void:  # 别人家的防盗门，打不开
	s.at(x, 0, z, yaw)
	s.box(-0.56, 0, 0, 0.56, 2.12, 0.05, S.GLOSS, Color("3a2a22"))
	_entry_leaf(-0.5, 0.0, 0.06, 1.0, 2.06)
	s.tube(Vector3(0.4, 1.0, 0.07), Vector3(0.4, 1.0, 0.12), 0.012, 0.012, 8, S.CHROME, Color("c9b27c"))
	s.box(0.28, 0.985, 0.11, 0.41, 1.015, 0.13, S.CHROME, Color("c9b27c"))
	s.pop()

## 防盗门的板面：两块凸起的门芯板，画在 z 这个面上朝 +z
func _entry_leaf(x: float, y: float, z: float, w: float, h: float, side := 1.0) -> void:
	var c := Color("5e2016")
	var dark := Color("1f0c0a")
	s.box(x, y, minf(z, z + side * 0.004), x + w, y + h, maxf(z, z + side * 0.004), S.GLOSS, c)
	var a := x + w * 0.14
	var b := x + w * 0.86
	var n := Vector3(0, 0, side)
	for q in [[0.10, 0.34, false], [0.42, 0.86, true]]:
		for k in [[0.0, 0.010, dark], [0.035, 0.018, Color("6d2719")]]:
			var i: float = k[0]
			var zz: float = z + side * k[1]
			var lo: float = y + h * q[0] + i
			var hi: float = y + h * q[1] - i
			s.quad(Vector3(a + i, lo, zz), Vector3(b - i, lo, zz), Vector3(b - i, hi, zz), Vector3(a + i, hi, zz), n, S.GLOSS, k[2])
			if not q[2]: continue
			for j in 12:  # 上边拱起来
				var u0 := j / 12.0
				var u1 := (j + 1) / 12.0
				var h0: float = hi + 0.085 * pow(sin(u0 * PI), 1.6) * w
				var h1: float = hi + 0.085 * pow(sin(u1 * PI), 1.6) * w
				s.quad(Vector3(lerpf(a + i, b - i, u0), hi, zz), Vector3(lerpf(a + i, b - i, u1), hi, zz), Vector3(lerpf(a + i, b - i, u1), h1, zz), Vector3(lerpf(a + i, b - i, u0), h0, zz), n, S.GLOSS, k[2])

func _ground_floor() -> void:
	s = S.new(92)
	var h := 2.6
	var tile := [S.WALL_TILE, Color("cfc6b6")]
	s.solid_box(7.0, -0.2, Z0, 12.4, 0, 5.43, S.FLOOR_TILE, Color("b9b0a0"))
	s.box(7.0, h, Z0, 12.4, h + 0.1, 5.43, S.PAINT, CEIL)
	s.wall_x(7.0, 12.4, -0.12, 0.24, 0, h, [[9.0, 10.6, 0, 2.3]], S.PAINT, WHITE, {nz = null, pz = tile})
	s.wall_x(7.0, 12.4, 5.31, 0.24, 0, h, [[10.23, 11.17, 0, 2.12]], S.PAINT, WHITE, {nz = tile})
	s.wall_z(0, 5.19, 6.95, 0.1, 0, h, [], S.PAINT, WHITE, {px = tile})
	s.wall_z(0, 5.19, 12.45, 0.1, 0, h, [], S.PAINT, WHITE, {nx = tile})
	_lift_trim("f1")
	# 信箱、告示、安全出口、楼梯间的防火门
	for i in 6:
		for j in 4:
			s.box(12.28, 0.8 + j * 0.24, 1.0 + i * 0.3, 12.4, 1.03 + j * 0.24, 1.29 + i * 0.3, S.GLOSS, Color("3f6f5c"))
			s.box(12.275, 0.95 + j * 0.24, 1.07 + i * 0.3, 12.28, 0.965 + j * 0.24, 1.22 + i * 0.3, S.PLAIN, INK)
	card(Vector3(7.02, 1.55, 2.4), 0.9, 0.62, "notice", "e")
	_fire_door(7.9, 5.19)
	for x: float in [9.0, 10.55]: s.box(x, 0, -0.2, x + 0.05, 2.3, -0.06, S.CHROME, Color("8d9194"))
	s.box(9.0, 2.25, -0.2, 10.6, 2.3, -0.06, S.CHROME, Color("8d9194"))
	_put(root_node, "单元门厅", s, PLAN + Vector3(0, G, 0))
	var leaves: Array[Door] = []
	for right in 2:
		s = S.new(93)
		var w := 0.76
		for q in [[0, 0, 0.07, 2.22], [w - 0.07, 0, w, 2.22], [0, 0, w, 0.28], [0, 2.12, w, 2.22], [0, 1.02, w, 1.08]]: s.box(q[0], q[1], -0.025, q[2], q[3], 0.025, S.CHROME, Color("8d9194"))
		s.glass(Vector3(0.07, 0.28, 0), Vector3(w - 0.07, 0.28, 0), Vector3(w - 0.07, 2.12, 0), Vector3(0.07, 2.12, 0), Vector3.BACK)
		for z: float in [-0.06, 0.06]: s.tube(Vector3(w - 0.12, 0.85, z), Vector3(w - 0.12, 1.35, z), 0.014, 0.014, 8, S.CHROME, Color("c4c8ca"), true)
		var d := _door(root_node, "单元门" + ("东" if right else "西"), "单元门", PLAN + Vector3(10.55 if right else 9.05, G, -0.12), 180.0 if right else 0.0, w, 2.22, 95.0 if right else -95.0, "楼门")
		leaves.append(d)
	leaves[0].other_leaf = leaves[1]
	leaves[1].other_leaf = leaves[0]

func _fire_door(x: float, z: float) -> void:
	s.box(x - 0.55, 0, z - 0.04, x + 0.55, 2.14, z, S.GLOSS, Color("7b7f7a"))
	for k: float in [-0.5, 0.01]: s.box(x + k, 0.01, z - 0.06, x + k + 0.49, 2.08, z - 0.04, S.GLOSS, Color("8f3a2c"))
	s.box(x + 0.08, 1.0, z - 0.12, x + 0.42, 1.04, z - 0.08, S.CHROME, Color("a9adb0"))
	card(Vector3(x, 2.3, z - 0.01), 0.4, 0.15, "exit", "n", Color(0.3, 0.7, 1))

## 电梯口的不锈钢门套、楼层牌
func _lift_trim(sign_name: String) -> void:
	for q in [[10.13, 0.0, 10.23, 2.22], [11.17, 0.0, 11.27, 2.22], [10.13, 2.12, 11.27, 2.22]]: s.box(q[0], q[1], 5.17, q[2], q[3], 5.43, S.CHROME, Color("a9adb0"))
	s.box(10.13, -0.002, 5.19, 11.27, 0.004, 5.445, S.CHROME, Color("8d9194"))
	card(Vector3(9.75, 1.75, 5.18), 0.3, 0.3, sign_name, "n", Color(0.5, 0, 1))
	s.box(10.5, 2.28, 5.15, 10.9, 2.44, 5.19, S.GLOSS, INK)

func _corridor() -> void:
	s = S.new(94)
	var h := TOP
	var paint := [S.PAINT, Color("d9dad6")]
	s.solid_box(4.5, -0.2, 3.35, 17.5, 0, 5.43, S.FLOOR_TILE, Color("c6bda9"))
	s.solid_box(4.5, h, 3.35, 17.5, h + 0.07, 5.43, S.PAINT, CEIL)
	# 北墙的西半截就是家的南墙，在 _walls 里
	s.wall_x(9.42, 17.5, 3.47, 0.24, 0, h, [], S.PAINT, WHITE, {pz = paint})
	s.wall_x(4.5, 17.5, 5.31, 0.24, 0, h, [[10.23, 11.17, 0, 2.12]], S.PAINT, WHITE, {nz = paint})
	s.wall_z(3.59, 5.19, 4.55, 0.1, 0, h, [], S.PAINT, WHITE, {px = paint})
	s.wall_z(3.59, 5.19, 17.45, 0.1, 0, h, [], S.PAINT, WHITE, {nx = paint})
	for q in [[4.6, 3.59, 7.0, 3.602], [8.3, 3.59, 17.4, 3.602], [4.6, 5.178, 10.13, 5.19], [11.27, 5.178, 17.4, 5.19]]: s.box(q[0], 0, q[1], q[2], 0.1, q[3], S.GLOSS, Color("5b5148"))
	_lift_trim("f13")
	_fire_door(13.0, 5.19)
	_flat_door(14.6, 3.59, 0)
	_flat_door(15.6, 5.19, PI)
	_flat_door(6.3, 5.19, PI)
	_flat_door(4.6, 4.4, PI / 2)
	_flat_door(17.4, 4.4, -PI / 2)
	# 家门口的地垫、消火栓
	s.box(7.2, 0, 3.72, 8.1, 0.012, 4.22, S.CLOTH, Color("7c2a24"))
	s.box(11.7, 0.75, 5.14, 12.3, 1.65, 5.19, S.GLOSS, Color("b32a20"))
	s.box(11.75, 0.95, 5.13, 12.25, 1.6, 5.14, S.GLOSS, Color("7d878c"))
	_put(root_node, "楼道", s, PLAN + Vector3(0, floor_y(HOME_FLOOR), 0))

# ───────── 电梯 ─────────
func _audio(nm: String, file: String, db: float, play := false) -> AudioStreamPlayer3D:
	var a := AudioStreamPlayer3D.new()
	a.name = nm
	a.stream = load("res://资源/声音/%s.wav" % file)
	a.volume_db = db
	a.max_distance = 14.0
	a.autoplay = play
	return a

func _body(nm: String, layer: int, boxes: Array) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = nm
	b.collision_layer = layer
	b.collision_mask = 0
	for q in boxes:
		var cs := CollisionShape3D.new()
		cs.name = "形状"
		var bs := BoxShape3D.new()
		bs.size = Vector3(q[3] - q[0], q[4] - q[1], q[5] - q[2])
		cs.shape = bs
		cs.position = Vector3(q[0] + q[3], q[1] + q[4], q[2] + q[5]) / 2
		b.add_child(cs, true)
	return b

func _label(o: Vector3, yaw: float, size: int) -> Label3D:
	var l := Label3D.new()
	l.name = "楼层显示"
	l.text = "1"
	l.font = load("res://资源/字体.tres")
	l.font_size = size
	l.pixel_size = 0.001
	l.modulate = Color(1.0, 0.45, 0.16)
	l.outline_size = 0
	l.position = o
	l.rotation.y = yaw
	return l

## 一对往两边开的梯门。z 是门板的位置
func _lift_doors(nm: String, z: float) -> Node3D:
	var n := Node3D.new()
	n.name = nm
	for side in 2:
		s = S.new(95)
		var a := 0.002 if side else -0.47
		s.box(a, 0.006, z - 0.014, a + 0.468, 2.11, z + 0.014, S.CHROME, Color("b4b8bb"))
		var mi := s.build("右" if side else "左")
		mi.mesh = _save(mi.mesh, nm + mi.name)
		n.add_child(mi)
	n.add_child(_body("挡", 1, [[-0.5, 0, z - 0.03, 0.5, 2.12, z + 0.03]]))
	return n

func _button(parent: Node3D, nm: String, text: String, stop: int, o: Vector3, face: String, picture: String, lift: Node3D) -> void:
	var b := _body(nm, 2, [[-0.045, -0.045, -0.02, 0.045, 0.045, 0.02]])
	b.set_script(load("res://脚本/电梯按钮.gd"))
	b.text = text
	b.stop = stop
	b.lift = lift
	b.position = o
	b.rotation.y = {s = 0.0, n = PI, e = PI / 2, w = -PI / 2}[face]
	s = S.new(96)
	s.tube(Vector3.ZERO, Vector3(0, 0, 0.012), 0.034, 0.032, 20, S.CHROME, Color("d2d5d8"), true)
	card(Vector3(0, 0, 0.0125), 0.04, 0.04, picture, "s", Color(0.4, 0.45, 1))
	var mi := s.build("面")
	mi.mesh = _save(mi.mesh, "按钮_" + picture)
	b.add_child(mi)
	b.add_child(_audio("声音", "click", -10))
	parent.add_child(b)

func _lift() -> void:
	var lift := Node3D.new()
	lift.name = "电梯"
	lift.set_script(load("res://脚本/电梯.gd"))
	lift.position = PLAN + Vector3(10.7, G, 6.3)
	lift.stops = [0.0, (HOME_FLOOR - 1) * FH] as Array[float]
	lift.floors = [1, HOME_FLOOR] as Array[int]
	root_node.add_child(lift)
	var steel := Color("a6aaad")
	s = S.new(97)
	s.box(-0.9, -0.08, -0.86, 0.9, 0, 0.8, S.FLOOR_TILE, Color("8f877a"))
	s.box(-0.9, 2.3, -0.86, 0.9, 2.4, 0.8, S.GLOSS, Color("c9cccd"))
	s.box(-0.9, 0, 0.75, 0.9, 2.3, 0.8, S.CHROME, steel)
	for k: float in [-0.9, 0.85]:
		s.box(k, 0, -0.75, k + 0.05, 2.3, 0.75, S.CHROME, steel)
		for z: float in [-0.25, 0.25]: s.box(k - 0.002, 0.06, z - 0.003, k + 0.052, 2.3, z + 0.003, S.PLAIN, Color("55585a"))
	for q in [[-0.9, 0.0, -0.47, 2.3], [0.47, 0.0, 0.9, 2.3], [-0.47, 2.11, 0.47, 2.3]]: s.box(q[0], q[1], -0.78, q[2], q[3], -0.74, S.CHROME, steel)
	for x: float in [-0.3, 0.3]: s.box(x - 0.003, 0.06, 0.747, x + 0.003, 2.3, 0.75, S.PLAIN, Color("55585a"))
	s.tube(Vector3(-0.78, 0.92, 0.69), Vector3(0.78, 0.92, 0.69), 0.018, 0.018, 12, S.CHROME, Color("d2d5d8"), true)
	for x: float in [-0.6, 0.6]: s.tube(Vector3(x, 0.92, 0.69), Vector3(x, 0.92, 0.75), 0.012, 0.012, 8, S.CHROME, Color("d2d5d8"))
	s.box(0.835, 0.75, -0.66, 0.852, 1.65, -0.40, S.CHROME, Color("c4c8ca"))     # 选层的面板
	s.box(0.83, 1.46, -0.61, 0.836, 1.58, -0.45, S.GLOSS, INK)
	s.box(-0.16, 2.14, -0.742, 0.16, 2.26, -0.735, S.GLOSS, INK)
	card(Vector3(-0.848, 1.45, 0.0), 0.42, 0.29, "notice", "e")
	var car := _body("轿厢", 1, [[-0.9, -0.1, -0.86, 0.9, 0, 0.8], [-0.9, 2.3, -0.86, 0.9, 2.4, 0.8], [-0.9, 0, 0.75, 0.9, 2.3, 0.85], [-0.95, 0, -0.8, -0.85, 2.3, 0.8], [0.85, 0, -0.8, 0.95, 2.3, 0.8],
		[-0.9, 0, -0.78, -0.47, 2.3, -0.74], [0.47, 0, -0.78, 0.9, 2.3, -0.74]])
	lift.add_child(car)
	var mi := s.build("箱体")
	mi.mesh = _save(mi.mesh, "轿厢")
	car.add_child(mi)
	car.add_child(_lift_doors("轿门", -0.80))
	car.add_child(_audio("运行声", "lift", -9))
	car.add_child(_audio("到站声", "ding", -8))
	car.add_child(_label(Vector3(0.828, 1.52, -0.53), -PI / 2, 78))
	var up := _label(Vector3(0, 2.2, -0.733), 0, 78)
	up.name = "楼层显示2"
	car.add_child(up)
	_button(car, "按钮13", "按 13 层", 1, Vector3(0.832, 1.27, -0.53), "w", "b13", lift)
	_button(car, "按钮1", "按 1 层", 0, Vector3(0.832, 1.10, -0.53), "w", "b1", lift)
	for i in 2:
		var n := _lift_doors("层门%d" % lift.floors[i], -0.845)
		n.position.y = lift.stops[i]
		lift.add_child(n)
		var l := _label(Vector3(0, 2.36, -1.152), PI, 110)
		n.add_child(l)
		_button(n, "叫梯", "叫电梯", i, Vector3(0.75, 1.12, -1.115), "n", "down" if i else "up", lift)
	s = S.new(98)
	s.box(-0.5, 2.285, -0.35, 0.5, 2.299, 0.4, S.GLOW, Color("f3f5ff"))
	glowing(s, 2.4)
	_lamp(car, "轿厢灯", s, Vector3.ZERO, Vector3(0, 2.1, 0.05), Color(0.95, 0.97, 1), 0.9, 3.2, false)

# ───────── 家里的墙、地、顶、窗 ─────────
func _walls() -> void:
	s = S.new(1)
	var paint := [S.PAINT, WALL]
	var tile := [S.WALL_TILE, TILE]
	var n := {nz = null}
	# 外墙：北、西。外皮由 _facade 画
	s.wall_x(X0, 6.23, -0.12, 0.24, 0, TOP, [[3.45, 4.25, 0, 2.2], [4.25, 5.55, 0.9, 2.2]], S.PAINT, WHITE, n.merged({pz = paint}))
	s.wall_x(6.23, 8.19, -0.12, 0.24, 0, TOP, [[7.1, 7.6, 1.05, 2.2]], S.WALL_TILE, WHITE, n.merged({pz = tile}))
	s.wall_x(8.19, 11.66, -0.12, 0.24, 0, TOP, [[8.95, 9.4, 1.05, 2.2], [10.35, 10.85, 1.05, 2.2]], S.WALL_TILE, WHITE, n.merged({pz = tile}))
	s.wall_z(0, 3.59, -0.12, 0.24, 0, TOP, [[0.7, 2.4, 0.75, 2.2]], S.PAINT, WHITE, {nx = null, px = paint})
	# 南墙：卧室、客厅、门厅，开着入户门；南面朝楼道
	s.wall_x(0, 9.42, 3.47, 0.24, 0, TOP, [[7.05, 8.25, 0, 2.06]], S.PAINT, WHITE, {nz = paint, pz = [S.PAINT, Color("d9dad6")]})
	# 隔墙
	s.wall_z(0, 3.35, 2.96, 0.12, 0, TOP, [[2.38, 3.22, 0, 2.05]], S.PAINT, WALL)
	s.wall_z(0, 1.88, 6.23, 0.12, 0, TOP, [], S.PAINT, WALL, {px = tile})
	s.wall_x(6.17, 8.24, 1.94, 0.12, 0, TOP, [[6.94, 7.69, 0, 2.05]], S.PAINT, WALL, {nz = tile})
	s.wall_z(0, 1.88, 8.19, 0.10, 0, TOP, [], S.WALL_TILE, TILE)
	s.wall_x(8.24, 9.42, 1.94, 0.12, 0, TOP, [[8.36, 9.16, 0, 2.05]], S.PAINT, WALL, {nz = tile})
	s.wall_z(2.0, 3.35, 9.36, 0.12, 0, TOP, [], S.PAINT, WALL, {px = tile})
	s.wall_x(9.42, 11.66, 2.81, 0.12, 0, TOP, [], S.WALL_TILE, TILE)
	s.wall_z(0, 2.75, 11.60, 0.12, 0, TOP, [], S.WALL_TILE, TILE)
	s.solid_box(11.24, 0, 2.2, 11.54, LOW, 2.75, S.WALL_TILE, TILE)   # 厨房东南角的管道井
	for q in [[9.425, 1.995], [11.235, 2.195]]: s.tube(Vector3(q[0], 0, q[1]), Vector3(q[0], LOW, q[1]), 0.012, 0.012, 8, S.GLOSS, WHITE) # 阳角的白线条
	# 地、顶
	s.solid_box(X0, -0.2, Z0, 11.66, 0, 3.35, S.FLOOR_TILE, FLOOR, {nx = null, nz = null})
	s.col(X0, TOP, Z0, 11.66, TOP + 0.07, 3.59)
	s.quad(Vector3(0, TOP, 0), Vector3(9.36, TOP, 0), Vector3(9.36, TOP, 3.35), Vector3(0, TOP, 3.35), Vector3.DOWN, S.PAINT, CEIL)
	for q in [[6.29, 0, 8.14, 1.88], [8.24, 0, 11.54, 2.0], [9.42, 2.0, 11.54, 2.75]]: s.solid_box(q[0], LOW, q[1], q[2], LOW + 0.05, q[3], S.GLOSS, Color("dedbd4"))
	for x: float in [6.9, 7.5, 8.84, 9.44, 10.04, 10.64, 11.24]: s.box(x - 0.002, LOW - 0.001, 0, x + 0.002, LOW, 1.88, S.PLAIN, Color("8f8c86"))
	for z: float in [0.9]: s.box(6.29, LOW - 0.001, z - 0.002, 11.54, LOW, z + 0.002, S.PLAIN, Color("8f8c86"))
	for q in [[6.29, 0, 8.14, 0.03], [6.29, 0, 6.32, 1.88], [8.11, 0, 8.14, 1.88], [6.29, 1.85, 8.14, 1.88], [8.24, 0, 11.54, 0.03], [8.24, 0, 8.27, 1.88], [8.24, 1.85, 9.42, 1.88]]:
		s.box(q[0], LOW - 0.03, q[1], q[2], LOW, q[3], S.GLOSS, Color("dedbd4"))
	# 踢脚线
	var t := 0.012
	for q in [[0, 0, t, 3.35], [0, 0, 2.9, t], [0, 3.35 - t, 2.9, 3.35], [2.9 - t, 0, 2.9, 2.31], [3.02, 0, 3.02 + t, 2.31], [3.02, 0, 3.38, t], [5.62, 0, 6.17, t], [6.17 - t, 0, 6.17, 2.0], [6.17, 2.0, 6.87, 2.0 + t],
			[7.76, 2.0, 8.29, 2.0 + t], [9.3 - t, 2.0, 9.3, 2.95], [3.02, 3.35 - t, 6.97, 3.35]]: s.box(q[0], 0, q[1], q[2], 0.09, q[3], S.GLOSS, SKIRT)
	# 门套
	for q in [[6.94, 7.69, 1.88, 2.0], [8.36, 9.16, 1.88, 2.0]]: _casing_x(q[0], q[1], q[2], q[3])
	for q in [[2.38, 2.40], [3.20, 3.22]]: s.box(2.9, 0, q[0], 3.02, 2.05, q[1], S.GLOSS, FRAME)
	s.box(2.9, 2.03, 2.38, 3.02, 2.05, 3.22, S.GLOSS, FRAME)
	for x: float in [2.885, 3.02]:
		for q in [[2.31, 0, 2.38, 2.12], [3.22, 0, 3.29, 2.12], [2.31, 2.05, 3.29, 2.12]]: s.box(x, q[1], q[0], x + 0.015, q[3], q[2], S.GLOSS, FRAME)
	# 入户门：灰木纹门套，西边一小扇是固定的
	for q in [[6.97, 0, 7.05, 2.14], [8.25, 0, 8.33, 2.14], [6.97, 2.06, 8.33, 2.14]]: s.box(q[0], q[1], 3.335, q[2], q[3], 3.35, S.GREY_WOOD, Color("77746f"))
	for q in [[7.05, 7.065], [8.235, 8.25]]: s.box(q[0], 0, 3.35, q[1], 2.06, 3.50, S.GREY_WOOD, Color("77746f"))
	s.box(7.05, 2.045, 3.35, 8.25, 2.06, 3.50, S.GREY_WOOD, Color("77746f"))
	for q in [[7.05, 7.10], [8.20, 8.25]]: s.box(q[0], 0, 3.50, q[1], 2.06, 3.59, S.GLOSS, Color("3a1611"))
	s.box(7.05, 2.01, 3.50, 8.25, 2.06, 3.59, S.GLOSS, Color("3a1611"))
	s.solid_box(7.10, 0, 3.52, 7.40, 2.01, 3.57, S.GLOSS, Color("4d1a13"))
	s.at(7.4, 0, 3.52, PI)
	_entry_leaf(0, 0, 0, 0.30, 2.01)
	s.pop()
	# 窗
	_window_n(7.1, 7.6, 1.05, 2.2, "frosted")
	_window_n(8.95, 9.4, 1.05, 2.2, "")
	_window_n(10.35, 10.85, 1.05, 2.2, "")
	_window_w()
	# 通阳台的门旁边是固定的大玻璃
	for q in [[3.45, 0, 3.50, 2.2], [4.20, 0, 4.28, 2.2], [5.50, 0.9, 5.55, 2.2], [3.45, 2.15, 5.55, 2.2], [4.28, 0.9, 5.55, 0.95], [4.86, 0.9, 4.91, 2.2]]: s.box(q[0], q[1], -0.15, q[2], q[3], -0.09, S.GLOSS, WHITE)
	s.glass(Vector3(4.28, 0.95, -0.12), Vector3(5.5, 0.95, -0.12), Vector3(5.5, 2.15, -0.12), Vector3(4.28, 2.15, -0.12), Vector3.BACK)
	s.col(4.2, 0.9, -0.15, 5.55, 2.2, -0.09)
	_put(home, "墙", s)

func _casing_x(x0: float, x1: float, z0: float, z1: float) -> void:
	for q in [[x0, x0 + 0.02], [x1 - 0.02, x1]]: s.box(q[0], 0, z0, q[1], 2.05, z1, S.GLOSS, FRAME)
	s.box(x0, 2.03, z0, x1, 2.05, z1, S.GLOSS, FRAME)
	for z: float in [z0 - 0.015, z1]:
		for q in [[x0 - 0.07, 0, x0, 2.12], [x1, 0, x1 + 0.07, 2.12], [x0 - 0.07, 2.05, x1 + 0.07, 2.12]]: s.box(q[0], q[1], z, q[2], q[3], z + 0.015, S.GLOSS, FRAME)

## 朝北的白塑钢窗：上面一扇能开的，下面固定的，把手在中间
func _window_n(x0: float, x1: float, y0: float, y1: float, frosted: String) -> void:
	var m := lerpf(y0, y1, 0.56)
	var z := -0.16
	for q in [[x0, y0, x0 + 0.05, y1], [x1 - 0.05, y0, x1, y1], [x0, y0, x1, y0 + 0.05], [x0, y1 - 0.05, x1, y1], [x0, m - 0.04, x1, m + 0.04]]: s.box(q[0], q[1], z - 0.03, q[2], q[3], z + 0.03, S.GLOSS, WHITE)
	for q in [[x0 + 0.05, m + 0.04, x0 + 0.09, y1 - 0.05], [x1 - 0.09, m + 0.04, x1 - 0.05, y1 - 0.05], [x0 + 0.05, m + 0.04, x1 - 0.05, m + 0.08], [x0 + 0.05, y1 - 0.09, x1 - 0.05, y1 - 0.05]]: s.box(q[0], q[1], z - 0.02, q[2], q[3], z + 0.045, S.GLOSS, WHITE)
	var c := (x0 + x1) / 2
	s.box(c - 0.05, m + 0.005, z + 0.045, c + 0.06, m + 0.03, z + 0.07, S.GLOSS, WHITE)
	s.glass(Vector3(x0, m, z), Vector3(x1, m, z), Vector3(x1, y1, z), Vector3(x0, y1, z), Vector3.BACK)
	if frosted: card(Vector3(c, (y0 + m) / 2, z), x1 - x0 - 0.1, m - y0 - 0.09, frosted, "s", Color(0.7, 0, 0.8))
	else: s.glass(Vector3(x0, y0, z), Vector3(x1, y0, z), Vector3(x1, m, z), Vector3(x0, m, z), Vector3.BACK)
	s.box(x0 - 0.02, y0 - 0.02, z + 0.03, x1 + 0.02, y0 + 0.002, 0.02, S.QUARTZ, WHITE)
	s.col(x0, y0, z - 0.04, x1, y1, z + 0.04)
	# 窗洞一圈白线条
	for q in [[x0 - 0.014, y0 - 0.02, x0, y1 + 0.014], [x1, y0 - 0.02, x1 + 0.014, y1 + 0.014], [x0, y1, x1, y1 + 0.014]]: s.box(q[0], q[1], -0.002, q[2], q[3], 0.008, S.GLOSS, WHITE)

func _window_w() -> void:
	var x := -0.16
	for q in [[0.7, 0.75, 0.76, 2.2], [2.34, 0.75, 2.4, 2.2], [0.7, 0.75, 2.4, 0.81], [0.7, 2.14, 2.4, 2.2], [1.22, 0.75, 1.28, 2.2], [1.82, 0.75, 1.88, 2.2]]: s.box(x - 0.03, q[1], q[0], x + 0.03, q[3], q[2], S.GLOSS, WHITE)
	s.glass(Vector3(x, 0.75, 2.4), Vector3(x, 0.75, 0.7), Vector3(x, 2.2, 0.7), Vector3(x, 2.2, 2.4), Vector3.RIGHT)
	s.box(x + 0.03, 0.72, 0.62, 0.10, 0.752, 2.48, S.QUARTZ, WHITE)
	s.col(x - 0.04, 0.75, 0.7, x + 0.04, 2.2, 2.4)

# ───────── 门 ─────────
func _door(parent: Node3D, nm: String, title: String, p: Vector3, yaw: float, w: float, h: float, angle: float, mesh_name: String, open := false) -> Door:
	var d := s.build_door(title, w, h, angle)
	d.name = nm
	d.position = p
	d.rotation.y = deg_to_rad(yaw)
	d.is_open = open
	var mi: MeshInstance3D = d.get_node("门扇")
	mi.mesh = _save(mi.mesh, mesh_name)
	parent.add_child(d)
	return d

## 照片里的红木色室内门：拱顶的线条、中间套着圆
func _carved(w: float, h: float) -> void:
	s.box(0, 0.008, -0.02, w, h, 0.02, S.GLOSS, DOOR)
	var line := Color("8d4a4e")
	for side: float in [-1.0, 1.0]:
		var z := side * 0.02
		var a := 0.12
		var b := w - 0.12
		var c := w / 2
		for k: float in [0.0, 0.055]:
			var pts := [Vector3(a + k, 0.97 + k * 1.4, z), Vector3(a + k, 1.70 - k, z)]
			for i in 13:
				var u := i / 12.0
				pts.append(Vector3(lerpf(a + k + 0.05, b - k - 0.05, u), 1.70 - k + 0.15 * pow(sin(u * PI), 1.3), z))
			pts.append_array([Vector3(b - k, 1.70 - k, z), Vector3(b - k, 0.97 + k * 1.4, z)])
			s.path(pts, 0.004, 4, S.GLOSS, line)
			s.path([Vector3(a + k, 0.75 - k * 1.4, z), Vector3(a + k, 0.16 + k, z), Vector3(b - k, 0.16 + k, z), Vector3(b - k, 0.75 - k * 1.4, z)], 0.004, 4, S.GLOSS, line)
		for r: float in [0.10, 0.135]:
			var ring := []
			for i in 25: ring.append(Vector3(c + cos(i / 24.0 * TAU) * r, 0.86 + sin(i / 24.0 * TAU) * r, z))
			s.path(ring, 0.004, 4, S.GLOSS, line)
		for q in [[0.97, 1.0], [0.75, -1.0]]:
			var arc := [Vector3(a, q[0], z)]
			for i in 11: arc.append(Vector3(c + cos(PI - i / 10.0 * PI) * 0.21, q[0] + q[1] * sin(i / 10.0 * PI) * 0.11, z))
			arc.append(Vector3(b, q[0], z))
			s.path(arc, 0.004, 4, S.GLOSS, line)
		# 黄铜色的锁
		s.box(w - 0.085, 0.90, minf(z, z + side * 0.012), w - 0.045, 1.10, maxf(z, z + side * 0.012), S.CHROME, Color("cdb583"))
		s.tube(Vector3(w - 0.065, 1.04, z), Vector3(w - 0.065, 1.04, z + side * 0.045), 0.008, 0.008, 8, S.CHROME, Color("cdb583"))
		s.tube(Vector3(w - 0.06, 1.04, z + side * 0.045), Vector3(w - 0.175, 1.045, z + side * 0.045), 0.008, 0.006, 8, S.CHROME, Color("cdb583"), true)

func _doors() -> void:
	for q in [["卧室门", Vector3(2.905, 0, 3.20), 90.0, 0.80, 88.0], ["卫生间门", Vector3(6.96, 0, 1.885), 0.0, 0.71, 86.0], ["厨房门", Vector3(8.38, 0, 1.885), 0.0, 0.76, 88.0]]:
		s = S.new(2)
		_carved(q[3], 2.02)
		_door(home, q[0], q[0], q[1], q[2], q[3], 2.02, q[4], q[0], true)
	# 入户门：锁在西边，朝楼道开。屋里这面挂着一串过年的红炮仗
	s = S.new(3)
	var w := 0.80
	s.box(0, 0.01, -0.03, w, 2.0, 0.03, S.GLOSS, Color("4d1a13"))
	_entry_leaf(0, 0.01, 0.03, w, 1.99)
	_entry_leaf(0, 0.01, -0.03, w, 1.99, -1.0)
	var brass := Color("c4b48e")
	for side: float in [-1.0, 1.0]:
		var z := side * 0.042
		s.box(w - 0.10, 0.82, minf(z, z + side * 0.012), w - 0.045, 1.14, maxf(z, z + side * 0.012), S.CHROME, brass)
		s.tube(Vector3(w - 0.07, 1.02, z), Vector3(w - 0.07, 1.02, z + side * 0.05), 0.009, 0.009, 8, S.CHROME, brass)
		s.tube(Vector3(w - 0.07, 1.02, z + side * 0.05), Vector3(w - 0.20, 1.02, z + side * 0.05), 0.009, 0.007, 8, S.CHROME, brass, true)
		s.tube(Vector3(w / 2, 1.5, z - side * 0.02), Vector3(w / 2, 1.5, z + side * 0.012), 0.012, 0.012, 10, S.CHROME, brass, true)
	_door(home, "家门", "家门", Vector3(8.20, 0, 3.545), 180.0, w, 2.0, 92.0, "家门")
	# 阳台门：白框玻璃门
	s = S.new(4)
	w = 0.69
	for q in [[0, 0.01, 0.07, 2.13], [w - 0.07, 0.01, w, 2.13], [0, 0.01, w, 0.75], [0, 2.06, w, 2.13]]: s.box(q[0], q[1], -0.025, q[2], q[3], 0.025, S.GLOSS, WHITE)
	s.glass(Vector3(0.07, 0.75, 0), Vector3(w - 0.07, 0.75, 0), Vector3(w - 0.07, 2.06, 0), Vector3(0.07, 2.06, 0), Vector3.BACK)
	for z: float in [-0.055, 0.03]: s.box(w - 0.06, 0.98, z, w - 0.035, 1.14, z + 0.025, S.GLOSS, Color("b9bcbe"))
	_door(home, "阳台门", "阳台门", Vector3(3.505, 0, -0.12), 0.0, w, 2.13, 88.0, "阳台门")

# ───────── 客厅 ─────────
func _curtain(nm: String, p: Vector3, yaw: float, w: float, h: float, folds: float, picture: String, gather: float) -> void:
	var c := StaticBody3D.new()
	c.name = nm
	c.set_script(load("res://脚本/窗帘.gd"))
	c.collision_layer = 2
	c.collision_mask = 0
	c.width = w
	c.gather = gather
	c.position = p
	c.rotation.y = yaw
	s = S.new(5)
	drape(Vector3(0, 0, 0), Vector3.RIGHT, w, h, folds, 0.034, Vector3.BACK, picture)
	for i in int(folds * 2): # 打孔的铁圈
		s.tube(Vector3((i + 0.5) * w / folds / 2, -0.055, -0.004), Vector3((i + 0.5) * w / folds / 2, -0.055, 0.004), 0.034, 0.034, 12, S.CHROME, Color("b9bcc0"), true)
	if picture == "bed_curtain":
		for i in int(w / 0.02): s.box(i * 0.02, -h - 0.08, -0.004, i * 0.02 + 0.007, -h + 0.01, 0.004, S.CLOTH, Color("8d8ea2"))
	var mi := s.build("布")
	mi.mesh = _save(mi.mesh, nm)
	c.add_child(mi)
	var cs := CollisionShape3D.new()
	cs.name = "形状"
	var b := BoxShape3D.new()
	b.size = Vector3(w, h, 0.1)
	cs.shape = b
	cs.position = Vector3(w / 2, -h / 2, 0)
	c.add_child(cs)
	home.add_child(c)

func _rod(a: Vector3, b: Vector3) -> void:
	s.tube(a, b, 0.014, 0.014, 10, S.GLOSS, Color("cfcac0"))
	for q in [[a, (a - b).normalized()], [b, (b - a).normalized()]]:
		s.ell(q[0] + q[1] * 0.045, Vector3(0.036, 0.036, 0.036), 12, 8, S.GLOSS, Color("3b3733"))
		s.ell(q[0] + q[1] * 0.045, Vector3(0.039, 0.016, 0.039), 12, 6, S.CHROME, Color("cdb583"))

## 一排吊柜门，朝 +x（face 1）或 -x（-1）；从 z0 到 z1 分 n 扇
func _cupboards_x(x: float, face: float, z0: float, z1: float, y0: float, y1: float, n: int, c: Color, mat := S.GLOSS) -> void:
	for i in n:
		var a := lerpf(z0, z1, float(i) / n) + 0.003
		var b := lerpf(z0, z1, float(i + 1) / n) - 0.003
		s.box(minf(x, x + face * 0.018), y0, a, maxf(x, x + face * 0.018), y1, b, mat, c)

func _cupboards_z(z: float, face: float, x0: float, x1: float, y0: float, y1: float, n: int, c: Color, mat := S.GLOSS) -> void:
	for i in n:
		var a := lerpf(x0, x1, float(i) / n) + 0.003
		var b := lerpf(x0, x1, float(i + 1) / n) - 0.003
		s.box(a, y0, minf(z, z + face * 0.018), b, y1, maxf(z, z + face * 0.018), mat, c)

func _living() -> void:
	_curtain("客厅窗帘", Vector3(3.40, 2.43, 0.10), 0, 2.36, 2.36, 9, "living_curtain", 1.0)
	s = S.new(6)
	_rod(Vector3(3.36, 2.375, 0.10), Vector3(5.82, 2.375, 0.10))
	# 西墙通长的吊柜，下面是矮柜
	s.box(3.02, 2.22, 0, 3.36, 2.60, 3.35, S.GREY_WOOD, GREY)
	_cupboards_x(3.36, 1, 0, 3.35, 2.235, 2.585, 6, WHITE)
	s.box(3.02, 2.60, 0, 3.34, TOP, 3.35, S.GREY_WOOD, S.dim(GREY, 0.8))
	s.solid_box(3.02, 0.05, 0.36, 3.36, 0.46, 2.0, S.GLOSS, WHITE)
	_cupboards_x(3.36, 1, 0.36, 2.0, 0.07, 0.44, 4, WHITE)
	s.box(3.02, 0.46, 0.35, 3.385, 0.485, 2.01, S.GREY_WOOD, S.dim(GREY, 0.75))
	# 蒙着纱帘的电视
	s.box(3.03, 0.74, 0.70, 3.075, 1.34, 1.78, S.GLOSS, INK)
	drape(Vector3(3.095, 1.40, 1.82), Vector3.FORWARD, 1.16, 0.20, 5, 0.006, Vector3.RIGHT, "lace")
	drape(Vector3(3.092, 1.21, 1.82), Vector3.FORWARD, 1.16, 0.46, 13, 0.011, Vector3.RIGHT, "gauze")
	# 矮柜上的零碎：相框、泡面碗、路由器、黑包、药盒
	s.at(3.16, 0.485, 1.66, 1.15)
	s.box(-0.1, 0, -0.012, 0.1, 0.17, 0.012, S.GLOSS, Color("6d9ec0"))
	card(Vector3(0, 0.085, 0.0125), 0.165, 0.135, "photo")
	s.pop()
	s.lathe(Vector3(3.22, 0.485, 1.28), [[0.05, 0], [0.085, 0.09], [0.088, 0.095]], 20, S.GLOSS, Color("6fa833"))
	s.tube(Vector3(3.22, 0.555, 1.28), Vector3(3.22, 0.56, 1.28), 0.078, 0.078, 20, S.GLOSS, Color("e6dcc0"), true)
	s.ell(Vector3(3.22, 0.55, 1.50), Vector3(0.10, 0.07, 0.13), 14, 8, S.CLOTH, Color("26262a"), 0.12)
	for q in [[0.92, "1c1d20"], [1.06, "e8e8e8"]]:
		s.box(3.10, 0.485, q[0] - 0.09, 3.22, 0.515, q[0] + 0.09, S.GLOSS, Color(q[1]))
		for k: float in [-0.08, -0.025, 0.03, 0.08]: s.tube(Vector3(3.11, 0.5, q[0] + k), Vector3(3.105, 0.69, q[0] + k * 1.1), 0.006, 0.004, 6, S.GLOSS, Color(q[1]))
	s.box(3.08, 0.485, 0.66, 3.16, 0.60, 0.78, S.GLOSS, Color("b3281f"))
	s.box(3.16, 0.485, 0.48, 3.33, 0.51, 0.66, S.GLOSS, Color("b3281f"))
	s.box(3.1, 0.485, 0.68, 3.3, 0.515, 0.80, S.GLOSS, Color("3f9a3c"))
	s.box(3.26, 0.485, 1.12, 3.32, 0.53, 1.18, S.GLOSS, Color("e6b32c"))
	s.tube(Vector3(3.1, 0.485, 1.62), Vector3(3.3, 0.52, 1.42), 0.016, 0.016, 8, S.GLOSS, Color("8a2420"), true)
	# 窗边的粉凳子，上面一只黄袋子
	for q in [[-0.1, -0.1], [0.1, -0.1], [-0.1, 0.1], [0.1, 0.1]]: s.tube(Vector3(3.2 + q[0] * 1.1, 0, 0.18 + q[1]), Vector3(3.2 + q[0] * 0.85, 0.24, 0.18 + q[1] * 0.85), 0.013, 0.013, 6, S.GLOSS, Color("d58aa6"))
	s.box(3.09, 0.23, 0.07, 3.31, 0.255, 0.29, S.GLOSS, Color("d58aa6"))
	s.ell(Vector3(3.2, 0.35, 0.18), Vector3(0.14, 0.105, 0.11), 14, 8, S.CLOTH, Color("cfd12b"), 0.15)
	# 木架上的玉树
	for q in [[3.10, 2.08], [3.34, 2.08], [3.10, 2.28], [3.34, 2.28]]: s.tube(Vector3(q[0], 0, q[1]), Vector3(lerpf(q[0], 3.22, 0.15), 0.2, lerpf(q[1], 2.18, 0.15)), 0.015, 0.018, 6, S.WOOD, Color("9a5f2c"))
	s.box(3.08, 0.195, 2.06, 3.36, 0.225, 2.30, S.WOOD, Color("a3652e"))
	pot(Vector3(3.22, 0.225, 2.18), 0.095, 0.14, Color("9c6b3a"))
	for i in 9:
		var a := i * 2.4
		var tip := Vector3(3.22 + cos(a) * 0.13, 0.50 + 0.03 * (i % 4), 2.18 + sin(a) * 0.11)
		s.tube(Vector3(3.22, 0.34, 2.18), tip, 0.011, 0.005, 5, S.WOOD, Color("7a6a4a"))
		for k in 11:
			var d := Vector3(s.rnd(-1, 1), s.rnd(0.1, 1), s.rnd(-1, 1)).normalized()
			s.ell(tip + d * 0.045, Vector3(0.021, 0.010, 0.017), 6, 4, S.GLOSS, s.vary(Color("3f6b33"), 0.25))
	bottle(3.44, 0, 2.22, 0.033, 0.22, Color("a9c8d8"), Color("2c69b8"), Color("3b78c4"))
	bottle(3.45, 0, 2.12, 0.036, 0.25, Color("3f8f48"), Color("3f8f48"), Color("d8d23a"))
	# 门边的粉垃圾桶
	s.lathe(Vector3(3.21, 0, 3.31 - 0.11), [[0.075, 0], [0.10, 0.23], [0.104, 0.24]], 20, S.GLOSS, Color("c08a86"))
	s.ell(Vector3(3.21, 0.24, 3.20), Vector3(0.10, 0.07, 0.10), 18, 8, S.GLOSS, Color("b67c78"))
	s.lathe(Vector3(3.21, 0.2, 3.20), [[0.104, 0], [0.107, 0.035]], 20, S.CLOTH, Color("cfd9a8"))
	_pine_bed()
	# 电箱、弱电箱、插座，都在南墙
	s.box(5.02, 1.50, 3.325, 5.36, 1.74, 3.35, S.GLOSS, Color("d9d7c4"))
	s.box(5.06, 1.555, 3.315, 5.32, 1.68, 3.327, S.GLOSS, Color("3d5f5c"))
	s.box(4.50, 0.28, 3.335, 4.80, 0.50, 3.35, S.GLOSS, Color("cfc596"))
	s.box(4.53, 0.30, 3.33, 4.77, 0.48, 3.336, S.GLOSS, Color("d6cd9f"))
	socket(Vector3(5.95, 0.35, 0.007), "s")
	socket(Vector3(3.027, 0.62, 0.20), "e")
	# 门厅拐角堆着的凳子、口罩
	for k in 2:
		var y := 0.0 + k * 0.05
		s.box(6.42, 0.43 + y, 2.04, 6.72, 0.46 + y, 2.34, S.GLOSS, Color("4d4740"))
		for q in [[6.43, 2.05], [6.69, 2.05], [6.43, 2.31], [6.69, 2.31]]: s.box(q[0], 0, q[1], q[0] + 0.025, 0.43 + y, q[1] + 0.025, S.GLOSS, Color("4d4740"))
	s.box(6.40, 0.51, 2.03, 6.74, 0.53, 2.36, S.GLOSS, Color("c9ccd2"))
	s.box(6.24, 0, 2.02, 6.38, 0.30, 2.32, S.CLOTH, Color("7fa6c2"))
	s.box(6.25, 0.30, 2.06, 6.37, 0.33, 2.26, S.GLOSS, WHITE)
	_put(home, "客厅", s)

func _pine_bed() -> void:
	var x0 := 4.14
	var x1 := 6.14
	var z0 := 0.20
	var z1 := 2.04
	# 床架
	for q in [[x0, z0], [x0, z1 - 0.07], [x1 - 0.07, z0], [x1 - 0.07, z1 - 0.07], [5.18, z1 - 0.07], [5.18, z0]]: s.box(q[0], 0, q[1], q[0] + 0.07, 0.36, q[1] + 0.07, S.WOOD, PINE)
	for q in [[x0, z0 + 0.01, x0 + 0.03, z1 - 0.01], [x0, z0 + 0.01, x1, z0 + 0.04], [x0, z1 - 0.04, x1, z1 - 0.01]]: s.box(q[0], 0.22, q[1], q[2], 0.36, q[3], S.WOOD, S.dim(PINE, 0.92))
	# 东边的靠背和南、北两头的扶手
	for z: float in [z0, z1 - 0.07]: s.box(x1 - 0.07, 0.36, z, x1, 0.84, z + 0.07, S.WOOD, PINE)
	s.box(x1 - 0.08, 0.80, z0 - 0.01, x1 + 0.01, 0.88, z1 + 0.01, S.WOOD, PINE)
	for i in 11: s.box(x1 - 0.05, 0.40, z0 + 0.15 + i * 0.152, x1 - 0.025, 0.80, z0 + 0.20 + i * 0.152, S.WOOD, S.dim(PINE, 0.95))
	for z: float in [z0, z1 - 0.07]:
		s.box(5.18, 0.36, z, 5.25, 0.84, z + 0.07, S.WOOD, PINE)
		s.box(5.17, 0.80, z - 0.01, x1, 0.88, z + 0.08, S.WOOD, PINE)
		s.box(5.25, 0.36, z + 0.02, x1 - 0.07, 0.50, z + 0.05, S.WOOD, S.dim(PINE, 0.95))
		for i in 5: s.box(5.34 + i * 0.145, 0.50, z + 0.022, 5.40 + i * 0.145, 0.80, z + 0.047, S.WOOD, S.dim(PINE, 0.95))
	# 墨绿的绗缝床单，西头和南头搭下来
	var green := Color("5fa08d")
	surface(16, 16, func(u: float, v: float) -> Vector3: return Vector3(lerpf(x0 - 0.03, x1 - 0.08, u), 0.475 + 0.012 * noise.get_noise_2d(u * 4, v * 4), lerpf(z0 + 0.0, z1 - 0.02, v)), Vector3.UP, S.QUILT, green)
	s.box(x0, 0.36, z0 + 0.02, x1 - 0.09, 0.46, z1 - 0.03, S.CLOTH, Color("c9a7a4"))
	for q in [[Vector3(x0 - 0.03, 0.475, z0), Vector3.BACK, z1 - z0 - 0.02, Vector3.LEFT, 0.20], [Vector3(x0 - 0.03, 0.475, z1 - 0.02), Vector3.RIGHT, 1.05, Vector3.BACK, 0.17]]:
		surface(24, 3, func(u: float, v: float) -> Vector3:
			return q[0] + q[1] * (u * q[2]) + Vector3.DOWN * v * (q[4] + 0.025 * sin(u * 11)) + q[3] * (0.012 + 0.03 * sin(v * PI / 2) + 0.008 * sin(u * 30) * v), q[3], S.QUILT, green)
	s.col(x0, 0, z0, x1 - 0.07, 0.47, z1 - 0.02)
	s.col(x1 - 0.07, 0, z0, x1, 0.88, z1)
	s.col(5.18, 0, z1 - 0.07, x1, 0.88, z1)
	s.col(5.18, 0, z0, x1, 0.88, z0 + 0.07)
	# 靠东头的被子、枕头
	for q in [[0.10, "d9e0d4"], [0.19, "a9c3cf"]]:
		s.at(5.78, 0.475 + q[0] - 0.10, 0.52, 0.05)
		pillow(0.50, 0.44, 0.15, "", Color(q[1]), Color(q[1]))
		s.pop()
	s.at(5.80, 0.70, 0.52, 0.1)
	pillow(0.46, 0.38, 0.12, "", Color("46767c"), Color("46767c"))
	s.pop()
	s.at(5.74, 0.48, 0.98, -0.12)
	pillow(0.48, 0.36, 0.13, "pillow_rainbow")
	s.pop()
	s.at(5.72, 0.48, 1.40, 0.10)
	pillow(0.50, 0.42, 0.10, "pillow_pink")
	s.pop()
	s.push(Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, 0.5), Vector3(5.88, 0.52, 1.76)))
	pillow(0.32, 0.30, 0.14, "", Color("6fa9c9"), Color("6fa9c9"))
	s.pop()
	heap(5.42, 1.60, 5.80, 1.95, 0.48, 0.09, 6, "", Color("cfc8b4"))
	# 手机、充电宝、线
	s.at(4.98, 0.49, 1.62, 0.5)
	s.box(-0.04, 0, -0.08, 0.04, 0.009, 0.08, S.GLOSS, INK)
	s.pop()
	s.box(5.16, 0.49, 1.38, 5.24, 0.515, 1.50, S.GLOSS, WHITE)
	s.path([Vector3(5.2, 0.5, 1.38), Vector3(5.3, 0.495, 1.28), Vector3(5.36, 0.495, 1.36), Vector3(5.42, 0.495, 1.3)], 0.003, 5, S.GLOSS, WHITE)
	s.box(5.0, 0.49, 0.45, 5.06, 0.53, 0.51, S.GLOSS, WHITE)
	s.path([Vector3(5.03, 0.5, 0.45), Vector3(4.85, 0.495, 0.38), Vector3(4.82, 0.495, 0.6), Vector3(5.1, 0.495, 0.75), Vector3(5.3, 0.495, 0.55)], 0.003, 5, S.GLOSS, WHITE)
	for q in [[1.05, "c9b27c"], [1.22, "e8e4dc"], [1.30, "28306a"], [1.40, "cfd3d6"]]: jar(6.09, 0.88, q[0], 0.022, 0.06 if q[0] != 1.22 else 0.12, Color(q[1]), S.dim(Color(q[1]), 0.8))

# ───────── 入户门厅 ─────────
func _hall() -> void:
	s = S.new(7)
	# 鞋柜：灰木纹侧板，白门，中间一格敞着
	s.solid_box(8.34, 0, 2.95, 8.62, TOP, 3.35, S.GREY_WOOD, GREY)
	s.box(8.485, 0.02, 2.949, 8.488, TOP, 2.95, S.PLAIN, Color("55504a"))
	s.solid_box(8.62, 0.06, 2.97, 9.30, 0.88, 3.35, S.GREY_WOOD, GREY)
	s.box(8.62, 0.86, 2.96, 9.30, 0.885, 3.35, S.GREY_WOOD, S.dim(GREY, 0.7))
	s.solid_box(8.62, 1.24, 2.97, 9.30, TOP, 3.35, S.GREY_WOOD, GREY)
	_cupboards_z(2.97, -1, 8.62, 9.30, 0.08, 0.855, 2, WHITE)
	_cupboards_z(2.97, -1, 8.62, 9.30, 1.245, 2.60, 2, WHITE)
	s.box(8.62, 0.885, 3.33, 9.30, 1.24, 3.349, S.GREY_WOOD, S.dim(GREY, 0.6))
	s.box(8.78, 1.06, 3.30, 9.0, 1.19, 3.33, S.GLOSS, WHITE)                       # 可视对讲
	s.box(8.80, 1.085, 3.297, 8.94, 1.175, 3.30, S.GLOSS, Color("33383c"))
	s.box(8.66, 0.885, 3.02, 8.75, 1.12, 3.12, S.GLOSS, Color("cf6a1e"))
	heap(8.95, 3.0, 9.27, 3.28, 0.885, 0.08, 9, "", Color("b8473a"))
	# 钩子上的口罩
	for x: float in [8.42, 8.55]:
		s.box(x - 0.016, 1.42, 2.938, x + 0.016, 1.47, 2.95, S.GLOSS, WHITE)
		s.tube(Vector3(x, 1.42, 2.935), Vector3(x, 1.405, 2.925), 0.004, 0.004, 5, S.GLOSS, WHITE)
	s.box(8.515, 1.20, 2.925, 8.585, 1.36, 2.94, S.CLOTH, WHITE)
	s.path([Vector3(8.52, 1.36, 2.932), Vector3(8.55, 1.42, 2.93), Vector3(8.58, 1.36, 2.932)], 0.002, 4, S.CLOTH, WHITE)
	# 搭着衣服的椅子
	chair(9.06, 2.40, -PI / 2)
	heap(8.86, 2.22, 9.24, 2.58, 0.48, 0.11, 2, "", Color("c9bda4"))
	for q in [[8.98, 2.84, 0.4, "4aa3c4"], [8.88, 2.80, 0.2, "4aa3c4"], [8.44, 2.76, 1.4, "1d2126"], [8.46, 2.62, 1.6, "1d2126"]]: slipper(q[0], q[1], q[2], Color(q[3]))
	slipper(6.80, 3.14, 1.2, Color("8f8f90"))
	slipper(6.72, 3.02, 1.35, Color("8f8f90"))
	heap(7.55, 3.12, 7.85, 3.34, 0.0, 0.05, 5, "", Color("cf5a36"))
	s.box(9.02, 0.0, 2.64, 9.2, 0.05, 2.74, S.GLOSS, INK)
	# 门西边固定的那小扇上挂的红炮仗、中国结；大扇那头一个小挂件
	var red := Color("c21d1a")
	var gold := Color("d9a63a")
	var z := 3.475
	for k in 9:
		var a := k / 9.0 * TAU
		s.path([Vector3(7.25, 1.78, z), Vector3(7.25 + cos(a) * 0.07, 1.78 + sin(a) * 0.07, z), Vector3(7.25 + cos(a + 0.6) * 0.045, 1.78 + sin(a + 0.6) * 0.045, z)], 0.006, 5, S.CLOTH, red)
	s.tube(Vector3(7.25, 1.85, z), Vector3(7.25, 1.98, z), 0.004, 0.004, 5, S.CLOTH, red)
	for q in [[7.21, 1.60, 0.0], [7.315, 1.52, 0.3], [7.25, 1.36, -0.05], [7.20, 1.20, 0.0], [7.29, 1.20, 0.05]]:
		s.push(Transform3D(Basis(Vector3.BACK, q[2]), Vector3(q[0], q[1], z - 0.01)))
		s.tube(Vector3(0, -0.12, 0), Vector3(0, 0.12, 0), 0.036, 0.036, 14, S.GLOSS, red, true)
		for y: float in [-0.105, 0.095]: s.tube(Vector3(0, y, 0), Vector3(0, y + 0.012, 0), 0.0368, 0.0368, 14, S.CHROME, gold)
		for y: float in [-0.05, 0.0, 0.05]: s.ell(Vector3(0, y, -0.036), Vector3(0.012, 0.012, 0.002), 6, 4, S.CHROME, gold)
		s.tube(Vector3(0, 0.12, 0), Vector3(0, 0.22, 0), 0.004, 0.004, 4, S.CLOTH, red)
		s.pop()
	s.tube(Vector3(7.25, 1.08, z - 0.01), Vector3(7.25, 0.96, z - 0.01), 0.004, 0.004, 4, S.CLOTH, red)
	s.ell(Vector3(7.25, 0.95, z - 0.01), Vector3(0.018, 0.018, 0.018), 8, 6, S.CLOTH, red)
	s.tube(Vector3(7.25, 0.94, z - 0.01), Vector3(7.25, 0.82, z - 0.01), 0.015, 0.024, 10, S.CLOTH, red)
	s.tube(Vector3(8.22, 1.98, z), Vector3(8.22, 1.62, z), 0.004, 0.004, 5, S.CLOTH, red)
	for i in 4: s.ell(Vector3(8.22, 1.86 - i * 0.035, z), Vector3(0.018, 0.018, 0.005), 10, 5, S.CHROME, gold)
	s.tube(Vector3(8.22, 1.70, z), Vector3(8.22, 1.58, z), 0.012, 0.018, 8, S.CLOTH, red)
	_put(home, "入户", s)
	_clock()

func _clock() -> void:
	var n := Node3D.new()
	n.name = "挂钟"
	n.position = Vector3(9.298, 1.98, 2.46)
	n.rotation.y = -PI / 2
	home.add_child(n)
	s = S.new(8)
	var rim := Color("4a1a1c")
	s.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
	s.lathe(Vector3.ZERO, [[0.165, 0], [0.17, 0.02], [0.155, 0.036], [0.142, 0.026], [0.142, 0.012]], 36, S.GLOSS, rim)
	s.pop()
	surface(1, 24, func(u: float, v: float) -> Vector3: return Vector3(cos(v * TAU) * u * 0.143, sin(v * TAU) * u * 0.143, 0.012), Vector3.BACK, S.GLOSS, WHITE)
	_put(n, "钟壳", s)
	s = S.new(8)
	# 圆的钟面：按方图取圆形的一块
	for i in 32:
		var a := i / 32.0 * TAU
		var b := (i + 1) / 32.0 * TAU
		for q in [Vector2.ZERO, Vector2(cos(a), sin(a)), Vector2(cos(b), sin(b))]:
			var uv := card_uv("clock", 0.5 + q.x * 0.49, 0.5 - q.y * 0.49)
			s.v(Vector3(q.x * 0.143, q.y * 0.143, 0.014), Vector3.BACK, Color(0.5, 0, 1), S.PICTURE, uv.x, uv.y)
	_put(n, "钟面", s)
	for q in [["时针", 0.075, 0.006], ["分针", 0.108, 0.004]]:
		s = S.new(8)
		s.box(-q[2], -0.02, 0.017, q[2], q[1], 0.019, S.PLAIN, INK)
		s.tube(Vector3(0, 0, 0.016), Vector3(0, 0, 0.022), 0.009, 0.009, 10, S.PLAIN, INK, true)
		_put(n, q[0], s)

# ───────── 卧室 ─────────
func _bedroom() -> void:
	_curtain("卧室窗帘", Vector3(0.17, 2.36, 2.56), PI / 2, 2.02, 1.72, 7, "bed_curtain", 1.0)
	s = S.new(9)
	_rod(Vector3(0.17, 2.305, 2.62), Vector3(0.17, 2.305, 0.46))
	# 齐窗台的大床：灰格子床单，南头露出花边
	s.solid_box(0.0, 0, 0.0, 2.28, 0.40, 1.98, S.GREY_WOOD, GREY)
	s.box(0.02, 0.40, 0.02, 2.28, 0.47, 1.98, S.CLOTH, Color("e3e2df"))
	for i in 4:
		for j in 4:
			var a := Vector3(0.34 + i * 0.485, 0.478, j * 0.5)
			pic(a + Vector3(0, 0, 0.5), a + Vector3(0.485, 0, 0.5), a + Vector3(0.485, 0, 0), a, Vector3.UP, "plaid")
	for i in 4: pic(Vector3(0.34 + i * 0.485, 0.33, 2.012), Vector3(0.34 + (i + 1) * 0.485, 0.31, 2.012), Vector3(0.34 + (i + 1) * 0.485, 0.478, 2.0), Vector3(0.34 + i * 0.485, 0.478, 2.0), Vector3.BACK, "plaid", Color(0.05, 0, 0.9), Rect2(0, 0, 1, 0.3))
	for i in 2: pic(Vector3(0.36 + i * 0.96, 0.25, 2.006), Vector3(1.32 + i * 0.96, 0.24, 2.006), Vector3(1.32 + i * 0.96, 0.345, 2.006), Vector3(0.36 + i * 0.96, 0.345, 2.006), Vector3.BACK, "sheet_edge")
	for q in [[Vector3(0.0, 0.48, 0.015), Vector3(2.28, 0.50, 0.03)], [Vector3(0.325, 0.47, 0.0), Vector3(0.345, 0.485, 2.0)]]: s.box(q[0].x, q[0].y, q[0].z, q[1].x, q[1].y, q[1].z, S.CLOTH, Color("a88fc4"))
	# 床头和窗下的星星墙围
	for i in 3: card(Vector3(0.39 + i * 0.76, 0.69, 0.006), 0.76, 0.44, "stars", "s", Color(0.15, 0, 1))
	for i in 2: card(Vector3(0.006, 0.70, 2.6 + i * 0.5 - 0.0), 0.5, 0.42, "stars", "e", Color(0.15, 0, 1), Rect2(0, 0, 0.66, 1))
	# 枕头、被子、堆在窗边的衣服
	s.at(1.35, 0.48, 0.24, 0.0)
	pillow(0.56, 0.32, 0.08, "pillow_blue")
	s.pop()
	heap(1.55, 0.35, 2.30, 1.55, 0.475, 0.22, 11, "hats", Color.WHITE)
	heap(1.50, 0.85, 2.08, 1.35, 0.49, 0.19, 23, "", Color("2c3f7c"))
	heap(1.95, 1.30, 2.34, 1.84, 0.475, 0.15, 31, "", Color("2c3f7c"))
	heap(0.22, 0.75, 0.78, 1.75, 0.475, 0.28, 41, "", Color("86b4bd"))
	heap(0.32, 0.95, 0.86, 1.45, 0.50, 0.28, 47, "", Color("3e3e4c"))
	heap(0.46, 1.22, 0.90, 1.66, 0.48, 0.19, 53, "", Color("17181b"))
	for q in [[0.36, 0.44, "pillow_green", 0.5], [0.34, 0.20, "", 0.2]]:
		s.push(Transform3D(Basis(Vector3.UP, q[3]) * Basis(Vector3.RIGHT, 0.95), Vector3(q[0], 0.62, q[1])))
		pillow(0.36, 0.34, 0.11, q[2], Color("c9ccd2"), Color("c9ccd2"))
		s.pop()
	# 窗台上的黄盒子、望远镜
	s.box(0.01, 0.752, 2.18, 0.08, 0.90, 2.28, S.GLOSS, Color("e8d51f"))
	for k: float in [1.98, 2.05]: s.tube(Vector3(0.05, 0.752, k), Vector3(0.05, 0.86, k), 0.028, 0.022, 10, S.GLOSS, INK, true)
	# 到顶的大衣柜，灰侧板，南头接一摞圆角小格
	s.solid_box(2.32, 0, 0.0, 2.9, TOP, 1.98, S.GREY_WOOD, GREY)
	_cupboards_x(2.32, -1, 0.0, 1.96, 0.42, TOP - 0.02, 4, WHITE)
	for z: float in [0.43, 0.55, 1.41, 1.53]: s.box(2.285, 1.15, z - 0.012, 2.302, 1.95, z + 0.012, S.GLOSS, INK)
	for y: float in [0.35, 0.80, 1.25, 1.70, 2.15]:
		surface(1, 8, func(u: float, v: float) -> Vector3: return Vector3(2.9 - u * 0.30 * cos(v * PI / 2), y, 1.98 + u * 0.30 * sin(v * PI / 2)), Vector3.UP, S.GREY_WOOD, GREY)
		surface(8, 1, func(u: float, v: float) -> Vector3: return Vector3(2.9 - 0.30 * cos(u * PI / 2), y - v * 0.02, 1.98 + 0.30 * sin(u * PI / 2)), Vector3(-1, 0, 1), S.GREY_WOOD, GREY)
		surface(1, 8, func(u: float, v: float) -> Vector3: return Vector3(2.9 - u * 0.30 * cos(v * PI / 2), y - 0.02, 1.98 + u * 0.30 * sin(v * PI / 2)), Vector3.DOWN, S.GREY_WOOD, GREY)
	for y: float in [0.80, 1.25]:
		pot(Vector3(2.79, y, 2.08), 0.05, 0.08, Color("d9d6cc"))
		ivy(Vector3(2.79, y + 0.07, 2.08), 12, 0.16)
	card(Vector3(2.77, 0.352, 2.09), 0.16, 0.11, "paper", "u")
	heap(2.66, 2.0, 2.88, 2.2, 0.0, 0.2, 61, "", Color("c8cdd2"))
	# 门上的吊柜
	s.box(2.50, 2.14, 1.98, 2.9, TOP, 3.35, S.GREY_WOOD, GREY)
	_cupboards_x(2.50, -1, 1.98, 3.35, 2.16, TOP - 0.02, 3, WHITE)
	for z: float in [2.36, 2.94]: s.box(2.462, 2.30, z - 0.01, 2.482, 2.45, z + 0.01, S.GLOSS, INK)
	_desk()
	_put(home, "卧室", s)

func _desk() -> void:
	var z := 3.35
	# 书桌：灰木纹面，左边抽屉，右边一溜小柜
	s.box(0.02, 0.73, z - 0.56, 1.50, 0.76, z, S.GREY_WOOD, S.dim(GREY, 0.85))
	s.box(0.42, 0.57, z - 0.55, 1.48, 0.73, z - 0.10, S.GLOSS, WHITE)
	s.box(0.04, 0.05, z - 0.55, 0.42, 0.73, z - 0.02, S.GLOSS, WHITE)
	s.box(0.04, 0.565, z - 0.553, 0.42, 0.57, z - 0.55, S.PLAIN, Color("6b6b6b"))
	s.box(0.418, 0.06, z - 0.553, 0.424, 0.73, z - 0.55, S.PLAIN, Color("6b6b6b"))
	s.box(1.47, 0, z - 0.55, 1.50, 2.12, z - 0.27, S.GREY_WOOD, GREY)
	s.box(1.47, 0, z - 0.55, 1.50, 0.73, z, S.GREY_WOOD, GREY)
	s.col(0.02, 0, z - 0.55, 0.42, 0.76, z)
	s.col(0.42, 0.57, z - 0.55, 1.50, 0.76, z)
	s.col(1.47, 0, z - 0.55, 1.50, 0.76, z)
	# 桌上的书架
	s.box(0.30, 0.76, z - 0.015, 1.50, 2.12, z, S.GREY_WOOD, S.dim(GREY, 0.9))
	s.box(0.30, 0.76, z - 0.28, 0.325, 2.12, z, S.GREY_WOOD, GREY)
	s.box(1.475, 0.76, z - 0.28, 1.50, 2.12, z, S.GREY_WOOD, GREY)
	for y: float in [1.33, 1.71, 2.10]: s.box(0.30, y, z - 0.28, 1.50, y + 0.022, z, S.GREY_WOOD, GREY)
	for q in [[0.93, 1.71, 2.10], [1.19, 1.33, 1.71], [0.60, 1.33, 1.71]]: s.box(q[0], q[1], z - 0.28, q[0] + 0.02, q[2], z, S.GREY_WOOD, GREY)
	s.col(0.30, 1.33, z - 0.28, 1.50, 2.12, z)
	# 一格格的书：正面是书脊，上面一层纸
	for q in [[0.34, 0.91, 1.732, 0.27, "books_c", 0.0, 0.8], [0.64, 0.98, 1.352, 0.23, "books_b", 0.0, 0.6], [1.0, 1.17, 1.352, 0.18, "books_a", 0.55, 0.45], [1.22, 1.44, 1.352, 0.25, "books_a", 0.0, 0.5], [0.36, 0.56, 1.352, 0.22, "books_b", 0.55, 0.4]]:
		pic(Vector3(q[1], q[2], z - 0.24), Vector3(q[0], q[2], z - 0.24), Vector3(q[0], q[2] + q[3], z - 0.24), Vector3(q[1], q[2] + q[3], z - 0.24), Vector3.FORWARD, q[4], Color(0.2, 0, 1), Rect2(q[5], 0, q[6], 1))
		s.box(q[0] + 0.004, q[2], z - 0.235, q[1] - 0.004, q[2] + q[3] * 0.82, z - 0.05, S.CLOTH, Color("d8d3c4"))
	for i in 3: s.box(0.66, 1.585 + i * 0.026, z - 0.24, 0.90, 1.609 + i * 0.026, z - 0.08, S.GLOSS, Color("e0c63a"))
	# 小摆件：金蟾、沙漏、小风扇、相册、笔筒、瓶瓶罐罐
	s.ell(Vector3(1.24, 1.775, z - 0.16), Vector3(0.05, 0.045, 0.045), 12, 8, S.CHROME, Color("c79a3c"), 0.15)
	for q in [[1.75, 1.79, 0.030, 0.010], [1.79, 1.83, 0.010, 0.030]]: s.tube(Vector3(1.12, q[0], z - 0.16), Vector3(1.12, q[1], z - 0.16), q[2], q[3], 12, S.GLOSS, Color("c98a3a"))
	for y: float in [1.735, 1.835]: s.tube(Vector3(1.12, y, z - 0.16), Vector3(1.12, y + 0.012, z - 0.16), 0.036, 0.036, 14, S.GLOSS, Color("2a3f68"), true)
	s.tube(Vector3(1.40, 1.80, z - 0.15), Vector3(1.39, 1.80, z - 0.19), 0.055, 0.055, 16, S.GLOSS, Color("4f9a5c"), true)
	s.push(Transform3D(Basis(Vector3.BACK, -0.22), Vector3(1.0, 1.732, z - 0.17)))
	s.box(-0.01, 0, -0.09, 0.005, 0.24, 0.08, S.GLOSS, Color("b8352c"))
	s.box(0.01, 0, -0.09, 0.03, 0.25, 0.08, S.GLOSS, Color("e6e1da"))
	s.pop()
	s.tube(Vector3(1.42, 1.352, z - 0.265), Vector3(1.42, 1.44, z - 0.265), 0.032, 0.032, 14, S.WOOD, Color("c8924a"), true)
	for i in 4: s.tube(Vector3(1.40 + i * 0.013, 1.42, z - 0.265), Vector3(1.39 + i * 0.02, 1.54, z - 0.26), 0.004, 0.004, 5, S.GLOSS, [INK, Color("b8352c"), Color("2c5fa0"), INK][i])
	for q in [[0.37, "3a86c0"], [0.42, "3a86c0"], [0.47, "e6e8ea"], [0.52, "3a86c0"], [0.80, "e6e8ea"], [0.86, "d9a0b4"]]: bottle(q[0], 1.352, z - 0.262, 0.016, 0.12, Color(q[1]), WHITE)
	s.box(0.68, 1.352, z - 0.275, 0.80, 1.41, z - 0.245, S.GLOSS, INK)
	# 架子顶上三盆绿萝，藤顺着墙往东爬、往下垂
	for q in [[1.36, 0.085, "8a4a2c"], [1.02, 0.08, "b9bcc0"], [0.72, 0.08, "b9bcc0"]]:
		pot(Vector3(q[0], 2.122, z - 0.14), q[1], 0.13, Color(q[2]))
		ivy(Vector3(q[0], 2.24, z - 0.14), 34, 0.30)
	vine([Vector3(1.40, 2.26, z - 0.10), Vector3(1.55, 2.14, z - 0.04), Vector3(1.75, 2.18, z - 0.03), Vector3(1.95, 2.13, z - 0.03), Vector3(1.99, 1.85, z - 0.03), Vector3(1.96, 1.55, z - 0.03), Vector3(1.90, 1.33, z - 0.03)])
	vine([Vector3(1.75, 2.18, z - 0.03), Vector3(1.72, 1.90, z - 0.03), Vector3(1.66, 1.72, z - 0.03), Vector3(1.74, 1.55, z - 0.03)])
	vine([Vector3(1.50, 2.22, z - 0.12), Vector3(1.56, 1.95, z - 0.04), Vector3(1.60, 1.70, z - 0.03)])
	vine([Vector3(0.74, 2.24, z - 0.2), Vector3(0.72, 2.08, z - 0.31), Vector3(0.76, 1.85, z - 0.31), Vector3(0.80, 1.66, z - 0.31), Vector3(0.88, 1.60, z - 0.30)])
	vine([Vector3(0.60, 2.24, z - 0.2), Vector3(0.52, 2.06, z - 0.30), Vector3(0.50, 1.96, z - 0.31)])
	s.ell(Vector3(0.48, 2.28, z - 0.13), Vector3(0.18, 0.16, 0.12), 18, 10, S.CLOTH, Color("d8cfc6"))
	# 笔记本电脑支在架子上，屏幕亮着
	s.push(Transform3D(Basis(Vector3.UP, PI + 0.08), Vector3(1.02, 0.80, z - 0.30)))
	s.hexa([Vector3(-0.18, 0.0, 0.16), Vector3(0.18, 0.0, 0.16), Vector3(0.18, 0.07, -0.09), Vector3(-0.18, 0.07, -0.09), Vector3(-0.18, 0.018, 0.165), Vector3(0.18, 0.018, 0.165), Vector3(0.18, 0.088, -0.085), Vector3(-0.18, 0.088, -0.085)], S.GLOSS, Color("24262b"))
	for j in 5:
		for i in 13:
			var kz := 0.10 - j * 0.032
			var ky := 0.021 + (0.16 - kz) * 0.28
			var kx := -0.163 + i * 0.0252
			s.hexa([Vector3(kx, ky, kz + 0.012), Vector3(kx + 0.021, ky, kz + 0.012), Vector3(kx + 0.021, ky + 0.007, kz - 0.013), Vector3(kx, ky + 0.007, kz - 0.013),
				Vector3(kx, ky + 0.004, kz + 0.012), Vector3(kx + 0.021, ky + 0.004, kz + 0.012), Vector3(kx + 0.021, ky + 0.011, kz - 0.013), Vector3(kx, ky + 0.011, kz - 0.013)], S.GLOSS, Color("0f1013"))
	s.push(Transform3D(Basis(Vector3.RIGHT, -0.22), Vector3(0, 0.088, -0.088)))
	s.box(-0.18, 0, -0.008, 0.18, 0.235, 0, S.GLOSS, Color("1a1b1f"))
	card(Vector3(0, 0.122, 0.001), 0.335, 0.205, "screen", "s", Color(0.7, 0.62, 1))
	s.pop()
	s.box(-0.14, -0.04, -0.07, -0.12, 0.06, 0.10, S.GLOSS, INK)
	s.box(0.12, -0.04, -0.07, 0.14, 0.06, 0.10, S.GLOSS, INK)
	s.pop()
	# 台灯、鼠标、小闹钟、纸巾盒、眼镜盒、药瓶
	s.tube(Vector3(1.40, 0.76, z - 0.30), Vector3(1.40, 0.79, z - 0.30), 0.075, 0.068, 20, S.GLOSS, WHITE, true)
	s.path([Vector3(1.40, 0.78, z - 0.30), Vector3(1.41, 1.0, z - 0.29), Vector3(1.37, 1.15, z - 0.31), Vector3(1.25, 1.24, z - 0.33)], 0.009, 8, S.GLOSS, WHITE)
	s.push(Transform3D(Basis(Vector3.BACK, -0.35), Vector3(1.18, 1.265, z - 0.33)))
	s.box(-0.10, -0.006, -0.022, 0.10, 0.008, 0.022, S.GLOSS, WHITE)
	s.pop()
	s.ell(Vector3(0.70, 0.775, z - 0.40), Vector3(0.03, 0.017, 0.05), 12, 6, S.GLOSS, WHITE)
	s.box(0.48, 0.76, z - 0.50, 0.80, 0.763, z - 0.28, S.CLOTH, Color("25272b"))
	s.tube(Vector3(0.70, 0.83, z - 0.13), Vector3(0.70, 0.83, z - 0.17), 0.066, 0.066, 24, S.GLOSS, Color("c9a44a"), true)
	card(Vector3(0.70, 0.83, z - 0.172), 0.094, 0.094, "clock", "n")
	soft_box(0.36, 0.76, z - 0.28, 0.56, 0.85, z - 0.16, 0.012, S.GLOSS, WHITE)
	heap(0.41, z - 0.26, 0.51, z - 0.18, 0.85, 0.09, 71, "", WHITE)
	s.box(0.40, 0.85, z - 0.14, 0.50, 1.0, z - 0.05, S.GLOSS, Color("6fb43c"))
	soft_box(0.08, 0.76, z - 0.36, 0.26, 0.80, z - 0.29, 0.01, S.GLOSS, Color("6d7472"))
	jar(1.30, 0.76, z - 0.42, 0.022, 0.07, Color("4b3a92"), WHITE)
	# 侧板上挂的奖牌、钥匙
	for q in [[0.44, "2c3a94"], [0.49, "7a2f8a"]]:
		s.box(1.501, 1.12, z - q[0] - 0.012, 1.506, 1.48, z - q[0] + 0.012, S.CLOTH, Color(q[1]))
	s.tube(Vector3(1.502, 1.07, z - 0.44), Vector3(1.509, 1.07, z - 0.44), 0.035, 0.035, 18, S.CHROME, Color("d0a637"), true)
	# 床头柜：欧式白柜，石纹面，上面两摞书和保温杯
	s.solid_box(1.56, 0.04, z - 0.40, 2.00, 0.50, z, S.GLOSS, Color("d9d3c5"))
	s.box(1.535, 0.50, z - 0.42, 2.025, 0.53, z, S.WALL_TILE, Color("e6ded6"))
	for y: float in [0.07, 0.25]:
		s.box(1.60, y, z - 0.412, 1.96, y + 0.155, z - 0.40, S.GLOSS, Color("e0dacd"))
		s.path([Vector3(1.73, y + 0.09, z - 0.415), Vector3(1.74, y + 0.07, z - 0.435), Vector3(1.82, y + 0.07, z - 0.435), Vector3(1.83, y + 0.09, z - 0.415)], 0.006, 6, S.CHROME, Color("b9bcc0"))
	for i in 7: s.ell(Vector3(1.69 + i * 0.03, 0.455 + 0.012 * cos(i - 3.0), z - 0.403), Vector3(0.018, 0.012, 0.006), 8, 5, S.GLOSS, Color("e0dacd"))
	for q in [[1.66, 11], [1.90, 5]]:
		for i in 10:
			var c: Color = [Color("2f6f8c"), Color("e3ddcc"), Color("3a3a3e"), Color("cfc7a8"), Color("2c5fa0"), Color("d8d3c4")][(i * q[1]) % 6]
			s.at(q[0] + s.rnd(-0.008, 0.008), 0.53 + i * 0.025, z - 0.20, s.rnd(-0.08, 0.08))
			s.box(-0.095, 0, -0.13, 0.095, 0.024, 0.13, S.GLOSS, c)
			s.box(-0.097, 0.003, -0.128, 0.090, 0.021, 0.132, S.CLOTH, Color("ddd8c8"))
			s.pop()
	s.lathe(Vector3(1.79, 0.53, z - 0.36), [[0.001, 0], [0.033, 0.002], [0.033, 0.20], [0.028, 0.215], [0.030, 0.25], [0.001, 0.252]], 16, S.GLOSS, Color("23262c"))
	# 转椅，搭着花椅垫
	s.at(0.82, 0, 2.50, 2.5)
	for i in 5:
		var d := Vector3(cos(i * TAU / 5), 0, sin(i * TAU / 5))
		s.tube(Vector3(0, 0.09, 0), d * 0.24 + Vector3(0, 0.06, 0), 0.016, 0.012, 8, S.CHROME, Color("b9bcc0"))
		s.ell(d * 0.24 + Vector3(0, 0.028, 0), Vector3(0.026, 0.028, 0.026), 8, 6, S.GLOSS, INK)
	s.tube(Vector3(0, 0.08, 0), Vector3(0, 0.40, 0), 0.025, 0.022, 10, S.CHROME, Color("b9bcc0"))
	s.ell(Vector3(0, 0.44, 0), Vector3(0.23, 0.05, 0.22), 18, 8, S.GLOSS, INK)
	surface(8, 8, func(u: float, v: float) -> Vector3: return Vector3((u - 0.5) * 0.44, 0.49 + 0.022 * sin(u * PI) * sin(v * PI), (v - 0.5) * 0.42), Vector3.UP, S.CLOTH, WHITE, "cushion")
	for q in [[Vector3(-0.22, 0.49, 0.21), Vector3.RIGHT, Vector3.BACK], [Vector3(0.22, 0.49, 0.21), Vector3.FORWARD, Vector3.RIGHT], [Vector3(-0.22, 0.49, -0.21), Vector3.BACK, Vector3.LEFT]]: drape(q[0], q[1], 0.43, 0.15, 4, 0.01, q[2], "frill_grey")
	s.ell(Vector3(0, 0.70, -0.23), Vector3(0.19, 0.20, 0.045), 18, 10, S.GLOSS, INK)
	s.box(-0.03, 0.42, -0.255, 0.03, 0.62, -0.225, S.CHROME, Color("8d9194"))
	s.pop()
	slipper(1.95, 2.66, 0.2, Color("232a52"))
	slipper(2.10, 2.60, 0.5, Color("232a52"))

# ───────── 厨房 ─────────
func _kitchen() -> void:
	s = S.new(10)
	_fridges()
	_counters()
	_north_counter_things()
	_stove()
	_kitchen_table()
	_put(home, "厨房", s)

func _fridges() -> void:
	var grey := Color("7d7f82")
	s.solid_box(8.27, 0.03, 0.03, 8.87, 1.80, 0.62, S.GLOSS, grey)
	for q in [[0.05, 0.66, 0.62, 0.42], [0.67, 1.06, 0.34, 0.28], [1.07, 1.79, 0.0, 0.34]]:
		s.box(8.27, q[0], 0.62, 8.87, q[1], 0.66, S.GLOSS, Color("a7a9ad"))
		card(Vector3(8.57, (q[0] + q[1]) / 2, 0.6615), 0.58, q[1] - q[0] - 0.012, "fridge", "s", Color(0.8, 0, 1), Rect2(0, q[2], 1, q[3]))
	card(Vector3(8.80, 1.70, 0.663), 0.075, 0.115, "energy", "s", Color(0.4, 0, 1))
	s.lathe(Vector3(8.52, 1.80, 0.30), [[0.001, 0], [0.12, 0.0], [0.135, 0.22], [0.12, 0.25], [0.001, 0.26]], 24, S.GLOSS, Color("13292c"))
	s.box(8.49, 1.84, 0.42, 8.55, 1.98, 0.48, S.GLOSS, INK)
	heap(8.66, 0.1, 8.88, 0.45, 1.80, 0.10, 81, "", WHITE)
	# 冷柜，盖上铺着垫子，电饭锅
	s.solid_box(8.91, 0.03, 0.03, 9.45, 0.80, 0.58, S.GLOSS, Color("d9dbde"))
	s.box(8.90, 0.80, 0.02, 9.46, 0.86, 0.60, S.GLOSS, Color("d9dbde"))
	s.box(8.91, 0.795, 0.02, 9.45, 0.80, 0.59, S.PLAIN, Color("5f6265"))
	s.box(8.895, 0.86, 0.03, 9.465, 0.866, 0.605, S.GLOSS, Color("e4d79a"))
	for q in [[9.02, 0.50], [9.36, 0.48], [9.0, 0.18]]: s.tube(Vector3(q[0], 0.866, q[1]), Vector3(q[0], 0.868, q[1]), 0.045, 0.045, 12, S.GLOSS, Color("b49a2c"), true)
	card(Vector3(9.13, 0.42, 0.582), 0.40, 0.40, "freezer", "s", Color(0.8, 0, 1))
	card(Vector3(9.38, 0.72, 0.582), 0.07, 0.11, "energy", "s", Color(0.4, 0, 1))
	s.box(9.33, 0.12, 0.58, 9.40, 0.25, 0.586, S.GLOSS, WHITE)
	s.tube(Vector3(9.365, 0.20, 0.586), Vector3(9.365, 0.20, 0.60), 0.021, 0.019, 14, S.CHROME, Color("b9bcc0"), true)
	s.lathe(Vector3(9.18, 0.868, 0.28), [[0.001, 0], [0.12, 0.004], [0.135, 0.03], [0.14, 0.16], [0.142, 0.175], [0.125, 0.215], [0.05, 0.245], [0.001, 0.248]], 28, S.GLOSS, Color("e3ddd0"))
	s.box(9.13, 0.90, 0.405, 9.23, 1.0, 0.43, S.GLOSS, Color("a9963a"))
	s.box(9.145, 0.95, 0.43, 9.215, 0.985, 0.433, S.GLOSS, Color("2b3522"))
	s.box(9.14, 1.10, 0.20, 9.22, 1.125, 0.36, S.GLOSS, Color("d5cfc2"))
	# 桶装水
	s.lathe(Vector3(9.61, 0, 0.74), [[0.001, 0.005], [0.12, 0], [0.13, 0.02], [0.125, 0.12], [0.13, 0.14], [0.13, 0.30], [0.10, 0.36], [0.035, 0.40], [0.033, 0.44]], 22, S.GLOSS, Color("5d93bd"))
	s.tube(Vector3(9.61, 0.43, 0.74), Vector3(9.61, 0.475, 0.74), 0.037, 0.037, 14, S.GLOSS, Color("1f62c4"), true)

func _counters() -> void:
	var y := 0.84
	var stone := Color("e2e2df")
	# 北边：三个抽屉、两扇门，黑把手
	s.solid_box(9.48, 0.10, 0.0, 10.99, 0.80, 0.53, S.GREY_WOOD, GREY)
	s.box(9.48, 0, 0.0, 11.54, 0.10, 0.48, S.GREY_WOOD, S.dim(GREY, 0.7))
	for q in [[9.48, 10.04, 0.11, 0.335], [9.48, 10.04, 0.34, 0.565], [9.48, 10.04, 0.57, 0.795], [10.045, 10.51, 0.11, 0.795], [10.515, 10.985, 0.11, 0.795]]:
		s.box(q[0], q[2], 0.53, q[1], q[3], 0.548, S.GLOSS, WHITE)
		var c: float = (q[0] + q[1]) / 2
		for k: float in [-0.06, 0.06]: s.box(c + k - 0.012, q[3] - 0.075, 0.548, c + k + 0.012, q[3] - 0.055, 0.575, S.GLOSS, INK)
		s.box(c - 0.07, q[3] - 0.07, 0.568, c + 0.07, q[3] - 0.06, 0.578, S.GLOSS, INK)
	# 东边：浅木色带框的门，银把手
	s.solid_box(11.01, 0.10, 0.53, 11.54, 0.80, 2.2, S.GREY_WOOD, GREY)
	s.box(11.06, 0, 0.53, 11.54, 0.10, 2.2, S.GREY_WOOD, S.dim(GREY, 0.7))
	var pale := Color("cfcac0")
	for i in 4:
		var a := 0.56 + i * 0.41
		var b := a + 0.40
		s.box(10.992, 0.11, a, 11.01, 0.795, b, S.GREY_WOOD, pale)
		for q in [[a, 0.11, a + 0.055, 0.795], [b - 0.055, 0.11, b, 0.795], [a, 0.11, b, 0.17], [a, 0.73, b, 0.795]]: s.box(10.982, q[1], q[0], 10.992, q[3], q[2], S.GREY_WOOD, pale)
		s.box(10.984, 0.20, a + 0.085, 10.992, 0.70, b - 0.085, S.GREY_WOOD, pale)
		s.path([Vector3(10.982, 0.755, (a + b) / 2 - 0.07), Vector3(10.962, 0.745, (a + b) / 2 - 0.06), Vector3(10.962, 0.745, (a + b) / 2 + 0.06), Vector3(10.982, 0.755, (a + b) / 2 + 0.07)], 0.007, 6, S.CHROME, Color("a9adb0"))
	# 台面，给水槽留洞
	s.box(9.47, 0.80, 0.0, 10.97, y, 0.56, S.QUARTZ, stone)
	for q in [[10.97, 0.0, 11.54, 0.66], [10.97, 1.04, 11.54, 2.2], [10.97, 0.66, 11.09, 1.04], [11.46, 0.66, 11.54, 1.04]]: s.box(q[0], 0.80, q[1], q[2], y, q[3], S.QUARTZ, stone)
	s.col(9.47, 0.79, 0, 11.54, y, 0.56)
	s.col(10.97, 0.79, 0.56, 11.54, y, 2.2)
	var steel := Color("9ea2a5")
	for q in [[11.075, 0.645, 11.475, 0.675], [11.075, 1.025, 11.475, 1.055], [11.075, 0.645, 11.105, 1.055], [11.445, 0.645, 11.475, 1.055]]: s.box(q[0], y, q[1], q[2], y + 0.006, q[3], S.CHROME, steel)
	s.box(11.09, 0.66, 0.66, 11.46, 0.665, 1.04, S.CHROME, S.dim(steel, 0.7))
	for q in [[11.09, 0.66, 11.092, 1.04], [11.458, 0.66, 11.46, 1.04], [11.09, 0.66, 11.46, 0.662], [11.09, 1.038, 11.46, 1.04]]: s.box(q[0], 0.665, q[1], q[2], y, q[3], S.CHROME, S.dim(steel, 0.8))
	s.tube(Vector3(11.49, y, 0.80), Vector3(11.49, 0.94, 0.80), 0.02, 0.018, 12, S.CHROME, Color("c4c8ca"))
	s.path([Vector3(11.49, 0.92, 0.80), Vector3(11.49, 1.10, 0.80), Vector3(11.46, 1.16, 0.80), Vector3(11.39, 1.18, 0.81), Vector3(11.33, 1.15, 0.82), Vector3(11.32, 1.05, 0.82)], 0.011, 10, S.CHROME, Color("c4c8ca"))
	s.box(11.46, 0.95, 0.72, 11.50, 0.965, 0.79, S.CHROME, Color("c4c8ca"))
	# 吊柜：东墙五扇，南凹进去的地方四扇，顶上灰收口
	for q in [[11.20, 0.0, 11.54, 2.2], [9.42, 2.41, 11.24, 2.75]]:
		s.solid_box(q[0], 1.72, q[1], q[2], 2.31, q[3], S.GREY_WOOD, GREY)
		s.box(q[0] + 0.02, 2.31, q[1], q[2], LOW, q[3], S.GREY_WOOD, S.dim(GREY, 0.75))
	_cupboards_x(11.20, -1, 0.0, 2.2, 1.735, 2.305, 5, WHITE)
	_cupboards_z(2.41, -1, 9.42, 11.24, 1.735, 2.305, 4, WHITE)
	# 东北角包着管子的灰板
	s.box(11.30, y, 0.0, 11.54, 1.72, 0.26, S.GREY_WOOD, GREY)
	s.tube(Vector3(11.46, y, 2.12), Vector3(11.46, 1.72, 2.12), 0.035, 0.035, 14, S.CHROME, Color("8d9194"))
	s.tube(Vector3(11.46, 1.42, 2.12), Vector3(11.46, 1.46, 2.12), 0.042, 0.042, 14, S.CHROME, Color("7c8083"), true)

func _north_counter_things() -> void:
	var y := 0.84
	# 黑铁架：下面微波炉，上面碗柜
	for x: float in [9.50, 10.07]:
		for z: float in [0.06, 0.42]: s.box(x, y, z, x + 0.02, 1.40, z + 0.02, S.GLOSS, INK)
		s.box(x, 1.38, 0.06, x + 0.02, 1.40, 0.44, S.GLOSS, INK)
	s.box(9.50, 1.20, 0.06, 10.09, 1.215, 0.44, S.GLOSS, INK)
	s.box(9.50, 0.86, 0.42, 10.09, 0.875, 0.44, S.GLOSS, INK)
	soft_box(9.54, 0.845, 0.05, 10.05, 1.13, 0.40, 0.008, S.GLOSS, Color("e4e5e6"))
	s.box(9.56, 0.865, 0.40, 9.92, 1.11, 0.412, S.GLOSS, Color("d8dadb"))
	s.tube(Vector3(9.895, 0.90, 0.43), Vector3(9.895, 1.08, 0.43), 0.011, 0.011, 8, S.GLOSS, WHITE, true)
	s.tube(Vector3(9.985, 0.995, 0.40), Vector3(9.985, 0.995, 0.42), 0.027, 0.025, 16, S.GLOSS, Color("a9adb0"), true)
	s.box(9.945, 1.07, 0.40, 10.025, 1.09, 0.403, S.PLAIN, Color("6b6b6b"))
	soft_box(9.62, 1.215, 0.10, 9.98, 1.34, 0.36, 0.01, S.GLOSS, Color("e0d6bd"))
	s.push(Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(0, 1.34, 0.12)))
	s.box(9.62, 0, 0, 9.98, 0.17, 0.02, S.GLOSS, Color("6b5a35"))
	s.pop()
	for i in 4: s.tube(Vector3(9.72 + i * 0.04, 1.36, 0.22), Vector3(9.73 + i * 0.04, 1.365, 0.22), 0.07, 0.07, 18, S.GLOSS, [WHITE, Color("3b5ca0"), Color("c8452f"), Color("e6e0cf")][i], true)
	basin(Vector3(9.80, 1.50, 0.14), 0.07, 0.04, Color("dcd5c2"))
	jar(9.60, 1.215, 0.40, 0.042, 0.11, Color("c27a2c"), Color("d9cfa0"))
	bottle(10.02, 1.215, 0.40, 0.036, 0.24, Color("2f8f3c"), Color("e6c81f"), Color("d8d23a"))
	# 盆、碗、橙子
	basin(Vector3(10.23, y, 0.20), 0.125, 0.085, Color("1f5f66"))
	basin(Vector3(10.23, y + 0.05, 0.20), 0.12, 0.07, Color("2b53b0"))
	basin(Vector3(10.42, y, 0.30), 0.075, 0.04, Color("e2ddd0"))
	s.ell(Vector3(10.42, y + 0.035, 0.30), Vector3(0.075, 0.035, 0.075), 18, 8, S.CHROME, Color("b9bcc0"))
	s.ell(Vector3(10.42, y + 0.08, 0.30), Vector3(0.014, 0.014, 0.014), 8, 6, S.GLOSS, Color("d4652a"))
	jar(10.56, y, 0.19, 0.035, 0.10, Color("cfd6d4"), Color("b98a5c"))
	basin(Vector3(10.70, y, 0.36), 0.105, 0.075, Color("a9c4b0"))
	for q in [[-0.04, -0.03], [0.04, -0.02], [0.0, 0.045], [-0.055, 0.035]]: s.ell(Vector3(10.70 + q[0], y + 0.07, 0.36 + q[1]), Vector3(0.036, 0.033, 0.036), 12, 8, S.GLOSS, Color("e0802a"))
	s.tube(Vector3(10.46, y + 0.026, 0.47), Vector3(10.60, y + 0.026, 0.47), 0.025, 0.025, 14, S.CLOTH, WHITE, true)
	soft_box(10.78, y, 0.12, 10.88, y + 0.15, 0.17, 0.01, S.GLOSS, Color("2e93a0"))
	# 窗台上的油盐酱醋
	for q in [[10.39, "b98a3c", "cfd2d4", 0.17], [10.56, "c9c23a", "c58a2a", 0.21], [10.66, "4a1d14", "c5402a", 0.27], [10.78, "b8281e", "e8e0d0", 0.17]]: bottle(q[0], 1.052, -0.06, 0.03, q[3], Color(q[1]), Color(q[2]), Color("d8b62c") if q[0] == 10.66 else Color(0, 0, 0, 0))
	s.tube(Vector3(10.475, 1.052, -0.06), Vector3(10.475, 1.12, -0.06), 0.034, 0.034, 14, S.GLOSS, Color("1f4f70"), true)
	# 挂杆上的勺子铲子，黄菜板，绿刀筒
	var rail := Color("5f8f92")
	s.tube(Vector3(10.90, 1.50, 0.055), Vector3(11.28, 1.50, 0.055), 0.008, 0.008, 8, S.GLOSS, Color("3a3d40"), true)
	for x: float in [10.92, 11.08, 11.26]: s.box(x - 0.012, 1.46, 0.0, x + 0.012, 1.52, 0.065, S.GLOSS, rail)
	s.push(Transform3D(Basis(Vector3.RIGHT, -0.10), Vector3(0, y, 0.07)))
	s.box(10.92, 0, 0, 11.20, 0.43, 0.018, S.GLOSS, Color("d9b41e"))
	s.pop()
	for q in [[10.97, "1f5a48", 0.045, "1f5a48"], [11.03, "c9a24a", 0.0, "a9adb0"], [11.08, "c4c8ca", 0.035, "b4b8bb"], [11.14, "c9a24a", 0.0, "c4c8ca"]]:
		s.tube(Vector3(q[0], 1.48, 0.075), Vector3(q[0], 1.26, 0.085), 0.007, 0.006, 6, S.CHROME if q[2] == 0.035 else S.GLOSS, Color(q[1]))
		if q[2] > 0: s.ell(Vector3(q[0], 1.22, 0.10), Vector3(q[2], 0.05, 0.02), 14, 8, S.CHROME if q[2] == 0.035 else S.GLOSS, Color(q[3]))
		else: s.box(q[0] - 0.035, 1.17, 0.082, q[0] + 0.035, 1.27, 0.088, S.CHROME, Color(q[3]))
	s.lathe(Vector3(11.21, 1.22, 0.10), [[0.001, 0.0], [0.05, 0.0], [0.062, 0.06]], 18, S.CHROME, Color("b4b8bb"))
	s.tube(Vector3(11.21, 1.28, 0.10), Vector3(11.21, 1.47, 0.08), 0.007, 0.009, 6, S.GLOSS, INK)
	for i in 14:  # 蒸架：一圈铁丝
		var a0 := i / 14.0 * TAU
		var a1 := (i + 1) / 14.0 * TAU
		for r: float in [0.085, 0.05]: s.tube(Vector3(10.895 + cos(a0) * r, 1.37 + sin(a0) * r, 0.03), Vector3(10.895 + cos(a1) * r, 1.37 + sin(a1) * r, 0.03), 0.0022, 0.0022, 4, S.CHROME, steel_wire())
	s.tube(Vector3(11.24, y, 0.36), Vector3(11.24, y + 0.18, 0.36), 0.055, 0.058, 20, S.GLOSS, Color("123f30"), true)
	for q in [[11.22, 0.35, "1b1c1f"], [11.26, 0.35, "1b1c1f"], [11.25, 0.385, "b98a3c"]]: s.tube(Vector3(q[0], y + 0.16, q[1]), Vector3(q[0] - 0.008, y + 0.27, q[1]), 0.011, 0.010, 8, S.GLOSS, Color(q[2]), true)
	heap(11.0, 0.02, 11.22, 0.10, 1.50, 0.06, 91, "", Color("3540a8"))
	# 插排
	s.box(9.455, 1.0, 0.0, 9.485, 1.25, 0.03, S.GLOSS, WHITE)

func steel_wire() -> Color: return Color("a9adb0")

func _stove() -> void:
	var y := 0.84
	# 黑玻璃灶台，两个灶眼
	s.box(11.07, y, 1.17, 11.48, y + 0.022, 1.86, S.GLOSS, Color("0f1012"))
	for z: float in [1.35, 1.67]:
		s.tube(Vector3(11.28, y + 0.022, z), Vector3(11.28, y + 0.045, z), 0.06, 0.045, 18, S.GLOSS, Color("2a2c2f"), true)
		for i in 4:
			var d := Vector3(cos(i * PI / 2 + 0.78), 0, sin(i * PI / 2 + 0.78))
			s.tube(Vector3(11.28, y + 0.058, z) + d * 0.05, Vector3(11.28, y + 0.062, z) + d * 0.115, 0.007, 0.007, 5, S.GLOSS, INK)
	for z: float in [1.47, 1.55]: s.tube(Vector3(11.115, y + 0.022, z), Vector3(11.115, y + 0.045, z), 0.019, 0.017, 14, S.CHROME, Color("a9adb0"), true)
	# 炒锅和蒸锅
	s.lathe(Vector3(11.28, y + 0.065, 1.35), [[0.001, 0], [0.07, 0.004], [0.13, 0.05], [0.15, 0.085]], 26, S.GLOSS, Color("26241f"))
	s.lathe(Vector3(11.28, y + 0.15, 1.35), [[0.152, 0], [0.12, 0.028], [0.04, 0.046], [0.001, 0.048]], 26, S.CHROME, Color("6d7073"))
	s.tube(Vector3(11.28, y + 0.195, 1.35), Vector3(11.28, y + 0.225, 1.35), 0.018, 0.022, 10, S.GLOSS, INK, true)
	s.tube(Vector3(11.16, y + 0.15, 1.29), Vector3(11.0, y + 0.19, 1.22), 0.014, 0.012, 8, S.GLOSS, INK, true)
	s.lathe(Vector3(11.28, y + 0.065, 1.67), [[0.001, 0], [0.08, 0.004], [0.145, 0.06], [0.158, 0.10]], 28, S.GLOSS, Color("1b1b1c"))
	s.tube(Vector3(11.28, y + 0.165, 1.67), Vector3(11.28, y + 0.235, 1.67), 0.155, 0.155, 28, S.CHROME, Color("b4b8bb"))
	s.lathe(Vector3(11.28, y + 0.235, 1.67), [[0.160, 0], [0.13, 0.026], [0.05, 0.042], [0.001, 0.044]], 28, S.CHROME, Color("8d9194"))
	s.tube(Vector3(11.28, y + 0.278, 1.67), Vector3(11.28, y + 0.305, 1.67), 0.016, 0.022, 10, S.GLOSS, INK, true)
	for z: float in [1.50, 1.84]: s.path([Vector3(11.24, y + 0.17, z), Vector3(11.24, y + 0.185, z + (0.02 if z > 1.6 else -0.02)), Vector3(11.32, y + 0.185, z + (0.02 if z > 1.6 else -0.02)), Vector3(11.32, y + 0.17, z)], 0.007, 6, S.GLOSS, INK)
	# 侧吸的黑玻璃油烟机
	var a := [Vector3(11.36, 1.28, 1.86), Vector3(11.54, 1.28, 1.86), Vector3(11.54, 1.28, 1.16), Vector3(11.36, 1.28, 1.16), Vector3(11.16, 1.71, 1.90), Vector3(11.54, 1.71, 1.90), Vector3(11.54, 1.71, 1.12), Vector3(11.16, 1.71, 1.12)]
	s.hexa(a, S.GLOSS, Color("101114"))
	var n := Vector3(-0.43, -0.2, 0).normalized()
	var face := func(u: float, v: float) -> Vector3: return Vector3(lerpf(11.36, 11.16, v), lerpf(1.28, 1.71, v), lerpf(1.18, 1.84, u)) + n * 0.004
	for i in 34: s.quad(face.call(0.2 + i * 0.0177, 0.44), face.call(0.208 + i * 0.0177, 0.44), face.call(0.208 + i * 0.0177, 0.53), face.call(0.2 + i * 0.0177, 0.53), n, S.CHROME, Color("a9adb0"))
	for q in [[0.14, 0.27], [0.73, 0.86]]: s.quad(face.call(q[0], 0.86), face.call(q[1], 0.86), face.call(q[1], 0.92), face.call(q[0], 0.92), n, S.CHROME, Color("c9c8a8"))
	for i in 4: s.quad(face.call(0.42 + i * 0.04, 0.87), face.call(0.44 + i * 0.04, 0.87), face.call(0.44 + i * 0.04, 0.91), face.call(0.42 + i * 0.04, 0.91), n, S.CHROME, Color("b9bcc0"))
	var e0: Vector3 = face.call(0.05, 0.80)
	pic(e0, face.call(0.0, 0.80), face.call(0.0, 0.96), face.call(0.05, 0.96), n, "energy", Color(0.4, 0, 1))
	s.box(11.33, 1.262, 1.14, 11.40, 1.285, 1.88, S.GLOSS, Color("1b1c1f"))
	# 墙上的擦丝器、抹布、洗洁精、厨房纸
	s.box(11.52, 1.02, 0.72, 11.535, 1.26, 0.80, S.WOOD, Color("8a5428"))
	s.box(11.515, 1.06, 0.73, 11.521, 1.17, 0.79, S.GLOSS, Color("d4502a"))
	drape(Vector3(11.525, 1.24, 0.93), Vector3.BACK, 0.07, 0.24, 2, 0.008, Vector3.LEFT, "", Color("c9c07a"))
	bottle(11.47, y, 1.09, 0.036, 0.24, Color("cf4a72"), Color("cf2f5a"), Color("e8dfe4"))
	s.box(11.495, 1.12, 1.03, 11.535, 1.50, 1.12, S.GLOSS, Color("e4e8ee"))
	s.box(11.492, 1.34, 1.028, 11.536, 1.50, 1.122, S.GLOSS, Color("4f8fd0"))
	socket(Vector3(11.533, 1.30, 1.98), "w")
	s.path([Vector3(11.52, 1.29, 1.98), Vector3(11.48, 1.12, 2.02), Vector3(11.40, 0.95, 2.14), Vector3(11.28, 0.88, 2.19)], 0.004, 5, S.GLOSS, WHITE)
	s.tube(Vector3(11.40, y, 2.06), Vector3(11.40, y + 0.09, 2.06), 0.033, 0.035, 14, S.GLOSS, Color("5d2016"), true)
	heap(11.0, 1.06, 11.1, 1.16, y, 0.04, 95, "", Color("6b2a4c"))

func _kitchen_table() -> void:
	# 铺着水果桌布的小桌
	var x0 := 10.02
	var x1 := 10.72
	var z0 := 1.80
	var z1 := 2.72
	var y := 0.75
	for q in [[x0 + 0.06, z0 + 0.06], [x1 - 0.06, z0 + 0.06], [x0 + 0.06, z1 - 0.06], [x1 - 0.06, z1 - 0.06]]: s.box(q[0] - 0.02, 0, q[1] - 0.02, q[0] + 0.02, y - 0.02, q[1] + 0.02, S.WOOD, Color("8a6a48"))
	s.box(x0 + 0.01, y - 0.03, z0 + 0.01, x1 - 0.01, y - 0.002, z1, S.WOOD, Color("a3835c"))
	s.col(x0, 0, z0, x1, y, z1)
	pic(Vector3(x0, y, z1), Vector3(x1, y, z1), Vector3(x1, y, z0), Vector3(x0, y, z0), Vector3.UP, "tablecloth", Color(0.45, 0, 1), Rect2(0.1, 0, 0.76, 1))
	for q in [[Vector3(x0, y, z0), Vector3.RIGHT, x1 - x0, Vector3.FORWARD, 0.42], [Vector3(x0, y, z0), Vector3.BACK, z1 - z0, Vector3.LEFT, 0.30], [Vector3(x1, y, z0), Vector3.BACK, z1 - z0, Vector3.RIGHT, 0.30]]:
		surface(24, 5, func(u: float, v: float) -> Vector3:
			var corner := absf(u * 2 - 1)
			return q[0] + q[1] * (u * q[2]) + Vector3.DOWN * v * (q[4] * (0.85 + 0.35 * pow(corner, 3))) + q[3] * (0.004 + v * (0.02 + 0.022 * sin(u * 15))), q[3], S.CLOTH, WHITE, "tablecloth", Rect2(0, 0.2, 1, 0.6))
	var steel := Color("b4b8bb")
	for q in [[10.36, 2.16, 0.13, 0.11], [10.56, 2.32, 0.095, 0.08]]:  # 扣着不锈钢盆的菜
		basin(Vector3(q[0], y, q[1]), q[2] * 1.1, 0.04, Color("e6e0cf"))
		s.lathe(Vector3(q[0], y + 0.04, q[1]), [[q[2] * 1.02, 0], [q[2], 0.012], [q[2] * 0.82, q[3] * 0.7], [q[2] * 0.45, q[3]], [0.001, q[3]]], 28, S.CHROME, steel)
	basin(Vector3(10.40, y, 1.93), 0.115, 0.03, Color("d9cdb8"))
	s.lathe(Vector3(10.40, y + 0.03, 1.93), [[0.112, 0], [0.105, 0.014], [0.001, 0.028]], 28, S.GLOSS, Color("221f56"))
	s.tube(Vector3(10.40, y + 0.055, 1.93), Vector3(10.40, y + 0.08, 1.93), 0.018, 0.022, 12, S.GLOSS, INK, true)
	s.tube(Vector3(10.16, y, 2.26), Vector3(10.16, y + 0.012, 2.26), 0.095, 0.10, 24, S.GLOSS, Color("e3c96a"), true)
	jar(10.14, y, 2.06, 0.042, 0.12, Color("5a5040"), INK)
	for q in [[10.16, 2.60], [10.07, 2.58]]: s.ell(Vector3(q[0], y + 0.055, q[1]), Vector3(0.04, 0.037, 0.04), 12, 8, S.GLOSS, Color("d9d04a"))
	basin(Vector3(10.12, y, 2.58), 0.085, 0.045, Color("dcd7c6"))
	s.tube(Vector3(10.07, y, 2.40), Vector3(10.07, y + 0.085, 2.40), 0.04, 0.042, 18, S.GLOSS, Color("e6e4dc"), true)
	s.lathe(Vector3(10.33, y, 2.56), [[0.001, 0], [0.07, 0.002], [0.075, 0.12], [0.055, 0.22], [0.048, 0.27], [0.03, 0.30], [0.001, 0.302]], 22, S.GLOSS, Color("4f7350"))
	s.path([Vector3(10.33, y + 0.25, 2.51), Vector3(10.33, y + 0.25, 2.45), Vector3(10.33, y + 0.08, 2.46), Vector3(10.33, y + 0.07, 2.49)], 0.011, 8, S.GLOSS, Color("4f7350"))
	s.box(10.52, y, 2.53, 10.60, y + 0.20, 2.60, S.GLOSS, Color("e3e6df"))
	s.box(10.518, y + 0.02, 2.528, 10.602, y + 0.10, 2.602, S.GLOSS, Color("4a3266"))
	s.tube(Vector3(10.42, y, 2.66), Vector3(10.42, y + 0.18, 2.66), 0.05, 0.05, 18, S.GLOSS, Color("1f6b44"), true)
	s.box(10.36, y + 0.18, 2.61, 10.5, y + 0.205, 2.71, S.GLOSS, Color("d8d4ca"))
	# 放水壶的灰架子
	for q in [[10.79, 2.34], [11.18, 2.34], [10.79, 2.68], [11.18, 2.68]]: s.box(q[0] - 0.012, 0, q[1] - 0.012, q[0] + 0.012, 0.84, q[1] + 0.012, S.GLOSS, Color("8f9296"))
	for h: float in [0.22, 0.50, 0.78]:
		s.box(10.78, h, 2.33, 11.19, h + 0.012, 2.69, S.GLOSS, Color("a3a6aa"))
		for q in [[10.78, 2.33, 11.19, 2.335], [10.78, 2.33, 10.785, 2.69], [11.185, 2.33, 11.19, 2.69]]: s.box(q[0], h, q[1], q[2], h + 0.05, q[3], S.GLOSS, Color("a3a6aa"))
	s.col(10.78, 0, 2.33, 11.19, 0.84, 2.69)
	s.lathe(Vector3(10.90, 0.79, 2.52), [[0.001, 0], [0.07, 0.0], [0.068, 0.18], [0.06, 0.20], [0.001, 0.205]], 22, S.GLOSS, WHITE)
	s.path([Vector3(10.90, 0.97, 2.46), Vector3(10.90, 0.96, 2.40), Vector3(10.90, 0.84, 2.40), Vector3(10.90, 0.83, 2.455)], 0.010, 8, S.GLOSS, WHITE)
	jar(11.07, 0.79, 2.54, 0.048, 0.17, Color("8f979a"), Color("54585b"))
	heap(10.80, 2.36, 11.16, 2.66, 0.51, 0.17, 101, "", Color("c5cad2"))
	heap(10.80, 2.36, 11.16, 2.66, 0.23, 0.17, 103, "", Color("4c7a5e"))
	# 墙上的厨房纸、塑料袋、插座
	s.box(10.10, 1.06, 2.725, 10.24, 1.46, 2.748, S.GLOSS, Color("e4e8ee"))
	s.box(10.095, 1.30, 2.722, 10.245, 1.47, 2.749, S.GLOSS, Color("4f8fd0"))
	s.path([Vector3(11.235, 1.52, 2.40), Vector3(11.225, 1.40, 2.34), Vector3(11.22, 1.30, 2.36)], 0.002, 4, S.GLOSS, WHITE)
	s.path([Vector3(11.235, 1.52, 2.40), Vector3(11.225, 1.40, 2.46), Vector3(11.22, 1.30, 2.44)], 0.002, 4, S.GLOSS, WHITE)
	s.box(11.19, 1.16, 2.33, 11.235, 1.31, 2.40, S.GLOSS, Color("d8e6ee"))
	s.box(11.185, 1.14, 2.41, 11.235, 1.30, 2.48, S.GLOSS, Color("7cb83a"))
	s.box(10.80, 1.02, 2.72, 10.84, 1.16, 2.75, S.GLOSS, WHITE)
	chair(9.66, 2.36, PI / 2)
	# 椅子底下的绿盆、靠墙的扫把簸箕
	basin(Vector3(9.74, 0, 2.50), 0.14, 0.10, Color("7f9a54"))
	s.tube(Vector3(10.90, 0.02, 2.22), Vector3(10.93, 1.12, 2.27), 0.011, 0.011, 8, S.CHROME, Color("a9adb0"))
	s.tube(Vector3(10.925, 0.94, 2.262), Vector3(10.932, 1.16, 2.272), 0.015, 0.015, 8, S.GLOSS, Color("1f7a62"), true)
	s.hexa([Vector3(10.80, 0.0, 2.28), Vector3(10.98, 0.0, 2.28), Vector3(10.98, 0.0, 2.20), Vector3(10.80, 0.0, 2.20), Vector3(10.84, 0.12, 2.27), Vector3(10.95, 0.12, 2.27), Vector3(10.95, 0.12, 2.23), Vector3(10.84, 0.12, 2.23)], S.GLOSS, Color("1f7a62"))

# ───────── 卫生间 ─────────
func _bathroom() -> void:
	s = S.new(11)
	# 马桶，黑毛圈垫，盖子掀着
	var tx := 7.35
	soft_box(tx - 0.19, 0.36, 0.02, tx + 0.19, 0.74, 0.19, 0.02, S.GLOSS, WHITE)
	s.lathe(Vector3(tx, 0, 0.42), [[0.125, 0], [0.115, 0.10], [0.135, 0.22], [0.19, 0.36], [0.195, 0.40], [0.15, 0.40], [0.10, 0.28], [0.001, 0.24]], 28, S.GLOSS, WHITE)
	s.box(tx - 0.10, 0, 0.06, tx + 0.10, 0.36, 0.40, S.GLOSS, WHITE)
	s.col(tx - 0.19, 0, 0.02, tx + 0.19, 0.42, 0.60)
	s.col(tx - 0.19, 0.36, 0.02, tx + 0.19, 0.74, 0.19)
	s.push(Transform3D(Basis(Vector3.RIGHT, -1.40), Vector3(tx, 0.42, 0.24)))
	for i in 28:
		var a0 := i / 28.0 * TAU
		var a1 := (i + 1) / 28.0 * TAU
		var p := func(a: float) -> Vector3: return Vector3(cos(a) * 0.145, 0, 0.23 + sin(a) * 0.19)
		s.tube(p.call(a0), p.call(a1), 0.042, 0.042, 8, S.CLOTH, Color("1a1a1b"))
	s.pop()
	surface(12, 12, func(u: float, v: float) -> Vector3:
		var a := u * TAU
		return Vector3(tx + cos(a) * v * 0.18, 0.655 + sin(a) * v * 0.22, 0.205 + 0.01 * v), Vector3.BACK, S.GLOSS, WHITE)
	# 马桶刷、垃圾桶、地漏
	s.box(7.08, 0, 0.10, 7.15, 0.12, 0.17, S.GLOSS, Color("4b9a9c"))
	s.tube(Vector3(7.115, 0.08, 0.135), Vector3(7.11, 0.42, 0.12), 0.01, 0.012, 8, S.GLOSS, Color("6bb8b8"), true)
	soft_box(7.62, 0, 0.12, 7.82, 0.28, 0.34, 0.015, S.GLOSS, Color("17383c"))
	soft_box(7.61, 0.28, 0.11, 7.83, 0.33, 0.35, 0.012, S.GLOSS, Color("d3a52c"))
	s.box(7.65, 0.33, 0.14, 7.79, 0.345, 0.32, S.GLOSS, Color("21484c"))
	s.box(6.90, 0.001, 0.50, 7.0, 0.004, 0.60, S.CHROME, Color("7c8083"))
	# 窗台上的洗衣液、肥皂盒
	pump(7.16, 1.052, -0.05, 0.028, 0.14, Color("d9a9b8"), INK)
	pump(7.28, 1.052, -0.05, 0.034, 0.17, Color("c8642a"), Color("d8752c"))
	bottle(7.40, 1.052, -0.05, 0.036, 0.22, Color("2f9a86"), Color("dfe8e6"), Color("b87fc0"))
	s.box(7.455, 1.052, -0.08, 7.515, 1.12, -0.02, S.GLOSS, Color("d9b02c"))
	s.box(7.525, 1.052, -0.08, 7.59, 1.14, -0.02, S.GLOSS, WHITE)
	for q in [[7.54, "4b9a78"], [7.56, "d9a24a"], [7.58, "5a7fb8"]]: s.tube(Vector3(q[0], 1.10, -0.05), Vector3(q[0] + 0.008, 1.22, -0.05), 0.005, 0.005, 5, S.GLOSS, Color(q[1]))
	# 北墙毛巾杆：绿毛巾、灰手套、浴花
	for x: float in [6.66, 7.02]: s.box(x - 0.025, 1.17, 0, x + 0.025, 1.22, 0.05, S.GLOSS, Color("2a2c2e"))
	s.tube(Vector3(6.66, 1.195, 0.05), Vector3(7.02, 1.195, 0.05), 0.008, 0.008, 8, S.GLOSS, Color("2a2c2e"))
	drape(Vector3(6.82, 1.205, 0.06), Vector3.RIGHT, 0.17, 0.24, 2, 0.006, Vector3.BACK, "", Color("1f6b40"))
	drape(Vector3(6.69, 1.205, 0.06), Vector3.RIGHT, 0.11, 0.13, 2, 0.008, Vector3.BACK, "", Color("8a8c9c"))
	s.ell(Vector3(6.70, 0.99, 0.06), Vector3(0.06, 0.055, 0.045), 14, 10, S.CLOTH, Color("c9c2b4"), 0.35)
	s.ell(Vector3(6.62, 1.0, 0.045), Vector3(0.035, 0.07, 0.025), 10, 8, S.CLOTH, Color("3aa84a"), 0.2)
	_bath_corner()
	_bath_east()
	_bath_west()
	_put(home, "卫生间", s)

# 东北角的黑下水管、紫红护板、挂篮，沿墙的白水管
func _bath_corner() -> void:
	s.tube(Vector3(8.02, 0, 0.12), Vector3(8.02, LOW, 0.12), 0.055, 0.055, 16, S.GLOSS, Color("17181a"))
	s.tube(Vector3(8.02, 0.95, 0.12), Vector3(8.02, 1.02, 0.12), 0.066, 0.066, 16, S.GLOSS, Color("222426"), true)
	s.box(7.84, 0.08, 0.01, 7.95, 1.92, 0.05, S.GLOSS, Color("3c1620"))
	s.box(7.95, 0.10, 0.03, 8.0, 0.95, 0.05, S.GREY_WOOD, Color("a8a39a"))
	s.path([Vector3(8.09, LOW, 0.18), Vector3(8.09, 1.5, 0.17), Vector3(8.10, 1.42, 0.18)], 0.008, 6, S.GLOSS, PIPE)
	s.box(8.09, 1.30, 0.14, 8.14, 1.43, 0.24, S.GLOSS, WHITE)
	s.ell(Vector3(8.07, 1.06, 0.30), Vector3(0.06, 0.09, 0.08), 12, 8, S.CLOTH, Color("dcd8cc"), 0.2)
	s.box(8.02, 0.80, 0.26, 8.135, 0.815, 0.52, S.GLOSS, Color("737d84"))
	for q in [[8.02, 0.26, 8.026, 0.52], [8.02, 0.26, 8.135, 0.266], [8.02, 0.514, 8.135, 0.52]]: s.box(q[0], 0.80, q[1], q[2], 0.87, q[3], S.GLOSS, Color("737d84"))
	s.tube(Vector3(8.08, 0.85, 0.40), Vector3(8.08, 0.865, 0.51), 0.033, 0.033, 14, S.CLOTH, WHITE, true)
	s.tube(Vector3(8.08, 0.815, 0.31), Vector3(8.08, 0.89, 0.31), 0.026, 0.032, 14, S.CLOTH, Color("cdb894"), true)
	s.box(8.10, 0.82, 0.34, 8.12, 1.10, 0.37, S.GLOSS, Color("3aa88a"))
	for k: float in [0.40, 0.435]:
		s.path([Vector3(6.32, k, 1.78), Vector3(6.32, k, 0.03), Vector3(7.80, k + 0.02, 0.03), Vector3(7.84, k, 0.06)], 0.011, 8, S.GLOSS, PIPE)
		s.path([Vector3(7.94, k, 0.08), Vector3(8.11, k - 0.04, 0.36), Vector3(8.11, k - 0.06, 1.50)], 0.011, 8, S.GLOSS, PIPE)

func _bath_east() -> void:
	var x := 8.14
	# 立柱盆
	s.lathe(Vector3(7.93, 0, 1.46), [[0.105, 0], [0.075, 0.10], [0.07, 0.60], [0.09, 0.66]], 20, S.GLOSS, WHITE)
	s.push(Transform3D(Basis.from_scale(Vector3(0.86, 1, 1.12)), Vector3(7.94, 0.64, 1.46)))
	s.lathe(Vector3.ZERO, [[0.08, 0], [0.18, 0.06], [0.225, 0.15], [0.228, 0.17], [0.19, 0.17], [0.15, 0.10], [0.04, 0.07], [0.001, 0.07]], 32, S.GLOSS, WHITE)
	s.pop()
	s.box(8.02, 0.78, 1.26, x, 0.82, 1.66, S.GLOSS, WHITE)
	s.tube(Vector3(7.94, 0.71, 1.46), Vector3(7.94, 0.716, 1.46), 0.022, 0.022, 14, S.CHROME, Color("a9adb0"), true)
	s.col(7.74, 0, 1.23, x, 0.82, 1.69)
	s.tube(Vector3(8.07, 0.81, 1.50), Vector3(8.07, 0.87, 1.50), 0.022, 0.02, 12, S.CHROME, Color("c4c8ca"), true)
	s.tube(Vector3(8.07, 0.855, 1.50), Vector3(7.96, 0.845, 1.49), 0.013, 0.012, 10, S.CHROME, Color("c4c8ca"), true)
	s.tube(Vector3(8.07, 0.87, 1.50), Vector3(8.03, 0.90, 1.50), 0.011, 0.008, 8, S.CHROME, Color("c4c8ca"), true)
	pump(8.08, 0.82, 1.32, 0.03, 0.12, Color("e6e8ea"), Color("1f55a8"))
	# 镜子
	s.box(x - 0.012, 1.02, 1.10, x - 0.004, 1.76, 1.72, S.CHROME, Color("e4e8ea"))
	# 三层玻璃架，银杆，洗漱瓶子
	for y: float in [1.12, 1.38, 1.64]:
		s.quad(Vector3(7.98, y, 0.58), Vector3(7.98, y, 1.06), Vector3(8.12, y, 1.06), Vector3(8.12, y, 0.58), Vector3.UP, -1, Color.WHITE)
		s.box(7.98, y - 0.008, 0.58, 8.12, y - 0.002, 1.06, S.GLOSS, Color("a9c4bb"))
		for yy: float in [0.0, 0.035]: s.tube(Vector3(7.975, y + yy, 0.56), Vector3(7.975, y + yy, 1.08), 0.006, 0.006, 8, S.CHROME, Color("c4c8ca"), true)
		for z: float in [0.58, 1.06]: s.tube(Vector3(7.975, y, z), Vector3(8.13, y, z), 0.006, 0.006, 8, S.CHROME, Color("c4c8ca"))
	for z: float in [0.60, 1.04]: s.tube(Vector3(8.11, 1.04, z), Vector3(8.11, 1.70, z), 0.008, 0.008, 8, S.CHROME, Color("c4c8ca"), true)
	for q in [[1.64, 0.72, "c9c0b4", 0.10], [1.64, 0.78, "d98aa0", 0.17], [1.64, 0.85, "a9cfa0", 0.14], [1.64, 0.90, "1c2848", 0.15], [1.64, 0.95, "1c2848", 0.17], [1.64, 1.01, "54585c", 0.14],
			[1.38, 0.63, "8a4a2c", 0.06], [1.38, 0.68, "a9c97a", 0.11], [1.38, 0.74, "7a3a5c", 0.10], [1.38, 0.80, "e6e6e8", 0.12],
			[1.12, 0.66, "dfe3e6", 0.08], [1.12, 0.71, "3a78c0", 0.10], [1.12, 0.76, "e6e8ea", 0.11], [1.12, 0.90, "2348a0", 0.12], [1.12, 0.94, "2348a0", 0.12], [1.12, 1.0, "cf7aa8", 0.16]]: bottle(8.05, q[0] + 0.001, q[1], 0.019, q[3], Color(q[2]), S.dim(Color(q[2]), 0.8))
	jar(8.05, 1.121, 0.83, 0.034, 0.05, Color("2a2320"), Color("b9964a"))
	soft_box(8.0, 1.381, 0.86, 8.10, 1.46, 1.02, 0.015, S.GLOSS, Color("c9d8a8"))
	s.push(Transform3D(Basis(Vector3.BACK, PI / 2 + 0.2), Vector3(8.06, 1.74, 0.62)))
	s.tube(Vector3(0, -0.008, 0), Vector3(0, 0.008, 0), 0.08, 0.08, 24, S.GLOSS, Color("c22a2a"), true, S.CHROME, Color("e4e8ea"))
	s.pop()
	# 架子底下挂的毛巾
	s.tube(Vector3(7.99, 1.03, 0.58), Vector3(7.99, 1.03, 1.06), 0.006, 0.006, 8, S.CHROME, Color("c4c8ca"), true)
	for q in [[0.60, 0.08, 0.33, "cf3f86"], [0.66, 0.11, 0.42, "e59aa8"], [0.80, 0.09, 0.22, "8f9aa0"], [0.88, 0.10, 0.30, "c2a878"], [0.98, 0.09, 0.34, "6d7880"]]: drape(Vector3(7.985, 1.035, q[0]), Vector3.BACK, q[1], q[2], 2, 0.011, Vector3.LEFT, "", Color(q[3]))
	# 红搪瓷盆、洗衣液、拖把桶
	s.push(Transform3D(Basis(Vector3.BACK, 1.25), Vector3(8.09, 0.62, 0.98)))
	basin(Vector3.ZERO, 0.16, 0.08, Color("b5231f"))
	s.pop()
	for q in [[8.02, 0.95, "2f9a6c", 0.26, "e0e6e4"], [8.03, 1.10, "e4e6e8", 0.25, "7a9ac0"], [7.96, 1.20, "2c74c0", 0.24, "e4e6e8"], [8.06, 0.80, "d9b02c", 0.20, "c98a2a"]]:
		soft_box(q[0] - 0.045, 0, q[1] - 0.055, q[0] + 0.045, q[3] * 0.8, q[1] + 0.055, 0.015, S.GLOSS, Color(q[2]))
		s.tube(Vector3(q[0], q[3] * 0.8, q[1]), Vector3(q[0], q[3], q[1]), 0.022, 0.02, 10, S.GLOSS, Color(q[4]), true)
	var pink := Color("cf8f8c")
	basin(Vector3(7.86, 0, 0.86), 0.145, 0.22, pink)
	basin(Vector3(7.90, 0, 0.64), 0.11, 0.24, pink)
	s.tube(Vector3(7.90, 0.235, 0.64), Vector3(7.90, 0.265, 0.64), 0.125, 0.12, 22, S.GLOSS, Color("4d5054"), true)
	s.ell(Vector3(7.90, 0.28, 0.64), Vector3(0.07, 0.035, 0.07), 14, 8, S.CLOTH, Color("b9a98c"), 0.3)
	s.tube(Vector3(7.90, 0.28, 0.64), Vector3(7.97, 1.40, 0.585), 0.013, 0.013, 8, S.GLOSS, Color("1f7a6c"), true)
	s.tube(Vector3(7.90, 0.28, 0.64), Vector3(7.905, 0.36, 0.636), 0.024, 0.018, 10, S.GLOSS, Color("5a3a9a"))

func _bath_west() -> void:
	var x := 6.29
	# 电热水器，横挂
	s.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(6.50, 1.94, 0.72)))
	s.lathe(Vector3.ZERO, [[0.001, 0], [0.16, 0.0], [0.185, 0.025], [0.19, 0.05], [0.19, 0.70], [0.185, 0.725], [0.16, 0.75], [0.001, 0.75]], 36, S.GLOSS, Color("dcd3dd"))
	s.pop()
	surface(10, 10, func(u: float, v: float) -> Vector3:
		var a := lerpf(0.75, -0.75, v)
		return Vector3(6.50 + cos(a) * 0.1915, 1.94 + sin(a) * 0.1915, lerpf(1.41, 0.78, u)), Vector3.RIGHT, S.GLOSS, WHITE, "heater")
	for q in [[0.98, "c02a22"], [1.12, "2c62b0"]]:
		s.tube(Vector3(6.48, 1.76, q[0]), Vector3(6.48, 1.68, q[0]), 0.020, 0.018, 12, S.GLOSS, WHITE, true)
		s.tube(Vector3(6.48, 1.755, q[0]), Vector3(6.48, 1.745, q[0]), 0.023, 0.023, 12, S.GLOSS, Color(q[1]), true)
	s.path([Vector3(6.48, 1.68, 0.98), Vector3(6.46, 1.58, 0.98), Vector3(6.36, 1.55, 1.0), Vector3(6.31, 1.50, 1.02)], 0.009, 8, S.CHROME, Color("b4b8bb"))
	s.path([Vector3(6.48, 1.68, 1.12), Vector3(6.46, 1.60, 1.10), Vector3(6.36, 1.55, 1.06), Vector3(6.31, 1.28, 1.06)], 0.009, 8, S.CHROME, Color("b4b8bb"))
	# 花洒和软管
	s.box(x, 1.50, 0.36, x + 0.025, 1.64, 0.44, S.GLOSS, Color("173a2c"))
	s.tube(Vector3(6.34, 1.52, 0.40), Vector3(6.39, 1.72, 0.39), 0.013, 0.015, 10, S.CHROME, Color("c4c8ca"))
	s.tube(Vector3(6.385, 1.74, 0.39), Vector3(6.41, 1.73, 0.38), 0.035, 0.05, 20, S.CHROME, Color("c4c8ca"), true)
	var hose := []
	for i in 17:
		var u := i / 16.0
		hose.append(Vector3(6.345, lerpf(1.52, 1.54, u) - 0.62 * sin(u * PI), lerpf(0.40, 0.98, u)))
	s.path(hose, 0.008, 8, S.CHROME, Color("9ea2a5"))
	s.path([Vector3(6.305, 1.28, 1.80), Vector3(6.305, 0.98, 1.80), Vector3(6.305, 0.98, 1.10), Vector3(6.305, 1.28, 1.06), Vector3(6.305, 0.44, 1.02)], 0.011, 8, S.GLOSS, PIPE)
	s.box(x, 1.03, 1.22, x + 0.04, 1.16, 1.34, S.GLOSS, WHITE)
	# 罩着银灰布套的洗衣机
	var silver := Color("8f9195")
	s.solid_box(6.34, 0.04, 1.22, 6.88, 0.86, 1.80, S.CLOTH, silver)
	surface(8, 8, func(u: float, v: float) -> Vector3: return Vector3(lerpf(6.33, 6.89, u), 0.865 + 0.015 * noise.get_noise_2d(u * 3, v * 3), lerpf(1.21, 1.81, v)), Vector3.UP, S.CLOTH, Color("a0a2a6"))
	for q in [[Vector3(6.89, 0.865, 1.21), Vector3.BACK, 0.60, Vector3.RIGHT], [Vector3(6.33, 0.865, 1.21), Vector3.RIGHT, 0.56, Vector3.FORWARD]]:
		drape(q[0], q[1], q[2], 0.12, 10, 0.005, q[3], "", Color("a6a8ac"))
		drape(q[0] + Vector3.DOWN * 0.11, q[1], q[2], 0.03, 16, 0.009, q[3], "", WHITE)
	card(Vector3(6.883, 0.36, 1.50), 0.24, 0.17, "pillow_rainbow", "e", Color(0.1, 0, 0.9))
	s.path([Vector3(6.36, 0.90, 1.30), Vector3(6.55, 0.92, 1.26), Vector3(6.84, 0.90, 1.34), Vector3(6.93, 0.80, 1.36), Vector3(6.93, 0.45, 1.34), Vector3(6.96, 0.30, 1.37)], 0.020, 10, S.GLOSS, Color("a3a6a8"))
	heap(6.42, 1.45, 6.72, 1.72, 0.87, 0.06, 111, "", Color("9aa89a"))
	heap(6.60, 1.30, 6.74, 1.46, 0.87, 0.06, 113, "", Color("d9a02c"))
	# 西北角摞着的盆
	s.push(Transform3D(Basis(Vector3.BACK, -0.95) * Basis(Vector3.RIGHT, 0.25), Vector3(6.43, 0.24, 0.34)))
	for q in [[0.25, 0.0, "184a38"], [0.205, 0.035, "63c49c"], [0.19, 0.06, "2c4f8c"], [0.175, 0.085, "c8892a"]]: basin(Vector3(0, q[1], 0), q[0], 0.08, Color(q[2]))
	s.pop()
	basin(Vector3(6.54, 0, 0.94), 0.17, 0.20, Color("d9b0a4"))
	# 南墙上挂的直发夹、吹风机
	s.box(6.50, 1.12, 1.855, 6.53, 1.36, 1.875, S.GLOSS, Color("b8241f"))
	s.box(6.36, 1.13, 1.85, 6.40, 1.28, 1.875, S.GLOSS, Color("3ab5b0"))
	s.tube(Vector3(6.33, 1.13, 1.845), Vector3(6.46, 1.11, 1.845), 0.026, 0.022, 12, S.GLOSS, WHITE, true)
	s.path([Vector3(6.515, 1.12, 1.86), Vector3(6.56, 0.95, 1.86), Vector3(6.50, 0.90, 1.865), Vector3(6.42, 1.0, 1.865), Vector3(6.38, 1.13, 1.865)], 0.003, 5, S.GLOSS, INK)

# ───────── 阳台（照片里没拍到）─────────
func _balcony() -> void:
	s = S.new(12)
	var y1 := FH - 0.16
	s.quad(Vector3(3.02, 0.002, -1.44), Vector3(6.17, 0.002, -1.44), Vector3(6.17, 0.002, Z0), Vector3(3.02, 0.002, Z0), Vector3.UP, S.FLOOR_TILE, FLOOR)
	s.col(2.92, -0.2, -1.54, 6.27, 0, Z0)
	for q in [[3.022, 1.0], [6.168, -1.0]]: s.quad(Vector3(q[0], 0, -1.44), Vector3(q[0], 0, Z0), Vector3(q[0], 0.9, Z0), Vector3(q[0], 0.9, -1.44), Vector3(q[1], 0, 0), S.PAINT, WHITE)
	s.box(2.92, y1 - 0.02, -1.54, 6.27, y1, -0.24, S.PAINT, CEIL)
	for q in [[2.92, -1.54, 6.27, -1.44], [2.92, -1.44, 3.02, -0.24], [6.17, -1.44, 6.27, -0.24]]: s.col(q[0], 0, q[1], q[2], y1, q[3])
	s.quad(Vector3(3.02, 0, -1.435), Vector3(6.17, 0, -1.435), Vector3(6.17, 0.9, -1.435), Vector3(3.02, 0.9, -1.435), Vector3.BACK, S.PAINT, WHITE)
	s.box(3.02, 0.90, -1.5, 6.17, 0.925, -1.38, S.QUARTZ, WHITE)
	s.glass(Vector3(2.92, 0.9, -1.47), Vector3(6.27, 0.9, -1.47), Vector3(6.27, y1, -1.47), Vector3(2.92, y1, -1.47), Vector3.BACK)
	for x: float in [2.95, 6.24]: s.glass(Vector3(x, 0.9, -1.47), Vector3(x, 0.9, -0.24), Vector3(x, y1, -0.24), Vector3(x, y1, -1.47), Vector3.RIGHT)
	# 外墙这面刷白，露出门窗洞
	for q in [[3.02, 0, 3.45, y1], [5.55, 0, 6.17, y1], [4.25, 0, 5.55, 0.9], [3.45, 2.2, 5.55, y1]]: s.quad(Vector3(q[0], q[1], -0.246), Vector3(q[2], q[1], -0.246), Vector3(q[2], q[3], -0.246), Vector3(q[0], q[3], -0.246), Vector3.FORWARD, S.PAINT, WHITE)
	# 晾衣杆、两件衣服、几盆花、纸箱
	for z: float in [-0.75, -1.05]: s.tube(Vector3(3.05, 2.35, z), Vector3(6.14, 2.35, z), 0.012, 0.012, 8, S.CHROME, Color("c4c8ca"))
	for q in [[4.9, "8fa6bd", 0.42], [5.35, "d8d3c8", 0.46], [5.75, "5c6478", 0.34]]:
		drape(Vector3(q[0] - q[2] / 2, 2.26, -0.75), Vector3.RIGHT, q[2], 0.66, 3, 0.02, Vector3.BACK, "", Color(q[1]))
		s.path([Vector3(q[0] - q[2] / 2, 2.25, -0.75), Vector3(q[0], 2.31, -0.75), Vector3(q[0] + q[2] / 2, 2.25, -0.75)], 0.005, 5, S.GLOSS, Color("3a6aa8"))
		s.tube(Vector3(q[0], 2.31, -0.75), Vector3(q[0], 2.355, -0.75), 0.003, 0.003, 4, S.CHROME, Color("c4c8ca"))
	for q in [[4.85, 0.10, "8a4a2c"], [5.15, 0.085, "d9d6cc"], [5.42, 0.09, "6c7a86"]]:
		pot(Vector3(q[0], 0, -1.24), q[1], 0.16, Color(q[2]))
		for i in 16:
			var a := s.rnd(0, TAU)
			s.blade(Vector3(q[0], 0.14, -1.24), a, s.rnd(0.25, 0.42), 0.022, s.rnd(1.0, 1.4), s.rnd(0.3, 0.6), s.vary(Color("4f8a3c"), 0.2), 0.0, 3)
	s.solid_box(5.72, 0, -1.36, 6.12, 0.34, -0.96, S.PLAIN, Color("a8835a"))
	s.box(5.89, 0.341, -1.36, 5.95, 0.343, -0.96, S.GLOSS, Color("c9ad80"))
	_put(home, "阳台", s)

# ───────── 灯和开关 ─────────
func _lamp(parent: Node3D, nm: String, q: Shaper, pos: Vector3, off: Vector3, color: Color, energy: float, reach: float, shadow := true) -> MeshInstance3D:
	var mi := q.build(nm)
	mi.mesh = _save(mi.mesh, nm)
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_instance_shader_parameter("glow", 1.0)
	var l := OmniLight3D.new()
	l.name = "光"
	l.position = off
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 1.1
	l.light_size = 0.05
	l.light_specular = 0.18
	l.light_volumetric_fog_energy = 0.0
	l.shadow_enabled = shadow
	l.shadow_bias = 0.03
	l.shadow_normal_bias = 1.0
	l.distance_fade_enabled = true
	l.distance_fade_begin = 70.0
	l.distance_fade_shadow = 24.0
	l.distance_fade_length = 20.0
	l.add_to_group("自管灯", true)
	mi.add_child(l)
	parent.add_child(mi)
	return mi

func _switch(nm: String, title: String, o: Vector3, face: String, lamps: Array) -> void:
	var b := _body(nm, 2, [[-0.065, -0.065, -0.015, 0.065, 0.065, 0.015]])
	b.set_script(load("res://脚本/电灯.gd"))
	b.title = title
	var list: Array[Node3D] = []
	list.assign(lamps)
	b.lamps = list
	b.position = o
	b.rotation.y = {s = 0.0, n = PI, e = PI / 2, w = -PI / 2}[face]
	s = S.new(13)
	card(Vector3(0, 0, 0.003), 0.15, 0.15, "switch", "s", Color(0.6, 0, 1))
	s.box(-0.04, -0.04, 0.003, -0.001, 0.04, 0.012, S.GLOSS, WHITE)
	s.box(0.001, -0.04, 0.003, 0.04, 0.04, 0.012, S.GLOSS, WHITE)
	var mi := s.build("面板")
	mi.mesh = _save(mi.mesh, "开关")
	b.add_child(mi)
	b.add_child(_audio("声音", "click", -12))
	home.add_child(b)

func _round_lamp(r: float, k: float) -> Shaper:
	s = S.new(14)
	s.lathe(Vector3.ZERO, [[0.001, -0.085], [r * 0.8, -0.085], [r, -0.07], [r, -0.005]], 32, S.GLOW, Color("f2f4ff"))
	glowing(s, k)
	return s

func _panel_lamp(w: float, d: float) -> Shaper:
	s = S.new(15)
	s.box(-w / 2, -0.008, -d / 2, w / 2, -0.002, d / 2, S.GLOW, Color("f6f7ff"))
	glowing(s, 2.6)
	return s

func _lamps() -> void:
	var cool := Color(0.96, 0.975, 1.0)
	var hall := _lamp(home, "客厅灯", _round_lamp(0.23, 2.2), Vector3(4.75, TOP, 1.45), Vector3(0, -0.26, 0), cool, 1.0, 8.5)
	var entry := _lamp(home, "入户灯", _round_lamp(0.12, 1.8), Vector3(7.75, TOP, 2.65), Vector3(0, -0.24, 0), cool, 0.5, 4.5)
	var bed := _lamp(home, "卧室灯", _round_lamp(0.22, 2.2), Vector3(1.25, TOP, 1.75), Vector3(0, -0.26, 0), cool, 0.85, 6.5)
	var bath := _lamp(home, "卫生间灯", _panel_lamp(0.30, 0.30), Vector3(7.2, LOW, 0.95), Vector3(0, -0.14, 0), Color(1, 0.985, 0.95), 0.7, 5.0)
	var cook := _lamp(home, "厨房灯", _panel_lamp(0.30, 0.60), Vector3(10.0, LOW, 1.15), Vector3(0, -0.14, 0), Color(1, 0.99, 0.965), 0.8, 6.0)
	var dry := _lamp(home, "阳台灯", _round_lamp(0.11, 1.4), Vector3(4.6, FH - 0.18, -0.85), Vector3(0, -0.22, 0), Color(1, 0.93, 0.80), 0.55, 4.5, false)
	_switch("客厅开关", "客厅灯", Vector3(6.62, 1.25, 3.35), "n", [hall])
	_switch("入户开关", "门厅灯", Vector3(9.30, 1.25, 2.72), "w", [entry])
	_switch("卫生间开关", "卫生间灯", Vector3(7.92, 1.25, 2.0), "s", [bath])
	_switch("厨房开关", "厨房灯", Vector3(8.14, 1.25, 2.0), "s", [cook])
	_switch("卧室开关", "卧室灯", Vector3(2.20, 1.25, 3.35), "n", [bed])
	_switch("阳台开关", "阳台灯", Vector3(3.22, 1.25, 0.0), "s", [dry])
	# 楼道、一层门厅、雨棚底下，一直亮着
	var top := floor_y(HOME_FLOOR)
	for q in [["楼道灯", Vector3(8.6, top + TOP, 4.39), 0.85], ["楼道灯东", Vector3(14.2, top + TOP, 4.39), 0.6], ["门厅灯", Vector3(9.9, G + 2.6, 2.4), 1.1], ["雨棚灯", Vector3(9.8, 2.62, -1.0), 0.9]]:
		_lamp(root_node, q[0], _round_lamp(0.16, 1.8), PLAN + q[1], Vector3(0, -0.24, 0), Color(1, 0.94, 0.84), q[2], 7.5, q[0] != "楼道灯东")

# 屋里不吃天光：每间一个室内反射探针，盒子伸进墙里；相通的两间要叠一点，不然接缝处是黑的
func _probes() -> void:
	var top := floor_y(HOME_FLOOR)
	var cool := Color(0.80, 0.86, 0.95)
	var warm := Color(0.95, 0.90, 0.82)
	for q in [["卧室", -0.24, 3.01, -0.1, 3.45, top, cool, TOP], ["客厅", 2.91, 6.28, -0.24, 3.45, top, cool, TOP], ["入户", 6.13, 9.36, 1.89, 3.53, top, cool, TOP],
			["卫生间", 6.23, 8.19, -0.24, 2.0, top, warm, LOW], ["厨房", 8.19, 11.6, -0.24, 2.01, top, warm, LOW], ["厨房南", 9.36, 11.6, 1.90, 2.81, top, warm, LOW],
			["楼道", 4.5, 17.5, 3.42, 5.50, top, warm, TOP], ["门厅", 6.95, 12.45, -0.24, 5.50, G, warm, 2.6]]:
		var p := ReflectionProbe.new()
		p.name = "室内" + q[0]
		p.size = Vector3(q[2] - q[1], q[7] + 0.2, q[4] - q[3])
		p.position = PLAN + Vector3((q[1] + q[2]) / 2, q[5] + q[7] / 2, (q[3] + q[4]) / 2)
		p.origin_offset = Vector3(0, 0.1, 0)
		p.interior = true
		p.blend_distance = 0.05
		p.box_projection = true
		p.ambient_mode = ReflectionProbe.AMBIENT_COLOR
		p.ambient_color = q[6]
		p.ambient_color_energy = 0.9  # 进了游戏由 城市的家.gd 按灯和窗帘算
		p.intensity = 1.0
		p.add_to_group("自管灯", true)
		p.max_distance = 30.0
		root_node.add_child(p)

func _zones() -> void:
	var top := floor_y(HOME_FLOOR)
	for q in [["城市的家", 0.0, 11.6, -1.5, 3.4, top, 2.8], ["十三层楼道", 4.5, 17.5, 3.6, 5.4, top, 2.8], ["家的楼下", -8.0, 37.0, -22.0, 18.0, -2.0, 30.0]]:
		var a := Area3D.new()
		a.name = q[0]
		a.add_to_group("地名", true)
		a.monitoring = false
		a.monitorable = false
		a.collision_layer = 0
		a.collision_mask = 0
		a.position = PLAN + Vector3((q[1] + q[2]) / 2, q[5] + q[6] / 2, (q[3] + q[4]) / 2)
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(q[2] - q[1], q[6], q[4] - q[3])
		cs.shape = b
		a.add_child(cs)
		root_node.add_child(a)
	# 按 J 落在这儿，脸朝单元门
	var m := Marker3D.new()
	m.name = "家楼下"
	m.position = PLAN + Vector3(9.8, 0.12, -7.5)
	m.rotation.y = PI
	root_node.add_child(m)
	root_node.site = Vector2((X1 - X0) / 2, (Z1 - Z0) / 2)
	root_node.rooms = AABB(PLAN + Vector3(0, top - 0.2, -1.5), Vector3(11.6, 3.0, 4.95))
	root_node.building = AABB(PLAN + Vector3(0, 0, -0.2), Vector3(17.5, top + 2.9, 7.6))
