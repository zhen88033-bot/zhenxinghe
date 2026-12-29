extends SceneTree
func _initialize() -> void: run.call_deferred()
func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui = current_scene.get_node("界面")
	var t = ui.travel
	var p = ui.player
	ui.day_night.running = false
	ui.day_night.date = DayNight.day_of(2026,6,12)
	ui.day_night.hour = 10.2
	ui.day_night.climate = Vector4.ZERO
	t.arrange(true)
	p.life.data.enabled = false
	var cam := Camera3D.new()
	current_scene.add_child(cam)
	cam.current = true
	cam.fov = 59
	ui.hide()
	var u = t.city.get_node("枕钢冶金联合厂")
	var m = t.city.coal
	var a: Vector3 = m.mine_crew.anchor
	for v in [[u,"配料",Vector3(-29.5,2.35,-34),Vector3(-29.5,2.7,-27)],[u,"全厂",Vector3(-12,22,11),Vector3(0,10,-48)],[m,"矿区",a+Vector3(1,2.1,-2.8),a+Vector3(.1,1.2,1.2)]]:
		var place = v[0]
		t._rebase(t._base_for(place.position))
		p.global_position = place.to_global(v[2]+Vector3(0,-1,2))
		p.velocity = Vector3.ZERO
		t._surround(true)
		for i in 30: await physics_frame
		cam.look_at_from_position(place.to_global(v[2]),place.to_global(v[3]))
		for i in 12: await RenderingServer.frame_post_draw
		var path: String = "res://.godot/v2"+v[1]+OS.get_cmdline_user_args()[0]+".png"
		print(path," ",root.get_texture().get_image().save_png(path))
	quit()
