extends SceneTree
var failures := 0
var capture := OS.has_environment("ACTION_CAPTURE")

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func shot(label: String) -> void:
	if not capture: return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/"+label+".png")

func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	var ui := current_scene.get_node("界面")
	var p: Player = ui.player
	var panel = ui.daily
	var a = panel.showtime
	var day: DayNight = ui.day_night
	day.running = false
	day.hour = 12
	ui.get_node("幕布").hide()
	for k in 12: await physics_frame
	var start := p.position
	var key := InputEventKey.new()
	key.physical_keycode = KEY_I
	key.pressed = true
	for third in [false,true]:
		p.third_person = third
		day.hour = 11
		p.life.restore({})
		for i in [0,1,5,7,6,8]:
			p.life.data.needs[4] = 48.0
			p.life.data.needs[5] = 45.0
			ui._input(key)
			panel.buttons[i].pressed.emit()
			check(a.action != "" and p.locked and not paused,"开始演出 %d" % i)
			if not a.action:
				quit(1)
				return
			var title: String = a.action
			a.seconds = a.DURATION[title]*(.39 if i == 0 else .46 if i == 1 else .2 if i == 7 else .4 if i == 6 else .68)
			await physics_frame
			await physics_frame
			check(p.cam.transform.is_finite() and p._avatar.visible,title)
			await shot(title+str(int(third)))
			if i == 0:
				paused = true
				var stamp: float = a.seconds
				await physics_frame
				check(a.seconds == stamp,"暂停")
				paused = false
			if i == 1:
				var skip := InputEventKey.new()
				skip.physical_keycode = KEY_SPACE
				skip.pressed = true
				ui._input(skip)
				check(not p.locked,"空格跳过")
			elif i == 7 and not capture:
				for k in 200: await physics_frame
				check(not p.locked,"自然播放结束")
			else: a.finish()
			a.finish()
			for k in 3: await physics_frame
			check(not p.locked and not day.performing and p.position.distance_to(start)<.1,"恢复 "+title)
		check(p.life.data.food == 1 and p.life.data.water == 2 and p.life.data.job == "十字路口","只结算一次")
		check(p._avatar.props.items["包裹"].visible,"持包")
		await shot("持包"+str(int(third)))
		panel.show_menu(true)
		panel.stop = p.life.data.job
		panel.request(8)
		check(a.action == "交付","交付动作")
		a.finish()
		check(p.life.data.orders == 1,"交付一次")
		for title in ["休息","倒地"]:
			a.start(title)
			for ratio in [.1,.25,.4,.7,.94]:
				a._render(ratio)
				check(p.cam.transform.is_finite(),title)
			a.finish()
		for k in 3: await physics_frame
	day.advance_time(30)
	for k in 3: await physics_frame
	check(a.action == "倒地","自动倒地")
	a.finish()
	ui.travel.arrange(true)
	var room: Node3D = ui.travel.house.get_node("家")
	p.global_position = room.to_global(Vector3(1.35,0,2.35))
	day.hour = 12
	for k in 8: await physics_frame
	a.start("睡觉")
	a.seconds = 2.36
	for k in 4: await physics_frame
	a._render(.4)
	check(absf(room.to_local(p._avatar.to_global(Vector3(0,1.53,0))).z-.24)<.18,"城家枕头")
	await shot("城市卧室")
	a.finish()
	ui.travel.arrange(false)
	print("生活演出测试失败数 ",failures)
	quit(int(failures>0))
