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

## 爸妈各过各的，白天多半在上班：等到晚上，找个在家的
func parent_home() -> int:
	for hour: float in [20.5, 21.3, 7.0]:
		ui.day_night.hour = hour
		await frames(5)
		for i in 2:
			if life.family[i].visible: return i
	return 0

func check(value: bool, label: String) -> void:
	print(("通过  " if value else "失败  ") + label)
	if not value:
		push_error(label)
		fails += 1

# 课堂按画面帧更新。电脑忙时好几个物理帧才有一个画面帧，所以两样都要等够
func frames(n: int) -> void:
	var drawn := Engine.get_process_frames()+mini(n,4)
	for i in n: await physics_frame
	while Engine.get_process_frames()<drawn: await process_frame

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

## 等滑梯滑到底
func idle(kg: Node3D) -> void:
	for i in 900:
		if not kg.busy: break
		await physics_frame
	check(not kg.busy and not p.locked, "滑到底就能自己走")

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
	junior_logic()

## 初中的规则：分科老师、班主任、座位、班干部、作业、早恋、叛逆、期末和中考
func junior_logic() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var s := Story.born(21, 20000)
	Story.new_class(s, rng, true)
	var courses := []
	for t in s.teachers: courses.append(t.k)
	check(s.teachers.size() == 9 and "物理" in courses and "道德与法治" in courses, "初中分科，九门课九位老师")
	check(Story.head_teacher(s).k in ["语文","数学","英语"], "班主任是语数英老师")
	var d0 := 20000 + int(13.4 * 365.25)
	check(Story.course_of(s, "理科", d0, 0) in ["物理","生物"], "初二的理科是物理、生物")
	check(Story.skill_of(s, "化学") == "理科" and Story.skill_of(s, "历史") == "文科", "分科记在理科、文科学业上")
	# 作业：留了不写，第二天交不上被点名，老师好感降
	var day := 20000 + int(12.5 * 365.25)
	while not Story.school_day(day): day += 1
	Story.assign_hw(s, "数学", day)
	Story.assign_hw(s, "英语", day)
	check(s.hw.size() == 2, "老师留了两科作业")
	var math := Story.teacher_of(s, "数学")
	var f0: int = math.f
	var missed := Story.hand_in(s, day + 1)
	check(missed.size() == 2 and s.hw.is_empty() and math.f < f0, "没写完的作业第二天被点名")
	for i in 9: Story.assign_hw(s, "课%d" % i, day + 2)
	check(s.hw.size() == Story.HOMEWORK[0], "初一一天最多 %d 科作业" % Story.HOMEWORK[0])
	# 期末和中考的日子
	var y: int = Time.get_date_dict_from_unix_time(day * 86400).year
	var finals := -1
	for d in range(day, day + 400):
		if Story.exam_kind(s, d) == "期末":
			finals = d
			break
	check(finals > 0 and Story.school_day(finals), "一年里有期末考试日")
	var r := Story.grade_exam(s, finals, "期末", {"语文":95,"数学":98,"英语":96,"理科":97,"文科":99})
	check(r.total == 485 and r.rank <= 3, "期末高分排在前头")
	var out := Story.after_exam(s, r, finals, rng)
	check(Story.seat_row(s) == 1 and out[0][1], "考得好，调到第二排；期末是要停下来的大事")
	var low := Story.grade_exam(s, finals, "期末", {"语文":-1,"数学":20,"英语":-2,"理科":30,"文科":10})
	check(low.total == 60 and low.rank == low.n, "缺考、作弊记零分，排倒数")
	var z := Story.born(5, 20000)
	z.born = 20000
	var zk := -1
	for d in range(20000 + int(14.4 * 365.25), 20000 + int(15.6 * 365.25)):
		if Story.exam_kind(z, d) == "中考":
			zk = d
			break
	check(zk > 0 and Time.get_date_dict_from_unix_time(zk * 86400).month == 6, "十五岁那年六月底中考")
	var zr := Story.grade_exam(z, zk, "中考", {"语文":120,"数学":130,"英语":110,"理科":100,"文科":90})
	Story.after_exam(z, zr, zk, rng)
	check(z.pending == "中考" and z.score == 550 and not z.zk_seen, "中考考完等出分")
	check(Story.score_day(zk) > zk, "七月十日出分")
	# 班干部、早恋、叛逆
	s.skills["社交"] = 90.0
	s.skills["运动"] = 90.0
	Story.head_teacher(s).f = 70
	var posts := {}
	for i in 30:
		s.post = ""
		Story.elect(s, rng, day)
		posts[s.post] = true
	check(posts.has("班长") and posts.size() >= 2, "人缘好、体育好能当班干部")
	s.post = "班长"
	var w := Story.punish(s, day)
	check(s.post == "" and Story.seat_row(s) == 0 and w.contains("撤"), "叫家长撤了班干部，调到第一排")
	var m: Dictionary = s.mates[0]
	for x in s.mates:
		if x.s != s.sex: m = x
	m.f = 100
	s.crush = {"n":m.n, "st":"暗恋", "d":day}
	check(Story.confess(s, day, 0.6) and Story.dating(s) and s.first_love == m.n, "表白成了，记作初恋")
	var caught := Story.caught_dating(s, day, rng)
	check(caught.contains("叫了家长") and s.rebel >= 8, "早恋被发现，叫了家长")
	var calm := Story.born(30, 20000)
	var strict := Story.born(30, 20000)
	strict.family = "体制内"
	for d in range(20000 + 12 * 365, 20000 + 15 * 365):
		Story._rebel_drift(calm, Story.age(calm, d))
		Story._rebel_drift(strict, Story.age(strict, d))
	check(strict.rebel > calm.rebel and calm.rebel > 15, "十二三岁起逆反，家里管得严更厉害")
	check(Story.valid(s) and Story.valid(z), "初中的新档案字段合法")
	var bad := s.duplicate(true)
	bad.crush = {"n":"某人", "st":"结婚"}
	check(not Story.valid(bad), "早恋状态乱写的存档不认")

## 初中的演出：起立、分科老师、巡视、班主任在后门、传纸条、留作业、期末考场、回家写作业、查中考成绩、爸妈数落
func junior_scenes(room: Node3D) -> void:
	var s: Dictionary = life.s
	var day: DayNight = ui.day_night
	s.born = day.date - int(13.4 * 365.25)  # 初二：理科分出物理
	Story.new_class(s, RandomNumberGenerator.new(), true)
	s.seat = 7
	life._restored()
	await frames(5)
	check(room.my_seat == 7 and room.chart != null and room.chart.text.contains(s.name), "按班主任排的座位坐，后墙贴着座位表")
	room.mates.clear()
	day.hour = 8.9
	var end := Time.get_ticks_msec()+10000  # 同学按画面帧一点点做出来，数真实时间，不数物理帧
	while room.mates.is_empty() and Time.get_ticks_msec()<end: await process_frame
	room.sit()
	day.hour = 8.93
	# 打铃在 _process 里。机器忙时几个物理帧会挤在同一个画面帧里，只数物理帧，教室可能还没轮到打铃
	for i in 10:
		if room.period == 1: break
		await process_frame
	check(room.period == 1 and room._rise_t > 0, "上课铃响，全班起立")
	var standing := 0
	for m in room.mates:
		if m[0].position.y > -0.05: standing += 1
	check(standing == room.mates.size(), "同学们都站起来了")
	await shot("起立")
	await frames(120)
	check(room._rise_t <= 0 and room.teacher_info.has("k"), "坐下上课，分科老师来了")
	room.start_patrol()
	await frames(90)
	check(room._teacher_state == "巡视" and room._teacher_pos.x > -room.half + 1.6, "老师下讲台巡视")
	await shot("巡视")
	room.teacher_info = {"n":"代课老师", "t":1, "f":50}
	room._head_peek(30.0)
	check(room.head_watching() and room.head.visible, "班主任在后门窗外往里看")
	_turn_to(room, room.head.global_position + Vector3(0, 1.4, 0))  # 坐着扭头往后门看
	await frames(3)
	await shot("班主任后门")
	room._look = Vector2.ZERO
	room._head_leave()
	# 传纸条给喜欢的人
	var love: Array = []
	for m in room.mates:
		if m[1].s != s.sex: love = m
	love[1].f = 100
	s.crush = {"n":love[1].n, "st":"暗恋", "d":day.date}
	room._teacher_state = "板书"
	room._route.clear()
	room._teacher_t = 99.0
	room._note()
	await frames(25)
	_turn_to(room, room.note.global_position)
	await frames(2)
	check(room.note.visible, "纸条在空中飞")
	await shot("传纸条")
	room._look = Vector2.ZERO
	await frames(60)
	check(Story.dating(s), "纸条传到了，在一起了")
	room._teacher_t = 0.0
	# 下课：老师留作业，讲台上摞起作业本
	s.hw = []
	room.key(KEY_SPACE)
	await frames(10)
	check(not s.hw.is_empty() and s.hw_day == day.date, "下课前老师留了作业")
	check(room.stacks[0].visible, "讲台上摞起作业本")
	room.key(KEY_E)
	await frames(5)
	# 期末考场
	var d := day.date + 1
	while Story.exam_kind(s, d) != "期末": d += 1
	day.date = d
	s.last = d - 1
	day.hour = 7.6
	life._restored()
	await frames(5)
	check(room.exam == "期末", "今天期末考试")
	var at: Vector3 = room.seats[room.my_seat]
	p.global_position = room.room.to_global(Vector3(at.x + 0.6, 0.3, at.z + 0.95))
	day.hour = 7.95
	await frames(10)
	room.sit()
	for k in Story.SUBJECTS.size():
		day.hour = Story.PERIODS[k] + 0.02
		await frames(5)
		if k == 0:
			check(room._board.text.begins_with("期末考试") and room.papers[room.my_seat].visible, "黑板写着期末考试，桌上摆着卷子")
			await shot("期末考场")
		for q in room.EXAM_Q["期末"]:
			await frames(2)
			if not room.question.is_empty(): room.key(KEY_1 + room.question.answer)
		room.key(KEY_SPACE)
		await frames(5)
	check(s.result.get("day", -1) == d and s.result.total > 0, "五科考完当场判卷")
	check(room._board.text.begins_with("期末成绩") and room.head.visible, "班主任进来念名次")
	await look_at(room.room.to_global(Vector3(-room.half + 0.2, 1.7, room.mid)))
	await shot("期末成绩")
	room.stand_up()
	p.life.data.needs = [100.0, 90.0, 90.0, 95.0, 90.0, 80.0]  # 考了一整天，补足精力，免得回家路上睡着
	day.date += 1
	day.hour = 7.0
	await frames(10)
	check(s.term > 0 and s.result.kind == "期末", "期末成绩记下了")
	# 拿成绩单给爸妈看
	for i in 1500:  # 考了一整天累倒了，先等爬起来
		if not p.locked: break
		await physics_frame
	await life.go_home()
	for i in 300:
		if life.at_home() and not p.locked: break
		await physics_frame
	await frames(10)
	check(life.at_home() and life.home_scenes.visible, "回到家，床尾摆着书桌")
	var who := await parent_home()
	life._talk(who)
	check(s.result.seen and life.home_scenes._gesture != "", "把成绩单递给爸妈，爸妈有反应")
	await frames(200)
	# 自己坐到书桌前写作业，一题一题落笔
	s.hw = ["数学","物理"]
	s.hw_day = day.date
	day.hour = 18.0
	life.home_scenes.refresh()
	check(life.home_scenes.books[1].visible and life.home_scenes.desk_spot.collision_layer == 2, "桌上摞着两本作业，能坐下写")
	await look_at(life.home_scenes.to_global(Vector3(0, 0.75, 0)))
	await shot("书桌")
	life.home_scenes.laptop_spot.use()
	var pc = ui.computer
	check(p.locked and pc.camera.current and pc.desk == life.home_scenes, "开机，镜头对准笔记本")
	pc.boot = 0
	pc._click("便签")
	var letter := _key(KEY_E)
	letter.unicode = 101
	ui._input(letter)
	check(s.get("pc_note","") == "e" and p.locked, "便签打字不会触发起身")
	pc._click("桌面")
	pc._click("计算器")
	for c in "12*3=": pc._click(c)
	check(pc.result.to_float() == 36, "电脑计算器")
	pc._click("桌面")
	pc._click("点灯")
	var old_lights: int = pc.lights
	pc._click("0")
	check(pc.lights == (old_lights ^ 19), "点角灯只翻转相邻三盏")
	ui._input(_key(KEY_ESCAPE))
	check(not p.locked and p.cam.current and ui.computer == null, "起身回到书桌")
	life.home_scenes.laptop_spot.use()
	check(ui.computer.data.pc_note == "e", "重开电脑保留便签")
	ui.computer._click("关机")
	life.home_scenes._sit_homework()
	check(life.home_scenes.busy == "作业" and p.locked and not life.home_scenes.question.is_empty(), "坐到书桌前，本子上是一道题")
	var hour0: float = day.hour
	for k in 2:
		life.handle(_key(KEY_1 + life.home_scenes.question.answer))
		await frames(20)
		if k == 0: await shot("写作业")
		for i in 300:
			if life.home_scenes._write_t < 0 or life.home_scenes.busy == "": break
			await physics_frame
	check(s.hw.is_empty() and not p.locked and day.hour > hour0 + 0.5, "两科作业写完，时间也过去了")
	# 叛逆：爸妈数落
	await frames(200)
	s.rebel = 50.0
	s.injury = ""
	who = await parent_home()
	life._talk(who)
	check(life.home_scenes._gesture == "数落" and s.rebel < 50, "叛逆期，说两句爸妈就数落起来")
	await frames(200)
	# 中考出分：快进到七月十日，自己走到书桌前用电脑查
	var zk := day.date
	var zr := Story.grade_exam(s, zk, "中考", {"语文":120,"数学":130,"英语":118,"理科":125,"文科":110})
	Story.after_exam(s, zr, zk, RandomNumberGenerator.new())
	life.open()
	check("查分" in life.actions, "面板里能等到出分那天")
	life.run("查分")
	await frames(30)
	check(day.date >= Story.score_day(zk) and life.home_scenes.score_ready() and life.home_scenes.laptop_spot.collision_layer == 2, "七月十日，书桌上的电脑能查分")
	life.home_scenes._sit_score()
	for i in 7: life.handle(_key(KEY_SPACE))
	await frames(5)
	await shot("查分")
	check(s.zk_seen and life.home_scenes.screen.text.contains("603"), "一科一科查到总分 603")
	life.handle(_key(KEY_E))
	check(not p.locked and life.home_scenes.busy == "", "查完起身，自己走开")
	who = await parent_home()
	life._talk(who)
	check(s.result.told and life.home_scenes._gesture == "欢呼", "告诉爸妈考了 603，爸妈举起手来")
	await frames(200)
	s.result = {}
	s.erase("crush")
	s.rebel = 0.0

## 坐在座位上扭头看某处
func _turn_to(room: Node3D, target: Vector3) -> void:
	var to := target - p.eye()
	room._look.x = clampf(wrapf(atan2(-to.x, -to.z) - room._yaw, -PI, PI), -1.95, 1.95)
	room._look.y = clampf(atan2(to.y, Vector2(to.x, to.z).length()) + 0.06, -0.6, 0.5)
	room._camera()

func _key(code: int) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	return e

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
	var trip = life.household.nurse.trip
	check(life.active(), "开始一生")
	check(p.global_position.distance_to(life.hospital.birth.global_position) < .4 and trip.stage == "产房" and trip._list.all(func(q): return q.actor.visible), "出生时躺在附属医院产房，家里人守着")
	await shot("产房")
	# 抱着出院、坐车回家在 婴儿出门测试.gd 里细测；这里从面板直接回家
	while ui.travel._busy: await physics_frame
	life.go_home()
	for i in 400:
		if life.at_home() and not p.locked: break
		await physics_frame
	await frames(30)
	check(ui.travel.in_city and life.at_home() and trip.stage == "","面板里能直接回家")
	await frames(330)
	check(not life.opened and not paused,"出院后自由探索，不自动播放")
	check(p.baby != null and p.lying and p._cam_y < .3 and life.household.nurse.in_crib(),"刚出生躺在摇篮里，用婴儿模型")
	life.handle(_key(KEY_O))
	check(not ui.transport.visible,"婴儿不能自己出行")
	# 抱、喂、哄都在 婴儿测试.gd 里细测；这里往后快到七个半月，看爬
	life.s.born -= 228
	life._apply_age()
	p.global_position = life.landing().global_position
	var old_view: bool = p.third_person
	p.third_person = true
	p._follow(.5)
	check(p.baby.visible and not p._avatar.visible and p.baby.torso.rotation.x < -1,"第三人称能看到宝宝趴着爬")
	await shot("爬行")
	p.third_person = old_view
	p._follow(.5)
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
	await shot("婴儿")
	# 小时候的头几回在屋里自己做（婴儿第一次测试.gd），这里只看面板和跳过日子时怎么补
	var original: Dictionary = life.s.duplicate(true)
	check(Story.carers({"kin_alive":[true,true], "away":[true,true]}).has("奶奶"), "留守宝宝由爷爷奶奶带")
	life.open()
	check("童年" not in life.actions and "睡觉" not in life.actions, "面板里没有小时候的按钮")
	life.close()
	life.s.born = ui.day_night.date - 450
	life.First.fill(life.s, ui.day_night.date, life.rng)
	check(life.s.first_word == life.s.first_steps and life.s.has("zhua") and life.s.has("comfort") and Story.valid(life.s), "日子跳过去，头几回按家里情形补上")
	var count: int = life.s.memories.size()
	life.First.fill(life.s, ui.day_night.date, life.rng)
	check(life.s.memories.size() == count, "补过的不重复记")
	check(Saves.save_game(current_scene, ui.dream, ui.travel) and Saves.read_file(Saves.PATH).life.story.first_word == life.s.first_word, "头几回随存档保留")
	life.s.born -= 730
	life._apply_age()
	check(p.baby == null, "三岁切换回儿童角色")
	p.life.data.story = original
	life._restored()
	# 过日子
	var age0: float = life.years()
	life.open()
	await process_frame
	check(life.opened and paused, "Tab 面板打开")
	await shot("人生面板")
	life.run("时间模式")
	var target_day: int = life._preview.day
	life.run("时间快进")
	for i in 400:
		if not life._busy: break
		await physics_frame
	check(life.years() > age0 and (life.day.date == target_day or not life.report.is_empty()), "过日子长大，生病时提前停下")
	check(not life.opened and not paused, "过日子直接回到世界")
	life.open();life.run("时间模式");life.run("上次快进")
	check(not life._last_fast.is_empty(), "保留过日子报告")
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
	var rise: Node3D = life.kinder.home
	var plain: Color = p._avatar.coat
	var bedside = rise.get_parent()
	check(rise.covers.all(func(c): return absf(c.position.x - bedside.bed.position.x) + .225 <= bedside.bed_half and c.position.y - .045 - bedside.bed.position.y < .12), "外套平放在床上，没悬在床外")
	for i in 2:
		rise.clothes[i].use()
		check(p._avatar.coat == Color(rise.PALETTE[i+2]) and not rise.covers[i].visible and rise.covers[1-i].visible, "起床穿上" + ["绿","蓝"][i] + "色外套")
	life._apply_age()
	check(p._avatar.coat == Color(rise.PALETTE[3]), "日子往前过，外套还穿着")
	await go_school()
	var kg: Node3D = life.kinder
	check(kg.enabled, "幼儿园挂出来了")
	check(p.global_position.distance_to(ui.travel.city.get_node("星河幼儿园/园门口").global_position) < 3, "家长送到园门口")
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
	# 滑梯：自己走上梯子，在顶上坐下滑下去
	p.global_position = kg.to_global(Vector3(29.6, 0.3, 9))
	await frames(5)
	kg._slide()
	check(not p.locked, "在地上按滑梯只提示先爬上去")
	p.look_to(PI / 2 + kg.global_rotation.y, 0)
	p.touch_keys[KEY_W] = 1.0
	for i in 240:
		if kg.to_local(p.global_position).y > 1.2: break
		await physics_frame
	p.touch_keys.erase(KEY_W)
	check(kg.to_local(p.global_position).y > 1.2, "自己顺着梯子爬到了滑梯顶上")
	await look_at(kg.to_global(Vector3(18, 0.3, 9)))
	await shot("幼儿园滑梯顶上")
	kg._slide()
	check(kg.busy, "坐上滑道往下滑")
	await idle(kg)
	check(p.global_position.distance_to(kg.to_global(kg.SLIDE_END)) < 0.5, "从滑梯上滑下来")
	# 沙坑：按一下挖一下，沙堡慢慢堆高
	var clean: float = p.life.data.needs[4]
	kg.kids[4][0].position = Vector3(15, 0.06, 9)
	kg.kids[4][2] = kg.kids[4][0].position
	p.global_position = kg.to_global(Vector3(16.5, 0.3, 12.0))
	await frames(3)
	for i in 3: kg._play_sand()
	check(p.life.data.needs[4] < clean, "玩沙子弄脏了手")
	check(kg._castles.size() == 1 and kg._castles[0].scale.x > 0.99, "挖了三下，沙坑里堆起一座沙堡")
	check(not p.locked and kg.kids.any(func(k): return kg._acts.has(k[0])), "挖沙不锁人，旁边的小朋友过来一起挖")
	await frames(120)
	await look_at(kg._castles[0].global_position)
	await shot("幼儿园沙坑")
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
	p.global_position = kg.to_global(Vector3(1.2, 0.3, 0))
	await frames(3)
	kg._cry()
	check(s.memories.any(func(m): return "哭着找" in m[1]), "在园门口哭着找妈妈")
	check(kg._acts.has(kg.teacher) and not p.locked, "老师跑过来蹲下哄你，你想走随时能走")
	await frames(60)
	await look_at(kg.teacher.global_position + Vector3.UP * 0.6)
	await shot("幼儿园哭着找妈妈")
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
	check(kg.room.rest.resting and not p.locked, "躺好仍可起身")
	for i in 360: kg.room.rest.tick(.1)
	check(day.hour >= 14.5, "睡完午觉到了下午")
	day.hour = 16.55
	await frames(165)
	check(kg.inside() and kg.guardian.visible,"家长来接，在园内等交接")
	p.global_position = kg.to_global(Vector3(1.55,.2,-.48))
	kg.hand.use()
	await frames(5)
	check(kg.home.companion.visible and not p.locked and not kg.holding,"能和家长步行回家")
	kg.home.talk()
	kg.home.ride()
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
	p.global_position = kg.to_global(kg.STAGE + Vector3(0, 0.25, 0))
	p.look_to(PI + kg.global_rotation.y, 0)
	await frames(5)
	kg._perform()
	check(kg._perf >= 0 and not p.locked, "站到台前开始表演，不锁人")
	await frames(90)
	await shot("幼儿园六一上台")
	for i in 300:
		if kg._perf < 0: break
		await physics_frame
	check(s.memories.any(func(m): return "六一儿童节在幼儿园" in m[1] and "跑下" not in m[1]), "演完记进人生记事")
	check(Time.get_ticks_msec() * 0.001 < kg._clap_until, "演完台下鼓掌")
	day.hour = 11.05
	await frames(10)
	check(kg.activity == "午饭" and not kg.parents[0].visible, "演完吃午饭，家长走了")
	day.hour = 16.55
	await frames(165)
	check(kg.inside() and kg.guardian.visible,"家长来接，在园内等交接")
	p.global_position = kg.to_global(Vector3(1.55,.2,-.48))
	kg.hand.use()
	await frames(5)
	check(kg.home.companion.visible and not p.locked and not kg.holding,"能和家长步行回家")
	kg.home.talk()
	kg.home.ride()
	for i in 400:
		if life.at_home() and not p.locked: break
		await physics_frame
	# 7 岁上小学二年级
	await frames(100)
	day.date += 1
	while not Story.school_day(day.date) or not life.schoolday.monday(): day.date += 1
	s.born = day.date - int(7.3 * 365.25)
	s.last = day.date - 1
	day.hour = 6.5
	life._restored()
	await frames(12)
	check(life.stage() == "小学", "7 岁上小学")
	check(p._avatar.coat == plain, "上小学换回自己的外套")
	var routine = life.schoolday
	var daily: Dictionary = routine.today()
	check("铃响" in daily.done, "在家听见上学闹钟")
	p.life.data.needs[1] = 30.0
	var sites=routine.sites
	for action in ["闹钟","穿衣","洗漱","整理书包","饭菜"]:
		sites.nodes[action].get_node("互动").use()
	check(p.life.data.needs[1]>60 and Story.valid(s), "吃完早饭，档案有效")
	await life.go_school()
	await frames(10)
	var flow = ui.travel.get_node("街上")
	daily.edge=routine.crossing(flow,routine.gate_pos(flow))
	var edge: int = daily.edge
	check(edge>=0,"附近有斑马线")
	if edge>=0:
		var stripes: Dictionary = flow.cross.crosswalk(edge)
		var center: Vector2 = stripes.center
		var across: Vector2 = stripes.across
		across *= signf(across.dot(routine.gate_pos(flow)-center))
		var local:Vector2=center-across*(stripes.half+1.6)-flow.streets.base
		p.global_position=ui.travel.city.to_global(Vector3(local.x,.35,local.y))
		await frames(8)
		check(flow.streets.lights.has(edge),"步行到有倒计时信号的斑马线")
		var light: Dictionary = flow.streets.lights[edge]
		var start: Vector3 = p.global_position
		flow.cross.set_green(light.j,light.arm.group)
		routine.check_walk(daily)
		check(routine.hint.contains("红灯"), "机动车放行时提示行人等灯")
		flow.cross.set_green(light.j,1-light.arm.group)
		for car in flow.cars+flow.riders: car.hide()
		var passing = flow.cars[0]
		passing.position = Vector3(center.x,0,center.y)
		passing.show()
		routine.check_walk(daily)
		check(routine.hint.contains("红灯"), "变灯后仍有车占道，继续等候")
		passing.hide()
		routine.check_walk(daily)
		check(routine.hint.contains("绿灯"), "机动车停稳后允许过街")
		p.global_position += Vector3(across.x,0,across.y)*(stripes.half+1.6)
		routine.check_walk(daily)
		p.global_position += p.global_position-start
		routine.check_walk(daily)
		check(daily.edge == -1 and daily.note.contains("安全过街"), "走完斑马线")
	await life.go_school()
	await frames(10)
	var small: Node3D = life.classroom
	check(small.small and small.enabled, "小学教室挂出来了")
	check(small.class_title() == "二年级（1）班" and small._sign and small._sign.text == "二年级（1）班", "二年级（1）班的门牌")
	check(small._board != null and small.half > 4.5, "找到了星河小学教学楼二层的教室")
	var roof := ""
	for label: Label3D in ui.travel.city.get_node("星河小学").find_children("*","Label3D",false,false):
		if label.position.y > 19: roof += label.text
	check(roof == "星河小学", "教学楼顶挂星河小学")
	var at: Vector3 = small.seats[small.my_seat]
	p.global_position = small.room.to_global(Vector3(at.x + 0.6, 0.3, at.z + 0.95))
	await frames(5)
	check(small.inside(), "走进了教室")
	day.hour = 7.4
	var end := Time.get_ticks_msec()+10000  # 同学按画面帧一点点做出来，数真实时间，不数物理帧
	while small.mates.is_empty() and Time.get_ticks_msec()<end: await process_frame
	check(small.mates.size() == 49, "49 个同学坐在小学教室里")
	small.sit()
	small.key(KEY_7)
	small.key(KEY_1+small.question.answer)
	check("背课文" in daily.done, "早读完成背诵")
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
	var first_count: int = s.class_today
	for i in range(1,7):
		small.key(KEY_SPACE)
		await frames(4)
		check(small.period == i, "按课表进入第 %d 节" % (i+1))
		small.key(KEY_SPACE)
		await frames(4)
		if i in [1,3,4]:
			check(routine.recess()=={1:"课间操",3:"午休",4:"户外"}[i],"大课间或午休")
	check(s.class_today==first_count+6,"上午四节下午三节出勤")
	small.key(KEY_E)
	check(not life.opened and not p.locked,"自由放学")
	await life.go_home()
	await frames(8)
	check(life.at_home() and Story.valid(s),"回家后存档正常")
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
	check(life._next_event().day > life.day.date, "上学时可预览下一件大事")
	life.open()
	life.run("上学")
	for i in 400:
		if not p.locked and not life.opened: break
		await physics_frame
	await frames(30)
	var room: Node3D = life.classroom
	check(room.enabled, "教室挂出来了")
	day.hour = 7.95
	var limit := Time.get_ticks_msec()+10000  # 同学按画面帧一点点做出来，数真实时间，不数物理帧
	while room.mates.is_empty() and Time.get_ticks_msec()<limit: await process_frame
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
	await junior_scenes(room)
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
	await frames(90)
	check(p.global_position.distance_to(life.hospital.birth.global_position) < .4,"重新投胎也从产房开始")
	check(life.s.alive and life.stage() == "婴儿", "重新投胎")
	check(not life.s.home.is_empty() and ui.travel.birth_home.info.home == life.s.home, "家落在城里已有的楼里")  # 细测在 住宅测试.gd
	unload_current_scene()
	await frames(5)
	print("人生测试完成，失败 %d 项" % fails)
	quit(1 if fails else 0)
