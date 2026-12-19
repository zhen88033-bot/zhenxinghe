extends SceneTree
## 在实际渲染器下运行。固定窗口大小并关闭垂直同步，见说明.md。

func _initialize() -> void:
	OS.set_environment("DREAM_TEST", "1")
	OS.set_environment("DREAM_BENCHMARK", "1")
	_run.call_deferred()

func _run() -> void:
	var start := Time.get_ticks_msec()
	var scene := load("res://场景/主场景.tscn").instantiate() as Node3D
	root.add_child(scene)
	print("加载及实例化 %d ms" % (Time.get_ticks_msec() - start))
	var player := scene.get_node("玩家") as Node3D
	player.set_physics_process(false)
	scene.get_node("界面").hide()
	var camera := player.get_node("镜头") as Camera3D
	print(root.size, " ", RenderingServer.get_video_adapter_name())
	var day := scene.get_node("昼夜") as DayNight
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
	var last := Time.get_ticks_usec()
	for i in 150:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		times.append((now - last) * 0.001)
		last = now
	times.sort()
	print("%s 中位 %.2f ms P95 %.2f ms 绘制 %d 图元 %d 阴影图元 %d 显存 %.1f MiB" % [title, times[75], times[142],
		root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
		root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
