extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if OS.get_environment("DREAM_TEST") != "1" or DisplayServer.get_name() == "headless":
		quit(2)
		return
	seed(120)
	var args := OS.get_cmdline_user_args()
	var out := "res://.godot/四季天气/%s/" % (args[0] if args.size() else "现在")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	root.size = Vector2i(1280,720)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui := current_scene.get_node("界面")
	var world: Travel = ui.travel
	var day := world.day_night
	day.running = false
	ui.hide()
	world.arrange(true)
	world.player.set_physics_process(false)
	world.player.flying = true
	world.player.look_to(-PI/2,0)
	world.player.global_position = Vector3(0,2,0)
	world.get_node("气象").rng.seed = 19
	for mode in 8:
		day.date = DayNight.day_of(2027,[4,4,7,7,7,10,1,1][mode],15)
		day.preview = mode
		day.hour = 16.5 if mode == 4 else 13.0
		world._surround(true)
		for i in (55 if mode == 0 else 18):
			await RenderingServer.frame_post_draw
		var shot := root.get_texture().get_image()
		print(day.weather, " ", world.player.cam.global_position, " ",world.get_node("气象").sheltered)
		if shot.save_png(out + str(mode) + ".png") != OK:
			quit(1)
			return
	# 补拍反日方向，核对低太阳高度时的雨后彩虹。
	day.date = DayNight.day_of(2027,7,15)
	day.preview = 4
	day.hour = 18.5
	var sun := day.sun_direction()
	world.player.global_position = Vector3(0,95,0)
	world.player.look_to(atan2(sun.x,sun.z),.21)
	for i in 24: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out+"rainbow.png")
	unload_current_scene()
	await create_timer(.5).timeout
	quit()
