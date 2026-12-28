extends SceneTree
const Saves := preload("res://脚本/存档.gd")
var failures := 0

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error(what)

func aim(p: Player,room: Node3D,node: Node3D,at: Vector3) -> void:
	p.global_position = room.to_global(at)
	p.velocity = Vector3.ZERO
	for i in 3: await physics_frame
	var offset := Vector3.UP*.58 if node.name=="店员" else Vector3.ZERO
	var v := (node.global_position+offset-p.eye()).normalized()
	p.look_to(atan2(-v.x,-v.z),asin(v.y))
	for i in 3: await physics_frame
	check(p.target==node,"准星未命中 %s 实际%s"%[node.name,p.target])
	if p.target==node:
		var key := InputEventKey.new()
		key.physical_keycode = KEY_E
		key.pressed = true
		p._unhandled_input(key)

func press(p: Player,yaw: float,n: int) -> void:
	p.look_to(yaw,0)
	p.touch_keys[KEY_W] = 1.0
	for i in n: await physics_frame
	p.touch_keys.clear()

func spot_near(m: Node3D,at: Vector3) -> Node3D:
	var best: Node3D
	for q in m.get_children():
		if "act" in q and (not best or q.position.distance_to(at)<best.position.distance_to(at)): best = q
	return best

## 星华商场：扶梯自己把人送上去、送下来；拿货付钱；端餐坐下吃；全程不锁人
func emporium(s: Node3D,p: Player) -> void:
	var room: Node3D = s.rooms["商场"]
	var m: Node3D = s.mall
	var d := p.life.data
	var yaw := room.global_rotation.y
	var here := func() -> Vector3: return room.to_local(p.global_position)
	d.cash = 200
	d.food = 0
	for i in 2:   # 0 上行，1 下行
		p.global_position = room.to_global(Vector3(m.LANES[i],0.08 if i==0 else m.RISE+0.08,m.FOOT+0.8 if i==0 else m.FOOT-m.RUN-0.8))
		p.velocity = Vector3.ZERO
		for k in 5: await physics_frame
		await press(p,yaw+(0.0 if i==0 else PI),24)
		var from: Vector3 = here.call()
		var free := true
		for k in 900:
			await physics_frame
			free = free and not p.locked
			if absf(here.call().y-(m.RISE if i==0 else 0.03))<0.08 and k>200: break
		var to: Vector3 = here.call()
		check(free and absf(to.y-(m.RISE if i==0 else 0.03))<0.12 and absf(to.z-from.z)>4,"站着不动，扶梯送到头 %d %s→%s" % [i,from,to])
		await press(p,yaw+(0.0 if i==0 else PI),25)
		to = here.call()
		check(p.is_on_floor() and (to.z<m.FOOT-m.RUN-0.3 if i==0 else to.z>m.FOOT+0.3),"走下扶梯 %d %s" % [i,to])
	# 自选、付钱
	var stock: int = d.shops.stores.m01.stock["购物"]
	var shelf := spot_near(m,Vector3(-4.95,1.45,0.3))
	shelf.name = "货架"
	await aim(p,room,shelf,Vector3(-3.7,0.08,0.3))
	check(m.bag==1 and d.cash==200 and m.hand.visible,"拿一件在手里，还没付钱")
	for k in 4: shelf.use()
	check(m.bag==3,"最多抱三件")
	var till := spot_near(m,Vector3(-2.45,0.85,-3.35))
	till.name = "柜台"
	await aim(p,room,till,Vector3(-2.45,0.08,-1.9))
	check(m.bag==0 and d.cash==200-3*s.PRICE["购物"] and d.food==3 and d.shops.stores.m01.stock["购物"]==stock-3,"付三件的钱")
	shelf.use()
	p.global_position = room.to_global(Vector3(0,0.1,7))
	for k in 4: await process_frame
	check(m.bag==0 and d.cash==200-3*s.PRICE["购物"],"没付钱就出门，货放回去")
	# 地下街的柜台没有座，当场吃完
	d.needs[1] = 20.0
	d.cash += s.PRICE["美食街"]
	s.transact("美食街")
	check(d.needs[1]>=80 and m.tray==0,"地下街柜台当场吃")
	s.clock.hour = 15
	# 端餐、坐下、一口口吃
	var cash: int = d.cash
	d.needs[1] = 20.0
	var stall := spot_near(m,Vector3(-2.6,m.RISE+0.75,-3.35))
	stall.name = "档口"
	await aim(p,room,stall,Vector3(-2.6,m.RISE+0.08,-1.9))
	check(m.tray==m.BITES and d.cash==cash-s.PRICE["美食街"] and d.needs[1]<25,"餐在手里，还没吃")
	var chair := spot_near(m,Vector3(-1.0,m.RISE+0.5,3.32))
	chair.name = "椅子"
	await aim(p,room,chair,Vector3(0.6,m.RISE+0.08,3.4))
	check(p.shop_seated and not p.locked,"坐下")
	for k in 20: await physics_frame
	check(p.target==m.bite,"坐着看得见饭")
	for k in 2: chair.use()
	check(m.tray==2 and d.needs[1]>50,"吃了两口")
	await press(p,yaw+PI/2,30)
	check(not p.shop_seated and m.tray==2,"吃一半端着走")
	chair.use()
	for k in 2: chair.use()
	check(m.tray==0 and d.needs[1]>80,"接着吃完")
	await press(p,yaw,20)
	check(not p.shop_seated,"起身")

func wait_until(done: Callable,what: String) -> void:
	for i in 600:
		if done.call(): return
		await physics_frame
	check(false,what)

func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		quit(2)
		return
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	var ui := current_scene.get_node("界面")
	var p: Player = ui.player
	var travel: Travel = ui.travel
	var s := travel.city.get_node("星华商业街")
	ui.day_night.running = false
	ui.day_night.date = DayNight.day_of(2026,12,22) # 周二，全部营业
	ui.day_night.hour = 12
	for i in 40: await physics_frame
	travel.arrange(true)
	p.global_position = travel.city.get_node("进城的地方").global_position
	for i in 5: await physics_frame
	check(s.rooms.size()==12,"12 店")
	check(s.sites.entries.size()==9,"六间沿街底商和三间商场铺位")
	for title in s.sites.entries:
		var front: Vector3 = s.to_global(s.sites.entries[title])
		var venue: Node3D = s.rooms[title]
		travel.city.follow(front)
		p.global_position=front+Vector3.UP*.06
		p.velocity=Vector3.ZERO
		for i in 4: await physics_frame
		check(s.daily.atlas.places[title].distance_to(s.daily.atlas.flat(front+travel.origin()))<.1,"地图入口 "+title)
		var path := venue.to_global(Vector3(0,0,3))-front
		check(not p.test_move(p.global_transform.translated(Vector3.UP*.1),path),"人行道至店内被挡 "+title)
		p.look_to(venue.global_rotation.y,0)
		p.touch_keys[KEY_W]=1.0
		for step in 330:
			await physics_frame
			if venue.to_local(p.global_position).z<4.1: break
		p.touch_keys.clear()
		check(venue.to_local(p.global_position).z<4.1,"从街上步行穿过入口 "+title)
		var indoor := travel.city.to_local(venue.global_position)
		check(travel.city.outside(indoor).is_equal_approx(indoor),"读档仍在店内 "+title)
	for room: Node3D in s.rooms.values():
		p.global_position = room.to_global(Vector3(0,0.1,6))
		p.look_to(room.global_rotation.y,0)
		p.velocity = Vector3.ZERO
		await physics_frame
		# 抬高 5 厘米再试，只查墙和家具；人偶尔微陷进铺装时脚下地面不算阻挡。
		check(not p.test_move(p.global_transform.translated(Vector3.UP*0.05),room.global_basis*Vector3(0,0,-4)),"门口受阻 "+room.name)
		for desk in room.get_children():
			if not "service" in desk: continue
			var start: Vector3 = desk.to_global(Vector3(0,1.7,1.8))
			var ray := PhysicsRayQueryParameters3D.create(start,desk.to_global(Vector3(0,1.7,-0.6)),1,[p.get_rid()])
			check(p.get_world_3d().direct_space_state.intersect_ray(ray).get("collider")==desk,"柜台遮挡 "+desk.name)
			check(not desk.prompt().is_empty(),"交互提示")
	var d := p.life.data
	var shop: Node3D = s.rooms["便利店"]
	if OS.has_environment("STREET_CAPTURE"):
		ui.day_night.hour = 12
		for place in ["广场","便利店"]:
			var at := Vector3(16,0.1,9) if place=="广场" else Vector3(0,0.1,3.8)
			p.global_position = shop.to_global(at)
			p.look_to(shop.global_rotation.y+(1.05 if place=="广场" else 0.0),0)
			for i in 8: await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.godot/"+place+".png")
	p.global_position = shop.to_global(Vector3(0,0.08,6))
	p.look_to(shop.global_rotation.y,0)
	p.touch_keys[KEY_W] = 1.0
	for i in 184: await physics_frame
	p.touch_keys.clear()
	for i in 12: await physics_frame
	check(shop.to_local(p.global_position).z < -1,"步行进店")
	var q = s.shopping
	var r: Dictionary = d.shops.stores.x01
	var old := r.duplicate(true)
	var drinks: Array = q.slots["饮料"]
	var shelf := shop.get_node("饮料")
	await aim(p,shop,shelf,Vector3(3.45,.08,.34))
	check(q.picked.size()==1 and drinks.filter(func(x):return x.visible).size()==old.stock["饮料"]-1,"拿一瓶货架减一")
	shelf.use()
	check(q.picked.size()==2 and r==old and d.cash==60 and d.water==3,"未付不入账")
	await aim(p,shop,shop.get_node("退饮料"),Vector3(3.45,.08,.34))
	check(q.picked.size()==1,"放回一件")
	var desk := shop.get_node("收银")
	await aim(p,shop,desk,Vector3(0,.08,-1.1))
	await wait_until(func():return q.queue=="扫码","黄线排队")
	p.global_position=shop.to_global(Vector3(0,.08,1.5))
	for i in 4: await physics_frame
	check(q.queue=="" and q.picked.size()==1 and r==old,"离开收银台停止扫码并拿回商品")
	await aim(p,shop,desk,Vector3(0,.08,-1.1))
	await wait_until(func():return q.queue=="付款","逐件扫码")
	q.staff.x01.node.hide()
	desk.use()
	check(d.cash==60 and r==old,"店员离岗不能结账")
	q.staff.x01.node.show()
	desk.use()
	check(d.water==4 and d.cash==57 and r.stock["饮料"]==old.stock["饮料"]-1 and r.cash==old.cash+3 and r.sales==old.sales+3,"付款后四处一致")
	d.water=3
	d.cash=6
	old=r.duplicate(true)
	await aim(p,shop,shop.get_node("零食"),Vector3(-3.45,.08,.34))
	shop.get_node("零食").use()
	await aim(p,shop,desk,Vector3(0,.08,-1.1))
	await wait_until(func():return q.queue=="付款","两件扫码")
	desk.use()
	check(r==old and d.cash==6 and d.food==2,"钱不够整单不动")
	shop.get_node("退货").use()
	desk.use()
	await wait_until(func():return q.queue=="付款","退货重新扫码")
	desk.use()
	check(d.cash==0 and d.food==3 and r.cash==old.cash+6,"退一件再付")
	d.food=2
	await aim(p,shop,shelf,Vector3(3.45,.08,.34))
	p.global_position=shop.to_global(Vector3(0,.08,5.7))
	for i in 4: await physics_frame
	check(q.warned and q.picked.size()==1,"门口提醒")
	p.global_position=shop.to_global(Vector3(0,.08,8.3))
	for i in 4: await physics_frame
	check(q.picked.is_empty() and r.get("incident",false) and r.score<old.score and d.water==3,"硬走记账且不发货")
	d.cash = 1000
	s.transact("存钱")
	s.transact("取钱")
	check(d.cash==1000 and d.bank==0,"存取")
	var market: Node3D=s.rooms["超市"]
	await aim(p,market,market.get_node("推车"),Vector3(-3.5,.08,3.9))
	await aim(p,market,market.get_node("选便当"),Vector3(-3.45,.08,.38))
	await aim(p,market,market.get_node("选矿泉水"),Vector3(3.45,.08,.38))
	check(d.food==2 and d.cash==1000,"未结账")
	await aim(p,market,market.get_node("收银"),Vector3(0,.08,-1.1))
	await wait_until(func():return q.queue=="付款","超市扫码")
	market.get_node("收银").use()
	check(d.food==3 and d.water==4 and d.cash==988,"整车结账")
	market.get_node("收银").use()
	check(d.cash==988,"防止重复扣款")
	var diner: Node3D=s.rooms["饭店"]
	var table: Node3D=q.tables["餐桌1"]
	d.needs[3]=20.0
	await aim(p,diner,table,Vector3(1.08,.08,1.43))
	await wait_until(func():return q.meal=="点餐","服务员到桌")
	table.use()
	p.global_position=diner.to_global(Vector3(0,.08,3))
	for i in 4: await physics_frame
	check(not p.shop_seated and q.meal=="" and d.cash==988 and p.life.held.is_empty(),"离席取消")
	await aim(p,diner,table,Vector3(1.08,.08,1.43))
	await wait_until(func():return q.meal=="点餐","重新落座")
	table.use()
	await wait_until(func():return q.meal=="上桌","后厨出菜")
	check(q.plates["餐桌1"].visible and d.cash==988,"上菜未扣钱")
	table.use()
	check(d.needs[3]>40 and d.cash==988 and d.shops.stores.x03.get("due",false),"餐后待付款")
	table.use()
	check(d.cash==972 and not d.shops.stores.x03.get("due",false),"餐后付账")
	d.needs[0] = 40.0
	var pharmacy: Node3D=s.rooms["便民药房"]
	await aim(p,pharmacy,q.staff.x04.node,Vector3(.55,.08,-1.45))
	await wait_until(func():return p.life.held.has("买药"),"取药")
	await aim(p,pharmacy,pharmacy.get_node("收银"),Vector3(0,.08,-1.1))
	await wait_until(func():return q.queue=="付款","药品扫码")
	pharmacy.get_node("收银").use()
	s.transact("服药")
	check(d.needs[0]==70 and d.medicine==0,"药品")
	check(s.transact("医院导航").contains("附属医院") and d.needs[0]==70,"药房指路，不代替诊疗")
	var pc: Node3D = q.tables["机位-1"]
	await aim(p,s.rooms["网吧"],pc,Vector3(-1.06,.08,1.43))
	var balance: int = d.cash
	check(p.shop_seated,"在机位坐下")
	pc.use()
	check(d.cash==balance-3,"机位上网")
	check(p.locked and q.computer.camera.current and q.computer.deadline-q.computer.minute==30,"上网按游戏时钟计费")
	ui.day_night.advance_time(.51)
	for i in 3: await process_frame
	check(not p.locked and not p.shop_seated and q.computer==null and p.cam.current,"到时自动下机")
	q.sit("机位1")
	s.transact("游戏")
	check(q.computer.app=="点灯" and d.cash==balance-9,"游戏机位扣六元并开局")
	q.computer.close()
	check(not p.locked and q.seat=="","可以提前下机")
	var former: String = q.staff.x01.title
	ui.day_night.hour=14
	for i in 4: await physics_frame
	check(q.staff.x01.title!=former,"便利店换班")
	ui.day_night.hour=12
	for i in 4: await physics_frame
	check(s.cars.size()>0,"车辆")
	# 实际城市私家车（原先夹具只改远处车队账；新玩法要求车真的停到站）。
	var car:DriveVehicle
	for candidate in get_nodes_in_group("自驾车"):
		if candidate is DriveVehicle and candidate.model=="私家车":car=candidate;break
	check(is_instance_valid(car),"真实城市私家车")
	if not car:car=s.cars[0]
	var owned:Dictionary=d.city
	owned.car=true
	car.show()
	car.collision_layer=3
	d.car=car.model
	var state:=p.life.vehicle(d.car)
	state.fuel=15.0;car.fuel=15.0
	state.condition=80.0;car.condition=80.0
	car.global_position=s.rooms["加油站"].to_global(Vector3(-6,0,16.7))
	await aim(p,s.rooms["加油站"],s.rooms["加油站"].get_node("加油"),Vector3(-7.1,.08,12.86))
	p.touch_keys[KEY_E]=1.0
	s.vehicle_service._process(3.0)
	p.touch_keys.clear()
	car.global_position=s.rooms["汽修店"].to_global(Vector3(0,0,8.7))
	for action in ["修车","喷漆","改装"]:
		var station:Node3D=s.rooms["汽修店"].get_node(action)
		await aim(p,s.rooms["汽修店"],station,Vector3(station.position.x,.12,-.31))
		p.touch_keys[KEY_E]=1.0
		s.vehicle_service._process(4.0)
		p.touch_keys.clear()
	check(state.fuel==100 and state.condition==100 and state.blue and state.tuned and car.fuel==100 and car.condition==100,"实体车辆服务")
	s.transact("开房")
	s.transact("淋浴")
	s.transact("睡觉")
	check(not d.room and d.needs[3]>80,"住宿")
	s.transact("买房")
	s.transact("装修")
	s.transact("存钱")
	s.transact("买票")
	# 睡觉跳过八小时，存档前让大宗货账和读档时一样同步到当前时刻。
	preload("res://脚本/大宗货.gd").now(p.life,ui.day_night)
	check(Saves.save_game(current_scene,ui.dream,travel),"保存")
	var saved := d.duplicate(true)
	p.life.restore({})
	Saves.restore(current_scene,ui.dream,travel)
	check(p.life.data==saved and s.decor.visible and p.life.data.shops.stores.x01.get("incident",false),"读档与未付款记录")
	var railway_at := travel.city.to_local(p.global_position)
	var railway_cash: int = p.life.data.cash
	for action in ["候车","乘车","返程"]:
		check(s.transact(action).contains("导航") and ui.atlas.target.is_finite(),"旧铁路代办点引路 "+action)
	check(travel.city.to_local(p.global_position).distance_to(railway_at)<.05 and railway_cash==p.life.data.cash and not p.locked,"铁路代办点不传送、不收费、不锁玩家")
	ui.day_night.hour = 22
	check(s.transact("美食街").contains("打烊") and s.transact("购物").contains("打烊"),"商场闭店不卖东西")
	ui.day_night.hour = 15
	for i in 3: await physics_frame
	await emporium(s,p)
	p.global_position = shop.to_global(Vector3(0,0.1,3))
	p.look_to(shop.global_rotation.y,0)
	p.velocity = Vector3.ZERO
	ui.day_night.hour = 23
	for i in 4: await physics_frame
	var cash: int = p.life.data.cash
	check(s.transact("零食").contains("打烊") and p.life.data.cash==cash,"打烊停止结账")
	check(not s.fronts.x01.lights.visible and not s.fronts.x01.door.visible,"店内留出口")
	p.touch_keys[KEY_S] = 1.0
	for i in 82: await physics_frame
	p.touch_keys.clear()
	for i in 4: await physics_frame
	check(shop.to_local(p.global_position).z>5.55 and s.fronts.x01.door.visible,"走出后落闸")
	p.global_position = shop.to_global(Vector3(0,0.12,6))
	await physics_frame
	check(p.test_move(p.global_transform,shop.global_basis*Vector3(0,0,-3)),"闸门碰撞")
	p.life.data.enabled = false
	var last: int = p.life.data.shops.last
	ui.day_night.advance_time(9)
	for i in 3: await physics_frame
	check(p.life.data.shops.last>last and s.fronts.x01.lights.visible,"关闭生存后照常开店")
	travel.arrange(false)
	unload_current_scene()
	await create_timer(0.5).timeout
	print("商业街测试失败数 ",failures)
	quit(int(failures>0))
