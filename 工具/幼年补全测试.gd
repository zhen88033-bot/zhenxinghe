extends "res://工具/学步测试.gd"
## 婴幼儿时期后补的几样：刚出生的模糊视野、窗帘后头躲猫猫、对门邻居抱回来、楼下的小伙伴、安抚物进幼儿园、搬家的纸箱。
## Godot --headless --fixed-fps 60 --script res://工具/幼年补全测试.gd -- 视野
## 后面写 视野、窗帘、各家窗帘、对门、院外、高层对门、别墅院外、伙伴、午睡、搬家，只测一类；不写全测。先设 DREAM_TEST=1，APPDATA 指向空目录。
const Sight := preload("res://脚本/新生儿视野.gd")
const Drape := preload("res://脚本/落地帘.gd")
const Keep := preload("res://脚本/随身.gd")
var trip:
	get: return nurse.trip
var keep:
	get: return life.keep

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
	var all := {"视野":newborn, "窗帘":curtain, "各家窗帘":curtains, "对门":aunt.bind("板楼"), "院外":aunt.bind("平房"), "高层对门":aunt.bind("高层"), "别墅院外":aunt.bind("别墅"), "伙伴":pal, "午睡":nap, "搬家":moving}
	for q in all:
		if want.is_empty() or q in want:
			print("—— ", q)
			await all[q].call()
	unload_current_scene()
	await frames(5)
	print("幼年补全测试完成，失败 %d 项" % fails)
	quit(1 if fails else 0)

func newborn() -> void:
	check(Sight.blur_at(0) == 1 and Sight.blur_at(.21) < .35 and Sight.blur_at(.21) > .1 and Sight.blur_at(.42) == 0, "出生那天最糊，两个半月轻了，五个月看清")
	await settle(pick("板楼"), 0)
	await step_frames(5)
	var eye = nurse.sight
	check(eye.visible and p.cam.attributes == eye._lens and eye._lens.dof_blur_far_distance < 1.0, "刚出生，一米外就糊")
	ui.settings.v.newborn = false
	await step_frames(3)
	check(not eye.visible and p.cam.attributes == null, "设置里关掉，马上就清楚")
	ui.settings.v.newborn = true
	await settle(pick("板楼"), 5)
	await step_frames(5)
	check(not nurse.sight.visible and p.cam.attributes == null, "五个月，看清了")

func _hang() -> bool: return await until(func(): return play.drape != null, 3)

func curtain() -> void:
	await toddler(2.2)
	check(await _hang(), "窗边挂着落地帘")
	if play.drape == null: return
	var home = world.birth_home
	var d = play.drape
	at_spot(d.spot + Vector3(0, 0, .75))
	p.look_to(home.global_rotation.y, 0)
	keys([KEY_W])
	var went := await until(func(): return d.behind, 4)
	await step_frames(20)
	keys([])
	check(went, "从屋里自己走到窗帘后头 %s" % home.to_local(p.global_position))
	await step_frames(60)
	check(d._puff > .95 and d._out > .15 and d.stir < .5, "布在身前鼓了起来（%.2f 米）" % d._out)
	var who = nurse._awake()[0]
	who.at = play._by_drape() + Vector3(0, 0, .5)
	who.yaw = 0.0
	life.household._idle(who)
	check(not nurse.sees(who), "大人就在窗帘跟前，也看不见你")
	p.look_to(home.global_rotation.y + PI, 0)
	check(play.concealed(), "这就算藏好了")
	await press(KEY_SPACE)
	check(nurse.who != null and nurse.steps[-1][0] == "寻", "喊一声，有人来找")
	var gave_up := await until(func(): return nurse.who == null or nurse.steps[0][0] == "藏", 100)
	check(gave_up and nurse.who == null and life.s.get("hid", false), "一动不动，他转一圈认输了")
	# 再来一回，这回乱动
	play._plan_search()
	play._places.assign([play._by_drape()])
	nurse._start(nurse._awake()[0], "", [["寻"]])
	await until(func(): return nurse.who != null and nurse.who.at.distance_to(play._by_drape()) < .5, 20)
	for i in 40:
		if nurse.who == null or nurse.steps[0][0] == "藏": break
		keys([KEY_A if i % 2 else KEY_D])
		await step_frames(8)
	keys([])
	check(nurse.who != null and nurse.steps[0][0] == "藏", "帘子一晃，就被找着了")
	nurse.reset(false)
	at_spot(Vector3(0, 0, 2.4))
	await step_frames(60)
	check(not d.behind and d._puff < .05, "出来了，布又垂平")
	# 会爬的娃娃也钻得进去，大人陪你装找不着
	await settle(pick("板楼", func(q): return q.home.bays >= 3), 8, 10.0)
	everyone("看电视")
	check(await _hang(), "八个月，也有")
	at_spot(play.drape.spot)
	await step_frames(20)
	check(play.veiled() and play.tucked(), "爬到窗帘后头")
	nurse._start(nurse._awake()[0], "", [["追"], ["抱"], ["歇"]])
	check(await until(func(): return nurse.steps and nurse.steps[0][0] == "逗", 20), "大人装作找不着")
	check(await until(func(): return nurse.held, 15), "找着了，抱起来")

func curtains() -> void:
	var seen := {}
	var missing := []
	for i in 3000:
		if seen.size() >= 12: break
		var st := born(i)
		var key := "%s%d%d" % [st.home.kind, st.home.bays, st.wealth]
		if seen.has(key): continue
		seen[key] = true
		await settle(st, 24)
		if not await _hang():
			missing.append(key)
			continue
		var home = world.birth_home
		var d = play.drape
		var from: Vector3 = home.floor_near(d.spot + Vector3(0, 0, .6))
		at_spot(from)
		await step_frames(4)
		var ok := false
		for k in 240:
			var v: Vector3 = d.spot - home.to_local(p.global_position)
			p.look_to(home.global_rotation.y + atan2(-v.x, -v.z), 0)
			keys([KEY_W])
			await step_frames(1)
			if d.behind:
				ok = true
				break
		keys([])
		if not ok: missing.append(key + "走不进 %s" % d.spot)
	check(missing.is_empty(), "%d 种户型都有一幅藏得了人、走得进去的窗帘 %s" % [seen.size(), missing])

func aunt(kind: String) -> void:
	var st := pick(kind)
	await settle(st, 9)
	everyone("做饭")
	var home = world.birth_home
	var door: Door = home.get_node("家门")
	p.global_position = home.to_global(Vector3(0, .03, home.plan.d - .5))
	door.restore_open(true)
	nurse._rest = 8.0
	p.look_to(home.global_rotation.y + PI, 0)
	keys([KEY_W])
	await until(func(): return home.to_local(p.global_position).z > home.plan.d + .6, 6)
	keys([])
	if door.is_open: door.toggle()
	check(not life.at_home(), "%s　爬出了家门" % kind)
	check(await until(func(): return nurse.aunt.step == "来", 9), "%s　屋里在做饭，邻居先看见了" % kind)
	var black := 0.0
	var ok := false
	for i in 60 * 40:
		await step_frames(1)
		black = maxf(black, world._curtain.modulate.a)
		if p.held:
			ok = true
			break
	check(ok and nurse.aunt.holding and nurse.who == null, "%s　%s走过来抱起你" % [kind, nurse.aunt.title])
	await until(func(): return nurse.aunt.step == "送", 5)
	keys([KEY_S])
	check(await until(func(): return not p.held, 5), "%s　打挺就放下来" % kind)
	keys([])
	await step_frames(60)
	check(nurse.aunt.step == "守", "%s　在旁边守着，不走开" % kind)
	check(await until(func(): return p.held, 20), "%s　过一会儿又抱起来" % kind)
	var leap := 0.0
	var last := world.where()
	for i in 60 * 40:
		await step_frames(1)
		black = maxf(black, world._curtain.modulate.a)
		leap = maxf(leap, last.distance_to(world.where()))
		last = world.where()
		if life.at_home() and not nurse.aunt.busy(): break
	check(life.at_home() and nurse.aunt.step == "走", "%s　送进了屋 %s" % [kind, home.to_local(p.global_position)])
	check(black < .01 and leap < .3, "%s　没黑屏、没跳（%.2f）" % [kind, leap])
	check(nurse.who != null, "%s　家里人过来接，道了谢" % kind)
	check(await until(func(): return nurse.who == null and not p.held, 30), "%s　抱回屋里放下" % kind)
	check(await until(func(): return nurse.aunt.step == "" and not door.is_open, 40), "%s　邻居回去了，门也关上" % kind)
	check(recalls("把我抱回来的") == 1 and Story.valid(life.s), "%s　记进记事，存档校验通过" % kind)

func pal() -> void:
	var st := pick("板楼", func(q): return load("res://脚本/小铺.gd").of(q).is_empty())
	st.first_steps = "妈妈"
	st.first_word = "妈妈"
	st.zhua = "书本"
	await settle(st, 24, 10.0)
	var home = world.birth_home
	var who = nurse._awake()[0]
	needs(95)
	at_spot(home.floor_near(Vector3(0, 0, 2.6)))
	nurse._start(who, "", [["起"], ["来"], ["抱"]] + trip.stroll())
	check(await until(func(): return nurse.steps and nurse.steps[0][0] == "溜达" and trip.pal != null and trip.pal.visible, 150), "抱到楼下，有个小朋友")
	if trip.pal == null: return
	var k = trip.pal
	check(await until(func(): return k.mode == "凑", 30), "%s凑过来仰头看你" % k.title)
	await until(func(): return k._far(p.global_position) < 1.35, 6)
	await step_frames(30)
	var toward: Vector3 = ((p.global_position - k.global_position) * Vector3(1, 0, 1)).normalized()
	check((-k.body.global_basis.z.normalized()).dot(toward) > .8, "脸朝着你")
	keys([KEY_S])
	await until(func(): return not p.held, 8)
	keys([])
	check(await until(func(): return nurse.steps and nurse.steps[0][0] == "跟着", 4), "打挺下地，大人在后头跟着")
	# 走到他跟前
	var near := func() -> void: p.global_position = trip._on_ground(k._home() + k.elder.global_basis * Vector3(0, 0, -1.4)) + Vector3.UP * .05
	near.call()
	k._go("踢")
	check(await until(func(): return k.rally > 0, 30), "他把球踢了过来")
	var ball = k.ball
	check(is_instance_valid(ball) and ball in hands.toys, "球是真的")
	# 捡起来递给他
	hands.take(ball)
	k._go("踢")
	await until(func(): return k._far(p.global_position) < 1.0, 15)
	await step_frames(20)
	look_at_it(k.body.torso.global_position + Vector3.UP * .15)
	await step_frames(6)
	check(p.full == "给" + k.title, "攥着球看着他：%s" % p.full)
	await press(KEY_E, 6)
	await step_frames(4)
	check(hands.grasp == null and k.ball == ball, "球给他了")
	# 扔出去他去追
	hands.take(ball)
	await step_frames(10)
	hands._armed = true
	p.look_to(p._yaw + 1.8, .1)
	await step_frames(30)
	k._go("凑")
	await fling()
	check(hands.grasp == null and await until(func(): return k.mode == "追球", 1), "扔出去，他跑去追（%s）" % k.mode)
	check(nurse._lost.is_empty(), "大人不当是家里的东西去捡")
	# 你追他，他追你
	near.call()
	k.global_position = trip._on_ground(p.global_position + k.elder.global_basis * Vector3(0, 0, 1.6))
	k._go("凑")
	await press(KEY_SPACE)
	check(k.mode == "跑", "咿呀一声，他扭头就跑")
	var ran := p.global_position.distance_to(k.global_position)
	await step_frames(60)
	check(p.global_position.distance_to(k.global_position) > ran + .3, "越跑越远")
	p.global_position = k.global_position + Vector3(.3, .05, 0)
	await step_frames(3)
	check(k.mode == "追", "追上了，换他追你")
	check(await until(func(): return k.mode == "笑", 10), "他抱住了你")
	check(life.s.pal >= 5, "越玩越熟（%d）" % life.s.pal)
	k._cheer(9)
	check(recalls("头一个小伙伴") == 1 and Story.valid(life.s), "成了小伙伴，记下来")
	world.day_night.hour = 13.0
	await step_frames(10)
	check(not k.visible and not is_instance_valid(k.ball), "晌午都回家了，球也收走")
	nurse.reset(false)

func child(years: float, more := func(_q): return true) -> void:
	var st := pick("板楼", more)
	st.first_steps = "妈妈"
	st.first_word = "妈妈"
	st.zhua = "书本"
	st.comfort = "皮球"
	await settle(st, years * 12, 7.6)
	life._refresh_rooms()
	await step_frames(20)

func nap() -> void:
	await child(4.0, func(q): return Keep.pack_day(q) < 0)
	var home = world.birth_home
	check(keep.toy != null and home.to_local(keep.toy.global_position).distance_to(home.bed.position) < .7, "皮球摆在床头")
	keep.toy.use()
	await step_frames(4)
	check(keep.held == keep.toy and keep.toy.global_position.distance_to(p.eye()) < .8, "抱起来，跟着走")
	p.global_position = home.to_global(Vector3(0, .05, 2.6))
	p.look_to(home.global_rotation.y + PI, -.9)
	await step_frames(6)
	check(p.target == keep._down, "眼前没别的，按 E 是放下（%s）" % (p.target.prompt() if p.target else "没有"))
	keep.put_down()
	await step_frames(4)
	check(keep.held == null and absf(home.to_local(keep.toy.global_position).y) < .3, "放在地毯上 %s" % home.to_local(keep.toy.global_position))
	keep.toy.use()
	var bag = life.kinder.home.spots.filter(func(q): return q.words.is_valid())[0]
	check(bag.prompt() == "把皮球塞进书包", bag.prompt())
	bag.use()
	check(life.s.toy_at == "书包" and not keep.toy.visible and bag.prompt().begins_with("背上书包"), "塞进书包，书包照旧能背")
	await life.go_school()
	var kg = life.kinder
	check(await until(func(): return kg.teacher != null, 10), "到了幼儿园")
	p.global_position = kg.to_global(Vector3(kg.room_x, .15, -8))
	check(await until(func(): return life.s.toy_at == "园", 5) and keep.toy.global_position.distance_to(kg.to_global(kg._bed(0))) < .9, "老师摆到你的小床上")
	keep.toy.use()
	await step_frames(4)
	check(keep._cot.collision_layer == 2 and "小床" in keep._cot.prompt(), "抱在手里，能放回小床")
	world.day_night.hour = 12.2
	await until(func(): return kg.activity == "午睡", 5)
	p.life.data.needs[5] = 50.0
	kg._nap()
	check(kg.room.rest.resting and not p.locked, "躺好仍可起身")
	for i in 360: kg.room.rest.tick(.1)
	check(keep.held == null and life.s.get("nap_toy", false) and recalls("就不想家") == 1 and p.life.data.needs[5] >= 58, "搂着它睡了午觉")
	check(Story.valid(life.s), "存档校验通过")
	world.day_night.hour = 16.6
	p.global_position = kg.to_global(Vector3(1.6, .15, -.6))
	await until(func(): return kg.guardian.visible and kg.guardian.position.x > .5, 20)
	kg.meet()
	check(kg.holding, "忘了拿，家长提醒一句")
	kg.meet()
	check(not kg.holding and life.s.toy_at == "园", "不拿也行，留在园里")
	life._restored()
	await step_frames(10)
	check(keep.toy.visible and keep.toy.get_parent() == kg, "读档以后还在园里")

func moving() -> void:
	var moved := 0
	for i in 600:
		var q := born(i)
		var day := Keep.pack_day(q)
		if day >= 0:
			moved += 1
			if day - q.born < 3.3 * 365 or day - q.born > 5.5 * 365: check(false, "搬家的岁数不对")
	check(moved > 60 and moved < 400, "六百家里 %d 家会搬" % moved)
	var st := {}
	for i in 20000:
		st = born(i)
		if Keep.pack_day(st) >= 0 and st.home.kind == "板楼" and Story.at_home(st, 1): break
	st.first_steps = "妈妈"
	st.first_word = "妈妈"
	st.zhua = "书本"
	st.comfort = "布老虎"
	var years: float = (Keep.pack_day(st) - st.born - 40) / 365.25
	st.doodle = [[0, Vector3(0, 0, 1), PackedVector3Array([Vector3(0, 1, 3)])]]
	await settle(st, years * 365.25 / 30.44, 10.0)
	life.Flow.choose(life.s, life.Flow.FAST)
	var old_home = world.birth_home
	await life.pass_days()
	life.close()
	if life.s.get("boxes", {}).is_empty():   # 路上病了一场，多过一段
		await life.pass_days()
		life.close()
	check(life.s.get("boxes", {}).get("st", "") == "装" and keep.cartons.size() == 4 and world.birth_home == old_home, "头一天停下来收拾，屋里四个敞口的箱子")
	var spots: Array = keep.cartons.map(func(c): return c.position)
	check(spots.all(func(q): return world.birth_home.floor_near(q).distance_to(q) < .1), "箱子都摆在空地上 %s" % [spots])
	keep.toy.use()
	await step_frames(3)
	check("放进箱子" in keep.cartons[0].prompt(), keep.cartons[0].prompt())
	keep.cartons[0].use()
	check(life.s.toy_at == "箱" and keep.cartons[0].inside == keep.toy and Story.valid(life.s), "把布老虎放进去了")
	keep.cartons[0].use()
	check(keep.held == keep.toy and life.s.toy_at == "怀", "反悔了能拿出来")
	keep.cartons[0].use()
	life._restored()
	await step_frames(5)
	check(keep.cartons.size() == 4 and keep.cartons[0].inside == keep.toy, "读档以后还在箱子里")
	var where := Vector2(life.s.home.x, life.s.home.z)
	await life.pass_days()
	life.close()
	await step_frames(30)
	check(Vector2(life.s.home.x, life.s.home.z).distance_to(where) > 200 and world.birth_home.info.home == life.s.home and life.at_home(), "第二天在新家醒来，搬了 %d 米" % Vector2(life.s.home.x, life.s.home.z).distance_to(where))
	check(life.s.boxes.st == "拆" and keep.cartons.size() == 4 and not keep.cartons[0].open and not life.s.has("doodle"), "箱子封着，等你拆")
	check(life.household.home == world.birth_home and life.household.people.any(func(q): return life.household.present(q)), "家里人也都搬过来了")
	for c in keep.cartons.duplicate():
		check(c.prompt() == "撕开胶带", "%s：%s" % [c.name, c.prompt()])
		c.use()
		await step_frames(40)
		check(c.lift > .9 and c.inside != null and c.prompt().begins_with("拿出"), c.prompt())
		c.use()
		p.look_to(p._yaw, -1.0)
		await step_frames(3)
		keep.put_down()
		check(keep.held == null and c.inside == null, "放到屋里")
		c.use()
		await step_frames(5)
	check(life.s.boxes.st == "完" and keep.cartons.is_empty() and recalls("从箱底翻出了布老虎") == 1 and Story.valid(life.s), "四个箱子都拆完、踩扁了")
	check(Keep.halt(life.s, life.day.date, life.day.date + 120) == life.day.date + 120, "只搬这一回")
