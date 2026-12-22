extends Node3D
## 小区、学校、医院、商场走近了才搭的细节：大门和起落杆、门卫、中心花园、停着的车、招牌、操场。
## 位置都来自 city.places（工具/城区规划.gd 烘焙时写进去），挂在市区下面，跟着原点走。
const Spot := preload("res://脚本/人生互动.gd")
const Actor := preload("res://脚本/旅人.gd")
const Models := preload("res://脚本/街景造型.gd")
const FONT := preload("res://资源/字体.tres")
const TILE := 200.0
const NEAR := 210.0
const FAR := 260.0
const STONE := Color("c9bfae")
const DARK := Color("3a4148")
const GOLD := Color("e6c37a")
const RED := Color("b3372c")
const GREEN := Color("3f7566")
const PAINTS := ["e9eae6","2b2f36","9aa1a7","2c4a78","9c2f33"]
## 哪些地方算哪种配套；门卫指路、店名都查这张表
const SERVE := {"学校":["小学","中学"], "医院":["医院"], "商场":["商场"], "公园":["公园"], "菜市场":["菜市场"], "幼儿园":["幼儿园"]}
var city: City
var say := Callable()
var _tiles := {}        # 大格 -> [第几处, …]
var _live := {}
var _bars := []         # [杆子, 大门]
var _meshes := {}
var _last := Vector2.INF
var _queue := []

func setup(parent: City) -> void:
	city = parent
	name = "小区"
	for i in city.places.size():
		var p: Dictionary = city.places[i]
		var k := Vector2i((at(p)/TILE).floor())
		_tiles.get_or_add(k,[]).append(i)
	city.add_child(self)

static func at(p: Dictionary) -> Vector2:
	return Vector2(p.gx,p.gz) if p.has("gyaw") and p.k!="板楼" and p.k!="高层" else Vector2(p.x,p.z)

## 离 p 最近的一处配套：[距离, 那条记录]。kinds 是 places 里的 k
func nearest(p: Vector2, kinds: Array, reach := 1800.0) -> Array:
	var best := [reach,{}]
	var k := Vector2i((p/TILE).floor())
	var n := ceili(reach/TILE)
	for ring in n+1:
		if best[0]<(ring-1)*TILE: break
		for x in range(-ring,ring+1):
			for z in range(-ring,ring+1):
				if maxi(absi(x),absi(z))!=ring: continue
				for i in _tiles.get(k+Vector2i(x,z),[]):
					var q: Dictionary = city.places[i]
					if not q.k in kinds: continue
					var d := at(q).distance_to(p)
					if d<best[0]: best = [d,q]
	return best

## 从 a 沿 d 走，路边哪几段正对着大门、后门：[从, 到]。街道设施靠它让开门口
func openings(a: Vector2, d: Vector2, length: float, edge: float) -> Array[Vector2]:
	var r: Array[Vector2] = []
	var lo := Vector2i((a.min(a+d*length)/TILE).floor())-Vector2i.ONE
	var hi := Vector2i((a.max(a+d*length)/TILE).floor())+Vector2i.ONE
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			for i in _tiles.get(Vector2i(x,z),[]):
				var p: Dictionary = city.places[i]
				var half := 10.0 if p.k in ["小学","中学","医院"] else 6.0
				if p.has("gyaw") and not p.k in ["菜市场","卫生站"]: _opening(r,Vector2(p.gx,p.gz)-a,d,length,edge,half)
				if p.has("bx"): _opening(r,Vector2(p.bx,p.bz)-a,d,length,edge,5.0)
	return r

func _opening(r: Array[Vector2], v: Vector2, d: Vector2, length: float, edge: float, half: float) -> void:
	var x := v.dot(d)
	var z := v.dot(-d.orthogonal())-edge
	if z>2 and z<11 and x>-half and x<length+half: r.append(Vector2(x-half,x+half))

func follow(p: Vector3) -> void:
	var here := Vector2(p.x,p.z)
	for q in _bars:
		var gate: Node3D = q[1]
		var d := Vector2(gate.position.x,gate.position.z).distance_to(here)
		var angle := -1.35 if d<11 and absf(p.y)<6 else 0.0
		q[0].rotation.z = move_toward(q[0].rotation.z,angle,0.035)
	if not _queue.is_empty():
		var i: int = _queue.pop_front()
		if not _live.has(i): _live[i] = _build(city.places[i])
		return
	if here.distance_squared_to(_last)<100: return
	_last = here
	if p.y>200:
		clear()
		return
	for i in _live.keys():
		if at(city.places[i]).distance_to(here)<FAR: continue
		var node: Node3D = _live[i]
		_bars = _bars.filter(func(q: Array) -> bool: return not node.is_ancestor_of(q[0]))
		node.queue_free()
		_live.erase(i)
	var k := Vector2i((here/TILE).floor())
	var want := []
	for x in range(-2,3):
		for z in range(-2,3):
			for i in _tiles.get(k+Vector2i(x,z),[]):
				var d := at(city.places[i]).distance_to(here)
				if d<NEAR and not _live.has(i): want.append([d,i])
	want.sort()
	for q in want: _queue.append(q[1])  # 一帧搭一处，由近到远

func clear() -> void:
	for n in _live.values(): n.queue_free()
	_live.clear()
	_bars.clear()
	_queue.clear()

func _build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = p.n if p.n else p.k
	add_child(root)
	if p.has("quiet"): return root  # 早就盖好的，别处有模型
	if p.k!="商场" and p.has("park"): _cars(root,p)
	if p.k in ["商场"]: _mall(root,p)
	elif p.k in ["菜市场","卫生站"]: _board(root,p)
	elif p.has("gyaw"): _gate(root,p)
	if p.has("bx"): _back_gate(root,p)
	if p.k in ["板楼","高层"]: _garden(root,p)
	elif p.k=="公园": _pavilion(root,p)
	elif p.k in ["小学","中学"] and p.has("fx"): _field(root,p)
	return root

func _mesh(key: String, draw: Callable) -> Shaper:
	if not _meshes.has(key):
		var s := Shaper.new(absi(hash(key)))
		draw.call(s)
		_meshes[key] = [s,s.mesh()]
	return _meshes[key][0]

# 同一种东西共用网格，碰撞各做各的
func _model(parent: Node3D, key: String, draw: Callable, pos: Vector3, yaw := 0.0) -> MeshInstance3D:
	var s := _mesh(key,draw)
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes[key][1]
	mi.visibility_range_end = 260
	parent.add_child(mi)
	mi.position = pos
	mi.rotation.y = yaw
	if s.solids.is_empty(): return mi
	var body := StaticBody3D.new()
	for q in s.solids:
		var cs := CollisionShape3D.new()
		cs.shape = BoxShape3D.new()
		cs.shape.size = q[1].max(Vector3.ONE*0.01)
		cs.transform = q[0]
		body.add_child(cs)
	mi.add_child(body)
	return mi

func _label(parent: Node3D, words: String, pos: Vector3, h: float, color := GOLD, yaw := 0.0) -> Label3D:
	var l := Label3D.new()
	l.font = FONT
	l.text = words
	l.font_size = 64
	l.pixel_size = h/64
	l.outline_size = 5
	l.modulate = color
	l.double_sided = false
	l.position = pos
	l.rotation.y = yaw
	l.visibility_range_end = clampf(h*190,60,420)
	parent.add_child(l)
	return l

# ───────── 大门 ─────────
func _gate(root: Node3D, p: Dictionary) -> void:
	var gate := Node3D.new()
	gate.name = "大门"
	gate.position = Vector3(p.gx,0,p.gz)
	gate.rotation.y = p.gyaw
	root.add_child(gate)
	if p.k=="幼儿园":
		_model(gate,"园门",_arch.bind(3.0,3.3,Color("e2a13d"),false),Vector3.ZERO)
		_label(gate,p.n,Vector3(0,3.0,0.36),0.42,Color.WHITE)
		return
	var school: bool = p.k in ["小学","中学"]
	var half := 6.0 if school else (8.6 if p.k=="医院" else 4.0)
	var tone: Color = {"板楼":Color("b08d6e"),"高层":Color("cbbfa8"),"医院":Color("e8e6de"),"厂房":Color("8d9499")}.get(p.k,Color("a9543f"))
	_model(gate,"门%s"%p.k,_arch.bind(half,5.2 if half>5 else 4.6,tone,true),Vector3(0,0,-0.6))
	var y := 4.75 if half>5 else 4.15
	_label(gate,p.n,Vector3(0,y,-0.12),minf(0.8,half*1.7/p.n.length()),Color.WHITE if p.k=="医院" else GOLD)
	_label(gate,p.n,Vector3(0,y,-1.08),minf(0.8,half*1.7/p.n.length()),GOLD,PI)
	if school:
		_model(gate,"伸缩门",func(s: Shaper) -> void:  # 上学放学都开着，收在一边
			for i in 9: for k in 2: s.tube(Vector3(-5.6+i*0.22,0.1,-0.9+k*0.5),Vector3(-5.6+i*0.22,1.25,-0.4-k*0.5),0.02,0.02,6,Shaper.CHROME,Color("d5d8da"))
			s.col(-5.7,0,-1,-3.7,1.2,-0.3),Vector3.ZERO)
		return
	# 起落杆：人或车走近就抬起来，旁边一米宽的人行口一直能走
	var x := half-0.9
	_model(gate,"杆座",func(s: Shaper) -> void:
		s.solid_box(-0.16,0,-0.16,0.16,1.05,0.16,Shaper.METAL,Color("d9a53a")),Vector3(x,0,-1.9))
	var arm := _model(gate,"起落杆%d"%int(half),func(s: Shaper) -> void:
		for i in 12:
			var u := (half*2-3.4)/12.0
			s.box(-(i+1)*u,-0.05,-0.03,-i*u,0.05,0.03,Shaper.PAINT,RED if i%2 else Color.WHITE),Vector3(x,0.95,-1.68))
	_bars.append([arm,gate])
	_model(gate,"岗亭",_booth,Vector3(half-1.2,0,-4.2))
	_label(gate,"门卫",Vector3(half-1.2,2.38,-3.0),0.26,Color.WHITE)
	var guard := Actor.new()
	guard.gear = false
	guard.coat = Color("27364e")
	guard.pants = Color("20293a")
	guard.position = Vector3(half-2.5,0.08,-3.4)
	guard.rotation.y = PI
	gate.add_child(guard)
	for g: Node in guard.find_children("*","GeometryInstance3D",true,false): g.visibility_range_end = 70
	Spot.make(gate,guard.position,Vector3(0.9,1.9,0.9),"跟%s门卫打听附近" % p.n,_ask.bind(p))

func _ask(p: Dictionary) -> void:
	if not say.is_valid(): return
	var here := Vector2(p.gx,p.gz)
	var words := []
	for key in SERVE:
		var q := nearest(here,SERVE[key])
		if q[1].is_empty() or q[1]==p: continue
		var d: Vector2 = at(q[1])-here
		var side: String = ["东","东南","南","西南","西","西北","北","东北"][posmod(roundi(d.angle()/(PI/4)),8)]
		words.append("%s在%s边 %d 米" % [q[1].n,side,roundi(q[0]/10)*10])
	say.call("门卫：" + ("，".join(words) if words else "这一片刚建，配套还没跟上") + "。")

func _arch(s: Shaper, half: float, h: float, tone: Color, big: bool) -> void:
	for side: float in [-1.0,1.0]:
		var x := side*(half+0.25)
		s.solid_box(x-0.45,0,-0.4,x+0.45,h,0.4,Shaper.WALL_TILE,tone)
		s.box(x-0.52,0,-0.47,x+0.52,0.5,0.47,Shaper.CONCRETE,STONE)
		s.box(x-0.54,h,-0.5,x+0.54,h+0.22,0.5,Shaper.CONCRETE,STONE)
		if big:
			s.box(x-0.16,1.6,0.4,x+0.16,2.5,0.5,Shaper.METAL,DARK)
			s.box(x-0.12,1.66,0.5,x+0.12,2.44,0.52,Shaper.GLOW,Color("ffe2ae"))
	s.box(-half-0.3,h-0.95,-0.3,half+0.3,h-0.05,0.3,Shaper.PAINT,DARK if big else tone)
	s.box(-half-0.3,h-1.03,-0.34,half+0.3,h-0.95,0.34,Shaper.GLOSS,GOLD)
	s.col(-half,h-1,-0.3,half,h,0.3)

func _booth(s: Shaper) -> void:
	s.solid_box(-0.95,0,-1.1,0.95,0.9,1.1,Shaper.PAINT,Color("e6e4dc"))
	s.solid_box(-0.95,0.9,-1.1,0.95,2.15,1.1,Shaper.GLOSS,Color("5a7684"))
	s.box(-1.2,2.15,-1.35,1.2,2.6,1.35,Shaper.PAINT,Color("2f5573"))
	for x: float in [-0.95,0.87]: for z: float in [-1.1,1.02]: s.box(x,0.9,z,x+0.08,2.15,z+0.08,Shaper.METAL,Color.WHITE)

# 后门只走人
func _back_gate(root: Node3D, p: Dictionary) -> void:
	var gate := Node3D.new()
	gate.name = "后门"
	gate.position = Vector3(p.bx,0,p.bz)
	gate.rotation.y = p.byaw
	root.add_child(gate)
	_model(gate,"后门",_arch.bind(3.9,3.3,Color("b08d6e"),false),Vector3(0,0,-0.4))
	_label(gate,p.n+"  后门",Vector3(0,2.85,0),0.4,Color.WHITE)
	_model(gate,"石墩",func(s: Shaper) -> void:
		for x: float in [-1.6,0,1.6]: s.solid_box(x-0.14,0,-0.14,x+0.14,0.6,0.14,Shaper.CONCRETE,STONE),Vector3(0,0,0.4))

# ───────── 花园、操场、停车 ─────────
func _garden(root: Node3D, p: Dictionary) -> void:
	var yard := Node3D.new()
	yard.name = "中心花园"
	yard.position = Vector3(p.x,0,p.z)
	yard.rotation.y = p.yaw
	root.add_child(yard)
	var gx: float = p.hx*0.56
	var gz: float = p.hz*0.56
	_model(yard,"凉亭",_kiosk,Vector3(-gx,0,-gz))
	_model(yard,"滑梯",_slide,Vector3(gx,0,-gz))
	var gym := [preload("res://物件/漫步机.tscn"),preload("res://物件/单杠.tscn"),preload("res://物件/漫步机.tscn")]
	for i in gym.size():
		var tool: Node3D = gym[i].instantiate()
		tool.position = Vector3(-gx+(i-1)*2.9,0.05,gz)
		yard.add_child(tool)
	_model(yard,"花坛",_beds,Vector3(gx,0,gz))
	_model(yard,"分类垃圾桶",func(s: Shaper) -> void:
		for i in 4:
			s.solid_box(i*0.66,0.05,-0.27,i*0.66+0.58,0.98,0.27,Shaper.PAINT,[Color("2b6cb0"),Color("3d8b4f"),Color("a83232"),Color("5d6268")][i])
			s.box(i*0.66-0.02,0.98,-0.3,i*0.66+0.6,1.06,0.3,Shaper.PAINT,DARK),Vector3(4.6,0,-p.hz+1.2))
	_model(yard,"快递柜",func(s: Shaper) -> void:
		s.solid_box(-1.8,0.05,-0.3,1.8,2.0,0.3,Shaper.PAINT,Color("e8e3d6"))
		s.box(-1.95,2.0,-0.5,1.95,2.12,0.7,Shaper.METAL,GREEN)
		for i in 8: for j in 6: s.box(-1.74+i*0.44,0.14+j*0.3,0.3,-1.34+i*0.44,0.4+j*0.3,0.315,Shaper.GLOSS,GREEN if (i+j)%3 else Color("f4b942"))
		s.box(-0.24,1.0,0.315,0.24,1.5,0.33,Shaper.SCREEN,Color("7fc4d8")),Vector3(-6.4,0,-p.hz+1.0))
	_label(yard,"快递柜",Vector3(-6.4,2.3,-p.hz+1.6),0.24,Color.WHITE)
	# 楼号牌、告示栏
	_label(yard,p.n+"\n邻里守望   文明养犬",Vector3(-gx,2.62,-gz+2.75),0.2,Color.WHITE)

func _kiosk(s: Shaper) -> void:
	s.tube(Vector3.ZERO,Vector3.UP*0.22,2.9,2.9,6,Shaper.CONCRETE,STONE,true)
	for i in 6:
		var v := Vector3(2.4,0,0).rotated(Vector3.UP,i*PI/3)
		var w := Vector3(2.4,0,0).rotated(Vector3.UP,(i+1)*PI/3)
		s.solids.append([Transform3D(Basis.IDENTITY,v+Vector3.UP*1.4),Vector3(0.24,2.6,0.24)])
		s.tube(v+Vector3.UP*0.2,v+Vector3.UP*2.7,0.11,0.11,8,Shaper.WOOD,Color("7d3023"))
		if i!=1: s.tube(v.lerp(w,0.06)*0.97+Vector3.UP*0.62,v.lerp(w,0.94)*0.97+Vector3.UP*0.62,0.16,0.16,4,Shaper.WOOD,Color("9a6a42"))
	s.lathe(Vector3.ZERO,[[0.1,2.6],[3.1,2.6],[3.1,2.72],[1.4,3.3],[0.2,4.0],[0.05,4.3]],6,Shaper.TILE,Color("46554f"))

func _slide(s: Shaper) -> void:
	s.tube(Vector3.UP*0.04,Vector3.UP*0.07,4.1,4.1,20,Shaper.PLAIN,Color("4f8f8a"),true)
	for x: float in [-0.7,0.7]: for z: float in [-0.7,0.7]: s.tube(Vector3(x-1,0,z),Vector3(x-1,3,z),0.06,0.06,8,Shaper.PAINT,Color("e0a63a"))
	s.solid_box(-1.75,1.4,-0.75,-0.25,1.52,0.75,Shaper.PAINT,Color("c94f3a"))
	s.lathe(Vector3(-1,0,0),[[1.35,2.9],[0.1,3.9]],4,Shaper.PAINT,Color("3b7fb0"))
	for i in 5: s.solid_box(-2.0-i*0.28,1.12-i*0.28,-0.45,-1.7-i*0.28,1.24-i*0.28,0.45,Shaper.PAINT,Color("d9d5c8"))
	var b := Basis(Vector3.BACK,-atan2(1.4,2.6))
	s.push(Transform3D(b,Vector3(1.05,0.78,0)))
	s.solid_box(-1.5,-0.05,-0.42,1.5,0.03,0.42,Shaper.GLOSS,Color("e8bd3f"))
	for z: float in [-0.46,0.4]: s.box(-1.5,-0.05,z,1.5,0.28,z+0.06,Shaper.GLOSS,Color("d2552f"))
	s.pop()

func _beds(s: Shaper) -> void:
	s.solid_box(-3.2,0,-1.3,3.2,0.42,1.3,Shaper.CONCRETE,STONE)
	s.box(-3.0,0.42,-1.1,3.0,0.46,1.1,Shaper.SOIL,Shaper.C.soil)
	for i in 34:
		var o := Vector3(s.rnd(-2.8,2.8),0.6,s.rnd(-0.9,0.9))
		s.ell(o,Vector3(0.3,0.26,0.3),7,4,Shaper.PLAIN,Color("4c7a3f") if i%3 else [Color("d8456a"),Color("e9b73c"),Color("d9582f")][(i/3)%3])
	for side: float in [-1.0,1.0]:
		for i in 3: s.box(-1.4,0.42,side*(1.9+i*0.14)-0.05,1.4,0.46,side*(1.9+i*0.14)+0.05,Shaper.WOOD,Shaper.C.wood_light)
		for x: float in [-1.1,1.1]: s.solid_box(x-0.05,0,side*2.04-0.2,x+0.05,0.42,side*2.04+0.2,Shaper.METAL,DARK)

func _pavilion(root: Node3D, p: Dictionary) -> void:
	var o := Node3D.new()
	o.position = Vector3(p.x,0,p.z)
	o.rotation.y = p.yaw
	root.add_child(o)
	_model(o,"凉亭",_kiosk,Vector3(-7,0,-5))
	_model(o,"花坛",_beds,Vector3(6,0,6))
	_model(o,"滑梯",_slide,Vector3(6.5,0,-6))
	_model(o,"园名石",func(s: Shaper) -> void:
		s.ell(Vector3(0,0.7,0),Vector3(2.3,1.0,0.6),9,6,Shaper.CONCRETE,Color("a59f93"))
		s.col(-2,0,-0.5,2,1.6,0.5),Vector3(-6,0,7))
	_label(o,p.n,Vector3(-6,0.85,7.64),0.55,RED)

func _field(root: Node3D, p: Dictionary) -> void:
	var o := Node3D.new()
	o.position = Vector3(p.fx,0,p.fz)
	o.rotation.y = p.yaw
	root.add_child(o)
	for side: float in [-1.0,1.0]:
		_model(o,"球门",func(s: Shaper) -> void:
			for z: float in [-2.5,2.5]: s.solid_box(-0.06,0,z-0.06,0.06,2.1,z+0.06,Shaper.PAINT,Color.WHITE)
			s.box(-0.06,2.0,-2.5,0.06,2.12,2.5,Shaper.PAINT,Color.WHITE)
			for i in 11: s.box(-1.1,0.02,-2.5+i*0.5,-1.08,2.0,-2.49+i*0.5,Shaper.PLAIN,Color("d8dad6")),Vector3(side*15,0.05,0),PI if side<0 else 0.0)
	_model(o,"旗杆",func(s: Shaper) -> void:
		s.solid_box(-1.6,0,-1.6,1.6,0.4,1.6,Shaper.CONCRETE,STONE)
		s.tube(Vector3.UP*0.4,Vector3.UP*11,0.07,0.04,8,Shaper.CHROME,Color("d5d8da"))
		s.quad(Vector3(0.05,9.2,0),Vector3(2.4,9.1,0.2),Vector3(2.4,10.7,0.2),Vector3(0.05,10.8,0),Vector3.BACK,Shaper.CLOTH,Color("c8201a")),Vector3(0,0,-34))

func _cars(root: Node3D, p: Dictionary) -> void:
	var lists := [[],[],[],[],[]]
	var body := StaticBody3D.new()
	root.add_child(body)
	var ux := Vector3(cos(p.yaw),0,-sin(p.yaw))
	var park: PackedFloat32Array = p.park
	for i in range(0,park.size(),2):
		var c := Vector3(park[i],0.05,park[i+1])
		for k in 5:
			var luck := absi(hash(Vector3i(roundi(c.x),roundi(c.z),k)))
			if luck%100>54: continue
			var t := Transform3D(Basis(Vector3.UP,p.yaw+(PI if luck%2 else 0.0)),c+ux*(k-2)*2.7)
			lists[(luck/100)%5].append(t)
			var cs := CollisionShape3D.new()
			cs.shape = BoxShape3D.new()
			cs.shape.size = Vector3(1.8,1.4,4.3)
			cs.transform = t.translated_local(Vector3.UP*0.75)
			body.add_child(cs)
	for i in 5:
		if lists[i].is_empty(): continue
		if not _meshes.has(i): _meshes[i] = Models.car(Color(PAINTS[i]),false)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _meshes[i]
		mm.instance_count = lists[i].size()
		for j in lists[i].size(): mm.set_instance_transform(j,lists[i][j])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.name = "停着的车%d"%i
		mi.visibility_range_end = 170
		root.add_child(mi)

# ───────── 商场、菜市场 ─────────
func _mall(root: Node3D, p: Dictionary) -> void:
	var o := Node3D.new()
	o.position = Vector3(p.gx,0,p.gz)
	o.rotation.y = p.gyaw
	root.add_child(o)
	_label(o,p.n,Vector3(0,p.h-3.4,0.5),minf(4.2,p.w*0.24*4/p.n.length()),Color("fff0cf"))
	_model(o,"商场大门",func(s: Shaper) -> void:
		s.box(-9,4.3,0,9,4.8,5.2,Shaper.METAL,DARK)
		s.box(-9,4.22,0.2,9,4.3,5.0,Shaper.GLOW,Color("fff1d0"))
		for x: float in [-8.4,8.4]: s.solid_box(x-0.25,0,4.4,x+0.25,4.3,4.9,Shaper.METAL,Color("b9bdc0"))
		for i in 7: s.box(-6.4+i*2.1,0,0.02,-6.3+i*2.1,3.6,0.14,Shaper.CHROME,Color("c9ced0"))
		s.box(-6.4,3.5,0.02,6.4,3.7,0.18,Shaper.CHROME,Color("c9ced0"))
		s.box(-6.4,0.02,0.02,6.4,3.5,0.06,Shaper.GLOSS,Color("4d6f7e")),Vector3.ZERO)
	for side: float in [-1.0,1.0]:
		_model(o,"花坛",_beds,Vector3(side*18,0,9))
		for t: String in ["服饰  餐饮","影城  超市"]:
			if (t[0]=="服")==(side<0): _label(o,t,Vector3(side*p.w*0.33,3.9+0.75,0.4),0.8,Color("fff0cf"))

func _board(root: Node3D, p: Dictionary) -> void:
	var o := Node3D.new()
	o.position = Vector3(p.gx,0,p.gz)
	o.rotation.y = p.gyaw
	root.add_child(o)
	var market: bool = p.k=="菜市场"
	_model(o,p.k+"牌",func(s: Shaper) -> void:
		s.box(-5,2.7,0.32,5,3.75,0.62,Shaper.PAINT,GREEN if market else Color("2d6ea8"))
		if not market: return
		for side: float in [-1.0,1.0]:  # 门口的菜摊、果摊
			s.solid_box(side*3.4-1.1,0,1.2,side*3.4+1.1,0.75,2.1,Shaper.WOOD,Shaper.C.wood_light)
			for i in 24: s.ell(Vector3(side*3.4-0.9+(i%8)*0.26,0.84,1.35+(i/8)*0.27),Vector3.ONE*0.12,7,5,Shaper.PLAIN,[Color("c8362b"),Color("e8932c"),Color("4f8a3c")][(i/8+(1 if side>0 else 0))%3]),Vector3.ZERO)
	_label(o,p.n,Vector3(0,3.22,0.66),minf(0.75,8.6/p.n.length()),Color.WHITE)
