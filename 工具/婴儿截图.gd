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
	if "家具" in OS.get_cmdline_user_args():
		await furniture()
		return
	if "手脚" in OS.get_cmdline_user_args():
		await hands_and_knees()
		return
	if "出院" in OS.get_cmdline_user_args() or "遛弯" in OS.get_cmdline_user_args() or "铺子" in OS.get_cmdline_user_args():
		await trips("出院" in OS.get_cmdline_user_args())
		return
	if "第一次" in OS.get_cmdline_user_args():
		await firsts()
		return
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

## 床和长凳，趴在地上看：改前改后同一个位置各拍一张。后面再写一个词，记在文件名里
func furniture() -> void:
	var tag: String = OS.get_cmdline_user_args()[-1]
	var st := pick("板楼", func(q): return q.wealth == 0 and Story.family_of(q) != "留守" and q.home.bays >= 3)
	st.born = world.day_night.date - 228
	st.last = world.day_night.date - 1
	p.life.data.story = st
	life._restored()
	var home = world.birth_home
	await frames(30)
	for q in [["床", Vector3(home.bed.position.x + 1.35, .03, 2.9), Vector3(home.bed.position.x, .3, 1.4)], ["长凳", Vector3(.9, .03, 2.7), Vector3(0, .3, .6)]]:
		p.global_position = home.to_global(q[1])
		look(home.to_global(q[2]))
		await frames(40)
		await snap("%s·%s" % [q[0], tag])
	bye()

## 第二步「手和膝盖」：抓、翻身、床底、举给大人看、追过来
func hands_and_knees() -> void:
	var st := pick("板楼", func(q): return Story.family_of(q) != "留守" and q.home.bays >= 3)
	st.born = world.day_night.date - 152
	st.last = world.day_night.date - 1
	p.life.data.story = st
	life._restored()
	var home = world.birth_home
	var nurse = life.household.nurse
	var hands = nurse.hands
	for i in range(1, 6): p.life.data.needs[i] = 95.0
	for q in life.household.people:
		q.plan = [[0.0, "陪你"]]
		life.household._settle_now(q)
	p.global_position = home.crib.global_position
	p.look_to(home.crib.global_rotation.y, .3)
	await frames(60)
	hands.take(hands.toys[1])
	await frames(40)
	look(nurse._awake()[0].actor.to_global(Vector3(0, 1.45, -.1)))
	await snap("躺着抓摇铃")
	hands.drop()
	p.global_position = home.to_global(Vector3(.1, .03, 2.5))
	p.look_to(home.global_rotation.y + PI, -.1)
	hands.angle = PI
	p.touch_keys = {KEY_W:1.0}
	await frames(50)
	await snap("趴着抬头")
	p.third_person = true
	p.look_to(p.lie_yaw + 2.6, -.3)
	await frames(40)
	await snap("趴着抬头·旁人看")
	p.third_person = false
	p.touch_keys = {}
	st.born = world.day_night.date - 228
	life._apply_age()
	for q in life.household.people:
		q.plan = [[0.0, "看电视"]]
		life.household._settle_now(q)
	nurse._rest = 90.0
	var find = hands.toys.filter(func(t): return t.told != "")[0]
	find.put(home.to_global(Vector3(home.bed.position.x + .05, .05, 1.2)))
	p.global_position = home.to_global(Vector3(home.bed.position.x + .45, .03, 1.7))
	await frames(40)
	look(find.global_position)
	await snap("床底下")
	var who = nurse._awake()[0]
	p.global_position = home.to_global(home.floor_near(who.at + Vector3(0, 0, .75)) + Vector3.UP * .03)
	hands.take(find)
	await frames(40)
	look(who.actor.to_global(Vector3(0, 1.3, -.1)))
	await snap("举给大人看")
	hands.drop()
	var stove: Vector3 = home.spots["灶台"].look
	p.global_position = home.to_global(home.floor_near(stove + Vector3(-.9, 0, 0)) + Vector3.UP * .03)
	nurse._start(who, "%s：哎！那儿烫，可不能去！" % nurse.NAMES[who.who], [["起"], ["追"], ["抱"], ["到", home.floor_near(nurse.RUG)], ["放", ""]])
	await wait(func(): return who.at.distance_to(nurse._you()) < 1.5, 20)
	look(who.actor.to_global(Vector3(0, 1.0, 0)))
	await snap("追过来")
	bye()

## 第三步「第一次」：第一声、扶站、松手走、抓周、眼皮合上
func firsts() -> void:
	var st := pick("板楼", func(q): return Story.family_of(q) == "工薪双职工" and q.home.bays >= 3)
	st.born = world.day_night.date - 300
	st.last = world.day_night.date - 1
	p.life.data.story = st
	life._restored()
	var home = world.birth_home
	var nurse = life.household.nurse
	var first = nurse.first
	for i in range(1, 6): p.life.data.needs[i] = 95.0
	for q in life.household.people:
		q.plan = [[0.0, "陪你"]]
		life.household._settle_now(q)
	p.global_position = home.to_global(Vector3(0, .03, 2.4))
	await frames(90)
	look(life.household.people[1].actor.to_global(Vector3(0, 1.2, -.1)))
	await frames(5)
	first.speak()
	await frames(50)
	look(life.household.people[1].actor.to_global(Vector3(0, 1.4, -.1)))
	await snap("第一声·改后")
	for q in life.household.people:
		q.plan = [[0.0, "看手机"]]
		life.household._settle_now(q)
	st.born = world.day_night.date - 355
	life._apply_age()
	p.global_position = home.to_global(Vector3(0, .03, 1.4))
	p.look_to(home.global_rotation.y, -.25)
	await frames(30)
	first._hold_on(first._square(first._ahead()))
	nurse._rest = 0.0
	await frames(60)
	await snap("扶着站起来")
	await wait(func(): return nurse.who != null and nurse.steps[0][0] == "迎" and nurse.who.at.distance_to(nurse._meet) < .1, 15)
	p.third_person = true
	p.look_to(home.global_rotation.y + .75, -.3)
	await frames(40)
	await snap("扶着站·旁人看")
	p.third_person = false
	first.take_offer()
	look(nurse.who.actor.to_global(Vector3(0, 1.0, 0)))
	p.touch_keys = {KEY_W:1.0}
	await frames(35)
	first.lean = .3
	await snap("学走路·改后")
	p.touch_keys = {}
	nurse.reset()
	st.born = world.day_night.date - 366
	world.day_night.hour = 9.5
	life._restored()
	p.global_position = home.to_global(Vector3(0, .03, 1.75))
	await frames(120)
	look(home.to_global(Vector3(0, .15, 3.2)))
	await snap("抓周")
	st.zhua = "空手"
	world.day_night.hour = 21.0
	p.global_position = home.crib.global_position
	p.look_to(home.crib.global_rotation.y, .2)
	await frames(30)
	nurse._rest = 99.0
	first._still = 7.0
	await frames(3)
	await snap("眼皮往下耷拉")
	bye()

## 第四步「出门」：产房、坐车、楼下的邻居、自家铺子
func trips(first_day: bool) -> void:
	if not first_day:
		await outing()
		return
	var from := Vector2(-1090, 248)
	for i in 3000:
		var st := born(i)
		if st.wealth == 1 and Story.at_home(st, 0) and Story.at_home(st, 1) and Vector2(st.home.x, st.home.z).distance_to(from) < 4000 and st.home.kind == "板楼":
			life.start_life(i)
			break
	await wait(func(): return life.active() and not p.locked and world._curtain.modulate.a < .01, 15)
	world.day_night.hour = 10.0
	var trip = life.household.nurse.trip
	var nurse = life.household.nurse
	await frames(110)
	look(life.hospital.to_global(Vector3(-20.2, 1.35, -5.78)))
	await frames(8)
	await snap("产房")
	trip._take()
	await wait(func(): return nurse.steps and nurse.steps[0][0] == "走" and p.global_position.distance_to(trip.car.ride.global_position) < 9, 120)
	look(trip.car.ride.global_position + Vector3.UP * .8)
	await frames(8)
	await snap("走到车跟前")
	await wait(func(): return trip.car.aboard, 80)
	await frames(400)
	await snap("坐车回家")
	bye()

func outing() -> void:
	world.day_night.hour = 10.0
	for i in 2000:
		var st := born(i)
		if st.home.kind != "板楼" or load("res://脚本/小铺.gd").of(st).is_empty() or st.fjob != "开小卖部的": continue
		st.born = world.day_night.date - 130
		st.last = world.day_night.date - 1
		p.life.data.story = st
		life._restored()
		p.global_position = life.landing().global_position
		life.household.refresh()
		break
	world.day_night.hour = 10.0
	var nurse = life.household.nurse
	var trip = nurse.trip
	await wait(func(): return trip.shop != null and trip.neighbours.size() == 2, 25)
	for i in range(1, 6): p.life.data.needs[i] = 95.0
	nurse._start(nurse._awake()[0], "", [["起"], ["来"], ["抱"]] + trip.stroll())
	if "铺子" in OS.get_cmdline_user_args():
		for k in 2: trip._told_today("邻居%d" % k)
	else:
		await wait(func(): return nurse.steps and nurse.steps[0][0] == "串门", 150)
		await frames(60)
		look(trip.neighbours[nurse.steps[0][1]].actor.to_global(Vector3(0, 1.3, 0)))
		await frames(5)
		await snap("楼下的邻居")
		bye()
		return
	await wait(func(): return nurse.steps and nurse.steps[0] == ["走", "铺子"] and p.global_position.distance_to(trip.shop.global_position) < 7, 90)
	print("拍 ", trip.stage, nurse.steps, " 点 ", world.day_night.hour, " 铺子开着 ", trip.shop.open, " 计划 ", trip._plans)
	look(trip.shop.to_global(Vector3(0, 1.6, 0)))
	await frames(5)
	await snap("自家铺子")
	await wait(func(): return nurse.steps and nurse.steps[0][0] == "守店" and trip.shop.customer != null, 150)
	await frames(80)
	look(trip.shop.customer.to_global(Vector3(0, 1.3, 0)))
	await frames(5)
	await snap("提篮里看店")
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
