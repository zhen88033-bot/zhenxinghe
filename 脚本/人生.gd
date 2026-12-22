extends Control
## 人生模式：投胎、长大、过日子、做决定、一生回顾。Tab 打开人生面板。
## 数据放在 生存.gd 的 data.story 里，随 F5 存档。规则在 人生档案.gd。
const Home := preload("res://脚本/人生住宅.gd")
const Story := preload("res://脚本/人生档案.gd")
const Place := preload("res://脚本/落户.gd")
const Survival := preload("res://脚本/生存.gd")
const Actor := preload("res://脚本/旅人.gd")
const Spot := preload("res://脚本/人生互动.gd")
const Classroom := preload("res://脚本/人生课堂.gd")
const Kindergarten := preload("res://脚本/人生幼儿园.gd")
## 小学、幼儿园在场景里的节点名（人生模式里挂星河小学、星河幼儿园的牌子）
const PRIMARY := "新城区光华小学"
const GARDEN := "祥泰幼儿园"
const FONT := preload("res://资源/字体.tres")
const Saves := preload("res://脚本/存档.gd")
const Look := preload("res://脚本/界面样式.gd")
const WEEK := "日一二三四五六"
const WEALTH := ["紧巴巴","普通","宽裕"]


var hud: CanvasLayer
var world: Travel
var player: Player
var day: DayNight
var rng := RandomNumberGenerator.new()
var buttons: Array[Button] = []
var actions := []
var page := ""
var report: Array[String] = []
var opened := false
var classrooms: Array[Node3D] = []  # 初中、小学
var hospital := preload("res://脚本/附属医院.gd").new()
var kinder: Node3D
var home_scenes := preload("res://脚本/人生家中.gd").new()  # 写作业、查分、爸妈数落
## 正在用的那间教室；都没开就给初中那间
var classroom: Node3D:
	get:
		for c in classrooms:
			if c.enabled: return c
		return classrooms[0]
var family: Array = []  # [爸爸, 妈妈] 的 Actor
var _base := {}
var _origin := Vector2.ZERO
var _sign_t := 0.0
var _busy := false
var schoolday := preload("res://脚本/人生小学.gd").new()
var childhood := preload("res://脚本/人生童年.gd").new()
var _bold := Look.bold()
var _top := 440.0  # 按钮从面板里多高的地方开始，跟着这一页最多几行字走
var _height := 800.0

var s: Dictionary:
	get: return player.life.data.get("story", {})

func active() -> bool:
	return player.life.data.has("story")

func now() -> float:
	return day.date + day.hour / 24.0

func years() -> float:
	return Story.age(s, now())

func stage() -> String:
	return Story.stage(s, now())

func setup(ui: CanvasLayer) -> void:
	hud = ui
	world = ui.travel
	player = ui.player
	day = ui.day_night
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	childhood.life = self
	schoolday.life = self
	hud.add_child(schoolday.showpiece)
	add_child(childhood)
	_base = {"cam":player._cam_y}  # 步速、起跳以设置为准：人生里是默认值，自由探索用玩家自己的
	rng.randomize()
	theme = Look.THEME
	for i in 16:
		var b := Look.enamel(Button.new())
		b.focus_mode = Control.FOCUS_NONE
		b.size = Vector2(352, 50)
		b.clip_text = true
		add_child(b)
		buttons.append(b)
		b.pressed.connect(press.bind(i))
	resized.connect(_layout)
	_layout()
	for primary in [false, true]:
		var room := Classroom.new()
		world.city.get_node(PRIMARY if primary else "呼和浩特市第十九中学").add_child(room)
		room.setup(self, primary)
		classrooms.append(room)
	kinder = Kindergarten.new()
	world.city.get_node(GARDEN).add_child(kinder)
	kinder.setup(self)
	home_scenes.setup(self)
	world.city.add_child(hospital)
	hospital.setup(self)
	player.life.restored.connect(_restored)
	if Saves.fresh_life:
		Saves.fresh_life = false
		_begin.call_deferred()
	else:
		_restored.call_deferred()

# ---------------------------------------------------------------- 投胎

func _begin() -> void:
	for i in 30: await get_tree().physics_frame
	start_life(randi())

## 新的一生：随机家庭，在附属医院出生，被抱回城里的家
func start_life(seed: int) -> void:
	var data: Dictionary = Survival.INITIAL.duplicate(true)
	data.story = Story.born(seed, day.date)
	data.story.last = day.date - 1
	data.cash = 0
	data.food = 0
	data.water = 0
	player.life.data = data
	report.clear()
	page = ""
	if opened: close()
	day.hour = rng.randf_range(0.5, 23.5)
	_restored()
	hospital.parents.show()
	var caption := "%s　%s　附属医院产房　·　%s出生了" % [Story.date_text(day.date),day.clock().split(" ")[-1],s.name]
	await world.go(true,world.birth_home.entry,"家人把你抱回了%s" % world.birth_home.plan.address,hospital.birth,caption)
	hospital.parents.hide()
	hud.say("%s　·　%s　靠近家人按 E 看城市，V 看自己爬行，Tab 查看人生" % [s.name,Story.family_words(s)],8)

func _go_home(words: String) -> void:
	hospital.parents.hide()
	await world.go(true,world.birth_home.entry,words)
	home_scenes.refresh()

func _residence(on: bool) -> void:
	# 落在哪栋楼哪一户只抽一次，记进档案；从前的老存档在这里补抽
	var moved: bool = on and s.get("home", {}).is_empty()
	if moved: s.home = Place.pick(world.city, s)
	var info := Home.describe(s, world.city) if on else {}
	var old := world.birth_home
	if old and old.info == info: return
	if old:
		if home_scenes.get_parent() == old: old.remove_child(home_scenes)
		family.clear()
		old.close()
		world.city.remove_child(old)
		old.queue_free()
		world.birth_home = null
		hud.atlas.places.erase("出生的家")
		if hud.atlas.destination == "出生的家": hud.atlas.clear()
	if not on: return
	var room := Home.new()
	room.build(info, world.city)
	world.city.add_child(room)
	world.birth_home = room
	var door := world.city.to_local(room.outside.global_position)
	hud.atlas.places["出生的家"] = hud.atlas._city + Vector2(door.x,door.z)
	# 老存档里人站在从前那间小屋里，那屋子已经没有了，挪到新家
	var here := world.city.to_local(player.global_position)
	if moved and world.in_city and Place.OLD.any(func(q): return q.distance_to(Vector2(here.x, here.z)) < 9): _home_after_move.call_deferred()

func _home_after_move() -> void:
	if world.birth_home and not player.locked: player.global_position = world.birth_home.entry.global_position

## 读档、投胎、过完日子后，按年龄重新摆好身体、家人和学校
func _restored() -> void:
	var on := active()
	_residence(on)
	hospital.parents.visible = on and years()<1.2 and world.in_city and player.global_position.distance_to(hospital.birth.global_position)<6
	if hud.settings.life_lock != on: hud.settings.set_life_lock(on)
	player.can_fly = not on
	world.quick = not on
	if not on:
		player.can_drive = true
		_reset_body()
		for f in family: f.hide()
		_refresh_rooms()
		return
	if s.memories.is_empty(): return
	_apply_age()
	_place_family()
	_rename_school()
	_refresh_rooms()
	if not s.alive: _show_review.call_deferred()

func _refresh_rooms() -> void:
	for c in classrooms: c.refresh()
	kinder.refresh()
	home_scenes.refresh()

func _reset_body() -> void:
	player.set_baby(0,false)
	player._cam_y = _base.cam
	player.walk_speed = hud.settings.eff.walk
	player.run_speed = hud.settings.eff.run
	player.jump_speed = hud.settings.eff.jump
	player._avatar.scale = Vector3.ONE

## 身高、视线、步速随年龄变；婴儿只能爬，老人走得慢，伤病跑不动
func _apply_age() -> void:
	var a := years()
	var h := Story.height(s, now())
	var k := h / 1.7
	player._cam_y = _base.cam * k
	var base: Dictionary = hud.settings.eff  # 人生里锁成默认值
	player.walk_speed = base.walk * clampf(0.45 + 0.6 * k, 0.5, 1.0)
	player.run_speed = base.run * clampf(k, 0.5, 1.0)
	player.jump_speed = base.jump * clampf(k, 0.4, 1.0)
	if a < 1.2 and not s.has("first_steps"):  # 爬
		player._cam_y = 0.32
		player.walk_speed = 0.55
		player.run_speed = 0.8
		player.jump_speed = 0.0
	elif a > 70:
		player.walk_speed *= 0.75
		player.run_speed = player.walk_speed * 1.15
		player.jump_speed *= 0.5
	if s.injury in ["骨折","重伤"] or s.injury in Story.FATAL:
		player.walk_speed *= 0.6
		player.run_speed = player.walk_speed
		player.jump_speed = 0.0
	player._avatar.scale = Vector3.ONE * k
	player.set_baby(h if a < 3 else 0.0, a < 1.2 and not s.has("first_steps"))
	player.can_drive = a >= 18 and s.alive
	if not player.locked: player.cam.position.y = player._cam_y

# ---------------------------------------------------------------- 家人

func _make_person(coat: Color, hair: Color, girl: bool, pants := Color("39404f")) -> Actor:
	var p := Actor.new()
	p.coat = coat
	p.hair = hair
	p.long_hair = girl
	p.pants = pants
	p.gear = false
	return p

func _place_family() -> void:
	var room := world.birth_home
	var elders := not Story.at_home(s,0) and not Story.at_home(s,1) and years()<3
	if family.is_empty():
		var looks := [[Color("4b5a6e"), Color("2b2326"), false], [Color("b0565a"), Color("3a2722"), true]]
		for i in (4 if elders else 2):
			var look: Array = looks[i%2]
			var p := _make_person(look[0], Color("aaa09a") if i>=2 else look[1], look[2])
			room.add_child(p)
			p.position = [Vector3(-.68,.02,1.7), Vector3(.68,.02,1.9)][i%2]
			p.pose(PI * (1.09 if i%2 == 0 else .91), 0, 0, false, false)
			Spot.make(p, Vector3.ZERO, Vector3(0.6, 1.8, 0.6), "", _talk.bind(i))
			family.append(p)
	for i in family.size():
		var alive: bool = active() and s.alive and (elders if i>=2 else Story.at_home(s,i))
		family[i].visible = alive
		var spot: StaticBody3D = family[i].get_child(-1)
		spot.label = "和%s说话" % ["爸爸","妈妈","爷爷","奶奶"][i]
		if years()<3: spot.label += " · "+childhood.next_scene()
		spot.collision_layer = 2 if alive else 0
		family[i].scale = Vector3.ONE * (1.0 if years() < 50 else 0.97)

## 和爸妈说话：按年龄、成绩、身体说不同的话
func _talk(i: int) -> void:
	var who: String = ["爸爸","妈妈","爷爷","奶奶"][i]
	var a := years()
	var st := stage()
	var line := ""
	if a < 3:
		childhood.begin(who)
		return
	# 拿成绩给爸妈看：期末成绩单、刚查到的中考分
	var result: Dictionary = s.get("result", {})
	if result.get("kind", "") == "期末" and not result.get("seen", true) and day.date - int(result.day) <= 20:
		result.seen = true
		var good: bool = result.rank <= 3
		var bad: bool = result.rank > result.n * 0.7 and not result.words.contains("吃饱")
		home_scenes.gesture("欢呼" if good else ("数落" if bad else "拍肩"), i)
		hud.say("你把成绩单递给%s：总分 %d，全班第 %d 名。%s" % [who, result.total, result.rank, result.words], 5)
		return
	if result.get("kind", "") == "中考" and s.get("zk_seen", false) and not result.get("told", false):
		result.told = true
		home_scenes.gesture("欢呼" if result.total >= 480 else ("拍肩" if i == 1 else "叹气"), i)
		hud.say("「中考 %d 分。」%s" % [result.total, result.words], 5)
		return
	# 叛逆期：说不了两句就数落起来，顶嘴顶急了摔门
	var r: float = s.get("rebel", 0.0)
	if a >= 12 and a < 18 and r >= 40 and s.injury == "" and s.pending == "":
		var c: Dictionary = s.get("crush", {})
		var nag := "%s：头发留这么长像什么样子？" % who
		if not s.get("hw", []).is_empty(): nag = "%s：一回来就抱着手机，作业写完了吗？" % who
		elif Story.dating(s): nag = "%s：听说你跟%s走得挺近？现在是想这个的时候吗？" % [who, c.n]
		elif s.term > 0 and s.term < 65: nag = "%s：这次又考成这样，你自己说怎么办？" % who
		var slam := r >= 60 and rng.randf() < 0.5
		home_scenes.gesture("摔门" if slam else "数落", i)
		if slam:
			s.rebel = minf(100, r + 1.5)
			player.life.change(5, -6)
			hud.say("%s　你：「要你管！」扭头冲回卧室，砰地摔上了门" % nag, 5)
		else:
			s.rebel = maxf(0, r - 3)
			player.life.change(5, 1)
			hud.say("%s　你嘟囔了一句「知道了」，心里其实软了一点" % nag, 5)
		return
	if s.injury != "": line = "%s：好好歇着，%s快点好起来" % [who, s.injury]
	elif s.pending != "": line = "%s：这条路你自己想清楚，我们都支持你" % who
	elif Story.studying(st):
		if s.absent >= 3 and i == 0: line = "爸爸：老师又打电话来了，你是不是又逃课了？"
		elif s.term >= 85: line = "%s：这次又考得不错，周末带你去中山路吃烤串" % who
		elif s.term > 0 and s.term < 60: line = "%s：成绩再这样下去可不行，作业写完了吗？" % who
		else: line = "%s：在学校跟同学处得怎么样？" % who
	elif st == "工作": line = "%s：上班累不累？有空常回家吃饭" % who
	elif st == "待业": line = "%s：总闲着也不是办法，出去找点事做吧" % who
	else: line = "%s：天冷了，多穿点" % who
	player.life.change(5, 3)
	hud.say(line, 4)

# ---------------------------------------------------------------- 校名

## 人生模式里，几所学校挂上虚构的校名；建筑沿用
func _rename_school() -> void:
	var school: Node3D = world.city.get_node("呼和浩特市第十九中学")
	for label: Label3D in school.find_children("*", "Label3D", true, false):
		if not label.has_meta("原文"): label.set_meta("原文", label.text)
		var old: String = label.get_meta("原文")
		var text := old
		if active():
			if old == "呼 市 第 十 九 中 学": text = "星 河 中 学"
			elif old == "19": text = ""
			elif old.length() == 1 and "呼和浩特市第十九中学".contains(old) and label.position.y > 20: text = ""
			elif old.begins_with("初一（"): text = old
		label.text = text
	_big_sign(school, active())
	var high: Node3D = world.city.get_node("内蒙古师范大学附属中学")
	for label: Label3D in high.find_children("*", "Label3D", true, false):
		if not label.has_meta("原文"): label.set_meta("原文", label.text)
		var old: String = label.get_meta("原文")
		label.text = old if not active() else (old.replace("内蒙古师范大学附属中学", "星河高级中学").replace("内 蒙 古 师 范 大 学 附 属 中 学", "星 河 高 级 中 学"))

	# 小学：教学楼顶上一字一块的红字换成一块「星河小学」，校门横匾也换
	var primary: Node3D = world.city.get_node(PRIMARY)
	for label: Label3D in primary.find_children("*", "Label3D", false, false):
		if not label.has_meta("原文"): label.set_meta("原文", label.text)
		var old: String = label.get_meta("原文")
		var text := old
		if active():
			if old == "呼和浩特市新城区光华小学": text = "星河小学"
			elif old.length() == 1 and PRIMARY.contains(old) and label.position.y > 19: text = ""
		label.text = text
	_big_sign(primary, active(), "星 河 小 学", Vector3(-4.5, 20.35, -12.21), 2.2, Color("bb263b"), 0)
	var garden: Node3D = world.city.get_node(GARDEN)
	for label: Label3D in garden.find_children("*", "Label3D", false, false):
		if not label.has_meta("原文"): label.set_meta("原文", label.text)
		var old: String = label.get_meta("原文")
		label.text = old.replace("祥 泰", "星 河") if active() else old

func _big_sign(school: Node3D, on: bool, words := "星 河 中 学", at := Vector3(0, 21.65, -59.1), size_m := 2.08, ink := Color("ffc571"), outline := 5) -> void:
	var sign := school.get_node_or_null("人生校名") as Label3D
	if sign == null:
		sign = Label3D.new()
		sign.name = "人生校名"
		sign.font_size = 96
		sign.pixel_size = size_m / 96
		sign.modulate = ink
		sign.outline_size = outline
		sign.outline_modulate = Color("664725")
		sign.visibility_range_end = 220
		school.add_child(sign)
		sign.position = at
	sign.text = words
	sign.visible = on

# ---------------------------------------------------------------- 每天

func _process(dt: float) -> void:
	if not active() or get_tree().paused or not s.alive or world.dream.state != Dream.AWAKE: return
	# 过了零点就结算前一天。最近这一天算亲手过的
	var today := day.date
	if s.last < today - 1:
		var events := []
		while s.last < today - 1:
			s.last += 1
			events.append_array(_settle(s.last, s.last == today - 1))
			if not s.alive: break
		_after(events, false)
	schoolday.tick(dt)
	_sign_t -= dt
	if _sign_t <= 0:
		_sign_t = 50.0
		var signs := Story.symptoms(s)
		if not signs.is_empty() and rng.randf() < 0.3: hud.say("最近%s" % signs[rng.randi_range(0, signs.size()-1)], 4)

## 结算一天，再算上零花钱、工资和家里给的饭
func _settle(d: int, lived: bool) -> Array:
	var st := Story.stage(s, d)
	var previous: String = s.injury
	var out := Story.live_day(s, d, rng, lived)
	var life: Dictionary = player.life.data
	if previous != s.injury: life.erase("visit")
	var a := Story.age(s, d)
	if st in ["工作","退休"]: life.cash += int(s.income * 0.3)
	elif Time.get_date_dict_from_unix_time(d * 86400).weekday == 0 and a >= 6:
		life.cash += [5, 15, 30][s.wealth] + int(a)
	if a < 18 and s.alive:  # 家里管饭
		life.food = maxi(life.food, 1)
		life.water = maxi(life.water, 2)
	var texts := []
	for e in out: texts.append(e)
	return texts

func _after(events: Array, quiet: bool) -> void:
	_apply_age()
	_place_family()
	if not s.alive:
		_show_review()
		return
	var important := ""
	for e in events:
		if e[1]: important = e[0]
	if not quiet:
		if important: hud.say(important, 6)
		elif not events.is_empty(): hud.say(events[-1][0], 4)
	_refresh_rooms()

## 中考出分：快进到七月十日，回家在电脑上查
func check_score() -> void:
	close()
	var r: Dictionary = s.get("result", {})
	var out_day := Story.score_day(int(r.get("day", day.date)))
	var events := []
	if day.date < out_day:
		s.last = maxi(s.last, day.date - 1)
		while s.last < out_day - 1:
			s.last += 1
			events.append_array(_settle(s.last, false))
			if not s.alive: break
		day.date = out_day
		day.preview = -1
		day.hour = 10.0
	if s.alive and not at_home(): await _go_home("%s　·　中考出分了，卧室书桌上的电脑能查分" % Story.date_text(day.date))
	_after(events, true)

# ---------------------------------------------------------------- 过日子

## 下一个亲历日隔多少天
func _gap() -> int:
	var a := years()
	if a < 1: return 75
	if a < 6: return 120
	if Story.studying(stage()): return 45
	if a < 60: return 60
	return 90

func pass_days() -> void:
	if _busy or s.pending != "" or not s.alive: return
	_busy = true
	report.clear()
	var start := day.date
	var stop := start + _gap()
	var d := start
	s.last = start - 1
	var events := []
	while d < stop:
		# 期末、中考那天一定要亲历，快进停在考试那天早上
		if d > start and Story.exam_room(Story.stage(s, d)) and Story.exam_kind(s, d) != "": break
		var lived := d == start
		var out := _settle(d, lived)
		s.last = d
		d += 1
		for e in out:
			events.append(e)
			report.append("%s　%s" % [Story.date_text(d - 1).substr(5), e[0]])
		if not s.alive: break
		if s.injury != "" and out.any(func(e): return e[1]): break
		if d > start + 1 and out.any(func(e): return e[1]): break
	day.date = d
	day.preview = -1
	day.hour = 6.5 if stage() == "小学" and Story.school_day(d) else 7.0
	var life: Dictionary = player.life.data
	var hp := 100.0 if s.injury == "" else (55.0 if s.heal > 20 else 80.0)
	life.needs = [hp, 82.0, 80.0, 90.0, 85.0, clampf(75.0 - s.risks[5] * 0.3, 20, 90)]
	if report.is_empty(): report.append("日子平平淡淡地过去了")
	close()
	if s.alive:
		await _go_home("%s　·　%s" % [Story.date_text(day.date), Story.grade(s, now()) if Story.grade(s, now()) else stage()])
	_busy = false
	_after(events, true)
	if s.alive:
		page = "报告"
		open()

# ---------------------------------------------------------------- 出门

func at_home() -> bool:
	return world.in_city and world.birth_home != null and world.birth_home.contains(player.global_position)

func go_school() -> void:
	var st := stage()
	var gate: Node3D
	match st:
		"幼儿园": gate = world.city.get_node(GARDEN + "/园门口")
		"小学": gate = world.city.get_node(PRIMARY + "/校门口")
		"初中","初三复读": gate = world.city.get_node("呼和浩特市第十九中学/校门口")
		"高中","高三复读": gate = world.city.get_node("内蒙古师范大学附属中学/校门口")
		"大学","研究生": gate = world.city.get_node("内蒙古大学南校区/北门")
	var parent := "妈妈" if Story.at_home(s, 1) else ("爸爸" if Story.at_home(s, 0) else "奶奶")
	var ride := "爸爸开车送你到了" if years() < 12 or s.wealth == 2 else ("坐公交到了" if years() < 18 else "骑车到了")
	if st == "幼儿园": ride = "%s牵着你走到了" % parent
	elif st == "小学": ride = schoolday.carer() + ("骑电动车送你到了" if s.wealth == 0 else "开车送你到了")
	close()
	day.advance_time(0.12 if st == "小学" else 0.5)
	if gate == null:
		# 还没盖出来的学校：在学校过完这一天
		day.hour = 16.5
		s.class_today = 6
		await _go_home("%s放学回家了" % Story.school_of(st))
		hud.say("在%s上了一天学，%s" % [Story.school_of(st), _school_line()], 5)
		return
	var hint := ""
	var exam_today := Story.exam_kind(s, day.date)
	if st.begins_with("初"): hint = "8:00 上课，进教学楼找教室"
	elif st == "小学": hint = "8:00 上课，去%s" % classroom.class_title()
	elif st == "幼儿园": hint = "老师在门口接你，去%s" % kinder.class_name_text()
	if exam_today != "" and Story.exam_room(st): hint = "今天%s，8:00 开考，进%s坐好" % [exam_today, classroom.class_title()]
	await world.go(true, gate, "%s%s　%s" % [ride, Story.school_of(st), hint])
	if st.begins_with("初") or st == "小学": classroom.guide()
	elif st == "幼儿园": kinder.guide()

func _school_line() -> String:
	var lines := ["课间和同桌聊了会儿天","体育课跑了八百米","午饭吃的是食堂的烩菜","老师表扬了你的作业","下课铃一响大家都冲出了教室"]
	return lines[rng.randi_range(0, lines.size()-1)]

func go_home() -> void:
	close()
	day.advance_time(0.6)
	await _go_home("回到家了")

## 幼儿园的小朋友生病了：家长给老师打电话请假，在家歇着
func ask_leave() -> void:
	close()
	kinder.leave_day = day.date
	var who := "妈妈" if Story.at_home(s, 1) else ("爸爸" if Story.at_home(s, 0) else "奶奶")
	var first: bool = not s.memories.any(func(m): return "请了假" in m[1])
	if first: Story.remember(s, day.date, "%s了，%s给幼儿园请了假，在家喝了好几天稀粥" % [s.injury, who])
	player.life.change(3, 10)
	hud.say("%s给%s打电话请了假。今天不去幼儿园，在家盖着被子歇着" % [who, kinder.teacher_name()], 5)

## 幼儿园放学：家长接回家
func go_home_with(words: String) -> void:
	close()
	day.advance_time(0.4)
	await _go_home(words)

func check_up() -> void:
	player.life.data.cash -= 80
	var lines := []
	for i in 7:
		var r: float = s.risks[i]
		lines.append("%s %s" % [Story.RISKS[i], "正常" if r < 40 else ("偏高" if r < 65 else "很高，需要注意")])
	report = ["附属医院体检报告"]
	report.append_array(lines)
	if not s.ills.is_empty(): report.append("在治的病：" + "、".join(s.ills))
	report.append("医生：%s" % ("各项都还行，保持住" if Story.symptoms(s).is_empty() else "得改改习惯了，不然迟早出事"))
	page = "报告"
	refresh()

# ---------------------------------------------------------------- 面板

func handle(e: InputEvent) -> bool:
	if not active() or not (e is InputEventKey) or not e.pressed or e.echo: return false
	if page == "回顾" and opened: return true
	if opened:
		if e.physical_keycode in [KEY_TAB, KEY_ESCAPE]: close()
		elif page == "童年":
			if e.physical_keycode in [KEY_W,KEY_S,KEY_UP,KEY_DOWN]:
				close()
			else: childhood.key(e.physical_keycode)
		return true
	if home_scenes.busy != "":
		return home_scenes.key(e.physical_keycode)
	if classroom.seated:
		return classroom.key(e.physical_keycode)
	if e.physical_keycode == KEY_TAB and not get_tree().paused and not hud._midway():
		open()
		return true
	if e.physical_keycode == KEY_Y and years() < 12:
		hud.say("你还小，没有自己的手机")
		return true
	return false

func open() -> void:
	if not active(): return
	opened = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	get_tree().paused = page != "童年"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show()
	refresh()

func close() -> void:
	if not opened: return
	if schoolday.showpiece.in_book: schoolday.showpiece.hide()
	childhood.finish()
	opened = false
	if page != "回顾": page = ""
	hide()
	hud._pause(false)

func _layout() -> void:
	if page == "童年":
		_origin = Vector2(roundf((size.x-780)/2),size.y-188)
		childhood.position = _origin + Vector2(30,77)
		for i in actions.size():
			var width := 714.0/actions.size()
			buttons[i].size.x = width-8
			buttons[i].position = _origin + Vector2(36+width*i,126)
		return
	_origin = ((size - Vector2(780, _height)) * 0.5).round()
	if page == "上学日": schoolday.showpiece.position = _origin + Vector2(38,326)
	for i in buttons.size():
		buttons[i].size.x = 352
		buttons[i].position = _origin + Vector2(36 + (i % 2) * 356, _top + floori(i / 2.0) * 58)

func add(label: String, code: String, ok := true) -> void:
	if actions.size() >= buttons.size(): return
	var b := buttons[actions.size()]
	b.text = label
	b.visible = true
	b.disabled = not ok
	actions.append(code)

func press(i: int) -> void:
	if i >= actions.size(): return
	run(actions[i])

## 按钮背后的事，测试也直接调用
func run(code: String) -> void:
	if page == "上学日" and code.begins_with("学"):
		schoolday.act(code.substr(1))
		return
	if page == "童年":
		childhood.act(code)
		return
	match code:
		"童年": childhood.begin()
		"过日子": pass_days()
		"查分": check_score()
		"上学": go_school()
		"请假": ask_leave()
		"回家": go_home()
		"医院":
			close()
			await world.go(true,hospital.entry,"附属医院 · 左侧挂号，右侧取药，体检请到 04 室")
		"找工作":
			report = [Story.find_job(s, day.date, rng)]
			page = "报告"
			refresh()
		"上学日","方针","记事","路口","":
			page = code
			refresh()
		"收起": close()
		"投胎":
			hide()
			opened = false
			get_tree().paused = false
			start_life(randi())
		"封面":
			get_tree().paused = false
			get_tree().change_scene_to_file("res://场景/封面.tscn")
		_:
			if code.begins_with("方"):
				var key := code.substr(1)
				s.plan[key] = (s.plan[key] + 1) % Story.PLANS[key].size()
				refresh()
			elif code.begins_with("选"):
				var words := Story.choose(s, code.substr(1), day.date, rng)
				report = [words]
				page = "报告"
				_after([], true)
				refresh()

func refresh() -> void:
	schoolday.showpiece.hide()
	childhood.visible = page == "童年"
	actions.clear()
	for b in buttons: b.hide()
	var a := years()
	var st := stage()
	var adult := a >= 16
	match page:
		"上学日":
			schoolday.menu()
		"童年":
			childhood.menu()
		"方针":
			for key in Story.PLANS:
				if key == "烟酒" and not adult: continue
				add("%s  ·  %s" % [key, Story.plan(s, key)], "方" + key)
			add("返回", "")
		"记事":
			add("返回", "")
		"路口":
			for c in Story.choices(s, now()):
				add(c[0], "选" + c[1], c[2])
			add("再想想", "")
		"回顾":
			add("重新投胎", "投胎")
			add("回到封面", "封面")
		_:
			if s.pending == "中考" and not s.get("zk_seen", true): add("等到出分  ·  7 月 10 日" if not home_scenes.score_ready() else "回家用电脑查分", "查分", not home_scenes.score_ready() or not at_home())
			elif s.pending != "": add("做决定：%s" % s.pending, "路口")
			var exam_today := Story.exam_kind(s, day.date) if Story.exam_room(st) and day.hour < 16.5 else ""
			if exam_today != "": add("今天%s，先去考场" % exam_today, "过日子", false)
			else: add("过日子  ·  快进约 %d 天" % _gap(), "过日子", s.pending == "")
			if a < 3 and at_home(): add("小时候  ·  " + childhood.next_scene(), "童年")
			var school := Story.studying(st) and Story.school_day(day.date) and day.hour >= 5.5 and day.hour < 11.5
			if st == "幼儿园" and Story.sick(s) and Story.school_day(day.date):
				if kinder.leave_day == day.date: add("今天请了假  ·  在家养病", "请假", false)
				else: add("%s了  ·  给幼儿园请假" % s.injury, "请假", day.hour < 16.5 and not kinder.inside())
			elif st == "小学":
				add("上学日  ·  "+("放学后" if day.hour >= schoolday.END else "星河小学"), "上学日", Story.school_day(day.date) and day.hour >= 5.5)
			elif Story.studying(st):
				add("出门上学  ·  " + Story.school_of(st), "上学", school and not classroom.inside() and not kinder.inside())
			if not at_home(): add("家人接回家" if a < 1.2 else "回家", "回家")
			add("日常方针", "方针", a >= 3)
			add("人生记事", "记事")
			if st == "待业": add("找工作", "找工作", adult)
			var visit: Dictionary = player.life.data.get("visit",{})
			var dest := "看病 / 体检" if visit.is_empty() else "继续 · " + hospital.Care.next(visit)
			add("附属医院  " + dest, "医院")
			add("收起  Tab", "收起")
	_top = 184 + (maxi(_lines().size(), 4) - 1) * 29 + 26
	if page == "上学日": _top = 514
	_height = _top + ceili(actions.size() / 2.0) * 58 + 28
	_layout()
	queue_redraw()

func _line(x: float, y: float, words: String, fs := 19, color := Look.INK, font: Font = FONT) -> void:
	draw_string(font, _origin + Vector2(x, y), words, HORIZONTAL_ALIGNMENT_LEFT, 720, fs, color)

func _draw() -> void:
	if not opened: return
	if page == "童年":
		draw_rect(Rect2(0,_origin.y,size.x,188),Color("191525ea"))
		_line(36,34,childhood.words,22,Color.WHITE,_bold)
		_line(36,67,childhood.hint,19,Look.NIGHT_TEXT)
		if childhood.scene != "迈步":
			_line(36,106,childhood.title,18,Color("ffcd91"))
		return
	draw_rect(Rect2(Vector2.ZERO, size), Look.SHADE)
	draw_style_box(Look.kang(day.quarter()), Rect2(_origin, Vector2(780, _height)))
	Look.tag(self, _origin + Vector2(390, 0), "一 生" if page == "回顾" else "人 生", _bold)
	var a := years()
	var st := stage()
	var date := Time.get_date_dict_from_unix_time(day.date * 86400)
	_line(36, 50, "%s  星期%s  %s" % [Story.date_text(day.date), WEEK[date.weekday], "上学日" if Story.school_day(day.date) else "休息"], 18, Look.MUTED)
	_line(600, 50, "¥ %d" % player.life.data.cash, 26, Look.INK, _bold)
	var title := "%s　%d 岁%s" % [s.name, int(a), (" %d 个月" % int(fmod(a, 1.0) * 12)) if a < 6 else ""]
	_line(36, 100, title, 32, Look.INK, _bold)
	var where := Story.school_of(st)
	var grade := Story.grade(s, now())
	_line(36, 134, "%s　%s%s" % [st, where, ("　" + grade) if grade else "", ], 20, Look.BLUE)
	draw_line(_origin + Vector2(36, 150), _origin + Vector2(744, 150), Look.WORN, 1.5)
	var lines := _lines()
	for i in lines.size():
		var epitaph := page == "回顾" and i == 1
		_line(36, 184 + i * 29, lines[i], 21 if epitaph else 18, Look.RED if epitaph else Look.INK, _bold if epitaph else FONT)

## 面板正文，每页几行字；refresh 按行数摆按钮，_draw 照着画。
func _lines() -> Array[String]:
	var lines: Array[String] = []
	var a := years()
	var st := stage()
	match page:
		"上学日":
			return schoolday.lines()
		"报告":
			lines = report.slice(-11)
		"记事":
			for m in s.memories.slice(-12): lines.append("%s　%s" % [Story.date_text(m[0]), m[1]])
		"方针":
			lines = ["日常方针决定快进时怎么过日子，也决定身体里攒下什么。",
				"学习：认真、中等还是贪玩，决定成绩往哪儿走。",
				"课余：写作业、打球、上网还是出去玩。",
				"作息、饮食、烟酒：坏习惯不会马上出事，",
				"但会悄悄攒成隐患，到一定程度就会爆发成病。",
				"点按钮切换。"]
		"路口":
			lines = ["%s　%s" % [s.pending, ("%d 分（满分 750）" % s.score) if s.pending in ["中考","高考"] else ""],
				"普高线 480 分；本科线 450 分，大专线 200 分。" if s.pending in ["中考","高考"] else "毕业了，接下来去哪儿？",
				"选一条路，没有对错。"]
			var r: Dictionary = s.get("result", {})
			if s.pending == "中考" and r.get("kind", "") == "中考":
				var subs := []
				for k in Story.SUBJECTS: subs.append("%s %d" % [k, maxi(0, int(r.subs.get(k, 0)))])
				lines.insert(1, "  ".join(subs) + "　全班第 %d 名" % r.rank)
		"回顾":
			lines = ["", Story.epitaph(s, s.last + 1), ""]
			for m in s.memories.slice(-10): lines.append("%s　%s" % [Story.date_text(m[0]).substr(0, 5), m[1]])
		_:
			var gone := []
			for i in 2: gone.append("已故" if not s.kin_alive[i] else ("" if Story.at_home(s, i) else "不在身边"))
			var f := "爸爸%s（%s）%s　妈妈%s（%s）%s" % [s.father, s.fjob, gone[0], s.mother, s.mjob, gone[1]]
			lines.append(f + "　%s　家里%s" % [Story.family_of(s), WEALTH[s.wealth]])
			var info := world.birth_home.plan
			lines.append("%s　%d ㎡" % [info.address,info.area])
			lines.append("家庭月收入约 ¥%d　爸爸%s，妈妈%s" % [info.pay,Home.TRAITS[info.traits[0]],Home.TRAITS[info.traits[1]]])
			var health := "身体　" + ("没什么毛病" if s.injury == "" and s.ills.is_empty() else "、".join(([s.injury] if s.injury else []) + s.ills))
			lines.append(health)
			if a >= 6:
				var sub := []
				for k in Story.SUBJECTS: sub.append("%s %d" % [k, s.skills[k]])
				lines.append("学业　" + "  ".join(sub))
			lines.append("运动 %d　社交 %d　手艺 %d　学历 %s" % [s.skills["运动"], s.skills["社交"], s.skills["手艺"], s.edu])
			if s.job: lines.append("工作　%s　日薪 ¥%d" % [s.job, s.income])
			if s.partner: lines.append("%s　%s%s" % ["配偶" if s.married else "恋人", s.partner, ("　孩子 %d 个" % s.kids) if s.kids else ""])
			if Story.studying(st) and not s.mates.is_empty():
				var best: Dictionary = s.mates[0]
				for m in s.mates:
					if m.f > best.f: best = m
				lines.append("最要好的同学　%s　旷课 %d 次" % [best.n, s.absent])
			# 初中：班主任、座位、班干部、叛逆、作业、喜欢的人、上回期末
			if st in ["初中","初三复读"] and not s.teachers.is_empty():
				var h := Story.head_teacher(s)
				var post: String = s.get("post", "")
				lines.append("班主任 %s（教%s，%s）　座位 第 %d 排　%s" % [h.n, h.get("k", h.sub), Story.TEACHER_TYPES[h.get("t", 1)], Story.seat_row(s) + 1, ("当" + post) if post else "没当班干部"])
				var hw: Array = s.get("hw", [])
				var c: Dictionary = s.get("crush", {})
				var love := "" if c.is_empty() else "　%s %s" % [{"暗恋":"偷偷喜欢","在一起":"在一起了：","分手":"和这个人分开了："}[c.st], c.n]
				lines.append("性子　%s　今晚作业 %s%s" % [Story.rebel_word(s), ("%d 科" % hw.size()) if not hw.is_empty() else "没有", love])
				var r: Dictionary = s.get("result", {})
				if r.get("kind", "") == "期末": lines.append("上次期末　总分 %d　全班第 %d 名（共 %d 人）" % [r.total, r.rank, r.n])
			var signs := Story.symptoms(s)
			if not signs.is_empty(): lines.append("最近　" + signs[0])
			if s.pending: lines.append("等你决定：%s" % s.pending)
	return lines

# ---------------------------------------------------------------- 一生回顾

func _show_review() -> void:
	if opened and page == "回顾": return
	classroom.stand_up()
	page = "回顾"
	opened = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show()
	refresh()

## 手机里哪些功能这个年纪能用
func allows(app: String) -> bool:
	if not active(): return true
	var a := years()
	match app:
		"求职": return a >= 16
		"出车": return a >= 18
		"住房与车辆","装修": return a >= 18
		"学业": return false
	return true
