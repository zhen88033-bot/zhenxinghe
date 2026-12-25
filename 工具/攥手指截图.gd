extends "res://工具/家人测试.gd"
## 产房里攥手指的实拍：旁人看、凑近看、自己看，攥住前后各一张。存到 .godot/攥手指/。
## 先设 DREAM_TEST=1，APPDATA 指向空目录：Godot --windowed --fixed-fps 60 --script res://工具/攥手指截图.gd -- 改后
## 后面再写「单亲」，拍床边只有一个人的那户。
func snap(title: String) -> void:
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://.godot/攥手指")
	root.get_texture().get_image().save_png("res://.godot/攥手指/%s.png" % title)

func wait(done: Callable, sec: float) -> void:
	for i in int(sec * 60):
		if done.call(): return
		await physics_frame

func run() -> void:
	var tag := "·".join(OS.get_cmdline_user_args())
	var single := "单亲" in OS.get_cmdline_user_args()
	Saves.fresh_life = false
	change_scene_to_file("res://场景/主场景.tscn")
	for i in 30: await physics_frame
	ui = current_scene.get_node("界面")
	life = ui.life_story
	world = ui.travel
	p = ui.player
	world.day_night.date = 20622
	world.day_night.hour = 10.0
	await world.go(true, world.city.get_node("进城的地方"))
	for i in 3000:
		var st := born(i)
		if st.home.kind != "板楼" or (Story.family_of(st) == "单亲") != single: continue
		if not single and not (Story.at_home(st, 0) and Story.at_home(st, 1)): continue
		life.start_life(i)
		break
	await wait(func(): return life.active() and not p.locked and world._curtain.modulate.a < .01, 15)
	world.day_night.hour = 10.0
	var trip = life.household.nurse.trip
	await frames(115)
	for held in [false, true]:
		if held:
			trip.grip()
			await frames(60)
			var tip: Vector3 = trip._list[-1].actor.suit.fingertip()
			print("手指离手心 %.3f 米，肩膀送出去 %.3f" % [tip.distance_to(p.baby.holding.at), p.baby.arms[p.baby.holding.i].position.distance_to(Vector3(.11 * (p.baby.holding.i * 2 - 1), .183, 0))])
		var word := "攥住" if held else "伸手"
		var side: float = signf(life.hospital.to_local(trip._list[-1].actor.global_position).x + 21)
		p.third_person = true
		p.preferences.follow = 3.25
		p.look_to(p.lie_yaw - .45 * side, -.55)
		await frames(40)
		await snap("%s·旁人看·%s" % [word, tag])
		p.preferences.follow = 1.0
		p.look_to(p.lie_yaw + .5 * side, -.6)
		await frames(40)
		await snap("%s·凑近看·%s" % [word, tag])
		p.third_person = false
		p.look_to(p.lie_yaw - 1.15 * side, .22)
		await frames(20)
		await snap("%s·自己看·%s" % [word, tag])
		if trip._list[-1].actor.suit.get("point"):   # 小手的特写
			ui.hide()
			p.cam.fov = 28
			var to: Vector3 = p.baby.holding.at - p.eye()
			p.look_to(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
			await frames(4)
			await snap("%s·特写·%s" % [word, tag])
			p.cam.fov = 72
			ui.show()
	unload_current_scene()
	await frames(5)
	quit()
