extends "res://工具/婴儿测试.gd"
## 婴儿时期第二步「手和膝盖」：抓、扔、大人捡，翻身抬头，钻床底找旧物，溜出视线被找回来，爬出家门被追回来。
## Godot --headless --fixed-fps 60 --script res://工具/婴儿手脚测试.gd -- 抓扔
## 后面写 抓扔、翻身、旧物、溜走、灶台、出门、各家，只测一类；不写全测。先设 DREAM_TEST=1，APPDATA 指向空目录。
var hands:
	get: return nurse.hands

func run() -> void:
	var want := Array(OS.get_cmdline_user_args())
	change_scene_to_file("res://场景/主场景.tscn")
	for i in 30: await physics_frame
	ui = current_scene.get_node("界面")
	life = ui.life_story
	world = ui.travel
	p = ui.player
	world.day_night.date = 20622
	world.day_night.hour = 10.0
	await world.go(true, world.city.get_node("进城的地方"))
	for q in {"抓扔":toss, "翻身":roll_over, "旧物":treasure, "溜走":sneak, "灶台":stove, "出门":escape, "各家":homes}.keys():
		if want.is_empty() or q in want: await {"抓扔":toss, "翻身":roll_over, "旧物":treasure, "溜走":sneak, "灶台":stove, "出门":escape, "各家":homes}[q].call()
	unload_current_scene()
	await frames(5)
	print("婴儿手脚测试完成，失败 %d 项" % fails)
	quit(1 if fails else 0)

func toy(title: String) -> RigidBody3D:
	for t in hands.toys:
		if t.title == title: return t
	return null

func look_at_it(at: Vector3) -> void:
	var to := at - p.eye()
	p.look_to(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))

## 看着它，按一下 E 抓起来
func pick_up(t: RigidBody3D) -> bool:
	look_at_it(t.global_position)
	await step_frames(4)
	if p.target != t: return false
	p.target.use()
	await step_frames(25)
	return hands.grasp == t

func fling() -> void:
	keys([KEY_E])
	await step_frames(4)
	for i in 6:
		p.look_to(p._yaw + .05, minf(p._pitch + .03, .6))
		await step_frames(1)
	keys([])
	await step_frames(2)

## 所有大人都按 act 过日子，钟点停在这儿
func everyone(act: String) -> void:
	for q in life.household.people:
		q.plan = [[0.0, act]]
	life.household._day = life.day.date
	for q in life.household.people: life.household._settle_now(q)

## 沿着看得见的路爬到那儿。爬得慢，路线用大人的格子，最后一段直着去
func crawl_to(at: Vector3, near: float, sec: float) -> bool:
	var home = world.birth_home
	for i in int(sec * 60):
		var you: Vector3 = home.to_local(p.global_position)
		if Vector2(you.x - at.x, you.z - at.z).length() < near:
			keys([])
			return true
		if p.held or p.locked: break
		var path = home.route(you, at)
		var goal: Vector3 = at
		for q in path:
			if Vector2(q.x - you.x, q.z - you.z).length() > .16:
				goal = q
				break
		if home.floor_near(at).distance_to(at) > .15 and home.floor_near(at).distance_to(you) < .25: goal = at
		if home.floor_near(you).distance_to(you) > .2: goal = at
		p.look_to(home.global_rotation.y + atan2(-(goal.x - you.x), -(goal.z - you.z)), -.1)
		keys([KEY_W])
		await step_frames(1)
	keys([])
	return false

func toss() -> void:
	var st := pick("板楼", func(q): return Place.traits_of(q)[0] == 0 or true)
	await settle(st, 5)
	everyone("陪你")
	var home = world.birth_home
	await step_frames(30)
	var ball := toy("摇铃")
	var surface: float = home.crib.position.y
	check(p.lying and nurse.in_crib() and absf(home.to_local(p.global_position).y - surface) < .01, "五个月躺在摇篮软垫上")
	for t in [ball, toy("布老虎")]:
		var bottom: float = t.position.y - t.KINDS[t.title][0].y * .5
		check(absf(bottom - surface) < .01, "%s底部 %.3f 贴着软垫 %.3f" % [t.title, bottom, surface])
	check(await pick_up(ball), "看着摇铃按 E 就攥住了")
	check(ball.global_position.distance_to(p.eye()) < .5 and p.full == "松手" or p.full.begins_with("给"), "攥在手里跟着视线走，准星提示「%s」" % p.full)
	keys([KEY_SPACE])
	await step_frames(4)
	keys([])
	await step_frames(4)
	check(hands._mouth > 0, "点一下空格塞进嘴里")
	await step_frames(170)
	# 扔出去，大人捡回来，扔多了就收走
	var back := 0
	var taken := false
	for i in 9:
		if hands.grasp != ball: break
		p.look_to(home.global_rotation.y + PI * .5, .1)
		await step_frames(20)
		await fling()
		if hands.grasp == ball:
			nurse._say("没扔出去", 0, 1)
			break
		if i == 0:
			await step_frames(50)
			check(ball.position.distance_to(home.crib.position) > .8, "甩一下扔出摇篮 %.2f 米" % ball.position.distance_to(home.crib.position))
		if not await until(func(): return hands.grasp == ball or ball.away > 0, 45): break
		if ball.away > 0:
			taken = true
			break
		back += 1
	check(back >= 3 and taken, "大人走过来捡回来递到手里，捡了 %d 回以后笑着收走" % back)
	await until(func(): return nurse.who == null, 5)
	check(nurse.who == null and ball.position.y > .7, "收走的放在台子上 %s" % ball.position)
	ball.away = .01
	await step_frames(60)
	check(ball.position.distance_to(home.crib.position) < .7, "过一阵又回到摇篮里")
	# 被抱着也能抓、能扔
	await cry_for_help()
	await until(func(): return nurse.steps and nurse.steps[0][0] == "歇", 60)
	hands.take(toy("布老虎"))
	await step_frames(30)
	p.look_to(nurse.who.actor.global_rotation.y, .1)
	await step_frames(20)
	await fling()
	check(hands.grasp == null and p.held, "在怀里也能扔")
	check(await until(func(): return hands.grasp == toy("布老虎") and p.held, 30), "抱着你走过去捡起来，再递给你")
	hands.drop()
	st.born = life.day.date - 30
	life._apply_age()
	check(not hands.can_grab(toy("布老虎")), "满月时手还不听使唤")

func roll_over() -> void:
	var st := pick("板楼")
	await settle(st, 5)
	everyone("陪你")
	p.global_position = world.birth_home.to_global(Vector3(0, .03, 2.4))
	await step_frames(20)
	keys([KEY_D])
	await step_frames(150)
	check(not hands.prone(), "头一回光往一边使劲翻不过去（%.2f）" % hands.angle)
	var top: float = 0
	for i in 8:
		keys([KEY_A] if i % 2 else [KEY_D])
		for j in 48:
			await step_frames(1)
			top = maxf(top, absf(hands.angle))
			if hands.prone(): break
		if hands.prone(): break
	keys([])
	await step_frames(90)
	check(hands.prone() and life.s.get("rolled", 0) == 1, "左右晃几下就翻过去了，记进档案（最大 %.2f）" % top)
	check(p.eye().y - p.global_position.y < .12, "趴着脸贴着地毯")
	keys([KEY_W])
	await step_frames(60)
	check(hands.lift > .9 and p._cam_y > .22, "按 W 撑起头来")
	await until(func(): return hands.lift < .05, 9)
	check(hands.lift < .05, "撑久了脖子酸，自己掉下去")
	keys([])
	await step_frames(120)
	var before: int = life.s.rolled
	var at := p.global_position
	for i in 14:
		keys([KEY_D] if i % 2 else [KEY_A])
		await step_frames(48)
		if life.s.rolled >= before + 2: break
	keys([])
	check(life.s.rolled > before, "还能翻回来")
	life.s.rolled = 5
	hands.angle = 0.0
	hands._turning = 0.0
	await step_frames(30)
	at = p.global_position
	keys([KEY_D])
	await step_frames(120)
	keys([])
	check(hands.prone(), "练熟了一把就翻过去")
	check(p.global_position.distance_to(at) > .12, "翻一下在地上挪出去 %.2f 米" % p.global_position.distance_to(at))
	check(Story.valid(life.s), "翻身次数通过存档校验")

func treasure() -> void:
	var st := pick("板楼", func(q): return Story.family_of(q) != "留守" and q.home.bays >= 3)
	await settle(st, 7.5)
	everyone("看电视")
	var home = world.birth_home
	nurse._rest = 900.0   # 这一份只看床底，大人别来找
	var under = null
	for t in hands.toys:
		if t.told and absf(t.position.x - home.bed.position.x) < .8: under = t
	if under == null:   # 这家刚好没往床底藏，挪一样过去
		for t in hands.toys:
			if t.told: under = t
		under.put(home.to_global(Vector3(home.bed.position.x + .35, .05, 1.1)))
	check(hands.toys.filter(func(t): return t.told != "").size() >= 3, "家里藏着 %s" % [hands.toys.filter(func(t): return t.told != "").map(func(t): return t.title)])
	p.global_position = home.to_global(Vector3(home.bed.position.x + 1.25, .03, 2.2))
	await step_frames(10)
	check(absf(p._cam_y - .32) < .03, "外头爬着，眼睛 %.2f 米高" % p._cam_y)
	look_at_it(under.global_position)
	keys([KEY_W])
	var low := 1.0
	for i in 200:
		await step_frames(1)
		low = minf(low, p._cam_y)
		if hands.can_grab(under) and home.to_local(p.global_position).x < home.bed.position.x + .4: break
	keys([])
	check(hands.hidden_under() and low < .24, "钻进床底，自己低下头（眼睛 %.2f 米）" % low)
	check(await pick_up(under), "摸到了%s" % under.title)
	p.global_position = home.to_global(home.floor_near(Vector3(0, 0, 2.2)) + Vector3.UP * .03)
	await step_frames(30)
	var who = nurse._awake()[0]
	var face: Vector3 = who.actor.to_global(Vector3(0, 1.4, -.1))
	var close: Vector3 = who.at + Vector3(0, .03, .7)
	p.global_position = home.to_global(home.floor_near(close) + Vector3.UP * .03)
	await step_frames(5)
	look_at_it(face)
	await step_frames(5)
	check(p.full.begins_with("给"), "举着看大人，提示「%s」" % p.full)
	keys([KEY_E])
	await step_frames(5)
	keys([])
	await step_frames(5)
	check(under.title in life.s.get("finds", []) and hands.grasp == under, "大人讲了来历：%s" % under.told)
	check(Story.valid(life.s), "找到的旧物通过存档校验")
	life.household.refresh()
	check(toy(under.title).position.z > 2.8 and hands.grasp == null, "找到过的，重新进来就摆在地毯边上")

func sneak() -> void:
	var st := pick("板楼", func(q): return Story.family_of(q) != "留守" and q.home.bays >= 3)
	await settle(st, 7.5)
	everyone("洗碗")
	var home = world.birth_home
	for q in life.household.people:
		if q != nurse._awake()[0]: q.plan = [[0.0, "上班"]]
	await step_frames(5)
	for q in life.household.people: life.household._settle_now(q)
	needs(95)
	p.global_position = home.to_global(Vector3(0, .03, 2.4))
	var mum = nurse._awake()[0]
	check(nurse._awake().size() == 1 and mum.act == "洗碗", "只有%s在，正洗着碗" % nurse.NAMES[mum.who])
	var bed: Vector3 = Vector3(home.bed.position.x + 1.25, 0, 2.2)
	check(await crawl_to(bed, .3, 25), "趁洗碗爬进卧室 %s" % home.to_local(p.global_position))
	check(not nurse.sees(mum) and nurse.who == null, "溜出了视线")
	look_at_it(home.to_global(Vector3(home.bed.position.x, .1, 1.9)))
	keys([KEY_W])
	await until(func(): return home.to_local(p.global_position).x < home.bed.position.x + .4, 5)
	keys([])
	check(hands.hidden_under(), "钻到床底下")
	nurse.unseen = maxf(nurse.unseen, 26.0)
	check(await until(func(): return nurse.who == mum, 12), "太久没看见，放下碗来找")
	check(await until(func(): return nurse.who == null or nurse.steps[0][0] == "逗", 45), "一处一处找到床边，装作找不着")
	check(await until(func(): return p.held, 15), "从床底抱出来")
	check(await until(func(): return nurse.who == null, 25), "抱回地毯上放下")
	check(home.to_local(p.global_position).distance_to(Vector3(0, 0, 2.6)) < .9 and nurse.caught == 1, "人在地毯上 %s" % home.to_local(p.global_position))

func stove() -> void:
	var st := pick("板楼", func(q): return q.home.bays >= 3)
	await settle(st, 7.5)
	everyone("做饭")
	needs(95)
	var home = world.birth_home
	var look: Vector3 = home.spots["灶台"].look
	p.global_position = home.to_global(home.floor_near(look + Vector3(-1.6, 0, 0)) + Vector3.UP * .03)
	await step_frames(10)
	check(nurse.danger() == "" and nurse.who == null, "离灶台还远，没人管")
	look_at_it(home.to_global(Vector3(look.x, .2, look.z)))
	keys([KEY_W])
	var ok := await until(func(): return nurse.who != null, 20)
	check(ok, "爬到灶台跟前，听见一声「哎！」")
	check(await until(func(): return p.held, 15), "被抄起来")
	# 半路打挺还是能下来
	keys([KEY_S])
	check(await until(func(): return not p.held, 5), "打挺照样能下来")
	keys([])
	check(await until(func(): return nurse.who == null, 6), "放下就去忙自己的")

func escape() -> void:
	for kind in ["板楼", "高层", "平房"]:
		var st := pick(kind)
		await settle(st, 7.5)
		everyone("看电视")
		needs(95)
		var home = world.birth_home
		var door: Door = home.get_node("家门")
		var d: float = home.plan.d
		# 开着门的时候爬出去
		p.global_position = home.to_global(Vector3(0, .03, d - .5))
		door.restore_open(true)
		nurse._rest = 6.0
		p.look_to(home.global_rotation.y + PI, 0)
		keys([KEY_W])
		var out := await until(func(): return not life.at_home() and home.to_local(p.global_position).z > d + .5, 5)
		if kind == "板楼": p.look_to(home.global_rotation.y + PI + .6, 0)
		await step_frames(60)
		keys([])
		check(out and not life.at_home(), "%s　从开着的门爬了出去 %s" % [kind, home.to_local(p.global_position)])
		door.toggle()
		check(await until(func(): return nurse.who != null, 9), "%s　屋里发现孩子不见了" % kind)
		check(await until(func(): return p.held, 20), "%s　开门追出来抱起" % kind)
		if kind == "板楼":
			keys([KEY_S])
			check(await until(func(): return not p.held, 5) and not life.at_home(), "板楼　在楼道里打挺，就放在楼道里")
			keys([])
			await step_frames(90)
			check(nurse.who != null and not p.held, "板楼　大人在旁边跟着，不丢下你")
			keys([KEY_SPACE])
			await until(func(): return p.held, 12)
			keys([])
		check(await until(func(): return nurse.who == null and life.at_home(), 25), "%s　抱回家放下 %s" % [kind, home.to_local(p.global_position)])
		check(await until(func(): return not door.is_open, 3), "%s　门也关上了" % kind)

func homes() -> void:
	for kind in Place.KINDS:
		var seen := {}
		for i in 600:
			if seen.size() >= 3: break
			var st := born(i)
			var key := "%d%d%s" % [st.home.bays, st.wealth, Story.family_of(st) == "留守"]
			if st.home.kind != kind or seen.has(key): continue
			seen[key] = true
			await settle(st, 7.5)
			await step_frames(60)
			var home = world.birth_home
			var bad := []
			for t in hands.toys:
				# 落在屋里，不在柜子里，趴在旁边够得着
				var at: Vector3 = t.position
				var spot: Vector3 = home.floor_near(at)
				if at.y < -.05 or at.y > .7 or Vector2(at.x - spot.x, at.z - spot.z).length() > 1.25 or t.told and at.y > .2: bad.append([t.title, at.snapped(Vector3.ONE * .01)])
			check(bad.is_empty() and hands.toys.size() >= 7, "%s %s（%s）　%d 样东西都在够得着的地方 %s" % [kind, key, Story.family_of(st), hands.toys.size(), bad])
