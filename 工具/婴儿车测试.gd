extends "res://工具/婴儿出门测试.gd"
## 婴儿车：楼下停不停得下，坐进去推着走、拐弯、不穿墙，拨风车、拉篷、打盹，抱出来、回家前推回车位，会走了自己推。
## Godot --headless --fixed-fps 60 --script res://工具/婴儿车测试.gd -- 推着走
## 后面写 停放、推着走、回家、铺子、自己推，只测一类；不写全测。先设 DREAM_TEST=1，APPDATA 指向空目录。
var pram:
	get: return trip.pram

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
	var all := {"停放":parking, "推着走":pushed_along, "回家":go_back, "铺子":by_shop, "自己推":by_self}
	for k in all: if want.is_empty() or k in want: await all[k].call()
	unload_current_scene()
	await frames(5)
	print("婴儿车测试完成，失败 %d 项" % fails)
	quit(1 if fails else 0)

func parking() -> void:
	var seen := {}
	var ok := 0
	for i in 400:
		if seen.size() >= 10: break
		var st := born(i)
		var key := "%s %d" % [st.home.kind, seen.keys().filter(func(k): return k.begins_with(st.home.kind)).size()]
		if key.ends_with("3"): continue
		seen[key] = true
		await settle(st, 4.0, 10.0)
		await until(func(): return pram and (pram.placed or pram._tried >= 4), 14)
		if pram and pram.placed: ok += 1
		print("  %s　%s" % [key, "离门 %.1f 米" % pram.global_position.distance_to(world.birth_home.outside.global_position) if pram and pram.placed else "没地方"])
	check(ok >= seen.size() - 1, "楼下停得下车（%d/%d）" % [ok, seen.size()])

## 抱到楼下，坐进车里
func aboard(kind: String, months: float) -> bool:
	if not await outdoors(pick(kind, func(s): return Shop_of(s).is_empty()), months): return false
	if not await wait_for(func(): return pram and pram.placed and pram.visible, 15): return false
	for k in 2: trip._told_today("邻居%d" % k)
	look_at_pram()
	await step_frames(4)
	check(p.target == pram and pram.prompt() == "坐婴儿车", "在怀里看着车，提示坐婴儿车")
	pram.use()
	return await wait_for(func(): return pram.on and nurse.steps[0][0] == "溜达", 25)

func look_at_pram() -> void:
	var to: Vector3 = pram.to_global(Vector3(0, .6, 0)) - p.eye()
	p.look_to(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))

func pushed_along() -> void:
	check(await aboard("板楼", 5.0), "大人走过去，把你放进婴儿车")
	if not pram.on: return
	await wait_for(func(): return false, 1.5)
	check(p.eye().distance_to(pram.eye_at()) < .03 and nurse.held, "躺在车里")
	reset_watch()
	var at := world.where()
	var bad := 0
	var grip := 0.0
	for k in 4:
		p.look_to(world.birth_home.outside.global_rotation.y + k * 1.1 - 1.6, 0)
		keys([KEY_W])
		for i in 200:
			await watch()
			if not pram._clear(pram.global_position): bad += 1
			var a: Node3D = nurse.who.actor
			grip = maxf(grip, a.global_position.distance_to(pram.global_position))
	keys([])
	check(world.where().distance_to(at) > 1.5, "指哪儿推哪儿（%.1f 米）" % world.where().distance_to(at))
	check(bad < 30 and leap < .3, "车不进墙（%d 帧）、视线不跳（%.2f）" % [bad, leap])
	check(grip < 1.1, "推车的人一直在推把后头（最远 %.2f 米）" % grip)
	p.look_to(pram.global_rotation.y, 0)
	await step_frames(3)
	var pin: Vector3 = pram.global_transform * pram.PIN - p.eye()
	p.look_to(atan2(-pin.x, -pin.z), atan2(pin.y, Vector2(pin.x, pin.z).length()))
	await step_frames(4)
	check(p.target != null and p.target.prompt() == "拨一下风车", "看着风车能拨")
	if p.target: p.target.use()
	check(pram._spin > 20, "风车转起来")
	check(pram.has_meta("foley_vane"), "拨风车从车上出声")
	p.look_to(pram.global_rotation.y, 1.1)
	await step_frames(4)
	check(p.target != null and p.target.prompt() == "推开遮阳篷", "抬头能推开篷")
	if p.target: p.target.use()
	await step_frames(60)
	check(pram.hood < .05, "篷折到后头去了")
	pram._want_hood = 1.0
	p.life.data.needs[3] = 45.0
	trip._idle = -60.0
	p.look_to(pram.global_rotation.y, .1)
	check(await wait_for(func(): return p.life.data.needs[3] > 70, 25), "不动弹就在车里睡着了")
	await wait_for(func(): return false, 3)
	check(pram.on and trip.stage == "遛弯", "醒来还在车里")
	keys([KEY_S])
	check(await wait_for(func(): return not pram.on, 6), "打挺就抱出来")
	keys([])
	await wait_for(func(): return false, 2.5)
	check(nurse.held and p.eye().distance_to(nurse.who.actor.to_global(nurse.ARMS)) < .1 and not trip.elsewhere, "回到怀里，车留在原地")

func go_back() -> void:
	check(await aboard("平房", 5.0), "坐进婴儿车")
	if not pram.on: return
	p.look_to(world.birth_home.outside.global_rotation.y + PI, 0)
	keys([KEY_W])
	await wait_for(func(): return false, 6)
	keys([])
	check(pram.away(), "推开了一段")
	reset_watch()
	keys([KEY_SPACE])
	await wait_for(func(): return nurse.steps[0][0] == "走", 8)
	keys([])
	check(await wait_for(func(): return nurse.steps and nurse.steps[0][0] == "停婴儿车", 90), "一哭就往回推")
	check(await wait_for(func(): return trip.stage == "" and life.at_home() and not nurse.held, 120), "停好车，抱你上楼放下")
	check(not pram.away() and not pram.on and not trip.elsewhere, "车停回原处")
	check(leap < .5 and dark < .01, "不跳（%.2f）、不黑屏" % leap)
	check(Story.valid(life.s) and life.s.has("pram"), "记进记事，存得下")
	# 半路收场：读档、换地方
	check(await aboard("平房", 5.0), "再坐一回")
	nurse.reset()
	await step_frames(5)
	check(not pram.on and not p.held and not trip.elsewhere and not pram.away(), "半路读档，人和车都好好的")

func by_shop() -> void:
	var found := false
	for i in 2000:
		var st := born(i)
		var of := Shop_of(st)
		if of.is_empty() or st.home.kind != "平房": continue
		found = true
		await settle(st, 5.0, 10.0)
		await until(func(): return trip.shop != null and trip.neighbours.size() == 2 and pram and pram.placed, 30)
		needs(95)
		everyone("陪你")
		for k in 2: trip._told_today("邻居%d" % k)
		nurse._start(life.household.people.filter(func(q): return q.who == of[1])[0], "", [["起"], ["来"], ["抱"]] + trip.stroll())
		await wait_for(func(): return nurse.steps and nurse.steps[0][0] == "溜达", 90)
		pram.get_in()
		check(await wait_for(func(): return pram.on, 25), "坐进婴儿车")
		check(await wait_for(func(): return nurse.steps and nurse.steps[0][0] == "守店", 120) and not pram.on and pram.away(), "推到铺子门口，抱进去，车搁在门外")
		keys([KEY_SPACE])
		await wait_for(func(): return nurse.held, 10)
		keys([])
		check(await wait_for(func(): return pram.on, 60), "出来接着坐车")
		check(await wait_for(func(): return trip.stage == "" and life.at_home(), 200) and not pram.away(), "推回楼下，停好回家")
		break
	check(found, "有开店的人家")

func by_self() -> void:
	check(await outdoors(pick("平房", func(s): return Shop_of(s).is_empty()), 20.0), "一岁八个月，抱到楼下")
	await wait_for(func(): return pram and pram.placed, 15)
	hands_toy()
	keys([KEY_S])
	await wait_for(func(): return not nurse.held, 10)
	keys([])
	await wait_for(func(): return false, 1)
	p.global_position = pram.to_global(Vector3(0, .05, .95))
	p.velocity = Vector3.ZERO
	await step_frames(20)
	look_at_pram()
	await step_frames(30)   # 等手停稳，不然算甩出去
	check(p.full == "放进车里", "攥着布老虎看着车：%s" % p.full)
	nurse.hands._let_go()
	await step_frames(4)
	check(pram.rider != null and pram.rider.global_position.distance_to(pram.global_position) < .8, "布老虎坐进车里")
	look_at_pram()
	p.look_to(p._yaw, p._pitch - .3)
	await step_frames(4)
	check(pram.can_push(), "站在车跟前能推")
	pram.push_on()
	await step_frames(15)
	var at: Vector3 = pram.global_position
	keys([KEY_W])
	var bad := 0
	for i in 240:
		if i % 60 == 30: p.look_to(p._yaw + .5, 0)
		await step_frames(1)
		if not pram._clear(pram.global_position): bad += 1
	keys([])
	check(pram.global_position.distance_to(at) > 1.0 and bad < 20, "自己推出去 %.1f 米（蹭墙 %d 帧）" % [pram.global_position.distance_to(at), bad])
	check(pram.pushing and pram.rider != null and pram.rider.global_position.distance_to(pram.global_position) < .8, "布老虎跟着车走")
	keys([KEY_E])
	await step_frames(4)
	keys([])
	await step_frames(4)
	check(not pram.pushing and pram.collision_layer == 3, "按 E 撒手，车停下")
	keys([KEY_SPACE])
	check(await wait_for(func(): return nurse.held, 12), "一哭就抱起来")
	keys([])
	check(await wait_for(func(): return trip.stage == "" and life.at_home(), 300) and not pram.away(), "大人把车推回去再上楼")

func hands_toy() -> void:
	for t in nurse.hands.toys: if t.title == "布老虎": nurse.hands.take(t)
