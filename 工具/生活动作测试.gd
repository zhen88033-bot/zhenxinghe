extends SceneTree
## 准星能对上灶台、外卖柜、钓位和夜市摊。设 ACTION_CAPTURE 时在窗口里截图到 .godot。
var failures := 0
var capture := OS.has_environment("ACTION_CAPTURE")
var ui: Node
var p: Player

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func shot(label: String) -> void:
	if not capture: return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/动作_"+label+".png")

# 站到目标前方（目标自己的 side 方向）distance 米处，看向它，再让玩家自己找准星目标。
func face(target: Node3D, aim: Vector3, distance: float, side := Vector3.BACK) -> void:
	var at := aim + target.global_basis*side*distance
	at.y = aim.y - .9  # 稍高一点落下去
	p.global_position = at
	p.velocity = Vector3.ZERO
	for i in 8: await physics_frame
	var eye := p.eye()
	var d := aim - eye
	p.look_to(atan2(-d.x,-d.z),atan2(d.y,Vector2(d.x,d.z).length()))
	for i in 4: await physics_frame
	p._find_target()

func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	ui = current_scene.get_node("界面")
	p = ui.player
	var acts = ui.daily.actions
	var show = ui.daily.showtime
	var day: DayNight = ui.day_night
	day.running = false
	day.hour = 13
	for i in 40: await physics_frame
	for third in [false,true]:
		p.third_person = third
		var gate: Node3D = acts.lockers["东院大门"]
		await face(gate,gate.to_global(Vector3(0,1,0)),2.0)
		# 东院门外是村路，偶尔有人正好从柜子前走过，等他过去再看
		for i in 10:
			if p.target == gate: break
			for j in 30: await physics_frame
			p._find_target()
		check(p.target == gate,"对准东院外卖柜")
		await shot("外卖柜"+str(int(third)))
		var stove: Node3D = acts.stoves[0]
		var yard: Node3D = current_scene.get_node("东院")
		await face(stove,yard.to_global(Vector3(7.91,1.05,-12.84)),1.5,Vector3.LEFT)
		check(p.target == stove,"对准北房灶台 %s" % [p.target])
		p.life.data.needs[1] = 40.0
		if p.target: p.target.use()
		check(show.action == "做饭","灶台开做")
		show.seconds = 1.2
		for i in 3: await physics_frame
		await shot("做饭"+str(int(third)))
		show.seconds = 3.9
		for i in 3: await physics_frame
		await shot("喝茶"+str(int(third)))
		show.finish()
		for i in 3: await physics_frame
	ui.travel.arrange(true)
	p.third_person = false
	var room: Node3D = ui.travel.house.get_node("家")
	var city_stove: Node3D = acts.stoves[1]
	p.global_position = room.to_global(Vector3(10.4,.1,1.5))
	for i in 20: await physics_frame
	await face(city_stove,room.to_global(Vector3(11.27,1.0,1.5)),.85,Vector3(-1,0,0))
	check(p.target == city_stove,"对准城里电灶 %s" % [p.target])
	await shot("城里灶台")
	var plaza: Node3D = acts.lockers["星华广场"]
	p.global_position = plaza.global_position+Vector3(0,1,4)
	for i in 20: await physics_frame
	await face(plaza,plaza.to_global(Vector3(0,1,0)),2.0)
	check(p.target == plaza,"对准广场外卖柜")
	await shot("广场外卖柜")
	var spot: Node3D = acts.fishing_spot
	p.global_position = spot.to_global(Vector3(0,1,2))
	for i in 20: await physics_frame
	await face(spot,spot.to_global(Vector3(0,.6,0)),1.9)
	check(p.target == spot,"对准钓位 %s" % [p.target])
	await shot("钓位")
	for third in [false,true]:
		p.third_person = third
		p.target.use()
		check(show.action == "钓鱼","抛竿")
		show.seconds = show.bite+.3
		for i in 3: await physics_frame
		await shot("咬钩"+str(int(third)))
		show.reel()
		show.seconds += .6
		for i in 3: await physics_frame
		await shot("提竿"+str(int(third)))
		show.finish()
		for i in 4: await physics_frame
		p._find_target()
	day.hour = 20
	var stall: Node3D = acts.stall_spots[0]
	p.global_position = stall.to_global(Vector3(0,1,2))
	for i in 20: await physics_frame
	await face(stall,stall.to_global(Vector3(0,.9,0)),1.6)
	check(p.target == stall,"对准烤串摊 %s" % [p.target])
	await shot("夜市")
	ui.travel.arrange(false)
	print("生活动作测试失败数 ",failures)
	quit(int(failures>0))
