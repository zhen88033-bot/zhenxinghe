extends RefCounted
## 在外头走路时找路：从 a 到 b 绕开楼、墙、树和停着的车。身边的东西照真的碰撞查，远处碰撞还没加载的只照楼的位置查。
## 一次算不完就分几帧算：start() 以后每帧叫 work()，返回真就是算完了。走不通时 path 只到离得最近的地方，short 是真。坐标用市区里的。
const BODY := .3
const MOST := 32000          ## 最多翻多少格，再多就算走不通

var city: City
var player: Player
var path := PackedVector3Array()
var done := true
var short := false
var _cell := .5
var _origin := Vector2.ZERO
var _goal := Vector2i.ZERO
var _stop := Vector2.ZERO
var _cost := {}
var _from := {}
var _shut := {}
var _solid := {}
var _queue := {}             # 估价取整 -> 那一档里的格子
var _low := 0
var _high := 0
var _query := PhysicsShapeQueryParameters3D.new()

func _init(town: City, who: Player) -> void:
	city = town
	player = who
	var body := CapsuleShape3D.new()
	body.radius = BODY
	body.height = 1.25
	_query.shape = body
	_query.collision_mask = 1
	_query.exclude = [who.get_rid()]

## 人站在 p 这儿，碰不碰着东西
func fits(p: Vector3) -> bool:
	_query.transform = Transform3D(Basis.IDENTITY, city.to_global(p + Vector3.UP * 1.05))
	return player.get_world_3d().direct_space_state.intersect_shape(_query, 1).is_empty()

func start(a: Vector3, b: Vector3) -> void:
	path = PackedVector3Array()
	done = false
	short = false
	_cell = .5 if a.distance_to(b) < 80 else 1.0
	_origin = Vector2(a.x, a.z)
	_stop = Vector2(b.x, b.z)
	for d in [_cost, _from, _shut, _solid, _queue]: d.clear()
	_goal = _open_near(Vector2i(((_stop - _origin) / _cell).round()))
	_low = 0
	_high = 0
	_cost[Vector2i.ZERO] = 0.0
	_push(Vector2i.ZERO, _guess(Vector2i.ZERO))

func work(msec := 3.0) -> bool:
	if done: return true
	var until := Time.get_ticks_usec() + int(msec * 1000)
	while Time.get_ticks_usec() < until:
		var c := _pop()
		if c == Vector2i.MAX or _shut.size() > MOST:
			var best := Vector2i.ZERO
			for q: Vector2i in _shut:
				if (q - _goal).length_squared() < (best - _goal).length_squared(): best = q
			short = true
			_trace(best)
			done = true
			return true
		if _shut.has(c): continue
		_shut[c] = true
		if c == _goal:
			_trace(_goal)
			done = true
			return true
		for x in range(-1, 2):
			for z in range(-1, 2):
				var n := c + Vector2i(x, z)
				if n == c or _shut.has(n) or blocked(n): continue
				if x and z and (blocked(c + Vector2i(x, 0)) or blocked(c + Vector2i(0, z))): continue
				var g: float = _cost[c] + (1.4142 if x and z else 1.0)
				if g >= _cost.get(n, INF): continue
				_cost[n] = g
				_from[n] = c
				_push(n, g + _guess(n))
	return false

func _guess(c: Vector2i) -> float:
	var d := (c - _goal).abs()
	return (maxi(d.x, d.y) + .4142 * mini(d.x, d.y)) * 1.15

func _push(c: Vector2i, f: float) -> void:
	var k := int(f * 2)
	if not _queue.has(k): _queue[k] = []
	_queue[k].append(c)
	_low = mini(_low, k)
	_high = maxi(_high, k)

func _pop() -> Vector2i:
	while _low <= _high:
		var list: Array = _queue.get(_low, [])
		if list.size(): return list.pop_back()
		_low += 1
	return Vector2i.MAX

func _at(c: Vector2i) -> Vector2: return _origin + Vector2(c) * _cell

func blocked(c: Vector2i) -> bool:
	if c == Vector2i.ZERO: return false
	if _solid.has(c): return _solid[c]
	var p := _at(c)
	var here := city.to_local(player.global_position)
	var r: bool
	if Vector2(here.x, here.z).distance_to(p) < 105: r = not fits(Vector3(p.x, 0, p.y))
	else: r = _in_building(p)
	_solid[c] = r
	return r

func _in_building(p: Vector2) -> bool:
	var k := Vector2i((p / City.CELL).floor())
	for x in range(k.x - 1, k.x + 2):
		for z in range(k.y - 1, k.y + 2):
			var c := Vector2i(x, z)
			city._sort(Vector2i((Vector2(c) * City.CELL / city.chunk).floor()))
			for q in city._grid.get(c, []):
				var b: PackedFloat32Array = city.boxes[q[0]]
				var i: int = q[1]
				if b[i + 2] <= 0 or b[i + 5] > 2: continue
				var d := Vector2(p.x - b[i], p.y - b[i + 1]).rotated(b[i + 4])
				if absf(d.x) < b[i + 2] + .5 and absf(d.y) < b[i + 3] + .5: return true
	return false

func _open_near(c: Vector2i) -> Vector2i:
	for ring in 9:
		for x in range(-ring, ring + 1):
			for z in range(-ring, ring + 1):
				if maxi(absi(x), absi(z)) == ring and not blocked(c + Vector2i(x, z)): return c + Vector2i(x, z)
	return c

func _straight(a: Vector2i, b: Vector2i) -> bool:
	var n := maxi(absi(b.x - a.x), absi(b.y - a.y)) * 2
	for i in range(1, n):
		var p := Vector2(a).lerp(Vector2(b), float(i) / n)
		if blocked(Vector2i(p.floor())) or blocked(Vector2i(p.ceil())) or blocked(Vector2i(p.round())): return false
	return true

func _trace(end: Vector2i) -> void:
	var cells: Array[Vector2i] = [end]
	while _from.has(cells[-1]): cells.append(_from[cells[-1]])
	cells.reverse()
	var i := 0
	while i < cells.size() - 1:
		var j := mini(cells.size() - 1, i + 60)
		while j > i + 1 and not _straight(cells[i], cells[j]): j -= 1
		var p := _at(cells[j])
		path.append(Vector3(p.x, 0, p.y))
		i = j
	if path.is_empty() and not short: path.append(Vector3(_stop.x, 0, _stop.y))
