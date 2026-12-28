extends SceneTree
const Hall := preload("res://脚本/厂房内景.gd")
const Book := preload("res://脚本/制造订单账.gd")
const Orders := preload("res://脚本/制造订单.gd")
const Ledger := preload("res://脚本/行业账.gd")
const F := Hall.F
const Supply:=preload("res://脚本/供货链账.gd")
func milk_fixture(passed_:int,boxes_:int)->void:
	if unit.info.id!="C1":return
	var now:int=ui.day_night.date*24+floori(ui.day_night.hour)
	var need:int=12*(passed_+boxes_+c.commercial.stack)
	var have:int=Supply.available(p.life,"c1","milk_raw")
	if have<need:Supply.deposit(p.life,"c1","milk_raw",need-have,"test-order-fixture:%d:%d"%[now,Supply.totals(p.life,"c1","milk_raw").made],now)
	c.commercial.passed=passed_;c.commercial.boxes=boxes_
var failed := 0
var p: Player
var ui
var travel: Travel
var unit
var o
var c
var post
func _initialize() -> void: run.call_deferred()
func check(ok: bool,msg: String) -> void:
	print("通过 " if ok else "没过 ",msg)
	if not ok: failed += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func until(f: Callable,s: float) -> bool:
	for i in int(s*60):
		if f.call(): return true
		await physics_frame
	return f.call()
func put(q: Vector3) -> void:
	p.velocity = Vector3.ZERO
	p.global_position = unit.to_global(q)
	await frames(5)
func use(spot: StaticBody3D) -> bool:
	var center: Vector3 = spot.get_child(0).global_position
	var d := (center-p.eye()).normalized()
	p.look_to(atan2(-d.x,-d.z),asin(d.y))
	await frames(4)
	if p.target!=spot:
		print("    对准失败: ",spot.prompt()," 实际: ",p.target.prompt() if p.target else "空")
		return false
	var k := InputEventKey.new()
	k.physical_keycode = KEY_E
	k.pressed = true
	root.push_input(k,true)
	await frames(3)
	return true
func near(spot: StaticBody3D) -> void:
	var q: Vector3 = spot.position
	await put(Vector3(q.x,F,q.z-1.0))
func do_special() -> bool:
	# 独特工序必须亲自操作，不能直接给标签通过标志。
	var ok := true
	for action in o.special.steps(o.special.v):
		await near(o.special.buttons[action])
		ok = (await use(o.special.buttons[action])) and ok
	await near(o.special.buttons[3])
	ok = (await use(o.special.buttons[3])) and ok
	return ok and o.special.done
func refold_only() -> void:
	unit = travel.city.units.filter(func(u): return u.name=="水岸乳品厂")[0]
	await put(Vector3(-2,F,-23))
	unit.finish_now()
	await frames(8)
	o = unit.orders
	c = unit.crew
	post = unit.post
	o.reset()
	o.chat = 999.0
	for w in c.crew: w.chat = 999.0
	c.passed = 3
	c.boxes = 0
	milk_fixture(3,0)
	post.row(true).on = true
	post.locker()
	post._next = 0
	if post.piece: post._put_down()
	# 从工作岛入口侧沿真实生产通道走到专线，不靠传送过墙。
	await put(Vector3(-3.8,F,-28.6))
	p.touch_keys[KEY_W] = 1.0
	var arrived := false
	for i in 60*20:
		var target: Vector3 = unit.to_global(Vector3(-12.9,F,-28.6))
		var delta := target-p.global_position
		if Vector2(delta.x,delta.z).length()<.28:
			arrived = true
			break
		p.look_to(atan2(-delta.x,-delta.z),0.0)
		await physics_frame
	p.touch_keys.erase(KEY_W)
	check(arrived,"从入口沿实体车间通道能走到专线")
	await near(o.tickets[0])
	check(await use(o.tickets[0]) and o.chosen==0,"收搭前有实体订单")
	if post.piece: post._put_down()
	post.reset()
	var old: Dictionary = o.row().duplicate(true)
	unit._fold()
	unit.finish_now()
	await frames(6)
	check(unit.ready_ and o.special.buttons.size()==4 and o.special.meshes.size()==9,"重进只保留本代工装节点")
	check(o.row()==old,"收搭后的订单账相同")
	post.row(true).on = true
	post.locker()
	post._next = 0
	if post.piece: post._put_down()
	c.passed = 2
	milk_fixture(2,c.boxes)
	o.chat = 999.0
	for w in c.crew: w.chat = 999.0
	await near(o.tickets[0])
	check(await use(o.tickets[0]),"重新进入时能对准新订单牌")
	check(await do_special(),"重进后新专线工装真的可操作")
	if post.piece: post._put_down()
	check(c.order_reserved==0,"重进后放弃任务仍回收库存")
	post.reset()
	print("制造订单收搭失败数 ",failed)
	quit(0 if failed==0 else 1)
func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	ui = current_scene.get_node("界面")
	p = ui.player
	travel = ui.travel
	ui.day_night.running = false
	ui.day_night.date = DayNight.day_of(2026,9,14)
	ui.day_night.hour = 10.5
	ui.day_night.climate = Vector4.ZERO
	travel.arrange(true)
	p.life.data.enabled = false
	if "收搭" in OS.get_cmdline_user_args():
		await refold_only()
		return
	for name_ in preload("res://脚本/厂子表.gd").PLANTS:
		unit = travel.city.units.filter(func(u): return u.name==name_)[0]
		print("—— ",name_)
		await put(Vector3(-2,F,-23.0))
		unit.finish_now()
		await frames(10)
		o = unit.orders
		c = unit.crew
		post = unit.post
		post.reset()
		o.reset()
		o.chat = 999.0
		await frames(3)
		for w in c.crew: w.chat = 999.0
		c.raw = 0
		c.wip = 0
		c.passed = 2
		c.boxes = 0
		milk_fixture(2,0)
		c.reserved = 0
		c.npc_box = 0
		c.order_reserved = 0
		post.row(true).on = true
		post.row(true).last = post.today()
		post.locker()
		post._next = 0.0
		if post.piece: post._put_down()
		await frames(6)
		check(post.duty,"正式上班后可接订单")
		check(o.actor.visible and o.parent.is_inside_tree(),"工作岛和订单工友实际加载")
		check(o.pending(0)==2 and o.pending(1)==3,"今日急单和常单有不同额度")
		var ticket: StaticBody3D = o.tickets[0]
		await near(ticket)
		var cash_before: int = post.row().owed
		check(await use(ticket),"对准实体急单牌按 E")
		check(o.chosen==0 and c.passed==1 and c.order_reserved==1 and post.piece==o.job,"实际合格库存预留并占成品容量")
		if o.chosen<0:
			post.reset()
			continue
		await near(o.seal_spot)
		check(await use(o.seal_spot) and not o.sealed,"未完成专线不能提前封签")
		await near(o.special.buttons[3])
		check(await use(o.special.buttons[3]) and not o.special.done,"未经独有操作无法通过专线")
		check(await do_special(),"逐一操作实体专线："+o.special.TITLES[o.code])
		check(o.special.require(o.special.state,o.special.v),"独立工序目标完成")
		var right: int = o.variant(0)
		await near(o.tags[1-right])
		check(await use(o.tags[1-right]),"物理选择另一款标签")
		await near(o.seal_spot)
		check(await use(o.seal_spot),"实际封签交互")
		check(not o.sealed and o.mistakes==1 and c.boxes==0,"错误款式无法通过，不增加库存")
		await near(o.tags[right])
		check(await use(o.tags[right]),"改拿正确标签")
		await near(o.seal_spot)
		check(await use(o.seal_spot),"正确款封签")
		check(o.sealed and unit.tool.thing==o.held and p.spare==unit.tool,"实物箱拿在手中")
		await near(o.output_spot)
		check(await use(o.output_spot),"亲手送入验收架")
		check(o.chosen<0 and c.order_reserved==0 and c.boxes==1 and c.passed==1,"预留消耗且唯一成品入真实库存")
		check(o.row().done[0]==1 and o.row().ontime[0]==1 and o.row().player[0]==1,"准时交付和玩家贡献有账")
		check(post.row().owed>cash_before and post.piece==null,"交付后才记一次计件工资")
		var pay: int = post.row().owed
		o.deliver()
		check(post.row().owed==pay and c.boxes==1,"不能重复验收或重复记工资")
		post._next = 0.0
		await near(o.tickets[1])
		check(await use(o.tickets[1]),"可自由选择普通单")
		check(o.chosen==1 and c.order_reserved==1,"普通单也预留实物")
		check(await do_special(),"普通单另一款式同样必须亲手完成专线")
		if post.piece: post._put_down()
		check(c.passed==1 and c.order_reserved==0 and o.row().done[1]==0,"放弃订单退回合格品、不虚增完工")
		post.leave()
		o.chat = 0.0
		# 只在场景中推进新增工友，冻结原四岗位以验证准确的数量变化。
		c.passed = 5
		c.boxes = 2
		milk_fixture(5,2)
		await put(Vector3(-5,F,-29.0))
		check(await until(func(): return o.npc>=0,9),"有溢出合格品时工友主动领单")
		check(o.npc==0 and c.order_reserved==1 and c.passed==4,"同事优先未完成急单，预留真实库存")
		var before: Vector3 = o.actor.position
		check(await until(func(): return o.npc_phase=="送专线",6),"工友实际从工作台抱起订单箱")
		unit.power(false)
		await frames(40)
		check(o.actor.position.distance_to(before)<.04 and c.order_reserved==1,"停线暂停订单工友、不丢预留")
		unit.power(true)
		check(await until(func(): return o.npc_phase=="专线工序",5),"恢复生产后工友来到厂别专线")
		check(await until(func(): return o.special.npc_progress>0,4),"工友真的操作了该厂专线实物")
		check(await until(func(): return o.npc_phase=="核对封签",15),"完成专线后工友走到封签工位")
		check(o.npc_product.visible,"订单包装实物在工位上变款")
		check(await until(func(): return o.row().done[0]==2,12),"工友送验收架且真正完成订单")
		check(c.boxes==3 and c.order_reserved==0 and o.row().player[0]==1,"NPC 完工生成一箱，不给玩家虚假工资")
		# 下班应释放未交的同事订单，旧存档不需要新字段。
		check(Book.valid(p.life.data.trade.factory_orders),"订单账可存档，计数有界")
		o.reset()
		for w in c.crew: w.chat = 0.0
	# 特殊情况仍用真实工厂、真实操作点：过期优先级、同事与玩家各自保留额度、阻挡与跨日还货。
	ui.day_night.hour = 15.0
	for w in c.crew: w.chat = 999.0
	var rr: Dictionary = o.row()
	rr.done = [0,2]
	rr.ontime = [0,2]
	rr.player = [0,0]
	c.passed = 5
	c.boxes = 2
	milk_fixture(5,2)
	c.order_reserved = 0
	await put(Vector3(-5,F,-29.0))
	check(await until(func(): return o.npc>=0,9),"急单过期后工友仍接正常订单")
	check(o.npc==1 and o.pending(1)==0,"过期急单让位常单，最后一个名额锁给工友")
	post.row(true).on = true
	post.locker()
	post._next = 0
	if post.piece: post._put_down()
	await near(o.tickets[1])
	check(await use(o.tickets[1]),"玩家尝试抢同事最后一个名额")
	check(o.chosen<0 and c.order_reserved==1,"满额不能重复预留")
	await near(o.tickets[0])
	check(await use(o.tickets[0]),"可接迟到急单补做，不影响同事")
	check(o.chosen==0 and c.order_reserved==2 and c.passed==3,"玩家和工友可同时各有独立实物")
	check(await do_special(),"迟到订单也要实际完成专线")
	var right: int = o.variant(0)
	await near(o.tags[right])
	check(await use(o.tags[right]),"迟到急单仍需正确款式")
	await near(o.seal_spot)
	check(await use(o.seal_spot),"迟到急单正确封签")
	unit.power(false)
	await frames(12)
	check(o.sealed and unit.tool.thing==o.held and c.order_reserved==2,"停机时玩家和同事均保留未完成订单")
	unit.power(true)
	await near(o.output_spot)
	check(await use(o.output_spot),"恢复后完成迟到订单")
	check(o.row().done[0]==1 and o.row().ontime[0]==0 and o.row().player[0]==1,"迟到成功仍入库存但不计准时")
	post._next = 0
	await put(Vector3(-9.55,F,-28.20))
	check(await until(func(): return o.npc_wait,14),"真实玩家挡住工作岛通道，工友主动停等")
	var stop_at: Vector3 = o.actor.position
	await frames(20)
	check(o.actor.position.distance_to(stop_at)<.01,"挡路时不会挤开玩家")
	await put(Vector3(-5,F,-29.0))
	check(await until(func(): return o.row().done[1]==3,15),"让路后同事继续完成普通订单")
	post._next = 0
	await near(o.tickets[0])
	check(await use(o.tickets[0]),"再次接单准备跨日")
	var old_pass: int = c.passed
	ui.day_night.date += 1
	await frames(6)
	check(o.chosen<0 and c.order_reserved==0 and c.passed==old_pass+1,"跨日归还未完订单实物")
	check(o.row().done==[0,0],"新的一天重新生成订单计划")
	post.reset()
	for w in c.crew: w.chat = 0.0
	# 无人工补充库存的自然班组生产：让真实备料、加工、质检和装箱推进。
	unit.orders.reset()
	c.setup()
	for i in unit.workers.size(): unit.workers[i][0].position = unit.workers[i][1]
	c.raw = 3
	c.wip = 0
	c.passed = 0
	c.boxes = 0
	milk_fixture(0,0)
	c.reserved = 0
	c.npc_box = 0
	c.order_reserved = 0
	unit.stack = 0
	ui.day_night.hour = 10.5
	unit.power(true)
	await put(Vector3(-5,F,-29.0))
	check(await until(func(): return o.row().done[0]>0,150),"从零库存开始原班组真实供料，订单 NPC 自主完成急单")
	var saved_orders: Dictionary = o.row().duplicate(true)
	post.reset()
	unit._fold()
	unit.finish_now()
	await frames(4)
	check(unit.ready_ and unit.orders.special.buttons.size()==4 and unit.orders.special.meshes.size()==9,"车间收搭后新专线实体不保留失效引用")
	check(o.row()==saved_orders,"车间收搭保留已完成订单")
	check(Ledger.valid(p.life.data.trade),"整体行业账兼容")
	var legacy: Dictionary = p.life.data.trade.duplicate(true)
	legacy.erase("factory_orders")
	check(Ledger.valid(legacy),"旧存档没有定制订单也兼容")
	var bad := Book.fresh(1)
	bad.done[0] = 3
	check(not Book.valid({"C1":bad}),"拒绝超出订单数量的记录")
	var valid: Dictionary = p.life.data.trade.factory_orders.duplicate(true)
	p.life.restore({"life":p.life.data.duplicate(true)})
	await frames(3)
	check(p.life.data.trade.factory_orders==valid,"读取存档保留九厂完工记录")
	print("制造订单失败数 ",failed)
	quit(0 if failed==0 else 1)
