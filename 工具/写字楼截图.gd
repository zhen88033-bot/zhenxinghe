extends SceneTree
## 写字楼里外的实拍，改前改后用同一套机位，好并排对比。要开窗口，先设 DREAM_TEST=1、APPDATA 指到空目录：
##   godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/写字楼截图.gd -- 改后 [机位名 …]
## 机位名还可以写 楼下、楼上，各拍一半，两个进程同时跑更快。图存到 .godot/写字楼截图/<第一个参数>/，机位名不写就全拍。
const Folk := preload("res://脚本/户籍.gd")
var out := ""
var world: Travel
var p: Player
var only: Array
var half := "楼下"
var cam := Camera3D.new()

func _initialize() -> void:
	OS.set_environment("DREAM_TEST", "1")
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	run.call_deferred()

func snap(title: String, from: Vector3, to: Vector3) -> void:
	if not only.is_empty() and title not in only and half not in only: return
	cam.look_at_from_position(from, to)
	cam.current = true
	for i in 14: await physics_frame
	for i in 6: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + title + ".png")
	var rid := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var gpu := 0.0
	for i in 8:
		await RenderingServer.frame_post_draw
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid) / 8
	print("拍了 ", title, "  显卡 ", snappedf(gpu, .1), " ms  图元 ", root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME), "  绘制 ", root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))

func put(at: Vector3) -> void:
	p.global_position = at
	p.velocity = Vector3.ZERO
	world.city.follow(at)

func run() -> void:
	only = OS.get_cmdline_user_args()
	out = "res://.godot/写字楼截图/%s/" % (only.pop_front() if only.size() else "改后")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	change_scene_to_file("res://场景/主场景.tscn")
	for i in 20: await physics_frame
	var ui = current_scene.get_node("界面")
	world = ui.travel
	p = ui.player
	ui.hide()
	current_scene.add_child(cam)
	cam.fov = 70
	cam.far = 9000
	var day: DayNight = world.day_night
	day.running = false
	day.set_season(1)
	day.preview = 2
	day.date = 20804        # 星期四
	day.hour = 10.5
	world.arrange(true)
	p.set_physics_process(false)
	var best = null
	var most := 0
	for t in Folk.around(world.city, Vector2(300, 700), 1500, "towers"):
		if best and Folk.flat(best.form.origin).distance_to(t.at) < 1: continue
		var n: int = Folk.roster(world.city, t).homes.size()
		if n > most:
			most = n
			best = t
	var gate := Folk.lobby_step(best)
	put(world.city.to_global(Vector3(gate.x, .2, gate.y)))
	for i in 90: await physics_frame
	var o: Node3D = world.city.tenants.tower
	var g := o.global_transform
	var hz: float = o.hz
	print(Folk.tower_name(world.city, best), " 裙楼 ", best.low.size, " 塔楼 ", best.high.size, " 层 ", best.storeys, " 层高 ", o.fh, " 大堂宽 ", o.wide)
	await snap("外观", g * Vector3(-20, 1.7, -hz - 32), g * Vector3(0, 16, -hz))
	await snap("楼顶", g * Vector3(-46, 1.7, -hz - 74), g * Vector3(0, best.low.size.y + best.high.size.y * .62, -hz))
	await snap("楼顶近看", g * Vector3(-16, best.low.size.y + best.high.size.y + 1, -hz - 34), g * Vector3(0, best.low.size.y + best.high.size.y, 0))
	await snap("大门", g * Vector3(-7.5, 1.7, -hz - 5.5), g * Vector3(.6, 2.1, -hz))
	day.hour = 20.5
	await snap("大门夜", g * Vector3(-7.5, 1.7, -hz - 5.5), g * Vector3(.6, 2.1, -hz))
	put(g * Vector3(0, .1, -hz + 3))
	for i in 40: await RenderingServer.frame_post_draw      # 钟一拨，屋里的反射要重拍几帧
	await snap("大堂夜", g * Vector3(-3.2, 1.7, -hz + 1.2), g * Vector3(1.5, 1.4, 0))
	day.hour = 10.5
	await snap("大堂", g * Vector3(-3.2, 1.7, -hz + 1.2), g * Vector3(1.5, 1.4, 0))
	await snap("大堂回看", g * Vector3(-1.0, 1.7, -1.2), g * Vector3(1.0, 1.3, -hz))
	await snap("前台近看", g * Vector3(-.6, 1.6, -hz + 3.4), g * Vector3(o.wide / 2 - 1, 1.1, -hz + 5.2))
	half = "楼上"
	var y: float = o.level(4)
	put(g * Vector3(0, y + .1, -2))
	for i in 60: await physics_frame
	await snap("前台", g * Vector3(-1.3, y + 1.6, -.5), g * Vector3(1.2, y + 1.1, -5))
	await snap("工位", g * Vector3(4.2, y + 1.7, -1.0), g * Vector3(o.tx - 3, y + .9, -o.tz + 2))
	await snap("工位左", g * Vector3(-4.0, y + 1.7, -1.0), g * Vector3(-o.tx + 2, y + .9, -o.tz + 1))
	await snap("工位近看", g * Vector3(5.0, y + 1.5, -o.tz + 4.2), g * Vector3(7.0, y + .8, -o.tz + 2.0))
	await snap("经理室", g * Vector3(-4.8, y + 1.7, 3.6), g * Vector3(-o.tx + 2, y + 1, o.tz))
	await snap("俯看", g * Vector3(o.tx - 1, y + 2.8, o.tz - 1), g * Vector3(2, y, -4))
	await snap("右后角", g * Vector3(4.2, y + 1.7, 2.6), g * Vector3(o.tx - 1.5, y + .7, o.tz - .5))
	await snap("开会", g * Vector3(-.7, y + 1.7, -5.2), g * Vector3(.4, y + .9, -o.tz + 1))
	await snap("电话亭", g * Vector3(5.0, y + 1.7, o.tz - .6), g * Vector3(8.2, y + 1.1, o.tz - 5.4))
	if "live" in o:      # 站在一个正忙着的人侧后方看他的屏
		for q in o.live.sheets:
			if q.kind < 3 and q.get("to", 0.0) == 1.0:
				var side: float = signf(q.seat.z - q.xf.origin.z)
				await snap("屏幕", g * (q.seat + Vector3(.75, 1.5, side * .45)), g * (q.xf.origin + Vector3(-.35, -.02, 0)))
				break
	day.hour = 12.2
	for i in 60: await physics_frame
	await snap("茶水间", g * Vector3(-2.6, y + 1.7, o.tz - .7), g * Vector3(1.8, y + 1, 5))
	day.hour = 20.5
	for i in 60: await physics_frame
	await snap("工位夜", g * Vector3(4.2, y + 1.7, -1.0), g * Vector3(o.tx - 3, y + .9, -o.tz + 2))
	if only.is_empty() or "耗时" in only or half in only:
		var spent := []
		for n in [6, 7, 8, 9, 10]:
			var t := Time.get_ticks_usec()
			o.furnish(n)
			spent.append((Time.get_ticks_usec() - t) / 1000.0)
			while "_later" in o and o._later:      # 分到后几帧的，单帧也算
				t = Time.get_ticks_usec()
				o._process(0.0)
				spent.append((Time.get_ticks_usec() - t) / 1000.0)
			await process_frame
		spent.sort()
		print("拍了 换一层，单帧最多 ", snappedf(spent[-1], .1), " 毫秒，合计平均 ", snappedf(spent.reduce(func(a, b): return a + b) / 5, .1))
	unload_current_scene()
	await create_timer(.2).timeout
	quit()
