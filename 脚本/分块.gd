extends RefCounted
## 市区的楼、树一格 1250 米一批，人站在格子里时整批都算「就在眼前」：背后的照画，四层影子也各画一遍。
## 走近的格子在这里拆成小块，各块按自己的位置剔除、挑网格；走远了再合回去。
## 原来那一批留着当底账，位置还是只认它。改实例一律走 put()，两边一起改。
const SIZE := 140.0
var tiles: Array[MultiMeshInstance3D] = []
var _tile := PackedInt32Array()   # 第几个实例 -> 在哪块
var _slot := PackedInt32Array()   # -> 是那块里的第几个
var _cast := 1
var _boxes: Array[AABB] = []  # 市区坐标，不随浮动原点移动
var _shown: Array[Mesh] = []

static func put(mm: MultiMesh, i: int, t: Transform3D) -> void:
	mm.set_instance_transform(i,t)
	if mm.has_meta("分块"): mm.get_meta("分块")._move(i,t)

func _move(i: int, t: Transform3D) -> void:
	var mm := tiles[_tile[i]].multimesh
	mm.set_instance_transform(_slot[i],t)
	if t.basis.x.length()>0.01 and not mm.custom_aabb.has_point(t.origin):
		mm.custom_aabb = mm.custom_aabb.expand(t.origin).grow(20)
		_boxes[_tile[i]] = tiles[_tile[i]].get_parent().transform*mm.custom_aabb

static func split(mi: MultiMeshInstance3D) -> void:
	var mm := mi.multimesh
	if mm.has_meta("分块") or mm.instance_count<2 or DisplayServer.get_name()=="headless": return
	var buffer := mm.buffer
	var n := mm.instance_count
	if buffer.is_empty(): return
	var one := new()
	var stride := buffer.size()/n
	one._tile.resize(n)
	one._slot.resize(n)
	var at := {}
	var parts: Array[PackedFloat32Array] = []
	var low: Array[Vector3] = []
	var high: Array[Vector3] = []
	var margin := 20.0
	for i in n:
		var o := i*stride
		var p := Vector3(buffer[o+3],buffer[o+7],buffer[o+11])
		var c := Vector2i(floori(p.x/SIZE),floori(p.z/SIZE))
		if not at.has(c):
			at[c] = parts.size()
			parts.append(PackedFloat32Array())
			low.append(Vector3.INF)
			high.append(-Vector3.INF)
		var k: int = at[c]
		one._tile[i] = k
		one._slot[i] = parts[k].size()/stride
		parts[k].append_array(buffer.slice(o,o+stride))
		# 三根轴各伸多长。藏在地下的只有一毫米大，按地面算
		var reach := Vector3(absf(buffer[o])+absf(buffer[o+2]),absf(buffer[o+5]),absf(buffer[o+8])+absf(buffer[o+10]))
		if reach.x<0.01: p.y = 0
		low[k] = low[k].min(p-reach*Vector3(1,0,1))
		high[k] = high[k].max(p+reach)
	var tall := maxf(mm.mesh.get_aabb().end.y,1.0)
	for k in parts.size():
		var part := MultiMesh.new()
		part.transform_format = mm.transform_format
		part.use_colors = mm.use_colors
		part.use_custom_data = mm.use_custom_data
		part.mesh = mm.mesh
		part.instance_count = parts[k].size()/stride
		part.buffer = parts[k]
		high[k].y = low[k].y+(high[k].y-low[k].y)*tall
		part.custom_aabb = AABB(low[k],high[k]-low[k]).grow(margin)
		var tile := MultiMeshInstance3D.new()
		tile.name = "块%d" % k
		tile.multimesh = part
		tile.visibility_range_end = mi.visibility_range_end
		tile.cast_shadow = mi.cast_shadow
		tile.layers = mi.layers
		mi.add_child(tile)
		one.tiles.append(tile)
		one._boxes.append(mi.transform*part.custom_aabb)
		one._shown.append(part.mesh)
	one._cast = mi.cast_shadow
	mm.set_meta("分块",one)
	mi.set_meta("layers",mi.layers)
	mi.layers = 0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func merge(mi: MultiMeshInstance3D) -> void:
	var mm := mi.multimesh
	if not mm.has_meta("分块"): return
	var one = mm.get_meta("分块")
	mm.remove_meta("分块")
	for tile in one.tiles: tile.queue_free()
	mi.layers = mi.get_meta("layers")
	mi.cast_shadow = one._cast

## steps 从近到远排，一项 [多少米以内, 网格]，都够不着的用 far。p 是市区坐标
static func dress(mi: MultiMeshInstance3D, p: Vector3, steps: Array, far: Mesh) -> void:
	mi.multimesh.get_meta("分块")._dress(p,steps,far)

func _dress(p: Vector3, steps: Array, far: Mesh) -> void:
	for i in tiles.size():
		var box := _boxes[i]
		var mesh := far
		for q in steps:
			if box.grow(q[0]).has_point(p):
				mesh = q[1]
				break
		if _shown[i]!=mesh:
			tiles[i].multimesh.mesh = mesh
			_shown[i] = mesh
