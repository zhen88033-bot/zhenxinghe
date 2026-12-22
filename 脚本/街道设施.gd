extends Node3D
## 随街上节点一起换原点。按有向边保留近处设施，所有距离都是米。
const Models := preload("res://脚本/街边造型.gd")
const Network := preload("res://脚本/路网.gd")
const STOP := 14.0
const COLORS := [Color("41ff89"),Color("ffce32"),Color("ff392f")]
var models := Models.new()
var flow: Node3D
var net: Network
var gates := {}
var active := {}
var lights := {}
var elapsed := 0.0
var last := Vector2.INF
var base: Vector2
var mongol := SystemFont.new()

func setup(owner_flow: Node3D, entrances: Dictionary) -> void:
	flow = owner_flow
	net = flow.net
	gates = entrances
	var origin: Vector3 = flow.world.city.position
	base = Vector2(origin.x,origin.z)
	mongol.font_names = PackedStringArray(["Mongolian Baiti","Noto Sans Mongolian"])
	name = "街道设施"
	flow.add_child(self)

func _junction(id: int) -> bool:
	var e: int = flow.first[id]
	var count := 0
	while e >= 0:
		if net.widths[e>>1] >= 5.5 and flow.levels[e>>1][e%2] < 0.2: count += 1
		e = flow.following[e]
	return count >= 3

func phase(axis: int) -> int:
	return (floori(elapsed)+axis*24)%48

func stop_gap(e: int, along: float) -> float:
	if not lights.has(e): return INF
	var l: Dictionary = lights[e]
	var gap: float = l.line-along
	if gap < 0 or phase(l.axis)<21: return INF
	return gap

func _tick() -> void:
	for l: Dictionary in lights.values():
		var t := phase(l.axis)
		var state := 0 if t<21 else 1 if t<24 else 2
		l.bulb.position.z = -4.52+state*0.49
		l.bulb.modulate = COLORS[state]
		l.timer.modulate = COLORS[state]
		l.timer.text = "%02d" % ([21,24,48][state]-t)

func update(center: Vector2, dt: float) -> void:
	if not flow.world.in_city or flow.world.player.global_position.y > 110:
		if not active.is_empty(): _prune({})
		last = Vector2.INF
		return
	var second := floori(elapsed)
	elapsed += dt
	if last.distance_squared_to(center)<144:
		if floori(elapsed)!=second: _tick()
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
				if (flow.kinds[i]&7) not in [2,3,4] or net.widths[i]<5.5: continue
				var levels: Vector2 = flow.levels[i]
				if levels.x>0.15 or levels.y>0.15: continue
				var b: Vector2 = flow._start(e+1)
				if a.distance_to(b)<5 or center.distance_to((a+b)*0.5)>178: continue
				wanted[e] = true
				if not (flow.kinds[i]&8): wanted[e+1] = true
	_prune(wanted)
	for e: int in wanted:
		if not active.has(e): _build(e,near)
	_tick()

func _prune(wanted: Dictionary) -> void:
	for e in active.keys():
		if wanted.has(e): continue
		active[e].queue_free()
		active.erase(e)
		lights.erase(e)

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

func _cross(root: Node3D, e: int, length: float, w: float, one: bool, incoming: bool) -> void:
	# 斑马线横跨整幅路，双向道路的停止线只画来车半幅。
	var key := str([w,one,incoming])
	if not models.cache.has(key):
		var s := Shaper.new()
		for i in floori(w/0.85):
			var z := w/2-0.16-i*0.85
			s.box(9.2,0.012,z-0.43,12.8,0.023,z,Shaper.PLAIN,Models.WHITE)
		if incoming: s.box(8,0.013,-w/2 if one else 0,8.38,0.024,w/2,Shaper.PLAIN,Models.WHITE)
		models.cache[key] = s.mesh()
	if incoming:
		var pole := _put(root,"信号",Vector3(length-8.6,0,w/2+0.54))
		var d: Vector2 = flow._direction(e)
		lights[e] = {axis=int(absf(d.x)<absf(d.y)),line=length-STOP-2.35,
			bulb=_label(pole,"●",Vector3(-0.29,5.68,-4.52),0.46,-PI/2),
			timer=_label(pole,"",Vector3(-0.29,5.68,-2.78),0.69,-PI/2)}
	var paint := MeshInstance3D.new()
	paint.mesh = models.cache[key]
	paint.position.x = (length-22) if incoming else 0.0
	root.add_child(paint)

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
	var start := _junction(net.edges[e])
	var end := _junction(net.edges[e^1])
	var lo := 8.0 if start else 0.0
	var hi := length-(8.0 if end else 0.0)
	if hi-lo<2: return
	if length >= (30 if start and end else 19):
		if end: _cross(root,e,length,w,one,true)
		if start and one: _cross(root,e,length,w,one,false)
		# 斑马线口的路沿立一排石墩，挡车不挡人。
		for x in ([9.4] if start else [])+([length-9.4] if end else []):
			for k in 3: _prop(root,"石墩",Vector3(x+k*1.6*signf(length*0.5-x),0,w/2+0.35))
	var edge := w/2
	var walk := _put(root,"步道",Vector3(lo,0,edge))
	walk.scale.x = hi-lo
	if start: lo += 7
	if end: hi -= 7
	if hi-lo<9: return
	var mid := (lo+hi)/2
	var seed_id := absi(hash(e))
	if e%2==0: _put(root,"井盖",Vector3(lo+2,0,edge-1.2))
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

