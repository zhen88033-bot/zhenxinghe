extends "res://脚本/单位.gd"
## 星华里原有银行内的业务柜台。存取款仍在原窗口，工作只处理 NPC 模拟业务。
const Appointments := preload("res://脚本/服务预约账.gd")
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
var customer_models := {}
var queue_screen: Label3D
var clock_screen: Label3D
var receipt_label: Label3D
var task_light: SpotLight3D
var verify_lamps: Array[MeshInstance3D] = []
var _verify_lit: StandardMaterial3D
var _verify_dark: StandardMaterial3D
var _verify_count := -1
var _pilot_mesh: SphereMesh
var _clock_text := ""
var _queue_text := ""
var slip_board: Label3D
var customer_spot: StaticBody3D
var slip: Node3D
var _npc_booking := -1
var _npc_clock := 0.0
var _npc_phase := 0
var _npc_teller: Node3D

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
	return _appointment(0) if boss_in() else null

func next_piece():
	return _appointment(post.row().count) if boss_in() and not Appointments.peek(post.row()).is_empty() else null

func order(n: int) -> Node:
	var p := Work.new()
	p.setup(n,post.today())
	return p

func _appointment(n: int) -> Node:
	var req := Appointments.peek(post.row())
	var w = order(n)
	if not req.is_empty():
		w.setup(req.kind-post.today(),post.today())
		w.appointment=req.id
	return w

func _cancel_npc() -> void:
	if _npc_booking<0: return
	_npc_booking=-1
	_npc_phase=0
	_npc_clock=0
	if _npc_teller: _npc_teller.hide()
	clear_task()

# 在原等候区出现顾客，柜员自行叫号、到台、核验模拟业务、领纸离开。
# 不动玩家银行存款，不走玩家工资接口。
func _npc_tick(dt: float) -> void:
	if post.piece or post.duty or post.trying or not boss_in():
		_cancel_npc()
		return
	if _leaving: return
	var req := Appointments.peek(post.row())
	if _npc_booking>=0 and req.get("id",-1)!=_npc_booking: _cancel_npc()
	if _npc_booking<0:
		if req.is_empty(): return
		_npc_booking=req.id
		_npc_phase=0
		_npc_clock=0
		var spec: Array = Work.CASES[req.kind]
		_choose_customer(spec[0])
		customer.at=WAITING
		customer.actor.position=WAITING
		customer.actor.show()
		customer_sign.text="等候 "+spec[0]
		if not _npc_teller:
			_npc_teller=_person(true,"银行职员",32,3085)
			_npc_teller.position=Vector3(-.1,0,-1.3)
		_npc_teller.show()
		_npc_teller.pose(PI,0,0,false,false)
		_queue("等待 · %03d号"%posmod(_npc_booking,900))
		board.text="同事受理 · "+spec[0]
	if _npc_phase==0:
		_npc_clock+=dt
		if _npc_clock>=1.2:
			_npc_phase=1
			_npc_clock=0
			customer_sign.text="到柜台办理"
			_coming=true
			_arrived=false
			ticket_board.text="请 %03d 号到 4 号台"%posmod(_npc_booking,900)
			_queue("%03d 号 → 04"%posmod(_npc_booking,900))
	elif _npc_phase==1 and _arrived:
		_npc_phase=2
		_npc_clock=0
		_npc_teller.reach(1,Vector3(.18,1.10,.35))
		var spec: Array=Work.CASES[req.kind]
		_build_note_trays(spec[1])
		slip_board.text="%s\n柜面业务单"%spec[0]
	elif _npc_phase==2:
		_npc_clock+=dt
		board.text="同事逐叠点钞"
		var count: Array=Work.CASES[req.kind][1]
		var reached:=0
		for i in 3:
			var f:=clampf(_npc_clock/1.3-i,0.0,1.0)
			progress_notes(i,f)
			reached+=floori(count[i]*f)*100
		readout.text="%d 元"%reached
		if _npc_clock>=3.9:
			_npc_phase=3
			_npc_clock=0
	elif _npc_phase==3:
		_npc_clock+=dt
		board.text="同事核验 · "+Work.CASES[req.kind][0]
		if Work.CASES[req.kind][0]=="缴费汇款" and _npc_clock<.8:
			board.text="同事与客户核对更正单据"
			customer_sign.text="我确认重填业务单"
		scan_progress(_npc_clock/2.0)
		if _npc_clock>=2.0:
			var review: bool=Work.CASES[req.kind][3]
			if Appointments.finish(post.row(true),_npc_booking,"npc"):
				resolved(review,Work.CASES[req.kind][0])
			_npc_booking=-1
			_npc_phase=0
			_npc_teller.hide()
			_clear_notes()
			board.text="同事已办理 · 等候新预约"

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
	receipt_label = _word("",Vector3(0,.006,.05),.024,INK,0,receipt)
	receipt_label.rotation.x = -PI/2
	receipt.position = Vector3(-1.13,1.179,-.24)
	receipt.hide()
	for i in 7:
		var at: Vector3 = [Vector3(-1.14,1.025,.16),Vector3(-.69,1.025,.15),Vector3(-.19,1.025,.15),Vector3(.31,1.025,.15),Vector3(.91,1.025,-.10),Vector3(.68,1.025,.30),Vector3(1.21,1.025,.30)][i]
		var size := Vector3(.41,.26,.36) if i<4 else Vector3(.56,.31,.34) if i==4 else Vector3(.34,.14,.2)
		var spot := Spot.make(self,at,size,"",_use.bind(i))
		spot.words = _prompt.bind(i)
		spots.append(spot)
		_word(["叫号","钞票一","钞票二","钞票三","核验机","办结","复核"][i],Vector3(at.x,1.075,.506 if i!=4 else -.28),.065,IVORY if i==4 else INK)
	# 顾客交来的虚构业务单置于竖向票夹，单独实体 E 操作。
	slip = Node3D.new()
	slip.position = Vector3(-.17,1.24,-.357)
	add_child(slip)
	var clip := Shaper.quick()
	Art.rounded(clip,Vector3(0,0,0),Vector3(.44,.236,.045),.010,Shaper.VENEER,Color("9d7957"))
	Art.box(clip,Vector3(0,.012,.027),Vector3(.405,.210,.009),Shaper.PLAIN,Color("f3eddd"))
	Art.box(clip,Vector3(0,.209,.037),Vector3(.15,.023,.016),Shaper.SATIN_STEEL,Color("c8c5b8"))
	slip.add_child(clip.build("业务单和纸夹"))
	slip_board = _word("空白业务单",Vector3(0,.115,.036),.054,INK,0,slip)
	var slip_spot := Spot.make(self,Vector3(-.17,1.24,-.31),Vector3(.44,.24,.10),"",_use.bind(7))
	slip_spot.words = _prompt.bind(7)
	spots.append(slip_spot)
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
	var details := Shaper.quick()
	Art.details(details)
	_done(details,"墙面格栅与服务导览")
	for i in 3:
		_word(["01 · 存款","02 · 取款","03 · 查询"][i],Vector3(-1.75+i*3.4,2.32,-4.13),.104)
	clock_screen = _word("营业时间 09:00—17:00",Vector3(1.65,3.10,-4.105),.103,Color("a6e5c7"))
	queue_screen = _word("等候叫号",Vector3(4.55,1.50,4.327),.115,Color("a6e5c7"))
	_word("四号柜台",Vector3(4.55,1.68,4.327),.095,IVORY)
	_word("请在侧区排队",Vector3(4.55,1.35,4.327),.068,IVORY)
	_make_verify_lamps()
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
	chief.actor.position = chief.at+Vector3.UP*(0.42-0.83*chief.actor.scale.y)
	if chief.actor.is_node_ready(): chief.actor.sit(chief.yaw)
	else: chief.actor.ready.connect(func(): chief.actor.sit(chief.yaw),CONNECT_ONE_SHOT)
	customer.actor = _person(true,"在家照顾你",62,3082)
	customer_models["老人"] = customer.actor
	customer.at = WAITING
	customer.actor.hide()
	customer_sign = _word("",Vector3(0,1.87,0),.105,IVORY,0,customer.actor)
	customer_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	customer_sign.outline_size = 6
	customer_spot = Spot.make(customer.actor,Vector3(0,.20,0),Vector3(.56,1.25,.56),"请顾客确认金额",_confirm_customer)
	customer_spot.collision_layer = 0
	hall_lights.append(_lamp(Vector3(0,2.82,.65),5.1,.85))
	hall_lights.append(_lamp(Vector3(4.10,2.88,2.70),5.8,.59))
	hall_lights.append(_lamp(Vector3(-1.2,2.83,-2.45),4.8,.46))
	for lamp in hall_lights: lamp.light_color = Color("f6ede0")
	hall_lights[0].light_color = Color("fff0d8")
	task_light = SpotLight3D.new()
	task_light.position = Vector3(0,3.20,.69)
	task_light.rotation.x = -PI/2
	task_light.spot_range = 3.6
	task_light.spot_angle = 46.0
	task_light.light_color = Color("fff3df")
	task_light.light_energy = .72
	task_light.shadow_enabled = false
	add_child(task_light)
	_lamp_status(false)
	_led_status(-1)

func _pilot(at: Vector3) -> void:
	if _pilot_mesh==null:
		_pilot_mesh = SphereMesh.new()
		_pilot_mesh.radius = .015
		_pilot_mesh.height = .030
		_pilot_mesh.radial_segments = 10
		_pilot_mesh.rings = 6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("263c3b")
	mat.emission_enabled = true
	mat.emission = Color("263c3b")
	mat.emission_energy_multiplier = .25
	var node := MeshInstance3D.new()
	node.mesh = _pilot_mesh
	node.material_override = mat
	node.position = at
	add_child(node)
	status_leds.append(mat)

func _lamp_status(on: bool) -> void:
	_open_light = on
	ceiling_glow.visible = on
	task_light.visible = on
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

## 核验机的小分段显示与收银小票都跟真实业务进度，不增加互动碰撞。
func _make_verify_lamps() -> void:
	_verify_dark = StandardMaterial3D.new()
	_verify_dark.albedo_color = Color("253a39")
	_verify_lit = StandardMaterial3D.new()
	_verify_lit.albedo_color = Color("80cdb4")
	_verify_lit.emission_enabled = true
	_verify_lit.emission = Color("6ece99")
	_verify_lit.emission_energy_multiplier = .85
	var segment := BoxMesh.new()
	segment.size = Vector3(.054,.012,.005)
	for i in 5:
		var node := MeshInstance3D.new()
		node.mesh = segment
		node.position = Vector3(.79+float(i)*.059,1.284,.109)
		add_child(node)
		verify_lamps.append(node)
	scan_progress(0.0)

func scan_progress(f: float) -> void:
	var n := clampi(floori(f*5),0,5)
	if _verify_count==n: return
	_verify_count = n
	for i in verify_lamps.size(): verify_lamps[i].material_override = _verify_lit if i<n else _verify_dark

func _queue(state: String) -> void:
	if _queue_text==state: return
	_queue_text = state
	queue_screen.text = state

func _clock() -> void:
	var words := ("营业中" if boss_in() else "已打烊")+"   "+Post.clock(world.day_night.hour)
	if _clock_text!=words:
		_clock_text = words
		clock_screen.text = words

func _choose_customer(title_: String) -> void:
	var key := "老人" if title_ in ["老人转账","陌生来电催缴"] else "男顾客" if title_ in ["现金存入","零钞换整"] else "女顾客"
	if not customer_models.has(key):
		customer_models[key] = _person(key=="女顾客","会计" if key=="女顾客" else "工厂工人",35 if key=="女顾客" else 44,3083 if key=="女顾客" else 3084)
		customer_models[key].hide()
	var next = customer_models[key]
	if customer.actor!=next:
		customer.actor.hide()
		customer.actor = next
		customer_sign.reparent(next,false)
		customer_spot.reparent(next,false)
	customer.phase = 0.0
	customer.speed = 0.0

func _confirm_customer() -> void:
	if post.piece and post.piece.needs_customer() and boss_in(): post.piece.correct_amount()

func progress_notes(i: int, progress: float) -> void:
	if i<0 or i>=notes.size(): return
	var tray := notes[i]
	var amount := tray.get_child_count()
	for j in amount:
		var bill := tray.get_child(j) as Node3D
		var f := clampf(progress*amount-j,0.0,1.0)
		var target := Vector3(0,float(j)*.012+sin(f*PI)*.065,-.36*f)
		if not bill.position.is_equal_approx(target):
			bill.position = target
			bill.rotation.x = sin(f*PI)*.24


func _use(i: int) -> void:
	if post.piece!=null and boss_in(): post.piece.use(i)
	elif world: post.say("现在没有接单，找陈经理问问")

func _prompt(i: int) -> String:
	return post.piece.prompt(i) if post.piece else "银行工作台 · "+["叫号器","收钞托盘","收钞托盘","收钞托盘","核验机","办结键","复核键","业务单"][i]

func _changed() -> void:
	super()
	if not post.piece and board: board.text = "请更衣上岗" if post.row().on else "找陈经理应聘"

func prepare(w) -> void:
	_cancel_npc()
	receipt_time = 0.0
	receipt.hide()
	_leaving = false
	_response = 0.0
	customer_sign.text = ""
	clear_task()
	_choose_customer(w.title)
	customer.at = WAITING
	customer.actor.position = WAITING
	customer.actor.show()
	customer.actor.pose(-PI/2,0,0,false,false)
	_build_note_trays(w.spec[1])
	refresh_task(w)

func _build_note_trays(amounts: Array) -> void:
	_clear_notes()
	for i in amounts.size():
		var tray := Node3D.new()
		tray.name = "逐张模拟钞票"
		add_child(tray)
		tray.position = Vector3(-.69+i*.5,1.052,.15)
		for j in amounts[i]:
			var bill := MeshInstance3D.new()
			bill.name = "游戏模拟钞票"
			bill.mesh = Art.note_mesh(i+j)
			tray.add_child(bill)
			bill.position.y = float(j)*.012
		notes.append(tray)

func called(n: int) -> void:
	_coming = true
	_arrived = false
	ticket_board.text = "请 %03d 号到 4 号台"%n
	_queue("%03d 号 → 04"%n)
	post.say("请 %03d 号到四号业务柜台"%n,3)

func customer_arrived() -> bool:
	return _arrived

func move_notes(i: int) -> void:
	progress_notes(i,1.0)

func refresh_task(w) -> void:
	_led_status(w.stage)
	board.modulate = Color("fff5df")
	scan_progress(1.0 if w.stage==4 else 0.0)
	slip_board.text = "%s\n金额 ¥%d"%[w.title,w.declared_amount]
	customer_spot.collision_layer = 2 if w.needs_customer() else 0
	if w.stage==0: _queue("等候 %03d 号"%w.ticket)
	elif w.stage>=2: _queue("办理 %03d 号"%w.ticket)
	board.text = ["等候叫号","顾客正在过来","%s · 点钞 %d/3"%[w.title,w.counted.count(true)],"请操作核验机" if w.slip_checked else "先查看业务单","核验结果请处理"][w.stage]
	readout.text = "%d 元"%w.sum_
	if w.stage==4:
		readout.text = "暂停复核" if w.should_review() else "核验通过"
		board.text = w.result()
		board.modulate = Color("ffb78f") if w.should_review() else Color("b8ead4")
		post.say(w.result(),6)

func resolved(escalated: bool, title_: String) -> void:
	if post.piece and post.piece.appointment>=0: Appointments.finish(post.row(true),post.piece.appointment,"player")
	_leaving = true
	_response = 1.95
	receipt_time = 2.8
	receipt.scale.z = .18
	receipt_label.text = "复核回执" if escalated else "办理回执"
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
		scan_progress(0.0)
		customer_spot.collision_layer = 0
		slip_board.text = "空白业务单"
		_queue("等候叫号")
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
		var distance := global_position.distance_to(player.global_position)
		var near := world.in_city and distance<90
		visible = near
		_awake = near and distance<25
		for spot in spots: spot.collision_layer = 2 if near else 0
		if not _in_bank() or not boss_in():
			if post.duty: post.leave("离开营业厅或已打烊，工服交还；工钱照记")
			elif post.trying: post._abandon()
		if boss_in(): Appointments.offer(post.row(true),post.today(),world.day_night.hour,9,2,6)
		var opened := near and boss_in()
		if opened!=_open_light: _lamp_status(opened)
		chief.actor.visible = opened
		chief.actor.get_meta("spot").collision_layer = 2 if opened else 0
		if _awake:
			_clock()
			post.remind()
		else:
			# 离屏仅每 0.25 秒推进同一来客/同事实际路程，停止高频演出与HUD。
			receipt_time = 0.0
			receipt.hide()
			_paying = 0.0
			_cash.hide()
			_look = -1.0
			if world.in_city:
				_npc_tick(.25)
				_customer_move(.25)
			else: _cancel_npc()
	if not _awake: return
	_npc_tick(dt)
	if receipt_time>0:
		receipt_time = maxf(0.0,receipt_time-dt)
		receipt.position.z = -.24+clampf((2.8-receipt_time)*.21,0.0,.13)
		receipt.scale.z = lerpf(.18,1.0,clampf((2.8-receipt_time)*1.5,0.0,1.0))
		receipt.visible = receipt_time>0
	# 叫号灯轻微呼吸，进钞/核验时只改实体设备，不改 UI。
	if post.piece and (_phase==0 or _phase==3):
		_pulse += dt*3.0
		var led := status_leds[0 if _phase==0 else 4]
		led.emission_energy_multiplier = 1.05+.22*sin(_pulse)
	# 经理闲坐时不反复重算骨骼；谈话、交钱、转回固定坐姿时才更新。
	if _look>=0 or _paying>0 or _cash.visible or hud.asks.visible and hud.asks.who==boss or absf(angle_difference(chief.yaw,chief_yaw))>.008:
		_tick_chief(dt)
	_customer_move(dt)

func _customer_move(dt: float) -> void:
	if _coming and _go(customer,AT_DESK,1.1,dt):
		_arrived = true
		_coming = false
		customer.yaw = 0.0
		_pose(customer)
	if _leaving and not _coming:
		if _response>0:
			_response -= dt
			if _response<=0: customer_sign.text = ""
		elif _go(customer,WAITING,1.15,dt):
			_leaving = false
			customer.actor.hide()
	if customer.actor.visible and (_coming or _leaving) and _awake: _pose(customer)
