extends "res://工具/婴儿手脚测试.gd"
## 婴儿的洗澡和辅食：澡盆、餐椅在各种人家摆不摆得下，放水、拍水、鸭子浮不浮，翻出澡盆被追回来，凑上去吃、扭头不吃、抢勺子、扣碗。
## Godot --headless --fixed-fps 60 --script res://工具/洗澡辅食测试.gd -- 洗澡
## 后面写 摆放、洗澡、翻出、张罗、喂饭、不吃、抢勺、扣碗、猜饿、存档，只测一类；不写全测。先设 DREAM_TEST=1，APPDATA 指向空目录。
var bath:
	get: return nurse.bath
var meal:
	get: return nurse.meal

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
	var all := {"摆放":places, "洗澡":wash, "翻出":flee, "张罗":evening, "喂饭":feed, "不吃":refuse, "抢勺":grab_spoon, "扣碗":flip, "猜饿":hungry, "存档":saving}
	for k in all: if want.is_empty() or k in want: await all[k].call()
	unload_current_scene()
	await frames(5)
	print("洗澡辅食测试完成，失败 %d 项" % fails)
	quit(1 if fails else 0)

func home_of(months: float, hour := 10.0) -> void:
	var st := pick("板楼", func(q): return Story.family_of(q) == "工薪双职工")
	await settle(st, months, hour)
	everyone("陪你")
	nurse._rest = 0.0
	await step_frames(30)

func step_now() -> String: return nurse.steps[0][0] if nurse.steps else ""

func look_for(at: Vector3) -> void:
	look_at_it(at)
	await step_frames(3)

## 各种房子、各种开间
func places() -> void:
	var seen := {}
	var none := []
	for i in 1200:
		if seen.size() >= 14: break
		var st := born(i)
		var key := "%s %d 开间 %d 档" % [st.home.kind, st.home.bays, st.wealth]
		if seen.has(key): continue
		seen[key] = true
		await settle(st, 9)
		var home = world.birth_home
		for q in [bath, meal]:
			if q.prop == null:
				none.append("%s 没%s" % [key, q.title])
				continue
			var ok := true
			for k in home.spots:
				if home.spots[k].at.y > 1: continue
				var way: PackedVector3Array = home.route(Vector3(0, 0, home.plan.d - .8), home.spots[k].at)
				if way.is_empty() or way[-1].distance_to(home.spots[k].at) > .15: ok = false
			var stand: float = home.floor_near(q.side).distance_to(q.side)
			check(ok and stand < .05, "%s　%s在 %s，屋里哪儿都还走得到" % [key, q.title, q.prop.position.snappedf(.01)])
			var body := BoxShape3D.new()
			body.size = Vector3(q.half.x * 2 - .1, .6, q.half.y * 2 - .1)
			var hit := PhysicsShapeQueryParameters3D.new()
			hit.shape = body
			hit.collision_mask = 1
			hit.exclude = [q.prop.get_rid(), p.get_rid()]
			hit.transform = q.prop.global_transform.translated_local(Vector3.UP * .4)
			var list := p.get_world_3d().direct_space_state.intersect_shape(hit, 2)
			check(list.is_empty(), "%s　%s没跟家具叠在一起 %s" % [key, q.title, list.map(func(h): return str(h.collider.get_path()).right(40))])
	print("挤不下的：", none)
	check(none.size() <= seen.size() * .2, "%d 种人家里大多摆得下，挤不下 %d 样" % [seen.size(), none.size()])

func into_tub(months: float) -> bool:
	await home_of(months)
	for i in range(1, 6): p.life.data.needs[i] = 90.0
	p.life.data.needs[4] = 40.0
	bath.invite(nurse._awake()[0], "洗澡")
	return await until(func(): return bath.on and step_now() == "洗", 60)

func wash() -> void:
	check(await into_tub(3), "三个月：大人放水、抱你、放进澡盆")
	if not bath.on: return
	var home = world.birth_home
	check(bath.full > .95 and p.held and not nurse.held, "水放满了，你自己坐在盆里（水 %.2f）" % bath.full)
	check(p.eye().distance_to(bath.eye_at()) < .02, "眼睛在盆沿上头 %.2f" % home.to_local(p.eye()).y)
	await step_frames(120)
	var duck = bath.duck()
	check(bath.inside(duck) and absf(bath.prop.to_local(duck.global_position).y - bath.surf()) < .06, "鸭子浮在水面 %.3f / %.3f" % [bath.prop.to_local(duck.global_position).y, bath.surf()])
	# 冲着大人拍水
	var at: Vector3 = nurse.who.actor.to_global(Vector3(0, .5, 0))
	duck.put(home.to_global(home.floor_near(Vector3(0, 0, 2))))
	var to := at - p.eye()
	p.look_to(atan2(-to.x, -to.z), -.55)
	await step_frames(4)
	check(p.target != null and p.target.prompt() == "拍水", "看着水面，准星提示拍水")
	for i in 5:
		if p.target: p.target.use()
		await step_frames(14)
	check(bath.soaked >= 1 and life.s.has("splash"), "连着拍，溅了大人一脸（%d 回）" % bath.soaked)
	check(bath._spots.size() > 0, "地上溅了水 %d 摊" % bath._spots.size())
	# 按到水底松手
	duck.away = 0.0
	hands.take(duck)
	p.look_to(bath.prop.global_rotation.y, -1.05)
	await step_frames(50)
	var deep: float = bath.surf() - bath.prop.to_local(duck.global_position).y
	hands.drop()
	var top := -1.0
	for i in 90:
		await step_frames(1)
		top = maxf(top, bath.prop.to_local(duck.global_position).y - bath.surf())
	check(deep > .02 and top > .035 and top < .2, "鸭子按下去 %.3f，松手蹦出水面 %.3f" % [deep, top])
	await step_frames(300)
	var clean: float = p.life.data.needs[4]
	check(clean > 52, "越洗越干净 %.0f" % clean)
	keys([KEY_S])
	check(await until(func(): return nurse.held and not bath.on, 8), "按住 S 就抱出来")
	keys([])
	check(await until(func(): return p.life.data.needs[4] > 97, 10) and life.s.has("bathed"), "毛巾擦干了")
	check(await until(func(): return nurse.who == null, 60), "放下你、倒了水，接着过自己的日子")
	check(bath.full < .05 and not p.held and p.eye().y > home.global_position.y, "盆空了，你在摇篮或地毯上 %s" % home.to_local(p.global_position))

func flee() -> void:
	check(await into_tub(9), "九个月：坐进澡盆")
	if not bath.on: return
	var home = world.birth_home
	await step_frames(60)
	p.look_to(home.global_rotation.y + (PI if bath.prop.position.z < 2.4 else 0.0), -.2)
	keys([KEY_W])
	check(await until(func(): return not bath.on, 4), "按住 W 翻出盆沿")
	check(not p.held and p.crawling and absf(home.to_local(p.global_position).y) < .1, "落在地上能爬 %s" % home.to_local(p.global_position))
	var from := p.global_position
	await step_frames(100)
	keys([])
	check(p.global_position.distance_to(from) > .4, "湿漉漉地爬开了 %.2f 米" % p.global_position.distance_to(from))
	check(bath._spots.size() >= 2, "身后一溜水印 %d 个" % bath._spots.size())
	check(await until(func(): return nurse.held, 25), "大人拿毛巾追上来抱住")
	check(await until(func(): return bath.wet <= 0, 12) and life.s.has("fled"), "擦干，记进记事")

func evening() -> void:
	await home_of(6, 19.3)
	everyone("看电视")
	nurse._rest = 0.0
	check(await until(func(): return step_now() == "放水", 25), "晚饭后，大人自己张罗洗澡")
	check(await until(func(): return nurse.held, 25), "过来抱你")
	keys([KEY_S])
	await until(func(): return not nurse.held, 25)
	keys([])
	await until(func(): return nurse.who == null, 15)
	await step_frames(400)
	check(not bath.on and step_now() not in ["放水", "洗"], "打挺说不洗，今天就不再来找你")

func into_chair(months: float) -> bool:
	await home_of(months, 11.0)
	for i in range(1, 6): p.life.data.needs[i] = 90.0
	p.life.data.needs[1] = 40.0
	p.global_position = world.birth_home.to_global(world.birth_home.floor_near(meal.prop.position + Vector3(.3, 0, .3)) + Vector3.UP * .03)
	p.lying = false
	await step_frames(5)
	return meal.offer() != ""

func fed_until(what: String) -> bool: return await until(func(): return meal.phase == what, 12)

func feed() -> void:
	check(await into_chair(7.5), "爬到餐椅跟前能拍一拍")
	meal.pat()
	check(await until(func(): return meal.on and meal.phase == "等", 60), "大人盛了饭，抱你坐进餐椅，勺子递到嘴边")
	if not meal.on: return
	check(meal._tip.distance_to(p.eye()) < .36, "勺子离嘴 %.2f 米" % meal._tip.distance_to(p.eye()))
	var what: String = meal.food
	await step_frames(120)
	check(meal.bites == 0, "你不凑过去，饭就一直等着")
	keys([KEY_W])
	check(await until(func(): return meal.bites >= 3, 30), "按住 W 一口接一口")
	check(p.life.data.needs[1] > 55 and life.s.food.get(what, 0) >= 3, "肚子饱起来，大人记着你吃%s（%s）" % [what, life.s.food])
	keys([])
	# 含着一口喷出来
	keys([KEY_W])
	var n: int = meal.bites
	await until(func(): return meal.bites > n, 12)
	keys([])
	await step_frames(4)
	meal.babble()
	check(meal.bites == n and meal._spots.size() > 0, "点空格噗地喷了一桌")
	keys([KEY_W])
	check(await until(func(): return step_now() == "擦嘴", 60), "吃饱了，擦嘴")
	keys([])
	check(await until(func(): return nurse.held and step_now() == "歇", 15) and not meal.on, "抱出餐椅")
	check(not p.lying and p.crawling, "身子还是原来的样子")

func refuse() -> void:
	await into_chair(7.5)
	meal.pat()
	check(await until(func(): return meal.on and meal.phase == "等", 60), "坐进餐椅")
	var first: String = meal.food
	p.look_to(meal.prop.global_rotation.y + 1.7, 0)
	check(await until(func(): return meal.food not in [first, ""], 30), "扭头三回，大人换了一样：%s → %s" % [first, meal.food])
	check(life.s.food[first] < 0, "记着你不爱吃%s" % first)
	check(await until(func(): return step_now() in ["擦嘴", "抱"], 40), "还不吃就算了，不硬喂")

func grab_spoon() -> void:
	await into_chair(12.5)
	meal.pat()
	check(await until(func(): return meal.on and meal.phase == "等", 60), "坐进餐椅")
	await look_for(meal._tip)
	check(p.target != null and p.target.prompt() == "抢勺子", "看着勺子，提示抢勺子")
	if p.target: p.target.use()
	await step_frames(20)
	check(hands.grasp == meal.spoon and meal.phase == "自己", "勺子到了自己手里")
	for i in 12:
		if life.s.has("self_fed") or not meal.on: break
		await look_for(meal._bowl.global_position + Vector3.UP * .02)
		await until(func(): return meal.loaded, 3)
		hands.taste()
		await step_frames(10)
	check(life.s.has("self_fed"), "自己挖、自己吃，进去了 %d 口" % life.s.get("spoon", 0))
	# 扔到地上
	p.look_to(meal.prop.global_rotation.y + 1.5, .1)
	await step_frames(10)
	hands.drop()
	meal.spoon.linear_velocity = meal.prop.global_basis * Vector3(-1.6, .5, -.6)
	check(await until(func(): return step_now() == "捡", 15), "勺子掉地上，大人去捡")
	check(await until(func(): return step_now() == "喂饭" and meal.phase in ["舀", "送", "等"], 20) and meal.on, "洗洗回来接着喂")

func flip() -> void:
	await into_chair(10)
	meal.pat()
	check(await until(func(): return meal.on and meal.phase == "等", 60), "坐进餐椅")
	await look_for(meal._bowl.global_position + Vector3.UP * .03)
	check(p.target != null and p.target.prompt() == "伸手抓一把", "看着碗，能伸手抓")
	for i in 4:
		meal.dig()
		await step_frames(12)
	await step_frames(60)
	check(meal.phase == "翻了" and meal._bowl.position.y < .1 and life.s.has("flipped"), "抓到第四把，碗扣到了地上")
	check(await until(func(): return nurse.held and not meal.on, 15), "擦擦手抱下来")

func hungry() -> void:
	await home_of(8, 10.5)
	for i in range(1, 6): p.life.data.needs[i] = 90.0
	p.life.data.needs[1] = 30.0
	check(await cry_for_help(), "饿了哭，有人抱")
	life.s.close = {"爸爸":100.0, "妈妈":100.0}
	check(await until(func(): return meal.on, 60), "大人猜你饿了，抱去餐椅喂饭，不冲奶")
	# 坐着时大人被叫走：不会把你丢在椅子里
	nurse._free()
	check(await until(func(): return not meal.on, 25), "跟前没人了，过一会儿就有人来抱")
	await home_of(4, 10.5)
	check(meal.prop == null and bath.prop != null, "四个月还没有餐椅")

func saving() -> void:
	check(await into_tub(9), "坐在澡盆里")
	life.s.food = {"米糊":3}
	life.s.comfort = "小鸭子"
	check(Story.valid(life.s.duplicate(true)), "存得下")
	nurse.reset()
	await step_frames(10)
	check(not bath.on and not p.held and not p.locked and absf(world.birth_home.to_local(p.global_position).y) < .15, "读档、换地方：人好好地在地上")
	for a: float in [2.0, 10.0, 60.0]: check(Story.keepsake(life.s, life.s.born + int(a * 365.25)).contains("小鸭子"), Story.keepsake(life.s, life.s.born + int(a * 365.25)))
	life.s.born = life.day.date - 1200
	life._restored()
	await step_frames(10)
	check(nurse.bath.prop == null and nurse.meal.prop == null, "三岁以后收起来了")
