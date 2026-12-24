extends SceneTree
## 附属医院固定机位截图，顺带量每个机位的绘制次数和帧时间。改前改后各跑一次，要开窗口渲染，不能加 --headless。
## 用法（APPDATA 指到 .godot/test/ 下的空目录，不碰真存档）：
##   godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/医院截图.gd -- 改前 [机位名 …]
## 图存到 .godot/医院截图/<改前或改后>/。
const VIEWS := {
	"外观":[Vector3(20,12,47),Vector3(0,13,0)], "门口":[Vector3(7,1.7,24),Vector3(-1,2.8,10)],
	"院前左":[Vector3(-3,1.7,21),Vector3(-17,2.4,11)], "院前右":[Vector3(4,1.7,21),Vector3(18,2.4,11)], "花园":[Vector3(27.5,1.7,27),Vector3(38,1.4,8)], "监护仪":[Vector3(-11.3,1.6,-7.3),Vector3(-11.6,1.45,-8.5)], "背面":[Vector3(-34,6,-32),Vector3(0,8,-10)],
	"大厅":[Vector3(0,1.65,9.4),Vector3(0,1.6,0)], "挂号台":[Vector3(-1.2,1.65,8.6),Vector3(-6,1.3,3.5)],
	"药房":[Vector3(2.2,1.65,8.8),Vector3(5.6,1.4,3)], "候诊区":[Vector3(9.5,1.65,9),Vector3(18,1,2)],
	"走廊":[Vector3(-22.5,1.65,.4),Vector3(0,1.5,.2)], "二楼回廊":[Vector3(-6,5.6,.2),Vector3(3,3.4,8)], "扶梯":[Vector3(-4.9,1.65,9.4),Vector3(-7.4,2.2,4)], "回望大门":[Vector3(-1,1.65,.6),Vector3(1,1.5,10)],
	"产房":[Vector3(-21,1.6,-1.3),Vector3(-21,1,-7)], "儿科":[Vector3(-15,1.6,-1.3),Vector3(-15,1,-7)],
	"内科":[Vector3(-9,1.6,-1.3),Vector3(-9,1,-7)], "体检室":[Vector3(-3,1.6,-1.3),Vector3(-3,1,-7)],
	"骨科":[Vector3(3,1.6,-1.3),Vector3(3,1,-7)], "急诊外科":[Vector3(9,1.6,-1.3),Vector3(9,1,-7)],
	"手术室":[Vector3(15,1.6,-1.3),Vector3(15,1.2,-7)], "复苏室":[Vector3(21,1.6,-1.3),Vector3(21,1,-7)]}

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		push_error("先把 APPDATA 指到 .godot/test/ 下的空目录")
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	var folder := "res://.godot/医院截图/%s" % (args[0] if args.size() else "改后")
	var only := args.slice(1)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	var ui := current_scene.get_node("界面")
	var h: Node3D = ui.life_story.hospital
	for i in 40: await physics_frame
	ui.day_night.preview = 2
	ui.day_night.hour = 10
	await ui.travel.go(true,h.entry,"附属医院")
	ui.hide()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var camera := Camera3D.new()
	h.add_child(camera)
	camera.make_current()
	var view := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view,true)
	for i in 60: await process_frame
	print("医院节点 %d 个" % h.find_children("*","",true,false).size())
	for title: String in VIEWS:
		if only.size() and not title in only: continue
		camera.position = VIEWS[title][0]
		# 人跟着机位走：室内外的反射、影子都看人在哪
		ui.player.global_position = h.to_global(Vector3(camera.position.x,.12 if camera.position.z<10 else .2,camera.position.z))
		ui.player.velocity = Vector3.ZERO
		camera.look_at(h.to_global(VIEWS[title][1]))
		for i in 12: await process_frame
		var cpu := []
		var gpu := []
		for i in 31:
			await process_frame
			cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(view))
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(view))
		cpu.sort()
		gpu.sort()
		print("%s\t绘制 %d\t三角 %d 万\tCPU %.2f ms\tGPU %.2f ms" % [title,Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)/10000,cpu[15],gpu[15]])
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [folder,title])
	if only.is_empty() or "夜里外观" in only: await _live(ui,h,camera,folder)
	quit()

## 坐到候诊椅上等叫号、跟着「请到这里」走、夜里的大厅
func _live(ui,h: Node3D,camera: Camera3D,folder: String) -> void:
	if not h.has_method("_sit"): return
	var p: Player = ui.player
	p.life.data.visit = {"ill":"骨折","acute":"骨折","dept":"骨科","step":"就诊"}
	p.global_position = h.to_global(Vector3(13.7,.2,5.6))
	for i in 20: await physics_frame
	h._sit(4)
	p.cam.make_current()
	for i in 60: await physics_frame
	await _snap(folder,"坐着")
	camera.make_current()
	h.stand()
	camera.position = Vector3(1.2,1.65,4.6)
	camera.look_at(h.to_global(Vector3(3.2,1.9,-1)))
	await _snap(folder,"指引")
	ui.day_night.hour = 22
	for i in 150: await process_frame
	camera.position = Vector3(0,1.65,9.4)
	camera.look_at(h.to_global(Vector3(0,1.6,0)))
	await _snap(folder,"夜里大厅")
	ui.player.global_position = h.to_global(Vector3(9,.2,30))
	camera.position = Vector3(13,3.2,38)
	camera.look_at(h.to_global(Vector3(-2,7,8)))
	await _snap(folder,"夜里外观")

func _snap(folder: String,title: String) -> void:
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [folder,title])
