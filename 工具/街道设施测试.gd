extends "res://工具/街上测试.gd"

func check_land() -> void:
	var half := Vector2(4, 4)
	var size := Vector2(8, 1)
	var axis := Vector2.ONE.normalized()
	check(City.footprint_hits(Vector2(8,8), axis, size, half, []), "斜楼中心在外，楼角伸入")
	check(not City.footprint_hits(Vector2(8,8), axis.orthogonal(), size, half, []), "斜楼外框相交但楼身在外")
	check(not City.footprint_hits(Vector2(12,0), Vector2.RIGHT, size, half, []), "贴边的楼保留")
	var plot := PackedVector2Array([Vector2(-1,-1), Vector2(1,-1), Vector2(1,1), Vector2(-1,1)])
	check(City.footprint_hits(Vector2(6,0), Vector2.RIGHT, size, half, [plot]), "窄地块贯穿楼体")
	check(not City.footprint_hits(Vector2(6,3), Vector2.RIGHT, size, half, [plot]), "地块以外的楼保留")

func check_clear(city: City) -> void:
	# 独立的测试分片，预先生成碰撞后再清场，验证索引不会错位。
	var key := Vector2i(16,16)
	var origin := Vector3(20100,0,20100)
	var cell := Vector2i(335,335)
	city.boxes[key] = PackedFloat32Array([20108,20108,8,1,-PI/4,0,12, 20108,20108,1,1,0,12,40, 20130,20130,3,3,0,0,6])
	city._live[cell] = city._build(cell)
	check(city._live[cell].get_child_count() == 3, "清场前已有三段碰撞")
	city.clear_site(Transform3D(Basis.IDENTITY,origin), Vector2(4,4))
	city._live[cell] = city._build(cell)
	check(city._live[cell].get_child_count() == 1 and city.solid_at(origin + Vector3(30,0,30)) != null, "裙楼和塔楼同步移除，保留相邻楼")
	city._live[cell].queue_free()
	city._live.erase(cell)
	city._grid.erase(cell)
	city.boxes.erase(key)
	city.cleared.pop_back()

func check_roads(travel: Travel) -> void:
	var roads := travel.wild.get_node("公路碰撞")
	var count := 0
	var hit_count := 0
	var space := travel.city.get_world_3d().direct_space_state
	for shape: CollisionShape3D in roads.get_children():
		if not shape.name.begins_with("路"): continue
		var faces: PackedVector3Array = shape.shape.get_faces()
		if faces.is_empty(): continue
		count += 1
		var p := shape.to_global((faces[0] + faces[1] + faces[2]) / 3)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.2, p - Vector3.UP * 0.2, DriveVehicle.ROAD_MASK))
		if hit and hit.position.y >= p.y - 0.005: hit_count += 1
	check(count > 0 and hit_count == count, "路面采样与车轮碰撞 %d/%d" % [hit_count,count])

func run() -> void:
	check_land()
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var travel: Travel = current_scene.get_node("界面").travel
	var flow = travel.get_node("街上")
	var streets = flow.streets
	check_clear(travel.city)
	if DisplayServer.get_name()!="headless" and RenderingServer.is_render_loop_enabled():
		for i in 100: await RenderingServer.frame_post_draw  # 村庄的探针拍完再卸载
	var before := travel.where()
	travel.arrange(true)
	travel.player.set_physics_process(false)
	travel.player.global_position = Vector3.ZERO
	travel.day_night.hour = 12
	flow.set_physics_process(false)
	flow._physics_process(0.01)
	travel.city.follow(travel.player.global_position)
	await physics_frame
	check_roads(travel)
	check(not streets.crossings.is_empty(), "路口已加载")
	for crossing in streets.crossings.values():
		check(crossing.find_children("*","CollisionShape3D",true,false).any(func(s): return s.shape is ConcavePolygonShape3D), "路口铺面碰撞")
	var details = travel.city._details
	var swapped := []  # 换成近景的树：[批量, 第几个, 原来的位置]
	if DisplayServer.get_name()!="headless":
		check(details.meshes.has("檐口") and details.meshes.has("灯座"),"楼房和路灯近景")
		check(not details._hidden.is_empty(),"树冠近景")
		for list in details._hidden.values():
			for q in list: swapped.append([q[0],q[1],q[2]])
	check(streets.lights.size()>=4,"星华广场路口信号 %d" % streets.lights.size())
	if not streets.lights.is_empty():
		var e: int = streets.lights.keys()[0]
		var l: Dictionary = streets.lights[e]
		for pool in [flow.people,flow.cars,flow.riders]:
			for a in pool: flow._drop(a)
		var car = flow.cars[0]
		car.edge = e
		car.lane = 1
		car.plan = {}
		car.waited = 0
		car.along = maxf(0,l.line-car.half-6)
		car.speed = 8
		car.offset = Vector2.ZERO
		flow._place(car,0)
		car.show()
		flow.cross.set_green(l.j,1-l.arm.group)
		streets._tick()
		for i in 90: flow._advance(car,0.05,Vector3.UP*50)
		check(car.edge==e and car.along+car.half<l.line and car.along+car.half>l.line-1 and car.speed<0.1 and l.timer.text=="%02d" % (flow.cross.cycle(l.j)/2),"红灯停在线前 "+l.timer.text)
		flow.cross.set_green(l.j,l.arm.group)
		streets._tick()
		for i in 60: flow._advance(car,0.05,Vector3.UP*50)
		check((not car.turn.is_empty() or car.edge!=e) and l.timer.text==("24" if l.j.big else "21"),"绿灯起步")
	if "--preview" in OS.get_cmdline_user_args():
		current_scene.get_node("界面").hide()
		var cam := Camera3D.new()
		current_scene.add_child(cam)
		cam.current = true
		cam.global_position = Vector3(34,26,38)
		cam.look_at(Vector3.ZERO)
		for i in 90: await RenderingServer.frame_post_draw
		var start := Time.get_ticks_msec()
		for i in 90: await RenderingServer.frame_post_draw
		print("固定街景预热后平均帧耗时 ",(Time.get_ticks_msec()-start)/90.0," ms")
		for view in [[Vector3(34,26,38),Vector3.ZERO],[Vector3(41,2.5,-6),Vector3(-5,3,6)]]:
			cam.global_position = view[0]
			cam.look_at(view[1])
			for i in 8: await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.godot/street%d.png" % int(view[0].y))
	var peak := 0
	for i in range(-12,13):
		travel.player.global_position = Vector3(i*160,0,-i*46)
		flow._physics_process(0.05)
		var start_time := Time.get_ticks_usec()
		travel.city.follow(travel.player.global_position)
		print("切换街区耗时 ",(Time.get_ticks_usec()-start_time)/1000.0," ms")
		check(details.live.size()<=25,"近景格数上限")
		peak = maxi(peak,streets.active.size())
		await process_frame
	print("峰值路段 ",peak," 模型 ",streets.models.cache.keys())
	for key in ["单车","电动车","站台","路牌","护栏","垃圾桶","消防栓","配电箱","井盖","门前",
			"长椅","花箱","石墩","灯箱","邮筒","报刊亭"]:
		check(streets.models.cache.has(key),key)
	travel.arrange(false)
	travel.player.global_position = before
	flow._physics_process(0.05)
	check(details.live.is_empty() and details.cells.is_empty(),"离城回收近景")
	check(details._hidden.is_empty() and swapped.all(func(q: Array) -> bool: return q[0].get_instance_transform(q[1]).is_equal_approx(q[2])),"远处的树还回去 %d" % swapped.size())
	check(streets.active.is_empty() and streets.lights.is_empty(),"离城卸载")
	check(streets.crossings.is_empty() and streets.heads.is_empty(),"离城收走路口")
	await process_frame
	unload_current_scene()
	await create_timer(0.5).timeout
	quit(int(failed))

