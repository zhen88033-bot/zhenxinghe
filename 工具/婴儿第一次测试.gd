extends "res://工具/婴儿手脚测试.gd"
## 婴儿时期第三步「第一次」：第一声、扶着站、松手走、抓周、认准一样东西、睡着就长大。全程不点按钮、不切镜头。
## Godot --headless --fixed-fps 60 --script res://工具/婴儿第一次测试.gd -- 第一声
## 后面写 第一声、站走、各家、抓周、不抓、认准、睡觉，只测一类；不写全测。先设 DREAM_TEST=1，APPDATA 指向空目录。
var first:
	get: return nurse.first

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
	var all := {"第一声":say_it, "站走":first_walk, "各家":edges, "抓周":ring, "不抓":leave_ring, "认准":cling, "睡觉":sleep}
	for q in all:
		if want.is_empty() or q in want: await all[q].call()
	check(not life.opened and p.cam.current, "从头到尾没开过面板，镜头一直是自己的眼睛")
	unload_current_scene()
	await frames(5)
	print("婴儿第一次测试完成，失败 %d 项" % fails)
	quit(1 if fails else 0)

func tap_twice() -> void:
	for i in 2:
		keys([KEY_SPACE])
		await step_frames(4)
		keys([])
		await step_frames(5)

func recalls(words: String) -> int:
	return life.s.memories.filter(func(m): return words in m[1]).size()

func at_spot(at: Vector3) -> void:
	p.global_position = world.birth_home.to_global(at + Vector3.UP * .03)
	p.velocity = Vector3.ZERO

func say_it() -> void:
	var st := pick("板楼", func(q): return Story.at_home(q, 0) and Story.at_home(q, 1))
	await settle(st, 7.5, 10.0)
	everyone("陪你")
	needs(95)
	at_spot(Vector3(0, 0, 2.4))
	await step_frames(60)
	var who = life.household.people[1]
	look_at_it(who.actor.to_global(Vector3(0, 1.4, -.1)))
	await tap_twice()
	check(not life.s.has("first_word"), "七个半月还叫不出来")
	st.born = life.day.date - 260
	life._apply_age()
	await step_frames(60)
	who = life.household.people[1]
	look_at_it(who.actor.to_global(Vector3(0, 1.3, -.1)))
	keys([KEY_SPACE])
	await step_frames(4)
	keys([])
	await step_frames(60)
	check(not life.s.has("first_word"), "只点一下还是咿呀")
	look_at_it(who.actor.to_global(Vector3(0, 1.3, -.1)))
	await tap_twice()
	check(life.s.get("first_word", "") == "妈妈" and recalls("第一次叫了") == 1, "看着妈妈连点两下，叫出「%s」" % life.s.get("first_word", ""))
	look_at_it(life.household.people[0].actor.to_global(Vector3(0, 1.3, -.1)))
	await tap_twice()
	check(life.s.first_word == "妈妈" and recalls("第一次叫了") == 1, "再叫别人，第一声不变")
	check(Story.valid(life.s), "第一声通过存档校验")
	# 叫的也可以是东西
	life.s.erase("first_word")
	everyone("洗碗")
	at_spot(Vector3(0, 0, 2.6))
	toy("皮球").put(world.birth_home.to_global(Vector3(.1, .1, 1.9)))
	await step_frames(60)
	look_at_it(toy("皮球").global_position)
	await tap_twice()
	check(life.s.get("first_word", "") == "球球" and Story.valid(life.s), "看着皮球，第一声就是「%s」" % life.s.get("first_word", ""))

## 扶到沙发边站起来
func stand() -> bool:
	var home = world.birth_home
	at_spot(Vector3(0, 0, 1.75))
	p.look_to(home.global_rotation.y, -.2)
	await step_frames(20)
	keys([KEY_W])
	await until(func(): return p.target == first._grip, 5)
	keys([])
	if p.target != first._grip: return false
	p.target.use()
	await step_frames(60)
	return first.mode == "扶"

## 按着 W 往前走，歪了就往回扳
func toddle(yaw: float, sec: float, balance := true) -> void:
	for i in int(sec * 60):
		if first.mode != "走": break
		p.look_to(yaw, -.1)
		var k := [KEY_W]
		var way: float = first.lean + first._tip * .5
		if balance and absf(way) > .05: k.append(KEY_A if way > 0 else KEY_D)
		keys(k)
		await step_frames(1)
	keys([])

func first_walk() -> void:
	var st := pick("板楼", func(q): return Story.at_home(q, 0) and Story.at_home(q, 1) and q.home.bays >= 3)
	await settle(st, 9.0, 10.0)
	everyone("看手机")
	needs(95)
	var home = world.birth_home
	check(not await stand(), "九个月还站不起来")
	st.born = life.day.date - 310
	life._apply_age()
	check(await stand(), "十个月扶着沙发站起来")
	check(p._cam_y > .57 and recalls("扶着边儿") == 1, "眼睛高到 %.2f 米，记了一笔" % p._cam_y)
	var from := p.global_position
	keys([KEY_D])
	await step_frames(90)
	keys([])
	check(p.global_position.distance_to(from) > .3 and first.mode == "扶", "扶着横挪 %.2f 米" % p.global_position.distance_to(from))
	keys([KEY_D])
	await step_frames(400)
	keys([])
	check(first.mode == "扶" and first.edge(p.global_position, first._way) > 0, "挪到头就停住，不会悬空 %s" % home.to_local(p.global_position))
	check(first.offer() == "", "十个月还不敢松手")
	keys([KEY_S])
	await step_frames(10)
	keys([])
	check(first.mode == "" and not p.steady, "按 S 坐下接着爬")
	# 快周岁：松手
	st.born = life.day.date - 355
	life._apply_age()
	nurse._rest = 0.0
	check(await stand(), "再站起来")
	check(await until(func(): return nurse.who != null and nurse.steps[0][0] == "迎" and nurse.who.at.distance_to(nurse._meet) < .1, 15), "大人过来蹲在几步外张开胳膊")
	var gap: float = nurse.who.at.distance_to(home.to_local(p.global_position))
	check(gap > .8 and gap < 2.0, "离你 %.2f 米" % gap)
	first.take_offer()
	check(first.mode == "走", "松开手")
	var way0: Vector3 = home.to_global(nurse.who.at) - p.global_position
	first._tip = .2   # 别让运气搅了：先往一边栽一点
	await toddle(atan2(-way0.x, -way0.z), 8, false)
	check(first.mode == "跌" and not life.s.has("first_steps"), "不扳回来就会一屁股坐下")
	await step_frames(120)
	check(first.mode == "" and nurse.who != null, "坐一会儿自己接着爬，大人还在跟前")
	first._tries = 0
	var tries := 0
	while not life.s.has("first_steps") and tries < 5:
		tries += 1
		if not await stand(): break
		await step_frames(120)
		first.take_offer()
		var to: Vector3 = home.to_global(nurse.who.at) - p.global_position if nurse.who != null else Vector3.BACK
		await toddle(atan2(-to.x, -to.z), 12)
		await step_frames(100)
	check(life.s.has("first_steps") and recalls("自己走了四步") == 1, "扳着平衡走稳四步（试了 %d 回），记下「%s」" % [tries, life.s.get("first_steps", "")])
	check(not p.crawling and not p.steady, "从此会走了")
	check(await until(func(): return p.held, 8), "扑进大人怀里")
	keys([KEY_S])
	check(await until(func(): return not p.held, 5), "打挺照样能下来")
	keys([])
	await step_frames(60)
	from = p.global_position
	p.look_to(home.global_rotation.y + PI, 0)
	keys([KEY_W])
	await step_frames(60)
	keys([])
	check(p.global_position.distance_to(from) > .3 and Story.valid(life.s), "自己走开 %.2f 米" % p.global_position.distance_to(from))

## 四种房子的客厅都有地方扶
func edges() -> void:
	for kind in Place.KINDS:
		for level in 3:
			var st := {}
			for i in 1500:
				var q := born(i)
				if q.home.kind == kind and q.wealth == level:
					st = q
					break
			if st.is_empty(): continue
			await settle(st, 10.5, 10.0)
			nurse._rest = 900.0
			var ok := await stand()
			var y := p._cam_y
			first.stop()
			check(ok and y > .55, "%s 家境 %d　扶着沙发站得起来" % [kind, level])

func ring() -> void:
	var st := pick("板楼", func(q): return Story.at_home(q, 0) and Story.at_home(q, 1))
	await settle(st, 11.0, 9.0)
	st.born = life.day.date - 366
	st.hugs = {"皮球":80.0}
	life._restored()
	at_spot(Vector3(0, 0, 2.4))
	needs(95)
	await step_frames(120)
	var home = world.birth_home
	check(first._ring and first._prizes.size() >= 7, "周岁这天地毯上摆了一圈：%s" % [first._prizes.map(func(t): return t.title)])
	check(first._prizes.all(func(t): return t.position.y > 0 and t.position.y < .2 and Vector2(t.position.x, t.position.z - 2.4).length() < 1.3), "都稳稳摆在地毯上")
	var here: Array = life.household.people.filter(func(q): return life.household.present(q))
	check(here.all(func(q): return q.act == "抓周" and not q.out), "全家都在，没人出门")
	var scoop := toy("炒勺")
	var skill: float = life.s.skills["手艺"]
	check(await crawl_to(Vector3(scoop.position.x * .4, 0, 2.38 + (scoop.position.z - 2.38) * .4), .12, 10), "爬过去")
	check(await pick_up(scoop), "抓起炒勺")
	check(life.s.get("zhua", "") == "炒勺" and recalls("抓周那天") == 1 and life.s.skills["手艺"] > skill, "记下抓了%s，手艺添一点" % life.s.get("zhua", ""))
	hands.drop()
	await step_frames(30)
	await pick_up(toy("书本"))
	check(life.s.zhua == "炒勺" and Story.valid(life.s), "先抓的才算")
	hands.drop()
	await step_frames(10)
	check(await until(func(): return here[0].act != "抓周", 5), "抓完大家各忙各的")
	life._restored()
	await step_frames(30)
	check(toy("炒勺") != null and toy("算盘") == null, "抓到的留在家里，别的收走了")

func leave_ring() -> void:
	var st := pick("高层")
	await settle(st, 11.0, 9.0)
	st.born = life.day.date - 366
	life._restored()
	at_spot(Vector3(0, 0, 2.4))
	needs(95)
	await step_frames(60)
	check(first._ring, "摆好了")
	at_spot(world.birth_home.floor_near(Vector3(0, 0, 5.2)))
	await step_frames(30)
	check(not p.locked and not p.held and life.s.get("zhua", "") == "", "爬走也没人拦")
	life.day.hour = 13.1
	await step_frames(30)
	check(life.s.get("zhua", "") == "空手" and Story.valid(life.s), "一上午什么都没拿，记作空手")

func cling() -> void:
	var st := pick("板楼")
	await settle(st, 9.8, 10.0)
	everyone("看电视")
	needs(95)
	nurse._rest = 900.0
	at_spot(Vector3(0, 0, 2.4))
	hands.take(toy("皮球"))
	await step_frames(60)
	check(life.s.hugs["皮球"] > .5 and not life.s.has("comfort"), "攥着的时候一直在数")
	life.s.hugs["皮球"] = 44.5
	await step_frames(60)
	check(life.s.get("comfort", "") == "皮球" and recalls("认准了") == 1, "攥久了就认准皮球")
	check(Story.valid(life.s), "通过存档校验")
	life.household.refresh()
	check(toy("皮球").position.distance_to(world.birth_home.crib.position) < .5, "往后就放在枕头边")
	st.born = life.day.date - 6 * 366
	life._restored()
	await step_frames(30)
	check(hands.toys.is_empty() and life.keep.toy != null and life.keep.toy.title == "皮球" and life.keep.toy.position.distance_to(world.birth_home.bed.position) < .6, "六岁了，它还在床头")

func sleep() -> void:
	var st := pick("板楼")
	await settle(st, 5.0, 14.0)
	needs(95)
	nurse._rest = 900.0
	await step_frames(60 * 13)
	check(first.lids == 0 and life.day.hour < 15, "白天不困，躺着不动也不会睡")
	p.life.data.needs[3] = 30.0
	await step_frames(60 * 7)
	check(first.lids > .1 and first._lid[0].visible, "困了，眼皮往下耷拉 %.2f" % first.lids)
	keys([KEY_D])
	await step_frames(60)
	keys([])
	check(first.lids == 0, "动一动就睁开")
	var date: int = life.day.date
	p.life.data.needs[3] = 30.0
	var hour: float = life.day.hour
	check(await until(func(): return life.day.hour > hour + 1.2, 14), "白天睡着只是打个盹")
	await until(func(): return not p.locked, 10)
	check(life.day.date == date and p.life.data.needs[3] > 60, "还是同一天，精神了")
	life.day.hour = 21.5
	await step_frames(10)
	needs(95)
	nurse._rest = 900.0
	at_spot(world.birth_home.crib.position)
	check(await until(func(): return life.day.date > date + 40 or life.s.injury != "", 16), "夜里睡着，醒来过了 %d 天" % (life.day.date - date))
	await until(func(): return not p.locked and not life._busy, 10)
	await step_frames(30)
	check(not life.opened and life.at_home() and absf(life.day.hour - 7.0) < .3, "早上在家醒来，没翻开面板")
	# 一夜一夜睡到周岁，正好停在那天
	life.s.injury = ""
	life.s.born = life.day.date - 365
	life._restored()
	life.day.hour = 21
	await life.pass_days(true)
	check(life.day.date == Story.birthday(life.s) or life.s.injury != "", "睡到周岁那天停下")
	await step_frames(60)
	check(first.ceremony() and first._ring or life.s.injury != "", "一睁眼就是抓周")
	# 晚上还在地上爬，大人抱去睡
	life.s.zhua = "空手"
	life.day.hour = 21.0
	await step_frames(10)
	everyone("看电视")
	needs(95)
	at_spot(Vector3(0, 0, 2.4))
	nurse._rest = 0.0
	nurse._bed = 0.0
	check(await until(func(): return nurse.in_crib() and nurse.who == null, 45), "九点还在地毯上，大人抱去摇篮")
