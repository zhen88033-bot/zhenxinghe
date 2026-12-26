extends "res://工具/婴儿截图.gd"
## 洗澡、辅食的实拍，存到 .godot/婴儿截图/。
## 先设 DREAM_TEST=1，APPDATA 指向空目录：Godot --windowed --fixed-fps 60 --script res://工具/洗澡辅食截图.gd -- 洗澡（或 辅食、回顾）
var home
var nurse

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
	await settle(9)
	if "辅食" in OS.get_cmdline_user_args(): await table()
	elif "回顾" in OS.get_cmdline_user_args(): await review()
	else: await tub()
	bye()

func settle(months: float) -> void:
	var st := pick("板楼", func(q): return Story.family_of(q) == "工薪双职工" and q.home.bays >= 3)
	st.born = world.day_night.date - int(months * 30.44)
	st.last = world.day_night.date - 1
	p.life.data.story = st
	life._restored()
	p.global_position = life.landing().global_position
	home = world.birth_home
	nurse = life.household.nurse
	for q in life.household.people:
		q.plan = [[0.0, "陪你"]]
		life.household._settle_now(q)
	for i in range(1, 6): p.life.data.needs[i] = 90.0
	await frames(120)

func others(turn: float, tilt: float) -> void:
	p.third_person = true
	p.look_to(turn, tilt)
	await frames(45)

func tub() -> void:
	var bath = nurse.bath
	p.global_position = home.to_global(home.floor_near(bath.prop.position + (Vector3(0, 0, 2.4) - bath.prop.position).normalized() * .8) + Vector3.UP * .03)
	await frames(10)
	look(bath.prop.global_position + Vector3.UP * .1)
	await frames(10)
	await snap("澡盆·爬到跟前")
	nurse._rest = 0.0
	bath.pat()
	await wait(func(): return nurse.steps and nurse.steps[0][0] == "放水" and nurse.t > 3, 20)
	look(bath.prop.global_position + Vector3.UP * .5)
	await snap("澡盆·放水")
	await wait(func(): return bath.on and nurse.steps[0][0] == "洗", 40)
	await wait(func(): return nurse.t > 1.6, 10)
	look(nurse.who.actor.to_global(Vector3(0, .75, 0)))
	await snap("洗澡·舀水冲")
	await wait(func(): return nurse.t > 8.5, 10)
	p.look_to(bath.prop.global_rotation.y, -.75)
	await snap("洗澡·低头看水")
	bath.energy = 1.0
	bath.slap()
	for i in 9: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/婴儿截图/洗澡·拍水.png")
	p.look_to(atan2(p.eye().x - nurse.who.actor.global_position.x, p.eye().z - nurse.who.actor.global_position.z), -.35)
	bath.energy = 1.0
	bath.flinch = 0.0
	bath.slap()
	for i in 14: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/婴儿截图/洗澡·溅一脸.png")
	await others(bath.prop.global_rotation.y + 1.1, -.3)
	await snap("洗澡·旁人看")
	p.third_person = false
	bath.climb_out()
	p.look_to(p._yaw, -.1)
	p.touch_keys = {KEY_W:1.0}
	await frames(110)
	p.touch_keys = {}
	look(nurse.who.actor.to_global(Vector3(0, .9, 0)))
	await snap("洗澡·翻出来追")
	await wait(func(): return nurse.steps and nurse.steps[0][0] == "擦" and nurse.t > 2.2, 25)
	await snap("洗澡·毛巾")

func table() -> void:
	var meal = nurse.meal
	p.life.data.needs[1] = 40.0
	p.global_position = home.to_global(meal.side + Vector3.UP * .03)
	await frames(10)
	look(meal.prop.global_position + Vector3.UP * .45)
	await frames(10)
	await snap("餐椅·地上看")
	nurse._rest = 0.0
	nurse._start(nurse._awake()[0], "", [["起"], ["来"], ["抱"]] + meal.to_table())
	await wait(func(): return meal.on and meal.phase == "等" and meal._t > 1, 60)
	look(nurse.who.actor.to_global(Vector3(0, 1.35, -.1)))
	await snap("辅食·勺子递过来")
	p.look_to(meal.prop.global_rotation.y, -.55)
	await frames(20)
	await snap("辅食·看着碗")
	await others(meal.prop.global_rotation.y + 1.2, -.15)
	await snap("辅食·旁人看")
	p.third_person = false
	await wait(func(): return meal.phase == "等", 10)
	meal.snatch()
	p.look_to(meal.prop.global_rotation.y, -.6)
	await frames(60)
	await snap("辅食·自己拿勺")
	meal._go("自己")
	nurse.hands.let_loose()
	meal._drop_spoon()
	for i in 4:
		meal.dig()
		await frames(10)
	await frames(60)
	p.look_to(meal.prop.global_rotation.y, -.5)
	await snap("辅食·扣了碗")

func review() -> void:
	life.s.comfort = "小鸭子"
	life.s.born = world.day_night.date - 26000
	life.s.alive = false
	life._show_review()
	await snap("一生回顾")
