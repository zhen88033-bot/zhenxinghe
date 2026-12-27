extends SceneTree
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	seed(7)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	for i in 6: await physics_frame
	var ui = current_scene.get_node("界面")
	var w = ui.travel
	w.day_night.running = false
	w.arrange(true)
	w.day_night.hour = 10
	w.day_night.set_season(1)
	w.day_night.climate = Vector4.ZERO
	var p = w.player
	p.life.data.enabled = true
	p.set_physics_process(false)
	var cam := Camera3D.new()
	current_scene.add_child(cam)
	cam.current = true
	ui.hide()
	var tag := OS.get_cmdline_user_args()[0]
	var views := [[ui.freight.depot,Vector3(-19,2.2,-12),Vector3(-20,1.3,-18),"物流"],[ui.phone.city.cars["公交"],Vector3(6,2.6,7),Vector3(0,1.6,0),"场站"]]
	if tag=="后":
		views.append_array([[w.city.get_node("枕川站搭手"),Vector3(2.3,2,6),Vector3(-1,1.25,0),"铁路"],
			[w.city.get_node("星华停车楼搭手"),Vector3(.2,2.1,10),Vector3(8,1,3),"救援"],
			[w.city.get_node("素塔机场搭手"),Vector3(9,3,-28),Vector3(0,2,-10),"机坪"],
			[ui.phone.city.crews["公交司机"],Vector3(1.2,1.7,3.2),Vector3(0,1.2,0),"调度"]])
	for view in views:
		var n = view[0]
		p.global_position = n.to_global(view[1])
		w._surround(true)
		cam.look_at_from_position(n.to_global(view[1]),n.to_global(view[2]))
		for i in 32: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/"+view[3]+tag+".png")
	p.global_position = ui.phone.city.cars["公交"].to_global(Vector3(6,2.6,7))
	w._surround(true)
	ui.show()
	p.cam.current = true
	ui.phone.open()
	ui.phone.page = "求职"
	ui.phone.refresh()
	for i in 30: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/求职"+tag+".png")
	if tag=="后":
		ui.phone.stow()
		var crew = ui.phone.city.crews["地铁站务员"]
		p.global_position = crew.global_position
		w._surround(true)
		crew.post._try()
		ui.metro.enter("星华广场")
		if ui.metro.car:
			ui.metro.car.camera.position.x = 5.9 if crew.post.piece.kind==1 else -2.2
			ui.metro.car.camera.position.z = 16.9
			for i in 25: await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.godot/站务后.png")
			ui.metro.leave()
	quit()
