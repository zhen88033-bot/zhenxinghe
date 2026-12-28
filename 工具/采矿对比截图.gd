extends SceneTree
## DREAM_TEST=1，APPDATA 指向项目内的 .godot/test/…，用 --windowed --resolution 1280x720 --fixed-fps 60 --script 启动。
const VIEWS := {
	"B1": [Vector3(14,10,21),Vector3(30,3,-19),10.2],
	"B2": [Vector3(22,12,-39),Vector3(-9,4,-63),10.2],
	"B3": [Vector3(0,4.65,10.8),Vector3(0,1.05,-4.8),10.2],
	"B4": [Vector3(0,4.65,10.8),Vector3(0,1.05,-4.8),10.2],
	"B5": [Vector3(-2.5,2.25,1.2),Vector3(-3.8,1.38,-5.6),19.4],
	"B6": [Vector3(0,4.65,10.8),Vector3(0,1.05,-4.8),10.2],
	"B7": [Vector3(0,4.65,10.8),Vector3(0,1.05,-4.8),10.2],
}

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if OS.get_environment("DREAM_TEST")!="1" or DisplayServer.get_name()=="headless" or not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		printerr("需要窗口渲染、DREAM_TEST=1 和隔离测试档案")
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	var close := "近景" in args
	var out := "res://.godot/采矿对比/"+("本次" if args.is_empty() else args[0])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui := current_scene.get_node("界面")
	var travel: Travel = ui.travel
	ui.day_night.running = false
	ui.day_night.date = DayNight.day_of(2026,6,12)
	ui.day_night.preview = 2
	travel.arrange(true)
	travel.player.set_physics_process(false)
	for layer: CanvasLayer in current_scene.find_children("*","CanvasLayer",true,false): layer.hide()
	var cam := Camera3D.new()
	current_scene.add_child(cam)
	cam.current = true
	cam.fov = 65
	cam.far = 6000
	var sites := {"B2":travel.city.coal}
	for u in travel.city.units:
		if u.name=="苍岚山石料场": sites["B1"] = u
		var code: String = u.get_meta("行业编号","")
		if code in VIEWS: sites[code] = u
	var failed := false
	for code in VIEWS:
		if args.size()>1 and not code in args.slice(1): continue
		var u: Node3D = sites[code]
		var view: Array = VIEWS[code]
		if close and code in ["B3","B4","B6","B7"]:
			view = [Vector3(0,3.2,2.85),Vector3(0,0.95,-4.55),view[2]]
		ui.day_night.hour = view[2]
		travel.player.global_position = u.to_global(view[0])
		travel._rebase(travel._base_for(u.position))
		for i in 45:
			travel.player.global_position = u.to_global(view[0])
			travel._bound()
			cam.global_position = u.to_global(view[0])
			cam.look_at(u.to_global(view[1]))
			if i==8: travel._surround(true)
			await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var path: String = out+"/"+code+".png"
		var err := image.save_png(path)
		print("实拍 ",path," ",image.get_size()," ",err)
		failed = failed or err!=OK
	quit(1 if failed else 0)
