extends SceneTree
## 隔离 APPDATA 到 .godot/test 后，用 --headless --fixed-fps 60 运行。
const Saves := preload("res://脚本/存档.gd")
var failures := 0

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func run() -> void:
	if not OS.get_user_data_dir().replace("\\", "/").contains("/.godot/test/"):
		quit(2)
		return
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	await physics_frame
	var travel := current_scene.get_node("远行") as Travel
	var p := travel.player
	var car := current_scene.get_node("旷野/东院外皮卡") as DriveVehicle
	var city_car := current_scene.get_node("市区/广场皮卡") as DriveVehicle
	var sport := current_scene.get_node("旷野/东院外跑车") as DriveVehicle
	var city_sport := current_scene.get_node("市区/广场跑车") as DriveVehicle
	var comet := current_scene.get_node("旷野/东院外流星") as DriveVehicle
	var city_comet := current_scene.get_node("市区/广场流星") as DriveVehicle
	var trike := current_scene.get_node("东院/大门/三轮车") as Trike
	check(trike.wheels.size() == 3 and is_equal_approx(trike.front, Trike.FRONT), "三轮车轴距")
	p.set_physics_process(false)
	for v: DriveVehicle in [car, sport, comet, city_car, city_sport, city_comet]:
		if v in [city_car, city_sport, city_comet]:
			travel.arrange(true)
			travel.city.follow(v.global_position)
			await physics_frame
		check(not v._blocked(v.global_basis), str(v.name) + " 停车点无阻挡")
		p.global_position = v.global_transform * Vector3(0,0,-2)
		p.look_to(v.global_rotation.y + PI, -0.3)
		p._find_target()
		check(p.target == v, "准星可选中" + str(v.name))
		v.use()
		check(p.riding == v and v.wheels.size() == 4, "上车")
		var start := v.global_position
		for i in 150: p._ride_move(1,0,false,1.0/60)
		print(v.name, " 行驶距离 ", v.global_position.distance_to(start))
		var sports_car := v in [sport, city_sport]
		check(v.global_position.distance_to(start) > (23.0 if sports_car else 13.0), "从停车点驶出")
		if v in [comet, city_comet]:
			check(v.prompt() == "驾驶流星超跑" and v.max_speed == 80.0, "流星提示和极速")
			check(v.global_position.distance_to(start) > 36.0, "流星加速驶出")
		if sports_car:
			check(v.prompt() == "驾驶跑车" and v.max_speed == 50.0, "跑车提示和极速")
		v.leave()
		check(p.riding == v, "行驶中禁止下车")
		for i in 30: p._ride_move(1,1,false,1.0/60)
		check(v.steer < 0 and v.get_node("车架/左转向").rotation.y < 0, "转向")
		for i in (180 if v != car and v != city_car else 100): p._ride_move(0,0,true,1.0/60)
		check(v.speed == 0, "急刹")
		for i in 30: p._ride_move(-1,0,false,1.0/60)
		check(v.speed < 0, "倒车")
		v.lamp = true
		var parked := v.transform
		check(Saves.save_game(current_scene,travel.dream,travel), "保存驾驶状态")
		v.release()
		v.position.x += 3
		check(Saves.restore(current_scene,travel.dream,travel) == "已读取存档", "读档")
		p.set_physics_process(false)
		check(p.riding == v and v.lamp and v.transform == parked and v.speed == 0, "恢复座位、车灯和停车位置")
		v.leave()
		check(p.riding == null and not v.lamp, "安全下车")
		# 单独测试每个出发点，避免上一辆车刹停在下一辆的行驶路线上。
		v.park(v.initial_transform)
	# 模拟驶过换原点的边界，换区前后驾驶位与镜头保持一致。
	travel.arrange(false)
	car.global_position = travel.city.position + Vector3(0,0,23990)
	car.mount(p,false)
	travel._physics_process(0.016)
	check(travel.in_city and p.cam.global_position.distance_to(car.eye()) < 0.01, "驾车进城")
	car.release()
	travel.arrange(false)
	# 沿村东空地开上旷野，原先跑车在 x≈697 处会被坡面卡住。
	for v: DriveVehicle in [trike, car, sport, comet]:
		var parked := v.global_transform
		v.global_transform = Transform3D(Basis.IDENTITY, Vector3(500, 0, 90))
		v.mount(p, false)
		v.speed = v.max_speed
		for i in ceili(400.0 * 60 / v.max_speed):
			p._ride_move(1, 0, false, 1.0/60)
		check(v.global_position.x > 895 and v.global_position.y > 20, str(v.name) + " 驶出村庄并随坡面升高")
		check(not v._blocked(v.global_basis), str(v.name) + " 坡面不阻挡转向")
		v.release()
		v.park(parked)
	# 忽略沿途障碍，验证持续按 W 能达到并保持各车型的极速。
	var speeds := {trike:11.0, car:30.0, sport:50.0, comet:80.0}
	for v: DriveVehicle in speeds:
		var expected: float = speeds[v]
		var mask := v.collision_mask
		v.collision_mask = 0
		v.mount(p,false)
		for i in 480: p._ride_move(1,0,false,1.0/60)
		print(v.name, " 仅按 W 时速 ", v.speed * 3.6)
		check(is_equal_approx(v.speed, expected), str(v.name) + " 仅按 W 达到极速")
		p._ride_move(1,1,false,1.0/60)
		var tap := absf(v.steer)
		for i in 30: p._ride_move(1,1,false,1.0/60)
		check(tap > 0 and tap < absf(v.steer) * 0.1, "高速轻点微调")
		check(absf(tan(v.steer)) * v.speed * v.speed <= v.grip * (v.front - v.rear), "高速转向上限")
		for i in 12: p._ride_move(1,0,false,1.0/60)
		check(v.steer == 0, "松开回正")
		p.look_to(v.yaw() + 1.5, 0.4)
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_MIDDLE
		click.pressed = true
		p._unhandled_input(click)
		for i in 60: p._ride_move(0,0,false,1.0/60)
		check(absf(angle_difference(p.cam.rotation.y, v.yaw())) < 0.01, "中键视角回正")
		check(v.speed > 0 and v.speed < expected, "松油门滑行")
		v.speed = 1.0
		for i in 15: p._ride_move(-1,0,false,1.0/60)
		check(v.speed == 0, "刹停后短暂停留")
		for i in 15: p._ride_move(-1,0,false,1.0/60)
		check(v.speed < 0, "持续按 S 倒车")
		for i in 15: p._ride_move(-1,0,true,1.0/60)
		check(v.speed == 0, "急刹优先于倒车")
		v.release()
		v.collision_mask = mask
	unload_current_scene()
	await create_timer(0.5).timeout
	print("车辆测试失败数 ", failures)
	quit(failures)
