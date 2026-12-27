extends "res://脚本/单位.gd"
## 在住宅中心花园和月城公园各布置一个可步行进入的维护班。
## 工单要走到工具和损坏的实物前，按住 E 操作；灯、花、枝条当场变化。
const Carry := preload("res://脚本/搬货.gd")
const Work := preload("res://脚本/场地维护活计.gd")
const PARK_AT := Vector2(-252,1373)
const PARK := 2
const PROPERTY := 1
const NO_TRIAL := "现在没有人在班房，白天再来"
const PITCH := "从值班台领一件实际维护工单，带着工具干活，干完当面结账。"
const JOBS := {PROPERTY:"物业维护员",PARK:"园林工"}
const COAT := Color("39785b")
const PAVEMENT := Color("aca69b")
const SOIL := Color("5a4032")
const WOOD := Color("796e56")
const BLUE := Color("397e9d")
const FLOWERS := [Color("e9b93b"),Color("d66c81"),Color("dbd6a1")]
var kind := PROPERTY
var ASK := ["来应聘维护班？之前干过吗？","那就好。","没事，跟着现场设备上的提示学。","先从值班台工具架拿工具，把现场出了问题的东西修好。底薪45，按件另算。先试一件？"]
var board: Label3D
var kit: Node3D
var locker: StaticBody3D
var kit_spot: StaticBody3D
var sites: Array[Node3D] = []
var active_parts: Array[Node3D] = []
var repaired_parts: Array[Node3D] = []
var prompts: Array[Label3D] = []
var points: Array[StaticBody3D] = []
var lights: Array[OmniLight3D] = []
var completed: Array[bool] = [false,false,false]
var held := false
var _slow := 0.0
var carried: String = ""
var carry := Carry.new()
var filled := false
var tap: StaticBody3D

class Shift extends "res://脚本/岗位.gd":
	func locker() -> void:
		if trying: return say("先做完手里这件试工")
		super()
	func _refuse() -> String:
		for u in world.city.units:
			if u!=unit and u.post.trying: return "先完成手里的试工"
		return super()

static func settle(places: Array) -> Array[Node3D]:
	var best := {}
	var best_dist := INF
	for p: Dictionary in places:
		if not p.k in ["板楼","高层"] or p.get("hx",0)<20 or p.has("quiet") or not p.has("gyaw"): continue
		var d := Vector2(p.x,p.z).distance_to(Vector2(-71,170))
		if d<best_dist:
			best_dist = d
			best = p
	var list: Array[Node3D] = []
	if not best.is_empty():
		var home = load("res://脚本/场地维护.gd").new()
		home.setup(PROPERTY,best.n,Transform3D(Basis(Vector3.UP,best.yaw),Vector3(best.x,0.065,best.z)).translated_local(Vector3(6.15,0,5.3)))
		list.append(home)
	var park = load("res://脚本/场地维护.gd").new()
	park.setup(PARK,"月城公园",Transform3D(Basis.IDENTITY,Vector3(PARK_AT.x,0.08,PARK_AT.y)))
	list.append(park)
	return list

func setup(id: int,place: String,frame: Transform3D) -> void:
	kind = id
	name = place+("物业服务站" if kind==PROPERTY else "园林维护站")
	boss = "赵师傅" if kind==PROPERTY else "梁师傅"
	trade = "房地产" if kind==PROPERTY else "园林环境"
	post.free()
	post = Shift.new()
	shift = Vector2(7,19)
	transform = frame
	gate = Vector3(0,0,2.25)
	doorway = 1.5

func build() -> void:
	add_child(carry)
	var w := 1.40 if kind==PROPERTY else 4.9
	var z := 2.1 if kind==PROPERTY else 4.6
	var limits := PackedVector2Array()
	for q: Vector3 in [Vector3(-w,0,-z),Vector3(w,0,-z),Vector3(w,0,z),Vector3(-w,0,z)]:
		var v := transform*q
		limits.append(Vector2(v.x,v.z))
	get_parent().clear_props(limits)
	var s := Shaper.quick()
	if kind==PROPERTY:
		s.solid_box(-1.35,-0.07,-2.05,1.35,0.03,1.8,Shaper.CONCRETE,PAVEMENT)
	else:
		s.solid_box(-4.8,-0.08,-4.4,4.8,0.02,4.4,Shaper.CONCRETE,PAVEMENT)
		for x: float in [-4.6,4.6]:
			s.box(x-0.05,0.02,-4.3,x+0.05,0.14,4.3,Shaper.CONCRETE,Color("93846e"))
	# 屋顶和背板、窄工作台。三面敞开，不挡园路和住宅主路。
	s.solid_box(-1.33,0.04,-1.9,1.33,2.37,-1.76,Shaper.PAINT,Color("d1d1c1"))
	s.solid_box(-1.43,2.37,-1.98,1.43,2.57,0.23,Shaper.METAL,COAT)
	for x: float in [-1.27,1.27]:
		s.solid_box(x-0.045,0,-0.03,x+0.045,2.37,0.06,Shaper.METAL,DARK)
	s.solid_box(-0.53,0.05,-0.91,0.29,0.76,-0.45,Shaper.WOOD,WOOD)
	s.box(-0.56,0.76,-0.96,0.32,0.81,-0.42,Shaper.BOARD,Color("e4d4b8"))
	s.solid_box(0.75,0.04,-1.64,1.23,1.83,-0.65,Shaper.METAL,Color("829d9a"))
	for y: float in [0.35,0.88,1.4]:
		s.box(0.82,y,-0.644,1.16,y+0.03,-0.62,Shaper.PLAIN,DARK)
	_done(s,"维护班房")
	_word(String(name),Vector3(0,2.47,0.245),0.18,WHITE)
	_word("更衣柜",Vector3(0.99,1.42,-0.61),0.09,WHITE)
	_chief(_person(kind==PARK,"保安队长" if kind==PROPERTY else "保洁员",48,911+kind),Vector3(-0.13,0.03,-1.29),PI)
	_red_paper(Transform3D(Basis.from_scale(Vector3.ONE*0.62),Vector3(-0.87,1.65,-1.72)), "招 "+JOBS[kind],"07:00 — 19:00\n年满十八 · 试工\n当天结账")
	locker = Spot.make(self,Vector3(0.99,0.03,-0.59),Vector3(0.48,1.78,0.12),"",post.locker)
	locker.words = post.locker_words
	board = _word("找师傅试工",Vector3(0,2.14,0.09),0.1,DARK)
	board.outline_size = 6
	kit = Node3D.new()
	add_child(kit)
	kit.position = Vector3(-0.96,0.22,0.15)
	_support(kit)
	kit_spot = Spot.make(kit,Vector3(0,0,0.01),Vector3(0.6,0.96,0.56),"",_take)
	kit_spot.words = func() -> String: return "工具架 · "+("取"+post.piece.tool if post.piece and not held else "放回工具" if held else "先找师傅试工")
	if kind==PROPERTY: _property()
	else: _park()

func _support(parent: Node3D) -> void:
	var s := Shaper.quick()
	s.solid_box(-0.3,0,-0.27,0.3,0.08,0.27,Shaper.METAL,DARK)
	s.box(-0.25,0.08,-0.22,0.25,0.42,0.22,Shaper.PAINT,Color("d7a852"))
	s.box(-0.29,0.42,-0.25,0.29,0.47,0.25,Shaper.METAL,DARK)
	s.path([Vector3(-0.13,0.47,0),Vector3(-0.13,0.6,0),Vector3(0.13,0.6,0),Vector3(0.13,0.47,0)],0.035,8,Shaper.PAINT,DARK)
	parent.add_child(s.build("工具箱"))

func _spot(i: int,at: Vector3,extent: Vector3,label: String) -> Node3D:
	var node := Node3D.new()
	add_child(node)
	node.position = at
	sites.append(node)
	var p := Spot.make(node,Vector3.ZERO,extent,"",_operate.bind(i))
	p.words = _prompt.bind(i)
	points.append(p)
	prompts.append(_word(label,Vector3(0,extent.y+0.10,0.36),0.10,WHITE,0,node))
	prompts[-1].outline_size = 6
	return node

func _model(s: Shaper,parent: Node3D,title: String) -> Node3D:
	var m := s.build(title)
	parent.add_child(m)
	return m

func _property() -> void:
	# 照明设施、电控门按钮与物业告示板都沿着班房旁的走道，可从两边靠拢。
	var s: Shaper
	var n := _spot(0,Vector3(1.08,0.03,1.3),Vector3(0.34,1.7,0.35),"公共照明")
	s = Shaper.quick()
	s.tube(Vector3.ZERO,Vector3(0,1.66,0),0.045,0.045,10,Shaper.METAL,DARK,true)
	s.box(-0.16,1.62,-0.12,0.16,1.84,0.12,Shaper.METAL,DARK)
	s.box(-0.12,0.05,-0.14,0.12,0.15,0.14,Shaper.CONCRETE,PAVEMENT)
	_model(s,n,"灯杆")
	s = Shaper.quick()
	s.box(-0.13,1.62,-0.14,0.13,1.76,0.14,Shaper.PLAIN,Color("767b78"))
	active_parts.append(_model(s,n,"坏灯罩"))
	s = Shaper.quick()
	s.box(-0.13,1.62,-0.14,0.13,1.76,0.14,Shaper.GLOW,Color("fff1be"))
	repaired_parts.append(_model(s,n,"新灯罩"))
	var l := OmniLight3D.new()
	n.add_child(l)
	l.position.y = 1.56
	l.omni_range = 6.0
	l.light_color = Color("fff0ba")
	l.light_energy = 1.6
	lights.append(l)
	n = _spot(1,Vector3(-1.08,0.03,1.35),Vector3(0.42,1.34,0.4),"门禁呼叫")
	s = Shaper.quick()
	s.solid_box(-0.17,0,-0.12,0.17,0.95,0.12,Shaper.METAL,Color("9da5ae"))
	s.solid_box(-0.21,0.95,-0.15,0.21,1.34,0.15,Shaper.METAL,DARK)
	for i in 4: s.box(-0.12,1.22+i*0.018,0.15,0.12,1.23+i*0.018,0.162,Shaper.PLAIN,Color("667074"))
	_model(s,n,"门禁立柱")
	for ok: bool in [false,true]:
		s = Shaper.quick()
		s.ell(Vector3(0,1.064,0.167),Vector3(0.065,0.065,0.023),10,6,Shaper.GLOW,COAT.lightened(0.5) if ok else Color("dd4838"))
		if ok: repaired_parts.append(_model(s,n,"正常按钮"))
		else: active_parts.append(_model(s,n,"故障按钮"))
	n = _spot(2,Vector3(-0.82,0.03,-1.2),Vector3(0.55,1.16,0.31),"巡查告示")
	s = Shaper.quick()
	s.solid_box(-0.26,0,-0.1,0.26,0.95,0.14,Shaper.WOOD,WOOD)
	s.box(-0.28,0.86,-0.13,0.28,1.18,0.15,Shaper.PLAIN,Color("c8bb9a"))
	_model(s,n,"告示栏")
	for ok: bool in [false,true]:
		s = Shaper.quick()
		s.box(-0.21,0.9,0.151,0.21,1.13,0.154,Shaper.PLAIN,Color("eae3c9") if ok else Color("7d7269"))
		for i in 3: s.box(-0.15,0.95+i*0.054,0.155,0.13,0.957+i*0.054,0.159,Shaper.PLAIN,Color("5c665f") if ok else DARK)
		if ok: repaired_parts.append(_model(s,n,"新巡查牌"))
		else: active_parts.append(_model(s,n,"旧巡查牌"))
	for i in 3: _state(i,false)

func _park() -> void:
	var s := Shaper.quick()
	# 真实水龙头和小花床、修剪带；班房外面几步，没有封闭流程。
	s.solid_box(-4.2,0.03,-3.65,-3.2,0.65,-2.65,Shaper.CONCRETE,Color("b6c3b9"))
	s.box(-4.08,0.58,-3.53,-3.32,0.66,-2.77,Shaper.PLAIN,BLUE)
	s.path([Vector3(-3.7,0,-3.66),Vector3(-3.7,0.96,-3.66),Vector3(-3.7,0.96,-3.22),Vector3(-3.7,0.83,-3.22)],0.036,8,Shaper.CHROME,STEEL)
	_done(s,"灌溉水池")
	tap = Spot.make(self,Vector3(-3.7,0.63,-3.3),Vector3(0.65,0.52,0.65),"水龙头 · 装水",_fill)
	var n := _spot(0,Vector3(-3.2,0.03,0.4),Vector3(1.4,0.75,0.65),"补水花床")
	_bed(n)
	for ok: bool in [false,true]:
		s = Shaper.quick()
		s.box(-0.68,0.31,-0.3,0.68,0.327,0.3,Shaper.SOIL,SOIL.darkened(0.34) if ok else SOIL.lightened(0.25))
		for i in 8:
			var p := Vector3(-0.58+float(i%4)*0.38,0.325,-0.16+float(i/4)*0.24)
			s.tube(p,p+Vector3(0.05 if not ok else 0,0.19 if ok else 0.11,0),0.013,0.008,6,Shaper.PLAIN,COAT)
			s.ell(p+Vector3(0.05,0.26 if ok else 0.14,0),Vector3(0.105,0.045,0.095) if ok else Vector3(0.065,0.03,0.06),10,6,Shaper.PLAIN,FLOWERS[i%3] if ok else Color("8b8255"))
		if ok: repaired_parts.append(_model(s,n,"湿土与鲜花"))
		else: active_parts.append(_model(s,n,"干土和萎蔫花株"))
	n = _spot(1,Vector3(3.0,0.03,-2.4),Vector3(1.6,1.65,0.85),"修剪绿篱")
	for ok: bool in [false,true]:
		s = Shaper.quick()
		for i in 6:
			var p := Vector3(-0.65+i*0.25,0.28,0)
			s.tube(Vector3(p.x,0,0),Vector3(p.x,0.8,0),0.045,0.024,8,Shaper.WOOD,WOOD)
			s.ell(p+Vector3.UP*0.53,Vector3(0.38,0.38,0.37),12,8,Shaper.PLAIN,COAT.lerp(Color("6f9c55"),float(i%3)*0.23))
			if not ok:
				s.path([p,p+Vector3(0.05,1.07+0.04*(i%3),0.16)],0.025,6,Shaper.WOOD,WOOD)
				s.ell(p+Vector3(0.04,1.12+0.04*(i%3),0.16),Vector3(0.22,0.31,0.25),10,8,Shaper.PLAIN,Color("5b8c48"))
		if ok: repaired_parts.append(_model(s,n,"齐平绿篱"))
		else: active_parts.append(_model(s,n,"徒长绿篱"))
	n = _spot(2,Vector3(2.9,0.03,1.9),Vector3(1.4,0.76,0.65),"补栽花苗")
	_bed(n)
	for ok: bool in [false,true]:
		s = Shaper.quick()
		for i in 6:
			var p := Vector3(-0.52+float(i%3)*0.52,0.33,-0.17+float(i/3)*0.29)
			if not ok and i%2==0:
				s.ell(p,Vector3(0.12,0.015,0.10),8,5,Shaper.SOIL,SOIL.darkened(0.4))
			else:
				s.tube(p,p+Vector3.UP*0.19,0.012,0.008,6,Shaper.PLAIN,COAT)
				s.ell(p+Vector3.UP*0.21,Vector3(0.09,0.055,0.09),10,6,Shaper.PLAIN,FLOWERS[i%3])
				for dir: float in [-1,1]:
					s.leaf(p+Vector3.UP*0.09,Vector3(dir,0.4,0),0.15,0.07,COAT,0.02)
		if ok: repaired_parts.append(_model(s,n,"补全的花苗"))
		else: active_parts.append(_model(s,n,"缺株"))
	for i in 3: _state(i,false)

func _bed(n: Node3D) -> void:
	var s := Shaper.quick()
	s.solid_box(-0.77,0,-0.4,0.77,0.31,0.4,Shaper.BRICK,Color("9e866b"))
	s.box(-0.7,0.31,-0.33,0.7,0.32,0.33,Shaper.SOIL,SOIL)
	_model(s,n,"石砌花床")

func _state(i: int,ok: bool) -> void:
	completed[i] = ok
	active_parts[i].visible = not ok
	repaired_parts[i].visible = ok
	if kind==PROPERTY and i==0: lights[0].visible = ok

func link(t: Travel,owner_hud) -> void:
	link_post(JOBS[kind],t,owner_hud)
	carry.setup(player)

func trial(): return order(0) if boss_in() else null
func next_piece():
	if not boss_in(): return null
	return order((post.row().done+post.today())%3)
func order(i: int):
	var p := Work.new()
	p.setup(kind,i)
	return p

func _changed() -> void:
	super()
	if board and not post.piece: board.text = "找"+boss+"试工 · 工服在柜里" if post.hiring() else "上岗请换工服 · 领钱找师傅"

func geared(_on: bool) -> void:
	pass

func _take() -> void:
	if not post.piece: return post.say("先领一件工单")
	if held:
		_put()
		return
	var why := carry.take({title=post.piece.tool,down_words="放下维护工具（不算完成）",down=_put})
	if why: return post.say(why)
	held = true
	filled = false
	carried = post.piece.tool
	carry._node.mesh = _tool_mesh(post.piece.index)
	board.text = post.piece.step()
	post.say("拿好"+carried+"，"+post.piece.step())

func _put() -> void:
	if carry.held: carry.clear()
	held = false
	filled = false
	carried = ""
	if post.piece:
		post.piece.progress = 0.0
		board.text = post.piece.step()
	_held = null

func _fill() -> void:
	if not post.piece or kind!=PARK or post.piece.index!=0 or not held:
		return post.say("带上浇水工单的水壶，再来接水")
	if filled: return post.say("壶已经装满")
	filled = true
	board.text = post.piece.step()
	post.say("接满了水，去干花床浇水")

func _tool_mesh(i: int) -> Mesh:
	var s := Shaper.quick()
	if kind==PARK and i==0:
		s.lathe(Vector3.ZERO,[[0.14,0],[0.15,0.025],[0.15,0.21],[0.10,0.25],[0.08,0.25],[0.08,0.21]],18,Shaper.PAINT,BLUE)
		s.path([Vector3(0.13,0.09,0),Vector3(0.22,0.11,0),Vector3(0.37,0.23,0)],0.027,8,Shaper.PAINT,BLUE)
		s.ell(Vector3(0.37,0.24,0),Vector3(0.055,0.04,0.055),12,6,Shaper.PAINT,DARK)
		s.path([Vector3(-0.145,0.08,0),Vector3(-0.24,0.13,0),Vector3(-0.24,0.26,0),Vector3(-0.08,0.26,0)],0.022,8,Shaper.PAINT,BLUE)
	elif kind==PARK and i==1:
		for k: float in [-1,1]:
			s.path([Vector3(k*0.1,0,0.16),Vector3(k*0.035,0.05,0.02),Vector3(k*0.09,0.1,-0.17)],0.026,8,Shaper.CHROME,STEEL)
			s.tube(Vector3(k*0.1,0,0.16),Vector3(k*0.05,0.045,0.04),0.035,0.034,10,Shaper.PAINT,Color("d59b34"),true)
	elif kind==PARK and i==2:
		for x: float in [-0.08,0.08]:
			s.lathe(Vector3(x,0,0),[[0.06,0],[0.09,0.13],[0.085,0.14],[0,0.14]],12,Shaper.PLAIN,SOIL)
			s.tube(Vector3(x,0.13,0),Vector3(x,0.28,0),0.008,0.006,6,Shaper.PLAIN,COAT)
			s.ell(Vector3(x,0.26,0),Vector3(0.1,0.07,0.06),10,6,Shaper.PLAIN,COAT)
	else:
		s.box(-0.18,0,-0.13,0.18,0.26,0.13,Shaper.PAINT,Color("d7a852"))
		s.box(-0.19,0.23,-0.14,0.19,0.27,0.14,Shaper.METAL,DARK)
		s.path([Vector3(-0.07,0.27,0),Vector3(-0.07,0.32,0),Vector3(0.07,0.32,0),Vector3(0.07,0.27,0)],0.018,8,Shaper.METAL,DARK)
	return s.mesh()

func _operate(i: int) -> void:
	if post.piece: post.piece.use(i)
	else: post.say("物业和园林的实物在这里维护，先去班房领活")

func _prompt(i: int) -> String:
	if not post.piece: return prompts[i].text+" · "+("正常" if completed[i] else "待维护")
	if post.piece.index!=i: return prompts[i].text+" · 不是这件工单"
	return "按住 E "+post.piece.action if held and (not post.piece.needs_water() or filled) else post.piece.step()

func begin_work(i: int) -> void:
	_state(i,false)
	_put()
	board.text = post.piece.step()

func finish_work(i: int) -> void:
	_state(i,true)
	_put()
	board.text = "已验收 · 钱记到账"

func clear_work() -> void:
	_put()
	if board: board.text = "等下一工单 · 工钱找师傅"

func _physics_process(dt: float) -> void:
	if not world or not board: return
	_slow -= dt
	if _slow<=0:
		_slow = 0.4
		_awake = world.in_city and global_position.distance_to(player.global_position)<120.0
		visible = _awake
		if not _awake and post.duty and not post.piece: post.leave()
		if _awake:
			post.remind()
			if not boss_in() and post.trying: post._abandon()
	if _awake: _tick_chief(dt)
