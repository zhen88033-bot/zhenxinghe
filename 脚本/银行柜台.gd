extends "res://脚本/单位.gd"
## 星华里原有银行内的业务柜台。存取款仍在原窗口，工作只处理 NPC 模拟业务。
const Work := preload("res://脚本/银行活计.gd")
const Economy := preload("res://脚本/店铺经营.gd")
const Art := preload("res://脚本/批零陈设.gd")
const TEAL := Color("23586c")
const IVORY := Color("eee9de")
const INK := Color("293d46")
const GOLD := Color("dba94c")
const NO_TRIAL := "今天柜台已经关门，营业时间再来"
const PITCH := "银行柜员，点钞核验，遇可疑业务先暂停向经理报告。底薪四十五，按件结算。"
const ASK := ["来应聘柜员？做过柜面业务吗？","那好。","我先带你认识一下柜台。","今天就试着接一单，叫号、点钞、核验，别贸然办结可疑业务。"]
const DESK := Vector3(-1.65,0,-0.6)
const WAITING := Vector3(2.8,0,2.95)
const AT_DESK := Vector3(1.95,0,0.95)
var street
var room: Node3D
var board: Label3D
var ticket_board: Label3D
var readout: Label3D
var spots: Array[StaticBody3D] = []
var notes: Array[Node3D] = []
var customer := Errands.Walker.new()
var _coming := false
var _arrived := false
var _leaving := false
var _response := 0.0
var customer_sign: Label3D
var _slow := 0.0
var _built := false

class Shift extends "res://脚本/岗位.gd":
	func locker() -> void:
		if not duty and not unit.boss_in(): return say("银行打烊了，周一到周六九点开门")
		if trying: return say("先完成试工")
		super()
	func _refuse() -> String:
		for u in world.city.units:
			if u!=unit and u.post.trying: return "先完成手头的试工"
		return super()

func _init() -> void:
	name = "星华里银行柜台"
	boss = "陈经理"
	trade = "金融"
	shift = Vector2(9,17)
	radio = "柜台里"
	post.free()
	post = Shift.new()
	# 导航到真实银行门口，而不是进店以后的柜员台。
	gate = Vector3(1.65,0,6.15)

func build() -> void:
	# 银行由商业街统一选址，稍后 storefront() 收到门店位置才布置。
	pass

func storefront(s) -> void:
	street = s
	room = s.rooms["银行"]
	transform = s.transform*room.transform.translated_local(DESK)
	if _built: return
	_built = true
	_draw()

func link(travel: Travel, owner_hud) -> void:
	link_post("银行柜员",travel,owner_hud)
	_clear_notes()
	clear_task()

func boss_in() -> bool:
	return world!=null and Economy.opened(Economy.SHOPS.x05,world.day_night.date,floori(world.day_night.hour))

func trial():
	return order(0) if boss_in() else null

func next_piece():
	return order(post.row().count) if boss_in() else null

func order(n: int) -> Node:
	var p := Work.new()
	p.setup(n,post.today())
	return p

func geared(_on: bool) -> void:
	pass

func _draw() -> void:
	var s := Shaper.quick()
	# 雾蓝柜台与奶油色台面，保留右侧直通原存取款窗口的走道。
	s.solid_box(-1.4,0,-.43,1.4,.92,.43,Shaper.PLAIN,TEAL)
	Art.box(s,0,.92,0,2.95,.1,1,IVORY)
	for i in 8:
		Art.box(s,-1.2+i*.34,.15,.444,.012,.63,.012,TEAL.lightened(.35))
	Art.box(s,0,.12,.455,2.7,.05,.03,GOLD)
	# 顶部叫号牌，玻璃隔断只在两端，台面物件可以对准。
	Art.box(s,-1.39,1.0,-.43,.05,1.15,.08,INK)
	Art.box(s,1.39,1.0,-.43,.05,1.15,.08,INK)
	Art.box(s,0,1.97,-.43,2.88,.22,.1,TEAL)
	_done(s,"银行业务柜台")
	_word("四号·业务柜台",Vector3(0,2.09,-.37),.14)
	ticket_board = _word("等候叫号",Vector3(0,1.77,-.38),.14,Color("9ee1bd"))
	board = _word("找陈经理应聘",Vector3(0,1.53,-.36),.103,Color("fff5df"))
	board.outline_size = 5
	# 叫号器及三个独立进钞位置。
	var art := Shaper.quick()
	Art.box(art,-1.14,1.02,.16,.36,.11,.31,INK)
	Art.box(art,-1.14,1.13,.16,.18,.03,.15,GOLD)
	for x: float in [-.69,-.19,.31]:
		Art.box(art,x,1.025,.15,.43,.025,.32,TEAL.darkened(.3))
		Art.box(art,x,1.053,-.21,.43,.025,.28,GOLD.darkened(.45))
	# 核验机（精简实体模型、发光读数）。
	Art.box(art,.91,1.02,-.16,.65,.21,.48,INK)
	Art.box(art,.91,1.23,-.16,.61,.05,.44,TEAL)
	Art.box(art,.91,1.08,.086,.42,.075,.015,Color("67aeb2"))
	# 两个实体的业务处理按键，明确区分暂停与办结。
	for i in 2:
		var x := .68+i*.53
		Art.box(art,x,1.02,.29,.36,.09,.2,INK)
		Art.box(art,x,1.11,.29,.29,.035,.15,Color("35966d") if i==0 else Color("bf653c"))
	_done(art,"叫号器、钞票托盘、核验机")
	readout = _word("0 元",Vector3(.91,1.31,.105),.078,Color("aedcc1"))
	readout.outline_size = 6
	for i in 7:
		var at: Vector3 = [Vector3(-1.14,1.025,.16),Vector3(-.69,1.025,.15),Vector3(-.19,1.025,.15),Vector3(.31,1.025,.15),Vector3(.91,1.025,-.10),Vector3(.68,1.025,.30),Vector3(1.21,1.025,.30)][i]
		var size := Vector3(.41,.26,.36) if i<4 else Vector3(.56,.31,.34) if i==4 else Vector3(.34,.14,.2)
		var spot := Spot.make(self,at,size,"",_use.bind(i))
		spot.words = _prompt.bind(i)
		spots.append(spot)
		_word(["叫号","钞票一","钞票二","钞票三","核验机","办结","复核"][i],Vector3(at.x,1.01,.502 if i!=4 else -.28),.065,IVORY if i==4 else INK)
	# 工服柜离柜台有一条可通行的空隙。
	var cabinet := Shaper.quick()
	cabinet.solid_box(-2.05,0,-1.18,-1.48,1.82,-.64,Shaper.PLAIN,TEAL)
	Art.box(cabinet,-1.76,1.08,-.62,.09,.18,.035,GOLD)
	_done(cabinet,"柜员工服柜")
	_word("工服",Vector3(-1.76,1.48,-.61),.11)
	var locker := Spot.make(self,Vector3(-1.76,0,-.61),Vector3(.59,1.8,.18),"",post.locker)
	locker.words = post.locker_words
	_red_paper(Transform3D(Basis.from_scale(Vector3.ONE*.86),Vector3(4.15,1.6,5.49)),"招银行柜员","周一至六 9—17 点\n底薪45 · 另计件\n进门找陈经理")
	_chief(_person(true,"银行职员",42,3081),Vector3(-3.02,.13,2.15),-PI/2)
	_word("陈经理",Vector3(-3.02,1.65,2.15),.11,TEAL,PI/2)
	customer.actor = _person(true,"在家照顾你",62,3082)
	customer.at = WAITING
	customer.actor.hide()
	customer_sign = _word("",Vector3(0,1.87,0),.105,IVORY,0,customer.actor)
	customer_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	customer_sign.outline_size = 6
	_lamp(Vector3(0,2.95,.65),6,1.1)

func _use(i: int) -> void:
	if post.piece!=null and boss_in(): post.piece.use(i)
	elif world: post.say("现在没有接单，找陈经理问问")

func _prompt(i: int) -> String:
	return post.piece.prompt(i) if post.piece else "银行工作台 · "+["叫号器","收钞托盘","收钞托盘","收钞托盘","核验机","办结键","复核键"][i]

func _changed() -> void:
	super()
	if not post.piece and board: board.text = "请更衣上岗" if post.row().on else "找陈经理应聘"

func prepare(w) -> void:
	_leaving = false
	_response = 0.0
	customer_sign.text = ""
	clear_task()
	customer.at = WAITING
	customer.actor.position = WAITING
	customer.actor.show()
	customer.actor.pose(-PI/2,0,0,false,false)
	for i in w.spec[1].size():
		var art := Shaper.quick()
		for j in w.spec[1][i]:
			var y: float = j*.013
			Art.box(art,0,y,0,.28,.012,.125,Color("b98280"))
			Art.box(art,0,y+.012,0,.055,.001,.127,Color("d8c1af"))
		var node := art.build("游戏模拟钞票")
		add_child(node)
		node.position = Vector3(-.69+i*.5,1.05,.15)
		notes.append(node)
	refresh_task(w)

func called(n: int) -> void:
	_coming = true
	_arrived = false
	ticket_board.text = "请 %03d 号到 4 号台"%n
	post.say("请 %03d 号到四号业务柜台"%n,3)

func customer_arrived() -> bool:
	return _arrived

func move_notes(i: int) -> void:
	if i>=0 and i<notes.size(): notes[i].position.z = -.21

func refresh_task(w) -> void:
	board.text = ["等候叫号","顾客正在过来","%s · 点钞 %d/3"%[w.title,w.counted.count(true)],"请核验业务单","核验结果请处理"][w.stage]
	readout.text = "%d 元"%w.sum_
	if w.stage==4:
		readout.text = "暂停复核" if w.spec[3] else "核验通过"
		board.text = w.spec[2]
		board.modulate = Color("ffb78f") if w.spec[3] else Color("b8ead4")
		post.say(w.spec[2],6)

func resolved(escalated: bool, title_: String) -> void:
	_leaving = true
	_response = 2.5
	customer_sign.text = ("好，我先找家里人核实" if title_ in ["老人转账","陌生来电催缴"] else "请经理帮我再核一下") if escalated else "办好了，谢谢"
	customer.actor.pose(0,0,0,false,false)

func _clear_notes() -> void:
	for node in notes: node.hide(); node.queue_free()
	notes.clear()

func clear_task() -> void:
	_held = null
	_coming = false
	_arrived = false
	_clear_notes()
	if customer.actor and not _leaving: customer.actor.hide()
	if board:
		board.text = "等候派单" if post.duty else "找陈经理应聘"
		board.modulate = Color("fff5df")
		ticket_board.text = "等候叫号"
		readout.text = "0 元"

func _in_bank() -> bool:
	return world.in_city and is_instance_valid(room) and street.inside("x05")

func _physics_process(dt: float) -> void:
	if not world or not _built: return
	_slow -= dt
	if _slow<=0:
		_slow = .25
		var near := world.in_city and global_position.distance_to(player.global_position)<90
		visible = near
		_awake = near
		for spot in spots: spot.collision_layer = 2 if near else 0
		if not _in_bank() or not boss_in():
			if post.duty: post.leave("离开营业厅或已打烊，工服交还；工钱照记")
			elif post.trying: post._abandon()
		if near: post.remind()
	if not _awake: return
	_tick_chief(dt)
	if _coming and _go(customer,AT_DESK,1.1,dt):
		_arrived = true
		_coming = false
		customer.yaw = 0.0
	if _leaving and not _coming:
		if _response>0:
			_response -= dt
			if _response<=0: customer_sign.text = ""
		elif _go(customer,WAITING,1.15,dt):
			_leaving = false
			customer.actor.hide()
	if customer.actor.visible: _pose(customer)
