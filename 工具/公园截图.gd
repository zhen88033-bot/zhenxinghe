extends SceneTree
## 公园的固定机位截图：月城公园、小区公园、大墨河滨河公园，白天、傍晚、夜里各几张。改前改后各拍一次方便对比。要开窗口渲染，不能加 --headless：
##   godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/公园截图.gd -- 改前 [机位名 …]
## 图存到 .godot/公园截图/<第一个参数>/，同时打印每个机位的显卡耗时和图元数。机位是 [从哪看, 看向哪, 几点]，市区坐标。
const VIEWS := {
	"湖岸": [Vector3(-206,1.7,1327.5),Vector3(-150,0.6,1300),10.5],
	"栈道": [Vector3(-108,1.8,1423),Vector3(-60,0.8,1413),16.5],
	"湖边亭子": [Vector3(-217,1.8,1374),Vector3(-231,2.6,1359),10.5],
	"湖边步道": [Vector3(-262,1.7,1312),Vector3(-232,1.2,1356),10.5],
	"亭子里": [Vector3(-228,1.7,1362.2),Vector3(-233,2.4,1355),10.5],
	"铺地近看": [Vector3(-180,1.6,1405.6),Vector3(-176,0,1409),10.5],
	"摩天轮": [Vector3(-90,2.2,1874),Vector3(-119,13,1900),16.5],
	"南湖步道": [Vector3(96,1.7,1694),Vector3(103,1.6,1660),16.5],
	"公园鸟瞰": [Vector3(-330,60,1450),Vector3(-190,0,1330),10.5],
	"滨河道": [Vector3(430,1.8,9850),Vector3(470,0.6,9838),16.5],
	"滨河桥": [Vector3(346,3.2,9866),Vector3(359,0.8,9915),16.5],
	"亭子傍晚": [Vector3(-217,1.8,1374),Vector3(-231,2.6,1359),18.9],
	"亭子夜里": [Vector3(-217,1.8,1374),Vector3(-231,2.6,1359),22.0],
	"步道夜里": [Vector3(-262,1.7,1312),Vector3(-232,1.2,1356),22.0],
	"摩天轮夜里": [Vector3(-90,2.2,1874),Vector3(-119,13,1900),22.0],
}
var travel: Travel
var cam: Camera3D

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := "res://.godot/公园截图/%s/" % (args[0] if args.size() else "现在")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui := current_scene.get_node("界面")
	travel = ui.travel
	ui.day_night.running = false
	travel.arrange(true)
	travel.player.set_physics_process(false)
	travel.day_night.set_season(1)
	travel.day_night.preview = 2  # 夏天的晴天，不然下午会碰上雨后的湿地
	ui.hide()
	for l: CanvasLayer in root.find_children("*","CanvasLayer",true,false): l.hide()
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	cam = Camera3D.new()
	cam.far = 5000
	current_scene.add_child(cam)
	cam.current = true
	var views := VIEWS.duplicate()
	views.merge(_estate())
	for title: String in views:
		if args.size()>1 and not title in args.slice(1): continue
		travel.day_night.hour = views[title][2]
		await _shot(out,title,views[title][0],views[title][1])
	unload_current_scene()
	await create_timer(0.5).timeout
	quit()

## 离广场最近的一处小区公园
func _estate() -> Dictionary:
	var best := {}
	var dist := INF
	for p: Dictionary in travel.city.places:
		var d := Vector2(p.x,p.z).length()
		if p.k!="公园" or p.has("quiet") or d>=dist: continue
		best = p
		dist = d
	if best.is_empty(): return {}
	print("小区公园 ",best.n," ",best.x," ",best.z)
	var t := Transform3D(Basis(Vector3.UP,best.yaw),Vector3(best.x,0,best.z))
	return {"小区公园": [t*Vector3(1.5,1.9,12.5),t*Vector3(-1,1.3,-3),10.5],"小区凉亭": [t*Vector3(0,1.7,-1),t*Vector3(-7,1.9,-5),16.5],
		"小区花坛": [t*Vector3(2,1.6,9.5),t*Vector3(6,0.4,6),10.5],"小区公园夜里": [t*Vector3(1.5,1.9,12.5),t*Vector3(-1,1.3,-3),22.0]}

func _shot(out: String,title: String,from: Vector3,to: Vector3) -> void:
	# 远行.gd 会挪世界原点，每帧都按市区坐标重摆
	for i in 56:
		travel.player.global_position = travel.city.to_global(from)
		cam.global_position = travel.city.to_global(from)
		cam.look_at(travel.city.to_global(to))
		if i==8: travel._surround(true)
		await RenderingServer.frame_post_draw
	var gpu := 0.0
	for i in 24:
		await RenderingServer.frame_post_draw
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())/24
	print("%s 显卡 %.2f ms 绘制 %d 图元 %d 阴影图元 %d" % [title,gpu,
		root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
		root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)])
	root.get_texture().get_image().save_png(out+title+".png")
