extends "res://工具/碰撞测试.gd"

func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	travel = current_scene.get_node("界面").travel
	flow = travel.get_node("街上")
	p = travel.player
	travel.day_night.running = false
	travel.day_night.hour = 12
	travel.arrange(true)
	p.set_physics_process(false)
	var ramp: DriveVehicle = travel.city.get_node("楔形铲车")
	p.global_position = ramp.global_position+Vector3.UP*4
	await frames(4)
	var start := ramp.global_transform
	print("停车 ",start)
	check(not ramp._blocked(ramp.global_basis),"铲车车位没有重叠")
	ramp.mount(p,false)
	p.set_physics_process(false)
	for i in 105:
		p._ride_move(1,0,false,1.0/60)
		await physics_frame
	check(start.origin.distance_to(ramp.global_position)>6,"从停车位直接开出")
	ramp.release()
	ramp.global_transform = start
	var a = flow.cars[0]
	line_up(flow,a,38)
	p.global_position = to_world(a.position)+Vector3.UP*30
	await frames(3)
	var cam := Camera3D.new()
	root.add_child(cam)
	var photo := OS.get_environment("SHOT")!=""
	var truck: DriveVehicle = preload("res://脚本/街车驾驶.gd").of("货车")
	truck.position = Vector3(0,-200,0)
	travel.city.add_child(truck)
	truck.set_terrain.callv(travel.terrain)
	for mode in ["皮卡","连撞","货车","连续掀车","斜坡"]:
		clear()
		car = travel.city.get_node("广场皮卡")
		if mode in ["斜坡","连续掀车"]: car = ramp
		if mode=="货车": car = truck
		line_up(flow,a,38)
		a.stun = 99
		a.speed = 0
		var b = flow.cars[1]
		if mode in ["连撞","连续掀车"]:
			b.edge = a.edge
			b.show()
			b.lane = a.lane
			b.offset = a.offset
			b.along = a.along+(7 if mode=="连撞" else 13)
			flow._place(b,0)
			b.stun = 99
			b.speed = 0
		var at: Vector3 = to_world(a.position)
		var d: Vector3 = -a.basis.z
		await frames(2)
		aim(a,14,22 if mode=="货车" else 28)
		cam.global_position = at+a.basis.x*7.5+d*6+Vector3.UP*4.2
		cam.look_at(at+d*2+Vector3.UP*1.6)
		cam.current = true
		var peak := 0.0
		var flipped := false
		for i in 60:
			p._ride_move(1,0,false,1.0/60)
			await physics_frame
			peak = maxf(peak,to_world(a.position).y-at.y)
			if a.basis.y.y<0: flipped = true
			if photo and mode=="连续掀车" and i in [20,26,31,39,46,53,58]:
				for layer in current_scene.find_children("*","CanvasLayer",true,false): layer.visible = false
				cam.global_position = car.global_position+car.global_basis.z*9+d*9+Vector3.UP*2
				cam.look_at(car.global_position+d*2+Vector3.UP*2.6)
				cam.fov = 49
				await RenderingServer.frame_post_draw
				print(root.get_texture().get_image().save_png("res://.godot/blade-run-"+mode+str(i)+".png"))
		print(mode," 高度 ",peak," 速度 ",car.speed)
		check(a.wreck!=null,mode+"脱离车道")
		if mode=="连撞": check(b.wreck!=null and b.wreck.force==0,"前车带动第二辆车")
		if mode=="连续掀车": check(b.wreck!=null and b.wreck.force>0 and car.speed>18,"一脚油门连续掀起两辆车")
		if mode=="货车": check(peak>1 and car.speed>15,"货车撞起小车后仍能前行")
		if mode=="皮卡": check(car.speed<24,"皮卡碰撞减速")
		if mode=="斜坡":
			check(peak>3 and flipped and car.speed>22,"铲车掀翻并继续走")
			if not photo:
				await frames(420)
				check(a.wreck and a.wreck.damage and a.wreck.damage.stage==4,"铲飞后重摔爆炸")
				print("落地 ",a.position," ",a.wreck.rest if a.wreck else -1)
				check(a.wreck!=null and a.wreck.rest>0 and absf(to_world(a.position).y-at.y)<3,"落地停稳")
				# 在原直路上用同一辆残车复测，避免第一次翻滚随机落到路边。
				var body = a.wreck
				var damage = body.damage
				var upside := Basis(Vector3.UP,atan2(-d.x,-d.z)).rotated(d,PI)
				var roof: float = a.shell.get_child(0).shape.size.y+.05
				for mode2 in ["普通","事故","低速"]:
					var held: bool = mode2=="事故"
					car.global_position = at-d*14
					await frames(2)
					a.held_up = held
					body.freeze = held
					body.sleeping = false
					body.transform = Transform3D(upside,at+travel.origin()+Vector3.UP*roof)
					body.linear_velocity = Vector3.ZERO
					body.angular_velocity = Vector3.ZERO
					await frames(4)
					aim(a,7 if mode2=="低速" else 11,3 if mode2=="低速" else 24)
					car.global_position.y = at.y+.1
					var origin: Vector3 = body.position
					check(body.basis.y.y<-.99 and absf(origin.y-at.y-travel.origin().y-roof)<.1,"车顶着地 "+mode2)
					for i in 42:
						p._ride_move(1,0,false,1.0/60)
						await physics_frame
					print(mode2," 位移 ",body.position-origin," 车速 ",car.speed)
					if mode2=="低速":
						check((body.position-origin).dot(d)>.3,"低速推走翻倒车辆")
					else:
						check(body.position.y>origin.y+1 and (body.position-origin).dot(d)>2,"再次铲起翻倒车辆 "+mode2)
					check(a.wreck==body and body.damage==damage and a.held_up==held,"保留原车、车损和事故状态")
					await frames(45)
				a.held_up = false
		car.release()
		car.transform = car.initial_transform
	clear()
	check(not a.wreck and a.rotation==Vector3.ZERO,"清理后可复用")
	unload_current_scene()
	await create_timer(.3).timeout
	quit(int(failed))
