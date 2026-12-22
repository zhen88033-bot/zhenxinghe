extends RefCounted
## 走路用的格子：照着碰撞盒铺，绕开挡路的东西找一条能走的路。屋里一格一拃，街上一格两米。
var grid := AStarGrid2D.new()
var cell := .1

func open(area: Rect2, size: float) -> void:
	cell = size
	var a := Vector2i((area.position / cell).floor())
	grid.region = Rect2i(a, Vector2i((area.end / cell).ceil()) - a + Vector2i.ONE)
	grid.cell_size = Vector2.ONE * cell
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()

## 正着摆的盒子
func block(r: Rect2) -> void:
	var a := Vector2i((r.position / cell).ceil())
	var b := Vector2i((r.end / cell).floor())
	if b.x < a.x or b.y < a.y: return
	grid.fill_solid_region(Rect2i(a, b - a + Vector2i.ONE).intersection(grid.region))

## 斜着摆的盒子：c 是中心，ux 是长边方向。put 收到每个盖住的格子
func each(c: Vector2, ux: Vector2, half: Vector2, put: Callable) -> void:
	var e := Vector2(absf(ux.x) * half.x + absf(ux.y) * half.y, absf(ux.y) * half.x + absf(ux.x) * half.y)
	var a := Vector2i(((c - e) / cell).ceil()).max(grid.region.position)
	var b := Vector2i(((c + e) / cell).floor()).min(grid.region.end - Vector2i.ONE)
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var d := Vector2(x, y) * cell - c
			if absf(d.dot(ux)) <= half.x and absf(ux.cross(d)) <= half.y: put.call(Vector2i(x, y))

func at(p: Vector2) -> Vector2i:
	return Vector2i((p / cell).round()).clamp(grid.region.position, grid.region.end - Vector2i.ONE)

func near(p: Vector2, rings := 14) -> Vector2:
	var c := at(p)
	for ring in rings:
		var best := Vector2i.MAX
		var far := INF
		for x in range(c.x - ring, c.x + ring + 1):
			for y in range(c.y - ring, c.y + ring + 1):
				if maxi(absi(x - c.x), absi(y - c.y)) != ring: continue
				var q := Vector2i(x, y)
				if not grid.is_in_boundsv(q) or grid.is_point_solid(q): continue
				var d := Vector2(q - c).length_squared()
				if d < far:
					far = d
					best = q
		if best != Vector2i.MAX: return Vector2(best) * cell
	return p

## 从 a 走到 b 要拐的点，不含起点；走不通是空的
func route(a: Vector2, b: Vector2) -> PackedVector2Array:
	var ids := grid.get_id_path(at(near(a)), at(near(b)))
	var r := PackedVector2Array()
	var i := 0
	while i < ids.size() - 1:
		# 隔着一段一段往前探，长路不用每次从头比到尾
		var j := i + 1
		var step := 1
		while j + step < ids.size() and _clear(ids[i], ids[j + step]):
			j += step
			step *= 2
		while step > 0:
			if j + step < ids.size() and _clear(ids[i], ids[j + step]): j += step
			step /= 2
		r.append(Vector2(ids[j]) * cell)
		i = j
	return r

# 直着走过去碰不碰东西；要过马路的地方不抄斜路
func _clear(a: Vector2i, b: Vector2i) -> bool:
	var n := maxi(absi(b.x - a.x), absi(b.y - a.y)) * 2
	var heavy := grid.get_point_weight_scale(a) > 2.0
	for i in n + 1:
		var q := Vector2i((Vector2(a).lerp(Vector2(b), float(i) / n)).round())
		if grid.is_point_solid(q) or (grid.get_point_weight_scale(q) > 2.0) != heavy: return false
	return true

## 街区的格子：楼、围墙、花坛占的走不了，马路走得了但尽量少走、横着过。
## boxes 是一串 [x, z, 半宽, 半深, 转角, 底, 顶]，roads 是 [起点, 终点, 半宽]
static func street(area: Rect2, boxes: PackedFloat32Array, roads: Array) -> RefCounted:
	var r = load("res://脚本/走格.gd").new()
	r.open(area, 1.5)
	var g: AStarGrid2D = r.grid
	for q in roads:
		var d: Vector2 = q[1] - q[0]
		if d.length() < .1: continue
		r.each((q[0] + q[1]) / 2, d.normalized(), Vector2(d.length() / 2 + q[2], q[2]), func(c: Vector2i): g.set_point_weight_scale(c, 7.0))
	for i in range(0, boxes.size(), 7):
		if boxes[i + 5] > 2.0: continue
		var ux := Vector2(cos(boxes[i + 4]), -sin(boxes[i + 4]))
		r.each(Vector2(boxes[i], boxes[i + 1]), ux, Vector2(maxf(boxes[i + 2] + .7, .8), maxf(boxes[i + 3] + .7, .8)), func(c: Vector2i): g.set_point_solid(c))
	return r
