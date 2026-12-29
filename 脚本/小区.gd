extends Node3D
## 小区、学校、医院、商场走近了才搭的细节：大门和起落杆、门卫、中心花园、停着的车、招牌、操场。
## 位置都来自 city.places（工具/城区规划.gd 烘焙时写进去），挂在市区下面，跟着原点走。
const Spot := preload("res://脚本/人生互动.gd")
const Actor := preload("res://脚本/旅人.gd")
const Make := preload("res://脚本/公园造型.gd")
const Models := preload("res://脚本/街景造型.gd")
const FONT := preload("res://资源/字体.tres")
const Parts := preload("res://脚本/楼房细部.gd")
const Folk := preload("res://脚本/户籍.gd")
const TILE := 200.0
const NEAR := 210.0
const FAR := 260.0
const STONE := Color("c9bfae")
const DARK := Color("3a4148")
const GOLD := Color("e6c37a")
const TEAL := Color("1f6f78")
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
const Bazaar := preload("res://脚本/菜市场.gd")
var markets := {}       # 楼的正中 -> 占着它几间门脸的菜市场，见 菜市场.gd 的 settle()

func setup(parent: City) -> void:
	city = parent
	name = "小区"
	markets = Bazaar.settle(city)
	for i in city.places.size():
		var p: Dictionary = city.places[i]
		var k := Vector2i((at(p)/TILE).floor())
		_tiles.get_or_add(k,[]).append(i)
	city.add_child(self)

## 几件大的先在加载时做好
func warm() -> void:
	for q in [["旋转门扇",_rotor],["商场大门",_mall_door],["门诊大门",_clinic_door],["救护车",_ambulance],["急诊门",_side_door.bind(RED)],["侧楼门",_side_door.bind(Color("1f6f78"))]]: _mesh(q[0],q[1])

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
	if city.park: for gate: Vector2 in city.park.doors(): _opening(r,gate-a,d,length,edge,11.0)
	if city.station: _opening(r,city.station.door()-a,d,length,edge,5.5)
	for u in city.units: _opening(r,u.door()-a,d,length,edge,u.doorway)
	if city.works: for q: Vector2 in city.works.spots(): _opening(r,q-a,d,length,edge,4.5)
	# 写字楼的大堂门口也要空出来
	for t in Folk.around(city,a+d*length/2,length/2+20,"towers"):
		var bays := Folk.lobby(t.low.size)
		_opening(r,Folk.lobby_step(t)-a,d,length,edge,bays[1]*bays[2]/2+.6,-1.0)
	return r

## p 附近几处大门的门柱、岗亭占的地方，写法同 市区.gd 的 boxes。铺子的门要让开它们，尺寸和 _gate() 里的对得上
func posts(p: Vector2, reach: float) -> Array:
	var r := []
	var lo := Vector2i(((p-Vector2.ONE*reach)/TILE).floor())-Vector2i.ONE
	var hi := Vector2i(((p+Vector2.ONE*reach)/TILE).floor())+Vector2i.ONE
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			for i in _tiles.get(Vector2i(x,z),[]):
				var q: Dictionary = city.places[i]
				if not q.has("gyaw") or q.k in ["商场","菜市场","卫生站"] or Vector2(q.gx,q.gz).distance_to(p)>reach: continue
				var school: bool = q.k in ["小学","中学"]
				var half := 3.0 if q.k=="幼儿园" else 6.0 if school else 8.6 if q.k=="医院" else 4.0
				var parts := [[half+0.25,-0.6,0.52,0.6],[-half-0.25,-0.6,0.52,0.6]]
				if school: parts.append([-4.7,-0.65,1.0,0.35])
				elif q.k!="幼儿园": parts.append([half-1.2,-4.2,0.95,1.1])
				for b in parts:
					var o := Vector2(b[0],b[1]).rotated(-q.gyaw)+Vector2(q.gx,q.gz)
					r.append(PackedFloat32Array([o.x,o.y,b[2],b[3],q.gyaw,0,3]))
	return r

func _opening(r: Array[Vector2], v: Vector2, d: Vector2, length: float, edge: float, half: float, near := 2.0) -> void:
	var x := v.dot(d)
	var z := v.dot(-d.orthogonal())-edge
	if z>near and z<11 and x>-half and x<length+half: r.append(Vector2(x-half,x+half))

# 提前约一秒准备门卫衣帽。每个任务只写自己的数组，场景节点仍由主线程创建。
var _uniforms := {}
const PREPARE := 290.0

func _prepare_guard(p: Dictionary) -> void:
	if not p.has("gyaw") or p.has("quiet") or p.k in ["商场","菜市场","卫生站","幼儿园","小学","中学"]: return
	if _uniforms.has(p.n) or _uniforms.size()>=16: return
	var id := absi(hash(p.n))
	var look := preload("res://脚本/父母造型.gd").look(0,"保安队长",1,id%4,48,id)
	var result := []
	var task := WorkerThreadPool.add_task(func(): result.append(Actor.tailor_data(look)),false,"门卫衣帽")
	_uniforms[p.n] = [task,result,at(p)]

func _collect(title: String) -> Dictionary:
	var job: Array = _uniforms[title]
	WorkerThreadPool.wait_for_task_completion(job[0])
	_uniforms.erase(title)
	return job[1][0]

func _exit_tree() -> void:
	_finish_guards()

func _finish_guards() -> void:
	for title in _uniforms.keys(): _collect(title)

func follow(p: Vector3) -> void:
	var here := Vector2(p.x,p.z)
	for node in _live.values():
		if node.has_meta("shutter"): _roll(node,p)
		if not node.has_meta("rotor"): continue
		var rotor: Node3D = node.get_meta("rotor")
		var q: Vector3 = rotor.get_parent().transform.affine_inverse()*p-rotor.position
		if q.length_squared()<7 and absf(q.x)<1.8:
			rotor.rotation.y = 0.5+PI/4-atan2(q.z,q.x)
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
		if at(city.places[i]).distance_to(here)<city.places[i].get("far",FAR): continue
		var node: Node3D = _live[i]
		_bars = _bars.filter(func(q: Array) -> bool: return not node.is_ancestor_of(q[0]))
		node.queue_free()
		_live.erase(i)
	for title in _uniforms.keys():
		var job: Array = _uniforms[title]
		if job[2].distance_to(here)>PREPARE+30 and WorkerThreadPool.is_task_completed(job[0]): _collect(title)
	var k := Vector2i((here/TILE).floor())
	var want := []
	for x in range(-2,3):
		for z in range(-2,3):
			for i in _tiles.get(k+Vector2i(x,z),[]):
				var d := at(city.places[i]).distance_to(here)
				if _live.has(i): continue
				if d<city.places[i].get("near",NEAR): want.append([d,i])
				elif d<PREPARE: _prepare_guard(city.places[i])
	want.sort()
	for q in want: _queue.append(q[1])  # 一帧搭一处，由近到远

func clear() -> void:
	_finish_guards()
	for n in _live.values(): n.queue_free()
	_live.clear()
	_bars.clear()
	_queue.clear()

func _build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = p.n if p.n else p.k
	add_child(root)
	if p.has("quiet") or p.has("campus"): return root  # 早就盖好的，别处有模型
	if p.has("garden"):
		root.add_child(preload("res://脚本/幼儿园.gd").make(city,p))
		return root
	if p.k!="商场" and p.has("park"): _cars(root,p)
	if p.k in ["商场"]: _mall(root,p)
	elif p.k=="菜市场" and p.has("wide"): _market(root,p)
	elif p.k in ["菜市场","卫生站"]: _board(root,p)
	elif p.has("gyaw"): _gate(root,p)
	if p.has("bx"): _back_gate(root,p)
	if p.k=="医院" and p.has("gyaw"): _hospital(root,p)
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
	guard.grown("保安队长",false,hash(p.n),48,false)
	if _uniforms.has(p.n): guard.prepared = _collect(p.n)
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
	Make.pavilion(s,2.4,[1])
	for q in [[3.0,0.15],[2.6,0.30]]: for k in 3:   # 台基，两级都迈得上去
		s.at(0,0,0,k*PI/3)
		s.col(-q[0]*0.5,0,-q[0]*0.866,q[0]*0.5,q[1],q[0]*0.866)
		s.pop()

func _slide(s: Shaper) -> void: Make.slide(s)

func _beds(s: Shaper) -> void:
	Make.bed(s,Vector2(3.2,1.3))
	for side: float in [-1.0,1.0]:
		s.at(0,0,side*2.0,0.0 if side>0 else PI)
		Make.bench(s)
		s.col(-0.92,0,-0.3,0.92,0.42,0.26)
		s.pop()

func _pavilion(root: Node3D, p: Dictionary) -> void:
	var o := Node3D.new()
	o.position = Vector3(p.x,0,p.z)
	o.rotation.y = p.yaw
	root.add_child(o)
	_model(o,"凉亭",_kiosk,Vector3(-7,0,-5))
	_model(o,"花坛",_beds,Vector3(6,0,6))
	_model(o,"滑梯",_slide,Vector3(6.5,0,-6))
	_model(o,"园名石",func(s: Shaper) -> void:
		Make.rock(s,Vector3(0,0.62,0),Vector3(2.3,1.05,0.85),Color("9b9488"),77,28,16,0.52)
		Make.rock(s,Vector3(-2.2,0.12,0.45),Vector3(0.55,0.4,0.45),Color("8f897c"),12)
		Make.rock(s,Vector3(2.1,0.1,0.3),Vector3(0.7,0.45,0.5),Color("8f897c"),31)
		for i in 9:
			s.at(-2.6+i*0.66,0,-0.75+0.2*sin(i*2.1))
			Make.shrub(s,0.42,0.55,Color("557d3a"),110,Color(Make.FLOWERS[i%3]) if i%2 else Color(0,0,0,0))
			s.pop()
		s.col(-2,0,-0.5,2,1.6,0.5),Vector3(-6,0,7))
	_label(o,p.n,Vector3(-6,0.62,7.535),0.55,RED)
	# 广场四角的庭院灯和朝里的长椅
	var spots := PackedVector3Array()
	for i in 4:
		var a := (i+0.5)*PI/2
		var at := Vector3(sin(a),0,cos(a))*11.2
		_model(o,"庭院灯",func(s: Shaper) -> void:
			Make.lamp(s)
			s.col(-0.12,0,-0.12,0.12,3,0.12),at)
		_model(o,"长椅",func(s: Shaper) -> void:
			Make.bench(s)
			s.col(-0.92,0,-0.3,0.92,0.42,0.26),Vector3(sin(a+0.2),0,cos(a+0.2))*11.4,a+0.2+PI)
		spots.append(at+Vector3.UP*Make.LAMP_Y)
	spots.append(Vector3(-7,2.5,-5))
	var glow := preload("res://脚本/园灯.gd").new()
	glow.setup(city,spots)
	o.add_child(glow)
	# 长椅、花坛边、凉亭里都能坐
	var rest := preload("res://脚本/公园.gd").new()
	rest.city = city
	o.add_child(rest)
	for i in 4:
		var d := Vector3(sin((i+0.5)*PI/2+0.2),0,cos((i+0.5)*PI/2+0.2))
		rest.seat_at(d*11.4+Vector3.UP*0.42,-d,Vector3(1.5,0.95,1.5),"在长椅上坐会儿")
	for z: float in [-1.0,1.0]: rest.seat_at(Vector3(6,0.42,6+z*2.0),Vector3(0,0,z),Vector3(1.8,0.95,0.7),"在花坛边坐会儿")
	for k: int in [0,2,3,4,5]:
		var d := Vector3(sin(k*PI/3),0,cos(k*PI/3))
		rest.seat_at(Vector3(-7,0.72,-5)+d*1.85,-d,Vector3(1.2,0.8,1.2),"在凉亭里坐会儿")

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
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		var shade := MultiMeshInstance3D.new()
		shade.name = "停车影子%d"%i
		var outline := MultiMesh.new()
		outline.transform_format = MultiMesh.TRANSFORM_3D
		outline.mesh = preload("res://脚本/影子替身.gd").car(mm.mesh)
		outline.instance_count = lists[i].size()
		for j in lists[i].size(): outline.set_instance_transform(j,lists[i][j])
		shade.multimesh = outline
		shade.visibility_range_end = 170
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		root.add_child(shade)

# ───────── 商场、菜市场 ─────────
func _mall(root: Node3D, p: Dictionary) -> void:
	var o := Node3D.new()
	o.position = Vector3(p.gx,0,p.gz)
	o.rotation.y = p.gyaw
	root.add_child(o)
	_letters(o,p.n,Vector3(0,p.h-3.6,0.42),minf(3.4,p.w*0.235/p.n.length()),Color("fff0cf"))
	_model(o,"商场大门",_mall_door,Vector3.ZERO)
	var rotor := _model(o,"旋转门扇",_rotor,Vector3(0,0,0.15))
	rotor.name = "旋转门扇"
	root.set_meta("rotor",rotor)
	_label(o,"正 门　营业时间 10:00—22:00",Vector3(0,3.47,2.02),0.2,Color("fff0cf"))
	_label(o,"推",Vector3(-4.35,1.35,0.32),0.12,Color.WHITE)
	_label(o,"拉",Vector3(4.35,1.35,0.32),0.12,Color.WHITE)
	_letters(o,p.n,Vector3(0,4.62,5.36),0.5,Color("fff0cf"))
	# 门前的楼层导览牌
	_model(o,"导览牌",func(s: Shaper) -> void:
		s.solid_box(-0.62,0,-0.14,0.62,0.18,0.14,Shaper.QUARTZ,DARK)
		s.solid_box(-0.55,0.18,-0.07,0.55,2.35,0.07,Shaper.METAL,Color("24282c"))
		s.box(-0.55,2.05,0.07,0.55,2.35,0.09,Shaper.PAINT,GOLD)
		for i in 5: s.box(-0.46,1.93-i*0.33,0.07,0.46,1.935-i*0.33,0.078,Shaper.PLAIN,Color("6d747a")),Vector3(-11.5,0,7.2))
	_label(o,"楼 层 导 览",Vector3(-11.5,2.2,7.31),0.17,DARK)
	var floors := ["4F  影城  火锅  烤肉","3F  儿童乐园  童装  书店","2F  电玩城  服饰  鞋","1F  冰场  珠宝  咖啡","服务台  一楼进门"]
	for i in 5: _label(o,floors[i],Vector3(-11.5,1.77-i*0.33,7.29),0.105,Color.WHITE)
	for side: float in [-1.0,1.0]:
		_model(o,"花坛",_beds,Vector3(side*18,0,9))
		_model(o,"商场旗杆",func(s: Shaper) -> void:
			s.solid_box(-0.3,0,-0.3,0.3,0.25,0.3,Shaper.QUARTZ,Color("5a5552"))
			s.tube(Vector3.UP*0.25,Vector3.UP*6.2,0.05,0.035,10,Shaper.CHROME,Color("d5d8da"))
			for q in [[2.6,0.05],[5.9,0.05]]: s.tube(Vector3(0,q[0],0),Vector3(0.95,q[0],0),0.018,0.018,6,Shaper.CHROME,Color("d5d8da"))
			s.quad(Vector3(0.08,2.62,0.01),Vector3(0.9,2.62,0.01),Vector3(0.9,5.88,0.01),Vector3(0.08,5.88,0.01),Vector3.BACK,Shaper.CLOTH,Color("a3382f"))
			s.quad(Vector3(0.08,2.62,-0.01),Vector3(0.9,2.62,-0.01),Vector3(0.9,5.88,-0.01),Vector3(0.08,5.88,-0.01),Vector3.FORWARD,Shaper.CLOTH,Color("a3382f")),Vector3(side*13.2,0,10.5))
		_label(o,"周\n年\n庆",Vector3(side*13.2+0.49,4.3,10.53),0.55,Color("fff0cf"))
		_label(o,"周\n年\n庆",Vector3(side*13.2+0.49,4.3,10.47),0.55,Color("fff0cf"),PI)

# 商场大门：钢玻璃雨棚、包石材的柱子、正中一扇旋转门、两边对开门、挡车的不锈钢桩
func _mall_door(s: Shaper) -> void:
	var alu := Color("c9ced0")
	var steel := Color("2f3439")
	# 雨棚：四周钢梁、一格格玻璃顶、底下筒灯、拉到墙上的斜拉杆
	for z: float in [0.1,2.6,5.0]: s.box(-9,4.36,z-0.1,9,4.62,z+0.1,Shaper.METAL,steel)
	for i in 9:
		var x := -9+i*2.25
		s.box(x-0.07,4.4,0,x+0.07,4.62,5.2,Shaper.METAL,steel)
		if i<8:
			for z: float in [0.2,2.7]: s.box(x+0.09,4.63,z,x+2.16,4.66,z+2.3,Shaper.GLOSS,Color("8fa9b4"))
			for z: float in [1.35,3.8]:
				s.tube(Vector3(x+1.12,4.3,z),Vector3(x+1.12,4.4,z),0.13,0.13,14,Shaper.CHROME,alu)
				Parts.lit(s,x+1.03,4.29,z-0.09,x+1.21,4.31,z+0.09,Color("fff1d0"),2.6)
	s.box(-9.15,4.25,5.1,9.15,5.02,5.32,Shaper.METAL,steel)
	for y: float in [4.22,5.0]: s.box(-9.2,y,5.06,9.2,y+0.06,5.38,Shaper.CHROME,alu)
	Parts.lit(s,-9.1,4.17,5.15,9.1,4.21,5.28,Color("ffdca6"),2.0)
	for x: float in [-9.15,8.95]: s.box(x,4.25,0,x+0.2,5.02,5.2,Shaper.METAL,steel)
	for x: float in [-6.75,-2.25,2.25,6.75]:
		s.tube(Vector3(x,4.66,4.7),Vector3(x,8.4,0.1),0.035,0.035,8,Shaper.CHROME,alu)
		s.box(x-0.12,8.25,0,x+0.12,8.55,0.14,Shaper.METAL,steel)
	for x: float in [-8.3,8.3]:
		s.box(x-0.34,0.5,4.26,x+0.34,4.25,4.94,Shaper.QUARTZ,Color("b9b0a3"))
		s.box(x-0.4,0,4.2,x+0.4,0.5,5.0,Shaper.QUARTZ,Color("5a5552"))
		for i in 4: s.box(x-0.345,1.25+i*0.75,4.255,x+0.345,1.262+i*0.75,4.945,Shaper.METAL,Color("6d675f"))
		s.box(x-0.38,4.1,4.22,x+0.38,4.25,4.98,Shaper.CHROME,alu)
		s.col(x-0.4,0,4.2,x+0.4,4.3,5.0)
	# 门厅的玻璃墙和横梁
	s.box(-8.6,3.62,0,8.6,4.36,0.3,Shaper.METAL,steel)
	for x: float in [-8.6,-7.0,-5.4,-3.2,3.2,5.4,7.0,8.52]: s.box(x,0,0,x+0.08,3.62,0.22,Shaper.CHROME,alu)
	for q in [[-8.6,-5.4],[5.4,8.6]]:
		s.box(q[0],0,0,q[1],0.3,0.18,Shaper.QUARTZ,Color("4a4745"))
		s.box(q[0],2.5,0,q[1],2.56,0.16,Shaper.CHROME,alu)
	for side: float in [-1.0,1.0]:  # 对开门
		for k: float in [-1.0,1.0]:
			var a := side*4.35+k*0.04
			var b := side*4.35+k*1.04
			# 两扇固定向门厅内敞开，避开入口通道
			s.at(b,0,0.12,-k*PI/2)
			s.at(-b,0,-0.12)
			for x: float in [a,b]: s.box(x-0.035,0.02,0.1,x+0.035,2.5,0.2,Shaper.CHROME,alu)
			for y: float in [0.02,2.42]: s.box(minf(a,b),y,0.1,maxf(a,b),y+(0.2 if y<1 else 0.08),0.2,Shaper.CHROME,alu)
			s.path([Vector3(a+k*0.12,0.75,0.2),Vector3(a+k*0.12,0.75,0.3),Vector3(a+k*0.12,1.75,0.3),Vector3(a+k*0.12,1.75,0.2)],0.02,8,Shaper.CHROME,alu)
			s.box(a+k*0.3-0.04,1.28,0.19,a+k*0.3+0.2,1.42,0.205,Shaper.PLAIN,RED)
			s.pop()
			s.pop()
		s.box(side*4.35-1.1,2.5,0.05,side*4.35+1.1,2.58,0.24,Shaper.CHROME,alu)
		s.box(side*4.35-1.0,0,0.35,side*4.35+1.0,0.02,1.7,Shaper.PLAIN,Color("4b3b38"))
	# 旋转门：圆筒、顶盖、四扇
	var c := Vector3(0,0,0.15)
	var n := 24
	for i in n:
		var a := PI*i/n
		var b := PI*(i+1)/n
		if absf((a+b)/2-PI/2)<0.72: continue  # 正面开口
		var u := Vector3(cos(a),0,sin(a))
		var v := Vector3(cos(b),0,sin(b))
		s.glass(c+u*1.95,c+v*1.95,c+v*1.95+Vector3.UP*2.7,c+u*1.95+Vector3.UP*2.7,(u+v).normalized())
	for a: float in [0.0,0.43,PI/2-0.72,PI/2+0.72,PI-0.43,PI]:
		var u := Vector3(cos(a),0,sin(a))*1.95+c
		s.tube(u,u+Vector3.UP*2.7,0.045,0.045,8,Shaper.CHROME,alu)
	s.tube(c+Vector3.UP*2.7,c+Vector3.UP*3.6,2.05,2.05,40,Shaper.METAL,steel,true)
	for y: float in [2.68,3.58]: s.tube(c+Vector3.UP*y,c+Vector3.UP*(y+0.05),2.09,2.09,40,Shaper.CHROME,alu,true)

	s.tube(c,c+Vector3.UP*2.7,0.06,0.06,10,Shaper.CHROME,alu)
	s.tube(c,c+Vector3.UP*0.03,2.05,2.05,40,Shaper.QUARTZ,Color("4a4745"),true)
	s.col(-0.08,0,0,0.08,2.7,0.24)
	for i in 6:  # 挡车桩
		var x := -7.5+i*3.0
		s.tube(Vector3(x,0,6.6),Vector3(x,0.85,6.6),0.09,0.09,14,Shaper.CHROME,alu,true)
		s.tube(Vector3(x,0.66,6.6),Vector3(x,0.74,6.6),0.094,0.094,14,Shaper.PLAIN,GOLD)
		s.col(x-0.09,0,6.51,x+0.09,0.85,6.69)

func _rotor(s: Shaper) -> void:
	var c := Vector3.ZERO
	var alu := Color("c9ced0")
	for i in 4:
		var u := Vector3(cos(0.5+i*PI/2),0,sin(0.5+i*PI/2))
		s.glass(c,c+u*1.85,c+u*1.85+Vector3.UP*2.6,c+Vector3.UP*2.6,u.cross(Vector3.UP))
		s.tube(c+u*1.85+Vector3.UP*0.03,c+u*1.85+Vector3.UP*2.6,0.03,0.03,6,Shaper.CHROME,alu)
		for y: float in [0.06,1.05,2.58]: s.tube(c+Vector3.UP*y,c+u*1.85+Vector3.UP*y,0.03,0.03,6,Shaper.CHROME,alu)

func _letters(parent: Node3D, words: String, pos: Vector3, h: float, color: Color, yaw := 0.0) -> Node3D:
	var mi := Parts.letters(words,h,color,clampf(h*400,120,900))
	parent.add_child(mi)
	mi.position = pos
	mi.rotation.y = yaw
	return mi

# ───────── 医院 ─────────
## 大门里那几栋楼的门脸。楼的大小按规划里的位置去 city.boxes 查：正对大门 30 米是门诊楼，再往后是住院楼，两边是急诊和医技
func _hospital(root: Node3D, p: Dictionary) -> void:
	var o := Node3D.new()
	o.name = "医院门脸"
	o.position = Vector3(p.gx,0,p.gz)
	o.rotation.y = p.gyaw
	root.add_child(o)
	var out := Vector2(sin(p.gyaw),cos(p.gyaw))
	var along := Vector2(out.y,-out.x)
	var gate := Vector2(p.gx,p.gz)
	var find := func(x: float, back: float) -> Array:
		var at := city.box_at(gate+along*x-out*back)
		if at.is_empty(): return []
		var b: PackedFloat32Array = city.boxes[at[0]]
		return [b[at[1]+2]*2,b[at[1]+6],b[at[1]+3]]
	var main: Array = find.call(0,30)
	if main.size(): _clinic(o,p.n,main[0],main[1],-30+main[2])
	for back: float in [66.0,58.0,50.0]:
		var ward: Array = find.call(0,back)
		if ward.is_empty(): continue
		_model(o,"侧楼门",_side_door.bind(TEAL),Vector3(0,0,-back+ward[2])).add_to_group("医院门")
		_letters(o,"住 院 部",Vector3(0,3.62,-back+ward[2]+3.62),0.62,Color.WHITE)
		_letters(o,"住 院 部",Vector3(0,ward[1]+3.7,-back+ward[2]+1.0),3.0,Color("e8f4f2"))
		_model(o,"楼顶十字",_cross,Vector3(9.5,ward[1]+3.7,-back+ward[2]+0.8))
		_model(o,"字架",_sign_frame,Vector3(0,ward[1]+1.5,-back+ward[2]+0.6))
		break
	for q in [[-1.0,40.0,"急 诊"],[1.0,40.0,"医技楼"],[-1.0,72.0,"发热门诊"],[1.0,72.0,"体检中心"]]:
		var wing: Array = find.call(q[0]*62,q[1])
		if wing.is_empty(): continue
		var front := Vector3(q[0]*62,0,-q[1]+wing[2])
		var urgent: bool = q[2]=="急 诊"
		_model(o,"急诊门" if urgent else "侧楼门",_side_door.bind(RED if urgent else TEAL),front).add_to_group("医院门")
		_letters(o,q[2],front+Vector3(0,3.62,3.62),0.62,Color.WHITE)
		if urgent: _model(o,"救护车",_ambulance,front+Vector3(7.5,0,3.4),PI/2)

## 门诊楼正面：w 楼宽，h 楼高，z 是正面墙在哪
func _clinic(o: Node3D, title: String, w: float, h: float, z: float) -> void:
	_model(o,"门诊大门",_clinic_door,Vector3(0,0,z)).add_to_group("医院门")   # 人走近了换成真门，见 医院楼.gd
	_letters(o,"门 诊 大 厅",Vector3(0,4.5,z+6.16),0.62,Color.WHITE)
	_letters(o,title,Vector3(0,h+3.3,z+1.0),minf(2.7,w*0.5/title.length()),Color("d8443c"))
	_model(o,"字架",_sign_frame,Vector3(0,h+1.5,z+0.6))
	_model(o,"墙上十字",_cross,Vector3(-w/2+6,h-4.6,z+1.5 if w<32 else z+0.12))
	for i in 3: _label(o,["挂号收费","自助取号","门诊药房"][i],Vector3(-6.2+i*6.2,2.92,z+0.34),0.24,Color.WHITE)
	_model(o,"指路牌",func(s: Shaper) -> void:
		s.solid_box(-0.8,0,-0.12,0.8,0.15,0.12,Shaper.QUARTZ,DARK)
		s.solid_box(-0.72,0.15,-0.06,0.72,2.5,0.06,Shaper.PAINT,Color("f0f2f0"))
		s.box(-0.72,2.1,0.06,0.72,2.5,0.075,Shaper.PAINT,Color("1f6f78"))
		for i in 4: s.box(-0.62,1.62-i*0.42,0.06,-0.3,1.92-i*0.42,0.075,Shaper.PAINT,[RED,Color("1f6f78"),Color("2d6ea8"),Color("3f7566")][i]),Vector3(10.5,0,z+8.6))
	_label(o,"院 区 指 引",Vector3(10.5,2.3,z+8.69),0.2,Color.WHITE)
	for i in 4: _label(o,["急诊　←","门诊　↑","住院部　↑","医技楼　→"][i],Vector3(10.72,1.77-i*0.42,z+8.68),0.17,DARK)

# 门诊大门：落客的玻璃雨棚、圆柱、坡道和扶手、自动门、两侧等候区的玻璃
## real 是换成走得进去的那种：玻璃透着，门扇另做
func _clinic_door(s: Shaper,real := false) -> void:
	var white := Color("eceeea")
	var teal := Color("1f6f78")
	var alu := Color("c9ced0")
	s.box(-9,4.2,0,9,4.75,6,Shaper.GLOSS,white)
	Parts.lit(s,-9.1,4.05,5.9,9.1,4.95,6.1,teal,0.85,Shaper.SCREEN)
	for x: float in [-9.1,8.95]: s.box(x,4.05,0,x+0.15,4.95,6,Shaper.GLOSS,teal)
	for y: float in [4.02,4.93]: s.box(-9.14,y,5.88,9.14,y+0.05,6.15,Shaper.CHROME,alu)
	for i in 6:
		for z: float in [1.6,4.2]:
			var x := -7.5+i*3.0
			s.box(x-0.62,4.17,z-0.17,x+0.62,4.2,z+0.17,Shaper.CHROME,alu)
			Parts.lit(s,x-0.56,4.15,z-0.12,x+0.56,4.18,z+0.12,Color("f4f8ff"),2.4)
	for x: float in [-8.2,-3.4,3.4,8.2]:
		s.tube(Vector3(x,0,5.2),Vector3(x,4.2,5.2),0.24,0.24,24,Shaper.GLOSS,white)
		s.tube(Vector3(x,0,5.2),Vector3(x,0.35,5.2),0.31,0.31,24,Shaper.QUARTZ,Color("5a5f62"),true)
		s.tube(Vector3(x,1.15,5.2),Vector3(x,1.27,5.2),0.25,0.25,24,Shaper.PLAIN,teal)
		s.col(x-0.24,0,4.96,x+0.24,4.2,5.44)
	# 门前两级台阶高的平台，做成缓坡，轮椅也上得去
	s.hexa([Vector3(-8.8,0,0),Vector3(8.8,0,0),Vector3(8.8,0,4.6),Vector3(-8.8,0,4.6),Vector3(-8.8,0.06,0),Vector3(8.8,0.06,0),Vector3(8.8,0.005,4.6),Vector3(-8.8,0.005,4.6)],Shaper.FLOOR_TILE,Color("b9b6ae"))
	for x: float in [-1.5,-0.5,0.5,1.5]: s.box(x-0.03,0.05,1.1,x+0.03,0.058,2.3,Shaper.METAL,Color("4b4f52"))
	s.box(-1.9,0.05,0.35,1.9,0.066,1.6,Shaper.PLAIN,Color("3f4a4c"))
	# 门厅：玻璃隔断、横披、感应门
	s.box(-9,2.72,0,9,3.16,0.32,Shaper.GLOSS,teal)
	Parts.lit(s,-9,3.16,0,9,4.2,0.16,Color("dfeaf0"),-0.32)
	for i in 13:
		var x := (i-6)*1.5
		# 中间三根只分隔上亮窗，下方留给双扇门及两侧滑轨。
		s.box(x-.03,3.16 if absf(x)<=1.5 else 0.0,0,x+.03,4.2,.24,Shaper.GLOSS,white)
	for q in [[-9.0,-3.0],[3.0,9.0]]:
		s.box(q[0],0,0,q[1],0.35,0.2,Shaper.QUARTZ,Color("5a5f62"))
		if real:
			s.glass(Vector3(q[0],0.35,0.05),Vector3(q[1],0.35,0.05),Vector3(q[1],2.72,0.05),Vector3(q[0],2.72,0.05),Vector3.BACK)
			s.col(q[0],0,0,q[1],2.72,0.1)
		else: Parts.lit(s,q[0],0.35,0,q[1],2.72,0.1,Color("dfeaf0"),-0.42)
		s.box(q[0],1.05,0.1,q[1],1.17,0.115,Shaper.PLAIN,Color("9fc4c4"))
		for x: float in [q[0]+1.0,q[0]+3.6]:  # 门边的候诊椅
			for i in 3: s.solid_box(x+i*0.52,0.42,0.75,x+0.46+i*0.52,0.46,1.18,Shaper.CHROME,alu)
			for i in 3: s.box(x+i*0.52,0.5,0.7,x+0.46+i*0.52,0.86,0.73,Shaper.CHROME,alu)
			for k: float in [0.1,1.4]: s.box(x+k,0,0.75,x+k+0.05,0.42,1.18,Shaper.METAL,DARK)
	for k: float in [-1.0,1.0]:
		if real:
			s.glass(Vector3(k*1.5,0.06,0.03),Vector3(k*3.0,0.06,0.03),Vector3(k*3.0,2.72,0.03),Vector3(k*1.5,2.72,0.03),Vector3.BACK)
			s.box(k*1.53-0.03,0.06,0.0,k*1.53+0.03,2.72,0.12,Shaper.CHROME,alu)
			s.col(minf(k*1.5,k*3.0),0,0,maxf(k*1.5,k*3.0),2.72,0.08)
			_ramp_rail(s,k)
			continue
		s.box(minf(k*0.03,k*1.5),0.06,0.06,maxf(k*0.03,k*1.5),2.72,0.1,Shaper.GLOSS,Color("33505c"))
		Parts.lit(s,minf(k*0.08,k*1.44),0.17,0.09,maxf(k*0.08,k*1.44),2.6,0.11,Color("dfeaf0"),-0.5)
		for x: float in [k*0.05,k*1.47]: s.box(x-0.03,0.06,0.08,x+0.03,2.72,0.16,Shaper.CHROME,alu)
		for y: float in [0.06,2.6]: s.box(minf(k*0.05,k*1.47),y,0.08,maxf(k*0.05,k*1.47),y+0.1,0.16,Shaper.CHROME,alu)
		s.tube(Vector3(k*0.75,1.35,0.1),Vector3(k*0.75,1.35,0.11),0.14,0.14,18,Shaper.PLAIN,teal,true)
		s.box(minf(k*1.5,k*3.0),0.06,0.0,maxf(k*1.5,k*3.0),2.72,0.08,Shaper.GLOSS,Color("33505c"))
		_ramp_rail(s,k)
	s.box(-0.25,2.6,0.24,0.25,2.72,0.32,Shaper.GLOSS,DARK)

func _ramp_rail(s: Shaper,k: float) -> void:   # 坡道扶手
	var alu := Color("c9ced0")
	s.path([Vector3(k*8.7,0.9,0.4),Vector3(k*8.7,0.9,4.4),Vector3(k*8.7,0.5,4.6)],0.03,8,Shaper.CHROME,alu)
	for z: float in [0.5,1.8,3.1,4.3]: s.tube(Vector3(k*8.7,0,z),Vector3(k*8.7,0.9,z),0.022,0.022,8,Shaper.CHROME,alu)
	s.col(k*8.7-0.05,0,0.4,k*8.7+0.05,0.95,4.6)

# 侧楼的门：挑檐、灯箱、对开门
func _side_door(s: Shaper, tone: Color, real := false) -> void:
	var alu := Color("c9ced0")
	s.box(-4,3.2,0,4,3.42,3.5,Shaper.GLOSS,Color("eceeea"))
	Parts.lit(s,-4.08,3.18,3.4,4.08,4.1,3.56,tone,0.85,Shaper.SCREEN)
	for x: float in [-4.08,3.94]: s.box(x,3.18,0,x+0.14,4.1,3.5,Shaper.GLOSS,tone)
	for y: float in [3.14,4.08]: s.box(-4.12,y,3.38,4.12,y+0.05,3.6,Shaper.CHROME,alu)
	for i in 3: Parts.lit(s,-2.9+i*2.3,3.16,1.6,-1.7+i*2.3,3.19,1.9,Color("f4f8ff"),2.4)
	for x: float in [-3.6,3.6]:
		s.tube(Vector3(x,0,3.0),Vector3(x,3.2,3.0),0.13,0.13,18,Shaper.CHROME,alu)
		s.col(x-0.13,0,2.87,x+0.13,3.2,3.13)
	if real:
		for k: float in [-1.0,1.0]:
			s.box(minf(k*2.35,k*2.6),0,0,maxf(k*2.35,k*2.6),3.1,0.16,Shaper.GLOSS,Color("eceeea"))
			s.glass(Vector3(k*1.2,0.1,0.06),Vector3(k*2.35,0.1,0.06),Vector3(k*2.35,2.5,0.06),Vector3(k*1.2,2.5,0.06),Vector3.BACK)
			s.box(k*1.23-0.03,0.05,0.02,k*1.23+0.03,2.5,0.14,Shaper.CHROME,alu)
			s.box(minf(k*1.2,k*2.35),1.0,0.05,maxf(k*1.2,k*2.35),1.08,0.075,Shaper.PLAIN,tone)
			s.col(minf(k*1.22,k*2.4),0,0,maxf(k*1.22,k*2.4),2.5,0.12)
		s.box(-2.6,2.5,0,2.6,3.1,0.16,Shaper.GLOSS,Color("eceeea"))
		s.box(-2.2,0,0.3,2.2,0.02,2.2,Shaper.PLAIN,Color("4b4f52"))
		return
	s.box(-2.6,0,0,2.6,3.1,0.16,Shaper.GLOSS,Color("eceeea"))
	for k: float in [-1.0,1.0]:
		s.box(minf(k*0.04,k*1.2),0.1,0.16,maxf(k*0.04,k*1.2),2.5,0.2,Shaper.GLOSS,Color("33505c"))
		for x: float in [k*0.06,k*1.18]: s.box(x-0.035,0.05,0.18,x+0.035,2.55,0.25,Shaper.CHROME,alu)
		s.box(minf(k*0.05,k*1.2),1.0,0.2,maxf(k*0.05,k*1.2),1.08,0.26,Shaper.CHROME,alu)
		s.box(minf(k*1.4,k*2.4),0.9,0.16,maxf(k*1.4,k*2.4),2.4,0.18,Shaper.GLOSS,Color("33505c"))
		Parts.lit(s,minf(k*1.42,k*2.38),0.92,0.17,maxf(k*1.42,k*2.38),2.38,0.19,Color("dfeaf0"),-0.45)
	s.box(-2.2,0,0.3,2.2,0.02,2.2,Shaper.PLAIN,Color("4b4f52"))

func _cross(s: Shaper) -> void:
	for q in [[0.42,1.3],[1.3,0.42]]:
		s.box(-q[0],-q[1],0,q[0],q[1],0.3,Shaper.GLOSS,RED)
		Parts.lit(s,-q[0]+0.07,-q[1]+0.07,0.29,q[0]-0.07,q[1]-0.07,0.32,Color("e03a32"),0.9,Shaper.SCREEN)

# 楼顶大字背后的角钢架子
func _sign_frame(s: Shaper) -> void:
	for y: float in [0.9,3.2]: s.box(-9,y,0,9,y+0.08,0.08,Shaper.METAL,Color("7d858a"))
	for i in 7:
		var x := -9+i*3.0
		s.box(x-0.04,0,0,x+0.04,3.3,0.08,Shaper.METAL,Color("7d858a"))
		s.tube(Vector3(x,3.2,0),Vector3(x,0,-1.6),0.035,0.035,5,Shaper.METAL,Color("7d858a"))

# 停在急诊门口的救护车，车头朝 +Z
func _ambulance(s: Shaper) -> void:
	var white := Color("f0f1ee")
	var glass := Color("26343c")
	s.box(-0.98,0.42,-2.75,0.98,1.15,2.55,Shaper.GLOSS,white)
	s.hexa([Vector3(-0.98,1.15,-2.75),Vector3(0.98,1.15,-2.75),Vector3(0.98,1.15,1.75),Vector3(-0.98,1.15,1.75),Vector3(-0.9,2.42,-2.7),Vector3(0.9,2.42,-2.7),Vector3(0.9,2.42,0.95),Vector3(-0.9,2.42,0.95)],Shaper.GLOSS,white)
	s.hexa([Vector3(-0.96,1.12,1.6),Vector3(0.96,1.12,1.6),Vector3(0.94,0.98,2.72),Vector3(-0.94,0.98,2.72),Vector3(-0.95,1.2,1.6),Vector3(0.95,1.2,1.6),Vector3(0.92,1.04,2.7),Vector3(-0.92,1.04,2.7)],Shaper.GLOSS,white)
	s.quad(Vector3(-0.86,1.24,1.74),Vector3(0.86,1.24,1.74),Vector3(0.8,2.24,1.1),Vector3(-0.8,2.24,1.1),Vector3(0,0.54,0.84),Shaper.GLOSS,glass)
	for k: float in [-1.0,1.0]:
		var n := Vector3(k,0.06,0)
		for q in [[0.35,1.32,1.42,1.25],[-1.0,0.1,0.1,-1.0]]: s.quad(Vector3(k*0.992,1.24,q[0]),Vector3(k*0.992,1.24,q[1]),Vector3(k*0.93,2.05,q[2] if q[2]<1.3 else 1.02),Vector3(k*0.93,2.05,q[3] if q[3]<1.2 else 0.35),n,Shaper.GLOSS,glass)
		s.box(minf(k*0.985,k*0.995),0.86,-2.7,maxf(k*0.985,k*0.995),1.02,2.5,Shaper.PLAIN,RED)
		s.box(minf(k*0.985,k*0.995),0.74,-2.7,maxf(k*0.985,k*0.995),0.8,2.5,Shaper.PLAIN,Color("2d6ea8"))
		for q in [[0.09,0.27],[0.27,0.09]]: s.box(minf(k*0.94,k*0.99),1.65-q[1],-1.9-q[0],maxf(k*0.94,k*0.99),1.65+q[1],-1.9+q[0],Shaper.PLAIN,RED)
		for z: float in [-1.75,1.75]:
			s.tube(Vector3(k*0.76,0.36,z),Vector3(k*1.0,0.36,z),0.36,0.36,24,Shaper.PLAIN,Color("1c1d1f"),true)
			s.tube(Vector3(k*0.99,0.36,z),Vector3(k*1.01,0.36,z),0.21,0.19,18,Shaper.CHROME,Color("c9ced0"),true)
			for i in 5: s.box(k*1.012-0.004,0.36+sin(i*TAU/5)*0.11-0.025,z+cos(i*TAU/5)*0.11-0.025,k*1.012+0.004,0.36+sin(i*TAU/5)*0.11+0.025,z+cos(i*TAU/5)*0.11+0.025,Shaper.PLAIN,DARK)
		s.box(k*0.72-0.17,0.72,2.54,k*0.72+0.17,0.92,2.6,Shaper.CHROME,Color("e8eef0"))
		s.box(k*0.86-0.07,0.8,-2.78,k*0.86+0.07,1.12,-2.74,Shaper.GLOSS,RED)
		s.box(minf(k*0.98,k*1.18),1.28,1.3,maxf(k*0.98,k*1.18),1.5,1.42,Shaper.GLOSS,DARK)
		s.box(minf(k*0.12,k*0.72),2.42,0.3,maxf(k*0.12,k*0.72),2.58,0.62,Shaper.GLOSS,Color("2f66d0") if k<0 else Color("d8342c"))
		s.box(minf(k*0.03,k*0.86),0.5,-2.77,maxf(k*0.03,k*0.86),2.3,-2.74,Shaper.GLOSS,white)
		s.box(minf(k*0.12,k*0.76),1.4,-2.78,maxf(k*0.12,k*0.76),2.1,-2.765,Shaper.GLOSS,glass)
	s.box(-0.55,0.6,2.54,0.55,0.86,2.6,Shaper.METAL,DARK)
	for i in 4: s.box(-0.5,0.63+i*0.06,2.598,0.5,0.65+i*0.06,2.62,Shaper.CHROME,Color("a4b2bc"))
	for d: float in [-1,1]:
		var x := d*0.72
		s.box(x-0.185,0.66,2.54,x+0.185,0.95,2.59,Shaper.PLAIN,DARK)
		s.path([Vector3(d*0.88,1.2,1.775),Vector3(d*0.805,2.26,1.09),Vector3(0,2.26,1.09)],0.042,8,Shaper.PLAIN,DARK)
		s.box(d*0.98-0.035,0.39,-1.25,d*0.98+0.035,0.49,1.25,Shaper.PLAIN,DARK)
	s.box(-0.99,0.36,2.45,0.99,0.6,2.75,Shaper.GLOSS,Color("d9dbd8"))
	s.box(-0.99,0.36,-2.88,0.99,0.56,-2.72,Shaper.METAL,DARK)
	s.box(-0.26,0.42,2.75,0.26,0.56,2.76,Shaper.PLAIN,Color("2d5ca8"))
	s.col(-1,0,-2.85,1,2.45,2.75)

## 菜市场的门脸。里头由 沿街内景.gd 在人走近时搭
func _market(root: Node3D, p: Dictionary) -> void:
	var o := Node3D.new()
	o.position = Vector3(p.gx,0,p.gz)
	o.rotation.y = p.gyaw
	root.add_child(o)
	var size := "%.2f×%d×%.1f" % [p.unit,p.span,p.fh]
	_model(o,"市场门脸"+size,Bazaar.portal.bind(p),Vector3.ZERO)
	_label(o,p.n,Vector3(0,p.fh*0.67+0.10+p.fh*0.155,0.35),minf(0.72,p.wide*0.8/p.n.length()),Color("fff3cf"))
	var door := _model(o,"市场卷帘"+size,Bazaar.shutter.bind(p),Vector3.ZERO)
	_label(door,"营业时间 6:00—19:30",Vector3(0,1.45,0.06),0.15,Color("2c4a40"))
	root.set_meta("shutter",[door,p])
	_roll(root,Vector3(p.gx,0,p.gz)+Vector3.UP*50)

## 到点落闸，场里还有你就先不落
func _roll(root: Node3D, at_: Vector3) -> void:
	var q: Array = root.get_meta("shutter")
	var door: Node3D = q[0]
	var inner = city._details.interiors
	var shut: bool = not Bazaar.is_open(inner.hour) and not (inner.bazaar.get("place",{}).get("core")==q[1].core and inner.inside(inner.bazaar,at_))
	if door.visible==shut and door.has_meta("set"): return
	door.set_meta("set",true)
	door.visible = shut
	for body in door.find_children("*","StaticBody3D",true,false): body.collision_layer = 1 if shut else 0

func _board(root: Node3D, p: Dictionary) -> void:
	var o := Node3D.new()
	o.position = Vector3(p.gx,0,p.gz)
	o.rotation.y = p.gyaw
	root.add_child(o)
	var market: bool = p.k=="菜市场"
	_model(o,p.k+"牌",func(s: Shaper) -> void:
		s.box(-5,2.7,0.32,5,3.75,0.62,Shaper.PAINT,GREEN if market else Color("2d6ea8")),Vector3.ZERO)
	_label(o,p.n,Vector3(0,3.22,0.66),minf(0.75,8.6/p.n.length()),Color.WHITE)
