extends SceneTree
# 照卫星图搭布袋沟：读 工具/数据/村子.json，生成 场景/村子.tscn。
#   Godot --path . --script res://工具/村子.gd
# 不能加 --headless（无头模式不保存批量实例）。已有场景不会被覆盖，要重来加  -- --force
# （会冲掉在编辑器里对村子的改动）。重来之后再跑一次 工具/点缀.gd -- --force，野草才会跟着新布局长。
#
# 数据里的坐标就是游戏里的米：x 向东，z 向南。
#   home 自家两个院子：at 是共墙正中的位置，turn 是顺着大路转的角度（度），lane 是门前那条巷子在 roads 里的序号
#   buildings 屋顶：a、b 是屋顶中线两端，d 进深，c 颜色，k 类型（h 正房 s 矮房 v 光伏板）
#   yards 院子四角（西北、东北、东南、西南）和门开在哪边（0 北 1 东 2 南 3 西）；ruins 荒院；roads 路（p 水泥路 l 土巷）

const DATA := "res://工具/数据/村子.json"
const OUT := "res://场景/村子.tscn"
const MESH := "res://资源/网格/%s.res"
const HOME := Rect2(-20.6, -14.6, 39.2, 29.2)          # 自家两个院子，按院子自己的坐标（原点在共墙正中）
const MASK_RECT := Rect2(-600, -620, 1400, 1400)       # 与着色器里的 village_rect 一致
const MASK_N := 2048
const FLAT := Rect2(-330, -350, 860, 880)              # 这一片是平地
const CELL := 32.0
const TREE_CELL := 24.0

var data: Dictionary
var home := Shaper.home_xf()  # 院子自己的坐标 -> 村子里的坐标
var home_inv := home.affine_inverse()
var village: Node3D
var boxes := []      # 每座房子的占地 {c, ux, uz, hx, hz}
var wall_pts := {}   # 已经砌好的墙，格子 -> [点, 院子编号]
var bins := {}       # 批量实例：名字 -> {mesh, far, shadow, cells}
var chimneys: Array[Vector3] = []
var eaves: Array[Vector3] = []
var gates: Array[Vector2] = []
var wall_runs := []  # 这个院子砌好的墙段 [变换, 起, 止, 起点, 方向]
var taken: Array[Vector2] = []  # 树、巷子里堆的东西，别再往上放
const SLOGANS := ["美丽乡村 幸福家园", "勤劳致富 家和业兴", "保护耕地 人人有责", "防火防盗 邻里互助", "村容整洁 乡风文明", "植树造林 绿化家园", "科学种田 增产增收", "节约用水 珍惜资源"]

func _initialize() -> void:
	if FileAccess.file_exists(OUT) and not "--force" in OS.get_cmdline_user_args():
		print("保留已有场景 ", OUT)
		quit()
		return
	data = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	village = Node3D.new()
	village.name = "村子"
	var t := Time.get_ticks_msec()
	for step in [_mask, _props, _ground, _houses, _ruins, _commons, _trees, _crops, _poles, _lanes, _flush, _zones]:
		step.call()
		print(step.get_method(), " ", Time.get_ticks_msec() - t, " 毫秒")
	_own(village)
	var ps := PackedScene.new()
	ps.pack(village)
	print("保存 ", ResourceSaver.save(ps, OUT), "  院子 ", data.yards.size(), "  房屋 ", data.buildings.size(), "  树 ", data.trees.size())
	village.free()
	quit()

func _own(n: Node) -> void:
	for c in n.get_children():
		c.owner = village
		if c.scene_file_path.is_empty(): _own(c)

func _group(nm: String) -> Node3D:
	var g := village.get_node_or_null(nm) as Node3D
	if g == null:
		g = Node3D.new()
		g.name = nm
		village.add_child(g)
	return g

func _save(res: Resource, nm: String) -> Resource:
	var p := MESH % nm
	ResourceSaver.save(res, p, ResourceSaver.FLAG_COMPRESS)
	res.take_over_path(p)
	return res

func v2(a) -> Vector2: return Vector2(a[0], a[1])
func v3(p: Vector2, y := 0.0) -> Vector3: return Vector3(p.x, y, p.y)
func poly(a: Array) -> PackedVector2Array:
	var r := PackedVector2Array()
	for p in a: r.append(v2(p))
	return r

func _seg(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))

# 离最近的路边还有多远（负数是在路上）
func _road_gap(p: Vector2) -> float:
	var best := INF
	for r in data.roads:
		for i in r.p.size() - 1: best = minf(best, _seg(p, v2(r.p[i]), v2(r.p[i + 1])) - r.w / 2)
	return best

# 在不在自家院子里
func _at_home(p: Vector2, grow := 0.0) -> bool: return HOME.grow(grow).has_point(_flat(home_inv * v3(p)))

func _in_building(p: Vector2, grow := 0.12) -> bool:
	for b in boxes:
		var d: Vector2 = p - b.c
		if absf(d.dot(b.ux)) < b.hx + grow and absf(d.dot(b.uz)) < b.hz + grow: return true
	return false

# ───────── 村庄图 ─────────
# 每个通道存“离边界多远”，±8 米，正数在里面
func _mask() -> void:
	var n := MASK_N
	var px := MASK_RECT.size.x / n
	var ch := []
	for i in 4:
		var f := PackedFloat32Array()
		f.resize(n * n)
		f.fill(-8.0)
		ch.append(f)
	for r in data.roads:
		var f: PackedFloat32Array = ch[1 if r.t == "p" else 0]
		for i in r.p.size() - 1:
			var a := v2(r.p[i])
			var b := v2(r.p[i + 1])
			var bb := Rect2(a, Vector2.ZERO).expand(b).grow(r.w / 2 + 8)
			_raster(f, bb, px, func(p: Vector2) -> float: return r.w / 2 - _seg(p, a, b))
		ch[1 if r.t == "p" else 0] = f
	var earth: PackedFloat32Array = ch[2]
	var polys: Array = [data.square] + data.bare + data.ruins
	for y in data.yards: polys.append(y.p)
	for q in polys: _raster_poly(earth, poly(q), px)
	ch[2] = earth
	# 村子轮廓很大，先算粗的再放大
	var hull := poly(data.hull)
	var m := 256
	var rough := Image.create_empty(m, m, false, Image.FORMAT_RF)
	for y in m:
		for x in m: rough.set_pixel(x, y, Color(clampf(_sd(MASK_RECT.position + Vector2(x + 0.5, y + 0.5) * MASK_RECT.size.x / m, hull), -8, 8), 0, 0))
	rough.resize(n, n, Image.INTERPOLATE_BILINEAR)
	ch[3] = rough.get_data().to_float32_array()
	var out := PackedByteArray()
	out.resize(n * n * 4)
	for c in 4:
		var f: PackedFloat32Array = ch[c]
		for i in n * n: out[i * 4 + c] = int(clampf(f[i] / 16 + 0.5, 0, 1) * 255 + 0.5)
	var img := Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, out)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	ResourceSaver.save(tex, "res://资源/贴图/村庄图.res", ResourceSaver.FLAG_COMPRESS)
	tex.take_over_path("res://资源/贴图/村庄图.res")
	var mat: ShaderMaterial = load("res://资源/实体.tres")
	mat.set_shader_parameter("village_mask", tex)
	mat.set_shader_parameter("village_rect", Vector4(MASK_RECT.position.x, MASK_RECT.position.y, MASK_RECT.size.x, MASK_RECT.size.y))
	mat.set_shader_parameter("home_at", Vector4(home.origin.x, home.origin.z, home.basis.x.x, home.basis.x.z))
	ResourceSaver.save(mat)

func _raster(f: PackedFloat32Array, bb: Rect2, px: float, fn: Callable) -> void:
	var a := ((bb.position - MASK_RECT.position) / px).floor().clamp(Vector2.ZERO, Vector2.ONE * MASK_N)
	var b := ((bb.end - MASK_RECT.position) / px).ceil().clamp(Vector2.ZERO, Vector2.ONE * MASK_N)
	for y in range(int(a.y), int(b.y)):
		for x in range(int(a.x), int(b.x)):
			var d: float = fn.call(MASK_RECT.position + Vector2(x + 0.5, y + 0.5) * px)
			var i := y * MASK_N + x
			if d > f[i]: f[i] = minf(d, 8.0)

func _raster_poly(f: PackedFloat32Array, q: PackedVector2Array, px: float) -> void:
	var bb := Rect2(q[0], Vector2.ZERO)
	for p in q: bb = bb.expand(p)
	_raster(f, bb.grow(8), px, func(p: Vector2) -> float: return _sd(p, q))

func _sd(p: Vector2, q: PackedVector2Array) -> float:
	var d := INF
	for i in q.size(): d = minf(d, _seg(p, q[i], q[(i + 1) % q.size()]))
	return d if Geometry2D.is_point_in_polygon(p, q) else -d

# ───────── 地面 ─────────
func _ground() -> void:
	var src: Array = (load(MESH % "村子_地面") as Mesh).surface_get_arrays(0)
	var P: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	for i in P.size():
		var d := _outside(P[i])
		P[i].y = P[i].y * smoothstep(0.0, 520.0, d)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var C: PackedColorArray = src[Mesh.ARRAY_COLOR]
	var ix: PackedInt32Array = src[Mesh.ARRAY_INDEX]
	for i in P.size():
		st.set_color(C[i])
		st.set_smooth_group(0)
		st.add_vertex(P[i])
	for i in ix: st.add_index(i)
	st.generate_normals()
	st.set_material(load("res://资源/实体.tres"))
	var mi := MeshInstance3D.new()
	mi.name = "地面"
	mi.mesh = _save(st.commit(), "村子_大地")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	village.add_child(mi)
	var sb := StaticBody3D.new()
	sb.name = "碰撞"
	mi.add_child(sb)
	var flat := CollisionShape3D.new()
	flat.name = "平地"
	var fb := BoxShape3D.new()
	fb.size = Vector3(FLAT.size.x, 4, FLAT.size.y)
	flat.shape = fb
	flat.position = v3(FLAT.get_center(), -2)
	sb.add_child(flat)
	var f := PackedVector3Array()
	var c := FLAT.get_center()
	for i in range(0, ix.size(), 3):
		var t := [P[ix[i]], P[ix[i + 1]], P[ix[i + 2]]]
		if t.all(func(p): return _outside(p) == 0.0): continue
		if t.any(func(p): return Vector2(p.x, p.z).distance_to(c) < 720): f.append_array(t)
	var sh := ConcavePolygonShape3D.new()
	sh.set_faces(f)
	sh.backface_collision = true
	var cs := CollisionShape3D.new()
	cs.name = "远处起伏"
	cs.shape = _save(sh, "村子_大地碰撞")
	sb.add_child(cs)

func _outside(p: Vector3) -> float:
	var q := Vector2(p.x, p.z)
	return q.distance_to(q.clamp(FLAT.position, FLAT.end))

# ───────── 房屋零件（原点在屋子正中的地面，x 沿屋脊，+z 是正面）─────────
func _roof_plane(s: Shaper, o: Vector3, U: Vector3, V: Vector3, c: Color, steel: bool) -> void:
	var N := U.cross(V).normalized()
	if N.y < 0: N = -N
	var u := U.length()
	var w := V.length()
	s.quad(o, o + U, o + U + V, o + V, N, Shaper.METAL if steel else Shaper.FLAT_TILE, c, PackedVector2Array([Vector2.ZERO, Vector2(u, 0), Vector2(u, w), Vector2(0, w)]))
	var d := N * -0.1
	s.quad(o + d, o + U + d, o + U + V + d, o + V + d, -N, Shaper.WOOD, Shaper.C.wood_dark)
	var k := Shaper.dim(c, 0.6)
	s.quad(o, o + U, o + U + d, o + d, -V.normalized(), Shaper.PLAIN, k)
	for e in [[o, -1.0], [o + U, 1.0]]: s.quad(e[0], e[0] + V, e[0] + V + d, e[0] + d, U.normalized() * e[1], Shaper.PLAIN, k)
	if steel:  # 彩钢板的楞
		var n := maxi(2, roundi(u / 0.9))
		for i in n:
			var a := o + U * ((i + 0.5) / n)
			var e := U.normalized() * 0.045
			var h := N * 0.05
			s.quad(a - e, a + h, a + V + h, a + V - e, (N - U.normalized() * 0.8).normalized(), Shaper.METAL, c)
			s.quad(a + e, a + h, a + V + h, a + V + e, (N + U.normalized() * 0.8).normalized(), Shaper.METAL, c)
	var x := U.normalized()
	s.solids.append([s.xf * Transform3D(Basis(x, N, x.cross(N)), o + U / 2 + V / 2 - N * 0.05), Vector3(u, 0.1, w)])

# 一扇窗：墙上凹进去的框。lit 大于 0 就亮着灯
func _window(s: Shaper, x: float, y0: float, w: float, h: float, z: float, frame: Color, lit: float, curtain: Color) -> void:
	var x0 := x - w / 2
	var y1 := y0 + h
	s.box(x0 - 0.07, y0 - 0.07, z - 0.02, x0 + w + 0.07, y0, z + 0.09, Shaper.CONCRETE, Shaper.C.conc)
	if lit > 0:
		s.quad(Vector3(x0, y0, z + 0.012), Vector3(x0 + w, y0, z + 0.012), Vector3(x0 + w, y1, z + 0.012), Vector3(x0, y1, z + 0.012), Vector3.BACK, Shaper.GLOW, Color("e8ac66"),
			PackedVector2Array([Vector2(lit * 0.7, 0), Vector2(lit * 0.7, 0), Vector2(lit, 0), Vector2(lit, 0)]))
	else:
		s.box(x0, y0, z, x0 + w, y1, z + 0.012, Shaper.PLAIN, Color("141b28"), {px = null, nx = null, py = null, ny = null, nz = null})
	for q in [[x0, x0 + w * 0.19], [x0 + w * 0.81, x0 + w]]:
		if lit > 0: s.quad(Vector3(q[0], y0, z + 0.016), Vector3(q[1], y0, z + 0.016), Vector3(q[1], y1, z + 0.016), Vector3(q[0], y1, z + 0.016), Vector3.BACK, Shaper.GLOW, curtain, PackedVector2Array([Vector2(lit * 0.35, 0), Vector2(lit * 0.35, 0), Vector2(lit * 0.5, 0), Vector2(lit * 0.5, 0)]))
		else: s.box(q[0], y0, z, q[1], y1, z + 0.016, Shaper.PLAIN, Shaper.dim(curtain, 0.35), {px = null, nx = null, py = null, ny = null, nz = null})
	for q in [[x0 - 0.04, y0, x0 + 0.03, y1], [x0 + w - 0.03, y0, x0 + w + 0.04, y1], [x0 - 0.04, y1 - 0.03, x0 + w + 0.04, y1 + 0.04], [x0, y0, x0 + w, y0 + 0.05],
			[x0 + w / 3 - 0.022, y0, x0 + w / 3 + 0.022, y1], [x0 + w * 2 / 3 - 0.022, y0, x0 + w * 2 / 3 + 0.022, y1], [x0, y0 + h * 0.72, x0 + w, y0 + h * 0.72 + 0.04]]:
		s.box(q[0], q[1], z, q[2], q[3], z + 0.05, Shaper.METAL, frame, {nz = null})

func _door_front(s: Shaper, x: float, w: float, h: float, z: float, y0: float, c: Color, lit: float, fancy: bool, second: bool) -> void:
	s.box(x - w / 2 - 0.07, y0, z, x + w / 2 + 0.07, y0 + h + 0.07, z + 0.04, Shaper.WOOD, Shaper.dim(c, 0.7), {nz = null})
	s.box(x - w / 2, y0, z + 0.04, x + w / 2, y0 + h, z + 0.065, Shaper.METAL if fancy else Shaper.PLANK, c, {nz = null})
	s.box(x + w / 2 - 0.12, y0 + h * 0.44, z + 0.065, x + w / 2 - 0.08, y0 + h * 0.5, z + 0.11, Shaper.METAL, Shaper.C.steel)
	if not fancy: return
	var g := lit * 0.8 if lit > 0 else 0.015
	var o := Vector3(x, y0 + h * 0.70, z + 0.069)
	var a := w * 0.36
	var b := h * 0.2
	s.quad(o + Vector3(-a, -b, 0), o + Vector3(a, -b, 0), o + Vector3(a, b, 0), o + Vector3(-a, b, 0), Vector3.BACK, Shaper.GLOW, Color("e0a860"), PackedVector2Array([Vector2(g, 0), Vector2(g, 0), Vector2(g, 0), Vector2(g, 0)]))
	s.decal(Vector3(x, y0 + h * 0.70, z + 0.075), 0.32, 0.32, Shaper.AT.fu, "s", PI / 4)
	s.couplets(x - w / 2, x + w / 2, z + 0.012, y0 + 1.25, second)

# 玻璃暖廊：z0 是房前墙面，dep 深，yb、yf 是后沿、前沿的高度，dx 是门
func _porch(s: Shaper, xa: float, xb: float, z0: float, dep: float, base: float, yb: float, yf: float, dx: float, frame: Color, roof: Color, sill: Array) -> void:
	var z1 := z0 + dep
	var fl := base - 0.14
	var ws := fl + 0.62  # 窗台墙顶
	var top := yf - 0.08
	var zg := z1 - 0.1   # 玻璃面
	s.box(xa, -0.3, z0, xb, fl, z1, Shaper.CONCRETE, Shaper.dim(Shaper.C.conc, 0.95), {ny = null})
	var runs := [[xa, dx - 0.52], [dx + 0.52, xb]]
	for q in runs:
		if q[1] - q[0] < 0.05: continue
		s.box(q[0], fl, z1 - 0.22, q[1], ws, z1, sill[0], sill[1], {ny = null})
		s.box(q[0] - 0.02, ws, z1 - 0.25, q[1] + 0.02, ws + 0.04, z1 + 0.03, Shaper.CONCRETE, Shaper.C.conc)
		s.glass(Vector3(q[0], ws + 0.04, zg), Vector3(q[1], ws + 0.04, zg), Vector3(q[1], top, zg), Vector3(q[0], top, zg), Vector3.BACK)
		s.box(q[0], ws + 0.04, zg - 0.03, q[1], ws + 0.09, zg + 0.03, Shaper.METAL, frame)
	for x: float in [xa, xb - 0.22]:
		s.box(x, fl, z0, x + 0.22, ws, z1 - 0.22, sill[0], sill[1], {ny = null})
		s.box(x - 0.02, ws, z0, x + 0.24, ws + 0.04, z1 - 0.22, Shaper.CONCRETE, Shaper.C.conc)
	# 竖框，门两边各一根
	var posts := [xa + 0.04, xb - 0.04, dx - 0.5, dx + 0.5]
	var m := maxi(1, roundi((xb - xa) / 1.05))
	for i in range(1, m):
		var x := lerpf(xa, xb, float(i) / m)
		if absf(x - dx) > 0.8: posts.append(x)
	for x: float in posts: s.box(x - 0.03, ws if absf(absf(x - dx) - 0.5) > 0.01 else fl, zg - 0.03, x + 0.03, top, zg + 0.03, Shaper.METAL, frame)
	s.box(xa, top, zg - 0.04, xb, yf, zg + 0.04, Shaper.METAL, frame)
	# 门：下半截铝板，上半截玻璃，再上头一块亮子
	s.box(dx - 0.5, fl + 2.02, zg - 0.03, dx + 0.5, fl + 2.08, zg + 0.03, Shaper.METAL, frame)
	s.glass(Vector3(dx - 0.47, fl + 2.08, zg), Vector3(dx + 0.47, fl + 2.08, zg), Vector3(dx + 0.47, top, zg), Vector3(dx - 0.47, top, zg), Vector3.BACK)
	s.box(dx - 0.47, fl, zg - 0.02, dx + 0.47, fl + 0.85, zg + 0.02, Shaper.METAL, Shaper.dim(frame, 0.9))
	s.glass(Vector3(dx - 0.47, fl + 0.85, zg), Vector3(dx + 0.47, fl + 0.85, zg), Vector3(dx + 0.47, fl + 2.02, zg), Vector3(dx - 0.47, fl + 2.02, zg), Vector3.BACK)
	s.box(dx - 0.47, fl + 0.85, zg - 0.03, dx + 0.47, fl + 0.9, zg + 0.03, Shaper.METAL, frame)
	s.box(dx + 0.33, fl + 0.95, zg + 0.03, dx + 0.37, fl + 1.15, zg + 0.07, Shaper.METAL, Shaper.C.steel)
	s.box(dx - 0.75, 0, z1, dx + 0.75, fl * 0.5, z1 + 0.35, Shaper.CONCRETE, Shaper.C.conc)
	# 两头的山面也是玻璃，顶跟着坡
	for x: float in [xa + 0.11, xb - 0.11]:
		s.glass(Vector3(x, ws + 0.04, z0 + 0.05), Vector3(x, ws + 0.04, z1 - 0.22), Vector3(x, top, z1 - 0.22), Vector3(x, yb - 0.1, z0 + 0.05), Vector3.RIGHT)
		s.box(x - 0.03, ws, z0 + lerpf(0.05, dep - 0.22, 0.5) - 0.03, x + 0.03, lerpf(yb - 0.1, top, 0.5), z0 + lerpf(0.05, dep - 0.22, 0.5) + 0.03, Shaper.METAL, frame)
	_roof_plane(s, Vector3(xa - 0.12, yf + 0.02, z1 + 0.18), Vector3(xb - xa + 0.24, 0, 0), Vector3(0, yb - yf - 0.02, -dep - 0.18), roof, true)
	s.col(xa, 0, z0, xb, yf, z1)

# 檐下挂的一串：玉米棒子三个一圈往下挂，辣椒串细长
func _hang(s: Shaper, x: float, y: float, z: float, corn: bool, rng: RandomNumberGenerator) -> void:
	var n := rng.randi_range(6, 9) if corn else rng.randi_range(12, 18)
	var step := 0.105 if corn else 0.06
	s.tube(Vector3(x, y + 0.1, z), Vector3(x, y - 0.15 - n * step, z), 0.006, 0.006, 3, Shaper.PLAIN, Color("6e6450"))
	for j in n:
		if corn:
			for k in 3:
				var a := j * 2.1 + k * TAU / 3
				s.ell(Vector3(x + cos(a) * 0.07, y - 0.2 - j * step, z + sin(a) * 0.07), Vector3(0.04, 0.095, 0.04), 6, 4, Shaper.STRAW, Shaper.dim(Color("d9a032"), rng.randf_range(0.88, 1.12)))
		else:
			var a := j * 2.4
			s.ell(Vector3(x + cos(a) * 0.035, y - 0.12 - j * step, z + sin(a) * 0.035), Vector3(0.022, 0.055, 0.022), 5, 3, Shaper.PLAIN, Shaper.dim(Color("b3241a"), rng.randf_range(0.85, 1.15)))

# 一座房：L 屋顶长，D 屋顶进深
func _house(s: Shaper, L: float, D: float, color: String, kind: String, rng: RandomNumberGenerator, lit: bool) -> void:
	var rc := s.vary(Color(data.colors[color]), 0.1)
	if kind == "v":
		_solar(s, L, D)
		return
	var main := kind == "h"
	# 暖廊、后窗、挂的玉米辣椒用自己的随机数，原来的房子、烟囱都不挪地方
	var dr := RandomNumberGenerator.new()
	dr.seed = hash("%s|%.2f|%.2f|%s" % [s.xf.origin, L, D, kind])
	var steel := color in ["blue", "navy", "green"] or (color == "white" and not main) or (color == "pink" and rng.randf() < 0.5)
	var flat := color == "white" and main
	var ov := 0.42 if main else 0.25
	var x0 := -L / 2 + 0.18
	var x1 := L / 2 - 0.18
	var zb := -D / 2 + (0.22 if main else 0.15)
	var zf := D / 2 - ov
	var base := 0.32 if main else 0.08
	var H := base + (2.75 if main else 2.15) + rng.randf_range(-0.08, 0.12)
	var brick := s.vary(Shaper.C.brick if rng.randf() < 0.6 else Shaper.C.brick2, 0.08)
	var old := color == "brown" and rng.randf() < 0.55
	var side := [Shaper.EARTH, Color("8d7253")] if old else [Shaper.BRICK, brick]
	var front := side
	if main and not old: front = [[Shaper.CERAMIC, Color("dcd9d0")], [Shaper.PLASTER, Shaper.C.lime], [Shaper.BRICK, brick], [Shaper.CERAMIC, Color("d8c3b4")]][rng.randi() % 4]
	s.box(x0, -0.3, zb, x1, H, zf, side[0], side[1], {pz = front, ny = null})
	s.col(x0, -0.3, zb, x1, H, zf)
	s.box(x0 - 0.02, -0.3, zb - 0.02, x1 + 0.02, base, zf + 0.02, Shaper.CONCRETE, Shaper.C.conc, {ny = null})
	# 玻璃暖廊：正房前面接出一溜铝框玻璃，盖住一家的三间或整排
	var porch := main and not flat and dr.randf() < 0.4
	var nb := maxi(1, roundi((x1 - x0) / 3.3))
	var pk := [0, nb]
	if porch and nb > 4:
		var u := dr.randi() % (nb / 3)
		pk = [u * 3, mini(u * 3 + 3, nb)]
	var pa := lerpf(x0, x1, float(pk[0]) / nb) + (-0.05 if pk[0] == 0 else 0.1)
	var pb := lerpf(x0, x1, float(pk[1]) / nb) + (0.05 if pk[1] == nb else -0.1)
	var pdep := dr.randf_range(1.7, 2.2)
	var pdoor := INF
	if main and not porch:  # 台明和台阶
		s.solid_box(x0, -0.3, zf, x1, base - 0.14, zf + 1.0, Shaper.CONCRETE, Shaper.dim(Shaper.C.conc, 0.95))
	# 屋顶
	if flat:
		s.solid_box(x0 - 0.15, H, zb - 0.12, x1 + 0.15, H + 0.16, zf + ov, Shaper.CONCRETE, rc)
		for q in [[x0 - 0.15, zb - 0.12, x1 + 0.15, zb + 0.06], [x0 - 0.15, zb, x0 + 0.03, zf + ov], [x1 - 0.03, zb, x1 + 0.15, zf + ov]]: s.box(q[0], H + 0.16, q[1], q[2], H + 0.42, q[3], Shaper.BRICK, brick)
		s.box(x0 - 0.15, H + 0.16, zf + ov - 0.1, x1 + 0.15, H + 0.34, zf + ov, Shaper.CERAMIC, Color("a4483a"))
	elif main:
		var yr := H + (zf - zb) * (0.22 if steel else 0.27)
		var zr := lerpf(zb, zf, 0.46)
		var ys := H - 0.06
		_roof_plane(s, Vector3(-L / 2, ys, zf + ov), Vector3(L, 0, 0), Vector3(0, yr - ys, zr - zf - ov), rc, steel)
		_roof_plane(s, Vector3(-L / 2, ys + 0.03, zb - 0.22), Vector3(L, 0, 0), Vector3(0, yr - ys - 0.03, zr - zb + 0.22), rc, steel)
		s.tube(Vector3(-L / 2, yr, zr), Vector3(L / 2, yr, zr), 0.09, 0.09, 6, Shaper.PLAIN, Shaper.dim(rc, 0.7), true)
		for x: float in [x0 + 0.1, x1 - 0.1]: s.gable_end(x, 0.2, zf + ov, ys, zr, yr, zb - 0.22, ys + 0.03, H, zb, zf, side[1])
		for i in maxi(1, roundi(L / 14)):
			var cx := lerpf(x0, x1, (i + rng.randf_range(0.2, 0.35)) / maxi(1, roundi(L / 14)))
			s.box(cx - 0.24, yr - 0.6, zr - 0.75, cx + 0.24, yr + 0.5, zr - 0.3, Shaper.BRICK, Shaper.C.brick2)
			s.box(cx - 0.29, yr + 0.5, zr - 0.8, cx + 0.29, yr + 0.57, zr - 0.25, Shaper.CONCRETE, Shaper.C.conc)
			if lit and i == 0: chimneys.append(s.xf * Vector3(cx, yr + 0.6, zr - 0.5))
		if rng.randf() < 0.45: _heater(s, Vector3(rng.randf_range(x0 + 2, x1 - 2), lerpf(ys, yr, 0.55) + 0.05, lerpf(zf + ov, zr, 0.55)))
	else:
		var rise := (zf - zb + ov) * 0.13
		_roof_plane(s, Vector3(-L / 2, H + 0.04 + rise, zf + ov), Vector3(L, 0, 0), Vector3(0, -rise - 0.05, zb - zf - ov - 0.15), rc, steel)
		s.box(x0, H, zf - 0.2, x1, H + rise, zf, side[0], side[1])
	# 门窗：三间一组，中间是门
	var frame: Color = [Shaper.C.alu, Color("5d7f74"), Color("7a5236"), Color("3f5f86")][rng.randi() % 4]
	var cur: Color = [Color("c9785a"), Color("d9c089"), Color("8fb09a"), Color("b9a2c8")][rng.randi() % 4]
	if main:
		var n := nb
		var on := rng.randi() % maxi(1, ceili(n / 3.0)) if lit else -1
		var hang := []  # 窗边能挂东西的地方
		for i in n:
			var cx := lerpf(x0, x1, (i + 0.5) / n)
			var bay := (x1 - x0) / n
			var g := (rng.randf_range(0.55, 1.1) if rng.randf() < 0.75 else 0.0) if i / 3 == on else 0.0
			var covered: bool = porch and i >= pk[0] and i < pk[1]
			if i % 3 == 1 or n < 2:
				_door_front(s, cx - bay * 0.18, 0.95, 2.1, zf, base, Color("8a3b2a") if rng.randf() < 0.6 else frame, g, true, i % 2 == 0)
				if bay > 2.6: _window(s, cx + bay * 0.24, base + 0.95, bay * 0.28, 1.3, zf, frame, g, cur)
				if covered: pdoor = cx - bay * 0.18
				else: s.box(cx - bay * 0.18 - 0.75, 0, zf + 1.0, cx - bay * 0.18 + 0.75, (base - 0.14) * 0.5, zf + 1.35, Shaper.CONCRETE, Shaper.C.conc)
			else:
				_window(s, cx, base + 0.85, minf(1.9, bay * 0.62), 1.45, zf, frame, g, cur)
				if not covered: hang.append(cx + minf(1.9, bay * 0.62) / 2 + 0.2)
		eaves.append(s.xf * Vector3(x1 - 0.3, H - 0.2, zf + ov))
		if on >= 0: s.set_meta("lamp", s.xf * Vector3(lerpf(x0, x1, minf((on * 3 + 1.5) / n, 0.9)), base + 1.9, zf + 0.35))
		if porch:
			if pdoor == INF: pdoor = (pa + pb) / 2
			var sill: Array = front if front[0] != Shaper.PLASTER else [Shaper.CERAMIC, Color("d8d3c8")]
			var roof: Color = [Color("3f6f9e"), Color("b9bdb9"), rc, Color("5d8a9a")][dr.randi() % 4]
			_porch(s, pa, pb, zf, pdep, base, H - 0.22, H - 0.62 - dr.randf() * 0.1, clampf(pdoor, pa + 0.9, pb - 0.9), frame, roof, sill)
		# 后墙开两三个小窗
		s.at(0, 0, 0, PI)
		var nw := maxi(1, n / 2)
		for i in nw: _window(s, -lerpf(x0, x1, (i + 0.5) / nw), base + 1.45, 0.9, 0.72, -zb, frame, 0, Shaper.dim(cur, 0.8))
		s.pop()
		# 窗边檐下挂一串玉米或辣椒
		if dr.randf() < 0.55:
			for i in mini(hang.size(), 1 + dr.randi() % 2):
				var k := dr.randi() % hang.size()
				_hang(s, clampf(hang[k], x0 + 0.3, x1 - 0.3), H - 0.12, zf + 0.24, dr.randf() < 0.6, dr)
				hang.remove_at(k)
	else:
		var n := maxi(1, roundi((x1 - x0) / 4.5))
		for i in n:
			var cx := lerpf(x0, x1, (i + 0.5) / n)
			_door_front(s, cx - 0.5, 0.85, 1.75, zf, base, s.vary(Shaper.C.wood, 0.2), 0, false, false)
			if (x1 - x0) / n > 3: _window(s, cx + 0.95, base + 1.05, 0.7, 0.6, zf, frame, 0, cur)

func _heater(s: Shaper, o: Vector3) -> void:
	s.hexa([o + Vector3(-0.8, 0.02, 0.65), o + Vector3(0.8, 0.02, 0.65), o + Vector3(0.8, 0.75, -0.45), o + Vector3(-0.8, 0.75, -0.45),
		o + Vector3(-0.8, 0.08, 0.7), o + Vector3(0.8, 0.08, 0.7), o + Vector3(0.8, 0.81, -0.4), o + Vector3(-0.8, 0.81, -0.4)], Shaper.PLAIN, Color("1a2233"))
	s.tube(o + Vector3(-0.85, 0.92, -0.5), o + Vector3(0.85, 0.92, -0.5), 0.2, 0.2, 10, Shaper.METAL, Color("c9ced2"), true)
	for x: float in [-0.7, 0.7]: s.tube(o + Vector3(x, -0.15, -0.5), o + Vector3(x, 0.8, -0.5), 0.02, 0.02, 4, Shaper.METAL, Shaper.C.steel)

# 光伏板：一排排朝南斜着的蓝黑板子，架在铁柱上
func _solar(s: Shaper, L: float, D: float) -> void:
	var y0 := 2.3
	var y1 := y0 + D * 0.24
	var N := Vector3(0, D, y1 - y0).normalized()
	var o := Vector3(-L / 2, y0, D / 2)
	var U := Vector3(L, 0, 0)
	var V := Vector3(0, y1 - y0, -D)
	s.quad(o, o + U, o + U + V, o + V, N, Shaper.PLAIN, Color("1d2740"))
	s.quad(o - N * 0.06, o + U - N * 0.06, o + U + V - N * 0.06, o + V - N * 0.06, -N, Shaper.PLAIN, Color("6e7377"))
	var nu := roundi(L / 1.1)
	var nv := roundi(V.length() / 1.8)
	for i in nu + 1:
		var a := o + U * i / nu + N * 0.006
		s.quad(a + Vector3(-0.02, 0, 0), a + Vector3(0.02, 0, 0), a + V + Vector3(0.02, 0, 0), a + V + Vector3(-0.02, 0, 0), N, Shaper.PLAIN, Color("9aa3ab"))
	for i in nv + 1:
		var a := o + V * i / nv + N * 0.007
		var w := V.normalized() * 0.02
		s.quad(a - w, a + U - w, a + U + w, a + w, N, Shaper.PLAIN, Color("9aa3ab"))
	var m := maxi(2, roundi(L / 3.5))
	for i in m:
		for t: float in [0.06, 0.94]:
			var p := o + U * ((i + 0.5) / m) + V * t
			s.tube(Vector3(p.x, 0, p.z), p, 0.045, 0.045, 5, Shaper.METAL, Shaper.C.steel)
			s.col(p.x - 0.06, 0, p.z - 0.06, p.x + 0.06, p.y, p.z + 0.06)
	s.solids.append([s.xf * Transform3D(Basis(Vector3.RIGHT, N, Vector3.RIGHT.cross(N)), o + U / 2 + V / 2 - N * 0.05), Vector3(L, 0.1, V.length())])

# ───────── 人家 ─────────
var door_mesh := {}

func _houses() -> void:
	for b in data.buildings:
		var a := v2(b.a)
		var e := v2(b.b)
		var ux := (e - a).normalized()
		boxes.append({c = (a + e) / 2, ux = ux, uz = Vector2(-ux.y, ux.x), hx = a.distance_to(e) / 2, hz = b.d / 2, b = b, yard = -1})
	for q in [[["红门左", Shaper.C.iron, false], ["红门右", Shaper.C.iron, true]], [["灰门左", Color("5c6f78"), false], ["灰门右", Color("5c6f78"), true]]]:
		for k in q:
			var s := Shaper.new(5)
			if k[1] == Shaper.C.iron: s.leaf_gate(1.38, 2.15, not k[2])
			else:
				s.box(0.01, 0.07, -0.02, 1.37, 1.99, 0.02, Shaper.METAL, k[1])
				for y: float in [0.08, 1.0, 1.92]: s.box(0, y, -0.04, 1.38, y + 0.06, 0.04, Shaper.METAL, Shaper.dim(k[1], 0.7))
				for x: float in [0.0, 1.32]: s.box(x, 0.06, -0.04, x + 0.06, 2.0, 0.04, Shaper.METAL, Shaper.dim(k[1], 0.7))
				for i in 6: s.tube(Vector3(0.12 + i * 0.228, 2.0, 0), Vector3(0.12 + i * 0.228, 2.16, 0), 0.016, 0.002, 4, Shaper.METAL, Shaper.dim(k[1], 0.7))
			door_mesh[k[0]] = _save(s.mesh(), "村子_" + k[0])
	var yards: Array = data.yards
	for b in boxes:
		var best := 3.0
		for i in yards.size():
			var d := -_sd(b.c, poly(yards[i].p))
			if d < best:
				best = d
				b.yard = i
	var g := _group("人家")
	for i in yards.size(): _yard(g, i, poly(yards[i].p), int(yards[i].g))
	var n := 0
	var g2 := _group("散房")
	for b in boxes:
		if b.yard >= 0: continue
		n += 1
		var rng := RandomNumberGenerator.new()
		rng.seed = 900 + n
		var s := Shaper.new(900 + n)
		var f: Transform3D = Transform3D(Basis(Vector3.UP, atan2(-b.ux.y, b.ux.x)), v3(b.c))
		# 正面朝向最近的路
		var flip: bool = _road_gap(b.c - b.uz * (b.hz + 3)) < _road_gap(b.c + b.uz * (b.hz + 3)) and b.b.k != "h"
		var nc := chimneys.size()
		var ne := eaves.size()
		s.at(0, 0, 0, PI if flip else 0.0)
		_house(s, b.hx * 2, b.b.d, b.b.c, b.b.k, rng, false)
		s.pop()
		_move_marks(nc, ne, f)
		_finish(g2, s, "散房%02d" % n, f)

# 烟囱口和檐角先记的是自家坐标，换成村子里的
func _move_marks(nc: int, ne: int, f: Transform3D) -> void:
	for i in range(nc, chimneys.size()): chimneys[i] = f * chimneys[i]
	for i in range(ne, eaves.size()): eaves[i] = f * eaves[i]

func _finish(g: Node3D, s: Shaper, nm: String, f: Transform3D) -> MeshInstance3D:
	var mi := s.build(nm)
	mi.mesh = _save(mi.mesh, "村子_" + nm)
	mi.transform = f
	g.add_child(mi)
	return mi

func _yard(g: Node3D, idx: int, q: PackedVector2Array, gate_side: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 100 + idx * 7
	var s := Shaper.new(100 + idx)
	var c := (q[0] + q[1] + q[2] + q[3]) / 4
	var d := (q[1] - q[0] + q[2] - q[3]).normalized()
	var f := Transform3D(Basis(Vector3.UP, atan2(-d.y, d.x)), v3(c))
	var inv := f.affine_inverse()
	var mine := boxes.filter(func(b): return b.yard == idx)
	var lived := rng.randf() < 0.82
	var lit := lived and rng.randf() < 0.55
	var nc := chimneys.size()
	var ne := eaves.size()
	wall_runs = []
	var dr := RandomNumberGenerator.new()
	dr.seed = 5100 + idx * 13
	for b in mine:
		var yaw: float = atan2(-b.ux.y, b.ux.x)
		# 正房朝南；厢房、南房朝院里
		if b.b.k == "s" and b.uz.dot(c - b.c) < 0: yaw += PI
		s.push(inv * Transform3D(Basis(Vector3.UP, yaw), v3(b.c)))
		_house(s, b.hx * 2, b.b.d, b.b.c, b.b.k, rng, lit and b.b.k == "h")
		s.pop()
		if b.b.k == "h" and lit and s.has_meta("lamp"): lit = false
	_move_marks(nc, ne, f)
	# 院墙
	var kind := rng.randi() % 5
	var wall: Array = [[Shaper.BRICK, s.vary(Shaper.C.brick2, 0.1), 1.95], [Shaper.BRICK, s.vary(Shaper.C.brick, 0.1), 2.05], [Shaper.PLASTER, Color("94897a"), 1.9], [Shaper.EARTH, Color("8d7253"), 1.65], [Shaper.BRICK, Color("84786c"), 1.8]][kind]
	var gate := {}
	for tight in [false, true]:  # 先找宽敞的地方，实在没有就挤一挤
		for k in [gate_side, 2, 1, 3, 0]:
			if gate.is_empty(): gate = _gate_spot(q, k, tight)
	for e in 4: _wall_edge(s, inv, q[e], q[(e + 1) % 4], idx, wall, gate.get("p", Vector2.INF) if gate.get("e", -1) == e else Vector2.INF)
	var doors := []
	if gate.is_empty(): print("人家%02d 找不到开门的地方" % (idx + 1))
	else:
		var out: Vector2 = gate.out
		var gf := Transform3D(Basis(Vector3.UP, atan2(out.x, out.y)), v3(gate.p))
		s.push(inv * gf)
		_gatehouse(s, rng, wall, lived)
		s.pop()
		gates.append(gate.p)
		if lived or rng.randf() < 0.3: doors.append([inv * gf, rng.randf() < 0.55, rng.randf() < 0.4])
	if lived and not gate.is_empty(): _brick_path(s, inv, gate, mine, c)
	var slogan := _slogan_spot(s, wall, lived, dr)
	_furnish(s, inv, f, q, c, gate, rng, lived, dr)
	var mi := _finish(g, s, "人家%02d" % (idx + 1), f)
	for dd in doors: _add_gate(mi, dd[0], "红门" if dd[1] else "灰门", dd[2])
	if not slogan.is_empty():
		var l := Label3D.new()
		l.name = "标语"
		l.text = slogan.text
		l.font = load("res://资源/字体.tres")
		l.font_size = 128
		l.pixel_size = minf(0.0052, (slogan.w - 0.5) / (slogan.text.length() * 128.0))
		l.outline_size = 0
		l.shaded = true
		l.double_sided = false
		l.modulate = Color("b3261e")
		l.visibility_range_end = 140
		l.transform = slogan.xf * Transform3D(Basis(Vector3.UP, PI), Vector3(slogan.x, 1.13, -0.222))
		mi.add_child(l)
	if s.has_meta("lamp"):
		var l := SpotLight3D.new()
		l.name = "窗光"
		l.light_color = Color(1, 0.72, 0.44)
		l.light_energy = 2.2
		l.spot_range = 11.0
		l.spot_angle = 62.0
		l.spot_angle_attenuation = 0.7
		l.light_specular = 0.2
		l.shadow_enabled = false
		l.distance_fade_enabled = true
		l.distance_fade_begin = 90.0
		l.distance_fade_length = 30.0
		var o: Vector3 = s.get_meta("lamp")
		var b0: Dictionary = mine.filter(func(b): return b.b.k == "h")[0]
		l.transform = Transform3D(Basis.looking_at(inv.basis * Vector3(b0.uz.x, -0.75, b0.uz.y)), o)
		mi.add_child(l)

func _flat(p: Vector3) -> Vector2: return Vector2(p.x, p.z)

# 临路的院墙刷一块白底红字的标语
func _slogan_spot(s: Shaper, wall: Array, lived: bool, rng: RandomNumberGenerator) -> Dictionary:
	if not lived or wall[0] == Shaper.EARTH or rng.randf() > 0.32: return {}
	var best := {}
	for w in wall_runs:
		var l: float = w[2] - w[1]
		if l < 6.0: continue
		var m: Vector2 = w[3] + w[4] * (w[1] + w[2]) / 2
		if _road_gap(m + Vector2(w[4].y, -w[4].x) * 2.2) > 1.2: continue
		if best.is_empty() or l > best.l: best = {xf = w[0], x = (w[1] + w[2]) / 2, l = l}
	if best.is_empty(): return {}
	best.text = SLOGANS[rng.randi() % SLOGANS.size()]
	best.w = minf(best.l - 1.0, best.text.length() * 0.62 + 0.8)
	s.push(best.xf)
	s.box(best.x - best.w / 2, 0.62, -0.215, best.x + best.w / 2, 1.62, -0.19, Shaper.PLASTER, Color("e6e1d5"), {pz = null})
	s.pop()
	return best

# 从大门到正房台阶的砖路：先直走，再拐向屋门
func _brick_path(s: Shaper, inv: Transform3D, gate: Dictionary, mine: Array, c: Vector2) -> void:
	var hs := mine.filter(func(b): return b.b.k == "h")
	if hs.is_empty(): return
	var b: Dictionary = hs[0]
	for h in hs:
		if h.c.distance_to(gate.p) < b.c.distance_to(gate.p): b = h
	var g: Vector3 = inv * v3(gate.p - gate.out * 0.6)
	var x: float = clampf((gate.p - b.c).dot(b.ux), -b.hx + 1.5, b.hx - 1.5)
	var h: Vector3 = inv * v3(b.c + b.ux * x + b.uz * (b.hz + 0.6))
	var w := 0.65
	s.set_meta("path", [gate.p, _flat(inv.affine_inverse() * Vector3(h.x, 0, g.z)), _flat(inv.affine_inverse() * h)])
	if h.z > g.z - 1 and absf(h.x - g.x) < 1: return
	s.box(minf(g.x, h.x) - w, -0.05, g.z - w, maxf(g.x, h.x) + w, 0.028, g.z + w, Shaper.PAVE, Shaper.C.brick2, {ny = null})
	s.box(h.x - w, -0.05, minf(g.z, h.z), h.x + w, 0.03, maxf(g.z, h.z), Shaper.PAVE, Shaper.C.brick2, {ny = null})

# 在某一边上找一段够宽、没有房子挡的地方开门
func _gate_spot(q: PackedVector2Array, e: int, tight := false) -> Dictionary:
	var a := q[e]
	var b := q[(e + 1) % 4]
	var d := (b - a).normalized()
	var inn := Vector2(-d.y, d.x)
	var l := a.distance_to(b)
	var best := {}
	var score := INF
	var t := 2.6
	while t < l - 2.6:
		var p := a + d * t
		var ok := not _at_home(p, 1)
		for k: float in [-2.0, -1.0, 0.0, 1.0, 2.0]:
			for w: float in ([-1.2, 0.0, 1.4] if tight else [-2.5, -1.2, 0.0, 1.5, 3.0]):
				if ok and _in_building(p + d * k + inn * w, 0.15): ok = false
			if ok and not tight and _near_wall(p + d * k, -1, 0.8): ok = false
		if ok:
			var v := absf(t - l / 2) * 0.35 + maxf(0, _road_gap(p - inn * 2))
			if v < score:
				score = v
				best = {p = p, out = -inn, e = e}
		t += 0.5
	return best if score < (60.0 if tight else 14.0) else {}

func _near_wall(p: Vector2, idx: int, r: float) -> bool:
	var k := Vector2i((p / 4).floor())
	for y in [-1, 0, 1]:
		for x in [-1, 0, 1]:
			for q in wall_pts.get(k + Vector2i(x, y), []):
				if q[1] != idx and q[0].distance_to(p) < r: return true
	return false

func _wall_edge(s: Shaper, inv: Transform3D, a: Vector2, b: Vector2, idx: int, wall: Array, gate: Vector2) -> void:
	var l := a.distance_to(b)
	var d := (b - a) / l
	var st := 0.25
	var n := floori(l / st)
	var state := []
	for i in n:
		var p := a + d * (i + 0.5) * st
		if _in_building(p, 0.0) or _at_home(p, 0.3) or _road_gap(p) < 0.1: state.append(1)
		elif p.distance_to(gate) < 1.85: state.append(1)
		elif _near_wall(p, idx, 1.1): state.append(2)
		else: state.append(0)
	# 墙角处和邻居的墙只是碰一下，不算重复
	var i := 0
	while i < n:
		var j := i
		while j < n and state[j] == state[i]: j += 1
		if state[i] == 2 and (j - i) * st < 2.6:
			for k in range(i, j): state[k] = 0
		i = j
	s.push(inv * Transform3D(Basis(Vector3.UP, atan2(-d.y, d.x)), v3(a)))
	i = 0
	while i < n:
		var j := i
		while j < n and state[j] == state[i]: j += 1
		if state[i] == 0 and j - i > 1:
			var x0 := i * st - (0.1 if i == 0 else 0.0)
			var x1 := j * st + (0.1 if j == n else 0.0)
			_wall(s, x0, x1, wall)
			wall_runs.append([s.xf, x0, x1, a, d])
			for k in range(i, j):
				var p := a + d * (k + 0.5) * st
				var key := Vector2i((p / 4).floor())
				if not wall_pts.has(key): wall_pts[key] = []
				wall_pts[key].append([p, idx])
		i = j
	s.pop()

func _wall(s: Shaper, x0: float, x1: float, w: Array) -> void:
	if w[0] == Shaper.EARTH:  # 土墙：上窄下宽，墙头高低不平
		var n := maxi(1, ceili((x1 - x0) / 1.4))
		var h0: float = w[2] * s.rnd(0.8, 1.05)
		for i in n:
			var h1: float = w[2] * s.rnd(0.72, 1.08)
			var a := lerpf(x0, x1, float(i) / n)
			var b := lerpf(x0, x1, float(i + 1) / n)
			s.hexa([Vector3(a, -0.2, -0.24), Vector3(b, -0.2, -0.24), Vector3(b, -0.2, 0.24), Vector3(a, -0.2, 0.24), Vector3(a, h0, -0.13), Vector3(b, h1, -0.13), Vector3(b, h1, 0.13), Vector3(a, h0, 0.13)], Shaper.EARTH, w[1])
			h0 = h1
		s.col(x0, -0.2, -0.2, x1, w[2], 0.2)
	else:
		s.solid_box(x0, -0.2, -0.12, x1, w[2], 0.12, w[0], w[1], {ny = null})
		s.cap(x0, -0.17, x1, 0.17, w[2])
		var n := floori((x1 - x0) / 4)
		for i in n: s.box(lerpf(x0, x1, (i + 0.5) / n) - 0.18, -0.2, -0.18, lerpf(x0, x1, (i + 0.5) / n) + 0.18, w[2], 0.18, w[0], w[1], {ny = null, py = null})

# 大门：两根门柱，讲究些的有门楼。+z 朝外，门洞宽 2.8
func _gatehouse(s: Shaper, rng: RandomNumberGenerator, wall: Array, lived: bool) -> void:
	var m := [Shaper.BRICK, Shaper.C.brick] if wall[0] == Shaper.EARTH else wall
	var fancy := lived and rng.randf() < 0.55
	var h := 2.55 if fancy else 2.3
	for k: int in [-1, 1]:
		var x := k * 1.62
		s.solid_box(x - 0.2, -0.2, -0.25, x + 0.2, h, 0.25, Shaper.CERAMIC if fancy else m[0], Color("b4553f") if fancy else m[1], {ny = null})
		s.box(x - 0.25, h, -0.3, x + 0.25, h + 0.09, 0.3, Shaper.CONCRETE, Shaper.C.conc)
	if fancy:
		s.solid_box(-1.82, 2.3, -0.28, 1.82, 2.62, 0.28, Shaper.CERAMIC, Color("b4553f"))
		for k: int in [-1, 1]:
			_roof_plane(s, Vector3(-2.15, 2.62, 0.75 * k), Vector3(4.3, 0, 0), Vector3(0, 0.42, -0.75 * k), Color(data.colors.red) if rng.seed % 2 else Color("b5793f"), false)
		s.tube(Vector3(-2.15, 3.05, 0), Vector3(2.15, 3.05, 0), 0.07, 0.07, 6, Shaper.PLAIN, Color("7a3a2c"), true)
		s.decal(Vector3(0, 2.46, 0.29), 1.5, 0.26, Shaper.AT.couplet_top)
	if lived:
		for k: int in [-1, 1]: s.decal(Vector3(k * 1.62, 1.35, 0.262), 0.22, 1.45, Shaper.AT.couplet_r if k > 0 else Shaper.AT.couplet_l)
	# 门槛面比院里的砖路（0.03）高一点，砖路铺到门口时不会贴在同一个面上闪；踩的高度不变
	s.box(-1.42, -0.2, -0.5, 1.42, 0.036, 0.9, Shaper.CONCRETE, Shaper.C.conc, {ny = null})
	s.col(-1.42, -0.2, -0.5, 1.42, 0.03, 0.9)

# 门扇扫过的地方，院里的地最高高出门槛多少；地势高的那家门要跟着抬
func _gate_lift(gt: Transform3D) -> float:
	var top := 0.03
	for x: float in [-1.4, -0.7, 0.0, 0.7, 1.4]:
		for z: float in [-1.4, -0.7, 0.0, 0.1]: top = maxf(top, _drop(_flat(gt * Vector3(x, 0, z))).y)
	return top - 0.03

func _add_gate(parent: Node3D, gf: Transform3D, nm: String, open: bool) -> void:
	var h := Node3D.new()
	h.name = "大门"
	h.transform = gf
	h.position.y += _gate_lift((parent as Node3D).transform * gf)
	parent.add_child(h)
	var first: Door
	for right in [false, true]:
		var d := Door.new()
		d.name = "右扇" if right else "左扇"
		d.title = "大门"
		d.open_angle = -88.0 if right else 88.0  # 门柱比门扇厚，开过直角就扎进去了
		d.hinge = 0.05
		d.gap = 0.008
		d.is_open = open
		d.sync_to_physics = false
		d.collision_layer = 3
		d.collision_mask = 0
		d.position = Vector3(1.41 if right else -1.41, 0.03, 0)
		h.add_child(d)
		var x := -1.38 if right else 0.0
		var mi := MeshInstance3D.new()
		mi.name = "门扇"
		mi.mesh = door_mesh[nm + ("右" if right else "左")]
		mi.position.x = x
		mi.scale.y = minf(1, (2.295 - h.position.y - 0.03) / 2.15)  # 抬高了的门削矮些，别顶着门楼
		mi.visibility_range_end = 220
		d.add_child(mi)
		var cs := CollisionShape3D.new()
		cs.name = "形状"
		var b := BoxShape3D.new()
		b.size = Vector3(1.38, 2.15, 0.1)
		cs.shape = b
		cs.position = Vector3(x + 0.69, 1.075, 0)
		d.add_child(cs)
		if right:
			d.other_leaf = first
			first.other_leaf = d
		else: first = d
		var a := AudioStreamPlayer3D.new()
		a.name = "声音"
		a.stream = load("res://资源/声音/door.wav")
		a.volume_db = -4
		a.position = cs.position
		d.add_child(a)

# 院里的家当
func _furnish(s: Shaper, inv: Transform3D, f: Transform3D, q: PackedVector2Array, c: Vector2, gate: Dictionary, rng: RandomNumberGenerator, lived: bool, dr: RandomNumberGenerator) -> void:
	var used := []
	var rr := [rng]  # 原来的东西用 rng 摆，后加的换成 dr，免得原来的挪地方
	var way: Array = s.get_meta("path", [])
	var gp: Vector2 = gate.get("p", Vector2.INF)
	var bb := Rect2(q[0], Vector2.ZERO)
	for p in q: bb = bb.expand(p)
	var dx := Vector2(f.basis.x.x, f.basis.x.z)
	var dz := Vector2(f.basis.z.x, f.basis.z.z)
	# 找一块 2a×2b 的空地
	var spot := func(a: float, b: float, wall_side: bool) -> Vector2:
		for i in 60:
			var p := bb.position + Vector2(rr[0].randf(), rr[0].randf()) * bb.size
			var sd := _sd(p, q)
			if sd < minf(a, b) + 0.45 or (wall_side and i < 40 and sd > minf(a, b) + 1.6): continue
			if gp != Vector2.INF and _seg(p, gp, gp - gate.out * 9) < maxf(a, b) + 1.6: continue
			var ok := true
			for k in way.size() - 1:
				if _seg(p, way[k], way[k + 1]) < maxf(a, b) + 0.9: ok = false
			for k in [[-1, -1], [1, -1], [1, 1], [-1, 1], [0, 0], [0, 1], [0, -1], [1, 0], [-1, 0]]:
				var w: Vector2 = p + dx * a * k[0] + dz * b * k[1]
				if not Geometry2D.is_point_in_polygon(w, q) or _in_building(w, 1.5): ok = false
			for u in used:
				if u[0].distance_to(p) < u[1] + maxf(a, b) + 0.5: ok = false
			if ok:
				used.append([p, sqrt(a * a + b * b)])
				return p
		return Vector2.INF
	var L := func(p: Vector2) -> Vector3: return inv * v3(p)
	# 菜地
	var room := absf((q[2] - q[0]).cross(q[3] - q[1])) / 2
	for i in (clampi(roundi(room / 260.0), 1, 5) if lived else 0):
		var a := rng.randf_range(2.6, 5.5)
		var b := rng.randf_range(1.8, 4.2)
		var p: Vector2 = spot.call(a, b, i % 2 == 0)
		if p == Vector2.INF:
			a = 2.0
			b = 1.5
			p = spot.call(a, b, true)
		if p == Vector2.INF: continue
		var o: Vector3 = L.call(p)
		s.box(o.x - a, -0.1, o.z - b, o.x + a, 0.05, o.z + b, Shaper.SOIL, Shaper.C.soil, {ny = null})
		var what: Array = [["玉米", 4, 0.55, 0.7], ["番茄", 4, 0.6, 0.8], ["白菜", 4, 0.5, 0.6], ["辣椒", 2, 0.5, 0.6], ["茄子", 2, 0.55, 0.65], ["土豆", 2, 0.45, 0.6]][rng.randi() % 6]
		var z := -b + 0.35
		# 起垄；一半的菜地拿树枝扎一圈篱笆
		var zr := z
		while zr < b - 0.2:
			s.box(o.x - a + 0.12, 0.03, o.z + zr - 0.15, o.x + a - 0.12, 0.11, o.z + zr + 0.15, Shaper.SOIL, Shaper.dim(Shaper.C.soil, 1.12), {ny = null})
			zr += what[3]
		if dr.randf() < 0.6: _plot_fence(s, o, a, b, dr)
		while z < b - 0.2:
			var x := -a + 0.3
			while x < a - 0.2:
				if rng.randf() < 0.93: _put("物件_%s%d" % [what[0], 1 + rng.randi() % what[1]], f * (o + Vector3(x, 0.04, z)), rng.randf() * TAU, rng.randf_range(0.85, 1.1), 55)
				x += what[2]
			z += what[3]
		for k in 3: _put("物件_向日葵%d" % (1 + k), f * (o + Vector3(rng.randf_range(-a, a), 0.04, b - 0.12)), rng.randf() * 0.4, 1.0, 60)
	if lived:
		for k in [["柴垛", 1.5, 0.6, 0.75], ["三轮车", 1.4, 0.8, 0.3], ["晾衣绳", 2.0, 0.3, 0.45], ["砖堆", 0.8, 0.6, 0.35], ["玉米仓", 1.2, 1.2, 0.35], ["卫星锅", 0.5, 0.5, 0.4]]:
			if rng.randf() > k[3]: continue
			var p: Vector2 = spot.call(k[1], k[2], k[0] != "晾衣绳")
			if p != Vector2.INF: _place(k[0], f * L.call(p), f.basis.get_euler().y + (0.0 if k[0] in ["卫星锅"] else (PI / 2) * (rng.randi() % 4) * (0.0 if k[0] == "晾衣绳" else 1.0)), "人家的东西")
		for k in [["陶缸", 2], ["草捆1", 3], ["麻袋1", 2], ["盆花_红", 2], ["盆花_粉", 2]]:
			if rng.randf() < 0.45: continue
			for i in k[1]:
				var p: Vector2 = spot.call(0.35, 0.35, true)
				if p != Vector2.INF: _put("物件_" + k[0], v3(p), rng.randf() * TAU, 1.0, 60)
		var chickens := false
		var dog := Vector2.INF
		if rng.randf() < 0.3:
			chickens = true
			for i in 3 + rng.randi() % 3:
				var p: Vector2 = spot.call(0.3, 0.3, false)
				if p == Vector2.INF: continue
				var n: Node3D = _place(["鸡_棕", "鸡_白", "鸡_黑"][rng.randi() % 3], v3(p), rng.randf() * TAU, "鸡和狗")
				n.phase = rng.randf() * 6
				n.pecking = rng.randf() < 0.6
		elif rng.randf() < 0.3:
			var p: Vector2 = spot.call(0.5, 0.5, true)
			if p != Vector2.INF:
				_place("狗", v3(p), rng.randf() * TAU, "鸡和狗").phase = rng.randf() * 6
				dog = p
		# 后加的：鸡窝、狗窝、压水井、煤堆、羊圈
		rr[0] = dr
		var yy := f.basis.get_euler().y
		if chickens and dr.randf() < 0.8:
			var p: Vector2 = spot.call(0.8, 0.55, true)
			if p != Vector2.INF: _place("鸡窝", v3(p), yy + PI / 2 * (dr.randi() % 4), "人家的东西")
		if dog != Vector2.INF:
			for k: Vector2 in [-dz, dx, -dx, dz]:
				var p: Vector2 = dog + k * 0.95
				if _sd(p, q) > 0.75 and not _in_building(p, 0.7) and not used.any(func(u): return u[0] != dog and u[0].distance_to(p) < u[1] + 0.6):
					_place("狗窝", v3(p), atan2(-k.x, -k.y), "人家的东西")
					break
		if dr.randf() < 0.45:
			var p: Vector2 = spot.call(0.6, 0.55, false)
			if p != Vector2.INF: _place("压水井", v3(p), yy + PI * (dr.randi() % 2), "人家的东西")
		if dr.randf() < 0.4:
			var p: Vector2 = spot.call(0.9, 0.9, true)
			if p != Vector2.INF: _place("煤堆", v3(p), dr.randf() * TAU, "人家的东西")
		if room > 380 and dr.randf() < 0.35:
			var p: Vector2 = spot.call(2.5, 1.9, true)
			if p != Vector2.INF:
				var o: Vector3 = L.call(p)
				_pen(s, o, 2.2, 1.6)
				var k := 2 + dr.randi() % 3
				for i in k:
					var nm: String = ["羊_站_白脸", "羊_站_黑脸", "羊_卧_白脸", "羊_卧_黑脸"][dr.randi() % 4]
					# 羊身顺着 z 摆，一只挨一只不叠在一起
					var sp: Vector3 = f * (o + Vector3(lerpf(-1.4, 1.4, (i + 0.5) / k) + dr.randf_range(-0.1, 0.1), 0, dr.randf_range(-0.4, 0.5)))
					var n: Node3D = _place(nm, sp, yy + PI / 2 + PI * (dr.randi() % 2) + dr.randf_range(-0.35, 0.35), "羊")
					n.phase = dr.randf() * 6
	else:  # 没人住的院子，草长起来了
		for i in 60:
			var p := bb.position + Vector2(rng.randf(), rng.randf()) * bb.size
			if _sd(p, q) > 0.4 and not _in_building(p, 0.3): _put("物件_草丛%d" % (1 + rng.randi() % 6), v3(p), rng.randf() * TAU, rng.randf_range(1.0, 2.2), 60)

# 菜地一圈树枝篱笆，朝院子中间那边留个口
func _plot_fence(s: Shaper, o: Vector3, a: float, b: float, rng: RandomNumberGenerator) -> void:
	var a2 := a + 0.15
	var b2 := b + 0.15
	var c := [Vector3(-a2, 0, -b2), Vector3(a2, 0, -b2), Vector3(a2, 0, b2), Vector3(-a2, 0, b2)]
	var open := (3 if o.x > 0 else 1) if absf(o.x) / a > absf(o.z) / b else (0 if o.z > 0 else 2)
	var col := Shaper.dim(Color("8b7a5e"), rng.randf_range(0.9, 1.1))
	for e in 4:
		var p: Vector3 = o + c[e]
		var q: Vector3 = o + c[(e + 1) % 4]
		var l := p.distance_to(q)
		var d := (q - p) / l
		for g in ([[0.0, l]] if e != open else [[0.0, l / 2 - 0.45], [l / 2 + 0.45, l]]):
			var t: float = g[0]
			while t <= g[1]:
				var m := p + d * t
				s.tube(m + Vector3(0, -0.05, 0), m + Vector3(rng.randf_range(-0.04, 0.04), rng.randf_range(0.7, 0.95), rng.randf_range(-0.04, 0.04)), 0.016, 0.01, 3, Shaper.WOOD, Shaper.dim(col, rng.randf_range(0.85, 1.12)))
				t += 0.2
			for y: float in [0.3, 0.62]: s.tube(p + d * g[0] + Vector3(0, y, 0), p + d * g[1] + Vector3(0, y, 0), 0.012, 0.012, 3, Shaper.WOOD, Shaper.dim(col, 0.8))

# 羊圈：木桩横杆围一圈，角上一个水泥料槽
func _pen(s: Shaper, o: Vector3, a: float, b: float) -> void:
	var c := [Vector3(-a, 0, -b), Vector3(a, 0, -b), Vector3(a, 0, b), Vector3(-a, 0, b)]
	s.box(o.x - a, -0.05, o.z - b, o.x + a, 0.035, o.z + b, Shaper.SOIL, Color("5e4a36"), {ny = null})
	for e in 4:
		var p: Vector3 = o + c[e]
		var q: Vector3 = o + c[(e + 1) % 4]
		var n := maxi(1, roundi(p.distance_to(q) / 1.1))
		for i in n + 1:
			var m := p.lerp(q, float(i) / n)
			s.tube(m + Vector3(0, -0.1, 0), m + Vector3(0, 1.15, 0), 0.05, 0.045, 5, Shaper.WOOD, Shaper.dim(Shaper.C.wood_dark, 1.0 + 0.1 * sin(i * 3.7 + e)))
		for y: float in [0.3, 0.65, 1.0]: s.tube(p + Vector3(0, y, 0), q + Vector3(0, y, 0), 0.035, 0.035, 4, Shaper.WOOD, Color("7b6a52"))
		s.col(minf(p.x, q.x) - 0.05, 0, minf(p.z, q.z) - 0.05, maxf(p.x, q.x) + 0.05, 1.1, maxf(p.z, q.z) + 0.05)
	s.box(o.x - a + 0.2, 0, o.z - b + 0.15, o.x - a + 1.5, 0.35, o.z - b + 0.5, Shaper.CONCRETE, Shaper.C.conc)
	s.box(o.x - a + 0.28, 0.25, o.z - b + 0.22, o.x - a + 1.42, 0.351, o.z - b + 0.43, Shaper.STRAW, Shaper.C.straw, {ny = null})

# ───────── 荒院 ─────────
func _ruins() -> void:
	var g := _group("荒院")
	for i in data.ruins.size():
		var q := poly(data.ruins[i])
		var s := Shaper.new(700 + i)
		var c := (q[0] + q[1] + q[2] + q[3]) / 4
		var f := Transform3D(Basis.IDENTITY, v3(c))
		var big := q[0].distance_to(q[2]) > 60
		for e in 4:
			var a := q[e]
			var b := q[(e + 1) % 4]
			var l := a.distance_to(b)
			var d := (b - a) / l
			var gap := s.rnd(0.25, 0.75) * l
			var gw := s.rnd(1.4, 3.5) if s.rf() < 0.6 else 0.0
			var yaw := atan2(-d.y, d.x)
			var x := 0.0
			while x < l:
				var w := minf(s.rnd(2.2, 4.5), l - x)
				var m := a + d * (x + w / 2)
				var gone := s.rf() < (0.45 if big else 0.16)
				if not gone and absf(x + w / 2 - gap) > gw + w / 2 and _road_gap(m) > 0.4 and not _in_building(m, 0.6) and not _near_wall(m, -1, 1.0):
					var o := a - c
					s.at(o.x, 0, o.y, yaw)
					_wall(s, x, x + w, [Shaper.EARTH, Color("8a6f50"), s.rnd(0.5, 1.5)])
					s.pop()
				x += w
		if not s.surf.is_empty(): _finish(g, s, "荒院%02d" % (i + 1), f)

# ───────── 可以反复用的东西 ─────────
func _props() -> void:
	var s := Shaper.new(31)
	# 柴垛
	for j in 6:
		for i in 9 - j % 2:
			var y := 0.1 + j * 0.17
			var x := -1.3 + i * 0.31 + (j % 2) * 0.15
			s.tube(Vector3(x, y, s.rnd(-0.55, -0.42)), Vector3(x + s.rnd(-0.04, 0.04), y, s.rnd(0.42, 0.55)), s.rnd(0.07, 0.1), s.rnd(0.06, 0.09), 6, Shaper.WOOD, s.vary(Shaper.C.wood, 0.25), true, Shaper.WOOD, Color("c09a6a"))
	s.col(-1.45, 0, -0.5, 1.45, 1.05, 0.5)
	_prop("柴垛", s)
	# 三轮车能骑，单独由 工具/三轮车.gd 造
	# 晾衣绳
	s = Shaper.new(33)
	for x: float in [-2.0, 2.0]: s.tube(Vector3(x, 0, 0), Vector3(x, 1.85, 0), 0.035, 0.03, 6, Shaper.WOOD, Shaper.C.wood)
	s.path([Vector3(-2, 1.8, 0), Vector3(-1, 1.72, 0), Vector3(0, 1.69, 0), Vector3(1, 1.72, 0), Vector3(2, 1.8, 0)], 0.006, 4, Shaper.PLAIN, Shaper.C.steel)
	for q in [[-1.6, 0.9, 0.8, "b5493e"], [-0.55, 0.6, 0.65, "d8d2c4"], [0.2, 1.2, 1.0, "4f7396"]]:
		s.quad(Vector3(q[0], 1.71 - q[2], 0.03), Vector3(q[0] + q[1], 1.71 - q[2], -0.02), Vector3(q[0] + q[1], 1.71, 0), Vector3(q[0], 1.71, 0), Vector3.BACK, Shaper.CLOTH, Color(q[3]), PackedVector2Array(), 0.0)
	_prop("晾衣绳", s)
	# 砖堆
	s = Shaper.new(34)
	for j in 5: s.box(-0.75 + j * 0.03, j * 0.16, -0.5, 0.75 - (0.25 if j == 4 else j * 0.02), (j + 1) * 0.16, 0.5 - j * 0.02, Shaper.BRICK, s.vary(Shaper.C.brick, 0.15))
	s.col(-0.75, 0, -0.5, 0.75, 0.8, 0.5)
	_prop("砖堆", s)
	# 玉米仓：铁丝网圈着金黄的棒子
	s = Shaper.new(35)
	s.tube(Vector3(0, 0.25, 0), Vector3(0, 1.95, 0), 0.92, 0.95, 18, Shaper.STRAW, Color("d9a53a"), true)
	for i in 12:
		var a := i / 12.0 * TAU
		s.tube(Vector3(cos(a), 0, sin(a)) * 0.98, Vector3(cos(a) * 0.98, 2.1, sin(a) * 0.98), 0.025, 0.025, 4, Shaper.WOOD, Shaper.C.wood)
	for y: float in [0.4, 0.9, 1.4, 1.9]: s.lathe(Vector3(0, y, 0), [[0.99, 0], [1.0, 0.02], [0.99, 0.04]], 18, Shaper.METAL, Shaper.C.steel)
	s.tube(Vector3(0, 2.0, 0), Vector3(0, 2.7, 0), 1.25, 0.05, 14, Shaper.STRAW, Shaper.C.straw)
	s.col(-0.85, 0, -0.85, 0.85, 2.2, 0.85)
	_prop("玉米仓", s)
	# 卫星锅，朝南
	s = Shaper.new(36)
	s.tube(Vector3.ZERO, Vector3(0, 0.9, 0), 0.04, 0.035, 6, Shaper.METAL, Shaper.C.steel)
	s.push(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(48)), Vector3(0, 1.05, 0.08)))
	s.lathe(Vector3.ZERO, [[0.0, 0.0], [0.2, 0.02], [0.4, 0.08], [0.55, 0.16]], 18, Shaper.METAL, Color("cfd2d2"))
	for i in 3: s.tube(Vector3(cos(i * TAU / 3), 0, sin(i * TAU / 3)) * 0.5 + Vector3(0, 0.14, 0), Vector3(0, 0.6, 0), 0.008, 0.008, 4, Shaper.METAL, Shaper.C.steel)
	s.ell(Vector3(0, 0.6, 0), Vector3(0.05, 0.07, 0.05), 8, 6, Shaper.PLAIN, Color("e6e2d8"))
	s.pop()
	_prop("卫星锅", s)
	# 大草垛
	s = Shaper.new(37)
	s.lathe(Vector3.ZERO, [[1.95, -0.1], [2.12, 0.3], [2.24, 0.75], [2.26, 1.2], [2.16, 1.6], [1.92, 1.98], [1.56, 2.32], [1.14, 2.64], [0.7, 2.9], [0.32, 3.06], [0.0, 3.12]], 26, Shaper.STRAW, Color("b8954f"))
	for i in 260:
		var a := s.rnd(0, TAU)
		var y := s.rnd(0.0, 2.7)
		var r := 2.15 if y < 1.5 else lerpf(2.2, 0.6, (y - 1.5) / 1.4)
		s.blade(Vector3(cos(a) * r, y, sin(a) * r), a + s.rnd(-1, 1), s.rnd(0.25, 0.5), 0.02, s.rnd(-0.5, 0.7), 0.5, s.vary(Color("c2a05a"), 0.2), 0.05, 2)
	s.col(-1.6, 0, -1.6, 1.6, 2.4, 1.6)
	_prop("草垛", s)
	# 石碾子
	s = Shaper.new(38)
	s.tube(Vector3(0, 0.0, 0), Vector3(0, 0.45, 0), 0.75, 0.75, 20, Shaper.CONCRETE, Color("8a857a"), true)
	s.tube(Vector3(0, 0.45, 0), Vector3(0, 0.6, 0), 1.05, 1.05, 24, Shaper.CONCRETE, Color("9a9488"), true)
	s.tube(Vector3(0.12, 0.93, 0), Vector3(0.92, 0.93, 0), 0.3, 0.34, 16, Shaper.CONCRETE, Color("8f8a7e"), true)
	s.tube(Vector3(0, 0.6, 0), Vector3(0, 1.35, 0), 0.05, 0.05, 6, Shaper.WOOD, Shaper.C.wood_dark)
	s.tube(Vector3(-0.2, 0.93, 0), Vector3(1.7, 0.93, 0), 0.04, 0.035, 6, Shaper.WOOD, Shaper.C.wood)
	s.col(-0.75, 0, -0.75, 0.75, 1.2, 0.75)
	_prop("石碾子", s)
	# 篮球架
	s = Shaper.new(39)
	s.solid_box(-0.45, 0, -1.5, 0.45, 0.3, -0.5, Shaper.CONCRETE, Shaper.C.conc)
	s.tube(Vector3(0, 0.3, -1.0), Vector3(0, 2.6, -1.0), 0.08, 0.08, 8, Shaper.METAL, Color("2f6b54"))
	s.tube(Vector3(0, 2.6, -1.0), Vector3(0, 3.2, 0.3), 0.07, 0.06, 8, Shaper.METAL, Color("2f6b54"))
	s.col(-0.1, 0, -1.1, 0.1, 2.6, -0.9)
	s.box(-0.9, 2.9, 0.3, 0.9, 3.95, 0.35, Shaper.PLANK, Color("d8d5cc"))
	for q in [[-0.9, 2.9, 0.9, 2.95], [-0.9, 3.9, 0.9, 3.95], [-0.9, 2.9, -0.85, 3.95], [0.85, 2.9, 0.9, 3.95], [-0.3, 3.05, 0.3, 3.09], [-0.3, 3.46, 0.3, 3.5], [-0.3, 3.05, -0.26, 3.5], [0.26, 3.05, 0.3, 3.5]]: s.box(q[0], q[1], 0.35, q[2], q[3], 0.36, Shaper.PLAIN, Color("a5342a"))
	for i in 14:
		var a := i / 14.0 * TAU
		var b := (i + 1) / 14.0 * TAU
		s.tube(Vector3(cos(a) * 0.225, 3.05, 0.6 + sin(a) * 0.225), Vector3(cos(b) * 0.225, 3.05, 0.6 + sin(b) * 0.225), 0.012, 0.012, 5, Shaper.METAL, Color("c8552d"))
	_prop("篮球架", s)
	# 健身器材：漫步机、单杠
	s = Shaper.new(40)
	var ye := Color("d8a52e")
	for x: float in [-0.55, 0.55]:
		s.tube(Vector3(x, 0, 0), Vector3(x, 1.25, 0), 0.05, 0.05, 8, Shaper.METAL, Color("2f5f9a"))
		s.tube(Vector3(x * 0.45, 1.1, 0), Vector3(x * 0.45, 0.2, 0.12 * signf(x)), 0.025, 0.025, 6, Shaper.METAL, ye)
		s.box(x * 0.45 - 0.09, 0.16, 0.12 * signf(x) - 0.17, x * 0.45 + 0.09, 0.2, 0.12 * signf(x) + 0.17, Shaper.METAL, ye)
	s.tube(Vector3(-0.55, 1.25, 0), Vector3(0.55, 1.25, 0), 0.04, 0.04, 8, Shaper.METAL, Color("2f5f9a"), true)
	s.tube(Vector3(-0.55, 1.1, 0), Vector3(0.55, 1.1, 0), 0.03, 0.03, 8, Shaper.METAL, Color("2f5f9a"))
	s.col(-0.6, 0, -0.15, 0.6, 1.25, 0.15)
	_prop("漫步机", s)
	s = Shaper.new(41)
	for x: float in [-0.8, 0.8]:
		s.tube(Vector3(x, 0, 0), Vector3(x, 2.25, 0), 0.045, 0.045, 8, Shaper.METAL, Color("2f5f9a"), true)
		s.col(x - 0.06, 0, -0.06, x + 0.06, 2.25, 0.06)
	s.tube(Vector3(-0.8, 2.15, 0), Vector3(0.8, 2.15, 0), 0.02, 0.02, 8, Shaper.METAL, Shaper.C.steel)
	_prop("单杠", s)
	# 路灯
	s = Shaper.new(42)
	s.tube(Vector3.ZERO, Vector3(0, 5.6, 0), 0.07, 0.045, 8, Shaper.METAL, Color("6d7377"))
	s.path([Vector3(0, 5.5, 0), Vector3(0, 5.8, 0.4), Vector3(0, 5.85, 1.0)], 0.03, 6, Shaper.METAL, Color("6d7377"))
	s.box(-0.14, 5.76, 0.9, 0.14, 5.86, 1.45, Shaper.METAL, Color("6d7377"), {ny = [Shaper.GLOW, Color("ffd9a0")]})
	s.box(-0.12, 5.745, 0.95, 0.12, 5.76, 1.4, Shaper.PLAIN, Color.WHITE, {px = null, nx = null, pz = null, nz = null, py = null, ny = null})
	s.quad(Vector3(-0.12, 5.75, 0.95), Vector3(0.12, 5.75, 0.95), Vector3(0.12, 5.75, 1.4), Vector3(-0.12, 5.75, 1.4), Vector3.DOWN, Shaper.GLOW, Color("ffd9a0"), PackedVector2Array([Vector2(5, 0), Vector2(5, 0), Vector2(5, 0), Vector2(5, 0)]))
	s.col(-0.08, 0, -0.08, 0.08, 5.6, 0.08)
	var lamp := SpotLight3D.new()
	lamp.name = "光"
	lamp.position = Vector3(0, 5.7, 1.18)
	lamp.rotation.x = -PI / 2
	lamp.light_color = Color(1, 0.8, 0.55)
	lamp.light_energy = 5.0
	lamp.spot_range = 15.0
	lamp.spot_angle = 58.0
	lamp.spot_attenuation = 0.9
	lamp.light_size = 0.08
	lamp.shadow_enabled = true
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 130.0
	lamp.distance_fade_shadow = 60.0
	_prop("路灯", s, lamp)
	# 压水井：水泥台上一根铁管，后头翘着压把，嘴下接个铁桶
	s = Shaper.new(43)
	var iron := Color("2f4f45")
	s.box(-0.55, -0.05, -0.5, 0.55, 0.1, 0.5, Shaper.CONCRETE, Shaper.C.conc, {ny = null})
	s.tube(Vector3(0, 0.1, -0.15), Vector3(0, 0.86, -0.15), 0.065, 0.058, 10, Shaper.METAL, iron, true)
	s.tube(Vector3(0, 0.86, -0.15), Vector3(0, 0.98, -0.15), 0.082, 0.078, 10, Shaper.METAL, iron, true)
	s.tube(Vector3(0, 0.74, -0.1), Vector3(0, 0.64, 0.17), 0.03, 0.025, 6, Shaper.METAL, iron, true)
	s.tube(Vector3(0, 0.98, -0.1), Vector3(0, 1.08, -0.08), 0.014, 0.014, 4, Shaper.METAL, Shaper.C.steel)
	s.tube(Vector3(0, 1.06, -0.02), Vector3(0, 1.34, -0.8), 0.026, 0.02, 6, Shaper.METAL, iron, true)
	s.tube(Vector3(0, 0.1, 0.3), Vector3(0, 0.42, 0.3), 0.13, 0.155, 12, Shaper.METAL, Color("5d7f9a"), true, Shaper.PLAIN, Color("39505a"))
	s.col(-0.12, 0, -0.27, 0.12, 1.0, -0.03)
	_prop("压水井", s)
	# 鸡窝：半人高的砖窝，石棉瓦顶，前头一个小洞和跳板
	s = Shaper.new(44)
	s.solid_box(-0.7, -0.1, -0.45, 0.7, 0.78, 0.45, Shaper.BRICK, Shaper.C.brick2, {ny = null})
	s.box(-0.17, 0.08, 0.45, 0.17, 0.42, 0.462, Shaper.PLAIN, Color("17130f"))
	s.hexa([Vector3(-0.14, 0.0, 0.85), Vector3(0.14, 0.0, 0.85), Vector3(0.14, 0.03, 0.85), Vector3(-0.14, 0.03, 0.85), Vector3(-0.14, 0.08, 0.46), Vector3(0.14, 0.08, 0.46), Vector3(0.14, 0.11, 0.46), Vector3(-0.14, 0.11, 0.46)], Shaper.PLANK, Shaper.C.wood)
	_roof_plane(s, Vector3(-0.82, 0.8, 0.62), Vector3(1.64, 0, 0), Vector3(0, 0.2, -1.2), Color("8f918c"), true)
	_prop("鸡窝", s)
	# 狗窝：小砖房，人字瓦顶，门洞上头是圆的
	s = Shaper.new(45)
	s.solid_box(-0.42, -0.1, -0.42, 0.42, 0.6, 0.42, Shaper.BRICK, Shaper.C.brick, {ny = null})
	s.box(-0.17, 0.0, 0.42, 0.17, 0.36, 0.432, Shaper.PLAIN, Color("15120f"))
	s.tube(Vector3(0, 0.36, 0.421), Vector3(0, 0.36, 0.432), 0.17, 0.17, 10, Shaper.PLAIN, Color("15120f"), true)
	for k: int in [1, -1]:
		s.quad(Vector3(-0.42, 0.6, 0.42 * k), Vector3(0.42, 0.6, 0.42 * k), Vector3(0, 0.86, 0.42 * k), Vector3(0, 0.86, 0.42 * k), Vector3.BACK * k, Shaper.BRICK, Shaper.C.brick)
		_roof_plane(s, Vector3(0.52 * k, 0.56, 0.52), Vector3(0, 0, -1.04), Vector3(-0.52 * k, 0.32, 0), Color("9a4a3c"), false)
	_prop("狗窝", s)
	# 煤堆：过冬烧的炭，一堆黑块
	s = Shaper.new(46)
	s.lathe(Vector3.ZERO, [[0.95, -0.05], [0.86, 0.15], [0.64, 0.34], [0.34, 0.5], [0.0, 0.56]], 14, Shaper.EARTH, Color("27262a"))
	for i in 34:
		var a := s.rnd(0, TAU)
		var r := s.rnd(0.1, 1.0)
		s.ell(Vector3(cos(a) * r, 0.56 * (1 - pow(r, 1.6)) - 0.02, sin(a) * r), Vector3(1, 0.7, 1) * s.rnd(0.05, 0.11), 5, 3, Shaper.PLAIN, s.vary(Color("1e1e21"), 0.25), 0.3)
	s.col(-0.65, 0, -0.65, 0.65, 0.42, 0.65)
	_prop("煤堆", s)
	# 秸秆垛：一捆捆玉米秆斜靠在墙根，-z 那面靠墙
	s = Shaper.new(47)
	s.hexa([Vector3(-1.5, -0.05, -0.1), Vector3(1.5, -0.05, -0.1), Vector3(1.5, -0.05, 0.42), Vector3(-1.5, -0.05, 0.42),
		Vector3(-1.42, 1.72, -0.5), Vector3(1.42, 1.72, -0.5), Vector3(1.42, 1.55, -0.32), Vector3(-1.42, 1.55, -0.32)], Shaper.STRAW, Color("a68c58"))
	for i in 90:
		var x := s.rnd(-1.5, 1.5)
		var z := s.rnd(0.05, 0.5)
		var b := Vector3(x, -0.05, z)
		var t := Vector3(x + s.rnd(-0.18, 0.18), s.rnd(1.55, 2.05), z - 0.45 - s.rnd(0, 0.15))
		s.tube(b, t, 0.022, 0.011, 4, Shaper.STRAW, s.vary(Color("b8a06a"), 0.15))
		if i % 3 == 0: s.blade(t.lerp(b, s.rnd(0.15, 0.6)), s.rnd(0, TAU), s.rnd(0.4, 0.75), 0.05, s.rnd(-0.4, 0.2), 0.6, s.vary(Color("a89160"), 0.15), 0.0, 2)
	for x: float in [-0.8, 0.7]: s.tube(Vector3(x, 0.95, 0.24), Vector3(x + 0.1, 0.95, 0.12), 0.03, 0.03, 4, Shaper.STRAW, Color("6e5c3a"))
	s.col(-1.5, 0, -0.5, 1.5, 1.7, 0.45)
	_prop("秸秆垛", s)
	# 垃圾箱：一对带盖的绿桶
	s = Shaper.new(48)
	for k: float in [-0.34, 0.34]:
		s.box(k - 0.28, 0.1, -0.26, k + 0.28, 0.9, 0.26, Shaper.METAL, Color("2f7d4a"))
		s.box(k - 0.3, 0.9, -0.3, k + 0.3, 0.97, 0.28, Shaper.METAL, Color("276a3e"))
		s.box(k - 0.18, 0.45, 0.26, k + 0.18, 0.62, 0.265, Shaper.PLAIN, Color("e8e6dc"))
		for x: float in [-0.2, 0.2]: s.tube(Vector3(k + x, 0.08, -0.3), Vector3(k + x, 0.08, -0.22), 0.08, 0.08, 8, Shaper.PLAIN, Color("1b1a19"), true)
	s.col(-0.64, 0, -0.3, 0.64, 0.97, 0.3)
	_prop("垃圾箱", s)
	# 机井房：地头一间小砖房，蓝铁门，管子接进水泥池子
	s = Shaper.new(49)
	s.solid_box(-1.3, -0.2, -1.2, 1.3, 2.5, 1.2, Shaper.BRICK, Shaper.C.brick, {ny = null, pz = [Shaper.PLASTER, Shaper.C.lime]})
	s.solid_box(-1.42, 2.5, -1.32, 1.42, 2.66, 1.32, Shaper.CONCRETE, Shaper.C.conc)
	s.box(-0.5, 0, 1.2, 0.5, 2.0, 1.235, Shaper.METAL, Color("2d5c96"))
	for q in [[-0.5, 0.0, -0.45, 2.0], [0.45, 0.0, 0.5, 2.0], [-0.5, 1.95, 0.5, 2.0], [-0.5, 0.98, 0.5, 1.03]]: s.box(q[0], q[1], 1.235, q[2], q[3], 1.25, Shaper.METAL, Color("244b7c"))
	s.box(0.32, 0.95, 1.25, 0.38, 1.1, 1.28, Shaper.METAL, Shaper.C.steel)
	s.box(1.3, 1.5, -0.35, 1.32, 1.95, 0.35, Shaper.PLAIN, Color("141b28"))
	s.tube(Vector3(1.3, 0.5, 0.55), Vector3(2.0, 0.5, 0.55), 0.08, 0.08, 8, Shaper.METAL, Color("3b3f44"), true)
	s.tube(Vector3(2.0, 0.5, 0.55), Vector3(2.0, 0.28, 0.55), 0.08, 0.08, 8, Shaper.METAL, Color("3b3f44"), true)
	s.solid_box(1.55, -0.1, 0.05, 2.75, 0.35, 1.1, Shaper.CONCRETE, Shaper.C.conc)
	s.box(1.65, 0.3, 0.15, 2.65, 0.352, 1.0, Shaper.PLAIN, Color("3e5660"), {ny = null})
	var sign := Label3D.new()
	sign.name = "字"
	sign.text = "机井"
	sign.font = load("res://资源/字体.tres")
	sign.font_size = 96
	sign.pixel_size = 0.004
	sign.outline_size = 0
	sign.shaded = true
	sign.double_sided = false
	sign.modulate = Color("b3261e")
	sign.position = Vector3(0, 2.25, 1.212)
	_prop("机井房", s, sign)
	# 榆树：近、中、远三种精细程度
	for k in 3:
		for lod in 3:
			s = Shaper.new(50 + k)
			_elm(s, lod)
			_save(s.mesh(), "物件_榆树%d%s" % [k + 1, ["", "_中", "_远"][lod]])
	for k in 3:
		s = Shaper.new(60 + k)
		s.poplar(0, 0, 11.5, 62)
		_save(s.mesh(), "物件_杨树%d_远" % (k + 1))

func _elm(s: Shaper, lod: int) -> void:
	var far := lod == 2
	var bark := Color("6e6152")
	var h := 6.6
	s.tube(Vector3(0, -0.2, 0), Vector3(0.12, 2.3, 0.05), 0.2, 0.15, 5 if far else 9, Shaper.WOOD, bark)
	var blobs := []
	for i in 8:
		var a := i * 2.4
		var r := 0.0 if i == 7 else s.rnd(0.9, 1.75)
		var y := h * 0.86 if i == 7 else s.rnd(0.5, 0.82) * h
		var t := Vector3(cos(a) * r, y, sin(a) * r)
		blobs.append(t)
		if not far:
			var m := Vector3(0.12, 2.2, 0.05).lerp(t, 0.5) + Vector3(0, 0.25, 0)
			s.tube(Vector3(0.12, s.rnd(1.7, 2.25), 0.05), m, 0.085, 0.055, 5, Shaper.WOOD, bark)
			s.tube(m, t, 0.055, 0.012, 4, Shaper.WOOD, bark)
	var c := s.vary(Color("4f7036"), 0.15)
	for i in [1500, 520, 110][lod]:
		var b: Vector3 = blobs[i % 8]
		var a := s.rnd(0, TAU)
		var e := s.rnd(-0.9, 1.3)
		var d := Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e))
		var p := b + d * Vector3(1.35, 1.0, 1.35) * sqrt(s.rnd(0.25, 1))
		var l: float = s.rnd(1.0, 1.4) if far else (s.rnd(0.44, 0.64) if lod else s.rnd(0.22, 0.36))
		s.leaf(p - d * l * 0.3, d + Vector3(s.rnd(-0.7, 0.7), s.rnd(-0.9, 0.2), s.rnd(-0.7, 0.7)), l, l * 0.85, s.vary(Shaper.dim(c, 0.72 + 0.075 * (p.y - 2.0)), 0.18), 0.6, 1)

func _prop(nm: String, s: Shaper, extra: Node3D = null) -> void:
	var n := s.build(nm)
	_save(n.mesh, "物件_" + nm)
	if extra: n.add_child(extra)
	var path := "res://物件/%s.tscn" % nm
	if not FileAccess.file_exists(path):
		for c in n.get_children():
			c.owner = n
			for e in c.get_children(): e.owner = n
		var ps := PackedScene.new()
		ps.pack(n)
		ResourceSaver.save(ps, path)
	n.free()

func _place(nm: String, p: Vector3, yaw: float, group: String) -> Node3D:
	var n: Node3D = load("res://物件/%s.tscn" % nm).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	n.name = nm
	n.position = p
	n.rotation.y = yaw
	_group(group).add_child(n, true)
	return n

# ───────── 批量实例 ─────────
func _put(mesh: String, p: Vector3, yaw: float, sc: float, far: float, near := 0.0, shadow := false, group := "庄稼和杂物") -> void:
	var key := "%s|%d|%d" % [mesh, int(near), int(far)]
	var size := TREE_CELL if group == "树" else CELL
	if not bins.has(key): bins[key] = {mesh = mesh, near = near, far = far, shadow = shadow, group = group, cells = {}}
	var c := Vector2i(floori(p.x / size), floori(p.z / size))
	if not bins[key].cells.has(c): bins[key].cells[c] = []
	bins[key].cells[c].append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), p))

func _flush() -> void:
	var n := 0
	for key: String in bins:
		var b: Dictionary = bins[key]
		var mesh: Mesh = load(MESH % b.mesh)
		var size := TREE_CELL if b.group == "树" else CELL
		for c: Vector2i in b.cells:
			var xf: Array = b.cells[c]
			var o := Vector3((c.x + 0.5) * size, 0, (c.y + 0.5) * size)
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = xf.size()
			for i in xf.size(): mm.set_instance_transform(i, Transform3D(xf[i].basis, xf[i].origin - o))
			var mi := MultiMeshInstance3D.new()
			mi.name = "%s_%d_%d" % [b.mesh.trim_prefix("物件_"), c.x, c.y]
			mi.multimesh = mm
			mi.position = o
			# 同一格的远近两种要在同一个距离上交接，所以用一样大的外框
			if b.group == "树": mi.custom_aabb = AABB(Vector3(-size / 2 - 3, -0.5, -size / 2 - 3), Vector3(size + 6, 15, size + 6))
			mi.visibility_range_begin = b.near
			mi.visibility_range_end = b.far
			if not b.shadow: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_group(b.group).add_child(mi, true)
			n += 1
	print("批量块 ", n)

# ───────── 树 ─────────
func _tree(p: Vector2, sc: float, popl: bool, rng: RandomNumberGenerator) -> void:
	var k := 1 + rng.randi() % 3
	var yaw := rng.randf() * TAU
	if popl:
		_put("物件_杨树%d" % k, v3(p), yaw, sc * 0.86, 30, 0, true, "树")
		_put("物件_远树%d" % k, v3(p), yaw, sc, 72, 30, true, "树")
		_put("物件_杨树%d_远" % k, v3(p), yaw, sc, 0, 72, true, "树")
	else:
		_put("物件_榆树%d" % k, v3(p), yaw, sc, 30, 0, true, "树")
		_put("物件_榆树%d_中" % k, v3(p), yaw, sc, 72, 30, true, "树")
		_put("物件_榆树%d_远" % k, v3(p), yaw, sc, 0, 72, true, "树")
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = 0.2
	cy.height = 3.0
	cs.shape = cy
	cs.position = v3(p, 1.5)
	_trunks.add_child(cs, true)
	taken.append(p)

var _trunks: StaticBody3D

func _trunk_body() -> void:
	if _trunks: return
	_trunks = StaticBody3D.new()
	_trunks.name = "树干碰撞"
	_group("树").add_child(_trunks)

func _trees() -> void:
	_trunk_body()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var noise := FastNoiseLite.new()
	noise.seed = 3
	noise.frequency = 0.012
	for t in data.trees:
		var p := v2(t)
		if _road_gap(p) < 0.8 or _in_building(p, 1.2) or _near_wall(p, -1, 0.7) or _at_home(p, 1.5): continue
		if gates.any(func(g): return g.distance_to(p) < 4): continue
		_tree(p, t[2] * 0.95, noise.get_noise_2d(p.x, p.y) > 0.12, rng)
	# 北路两旁的杨树
	for r in data.roads:
		if r.t != "p": continue
		for i in r.p.size() - 1:
			var a := v2(r.p[i])
			var b := v2(r.p[i + 1])
			var d := (b - a).normalized()
			var x := 0.0
			while x < a.distance_to(b):
				for k: float in [-1.0, 1.0]:
					var p: Vector2 = a + d * (x + rng.randf_range(-1, 1)) + Vector2(-d.y, d.x) * k * (r.w / 2 + 2.4)
					var inside := Geometry2D.is_point_in_polygon(p, poly(data.hull))
					if rng.randf() > (0.22 if inside else 0.7) or p.length() > 900: continue
					if _road_gap(p) < 1.4 or _at_home(p, 1.5) or _in_building(p, 2.5) or _near_wall(p, -1, 1.8) or gates.any(func(g): return g.distance_to(p) < 5): continue
					if not FLAT.has_point(p): continue
					_tree(p, rng.randf_range(0.8, 1.15), true, rng)
				x += 6.5
	# 远处田野里零散的树
	for i in 220:
		var a := rng.randf() * TAU
		var p := Vector2(110, 85) + Vector2(cos(a), sin(a)) * rng.randf_range(480, 1500)
		for k in 1 + rng.randi() % 4: _put("物件_杨树%d_远" % (1 + rng.randi() % 3), _drop(p + Vector2(rng.randf_range(-9, 9), rng.randf_range(-9, 9))), rng.randf() * TAU, rng.randf_range(0.8, 1.2), 0, 0, false, "远树")

# 落到起伏的地面上
var _gt: TriangleMesh
func _drop(p: Vector2) -> Vector3:
	if _gt == null: _gt = (load(MESH % "村子_大地") as Mesh).generate_triangle_mesh()
	var h := _gt.intersect_ray(Vector3(p.x, 400, p.y), Vector3.DOWN)
	return h.position if h else v3(p)

# ───────── 庄稼 ─────────
func _field(o: Vector2, ux: Vector2, w: float, l: float, what: String, kinds: int, dx: float, dz: float, far: float, rng: RandomNumberGenerator) -> void:
	var uz := Vector2(-ux.y, ux.x)
	var z := 0.0
	while z < l:
		var x := 0.0
		while x < w:
			var p := o + ux * (x + rng.randf_range(-0.07, 0.07)) + uz * (z + rng.randf_range(-0.05, 0.05))
			if rng.randf() < 0.95 and _road_gap(p) > 1.2 and not _in_building(p, 1.0) and not _near_wall(p, -1, 0.8) and not _at_home(p, 0.9):
				_put("物件_%s%d" % [what, 1 + rng.randi() % kinds], v3(p), rng.randf() * TAU, rng.randf_range(0.85, 1.1), far)
			x += dx
		z += dz

func _crops() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	# 巷子北边的玉米和菜地
	_field(Vector2(-36, -12), Vector2.RIGHT, 36, 15, "玉米", 4, 0.5, 0.85, 95, rng)
	_field(Vector2(-35, 5), Vector2.RIGHT, 34, 3.5, "白菜", 4, 0.55, 0.7, 60, rng)
	_field(Vector2(-35, 9.5), Vector2.RIGHT, 34, 3.5, "土豆", 2, 0.5, 0.7, 60, rng)
	# 自家西墙外的一小片
	var ux := _flat(home.basis.x)
	_field(_flat(home * Vector3(-37, 0, 2)), ux, 13, 5, "番茄", 4, 0.65, 0.9, 60, rng)
	_field(_flat(home * Vector3(-37, 0, 8)), ux, 13, 4.5, "茄子", 2, 0.6, 0.8, 60, rng)
	# 村边大路两侧的玉米地
	for q in [[0, 5, 1, 34.0, 44.0], [0, 4, -1, 30.0, 40.0], [3, 1, 1, 46.0, 24.0], [3, 2, -1, 40.0, 26.0], [1, 1, -1, 30.0, 30.0]]:
		var r: Dictionary = data.roads[q[0]]
		var a := v2(r.p[q[1]])
		var d := (v2(r.p[q[1] + 1]) - a).normalized()
		var side: Vector2 = Vector2(-d.y, d.x) * q[2]
		var o: Vector2 = a + side * (r.w / 2 + 5.5)
		_corn_block(o, d, side, q[3], q[4], rng)
	_farmland()

func _corn_block(o: Vector2, d: Vector2, side: Vector2, l: float, w: float, rng: RandomNumberGenerator) -> void:
	var hull := poly(data.hull)
	var i := 0.0
	while i < l:
		var j := 0.0
		while j < w:
			var p := o + d * (i + rng.randf_range(-0.08, 0.08)) + side * (j + rng.randf_range(-0.05, 0.05))
			if not Geometry2D.is_point_in_polygon(p, hull) and _road_gap(p) > 2 and rng.randf() < 0.95: _put("物件_玉米%d" % (1 + rng.randi() % 4), v3(p), rng.randf() * TAU, rng.randf_range(0.9, 1.12), 95)
			j += 0.85
		i += 0.5

# 村外再添几块地：铺地膜的、种油葵的，地头一条水泥渠，两处机井房
func _farmland() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 88
	var g := Shaper.new(95)
	var hull := poly(data.hull)
	# 路, 段, 哪边, 从段头往前多远, 顺路多长, 往外多宽, 种什么
	for q in [[0, 5, -1, 0.0, 40.0, 30.0, "膜"], [0, 5, 1, 48.0, 36.0, 30.0, "葵"], [0, 5, -1, 52.0, 44.0, 28.0, "葵"], [0, 6, -1, 6.0, 30.0, 24.0, "膜"],
			[1, 2, -1, 10.0, 40.0, 30.0, "膜"], [1, 2, 1, 14.0, 34.0, 28.0, "葵"]]:
		var r: Dictionary = data.roads[q[0]]
		var a := v2(r.p[q[1]])
		var d := (v2(r.p[q[1] + 1]) - a).normalized()
		var side: Vector2 = Vector2(-d.y, d.x) * q[2]
		var o: Vector2 = a + d * q[3] + side * (r.w / 2 + 5.5)
		var i := 0.0
		while i < q[4]:
			var j := 0.0
			while j < q[5]:
				var p := o + d * (i + 0.6) + side * (j + 1.0)
				if FLAT.has_point(p) and not Geometry2D.is_point_in_polygon(p, hull) and _road_gap(p) > 2.5 and not _in_building(p, 2):
					var c := [o + d * i + side * j, o + d * (i + 1.2) + side * j, o + d * (i + 1.2) + side * (j + 2), o + d * i + side * (j + 2)]
					g.quad(v3(c[0], 0.025), v3(c[1], 0.025), v3(c[2], 0.025), v3(c[3], 0.025), Vector3.UP, Shaper.SOIL, Shaper.dim(Color("6e5a41"), rng.randf_range(0.92, 1.06)))
					if q[6] == "膜":
						# 一垄一条白膜，中间拱起来，膜上一溜苗
						var m := o + d * (i + 0.6) + side * j
						var e := d * 0.36
						var crest := 0.1
						for k in [[-1.0, Vector3(-d.x, 2.5, -d.y)], [1.0, Vector3(d.x, 2.5, d.y)]]:
							g.quad(v3(m + e * k[0], 0.035), v3(m, crest), v3(m + side * 2, crest), v3(m + side * 2 + e * k[0], 0.035), k[1].normalized(), Shaper.GLOSS, Shaper.dim(Color("cfd6d4"), rng.randf_range(0.95, 1.04)))
						for h in 4:
							if rng.randf() < 0.9: _put("物件_土豆%d" % (1 + rng.randi() % 2), v3(m + side * (h * 0.5 + 0.25), crest - 0.02), rng.randf() * TAU, rng.randf_range(0.7, 0.95), 70)
					else:
						for h in 2:
							for w in 2:
								var sp: Vector2 = o + d * (i + 0.3 + w * 0.6 + rng.randf_range(-0.06, 0.06)) + side * (j + 0.5 + h * 1.0 + rng.randf_range(-0.08, 0.08))
								if rng.randf() < 0.93: _put("物件_向日葵%d" % (1 + rng.randi() % 3), v3(sp, 0.02), rng.randf() * 0.4, rng.randf_range(0.85, 1.1), 120)
				j += 2.0
			i += 1.2
		# 靠路这边一条水泥渠
		var s0: Vector2 = a + d * (q[3] - 1) + side * (r.w / 2 + 4.3)
		var s1: Vector2 = s0 + d * (q[4] + 2)
		if FLAT.has_point(s0) and FLAT.has_point(s1) and not Geometry2D.is_point_in_polygon(s0, hull) and not Geometry2D.is_point_in_polygon(s1, hull):
			g.push(Transform3D(Basis(Vector3.UP, atan2(-d.y, d.x)), v3(s0)))
			var l: float = q[4] + 2
			for z: float in [-1.0, 1.0]: g.box(0, -0.05, z * 0.26 - 0.06, l, 0.2, z * 0.26 + 0.06, Shaper.CONCRETE, Shaper.dim(Shaper.C.conc, 0.92), {ny = null})
			g.box(0, -0.05, -0.2, l, 0.025, 0.2, Shaper.CONCRETE, Shaper.dim(Shaper.C.conc, 0.7), {ny = null})
			g.pop()
	for q in [[0, 5, -1, 46.0], [1, 2, -1, 54.0]]:
		var r: Dictionary = data.roads[q[0]]
		var a := v2(r.p[q[1]])
		var d := (v2(r.p[q[1] + 1]) - a).normalized()
		var side: Vector2 = Vector2(-d.y, d.x) * q[2]
		var p: Vector2 = a + d * q[3] + side * (r.w / 2 + 7.5)
		_place("机井房", v3(p), atan2(-side.x, -side.y), "田野")
	var mi := _finish(_group("田野"), g, "田野", Transform3D.IDENTITY)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# ───────── 巷子 ─────────
# 院墙外堆的秸秆、柴火、砖，巷口放一对垃圾箱
func _lanes() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var ok := func(p: Vector2, r: float) -> bool:
		return FLAT.has_point(p) and _road_gap(p) > 0.6 and not _in_building(p, 1.6) and not _at_home(p, 3) \
			and not gates.any(func(g): return g.distance_to(p) < r + 2.5) and not taken.any(func(t): return t.distance_to(p) < r)
	for r in data.roads:
		if r.t != "l": continue
		for i in r.p.size() - 1:
			var a := v2(r.p[i])
			var b := v2(r.p[i + 1])
			var d := (b - a).normalized()
			var n := Vector2(-d.y, d.x)
			var x := 3.0
			while x < a.distance_to(b) - 3:
				for k: float in [-1.0, 1.0]:
					var p: Vector2 = a + d * x + n * k * (r.w / 2 + 1.0)
					var roll := rng.randf()
					if roll > 0.34 or not ok.call(p, 1.8) or not _near_wall(p, -1, 2.4) or _near_wall(p, -1, 0.75): continue
					_place("秸秆垛" if roll < 0.2 else ("柴垛" if roll < 0.28 else "砖堆"), v3(p), atan2(-n.x * k, -n.y * k), "巷子")
					taken.append(p)
				x += rng.randf_range(6, 11)
		var e := v2(r.p[0])
		var d := (v2(r.p[1]) - e).normalized()
		for k: float in [1.0, -1.0]:
			var p: Vector2 = e + d * 4.5 + Vector2(-d.y, d.x) * k * (r.w / 2 + 0.8)
			if rng.randf() < 0.65 and ok.call(p, 1.2) and not _near_wall(p, -1, 0.6):
				_place("垃圾箱", v3(p), atan2(d.y * k, -d.x * k), "巷子")
				taken.append(p)
				break

# ───────── 公共的地方 ─────────
func _commons() -> void:
	# 村中空地：篮球架、健身器材、石碾子
	var sq := poly(data.square)
	var c := Vector2.ZERO
	for p in sq: c += p / sq.size()
	var d := (sq[1] - sq[0]).normalized()
	var n := Vector2(-d.y, d.x)
	var yaw := atan2(-d.y, d.x)
	_place("篮球架", v3(c - d * 17 + n * 1), yaw + PI / 2, "空地")
	_place("篮球架", v3(c + d * 9 + n * 1), yaw - PI / 2, "空地")
	for i in 4: _place("漫步机" if i % 2 else "单杠", v3(c + d * (-8 + i * 3.4) - n * 8.5), yaw, "空地")
	_place("石碾子", v3(c + d * 13 + n * 9), yaw + 0.6, "空地")
	for i in 3: _place("板凳", v3(c + d * (-4 + i * 4.0) + n * 10), yaw, "空地")
	_place("路灯", v3(c - n * 10.5), yaw, "空地")
	# 十字路口的路灯
	var cross := v2(data.roads[0].p[-1])
	_place("路灯", v3(cross + Vector2(8.4, -5.2)), -PI / 4 - PI / 2 + PI, "空地")
	# 自家巷子对面的场面：草垛和三轮车
	for q in [[28, 31, 1.0], [33.5, 33.5, 0.85], [4, 33, 0.9]]: _place("草垛", Vector3(q[0], 0, q[1]), q[0], "场面").scale = Vector3.ONE * q[2]
	_place("三轮车", Vector3(8.5, 0, 24.5), 0.25, "场面")
	_place("石碾子", Vector3(44, 0, 34), 0.4, "场面")
	_place("柴垛", home * Vector3(-21.6, 0, -5), PI / 2 + home.basis.get_euler().y, "场面")
	# 村口的牌子
	var r: Dictionary = data.roads[0]
	var a := v2(r.p[6])
	var e := (v2(r.p[7]) - a).normalized()
	var s := Shaper.new(80)
	for x: float in [-1.0, 1.0]: s.tube(Vector3(x, 0, 0), Vector3(x, 2.9, 0), 0.05, 0.05, 8, Shaper.METAL, Shaper.C.steel)
	s.box(-1.35, 1.75, -0.056, 1.35, 2.75, 0.056, Shaper.METAL, Color("1f4f9a"))
	for q in [[-1.3, 1.8, 1.3, 1.83], [-1.3, 2.67, 1.3, 2.7], [-1.3, 1.8, -1.27, 2.7], [1.27, 1.8, 1.3, 2.7]]: s.box(q[0], q[1], -0.06, q[2], q[3], 0.06, Shaper.PLAIN, Color.WHITE)
	s.col(-1.1, 0, -0.06, 1.1, 2.75, 0.06)
	var sign_p: Vector2 = a + e * 18 + Vector2(-e.y, e.x) * -(r.w / 2 + 1.85)
	var mi := _finish(_group("村口"), s, "村牌", Transform3D(Basis(Vector3.UP, atan2(-e.x, -e.y)), v3(sign_p)))
	for k: int in [1, -1]:
		var l := Label3D.new()
		l.name = "字" if k > 0 else "字背面"
		l.text = "星兜沟"
		l.font = load("res://资源/字体.tres")
		l.font_size = 150
		l.pixel_size = 0.0045
		l.outline_size = 0
		l.shaded = true
		l.double_sided = false
		l.modulate = Color(0.95, 0.96, 1)
		l.position = Vector3(0, 2.25, 0.066 * k)
		l.rotation.y = 0.0 if k > 0 else PI
		mi.add_child(l)

# ───────── 电线杆和电线 ─────────
func _poles() -> void:
	var s := Shaper.new(90)
	var tops: Array[Vector3] = []
	var lines := []
	# 自家巷子：东边这根接着屋里的电
	lines.append([Vector2(-32, 21), Vector2(8, 19.4), _flat(home * Vector3(17.2, 0, 20.9))])
	for r in data.roads:
		var len_all := 0.0
		for i in r.p.size() - 1: len_all += v2(r.p[i]).distance_to(v2(r.p[i + 1]))
		if len_all < 90 or r == data.roads[int(data.home.lane)]: continue
		var line := []
		var next := 12.0
		var at := 0.0
		for i in r.p.size() - 1:
			var a := v2(r.p[i])
			var b := v2(r.p[i + 1])
			var l := a.distance_to(b)
			while next < at + l:
				var d := (b - a) / l
				var got := Vector2.INF
				for slide: float in [0.0, 3.0, -3.0, 6.0, -6.0, 9.0]:
					for k: float in [1.0, 1.35, -1.0, -1.35]:
						var p: Vector2 = a + d * (next - at + slide) + Vector2(-d.y, d.x) * k * (r.w / 2 + 1.1)
						if got == Vector2.INF and _road_gap(p) > 0.45 and not _in_building(p, 0.9) and not _near_wall(p, -1, 0.45) and not _at_home(p, 6) and not gates.any(func(g): return g.distance_to(p) < 3): got = p
				if got != Vector2.INF and FLAT.has_point(got): line.append(got)
				next += 44
			at += l
		lines.append(line)
	for line in lines:
		for i in line.size():
			var d: Vector2 = (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
			if line.size() < 2: continue
			_place("电线杆", v3(line[i]), atan2(-d.y, d.x), "电线杆")
			taken.append(line[i])
			tops.append(v3(line[i], 7.8))
			if i == 0: continue
			var d0: Vector2 = (line[i] - line[maxi(i - 2, 0)]).normalized()
			if line[i].distance_to(line[i - 1]) > 70: continue
			for k: float in [-0.7, 0.0, 0.7]: _wire(s, v3(line[i - 1] + Vector2(-d0.y, d0.x) * k, 7.88), v3(line[i] + Vector2(-d.y, d.x) * k, 7.88), 0.9, 10)
	_wire(s, home * Vector3(17.2, 7.8, 20.2), home * Vector3(18.3, 3.2, -7.4), 0.5, 14)  # 进自家屋檐
	for e in eaves:
		var best := Vector3.INF
		for t in tops:
			if t.distance_to(e) < best.distance_to(e): best = t
		if best.distance_to(e) < 42: _wire(s, best, e, 0.5, 8)
	var mi := _finish(_group("电线杆"), s, "电线", Transform3D.IDENTITY)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _wire(s: Shaper, a: Vector3, b: Vector3, sag: float, n: int) -> void:
	var p := a
	for i in n:
		var t := float(i + 1) / n
		var q := a.lerp(b, t) - Vector3(0, sag * 4 * t * (1 - t), 0)
		s.tube(p, q, 0.012, 0.012, 3, Shaper.PLAIN, Color("17181c"))
		p = q

# ───────── 地名 ─────────
func _zones() -> void:
	var cross := v2(data.roads[0].p[-1])
	var sq := poly(data.square)
	var c := Vector2.ZERO
	for p in sq: c += p / sq.size()
	for z in [["村路", Vector2(11.5, 17.8), Vector2(91, 8.5), 0.0], ["场面", Vector2(14, 36), Vector2(66, 28), 0.0], ["十字路口", cross, Vector2(20, 20), 0.0], ["村中空地", c, Vector2(50, 34), atan2(-(sq[1] - sq[0]).y, (sq[1] - sq[0]).x)],
			["村北口", Vector2(88, -120), Vector2(90, 130), 0.0], ["村西", Vector2(-95, 110), Vector2(150, 250), 0.0], ["村东", Vector2(310, 235), Vector2(290, 230), 0.0], ["村南", Vector2(120, 385), Vector2(330, 190), 0.0]]:
		var a := Area3D.new()
		a.name = z[0]
		a.add_to_group("地名", true)
		a.monitoring = false
		a.monitorable = false
		a.collision_layer = 0
		a.collision_mask = 0
		a.position = v3(z[1], 1.6)
		a.rotation.y = z[3]
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(z[2].x, 4.4, z[2].y)
		cs.shape = b
		a.add_child(cs)
		_group("地名").add_child(a)
	var g := _group("烟囱口")  # 工具/点缀.gd 在这些地方放炊烟
	for p in chimneys:
		var m := Marker3D.new()
		m.name = "口"
		m.position = p
		g.add_child(m, true)
