extends SceneTree
## 人生模式：投胎、长大、过日子、上课、分流、存档、一生回顾。
## 用法（APPDATA 指向 .godot/test/roaming，不碰真存档）：
## $env:APPDATA="$PWD\.godot\test\roaming"; Godot --headless --fixed-fps 60 --script res://工具/人生测试.gd
## 去掉 --headless 会在 .godot/人生截图/ 存几张图。
const Story := preload("res://脚本/人生档案.gd")
const Saves := preload("res://脚本/存档.gd")
var fails := 0
var ui
var life
var p: Player
var shots := DisplayServer.get_name() != "headless"

func _initialize() -> void:
	OS.set_environment("DREAM_TEST", "1")
	run.call_deferred()

func check(value: bool, label: String) -> void:
	print(("通过  " if value else "失败  ") + label)
	if not value:
		push_error(label)
		fails += 1

func frames(n: int) -> void:
	for i in n: await physics_frame

func shot(title: String) -> void:
	if not shots: return
	await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://.godot/人生截图")
	root.get_texture().get_image().save_png("res://.godot/人生截图/%s.png" % title)

func go_school() -> void:
	life.open()
	life.run("上学")
	for i in 400:
		if not p.locked and not life.opened: break
		await physics_frame
	await frames(30)

## 等幼儿园里玩家自己的演出（滑滑梯、挖沙、哭、上台）演完
func idle(kg: Node3D) -> void:
	for i in 900:
		if not kg.busy: break
		await physics_frame
	check(not kg.busy and not p.locked, "演完把操作还给玩家")

func look_at(target: Vector3) -> void:
	var to := target - p.eye()
	p.look_to(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
	await frames(5)

func logic() -> void:
	var s := Story.born(7, 20800)
	check(Story.valid(s), "出生档案合法")
	check(Story.stage(s, 20800) == "婴儿", "刚出生是婴儿")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var d := 20800
	var stages := {}
	while s.alive and d < 20800 + 365 * 100:
		d += 1
		Story.live_day(s, d, rng, false)
		stages[Story.stage(s, d)] = true
		if s.pending != "":
			var ch := Story.choices(s, d)
			check(not ch.is_empty(), "%s 有路可选" % s.pending)
			for c in ch:
				if c[2] and not c[1].ends_with("复读"):
					Story.choose(s, c[1], d, rng)
					break
	for st in ["婴儿","幼儿","幼儿园","小学","初中"]:
		check(stages.has(st), "经历了" + st)
	check(not s.alive, "一生会走完")
	check(Story.valid(s), "走完一生的档案仍合法")
	check(s.memories.size() >= 5, "留下了人生记事")
	# 坏习惯会攒出隐患
	var a := Story.born(9, 20800)
	var b := Story.born(9, 20800)
	b.plan["饮食"] = 2
	b.plan["作息"] = 2
	for i in 365 * 30:
		Story.live_day(a, 20800 + i, rng, false)
		Story.live_day(b, 20800 + i, rng, false)
		a.alive = true
		b.alive = true
		a.pending = ""
		b.pending = ""
	check(b.risks[0] + b.risks[1] > a.risks[0] + a.risks[1] + 20, "重口熬夜攒下更多隐患")

func run() -> void:
	if not OS.get_user_data_dir().replace("\\", "/").contains("/.godot/test/"):
		print("请把 APPDATA 指向 .godot/test/roaming 再跑，免得碰到真存档")
		quit(2)
		return
	logic()
	Saves.fresh_life = true
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	ui = current_scene.get_node("界面")
	p = ui.player
	life = ui.life_story
	await frames(30)
	for i in 400:
		if life.active() and not p.locked: break
		await physics_frame
	await frames(60)
	check(life.active(), "开始一生")
	check(ui.travel.in_city and life.at_home(), "出生后在城里的家")
	check(p._cam_y < 0.5 and not p.can_fly and not ui.travel.quick, "婴儿只能爬，不能飞也不能瞬移")
	check(life.stage() == "婴儿", "婴儿阶段")
	# 人生里速度、需求、车损、时间和天气的设置锁成默认值
	var st = ui.settings
	check(st.life_lock and ui.day_night.locked_time and ui.day_night.running, "人生里锁住影响平衡的设置")
	var hunger0 = st.v.hunger
	st.change("hunger", 200)
	check(st.v.hunger == hunger0 and st.eff.hunger == 100 and p.life.preferences.hunger == 100, "人生里改不了饱腹消耗")
	st.change("running", false)
	check(ui.day_night.running, "人生里停不了时间")
	st.change("fov", 80)
	check(is_equal_approx(p.walk_speed, 0.55), "改别的操控项不会冲掉婴儿的爬速")
	st.change("fov", st._defaults.fov)
	st.set_life_lock(false)
	st.change("walk", 3.5)
	check(is_equal_approx(p.walk_speed, 3.5), "自由探索照旧能调步速")
	st.change("walk", st._defaults.walk)
	life._restored()
	check(st.life_lock and is_equal_approx(p.walk_speed, 0.55), "回到人生又锁住")
	life._curtain = 0.0
	await shot("婴儿")
	# 过日子
	var age0: float = life.years()
	life.open()
	await process_frame
	check(life.opened and paused, "Tab 面板打开")
	await shot("人生面板")
	life.run("过日子")
	for i in 400:
		if not life._busy: break
		await physics_frame
	check(life.years() > age0 + 0.1, "过日子长大了")
	check(life.opened and life.page == "报告", "过日子带回报告")
	await shot("过日子报告")
	life.close()
	await frames(10)
	var mom: Node3D = life.family[1]
	var to := mom.global_position + Vector3.UP * 0.9 - p.eye()
	p.look_to(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
	await frames(5)
	check(mom.visible == Story.at_home(life.s, 1), "妈妈在家才看得见（%s）" % Story.family_of(life.s))
	await shot("爸妈")
	# 存档读档
	check(Saves.save_game(current_scene, ui.dream, ui.travel), "存档")
	var saved := Saves.read_file(Saves.PATH)
	check(saved.get("life", {}).has("story"), "存档里有人生")
	var s: Dictionary = life.s
	var day: DayNight = ui.day_night
	# 4 岁上幼儿园
	while not Story.school_day(day.date): day.date += 1
	s.born = day.date - int(4.3 * 365.25)
	s.last = day.date - 1
	day.hour = 7.6
	life._restored()
	await frames(5)
	check(life.stage() == "幼儿园", "4 岁上幼儿园")
	await go_school()
	var kg: Node3D = life.kinder
	check(kg.enabled, "幼儿园挂出来了")
	check(p.global_position.distance_to(ui.travel.city.get_node("祥泰幼儿园/园门口").global_position) < 3, "家长送到园门口")
	var garden_sign := false
	for label: Label3D in kg.get_parent().find_children("*", "Label3D", false, false):
		if label.text == "星 河 幼 儿 园": garden_sign = true
	check(garden_sign, "园门挂星河幼儿园的牌子")
	p.global_position = kg.to_global(Vector3(kg.room_x, 0.3, -2.0))
	day.hour = 8.0
	await frames(10)
	check(kg.kids.size() == 9 and kg.activity == "早饭", "九个小朋友坐着吃早饭")
	await look_at(kg.to_global(Vector3(kg.room_x, 0.6, -8)))
	await shot("幼儿园早饭")
	p.life.data.needs[1] = 20.0
	kg._eat()
	check(p.life.data.needs[1] > 60, "在幼儿园吃了早饭")
	day.hour = 9.1
	await frames(60)
	check(kg.activity == "户外", "去操场玩")
	p.global_position = kg.to_global(Vector3(18, 0.3, 2.0))
	await look_at(kg.to_global(Vector3(18, 0.6, 9)))
	await shot("幼儿园户外")
	kg._end_grab()
	var social: float = s.skills["社交"]
	kg._play(0)
	check(s.skills["社交"] > social, "和小朋友玩，社交涨了")
	kg._slide()
	check(kg.busy and p.locked, "爬上滑梯时锁住操作")
	for i in 200:
		if kg.to_local(p.global_position).y > 1.2: break
		await physics_frame
	check(kg.to_local(p.global_position).y > 1.2, "爬到了滑梯顶上")
	await look_at(kg.to_global(Vector3(18, 0.3, 9)))
	await shot("幼儿园滑梯顶上")
	await idle(kg)
	check(p.global_position.distance_to(kg.to_global(kg.SLIDE_END)) < 0.5, "从滑梯上滑下来")
	var clean: float = p.life.data.needs[4]
	kg.kids[4][0].position = Vector3(15, 0.06, 9)
	kg.kids[4][2] = kg.kids[4][0].position
	p.global_position = kg.to_global(Vector3(16.5, 0.3, 12.0))
	await frames(3)
	kg._play_sand()
	check(p.life.data.needs[4] < clean, "玩沙子弄脏了手")
	await frames(90)
	check(kg._castles.size() == 1, "沙坑里堆起一座沙堡")
	await shot("幼儿园沙坑")
	await idle(kg)
	kg.kids[2][1].f = 68
	kg.kids[2][1].erase("好")
	kg._play(2)
	check(s.memories.any(func(m): return "第一个好朋友" in m[1] or "好朋友" in m[1]), "结识了第一批朋友，记进人生记事")
	kg.start_grab(1)
	check(kg.kids[1][4].label.begins_with("把") and kg.teacher_spot.label.begins_with("告诉"), "小朋友抢了玩具：能抢回来，也能告诉老师")
	check(kg._acts.has(kg.kids[1][0]), "抢玩具的小朋友跑过来抢了就跑")
	await frames(60)
	await shot("幼儿园抢玩具")
	var f: int = kg.kids[1][1].f
	kg._teacher_talk()
	check(kg._grab == -1 and kg.kids[1][1].f > f, "老师让他还了玩具，还说了对不起")
	kg.start_grab(3)
	f = kg.kids[3][1].f
	kg._play(3)
	check(kg._grab == -1 and kg.kids[3][1].f < f, "自己抢回来，关系变差了")
	await idle(kg)
	p.global_position = kg.to_global(Vector3(1.2, 0.3, 0))
	await frames(3)
	kg._cry()
	check(s.memories.any(func(m): return "哭着找" in m[1]), "在园门口哭着找妈妈")
	check(kg._acts.has(kg.teacher), "老师跑过来蹲下哄你")
	await idle(kg)
	p.global_position = kg.to_global(Vector3(-3, 0.3, 0))
	await frames(5)
	check(kg.inside(), "溜出园门被老师领回来")
	day.hour = 12.1
	await frames(10)
	check(kg.activity == "午睡", "午睡时间")
	p.global_position = kg.to_global(Vector3(kg.room_x + 0.9, 0.3, -8.0))
	await look_at(kg.to_global(Vector3(kg.room_x, 0.3, -12.5)))
	await shot("幼儿园午睡")
	kg._nap()
	check(day.hour >= 14.5, "睡完午觉到了下午")
	day.hour = 16.55
	for i in 400:
		if life.at_home() and not p.locked: break
		await physics_frame
	check(life.at_home(), "四点半家长接回了家")
	# 生病请假
	day.date += 1
	while not Story.school_day(day.date): day.date += 1
	s.last = day.date - 1
	s.injury = "发烧"
	s.heal = 3.0
	day.hour = 7.6
	life.open()
	check(life.actions.has("请假") and not life.actions.has("上学"), "发烧了，菜单里是请假不是上学")
	life.run("请假")
	check(life.at_home() and kg.leave_day == day.date, "请了假在家歇着")
	check(s.memories.any(func(m): return "请了假" in m[1]), "请假记进人生记事")
	s.injury = ""
	s.heal = 0.0
	# 六一表演
	while not Story.children_day(day.date): day.date += 1
	var june := Time.get_date_dict_from_unix_time(day.date * 86400)
	check((june.month == 6 and june.day == 1) or (june.month == 5 and june.weekday == 5), "六一赶上周末就提前到周五")
	s.born = day.date - int(4.6 * 365.25)
	s.last = day.date - 1
	day.hour = 8.9
	life._restored()
	p.global_position = kg.to_global(Vector3(16, 0.3, 3.0))
	await frames(10)
	day.hour = 9.2
	await frames(10)
	check(kg.activity == "六一" and kg.parents.size() == 7 and kg.parents[0].visible, "六一上午操场上演节目，家长来看")
	await look_at(kg.to_global(Vector3(17, 0.8, 7)))
	await shot("幼儿园六一")
	kg._perform()
	check(s.memories.any(func(m): return "六一儿童节在幼儿园" in m[1]), "上台表演记进人生记事")
	await frames(150)
	await shot("幼儿园六一上台")
	await idle(kg)
	check(kg.to_local(p.global_position).distance_to(Vector3(16.4, 0.06, 6.6)) < 0.3, "走到台前表演")
	check(Time.get_ticks_msec() * 0.001 < kg._clap_until, "演完台下鼓掌")
	day.hour = 11.05
	await frames(10)
	check(kg.activity == "午饭" and not kg.parents[0].visible, "演完吃午饭，家长走了")
	day.hour = 16.55
	for i in 400:
		if life.at_home() and not p.locked: break
		await physics_frame
	# 7 岁上小学二年级
	day.date += 1
	while not Story.school_day(day.date): day.date += 1
	s.born = day.date - int(7.3 * 365.25)
	s.last = day.date - 1
	day.hour = 7.6
	life._restored()
	await frames(5)
	check(life.stage() == "小学", "7 岁上小学")
	await go_school()
	var small: Node3D = life.classroom
	check(small.small and small.enabled, "小学教室挂出来了")
	check(small.class_title() == "二年级（1）班" and small._sign and small._sign.text == "二年级（1）班", "二年级（1）班的门牌")
	check(small._board != null and small.half > 4.5, "找到了光华小学教学楼二层的教室")
	var big: Label3D = ui.travel.city.get_node("新城区光华小学/人生校名")
	check(big.visible and big.text == "星 河 小 学", "教学楼顶挂星河小学")
	var at: Vector3 = small.seats[small.my_seat]
	p.global_position = small.room.to_global(Vector3(at.x + 0.6, 0.3, at.z + 0.95))
	await frames(5)
	check(small.inside(), "走进了教室")
	day.hour = 7.95
	for i in 60:
		if not small.mates.is_empty(): break
		await physics_frame
	check(small.mates.size() == 17, "17 个同学坐在小学教室里")
	small.sit()
	day.hour = 8.02
	await frames(10)
	check(small.period == 0 and small.teacher != null, "小学第一节课，老师来了")
	await frames(60)
	await shot("小学上课")
	small.key(KEY_5)
	check(small.mode != "玩手机", "小学生没有手机")
	small._ask()
	if small.question.me:
		small.key(KEY_1 + small.question.answer)
	small.key(KEY_SPACE)
	await frames(5)
	check(s.class_today >= 1, "小学上完一节记出勤")
	small.key(KEY_E)
	await frames(5)
	check(not small.seated, "离开小学座位")
	# 长到 12 岁，去上初中
	day.hour = 23.9
	await frames(5)
	day.date += 1
	while not Story.school_day(day.date): day.date += 1
	s.born = day.date - int(12.3 * 365.25)
	s.last = day.date - 1
	day.hour = 7.6
	life._restored()
	await frames(5)
	check(life.stage() == "初中", "12 岁上初中")
	check(not s.mates.is_empty(), "有一班同学")
	check(life._gap() == 45, "上学的年纪每隔一阵亲历一天")
	life.open()
	life.run("上学")
	for i in 400:
		if not p.locked and not life.opened: break
		await physics_frame
	await frames(30)
	var room: Node3D = life.classroom
	check(room.enabled, "教室挂出来了")
	day.hour = 7.95
	for i in 60:
		if not room.mates.is_empty(): break
		await physics_frame
	check(room.mates.size() == 17, "17 个同学坐在教室里")
	room.sit()
	await frames(5)
	check(room.seated and p.locked, "坐到座位上")
	day.hour = 8.02
	await frames(10)
	check(room.period == 0 and room.teacher != null, "第一节课，老师来了")
	var sub: String = room.subject_of(0)
	var before: float = s.skills[sub]
	await frames(240)
	check(s.skills[sub] > before, "听讲涨了%s" % sub)
	await shot("上课")
	room.key(KEY_4)
	check(room.mode == "睡觉", "趴下睡觉")
	room.key(KEY_2)
	check(room.mode == "听讲" and room.hand_t > 0, "举手")
	room._ask()
	if room.question.me:
		room.key(KEY_1 + room.question.answer)
		check(room.question.is_empty(), "回答了老师的问题")
	room.key(KEY_SPACE)
	await frames(5)
	check(s.class_today >= 1, "上完一节记出勤")
	room.key(KEY_E)
	await frames(5)
	check(not room.seated and not p.locked, "起身离开座位")
	# 中考分流
	s.pending = "中考"
	s.score = 600
	life.open()
	life.run("路口")
	check(life.actions.has("选高中"), "中考 600 分可以上普高")
	life.run("选高中")
	check(s.track == "高中" and s.edu == "初中", "进了高中")
	life.close()
	await frames(5)
	check(not room.enabled, "上了高中，初中教室收起来")
	# 一生走完
	Story._die(s, day.date, "测试")
	life._after([], true)
	await frames(3)
	check(life.page == "回顾" and life.opened, "一生回顾")
	await shot("一生回顾")
	life.run("投胎")
	for i in 400:
		if life.active() and life.s.alive and not p.locked: break
		await physics_frame
	check(life.s.alive and life.stage() == "婴儿", "重新投胎")
	print("人生测试完成，失败 %d 项" % fails)
	quit(1 if fails else 0)
