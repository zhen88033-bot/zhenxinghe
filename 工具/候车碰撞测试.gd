extends "res://工具/碰撞测试.gd"
## --fixed-fps 60，设 WAIT_SHOT 时在碰撞后保存同机位画面。
func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	travel = current_scene.get_node("界面").travel
	flow = travel.get_node("街上")
	p = travel.player
	car = current_scene.get_node("市区/广场皮卡")
	travel.day_night.running = false
	travel.day_night.date = DayNight.day_of(2027,4,15)
	travel.day_night.preview = 0
	travel.day_night.hour = 12
	travel.arrange(true)
	p.set_physics_process(false)
	p.global_position = travel.city.get_node("进城的地方").position
	await frames(15)
	var stops = flow.buses.stops
	var at := travel.where()
	var id: int = stops.around(Vector2(at.x,at.z),500)[0][1]
	p.global_position = to_world(stops.waiting_at(id))+Vector3.UP
	await frames(20)
	clear()
	flow.buses._timer = 100
	for b in flow.buses.live.duplicate(): flow.buses._retire(b,false)
	await frames(2)
	var s = stops.live[id]
	s.refill = 100
	for q in stops._pool:
		if q.stand==s:
			q.release()
	flow.rng.seed = 123
	stops._bring(s,false)
	var w = stops._pool.filter(func(q): return q.stand==s)[0]
	w.home = Vector2(1,s.edge+0.85)
	w.node.position = s.root.transform*Vector3(1,s.floor,w.home.y)
	var home: Vector3 = w.node.position
	var start: Vector3 = w.node.global_position
	var x: Vector3 = s.root.global_basis.x.normalized()
	var z: Vector3 = s.root.global_basis.z.normalized()
	car.global_transform = Transform3D(Basis(Vector3.UP,atan2(-z.z,z.x)),start-z*4.1+Vector3.UP*0.1)
	car.mount(p,false)
	p.set_physics_process(false)
	car.speed = 9
	var shot := OS.get_environment("WAIT_SHOT")
	if shot:
		current_scene.get_node("界面").hide()
		var cam := Camera3D.new()
		root.add_child(cam)
		cam.global_position = start-x*5-z*1.5+Vector3.UP*2.5
		cam.look_at(start+Vector3.UP*0.8)
		cam.current = true
	for i in 39:
		if i<13:
			p._ride_move(0,0,false,1.0/60)
		await physics_frame
	if shot:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/"+shot+".png")
	var dist: float = (w.node.global_position-start).dot(z)
	check(dist>0.5,"皮卡撞击后沿行驶方向移动 %.2f 米"%dist)
	check(w.fall!=null and w.solid.collision_layer==0,"倒地期间不重复受撞")
	for i in 8: stops.board({},id)
	check(w.bus==null and w.path.is_empty(),"倒地时不上车")
	car.global_position -= z*8
	var furthest := 0.0
	for i in 900:
		stops._step(w,1.0/60)
		var feet: Vector3 = w.feet if w.fall else w.node.position
		furthest = maxf(furthest,feet.distance_to(home))
	check(furthest<1.0,"长椅限制滑行，落脚点最远偏移 %.2f 米"%furthest)
	check(w.fall==null and w.solid.collision_layer==DriveVehicle.CROWD_MASK,"起身后恢复碰撞")
	check(w.path.is_empty() and w.node.position.distance_to(home)<0.01,"回到原来的候车位置")
	check(w.solid.bumped(z,-z)==0 and w.fall==null,"低速接触不摔倒")
	w.bus = {}
	w.path.append(w.home)
	w.solid.bumped(z*8,-z)
	check(w.bus==null and w.fall!=null,"走向车门时受撞会停止上车")
	stops._step(w,0.3)
	stops._remove(id)
	check(w.fall==null and not w.node.visible and w.solid.collision_layer==0 and is_zero_approx(w.node.rotation.x),"卸载站台时清除倒地状态和碰撞")
	quit(int(failed))
