extends "res://脚本/单位.gd"
## 文体、公服的现场岗位。每件活经过不同实物检查点；观察庭审无岗位、无判案权限。
const ASK := ["来帮忙吗？","先按现场规程干。","现场有人指导。","先把眼前这一件完成，工钱当天结。"]
const PITCH := "现场按件计酬，随时可以离开。"
const NO_TRIAL := "这会儿不在营业时间，改天再来。"
const NAMES := ["彩电大楼·新闻采编室","朔原博物院·便民阅览厅","枕川体育场·训练场","星河网咖·机务台","星华广场·街头艺人","星华路口·交通协勤","星华社区·居委会","星华法院·公开庭审"]
const JOBS := ["采编助理","博物图书管理员","体育场务员","网咖机务员","街头表演者","交通协勤员","社区工作者",""]
const BOSSES := ["赵编辑","刘馆员","王教练","陈领班","周场务","值勤警官","张主任",""]
const STEPS := [
	["校正摄像机","在采访点录制画面","回编辑台发布片段"],
	["领取归还的图书","放回正确书架","整理展柜标签"],
	["推场线标记车","检查终点线","举旗确认场地开放"],
	["检查备用键盘","插接检测主机","打开机务测试屏"],
	["打开道具箱","操纵彩环表演","收好道具并致谢"],
	["领取指挥旗","放行第一组车辆","换相放行另一组车辆"],
	["领取服务申请","走到居民接待处核对","将材料归入登记柜"],
	[]
]
const TINTS := ["345b70","826c4d","437363","56468c","915b42","3a668b","417961","5e6a79"]
const PTS := [Vector3(-3.1,0,-0.8),Vector3(0,0,-2.1),Vector3(3.1,0,-0.8)]
var id := 0
var board: Label3D
var props: Array[Node3D] = []
var indicators: Array[MeshInstance3D] = []
var spots: Array[Node3D] = []
var guest := Errands.Walker.new()
var scene: Node3D
var traffic
var junction
var compact := false
var traffic_active := false
var token: MeshInstance3D
var token_spot: Node3D
var phase := 0
var ring_time := 0.0
var animation := 0.0
var _slow := 0.0
var _ready_model := false
var photo_count := -1
var results: Array[Label3D] = []
var marked_line: MeshInstance3D
var saved_art: Array[Transform3D] = []
var seat_sign: Label3D
var verdict_timer := 0.0
var court_people: Array[Node3D] = []
var court_phase := 0
var public_flow: Node3D
var preview: MeshInstance3D

static func settle(city: City, plaza: Transform3D) -> Array[Node3D]:
	var found: Array[Node3D] = []
	for k in range(8):
		var u = load("res://脚本/文体公服补位.gd").new()
		u.configure(k)
		match k:
			0: u.transform = plaza*Transform3D(Basis(Vector3.UP,-.082),Vector3(-4,.16,-178)).translated_local(Vector3(31,0,8))
			1: u.transform = Transform3D(Basis(Vector3.UP,.26),Vector3(8156,0,-2231)).translated_local(Vector3(-12,.16,79))
			2: u.transform = Transform3D(Basis(Vector3.UP,.2),Vector3(-1253,0,-3482)).translated_local(Vector3(0,.16,114))
			3: u.transform = plaza.translated_local(Vector3(-100,.16,-60)) # 商业街建好后对准真实网吧
			4: u.transform = plaza.translated_local(Vector3(-25,.16,23))
			5: u.transform = plaza.translated_local(Vector3(50,.16,35)) # link 时取实际路口
			6: u.transform = plaza.translated_local(Vector3(-104,.16,32))
			7: u.transform = Transform3D(Basis.IDENTITY,Vector3(1585,.16,-428))
		if k==7:
			city.add_child(u)
		else: found.append(u)
	return found

func configure(k: int) -> void:
	id = k
	name = NAMES[k]
	boss = BOSSES[k]
	shift = Vector2(8,20)
	gate = Vector3(0,0,3.8)
	if id==3:
		compact = true
		shift = Vector2(0,24)
		gate = Vector3(0,0,3)
	if id==7: gate = Vector3(0,0,5.6)

func storefront(street: Node3D) -> void:
	if id!=3: return
	var room: Node3D = street.rooms["网吧"]
	# 真实店内后段不挡两台营业电脑和入口；独立维修台在东侧空地。
	transform = street.transform*room.transform*Transform3D(Basis(Vector3.UP,-PI/2),Vector3(4.6,0,-.9))
	gate = Vector3(6.5,0,4.6)

func link(travel: Travel, ui) -> void:
	if id==5:
		traffic = travel.get_node("街上")
		var best := INF
		# 路网使用村庄坐标；街道实体按玩家位置流式创建，所以先学习附近
		# 的真实路网节点，不依赖尚未生成的灯或路口模型。
		var base: Vector2 = traffic.streets.base
		var mid := base+Vector2(position.x,position.z)
		for edge: int in traffic.cross._near(mid,650.0): traffic.cross.learn(edge)
		for j in traffic.cross.of_node.values():
			if not j or j.arms.size()<4 or j.corners.is_empty() or absf(j.y)>1.0: continue
			var d: float = mid.distance_to(j.center)
			if d<best:
				best = d
				junction = j
		if junction:
			var co: Dictionary = junction.corners[0]
			var c: Vector2 = co.inner[6].lerp(co.outer[6],.8)
			var away: Vector2 = (c-junction.center).normalized()
			var local: Vector2 = c-base+away*2.1
			transform = Transform3D(Basis(Vector3.UP,atan2(-away.x,-away.y)),Vector3(local.x,junction.y+.1,local.y))
			gate = Vector3(0,0,-1.65)

	if id==7:
		world = travel
		player = travel.player
		hud = ui
		ui.atlas.places[String(name)] = ui.atlas._city+door()
	else:
		link_post(JOBS[id],travel,ui)

func _at(i: int) -> Vector3:
	if compact: return [Vector3(-1.18,0,0),Vector3(0,0,0),Vector3(1.18,0,0)][i]
	if id==5: return [Vector3(-1.15,0,-.4),Vector3(0,0,-.4),Vector3(1.15,0,-.4)][i]
	return PTS[i]

func build() -> void:
	if _ready_model: return
	_ready_model = true
	if id==7:
		_court()
		return
	var s := Shaper.quick()
	var tint := Color(TINTS[id])
	if not compact and id!=5:
		s.box(-4.5,-.04,-3.25,4.5,0,3.5,Shaper.SLAB,Color("c6c6b9"))
		if id!=4:
			s.solid_box(-4.5,0,-3.22,4.5,2.9,-3.04,Shaper.PAINT,Color("eee8dc"))
			s.solid_box(-4.5,2.88,-3.22,4.5,3.05,.0,Shaper.METAL,tint)
			for x in [-4.4,4.4]: s.solid_box(x-.07,0,-.12,x+.07,2.9,.02,Shaper.METAL,tint)
		for k in 9: s.box(-4.35+k*.97,.01,3.13,-3.85+k*.97,.025,3.21,Shaper.PAINT,tint)
		s.box(-4.48,2.35,-3.02,4.48,2.78,-2.98,Shaper.PAINT,tint)
		_word(String(name),Vector3(0,2.56,-2.96),.19)
		var light := _lamp(Vector3(0,2.75,-1.5),7,1.7)
		light.hide()
	elif compact:
		_word("机务检修",Vector3(0,1.95,-.78),.15)
	else:
		_word("交通协勤 · 安全指挥",Vector3(0,1.7,-.26),.11)
	for i in 3:
		var a := _at(i)
		var w := .67 if id in [3,5] else .95
		s.solid_box(a.x-w/2,0,a.z-.26,a.x+w/2,.85,a.z+.26,Shaper.PAINT,tint)
		s.box(a.x-w/2-.02,.85,a.z-.28,a.x+w/2+.02,.91,a.z+.28,Shaper.WOOD,Color("bba58b"))
		s.box(a.x-w/2+.05,.15,a.z+.261,a.x+w/2-.05,.77,a.z+.276,Shaper.METAL,Color("e0dfd6"))
		var p := Node3D.new()
		add_child(p)
		p.position = a+Vector3.UP*.92
		props.append(p)
		_art(p,i,tint)
		saved_art.append(p.transform)
		var out := _word("",a+Vector3(0,1.49,.20),.082,Color("e7f7ee"))
		out.outline_size = 6
		results.append(out)
		_word(STEPS[id][i],a+Vector3(0,.5,.285),.074 if id in [3,5] else .10,DARK)
		var lamp := MeshInstance3D.new()
		var lens := SphereMesh.new()
		lens.radius = .055
		lens.height = .11
		lamp.mesh = lens
		lamp.position = a+Vector3(w*.38,.78,.291)
		add_child(lamp)
		indicators.append(lamp)
		var sp := Spot.make(self,a+Vector3(-0.0,.92,.1),Vector3(w,.75,.52),"",_use.bind(i))
		sp.words = _prompt.bind(i)
		spots.append(sp)
	_done(s,"现场工作台")
	if id==0:
		preview = MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(.52,.30)
		preview.mesh = quad
		props[2].add_child(preview)
		preview.position = Vector3(0,.29,.069)
		preview.hide()
	if id==2:
		# 可核验的实体训练线，标线车完成后出现，检查时一直保留。
		var line := Shaper.quick()
		line.box(-2.85,.012,2.82,2.85,.028,2.90,Shaper.PAINT,WHITE)
		marked_line = _done(line,"新画出的终点线")
		marked_line.hide()
	var chief_at := Vector3(-3.4,0,1.38) if not compact and id!=5 else Vector3(2.15,0,.35) if compact else Vector3(-2.0,0,-.65)
	var chief_pos := Vector3(3.4,0,1.3) if not compact and id!=5 else Vector3(-2.0,0,.35) if compact else Vector3(2.0,0,-.65)
	var q := Shaper.quick()
	q.solid_box(chief_pos.x-.32,0,chief_pos.z-.20,chief_pos.x+.32,1.68,chief_pos.z+.20,Shaper.PAINT,tint)
	q.box(chief_pos.x-.24,.7,chief_pos.z+.21,chief_pos.x+.24,1.48,chief_pos.z+.23,Shaper.METAL,Color("d6ddd7"))
	_done(q,"工服柜")
	var locker := Spot.make(self,chief_pos,Vector3(.65,1.7,.65),"",post.locker)
	locker.words = post.locker_words
	_word("工服",chief_pos+Vector3(0,1.4,.25),.12)
	_chief(_person(id in [0,1,6], "交警" if id==5 else "会计",43,612+id),chief_at,PI)
	chief.actor.position = chief_at
	_red_paper(Transform3D(Basis.from_scale(Vector3.ONE*.55),chief_pos+Vector3(0,1.64,.24)),"招聘 "+JOBS[id],"满十八岁 · 找负责人\n当面试工、领工钱")
	board = _word("找"+boss+"试工",Vector3(0,1.91,-2.6) if not compact and id!=5 else Vector3(0,1.9,-.45),.13,WHITE)
	board.outline_size = 5
	guest.actor = _person(id%2==0,"会计",32,901+id)
	guest.actor.hide()
	guest.at = Vector3(0,0,2.7)
	token = MeshInstance3D.new()
	add_child(token)
	var carry := Shaper.quick()
	match id:
		0: carry.box(-.025,0,-.018,.025,.009,.018,Shaper.PAINT,DARK)
		1: carry.box(-.12,0,-.17,.12,.036,.17,Shaper.PLAIN,Color("eee2c6"))
		2: carry.tube(Vector3.ZERO,Vector3(.03,0,0),.10,.10,14,Shaper.PAINT,tint,true)
		3:
			carry.box(-.24,0,-.10,.24,.035,.10,Shaper.METAL,DARK)
			for x in 12: carry.box(-.22+x*.037,.035,-.075,-.19+x*.037,.044,.075,Shaper.PAINT,WHITE)
		4:
			for j in 16:
				var a := Vector3(cos(j*TAU/16)*.13,0,sin(j*TAU/16)*.13)
				var b := Vector3(cos((j+1)*TAU/16)*.13,0,sin((j+1)*TAU/16)*.13)
				carry.tube(a,b,.02,.02,6,Shaper.PAINT,tint)
		5: _flag(carry,Color("e4af54"))
		6: carry.box(-.12,0,-.17,.12,.012,.17,Shaper.PLAIN,WHITE)
	token.mesh = carry.mesh()

	token.hide()
	token_spot = Spot.make(self,Vector3.ZERO,Vector3(.3,.13,.24),"拿起或放下工作物件",_toggle_pick)
	token_spot.collision_layer = 0
	_refresh()
	_place_name(Vector2(3.5,2.6) if not compact else Vector2(1,1))
	if id in [0,1,2,3,4,6]:
		public_flow=preload("res://脚本/文体公服人流.gd").new()
		public_flow.setup(self,id)

func _art(p: Node3D,k: int,tint: Color) -> void:
	var s := Shaper.quick()
	var black := Color("202a31")
	match id:
		0:
			if k==0:
				s.box(-.24,.05,-.13,.17,.35,.13,Shaper.METAL,black)
				s.tube(Vector3(.17,.2,0),Vector3(.32,.2,0),.12,.095,12,Shaper.METAL,black,true)
				s.box(-.12,.35,-.08,.1,.41,.08,Shaper.METAL,black)
			elif k==1:
				s.box(-.11,0,-.11,.11,.28,.11,Shaper.METAL,black)
				s.ell(Vector3(0,.32,0),Vector3(.14,.13,.14),12,6,Shaper.PLAIN,tint)
			else: _screen(s,tint)
		1:
			if k==0 or k==1:
				for j in range(5):
					var x := -.32+j*.13
					s.box(x,0,-.10,x+.098,.27+j*.018,.14,Shaper.PAINT,Color(["685545","b4834a","52807e","874c4b","435579"][j]))
				if k==1: s.box(-.4,.35,-.15,.4,.39,.15,Shaper.WOOD,tint)
			else:
				s.box(-.32,.025,-.19,.32,.055,.19,Shaper.METAL,tint)
				s.ell(Vector3(0,.18,0),Vector3(.14,.13,.14),12,8,Shaper.PAINT,Color("af754f"))
				s.tube(Vector3(0,.23,0),Vector3(0,.34,0),.075,.065,16,Shaper.PAINT,Color("af754f"),true)
		2:
			if k==0:
				s.box(-.23,.04,-.15,.23,.26,.15,Shaper.METAL,tint)
				for x in [-.24,.24]: s.tube(Vector3(x-.045,.09,0),Vector3(x+.045,.09,0),.105,.105,12,Shaper.METAL,black,true)
				s.tube(Vector3(0,.25,0),Vector3(0,.56,-.23),.025,.025,8,Shaper.METAL,black)
			elif k==1:
				s.box(-.42,0,-.16,.42,.04,.16,Shaper.PAINT,Color("a2573e"))
				s.box(-.027,.041,-.16,.027,.045,.16,Shaper.PAINT,WHITE)
			else: _flag(s,Color("e8df9d"))
		3:
			if k==0:
				s.box(-.29,0,-.115,.29,.035,.115,Shaper.METAL,black)
				for row in 4:
					for key in 13:
						var x := -0.27+key*.041
						var z := -0.09+row*.045
						s.box(x,.035,z,x+.031,.045,z+.033,Shaper.PAINT,Color("b7c0c8"))
			elif k==1:
				s.box(-.14,0,-.13,.14,.43,.13,Shaper.METAL,black)
				for j in 3: s.box(-.09,.03+j*.045,.131,.09,.04+j*.045,.137,Shaper.METAL,WHITE)
			else: _screen(s,tint)
		4:
			if k==0:
				s.box(-.35,0,-.22,.35,.11,.22,Shaper.WOOD,Color("785838"))
				s.box(-.33,.1,-.20,.33,.13,.20,Shaper.PAINT,black)
			elif k==1:
				for j in 3:
					var t := Transform3D(Basis(Vector3.RIGHT,PI/2),Vector3((j-1)*.175,.18,0))
					s.push(t)
					for a in 16:
						var v := Vector3(cos(a*TAU/16)*.14,0,sin(a*TAU/16)*.14)
						var w := Vector3(cos((a+1)*TAU/16)*.14,0,sin((a+1)*TAU/16)*.14)
						s.tube(v,w,.022,.022,6,Shaper.PAINT,Color(["e5b64e","67bfc5","c66d68"][j]))
					s.pop()
			else:
				s.box(-.23,0,-.15,.23,.095,.15,Shaper.WOOD,Color("74573b"))
				for i in 4: s.tube(Vector3(-.15+i*.09,.10,0),Vector3(-.15+i*.09,.112,0),.036,.036,10,Shaper.METAL,Color("d4b95b"),true)
		5: _flag(s,Color("e46047") if k!=1 else Color("68c681"))
		6:
			for j in 3: s.box(-.24,.025*j,-.15,.24,.025*j+.02,.15,Shaper.PLAIN,Color("f1eedc"))
			if k==2:
				s.box(-.27,0,-.18,.27,.36,-.13,Shaper.METAL,tint)
				for j in 3: s.box(-.27,.13*j,-.13,.27,.13*j+.025,.17,Shaper.WOOD,Color("b79869"))
			else:
				s.box(-.15,.075,-.02,.13,.083,.015,Shaper.PAINT,black)
	p.add_child(s.build("工作实物"))

func _screen(s: Shaper,tint: Color) -> void:
	s.box(-.08,0,-.09,.08,.10,.09,Shaper.METAL,Color("263238"))
	s.box(-.3,.10,-.055,.3,.48,.055,Shaper.METAL,Color("263238"))
	s.box(-.265,.135,.056,.265,.445,.061,Shaper.GLOW,tint.lightened(.3))

func _flag(s: Shaper,tint: Color) -> void:
	s.tube(Vector3(-.18,0,0),Vector3(-.18,.54,0),.019,.019,8,Shaper.METAL,Color("5a6265"))
	s.box(-.16,.24,-.012,.26,.52,.012,Shaper.CLOTH,tint)

func _court() -> void:
	# 旁听场地不需要基类的岗位或者现金节点。
	post.free()
	post = null
	_cash.free()
	var s := Shaper.quick()
	var wood := Color("8a643f")
	var plaster := Color("eee8d8")
	s.solid_box(-5,-.15,-5,5,0,5,Shaper.SLAB,Color("b9b8b1"))
	s.solid_box(-5,0,-5,5,3.5,-4.8,Shaper.PAINT,plaster)
	for side in [-1,1]:
		s.solid_box(side*4.9-.1,0,-5,side*4.9+.1,3.5,5,Shaper.PAINT,plaster)
		s.solid_box(side*3.25-1.7,0,4.8,side*3.25+1.7,3.5,5,Shaper.PAINT,plaster)
	s.solid_box(-5,3.5,-5,5,3.7,5,Shaper.CONCRETE,plaster)
	s.solid_box(-3.8,0,-4.5,3.8,.34,-2.5,Shaper.WOOD,wood)
	s.solid_box(-3.6,.34,-3.8,3.6,1.25,-3.1,Shaper.WOOD,wood)
	_word("公开庭审 · 旁听入口",Vector3(0,3.12,5.1),.25,DARK)
	_word("审判席",Vector3(0,2.7,-4.74),.28,DARK)
	for x in [-2.6,2.6]:
		s.solid_box(x-.98,0,-.9,x+.98,.84,-.15,Shaper.WOOD,wood)
		_word("当事人席",Vector3(x,.51,-.13),.13,WHITE)
	for z in [1.35,2.6,3.85]:
		for x in [-3.4,-2.25,2.25,3.4]:
			s.box(x-.46,.44,z-.35,x+.46,.54,z+.35,Shaper.WOOD,wood)
			s.box(x-.46,.49,z+.29,x+.46,1.0,z+.37,Shaper.WOOD,wood)
	_done(s,"旁听法庭")
	for i in 3:
		var a := _person(i==1,"会计",40+i,1120+i)
		a.position = Vector3((i-1)*1.95,.34,-4.25)
		a.sit(PI)
		court_people.append(a)
	for i in 2:
		var a := _person(i==0,"会计",34,1140+i)
		a.position = Vector3((i*2-1)*2.6,0,.05)
		a.sit(0)
		court_people.append(a)
	seat_sign = _word("公开庭审 · 可自由进入、离开\n请从中央过道旁听，不参与裁判",Vector3(0,1.65,1.8),.14,DARK)
	Spot.make(self,Vector3(-3.4,.55,1.35),Vector3(.8,.35,.7),"查看公开庭审告示",func(): hud.say("模拟民事公开庭审：双方核对租赁材料。旁听人员不判案，随时可以离开。",7))
	_lamp(Vector3(0,3.24,0),10,2.2)
	_place_name(Vector2(5,5))

class Work extends "res://脚本/活计.gd":
	func begin() -> void:
		post.unit.begin_work()
	func tick(dt: float) -> void:
		post.unit.work_tick(dt)
	func clear() -> void:
		post.unit.clear_work()
	func step() -> String: return post.unit.step_text()

func trial():
	if not boss_in(): return null
	var p := Work.new()
	p.title = JOBS[id]+"现场作业"
	p.brief = STEPS[id][0]+"，依次完成各个工作点。"
	p.minutes = 1.5
	return p

func next_piece(): return trial()
func geared(_on: bool) -> void: pass

func begin_work() -> void:
	phase = 0
	ring_time = 0
	animation = 0
	guest.at = Vector3(1.6,0,2.5)
	if compact or id==5: guest.at = Vector3(-1.4,0,1.3)
	guest.actor.visible = id!=5
	photo_count = hud.phone.photos.size() if id==0 else -1
	_refresh()

func step_text() -> String:
	if phase>=3: return "现场作业完成"
	return "%d / 3  %s"%[phase+1,STEPS[id][phase]]

func _prompt(i: int) -> String:
	if not post.piece: return STEPS[id][i]+" · 先找"+boss+""
	if i!=phase: return "当前步骤："+step_text()
	return STEPS[id][i]

func _refresh() -> void:
	if not board: return
	var feedback := [
		["摄像机就绪","已录制 · 待编辑","已发布"],
		["归还登记","归架完毕","展柜标签已校对"],
		["终点已画线","白线检查通过","可以开放"],
		["键盘已检查","检测连接成功","屏幕自检通过"],
		["道具箱已开","彩环演出完成","道具已清点"],
		["协勤标志就绪","第一组放行完成","第二组放行完成"],
		["申请表已领取","接待资料已核对","登记归档完成"]
	]
	for i in results.size(): results[i].text = feedback[id][i] if post.piece and i<phase else ""
	if marked_line: marked_line.visible = post.piece!=null and phase>0
	board.text = step_text() if post.piece else "找"+boss+"试工"
	for i in indicators.size():
		var mat := StandardMaterial3D.new()
		var c := Color("5b7772") if not post.piece else Color("63d79c") if i<phase else Color("ffcb64") if i==phase else Color("576469")
		mat.albedo_color = c
		mat.emission_enabled = post.piece!=null and i<=phase
		mat.emission = c
		indicators[i].material_override = mat

func _use(i: int) -> void:
	if not post.piece:
		post.say("先找"+boss+"领现场工作。")
		return
	if i!=phase:
		post.say("请先："+step_text())
		return
	if animation>0:
		post.say("等设备或同事确认后再进行。")
		return
	if i==0:
		if hands_full(): return
		_pick()
		if id==5 and not _start_traffic():
			_release()
			post.say("路口暂不适合人工指挥，等交接完成再来。")
			return
	elif not is_instance_valid(player.spare) or player.spare!=token_spot:
		post.say("先拿回工作物件，再操作。")
		return
	if id==0 and i==1:
		# 真正拍摄时接手机照片：编辑屏获得实际相机图像。
		if DisplayServer.get_name()!="headless": hud.phone.photo()
		animation = .8
		return
	if id==0 and i==2 and DisplayServer.get_name()!="headless" and hud.phone.photos.size()<=photo_count:
		post.say("相机尚未保存画面，等照片写入后再发布。")
		return
	if id==5 and i>0:
		if not traffic_active or junction.fault:
			post._abandon()
			return
		var group: int = (1-junction.hand)
		traffic.cross.conduct(junction,group,12)
		animation = 5.0
		props[i].rotation.z = -.45
		post.say("已发出换相指令，黄灯清空后再放行。")
		return
	if id==4 and i==1:
		animation = 3.2
		ring_time = 0
		post.say("彩环转动，观众可以停下看；随时可以走开。")
		return
	if id==3 and i==1:
		animation = 1.6
		return
	_advance()

func _advance() -> void:
	phase += 1
	if phase==1:
		props[0].rotation.y = .24
	if phase==2 and id==1: props[1].position.y += .035
	if phase==2 and id==3: props[2].rotation.y = .12
	if phase>=3:
		if public_flow: public_flow.player_finished()
		_release()
		post.piece.finish()
	else:
		_refresh()

func _toggle_pick() -> void:
	if player.spare==token_spot:
		player.spare = null
		token_spot.global_position = player.global_position+Vector3(.35,.15,.3)
		token.global_position = token_spot.global_position
		token.global_rotation = Vector3.ZERO
		token_spot.collision_layer = 2
		return
	_pick()

func _pick() -> void:
	if hands_full(): return
	token.show()
	player.spare = token_spot
	token_spot.collision_layer = 0

func _release() -> void:
	if not is_instance_valid(token): return
	if is_instance_valid(player.spare) and player.spare==token_spot: player.spare = null
	token.hide()
	token_spot.collision_layer = 0

func _start_traffic() -> bool:
	if not junction or junction.fault or junction.has_meta("玩家协勤"): return false
	var group := -1
	for g in 2:
		if traffic.cross.light(junction,g)[0]==0: group=g
	if group<0: return false
	junction.set_meta("玩家协勤",true)
	junction.hand = group
	junction.hand_was = -1
	junction.hand_at = traffic.cross.elapsed
	junction.hand_for = 12.0
	traffic_active = true
	return true

func _end_traffic() -> void:
	if not traffic_active: return
	traffic_active = false
	if junction and junction.has_meta("玩家协勤"):
		# 交回自动信号：先把两组都清空，再恢复正常循环。
		junction.remove_meta("玩家协勤")
		junction.set_meta("协勤清空至",traffic.cross.elapsed+4.0)
		if not junction.fault:
			junction.hand = -1
			junction.hand_was = -1

func clear_work() -> void:
	_release()
	_end_traffic()
	animation = 0
	ring_time = 0
	phase = 0
	for i in props.size(): props[i].transform = saved_art[i]
	if guest.actor: guest.actor.hide()
	if preview: preview.hide()
	# 岗位.finished 还没把 piece 清掉，延一帧刷新。
	call_deferred("_refresh")

func work_tick(dt: float) -> void:
	if not is_instance_valid(player): return
	if traffic_active and (junction.fault or global_position.distance_to(player.global_position)>15.0):
		post._abandon()
		return
	if token.visible:
		if player.spare==token_spot:
			token.global_position = player.cam.global_transform*Vector3(.28,-.22,-.57)
			token.global_rotation = player.cam.global_rotation
		elif token_spot.collision_layer==0:
			token_spot.global_position = player.global_position+Vector3(.3,.15,.3)
			token.global_position = token_spot.global_position
			token_spot.collision_layer = 2
	if id==0 and post.piece and phase>=1 and photo_count>=0 and hud.phone.photos.size()>photo_count and DisplayServer.get_name()!="headless":
		var image := Image.load_from_file(hud.phone.photos[0])
		if image and not image.is_empty():
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_texture = ImageTexture.create_from_image(image)
			preview.material_override = mat
			preview.show()
			photo_count = -2 # 下次试工刷新计数；此轮已发布
	if animation>0:
		animation -= dt
		ring_time += dt
		if id==4:
			props[1].rotation.z = sin(ring_time*5)*.8
			props[1].rotation.y = ring_time*2.5
		if id==3: props[1].rotation.y = sin(ring_time*4)*.14
		if animation<=0:
			props[1].rotation = Vector3.ZERO
			_advance()

func _physics_process(dt: float) -> void:
	if not world or not _ready_model: return
	# 地点自己的生命周期也负责交还信号，不等岗位的70米离岗计时。
	if traffic_active and (not world.in_city or global_position.distance_to(player.global_position)>15 or junction.fault):
		if post.piece: post._abandon()
		else: _end_traffic()
	_slow -= dt
	if _slow<=0:
		_slow = .35
		_awake = world.in_city and global_position.distance_to(player.global_position)<120
		if id!=7:
			var opened := boss_in()
			for l in _lamps: l.visible = _awake and opened and (world.day_night.hour<9 or world.day_night.hour>=17)
			if not opened and post.piece: post._abandon()
			if not opened and post.duty: post.leave()
			if not _awake and not post.piece and post.duty: post.leave()
			if _awake: post.remind()
	if public_flow: public_flow.tick(dt,_awake and boss_in(),post.piece!=null)
	if not _awake: return
	if id==7:
		verdict_timer += dt
		if verdict_timer>12:
			verdict_timer = 0
			court_phase = (court_phase+1)%4
			seat_sign.text = ["公开庭审 · 书记员宣读纪律","公开庭审 · 双方陈述租赁事实","公开庭审 · 审判员核验材料","公开庭审 · 记录意见，稍后合议"][court_phase]+"\n中央过道可自由进出 · 旁听不判案"
		for i in court_people.size():
			var a := court_people[i]
			a.sit(PI if i<3 else 0)
			if i==[1,3,0,4][court_phase]:
				a.reach(1,Vector3(.25,1.10,-.42))
		return
	_tick_chief(dt)
	if guest.actor.visible:
		var target := Vector3(0,0,1.65) if id!=3 else Vector3(-1.1,0,1.1)
		_go(guest,target,1.05,dt)
		_pose(guest)
		if id==4 and phase==1 and animation>0:
			guest.actor.reach(0,Vector3(-.3,1.45,-.4))
