extends SceneTree
## 在实际渲染器下运行。固定窗口大小并关闭垂直同步，见说明.md。

func _initialize() -> void:
	OS.set_environment("DREAM_TEST", "1")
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
	var origin := player.position
	var views := [origin, Vector3(90, 45, 160), origin, origin]
	for index in views.size():
		player.position = views[index]
		camera.rotation.x = [-0.295, -0.55, 1.1, 1.1][index]
		if index == 3: scene.get_node("昼夜").enter_dream()
		for i in 60:
			await RenderingServer.frame_post_draw
		var times := PackedFloat64Array()
		var last := Time.get_ticks_usec()
		for i in 150:
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			times.append((now - last) * 0.001)
			last = now
		times.sort()
		print("%s 中位 %.2f ms P95 %.2f ms 绘制 %d 图元 %d 阴影图元 %d 显存 %.1f MiB" % [
			["院内", "俯瞰", "星空", "梦里星河"][index], times[75], times[142],
			root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
			root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
			root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	quit()
