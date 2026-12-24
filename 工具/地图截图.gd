extends SceneTree
## 地图上医院、派出所、消防站的标记，改前改后各拍一次。要开窗口渲染，不能加 --headless：
##   DREAM_TEST=1 APPDATA=.godot/test/… godot --path . --windowed --resolution 1600x900 --audio-driver Dummy --script res://工具/地图截图.gd -- 改前
## 图存到 .godot/地图截图/<改前或改后>/。[看哪（市区坐标）, 倍率, 展开]
const VIEWS := {
	"星华广场": [Vector2(140,220),1.3,true],
	"附属医院": [Vector2(-1090,270),1.3,true],
	"市中心": [Vector2(-400,240),0.36,true],
	"全城": [Vector2(1500,0),0.1,true],
	"小地图": [Vector2(215,250),0.47,false],
}

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := "res://.godot/地图截图/%s/" % (args[0] if args.size() else "改后")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	for i in 30: await physics_frame
	var ui := current_scene.get_node("界面")
	var m: Control = ui.atlas
	for title in ["附属医院","星华派出所","星华消防救援站"]: print(title," ",m.places.get(title,Vector2.INF)-m._city," 地铁 ",m.stops.get(title,Vector2.INF)-m._city)
	for p: Dictionary in ui.travel.city.places:
		if p.k=="医院": print(p.n," ",Vector2(p.x,p.z)," 门 ",p.get("gx")," ",p.get("gz")," quiet ",p.has("quiet"))
	ui.travel.arrange(true)
	ui.travel.player.global_position = ui.travel.city.global_transform*Vector3(215,1,250)
	ui.travel.player.set_physics_process(false)
	for i in 10: await process_frame
	paused = true
	for title: String in VIEWS:
		var v: Array = VIEWS[title]
		m.set_expanded(v[2])
		m.set_process(false)
		if not v[2]:
			m._age = 1
			m.update_map(1,true)
		else:
			m.origin = m._city+v[0]
			m.zoom = v[1]
		m.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		if not v[2]: image = image.get_region(Rect2i(Vector2i(m.global_position)-Vector2i(8,8),Vector2i(m.size)+Vector2i(16,16)))
		image.save_png(out+title+".png")
	quit()
