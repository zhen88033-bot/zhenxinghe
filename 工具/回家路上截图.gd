extends "res://工具/攥手指截图.gd"
## 从医院回家路上一家人怎么走、夜里大人怎么睡的实拍。存到 .godot/回家路上/。
## 先设 DREAM_TEST=1，APPDATA 指向空目录：Godot --windowed --fixed-fps 60 --script res://工具/回家路上截图.gd -- 走路 改后
## 前一个词写 走路 或 睡觉，后一个词记在文件名里。
func keep(title: String) -> void:
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://.godot/回家路上")
	root.get_texture().get_image().save_png("res://.godot/回家路上/%s·%s.png" % [title, OS.get_cmdline_user_args()[-1]])

func run() -> void:
	Saves.fresh_life = false
	change_scene_to_file("res://场景/主场景.tscn")
	for i in 30: await physics_frame
	ui = current_scene.get_node("界面")
	life = ui.life_story
	world = ui.travel
	p = ui.player
	world.day_night.date = 20622
	world.day_night.hour = 10.0
	await world.go(true, world.city.get_node("进城的地方"))
	var skirt := func(st: Dictionary) -> bool: return load("res://脚本/父母造型.gd").of(st, 1).legs == "裙"
	for i in 3000:
		var st := born(i)
		if st.home.kind != "板楼" or st.wealth == 2 or not Story.at_home(st, 0) or not Story.at_home(st, 1): continue
		if "睡觉" in OS.get_cmdline_user_args() and not skirt.call(st): continue
		life.start_life(i)
		break
	await wait(func(): return life.active() and not p.locked and world._curtain.modulate.a < .01, 15)
	if "睡觉" in OS.get_cmdline_user_args(): await asleep()
	else: await walking()
	unload_current_scene()
	await frames(5)
	quit()

func asleep() -> void:
	world.day_night.hour = 22.9
	# 坐在车上时从面板里直接回家：人是从车座上挪到床上的
	var nurse = life.household.nurse
	var trip = nurse.trip
	trip._take()
	await wait(func(): return nurse.held and nurse.steps[0][0] == "走", 10)
	nurse.who.at = trip.to_home(world.city.to_local(trip.car.beside()))
	trip.mate.at = nurse.who.at
	await wait(func(): return trip.car.aboard, 40)
	await frames(60)
	life.go_home_with("回到家了")
	await wait(func(): return life.at_home() and not p.locked and world._curtain.modulate.a < .01, 20)
	await frames(120)
	for q in life.household.people: print(q.who, " ", q.act, " ", q.place, " 躺到 ", q.ease, " ", q.actor.position, " ", q.actor.rotation, " ", q.actor.scale)
	var home = world.birth_home
	ui.hide()
	home.add_child(eye)
	eye.position = home.bed.position + Vector3(1.6, 2.0, 1.9)
	eye.look_at(home.to_global(home.bed.position + Vector3(0, .5, .9)))
	eye.fov = 60
	eye.make_current()
	var lamp := OmniLight3D.new()   # 夜里看不清，补一盏灯
	home.add_child(lamp)
	lamp.position = eye.position
	lamp.omni_range = 6
	lamp.light_energy = .8
	await frames(20)
	await keep("睡觉")

var eye := Camera3D.new()

func walking() -> void:
	world.day_night.hour = 10.0
	var trip = life.household.nurse.trip
	var nurse = life.household.nurse
	await frames(60)
	trip._take()
	await wait(func(): return nurse.steps and nurse.steps[0][0] == "走", 10)
	p.third_person = true
	p.preferences.follow = 4.5
	var shot := 0
	for i in 60 * 60:
		if not nurse.steps or nurse.steps[0][0] != "走": break
		await physics_frame
		p.look_to(world.birth_home.global_rotation.y + nurse.who.yaw + .35, -.3)
		if i % 60 == 0:
			var off: Vector3 = Basis(Vector3.UP, -nurse.who.yaw) * (trip.mate.at - nurse.who.at)
			print("%d 秒 爸爸在右边 %.2f、前面 %.2f" % [i / 60, off.x, -off.z])
		if i in [300, 720, 1200]:
			shot += 1
			await keep("走路%d" % shot)
