extends SceneTree
## DREAM_TEST=1 godot --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/文体公益截图.gd
func _initialize() -> void: run.call_deferred()

func run() -> void:
	if not OS.has_environment("DREAM_TEST") or DisplayServer.get_name()=="headless":
		quit(2)
		return
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	seed(7)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	for i in 8: await physics_frame
	var ui = current_scene.get_node("界面")
	var w = ui.travel
	w.day_night.running = false
	w.arrange(true)
	w.day_night.hour = 10
	w.day_night.set_season(1)
	w.day_night.climate = Vector4.ZERO
	w.player.life.data.enabled = true
	w.player.set_physics_process(false)
	var cam := Camera3D.new()
	current_scene.add_child(cam)
	cam.current = true
	ui.hide()
	var park = w.city.get_node("星河乐园场务站")
	var vol = w.city.get_node("星华广场志愿服务站")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.godot/文体公益实拍"))
	for view in [[park,Vector3(7.5,2.15,7),Vector3(0,1.15,-.1),"R5_海盗船场务"],[vol,Vector3(5.7,2.25,7),Vector3(0,1.3,0),"S8_志愿服务"]]:
		var n = view[0]
		w.player.global_position = n.to_global(view[1])
		w._surround(true)
		n.post._try()
		if n==park:
			n.post.piece.use(0)
		else:
			n.post.piece.use(0)
			n.post.piece.use(1)
		cam.look_at_from_position(n.to_global(view[1]),n.to_global(view[2]))
		for i in 35: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/文体公益实拍/"+view[3]+".png")
		n.post.reset()
	quit()
