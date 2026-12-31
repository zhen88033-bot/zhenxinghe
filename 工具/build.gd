extends SceneTree
# 一次性搭建工具：读 工具/数据 里的几何，生成网格、物件和两个院子。村子由 工具/村子.gd 照卫星图生成。
#   Godot --path . --script res://工具/build.gd
# 只重做叶子的网格，不碰任何场景：  -- --mesh
# 不能加 --headless：无头模式不保存野草、玉米地这类批量实例。
# 已经存在的场景不会被覆盖（免得冲掉你在编辑器里的改动）；确实要重来时加参数  -- --force
# 只重做某一处，别的都不碰：  -- 西院      （可以写几个：-- 西院 东院）

const D := "res://工具/数据/"
var bin: PackedByteArray
var data: Dictionary
var force := false
var only: PackedStringArray  # 只重做这些场景
var mats := {}
var pre := {}      # 物件名 -> [PackedScene]
var pre_mesh := {} # 物件名 -> [Mesh]

func _initialize() -> void:
	force = "--force" in OS.get_cmdline_user_args()
	bin = FileAccess.get_file_as_bytes(D + "geo.bin")
	data = JSON.parse_string(FileAccess.get_file_as_string(D + "scene.json"))
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--"): only.append(a)
	if "--mesh" in OS.get_cmdline_user_args():
		_meshes_only()
		return
	if only.is_empty(): _materials()
	else:
		for k in [["solid", "实体"], ["two", "叶与布"], ["atlas", "贴画"], ["glass", "玻璃"]]: mats[k[0]] = load("res://资源/%s.tres" % k[1])
	_prefabs()
	_animals()
	if only.is_empty(): _stars()
	var roots := {}
	for o in data.objects:
		if _wanted(o.name): _object(roots, o)
		elif o.name == "村子/地面" and only.is_empty(): _mesh(o.mesh, o.name)  # 工具/村子.gd 拿它当底子
	for p in data.place: if _wanted(p.group): _place(roots, p)
	for d in data.doors: if _wanted(DOOR_AT[d.name]): _door(roots, d)
	_place_animals(roots)
	_multi(roots)
	_lamps(roots)
	_rooms(roots)
	_zones(roots)
	for k in roots:
		_save_scene(roots[k], "res://场景/%s.tscn" % k)
		roots[k].free()
	if only.is_empty():
		_player()
		_ui()
		_main()
	print("搭建完成")
	quit()

# 只重做经过细化的网格：带叶子的物件。场景文件一个都不动
func _meshes_only() -> void:
	for k in [["solid", "实体"], ["two", "叶与布"], ["atlas", "贴画"], ["glass", "玻璃"]]: mats[k[0]] = load("res://资源/%s.tres" % k[1])
	for k: String in data.prefabs:
		var vs: Array = data.prefabs[k]
		for i in vs.size():
			if vs[i].mesh.has("two"): _mesh(vs[i].mesh, "物件_" + (k if vs.size() == 1 else "%s%d" % [k, i + 1]))
	print("网格重做完成")
	quit()

const DOOR_AT := {"中间屋门": "东院/中间", "东间屋门": "东院/东间", "西间内门": "东院/西间", "共墙栅栏门": "东院", "凉房门": "东院/凉房", "大门": "东院/大门", "西院屋门": "西院/住房", "羊圈门": "西院/羊圈"}

func _wanted(path: String) -> bool: return not path.begins_with("村子") and (only.is_empty() or path.get_slice("/", 0) in only)

func v3(a) -> Vector3: return Vector3(a[0], a[1], a[2])

func _save_scene(root: Node, path: String) -> void:
	if FileAccess.file_exists(path) and not force and not path.get_file().get_basename() in only:
		print("保留已有场景 ", path)
		return
	_own(root, root)
	var ps := PackedScene.new()
	ps.pack(root)
	var e := ResourceSaver.save(ps, path)
	if e: push_error("保存失败 %s %d" % [path, e])

func _own(n: Node, root: Node) -> void:
	for c in n.get_children():
		c.owner = root
		if c.scene_file_path.is_empty(): _own(c, root)

func _shader_mat(path: String, name: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://着色器/%s.gdshader" % path)
	ResourceSaver.save(m, "res://资源/%s.tres" % name)
	m.take_over_path("res://资源/%s.tres" % name)
	return m

func _materials() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var b := PackedByteArray()
	b.resize(256 * 256 * 4)
	for i in b.size(): b[i] = rng.randi() & 255
	var img := Image.create_from_data(256, 256, false, Image.FORMAT_RGBA8, b)
	img.generate_mipmaps()
	var noise := ImageTexture.create_from_image(img)
	ResourceSaver.save(noise, "res://资源/贴图/噪声.res")
	noise.take_over_path("res://资源/贴图/噪声.res")
	for k in [["solid", "实体"], ["two", "叶与布"]]:
		var m := _shader_mat(k[1], k[1])
		m.set_shader_parameter("noise_tex", noise)
		ResourceSaver.save(m)
		mats[k[0]] = m
	var a := _shader_mat("贴画", "贴画")
	a.set_shader_parameter("atlas", load("res://资源/贴图/贴画.png"))
	ResourceSaver.save(a)
	mats.atlas = a
	var g := StandardMaterial3D.new()
	g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	g.albedo_color = Color(0.75, 0.85, 0.95, 0.06)
	g.roughness = 0.04
	g.metallic_specular = 0.6
	g.cull_mode = BaseMaterial3D.CULL_DISABLED
	ResourceSaver.save(g, "res://资源/玻璃.tres")
	g.take_over_path("res://资源/玻璃.tres")
	mats.glass = g

func _floats(o: int, n: int) -> PackedFloat32Array:
	return bin.slice(o, o + n * 4).to_float32_array()

func _surface(am: ArrayMesh, s: Dictionary, mat: Material, name := "") -> void:
	var n := int(s.n)
	var p := _floats(int(s.p), n * 3)
	var nr := _floats(int(s.nr), n * 3)
	var c := _floats(int(s.c), n * 4)
	var u := _floats(int(s.u), n * 2)
	var w := _floats(int(s.s), n * 2)
	var P := PackedVector3Array(); P.resize(n)
	var N := PackedVector3Array(); N.resize(n)
	var C := PackedColorArray(); C.resize(n)
	var U := PackedVector2Array(); U.resize(n)
	var S := PackedVector2Array(); S.resize(n)
	for i in n:
		P[i] = Vector3(p[i * 3], p[i * 3 + 1], p[i * 3 + 2])
		N[i] = Vector3(nr[i * 3], nr[i * 3 + 1], nr[i * 3 + 2]).normalized()
		C[i] = Color(c[i * 4], c[i * 4 + 1], c[i * 4 + 2], c[i * 4 + 3])
		U[i] = Vector2(u[i * 2], u[i * 2 + 1])
		S[i] = Vector2(w[i * 2], 0)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = P
	a[Mesh.ARRAY_NORMAL] = N
	a[Mesh.ARRAY_COLOR] = C
	a[Mesh.ARRAY_TEX_UV] = U
	a[Mesh.ARRAY_TEX_UV2] = S
	if mat == mats.two: a = Refine.leaves(a, "树" in name)
	var st := SurfaceTool.new()
	st.create_from_arrays(a)
	st.index()
	st.optimize_indices_for_cache()
	st.set_material(mat)
	st.commit(am)

func _mesh(m: Dictionary, name: String) -> ArrayMesh:
	var am := ArrayMesh.new()
	for k in ["solid", "two", "atlas", "glass"]:
		if m.has(k):
			_surface(am, m[k], mats[k], name)
			am.surface_set_name(am.get_surface_count() - 1, {solid = "实体", two = "叶与布", atlas = "贴画", glass = "玻璃"}[k])
	var path := "res://资源/网格/%s.res" % name.replace("/", "_")
	ResourceSaver.save(am, path, ResourceSaver.FLAG_COMPRESS)
	am.take_over_path(path)
	return am

func _solids(parent: Node3D, o: Dictionary) -> void:
	if o.cols.is_empty() and o.obbs.is_empty(): return
	var sb := StaticBody3D.new()
	sb.name = "碰撞"
	parent.add_child(sb)
	for c in o.cols:
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = v3(c.s).max(Vector3.ONE * 0.01)
		cs.shape = b
		cs.position = v3(c.c)
		sb.add_child(cs, true)
	for c in o.obbs:
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = v3(c.s)
		cs.shape = b
		var x := v3(c.u)
		var y := v3(c.n)
		cs.transform = Transform3D(Basis(x, y, x.cross(y)), v3(c.c))
		sb.add_child(cs, true)

func _node_for(o: Dictionary, mesh_name: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh(o.mesh, mesh_name)
	_solids(mi, o)
	return mi

func _prefabs() -> void:
	for k: String in data.prefabs:
		pre[k] = []
		pre_mesh[k] = []
		var vs: Array = data.prefabs[k]
		for i in vs.size():
			var nm := k if vs.size() == 1 else "%s%d" % [k, i + 1]
			if not only.is_empty() and FileAccess.file_exists("res://物件/%s.tscn" % nm):
				pre[k].append(load("res://物件/%s.tscn" % nm))
				var old: MeshInstance3D = pre[k][-1].instantiate()
				pre_mesh[k].append(old.mesh)
				old.free()
				continue
			var mi := _node_for(vs[i], "物件_" + nm)
			mi.name = nm
			if k in ["灯泡", "檐灯"]:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.set_instance_shader_parameter("glow", 9.0)
				var l := OmniLight3D.new()
				l.name = "光"
				l.light_color = Color(1, 0.66, 0.36).linear_to_srgb()
				l.light_energy = 5.0
				l.omni_range = 16.0
				l.omni_attenuation = 0.95
				l.light_size = 0.07
				l.shadow_enabled = true
				l.shadow_bias = 0.04
				l.shadow_normal_bias = 1.0
				l.light_specular = 0.5
				mi.add_child(l)
			var path := "res://物件/%s.tscn" % nm
			_save_scene(mi, path)
			pre[k].append(load(path))
			pre_mesh[k].append(mi.mesh)

func _group(roots: Dictionary, path: String) -> Node3D:
	var parts := path.split("/")
	if not roots.has(parts[0]):
		var r := Node3D.new()
		r.name = parts[0]
		roots[parts[0]] = r
	var n: Node3D = roots[parts[0]]
	for i in range(1, parts.size()):
		var c := n.get_node_or_null(NodePath(parts[i])) as Node3D
		if c == null:
			c = Node3D.new()
			c.name = parts[i]
			n.add_child(c)
		n = c
	return n

func _object(roots: Dictionary, o: Dictionary) -> void:
	var path: String = o.name
	var mi := _node_for(o, path)
	mi.name = path.get_file()
	mi.position = v3(o.o)
	_group(roots, path.get_base_dir()).add_child(mi)

func _place(roots: Dictionary, p: Dictionary) -> void:
	var n: Node3D = pre[p.name][int(p.v)].instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	n.name = p.name
	n.position = v3(p.p)
	n.rotation.y = p.r
	n.scale = Vector3.ONE * p.s
	_group(roots, p.group).add_child(n, true)

func _door(roots: Dictionary, d: Dictionary) -> void:
	var b := AnimatableBody3D.new()
	b.set_script(load("res://脚本/门.gd"))
	b.sync_to_physics = false
	b.title = d.name
	b.open_angle = rad_to_deg(d.ang)
	b.is_open = d.open > 0
	b.hinge = 0.05
	b.gap = 0.02 if d.name == "西间内门" else 0.008
	b.collision_layer = 3
	b.collision_mask = 0
	b.position = v3(d.h)
	if d.axis == "z": b.rotation.y = -PI / 2
	b.name = d.name
	var gr := _group(roots, DOOR_AT[d.name])
	var other := gr.get_node_or_null(NodePath(String(d.name)))
	if other:
		b.name = String(d.name) + "右扇"
		b.other_leaf = other
		other.other_leaf = b
	gr.add_child(b)
	var mi := MeshInstance3D.new()
	mi.name = "门扇"
	mi.mesh = _mesh(d.mesh, "门_" + b.name)
	mi.position.x = d.x0
	b.add_child(mi)
	var cs := CollisionShape3D.new()
	cs.name = "形状"
	var bx := BoxShape3D.new()
	bx.size = Vector3(d.w, d.ht, 0.1)
	cs.shape = bx
	cs.position = Vector3(d.x0 + d.w / 2, d.ht / 2, 0)
	b.add_child(cs)
	var s := AudioStreamPlayer3D.new()
	s.name = "声音"
	s.stream = load("res://资源/声音/door.wav")
	s.position = cs.position
	s.volume_db = -4
	b.add_child(s)

# 动物：每种一个场景，动作写在 脚本/ 里的 羊、狗、鸡
func _animals() -> void:
	for a in [["羊_站_黑脸", "羊", {"身": "羊身_站", "头": "羊头_黑脸"}], ["羊_站_白脸", "羊", {"身": "羊身_站", "头": "羊头_白脸"}],
			["羊_卧_黑脸", "羊", {"身": "羊身_卧", "头": "羊头_黑脸"}], ["羊_卧_白脸", "羊", {"身": "羊身_卧", "头": "羊头_白脸"}],
			["狗", "狗", {"身": "狗身", "头": "狗头", "尾": "狗尾"}],
			["鸡_红公鸡", "鸡", {"身": "鸡_红公鸡"}], ["鸡_棕", "鸡", {"身": "鸡_棕"}], ["鸡_白", "鸡", {"身": "鸡_白"}], ["鸡_黑", "鸡", {"身": "鸡_黑"}]]:
		var path := "res://物件/%s.tscn" % a[0]
		if FileAccess.file_exists(path) and not force: continue
		var n := Node3D.new()
		n.name = a[0]
		n.set_script(load("res://脚本/%s.gd" % a[1]))
		for part in a[2]:
			var mp := "res://资源/网格/动物_%s.res" % a[2][part]
			var mi := MeshInstance3D.new()
			mi.name = part
			mi.mesh = load(mp) if FileAccess.file_exists(mp) else _mesh(data.animals[a[2][part]], "动物_" + a[2][part])
			n.add_child(mi)
		var lying: bool = "卧" in a[0]
		if a[1] == "羊":
			n.lying = lying
			n.get_node("头").position = Vector3(0.58, 0.56 if lying else 0.9, 0)
		elif a[1] == "狗":
			n.get_node("头").position = Vector3(0.10, 0.71, 0)
			n.get_node("尾").position = Vector3(-0.38, 0.10, 0)
		if a[1] != "鸡":
			var h := 0.8 if a[1] == "狗" else (0.65 if lying else 1.0)
			var w := 0.5 if a[1] == "狗" else 0.76
			_solids(n, {cols = [{c = [0, h / 2, 0], s = [w, h, w]}], obbs = []})
		_save_scene(n, path)
		n.free()

func _place_animals(roots: Dictionary) -> void:
	if _wanted("东院"):
		var cats: Node3D = load("res://物件/两只猫.tscn").instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		cats.position = Vector3(3.1, 0, 1.6)
		_group(roots, "东院").add_child(cats)
	if not _wanted("西院"): return
	for a in [["羊_站_黑脸", -16.2, 0, 5.4, 0.15, 0], ["羊_卧_白脸", -18.6, 0.03, 1.2, 0.6, 2], ["羊_卧_黑脸", -18.4, 0.03, 5.8, -1.1, 4],
			["羊_卧_白脸", -18.7, 0.03, 4.2, 0.1, 1], ["羊_站_白脸", -16.3, 0, 1.2, -2.2, 3], ["羊_卧_黑脸", -18.4, 0.03, 2.5, 2.4, 5],
			["狗", -17.2, 0, 12.6, 0.6, 0],
			["鸡_棕", -12.3, 0, -1.8, -0.6, 0], ["鸡_白", -10.7, 0, -2.2, -2.5, 1], ["鸡_黑", -13.2, 0, -1.4, 1.0, 2], ["鸡_棕", -13.2, 0.475, -4.1, 1.4, 3],
			["鸡_白", -12.6, 0.475, -4.1, 1.6, 4], ["鸡_棕", -11.9, 0.475, -4.1, 1.5, 5], ["鸡_黑", -11.2, 0.875, -4.1, 1.6, 6], ["鸡_红公鸡", -10.2, 1.44, -3.2, 1.1, 7]]:
		var n: Node3D = load("res://物件/%s.tscn" % a[0]).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		n.name = a[0]
		n.position = Vector3(a[1], a[2], a[3])
		n.rotation.y = a[4]
		n.phase = a[5]
		if a[0].begins_with("鸡"): n.pecking = a[2] == 0
		_group(roots, {"羊": "西院/羊圈", "狗": "西院/狗窝", "鸡": "西院/鸡窝"}[a[0][0]]).add_child(n, true)

func _multi(roots: Dictionary) -> void:
	for m in data.multi:
		if not _wanted(m.name): continue
		var vs: Array = pre_mesh[m.pre]
		for k in vs.size():
			var xf: Array[Transform3D] = []
			for i in range(k, m.list.size(), vs.size()):
				var q: Array = m.list[i]
				xf.append(Transform3D(Basis(Vector3.UP, q[3]).scaled(Vector3.ONE * q[4]), Vector3(q[0], q[1], q[2])))
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = vs[k]
			mm.instance_count = xf.size()
			for i in xf.size(): mm.set_instance_transform(i, xf[i])
			var mi := MultiMeshInstance3D.new()
			mi.name = "%s%d" % [String(m.name).get_file(), k + 1]
			mi.multimesh = mm
			if m.pre != "玉米": mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if m.pre == "草丛":
				mi.visibility_range_end = 120
			_group(roots, m.name).add_child(mi)

func _lamps(roots: Dictionary) -> void:
	for q in [[0, "东院/西间", "灯泡"], [1, "东院/中间", "灯泡"], [2, "东院/东间", "灯泡"], [4, "东院/北房", "檐灯"], [6, "东院/大门", "灯泡"], [3, "西院/住房", "灯泡"], [5, "西院", "檐灯"]]:
		if not _wanted(q[1]): continue
		var l: Dictionary = data.lamps[q[0]]
		var n: Node3D = pre[q[2]][0].instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		n.name = "灯"
		n.position = v3(l.p)
		n.set_instance_shader_parameter("glow", l.e)
		var g := _group(roots, q[1])
		g.add_child(n)
		g.set_editable_instance(n, true)
		_lamp_fix.append([n, l])

var _lamp_fix := []

func _rooms(roots: Dictionary) -> void:
	for q in _lamp_fix:
		var lt: OmniLight3D = q[0].get_node("光")
		lt.light_color = Color(q[1].c[0], q[1].c[1], q[1].c[2]).linear_to_srgb()
		lt.light_energy = q[1].k * (0.18 if q[1].has("arm") else 0.335)
		lt.omni_range = q[1].r
	# 屋里不吃天光：每间一个室内反射探针
	for r in [["东院/西间", 3.0, 5.7, 12.0], ["东院/中间", 9.0, 5.76, 12.0], ["东院/东间", 15.0, 5.7, 12.0], ["西院/住房", -3.25, 6.2, 12.0]]:
		if not _wanted(r[0]): continue
		var p := ReflectionProbe.new()
		p.name = "室内"
		p.position = Vector3(r[1], 1.5, -11)
		p.size = Vector3(minf(r[2] + 0.4, 6.4), 3.0, 6.1)  # 盒子要伸进墙里，贴着墙面会漏进天光
		p.interior = true
		p.blend_distance = 0.05
		p.box_projection = true
		p.ambient_mode = ReflectionProbe.AMBIENT_COLOR
		p.ambient_color = Color(1, 0.72, 0.46)
		p.ambient_color_energy = 0.3
		p.intensity = 0.6
		_group(roots, r[0]).add_child(p)

func _zones(roots: Dictionary) -> void:
	for z in data.zones:
		var nm: String = z[0]
		var root := "村子" if nm == "村路" else ("西院" if nm in ["西院", "西院住房", "西院菜园", "鸡窝", "羊圈", "木材房", "狗窝"] else "东院")
		if not _wanted(root): continue
		var a := Area3D.new()
		a.name = nm
		a.add_to_group("地名", true)
		a.monitoring = false
		a.monitorable = false
		a.collision_layer = 0
		a.collision_mask = 0
		a.position = Vector3((z[1] + z[2]) / 2, 1.6, (z[3] + z[4]) / 2)
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(z[2] - z[1], 4.4, z[4] - z[3])
		cs.shape = b
		a.add_child(cs)
		_group(roots, root + "/地名").add_child(a)

func _stars() -> void:
	var root := Node3D.new()
	root.name = "星空"
	var cube: Cubemap = load("res://资源/星河.res")
	for k in [["near", "较近的星带", true, -2], ["far", "远处的星", false, -3]]:
		var s: Dictionary = data.stars[k[0]]
		var n := int(s.n)
		var f := _floats(int(s.o), n * 9)
		var P := PackedVector3Array(); P.resize(n * 4)
		var C := PackedColorArray(); C.resize(n * 4)
		var U := PackedVector2Array(); U.resize(n * 4)
		var S := PackedVector2Array(); S.resize(n * 4)
		var I := PackedInt32Array(); I.resize(n * 6)
		for i in n:
			var o := i * 9
			for j in 4:
				P[i * 4 + j] = Vector3(f[o], f[o + 1], f[o + 2])
				C[i * 4 + j] = Color(f[o + 3] / 1.25, f[o + 4] / 1.25, f[o + 5] / 1.25, f[o + 6])
				U[i * 4 + j] = Vector2(j & 1, j >> 1)
				S[i * 4 + j] = Vector2(f[o + 7] / 8.0, f[o + 8])
			for j in 6: I[i * 6 + j] = i * 4 + [0, 1, 2, 1, 3, 2][j]
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = P
		a[Mesh.ARRAY_COLOR] = C
		a[Mesh.ARRAY_TEX_UV] = U
		a[Mesh.ARRAY_TEX_UV2] = S
		a[Mesh.ARRAY_INDEX] = I
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		am.custom_aabb = AABB(Vector3.ONE * -8000, Vector3.ONE * 16000)
		var mp := "res://资源/网格/%s.res" % k[1]
		ResourceSaver.save(am, mp, ResourceSaver.FLAG_COMPRESS)
		am.take_over_path(mp)
		var m := _shader_mat("星星", k[1])
		m.set_shader_parameter("sky_cube", cube)
		m.set_shader_parameter("near_belt", k[2])
		m.set_shader_parameter("star_size", 0.88)
		m.render_priority = k[3]
		ResourceSaver.save(m)
		_sky_layer(root, k[1], am, m)
	_sky_layer(root, "真实的星", load("res://资源/网格/真实的星.res"), load("res://资源/真实的星.tres"))  # 由 工具/真实星空.gd 生成
	var qm := QuadMesh.new()
	qm.custom_aabb = AABB(Vector3.ONE * -8000, Vector3.ONE * 16000)
	var cm := _shader_mat("星带与云", "星带与云")
	cm.set_shader_parameter("sky_cube", cube)
	cm.render_priority = -1
	ResourceSaver.save(cm)
	_sky_layer(root, "辉光与云", qm, cm)
	_save_scene(root, "res://场景/星空.tscn")

func _sky_layer(root: Node3D, nm: String, mesh: Mesh, m: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	root.add_child(mi)

func _player() -> void:
	var p := CharacterBody3D.new()
	p.name = "玩家"
	p.set_script(load("res://脚本/玩家.gd"))
	p.add_to_group("玩家", true)
	p.collision_layer = 4
	p.collision_mask = 1
	p.floor_snap_length = 0.35
	p.floor_max_angle = deg_to_rad(48)
	var cs := CollisionShape3D.new()
	cs.name = "身体"
	var c := CapsuleShape3D.new()
	c.radius = 0.25
	c.height = 1.75
	cs.shape = c
	cs.position.y = 0.875
	p.add_child(cs)
	var cam := Camera3D.new()
	cam.name = "镜头"
	cam.position.y = 1.65
	cam.rotation.x = 0.30
	cam.fov = 72
	cam.near = 0.05
	cam.far = 7000
	p.add_child(cam)
	var r := RayCast3D.new()
	r.name = "视线"
	r.target_position = Vector3(0, 0, -2.7)
	r.collision_mask = 3
	cam.add_child(r)
	var s := AudioStreamPlayer.new()
	s.name = "脚步"
	s.stream = load("res://资源/声音/step.wav")
	s.volume_db = -10
	p.add_child(s)
	_save_scene(p, "res://场景/玩家.tscn")

func _label(nm: String, size: int, anchor_y: float, h: float, f: Font) -> Label:
	var l := Label.new()
	l.name = nm
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(0.91, 0.89, 0.84))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("outline_size", 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.anchor_right = 1
	l.anchor_top = anchor_y
	l.anchor_bottom = anchor_y
	l.offset_top = -h / 2
	l.offset_bottom = h / 2
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _ui() -> void:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Noto Serif SC", "Source Han Serif SC", "STSong", "SimSun", "Microsoft YaHei"])
	ResourceSaver.save(f, "res://资源/字体.tres")
	f.take_over_path("res://资源/字体.tres")
	var u := CanvasLayer.new()
	u.name = "界面"
	u.process_mode = Node.PROCESS_MODE_ALWAYS
	u.set_script(load("res://脚本/界面.gd"))
	u.add_child(_label("地名", 24, 0.05, 40, f))
	for key in ["互动", "按键"]:
		var row := preload("res://脚本/快捷提示.gd").new()
		row.name = key
		row.anchor_right = 1
		if key == "按键":
			row.vertical = true
			row.anchor_bottom = 1
			row.offset_left = 22
			row.offset_bottom = -22
		else:
			row.anchor_top = 0.6
			row.anchor_bottom = 0.6
			row.offset_top = -20
			row.offset_bottom = 20
		u.add_child(row)
	u.add_child(_label("仪表", 21, 0.78, 40, f))
	for k in [["暂停", Color(0.02, 0.024, 0.05, 0.6), "已暂停", "点击继续　　按 Q 退出"]]:
		var r := ColorRect.new()
		r.name = k[0]
		r.color = k[1]
		r.anchor_right = 1
		r.anchor_bottom = 1
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.visible = false
		r.add_child(_label("大字", 46, 0.46, 80, f))
		r.add_child(_label("小字", 18, 0.54, 40, f))
		r.get_child(0).text = k[2]
		r.get_child(1).text = k[3]
		u.add_child(r)
	_save_scene(u, "res://场景/界面.tscn")

func _main() -> void:
	var root := Node3D.new()
	root.name = "主场景"
	var we := WorldEnvironment.new()
	we.name = "环境"
	var e := Environment.new()
	var sky := Sky.new()
	var sm := _shader_mat("天空", "天空")
	sm.set_shader_parameter("sky_cube", load("res://资源/星河.res"))
	sm.set_shader_parameter("milky_way", load("res://资源/银河.res"))
	sm.set_shader_parameter("moon_face", load("res://资源/贴图/月面.res"))
	ResourceSaver.save(sm)
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_color = Color(0.50, 0.56, 0.74)
	e.ambient_light_energy = 0.72
	e.ambient_light_sky_contribution = 0.5
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 1.0
	e.ssao_enabled = true
	e.ssao_radius = 1.2
	e.ssao_intensity = 2.2
	e.glow_enabled = true
	e.glow_intensity = 0.5
	e.glow_bloom = 0.02
	e.glow_hdr_threshold = 0.9
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	e.fog_enabled = true
	e.fog_density = 0.0007
	e.fog_aerial_perspective = 1.0
	e.fog_sky_affect = 0.0
	e.fog_light_energy = 0.0
	e.volumetric_fog_enabled = true
	e.volumetric_fog_density = 0.0035
	e.volumetric_fog_albedo = Color(0.8, 0.85, 1)
	e.volumetric_fog_anisotropy = 0.45
	e.volumetric_fog_length = 90.0
	e.volumetric_fog_ambient_inject = 0.15
	e.volumetric_fog_sky_affect = 0.0
	ResourceSaver.save(e, "res://资源/夜.tres")
	e.take_over_path("res://资源/夜.tres")
	we.environment = e
	root.add_child(we)
	var l := DirectionalLight3D.new()
	l.name = "星光"
	l.basis = Basis.looking_at(-Vector3(-0.42, 0.80, 0.44))
	l.light_color = Color(0.62, 0.70, 1.0)
	l.light_energy = 0.85
	l.shadow_normal_bias = 2.5
	l.shadow_bias = 0.06
	l.light_angular_distance = 0.7
	l.light_specular = 0.3
	l.shadow_enabled = true
	l.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	l.directional_shadow_split_1 = 0.25
	l.directional_shadow_max_distance = 72
	root.add_child(l)
	var sun: DirectionalLight3D = l.duplicate()  # 方向、颜色、明暗由 脚本/昼夜.gd 管
	sun.name = "日光"
	sun.basis = Basis.looking_at(Vector3(0, -0.866, -0.5))
	sun.light_color = Color(1, 0.96, 0.9)
	sun.light_energy = 1.9
	sun.light_volumetric_fog_energy = 0.5
	sun.light_angular_distance = 0.5
	sun.light_specular = 0.4
	sun.visible = false
	root.add_child(sun)
	for s in ["星空", "村子", "东院", "西院", "点缀", "玩家", "界面"]:
		if not ResourceLoader.exists("res://场景/%s.tscn" % s): continue  # 点缀 由 工具/点缀.gd 生成
		var n: Node = load("res://场景/%s.tscn" % s).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		root.add_child(n)
		if s in ["东院", "西院"]: n.transform = Shaper.home_xf()
		if s == "玩家": n.transform = Shaper.home_xf() * Transform3D(Basis.IDENTITY, Vector3(9.6, 0.05, 6.2))
		if s == "界面": n.player = root.get_node("玩家")
	for q in [["虫鸣", "crickets", -17.0], ["夜风", "wind", -15.0]]:
		var a := AudioStreamPlayer.new()
		a.name = q[0]
		a.stream = load("res://资源/声音/%s.wav" % q[1])
		a.volume_db = q[2]
		a.autoplay = true
		root.add_child(a)
	var dn := DayNight.new()
	dn.name = "昼夜"
	root.add_child(dn)
	for q in [["world", "环境"], ["starlight", "星光"], ["sunlight", "日光"], ["crickets", "虫鸣"], ["stars", "星空"], ["fireflies", "点缀/萤火"], ["smoke", "点缀/炊烟"]]:
		dn.set(q[0], root.get_node_or_null(q[1]))
	root.get_node("界面").day_night = dn
	# 枕河：炕头的星河枕，和入梦的机制
	var pillow: Node3D = load("res://物件/星河枕.tscn").instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	root.add_child(pillow)
	pillow.transform = Shaper.home_xf() * Transform3D(Basis.IDENTITY, Vector3(1.75, 0.8, -10.0))
	var spot := Marker3D.new()
	spot.name = "梦里的地方"
	root.add_child(spot)
	spot.transform = root.get_node("玩家").transform
	var dr: Dream = load("res://场景/枕河.tscn").instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	root.add_child(dr)
	dr.player = root.get_node("玩家")
	dr.day_night = dn
	dr.spot = spot
	root.get_node("界面").dream = dr
	_save_scene(root, "res://场景/主场景.tscn")
