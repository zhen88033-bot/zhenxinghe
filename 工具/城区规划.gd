extends RefCounted
## 市区怎么摆楼：马路围出街块 → 街块切成地块 → 给地块定用途 → 沿街盖门脸，里头盖小区。由 工具/市区.gd 调用。
## - 临街楼的前墙离路沿一律 FRONT 米（4.4 米步道加一条门前铺装），一栋挨一栋排满，一楼是门脸房，楼上住人。
## - 小区有围墙、大门、中心花园、楼间路和停车位；前后门连着马路或小街，穿得过去。
## - 学校、医院、商场、公园按服务半径撒：已有的（星河小学、附属医院、万达广场……）先占上名额，附近不再重复。
## 坐标都是市区里的米。转角 yaw 的楼：长边朝 ux，uz 是楼背后那一面，-uz 朝街（近景的店名挂在这一面）。
const FRONT := 6.5
const LANE := 4.5            # 地块之间小街的半宽
const CELL := 60.0
const RASTER := 12.0
enum {LAWN, PAVER, ASPHALT, TRACK, PARKING, PLAZA, TURF, SOIL}   # 与 着色器/地块.gdshader 一致
const TINT := {LAWN:"667052", PAVER:"a79f92", ASPHALT:"55565a", TRACK:"a8513c", PARKING:"66676a", PLAZA:"b7aea0", TURF:"4c8040", SOIL:"7d7365"}
## 已经盖好、不能动的地方：[中心, 半宽半深, 转角]。CAMPUS 是一整块地，地块要绕开它切；SPOT 只是不能压着
const CAMPUS := [
	[Vector2(3158,-1496), Rect2(-67,-66,16,196), .285], [Vector2(3158,-1496), Rect2(-52,-60,113,109), .285],
	[Vector2(3406,-1214), Rect2(-9,-18,47,36), .2783], [Vector2(2466,-782), Rect2(-48,-304,98,324), .308],
	[Vector2(1802,1325), Rect2(1,-18,322,249), .31], [Vector2(1802,1325), Rect2(120,228,200,54), .31],
	[Vector2(-1090,248), Rect2(-62,-46,124,105), .25],
	[Vector2(-71,170), Rect2(-127,-113,213,226), .36],
	[Vector2(-1290,2524), Rect2(-225,-52,450,104), .16],
	[Vector2(-168,-1041), Rect2(-119,-165,238,330), -.055], [Vector2(-163,-1120), Rect2(-298,-62,596,124), -.055],
	[Vector2(8237,-3178), Rect2(-185,-165,370,330), .26], [Vector2(8288,-2990), Rect2(-154,-96,308,192), .26], [Vector2(8197,-3326), Rect2(-274,-112,548,224), .26],
	[Vector2(213,-127), Rect2(-18,-15,36,46), 0.0], [Vector2(8188,339), Rect2(-142,-20,284,192), .26]]
const SPOT := [[Vector2(4723.1,-4399.3), Vector2(20,17), .059], [Vector2(-1249,-15), Vector2(8,8), 0.0], [Vector2(-143,936), Vector2(24,24), 0.0],
	[Vector2(5600,-1629), Vector2(7,7), 0.0], [Vector2(8134,-2308), Vector2(9,9), 0.0], [Vector2(8238,-2330), Vector2(9,9), 0.0], [Vector2(152,476), Vector2(7,7), 0.0], [Vector2(110,675), Vector2(7,7), 0.0], [Vector2(8156,-2231), Vector2(130,74), .26]]
const METRO := "res://工具/数据/地铁口.json"
## 已有的配套，占上名额
const EXIST := [["小学",3158,-1496],["中学",2466,-930],["中学",1960,1430],["幼儿园",3424,-1214],["医院",-1090,248],["商场",-71,170],["商场",60,560],["商场",5620,-1560],["公园",-229,1360],["公园",0,1700],["公园",-71,170],["大学",1378,7000]]
const REACH := {"小学":850.0, "中学":1500.0, "医院":2100.0, "商场":1250.0, "公园":950.0, "菜市场":620.0, "幼儿园":520.0, "卫生站":900.0}

var g                        # 工具/市区.gd
var solids := {}             # 小格 -> [[中心, ux, 半长, 半宽], …]，路、楼、小区路、留地都在里面
var roads := []              # [a, b, 半宽, 等级, 离地]
var road_cells := {}
var buffers := {}            # 200 米一格 -> 路两边退到建筑线的多边形
var block := PackedInt32Array()
var bw := 0
var bh := 0
var parcels := []
var places := []
var sheets := {}
var fences := {}
var taken := {}              # 配套 -> [位置, …]
var names := {}
var lanes := []
var rings := []
var block_lanes := {}
var _n := 0
var doors := {}              # 大门口，行道树别挡着

func run(owner) -> void:
	g = owner
	for q in EXIST: taken.get_or_add(q[0], []).append(Vector2(q[1], q[2]))
	var t := Time.get_ticks_msec()
	for step in [_learn_roads, _reserve, _blocks, _assign, _build, _square_side, _hospital_yard, _walks]:
		step.call()
		print("  ", step.get_method(), " ", Time.get_ticks_msec() - t)
	var n := {}
	for p in parcels: n[p.kind] = n.get(p.kind, 0) + 1
	print("地块 ", parcels.size(), " ", n)

# ───────── 几何 ─────────
static func axes(yaw: float) -> Array: return [Vector2(cos(yaw), -sin(yaw)), Vector2(sin(yaw), cos(yaw))]
static func rect_poly(c: Vector2, ux: Vector2, hx: float, hz: float) -> PackedVector2Array:
	var uz := Vector2(-ux.y, ux.x)
	return PackedVector2Array([c - ux * hx - uz * hz, c + ux * hx - uz * hz, c + ux * hx + uz * hz, c - ux * hx + uz * hz])

static func area_of(p: PackedVector2Array) -> float:
	var s := 0.0
	for i in p.size(): s += p[i].cross(p[(i + 1) % p.size()])
	return absf(s) / 2

func _cells(c: Vector2, ux: Vector2, hx: float, hz: float) -> Rect2i:
	var e := Vector2(absf(ux.x) * hx + absf(ux.y) * hz, absf(ux.y) * hx + absf(ux.x) * hz)
	var lo := Vector2i(((c - e) / CELL).floor())
	return Rect2i(lo, Vector2i(((c + e) / CELL).floor()) - lo + Vector2i.ONE)

func occupy(c: Vector2, ux: Vector2, hx: float, hz: float) -> void:
	var r := _cells(c, ux, hx, hz)
	var item := [c, ux, hx, hz]
	for x in range(r.position.x, r.end.x):
		for y in range(r.position.y, r.end.y): solids.get_or_add(Vector2i(x, y), []).append(item)

func hit(c: Vector2, ux: Vector2, hx: float, hz: float) -> bool:
	var r := _cells(c, ux, hx, hz)
	for x in range(r.position.x, r.end.x):
		for y in range(r.position.y, r.end.y):
			for q in solids.get(Vector2i(x, y), []):
				var d: Vector2 = q[0] - c
				var v: Vector2 = q[1]
				var co := absf(ux.dot(v))
				var si := absf(ux.cross(v))
				if absf(d.dot(ux)) >= hx + q[2] * co + q[3] * si: continue
				if absf(ux.cross(d)) >= hz + q[2] * si + q[3] * co: continue
				if absf(d.dot(v)) >= q[2] + hx * co + hz * si: continue
				if absf(v.cross(d)) >= q[3] + hx * si + hz * co: continue
				return true
	return false

## 湖、河、铁路、公园、古迹占着的地
func wet(c: Vector2, ux: Vector2, hx: float, hz: float) -> bool:
	var uz := Vector2(-ux.y, ux.x)
	var nx := maxi(1, ceili(hx / 5))
	var nz := maxi(1, ceili(hz / 5))
	for j in range(-nz, nz + 1):
		for i in range(-nx, nx + 1):
			if g.masked(c + ux * (hx * i / nx) + uz * (hz * j / nz)): return true
	return false

func vacant(c: Vector2, ux: Vector2, hx: float, hz: float) -> bool: return not hit(c, ux, hx, hz) and not wet(c, ux, hx, hz)

static func holds(poly: PackedVector2Array, c: Vector2, ux: Vector2, hx: float, hz: float) -> bool:
	var uz := Vector2(-ux.y, ux.x)
	for q in [Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(-1, 1), Vector2(-1, 0)]:
		if not Geometry2D.is_point_in_polygon(c + ux * hx * q.x + uz * hz * q.y, poly): return false
	return true

## 最近的路：[离路沿多远, 第几段]
func near_road(p: Vector2) -> Array:
	var best := 1e9
	var id := -1
	for i in road_cells.get(Vector2i((p / 120).floor()), []):
		var r: Array = roads[i]
		var d: float = p.distance_to(Geometry2D.get_closest_point_to_segment(p, r[0], r[1])) - r[2]
		if d < best:
			best = d
			id = i
	return [best, id]

# ───────── 马路、留地 ─────────
func _learn_roads() -> void:
	for r in g.data.roads:
		var pts := PackedVector2Array()
		var high := false
		for i in r.p.size():
			var p := Vector2(r.p[i][0], r.p[i][1])
			if pts.is_empty() or pts[-1].distance_to(p) > 0.05: pts.append(p)
			if r.p[i][2] > 0.5: high = true
			if i == 0: continue
			var a := Vector2(r.p[i - 1][0], r.p[i - 1][1])
			var l := a.distance_to(p)
			if l < 0.05: continue
			var up: float = maxf(r.p[i - 1][2], r.p[i][2])
			var id := roads.size()
			roads.append([a, p, r.w / 2.0, int(r.c), up])
			var lo := Vector2i(((a.min(p) - Vector2.ONE * 60) / 120).floor())
			var hi := Vector2i(((a.max(p) + Vector2.ONE * 60) / 120).floor())
			for x in range(lo.x, hi.x + 1):
				for y in range(lo.y, hi.y + 1): road_cells.get_or_add(Vector2i(x, y), []).append(id)
			var n := ceili(l / 60)
			for k in n: occupy(a.lerp(p, (k + 0.5) / n), (p - a) / l, l / n / 2 + 0.3 + (r.w / 2 + 5 if k == 0 or k == n - 1 else 0.0), r.w / 2 + (FRONT - 0.4 if up < 0.5 else 4.0))
		if pts.size() < 2: continue
		# 一小截一小截地往外推出建筑线，切地块时只拿附近的
		var i := 0
		while i < pts.size() - 1:
			var j := i + 1
			var l := pts[i].distance_to(pts[j])
			while j < pts.size() - 1 and l < 260:
				j += 1
				l += pts[j - 1].distance_to(pts[j])
			var part := pts.slice(maxi(0, i - 1), mini(pts.size(), j + 2))
			for poly in Geometry2D.offset_polyline(part, r.w / 2 + FRONT, Geometry2D.JOIN_MITER, Geometry2D.END_BUTT):
				if not Geometry2D.is_polygon_clockwise(poly): _buffer(poly)
			i = j

func _buffer(poly: PackedVector2Array) -> void:
	var bb: Rect2 = g._bounds(poly)
	_n += 1
	var item := [poly, bb, _n]
	var lo := Vector2i((bb.position / 200).floor())
	var hi := Vector2i((bb.end / 200).floor())
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1): buffers.get_or_add(Vector2i(x, y), []).append(item)

func _reserve() -> void:
	for q in CAMPUS:
		var ax := axes(q[2])
		var r: Rect2 = q[1]
		var m := r.get_center()
		var c: Vector2 = q[0] + ax[0] * m.x + ax[1] * m.y
		occupy(c, ax[0], r.size.x / 2, r.size.y / 2)
		_buffer(rect_poly(c, ax[0], r.size.x / 2 + 2, r.size.y / 2 + 2))
	for q in SPOT: occupy(q[0], axes(q[2])[0], q[1].x, q[1].y)
	for q in JSON.parse_string(FileAccess.get_file_as_string(METRO)): occupy(Vector2(q[0], q[1]), Vector2.RIGHT, 5.5, 7.5)
	var plots: Dictionary = load("res://脚本/街区数据.gd").PLOTS
	for id in plots:
		var p := PackedVector2Array(plots[id])
		g._stamp_poly(plots[id].map(func(v: Vector2) -> Array: return [v.x, v.y]), g.BUILT)
		if id in [691550111, 971980269, 971980270, 971983765, 971992229, 971992230, 972266661, 761169400, 761169401]:
			for w in Geometry2D.offset_polygon(p, 9): _buffer(w)
	var uni: Node = load("res://场景/内大南校区.scn").instantiate()
	var ax := axes(.3005)
	for poly in uni.get_meta("plots"):
		var w := PackedVector2Array()
		for v in poly: w.append(Vector2(1378.22, 6611.39) + ax[0] * v.x + ax[1] * v.y)
		for big in Geometry2D.offset_polygon(w, 9):
			_buffer(big)
			g._stamp_poly(Array(big).map(func(v: Vector2) -> Array: return [v.x, v.y]), g.BUILT)
	uni.free()
	for r in g.data.rivers:
		var line := PackedVector2Array()
		for v in r.p: line.append(Vector2(v[0], v[1]))
		for w in Geometry2D.offset_polyline(line, g.river_width(r.n) / 2 + 16): if not Geometry2D.is_polygon_clockwise(w): _buffer(w)
	for q in g.data.lakes + g.data.parks:
		for w in Geometry2D.offset_polygon(g._poly(q), 7): if not Geometry2D.is_polygon_clockwise(w): _buffer(w)
	for r in g.data.rail:
		var line := PackedVector2Array()
		for v in r: line.append(Vector2(v[0], v[1]))
		for w in Geometry2D.offset_polyline(line, 15): if not Geometry2D.is_polygon_clockwise(w): _buffer(w)

# ───────── 街块 ─────────
func _blocks() -> void:
	bw = int(g.rect.size.x / RASTER)
	bh = int(g.rect.size.y / RASTER)
	block.resize(bw * bh)
	block.fill(-1)
	for y in bh:
		for x in bw:
			var p: Vector2 = g.rect.position + Vector2(x + 0.5, y + 0.5) * RASTER
			if g.built(p) > 0.24 and not g.masked(p): block[y * bw + x] = 0
	for r in roads:
		var a: Vector2 = r[0]
		var l := a.distance_to(r[1])
		var n := maxi(1, ceili(l / 8))
		var hw: float = r[2] + 5
		var k := ceili(hw / RASTER)
		for i in n + 1:
			var q: Vector2 = (a.lerp(r[1], float(i) / n) - g.rect.position) / RASTER
			for y in range(int(q.y) - k, int(q.y) + k + 1):
				for x in range(int(q.x) - k, int(q.x) + k + 1):
					if x < 0 or y < 0 or x >= bw or y >= bh: continue
					if (Vector2(x + 0.5, y + 0.5) - q).length() * RASTER < hw: block[y * bw + x] = -1
	var id := 0
	for start in block.size():
		if block[start] != 0: continue
		id += 1
		var list := PackedInt32Array([start])
		block[start] = id
		var at := 0
		while at < list.size():
			var c := list[at]
			at += 1
			var x := c % bw
			if x > 0 and block[c - 1] == 0:
				block[c - 1] = id
				list.append(c - 1)
			if x < bw - 1 and block[c + 1] == 0:
				block[c + 1] = id
				list.append(c + 1)
			if c >= bw and block[c - bw] == 0:
				block[c - bw] = id
				list.append(c - bw)
			if c < bw * (bh - 1) and block[c + bw] == 0:
				block[c + bw] = id
				list.append(c + bw)
		if list.size() < 14: continue
		_divide(id, list)

func _where(c: int) -> Vector2: return g.rect.position + Vector2(c % bw + 0.5, c / bw + 0.5) * RASTER

func _divide(id: int, list: PackedInt32Array) -> void:
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for c in list:
		var p := _where(c)
		lo = lo.min(p)
		hi = hi.max(p)
	if maxf(hi.x - lo.x, hi.y - lo.y) < 1700:
		_grid(id, list, Rect2())
		return
	var tiles := {}
	for c in list: tiles.get_or_add(Vector2i((_where(c) / 1100).floor()), PackedInt32Array()).append(c)
	for k in tiles:
		if tiles[k].size() < 14: continue
		var t := Rect2(Vector2(k) * 1100, Vector2.ONE * 1100)
		_grid(id, tiles[k], t)
		lanes.append([id, Vector2(t.end.x, t.position.y), t.end, t])   # 大片之间也留一条小街
		lanes.append([id, Vector2(t.position.x, t.end.y), t.end, t])

# 跟着围住它的马路定方向，切成两百米见方的地块，中间留小街
func _grid(id: int, list: PackedInt32Array, tile: Rect2) -> void:
	var v := Vector2.ZERO
	for i in range(0, list.size(), maxi(1, list.size() / 400)):
		var p := _where(list[i])
		var q := near_road(p)
		if q[1] >= 0 and q[0] < 45: v += Vector2.from_angle((roads[q[1]][1] - roads[q[1]][0]).angle() * 4)
	var yaw: float = -v.angle() / 4 if v.length() > 2 else -g.street_angle(_where(list[0]))
	var ax := axes(yaw)
	var ux: Vector2 = ax[0]
	var uz: Vector2 = ax[1]
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for c in list:
		var p := _where(c)
		var q := Vector2(p.dot(ux), p.dot(uz))
		lo = lo.min(q)
		hi = hi.max(q)
	lo -= Vector2.ONE * 6
	hi += Vector2.ONE * 6
	var nx := maxi(1, roundi((hi.x - lo.x) / 215))
	var nz := maxi(1, roundi((hi.y - lo.y) / 185))
	var step := (hi - lo) / Vector2(nx, nz)
	for j in nz:
		for i in nx:
			var a := lo + step * Vector2(i, j) + Vector2(-20.0 if i == 0 else LANE, -20.0 if j == 0 else LANE)
			var b := lo + step * Vector2(i + 1, j + 1) - Vector2(-20.0 if i == nx - 1 else LANE, -20.0 if j == nz - 1 else LANE)
			var m := (a + b) / 2
			var poly := rect_poly(ux * m.x + uz * m.y, ux, (b.x - a.x) / 2, (b.y - a.y) / 2)
			if tile.has_area():
				var t := tile.grow(-LANE)
				var r := Geometry2D.intersect_polygons(poly, PackedVector2Array([t.position, Vector2(t.end.x, t.position.y), t.end, Vector2(t.position.x, t.end.y)]))
				if r.is_empty(): continue
				poly = r[0]
			for piece in _clip(poly): _parcel(id, piece, yaw)
	# 小街：从一条马路通到另一条
	for i in range(1, nx): lanes.append([id, ux * (lo.x + step.x * i) + uz * (lo.y - 12), ux * (lo.x + step.x * i) + uz * (hi.y + 12), tile])
	for j in range(1, nz): lanes.append([id, ux * (lo.x - 12) + uz * (lo.y + step.y * j), ux * (hi.x + 12) + uz * (lo.y + step.y * j), tile])

func _clip(poly: PackedVector2Array) -> Array:
	var pieces := [poly]
	var bb: Rect2 = g._bounds(poly)
	var seen := {}
	for x in range(floori(bb.position.x / 200), floori(bb.end.x / 200) + 1):
		for y in range(floori(bb.position.y / 200), floori(bb.end.y / 200) + 1):
			for q in buffers.get(Vector2i(x, y), []):
				var key: int = q[2]
				if seen.has(key) or not bb.intersects(q[1]): continue
				seen[key] = true
				var next := []
				for p in pieces:
					var got := Geometry2D.clip_polygons(p, q[0])
					if got.any(func(w: PackedVector2Array) -> bool: return Geometry2D.is_polygon_clockwise(w) != Geometry2D.is_polygon_clockwise(poly)):
						next.append(p)  # 挖出个洞：里头那块另外躲着走
						continue
					for w in got: if area_of(w) > 500: next.append(w)
				pieces = next
	return pieces

static func _simple(p: PackedVector2Array, eps: float) -> PackedVector2Array:
	var r := p.duplicate()
	var again := true
	while again and r.size() > 3:
		again = false
		for i in r.size():
			var a := r[posmod(i - 1, r.size())]
			var b := r[(i + 1) % r.size()]
			if r[i].distance_to(Geometry2D.get_closest_point_to_segment(r[i], a, b)) < eps:
				r.remove_at(i)
				again = true
				break
	return r

func _parcel(id: int, raw: PackedVector2Array, yaw: float) -> void:
	var poly := _simple(raw, 0.8)
	var t := Geometry2D.triangulate_polygon(poly)
	if t.is_empty(): return
	var big := 0.0
	var inner := Vector2.ZERO
	var c := Vector2.ZERO
	var total := 0.0
	for i in range(0, t.size(), 3):
		var m := (poly[t[i]] + poly[t[i + 1]] + poly[t[i + 2]]) / 3
		var s := absf((poly[t[i + 1]] - poly[t[i]]).cross(poly[t[i + 2]] - poly[t[i]])) / 2
		c += m * s
		total += s
		if s > big:
			big = s
			inner = m
	c /= maxf(total, 0.01)
	if not Geometry2D.is_point_in_polygon(c, poly): c = inner
	var q: Vector2i = Vector2i(((inner - g.rect.position) / RASTER).floor())
	if q.x < 0 or q.y < 0 or q.x >= bw or q.y >= bh or block[q.y * bw + q.x] != id: return
	var p := {poly = poly, area = total, c = c, yaw = yaw, fronts = [], sides = [], kind = "", name = "", b = g.built(c), corner = 0, id = id}
	var ways := []
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var l := a.distance_to(b)
		if l < 5: continue
		var out := (b - a).orthogonal() / l
		if Geometry2D.is_point_in_polygon((a + b) / 2 + out * 0.5, poly): out = -out
		var r := near_road((a + b) / 2)
		var e := {a = a, b = b, out = out, l = l, c = 9, up = 0.0}
		if r[1] >= 0 and absf(r[0] - FRONT) < 1.5:
			e.c = roads[r[1]][3]
			e.up = roads[r[1]][4]
			p.fronts.append(e)
			if l > 40: ways.append(out.angle())
		else: p.sides.append(e)
	for i in ways.size():
		for j in i: if absf(angle_difference(ways[i], ways[j])) > 0.8: p.corner += 1
	parcels.append(p)

# ───────── 定用途 ─────────
func _far(kind: String, p: Vector2, k := 1.0) -> bool:
	return taken.get(kind, []).all(func(q: Vector2) -> bool: return q.distance_to(p) > REACH[kind] * k)

func _best(p: Dictionary) -> int:
	var r := 9
	for e in p.fronts: if e.l > 35 and e.up < 0.5: r = mini(r, e.c)
	return r

func _name(kinds: Array, tails: Array) -> String:
	for i in 60:
		var n: String = kinds[g.rng.randi() % kinds.size()] + tails[g.rng.randi() % tails.size()]
		if not names.has(n) or i == 59:
			names[n] = true
			return n
	return ""

const HEADS := ["锦绣","祥和","桃李","丁香","青松","富康","团结","兴安","长乐","落雁","水岸","阳光","云杉","牧歌","牧云","塞上","银河","春晖","和悦","静安","碧泉","曦城","和风","晴岚","银桥","沧海","滨河","文华","育才","建设","光明","永泰","福地","瑞景","东篱","南湖","北苑","西岭","芳草","苍穹","星月","海棠","白桦","沙枣","胡杨","马兰","百灵","雁南","鹿鸣","鸿雁"]
func _assign() -> void:
	var order := range(parcels.size())
	for i in range(order.size() - 1, 0, -1):
		var j: int = g.rng.randi_range(0, i)
		var t: int = order[i]
		order[i] = order[j]
		order[j] = t
	# 商场占大路口，医院靠主路，学校挨着小街，都要地够大；先挑这些
	for kind in ["商场", "医院", "中学", "小学", "公园"]:
		for i in order:
			var p: Dictionary = parcels[i]
			if p.kind or p.b < 0.42 or not _far(kind, p.c): continue
			var road := _best(p)
			var ok := false
			match kind:
				"商场": ok = p.area > 15000 and road == 2 and p.corner > 0 or p.area > 20000 and road in [2, 3] and p.corner > 0 and _far(kind, p.c, 1.4)
				"医院": ok = p.area > 16000 and road in [2, 3]
				"中学": ok = p.area > 26000 and road in [3, 4, 9]
				"小学": ok = p.area > 15000 and p.area < 46000 and road in [3, 4, 9]
				"公园": ok = p.area > 2500 and p.area < 34000
			if not ok: continue
			p.kind = kind
			taken.get_or_add(kind, []).append(p.c)
			p.name = {"商场":_name.bind(HEADS, ["商城","购物中心","广场","里"]), "医院":_name.bind(HEADS, ["医院"]), "中学":_name.bind(HEADS, ["中学"]),
				"小学":_name.bind(HEADS, ["小学"]), "公园":_name.bind(HEADS, ["公园","游园"])}[kind].call()
	for p in parcels:
		if p.kind: continue
		var o: Vector2 = p.c
		var old := 1.0 - smoothstep(900, 1500, o.distance_to(Vector2(-900, 2100)))            # 旧城：大召一带
		var center := 1.0 - smoothstep(700, 1500, o.distance_to(Vector2(150, 600)))           # 中山路
		var east := 1.0 - smoothstep(1800, 3400, o.distance_to(Vector2(7300, -1200)))         # 如意、东站
		var inner := 1.0 - smoothstep(0.8, 1.15, (o / Vector2(4600, 3900)).length())          # 二环里
		var f: float = g.rng.randf()
		if p.area < 5200: p.kind = "门脸" if p.fronts.size() else "空地"
		elif p.b < 0.34: p.kind = "厂房" if f < 0.45 else "平房"
		elif old > 0 and f < 0.75 * old: p.kind = "平房"
		elif f < 0.05 + 0.30 * center + 0.26 * east and _best(p) <= 3: p.kind = "写字楼"
		elif f > 0.95 and inner < 0.4: p.kind = "厂房"
		else: p.kind = "板楼" if g.rng.randf() < 0.62 * inner + 0.16 else "高层"
		if p.kind == "板楼": p.name = _name(HEADS, ["小区","家属院","新村","里","东区","西区"])
		elif p.kind == "高层": p.name = _name(HEADS, ["花园","苑","府","华庭","家园","名都","湾"])
		elif p.kind == "写字楼": p.name = _name(HEADS, ["大厦","中心","国际"])
		elif p.kind == "厂房": p.name = _name(HEADS, ["物流园","工业园","建材厂"])
		elif p.kind == "平房": p.name = _name(HEADS, ["巷","胡同"])

# ───────── 地面 ─────────
func _paint(poly: PackedVector2Array, y: float, kind: int, o := Vector2.ZERO, ux := Vector2.RIGHT, tint := "") -> void:
	if poly.size() < 3: return
	var ix := Geometry2D.triangulate_polygon(poly)
	if ix.is_empty(): return
	var k: Vector2i = g.key(poly[0], g.BIG)
	if not sheets.has(k): sheets[k] = g.Sheet.new()
	var s = sheets[k]
	var from: int = s.p.size()
	var uz := Vector2(-ux.y, ux.x)
	for p in poly: s.add(g.v3(p, y), Vector3.UP, Color(tint if tint else TINT[kind]), Vector2((p - o).dot(ux), (p - o).dot(uz)), Vector2(kind, 0))
	for i in range(0, ix.size(), 3): s.tri(from + ix[i], from + ix[i + 1], from + ix[i + 2])

func _strip(a: Vector2, b: Vector2, hw: float, y: float, kind: int) -> void:
	if a.distance_to(b) < 0.5: return
	var ux := (b - a).normalized()
	_paint(rect_poly((a + b) / 2, ux, a.distance_to(b) / 2, hw), y, kind, a, ux)

# 路两边的步道底色和小街。走近了 脚本/街道设施.gd 会再铺上带盲道的步道
func _walks() -> void:
	for r in roads:
		if r[3] < 1 or r[4] > 0.5 or g.built(r[0]) < 0.24: continue
		var a: Vector2 = r[0]
		var b: Vector2 = r[1]
		var n := (b - a).normalized().orthogonal()
		for side: float in [-1.0, 1.0]: _strip(a + n * side * (r[2] + FRONT / 2 - 0.2), b + n * side * (r[2] + FRONT / 2 - 0.2), FRONT / 2 + 0.2, 0.012, PAVER)
	for q in lanes:
		var id: int = q[0]
		var a: Vector2 = q[1]
		var b: Vector2 = q[2]
		var l := a.distance_to(b)
		var d := (b - a) / l
		var from := -1.0
		var at := 0.0
		while at <= l + 4:
			var p := a + d * at
			var r := near_road(p)
			var ok: bool = at <= l and r[0] > -0.6 and (not q[3].has_area() or q[3].grow(6).has_point(p)) and not g.masked(p) and not _sited(p) and _in_block(p, id, r[0])
			if ok and from < 0: from = at
			if not ok and from >= 0:
				if at - from > 30:
					var u := a + d * from
					var v := a + d * (at - 4)
					_strip(u, v, 3.2, 0.03, ASPHALT)
					for side: float in [-1.0, 1.0]:
						_strip(u + d.orthogonal() * side * 3.85, v + d.orthogonal() * side * 3.85, 0.65, 0.026, PAVER)
						var t := 12.0
						while t < at - from - 14:
							var tree := u + d * t + d.orthogonal() * side * 3.9
							if near_road(tree)[0] > 6: g._dot(tree, "树", g.rng.randf() * TAU, g.rng.randf_range(0.6, 0.9))
							t += 22
					var t := 20.0
					while t < at - from - 14:
						g._dot(u + d * t + d.orthogonal() * 3.7, "灯", -d.angle(), 0.62)
						t += 38
				from = -1.0
			at += 4

func _in_block(p: Vector2, id: int, edge: float) -> bool:
	if edge < 20: return true
	var q: Vector2i = Vector2i(((p - g.rect.position) / RASTER).floor())
	if q.x < 0 or q.y < 0 or q.x >= bw or q.y >= bh: return false
	return block[q.y * bw + q.x] == id

func _sited(p: Vector2) -> bool:
	for q in CAMPUS:
		var d: Vector2 = p - q[0]
		var ax := axes(q[2])
		if q[1].grow(2).has_point(Vector2(d.dot(ax[0]), d.dot(ax[1]))): return true
	return false

# ───────── 盖楼 ─────────
func _raise(c: Vector2, yaw: float, size: Vector3, kind: int, color: Color, fh: float, lit: float, gap := 1.0) -> bool:
	var ux: Vector2 = axes(yaw)[0]
	if not vacant(c, ux, size.x / 2 + gap, size.z / 2 + gap): return false
	occupy(c, ux, size.x / 2, size.z / 2)
	g._stamp(c, ux, size.x / 2, size.z / 2, g.BUILT)
	g._put(c, yaw, size, kind, color, fh, lit)
	return true

## 沿着一条临街的边一栋挨一栋地盖。style：底商（楼上住人）、裙楼（高层小区的两层门脸）、写字楼
func _line_shops(p: Dictionary, e: Dictionary, style: String, wall: Color) -> void:
	if e.c < 1 or e.up > 0.5 or e.l < 13: return
	var d: Vector2 = (e.b - e.a) / e.l
	var back: Vector2 = -e.out
	var yaw := atan2(back.x, back.y)
	var level := absf(d.x) > 0.7       # 东西向的街，楼上的窗朝南，盖住宅合适
	var t := 0.4
	while t < e.l - 11:
		var deep: float = 13.0 if style != "写字楼" else g.rng.randf_range(24, 32)
		var want: float = g.rng.randf_range(30, 50) if style != "写字楼" else g.rng.randf_range(36, 58)
		var done := false
		for k: float in [1.0, 0.72, 0.5, 0.34]:
			var w := minf(want * k, e.l - t - 0.4)
			if w < 10.5: break
			if e.l - t - w < 11: w = minf(e.l - t - 0.4, w + 11)
			var c: Vector2 = e.a + d * (t + w / 2) + back * (deep / 2 + 0.02)
			if not vacant(c, d, w / 2 - 0.05, deep / 2): continue
			_shop_block(c, d, yaw, w, deep, style, level, wall)
			t += w + (0.0 if g.rng.randf() < 0.55 else 1.2)
			done = true
			break
		if not done: t += 3.0

func _shop_block(c: Vector2, d: Vector2, yaw: float, w: float, deep: float, style: String, level: bool, wall: Color) -> void:
	occupy(c, d, w / 2, deep / 2)
	g._stamp(c, d, w / 2 - 1, deep / 2 - 1, g.BUILT)
	var luck: float = g.rng.randf()
	if style == "写字楼":
		var base: float = g.rng.randi_range(3, 5) * 4.5
		g._put(c, yaw, Vector3(w, base, deep), g.SHOP, g.pick(g.GLASS if luck < 0.4 else g.WALLS), 4.5, 0.5)
		if luck < 0.72 and w > 32: g._put(c, yaw, Vector3(minf(w - 6, 36), int(g.rng.randf_range(12, 30)) * 3.7, minf(deep - 3, 26)), g.TOWER, g.pick(g.GLASS), 3.7, 0.3, base)
		return
	var tone: Color = wall if luck < 0.7 else g.pick(g.WALLS)
	if style == "裙楼" or not level and luck < 0.5 or w < 18:
		g._put(c, yaw, Vector3(w, 3.6 * (2 if style == "裙楼" or luck < 0.6 else 3), deep), g.SHOP, tone, 3.6, 0.35)
		return
	g._put(c, yaw, Vector3(w, 3.9, deep), g.SHOP, tone, 3.9, 0.35)
	g._put(c, yaw, Vector3(w, g.rng.randi_range(4, 5) * 2.9, 12), g.HOME, tone, 2.9, 0.48, 3.9)

# 从 c 朝 d 走，走到地块边上：[点, 那条边]
func _reach(p: Dictionary, c: Vector2, d: Vector2) -> Array:
	var best := 1e9
	var r := []
	for e in p.fronts + p.sides:
		var h = Geometry2D.segment_intersects_segment(c, c + d * 600, e.a, e.b)
		if h != null and c.distance_to(h) < best:
			best = c.distance_to(h)
			r = [h, e]
	return r

## 新华广场西侧：新华里楼上的住宅、独栋商场的楼体。一楼能进的店由 脚本/商业街.gd 放在底下
func _square_side() -> void:
	var o := Vector2(-71, 170)
	var ax := axes(.36)
	var yaw := atan2(-ax[0].x, -ax[0].y)
	var c: Vector2 = o - ax[0] * 91 - ax[1] * 14
	g._put(c, yaw, Vector3(101, 5 * 2.9, 12), g.HOME, Color("c9b79a"), 2.9, 0.48, 4.42)
	c = o - ax[0] * 110 + ax[1] * 75
	g._put(c, yaw, Vector3(56, 5 * 5.2, 27), g.MALL, Color("cdb9a4"), 5.2, 0.6)
	places.append({k = "商场", n = "星华商场", x = c.x, z = c.y, yaw = .36, poly = PackedVector2Array(), quiet = true})

## 附属医院门前：大门、停车场，两边是药房果篮这些门脸
func _hospital_yard() -> void:
	var o := Vector2(-1090, 248)
	var ax := axes(.25)
	var front: float = 15.0 + near_road(o + ax[1] * 15)[0] - FRONT
	var q := rect_poly(o + ax[1] * (front - 44) / 2, ax[0], 60, (front + 44) / 2)
	_paint(q, 0.016, PAVER, o, ax[0])
	var gate := [o + ax[1] * front, {out = ax[1]}]
	var keep: Dictionary = solids
	solids = {}   # 这块地是给医院留的，只跟自己家的东西比
	for s: float in [-1.0, 1.0]:
		for w: float in [42.0, 34.0, 26.0]:
			var c: Vector2 = o + ax[0] * s * (15 + w / 2) + ax[1] * (front - 6.5)
			if near_road(c + ax[0] * s * w / 2 + ax[1] * 6.5)[0] < 5 or near_road(c + ax[0] * s * w / 2 - ax[1] * 6.5)[0] < 5: continue
			_shop_block(c, ax[0], atan2(-ax[1].x, -ax[1].y), w, 13, "裙楼", true, Color("d8d4c8"))
			break
	occupy(o + ax[1] * 2, ax[0], 27, 18)
	occupy(gate[0], ax[0], 9, 40)
	var park := PackedFloat32Array()
	for s: float in [-1.0, 1.0]:
		for j in 5:
			var c: Vector2 = o + ax[0] * s * 44 + ax[1] * (-30 + j * 12)
			if near_road(c + ax[0] * s * 6.75)[0] < 6: continue
			_paint(rect_poly(c, ax[0], 6.75, 2.6), 0.03, PARKING, c - ax[0] * 6.75, ax[0])
			occupy(c, ax[0], 6.75, 2.6)
			park.append_array([c.x, c.y])
	_ring(q, 1)
	_green({poly = q}, 260.0)
	solids = keep
	_place("医院", "附属医院", {c = o, yaw = .25, poly = q}, gate, {park = park})
	for w in EXIST: if w[0] in ["小学", "中学", "幼儿园", "公园"] and not (w[0] == "公园" and w[1] == -71): places.append({k = w[0], n = {3158:"星河小学", 2466:"星河中学", 1960:"星河高级中学", 3424:"星河幼儿园"}.get(w[1], "月城公园"), x = float(w[1]), z = float(w[2]), yaw = 0.0, poly = PackedVector2Array(), quiet = true})

func _place(kind: String, nm: String, p: Dictionary, gate: Array, extra := {}) -> void:
	var q := {k = kind, n = nm, x = p.c.x, z = p.c.y, yaw = p.yaw, poly = p.poly}
	if gate.size():
		q.gx = gate[0].x
		q.gz = gate[0].y
		q.gyaw = atan2(gate[1].out.x, gate[1].out.y)   # 大门的 +Z 朝外
		doors.get_or_add(Vector2i((gate[0] / 40).floor()), []).append(gate[0])
		if not kind in ["菜市场", "卫生站", "商场"]:  # 门洞顺着围墙占住，斜着开的门也不会被墙封掉一角
			occupy(gate[0], gate[1].out.orthogonal(), {"小学":6.2, "中学":6.2, "医院":8.8, "厂房":5.0}.get(kind, 4.4), 6.0)
	if extra.has("bx"): occupy(Vector2(extra.bx, extra.bz), axes(extra.byaw)[0], 4.4, 4.0)
	q.merge(extra)
	places.append(q)

func at_door(p: Vector2) -> bool:
	var k := Vector2i((p / 40).floor())
	for x in range(-1, 2):
		for y in range(-1, 2):
			for q: Vector2 in doors.get(k + Vector2i(x, y), []): if q.distance_to(p) < 8: return true
	return false

# 挑大门：四个方向里，优先不太大的马路，其次小街
func _gate(p: Dictionary, c: Vector2, ax: Array) -> Array:
	var best := []
	var score := 1e9
	for d: Vector2 in [ax[1], -ax[1], ax[0], -ax[0]]:
		var r := _reach(p, c, d)
		if r.is_empty() or absf(r[1].out.dot(d)) < 0.9 or r[1].l < 22: continue
		if minf(r[0].distance_to(r[1].a), r[0].distance_to(r[1].b)) < 10: continue
		if r[1].up > 0.5 or r[1].c < 2: continue
		var s: float = {2:2.5, 3:1.0, 4:0.0, 9:4.0}[r[1].c] + (0.0 if absf(d.dot(ax[1])) > 0.5 else 0.6)
		if hit(r[0] - d * 5, d, 4.5, 4.0): s += 30
		if r[1].c == 9 and not _by_lane(p.id, r[0]): s += 12   # 门外没有路，实在没别的地方才开在这儿
		if hit(r[0] + d * 3, d, 2.6, 3.0) and r[1].c == 9: s += 30
		if s < score:
			score = s
			best = [r[0], r[1], d]
	return best if score < 25 else []

func _by_lane(id: int, p: Vector2) -> bool:
	for q in block_lanes.get(id, []):
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p, q[1], q[2])) < 9: return true
	return false

func _build() -> void:
	for q in lanes: block_lanes.get_or_add(q[0], []).append(q)
	# 路口大的先盖，街角归它
	for p in parcels:
		match p.kind:
			"板楼", "高层": _estate(p)
			"平房": _hutong(p)
			"商场": _mall(p)
			"写字楼": _offices(p)
			"小学", "中学": _school(p)
			"医院": _hospital(p)
			"公园", "空地": _park(p)
			"门脸": _pocket(p)
			"厂房": _factory(p)
	for q in rings: _ring(q[0], q[1])  # 楼和大门都落定了再砌围墙，免得堵了隔壁的门

func _estate(p: Dictionary) -> void:
	var ax := axes(p.yaw)
	var ux: Vector2 = ax[0]
	var uz: Vector2 = ax[1]
	var slab: bool = p.kind == "板楼"
	var wall: Color = g.pick(g.WALLS if slab else g.NEW_WALLS)
	_paint(p.poly, 0.016, LAWN, p.c, ux)
	var gate := _gate(p, p.c, ax)
	var hub: Vector2 = p.c
	# 中心花园和十字主路
	var gx := 20.0 if p.area > 15000 else 11.0
	var gz := 15.0 if p.area > 15000 else 9.0
	var open_hub := vacant(hub, ux, gx, gz)
	var arms := []
	for d: Vector2 in [uz, -uz, ux, -ux]:
		var r := _reach(p, hub, d)
		if r.is_empty(): continue
		var open: bool = gate.size() > 0 and gate[2] == d or gate.size() > 0 and gate[2] == -d and r[1].up < 0.5 and r[1].c != 1 and r[1].c != 0 and not hit(r[0] - d * 5, d, 4.5, 3.0) and absf(r[1].out.dot(d)) > 0.9
		var end: Vector2 = r[0] if open else r[0] - d * 24
		if (end - hub).dot(d) < 8: continue
		arms.append([d, end, open, r[1]])
	arms = arms.filter(func(q: Array) -> bool: return not hit((hub + q[1]) / 2, q[0], hub.distance_to(q[1]) / 2 - 0.5, 2.6))  # 先一起查完再占，免得十字路自己挡自己
	if gate.size() and not arms.any(func(q: Array) -> bool: return q[2] and q[0] == gate[2]): gate = []
	for q in arms:
		var m: Vector2 = (hub + q[1]) / 2
		var l: float = hub.distance_to(q[1])
		occupy(m, q[0], l / 2, 3.4 if not q[2] else 4.2)
		_strip(hub, q[1] + (q[0] * 1.0 if q[2] else Vector2.ZERO), 3.0, 0.034, ASPHALT)
	if open_hub:
		_paint(rect_poly(hub, ux, gx, gz), 0.042, PLAZA, hub, ux)
	occupy(hub, ux, gx + 1, gz + 1)
	# 配套：幼儿园、菜市场、卫生站挨着大门，跟别的小区隔着服务半径
	var extra := {hx = gx, hz = gz}
	for q in arms: if q[2] and gate.size() and q[0] != gate[2]:
		extra.bx = q[1].x
		extra.bz = q[1].y
		extra.byaw = atan2(q[3].out.x, q[3].out.y)
	if p.area > 14000 and gate.size() and _far("幼儿园", p.c):
		for s: float in [-1.0, 1.0]:
			var c: Vector2 = hub + gate[2].orthogonal() * s * (gx + 24)
			var yaw := atan2(uz.x, uz.y)
			if holds(p.poly, c, ux, 21, 17) and vacant(c, ux, 20, 16):
				taken.get_or_add("幼儿园", []).append(p.c)
				_paint(rect_poly(c, ux, 19, 15), 0.044, TRACK, c, ux, ["c9744f","4f8f8a","c7a04a"][g.rng.randi() % 3])
				_raise(c - uz * 8, yaw, Vector3(32, 3 * 3.6, 12), g.OFFICE, g.pick(["e2b04a","d9795a","7fb0a5"]), 3.6, 0.1, 0.0)
				occupy(c, ux, 20, 16)
				_ring(rect_poly(c, ux, 19.5, 15.5), 2, c + uz * 15.5, 3)
				_place("幼儿园", _name(HEADS, ["幼儿园"]), {c = c, yaw = p.yaw, poly = rect_poly(c, ux, 19.5, 15.5)}, [c + uz * 15.5, {out = uz}])
				break
	for e in p.fronts: _line_shops(p, e, "底商" if slab else "裙楼", wall)
	# 菜市场、卫生站开在离大门最近的门脸里，挂牌子就行
	for k in ["菜市场", "卫生站"]:
		if gate.size() and gate[1].c < 9 and _far(k, p.c):
			taken.get_or_add(k, []).append(p.c)
			var side: Vector2 = (gate[1].b - gate[1].a).normalized() * (13.0 if k == "菜市场" else -13.0)
			_place(k, p.name.left(2) + ("便民菜市场" if k == "菜市场" else "社区卫生站"), {c = gate[0] + side, yaw = p.yaw, poly = PackedVector2Array()}, [gate[0] + side, gate[1]])
	# 一排排楼，楼北边是路和停车位
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for v in p.poly:
		var q := Vector2((v - hub).dot(ux), (v - hub).dot(uz))
		lo = lo.min(q)
		hi = hi.max(q)
	var fl: int = (6 if g.rng.randf() < 0.7 else g.rng.randi_range(4, 7)) if slab else (g.rng.randi_range(17, 33) if g.rng.randf() < 0.7 else g.rng.randi_range(9, 12))
	var pitch := 31.0 if slab else 45.0
	var park := PackedFloat32Array()
	var wide: float = g.rng.randf_range(28, 40)
	for r in range(floori(lo.y / pitch) - 1, ceili(hi.y / pitch) + 1):
		var v := (r + 0.5) * pitch
		var u := lo.x + 4
		var first := INF
		var last := -INF
		while u < hi.x - 12:
			var w: float = g.rng.randf_range(36, 52) if slab else wide
			var ok := false
			for k: float in [1.0, 0.75, 0.55] if slab else [1.0]:
				var ww := w * k
				var c := hub + ux * (u + ww / 2) + uz * v
				if not holds(p.poly, c, ux, ww / 2 + 4, 10): continue
				if _raise(c, atan2(uz.x, uz.y), Vector3(ww, (fl - (g.rng.randi_range(0, 2) if not slab else 0)) * (2.9 if slab else 2.95), 12.0 if slab else 14.5), g.HOME, g.pick(g.WALLS) if slab and g.rng.randf() < 0.08 else wall, 2.9 if slab else 2.95, 0.48 if slab else 0.42, 3.0):
					first = minf(first, u)
					last = maxf(last, u + ww)
					u += ww + (7.0 if slab else g.rng.randf_range(16, 24))
					ok = true
					break
			if not ok: u += 4
		if last - first < 20: continue
		# 楼门口的路接到主路上
		var half := 6.0 if slab else 7.25
		var a := hub + ux * minf(first, 0) + uz * (v - half - 5)
		var b := hub + ux * maxf(last, 0) + uz * (v - half - 5)
		_strip(a, b, 2.0, 0.03, ASPHALT)
		occupy((a + b) / 2, ux, a.distance_to(b) / 2, 2.0)
		var bay := first
		while bay < last - 13:
			var c := hub + ux * (bay + 6.75) + uz * (v - half - 9.7)
			if holds(p.poly, c, ux, 7, 3) and vacant(c, ux, 6.7, 2.5):
				_paint(rect_poly(c, ux, 6.75, 2.6), 0.038, PARKING, c - ux * 6.75, ux)
				occupy(c, ux, 6.75, 2.6)
				park.append_array([c.x, c.y])
			bay += 17
	extra.park = park
	rings.append([p.poly, 1])
	_green(p, 420.0)
	_place(p.kind, p.name, p, gate, extra)

## 沿地块一圈砌围墙，有楼挡着的、有路穿过的地方空开
func _ring(poly: PackedVector2Array, style: int, door := Vector2.INF, half := 0.0) -> void:
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var l := a.distance_to(b)
		if l < 1.5: continue
		var d := (b - a) / l
		var into := d.orthogonal()
		if not Geometry2D.is_point_in_polygon((a + b) / 2 + into * 0.4, poly): into = -into
		var n := ceili(l / 2.0)
		var from := -1
		for k in n + 1:
			var ok := false
			if k < n:
				var c := a + d * ((k + 0.5) * l / n) + into * 0.3
				ok = c.distance_to(door) > half if half > 0.0 else not hit(c, d, l / n / 2 - 0.05, 0.15)
				ok = ok and not g.masked(c) and near_road(c)[0] > 5
			if ok and from < 0: from = k
			if from >= 0 and (not ok or k - from >= 20):
				var u := a + d * (from * l / n) + into * 0.3
				var v := a + d * (k * l / n) + into * 0.3
				_fence(u, v, style)
				from = k if ok else -1

func _fence(a: Vector2, b: Vector2, style: int) -> void:
	var l := a.distance_to(b)
	if l < 0.8: return
	var c := (a + b) / 2
	var yaw := -(b - a).angle()
	var h: float = [2.3, 2.1, 1.7, 2.4][style]
	fences.get_or_add(g.key(c, g.CELL), []).append([Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(l, h, 0.24)), g.v3(c)),
		Color(["9a8f82", "b7a58c", "e0c890", "a9acad"][style]), Color(style, g.rng.randf(), 0, 0)])
	var q: Dictionary = g.blocks.get_or_add(g.key(c, g.CELL), {楼 = [], 平房 = [], box = []})
	q.box.append_array([c.x, c.y, l / 2, 0.12, yaw, 0.0, h])

func _green(p: Dictionary, per: float) -> void:
	var bb: Rect2 = g._bounds(p.poly)
	for i in int(bb.get_area() / per):
		var q := bb.position + Vector2(g.rng.randf(), g.rng.randf()) * bb.size
		if Geometry2D.is_point_in_polygon(q, p.poly) and not hit(q, Vector2.RIGHT, 1.7, 1.7) and not g.masked(q): g._dot(q, "树", g.rng.randf() * TAU, g.rng.randf_range(0.6, 1.1))

func _hutong(p: Dictionary) -> void:
	var ax := axes(p.yaw)
	_paint(p.poly, 0.016, SOIL, p.c, ax[0])
	for e in p.fronts: _line_shops(p, e, "底商" if p.b > 0.4 else "裙楼", g.pick(g.WALLS))
	for r in range(-9, 10):
		for c in range(-7, 8):
			if g.rng.randf() > (0.86 if p.b > 0.34 else 0.6): continue
			var q: Vector2 = p.c + ax[0] * (c * 21.0 + g.rng.randf_range(-1, 1)) + ax[1] * (r * 15.0)
			var w: float = g.rng.randf_range(13, 19)
			if not holds(p.poly, q, ax[0], w / 2 + 1, 5): continue
			_raise(q, atan2(ax[1].x, ax[1].y), Vector3(w, g.rng.randf_range(4.4, 5.4) * (1.6 if g.rng.randf() < 0.1 else 1.0), 7.5), g.COTTAGE, g.pick(g.TILES), 3.0, 0.5, 0.5)
	_green(p, 900.0)
	_place("平房", p.name, p, [])

# 临街的那条边里最长的
func _main(p: Dictionary) -> Dictionary:
	var best := {}
	var score := -1.0
	for e in p.fronts:
		if e.up > 0.5 or not e.c in [2, 3, 4]: continue
		var s: float = e.l * {2:1.5, 3:1.2, 4:1.0}[e.c]
		if s > score:
			score = s
			best = e
	if best.is_empty():
		for e in p.sides:
			if e.l > score:
				score = e.l
				best = e
	return best

# 离 e 边 back 米、沿边挪 shift 的位置
func _off(e: Dictionary, shift: float, back: float) -> Vector2: return (e.a + e.b) / 2 + (e.b - e.a) / e.l * shift - e.out * back

func _mall(p: Dictionary) -> void:
	var e := _main(p)
	var d: Vector2 = (e.b - e.a) / e.l
	var yaw := atan2(-e.out.x, -e.out.y)
	_paint(p.poly, 0.016, PLAZA, p.c, d)
	# 独栋的多层商场，门前留一块广场
	var done := false
	for k: float in [1.0, 0.85, 0.7, 0.55, 0.42]:
		var w := minf(e.l - 16, 118) * k
		var deep: float = 66.0 * maxf(k, 0.6)
		for shift: float in [0.0, -15.0, 15.0]:
			var c := _off(e, shift, 17 + deep / 2)
			if not holds(p.poly, c, d, w / 2 + 2, deep / 2 + 2): continue
			var fl: int = g.rng.randi_range(4, 6)
			if not _raise(c, yaw, Vector3(w, fl * 5.2, deep), g.MALL, g.pick(["c9b9a0", "b7bcc0", "d8d2c6", "a98f78"]), 5.2, 0.6, 1.0): continue
			occupy(_off(e, shift, 8.5), d, w / 2, 8.5)
			_place("商场", p.name, p, [_off(e, shift, 17), e], {w = w, h = fl * 5.2})
			done = true
			break
		if done: break
	if not done: p.kind = "写字楼"
	for q in p.fronts: _line_shops(p, q, "写字楼" if g.rng.randf() < 0.6 else "裙楼", g.pick(g.WALLS))
	_lot(p, 26)
	_green(p, 700.0)

func _offices(p: Dictionary) -> void:
	var ax := axes(p.yaw)
	_paint(p.poly, 0.016, PLAZA, p.c, ax[0])
	for e in p.fronts: _line_shops(p, e, "写字楼", g.pick(g.WALLS))
	for j in [-1, 0, 1]:
		for i in [-1, 0, 1]:
			var c: Vector2 = p.c + ax[0] * i * 66 + ax[1] * j * 60
			var w: float = g.rng.randf_range(34, 46)
			if g.rng.randf() < 0.45 or not holds(p.poly, c, ax[0], w / 2 + 8, 24): continue
			if _raise(c, atan2(ax[1].x, ax[1].y), Vector3(w, 13.5, 32), g.SHOP, g.pick(g.WALLS), 4.5, 0.4, 7.0):
				g._put(c, atan2(ax[1].x, ax[1].y), Vector3(minf(w - 5, 34), int(g.rng.randf_range(14, 30)) * 3.7, 26), g.TOWER, g.pick(g.GLASS), 3.7, 0.3, 13.5)
	_lot(p, 12)
	_green(p, 600.0)
	_place("写字楼", p.name, p, [])

# 空着的地方划停车位
func _lot(p: Dictionary, most: int) -> void:
	var ax := axes(p.yaw)
	var park := PackedFloat32Array()
	for j in range(-7, 8):
		for i in range(-7, 8):
			if park.size() >= most * 2: break
			var c: Vector2 = p.c + ax[0] * i * 16 + ax[1] * j * 13
			if not holds(p.poly, c, ax[0], 8, 6) or not vacant(c, ax[0], 7.5, 5.5): continue
			_paint(rect_poly(c, ax[0], 6.75, 2.6), 0.03, PARKING, c - ax[0] * 6.75, ax[0])
			occupy(c, ax[0], 6.75, 2.6)
			park.append_array([c.x, c.y])
	p.park = park
	if park.size(): places.append({k = "车场", n = "", x = p.c.x, z = p.c.y, yaw = p.yaw, poly = PackedVector2Array(), park = park})

func _oval(c: Vector2, ux: Vector2, hx: float, r: float) -> PackedVector2Array:
	var uz := Vector2(-ux.y, ux.x)
	var w := PackedVector2Array()
	for i in 13: w.append(c + ux * (hx - r + sin(i * PI / 12) * r) - uz * cos(i * PI / 12) * r)
	for i in 13: w.append(c - ux * (hx - r + sin(i * PI / 12) * r) + uz * cos(i * PI / 12) * r)
	return w

func _school(p: Dictionary) -> void:
	var ax := axes(p.yaw)
	var ux: Vector2 = ax[0]
	var uz: Vector2 = ax[1]
	_paint(p.poly, 0.016, PAVER, p.c, ux)
	var gate := _gate(p, p.c, ax)
	if gate.size():
		occupy(gate[0] - gate[2] * 9, gate[2], 9, 6)
		_strip(gate[0] + gate[2], p.c, 4.0, 0.034, PLAZA)
	# 操场先占地方，教学楼围着它
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for v in p.poly:
		var q := Vector2((v - p.c).dot(ux), (v - p.c).dot(uz))
		lo = lo.min(q)
		hi = hi.max(q)
	var field := Vector2.INF
	for size: Vector2 in [Vector2(52, 30), Vector2(44, 26), Vector2(35, 21), Vector2(25, 16)]:
		var best := -1.0
		for i in 7:
			for j in 7:
				var c: Vector2 = p.c + ux * lerpf(lo.x + size.x, hi.x - size.x, i / 6.0) + uz * lerpf(lo.y + size.y, hi.y - size.y, j / 6.0)
				if not holds(p.poly, c, ux, size.x + 3, size.y + 3) or not vacant(c, ux, size.x + 1, size.y + 1): continue
				var s: float = c.distance_to(gate[0]) if gate.size() else 1.0
				if s > best:
					best = s
					field = c
		if best > 0:
			_paint(_oval(field, ux, size.x, size.y), 0.04, TRACK, field, ux)
			_paint(_oval(field, ux, size.x - 8, size.y - 8), 0.05, TURF, field, ux)
			occupy(field, ux, size.x + 1, size.y + 1)
			break
	var wall: Color = g.pick(["b7694f", "c9b79a", "d6d0c4", "b98e74"])
	var fl := 4 if p.kind == "小学" else 5
	var n := 0
	var v := lo.y + 14
	while v < hi.y - 10 and n < 5:
		var u := lo.x + 8
		while u < hi.x - 26 and n < 5:
			var ok := false
			for w: float in [78.0, 58.0, 42.0]:
				var c := p.c + ux * (u + w / 2) + uz * v as Vector2
				if holds(p.poly, c, ux, w / 2 + 3, 11) and _raise(c, atan2(uz.x, uz.y), Vector3(w, fl * 3.7, 15), g.OFFICE, wall, 3.7, 0.22, 3.0):
					u += w + 12
					n += 1
					ok = true
					break
			if not ok: u += 8
		v += 34
	rings.append([p.poly, 2])
	_green(p, 420.0)
	_place(p.kind, p.name, p, gate, {fx = field.x, fz = field.y} if field.is_finite() else {})

func _hospital(p: Dictionary) -> void:
	var e := _main(p)
	var d: Vector2 = (e.b - e.a) / e.l
	var yaw := atan2(-e.out.x, -e.out.y)
	_paint(p.poly, 0.016, PAVER, p.c, d)
	var gate := [(e.a + e.b) / 2, e]
	occupy(_off(e, 0, 9), d, 9, 9)
	var wall: Color = g.pick(["d8d4c8", "cfd6d6", "d9cfc0"])
	# 门诊楼正对大门，后面是住院楼，一侧急诊
	for w: float in [76.0, 58.0, 42.0]:
		var c := _off(e, 0, 30)
		if holds(p.poly, c, d, w / 2, 11) and _raise(c, yaw, Vector3(w, 4 * 3.9, 20), g.OFFICE, wall, 3.9, 0.45): break
	for back: float in [66.0, 58.0, 50.0]:
		var c := _off(e, 0, back)
		if holds(p.poly, c, d, 28, 9) and _raise(c, yaw, Vector3(54, g.rng.randi_range(11, 17) * 3.7, 17), g.OFFICE, wall, 3.7, 0.5): break
	for q in [[-1.0, 40.0], [1.0, 40.0], [-1.0, 72.0], [1.0, 72.0]]:
		var c := _off(e, q[0] * 62, q[1])
		if holds(p.poly, c, d, 17, 9): _raise(c, yaw, Vector3(32, g.rng.randi_range(3, 6) * 3.7, 15), g.OFFICE, wall, 3.7, 0.4)
	for q in p.fronts:  # 门口两边的门脸：药房、水果花店、小吃
		if q == e: _line_shops(p, q, "裙楼", wall)
	_lot(p, 12)
	rings.append([p.poly, 1])
	_green(p, 420.0)
	_place("医院", p.name, p, gate)

func _park(p: Dictionary) -> void:
	var ax := axes(p.yaw)
	_paint(p.poly, 0.016, LAWN, p.c, ax[0], "557040")
	for d: Vector2 in [ax[0], -ax[0], ax[1], -ax[1]]:
		var r := _reach(p, p.c, d)
		if r.is_empty(): continue
		_strip(p.c, r[0], 1.7, 0.03, PAVER)
		occupy((p.c + r[0]) / 2, d, p.c.distance_to(r[0]) / 2, 1.9)
	if p.kind == "公园":
		_paint(_oval(p.c, ax[0], 13, 12.9), 0.04, PLAZA, p.c, ax[0])
		occupy(p.c, ax[0], 13, 13)
	_green(p, 190.0)
	if p.kind == "公园": _place("公园", p.name, p, [])

func _pocket(p: Dictionary) -> void:
	_paint(p.poly, 0.016, PAVER, p.c, axes(p.yaw)[0])
	for e in p.fronts: _line_shops(p, e, "底商", g.pick(g.WALLS))
	_green(p, 260.0)

func _factory(p: Dictionary) -> void:
	var ax := axes(p.yaw)
	_paint(p.poly, 0.016, SOIL, p.c, ax[0])
	var gate := _gate(p, p.c, ax)
	if gate.size():
		occupy((gate[0] + p.c) / 2, gate[2], gate[0].distance_to(p.c) / 2, 5)
		_strip(gate[0] + gate[2], p.c, 4.5, 0.034, ASPHALT)
	for j in range(-3, 4):
		for i in range(-2, 3):
			var w: float = g.rng.randf_range(46, 80)
			var deep: float = g.rng.randf_range(24, 34)
			var c: Vector2 = p.c + ax[0] * i * 72 + ax[1] * j * 44
			if g.rng.randf() < 0.2 or not holds(p.poly, c, ax[0], w / 2 + 4, deep / 2 + 4): continue
			_raise(c, atan2(ax[1].x, ax[1].y), Vector3(w, g.rng.randf_range(8, 12), deep), g.SHED, g.pick(["6c8fae", "c9ccce", "b5b9bb", "8ea3a0"]), 10, 0.12, 4.0)
	rings.append([p.poly, 0])
	_green(p, 1200.0)
	_place("厂房", p.name, p, gate)
