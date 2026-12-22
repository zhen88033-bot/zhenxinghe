extends SceneTree
## 步道、小街、停车位这些铺地是一片片平铺的。两片在同一高度叠着，显卡分不清谁在上面，人一走动就一闪一闪。
## 这里让先铺的占住地方，后铺的裁掉重叠的部分。工具/城区规划.gd 生成时会调用；已经烘焙好的场景单独跑一次：
##   godot --path . --windowed --audio-driver Dummy --script res://工具/铺地去重.gd
## 不能加 --headless（无头模式不保存批量实例）。加 -- --check 只数有多少重叠，不保存。
const CITY := "res://场景/市区.scn"
const CELL := 60.0
const SLIVER := 0.02   # 小于这么多平方米的重叠不管

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	var check := "--check" in OS.get_cmdline_user_args()
	var packed: PackedScene = load(CITY)
	var top := packed.instantiate()
	var meshes: Array[ArrayMesh] = []
	for mi: MeshInstance3D in top.get_node("地块").get_children(): meshes.append(mi.mesh)
	var t := Time.get_ticks_msec()
	var found := clean(meshes,not check)
	print("铺地 %d 片，重叠 %d 处，共 %.0f 平方米，丢掉碎边 %.0f 平方米，%d 毫秒" % [found[0],found[1],found[2],found[3],Time.get_ticks_msec()-t])
	# 网格就地改过，节点和别的数据一概不动，原样存回去
	if not check and found[1]: print("保存 ",ResourceSaver.save(packed,CITY,ResourceSaver.FLAG_COMPRESS))
	top.free()
	quit()

## 返回 [几片, 几处重叠, 重叠多少平方米, 剖不开丢掉的平方米]。apply 时直接改 meshes
static func clean(meshes: Array[ArrayMesh], apply := true) -> Array:
	var laid := {}    # [高度, 小格] -> [[多边形, 外框], …]
	var count := 0
	var hits := 0
	var area := 0.0
	var lost_area := 0.0
	for mesh in meshes:
		var src := mesh.surface_get_arrays(0)
		var mat := mesh.surface_get_material(0)
		var points: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray = src[Mesh.ARRAY_COLOR]
		var uv: PackedVector2Array = src[Mesh.ARRAY_TEX_UV]
		var uv2: PackedVector2Array = src[Mesh.ARRAY_TEX_UV2]
		var index: PackedInt32Array = src[Mesh.ARRAY_INDEX]
		var out := {p=PackedVector3Array(),c=PackedColorArray(),u=PackedVector2Array(),w=PackedVector2Array(),ix=PackedInt32Array()}
		var changed := false
		for span in _pieces(index):
			count += 1
			var from: int = span[0]
			var poly := PackedVector2Array()
			for i in range(from,span[1]): poly.append(Vector2(points[i].x,points[i].z))
			var y := points[from].y
			var box := _bounds(poly)
			var near := {}
			var cells := []
			for x in range(floori(box.position.x/CELL),floori(box.end.x/CELL)+1):
				for z in range(floori(box.position.y/CELL),floori(box.end.y/CELL)+1):
					var k := Vector3i(roundi(y*1000),x,z)
					cells.append(k)
					for q in laid.get(k,[]): if q[1].intersects(box): near[q] = true
			var left: Array[PackedVector2Array] = [poly]
			var cut := false
			for q in near:
				var lost := 0.0
				for part in left:
					for r in Geometry2D.intersect_polygons(part,q[0]): lost += absf(_area(r))
				if lost<SLIVER: continue
				var next: Array[PackedVector2Array] = []
				for part in left: next.append_array(_minus(part,q[0]))
				hits += 1
				area += lost
				left = next
				cut = true
			for part in left:
				var entry := [part,_bounds(part)]
				for k in cells: laid.get_or_add(k,[]).append(entry)
			if not cut:
				_copy(out,span,points,colors,uv,uv2,index)
				continue
			changed = true
			# 纹理坐标跟位置只差一个平移和转角，拿最长的一条边算出来
			var a := from
			var b := from+1
			for i in range(from,span[1]):
				if points[i].distance_squared_to(points[from])>points[b].distance_squared_to(points[a]): b = i
			var pa := Vector2(points[a].x,points[a].z)
			var turn := (Vector2(points[b].x,points[b].z)-pa).angle_to(uv[b]-uv[a])
			for part in left:
				var order := Geometry2D.triangulate_polygon(part)
				if order.is_empty():   # 边上自己碰着自己的，缩一毫米就剖得开
					for r in Geometry2D.offset_polygon(part,-0.001):
						var again := Geometry2D.triangulate_polygon(r)
						if again.size()>order.size():
							part = r
							order = again
				if order.is_empty():
					lost_area += absf(_area(part))  # 剩下些碎边，底下就是城里的砖地，不补
					continue
				var base: int = out.p.size()
				for p in part:
					out.p.append(Vector3(p.x,y,p.y))
					out.c.append(colors[from])
					out.u.append(uv[a]+(p-pa).rotated(turn))
					out.w.append(uv2[from])
				for i in range(0,order.size(),3):
					var o := [order[i],order[i+1],order[i+2]]
					if (part[o[1]]-part[o[0]]).cross(part[o[2]]-part[o[0]])<0: o.reverse()
					for k: int in o: out.ix.append(base+k)
		if not changed or not apply: continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		var normals := PackedVector3Array()
		normals.resize(out.p.size())
		normals.fill(Vector3.UP)
		arrays[Mesh.ARRAY_VERTEX] = out.p
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = out.c
		arrays[Mesh.ARRAY_TEX_UV] = out.u
		arrays[Mesh.ARRAY_TEX_UV2] = out.w
		arrays[Mesh.ARRAY_INDEX] = out.ix
		mesh.clear_surfaces()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		mesh.surface_set_material(0,mat)
	return [count,hits,area,lost_area]

# 从 a 里挖掉 b。b 整个落在 a 里面时会留个洞，三角形铺不了，就从洞当中劈成两半再挖
static func _minus(a: PackedVector2Array,b: PackedVector2Array,again := 4) -> Array[PackedVector2Array]:
	var r: Array[PackedVector2Array] = []
	var rest := Geometry2D.clip_polygons(a,b)
	if again and rest.any(func(p: PackedVector2Array) -> bool: return Geometry2D.is_polygon_clockwise(p) and absf(_area(p))>SLIVER):
		var box := _bounds(a).grow(1)
		var x := _bounds(b).get_center().x-box.position.x
		for half in [Rect2(box.position,Vector2(x,box.size.y)),Rect2(box.position+Vector2(x,0),Vector2(box.size.x-x,box.size.y))]:
			var frame := PackedVector2Array([half.position,Vector2(half.end.x,half.position.y),half.end,Vector2(half.position.x,half.end.y)])
			for piece in Geometry2D.intersect_polygons(a,frame): r.append_array(_minus(piece,b,again-1))
		return r
	for p in rest: if absf(_area(p))>SLIVER and not Geometry2D.is_polygon_clockwise(p): r.append(p)
	return r

# 一片铺地的顶点是连着放的：往后的三角形都不再用到前面的顶点，才是下一片
static func _pieces(index: PackedInt32Array) -> Array:
	var r := []
	var from := 0
	var top := -1
	var first := 0
	var later := index.duplicate()   # 从这个三角形往后，用到的最小编号
	for i in range(index.size()-3,-1,-3):
		later[i] = mini(index[i],mini(index[i+1],index[i+2]))
		if i+3<index.size(): later[i] = mini(later[i],later[i+3])
	for i in range(0,index.size(),3):
		if top>=0 and later[i]>top:
			r.append([from,top+1,first,i])
			from = top+1
			first = i
		top = maxi(top,maxi(index[i],maxi(index[i+1],index[i+2])))
	if top>=0: r.append([from,top+1,first,index.size()])
	return r

static func _copy(out: Dictionary,span: Array,points: PackedVector3Array,colors: PackedColorArray,uv: PackedVector2Array,uv2: PackedVector2Array,index: PackedInt32Array) -> void:
	var shift: int = out.p.size()-span[0]
	out.p.append_array(points.slice(span[0],span[1]))
	out.c.append_array(colors.slice(span[0],span[1]))
	out.u.append_array(uv.slice(span[0],span[1]))
	out.w.append_array(uv2.slice(span[0],span[1]))
	for i in range(span[2],span[3]): out.ix.append(index[i]+shift)

static func _bounds(poly: PackedVector2Array) -> Rect2:
	var r := Rect2(poly[0],Vector2.ZERO)
	for p in poly: r = r.expand(p)
	return r

static func _area(poly: PackedVector2Array) -> float:
	var s := 0.0
	var o := poly[0]   # 离原点几公里，先减掉一个角，免得丢精度
	for i in poly.size(): s += (poly[i]-o).cross(poly[(i+1)%poly.size()]-o)
	return s/2
