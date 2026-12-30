extends Node3D
## 月城公园和大墨河滨河公园：步道、栈道、亭子、灯、长椅、湖岸、柳树、花丛。造型在 公园造型.gd，这里管摆在哪、能坐、夜里点灯。
## 小区里的公园（小区.gd）只借它的 seat_at 来坐长椅。
## 坐标是市区坐标，节点放在市区原点。名叫“街景”的网格和亭子会被 草甸.gd 拿去避让，不在上面长草。
const Make := preload("res://脚本/公园造型.gd")
const Spot := preload("res://脚本/人生互动.gd")
const Glow := preload("res://脚本/园灯.gd")
const PAVE := Color("a8957a")
const EDGE := Color("8f8a80")
## 园里三片湖的岸线（OpenStreetMap，和 工具/数据/市区.json 的 lakes 相同，去掉了小回弯）
const LAKES := [
	[-126,1698,-132,1701,-141,1713,-135,1732,-120,1736,-102,1726,-84,1705,-63,1694,-49,1682,-34,1672,-40,1595,-44,1567,-48,1560,-62,1557,-77,1564,-94,1577,-95,1594,-113,1601,-124,1612,-144,1611,-156,1615,-153,1625,-143,1645,-132,1661,-128,1686,-123,1692],
	[-152,1756,-227,1769,-234,1773,-240,1790,-241,1803,-239,1813,-235,1822,-226,1830,-218,1833,-204,1833,-156,1818,-130,1812,-125,1806,-123,1798,-127,1770,-133,1762,-140,1758],
	[-70,1113,-147,1154,-192,1175,-225,1193,-259,1208,-278,1218,-278,1229,-259,1248,-236,1283,-227,1302,-217,1314,-209,1321,-200,1323,-182,1318,-161,1315,-151,1317,-139,1328,-125,1351,-116,1360,-109,1360,-103,1357,-99,1345,-88,1283,-81,1278,-73,1278,-71,1290,-101,1420,-96,1441,-83,1445,46,1410,60,1417,67,1416,67,1399,75,1384,52,1372,49,1363,48,1359,53,1361,56,1366,61,1374,68,1375,71,1370,64,1365,60,1357,63,1347,54,1345,59,1340,70,1339,74,1335,65,1317,55,1287,59,1261,69,1229,65,1200,42,1148,14,1104,-7,1087,-40,1091,-54,1103]]
const LOOP := [Vector2(-277,1188),Vector2(-308,1240),Vector2(-230,1360),Vector2(-154,1430),Vector2(-68,1415),Vector2(119,1365),Vector2(78,1190),Vector2(-52,1101),Vector2(-277,1188)]
const SOUTH := [Vector2(-154,1430),Vector2(-119,1510),Vector2(-252,1653),Vector2(-279,1710),Vector2(-292,1840),Vector2(-209,1910),Vector2(52,1850),Vector2(99,1710),Vector2(115,1532),Vector2(119,1365)]
## 亭子：[位置, 哪几面敞开, 转角]。敞开的面对着步道，柱子不能立在路当中
const PAVILIONS := [[Vector2(-230,1360),[0,3],PI/6],[Vector2(99,1710),[0,3],0.0],[Vector2(-292,1840),[1,3],0.0]]
const WHEEL := Vector2(-119,1901)
const BANK := [Vector2(-517,10213),Vector2(-13,10017),Vector2(447,9887),Vector2(570,9825),Vector2(833,9753),Vector2(970,9761)]
const BRIDGE := Transform3D(Basis(Vector3(0.9624252,0,-0.2715470),Vector3.UP,Vector3(0.2715470,0,0.9624252)),Vector3(358,0,9912))

var city: City
var lakes: Array[PackedVector2Array] = []
var _batches := {}   # [种类, 大格] -> 位置
var _lamps := PackedVector3Array()
var _body: StaticBody3D
var _rng := RandomNumberGenerator.new()
var _seat := Vector3.INF
var _seat_yaw := 0.0

func start(parent: City, title: String) -> void:
	city = parent
	name = title
	city.add_child(self)
	_rng.seed = 1931
	_body = StaticBody3D.new()
	_body.name = "碰撞"
	add_child(_body)

func _ready() -> void: set_physics_process(false)   # 坐下以后才用得着

# ───────── 月城公园 ─────────
func lake() -> void:
	for q in LAKES:
		var poly := PackedVector2Array()
		for i in range(0,q.size(),2): poly.append(Vector2(q[i],q[i+1]))
		lakes.append(poly)
	var keep := PAVILIONS.map(func(q: Array) -> Vector2: return q[0])
	var loop := Make.smooth(LOOP,true,3.0,keep)
	var south := Make.smooth(SOUTH,false,3.0,keep)
	var s := Shaper.new()
	_walk(s,loop,true,2.8,0.085,south,2.3)
	_walk(s,south,false,2.3,0.075,loop,2.8)
	_shore(s,[loop,south])
	s.at(WHEEL.x,0,WHEEL.y)
	Make.wheel(s)
	s.pop()
	add_child(s.build("街景"))
	for q in PAVILIONS:
		var p := Shaper.new()
		p.at(0,0,0,q[2])
		Make.pavilion(p,3.3,q[1])
		p.pop()
		var node := p.build("亭子")
		node.position = Vector3(q[0].x,0,q[0].y)
		add_child(node)
		_plinth(node.position,4.35,q[2])
		for k in 6: if not k in q[1]:
			var d := Vector3(sin(k*PI/3+q[2]),0,cos(k*PI/3+q[2]))
			seat_at(node.position+d*2.62+Vector3.UP*0.72,-d,Vector3(1.6,0.8,1.6),"在亭子里坐会儿")
		_lamps.append(node.position+Vector3.UP*2.5)
	_furnish(loop,2.8)
	_furnish(south,2.3)
	_plant([loop,south])
	_finish()

func _wet(p: Vector2) -> bool:
	return lakes.any(func(q: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(p,q))

static func _away(p: Vector2, line: PackedVector2Array) -> float:
	var best := INF
	for i in line.size()-1: best = minf(best,p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,line[i],line[i+1])))
	return sqrt(best)

## 一条步道：路面、两条深色收边、路缘石；过水的地方是木栈道。other 是会和它相接的另一条
func _walk(s: Shaper, line: PackedVector2Array, closed: bool, w: float, y: float, other: PackedVector2Array, wide: float) -> void:
	var side := Make.sides_of(line,closed)
	var wet := []
	for i in line.size()-1:
		var m := (line[i]+line[i+1])/2
		wet.append(_wet(m) or _wet(m+side[i]*w) or _wet(m-side[i]*w))
	# 岸边两头各多铺一段，栈道搭到地上
	var deck := []
	for i in wet.size(): deck.append(wet[i] or (i>0 and wet[i-1]) or (i<wet.size()-1 and wet[i+1]))
	var dry := func(i: int, _a: float) -> bool: return deck[i]
	Make.ribbon(s,line,side,-w+0.42,w-0.42,y,Shaper.SLAB,PAVE,dry)
	for k: float in [-1.0,1.0]: Make.ribbon(s,line,side,k*w-(0.42 if k>0 else 0.0),k*w+(0.42 if k<0 else 0.0),y,Shaper.SLAB,Color("6d675e"),dry)
	var joined := func(i: int, a: float) -> bool: return deck[i] or _away((line[i]+line[i+1])/2+side[i]*a,other)<wide
	for k: float in [-1.0,1.0]: Make.kerb(s,line,side,k*(w+0.07),0.14,y+0.055,EDGE,joined)
	Make.ribbon(s,line,side,-w,w,y+0.05,Shaper.PLANK,Color("8c6a49"),func(i: int, _a: float) -> bool: return not deck[i])
	for i in deck.size():
		if not deck[i]: continue
		for k: float in [-1.0,1.0]:
			var a := line[i]+side[i]*k*(w-0.08)
			var b := line[i+1]+side[i+1]*k*(w-0.08)
			var n := side[i].normalized()*k
			s.quad(Vector3(a.x,-0.3,a.y),Vector3(b.x,-0.3,b.y),Vector3(b.x,y+0.05,b.y),Vector3(a.x,y+0.05,a.y),Vector3(n.x,0,n.y),Shaper.WOOD,Color("6f5238"))
			if _away((a+b)/2,other)>wide+0.3: Make.rail(s,Vector3(a.x,y+0.05,a.y),Vector3(b.x,y+0.05,b.y))
	# 路面上本来随手撒了树，收走
	for i in line.size()-1:
		city.clear_props(PackedVector2Array([line[i]+side[i]*(w+0.9),line[i+1]+side[i+1]*(w+0.9),line[i+1]-side[i+1]*(w+0.9),line[i]-side[i]*(w+0.9)]))

## 湖岸：一道石头压顶，外面堆着大小石头；步道跨过去的地方断开
func _shore(s: Shaper, walks: Array) -> void:
	for poly in lakes:
		for i in poly.size():
			var a := poly[i]
			var b := poly[(i+1)%poly.size()]
			var l := a.distance_to(b)
			var d := (b-a)/l
			var n := d.orthogonal()
			if _wet((a+b)/2+n*0.6): n = -n
			var parts := maxi(1,roundi(l/2.4))
			for k in parts:
				var p := a.lerp(b,(k+0.5)/parts)
				if walks.any(func(q: PackedVector2Array) -> bool: return _away(p,q)<3.6): continue
				var h := l/parts/2
				s.push(Transform3D(Basis(Vector3(d.x,0,d.y),Vector3.UP,Vector3(d.x,0,d.y).cross(Vector3.UP)),Vector3(p.x,0,p.y)))
				var up := 0.17+_rng.randf()*0.05
				s.box(-h+0.012,-0.4,-0.26,h-0.012,up,0.26,Shaper.CONCRETE,s.vary(Color("7f7a6f"),0.12))
				s.pop()
				if _rng.randf()<0.62:
					var o := p-n*_rng.randf_range(0.25,1.1)+d*_rng.randf_range(-1,1)
					var size := _rng.randf_range(0.35,1.0)
					_put("石头%d"%_rng.randi_range(0,2),Transform3D(Basis(Vector3.UP,_rng.randf()*TAU).scaled(Vector3(size,size*_rng.randf_range(0.6,1.0),size)),Vector3(o.x,0.02,o.y)))

## 沿路摆灯、长椅、垃圾桶。灯隔 24 米一盏，左右交替，和路面着色器画的光斑对得上
func _furnish(line: PackedVector2Array, w: float) -> void:
	var side := Make.sides_of(line,false)
	var d := 12.0
	var next := 24.0
	var n := 0
	for i in line.size()-1:
		var l := line[i].distance_to(line[i+1])
		while next<=d+l:
			var p := line[i].lerp(line[i+1],(next-d)/l)
			var k := 1.0 if n%2 else -1.0
			var out := side[i].normalized()*k
			var along := (line[i+1]-line[i])/l
			next += Make.LAMP_GAP
			n += 1
			var at := p+out*(w+0.5)
			if _taken(p,5.2): continue
			var wet := _wet(at) or _wet(p)
			if wet: at = p+out*(w-0.3)
			_lamp(at)
			if wet or n%2: continue
			var b := p+out*(w+0.75)+along*3.2
			if not _wet(b) and not _wet(b+out*1.0): _bench(b,-out)
			if n%4==0:
				b = p+out*(w+0.6)-along*1.6
				_put("垃圾桶",Transform3D(Basis(Vector3.UP,atan2(-out.x,-out.y)),Vector3(b.x,0,b.y)))
				_block(Vector3(b.x,0.46,b.y),Vector3(1.1,0.92,0.5),atan2(-out.x,-out.y))
		d += l

func _taken(p: Vector2, r: float) -> bool:
	for site in preload("res://脚本/城市公厕.gd").SITES.values():
		if p.distance_to(Vector2(site[0].x,site[0].z))<r+2.5: return true
	if p.distance_to(preload("res://脚本/场地维护.gd").PARK_AT)<r+6.0: return true # 为月城公园维护班房和花床预留
	if absf((BRIDGE.affine_inverse()*Vector3(p.x,0,p.y)).x)<9 and p.y>9000: return true   # 桥头
	return PAVILIONS.any(func(q: Array) -> bool: return p.distance_to(q[0])<r)

func _lamp(p: Vector2) -> void:
	city.clear_props(PackedVector2Array([p+Vector2(-1.2,-1.2),p+Vector2(1.2,-1.2),p+Vector2(1.2,1.2),p+Vector2(-1.2,1.2)]))
	_put("灯",Transform3D(Basis.IDENTITY,Vector3(p.x,0,p.y)))
	_block(Vector3(p.x,1.5,p.y),Vector3(0.24,3.0,0.24),0)
	_lamps.append(Vector3(p.x,Make.LAMP_Y,p.y))

## face 是坐着朝哪边
func _bench(p: Vector2, face: Vector2) -> void:
	city.clear_props(PackedVector2Array([p+Vector2(-1.6,-1.6),p+Vector2(1.6,-1.6),p+Vector2(1.6,1.6),p+Vector2(-1.6,1.6)]))
	var yaw := atan2(face.x,face.y)
	_put("长椅",Transform3D(Basis(Vector3.UP,yaw),Vector3(p.x,0,p.y)))
	_block(Vector3(p.x,0.21,p.y),Vector3(1.84,0.42,0.52),yaw)
	seat_at(Vector3(p.x,0.42,p.y),Vector3(face.x,0,face.y),Vector3(1.5,0.95,1.5),"在长椅上坐会儿")

## 岸边的柳树、路边和亭子边的花丛
func _plant(walks: Array) -> void:
	for poly in lakes:
		var wait := 9.0
		for i in poly.size():
			var a := poly[i]
			var b := poly[(i+1)%poly.size()]
			var l := a.distance_to(b)
			var n := ((b-a)/l).orthogonal()
			if _wet((a+b)/2+n*0.6): n = -n
			var t := wait
			while t<l:
				var p := a.lerp(b,t/l)+n*_rng.randf_range(3.2,5.5)
				t += _rng.randf_range(17,34)
				if _wet(p) or _taken(p,9.0) or p.distance_to(WHEEL)<15 or walks.any(func(q: PackedVector2Array) -> bool: return _away(p,q)<4.6): continue
				city.clear_props(PackedVector2Array([p+Vector2(-4,-4),p+Vector2(4,-4),p+Vector2(4,4),p+Vector2(-4,4)]))
				var size := _rng.randf_range(1.0,1.45)
				var tree := Transform3D(Basis(Vector3.UP,_rng.randf()*TAU).scaled(Vector3.ONE*size),Vector3(p.x,0,p.y))
				_put("柳",tree)
				_put("柳远",tree)
				_put("柳影",tree)
				_block(Vector3(p.x,1.2,p.y),Vector3(0.5,2.4,0.5),0)
			wait = maxf(2.0,t-l)
	for line: PackedVector2Array in walks:
		var side := Make.sides_of(line,false)
		for i in range(4,line.size()-4,9):
			var k := 1.0 if (i/9)%2 else -1.0
			var kind := _rng.randi_range(0,3)
			for j in _rng.randi_range(3,6):
				var p := line[i]+side[i]*k*(4.0+_rng.randf()*1.6)+(line[i+1]-line[i]).normalized()*(j*0.85-2.0)
				if _wet(p) or _wet(p+side[i]*k) or _taken(p,5.6) or walks.any(func(q: PackedVector2Array) -> bool: return _away(p,q)<3.5): continue
				_shrub(p,kind)
	for q in PAVILIONS:
		for k in 6:
			if k in q[1]: continue
			for j in 4:
				var a: float = k*PI/3+q[2]+(j-1.5)*0.2
				var p: Vector2 = q[0]+Vector2(sin(a),cos(a))*_rng.randf_range(4.75,5.5)
				if walks.all(func(w: PackedVector2Array) -> bool: return _away(p,w)>3.4): _shrub(p,k%4)

func _shrub(p: Vector2, kind: int) -> void:
	var size := _rng.randf_range(0.8,1.25)
	var t := Transform3D(Basis(Vector3.UP,_rng.randf()*TAU).scaled(Vector3(size,size*_rng.randf_range(0.85,1.1),size)),Vector3(p.x,0,p.y))
	_put("花丛%d"%kind,t)
	_put("花丛影",t)

# ───────── 滨河 ─────────
func river() -> void:
	var s := Shaper.new()
	var tracks: Array[PackedVector2Array] = []
	for k: float in [-1.0,1.0]:
		var line := Make.smooth(BANK.map(func(p: Vector2) -> Vector2: return p+Vector2(0,42*k)),false,8.0)
		var side := Make.sides_of(line,false)
		var none := func(_i: int, _a: float) -> bool: return false
		Make.ribbon(s,line,side,-3.4,3.4,0.085,Shaper.TRACK,Color("7b3a2f"))
		for a: float in [-3.18,3.18]: Make.ribbon(s,line,side,a-0.05,a+0.05,0.10,Shaper.PAINT,Color("d6d2c6"))
		Make.ribbon(s,line,side,-0.05,0.05,0.10,Shaper.PAINT,Color("d6d2c6"),func(i: int, _a: float) -> bool: return i%2==0)
		for a: float in [-3.48,3.48]: Make.kerb(s,line,side,a,0.16,0.13,EDGE,none)
		_furnish(line,3.4)
		tracks.append(line)
	s.push(BRIDGE)
	s.solid_box(-2.7,-0.18,-47,2.7,0.18,47,Shaper.PLANK,Color("8c6a49"))
	for x: float in [-2.76,2.76]:
		s.box(x-0.08,-0.42,-47,x+0.08,0.24,47,Shaper.PAINT,Color("4b5358"))
		for i in 47:   # 两头横穿跑道的地方不设栏杆
			var m := BRIDGE*Vector3(x,0,-46+i*2)
			if tracks.all(func(q: PackedVector2Array) -> bool: return _away(Vector2(m.x,m.z),q)>4.6): Make.rail(s,Vector3(x*0.955,0.18,-47+i*2),Vector3(x*0.955,0.18,-45+i*2))
	for i in 12:   # 桥墩和横梁
		var z := -44.0+i*8
		s.box(-2.9,-0.62,z-0.18,2.9,-0.2,z+0.18,Shaper.CONCRETE,Make.STONE)
		for x: float in [-1.9,1.9]: s.tube(Vector3(x,-4,z),Vector3(x,-0.6,z),0.24,0.24,12,Shaper.CONCRETE,Make.STONE)
	s.pop()
	for i in 6:
		for x: float in [-2.45,2.45] if i%2 else [2.45]:
			var p := BRIDGE*Vector3(x,0.18,-30+i*12)
			_put("灯",Transform3D(Basis.IDENTITY,p))
			_lamps.append(p+Vector3.UP*Make.LAMP_Y)
	add_child(s.build("街景"))
	_finish()

# ───────── 摆东西 ─────────
func _put(kind: String, t: Transform3D) -> void:
	var cell := 12.0 if kind.begins_with("柳") else 90.0   # 柳树一棵一批，好按远近换细的粗的
	var c := Vector2i((Vector2(t.origin.x,t.origin.z)/cell).floor())
	_batches.get_or_add([kind,c],[]).append(t)

func _block(at: Vector3, size: Vector3, yaw: float) -> void:
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.transform = Transform3D(Basis(Vector3.UP,yaw),at)
	_body.add_child(cs)

## 亭子台基的碰撞是个矮锥台，边上是缓坡，直接走得上去
func _plinth(at: Vector3, r: float, yaw: float) -> void:
	var points := PackedVector3Array()
	for k in 6:
		var d := Vector3(sin((k+0.5)*PI/3+yaw),0,cos((k+0.5)*PI/3+yaw))
		points.append(d*(r+0.25))
		points.append(d*(r-0.4)+Vector3.UP*0.3)
	var cs := CollisionShape3D.new()
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	cs.shape = shape
	cs.position = at
	_body.add_child(cs)

static func model(kind: String) -> Mesh:
	var s := Shaper.new(absi(hash(kind)))
	match kind:
		"灯": Make.lamp(s)
		"长椅": Make.bench(s)
		"垃圾桶": Make.bin(s)
		"柳": Make.willow(s,330)
		"柳远": Make.willow(s,95,3.0)
		"花丛影": s.ell(Vector3(0,0.32,0),Vector3(0.46,0.36,0.46),8,5,Shaper.LEAF,Color.WHITE)
		"花丛0": Make.shrub(s,0.55,0.75,Color("557d3a"),260)
		"花丛1": Make.shrub(s,0.50,0.62,Color("4a7336"),230,Color("d0486c"))
		"花丛2": Make.shrub(s,0.48,0.85,Color("5d8140"),230,Color("e8e2ea"))
		"花丛3": Make.shrub(s,0.52,0.58,Color("6d8a3c"),230,Color("e0a92f"))
		_: Make.rock(s,Vector3.ZERO,Vector3(0.62,0.42,0.5),Color("77726a"),kind.hash(),12,7)
	return s.mesh()

func _finish() -> void:
	var meshes := {}
	for key in _batches:
		var kind: String = key[0]
		var from := "柳远" if kind=="柳影" else kind
		if not meshes.has(from): meshes[from] = model(from)
		var list: Array = _batches[key]
		var cell := 12.0 if kind.begins_with("柳") else 90.0
		var middle := Vector3((key[1].x+0.5)*cell,0,(key[1].y+0.5)*cell)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[from]
		mm.instance_count = list.size()
		for i in list.size(): mm.set_instance_transform(i,Transform3D(list[i].basis,list[i].origin-middle))
		var mi := MultiMeshInstance3D.new()
		mi.name = kind
		mi.multimesh = mm
		mi.position = middle
		var small := kind.begins_with("花丛") or kind.begins_with("石头")
		mi.visibility_range_end = 150.0 if small else 260.0
		if small or kind in ["柳","柳远"]: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if kind in ["柳影","花丛影"]: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY   # 影子用省面的投
		if kind=="柳": mi.visibility_range_end = 48.0
		if kind=="柳远":
			mi.visibility_range_begin = 48.0
			mi.visibility_range_end = 520.0
		if kind=="柳影": mi.visibility_range_end = 160.0
		add_child(mi,true)
	_batches.clear()
	var glow := Glow.new()
	glow.setup(city,_lamps)
	add_child(glow)

# ───────── 坐下 ─────────
func seat_at(at: Vector3, face: Vector3, extent: Vector3, words: String) -> void:
	Spot.make(self,at-Vector3.UP*0.42,extent,words,sit.bind(at,atan2(-face.x,-face.z)))

func sit(at: Vector3, yaw: float) -> void:
	var player := city.travel.player
	if player.locked or player.held or player.riding: return
	_seat = at
	_seat_yaw = yaw
	player.held = true
	player.velocity = Vector3.ZERO
	player.sunk = player._cam_y*0.53-0.45
	player.look_to(global_rotation.y+yaw,0)
	set_physics_process(true)

func stand() -> void:
	if not _seat.is_finite(): return
	var player := city.travel.player
	player.global_position = to_global(_seat-Vector3.UP*0.3+Vector3(-sin(_seat_yaw),0,-cos(_seat_yaw))*0.8)
	player.held = false
	player.sunk = 0.0
	_seat = Vector3.INF
	player.hint.emit("")
	set_physics_process(false)

func _physics_process(dt: float) -> void:
	var player := city.travel.player
	if player.locked or not city.travel.in_city or player._key(KEY_W)+player._key(KEY_S)+player._key(KEY_A)+player._key(KEY_D)+player._key(KEY_SPACE)>0: stand()
	else:
		player.carried(to_global(_seat+Vector3.UP*player._cam_y*0.47),0.0,dt)
		player.hint.emit("迈一步就起身")
