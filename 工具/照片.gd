extends SceneTree
# 照着六张夜景照片改自家两个院子：南房、共墙和铁栅门、院里的树、西院的棚子。
#   Godot --path . --headless --script res://工具/照片.gd
# 直接改 场景/东院.tscn 和 场景/西院.tscn：只换下面点到名字的东西，别的原样留着，可以反复跑。
# 用 工具/build.gd 重做过院子以后，要再跑一遍它。
# 坐标是院子自己的：x 向东，z 向南，原点在共墙正中。

const S := preload("res://工具/造型.gd")
const BRICK_OLD := Color("a5887a")   # 南房的旧砖，发灰
const CEMENT := Color("a39c8c")
const YELLOW := Color("cfa024")      # 黄漆门
const PALE := Color("c9b98a")        # 掉了漆的老木门
const BARK := Color("5a4a3c")
const STICK := Color("7d684f")
const RUST := Color("a79c86")        # 旧石棉瓦

var yard: Node3D
var first := true  # 第一次改这个场景；东西只挪一次

func _initialize() -> void:
	for q in [["东院", _east], ["西院", _west]]:
		var path := "res://场景/%s.tscn" % q[0]
		yard = load(path).instantiate(PackedScene.GEN_EDIT_STATE_MAIN)
		first = not yard.has_meta("zhaopian")
		q[1].call()
		yard.set_meta("zhaopian", true)
		var ps := PackedScene.new()
		ps.pack(yard)
		print("保存 ", q[0], " ", error_string(ResourceSaver.save(ps, path)))
		yard.free()
	quit()

# ───────── 摆放 ─────────
func _drop(path: String) -> void:
	var n := yard.get_node_or_null(path)
	if n: n.free()

func _own(n: Node) -> void:
	n.owner = yard
	for c in n.get_children(): _own(c)

func _parent(path: String) -> Node:
	if path == "": return yard
	var n := yard.get_node_or_null(path)
	if n == null:
		n = Node3D.new()
		n.name = path.get_file()
		_parent(path.get_base_dir()).add_child(n)
		n.owner = yard
	return n

func _save(m: ArrayMesh, nm: String) -> ArrayMesh:
	var p := "res://资源/网格/照片_%s.res" % nm
	ResourceSaver.save(m, p, ResourceSaver.FLAG_COMPRESS)
	m.take_over_path(p)
	return m

func _put(path: String, s: Shaper) -> MeshInstance3D:
	_drop(path)
	var mi := s.build(path.get_file())
	mi.mesh = _save(mi.mesh, yard.name + "_" + path.replace("/", "_"))
	_parent(path.get_base_dir()).add_child(mi)
	_own(mi)
	return mi

func _move(path: String, p: Vector3) -> void:
	var n := yard.get_node_or_null(path) as Node3D
	if n: n.position = p
	else: push_warning("没有 " + path)

## 门：s 里门扇画在 0..w；right 为真时铰链在右边
func _door(path: String, title: String, p: Vector3, yaw: float, w: float, h: float, angle: float, s: Shaper, right := false, open := false, hinge := 0.05, gap := 0.008) -> Door:
	_drop(path)
	var d := s.build_door(title, w, h, angle)
	d.name = path.get_file()
	d.position = p
	d.rotation.y = deg_to_rad(yaw)
	d.is_open = open
	d.hinge = hinge
	d.gap = gap
	var mi: MeshInstance3D = d.get_node("门扇")
	mi.mesh = _save(mi.mesh, yard.name + "_" + path.replace("/", "_"))
	if right:
		mi.position.x = -w
		d.get_node("形状").position.x = -w / 2
		d.get_node("声音").position.x = -w / 2
	_parent(path.get_base_dir()).add_child(d)
	_own(d)
	return d

func _pair(a: Door, b: Door) -> void:
	a.other_leaf = b
	b.other_leaf = a

func _zone(nm: String, x0: float, x1: float, z0: float, z1: float) -> void:
	var a := yard.get_node("地名/" + nm) as Area3D
	a.position = Vector3((x0 + x1) / 2, 1.6, (z0 + z1) / 2)
	var b := BoxShape3D.new()
	b.size = Vector3(x1 - x0, 4.4, z1 - z0)
	(a.get_child(0) as CollisionShape3D).shape = b

# ───────── 零件 ─────────
## 竖拼的木板门，每块板颜色深浅不同；worn 越大漆掉得越多
func _planks(w: float, h: float, n: int, c: Color, worn: float, battens: Array) -> Shaper:
	var s := Shaper.new(int(w * 1000) + n)
	for i in n:
		var k := s.vary(c.lerp(PALE, s.rnd(0, worn)), 0.08)
		s.box(w * i / n + 0.004, 0, -0.02, w * (i + 1) / n - 0.004, h, 0.02, S.WOOD, k)
	for y: float in battens:
		for z: float in [-0.045, 0.02]: s.box(0.02, y - 0.05, z, w - 0.02, y + 0.05, z + 0.025, S.WOOD, S.dim(c.lerp(PALE, worn * 0.4), 0.85))
	return s

func _latch(s: Shaper, x: float, y: float) -> void:
	for z: float in [-0.06, 0.04]: s.box(x - 0.025, y - 0.09, z, x + 0.025, y + 0.09, z + 0.02, S.METAL, S.C.black)

func _log(s: Shaper, a: Vector3, b: Vector3, r: float, c := STICK) -> void:
	s.tube(a, b, r, r * s.rnd(0.75, 1.0), 7, S.WOOD, s.vary(c, 0.18), true, S.WOOD, S.C.wood_light)

## 横着码起来的木头墙
func _log_wall(s: Shaper, a: Vector3, b: Vector3, h: float, r := 0.075) -> void:
	var dir := (b - a).normalized()
	var side := dir.cross(Vector3.UP)
	for i in int(h / (r * 1.8)):
		var o := side * s.rnd(-0.03, 0.03) + Vector3.UP * (r + i * r * 1.8)
		_log(s, a + o - dir * s.rnd(0, 0.15), b + o, r * s.rnd(0.85, 1.15), Color("6b5a47"))
	s.col(minf(a.x, b.x) - r, 0, minf(a.z, b.z) - r, maxf(a.x, b.x) + r, h, maxf(a.z, b.z) + r)

## 柴棍篱笆：高高低低插一排，两道横杆
func _sticks(s: Shaper, a: Vector3, b: Vector3, h: float, step := 0.13) -> void:
	var n := ceili(a.distance_to(b) / step)
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		var lean := Vector3(s.rnd(-0.08, 0.08), 0, s.rnd(-0.08, 0.08))
		var r := s.rnd(0.014, 0.032)
		s.tube(p, p + lean + Vector3.UP * h * s.rnd(0.78, 1.22), r, r * 0.6, 5, S.WOOD, s.vary(STICK, 0.28), true)
	for y: float in [0.35, 0.75]: s.tube(a + Vector3.UP * h * y, b + Vector3.UP * h * (y + 0.04), 0.022, 0.018, 5, S.WOOD, STICK, true)
	s.col(minf(a.x, b.x) - 0.05, 0, minf(a.z, b.z) - 0.05, maxf(a.x, b.x) + 0.05, h, maxf(a.z, b.z) + 0.05)

## 垂下来的电线
func _wire(s: Shaper, a: Vector3, b: Vector3, sag: float) -> void:
	var pts := []
	for i in 13:
		var t := i / 12.0
		pts.append(a.lerp(b, t) - Vector3.UP * sag * 4 * t * (1 - t))
	s.path(pts, 0.008, 3, S.PLAIN, Color("1a1a1c"))

## 靠墙立着的铁锹：a 是锹头着地处，b 是木把顶端，side 是锹头的宽向
func _shovel(s: Shaper, a: Vector3, b: Vector3, side: Vector3, c := Color("8d8f8c")) -> void:
	var d := (b - a).normalized()
	s.tube(a + d * 0.25, b, 0.016, 0.014, 6, S.WOOD, S.C.wood_light, true)
	var n := side.cross(d).normalized() * 0.006
	var e := a + d * 0.3
	s.hexa([a - side * 0.11 - n, a + side * 0.11 - n, a + side * 0.11 + n, a - side * 0.11 + n,
		e - side * 0.12 - n, e + side * 0.12 - n, e + side * 0.12 + n, e - side * 0.12 + n], S.METAL, c)

## 院里的老树：树干低矮、枝条铺得很开。枝干和叶子是两个网格，把“叶子”藏起来就是照片里冬天的样子
func _tree(path: String, p: Vector3, h: float, stems: int, seed: int, leaf_color: Color) -> void:
	var s := Shaper.new(seed)
	var f := Shaper.new(seed + 1)
	var k := h / 6.5
	for i in stems:
		var a := i * TAU / stems + s.rnd(0, 1)
		var lean := Vector3(cos(a), 0, sin(a)) * (0.32 if stems > 1 else 0.06)
		_branch(s, f, p + lean * 0.3, (Vector3.UP + lean).normalized(), 1.6 * k, (0.19 if stems == 1 else 0.11) * k, 0, leaf_color, p)
	if yard.name == "东院":
		for i in 7:
			var radial := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/7+s.rnd(-0.21,0.21))
			var knuckle := p+radial*0.22*k+Vector3.UP*0.046
			s.tube(p+Vector3.UP*0.24*k,knuckle,0.105*k,0.067*k,10,S.WOOD,BARK)
			s.tube(knuckle,p+radial*s.rnd(0.41,0.69)*k,0.067*k,0.013*k,8,S.WOOD,BARK)
	s.col(p.x - 0.16, 0, p.z - 0.16, p.x + 0.16, 1.9, p.z + 0.16)
	_drop(path)
	_put(path + "/枝干", s)
	_put(path + "/叶子", f)

func _branch(s: Shaper, f: Shaper, p: Vector3, d: Vector3, l: float, r: float, depth: int, c: Color, trunk: Vector3) -> void:
	var cuts := 3 if depth < 3 else 2
	var r1 := r * (0.8 if depth < 2 else 0.6)
	for i in cuts:
		var e := p + d * l / cuts
		s.tube(p, e, lerpf(r, r1, float(i) / cuts), lerpf(r, r1, float(i + 1) / cuts), [14, 10, 7, 4, 3, 3][depth] if yard.name == "东院" else [9, 7, 6, 4, 3, 3][depth], S.WOOD, s.vary(BARK, 0.08))
		if depth >= 4:
			for j in (2 if depth == 4 else 4):
				var a := f.rnd(0, TAU)
				var origin := p.lerp(e, f.rf())
				var direction := Vector3(cos(a), f.rnd(-0.9, 0.25), sin(a))
				if yard.name == "东院":
					# 冠内老叶偏暗，枝梢新叶更黄绿。
					var outer := smoothstep(0.55,2.15,Vector2(p.x-trunk.x,p.z-trunk.z).length())
					var tint := c.lerp(Color("839342"),outer*0.62).darkened(0.21*(1.0-outer))
					f.leaf(origin,direction,f.rnd(0.125,0.211),f.rnd(0.078,0.14),f.vary(tint,0.21),0.35,2)
				else:
					f.leaf(origin,direction,f.rnd(0.16,0.25),f.rnd(0.13,0.2),f.vary(c,0.25),0.35,1)
		p = e
		d = (d + Vector3(s.rnd(-0.16, 0.16), s.rnd(-0.06, 0.14), s.rnd(-0.16, 0.16))).normalized()
	if depth == 5: return
	var n: int = [5, 4, 4, 3, 3][depth]
	var out := Vector3(p.x - trunk.x, 0, p.z - trunk.z)
	var turn := s.rnd(0, TAU)
	var q := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
	for i in n:
		var a := turn + i * TAU / n + s.rnd(-0.4, 0.4)
		var open := s.rnd(0.6, 1.2) if depth == 0 else s.rnd(0.35, 0.95)
		var nd := (d * cos(open) + (q * cos(a) + q.cross(d) * sin(a)) * sin(open) + out.limit_length(1) * 0.16 + Vector3.UP * 0.10).normalized()
		_branch(s, f, p, nd, l * s.rnd(0.68, 0.9), r1 * (0.68 if depth else 0.6), depth + 1, c, trunk)

# ═════════ 东院 ═════════
const ROOF_Z := 9.42

static func _top(z: float) -> float:  # 南房屋面在 z 处的高度
	return 2.80 + (z - ROOF_Z) * 0.1455

func _east() -> void:
	_south_house()
	_cold_room()
	_straw_room()
	_main_gate()
	_grain_room()
	_shared_wall()
	_east_paths()
	_east_trees()

func _east_trees() -> void:
	var green := Color("466535")
	_tree("老树", Vector3(0.8, 0, 2.1), 6.5, 1, 11, green)
	_tree("小树", Vector3(0.7, 0, -1.2), 4.4, 2, 29, green)

## 隔墙、山墙：顶上跟着屋面斜
func _cross_wall(s: Shaper, x: float, c: Color) -> void:
	var a := x - 0.12
	var b := x + 0.12
	var h0 := _top(10.0) - 0.11
	var h1 := _top(14.0) - 0.11
	s.hexa([Vector3(a, 0, 10), Vector3(b, 0, 10), Vector3(b, 0, 14), Vector3(a, 0, 14),
		Vector3(a, h0, 10), Vector3(b, h0, 10), Vector3(b, h1, 14), Vector3(a, h1, 14)], S.BRICK, c)
	s.col(a, 0, 10, b, 2.75, 14)

# 一长排南房，从西到东：小屋、草房（带窗）、凉房、大门的门洞；门洞东边还有一间粮房，见 _grain_room
func _south_house() -> void:
	for p in ["凉房/房屋", "车库/房屋", "草房/房屋"]: _drop(p)
	var s := Shaper.new(4)
	var x0 := 0.15
	var x1 := 13.95
	s.wall_x(x0, x1, 10, 0.26, 0, 2.66, [[0.95, 1.75, 0.14, 2.12], [2.75, 4.65, 1.0, 2.2], [5.0, 7.05, 0.14, 2.36], [9.25, 10.25, 0.14, 2.45], [10.95, 13.6, 0.055, 2.42]], S.BRICK, BRICK_OLD)
	s.wall_x(x0, x1, 14, 0.26, 0, _top(14) - 0.12, [[10.985, 13.635, 0.055, 2.425]], S.BRICK, BRICK_OLD)
	for x: float in [0.27, 2.15, 7.7, 10.73, 13.83]: _cross_wall(s, x, BRICK_OLD)
	s.box(x0, 2.66, 9.95, x1, 2.79, 10.05, S.BRICK, S.dim(BRICK_OLD, 0.6))
	s.solid_box(x0 + 0.01, 0, 10.1, x1, 0.06, 13.9, S.CONCRETE, S.dim(CEMENT, 0.8), {ny = null})
	s.solid_box(x0 + 0.01, 0, 9.36, 10.7, 0.12, 9.89, S.CONCRETE, CEMENT, {ny = null})  # 房根的水泥台
	# 屋顶和一排露头的椽子
	s.slope(Vector3(-0.1, _top(ROOF_Z), ROOF_Z), Vector3(14.1, 0, 0), Vector3(0, _top(14.38) - _top(ROOF_Z), 14.38 - ROOF_Z), Color("6e4a40"))
	s.box(-0.1, _top(9.42) - 0.2, 9.44, 14.0, _top(9.42) - 0.09, 9.49, S.CONCRETE, Color("b7b2a4"))
	var rx := 0.3
	while rx < 13.85:
		var r := s.rnd(0.055, 0.068)
		s.tube(Vector3(rx, _top(9.46) - 0.23, 9.40), Vector3(rx, _top(13.9) - 0.17, 13.9), r, r, 10, S.WOOD, s.vary(S.C.wood_dark, 0.15), true, S.WOOD, Color("e0cf9c"))
		rx += 0.31
	# 西头墀头：砖一层层往外挑
	for i in 6: s.box(x0 - 0.02, 1.95 + i * 0.115, 9.87 - i * 0.075, 0.62, 2.065 + i * 0.115, 9.95, S.BRICK, s.vary(Color("94705c"), 0.12))
	s.box(x0 - 0.02, 0, 9.84, 0.6, 1.95, 9.88, S.PLASTER, CEMENT)
	# 门框
	for q in [[0.95, 1.75, 2.12, PALE], [5.0, 7.05, 2.36, YELLOW], [9.25, 10.25, 2.45, YELLOW.lerp(PALE, 0.4)]]:
		s.box(q[0] - 0.07, 0.12, 9.84, q[0] + 0.01, q[2] + 0.07, 10.1, S.WOOD, q[3])
		s.box(q[1] - 0.01, 0.12, 9.84, q[1] + 0.07, q[2] + 0.07, 10.1, S.WOOD, q[3])
		s.box(q[0] - 0.13, q[2] - 0.005, 9.83, q[1] + 0.13, q[2] + 0.08, 10.1, S.WOOD, q[3])
	# 凉房门上的一排小窗格
	s.box(9.25, 2.13, 9.95, 10.25, 2.18, 10.02, S.WOOD, YELLOW)
	for i in 5: s.box(9.25 + i * 0.243, 2.16, 9.96, 9.28 + i * 0.243, 2.45, 10.01, S.WOOD, YELLOW)
	s.glass(Vector3(9.25, 2.16, 9.985), Vector3(10.25, 2.16, 9.985), Vector3(10.25, 2.45, 9.985), Vector3(9.25, 2.45, 9.985), Vector3.FORWARD)
	s.col(9.25, 2.13, 9.95, 10.25, 2.45, 10.02)
	# 草房的窗：白漆木棂，里面码着编织袋
	var w := Color("d9d6bd")
	for q in [[2.72, 0.97, 4.68, 1.04], [2.72, 2.16, 4.68, 2.23], [2.72, 0.97, 2.8, 2.23], [4.6, 0.97, 4.68, 2.23], [2.75, 1.56, 4.65, 1.61]]:
		s.box(q[0], q[1], 9.86, q[2], q[3], 9.93, S.WOOD, w)
	for i in 13: s.box(2.86 + i * 0.135, 1.0, 9.875, 2.895 + i * 0.135, 2.2, 9.915, S.WOOD, s.vary(w, 0.06))
	s.col(2.75, 1.0, 9.87, 4.65, 2.2, 9.93)
	for j in 6:
		for i in 3: s.ell(Vector3(3.0 + i * 0.68 + (j % 2) * 0.14, 0.22 + j * 0.29, 10.5), Vector3(0.37, 0.17, 0.3), 12, 7, S.PLAIN, s.vary(Color("c9cbc6"), 0.1), 0.05)
	s.col(2.6, 0, 10.2, 4.9, 1.9, 10.8)
	# 春联
	s.decal(Vector3(7.42, 1.5, 9.862), 0.26, 1.35, S.AT.couplet_r, "n")
	s.decal(Vector3(2.35, 1.5, 9.862), 0.22, 1.3, S.AT.couplet_l, "n")
	s.decal(Vector3(10.6, 1.55, 9.862), 0.2, 1.3, S.AT.couplet_l2, "n")
	s.decal(Vector3(12.5, 2.54, 9.862), 1.0, 0.2, S.AT.couplet_top, "n")
	_put("南房/房屋", s)
	s = _planks(0.8, 1.95, 3, PALE, 0.5, [])
	_latch(s, 0.7, 0.95)
	_door("南房/小屋门", "小屋门", Vector3(0.95, 0.15, 9.96), 0, 0.8, 1.95, 100, s)
	_yard_junk()

# 窗根下、门边堆的东西
func _yard_junk() -> void:
	var s := Shaper.new(8)
	# 旧机器：铁架、飞轮、橙色油箱，上头搭块布
	for q in [[2.7, 9.1], [3.5, 9.1], [2.7, 9.65], [3.5, 9.65]]: s.tube(Vector3(q[0], 0, q[1]), Vector3(q[0], 0.75, q[1]), 0.025, 0.025, 5, S.METAL, Color("3b3936"))
	s.box(2.65, 0.3, 9.05, 3.55, 0.36, 9.7, S.METAL, Color("45423d"))
	s.box(2.85, 0.36, 9.2, 3.3, 0.7, 9.6, S.METAL, Color("33383a"))
	s.ell(Vector3(2.72, 0.42, 9.0), Vector3(0.12, 0.1, 0.08), 10, 7, S.METAL, Color("b8471d"))
	s.box(2.4, 0.26, 8.98, 2.62, 0.5, 9.1, S.METAL, Color("b8471d"))
	s.tube(Vector3(3.62, 0.45, 9.2), Vector3(3.7, 0.45, 9.2), 0.24, 0.24, 18, S.METAL, Color("2c2a28"), true)
	s.hexa([Vector3(2.6, 0.72, 9.05), Vector3(3.6, 0.7, 9.0), Vector3(3.65, 0.6, 9.75), Vector3(2.6, 0.66, 9.75),
		Vector3(2.7, 0.82, 9.15), Vector3(3.45, 0.86, 9.15), Vector3(3.5, 0.8, 9.6), Vector3(2.7, 0.8, 9.6)], S.PLAIN, Color("a7a48f"))
	for i in 9:
		var a := Vector3(s.rnd(2.2, 4.0), 0.04, s.rnd(8.85, 9.5))
		s.tube(a, a + Vector3(s.rnd(-0.5, 0.5), s.rnd(0.0, 0.3), s.rnd(-0.2, 0.25)), 0.015, 0.012, 5, S.METAL, s.vary(Color("4d463d"), 0.3), true)
	s.col(2.45, 0, 9.0, 3.75, 0.8, 9.75)
	# 靠墙的铁锹、木杆，挂着的电线
	_shovel(s, Vector3(4.25, 0.12, 9.5), Vector3(3.95, 1.5, 9.84), Vector3.RIGHT)
	_shovel(s, Vector3(4.55, 0.12, 9.5), Vector3(4.6, 1.55, 9.84), Vector3.RIGHT)
	for q in [[2.1, 2.2, 1.55], [4.85, 4.7, 1.9], [4.4, 3.9, 1.7]]: s.tube(Vector3(q[0], 0.12, 9.45), Vector3(q[1], q[2], 9.83), 0.018, 0.014, 5, S.WOOD, S.C.wood_light, true)
	for j in 4:
		var pts := []
		for i in 17: pts.append(Vector3(2.06 + cos(i / 16.0 * TAU) * (0.1 + j * 0.015), 1.25 + sin(i / 16.0 * TAU) * (0.2 + j * 0.03), 9.84 - j * 0.012))
		s.path(pts, 0.009, 4, S.PLAIN, Color("1d1c1b"))
	# 凉房门边：红箱子、纸箱、塑料袋、蓝桶、一堆木板
	s.box(8.55, 0, 8.95, 9.0, 0.22, 9.25, S.PLAIN, Color("b3312a"))
	s.box(8.58, 0.22, 8.98, 8.97, 0.3, 9.22, S.PLAIN, Color("dcdad2"))
	s.box(8.6, 0.12, 9.4, 9.05, 0.4, 9.75, S.PLAIN, Color("b79a68"))
	for q in [[8.3, 9.1, "d9d7cf"], [8.95, 9.45, "cfc7a0"], [8.1, 9.3, "bcc4c8"]]: s.ell(Vector3(q[0], 0.14, q[1]), Vector3(0.2, 0.15, 0.17), 10, 6, S.PLAIN, Color(q[2]), 0.18)
	s.lathe(Vector3(7.95, 0.12, 9.6), [[0.11, 0], [0.15, 0.28], [0.145, 0.28], [0.105, 0.02]], 14, S.METAL, Color("3b86a6"))
	for i in 5: s.box(7.1 + i * 0.07, 0.12 + i * 0.035, 9.45 + i * 0.03, 8.2 - i * 0.12, 0.15 + i * 0.035, 9.6 + i * 0.035, S.WOOD, s.vary(S.C.wood_light, 0.2))
	s.tube(Vector3(8.45, 0.12, 9.6), Vector3(8.4, 1.7, 9.84), 0.03, 0.025, 6, S.WOOD, Color("3d342c"), true)
	_put("南房/杂物", s)

func _cold_room() -> void:
	for q in [["陶缸", 9.65, 0.06, 13.45], ["陶缸2", 10.25, 0.06, 13.0], ["陶缸3", 10.28, 0.06, 12.35],
			["麻袋", 8.28, 0.06, 13.3], ["麻袋2", 8.98, 0.06, 13.4], ["麻袋3", 8.65, 0.36, 13.3], ["麻袋4", 8.35, 0.06, 12.6],
			["麻袋堆", 8.6, 0, 13.0], ["搁架", 10.35, 1.1, 11.35], ["玉米串", 7.9, 2.1, 11.2]]:
		_move("凉房/" + q[0], Vector3(q[1], q[2], q[3]))
	# 两扇窄门：东扇常开着贴墙，西扇关着
	for right: bool in [false, true]:
		var s := _planks(0.49, 1.97, 2, YELLOW.lerp(Color("a9b59a"), 0.75 if right else 0.1), 0.3, [1.1])
		_latch(s, 0.08 if right else 0.41, 1.0)
		_door("凉房/凉房门" + ("右扇" if right else ""), "凉房门", Vector3(10.245 if right else 9.255, 0.15, 9.93), 0, 0.49, 1.97, -165.0 if right else 100.0, s, right, right, 0.1)  # 合页在门框外沿，能翻过去贴墙
	_zone("凉房", 7.8, 10.65, 10, 14)

func _straw_room() -> void:
	_drop("草房/草垛")
	if first:
		for n in _parent("草房").get_children():
			if String(n.name).begins_with("草"): n.position.x += 3.1
	var s := Shaper.new(6)
	s.col(3.2, 0, 12.2, 7.35, 1.7, 13.85)
	for i in 60:
		var a := Vector3(s.rnd(2.5, 7.4), 0.07, s.rnd(10.9, 12.2))
		var t := s.rnd(0, TAU)
		s.tube(a, a + Vector3(cos(t), 0, sin(t)) * s.rnd(0.15, 0.4), 0.004, 0.003, 3, S.STRAW, s.vary(S.C.straw, 0.2))
	_put("草房/散草", s)
	# 黄漆对开大门
	var d := []
	for right: bool in [false, true]:
		s = _planks(1.02, 2.2, 4, YELLOW, 0.35 if right else 0.6, [0.72, 1.45])
		_latch(s, 0.08 if right else 0.94, 1.05)
		d.append(_door("草房/草房门" + ("右扇" if right else ""), "草房门", Vector3(7.045 if right else 5.005, 0.15, 9.93), 0, 1.02, 2.2, -105.0 if right else 105.0, s, right, false, 0.1))
	_pair(d[0], d[1])
	_zone("草房", 2.2, 7.6, 10, 14)

# 大门开在南房东头：朝院里敞着的门洞，红漆大门在最里头，三轮车停在北房前。这儿没有车库
func _main_gate() -> void:
	_drop("大门/三轮车")  # 换成能骑的，车头朝西
	var trike: Trike = load("res://物件/三轮车.tscn").instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	trike.rotation.y = PI
	trike.cargo = load("res://资源/网格/物件_三轮车_麻袋.res")
	_parent("大门").add_child(trike)
	trike.owner = yard
	for p in ["车库", "地名/车库", "大门/门楼", "东围墙南段", "院墙东南角"]: _drop(p)
	_move("大门/三轮车", Vector3(11.42, 0.03, -4.16))
	_move("大门/灯", Vector3(12.95, 2.42, 12.0))
	_move("压水井", Vector3(14.2, 0, 7.5))  # 让开粮房的门
	_zone("大门", 10.75, 13.8, 10, 15)
	var d := []
	for right: bool in [false, true]:
		var g := Shaper.new()
		g.leaf_gate(1.31, 2.32, not right)
		# 门往外开
		d.append(_door("大门/大门" + ("右扇" if right else ""), "大门", Vector3(13.625 if right else 10.995, 0.08, 14.0), 0, 1.31, 2.32, 90.0 if right else -90.0, g, right))
	_pair(d[0], d[1])
	var s := Shaper.new()
	s.couplets(10.95, 13.67, 14.136, 1.35)
	s.decal(Vector3(12.31, 2.62, 14.136), 1.5, 0.26, S.AT.couplet_top)
	_put("大门/春联", s)

# 粮房：门洞和大路之间的一间，屋面跟南房一样高。照片里这边太黑，门窗和里头的东西是估摸着摆的
func _grain_room() -> void:
	var s := Shaper.new(41)
	s.wall_x(13.95, 18.13, 10, 0.26, 0, 2.79, [[14.55, 15.4, 0.14, 2.1], [16.4, 17.2, 1.45, 2.05]], S.BRICK, BRICK_OLD)
	s.wall_x(13.95, 18.13, 14, 0.26, 0, _top(14) - 0.12, [], S.BRICK, BRICK_OLD)
	_cross_wall(s, 18.0, BRICK_OLD)
	s.solid_box(13.95, 0, 10.1, 17.9, 0.06, 13.9, S.CONCRETE, S.dim(CEMENT, 0.8), {ny = null})
	s.solid_box(14.3, 0, 9.4, 15.65, 0.12, 9.88, S.CONCRETE, CEMENT, {ny = null})
	s.slope(Vector3(14.02, _top(9.55), 9.55), Vector3(4.36, 0, 0), Vector3(0, _top(14.38) - _top(9.55), 14.38 - 9.55), Color("684840"))
	for q in [[14.48, 0.12, 14.56, 2.17], [15.39, 0.12, 15.47, 2.17], [14.42, 2.095, 15.53, 2.18]]: s.box(q[0], q[1], 9.84, q[2], q[3], 10.1, S.WOOD, PALE)
	# 高处一个透气的小窗，钉着木棂
	for q in [[16.36, 1.41, 17.24, 1.47], [16.36, 2.03, 17.24, 2.09], [16.36, 1.41, 16.42, 2.09], [17.18, 1.41, 17.24, 2.09]]: s.box(q[0], q[1], 9.86, q[2], q[3], 9.94, S.WOOD, PALE)
	for i in 6: s.box(16.51 + i * 0.115, 1.45, 9.88, 16.54 + i * 0.115, 2.05, 9.92, S.WOOD, PALE)
	s.col(16.4, 1.45, 9.87, 17.2, 2.05, 9.93)
	_put("粮房/房屋", s)
	# 席子围的粮囤，装着玉米和谷子；靠墙码着粮袋
	s = Shaper.new(42)
	var mat := Color("b8965a")
	for q in [[17.15, 13.15, 0.62, 1.25, "d79a2b"], [15.75, 13.2, 0.58, 1.05, "cdb06a"]]:
		var o := Vector3(q[0], 0.06, q[1])
		s.lathe(o, [[q[2], 0], [q[2] + 0.03, q[3] * 0.5], [q[2], q[3]], [q[2] - 0.03, q[3]], [q[2] - 0.03, q[3] - 0.12]], 26, S.STRAW, mat)
		for y: float in [0.22, 0.55, 0.88]: s.lathe(o + Vector3.UP * q[3] * y, [[q[2] + 0.025, 0], [q[2] + 0.04, 0.02], [q[2] + 0.025, 0.04]], 26, S.WOOD, S.C.wood)
		s.ell(o + Vector3.UP * (q[3] - 0.14), Vector3(q[2] - 0.03, 0.17, q[2] - 0.03), 22, 8, S.SOIL, Color(q[4]), 0.03)
		s.col(o.x - q[2], 0, o.z - q[2], o.x + q[2], q[3] + 0.1, o.z + q[2])
	for j in 4:
		for i in 2: s.ell(Vector3(17.45, 0.22 + j * 0.28, 10.85 + i * 0.72 + (j % 2) * 0.08), Vector3(0.3, 0.17, 0.38), 12, 7, S.PLAIN, s.vary(Color("c6c3b4"), 0.1), 0.05)
	s.col(17.1, 0, 10.45, 17.87, 1.2, 12.0)
	s.box(14.2, 0.06, 13.1, 14.85, 0.62, 13.75, S.WOOD, S.C.wood)  # 木箱
	s.col(14.2, 0, 13.1, 14.85, 0.62, 13.75)
	_shovel(s, Vector3(14.4, 0.08, 12.6), Vector3(14.02, 1.4, 12.7), Vector3(0, 0, 1), S.C.wood_light)
	_put("粮房/粮食", s)
	s = _planks(0.83, 1.93, 4, PALE.lerp(YELLOW, 0.3), 0.6, [0.35, 1.55])
	_latch(s, 0.74, 0.95)
	_door("粮房/粮房门", "粮房门", Vector3(14.56, 0.15, 9.93), 0, 0.83, 1.93, 100, s, false, false, 0.1)
	if not yard.has_node("地名/粮房"):
		var a := yard.get_node("地名/凉房").duplicate()
		a.name = "粮房"
		yard.get_node("地名").add_child(a)
		_own(a)
	_zone("粮房", 13.95, 17.9, 10, 14)

# 共墙抹的水泥，紧挨南房是两扇铁栅门，下半截包白铁皮
func _shared_wall() -> void:
	_drop("共墙栅栏门")
	var s := Shaper.new(3)
	s.wall_z(-7.85, 6.82, 0, 0.24, 0, 2.0, [], S.CONCRETE, CEMENT)
	s.wall_z(9.76, 14.13, 0, 0.24, 0, 2.0, [], S.CONCRETE, CEMENT)
	for i in 24: s.box(-0.12, 2.0, -7.85 + i * 0.611, 0.12, 2.0 + s.rnd(0.01, 0.06), -7.85 + (i + 1) * 0.611, S.CONCRETE, s.vary(CEMENT, 0.08))
	for z: float in [6.87, 9.71]: s.tube(Vector3(0, 0, z), Vector3(0, 1.78, z), 0.05, 0.05, 8, S.METAL, Color("24211f"), true)
	_shovel(s, Vector3(0.42, 0.02, 9.74), Vector3(0.18, 1.35, 9.8), Vector3(0.96, 0, 0.28), Color("b3ac8e"))
	_put("共墙", s).position = Vector3.ZERO
	var d := []
	for right: bool in [false, true]:
		d.append(_door("铁栅门" + ("右扇" if right else ""), "铁栅门", Vector3(0, 0.04, 9.67 if right else 6.91), -90, 1.37, 1.5, 97.0 if right else -97.0, _iron_leaf(1.37, 1.5, 30 + int(right)), right, false, 0.05, 0.02))
	_pair(d[0], d[1])

func _iron_leaf(w: float, h: float, seed: int) -> Shaper:
	var s := Shaper.new(seed)
	var c := Color("211f1e")
	for x: float in [0.035, w - 0.035]: s.tube(Vector3(x, 0.02, 0), Vector3(x, h + 0.03, 0), 0.033, 0.033, 8, S.METAL, c, true)
	for y: float in [0.04, 0.8, h - 0.02]: s.tube(Vector3(0, y, 0), Vector3(w, y, 0), 0.02, 0.02, 6, S.METAL, c, true)
	for i in 7:
		var x := 0.17 + i * (w - 0.34) / 6
		s.tube(Vector3(x, 0.8, 0), Vector3(x, h, 0), 0.012, 0.012, 5, S.METAL, c)
	s.box(w - 0.1, 0.95, -0.05, w - 0.04, 1.02, 0.05, S.METAL, c)
	# 白铁皮：上沿翻卷，皱皱巴巴
	var n := 14
	var top := []
	var out := []
	for i in n + 1:
		top.append(0.83 + s.rnd(-0.025, 0.035))
		out.append(-0.034 - s.rnd(0, 0.02))
	var tin := Color("c3c8c5")
	for i in n:
		var xa := w * i / n
		var xb := w * (i + 1) / n
		var mid := [Vector3(xa, 0.64, -0.034), Vector3(xb, 0.64, -0.034)]
		var rows := [[Vector3(xa, 0.05, -0.03), Vector3(xb, 0.05, -0.03)], mid, [Vector3(xa, top[i], out[i]), Vector3(xb, top[i + 1], out[i + 1])]]
		for j in 2:
			var a: Vector3 = rows[j][0]
			var b: Vector3 = rows[j][1]
			var e: Vector3 = rows[j + 1][1]
			var g: Vector3 = rows[j + 1][0]
			var nn := (b - a).cross(g - a).normalized()
			if nn.z > 0: nn = -nn
			s.quad(a, b, e, g, nn, S.METAL, tin)
			var t := -nn * 0.003  # 铁皮有厚度，两面不能叠在一起
			s.quad(a + t, b + t, e + t, g + t, -nn, S.METAL, S.dim(tin, 0.85))
	s.box(0.03, 0.635, -0.044, w - 0.03, 0.65, -0.036, S.METAL, S.dim(tin, 0.8))
	return s

func _east_paths() -> void:
	var s := Shaper.new()
	var red := Color("8c5a48")
	for q in [[10.6, -6.75, 12.4, 9.1], [8.2, -6.75, 10.6, -5.3], [10.7, 9.1, 13.7, 9.87], [11.0, 14.13, 13.6, 16.0]]:
		s.box(q[0], 0, q[1], q[2], 0.03, q[3], S.PAVE, red, {ny = null})
	s.box(0.15, 0, 7.9, 10.6, 0.02, 9.1, S.PAVE, Color("86705e"), {ny = null})
	_put("砖路", s).position = Vector3.ZERO

# ═════════ 西院 ═════════
func _west() -> void:
	_sheep()
	_yellow_shed()
	_low_shed()
	_coop()
	_garden_fence()
	_log_shed()
	_awning()
	_lamp_pole()
	_west_ground()
	_tree("老树", Vector3(-15.9, 0, -1.2), 6.0, 1, 47, Color("557a38"))

# 贴西墙一溜棚子，南半截白铁皮顶是羊圈，北半截旧瓦顶放木头
func _sheep() -> void:
	for n in ["栅栏", "棚子", "食槽", "羊圈门"]: _drop("羊圈/" + n)
	var s := Shaper.new(12)
	s.slope(Vector3(-16.75, 2.25, 3.05), Vector3(0, 0, 4.75), Vector3(-3.2, 0.5, 0), Color("c3c3bb"), 0.06, S.CORRUGATED)
	s.slope(Vector3(-16.7, 2.2, -1.45), Vector3(0, 0, 4.5), Vector3(-3.25, 0.5, 0), Color("a35a40"), 0.1, S.TILE)
	for i in 34:  # 屋面上松动的、压顶的瓦
		var t := s.rnd(0, 1) if i > 16 else 0.97
		var o := Vector3(-16.7 - 3.25 * t, 2.24 + 0.5 * t, s.rnd(-1.3, 2.7))
		var k := []
		for y: float in [0.0, 0.055]:
			for c in [[0, 0], [0.16, 0.03], [0.14, 0.3], [-0.02, 0.28]]: k.append(o + Vector3(c[0], y + s.rnd(0, 0.015), c[1]))
		s.hexa(k, S.PLAIN, s.vary(Color("9c5a42"), 0.25))
	s.box(-19.86, 0, -1.4, -19.7, 2.6, 7.75, S.EARTH, Color("7a6249"))
	s.wall_x(-19.86, -16.95, 7.68, 0.2, 0, 2.2, [], S.BRICK, Color("8d6753"))
	s.wall_x(-19.86, -16.95, 3.05, 0.1, 0, 2.15, [], S.PLANK, Color("5d4d3c"))
	s.wall_x(-19.86, -16.95, -1.4, 0.1, 0, 2.15, [], S.PLANK, Color("5d4d3c"))
	for z: float in [-1.3, 0.8, 2.95, 5.3, 7.6]:
		_log(s, Vector3(-16.9, 0, z), Vector3(-16.95, 2.2, z + 0.04), 0.075, Color("75604a"))
		s.col(-17.0, 0, z - 0.08, -16.84, 2.2, z + 0.08)
	_log(s, Vector3(-16.93, 2.12, -1.4), Vector3(-16.93, 2.16, 7.7), 0.06)
	# 挡风的黑塑料布
	var fold := func(z: float, y: float) -> Vector3: return Vector3(-17.6 + 0.05 * sin(z * 7.0) + 0.03 * sin(z * 17.0 + y), y, z)
	for i in 30:
		var a := 3.3 + i * 0.1
		for k: int in [1, -1]:
			s.quad(fold.call(a, 0.35), fold.call(a + 0.1, 0.35), fold.call(a + 0.1, 2.3), fold.call(a, 2.3), Vector3(k, 0, -0.35 * k * cos(a * 7.0)).normalized(), S.METAL, Color("23272b"))
	# 瓦棚里码着木头
	for j in 7:
		for k in 3 - int(j / 3.0):
			var x := -19.3 + k * 0.24 + j * 0.03
			_log(s, Vector3(x, 0.12 + j * 0.2, -0.9 + s.rnd(0, 0.2)), Vector3(x, 0.12 + j * 0.2, 2.4 + s.rnd(0, 0.3)), 0.1, Color("8b7355"))
	s.col(-19.5, 0, -0.9, -18.7, 1.5, 2.6)
	_put("羊圈/棚子", s)

	s = Shaper.new(13)
	const X := -14.75
	for q in [[X, 3.1], [X, 4.7], [X, 6.25], [X, 7.6], [-15.8, 3.1], [-15.8, 7.6]]:
		_log(s, Vector3(q[0], 0, q[1]), Vector3(q[0] + s.rnd(-0.04, 0.04), s.rnd(1.35, 1.6), q[1]), 0.055, Color("5f5142"))
	for y: float in [0.5, 0.95, 1.3]:
		for z: float in [3.1, 7.6]: _log(s, Vector3(-16.9, y, z), Vector3(X + 0.1, y + 0.03, z), 0.032)
	for y: float in [0.78, 1.28]: _log(s, Vector3(X, y, 3.0), Vector3(X, y + 0.02, 6.3), 0.032)
	for i in 17: s.tube(Vector3(X - 0.02, 0.78, 3.25 + i * 0.18), Vector3(X - 0.02, s.rnd(1.36, 1.5), 3.25 + i * 0.18), 0.012, 0.008, 5, S.METAL, Color("35312d"))
	s.col(-16.9, 0, 3.05, X, 1.3, 3.15)
	s.col(-16.9, 0, 7.55, X, 1.3, 7.65)
	s.col(X - 0.06, 0, 3.05, X + 0.06, 1.4, 6.28)
	# 喂草的木槽，草耷拉在外头
	for q in [[X - 0.55, 0.22, X - 0.5, 0.55], [X - 0.05, 0.22, X, 0.6], [X - 0.55, 0.2, X, 0.25]]: s.box(q[0], q[1], 3.35, q[2], q[3], 6.05, S.WOOD, Color("5b4936"))
	for i in 170:
		var a := Vector3(s.rnd(X - 0.5, X + 0.02), s.rnd(0.4, 0.66), s.rnd(3.4, 6.0))
		s.tube(a, a + Vector3(s.rnd(-0.25, 0.25), s.rnd(-0.1, 0.08), s.rnd(-0.35, 0.35)), 0.005, 0.003, 3, S.STRAW, s.vary(S.C.straw, 0.2))
	s.col(X - 0.55, 0, 3.35, X, 0.6, 6.05)
	_put("羊圈/栅栏", s)
	s = Shaper.new()
	s.leaf_fence(1.2, 1.2)
	_door("羊圈/羊圈门", "羊圈门", Vector3(X, 0.03, 6.31), -90, 1.2, 1.2, 100, s)
	for q in [["羊_站_黑脸", -16.1, 0, 6.6, 0.15], ["羊_站_白脸", -16.1, 0, 4.4, 0.1], ["羊_卧_白脸", -18.6, 0.03, 6.8, 0.6],
			["羊_卧_黑脸", -18.6, 0.03, 5.6, -0.4], ["羊_卧_白脸2", -18.7, 0.03, 4.4, 0.1], ["羊_卧_黑脸2", -16.1, 0.03, 5.5, 0.3]]:
		_move("羊圈/" + q[0], Vector3(q[1], q[2], q[3]))
		(yard.get_node("羊圈/" + q[0]) as Node3D).rotation.y = q[4]
	_zone("羊圈", -20, -14.7, 3.0, 7.7)

# 树后头的土坯小房，黄漆门上一小块玻璃
func _yellow_shed() -> void:
	var s := Shaper.new(14)
	var mud := Color("8f7253")
	s.wall_z(-4.65, -1.55, -17.0, 0.22, 0, 2.2, [[-3.26, -2.39, 0.05, 2.01]], S.EARTH, mud)
	s.wall_x(-19.86, -17.1, -4.6, 0.22, 0, 2.35, [], S.EARTH, mud)
	s.wall_x(-19.86, -17.1, -1.62, 0.22, 0, 2.35, [], S.EARTH, mud)
	s.box(-19.86, 0, -4.6, -19.7, 2.7, -1.6, S.EARTH, mud)
	s.slope(Vector3(-16.6, 2.28, -4.85), Vector3(0, 0, 3.35), Vector3(-3.35, 0.5, 0), Color("54453c"), 0.1, S.TILE)
	for z: float in [-3.31, -2.4]: s.box(-17.14, 0, z, -16.87, 2.07, z + 0.06, S.WOOD, PALE)
	s.box(-17.14, 2.0, -3.31, -16.87, 2.08, -2.34, S.WOOD, PALE)
	_log(s, Vector3(-16.72, 0, -3.5), Vector3(-16.86, 2.5, -3.62), 0.06, Color("b08a5c"))
	for i in 4: s.ell(Vector3(-19.2 + (i % 2) * 0.65, 0.2 + int(i / 2.0) * 0.34, -4.0), Vector3(0.36, 0.2, 0.28), 10, 6, S.STRAW, s.vary(Color("a89468"), 0.1), 0.06)
	_put("杂物房/房屋", s)
	s = _planks(0.84, 1.93, 3, YELLOW, 0.12, [])
	for z: float in [-0.03, 0.022]:
		s.box(0.18, 1.4, z, 0.62, 1.78, z + 0.008, S.PLAIN, Color("15181b"))
		for q in [[0.15, 1.37, 0.65, 1.41], [0.15, 1.77, 0.65, 1.81], [0.15, 1.37, 0.19, 1.81], [0.61, 1.37, 0.65, 1.81]]: s.box(q[0], q[1], z - 0.004, q[2], q[3], z + 0.012, S.WOOD, YELLOW)
	_latch(s, 0.76, 1.0)
	_door("杂物房/杂物房门", "杂物房门", Vector3(-17.0, 0.06, -3.245), -90, 0.84, 1.93, 85, s)  # 再开就戳到老树枝了

# 再往北的矮棚：土墙、石片压顶，外头插着长短不齐的木棍
func _low_shed() -> void:
	for nm in ["向日葵", "向日葵2", "向日葵3", "短土垄4", "短土垄8", "短土垄12", "土豆6", "土豆7", "土豆8", "土豆9",
			"土豆15", "土豆16", "土豆17", "土豆18", "土豆24", "土豆25", "土豆26", "土豆27"]: _drop("菜园/" + nm)
	var s := Shaper.new(15)
	var mud := Color("a5835f")
	s.wall_z(-7.5, -4.7, -17.35, 0.2, 0, 1.55, [], S.PLASTER, mud)
	s.wall_x(-19.86, -17.45, -7.45, 0.2, 0, 1.6, [], S.EARTH, mud)
	s.hexa([Vector3(-19.86, 1.75, -7.65), Vector3(-17.05, 1.52, -7.65), Vector3(-17.05, 1.52, -4.7), Vector3(-19.86, 1.75, -4.7),
		Vector3(-19.86, 1.85, -7.65), Vector3(-17.05, 1.6, -7.65), Vector3(-17.05, 1.6, -4.7), Vector3(-19.86, 1.85, -4.7)], S.EARTH, S.dim(mud, 0.6))
	s.col(-19.86, 1.5, -7.65, -17.05, 1.75, -4.7)
	for j in 5:
		for i in 9:
			var o := Vector3(-16.98 - j * 0.6, 1.6 + j * 0.055, -7.62 + i * 0.325 + s.rnd(-0.03, 0.03))
			s.box(o.x - 0.55, o.y, o.z, o.x + s.rnd(0, 0.07), o.y + s.rnd(0.03, 0.06), o.z + s.rnd(0.27, 0.32), S.CONCRETE, s.vary(Color("8a7768"), 0.22))
	for i in 8: s.box(-19.7 + s.rnd(0, 0.3), 1.88, -7.4 + i * 0.33, -19.3 + s.rnd(0, 0.2), 1.98 + s.rnd(0, 0.06), -7.2 + i * 0.33, S.BRICK, Color("a08068"))
	for i in 24:
		var z := -7.5 + i * 0.12
		s.tube(Vector3(-16.98 + s.rnd(-0.08, 0.1), 0, z), Vector3(-17.1 + s.rnd(-0.08, 0.1), s.rnd(0.9, 2.3), z + s.rnd(-0.12, 0.12)), s.rnd(0.014, 0.03), 0.01, 5, S.WOOD, s.vary(STICK, 0.3), true)
	_put("杂物房/矮棚", s)

# 鸡窝：木棍围一圈，上头斜搭几张石棉瓦，拿树杈撑着
func _coop() -> void:
	var s := Shaper.new(16)
	s.slope(Vector3(-14.35, 1.28, -2.45), Vector3(5.1, 0, 0), Vector3(0, 0.22, -2.65), RUST, 0.03, S.CORRUGATED)
	_sticks(s, Vector3(-14.1, 0, -4.95), Vector3(-9.5, 0, -4.95), 1.25)
	_sticks(s, Vector3(-14.1, 0, -4.95), Vector3(-14.1, 0, -2.85), 1.1)
	_sticks(s, Vector3(-9.5, 0, -4.95), Vector3(-9.5, 0, -2.85), 1.1)
	_sticks(s, Vector3(-14.1, 0, -2.85), Vector3(-13.6, 0, -2.85), 1.05)
	_sticks(s, Vector3(-13.0, 0, -2.85), Vector3(-9.5, 0, -2.85), 1.05)
	for y: float in [0.44, 0.84]: _log(s, Vector3(-14.0, y - 0.03, -4.1), Vector3(-9.6, y - 0.03, -4.1), 0.03, S.C.wood_light)
	# 压瓦的木头和撑着的树杈
	_log(s, Vector3(-13.4, 1.36, -2.7), Vector3(-12.9, 1.58, -4.9), 0.05)
	_log(s, Vector3(-11.4, 1.36, -2.6), Vector3(-11.2, 1.58, -4.8), 0.05)
	for q in [[-12.3, -2.3, 1.15], [-9.9, -2.25, 1.35]]:
		var a := Vector3(q[0], 0, q[1])
		var m := a + Vector3(0.05, q[2], 0)
		_log(s, a, m, 0.065, Color("a9814f"))
		_log(s, m, m + Vector3(0.28, 0.6, 0.05), 0.045, Color("a9814f"))
		_log(s, m, m + Vector3(-0.2, 0.42, -0.05), 0.04, Color("a9814f"))
	_log(s, Vector3(-9.2, 0, -2.5), Vector3(-9.15, 1.95, -2.5), 0.07, Color("9c5430"))
	_put("鸡窝/鸡舍", s).position = Vector3.ZERO
	_move("鸡窝/鸡_红公鸡", Vector3(-10.2, 1.39, -3.2))

func _garden_fence() -> void:
	var s := Shaper.new(17)
	_sticks(s, Vector3(-17.0, 0, -5.0), Vector3(-14.15, 0, -5.0), 1.15)
	_sticks(s, Vector3(-9.45, 0, -5.0), Vector3(-8.45, 0, -5.0), 1.15)
	_sticks(s, Vector3(-7.1, 0, -7.85), Vector3(-7.1, 0, -4.95), 1.15)
	_put("菜园/篱笆", s).position = Vector3.ZERO

# 南边的木料棚：原木码的墙，顶上搭石棉瓦，前头一道柴棍篱笆
func _log_shed() -> void:
	var s := Shaper.new(18)
	s.wall_x(-14.15, -4.85, 14, 0.26, 0, 2.0, [], S.BRICK, S.C.brick2)
	s.cap(-14.15, 13.82, -4.85, 14.18, 2.0)
	s.slope(Vector3(-14.2, 2.18, 9.35), Vector3(9.4, 0, 0), Vector3(0, 0.42, 4.85), Color("8f8876"), 0.04, S.CORRUGATED)
	_log_wall(s, Vector3(-14.0, 0, 9.75), Vector3(-14.0, 0, 13.8), 1.95)
	_log_wall(s, Vector3(-5.05, 0, 9.75), Vector3(-5.05, 0, 13.8), 1.95)
	_log_wall(s, Vector3(-14.0, 0, 9.7), Vector3(-11.0, 0, 9.7), 1.75)
	for x: float in [-14.0, -10.9, -8.0, -5.05]:
		_log(s, Vector3(x, 0, 9.6), Vector3(x, 2.15, 9.6), 0.08, Color("75604a"))
		s.col(x - 0.08, 0, 9.52, x + 0.08, 2.15, 9.68)
	_log(s, Vector3(-14.2, 2.1, 9.6), Vector3(-4.9, 2.1, 9.6), 0.06)
	for i in 6: _log(s, Vector3(-14 + i * 1.8, 2.16, 9.5), Vector3(-13.9 + i * 1.8, 2.5, 14.0), 0.045)
	_put("木材房/房屋", s).position = Vector3.ZERO
	s = Shaper.new(19)
	_sticks(s, Vector3(-13.6, 0, 7.75), Vector3(-6.3, 0, 7.75), 1.2)
	_sticks(s, Vector3(-13.6, 0, 7.75), Vector3(-13.6, 0, 9.6), 1.2)
	_put("木材房/篱笆", s)
	_move("木材房/木桩和斧头", Vector3(-7.4, 0, 8.3))
	_zone("木材房", -14.2, -4.9, 7.8, 14)

# 南房西山墙外头的蓝色铁皮棚
func _awning() -> void:
	var s := Shaper.new(20)
	var steel := Color("48657d")
	s.slope(Vector3(-4.65, 2.72, 9.75), Vector3(4.5, 0, 0), Vector3(0, 0.42, 4.15), Color("2f6d9e"), 0.02, S.CORRUGATED)
	for x: float in [-4.5, -0.35]:
		for z: float in [9.95, 13.75]:
			var h := 2.7 + (z - 9.75) * 0.1
			s.tube(Vector3(x, 0, z), Vector3(x, h, z), 0.035, 0.035, 6, S.METAL, steel, true)
			s.col(x - 0.04, 0, z - 0.04, x + 0.04, h, z + 0.04)
	for z: float in [9.95, 11.85, 13.75]:
		var y := 2.62 + (z - 9.75) * 0.1
		for k: float in [0.0, -0.32]: s.tube(Vector3(-4.6, y + k, z), Vector3(-0.2, y + k, z), 0.018, 0.018, 5, S.METAL, steel)
		for i in 8: s.tube(Vector3(-4.6 + i * 0.55, y - 0.32 * (i % 2), z), Vector3(-4.05 + i * 0.55, y - 0.32 * ((i + 1) % 2), z), 0.011, 0.011, 4, S.METAL, steel)
	# 棚下码的旧木料
	for j in 5:
		for i in 6 - j:
			var p := Vector3(0, 0.09 + j * 0.15, 12.4 + i * 0.2 + j * 0.1)
			_log(s, p + Vector3(-4.1, 0, 0), p + Vector3(-0.8 + s.rnd(-0.3, 0.1), 0, 0), 0.08, Color("9a7a4e"))
	s.col(-4.2, 0, 12.3, -0.7, 0.75, 13.6)
	_put("蓝棚", s)

# 院里照明的木杆，头上斜挑一盏长条灯
func _lamp_pole() -> void:
	const P := Vector3(-9.6, 0, 7.15)
	var s := Shaper.new(21)
	s.tube(P, P + Vector3(0.06, 3.45, 0), 0.085, 0.065, 8, S.WOOD, Color("7d6a55"), true)
	s.col(P.x - 0.09, 0, P.z - 0.09, P.x + 0.09, 3.4, P.z + 0.09)
	var d := Vector3(0, 0.55, -0.84).normalized()
	var a := P + Vector3(0.06, 3.3, 0)
	s.tube(a, a + d * 0.35, 0.018, 0.018, 6, S.METAL, Color("6c6f70"))
	var up := d.cross(Vector3.RIGHT).normalized()
	if up.y < 0: up = -up
	var b := a + d * 0.3
	var r := Vector3.RIGHT * 0.085
	var e := b + d * 0.75
	s.hexa([b - r, b + r, e + r, e - r, b - r + up * 0.05, b + r + up * 0.05, e + r + up * 0.03, e - r + up * 0.03], S.METAL, Color("2a2b2d"))
	_wire(s, Vector3(-0.2, 3.1, 9.7), a, 0.35)
	_wire(s, Vector3(-0.2, 2.95, 9.7), a - Vector3(0, 0.12, 0), 0.4)
	_wire(s, a, Vector3(-19.9, 3.0, 8.4), 0.45)
	_log(s, Vector3(-19.75, 0, 8.4), Vector3(-19.9, 3.15, 8.4), 0.05)
	_put("灯杆", s)
	s = Shaper.new()
	var o := b - up * 0.006
	var uv := PackedVector2Array([Vector2(0.5, 0), Vector2(0.5, 0), Vector2(0.5, 0), Vector2(0.5, 0)])
	r *= 0.85
	s.quad(o - r + d * 0.2, o + r + d * 0.2, o + r + d * 0.72, o - r + d * 0.72, -up, S.GLOW, Color("e9fff2"), uv)
	var mi := _put("灯杆/灯", s)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_instance_shader_parameter("glow", 9.0)
	var l := OmniLight3D.new()
	l.name = "光"
	l.position = o + d * 0.45 - up * 0.12
	l.light_color = Color(0.84, 1.0, 0.91)
	l.light_energy = 1.9
	l.omni_range = 17.0
	l.omni_attenuation = 0.95
	l.light_size = 0.07
	l.shadow_enabled = true
	l.shadow_bias = 0.04
	l.shadow_normal_bias = 1.0
	l.light_specular = 0.4
	mi.add_child(l)
	l.owner = yard

# 地上：石片路、散落的秸秆和木棍、一个土堆
func _west_ground() -> void:
	var s := Shaper.new(22)
	s.box(-2.8, 0, -6.9, -0.9, 0.02, 7.2, S.PAVE, Color("86705e"), {ny = null})
	_put("砖路", s).position = Vector3.ZERO
	s = Shaper.new(23)
	var line: Array[Vector3] = [Vector3(-0.2, 0, 8.3), Vector3(-2.6, 0, 7.9), Vector3(-5.0, 0, 6.5), Vector3(-14.4, 0, 6.5)]
	for i in 3:
		var l := line[i].distance_to(line[i + 1])
		var d := (line[i + 1] - line[i]) / l
		var n := Vector3(-d.z, 0, d.x)
		var t := 0.0
		while t < l - 0.2:
			var w := s.rnd(0.4, 0.85)
			var p := line[i] + d * t
			var m := s.rnd(-0.1, 0.15)
			for q in [[-0.36, m - 0.02], [m + 0.02, 0.36]]:
				var e := s.rnd(0.02, 0.06)
				var k := []
				for y: float in [0.0, s.rnd(0.012, 0.024)]:
					for c in [[0.02, q[0] + e], [w - 0.03, q[0] + e * 0.4], [w - 0.03 - e, q[1]], [0.03 + e, q[1] - e]]: k.append(p + d * c[0] + n * c[1] + Vector3.UP * y)
				s.hexa(k, S.CONCRETE, s.vary(Color("7f6f5a"), 0.14))
			t += w
	_put("石片路", s)
	s = Shaper.new(24)
	for i in 260:
		var p := Vector3(s.rnd(-14.4, -4.5), 0.012, s.rnd(-0.6, 5.9))
		if s.rf() < 0.55: p = Vector3(-12.4 + (s.rf() + s.rf() - 1) * 3.0, 0.014, 2.6 + (s.rf() + s.rf() - 1) * 2.6)
		var a := s.rnd(-0.6, 0.6) + (PI / 2 if s.rf() < 0.6 else 0.0)
		var dark := s.rf() < 0.12
		var r := s.rnd(0.011, 0.018) if dark else s.rnd(0.004, 0.011)
		s.tube(p, p + Vector3(cos(a), s.rnd(0, 0.05), sin(a)) * s.rnd(0.25, 1.15), r, r * 0.7, 4, S.WOOD if dark else S.STRAW, s.vary(Color("3f3227") if dark else Color("c2a668"), 0.2))
	s.ell(Vector3(-12.2, -0.06, 1.6), Vector3(1.5, 0.34, 1.15), 26, 14, S.EARTH, Color("7c6a58"), 0.09)
	s.col(-12.8, 0, 1.1, -11.6, 0.28, 2.1)
	_put("散落秸秆", s)
