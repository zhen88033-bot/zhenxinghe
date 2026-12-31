class_name City
extends Node3D
const Cover := preload("res://脚本/加载幕.gd")
const Tiles := preload("res://脚本/分块.gd")
## 市区的楼有几万栋，碰撞只给人身边的做：走到哪片，哪片的楼才挡人。
## 楼的数据由 工具/市区.gd 写进来：片 -> 一串 [x, z, 半宽, 半深, 转角, 底, 顶]

@export var boxes: Dictionary = {}
@export var chunk := 1250.0
## 小区、学校、商场……：名字、大门、花园、停车位在哪。工具/城区规划.gd 写进来，脚本/小区.gd 在人走近时把细节搭起来
@export var places: Array = []
const CELL := 60.0  # 一小格多大
const REACH := 2    # 人周围几小格。楼按中心归格，最长的楼半边 75 米，两格够用
var _grid := {}     # 小格 -> [[片, 第几个数], ...]
var _sorted := {}   # 已经分好小格的片
var _live := {}     # 小格 -> StaticBody3D，空格是 null
var _details := preload("res://脚本/市区近景.gd").new()
var demolition: Node3D
var travel: Travel
var lamps: Node3D  # 人身边真的路灯，见 脚本/街灯.gd；手机上不放，全由着色器画
var _at := Vector2i.MAX
var park: Node3D   # 广场北面的游乐园，见 游乐园.gd
var station: Node3D   # 望山路东边的派出所，见 派出所.gd
var schools: Node3D   # 全市的实验小学，见 新小学.gd
var sanitation: Node3D   # 派出所北边的环卫班，见 环卫.gd
var crafts: Node3D   # 月下老街的手作坊，见 手作坊.gd
var coal: Node3D   # 西边铁路旁的电厂煤场，见 煤场.gd
var gravel: Node3D # 东篱水泥厂前院的石子料场，见 石子料场.gd
var works: Node3D  # 城南的公用事业园，见 公用园.gd
var units: Array[Node3D] = []   # 能去上班的几处，见 单位.gd
var outage := Vector4.ZERO       # 哪一圈停着电：x、z（市区坐标）、半径、黑了几成。供电所.gd 管
var firehouse: Node3D   # 丁香国际楼前的消防站，见 消防站.gd
var depot: Node3D   # 星华大街南段的物流园，见 物流园.gd
var post: Node3D   # 广场西北角的快递驿站，见 快递站.gd
var estates := preload("res://脚本/小区.gd").new()
var juniors := preload("res://脚本/片区初中.gd").new()   # 各片补的初中
var seniors := preload("res://脚本/片区高中.gd").new()   # 各片补的高中
var tenants := preload("res://脚本/楼里.gd").new()   # 能走进去的居民楼、写字楼，和里头的人

var cleared := []  ## 清出来盖别的东西的地：[at 的变换, 半宽半深, 圈, 逆变换]。草坪.gd 不在上面种草

## p（市区坐标）在不在 cleared 里的那块地上
static func in_site(site: Array, p: Vector3) -> bool:
	var q: Vector3 = site[3] * p
	if absf(q.x) >= site[1].x or absf(q.z) >= site[1].y: return false
	return site[2].is_empty() or site[2].any(func(polygon): return Geometry2D.is_point_in_polygon(Vector2(q.x, q.z), polygon))

# 用烘焙碰撞框的完整底面判断。中心在地块外的长楼也可能横穿新建筑。
static func footprint_hits(center: Vector2, axis: Vector2, half_size: Vector2, half: Vector2, plots: Array) -> bool:
	var x := axis * half_size.x
	var z := axis.orthogonal() * half_size.y
	var reach := x.abs() + z.abs() + half
	if absf(center.x) >= reach.x or absf(center.y) >= reach.y: return false
	if plots.is_empty():
		return absf(center.dot(axis)) < half_size.x + half.dot(axis.abs()) and absf(center.dot(axis.orthogonal())) < half_size.y + half.dot(axis.orthogonal().abs())
	var corners := PackedVector2Array([center-x-z, center+x-z, center+x+z, center-x+z])
	for polygon in plots:
		if not Geometry2D.intersect_polygons(corners, polygon).is_empty(): return true
	return false

## 把一块地上随手摆的楼、树、路灯拿掉，好放进真能走进去的房子。at 是那块地的位置，half 是半宽、半深
func clear_site(at: Transform3D, half: Vector2, plots: Array = []) -> void:
	_details.reset()
	var back := at.affine_inverse()
	cleared.append([at, half, plots, back])
	# 同一中心的裙楼和塔楼一起处理，显示和碰撞使用同一份结果。
	var removed := {}
	var radius := half.length() + 100.0
	var lo := Vector2i(((Vector2(at.origin.x, at.origin.z) - Vector2.ONE * radius) / chunk).floor())
	var hi := Vector2i(((Vector2(at.origin.x, at.origin.z) + Vector2.ONE * radius) / chunk).floor())
	for x in range(lo.x, hi.x + 1):
		for z in range(lo.y, hi.y + 1):
			var c := Vector2i(x, z)
			if not boxes.has(c): continue
			var b: PackedFloat32Array = boxes[c]
			var changed := false
			for i in range(0, b.size(), 7):
				if Cover.busy and i % 700 == 0: Cover.pulse()
				if b[i+2] <= 0: continue
				var q := back * Vector3(b[i], 0, b[i+1])
				if absf(q.x) > half.x + 100 or absf(q.z) > half.y + 100: continue
				var axis := back.basis * Vector3.RIGHT.rotated(Vector3.UP, b[i+4])
				if footprint_hits(Vector2(q.x,q.z), Vector2(axis.x,axis.z), Vector2(b[i+2],b[i+3]), half, plots):
					# 实例相对分片存储，再加回原点有毫米级舍入误差。
					var key := Vector2i((Vector2(b[i], b[i+1]) * 100).round())
					for dx in range(-1, 2):
						for dz in range(-1, 2): removed[key + Vector2i(dx, dz)] = true
					changed = true
			if not changed: continue
			# 保持已建索引与室内系统记录的偏移不变。
			for i in range(0, b.size(), 7):
				if not removed.has(Vector2i((Vector2(b[i], b[i+1]) * 100).round())): continue
				b[i+2] = 0
				b[i+3] = 0
				_refit(b, i)
			boxes[c] = b
	for group in ["楼", "平房", "围墙", "树", "路灯"]:
		if not has_node(group): continue
		var building: bool = group in ["楼", "平房", "围墙"]
		if building and removed.is_empty(): continue
		for mi: MultiMeshInstance3D in get_node(group).get_children():
			if Cover.busy: Cover.pulse()
			var mm := mi.multimesh
			if not (mi.transform * mm.custom_aabb).grow(radius if building else half.length()).has_point(Vector3(at.origin.x, 1, at.origin.z)): continue
			for i in mm.instance_count:
				var t := mm.get_instance_transform(i)
				var o := mi.transform * t.origin
				var taken := removed.has(Vector2i((Vector2(o.x,o.z) * 100).round())) if building else in_site(cleared[-1], o)
				if taken:
					Tiles.put(mm,i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), t.origin + Vector3.DOWN * 50))

## 停电、来电：楼房、街道、招牌的着色器照着它灭灯，真的路灯见 街灯.gd
func set_outage(o: Vector4) -> void:
	outage = o
	RenderingServer.global_shader_parameter_set("blackout",o)

## 玩家正在哪儿上班，没上班是空的
func at_work() -> Node3D:
	for u in units: if u.post.duty: return u
	return null

## 把 p 处的楼整栋挪 by 那么远：实例和碰撞一起走。那里没有楼就什么也不做
func shift_building(p: Vector3, by: Vector3) -> void:
	_details.reset()
	for mi: MultiMeshInstance3D in get_node("楼").get_children():
		var mm := mi.multimesh
		if not (mi.transform * mm.custom_aabb).grow(60).has_point(Vector3(p.x, 1, p.z)): continue
		for i in mm.instance_count:
			var t := mm.get_instance_transform(i)
			var o := mi.transform * t.origin
			if absf(o.x - p.x) < 0.5 and absf(o.z - p.z) < 0.5: Tiles.put(mm,i, Transform3D(t.basis, t.origin + by))
	var k := Vector2i(floori(p.x / chunk), floori(p.z / chunk))
	var b: PackedFloat32Array = boxes.get(k, PackedFloat32Array())
	for i in range(0, b.size(), 7):
		if absf(b[i] - p.x) > 0.5 or absf(b[i + 1] - p.z) > 0.5: continue
		b[i] += by.x
		b[i + 1] += by.z
	if b.size(): boxes[k] = b

var _props := {}      # 小格 -> [[批量, 第几个, 位置], …]，只收行道树和路灯
var _listed := {}     # 已经收过的批量

## 行道树和路灯是沿单条路撒的，撒到路口铺面上的收走。area 是一圈市区坐标
func clear_props(area: PackedVector2Array) -> void:
	var rect := Rect2(area[0],Vector2.ZERO)
	for p in area: rect = rect.expand(p)
	for group in ["树","路灯"]:
		if not has_node(group): continue
		for mi: MultiMeshInstance3D in get_node(group).get_children():
			if _listed.has(mi): continue
			var box := mi.transform * mi.multimesh.custom_aabb
			if not Rect2(box.position.x,box.position.z,box.size.x,box.size.z).intersects(rect): continue
			_listed[mi] = true
			for i in mi.multimesh.instance_count:
				var o := mi.transform * mi.multimesh.get_instance_transform(i).origin
				_props.get_or_add(Vector2i((Vector2(o.x,o.z)/CELL).floor()),[]).append([mi.multimesh,i,Vector2(o.x,o.z)])
	var gone := []
	var touched := {}
	for x in range(floori(rect.position.x/CELL),floori(rect.end.x/CELL)+1):
		for z in range(floori(rect.position.y/CELL),floori(rect.end.y/CELL)+1):
			var c := Vector2i(x,z)
			for q in _props.get(c,[]):
				if not Geometry2D.is_point_in_polygon(q[2],area): continue
				gone.append([q,c])
				if _details.live.get(c): touched[c] = true
	if gone.is_empty(): return
	for c in touched: _details._return_trees(c)
	for q in gone:
		var mm: MultiMesh = q[0][0]
		var i: int = q[0][1]
		Tiles.put(mm,i,Transform3D(Basis.from_scale(Vector3.ONE*0.001),mm.get_instance_transform(i).origin+Vector3.DOWN*50))
		if _details.cells.has(q[1]): _details.cells[q[1]] = _details.cells[q[1]].filter(func(v: Array) -> bool: return v[3]!=mm or v[4]!=i)
		_props[q[1]].erase(q[0])
	for c in touched: _details.rebuild_props(self,c)

## 脚本/远行.gd 每个物理帧告诉它人在哪
func follow(p: Vector3) -> void:
	var q := to_local(p)
	_details.update(self,q)
	if travel and not OS.has_feature("mobile") and not OS.has_environment("DREAM_TOUCH"):
		if not lamps:
			lamps = preload("res://脚本/街灯.gd").new()
			lamps.name = "街灯"
			add_child(lamps)
			lamps.setup(travel.day_night)
		lamps.follow(_details,q,get_physics_process_delta_time())
	estates.follow(q)
	if juniors.city: juniors.follow(q)
	if seniors.city: seniors.follow(q)
	tenants.follow(q)
	var k := Vector2i(floori(q.x / CELL), floori(q.z / CELL))
	if q.y > 320: k = Vector2i.MAX  # 飞得比楼高
	if travel:
		_details.interiors.hour = travel.day_night.hour
		_details.interiors.fast = travel.player.flying or travel.player.riding!=null or travel.player.velocity.length()>12
	if k == _at:
		_details.interiors.update(self,q)
		return
	_at = k
	var want := {}
	if k != Vector2i.MAX:
		for x in range(k.x - REACH, k.x + REACH + 1):
			for z in range(k.y - REACH, k.y + REACH + 1): want[Vector2i(x, z)] = true
	for c in _live.keys():
		if want.has(c): continue
		if _live[c]: _live[c].queue_free()
		_live.erase(c)
	for c in want:
		if not _live.has(c): _live[c] = _build(c)
	_details.interiors.refit(self)
	_details.interiors.update(self,q)

func solid_at(center: Vector3) -> CollisionShape3D:
	var body = _live.get(Vector2i(floori(center.x/CELL),floori(center.z/CELL)))
	if body:
		for cs in body.get_children():
			if absf(cs.position.x-center.x)<0.05 and absf(cs.position.z-center.z)<0.05 and cs.position.y-cs.shape.size.y/2<0.5: return cs
	return null

func unload_details() -> void:
	tenants.clear()
	_details.reset()
	estates.clear()

func _build(c: Vector2i) -> StaticBody3D:
	# 小格可能跨着两片，四个角所在的片都要先分好
	for x in 2:
		for z in 2: _sort(Vector2i(floori((c.x + x) * CELL / chunk), floori((c.y + z) * CELL / chunk)))
	if not _grid.has(c): return null
	var body := StaticBody3D.new()
	for q in _grid[c]:
		var b: PackedFloat32Array = boxes[q[0]]
		var i: int = q[1]
		if b[i + 2] <= 0: continue  # 换成能进去的那栋
		var s := BoxShape3D.new()
		s.size = Vector3(b[i + 2] * 2, b[i + 6] - b[i + 5], b[i + 3] * 2)
		var cs := CollisionShape3D.new()
		cs.shape = s
		cs.position = Vector3(b[i], (b[i + 5] + b[i + 6]) / 2, b[i + 1])
		cs.rotation.y = b[i + 4]
		body.add_child(cs)
	add_child(body)
	return body

func _sort(k: Vector2i) -> void:
	if _sorted.has(k): return
	_sorted[k] = true
	var b: PackedFloat32Array = boxes.get(k, PackedFloat32Array())
	for i in range(0, b.size(), 7): _grid.get_or_add(Vector2i(floori(b[i] / CELL), floori(b[i + 1] / CELL)), []).append([k, i])

## 只返回与范围相交的格子里的楼。记下标，不复制碰撞数据，进出楼后仍能读到当前的半宽。
func nearby_boxes(mid: Vector2, radius: float) -> Array:
	var lo := mid - Vector2.ONE * radius
	var hi := mid + Vector2.ONE * radius
	for x in range(floori(lo.x / chunk), floori(hi.x / chunk) + 1):
		for z in range(floori(lo.y / chunk), floori(hi.y / chunk) + 1): _sort(Vector2i(x, z))
	var found := []
	for x in range(floori(lo.x / CELL), floori(hi.x / CELL) + 1):
		for z in range(floori(lo.y / CELL), floori(hi.y / CELL) + 1):
			var group = _grid.get(Vector2i(x, z))
			if group: found.append_array(group)
	return found

func _enter_tree() -> void:
	# 界面先于市区执行 _ready，地铁和补给点会在那时读取进城位置。
	if has_node("地标/星华广场") and not has_node("广场铺装"):
		preload("res://脚本/街区.gd").place_square(self)
		juniors.settle(places)
		seniors.settle(places)

func _ready() -> void:
	if has_node("地标/星华广场"):
		juniors.setup(self)
		seniors.setup(self)
	else:
		# 简化城区不建校舍，也要让两个管理节点随市区一起释放。
		add_child(juniors)
		add_child(seniors)
	if has_node("地标/星华广场"): preload("res://脚本/幼儿园.gd").clear(self)
	estates.setup(self)
	_details.index_themes(self)
	tenants.setup(self)
	if has_node("地标/星华广场"):
		preload("res://脚本/街区.gd").new().build(self)
		_details.warm()
		_details.interiors.staff(self)
		estates.warm()
		demolition = preload("res://脚本/拆除.gd").new()
		demolition.setup(self)

## p 在沿街店铺、商场里头
func in_shop(p: Vector3) -> bool:
	var shops = _details.interiors
	if not shops.current.is_empty() and shops.inside(shops.current,p): return true
	if not shops.bazaar.is_empty() and shops.inside(shops.bazaar,p): return true
	return shops.active.values().any(func(bay): return bay.near and shops.inside(bay,p))

## 人要是落在楼里（换了规划以后，老存档站的地方可能盖了楼），挪到最近的墙外。p 是市区坐标
func outside(p: Vector3) -> Vector3:
	if p.y > 3.0: return p
	if in_shop(p): return p
	for again in 4:
		var moved := false
		for x in range(-1, 2):
			for z in range(-1, 2):
				var b: PackedFloat32Array = boxes.get(Vector2i(floori(p.x / chunk) + x, floori(p.z / chunk) + z), PackedFloat32Array())
				for i in range(0, b.size(), 7):
					if b[i + 5] > 0.5 or b[i + 2] <= 0 or b[i + 3] < 1.0: continue
					var d := Vector2(p.x - b[i], p.z - b[i + 1])
					if absf(d.x) > 80 or absf(d.y) > 80: continue
					var q := d.rotated(b[i + 4])
					var room := Vector2(b[i + 2], b[i + 3]) + Vector2.ONE * 0.6 - q.abs()
					if room.x <= 0 or room.y <= 0: continue
					if room.x < room.y: q.x += room.x * (1.0 if q.x > 0 else -1.0)
					else: q.y += room.y * (1.0 if q.y > 0 else -1.0)
					q = q.rotated(-b[i + 4])
					p = Vector3(b[i] + q.x, p.y, b[i + 1] + q.y)
					moved = true
		if not moved: break
	return p

## 一栋楼边上还有哪些落地的楼，给的是碰撞盒那七个数。home 是楼的正中
func neighbours(home: Transform3D, size: Vector3) -> Array:
	var r := []
	var reach := Vector2(size.x, size.z).length() / 2 + 3.0
	var k := Vector2i(floori(home.origin.x / CELL), floori(home.origin.z / CELL))
	var n := ceili((reach + 65.0) / CELL)   # 隔壁那栋最长一百二十来米，正中可能离得远
	for x in range(k.x - n, k.x + n + 1):
		for z in range(k.y - n, k.y + n + 1):
			_sort(Vector2i(floori(x * CELL / chunk), floori(z * CELL / chunk)))
			_sort(Vector2i(floori((x + 1) * CELL / chunk), floori((z + 1) * CELL / chunk)))
			for q in _grid.get(Vector2i(x, z), []):
				var b: PackedFloat32Array = boxes[q[0]]
				var i: int = q[1]
				var d := Vector2(b[i] - home.origin.x, b[i + 1] - home.origin.z).length()
				if b[i + 5] > 0.5 or b[i + 2] <= 0 or d < 0.3 or d > reach + Vector2(b[i + 2], b[i + 3]).length(): continue
				r.append(b.slice(i, i + 7))
	r.append_array(estates.posts(Vector2(home.origin.x, home.origin.z), reach + 12))
	return r

## 找 p 处那栋楼：[片, 第几个数]，没有就是空数组
func box_at(p: Vector2) -> Array:
	var k := Vector2i(floori(p.x / chunk), floori(p.y / chunk))
	for x in range(k.x - 1, k.x + 2):
		for z in range(k.y - 1, k.y + 2):
			var c := Vector2i(x, z)
			var b: PackedFloat32Array = boxes.get(c, PackedFloat32Array())
			for i in range(0, b.size(), 7):
				if b[i + 2] > 0 and b[i + 5] == 0 and absf(b[i] - p.x) < 0.5 and absf(b[i + 1] - p.y) < 0.5: return [c, i]
	return []

## 把一栋随手摆的楼换成能走进去的：藏起它的实例和碰撞，连同门前挡路的树、路灯。
## 返回外墙的颜色和参数，以及放回去要用的东西（交给 close_building）
func open_building(p: Vector2, front: Transform3D, clear: Vector2) -> Dictionary:
	var at := box_at(p)
	if at.is_empty(): return {}
	_details.reset()  # 先把换成近景的树还回来，记下的才是真位置
	var b: PackedFloat32Array = boxes[at[0]]
	var r := {at = at, half = Vector2(b[at[1] + 2], b[at[1] + 3]), hidden = [], color = Color("c9b79a"), data = Color(0, 2.9, 0.4, 0.45), found = false}
	var back := front.affine_inverse()
	for group in ["楼", "平房", "树", "路灯"]:
		for mi: MultiMeshInstance3D in get_node(group).get_children():
			var mm := mi.multimesh
			if not (mi.transform * mm.custom_aabb).grow(20).has_point(Vector3(p.x, 1, p.y)): continue
			for i in mm.instance_count:
				var t := mm.get_instance_transform(i)
				var o := mi.transform * t.origin
				var mine: bool = group in ["楼", "平房"] and absf(o.x - p.x) < 0.5 and absf(o.z - p.y) < 0.5 and absf(o.y) < 0.5
				if not mine:
					if group in ["楼", "平房"]: continue
					var q := back * o
					if absf(q.x) > clear.x or q.z < -1.0 or q.z > clear.y: continue
				elif mm.use_custom_data and t.basis.x.length() > 1.0:
					r.color = mm.get_instance_color(i)
					r.data = mm.get_instance_custom_data(i)
					r.found = true
				r.hidden.append([mm, i, t])
				Tiles.put(mm,i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), t.origin + Vector3.DOWN * 50))
	_set_half(at, Vector2.ZERO)
	return r

## 近景自己管外观的楼（见 楼里.gd），这里只管 p 处的碰撞：先收走，关门时放回去。写字楼的裙楼和塔楼是两段
func lift_box(p: Vector2) -> Array:
	var r := []
	var k := Vector2i(floori(p.x / chunk), floori(p.y / chunk))
	for x in range(k.x - 1, k.x + 2):
		for z in range(k.y - 1, k.y + 2):
			var c := Vector2i(x, z)
			var b: PackedFloat32Array = boxes.get(c, PackedFloat32Array())
			for i in range(0, b.size(), 7):
				if b[i + 2] <= 0 or absf(b[i] - p.x) > 0.3 or absf(b[i + 1] - p.y) > 0.3: continue
				r.append([c, i, Vector2(b[i + 2], b[i + 3])])
	for q in r: _set_half([q[0], q[1]], Vector2.ZERO)
	return r

## p 处那栋楼的碰撞还在不在。让出生的家、别的内景占了的楼不在
func has_box(p: Vector2) -> bool:
	var k := Vector2i(floori(p.x / chunk), floori(p.y / chunk))
	for x in range(k.x - 1, k.x + 2):
		for z in range(k.y - 1, k.y + 2):
			var b: PackedFloat32Array = boxes.get(Vector2i(x, z), PackedFloat32Array())
			for i in range(0, b.size(), 7):
				if b[i + 2] > 0 and absf(b[i] - p.x) <= 0.3 and absf(b[i + 1] - p.y) <= 0.3: return true
	return false

func drop_box(r: Array) -> void:
	for q in r: _set_half([q[0], q[1]], q[2])

func close_building(r: Dictionary) -> void:
	if r.is_empty(): return
	_details.reset()
	for q in r.hidden: Tiles.put(q[0], q[1], q[2])
	_set_half(r.at, r.half)

# 半宽改成 0 就不挡人；不删数，别的楼的序号才不会错开
func _set_half(at: Array, half: Vector2) -> void:
	var b: PackedFloat32Array = boxes[at[0]]
	b[at[1] + 2] = half.x
	b[at[1] + 3] = half.y
	boxes[at[0]] = b
	_refit(b, at[1])

# 这一格的碰撞重做
func _refit(b: PackedFloat32Array, i: int) -> void:
	var c := Vector2i(floori(b[i] / CELL), floori(b[i + 1] / CELL))
	if _live.has(c):
		if _live[c]:      # 马上拿掉，等到帧末才删的话，这一步还会把刚进楼的人挤出去
			remove_child(_live[c])
			_live[c].queue_free()
		_live.erase(c)
		_at = Vector2i.MAX
