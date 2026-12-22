extends Node3D
## 随街上节点一起换原点。按有向边保留近处设施，所有距离都是米。
const Models := preload("res://脚本/街边造型.gd")
const Junctions := preload("res://脚本/路口.gd")
const Network := preload("res://脚本/路网.gd")
const COLORS := [Color("41ff89"),Color("ffce32"),Color("ff392f")]
var models := Models.new()
var flow: Node3D
var net: Network
var gates := {}
var active := {}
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

func _tick() -> void:
	for h: Dictionary in heads:
		var state: Array = cross.walk_light(h.j,h.arm) if h.walk else cross.light(h.j,h.arm.group,h.left)
		var word := "走" if h.walk and state[0]==0 else "站" if h.walk else "左" if h.left else "圆"
		h.on.mesh = models.lit(word,COLORS[state[0]])
		h.on.position = Vector3(0,2.3 if state[0]==0 else 2.7,-0.142) if h.walk else Vector3(h.x+[-0.5,0.0,0.5][state[0]],Models.HEAD_Y,-0.126)
		if h.timer:
			h.timer.modulate = COLORS[state[0]]
			h.timer.text = "%02d" % ceili(state[1])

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
	var tile := Vector2i((center/Network.TILE).floor())
	var wanted := {}
	var near: Array[int] = []
	for x in range(-1,2):
		for z in range(-1,2):
			for i: int in net.tiles.get(tile+Vector2i(x,z),[]):
				var e := 2*i
				var a: Vector2 = flow._start(e)
				if a.distance_squared_to(center)>300*300: continue
				near.append(e)
				cross.learn(i)
				if (flow.kinds[i]&7) not in [2,3,4] or net.widths[i]<5.5: continue
				var levels: Vector2 = flow.levels[i]
				if levels.x>0.15 or levels.y>0.15: continue
				var b: Vector2 = flow._start(e+1)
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
	return node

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
	root.add_child(_plate(area))
	flow.world.city.clear_props(kerb)
	var s := Shaper.new()
	for k in n: _corner(s,j,k)
	for a in j.arms: _paint(s,j,a)
	var paint := s.build("标线")
	paint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(paint)
	for k in n:
		for i in [2,6,10]:
			var p: Vector2 = j.corners[k].inner[i].lerp(j.corners[k].outer[i],0.1)-j.center
			_prop(root,"石墩",Vector3(p.x,0.05,p.y))
	for a in j.arms:
		if a.painted:
			for side: int in [-1,1]: _walk_light(root,j,a,side)
		if a.roads.any(func(r: Junctions.Road) -> bool: return r.coming_in): _gantry(root,j,a)
	_tick()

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
	for i in 12:
		for band in [[0.0,0.21,0.075,Shaper.CONCRETE,Models.WHITE],[0.21,1.66,0.058,Shaper.PAVE,Color("aaa397")],
				[1.66,2.06,0.066,Shaper.PLAIN,Models.GOLD],[2.06,4.4,0.058,Shaper.PAVE,Color("aaa397")]]:
			s.quad(at.call(i,band[0],band[2]),at.call(i+1,band[0],band[2]),at.call(i+1,band[1],band[2]),at.call(i,band[1],band[2]),Vector3.UP,band[3],band[4])
		var a: Vector3 = at.call(i,0.0,-0.1)
		var b: Vector3 = at.call(i+1,0.0,-0.1)
		var up := Vector3.UP*0.175
		var face: Vector3 = (at.call(i,0.0,0.0)-at.call(i,1.0,0.0)).normalized()
		s.quad(a,b,b+up,a+up,face,Shaper.CONCRETE,Models.WHITE)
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
	for i in count:
		s.box(a.start+Junctions.CROSS_FROM,0.0,first+i*0.95,a.start+Junctions.CROSS_TO,0.033,first+i*0.95+0.45,Shaper.PLAIN,Models.WHITE)
	# 斑马线口：路沿放平成坡，铺提示盲道。
	for side: float in [-1,1]:
		var z := edge.y if side>0 else edge.x
		var ramp := [minf(z,z+side*0.24),maxf(z,z+side*0.24)]
		s.box(a.start+1.0,0.0,ramp[0],a.start+5.0,0.079,ramp[1],Shaper.CONCRETE,Color("8f8b82"))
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
		for e in cross.entries:
			if cross.entries[e].road==r: lights[e] = {j=j,arm=a,line=cross.entries[e].along,timer=timer,pole=pole}

func _build(e: int, near: Array[int]) -> void:
	var a: Vector2 = flow._start(e)
	var b: Vector2 = flow._start(e^1)
	var d := a.direction_to(b)
	var length := a.distance_to(b)
	var w := net.widths[e>>1]
	var one: bool = (flow.kinds[e>>1]&8)!=0
	var root := Node3D.new()
	root.position = Vector3(a.x,flow.levels[e>>1][e%2],a.y)
	root.rotation.y = -d.angle()
	add_child(root)
	active[e] = root
	var span: Vector2 = cross.curb_limits.get(e,Vector2(0,INF))
	var lo := span.x
	var hi := minf(span.y,length)
	var start := lo>0
	var end := hi<length
	if hi-lo<2: return
	var edge := w/2
	var walk := _put(root,"步道",Vector3(lo,0,edge))
	walk.scale.x = hi-lo
	if start: lo += 9
	if end: hi -= 9
	if hi-lo<9: return
	var mid := (lo+hi)/2
	var seed_id := absi(hash(e))
	if e%2==0: _put(root,"井盖",Vector3(lo+2,0,edge-1.2))
	if Junctions.bike_width(w,one,flow.levels[e>>1][e%2])>0:
		for x: float in [lo+4,hi-4]: _put(root,"单车标",Vector3(x,0,edge-1.35)).visibility_range_end = 90
	if w>=10:
		for i in mini(3,floori((hi-lo)/4)):
			_put(root,"护栏",Vector3(lo+2+i*4,0,edge+0.32))
	var p := a+d*mid-d.orthogonal()*(edge+5.5)
	for gate: Node3D in gates.values():
		if (p-base).distance_to(Vector2(gate.position.x,gate.position.z))<19: return
	for other in near:
		if other==(e&~1): continue
		var q := Geometry2D.get_closest_point_to_segment(p,flow._start(other),flow._start(other+1))
		if p.distance_to(q)<net.widths[other>>1]/2+4: return
	if end or seed_id%5==0: _sign(root,hi-2,edge,a+d*(hi-2)-base,d)
	_put(root,["垃圾桶","配电箱","消防栓"][seed_id%3],Vector3(lo+2,0.06,edge+3.39))
	var choice := seed_id%6
	_furnish(root,lo,hi,mid,edge,choice,seed_id,end or seed_id%5==0)
	if hi-lo<16: return
	if choice==0:
		# 留出正对店门的视线，长街段把站棚放在靠近下游的位置。
		var shelter := _put(root,"站台",Vector3(minf(hi-5.6,mid+10.5),0.0,edge+5.2))
		_label(shelter,"青城公交",Vector3(1.5,1.9,-0.06),0.46)
		_label(shelter,"绿色出行",Vector3(1.5,1.31,-0.06),0.27)
	elif choice in [1,2]:
		for j in 4: _put(root,"电动车" if j==3 else "单车",Vector3(mid+j*0.87-1.3,0.07,edge+3.46),1.13)
	_frontage(root,p-base,d,mid,edge,choice,seed_id,near)

func _prop(parent: Node3D, key: String, pos: Vector3, yaw := 0.0) -> MeshInstance3D:
	var node := _put(parent,key,pos,yaw)
	node.visibility_range_end = 95
	return node

# 步道靠店一侧每隔六七米摆一件：长椅、花箱、灯箱，偶尔有邮筒和报刊亭。
# 让开垃圾桶、路牌、站棚、单车、小区门和停车位，门口留出进出的路。
const SLOGANS := ["青城欢迎您","文明出行","草原文化节","乳都呼和浩特","绿色青城","敕勒川"]
func _furnish(root: Node3D, lo: float, hi: float, mid: float, edge: float, choice: int, seed_id: int, signed: bool) -> void:
	var long := hi-lo>=16
	var busy: Array[Vector2] = [Vector2(lo+0.8,lo+3.2)]
	if signed: busy.append(Vector2(hi-3,hi-1))
	if long:
		match choice:
			0: busy.append(Vector2(minf(hi-5.6,mid+10.5)-4,minf(hi-5.6,mid+10.5)+4))
			1,2: busy.append(Vector2(mid-2.4,mid+2.4))
			_: busy.append(Vector2(mid-3.6,mid+3.6))
	var kiosk := false
	var x := lo+5.5
	var k := 0
	while x<hi-2:
		var free := true
		for r in busy:
			if x>r.x-1.2 and x<r.y+1.2: free = false
		if free:
			var roll := absi(hash(seed_id*31+k))%100
			if roll<30: _prop(root,"长椅",Vector3(x,0.06,edge+3.55))
			elif roll<58: _prop(root,"花箱",Vector3(x,0.06,edge+3.5))
			elif roll<70:
				var board := _prop(root,"灯箱",Vector3(x,0.06,edge+3.6),PI/2)
				_label(board,SLOGANS[(seed_id+k)%SLOGANS.size()],Vector3(0,1.6,-0.12),0.2).visibility_range_end = 60
			elif roll<77: _label(_prop(root,"邮筒",Vector3(x,0.06,edge+3.6)),"邮政",Vector3(0,0.64,-0.23),0.14).visibility_range_end = 40
			elif roll<84 and not kiosk and hi-x>4:
				kiosk = true
				var stand := _prop(root,"报刊亭",Vector3(x+0.6,0.06,edge+3.55))
				_label(stand,"报刊",Vector3(0,2.1,-0.83),0.32)
				x += 2
		x += 6.5
		k += 1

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
	if absf(p.y+0.286*p.x)<32 and absf(p.x)<720 and absf(d.x)>0.9: title = "新华大街"
	if absf(p.x-p.y*(0.39 if p.y>0 else 0.27))<35 and absf(p.y)<520 and absf(d.y)>0.9: title = "锡林郭勒北路"
	_label(signpost,title,Vector3(0,2.77,-0.14),minf(0.46,3.48/title.length()))
	var city := _label(signpost,"ᠬᠥᠬᠡᠬᠣᠲᠠ    呼和浩特",Vector3(0,3.27,-0.14),0.3)
	city.font = mongol

func _window(parent: Node3D, pos: Vector3, index: int, yaw := 0.0) -> void:
	var key: String = Models.SHOPS[index%Models.SHOPS.size()]
	var shop := _put(parent,key,pos,yaw)
	_label(shop,key,Vector3(0,3.21,-0.385),0.66)
	# 吃食铺子门口撑一把遮阳伞，摆两只凳子。
	if key in ["青城烧麦","草原奶食","焙子铺"] and index%2==0: _prop(shop,"外摆",Vector3(2.95,0,-2.75))
	_label(shop,"营业中",Vector3(2.22,1.5,-Models.WINDOW_DEPTH-0.06),0.26)
	_label(shop,"今日特惠",Vector3(-2.22,1.5,-Models.WINDOW_DEPTH-0.06),0.21)
	# 橱窗挑在人行道上，得能挡住人；中间的门口留空。
	var body := StaticBody3D.new()
	for side in [-1,1]:
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3(2.5,2.7,Models.WINDOW_DEPTH)
		shape.position = Vector3(side*2.24,1.35,-Models.WINDOW_DEPTH/2)
		body.add_child(shape)
	shop.add_child(body)

func _frontage(root: Node3D, p: Vector2, d: Vector2, mid: float, edge: float, choice: int, seed_id: int, near: Array[int]) -> void:
	var city: City = flow.world.city
	var cell := Vector2i((p/City.CELL).floor())
	var vacant := true
	var residential := false
	var space := true
	var shop_center := p-d.orthogonal()*5
	for x in range(cell.x-1,cell.x+2):
		for z in range(cell.y-1,cell.y+2):
			var k := Vector2i(x,z)
			for u in 2:
				for v in 2: city._sort(Vector2i((Vector2(k+Vector2i(u,v))*City.CELL/city.chunk).floor()))
			for ref in city._grid.get(k,[]):
				var box: PackedFloat32Array = city.boxes[ref[0]]
				var i: int = ref[1]
				var center := Vector2(box[i],box[i+1])
				var local := (p-center).rotated(box[i+4]).abs()-Vector2(box[i+2],box[i+3])
				if local.x<8.5 and local.y<8.5: vacant = false
				var dist := (shop_center-center).rotated(box[i+4]).abs()-Vector2(box[i+2],box[i+3])
				if dist.x<8 and dist.y<8: space = false
				if center.distance_to(p)<52 and box[i+6]>16: residential = true
				if box[i+2]<12 or box[i+3]<5.99 or box[i+3]>8.51 or box[i+5]>0.1: continue
				var axis := Vector2.from_angle(-box[i+4])
				if absf(axis.dot(d))<0.9999: continue
				var front := center+d.orthogonal()*box[i+3]
				var dz := (p-front).dot(d.orthogonal())
				var dx := (front-p).dot(d)
				if absf(dz-4)>0.24 or absf(dx)>box[i+2]-3.6: continue
				_window(root,Vector3(mid,0,edge+5.5+dz),seed_id,-d.angle_to(axis if axis.dot(d)>0 else -axis))
				return
	if not vacant: return
	# 只在市中心商业走廊的空地补独立商铺，保留广场和地铁出入口。
	if space and choice<=2 and absf(p.x)<1900 and absf(p.y+p.x*0.286)<120:
		var plaza := (city.get_node("进城的地方") as Node3D).transform*Vector3(0,0,-40)
		if shop_center.distance_to(Vector2(plaza.x,plaza.z))<108: return
		for e in near:
			var q := Geometry2D.get_closest_point_to_segment(shop_center+base,flow._start(e),flow._start(e+1))
			if (shop_center+base).distance_to(q)<net.widths[e>>1]/2+8: return
		var block := _put(root,"商铺",Vector3(mid,0,edge+8))
		_window(block,Vector3(-3.5,0,0),seed_id/6)
		_window(block,Vector3(3.5,0,0),seed_id/6+1)
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(14,4,5.2)
		shape.shape = box
		shape.position = Vector3(0,2,2.4)
		body.add_child(shape)
		block.add_child(body)
	if choice==5 and residential:
		var gate := _put(root,"小区",Vector3(mid,0,edge+5.4))
		_label(gate,"门卫",Vector3(4.48,2.73,0.12),0.26)
	elif choice in [3,4]:
		_put(root,"停车位",Vector3(mid,0,edge+5.66))
		var taxi := seed_id%4==0
		var car := _put(root,"出租车" if taxi else "轿车",Vector3(mid,0.02,edge+5.66),-PI/2)
		if taxi:
			var lamp := _put(car,"顶灯",Vector3(0,1.49,0))
			_label(lamp,"TAXI",Vector3(0,0.12,-0.13),0.19).modulate = Models.DARK

