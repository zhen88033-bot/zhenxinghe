extends SceneTree
## 星河高级中学的固定机位截图，改前改后各拍一次方便对比。要开窗口渲染，不能加 --headless；不锁鼠标、不开全屏。
## 用法（APPDATA 指向 .godot/test/ 下的空目录，DREAM_TEST=1）：
## Godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/高中截图.gd -- 改前 [只拍名字里带这几个字的，逗号隔开]
## 图存到 .godot/高中截图/<第一个参数>/，同时打印每个机位的面数、批次和显卡耗时。
var out := "res://.godot/高中截图/%s/"
var cam := Camera3D.new()
var travel: Travel

## 名字、钟点、站在哪、看哪、视角。坐标是学校自己的：+X 沿街向东，+Z 进校
const VIEWS := [
	["校门", 9.5, Vector3(214,1.7,-15), Vector3(206,4.5,20), 66],
	["前院", 9.5, Vector3(206,1.75,14), Vector3(222,7,77), 66],
	["前院西", 16.5, Vector3(188,1.75,36), Vector3(250,8,60), 66],
	["钟楼", 16.5, Vector3(232,1.75,8), Vector3(246,13,27), 70],
	["教学楼近", 9.5, Vector3(196,1.75,62), Vector3(182,6,77), 72],
	["走廊", 10.0, Vector3(244,5.3,79.2), Vector3(205,4.9,78.6), 68],
	["教室", 10.0, Vector3(250.6,5.5,83), Vector3(243,4.7,87.5), 74],
	["科创中心", 10.0, Vector3(206,1.75,105), Vector3(221,7,125), 72],
	["中庭", 10.0, Vector3(192,1.75,146), Vector3(246,5,176), 70],
	["花园", 16.0, Vector3(170,1.75,199), Vector3(236,2,204), 68],
	["操场", 16.0, Vector3(104,2.4,104), Vector3(30,1,170), 66],
	["篮球场", 16.0, Vector3(108,1.75,18), Vector3(40,1.5,44), 66],
	["篮球馆", 10.0, Vector3(150,9.4,170), Vector3(128,9.2,120), 72],
	["食堂", 12.0, Vector3(310,2.0,259.6), Vector3(284,2.6,268), 74],
	["礼堂", 10.0, Vector3(228,2.2,257), Vector3(182,4,257), 70],
	["俯瞰", 9.5, Vector3(330,95,-50), Vector3(180,0,120), 58],
	["俯瞰西", 16.0, Vector3(-30,70,20), Vector3(110,0,150), 58],
	["夜前院", 20.2, Vector3(206,1.75,14), Vector3(222,7,77), 66],
	["夜操场", 20.2, Vector3(104,2.4,104), Vector3(30,1,170), 66],
	["夜花园", 20.2, Vector3(170,1.75,199), Vector3(236,2,204), 68],
	["荷花池", 10.0, Vector3(233,1.75,206.5), Vector3(249,0.6,196), 66],
	["菜园", 10.0, Vector3(279,1.9,168), Vector3(300,0.5,160), 70],
	["旗台", 9.5, Vector3(214,1.75,30), Vector3(204,3.4,46), 66],
	["夜科创", 20.2, Vector3(206,1.75,105), Vector3(221,7,125), 72],
	["夜教室", 20.2, Vector3(250.6,5.5,83), Vector3(243,4.7,87.5), 74],
	["夜俯瞰", 20.2, Vector3(330,95,-50), Vector3(180,0,120), 58],
	["夜校门", 20.2, Vector3(214,1.7,-15), Vector3(206,4.5,20), 66],
]

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		print("请把 APPDATA 指向 .godot/test/ 下的空目录再跑")
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	out = out % (args[0] if args else "现在")
	var only: PackedStringArray = args[1].split(",") if args.size()>1 else PackedStringArray()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var t := Time.get_ticks_msec()
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	print("进场 ",Time.get_ticks_msec()-t," 毫秒")
	var ui := current_scene.get_node("界面")
	travel = ui.travel
	travel.day_night.running = false
	travel.player.set_physics_process(false)
	travel.arrange(true)
	travel.day_night.date = travel.day_night.day_of(2026,9,8)
	ui.hide()
	current_scene.add_child(cam)
	cam.far = 4000
	cam.current = true
	var school: Node3D = travel.city.get_node("星河高级中学")
	var view := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view,true)
	for q in VIEWS:
		if only and not Array(only).any(func(w): return w in q[0]): continue
		travel.day_night.hour = q[1]
		travel.player.global_position = school.to_global(Vector3(q[2].x,minf(q[2].y,18),q[2].z))+Vector3.DOWN*1.6
		travel.player.visible = false
		cam.global_position = school.to_global(q[2])
		cam.look_at(school.to_global(q[3]))
		cam.fov = q[4]
		for i in 40: await physics_frame
		for i in 20: await process_frame
		var gpu := []
		for i in 40:
			await process_frame
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(view))
		gpu.sort()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out+q[0]+".png")
		print("%s 面数 %d 批次 %d 显卡 %.1f ms" % [q[0],Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),gpu[20]])
	quit()
