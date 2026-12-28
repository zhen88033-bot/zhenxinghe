extends Node3D
## 一栋走得进去的写字楼：裙楼正中的大堂、前台、真电梯，楼上每层一家公司。
## 坐标以楼底正中为原点，-Z 是临街的正门，y=0 是大堂地面。电梯停在哪层才布置哪层，别的层窗里照旧是画的。
const Folk := preload("res://脚本/户籍.gd")
const OfficeOrder := preload("res://脚本/楼宇工作单.gd")
const Near := preload("res://脚本/市区近景.gd")
const Block := preload("res://脚本/住宅楼.gd")
const Shapes := preload("res://工具/家居造型.gd")
const Grid := preload("res://脚本/走格.gd")
const Spot := preload("res://脚本/人生互动.gd")
const Parts := preload("res://脚本/楼房细部.gd")
const Art := preload("res://脚本/写字楼陈设.gd")
const Live := preload("res://脚本/写字楼动静.gd")
const Daylight := preload("res://脚本/室内光.gd")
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

var city: City
var live := Live.new()   # 会动的那些，见 写字楼动静.gd
var hall: Node3D         # 大堂
var gate_z := 0.0        # 闸机在哪
var printer := Vector3.ZERO
var rests := []          # 楼上玩家能坐的空位：{at, look, out, words}
var _shows := []         # 正布置的这层有哪些屏幕
var _later: Array[Callable] = []   # 这层还没搭完的，一帧做一件
var _blocks: Array[Rect2] = []    # 角落占的地，走路的人绕开
var _benches := []       # 哪几处是工位，头顶吊灯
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
var office_jobs: Array[Node3D] = []
var job_sites := []
var spots := {}          # 地方 -> {at, look, seat}，坐标是这栋楼的
var grid
var ground               # 大堂的走格
var _tower: MultiMesh
var _podium: Array[MultiMeshInstance3D] = []
var _front: Shaper
var _leaves: Array[MeshInstance3D] = []
var _open := 0.0
var alight := false      # 大堂着火：自动门一直开着
var callers: Array = []  # 大门要给谁开：楼里.gd 每帧给

func setup(t: Dictionary, town: City) -> void:
	info = t
	city = town
	live.name = "动静"
	live.tower = self
	add_child(live)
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
	_lobby()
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
	# 裙楼的屋面和塔楼头一层的地面一样高，塔楼底下那块空出来，不然屋面盖花了地毯
	var hole := Vector2((tx + .1) / info.low.size.x, (tz + .1) / info.low.size.z)
	for q in [[-.5, -.5, .5, -hole.y], [-.5, hole.y, .5, .5], [-.5, -hole.y, -hole.x, hole.y], [hole.x, -hole.y, .5, hole.y]]:
		s.quad(Vector3(q[0], 1, q[1]), Vector3(q[2], 1, q[1]), Vector3(q[2], 1, q[3]), Vector3(q[0], 1, q[3]), Vector3.UP, LIT, Color.WHITE)
	var m := s.mesh()
	m.surface_set_material(0, preload("res://资源/楼房.tres"))
	var mass: Mesh = Near.new().mass_mesh(func(part: int, _n: int) -> bool: return part > 0)
	# 裙楼屋顶的机房、水箱，落在塔楼底下的不要，不然戳进塔楼头一层
	var foot := Rect2(-tx - .16, -tz - .16, tx * 2 + .32, tz * 2 + .32)
	var roof: Mesh = Near.new().mass_mesh(func(part: int, n: int) -> bool: return part > 0 and not (part in [3, 4] and Near.roof_plot(part, n, info.low.size).intersects(foot)))
	var list := [["裙楼", _paint_mm(m, [low])], ["塔楼", _paint_mm(_tower_mesh(), [high])], ["裙楼体块", _paint_mm(roof, [low])], ["体块", _paint_mm(mass, [high])]]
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
	var stone := Color("4d5054")
	var dark := Color("2f3438")
	for k: float in [-1.0, 1.0]:
		s.box(minf(k * (w - .55), k * w), 0, -.02, maxf(k * (w - .55), k * w), 3.1, .34, Shaper.QUARTZ, stone)
		s.box(minf(k * (w - .57), k * (w + .02)), 0, -.03, maxf(k * (w - .57), k * (w + .02)), .16, .37, Shaper.QUARTZ, dark)
		for x: float in [.16, .39]: s.box(k * (w - x) - .012, .16, .34, k * (w - x) + .012, 2.86, .355, Shaper.SATIN_STEEL, Color("b08d57"))
		Parts.lit(s, k * (w - .275) - .035, .4, .34, k * (w - .275) + .035, 2.7, .352, Color("ffe3b0"), 1.3)
	s.box(-w, 2.86, -.02, w, 3.12, .34, Shaper.QUARTZ, stone)
	# 雨棚：钢梁挑着，底下一条条木色铝板，中间嵌筒灯，前沿一道亮边
	s.box(-w + .3, 3.06, .1, w - .3, 3.17, 1.9, Shaper.GLOSS, dark)
	for i in 14: s.box(-w + .36, 3.03, .16 + i * .122, w - .36, 3.06, .25 + i * .122, Shaper.VENEER, Color("9a7450"))
	s.box(-w + .28, 3.02, 1.88, w - .28, 3.19, 1.93, Shaper.SATIN_STEEL, STEEL)
	Parts.lit(s, -w + .3, 3.0, 1.885, w - .3, 3.018, 1.925, Color("ffedd0"), 1.5)
	var n := maxi(3, roundi(w * .9))
	for i in n:
		var x := lerpf(-w + .9, w - .9, i / float(n - 1))
		s.tube(Vector3(x, 3.035, 1.0), Vector3(x, 3.012, 1.0), .085, .085, 16, Shaper.SATIN_STEEL, STEEL)
		Parts.lit(s, x - .05, 3.014, .95, x + .05, 3.028, 1.05, Color("ffedd0"), 1.6)
	for k: float in [-1.0, 1.0]:
		s.tube(Vector3(k * (w - .5), 3.18, 1.75), Vector3(k * (w - .5), 4.1, .1), .018, .018, 8, Shaper.CHROME, STEEL)
		s.tube(Vector3(k * (w - .5), 4.1, .0), Vector3(k * (w - .5), 4.1, .12), .06, .06, 12, Shaper.CHROME, STEEL, true)
		# 门口两只方花钵，修成球的黄杨
		var x := k * (w - .28)
		s.box(x - .24, -.1, .5, x + .24, .52, .98, Shaper.QUARTZ, dark)
		s.box(x - .2, .52, .54, x + .2, .53, .94, Shaper.SOIL, Color("4a3828"))
		s.ell(Vector3(x, .84, .74), Vector3(.25, .27, .25), 12, 8, Shaper.LEAF, Color("3f6434"), .12)
		for i in 90:
			var d := Vector3(s.rnd(-1, 1), s.rnd(-.8, 1), s.rnd(-1, 1)).normalized()
			s.leaf(Vector3(x, .84, .74) + d * .25, d + Vector3(s.rnd(-.5, .5), s.rnd(-.2, .6), s.rnd(-.5, .5)), .075, .05, s.vary(Color("4f7d42"), .25), .02, 1)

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

const CEILING := 1 << 14   ## 天花板单独一层，屋里的灯不照它，免得灯底下糊一团白
func _lamp(parent: Node3D, at: Vector3, reach := 8.0, energy := 1.0, c := Color("fff4e2")) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = c
	l.light_energy = energy
	l.light_specular = .1
	l.light_cull_mask = 0xFFFFF & ~CEILING
	l.omni_range = reach
	l.omni_attenuation = .8
	l.distance_fade_enabled = true
	l.distance_fade_begin = 45
	l.distance_fade_length = 10
	l.add_to_group("自管灯")
	parent.add_child(l)
	return l

# 屋里的光：不吃户外天光，自己一份环境光，窗边补天光
func _indoor(parent: Node3D, box: AABB, eye: Vector3, day: float, night: float, shine: float, lit := Callable()) -> Node3D:
	var light = Daylight.new()
	parent.add_child(light)
	light.lamplight = Color("ffeedb")
	light.room(box, eye, day, night, shine, lit)
	light._probes[-1][0].box_projection = true
	return light

# ───────── 大堂 ─────────
func _lobby() -> void:
	hall = Node3D.new()
	hall.name = "前厅"
	add_child(hall)
	var look: Dictionary = Art.LOOKS[posmod(info.seed, Art.LOOKS.size())]
	var s := Shaper.new(61)
	var w := wide / 2
	var front := -hz
	var dark := Color("37342f")
	var pale := Color("b8ad9b")
	var brass := Color("b98f56")
	# 地：浅色石材，四边和进门那一条压深色，拿铜条收口
	s.solid_box(-w, -.2, front + .02, w, 0, .25, Art.MARBLE, look.stone.darkened(.13))
	for k: float in [-1.0, 1.0]:
		s.box(minf(k * w, k * (w - .5)), 0, front + .25, maxf(k * w, k * (w - .5)), .003, 0, Art.MARBLE, dark)
		s.box(k * (w - .5) - .012, 0, front + .25, k * (w - .5) + .012, .004, 0, Art.BRASS, brass)
		s.box(k * 1.3 - .012, 0, front + 2.7, k * 1.3 + .012, .004, 0, Art.BRASS, brass)
	s.solid_box(-w + .4, -G - .1, front - 1.9, w - .4, -.03, front + .02, Shaper.PAVE, Color("8f8c86"))
	s.box(-1.5, 0, front + .5, 1.5, .012, front + 2.5, Art.CARPET, Color("34383d"))      # 蹭鞋垫
	for z: float in [front + .5, front + 2.5]: s.box(-1.52, 0, z - .015, 1.52, .014, z + .015, Shaper.SATIN_STEEL, STEEL)
	# 吊顶、门头里皮、侧墙都从外墙往里让 2 厘米，不然和裙楼的外墙在同一个面上，会闪
	var roof := Shaper.new(62)
	roof.box(-w, 4.2, front + .02, w, 4.3, .25, Shaper.PAINT, WHITE)
	for k: float in [-1.0, 1.0]:       # 四边矮一截，里头藏灯带往上打
		roof.box(minf(k * w, k * (w - 1.0)), 3.86, front + .02, maxf(k * w, k * (w - 1.0)), 4.2, .25, Shaper.PAINT, WHITE)
		Parts.lit(roof, minf(k * (w - 1.0), k * (w - 1.03)), 3.95, front + 1.1, maxf(k * (w - 1.0), k * (w - 1.03)), 4.0, -.9, Color("ffe2b4"), 1.5)
	for q in [[front + .02, front + 1.0], [-.8, .25]]: roof.box(-w + 1.0, 3.86, q[0], w - 1.0, 4.2, q[1], Shaper.PAINT, WHITE)
	for q in [front + 1.0, -.83]: Parts.lit(roof, -w + 1.05, 3.95, q, w - 1.05, 4.0, q + .03, Color("ffe2b4"), 1.5)
	var n := maxi(4, int(-front / 1.7))
	for i in n: for k: float in [-1.0, 1.0]:     # 边上一溜筒灯，照着墙
		var z := lerpf(front + .9, -.7, i / float(n - 1))
		roof.tube(Vector3(k * (w - .5), 3.862, z), Vector3(k * (w - .5), 3.845, z), .075, .075, 16, Shaper.SATIN_STEEL, STEEL)
		Parts.lit(roof, k * (w - .5) - .045, 3.846, z - .045, k * (w - .5) + .045, 3.856, z + .045, Color("ffe9c8"), 1.7)
	for q in [[1.9, front + 2.3, front + 6.9, 3.45], [1.35, front + 3.1, front + 6.1, 3.2]]:       # 两圈套着的方环灯
		if q[0] > w - 1.3: continue
		for e in [[-q[0], q[1], q[0], q[1] + .07], [-q[0], q[2] - .07, q[0], q[2]], [-q[0], q[1], -q[0] + .07, q[2]], [q[0] - .07, q[1], q[0], q[2]]]:
			roof.box(e[0], q[3], e[1], e[2], q[3] + .09, e[3], Art.ALU, INK)
			Parts.lit(roof, e[0] + .012, q[3] - .012, e[1] + .012, e[2] - .012, q[3], e[3] - .012, Color("fff0d6"), 1.7)
		for x: float in [-q[0] + .035, q[0] - .035]: for z: float in [q[1] + .035, q[2] - .035]: roof.tube(Vector3(x, q[3] + .09, z), Vector3(x, 4.2, z), .005, .005, 5, Shaper.CHROME, STEEL)
	# 前台那面木格栅，对面石材墙上一块大屏
	var dz := front + 5.2 if -front > 12 else front + 4.6
	var dx := w - 1.7
	for k: float in [-1.0, 1.0]:
		s.wall_z(front + .02, .25, k * (w - .06), .12, 0, 4.2, [], Art.MARBLE, pale)
		var x := k * (w - .12)
		s.box(minf(x, x - k * .02), 0, front + .25, maxf(x, x - k * .02), .14, 0, Art.BRASS, brass)
		for i in 5:
			var z := lerpf(front + .7, -.5, i / 4.0)
			if absf(z - dz) > 2.35: s.box(minf(x, x - k * .025), .14, z - .02, maxf(x, x - k * .025), 3.86, z + .02, Art.BRASS, brass)
	var wall := w - .12
	s.box(wall - .07, .14, dz - 2.2, wall, 3.7, dz + 2.2, Art.SLAT, look.oak)
	for z: float in [dz - 2.2, dz + 2.2]: Parts.lit(s, wall - .05, .2, z - .02, wall - .02, 3.66, z + .02, Color("ffdfae"), 1.2)
	s.box(-wall, 1.18, dz - 2.45, -wall + .05, 3.32, dz + 2.45, Shaper.GLOSS, INK)
	var tv := [{xf = Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-wall + .056, 2.25, dz)), size = Vector2(4.8, 2.04), kind = 10, seed = .37, on = 1.0}]
	s.wall_x(-w, w, front + .12, .2, 3.1, 4.2, [], Shaper.PAINT, WHITE)
	_core_front(s, -w, w, 4.2, Color("3a3733"), brass)
	# 门洞两边的落地玻璃，当中两扇自动门
	var gate := Shaper.new(7)      # 门头在外头，用外头的材质
	gate.push(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, front)))
	_frame(gate, w)
	gate.pop()
	for k: float in [-1.0, 1.0]: gate.col(minf(k * (w - .52), k * (w - .04)), -G, front - .98, maxf(k * (w - .52), k * (w - .04)), .9, front - .5)
	hall.add_child(gate.build("门头"))
	for k: float in [-1.0, 1.0]:
		var a := minf(k * 1.3, k * (w - .5))
		var b := maxf(k * 1.3, k * (w - .5))
		if b - a < .1: continue
		s.glass(Vector3(a, 0, front + .1), Vector3(b, 0, front + .1), Vector3(b, 2.86, front + .1), Vector3(a, 2.86, front + .1), Vector3.FORWARD)
		s.glass(Vector3(a, 0, front + .1), Vector3(b, 0, front + .1), Vector3(b, 2.86, front + .1), Vector3(a, 2.86, front + .1), Vector3.BACK)
		s.col(a, 0, front + .04, b, 2.86, front + .16)
		for x: float in [k * 1.3, k * (1.3 + w - .55) / 2, k * (w - .55)]: s.box(x - .025, 0, front + .05, x + .025, 2.86, front + .15, Shaper.SATIN_STEEL, STEEL)
		s.box(a, 0, front + .06, b, .09, front + .14, Shaper.SATIN_STEEL, STEEL)
		for i in int((b - a) / .12): s.box(a + .06 + i * .12, 1.2, front + .094, a + .1 + i * .12, 1.24, front + .106, Shaper.PLAIN, WHITE)    # 防撞的小方点
	s.box(-1.3, 2.4, front + .02, 1.3, 2.855, front + .2, Shaper.SATIN_STEEL, Color("8d9398"))
	s.box(-.1, 2.46, front + .2, .1, 2.52, front + .24, Shaper.GLOSS, INK)
	# 前台：石材台身悬空一道暖光，台面挑出来，里头矮半截是坐着用的
	s.at(dx, 0, dz)
	s.box(-.4, .0, -1.42, -.14, .1, 1.42, Art.ALU, INK)
	Parts.lit(s, -.44, .1, -1.46, -.42, .125, 1.46, Color("ffd9a0"), 1.6)
	s.solid_box(-.48, .13, -1.5, -.1, 1.06, 1.5, Art.MARBLE, pale)
	s.box(-.5, .16, -.75, -.479, 1.03, .75, Art.SLAT, look.oak)
	s.box(-.56, 1.06, -1.58, .06, 1.1, 1.58, Art.MARBLE, dark)
	s.box(-.1, .72, -1.4, .34, .76, 1.4, Shaper.VENEER, look.top)
	for z: float in [-1.42, 1.38]: s.box(-.1, 0, z, .34, .72, z + .04, Shaper.VENEER, look.oak)
	Art.monitor(s, Vector3(.0, .76, .5), PI / 2, tv, 5, Vector3(.75, 0, 0), .5)
	Art.monitor(s, Vector3(.0, .76, -.45), PI / 2, tv, 2, Vector3(.75, 0, 0), .5, false)
	for i in range(1, tv.size()): tv[i].on = 1.0
	s.box(-.4, 1.1, .55, -.18, 1.115, .85, Shaper.PLAIN, WHITE)      # 登记簿、笔
	s.tube(Vector3(-.3, 1.122, .6), Vector3(-.24, 1.122, .74), .005, .005, 6, Shaper.GLOSS, INK)
	s.lathe(Vector3(-.26, 1.1, -1.15), [[.05, 0], [.075, .1], [.045, .2], [.05, .24]], 16, Shaper.GLOSS, Color("dfe4e2"))      # 插花
	for i in 9:
		var d := Vector3(cos(i * 2.4) * .16, s.rnd(.28, .46), sin(i * 2.4) * .16)
		var o := Vector3(-.26, 1.32, -1.15)
		s.tube(o, o + d, .003, .003, 4, Shaper.LEAF, Color("5f8a3a"))
		s.ell(o + d, Vector3.ONE * s.rnd(.025, .04), 8, 6, Shaper.CLOTH, [Color("f2ece0"), Color("e8a59a"), Color("e9c46a")][i % 3])
		s.leaf(o + d * .5, Vector3(d.x, .1, d.z), .13, .05, Color("5f8a3a"), .02)
	s.pop()
	Art.chair(s, dx + .75, dz, PI / 2)
	spots["保安"] = {at = Vector3(dx + .75, 0, dz), look = Vector3(dx - 3, 1, dz), seat = Vector3(dx + .72, SEAT, dz)}
	var span := title.length() * .4 + .5
	s.box(wall - .1, 2.4, dz - span / 2, wall - .07, 3.05, dz + span / 2, Art.ALU, INK)
	Parts.lit(s, wall - .095, 2.37, dz - span / 2, wall - .075, 2.39, dz + span / 2, Color("ffe2b4"), 1.4)
	_label(hall, title, Vector3(wall - .108, 2.73, dz), -PI / 2, .36, Color("ffe9bf"), 40)
	# 大屏底下等人的地方
	var sx := -w + .75
	s.box(sx - .3, .003, dz - 2.35, sx + 1.95, .016, dz + 2.35, Shaper.RUG, Color("8b8578"))
	for i in 2:
		var z := dz - 1.2 + i * 2.4
		s.at(sx, 0, z, PI / 2)
		Art.sofa(s, 1.7, Color("5b6a70"))
		s.pop()
		for k: float in [-.42, .42]: live.seat_at(hall, Vector3(sx + .06, 0, z + k), Vector3(3, 0, z + k), Vector3(sx + .75, 0, z + k), "坐沙发上等会儿")
	s.lathe(Vector3(sx + 1.3, 0, dz), [[.24, 0], [.24, .02], [.04, .04], [.04, .37], [.43, .38], [.44, .41], [.001, .415]], 28, Art.MARBLE, look.stone)
	s.col(sx + .95, 0, dz - .35, sx + 1.65, .41, dz + .35)
	Art.papers(s, Vector3(sx + 1.2, .415, dz + .1), 2, Color("35506e"))
	Art.sprig(s, Vector3(sx + 1.42, .415, dz - .15), .1)
	for q in [[Vector3(-w + .62, 0, front + 1.0), 2.1, 0], [Vector3(w - .62, 0, front + 1.0), 2.1, 0], [Vector3(-w + .55, 0, -.65), 1.3, 2]]: Art.plant(s, q[0], q[1], q[2])
	# 闸机：一排四道，两头拿花槽挡住，玻璃翅膀在 写字楼动静.gd 里动
	gate_z = front + 8.2 if -front > 12 else front + 7.6
	for i in 5:
		s.at((i - 2) * 1.12, 0, gate_z)
		Art.gate(s)
		s.pop()
	for i in 4: for k: float in [-1.0, 1.0]:
		var x := (i - 1.5) * 1.12
		var wing := Shaper.new()
		for e: Vector3 in [Vector3.BACK, Vector3.FORWARD]: wing.glass(Vector3(minf(-k * .4, 0), .2, 0), Vector3(maxf(-k * .4, 0), .2, 0), Vector3(maxf(-k * .4, 0), .92, 0), Vector3(minf(-k * .4, 0), .92, 0), e)
		wing.box(-k * .4 - .006, .2, -.007, -k * .4 + .006, .92, .007, Shaper.CHROME, STEEL)
		for e in 5: wing.box(minf(-k * .37, 0), .5 + e * .04, -.003, maxf(-k * .37, 0), .515 + e * .04, .003, Shaper.PLAIN, Color("c9eaf5"))
		var mi := wing.build("闸翅")
		mi.position = Vector3(x + k * .47, 0, gate_z)
		hall.add_child(mi)
		live.gates.append([mi, x + k * .47, k])
	for k: float in [-1.0, 1.0]:
		var l := w - .14 - 2.4
		if l < .3: continue
		s.at(k * (2.4 + l / 2), 0, gate_z)
		Art.trough(s, l, .55, dark)
		s.pop()
	# 楼层牌、三只钟
	var bx := minf(2.95, w - .85)
	s.box(bx - .78, .87, -.05, bx + .78, 2.78, 0, Art.BRASS, brass)
	s.box(bx - .75, .9, -.056, bx + .75, 2.75, -.04, Shaper.GLOSS, INK)
	if w > 3.9:
		for i in 3:
			var at := Vector3(-w + .62 + i * .62, 2.3, -.02)
			Art.clock(s, at, .2)
			live.add_clock(hall, at, .2, [0.0, -8.0, -13.0][i], -1)
			_label(hall, ["北京", "伦敦", "纽约"][i], at + Vector3(0, -.33, -.02), PI, .11, Color("e8dcc0"), 14)
	var body := Art.build(s, "大堂")
	body.visibility_range_end = 110
	hall.add_child(body)
	Art.screens(hall, tv)
	var lines := PackedStringArray()
	for i in range(info.storeys - 1, -1, -1):
		if info.storeys <= 16 or i % 2 == 0: lines.append("%2d 层　%s" % [i + 2, Folk.firm(info, i).n])
	var board := _label(hall, "\n".join(lines), Vector3(bx, 1.8, -.062), PI, minf(.09, 1.66 / lines.size() * .8), Color("f2e6c8"), 18)
	board.line_spacing = 1
	_label(hall, title, Vector3(0, 3.3, -.03), PI, .42, Color("f0d29a"), 40)
	_lamp(hall, Vector3(0, 3.1, front + 4.6), 9, 1.0, Color("ffeed6"))
	_lamp(hall, Vector3(0, 3.3, -2.0), 7, .8, Color("ffeed6"))
	_lamp(hall, Vector3(w - 1.1, 3.0, dz), 4.5, .22, Color("ffdfae"))
	_soft(s.solids, hall, 0.0)
	var light := _indoor(hall, AABB(Vector3(-w, -.3, front + .05), Vector3(w * 2, 4.6, -front + .3)), Vector3(0, 1.7, front + 5.5), .34, .62, .5)
	light.window(Vector3(0, 2.7, front + .5), Vector3(0, -.45, 1), 9, 1.6)
	Daylight.indoors(hall)
	hall.get_node("门头").layers = 1
	var top := Art.build(roof, "顶")
	top.layers = CEILING
	top.visibility_range_end = 110
	hall.add_child(top)
	for k: float in [-1.0, 1.0]:
		var leaf := Shaper.new()
		var a := minf(0, k * 1.28)
		var b := maxf(0, k * 1.28)
		for q: Vector3 in [Vector3.FORWARD, Vector3.BACK]: leaf.glass(Vector3(a, .05, 0), Vector3(b, .05, 0), Vector3(b, 2.4, 0), Vector3(a, 2.4, 0), q)
		for q in [[a, .0, b, .08], [a, 2.34, b, 2.4], [a, 0, a + .05, 2.4], [b - .05, 0, b, 2.4]]: leaf.box(q[0], q[1], -.03, q[2], q[3], .03, Shaper.SATIN_STEEL, STEEL)
		for z: float in [-.06, .06]: leaf.tube(Vector3(k * .14, .8, z), Vector3(k * .14, 1.5, z), .014, .014, 8, Shaper.CHROME, STEEL, true)
		leaf.box(k * .7 - .16, 1.3, -.004, k * .7 + .16, 1.34, .004, Shaper.PLAIN, WHITE)
		leaf.col(a, 0, -.04, b, 2.4, .04)
		var mi := leaf.build("自动门")
		mi.position = Vector3(0, 0, front + .16)
		mi.set_meta("k", k)
		add_child(mi)
		_leaves.append(mi)
	ground = Grid.new()
	ground.open(Rect2(-w, front, w * 2, -front), .15)
	_fill(ground, s.solids, 0.0)

# 家具脚下压一圈软影，和医院用的是同一套
func _soft(solids: Array, to: Node3D, y: float) -> void:
	load("res://脚本/医院楼层.gd").soft(solids, to, [[y - .02, y + .16, y + .022]])
	var mi := to.get_node_or_null("脚下的影") as MeshInstance3D
	if mi == null: return
	if _ink == null:
		_ink = mi.mesh.surface_get_material(0).duplicate()
		_ink.set_shader_parameter("tone", Vector3.ZERO)
		_ink.set_shader_parameter("strength", .42)
	mi.material_override = _ink
static var _ink: ShaderMaterial

# 楼芯朝着电梯厅的那面墙：一部真电梯，旁边一部检修中的
func _core_front(s: Shaper, x0: float, x1: float, h: float, c: Color, trim := STEEL) -> void:
	s.wall_x(x0, x1, .125, .25, 0, h, [[LX - .47, LX + .47, 0, 2.12]], Art.MARBLE, c)
	for x: float in [LX, -LX]:
		for q in [[-.57, 0.0, -.47, 2.22], [.47, 0.0, .57, 2.22], [-.57, 2.12, .57, 2.22]]: s.box(x + q[0], q[1], -.03, x + q[2], q[3], 0, Art.BRASS, trim)
		s.box(x - .2, 2.3, -.03, x + .2, 2.48, 0, Shaper.GLOSS, Color("20232a"))
	for k: float in [-1.0, 1.0]: s.box(minf(-LX, -LX + k * .465), 0, -.015, maxf(-LX, -LX + k * .465), 2.12, 0, Shaper.SATIN_STEEL, STEEL.darkened(.05))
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
	if _later: _later.pop_front().call()
	var near := alight
	for p: Vector3 in callers:
		var q := to_local(p)
		if absf(q.x) < 1.7 and absf(q.z + hz) < 2.4 and q.y > -1 and q.y < 2.5: near = true
	var to := 1.0 if near else 0.0
	if _open == to: return
	_open = move_toward(_open, to, dt * 1.6)
	for mi in _leaves: mi.position.x = mi.get_meta("k") * 1.22 * smoothstep(0, 1, _open)

# ───────── 楼上一层 ─────────
## 布置塔楼第 n 层，原来那层收走。-1 是都收走
func close_jobs() -> void:
	for u in office_jobs:
		if is_instance_valid(u): u.depart()
	office_jobs.clear()

func furnish(n: int) -> void:
	if n == storey: return
	close_jobs()
	live.clear()
	_later.clear()
	rests = []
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
	var s := Shaper.quick(info.seed + n)
	var look: Dictionary = Art.LOOKS[posmod(hash([info.seed, n, "装修"]), Art.LOOKS.size())]
	var accent: Color = firm.color
	room = Node3D.new()
	room.name = "%d层" % (n + 2)
	add_child(room)
	_shows = []
	s.at(0, y, 0)
	_ring(s, tx, tz, -.16, 0, Art.CARPET, Color("6a6d70").lerp(accent, .10))
	# 绕着楼芯一圈是木地板的过道，电梯厅铺石材
	var aisle := CX + 1.75
	for q in [[-aisle, HALL + .1, -CX, CZ + .2], [CX, HALL + .1, aisle, CZ + .2]]: s.box(q[0], .001, q[1], q[2], .010, q[3], Shaper.BOARD, look.oak)
	s.box(-aisle, .001, CZ + .2, aisle, .010, tz - .16, Shaper.FLOOR_TILE, look.stone.darkened(.3))
	for x: float in [-aisle, aisle]: s.box(x - .015, .001, HALL + .1, x + .015, .013, CZ + .2, Art.BRASS, Color("b98f56"))
	s.box(-CX, .001, HALL + .1, CX, .012, 0, Art.MARBLE, look.stone)
	_curtain_wall(s)
	# 楼芯
	_core_front(s, -CX, CX, HT, Color("8d877d"))
	for k: float in [-1.0, 1.0]:
		s.wall_z(.25, CZ - .2, k * (CX - .1), .2, 0, HT, [], Shaper.PAINT, WHITE)      # 夹在前后两面墙当中，转角归那两面，不然两层墙叠着闪
		s.box(minf(k * CX, k * (CX + .012)), 0, 0, maxf(k * CX, k * (CX + .012)), .1, CZ, Art.ALU, look.metal)
		s.box(minf(k * CX, k * (CX + .03)), .1, .25, maxf(k * CX, k * (CX + .03)), HT, 2.0, Art.FELT, accent.lerp(Color("8d949a"), .45))
		for e in [[0.0, 2.1, 2.14, 2.2], [0.0, 2.1, 3.12, 3.18], [2.1, 2.16, 2.14, 3.18]]: s.box(minf(k * CX, k * (CX + .04)), e[0], e[2], maxf(k * CX, k * (CX + .04)), e[1], e[3], Art.ALU, look.metal)
		s.box(k * CX - .015, 0, 2.2, k * CX + .015, 2.1, 3.12, Shaper.VENEER, look.oak)
		s.path([Vector3(k * (CX + .02), 1.02, 2.98), Vector3(k * (CX + .06), 1.02, 2.98), Vector3(k * (CX + .06), 1.02, 2.86)], .009, 6, Shaper.CHROME, STEEL)
	s.box(-CX - .05, .75, 3.45, -CX, 1.55, 4.15, Shaper.GLOSS, Color("b3271e"))         # 消火栓
	s.box(-CX - .056, .8, 3.5, -CX - .05, 1.5, 4.1, Shaper.GLOSS, Color("c93a2f"))
	Parts.lit(s, -CX - .04, 2.24, 2.42, -CX, 2.42, 2.9, Color("2fae62"), .9)            # 安全出口
	s.box(-CX - .02, 1.25, .5, -CX - .03 - .01, 2.05, 1.75, Shaper.VENEER, look.oak)      # 布告栏
	for i in 7: s.box(-CX - .046, 1.33 + (i % 2) * .34, .56 + i * .155, -CX - .04, 1.6 + (i % 2) * .34, .73 + i * .155, Shaper.PLAIN, [WHITE, Color("f0d264"), Color("bfe0e6"), accent.lerp(WHITE, .5)][i % 4])
	s.wall_x(-CX, CX, CZ - .1, .2, 0, HT, [], Shaper.PAINT, WHITE)
	_hall(s, firm, look)
	_meeting(s, firm, look)
	var c := (CX + tx) / 2 + .3
	_desks(s, firm, y, look)
	_office(s, firm, look)
	_pantry(s, firm, look)
	_corner(s, c, look)
	s.pop()
	var g = Grid.new()
	g.open(Rect2(-tx, -tz, tx * 2, tz * 2), .15)
	_fill(g, s.solids, y)
	for q: Rect2 in _blocks: g.block(q)
	g.block(Rect2(-CX, 0, CX * 2, CZ))
	grid = g
	for k in spots:
		if k == "保安": continue
		var q: Vector2 = g.near(Folk.flat(spots[k].at))
		spots[k].at = Vector3(q.x, y, q.y)
		if spots[k].has("seat"): spots[k].seat.y += y
	for q in rests:
		var out: Vector2 = g.near(Folk.flat(q.out))
		live.seat_at(room, q.at + Vector3.UP * y, q.look, Vector3(out.x, y, out.y), q.words)
	var mi := Art.build(s, "陈设")
	mi.visibility_range_end = 120
	room.add_child(mi)
	_soft(s.solids, room, y)
	_later.append(func(): live.show_screens(room, _shows))
	_label(room, firm.n, Vector3(1.55, y + 2.3, HALL + .13), 0, .3, Color("fff3d8") if look.oak.v < .6 else accent.darkened(.25))
	_label(room, "%d" % (n + 2), Vector3(0, y + 1.75, -.02), PI, .4, Color("f4e8cc"))
	_label(room, "经理室", Vector3(-4.75, y + 2.3, CZ + .16), PI, .15, WHITE, 12)
	_label(room, "会议室", Vector3(-.7, y + 2.36, HALL + .04), 0, .13, WHITE, 12)
	_label(room, "洗手间", Vector3(CX + .045, y + 2.24, 2.65), PI / 2, .14, INK, 12)
	_label(room, "安全出口", Vector3(-CX - .05, y + 2.33, 2.66), -PI / 2, .1, WHITE, 16)
	var light := _indoor(room, AABB(Vector3(-tx, y - .2, -tz), Vector3(tx * 2, HT + .3, tz * 2)), Vector3(0, y + 1.6, -2.2), .42, 1.1, .3, live._any_on)
	for x: float in [-tx * .55, tx * .55]: for k: float in [-1.0, 1.0]: light.window(Vector3(x, y + 2.5, k * (tz - .25)), Vector3(0, -.5, -k), 8, 1.2)
	for k: float in [-1.0, 1.0]: light.window(Vector3(k * (tx - .25), y + 2.5, 0), Vector3(-k, -.5, 0), 8, 1.2)
	Daylight.indoors(room)
	var lamps := [[], [], [], []]
	for x: float in [-c, c]:
		for z: float in [-tz + 3.4, tz - 4.6]: lamps[0 if x < 0 else 1].append(_lamp(room, Vector3(x, y + 2.5, z), 9.5, .8))
	lamps[2] = [_lamp(room, Vector3(0, y + 2.5, -2.3), 6.5, .75), _lamp(room, Vector3(0, y + 2.5, -tz + 2.8), 6.5, .7)]
	lamps[3] = [_lamp(room, Vector3(0, y + 2.5, tz - 2.4), 6.5, .75)]
	_later.append(func():
		_lights(room, y, look)
		for i in 4: live.zones.append({mesh = room.get_node("灯%d" % i), lamps = lamps[i].map(func(l): return [l, l.light_energy]), k = 1.0, on = true, last = -99.0}))
	Spot.make(room, Vector3(CX - .42, y + .85, CZ + .32), Vector3(.45, .55, .5), "接杯咖啡", _coffee)
	Spot.make(room, Vector3(-CX + .5, y + .5, CZ + .3), Vector3(.4, .9, .5), "接杯水", _water)
	Spot.make(room, Vector3(-2.35, y + 1.18, -.04), Vector3(.24, .24, .12), "", live.switch).words = live.switch_words
	for i in 4:      # 卷帘的拉绳在每面窗当中
		var at := [Vector3(0, y + .95, tz - .1), Vector3(tx - .1, y + .95, 0), Vector3(0, y + .95, -tz + .1), Vector3(-tx + .1, y + .95, 0)][i] as Vector3
		Spot.make(room, at, Vector3(1.6, 1.2, .2) if i % 2 == 0 else Vector3(.2, 1.2, 1.6), "", live.pull.bind(i)).words = live.pull_words.bind(i)
	live.steam = _steam(Vector3(CX - .42, y + .93, CZ + .5))
	var sheet := Shaper.new()
	sheet.box(-.15, 0, -.105, .15, .002, .105, Shaper.PLAIN, WHITE)
	live.paper = sheet.build("刚印的")
	live.paper.position = Vector3(CX + .62, y + .72, 3.75)
	live.paper.set_meta("x", CX + .62)
	live.paper.hide()
	room.add_child(live.paper)
	live.add_clock(room, Vector3(2.55, y + 2.35, -.02), .2, 0.0, n)

var drink := Callable()   ## 楼里.gd 接上：玩家在茶水间喝东西
func _coffee() -> void:
	live.brew = 6.0
	if drink.is_valid(): drink.call("咖啡")
func _water() -> void: if drink.is_valid(): drink.call("水")

func _steam(at: Vector3) -> Node3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q: Vector2 in [Vector2(0, 1), Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1)]:
		st.set_uv(q)
		st.set_uv2(Vector2(.07, .34))
		st.add_vertex(Vector3.ZERO)
	var m := ShaderMaterial.new()
	m.shader = load("res://着色器/热气.gdshader")
	st.set_material(m)
	var mi := MeshInstance3D.new()
	mi.name = "热气"
	mi.mesh = st.commit()
	mi.custom_aabb = AABB(Vector3(-.2, 0, -.2), Vector3(.4, .5, .4))
	mi.position = at
	mi.hide()
	room.add_child(mi)
	return mi

## 这个地方归哪片灯：0 左 1 右 2 前（电梯厅、会议室）3 后（茶水间）
func zone_of(p: Vector2) -> int: return 0 if p.x < -CX - .1 else (1 if p.x > CX + .1 else (2 if p.y < 1 else 3))

# 四面落地玻璃，和外头的竖梃对着
func _curtain_wall(s: Shaper) -> void:
	var y0 := .24 * fh
	var y1 := .985 * fh
	var y := level(storey)
	for side in 4:
		var n: Vector3 = [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT][side]
		var r := Vector3.UP.cross(n)
		var w := tx if side % 2 == 0 else tz
		var o := n * ((tz if side % 2 == 0 else tx) + .12)
		for f: float in [1.0, -1.0]:
			s.glass(o - r * w + Vector3.UP * y0, o + r * w + Vector3.UP * y0, o + r * w + Vector3.UP * y1, o - r * w + Vector3.UP * y1, n * f)
		var cols := maxi(1, floori((w + .16) * 2 / 1.6))
		var face := Transform3D(Basis(r, Vector3.UP, n), n * (tz if side % 2 == 0 else tx))
		s.push(face)
		s.solid_box(-w, 0, -.14, w, y0, .1, Shaper.PAINT, Color("e0ded8"))               # 窗下的空调箱
		s.box(-w, 0, -.15, w, .09, -.14, Art.ALU, Color("5d6469"))
		s.box(-w, y0, -.2, w, y0 + .03, .1, Shaper.QUARTZ, Color("d6d3cb"))
		s.box(-w, HT - .14, -.16, w, HT, -.12, Shaper.PAINT, WHITE)                        # 帘盒
		s.box(-w, HT - .02, -.12, w, y1 + .02, .06, Shaper.PAINT, Color("c9c8c4"))
		var xs := []
		var drops := []
		for i in range(0, cols + 1):
			var x := clampf(-w + i * 2.0 * w / cols, -w + .035, w - .035)
			s.box(x - .03, y0 + .03, .0, x + .03, HT, .1, Art.ALU, Color("545b61"))
			if i == cols: break
			xs.append(-w + (i + .5) * 2.0 * w / cols)
			drops.append([.0, .35, .0, .6, .2][(i * 7 + side * 3 + storey) % 5])
			if i % 2 == 0: for e in 9: s.box(x + .2 + e * .06, y0 + .029, -.1, x + .23 + e * .06, y0 + .033, .02, Shaper.PLAIN, Color("4d5256"))    # 出风口
			for e in 2: s.box(x + .08, .2 + e * .3, -.143, x + 2.0 * w / cols - .08, .21 + e * .3, -.139, Shaper.PLAIN, Color("aeb0ad"))
		s.pop()
		live.hang(room, side, Transform3D(Basis.IDENTITY, Vector3(0, y, 0)) * face * Transform3D(Basis.IDENTITY, Vector3(0, HT - .01, -.03)), xs, 2.0 * w / cols - .09, drops, HT - y0 - .06)

# 吊顶：60 厘米的矿棉板，灯盘正好占两块；过道上头压低一圈，嵌线灯。四片灯各是一张网格，好分开关
func _lights(parent: Node3D, y: float, look: Dictionary) -> void:
	var s := Shaper.quick(info.seed)
	var parts: Array[Shaper] = [Shaper.quick(), Shaper.quick(), Shaper.quick(), Shaper.quick()]
	for q: Shaper in [s] + parts: q.at(0, y, 0)
	for q in [[-tx, -tz, tx, 0.0], [-tx, 0.0, -CX, CZ], [CX, 0.0, tx, CZ], [-tx, CZ, tx, tz]]: s.box(q[0], HT, q[1], q[2], HT + .05, q[3], Art.CEIL, Color("f0eee8"))
	for x in range(-int(tx / 3.0), int(tx / 3.0) + 1):
		for z in range(-int(tz / 2.4) - 1, int(tz / 2.4) + 1):
			var p := Vector2(x * 3.0, z * 2.4 + .3)
			if absf(p.x) > tx - 1.0 or absf(p.y) > tz - .7: continue
			if absf(p.x) < CX + 1.9 and p.y > HALL and p.y < CZ + .4: continue
			var on := parts[zone_of(p)]
			s.box(p.x - .6, HT - .012, p.y - .3, p.x + .6, HT + .01, p.y + .3, Shaper.PAINT, WHITE)
			Parts.lit(on, p.x - .565, HT - .016, p.y - .265, p.x + .565, HT - .011, p.y + .265, Color("fdf4e4"), 1.15)
			if (x + z) % 2 == 0:      # 送风口
				var v := Vector2(p.x + 1.5, p.y)
				if absf(v.x) < tx - .6 and (absf(v.x) > CX + 2.0 or v.y < HALL - .3 or v.y > CZ + .7):
					s.box(v.x - .3, HT - .014, v.y - .3, v.x + .3, HT + .01, v.y + .3, Shaper.PAINT, WHITE)
					for e in 4: s.box(v.x - .25, HT - .017, v.y - .24 + e * .14, v.x + .25, HT - .013, v.y - .18 + e * .14, Shaper.PLAIN, Color("565b5f"))
			else:                     # 喷淋、烟感
				var v := Vector2(p.x + 1.5, p.y)
				if absf(v.x) > CX + 2.0 and absf(v.x) < tx - .4:
					s.tube(Vector3(v.x, HT, v.y), Vector3(v.x, HT - .05, v.y), .012, .02, 8, Shaper.PAINT, STEEL, true)
					s.lathe(Vector3(v.x + .6, HT - .045, v.y), [[.001, 0], [.045, .005], [.06, .045]], 14, Shaper.PLAIN, WHITE)
	# 过道的矮顶
	var low := HT - .22
	for q in [[-CX - 1.75, HALL + .1, -CX, CZ], [CX, HALL + .1, CX + 1.75, CZ], [-CX, HALL + .1, CX, 0]]: s.box(q[0], low, q[1], q[2], HT, q[3], Shaper.PAINT, WHITE)
	for k: float in [-1.0, 1.0]:
		Parts.lit(parts[1 if k > 0 else 0], k * (CX + .88) - .04, low - .006, HALL + .5, k * (CX + .88) + .04, low - .001, CZ - .4, Color("fff0d8"), 1.4)
		Parts.lit(parts[2], k * 1.7 - .04, low - .006, HALL + .5, k * 1.7 + .04, low - .001, -.4, Color("ffeccc"), 1.4)
	Parts.lit(parts[2], -1.66, low - .006, HALL + .5, 1.66, low - .001, HALL + .58, Color("ffeccc"), 1.4)
	Parts.lit(parts[2], -1.66, low - .006, -.48, 1.66, low - .001, -.4, Color("ffeccc"), 1.4)
	for p: Vector2 in _benches:      # 每条工位上头吊两根长条灯
		for k: float in [-1.0, 1.0]:
			s.box(p.x - 1.9, 2.3, p.y + k * .5 - .03, p.x + 1.9, 2.36, p.y + k * .5 + .03, Art.ALU, look.metal)
			Parts.lit(parts[zone_of(p)], p.x - 1.88, 2.292, p.y + k * .5 - .022, p.x + 1.88, 2.3, p.y + k * .5 + .022, Color("fff3e0"), 1.3)
			for x: float in [-1.7, 1.7]: s.tube(Vector3(p.x + x, 2.36, p.y + k * .5), Vector3(p.x + x, HT, p.y + k * .5), .003, .003, 4, Shaper.PLAIN, STEEL)
	var top := Art.build(s, "顶")
	top.layers = CEILING
	top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(top)
	for i in 4:
		parts[i].box(0, HT + .02, 0, .001, HT + .021, .001, Shaper.PLAIN, WHITE)
		var mi := Art.build(parts[i], "灯%d" % i)
		mi.layers = CEILING
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)

func _glass_wall(s: Shaper, a: Vector2, b: Vector2) -> void:
	var d := (b - a).normalized()
	var l := a.distance_to(b)
	s.push(Transform3D(Basis(Vector3(d.x, 0, d.y), Vector3.UP, Vector3(-d.y, 0, d.x)), Vector3(a.x, 0, a.y)))
	for n: Vector3 in [Vector3.BACK, Vector3.FORWARD]: s.glass(Vector3(0, .06, 0), Vector3(l, .06, 0), Vector3(l, HT, 0), Vector3(0, HT, 0), n)
	s.box(0, 0, -.025, l, .06, .025, Art.ALU, INK)
	s.box(0, HT - .06, -.025, l, HT, .025, Art.ALU, INK)
	var n := maxi(1, roundi(l / 1.5))
	for i in n + 1: s.box(clampf(i * l / n, .018, l - .018) - .018, 0, -.025, clampf(i * l / n, .018, l - .018) + .018, HT, .025, Art.ALU, INK)
	for i in 9: s.box(.01, 1.02 + i * .05, -.004, l - .01, 1.02 + i * .05 + lerpf(.036, .008, i / 8.0), .004, Shaper.PAINT, Color("eef1f1"))       # 玻璃上的磨砂条，往上越来越细
	s.col(0, 0, -.04, l, HT, .04)
	s.pop()

func _door_frame(s: Shaper, x0: float, x1: float, z: float) -> void:
	for x: float in [x0, x1]: s.box(x - .04, 0, z - .06, x + .04, 2.15, z + .06, Art.ALU, INK)
	s.box(x0, 2.15, z - .06, x1, 2.21, z + .06, Art.ALU, INK)

func _rest(at: Vector3, look: Vector3, out: Vector3, words := "坐一会儿") -> void: rests.append({at = at, look = look, out = out, words = words})

# 出电梯：前台、公司名、等候的沙发
func _hall(s: Shaper, firm: Dictionary, look: Dictionary) -> void:
	s.wall_x(.1, CX + .1, HALL, .16, 0, HT, [], Art.SLAT, look.oak)
	s.box(.35, 2.02, HALL + .08, 2.75, 2.58, HALL + .11, Art.ALU, look.metal if look.oak.v < .6 else WHITE)
	if look.oak.v < .6: s.box(.35, 2.02, HALL + .11, 2.75, 2.58, HALL + .115, Art.ALU, firm.color.darkened(.35))
	Parts.lit(s, .36, 1.99, HALL + .085, 2.74, 2.01, HALL + .105, Color("ffe2b4"), 1.4)
	s.at(1.55, 0, HALL + 1.15)
	s.box(-1.05, 0, .24, 1.05, .09, .5, Art.ALU, INK)
	Parts.lit(s, -1.07, .09, .5, 1.07, .11, .52, Color("ffd9a0"), 1.5)
	s.solid_box(-1.1, .12, .2, 1.1, 1.05, .55, Art.MARBLE, look.stone)
	s.box(-.5, .15, .55, 1.08, 1.02, .565, Art.SLAT, firm.color.lerp(look.oak, .35))
	s.box(-1.17, 1.05, .08, 1.17, 1.09, .62, Shaper.VENEER, look.oak)
	s.box(-1.05, .7, -.25, 1.05, .74, .25, Shaper.VENEER, look.top)
	Art.monitor(s, Vector3(-.35, .74, .05), PI, _shows, 5, Vector3(0, 0, -.53))
	s.box(.35, 1.09, .25, .55, 1.32, .29, Shaper.PLAIN, WHITE)
	Art.sprig(s, Vector3(.85, 1.09, .3), .12)
	Art.papers(s, Vector3(-.75, 1.09, .32), 1, firm.color)
	s.pop()
	Art.chair(s, 1.55, HALL + .62, PI)
	spots["位0"] = {at = Vector3(.55, 0, HALL + .55), look = Vector3(1.55, 1, 0), seat = Vector3(1.55, SEAT, HALL + .62)}
	s.at(-CX + .55, 0, -1.6, PI / 2)
	Art.sofa(s, 1.5, firm.color.darkened(.2).lerp(Color("6a6660"), .3))
	s.pop()
	for k: float in [-.38, .38]: _rest(Vector3(-CX + .6, 0, -1.6 + k), Vector3(3, 0, -1.6 + k), Vector3(-CX + 1.35, 0, -1.6 + k))
	Art.plant(s, Vector3(CX - .3, 0, -.45), 1.7, 0)
	Art.plant(s, Vector3(-CX + .35, 0, -.4), 1.1, 2)
	Art.clock(s, Vector3(2.55, 2.35, -.02), .2)
	s.box(-2.45, 1.24, -.015, -2.25, 1.38, 0, Shaper.GLOSS, WHITE)      # 灯的开关
	for i in 3: s.box(-2.435 + i * .06, 1.26, -.02, -2.385 + i * .06, 1.36, -.015, Shaper.GLOSS, Color("d5d5d0"))

func _meeting(s: Shaper, firm: Dictionary, look: Dictionary) -> void:
	var z0 := -tz + .15
	var z1 := HALL
	var w := CX + .1
	_glass_wall(s, Vector2(-w, z0), Vector2(-w, z1))
	_glass_wall(s, Vector2(-w, z1), Vector2(-1.25, z1))
	s.wall_z(z0, z1, w, .12, 0, HT, [], Art.FELT, firm.color.lerp(Color("868b90"), .55), {px = [Art.SLAT, look.oak]})      # 挂电视的那面是实墙，吸音毡
	s.wall_x(-.15, .1, z1, .16, 0, HT, [], Art.SLAT, look.oak)
	s.box(-1.25, 2.2, z1 - .03, -.15, HT, z1 + .03, Art.ALU, INK)
	_door_frame(s, -1.25, -.15, z1)
	var c := (z0 + z1) / 2 - .1
	var l := minf((z1 - z0) / 2 - 1.1, 1.9)
	s.box(-1.9, .003, c - l - .75, 1.9, .015, c + l + .75, Shaper.RUG, Color("7f8488").lerp(firm.color, .2))
	# 船形桌面，中间一道走线盒
	for i in 8:
		var a := lerpf(-l, l, i / 8.0)
		var b := lerpf(-l, l, (i + 1) / 8.0)
		var wa := .66 - .12 * (a / l) * (a / l)
		var wb := .66 - .12 * (b / l) * (b / l)
		s.hexa([Vector3(-wa + .02, .708, c + a), Vector3(wa - .02, .708, c + a), Vector3(wb - .02, .708, c + b), Vector3(-wb + .02, .708, c + b),
			Vector3(-wa, .75, c + a), Vector3(wa, .75, c + a), Vector3(wb, .75, c + b), Vector3(-wb, .75, c + b)], Shaper.VENEER, look.oak)
	s.box(-.07, .75, c - .5, .07, .754, c + .5, Art.ALU, INK)
	for z: float in [c - l + .55, c + l - .55]:
		s.box(-.32, 0, z - .16, .32, .03, z + .16, Art.ALU, INK)
		s.box(-.2, .03, z - .05, .2, .708, z + .05, Art.ALU, INK)
	s.lathe(Vector3(0, .754, c), [[.07, 0], [.075, .02], [.05, .035], [.001, .037]], 18, Shaper.GLOSS, INK)     # 会议电话
	s.col(-.62, 0, c - l, .62, .75, c + l)
	for i in 6:
		var k := -1.0 if i % 2 == 0 else 1.0
		var z := c + (i / 2 - 1) * (l - .45)
		Art.chair(s, k * 1.0, z, k * PI / 2)
		if i % 3 != 2:
			s.box(k * .42 - .11, .75, z - .15, k * .42 + .11, .762, z + .15, Shaper.PLAIN, [WHITE, firm.color, Color("3a3f45")][i % 3])
			s.tube(Vector3(k * .3, .757, z - .1), Vector3(k * .3, .757, z + .04), .005, .005, 6, Shaper.GLOSS, INK)
		if i % 3 == 0: Art.mug(s, Vector3(k * .35, .75, z + .25), firm.color)
		elif i % 3 == 1: Shapes.bottle(s, k * .32, .75, z + .24, .03, .21, Color("cfe3ec"), WHITE, firm.color)
		spots["会%d" % i] = {at = Vector3(k * 1.55, 0, z), look = Vector3(-k * .6, 1, z), seat = Vector3(k * 1.0, SEAT, z)}
	# 电视放着片子，边上一块白板；上头两盏吊灯
	var tv := Vector3(w - .1, 1.62, c - .35)
	s.box(w - .1, 1.1, c - 1.35, w - .06, 2.14, c + .45, Shaper.GLOSS, INK)
	_shows.append({xf = s.xf * Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(w - .104, 1.62, c - .45)), size = Vector2(1.76, 1.0), kind = 11, seed = s.rf(), seat = tv})
	var bw := minf(1.3, z1 - c - .85)
	if bw > .6:
		s.push(Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(w - .075, 0, c + .62 + bw / 2)))
		s.box(-bw / 2, 1.0, -.01, bw / 2, 2.05, .006, Shaper.GLOSS, Color("f6f6f2"))
		for e in [[-bw / 2 - .015, .985, bw / 2 + .015, 1.0], [-bw / 2 - .015, 2.05, bw / 2 + .015, 2.065], [-bw / 2 - .015, 1.0, -bw / 2, 2.05], [bw / 2, 1.0, bw / 2 + .015, 2.05]]: s.box(e[0], e[1], -.01, e[2], e[3], .015, Art.ALU, STEEL)
		Art.scribble(s, bw, firm.color, .007)
		s.pop()
	for k: float in [-.5, .5]: Art.pendant(s, Vector3(0, 1.95, c + k * l), HT, .2, INK)

## 工位铺满窗边两片：每片几列几排按楼的大小算。一层二十来个人用不了那么多，靠楼芯的几处腾出来，
## 做休闲角、电话亭、高桌、储物柜、懒人角。坐谁打散了分，人少的公司有空位
func _desks(s: Shaper, firm: Dictionary, y: float, look: Dictionary) -> void:
	var at := []       # [位置, 第几列]
	var x0 := CX + 1.3
	var x1 := tx - 1.1
	var cols := clampi(floori((x1 - x0 + 1.15) / (SEATW * 3 + 1.15)), 1, 3)
	for side: float in [1.0, -1.0]:
		var z0 := -tz + 2.3
		var z1 := (tz - 5.4) if side > 0 else (CZ - 2.5)
		var rows := maxi(1, floori((z1 - z0) / 4.1) + 1)
		for r in rows:
			var z := z0 + (r * (z1 - z0) / (rows - 1) if rows > 1 else 0.0)
			for c in cols: at.append([Vector2(side * (x0 + (c + .5) * (x1 - x0) / cols), z), c, r])
			for c in cols - 1:      # 两列工位当中的柱子，包着毡，写着分区
				var x := side * (x0 + (c + 1) * (x1 - x0) / cols)
				if r % 2 == 1: continue
				s.solid_box(x - .27, 0, z - .27, x + .27, HT, z + .27, Shaper.PAINT, WHITE)
				s.box(x - .285, .1, z - .285, x + .285, 1.3, z + .285, Art.FELT, firm.color.lerp(Color("8d949a"), .5))
				s.box(x - .28, 0, z - .28, x + .28, .1, z + .28, Art.ALU, look.metal)
				for k: float in [-1.0, 1.0]: _label(room, "%s%d" % ["A" if side < 0 else "B", r + 1], Vector3(x, y + 1.75, z + k * .275), 0.0 if k > 0 else PI, .3, firm.color.darkened(.45), 26)
	# 腾哪几处：先靠楼芯那一列，两边、前后岔开；至少留 5 条工位（30 个座）
	var give := []
	var inner := at.filter(func(q): return q[1] == 0)
	inner.sort_custom(func(a, b): return hash([a[2] % 2, 0]) < hash([b[2] % 2, 0]) if a[2] % 2 != b[2] % 2 else (a[0].y < b[0].y if a[0].y != b[0].y else a[0].x < b[0].x))
	for q in inner: if give.size() < mini(5, at.size() - 5): give.append(q)
	var kinds := [[], [], []]     # 每种样子的工位有哪几条
	var seats := []
	var jobs := OfficeOrder.roles(firm.n) if city.travel else []
	job_sites.clear()
	_benches = []
	_blocks = []
	for i in at.size():
		var p: Vector2 = at[i][0]
		var spare := give.find(at[i])
		if spare >= 0:
			if spare < jobs.size():
				job_sites.append({role = jobs[spare], at = Vector3(p.x, y, p.y), kind = posmod(spare+storey,5)})
				_later.append(_job_nook.bind(jobs[spare], p, y))
			else: _later.append(_nooks.bind(posmod(spare + storey, 5), p, y, firm, look))
			_blocks.append(Rect2(p - Vector2(2.2, 1.45), Vector2(4.4, 2.9)))
			continue
		_benches.append(p)
		var mi := MeshInstance3D.new()
		mi.name = "工位%d" % i
		kinds[i % 3].append([mi, i])
		mi.position = Vector3(p.x, y, p.y)
		mi.visibility_range_end = 60
		room.add_child(mi)
		s.col(p.x - SEATW * 1.5, 0, p.y - .7, p.x + SEATW * 1.5, 1.1, p.y + .7)
		for q in 6:
			var k := -1.0 if q < 3 else 1.0
			var px := p.x + (q % 3 - 1) * SEATW
			s.col(px - .2, 0, p.y + k - .24, px + .2, .5, p.y + k + .24)
			seats.append({at = Vector3(px, 0, p.y + k * 1.55), look = Vector3(px, 1, p.y), seat = Vector3(px, SEAT, p.y + k)})
	# 工位的网格最费时，一帧搭一种，电梯到站时才不顿；屏幕等三种都搭好了再挂
	for k in 3: _later.append(func():
		var one := Shaper.quick(info.seed + k)
		var list := []
		Art.bench(one, k, SEATW, look, firm.color, list)
		var mesh := Art.dress(one.mesh())
		for e in kinds[k]:
			e[0].mesh = mesh
			for q: Dictionary in list:
				var show := q.duplicate()
				show.xf = Transform3D(Basis.IDENTITY, e[0].position) * show.xf
				show.seat = show.seat + e[0].position
				show.seed = fposmod(q.seed + e[1] * .618, 1.0)
				show.kind = posmod(q.kind + e[1], 6)
				_shows.append(show))
	# 每条先坐两个再往下排，免得都挤在一头
	var order := range(seats.size())
	order.sort_custom(func(a, b): return hash([info.seed, storey, a]) < hash([info.seed, storey, b]))
	for i in seats.size():
		var q: Dictionary = seats[order[i]]
		if i < Folk.DESKS - 2: spots["位%d" % (i + 2)] = q
		else: _rest(Vector3(q.seat.x, 0, q.seat.z), q.look, q.at, "坐到空工位上")

# 只替换原本留给休闲/储物的几处，并不堵电梯或抽掉工位。
func _job_nook(role: String, p: Vector2, y: float) -> void:
	if not room or not city.travel: return
	if OS.has_environment("DREAM_OFFICE_BEFORE") and OS.has_environment("DREAM_TEST"):
		var firm := Folk.firm(info, storey)
		var look: Dictionary = Art.LOOKS[posmod(hash([info.seed, storey, "装修"]), Art.LOOKS.size())]
		for q in job_sites:
			if q.role == role: _nooks(q.kind,p,y,firm,look)
		return
	var u = load("res://脚本/楼宇岗位.gd").new()
	room.add_child(u)
	u.set_up(role,self,Vector3(p.x,y,p.y))
	Daylight.indoors(u)
	office_jobs.append(u)

# 角落各是一张网格，晚几帧搭；坐下的地方、起身站哪也在这儿定
func _nooks(kind: int, p: Vector2, y: float, firm: Dictionary, look: Dictionary) -> void:
	var s := Shaper.quick(info.seed + kind)
	var list := []
	var words := "坐一会儿"
	s.at(p.x, y, p.y)
	match kind:
		0: Art.lounge(s, look, firm.color, list)
		1:
			Art.booths(s, look, firm.color, _shows, list)
			words = "进电话亭坐下"
		2: Art.huddle(s, look, firm.color, HT)
		3: Art.nook(s, look, firm.color, list)
		4: Art.lockers(s, look, firm.color)
	s.pop()
	var mi := Art.build(s, "角落%d" % kind)
	mi.visibility_range_end = 80
	Daylight.indoors(mi)
	room.add_child(mi)
	_soft(s.solids, mi, y)
	var g = Grid.new()
	g.open(Rect2(p - Vector2(3, 2.4), Vector2(6, 4.8)), .1)
	_fill(g, s.solids, y)
	for q in list:
		var a: Vector3 = q[0] + Vector3(p.x, y, p.y)
		var to: Vector3 = q[1] + Vector3(p.x, y, p.y)
		var d := (to - a) * Vector3(1, 0, 1)
		var out: Vector2 = g.near(Folk.flat(a + d.normalized() * (-1.0 if kind == 1 else .8)))
		live.seat_at(room, a, to, Vector3(out.x, y, out.y), words)

# 左后角的经理室
func _office(s: Shaper, firm: Dictionary, look: Dictionary) -> void:
	var x1 := -CX - .4
	var x0 := maxf(-tx + .15, x1 - 7.0)
	var z0 := CZ + .2
	if x0 + tx > 3.4: _talks(s, -tx + .15, x0, z0, firm, look)
	else: x0 = -tx + .15
	_glass_wall(s, Vector2(x0, z0), Vector2(-5.4, z0))
	_glass_wall(s, Vector2(-4.2, z0), Vector2(x1, z0))
	s.box(-5.4, 2.2, z0 - .03, -4.2, HT, z0 + .03, Art.ALU, INK)
	_door_frame(s, -5.4, -4.2, z0)
	s.wall_z(z0 - .03, tz, x1, .12, 0, HT, [], Shaper.PAINT, WHITE, {nx = [Art.SLAT, look.oak]})
	var x := (x0 + x1) / 2 - .6
	var z := tz - 1.9
	var dark: Color = look.oak.darkened(.3)
	s.box(x - 1.7, .003, z - 1.65, x + 1.7, .016, z + 1.35, Shaper.RUG, Color("a59a86"))
	s.solid_box(x - .95, .7, z - .42, x + .95, .75, z + .42, Shaper.VENEER, dark)
	s.box(x - .9, .12, z - .36, x + .9, .7, z - .33, Shaper.VENEER, dark.lightened(.08))
	for k: float in [-1.0, 1.0]: s.box(x + k * .88 - .03, 0, z - .38, x + k * .88 + .03, .7, z + .38, Art.BRASS, Color("b98f56"))
	s.col(x - .95, 0, z - .42, x + .95, .7, z + .42)
	Art.monitor(s, Vector3(x - .3, .75, z - .1), 0, _shows, 2, Vector3(x, 0, z + .85), .66)
	Art.mug(s, Vector3(x + .5, .75, z), firm.color)
	Art.papers(s, Vector3(x + .7, .75, z - .15), 2, firm.color)
	Art.sprig(s, Vector3(x - .8, .75, z - .2), .11)
	Art.chair(s, x, z + .85, 0, Color("3a2a22"))
	for k: float in [-.6, .6]: Art.chair(s, x + k, z - 1.0, PI, Color("6a5a48"))
	spots["位1"] = {at = Vector3(x + 1.35, 0, z + .5), look = Vector3(x, 1, z - 3), seat = Vector3(x, SEAT, z + .85)}
	# 书柜、奖牌，隔板底下藏着灯
	s.solid_box(x1 - .42, 0, z0 + 1.2, x1 - .08, .5, z0 + 3.2, Shaper.VENEER, dark)
	s.col(x1 - .42, 0, z0 + 1.2, x1 - .08, 2.1, z0 + 3.2)
	for i in 4: s.box(x1 - .42, .68 + i * .48 - .18, z0 + 1.2, x1 - .08, .71 + i * .48 - .18, z0 + 3.2, Shaper.VENEER, dark)
	for e: float in [1.2, 2.2, 3.17]: s.box(x1 - .42, .5, z0 + e, x1 - .08, 1.97, z0 + e + .03, Shaper.VENEER, dark)
	for i in 3:
		Parts.lit(s, x1 - .4, .97 + i * .48, z0 + 1.24, x1 - .38, .978 + i * .48, z0 + 3.16, Color("ffe0b0"), 1.2)
		for e in 2:
			if (i + e) % 3 == 2:
				s.lathe(Vector3(x1 - .25, .53 + i * .48, z0 + 1.7 + e), [[.07, 0], [.03, .04], [.03, .12], [.09, .26], [.085, .27]], 16, Art.BRASS, Color("c9a04e"))
				continue
			for j in 8: s.box(x1 - .4, .53 + i * .48, z0 + 1.26 + e + j * .1, x1 - .16, .53 + i * .48 + s.rnd(.24, .36), z0 + 1.34 + e + j * .1, Shaper.PLAIN, s.vary([firm.color, Color("8a3b30"), Color("d9c6a8"), Color("35506e")][(i + j * 3) % 4], .15))
	Art.plant(s, Vector3(x1 - .5, 0, tz - .6), 1.8, 0)

# 经理室隔壁的洽谈室：圆桌、四把椅子、靠墙一排文件柜
func _talks(s: Shaper, x0: float, x1: float, z0: float, firm: Dictionary, look: Dictionary) -> void:
	s.wall_z(z0 - .03, tz, x1, .12, 0, HT, [], Art.FELT, firm.color.lerp(Color("8d949a"), .5))
	_glass_wall(s, Vector2(x0, z0), Vector2(x1 - 1.6, z0))
	_glass_wall(s, Vector2(x1 - .4, z0), Vector2(x1, z0))
	s.box(x1 - 1.6, 2.2, z0 - .03, x1 - .4, HT, z0 + .03, Art.ALU, INK)
	_door_frame(s, x1 - 1.6, x1 - .4, z0)
	var c := Vector3((x0 + x1) / 2 - .1, 0, (z0 + tz) / 2 + .3)
	s.tube(c + Vector3.UP * .004, c + Vector3.UP * .016, 1.6, 1.6, 36, Shaper.RUG, Color("b0a48e"), true)
	s.lathe(c, [[.32, 0], [.32, .025], [.045, .05], [.045, .7], [.6, .705], [.62, .74], [.001, .745]], 32, Shaper.VENEER, look.oak)
	s.col(c.x - .5, 0, c.z - .5, c.x + .5, .74, c.z + .5)
	Art.sprig(s, c + Vector3.UP * .745, .1)
	Art.papers(s, c + Vector3(.3, .745, .1), 1, firm.color)
	Art.pendant(s, c + Vector3.UP * 1.9, HT, .24, look.oak)
	for i in 4:
		var d := Vector3.FORWARD.rotated(Vector3.UP, PI / 4 + i * PI / 2)
		Art.chair(s, c.x + d.x * 1.0, c.z + d.z * 1.0, atan2(d.x, d.z), firm.color.darkened(.15))
		var side := Vector3(-d.z, 0, d.x) * .72
		spots["谈%d" % i] = {at = c + d * 1.15 + side, look = c, seat = c + d * 1.0 + Vector3.UP * SEAT}
	for i in floori((tz - z0 - 1.6) / .52):
		var z := tz - .8 - i * .52
		_cabinet(s, Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(x1 - .07, 0, z - .25)))
	Art.plant(s, Vector3(x0 + .5, 0, z0 + .6), 1.5, 1)

# 三屉文件柜，背在 z=0，抽屉朝 +Z
func _cabinet(s: Shaper, at: Transform3D) -> void:
	s.push(at)
	s.solid_box(-.25, 0, 0, .25, 1.3, .43, Shaper.PAINT, Color("a9aeb0"))
	for j in 3:
		s.box(-.235, .05 + j * .415, .43, .235, .445 + j * .415, .442, Shaper.PAINT, Color("c3c7c8"))
		s.box(-.08, .33 + j * .415, .442, .08, .35 + j * .415, .462, Shaper.CHROME, STEEL)
		s.box(-.06, .37 + j * .415, .442, .06, .41 + j * .415, .445, Shaper.PLAIN, WHITE)
	s.pop()

# 楼芯背后的茶水间：台子、水池、咖啡机、饮水机、冰箱、两张小桌
func _pantry(s: Shaper, firm: Dictionary, look: Dictionary) -> void:
	var z := CZ + .04
	var front: Color = look.oak
	s.box(-CX + .9, .89, z, CX, 1.5, z + .012, Shaper.WALL_TILE, Color("e6e8e4"))
	s.box(-CX + .9, 0, z, CX, .1, z + .5, Art.ALU, INK)
	s.box(-CX + .9, .1, z, CX, .85, z + .53, Shaper.PAINT, WHITE)
	s.col(-CX + .9, 0, z, CX, .85, z + .55)
	s.box(-CX + .88, .85, z, CX + .02, .89, z + .58, Art.MARBLE, Color("3f4144"))
	var n := 5
	var span := (CX * 2 - .9) / n
	for i in n:
		var a := -CX + .9 + i * span
		s.box(a + .006, .11, z + .53, a + span - .006, .84, z + .55, Shaper.VENEER, front)
		s.box(a + .06, .79, z + .55, a + span - .06, .802, z + .572, Art.ALU, INK)
		s.box(a + .006, 1.62, z + .33, a + span - .006, 2.3, z + .35, Shaper.PAINT, firm.color.lerp(WHITE, .55) if i % 2 == 0 else WHITE)
	s.box(-CX + .9, 1.6, z, CX, 2.32, z + .33, Shaper.PAINT, WHITE)
	Parts.lit(s, -CX + .95, 1.585, z + .06, CX - .05, 1.598, z + .1, Color("ffe6bd"), 1.6)
	# 水池、龙头
	s.box(-.1 - .75, .885, z + .12, -.1 - .3, .893, z + .47, Shaper.CHROME, STEEL)
	s.box(-.1 - .72, .888, z + .15, -.1 - .33, .8945, z + .44, Shaper.PLAIN, Color("5a6064"))
	s.path([Vector3(-.62, .89, z + .08), Vector3(-.62, 1.16, z + .08), Vector3(-.62, 1.2, z + .14), Vector3(-.62, 1.18, z + .26), Vector3(-.62, 1.13, z + .27)], .011, 8, Shaper.CHROME, STEEL)
	# 咖啡机：机头、蒸汽棒、豆仓、出水盘
	var m := CX - .42
	Shapes.soft_box(s, m - .2, .89, z + .06, m + .2, 1.3, z + .3, .015, Shaper.GLOSS, INK)
	Shapes.soft_box(s, m - .2, 1.14, z + .3, m + .2, 1.3, z + .5, .015, Shaper.SATIN_STEEL, STEEL)
	s.box(m - .19, .89, z + .3, m + .19, .93, z + .52, Shaper.SATIN_STEEL, STEEL)
	for i in 7: s.box(m - .17 + i * .052, .93, z + .32, m - .14 + i * .052, .934, z + .5, Shaper.PLAIN, INK)
	s.tube(Vector3(m, 1.14, z + .42), Vector3(m, 1.08, z + .42), .03, .02, 10, Shaper.CHROME, STEEL, true)
	s.lathe(Vector3(m - .08, 1.3, z + .18), [[.06, 0], [.085, .13], [.001, .135]], 14, Shaper.GLOSS, Color("4a2f20"))
	Parts.lit(s, m + .06, 1.2, z + .5, m + .15, 1.25, z + .502, Color("9fd8ff"), 1.0)
	Art.mug(s, Vector3(m, .934, z + .42), WHITE)
	Shapes.soft_box(s, CX - 1.5, .9, z + .08, CX - .95, 1.18, z + .45, .012, Shaper.GLOSS, Color("d8d8d4"))   # 微波炉
	s.box(CX - 1.47, .93, z + .45, CX - 1.12, 1.15, z + .455, Shaper.GLOSS, INK)
	Parts.lit(s, CX - 1.07, 1.1, z + .45, CX - .98, 1.13, z + .453, Color("7fe0a0"), 1.0)
	for i in 5: Art.mug(s, Vector3(.35 + i * .115, .89, z + .2), [firm.color, WHITE, Color("e8c04a"), Color("b8322a"), WHITE][i])
	s.lathe(Vector3(-1.35, .89, z + .28), [[.06, 0], [.15, .06], [.155, .07]], 18, Shaper.VENEER, front)                # 果盘
	for i in 6: s.ell(Vector3(-1.35 + cos(i * 1.05) * .07, .975, z + .28 + sin(i * 1.05) * .07), Vector3.ONE * .042, 10, 7, Shaper.GLOSS, [Color("c8402f"), Color("e0902c"), Color("8fae3c")][i % 3])
	# 饮水机
	Shapes.soft_box(s, -CX + .32, 0, z, -CX + .68, 1.0, z + .36, .02, Shaper.GLOSS, WHITE)
	s.col(-CX + .32, 0, z, -CX + .68, 1.0, z + .36)
	s.lathe(Vector3(-CX + .5, 1.0, z + .18), [[.05, 0], [.13, .05], [.135, .2], [.125, .22], [.135, .24], [.13, .38], [.001, .41]], 18, Shaper.GLOSS, Color("8fc0dc"))
	s.box(-CX + .38, .62, z + .36, -CX + .62, .88, z + .364, Shaper.PLAIN, Color("565c60"))
	for k: float in [-1.0, 1.0]: s.box(-CX + .5 + k * .06 - .02, .8, z + .36, -CX + .5 + k * .06 + .02, .84, z + .41, Shaper.GLOSS, Color("b8322a") if k < 0 else Color("2d6fb0"))
	spots["水"] = {at = Vector3(-CX + .5, 0, z + .85), look = Vector3(-CX + .5, .8, z + .2)}
	spots["咖啡"] = {at = Vector3(CX - .42, 0, z + 1.0), look = Vector3(CX - .42, 1, z + .2)}
	var e := 0
	for x: float in [-1.75, 1.75]:
		var c := Vector3(x, 0, minf(z + 2.75, tz - 1.35))
		s.lathe(c, [[.26, 0], [.26, .02], [.035, .04], [.035, .71], [.48, .715], [.5, .74], [.001, .75]], 28, Shaper.VENEER, look.top)
		s.col(x - .42, 0, c.z - .42, x + .42, .75, c.z + .42)
		Art.pendant(s, c + Vector3.UP * 1.9, HT, .22, firm.color.lerp(INK, .3))
		for k: float in [-1.0, 1.0]:
			_cafe_chair(s, x + k * .78, c.z, k * PI / 2, firm.color.lerp(look.oak, .35))
			spots["餐%d" % e] = {at = Vector3(x + k * .78, 0, c.z - .75), look = Vector3(x, 1, c.z), seat = Vector3(x + k * .78, SEAT, c.z)}
			e += 1

# 茶水间的四脚椅：弯板座靠，坐高跟办公椅一样
func _cafe_chair(s: Shaper, x: float, z: float, yaw: float, c: Color) -> void:
	s.at(x, 0, z, yaw)
	Shapes.soft_box(s, -.21, .47, -.21, .21, .5, .2, .012, Shaper.VENEER, c)
	for i in 6:
		var a := (i / 6.0 - .5)
		var b := ((i + 1) / 6.0 - .5)
		s.hexa([Vector3(a * .42, .64, .25 - a * a * .3), Vector3(b * .42, .64, .25 - b * b * .3), Vector3(b * .42, .64, .268 - b * b * .3), Vector3(a * .42, .64, .268 - a * a * .3),
			Vector3(a * .4, .9, .28 - a * a * .3), Vector3(b * .4, .9, .28 - b * b * .3), Vector3(b * .4, .9, .298 - b * b * .3), Vector3(a * .4, .9, .298 - a * a * .3)], Shaper.VENEER, c)
	for k: float in [-1.0, 1.0]:
		s.path([Vector3(k * .22, 0, .24), Vector3(k * .18, .48, .18), Vector3(k * .16, .88, .275)], .011, 6, Art.ALU, INK)
		s.tube(Vector3(k * .22, 0, -.22), Vector3(k * .18, .47, -.17), .011, .011, 6, Art.ALU, INK)
	s.col(-.2, 0, -.2, .2, .5, .28)
	s.pop()

# 右后角：打印机、文件柜、沙发和绿植
func _corner(s: Shaper, c: float, look: Dictionary) -> void:
	# 落地复印机：纸盒、面板、翻盖，出纸口朝过道
	s.col(CX + .05, 0, 3.4, CX + .75, 1.0, 4.1)
	Shapes.soft_box(s, CX + .05, .04, 3.4, CX + .7, .66, 4.1, .015, Shaper.GLOSS, Color("e2e2de"))
	for i in 3: s.box(CX + .7, .08 + i * .19, 3.44, CX + .712, .25 + i * .19, 4.06, Shaper.GLOSS, Color("d0d1ce"))
	for i in 3: s.box(CX + .712, .2 + i * .19, 3.65, CX + .72, .225 + i * .19, 3.85, Shaper.PLAIN, INK)
	s.box(CX + .05, .66, 3.4, CX + .4, .92, 4.1, Shaper.GLOSS, Color("e2e2de"))
	s.box(CX + .4, .66, 3.4, CX + .7, .7, 4.1, Shaper.GLOSS, INK)
	Shapes.soft_box(s, CX + .05, .92, 3.4, CX + .72, 1.0, 4.1, .012, Shaper.GLOSS, Color("e2e2de"))
	Shapes.soft_box(s, CX + .08, 1.0, 3.43, CX + .66, 1.1, 4.07, .012, Shaper.GLOSS, Color("3c4248"))
	s.push(Transform3D(Basis(Vector3.BACK, -.5), Vector3(CX + .74, 1.0, 3.55)))
	s.box(-.02, -.01, -.13, .12, .012, .13, Shaper.GLOSS, INK)
	Parts.lit(s, 0, .012, -.11, .1, .014, .11, Color("7fb8e0"), 1.0)
	s.pop()
	for i in 6: s.box(CX + .42, .7 + i * .002, 3.65, CX + .69, .702 + i * .002, 3.85, Shaper.PLAIN, WHITE)
	printer = Vector3(CX + 1.35, 0, 3.75)
	spots["打印"] = {at = printer, look = Vector3(CX + .3, 1, 3.75)}
	for i in 4: _cabinet(s, Transform3D(Basis(Vector3.UP, PI), Vector3(CX + .75 + i * .52, 0, tz - .3)))
	Art.sprig(s, Vector3(CX + 1.0, 1.3, tz - .5), .14)
	Art.papers(s, Vector3(CX + 1.8, 1.3, tz - .5), 3, Color("35506e"))
	s.box(tx - 2.9, .003, tz - 2.6, tx - .4, .016, tz - .3, Shaper.RUG, Color("a8a08e"))
	s.at(tx - 1.6, 0, tz - .75, PI)
	Art.sofa(s, 1.9, Color("5f6f64"))
	s.pop()
	for k: float in [-.45, .45]: _rest(Vector3(tx - 1.6 + k, 0, tz - .82), Vector3(tx - 1.6 + k, 0, 0), Vector3(tx - 1.6 + k * 2.6, 0, tz - 1.6))
	s.solid_box(tx - 2.1, .34, tz - 2.2, tx - 1.1, .38, tz - 1.6, Shaper.VENEER, look.oak)
	for x: float in [-2.05, -1.15]: for z: float in [-2.15, -1.65]: s.tube(Vector3(tx + x, 0, tz + z), Vector3(tx + x, .34, tz + z), .014, .018, 6, Art.ALU, INK)
	Art.papers(s, Vector3(tx - 1.7, .38, tz - 1.9), 2, Color("8a3b30"))
	Art.floor_lamp(s, Vector3(tx - 2.85, 0, tz - .6))
	Art.plant(s, Vector3(tx - .5, 0, tz - 2.4), 1.9, 0)
	Art.plant(s, Vector3(-tx + .5, 0, -tz + .5), 1.8, 0)
	Art.plant(s, Vector3(tx - .5, 0, -tz + .5), 1.6, 1)
	Art.plant(s, Vector3(-tx + .5, 0, CZ - .4), 1.2, 2)
	spots["窗边"] = {at = Vector3(c, 0, tz - 2.9), look = Vector3(tx + 5, 1, tz - 2.9)}
