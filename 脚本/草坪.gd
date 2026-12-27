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
const MAX_JOBS := 2
var _jobs := {}  # 小块 -> 只读地形的采样任务，完成后由主线程挂到场景
# 只保留最近离开的两片视野。缓存网格和空地，不保留场景节点。
const CACHE_LIMIT := 2 * (2 * RADIUS + 1) ** 2
var _recent := {}
var _inputs := {}
var _region := Rect2()
var _shift := Vector2.ZERO
var _near_sheets := []
var _near_roads := []

## 每个任务只写自己的随机数和结果，不碰场景树。
class Job:
	var key: Vector2i
	var task: int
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
	# 和草甸收集道路时使用同一个坐标差。浮动原点同时移动两边，再相减会带进毫米级误差。
	var at := travel.wild.position - city.position
	_shift = Vector2(at.x, at.z)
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
	if _jobs.is_empty() and pending.is_empty(): return
	var until := Time.get_ticks_usec() + 900
	for key in _jobs.keys():
		var job: Job = _jobs[key]
		if not WorkerThreadPool.is_task_completed(job.task): continue
		WorkerThreadPool.wait_for_task_completion(job.task)
		_jobs.erase(key)
		if _ring(key) > RADIUS:  # 高速移动时，刚算完的地可能已经在身后
			_inputs.erase(key)
			continue
		live[key] = _plant(job)
		_thin(key)
	# 优先做脚下的地。折返命中缓存的也限时，免得一帧装回整片。
	while _jobs.size() < MAX_JOBS and not pending.is_empty() and Time.get_ticks_usec() < until:
		var job := _start(pending.pop_back())
		if job:
			job.task = WorkerThreadPool.add_task(_sow.bind(job), false, "草坪采样")
			_jobs[job.key] = job

func _exit_tree() -> void:
	_finish_jobs()

func _finish_jobs() -> void:
	for job: Job in _jobs.values(): WorkerThreadPool.wait_for_task_completion(job.task)
	_jobs.clear()

func clear() -> void:
	_finish_jobs()
	for key in live:
		if live[key]: live[key].queue_free()
	live.clear()
	_recent.clear()
	_inputs.clear()
	pending.clear()
	center = Vector2i.MAX

func _move(k: Vector2i) -> void:
	center = k
	pending.clear()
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
			if not live.has(key) and not _jobs.has(key): pending.append(key)
	pending.sort_custom(func(a, b): return (a - k).length_squared() > (b - k).length_squared())

func _ring(key: Vector2i) -> int: return maxi(absi(key.x - center.x), absi(key.y - center.y))

func _thin(key: Vector2i) -> void:
	var tile: MultiMeshInstance3D = live[key]
	if tile: tile.multimesh.visible_instance_count = ceili(tile.multimesh.instance_count * SHARE[_ring(key)])

## 主线程第一次走到这里时拆开网格。分给线程池的任务只读三角形。
static func _prepare(s: Array) -> void:
	if s.size() > 3: return
	var a: Array = s[0].surface_get_arrays(0)
	s.append_array([s[0].generate_triangle_mesh(), a[Mesh.ARRAY_TEX_UV2], a[Mesh.ARRAY_COLOR], a[Mesh.ARRAY_INDEX]])

## p 处最上面那层地面要是草坪，返回 [高度, 底色]，不是就返回空数组
func lawn(p: Vector2) -> Array:
	for s in _sheets:
		if s[2].has_point(p): _prepare(s)
	return _lawn(p, _sheets)

static func _lawn(p: Vector2, sheets: Array) -> Array:
	var best := []
	var top := -INF
	for s in sheets:
		if not s[2].has_point(p): continue
		var hit: Dictionary = s[3].intersect_ray(Vector3(p.x - s[1].x, 50, p.y - s[1].z), Vector3.DOWN)
		if hit.is_empty() or hit.position.y + s[1].y <= top: continue
		top = hit.position.y + s[1].y
		var i: int = s[6][hit.face_index * 3]
		best = [top, s[5][i]] if roundi(s[4][i].x) == 0 else []
	return best

# 这块地附近的楼：[中心, 转角, 半宽半深]
func _houses(mid: Vector2) -> Array:
	var r := []
	for entry: Array in city.nearby_boxes(mid, 90):
		var b: PackedFloat32Array = city.boxes[entry[0]]
		var i: int = entry[1]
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
	if not _region.encloses(area):
		_region = area.grow(SIZE * 12)
		_near_sheets = _sheets.filter(func(s): return s[2].intersects(_region))
		var bounds := Rect2(_region.position - _shift, _region.size)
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
	job.shift = _shift
	# 清地由 clear() 统一失效，楼的碰撞在复用前再核对。
	_inputs[key] = job.houses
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
	for s in job.sheets: _prepare(s)
	for road in job.roads: road.prepare()
	return job

static func _sow(job: Job) -> void:
	var origin := Vector2(job.key) * SIZE
	for i in COUNT * COUNT:
		var p := origin + Vector2(i % COUNT + job.rng.randf(), i / COUNT + job.rng.randf()) * SIZE / COUNT
		var yaw := job.rng.randf() * TAU
		var tall := job.rng.randf_range(0.75, 1.3)
		var ground := _spot(job, p)
		if ground.is_empty(): continue
		job.list.append([Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(1, tall, 1)), Vector3(p.x - origin.x, ground[0] - 0.004, p.y - origin.y)), ground[1]])
	var list := job.list
	# 打乱次序，远了只画前几成也还是匀的
	for i in range(list.size() - 1, 0, -1):
		var j := job.rng.randi_range(0, i)
		var t = list[i]
		list[i] = list[j]
		list[j] = t

static func _spot(job: Job, p: Vector2) -> Array:
	for h in job.houses:
		var q: Vector2 = (p - h[0]).rotated(h[1]).abs()
		if q.x < h[2].x and q.y < h[2].y: return []
	for q in job.sites: if City.in_site(q, Vector3(p.x, 0, p.y)): return []
	var ground := _lawn(p, job.sheets)
	if ground.is_empty(): return []
	for q in job.roads: if not q.hit(p - job.shift).is_empty(): return []
	return ground

func _plant(job: Job) -> MultiMeshInstance3D:
	var list := job.list
	if list.is_empty(): return null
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
