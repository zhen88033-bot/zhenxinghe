extends "res://工具/家人测试.gd"
## 婴儿时期第一步「哭和抱」：月龄本事、哭来大人、探身指路、打挺下地、喂奶换尿布哄睡，四种房子各走一遍。
## Godot --headless --fixed-fps 60 --script res://工具/婴儿测试.gd -- 板楼
## 后面写 板楼、高层、平房、别墅、照料、长大，只测一类；不写全测。先设 DREAM_TEST=1，APPDATA 指向空目录。
var nurse:
	get: return life.household.nurse

func run() -> void:
	var want := Array(OS.get_cmdline_user_args())
	if want.is_empty(): want = Array(Place.KINDS) + ["照料", "长大"]
	change_scene_to_file("res://场景/主场景.tscn")
	for i in 30: await physics_frame
	ui = current_scene.get_node("界面")
	life = ui.life_story
	world = ui.travel
	p = ui.player
	world.day_night.date = 20622
	world.day_night.hour = 13.2
	await world.go(true, world.city.get_node("进城的地方"))
	for kind in Place.KINDS:
		if kind in want: await carried_about(kind)
	if "照料" in want: await care()
	if "长大" in want: await grow()
	unload_current_scene()
	await frames(5)
	print("婴儿测试完成，失败 %d 项" % fails)
	quit(1 if fails else 0)

func settle(st: Dictionary, months: float, hour := 13.2) -> void:
	world.day_night.hour = hour
	st.born = world.day_night.date - int(months * 30.44)
	st.last = world.day_night.date - 1
	await move_in(st)
	var spot: Marker3D = life.landing()
	p.global_position = spot.global_position
	p.look_to(spot.global_rotation.y, .3)
	life.household.refresh()
	nurse._rest = 0.0
	needs(90)
	await frames(20)

func needs(v: float) -> void:
	for i in range(1, 6): p.life.data.needs[i] = v

func keys(list: Array) -> void:
	p.touch_keys = {}
	for k in list: p.touch_keys[k] = 1.0

func step_frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame

## 等到 done 成立，最多 sec 秒
func until(done: Callable, sec: float) -> bool:
	for i in int(sec * 60):
		if done.call(): return true
		await physics_frame
		await process_frame
	return done.call()

func cry_for_help() -> bool:
	keys([KEY_SPACE])
	var ok := await until(func(): return nurse.held, 40)
	keys([])
	return ok

## 看着家里某处，按住 W，直到大人抱到跟前。路上查穿墙、跳动
func lean_to(at: Vector3, near: float, sec: float, seen: Dictionary) -> bool:
	var home = world.birth_home
	var body := CapsuleShape3D.new()
	body.radius = .1
	body.height = 1.0
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.collision_mask = 1
	query.exclude = [p.get_rid()]
	var before := p.global_position
	keys([KEY_W])
	var ok := false
	for i in int(sec * 60):
		if nurse.who == null: break
		var from: Vector3 = nurse.who.at
		if from.distance_to(at) < near:
			ok = true
			break
		var path = home.route(from, at)
		var to: Vector3 = path[0] - from if path.size() else at - from
		if to.length() > .05: p.look_to(home.global_rotation.y + atan2(-to.x, -to.z), 0)
		await physics_frame
		await process_frame
		if nurse.who == null: break
		seen.jump = maxf(seen.get("jump", 0.0), before.distance_to(p.global_position))
		before = p.global_position
		query.transform = Transform3D(Basis.IDENTITY, home.to_global(nurse.who.at + Vector3.UP * .95))
		if not p.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty(): seen.hit = seen.get("hit", 0) + 1
	keys([])
	return ok

func carried_about(kind: String) -> void:
	var bays := {}
	for i in 3000:
		if bays.size() >= 2: break
		var st := born(i)
		if st.home.kind != kind or bays.has(st.home.bays): continue
		bays[st.home.bays] = true
		await settle(st, 0)
		var home = world.birth_home
		var tag := "%s %d 开间" % [kind, st.home.bays]
		check(p.lying and p.crawling and nurse.in_crib(), "%s　刚出生躺在摇篮里 %s" % [tag, home.to_local(p.global_position)])
		var at := p.global_position
		keys([KEY_W])
		await step_frames(60)
		check(p.global_position.distance_to(at) < .02, "%s　还不会爬，使劲也挪不动" % tag)
		keys([])
		check(await cry_for_help(), "%s　哭一阵就有人抱起来" % tag)
		if not nurse.held: continue
		check(await until(func(): return nurse.steps and nurse.steps[0][0] == "歇", 25), "%s　没别的事，就抱着你" % tag)
		var seen := {}
		check(await lean_to(home.floor_near(Vector3(0, 0, 1.4)), .35, 25, seen), "%s　探身让大人抱到客厅窗前" % tag)
		var hole: Array = home.block.holes_back[home.plan.left]
		var base: float = Place.GROUND + (home.plan.home.floor - 1) * home.block.fh
		look_home(Vector3((hole[0] + hole[1]) / 2, (hole[2] + hole[3]) / 2 - base, 0))
		await until(func(): return life.s.has("first_view"), 4)
		check(life.s.has("first_view"), "%s　看窗外，记下第一次看呼和浩特" % tag)
		check(await lean_to(home.spots["灶台"].at, .9, 30, seen), "%s　再指到厨房灶台边" % tag)
		check(seen.get("hit", 0) == 0 and seen.jump < .12, "%s　抱着走不穿墙、不跳（碰 %d 帧，一帧最多 %.3f 米）" % [tag, seen.get("hit", 0), seen.jump])
		# 朝着灶台探身
		look_home(home.spots["灶台"].look)
		keys([KEY_W])
		await step_frames(90)
		keys([])
		check(nurse.held, "%s　大人不让碰灶台，还抱着" % tag)
		keys([KEY_S])
		check(await until(func(): return not nurse.held, 25), "%s　打挺就放下来" % tag)
		keys([])
		await step_frames(60)
		var you = home.to_local(p.global_position)
		check(nurse.in_crib() or absf(you.y) < .1 and home.floor_near(you).distance_to(you) < .2, "%s　稳稳放在地上或摇篮里 %s" % [tag, you])
		check(await until(func(): return nurse.who == null, 5), "%s　放下以后大人接着过自己的日子" % tag)

func look_home(at: Vector3) -> void:
	var to: Vector3 = world.birth_home.to_global(at) - p.eye()
	p.look_to(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))

func care() -> void:
	var st := pick("板楼")
	await settle(st, 0)
	var home = world.birth_home
	for q in [["饿", [1, 2], 20.0], ["尿", [4], 20.0], ["困", [3], 20.0]]:
		if nurse.who != null:
			keys([KEY_S])
			await until(func(): return nurse.who == null, 30)
			keys([])
		needs(90)
		for i in q[1]: p.life.data.needs[i] = q[2]
		nurse._rest = 0.0
		var need_was: String = nurse.need()
		var warm: float = 0.0
		for k in life.s.get("close", {}): warm += life.s.close[k]
		check(need_was == q[0], "%s的时候自己知道" % q[0])
		var ok := await until(func(): return p.life.data.needs[q[1][0]] > 55, 90)
		var after := 0.0
		for k in life.s.get("close", {}): after += life.s.close[k]
		check(ok and after > warm, "不用哭，大人也会来，猜着猜着就猜对了：%s" % q[0])
	check(Story.valid(life.s), "亲近记进档案，校验通过")
	keys([KEY_S])
	await until(func(): return nurse.who == null, 30)
	keys([])
	# 哭得轻，睡在别的屋的听不见
	world.day_night.hour = 2.0
	await step_frames(5)
	needs(90)
	p.global_position = home.to_global(home.spots["灶台"].at + Vector3.UP * .03)
	nurse._rest = 0.0
	check(nurse._nearest(3.0) == null and nurse._nearest(34.0) != null, "半夜哼唧没人醒，放声哭才有人醒")
	p.global_position = home.crib.global_position
	check(await cry_for_help(), "半夜哭醒大人")
	# 抱着时读档、睡觉、关掉都不出岔子
	life.household.refresh()
	await step_frames(10)
	check(not p.held and nurse.who == null and home.to_local(p.global_position).y < .6, "抱着时重新读档，人不悬在半空")
	life.sleep()
	await until(func(): return not p.locked and not life._busy, 1)
	await step_frames(240)
	check(absf(world.day_night.hour - 10.0) < .5 and nurse.in_crib(), "睡一觉过去八小时，醒来在摇篮里（%.1f 点）" % world.day_night.hour)

func grow() -> void:
	var st := pick("板楼")
	await settle(st, 7.5)
	var home = world.birth_home
	check(p.crawling and not p.lying and absf(home.to_local(p.global_position).y) < .1, "七个半月在地毯上，会爬了")
	var at := p.global_position
	p.look_to(home.global_rotation.y + PI, 0)
	keys([KEY_W])
	await step_frames(90)
	keys([])
	check(p.global_position.distance_to(at) > .4, "按 W 爬出去 %.2f 米" % p.global_position.distance_to(at))
	# 门把手够不着
	p.global_position = home.to_global(Vector3(0, .03, home.plan.d - .7))
	await step_frames(5)
	look_home(Vector3(0, .9, home.plan.d))
	await step_frames(5)
	check(not p.target is Door, "够不着家门把手")
	life._talk(life.household.nurse._nearest(INF).who)
	check(await until(func(): return nurse.held, 25), "按 E 伸手，大人过来抱")
	keys([KEY_S])
	check(await until(func(): return not nurse.held, 5), "会爬了，打挺当场就放下")
	keys([])
	await until(func(): return nurse.who == null, 5)
	st.first_steps = "妈妈"
	await settle(st, 24)
	check(not p.crawling and p.baby != null and p.get_node("身体").shape.height < 1.0, "两岁，碰撞体跟身高一样")
	await settle(st, 60)
	check(p.can_open and p.get_node("身体").shape.height == 1.75 and p.step_height > .4, "五岁够得着门，碰撞体恢复")
