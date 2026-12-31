extends "res://工具/婴儿手脚测试.gd"
## 婴儿时期第四步「出门」：抱着出院、坐车回家、下楼遛弯、邻居、看店。全程不黑屏、不锁人、一直是同一个大人抱着。
## Godot --headless --fixed-fps 60 --script res://工具/婴儿出门测试.gd -- 出院
## 后面写 伸手、出院、睡着、半路、抱上楼、探身回家、板楼、高层、平房、别墅、认生、看店、下地、楼上下地、读档，只测一类；不写全测。先设 DREAM_TEST=1，APPDATA 指向空目录。
var trip:
	get: return nurse.trip
var dark := 0.0        # 幕布最黑到多少
var leap := 0.0        # 一帧最多挪多远
var stuck := 0         # 陷在墙里几帧
var hands_ := {}       # 抱过你的人
var beside := 0        # 另一位走在旁边几帧
var walked := 0        # 一家人一块儿走了几帧
var through := 0       # 两个人叠到一块儿几帧
var behind := 0.0      # 他最远落下多远
var mate_stuck := 0    # 另一位陷在墙里几帧
var _last := Vector3.INF
var _base := Vector3.INF
var _was := ""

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
	var all := {"抱上楼":villa_stairs, "探身回家":lean_home, "伸手":fingers, "出院":ride_home, "睡着":asleep_home, "半路":halfway, "板楼":downstairs.bind("板楼"), "高层":downstairs.bind("高层"), "平房":downstairs.bind("平房"), "别墅":downstairs.bind("别墅"),
		"认生":shy, "看店":shop, "下地":on_foot, "楼上下地":from_above, "读档":reload}
	for q in all:
		if want.is_empty() or q in want: await all[q].call()
	unload_current_scene()
	await frames(5)
	print("婴儿出门测试完成，失败 %d 项" % fails)
	quit(1 if fails else 0)

func reset_watch() -> void:
	dark = 0.0
	leap = 0.0
	stuck = 0
	hands_.clear()
	beside = 0
	walked = 0
	through = 0
	mate_stuck = 0
	behind = 0.0
	_last = Vector3.INF

## 走一步，顺便盯着：黑没黑、跳没跳、穿没穿墙、谁抱着
func watch() -> void:
	await physics_frame
	await process_frame
	dark = maxf(dark, world._curtain.modulate.a)
	var at := world.where()
	var jumped := at.distance_to(_last) if _last.is_finite() else 0.0
	if jumped > leap and nurse.first.lids < .9:   # 闭着眼打盹时往前挪一截不算
		leap = jumped
		if jumped > .8: print("  跳了 %.2f 米：%s" % [jumped, nurse.steps.slice(0, 2)])
	_last = at
	if nurse.held and nurse.who: hands_[nurse.who.who] = true
	if nurse.held and trip.mate and nurse.steps and nurse.steps[0][0] == "走" and trip._lead_pace.length() > .3:
		var off: Vector3 = Basis(Vector3.UP, -trip._heading) * (trip.mate.at - nurse.who.at)
		walked += 1
		if absf(off.x) > .5 and absf(off.z) < .7: beside += 1
		if Vector2(off.x, off.z).length() < .35: through += 1
		if not trip.way.fits(trip.here(trip.mate) * Vector3(1, 0, 1)): mate_stuck += 1
		behind = maxf(behind, Vector2(off.x, off.z).length())
	var now := str(nurse.steps[0].slice(0, 2 if nurse.steps[0][0] == "走" else 1)) if nurse.steps else "-"
	if now != _was:
		print("  · %s %s　离单元门 %d 米" % [trip.stage, now, p.global_position.distance_to(world.birth_home.outside.global_position)])
		_was = now
	if nurse.who and nurse.held and trip._force <= 0 and nurse.steps and nurse.steps[0][0] in ["走", "溜达"] and not trip.way.fits(trip.here(nurse.who) * Vector3(1, 0, 1)): stuck += 1

func wait_for(done: Callable, sec: float) -> bool:
	for i in int(sec * 60):
		if done.call(): return true
		await watch()
	return done.call()

func birth(far: Vector2, more := func(_s): return true) -> int:
	var from: Vector2 = Vector2(-1090, 248)
	for i in 3000:
		var st := born(i)
		var d := Vector2(st.home.x, st.home.z).distance_to(from)
		if d > far.x and d < far.y and more.call(st): return i
	return 0

func be_born(seed_value: int) -> void:
	world.day_night.hour = 9.0
	life.start_life(seed_value)
	await until(func(): return life.active() and not p.locked and world._curtain.modulate.a < .01, 15)
	reset_watch()

## 各样的家里，伸过来的手指都真落在小手心里，攥住才蜷起来
func fingers() -> void:
	var kinds := {"双亲":func(s): return Story.at_home(s, 0) and Story.at_home(s, 1), "跟妈妈":func(s): return Story.at_home(s, 1) and not Story.at_home(s, 0),
		"跟爸爸":func(s): return Story.at_home(s, 0) and not Story.at_home(s, 1), "留守":func(s): return Story.family_of(s) == "留守"}
	for kind in kinds:
		await be_born(birth(Vector2(0, 9000), kinds[kind]))
		if not await wait_for(func(): return p.target == trip._finger, 4):
			check(false, "%s：没人伸手" % kind)
			continue
		var suit = trip._list[-1].actor.suit
		var gap := func() -> float:
			suit.follow()
			return suit.fingertip().distance_to(p.baby.holding.at)
		await wait_for(func(): return false, 1)
		check(gap.call() < .02 and p.baby.holding.curl == 0, "%s：%s的手指搭在手心里，差 %.3f 米" % [kind, trip._last_name(), gap.call()])
		trip.grip()
		await wait_for(func(): return false, 1)
		p.baby.hold()
		var arm: Node3D = p.baby.arms[p.baby.holding.i]
		var off: float = arm.position.distance_to(Vector3(.11 * (p.baby.holding.i * 2 - 1), .183, 0))
		check(gap.call() < .005 and p.baby.holding.curl == 1 and off < .03, "%s：攥住了，差 %.3f 米，胳膊没脱开（%.3f）" % [kind, gap.call(), off])
		trip.grip()
		await wait_for(func(): return false, .5)
		check(p.baby.holding.curl == 0, "%s：松开了" % kind)

func ride_home() -> void:
	await be_born(birth(Vector2(500, 1300), func(s): return s.wealth < 2 and Story.at_home(s, 0) and Story.at_home(s, 1)))
	var ward: Vector3 = life.hospital.birth.global_position
	check(trip.stage == "产房" and p.lying and p.global_position.distance_to(ward) < .4, "睁眼在产房的床上，离床位 %.2f 米" % p.global_position.distance_to(ward))
	check(trip._list.size() == 2 and trip._list.all(func(q): return q.actor.visible and q.actor.global_position.distance_to(ward) < 2.5), "爸妈守在床两边")
	check(is_instance_valid(trip.car.ride) and trip.car.taxi, "车等在医院外头")
	check(await wait_for(func(): return p.target == trip._finger, 4), "手指伸到手心里：%s" % trip.finger_words())
	p.target.use()
	await wait_for(func(): return false, 12)
	check(trip.stage == "产房" and nurse.who == null and trip.gripped, "攥着不放，他就走不开")
	p.target.use()
	keys([KEY_SPACE])
	check(await wait_for(func(): return nurse.held, 8), "哭出声，就抱起来了")
	check(p.baby.holding.is_empty() and life.household.people.all(func(q): return q.actor.suit.point.is_empty()), "抱起来以后手指收回去了")
	keys([])
	# 出产房时往大厅那边探一下
	await wait_for(func(): return trip._path.size() > 0, 6)
	await wait_for(func(): return false, 3)
	var at := world.where()
	keys([KEY_A])
	await wait_for(func(): return false, 2.5)
	keys([])
	check(world.where().distance_to(at) > .8, "路上往旁边探身，他就往那边走（%.1f 米）" % world.where().distance_to(at))
	check(await wait_for(func(): return trip.car.aboard, 150), "接着走出医院，抱着上了车")
	var left_at: float = world.day_night.date + world.day_night.hour / 24.0   # 出生的钟点是随机的，只看走了多久
	var spin := 0.0
	var got := false
	for i in 60 * 700:   # 一路看着窗外，不打盹
		if not trip.car.aboard:
			got = true
			break
		spin += .012
		p.look_to(p._yaw + .008 * sin(spin), .05)
		keys([KEY_W] if i % 300 < 3 else [])
		await watch()
	keys([])
	check(got, "一路开到家附近")
	var spent: float = (world.day_night.date + world.day_night.hour / 24.0 - left_at) * 24.0
	check(spent < 2, "路上的钟走得慢，一路用了 %.1f 个钟头" % spent)
	check(await wait_for(func(): return nurse.in_crib() and nurse.who == null, 400), "下车、上楼、放进摇篮")
	check(dark < .01, "从产房到摇篮一次没黑过屏（最黑 %.2f）" % dark)
	check(leap < .8, "睁着眼时没有跳过（一帧最多 %.2f 米）" % leap)
	check(hands_.size() == 1, "一直是同一个人抱着")
	check(stuck < 20, "没从墙里走（%d 帧）" % stuck)
	check(walked > 600 and beside > walked * .6, "另一位大多并肩走着（%d/%d 帧）" % [beside, walked])
	check(through < 20 and mate_stuck < 60, "两个人没叠到一块儿（%d 帧），他也没从墙里走（%d 帧）" % [through, mate_stuck])
	check(behind < 3.5, "他没落下（最远 %.1f 米）" % behind)
	check(trip.stage == "" and life.at_home() and life.s.get("came_home", false) and Story.valid(life.s), "到家了，存档校验通过")
	check(not life.opened, "没开过面板")
	await until(func(): return not is_instance_valid(trip.car.ride), 60)
	check(not is_instance_valid(trip.car.ride), "出租车开走了")
	check(await until(func(): return life.household.people.all(func(q): return q.actor.get_parent() == world.birth_home), 5), "人都回到家里")

## 什么都不按：自己抱走、上车、睡着、到家
func asleep_home() -> void:
	await be_born(birth(Vector2(4000, 9000), func(s): return s.wealth == 2 and Story.at_home(s, 0) and Story.at_home(s, 1)))
	check(not trip.car.taxi, "手头宽裕，自家的车来接")
	check(await wait_for(func(): return trip.car.aboard, 200), "不哭不闹，过一会儿也抱着出院")
	var hour: float = world.day_night.hour
	check(await wait_for(func(): return nurse.first.lids > .95, 40), "车上不动弹，眼皮合上")
	check(await wait_for(func(): return not trip.car.aboard, 120), "再睁眼快到家了")
	check(world.day_night.hour > hour + .1, "钟走了 %.2f 小时" % (world.day_night.hour - hour))
	check(await wait_for(func(): return nurse.in_crib() and nurse.who == null, 400), "放进摇篮")
	check(dark < .01 and hands_.size() == 1, "没黑过屏，没换过人")
	check(await wait_for(func(): return life.household.people.filter(func(q): return life.household.present(q)).all(func(q): return not trip.owns(q)), 90), "停车的那位也回来了")

## 车上打挺：靠边下车，透口气再走
func halfway() -> void:
	await be_born(birth(Vector2(1500, 3000)))
	await wait_for(func(): return trip.car.aboard, 200)
	await wait_for(func(): return false, 8)
	keys([KEY_S])
	check(await wait_for(func(): return not trip.car.aboard, 30), "打挺，车靠边停下")
	keys([])
	await wait_for(func(): return false, 1)
	check(nurse.held and trip.car.state == "停", "抱着你站在路边，车等着")
	var at := world.where()
	p.look_to(trip.car.ride.global_rotation.y - PI / 2, 0)
	keys([KEY_W])
	await wait_for(func(): return false, 3)
	keys([])
	check(world.where().distance_to(at) > .8, "在路边走走（%.1f 米）" % world.where().distance_to(at))
	check(await wait_for(func(): return trip.car.aboard, 60), "歇够了接着上车")
	for q in [1, 2]: p.life.data.needs[q] = 5.0
	await wait_for(func(): return false, .5)
	check(p.life.data.needs[1] > 50 and p.life.data.needs[2] > 50 and nurse.held, "路上饿了，有奶瓶喂")
	# 产房里不想走
	await be_born(birth(Vector2(1500, 3000)))
	await wait_for(func(): return nurse.steps and nurse.steps[0][0] == "走", 60)
	await wait_for(func(): return false, 6)
	keys([KEY_S])
	await wait_for(func(): return false, 1)
	keys([])
	check(await wait_for(func(): return trip.stage == "产房" and not nurse.held, 60), "还在医院里打挺，抱回床上再躺会儿")
	life.go_home()
	check(await until(func(): return life.at_home() and not p.locked, 15), "面板里照样能直接回家")
	await step_frames(30)
	check(trip.stage == "" and not is_instance_valid(trip.car.ride) and life.household.people.all(func(q): return q.actor.get_parent() == world.birth_home), "车收走，人都在家")

## 在客厅里抱起来，探身出家门
func go_down() -> bool:
	needs(95)
	p.global_position = world.birth_home.to_global(Vector3(0, .03, 2.6))
	await step_frames(30)
	if not await cry_for_help(): return false
	await until(func(): return nurse.steps and nurse.steps[0][0] == "歇", 25)
	needs(95)
	var home = world.birth_home
	await lean_to(home.floor_near(Vector3(0, 0, home.plan.d - 1.0)), .4, 25, {})
	look_home(Vector3(0, 1.2, home.plan.d + 3))
	keys([KEY_W])
	await until(func(): return trip.stage == "遛弯", 10)
	keys([])
	return trip.stage == "遛弯"

func downstairs(kind: String) -> void:
	var st := pick(kind, func(s): return Shop_of(s).is_empty())
	await settle(st, 1.0, 10.0)
	check(not await go_down(), "%s　没满俩月，说好过俩月再下楼" % kind)
	st.born = world.day_night.date - 90
	life._apply_age()
	nurse.reset()
	check(await go_down(), "%s　往门口探身，抱你下楼" % kind)
	reset_watch()
	check(await wait_for(func(): return nurse.steps and nurse.steps[0][0] == "溜达", 150), "%s　走到单元门外" % kind)
	check(await wait_for(func(): return trip.neighbours.size() == 2, 12) and trip.neighbours.all(func(n): return n.visible), "%s　邻居坐在楼下：%s" % [kind, trip.neighbours.map(func(n): return n.title)])
	# 自己指路
	var at := world.where()
	for k in 4:
		p.look_to(world.birth_home.outside.global_rotation.y + k * .9 - 1.3, 0)
		keys([KEY_W])
		await wait_for(func(): return false, 2.5)
	keys([])
	check(world.where().distance_to(at) > 1.0 and nurse.held, "%s　指哪儿走哪儿（挪了 %.1f 米）" % [kind, world.where().distance_to(at)])
	check(await wait_for(func(): return nurse.steps and nurse.steps[0][0] == "串门", 60), "%s　不指路，他就去跟邻居说话" % kind)
	check(await wait_for(func(): return nurse.steps and nurse.steps[0] == ["走", "楼下"], 120), "%s　逛够了往回走" % kind)
	check(await wait_for(func(): return trip.stage == "" and life.at_home() and not nurse.held, 200), "%s　回家放下" % kind)
	check(dark < .01 and leap < .5 and stuck < 20, "%s　不黑屏、不跳（%.2f）、不穿墙（%d）" % [kind, leap, stuck])
	check(life.s.has("first_out") and Story.valid(life.s), "%s　记下头一回下楼" % kind)

func Shop_of(s: Dictionary) -> Array: return load("res://脚本/小铺.gd").of(s)

func outdoors(st: Dictionary, months: float) -> bool:
	await settle(st, months, 10.0)
	if not await go_down(): return false
	reset_watch()
	return await wait_for(func(): return nurse.steps and nurse.steps[0][0] == "溜达", 150)

func shy() -> void:
	var st := pick("平房")
	check(await outdoors(st, 8.0), "抱到楼下")
	check(await wait_for(func(): return nurse.steps[0][0] == "串门" and trip.neighbours[nurse.steps[0][1]].offer > .9, 60), "邻居伸手要抱")
	var n = trip.neighbours[nurse.steps[0][1]]
	var to: Vector3 = n.global_position - nurse.who.actor.global_position
	p.look_to(atan2(to.x, to.z), 0)
	keys([KEY_W])
	check(await wait_for(func(): return nurse.steps[0][0] != "串门", 5), "往自家人怀里躲，就不给抱")
	keys([])
	check(await wait_for(func(): return nurse.steps[0][0] == "串门" and trip.neighbours[nurse.steps[0][1]].offer > .9, 60), "第二位也伸手")
	n = trip.neighbours[nurse.steps[0][1]]
	to = n.global_position - nurse.who.actor.global_position
	p.look_to(atan2(-to.x, -to.z), 0)
	keys([KEY_W])
	check(await wait_for(func(): return trip.elsewhere, 5), "往%s那边探，就让抱了" % n.title)
	keys([])
	await wait_for(func(): return false, 3)
	check(p.eye().distance_to(n.actor.to_global(nurse.ARMS)) < .1, "在%s怀里" % n.title)
	keys([KEY_SPACE])
	check(await wait_for(func(): return not trip.elsewhere, 5), "一哭就递回来")
	keys([])
	await wait_for(func(): return false, 2)
	check(nurse.held and p.eye().distance_to(nurse.who.actor.to_global(nurse.ARMS)) < .1, "回到自家人怀里")
	check(leap < .5, "换手时视线是挪过去的，不跳（%.2f）" % leap)

func shop() -> void:
	var ok := 0
	var tried := 0
	for i in 400:
		if tried >= 4: break
		var st := born(i)
		if Shop_of(st).is_empty() or st.home.kind == "别墅": continue
		tried += 1
		await settle(st, 4.0, 10.0)
		if await until(func(): return trip.shop != null or trip._shop_try > 2, 25) and trip.shop: ok += 1
		print("  %s %s　铺子 %s" % [st.home.kind, Shop_of(st), trip.shop.global_position.distance_to(world.birth_home.outside.global_position) if trip.shop else "没地方"])
		if trip.shop and tried < 4 and ok == 1: await tend(st)
	# 看店的那位自己抱你下来，也能去开门
	var found := false
	for i in 2000:
		var st := born(i)
		var of := Shop_of(st)
		if of.is_empty() or st.home.kind != "平房": continue
		found = true
		await settle(st, 4.0, 10.0)
		await until(func(): return trip.shop != null and trip.neighbours.size() == 2, 25)
		needs(95)
		everyone("陪你")
		for k in 2: trip._told_today("邻居%d" % k)
		nurse._start(life.household.people.filter(func(q): return q.who == of[1])[0], "", [["起"], ["来"], ["抱"]] + trip.stroll())
		check(await wait_for(func(): return nurse.steps and nurse.steps[0][0] == "守店", 150) and trip.shop.open and not life.household.people.any(trip.at_work), "铺子关着，%s抱你去把门开了" % nurse.NAMES[of[1]])
		break
	check(found, "有开店的平房人家")
	check(ok >= 3, "开店的人家，楼下找得到地方摆铺子（%d/%d）" % [ok, tried])

func tend(st: Dictionary) -> void:
	check(await go_down(), "抱下楼")
	reset_watch()
	check(await wait_for(func(): return nurse.steps[0][0] == "守店", 260), "逛到自家%s，把你放在柜台后头的提篮里" % trip.shop.trade[0])
	check(not nurse.held and p.lying and trip.in_basket(), "躺在提篮里，没人按着你")
	check(dark < .01 and leap < .6, "路上不黑屏、不跳（%.2f）" % leap)
	check(await wait_for(func(): return trip.shop.customer != null, 60), "有街坊来买东西")
	var mood: float = p.life.data.needs[5]
	p.life.data.needs[5] = 60.0
	keys([KEY_SPACE])
	await step_frames(4)
	keys([])
	await step_frames(4)
	check(p.life.data.needs[5] > 60.0, "冲他咿呀一声，他逗你")
	keys([KEY_SPACE])
	check(await wait_for(func(): return nurse.held, 8), "一哭就抱起来")
	keys([])
	check(await wait_for(func(): return trip.stage == "" and life.at_home(), 260), "再抱回家")
	check(Story.valid(life.s) and life.s.get("first_shop", false), "记下头一回看店")

func on_foot() -> void:
	var st := pick("平房")
	check(await outdoors(st, 9.0), "抱到楼下")
	keys([KEY_S])
	check(await wait_for(func(): return not nurse.held, 10), "会爬了，打挺就放到地上")
	keys([])
	await wait_for(func(): return false, 1)
	var at := p.global_position
	p.look_to(world.birth_home.outside.global_rotation.y + PI, 0)
	keys([KEY_W])
	await wait_for(func(): return false, 5)
	keys([])
	check(p.global_position.distance_to(at) > .8 and absf(p.global_position.y - at.y) < .4, "在外头地上自己爬了 %.1f 米" % p.global_position.distance_to(at))
	check(nurse.who and nurse.who.actor.global_position.distance_to(p.global_position) < 2.2, "他在后头跟着")
	keys([KEY_SPACE])
	check(await wait_for(func(): return nurse.held, 8), "一哭又抱起来")
	keys([])
	check(await wait_for(func(): return trip.stage == "" and life.at_home() and not nurse.held, 300), "逛完回家")
	# 下午他自己张罗
	st.born = world.day_night.date - 120
	life._apply_age()
	var ready := false
	for d in 12:
		world.day_night.date += 1
		st.born += 1
		st.last = world.day_night.date - 1
		world.day_night.hour = 15.6
		life._restored()
		everyone("陪你")
		needs(95)
		at_spot_(Vector3(0, 0, 2.4))
		nurse._rest = 0.0
		if await until(func(): return trip.stage == "遛弯", 30):
			ready = true
			break
	check(ready, "下午天好，带你的人自己抱你下楼")

## 家在楼上，楼下的地比家里低好几层：放到地上照样抱得起来
func from_above() -> void:
	check(await outdoors(pick("板楼", func(q): return q.home.floor >= 2), 9.0), "从楼上抱到楼下")
	var drop: float = world.birth_home.global_position.y - p.global_position.y
	check(drop > 3, "楼下比家里低 %.1f 米" % drop)
	keys([KEY_S])
	check(await wait_for(func(): return not nurse.held, 10), "打挺放到地上")
	keys([])
	await wait_for(func(): return false, 1)
	var far := 0.0
	keys([KEY_SPACE])
	for i in 60 * 8:
		await watch()
		if nurse.held: break
		if nurse.who: far = maxf(far, absf(nurse.who.actor.global_position.y - p.global_position.y))
	keys([])
	check(nurse.held, "一哭又抱起来")
	check(far < 1, "他蹲在地上抱，没飘到天上去（最高差 %.2f 米）" % far)

func at_spot_(at: Vector3) -> void:
	p.global_position = world.birth_home.to_global(at + Vector3.UP * .03)
	p.velocity = Vector3.ZERO

func reload() -> void:
	await be_born(birth(Vector2(1500, 4000)))
	await wait_for(func(): return trip.car.aboard, 200)
	await wait_for(func(): return false, 10)
	var at := world.where()
	check(Saves.save_game(current_scene, ui.dream, world), "坐在车上能存档")
	Saves.restore(current_scene, ui.dream, world)
	await step_frames(30)
	check(world.where().distance_to(at) < 30, "读回来还在半路上")
	check(await until(func(): return trip.stage == "回家" and nurse.held, 12), "家里人马上抱起来")
	check(await wait_for(func(): return nurse.in_crib() and nurse.who == null, 600), "还是平平安安送到摇篮里")

func villa_stairs() -> void:
	await settle(pick("别墅"), 8, 10.0)
	needs(95)
	var home = world.birth_home
	var foot: Vector3 = home.stair_foot + Vector3.RIGHT * .45
	p.global_position = home.to_global(foot + Vector3.UP * .03)
	await step_frames(30)
	check(await cry_for_help(), "楼梯口抱起来")
	await until(func(): return nurse.steps and nurse.steps[0][0] == "歇", 25)
	needs(95)
	check(await lean_to(foot, .24, 12, {}), "走到楼梯脚")
	if not nurse.held: return
	var start := p.global_position.y
	p.look_to(home.global_rotation.y + PI / 2, 0)
	keys([KEY_W])
	await step_frames(80)
	keys([])
	var mid: Vector3 = nurse.who.at
	check(home.on_stairs(mid) and p.global_position.y > start + .2, "大人和孩子一起上楼")
	await step_frames(20)
	check(mid == nurse.who.at, "松开按键停在楼梯上")
	p.look_to(home.global_rotation.y - PI / 2, 0)
	keys([KEY_W])
	await step_frames(25)
	check(nurse.who.at.y < mid.y, "楼梯中间能折返")
	p.look_to(home.global_rotation.y + PI / 2, 0)
	check(await until(func(): return nurse.who.at.y == home.stair_top.y, 9), "到达二楼")
	keys([])
	var landing: Vector3 = home.stair_top + Vector3.LEFT * .4
	check(await lean_to(landing, .15, 3, {}), "走出二楼楼梯口")
	p.look_to(home.global_rotation.y - PI / 2, 0)
	keys([KEY_W])
	check(await until(func(): return nurse.who.at.y == 0, 9), "从二楼抱回一楼")
	keys([])

func lean_home() -> void:
	var ready := await outdoors(pick("板楼", func(q): return q.home.floor >= 2), 8.0)
	check(ready, "从楼上抱到单元门外")
	if not ready: return
	p.look_to(world.birth_home.global_rotation.y, 0)
	keys([KEY_W])
	check(await until(func(): return nurse.steps and nurse.steps[0][0] == "上楼", 3), "朝单元门持续探身能上楼")
	keys([])
	check(await until(func(): return trip.stage == "" and life.at_home(), 150), "沿楼梯回到家里")
