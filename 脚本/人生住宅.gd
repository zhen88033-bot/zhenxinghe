extends Node3D
## 出生的家：城里已有的某栋楼里的一户（在哪栋、几层由 落户.gd 随机挑，楼体由 住宅楼.gd 打开）。
## 平面图以客厅窗户那面墙的里皮正中为原点，z 往大走到入户门。客厅占一个开间，左边是卧室，右边是厨房、卫生间，
## 挣得多的家开间多：孩子有自己的屋，再多一间书房或餐厅。摆什么跟着爸妈的职业、收入、性子和家庭类型走。
const Story := preload("res://脚本/人生档案.gd")
const Place := preload("res://脚本/落户.gd")
const Block := preload("res://脚本/住宅楼.gd")
const TRAITS := ["爱花草","好客","爱读书","爱整洁"]
const COLORS := {"进城务工":"b17752","单亲":"bd8382","下岗再就业":"77918a","留守":"af5141","工薪双职工":"547c95","个体户":"bc7136","体制内":"537568","专业技术":"52618b","老板":"825568"}
const CREAM := Color("f9edd7")
const INK := Color("323942")
const BRASS := Color("d5ab64")
const HT := 2.62        # 屋里净高
const ZB := 3.4         # 卧室多深，后面是过道
const UP := 2.87        # 别墅二楼的地面

const Shapes := preload("res://工具/家居造型.gd")
const Switch := preload("res://脚本/家用开关.gd")
var controls := {}
var changes := {}
var age := 0.0
var styles := {}
var light := preload("res://脚本/室内光.gd").new()
var decor := preload("res://脚本/住家陈设.gd").new()
var lamps: Array[OmniLight3D] = []
var family_tv := false
var sleeping := false
var meal: Node3D
var flame: Node3D
var info: Dictionary    # describe() 给的，拿来比对是不是同一户
var plan: Dictionary    # 再加上量出来的尺寸
var entry := Marker3D.new()
var bed := Marker3D.new()
var crib := Marker3D.new()     # 躺在摇篮里时头在这儿
var rug := Marker3D.new()      # 客厅地毯
var desk := Marker3D.new()     # 写作业的书桌摆这儿
var outside: Marker3D          # 单元门、院门外头
var block: Node3D
var lift: Lift
var art := Shaper.quick()
var wood: Color
var fabric: Color
var wall: Color
var _city: City
var _opened := {}
var _baby_things: Node3D
var covers: Array[MeshInstance3D] = []   # 床上两边鼓起来的被子，有人睡才显出来
var clock_day: DayNight
var _hands: Array[MeshInstance3D] = []
var _minute := -1
var tv_glow: MeshInstance3D    # 有人看电视时亮着的屏幕
var spots := {}                # 家人用得着的地方：名字 -> {at 站哪, look 看哪, seat 坐在哪（没有就是站着）}，见 家人.gd
var nooks := []                # 床底、桌底这些只有小娃娃钻得进去的地方
var grid: AStarGrid2D          # 屋里能走的格子，照着家具和墙的碰撞铺
const CELL := 0.1

## 一户人家的底细。st.home 是落户记录
static func describe(st: Dictionary, city: City) -> Dictionary:
	var kind := Story.family_of(st)
	return {"kind":kind, "home":st.home.duplicate(), "address":Place.address(city, st.home), "pay":Place.pay_of(st), "traits":Place.traits_of(st),
		"jobs":[st.fjob, st.mjob], "level":st.wealth, "color":Color(COLORS[kind]), "seed":st.seed}

func contains(p: Vector3) -> bool:
	var q := to_local(p)
	return q.x > plan.x0 and q.x < plan.x1 and q.z > 0 and q.z < plan.d and q.y > -0.3 and q.y < (5.6 if villa() else 2.6)

## 人在这栋楼里（包括楼道、电梯）
func indoors(p: Vector3) -> bool:
	var q := block.to_local(p)
	var s: Vector2 = block.span()
	return q.x > s.x and q.x < s.y and q.z > -0.2 and q.z < block.deep + 0.2 and q.y > -1 and q.y < block.tall

func villa() -> bool: return plan.home.kind == "别墅"

## shared：已经打开的单元（见 楼里.gd），只在里面装修一户，楼体不归这一户管
func build(data: Dictionary, city: City, shared: Node3D = null) -> void:
	var started := Time.get_ticks_usec()
	info = data
	plan = data.duplicate(true)
	_city = city
	name = "出生的家"
	var home: Dictionary = plan.home
	if shared:
		block = shared
		_furnish(shared.get_parent().transform, 0.0)
		add_to_group("住家")
		return
	var at := city.box_at(Vector2(home.x, home.z))
	var b: PackedFloat32Array = city.boxes[at[0]]
	var i: int = at[1]
	var box := [b[i + 2], b[i + 3], b[i + 6]]
	var yaw := b[i + 4]
	block = Block.new()
	# 先按默认的外墙参数量出门前那块地，清掉挡路的树；再拿真正的外墙参数量窗子
	block.measure(plan, box, Color(0, 2.9, 0.4, 0.45))
	var ground := Transform3D(Basis(Vector3.UP, yaw), Vector3(home.x, 0, home.z)) * Transform3D(Basis(Vector3.UP, 0.0 if block.e > 0 else PI), Vector3(block.xc, 0, -block.e * block.deep / 2))
	var front := ground.translated_local(Vector3(0, 0, block.deep + 0.2))
	_opened = city.open_building(Vector2(home.x, home.z), front, Vector2(2.5, 5.0) if block.flats() else Vector2(block.cw * 2.6, 7.0))
	block.measure(plan, box, _opened.data)
	_furnish(ground, Place.GROUND)
	block.build(_opened, (home.floor - 1) * block.fh)
	add_child(block)
	lift = block.lift
	outside = block.gate
	set_meta('build_us', Time.get_ticks_usec() - started)

func _furnish(ground: Transform3D, up: float) -> void:
	var home: Dictionary = plan.home
	var level: float = up + (home.floor - 1) * block.fh
	transform = ground.translated_local(Vector3(0, level, 0))
	var left := floori(home.bays / 2.0)
	var right: int = home.bays - 1 - left
	var ends: Vector2 = block.span()
	plan.left = left
	plan.right = right
	plan.x0 = maxf(-(left + 0.5) * block.cw + 0.06, ends.x + 0.2)
	plan.x1 = minf((right + 0.5) * block.cw - 0.06, ends.y - 0.2)
	plan.d = {"板楼":6.5, "高层":7.0}.get(home.kind, block.deep)
	plan.w = plan.x1 - plan.x0
	plan.area = roundi(plan.w * plan.d * (1.8 if villa() else 1.0))
	wood = [Color("996847"), Color("b58355"), Color("674033")][plan.level]
	fabric = plan.color.lerp([Color("759e76"), Color("ce753f"), Color("506697"), Color("a1a9ad")][plan.traits[0]], .32)
	wall = CREAM.lerp(plan.color, .12)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(plan.seed) * 113 + plan.level
	for key in ["沙发", "床", "柜子", "灯", "窗帘", "地板", "墙面"]:
		styles[key] = rng.randi_range(0, 2)
	wood = wood.lerp([Color("764430"), Color("c29160"), Color("623b34")][styles["柜子"]], .38)
	fabric = fabric.lerp([Color("498e83"), Color("af6550"), Color("5f7299")][styles["沙发"]], .48)
	wall = [wall, Color("f5e0c9"), Color("dbe6dc")][styles["墙面"]]
	add_child(light)
	add_child(decor)
	decor.setup(self)
	_rooms()
	_fit_controls()
	light.room(AABB(Vector3(plan.x0 - .06, -.1, -.12), Vector3(plan.w + .12, HT + .16, plan.d + .14)), Vector3(0, 1.4, 2.6), .40, .30, .45,
		func() -> bool: return lamps.is_empty() or lamps[0].visible)
	if villa(): light.room(AABB(Vector3(plan.x0 - .06, UP - .1, -.12), Vector3(plan.w + .12, 2.9, plan.d + .14)), Vector3(0, UP + 1.4, 2.6), .40, .30, .45,
		func() -> bool: return lamps.is_empty() or lamps[0].visible)
	for child in get_children():
		if child != block: light.indoors(child)
	decor.child_entered_tree.connect(light.indoors)
	light._update()

## 搬走：把那栋楼原样放回去
func close() -> void:
	if _city and not _opened.is_empty(): _city.close_building(_opened)
	_opened = {}

## 小时候才有摇篮，大了收起来，那块地方摆书桌
func grow(years: float) -> void:
	age = years
	_baby_things.visible = years < 3
	decor.grow(years)

# ───────── 墙、门、窗 ─────────
func _light(x: float, z: float, c: Color, y := HT, reach := 5.4) -> void:
	var style: int = styles["灯"]
	var sides := [24, 8, 4]
	art.tube(Vector3(x, y - .055, z), Vector3(x, y, z), .29, .24, sides[style], Shaper.METAL, BRASS if style else wood, true)
	art.tube(Vector3(x, y - .10, z), Vector3(x, y - .055, z), .19, .25, sides[style], Shaper.GLOSS, c, true)
	var lamp := OmniLight3D.new()
	lamps.append(lamp)
	lamp.position = Vector3(x, y - (.35 if plan.kind != "老板" else .6), z)
	lamp.light_color = c
	lamp.omni_range = reach
	lamp.light_energy = .95
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 35
	lamp.shadow_enabled = reach > 4.2      # 大屋子的灯带影子，过道、小间的不带
	lamp.shadow_bias = .12
	lamp.shadow_normal_bias = 2.5
	lamp.shadow_blur = 1.6
	lamp.distance_fade_shadow = 9
	lamp.add_to_group("自管灯")
	add_child(lamp)
	light.lamp(lamp, .45)
	# 亮着的罩子跟着灯一起灭
	var shade := Shaper.quick()
	Shapes.glow_dome(shade, Vector3(0, y - .055 - lamp.position.y, 0), .262, .085, sides[style], 1.5, c)
	var glow := shade.build("灯罩")
	glow.visibility_range_end = 40
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp.add_child(glow)

func _door(title: String, at: Vector3, yaw: float, w: float, h: float, angle: float, metal := false) -> Door:
	var leaf := Shaper.quick()
	if metal:
		leaf.box(0, 0, -.03, w, h, .03, Shaper.METAL, wood.darkened(.35))
		for s in [-1, 1]:
			for q in [[.12, .9], [1.05, 1.92]]:
				leaf.box(.13, q[0], minf(.03 * s, .042 * s), w - .13, q[1], maxf(.03 * s, .042 * s), Shaper.GLOSS, wood.darkened(.2))
			leaf.box(w - .14, .98, minf(.03 * s, .09 * s), w - .07, 1.14, maxf(.03 * s, .09 * s), Shaper.CHROME, BRASS)
	else: Shapes.stamp(leaf, "门扇%s" % [[w, h, _joinery()]], Shapes.panel_door.bind(w, h, _joinery()))
	for side in [-1, 1]:
		var handle := Vector3(w - .075, 1.04, .075 * side)
		leaf.tube(handle, handle - Vector3.RIGHT * .12, .011, .010, 8, Shaper.CHROME, BRASS.lightened(.2), true)
		leaf.box(w - .1, .93, minf(.018 * side, .034 * side), w - .05, 1.13, maxf(.018 * side, .034 * side), Shaper.CHROME, BRASS.lightened(.2))
		leaf.tube(handle, Vector3(w - .075, 1.04, 0), .013, .013, 8, Shaper.CHROME, BRASS.lightened(.2))
	var door := leaf.build_door(title, w, h, angle)
	door.position = at
	door.rotation.y = yaw
	add_child(door)
	return door

# 客厅所在是第 0 个开间，左边是负的
func _bay_x(k: int) -> Vector2:
	return Vector2(maxf((k - .5) * block.cw + .06, plan.x0), minf((k + .5) * block.cw - .06, plan.x1))

func _window(k: int, floor_index: int, front: bool) -> Array:
	var q: Array = block.window(k, floor_index)
	q[0] = maxf(q[0], plan.x0 + .06)
	q[1] = minf(q[1], plan.x1 - .06)
	if villa() or plan.home.kind == "平房": q[3] = minf(q[3], block.tall * .66 - .2)
	if front: block.holes_front.append(q)
	else: block.holes_back.append(q)
	return q

func _glaze(q: Array, z: float, base: float, side: int) -> void:
	var c := Color("e4e6e4") if plan.level else wood
	var y0: float = q[2] - base
	var y1: float = q[3] - base
	var n := 4 if q[1] - q[0] > 2.6 else 3
	for x: float in [q[0], q[1] - .05]: art.box(x, y0, z - .04, x + .05, y1, z + .04, Shaper.METAL, c)
	for y: float in [y0, y1 - .05]: art.box(q[0], y, z - .04, q[1], y + .05, z + .04, Shaper.METAL, c)
	for i in range(1, n):
		var x := lerpf(q[0], q[1], float(i) / n)
		art.box(x - .022, y0, z - .03, x + .022, y1, z + .03, Shaper.METAL, c)
	art.glass(Vector3(q[0], y0, z), Vector3(q[1], y0, z), Vector3(q[1], y1, z), Vector3(q[0], y1, z), Vector3(0, 0, side))
	art.glass(Vector3(q[0], y0, z), Vector3(q[1], y0, z), Vector3(q[1], y1, z), Vector3(q[0], y1, z), Vector3(0, 0, -side))
	art.col(q[0], y0, z - .05, q[1], y1, z + .05)
	# 里面的窗台板和窗帘，side 是朝屋里的方向
	var zi := z + side * .09
	art.box(q[0] - .05, y0 - .04, minf(zi, zi + side * .12), q[1] + .05, y0, maxf(zi, zi + side * .12), Shaper.QUARTZ if plan.level else Shaper.WOOD, CREAM)
	var zc := z + side * .2
	light.window(Vector3((q[0] + q[1]) / 2, (y0 + y1) / 2 + .2, z + side * .16), Vector3(0, -.28, side), 5.2, 1.5 * clampf((q[1] - q[0]) / 2.2, .6, 1.3))
	art.box(q[0] - .078, y1, zc - .047, q[1] + .078, y1 + .09, zc + .047, Shaper.WOOD, wood)
	if side == 1 and y0 < 2 and q[0] < 0 and q[1] > 0:
		_curtains(q[0], q[1], y0, y1, zc)
		return
	for s in 2:
		var a: float = q[0] - .04 if s == 0 else q[1] - .3
		Shapes.drape(art, a, a + .34, maxf(y0 - .35, .06), y1 + .08, zc, 5, .034, fabric.lightened(.14))
	art.tube(Vector3(q[0] - .1, y1 + .1, zc), Vector3(q[1] + .1, y1 + .1, zc), .013, .013, 8, Shaper.METAL, BRASS)

func _part_z(z0: float, z1: float, x: float, openings: Array, y0 := 0.0, y1 := HT, skin := Shaper.PAINT) -> void:
	art.wall_z(z0, z1, x, .12, y0, y1, openings, skin, wall)
	art.push(Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(x, 0, 0)))
	_trim(z0, z1, openings, y0, skin)
	art.pop()

func _part_x(x0: float, x1: float, z: float, openings: Array, y0 := 0.0, y1 := HT, skin := Shaper.PAINT) -> void:
	art.wall_x(x0, x1, z, .12, y0, y1, openings, skin, wall)
	art.push(Transform3D(Basis.IDENTITY, Vector3(0, 0, z)))
	_trim(x0, x1, openings, y0, skin)
	art.pop()

# 隔墙上的门套和两面的踢脚线；墙沿局部的 x 走，墙中线在 z=0
func _trim(a: float, b: float, openings: Array, y0: float, skin: int) -> void:
	if y0 != 0: return
	var at := a + .06
	for q in openings + [[b - .06, b, 0, 0]]:
		if skin != Shaper.WALL_TILE and q[0] - .06 > at:
			for k: float in [-1, 1]: art.box(at, 0, minf(.06 * k, .072 * k), q[0] - .06, .08, maxf(.06 * k, .072 * k), Shaper.VENEER, _joinery())
		if q[2] == 0 and q[3] > 1: Shapes.casing(art, q[0], q[1], q[3], 0, .12, _joinery())
		at = q[1] + .06

# 门、门套、踢脚线一个颜色：手头宽裕的刷白，别的家是木色
func _joinery() -> Color:
	return Color("ece7dc") if plan.level == 2 else wood.lightened(.1)

func _rooms() -> void:
	var x0: float = plan.x0
	var x1: float = plan.x1
	var d: float = plan.d
	var base: float = Place.GROUND + (plan.home.floor - 1) * block.fh   # 这层地面在楼里多高
	var h: float = block.h
	var ground: bool = not block.flats()
	art.solid_box(x0 - .06, -.16, -.02, x1 + .06, 0, d + (.0 if block.flats() else .02), Shaper.FLOOR_TILE if styles["地板"] == 1 else Shaper.BOARD, Color("d8cfbe") if styles["地板"] == 1 else wood.lerp([Color("b98a5c"), CREAM, Color("8f6240")][styles["地板"]], .55).lightened(.05 * plan.level))
	if not villa(): art.solid_box(x0 - .06, HT, -.19, x1 + .06, HT + .1, d + .12, Shaper.PAINT, CREAM)
	# 窗户那面外墙
	var openings := []
	for k in range(-plan.left, plan.right + 1):
		var q := _window(k, plan.home.floor - 1, false)
		openings.append([q[0], q[1], q[2] - base, q[3] - base])
		_glaze(q, -.1, base, 1)
	art.wall_x(x0 - .06, x1 + .06, -.095, .19, 0, HT, openings, Shaper.PAINT, wall)
	# 分户墙
	art.wall_z(-.1, d, x0 - .05, .1, 0, HT, [], Shaper.PAINT, wall)
	art.wall_z(-.1, d, x1 + .05, .1, 0, HT, [], Shaper.PAINT, wall)
	# 入户门这面墙：楼里的归楼道，平房和别墅直接朝院子
	if ground:
		var front := []
		block.holes_front.append([-.5, .5, Place.GROUND, 2.08 + Place.GROUND])
		for k in range(-plan.left, plan.right + 1):
			if k == 0:
				front.append([-.5, .5, 0, 2.08])
				continue
			var q := _window(k, 0, true)
			front.append([q[0], q[1], q[2] - base, q[3] - base])
			_glaze(q, d + .1, base, -1)
		art.wall_x(x0 - .06, x1 + .06, d + .095, .19, 0, HT, front, Shaper.PAINT, wall)
	else:
		art.wall_x(x0, -h + .16, d - .02, .04, 0, HT, [], Shaper.PAINT, wall)
		art.wall_x(h - .16, maxf(x1, h), d - .02, .04, 0, HT, [], Shaper.PAINT, wall)
		# 入户门这面墙朝屋里的一层刷自家的颜色，不露楼道的漆
		for q in [[-h + .1, 0, -.52, HT], [.52, 0, h - .1, HT], [-.52, 2.1, .52, HT]]: art.box(q[0], q[1], d - .006, q[2], q[3], d + .001, Shaper.PAINT, wall)
	art.box(-.58, 0, d - .05, -.5, 2.16, d + .02, Shaper.WOOD, wood)
	art.box(.5, 0, d - .05, .58, 2.16, d + .02, Shaper.WOOD, wood)
	art.box(-.58, 2.08, d - .05, .58, 2.16, d + .02, Shaper.WOOD, wood)
	_door("家门", Vector3(-.5, 0, d + .06), 0, 1.0, 2.06, -100, true)
	entry.name = "回家落点"
	entry.position = Vector3(0, .06, d - 1.6)
	add_child(entry)
	rug.name = "地毯上"
	rug.position = Vector3(0, .03, 2.4)
	add_child(rug)
	_light(0, 2.2, Color("ffe5bc"))
	_light(0, d - 1.0, CREAM, HT, 4.0)
	# 左翼：卧室在窗户这边，后面是过道；右翼：厨房在窗户这边，后面是卫生间
	_part_z(0, d, -h, [[ZB + .22, ZB + 1.12, 0, 2.1]])
	_wing_left(d, h)
	if plan.right > 0:
		_part_z(0, d, h, [[ZB - 1.0, ZB - .1, 0, 2.1]])
		_wing_right(d, h)
	else:
		_nook_kitchen(d, h)
	_lounge(h, d)
	_extras(h, d)
	if villa(): _upstairs(d, h)
	add_child(desk)
	desk.name = "书桌位置"
	decor.layout(h, d)
	_lay_grid(d)
	var room := art.build("居室")
	room.visibility_range_end = 150
	add_child(room)
	art = null

# ───────── 家人走动 ─────────
# 记下一个用得着的地方，跟着 art 当前的摆法转过去
func _spot(title: String, at: Vector3, look: Vector3, seat = null) -> void:
	spots[title] = {"at":art.xf * at, "look":art.xf * look}
	if seat != null: spots[title].seat = art.xf * seat

func _lay_grid(d: float) -> void:
	grid = AStarGrid2D.new()
	grid.region = Rect2i(floori(plan.x0 / CELL), 0, ceili((plan.x1 - plan.x0) / CELL) + 1, ceili(d / CELL))
	grid.cell_size = Vector2.ONE * CELL
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	var blocks := art.solids.duplicate()
	for part in [_baby_things]:   # 摇篮收起来以后那儿摆书桌，一直算占着
		if part: blocks.append([Transform3D(Basis.IDENTITY, desk.position + Vector3(.1, .5, .47)), Vector3(.8, 1, 1.42)])
	for q in blocks:
		var box: AABB = q[0] * AABB(-q[1] / 2, q[1])
		if box.end.y < .12 or box.position.y > 1.75: continue
		box = box.grow(.17)   # 人的半个身子
		grid.fill_solid_region(Rect2i(Vector2i(ceili(box.position.x / CELL), ceili(box.position.z / CELL)), Vector2i(0, 0)).expand(Vector2i(floori(box.end.x / CELL) + 1, floori(box.end.z / CELL) + 1)).intersection(grid.region))
	# 从门口走不到的格子全算堵上
	var from := _cell(Vector3(0, 0, d - .8))
	var seen := {from:true}
	var todo: Array[Vector2i] = [from]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + step
			if seen.has(n) or not grid.is_in_boundsv(n) or grid.is_point_solid(n): continue
			seen[n] = true
			todo.append(n)
	for x in range(grid.region.position.x, grid.region.end.x):
		for z in range(grid.region.position.y, grid.region.end.y):
			if not seen.has(Vector2i(x, z)): grid.set_point_solid(Vector2i(x, z))
	for k in spots: spots[k].at = floor_near(spots[k].at)

func _cell(p: Vector3) -> Vector2i:
	return Vector2i(roundi(p.x / CELL), roundi(p.z / CELL)).clamp(grid.region.position, grid.region.end - Vector2i.ONE)

## 离 p 最近的、走得到的地面
func floor_near(p: Vector3) -> Vector3:
	var c := _cell(p)
	var best := Vector2i(0, 9999)
	var found := INF
	for ring in 30:
		for x in range(c.x - ring, c.x + ring + 1):
			for z in range(c.y - ring, c.y + ring + 1):
				if maxi(absi(x - c.x), absi(z - c.y)) != ring: continue
				var q := Vector2i(x, z)
				if not grid.is_in_boundsv(q) or grid.is_point_solid(q): continue
				var far := Vector2(q - c).length()
				if far < found:
					found = far
					best = q
		if found <= ring: break
	return Vector3(best.x * CELL, 0, best.y * CELL)

## 屋里从 a 走到 b，绕开家具
func route(a: Vector3, b: Vector3) -> PackedVector3Array:
	var r := PackedVector3Array()
	var cells := grid.get_id_path(_cell(floor_near(a)), _cell(floor_near(b)))
	# 能直着走就直着走，别顺着格子拐来拐去
	var i := 0
	while i < cells.size() - 1:
		var j := cells.size() - 1
		while j > i + 1 and not _clear(cells[i], cells[j]): j -= 1
		r.append(Vector3(cells[j].x * CELL, 0, cells[j].y * CELL))
		i = j
	return r

func _clear(a: Vector2i, b: Vector2i) -> bool:
	var n := maxi(absi(b.x - a.x), absi(b.y - a.y)) * 2
	for i in n:
		if grid.is_point_solid(Vector2i((Vector2(a).lerp(Vector2(b), float(i) / n)).round())): return false
	return true

# ───────── 左翼 ─────────
func _wing_left(d: float, h: float) -> void:
	for k in range(1, plan.left + 1):
		var r := _bay_x(-k)
		_part_x(r.x - .06, r.y + .06, ZB, [[r.y - 1.05, r.y - .2, 0, 2.05]])
		if k < plan.left: _part_z(0, ZB, r.x - .06, [])
		var door := _door("卧室门" if k == 1 else "小屋门", Vector3(r.y - 1.03, 0, ZB), 0, .81, 2.02, 92)
		door.is_open = true
		_light((r.x + r.y) / 2, 1.6, Color("ffe9c9"), HT, 4.4)
		if k == 1: _master(r)
		else: _kid_room(r)
	var first := _bay_x(-plan.left)
	var span := Vector2(first.x, -h - .06)
	_light((span.x + span.y) / 2, (ZB + d) / 2, CREAM, HT, 4.0)
	_hall(span, d)

## 大屋：双人床，床边一块地方小时候放摇篮、上学后放书桌
func _master(r: Vector2) -> void:
	var kang: bool = plan.kind == "留守" or plan.home.kind == "平房" and plan.level == 0
	var x := r.x + (1.02 if not kang else 1.05)
	bed.name = "床头"
	bed.position = Vector3(x, .48, .42)
	add_child(bed)
	for i in 2: _spot("床%d" % i, Vector3(x + .9, 0, 2.7), Vector3(x, .5, 1.4), Vector3(x + [-.45, .45][i], .62, 2.36))
	art.solid_box(x - .93, 0.0 if kang else .27, .3, x + .93, .38, 2.5, Shaper.BRICK if kang else Shaper.WOOD, Color("a4694f") if kang else wood)
	if not kang:   # 床腿，底下空着，爬得进去
		for a: float in [x - .89, x + .89]:
			for b: float in [.34, 2.46]: art.box(a - .035, 0, b - .035, a + .035, .27, b + .035, Shaper.WOOD, wood)
		nooks.append_array([Vector3(x + .35, 0, 1.1), Vector3(x + .08, 0, 1.85)])
	Shapes.cushion(art, x - .91, .36, .32, x + .91, .49, 2.47, .035, Shaper.CLOTH, CREAM)
	Shapes.cushion(art, x - .955, .33, 1.0, x + .955, .565, 2.53, .05, Shaper.QUILT, plan.color, .012)
	for u in [-.45, .45]: Shapes.cushion(art, x + u - .37, .47, .47, x + u + .37, .60, .92, .062, Shaper.CLOTH, CREAM, .035)
	for u in [-.45, .45]:
		var cover := Shaper.quick()
		cover.ell(Vector3(x + u, .54, 1.78), Vector3(.45, .3, .8), 24, 12, Shaper.QUILT, plan.color)
		covers.append(cover.build("盖着的被子"))
		covers[-1].visibility_range_end = 40
		covers[-1].hide()
		add_child(covers[-1])
	if kang:  # 炕柜和叠好的被子
		art.box(r.x + .02, .48, .32, r.x + .44, .95, .95, Shaper.QUILT, fabric)
	elif plan.level: art.box(x - .95, .3, .24, x + .95, 1.05, .32, Shaper.CLOTH if plan.level == 2 else Shaper.WOOD, fabric if plan.level == 2 else wood)
	# 衣柜靠后墙
	_wardrobe(r.x + .02, r.x + 1.55 + .25 * plan.level)
	for side: float in [-1, 1]:
		art.box(x + side * .88 - .04, .27, .34, x + side * .88 + .04, .40, .99, Shaper.WOOD, wood.lightened(.15))
	if not kang:
		for i in [2, 4, 6][styles["床"]]:
			var w: float = 1.82 / [2, 4, 6][styles["床"]]
			Shapes.cushion(art, x - .91 + i*w, .49, .30, x - .915 + (i+1)*w, 1.06, .41, .04, Shaper.CLOTH, fabric)
	Shapes.radiator(art, r.y - .95, r.y - .2, .14, .70, Color("e8e6df"))
	var side := Vector3(r.y - .72, 0, .62)
	desk.position = side + Vector3(0, 0, -.06)
	# 摇篮：木栏、软垫
	var frame := Shaper.quick()
	var cx := r.y - .62
	frame.solid_box(cx - .4, .08, .32, cx + .4, .42, 1.74, Shaper.WOOD, wood)
	frame.box(cx - .36, .42, .36, cx + .36, .51, 1.70, Shaper.QUILT, CREAM)
	for s in [-.38, .38]:
		frame.box(cx + s - .03, .8, .32, cx + s + .03, .86, 1.74, Shaper.WOOD, wood)
		for i in 12: frame.box(cx + s - .02, .4, .35 + i * .123 - .02, cx + s + .02, .81, .35 + i * .123 + .02, Shaper.WOOD, wood)
	_nursery(frame, cx)
	# 被头翻边与床尾织带
	Shapes.cushion(art, x - .957, .335, .97, x + .957, .588, 1.2, .05, Shaper.CLOTH, CREAM)
	_baby_things = frame.build("摇篮")
	add_child(_baby_things)
	add_child(crib)
	crib.name = "摇篮里"
	crib.position = Vector3(cx, .43, 1.12)
	crib.rotation = Vector3(.12, PI, 0)
	_spot("摇篮", Vector3(cx, 0, 2.0), Vector3(cx, .5, 1.1))

func _kid_room(r: Vector2) -> void:
	var x := r.x + .55
	bed.position = Vector3(x, .46, .42)   # 有自己的屋就睡自己的床
	art.solid_box(x - .5, .27, .3, x + .5, .36, 2.3, Shaper.WOOD, wood.lightened(.2))
	for a: float in [x - .46, x + .46]:
		for b: float in [.34, 2.26]: art.box(a - .035, 0, b - .035, a + .035, .27, b + .035, Shaper.WOOD, wood.lightened(.2))
	nooks.append(Vector3(x + .05, 0, 1.2))
	Shapes.cushion(art, x - .485, .34, .32, x + .485, .465, 2.28, .035, Shaper.CLOTH, CREAM)
	Shapes.cushion(art, x - .515, .31, .95, x + .515, .535, 2.34, .05, Shaper.QUILT, fabric.lightened(.2), .012)
	Shapes.cushion(art, x - .33, .45, .42, x + .33, .575, .83, .06, Shaper.CLOTH, CREAM, .03)
	# 玩具架、积木、皮球、墙上的画
	art.at(r.x + .66, 0, ZB - .08)
	art.col(-.64, 0, -.34, .64, .95, 0)
	art.box(-.64, 0, -.025, .64, .95, 0, Shaper.WOOD, wood)
	for x0 in [-.64, -.02, .6]:
		art.box(x0, 0, -.34, x0 + .04, .95, 0, Shaper.PAINT, CREAM)
	for y in [0, .45, .91]:
		art.box(-.64, y, -.34, .64, y + .04, 0, Shaper.PAINT, CREAM)
	for i in 4:
		var dx := -.55 + i * .285
		var tint: Color = [Color("d6564a"), BRASS, Color("5a8fc0"), Color("6fa860")][i]
		art.box(dx, .04, -.31, dx + .21, .29, -.05, Shaper.CLOTH, tint)
		art.box(dx + .06, .2, -.32, dx + .15, .23, -.31, Shaper.PLAIN, INK)
		art.box(dx, .49, -.27, dx + .18, .67, -.09, Shaper.WOOD, tint)
		art.tube(Vector3(dx + .09, .67, -.18), Vector3(dx + .09, .81, -.18), .089, .002, 12, Shaper.PAINT, BRASS if i%2 else fabric, true)
	_bear(art, Vector3(-.32, .95, -.19))
	art.pop()
	art.ell(Vector3(r.y - .35, .14, ZB - 1.4), Vector3.ONE * .14, 16, 8, Shaper.GLOSS, Color("d6564a"))
	art.box(r.x + .4, 1.35, ZB - .085, r.x + 1.2, 1.9, ZB - .065, Shaper.PLAIN, Color("bfe0ee"))
	art.ell(Vector3(r.x + 1.0, 1.75, ZB - .09), Vector3(.08, .08, .01), 14, 6, Shaper.PLAIN, BRASS)
	desk.position = Vector3(r.y - .75, 0, .56)

## 左翼后面的过道：只有两个开间的小家，厨房和卫生间也挤在这儿
func _hall(span: Vector2, d: float) -> void:
	if plan.right == 0:
		_bath(Vector2(span.x, span.x + 1.45), ZB + .06, d, true)
		_counter_z(span.x + 1.62, span.y - .15, d - .02)
		return
	if villa(): return  # 楼梯在这儿
	var x := span.x
	# 尽头靠墙一排柜子；爱读书、有学问的人家是书架
	var bookish: bool = 2 in plan.traits or plan.kind in ["体制内", "专业技术"]
	var end := minf(x + 2.6, span.y - 1.2)
	art.solid_box(x + .02, 0, d - .36, end, 2.1, d - .05, Shaper.WOOD, wood)
	if bookish: _books(x + .08, end - .06, d - .38)
	else:
		for i in 4: art.box(x + .1 + i * (end - x - .1) / 4, .1, d - .38, x + .02 + (i + 1) * (end - x - .1) / 4, 2.0, d - .36, Shaper.VENEER, wood.lightened(.14))

func _books(a: float, b: float, z: float) -> void:
	for i in 5:
		art.box(a,.045+i*.41,z-.054,b,.08+i*.41,z+.025,Shaper.WOOD,wood.lightened(.08))
		art.box(a, .07 + i * .41, z, b, .42 + i * .41, z + .005, Shaper.PLAIN, INK.lightened(.1))
		var x := a + .02
		var k := i * 7
		while x < b - .05:
			var w := .03 + .012 * (k * 7 % 4)
			art.box(x, .08 + i * .41, z - .02, x + w, .30 + i * .41 + .018 * (k * 3 % 5), z + .01, Shaper.PLAIN, [INK, fabric, BRASS, CREAM, plan.color, Color("8a3b34")][k % 6])
			x += w + .004
			k += 1

# ───────── 右翼 ─────────
func _wing_right(d: float, h: float) -> void:
	var r := _bay_x(1)
	_light((r.x + r.y) / 2, 1.5, CREAM, HT, 4.4)
	if plan.right > 1: _part_z(0, d, r.y + .06, [[ZB - 1.0, ZB - .1, 0, 2.1]])
	_part_x(r.x - .06, r.y + .06, ZB + .1, [[r.x + .25, r.x + 1.0, 0, 2.05]], 0, HT, Shaper.WALL_TILE)
	var door := _door("卫生间门", Vector3(r.x + .27, 0, ZB + .1), 0, .71, 2.02, -92)
	door.is_open = true
	_bath(Vector2(r.x, minf(r.y, r.x + 2.4)), ZB + .16, d, false)
	if r.y - r.x > 2.5: _part_z(ZB + .16, d, r.x + 2.46, [], 0, HT, Shaper.WALL_TILE)
	_counter_x(r.y, .25, ZB - 1.1)
	# 冰箱、小饭桌
	if plan.level:
		var height: float = 1.35 + .25 * plan.level
		var enamel := Color("dfe3e4") if plan.level == 1 else Color("5a6068")
		art.at(r.x + .33, 0, .3)
		_fridge(height, enamel)
		art.pop()
	if r.y - r.x > 2.2: Shapes.radiator(art, r.x + .85, minf(r.x + 1.75, r.y - .8), .14, .70, Color("e8e6df"))
	_table(r.x + 1.15, 1.55, .38 + .06 * plan.level)
	if plan.right > 1: _study(_bay_x(2), d)

func _table(x: float, z: float, r: float) -> void:
	art.col(x-r,.68,z-r,x+r,.73,z+r)
	Shapes.soft_box(art,x-r,.68,z-r,x+r,.73,z+r,.012,Shaper.WOOD,wood)
	art.box(x-r+.05,.61,z-r+.05,x+r-.05,.68,z+r-.05,Shaper.WOOD,wood.darkened(.14))
	nooks.append(Vector3(x + .12, 0, z - .08))
	for a: float in [-1, 1]:
		for b: float in [-1, 1]: art.box(x + a * (r - .05) - .025, 0, z + b * (r - .05) - .025, x + a * (r - .05) + .025, .68, z + b * (r - .05) + .025, Shaper.WOOD, wood)
	for a: float in [-1, 1]:
		art.solid_box(x - .16, .4, z + a * (r + .22) - .16, x + .16, .44, z + a * (r + .22) + .16, Shaper.WOOD, wood.lightened(.1))
		art.box(x - .14, 0, z + a * (r + .22) - .14, x - .1, .4, z + a * (r + .22) + .14, Shaper.WOOD, wood)
		art.box(x + .1, 0, z + a * (r + .22) - .14, x + .14, .4, z + a * (r + .22) + .14, Shaper.WOOD, wood)
	for i in 2:
		var side: float = [-1, 1][i]
		_spot("饭桌%d" % i, Vector3(x - .5, 0, z + side * (r + .3)), Vector3(x, .75, z), Vector3(x, -.36, z + side * (r + .2)))
	art.lathe(Vector3(x, .73, z), [[.08, 0], [.15, .06]], 16, Shaper.GLOSS, CREAM)
	var tabletop := art
	art = Shaper.quick()
	art.ell(Vector3(x, .78, z), Vector3(.1, .04, .1), 12, 6, Shaper.PLAIN, Color("c8743c"))

	var dishes := art
	art = tabletop
	for sign_z: float in [-1, 1]:
		var place := z + sign_z * (r - .115)
		art.lathe(Vector3(x, .73, place), [[.035, 0], [.038, .014], [.079, .075], [.072, .075], [.033, .025], [0, .025]], 14, Shaper.GLOSS, CREAM)
		art.ell(Vector3(x, .795, place), Vector3(.066, .025, .066), 12, 5, Shaper.PLAIN, Color.WHITE)
		for dx in [.115, .132]:
			art.tube(Vector3(x + dx, .737, place - .095), Vector3(x + dx, .737, place + .095), .004, .006, 6, Shaper.WOOD, INK)
		var back := z + sign_z * (r + .36)
		for u in [-.14, .14]:
			art.box(x + u - .02, .44, back - .02, x + u + .02, .88, back + .02, Shaper.WOOD, wood)
		art.box(x - .16, .72, back - .025, x + .16, .87, back + .025, Shaper.VENEER, wood.lightened(.12))
	for i in 9:
		var a := i * TAU / 9
		dishes.ell(Vector3(x + .085 * cos(a), .803, z + .085 * sin(a)), Vector3(.034, .023, .032), 8, 4, Shaper.PLAIN, [Color("cc4326"), Color("749642"), BRASS][i%3])
	meal = dishes.build("饭菜")
	add_child(meal)
	meal.hide()

# 灶台靠右墙，沿 z 摆
func _counter_x(x: float, z0: float, z1: float) -> void:
	art.solid_box(x - .6, 0, z0, x - .02, .82, z1, Shaper.PAINT, wood if plan.level < 2 else CREAM)
	art.box(x - .63, .82, z0, x - .02, .87, z1, Shaper.QUARTZ if plan.level else Shaper.CONCRETE, CREAM)
	var n := maxi(2, roundi((z1 - z0) / .55))
	for i in n:
		var a := lerpf(z0, z1, float(i) / n)
		art.box(x - .615, .08, a + .02, x - .6, .76, a + (z1 - z0) / n - .02, Shaper.VENEER, wood.lightened(.14))
		art.box(x - .64, .66, a + .08, x - .615, .69, a + .23, Shaper.METAL, BRASS)
	var za := z1 - (.5 if plan.right else .409)
	art.box(x - .55, .87, za - .32, x - .1, .9, za + .32, Shaper.METAL, INK)
	for z in [za - .17, za + .17]: art.tube(Vector3(x - .32, .9, z), Vector3(x - .32, .925, z), .11, .11, 16, Shaper.METAL, Color.GRAY, true)
	art.lathe(Vector3(x - .32, .92, za - .17), [[.09, 0], [.17, .1]], 18, Shaper.METAL, INK)
	var zs := z0 + (.45 if plan.right else .395)
	_spot("灶台", Vector3(x - .92, 0, za), Vector3(x - .3, .9, za))
	_spot("水池", Vector3(x - .92, 0, zs), Vector3(x - .3, .9, zs))
	art.box(x - .52, .87, zs - .26, x - .12, .88, zs + .26, Shaper.CHROME, Color.GRAY)
	art.path([Vector3(x - .08, .87, zs), Vector3(x - .08, 1.15, zs), Vector3(x - .28, 1.15, zs), Vector3(x - .28, 1.08, zs)], .016, 8, Shaper.CHROME, CREAM)
	art.box(x - .5, 1.65, za - .36, x - .02, 1.9, za + .36, Shaper.METAL, Color("b8bcbe"))

	_cooking(x, zs, za)
	decor.stove = za-zs
	decor.worktop = art.xf * Transform3D(Basis(Vector3.UP, -PI/2), Vector3(x,0,zs))
	var burner := Shaper.quick()
	burner.push(art.xf)
	for i in 10:
		var p := Vector3(x-.32+.104*cos(i*TAU/10),.926,za-.17+.104*sin(i*TAU/10))
		burner.tube(p,p+Vector3.UP*.057,.018,.002,5,Shaper.GLOW,Color("439bff"))
	flame = burner.build("灶火")
	add_child(flame)
	flame.hide()

func _counter_z(x0: float, x1: float, z: float) -> void:
	art.push(Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(0, 0, z)))
	# 转过来：本来靠 +x 墙、沿 z 摆，现在靠 +z 墙、沿 -x 摆
	_counter_x(0, -x1, -x0)
	art.pop()

func _nook_kitchen(d: float, h: float) -> void:
	# 没有单独的厨房：饭桌支在客厅靠右墙
	# 右侧已有分户墙，窄户型按实际墙线摆桌。
	_table(plan.x1 - .5, d - 2.3, .34)

func _bath(r: Vector2, z0: float, z1: float, own_wall: bool) -> void:
	if own_wall:
		_part_z(z0, z1, r.y + .06, [[z0 + .15, z0 + .9, 0, 2.05]], 0, HT, Shaper.WALL_TILE)
		_door("卫生间门", Vector3(r.y + .06, 0, z0 + .88), PI / 2, .71, 2.02, 92).is_open = true
	art.box(r.x, .004, z0, r.y, .012, z1, Shaper.FLOOR_TILE, Color("b9c4c6"))
	art.box(r.x, 0, z1 - .05, r.y, HT, z1 - .04, Shaper.WALL_TILE, CREAM)
	art.solid_box(r.x + .1, 0, z1 - .55, r.x + .65, .78, z1 - .08, Shaper.GLOSS, CREAM)
	art.ell(Vector3(r.x + .37, .78, z1 - .33), Vector3(.2, .06, .16), 18, 6, Shaper.GLOSS, Color("91b8c5"))
	art.box(r.x + .14, 1.15, z1 - .065, r.x + .6, 1.75, z1 - .055, Shaper.CHROME, Color("c9d6da"))
	decor.bath = Vector3(r.x,0,z1)
	decor.bath_width = r.y - r.x
	art.at(r.x + .37, .78, z1 - .08)
	art.path([Vector3.ZERO, Vector3(0, .22, 0), Vector3(0, .22, -.17), Vector3(0, .17, -.17)], .017, 8, Shaper.CHROME, CREAM)
	art.box(-.26, .28, -.14, .26, .31, .04, Shaper.WOOD, wood)
	for i in 3:
		var dx := -.18 + i * .17
		art.tube(Vector3(dx, .31, -.06), Vector3(dx, .42, -.06), .04, .036, 10, Shaper.GLOSS, [fabric, CREAM, BRASS][i], true)
		art.tube(Vector3(dx, .42, -.06), Vector3(dx + .026, .52, -.06), .008, .01, 6, Shaper.PLAIN, INK)
		art.box(dx + .016, .49, -.085, dx + .04, .53, -.06, Shaper.PLAIN, CREAM)
	art.pop()
	_spot("洗手", Vector3(r.x + .4, 0, z1 - .85), Vector3(r.x + .37, .8, z1 - .33))
	# 马桶（平房和进城务工的是蹲坑加水桶）
	var x := r.y - .42
	if plan.level or block.flats():
		art.solid_box(x - .2, 0, z1 - .3, x + .2, .8, z1 - .08, Shaper.GLOSS, CREAM)
		art.tube(Vector3(x,.013,z1-.46),Vector3(x,.3,z1-.46),.145,.17,14,Shaper.GLOSS,CREAM,true)
		art.ell(Vector3(x,.445,z1-.52),Vector3(.205,.032,.27),18,6,Shaper.GLOSS,Color.WHITE)
		art.box(x-.21,.79,z1-.32,x+.21,.83,z1-.075,Shaper.GLOSS,Color.WHITE)
		art.tube(Vector3(x,.83,z1-.19),Vector3(x,.84,z1-.19),.036,.036,10,Shaper.CHROME,INK,true)
		art.ell(Vector3(x, .3, z1 - .52), Vector3(.2, .14, .26), 16, 8, Shaper.GLOSS, CREAM)
	else:
		art.box(x - .2, .01, z1 - .75, x + .2, .04, z1 - .2, Shaper.GLOSS, CREAM)
		art.lathe(Vector3(x, 0, z1 - 1.05), [[.13, 0], [.16, .28]], 16, Shaper.METAL, Color("5a8fc0"))
	var lamp := OmniLight3D.new()
	lamps.append(lamp)
	lamp.position = Vector3((r.x + r.y) / 2, HT - .35, (z0 + z1) / 2)
	lamp.omni_range = 3.4
	lamp.light_energy = .8
	lamp.light_color = Color("fff3e0")
	light.lamp(lamp, .6)
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 20
	lamp.add_to_group("自管灯")
	add_child(lamp)

## 最宽的家多一间：看爸妈是读书的还是待客的
func _study(r: Vector2, d: float) -> void:
	_light((r.x + r.y) / 2, 2.0, CREAM, HT, 4.6)
	if 2 in plan.traits or plan.kind in ["体制内", "专业技术"]:
		art.solid_box(r.x + .1, 0, d - .36, r.y - .05, 2.1, d - .05, Shaper.WOOD, wood)
		_books(r.x + .16, r.y - .1, d - .38)
		art.at((r.x + r.y) / 2, 0, .6)
		art.solid_box(-.75, 0, -.3, .75, .74, .3, Shaper.WOOD, wood)
		_job(plan.jobs[0])
		art.pop()
	else:
		var x := (r.x + r.y) / 2
		art.solid_box(x - .6, .7, 1.3, x + .6, .78, 3.3, Shaper.QUARTZ, CREAM)
		art.solid_box(x - .25, 0, 1.9, x + .25, .7, 2.7, Shaper.WOOD, wood)
		for i in 6:
			var z := 1.65 + i / 2 * .65
			var side := -1.0 if i % 2 else 1.0
			art.solid_box(x + side * .85 - .22, 0, z - .22, x + side * .85 + .22, .46, z + .22, Shaper.CLOTH, fabric)
			art.box(x + side * 1.05 - .03, .46, z - .22, x + side * 1.05 + .03, .98, z + .22, Shaper.CLOTH, fabric)
			art.tube(Vector3(x + side * .4, .78, z), Vector3(x + side * .4, .8, z), .13, .15, 16, Shaper.GLOSS, CREAM, true)

# ───────── 客厅 ─────────
func _lounge(h: float, d: float) -> void:
	# 沙发、地毯：小时候学走路就在这块地毯上，家人站在旁边
	for side: float in [-1,1]:
		if plan.level: Shapes.cushion(art,side*1.08-.115,.05,.27,side*1.08+.115,.60+.04*styles["沙发"],1.10,.07,Shaper.CLOTH,fabric)
		else: Shapes.soft_box(art,side*1.07-.05,.34,.35,side*1.07+.05,.58+.04*styles["沙发"],.94,.02,Shaper.WOOD,wood)
	if plan.level == 0:
		art.box(-.73,.463,.47,-.51,.467,.71,Shaper.CLOTH,fabric.lightened(.25))
	if plan.level == 0:  # 长条木沙发，铺块垫子
		art.solid_box(-1.1, .3, .32, 1.1, .4, .92, Shaper.WOOD, wood)
		for x: float in [-1.05, 0, 1.05]:
			for z: float in [.36, .88]: art.box(x - .035, 0, z - .035, x + .035, .3, z + .035, Shaper.WOOD, wood)
		nooks.append(Vector3(.45, 0, .6))
		for i in 3: Shapes.cushion(art, -1.03 + i * .69, .4, .35, -.35 + i * .69, .475, .92, .03, Shaper.CLOTH, fabric, .012)
		art.box(-1.1, .4, .26, 1.1, .9, .33, Shaper.VENEER, wood)
	else:
		art.col(-1.18, 0, .26, 1.18, .38, 1.09)
		Shapes.soft_box(art, -1.0, .08, .28, 1.0, .37, 1.06, .02, Shaper.CLOTH, fabric.darkened(.14))
		Shapes.cushion(art, -1.0, .3, .24, 1.0, .80 + .05 * styles["沙发"], .40, .06, Shaper.CLOTH, fabric.darkened(.06))
		for x: float in [-1.08, 1.08]:
			for z: float in [.36, .99]: art.tube(Vector3(x, 0, z), Vector3(x, .09, z), .018, .026, 8, Shaper.WOOD, wood.darkened(.3), true)
		for i in 3:
			var x := (i - 1) * .76
			x *= .86
			Shapes.cushion(art, x - .325, .35, .36, x + .325, .485, 1.11, .055, Shaper.CLOTH, fabric, .022)
			Shapes.cushion(art, x-.325,.46,.33,x+.325,.87+.05*styles["沙发"],.52,.075,Shaper.CLOTH,fabric.lightened(.05))
			for j in styles["沙发"]+1:
				art.ell(Vector3(x+(j-styles["沙发"]*.5)*.19,.69,.519),Vector3(.019,.019,.008),8,4,Shaper.CLOTH,fabric.darkened(.2))
		for x: float in [-.76, .76]:
			art.push(Transform3D(Basis(Vector3.UP, -signf(x) * .35) * Basis(Vector3.RIGHT, -.32), Vector3(x, .665, .62)))
			Shapes.cushion(art, -.19, -.18, -.055, .19, .18, .055, .05, Shaper.CLOTH, BRASS.lerp(CREAM, .3))
			art.pop()
	nooks.append(Vector3(-h + .28, 0, 1.25))   # 花几与电视柜之间的边茶几底下
	for i in 2: _spot("沙发%d" % i, Vector3([-.4, .4][i], 0, 1.4), Vector3([-.4, .4][i], .9, 4), Vector3([-.52, .52][i], -.36, .74 if plan.level else .62))
	art.box(-1.28, .004, 1.33, 1.28, .012, 3.3, Shaper.RUG, plan.color.lerp(Color("8a8274"), .35))
	for z in [1.41, 3.18]: art.box(-1.27, .012, z, 1.27, .016, z + .035, Shaper.CLOTH, CREAM)
	# 电视柜靠左墙；门边两张台子放爸妈干活的家什
	art.col(-h+.07,0,1.45,-h+.4,.5,2.75)
	for z in [1.46,1.88,2.32,2.74]: art.box(-h+.08,0,z-.01,-h+.4,.48,z+.01,Shaper.WOOD,wood)
	for y in [.045,.46]: art.box(-h+.07,y,1.45,-h+.405,y+.04,2.75,Shaper.WOOD,wood)
	art.box(-h+.07,.08,1.45,-h+.09,.46,2.75,Shaper.WOOD,wood)
	var tv: float = [.28, .42, .62][plan.level]
	if plan.level == 0: art.box(-h + .1, .5, 2.1 - tv, -h + .42, .5 + tv * 1.5, 2.1 + tv, Shaper.GLOSS, INK)
	art.box(-h + (.42 if plan.level == 0 else .2), .56, 2.1 - tv * .93, -h + (.43 if plan.level == 0 else .25), .56 + tv * 1.25, 2.1 + tv * .93, Shaper.GLOSS, Color("172832"))
	_living_details(h, tv)
	_spot("电视", Vector3(-h + 1, 0, 2.1), Vector3(-h + .3, .8, 2.1))
	tv_glow = MeshInstance3D.new()
	var glass := QuadMesh.new()
	glass.size = Vector2(tv * 1.8, tv * 1.2)
	tv_glow.mesh = glass
	var light := StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tv_glow.material_override = light
	tv_glow.position = Vector3(-h + (.44 if plan.level == 0 else .26), .56 + tv * .625, 2.1)
	tv_glow.rotation.y = PI / 2
	tv_glow.visibility_range_end = 40
	tv_glow.hide()
	add_child(tv_glow)
	for i in 2:
		var side := -1 if i == 0 else 1
		_spot("台子%d" % i, Vector3(side * (h - .85), 0, d - .62), Vector3(side * (h - .3), .8, d - .62))
		_spot("花%d" % i, Vector3(side * (h - .3), 0, 1.35), Vector3(side * (h - .3), .5, .62))
		art.at(side * (h - .3), 0, d - .62, side * -PI / 2)
		art.solid_box(-.5, 0, -.2, .5, .75, .22, Shaper.WOOD, wood)
		_job(plan.jobs[i])
		art.pop()
		art.at(side * (h - .3), 0, .62)
		_personal(plan.traits[i])
		art.pop()

## 性子：床头几上、窗台边摆的小东西
func _personal(style: int) -> void:
	match style:
		0:
			art.tube(Vector3.ZERO, Vector3.UP * .35, .1, .16, 14, Shaper.PAINT, Color("b0613f"), true)
			for i in 9: art.leaf(Vector3(0, .34, 0), Vector3(cos(i * 2.4) * .24, .45, sin(i * 2.4) * .24), .48, .1, Color("558443"), 0)
		1:
			art.tube(Vector3.ZERO, Vector3.UP * .48, .14, .19, 16, Shaper.WOOD, wood, true)
			for x in [-.08, .08]: art.tube(Vector3(x, .48, 0), Vector3(x, .57, 0), .04, .05, 12, Shaper.GLOSS, CREAM, true)
		2:
			for i in 8: art.box(-.14, i * .05, -.1, .14, i * .05 + .047, .1, Shaper.PLAIN, BRASS if i % 2 else INK)
		3:
			for i in 3:
				art.box(-.14, i * .21, -.17, .14, i * .21 + .2, .17, Shaper.PAINT, CREAM)
				art.box(-.04, i * .21 + .09, .17, .04, i * .21 + .11, .18, Shaper.METAL, INK)

## 职业：台子上摆着吃饭的家什
func _job(job: String) -> void:
	var y := .75
	if job.contains("在外地"):  # 人不在家：一部座机，一张合影
		art.box(-.3, y, -.1, -.05, y + .07, .1, Shaper.GLOSS, Color("a83a32"))
		art.box(-.32, y + .07, -.03, -.03, y + .12, .03, Shaper.GLOSS, Color("8a2c26"))
		art.box(.08, y, -.02, .34, y + .32, .02, Shaper.WOOD, wood)
		art.box(.11, y + .03, .02, .31, y + .29, .025, Shaper.PLAIN, Color("d9c9a8"))
	elif job.contains("医") or job.contains("护") or job.contains("药"):
		art.box(-.23, y, -.13, .23, y + .3, .13, Shaper.PAINT, CREAM)
		art.box(-.03, y + .06, .13, .03, y + .24, .14, Shaper.PLAIN, Color.RED)
		art.box(-.09, y + .12, .13, .09, y + .18, .14, Shaper.PLAIN, Color.RED)
	elif job.contains("老师"):  # 一摞作业本、地球仪、红笔
		for i in 7: art.box(-.36 + i % 2 * .01, y + i * .022, -.14, -.12 + i % 2 * .01, y + .02 + i * .022, .14, Shaper.PLAIN, [Color("e8c04a"), Color("7fb0d0"), Color("d88a7a")][i % 3])
		art.tube(Vector3(.2, y, 0), Vector3(.2, y + .08, 0), .07, .02, 14, Shaper.WOOD, wood, true)
		art.ell(Vector3(.2, y + .2, 0), Vector3.ONE * .12, 18, 10, Shaper.GLOSS, Color("4a86b0"))
	elif job.contains("警察") or job.contains("保安"):
		art.ell(Vector3(0, y + .06, 0), Vector3(.17, .08, .15), 18, 8, Shaper.CLOTH, Color("24324c"))
		art.box(-.13, y + .01, .08, .13, y + .03, .2, Shaper.GLOSS, INK)
		art.ell(Vector3(0, y + .1, .13), Vector3(.03, .03, .01), 10, 6, Shaper.METAL, BRASS)
	elif job.contains("外卖") or job.contains("快递") or job.contains("搬家") or job.contains("理货"):
		art.box(-.26, y, -.18, .14, y + .4, .18, Shaper.CLOTH, Color("e0a628") if job.contains("外卖") else Color("b08c5a"))
		art.ell(Vector3(.32, y + .12, 0), Vector3(.13, .12, .15), 16, 8, Shaper.GLOSS, Color("e0a628"))
	elif job.contains("司机") or job.contains("出租") or job.contains("货车") or job.contains("运输") or job.contains("车行"):
		art.tube(Vector3(-.2, y, 0), Vector3(-.2, y + .26, 0), .05, .05, 14, Shaper.CHROME, Color("8d9aa0"), true)
		art.box(.0, y + .05, -.09, .4, y + .13, .09, Shaper.GLOSS, Color("c23a30"))
		art.box(.08, y + .13, -.08, .3, y + .2, .08, Shaper.GLOSS, INK)
		for x in [.08, .31]: art.tube(Vector3(x, y + .05, -.1), Vector3(x, y + .05, .1), .045, .045, 12, Shaper.PLAIN, INK, true)
	elif job.contains("饭") or job.contains("早点") or job.contains("羊肉") or job.contains("厨"):
		art.lathe(Vector3(-.1, y, 0), [[.17, 0], [.19, .16], [.2, .2]], 20, Shaper.METAL, Color("b8bcbe"))
		art.tube(Vector3(-.1, y + .2, 0), Vector3(-.1, y + .23, 0), .2, .05, 20, Shaper.METAL, Color("a8acae"), true)
		art.box(.18, y, -.12, .42, y + .03, .12, Shaper.WOOD, Color("c99a62"))
		art.box(.22, y + .03, -.02, .4, y + .035, .06, Shaper.CHROME, Color("d8dcde"))
	elif job.contains("理发") or job.contains("美容") or job.contains("服装") or job.contains("导购"):
		art.box(-.18, y, -.02, .18, y + .5, .02, Shaper.WOOD, BRASS)
		art.box(-.15, y + .04, .02, .15, y + .46, .025, Shaper.CHROME, Color("cfe0e6"))
		for i in 3: art.tube(Vector3(.26 + i * .07, y, 0), Vector3(.26 + i * .07, y + .14 + i * .03, 0), .025, .02, 12, Shaper.GLOSS, [Color("d88aa0"), Color("e8c04a"), Color("8ab0a0")][i], true)
	elif job.contains("工") or job.contains("装修") or job.contains("修车") or job.contains("五金"):  # 安全帽和工具箱
		art.ell(Vector3(-.22, y + .02, 0), Vector3(.15, .15, .18), 18, 8, Shaper.GLOSS, Color("e8b52c"))
		art.box(.02, y, -.12, .4, y + .2, .12, Shaper.METAL, Color("ad4b30"))
		art.box(.1, y + .22, -.015, .32, y + .25, .015, Shaper.METAL, INK)
	elif job.contains("保洁") or job.contains("家政") or job.contains("钟点") or job.contains("服务员"):
		art.lathe(Vector3(-.15, y, 0), [[.12, 0], [.15, .2]], 16, Shaper.PAINT, Color("5a8fc0"))
		for i in 2: art.box(.06 + i * .15, y, -.05, .15 + i * .15, y + .24, .05, Shaper.GLOSS, [Color("7ab86a"), Color("e8c04a")][i])
	elif job.contains("店") or job.contains("摊") or job.contains("收银") or job.contains("老板") or job.contains("生意") or job.contains("会计") or job.contains("银行"):
		art.box(-.36, y, -.12, -.06, y + .04, .12, Shaper.PLAIN, Color("2f4a3c"))   # 账本、计算器、招财的
		art.box(-.02, y, -.1, .16, y + .03, .1, Shaper.PLAIN, INK)
		for i in 12: art.box(-.005 + i % 4 * .04, y + .03, -.06 + i / 4 * .04, .025 + i % 4 * .04, y + .038, -.03 + i / 4 * .04, Shaper.PLAIN, CREAM)
		art.ell(Vector3(.32, y + .12, 0), Vector3(.09, .12, .08), 14, 8, Shaper.GLOSS, BRASS)
	elif job == "在家照顾你":
		for i in 3: art.tube(Vector3(-.25 + i * .14, y, 0), Vector3(-.25 + i * .14, y + .17, 0), .04, .035, 14, Shaper.GLOSS, [Color("f0d0d8"), Color("cfe6f0"), CREAM][i], true)
		art.ell(Vector3(.28, y + .1, 0), Vector3(.1, .1, .1), 14, 8, Shaper.WOOL, Color("d8a878"))
	else:  # 坐办公室的：电脑
		art.box(-.28, y + .08, -.14, .28, y + .43, -.11, Shaper.METAL, INK)
		art.box(-.26, y + .1, -.11, .26, y + .41, -.105, Shaper.SCREEN, Color("71acbb"))
		art.box(-.04, y, -.15, .04, y + .1, -.1, Shaper.METAL, INK)
		art.box(-.22, y, 0, .22, y + .02, .14, Shaper.PLAIN, INK)

# ───────── 性子和出身留下的痕迹 ─────────
func _extras(h: float, d: float) -> void:
	var t: Array = plan.traits
	var hall: float = -h - .06
	if 0 in t:  # 窗台底下、门口一溜花
		var q: Array = block.window(-1, plan.home.floor-1)
		for i in 5:
			var x := lerpf(q[0]+.36,q[1]-.36,i/4.0)
			art.at(0,q[2] - Place.GROUND - (plan.home.floor - 1) * block.fh - .74,0)
			art.tube(Vector3(x, .74, .08), Vector3(x, .86, .08), .05, .07, 12, Shaper.PAINT, [Color("b0613f"), CREAM][i % 2], true)
			for j in 7: art.leaf(Vector3(x, .86, .08), Vector3(cos(j * 2.4) * .4, .9, sin(j * 2.4) * .3), .17, .06, Color("5a8a44").lightened(.05 * (j % 3)), 0)
			if i % 2 == 0: art.ell(Vector3(x, 1.04, .08), Vector3.ONE * .035, 10, 6, Shaper.PLAIN, [Color("d86a78"), Color("e8c04a"), Color("c98ad0")][i / 2])
			art.pop()
	if 1 in t:  # 好客：摞着的凳子、茶具、瓜子盘
		for i in 4: art.box(h - .42, .02 + i * .13, d - 1.72, h - .1, .06 + i * .13, d - 1.4, Shaper.WOOD, wood.lightened(.1))
		for x in [h-.39,h-.13]:
			for z in [d-1.69,d-1.43]:
				art.box(x-.017,0,z-.017,x+.017,.42,z+.017,Shaper.WOOD,wood)
		art.col(h - .42, 0, d - 1.72, h - .1, .6, d - 1.4)
	if not 3 in t:  # 不那么利索的家：门口堆鞋和纸箱
		for i in 5: art.ell(Vector3(-h + .2 + i % 3 * .2, .05, d - 1.32 - i / 3 * .3), Vector3(.05, .05, .12), 10, 5, Shaper.CLOTH, [INK, fabric, BRASS][i % 3])
	# 入户的挂历、福字
	art.decal(Vector3(h - .065, 1.55, d - 1.55), .4, .52, Shaper.AT.calendar, "w")
	match plan.kind:
		"进城务工":  # 还没拆的行李
			if plan.right > 0:
				for i in 2: art.solid_box(hall - .75, 0, d - .75 - i * .5, hall - .12, .5, d - .32 - i * .5, Shaper.CLOTH, [Color("9a3b3b"), Color("35608a")][i])
		"单亲":
			for i in 3:
				art.box(h - .075, 1.25, .92 + i * .46, h - .06, 1.75, 1.28 + i * .46, Shaper.WOOD, wood)
				art.box(h - .08, 1.29, .96 + i * .46, h - .074, 1.71, 1.24 + i * .46, Shaper.CLOTH, [BRASS, fabric, CREAM][i])
		"留守":  # 铁炉子和烟筒，墙上爸妈的照片
			art.solid_box(h - .62, 0, 1.55, h - .12, .62, 2.05, Shaper.METAL, INK)
			art.tube(Vector3(h - .37, .62, 1.8), Vector3(h - .37, HT, 1.8), .06, .06, 12, Shaper.METAL, INK)
			art.box(-h + .07, 1.3, 1.9, -h + .085, 1.75, 2.5, Shaper.PLAIN, CREAM)
		"下岗再就业":  # 厂里发的奖状和旧工具柜
			for i in 3: art.decal(Vector3(h - .065, 1.7, 1.14 + i * .47), .42, .3, Shaper.AT.plaque, "w")
			art.solid_box(h - .45, 0, 1.5, h - .08, .8, 2.4, Shaper.METAL, Color("5f7a72"))
		"工薪双职工":
			art.decal(Vector3(h - .065, 1.65, 1.78), .9, .6, Shaper.AT.picture, "w")
		"个体户":  # 货堆到家里来了
			for i in 7:
				var x := h - .35
				var z := 1.45 + i % 3 * .42
				art.solid_box(x - .2, i / 3 * .36, z - .2, x + .2, i / 3 * .36 + .35, z + .2, Shaper.CLOTH, [Color("b08c5a"), Color("c0a070"), Color("9a7848")][i % 3])
		"体制内":  # 字画、暖壶、茶杯
			art.decal(Vector3(h - .065, 1.7, 1.68), 1.1, .5, Shaper.AT.plaque, "w")
			for i in 2:
				var foot := Vector3(h - .22, 0, 1.6 + i * .24)
				art.lathe(foot, [[0, 0], [.078, 0], [.08, .02], [.08, .22], [.072, .25]], 18, Shaper.GLOSS, Color("a53a34"))
				art.lathe(foot, [[.074, .25], [.066, .29], [.036, .325], [.034, .345]], 18, Shaper.CHROME, Color("c9ccce"))
				art.tube(foot + Vector3.UP * .335, foot + Vector3.UP * .385, .038, .032, 14, Shaper.CHROME, Color("c9ccce"), true)
				art.path([foot + Vector3(0, .24, .078), foot + Vector3(0, .25, .13), foot + Vector3(0, .12, .13), foot + Vector3(0, .1, .078)], .009, 8, Shaper.GLOSS, INK)
		"专业技术":
			art.solid_box(h - .33, 0, 1.25, h - .07, 2.0, 2.3, Shaper.WOOD, wood)
			art.push(Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(h - .35, 0, 0)))
			_books(1.29, 2.26, 0)
			art.pop()
		"老板":  # 吊灯、鱼缸、酒柜
			for i in 8:
				var p := Vector3(cos(i * PI / 4) * .5, HT - .38, 2.2 + sin(i * PI / 4) * .5)
				art.tube(Vector3(0, HT - .05, 2.2), p, .01, .01, 6, Shaper.METAL, BRASS)
				art.ell(p, Vector3.ONE * .07, 12, 6, Shaper.GLOW, CREAM)
			art.solid_box(h - .5, 0, 1.3, h - .08, .7, 2.3, Shaper.WOOD, wood)
			art.box(h - .48, .7, 1.33, h - .1, 1.2, 2.27, Shaper.GLOSS, Color("3f8fa8"))
			for i in 5: art.ell(Vector3(h - .49, .85 + i % 3 * .12, 1.45 + i * .17), Vector3(.01, .03, .05), 8, 5, Shaper.PLAIN, Color("e87a2c"))

# ───────── 别墅二楼 ─────────
func _upstairs(d: float, h: float) -> void:
	var x0: float = plan.x0
	var x1: float = plan.x1
	var a := -h - 1.0           # 楼梯从这里往左上
	var run := 4.3
	var z0 := d - 1.05
	var steps := 16
	for i in steps:
		var x := a - i * run / steps
		var y := (i + 1) * UP / steps
		art.box(x - run / steps - .02, y - UP / steps - .03, z0, x, y, d - .02, Shaper.WOOD, wood)
	var p0 := Vector3(a, 0, (z0 + d) / 2)
	var p1 := Vector3(a - run, UP, (z0 + d) / 2)
	var dir := p1 - p0
	var basis := Basis.looking_at(-dir.normalized(), Vector3.UP)
	art.solids.append([Transform3D(basis, (p0 + p1) / 2 - basis.y * .06), Vector3(1.0, .12, dir.length() + .1)])
	var rail := func(p: Vector3, q: Vector3) -> void:
		var n := roundi(p.distance_to(q) / .2)
		for i in n + 1:
			var v := p.lerp(q, float(i) / n)
			art.box(v.x - .012, v.y, v.z - .012, v.x + .012, v.y + .88, v.z + .012, Shaper.WOOD, CREAM)
		art.tube(p + Vector3.UP * .9, q + Vector3.UP * .9, .035, .035, 10, Shaper.WOOD, wood, true)
		var g := q - p
		art.solids.append([Transform3D(Basis.looking_at(-g.normalized(), Vector3.UP), (p + q) / 2 + Vector3.UP * .5), Vector3(.05, 1.0, g.length())])
	rail.call(Vector3(a, .1, z0), Vector3(a - run, UP, z0))
	# 楼板：楼梯口空着
	var hole := [a - run, a - .35]
	art.solid_box(x0 - .06, HT, -.19, x1 + .06, UP, z0, Shaper.VENEER, wood.lightened(.3), {ny = [Shaper.PAINT, CREAM]})
	art.solid_box(x0 - .06, HT, z0, hole[0], UP, d + .19, Shaper.VENEER, wood.lightened(.3), {ny = [Shaper.PAINT, CREAM]})
	art.solid_box(hole[1], HT, z0, x1 + .06, UP, d + .19, Shaper.VENEER, wood.lightened(.3), {ny = [Shaper.PAINT, CREAM]})
	rail.call(Vector3(hole[1], UP, z0), Vector3(hole[0] + .9, UP, z0))
	rail.call(Vector3(hole[1], UP, z0), Vector3(hole[1], UP, d))
	# 顺着屋顶的斜面吊顶
	var eave: float = .70 * block.tall - Place.GROUND - .14
	var slope: float = .38 * block.tall / 3.75
	var top := minf(UP + 2.45, eave + slope * d * .45)
	var into := (top - eave) / slope
	var up_base := Place.GROUND
	for back in 2:
		var z := -.095 if back == 0 else d + .095
		var openings := []
		for k in range(-plan.left, plan.right + 1):
			var q := _window(k, 1, back == 1)
			if q[3] - q[2] < .4: continue
			openings.append([q[0], q[1], q[2] - up_base, q[3] - up_base])
			_glaze(q, -.1 if back == 0 else d + .1, up_base, 1 if back == 0 else -1)
		art.wall_x(x0 - .06, x1 + .06, z, .19, UP, eave + .05, openings, Shaper.PAINT, wall)
	for x: float in [x0, x1]: art.wall_z(0, d, x + (-.05 if x == x0 else .05), .1, UP, top, [], Shaper.PAINT, wall)
	art.quad(Vector3(x0, eave, 0), Vector3(x1, eave, 0), Vector3(x1, top, into), Vector3(x0, top, into), Vector3(0, -1, slope).normalized(), Shaper.PAINT, CREAM)
	art.quad(Vector3(x0, eave, d), Vector3(x1, eave, d), Vector3(x1, top, d - into), Vector3(x0, top, d - into), Vector3(0, -1, -slope).normalized(), Shaper.PAINT, CREAM)
	art.solid_box(x0, top, into, x1, top + .06, d - into, Shaper.PAINT, CREAM)
	# 隔出一间主卧，外面是起居厅
	_part_z(0, d, h, [[2.6, 3.5, UP, UP + 2.02]], UP, eave)
	_light(-1.5, d / 2, CREAM, top, 6)
	var cx := (h + x1) / 2
	_light(cx, d / 2, Color("ffe5bc"), top, 4.6)
	art.at(cx, UP, 0)
	art.solid_box(-.95, 0, .35, .95, .42, 2.5, Shaper.CLOTH, fabric.darkened(.2))
	art.box(-.93, .42, .4, .93, .52, 2.46, Shaper.CLOTH, CREAM)
	art.box(-.95, .52, 1.1, .95, .6, 2.5, Shaper.QUILT, plan.color)
	for u in [-.45, .45]: art.ell(Vector3(u, .58, .75), Vector3(.4, .1, .24), 16, 8, Shaper.CLOTH, CREAM)
	art.solid_box(-1.2, 0, d - .65, 1.2, 1.3, d - .1, Shaper.PAINT, CREAM)
	art.pop()
	# 起居厅：矮书架、健身的、单人沙发
	art.at(0, UP, 0)
	art.solid_box(-3.4, 0, .08, -.6, .72, .4, Shaper.WOOD, wood)
	for i in 34: art.box(-3.35 + i * .08, .12, .39, -3.29 + i * .08, .38 + .05 * (i * 7 % 4), .42, Shaper.PLAIN, [INK, fabric, BRASS, CREAM][i % 4])
	art.box(-3.2, .004, 1.4, -.4, .014, 3.4, Shaper.RUG, plan.color.lerp(Color("8a8274"), .35))
	for x: float in [-2.9, -.8]:
		art.solid_box(x - .42, 0, 2.0, x + .42, .42, 2.85, Shaper.CLOTH, fabric)
		art.box(x - .42 if x < -2 else x + .3, .42, 2.0, x - .3 if x < -2 else x + .42, .95, 2.85, Shaper.CLOTH, fabric)
	art.solid_box(-2.15, 0, 2.15, -1.55, .4, 2.7, Shaper.WOOD, wood)
	art.pop()

# 摇篮和儿童房共用的布熊，朝 -Z。
func _bear(s: Shaper, pos: Vector3) -> void:
	var fur := Color("bf7950")
	s.at(pos.x, pos.y, pos.z)
	s.ell(Vector3(0, .12, 0), Vector3(.103, .126, .08), 12, 7, Shaper.CLOTH, fur)
	s.ell(Vector3(0, .265, 0), Vector3(.122, .108, .1), 14, 8, Shaper.CLOTH, fur)
	for side: float in [-1, 1]:
		s.ell(Vector3(.09 * side, .346, 0), Vector3.ONE * .047, 10, 6, Shaper.CLOTH, fur)
		s.ell(Vector3(.046 * side, .28, -.093), Vector3.ONE * .012, 8, 5, Shaper.PLAIN, INK)
		s.ell(Vector3(.093 * side, .05, -.055), Vector3(.05, .05, .07), 10, 6, Shaper.CLOTH, fur)
		s.ell(Vector3(.102 * side, .143, 0), Vector3(.045, .07, .05), 10, 6, Shaper.CLOTH, fur)
	s.ell(Vector3(0, .24, -.089), Vector3(.055, .038, .028), 10, 6, Shaper.CLOTH, CREAM)
	s.ell(Vector3(0, .25, -.116), Vector3(.017, .012, .009), 8, 5, Shaper.PLAIN, INK)
	s.tube(Vector3(0, .166, 0), Vector3(0, .2, 0), .095, .093, 12, Shaper.CLOTH, fabric)
	s.pop()

func _nursery(s: Shaper, cx: float) -> void:
	s.at(cx, 0, 0)
	for z in [.35, 1.71]:
		s.box(-.38, .8, z - .03, .38, .86, z + .03, Shaper.WOOD, wood)
		for i in range(-3, 4):
			s.tube(Vector3(i * .1, .42, z), Vector3(i * .1, .8, z), .014, .014, 8, Shaper.WOOD, wood)
		for dx in [-.38, .38]:
			s.ell(Vector3(dx, .868, z), Vector3.ONE * .042, 10, 6, Shaper.WOOD, wood.lightened(.25))
			s.box(dx - .02, 0, z - .02, dx + .02, .09, z + .02, Shaper.WOOD, wood)
	s.box(-.35, .51, .37, .35, .55, .68, Shaper.CLOTH, fabric.lightened(.34))
	s.box(-.35, .55, .6, .35, .56, .65, Shaper.CLOTH, CREAM)
	_bear(s, Vector3(-.21, .51, 1.54))
	# 木支架和悬垂的彩色行星，所有零件跟摇篮一起收走。
	s.path([Vector3(.38, .8, .71), Vector3(.38, 1.42, .71), Vector3(.25, 1.56, .71), Vector3(0, 1.56, .71)], .016, 10, Shaper.WOOD, wood)
	var hub := Vector3(0, 1.45, .71)
	s.tube(hub, hub + Vector3.UP * .11, .006, .006, 6, Shaper.METAL, BRASS)
	for i in 5:
		var a := i * TAU / 5 + .26
		var end := hub + Vector3(cos(a), 0, sin(a)) * .268
		var ball := end - Vector3.UP * (.16 + .052 * (i%3))
		var tint: Color = [Color("ed8159"), Color("63b6b2"), BRASS, Color("789bd3"), Color("db7191")][i]
		s.tube(hub, end, .009, .009, 6, Shaper.WOOD, wood.lightened(.24))
		s.tube(end, ball, .003, .003, 6, Shaper.CLOTH, CREAM)
		s.ell(end, Vector3.ONE * .019, 8, 5, Shaper.PLAIN, tint)
		s.ell(ball, Vector3.ONE * .054, 14, 8, Shaper.CLOTH, tint)
		if i%2 == 0:
			var axis := Vector3(.006, .008, .003)
			s.tube(ball - axis, ball + axis, .082, .082, 18, Shaper.PLAIN, CREAM, true)
	s.ell(hub - Vector3.UP * .04, Vector3.ONE * .084, 16, 9, Shaper.CLOTH, Color("ffc550"))
	s.pop()

func _living_details(h: float, tv: float) -> void:
	# 电视墙局部坐标，沿墙横向是 X，朝客厅是 +Z。
	art.at(-h, 0, 2.1, PI / 2)
	for i in 3:
		if i == 1: continue
		var x := (i - 1) * .426
		art.box(x - .205, .07, .4, x + .205, .445, .42, Shaper.VENEER, wood.lightened(.1))
		art.box(x - .07, .35, .42, x + .07, .37, .44, Shaper.METAL, BRASS)
	if plan.level:
		art.box(-tv, .54, .18, tv, .58 + tv * 1.25, .246, Shaper.GLOSS, INK)
		for side: float in [-1, 1]:
			var x := side * tv * .68
			art.box(x - .02, .5, .12, x + .02, .56, .35, Shaper.METAL, INK)
	# 挂钟、刻度和指针
	var center := Vector3(0, 1.95, .101)
	art.tube(center - Vector3.BACK * .04, center, .24, .24, 32, Shaper.WOOD, wood, true)
	art.tube(center, center + Vector3.BACK * .01, .215, .215, 32, Shaper.PLAIN, CREAM, true)
	for i in 12:
		var direction := Vector3(sin(i * PI / 6), cos(i * PI / 6), 0)
		var p := center + Vector3.BACK * .013
		art.tube(p + direction * .171, p + direction * .2, .009, .009, 6, Shaper.PLAIN, INK)
	for i in 2:
		var shape := Shaper.quick()
		shape.tube(Vector3.ZERO, Vector3.UP * (.12 + i * .052), .012, .007, 8, Shaper.PLAIN, INK, true)
		var hand := shape.build("时针" if i == 0 else "分针")
		hand.position = art.xf * (center + Vector3.BACK * (.024 + i * .018))
		hand.visibility_range_end = 18
		_hands.append(hand)
		add_child(hand)
	art.pop()
	for side: float in [-1, 1]:
		var x := side * 1.18
		art.box(x - .018, .012, 1.41, x + .018, .016, 3.2, Shaper.CLOTH, CREAM)
	# 窗帘上方的木饰带和踢脚线
	if block.window(0,plan.home.floor-1)[3] - Place.GROUND - (plan.home.floor-1)*block.fh < 2.39:
		art.box(-h + .06, 2.48, .01, h - .06, 2.56, .17, Shaper.WOOD, wood)
	for x in [-h + .06, h - .086]:
		art.box(x, 0, 0, x + .026, .105, 2.37, Shaper.WOOD, wood)

func _cooking(x: float, sink: float, stove: float) -> void:
	# 吊柜、碗架和油烟机
	art.at(x, 0, sink)
	if stove-sink<.76: art.push(Transform3D(Basis.from_scale(Vector3(1,1,.68)),Vector3.ZERO))
	art.box(-.34, 1.5, -.39, -.025, 2.26, .39, Shaper.WOOD, wood)
	for z in [-.37, .01]:
		art.box(-.364, 1.52, z, -.34, 2.24, z + .36, Shaper.PAINT, CREAM)
		art.box(-.39, 1.58, z + .14, -.364, 1.61, z + .22, Shaper.METAL, BRASS)
	art.box(-.24, 1.25, -.35, -.02, 1.28, .35, Shaper.WOOD, wood)
	for i in 3:
		var z := -.22 + i * .22
		art.lathe(Vector3(-.14, 1.28, z), [[.045, 0], [.08, .07], [.072, .07], [.04, .016], [0, .016]], 14, Shaper.GLOSS, [CREAM, fabric, CREAM][i])
	if stove-sink<.76: art.pop()
	art.pop()
	art.at(x, 0, stove)
	art.box(-.29, 1.9, -.18, -.02, 2.61, .18, Shaper.METAL, Color("979fa3"))
	art.box(-.515, 1.68, -.34, -.5, 1.78, .34, Shaper.GLOSS, INK)
	for i in 4:
		art.box(-.52, 1.71, .05 + i * .06, -.515, 1.74, .082 + i * .06, Shaper.PLAIN, CREAM)
	art.tube(Vector3(-.45, .98, -.17), Vector3(-.61, 1.04, -.17), .014, .024, 8, Shaper.WOOD, wood, true)
	art.lathe(Vector3(-.32, .925, .17), [[.11, 0], [.123, .014], [.123, .148], [.13, .16], [0, .182]], 18, Shaper.METAL, Color("a6adaf"))
	art.tube(Vector3(-.32, 1.1, .17), Vector3(-.32, 1.14, .17), .026, .034, 10, Shaper.PLAIN, INK, true)
	for i in 3:
		var p := Vector3(-.12, .87, .39 - i * .13)
		art.tube(p, p + Vector3.UP * .155, .049, .049, 12, Shaper.GLOSS, [fabric, CREAM, BRASS][i], true)
		art.tube(p + Vector3.UP * .155, p + Vector3.UP * .18, .051, .051, 12, Shaper.WOOD, wood, true)
	art.pop()

# 按游戏内分钟走针，睡醒和快进时也能直接对时。
func _process(_dt: float) -> void:
	if clock_day == null: return
	decor.season(clock_day.season < 0)
	var minute := floori(clock_day.hour * 60)
	if minute == _minute: return
	_minute = minute
	for i in 2:
		var angle := -TAU * minute / (720.0 if i == 0 else 60.0)
		_hands[i].basis = Basis(Vector3.UP, PI / 2) * Basis(Vector3.BACK, angle)

# 屋里互动只保存手动改变的状态。相同住宅读档也要重新绑定到新档案。
func restore_controls(st: Dictionary) -> void:
	changes = st.get_or_add("interior", {})
	for key in controls:
		controls[key].set_open(changes.get(key, key == "灯"), true)
	family_tv = false
	sleeping = false

func change(key: String, value: bool) -> void:
	if value == (key == "灯"): changes.erase(key)
	else: changes[key] = value
	controls[key].set_open(value)
	if key == "电视": tv_glow.visible = value

func household(watching: bool, cooking: bool, eating: bool, asleep: bool) -> void:
	if family_tv != watching:
		family_tv = watching
		controls["电视"].set_open(watching or changes.get("电视", false), true)
	if sleeping != asleep:
		sleeping = asleep
		controls["灯"].set_open(not asleep and changes.get("灯", true))
	flame.visible = cooking
	meal.visible = eating

func _moving(key: String, model: Shaper, pose: Transform3D, center: Vector3, size: Vector3, turn: float, slide := Vector3.ZERO) -> void:
	var part := Switch.new()
	part.setup(self, key, pose, center, size, func(t):
		part.transform = pose * Transform3D(Basis(Vector3.UP, turn*t), slide*t))
	var mesh := model.build(key + "面板")
	mesh.visibility_range_end = 26
	part.add_child(mesh)

func _wardrobe(a: float, b: float) -> void:
	var top := 2.05 if plan.level else 1.6
	var w := (b-a)/3
	art.col(a,0,ZB-.62,b,top,ZB-.08)
	art.box(a,0,ZB-.12,b,top,ZB-.08,Shaper.VENEER,wood)
	for y in [0,.48,1.23,top-.05]:
		art.box(a,y,ZB-.61,b,y+.05,ZB-.1,Shaper.WOOD,wood)
	for i in 4:
		var x := lerpf(a+.018,b-.018,i/3.0)
		art.box(x-.018,0,ZB-.61,x+.018,top,ZB-.1,Shaper.WOOD,wood)
	for i in 3:
		var panel := Shaper.quick()
		var tint := CREAM if plan.level == 2 else wood.lightened(.13)
		Shapes.soft_box(panel,.006,.055,-.035,w-.006,top-.04,0,.008,Shaper.VENEER,tint)
		for j in styles["柜子"]+1:
			var h: float = (top-.2)/(styles["柜子"]+1)
			panel.box(.054,.12+j*h,-.043,w-.054,.12+(j+1)*h-.045,-.035,Shaper.WOOD,tint.darkened(.055))
		panel.box(w-.085,.89,-.077,w-.055,1.15,-.04,Shaper.METAL,BRASS)
		var pos := Vector3(a+i*w,0,ZB-.615)
		if i == 2:
			_moving("衣柜门",panel,Transform3D(Basis.IDENTITY,pos),Vector3(w/2,top/2,-.04),Vector3(w-.01,top,.09),1.35)
			for j in 4:
				Shapes.soft_box(art,pos.x+.06,.53+j*.074,ZB-.55,b-.055,.602+j*.074,ZB-.22,.018,Shaper.CLOTH,[fabric,CREAM,INK,plan.color][j])
		else:
			var front := panel.build("柜面")
			front.position = pos
			add_child(front)

func _fridge(height: float, enamel: Color) -> void:
	art.col(-.31,0,0,.31,height,.6)
	art.box(-.31,0,0,.31,height,.07,Shaper.GLOSS,enamel)
	for x in [-.31,.275]:
		art.box(x,0,.07,x+.035,height,.6,Shaper.GLOSS,enamel)
	for y in [0,.56,.91,1.27,height-.035]:
		art.box(-.28,y,.07,.28,y+.035,.59,Shaper.PAINT,CREAM)
	for i in 3:
		Shapes.bottle(art,-.14+i*.13,.945,.38,.05,.26,[CREAM,BRASS,fabric][i],INK,CREAM)
	art.box(-.305,.04,.6,.305,.575,.638,Shaper.GLOSS,enamel)
	art.box(-.265,.13,.63,-.235,.42,.664,Shaper.METAL,INK)
	var panel := Shaper.quick()
	Shapes.soft_box(panel,-.61,.59,0,0,height,.042,.009,Shaper.GLOSS,enamel)
	panel.box(-.57,.68,.042,-.54,.97,.074,Shaper.METAL,INK)
	panel.box(-.28,1.02,.042,-.093,1.26,.046,Shaper.PLAIN,CREAM)
	for i in 4:
		panel.box(-.255,1.06+i*.04,.046,-.125-i*.015,1.068+i*.04,.048,Shaper.PLAIN,fabric)
	panel.ell(Vector3(-.185,1.25,.055),Vector3(.032,.032,.012),10,6,Shaper.GLOSS,Color("cd553d"))
	_moving("冰箱门",panel,art.xf.translated_local(Vector3(.305,0,.6)),Vector3(-.305,(height+.59)/2,.04),Vector3(.61,height-.59,.1),1.37)

func _curtains(a: float, b: float, low: float, high: float, z: float) -> void:
	var panels := []
	var width := (b-a)/2
	var bottom := maxf(.1, low-.27)
	var tint := fabric.lightened(.11)
	for i in 2:
		var cloth := Shaper.quick()
		Shapes.drape(cloth,0,width,bottom,high+.04,.012,9,.026,tint)
		for k in styles["窗帘"]+1:   # 下摆的织带
			var y: float = bottom+.07+.055*k
			Shapes.drape(cloth,0,width,y,y+.02,.015,9,.026,CREAM)
		var panel := cloth.build("帘布")
		panel.visibility_range_end = 30
		add_child(panel)
		panels.append(panel)
	var pull := Switch.new()
	var hit := Vector3(0,(high+bottom)/2,0)
	pull.setup(self,"窗帘",Transform3D(Basis.IDENTITY,Vector3(0,0,z+.04)),hit,Vector3(b-a,high-bottom,.095),func(t):
		var scale_x := lerpf(.31/width,1,t)
		for i in 2:
			panels[i].scale.x = scale_x
			panels[i].position = Vector3(a if i==0 else b-width*scale_x,0,z)
		for j in 2:
			var shape = pull.get_child(j)
			shape.shape.size.x = width*scale_x
			shape.position.x = a+width*scale_x/2 if j==0 else b-width*scale_x/2)
	var second := CollisionShape3D.new()
	second.shape = pull.get_child(0).shape.duplicate()
	second.position = hit
	pull.add_child(second)
	pull.set_open(false,true)

func _fit_controls() -> void:
	var h: float = block.h
	var drawer := Shaper.quick()
	drawer.box(-.207,.072,0,.207,.45,.024,Shaper.VENEER,wood.lightened(.1))
	drawer.box(-.07,.35,.024,.07,.37,.06,Shaper.METAL,BRASS)
	drawer.box(-.2,.09,-.28,.2,.11,0,Shaper.WOOD,wood)
	for x in [-.2,.18]: drawer.box(x,.1,-.28,x+.02,.32,0,Shaper.WOOD,wood)
	drawer.box(-.2,.1,-.28,.2,.32,-.26,Shaper.WOOD,wood)
	_moving("抽屉",drawer,Transform3D(Basis(Vector3.UP,PI/2),Vector3(-h+.4,0,2.1)),Vector3(0,.26,.035),Vector3(.415,.38,.08),0,Vector3.BACK*.24)
	var toggle := Switch.new()
	toggle.setup(self,"电视",Transform3D(Basis.IDENTITY,tv_glow.position),Vector3.ZERO,Vector3(.075,tv_glow.mesh.size.y,tv_glow.mesh.size.x),func(t): tv_glow.visible = t>.5)
	var plate := Shaper.quick()
	plate.box(-.04,-.06,-.025,.04,.06,.025,Shaper.PLAIN,CREAM)
	var rocker := plate.build("翘板")
	var light := Switch.new()
	light.add_child(rocker)
	light.setup(self,"灯",Transform3D(Basis.IDENTITY,Vector3(h-.095,1.24,3.64)),Vector3.ZERO,Vector3(.12,.21,.18),func(t):
		rocker.rotation.z = lerpf(-.28,.28,t)
		for lamp in lamps: lamp.visible = t>.45)
	light.set_open(true,true)
	var water := Shaper.quick()
	water.tube(Vector3.ZERO,Vector3.DOWN*.24,.009,.013,8,Shaper.GLOSS,Color("7cc4de"))
	var stream := water.build("流水")
	var valve := Switch.new()
	valve.add_child(stream)
	valve.setup(self,"水龙头",Transform3D(Basis.IDENTITY,decor.bath+Vector3(.37,.95,-.25)),Vector3(0,.02,.075),Vector3(.18,.22,.23),func(t):
		stream.visible = t>.01
		stream.scale.y = maxf(.001,t*.52))
	valve.set_open(false,true)
