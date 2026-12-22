extends SceneTree
## 小学上学放学：近的步行、远的坐通学公交、宽裕人家爸妈开车。
## 用法（APPDATA 指向 .godot/test/ 下任意一处，不碰真存档；几种情形可以分开同时跑，各用各的 APPDATA）：
## $env:DREAM_TEST=1; $env:APPDATA="$PWD\.godot\test\roaming"; Godot --headless --fixed-fps 60 --script res://工具/上学路测试.gd -- 公交
## 情形：各家（抽两百户，远的都得有车坐）、步行、公交、开车；后两种再加一段：上车（站牌、半路下车）、路上（开完全程到校）、放学。不加 --headless、改用 --windowed 会在 .godot/上学路截图/ 存图。
const Story := preload("res://脚本/人生档案.gd")
const Saves := preload("res://脚本/存档.gd")
const Place := preload("res://脚本/落户.gd")
var fails := 0
var ui
var life
var road
var p: Player
var day: DayNight
var kind := "公交"
var part := "上车"
var shots := DisplayServer.get_name() != "headless"

func _initialize() -> void:
	OS.set_environment("DREAM_TEST", "1")
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(("通过  " if ok else "失败  ") + label)
	if not ok: fails += 1

func frames(n: int) -> void:
	for i in n: await physics_frame

func until(test: Callable, limit: int) -> bool:
	for i in limit:
		if test.call(): return true
		await physics_frame
	return test.call()

func shot(title: String) -> void:
	if not shots: return
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://.godot/上学路截图")
	root.get_texture().get_image().save_png("res://.godot/上学路截图/%s_%s.png" % [kind, title])

func outside_shot(title: String, from: Vector3, look: Vector3) -> void:
	if not shots: return
	var lens := Camera3D.new()
	road.ride.add_child(lens)
	lens.position = from
	lens.look_at(road.ride.to_global(look))
	lens.current = true
	ui.hide()
	await shot(title)
	ui.show()
	lens.queue_free()
	p.cam.current = true

## 走到路边。测试里直接放过去，走路本身别处测过
func stand(at: Vector3) -> void:
	p.global_position = at - life.world.origin() + Vector3.UP * .2
	p.velocity = Vector3.ZERO

func run() -> void:
	if not OS.get_user_data_dir().replace("\\", "/").contains("/.godot/test/"):
		print("请把 APPDATA 指向 .godot/test/ 再跑")
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	if args.size(): kind = args[0]
	if args.size() > 1: part = args[1]
	seed(5)
	Saves.fresh_life = true
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	ui = current_scene.get_node("界面")
	p = ui.player
	life = ui.life_story
	road = life.commute if life else null
	if road == null:
		print("界面或人生脚本没加载起来")
		quit(3)
		return
	day = ui.day_night
	await until(func(): return life.active() and not p.locked, 1500)
	await frames(30)
	if kind == "各家":
		await survey_all()
		print("上学路测试 各家 结束，失败 %d" % fails)
		quit(fails)
		return
	await settle_in()
	check(road.mode() == kind, "%s：%s" % [road.mode(), road.words()])
	if kind == "步行": await on_foot()
	else:
		await {"上车": by_car, "路上": whole_way, "放学": after_school}[part].call()
	print("上学路测试 %s 结束，失败 %d" % [kind, fails])
	quit(fails)

## 挑一户离学校合适远近的人家
func settle_in() -> void:
	var s: Dictionary = life.s
	day.date = DayNight.day_of(2026, 10, 12)
	s.family = "老板" if kind == "开车" else "工薪双职工"
	s.wealth = 2 if kind == "开车" else 1
	s.fjob = "建材公司老板" if kind == "开车" else "工厂工人"
	s.mjob = "银行职员"
	s.away = [false, false]
	s.kin_alive[0] = true
	s.kin_alive[1] = true
	s.kin = [32, 30] if s.kin is Array and s.kin.size() == 2 else s.kin
	s.born = day.date - int(7.3 * 365.25)
	s.last = day.date - 1
	s.injury = ""
	s.pending = ""
	var gate: Vector3 = road.gate().position
	gate = life.world.city.to_local(road.gate().global_position)
	for i in 4000:
		s.seed = 1000 + i
		var h := Place.pick(life.world.city, s)
		if h.is_empty(): continue
		var d := Vector2(h.x - gate.x, h.z - gate.z).length()
		if (d < 900 and d > 250) if kind == "步行" else (d > 4300 and d < 6000):
			s.home = h
			break
	day.hour = 6.5
	var t := Time.get_ticks_msec()
	life._restored()
	print("安家用了 %d 毫秒" % (Time.get_ticks_msec() - t))
	road.reset()
	road._key = []
	t = Time.get_ticks_msec()
	road.survey()
	print("算路用了 %d 毫秒，全长 %.0f 米" % [Time.get_ticks_msec() - t, road._routes["去"].meters if road._routes else road._straight])
	p.global_position = life.world.birth_home.entry.global_position
	await frames(20)
	check(life.stage() == "小学" and life.at_home(), "7 岁，在家里")

## 随机两百户：离得远的都要算得出来回两条路，站牌不能离家太远
func survey_all() -> void:
	var s: Dictionary = life.s.duplicate(true)
	var gate: Vector3 = road._where(road.gate())
	var far := 0
	var lost := []
	var walks := []
	var km := []
	var slow := 0
	for i in 200:
		s.seed = 7000 + i
		s.family = Story.FAMILIES.keys()[i % Story.FAMILIES.size()]
		s.wealth = i % 3
		var h := Place.pick(life.world.city, s)
		if h.is_empty(): continue
		var door: Vector2 = Vector2(h.x, h.z) + road._flat(life.world._city_at)
		if door.distance_to(road._flat(gate)) <= road.WALK: continue
		far += 1
		var t := Time.get_ticks_msec()
		var both: Dictionary = road.plan_routes(door, road._flat(gate))
		slow = maxi(slow, Time.get_ticks_msec() - t)
		if both.is_empty():
			lost.append("%s %d,%d" % [s.family, h.x, h.z])
			continue
		var go: Dictionary = both["去"]
		walks.append(road._flat(road.place(go, go.stop)).distance_to(door))
		km.append(go.meters / 1000)
	walks.sort()
	km.sort()
	check(far > 100 and lost.is_empty(), "远的 %d 户都有车坐，没有的：%s" % [far, lost])
	print("走到站牌：一半 %.0f 米以内，最远 %.0f 米；车程：一半 %.1f 公里以内，最远 %.1f 公里；算路最久 %d 毫秒" % [walks[walks.size() / 2], walks[-1], km[km.size() / 2], km[-1], slow])

func on_foot() -> void:
	check(road.wanted() == "" and road.ride == null, "离得近，没有车")
	stand(road._where(life.world.birth_home.outside))
	await frames(20)
	check(ui.atlas.destination == life.classroom.class_title(), "直接导航去教室")
	check(day.pace < 1, "赶路时钟走得慢")
	var h := day.hour
	await frames(60 * 10)
	check(day.hour - h < .02, "十秒路程钟只走一点")
	var door: Vector3 = road._where(life.world.birth_home.outside)
	stand(door + (door - road._where(road.gate())).normalized() * 200)
	await frames(10)
	check(day.pace == 1, "掉头去别处玩，钟照平常走")

func by_car() -> void:
	var r: Dictionary = road._routes["去"]
	check(r.meters > 4000 and r.meters < 14000, "路线 %.0f 米" % r.meters)
	for way in ["去", "回"]:
		var far := 0.0
		var last: Vector3 = road.place(road._routes[way], 0)
		var turn := 0.0
		var s := 0.0
		while s < road._routes[way].total:
			s += 1.0
			var q: Vector3 = road.place(road._routes[way], s)
			far = maxf(far, last.distance_to(q))
			last = q
		check(far < 3.0, "%s：路线连贯，一米最多挪 %.1f 米" % [way, far])
	var home_at: Vector3 = road._where(life.world.birth_home.outside)
	print("站牌离单元门 %.0f 米，下车处离校门 %.0f 米" % [road._flat(home_at).distance_to(road._flat(road.door_side("去", "stop"))), road._flat(road._where(road.gate())).distance_to(road._flat(road.door_side("去", "goal")))])
	stand(home_at)
	await frames(20)
	check(ui.atlas.destination == road.title(), "出门就往%s领" % road.title())
	if kind == "开车":
		await frames(5)
		check(road.ride != null and road.state == "等", "爸妈的车停在路边")
		check(road._parent != null and road._parent.visible and life.household.escort == road.who, "开车的人站在车边，家里那个不重影")
	stand(road.door_side("去", "stop") + Vector3(.5, 0, .5))
	check(await until(func(): return road.ride != null and road.state == "等", 60 * 40), "车到了站，等着人上")
	await frames(60)
	# 真的对准车门按 E
	var door: Vector3 = road._spot.global_position + Vector3.UP * 1.0
	stand(road.ride.position + road.ride.basis * Vector3(road.ride.wide + 1.5, 0, road._spot.position.z))
	await frames(20)
	var to: Vector3 = door - p.eye()
	p.look_to(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
	await frames(6)
	check(p.target == road._spot, "准星对得上车门")
	await outside_shot("停站", Vector3(6.5, 2.4, -8.5), Vector3(0, 1.3, 0))
	await shot("站在车门前")
	if p.target == road._spot: p.target.use()
	else: road.board()
	await frames(10)
	check(road.aboard and p.held and not p.locked, "上了车，人没被锁住")
	await shot("车里")
	if shots:
		for look in [["往左看", 1.3], ["往右看", -1.3], ["往后看", PI]]:
			p.look_to(road.ride.global_rotation.y + look[1], -.12)
			await frames(3)
			await shot(look[0])
		p.look_to(road.ride.global_rotation.y, -.05)
	var from: float = road.at
	var clock := day.hour
	await until(func(): return road.at > from + 150, 60 * 90)
	check(road.at > from + 100, "车开起来了，走了 %.0f 米" % (road.at - from))
	await shot("路上")
	check(p.global_position.distance_to(road.ride.global_position) < 5, "人在车上")
	check((p.global_position + life.world.origin()).distance_to(road.ride.position) < 5, "原点挪了也还在车上")
	if kind == "公交":
		Input.parse_input_event(_press(KEY_S, true))
		await frames(90)
		Input.parse_input_event(_press(KEY_S, false))
		check(road._standing and road._seat.z > .5, "在公交过道里往后走")
		await shot("过道")
		road.key(KEY_C)
		check(not road._standing, "又坐下了")
	# 半路下车，再上来
	road.key(KEY_E)
	check(await until(func(): return not road.aboard, 60 * 20), "叫停后靠边，半路下了车")
	check(not p.held and road.state == "停" and p.is_physics_processing(), "下车就能自己走")
	await outside_shot("半路", Vector3(7, 2.2, 7.5), Vector3(0, 1.2, -1))
	await frames(60)
	check(p.global_position.distance_to(road.ride.global_position) < 8, "车在原地等")
	road.board()
	check(road.aboard, "又上了车")

func get_on(way: String) -> void:
	stand(road.door_side(way, "stop") + Vector3(.5, 0, .5))
	await until(func(): return road.ride != null and road.trip == way and road.state == "等", 60 * 100)
	road.board()
	check(road.aboard, "上了车，%s" % way)

func whole_way() -> void:
	stand(road._where(life.world.birth_home.outside))
	await frames(10)
	await get_on("去")
	var clock := day.hour
	var worst := 0
	var idle := 0
	var bumps := 0
	var seen := 0
	var from: float = road.at
	for i in 60 * 25:
		await physics_frame
		idle = idle + 1 if road.ride.speed < .2 and road.flow.stop_distance(road.ride.position, -road.ride.basis.z, road.ride.half) > 4 else 0
		worst = maxi(worst, idle)
		if i % 10 == 0:
			seen += 1
			for c in road.flow.cars:
				if c.visible and c.position.distance_to(road.ride.position) < 2.0: bumps += 1
		if road._parked(): break
	check(worst < 60 * 12, "没被堵死，最久停了 %.1f 秒" % (worst / 60.0))
	print("二十五秒走了 %.0f 米，和街车叠在一起 %d/%d 次" % [road.at - from, bumps, seen])
	var t := Time.get_ticks_usec()
	for i in 200:
		road.flow.stop_distance(road.ride.position, -road.ride.basis.z, road.ride.half)
		road.flow._look(road.ride, road.flow._around(road.ride.position), Vector3(1e6, 0, 1e6))
	print("物理一帧 %.1f 毫秒" % (Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000))
	print("看路一次 %.0f 微秒" % ((Time.get_ticks_usec() - t) / 200.0))
	if not road._parked():
		await road.doze()
		check(road._routes["去"].goal - road.at < 200, "打个盹，醒来快到了")
	check(await until(func(): return road._arrived, 60 * 100), "开到了学校")
	check(day.hour < 8.0, "%.2f 点到的，不迟到（%.2f 点上的车）" % [day.hour, clock])
	await outside_shot("到校", Vector3(8, 3, -9), Vector3(0, 1.3, 0))
	road.key(KEY_E)
	await frames(10)
	check(not road.aboard and road._to(road._where(road.gate())) < 260, "在校门附近下车，离校门 %.0f 米" % road._to(road._where(road.gate())))
	check(ui.atlas.destination == life.classroom.class_title(), "接着导航去教室")
	stand(road._where(road.gate()))
	check(await until(func(): return road.ride == null, 60 * 100), "车开走了")
	check(road.wanted() == "", "上午不再来接")
	check(life.household.escort == -1, "送完人，家长该干嘛干嘛")

func after_school() -> void:
	road._done["去"] = day.date
	stand(road._where(road.gate()))
	day.hour = 16.52
	await frames(30)
	check(road.ride != null and road.trip == "回", "放学有车等在外头：%s" % road.by)
	check(ui.atlas.destination == road.title("回"), "放学导航到%s" % road.title("回"))
	await get_on("回")
	await until(func(): return road.at > road._routes["回"].stop + 40, 60 * 60)
	await road.doze()
	check(await until(func(): return road._arrived, 60 * 100), "开到了家附近")
	road.key(KEY_E)
	await frames(10)
	var home_at: Vector3 = road._where(life.world.birth_home.outside)
	check(road._to(home_at) < 420, "下车离单元门 %.0f 米" % road._to(home_at))
	check(ui.atlas.destination == "出生的家", "导航回家")
	# 坐在车上从面板里直接回家，不能把人拽回来
	road._done = {}
	day.hour = 7.0
	await get_on("去")
	await life.go_home()
	await frames(20)
	check(not road.aboard and not p.held and not p.locked and life.at_home(), "从面板回家，车放人")

func _press(code: Key, on: bool) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = on
	return e
