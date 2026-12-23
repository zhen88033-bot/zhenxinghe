extends SceneTree
## 市区街上有行人、街车时的帧时间。性能测试.gd 量的是空镜头，这里量玩家站在街边和沿街走。
## 用法（APPDATA 指向 .godot/test/roaming，DREAM_TEST=1）：
## Godot --windowed --resolution 1920x1080 --disable-vsync --audio-driver Dummy --script res://工具/街上性能.gd -- 标签 [拆开]
## 画面按 3840×2160、TAA 渲染。截图存在 .godot/街上性能_标签.png；「拆开」逐项藏掉行人、骑手、影子，看时间花在哪。
var args := OS.get_cmdline_user_args()
var tag: String = args[0] if args else "现在"
var travel: Travel

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	OS.set_environment("DREAM_BENCHMARK","1")
	run.call_deferred()

func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		print("请把 APPDATA 指向 .godot/test/roaming 再跑，免得碰到真存档")
		quit(2)
		return
	seed(120)
	var begin := Time.get_ticks_msec()
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui = current_scene.get_node("界面")
	ui.settings._apply_display(false,false)
	Engine.max_fps = 0
	root.scaling_3d_scale = 2.0
	root.use_taa = true
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	var day: DayNight = ui.day_night
	day.running = false
	day.date = DayNight.day_of(2026,7,15)
	day.preview = 2
	day.hour = 17.5
	travel = current_scene.get_node("远行")
	travel.arrange(true)
	var player := travel.player
	player.set_physics_process(false)
	travel._shift(true)
	var city := travel.city
	var street = travel.find_child("街上",true,false)
	var cam := player.get_node("镜头") as Camera3D
	player.global_position = city.to_global(Vector3(94,1.2,-87))
	for i in 90: await process_frame
	# 站到离人最多的地方，新旧版本种子一样，看的是同一条街
	print("%s 进城 %d ms，行人 %d 骑手 %d 车 %d" % [tag,Time.get_ticks_msec()-begin,shown(street.people),shown(street.riders),shown(street.cars)])
	var views := [["站街边一",0.0],["站街边二",PI/2],["站街边三",PI],["站街边四",-PI/2]]
	if "拆开" in args: views = [views[3]]  # 只看最重的方向
	for q in views:
		player.rotation.y = q[1]
		cam.rotation = Vector3(-.05,0,0)
		await measure(q[0],60)
		if q[1]==0.0: root.get_texture().get_image().save_png("res://.godot/街上性能_%s.png" % tag)
	if "拆开" in args:
		await measure("原样",60)
		for a in street.people: a.process_mode = Node.PROCESS_MODE_DISABLED
		for a in street.riders: a.process_mode = Node.PROCESS_MODE_DISABLED
		await measure("人的骨骼不更新",60)
		for pool in [street.people,street.riders]:
			for a in pool:
				for g in a.find_children("*","GeometryInstance3D",true,false): g.cast_shadow = 0
		await measure("人不投影",60)
		for pool in [street.people,street.riders]:
			for a in pool:
				for g in a.find_children("*","GeometryInstance3D",true,false): g.layers = 0
		await measure("藏掉人",60)
		street.set_process(false)
		street.set_physics_process(false)
		await measure("停掉街上脚本",60)
		root.scaling_3d_scale = 1.0
		await measure("降到1080",60)
	else:
		player.rotation.y = -PI/2
		await measure("沿街走",400,func(i): player.global_position = city.to_global(Vector3(94+i*.09,1.2,-87)))
	quit()

func shown(pool: Array) -> int:
	return pool.filter(func(a): return a.visible).size()

func measure(title: String, count: int, act := Callable()) -> void:
	for i in 15: await RenderingServer.frame_post_draw
	var times := PackedFloat64Array()
	var sum := [0.0,0.0,0.0,0.0]
	var last := Time.get_ticks_usec()
	for i in count:
		if act: act.call(i)
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		times.append((now-last)*.001)
		last = now
		var view := root.get_viewport_rid()
		sum[0] += Performance.get_monitor(Performance.TIME_PROCESS)*1000
		sum[1] += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000
		sum[2] += RenderingServer.viewport_get_measured_render_time_cpu(view)+RenderingServer.get_frame_setup_time_cpu()
		sum[3] += RenderingServer.viewport_get_measured_render_time_gpu(view)
	times.sort()
	var info := func(type, what): return root.get_render_info(type,what)
	print("%s %s 中位 %.1f P95 %.1f 最长 %.1f ms | 脚本 %.1f 物理 %.1f 渲染CPU %.1f GPU %.1f | 绘制 %d+%d 图元 %d+%d 万" % [tag,title,times[count/2],times[int(count*.95)],times[-1],
		sum[0]/count,sum[1]/count,sum[2]/count,sum[3]/count,
		info.call(0,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),info.call(1,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		info.call(0,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)/10000,info.call(1,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)/10000])
