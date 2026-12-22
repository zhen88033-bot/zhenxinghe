class_name City
extends Node3D
const Cover := preload("res://脚本/加载幕.gd")
## 市区的楼有几万栋，碰撞只给人身边的做：走到哪片，哪片的楼才挡人。
## 楼的数据由 工具/市区.gd 写进来：片 -> 一串 [x, z, 半宽, 半深, 转角, 底, 顶]

@export var boxes: Dictionary = {}
@export var chunk := 1250.0
const CELL := 60.0  # 一小格多大
const REACH := 2    # 人周围几小格。楼按中心归格，最长的楼半边 75 米，两格够用
var _grid := {}     # 小格 -> [[片, 第几个数], ...]
var _sorted := {}   # 已经分好小格的片
var _live := {}     # 小格 -> StaticBody3D，空格是 null
var _details := preload("res://脚本/市区近景.gd").new()
var _at := Vector2i.MAX

## 把一块地上随手摆的楼、树、路灯拿掉，好放进真能走进去的房子。at 是那块地的位置，half 是半宽、半深
func clear_site(at: Transform3D, half: Vector2, plots: Array = []) -> void:
	_details.reset()
	var back := at.affine_inverse()
	var taken := func(p: Vector3) -> bool:
		var q := back * p
		if absf(q.x) >= half.x or absf(q.z) >= half.y: return false
		for polygon in plots:
			if Geometry2D.is_point_in_polygon(Vector2(q.x,q.z),polygon): return true
		return plots.is_empty()
	for group in ["楼", "平房", "树", "路灯"]:
		for mi: MultiMeshInstance3D in get_node(group).get_children():
			if Cover.busy: Cover.pulse()
			var mm := mi.multimesh
			if not (mi.transform * mm.custom_aabb).grow(half.length()).has_point(Vector3(at.origin.x, 1, at.origin.z)): continue
			for i in mm.instance_count:
				var t := mm.get_instance_transform(i)
				if taken.call(mi.transform * t.origin): mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), t.origin + Vector3.DOWN * 50))
	var k := Vector2i(floori(at.origin.x / chunk), floori(at.origin.z / chunk))
	for x in range(k.x - 1, k.x + 2):
		for z in range(k.y - 1, k.y + 2):
			var c := Vector2i(x, z)
			if not boxes.has(c): continue
			var b: PackedFloat32Array = boxes[c]
			var keep := PackedFloat32Array()
			for i in range(0, b.size(), 7):
				if Cover.busy and i % 700 == 0: Cover.pulse()
				if not taken.call(Vector3(b[i], 0, b[i + 1])): keep.append_array(b.slice(i, i + 7))
			if keep.size() != b.size(): boxes[c] = keep

## 脚本/远行.gd 每个物理帧告诉它人在哪
func follow(p: Vector3) -> void:
	var q := to_local(p)
	_details.update(self,q)
	var k := Vector2i(floori(q.x / CELL), floori(q.z / CELL))
	if q.y > 320: k = Vector2i.MAX  # 飞得比楼高
	if k == _at: return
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

func unload_details() -> void:
	_details.reset()

func _build(c: Vector2i) -> StaticBody3D:
	# 小格可能跨着两片，四个角所在的片都要先分好
	for x in 2:
		for z in 2: _sort(Vector2i(floori((c.x + x) * CELL / chunk), floori((c.y + z) * CELL / chunk)))
	if not _grid.has(c): return null
	var body := StaticBody3D.new()
	for q in _grid[c]:
		var b: PackedFloat32Array = boxes[q[0]]
		var i: int = q[1]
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

func _enter_tree() -> void:
	# 界面先于市区执行 _ready，地铁和补给点会在那时读取进城位置。
	if has_node("地标/新华广场") and not has_node("广场铺装"):
		preload("res://脚本/街区.gd").place_square(self)

func _ready() -> void:
	if has_node("地标/新华广场"):
		preload("res://脚本/街区.gd").new().build(self)
