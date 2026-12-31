extends "res://工具/婴儿手脚测试.gd"
## 学步期（会走以后到三岁）：搭积木、画墙、搬凳子够饼干、递拖鞋、捉迷藏、趴下钻桌底、学说话、睡着长大。
## Godot --headless --fixed-fps 60 --script res://工具/学步测试.gd -- 积木
## 后面写 积木、画墙、饼干、拖鞋、藏、找、说话、趴下、管教、睡觉、各家，只测一类；不写全测。先设 DREAM_TEST=1，APPDATA 指向空目录。
var play:
	get: return nurse.toddle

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
	var all := {"月龄":growth_limits, "成长":growth_play, "积木":blocks, "画墙":scrawl, "饼干":cookie, "拖鞋":slippers, "藏":hide_me, "找":find_him, "说话":talk, "趴下":low, "管教":mind, "睡觉":sleepy, "各家":all_homes}
	for q in all:
		if want.is_empty() or q in want:
			print("—— ", q)
			await all[q].call()
	check(not life.opened and p.cam.current, "从头到尾没开过面板，镜头一直是自己的眼睛")
	unload_current_scene()
	await frames(5)
	print("学步测试完成，失败 %d 项" % fails)
	quit(1 if fails else 0)

func recalls(words: String) -> int:
	return life.s.memories.filter(func(m): return words in m[1]).size()

func at_spot(at: Vector3) -> void:
	p.global_position = world.birth_home.to_global(at + Vector3.UP * .03)
	p.velocity = Vector3.ZERO

## 一个会走的孩子，多大由 years 定
func toddler(years: float, act := "看电视", kind := "板楼", more := func(q): return Story.at_home(q, 0) and Story.at_home(q, 1) and q.home.bays >= 3) -> void:
	keys([])
	var st := pick(kind, more)
	st.first_steps = "妈妈"
	st.first_word = "妈妈"
	st.zhua = "书本"
	await settle(st, years * 12.0, 10.0)
	everyone(act)
	needs(95)
	nurse._rest = 0.0
	play._rest = 9999.0
	at_spot(Vector3(0, 0, 2.4))
	await step_frames(30)

func press(k: Key, n := 4) -> void:
	keys([k])
	await step_frames(n)
	keys([])
	await step_frames(4)

func twice() -> void:
	for i in 2: await press(KEY_SPACE)

func bricks() -> Array: return hands.toys.filter(func(t): return t.title == "积木")

func blocks() -> void:
	await toddler(2.6)
	nurse._rest = 900.0
	var all := bricks()
	check(all.size() == 6, "地毯上有六块积木")
	var home = world.birth_home
	for i in 6: all[i].put(home.to_global(Vector3(-.3 + .12 * i, .05, 1.9)))
	at_spot(Vector3(0, 0, 2.38))
	await step_frames(40)
	all[0].put(home.to_global(Vector3(0, .05, 2.0)))
	all[2].put(home.to_global(Vector3(.36, .05, 2.2)))
	await step_frames(40)
	var tries := 0
	while life.s.get("tower", 0) < 6 and tries < 6:
		tries += 1
		for q in all:
			if q in play.column(all[0]): continue
			hands.take(q)
			await step_frames(20)
			look_at_it(play.column(all[0])[-1].global_position + Vector3.UP * .035)
			await step_frames(8)
			if play.perch() == null: print("  没对上 ", play.column(all[0]).size(), " ", p.eye().distance_to(play.column(all[0])[-1].global_position))
			check(p.full == "搭上去", "看着积木，提示「%s」" % p.full) if tries == 1 else null
			await press(KEY_E)
			await step_frames(80)
	check(life.s.get("tower", 0) == 6, "两岁半搭到 %d 块（试了 %d 回）" % [life.s.get("tower", 0), tries])
	check(recalls("三块积木") == 1 and recalls("六块积木") == 1, "头一回三块、六块都记下")
	await step_frames(240)
	var steady: int = play.column(all[0]).size()
	check(steady == 6, "放着不动不会自己倒，四秒后还有 %d 块" % steady)
	# 瞄得偏，重心出去了就塌
	var lean := []
	for i in 3: lean.append({"global_position":Vector3(.03 * i, .07 * i, 0)})
	check(play.tipping(lean) != Vector3.ZERO and play.tipping(lean.slice(0, 2)) == Vector3.ZERO, "越摞越歪，重心出了边就倒")
	var above: Array = play.column(all[0]).slice(3)
	hands.take(play.column(all[0])[2])
	await step_frames(90)
	check(play.column(all[0]).size() < 4 and above.all(func(t): return t.position.y < .24), "从中间抽走一块，上头的掉下来，剩 %d 块" % play.column(all[0]).size())
	hands.drop()
	# 扔皮球砸
	for i in 6: all[i].put(home.to_global(Vector3(0, .036 + .0705 * i, 1.9)))
	for q in all: q.settle(true)
	await step_frames(10)
	check(play.column(all[0]).size() == 6, "重新摞六块")
	hands.take(toy("皮球"))
	await step_frames(20)
	look_at_it(all[0].global_position + Vector3.UP * .1)
	hands.drop()
	toy("皮球").linear_velocity = (all[0].global_position + Vector3.UP * .12 - toy("皮球").global_position).normalized() * 4.0
	await step_frames(90)
	check(play.column(all[0]).size() < 6, "皮球砸过去就散了，剩 %d 块" % play.column(all[0]).size())
	# 走过去踢散
	for i in 3: all[i].put(home.to_global(Vector3(0, .036 + .071 * i, 1.9)))
	at_spot(Vector3(0, 0, 2.6))
	await step_frames(60)
	check(play.column(all[0]).size() == 3, "重新摞三块")
	p.look_to(home.global_rotation.y, 0)
	keys([KEY_W])
	await step_frames(50)
	keys([])
	check(play.column(all[0]).size() < 3, "走过去就踢散了 %s %s" % [home.to_local(p.global_position), all[0].position])
	check(Story.valid(life.s), "通过存档校验")
	await step_frames(120)
	check(all.all(func(t): return t.position.y > 0 and t.position.y < 1.2), "散开的都还在屋里")

## 按着 E 在墙上画一圈
func draw_ring(at: Vector3, n := 70) -> void:
	look_at_it(at)
	await step_frames(4)
	for i in n:
		var a := TAU * i / 40
		look_at_it(at + world.birth_home.global_basis.z * cos(a) * .13 + Vector3.UP * sin(a) * .11)
		keys([KEY_E])
		await step_frames(1)
	keys([])
	await step_frames(4)

func scrawl() -> void:
	await toddler(1.7)
	nurse._rest = 900.0
	var home = world.birth_home
	var side := Vector3(-home.block.h + .06, .62, 3.15)
	at_spot(side * Vector3(1, 0, 1) + Vector3(.45, 0, 0))
	hands.take(toy("蜡笔"))
	await step_frames(30)
	look_at_it(home.to_global(side))
	await step_frames(4)
	check(p.full == "按住画", "蜡笔对着墙，提示「%s」" % p.full)
	await draw_ring(home.to_global(side))
	var n := 0
	for q in life.s.get("doodle", []): n += q[2].size()
	check(n > 40, "墙上留下 %d 个点，%d 笔" % [n, life.s.get("doodle", []).size()])
	check(life.s.doodle.all(func(q): return Array(q[2]).all(func(v): return absf(v.x - side.x) < .02)), "每个点都贴在墙面上")
	check(hands.grasp != null and hands.grasp.title == "蜡笔", "画完蜡笔还在手里")
	check(Story.valid(life.s), "通过存档校验")
	var back = bytes_to_var(var_to_bytes(life.player.life.data.duplicate(true)))
	check(load("res://脚本/旧地名.gd").fix(back).story.doodle == back.story.doodle, "读档时换旧地名不会弄坏画")
	check(Story.valid(back.story) and back.story.doodle.size() == life.s.doodle.size(), "存了再读回来还在")
	# 柜子上画不了
	at_spot(home.floor_near(Vector3(-home.block.h + 1.0, 0, 2.1)))
	look_at_it(home.to_global(Vector3(-home.block.h + .4, .3, 2.1)))
	await step_frames(4)
	check(play.wall().is_empty(), "电视柜上画不了")
	await press(KEY_E)
	check(hands.grasp == null, "没对着墙，按一下就松手")
	nurse._rest = 0.0
	check(await until(func(): return play.asking > 0, 40), "大人走过来看，问画的是什么")
	var who = nurse.who
	check(who != null and home.to_local(who.actor.global_position).distance_to(side) < 2, "他站在画跟前")
	look_at_it(toy("皮球").global_position)
	at_spot(home.floor_near(Vector3(.4, 0, 3.0)))
	toy("皮球").put(home.to_global(Vector3(.4, .1, 2.6)))
	await step_frames(40)
	look_at_it(toy("皮球").global_position)
	await twice()
	check(life.s.get("doodle_name", "") == "球球" and recalls("画了一墙") == 1, "看着皮球说一声，画就叫「%s」" % life.s.get("doodle_name", ""))
	check(await until(func(): return nurse.who == null, 20), "他看完接着忙自己的")
	# 长大了还在
	life.s.born = life.day.date - 10 * 366
	life._restored()
	await step_frames(30)
	check(play._art.size() == life.s.doodle.size() and play._plaque != null, "十岁了，墙上的画还在")
	at_spot(side * Vector3(1, 0, 1) + Vector3(.7, 0, 0))
	await step_frames(10)
	look_at_it(home.to_global(side))
	await step_frames(4)
	check(p.target == play._plaque, "对着它能看：%s" % (p.target.prompt() if p.target else "没有"))
	check(not is_instance_valid(play.stool), "凳子、积木都收走了")

func cookie() -> void:
	for years: float in [1.35, 2.0, 2.95]:
		await toddler(years, "睡觉")
		var home = world.birth_home
		var foot := Vector3(-home.block.h + .28, 0, play.rack_at().z)
		at_spot(foot)
		await step_frames(20)
		look_at_it(play.jar.global_position)
		await step_frames(5)
		check(not play.in_reach() and p.target != play.jar, "%.1f 岁，站地上够不着（差 %.2f 米）" % [years, p.eye().distance_to(play.jar.global_position) - hands.REACH])
		play.stool.position = foot
		at_spot(foot + Vector3(.75, 0, 0))
		look_at_it(play.stool.global_position + Vector3.UP * .1)
		await step_frames(10)
		p.look_to(home.global_rotation.y + PI / 2, .1)
		keys([KEY_W])
		await step_frames(70)
		keys([])
		await step_frames(10)
		check(play.on_stool(), "自己迈上凳子 %s" % play.stool.to_local(p.global_position))
		look_at_it(play.jar.global_position)
		await step_frames(5)
		check(p.target == play.jar, "踩上去够得着（%.2f 米）" % p.eye().distance_to(play.jar.global_position))
		if p.target != play.jar: continue
		p.target.use()
		await step_frames(20)
		check(hands.grasp != null and hands.grasp.title == "饼干" and recalls("够着了饼干罐") == 1, "拿到一块")
		p.life.data.needs[1] = 50.0
		await press(KEY_SPACE)
		check(hands.grasp == null and p.life.data.needs[1] > 58 and play.left == 2, "点一下空格吃掉")
	# 真的搬一趟凳子
	await toddler(2.0, "睡觉")
	var home = world.birth_home
	at_spot(home.floor_near(play.stool.position + Vector3(-.5, 0, .4)))
	look_at_it(play.stool.global_position + Vector3.UP * .15)
	await step_frames(8)
	check(p.target == play.stool, "对着凳子：%s" % (p.target.prompt() if p.target else "没有"))
	await step_frames(2)
	play.stool.use()
	check(play.carrying, "搬起来")
	await crawl_to(home.floor_near(Vector3(-home.block.h + .9, 0, play.rack_at().z)), .15, 20)
	p.look_to(home.global_rotation.y + PI / 2, -.4)
	keys([KEY_W])
	await step_frames(70)
	keys([])
	var gap: float = play.stool.position.x + home.block.h - .06
	check(gap > .1 and gap < .4 and absf(play.stool.position.z - play.rack_at().z) < .3, "搬到墙根，顶着墙停住 %s" % play.stool.position)
	await press(KEY_E)
	check(not play.carrying and absf(play.stool.position.y) < .01, "按一下放下")
	check(Story.valid(life.s), "通过存档校验")

func slippers() -> void:
	await toddler(1.8, "看电视")
	var home = world.birth_home
	var who = life.household.people[0]
	who.out = true
	who.steps = [["进屋"], ["换鞋"]]
	who.at = Vector3(0, 0, home.plan.d - .75)
	who.ease = 0.0
	who.wait = 0.0
	life.household._show(who, true)
	hands.take(toy("拖鞋"))
	at_spot(home.floor_near(Vector3(0, 0, home.plan.d - 1.9)))
	check(await until(func(): return play._wait_for == who, 3), "爸爸进门，等着拿拖鞋")
	look_at_it(who.actor.to_global(Vector3(0, 1.1, -.1)))
	await step_frames(40)
	check(p.full == "递给爸爸", "提示「%s」" % p.full)
	await press(KEY_E)
	check(life.s.get("slippers", false) and recalls("抱着拖鞋") == 1 and hands.grasp == null and not toy("拖鞋").visible, "递给他，换上了")
	check(await until(func(): return who.steps.is_empty(), 6), "接着过自己的")
	# 不理他也行
	toy("拖鞋").away = .01
	await step_frames(20)
	check(toy("拖鞋").visible, "过后拖鞋又在门口")
	who.steps = [["换鞋"]]
	who.wait = 0.0
	at_spot(Vector3(0, 0, 2.4))
	check(await until(func(): return who.steps.is_empty(), 22), "没人理，他自己换了")
	check(Story.valid(life.s), "通过存档校验")

func hide_me() -> void:
	await toddler(2.2)
	var home = world.birth_home
	play._rest = 0.0
	at_spot(home.floor_near(Vector3(0, 0, 2.6)))
	check(await until(func(): return nurse.who != null and nurse.steps[0][0] == "数", 15), "闲着的大人来约捉迷藏")
	if nurse.who == null: return
	check(not p.held and not p.locked, "他数他的，你随便走")
	await step_frames(60)
	check(not nurse.sees(nurse.who), "他背过身捂着眼，看不见你")
	# 真躲到床底
	keys([KEY_C])
	await step_frames(10)
	at_spot(home.nooks[0])
	await step_frames(20)
	check(play.low and p._cam_y < .33 and home.to_local(p.global_position).y < .08 and hands.hidden_under(), "按住 C 趴在床底，眼睛高 %.2f" % p._cam_y)
	check(await until(func(): return nurse.who != null and nurse.steps[0][0] == "寻", 15), "数完来找")
	var ok := await until(func(): return nurse.who == null or nurse.steps[0][0] == "藏", 90)
	check(ok, "找出个结果：%s" % ("被找到了" if nurse.who != null else "他认输"))
	keys([])
	await step_frames(20)
	check(play.low, "头顶是床板，松开 C 也站不起来")
	nurse.reset(false)
	nurse._rest = 900.0
	at_spot(Vector3(0, 0, 2.6))
	await step_frames(20)
	check(not play.low and p.get_node("身体").shape.height > .7, "出来就能站起来")
	# 自己先藏好再喊
	nurse._rest = 0.0
	play._rest = 9999.0
	keys([KEY_C])
	await step_frames(10)
	at_spot(home.nooks[0])
	await step_frames(60)
	if play.concealed():
		keys([KEY_C, KEY_SPACE])
		await step_frames(4)
		keys([KEY_C])
		await step_frames(6)
		check(nurse.who != null and nurse.steps.size() and nurse.steps[-1][0] == "寻", "藏好了喊一声，有人来找")
	else: check(false, "床底下应该算藏好了")
	keys([])
	nurse.reset(false)

func find_him() -> void:
	await toddler(2.2)
	var home = world.birth_home
	var who = nurse._awake()[0]
	at_spot(home.floor_near(Vector3(0, 0, 2.0)))
	nurse._start(who, "", [["藏"]])
	check(await until(func(): return nurse.who != null and nurse.steps[0].size() > 1 and nurse.steps[0][1] == "蹲", 25), "他藏到%s" % play.ROOMS.get(play._hiding, ""))
	check(not play._in_view(who.at) or who.at.distance_to(nurse._you()) > 1.8, "你站的地方看不见他")
	await step_frames(60)
	check(nurse.who == who, "不去找他就一直蹲着")
	await crawl_to(home.floor_near(who.at), .9, 25)
	print("  他在 ", who.at, " 你在 ", nurse._you(), " 看得见 ", play._in_view(who.at))
	look_at_it(home.to_global(who.at + Vector3.UP * .75))
	check(await until(func(): return nurse.who == null, 4), "走到跟前看见他，找着了")

func talk() -> void:
	await toddler(1.5)
	var home = world.birth_home
	nurse._rest = 900.0
	at_spot(home.floor_near(Vector3(.3, 0, 2.4)))
	await step_frames(10)
	look_at_it(home.tv_glow.global_position)
	await step_frames(4)
	for i in 3:
		await twice()
		await step_frames(50)
	check(life.s.get("words", {}).get("视视", 0) == 3, "指着电视学了三遍 %s" % life.s.get("words", {}))
	var who = life.household.people[1]
	look_at_it(who.actor.to_global(Vector3(0, 1.3, -.1)))
	await twice()
	check(not life.s.has("two_words"), "一岁半还不会连着说")
	life.s.born = life.day.date - int(2.1 * 365.25)
	life._apply_age()
	await step_frames(50)
	var word = first_watch(who)
	await twice()
	check(life.s.get("two_words", false) and recalls("两个词连起来") == 1, "两岁看着妈妈看电视，说「妈妈，看看」 %s" % [word])
	check(Story.valid(life.s), "通过存档校验")

func first_watch(who):
	look_at_it(who.actor.to_global(Vector3(0, 1.5, -.1)))
	return nurse.first.watched()

func low() -> void:
	await toddler(2.0)
	var home = world.birth_home
	nurse._rest = 900.0
	at_spot(Vector3(0, 0, 2.6))
	p.look_to(home.global_rotation.y + PI, 0)
	keys([KEY_C, KEY_W])
	await step_frames(60)
	check(p.crawling and p._cam_y < .33 and p.velocity.length() < .7, "趴下来爬，%.2f 米/秒" % p.velocity.length())
	check(nurse.first.mode == "" and not p.steady, "不会当成学走路")
	life._apply_age()   # 半夜重算身高
	await step_frames(4)
	check(p.crawling and play.low, "过零点也不会忽然弹起来")
	keys([KEY_W])
	await step_frames(60)
	check(not p.crawling and p._cam_y > .6 and p.velocity.length() > .9, "松开就站起来走，%.2f 米/秒" % p.velocity.length())
	keys([])
	var before := p.global_position.y
	await press(KEY_SPACE)
	check(absf(p.global_position.y - before) < .02, "空格出声，不再是跳")
	nurse._rest = 0.0
	check(await cry_for_help(), "两岁哭一声照样有人来抱")
	keys([KEY_S])
	check(await until(func(): return not p.held, 5), "打挺下来")
	keys([])

func mind() -> void:
	await toddler(2.0, "看电视")
	var home = world.birth_home
	at_spot(Vector3(.2, 0, 2.6))
	await step_frames(60 * 40)
	check(nurse.who == null and nurse.caught == 0, "会走了，四十秒没人看见也不来抓你")
	play.stool.position = Vector3(0, 0, 2.6)
	at_spot(Vector3(0, play.STEP + .01, 2.6))
	for q in nurse._awake():
		q.at = home.floor_near(Vector3(.3, 0, 4.4))
		q.act = "扫地"
		q.plan = [[0.0, "扫地"]]
		q.ease = 0.0
		q.yaw = 0.0
	check(await until(func(): return nurse.who != null, 25), "站在凳子上让人看见，赶过来抱")
	check(await until(func(): return p.held, 15), "抱下来了")

func sleepy() -> void:
	await toddler(1.1, "睡觉")
	check(bricks().size() == 1 and play.stool == null, "刚会走时还只有一块积木")
	life.s.born = life.day.date - int(1.57 * 365.25)
	life.day.hour = 21
	await life.pass_days(true)
	check(bricks().size() == 6 and is_instance_valid(play.stool), "睡一觉又大了些，醒来多了积木、小凳子")
	life.s.injury = ""   # 路上生了病会提前醒，不管它，接着长大
	life.s.born = life.day.date - int(1.87 * 365.25)
	life.day.hour = 21
	await life.pass_days(true)
	check(toy("蜡笔") != null, "再长大些，地毯上有了蜡笔")
	if toy("蜡笔") == null: return
	play.left = 0
	toy("蜡笔").free()
	hands.toys = hands.toys.filter(is_instance_valid)
	life.day.date += 1
	await step_frames(10)
	check(play.left == 3 and toy("蜡笔") != null, "第二天饼干罐满了，蜡笔也换了新的")
	await toddler(2.1, "睡觉")
	life.day.hour = 21.5
	await step_frames(10)
	everyone("睡觉")
	needs(95)
	nurse._rest = 900.0
	at_spot(world.birth_home.crib.position)
	var date: int = life.day.date
	check(await until(func(): return life.day.date > date + 40 or life.s.injury != "", 16), "两岁夜里躺着不动，睡一觉过了 %d 天" % (life.day.date - date))
	await until(func(): return not p.locked and not life._busy, 10)
	check(life.at_home() and not life.opened, "在家醒来，没翻开面板")
	await toddler(2.1, "看电视")
	life.day.hour = 21.0
	await step_frames(10)
	everyone("看电视")
	nurse._rest = 0.0
	nurse._bed = 0.0
	check(await until(func(): return nurse.in_crib() and nurse.who == null, 60), "晚上九点还在地上，大人抱去睡")

## 四种房子、每种开间：架子不堵门、凳子和东西都摆得下，画得了墙
func all_homes() -> void:
	for kind in Place.KINDS:
		var seen := {}
		for i in 1500:
			if seen.size() >= 3: break
			var st := born(i)
			if st.home.kind != kind or seen.has(st.home.bays): continue
			seen[st.home.bays] = true
			var bays: int = st.home.bays
			await toddler(2.4, "睡觉", kind, func(q): return q.home.bays == bays)
			var home = world.birth_home
			await step_frames(60)
			var tag := "%s %d 开间" % [kind, bays]
			check(hands.toys.all(func(t): return t.position.y > -.05 and t.position.y < 1.0 and home.contains(t.global_position + Vector3.UP * .05)), tag + "　东西都在屋里")
			var walk = home.route(Vector3(0, 0, home.plan.d - .8), play.stool.position)
			check(walk.size() > 0 and play.stool.position.distance_to(walk[-1]) < .2, tag + "　凳子走得到")
			var foot := Vector3(-home.block.h + .5, 0, play.rack_at().z)
			check(home.floor_near(foot).distance_to(foot) < .3, tag + "　架子底下站得住 %s" % foot)
			at_spot(Vector3(-home.block.h + .28, play.STEP + .05, foot.z))
			play.stool.position = Vector3(-home.block.h + .28, 0, foot.z)
			await step_frames(20)
			look_at_it(play.jar.global_position)
			await step_frames(3)
			check(p.target == play.jar and hands._clear(p.eye(), play.jar.global_position), tag + "　踩着凳子够得着饼干")
			foot.z = 3.15
			at_spot(foot)
			hands.take(toy("蜡笔"))
			await step_frames(20)
			look_at_it(home.to_global(Vector3(-home.block.h + .06, .6, 3.15)))
			await step_frames(3)
			check(not play.wall().is_empty(), tag + "　架子底下这面墙画得了")
			hands.drop()


func growth_play() -> void:
	await toddler(2.85)
	nurse._rest = 900.0
	var home = world.birth_home
	var base = bricks()[0]
	var top = bricks()[1]
	base.put(home.to_global(Vector3(0,.04,1.95)))
	await step_frames(30)
	look_at_it(base.global_position)
	await step_frames(15)
	await twice()
	check(life.s.get("words",{}).has(play.COLOR_NAMES[base.shade]+"积木"),"看积木报出实际颜色")
	hands.take(top)
	look_at_it(base.global_position + Vector3(.01,.035,0))
	await step_frames(24)
	await press(KEY_E,40)
	check(top.firm and (top.global_position-base.global_position).slide(Vector3.UP).length()<.001,"按住对齐积木")
	var ball:=toy("皮球")
	hands.take(ball)
	look_at_it(base.global_position)
	await step_frames(25)
	keys([KEY_E])
	await step_frames(40)
	check(p.full=="松开滚球","低头准备滚球 "+p.full)
	keys([])
	await step_frames(2)
	check(ball.position.y < .12 and ball.linear_velocity.length() > .5,"沿地面向前滚 "+str(ball.position))
	await step_frames(26)
	check(not top.firm and play.column(base).size()==1,"滚球撞散积木 "+str([ball.position,base.position,top.position]))
	at_spot(Vector3(0,0,2.9))
	ball.put(home.to_global(Vector3(0,.07,2.25)))
	look_at_it(ball.global_position)
	await step_frames(20)
	keys([KEY_W,KEY_SHIFT])
	var fastest:=0.0
	for i in 23:
		await step_frames(1)
		fastest=maxf(fastest,ball.linear_velocity.length())
	keys([])
	check(fastest>2.5,"空手助跑踢球 %.2f"%fastest)
	at_spot(Vector3(0,0,2.4))
	for hold in [36,68]:
		hands.take(ball)
		look_at_it(home.to_global(Vector3(0,.85,1.0)))
		await step_frames(30)
		keys([KEY_E])
		await step_frames(hold)
		check(p.full==("松开轻抛" if hold==36 else "松开远抛"),"蓄力反馈 "+p.full)
		keys([])
		await step_frames(3)
		check(ball.linear_velocity.length()>(1.2 if hold==36 else 3.5),"松手抛出皮球")


func growth_limits() -> void:
	await toddler(1.9)
	nurse._rest = 900.0
	var ball := toy("皮球")
	hands.take(ball)
	look_at_it(world.birth_home.to_global(Vector3(0,.04,1.55)))
	await step_frames(25)
	keys([KEY_E])
	await step_frames(40)
	check(p.full=="松开轻抛","两岁前低头不滚球")
	keys([])
	await step_frames(5)
	var before: int = life.s.born
	life.s.born = life.day.date - 731
	ui.say("家人正在说话", 2)
	await step_frames(5)
	check("滚球撞塔" in life._pending_tip and "家人正在说话" in ui.get_node("地名").text,"成长提示不抢家人的对话")
	ui._msg_t = 0
	await step_frames(5)
	check("按住 E" in ui.get_node("地名").text and life._pending_tip.is_empty(),"自由成长后提示如何操作")
	check(play.named().all(func(item): return not item[0].ends_with("积木")),"未到认色年龄仍叫木木")
	life.s.born = before
