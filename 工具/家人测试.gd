extends "res://工具/住宅测试.gd"
## 家里人的一天：作息排得对不对，屋里用得着的地方走不走得到，出门下楼、坐电梯、回家走不走得通。
## Godot --headless --fixed-fps 60 --script res://工具/家人测试.gd -- 作息
## 后面写 作息、板楼、高层、平房、别墅、屋里，只测一类；不写全测。先设 DREAM_TEST=1，APPDATA 指向空目录。
const Plan := preload("res://脚本/家人作息.gd")
const Family := preload("res://脚本/家人.gd")

func run() -> void:
	var want := Array(OS.get_cmdline_user_args())
	if want.is_empty(): want = ["作息", "屋里", "板楼", "高层", "平房", "别墅"]
	if "作息" in want: plans()
	if want == ["作息"]: return done()
	change_scene_to_file("res://场景/主场景.tscn")
	for i in 30: await physics_frame
	ui = current_scene.get_node("界面")
	life = ui.life_story
	world = ui.travel
	p = ui.player
	world.day_night.date = 20622   # 周五
	world.day_night.hour = 11.0
	await world.go(true, world.city.get_node("进城的地方"))
	if "屋里" in want: await rooms()
	for kind in Place.KINDS:
		if kind in want: await commute(kind)
	unload_current_scene()
	await frames(5)
	done()

func done() -> void:
	print("家人测试完成，失败 %d 项" % fails)
	quit(1 if fails else 0)

## 几百户人家、各个年纪、一整个星期
func plans() -> void:
	var tidy := true
	var alone := 0
	var cooked := 0
	var asleep := 0
	var nights := 0
	var kinds := {}
	for seed_value in 300:
		for a: float in [0.4, 2.0, 4.5, 8.0, 14.0, 30.0]:
			var st := Story.born(seed_value, 20000)
			st.born = 20622 - int(a * 365.25)
			for date in range(20622, 20629):
				var here := Plan.members(st, date)
				var list := {}
				for who in here:
					var q := Plan.plan(st, who, date)
					list[who] = q
					for i in q.size():
						if i and q[i][0] < q[i - 1][0] or q[i][0] < 0: tidy = false
						kinds[q[i][1]] = true
					if q[0][0] != 0.0: tidy = false
					nights += 1
					if Plan.act_at(q, 2.5) in ["睡觉", "上班"]: asleep += 1
				if here.is_empty(): continue
				if a < 10:
					for half in 48:
						var hour := half / 2.0
						if a >= 3 and Story.school_day(date) and hour >= 7.9 and hour < 15.5: continue
						if here.all(func(who): return Plan.act_at(list[who], hour) in Plan.OUT):
							alone += 1
							if alone < 6: print("  没人看着：", seed_value, " ", a, "岁 ", date, " ", hour, " ", here.map(func(who): return Plan.act_at(list[who], hour)))
				var supper := false
				for m in 100:
					if here.any(func(who): return Plan.act_at(list[who], 16.5 + m * .05) == "做饭"): supper = true
				if a < 10 and not supper: cooked += 1
	check(tidy, "每个人每天的安排从零点起、按钟点先后排好")
	check(alone == 0, "十岁以前在家时身边总有个大人（空档 %d）" % alone)
	check(asleep == nights, "半夜两点半不是在睡觉就是在上夜班（%d/%d）" % [asleep, nights])
	check(cooked == 0, "孩子小的时候晚饭天天有人做（漏了 %d 天）" % cooked)
	check(["做饭","吃饭","洗碗","扫地","看电视","睡觉","上班","买菜","洗漱","浇花","看书","打电话","陪你","叫你起床","应酬"].all(func(k): return kinds.has(k)), "各样的事都有人做")
	var st := Story.born(5, 20000)
	check(Plan.plan(st, 1, 20622) == Plan.plan(st, 1, 20622), "同一天算出来的安排不变")

func pick(kind: String, more := func(_st): return true) -> Dictionary:
	for i in 20000:
		var st := born(i)
		if st.home.kind == kind and Story.at_home(st, 0) and Story.at_home(st, 1) and more.call(st): return st
	return {}

func person(who: int) -> Object:
	for q in life.household.people:
		if q.who == who: return q
	return null

## 每种房子、各种开间：每样事都有地方做，走得到，站的地方不在家具里
func rooms() -> void:
	for kind in Place.KINDS:
		var seen := {}
		for i in 1500:
			if seen.size() >= (2 if kind != "板楼" else 3): break
			var st := born(i)
			if st.home.kind != kind or seen.has(st.home.bays): continue
			seen[st.home.bays] = true
			st.born = world.day_night.date - int(14 * 365.25)
			await move_in(st)
			var home = world.birth_home
			var lost := []
			for key in home.spots:
				if key == "电视": continue
				var to: Vector3 = home.spots[key].at
				var look: Vector3 = home.spots[key].look
				if home.route(Vector3(0, 0, home.plan.d - .8), to).is_empty() or (to - look).slide(Vector3.UP).length() > 1.5 and not home.spots[key].has("seat"): lost.append("%s %s→%s" % [key, to, look])
			check(lost.is_empty() and home.spots.size() >= 14, "%s %d 开间，屋里 %d 处都走得到 %s" % [kind, st.home.bays, home.spots.size(), lost])
			# 真的走一遍，跟墙和家具的碰撞对一对
			var body := CapsuleShape3D.new()
			body.radius = .12
			body.height = 1.1
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = body
			query.collision_mask = 1
			query.exclude = [p.get_rid()]
			var hits := {}
			await frames(3)
			for key in home.spots:
				var at := Vector3(0, 0, home.plan.d - .8)
				for q in home.route(at, home.spots[key].at):
					for n in ceili(at.distance_to(q) / .1) + 1:
						query.transform = Transform3D(Basis.IDENTITY, home.to_global(at.move_toward(q, n * .1) + Vector3.UP * .95))
						for hit in p.get_world_3d().direct_space_state.intersect_shape(query, 2): hits[str(hit.collider.name) + " 去" + key] = true
					at = q
			check(hits.is_empty(), "%s %d 开间，走动不穿墙、不穿家具 %s" % [kind, st.home.bays, hits.keys()])

## 上班出门、下楼、走远，再回家。你跟在后头
## 你坐到家那层，楼下一直有人按：门得先开，让你下得去，再去接他
func contested(home) -> void:
	var lift: Lift = home.block.lift
	var top: int = home.plan.home.floor - 1
	for i in 60 * 60:   # 等家里人用完
		if not lift.moving and lift.want < 0 and lift._door == 0.0: break
		await physics_frame
	if lift.stop == top: lift.call_to(0)
	for i in 60 * 40:
		if lift.stop != top and not lift.moving and lift.want < 0: break
		await physics_frame
	lift.call_to(top)
	var opened := 0
	var gone := false
	for i in 60 * 60:
		await physics_frame
		if lift.stop == top and not lift.moving and lift._door >= 1.0: opened += 1
		if lift.moving or lift.stop == top: lift.call_to(0)
		if opened and lift.stop == 0 and not lift.moving:
			gone = true
			break
	check(opened >= 60, "高层　楼下有人抢着按，到站照样先开门 %.1f 秒" % (opened / 60.0))
	check(gone, "高层　开过门再下去接人")

func commute(kind: String) -> void:
	var st := pick(kind, func(q): return q.home.floor <= 6 and q.home.floor > (1 if kind in ["板楼","高层"] else 0) and Plan.shift(q, 0, world.day_night.date).x > 6.5 and Plan.shift(q, 0, world.day_night.date).y < 23)
	st.born = world.day_night.date - int(14 * 365.25)
	var t := Plan.shift(st, 0, world.day_night.date)
	world.day_night.hour = t.x - .04
	await move_in(st)
	var home = world.birth_home
	var dad = person(0)
	check(not dad.out and dad.actor.visible, "%s　%s 出门前在家（%s）" % [kind, st.fjob, dad.act])
	var before: Vector3 = dad.at
	var jump := 0.0
	var lowest := INF
	var used := {}
	var went := false
	for i in 60 * 150:
		await physics_frame
		await process_frame
		if dad.actor.visible:
			jump = maxf(jump, dad.at.distance_to(before))
			lowest = minf(lowest, dad.at.y)
		before = dad.at
		if not dad.steps.is_empty(): used[dad.steps[0][0]] = true
		if dad.act == "上班" and dad.steps.is_empty():
			went = true
			break
	check(went and dad.out and not dad.actor.visible, "%s　爸爸自己走出去上班了" % kind)
	check(jump < .4, "%s　一路走着，没有凭空挪地方（一帧最多 %.2f 米）" % [kind, jump])
	check(absf(home.to_global(Vector3(0, lowest, 0)).y - home.block.gate.global_position.y) < .35, "%s　走到楼外的地面" % kind)
	check(used.has("门") and (kind != "高层" or used.has("梯")), "%s　开门%s" % [kind, "、坐电梯" if kind == "高层" else ""])
	# 爸爸走到街上时，妈妈可能刚开门。保留关门断言，给后一位走完门洞和等人的时间。
	for tick in 300:
		if not home.get_node("家门").is_open or person(1).opened != "家门": break
		await physics_frame
	check(not home.get_node("家门").is_open, "%s　随手把家门带上了" % kind)
	if kind == "高层": await contested(home)
	# 快下班了
	world.day_night.hour = t.y - .03
	await frames(5)
	check(dad.out, "%s　到点以前还没回来" % kind)
	var back := false
	for i in 60 * 150:
		await physics_frame
		await process_frame
		if not dad.out: jump = maxf(jump, 0)
		if dad.act != "上班" and dad.steps.is_empty():
			back = true
			break
	check(back and life.household.at_home_names().has("爸爸") and home.contains(dad.actor.global_position + Vector3.UP * .2), "%s　下班走回家，接着%s" % [kind, dad.act])
	# 夜里两口子都躺在床上
	world.day_night.hour = 2.0
	await frames(5)
	for who in [0, 1]:
		var one = person(who)
		if one.out: continue
		check(one.act == "睡觉" and one.actor.global_basis.y.y < .2, "%s　半夜%s躺着睡觉" % [kind, Family.NAMES[who]])
	life._talk(1 if not person(1).out else 0)
	check(ui != null, "%s　半夜叫醒说话不出错" % kind)
	# 学校回来有人招呼、做动作时先站起来
	world.day_night.hour = 19.0
	await frames(5)
	for who in [0, 1]:
		if person(who).out: continue
		life.home_scenes.gesture("欢呼", who)
		await frames(20)
		check(person(who).actor.global_basis.y.y > .9 and life.home_scenes._gesture != "", "%s　%s站起来欢呼" % [kind, Family.NAMES[who]])
		break
	await frames(200)
