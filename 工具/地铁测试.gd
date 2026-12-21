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
	for index in [m.gates,m.second]:
		for title in index:
			var gate: Node3D = index[title]
			p.global_position = gate.to_global(Vector3(0,0.25,4))
			p.velocity = Vector3.ZERO
			p.look_to(gate.global_rotation.y,0)
			t.city.follow(p.global_position)
			await physics_frame
			await physics_frame
			await physics_frame
			check(p.target==gate,"入口无法互动 "+title)
			check(not p.test_move(p.global_transform,Vector3.UP*0.1),"出口碰撞 "+title)
	print("检查 43 站共 86 个入口及全线站序")
	m.second["新华广场"].use()
	check(m.exit_b,"从 B 口进站")
	var key := InputEventKey.new()
	key.pressed = true
	key.physical_keycode = KEY_Q
	m._unhandled_input(key)
	check(not m.exit_b,"切换 A 口")
	m.leave()
	check(p.global_position.distance_to(m.gates["新华广场"].global_position)<5,"从 A 口出站")
	t.day_night.hour = 2
	m.gates["呼和浩特站"].use()
	m.set_process(false)
	m.walk(Vector3.FORWARD*20)
	check(m.car.camera.position.z>=10,"安检阻挡")
	m.interact()
	m.select("呼和浩特东站")
	check(m.confirm.disabled,"夜间停运")
	m.cancel_menu()
	m.walk(Vector3.BACK*6)
	m.interact()
	check(m.phase==m.Phase.STREET,"取消返回街面")
	t.day_night.hour = 10
	m.gates["呼和浩特站"].use()
	check(p.locked and hud._midway(),"锁定移动和存读档")
	await capture("metroHall")
	m.walk(Vector3.FORWARD*4)
	m.interact()
	m.select("呼和浩特东站")
	await capture("metroMenu")
	m.board()
	m._process(2)
	await capture("metroGate")
	m.walk(Vector3.FORWARD*10)
	check(m.zone==m.Zone.CHECKED and m.car.camera.position.z>4,"闸机阻挡")
	m.interact()
	m._process(2)
	await capture("metroLift")
	m.walk(Vector3.FORWARD*10)
	m.interact()
	m._process(8)
	check(m.phase==m.Phase.WAIT and m.car.hall_height==6,"到达站台")
	m.walk(Vector3.BACK*4)
	check(not m.onboard and m.car.camera.position.z<= -2,"屏蔽门阻挡")
	m.walk(Vector3.FORWARD*2)
	m._process(100)
	await capture("metroPlatform")
	m._process(100)
	check(m.phase==m.Phase.BOARD and not m.onboard,"未上车不发车")
	m.walk(Vector3.BACK*3)
	check(m.onboard,"步行上车")
	m._process(100)
	m._process(2)
	check(m.speed>0 and m.speed<=80/3.6,"速度上限")
	await capture("metroRun")
	m._process(100)
	m._process(12)
	check(m.station=="新华广场" and m.phase==m.Phase.STOP,"等待下车换乘")
	m.walk(Vector3.FORWARD*3)
	check(m.phase==m.Phase.PLATFORM and m.car.hall_height==12,"B3 下车")
	m.walk(Vector3.FORWARD*4)
	key = InputEventKey.new()
	key.physical_keycode = KEY_Q
	key.pressed = true
	m._unhandled_input(key)
	m._process(9)
	check(m.phase==m.Phase.WAIT and m.index==1 and m.car.hall_height==6,"B2 重新候车")
	m._process(100)
	m.walk(Vector3.BACK*2)
	m.interact()
	check(m.onboard,"E 上车")
	for i in 40:
		if m.station=="呼和浩特东站": break
		m._process(100)
	m._process(1)
	m.interact()
	check(m.station=="呼和浩特东站" and m.phase==m.Phase.PLATFORM,"抵达目标站")
	exit_station(m)
	check(not p.locked and p.cam.current and not t.day_night.on_metro,"恢复街面")
	check(p.global_position.distance_to(m.gates[m.station].global_position)<5,"实际出站落点")
	m.enter("白塔西")
	m.walk(Vector3.FORWARD*4)
	m.interact()
	m.select("后不塔气")
	m.board()
	m._process(3)
	m.walk(Vector3.FORWARD*2)
	m.interact()
	m._process(3)
	m.walk(Vector3.FORWARD*10)
	m.interact()
	m._process(9)
	check(m.car.hall_height<0,"高架站上行直梯")
	m._process(100)
	m.walk(Vector3.BACK*2)
	m.interact()
	m._process(100)
	m._process(2)
	check(m.car.skyline.visible and not m.car.tunnel.visible,"高架区间")
	await capture("metroSky")
	m._process(100)
	m._process(1)
	m.interact()
	check(m.can_resume(),"中途站可重新上车")
	m.interact()
	check(m.onboard and m.legs[m.index].end=="后不塔气","继续原路线")
	m.interact()
	check(not m.onboard,"发车前下车")
	exit_station(m)
	check(m.station=="什兰岱" and not t.day_night.on_metro,"中途下车")
	print("地铁测试 ",not failed)
	t.arrange(false)
	await process_frame
	unload_current_scene()
	await create_timer(0.5).timeout
	quit(int(failed))

func exit_station(m):
	m.walk(Vector3.FORWARD*4)
	m.interact()
	m._process(10)
	m.walk(Vector3.BACK*11)
	m.interact()
	m._process(3)
	m.walk(Vector3.BACK*3)
	m.interact()
	m._process(3)
	m.walk(Vector3.BACK*6)
	m.interact()
