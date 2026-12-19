extends SceneTree
# 生成 场景/点缀.tscn：野草、野花、萤火、炊烟，还有屋里的墙围、柜门、小物件。
#   Godot --path . --script res://工具/点缀.gd
# 野草是全村的，跟着 工具/村子.gd 画的村庄图长，单独存在 场景/野草.scn。
# 不能加 --headless（无头模式不保存批量实例）。已有场景不会被覆盖，要重来加  -- --force
# 每一类是场景里单独的一组，不喜欢哪组在编辑器里删掉就行。

const OUT := "res://场景/点缀.tscn"
const HALF_YARD := Rect2(-20.6, -14.6, 39.2, 29.2)  # 自家两个院子，按院子自己的坐标
var place := Shaper.home_xf()  # 院子自己的坐标 -> 村子里的坐标
var deco: Node3D
var main: Node

func _initialize() -> void:
	if FileAccess.file_exists(OUT) and not "--force" in OS.get_cmdline_user_args():
		print("保留已有场景 ", OUT)
		quit()
		return
	deco = Node3D.new()
	deco.name = "点缀"
	main = Node3D.new()
	for s in ["村子", "东院", "西院"]:
		main.add_child(load("res://场景/%s.tscn" % s).instantiate())
	get_root().add_child(main)
	await process_frame
	_grass()
	_rooms()
	_fireflies()
	_smoke()
	_own(deco)
	var ps := PackedScene.new()
	ps.pack(deco)
	print("保存 ", ResourceSaver.save(ps, OUT))
	deco.free()
	main.free()
	quit()

func _own(n: Node) -> void:
	for c in n.get_children():
		c.owner = deco
		if c.scene_file_path.is_empty(): _own(c)

func _group(nm: String) -> Node3D:
	var g := Node3D.new()
	g.name = nm
	deco.add_child(g)
	return g

func _save_mesh(s: Shaper, nm: String) -> ArrayMesh:
	var m := s.mesh()
	var p := "res://资源/网格/点缀_%s.res" % nm
	ResourceSaver.save(m, p, ResourceSaver.FLAG_COMPRESS)
	m.take_over_path(p)
	return m

# ───────── 野草野花 ─────────
func _grass() -> void:
	var g := Node3D.new()
	g.name = "野草野花"
	var rng := RandomNumberGenerator.new()
	rng.seed = 814
	var noise := FastNoiseLite.new()
	noise.seed = 9
	noise.frequency = 0.085
	var kinds := []
	for k in 3:
		var s := Shaper.new(100 + k)
		for i in 15:
			var a := s.rnd(0, TAU)
			var r := sqrt(s.rf()) * 0.17
			var c := Color("5d7d38") if s.rf() < 0.75 else Color("93904e")
			s.blade(Vector3(cos(a) * r, -0.01, sin(a) * r), s.rnd(0, TAU), s.rnd(0.13, 0.34) * (1.0 + k * 0.2), 0.013, s.rnd(1.0, 1.45), s.rnd(0.2, 0.55), s.vary(c, 0.25), 0.35, 2)
		kinds.append(["短草%d" % (k + 1), _save_mesh(s, "短草%d" % (k + 1)), 0.0])
	for q in [["野菊_黄", Color("e8c23c"), Color("a8641e")], ["野菊_白", Color("eee9df"), Color("e0b034")], ["野菊_紫", Color("9a7fc4"), Color("e0b034")]]:
		var s := Shaper.new(hash(q[0]) & 0xffff)
		for i in 5:
			var a := s.rnd(0, TAU)
			var b := Vector3(cos(a), 0, sin(a)) * s.rnd(0.02, 0.13)
			var h := s.rnd(0.16, 0.36)
			var t := b + Vector3(s.rnd(-0.04, 0.04), h, s.rnd(-0.04, 0.04))
			s.tube(b, t, 0.0035, 0.0025, 3, Shaper.LEAF, Color("5d7d38"))
			s.leaf(b.lerp(t, 0.35), Vector3(cos(a + 1), 0.5, sin(a + 1)), 0.08, 0.025, Color("5d7d38"), 0.2, 1)
			for j in 8:
				var f := j / 8.0 * TAU
				s.leaf(t, Vector3(cos(f), 0.25, sin(f)), 0.032, 0.015, s.vary(q[1], 0.08), 0.3, 1)
			s.ell(t + Vector3(0, 0.004, 0), Vector3(0.009, 0.006, 0.009), 6, 4, Shaper.LEAF, q[2])
		kinds.append([q[0], _save_mesh(s, q[0]), 1.0])
	# 村庄图里有路、院子和村子边界离每一点多远（画法见 工具/村子.gd）
	var mask: Image = (load("res://资源/贴图/村庄图.res") as Texture2D).get_image()
	if mask.is_compressed(): mask.decompress()
	var rect: Vector4 = (load("res://资源/实体.tres") as ShaderMaterial).get_shader_parameter("village_rect")
	var houses := []
	for b in JSON.parse_string(FileAccess.get_file_as_string("res://工具/数据/村子.json")).buildings:
		var p0 := Vector2(b.a[0], b.a[1])
		var p1 := Vector2(b.b[0], b.b[1])
		houses.append([(p0 + p1) / 2, (p1 - p0).normalized(), p0.distance_to(p1) / 2 + 0.2, b.d / 2 + 0.6])
	var near := {}  # 房子按 32 米的格子分开存，查得快
	for h in houses:
		for y in range(-2, 3):
			for x in range(-2, 3):
				var k := Vector2i((h[0] / 32).floor()) + Vector2i(x, y)
				if not near.has(k): near[k] = []
				near[k].append(h)
	var cells := {}
	var total := [0, 0]
	# 自家附近密；别处路边密一些，野地稀一些
	var home := Rect2(place.origin.x - 75, place.origin.z - 45, 150, 100)
	var back := place.affine_inverse()
	for pass_i in 2:
		var area: Rect2 = [home, Rect2(-260, -310, 780, 820)][pass_i]
		var step: float = [0.5, 0.75][pass_i]
		for i in int(area.size.x / step) * int(area.size.y / step):
			var ix := i % int(area.size.x / step)
			var iy := i / int(area.size.x / step)
			var p := area.position + Vector2(ix + rng.randf(), iy + rng.randf()) * step
			if pass_i and home.has_point(p): continue
			var q := back * Vector3(p.x, 0, p.y)
			var own := Vector2(q.x, q.z)
			var m := mask.get_pixelv(((p - Vector2(rect.x, rect.y)) / Vector2(rect.z, rect.w) * mask.get_width()).floor())
			var lane := (m.r - 0.5) * 16
			var pave := (m.g - 0.5) * 16
			var earth := (m.b - 0.5) * 16
			if (m.a - 0.5) * 16 < -2.5 and lane < -5 and pave < -6: continue  # 田里
			if pave > -0.35 or HALF_YARD.has_point(own): continue
			if pass_i and lane < -4 and pave < -4 and rng.randf() > 0.38: continue
			var den := noise.get_noise_2d(p.x, p.y) * 1.5 + (0.42 if own.length() < 70 else 0.26)
			if lane > 1.35: den = noise.get_noise_2d(p.x * 3, p.y) + 0.2  # 车辙中间那一溜
			elif lane > -0.35: continue
			elif lane > -2.2 or pave > -2.2: den += 0.3
			if earth > -0.3: den = den * 0.3 + (0.3 if earth < 1.1 else 0.0)  # 院里少，墙根多
			if HALF_YARD.grow(0.8).has_point(own): den += 0.4
			if rng.randf() > den: continue
			var hit := false
			for h in near.get(Vector2i((p / 32).floor()), []):
				var d: Vector2 = p - h[0]
				if absf(d.dot(h[1])) < h[2] and absf(d.cross(h[1])) < h[3]: hit = true
			if hit: continue
			var flower := lane < -0.6 and earth < -0.6 and noise.get_noise_2d(p.x * 2 + 300, p.y * 2) > 0.2 and rng.randf() < 0.24
			var k := 3 + (int(absf(p.x * 0.13 + p.y * 0.2)) + (1 if rng.randf() < 0.2 else 0)) % 3 if flower else rng.randi() % 3
			var key := Vector3i(floori(p.x / 30.0), floori(p.y / 30.0), k)
			if not cells.has(key): cells[key] = []
			var sc := rng.randf_range(0.7, 1.35) * (0.5 if lane > 1 else 1.0)
			cells[key].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(p.x, 0, p.y)))
			total[1 if flower else 0] += 1
	var n := 0
	for key: Vector3i in cells:
		n += 1
		var xf: Array = cells[key]
		var o := Vector3((key.x + 0.5) * 30, 0, (key.y + 0.5) * 30)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = kinds[key.z][1]
		mm.instance_count = xf.size()
		for i in xf.size(): mm.set_instance_transform(i, Transform3D(xf[i].basis, xf[i].origin - o))
		var mi := MultiMeshInstance3D.new()
		mi.name = "%s_%d" % [kinds[key.z][0], n]
		mi.multimesh = mm
		mi.position = o
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 75
		g.add_child(mi)
		mi.owner = g
	# 全村的草很多，单独存成二进制场景，读得快
	var ps := PackedScene.new()
	ps.pack(g)
	ResourceSaver.save(ps, "res://场景/野草.scn", ResourceSaver.FLAG_COMPRESS)
	g.free()
	ps = load("res://场景/野草.scn")
	var inst := ps.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	inst.name = "野草野花"
	deco.add_child(inst)
	print("草 ", total[0], " 花 ", total[1], " 块 ", n)

# ───────── 屋里 ─────────
const GREEN := Color("93ad98")
const BLUE := Color("8fa6b2")
const LINE := Color("7d3b2c")
const N := {n = Vector3.BACK, s = Vector3.FORWARD, w = Vector3.RIGHT, e = Vector3.LEFT}  # 哪面墙 → 朝屋里的方向

# 一段墙围：side 是哪面墙，at 是墙面坐标，a..b 是沿墙范围
func _strip(s: Shaper, side: String, at: float, a: float, b: float, y0: float, y1: float, th: float, mat: int, c: Color) -> void:
	var d: float = N[side].x + N[side].z
	var f := minf(at, at + d * th)
	var t := maxf(at, at + d * th)
	if side in ["n", "s"]: s.box(a, y0, f, b, y1, t, mat, c)
	else: s.box(f, y0, a, t, y1, b, mat, c)

func _dado(s: Shaper, runs: Array, c: Color) -> void:
	for r in runs:
		_strip(s, r[0], r[1], r[2], r[3], 0.18, 0.865, 0.006, Shaper.PLASTER, c)
		_strip(s, r[0], r[1], r[2], r[3], 0.18, 0.27, 0.010, Shaper.PLAIN, Color("5b4a40"))
		_strip(s, r[0], r[1], r[2], r[3], 0.850, 0.872, 0.009, Shaper.PLAIN, LINE)
		_strip(s, r[0], r[1], r[2], r[3], 0.820, 0.828, 0.008, Shaper.PLAIN, LINE)

# 柜门：四边框加一个把手，贴在朝南的面上
func _panel(s: Shaper, x0: float, x1: float, y0: float, y1: float, z: float, c: Color, knob := 1) -> void:
	var w := 0.045
	var k := Shaper.dim(c, 0.82)
	s.box(x0, y0, z, x0 + w, y1, z + 0.014, Shaper.WOOD, k)
	s.box(x1 - w, y0, z, x1, y1, z + 0.014, Shaper.WOOD, k)
	s.box(x0 + w, y0, z, x1 - w, y0 + w, z + 0.014, Shaper.WOOD, k)
	s.box(x0 + w, y1 - w, z, x1 - w, y1, z + 0.014, Shaper.WOOD, k)
	if knob: s.ell(Vector3((x1 - w / 2) if knob > 0 else (x0 + w / 2), (y0 + y1) / 2, z + 0.025), Vector3(0.015, 0.015, 0.013), 8, 6, Shaper.PLAIN, Color("c8a24c"))

# 家具朝南的面在哪个 z（y 高度处最靠外的）
func _front(path: String, y: float) -> float:
	var mi: MeshInstance3D = main.get_node(path)
	var f := mi.mesh.get_faces()
	var best := -INF
	for i in range(0, f.size(), 3):
		var a := mi.global_transform * f[i]
		var b := mi.global_transform * f[i + 1]
		var c := mi.global_transform * f[i + 2]
		if absf(a.z - b.z) + absf(a.z - c.z) < 0.002 and minf(a.y, minf(b.y, c.y)) < y and maxf(a.y, maxf(b.y, c.y)) > y and maxf(a.x, maxf(b.x, c.x)) - minf(a.x, minf(b.x, c.x)) > 0.3:
			best = maxf(best, a.z)
	return best

func _thermos(s: Shaper, p: Vector3, c: Color) -> void:
	s.lathe(p, [[0.0, 0], [0.062, 0], [0.066, 0.02], [0.066, 0.25], [0.058, 0.28]], 16, Shaper.PLAIN, c)
	s.lathe(p, [[0.067, 0.03], [0.068, 0.04], [0.067, 0.05]], 16, Shaper.PLAIN, Color("d8d4c8"))
	s.lathe(p, [[0.058, 0.28], [0.034, 0.315], [0.032, 0.34], [0.036, 0.342], [0.034, 0.385], [0.0, 0.39]], 16, Shaper.PLAIN, Color("c9ccd0"))
	s.path([p + Vector3(0.06, 0.24, 0), p + Vector3(0.10, 0.22, 0), p + Vector3(0.10, 0.09, 0), p + Vector3(0.065, 0.07, 0)], 0.007, 6, Shaper.PLAIN, Color("c9ccd0"))

func _mug(s: Shaper, p: Vector3) -> void:
	s.lathe(p, [[0.0, 0.004], [0.040, 0], [0.042, 0.082]], 16, Shaper.PLAIN, Color("ece8de"))
	s.lathe(p, [[0.042, 0.080], [0.045, 0.083], [0.042, 0.087]], 16, Shaper.PLAIN, Color("2f4f86"))
	s.path([p + Vector3(0.041, 0.068, 0), p + Vector3(0.068, 0.062, 0), p + Vector3(0.068, 0.028, 0), p + Vector3(0.041, 0.02, 0)], 0.005, 5, Shaper.PLAIN, Color("ece8de"))

func _add(g: Node3D, s: Shaper, nm: String) -> void:
	var had := not s.solids.is_empty()
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = _save_mesh(s, nm)
	g.add_child(mi)
	if had:
		var sb := StaticBody3D.new()
		sb.name = "碰撞"
		mi.add_child(sb)
		for q in s.solids:
			var cs := CollisionShape3D.new()
			var b := BoxShape3D.new()
			b.size = q[1]
			cs.shape = b
			cs.transform = q[0]
			sb.add_child(cs, true)

func _rooms() -> void:
	var g := _group("屋里")
	g.transform = place
	# 墙围：门洞处断开，窗台下面不断
	var s := Shaper.new(1)
	_dado(s, [["w", 0.15, -13.85, -10.44], ["n", -13.85, 0.15, 5.88], ["e", 5.88, -13.85, -12.60], ["e", 5.88, -11.70, -10.44]], GREEN)
	_dado(s, [["w", 6.12, -13.85, -12.60], ["w", 6.12, -11.70, -10.50], ["n", -13.85, 6.12, 11.88], ["e", 11.88, -13.85, -8.15], ["s", -8.15, 7.0, 8.50], ["s", -8.15, 9.50, 11.88]], GREEN)
	_dado(s, [["w", 12.12, -13.85, -8.15], ["n", -13.85, 12.12, 17.85], ["e", 17.85, -13.85, -8.15], ["s", -8.15, 12.12, 12.85], ["s", -8.15, 13.85, 17.85]], BLUE)
	_dado(s, [["w", -6.35, -13.85, -10.34], ["n", -13.85, -6.35, -0.15], ["e", -0.15, -13.85, -8.15], ["s", -8.15, -3.0, -2.35], ["s", -8.15, -1.40, -0.15]], GREEN)
	_add(g, s, "墙围")
	# 炕围：炕上三面墙刷一圈，贴剪纸
	s = Shaper.new(2)
	for r in [["w", 0.15, -10.44, -8.15], ["e", 5.88, -10.44, -8.15], ["w", -6.35, -10.34, -8.15]]:
		_strip(s, r[0], r[1], r[2], r[3], 0.80, 1.42, 0.006, Shaper.PLASTER, Color("e2cf9c"))
		for y in [[1.40, 1.425, LINE], [1.375, 1.385, Color("3f7566")], [0.80, 0.83, LINE]]:
			_strip(s, r[0], r[1], r[2], r[3], y[0], y[1], 0.009, Shaper.PLAIN, y[2])
		for i in 3:
			var z := lerpf(r[2], r[3], (i + 0.5) / 3)
			s.decal(Vector3(r[1] + N[r[0]].x * 0.009, 1.12, z), 0.34, 0.34, Shaper.AT.flower, "e" if r[0] == "w" else "w")
	_add(g, s, "炕围")
	# 柜门与抽屉
	s = Shaper.new(3)
	var ic := Color("b08a5c")
	var z0 := _front("东院/中间/碗柜", 0.5) + 0.001
	var z1 := _front("东院/中间/碗柜", 1.6) + 0.001
	for i in 3:
		var x := 10.2 + i * 0.5
		_panel(s, x + 0.025, x + 0.475, 0.26, 0.94, z0, ic, 1 if i != 2 else -1)
		_panel(s, x + 0.025, x + 0.475, 1.06, 1.95, z1, ic, 1 if i != 2 else -1)
	z0 = _front("东院/西间/电视柜", 0.45) + 0.001
	for i in 3: _panel(s, 2.83 + i * 0.52, 3.33 + i * 0.52, 0.26, 0.72, z0, Color("7a3a20"), 1 if i != 2 else -1)
	z0 = _front("西院/住房/柜子", 0.5) + 0.001
	for i in 3: _panel(s, -5.87 + i * 0.55, -5.34 + i * 0.55, 0.26, 0.92, z0, Color("6d3420"), 1 if i != 2 else -1)
	print("柜面 ", z0, " ", z1)
	_add(g, s, "柜门")
	# 小物件
	s = Shaper.new(4)
	_thermos(s, Vector3(4.24, 0.78, -13.56), Color("b3302a"))
	_mug(s, Vector3(4.08, 0.78, -13.44))
	for k: float in [-1.0, 1.0]: s.tube(Vector3(3.6, 1.33, -13.6), Vector3(3.6 + k * 0.15, 1.47, -13.62), 0.004, 0.002, 5, Shaper.PLAIN, Color("b9bec2"))
	_thermos(s, Vector3(-4.38, 1.0, -13.6), Color("2f6a5c"))
	_mug(s, Vector3(-0.55, 0.72, -10.65))
	# 中间屋北墙的挂钟，停在十点十分
	var o := Vector3(9.0, 2.12, -13.85)
	s.tube(o, o + Vector3(0, 0, 0.035), 0.17, 0.17, 28, Shaper.PLAIN, Color("7a2c22"), true)
	s.tube(o + Vector3(0, 0, 0.034), o + Vector3(0, 0, 0.038), 0.148, 0.148, 28, Shaper.PLAIN, Color("eee9dc"), true)
	for i in 12:
		var a := i / 12.0 * TAU
		var d := Vector3(sin(a), cos(a), 0)
		s.tube(o + d * 0.122 + Vector3(0, 0, 0.039), o + d * 0.138 + Vector3(0, 0, 0.039), 0.0032, 0.0032, 4, Shaper.PLAIN, Color("2a2522"))
	for q in [[-60.0, 0.075, 0.0055], [60.0, 0.112, 0.0035]]:
		var d := Vector3(sin(deg_to_rad(q[0])), cos(deg_to_rad(q[0])), 0)
		s.tube(o + Vector3(0, 0, 0.041), o + d * q[1] + Vector3(0, 0, 0.041), q[2], q[2] * 0.6, 4, Shaper.PLAIN, Color("2a2522"))
	# 东间：书、缸子、凳子、木箱、画
	var y := 0.82
	for q in [["35507a", 0.034], ["9a3b2e", 0.026], ["d8c9a0", 0.02], ["4c6b4a", 0.03]]:
		s.at(16.95, y, -8.66, s.rnd(-0.22, 0.22))
		s.box(-0.095, 0, -0.13, 0.095, q[1], 0.13, Shaper.PLAIN, Color(q[0]), {px = [Shaper.PLAIN, Color("e8e0cc")]})
		s.pop()
		y += q[1]
	_mug(s, Vector3(16.6, 0.82, -8.75))
	s.box(16.02, 0.82, -8.95, 16.30, 0.824, -8.76, Shaper.PLAIN, Color("ece4cf"))
	s.solid_box(16.2, 0.58, -9.72, 16.6, 0.62, -9.38, Shaper.WOOD, Shaper.C.wood_light)
	for x: float in [16.23, 16.57]:
		for z: float in [-9.69, -9.41]: s.box(x - 0.018, 0.18, z - 0.018, x + 0.018, 0.58, z + 0.018, Shaper.WOOD, Shaper.C.wood)
	s.solid_box(17.22, 0.18, -11.75, 17.80, 0.72, -10.65, Shaper.PLANK, Color("7c4a30"))
	s.box(17.20, 0.70, -11.77, 17.82, 0.75, -10.63, Shaper.WOOD, Color("6b3d28"))
	s.box(17.26, 0.75, -11.55, 17.76, 0.86, -10.85, Shaper.CLOTH, Color("b5493e"))
	s.box(17.28, 0.86, -11.53, 17.74, 0.96, -10.87, Shaper.CLOTH, Color("3f6690"))
	s.decal(Vector3(17.838, 1.75, -11.2), 0.9, 0.6, Shaper.AT.picture, "w")
	_add(g, s, "小物件")

# ───────── 粒子 ─────────
func _soft(sharp: float) -> GradientTexture2D:
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, sharp, 1.0])
	gr.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = gr
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	return t

func _ramp(offs: Array, alphas: Array) -> GradientTexture1D:
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array(offs)
	var c := PackedColorArray()
	for a: float in alphas: c.append(Color(1, 1, 1, a))
	gr.colors = c
	var t := GradientTexture1D.new()
	t.gradient = gr
	return t

func _quad(size: float, tex: Texture2D, c: Color, add: bool) -> QuadMesh:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if add: m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = tex
	m.albedo_color = c
	m.disable_receive_shadows = true
	m.disable_fog = add
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	q.material = m
	return q

func _fireflies() -> void:
	var g := _group("萤火")
	var quad := _quad(0.07, _soft(0.22), Color(2.2, 3.0, 0.75), true)
	var ramp := _ramp([0.0, 0.10, 0.18, 0.30, 0.42, 0.50, 0.62, 0.76, 0.84, 1.0], [0, 0, 1, 0.75, 0.04, 0.9, 0.7, 0.04, 0.8, 0])
	for q in [["东墙菜园", place * Vector3(16.2, 0.9, 1.2), Vector3(1.3, 0.6, 9), 12], ["西院菜园", place * Vector3(-13.5, 1.0, -9.5), Vector3(4.5, 0.6, 3), 14],
			["玉米地", Vector3(-18, 1.6, -4), Vector3(19, 1.1, 9), 45], ["村路", Vector3(10, 0.9, 21.5), Vector3(42, 0.6, 2.8), 45], ["西墙外", Vector3(10, 1.0, 0), Vector3(8, 0.7, 12), 24],
			["西北树林", Vector3(-95, 1.6, -5), Vector3(30, 1.2, 28), 60], ["村南树林", Vector3(-75, 1.6, 400), Vector3(55, 1.2, 28), 60], ["村南荒院", Vector3(190, 1.0, 400), Vector3(55, 0.7, 35), 60]]:
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = q[2]
		pm.gravity = Vector3.ZERO
		pm.spread = 180.0
		pm.initial_velocity_min = 0.05
		pm.initial_velocity_max = 0.22
		pm.turbulence_enabled = true
		pm.turbulence_noise_strength = 0.35
		pm.turbulence_noise_scale = 2.2
		pm.turbulence_influence_min = 0.03
		pm.turbulence_influence_max = 0.08
		pm.scale_min = 0.6
		pm.scale_max = 1.2
		pm.color_ramp = ramp
		var p := GPUParticles3D.new()
		p.name = q[0]
		p.position = q[1]
		p.amount = q[3]
		p.lifetime = 11.0
		p.preprocess = 11.0
		p.randomness = 1.0
		p.process_material = pm
		p.draw_pass_1 = quad
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.visibility_aabb = AABB(-q[2] - Vector3.ONE * 2, q[2] * 2 + Vector3.ONE * 4)
		g.add_child(p)

func _smoke() -> void:
	var g := _group("炊烟")
	var quad := _quad(1.0, _soft(0.45), Color(0.40, 0.43, 0.60), false)
	var ramp := _ramp([0.0, 0.12, 0.45, 1.0], [0, 0.20, 0.10, 0])
	var cv := Curve.new()
	cv.max_value = 4.0
	cv.add_point(Vector2(0, 0.35))
	cv.add_point(Vector2(1, 3.2))
	var ct := CurveTexture.new()
	ct.curve = cv
	var spots := [["东院灶台", place * Vector3(5.6, 5.3, -12.2)], ["西院炉子", place * Vector3(-5.6, 5.3, -12.3)]]
	var mouths := main.get_node_or_null("村子/烟囱口")
	if mouths:
		for i in range(0, mouths.get_child_count(), 2): spots.append(["邻居家%d" % (i / 2 + 1), mouths.get_child(i).position])
	for q in spots:
		var pm := ParticleProcessMaterial.new()
		pm.direction = Vector3(0.35, 1, 0.1)
		pm.spread = 7.0
		pm.initial_velocity_min = 0.45
		pm.initial_velocity_max = 0.7
		pm.gravity = Vector3(0.05, 0.0, 0.015)
		pm.angle_min = -180.0
		pm.angle_max = 180.0
		pm.scale_curve = ct
		pm.color_ramp = ramp
		pm.turbulence_enabled = true
		pm.turbulence_noise_strength = 0.4
		pm.turbulence_noise_scale = 3.0
		pm.turbulence_influence_min = 0.02
		pm.turbulence_influence_max = 0.06
		var p := GPUParticles3D.new()
		p.name = q[0]
		p.position = q[1]
		p.amount = 36
		p.lifetime = 10.0
		p.preprocess = 10.0
		p.process_material = pm
		p.draw_pass_1 = quad
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(14, 14, 10))
		g.add_child(p)
