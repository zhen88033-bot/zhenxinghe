extends SceneTree
## 小学教室坐满 50 人时的帧时间，和课间操的操场。
## 用法（APPDATA 指向 .godot/test/roaming，DREAM_TEST=1）：
## Godot --windowed --resolution 1152x648 --disable-vsync --audio-driver Dummy --script res://工具/小学性能.gd -- 标签
## 截图存在 .godot/人生截图/性能_标签_*.png。后面加「近看」只拍同学的正脸，男女各两个，新旧模样各一张；加「拆开」会分别藏掉同学、关掉阴影，看时间花在哪。
const Story := preload("res://脚本/人生档案.gd")
const Saves := preload("res://脚本/存档.gd")
var ui
var life
var p: Player
var args := OS.get_cmdline_user_args()
var tag: String = args[0] if args else "现在"

func _initialize() -> void:
	OS.set_environment("DREAM_TEST", "1")
	run.call_deferred()

func frames(n: int) -> void:
	for i in n: await physics_frame

func run() -> void:
	if not OS.get_user_data_dir().replace("\\", "/").contains("/.godot/test/"):
		print("请把 APPDATA 指向 .godot/test/roaming 再跑，免得碰到真存档")
		quit(2)
		return
	seed(7)
	Saves.fresh_life = true
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	ui = current_scene.get_node("界面")
	p = ui.player
	life = ui.life_story
	for i in 900:
		if life.active() and not p.locked: break
		await physics_frame
	await frames(60)
	var s: Dictionary = life.s
	var day: DayNight = ui.day_night
	day.date = 20710
	while not Story.school_day(day.date) or not life.schoolday.monday(): day.date += 1
	s.seed = 43210
	s.born = day.date - int(7.3 * 365.25)
	s.last = day.date - 1
	day.hour = 6.5
	life._restored()
	await frames(12)
	await life.go_school()
	await frames(10)
	var small: Node3D = life.classroom
	var at: Vector3 = small.seats[small.my_seat]
	p.global_position = small.room.to_global(Vector3(at.x + 0.6, 0.3, at.z + 0.95))
	day.hour = 7.4
	var start := Time.get_ticks_msec()
	var worst := 0
	for i in 200:
		var t := Time.get_ticks_msec()
		await process_frame
		worst = maxi(worst, Time.get_ticks_msec() - t)
		if not small.mates.is_empty(): break
	print("%s 全班 %d 人摆出来，最长一帧 %d ms，共 %d ms" % [tag, small.mates.size(), worst, Time.get_ticks_msec() - start])
	small.sit()
	await frames(90)
	day.hour = 7.999
	await frames(30)
	await hitch("上课铃", func(): day.hour = 8.001)
	day.hour = 8.05
	await frames(200)
	if "近看" in args:
		ui.hide()
		small.ui.hide()
		await closeup("课堂",small,1.0)
		small.stand_up()
		day.hour = 9.52
		await frames(60)
		await closeup("课间",small,1.7)
		quit()
		return
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	await measure("上课")
	if "拆开" in args:
		for m in small.mates: m[0].process_mode = Node.PROCESS_MODE_DISABLED
		var shown: Array = small.mates.duplicate()
		small.set_process(false)
		await measure("停掉教室脚本", false)
		for i in range(17, shown.size()): shown[i][0].hide()
		await measure("只剩 17 个同学", false)
		for m in shown: m[0].hide()
		await measure("没有同学", false)
		for m in shown:
			m[0].show()
			for g in m[0].find_children("*", "GeometryInstance3D", true, false): g.cast_shadow = 0
		await measure("同学不投影", false)
		small.room.get_parent().hide()
		await measure("藏掉整个教室节点", false)
		quit()
		return
	small.stand_up()
	day.hour = 9.52
	await frames(60)
	var lens := Camera3D.new()
	life.schoolday.sites.yard.add_child(lens)
	lens.position = Vector3(-24, 1.7, 0)
	lens.look_at(small.mates[20][0].global_position + Vector3.UP)
	lens.current = true
	await frames(60)
	await measure("课间操")
	quit()

## 贴近几个同学拍正脸，原来的模样和底模的模样在同一个位置各拍一张
func closeup(title: String, small, away: float) -> void:
	var all: Array = small.mates.filter(func(m): return m[0].modern).map(func(m): return m[0])
	var boys: Array = all.filter(func(a): return a.male)
	var girls: Array = all.filter(func(a): return not a.male)
	var lens := Camera3D.new()
	current_scene.add_child(lens)
	lens.fov = 45
	lens.current = true
	for i in 4:
		var pick := girls if i < 2 else boys
		if pick.is_empty(): continue
		var a: Node3D = pick[[2,9][i%2]%pick.size()]
		var face: Vector3 = a.to_global(Vector3(0,1.45,0))
		var ahead := -a.global_basis.z.normalized()
		lens.global_position = face+ahead.rotated(Vector3.UP,.45)*away+Vector3.UP*.12
		lens.look_at(face-Vector3.UP*.10*away)
		for old in [false,true]:
			for g in all:
				for m: MeshInstance3D in g.find_children("*","MeshInstance3D",true,false):
					if m.owner == null: m.layers = 1 if old else 0
				g.get_children().filter(func(c): return c.get("bones") != null)[0].scale = Vector3.ONE*(.0001 if old else 1.0)
			await frames(12)
			root.get_texture().get_image().save_png("res://.godot/人生截图/近看_%s%d%s.png" % [title,i,"旧" if old else "新"])
	lens.free()

## 做一件事以后 60 帧里最长的一帧
func hitch(title: String, act: Callable) -> void:
	act.call()
	var worst := 0
	for i in 60:
		var t := Time.get_ticks_usec()
		await process_frame
		worst = maxi(worst, Time.get_ticks_usec() - t)
	print("%s %s 最长一帧 %.1f ms" % [tag, title, worst * 0.001])

func measure(title: String, photo := true) -> void:
	for i in 40: await RenderingServer.frame_post_draw
	var times := PackedFloat64Array()
	var cpu := 0.0
	var gpu := 0.0
	var script := 0.0
	var last := Time.get_ticks_usec()
	for i in 200:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		times.append((now - last) * 0.001)
		last = now
		var view := root.get_viewport_rid()
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(view) + RenderingServer.get_frame_setup_time_cpu()
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(view)
		script += Performance.get_monitor(Performance.TIME_PROCESS) * 1000
	times.sort()
	var info := func(type, what): return root.get_render_info(type, what)
	print("%s %s 中位 %.2f ms P95 %.2f ms 脚本 %.2f 渲染CPU %.2f GPU %.2f 绘制 %d 阴影绘制 %d 图元 %d 阴影图元 %d" % [tag, title, times[100], times[190], script / 200, cpu / 200, gpu / 200,
		info.call(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		info.call(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		info.call(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
		info.call(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)])
	if photo:
		DirAccess.make_dir_recursive_absolute("res://.godot/人生截图")
		root.get_texture().get_image().save_png("res://.godot/人生截图/性能_%s_%s.png" % [tag, title])
