extends Node3D
## 城里草坪上立着的草：小区、学校、街角绿地。只铺在人周围二十来米，跟着人一小块一小块地换。
## 哪里是草坪直接查地块网格最上面那一层（工具/城区规划.gd 画的），楼、马路、清出来盖别的东西的地上不长。
## 挂在市区下面，坐标都是市区坐标。田野和公园的野草是另一套，见 草甸.gd
const SIZE := 8.0
const RADIUS := 3
const COUNT := 19                       # 一块地一边几丛
const SHARE := [1.0, 1.0, 0.6, 0.35]    # 离人几块远就画几成，和 着色器/草坪.gdshader 里的 keep 对应
var travel: Travel
var city: City
var live := {}
var pending: Array[Vector2i] = []
var center := Vector2i.MAX
var _mesh: Mesh
var _sheets := []   # [网格, 位置, 范围, 三角形, 每个顶点的种类, 颜色, 索引]
var _halves := {}   # 楼的位置 -> 半宽半深。能进去的楼打开以后碰撞归零，要记着原来多大
var _roads := []
var _seen := 0
var _job: Job
# 只保留最近离开的两片视野。缓存网格和空地，不保留场景节点。
const CACHE_LIMIT := 2 * (2 * RADIUS + 1) ** 2
var _recent := {}
var _inputs := {}
var _region := Rect2()
var _shift := Vector2.ZERO
var _near_sheets := []
var _near_roads := []

## 正在铺的那一块
class Job:
	var key: Vector2i
	var i := 0
	var list := []
	var rng := RandomNumberGenerator.new()
	var sheets: Array
	var houses: Array
	var roads: Array
	var sites: Array
	var shift: Vector2

func setup(world: Travel, roads: Array) -> void:
	travel = world
	city = world.city
	_roads = roads
	_mesh = _model()
	for m: MeshInstance3D in city.get_node("地块").get_children():
		var box := m.transform * m.mesh.get_aabb()
		_sheets.append([m.mesh, m.position, Rect2(box.position.x, box.position.z, box.size.x, box.size.z)])

func _process(_dt: float) -> void:
	if not travel.in_city or travel.player.global_position.y > 60:
		if center != Vector2i.MAX: clear()
		return
	if _seen != city.cleared.size():  # 又清出一块地
		_seen = city.cleared.size()
		clear()
	var p := city.to_local(travel.player.global_position)
	var k := Vector2i(floori(p.x / SIZE), floori(p.z / SIZE))
	if k != center: _move(k)
	# 一块要算好几毫秒，摊到几帧里，免得走动时一顿一顿。刚到一个地方时多给一点
	if not _job and pending.is_empty(): return
	var budget := 4000 if pending.size() > 20 else 1500
	if Engine.max_fps == 0 or Engine.max_fps >= 165: budget = 900 if pending.size() > 20 else 450
	var until := Time.get_ticks_usec() + budget
	while Time.get_ticks_usec() < until and (_job or not pending.is_empty()):
		if not _job: _job = _start(pending.pop_back())
		if _job: _sow(until)

func clear() -> void:
	for key in live:
		if live[key]: live[key].queue_free()
	live.clear()
	_recent.clear()
	_inputs.clear()
	pending.clear()
	center = Vector2i.MAX
	_job = null

func _move(k: Vector2i) -> void:
	center = k
	pending.clear()
	if _job and _ring(_job.key) > RADIUS:
		_inputs.erase(_job.key)
		_job = null
	for key: Vector2i in live.keys():
		if _ring(key) > RADIUS:
			var tile: MultiMeshInstance3D = live[key]
			if _inputs.has(key):
				if _recent.size() >= CACHE_LIMIT: _recent.erase(_recent.keys()[0])
				_recent[key] = [_inputs[key], tile.multimesh if tile else null]
				_inputs.erase(key)
			if tile: tile.queue_free()
			live.erase(key)
		else: _thin(key)
	for x in range(-RADIUS, RADIUS + 1):
		for z in range(-RADIUS, RADIUS + 1):
			var key := k + Vector2i(x, z)
			if not live.has(key) and not (_job and _job.key == key): pending.append(key)
	pending.sort_custom(func(a, b): return (a - k).length_squared() > (b - k).length_squared())

func _ring(key: Vector2i) -> int: return maxi(absi(key.x - center.x), absi(key.y - center.y))

func _thin(key: Vector2i) -> void:
	var tile: MultiMeshInstance3D = live[key]
	if tile: tile.multimesh.visible_instance_count = ceili(tile.multimesh.instance_count * SHARE[_ring(key)])

## p 处最上面那层地面要是草坪，返回 [高度, 底色]，不是就返回空数组
func lawn(p: Vector2, sheets := _sheets) -> Array:
	var best := []
	var top := -INF
	for s in sheets:
		if not s[2].has_point(p): continue
		if s.size() == 3:  # 走到这一片才拆开
			var a: Array = s[0].surface_get_arrays(0)
			s.append_array([s[0].generate_triangle_mesh(), a[Mesh.ARRAY_TEX_UV2], a[Mesh.ARRAY_COLOR], a[Mesh.ARRAY_INDEX]])
		var hit: Dictionary = s[3].intersect_ray(Vector3(p.x - s[1].x, 50, p.y - s[1].z), Vector3.DOWN)
		if hit.is_empty() or hit.position.y + s[1].y <= top: continue
		top = hit.position.y + s[1].y
		var i: int = s[6][hit.face_index * 3]
		best = [top, s[5][i]] if roundi(s[4][i].x) == 0 else []
	return best

# 这块地附近的楼：[中心, 转角, 半宽半深]
func _houses(mid: Vector2) -> Array:
	var r := []
	var k := Vector2i(floori(mid.x / city.chunk), floori(mid.y / city.chunk))
	for x in range(k.x - 1, k.x + 2):
		for z in range(k.y - 1, k.y + 2):
			var b: PackedFloat32Array = city.boxes.get(Vector2i(x, z), PackedFloat32Array())
			for i in range(0, b.size(), 7):
				var o := Vector2(b[i], b[i + 1])
				if b[i + 5] > 0.5 or absf(o.x - mid.x) > 90 or absf(o.y - mid.y) > 90: continue
				var half := Vector2(b[i + 2], b[i + 3])
				if half.x > 0: _halves[o] = half
				else: half = _halves.get(o, Vector2(14, 14))
				if (o - mid).length() < half.length() + SIZE: r.append([o, b[i + 4], half + Vector2.ONE * 1.17])  # 楼脚有一圈散水，见 市区近景.gd
	return r

func _start(key: Vector2i) -> Job:
	var origin := Vector2(key) * SIZE
	var area := Rect2(origin, Vector2.ONE * SIZE)
	# 邻近小块共用静态候选集，不必每八米遍历全城网格。
	var at := travel.wild.position - city.position
	var shift := Vector2(at.x, at.z)
	if not _region.encloses(area) or _shift != shift:
		_region = area.grow(SIZE * 12)
		_shift = shift
		_near_sheets = _sheets.filter(func(s): return s[2].intersects(_region))
		var bounds := Rect2(_region.position - shift, _region.size)
		_near_roads = _roads.filter(func(q): return q.bounds.intersects(bounds))
	var sheets := _near_sheets.filter(func(s): return s[2].intersects(area))
	if sheets.is_empty():
		live[key] = null
		return null
	var job := Job.new()
	job.key = key
	job.sheets = sheets
	job.rng.seed = hash(key)
	job.houses = _houses(area.get_center())
	job.shift = shift
	# 清地由 clear() 统一失效。楼的碰撞和道路坐标另行核对。
	_inputs[key] = [job.houses, job.shift]
	if _recent.has(key):
		var saved: Array = _recent[key]
		_recent.erase(key)
		if saved[0] == _inputs[key]:
			live[key] = _attach(key, saved[1]) if saved[1] else null
			_thin(key)
			return null
	var road_area := Rect2(origin - job.shift, area.size)
	job.roads = _near_roads.filter(func(q): return q.bounds.intersects(road_area))
	job.sites = city.cleared.filter(func(q): return Vector2(q[0].origin.x, q[0].origin.z).distance_to(origin) < q[1].length() + 20)
	return job

# 一丛一丛地试，到点就停，下一帧接着来
func _sow(until: int) -> void:
	var job := _job
	var origin := Vector2(job.key) * SIZE
	var first := job.i
	while job.i < COUNT * COUNT:
		if job.i > first and job.i % 16 == 0 and Time.get_ticks_usec() >= until: return
		var p := origin + Vector2(job.i % COUNT + job.rng.randf(), job.i / COUNT + job.rng.randf()) * SIZE / COUNT
		var yaw := job.rng.randf() * TAU
		var tall := job.rng.randf_range(0.75, 1.3)
		job.i += 1
		var ground := _spot(job, p)
		if ground.is_empty(): continue
		job.list.append([Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(1, tall, 1)), Vector3(p.x - origin.x, ground[0] - 0.004, p.y - origin.y)), ground[1]])
	live[job.key] = _plant(job)
	_thin(job.key)
	_job = null

func _spot(job: Job, p: Vector2) -> Array:
	for h in job.houses:
		var q: Vector2 = (p - h[0]).rotated(h[1]).abs()
		if q.x < h[2].x and q.y < h[2].y: return []
	for q in job.sites: if city.in_site(q, Vector3(p.x, 0, p.y)): return []
	var ground := lawn(p, job.sheets)
	if ground.is_empty(): return []
	for q in job.roads: if not q.hit(p - job.shift).is_empty(): return []
	return ground

func _plant(job: Job) -> MultiMeshInstance3D:
	var list := job.list
	if list.is_empty(): return null
	# 打乱次序，远了只画前几成也还是匀的
	for i in range(list.size() - 1, 0, -1):
		var j := job.rng.randi_range(0, i)
		var t = list[i]
		list[i] = list[j]
		list[j] = t
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _mesh
	mm.instance_count = list.size()
	for i in list.size():
		var c: Color = list[i][1]
		c.a = float(i) / list.size()
		mm.set_instance_transform(i, list[i][0])
		mm.set_instance_custom_data(i, c)
	return _attach(job.key, mm)

func _attach(key: Vector2i, mm: MultiMesh) -> MultiMeshInstance3D:
	var tile := MultiMeshInstance3D.new()
	tile.multimesh = mm
	tile.position = Vector3(key.x * SIZE, 0, key.y * SIZE)
	tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tile)
	return tile

# 一丛草，约半米见方。高矮、倒向都不一样，三成的叶子弯一下
func _model() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for i in 54:
		var foot := Vector3(rng.randf_range(-0.29, 0.29), 0, rng.randf_range(-0.29, 0.29))
		var d := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
		var side := d.cross(Vector3.UP) * rng.randf_range(0.0024, 0.0044)
		var h := rng.randf_range(0.045, 0.115)
		var lean := d * h * rng.randf_range(0.15, 0.95)
		var id := rng.randf()
		var tip := foot + lean + Vector3.UP * h
		if i % 3 == 0:
			var mid := foot + lean * 0.35 + Vector3.UP * h * 0.66
			for q in [[foot - side, 0.0, -1], [foot + side, 0.0, 1], [mid + side * 0.8, 0.6, 1], [foot - side, 0.0, -1], [mid + side * 0.8, 0.6, 1], [mid - side * 0.8, 0.6, -1], [mid - side * 0.8, 0.6, -1], [mid + side * 0.8, 0.6, 1], [tip, 1.0, 0]]: _put(st, q, side, id)
		else:
			for q in [[foot - side, 0.0, -1], [foot + side, 0.0, 1], [tip, 1.0, 0]]: _put(st, q, side, id)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://着色器/草坪.gdshader")
	st.set_material(mat)
	return st.commit()

func _put(st: SurfaceTool, q: Array, side: Vector3, id: float) -> void:
	st.set_uv(Vector2(q[1], id))
	st.set_uv2(Vector2(side.x, side.z) * q[2])
	st.set_normal(Vector3.UP)
	st.add_vertex(q[0])
