extends SceneTree
# 照地图搭呼和浩特市区和它到布袋沟之间的旷野：读 工具/数据/市区.json，生成 场景/市区.scn 和 场景/旷野.scn。
#   Godot --path . --script res://工具/市区.gd
# 不能加 --headless（无头模式不保存批量实例）。已有场景不会被覆盖，要重来加  -- --force；只重做市区、不动旷野再加 --city
#
# 坐标是真实的米：x 向东，z 向南，原点在新华广场。布袋沟的原点在 data.village，离这里约 54 公里。
# 路、高架、河、铁路、公园、村名、地标的位置是真的；一栋栋楼是按片区随手摆的，只求大体像。
# 数据里 roads 的 c 是等级（0 高速 1 快速路 2 主干道 3 次干道 4 支路），w 路宽，o 单行，p 一串 [x, z, 桥面离地多高]。

const DATA := "res://工具/数据/市区.json"
const OUT_CITY := "res://场景/市区.scn"
const OUT_WILD := "res://场景/旷野.scn"
const MESH := "res://资源/网格/%s.res"
const STEP := 250.0                              # 地面一格多大
const LAND := Rect2(-45000, -40000, 90000, 110000)
const CELL := 1250.0                             # 楼、树多大一片归一组
const BIG := 2500.0                              # 路多大一片归一组
const OCC := 6.0                                 # 占地图一格多大
const VILLAGE_R := 4823.0                     # 村子自己的地面是圆的，半径这么大
enum {FREE, BUILT, ROAD, WALK}                   # 占地图：空地、楼、路、人行道
enum {HOME, TOWER, SHOP, COTTAGE, SHED, PLAIN, OFFICE, MALL}  # 楼的种类，与 着色器/楼房.gdshader 一致

var data: Dictionary
var rect: Rect2
var village: Vector2
var rng := RandomNumberGenerator.new()
var noise := FastNoiseLite.new()
var occ := PackedByteArray()
var mask := PackedByteArray()     # 河湖、铁路、公园、古迹占的格子，不能盖楼
var paving := false
const Joints := preload("res://工具/桥面.gd")
var joints: Joints                # 高架和匝道怎么接
var plan = null                   # 工具/城区规划.gd
var occ_w := 0
var occ_h := 0
var hs := PackedFloat32Array()    # 地面每个格点的高度
var gw := 0
var gh := 0
var urban := PackedFloat32Array() # 每 250 米一格，有多像城里
var ang := PackedFloat32Array()   # 每 500 米一格，街道朝哪边斜
var uw := 0
var uh := 0
var vil_tris := {}
var city: Node3D
var wild: Node3D
var blocks := {}                  # 片 -> {楼 = [...], 平房 = [...], box = [...]}
var dots := {}                    # 片 -> {树 = [...], 灯 = [...]}
var hamlets := {}
var plaza := Vector2.ZERO

func _initialize() -> void:
	if FileAccess.file_exists(OUT_CITY) and not "--force" in OS.get_cmdline_user_args():
		print("保留已有场景 ", OUT_CITY)
		quit()
		return
	data = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	rect = Rect2(data.rect[0], data.rect[1], data.rect[2] - data.rect[0], data.rect[3] - data.rect[1])
	village = Vector2(data.village[0], data.village[1])
	rng.seed = 471
	noise.seed = 9
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 1.0
	city = Node3D.new()
	city.name = "市区"
	city.set_script(load("res://脚本/市区.gd"))
	wild = Node3D.new()
	wild.name = "旷野"
	var t := Time.get_ticks_msec()
	for step in [_heights, _urban, _occupy, _landmarks, _plan, _streetside, _parks, _ground, _roads, _water, _hamlets, _flush, _zones]:
		step.call()
		print(step.get_method(), " ", Time.get_ticks_msec() - t, " 毫秒")
	for q in [[city, OUT_CITY], [wild, OUT_WILD]]:
		if q[1] == OUT_WILD and "--city" in OS.get_cmdline_user_args():
			q[0].free()
			continue
		_own(q[0], q[0])
		var ps := PackedScene.new()
		ps.pack(q[0])
		print("保存 ", q[1], " ", ResourceSaver.save(ps, q[1], ResourceSaver.FLAG_COMPRESS))
		q[0].free()
	quit()

func _own(n: Node, top: Node) -> void:
	for c in n.get_children():
		c.owner = top
		_own(c, top)

func _group(top: Node3D, nm: String) -> Node3D:
	var g := top.get_node_or_null(nm) as Node3D
	if g == null:
		g = Node3D.new()
		g.name = nm
		top.add_child(g)
	return g

func v3(p: Vector2, y := 0.0) -> Vector3: return Vector3(p.x, y, p.y)
func key(p: Vector2, size: float) -> Vector2i: return Vector2i((p / size).floor())

# ───────── 地面高低 ─────────
# 城里和土默川是平的；北边是大青山；布袋沟在南边的丘陵里，四周接着村子自己的地面
func _heights() -> void:
	var src: Array = (load(MESH % "村子_大地") as Mesh).surface_get_arrays(0)
	var P: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = src[Mesh.ARRAY_INDEX]
	for i in range(0, ix.size(), 3):
		var a := P[ix[i]]
		var b := P[ix[i + 1]]
		var c := P[ix[i + 2]]
		var lo := key(Vector2(minf(a.x, minf(b.x, c.x)), minf(a.z, minf(b.z, c.z))), 200)
		var hi := key(Vector2(maxf(a.x, maxf(b.x, c.x)), maxf(a.z, maxf(b.z, c.z))), 200)
		for x in range(lo.x, hi.x + 1):
			for y in range(lo.y, hi.y + 1): vil_tris.get_or_add(Vector2i(x, y), []).append([a, b, c])
	gw = int(LAND.size.x / STEP) + 1
	gh = int(LAND.size.y / STEP) + 1
	hs.resize(gw * gh)
	for j in gh:
		for i in gw: hs[j * gw + i] = _shape(LAND.position + Vector2(i, j) * STEP)

const FOOT := [[-45000, 11000], [-12500, -2000], [-9700, -4600], [-5000, -7200], [0, -9200], [12500, -11500], [45000, -19000]]  # 山脚线
func _shape(p: Vector2) -> float:
	var foot := 0.0
	for i in FOOT.size() - 1:
		if p.x >= FOOT[i][0] and p.x <= FOOT[i + 1][0]: foot = remap(p.x, FOOT[i][0], FOOT[i + 1][0], FOOT[i][1], FOOT[i + 1][1])
	foot += noise.get_noise_2d(p.x / 4000, 3) * 500 * smoothstep(9000, 16000, p.length())
	var h := 0.0
	var into := foot - p.y
	if into > 0:
		var ridge := 0.0
		var amp := 0.55
		var q := p / 6500.0
		for o in 5:
			ridge += amp * (1.0 - absf(noise.get_noise_2d(q.x, q.y + o * 17.0)) * 2.1)
			q *= 2.1
			amp *= 0.48
		h = smoothstep(0, 900, into) * 25 + smoothstep(400, 9000, into) * maxf(ridge, 0.05) * 1150
	var south := smoothstep(34000, 46000, p.y + noise.get_noise_2d(p.x / 9000, 7) * 5000)
	if south > 0: h += south * (45 + 75 * noise.get_noise_2d(p.x / 2600, p.y / 2600) + 22 * noise.get_noise_2d(p.x / 800, p.y / 800))
	var v := p - village
	var c := v.limit_length(VILLAGE_R)
	var d := v.distance_to(c)
	if d < 5000: h = lerpf(_village_height(c * 0.995), maxf(h, 0), smoothstep(0, 5000, d))
	if d == 0.0: return h - 6.0 * smoothstep(0, 600, VILLAGE_R - v.length())  # 压到村子自己的地面底下
	return maxf(h, 0.0)

func _village_height(p: Vector2) -> float:
	for t in vil_tris.get(key(p, 200), []):
		var r = Geometry3D.ray_intersects_triangle(v3(p, 999), Vector3.DOWN, t[0], t[1], t[2])
		if r != null: return r.y
	return 0.0

# 地面上任意一点的高度，和画出来的三角形完全一致
func height(p: Vector2) -> float:
	var v := p - village
	if v.length() < VILLAGE_R - 700: return _village_height(v)
	if v.length() < VILLAGE_R: return maxf(_village_height(v), _land(p))  # 接缝一圈两层地面叠着，取上面那层
	return _land(p)

func _land(p: Vector2) -> float:
	var q := (p - LAND.position) / STEP
	var i := clampi(int(q.x), 0, gw - 2)
	var j := clampi(int(q.y), 0, gh - 2)
	var f := q - Vector2(i, j)
	var a := hs[j * gw + i]
	var c := hs[(j + 1) * gw + i + 1]
	if f.x >= f.y:
		var b := hs[j * gw + i + 1]
		return a + (b - a) * f.x + (c - b) * f.y
	var d := hs[(j + 1) * gw + i]
	return a + (d - a) * f.y + (c - d) * f.x

# ───────── 哪里算城里、街道朝哪边 ─────────
func _urban() -> void:
	uw = int(rect.size.x / STEP)
	uh = int(rect.size.y / STEP)
	var raw := PackedFloat32Array()
	raw.resize(uw * uh)
	var aw := uw / 2 + 1
	var ah := uh / 2 + 1
	var sx := PackedFloat32Array()
	var sy := PackedFloat32Array()
	sx.resize(aw * ah)
	sy.resize(aw * ah)
	for r in data.roads:
		if r.c == 0: continue
		for i in r.p.size() - 1:
			var a := Vector2(r.p[i][0], r.p[i][1])
			var b := Vector2(r.p[i + 1][0], r.p[i + 1][1])
			var l := a.distance_to(b)
			var n := maxi(1, ceili(l / 120))
			for k in n:
				var p := a.lerp(b, (k + 0.5) / n) - rect.position
				var x := floori(p.x / STEP)
				var y := floori(p.y / STEP)
				if x < 0 or y < 0 or x >= uw or y >= uh: continue
				raw[y * uw + x] += l / n * (0.6 if r.o else 1.0) * (0.5 if r.c == 1 else 1.0)
				var t := (b - a).angle() * 4
				sx[y / 2 * aw + x / 2] += cos(t) * l / n
				sy[y / 2 * aw + x / 2] += sin(t) * l / n
	urban.resize(uw * uh)
	for y in uh:
		for x in uw:
			var s := 0.0
			for j in range(maxi(0, y - 3), mini(uh, y + 4)):
				for i in range(maxi(0, x - 3), mini(uw, x + 4)): s += raw[j * uw + i]
			var p := rect.position + Vector2(x + 0.5, y + 0.5) * STEP
			var core := 1.0 - smoothstep(0.55, 1.25, (p / Vector2(9500, 6200) - Vector2(0.10, 0.05)).length())
			urban[y * uw + x] = clampf(smoothstep(3000, 12000, s) * 0.75 + core * 0.55, 0, 1) * (1.0 - smoothstep(2, 12, height(p)))
	ang.resize(aw * ah)
	for y in ah:
		for x in aw:
			var v := Vector2.ZERO
			for j in range(maxi(0, y - 1), mini(ah, y + 2)):
				for i in range(maxi(0, x - 1), mini(aw, x + 2)): v += Vector2(sx[j * aw + i], sy[j * aw + i])
			ang[y * aw + x] = v.angle() / 4 if v.length() > 1 else 0.0

func built(p: Vector2) -> float:
	var q := (p - rect.position) / STEP - Vector2(0.5, 0.5)
	if q.x < 0 or q.y < 0 or q.x >= uw - 1 or q.y >= uh - 1: return 0.0
	var i := int(q.x)
	var j := int(q.y)
	return lerpf(lerpf(urban[j * uw + i], urban[j * uw + i + 1], q.x - i), lerpf(urban[(j + 1) * uw + i], urban[(j + 1) * uw + i + 1], q.x - i), q.y - j)

func street_angle(p: Vector2) -> float:
	var q := ((p - rect.position) / (STEP * 2)).floor()
	return ang[clampi(int(q.y), 0, uh / 2) * (uw / 2 + 1) + clampi(int(q.x), 0, uw / 2)]

# ───────── 占地图 ─────────
func _occupy() -> void:
	occ_w = int(rect.size.x / OCC)
	occ_h = int(rect.size.y / OCC)
	occ.resize(occ_w * occ_h)
	mask.resize(occ_w * occ_h)
	paving = true
	for lane in 2:  # 先铺人行道，再铺路面
		for r in data.roads:
			for i in r.p.size() - 1:
				_stamp_line(Vector2(r.p[i][0], r.p[i][1]), Vector2(r.p[i + 1][0], r.p[i + 1][1]), r.w / 2 + (6.0 if lane == 0 else 0.0),
					WALK if lane == 0 or maxf(r.p[i][2], r.p[i + 1][2]) > 4 else ROAD)
	paving = false
	for r in data.rail:
		for i in r.size() - 1: _stamp_line(Vector2(r[i][0], r[i][1]), Vector2(r[i + 1][0], r[i + 1][1]), 11, BUILT)
	for r in data.rivers:
		for i in r.p.size() - 1: _stamp_line(Vector2(r.p[i][0], r.p[i][1]), Vector2(r.p[i + 1][0], r.p[i + 1][1]), river_width(r.n) / 2 + 7, BUILT)
	for q in data.lakes: _stamp_poly(q, BUILT)
	for q in data.parks: _stamp_poly(q, WALK)  # 公园里不盖楼，可以种树

func river_width(n: String) -> float: return {"大墨河": 46.0, "小墨河": 34.0, "东溪": 40.0, "揽月河": 22.0, "哈岚沟": 20.0}.get(n, 12.0)

func _set_occ(x: int, y: int, v: int) -> void:
	if x < 0 or y < 0 or x >= occ_w or y >= occ_h: return
	var i := y * occ_w + x
	if not paving: mask[i] = 1
	if occ[i] == FREE or occ[i] == WALK: occ[i] = v

func _stamp_line(a: Vector2, b: Vector2, hw: float, v: int) -> void:
	var n := maxi(1, ceili(a.distance_to(b) / 60))
	for k in n: _stamp(a.lerp(b, (k + 0.5) / n), (b - a).normalized(), a.distance_to(b) / n / 2 + 1, hw, v)

func _stamp(c: Vector2, ux: Vector2, hx: float, hz: float, v: int) -> void:
	var e := Vector2(absf(ux.x) * hx + absf(ux.y) * hz, absf(ux.y) * hx + absf(ux.x) * hz)
	var lo := ((c - e - rect.position) / OCC).floor()
	var hi := ((c + e - rect.position) / OCC).floor()
	for y in range(int(lo.y), int(hi.y) + 1):
		for x in range(int(lo.x), int(hi.x) + 1):
			var d := rect.position + Vector2(x + 0.5, y + 0.5) * OCC - c
			if absf(d.dot(ux)) <= hx + 2 and absf(ux.cross(d)) <= hz + 2: _set_occ(x, y, v)

func _stamp_poly(q: Array, v: int) -> void:
	var poly := _poly(q)
	var bb := _bounds(poly)
	var lo := ((bb.position - rect.position) / OCC).floor()
	var hi := ((bb.end - rect.position) / OCC).floor()
	for y in range(int(lo.y), int(hi.y) + 1):
		for x in range(int(lo.x), int(hi.x) + 1):
			if Geometry2D.is_point_in_polygon(rect.position + Vector2(x + 0.5, y + 0.5) * OCC, poly): _set_occ(x, y, v)

func _poly(q: Array) -> PackedVector2Array:
	var r := PackedVector2Array()
	for p in q: r.append(Vector2(p[0], p[1]))
	return r

func _bounds(q: PackedVector2Array) -> Rect2:
	var bb := Rect2(q[0], Vector2.ZERO)
	for p in q: bb = bb.expand(p)
	return bb

func masked(p: Vector2) -> bool:
	var q := (p - rect.position) / OCC
	if q.x < 0 or q.y < 0 or q.x >= occ_w or q.y >= occ_h: return true
	return mask[int(q.y) * occ_w + int(q.x)] == 1

func at(p: Vector2) -> int:
	var q := (p - rect.position) / OCC
	if q.x < 0 or q.y < 0 or q.x >= occ_w or q.y >= occ_h: return BUILT
	return occ[int(q.y) * occ_w + int(q.x)]

func vacant(c: Vector2, ux: Vector2, hx: float, hz: float) -> bool:
	var uz := Vector2(-ux.y, ux.x)
	var nx := maxi(2, ceili(hx * 2 / OCC))
	var nz := maxi(2, ceili(hz * 2 / OCC))
	for j in nz + 1:
		for i in nx + 1:
			if at(c + ux * lerpf(-hx, hx, float(i) / nx) + uz * lerpf(-hz, hz, float(j) / nz)) != FREE: return false
	return true

# ───────── 楼 ─────────
func _put(c: Vector2, yaw: float, size: Vector3, kind: int, color: Color, fh: float, lit: float, y := 0.0) -> void:
	var q: Dictionary = blocks.get_or_add(key(c, CELL), {楼 = [], 平房 = [], box = []})
	q["平房" if kind == COTTAGE else "楼"].append([Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(size), v3(c, y)), color, Color(kind, fh, rng.randf(), lit)])
	q.box.append_array([c.x, c.y, size.x / 2, size.z / 2, yaw, y, y + size.y])

const WALLS := ["cfc4ad", "c9b79a", "bfa488", "d6d0c4", "b98e74", "a9785f", "d9cfae", "b7b9b8", "c8b0a0", "ddd8cc"]
const NEW_WALLS := ["b59a7c", "c7ad8c", "a98a70", "cdc3b0", "9f8672", "d2c8b8", "b4a89a"]
const GLASS := ["5c7484", "4d6678", "6b7f88", "55707a", "7a8a90", "8a7f70"]
const TILES := ["7d8083", "85807a", "9a5a48", "8d6a58"]
func pick(a: Array) -> Color:
	var c := Color(a[rng.randi() % a.size()])
	var k := rng.randf_range(0.9, 1.06)
	return Color(minf(c.r * k, 1), minf(c.g * k, 1), minf(c.b * k, 1))

# 街块、地块、小区、门脸都在 工具/城区规划.gd。这之后占地图只用来躲开已有的东西
func _plan() -> void:
	paving = true
	plan = preload("res://工具/城区规划.gd").new()
	plan.run(self)
	var mat := _mat("地块")
	var sheets: Array[ArrayMesh] = []
	for k: Vector2i in plan.sheets: sheets.append(plan.sheets[k].mesh(mat))
	print("铺地重叠 ", preload("res://工具/铺地去重.gd").clean(sheets))
	for k: Vector2i in plan.sheets: _show(city, "地块", "地块%d_%d" % [k.x, k.y], sheets.pop_front())
	var unit := _finish(_block_shape(), "围墙")
	for k: Vector2i in plan.fences: _many(city, "围墙", "围墙%d_%d" % [k.x, k.y], unit, plan.fences[k], 900, true)
	city.set("places", plan.places)

func _block_shape() -> Shaper:
	var s := Shaper.new(1)
	s.box(-0.5, 0, -0.5, 0.5, 1, 0.5, LIT(0), Color.WHITE, {ny = null})
	return s

# ───────── 地标 ─────────
# Shaper 的材质编号在这里当“晚上被照得多亮”用：LIT(0) 不亮，LIT(0.5) 打着灯，LAMP 是灯本身
const LAMP := 255
func LIT(k: float) -> int: return 40 + int(k * 180)  # 躲开 Shaper 自己特殊对待的编号，着色器里再减回来
const GREY := Color("6f7376")
const GOLD := Color("c8962e")
const GREEN := Color("3f7a55")
const RED := Color("8f2f22")
const STONE := Color("c9c3b6")

func _landmarks() -> void:
	_plaza()
	var s := Shaper.new(6)  # 大召：山门、过殿、大雄宝殿
	_wall_ring(s, 52, 98, RED)
	_hall(s, 0, 82, 24, 11, 6, GREY, RED)
	_hall(s, 0, 36, 22, 13, 7, GREY, RED)
	s.solid_box(-17, 0, -52, 17, 13, -14, LIT(0.45), Color("e6e0d2"))
	s.box(-17.2, 10, -52.2, 17.2, 12.2, -13.8, LIT(0.3), Color("7a3226"))
	_hall(s, 0, -22, 30, 17, 5.5, GOLD, RED, 13.0)
	_hall(s, 0, -43, 30, 17, 5.5, GREEN, RED, 13.0)
	for x: float in [-36.0, 36.0]:
		for z: float in [48.0, 8.0, -32.0]: _hall(s, x, z, 11, 24, 5, GREY, RED)
	_site("大昙寺", s, Vector2(-1170, 2397), 0.16, Vector2(54, 100))

	s = Shaper.new(7)  # 席力图召和它的白塔
	_wall_ring(s, 46, 66, RED)
	_hall(s, 0, 54, 20, 10, 6, GREY, RED)
	s.solid_box(-15, 0, -40, 15, 12, -10, LIT(0.45), Color("3c6f86"))
	_hall(s, 0, -24, 30, 22, 5, GREEN, RED, 12.0)
	_stupa(s, Vector3(30, 0, 10), 15)
	_site("小昙寺", s, Vector2(-881, 2436), 0.16, Vector2(48, 68))

	s = Shaper.new(8)  # 五塔寺：高台上五座小塔
	_wall_ring(s, 44, 70, Color("8a7f72"))
	_hall(s, 0, 48, 18, 9, 5.5, GREY, RED)
	s.solid_box(-6, 0, -22, 6, 8.5, -7, LIT(0.55), Color("b08c55"))
	for i in 5: s.box(-6.3, 1.4 + i * 1.5, -22.3, 6.3, 1.65 + i * 1.5, -6.7, LIT(0.4), Color("5f7d5a"))
	for q in [[0.0, -14.5, 8.0, 1.6], [-4.2, -19.8, 6.2, 1.2], [4.2, -19.8, 6.2, 1.2], [-4.2, -9.2, 6.2, 1.2], [4.2, -9.2, 6.2, 1.2]]: _pagoda(s, Vector3(q[0], 8.5, q[1]), q[2], q[3], 5, 4, Color("b08c55"))
	_site("七塔寺", s, Vector2(-296, 2403), 0.16, Vector2(46, 72))

	s = Shaper.new(9)  # 清真大寺和望月楼
	_wall_ring(s, 36, 46, GREY)
	_hall(s, 0, -8, 26, 40, 8, GREY, Color("8b8e90"))
	s.tube(Vector3(24, 0, 28), Vector3(24, 21, 28), 4.2, 3.4, 6, LIT(0.5), Color("8b8e90"), true)
	s.tube(Vector3(24, 21, 28), Vector3(24, 22, 28), 5.2, 5.2, 6, LIT(0.4), STONE, true)
	s.tube(Vector3(24, 22, 28), Vector3(24, 27.5, 28), 2.6, 2.6, 6, LIT(0.6), Color("8b8e90"))
	s.tube(Vector3(24, 27.5, 28), Vector3(24, 33, 28), 4.4, 0.1, 6, LIT(0.5), GREEN)
	s.col(20, 0, 24, 28, 24, 32)
	_site("清和大寺", s, Vector2(-1004, 1284), 0.12, Vector2(38, 48))

	s = Shaper.new(10)  # 将军衙署
	_wall_ring(s, 50, 84, GREY)
	for q in [[66, 22, 10, 6], [28, 26, 13, 7], [-12, 28, 14, 7.5], [-54, 24, 12, 6.5]]: _hall(s, 0, q[0], q[1], q[2], q[3], GREY, RED)
	for x: float in [-36.0, 36.0]:
		for z: float in [40.0, 0.0, -40.0]: _hall(s, x, z, 10, 26, 4.8, GREY, RED)
	_site("镇北府署", s, Vector2(1609, -544), 0.28, Vector2(52, 86))

	s = Shaper.new(11)  # 内蒙古博物院：一道从地面升起来的大坡，高头上一匹奔马
	var gold := Color("a98552")
	s.hexa([Vector3(-180, 0, 60), Vector3(20, 0, 60), Vector3(20, 0, -60), Vector3(-180, 0, -60), Vector3(-180, 5, 56), Vector3(20, 38, 46), Vector3(20, 38, -46), Vector3(-180, 5, -56)], LIT(0.30), gold)
	s.hexa([Vector3(-176, 5.6, 22), Vector3(19, 37.9, 18), Vector3(19, 37.9, -18), Vector3(-176, 5.6, -22), Vector3(-176, 6.4, 20), Vector3(19, 38.6, 16), Vector3(19, 38.6, -16), Vector3(-176, 6.4, -20)], LIT(0.05), Color("55783a"))
	s.hexa([Vector3(50, 0, 70), Vector3(180, 0, 70), Vector3(180, 0, -70), Vector3(50, 0, -70), Vector3(44, 34, 60), Vector3(172, 22, 60), Vector3(172, 22, -60), Vector3(44, 34, -60)], LIT(0.30), Color("b39468"))
	s.solid_box(20, 0, -40, 50, 22, 40, LIT(0.6), Color("5c7484"))
	s.col(-80, 0, -58, 20, 22, 58)
	s.col(50, 0, -66, 176, 26, 66)
	_horse(s, Vector3(8, 36, 0), 3.2)
	_site("朔原博物院", s, Vector2(8156, -2231), 0.26, Vector2(184, 78))

	s = Shaper.new(12)  # 呼和浩特东站：长屋顶，正中一个像蒙古包的穹顶
	s.solid_box(-165, 0, -38, 165, 22, 38, LIT(0.45), Color("6f8794"))
	s.box(-172, 22, -46, 172, 25.5, 46, LIT(0.35), Color("d8dadb"))
	for i in 23: s.box(-166 + i * 15, 0, 38, -164.6 + i * 15, 22, 41, LIT(0.6), Color("e4e2dc"))
	s.lathe(Vector3.ZERO, [[52, 0], [52, 26], [47, 34], [34, 42], [15, 47], [0.1, 48]], 40, LIT(0.45), Color("dfe1e1"))
	_site("枕川东站", s, Vector2(8199, -3276), 0.26, Vector2(176, 60))

	s = Shaper.new(13)  # 呼和浩特站
	s.solid_box(-82, 0, -24, 82, 17, 24, LIT(0.45), Color("cfc6b2"))
	s.solid_box(-24, 0, -27, 24, 27, 27, LIT(0.6), Color("7f929c"))
	s.box(-86, 17, -27, 86, 18.6, 27, LIT(0.3), Color("a7552f"))
	s.box(-28, 27, -30, 28, 29, 30, LIT(0.3), Color("a7552f"))
	for i in 15: s.box(-78 + i * 11, 0, 24, -76.8 + i * 11, 17, 25.2, LIT(0.6), Color("e8e2d2"))
	_site("枕川站", s, Vector2(-168, -1030), 0.0, Vector2(88, 34))

	s = Shaper.new(14)  # 体育场：一个大碗，上面一圈白棚
	s.push(Transform3D(Basis.from_scale(Vector3(1.25, 1, 1)), Vector3.ZERO))
	s.lathe(Vector3.ZERO, [[92, 0], [104, 26], [100, 32], [60, 6], [58, 0.4]], 56, LIT(0.35), Color("c4c8ca"))
	s.lathe(Vector3.ZERO, [[106, 31], [98, 40], [72, 38], [72, 37.2], [97, 38.6], [105, 30.6]], 56, LIT(0.6), Color("e8eaeb"))
	s.tube(Vector3(0, 0.1, 0), Vector3(0, 0.3, 0), 58, 58, 48, LIT(0.15), Color("a2503a"), true)
	s.tube(Vector3(0, 0.3, 0), Vector3(0, 0.4, 0), 46, 46, 48, LIT(0.15), Color("47753a"), true)
	s.pop()
	for i in 28:
		var a := TAU * i / 28
		s.solids.append([Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * 118, 13, sin(a) * 98)), Vector3(8, 26, 27)])
	_site("枕川体育场", s, Vector2(-1253, -3482), 0.2, Vector2(136, 110))

	s = Shaper.new(15)  # 昭君墓：黄土堆成的青冢，顶上一座亭子
	s.lathe(Vector3.ZERO, [[68, 0], [46, 12], [44, 13], [20, 30], [13, 33], [0.1, 33.2]], 36, LIT(0.12), Color("5c7038"))
	for k in 3: s.solids.append([Transform3D(Basis.IDENTITY, Vector3(0, 5.5 + k * 11, 0)), Vector3([94, 56, 26][k], 11, [94, 56, 26][k])])
	for i in 6:
		var a := TAU * i / 6
		s.tube(Vector3(cos(a) * 3.4, 33, sin(a) * 3.4), Vector3(cos(a) * 3.4, 37, sin(a) * 3.4), 0.2, 0.2, 6, LIT(0.5), RED)
	s.tube(Vector3(0, 37, 0), Vector3(0, 41, 0), 5.4, 0.1, 6, LIT(0.5), GREEN)
	s.box(-9, 0, 68, 9, 0.14, 330, LIT(0.12), Color("b3aca0"))
	_hall(s, 0, 318, 26, 11, 6.5, GREY, RED)
	s.solid_box(-3, 0, 118, 3, 2, 122, LIT(0.3), STONE)
	s.tube(Vector3(0, 2, 120), Vector3(0, 5.6, 120), 0.9, 0.5, 10, LIT(0.4), Color("e6e2d8"))
	s.ell(Vector3(0, 6.1, 120), Vector3(0.45, 0.6, 0.45), 8, 6, LIT(0.4), Color("e6e2d8"))
	_site("落雁墓", s, Vector2(1318, 12544), 0.0, Vector2(80, 80))

	s = Shaper.new(16)  # 万部华严经塔：八角七层，老百姓叫白塔
	_pagoda(s, Vector3.ZERO, 55, 9.5, 7, 8, Color("e2dccd"))
	s.col(-8, 0, -8, 8, 50, 8)
	_site("万卷星塔", s, Vector2(18442, -1858), 0.0)

	# 自治区政府：方方正正的石头楼
	var gy := 0.26
	var gx := Vector2(cos(gy), -sin(gy))
	for q in [[0.0, 0.0, 150.0, 46.0, 30.0], [-112.0, 34.0, 52.0, 24.0, 64.0], [112.0, 34.0, 52.0, 24.0, 64.0]]:
		var c: Vector2 = Vector2(8188, 339) + gx * q[0] + Vector2(-gx.y, gx.x) * q[1]
		_stamp(c, gx, q[2] / 2, q[4] / 2, BUILT)
		_put(c, gy, Vector3(q[2], q[3], q[4]), OFFICE, STONE, 3.9, 0.2)
	_stamp(Vector2(8188, 339) + Vector2(-gx.y, gx.x) * 110, gx, 140, 60, WALK)

# 新华广场：在原点边上找一块够大的空地
func _plaza() -> void:
	var best := INF
	var yaw := -street_angle(Vector2.ZERO)
	var ux := Vector2(cos(yaw), -sin(yaw))
	for x in range(-400, 401, 12):
		for z in range(-400, 401, 12):
			var p := Vector2(x, z)
			if p.length() < best and vacant(p, ux, 84, 62):
				best = p.length()
				plaza = p
	print("星华广场 ", plaza, " 偏离路口 ", best)
	var s := Shaper.new(5)
	s.box(-84, -0.3, -62, 84, 0.16, 62, LIT(0.10), Color("938c82"))
	s.col(-84, -0.3, -62, 84, 0.16, 62)
	for q in [[-84, -62, 84, -58], [-84, 58, 84, 62], [-84, -58, -80, 58], [80, -58, 84, 58]]: s.box(q[0], 0.16, q[1], q[2], 0.2, q[3], LIT(0.15), Color("8d4a3c"))
	for x: float in [-58.0, 58.0]:
		for z: float in [-36.0, 0.0, 36.0]:
			s.solid_box(x - 11, 0.16, z - 11, x + 11, 0.6, z + 11, LIT(0), Color("9c948a"))
			s.box(x - 10.4, 0.6, z - 10.4, x + 10.4, 0.64, z + 10.4, LIT(0), Color("4f7034"))
	s.solid_box(-5, 0.16, -48, 5, 1.2, -38, LIT(0.3), STONE)
	s.tube(Vector3(0, 1.2, -43), Vector3(0, 29, -43), 0.16, 0.08, 8, LIT(0.4), Color("d5d8da"))
	s.quad(Vector3(0.1, 24.6, -43), Vector3(6.1, 24.3, -42.6), Vector3(6.1, 28.3, -42.6), Vector3(0.1, 28.6, -43), Vector3.BACK, LIT(0.6), Color("c8201a"))
	for x: float in [-76.0, -38.0, 38.0, 76.0]:
		for z: float in [-54.0, 54.0]:
			s.tube(Vector3(x, 0.16, z), Vector3(x, 11, z), 0.12, 0.08, 6, LIT(0), Color("6c7176"))
			s.ell(Vector3(x, 11.3, z), Vector3(0.5, 0.5, 0.5), 8, 5, LAMP, Color("ffd9a0"))
	_site("星华广场", s, plaza, yaw)

func _site(nm: String, s: Shaper, p: Vector2, yaw: float, half := Vector2.ZERO) -> void:
	if half != Vector2.ZERO: _stamp(p, Vector2(cos(yaw), -sin(yaw)), half.x + 4, half.y + 4, BUILT)
	var mi := s.build(nm)
	mi.mesh.surface_set_material(0, _mat("地标"))
	ResourceSaver.save(mi.mesh, MESH % ("市区_" + nm), ResourceSaver.FLAG_COMPRESS)
	mi.mesh.take_over_path(MESH % ("市区_" + nm))
	mi.position = v3(p, height(p))
	mi.rotation.y = yaw
	_group(city, "地标").add_child(mi)

# 中式的殿：台基、红墙、柱子、四面出檐的屋顶。y 是坐在多高的地方
func _hall(s: Shaper, x: float, z: float, w: float, d: float, h: float, roof: Color, wall: Color, y := 0.0) -> void:
	s.at(x, y, z)
	var a := w / 2
	var b := d / 2
	if y == 0: s.solid_box(-a - 1.6, 0, -b - 1.6, a + 1.6, 0.9, b + 1.6, LIT(0.2), STONE)
	s.solid_box(-a + 0.8, 0.0, -b + 0.8, a - 0.8, h, b - 0.8, LIT(0.4), wall)
	for side: float in [-1.0, 1.0]:
		var n := maxi(2, roundi(w / 4.5))
		for i in n + 1:
			var cx := lerpf(-a + 0.3, a - 0.3, float(i) / n)
			s.tube(Vector3(cx, 0, side * (b - 0.2)), Vector3(cx, h, side * (b - 0.2)), 0.24, 0.24, 6, LIT(0.5), Color("a03a28"))
	var r := minf(a, b)
	var rise := r * 0.75 + 1
	var e := 1.9
	var t := r * 0.45
	var m := h + rise * 0.42
	var rx := maxf(a - r * 0.8, 0.2)
	var rz := maxf(b - r * 0.98, 0.15)
	var eave := [Vector3(-a - e, h, b + e), Vector3(a + e, h, b + e), Vector3(a + e, h, -b - e), Vector3(-a - e, h, -b - e)]
	var mid := [Vector3(-a + t, m, b - t), Vector3(a - t, m, b - t), Vector3(a - t, m, -b + t), Vector3(-a + t, m, -b + t)]
	var top := [Vector3(-rx, h + rise, rz), Vector3(rx, h + rise, rz), Vector3(rx, h + rise, -rz), Vector3(-rx, h + rise, -rz)]
	s.hexa(eave + mid, LIT(0.35), roof)
	s.hexa(mid + top, LIT(0.35), roof)
	s.box(-rx - 0.4, h + rise - 0.1, -rz - 0.15, rx + 0.4, h + rise + 0.55, rz + 0.15, LIT(0.4), Shaper.dim(roof, 0.75))
	s.pop()

func _wall_ring(s: Shaper, a: float, b: float, c: Color) -> void:
	for q in [[-a, -b, a, -b + 0.7], [-a, b - 0.7, -7, b], [7, b - 0.7, a, b], [-a, -b, -a + 0.7, b], [a - 0.7, -b, a, b]]:
		s.solid_box(q[0], 0, q[1], q[2], 3.2, q[3], LIT(0.15), c)
		s.box(q[0] - 0.25, 3.2, q[1] - 0.25, q[2] + 0.25, 3.6, q[3] + 0.25, LIT(0.1), GREY)

func _pagoda(s: Shaper, o: Vector3, h: float, r: float, tiers: int, sides: int, c: Color) -> void:
	var y := o.y
	var step := h * 0.86 / tiers
	for i in tiers:
		var k := r * (1.0 - 0.45 * i / tiers)
		s.tube(Vector3(o.x, y, o.z), Vector3(o.x, y + step * 0.82, o.z), k, k * 0.96, sides, LIT(0.6), c)
		s.tube(Vector3(o.x, y + step * 0.82, o.z), Vector3(o.x, y + step, o.z), k * 1.22, k * 0.9, sides, LIT(0.4), Shaper.dim(c, 0.72), true)
		y += step
	s.tube(Vector3(o.x, y, o.z), Vector3(o.x, o.y + h, o.z), r * 0.5, 0.05, sides, LIT(0.6), Shaper.dim(c, 0.8))

func _stupa(s: Shaper, o: Vector3, h: float) -> void:
	s.solid_box(o.x - h * 0.3, 0, o.z - h * 0.3, o.x + h * 0.3, h * 0.22, o.z + h * 0.3, LIT(0.6), Color("ece8de"))
	s.lathe(o, [[h * 0.2, h * 0.22], [h * 0.26, h * 0.36], [h * 0.24, h * 0.46], [h * 0.08, h * 0.54], [h * 0.06, h * 0.56]], 20, LIT(0.7), Color("f0ece4"))
	s.tube(o + Vector3(0, h * 0.55, 0), o + Vector3(0, h * 0.9, 0), h * 0.07, h * 0.03, 10, LIT(0.6), GOLD)
	s.ell(o + Vector3(0, h * 0.94, 0), Vector3.ONE * h * 0.04, 8, 5, LIT(0.7), GOLD)

func _horse(s: Shaper, o: Vector3, k: float) -> void:
	var c := Color("8f7d62")
	var m := LIT(0.6)
	s.ell(o + Vector3(0, 3.2, 0) * k, Vector3(1.7, 0.75, 0.6) * k, 12, 8, m, c)
	s.tube(o + Vector3(1.2, 3.5, 0) * k, o + Vector3(2.5, 5.0, 0) * k, 0.5 * k, 0.3 * k, 8, m, c)
	s.ell(o + Vector3(2.9, 5.0, 0) * k, Vector3(0.7, 0.32, 0.28) * k, 8, 6, m, c)
	for q in [[1.2, 2.9, 1.7], [0.9, 2.2, 0.6], [-1.2, -2.6, 1.2], [-1.0, -1.9, 0.2]]:
		s.tube(o + Vector3(q[0], 2.9, 0.3) * k, o + Vector3(q[1], q[2], 0.3) * k, 0.24 * k, 0.12 * k, 6, m, c)
	s.tube(o + Vector3(-1.6, 3.5, 0) * k, o + Vector3(-3.2, 3.9, 0) * k, 0.22 * k, 0.08 * k, 6, m, c)
	s.tube(o, o + Vector3(0, 2.6, 0) * k, 0.3 * k, 0.2 * k, 8, m, STONE)

# ───────── 行道树、路灯、公园 ─────────
func _dot(p: Vector2, kind: String, yaw: float, k: float) -> void:
	dots.get_or_add(key(p, CELL / 2), {树 = [], 灯 = []})[kind].append(Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3.ONE * k), v3(p, height(p))))

func _streetside() -> void:
	for r in data.roads:
		if r.c == 0: continue
		var along := 0.0
		for i in r.p.size() - 1:
			var a := Vector2(r.p[i][0], r.p[i][1])
			var b := Vector2(r.p[i + 1][0], r.p[i + 1][1])
			var l := a.distance_to(b)
			var d := (b - a) / maxf(l, 0.01)
			if maxf(r.p[i][2], r.p[i + 1][2]) < 0.5 and built(a) > 0.3:
				var n := Vector2(-d.y, d.x)
				for side: float in [-1.0, 1.0]:
					# 灯 40 米一盏，两边错开（和 着色器/街道.gdshader 里的光团对齐）；树 20 米一棵
					_line(a, d, l, n * side * (r.w / 2 + 1.0), along + (0.0 if side > 0 else 20.0), 40.0, "灯", -d.angle() + (0.0 if side > 0 else PI))
					if r.c > 1: _line(a, d, l, n * side * (r.w / 2 + 2.6), along + 9.0, 20.0, "树", 0.0)
			along += l

func _line(a: Vector2, d: Vector2, l: float, off: Vector2, from: float, gap: float, kind: String, yaw: float) -> void:
	var t := ceilf(from / gap) * gap - from
	while t < l:
		var p := a + d * t + off
		if plan.near_road(p)[0] > 0.6 and not masked(p) and not plan.at_door(p):  # 不站到别的路上，也不堵大门
			if kind == "树": _dot(p, kind, rng.randf() * TAU, rng.randf_range(0.8, 1.25))
			else: _dot(p, kind, yaw, 1.0)
		t += gap

func _parks() -> void:
	for q in data.parks:
		var poly := _poly(q)
		var bb := _bounds(poly)
		for i in int(bb.get_area() / 420):
			var p := bb.position + Vector2(rng.randf(), rng.randf()) * bb.size
			if at(p) == WALK and Geometry2D.is_point_in_polygon(p, poly) and noise.get_noise_2d(p.x / 120, p.y / 120) > -0.15: _dot(p, "树", rng.randf() * TAU, rng.randf_range(0.8, 1.5))

# ───────── 画出来 ─────────
func _mat(nm: String, params := {}) -> ShaderMaterial:
	var p := "res://资源/%s.tres" % nm
	if FileAccess.file_exists(p): return load(p)
	var m := ShaderMaterial.new()
	m.shader = load("res://着色器/%s.gdshader" % ("旷野" if nm == "城地" else nm))
	for k in params: m.set_shader_parameter(k, params[k])
	ResourceSaver.save(m, p)
	m.take_over_path(p)
	return m

# 一片网格：顶点、法线、颜色、UV、UV2，三角形自己转成顺时针
class Sheet:
	var p := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var u := PackedVector2Array()
	var w := PackedVector2Array()
	var ix := PackedInt32Array()
	func add(pt: Vector3, nr: Vector3, col: Color, uv := Vector2.ZERO, uv2 := Vector2.ZERO) -> void:
		p.append(pt)
		n.append(nr)
		c.append(col)
		u.append(uv)
		w.append(uv2)
	func tri(i: int, j: int, k: int) -> void:
		ix.append(i)
		var flip := (p[j] - p[i]).cross(p[k] - p[i]).dot(n[i]) > 0
		ix.append(k if flip else j)
		ix.append(j if flip else k)
	func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, nr: Vector3, col: Color) -> void:
		var i := p.size()
		for q: Vector3 in [a, b, d, e]: add(q, nr, col, Vector2(q.x + q.z, q.y), Vector2(99, 1))
		tri(i, i + 1, i + 2)
		tri(i, i + 2, i + 3)
	func mesh(mat: Material) -> ArrayMesh:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = p
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_TEX_UV] = u
		a[Mesh.ARRAY_TEX_UV2] = w
		a[Mesh.ARRAY_INDEX] = ix
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.surface_set_material(0, mat)
		return m

func _show(top: Node3D, group: String, nm: String, m: Mesh) -> void:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_group(top, group).add_child(mi, true)

func _solid(top: Node3D, nm: String, shape: Shape3D) -> void:
	var sb := top.get_node_or_null("碰撞") as StaticBody3D
	if sb == null:
		sb = StaticBody3D.new()
		sb.name = "碰撞"
		top.add_child(sb)
	var cs := CollisionShape3D.new()
	cs.name = nm
	cs.shape = shape
	sb.add_child(cs, true)

func _ground() -> void:
	var tex := {noise_tex = load("res://资源/贴图/噪声.res")}
	var wild_mat := _mat("旷野", tex)
	var city_mat := _mat("城地", tex.merged({offset = -village}))
	var tiles := {}
	for j in gh - 1:
		for i in gw - 1:
			var p := LAND.position + Vector2(i, j) * STEP
			var v := p + Vector2.ONE * STEP / 2 - village
			if v.length() < VILLAGE_R - STEP * 1.5: continue  # 村子自己有地面
			var mine := rect.has_point(p + Vector2.ONE)
			var k := key(p, 5000 if mine else 10000)
			tiles.get_or_add(Vector3i(k.x, k.y, int(mine)), []).append(Vector2i(i, j))
	for k: Vector3i in tiles:
		var mine := k.z == 1
		var s := Sheet.new()
		var o := Vector2.ZERO if mine else village
		var seen := {}
		var high := 0.0
		for c: Vector2i in tiles[k]:
			var id := []
			for e: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var g := c + e
				if not seen.has(g):
					seen[g] = s.p.size()
					var q := LAND.position + Vector2(g) * STEP
					var h := hs[g.y * gw + g.x]
					high = maxf(high, h)
					var hx := hs[g.y * gw + mini(g.x + 1, gw - 1)] - hs[g.y * gw + maxi(g.x - 1, 0)]
					var hz := hs[mini(g.y + 1, gh - 1) * gw + g.x] - hs[maxi(g.y - 1, 0) * gw + g.x]
					s.add(v3(q - o, h), Vector3(-hx, STEP * 2, -hz).normalized(), Color(built(q), smoothstep(15, 90, h) if q.y < 20000 else 0.0, 0))
				id.append(seen[g])
			s.tri(id[0], id[1], id[2])
			s.tri(id[0], id[2], id[3])
		var top := city if mine else wild
		var m := s.mesh(city_mat if mine else wild_mat)
		_show(top, "大地", "大地%d_%d" % [k.x, k.y], m)
		if high > 0.5: _solid(top, "起伏%d_%d" % [k.x, k.y], m.create_trimesh_shape())
	_solid(wild, "平地", WorldBoundaryShape3D.new())
	_solid(wild, "村子周围", (load(MESH % "村子_大地") as Mesh).create_trimesh_shape())
	var g := Sheet.new()
	for q in data.parks: _fill(g, _poly(q), 0.03, Color(0, 0, 1))
	_show(city, "大地", "公园", g.mesh(city_mat))

func _fill(s: Sheet, q: PackedVector2Array, y: float, c: Color) -> void:
	var t := Geometry2D.triangulate_polygon(q)
	var o := s.p.size()
	for p in q: s.add(v3(p, height(p) + y), Vector3.UP, c)
	for i in range(0, t.size(), 3): s.tri(o + t[i], o + t[i + 1], o + t[i + 2])

# 一条带子：路、河。pts 是 [位置, 离地高度]；glow 是一点上有多像城里，决定路灯亮不亮
func _ribbon(s: Sheet, pts: Array, w: float, lift: float, one: bool, glow: Callable, o: Vector2, before = null, after = null, bare := false) -> void:
	var along := 0.0
	var prev := -1
	for i in pts.size():
		var p: Vector2 = pts[i][0]
		var last = pts[i - 1][0] if i > 0 else before
		var next = pts[i + 1][0] if i < pts.size() - 1 else after
		var a: Vector2 = (p - last).normalized() if last != null else Vector2.ZERO
		var b: Vector2 = (next - p).normalized() if next != null else Vector2.ZERO
		var d := (a + b).normalized() if (a + b).length() > 0.01 else Vector2.RIGHT
		var n := Vector2(-d.y, d.x) * (w / 2) / maxf(0.5, absf(d.dot(b if b != Vector2.ZERO else a)))
		if i > 0: along += p.distance_to(pts[i - 1][0])
		var id := s.p.size()
		var col := Color(glow.call(p), 0, 0)
		for k: float in [-1.0, 1.0]:
			var q := p + n * k
			s.add(v3(q - o, maxf(height(q), height(p)) + lift + pts[i][1]), Vector3.UP, col, Vector2(k * w / 2, along), Vector2(-1, 0) if bare else Vector2(w / 2, 1 if one else 0))
		if prev >= 0:
			s.tri(prev, prev + 1, id)
			s.tri(prev + 1, id + 1, id)
		prev = id

# 把折线切成不超过 l 米的小段，才能贴着起伏的地
func _dense(p: Array, l: float) -> Array:
	var r := []
	for i in p.size():
		var b := Vector2(p[i][0], p[i][1])
		var y: float = p[i][2] if p[i].size() > 2 else 0.0
		if i > 0:
			var a: Vector2 = r[-1][0]
			var ya: float = r[-1][1]
			if a.distance_to(b) < 0.05: continue
			var n := ceili(a.distance_to(b) / l)
			for k in range(1, n): r.append([a.lerp(b, float(k) / n), lerpf(ya, y, float(k) / n)])
		r.append([b, y])
	return r

# 把长路按片切开，一段最多跨一片。每段是 [片, 点, 前一个点, 后一个点]：切口两边要按同一个拐弯方向对齐，不然弯道外侧会裂开一道缝
func _split(pts: Array, size: float) -> Array:
	var r := []
	var i := 0
	while i < pts.size() - 1:
		var k := key(pts[i][0], size)
		var j := i + 1
		while j < pts.size() - 1 and key(pts[j][0], size) == k: j += 1
		r.append([k, pts.slice(i, j + 1), pts[i - 1][0] if i > 0 else null, pts[j + 1][0] if j < pts.size() - 1 else null])
		i = j
	return r

func _roads() -> void:
	var mat := _mat("街道", {noise_tex = load("res://资源/贴图/噪声.res")})
	var sheets := {}
	var decks := {}
	joints = Joints.new(data.roads)
	print("接平高架和匝道 ", joints.level(), " 条")
	for id in joints.roads.size():
		var r: Dictionary = joints.roads[id]
		var hilly := height(Vector2(r.p[0][0], r.p[0][1])) > 0 or height(Vector2(r.p[-1][0], r.p[-1][1])) > 0
		var lift: float = 0.13 - r.c * 0.018 + rng.randf() * 0.012
		var bare: bool = r.get("bare", false)
		if bare: lift -= 0.03
		var fast: bool = r.c == 0
		for q in _split(_dense(r.p, 50 if hilly else 400), BIG):
			var s: Sheet = sheets.get_or_add(q[0], Sheet.new())
			_ribbon(s, q[1], r.w, lift, r.o > 0, func(p: Vector2) -> float: return 0.0 if fast else smoothstep(0.12, 0.4, built(p)), Vector2.ZERO, q[2], q[3], bare)
			_bridge(s, decks.get_or_add(q[0], Sheet.new()), q[1], r.w, lift, id, q[2], q[3])
	for k: Vector2i in sheets: _show(city, "路", "路%d_%d" % [k.x, k.y], sheets[k].mesh(mat))
	for k: Vector2i in decks:
		if decks[k].p.is_empty(): continue
		var sh := ConcavePolygonShape3D.new()
		sh.set_faces(decks[k].p)
		sh.backface_collision = true
		_solid(city, "桥面%d_%d" % [k.x, k.y], sh)
	var rail := Sheet.new()  # 铁路：碎石路基，两条亮轨
	for r in data.rail: _rails(rail, _dense(r, 100))
	_show(city, "路", "铁路", rail.mesh(_mat("地标")))
	# 城外的公路，接上布袋沟北边的大路
	var out := {}
	var roads: Array = data.wild_roads
	roads.append({c = 3, w = 11.0, o = 0, p = _link(village)})
	for r in roads:
		var lift: float = 0.32 - r.c * 0.03 + rng.randf() * 0.02
		for q in _split(_dense(r.p, 60), 10000):
			_ribbon(out.get_or_add(q[0], Sheet.new()), q[1], r.w, lift, r.o > 0, func(_p: Vector2) -> float: return 0.0, village, q[2], q[3])
	for k: Vector2i in out: _show(wild, "公路", "公路%d_%d" % [k.x, k.y], out[k].mesh(mat))

# 村庄图画到村北 600 米为止，从那儿接着大路的真实走向往北，拐到最近的公路上
static func _link(origin: Vector2) -> Array:
	var a := origin + Vector2(275.17, -1106.44)
	var b := origin + Vector2(-1035.9, -1820.5)
	var r := []
	for q in [Vector2(176.7, -615), Vector2(188.48, -672.84), Vector2(225.75, -865.9), Vector2(251.3, -991.02)]: r.append([origin.x + q.x, origin.y + q.y, 0.0])
	for i in 25:
		var p := a.bezier_interpolate(a + Vector2(90, -430), b + Vector2(620, 60), b, i / 24.0)
		r.append([p.x, p.y, 0.0])
	return r

func _rails(s: Sheet, pts: Array) -> void:
	for i in pts.size() - 1:
		var a: Vector2 = pts[i][0]
		var b: Vector2 = pts[i + 1][0]
		var n := (b - a).normalized().orthogonal()
		var ya := height(a)
		var yb := height(b)
		for q in [[0.0, 2.4, 0.22, Color("6b645c", 0.157)], [-0.72, 0.05, 0.36, Color("a3a6a8", 0.157)], [0.72, 0.05, 0.36, Color("a3a6a8", 0.157)]]:
			var l: Vector2 = n * (q[0] - q[1])
			var r: Vector2 = n * (q[0] + q[1])
			s.quad(v3(a + l, ya + q[2]), v3(a + r, ya + q[2]), v3(b + r, yb + q[2]), v3(b + l, yb + q[2]), Vector3.UP, q[3])

# 高架：桥板的侧面、底面、护栏，底下的墩子。deck 里攒碰撞用的三角形。me 是第几条路
# 护栏每两米看一次：落在别的路的车道里（匝道汇进主桥、两条匝道并线）就断开，不拦路
func _bridge(s: Sheet, deck: Sheet, pts: Array, w: float, lift: float, me: int, before = null, after = null) -> void:
	var side := Color(0.4, 1, 0)
	var ns := []  # 每个点往右手边的方向，拐弯处按夹角放长，和路面的边对齐，弯道里外的护栏才不会戳进来或裂开
	for i in pts.size():
		var last = pts[i - 1][0] if i > 0 else before
		var next = pts[i + 1][0] if i < pts.size() - 1 else after
		var u: Vector2 = (pts[i][0] - last).normalized() if last != null else Vector2.ZERO
		var v: Vector2 = (next - pts[i][0]).normalized() if next != null else Vector2.ZERO
		var m := (u + v).normalized() if (u + v).length() > 0.01 else Vector2.RIGHT
		ns.append(Vector2(-m.y, m.x) / maxf(0.5, absf(m.dot(v if v != Vector2.ZERO else u))))
	var along := 14.0  # 离上一个桥墩多远
	for i in pts.size() - 1:
		var ya: float = pts[i][1]
		var yb: float = pts[i + 1][1]
		if maxf(ya, yb) < 0.3: continue
		var a: Vector2 = pts[i][0]
		var b: Vector2 = pts[i + 1][0]
		var d := (b - a).normalized()
		var n := Vector2(-d.y, d.x)
		var ua := ya
		var ub := yb
		var la := ya - 1.3 if ya > 3.5 else -0.3
		var lb := yb - 1.3 if yb > 3.5 else -0.3
		la += height(a)
		lb += height(b)
		ya += height(a) + lift
		yb += height(b) + lift
		var l := a.distance_to(b)
		var ra: Vector2 = ns[i] * w / 2
		var rb: Vector2 = ns[i + 1] * w / 2
		var cuts := maxi(1, ceili(l / 2))
		for e: float in [-1.0, 1.0]:
			var open := []
			for k in cuts:
				var f := (k + 0.5) / cuts
				open.append(joints.opens((a + ra * e).lerp(b + rb * e, f), n * e, lerpf(ua, ub, f), me))
			var k := 0
			while k < cuts:
				var to := k + 1
				while to < cuts and open[to] == open[k]: to += 1
				var f := float(k) / cuts
				var g := float(to) / cuts
				var p := (a + ra * e).lerp(b + rb * e, f)
				var q := (a + ra * e).lerp(b + rb * e, g)
				var yp := lerpf(ya, yb, f)
				var yq := lerpf(ya, yb, g)
				var lp := lerpf(la, lb, f)
				var lq := lerpf(la, lb, g)
				if open[k]:  # 只留桥板的侧面，藏在路面底下
					s.quad(v3(p, lp), v3(q, lq), v3(q, maxf(lq, yq - 0.25)), v3(p, maxf(lp, yp - 0.25)), v3(n * e), side)
					for m in range(k, to):
						var g0 := float(m) / cuts
						var g1 := float(m + 1) / cuts
						var e0 := (a + ra * e).lerp(b + rb * e, g0)
						var e1 := (a + ra * e).lerp(b + rb * e, g1)
						_skirt(s, deck, v3(e0, lerpf(ya, yb, g0)), v3(e1, lerpf(ya, yb, g1)), joints.brim(e0, e1, n * e, lerpf(ua, ub, (g0 + g1) / 2), me))
				else:
					var ip := p - n * e * 0.3
					var iq := q - n * e * 0.3
					s.quad(v3(p, lp), v3(q, lq), v3(q, yq + 0.9), v3(p, yp + 0.9), v3(n * e), side)
					s.quad(v3(ip, yp), v3(iq, yq), v3(iq, yq + 0.9), v3(ip, yp + 0.9), v3(n * -e), side)
					s.quad(v3(p, yp + 0.9), v3(q, yq + 0.9), v3(iq, yq + 0.9), v3(ip, yp + 0.9), Vector3.UP, side)
					# 两头都封上：断口可能正好在两段的接头，不封就看得见空心
					s.quad(v3(p, yp - 0.25), v3(ip, yp - 0.25), v3(ip, yp + 0.9), v3(p, yp + 0.9), v3(-d), side)  # 断口的端头
					s.quad(v3(q, yq - 0.25), v3(iq, yq - 0.25), v3(iq, yq + 0.9), v3(q, yq + 0.9), v3(d), side)
					for t: Vector3 in [v3(p, lp), v3(q, lq), v3(q, yq + 0.9), v3(p, lp), v3(q, yq + 0.9), v3(p, yp + 0.9)]: deck.p.append(t)
				k = to
		# 整条路的两头顶在别的路上，也收一条
		var whole: Array = joints.roads[me].p
		for tip: Array in [[a, ra, ua, ya, -d, whole[0]], [b, rb, ub, yb, d, whole[-1]]]:
			if tip[0].distance_to(Vector2(tip[5][0], tip[5][1])) >= 0.1: continue
			# 两段桥拐着弯对接，外侧会裂开一道楔形的缝，桥头多铺半米盖住
			var lap: Vector2 = tip[0] + tip[4] * 0.6
			_plate(s, deck, [v3(tip[0] - tip[1], tip[3] - 0.03), v3(tip[0] + tip[1], tip[3] - 0.03), v3(lap + tip[1], tip[3] - 0.03), v3(lap - tip[1], tip[3] - 0.03)])
			if joints.opens(tip[0], tip[4], tip[2], me):
				_skirt(s, deck, v3(tip[0] - tip[1], tip[3]), v3(tip[0] + tip[1], tip[3]), joints.brim(tip[0] - tip[1], tip[0] + tip[1], tip[4], tip[2], me))
		s.quad(v3(a - ra, la), v3(a + ra, la), v3(b + rb, lb), v3(b - rb, lb), Vector3.DOWN, side)
		for q: Vector3 in [v3(a - ra, ya), v3(a + ra, ya), v3(b + rb, yb), v3(a - ra, ya), v3(b + rb, yb), v3(b - rb, yb)]: deck.p.append(q)
		var piers := []
		if joints.rounds.has(me):  # 环道切得碎，一小段一小段地碰运气会忽密忽稀，按走过的路匀着立
			if along + l >= 28.0:
				piers.append((28.0 - along) / 32)
				along -= 28.0
			along += l
		else:
			for q in int(l / 32 + rng.randf()): piers.append(q + 0.5)
		for q: float in piers:
			var wide := minf(w * 0.5, 7)
			for shift: float in [0.0, 5.0, -5.0, 10.0, -10.0, 15.0, -15.0]:  # 正好落在底下的路上就前后挪一挪，挪不开就不立
				var t := (q * 32 + shift) / l
				if t < 0 or t >= 1: continue
				var p := a.lerp(b, t)
				var top := lerpf(ya, yb, t) - 1.2
				if top <= 2.6 or at(p) == ROAD or not joints.foot(p, n * wide / 2, top, me): continue
				_put(p, -d.angle(), Vector3(1.8, top, wide), PLAIN, Color("9a968d"), 3, 0)
				break

# 断口处两块桥板难免差几十公分，从高的那块的边 a-b 往外收一条缓坡。feet 是坡脚（工具/桥面.gd 的 brim）
func _skirt(s: Sheet, deck: Sheet, a: Vector3, b: Vector3, feet: Array) -> void:
	if feet.is_empty(): return
	var at := []
	for i in 6: at.append(null if feet[i].is_empty() else v3(feet[i][0], [a, b][i % 2].y - feet[i][1]))
	var tris := [[a, b, at[1]], [a, at[1], at[0]]]
	if at[2] != null: tris.append([a, at[0], at[2]])
	if at[3] != null: tris.append([b, at[1], at[3]])
	if at[4] != null: tris.append([a, at[2], at[4]])
	if at[5] != null: tris.append([b, at[3], at[5]])
	_asphalt(s, deck, tris)

func _plate(s: Sheet, deck: Sheet, q: Array) -> void: _asphalt(s, deck, [[q[0], q[1], q[2]], [q[0], q[2], q[3]]])

func _asphalt(s: Sheet, deck: Sheet, tris: Array) -> void:
	var a: Vector3 = tris[0][0]
	var near := (Vector2(a.x, a.z) / 100).floor() * 100  # 着色器把离中心一千米外的当路沿，坐标要收小
	for t: Array in tris:
		var i := s.p.size()
		for q: Vector3 in t:
			s.add(q, Vector3.UP, Color(0, 0, 0), Vector2(q.x, q.z) - near, Vector2(-1, 0))  # 和路口铺面一样，只有沥青、不画线
			deck.p.append(q)
		s.tri(i, i + 1, i + 2)

func _water() -> void:
	var s := Sheet.new()
	for q in data.lakes: _fill(s, _poly(q), 0.06, Color.BLACK)
	for r in data.rivers: _ribbon(s, _dense(r.p, 90), river_width(r.n), 0.05, false, func(_p: Vector2) -> float: return 0.0, Vector2.ZERO)
	_show(city, "水", "河湖", s.mesh(_mat("水面", {noise_tex = load("res://资源/贴图/噪声.res")})))

# ───────── 沿途的村子 ─────────
func _hamlets() -> void:
	var names := PackedStringArray()
	var spots := PackedVector2Array()
	for v in data.villages:
		var o := Vector2(v[1], v[2])
		if o.distance_to(village) < 1700 or not LAND.grow(-1000).has_point(o) or height(o) > 260: continue
		names.append(v[0])
		spots.append(o - village)
		var yaw := rng.randf_range(-0.25, 0.25)
		var ux := Vector2(cos(yaw), -sin(yaw))
		var uz := Vector2(-ux.y, ux.x)
		var n := rng.randi_range(3, 6)
		var wall := pick(["a05c47", "8a5846", "9a5a48", "85807a"])
		for r in range(-n, n + 1):
			for c in range(-n, n + 1):
				if Vector2(r, c).length() > n * rng.randf_range(0.6, 1.1): continue
				var p := o + ux * (c * 34 + rng.randf_range(-6, 6)) + uz * (r * 38 + rng.randf_range(-5, 5))
				if rect.has_point(p): continue
				hamlets.get_or_add(key(p, 5000), []).append([Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(rng.randf_range(15, 25), 4.8, 7.5)), v3(p - village, height(p) - 0.15)),
					wall if rng.randf() < 0.6 else pick(TILES), Color(COTTAGE, 3.0, rng.randf(), 0.38)])
	wild.set_meta("names", names)
	wild.set_meta("spots", spots)
	print("沿途的村子 ", names.size())

# ───────── 批量实例 ─────────
func _unit(gable: bool) -> Mesh:
	var s := Shaper.new(1)
	if gable:
		s.box(-0.47, 0, -0.42, 0.47, 0.66, 0.42, LIT(0), Color.WHITE, {py = null, ny = null})
		for k: float in [-1.0, 1.0]: s.quad(Vector3(-0.5, 0.62, 0.5 * k), Vector3(0.5, 0.62, 0.5 * k), Vector3(0.5, 1, 0), Vector3(-0.5, 1, 0), Vector3(0, 0.8, 0.6 * k), LIT(0), Color.WHITE)
		for k: float in [-0.47, 0.47]:
			for p: Vector3 in [Vector3(k, 0.64, -0.42), Vector3(k, 0.64, 0.42), Vector3(k, 0.98, 0)]: s.v(p, Vector3(signf(k), 0, 0), Color.WHITE, LIT(0))
	else:
		s.box(-0.5, 0, -0.5, 0.5, 1, 0.5, LIT(0), Color.WHITE, {ny = null})
		s.box(-0.16, 1, -0.3, 0.16, 1.05, 0.3, LIT(0), Color.WHITE, {ny = null})
	return _finish(s, "楼房")

func _finish(s: Shaper, mat: String) -> Mesh:
	var m := s.mesh()
	m.surface_set_material(0, _mat(mat))
	return m

func _tree_mesh() -> Mesh:
	var s := Shaper.new(3)
	s.tube(Vector3.ZERO, Vector3(0, 3.4, 0), 0.16, 0.11, 5, LIT(0.1), Color("5a4a3a"))
	for q in [[0.0, 4.6, 0.0, 1.9, 2.1], [0.7, 5.9, 0.4, 1.4, 1.5], [-0.6, 6.3, -0.4, 1.3, 1.6]]:
		s.ell(Vector3(q[0], q[1], q[2]), Vector3(q[3], q[4], q[3]), 7, 4, LIT(0.10), Shaper.dim(Color("4d6a33"), 0.85 + q[1] * 0.03), 0.25)
	return _finish(s, "地标")

func _lamp_mesh() -> Mesh:  # 灯臂朝 -Z，也就是朝着路
	var s := Shaper.new(4)
	var c := Color("7c8286")
	s.tube(Vector3.ZERO, Vector3(0, 9, 0), 0.11, 0.07, 6, LIT(0.1), c)
	s.tube(Vector3(0, 8.9, 0), Vector3(0, 9.6, -2.2), 0.06, 0.05, 5, LIT(0.1), c)
	s.box(-0.16, 9.52, -3.0, 0.16, 9.66, -2.1, LIT(0.1), c)
	s.box(-0.24, 9.30, -3.1, 0.24, 9.52, -2.0, LAMP, Color("ffc88a"))
	return _finish(s, "地标")

func _many(top: Node3D, group: String, nm: String, mesh: Mesh, list: Array, far: float, shadow: bool) -> void:
	if list.is_empty(): return
	var rich: bool = list[0] is Array
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = rich
	mm.use_custom_data = rich
	mm.mesh = mesh
	mm.instance_count = list.size()
	var o := Vector3.ZERO
	for q in list: o += (q[0].origin if rich else q.origin) / list.size()
	o.y = 0
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for i in list.size():
		var t: Transform3D = list[i][0] if rich else list[i]
		t.origin -= o
		mm.set_instance_transform(i, t)
		if rich:
			mm.set_instance_color(i, list[i][1])
			mm.set_instance_custom_data(i, list[i][2])
		var bb := t * mesh.get_aabb()
		lo = lo.min(bb.position)
		hi = hi.max(bb.end)
	mm.custom_aabb = AABB(lo, hi - lo)
	var mi := MultiMeshInstance3D.new()
	mi.name = nm
	mi.multimesh = mm
	mi.position = o
	mi.visibility_range_end = far
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_group(top, group).add_child(mi, true)

func _flush() -> void:
	var unit := _unit(false)
	var gable := _unit(true)
	var tree := _tree_mesh()
	var lamp := _lamp_mesh()
	var boxes := {}
	var n := [0, 0, 0, 0, 0]
	for k: Vector2i in blocks:
		var b: Dictionary = blocks[k]
		_many(city, "楼", "楼%d_%d" % [k.x, k.y], unit, b.楼, 0, true)
		_many(city, "平房", "平房%d_%d" % [k.x, k.y], gable, b.平房, 6000, true)
		boxes[k] = PackedFloat32Array(b.box)
		n[0] += b.楼.size()
		n[1] += b.平房.size()
	for k: Vector2i in dots:
		_many(city, "树", "树%d_%d" % [k.x, k.y], tree, dots[k].树, 1200, true)
		_many(city, "路灯", "路灯%d_%d" % [k.x, k.y], lamp, dots[k].灯, 1900, false)
		n[2] += dots[k].树.size()
		n[3] += dots[k].灯.size()
	for k: Vector2i in hamlets:
		_many(wild, "沿途村子", "村%d_%d" % [k.x, k.y], gable, hamlets[k], 14000, false)
		n[4] += hamlets[k].size()
	city.set("boxes", boxes)
	city.set("chunk", CELL)
	print("楼 %d 平房 %d 树 %d 路灯 %d 沿途房子 %d" % n)

# ───────── 地名 ─────────
func _zones() -> void:
	var used := {}
	var list := [["枕川", rect.get_center(), rect.size]]
	for mi in city.get_node("地标").get_children(): list.append([String(mi.name), Vector2(mi.position.x, mi.position.z), Vector2(240, 240)])
	list.append(["朔原自治区政府", Vector2(8188, 339), Vector2(340, 320)])
	for q in data.stations: list.append([q[0], Vector2(q[1], q[2]), Vector2(460, 460)])
	for z in list:
		if used.has(z[0]): continue
		used[z[0]] = true
		var a := Area3D.new()
		a.name = z[0]
		a.add_to_group("地名", true)
		a.monitoring = false
		a.monitorable = false
		a.collision_layer = 0
		a.collision_mask = 0
		a.position = v3(z[1], 20)
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(z[2].x, 5000 if z[0] == "枕川" else 160, z[2].y)
		cs.shape = b
		a.add_child(cs)
		_group(city, "地名").add_child(a)
	var m := Marker3D.new()
	m.name = "进城的地方"
	var yaw := -street_angle(Vector2.ZERO)
	m.position = v3(plaza + Vector2(sin(yaw), cos(yaw)) * 40, 0.25)
	m.rotation.y = yaw
	city.add_child(m)
