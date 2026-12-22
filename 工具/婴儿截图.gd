extends "res://工具/家人测试.gd"
## 婴儿时期的实拍：回到家、哭来大人、抱着去窗前、喂奶、换尿布。存到 .godot/婴儿截图/。
## 先设 DREAM_TEST=1，APPDATA 指向空目录：Godot --windowed --fixed-fps 60 --script res://工具/婴儿截图.gd -- 落地
func snap(title: String) -> void:
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://.godot/婴儿截图")
	root.get_texture().get_image().save_png("res://.godot/婴儿截图/%s.png" % title)

func run() -> void:
	Saves.fresh_life = false
	change_scene_to_file("res://场景/主场景.tscn")
	for i in 30: await physics_frame
	ui = current_scene.get_node("界面")
	life = ui.life_story
	world = ui.travel
	p = ui.player
	world.day_night.date = 20622
	world.day_night.hour = 10.6
	await world.go(true, world.city.get_node("进城的地方"))
	var st := pick("板楼", func(q): return q.home.bays >= 3 and q.home.floor > 2)
	st.born = world.day_night.date
	st.last = st.born - 1
	p.life.data.story = st
	life._restored()
	await life._go_home("回到家了")
	await frames(200)
	await snap("落地" + "".join(OS.get_cmdline_user_args()))
	if "只拍落地" in OS.get_cmdline_user_args(): return bye()
	var nurse = life.household.nurse
	var home = world.birth_home
	for i in range(1, 6): p.life.data.needs[i] = 90.0
	p.touch_keys = {KEY_SPACE:1.0}
	await wait(func(): return nurse.steps and nurse.steps[0][0] == "抱", 30)
	look(nurse.who.actor.to_global(Vector3(0, 1.2, 0)))
	await frames(24)
	await snap("俯身来抱")
	await wait(func(): return nurse.held, 10)
	p.touch_keys = {}
	await wait(func(): return nurse.steps[0][0] == "歇", 30)
	look(nurse.who.actor.to_global(Vector3(0, 1.62, -.1)))
	await snap("怀里看大人")
	p.look_to(nurse.who.actor.global_rotation.y, -.1)
	await snap("怀里看前面")
	p.third_person = true
	p.look_to(nurse.who.actor.global_rotation.y + 2.6, -.1)
	await frames(30)
	await snap("旁人看")
	p.third_person = false
	nurse.who.at = home.floor_near(Vector3(0, 0, 1.4))
	p.look_to(home.global_rotation.y, .05)
	await frames(80)
	await snap("窗前")
	for q in [["饿", [1, 2], "喂"], ["尿", [4], "看尿布"]]:
		for i in range(1, 6): p.life.data.needs[i] = 90.0
		for i in q[1]: p.life.data.needs[i] = 15.0
		nurse._tried.clear()
		nurse._try(q[0])
		await wait(func(): return nurse.steps[0][0] == q[2] and nurse.t > 2.2, 40)
		look(nurse.who.actor.to_global(Vector3(0, 1.45, -.1)))
		await snap(q[2])
		p.third_person = true
		p.look_to(nurse.who.actor.global_rotation.y + 2.5, -.25)
		await frames(30)
		await snap(q[2] + "·旁人看")
		p.third_person = false
	bye()

func bye() -> void:
	unload_current_scene()
	await frames(5)
	quit()

func look(at: Vector3) -> void:
	var to := at - p.eye()
	p.look_to(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))

func wait(done: Callable, sec: float) -> void:
	for i in int(sec * 60):
		if done.call(): return
		await physics_frame
		await process_frame
