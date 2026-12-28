extends SceneTree
## DREAM_TEST=1 XDG_DATA_HOME=.godot/test/j godot --headless --fixed-fps 60 --script res://工具/银行测试.gd
## 实拍：DREAM_TEST=1 --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/银行测试.gd -- 实拍前/实拍后
## 第三轮对比：把本脚本放入 84191fe 的独立查看工作区，参数改为 -- 优化前；
## 本分支用 -- 优化后。两次固定 1280x720、时间、机位和同一试工状态。
## 实拍前也可将本脚本复制到初次开发前工作区，仅拍大厅。
const Book := preload("res://脚本/行业账.gd")
var ui
var p: Player
var unit
var fails := 0
var lightweight := false

class TestStreet extends Node3D:
	var rooms := {}
	var player: Player
	func inside(_id: String) -> bool:
		var q := (rooms["银行"] as Node3D).to_local(player.global_position)
		return absf(q.x)<5.5 and q.z>=-5 and q.z<5.55 and q.y>=-1 and q.y<7.2

class TestDepartment extends Node3D:
	var cases := {"duty":false}
	var duty := false

class TestHud extends Node:
	var travel: Travel
	var day_night: DayNight
	var player: Player
	var atlas := {"places":{},"_city":Vector2.ZERO}
	var asks := preload("res://脚本/问答.gd").new()
	var freight := {}
	func say(_words: String,_sec := 4.0) -> void: pass

func setup_light():
	var h := TestHud.new()
	root.add_child(h)
	p = preload("res://场景/玩家.tscn").instantiate()
	root.add_child(p)
	p.center = Vector2.ZERO
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(30,.2,30)
	ground.add_child(shape)
	ground.position.y = -.1
	root.add_child(ground)
	var street := TestStreet.new()
	root.add_child(street)
	street.player = p
	var room := StaticBody3D.new()
	root.add_child(room)
	street.rooms["银行"] = room
	preload("res://脚本/店铺内景.gd").new().build(room,"银行",["22566a","存钱","取钱","余额"],street)
	var u = load("res://脚本/银行柜台.gd").new()
	root.add_child(u)
	u.storefront(street)
	var world := Travel.new()
	world.player = p
	world.city = City.new()
	world.city.station = TestDepartment.new()
	world.city.firehouse = TestDepartment.new()
	world.city.units.append(u)
	world.day_night = DayNight.new()
	world.in_city = true
	h.travel = world
	h.player = p
	h.day_night = world.day_night
	h.day_night.date = DayNight.day_of(2026,10,14)
	h.day_night.hour = 11
	h.freight = {"street":street}
	h.asks.setup(h)
	h.add_child(h.asks)
	u.link(world,h)
	ui = h
	

func _initialize() -> void:
	if not OS.has_environment("DREAM_TEST"):
		quit(2)
		return
	run.call_deferred()

func frames(n: int) -> void:
	for i in n: await physics_frame

func check(ok: bool, title: String) -> void:
	print("通过 " if ok else "失败 ",title)
	if not ok: fails += 1

func aim(at: Vector3) -> void:
	var d := (at-p.eye()).normalized()
	p.look_to(atan2(-d.x,-d.z),asin(d.y))

func place(at: Vector3) -> void:
	p.velocity = Vector3.ZERO
	p.global_position = at
	await frames(7)

func photo(room, after: bool, optimize := false) -> void:
	if DisplayServer.get_name()=="headless": quit(2); return
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.godot/银行实拍"))
	await place(room.to_global(Vector3(.57,.27,3.8)))
	aim(room.to_global(Vector3(-1.1,1.35,-.8)))
	await frames(7)
	for j in 3: await RenderingServer.frame_post_draw
	var tag := ("优化" if optimize else "改")+("后" if after else "前")
	root.get_texture().get_image().save_png("res://.godot/银行实拍/%s_大厅.png"%tag)
	if (after or optimize) and unit:
		unit.post._try()
		unit.post.piece.use(0)
		await frames(175)
		await place(unit.to_global(Vector3(0,.27,1.7)))
		aim(unit.to_global(Vector3(0,1.28,0)))
		await frames(5)
		for j in 3: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/银行实拍/%s_办理业务.png"%tag)
	quit(0)

func run() -> void:
	lightweight = "轻量" in OS.get_cmdline_user_args()
	if lightweight:
		setup_light()
	else:
		change_scene_to_file("res://场景/主场景.tscn")
		await scene_changed
		await frames(2)
		ui = current_scene.get_node("界面")
		p = ui.player
		ui.day_night.running = false
		ui.day_night.date = DayNight.day_of(2026,10,14)
		ui.day_night.hour = 11.0
		ui.travel.arrange(true)
	p.life.data.enabled = true
	p.life.data.cash = 500
	p.life.data.bank = 230
	var street = ui.freight.street
	var room = street.rooms["银行"]
	var units = ui.travel.city.units.filter(func(u): return u.name=="星华里银行柜台")
	unit = units.front() if units.size() else null
	var args := OS.get_cmdline_user_args()
	if "实拍前" in args or "实拍后" in args or "优化前" in args or "优化后" in args:
		await photo(room,"实拍后" in args or "优化后" in args,"优化前" in args or "优化后" in args)
		return
	check(unit!=null and units.size()==1,"唯一真实银行岗位")
	if not unit: quit(1); return
	await place(room.to_global(Vector3(0,.25,3.5)))
	await frames(30)
	check(unit.visible and unit._paper.visible and unit.boss_in(),"营业柜台红纸")
	check(street.inside("x05"),"能进营业厅")
	check(unit.room==room and unit.global_position.distance_to(room.global_position)<3,"岗位落在原银行")
	check(ui.atlas.places.has(unit.name),"导航登记")
	if not lightweight: check(street.shopping.present("x05"),"原银行服务店员仍在")
	check(Book.valid({}),"旧存档兼容")
	check(unit.hall_lights.size()==3 and unit.ceiling_glow.visible and unit.task_light.visible and unit.hall_lights.all(func(l): return l.visible),"营业厅三处局部照明加柜台射灯")
	check(unit.status_leds.size()==7 and unit.has_node("等候区水磨石、软包座椅与排队导向"),"等候区实体与七处状态灯")
	check(unit.verify_lamps.size()==5 and unit.has_node("墙面格栅与服务导览") and unit.clock_screen.text.contains("营业中"),"核验显示、实体导览和营业钟")
	var a = unit.Art.note_mesh(0)
	var b = unit.Art.note_mesh(3)
	check(a==b,"同色虚构钞票共用网格")
	# 从真实大门方向走向原银行的存取款窗口，验证新增排队柱和柜台不挡主通道。
	var from: Vector3 = room.to_global(Vector3(.8,.25,4.10))
	await place(from)
	aim(room.to_global(Vector3(.8,1.6,-1.50)))
	p.touch_keys[KEY_W] = 1.0
	await frames(106)
	p.touch_keys.erase(KEY_W)
	check(room.to_local(p.global_position).z<.30,"实际步行通过中央营业通道")

	await place(unit.to_global(Vector3(-1.8,.25,2.5)))
	var post = unit.post
	post.meet()
	ui.asks.key(KEY_2)
	ui.asks.key(KEY_1)
	check(post.trying and post.piece!=null,"现场面谈试工")
	if not post.piece: quit(1); return
	await work()
	check(post.row().on and post.row().count==1 and post.row().owed>0,"试工录用只记账")
	post.locker()
	check(post.duty and ui.travel.city.at_work()==unit,"换工服上岗")
	var before: int = post.row().count
	# 六种业务，正确核验与错误办结都测试。
	for i in 6:
		var task = unit.order(i)
		post._start(task)
		await work()
	check(post.row().count==before+6 and post.row().done==6,"六种业务完成一班")
	check(unit.customer_models.size()==3,"三类顾客按需构建、缓存复用")
	check(p.life.data.bank==230 and p.life.data.cash==500,"顾客业务不动玩家账")
	var owed: int = post.row().owed
	post.leave()
	post.meet()
	check(p.life.data.cash==500+owed and post.row().owed==0,"现金结算一次")
	post.meet()
	check(p.life.data.cash==500+owed,"重复结算不重复发钱")
	post.locker()
	post._start(unit.order(1))
	post.piece.use(0)
	await place(room.to_global(Vector3(0,.25,6.5)))
	await frames(25)
	check(not post.duty and not post.piece and unit.notes.is_empty(),"出门自由离岗、场面清理")
	await place(room.to_global(Vector3(0,.25,3.5)))
	post.locker()
	post._start(unit.order(2))
	post.reset()
	check(not post.piece and not post.duty and unit.notes.is_empty(),"读档清理试工、现金托盘及制服")
	ui.day_night.date = DayNight.day_of(2026,10,18)
	check(not unit.boss_in(),"周日休业")
	await frames(20)
	check(not unit.ceiling_glow.visible and not unit.task_light.visible and unit.hall_lights.all(func(l): return not l.visible),"休业局部灯关闭")
	post.locker()
	check(not post.duty,"休业不允许上岗")
	check(Book.valid(p.life.data.trade),"岗位新存档兼容")
	await place(unit.to_global(Vector3(0,.25,35)))
	await frames(20)
	check(not unit._awake and unit.visible and not unit.receipt.visible,"远离银行25米停止动态，静态场景保留")
	# 真实营业厅重新开启，玩家不上岗。自主顾客办理与工资隔离。
	ui.day_night.date=DayNight.day_of(2026,10,19)
	ui.day_night.hour=11
	var r: Dictionary=post.row(true)
	r.erase("jkn_service")
	var money: int=p.life.data.cash
	var old_bank: int=p.life.data.bank
	var old_owed: int=r.owed
	await place(room.to_global(Vector3(0,.25,3.3)))
	await frames(65)
	check(unit._npc_booking>=0 and unit.customer.actor.visible and unit._npc_teller.visible,"NPC预约自动在营业厅等候，玩家未应聘时也可受理")
	var req: Dictionary=unit.Appointments.peek(r)
	await frames(600)
	check(r.jkn_service.npc==1 and unit.Appointments.peek(r).is_empty(),"同事叫号后顾客实际走到柜台、核验并完成唯一预约")
	check(r.owed==old_owed and p.life.data.cash==money and p.life.data.bank==old_bank,"NPC业务不改变玩家工资余额")
	ui.day_night.hour=13
	await frames(35)
	var waiting: Dictionary=unit.Appointments.peek(r)
	check(not waiting.is_empty() and waiting.id!=req.id,"下一个时段产生新业务，不重复旧预约")
	post.locker()
	var appointment_task = unit._appointment(0)
	post._start(appointment_task)
	check(appointment_task.appointment==waiting.id and unit._npc_booking==-1,"玩家实际接手同一客户，NPC释放，不重复")
	post.reset()
	check(unit.Appointments.peek(r).id==waiting.id,"中途离岗保留未完成预约")
	check(unit.Appointments.valid(bytes_to_var(var_to_bytes(r))),"预约账存档往返")
	await place(unit.to_global(Vector3(0,.25,35)))
	await frames(710)
	check(not unit._awake and r.jkn_service.npc==2 and unit.Appointments.peek(r).is_empty(),"玩家走出银行后同事低频推进实际业务，不等玩家回去")
	print("银行测试失败数 ",fails)
	quit(1 if fails else 0)

func operate(i: int,hold := false) -> void:
	var spot: StaticBody3D = unit.spots[i]
	var at := spot.get_child(0).global_position as Vector3
	var pos: Vector3 = spot.global_position+unit.global_basis.z*1.05
	pos.y = unit.global_position.y+.25
	# 核验机置于后侧，需从右侧位置瞄准避免近处的键挡住。
	if i==4: pos += unit.global_basis.x*.45
	await place(pos)
	aim(at)
	await frames(4)
	check(p.target==spot,"业务实物可对准 %d %s"%[i,p.target])
	# 由碰撞体的 E 回调操作；保持按住并对准的状态才累积。
	if hold: p.touch_keys[KEY_E] = 1.0
	spot.use()
	if hold:
		unit.post.piece.tick(6.0)
		p.touch_keys.erase(KEY_E)

func work() -> void:
	var w = unit.post.piece
	if not w: check(false,"派单存在"); return
	await operate(0)
	await frames(190)
	check(w.stage==2,"真实顾客步行到柜台")
	if w.stage!=2: return
	w.use(1)
	w.tick(.3)
	check(w.sum_==0 and not w.counted[0],"不对准按住不能点钞")
	# 实体动画按住才移动，半途松手纸票回到原盘且不记钱。
	var first: StaticBody3D = unit.spots[1]
	var pos: Vector3 = first.global_position+unit.global_basis.z*1.05
	pos.y = unit.global_position.y+.25
	await place(pos)
	aim(first.get_child(0).global_position)
	await frames(4)
	p.touch_keys[KEY_E] = 1.0
	first.use()
	w.tick(.4)
	var moved: Node3D = unit.notes[0].get_child(0)
	check(moved.position.z<-.01,"按住点钞时第一张实体纸票发生位移")
	p.touch_keys.erase(KEY_E)
	w.tick(.05)
	check(is_zero_approx(moved.position.z) and w.sum_==0,"松手取消点钞并复位纸票")
	for i in range(1,4): await operate(i,true)
	check(w.stage==3 and w.sum_==100*(w.spec[1][0]+w.spec[1][1]+w.spec[1][2]),"验钞现金三叠足额")
	if w.stage!=3: return
	var total: int = w.sum_
	w.use(1)
	check(w.sum_==total,"复查已点现金不重复计数")
	w.use(4)
	check(w.stage==3 and w.held<0 and not w.slip_checked,"没有查阅业务单不得核验")
	await operate(7)
	check(w.slip_checked and unit.slip_board.text.contains(str(w.declared_amount)),"实体业务单核对金额")
	# 实际核验动作驱动机身五段显示，松手会复位。
	var verifier: StaticBody3D = unit.spots[4]
	var vpos: Vector3 = verifier.global_position+unit.global_basis.z*1.05+unit.global_basis.x*.45
	vpos.y = unit.global_position.y+.25
	await place(vpos)
	aim(verifier.get_child(0).global_position)
	await frames(4)
	p.touch_keys[KEY_E] = 1.0
	verifier.use()
	w.tick(1.2)
	check(unit._verify_count>0 and unit._verify_count<5,"核验设备实体进度段亮起")
	p.touch_keys.erase(KEY_E)
	w.tick(.05)
	check(unit._verify_count==0,"松手核验段复位")
	await operate(4,true)
	check(w.stage==4,"已核验")
	if w.stage!=4: return
	if w.spec[3]:
		w.correct_amount()
		check(w.stage==4 and w.should_review(),"可疑业务不可通过修改金额绕过复核")
	if w.needs_customer():
		w.use(5)
		check(unit.post.piece==w and not w.over,"金额不符拦截办结")
		var cspot: StaticBody3D = unit.customer_spot
		var cpos: Vector3 = cspot.global_position+unit.global_basis.z*1.08
		cpos.y = unit.global_position.y+.25
		await place(cpos)
		aim(cspot.get_child(0).global_position)
		await frames(4)
		check(p.target==cspot,"当面向顾客确认金额")
		cspot.use()
		check(w.stage==3 and w.declared_amount==w.sum_ and not w.slip_checked,"顾客确认后更正并要求重核")
		await operate(7)
		await operate(4,true)
		check(w.stage==4 and not w.should_review(),"更正单据后复核通过")
	w.use(5 if w.should_review() else 6)
	check(unit.post.piece==w and not w.over,"错误选择被拦截")
	await operate(6 if w.should_review() else 5)
	check(unit.post.piece==null and w.over,"正确处理并完成计件")
	check(unit.receipt.visible and unit.receipt_time>0,"办理完毕现场吐出纸回执")
