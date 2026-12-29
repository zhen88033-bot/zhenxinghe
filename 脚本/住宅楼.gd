extends Node3D
## 出生的家所在的那栋楼：外墙照旧，单元门、楼道、楼梯是真能走的，高层有真电梯；平房和别墅带院子。
## 坐标跟着那套房走：x 横着，z=0 是客厅窗户那面墙的里皮，z 往大走是入户门、楼道、单元门；y=0 是一层地面。
const Place := preload("res://脚本/落户.gd")
const Models := preload("res://脚本/街景造型.gd")
const Near := preload("res://脚本/市区近景.gd")
const Shapes := preload("res://工具/家居造型.gd")
const Fine := preload("res://工具/家居精模.gd")
const FONT := preload("res://资源/字体.tres")
const G := Place.GROUND
const T := 0.2          # 外墙厚
const RUN := 2.3        # 一跑楼梯多长
const MID := 1.15       # 半层平台多深
const PASS := 1.15      # 楼梯旁边的过道多宽
const LOBBY := 1.95     # 高层电梯厅多深
const LIT := 40         # 楼房着色器里不额外发亮的编号
const CREAM := Color("e6e1d4")
const TILE := Color("c6bda9")
const GREEN_WALL := Color("6f9480")
const STONE := Color("a39c8e")      # 楼梯、楼面的水磨石

var plan: Dictionary
var cw: float           # 一个开间多宽
var h: float            # 半个开间
var fh: float           # 层高
var storeys := 1
var deep: float         # 楼里面从前墙到后墙
var width: float
var tall: float
var e := 1.0            # 单元门在楼的正面还是背面
var xc: float           # 客厅那个开间在楼上的位置
var holes_back := []    # 自己家的窗洞：[x0, x1, y0, y1]
var holes_front := []
var gate := Marker3D.new()   # 单元门、院门外头
var lift: Lift
var seed_shift := 0
var every := false           # 这个单元每层中间那户都能进（见 楼里.gd），不只是自己家那层
var shut := {}               # 层 -> 还没布置的那户关着的门
var _open_wall: MultiMesh
var _stair_x: float
var light: Node3D       # 楼道里的光，见 室内光.gd

func high() -> bool: return plan.home.kind == "高层"
func flats() -> bool: return plan.home.kind in ["板楼", "高层"]

## 先量好尺寸，家里的墙和窗要照着外墙来
func measure(info: Dictionary, box: Array, data: Color) -> void:
	plan = info
	e = float(info.home.front)
	width = box[0] * 2
	tall = box[2]
	var cols := maxi(1, floori(width / Place.BAY + .001))
	cw = width / cols
	h = cw * 0.5
	xc = (info.home.col + 0.5) * cw - box[0]
	fh = {"板楼":2.9, "高层":2.95}.get(info.home.kind, 3.0)
	storeys = Place.storeys_of(info.home.kind, tall)
	deep = box[1] * 2 * (1.0 if flats() else 0.84) - 2 * T
	seed_shift = floori(data.b * 7)

## 第 k 个开间在 floor 层的窗洞（家里坐标的 x，楼的 y）。封起来的阳台窗大
func window(k: int, floor_index: int) -> Array:
	var col: int = plan.home.col + int(e) * k
	var balcony := flats() and (col + seed_shift) % 3 == 0
	var a := 0.03 if balcony else 0.20
	var lo := (0.34 if balcony else 0.28) * fh + floor_index * fh
	var hi := (0.90 if balcony else 0.80) * fh + floor_index * fh
	return [(k - 0.5 + a) * cw, (k + 0.5 - a) * cw, lo, hi]

func build(found: Dictionary, level: float) -> void:
	name = "住宅楼"
	position.y = -level
	_facade(found)
	if flats():
		_stair_x = -h + 0.1
		_core()
		if high(): _lift()
	else: _yard()
	add_child(gate)
	gate.name = "楼下"

## 哪层布置好了，哪层的窗洞就打开；其余的窗照旧是画的
func reface() -> void:
	_open_wall.mesh = _shell_mesh(true)

# ───────── 外墙 ─────────
# 把一面墙按洞切成小块
func _pierced(s: Shaper, z: float, n: float, x0: float, x1: float, y1: float, holes: Array) -> void:
	var xs := [x0, x1]
	var ys := [0.0, y1]
	for q in holes:
		xs.append_array([q[0], q[1]])
		ys.append_array([q[2], q[3]])
	xs.sort()
	ys.sort()
	for i in xs.size() - 1:
		for j in ys.size() - 1:
			if xs[i + 1] - xs[i] < 1e-6 or ys[j + 1] - ys[j] < 1e-6: continue
			var mx: float = (xs[i] + xs[i + 1]) / 2
			var my: float = (ys[j] + ys[j + 1]) / 2
			if mx < x0 or mx > x1 or my > y1: continue
			if holes.any(func(q): return mx > q[0] and mx < q[1] and my > q[2] and my < q[3]): continue
			s.quad(Vector3(xs[i], ys[j], z), Vector3(xs[i + 1], ys[j], z), Vector3(xs[i + 1], ys[j + 1], z), Vector3(xs[i], ys[j + 1], z), Vector3(0, 0, n), LIT, Color.WHITE)

# 和 工具/市区.gd 里的方块一样，只是开了洞；还用楼房着色器，看上去就是原来那栋
func _shell_mesh(open: bool) -> Mesh:
	var s := Shaper.quick(1)
	var unit := func(list: Array) -> Array:
		var r := []
		if not open: return r
		for q in list:
			var a: float = (xc + e * q[0]) / width
			var b: float = (xc + e * q[1]) / width
			r.append([minf(a, b), maxf(a, b), q[2] / tall, q[3] / tall])
		return r
	var back: Array = unit.call(holes_back)
	var gap := entrance()
	var front: Array = unit.call(holes_front + ([[gap.x, gap.y, 0.0, 2.15 + G]] if flats() else []))   # 单元门洞
	if flats():
		_pierced(s, -e * 0.5, -e, -0.5, 0.5, 1.0, back)
		_pierced(s, e * 0.5, e, -0.5, 0.5, 1.0, front)
		s.box(-0.5, 0, -0.5, 0.5, 1, 0.5, LIT, Color.WHITE, {ny = null, pz = null, nz = null})
	else:
		_pierced(s, -e * 0.42, -e, -0.47, 0.47, 0.66, back)
		_pierced(s, e * 0.42, e, -0.47, 0.47, 0.66, front)
		s.box(-0.47, 0, -0.42, 0.47, 0.66, 0.42, LIT, Color.WHITE, {py = null, ny = null, pz = null, nz = null})
		for k: float in [-1.0, 1.0]: s.quad(Vector3(-0.5, 0.62, 0.5 * k), Vector3(0.5, 0.62, 0.5 * k), Vector3(0.5, 1, 0), Vector3(-0.5, 1, 0), Vector3(0, 0.8, 0.6 * k), LIT, Color.WHITE)
		for k: float in [-0.47, 0.47]:
			for p: Vector3 in [Vector3(k, 0.64, -0.42), Vector3(k, 0.64, 0.42), Vector3(k, 0.98, 0)]: s.v(p, Vector3(signf(k), 0, 0), Color.WHITE, LIT)
	var m := s.mesh()
	m.surface_set_material(0, preload("res://资源/楼房.tres"))
	return m

func _facade(found: Dictionary) -> void:
	var depth: float = found.half.y * 2
	var body := Node3D.new()   # 楼自己的坐标：原点在楼底正中
	body.name = "外墙"
	body.rotation.y = 0.0 if e > 0 else PI
	body.position = Vector3(-e * xc, -G, deep / 2)
	add_child(body)
	# 近处用开了洞的墙，远处屋里的东西不画了，换回整面墙
	for far in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = _shell_mesh(far == 0)
		if far == 0: _open_wall = mm
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3(width, tall, depth)), Vector3.ZERO))
		mm.set_instance_color(0, found.color)
		mm.set_instance_custom_data(0, found.data)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		if far: mi.visibility_range_begin = 130 + width / 2
		else: mi.visibility_range_end = 130 + width / 2
		body.add_child(mi)
	var near := Near.new()
	var groups := {}
	var place := Transform3D(Basis.from_scale(Vector3(width, tall, depth)), Vector3.ZERO)
	if not flats():
		near._cottage(groups, place)
		for key in ["屋脊", "烟囱"]:
			var mi := MeshInstance3D.new()
			mi.name = key
			mi.mesh = near.meshes[key]
			mi.transform = groups[key][0]
			mi.visibility_range_end = 160
			body.add_child(mi)
	else:
		# 自己家那几个开间不挑封阳台，别家的和屋顶跟周围的楼一样
		var left := floori(plan.home.bays / 2.0)
		var right: int = plan.home.bays - 1 - left
		if high(): right = maxi(right, 1)
		var mine := range(-left, right + 1).map(func(k: int) -> int: return plan.home.col + int(e) * k)
		if every: mine = [-1, 0, 1].map(func(k: int) -> int: return plan.home.col + k)
		var first := posmod(-seed_shift, 3)
		var mass := MultiMesh.new()
		mass.transform_format = MultiMesh.TRANSFORM_3D
		mass.use_colors = true
		mass.use_custom_data = true
		mass.mesh = near.mass_mesh(func(part: int, n: int) -> bool: return part > 0 and not (part == 2 and (not every or n % 2 == 0) and first + 3 * floori(n / 2.0) in mine))
		mass.instance_count = 1
		mass.set_instance_transform(0, place)
		mass.set_instance_color(0, found.color)
		mass.set_instance_custom_data(0, found.data)
		mass.custom_aabb = AABB(Vector3(-width / 2, 0, -depth / 2), Vector3(width, tall, depth)).grow(20)
		var bulk := MultiMeshInstance3D.new()
		bulk.name = "体块"
		bulk.multimesh = mass
		body.add_child(bulk)
		if not every: near._facade(groups, place, found.data, null, mine)
		var door := Vector3(xc, 0, e * depth / 2)
		for key in groups:
			var list: Array = groups[key].filter(func(t: Transform3D) -> bool:
				return not (absf(t.origin.x - door.x) < h + 0.1 and t.origin.y < fh * 0.95 and absf(t.origin.z - door.z) < 1.2) \
					and not (absf(t.origin.z - door.z) < 0.5 and t.origin.y < 2.4 and t.basis.x.length() > cw * 1.5))
			if list.is_empty(): continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = near.meshes[key]
			mm.instance_count = list.size()
			for i in list.size(): mm.set_instance_transform(i, list[i])
			var mi := MultiMeshInstance3D.new()
			mi.name = key
			mi.multimesh = mm
			mi.visibility_range_end = 160
			body.add_child(mi)
	# 外墙挡人：四面墙，单元门那里空出来
	var s := Shaper.quick()
	var x0 := -h - _left_of() + 0.0
	var x1 := x0 + width * (1.0 if flats() else 0.94)
	var top := tall * (1.0 if flats() else 0.66) - G
	s.col(x0, -G, -T, x1, top, -0.02)
	s.col(x0, -G, -T, x0 + 0.18, top, deep + T)
	s.col(x1 - 0.18, -G, -T, x1, top, deep + T)
	var d := entrance()
	s.col(x0, -G, deep + 0.02, d.x, top, deep + T)
	s.col(d.y, -G, deep + 0.02, x1, top, deep + T)
	s.col(d.x, 2.15, deep + 0.02, d.y, top, deep + T)
	if flats(): s.col(x0, top, -T, x1, top + 0.2, deep + T)
	s.quad(Vector3(0, -5, 0), Vector3(0.01, -5, 0), Vector3(0.01, -5, 0.01), Vector3(0, -5, 0.01), Vector3.DOWN, Shaper.PLAIN, CREAM)
	var walls := s.build("挡")
	add_child(walls)

# 楼的左边沿离客厅开间左边多远
func _left_of() -> float:
	var edge := width * (0.5 if flats() else 0.47)
	return edge + e * xc - h

## 楼（或平房墙身）左右两头，家里坐标
func span() -> Vector2:
	var a := -h - _left_of()
	return Vector2(a, a + width * (1.0 if flats() else 0.94))

## 外门洞的左右
func entrance() -> Vector2:
	if flats(): return Vector2(-h + 0.1 + 0.08, -h + 0.1 + PASS - 0.05)
	return Vector2(-0.5, 0.5)

# ───────── 楼道和楼梯 ─────────
func _label(parent: Node3D, words: String, at: Vector3, yaw: float, size: float, ink := Color("b3342a"), far := 25.0) -> void:
	var l := Label3D.new()
	l.font = FONT
	l.text = words
	l.font_size = 48
	l.pixel_size = size / 48
	l.outline_size = 0
	l.modulate = ink
	l.position = at
	l.rotation.y = yaw
	l.visibility_range_end = far
	parent.add_child(l)

func _lamp(parent: Node3D, at: Vector3, reach := 5.0, energy := 0.9) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = Color("fff0d6")
	l.light_energy = energy
	l.omni_range = reach
	l.distance_fade_enabled = true
	l.distance_fade_begin = 16
	l.distance_fade_length = 6
	l.add_to_group("自管灯")
	parent.add_child(l)
	return l

# 别人家的防盗门，朝 +z 画：门框、冲压门板、猫眼、锁、门垫；verse 是贴不贴春联
func _neighbour(s: Shaper, x: float, z: float, yaw: float, c: Color, verse := true) -> void:
	s.at(x, 0, z, yaw)
	var mat := int(absf(x * 7 + z * 3)) % 3
	Shapes.stamp(s, "防盗门%s" % [[c, verse, mat]], _door_model.bind(c, verse, mat))
	s.pop()

func _door_model(s: Shaper, c: Color, verse: bool, mat: int) -> void:
	var edge := Shaper.dim(c, 0.72)
	for q in [[-0.53, 0.0, -0.45, 2.12], [0.45, 0.0, 0.53, 2.12], [-0.53, 2.04, 0.53, 2.12]]: s.box(q[0], q[1], 0, q[2], q[3], 0.07, Shaper.GLOSS, edge)
	s.box(-0.45, 0.02, 0, 0.45, 2.04, 0.045, Shaper.GLOSS, c)
	s.box(-0.45, 0, 0, 0.45, 0.02, 0.08, Shaper.CHROME, Color("8f9294"))
	for q in [[0.16, 0.80], [1.12, 1.90]]:     # 冲压出来的两块鼓包，外面一圈线
		for e in [[-0.33, q[0], 0.33, q[0] + 0.02], [-0.33, q[1] - 0.02, 0.33, q[1]], [-0.33, q[0], -0.31, q[1]], [0.31, q[0], 0.33, q[1]]]:
			s.box(e[0], e[1], 0.045, e[2], e[3], 0.055, Shaper.GLOSS, Shaper.dim(c, 1.2))
		Shapes.soft_box(s, -0.27, q[0] + 0.06, 0.04, 0.27, q[1] - 0.06, 0.057, 0.008, Shaper.GLOSS, Shaper.dim(c, 1.08))
	s.box(0.345, 0.90, 0.045, 0.415, 1.14, 0.06, Shaper.CHROME, Color("b9a06a"))
	s.tube(Vector3(0.38, 1.06, 0.06), Vector3(0.38, 1.06, 0.105), 0.012, 0.012, 8, Shaper.CHROME, Color("b9a06a"))
	s.tube(Vector3(0.39, 1.06, 0.1), Vector3(0.26, 1.06, 0.1), 0.011, 0.01, 8, Shaper.CHROME, Color("b9a06a"), true)
	s.tube(Vector3(0.38, 0.96, 0.06), Vector3(0.38, 0.96, 0.068), 0.012, 0.012, 10, Shaper.PLAIN, Color("2a2622"), true)
	s.tube(Vector3(0, 1.0, 0.045), Vector3(0, 1.0, 0.054), 0.016, 0.014, 10, Shaper.CHROME, Color("b9a06a"), true)
	for y: float in [0.3, 1.02, 1.74]: s.tube(Vector3(-0.45, y, 0.07), Vector3(-0.45, y + 0.12, 0.07), 0.013, 0.013, 8, Shaper.CHROME, edge, true)
	s.decal(Vector3(0, 1.5, 0.062), 0.3, 0.3, Shaper.AT.fu, "s", PI / 4)
	if verse:
		s.decal(Vector3(-0.60, 1.32, 0.018), 0.13, 0.87, Shaper.AT.couplet_l, "s")
		s.decal(Vector3(0.60, 1.32, 0.018), 0.13, 0.87, Shaper.AT.couplet_r, "s")
		s.decal(Vector3(0, 2.21, 0.018), 0.62, 0.14, Shaper.AT.couplet_top, "s")
	s.box(-0.32, 0.002, 0.12, 0.32, 0.014, 0.52, Shaper.RUG, [Color("6d4038"), Color("4d5a55"), Color("5c5348")][mat])

func _core() -> void:
	var zl: float = plan.d + 0.12
	var zs := deep - RUN - MID         # 楼梯从这里起步
	var X := h - 0.1
	var px := -X + PASS
	var paint := Color("d9d5ca") if high() else Color("d3cdbd")
	var low := GREEN_WALL if not high() else Color("cfc6b6")
	var home: int = plan.home.floor - 1
	light = preload("res://脚本/室内光.gd").new()
	add_child(light)
	# 每层：楼面、墙、别人家的门。头层、顶层、自己家那层各不一样；过道里堆的东西三种轮着来
	var made := {}
	for n in storeys:
		var kind := "%d%d%d%d" % [int(n == 0), int(n == storeys - 1), int(n == home or every), n % 3 if n > 0 else 0]
		var y := n * fh
		if not made.has(kind): made[kind] = _level(n == 0, n == storeys - 1, n == home or every, n % 3, zl, zs, X, px, paint, low)
		var node: Node3D = made[kind].duplicate()
		node.name = "%d层" % (n + 1)
		node.position.y = y
		add_child(node)
		_label(node, "%dF" % (n + 1), Vector3(X - 0.014, 1.98, minf(zs - 0.4, zl + 1.62)) if not high() else Vector3(-X + 0.42, 2.12, zl + 0.012), -PI / 2 if not high() else 0.0, 0.3)
		light.lamp(_lamp(node, Vector3(0, fh - 0.62, (zl + zs) / 2), 5.0, 0.7), 0.5)
		if high(): light.lamp(_lamp(node, Vector3(cw - 0.2, fh - 0.62, zl + LOBBY / 2), 4.0, 0.6), 0.6)
		if n < storeys - 1:
			light.lamp(_lamp(node, Vector3(px + 0.45, fh / 2 + 2.2, deep - 0.42), 3.8, 0.5), 0.3)
			# 半层平台那扇毛玻璃窗透进来的天光
			light.window(Vector3((px + X) / 2, y + fh / 2 + 1.75, deep - 0.25), Vector3(0, -0.35, -1), 5.5, 1.5)
		if high():
			_label(node, "消火栓", Vector3(X + 0.47, 1.49, zl + LOBBY - 0.078), PI, 0.13, Color("f1ece2"), 16)
			for k: float in [-1, 1]: _label(node, "安全出口", Vector3((px + X) / 2, (fh - 0.2) - 0.13, zs - 0.08 + 0.024 * k), 0.0 if k > 0 else PI, 0.085, Color("f4fff6"), 18)
		# 小广告
		_label(node, ["疏通下水", "开锁换锁", "专修暖气"][n % 3], Vector3(-X + 0.014, 1.42 + n % 2 * 0.13, zl + 1.62), PI / 2, 0.075, Color("2b3a5e"), 9)
		_label(node, ["搬家", "办宽带", "收旧家电"][n % 3], Vector3(X - 0.014, 1.5 - n % 2 * 0.1, zl + 1.55) if not high() else Vector3(0.95, 1.5, zl + 0.014), -PI / 2 if not high() else 0.0, 0.07, Color("8c2f28"), 9)
	for kind in made: made[kind].free()
	var right := 3 * h - 0.1 if high() else X
	light.room(AABB(Vector3(-X - 0.1, -G, zl - 0.1), Vector3(right + X + 0.2, storeys * fh + G, deep - zl + 0.12)), Vector3(-0.3, maxi(home, 0) * fh + 1.5, zl + 0.9), 0.27, 0.22, 0.4)
	if every:
		var s := Shaper.quick(77)
		_neighbour(s, 0, zl - 0.09, 0, Color("6a2b1f"), false)
		s.box(-0.54, 0, zl - 0.12, 0.54, 2.1, zl - 0.08, Shaper.METAL, Color("4a2219"))
		s.col(-0.5, 0, zl - 0.12, 0.5, 2.08, zl - 0.02)
		var leaf := s.build("关着的门")
		leaf.visibility_range_end = 40
		for n in storeys:
			var node: Node3D = leaf if n == 0 else leaf.duplicate()
			node.name = "关着的门%d" % (n + 1)
			node.position.y = n * fh
			shut[n + 1] = node
			add_child(node)
	# 楼梯只建一层，其余照搬
	if storeys > 1:
		var s := Shaper.quick(12)
		_flights(s, zs, X, px)
		var one := s.build("楼梯")
		one.visibility_range_end = 60
		for n in storeys - 1:
			var node: Node3D = one if n == 0 else one.duplicate()
			node.position.y = n * fh
			add_child(node)
	# 到这儿为止加进来的层、楼梯、关着的门都在楼里头；外墙和单元门口不算
	for child in get_children():
		if child.name != &"外墙" and child.name != &"挡": light.indoors(child)
	_porch()

func _level(ground: bool, top: bool, mine: bool, mess: int, zl: float, zs: float, X: float, px: float, paint: Color, low: Color) -> Node3D:
	var s := Shaper.quick(31)
	var H := fh - 0.2
	var xr := 3 * h - 0.1 if high() else X
	var zf := deep
	var wall := Shaper.OLD_WALL if not high() else Shaper.PAINT
	var floor_mat := Shaper.TERRAZZO if not high() else Shaper.FLOOR_TILE
	var tile := STONE.lightened(0.12) if not high() else TILE
	var under := {ny = [Shaper.PAINT, Color("e9e6dd")]}     # 楼板底下是刷白的，不是地砖
	# 楼面：平台加旁边的过道，楼梯那块空着
	if ground: s.solid_box(-X - 0.1, -G, zl - 0.12, xr, 0, zf + T, floor_mat, tile)
	else:
		s.solid_box(-X, -0.2, zl - 0.12, X, 0, zs, floor_mat, tile, under)
		s.solid_box(-X, -0.2, zs, px, 0, zf, floor_mat, tile, under)
		if high(): s.solid_box(X, -0.2, zl - 0.12, xr, 0, zl + LOBBY, floor_mat, tile, under)
	if high(): s.box(X - 0.02, -0.01, zl, X + 0.12, 0.006, zl + LOBBY, Shaper.QUARTZ, Color("6d675e"))    # 过门石
	if top: s.box(-X, H, zl, xr, H + 0.05, zf, Shaper.PAINT, Color("e9e6dd"))
	var y1 := fh - 0.2 if not top else H
	# 墙：下半截刷绿漆（高层贴砖），上半截刷白。UV.y 是离地几成高，着色器照着磕漆、画上沿那道线
	var skirt := Color("6c675f") if not high() else Color("7b7266")
	var band := func(p: Vector3, q: Vector3, n: Vector3) -> void:
		p += n * 0.012
		q += n * 0.012
		s.quad(p, q, q + Vector3.UP * 1.2, p + Vector3.UP * 1.2, n, Shaper.WAINSCOT if not high() else Shaper.WALL_TILE, low, PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.DOWN, Vector2.DOWN]))
		p += n * 0.006
		q += n * 0.006
		s.quad(p, q, q + Vector3.UP * 0.11, p + Vector3.UP * 0.11, n, Shaper.TERRAZZO if not high() else Shaper.QUARTZ, skirt)
		s.quad(p + Vector3.UP * 0.11, q + Vector3.UP * 0.11, q + Vector3.UP * 0.11 - n * 0.02, p + Vector3.UP * 0.11 - n * 0.02, Vector3.UP, Shaper.PAINT, skirt)
	var strip := func(ax: float, az: float, bx: float, bz: float, nx: float, nz: float) -> void:
		band.call(Vector3(ax, 0, az), Vector3(bx, 0, bz), Vector3(nx, 0, nz))
	# 靠着各户的那面墙
	if mine: s.wall_x(-X, xr, zl - 0.06, 0.12, 0, y1 + 0.2, [[-0.5, 0.5, 0, 2.08]], wall, paint)
	else: s.wall_x(-X, xr, zl - 0.06, 0.12, 0, y1 + 0.2, [], wall, paint)
	if mine:
		strip.call(-X, zl, -0.56, zl, 0, 1)
		strip.call(0.56, zl, xr, zl, 0, 1)
	else:
		strip.call(-X, zl, xr, zl, 0, 1)
		_neighbour(s, 0, zl, 0, Color("6a2b1f"))
	# 左墙
	s.wall_z(zl, zf, -X - 0.05, 0.1, 0, y1 + 0.2, [], wall, paint)
	strip.call(-X, zl, -X, zf, 1, 0)
	_neighbour(s, -X, zl + 0.72, PI / 2, Color("3f4a52"))
	# 右墙：高层这边开口通电梯厅
	if high():
		s.wall_z(zl, zf, X + 0.05, 0.1, 0, y1 + 0.2, [[zl, zl + LOBBY, 0, 2.5]], wall, paint)
		# 边单元的开间止于山墙，内墙背面退两厘米，避免整列楼层与外立面叠面。
		s.wall_z(zl, zl + LOBBY, xr + 0.04, 0.08, 0, y1 + 0.2, [], wall, paint)
		strip.call(xr, zl, xr, zl + LOBBY, -1, 0)
		_neighbour(s, xr, zl + LOBBY / 2, -PI / 2, Color("5b4634"))
		s.wall_x(X + 0.1, xr, zl + LOBBY + 0.12, 0.24, 0, y1 + 0.2, [[cw - 0.47, cw + 0.47, 0, 2.12]], Shaper.WALL_TILE, Color("d9d2c4"))
		# 门套要包进墙洞里一点，和洞口齐平会跟墙砖叠面；往里顶到层门跟前，不留缝
		for q in [[-0.57, 0.0, -0.462, 2.22], [0.462, 0.0, 0.57, 2.22], [-0.57, 2.112, 0.57, 2.22]]: s.box(cw + q[0], q[1], zl + LOBBY - 0.02, cw + q[2], q[3], zl + LOBBY + 0.249, Shaper.CHROME, Color("a9adb0"))
		s.box(cw - 0.2, 2.28, zl + LOBBY - 0.04, cw + 0.2, 2.44, zl + LOBBY, Shaper.GLOSS, Color("20232a"))
		s.at(X + 0.16, 0, zl + LOBBY)
		Shapes.stamp(s, "消火栓", _hydrant.bind(0.0, 0.0))
		s.pop()
		_exit_sign(s, (px + X) / 2, y1 - 0.02, zs - 0.08)
	else:
		s.wall_z(zl, zf, X + 0.05, 0.1, 0, y1 + 0.2, [], wall, paint)
		_neighbour(s, X, zl + 0.72, -PI / 2, Color("4a3a2c"))
	# 前墙
	var d := entrance()
	s.wall_x(-X, X, zf + 0.0, 0.06, 0, y1 + 0.2, [[d.x, d.y, 0, 2.15]] if ground else [], wall, paint)
	# 过道尽头和半层平台之间的隔墙
	s.wall_z(zf - MID, zf, px + 0.03, 0.06, 0, y1 + 0.2, [], wall, paint)
	# 楼梯间：墙裙跟着梯段斜上去，绕过半层平台
	strip.call(X, zl + LOBBY if high() else zl, X, zs, -1, 0)
	if not ground: strip.call(-X, zf - 0.03, px, zf - 0.03, 0, -1)
	strip.call(px, zf - MID, px, zf - 0.03, -1, 0)
	if not top:
		var m := fh / 2
		band.call(Vector3(X, fh, zs), Vector3(X, m, zf - MID), Vector3.LEFT)
		band.call(Vector3(X, m, zf - MID), Vector3(X, m, zf - 0.03), Vector3.LEFT)
		band.call(Vector3(px + 0.06, m, zf - 0.03), Vector3(X, m, zf - 0.03), Vector3.FORWARD)
		band.call(Vector3(px + 0.06, m, zf - MID), Vector3(px + 0.06, m, zf - 0.03), Vector3.RIGHT)
		_stair_window(s, (px + X) / 2 + 0.1, m, zf - 0.03, minf(0.55, (X - px) / 2 - 0.3))
		# 半层平台墙上的壁灯
		s.box(px + 0.38, m + 2.12, zf - 0.07, px + 0.52, m + 2.26, zf - 0.03, Shaper.PAINT, Color("d8d5cc"))
		Shapes.glow_box(s, px + 0.39, m + 2.05, zf - 0.13, px + 0.51, m + 2.25, zf - 0.07, 1.6, Color("fff1d8"))
	_pipes(s, zl, zs, X, y1 + 0.2)
	if ground:
		var wide := minf(zs + 2.62, deep - 0.75) - zs      # 公告栏能有多宽
		s.at(-X, 0, zs)
		Shapes.stamp(s, "信箱%.3f" % wide, _notices.bind(0.0, 0.0, wide))
		s.pop()
	else:
		s.at(-X, 0, zf)
		if mess == 1: _clutter(s, mess, 0, 0)
		else: Shapes.stamp(s, "杂物%d" % mess, _clutter.bind(mess, 0.0, 0.0))
		s.pop()
	if top:
		# 顶层：楼梯口两边的栏杆
		_rail(s, Vector3(px + 0.05, 0, zs), Vector3((px + X) / 2, 0, zs))
	# 吸顶灯
	for q in [Vector2(0, (zl + zs) / 2)] + ([Vector2(cw - 0.2, zl + LOBBY / 2)] if high() else []):
		s.tube(Vector3(q.x, y1 - 0.035, q.y), Vector3(q.x, y1 + 0.01, q.y), 0.17, 0.17, 20, Shaper.GLOSS, Color("dcdad3"), true)
		Shapes.glow_dome(s, Vector3(q.x, y1 - 0.035, q.y), 0.15, 0.07, 20, 1.6, Color("fff1d8"))
	var node := s.build("层")
	node.visibility_range_end = 60
	return node

# 半层平台的毛玻璃窗：铝合金框、窗台。只在里头有，外墙不动
func _stair_window(s: Shaper, x: float, floor_y: float, z: float, half: float) -> void:
	var y0 := floor_y + 1.32
	var y1 := floor_y + 2.42
	var alu := Color("b9bdbf")
	s.quad(Vector3(x - half, y0, z - 0.012), Vector3(x + half, y0, z - 0.012), Vector3(x + half, y1, z - 0.012), Vector3(x - half, y1, z - 0.012), Vector3.FORWARD, Shaper.FROST, Color.WHITE)
	for q in [[-half - 0.04, y0 - 0.04, -half, y1 + 0.04], [half, y0 - 0.04, half + 0.04, y1 + 0.04], [-0.022, y0, 0.022, y1], [-half, y0 - 0.04, half, y0], [-half, y1, half, y1 + 0.04]]:
		s.box(x + q[0], q[1], z - 0.05, x + q[2], q[3], z, Shaper.CHROME, alu)
	s.box(x - half - 0.08, y0 - 0.075, z - 0.12, x + half + 0.08, y0 - 0.04, z, Shaper.TERRAZZO, STONE)

# 墙上的管线：电表箱、宽带箱、线槽、暖气立管和燃气管
func _pipes(s: Shaper, zl: float, zs: float, X: float, up: float) -> void:
	var z := zl + 0.012
	s.at(-X, 0, zl)
	Shapes.stamp(s, "电表箱", _meters)
	s.pop()
	s.tube(Vector3(-X + 0.39, 1.94, z + 0.04), Vector3(-X + 0.39, up, z + 0.04), 0.018, 0.018, 8, Shaper.PAINT, Color("dedbd2"))
	s.box(X - 0.62, 1.62, zl, X - 0.30, 1.92, z + 0.07, Shaper.PAINT, Color("d9d8d2"))
	s.box(X - 0.60, 1.88, z + 0.07, X - 0.32, 1.885, z + 0.073, Shaper.PLAIN, Color("8d9190"))
	s.box(X - 0.48, 1.92, zl, X - 0.44, up, z + 0.03, Shaper.PAINT, Color("dedbd2"))
	# 顺着左墙顶上走的线槽，分到各家
	s.box(-X, up - 0.36, zl, -X + 0.035, up - 0.30, deep - 0.05, Shaper.PAINT, Color("dedbd2"))
	for i in 2:     # 没进线槽的几根散线，耷拉着
		var y := up - 0.40 - i * 0.012
		var a := Vector3(-X + 0.02, y, zl + 1.5)
		var last := a
		for j in range(1, 7):
			var t := j / 6.0
			var p := Vector3(a.x + 0.004 * i, y - sin(t * PI) * (0.05 + 0.025 * i), lerpf(a.z, deep - 0.2, t))
			s.tube(last, p, 0.004, 0.004, 5, Shaper.PLAIN, [Color("3c3e40"), Color("b9b6ae")][i])
			last = p
	# 墙角两根暖气立管、一根黄的燃气管
	for i in 2: s.tube(Vector3(-X + 0.05, 0, zl + 0.05 + i * 0.075), Vector3(-X + 0.05, up, zl + 0.05 + i * 0.075), 0.02, 0.02, 10, Shaper.PAINT, Color("c9c6bd"))
	if high(): return
	var gas := Color("d3a52c")
	s.tube(Vector3(X - 0.05, 0, zs - 0.12), Vector3(X - 0.05, up, zs - 0.12), 0.019, 0.019, 10, Shaper.GLOSS, gas)
	for y: float in [0.5, 2.0]: s.box(X - 0.075, y, zs - 0.145, X, y + 0.025, zs - 0.095, Shaper.METAL, Color("8a8d8e"))

func _meters(s: Shaper) -> void:
	var z := 0.012
	var grey := Color("a4a9a8")
	s.box(0.14, 1.32, 0, 0.64, 1.94, z + 0.10, Shaper.GLOSS, grey)
	s.box(0.16, 1.34, z + 0.10, 0.62, 1.92, z + 0.108, Shaper.GLOSS, Shaper.dim(grey, 1.12))
	for i in 3:
		var x := 0.20 + i * 0.135
		Fine.front(s, x - 0.006, 1.594, x + 0.116, 1.826, z + 0.106, 0.008, Shaper.GLOSS, Shaper.dim(grey, 0.8), 0.007, 0.004)
		s.box(x, 1.60, z + 0.108, x + 0.11, 1.82, z + 0.112, Shaper.GLOSS, Color("26302f"))
		Fine.turn_z(s, Vector3(x + 0.055, 1.66, z + 0.112), [[0.03, 0], [0.029, 0.002], [0, 0.002]], 20, Shaper.GLOSS, Color("dfe2dc"))
		s.box(x + 0.053, 1.655, z + 0.114, x + 0.057, 1.684, z + 0.1148, Shaper.PLAIN, Color("a8322a"))
		s.box(x + 0.02, 1.73, z + 0.112, x + 0.09, 1.775, z + 0.114, Shaper.PLAIN, Color("a9b59a"))
		s.box(x + 0.015, 1.42, z + 0.108, x + 0.095, 1.53, z + 0.116, Shaper.PLAIN, Color("e4e2da"))
		s.box(x + 0.04, 1.455, z + 0.116, x + 0.07, 1.505, z + 0.13, Shaper.PLAIN, Color("2f3336"))

# 一楼：信箱、公告栏
func _notices(s: Shaper, zs: float, X: float, wide: float) -> void:
	var tin := Color("4a7565")
	s.box(-X, 0.97, zs + 0.06, -X + 0.105, 1.80, zs + 1.42, Shaper.GLOSS, Shaper.dim(tin, 0.7))
	for i in 5:
		for j in 4:
			var y := 1.0 + j * 0.195
			var z := zs + 0.09 + i * 0.262
			s.box(-X + 0.1, y, z, -X + 0.118, y + 0.18, z + 0.245, Shaper.GLOSS, tin)
			s.box(-X + 0.118, y + 0.135, z + 0.04, -X + 0.121, y + 0.15, z + 0.2, Shaper.PLAIN, Color("16201c"))
			s.box(-X + 0.118, y + 0.075, z + 0.085, -X + 0.121, y + 0.11, z + 0.16, Shaper.PLAIN, Color("dfe0d6"))
			s.tube(Vector3(-X + 0.118, y + 0.045, z + 0.122), Vector3(-X + 0.126, y + 0.045, z + 0.122), 0.01, 0.01, 8, Shaper.CHROME, Color("c4c8ca"), true)
	s.quad(Vector3(-X + 0.122, 1.33, zs + 0.40), Vector3(-X + 0.15, 1.36, zs + 0.40), Vector3(-X + 0.15, 1.36, zs + 0.56), Vector3(-X + 0.122, 1.33, zs + 0.56), Vector3(-0.7, 0.7, 0), Shaper.PLAIN, Color("ece8dc"))
	var z0 := zs + 1.62
	var z1 := wide
	s.box(-X, 1.0, z0, -X + 0.02, 1.82, z1, Shaper.CLOTH, Color("5f7f72"))
	for q in [[1.0, z0, 1.03, z1], [1.79, z0, 1.82, z1], [1.0, z0, 1.82, z0 + 0.03], [1.0, z1 - 0.03, 1.82, z1]]: s.box(-X, q[0], q[1], -X + 0.04, q[2], q[3], Shaper.CHROME, Color("b9bdbf"))
	var ink := Color("4a4c50")
	for i in 3:
		var w := (z1 - z0 - 0.16) / 3
		var z := z0 + 0.06 + i * (w + 0.02)
		var y := 1.12 + i % 2 * 0.09
		s.box(-X + 0.02, y, z, -X + 0.0235, y + 0.5, z + w, Shaper.PLAIN, [Color("eeeadf"), Color("e9c9c0"), Color("efe9d2")][i])
		s.box(-X + 0.0235, y + 0.42, z + w * 0.2, -X + 0.0245, y + 0.455, z + w * 0.8, Shaper.PLAIN, Color("a8322a") if i != 1 else ink)
		for k in 7: s.box(-X + 0.0235, y + 0.08 + k * 0.045, z + w * 0.1, -X + 0.0245, y + 0.09 + k * 0.045, z + w * (0.9 if k % 3 else 0.62), Shaper.PLAIN, ink)

# 楼上过道尽头堆的东西，三种轮着来：纸箱花盆、自行车、水桶和旧鞋柜
func _clutter(s: Shaper, mess: int, X: float, zf: float) -> void:
	var z1 := zf - 0.08
	var board := Color("b08c5a")
	match mess:
		0:
			s.solid_box(-X + 0.05, 0, zf - 0.62, -X + 0.55, 0.42, z1, Shaper.PAINT, board)
			s.box(-X + 0.05, 0.421, zf - 0.38, -X + 0.55, 0.423, zf - 0.32, Shaper.GLOSS, Color("c9ab78"))
			s.at(-X + 0.30, 0.423, zf - 0.36, 0.2)
			s.box(-0.19, 0, -0.17, 0.19, 0.3, 0.17, Shaper.PAINT, Color("a07c4c"))
			s.box(-0.03, 0.3, -0.17, 0.03, 0.302, 0.17, Shaper.GLOSS, Color("c9ab78"))
			s.pop()
			var pot := Vector3(-X + 0.78, 0, zf - 0.3)
			s.lathe(pot, [[0, 0], [0.10, 0], [0.145, 0.25], [0.165, 0.25], [0.165, 0.3], [0.14, 0.3], [0.13, 0.25], [0, 0.25]], 18, Shaper.PAINT, Color("a5563a"))
			for i in 9: s.leaf(pot + Vector3.UP * 0.25, Vector3(cos(i * 2.4) * 0.35, 0.9 - 0.05 * i, sin(i * 2.4) * 0.35), 0.5 - 0.02 * i, 0.07, Color("5a7f48"), 0)
		1:
			s.at(-X + 0.24, 0, zf - 0.98)
			Shapes.stamp(s, "自行车", _bicycle)
			s.pop()
		2:
			s.solid_box(-X + 0.03, 0, zf - 1.0, -X + 0.36, 0.86, z1 - 0.1, Shaper.VENEER, Color("8a6440"))
			for i in 2:
				var z := zf - 0.99 + i * 0.41
				s.box(-X + 0.36, 0.06, z, -X + 0.374, 0.82, z + 0.395, Shaper.VENEER, Color("97704a"))
				s.box(-X + 0.374, 0.44, z + (0.33 if i == 0 else 0.04), -X + 0.39, 0.52, z + (0.35 if i == 0 else 0.06), Shaper.CHROME, Color("b9bdbf"))
			for i in 2:
				var o := Vector3(-X + 0.62 + 0.02 * i, 0, zf - 0.28 - i * 0.31)
				s.lathe(o, [[0, 0], [0.13, 0], [0.135, 0.03], [0.135, 0.13], [0.127, 0.145], [0.135, 0.16], [0.135, 0.3], [0.1, 0.37], [0.03, 0.4], [0.028, 0.46]], 18, Shaper.GLOSS, Color("6f9fc4"))
				s.tube(o + Vector3.UP * 0.44, o + Vector3.UP * 0.475, 0.034, 0.034, 12, Shaper.GLOSS, Color("e4e6e6"), true)
			for i in 6: s.box(-X + 0.07, 0.86 + i * 0.012, zf - 0.82, -X + 0.32, 0.871 + i * 0.012, zf - 0.46, Shaper.PLAIN, [Color("cfcac0"), Color("b9b4a8")][i % 2])

# 靠墙停着的旧自行车，顺着过道放
func _bicycle(s: Shaper) -> void:
	var frame := Color("2e4a63")
	var dark := Color("26282a")
	var steel := Color("b4b8ba")
	s.push(Transform3D(Basis(Vector3.BACK, 0.10), Vector3.ZERO))
	s.col(-0.12, 0, -0.85, 0.16, 1.0, 0.85)
	for w: float in [-0.53, 0.53]:
		var o := Vector3(0, 0.33, w)
		for i in 24:
			var a := i * TAU / 24
			var b := (i + 1) * TAU / 24
			var p := Vector3(0, cos(a), sin(a))
			var q := Vector3(0, cos(b), sin(b))
			s.tube(o + p * 0.315, o + q * 0.315, 0.017, 0.017, 6, Shaper.PLAIN, dark)
			s.tube(o + p * 0.29, o + q * 0.29, 0.008, 0.008, 4, Shaper.CHROME, steel)
			if i % 2: s.tube(o, o + p * 0.29, 0.0016, 0.0016, 3, Shaper.CHROME, steel)
		s.tube(o - Vector3.RIGHT * 0.05, o + Vector3.RIGHT * 0.05, 0.02, 0.02, 8, Shaper.CHROME, steel, true)
	var hub := Vector3(0, 0.33, 0.53)
	var crank := Vector3(0, 0.30, 0.08)
	var seat := Vector3(0, 0.80, 0.22)
	var head := Vector3(0, 0.82, -0.34)
	for q in [[crank, seat], [seat, head], [crank, head], [seat, hub], [crank, hub], [head, Vector3(0, 0.33, -0.53)]]: s.tube(q[0], q[1], 0.017, 0.017, 8, Shaper.GLOSS, frame, true)
	s.tube(head, head + Vector3(0, 0.16, 0.05), 0.014, 0.014, 8, Shaper.CHROME, steel, true)
	s.path([Vector3(-0.24, 0.97, -0.16), Vector3(-0.2, 0.98, -0.29), Vector3(0.2, 0.98, -0.29), Vector3(0.24, 0.97, -0.16)], 0.012, 8, Shaper.CHROME, steel)
	for k: float in [-0.24, 0.24]: s.tube(Vector3(k, 0.97, -0.18), Vector3(k, 0.965, -0.08), 0.017, 0.017, 8, Shaper.PLAIN, dark, true)
	s.tube(seat, seat + Vector3(0, 0.1, 0.02), 0.013, 0.013, 8, Shaper.CHROME, steel)
	s.ell(seat + Vector3(0, 0.12, 0.04), Vector3(0.075, 0.035, 0.13), 12, 6, Shaper.GLOSS, dark)
	s.tube(crank - Vector3.RIGHT * 0.05, crank + Vector3.RIGHT * 0.05, 0.075, 0.075, 16, Shaper.CHROME, steel, true)
	s.box(-0.09, 0.62, 0.40, 0.09, 0.635, 0.80, Shaper.METAL, dark)
	s.tube(Vector3(0.05, 0.62, 0.75), hub + Vector3.RIGHT * 0.05, 0.006, 0.006, 5, Shaper.METAL, dark)
	s.pop()

# 消火栓箱：红框、玻璃门、里头盘着的水带
func _hydrant(s: Shaper, x: float, z: float) -> void:
	var red := Color("a92a22")
	var steel := Color("c4c8ca")
	s.box(x + 0.03, 0.75, z - 0.012, x + 0.59, 1.57, z, Shaper.GLOSS, Color("3c2422"))
	for q in [[0.0, 0.72, 0.05, 1.60], [0.57, 0.72, 0.62, 1.60], [0.05, 0.72, 0.57, 0.77], [0.05, 1.38, 0.57, 1.60]]: Shapes.bevel(s, x + q[0], q[1], z - 0.075, x + q[2], q[3], z, 0.006, Shaper.GLOSS, red)
	for q in [[0.05, 0.77, 0.062, 1.38], [0.558, 0.77, 0.57, 1.38], [0.05, 0.77, 0.57, 0.782], [0.05, 1.368, 0.57, 1.38]]: s.box(x + q[0], q[1], z - 0.07, x + q[2], q[3], z - 0.05, Shaper.PLAIN, Color("201716"))
	s.push(Transform3D(Basis(Vector3.UP, PI), Vector3(x + 0.31, 1.09, z - 0.012)))      # 里头盘着的水带、枪头、阀门，朝外看
	for i in 9: Fine.turn_z(s, Vector3.ZERO, [[0.036 + i * 0.0165, 0.008], [0.036 + i * 0.0165, 0.036], [0.0425 + i * 0.0165, 0.04], [0.049 + i * 0.0165, 0.036], [0.049 + i * 0.0165, 0.008]], 28, Shaper.CLOTH, Color("d9d2bd").darkened(0.05 * (i % 2)))
	Fine.turn_z(s, Vector3.ZERO, [[0.036, 0], [0.034, 0.044], [0.012, 0.047], [0, 0.047]], 18, Shaper.GLOSS, red)
	Fine.hose(s, [Vector3(0.1, -0.25, 0.022), Vector3(-0.02, -0.255, 0.022), Vector3(-0.17, -0.265, 0.022)], 0.023, 12, Shaper.CHROME, Color("c9a552"), 0, 0.011)
	Fine.turn_z(s, Vector3(-0.19, 0.2, 0.004), [[0.045, 0], [0.045, 0.022], [0.036, 0.026], [0.034, 0.012], [0.012, 0.012], [0.012, 0.03], [0, 0.031]], 20, Shaper.GLOSS, red)
	s.pop()
	Fine.pull(s, Vector3(x + 0.545, 1.02, z - 0.075), Vector3(x + 0.545, 1.12, z - 0.075), steel, -0.022)
	for y: float in [0.9, 1.24]: Fine.hose(s, [Vector3(x - 0.004, y, z - 0.07), Vector3(x - 0.004, y + 0.07, z - 0.07)], 0.008, 8, Shaper.CHROME, steel)

# 楼梯口顶上的绿色疏散灯牌
func _exit_sign(s: Shaper, x: float, y: float, z: float) -> void:
	s.box(x - 0.19, y - 0.19, z - 0.02, x + 0.19, y - 0.03, z + 0.02, Shaper.GLOSS, Color("d8dad8"))
	for k: float in [-1, 1]:
		Shapes.glow_quad(s, Vector3(x - 0.175, y - 0.178, z + 0.022 * k), Vector3(x + 0.175, y - 0.178, z + 0.022 * k), Vector3(x + 0.175, y - 0.042, z + 0.022 * k), Vector3(x - 0.175, y - 0.042, z + 0.022 * k), Vector3(0, 0, k), 0.9, Color("1f9a55"))
	for q in [-0.12, 0.12]: s.tube(Vector3(x + q, y - 0.03, z), Vector3(x + q, y + 0.03, z), 0.005, 0.005, 6, Shaper.CHROME, Color("b9bdbf"))

func _rail(s: Shaper, a: Vector3, b: Vector3) -> void:
	var n := maxi(2, roundi(Vector2(b.x - a.x, b.z - a.z).length() / 0.16))
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		s.box(p.x - 0.008, p.y, p.z - 0.008, p.x + 0.008, p.y + 0.9, p.z + 0.008, Shaper.GLOSS, Color("3b5a4c") if not high() else Color("4a4f52"))
	# 木扶手：上圆下平，两头各一根立柱顶着圆头
	Fine.hose(s, [a + Vector3.UP * 0.925, b + Vector3.UP * 0.925], 0.031, 14, Shaper.GLOSS, Color("6b3222"))
	s.tube(a + Vector3.UP * 0.89, b + Vector3.UP * 0.89, 0.014, 0.014, 6, Shaper.METAL, Color("2c3a34"))
	for p: Vector3 in [a, b]:
		Fine.turn(s, p, [[0.034, 0], [0.034, 0.012], [0.022, 0.02], [0.02, 0.9], [0.03, 0.915], [0.037, 0.94], [0.03, 0.968], [0.012, 0.982], [0, 0.984]], 16, Shaper.GLOSS, Color("3b5a4c") if not high() else Color("4a4f52"))
	s.tube(a + Vector3.UP * 0.14, b + Vector3.UP * 0.14, 0.009, 0.009, 6, Shaper.GLOSS, Color("3b5a4c") if not high() else Color("4a4f52"))
	# 顺着栏杆挡一道，人不会从梯段边上掉下去
	var mid := (a + b) / 2 + Vector3.UP * 0.5
	var d := b - a
	var basis := Basis.looking_at(-d.normalized(), Vector3.UP)
	# 扶手和两头的立柱另挡一道：下面那块缩短了，跟随镜头会钻进扶手头上
	s.solids.append([Transform3D(basis, (a + b) / 2 + Vector3.UP * 0.925), Vector3(0.07, 0.07, d.length())])
	for p: Vector3 in [a, b]: s.solids.append([Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.49), Vector3(0.07, 0.98, 0.07)])
	# 斜着的挡板两头会朝外倾，缩短一截，免得比看得见的栏杆多伸出去
	s.solids.append([Transform3D(basis, mid), Vector3(0.04, 0.95, d.length() - absf(d.y) / d.length())])

func _flights(s: Shaper, zs: float, X: float, px: float) -> void:
	var a0 := px + 0.05
	var mid := (a0 + X) / 2
	var z1 := deep - MID
	var rise := fh / 16
	var tread := RUN / 8
	var step := STONE
	var edge := Color("4c4a45")      # 防滑条
	for i in 8:
		var y := (i + 1) * rise
		var z := zs + i * tread
		s.box(a0, y - rise, z, mid - 0.04, y, z + tread + 0.02, Shaper.TERRAZZO, step)
		s.box(a0, y - 0.035, z - 0.018, mid - 0.04, y, z + 0.01, Shaper.TERRAZZO, step)
		for k in 2: s.box(a0 + 0.05, y, z + 0.012 + k * 0.024, mid - 0.09, y + 0.003, z + 0.024 + k * 0.024, Shaper.PAINT, edge)
		var yb := fh / 2 + (i + 1) * rise
		var zb := z1 - i * tread
		s.box(mid + 0.04, yb - rise, zb - tread - 0.02, X, yb, zb, Shaper.TERRAZZO, step)
		s.box(mid + 0.04, yb - 0.035, zb - 0.01, X, yb, zb + 0.018, Shaper.TERRAZZO, step)
		for k in 2: s.box(mid + 0.09, yb, zb - 0.024 - k * 0.024, X - 0.05, yb + 0.003, zb - 0.012 - k * 0.024, Shaper.PAINT, edge)
	# 半层平台
	s.box(a0 - 0.02, fh / 2 - 0.16, z1, X, fh / 2, deep, Shaper.TERRAZZO, step, {ny = [Shaper.PAINT, CREAM]})   # 边藏在隔墙里头
	s.col(a0 - 0.05, fh / 2 - 0.16, z1, X, fh / 2, deep)
	# 梯段底面和挡人的斜面
	for q in [[a0, mid - 0.04, zs, 0.0, z1, fh / 2], [mid + 0.04, X, z1, fh / 2, zs, fh]]:
		var p0 := Vector3((q[0] + q[1]) / 2, q[3], q[2])
		var p1 := Vector3((q[0] + q[1]) / 2, q[5], q[4])
		var d := p1 - p0
		var basis := Basis.looking_at(-d.normalized(), Vector3.UP)
		var up := basis.y
		s.solids.append([Transform3D(basis, (p0 + p1) / 2 - up * 0.06), Vector3(q[1] - q[0], 0.12, d.length() + 0.1)])
		var lowq := -up * 0.2
		s.quad(Vector3(q[0], p0.y, p0.z) + lowq, Vector3(q[1], p0.y, p0.z) + lowq, Vector3(q[1], p1.y, p1.z) + lowq, Vector3(q[0], p1.y, p1.z) + lowq, -up, Shaper.PAINT, CREAM)
		for x: float in [q[0] - 0.005, q[1] + 0.005]:  # 梯段侧面，比踏步凸出一点，免得和踏步叠在一个面上闪
			s.quad(Vector3(x, p0.y, p0.z) + lowq, Vector3(x, p1.y, p1.z) + lowq, Vector3(x, p1.y, p1.z), Vector3(x, p0.y, p0.z), Vector3(-1 if x < q[0] else 1, 0, 0), Shaper.PAINT, CREAM)
	_rail(s, Vector3(px + 0.02, 0.05, zs + 0.05), Vector3(px + 0.02, fh / 2, z1))
	_rail(s, Vector3(mid, fh / 2, z1), Vector3(mid, fh, zs))

# 单元门：门套、雨棚、台阶、灯和牌子
func _porch() -> void:
	var s := Shaper.quick(8)
	var d := entrance()
	var z := deep + T
	var frame := Color("8b8f8c") if high() else Color("a9a294")
	s.wall_x(-h, h, z + 0.05, 0.1, -G, 2.72, [[d.x, d.y, -G, 2.15]], Shaper.QUARTZ if high() else Shaper.CONCRETE, frame)
	s.box(d.x, 0, deep - 0.02, d.x + 0.02, 2.15, z, Shaper.METAL, frame)
	s.box(d.y - 0.02, 0, deep - 0.02, d.y, 2.15, z, Shaper.METAL, frame)
	s.solid_box(-h, 2.5, z, h, 2.64, z + 1.35, Shaper.CONCRETE, Color("b9b3a5"))
	s.solid_box(d.x - 0.3, -G - 0.1, z, d.y + 0.3, -0.02, z + 0.9, Shaper.CONCRETE, Color("aaa598"))
	s.box((d.x + d.y) / 2 - 0.12, 2.42, z + 0.5, (d.x + d.y) / 2 + 0.12, 2.5, z + 0.74, Shaper.GLOW, Color("ffe6b8"))
	var face := z + 0.1
	for x: float in [d.x - 0.09, d.y + 0.09]: s.box(x - 0.09, -G, face, x + 0.09, 2.5, face + 0.12, Shaper.WALL_TILE, Color("8c6a56"))
	s.box(-h - 0.04, 2.64, z, h + 0.04, 2.7, z + 1.41, Shaper.CONCRETE, Color("d5cfc2"))
	s.box(-h, 2.46, z + 1.31, h, 2.52, z + 1.37, Shaper.METAL, Color("3a4148"))
	for x: float in [d.x - 0.26, d.y + 0.26]:      # 门口两边的扶手、撑雨棚的管子
		s.path([Vector3(x, 0.95, face), Vector3(x, 0.95, z + 0.82), Vector3(x, -G, z + 0.86)], 0.022, 8, Shaper.CHROME, Color("b9bfc3"))
	for x: float in [-h + 0.06, h - 0.06]: s.tube(Vector3(x, -G, z + 1.28), Vector3(x, 2.5, z + 1.28), 0.04, 0.04, 10, Shaper.CHROME, Color("b9bfc3"))
	var bx := d.y + 0.42      # 空墙上：门禁、信报箱、通知栏
	s.box(d.y + 0.21, 1.2, face, d.y + 0.35, 1.58, face + 0.04, Shaper.GLOSS, Color("2b3036"))
	for i in 4: s.box(d.y + 0.24, 1.25 + i * 0.06, face + 0.04, d.y + 0.32, 1.285 + i * 0.06, face + 0.046, Shaper.PLAIN, Color("c4c8ca"))
	for i in 4:
		for j in 4: s.box(bx + j * 0.21, 0.72 + i * 0.2, face, bx + 0.195 + j * 0.21, 0.905 + i * 0.2, face + 0.11, Shaper.GLOSS, Color("3f7566"))
	add_child(s.build("单元门口"))
	var leaf := Shaper.quick(9)
	var w := d.y - d.x - 0.04
	leaf.leaf_glass(w, 2.12, Color("3f6a58") if not high() else Color("5b5f63"))
	var door := leaf.build_door("单元门", w, 2.12, -95)
	door.position = Vector3(d.x + 0.02, 0, z - 0.06)
	add_child(door)
	var col: int = plan.home.col
	_label(self, "%d 单元" % (col / (5 if high() else 3) + 1), Vector3((d.x + d.y) / 2 + 1.55, 1.95, z + 0.11), 0, 0.34, Color("b3342a"), 60)
	_lamp(self, Vector3((d.x + d.y) / 2, 2.3, z + 0.7), 5.5, 1.0)
	gate.position = Vector3((d.x + d.y) / 2, 0.1, z + 2.6)
	gate.rotation.y = PI  # 朝外

# ───────── 电梯 ─────────
func _sound(nm: String, file: String, db: float) -> AudioStreamPlayer3D:
	var a := AudioStreamPlayer3D.new()
	a.name = nm
	a.stream = load("res://资源/声音/%s.wav" % file)
	a.volume_db = db
	a.max_distance = 14.0
	return a

func _solid(nm: String, layer: int, boxes: Array, body: StaticBody3D = null) -> StaticBody3D:
	if body == null: body = StaticBody3D.new()
	body.name = nm
	body.collision_layer = layer
	body.collision_mask = 0
	for q in boxes:
		var cs := CollisionShape3D.new()
		cs.name = "形状"
		var bs := BoxShape3D.new()
		bs.size = Vector3(q[3] - q[0], q[4] - q[1], q[5] - q[2])
		cs.shape = bs
		cs.position = Vector3(q[0] + q[3], q[1] + q[4], q[2] + q[5]) / 2
		body.add_child(cs, true)
	return body

func _lift_doors(nm: String, z: float, of: String) -> Node3D:
	var n := Node3D.new()
	n.name = nm
	for side in ["左", "右"]:
		var mi := MeshInstance3D.new()
		mi.name = side
		mi.mesh = load("res://资源/网格/城家_%s%s.res" % [of, side])
		mi.visibility_range_end = 60
		n.add_child(mi)
	n.add_child(_solid("挡", 1, [[-0.5, 0, z - 0.03, 0.5, 2.12, z + 0.03]]))
	return n

func _button(parent: Node3D, nm: String, words: String, stop: int, at: Vector3, yaw: float, mark: String) -> void:
	var b := LiftButton.new()
	_solid(nm, 2, [[-0.045, -0.045, -0.02, 0.045, 0.045, 0.02]], b)
	b.text = words
	b.stop = stop
	b.lift = lift
	b.position = at
	b.rotation.y = yaw
	var s := Shaper.quick()
	s.tube(Vector3.ZERO, Vector3(0, 0, 0.012), 0.034, 0.032, 16, Shaper.CHROME, Color("d2d5d8"), true)
	var mi := s.build("面")
	mi.visibility_range_end = 12
	b.add_child(mi)
	_label(b, mark, Vector3(0, 0, 0.014), 0, 0.036, Color("23262c"), 5)
	b.add_child(_sound("声音", "click", -10))
	parent.add_child(b)

func _screen(at: Vector3, yaw: float, size: int, nm := "楼层显示") -> Label3D:
	var l := Label3D.new()
	l.name = nm
	l.text = "1"
	l.font = FONT
	l.font_size = size
	l.pixel_size = 0.001
	l.modulate = Color(1.0, 0.45, 0.16)
	l.outline_size = 0
	l.position = at
	l.rotation.y = yaw
	l.visibility_range_end = 20
	return l

# 用城市的家那部电梯的脚本和零件，每层都停
func _lift() -> void:
	lift = Lift.new()
	lift.name = "电梯"
	lift.position = Vector3(cw, 0, plan.d + 0.12 + LOBBY + 0.12 + 0.99)
	var stops: Array[float] = []
	var floors: Array[int] = []
	for n in storeys:
		stops.append(n * fh)
		floors.append(n + 1)
	lift.stops = stops
	lift.floors = floors
	lift.floor_height = fh
	lift.max_speed = 3.0
	var car := _solid("轿厢", 1, [[-0.9, -0.1, -0.86, 0.9, 0, 0.8], [-0.9, 2.3, -0.86, 0.9, 2.4, 0.8], [-0.9, 0, 0.75, 0.9, 2.3, 0.85], [-0.95, 0, -0.8, -0.85, 2.3, 0.8],
		[0.85, 0, -0.8, 0.95, 2.3, 0.8], [-0.9, 0, -0.78, -0.47, 2.3, -0.74], [0.47, 0, -0.78, 0.9, 2.3, -0.74]])
	lift.add_child(car)
	var cabin := MeshInstance3D.new()
	cabin.mesh = load("res://资源/网格/城家_轿厢.res")
	car.add_child(cabin)
	var glow := MeshInstance3D.new()
	glow.mesh = load("res://资源/网格/城家_轿厢灯.res")
	car.add_child(glow)
	_lamp(car, Vector3(0, 2.1, 0.05), 3.2)
	car.add_child(_lift_doors("轿门", -0.80, "轿门"))
	car.add_child(_sound("运行声", "lift", -9))
	car.add_child(_sound("到站声", "ding", -8))
	car.add_child(_screen(Vector3(0.828, 1.52, -0.53), -PI / 2, 78))
	car.add_child(_screen(Vector3(0, 2.2, -0.733), 0, 78, "楼层显示2"))
	# 选层：一排三个，从下往上数
	var plate := Shaper.quick()
	plate.box(0.825, 0.62, -0.68, 0.84, 1.66, -0.36, Shaper.CHROME, Color("c4c8ca"))
	car.add_child(plate.build("按键板"))
	var gap := minf(0.085, 0.72 / ceilf(storeys / 3.0))
	for n in storeys:
		_button(car, "按钮%d" % (n + 1), "按 %d 层" % (n + 1) + ("　回家" if n + 1 == plan.home.floor else ""), n, Vector3(0.823, 0.70 + n / 3 * gap, -0.43 - n % 3 * 0.095), -PI / 2, str(n + 1))
	for n in storeys:
		var hall := _lift_doors("层门%d" % (n + 1), -0.845, "层门1")
		hall.position.y = stops[n]
		lift.add_child(hall)
		hall.add_child(_screen(Vector3(0, 2.36, -1.16), PI, 110))
		_button(hall, "叫梯", "叫电梯", n, Vector3(0.75, 1.05, -1.125), PI, "▲" if n == 0 else "▼")
	add_child(lift)
	light.indoors(lift)

# ───────── 平房的院子、别墅的花园 ─────────
func _yard() -> void:
	var villa: bool = plan.home.kind == "别墅"
	var s := Shaper.quick(44)
	var z0 := deep + T
	var a: float = plan.x0 - 0.1
	var b: float = plan.x1 + 0.1
	var z1 := z0 + (4.7 if villa else 3.3)
	var wall_h := 1.0 if villa else 1.9
	var brick := Color("c9bfae") if villa else Color("a4694f")
	var mat := Shaper.PLASTER if villa else Shaper.BRICK
	s.box(a, -G, z0, b, -0.03, z1, Shaper.PAVE if not villa else Shaper.PLAIN, Color("8f8a80") if not villa else Color("55713c"))
	s.col(a, -G - 0.3, z0, b, -0.03, z1)
	var gw := 0.6 if not villa else 0.75
	s.wall_x(a, b, z1, 0.2, -G, wall_h, [[-gw, gw, -G, wall_h]] if not villa else [[-gw, gw, -G, wall_h], [b - 3.4, b - 0.5, -G, wall_h]], mat, brick)
	s.wall_z(z0, z1, a, 0.2, -G, wall_h, [], mat, brick)
	s.wall_z(z0, z1, b, 0.2, -G, wall_h, [], mat, brick)
	s.cap(a - 0.14, z1 - 0.14, -gw, z1 + 0.14, wall_h)
	s.cap(gw, z1 - 0.14, b + 0.14 if not villa else b - 3.4, z1 + 0.14, wall_h)
	for x: float in [-gw - 0.16, gw + 0.16]:
		s.solid_box(x - 0.17, -G, z1 - 0.17, x + 0.17, wall_h + 0.45, z1 + 0.17, mat, brick)
		s.box(x - 0.22, wall_h + 0.45, z1 - 0.22, x + 0.22, wall_h + 0.55, z1 + 0.22, Shaper.CONCRETE, Color("b9b3a5"))
	# 门口的台阶、雨棚
	s.solid_box(-0.95, -G - 0.05, z0, 0.95, -0.01, z0 + 0.8, Shaper.CONCRETE, Color("b3ada0"))
	s.wall_x(-h, h, z0 + 0.04, 0.08, -G, 2.7, [[-0.5, 0.5, -G, 2.1]], Shaper.QUARTZ if villa else Shaper.PLASTER, Color("d8d0c0"))
	s.solid_box(-1.2, 2.45, z0, 1.2, 2.56, z0 + 1.15, Shaper.WOOD if villa else Shaper.CORRUGATED, Color("6b4630") if villa else Color("4e6f92"))
	if villa: _garden(s, a, b, z0, z1)
	else: _courtyard(s, a, b, z0, z1)
	var yard := s.build("院子")
	yard.visibility_range_end = 220
	add_child(yard)
	var leaf := Shaper.quick(45)
	if villa: leaf.leaf_fence(gw * 2, 1.15)
	else: leaf.leaf_gate(gw * 2, 1.95, true)
	var door := leaf.build_door("院门", gw * 2, 1.15 if villa else 1.95, 95)
	door.position = Vector3(-gw, -0.08, z1)
	add_child(door)
	_lamp(self, Vector3(0.9, 2.25, z0 + 0.5), 6, 1.1)
	gate.position = Vector3(0, 0.1, z1 + 1.6)
	gate.rotation.y = PI

func _courtyard(s: Shaper, a: float, b: float, z0: float, z1: float) -> void:
	# 煤棚、水龙头、晾衣绳、菜畦、三轮车棚
	s.solid_box(a + 0.15, -G, z1 - 1.1, a + 1.7, 0.75, z1 - 0.15, Shaper.BRICK, Color("96604a"))
	s.ell(Vector3(a + 0.92, 0.72, z1 - 0.62), Vector3(0.68, 0.3, 0.4), 12, 6, Shaper.SOIL, Color("1d1c1e"), 0.1)
	s.tube(Vector3(b - 0.5, -G, z0 + 0.4), Vector3(b - 0.5, 0.75, z0 + 0.4), 0.03, 0.03, 8, Shaper.METAL, Color("7c8286"))
	s.tube(Vector3(b - 0.5, 0.75, z0 + 0.4), Vector3(b - 0.5, 0.7, z0 + 0.6), 0.025, 0.025, 8, Shaper.METAL, Color("b08a3c"))
	s.lathe(Vector3(b - 0.5, -0.03, z0 + 0.65), [[0.2, 0.0], [0.27, 0.18]], 16, Shaper.CERAMIC, Color("8a4d38"))
	for x: float in [1.4, b - 0.9]: s.tube(Vector3(x, -G, z0 + 1.7), Vector3(x, 1.9, z0 + 1.7), 0.025, 0.025, 8, Shaper.METAL, Color("7c8286"))
	s.tube(Vector3(1.4, 1.85, z0 + 1.7), Vector3(b - 0.9, 1.85, z0 + 1.7), 0.006, 0.006, 4, Shaper.METAL, Color("d8d8d8"))
	for i in 3:
		var x := 1.7 + i * 0.75
		if x + 0.5 > b - 0.9: break
		s.quad(Vector3(x, 1.1, z0 + 1.7), Vector3(x + 0.55, 1.1, z0 + 1.72), Vector3(x + 0.55, 1.85, z0 + 1.7), Vector3(x, 1.85, z0 + 1.7), Vector3.BACK, Shaper.CLOTH, [Color("7a98b8"), Color("d9c9a8"), Color("b45a50")][i])
	s.box(1.3, -0.03, z1 - 1.0, b - 0.3, 0.05, z1 - 0.2, Shaper.SOIL, Shaper.C.soil)
	for i in int((b - 1.8) / 0.4): s.cabbage(1.5 + i * 0.4, z1 - 0.6)

func _garden(s: Shaper, a: float, b: float, z0: float, z1: float) -> void:
	# 石板路、花境、车棚和自家的车、庭院灯、户外桌椅
	for i in 5: s.box(-0.6, -0.03, z0 + 0.95 + i * 0.75, 0.6, 0.0, z0 + 1.55 + i * 0.75, Shaper.PAVE, Color("b7b0a2"))
	s.box(b - 3.4, -0.03, z0, b - 0.4, 0.0, z1 + 0.1, Shaper.CONCRETE, Color("a29d92"))
	for x: float in [b - 3.45, b - 0.3]:
		for z: float in [z0 + 0.3, z1 - 0.35]: s.solid_box(x - 0.06, -G, z - 0.06, x + 0.06, 2.4, z + 0.06, Shaper.METAL, Color("4a4f55"))
	s.box(b - 3.6, 2.4, z0 + 0.05, b - 0.15, 2.5, z1 - 0.1, Shaper.METAL, Color("5b6168"))
	for i in int((-1.2 - a) / 0.55):
		var x := a + 0.5 + i * 0.55
		s.bush(x, z1 - 0.5, 0.33, 0.62, 26, Color("4f7d42"), 5, [Color("d86a78"), Color("e8c04a"), Color("c98ad0")][i % 3], 0.045)
	for x: float in [-1.15, 1.15]:
		s.tube(Vector3(x, -G, z1 - 0.8), Vector3(x, 0.75, z1 - 0.8), 0.035, 0.03, 8, Shaper.METAL, Color("2f3438"))
		s.box(x - 0.09, 0.75, z1 - 0.89, x + 0.09, 0.97, z1 - 0.71, Shaper.GLOW, Color("ffe0a8"))
	var t := a + 2.2
	s.solid_box(t - 0.42, 0.62, z0 + 1.6, t + 0.42, 0.68, z0 + 2.4, Shaper.WOOD, Color("9a6b45"))
	s.tube(Vector3(t, -G, z0 + 2.0), Vector3(t, 0.62, z0 + 2.0), 0.05, 0.05, 8, Shaper.METAL, Color("4a4f55"))
	for q in [-0.85, 0.85]: s.solid_box(t + q - 0.22, -G, z0 + 1.78, t + q + 0.22, 0.42, z0 + 2.22, Shaper.WOOD, Color("9a6b45"))
	var car := MeshInstance3D.new()
	car.name = "自家的车"
	car.mesh = Models.car(Color("23303f"), false)
	car.position = Vector3(b - 1.9, 0.0, z0 + 2.3)
	car.rotation.y = PI
	car.visibility_range_end = 220
	add_child(car)
	add_child(_solid("车挡", 1, [[b - 2.8, 0, z0 + 0.15, b - 1.0, 1.4, z0 + 4.5]]))
