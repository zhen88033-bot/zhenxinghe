extends Node3D
## 把坐着、站着不动的人定格成一份网格。公交车里几百个乘客，衣着就那么几种，离远了大家共用这几份，
## 不用一人背一副骨架；同一种还会自动合批。走近了由 公交.gd 换回会眨眼的真人。
## 每帧只定格一个部件，做好之前 mesh() 给 null。
const LOOSE := ["Face"]   # 表情远处看不出，不混形变，省一大半时间
var _done := {}           # [衣着, 姿势] -> 网格，还没做好是 null
var _queue := []
var _busy := false

## key 相同的人长得一样；make 把人摆进给它的节点里
func mesh(key: Array, make: Callable) -> Mesh:
	if _done.has(key): return _done[key]
	_done[key] = null
	_queue.append([key,make])
	if not _busy: _work()
	return null

func _work() -> void:
	_busy = true
	while _queue:
		await get_tree().process_frame
		if not is_inside_tree(): return  # 回主菜单了，整个场景都在拆
		var job: Array = _queue.pop_front()
		_done[job[0]] = await _freeze(job[1])
		if not is_inside_tree(): return
	_busy = false

func _freeze(make: Callable) -> ArrayMesh:
	var stage := Node3D.new()
	add_child(stage)
	make.call(stage)
	var parts := []
	for m: MeshInstance3D in stage.find_children("*","MeshInstance3D",true,false):
		if m.mesh and m.is_visible_in_tree(): parts.append(m)
	stage.hide()
	stage.process_mode = Node.PROCESS_MODE_DISABLED   # 台子离镜头远，别让人群底模把骨架摘走
	for i in 2:
		await get_tree().process_frame   # 骨架这时才把姿势交给渲染器
		if not is_inside_tree(): return null
	var whole := ArrayMesh.new()
	for m: MeshInstance3D in parts:
		_add(whole,m,stage.global_transform.affine_inverse()*m.global_transform)
		await get_tree().process_frame
		if not is_inside_tree(): return null
	stage.queue_free()
	return whole

func _add(whole: ArrayMesh, m: MeshInstance3D, at: Transform3D) -> void:
	var shape: Mesh = m.mesh
	if m.skin and DisplayServer.get_name()!="headless":
		var copy := MeshInstance3D.new()
		copy.mesh = m.bake_mesh_from_current_blend_shape_mix() if shape.get_blend_shape_count() and String(m.name) not in LOOSE else shape
		copy.skin = m.skin
		m.get_parent().add_child(copy)
		copy.skeleton = m.skeleton
		shape = copy.bake_mesh_from_current_skeleton_pose()
		copy.free()
	var turn := Transform3D(at.basis.orthonormalized(),Vector3.ZERO)
	for i in shape.get_surface_count():
		var from := shape.surface_get_arrays(i)
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = at*(from[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		a[Mesh.ARRAY_NORMAL] = turn*(from[Mesh.ARRAY_NORMAL] as PackedVector3Array)
		for k in [Mesh.ARRAY_COLOR,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_INDEX]: a[k] = from[k]
		whole.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],_far(m.mesh,i,a[Mesh.ARRAY_VERTEX].size()))
		var paint := m.get_active_material(i)
		if paint and paint.next_pass:   # 描边到这么远已经细得看不见
			paint = paint.duplicate()
			paint.next_pass = null
		whole.surface_set_material(whole.get_surface_count()-1,paint)

# 顶点顺序没变，原来网格里离远了用的几档简化接着用
static func _far(mesh: Mesh, surface: int, count: int) -> Dictionary:
	var r := {}
	if DisplayServer.get_name()=="headless": return r
	var d := RenderingServer.mesh_get_surface(mesh.get_rid(),surface)
	if d.vertex_count!=count: return r
	for lod: Dictionary in d.get("lods",[]):
		var bytes: PackedByteArray = lod.index_data
		var index := PackedInt32Array()
		if count>65536: index = bytes.to_int32_array()
		else:
			index.resize(bytes.size()/2)
			for k in index.size(): index[k] = bytes.decode_u16(k*2)
		r[lod.edge_length] = index
	return r
