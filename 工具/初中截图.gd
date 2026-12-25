extends SceneTree
## 星河中学和各片初中的固定机位截图，改前改后各拍一次方便对比。要开窗口渲染，不能加 --headless；不锁鼠标、不开全屏。
## 用法（APPDATA 指向 .godot/test/ 下的空目录，DREAM_TEST=1）：
## Godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/初中截图.gd -- 改前 [星河|各片] [只拍名字里带这几个字的]
## 图存到 .godot/初中截图/<第一个参数>/。
var out := "res://.godot/初中截图/%s/"
var cam := Camera3D.new()
var travel

## 名字、钟点、站在哪、看哪、视角。坐标是星河中学的
const VIEWS := [
	["校门", 9.5, Vector3(9,1.7,24), Vector3(-1.5,6.5,-8), 62],
	["前院", 9.5, Vector3(15,1.75,-20), Vector3(-6,6.5,-56), 66],
	["前院西", 16.5, Vector3(-24,1.75,-22), Vector3(12,6,-56), 66],
	["走廊", 10.0, Vector3(9,3.15,-73), Vector3(-20,2.9,-72.4), 66],
	["教室", 10.0, Vector3(18.4,3.35,-84.6), Vector3(12.2,2.5,-77), 70],
	["中庭", 10.0, Vector3(-27,1.75,-104), Vector3(8,4.5,-92), 68],
	["操场", 16.5, Vector3(-12,2.0,-168), Vector3(22,2.5,-232), 66],
	["体育馆", 10.0, Vector3(-20.5,1.85,-201), Vector3(-34,3.2,-240), 72],
	["俯瞰", 9.5, Vector3(100,72,40), Vector3(-4,0,-110), 55],
	["夜前院", 20.2, Vector3(15,1.75,-20), Vector3(-6,6.5,-56), 66],
	["夜操场", 20.2, Vector3(-12,2.0,-168), Vector3(22,2.5,-232), 66],
]

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func shot(title: String, wait := 20) -> void:
	for i in wait: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out+title+".png")
	print(title," 面数 ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)," 批次 ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))

func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		print("请把 APPDATA 指向 .godot/test/ 下的空目录再跑")
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	out = out % (args[0] if args else "现在")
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
	var only: String = args[2] if args.size()>2 else ""
	if args.size()>1 and args[1]=="各片": await others(only)
	else: await campus(travel.city.get_node("星河中学"),VIEWS,only,"")
	quit()

func campus(school: Node3D, views: Array, only: String, prefix: String) -> void:
	for q in views:
		if only and not only in q[0]: continue
		travel.day_night.hour = q[1]
		travel.player.global_position = school.to_global(Vector3(q[2].x,minf(q[2].y,18),q[2].z))+Vector3.DOWN*1.6
		travel.player.visible = false
		cam.global_position = school.to_global(q[2])
		cam.look_at(school.to_global(q[3]))
		cam.fov = q[4]
		for i in 30: await physics_frame
		await shot(prefix+q[0])

## 各片初中：站在哪、看哪，坐标是校门正中的
const OTHERS := [
	["门口", 9.5, Vector3(7.5,1.7,9), Vector3(-4,3.6,-14), 74],
	["前院", 9.5, Vector3(20,1.75,-6), Vector3(-6,6,-42), 66],
	["花圃", 10.0, Vector3(30,1.75,-62), Vector3(-20,3,-84), 68],
	["风雨操场", 10.0, Vector3(-33,1.75,-61), Vector3(-49,3,-84), 70],
	["综合楼", 10.0, Vector3(33,1.75,-72), Vector3(54,3.6,-83), 62],
	["操场", 16.0, Vector3(-40,2.6,-104), Vector3(14,0.5,-130), 66],
	["教室", 10.0, Vector3(14,1.75,-55.4), Vector3(6.5,1.3,-51), 74],
	["俯瞰", 9.5, Vector3(-80,72,-190), Vector3(4,0,-66), 58],
	["夜前院", 20.0, Vector3(20,1.75,-6), Vector3(-6,6,-42), 66],
	["夜操场", 20.0, Vector3(-40,2.6,-104), Vector3(14,0.5,-130), 66],
]

## 第一所把机位拍全，其余每所只拍校门和俯瞰
func others(only: String) -> void:
	var all = travel.city.juniors
	for i in all.list.size():
		var q: Dictionary = all.list[i]
		if only and not only in q.name: continue
		travel.player.global_position = travel.city.to_global(q.at*Vector3(0,0.3,6))
		var t := Time.get_ticks_msec()
		while q.node==null or q.job>=0 or not q.node.ready_now: await physics_frame
		print(q.name," 搭好用了 ",Time.get_ticks_msec()-t," 毫秒")
		await campus(q.node,OTHERS if i==0 else OTHERS.filter(func(v): return v[0] in ["门口","俯瞰"]),"",q.name)
