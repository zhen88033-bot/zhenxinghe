extends SceneTree
var failed := false

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(label," ",ok)
	if not ok:
		failed = true
		push_error(label)

func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var world: Travel = current_scene.get_node("界面").travel
	var day := world.day_night
	var air = world.get_node("气象")
	var flow = world.get_node("街上")
	day.running = false
	var may31 := DayNight.day_of(2026,5,31)
	day.date = may31
	day.hour = 24.5
	check(day.date==may31+1 and day.weather_mode==2,"春夏跨日")
	day.hour = -.5
	check(day.date==may31 and day.weather_mode==0,"倒拨")
	day.hour = 15
	day.cycle_weather(true)
	check(day.weather_mode==3,"切季")
	day.cycle_weather(false)
	check(day.weather_mode==4,"雨后预览")
	day.hour = 24
	check(day.preview==-1,"跨日恢复")
	var before := day.moon_phase()
	var was := day.date
	day.set_season(3)
	check(day.quarter()==3 and day.preview==-1 and absi(day.date-was) < 200,"设置里换到冬天")
	check(is_equal_approx(day.moon_phase(), fposmod(before+(day.date-was)*DayNight.MOON_DAILY,360.0)),"换季月相跟着日子走")
	for q in 4:
		day.set_season(q)
		check(day.quarter()==q,"设置里换季 %d" % q)
	current_scene.get_node("界面").hide()
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(800,450)
	world.arrange(true)
	world.player.look_to(-PI/2,0)
	world.player.global_position = Vector3(0,2,0)
	world.player.flying = true
	for mode in 8:
		day.date = DayNight.day_of(2026,[4,4,7,7,7,10,1,1][mode],15)
		day.preview = mode
		day.hour = 17 if mode!=2 else 22
		await physics_frame
		await physics_frame
		await process_frame
		await process_frame
		check(day.weather_mode==mode and flow.people[0].umbrella.visible==(mode==3),day.weather+" 行人")
		for car in flow.cars:
			if car.visible:
				check(car.get_node("雨刷").visible==(mode==3),"雨刷")
				break
		if DisplayServer.get_name()!="headless":
			for i in 5: await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.godot/season%d.png"%mode)
	day.preview = -1
	day.date = DayNight.day_of(2026,7,15)
	day.date -= posmod(day.date,3)  # 这天下午两点起雷雨
	day.hour = 15
	check(day.sky_state.y==1 and day.climate.y==1,"雷雨")
	air.storm_wait = 0
	air._sounds(.05,true)
	check(day.flash>0 and air.bed.playing,"闪电与雨声")
	air._sounds(3,true)
	check(air.thunder.playing,"延迟雷声")
	air.announce()
	check(air.speech.playing,"地铁广播")
	day.hour = 16.5
	check(day.sky_state.z>0 and day.sky_state.y==0,"雨后有积水和彩虹")
	day.hour = 19
	check(day.climate.y==0,"地面干燥")
	day.preview = 6
	day.date = DayNight.day_of(2027,1,15)
	day.hour = 12
	await physics_frame
	await physics_frame
	check(air.breath.visible and air.layers[6].emitting,"冬日白气与雪")
	day.enter_dream()
	await physics_frame
	await physics_frame
	check(day.climate==Vector4.ZERO and not air.breath.visible,"入梦停天气")
	day.leave_dream()
	world.arrange(false)
	world.player.global_position = world._home
	unload_current_scene()
	await create_timer(.5).timeout
	print("气象测试完成 ",not failed)
	quit(int(failed))
