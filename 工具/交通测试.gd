extends SceneTree
const Saves := preload("res://脚本/存档.gd")
var failed := false

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool, words: String) -> void:
	print(words," ",ok)
	if not ok:
		failed = true
		push_error(words)

func run() -> void:
	if not OS.get_user_data_dir().replace("\\", "/").contains("/.godot/test/"):
		quit(2)
		return
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var hud = current_scene.get_node("界面")
	var t = hud.transport
	var world: Travel = hud.travel
	var p := world.player
	world.arrange(true)
	p.global_position = world.city.get_node("进城的地方").position
	for i in 10: await physics_frame
	check(t.fleet.lines.size()>400 and t.fleet.names.size()>2500,"真实公交线网")
	check(hud.metro.second.size()==43,"地铁双出口")
	t.open()
	check(paused and t.visible,"出行面板")
	# 公交要自己走到站台坐，全过程在 公交测试.gd 里；这里只看面板每一页都打得开
	t.ways()
	t.finder()
	t.route_page(0)
	check(not t.near_stops(3).is_empty(),"附近的公交站")
	t.taxis()
	for title in t.HUBS:
		p.global_position = world.city.get_node("进城的地方").position
		t.start("出租车",title,[[title,t.HUBS[title]]])
		check(t.riding,"打车 "+title)
		t.skip()
		t._process(0.1)
		t.open()
	# 铁路/航空如今在实体站内购票与登车；旧出行入口仅导航，不能直接锁人、扣费或传送。
	# 实际双站列车和航班流程分别由各自完整场景专项验证。
	for mode in ["普速","高铁","飞机"]:
		var before := p.global_position
		var cash: int = p.life.data.cash
		t.start(mode,mode,[[mode,t.AIR if mode=="飞机" else t.EAST]])
		check(not t.riding and not p.locked and p.global_position.distance_to(before)<.01 and p.life.data.cash==cash,mode+" 旧入口只引导到实体站")
		if paused: t.close()
		t.open()
	t.close()
	p.global_position = world.city.get_node("进城的地方").position
	for i in 30: await physics_frame
	for bike in t.bikes:
		t.open()
		t.unlock(bike)
		check(p.riding == bike,bike.model)
		if not p.riding:
			t.close()
			continue
		bike.drive(1,0,false,0.1)
		check(bike.speed>0,"动力")
		bike.fuel = 0
		bike.drive(1,0,false,0.1)
		check(bike.speed==0,"缺能停驶")
		bike.service()
		bike.release()
		for i in 12: await physics_frame
	p.global_position = t.GARAGE+Vector3(0,0.15,16)
	for i in 8: await physics_frame
	for floor_id in [1,2,-1,0]:
		t.open()
		t.lift(floor_id)
		if paused: t.close()
		for i in 15: await physics_frame
		check(absf(p.global_position.y-t.GARAGE.y-5.5*floor_id)<0.2,"升降机 "+str(floor_id)+" "+str(p.global_position))
	var car: DriveVehicle = current_scene.get_node("市区/广场皮卡")
	car.global_position = t.GARAGE + Vector3(0,0.15,10)
	car.mount(p,false)
	t.open()
	t.lift(-1)
	if paused: t.close()
	for i in 15: await physics_frame
	check(absf(car.global_position.y+5.32)<0.12,"带车进入地下层")
	car.fuel = 36
	car.condition = 58
	check(Saves.save_game(current_scene,world.dream,world),"地下停车存档")
	car.service()
	check(Saves.restore(current_scene,world.dream,world)=="已读取存档","地下停车读档")
	for i in 8: await physics_frame
	check(p.riding==car and car.fuel==36 and car.condition==58,"恢复驾驶及油量车况")
	car.leave()
	check(not p.riding,"地下层可以下车")
	if not p.riding:
		t.open()
		t.lift(0)
		if paused: t.close()
		t.open()
		t.lift(-1)
		if paused: t.close()
		check(p.global_position.y < -4,"停在升降台的车不挡行人取车")
		car.mount(p,false)
	t.open()
	t.lift(0)
	if paused: t.close()
	for i in 10: await physics_frame
	check(absf(car.global_position.y-0.18)<0.1,"带车返回地面")
	t.open()
	t.service()
	check(car.fuel==100 and car.condition==100,"道路救援")
	car.release()
	world.day_night.hour = 8
	check(t.flow.rush(),"早高峰")
	world.day_night.hour = 18
	check(t.flow.rush(),"晚高峰")
	world.day_night.hour = 10
	check(not t.flow.rush(),"平峰")
	world.arrange(false)
	unload_current_scene()
	await create_timer(0.5).timeout
	quit(int(failed))
