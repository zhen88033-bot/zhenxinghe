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

## 流星停在路东侧，前面的村路往西拐，直着开会冲出路面撞上巷口的垃圾箱。
## 先直行让过旁边停的跑车，再顺着路打方向。
func bend(v: DriveVehicle) -> float:
	var at := v.global_position
	if at.z < 24: return 0.0
	var to := Vector3(54, 0, 56) - at
	return clampf(-angle_difference(v.global_rotation.y, atan2(-to.z, to.x)) * 4, -1, 1)

## 第三人称骑三轮车：屁股在座上，脚在踏板上，打着方向手也不脱把
func seated(p: Player, trike: Trike) -> void:
	var held := trike.steer
	for turn: float in [0.0,0.55,-0.55]:
		trike.steer = turn
		trike._turn_wheels()
		p._straddle(trike.saddle())
		p._avatar.suit.follow()
		var spot := trike.saddle()
		var into: Transform3D = trike._frame.global_transform.affine_inverse()*p._avatar.global_transform
		check((into*Vector3(0,0.83,0)).distance_to(spot[0]) < 0.12, "人坐在车座上")
		for i in 2:
			var foot: Transform3D = p._avatar.legs[i].transform*p._avatar.knees[i].transform*p._avatar.boots[i].transform
			check((into*foot.origin).distance_to(spot[1][i]) < 0.02, "脚踩着踏板")
			var bones: Skeleton3D = p._avatar.suit.bones
			var wrist: Vector3 = (bones.global_transform*bones.get_bone_global_pose(bones.find_bone("J_Bip_"+["L_","R_"][i]+"Hand"))).origin
			var gap := wrist.distance_to(trike._frame.global_transform*spot[2][i])
			print("车把 %.2f 手 %d 离把套 %.3f" % [turn,i,gap])
			check(gap < 0.10, "手握着车把")
	trike.steer = held
	trike._turn_wheels()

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
	var solar := current_scene.get_node("旷野/东院外逐日") as DriveVehicle
	var city_solar := current_scene.get_node("市区/广场逐日") as DriveVehicle
	var dawn := current_scene.get_node("旷野/东院外破晓") as DawnJet
	var city_dawn := current_scene.get_node("市区/广场破晓") as DawnJet
	var trike := current_scene.get_node("东院/大门/三轮车") as Trike
	check(trike.wheels.size() == 3 and is_equal_approx(trike.front, Trike.FRONT), "三轮车轴距")
	# 这里只测车本身，先把街清空，免得撞上路过的人车；碰撞另有 碰撞测试.gd
	var flow = travel.get_node("街上")
	flow.set_physics_process(false)
	for a in flow.cars + flow.riders + flow.people:
		flow._drop(a)
		if a.shell: a.shell.collision_layer = 0
	for person in flow.neighborhood.residents: person.retire()
	p.set_physics_process(false)
	for v: DriveVehicle in [car, sport, comet, solar, dawn, city_car, city_sport, city_comet, city_solar, city_dawn]:
		if v in [city_car, city_sport, city_comet, city_solar, city_dawn]:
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
		for i in 150: p._ride_move(1,bend(v) if v == comet else 0.0,false,1.0/60)
		check(v.condition > 99, str(v.name) + " 驶出时没有碰撞")
		print(v.name, " 行驶距离 ", v.global_position.distance_to(start))
		var sports_car := v in [sport, city_sport]
		check(v.global_position.distance_to(start) > (23.0 if sports_car else 13.0), "从停车点驶出")
		if v in [solar, city_solar]:
			check(v.prompt() == "驾驶逐日超跑" and v.max_speed == 120.0, "逐日提示和极速")
			check(v.global_position.distance_to(start) > 55.0, "逐日加速驶出")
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
		if v == sport:
			v.impact_damage(95)
			v.damage_fx._process(2.5)
		check(Saves.save_game(current_scene,travel.dream,travel), "保存驾驶状态")
		v.release()
		if v == sport: v.service()
		v.position.x += 3
		check(Saves.restore(current_scene,travel.dream,travel) == "已读取存档", "读档")
		p.set_physics_process(false)
		check(p.riding == v and v.lamp and v.transform == parked and v.speed == 0, "恢复座位、车灯和停车位置")
		v.leave()
		check(p.riding == null and not v.lamp, "安全下车")
		if v == sport:
			check(is_equal_approx(v.damage_fx.age,2.5), "读取起火进度")
			v.damage_fx._process(3.6)
			check(v.condition == 0 and v.damage_fx.burst != null, "下车后继续燃烧并爆炸")
			v.service()
		# 单独测试每个出发点，避免上一辆车刹停在下一辆的行驶路线上。
		v.park(v.initial_transform)
	# 模拟驶过换原点的边界，换区前后驾驶位与镜头保持一致。
	travel.arrange(false)
	car.global_position = travel.city.position + Vector3(0,0,23990)
	car.mount(p,false)
	travel._physics_process(0.016)
	check(travel.in_city and p.cam.global_position.distance_to(car.eye()) < 0.01, "驾车进城")
	travel.set_physics_process(false) # 接下来手动换区，玩家仍在桥头时不自动切回市区
	car.release()
	await physics_frame
	# 城南公路，从平路沿直坡开到高出地面 5.3 米的桥头。
	var start_road := Vector3(5501.3, 0, 20468.0)
	var ramp := Vector3(5556.1, 0, 20610.5) - start_road
	var heading := Basis(Vector3.UP, -atan2(ramp.z, ramp.x))
	for v: DriveVehicle in [car, sport, comet, solar, dawn]:
		var saved := v.transform
		var jet_run := v == dawn
		var top := DawnJet.JET_SPEED if jet_run else v.max_speed
		var ground := v._cast(start_road + Vector3.UP * 500, start_road + Vector3.DOWN, 8)
		v.global_transform = Transform3D(heading, ground.position)
		v.mount(p, false)
		v.speed = top
		for i in ceili(ramp.length() * 60 / top):
			p._ride_move(1, 0, false, 1.0/60, jet_run)
		var below := v._cast(v.global_position + Vector3.UP * 10, v.global_position + Vector3.DOWN * 30, 8)
		print(v.name, " 桥头 ", v.global_position, " 地面 ", below.position)
		check(v.global_position.y > below.position.y + 5.1 and v.speed > top * 0.99, str(v.name) + " 高速驶上公路桥")
		v.global_basis = heading.rotated(Vector3.UP, PI)
		for i in ceili(ramp.length() * 60 / top):
			p._ride_move(1, 0, false, 1.0/60, jet_run)
		check(v.global_position.distance_to(start_road) < 1.5 and v.speed > top * 0.99, str(v.name) + " 沿原路下桥")
		v.global_position = below.position
		check(v._ground(Vector3.ZERO) < below.position.y + 1, "桥下不吸上桥")
		v.release()
		v.park(saved)
	travel.arrange(false)
	await physics_frame
	# 村北接线的第一段，从坡面开上公路。
	var link := Vector3(11.78, 0, -57.84)
	var link_start := Vector3(176.7, 0, -615) + link * 0.1
	link_start = comet._cast(link_start + Vector3.UP * 100, link_start + Vector3.DOWN, 8).position
	var original := comet.transform
	comet.global_transform = Transform3D(Basis(Vector3.UP, -atan2(link.z, link.x)), link_start)
	comet.mount(p, false)
	comet.speed = comet.max_speed
	for i in 34: p._ride_move(1, 0, false, 1.0/60)
	var depth := 0.0
	for i in 140:
		p._ride_move(1, 0, false, 1.0/60)
		var at := comet.global_position
		var surface := comet._cast(at + Vector3.UP * 20, at + Vector3.DOWN * 5, DriveVehicle.ROAD_MASK)
		if surface.is_empty():
			check(false, "村北接线缺少路面")
			break
		depth = maxf(depth, surface.position.y - at.y)
	check(depth < 0.1 and comet.speed == comet.max_speed, "村北接线最大下陷 %.3f 米" % depth)
	comet.release()
	comet.park(original)
	# 15% 连续下坡应贴地，另从坡面上方两米起步验证悬空下落。
	var slope := StaticBody3D.new()
	slope.collision_layer = 9
	var surface_shape := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(160, 1, 10)
	surface_shape.shape = slab
	surface_shape.position.y = -0.5
	slope.add_child(surface_shape)
	current_scene.add_child(slope)
	slope.global_position = Vector3(0, 1000, 0)
	slope.rotation.z = -atan(0.15)
	await physics_frame
	for v: DriveVehicle in [sport, solar, dawn]:
		var saved := v.transform
		v.add_collision_exception_with(slope)
		v.park(Transform3D(Basis.IDENTITY, Vector3(-60, 1009, 0)))
		v.speed = DawnJet.JET_SPEED if v == dawn else v.max_speed
		var gap := 0.0
		for i in roundi(120 * 60 / v.speed):
			v.drive(1, 0, false, 1.0/60, v == dawn)
			gap = maxf(gap, v.global_position.y - (1000 - 0.15 * v.global_position.x))
		print(v.name, " 下坡最大离地 ", gap)
		check(v.global_position.x > 59 and gap < 0.05, str(v.name) + " 高速下坡贴地")
		v.park(Transform3D(Basis.IDENTITY, Vector3(0, 1002, 0)))
		v.speed = DawnJet.JET_SPEED if v == dawn else v.max_speed
		v.drive(1, 0, false, 1.0/60, v == dawn)
		check(v.global_position.y < 1002 and v.global_position.y > 1001.9, "悬空时自然下落")
		v.remove_collision_exception_with(slope)
		v.park(saved)
	slope.queue_free()
	# 沿村东空地开上旷野，原先跑车在 x≈697 处会被坡面卡住。
	for v: DriveVehicle in [trike, car, sport, comet, solar, dawn]:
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
	var speeds := {trike:11.0, car:30.0, sport:50.0, comet:80.0, solar:120.0, dawn:200.0}
	for v: DriveVehicle in speeds:
		var expected: float = speeds[v]
		var mask := v.collision_mask
		v.collision_mask = 0
		v.mount(p,false)
		v.service() # 前面几段撞过墙，车况差会削弱动力，修好了再测极速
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
		p.third_person = true
		for i in 60: p._ride_move(0,0,false,1.0/60)
		check(p._avatar.visible == (v is Trike or v.has_method("perch") and not v.perch().is_empty()) and p._boom > 0, "第三人称跟车")
		if v is Trike: seated(p,v)
		p.third_person = false
		check(absf(angle_difference(p.cam.rotation.y, v.yaw())) < 0.01, "中键视角回正")
		check(v.speed > 0 and v.speed < expected, "松油门滑行")
		v.speed = 1.0
		for i in 15: p._ride_move(-1,0,false,1.0/60)
		check(v.speed == 0, "刹停后短暂停留")
		for i in 15: p._ride_move(-1,0,false,1.0/60)
		check(v.speed < 0, "持续按 S 倒车")
		for i in 15: p._ride_move(-1,0,true,1.0/60)
		check(v.speed == 0, "急刹优先于倒车")
		p.third_person = true
		p._mouse_look(Vector2(-1.2, -0.4) / p.mouse_sense)
		for i in 90: p._ride_move(0,0,false,1.0/60)
		check(absf(angle_difference(p._yaw, v.yaw())) > 1.1, "停车保持环顾")
		p._mouse_look(Vector2(-0.1, 0) / p.mouse_sense)
		for i in 60: p._ride_move(1,0.5,false,1.0/60)
		check(absf(angle_difference(p._yaw, v.yaw())) > 1.2, "环顾后延迟回正")
		for i in 24: p._ride_move(1,0.5,false,1.0/60)
		var offset := absf(angle_difference(p._yaw, v.yaw()))
		check(offset > 0.1 and offset < 1.1, "转弯中逐渐回正")
		p._mouse_look(Vector2(-0.4, 0) / p.mouse_sense)
		for i in 30: p._ride_move(1,0,false,1.0/60)
		check(absf(angle_difference(p._yaw, v.yaw())) > offset + 0.35, "再次环顾打断回正")
		for i in 130: p._ride_move(1,0,false,1.0/60)
		check(p._view_offset().length() < 0.01, "行驶中水平和俯仰自动回正")
		p.third_person = false
		p._mouse_look(Vector2(1, 0) / p.mouse_sense)
		for i in 100: p._ride_move(1,0,false,1.0/60)
		check(absf(angle_difference(p._yaw, v.yaw())) > 0.95, "第一人称保持环顾")
		v.release()
		v.collision_mask = mask
	# 在空地正对一面 5 厘米薄墙，喷气极速也不能穿过去。
	var wall := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(.05, 5, 8)
	collider.shape = box
	wall.add_child(collider)
	current_scene.add_child(wall)
	wall.global_position = Vector3(513,1,90)
	dawn.global_transform = Transform3D(Basis.IDENTITY, Vector3(500,0,90))
	dawn.mount(p,false)
	await physics_frame
	dawn.service()
	dawn.speed = DawnJet.JET_SPEED
	for i in 5: p._ride_move(1,0,false,1.0/60,true)
	check(dawn.global_position.x > 509 and dawn.global_position.x < 510 and dawn.speed < 1, "喷气极速撞薄墙停车")
	check(dawn.condition < 100 and dawn.fuel < 100,"高速撞墙损坏并消耗燃油")
	dawn.service()
	check(dawn.condition == 100 and dawn.fuel == 100,"修复后再测试喷气")
	wall.queue_free()
	dawn.release()
	dawn.mount(p,false)
	dawn.collision_mask = 0
	for i in 480: p._ride_move(1,0,false,1.0/60,true)
	check(dawn.speed == 300 and dawn.charge == 0 and dawn.wing.position.y > 1.5, "喷气八秒达到 1080 km/h，自动升翼")
	check(dawn.flames.visible and dawn.jet.playing and p.cam.fov > p.base_fov+8, "喷气视野、音效和尾焰")
	p._ride_move(1,0,false,1.0/60,true)
	check(not dawn.boosting and dawn.speed < 300 and not dawn.flames.visible, "耗尽后停止喷气")
	for i in 720: p._ride_move(1,0,false,1.0/60)
	check(is_equal_approx(dawn.charge,1) and dawn.speed == 200, "十二秒充满并回到巡航极速")
	for i in 20: p._ride_move(1,0,true,1.0/60,true)
	check(not dawn.boosting and dawn.speed < 180 and dawn.wing.rotation.z < -1, "急刹优先并展开制动翼")
	dawn.release()
	check(p.cam.fov == p.base_fov and not dawn.jet.playing, "下车恢复视野并关闭喷气")
	unload_current_scene()
	await create_timer(0.5).timeout
	print("车辆测试失败数 ", failures)
	quit(failures)
