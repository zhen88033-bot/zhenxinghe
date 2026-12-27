extends "res://脚本/单位.gd"
## 星华里原有银行内的业务柜台。存取款仍在原窗口，工作只处理 NPC 模拟业务。
const Work := preload("res://脚本/银行活计.gd")
const Economy := preload("res://脚本/店铺经营.gd")
const Art := preload("res://脚本/银行陈设.gd")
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
var status_leds: Array[StandardMaterial3D] = []
var receipt: Node3D
var receipt_time := 0.0
var hall_lights: Array[Light3D] = []
var ceiling_glow: MeshInstance3D
var _open_light := false
var _pulse := 0.0
var _phase := -1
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
	Art.desk(s)
	_done(s,"木饰面石材柜台与玻璃屏")
	_word("四号 · 业务柜台",Vector3(0,2.12,-.363),.145)
	ticket_board = _word("等候叫号",Vector3(0,1.78,-.386),.145,Color("a6e5c7"))
	board = _word("找陈经理应聘",Vector3(0,1.53,-.38),.096,Color("fff5df"))
	board.outline_size = 5
	var art := Shaper.quick()
	Art.terminal(art)
	_done(art,"叫号器、钞票托盘、核验机、票据机")
	readout = _word("0 元",Vector3(.91,1.312,.091),.080,Color("aedcc1"))
	readout.outline_size = 6
	# 灯珠是独立节点，随真实交互状态变色；不增加互动碰撞。
	for at: Vector3 in [Vector3(-1.14,1.165,.081),Vector3(-.69,1.052,.284),Vector3(-.19,1.052,.284),Vector3(.31,1.052,.284),Vector3(1.13,1.278,.096),Vector3(.68,1.134,.29),Vector3(1.21,1.134,.29)]:
		_pilot(at)
	receipt = Node3D.new()
	receipt.name = "吐出的业务回执"
	add_child(receipt)
	var paper := Shaper.quick()
	Art.box(paper,Vector3(0,0,0),Vector3(.194,.003,.19),Shaper.PLAIN,Color("efeadc"))
	for j in 5: Art.box(paper,Vector3(.0,.003,-.07+.027*j),Vector3(.13-.018*(j%2),.001,.006),Shaper.PLAIN,INK.lightened(.15))
	receipt.add_child(paper.build("回执纸"))
	receipt.position = Vector3(-1.13,1.179,-.24)
	receipt.hide()
	for i in 7:
		var at: Vector3 = [Vector3(-1.14,1.025,.16),Vector3(-.69,1.025,.15),Vector3(-.19,1.025,.15),Vector3(.31,1.025,.15),Vector3(.91,1.025,-.10),Vector3(.68,1.025,.30),Vector3(1.21,1.025,.30)][i]
		var size := Vector3(.41,.26,.36) if i<4 else Vector3(.56,.31,.34) if i==4 else Vector3(.34,.14,.2)
		var spot := Spot.make(self,at,size,"",_use.bind(i))
		spot.words = _prompt.bind(i)
		spots.append(spot)
		_word(["叫号","钞票一","钞票二","钞票三","核验机","办结","复核"][i],Vector3(at.x,1.01,.502 if i!=4 else -.28),.065,IVORY if i==4 else INK)
	# 工服柜与旧柜台之间的间隙不改。
	var cabinet := Shaper.quick()
	Art.locker(cabinet)
	_done(cabinet,"柜员工服柜")
	var hall := Shaper.quick()
	Art.hall(hall)
	_done(hall,"等候区水磨石、软包座椅与排队导向")
	var glow := Shaper.quick()
	Art.ceiling_glow(glow)
	ceiling_glow = _done(glow,"吊顶灯带")
	_word("个人金融   ·   柜面服务",Vector3(1.65,2.73,-4.178),.18)
	_word("便民服务",Vector3(-2.60,2.36,-4.155),.115,TEAL)
	_word("反诈提醒",Vector3(5.90,2.36,-4.155),.115,TEAL)
	_word("核对收款人 · 谨防陌生来电",Vector3(5.90,1.77,-4.155),.068,INK)
	_word("请有序等候",Vector3(4.16,1.07,2.48),.088,TEAL,PI/2)
	_word("工服",Vector3(-1.76,1.48,-.61),.11)
	var locker := Spot.make(self,Vector3(-1.76,0,-.61),Vector3(.59,1.8,.18),"",post.locker)
	locker.words = post.locker_words
	_red_paper(Transform3D(Basis.from_scale(Vector3.ONE*.86),Vector3(4.15,1.6,5.49)),"招银行柜员","周一至六 9—17 点\n底薪45 · 另计件\n进门找陈经理")
	_chief(_person(true,"银行职员",42,3081),Vector3(-3.02,.19,2.15),-PI/2)
	_word("陈经理",Vector3(-3.02,1.65,2.15),.11,TEAL,PI/2)
	customer.actor = _person(true,"在家照顾你",62,3082)
	customer.at = WAITING
	customer.actor.hide()
	customer_sign = _word("",Vector3(0,1.87,0),.105,IVORY,0,customer.actor)
	customer_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	customer_sign.outline_size = 6
	hall_lights.append(_lamp(Vector3(0,2.82,.65),5.1,.85))
	hall_lights.append(_lamp(Vector3(4.10,2.88,2.70),5.8,.59))
	hall_lights.append(_lamp(Vector3(-1.2,2.83,-2.45),4.8,.46))
	for lamp in hall_lights: lamp.light_color = Color("f6ede0")
	hall_lights[0].light_color = Color("fff0d8")
	_lamp_status(false)
	_led_status(-1)

func _pilot(at: Vector3) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = .015
	mesh.height = .030
	mesh.radial_segments = 10
	mesh.rings = 6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("263c3b")
	mat.emission_enabled = true
	mat.emission = Color("263c3b")
	mat.emission_energy_multiplier = .25
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = at
	add_child(node)
	status_leds.append(mat)

func _lamp_status(on: bool) -> void:
	_open_light = on
	ceiling_glow.visible = on
	for lamp in hall_lights:
		lamp.visible = on

func _led_status(phase: int) -> void:
	_phase = phase
	for i in status_leds.size():
		var on := (phase==0 and i==0) or (phase==2 and i>=1 and i<=3) or (phase==3 and i==4) or (phase==4 and i>=5)
		var tint := Color("6bd0a3") if on else Color("253e3b")
		if i==6 and on: tint = Color("e6a071")
		if phase==2 and i>=1 and i<=3 and post.piece and post.piece.counted[i-1]: tint = Color("64bf8c").darkened(.35)
		status_leds[i].albedo_color = tint
		status_leds[i].emission = tint
		status_leds[i].emission_energy_multiplier = 1.3 if on else .18

func progress_notes(i: int, progress: float) -> void:
	if i<0 or i>=notes.size(): return
	var tray := notes[i]
	var amount := tray.get_child_count()
	for j in amount:
		var bill := tray.get_child(j) as Node3D
		var f := clampf(progress*amount-j,0.0,1.0)
		bill.position = Vector3(0,float(j)*.012+sin(f*PI)*.065,-.36*f)
		bill.rotation.x = sin(f*PI)*.24


func _use(i: int) -> void:
	if post.piece!=null and boss_in(): post.piece.use(i)
	elif world: post.say("现在没有接单，找陈经理问问")

func _prompt(i: int) -> String:
	return post.piece.prompt(i) if post.piece else "银行工作台 · "+["叫号器","收钞托盘","收钞托盘","收钞托盘","核验机","办结键","复核键"][i]

func _changed() -> void:
	super()
	if not post.piece and board: board.text = "请更衣上岗" if post.row().on else "找陈经理应聘"

func prepare(w) -> void:
	receipt_time = 0.0
	receipt.hide()
	_leaving = false
	_response = 0.0
	customer_sign.text = ""
	clear_task()
	customer.at = WAITING
	customer.actor.position = WAITING
	customer.actor.show()
	customer.actor.pose(-PI/2,0,0,false,false)
	for i in w.spec[1].size():
		var tray := Node3D.new()
		tray.name = "逐张模拟钞票"
		add_child(tray)
		tray.position = Vector3(-.69+i*.5,1.052,.15)
		for j in w.spec[1][i]:
			var art := Shaper.quick()
			Art.note(art,i+j)
			var bill := art.build("游戏模拟钞票")
			tray.add_child(bill)
			bill.position.y = float(j)*.012
		notes.append(tray)
	refresh_task(w)

func called(n: int) -> void:
	_coming = true
	_arrived = false
	ticket_board.text = "请 %03d 号到 4 号台"%n
	post.say("请 %03d 号到四号业务柜台"%n,3)

func customer_arrived() -> bool:
	return _arrived

func move_notes(i: int) -> void:
	progress_notes(i,1.0)

func refresh_task(w) -> void:
	_led_status(w.stage)
	board.text = ["等候叫号","顾客正在过来","%s · 点钞 %d/3"%[w.title,w.counted.count(true)],"请核验业务单","核验结果请处理"][w.stage]
	readout.text = "%d 元"%w.sum_
	if w.stage==4:
		readout.text = "暂停复核" if w.spec[3] else "核验通过"
		board.text = w.spec[2]
		board.modulate = Color("ffb78f") if w.spec[3] else Color("b8ead4")
		post.say(w.spec[2],6)

func resolved(escalated: bool, title_: String) -> void:
	_leaving = true
	_response = 1.95
	receipt_time = 2.8
	receipt.show()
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
	if customer.actor and not _leaving:
		customer.actor.hide()
		receipt_time = 0.0
		receipt.hide()
	if board:
		_led_status(-1)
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
		var opened := near and boss_in()
		if opened!=_open_light: _lamp_status(opened)
		if near: post.remind()
	if not _awake: return
	if receipt_time>0:
		receipt_time = maxf(0.0,receipt_time-dt)
		receipt.position.z = -.24+clampf((2.8-receipt_time)*.21,0.0,.13)
		receipt.visible = receipt_time>0
	# 叫号灯轻微呼吸，进钞/核验时只改实体设备，不改 UI。
	if _phase==0 or _phase==3:
		_pulse += dt*3.0
		var led := status_leds[0 if _phase==0 else 4]
		led.emission_energy_multiplier = 1.05+.22*sin(_pulse)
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
