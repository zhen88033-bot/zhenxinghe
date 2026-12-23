extends "res://工具/住宅测试.gd"
## 居民楼内景的固定机位实拍，改前改后各跑一遍好做对比。要开窗口，先设 DREAM_TEST=1：
##   godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/居民楼对比.gd -- 改前 板楼
## 图存到 .godot/居民楼对比/<标签>/。类别写 板楼 或 高层，后面带个数字挑家境（板楼0 清贫、板楼2 宽裕，不写是中等），几份可以同时跑；后面还能写机位名，只拍那几张。

func _initialize() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	super()

func run() -> void:
	create_timer(240).timeout.connect(quit)
	var args := OS.get_cmdline_user_args()
	var kind: String = args[1].left(2)
	var wealth := int(args[1].substr(2)) if args[1].length() > 2 else 1
	var only := args.slice(2)
	var out := "res://.godot/居民楼对比/%s/" % args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	change_scene_to_file("res://场景/主场景.tscn")
	await frames(30)
	ui = current_scene.get_node("界面")
	life = ui.life_story
	world = ui.travel
	p = ui.player
	var day: DayNight = world.day_night
	day.running = false
	day.set_season(1)
	day.preview = 2
	day.date = 20804
	day.hour = 10.5
	await world.go(true, world.city.get_node("进城的地方"))
	var st := {}
	for i in 600:
		st = born(i)
		if st.home.kind == kind and st.home.bays >= 3 and st.home.floor in [2, 3, 4, 5] and st.wealth == wealth: break
	var r = Home.new()
	r.build(Home.describe(st, world.city), world.city)
	r.clock_day = day
	r.restore_controls(st)
	world.city.add_child(r)
	p.global_position = r.entry.global_position
	p.velocity = Vector3.ZERO
	world._rebase(world._base_for(world.city.to_local(p.global_position)))
	world.city.follow(p.global_position)
	p.set_physics_process(false)
	ui.hide()
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	for i in 80:
		await process_frame
	print("样本 ", kind, " ", r.plan.kind, " 层 ", st.home.floor, " 开间 ", st.home.bays, " 建造毫秒 ", r.get_meta("build_us") / 1000.0)
	var cam := Camera3D.new()
	r.add_child(cam)
	cam.fov = 74
	cam.near = .03
	var b: Vector2 = r._bay_x(-1)
	var k: Vector2 = r._bay_x(1)
	var d: float = r.plan.d
	var o = r.block
	var low: float = -(st.home.floor - 1) * o.fh     # 一楼地面
	var X: float = o.h - .1
	var zl: float = d + .12
	var zs: float = o.deep - o.RUN - o.MID
	var views := [
		["客厅", Vector3(.6, 1.5, 4.4), Vector3(-.3, .95, 1.0), 10.5],
		["客厅回看", Vector3(-.5, 1.5, 1.35), Vector3(.35, 1.1, d), 10.5],
		["客厅夜", Vector3(.6, 1.5, 4.4), Vector3(-.3, .95, 1.0), 20.5],
		["卧室", Vector3(b.y - .35, 1.55, 3.2), Vector3(b.y - 1.8, .75, .9), 10.5],
		["厨房", Vector3(k.x + .24, 1.6, 3.2), Vector3(k.y - 1.0, .95, 1.1), 10.5],
		["卫浴", Vector3(k.x + .45, 1.6, 3.75), Vector3(k.x + 1.25, .85, d - .2), 10.5],
		["一楼楼道", Vector3(-.75, low + 1.6, o.deep - .35), Vector3(-.2, low + 1.15, zl), 10.5],
		["楼上楼道", Vector3(-X + .35, 1.6, o.deep - .5), Vector3(.35, 1.05, zl), 10.5],
		["楼梯", Vector3(-X + .5, 1.6, zl + .35), Vector3(X - .6, 1.15, o.deep), 10.5],
		["楼梯往上", Vector3(X - .5, 1.45, zs - .55), Vector3(X - .45, 2.3, o.deep), 10.5],
		["楼道夜", Vector3(-X + .5, 1.6, zl + .35), Vector3(X - .6, 1.15, o.deep), 21.5],
	]
	var meal: Vector3 = r.spots["饭桌0"].look
	var stove: Vector3 = r.spots["灶台"].look
	views.append_array([
		["近看沙发", Vector3(-.35, 1.15, 2.05), Vector3(.45, .55, .6), 10.5],
		["近看电视柜", Vector3(-.35, 1.15, 2.75), Vector3(-X, .65, 2.0), 10.5],
		["近看门厅", Vector3(-.35, 1.45, d - 1.75), Vector3(.75, .8, d), 10.5],
		["近看床头", Vector3(b.x + 2.3, 1.15, 1.75), Vector3(b.x + .7, .6, .45), 10.5],
		["近看饭桌", meal + Vector3(-.75, .6, .75), meal + Vector3(0, -.12, 0), 10.5],
		["近看灶台", stove + Vector3(-.95, .65, -.5), stove + Vector3(.05, .05, 0), 10.5],
		["近看洗手台", Vector3(k.x + 1.05, 1.5, d - 1.2), Vector3(k.x + .4, .85, d - .1), 10.5],
		["近看马桶", Vector3(k.x + 1.15, 1.3, d - 1.45), Vector3(minf(k.y, k.x + 2.4) - .5, .4, d - .3), 10.5],
		["近看家门", Vector3(.55, 1.5, zl + 1.35), Vector3(-X, 1.1, zl + .6), 10.5],
	])
	if kind == "高层": views.append(["电梯厅", Vector3(X - .5, 1.6, zl + .4), Vector3(o.cw + .3, 1.2, zl + o.LOBBY), 10.5])
	for v in views:
		if not only.is_empty() and not v[0] in only: continue
		day.hour = v[3]
		p.global_position = r.to_global(v[1] - Vector3(0, 1.5, 0))
		cam.position = v[1]
		cam.look_at(r.to_global(v[2]))
		cam.current = true
		var gpu := []
		for i in 24:
			await process_frame
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
		gpu.sort()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out + args[1] + v[0] + ".png")
		print("拍了 ", v[0], " 显卡毫秒 ", snappedf(gpu[12], .1), " 图元 ", root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME), " 绘制 ", root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
	r.close()
	r.queue_free()
	await process_frame
	quit()
