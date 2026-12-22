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

func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		quit(2)
		return
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	var ui := current_scene.get_node("界面")
	var p: Player = ui.player
	var travel: Travel = ui.travel
	var s := travel.city.get_node("新华商业街")
	ui.day_night.running = false
	ui.day_night.date = DayNight.day_of(2026,12,22) # 周二，全部营业
	ui.day_night.hour = 12
	for i in 40: await physics_frame
	travel.arrange(true)
	p.global_position = travel.city.get_node("进城的地方").global_position
	for i in 5: await physics_frame
	check(s.rooms.size()==12,"12 店")
	for room: Node3D in s.rooms.values():
		p.global_position = room.to_global(Vector3(0,0.1,6))
		p.look_to(room.global_rotation.y,0)
		p.velocity = Vector3.ZERO
		await physics_frame
		# 抬高 5 厘米再试，只查墙和家具；人偶尔微陷进铺装时脚下地面不算阻挡。
		check(not p.test_move(p.global_transform.translated(Vector3.UP*0.05),room.global_basis*Vector3(0,0,-4)),"门口受阻 "+room.name)
		for desk in room.get_children():
			if not desk.has_method("use"): continue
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
	check(p.target != null and p.target.name == "饮料","准星选购饮料")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	key.pressed = true
	p._unhandled_input(key)
	check(d.water==4 and d.cash==57,"E 键购物")
	d.water = 3
	d.cash = 0
	s.transact("零食")
	check(d.food==2 and d.cash==0,"余额不足不发货")
	d.cash = 1000
	s.transact("存钱")
	s.transact("取钱")
	check(d.cash==1000 and d.bank==0,"存取")
	s.transact("推车")
	s.transact("选便当")
	s.transact("选矿泉水")
	check(d.food==2 and d.cash==1000,"未结账")
	s.transact("结账")
	check(d.food==3 and d.water==4 and d.cash==988,"结账")
	s.transact("结账")
	check(d.cash==988,"防止重复扣款")
	d.needs[3] = 20.0
	s.transact("点菜")
	s.transact("用餐")
	check(d.needs[3]>40 and not d.meal,"吃饭")
	d.needs[0] = 40.0
	s.transact("买药")
	s.transact("服药")
	check(d.needs[0]==70 and d.medicine==0,"药品")
	check(s.transact("医院导航").contains("附属医院") and d.needs[0]==70,"药房指路，不代替诊疗")
	check(s.cars.size()>0,"车辆")
	var car: DriveVehicle = s.cars[0]
	d.car = car.model
	var state := p.life.vehicle(d.car)
	state.fuel = 15.0
	state.condition = 80.0
	for action in ["加油","修车","喷漆","改装"]: s.transact(action)
	check(state.fuel==100 and state.condition==100 and state.blue and state.tuned,"车辆服务")
	s.transact("开房")
	s.transact("淋浴")
	s.transact("睡觉")
	check(not d.room and d.needs[3]>80,"住宿")
	s.transact("买房")
	s.transact("装修")
	s.transact("存钱")
	s.transact("买票")
	check(Saves.save_game(current_scene,ui.dream,travel),"保存")
	var saved := d.duplicate(true)
	p.life.restore({})
	Saves.restore(current_scene,ui.dream,travel)
	check(p.life.data==saved and s.decor.visible,"读档")
	s.transact("候车")
	s.transact("乘车")
	check(p.global_position.distance_to(s.east.global_position)<6 and p.life.data.ticket==0,"到东站")
	s.transact("返程")
	check(p.global_position.distance_to(s.rooms["火车站"].global_position)<7,"返程")
	ui.day_night.hour = 22
	check(s.transact("上楼").contains("打烊") and not p.locked,"闭店不能上楼")
	ui.day_night.hour = 15
	for action in ["上楼","下楼"]:
		if action=="下楼": ui.day_night.hour = 22
		s.transact(action)
		for i in 225: await physics_frame
		var pos: Vector3 = s.rooms["商场"].to_local(p.global_position)
		check(not p.locked and absf(pos.y-(3.6 if action=="上楼" else 0.05))<0.2,"扶梯 "+str(pos))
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
