extends SceneTree
var failed := false

func _initialize():
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool, title: String):
	if not ok:
		failed = true
		push_error(title)

func capture(title: String):
	if DisplayServer.get_name()=="headless": return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/"+title+".png")

func run():
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var hud = current_scene.get_node("界面")
	hud.get_node("幕布").hide()
	var m = hud.metro
	var t: Travel = hud.travel
	var p := t.player
	check(m.gates.size()==43,"43 个独立车站")
	for a in m.gates:
		for b in m.gates:
			if a==b: continue
			var route: Array = m.rail.route(a,b)
			check(route[0].start==a and route[-1].end==b,"乘车区间")
			for i in route.size()-1:
				check(route[i].end==route[i+1].start,"连续区间")
				if route[i].line!=route[i+1].line: check(route[i].end=="新华广场","换乘站")
	if DisplayServer.get_name()!="headless":
		for i in 32: await RenderingServer.frame_post_draw
	t.arrange(true)
	t.day_night.hour = 12
	p.global_position = t.city.get_node("进城的地方").global_position
	p.look_to(t.city.get_node("进城的地方").global_rotation.y,0)
	await physics_frame
	await capture("metroStreet")
	for title in m.gates:
		var gate: Node3D = m.gates[title]
		p.global_position = gate.to_global(Vector3(0,0.25,4))
		p.velocity = Vector3.ZERO
		p.look_to(gate.global_rotation.y,0)
		t.city.follow(p.global_position)
		await physics_frame
		await physics_frame
		await physics_frame
		check(p.target==gate,"入口无法互动 "+title)
		check(not p.test_move(p.global_transform,Vector3.UP*0.1),"出口碰撞 "+title)
	print("检查 43 站入口及全线站序")
	t.day_night.hour = 2
	m.gates["呼和浩特站"].use()
	m.select("呼和浩特东站")
	check(m.confirm.disabled,"夜间停运")
	m.leave()
	t.day_night.hour = 10
	m.gates["呼和浩特站"].use()
	m.select("呼和浩特东站")
	await capture("metroMenu")
	m.board()
	m.set_process(false)
	check(p.locked and hud._midway(),"锁定移动和存读档")
	m._process(3.9)
	await capture("metroPlatform")
	m._process(100)
	m._process(0.5)
	await capture("metroCar")
	m._process(100)
	m._process(2)
	check(m.speed>0 and m.speed<=80/3.6,"速度上限")
	await capture("metroRun")
	m._process(100)
	check(m.station=="新华广场","到达换乘站")
	m._process(100)
	check(m.phase==m.Phase.WAIT and m.index==1,"重新候车")
	for i in 80:
		if m.phase==m.Phase.STREET: break
		m._process(100)
	check(m.station=="呼和浩特东站" and not p.locked and p.cam.current,"抵达目标站")
	check(p.global_position.distance_to(m.gates[m.station].global_position)<5,"实际出站落点")
	m.enter("呼和浩特东站")
	m.select("白塔")
	m.board()
	for i in 3: m._process(100)
	m.leave()
	check(m.station=="后不塔气" and not t.day_night.on_metro,"中途下车")
	m.enter("白塔西")
	m.select("白塔")
	m.board()
	m._process(100)
	m._process(100)
	m._process(2)
	check(m.car.skyline.visible and not m.car.tunnel.visible,"高架区间")
	await capture("metroSky")
	m._process(100)
	m._process(100)
	print("地铁测试 ",not failed)
	t.arrange(false)
	await process_frame
	unload_current_scene()
	await create_timer(0.5).timeout
	quit(int(failed))
