extends SceneTree
## 真跑起来能不能稳在帧率上限：读隔离目录里的设置和存档，自动稳帧开着，在存档处和市区街上走，打印帧时间分布。
## 用法（APPDATA 指向 .godot/test/ 下放了存档副本的目录，DREAM_TEST=1，DREAM_STEADY=1）：
## Godot --windowed --resolution 3840x2160 --disable-vsync --audio-driver Dummy --script res://工具/稳帧测试.gd -- [标签，写了就存图到 .godot/]
## 窗口被挡住、不在前台时 Windows 会把进程压到省电核心，数字会差一大截。
const Saves := preload("res://脚本/存档.gd")

var args := OS.get_cmdline_user_args()

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	OS.set_environment("DREAM_STEADY","1")
	run.call_deferred()

func key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)

func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		print("请把 APPDATA 指向 .godot/test 下的目录再跑，免得碰到真存档")
		quit(2)
		return
	seed(120)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var travel := current_scene.get_node("远行") as Travel
	var player := travel.player
	if Saves.has_save(): Saves.restore(current_scene,current_scene.get_node("枕河"),travel)
	travel.day_night.date = DayNight.day_of(2026,7,15)
	travel.day_night.preview = 2
	travel.day_night.hour = 10.0
	print("窗口 %v 上限 %d" % [root.size,Engine.max_fps])
	await wait(3)
	await measure("存档处",5)
	if player.riding: player.riding.leave()
	await wait(.5)
	travel.arrange(true)
	for q in [["广场",Vector3(94,1.2,-87),-PI/2],["广场反向",Vector3(94,1.2,-87),PI/2],["街边",Vector3(94,1.2,-87),PI]]:
		player.global_position = travel.city.to_global(q[1])
		player.velocity = Vector3.ZERO
		player.look_to(q[2],-.05)
		await wait(5)
		if args: root.get_texture().get_image().save_png("res://.godot/稳帧_%s_%s.png" % [args[0],q[0]])
		key(KEY_W,true)
		await measure(q[0]+"走路",5)
		key(KEY_W,false)
	travel.day_night.running = false
	travel.day_night.hour = 21.0
	await wait(4)
	key(KEY_W,true)
	await measure("夜里走路",5)
	key(KEY_W,false)
	quit()

func wait(seconds: float) -> void:
	var until := Time.get_ticks_msec()+seconds*1000
	while Time.get_ticks_msec()<until: await process_frame

func measure(title: String, seconds: float) -> void:
	var times := PackedFloat64Array()
	var gpu := 0.0
	var cpu := 0.0
	var steps := Engine.get_physics_frames()
	var view := root.get_viewport_rid()
	var last := Time.get_ticks_usec()
	var from := last
	while last-from<seconds*1e6:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		times.append((now-last)*.001)
		last = now
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(view)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(view)+RenderingServer.get_frame_setup_time_cpu()
	var n := times.size()
	times.sort()
	var worst := 0.0
	for i in range(int(n*.99),n): worst += times[i]
	print("%s 平均 %.0f 帧 | 中位 %.2f P95 %.2f P99 %.2f 最长 %.1f ms | 最慢百分之一 %.0f 帧 | 显卡 %.1f 渲染CPU %.1f | 比例 %.2f 物理 %d 步/秒" % [title,n*1e6/(last-from),
		times[n/2],times[int(n*.95)],times[int(n*.99)],times[-1],1000.0*(n-int(n*.99))/worst,gpu/n,cpu/n,root.scaling_3d_scale,(Engine.get_physics_frames()-steps)*1e6/(last-from)])
