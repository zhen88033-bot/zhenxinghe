extends SceneTree
const Air := Vector3(12950,.16,-3870)
const VIEWS := {"航站楼正面":[Vector3(0,2.2,15),Vector3(0,4,-9)],"航站楼东翼":[Vector3(61,8,12),Vector3(47,3,-20)]}
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()<2: quit(2); return
	var out := args[1].path_join(args[0])
	DirAccess.make_dir_recursive_absolute(out)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui = current_scene.get_node("界面")
	var p: Player = ui.player
	var city = ui.travel.city
	ui.day_night.running = false
	ui.travel.arrange(true)
	ui.day_night.date = DayNight.day_of(2026,10,18)
	ui.day_night.hour = 10.5
	ui.day_night.climate=Vector4.ZERO
	p.life.data.enabled=false
	ui.hide()
	p.cam.fov=83.0
	for title in VIEWS:
		var pair: Array=VIEWS[title]
		var eye: Vector3=Air+pair[0]
		var d: Vector3=(pair[1]-pair[0]).normalized()
		for i in 70:
			p.velocity=Vector3.ZERO
			p.global_position=city.to_global(eye)-Vector3.UP*p._cam_y
			p.look_to(atan2(-d.x,-d.z),asin(d.y))
			await physics_frame
		for i in 32:
			p.velocity=Vector3.ZERO
			p.global_position=city.to_global(eye)-Vector3.UP*p._cam_y
			p.look_to(atan2(-d.x,-d.z),asin(d.y))
			await RenderingServer.frame_post_draw
		var err:=root.get_texture().get_image().save_png(out.path_join(title+".png"))
		if err!=OK: quit(1); return
		print("实拍 ",title)
	quit(0)
