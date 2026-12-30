extends SceneTree
## 仅切换日期、观察位置与相机，不创建人物。使用 --windowed --resolution 1280x720。
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if OS.get_environment("DREAM_TEST")!="1" or DisplayServer.get_name()=="headless" or not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		quit(2)
		return
	seed(7)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui = current_scene.get_node("界面")
	var travel: Travel = ui.travel
	travel.arrange(true)
	travel.day_night.running = false
	travel.day_night.date = DayNight.day_of(2026,9,7)
	travel.day_night.hour = 8.48
	travel.day_night.preview = 7
	var street = travel.get_node("街上").neighborhood
	var plaza: Transform3D = street.sites["星华广场"]
	var target: Vector3 = plaza*Vector3(-12.6,1,15)-travel.origin()
	travel.player.global_position = target + plaza.basis*Vector3(0,-.92,-5.4)
	travel._surround(true)
	var cam := Camera3D.new()
	current_scene.add_child(cam)
	cam.fov = 42
	cam.global_position = travel.player.global_position + Vector3.UP*1.45
	cam.look_at(target)
	cam.current = true
	ui.hide()
	for i in 10: await RenderingServer.frame_post_draw
	for r in street.residents:
		if r.visible: print(r.name," ",r.activity)
	var shot := root.get_texture().get_image()
	print(shot.get_size()," ",shot.save_png("res://.godot/test/plaza.png"))
	quit()
