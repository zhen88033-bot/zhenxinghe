extends Node3D
## 一栋走得进去的写字楼：裙楼正中的大堂、前台、真电梯，楼上每层一家公司。
## 坐标以楼底正中为原点，-Z 是临街的正门，y=0 是大堂地面。电梯停在哪层才布置哪层，别的层窗里照旧是画的。
const Folk := preload("res://脚本/户籍.gd")
const Near := preload("res://脚本/市区近景.gd")
const Block := preload("res://脚本/住宅楼.gd")
const Shapes := preload("res://工具/家居造型.gd")
const Grid := preload("res://脚本/走格.gd")
const Spot := preload("res://脚本/人生互动.gd")
const Parts := preload("res://脚本/楼房细部.gd")
const FONT := preload("res://资源/字体.tres")
const G := .12
const LIT := 40
const CX := 3.2          ## 楼芯（电梯、厕所）的半宽
const CZ := 4.6          ## 楼芯往后多深
const HALL := -4.4       ## 出电梯那块地方到哪儿为止，再往前是会议室
const HT := 2.95         ## 屋里净高
const LX := -1.3         ## 电梯在哪
const SEATW := 1.45        ## 一个工位多宽
const SEAT := -.36       ## 坐着的人脚底比地面低多少，跟 人生住宅.gd 的椅子一样
const INK := Color("23272e")
const WHITE := Color("eceae4")
const STEEL := Color("b4babf")

var info: Dictionary     # 户籍.gd 里这栋写字楼
var title := ""
var fh := 3.7
var base := 13.5         # 塔楼从多高起
var hx: float            # 裙楼半宽、半深
var hz: float
var tx: float            # 塔楼半宽、半深（到玻璃里皮）
var tz: float
var wide: float          # 大堂多宽
var lift: Lift
var storey := -1         # 布置好的是塔楼第几层（从 0 数），-1 没有
var room: Node3D
var spots := {}          # 地方 -> {at, look, seat}，坐标是这栋楼的
var grid
var ground               # 大堂的走格
var _tower: MultiMesh
var _podium: Array[MultiMeshInstance3D] = []
var _front: Shaper
var _leaves: Array[MeshInstance3D] = []
var _open := 0.0
var callers: Array = []  # 大门要给谁开：楼里.gd 每帧给

func setup(t: Dictionary, city: City) -> void:
	info = t
	title = Folk.tower_name(city, t)
	name = "写字楼"
	transform = (t.form as Transform3D) * Transform3D(Basis.IDENTITY, Vector3(0, G, 0))
	hx = t.low.size.x / 2
	hz = t.low.size.z / 2
	base = t.low.size.y - G
	fh = t.high.data.g
	tx = t.high.size.x / 2 - .16
	tz = t.high.size.z / 2 - .16
	var bays := Folk.lobby(t.low.size)
	wide = bays[1] * bays[2]
	_shell()
	_lobby(city)
	_lift()

func level(n: int) -> float: return 0.0 if n < 0 else base + n * fh   ## 塔楼第 n 层的地面；-1 是大堂
func stop_of(n: int) -> int: return n + 1                             ## 电梯第几站

func inside(p: Vector3) -> bool:
	var q := to_local(p)
	if absf(q.x) < wide / 2 + .1 and q.z > -hz - .1 and q.z < .5 and q.y > -.5 and q.y < 4.4: return true
	return absf(q.x) < tx + .1 and absf(q.z) < tz + .1 and q.y > -.5 and q.y < base + info.high.size.y and (q.y > base - .5 or absf(q.x) < CX and q.z > 0)

## 站在塔楼哪一层；大堂 -1，电梯井半路上算最近的一层
func storey_at(p: Vector3) -> int:
	var y := to_local(p).y
	return -1 if y < base / 2 else clampi(roundi((y - base) / fh), 0, info.storeys - 1)

# ───────── 外壳 ─────────
static func _paint_mm(mesh: Mesh, list: Array) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i in list.size():
		var q: Dictionary = list[i]
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(q.size), Vector3(0, q.y, 0)))
		mm.set_instance_color(i, q.color)
		mm.set_instance_custom_data(i, q.data)
	return mm

static func _wall(s: Shaper, side: int, a: float, b: float, y0: float, y1: float) -> void:
	var n: Vector3 = [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT][side]
	var r := Vector3.UP.cross(n)
	var o := n * .5
	s.quad(o + r * a + Vector3.UP * y0, o + r * b + Vector3.UP * y0, o + r * b + Vector3.UP * y1, o + r * a + Vector3.UP * y1, n, LIT, Color.WHITE)

# 单位方块四面墙，band 那一截空出来换真玻璃
func _tower_mesh() -> Mesh:
	var s := Shaper.new(1)
	var h: float = info.high.size.y
	for side in 4:
		if storey < 0: _wall(s, side, -.5, .5, 0, 1)
		else:
			var y := storey * fh
			_wall(s, side, -.5, .5, 0, (y + .24 * fh) / h)
			_wall(s, side, -.5, .5, (y + .985 * fh) / h, 1)
	s.quad(Vector3(-.5, 1, -.5), Vector3(.5, 1, -.5), Vector3(.5, 1, .5), Vector3(-.5, 1, .5), Vector3.UP, LIT, Color.WHITE)
	var m := s.mesh()
	m.surface_set_material(0, preload("res://资源/楼房.tres"))
	return m

func _shell() -> void:
	var body := Node3D.new()
	body.name = "外墙"
	body.position.y = -G
	add_child(body)
	var low := {size = info.low.size, y = 0.0, color = info.low.color, data = info.low.data}
	var high := {size = info.high.size, y = info.low.size.y, color = info.high.color, data = info.high.data}
	var s := Shaper.new(1)
	var gap: float = wide / 2 / info.low.size.x
	for side in 4:
		if side != 2: _wall(s, side, -.5, .5, 0, 1)
		else:
			_wall(s, side, -.5, -gap, 0, 1)
			_wall(s, side, gap, .5, 0, 1)
			_wall(s, side, -gap, gap, 3.1 / info.low.size.y, 1)
	s.quad(Vector3(-.5, 1, -.5), Vector3(.5, 1, -.5), Vector3(.5, 1, .5), Vector3(-.5, 1, .5), Vector3.UP, LIT, Color.WHITE)
	var m := s.mesh()
	m.surface_set_material(0, preload("res://资源/楼房.tres"))
	var mass: Mesh = Near.new().mass_mesh(func(part: int, _n: int) -> bool: return part > 0)
	var list := [["裙楼", _paint_mm(m, [low])], ["塔楼", _paint_mm(_tower_mesh(), [high])], ["裙楼体块", _paint_mm(mass, [low])], ["体块", _paint_mm(mass, [high])]]
	_tower = list[1][1]
	for q in list:
		var mi := MultiMeshInstance3D.new()
		mi.name = q[0]
		mi.multimesh = q[1]
		mi.custom_aabb = AABB(Vector3(-hx, 0, -hz), Vector3(hx * 2, info.low.size.y + info.high.size.y, hz * 2)).grow(20)
		body.add_child(mi)
		if q[0].begins_with("裙楼"): _podium.append(mi)
	# 挡人的墙：裙楼四面（正门空着）、塔楼四面、屋面
	s = Shaper.new()
	var w := wide / 2
	var top := base
	for k: float in [-1.0, 1.0]:
		s.col(minf(k * w, k * hx), -G, -hz, maxf(k * w, k * hx), top, -hz + .2)
	s.col(-hx, -G, hz - .2, hx, top, hz)
	s.col(-hx, -G, -hz, -hx + .2, top, hz)
	s.col(hx - .2, -G, -hz, hx, top, hz)
	_front = Shaper.new()   # 裙楼四面的墙，底下有店开着时让给那边
	_front.solids = s.solids.duplicate()
	s.solids.clear()
	s.col(-w, 3.1, -hz, w, top, -hz + .2)
	var up: float = base + info.high.size.y
	for k: float in [-1.0, 1.0]:
		s.col(minf(k * tx, k * (tx + .16)), top, -tz - .16, maxf(k * tx, k * (tx + .16)), up, tz + .16)
		s.col(-tx, top, minf(k * tz, k * (tz + .16)), tx, up, maxf(k * tz, k * (tz + .16)))
	_ring(s, hx, hz, top - .2, top)
	s.col(-tx - .16, up - .2, -tz - .16, tx + .16, up, tz + .16)
	s.quad(Vector3(0, -5, 0), Vector3(.01, -5, 0), Vector3(.01, -5, .01), Vector3(0, -5, .01), Vector3.DOWN, Shaper.PLAIN, WHITE)
	add_child(s.build("挡"))
	_front.quad(Vector3(0, -5, 0), Vector3(.01, -5, 0), Vector3(.01, -5, .01), Vector3(0, -5, .01), Vector3.DOWN, Shaper.PLAIN, WHITE)
	var wall := _front.build("门脸")
	_front = null
	add_child(wall)

## 裙楼底下的店开着（见 沿街内景.gd）：门脸由那边画；cut 是有店能走进去，四面的墙都让给那边
func shopfront(shown: bool, cut: bool) -> void:
	for mi in _podium: mi.visible = not shown
	get_node("门脸/碰撞").collision_layer = 0 if cut else 1

# 楼板，电梯井那块空着
func _ring(s: Shaper, x: float, z: float, y0: float, y1: float, mat := -9, c := WHITE) -> void:
	for q in [[-x, -z, x, .25], [-x, .25, -CX, CZ], [CX, .25, x, CZ], [-x, CZ, x, z]]:
		if q[3] - q[1] < .05: continue
		if mat == -9: s.col(q[0], y0, q[1], q[2], y1, q[3])
		else: s.solid_box(q[0], y0, q[1], q[2], y1, q[3], mat, c)

# ───────── 正门 ─────────
static func _frame(s: Shaper, w: float) -> void:
	var stone := Color("55585c")
	for k: float in [-1.0, 1.0]:
		s.box(minf(k * (w - .55), k * w), 0, -.02, maxf(k * (w - .55), k * w), 3.1, .34, Shaper.QUARTZ, stone)
		Parts.lit(s, k * (w - .28) - .04, .5, .34, k * (w - .28) + .04, 2.6, .37, Color("ffe3b0"))
	s.box(-w, 2.86, -.02, w, 3.12, .34, Shaper.QUARTZ, stone)
	s.box(-w + .3, 3.02, .1, w - .3, 3.14, 1.9, Shaper.METAL, Color("3b4046"))      # 雨棚
	Parts.lit(s, -w + .4, 2.99, .2, w - .4, 3.02, 1.8, Color("ffedd0"), .9)
	for k: float in [-1.0, 1.0]: s.tube(Vector3(k * (w - .5), 3.1, 1.75), Vector3(k * (w - .5), 4.1, .1), .02, .02, 8, Shaper.CHROME, STEEL)

## 没走近时挂在裙楼上的样子货，标准宽 10 米，画法和 楼房细部.gd 一样：贴墙一面 z=0，+Z 朝外
static func portal() -> Mesh:
	var s := Shaper.new(5)
	_frame(s, 5.0)
	s.box(-4.45, .02, .0, 4.45, 2.86, .05, Shaper.GLOSS, Color("26333b"))
	for i in 9: s.box(-4.45 + i * 1.1, 0, .05, -4.39 + i * 1.1, 2.86, .1, Shaper.CHROME, STEEL)
	s.box(-4.45, 2.2, .05, 4.45, 2.28, .1, Shaper.CHROME, STEEL)
	for x: float in [-.12, .12]: s.tube(Vector3(x, .8, .15), Vector3(x, 1.5, .15), .018, .018, 8, Shaper.CHROME, STEEL, true)
	return s.mesh()

func _label(parent: Node3D, words: String, at: Vector3, yaw: float, size: float, ink := INK, far := 30.0) -> Label3D:
	var l := Label3D.new()
	l.font = FONT
	l.text = words
	l.font_size = 56
	l.pixel_size = size / 56
	l.outline_size = 0
	l.modulate = ink
	l.position = at
	l.rotation.y = yaw
	l.visibility_range_end = far
	parent.add_child(l)
	return l

func _lamp(parent: Node3D, at: Vector3, reach := 8.0, energy := 1.0, c := Color("fff4e2")) -> void:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = c
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = .8
	l.distance_fade_enabled = true
	l.distance_fade_begin = 45
	l.distance_fade_length = 10
	l.add_to_group("自管灯")
	parent.add_child(l)

# ───────── 大堂 ─────────
func _lobby(city: City) -> void:
	var s := Shaper.new(61)
	var w := wide / 2
	var stone := Color("6f6353")
	var front := -hz
	s.solid_box(-w, -.2, front + .02, w, 0, .25, Shaper.FLOOR_TILE, Color("77706a"))
	s.solid_box(-w + .4, -G - .1, front - 1.9, w - .4, -.03, front + .02, Shaper.PAVE, Color("8f8c86"))
	s.box(-1.5, 0, front + .6, 1.5, .012, front + 2.4, Shaper.CLOTH, Color("4a3f3a"))      # 蹭鞋垫
	# 吊顶、门头里皮、侧墙都从外墙往里让 2 厘米，不然和裙楼的外墙在同一个面上，会闪
	s.box(-w, 4.2, front + .02, w, 4.3, .25, Shaper.PLASTER, WHITE)
	for i in int((-front - 2) / 2.6):
		var z := front + 1.8 + i * 2.6
		Parts.lit(s, -w + .8, 4.14, z, w - .8, 4.2, z + .2, Color("fff0d6"))
	for k: float in [-1.0, 1.0]:
		s.wall_z(front + .02, .25, k * (w - .06), .12, 0, 4.2, [], Shaper.QUARTZ, stone)
		for i in 4:
			var z := lerpf(front + .8, -.6, i / 3.0)
			s.box(minf(k * (w - .12), k * (w - .15)), .1, z - .04, maxf(k * (w - .12), k * (w - .15)), 4.1, z + .04, Shaper.METAL, Color("b8935a"))
	s.wall_x(-w, w, front + .12, .2, 3.1, 4.2, [], Shaper.PLASTER, WHITE)
	_core_front(s, -w, w, 4.2, Color("4c4640"))
	# 门洞两边的落地玻璃，当中两扇自动门
	s.push(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, front)))
	_frame(s, w)
	s.pop()
	for k: float in [-1.0, 1.0]:
		var a := minf(k * 1.3, k * (w - .5))
		var b := maxf(k * 1.3, k * (w - .5))
		if b - a < .1: continue
		s.glass(Vector3(a, 0, front + .1), Vector3(b, 0, front + .1), Vector3(b, 2.86, front + .1), Vector3(a, 2.86, front + .1), Vector3.FORWARD)
		s.glass(Vector3(a, 0, front + .1), Vector3(b, 0, front + .1), Vector3(b, 2.86, front + .1), Vector3(a, 2.86, front + .1), Vector3.BACK)
		s.col(a, 0, front + .04, b, 2.86, front + .16)
		for x: float in [k * 1.3, k * (w - .55)]: s.box(x - .03, 0, front + .05, x + .03, 2.86, front + .15, Shaper.CHROME, STEEL)
	s.box(-1.3, 2.4, front + .02, 1.3, 2.86, front + .2, Shaper.METAL, Color("5a6066"))
	# 前台
	var dz := front + 5.2 if -front > 12 else front + 4.6
	var dx := w - 1.7
	s.at(dx, 0, dz)
	s.solid_box(-.45, 0, -1.5, -.1, 1.08, 1.5, Shaper.QUARTZ, Color("57504a"))
	s.box(-.5, 1.08, -1.55, .05, 1.13, 1.55, Shaper.QUARTZ, Color("e2ddd2"))
	s.box(-.1, .72, -1.4, .3, .76, 1.4, Shaper.WOOD, Color("8a6440"))
	_screen(s, Vector3(.02, .76, .5), PI / 2)
	s.pop()
	_chair(s, dx + .75, dz, PI / 2)
	spots["保安"] = {at = Vector3(dx + .75, 0, dz), look = Vector3(dx - 3, 1, dz), seat = Vector3(dx + .72, SEAT, dz)}
	# 等人的沙发、绿植
	var sx := -w + .75
	for i in 2:
		s.at(sx, 0, front + 4.2 + i * 2.4, PI / 2)
		_sofa(s, 1.7, Color("4a5a66"))
		s.pop()
	s.solid_box(sx + .95, .0, front + 4.9, sx + 1.5, .4, front + 5.9, Shaper.GLOSS, Color("3a3532"))
	for p in [Vector3(-w + .6, 0, front + .9), Vector3(w - .6, 0, front + .9), Vector3(-w + .5, 0, -.7)]: _plant(s, p, 1.5)
	# 闸机：一排四道，人从当中过
	var gz := front + 8.2 if -front > 12 else front + 7.6
	for i in 5:
		var x := (i - 2) * 1.12
		s.solid_box(x - .1, 0, gz - .65, x + .1, .98, gz + .65, Shaper.CHROME, Color("8e959a"))
		s.box(x - .11, .98, gz - .67, x + .11, 1.01, gz + .67, Shaper.GLOSS, INK)
		Parts.lit(s, x - .03, 1.01, gz - .5, x + .03, 1.018, gz - .3, Color("6fe08a"))
	for k: float in [-1.0, 1.0]:      # 两头拿绿植槽挡住
		s.solid_box(minf(k * 2.45, k * (w - .1)), 0, gz - .2, maxf(k * 2.45, k * (w - .1)), .5, gz + .2, Shaper.QUARTZ, Color("4c4640"))
		for i in int((w - 2.6) * 9): s.leaf(Vector3(k * s.rnd(2.5, w - .2), .48, gz + s.rnd(-.12, .12)), Vector3(s.rnd(-.5, .5), 1, s.rnd(-.5, .5)), s.rnd(.25, .5), .06, s.vary(Color("4f7d42"), .2), .08)
	# 楼层牌
	var bx := minf(2.95, w - .85)
	s.box(bx - .75, .9, -.05, bx + .75, 2.75, 0, Shaper.GLOSS, INK)
	var hall := s.build("大堂")
	hall.visibility_range_end = 110
	add_child(hall)
	var lines := PackedStringArray()
	for n in range(info.storeys - 1, -1, -1):
		if info.storeys <= 16 or n % 2 == 0: lines.append("%2d 层　%s" % [n + 2, Folk.firm(info, n).n])
	var board := _label(self, "\n".join(lines), Vector3(bx, 1.8, -.06), PI, minf(.09, 1.66 / lines.size() * .8), Color("f2e6c8"), 18)
	board.line_spacing = 1
	_label(self, title, Vector3(0, 3.55, -.02), PI, .42, Color("e3c48c"), 40)
	_lamp(self, Vector3(0, 3.6, front + 3.0), 9, 1.1)
	_lamp(self, Vector3(0, 3.6, -2.4), 8, 1.0)
	for k: float in [-1.0, 1.0]:
		var leaf := Shaper.new()
		var a := minf(0, k * 1.28)
		var b := maxf(0, k * 1.28)
		for n: Vector3 in [Vector3.FORWARD, Vector3.BACK]: leaf.glass(Vector3(a, .05, 0), Vector3(b, .05, 0), Vector3(b, 2.4, 0), Vector3(a, 2.4, 0), n)
		for q in [[a, .0, b, .08], [a, 2.34, b, 2.4], [a, 0, a + .05, 2.4], [b - .05, 0, b, 2.4]]: leaf.box(q[0], q[1], -.03, q[2], q[3], .03, Shaper.CHROME, STEEL)
		leaf.col(a, 0, -.04, b, 2.4, .04)
		var mi := leaf.build("自动门")
		mi.position = Vector3(0, 0, front + .16)
		mi.set_meta("k", k)
		add_child(mi)
		_leaves.append(mi)
	ground = Grid.new()
	ground.open(Rect2(-w, front, w * 2, -front), .15)
	_fill(ground, s.solids, 0.0)

# 楼芯朝着电梯厅的那面墙：一部真电梯，旁边一部检修中的
func _core_front(s: Shaper, x0: float, x1: float, h: float, c: Color) -> void:
	s.wall_x(x0, x1, .125, .25, 0, h, [[LX - .47, LX + .47, 0, 2.12]], Shaper.QUARTZ, c)
	for x: float in [LX, -LX]:
		for q in [[-.57, 0.0, -.47, 2.22], [.47, 0.0, .57, 2.22], [-.57, 2.12, .57, 2.22]]: s.box(x + q[0], q[1], -.03, x + q[2], q[3], .02, Shaper.CHROME, STEEL)
		s.box(x - .2, 2.3, -.03, x + .2, 2.48, 0, Shaper.GLOSS, Color("20232a"))
	for k: float in [-1.0, 1.0]: s.box(minf(-LX, -LX + k * .465), 0, -.015, maxf(-LX, -LX + k * .465), 2.12, 0, Shaper.CHROME, STEEL.darkened(.12))
	s.box(-LX - .005, 0, -.02, -LX + .005, 2.12, -.014, Shaper.PLAIN, INK)

static func _fill(g, solids: Array, y: float) -> void:
	for q in solids:
		var box: AABB = q[0] * AABB(-q[1] / 2, q[1])
		if box.end.y < y + .12 or box.position.y > y + 1.75: continue
		box = box.grow(.2)
		g.block(Rect2(box.position.x, box.position.z, box.size.x, box.size.z))

# ───────── 电梯 ─────────
func _lift() -> void:
	# 零件和住宅楼的电梯是同一套，每层都停
	var parts := Block.new()
	lift = Lift.new()
	parts.lift = lift
	lift.name = "电梯"
	lift.position = Vector3(LX, 0, 1.115)
	var stops: Array[float] = [0.0]
	var floors: Array[int] = [1]
	for n in info.storeys:
		stops.append(level(n))
		floors.append(n + 2)
	lift.stops = stops
	lift.floors = floors
	lift.floor_height = fh
	lift.max_speed = 6.0
	lift.acceleration = 1.8
	var car: StaticBody3D = parts._solid("轿厢", 1, [[-.9, -.1, -.86, .9, 0, .8], [-.9, 2.3, -.86, .9, 2.4, .8], [-.9, 0, .75, .9, 2.3, .85], [-.95, 0, -.8, -.85, 2.3, .8],
		[.85, 0, -.8, .95, 2.3, .8], [-.9, 0, -.78, -.47, 2.3, -.74], [.47, 0, -.78, .9, 2.3, -.74]])
	lift.add_child(car)
	for part in ["轿厢", "轿厢灯"]:
		var mi := MeshInstance3D.new()
		mi.mesh = load("res://资源/网格/城家_%s.res" % part)
		car.add_child(mi)
	_lamp(car, Vector3(0, 2.1, .05), 3.2)
	car.add_child(parts._lift_doors("轿门", -.80, "轿门"))
	car.add_child(parts._sound("运行声", "lift", -9))
	car.add_child(parts._sound("到站声", "ding", -8))
	car.add_child(parts._screen(Vector3(.828, 1.8, -.53), -PI / 2, 78))
	car.add_child(parts._screen(Vector3(0, 2.2, -.733), 0, 78, "楼层显示2"))
	var plate := Shaper.new()
	plate.box(.825, .62, -.68, .84, 1.66, -.36, Shaper.CHROME, Color("c4c8ca"))
	car.add_child(plate.build("按键板"))
	var gap := minf(.095, .94 / ceilf(floors.size() / 3.0))
	for i in floors.size():
		var words := "按 1 层　大堂" if i == 0 else "按 %d 层　%s" % [floors[i], Folk.firm(info, i - 1).n]
		parts._button(car, "按钮%d" % floors[i], words, i, Vector3(.823, .68 + i / 3 * gap, -.43 - i % 3 * .095), -PI / 2, str(floors[i]))
		if gap < .09: car.get_node("按钮%d" % floors[i]).scale = Vector3(1, gap / .09, 1)
	for i in floors.size():
		var hall: Node3D = parts._lift_doors("层门%d" % floors[i], -.845, "层门1")
		hall.position.y = stops[i]
		lift.add_child(hall)
		hall.add_child(parts._screen(Vector3(0, 2.39, -1.16), PI, 110))
		parts._button(hall, "叫梯", "叫电梯", i, Vector3(.75, 1.05, -1.13), PI, "▲" if i == 0 else "▼")
	parts.lift = null
	parts.gate.free()
	parts.free()
	add_child(lift)

func _process(dt: float) -> void:
	var near := false
	for p: Vector3 in callers:
		var q := to_local(p)
		if absf(q.x) < 1.7 and absf(q.z + hz) < 2.4 and q.y > -1 and q.y < 2.5: near = true
	var to := 1.0 if near else 0.0
	if _open == to: return
	_open = move_toward(_open, to, dt * 1.6)
	for mi in _leaves: mi.position.x = mi.get_meta("k") * 1.22 * smoothstep(0, 1, _open)

# ───────── 楼上一层 ─────────
## 布置塔楼第 n 层，原来那层收走。-1 是都收走
func furnish(n: int) -> void:
	if n == storey: return
	if room:
		remove_child(room)
		room.queue_free()
		room = null
	for k in spots.keys(): if k != "保安": spots.erase(k)
	grid = null
	storey = n
	_tower.mesh = _tower_mesh()
	if n >= 0: _floor(n)

func _floor(n: int) -> void:
	var y := level(n)
	var firm := Folk.firm(info, n)
	var s := Shaper.new(info.seed + n)
	room = Node3D.new()
	room.name = "%d层" % (n + 2)
	add_child(room)
	s.at(0, y, 0)
	var carpet := Color("6b7178").lerp(firm.color, .22)
	_ring(s, tx, tz, -.16, 0, Shaper.CLOTH, carpet)
	for q in [[-tx, -tz, tx, 0.0], [-tx, 0.0, -CX, CZ], [CX, 0.0, tx, CZ], [-tx, CZ, tx, tz]]: s.box(q[0], HT, q[1], q[2], HT + .05, q[3], Shaper.PLASTER, WHITE)
	s.box(-CX, .001, -4.2, CX, .012, 0, Shaper.FLOOR_TILE, Color("b9b4a8"))
	_curtain_wall(s)
	# 楼芯
	_core_front(s, -CX, CX, HT, Color("d9d4c8"))
	for k: float in [-1.0, 1.0]:
		s.wall_z(0, CZ, k * (CX - .1), .2, 0, HT, [], Shaper.PLASTER, WHITE)
		s.box(k * CX - .015, 0, 2.2, k * CX + .015, 2.05, 3.1, Shaper.WOOD, Color("7a5a40"))
	s.wall_x(-CX, CX, CZ - .1, .2, 0, HT, [], Shaper.PLASTER, WHITE)
	_lights(s)
	_hall(s, firm)
	_meeting(s, firm)
	var c := (CX + tx) / 2 + .3
	_desks(s, firm, y)
	_office(s, firm)
	_pantry(s, firm)
	_corner(s, c)
	s.pop()
	var g = Grid.new()
	g.open(Rect2(-tx, -tz, tx * 2, tz * 2), .15)
	_fill(g, s.solids, y)
	g.block(Rect2(-CX, 0, CX * 2, CZ))
	grid = g
	for k in spots:
		if k == "保安": continue
		var q: Vector2 = g.near(Folk.flat(spots[k].at))
		spots[k].at = Vector3(q.x, y, q.y)
		if spots[k].has("seat"): spots[k].seat.y += y
	var mi := s.build("陈设")
	mi.visibility_range_end = 120
	room.add_child(mi)
	_label(room, firm.n, Vector3(1.55, y + 2.35, HALL + .09), 0, .3, firm.color.darkened(.1))
	_label(room, "%d" % (n + 2), Vector3(0, y + 1.75, -.02), PI, .4, Color("6b5638"))
	_label(room, "经理室", Vector3(-4.75, y + 2.3, CZ + .32), PI, .15, INK, 12)
	_label(room, "洗手间", Vector3(CX + .03, y + 2.2, 2.65), PI / 2, .14, INK, 12)
	for x: float in [-c, c]:
		for z: float in [-tz + 3.4, tz - 4.6]: _lamp(room, Vector3(x, y + 2.7, z), 9.5, .95)
	_lamp(room, Vector3(0, y + 2.7, -2.3), 6.5, .9)
	_lamp(room, Vector3(0, y + 2.7, -tz + 2.8), 6.5, .8)
	_lamp(room, Vector3(0, y + 2.7, tz - 2.4), 6.5, .8)
	Spot.make(room, Vector3(CX - .42, y + .85, CZ + .32), Vector3(.45, .55, .5), "接杯咖啡", _coffee)
	Spot.make(room, Vector3(-CX + .5, y + .5, CZ + .3), Vector3(.4, .9, .5), "接杯水", _water)

var drink := Callable()   ## 楼里.gd 接上：玩家在茶水间喝东西
func _coffee() -> void: if drink.is_valid(): drink.call("咖啡")
func _water() -> void: if drink.is_valid(): drink.call("水")

# 四面落地玻璃，和外头的竖梃对着
func _curtain_wall(s: Shaper) -> void:
	var y0 := .24 * fh
	var y1 := .985 * fh
	for side in 4:
		var n: Vector3 = [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT][side]
		var r := Vector3.UP.cross(n)
		var w := tx if side % 2 == 0 else tz
		var o := n * ((tz if side % 2 == 0 else tx) + .12)
		for f: float in [1.0, -1.0]:
			s.glass(o - r * w + Vector3.UP * y0, o + r * w + Vector3.UP * y0, o + r * w + Vector3.UP * y1, o - r * w + Vector3.UP * y1, n * f)
		var cols := maxi(1, floori((w + .16) * 2 / 1.6))
		s.push(Transform3D(Basis(r, Vector3.UP, n), n * (tz if side % 2 == 0 else tx)))
		s.solid_box(-w, 0, -.14, w, y0, .1, Shaper.PAINT, Color("d8d6d0"))               # 窗下的空调箱
		s.box(-w, y0, -.2, w, y0 + .03, .1, Shaper.QUARTZ, Color("c9c6be"))
		s.box(-w, HT - .02, -.05, w, y1 + .02, .06, Shaper.PLASTER, Color("c9c8c4"))
		for i in range(0, cols + 1): s.box(clampf(-w + i * 2.0 * w / cols, -w + .03, w - .03) - .03, y0, .0, clampf(-w + i * 2.0 * w / cols, -w + .03, w - .03) + .03, HT, .1, Shaper.METAL, Color("6a7178"))
		for i in cols:   # 卷帘放下来的长短不一
			var drop := [.0, .35, .0, .6, .2][(i * 7 + side * 3 + storey) % 5] as float
			if drop > 0: s.box(-w + i * 2.0 * w / cols + .06, HT - drop, -.02, -w + (i + 1) * 2.0 * w / cols - .06, HT, -.005, Shaper.CLOTH, Color("dcd8cc"))
		s.pop()

func _lights(s: Shaper) -> void:
	for x in range(-int(tx / 2.4), int(tx / 2.4) + 1):
		for z in range(-int(tz / 2.4), int(tz / 2.4) + 1):
			var p := Vector2(x * 2.4, z * 2.4)
			if absf(p.x) > tx - .8 or absf(p.y) > tz - .8 or absf(p.x) < CX + .4 and p.y > -.8 and p.y < CZ + .4: continue
			Parts.lit(s, p.x - .58, HT - .012, p.y - .16, p.x + .58, HT, p.y + .16, Color("fdf6e6"), 1.2)

func _glass_wall(s: Shaper, a: Vector2, b: Vector2) -> void:
	var d := (b - a).normalized()
	var l := a.distance_to(b)
	s.push(Transform3D(Basis(Vector3(d.x, 0, d.y), Vector3.UP, Vector3(-d.y, 0, d.x)), Vector3(a.x, 0, a.y)))
	for n: Vector3 in [Vector3.BACK, Vector3.FORWARD]: s.glass(Vector3(0, .1, 0), Vector3(l, .1, 0), Vector3(l, HT, 0), Vector3(0, HT, 0), n)
	s.box(0, 0, -.03, l, .1, .03, Shaper.METAL, INK)
	s.box(0, HT - .06, -.03, l, HT, .03, Shaper.METAL, INK)
	var n := maxi(1, roundi(l / 1.5))
	for i in n + 1: s.box(clampf(i * l / n, .02, l - .02) - .02, 0, -.03, clampf(i * l / n, .02, l - .02) + .02, HT, .03, Shaper.METAL, INK)
	s.box(0, 1.1, -.004, l, 1.32, .004, Shaper.CLOTH, Color("e8ecec"))       # 玻璃上的磨砂条
	s.col(0, 0, -.04, l, HT, .04)
	s.pop()

func _door_frame(s: Shaper, x0: float, x1: float, z: float) -> void:
	for x: float in [x0, x1]: s.box(x - .04, 0, z - .06, x + .04, 2.15, z + .06, Shaper.METAL, INK)
	s.box(x0, 2.15, z - .06, x1, 2.21, z + .06, Shaper.METAL, INK)

# 出电梯：前台、公司名、等候的沙发
func _hall(s: Shaper, firm: Dictionary) -> void:
	s.wall_x(.1, CX + .1, HALL, .16, 0, HT, [], Shaper.WOOD, Color("9a7a58"))
	s.at(1.55, 0, HALL + 1.15)
	s.solid_box(-1.1, 0, .2, 1.1, 1.05, .55, Shaper.QUARTZ, firm.color.lerp(WHITE, .55))
	s.box(-1.15, 1.05, .1, 1.15, 1.1, .6, Shaper.QUARTZ, WHITE)
	s.box(-1.05, .7, -.25, 1.05, .74, .25, Shaper.WOOD, Color("a9825c"))
	_screen(s, Vector3(-.35, .74, .05), PI)
	s.box(.35, 1.1, .25, .55, 1.32, .29, Shaper.PLAIN, WHITE)
	s.pop()
	_chair(s, 1.55, HALL + .62, PI)
	spots["位0"] = {at = Vector3(.55, 0, HALL + .55), look = Vector3(1.55, 1, 0), seat = Vector3(1.55, SEAT, HALL + .62)}
	s.at(-CX + .55, 0, -1.6, PI / 2)
	_sofa(s, 1.5, firm.color.darkened(.25))
	s.pop()
	_plant(s, Vector3(CX - .3, 0, -.45), 1.3)
	_plant(s, Vector3(-CX + .35, 0, -.4), 1.3)

func _meeting(s: Shaper, firm: Dictionary) -> void:
	var z0 := -tz + .15
	var z1 := HALL
	var w := CX + .1
	_glass_wall(s, Vector2(-w, z0), Vector2(-w, z1))
	_glass_wall(s, Vector2(w, z1), Vector2(w, z0))
	_glass_wall(s, Vector2(-w, z1), Vector2(-1.25, z1))
	s.wall_x(-.15, .1, z1, .16, 0, HT, [], Shaper.WOOD, Color("9a7a58"))
	s.box(-1.25, 2.2, z1 - .03, -.15, HT, z1 + .03, Shaper.METAL, INK)
	_door_frame(s, -1.25, -.15, z1)
	var c := (z0 + z1) / 2 - .1
	var l := minf((z1 - z0) / 2 - 1.1, 1.9)
	s.solid_box(-.62, .7, c - l, .62, .75, c + l, Shaper.WOOD, Color("7d5a3e"))
	for z: float in [c - l + .4, c + l - .4]: s.box(-.3, 0, z - .05, .3, .7, z + .05, Shaper.METAL, INK)
	s.col(-.62, 0, c - l, .62, .75, c + l)
	for i in 6:
		var k := -1.0 if i % 2 == 0 else 1.0
		var z := c + (i / 2 - 1) * (l - .45)
		_chair(s, k * 1.0, z, k * PI / 2)
		s.box(k * .42 - .1, .75, z - .14, k * .42 + .1, .758, z + .14, Shaper.PLAIN, WHITE)
		if i % 3 == 0: _mug(s, Vector3(k * .35, .75, z + .25), firm.color)
		spots["会%d" % i] = {at = Vector3(k * 1.55, 0, z), look = Vector3(-k * .6, 1, z), seat = Vector3(k * 1.0, SEAT, z)}
	# 白板、投影幕
	s.box(w - .1, .9, c - 1.1, w - .06, 2.1, c + 1.1, Shaper.PAINT, Color("f6f6f2"))
	s.box(w - .13, .82, c - 1.1, w - .05, .9, c + 1.1, Shaper.METAL, STEEL)
	for i in 5: s.box(w - .105, 1.15 + i * .17, c - .9, w - .1, 1.17 + i * .17, c - .9 + [1.1, .7, 1.4, .5, .9][i], Shaper.PLAIN, [INK, firm.color, INK, Color("b8322a"), INK][i])

func _screen(s: Shaper, at: Vector3, yaw: float) -> void:
	s.push(Transform3D(Basis(Vector3.UP, yaw), at))
	s.box(-.1, 0, -.09, .1, .012, .07, Shaper.METAL, INK)
	s.box(-.02, 0, -.03, .02, .16, 0, Shaper.METAL, INK)
	s.box(-.29, .12, -.02, .29, .47, .008, Shaper.GLOSS, INK)
	s.box(-.275, .14, .008, .275, .455, .011, Shaper.SCREEN, [Color("71acbb"), Color("8fb4d8"), Color("c9d6c0"), Color("3b5f7a")][int(s.rnd(0, 3.99))])
	s.box(-.21, 0, .2, .21, .018, .34, Shaper.PLAIN, INK)
	s.box(.26, 0, .24, .31, .02, .32, Shaper.PLAIN, INK)
	s.pop()

func _mug(s: Shaper, at: Vector3, c: Color) -> void:
	s.lathe(at, [[.034, 0], [.04, .095]], 12, Shaper.CERAMIC, c.lerp(WHITE, .4))

# 椅子，坐着的人朝 yaw 那边看（0 是 -Z）
func _chair(s: Shaper, x: float, z: float, yaw: float, c := Color("30363e")) -> void:
	s.at(x, 0, z, yaw)
	Shapes.soft_box(s, -.24, .43, -.24, .24, .5, .24, .02, Shaper.CLOTH, c)
	Shapes.soft_box(s, -.22, .62, .22, .22, 1.08, .28, .02, Shaper.CLOTH, c.lightened(.06))
	s.box(-.03, .45, .25, .03, .7, .3, Shaper.METAL, INK)
	s.tube(Vector3(0, .1, 0), Vector3(0, .43, 0), .03, .03, 8, Shaper.CHROME, STEEL)
	for i in 5:
		var d := Vector3(cos(i * TAU / 5), 0, sin(i * TAU / 5))
		s.tube(Vector3(0, .1, 0), d * .27 + Vector3.UP * .07, .02, .015, 6, Shaper.PLAIN, INK)
		s.ell(d * .27 + Vector3.UP * .035, Vector3.ONE * .032, 8, 5, Shaper.PLAIN, INK)
	for k: float in [-1.0, 1.0]: s.box(k * .27 - .025, .64, -.12, k * .27 + .025, .67, .16, Shaper.PLAIN, INK)
	s.col(-.2, 0, -.2, .2, .5, .28)
	s.pop()

func _sofa(s: Shaper, w: float, c: Color) -> void:   # 靠背在 -Z，人朝 +Z
	Shapes.soft_box(s, -w / 2, .12, -.38, w / 2, .43, .38, .04, Shaper.CLOTH, c)
	Shapes.soft_box(s, -w / 2, .4, -.42, w / 2, .82, -.2, .04, Shaper.CLOTH, c.lightened(.05))
	for k: float in [-1.0, 1.0]: Shapes.soft_box(s, k * w / 2 - .09, .1, -.4, k * w / 2 + .09, .6, .38, .03, Shaper.CLOTH, c.darkened(.08))
	for x: float in [-w / 2 + .1, w / 2 - .1]: s.box(x - .03, 0, -.3, x + .03, .12, .3, Shaper.METAL, INK)
	s.col(-w / 2 - .09, 0, -.42, w / 2 + .09, .6, .38)

func _plant(s: Shaper, p: Vector3, h: float) -> void:
	s.lathe(p, [[.13, 0], [.19, .34], [.17, .36]], 14, Shaper.CERAMIC, Color("d9d5cb"))
	s.tube(p + Vector3.UP * .3, p + Vector3.UP * (h * .55), .018, .012, 6, Shaper.WOOD, Color("6a5138"))
	for i in 16:
		var a := s.rnd(0, TAU)
		var y := s.rnd(.4, h * .75)
		s.leaf(p + Vector3.UP * y, Vector3(cos(a), s.rnd(.35, 1.1), sin(a)), s.rnd(.26, .42), .07, s.vary(Color("4f7d42"), .18), .1)
	s.col(p.x - .17, p.y, p.z - .17, p.x + .17, p.y + h * .6, p.z + .17)

# 面对面六个位子的一条工位，当中一道矮隔断，原点在正中。kind 是桌上东西的几种摆法
func _bench(s: Shaper, kind: int, firm: Dictionary) -> void:
	var w := SEATW
	s.box(-w * 1.5 - .015, .74, -.015, w * 1.5 + .015, 1.16, .015, Shaper.CLOTH, firm.color.lerp(Color("8d949a"), .45))
	s.box(-w * 1.5, .7, -.72, w * 1.5, .74, .72, Shaper.WOOD, Color("d9c6a8"))
	for i in 4: s.box((i - 1.5) * w - .025, 0, -.68, (i - 1.5) * w + .025, .7, .68, Shaper.METAL, STEEL)
	for i in 6:
		var k := -1.0 if i < 3 else 1.0
		var px := (i % 3 - 1) * w
		_screen(s, Vector3(px, .74, k * .22), 0.0 if k > 0 else PI)
		_chair(s, px, k, PI if k < 0 else 0.0, [Color("30363e"), Color("3c4a55"), Color("4a4038")][(kind + i) % 3])
		# 各人桌上各样：文件、杯子、小盆栽、相框
		var q := kind * 5 + i
		for n in q % 4: s.box(px - .6, .74 + n * .022, k * .3 - .13, px - .4, .76 + n * .022, k * .3 + .13, Shaper.PLAIN, [WHITE, firm.color, Color("e8c98a")][n % 3])
		if q % 3 != 1: _mug(s, Vector3(px + .45, .74, k * .45), [firm.color, Color("b8322a"), Color("e8c04a")][q % 3])
		if q % 4 == 1:
			s.lathe(Vector3(px + .55, .74, k * .2), [[.04, 0], [.055, .08]], 10, Shaper.CERAMIC, WHITE)
			for n in 7: s.leaf(Vector3(px + .55, .81, k * .2), Vector3(cos(n * .9), 1.1, sin(n * .9)), .13, .04, Color("5f8a3a"), .05)
		if q % 5 == 2: s.box(px + .4, .75, k * .12 - .01, px + .54, .92, k * .12 + .01, Shaper.WOOD, Color("8a6440"))
		s.box(px + .45, .06, k * .15, px + .63, .5, k * .6, Shaper.PLAIN, INK)   # 主机

## 工位铺满窗边两片：每片几列几排按楼的大小算。坐谁打散了分，人少的公司有空位
func _desks(s: Shaper, firm: Dictionary, y: float) -> void:
	var at: Array[Vector2] = []
	var x0 := CX + 1.3
	var x1 := tx - 1.1
	var cols := clampi(floori((x1 - x0 + 1.15) / (SEATW * 3 + 1.15)), 1, 3)
	for side: float in [1.0, -1.0]:
		var z0 := -tz + 2.3
		var z1 := (tz - 5.4) if side > 0 else (CZ - 2.5)
		var rows := maxi(1, floori((z1 - z0) / 4.1) + 1)
		for r in rows:
			for c in cols:
				var x := x0 + (c + .5) * (x1 - x0) / cols
				at.append(Vector2(side * x, z0 + (r * (z1 - z0) / (rows - 1) if rows > 1 else 0.0)))
	var kinds: Array[Mesh] = []
	for k in 3:
		var one := Shaper.new(info.seed + k)
		_bench(one, k, firm)
		kinds.append(one.mesh())
	var seats := []
	for i in at.size():
		var p := at[i]
		var mi := MeshInstance3D.new()
		mi.name = "工位%d" % i
		mi.mesh = kinds[i % 3]
		mi.position = Vector3(p.x, y, p.y)
		mi.visibility_range_end = 60
		room.add_child(mi)
		s.col(p.x - SEATW * 1.5, 0, p.y - .7, p.x + SEATW * 1.5, 1.1, p.y + .7)
		for q in 6:
			var k := -1.0 if q < 3 else 1.0
			var px := p.x + (q % 3 - 1) * SEATW
			s.col(px - .2, 0, p.y + k - .24, px + .2, .5, p.y + k + .24)
			seats.append({at = Vector3(px, 0, p.y + k * 1.55), look = Vector3(px, 1, p.y), seat = Vector3(px, SEAT, p.y + k)})
	# 每条先坐两个再往下排，免得都挤在一头
	var order := range(seats.size())
	order.sort_custom(func(a, b): return hash([info.seed, storey, a]) < hash([info.seed, storey, b]))
	for i in mini(Folk.DESKS - 2, seats.size()): spots["位%d" % (i + 2)] = seats[order[i]]

# 左后角的经理室
func _office(s: Shaper, firm: Dictionary) -> void:
	var x1 := -CX - .4
	var x0 := maxf(-tx + .15, x1 - 7.0)
	var z0 := CZ + .2
	if x0 + tx > 3.4: _talks(s, -tx + .15, x0, z0, firm)
	else: x0 = -tx + .15
	_glass_wall(s, Vector2(x0, z0), Vector2(-5.4, z0))
	_glass_wall(s, Vector2(-4.2, z0), Vector2(x1, z0))
	s.box(-5.4, 2.2, z0 - .03, -4.2, HT, z0 + .03, Shaper.METAL, INK)
	_door_frame(s, -5.4, -4.2, z0)
	s.wall_z(z0, tz, x1, .12, 0, HT, [], Shaper.PLASTER, WHITE)
	var x := (x0 + x1) / 2 - .6
	var z := tz - 1.9
	s.solid_box(x - .95, .7, z - .42, x + .95, .76, z + .42, Shaper.WOOD, Color("5d4029"))
	s.box(x - .9, 0, z - .4, x + .9, .7, z - .36, Shaper.WOOD, Color("6b4a30"))
	s.col(x - .95, 0, z - .42, x + .95, .7, z + .42)
	_screen(s, Vector3(x - .3, .76, z - .1), 0)
	_mug(s, Vector3(x + .5, .76, z), firm.color)
	_chair(s, x, z + .85, 0, Color("3a2a22"))
	for k: float in [-.6, .6]: _chair(s, x + k, z - 1.0, PI, Color("4a4038"))
	spots["位1"] = {at = Vector3(x + 1.35, 0, z + .5), look = Vector3(x, 1, z - 3), seat = Vector3(x, SEAT, z + .85)}
	# 书柜、奖牌
	s.solid_box(x1 - .42, 0, z0 + 1.2, x1 - .08, 2.1, z0 + 3.2, Shaper.WOOD, Color("5d4029"))
	for i in 4:
		for j in 9: s.box(x1 - .45, .2 + i * .48, z0 + 1.28 + j * .21, x1 - .4, .2 + i * .48 + s.rnd(.24, .36), z0 + 1.42 + j * .21, Shaper.PLAIN, s.vary([firm.color, Color("8a3b30"), Color("d9c6a8"), Color("35506e")][(i + j * 3) % 4], .15))

# 经理室隔壁的洽谈室：圆桌、四把椅子、靠墙一排文件柜
func _talks(s: Shaper, x0: float, x1: float, z0: float, firm: Dictionary) -> void:
	s.wall_z(z0, tz, x1, .12, 0, HT, [], Shaper.PLASTER, WHITE)
	_glass_wall(s, Vector2(x0, z0), Vector2(x1 - 1.6, z0))
	_glass_wall(s, Vector2(x1 - .4, z0), Vector2(x1, z0))
	s.box(x1 - 1.6, 2.2, z0 - .03, x1 - .4, HT, z0 + .03, Shaper.METAL, INK)
	_door_frame(s, x1 - 1.6, x1 - .4, z0)
	var c := Vector3((x0 + x1) / 2 - .1, 0, (z0 + tz) / 2 + .3)
	s.tube(c + Vector3.UP * .7, c + Vector3.UP * .74, .62, .62, 28, Shaper.WOOD, Color("b48a5e"), true)
	s.tube(c, c + Vector3.UP * .7, .05, .05, 10, Shaper.METAL, STEEL)
	s.tube(c, c + Vector3.UP * .03, .32, .32, 18, Shaper.METAL, STEEL, true)
	s.col(c.x - .5, 0, c.z - .5, c.x + .5, .74, c.z + .5)
	for i in 4:
		var d := Vector3.FORWARD.rotated(Vector3.UP, PI / 4 + i * PI / 2)
		_chair(s, c.x + d.x * 1.0, c.z + d.z * 1.0, atan2(d.x, d.z), firm.color.darkened(.15))
		var side := Vector3(-d.z, 0, d.x) * .72
		spots["谈%d" % i] = {at = c + d * 1.15 + side, look = c, seat = c + d * 1.0 + Vector3.UP * SEAT}
	for i in floori((tz - z0 - 1.6) / .52):
		var z := tz - .8 - i * .52
		s.solid_box(x1 - .5, 0, z - .5, x1 - .07, 1.3, z, Shaper.METAL, Color("9aa0a4"))
		for j in 3: s.box(x1 - .53, .3 + j * .42, z - .35, x1 - .5, .33 + j * .42, z - .15, Shaper.CHROME, STEEL)
	_plant(s, Vector3(x0 + .5, 0, z0 + .6), 1.5)

# 楼芯背后的茶水间：台子、咖啡机、饮水机、冰箱、两张小桌
func _pantry(s: Shaper, firm: Dictionary) -> void:
	var z := CZ + .04
	s.solid_box(-CX + .9, 0, z, CX, .85, z + .55, Shaper.PAINT, Color("e4e0d6"))
	s.box(-CX + .88, .85, z, CX + .02, .89, z + .58, Shaper.QUARTZ, Color("4a4d50"))
	s.box(-CX + .9, 1.5, z, CX, 2.2, z + .33, Shaper.PAINT, firm.color.lerp(WHITE, .6))
	for i in 5: s.box(-CX + 1.9 + i * .98, .1, z + .55, -CX + 1.91 + i * .98, .8, z + .56, Shaper.PLAIN, INK)
	s.box(CX - .62, .89, z + .06, CX - .22, 1.32, z + .46, Shaper.GLOSS, INK)          # 咖啡机
	s.box(CX - .56, 1.2, z + .46, CX - .28, 1.28, z + .5, Shaper.CHROME, STEEL)
	s.box(CX - .5, .89, z + .4, CX - .34, .9, z + .54, Shaper.CHROME, STEEL)
	s.box(CX - 1.5, .89, z + .08, CX - .95, 1.18, z + .45, Shaper.GLOSS, Color("d8d8d4"))   # 微波炉
	s.box(CX - 1.46, .92, z + .45, CX - 1.1, 1.15, z + .455, Shaper.GLOSS, INK)
	for i in 5: _mug(s, Vector3(-.6 + i * .12, .89, z + .2), [firm.color, WHITE, Color("e8c04a"), Color("b8322a"), WHITE][i])
	s.solid_box(-CX + .32, 0, z, -CX + .68, 1.0, z + .36, Shaper.PAINT, WHITE)          # 饮水机
	s.tube(Vector3(-CX + .5, 1.0, z + .18), Vector3(-CX + .5, 1.4, z + .18), .13, .13, 16, Shaper.GLOSS, Color("8fc0dc"), true)
	s.box(-CX + .42, .72, z + .36, -CX + .58, .78, z + .4, Shaper.PLAIN, Color("b8322a"))
	spots["水"] = {at = Vector3(-CX + .5, 0, z + .85), look = Vector3(-CX + .5, .8, z + .2)}
	spots["咖啡"] = {at = Vector3(CX - .42, 0, z + 1.0), look = Vector3(CX - .42, 1, z + .2)}
	var n := 0
	for x: float in [-1.75, 1.75]:
		var c := Vector3(x, 0, minf(z + 2.75, tz - 1.35))
		s.tube(c + Vector3.UP * .72, c + Vector3.UP * .75, .5, .5, 24, Shaper.WOOD, Color("d9c6a8"), true)
		s.tube(c, c + Vector3.UP * .72, .04, .04, 10, Shaper.METAL, STEEL)
		s.tube(c, c + Vector3.UP * .03, .26, .26, 18, Shaper.METAL, STEEL, true)
		s.col(x - .42, 0, c.z - .42, x + .42, .75, c.z + .42)
		for k: float in [-1.0, 1.0]:
			_chair(s, x + k * .78, c.z, k * PI / 2, firm.color.darkened(.1))
			spots["餐%d" % n] = {at = Vector3(x + k * .78, 0, c.z - .75), look = Vector3(x, 1, c.z), seat = Vector3(x + k * .78, SEAT, c.z)}
			n += 1

# 右后角：打印机、文件柜、沙发和绿植
func _corner(s: Shaper, c: float) -> void:
	s.solid_box(CX + .05, 0, 3.4, CX + .75, 1.0, 4.1, Shaper.GLOSS, Color("dcdcd8"))
	s.box(CX + .12, 1.0, 3.45, CX + .7, 1.14, 4.05, Shaper.GLOSS, INK)
	s.box(CX + .75, .5, 3.5, CX + 1.0, .53, 4.0, Shaper.PLAIN, WHITE)
	spots["打印"] = {at = Vector3(CX + 1.35, 0, 3.75), look = Vector3(CX + .3, 1, 3.75)}
	for i in 4:
		var x := CX + .5 + i * .52
		s.solid_box(x, 0, tz - .75, x + .5, 1.3, tz - .3, Shaper.METAL, Color("9aa0a4"))
		for j in 3: s.box(x + .15, .3 + j * .42, tz - .78, x + .35, .33 + j * .42, tz - .75, Shaper.CHROME, STEEL)
	s.at(tx - 1.6, 0, tz - .75, PI)
	_sofa(s, 1.9, Color("5f6f64"))
	s.pop()
	s.solid_box(tx - 2.1, 0, tz - 2.2, tx - 1.1, .38, tz - 1.6, Shaper.WOOD, Color("a9825c"))
	_plant(s, Vector3(tx - .5, 0, tz - 2.4), 1.6)
	_plant(s, Vector3(-tx + .5, 0, -tz + .5), 1.6)
	_plant(s, Vector3(tx - .5, 0, -tz + .5), 1.6)
	_plant(s, Vector3(-tx + .5, 0, CZ - .4), 1.5)
	spots["窗边"] = {at = Vector3(c, 0, tz - 2.9), look = Vector3(tx + 5, 1, tz - 2.9)}
