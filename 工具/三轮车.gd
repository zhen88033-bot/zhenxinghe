extends SceneTree
# 造农用三轮车：车身、车把（连着前叉）、轮子、一车麻袋各是一个网格，骑起来才能转向、滚动。
#   Godot --path . --headless --script res://工具/三轮车.gd
# 网格每次都重做；物件/三轮车.tscn 已经有了就不碰，要重来加  -- --force
# 车头朝 +x，原点在地面上。轮子和车把的位置跟 脚本/三轮车.gd 开头的数一致。

const OUT := "res://物件/三轮车.tscn"
const MESH := "res://资源/网格/物件_三轮车_%s.res"
const BLUE := Color("2f62a0")
const DARK := Color("26272a")
const RUBBER := Color("1b1a19")
const S := preload("res://工具/造型.gd")

const HUB := Vector3(Trike.FRONT, Trike.WHEEL, 0)  # 前轮轴心
const HEAD := Vector3(0.93, 1.08, 0)               # 车把立管顶上，跟轴心连起来就是转向的轴

func _initialize() -> void:
	var up := (HEAD - HUB).normalized()
	var bar := Transform3D(Basis(up.cross(Vector3.BACK), up, Vector3.BACK), HUB)
	var m := {"车身": _body(), "车把": _bar(bar), "轮": _wheel(), "麻袋": _sacks()}
	for k: String in m:
		var p := MESH % k
		ResourceSaver.save(m[k], p, ResourceSaver.FLAG_COMPRESS)
		m[k].take_over_path(p)
	if FileAccess.file_exists(OUT) and not "--force" in OS.get_cmdline_user_args(): print("保留已有场景 ", OUT)
	else: _scene(m, bar)
	quit()

func _scene(m: Dictionary, bar: Transform3D) -> void:
	var t := Trike.new()
	t.name = "三轮车"
	t.collision_layer = 3  # 挡人，也能对着它按 E
	t.collision_mask = 1
	t.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var cs := CollisionShape3D.new()
	cs.name = "形状"
	var b := BoxShape3D.new()
	b.size = Vector3(2.95, 0.72, 1.24)  # 离地 0.3，底下的坎由轮子去爬
	cs.shape = b
	cs.position = Vector3(-0.03, 0.66, 0)
	t.add_child(cs)
	var frame := Node3D.new()
	frame.name = "车架"
	t.add_child(frame)
	_part(frame, "车身", m["车身"], Transform3D.IDENTITY)
	_part(frame, "货", null, Transform3D.IDENTITY)
	for q in [["左后轮", -1], ["右后轮", 1]]:
		_part(frame, q[0], m["轮"], Transform3D(Basis.IDENTITY, Vector3(Trike.REAR, Trike.WHEEL, q[1] * Trike.TRACK)))
	_part(_part(frame, "车把", m["车把"], bar), "前轮", m["轮"], Transform3D.IDENTITY)
	var eye := Marker3D.new()
	eye.name = "眼睛"
	eye.position = Vector3(0.22, 1.56, 0)
	frame.add_child(eye)
	var a := AudioStreamPlayer3D.new()
	a.name = "声音"
	a.stream = load("res://资源/声音/engine.wav")
	a.position = Vector3(0.4, 0.4, 0)
	t.add_child(a)
	for n in t.find_children("*", "", true, false): n.owner = t
	var ps := PackedScene.new()
	ps.pack(t)
	print("保存 ", OUT, " ", error_string(ResourceSaver.save(ps, OUT)))
	t.free()

func _part(to: Node3D, nm: String, mesh: Mesh, xf: Transform3D) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.name = nm
	n.mesh = mesh
	n.transform = xf
	to.add_child(n)
	return n

func _body() -> ArrayMesh:
	var s := Shaper.new(32)
	# 大梁、横梁、钢板弹簧和后桥
	for z: float in [-0.24, 0.24]:
		s.box(-1.45, 0.5, z - 0.03, 0.7, 0.57, z + 0.03, S.PLAIN, DARK)
		s.path([Vector3(-1.2, 0.5, z * 1.25), Vector3(-1.0, 0.4, z * 1.25), Vector3(-0.8, 0.36, z * 1.25), Vector3(-0.6, 0.4, z * 1.25), Vector3(-0.4, 0.5, z * 1.25)], 0.02, 6, S.PLAIN, DARK)
	for x: float in [-1.42, -0.36, 0.0]: s.box(x, 0.57, -0.56, x + 0.06, 0.62, 0.56, S.PLAIN, DARK)
	s.tube(Vector3(-0.8, 0.29, -0.44), Vector3(-0.8, 0.29, 0.44), 0.032, 0.032, 8, S.PLAIN, DARK, true)
	s.ell(Vector3(-0.8, 0.29, 0), Vector3(0.1, 0.1, 0.11), 10, 6, S.PLAIN, DARK)
	# 车斗
	s.box(-1.5, 0.62, -0.6, 0.06, 0.66, 0.6, S.PLANK, S.C.wood)
	for z: float in [-0.6, 0.57]: s.box(-1.5, 0.62, z, 0.06, 0.98, z + 0.03, S.METAL, BLUE)
	for x: float in [-1.5, 0.03]: s.box(x, 0.62, -0.57, x + 0.03, 0.98, 0.57, S.METAL, BLUE)
	for z: float in [-0.617, 0.6]:
		for x: float in [-1.47, -1.1, -0.73, -0.36, 0.0]: s.box(x, 0.62, z, x + 0.045, 0.97, z + 0.017, S.METAL, S.dim(BLUE, 0.85))
	var rim := [Vector3(-1.485, 0.985, -0.585), Vector3(0.045, 0.985, -0.585), Vector3(0.045, 0.985, 0.585), Vector3(-1.485, 0.985, 0.585), Vector3(-1.485, 0.985, -0.585)]
	s.path(rim, 0.02, 8, S.METAL, S.dim(BLUE, 0.85))
	for z: float in [-0.5, 0.42]: s.box(-1.525, 0.82, z, -1.5, 0.9, z + 0.08, S.METAL, S.C.steel)  # 后挡板的插销
	for z: float in [-0.5, 0.5]:
		s.box(-1.5, 0.505, z - 0.06, -1.45, 0.575, z + 0.06, S.PLAIN, DARK)
		_lens(s, Vector3(-1.502, 0.54, z), Vector3.LEFT, 0.03, Color("e0281c"), 0.35)
	# 座、座箱、发动机、排气管
	s.box(0.12, 0.5, -0.2, 0.6, 0.76, 0.2, S.METAL, BLUE)
	s.box(0.1, 0.76, -0.25, 0.58, 0.84, 0.25, S.PLAIN, DARK)
	s.box(0.13, 0.84, -0.22, 0.55, 0.865, 0.22, S.PLAIN, DARK)
	s.box(0.2, 0.3, -0.13, 0.5, 0.5, 0.13, S.METAL, S.C.steel)
	for i in 5: s.box(0.5 + i * 0.03, 0.33, -0.1, 0.512 + i * 0.03, 0.5, 0.1, S.METAL, S.C.steel)
	s.path([Vector3(0.45, 0.36, 0.12), Vector3(0.3, 0.33, 0.2), Vector3(0.0, 0.36, 0.22)], 0.018, 8, S.METAL, S.C.steel)
	s.tube(Vector3(0.02, 0.36, 0.22), Vector3(-0.4, 0.38, 0.22), 0.045, 0.045, 10, S.METAL, S.C.steel, true)
	# 脚踏板，连着车头的梁
	for z: float in [-0.09, 0.09]: s.path([Vector3(0.6, 0.54, z), Vector3(0.82, 0.7, z * 0.8), Vector3(1.0, 0.87, z * 0.3)], 0.026, 8, S.METAL, BLUE)
	s.box(0.56, 0.4, -0.4, 0.86, 0.43, 0.4, S.METAL, S.dim(BLUE, 0.7))
	for z: float in [-0.2, 0.2]: s.tube(Vector3(0.66, 0.43, z), Vector3(0.64, 0.54, z), 0.018, 0.018, 6, S.PLAIN, DARK)
	var up := (HEAD - HUB).normalized()
	s.tube(HUB + up * 0.56, HUB + up * 0.74, 0.042, 0.042, 12, S.METAL, BLUE, true)
	return s.mesh()

# 都按整车的坐标画，再挪到车把自己的坐标里
func _bar(bar: Transform3D) -> ArrayMesh:
	var s := Shaper.new(33)
	s.push(bar.affine_inverse())
	var up := (HEAD - HUB).normalized()
	var crown := HUB + up * 0.46
	for z: float in [-0.1, 0.1]: s.tube(HUB + Vector3(0, 0, z), crown + Vector3(0, 0, z), 0.022, 0.026, 8, S.METAL, S.C.steel, true)
	s.tube(crown - Vector3(0, 0, 0.12), crown + Vector3(0, 0, 0.12), 0.034, 0.034, 8, S.PLAIN, DARK, true)
	s.tube(crown, HEAD, 0.026, 0.026, 10, S.METAL, S.C.steel, true)
	s.tube(HUB - Vector3(0, 0, 0.13), HUB + Vector3(0, 0, 0.13), 0.02, 0.02, 8, S.METAL, S.C.steel, true)
	# 挡泥板
	for i in 10:
		var a := [deg_to_rad(15 + i * 14.0), deg_to_rad(29 + i * 14.0)]
		var p := a.map(func(k): return HUB + Vector3(cos(k), sin(k), 0) * 0.35)
		var n := a.map(func(k): return Vector3(cos(k), sin(k), 0))
		var w := Vector3(0, 0, 0.085)
		for k in [[p[0] - w, n[0]], [p[1] - w, n[1]], [p[1] + w, n[1]], [p[0] - w, n[0]], [p[1] + w, n[1]], [p[0] + w, n[0]]]: s.v(k[0], k[1], BLUE, S.METAL)
		for z: float in [-0.085, 0.085]:
			var o := Vector3(0, 0, z)
			s.quad(p[0] + o, p[1] + o, p[1] + o - n[1] * 0.04, p[0] + o - n[0] * 0.04, Vector3(0, 0, signf(z)), S.METAL, BLUE)
	for z: float in [-0.088, 0.088]: s.tube(HUB + up * 0.3 + Vector3(0, 0, z), HUB + Vector3(-0.2, 0.28, z), 0.008, 0.008, 6, S.METAL, S.C.steel)
	# 车把、把套、刹车、后视镜
	s.path([Vector3(0.79, 1.13, -0.4), Vector3(0.86, 1.15, -0.2), HEAD, Vector3(0.86, 1.15, 0.2), Vector3(0.79, 1.13, 0.4)], 0.014, 8, S.METAL, S.C.steel)
	for k: float in [-1, 1]:
		s.tube(Vector3(0.72, 1.115, k * 0.5), Vector3(0.79, 1.13, k * 0.37), 0.02, 0.02, 8, S.PLAIN, RUBBER, true)
		s.tube(Vector3(0.82, 1.135, k * 0.36), Vector3(0.79, 1.11, k * 0.5), 0.006, 0.006, 5, S.METAL, S.C.steel)
		s.path([Vector3(0.83, 1.14, k * 0.3), Vector3(0.86, 1.26, k * 0.38), Vector3(0.85, 1.33, k * 0.45)], 0.006, 5, S.PLAIN, DARK)
		s.ell(Vector3(0.86, 1.37, k * 0.46), Vector3(0.018, 0.045, 0.075), 12, 8, S.PLAIN, DARK)
		s.ell(Vector3(0.848, 1.37, k * 0.46), Vector3(0.01, 0.037, 0.065), 12, 8, S.METAL, S.C.alu)
	s.tube(HEAD, HEAD + Vector3(-0.015, 0.06, 0), 0.045, 0.05, 14, S.PLAIN, DARK, true, S.PLAIN, Color("cfd2cc"))
	# 大灯
	s.tube(crown + up * 0.22, Vector3(1.1, 0.97, 0), 0.016, 0.016, 6, S.PLAIN, DARK)
	s.ell(Vector3(1.11, 0.97, 0), Vector3(0.1, 0.1, 0.1), 16, 10, S.METAL, S.C.alu)
	s.tube(Vector3(1.14, 0.97, 0), Vector3(1.2, 0.97, 0), 0.1, 0.105, 18, S.METAL, S.C.alu)
	_lens(s, Vector3(1.19, 0.97, 0), Vector3.RIGHT, 0.1, Color("f4ead0"), 0.8)
	s.pop()
	return s.mesh()

# 会发光的圆片；glow 由 脚本/三轮车.gd 按开没开灯来调
func _lens(s: Shaper, o: Vector3, n: Vector3, r: float, c: Color, light: float) -> void:
	var u := n.cross(Vector3.UP)
	for i in 18:
		for a: Vector3 in [Vector3.ZERO, u * cos(i / 18.0 * TAU) + Vector3.UP * sin(i / 18.0 * TAU), u * cos((i + 1) / 18.0 * TAU) + Vector3.UP * sin((i + 1) / 18.0 * TAU)]:
			s.v(o + a * r, n, c, S.GLOW, light)

# 轮子：原点在轴心，轴是 z
func _wheel() -> ArrayMesh:
	var s := Shaper.new(34)
	var r := Trike.WHEEL
	s.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
	s.lathe(Vector3.ZERO, [[0.195, -0.045], [0.235, -0.056], [r - 0.02, -0.048], [r - 0.006, -0.025], [r - 0.004, 0.0], [r - 0.006, 0.025], [r - 0.02, 0.048], [0.235, 0.056], [0.195, 0.045]], 28, S.PLAIN, RUBBER)
	s.lathe(Vector3.ZERO, [[0.2, -0.046], [0.185, -0.04], [0.175, 0.0], [0.185, 0.04], [0.2, 0.046]], 28, S.METAL, S.C.steel)
	s.lathe(Vector3.ZERO, [[0.0, -0.07], [0.035, -0.07], [0.045, -0.03], [0.045, 0.03], [0.035, 0.07], [0.0, 0.07]], 12, S.METAL, S.C.steel)
	s.pop()
	for i in 28:  # 胎纹
		s.push(Transform3D(Basis(Vector3.BACK, i / 28.0 * TAU), Vector3.ZERO))
		var z := 0.0 if i % 2 else -0.045
		s.box(r - 0.012, -0.014, z, r, 0.014, z + 0.045, S.PLAIN, RUBBER)
		s.pop()
	for i in 20:  # 辐条
		var a := i / 20.0 * TAU
		var k := -1.0 if i % 2 else 1.0
		s.tube(Vector3(cos(a + 0.5 * k) * 0.04, sin(a + 0.5 * k) * 0.04, k * 0.045), Vector3(cos(a) * 0.185, sin(a) * 0.185, k * 0.01), 0.005, 0.005, 4, S.METAL, S.C.alu)
	return s.mesh()

func _sacks() -> ArrayMesh:
	var s := Shaper.new(35)
	for q in [[-1.12, 0.79, -0.22, 0.3], [-1.08, 0.78, 0.24, -0.2], [-0.6, 0.79, 0.02, 1.4], [-0.95, 0.97, 0.03, 0.9]]:
		s.at(q[0], q[1], q[2], q[3])
		s.ell(Vector3.ZERO, Vector3(0.33, 0.135, 0.2), 14, 9, S.CLOTH, s.vary(Color("d3ccb8"), 0.08), 0.06)
		s.pop()
	return s.mesh()
