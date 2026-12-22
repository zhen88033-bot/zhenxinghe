extends SceneTree
## 能走进去的写字楼、居民楼的实拍，要开窗口：
##   godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/楼里截图.gd -- [机位名 …]
## 图存到 .godot/楼里截图/。机位名见 run()，不写就全拍。
const Folk := preload("res://脚本/户籍.gd")
const OUT := "res://.godot/楼里截图/"
var world: Travel
var p: Player
var T
var only: Array
var cam := Camera3D.new()

func _initialize() -> void:
	OS.set_environment("DREAM_TEST", "1")
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	run.call_deferred()

func want(title: String) -> bool: return only.is_empty() or title in only

func snap(title: String, from: Vector3, to: Vector3, wait := 25) -> void:
	if not want(title): return
	for i in wait: await physics_frame
	cam.look_at_from_position(from, to)
	cam.current = true
	for i in 8: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT + title + ".png")
	print("拍了 ", title, " 帧 ", snappedf(1000.0 / maxf(1, Engine.get_frames_per_second()), .1), " ms 图元 ", root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME), " 绘制 ", root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))

func put(at: Vector3) -> void:
	p.global_position = at
	p.velocity = Vector3.ZERO
	world.city.follow(at)

func run() -> void:
	only = OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	change_scene_to_file("res://场景/主场景.tscn")
	for i in 20: await physics_frame
	var ui = current_scene.get_node("界面")
	world = ui.travel
	p = ui.player
	T = world.city.tenants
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
	# 挑一栋门前不高架、住户多的写字楼
	var best = null
	var most := 0
	for t in Folk.around(world.city, Vector2(300, 700), 1500, "towers"):
		if best and Folk.flat(best.form.origin).distance_to(t.at) < 1: continue
		var n: int = Folk.roster(world.city, t).homes.size()
		if n > most:
			most = n
			best = t
	print("写字楼 ", Folk.tower_name(world.city, best), " 住得近的户 ", most, " 在 ", best.at)
	var gate := Folk.lobby_step(best)
	put(world.city.to_global(Vector3(gate.x, .2, gate.y)))
	for i in 60: await physics_frame
	var o: Node3D = T.tower
	var g := o.global_transform
	var hz: float = o.hz
	await snap("大门", g * Vector3(-7.5, 1.7, -hz - 5.5), g * Vector3(.6, 2.1, -hz))
	put(g * Vector3(0, .1, -hz + 3))
	await snap("大堂", g * Vector3(-3.2, 1.7, -hz + 1.2), g * Vector3(1.5, 1.4, 0))
	await snap("大堂回看", g * Vector3(-1.0, 1.7, -1.2), g * Vector3(1.0, 1.3, -hz))
	var y: float = o.level(4)
	put(g * Vector3(0, y + .1, -2))
	for i in 40: await physics_frame
	await snap("前台", g * Vector3(-1.3, y + 1.6, -.5), g * Vector3(1.2, y + 1.1, -5))
	await snap("工位", g * Vector3(4.2, y + 1.7, -1.0), g * Vector3(o.tx - 3, y + .9, -o.tz + 2))
	await snap("工位左", g * Vector3(-4.0, y + 1.7, -1.0), g * Vector3(-o.tx + 2, y + .9, -o.tz + 1))
	await snap("经理室", g * Vector3(-4.8, y + 1.7, 3.6), g * Vector3(-o.tx + 2, y + 1, o.tz))
	await snap("俯看", g * Vector3(o.tx - 1, y + 2.8, o.tz - 1), g * Vector3(2, y, -4))
	if want("开会") or want("茶水间"):
		day.hour = 10.4
		for i in 20: await physics_frame
		await snap("开会", g * Vector3(-.7, y + 1.7, -5.2), g * Vector3(.4, y + .9, -o.tz + 1))
		day.hour = 12.2
		for i in 60: await physics_frame
		await snap("茶水间", g * Vector3(-2.6, y + 1.7, o.tz - .7), g * Vector3(1.8, y + 1, 5))
	# 住得近的一个职员的家
	while T._street == null: await physics_frame      # 街上的走格在后台铺
	var who = null
	for n in 40:
		for w in Folk.roster(world.city, best).staff[n % best.storeys]:
			if w.home and T._way(w).size() > 2 and T._way(w).size() and (who == null or w.home.storey > who.home.storey) and w.home.storey < 8: who = w
		if n > best.storeys: break
	print("跟着 ", who.name, " ", who.job, " ", who.home.b.kind, who.home.storey, " 路长 ", T._length(T._way(who)), " ", Folk.address(world.city, who.home.b, who.home.col, who.home.storey))
	day.hour = 21.0
	var door := Folk.doorstep(who.home.b, who.home.col)
	put(world.city.to_global(Vector3(door.x, .2, door.y)))
	for i in 60: await physics_frame
	var s: Node3D = T.house.site
	g = s.global_transform
	var block: Node3D = T.house.block
	await snap("单元门夜", g * Vector3(-3.2, 1.7, block.deep + 6.2), g * Vector3(.4, 2.2, block.deep))
	day.hour = 10.5
	await snap("单元门", g * Vector3(-3.2, 1.7, block.deep + 6.2), g * Vector3(.4, 2.2, block.deep))
	await snap("楼背面", g * Vector3(-6, 1.7, -16), g * Vector3(0, 6, 0))
	put(g * Vector3(-.6, .1, block.deep - 1.5))
	await snap("楼道", g * Vector3(-.75, 1.6, block.deep - .5), g * Vector3(0, 1.2, T.house.plan.d))
	day.hour = 20.2
	for i in 5: await process_frame
	var up: float = (who.home.storey - 1) * block.fh
	put(g * Vector3(0, up + .1, T.house.plan.d + .9))
	for i in 80: await physics_frame
	print("家里 ", T.people.map(func(q): return [q.data.name, q.data.job, q.zone, q.act]))
	await snap("客厅", g * Vector3(.9, up + 1.6, T.house.plan.d - .5), g * Vector3(-.4, up + .8, 0))
	await snap("厨房", g * Vector3(block.h + 1.6, up + 1.6, 3.0), g * Vector3(block.h + 1.4, up + .8, .2))
	unload_current_scene()
	await create_timer(.2).timeout
	quit()
