extends SceneTree
const OUT := "C:/枕星河-Dot-Rail实拍/"
func _initialize() -> void: run.call_deferred()
func run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	for i in 5: await physics_frame
	var ui = current_scene.get_node("界面")
	var w = ui.travel
	ui.day_night.running = false
	w.day_night.hour = 10.2
	w.day_night.set_season(1)
	w.day_night.climate = Vector4.ZERO
	w.arrange(true)
	ui.hide()
	var cam := Camera3D.new()
	cam.far = 9000
	current_scene.add_child(cam)
	for east in [false,true]:
		var at := Vector3(8237,0,-3178) if east else Vector3(-168,0,-1041)
		var basis := Basis(Vector3.UP,.26 if east else -.055)
		var d := 38.0 if east else 22.0
		var target := at+basis*Vector3(0,0,-d-18)
		w.player.global_position = w.city.to_global(target)
		w._surround(true)
		for i in 12: await physics_frame
		cam.current = true
		cam.look_at_from_position(w.city.to_global(at+basis*Vector3(38,24,-d-38)),w.city.to_global(at+basis*Vector3(0,2,-d-23)))
		for i in 10: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(OUT+("东站" if east else "西站")+str(OS.get_environment("RAIL_SHOT"))+".jpg",.94)
	quit()