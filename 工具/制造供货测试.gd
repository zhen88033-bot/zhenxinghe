extends SceneTree
## 真实工厂入仓与供货；DREAM_TEST=1，隔离存档；使用正式主场景。
const Supply := preload("res://脚本/供货链账.gd")
const Hall := preload("res://脚本/厂房内景.gd")
const Crew := preload("res://脚本/制造班组.gd")
var failed := 0
var passed := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool,msg: String) -> void:
	print("通过 " if ok else "没过 ",msg)
	if ok: passed += 1
	else: failed += 1
func frames(n: int) -> void:
	for i in n: await physics_frame
func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui = current_scene.get_node("界面")
	var p: Player = ui.player
	var travel: Travel = ui.travel
	ui.day_night.running = false
	ui.day_night.date = DayNight.day_of(2026,9,14)
	ui.day_night.hour = 10.5
	travel.arrange(true)
	p.life.data.enabled = false
	var now: int = ui.day_night.date*24+10
	var legs := {"c1":"milk_out","c2":"food_out","c3":"clothes_shop","c4":"furniture_decor","c5":"blocks_build","c7":"books_out","c9":"display_out"}
	var only := OS.get_cmdline_user_args()
	for site in Crew.RECIPES:
		if not only.is_empty() and site not in only: continue
		var unit = travel.city.units.filter(func(u): return u.name==Supply.SITES[site])[0]
		p.velocity = Vector3.ZERO
		p.global_position = unit.to_global(Vector3(-2,Hall.F,-23))
		unit.finish_now()
		await frames(6)
		unit.post.reset()
		unit.orders.reset()
		unit.orders.chat = 999.0
		var c: Crew = unit.crew
		c.setup()
		for w in c.crew: w.chat = 999.0
		c.raw = 16
		c.wip = 0
		c.passed = 0
		c.boxes = 0
		c.reserved = 0
		c.order_reserved = 0
		unit.stack = 0
		unit.bays = [false,false,false]
		var r: Array = Crew.RECIPES[site]
		# 开局旧账会向水泥厂转入石料，先通过账本消耗，建立缺料测试的空仓条件。
		if site=="c5":
			var opening := Supply.available(p.life,site,r[0])
			if opening>0:
				check(Supply.consume(p.life,site,r[0],opening,"test-opening-stone",now),"水泥厂期初石料按账扣除")
			check(Supply.available(p.life,site,r[0])==0,"缺料测试开始前石料仓为空")
		if site=="c1" and unit._farm_supply:
			var farm_api: Variant = preload("res://脚本/农场账.gd")
			check(Supply.deposit(p.life,"farm_milk","milk_raw",24,"npc-milk-source",now-4),"NPC接奶测试已真实出场的原料")
			var milk_id := Supply.reserve(p.life,"milk_raw",24,"npc-milk-truck",now-4)
			check(Supply.loaded(p.life,milk_id) and Supply.depart(p.life,milk_id,now-4,now-3) and Supply.arrive(p.life,milk_id,"c1",now-3,true),"NPC测试奶车实际到站未签收")
			var run := [float(now-3),24.0,0,milk_id]
			farm_api.book(p.life).milk.runs.append(run)
			await frames(180)
			check(unit._milk_receiver.visible and unit._milk_tanker.visible and Supply.available(p.life,"c1","milk_raw")==0,"可见场景已超自动签收时间仍必须工友实际接管")
			unit._cancel_milk_receiver()
			check(Supply.available(p.life,"c1","milk_raw")==0,"工友取消未完成接管，不入真实原料账")
			for tick in 60*30:
				await physics_frame
				if Supply.available(p.life,"c1","milk_raw")>0: break
			check(Supply.available(p.life,"c1","milk_raw")==24 and unit._milk_run.is_empty(),"工友完成可见接灌拔挂才入账24公斤")
			check(not farm_api.milk_taken(p.life,run,float(now)) and Supply.available(p.life,"c1","milk_raw")==24,"NPC接过同一奶车再次领货拒绝")
			check(Supply.consume(p.life,"c1","milk_raw",24,"test-clear-npc-fixture",now),"清理接奶测试夹具")
		var used_before: int = Supply.totals(p.life,site,r[0]).used if r[0]!="" else 0
		if r[0]!="":
			c._commit("加工",unit)
			c._commit("质检",unit)
			c._commit("装箱",unit)
			check(c.boxes==(0 if site=="c1" else 1) and c.commercial.boxes==0,"%s 缺真实来料，不计实货；乳品厂停产"%site)
			c.boxes = 0
			check(Supply.deposit(p.life,site,r[0],r[1]*9,"test-raw:"+site,now),"%s 已签收入厂原料夹具"%site)
		c.raw = 16
		c._commit("加工",unit)
		c._commit("复核",unit)
		check(c.commercial.wip==0 and c.commercial.boxes==0,"%s 复核拒收，不出合格货"%site)
		if r[0]!="": check(Supply.available(p.life,site,r[0])==r[1]*8,"%s 不合格件耗用原料"%site)
		for i in 8:
			c._commit("加工",unit)
			c._commit("质检",unit)
		check(c.commercial.passed==8,"%s 实际加工质检放行8件"%site)
		check(c.reserve_order() and c.commercial.order==1,"%s 定制订单实际预留"%site)
		c.release_order()
		check(c.commercial.passed==8 and c.commercial.order==0,"%s 取消订单原货退回"%site)
		for i in 8: c._commit("装箱",unit)
		check(c.commercial.boxes==8 and Supply.available(p.life,site,r[2])==0,"%s 实际装箱但未入库还不可发运"%site)
		check(c.reserve(2)==2 and c.commercial.reserved==2,"%s 玩家实体交接预留2箱"%site)
		c.release(2)
		check(c.commercial.boxes==8,"%s 玩家未交货取消不产新货"%site)
		c.reserve(2)
		for i in 2:
			c.handed()
			unit.stack += 1
		check(c.commercial.stack==2,"%s 玩家交接进入待入库实货"%site)
		for i in 6:
			var actor: Dictionary = c.crew[3]
			c._begin(actor,3,"入库")
			c._commit("入库",unit)
			actor.phase = 0
			actor.mode = ""
		check(unit.stack==8 and c.commercial.stack==8,"%s NPC实体搬运工序码满栈板"%site)
		if site=="c2":
			var moved := false
			for tick in 60*20:
				await physics_frame
				if unit.pallet.position.distance_to(Hall.PALLET)>0.5: moved = true
				if unit.bays[0]: break
			check(moved and unit.bays[0],"c2 NPC叉车沿实际通道移动完整栈板至黄框")
		else:
			check(unit.store(0),"%s 满板实际进入黄框库位"%site)
		check(c.commercial.stack==0 and Supply.available(p.life,site,r[2])==8,"%s 真实成品入统一账8件"%site)
		check(not unit.store(0) and Supply.available(p.life,site,r[2])==8,"%s 重复入仓拒绝"%site)
		if r[0]!="": check(Supply.available(p.life,site,r[0])==0 and Supply.totals(p.life,site,r[0]).used-used_before==r[1]*9,"%s 原料投入总量守恒"%site)
		var id := Supply.reserve(p.life,legs[site],8,"test-reserve:"+site,now)
		check(id>0 and c.waiting()==8 and Supply.available(p.life,site,r[2])==0,"%s 未发车预留仍占仓容"%site)
		check(Supply.cancel(p.life,id,now) and Supply.available(p.life,site,r[2])==8,"%s 未发货取消恢复原站实货"%site)
		id = Supply.reserve(p.life,legs[site],8,"test-dispatch:"+site,now)
		check(Supply.loaded(p.life,id) and Supply.depart(p.life,id,now,now+1),"%s 真实栈板商品可装运对应实际腿"%site)
		unit._release_supply_bays()
		check(not unit.bays[0] and c.waiting()==0,"%s 发运后释放实体库位"%site)
		check(Supply.available(p.life,site,r[2])==0,"%s 发运后源库存不重复"%site)
		# 满仓拒绝，保留尚未入库的实货。
		check(Supply.deposit(p.life,site,r[2],24,"test-full:"+site,now),"%s 满仓测试夹具"%site)
		c.commercial.stack = 1
		unit.stack = unit.FULL
		check(not unit.store(1) and c.commercial.stack==1 and unit.stack==8,"%s 满仓不虚扣/不擦栈板"%site)
		c.commercial.stack=0
		unit.stack=0
		await frames(2)
	if only.is_empty():
		# 正常时间推进时，玩家在丁香厂，水岸厂已收搭的同一班组由真实世界帧驱动。
		var milk = travel.city.units.filter(func(u): return u.name==Supply.SITES.c1)[0]
		check(not milk.ready_,"远处乳品车间已收搭，不加载渲染模型")
		check(Supply.consume(p.life,"c1","milk_box",24,"test-clear-fixture",now),"清理前述满仓夹具")
		check(Supply.deposit(p.life,"c1","milk_raw",120,"test-offscreen-raw",now),"签收离屏真实来料夹具")
		ui.day_night.running = true
		await frames(900)
		check(milk.crew.background and milk.crew._pending()>0 and not milk.ready_,"远处乳品班组由真实世界帧启动生产，而非玩家逐厂访问")
		ui.day_night.running = false
		var pending: int = milk.crew._pending()
		await frames(180)
		check(milk.crew._pending()==pending,"冻结时间后远处乳品停止后台工序")
	check(Supply.valid(Supply.data(p.life)),"统一供货账格式有效")
	print("制造供货专项：",passed,"项通过，",failed,"项失败")
	quit(0 if failed==0 else 1)
