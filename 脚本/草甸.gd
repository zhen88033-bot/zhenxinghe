extends Node3D
## 以村庄为固定坐标原点，随旷野一起平移。直接采样可见三角面，避开没有碰撞的河湖和步道。
const SIZE := 16
const RADIUS := 2
const BAKED := Rect2(-260,-310,780,820) # 工具/点缀.gd 的野草范围
const MASK := Rect2(-600,-620,1400,1400)
var village_mask: Image
enum {FIELD, CITY, PARK, WATER, BLOCK}
var travel: Travel
var layers := []
var live := {}
var pending: Array[Vector2i] = []
var center := Vector2i.MAX
var noise := FastNoiseLite.new()
var models: Array[ArrayMesh] = []
var mobile := OS.has_feature("mobile")

class Layer:
	var bounds: Rect2
	var offset: Vector3
	var mesh: Mesh
	var triangles: TriangleMesh
	var kind: int

	func _init(source: MeshInstance3D, at: Vector3, type: int) -> void:
		mesh = source.mesh
		kind = type
		offset = at
		var box := mesh.get_aabb()
		bounds = Rect2(box.position.x+at.x,box.position.z+at.z,box.size.x,box.size.z)

	func prepare() -> void:
		if not triangles: triangles = mesh.generate_triangle_mesh()

	func hit(p: Vector2) -> Dictionary:
		if not bounds.has_point(p): return {}
		if not triangles: prepare()
		return triangles.intersect_ray(Vector3(p.x,4000,p.y)-offset,Vector3.DOWN)

func setup(world: Travel) -> void:
	travel = world
	noise.seed = 3917
	noise.frequency = 0.115
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://着色器/草甸.gdshader")
	for i in 4:
		models.append(_model(i,mat))
	var city := travel.city
	var at := city.position-travel.wild.position
	layers.append(Layer.new(travel.get_node("../村子/地面"),Vector3.ZERO,FIELD))
	for m in travel.wild.get_node("大地").get_children(): layers.append(Layer.new(m,Vector3.ZERO,FIELD))
	for m in travel.wild.get_node("公路").get_children(): layers.append(Layer.new(m,Vector3.ZERO,BLOCK))
	for m in city.get_node("大地").get_children(): layers.append(Layer.new(m,at,PARK if m.name=="公园" else CITY))
	for m in city.get_node("路").get_children(): layers.append(Layer.new(m,at,BLOCK))
	layers.append(Layer.new(city.get_node("水/河湖"),at,WATER))
	for title in ["苍岚山","月城公园","大墨河滨河公园"]:
		var group := city.get_node_or_null(title) as Node3D
		if group:
			for m in group.find_children("*","MeshInstance3D",true,false):
				layers.append(Layer.new(m,at+group.position+(m.position if m.get_parent()==group else Vector3.ZERO),BLOCK))

func _process(_dt: float) -> void:
	var p := travel.where()
	var k := Vector2i(floori(p.x/SIZE),floori(p.z/SIZE))
	if k != center: _move(k)
	if not pending.is_empty():
		var key := pending.pop_back() as Vector2i
		live[key] = _grow(key)

func _move(k: Vector2i) -> void:
	center = k
	pending.clear()
	for key: Vector2i in live.keys():
		if maxi(absi(key.x-k.x),absi(key.y-k.y)) > RADIUS:
			if live[key]: live[key].queue_free()
			live.erase(key)
	for x in range(-RADIUS,RADIUS+1):
		for z in range(-RADIUS,RADIUS+1):
			var key := k+Vector2i(x,z)
			if not live.has(key): pending.append(key)
	pending.sort_custom(func(a,b): return (a-k).length_squared() > (b-k).length_squared())

func _grow(key: Vector2i) -> Node3D:
	var origin := Vector2(key*SIZE)
	var area := Rect2(origin,Vector2.ONE*SIZE)
	if BAKED.encloses(area): return null
	if MASK.intersects(area) and not village_mask:
		village_mask = (load("res://资源/贴图/村庄图.res") as Texture2D).get_image()
		if village_mask.is_compressed(): village_mask.decompress()
	# 公园边上清出来盖幼儿园这些的地，不长草
	var city := travel.city
	var shift := travel.wild.position-city.position
	var mid := area.get_center()+Vector2(shift.x,shift.z)
	var sites := city.cleared.filter(func(q): return Vector2(q[0].origin.x,q[0].origin.z).distance_to(mid) < q[1].length()+SIZE)
	var ground: Array[Layer] = []
	var avoid: Array[Layer] = []
	var water: Layer
	for layer: Layer in layers:
		if not area.grow(6).intersects(layer.bounds): continue
		match layer.kind:
			BLOCK: avoid.append(layer)
			WATER: water = layer
			_: ground.append(layer)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	# 先对整块探测岸线，远离水域时省去每株四次邻域查询。
	var shore := false
	if water:
		for j in 49:
			var probe := origin+Vector2(j%7,floorf(j/7.))*4.-Vector2(4,4)
			if water.hit(probe):
				shore = true
				break
	var groups := [[],[],[],[]]
	var count := 14 if mobile else 23
	for i in count*count:
		var p := origin+Vector2(i%count+rng.randf(),floorf(float(i)/count)+rng.randf())*SIZE/count
		if BAKED.has_point(p): continue
		if MASK.has_point(p):
			var uv := (p-MASK.position)/MASK.size
			var m := village_mask.get_pixelv(Vector2i(uv*Vector2(village_mask.get_size())))
			if maxf(maxf(m.r,m.g),maxf(m.b,m.a))>.40: continue
		var patch := noise.get_noise_2d(p.x,p.y)
		if rng.randf() > .63+patch*.78: continue
		var h := -INF
		var normal := Vector3.UP
		var kind := -1
		for layer in ground:
			var hit := layer.hit(p)
			if hit and hit.position.y > h:
				h = hit.position.y
				normal = hit.normal if hit.normal.y>0 else -hit.normal
				kind = layer.kind
		var up := normal.y
		if kind < 0 or up < .53 or (water and water.hit(p)): continue
		var bank := false
		if shore and h < 15:
			for d in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
				if water.hit(p+d*5.0):
					bank = true
					break
		if kind == CITY and h < 15 and not bank: continue
		var blocked := sites.any(func(q): return City.in_site(q,Vector3(p.x,0,p.y)+shift))
		for layer in avoid:
			if layer.hit(p):
				blocked = true
				break
		if blocked: continue
		var rock := h>15 and rng.randf()<.035+(1.-up)*1.25
		var id := 2 if rock else (1 if bank or rng.randf()<.13 else 0)
		if not rock and not bank and patch>.15 and rng.randf()<(.22 if kind==PARK else .065):
			id = 3
		var scale_y := rng.randf_range(.64,1.29)*(1.+patch*.42)
		if bank: scale_y *= 1.65
		elif kind == PARK: scale_y *= .62
		if rock: scale_y = rng.randf_range(.5,1.9)
		var width := rng.randf_range(.72,1.35)
		var basis := Basis(Quaternion(Vector3.UP,normal))*Basis(Vector3.UP,rng.randf()*TAU)
		basis *= Basis.from_scale(Vector3(width,scale_y,width))
		var pos := Vector3(p.x-origin.x,h-.018,p.y-origin.y)
		var dry := clampf(.21-patch*.56+rng.randf_range(-.16,.16),0,.78)
		if bank or kind==PARK: dry *= .24
		groups[id].append([Transform3D(basis,pos),Color(dry,rng.randf_range(.72,1.17),0)])
	var tile: Node3D
	for id in groups.size():
		if groups[id].is_empty(): continue
		if not tile:
			tile = Node3D.new()
			tile.position = Vector3(origin.x,0,origin.y)
			add_child(tile)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = models[id]
		mm.instance_count = groups[id].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i,groups[id][i][0])
			mm.set_instance_custom_data(i,groups[id][i][1])
		var batch := MultiMeshInstance3D.new()
		batch.multimesh = mm
		batch.extra_cull_margin = .35
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		batch.visibility_range_end = 46
		tile.add_child(batch)
	return tile

func _tri(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,t: Vector3,kind: int) -> void:
	var n := (c-a).cross(b-a).normalized() if kind==2 else Vector3.UP
	for i in 3:
		st.set_uv(Vector2(t[i],kind))
		st.set_normal(n)
		st.add_vertex([a,b,c][i])

func _model(id: int,mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	for i in 10:
		var a := i*2.4
		var d := Vector3(cos(a),0,sin(a))
		if id==2:
			var b := (i+1)*TAU/10
			var r := Vector3(cos(b-TAU/10)*.26,-.055,sin(b-TAU/10)*.19)
			var s := Vector3(cos(b)*.26,-.055,sin(b)*.19)
			var tip := Vector3(.057,.144,-.04)
			var u := r*(.74+.14*cos(3*b-TAU*.3))+tip*(.86+.18*sin(2*b-TAU*.2))
			var v := s*(.74+.14*cos(3*b))+tip*(.86+.18*sin(2*b))
			_tri(st,r,s,v,Vector3(0,0,.66),2)
			_tri(st,r,v,u,Vector3(0,.66,.66),2)
			_tri(st,u,v,tip,Vector3(.66,.66,1),2)
			continue
		var foot := d*(i%4)*.043
		var side := d.cross(Vector3.UP)*(.012+.004*(i%3))
		var length := (.16+.035*(i%5))*(1.32 if id==1 else 1.)
		var mid := foot+d*.035+Vector3.UP*length*.65
		var end := foot+d*(.09+.034*(i%4))+Vector3.UP*length
		_tri(st,foot-side,foot+side,mid+side*.67,Vector3(0,0,.65),0)
		_tri(st,foot-side,mid+side*.67,mid-side*.67,Vector3(0,.65,.65),0)
		_tri(st,mid-side*.67,mid+side*.67,end,Vector3(.65,.65,1),0)
		if id==3 and i<3:
			var top := foot+Vector3.UP*(.31+i*.055)+d*.065
			_tri(st,foot-side*.32,foot+side*.32,top,Vector3(0,0,1),0)
			for j in 6:
				var angle := TAU*j/6.+i
				var dir := Vector3(cos(angle),.36,sin(angle))
				var edge := dir.cross(Vector3.UP)*.014
				var petal := top+dir*.031
				_tri(st,top,petal+edge,petal-edge,Vector3.ONE,3)
				_tri(st,petal-edge,petal+edge,top+dir*.044,Vector3.ONE,3)
			_tri(st,top-side,top+side,top+Vector3.UP*.018,Vector3.ONE,1)
		if id==1 and i<3:
			var neck := foot+Vector3.UP*(.41+i*.053)+d*.065
			_tri(st,foot-side*.75,foot+side*.75,neck,Vector3(0,0,1),0)
			var ear := neck+Vector3.UP*.052+d*.016
			_tri(st,neck-Vector3.UP*.02,ear-side*.6,ear+side*.6,Vector3.ONE,1)
			_tri(st,ear-side*.6,ear+Vector3.UP*.074+d*.03,ear+side*.6,Vector3.ONE,1)
	if id!=2:
		# 外圈低矮细叶只用一个三角面，填补高草之间的空地。
		for j in (9 if mobile else 24):
			var a := j*2.39996
			var d := Vector3(cos(a),0,sin(a))
			var foot := d*(.09+.042*(j%6))
			var side := d.cross(Vector3.UP)*.014
			_tri(st,foot-side,foot+side,foot+d*.078+Vector3.UP*(.09+.023*(j%5)),Vector3(0,0,.79),0)
	return st.commit()
