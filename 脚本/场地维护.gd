extends "res://脚本/单位.gd"
## 在住宅中心花园和月城公园各布置一个可步行进入的维护班。
## 工单要走到工具和损坏的实物前，按住 E 操作；灯、花、枝条当场变化。
const Service := preload("res://脚本/服务预约账.gd")
const Carry := preload("res://脚本/搬货.gd")
const Climate := preload("res://脚本/日历天气.gd")
const Art := preload("res://脚本/维护陈设.gd")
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
var canopy: OmniLight3D
var canopy_lens: Node3D
var tap_flow: MultiMeshInstance3D
var tap_timer := 0.0
var fx: Array[MultiMeshInstance3D] = []
var trim_shoots: Array[Node3D] = []
var seedlings: Array[Node3D] = []
var wet_patch: Node3D
var tool_display: Array[Node3D] = []
var _effect_index := -1
var status_tags: Array[Label3D] = []
var season_meshes: Array[Node3D] = []
var _quarter := -1
var notice_sheet: Node3D
var basin_ripples: Array[MeshInstance3D] = []
var clerk_sign: Label3D
var clipboard_pen: MeshInstance3D
var check_points: Array[StaticBody3D] = []
var check_labels: Array[Label3D] = []
var check_labels2: Array[Label3D] = []
var check_readings: Array[Label3D] = []
var _provisional := -1
var _idle_near := false
var _service_worker := Errands.Walker.new()
var _service_id := -1
var _service_index := -1
var _service_phase := 0
var _service_elapsed := 0.0
var _service_tool: MeshInstance3D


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
	Art.paving(s,kind==PARK,1.35 if kind==PROPERTY else 4.8,2.05 if kind==PROPERTY else 4.4)
	Art.booth(s,kind==PARK)
	Art.context(s,kind==PARK)
	if kind==PARK: Art.garden_detail(s)
	_done(s,"维护班房")
	_word(String(name),Vector3(0,2.477,0.283),0.165,WHITE)
	_word("更衣柜",Vector3(0.99,1.42,-0.60),0.085,DARK)
	_word("居民 · 设施 · 报修" if kind==PROPERTY else "苗圃 · 灌溉 · 巡养",Vector3(0,1.91,-1.72),0.105,DARK)
	_word("巡检点位  ·  作业记录",Vector3(0.10,1.74,-1.700),0.077,DARK)
	clerk_sign = _word("今日值班",Vector3(0.10,1.28,-1.700),0.075,Color("375b50"))
	clerk_sign.outline_size = 2
	var pen := Shaper.quick()
	pen.tube(Vector3(0,-0.025,0),Vector3(0,0.11,0),0.006,0.005,8,Shaper.PAINT,Color("405c74"),true)
	pen.tube(Vector3(0,-0.037,0),Vector3(0,-0.025,0),0.001,0.006,7,Shaper.CHROME,STEEL)
	clipboard_pen = _done(pen,"领班记录笔")
	clipboard_pen.hide()

	canopy = _lamp(Vector3(0,2.27,-0.78),4.1,0.72)
	canopy.light_color = Color("fff0d3")
	var lens := Shaper.quick()
	Parts.lit(lens,-0.54,2.30,-0.847,0.54,2.326,-0.744,Color("fff1d1"),1.4)
	canopy_lens = _done(lens,"值班灯带")
	canopy.visible = false
	canopy_lens.hide()
	_chief(_person(kind==PARK,"保安队长" if kind==PROPERTY else "保洁员",48,911+kind),Vector3(-0.13,0.03,-1.29),PI)
	_red_paper(Transform3D(Basis.from_scale(Vector3.ONE*0.62),Vector3(-0.87,1.65,-1.72)), "招 "+JOBS[kind],"07:00 — 19:00\n年满十八 · 试工\n当天结账")
	locker = Spot.make(self,Vector3(0.99,0.03,-0.59),Vector3(0.48,1.78,0.12),"",post.locker)
	locker.words = post.locker_words
	board = _word("找师傅试工",Vector3(0,2.18,0.229),0.085,DARK)
	board.outline_size = 6
	kit = Node3D.new()
	add_child(kit)
	kit.position = Vector3(-0.96,0.22,0.15)
	_support(kit)
	kit_spot = Spot.make(kit,Vector3(0,0,0.01),Vector3(0.6,0.96,0.56),"",_take)
	kit_spot.words = func() -> String: return "工具架 · "+("取"+post.piece.tool if post.piece and not held else "放回工具" if held else "先找师傅试工")
	if kind==PROPERTY: _property()
	else: _park()
	_build_checks()
	# 工具架上有真实的待领器具，领取后对应工具从架上移到手里。
	for i in 3:
		var m := MeshInstance3D.new()
		kit.add_child(m)
		m.name = "待领工具%d"%i
		m.mesh = _tool_mesh(i)
		m.position = Vector3(0,0.64,0)
		m.scale = Vector3.ONE*0.8
		m.hide()
		tool_display.append(m)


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
	# 原交互碰撞位置不变，浮字落实为真正的设备铭牌，立柱在装置中心后部。
	var card := Shaper.quick()
	var y := extent.y+0.075
	var z := 0.35
	var w := maxf(0.23,0.07*label.length())
	card.box(-w,y-0.11,z-0.025,w,y+0.12,z-0.006,Shaper.PAINT,Color("334c55") if kind==PROPERTY else Color("3f6757"))
	card.box(-w+0.012,y-0.10,z-0.006,w-0.012,y+0.106,z-0.002,Shaper.VENEER,Color("d8e0d4"))
	card.box(-0.014,extent.y-0.07,z-0.02,0.014,y-0.10,z,Shaper.SATIN_STEEL,STEEL)
	_model(card,node,"设备铭牌")
	prompts.append(_word(label,Vector3(0,y+0.048,z+0.002),0.078,DARK,0,node))
	prompts[-1].outline_size = 0
	var state := _word("待维护",Vector3(0,y-0.056,z+0.002),0.064,Color("8d572a"),0,node)
	status_tags.append(state)
	return node

func _model(s: Shaper,parent: Node3D,title: String) -> Node3D:
	var m := s.build(title)
	parent.add_child(m)
	return m

func _property() -> void:
	# 照明设施、电控门按钮与物业告示板都沿着班房旁的走道，可从两边靠拢。
	var s: Shaper
	var n := _spot(0,Vector3(1.08,0.03,1.3),Vector3(0.38,1.9,0.38),"公共照明")
	s = Shaper.quick()
	s.lathe(Vector3.ZERO,[[0.15,0.0],[0.15,0.09],[0.11,0.14],[0.075,0.22],[0.047,0.28],[0.047,1.53],[0.085,1.58]],12,Shaper.SATIN_STEEL,Color("61716e"))
	s.box(-0.17,1.57,-0.145,0.17,1.62,0.145,Shaper.METAL,DARK)
	s.box(-0.19,1.81,-0.165,0.19,1.86,0.165,Shaper.PAINT,DARK)
	for x: float in [-0.15,0.15]:
		for z: float in [-0.13,0.13]:
			s.box(x-0.014,1.62,z-0.014,x+0.014,1.81,z+0.014,Shaper.SATIN_STEEL,STEEL)
	s.box(-0.17,0.0,-0.17,0.17,0.065,0.17,Shaper.CONCRETE,PAVEMENT)
	for x: float in [-0.12,0.12]:
		for z: float in [-0.12,0.12]:
			s.tube(Vector3(x,0.065,z),Vector3(x,0.085,z),0.012,0.012,6,Shaper.SATIN_STEEL,STEEL,true)
	_model(s,n,"灯杆")
	s = Shaper.quick()
	s.box(-0.137,1.63,-0.13,0.137,1.805,0.13,Shaper.FROST,Color("737b77"))
	s.path([Vector3(-0.09,1.79,0.131),Vector3(-0.03,1.73,0.131),Vector3(0.005,1.735,0.131),Vector3(0.073,1.649,0.131)],0.003,5,Shaper.PLAIN,DARK)
	active_parts.append(_model(s,n,"坏灯罩"))
	s = Shaper.quick()
	Parts.lit(s,-0.137,1.63,-0.13,0.137,1.805,0.13,Color("fff2c9"),2.45)
	repaired_parts.append(_model(s,n,"新灯罩"))
	var l := OmniLight3D.new()
	n.add_child(l)
	l.position.y = 1.56
	l.omni_range = 6.0
	l.light_color = Color("fff0ba")
	l.light_energy = 1.6
	l.distance_fade_enabled = true
	l.distance_fade_begin = 32
	l.distance_fade_length = 10
	lights.append(l)
	n = _spot(1,Vector3(-1.08,0.03,1.35),Vector3(0.42,1.34,0.4),"门禁呼叫")
	s = Shaper.quick()
	s.solid_box(-0.17,0,-0.12,0.17,0.95,0.12,Shaper.METAL,Color("9da5ae"))
	s.solid_box(-0.21,0.95,-0.15,0.21,1.34,0.15,Shaper.METAL,DARK)
	s.box(-0.20,0.97,0.15,0.20,1.34,0.161,Shaper.SATIN_STEEL,Color("b7bec1"))
	s.box(-0.145,1.175,0.162,0.145,1.323,0.169,Shaper.GLOSS,DARK)
	s.ell(Vector3(0.0,1.282,0.171),Vector3(0.031,0.031,0.014),10,6,Shaper.CHROME,STEEL)
	for i in 5: s.box(-0.10,1.195+i*0.012,0.170,0.10,1.199+i*0.012,0.174,Shaper.PLAIN,DARK)
	for x: float in [-0.155,0.155]:
		s.ell(Vector3(x,0.991,0.168),Vector3(0.009,0.009,0.005),8,5,Shaper.SATIN_STEEL,DARK)
	s.tube(Vector3(0,1.064,0.163),Vector3(0,1.064,0.178),0.077,0.077,14,Shaper.SATIN_STEEL,DARK,true)
	_model(s,n,"门禁立柱")
	for ok: bool in [false,true]:
		s = Shaper.quick()
		var tint := Color("76e8a4") if ok else Color("f36552")
		Parts.lit(s,-0.045,1.022,0.18,0.045,1.106,0.185,tint,1.4)
		s.ell(Vector3(0,1.064,0.183),Vector3(0.06,0.06,0.014),12,8,Shaper.GLOSS,tint)
		if ok: repaired_parts.append(_model(s,n,"正常按钮"))
		else: active_parts.append(_model(s,n,"故障按钮"))
	n = _spot(2,Vector3(-0.82,0.03,-1.2),Vector3(0.55,1.16,0.31),"巡查告示")
	s = Shaper.quick()
	s.solid_box(-0.26,0,-0.1,0.26,0.95,0.14,Shaper.WOOD,WOOD)
	s.box(-0.28,0.86,-0.13,0.28,1.18,0.15,Shaper.VENEER,Color("b4a184"))
	for x: float in [-0.275,0.275]: s.box(x-0.025,0.855,0.15,x+0.025,1.185,0.175,Shaper.SATIN_STEEL,STEEL)
	s.box(-0.28,1.16,0.15,0.28,1.185,0.175,Shaper.SATIN_STEEL,STEEL)
	_model(s,n,"告示栏")
	for ok: bool in [false,true]:
		s = Shaper.quick()
		s.box(-0.21,0.9,0.151,0.21,1.13,0.154,Shaper.PLAIN,Color("eae3c9") if ok else Color("7d7269"))
		for i in 3: s.box(-0.15,0.95+i*0.054,0.155,0.13,0.957+i*0.054,0.159,Shaper.PLAIN,Color("5c665f") if ok else DARK)
		if ok: repaired_parts.append(_model(s,n,"新巡查牌"))
		else: active_parts.append(_model(s,n,"旧巡查牌"))
	s = Shaper.quick()
	s.box(-0.21,-0.115,-0.003,0.21,0.115,0.003,Shaper.PLAIN,Color("f0eee2"))
	s.box(-0.17,0.06,0.005,0.17,0.08,0.008,Shaper.PAINT,Color("536e7b"))
	for i in 4: s.box(-0.145,-0.075+i*0.033,0.005,0.145,-0.07+i*0.033,0.008,Shaper.PLAIN,Color("899d95"))
	notice_sheet = _model(s,n,"手持新巡查告示")
	notice_sheet.position = Vector3(0.0,1.015,0.194)
	notice_sheet.hide()
	for i in 3: _state(i,false)

func _park() -> void:
	var s := Shaper.quick()
	# 真实水龙头和小花床、修剪带；班房外面几步，没有封闭流程。
	s.solid_box(-4.2,0.03,-3.65,-3.2,0.53,-2.65,Shaper.TERRAZZO,Color("b6c3b9"))
	for x: float in [-4.2,-3.28]: s.box(x,0.53,-3.65,x+0.08,0.65,-2.65,Shaper.SATIN_STEEL,STEEL)
	for z: float in [-3.65,-2.73]: s.box(-4.2,0.53,z,-3.2,0.65,z+0.08,Shaper.SATIN_STEEL,STEEL)
	s.box(-4.11,0.545,-3.56,-3.29,0.557,-2.74,Shaper.CERAMIC,Color("738b86"))
	s.tube(Vector3(-3.7,0.558,-3.15),Vector3(-3.7,0.561,-3.15),0.077,0.077,14,Shaper.SATIN_STEEL,DARK,true)
	for i in 4: s.box(-3.75,0.562,-3.19+i*0.024,-3.65,0.565,-3.183+i*0.024,Shaper.PLAIN,STEEL)
	s.box(-4.06,0.56,-3.48,-3.78,0.563,-2.81,Shaper.GLOSS,Color("577e82"))
	s.path([Vector3(-3.7,0,-3.66),Vector3(-3.7,0.96,-3.66),Vector3(-3.7,0.96,-3.22),Vector3(-3.7,0.83,-3.22)],0.036,8,Shaper.CHROME,STEEL)
	for j in 3:
		s.at(-3.7,0.96,-3.66,j*TAU/3.0)
		s.box(-0.071,0.002,-0.013,0.071,0.026,0.013,Shaper.PAINT,BLUE)
		s.pop()
	_done(s,"灌溉水池")
	tap_flow = _particles(self,"接水水流",10,Color("82baca"),0.021)
	# 小幅水面涟漪，只有龙头实际接水才显示；材质与网格共用。
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.046
	ring_mesh.outer_radius = 0.050
	ring_mesh.rings = 16
	ring_mesh.ring_segments = 6
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color("97c7c8")
	ring_mat.roughness = 0.22
	ring_mesh.material = ring_mat
	for j in 2:
		var ring := MeshInstance3D.new()
		ring.mesh = ring_mesh
		add_child(ring)
		ring.position = Vector3(-3.7,0.57,-3.25)
		ring.hide()
		basin_ripples.append(ring)

	tap = Spot.make(self,Vector3(-3.7,0.63,-3.3),Vector3(0.65,0.52,0.65),"水龙头 · 装水",_fill)
	tap.words = func() -> String: return "已接满 · 去花床" if filled else "水龙头 · 装水"
	_word("园艺用水",Vector3(-3.7,0.77,-2.63),0.09,WHITE)
	for q in 4:
		var seasonal := Shaper.quick()
		Art.seasonal_border(seasonal,q)
		var m := _done(seasonal,"季节边缘%d"%q,65)
		m.hide()
		season_meshes.append(m)
	_set_quarter(1)
	var n := _spot(0,Vector3(-3.2,0.03,0.4),Vector3(1.4,0.75,0.65),"补水花床")
	_bed(n)
	for ok: bool in [false,true]:
		s = Shaper.quick()
		s.box(-0.68,0.31,-0.3,0.68,0.327,0.3,Shaper.SOIL,SOIL.darkened(0.34) if ok else SOIL.lightened(0.25))
		for i in 8:
			var p := Vector3(-0.57+float(i%4)*0.38,0.325,-0.16+floorf(i/4.0)*0.28)
			Art.flower(s,p,FLOWERS[i%3],ok,i)
			s.ell(p+Vector3(0.1,0.005,0.06),Vector3(0.04,0.01,0.025),7,4,Shaper.SOIL,SOIL.lightened(0.13))
		if ok: repaired_parts.append(_model(s,n,"湿土与鲜花"))
		else: active_parts.append(_model(s,n,"干土和萎蔫花株"))
	s = Shaper.quick()
	s.ell(Vector3.ZERO,Vector3(0.59,0.005,0.26),22,5,Shaper.SOIL,SOIL.darkened(0.40))
	wet_patch = _model(s,n,"水渗入土")
	wet_patch.position.y = 0.331
	wet_patch.hide()
	n = _spot(1,Vector3(3.0,0.03,-2.4),Vector3(1.6,1.65,0.85),"修剪绿篱")
	s = Shaper.quick()
	s.box(-0.85,0.02,-0.49,0.85,0.14,0.49,Shaper.BRICK,Color("948375"))
	s.box(-0.79,0.14,-0.4,0.79,0.16,0.4,Shaper.SOIL,SOIL)
	_model(s,n,"绿篱基座")
	for ok: bool in [false,true]:
		s = Shaper.quick()
		for i in 6: Art.bush(s,-0.63+i*0.25,i,false)
		if ok: repaired_parts.append(_model(s,n,"齐平绿篱"))
		else: active_parts.append(_model(s,n,"待修剪绿篱"))
	for i in 6:
		s = Shaper.quick()
		Art.bush(s,0.0,i,true)
		var shoot := _model(s,n,"徒长枝%d"%i)
		shoot.position.x = -0.63+i*0.25
		trim_shoots.append(shoot)
	n = _spot(2,Vector3(2.9,0.03,1.9),Vector3(1.4,0.76,0.65),"补栽花苗")
	_bed(n)
	for ok: bool in [false,true]:
		s = Shaper.quick()
		for i in 6:
			var p := Vector3(-0.52+float(i%3)*0.52,0.33,-0.17+floorf(i/3.0)*0.29)
			if not ok and i%2==0:
				s.ell(p,Vector3(0.105,0.013,0.09),12,5,Shaper.SOIL,SOIL.darkened(0.42))
				var new_ := Shaper.quick()
				Art.flower(new_,p,FLOWERS[i%3],true,i+2)
				var seedling := _model(new_,n,"待补花苗%d"%i)
				seedling.hide()
				seedlings.append(seedling)
			else:
				Art.flower(s,p,FLOWERS[i%3],true,i+2)
		if ok: repaired_parts.append(_model(s,n,"补全的花苗"))
		else: active_parts.append(_model(s,n,"缺株"))
	for i in 3:
		var color: Color = [Color("81bccd"),Color("73934d"),Color("90704c")][i]
		fx.append(_particles(sites[i],"养护反馈%d"%i,14,color,0.019 if i==0 else 0.023))
	for i in 3: _state(i,false)

func _bed(n: Node3D) -> void:
	var s := Shaper.quick()
	s.solid_box(-0.77,0,-0.4,0.77,0.31,0.4,Shaper.BRICK,Color("a48f76"))
	for x: float in [-0.76,0.76]:
		s.box(x-0.025,0.27,-0.40,x+0.025,0.335,0.40,Shaper.CONCRETE,Color("d0c0ab"))
	for z: float in [-0.388,0.388]:
		s.box(-0.77,0.27,z-0.025,0.77,0.335,z+0.025,Shaper.CONCRETE,Color("d0c0ab"))
	s.box(-0.7,0.31,-0.33,0.7,0.32,0.33,Shaper.SOIL,SOIL)
	_model(s,n,"石砌花床")

func _state(i: int,ok: bool) -> void:
	completed[i] = ok
	active_parts[i].visible = not ok
	repaired_parts[i].visible = ok
	_set_status(i,"已验收" if ok else "待维护")
	_update_check(i)
	if kind==PROPERTY and i==2 and notice_sheet: notice_sheet.hide()
	if kind==PROPERTY and i==0:
		lights[0].visible = ok
		lights[0].light_energy = 1.6
	if kind==PARK and i==1:
		for m in trim_shoots: m.visible = not ok
	if kind==PARK and i==2:
		for m in seedlings: m.hide()

# 小型检验/验收件在主工作对象侧面；独立碰撞，不能用保养主点跳过检查。
func _build_checks() -> void:
	for i in 3:
		var offsets := [Vector3(-0.26,0.69,0.20),Vector3(0.31,0.50,0.19),Vector3(-0.29,0.46,0.25)] if kind==PROPERTY else [Vector3(0.88,0.04,0.08),Vector3(-0.96,0.04,0.15),Vector3(-0.87,0.04,0.05)]
		var center: Vector3 = offsets[i]
		var parent := Node3D.new()
		sites[i].add_child(parent)
		parent.position = center
		var s := Shaper.quick()
		var y := 0.52 if kind==PARK else 0.0
		if kind==PARK:
			s.tube(Vector3.ZERO,Vector3(0,0.52,0),0.017,0.017,8,Shaper.SATIN_STEEL,STEEL)
			s.box(-0.065,0,-0.065,0.065,0.035,0.065,Shaper.CONCRETE,PAVEMENT)
		s.box(-0.10,y,-0.045,0.10,y+0.22,0.044,Shaper.SATIN_STEEL,Color("668271") if kind==PARK else Color("718a94"))
		s.box(-0.085,y+0.024,0.044,0.085,y+0.195,0.052,Shaper.PLAIN,Color("e5e4d6"))
		# 状态窗、按键和标尺/刻度。模型大小与人可以辨认的胸前设备相符。
		if kind==PARK and i==1:
			for j in 5: s.box(-0.065,y+0.045+j*0.025,0.053,(-0.015 if j%2 else 0.012),y+0.05+j*0.025,0.055,Shaper.PLAIN,DARK)
			s.box(0.026,y+0.07,0.052,0.064,y+0.165,0.056,Shaper.PAINT,COAT)
		else:
			s.box(-0.067,y+0.067,0.052,0.067,y+0.145,0.056,Shaper.GLOSS,Color("708e88"))
			s.tube(Vector3(0,y+0.039,0.053),Vector3(0,y+0.039,0.064),0.018,0.018,8,Shaper.PAINT,Color("a46f42"),true)
		_model(s,parent,"检验实物")
		var spot := Spot.make(parent,Vector3(0,y-0.01,0.035),Vector3(0.23,0.25,0.15),"",_check_use.bind(i))
		spot.words = _check_prompt.bind(i)
		check_points.append(spot)
		var title: String = Work.TASKS[kind][i][3]
		check_labels.append(_word(title,Vector3(0,y+0.262,0.064),0.050,WHITE,0,parent))
		check_labels[-1].outline_size = 5
		var l := _word("待检",Vector3(0,y+0.106,0.060),0.047,Color("f3e3c4"),0,parent)
		check_labels2.append(l)
		check_readings.append(_word("读数",Vector3(0,y+0.175,0.058),0.035,Color("294e4d"),0,parent))
		_update_check(i)

func reading(i: int) -> String:
	var ready := completed[i] or _provisional==i
	if kind==PROPERTY:
		match i:
			0: return "通电正常" if ready else "未修复"
			1: return "呼叫通过" if ready else "无响应"
			2: return "日期更新" if ready else "日期待核"
	else:
		match i:
			0: return "湿度52%" if ready else "湿度21%"
			1: return "约90cm" if ready else "约135cm"
			2: return "花苗6/6" if ready else "花苗3/6"
	return ""

func valid_repair(i: int) -> bool:
	if _provisional!=i or completed[i] or not repaired_parts[i].visible or active_parts[i].visible: return false
	if kind==PROPERTY and i==0: return lights[0].visible
	if kind==PARK:
		if i==0: return filled
		if i==1: return trim_shoots.all(func(n): return not n.visible)
		if i==2: return seedlings.all(func(n): return not n.visible)
	return true

func redo_work(i: int) -> void:
	_provisional = -1
	_state(i,false)
	_set_status(i,"可维修")
	_update_check(i)

func _check_prompt(i: int) -> String:
	var task: Work = post.piece
	if not task or task.index!=i: return "检验件 · "+check_labels[i].text
	if task.pending: return "按 E "+task.verify_name
	if task.inspected: return "检查通过 · "+task.step()
	return "按 E "+task.inspect_name if held else task.step()

func _check_use(i: int) -> void:
	if post.piece: post.piece.inspect(i)
	else: post.say("现场检测 · "+check_labels2[i].text)

func _update_check(i: int) -> void:
	if i>=check_labels2.size(): return
	var task: Work = post.piece
	var state := "通过" if completed[i] else "待检"
	if task and task.index==i:
		if task.pending: state = "验收"
		elif task.inspected: state = "已检"
	check_labels2[i].text = state
	check_labels2[i].modulate = Color("daf2d0") if state in ["通过","已检"] else Color("f3e3c4")
	if i<check_readings.size(): check_readings[i].text = reading(i)

func provisional_work(i: int) -> void:
	# 可见的维修结果先出现、待最后在侧面的检验件复核。如放工具则撤销。
	stop_effect()
	_state(i,true)
	completed[i] = false
	_provisional = i
	_set_status(i,"待验收")
	_update_check(i)
	_held = null

func _set_status(i: int,words: String) -> void:
	if i>=status_tags.size(): return
	var tag := status_tags[i]
	if tag.text==words: return
	tag.text = words
	tag.modulate = Color("406f4b") if words=="已验收" else Color("396778") if words=="维护中" else Color("8a562d")

func _set_quarter(q: int) -> void:
	if kind!=PARK or q==_quarter: return
	_quarter = q
	for i in season_meshes.size(): season_meshes[i].visible = i==q

func _stop_flow() -> void:
	tap_timer = 0.0
	if tap_flow: tap_flow.hide()
	for ring in basin_ripples: ring.hide()

# 固定小批量 MeshInstance，无粒子节点/材质每帧创建；只有正在工作时更新。
func _particles(parent: Node3D,title: String,count: int,color: Color,r: float) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.name = title
	var mesh := SphereMesh.new()
	mesh.radius = r
	mesh.height = r*1.4
	mesh.radial_segments = 6
	mesh.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.35
	mesh.material = mat
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = count
	node.multimesh = multi
	parent.add_child(node)
	node.hide()
	return node

func effect(i: int,progress: float) -> void:
	var t := clampf(progress,0.0,1.0)
	_effect_index = i
	_set_status(i,"维护中")
	if kind==PROPERTY:
		if i==0:
			lights[0].visible = t>0.55 and (int(t*21)%3!=0)
			active_parts[0].visible = not lights[0].visible
			repaired_parts[0].visible = lights[0].visible
			lights[0].light_energy = 0.65+t*0.95
		elif i==1:
			active_parts[1].visible = t<0.68 or int(t*26)%3==0
			repaired_parts[1].visible = not active_parts[1].visible
		elif i==2 and notice_sheet:
			notice_sheet.visible = t>0.12
			notice_sheet.position.x = lerpf(0.15,0.0,t)
			notice_sheet.position.z = lerpf(0.26,0.194,t)
			notice_sheet.rotation.z = lerpf(-0.14,0.0,t)
		return
	var multi := fx[i].multimesh
	fx[i].show()
	for j in multi.instance_count:
		var q := fposmod(t*4.1+j/float(multi.instance_count),1.0)
		var x := -0.59+1.18*float(j%7)/6.0
		var z := -0.15 if j<7 else 0.15
		var at := Vector3(x,0.33+(1.0-q)*0.49,z+0.14*sin(q*PI))
		if i==1: at = Vector3(-0.65+1.3*t+0.11*sin(j*2.4),1.15-q*q*0.97,0.14+q*0.31*cos(j*2.4))
		if i==2: at = Vector3(-0.54+1.07*t+0.12*cos(j*2.4),0.33+sin(q*PI)*0.21,0.17*sin(j*2.4))
		multi.set_instance_transform(j,Transform3D(Basis.IDENTITY,at))
	if i==0:
		wet_patch.show()
		wet_patch.scale = Vector3(maxf(0.04,t),1,1)
	elif i==1:
		for j in trim_shoots.size(): trim_shoots[j].visible = j>=floori(t*trim_shoots.size())
	else:
		for j in seedlings.size(): seedlings[j].visible = j<ceili(t*seedlings.size())

func stop_effect() -> void:
	if _effect_index<0: return
	_state(_effect_index,completed[_effect_index])
	if kind==PARK:
		for m in fx: m.hide()
		wet_patch.hide()
	_effect_index = -1

func _show_tool(i := -1) -> void:
	for j in tool_display.size(): tool_display[j].visible = j==i and not held

func link(t: Travel,owner_hud) -> void:
	link_post(JOBS[kind],t,owner_hud)
	carry.setup(player)

func trial(): return service_order(0) if boss_in() else null
func next_piece():
	if not boss_in() or Service.peek(post.row()).is_empty(): return null
	return service_order((post.row().done+post.today())%3)
func service_order(i: int):
	var req := Service.peek(post.row())
	var w = order(i if req.is_empty() else int(req.kind))
	if not req.is_empty(): w.appointment=req.id
	return w

func service_faults() -> Array:
	var r := post.row(true)
	var v = r.get("jkn_faults",[true,true,true])
	if not v is Array or v.size()!=3 or not v.all(func(b): return b is bool): v=[true,true,true]
	r.jkn_faults=v
	return v

func _service_day() -> void:
	var row := post.row(true)
	var faults := service_faults()
	if boss_in():
		var old_slot: int=row.get("jkn_service",{}).get("slot",-1)
		var ledger:=Service.offer(row,post.today(),world.day_night.hour,7,3,3)
		if ledger.slot!=old_slot:
			for req in ledger.pending:
				if req.id==ledger.slot:
					faults[req.kind]=true
	if _service_id<0 and not post.piece:
		for i in 3:
			if completed[i]==bool(faults[i]): _state(i,not faults[i])

func _service_cancel() -> void:
	if _service_id<0: return
	stop_effect()
	_service_id=-1
	_service_index=-1
	_service_phase=0
	_service_elapsed=0
	if _service_worker.actor: _service_worker.actor.hide()
	if _service_tool: _service_tool.hide()

func _service_tick(dt: float) -> void:
	if not world.in_city or not boss_in() or post.piece or post.duty or post.trying:
		_service_cancel()
		return
	var req:=Service.peek(post.row())
	if _service_id>=0 and req.get("id",-1)!=_service_id: _service_cancel()
	if _service_id<0:
		if req.is_empty(): return
		_service_id=req.id
		_service_index=req.kind
		_service_phase=0
		_service_elapsed=0
		if not _service_worker.actor: _service_worker.actor=_person(false,"园林服" if kind==PARK else "物业维护服",40,977+kind)
		_service_worker.at=Vector3(0,0,2.3)
		_service_worker.actor.show()
		if not _service_tool:
			_service_tool=MeshInstance3D.new()
			_service_tool.name="同事的实际维护工具"
			add_child(_service_tool)
		_service_tool.mesh=tool_display[_service_index].mesh
		_service_tool.show()
		_state(_service_index,false)
	var i:=_service_index
	var at:=sites[i].position+Vector3(0,0,1.05)
	var waypoint:=Vector3(-3.7,0,-2.7) if kind==PARK and i==0 and _service_phase==0 else at
	if _service_phase==0 and _go(_service_worker,waypoint,1.25,dt):
		_service_phase=1
	if _service_phase==1 and _go(_service_worker,at,1.25,dt):
		_service_phase=2
	if _awake: _pose(_service_worker)
	_service_tool.global_transform=_service_worker.actor.hands[1].global_transform.translated_local(Vector3(0,.04,-.04))
	if _service_phase==2:
		_service_elapsed+=dt
		if _awake:
			_service_worker.actor.reach(1,Vector3(.18,1.03,-.37))
			effect(i,_service_elapsed/3.2)
		board.text="同事现场维护："+Work.TASKS[kind][i][0]
		if _service_elapsed>=3.2:
			stop_effect()
			_service_phase=3
			_service_elapsed=0
			_set_status(i,"待验收")
	elif _service_phase==3:
		var check_at:=to_local(check_points[i].global_position)
		check_at.y=0
		check_at.z+=.85
		if _go(_service_worker,check_at,1.0,dt):
			_service_elapsed+=dt
			if _service_elapsed>=1.0:
				if Service.finish(post.row(true),_service_id,"npc"):
					service_faults()[i]=false
					_state(i,true)
					board.text="同事验收通过 · "+reading(i)
				_service_cancel()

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
	carry._node.mesh = tool_display[post.piece.index].mesh
	_set_status(post.piece.index,"待检查")
	_show_tool()
	board.text = post.piece.step()
	post.say("拿好"+carried+"，"+post.piece.step())

func _put() -> void:
	stop_effect()
	if _provisional>=0:
		var i := _provisional
		_provisional = -1
		_state(i,false)
	if carry.held: carry.clear()
	held = false
	filled = false
	carried = ""
	_stop_flow()
	_show_tool(post.piece.index if post.piece and not completed[post.piece.index] else -1)
	if post.piece:
		post.piece.progress = 0.0
		post.piece.inspected = false
		post.piece.pending = false
		_set_status(post.piece.index,"已验收" if completed[post.piece.index] else "待维护")
		_update_check(post.piece.index)
		board.text = post.piece.step()
	_held = null

func _fill() -> void:
	if not post.piece or kind!=PARK or post.piece.index!=0 or not held:
		return post.say("带上浇水工单的水壶，再来接水")
	if not post.piece.inspected: return post.say("先到花床侧的湿度检验件检查，再来接水")
	if filled: return post.say("壶已经装满")
	filled = true
	tap_timer = 0.8
	if tap_flow: tap_flow.show()
	for ring in basin_ripples: ring.show()
	_set_status(0,"就绪")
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
		s.tube(Vector3(-0.17,0.02,-0.12),Vector3(-0.05,0.02,0.11),0.018,0.016,8,Shaper.WOOD,WOOD)
		s.ell(Vector3(-0.03,0.019,0.15),Vector3(0.053,0.012,0.075),12,6,Shaper.SATIN_STEEL,STEEL)
	else:
		Art.property_tool(s,i)
	return s.mesh()

func _operate(i: int) -> void:
	if post.piece: post.piece.use(i)
	else: post.say("物业和园林的实物在这里维护，先去班房领活")

func _prompt(i: int) -> String:
	if not post.piece: return prompts[i].text+" · "+("正常" if completed[i] else "待维护")
	if post.piece.index!=i: return prompts[i].text+" · 不是这件工单"
	return "按住 E "+post.piece.action if held and post.piece.inspected and not post.piece.pending and (not post.piece.needs_water() or filled) else post.piece.step()

func begin_work(i: int) -> void:
	_service_cancel()
	_state(i,false)
	_put()
	_set_status(i,"待领工具")
	board.text = post.piece.step()

func finish_work(i: int) -> void:
	if post.piece and post.piece.appointment>=0: Service.finish(post.row(true),post.piece.appointment,"player")
	service_faults()[i]=false
	_provisional = -1
	_state(i,true)
	_put()
	board.text = "已验收 · 钱记到账"

func clear_work() -> void:
	_put()
	_show_tool()
	if board: board.text = "等下一工单 · 工钱找师傅"

func _idle(a: Node3D,t: float) -> void:
	if not _idle_near: return
	a.head.rotation.x = -0.30-0.04*sin(t*0.9)
	a.reach(0,Vector3(-0.14,0.98,-0.37))
	a.reach(1,Vector3(0.09+0.026*sin(t*3.4),1.0+0.017*absf(sin(t*5.3)),-0.41))
	if clipboard_pen:
		clipboard_pen.show()
		clipboard_pen.global_transform = a.hands[1].global_transform*Transform3D(Basis(Vector3.RIGHT,0.8),Vector3(0,0.035,-0.018))

func _physics_process(dt: float) -> void:
	if not world or not board: return
	_slow -= dt
	if _slow<=0:
		_slow = 0.4
		_awake = world.in_city and global_position.distance_to(player.global_position)<120.0
		visible = _awake
		_service_day()
		if not _awake: _service_tick(.4)
		if not _awake and post.duty and not post.piece: post.leave()
		if _awake:
			post.remind()
			if kind==PARK: _set_quarter(Climate.quarter(world.day_night.date))
			_idle_near = global_position.distance_to(player.global_position)<18.0
			if clerk_sign:
				var line := "值班 · 休息" if not boss_in() else "待试工" if post.hiring() else "今日已办 · %d 件"%post.row().done
				if clerk_sign.text != line: clerk_sign.text = line
			if not boss_in() and post.trying: post._abandon()
	if _service_id<0 and _effect_index>=0 and (not _awake or player.global_position.distance_to(sites[_effect_index].global_position)>4.0):
		stop_effect()
		if post.piece:
			post.piece.progress = 0.0
			board.text = post.piece.step()
		_held = null
	if clipboard_pen: clipboard_pen.hide()
	if _awake: _service_tick(dt)
	if _awake:
		_tick_chief(dt)
		var hour: float = world.day_night.hour
		var evening := hour<7.3 or hour>17.6
		canopy.visible = evening
		canopy_lens.visible = evening
		# 傍晚开灯后随时辰缓增，避免骤亮；已修灯光更接近正常日夜照明。
		if evening:
			var dusk := smoothstep(17.6,20.7,hour) if hour>17.6 else 1.0-smoothstep(5.0,7.3,hour)
			canopy.light_energy = (0.37+dusk*0.63)*world.day_night.lamp_scale
		if kind==PROPERTY and completed[0] and _effect_index!=0:
			lights[0].light_energy = (1.6 if evening else 0.18)*world.day_night.lamp_scale
		if tap_timer>0.0:
			tap_timer = maxf(0.0,tap_timer-dt)
			if tap_flow:
				tap_flow.visible = tap_timer>0.0
				for j in tap_flow.multimesh.instance_count:
					var q := fposmod((0.8-tap_timer)*3.8+j/float(tap_flow.multimesh.instance_count),1.0)
					tap_flow.multimesh.set_instance_transform(j,Transform3D(Basis.IDENTITY,Vector3(-3.7+0.01*sin(j*2.4),0.83-q*0.275,-3.22+0.013*cos(j*2.4))))
			for j in basin_ripples.size():
				var ring := basin_ripples[j]
				var t := fposmod((0.8-tap_timer)*2.6+j/2.0,1.0)
				ring.scale = Vector3(1.0+t*2.0,0.45,1.0+t*2.0)
				ring.visible = tap_timer>0.0
	else:
		canopy.hide()
		canopy_lens.hide()
		_stop_flow()
