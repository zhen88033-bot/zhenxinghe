extends SceneTree
## 在实际渲染器下运行。固定窗口大小并关闭垂直同步，见说明.md。

func _initialize() -> void:
	OS.set_environment("DREAM_TEST", "1")
	OS.set_environment("DREAM_BENCHMARK", "1")
	_run.call_deferred()

func _run() -> void:
	seed(120)
	var start := Time.get_ticks_msec()
	var scene := load("res://场景/主场景.tscn").instantiate() as Node3D
	root.add_child(scene)
	AudioServer.set_bus_mute(0, true)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	scene.get_node("界面").settings._apply_display()
	if "限帧" not in OS.get_cmdline_user_args(): Engine.max_fps = 0
	print("帧率上限 ", Engine.max_fps)
	print("加载及实例化 %d ms" % (Time.get_ticks_msec() - start))
	var player := scene.get_node("玩家") as Node3D
	player.set_physics_process(false)
	scene.get_node("界面").hide()
	var camera := player.get_node("镜头") as Camera3D
	print(root.size, " ", RenderingServer.get_video_adapter_name())
	var day := scene.get_node("昼夜") as DayNight
	day.running = false
	day.date = DayNight.day_of(2026, 7, 15)
	day.preview = 2
	day.hour = 22.0
	day.set_moon(135)  # 固定月相，不同日子测的才好比
	var origin := player.position
	var views := [origin, Vector3(90, 45, 160), origin, origin]
	for index in views.size():
		player.position = views[index]
		camera.rotation.x = [-0.295, -0.55, 1.1, 1.1][index]
		if index == 3: scene.get_node("昼夜").enter_dream()
		await _measure(["院内", "俯瞰", "星空", "梦里星河"][index])
	# 城里：新华广场平视，和从空中看全城
	var travel := scene.get_node("远行") as Travel
	scene.get_node("昼夜").leave_dream()
	travel._shift(true)
	for q in [["新华广场", Vector3(94, 1.8, -87), 0.06], ["俯瞰市区", Vector3(300, 420, 2600), -0.28]]:
		player.global_position = q[1]
		camera.rotation = Vector3(q[2], 0, 0)
		travel._surround(true)
		await _measure(q[0])
	quit()

func _measure(title: String) -> void:
	for i in 60: await RenderingServer.frame_post_draw
	var times := PackedFloat64Array()
	var gpu := 0.0
	var cpu := 0.0
	var within := 0
	var elapsed := 0
	var last := Time.get_ticks_usec()
	var samples := 480 if Engine.max_fps else 150
	for i in samples:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		times.append((now - last) * 0.001)
		elapsed += now - last
		if now - last <= 8333: within += 1
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()) + RenderingServer.get_frame_setup_time_cpu()
		last = now
	times.sort()
	print("平均 %.1f FPS，8.33 ms 内 %.1f%%，渲染 CPU %.2f ms GPU %.2f ms，P99 %.2f ms" % [samples * 1e6 / maxi(1, elapsed), 100.0 * within / samples, cpu / samples, gpu / samples, times[ceili(samples * 0.99) - 1]])
	var args := OS.get_cmdline_user_args()
	if args and args[0] != "限帧":
		root.get_texture().get_image().save_png("res://.godot/%s_%s.png" % [args[0].get_file(), title])
	print("%s 中位 %.2f ms P95 %.2f ms 绘制 %d 图元 %d 阴影图元 %d 显存 %.1f MiB" % [title, times[samples >> 1], times[ceili(samples * 0.95) - 1],
		root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
		root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
