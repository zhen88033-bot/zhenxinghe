extends SceneTree
## 仅在隔离的用户目录内运行，免得盖掉自己的存档。先把环境变量 APPDATA 指到项目里的 .godot/test，再：
## Godot --headless --fixed-fps 60 --script res://工具/存档测试.gd
const Saves := preload("res://脚本/存档.gd")
var failures := 0

func _initialize() -> void:
	OS.set_environment("DREAM_TEST", "1")
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func press(ui: Node, key: Key) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.physical_keycode = key
	# 暂停时先轮到设置页
	if key == KEY_ESCAPE and ui.settings.panel.visible: ui.settings._input(event)
	else: ui._input(event)

func run() -> void:
	print(OS.get_user_data_dir())
	if not OS.get_user_data_dir().replace("\\", "/").contains("/.godot/test/"):
		quit(2)
		return
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	var ui := current_scene.get_node("界面")
	var dream := current_scene.get_node("枕河") as Dream
	var travel := current_scene.get_node("远行") as Travel
	var p := dream.player
	var day := dream.day_night
	var door := current_scene.get_node("东院/大门/大门") as Door
	var home := p.global_position
	day.running = false
	day.date = DayNight.day_of(2027,1,15)
	day.preview = 6
	day.hour = 22.25
	day.set_moon(123)
	p.look_to(0.6, -0.3)
	door.restore_open(true)
	press(ui, KEY_ESCAPE)
	press(ui, KEY_F5)
	check(paused and not Saves.read_file(Saves.PATH).is_empty(), "暂停存档")
	press(ui, KEY_ESCAPE)
	door.restore_open(false)
	day.date = DayNight.day_of(2026,7,15)
	day.preview = -1
	day.hour = 7
	day.set_moon(10)
	p.global_position += Vector3.UP * 10
	press(ui, KEY_F9)
	check(paused and day.hour == 7, "读档前确认")
	press(ui, KEY_ESCAPE)
	check(not paused and day.hour == 7, "取消读档")
	press(ui, KEY_F9)
	press(ui, KEY_F9)
	check(not paused and p.global_position == home and day.hour == 22.25, "位置和时间")
	check(day.date==DayNight.day_of(2027,1,15) and day.preview==6 and day.weather_mode==6,"季节和天气")
	check(absf(day.moon_phase() - 123) < 0.01, "月相")
	check(door.is_open and not door.get_collision_layer_value(1), "门状态")
	# 三轮车：停在哪、骑没骑着
	var trike := current_scene.get_node("东院/大门/三轮车") as Trike
	var parked := trike.global_position
	var other := current_scene.get_node("村子/场面/三轮车") as Trike
	trike.mount(p)
	trike.lamp = true
	trike.global_position = Vector3(-150, 0, -150)
	other.position += Vector3.RIGHT
	var moved := other.position
	for i in 30: await physics_frame
	press(ui, KEY_F5)
	p.locked = true
	p.locked = false
	check(p.riding == null, "下车")
	trike.global_position = parked
	other.position = Vector3.ZERO
	press(ui, KEY_F9)
	press(ui, KEY_F9)
	check(p.riding == trike and trike.rider == p and trike.lamp, "读出来还骑在车上")
	check(trike.global_position.distance_to(Vector3(-150, 0, -150)) < 0.1 and other.position == moved, "三轮车停的地方")
	for i in 5: await physics_frame
	check(p.cam.global_position.distance_to(trike.eye()) < 0.01, "骑着时镜头在座上")
	p.locked = true
	p.locked = false
	trike.global_position = parked
	# 城里：存档、回村，再读回城里；村里的门和车也要恢复
	p.global_position = home
	Engine.time_scale = 12
	await travel.go(true)
	Engine.time_scale = 1
	var town := p.global_position
	p.fly_speed = 1500.0
	press(ui, KEY_F5)
	var town_save := Saves.read_file(Saves.PATH)
	check(town_save.get("in_city", false), "城里存档")
	var cars: Dictionary = town_save.get("trikes", {})
	check(cars.has_all(["旷野/东院外皮卡", "市区/广场皮卡"]), "两辆皮卡都已保存")
	check(cars.has_all(["旷野/东院外跑车", "市区/广场跑车"]), "两辆跑车都已保存")
	check(cars.keys().filter(func(k): return "三轮车" in k and not "环卫" in k).size() == 10, "保留十辆三轮车")
	check(cars.has("市区/望山路环卫班/环卫三轮车"), "环卫班的三轮车也存了")
	Engine.time_scale = 12
	await travel.go(false)
	Engine.time_scale = 1
	check(not travel.in_city and p.global_position.distance_to(home) < 0.5, "回村")
	door.restore_open(false)
	trike.global_position += Vector3.UP * 3
	press(ui, KEY_F9)
	press(ui, KEY_F9)
	check(travel.in_city and p.global_position.is_equal_approx(town) and p.fly_speed == 1500, "读回城里")
	check(not door.is_inside_tree() and door.is_open, "人在城里时村里的门也恢复")
	for i in 5: await physics_frame
	Engine.time_scale = 12
	await travel.go(false)
	Engine.time_scale = 1
	check(p.global_position.distance_to(home) < 0.5 and trike.global_position.distance_to(parked) < 0.1, "读回城里以后还能回村")
	p.global_position = home
	p.look_to(0.6, -0.3)
	day.hour = 22.25
	Engine.time_scale = 12
	await dream.sleep(current_scene.get_node("星河枕"))
	Engine.time_scale = 1
	check(dream.state == Dream.DREAMING, "入梦")
	p.global_position = home + Vector3.UP * 22
	p.flying = true
	p.fly_speed = 34.0
	p.third_person = true
	p.look_to(1.0, 0.5)
	press(ui, KEY_F5)
	press(ui, KEY_F5)
	check(Saves.read_file(Saves.BACKUP).get("flying", false), "备份轮换")
	dream.state = Dream.BUSY
	p.flying = false
	press(ui, KEY_F5)
	check(Saves.read_file(Saves.PATH).get("flying", false), "过渡保护")
	change_scene_to_file("res://场景/封面.tscn")
	await scene_changed
	current_scene._enter(true)  # 现在从封面进入自由探索，再按 F9 读档
	await scene_changed
	await process_frame
	ui = current_scene.get_node("界面")
	press(ui, KEY_F9)
	press(ui, KEY_F9)
	dream = current_scene.get_node("枕河")
	p = dream.player
	day = dream.day_night
	check(dream.state == Dream.DREAMING and day.dream == 1 and day.hour == 0, "从封面进入自由探索后读回梦境")
	check(p.flying and p.fly_speed == 34 and p.global_position.is_equal_approx(home + Vector3.UP * 22), "飞行")
	check(p.third_person, "第三人称存档")
	check(is_equal_approx(p.cam.rotation.x, 0.5), "视角")
	Engine.time_scale = 12
	await dream.wake()
	check(dream.state == Dream.AWAKE and day.hour == 22.25 and not day.running, "醒来时辰")
	check(absf(day.moon_phase() - 123) < 0.01, "醒来月相")
	check(p.global_position.is_equal_approx(home) and is_equal_approx(p.cam.rotation.y, 0.6), "醒来位置视角")
	var broken := FileAccess.open(Saves.PATH, FileAccess.WRITE)
	broken.store_string("broken")
	broken.close()
	check(Saves.restore(current_scene, dream, current_scene.get_node("远行")).contains("备份") and p.flying, "备份恢复")
	broken = FileAccess.open(Saves.BACKUP, FileAccess.WRITE)
	broken.close()
	var before := p.global_position
	check(Saves.restore(current_scene, dream, current_scene.get_node("远行")).contains("没有可用存档") and p.global_position == before, "无可用存档")
	check(Saves.save_game(current_scene, dream, current_scene.get_node("远行")), "损坏后重存")
	# 自动存档：到点存、半道上等落定再存、退出前存
	Engine.time_scale = 1
	ui.autosave = true
	p.flying = false
	var spot := p.global_position + Vector3(3, 0, 0)
	p.global_position = spot
	ui._autosave_t = ui.AUTOSAVE_EVERY
	await process_frame
	await process_frame
	check(Saves.read_file(Saves.PATH).position.distance_to(spot) < 0.5, "定时自动存档")
	dream.state = Dream.BUSY
	p.global_position = spot + Vector3(0, 0, 3)
	ui._autosave_due = true
	await process_frame
	check(Saves.read_file(Saves.PATH).position.distance_to(spot) < 0.5, "半道上不自动存")
	dream.state = Dream.AWAKE
	await process_frame
	await process_frame
	check(Saves.read_file(Saves.PATH).position.distance_to(spot + Vector3(0, 0, 3)) < 0.5, "落定后补存")
	# 存在地面上：前面人悬在半空，读档后会往下掉，掉多少看机器快慢
	spot += Vector3(0, 0, 6)
	var ground := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(spot, spot + Vector3.DOWN * 60, 0xffffffff, [p.get_rid()]))
	check(not ground.is_empty(), "脚下有地面")
	if ground: spot = ground.position + Vector3.UP * 0.05
	p.global_position = spot
	ui.settings.quitting.emit()
	check(Saves.read_file(Saves.PATH).position.is_equal_approx(spot), "退出前自动存档")
	# 返回主菜单：半道上存不了，第一次只提醒，再点一次才走
	var kept: Vector3 = Saves.read_file(Saves.PATH).position
	press(ui, KEY_ESCAPE)
	check(ui.settings._home.is_visible_in_tree(), "村里的设置页有返回主菜单")
	dream.state = Dream.BUSY
	p.global_position = spot + Vector3(0, 0, 3)
	ui.settings._home.pressed.emit()
	await process_frame
	await process_frame
	check(current_scene.name == "主场景" and paused and ui._confirm_menu, "存不了时先确认")
	ui.settings._home.pressed.emit()
	await scene_changed
	check(current_scene.name == "封面" and not paused and Saves.read_file(Saves.PATH).position == kept, "确认后回主菜单")
	check(not current_scene.settings._home.visible, "封面的设置页没有返回主菜单")
	# 再进村，平时点一下就走，走之前先存
	current_scene._enter(true)
	await scene_changed
	for i in 60: await physics_frame
	ui = current_scene.get_node("界面")
	ui.autosave = true
	p = current_scene.get_node("枕河").player
	p.global_position = spot
	press(ui, KEY_ESCAPE)
	ui.settings._home.pressed.emit()
	check(Saves.read_file(Saves.PATH).position.is_equal_approx(spot), "回主菜单前自动存档")
	await scene_changed
	# 封面：有存档时多出「继续游戏」，新开要确认一次
	await process_frame
	var cover := current_scene
	var titles: Array = cover._items.map(func(b): return b.text)
	check(titles.slice(0, 3) == ["继续游戏", "新游戏", "自由探索"], "封面菜单 %s" % [titles])
	cover._items[1].pressed.emit()
	check(not cover._loading and cover.get_node("状态").visible, "新游戏先确认")
	cover._items[0].pressed.emit()
	check(cover._loading and Saves.pending and not Saves.fresh_life, "继续游戏")
	await scene_changed
	for i in 60: await physics_frame
	p = current_scene.get_node("枕河").player
	check(p.global_position.distance_to(spot) < 0.5, "继续游戏回到上次位置 %s，存的是 %s" % [p.global_position, spot])
	check(p.is_on_floor(), "读档后站在地上")
	DirAccess.remove_absolute(Saves.PATH)
	DirAccess.remove_absolute(Saves.BACKUP)
	change_scene_to_file("res://场景/封面.tscn")
	await scene_changed
	await process_frame
	check(current_scene._items[0].text == "新游戏", "没存档时不显示继续游戏")
	current_scene._items[0].pressed.emit()
	check(current_scene._loading, "没存档时新游戏不用确认")
	await scene_changed
	await process_frame
	print("存档测试失败数 ", failures)
	Engine.time_scale = 1
	unload_current_scene()
	await create_timer(0.5).timeout
	quit(failures)
