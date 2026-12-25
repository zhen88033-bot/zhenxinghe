extends RefCounted
## 写字楼里的家具和陈设，都是静态函数：给一支画笔，在原点画好。会动的在 写字楼动静.gd。
## 材质 60 往后只有 着色器/写字楼.gdshader 认，画完要用 build()/dress() 换上那份材质。
const Shapes := preload("res://工具/家居造型.gd")
const Parts := preload("res://脚本/楼房细部.gd")
enum {CEIL = 60, CARPET, MARBLE, ALU, FELT, SLAT, BRASS}
const INK := Color("23272e")
const WHITE := Color("eceae4")
const STEEL := Color("b4babf")
const GREEN := Color("4f7d42")
## 几套装修：木色、金属框、石材
const LOOKS := [
	{oak = Color("b08a62"), top = Color("d8c4a4"), metal = Color("2b2f34"), stone = Color("dcd8d0")},
	{oak = Color("80583a"), top = Color("e4e1da"), metal = Color("d6d6d2"), stone = Color("cfc8bc")},
	{oak = Color("c2a67e"), top = Color("cbb08a"), metal = Color("4a4f55"), stone = Color("b9bab8")}]
static var _paint: ShaderMaterial
static var _show: ShaderMaterial

static func paint() -> ShaderMaterial:
	if _paint == null:
		_paint = load("res://资源/实体.tres").duplicate()
		_paint.shader = load("res://着色器/写字楼.gdshader")
	return _paint

static func dress(m: ArrayMesh) -> ArrayMesh:
	for i in m.get_surface_count(): if m.surface_get_name(i) == "实体": m.surface_set_material(i, paint())
	return m

static func build(s: Shaper, title: String) -> MeshInstance3D:
	var mi := s.build(title)
	dress(mi.mesh)
	return mi

## 一批屏幕：list 里每块 {xf, size, kind, seed}，坐标是 parent 的。亮不亮由 写字楼动静.gd 改 custom 的 z
static func screens(parent: Node3D, list: Array) -> MultiMesh:
	if _show == null:
		_show = ShaderMaterial.new()
		_show.shader = load("res://着色器/办公屏.gdshader")
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = list.size()
	for i in list.size():
		var q: Dictionary = list[i]
		mm.set_instance_transform(i, q.xf * Transform3D(Basis.from_scale(Vector3(q.size.x, q.size.y, 1)), Vector3.ZERO))
		mm.set_instance_custom_data(i, Color(q.kind, q.seed, q.get("on", 0.0), q.size.x / q.size.y))
	var mi := MultiMeshInstance3D.new()
	mi.name = "屏幕"
	mi.multimesh = mm
	mi.material_override = _show
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mm

# ───────── 小件 ─────────
## 显示器，正面朝 +Z，at 是桌面上的一点。seat 是谁坐在跟前它才亮
static func monitor(s: Shaper, at: Vector3, yaw: float, out: Array, kind: int, seat: Vector3, w := .57, keys := true) -> void:
	var h := w * .585
	s.push(Transform3D(Basis(Vector3.UP, yaw), at))
	Shapes.soft_box(s, -.11, 0, -.1, .11, .012, .06, .004, Shaper.SATIN_STEEL, STEEL)
	s.box(-.022, .01, -.055, .022, .3, -.035, Shaper.SATIN_STEEL, STEEL)
	Shapes.soft_box(s, -w / 2, .12, -.022, w / 2, .12 + h, .006, .007, Shaper.GLOSS, INK)
	s.box(-w * .3, .17, -.04, w * .3, .1 + h * .8, -.022, Shaper.GLOSS, INK)
	out.append({xf = s.xf * Transform3D(Basis.IDENTITY, Vector3(0, .12 + h / 2, .0075)), size = Vector2(w - .016, h - .018), kind = kind, seed = s.rf(), seat = s.xf * (Transform3D(Basis(Vector3.UP, yaw), at).affine_inverse() * seat)})
	if keys: keyboard(s)
	s.pop()

static func keyboard(s: Shaper) -> void:
	s.box(-.21, 0, .2, .21, .013, .335, Shaper.GLOSS, INK)
	for r in 4: s.box(-.2, .013, .208 + r * .031, .2 if r < 3 else .12, .019, .232 + r * .031, Shaper.PLAIN, Color("4a5058"))
	s.box(.25, 0, .19, .43, .003, .35, Shaper.PLAIN, Color("3a4048"))
	s.ell(Vector3(.32, .015, .27), Vector3(.029, .018, .048), 10, 6, Shaper.GLOSS, Color("d9dadb"))

static func mug(s: Shaper, at: Vector3, c: Color) -> void:
	s.lathe(at, [[.001, .004], [.034, 0], [.039, .092], [.035, .092], [.032, .012]], 12, Shaper.GLOSS, c.lerp(WHITE, .35))
	for i in 5:
		var a := -PI / 2 + i * PI / 5
		var b := a + PI / 5
		s.tube(at + Vector3(.036 + cos(a) * .026, .048 + sin(a) * .028, 0), at + Vector3(.036 + cos(b) * .026, .048 + sin(b) * .028, 0), .005, .005, 5, Shaper.GLOSS, c.lerp(WHITE, .35))

static func papers(s: Shaper, at: Vector3, n: int, c: Color) -> void:
	for i in n:
		s.at(at.x, at.y + i * .021, at.z, s.rnd(-.14, .14))
		s.box(-.105, 0, -.148, .105, .02, .148, Shaper.PLAIN, [WHITE, c, Color("e8c98a"), Color("51606e")][(i + n) % 4])
		s.pop()

static func sprig(s: Shaper, at: Vector3, r := .1) -> void:
	s.lathe(at, [[.036, 0], [.05, .075], [.044, .075]], 10, Shaper.GLOSS, WHITE)
	for n in 11: s.leaf(at + Vector3.UP * .07, Vector3(cos(n * 2.4), s.rnd(.6, 1.6), sin(n * 2.4)), r * s.rnd(.8, 1.4), .035, s.vary(Color("5f8a3a"), .2), .02)

# ───────── 坐具 ─────────
## 网背椅，坐着的人朝 yaw 那边看（0 是 -Z）。坐垫高 .5，跟 写字楼.gd 的 SEAT 对着
static func chair(s: Shaper, x: float, z: float, yaw: float, c := Color("30363e"), y := 0.0) -> void:
	s.at(x, y, z, yaw)
	Shapes.stamp(s, "写字楼椅%s" % c.to_html(), func(m: Shaper):
		Shapes.soft_box(m, -.24, .43, -.25, .24, .5, .22, .025, Shaper.CLOTH, c)
		m.box(-.2, .405, -.2, .2, .43, .18, Shaper.PLAIN, INK)
		# 靠背：横着往里兜，腰那儿顶出来一点
		var p := func(u: float, v: float, back: float) -> Vector3:
			var px := (u - .5) * lerpf(.44, .38, v)
			return Vector3(px, lerpf(.6, 1.12, v), .3 - px * px * 1.1 - .035 * sin(v * PI * .9) + v * .05 + back)
		for i in 6: for j in 5:
			var a := i / 6.0
			var b := (i + 1) / 6.0
			var e := j / 5.0
			var f := (j + 1) / 5.0
			for t: float in [0.0, .022]:
				var n := func(u: float) -> Vector3: return Vector3((u - .5) * .9, .05, 1).normalized() * (-1.0 if t == 0 else 1.0)
				m.patch(p.call(a, e, t), p.call(b, e, t), p.call(b, f, t), p.call(a, f, t), n.call(a), n.call(b), n.call(b), n.call(a), c.lightened(.07 if t == 0 else .0), Shaper.CLOTH)
		var rim := []
		for q in [[0, 0], [.33, 0], [.67, 0], [1, 0], [1, .5], [1, 1], [.67, 1], [.33, 1], [0, 1], [0, .5], [0, 0]]: rim.append(p.call(float(q[0]), float(q[1]), .011))
		m.path(rim, .014, 6, Shaper.GLOSS, INK)
		m.path([Vector3(0, .42, .1), Vector3(0, .45, .3), Vector3(0, .62, .34), Vector3(0, .85, .31)], .02, 6, Shaper.GLOSS, INK)
		for k: float in [-1.0, 1.0]:
			m.path([Vector3(k * .2, .42, .02), Vector3(k * .285, .44, .02), Vector3(k * .285, .67, .02)], .013, 6, Shaper.GLOSS, INK)
			Shapes.soft_box(m, k * .285 - .035, .67, -.12, k * .285 + .035, .7, .13, .012, Shaper.GLOSS, INK)
		m.tube(Vector3(0, .1, 0), Vector3(0, .26, 0), .032, .032, 10, Shaper.GLOSS, INK)
		m.tube(Vector3(0, .26, 0), Vector3(0, .41, 0), .017, .017, 8, Shaper.CHROME, STEEL)
		for i in 5:
			var d := Vector3(cos(i * TAU / 5 + .3), 0, sin(i * TAU / 5 + .3))
			m.tube(Vector3(0, .115, 0), d * .29 + Vector3.UP * .075, .026, .014, 6, Shaper.GLOSS, INK)
			m.ell(d * .29 + Vector3.UP * .033, Vector3.ONE * .033, 8, 5, Shaper.PLAIN, INK)
		m.col(-.2, 0, -.2, .2, .5, .28))
	s.pop()

## 沙发，靠背在 -Z，人朝 +Z
static func sofa(s: Shaper, w: float, c: Color) -> void:
	var n := maxi(1, roundi(w / .75))
	Shapes.soft_box(s, -w / 2, .13, -.4, w / 2, .3, .36, .03, Shaper.CLOTH, c.darkened(.12))
	for i in n:
		var a := -w / 2 + .02 + i * (w - .04) / n
		var b := a + (w - .04) / n - .012
		Shapes.soft_box(s, a, .29, -.24, b, .45, .39, .045, Shaper.CLOTH, c)
		s.push(Transform3D(Basis(Vector3.RIGHT, -.16), Vector3(0, .42, -.27)))
		Shapes.soft_box(s, a, 0, -.09, b, .42, .08, .05, Shaper.CLOTH, c.lightened(.05))
		s.pop()
	for k: float in [-1.0, 1.0]: Shapes.soft_box(s, k * w / 2 - .075, .12, -.42, k * w / 2 + .075, .6, .38, .04, Shaper.CLOTH, c.darkened(.06))
	Shapes.soft_box(s, -w / 2, .12, -.45, w / 2, .7, -.36, .035, Shaper.CLOTH, c.darkened(.06))
	for x: float in [-w / 2 + .1, w / 2 - .1]: for z: float in [-.34, .3]: s.tube(Vector3(x, 0, z), Vector3(x, .13, z), .012, .018, 8, BRASS, Color("b98f56"))
	s.at(-w / 2 + .28, .5, -.06, .3)
	s.push(Transform3D(Basis(Vector3.RIGHT, -.35), Vector3.ZERO))
	Shapes.soft_box(s, -.19, -.04, -.05, .19, .32, .05, .045, Shaper.CLOTH, Color("d8b26a"))
	s.pop()
	s.pop()
	s.col(-w / 2 - .09, 0, -.45, w / 2 + .09, .6, .38)

static func stool(s: Shaper, x: float, z: float, c: Color) -> void:
	s.at(x, 0, z)
	s.lathe(Vector3.ZERO, [[.001, .7], [.17, .7], [.185, .73], [.18, .76], [.001, .77]], 18, Shaper.CLOTH, c)
	for i in 4:
		var d := Vector3(cos(i * PI / 2 + PI / 4), 0, sin(i * PI / 2 + PI / 4))
		s.tube(d * .21, d * .12 + Vector3.UP * .7, .013, .013, 6, ALU, INK)
		var e := Vector3(-d.z, 0, d.x)
		s.tube(d * .18 + Vector3.UP * .24, e * .18 + Vector3.UP * .24, .008, .008, 5, BRASS, Color("b98f56"))
	s.col(-.16, 0, -.16, .16, .7, .16)
	s.pop()

# ───────── 绿植、灯 ─────────
## 盆栽：0 琴叶榕那样一根杆子顶着叶子，1 龟背竹那样从根上散开，2 虎尾兰
static func plant(s: Shaper, p: Vector3, h: float, kind := 0) -> void:
	var r := .17 + h * .035
	s.lathe(p, [[r * .72, 0], [r, .36], [r * .93, .38], [r * .9, .31], [.001, .31]], 20, Shaper.GLOSS, [Color("d9d5cb"), Color("3f4448"), Color("b7785a")][kind])
	s.tube(p + Vector3.UP * .3, p + Vector3.UP * .325, r * .9, r * .9, 14, Shaper.SOIL, Color("4a3828"), true)
	var o := p + Vector3.UP * .32
	var tint := GREEN
	match kind:
		0:
			for b in 3:
				var a := b * TAU / 3 + s.rnd(0, 1)
				var top := o + Vector3(cos(a) * .16, h - .5, sin(a) * .16)
				var mid := o.lerp(top, .5) + Vector3(cos(a), 0, sin(a)) * .05
				s.path([o, mid, top], .014, 6, Shaper.WOOD, Color("6a5138"))
				for i in 15:
					var t := .35 + i / 15.0 * .68
					var q := i * 2.4 + b
					s.leaf(o.lerp(top, t), Vector3(cos(q), s.rnd(.2, .9), sin(q)), s.rnd(.2, .31), s.rnd(.11, .16), s.vary(tint, .2), .03)
		1:
			for i in 15:
				var q := i * 2.4
				var l := s.rnd(.4, .78) * h * .75
				var e := o + Vector3(cos(q) * l * .55, l * s.rnd(.65, 1.0), sin(q) * l * .55)
				s.path([o, o.lerp(e, .55) + Vector3.UP * l * .16, e], .007, 5, Shaper.LEAF, tint.darkened(.1))
				s.leaf(e, Vector3(cos(q), .15, sin(q)), s.rnd(.26, .4), s.rnd(.2, .3), s.vary(tint.darkened(.08), .18), .05)
		2:
			for i in 16:
				var q := i * 2.4
				var d := Vector3(cos(q), 0, sin(q))
				s.blade(o + d * s.rnd(.01, r * .55), q, s.rnd(.55, .85) * h, .06, s.rnd(1.3, 1.52), .02, s.vary(Color("5d7f4a"), .15), .02, 3)
	s.col(p.x - r, p.y, p.z - r, p.x + r, p.y + h * .6, p.z + r)

## 种花的长槽，长边沿 X
static func trough(s: Shaper, l: float, h: float, c: Color, mat := MARBLE) -> void:
	s.solid_box(-l / 2, 0, -.17, l / 2, h, .17, mat, c)
	s.box(-l / 2 + .03, h, -.14, l / 2 - .03, h + .006, .14, Shaper.SOIL, Color("4a3828"))
	for i in int(l * 15):
		var at := Vector3(s.rnd(-l / 2 + .05, l / 2 - .05), h, s.rnd(-.1, .1))
		var q := s.rnd(0, TAU)
		if i % 3 == 0: s.blade(at, q, s.rnd(.35, .6), .035, s.rnd(1.1, 1.45), s.rnd(.1, .35), s.vary(Color("6b8f4c"), .2), .04, 3)
		else: s.leaf(at + Vector3.UP * s.rnd(.02, .16), Vector3(cos(q), s.rnd(.5, 1.4), sin(q)), s.rnd(.17, .28), s.rnd(.07, .12), s.vary(GREEN, .22), .03)

static func pendant(s: Shaper, at: Vector3, top: float, r: float, c: Color) -> void:
	s.tube(at + Vector3.UP * r * .9, Vector3(at.x, top, at.z), .004, .004, 5, Shaper.PLAIN, INK)
	s.lathe(at, [[r, 0], [r * .92, r * .45], [r * .3, r * .85], [.02, r * .95]], 20, ALU, c)
	s.lathe(at, [[r * .97, .004], [r * .88, r * .42], [r * .28, r * .8]], 20, Shaper.PLAIN, WHITE)
	glow(s, at + Vector3.UP * r * .3, r * .34, Color("ffe6bd"), 2.2)

static func glow(s: Shaper, at: Vector3, r: float, c: Color, k: float) -> void:
	var u := Vector2(k, 0)
	for i in 10:
		var a := Vector3(cos(i * TAU / 10), 0, sin(i * TAU / 10)) * r
		var b := Vector3(cos((i + 1) * TAU / 10), 0, sin((i + 1) * TAU / 10)) * r
		for e: float in [-1.0, 1.0]: s.quad(at + a, at + b, at + b * .5 + Vector3.UP * e * r * .8, at + a * .5 + Vector3.UP * e * r * .8, (a + b).normalized() * .6 + Vector3.UP * e * .7, Shaper.GLOW, c, PackedVector2Array([u, u, u, u]))
		s.quad(at - Vector3.UP * r * .8, at + a * .5 - Vector3.UP * r * .8, at + b * .5 - Vector3.UP * r * .8, at - Vector3.UP * r * .8, Vector3.DOWN, Shaper.GLOW, c, PackedVector2Array([u, u, u, u]))

static func floor_lamp(s: Shaper, at: Vector3) -> void:
	s.tube(at, at + Vector3.UP * .025, .15, .15, 18, ALU, INK, true)
	s.path([at, at + Vector3(0, 1.4, 0), at + Vector3(.06, 1.62, 0), at + Vector3(.22, 1.7, 0)], .011, 6, BRASS, Color("b98f56"))
	s.push(Transform3D(Basis.IDENTITY, at + Vector3(.26, 1.5, 0)))
	s.lathe(Vector3.ZERO, [[.16, 0], [.11, .2]], 20, Shaper.CLOTH, Color("efe3c8"))
	glow(s, Vector3(0, .09, 0), .055, Color("ffdca8"), 2.4)
	s.pop()
	s.col(at.x - .12, 0, at.z - .12, at.x + .12, 1.6, at.z + .12)

# ───────── 工位 ─────────
## 面对面六个位子的一条，当中一道矮屏风，原点在正中。kind 是桌上东西的几种摆法，w 是一个位子多宽
static func bench(s: Shaper, kind: int, w: float, look: Dictionary, accent: Color, out: Array) -> void:
	var half := w * 1.5
	for k: float in [-1.0, 1.0]:
		var a := minf(k * .035, k * .72)
		var b := maxf(k * .035, k * .72)
		s.box(-half, .713, a, half, .738, b, Shaper.VENEER, look.top)
		s.box(-half, .738, a, half, .7405, b, Shaper.VENEER, look.top.lightened(.06))
		s.box(-half - .002, .711, minf(k * .72, k * .7225), half + .002, .741, maxf(k * .72, k * .7225), Shaper.PAINT, WHITE)
	s.box(-half + .05, .6, -.09, half - .05, .615, .09, ALU, look.metal)      # 走线槽
	for i in 4:
		var x := clampf((i - 1.5) * w, -half + .05, half - .05)
		for k: float in [-1.0, 1.0]:
			s.hexa([Vector3(x - .022, 0, k * .67 - .022), Vector3(x + .022, 0, k * .67 - .022), Vector3(x + .022, 0, k * .67 + .022), Vector3(x - .022, 0, k * .67 + .022),
				Vector3(x - .022, .713, k * .6 - .022), Vector3(x + .022, .713, k * .6 - .022), Vector3(x + .022, .713, k * .6 + .022), Vector3(x - .022, .713, k * .6 + .022)], ALU, look.metal)
		s.box(x - .022, .67, -.6, x + .022, .713, .6, ALU, look.metal)
	s.box(-half - .01, .74, -.016, half + .01, 1.13, .016, FELT, accent.lerp(Color("8d949a"), .5))
	s.box(-half - .014, 1.13, -.02, half + .014, 1.145, .02, ALU, look.metal)
	for i in 6:
		var k := -1.0 if i < 3 else 1.0
		var px := (i % 3 - 1) * w
		var q := kind * 5 + i
		var seat := Vector3(px, 0, k)
		var turn := 0.0 if k > 0 else PI
		if q % 3 == 1:   # 两块屏，斜着对人
			for e: float in [-1.0, 1.0]: monitor(s, Vector3(px + e * .29, .74, k * (.2 + .02)), turn - e * k * .22 * k, out, (q + int(e > 0) * 2) % 6, seat, .53, false)
			s.push(Transform3D(Basis(Vector3.UP, turn), Vector3(px, .74, k * .24)))
			keyboard(s)
			s.pop()
		else: monitor(s, Vector3(px, .74, k * .22), turn, out, (q * 5 + kind) % 6, seat)
		chair(s, px, k, PI if k < 0 else 0.0, [Color("30363e"), Color("3c4a55"), Color("4a4038")][(kind + i) % 3])
		# 各人桌上各样
		papers(s, Vector3(px - .55, .74, k * .42), q % 4, accent)
		if q % 3 != 1: mug(s, Vector3(px + .52, .74, k * .42), [accent, Color("b8322a"), Color("e8c04a")][q % 3])
		if q % 4 == 1: sprig(s, Vector3(px + .6, .74, k * .14))
		if q % 5 == 2:   # 相框
			s.push(Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, -.2), Vector3(px - .6, .745, k * .16)))
			s.box(-.07, 0, -.008, .07, .17, .008, Shaper.VENEER, look.oak)
			s.box(-.055, .015, .008, .055, .155, .01, Shaper.PLAIN, Color("a9c4d2"))
			s.pop()
		if q % 6 == 3:   # 台灯
			var o := Vector3(px - .6, .74, k * .2)
			s.tube(o, o + Vector3.UP * .015, .06, .06, 14, ALU, look.metal, true)
			s.path([o, o + Vector3(.05, .24, 0), o + Vector3(.2, .36, k * .06)], .007, 6, ALU, look.metal)
			Parts.lit(s, o.x + .14, .74 + .345, o.z + k * .06 - .03, o.x + .3, .74 + .355, o.z + k * .06 + .03, Color("ffe9c4"), 1.6)
		for n in 2 + q % 3:      # 屏风上钉的便签
			var x := px - .62 + n * .1 + s.rnd(0, .03)
			s.box(x, .95 + s.rnd(0, .08), k * .0165 - .001, x + .07, 1.03 + s.rnd(0, .02), k * .0165 + .001, Shaper.PLAIN, [Color("f0d264"), Color("8fd0c0"), Color("f0a08a"), WHITE][(n + q) % 4])
		# 桌下：带轮的活动柜，一半人还有主机
		var cx := px + .5
		s.box(cx - .19, .06, minf(k * .2, k * .66), cx + .19, .58, maxf(k * .2, k * .66), Shaper.PAINT, look.stone)
		for n in 3: s.box(cx - .18, .07 + n * .17, minf(k * .66, k * .672), cx + .18, .225 + n * .17, maxf(k * .66, k * .672), Shaper.PAINT, WHITE)
		for n in 3: s.box(cx - .06, .195 + n * .17, minf(k * .672, k * .682), cx + .06, .205 + n * .17, maxf(k * .672, k * .682), ALU, look.metal)
		if q % 2 == 0:
			s.box(px - .66, .05, minf(k * .12, k * .54), px - .48, .47, maxf(k * .12, k * .54), Shaper.GLOSS, INK)
			Parts.lit(s, px - .575, .42, minf(k * .54, k * .543), px - .565, .43, maxf(k * .54, k * .543), Color("7fd0ff"), 1.5)
		if q % 4 == 2: s.lathe(Vector3(px - .38, 0, k * .58), [[.09, 0], [.12, .28], [.11, .28], [.085, .02]], 14, ALU, INK)

# ───────── 工位岛腾出来的地方：都占 4.4×2.9，原点正中 ─────────
## 休闲角。seats 收 [坐的地方, 朝哪看]
static func lounge(s: Shaper, look: Dictionary, accent: Color, seats: Array) -> void:
	s.box(-2.0, .004, -1.35, 2.0, .018, 1.35, Shaper.RUG, accent.lerp(Color("cfc6b4"), .55))
	s.box(-1.86, .018, -1.21, 1.86, .02, 1.21, Shaper.RUG, Color("d8d0c0"))
	s.at(0, 0, -1.0)
	sofa(s, 2.2, accent.darkened(.15).lerp(Color("5f6670"), .3))
	s.pop()
	for k: float in [-1.0, 1.0]:
		seats.append([Vector3(k * .55, 0, -.92), Vector3(k * .55, 0, 3)])
		s.at(k * .85, 0, .98, PI - k * .35)
		sofa(s, .72, Color("b9a78c") if k < 0 else accent.lerp(WHITE, .25))
		s.pop()
		seats.append([Vector3(k * .85, 0, .92), Vector3(-k * .2, 0, -2)])
	s.lathe(Vector3(0, 0, .02), [[.2, 0], [.2, .02], [.03, .04], [.03, .36], [.42, .37], [.43, .39], [.001, .4]], 28, MARBLE, look.stone)
	s.col(-.36, 0, -.32, .36, .39, .38)
	papers(s, Vector3(-.12, .4, .05), 2, accent)
	mug(s, Vector3(.2, .4, .1), accent)
	sprig(s, Vector3(.05, .4, -.2), .09)
	floor_lamp(s, Vector3(-1.62, 0, -1.05))
	plant(s, Vector3(1.75, 0, -1.05), 1.7, 1)

## 站着聊的高桌：六把高凳、一块带轮白板、三盏吊灯
static func huddle(s: Shaper, look: Dictionary, accent: Color, top: float) -> void:
	s.box(-1.3, 1.0, -.38, 1.3, 1.045, .38, Shaper.VENEER, look.oak)
	for k: float in [-1.0, 1.0]:
		s.box(k * 1.05 - .03, 0, -.3, k * 1.05 + .03, 1.0, -.25, ALU, INK)
		s.box(k * 1.05 - .03, 0, .25, k * 1.05 + .03, 1.0, .3, ALU, INK)
		s.box(k * 1.05 - .03, 0, -.3, k * 1.05 + .03, .04, .3, ALU, INK)
	s.box(-1.05, .22, -.015, 1.05, .25, .015, ALU, INK)
	s.col(-1.3, 0, -.38, 1.3, 1.04, .38)
	for i in 6: stool(s, (i % 3 - 1) * .8, .68 if i < 3 else -.68, accent.lerp(Color("5b5148"), .35))
	papers(s, Vector3(-.5, 1.045, .1), 1, accent)
	mug(s, Vector3(.1, 1.045, -.12), accent)
	sprig(s, Vector3(.75, 1.045, 0))
	for i in 3: pendant(s, Vector3((i - 1) * .85, 1.95, 0), top, .16, [INK, look.oak, INK][i])
	s.at(-2.0, 0, 0, PI / 2)
	whiteboard(s, 1.7, accent)
	s.pop()

static func whiteboard(s: Shaper, w: float, accent: Color) -> void:
	for k: float in [-1.0, 1.0]:
		s.box(k * w / 2 - .02, .08, -.02, k * w / 2 + .02, 1.95, .02, ALU, STEEL)
		s.box(k * w / 2 - .02, .06, -.26, k * w / 2 + .02, .1, .26, ALU, STEEL)
		for z: float in [-.23, .23]: s.ell(Vector3(k * w / 2, .03, z), Vector3.ONE * .03, 8, 5, Shaper.PLAIN, INK)
	s.box(-w / 2, .85, -.012, w / 2, 1.92, .012, Shaper.GLOSS, Color("f6f6f2"))
	s.box(-w / 2 + .1, .82, .012, w / 2 - .1, .85, .07, ALU, STEEL)
	scribble(s, w, accent, .013)
	s.col(-w / 2, 0, -.1, w / 2, 1.9, .1)

## 白板上画的流程图、几行字、几张便签，画在 z 那个面上，朝 +Z
static func scribble(s: Shaper, w: float, accent: Color, z: float) -> void:
	var c := [Color("2a4a8a"), Color("b8322a"), INK]
	for i in 3:
		var x := -w / 2 + .12 + i * w * .2
		for e in [[0, 0, .24, .008], [0, .14, .24, .148], [0, 0, .008, .148], [.232, 0, .24, .148]]: s.box(x + e[0], 1.58 + e[1], z, x + e[2], 1.58 + e[3], z + .001, Shaper.PLAIN, c[i])
		s.box(x + .05, 1.65, z, x + .18, 1.66, z + .001, Shaper.PLAIN, c[2])
		if i < 2: s.box(x + .25, 1.65, z, x + w * .2 - .01, 1.657, z + .001, Shaper.PLAIN, c[2])
	for i in 6: s.box(-w / 2 + .12, 1.42 - i * .075, z, -w / 2 + .12 + w * [.4, .3, .45, .22, .38, .3][i], 1.43 - i * .075, z + .001, Shaper.PLAIN, c[i % 3])
	for i in 6: s.box(w * .16 + (i % 3) * .13, 1.2 + (i / 3) * .13, z, w * .16 + (i % 3) * .13 + .1, 1.3 + (i / 3) * .13, z + .002, Shaper.PLAIN, [Color("f0d264"), Color("8fd0c0"), Color("f0a08a"), accent][i % 4])

## 两间电话亭，开口朝 +Z，里头一张小桌一把凳
static func booths(s: Shaper, look: Dictionary, accent: Color, out: Array, seats: Array) -> void:
	for k: float in [-1.0, 1.0]:
		s.at(k * .86, 0, -.2)
		for e: float in [-1.0, 1.0]: s.solid_box(minf(e * .74, e * .8), 0, -.75, maxf(e * .74, e * .8), 2.25, .75, SLAT, look.oak, {("nx" if e > 0 else "px"): [FELT, accent.lerp(Color("70767c"), .4)]})
		s.solid_box(-.74, 0, -.75, .74, 2.25, -.69, FELT, accent.lerp(Color("70767c"), .4), {nz = [SLAT, look.oak]})
		s.box(-.8, 2.25, -.75, .8, 2.33, .75, ALU, INK)
		Parts.lit(s, -.35, 2.24, -.3, .35, 2.25, .1, Color("ffeccb"), 1.5)
		s.box(-.74, .003, -.69, .74, .014, .75, CARPET, Color("3b4046"))
		for e: float in [-1.0, 1.0]: s.box(e * .77 - .035, 0, .73, e * .77 + .035, 2.27, .77, ALU, INK)
		s.glass(Vector3(.12, .05, .74), Vector3(.74, .05, .74), Vector3(.74, 2.2, .74), Vector3(.12, 2.2, .74), Vector3.BACK)
		s.box(.1, 0, .73, .13, 2.25, .75, ALU, INK)
		s.col(.1, 0, .72, .76, 2.25, .77)
		Shapes.soft_box(s, -.7, .98, -.69, .7, 1.02, -.33, .01, Shaper.VENEER, look.top)
		s.col(-.7, 0, -.69, .7, 1.02, -.4)
		monitor(s, Vector3(0, 1.02, -.5), 0, out, 4, Vector3(0, 0, .1), .42, false)
		stool(s, 0, .12, accent)
		s.pop()
		s.box(k * .86 - .02, 2.1, .56, k * .86 + .02, 2.14, .575, Shaper.PLAIN, accent)
		seats.append([Vector3(k * .86, .25, -.08), Vector3(k * .86, 0, -3)])
	s.at(1.95, 0, .0, -PI / 2)
	trough(s, 1.7, .55, look.stone, MARBLE)
	s.pop()

## 储物柜排成一道墙，顶上种一溜绿植
static func lockers(s: Shaper, look: Dictionary, accent: Color) -> void:
	for z: float in [-.62, .62]:
		s.solid_box(-1.9, 0, z - .23, 1.9, 1.12, z + .23, Shaper.PAINT, look.stone)
		for e: float in [-1.0, 1.0]:
			for i in 8: for j in 2:
				var x := -1.88 + i * .47
				var pick := posmod(i * 7 + j * 3 + int(e), 5) == 0
				s.box(x, .05 + j * .53, z + e * .235 - .006, x + .455, .57 + j * .53, z + e * .235 + .006, Shaper.PAINT if pick else Shaper.VENEER, accent.lerp(WHITE, .3) if pick else look.oak)
				s.box(x + .39, .28 + j * .53, z + e * .247 - .006, x + .41, .36 + j * .53, z + e * .247 + .006, ALU, INK)
		s.at(0, 1.12, z)
		trough(s, 3.7, .2, look.metal, ALU)
		s.pop()

## 懒人角：两只豆袋、一张矮桌、一排书架
static func nook(s: Shaper, look: Dictionary, accent: Color, seats: Array) -> void:
	s.box(-2.0, .004, -1.3, 2.0, .018, 1.3, Shaper.RUG, Color("8f9a86").lerp(accent, .25))
	s.solid_box(-1.9, 0, -1.4, 1.9, .06, -1.05, Shaper.VENEER, look.oak)
	s.col(-1.9, 0, -1.4, 1.9, 1.45, -1.05)
	for y: float in [.5, .95, 1.42]: s.box(-1.9, y, -1.4, 1.9, y + .03, -1.05, Shaper.VENEER, look.oak)
	for i in 6: s.box(-1.9 + i * .754, .06, -1.4, -1.87 + i * .754, 1.42, -1.05, Shaper.VENEER, look.oak)
	for r in 3: for i in 5:
		var x := -1.84 + i * .754
		if (r + i) % 4 == 3: sprig(s, Vector3(x + .3, [.06, .53, .98][r], -1.2), .12)
		else:
			for j in 11:
				var w := s.rnd(.025, .045)
				s.box(x, [.06, .53, .98][r], -1.36, x + w, [.06, .53, .98][r] + s.rnd(.24, .36), -1.14, Shaper.PLAIN, s.vary([accent, Color("8a3b30"), Color("d9c6a8"), Color("35506e"), WHITE][s._seed % 5], .15))
				x += w + .004
	for k: float in [-1.0, 1.0]:
		s.lathe(Vector3(k * 1.05, 0, .35), [[.3, 0], [.46, .12], [.47, .26], [.36, .4], [.001, .43]], 20, Shaper.CLOTH, accent if k < 0 else Color("c8a058"))
		s.ell(Vector3(k * 1.05 + k * .13, .4, .35), Vector3(.31, .34, .42), 16, 10, Shaper.CLOTH, accent if k < 0 else Color("c8a058"))
		s.col(k * 1.05 - .36, 0, 0, k * 1.05 + .36, .4, .7)
		seats.append([Vector3(k * .95, -.06, .35), Vector3(-k * 3, 0, .3)])
	s.tube(Vector3(0, .3, .35), Vector3(0, .33, .35), .32, .32, 24, Shaper.VENEER, look.top, true)
	for i in 3: s.tube(Vector3(cos(i * TAU / 3) * .26, 0, .35 + sin(i * TAU / 3) * .26), Vector3(cos(i * TAU / 3) * .18, .3, .35 + sin(i * TAU / 3) * .18), .012, .016, 6, Shaper.VENEER, look.oak)
	mug(s, Vector3(.08, .33, .3), accent)
	s.col(-.28, 0, .07, .28, .33, .63)

# ───────── 大堂 ─────────
## 闸机的一只机箱，人从两边过，顺着 Z 走
static func gate(s: Shaper) -> void:
	Shapes.soft_box(s, -.085, .0, -.68, .085, .94, .68, .02, Shaper.SATIN_STEEL, Color("a9afb3"))
	Shapes.soft_box(s, -.1, .94, -.7, .1, .985, .7, .012, Shaper.GLOSS, INK)
	for k: float in [-1.0, 1.0]:
		s.box(k * .086 - .003, .1, -.5, k * .086 + .003, .8, .5, Shaper.GLOSS, Color("76838b"))
		Parts.lit(s, k * .0895 - .001, .82, -.6, k * .0895 + .001, .835, .6, Color("7fd8ff"), 1.4)
		s.box(-.05, .985, k * .5 - .07, .05, .992, k * .5 + .07, Shaper.GLOSS, Color("11151a"))
	s.col(-.1, 0, -.68, .1, .98, .68)

static func clock(s: Shaper, at: Vector3, r: float) -> void:   # 朝 -Z 挂着，指针另做
	s.tube(at, at + Vector3(0, 0, -.03), r, r, 32, ALU, INK, true)
	s.tube(at + Vector3(0, 0, -.03), at + Vector3(0, 0, -.032), r * .92, r * .92, 32, Shaper.PLAIN, WHITE, true)
	for i in 12:
		s.push(Transform3D(Basis(Vector3.BACK, i * TAU / 12), at))
		s.box(-r * .02, r * (.68 if i % 3 == 0 else .76), -.034, r * .02, r * .86, -.032, Shaper.PLAIN, INK)
		s.pop()
