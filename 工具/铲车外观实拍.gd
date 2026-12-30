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
	car = travel.city.get_node("楔形铲车")
	var at := to_world(a.position)
	var dir: Vector3 = -a.basis.z.normalized()
	car.global_transform = Transform3D(Basis(Vector3.UP,atan2(-dir.z,dir.x)),at+Vector3.UP*.08)
	clear()
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	for layer in current_scene.find_children("*","CanvasLayer",true,false): layer.visible = false
	await frames(6)
	for angle in [Vector3(8,3.2,6.2),Vector3(-5,3.1,6),Vector3(2,1.7,8),Vector3(9,1.45,3)]:
		cam.fov = 35
		cam.global_position = car.to_global(angle)
		cam.look_at(car.to_global(Vector3(1,.89,0)))
		await frames(3)
		await RenderingServer.frame_post_draw
		print(root.get_texture().get_image().save_png("res://.godot/"+OS.get_environment("SHOT")+str(int(angle.x))+".png"))
	car.mount(p,false)
	p.set_physics_process(false)
	car.swing(1.0,1.0)
	cam.global_position = car.to_global(Vector3(7,2.35,7))
	cam.look_at(car.to_global(Vector3(1,.89,0)))
	cam.current = true
	await frames(2)
	await RenderingServer.frame_post_draw
	print(root.get_texture().get_image().save_png("res://.godot/"+OS.get_environment("SHOT")+"door.png"))
	car.swing(1.0,0.0)
	cam.global_transform = car.global_transform*Transform3D(Basis(Vector3.UP,-PI/2),car.get_node("车架/眼睛").position)
	cam.fov = 72
	await frames(8)
	await RenderingServer.frame_post_draw
	print(root.get_texture().get_image().save_png("res://.godot/"+OS.get_environment("SHOT")+"eye.png"))
	quit()
