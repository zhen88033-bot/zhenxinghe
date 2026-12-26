extends "res://工具/洗澡辅食截图.gd"
## 婴儿车的实拍，存到 .godot/婴儿截图/。
## 先设 DREAM_TEST=1，APPDATA 指向空目录：Godot --windowed --fixed-fps 60 --script res://工具/婴儿车截图.gd -- 坐（或 推）

func run() -> void:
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
	if "推" in OS.get_cmdline_user_args(): await push()
	else: await sit()
	bye()

func down(months: float):
	await settle(months)
	var trip = nurse.trip
	await wait(func(): return trip.pram and trip.pram.placed and trip.neighbours.size() == 2, 20)
	nurse._start(nurse._awake()[0], "", [["起"], ["来"], ["抱"]] + trip.stroll())
	await wait(func(): return nurse.steps and nurse.steps[0][0] == "溜达", 90)
	for k in 2: trip._told_today("邻居%d" % k)
	for i in range(1, 6): p.life.data.needs[i] = 90.0
	return trip.pram

func sit() -> void:
	var pram = await down(6.0)
	look(pram.to_global(Vector3(0, .5, 0)))
	await frames(20)
	await snap("婴儿车·在怀里看见")
	pram.use()
	await wait(func(): return pram.on and nurse.steps[0][0] == "溜达", 30)
	p.look_to(pram.global_rotation.y, -.1)
	await frames(60)
	await snap("婴儿车·坐在里头")
	p.touch_keys = {KEY_W:1.0}
	await frames(150)
	await snap("婴儿车·推着走")
	await others(pram.global_rotation.y + 1.2, -.15)
	await snap("婴儿车·旁人看")
	p.touch_keys = {}
	p.third_person = false
	pram._want_hood = 0.0
	p.look_to(pram.global_rotation.y, .55)
	await frames(70)
	await snap("婴儿车·折了篷看天")

func push() -> void:
	var pram = await down(20.0)
	for t in nurse.hands.toys: if t.title == "布老虎": nurse.hands.take(t)
	p.touch_keys = {KEY_S:1.0}
	await wait(func(): return not nurse.held, 10)
	p.touch_keys = {}
	await frames(60)
	p.global_position = pram.to_global(Vector3(0, .05, .95))
	p.velocity = Vector3.ZERO
	look(pram.to_global(Vector3(0, .6, 0)))
	await frames(40)
	pram.take(nurse.hands.grasp)
	await frames(10)
	await snap("婴儿车·布老虎坐车")
	pram.push_on()
	p.touch_keys = {KEY_W:1.0}
	await frames(80)
	await snap("婴儿车·自己推")
	await others(pram.global_rotation.y + 1.0, -.1)
	await snap("婴儿车·自己推旁人看")
	p.touch_keys = {}
