extends Node3D
## 随街上节点一起换原点。按有向边保留近处设施，所有距离都是米。
const Models := preload("res://脚本/街边造型.gd")
const Junctions := preload("res://脚本/路口.gd")
const Network := preload("res://脚本/路网.gd")
const FRONT := 6.5   # 楼的前墙离路沿多远，和 工具/城区规划.gd 一致
const COLORS := [Color("41ff89"),Color("ffce32"),Color("ff392f")]
var models := Models.new()
var flow: Node3D
var net: Network
var gates := {}
var active := {}
var broken := {}  # 街道局部坐标，换原点或重新走近仍然有效
var lights := {}
var cross: Junctions
var crossings := {}   # 路口 -> 搭好的节点
var heads := []       # 正在显示的灯：{j, group, left, walk, on, timer, …}
var last := Vector2.INF
var base: Vector2
var mongol := SystemFont.new()

func setup(owner_flow: Node3D, entrances: Dictionary) -> void:
	flow = owner_flow
	net = flow.net
	cross = flow.cross
	gates = entrances
	var origin: Vector3 = flow.world.city.position
	base = Vector2(origin.x,origin.z)
	mongol.font_names = PackedStringArray(["Mongolian Baiti","Noto Sans Mongolian"])
	name = "街道设施"
	flow.add_child(self)
	# 这些模型首次造型耗时较长，在加载期做好，各街区只挂实例。
	for key in ["花箱","单车","电动车","站台","信号大","信号小"]:
		models.model(key)

func _tick() -> void:
	for h: Dictionary in heads:
		if h.j.fault:   # 坏了：车灯一下一下闪黄，行人灯和倒计时都黑着
			if h.get("phase",-1)!=9:
				h.phase = 9
				h.on.mesh = models.lit("圆",COLORS[1])
				if not h.walk: h.on.position = Vector3(h.x,Models.HEAD_Y,-0.126)
				if h.timer: h.timer.text = ""
			h.on.visible = not h.walk and floori(cross.elapsed)%2==0
			continue
		if h.get("phase",-1)==9:
			h.on.show()
			h.seconds = -1
		var state: Array = cross.walk_light(h.j,h.arm) if h.walk else cross.light(h.j,h.arm.group,h.left)
		if h.get("phase",-1)!=state[0]:
			h.phase = state[0]
			var word := "走" if h.walk and state[0]==0 else "站" if h.walk else "左" if h.left else "圆"
			h.on.mesh = models.lit(word,COLORS[state[0]])
			h.on.position = Vector3(0,2.3 if state[0]==0 else 2.7,-0.142) if h.walk else Vector3(h.x+[-0.5,0.0,0.5][state[0]],Models.HEAD_Y,-0.126)
			if h.timer: h.timer.modulate = COLORS[state[0]]
		if h.timer:
			var seconds := ceili(state[1])
			if h.get("seconds",-1)!=seconds:
				h.seconds = seconds
				h.timer.text = "%02d" % seconds

# 每走 12 米刷新设施。多留 60 米的候选路段，跨路网大格时重新按原顺序收集。
const ROAD_RADIUS := 300.0
const RESERVE := 60.0
var _road_center := Vector2.INF
var _road_tile := Vector2i.MAX
var _roads := PackedInt32Array()

func road_candidates(center: Vector2) -> PackedInt32Array:
	var tile := Vector2i((center/Network.TILE).floor())
	if tile!=_road_tile or _road_center.distance_squared_to(center)>=RESERVE*RESERVE:
		_road_tile = tile
		_road_center = center
		_roads.clear()
		for x in range(-1,2):
			for z in range(-1,2):
				for i: int in net.tiles.get(tile+Vector2i(x,z),[]):
					var a := net.points[net.edges[2*i]]
					if a.distance_squared_to(center)<=(ROAD_RADIUS+RESERVE)*(ROAD_RADIUS+RESERVE):
						_roads.append(i)
	return _roads

func update(center: Vector2, dt: float) -> void:
	if not flow.world.in_city or flow.world.player.global_position.y > 110:
		if not active.is_empty(): _prune({})
		last = Vector2.INF
		return
	var second := floori(cross.elapsed)
	cross.elapsed += dt
	if last.distance_squared_to(center)<144:
		if floori(cross.elapsed)!=second: _tick()
		return
	last = center
	var wanted := {}
	var near: Array[int] = []
	for i: int in road_candidates(center):
		var e := 2*i
		var a := net.points[net.edges[e]]
		if a.distance_squared_to(center)>ROAD_RADIUS*ROAD_RADIUS: continue
		near.append(e)
		cross.learn(i)
		if (flow.kinds[i]&7) not in [2,3,4] or net.widths[i]<5.5: continue
		var levels: Vector2 = flow.levels[i]
		if levels.x>0.15 or levels.y>0.15: continue
		var b := net.points[net.edges[e+1]]
		if a.distance_to(b)<5 or center.distance_to((a+b)*0.5)>178: continue
		wanted[e] = true
		if not (flow.kinds[i]&8): wanted[e+1] = true
	var plazas := {}
	for q: Dictionary in cross.entries.values():
		if q.j.center.distance_to(center)<190: plazas[q.j] = true
	_prune(wanted,plazas)
	for j in plazas:
		if not crossings.has(j): _build_junction(j)
	for e: int in wanted:
		if not active.has(e): _build(e,near)
	_tick()

# 同一小格的树共用候选路段。只缓存静态几何，路口生成后路沿的有效范围会变。
const PIT_CELL := 50.0  # 整除路网的 500 米大格，保持原有遍历顺序
var _pit_roads := {}

func _roads_for_pits(k: Vector2i) -> Array:
	if _pit_roads.has(k): return _pit_roads[k]
	if _pit_roads.size()>=512: _pit_roads.clear()
	var area := Rect2(Vector2(k)*PIT_CELL,Vector2.ONE*PIT_CELL)
	var tile := Vector2i((area.get_center()/Network.TILE).floor())
	var roads := []
	for x in range(-1,2):
		for z in range(-1,2):
			for i: int in net.tiles.get(tile+Vector2i(x,z),[]):
				var kind: int = flow.kinds[i]
				if (kind&7) not in [2,3,4] or net.widths[i]<5.5: continue
				var a := net.points[net.edges[2*i]]
				var b := net.points[net.edges[2*i+1]]
				if not area.grow(net.widths[i]*0.5+3.0).intersects(Rect2(a,b-a).abs(),true): continue
				roads.append(2*i)
				if not (kind&8): roads.append(2*i+1)
	_pit_roads[k] = roads
	return roads

## 市区坐标 p 是不是种在人行道上（离路沿 2.6 米那一排）：是就返回 [步道的高度, 朝向]，不是就空着
func tree_pit(p: Vector3) -> Array:
	var q := Vector2(p.x,p.z)+base
	for e: int in _roads_for_pits(Vector2i((q/PIT_CELL).floor())):
		var i := e>>1
		var a: Vector2 = flow._start(e)
		var b: Vector2 = flow._start(e^1)
		var d := a.direction_to(b)
		if absf(-(q-a).dot(d.orthogonal())-net.widths[i]/2-2.6)>0.3: continue
		var along := (q-a).dot(d)
		if not cross.curbs(e,a.distance_to(b)).any(func(s: Vector2) -> bool: return along>=s.x+0.7 and along<=s.y-0.7): continue
		return [flow.levels[i][e%2]+i%3*0.002,-d.angle()]
	return []

func _prune(wanted: Dictionary, plazas := {}) -> void:
	for e in active.keys():
		if wanted.has(e): continue
		active[e].queue_free()
		active.erase(e)
	for j in crossings.keys():
		if plazas.has(j): continue
		crossings[j].queue_free()
		crossings.erase(j)
		heads = heads.filter(func(h: Dictionary) -> bool: return h.j!=j)
		for e in lights.keys():
			if lights[e].j==j: lights.erase(e)

func _put(parent: Node3D, key: String, pos: Vector3, yaw := 0.0) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = models.model(key)
	node.name = key
	node.position = pos
	node.rotation.y = yaw
	parent.add_child(node)
	if Models.Breakable.LIMIT.has(key) and Models.SOLID.has(key):
		var spot := [key,(node.position if parent==self else parent.transform*pos).snapped(Vector3.ONE*0.01)]
		if broken.has(spot): node.hide()
		else: Models.block(parent,key,node.transform,_knock.bind(node,spot))
	else: Models.block(parent,key,node.transform)
	return node

func _knock(node: MeshInstance3D,spot: Array) -> Mesh:
	broken[spot] = true
	node.hide()
	return node.mesh

func _label(parent: Node3D, title: String, pos: Vector3, height: float, yaw := PI) -> Label3D:
	var label := Label3D.new()
	label.text = title
	label.position = pos
	label.rotation.y = yaw
	label.font_size = 56
	label.pixel_size = height/56
	label.outline_size = 2
	label.double_sided = false
	label.visibility_range_end = 98
	parent.add_child(label)
	return label

# 整个路口一次搭好：铺面盖住各条路自己的车道线，四角人行道转弯，每臂一条直直的斑马线。
func _build_junction(j: Junctions.Junction) -> void:
	var root := Node3D.new()
	root.name = "路口"
	root.position = Vector3(j.center.x,j.y,j.center.y)
	add_child(root)
	crossings[j] = root
	var n := j.arms.size()
	var area := PackedVector2Array()
	var kerb := PackedVector2Array()
	for k in n:
		var a := j.arms[k]
		var out := a.start+(Junctions.END if a.painted else 0.0)
		var side := cross.edges_at(j,a,out)
		area.append_array([a.axis*out+a.right*side.x,a.axis*out+a.right*side.y])
		kerb.append_array([a.at(base*-1+j.center,out,side.x-WALK_CLEAR),a.at(base*-1+j.center,out,side.y+WALK_CLEAR)])
		for p: Vector2 in j.corners[k].inner: area.append(p-j.center)
		for i in 13: kerb.append(j.corners[k].inner[i].lerp(j.corners[k].outer[i],0.55)-base)
	var plate := _plate(area)
	root.add_child(plate)
	if plate.mesh.get_surface_count() > 0:
		var body := StaticBody3D.new()
		body.collision_layer = 1 | DriveVehicle.ROAD_MASK
		var shape := CollisionShape3D.new()
		shape.shape = plate.mesh.create_trimesh_shape()
		body.add_child(shape)
		root.add_child(body)
	flow.world.city.clear_props(kerb)
	var s := Shaper.new()
	for k in n: _corner(s,j,k)
	for a in j.arms: _paint(s,j,a)
	var paint := s.build("标线")
	paint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(paint)
	for k in n:
		for i in [2,6,10]:
			if j.corners[k].holes[i]: continue
			var p: Vector2 = j.corners[k].inner[i].lerp(j.corners[k].outer[i],0.1)-j.center
			_prop(root,"石墩",Vector3(p.x,0.05,p.y))
	for a in j.arms:
		if a.zebra:
			for side: int in [-1,1]: _walk_light(root,j,a,side)
		if a.roads.any(func(r: Junctions.Road) -> bool: return r.coming_in): _gantry(root,j,a)

const WALK_CLEAR := 2.0  # 斑马线口和转角上，离路沿这么近的树和灯杆要让开

func _plate(area: PackedVector2Array) -> MeshInstance3D:
	var order := Geometry2D.triangulate_polygon(area)
	if order.is_empty():
		area = Geometry2D.convex_hull(area)
		order = Geometry2D.triangulate_polygon(area)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	for i in range(0,order.size(),3):
		var tri := [area[order[i]],area[order[i+1]],area[order[i+2]]]
		if (tri[1]-tri[0]).cross(tri[2]-tri[0])<0: tri.reverse()
		for p: Vector2 in tri:
			points.append(Vector3(p.x,0.02,p.y))
			normals.append(Vector3.UP)
			colors.append(Color(1,0,0))
			uv.append(p)
			uv2.append(Vector2(-1,1))
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,preload("res://资源/街道.tres"))
	var node := MeshInstance3D.new()
	node.name = "铺面"
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

func _corner(s: Shaper, j: Junctions.Junction, k: int) -> void:
	var inner: PackedVector2Array = j.corners[k].inner
	var outer: PackedVector2Array = j.corners[k].outer
	var at := func(i: int, off: float, y: float) -> Vector3:
		var p := inner[i].lerp(outer[i],off/Junctions.WALK)-j.center
		return Vector3(p.x,y,p.y)
	# 砖顺着各自那条路铺，在转角正中斜着对缝，两头和直的步道接得上。
	# 着色器只在 UV.x>0 时按 UV 铺砖，所以整体挪 100 米；UV.y 也挪开，免得被当成公园步道画上夜灯光斑
	var arms := [j.arms[k],j.arms[(k+1)%j.arms.size()]]
	var brick := func(p: Vector3, half: int) -> Vector2:
		var arm: Junctions.Arm = arms[half]
		var q := Vector2(p.x,p.z)
		return Vector2(q.dot(arm.axis),arm.lo-q.dot(arm.right) if half else q.dot(arm.right)-arm.hi)+Vector2(100,100)
	var along := 1.0  # 沿路沿量的长度，路缘石按它分块
	var pace := 1.0  # 沿盲道中线量的长度，盲道砖按它分块
	for i in 12:
		var from := along
		along += inner[i].distance_to(inner[i+1])
		var step := pace
		pace += at.call(i,1.86,0.0).distance_to(at.call(i+1,1.86,0.0))
		var uv := PackedVector2Array([Vector2(from,0),Vector2(along,0),Vector2(along,0),Vector2(from,0)])
		var bands := [[0.0,0.21,0.075,Shaper.KERB,Models.WHITE],[0.21,1.66,0.058,Shaper.SLAB,Color("aaa397")],
				[1.66,2.06,0.066,Shaper.BLIND,Models.GOLD],[2.06,4.4,0.058,Shaper.SLAB,Color("aaa397")]]
		# 收边和盲道凸条，尺寸和 街边造型.gd 里直的步道一致
		for z: float in [0.25,1.52,2.16,4.18]: bands.append([z,z+0.085,0.063,Shaper.KERB,Color("666865")])
		for n in 4: bands.append([1.69+n*0.1,1.73+n*0.1,0.078,Shaper.BLIND,Color("ffcf61")])
		if j.corners[k].holes[i] and j.corners[k].holes[i+1]: continue
		for band in bands:
			var p := [at.call(i,band[0],band[2]),at.call(i+1,band[0],band[2]),at.call(i+1,band[1],band[2]),at.call(i,band[1],band[2])]
			var map := uv
			if band[3]==Shaper.SLAB: map = PackedVector2Array(p.map(func(v: Vector3) -> Vector2: return brick.call(v,int(i>=6))))
			elif band[3]==Shaper.BLIND: map = PackedVector2Array([Vector2(step,band[0]),Vector2(pace,band[0]),Vector2(pace,band[1]),Vector2(step,band[1])])
			s.quad(p[0],p[1],p[2],p[3],Vector3.UP,band[3],band[4],map)
		var a: Vector3 = at.call(i,0.0,-0.1)
		var b: Vector3 = at.call(i+1,0.0,-0.1)
		var up := Vector3.UP*0.175
		var face: Vector3 = (at.call(i,0.0,0.0)-at.call(i,1.0,0.0)).normalized()
		s.quad(a,b,b+up,a+up,face,Shaper.KERB,Models.WHITE,uv)
		a = at.call(i,4.4,-0.1)
		b = at.call(i+1,4.4,-0.1)
		s.quad(a,b,b+Vector3.UP*0.158,a+Vector3.UP*0.158,-face,Shaper.CONCRETE,Color("666865"))

func _paint(s: Shaper, j: Junctions.Junction, a: Junctions.Arm) -> void:
	if not a.painted: return
	s.push(Transform3D(Basis(Vector3.UP,-a.axis.angle()),Vector3.ZERO))
	var edge := cross.edges_at(j,a,a.cross)
	var room := edge.y-edge.x-0.9
	var count := floori((room+0.5)/0.95)
	var first := (edge.x+edge.y)/2-(count*0.95-0.5)/2
	for i in count if a.zebra else 0:
		s.box(a.start+Junctions.CROSS_FROM,0.0,first+i*0.95,a.start+Junctions.CROSS_TO,0.033,first+i*0.95+0.45,Shaper.PLAIN,Models.WHITE)
	# 斑马线口：路沿放平成坡，铺提示盲道。
	for side: float in [-1,1] if a.zebra else []:
		var z := edge.y if side>0 else edge.x
		# 朝马路多出 8 毫米、比路沿石（最高 0.079）高 7 毫米，免得和它同一个面
		var ramp := [minf(z-side*0.008,z+side*0.24),maxf(z-side*0.008,z+side*0.24)]
		s.box(a.start+1.0,0.0,ramp[0],a.start+5.0,0.086,ramp[1],Shaper.CONCRETE,Color("8f8b82"))
		for i in 3:
			var near := z+side*(0.42+i*0.4)
			s.box(a.start+1.2,0.0,minf(near,near+side*0.36),a.start+4.8,0.068,maxf(near,near+side*0.36),Shaper.PLAIN,Color("ffcf61") if i%2 else Models.GOLD)
	for r in a.roads:
		if not r.coming_in: continue
		var c := cross._side(j,a,r,a.stop)
		s.box(a.stop,0.0,c-r.half+0.35,a.stop+0.35,0.033,c+(r.half-0.35 if not r.going_out else -0.2),Shaper.PLAIN,Models.WHITE)
		if j.arms.size()<3 or r.half<3.4: continue
		var one := not r.going_out
		var q := Junctions.lanes(r.half*2,one,0)
		c = cross._side(j,a,r,a.stop+6)
		for lane in q[0]: _arrow(s,a.stop+4,c-(q[2]+(lane+0.5)*q[1]),cross.moves(j,a,lane,q[0]))
	s.pop()

# 车道里的导向箭头。车往 -X 开，左手是 +Z
func _arrow(s: Shaper, x: float, z: float, ways: Array) -> void:
	var y := 0.016
	var flat := func(pts: Array) -> void:
		var p := pts.map(func(q: Vector2) -> Vector3: return Vector3(x-q.x,y,z-q.y))
		s.quad(p[0],p[1],p[2],p[3],Vector3.UP,Shaper.PLAIN,Models.WHITE)
	# 下面用 q=(往前, 往右)
	var fork := Junctions.AHEAD in ways
	flat.call([Vector2(-4,-0.08),Vector2(-0.6 if not fork else 0.6,-0.08),Vector2(-0.6 if not fork else 0.6,0.08),Vector2(-4,0.08)])
	if fork: flat.call([Vector2(0.6,-0.32),Vector2(2.0,0),Vector2(2.0,0),Vector2(0.6,0.32)])
	for d: int in [-1,1]:
		if not (Junctions.LEFT if d<0 else Junctions.RIGHT) in ways: continue
		var from := -1.5 if fork else -0.6
		flat.call([Vector2(from-0.3,0.08*d),Vector2(from,0.08*d),Vector2(from+0.3,0.62*d),Vector2(from-0.05,0.62*d)])
		flat.call([Vector2(from-0.55,0.6*d),Vector2(from+0.8,0.6*d),Vector2(from+0.12,1.2*d),Vector2(from+0.12,1.2*d)])

func _face(node: Node3D, look: Vector2) -> void:
	node.rotation.y = atan2(-look.x,-look.y)

# 每臂斑马线两头各立一盏行人灯，隔着马路对着要过街的人。
func _walk_light(root: Node3D, j: Junctions.Junction, a: Junctions.Arm, side: int) -> void:
	var edge := cross.edges_at(j,a,a.start+0.5)
	var p := a.axis*(a.start+0.5)+a.right*(edge.y+0.6 if side>0 else edge.x-0.6)
	var pole := _put(root,"人行灯",Vector3(p.x,0.05,p.y))
	_face(pole,-a.right*side)
	heads.append({j=j,arm=a,walk=true,left=false,x=0.0,on=_lamp(pole),timer=null})

func _lamp(pole: Node3D) -> MeshInstance3D:
	var on := MeshInstance3D.new()
	on.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pole.add_child(on)
	return on

# 每臂来车一根悬臂灯，立在路口对面、司机正前方的右手边。
func _gantry(root: Node3D, j: Junctions.Junction, a: Junctions.Arm) -> void:
	var lane := 0.0
	for r in a.roads:
		if r.coming_in: lane = cross._side(j,a,r,a.stop)-r.half
	var p := Vector2.INF
	for b in j.arms:
		# 对面有路：立在那条路出口一侧，斑马线外沿。
		if b==a or b.axis.dot(-a.axis)<0.8: continue
		p = b.axis*(b.start+(Junctions.CROSS_TO+0.8 if b.painted else 0.0))+b.right*(cross.edges_at(j,b,b.start+5).y+0.7)
	if p==Vector2.INF:
		# 丁字路口没有正对面的路：立在对面人行道上，正对来车的右边线。
		var best := INF
		for q in j.corners:
			for i in 13:
				if q.holes[i]: continue
				var at: Vector2 = q.inner[i].lerp(q.outer[i],0.16)-j.center
				if at.dot(a.axis)>0: continue
				var off := absf(at.dot(a.right)-lane)
				if off>=best: continue
				best = off
				p = at
	if p==Vector2.INF: return
	var key := "信号大" if j.big else "信号小"
	var pole := _put(root,key,Vector3(p.x,0.05,p.y))
	_face(pole,a.axis)
	var timer := _label(pole,"",Vector3(Models.TIMER[key],Models.HEAD_Y,-0.125),0.44,PI)
	timer.visibility_range_end = 140
	for i in Models.HEADS[key].size():
		var left: bool = j.big and i==0
		heads.append({j=j,arm=a,walk=false,left=left,x=Models.HEADS[key][i],on=_lamp(pole),timer=null if left else timer})
	for r in a.roads:
		if not r.coming_in: continue
		for outward in r.chain:
			var e: int = outward^1
			if cross.entries.has(e) and cross.entries[e].road==r:
				lights[e] = {j=j,arm=a,line=cross.entries[e].along,timer=timer,pole=pole}

func _build(e: int, near: Array[int]) -> void:
	var a: Vector2 = flow._start(e)
	var b: Vector2 = flow._start(e^1)
	var d := a.direction_to(b)
	var length := a.distance_to(b)
	var w := net.widths[e>>1]
	var one: bool = (flow.kinds[e>>1]&8)!=0
	var root := Node3D.new()
	# 拐弯处前后两段步道会搭在一起，错开两毫米，免得同高的砖面互相闪
	root.position = Vector3(a.x,flow.levels[e>>1][e%2]+(e>>1)%3*0.002,a.y)
	root.rotation.y = -d.angle()
	add_child(root)
	active[e] = root
	var edge := w/2
	var span := cross.curb(e,length)
	# 对面直着穿过路口的路，步道断成两截；东西只摆在长的那截上
	for s in cross.curbs(e,length):
		if s==span or s.y-s.x<0.05: continue
		for key in ["步道","门前"]: _put(root,key,Vector3(s.x,0,edge)).scale.x = s.y-s.x
	var lo := span.x
	var hi := span.y
	var start := lo>0
	var end := hi<length
	if hi-lo<2: return
	var walk := _put(root,"步道",Vector3(lo,0,edge))
	walk.scale.x = hi-lo
	_put(root,"门前",Vector3(lo,0,edge)).scale.x = hi-lo
	if start: lo += 9
	if end: hi -= 9
	if hi-lo<9: return
	var mid := (lo+hi)/2
	var seed_id := absi(hash(e))
	if e%2==0: _put(root,"井盖",Vector3(lo+2,0,edge-1.2))
	for i in clampi(floori((hi-lo)/28),1,4):  # 雨水从路沿底下的箅子流走
		_put(root,"雨水箅",Vector3(lo+3.5+i*28,0.004,edge-0.27)).visibility_range_end = 60
	if Junctions.bike_width(w,one,flow.levels[e>>1][e%2])>0:
		for x: float in [lo+4,hi-4]: _put(root,"单车标",Vector3(x,0,edge-1.35)).visibility_range_end = 90
	var doors: Array[Vector2] = flow.world.city.estates.openings(a-base,d,length,edge)
	# 公交站台在 公交站台.gd 里搭，这里只管让出地方
	var bays: Array[Vector2] = flow.buses.stops.reserved(a,d,length)
	doors.append_array(bays)
	var open := func(x: float, r: float) -> bool: return doors.any(func(q: Vector2) -> bool: return x>q.x-r and x<q.y+r)
	if w>=10:
		for i in mini(3,floori((hi-lo)/4)):
			if open.call(lo+2+i*4,2.0): continue
			_put(root,"护栏",Vector3(lo+2+i*4,0,edge+0.32))
	var p := a+d*mid-d.orthogonal()*(edge+FRONT-1)
	for gate: Node3D in gates.values():
		if (p-base).distance_to(Vector2(gate.position.x,gate.position.z))<19: return
	for other in near:
		if other==(e&~1): continue
		var q := Geometry2D.get_closest_point_to_segment(p,flow._start(other),flow._start(other+1))
		if p.distance_to(q)<net.widths[other>>1]/2+4: return
	if (end or seed_id%5==0) and not open.call(hi-2,1.5): _sign(root,hi-2,edge,a+d*(hi-2)-base,d)
	if not open.call(lo+2,0.8): _put(root,["垃圾桶","配电箱","消防栓"][seed_id%3],Vector3(lo+2,0.06,edge+3.39))
	if seed_id%4==0 and not open.call(hi-3.6,0.8): _put(root,"监控杆",Vector3(hi-3.6,0.06,edge+0.62)).visibility_range_end = 110
	var choice := seed_id%6
	_furnish(root,lo,hi,mid,edge,choice,seed_id,end or seed_id%5==0,doors)
	if hi-lo<16 or open.call(mid,3.0): return
	if choice in [1,2]:
		for j in 4: _put(root,"电动车" if j==3 else "单车",Vector3(mid+j*0.87-1.3,0.07,edge+3.46),1.13)

func _prop(parent: Node3D, key: String, pos: Vector3, yaw := 0.0) -> MeshInstance3D:
	var node := _put(parent,key,pos,yaw)
	node.visibility_range_end = 95
	return node

# 步道靠店一侧每隔六七米摆一件：长椅、花箱、灯箱，偶尔有邮筒和报刊亭。
# 让开垃圾桶、路牌、公交站台、单车、小区门和停车位，门口留出进出的路。
const SLOGANS := ["月城欢迎您","文明出行","草原文化节","乳都枕川","绿色月城","牧云川"]
func _furnish(root: Node3D, lo: float, hi: float, mid: float, edge: float, choice: int, seed_id: int, signed: bool, doors: Array[Vector2]) -> void:
	var long := hi-lo>=16
	var busy: Array[Vector2] = [Vector2(lo+0.8,lo+3.2)]
	busy.append_array(doors)
	if signed: busy.append(Vector2(hi-3,hi-1))
	if long:
		match choice:
			1,2: busy.append(Vector2(mid-2.4,mid+2.4))
			_: busy.append(Vector2(mid-3.6,mid+3.6))
	var kiosk := false
	var x := lo+5.5
	var k := 0
	while x<hi-2:
		var free := true
		for r in busy:
			if x>r.x-1.2 and x<r.y+1.2: free = false
		if free and _at_school(root.global_transform*Vector3(x,0,edge+3.55)): free = false
		if free:
			var roll := absi(hash(seed_id*31+k))%100
			if roll<30: _prop(root,"长椅",Vector3(x,0.06,edge+3.55))
			elif roll<58: _prop(root,"花箱",Vector3(x,0.06,edge+3.5))
			elif roll<70:
				var board := _prop(root,"灯箱",Vector3(x,0.06,edge+3.6),PI/2)
				_label(board,SLOGANS[(seed_id+k)%SLOGANS.size()],Vector3(0,1.6,-0.12),0.2).visibility_range_end = 60
			elif roll<77: _label(_prop(root,"邮筒",Vector3(x,0.06,edge+3.6)),"邮政",Vector3(0,0.64,-0.23),0.14).visibility_range_end = 40
			elif roll<92 and roll>=84 and hi-x>3:
				_label(_prop(root,"阅报栏",Vector3(x,0.06,edge+3.7)),"阅 报 栏",Vector3(0,2.11,-0.085),0.13).visibility_range_end = 45
			elif roll<84 and not kiosk and hi-x>4:
				kiosk = true
				var stand := _prop(root,"报刊亭",Vector3(x+0.6,0.06,edge+3.55))
				_label(stand,"报刊",Vector3(0,2.1,-0.83),0.32)
				x += 2
		x += 6.5
		k += 1

## 高中的校名墙和校门跟前不摆东西，免得挡住校名、堵着进校的路。at 是全局坐标
func _at_school(at: Vector3) -> bool:
	var p: Vector3 = (flow.world.city.get_node("星河高级中学") as Node3D).to_local(at)
	return p.x>188 and p.x<233 and absf(p.z)<16

func _sign(root: Node3D, x: float, edge: float, p: Vector2, d: Vector2) -> void:
	var signpost := _put(root,"路牌",Vector3(x,0,edge+0.66))
	var title := ""
	var dist := INF
	for station in gates:
		var at: Vector3 = gates[station].position
		var delta := Vector2(at.x,at.z)-p
		if delta.length()>=dist: continue
		dist = delta.length()
		title = station+("  ←" if d.dot(delta)>0 else "  →")
	if absf(p.y+0.286*p.x)<32 and absf(p.x)<720 and absf(d.x)>0.9: title = "星华大街"
	if absf(p.x-p.y*(0.39 if p.y>0 else 0.27))<35 and absf(p.y)<520 and absf(d.y)>0.9: title = "松岚北路"
	_label(signpost,title,Vector3(0,2.77,-0.14),minf(0.46,3.48/title.length()))
	var city := _label(signpost,"ᠭᠣᠣᠯ    枕川",Vector3(0,3.27,-0.14),0.3)
	city.font = mongol
