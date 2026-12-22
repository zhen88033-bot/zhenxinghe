extends "res://工具/住宅测试.gd"
var tag: String
func triangles(node):
	var n := 0
	if node is MeshInstance3D and node.mesh:
		n = node.mesh.get_faces().size()/3
	if node is MultiMeshInstance3D:
		n = node.multimesh.mesh.get_faces().size()/3*node.multimesh.instance_count
	for child in node.get_children(): n += triangles(child)
	return n

func run():
	create_timer(450).timeout.connect(quit)
	tag = "新" if OS.get_cmdline_user_args().is_empty() else OS.get_cmdline_user_args()[0]
	change_scene_to_file("res://场景/主场景.tscn")
	await frames(30)
	ui = current_scene.get_node("界面")
	life = ui.life_story
	world = ui.travel
	p = ui.player
	world.day_night.hour = 11.0
	await world.go(true, world.city.get_node("进城的地方"))
	var picks := {}
	for i in 400:
		var st := born(i)
		var family := Story.family_of(st)
		var key: String = st.home.kind
		if key=="板楼" and st.home.bays==3 and family=="工薪双职工": picks.get_or_add("板楼",i)
		if key=="平房" and st.home.bays==3 and family!="留守": picks.get_or_add("平房",i)
		if key=="别墅": picks.get_or_add("别墅",i)
		if st.home.bays==5 and key!="别墅": picks.get_or_add("五间",i)
		if key=="高层" and family!="专业技术": picks.get_or_add("高层",i)
		if family=="留守": picks.get_or_add("留守",i)
		if picks.size()==6: break
	for i in 2000:
		var candidate := Story.born(i,world.day_night.date)
		if Story.family_of(candidate)!="老板" or 2 in Place.traits_of(candidate): continue
		if born(i).home.bays==5:
			picks["餐厅"]=i
			break
	print("样本 ",picks)
	for key in ["板楼","平房","别墅","五间","高层","留守","餐厅"]:
		if not picks.has(key): continue
		var st := born(picks[key])
		world.day_night.hour=11
		var build_samples := []
		if key in ["板楼","平房","别墅"]:
			for trial in 4:
				var tmp = Home.new()
				tmp.build(Home.describe(st,world.city),world.city)
				build_samples.append(tmp.get_meta("build_us"))
				tmp.close()
				tmp.free()
				await process_frame
		var r = Home.new()
		r.build(Home.describe(st,world.city),world.city)
		r.clock_day = world.day_night
		r.restore_controls(st)
		world.city.add_child(r)
		p.global_position = r.entry.global_position
		p.velocity = Vector3.ZERO
		world._rebase(world._base_for(world.city.to_local(p.global_position)))
		world.city.follow(p.global_position)
		p.look_to(r.global_rotation.y,0)
		await frames(20)
		var camera := Camera3D.new()
		r.add_child(camera)
		camera.fov = 74
		var b: Vector2 = r._bay_x(-1)
		var k: Vector2 = r._bay_x(1)
		var d: float = r.plan.d
		var views = [["客厅",Vector3(.32,1.54,4.05),Vector3(0,1,1.35)]]
		if key=="板楼":
			views.append_array([["爬行",Vector3(.32,.39,3.38),Vector3(0,.7,1.2)],["卧室",Vector3(b.y-.54,1.58,3.24),Vector3(b.y-1.48,.87,1.12)],["过道",Vector3(b.y-.14,1.55,3.82),Vector3(b.x+.65,1.1,d-.65)],["卫浴",Vector3(k.x+.38,1.6,3.74),Vector3(k.x+1.15,1,d-.43)],["门厅",Vector3(-.35,1.52,3.12),Vector3(.22,1,d-.36)]])
		if key in ["板楼","平房","别墅"]:
			if r.plan.right: views.append(["厨房",Vector3(k.x+.24,1.61,3.21),Vector3(k.y-1.24,.96,1.22)])
			else: views.append(["厨房",Vector3(b.y-.26,1.55,3.65),Vector3(b.y-1,1,d-.42)])
		if key in ["五间","餐厅"]:
			var l:Vector2=r._bay_x(-2)
			var t:Vector2=r._bay_x(2)
			views.append_array([["小屋",Vector3(l.y-.29,1.52,.35),Vector3(l.x+1,.82,2.97)],["书餐厅",Vector3(t.x+.22,1.58,.39),Vector3(t.x+1.65,1,3.55)]])
		if key=="别墅":
			views.append_array([["楼上厅",Vector3(.28,4.29,4.22),Vector3(-1.7,3.6,1.48)],["楼上卧室",Vector3(k.x+.3,4.32,3.66),Vector3(k.x+1.54,3.5,1.44)]])
		for i in 35: await process_frame
		build_samples.append(r.get_meta("build_us"))
		build_samples.sort()
		print("数据 ",key," ",r.plan.kind," ",r.plan.home.bays," ",build_samples[build_samples.size()/2]," ",triangles(r)," ",build_samples)
		for v in views:
			camera.position=v[1]
			camera.look_at(r.to_global(v[2]))
			camera.current=true
			await shot(tag+key+v[0])
			if v[0] in ["客厅","厨房"] and key in ["板楼","平房","别墅"]:
				var times := []
				for j in 90:
					var start := Time.get_ticks_usec()
					await process_frame
					times.append(Time.get_ticks_usec()-start)
				times.sort()
				print("耗时 ",key,v[0]," ",times[45]," ",times[85])
		r.close()
		r.queue_free()
		await process_frame
		if tag=="样": break
	quit()
