extends RefCounted
## 从市区烘焙实例读取位置。只给附近的格子挂细节，远景仍使用原网格。
const CELL := 60.0
var cells := {}
var indexed := {}
var live := {}
var meshes := {}
var center := Vector2i.MAX

func reset() -> void:
	for node in live.values():
		if node: node.queue_free()
	live.clear()
	cells.clear()
	indexed.clear()
	center = Vector2i.MAX

func update(city: Node3D, pos: Vector3) -> void:
	var k := Vector2i(floori(pos.x/CELL),floori(pos.z/CELL))
	if pos.y > 180: k = Vector2i.MAX
	if k == center: return
	# 长途行驶时回收已远离的烘焙片索引。
	if cells.size()>4096: reset()
	center = k
	var wanted := {}
	if k != Vector2i.MAX:
		for x in range(k.x-2,k.x+3):
			for z in range(k.y-2,k.y+3):
				wanted[Vector2i(x,z)] = true
	for c in live.keys():
		if not wanted.has(c):
			if live[c]: live[c].queue_free()
			live.erase(c)
	if wanted.is_empty(): return
	for group in ["楼","树","路灯"]:
		var holder := city.get_node_or_null(group)
		if not holder: continue
		for mi: MultiMeshInstance3D in holder.get_children():
			if indexed.has(mi): continue
			var bounds := (mi.transform * mi.multimesh.custom_aabb).grow(270)
			if not bounds.has_point(pos): continue
			indexed[mi] = true
			var mm := mi.multimesh
			for i in mm.instance_count:
				var t := mi.transform * mm.get_instance_transform(i)
				if t.basis.x.length() < 0.01: continue
				var c := Vector2i(floori(t.origin.x/CELL),floori(t.origin.z/CELL))
				cells.get_or_add(c,[]).append([group,t,mm.get_instance_custom_data(i) if group=="楼" else Color.BLACK])
	for c in wanted:
		if not live.has(c): live[c] = _build(city,c)

func _build(city: Node3D,c: Vector2i) -> Node3D:
	if not cells.has(c): return null
	var root := Node3D.new()
	root.position = Vector3(c.x*CELL,0,c.y*CELL)
	city.add_child(root)
	var batches := {}
	for item in cells[c]:
		var t: Transform3D = item[1]
		t.origin -= root.position
		if item[0]=="楼":
			_facade(batches,t,item[2])
		else:
			var key := "灯座" if item[0]=="路灯" else "枝叶%d"%(absi(hash(t.origin))%3)
			if not meshes.has(key): meshes[key] = _lamp() if key=="灯座" else load("res://资源/网格/%s.res"%key)
			batches.get_or_add(key,[]).append(t)
	for key in batches:
		var list: Array = batches[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[key]
		mm.instance_count = list.size()
		for i in list.size(): mm.set_instance_transform(i,list[i])
		var mi := MultiMeshInstance3D.new()
		if key.begins_with("枝叶"):
			mi.visibility_range_end = 115
			mi.visibility_range_end_margin = 8
		mi.name = key
		mi.multimesh = mm
		root.add_child(mi)
	return root

func _lamp() -> Mesh:
	var s := Shaper.new()
	var dark := Color("334352")
	s.lathe(Vector3.ZERO,[[0.27,0],[0.27,0.15],[0.19,0.2],[0.16,0.86],[0.12,0.98]],12,Shaper.METAL,dark)
	for h in [0.21,0.82,1.03,8.62]:
		s.tube(Vector3.UP*h,Vector3.UP*(h+0.055),0.19 if h<1 else 0.125,0.19 if h<1 else 0.125,10,Shaper.METAL,Shaper.C.alu,true)
	s.tube(Vector3.UP*8.14,Vector3(0,9.46,-1.8),0.043,0.035,6,Shaper.METAL,dark)
	s.box(-0.26,9.51,-3.13,0.26,9.61,-1.97,Shaper.METAL,dark)
	return s.mesh()

func _part(groups: Dictionary,t: Transform3D,key: String,p: Vector3,size: Vector3) -> void:
	if not meshes.has(key):
		var s := Shaper.new()
		var color: Color = {"压顶":Color("dfd6c5"),"金属":Color("44525b"),"腰线":Color("907765")}[key]
		s.box(-0.5,-0.5,-0.5,0.5,0.5,0.5,Shaper.METAL if key=="金属" else Shaper.CONCRETE,color)
		meshes[key] = s.mesh()
	groups.get_or_add(key,[]).append(t*Transform3D(Basis.from_scale(size),p))

func _facade(groups: Dictionary,t: Transform3D,data: Color) -> void:
	# 与楼房.gdshader 的开间、层高及封阳台序号同步。局部 +Z 朝外。
	var kind := roundi(data.r)
	if kind not in [0,1,2,6] or data.g<1: return
	var size := t.basis.get_scale()
	var fh := data.g
	var floors := floori(size.y/fh+0.01)
	var pitch: float = [3.4,1.6,4.2,0,0,0,3.9][kind]
	for side in 4:
		var width := size.x if side%2==0 else size.z
		var depth := size.z if side%2==0 else size.x
		var basis := t.basis.orthonormalized().rotated(Vector3.UP,side*PI/2)
		var face := Transform3D(basis,t.origin+basis.z*depth*0.5)
		var cols := maxi(1,floori(width/pitch))
		var w := width/cols
		var trim := "金属" if kind==1 else "压顶"
		_part(groups,face,trim,Vector3(0,size.y+0.13,0),Vector3(width+0.38,0.26,0.38))
		if kind==2:
			_part(groups,face,"金属",Vector3(0,fh*0.68,0.45),Vector3(width,0.13,1.0))
			for i in cols+1:
				_part(groups,face,"压顶",Vector3(i*w-width/2,fh*0.49,0.095),Vector3(0.22,fh*0.98,0.23))
		if kind==1:
			for i in range(0,cols+1,3):
				_part(groups,face,trim,Vector3(i*w-width/2,size.y/2,0.14),Vector3(0.14,size.y,0.34))
			continue
		for floor_index in floors:
			var y := floor_index*fh
			if floor_index==1 or floor_index==floors-1:
				_part(groups,face,"腰线",Vector3(0,y,0),Vector3(width+0.28,0.21,0.28))
			if kind==2 and floor_index==0: continue
			if side%2==1 or floor_index>=9:
				_part(groups,face,trim,Vector3(0,y+fh*0.26,0.06),Vector3(width,0.105,0.16))
				continue
			for i in cols:
				var x := (i+0.5)*w-width/2
				var balcony := kind==0 and (i+floori(data.b*7))%3==0
				if side==2: x = -x
				if not balcony:
					_part(groups,face,trim,Vector3(x,y+fh*0.28-0.055,0.09),Vector3(w*0.67,0.11,0.23))
					continue
				var sill := y+fh*0.34
				_part(groups,face,trim,Vector3(x,sill-0.09,0.32),Vector3(w,0.18,0.72))
				_part(groups,face,"金属",Vector3(x,sill+0.43,0.62),Vector3(w,0.055,0.06))
				for sign_x in [-1,1]:
					_part(groups,face,"金属",Vector3(x+sign_x*w*0.48,sill+0.43,0.31),Vector3(0.04,0.055,0.62))
				for j in 5:
					_part(groups,face,"金属",Vector3(x+(j-2)*w*0.24,sill+0.22,0.62),Vector3(0.039,0.45,0.04))
