extends "res://工具/碰撞测试.gd"

func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	travel = current_scene.get_node("界面").travel
	flow = travel.get_node("街上")
	p = travel.player
	travel.day_night.running = false
	travel.day_night.hour = 11
	travel.day_night.date = travel.day_night.day_of(2026,9,7)
	travel.arrange(true)
	p.set_physics_process(false)
	p.global_position = Vector3.ZERO
	await frames(3)
	var a = flow.cars[0]
	line_up(flow,a,38)
	p.global_position = to_world(a.position)+Vector3.UP*30
	await frames(3)
	clear()
	line_up(flow,a,38)
	var tag := OS.get_environment("SHOT")
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	cam.fov = 46
	for layer in current_scene.find_children("*","CanvasLayer",true,false): layer.visible = false
	a.stun = 99
	a.speed = 0
	await frames(2)
	var at: Vector3 = a.global_position
	cam.global_position = at + a.basis*Vector3(6,2.8,-6)
	cam.look_at(at+Vector3.UP*1.4)
	a.position.y += 1.6
	flow._throw(a,Vector3.DOWN*12,Vector3.ZERO,null,0)
	for i in 75:
		await physics_frame
		if i in [20,66]:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.godot/test/carfx/"+tag+str(i)+".png")
	quit()
