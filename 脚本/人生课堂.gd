extends Node3D
## 人生模式的课堂。初中在十九中博学楼一层东头那间教室，挂星河中学的牌子；
## 小学在光华小学（星河小学），几年级就去教学楼几层西头那间，六年级在综合楼一层。
## 同学坐满座位，老师按课表来上课。坐下以后可以听讲、举手、走神、睡觉、玩手机、传纸条。
## 十九中的坐标和 十九中.gd 一致：一层楼板在 (0, 1.51, -59)，教室在其中 (15, 0, -12)，转了半圈。
## 光华小学的教室是 校园.gd 的 _room，原点在走廊侧墙中点，黑板在局部 -X。
const Story := preload("res://脚本/人生档案.gd")
const Actor := preload("res://脚本/旅人.gd")
const Spot := preload("res://脚本/人生互动.gd")
const FONT := preload("res://资源/字体.tres")
const Look := preload("res://脚本/界面样式.gd")
const ROOM := Transform3D(Basis(Vector3.UP, PI), Vector3(15, 1.51, -71))
const MODES := ["听讲","举手","走神","睡觉","玩手机","传纸条"]
const SMALL_NAMES := {"理科":"科学", "文科":"道德与法治"}
const SMALL_TOPICS := {"语文":["《小蝌蚪找妈妈》","古诗二首：《咏鹅》《静夜思》","识字：日月水火","《坐井观天》"],
	"数学":["20 以内的进位加法","认识钟表","两位数乘一位数","长方形和正方形的周长"],
	"英语":["Unit 1  Hello!","Unit 3  Look at me!","Unit 5  Let's eat!"],
	"理科":["植物的一生","我们周围的空气","磁铁有磁性"],
	"文科":["我是小学生啦","我们的校园","上学路上要注意安全"]}
const CATCH := {"严厉":0.11, "温和":0.035, "幽默":0.06, "偏心":0.07}
const TOPICS := {"语文":["《春》 朱自清","古诗四首","《背影》","文言文：《论语》十二章"],
	"数学":["一元一次方程","有理数的乘方","平行线的性质","一次函数"],
	"英语":["Unit 3  My School","Unit 5  Do you have a soccer ball?","Unit 7  How much are these socks?"],
	"理科":["生物：细胞是生命活动的基本单位","物理：声音的产生与传播","化学：物质的变化和性质"],
	"文科":["地理：中国的疆域","历史：秦统一中国","道德与法治：珍爱生命"]}
const SMALL_LINES := ["下课去操场跳绳吧！","你带橡皮了吗？借我用用","我家养了只小狗，叫豆豆","今天中午吃什么呀？",
	"我们玩老鹰捉小鸡吧","你会背乘法口诀了吗？","我新买的自动铅笔，好看吧","放学你妈妈来接你吗？"]
const LINES := ["你看昨天那集了吗？","下节课要小测，你复习了吗？","放学一起去小卖部？","借我抄一下数学作业呗",
	"听说下周要开运动会","这次月考你考了多少？","你那橡皮能借我用一下吗","食堂今天中午有烩菜"]

var life: Control  # 人生.gd
var small := false         # 小学课堂
var stages: Array = ["初中","初三复读"]
var half := 4.0            # 教室半宽
var mid := -6.0            # 讲台、黑板正对的那一排
var depth := 12.5          # 教室进深
var room := Node3D.new()
var ui := Control.new()
var _bold := Look.bold()
var mates: Array = []      # [Actor, 档案, 座位号]
var teacher: Actor
var teacher_info := {}
var seat_spot: StaticBody3D
var seats: Array[Vector3] = []
var my_seat := 0
var enabled := false
var seated := false
var mode := "听讲"
var standing := false      # 被罚站
var period := -1           # 现在第几节，-1 是下课
var attended := -1         # 这节坐下过
var phone_taken := false
var question := {}         # 老师在问的题
var hand_t := 0.0
var _teacher_state := "讲课"
var _teacher_t := 0.0
var _teacher_z := mid
var _teacher_goal := mid
var _ask_t := 12.0
var _idle_t := 0.0
var _look := Vector2.ZERO
var _yaw := 0.0
var _built_for := ""
var _chatted := {}
var _gain := 0.0
var _board: Label3D
var _sign: Label3D
var _say_t := 0.0
var _say := ""

func setup(owner_life: Control, primary := false) -> void:
	life = owner_life
	small = primary
	if small: stages = ["小学"]
	room.transform = ROOM
	room.name = "人生教室"
	add_child(room)
	seat_spot = Spot.make(room, Vector3.ZERO, Vector3(0.5, 1.0, 0.5), "坐到自己的座位上", sit)
	_make_seats()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.draw.connect(_draw_ui)
	ui.hide()
	life.hud.add_child(ui)
	life.hud.move_child(ui, 0)
	hide()

func story() -> Dictionary:
	return life.s

## 年龄、日期变了以后，看要不要摆出这间教室
func refresh() -> void:
	var on: bool = life.active() and life.s.alive and life.stage() in stages
	enabled = on
	visible = on
	if on and small: _place_small()
	seat_spot.collision_layer = 2 if on and not seated else 0
	_relabel(on)
	if not on:
		if seated: stand_up()
		for m in mates: m[0].queue_free()
		mates.clear()
		_built_for = ""
		if teacher:
			teacher.queue_free()
			teacher = null
		return
	var s := story()
	if s.mates.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = s.seed + 12
		Story.new_class(s, rng)
	my_seat = 6 + posmod(s.seed, seats.size() - 6)  # 坐中间或后排，看得见前面的同学
	seat_spot.position = seats[my_seat] + Vector3(0, 0, 0)
	var key: String = s.mates[0].n + str(s.seed) + str(room.position)
	if key != _built_for:
		for m in mates: m[0].queue_free()
		mates.clear()
		_built_for = key

func _make_seats() -> void:
	# 每排 3 张课桌，每张两个座位，学生面朝黑板（教室局部 -X）。最多坐 4 排
	seats.clear()
	var rows := mini(floori((half * 2 - 4.5) / 1.3) + 1, 4)
	for row in rows:
		for col in 3:
			for side in [-1, 1]:
				seats.append(Vector3(-half + 2.55 + row * 1.3 + 0.51, 0, mid + (col - 1) * 2.65 + side * 0.34))

## 小学：几年级就坐到几年级（1）班。一到五年级在教学楼一到五层西头，六年级在综合楼一层西头
func _place_small() -> void:
	var g := clampi(int(Story.age(life.s, life.now()) - 6), 0, 5)
	var block := get_parent().get_node_or_null("教学楼" if g < 5 else "综合楼") as Node3D
	if block == null: return
	var level := g if g < 5 else 0
	var pick: Node3D
	for child in block.get_children():
		# 复制出来的教室节点名字是自动起的，按位置认：房间原点贴着走廊墙（z = -3.3）
		if child is MeshInstance3D and absf(child.position.z + 3.3) < 0.01 and absf(child.position.y - level * 3.6) < 0.1:
			if pick == null or child.position.x < pick.position.x: pick = child
	if pick == null: return
	var xf: Transform3D = block.transform * pick.transform
	if xf.is_equal_approx(room.transform) and _board: return
	if seated: stand_up()
	_relabel(false)
	room.transform = xf
	_board = null
	_sign = null
	for label: Label3D in pick.find_children("*", "Label3D", false, false):
		if label.text.begins_with("静夜思") or label.has_meta("原文"):
			_board = label
			if not label.has_meta("原文"): label.set_meta("原文", label.text)
	if _board:
		half = 0.19 - _board.position.x
		mid = _board.position.z
		depth = -2.0 * mid
	for label: Label3D in block.find_children("*", "Label3D", false, false):
		if label.position.distance_to(pick.position + Vector3(0, 2.12, 0.14)) < 0.05: _sign = label
	_make_seats()

## 门口班牌上写的班级
func class_title() -> String:
	var g := Story.grade(story(), life.now())
	return (g if small else g.substr(0, 2)) + "（1）班"

## 小学把理科、文科叫科学、道德与法治
func sub_label(sub: String) -> String:
	return SMALL_NAMES.get(sub, sub) if small else sub

func _relabel(on: bool) -> void:
	if _sign and not _sign.has_meta("原文"): _sign.set_meta("原文", _sign.text)
	if _sign: _sign.text = class_title() if on else _sign.get_meta("原文")
	if _board and not on: _board.text = _board.get_meta("原文")
	if small: return
	var floor_node := get_parent().get_node_or_null("博学楼1层")
	if floor_node == null: return
	if _sign == null:
		for label: Label3D in floor_node.find_children("*", "Label3D", false, false):
			if label.text == "初一（1）班":
				_sign = label
				_sign.set_meta("原文", label.text)
				if on: _sign.text = class_title()
	if _board == null:
		# 教室模板在黑板上写了一首诗，上课时换成这节课的内容
		for child in floor_node.get_children():
			if child is Node3D and not child is Label3D and child.position.distance_to(Vector3(15, 0, -12)) < 0.1:
				for label: Label3D in child.find_children("*", "Label3D", false, false):
					if label.text.begins_with("静夜思"):
						_board = label
						_board.set_meta("原文", label.text)

## 现在第几节课，没在上课返回 -1
func period_at(hour: float) -> int:
	for i in Story.PERIODS.size():
		if hour >= Story.PERIODS[i] and hour < Story.PERIODS[i] + Story.PERIOD_HOURS: return i
	return -1

func _next_period() -> int:
	for i in Story.PERIODS.size():
		if Story.PERIODS[i] > life.day.hour: return i
	return -1

func subject_of(p: int) -> String:
	var weekday: int = Time.get_date_dict_from_unix_time(life.day.date * 86400).weekday
	return Story.SUBJECTS[(p + weekday * 2) % Story.SUBJECTS.size()]

func _teacher_for(sub: String) -> Dictionary:
	for t in story().teachers:
		if t.sub == sub: return t
	return {"n":"王老师","sub":sub,"t":1,"f":50,"s":"女"}

func school_time() -> bool:
	var h: float = life.day.hour
	return Story.school_day(life.day.date) and h >= 7.3 and h < 16.3

func inside() -> bool:
	if not enabled: return false
	var p := room.to_local(life.player.global_position)
	return absf(p.x) < half and p.z < 0.3 and p.z > -depth and absf(p.y) < 2

func near() -> bool:
	return enabled and life.world.in_city and room.global_position.distance_to(life.player.global_position) < 90

## 导航到教室门口
func guide() -> void:
	var atlas: Control = life.hud.atlas
	var door := room.to_global(Vector3(half - 1.2, 0, -0.5))
	atlas.navigate(atlas._city + atlas.flat(life.world.city.to_local(door)), class_title())

# ---------------------------------------------------------------- 人

func _build() -> void:
	var s := story()
	var k: float = Story.height(s, life.now()) / 1.7
	var free := []
	for i in seats.size():
		if i != my_seat: free.append(i)
	for i in mini(s.mates.size(), free.size()):
		var info: Dictionary = s.mates[i]
		var rng := RandomNumberGenerator.new()
		rng.seed = info.k
		var girl: bool = info.s == "女"
		var a := Actor.new()
		a.coat = Color("2d5b9a").lerp(Color("e9eef2"), 0.0 if rng.randf() < 0.7 else 0.85)
		a.pants = Color("26324a")
		a.hair = Color("1d1719").lerp(Color("5a3b2b"), rng.randf() * 0.5)
		a.skin_tone = Color("f0c09b").lerp(Color("c98d68"), rng.randf() * 0.6)
		a.long_hair = girl and rng.randf() < 0.75
		a.gear = false
		room.add_child(a)
		a.scale = Vector3.ONE * k * rng.randf_range(0.94, 1.06)
		var spot := Spot.make(a, Vector3(0, 0, 0), Vector3(0.55, 1.6, 0.55), "和%s聊天" % info.n, _chat.bind(i))
		spot.collision_layer = 0
		mates.append([a, info, free[i], spot, rng.randf()])
	_seat_all()

func _seat_all() -> void:
	for m in mates:
		var a: Actor = m[0]
		var at: Vector3 = seats[m[2]]
		a.position = Vector3(at.x, 0.47 - 0.83 * a.scale.y, at.z)
		a.sit(PI / 2, 0.0)
		m[3].collision_layer = 0

## 下课了：一半人站起来在过道里说话，可以过去聊天
func _recess() -> void:
	for m in mates:
		var a: Actor = m[0]
		var at: Vector3 = seats[m[2]]
		if m[4] < 0.5:
			a.position = Vector3(at.x + 0.45, 0.0, at.z + (0.95 if at.z < mid else -0.95))
			a.pose(randf() * TAU, 0, 0, false, false)
		else:
			a.position = Vector3(at.x, 0.47 - 0.83 * a.scale.y, at.z)
			a.sit(PI / 2, 0.15)
		m[3].collision_layer = 2

func _chat(i: int) -> void:
	var m: Array = mates[i]
	var info: Dictionary = m[1]
	if _chatted.has(i):
		life.hud.say("%s：快上课了，回头再聊" % info.n)
		return
	_chatted[i] = true
	info.f = clampi(info.f + 4 + int(story().skills["社交"] / 25), 0, 100)
	story().skills["社交"] = minf(100, story().skills["社交"] + 0.3)
	life.player.life.change(5, 4)
	var lines: Array = SMALL_LINES if small else LINES
	var line: String = lines[(i + life.day.date) % lines.size()]
	var close := "（你们越来越熟了）" if info.f >= 70 else ""
	life.hud.say("%s：%s%s" % [info.n, line, close], 4)

func _make_teacher(info: Dictionary) -> void:
	if teacher: teacher.queue_free()
	var rng := RandomNumberGenerator.new()
	rng.seed = info.n.hash()
	teacher = Actor.new()
	teacher.coat = [Color("6b4e3d"), Color("3f5163"), Color("7d3f4f"), Color("4f6b4a")][rng.randi_range(0, 3)]
	teacher.long_hair = info.get("s", "女") == "女"
	teacher.hair = Color("1f1a1c") if rng.randf() < 0.7 else Color("6a6460")
	teacher.gear = false
	room.add_child(teacher)
	teacher.position = Vector3(-half + 1.1, 0, mid)
	teacher.pose(-PI / 2, 0, 0, false, false)
	teacher_info = info

# ---------------------------------------------------------------- 坐下、起身

func sit() -> void:
	if seated or not enabled: return
	var p: Player = life.player
	seated = true
	standing = false
	mode = "听讲"
	question = {}
	seat_spot.collision_layer = 0
	_look = Vector2.ZERO
	var dir := room.global_basis * Vector3.LEFT
	_yaw = atan2(-dir.x, -dir.z)
	p.locked = true
	p.global_position = room.to_global(seats[my_seat])
	_camera()
	ui.show()
	if period >= 0: attended = period
	else: life.hud.say("还没上课，空格等到上课铃", 3)

func _camera() -> void:
	var p: Player = life.player
	var k: float = Story.height(story(), life.now()) / 1.7
	var eye := (0.47 + 0.72 * k) if not standing else 1.55 * k
	if mode == "睡觉" and not standing: eye -= 0.3 * k
	p.cam.position = Vector3(0, eye, 0)
	p.look_to(_yaw + _look.x, -0.06 + _look.y + (-0.5 if mode == "玩手机" or mode == "睡觉" else 0.0))

func stand_up() -> void:
	if not seated: return
	seated = false
	standing = false
	question = {}
	ui.hide()
	var p: Player = life.player
	var at: Vector3 = seats[my_seat]
	p.global_position = room.to_global(Vector3(at.x + 0.6, 0.05, at.z + (0.95 if at.z < mid else -0.95)))
	p.locked = false
	p.look_to(_yaw, 0)
	seat_spot.collision_layer = 2 if enabled else 0
	if period >= 0 and life.active() and story().alive:
		_warn("逃课被%s抓了个正着" % teacher_info.get("n", "老师"))

func _warn(words: String) -> void:
	var s := story()
	s.warn += 1
	if teacher_info: teacher_info.f = clampi(teacher_info.f - 6, 0, 100)
	life.player.life.change(5, -8)
	if s.warn >= 3:
		s.warn = 0
		Story.remember(s, life.day.date, "上课%s，被叫了家长" % words.substr(0, 8))
		words += "　·　被叫了家长"
	_tell(words)

func _tell(words: String) -> void:
	_say = words
	_say_t = 4.0
	life.hud.say(words, 4)

# ---------------------------------------------------------------- 按键

func key(code: int) -> bool:
	if not seated: return false
	if not question.is_empty() and question.get("me", false) and code in [KEY_1, KEY_2, KEY_3]:
		_answer(code - KEY_1)
		return true
	match code:
		KEY_1: _set_mode("听讲")
		KEY_2: _raise()
		KEY_3: _set_mode("走神")
		KEY_4: _set_mode("睡觉")
		KEY_5:
			if small: _tell("你还小，没有自己的手机")
			elif phone_taken: _tell("手机被没收了，放学才还")
			else: _set_mode("玩手机")
		KEY_6: _note()
		KEY_SPACE: _finish()
		KEY_E: stand_up()
		_: return code in [KEY_TAB, KEY_Y, KEY_I, KEY_O, KEY_N]  # 坐着时别的面板不开
	return true

func _unhandled_input(e: InputEvent) -> void:
	if seated and e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		handle_mouse(e.relative)

func handle_mouse(relative: Vector2) -> void:
	if not seated: return
	var turn: Vector2 = life.player.look_delta(relative)
	_look.x = clampf(_look.x - turn.x, -1.3, 1.3)
	_look.y = clampf(_look.y - turn.y, -0.6, 0.5)
	_camera()

func _set_mode(m: String) -> void:
	if standing:
		_tell("还在罚站呢")
		return
	mode = m
	_camera()

func _raise() -> void:
	if standing or period < 0: return
	mode = "听讲"
	hand_t = 4.0
	_camera()

func _note() -> void:
	if period < 0 or standing: return
	var near_mate: Array = []
	for m in mates:
		if seats[m[2]].distance_to(seats[my_seat]) < 1.5: near_mate = m
	if near_mate.is_empty() and not mates.is_empty(): near_mate = mates[0]
	if near_mate.is_empty(): return
	near_mate[1].f = clampi(near_mate[1].f + 5, 0, 100)
	if _teacher_state == "讲课" and randf() < 0.35:
		_warn("传纸条被%s发现了" % teacher_info.n)
	else:
		_tell("你给%s传了张纸条，%s偷偷笑了" % [near_mate[1].n, "她" if near_mate[1].s == "女" else "他"])

## 空格：认真上完这节；下课时等到下一节
func _finish() -> void:
	var h: float = life.day.hour
	if period < 0:
		if small and life.schoolday.participate(self): return
		for start in Story.PERIODS:
			if start > h:
				life.day.advance_time(start - h + 0.01)
				return
		_tell("今天的课都上完了")
		return
	var left: float = Story.PERIODS[period] + Story.PERIOD_HOURS - h
	if mode == "听讲" and not standing: _study(left * 3600.0 / 60.0)
	life.day.advance_time(left + 0.005)

# ---------------------------------------------------------------- 上课

func _process(dt: float) -> void:
	if not enabled or get_tree().paused: return
	var close := near()
	var h: float = life.day.hour
	var now_period := period_at(h) if Story.school_day(life.day.date) else -1
	if now_period != period:
		_bell(period, now_period)
		period = now_period
	if close and school_time() and mates.is_empty(): _build()
	for m in mates: m[0].visible = school_time()
	if teacher: teacher.visible = period >= 0
	if seated:
		_camera()
		if period >= 0: _lesson(dt)
		if not school_time() and h >= 16.3: stand_up()
	elif close and period >= 0: _lesson(dt)
	if _say_t > 0: _say_t -= dt
	if ui.visible: ui.queue_redraw()

func _bell(old: int, now_period: int) -> void:
	var s := story()
	if old >= 0:
		if attended == old:
			s.class_today += 1
			attended = -1
		standing = false
		question = {}
		_chatted.clear()
		if near(): life.hud.say("下课铃响了" + ("　·　放学了" if old == Story.PERIODS.size() - 1 else ""), 3)
		if not mates.is_empty(): _recess()
		if teacher:
			teacher.queue_free()
			teacher = null
		if old == Story.PERIODS.size() - 1: phone_taken = false
	if now_period >= 0:
		var sub := subject_of(now_period)
		_make_teacher(_teacher_for(sub))
		var topics: Array = (SMALL_TOPICS if small else TOPICS)[sub]
		if _board: _board.text = "%s\n%s" % [sub_label(sub), topics[(now_period + life.day.date) % topics.size()]]
		_teacher_state = "讲课"
		_teacher_t = 5.0
		_ask_t = randf_range(8, 14)
		if not mates.is_empty(): _seat_all()
		if seated: attended = now_period
		if near() and not seated: life.hud.say("上课铃响了，第 %d 节%s课" % [now_period + 1, sub_label(sub)], 3)
	elif _board:
		_board.text = "值日生：%s\n%s" % [story().mates[life.day.date % story().mates.size()].n, "下节课  " + sub_label(subject_of(_next_period()))] if _next_period() >= 0 else "放学了"

func _lesson(dt: float) -> void:
	var t: Dictionary = teacher_info
	var kind: String = Story.TEACHER_TYPES[t.get("t", 1)]
	# 老师在讲台上走走，时不时转身写板书。背对着的时候走神、睡觉没人管
	_teacher_t -= dt
	if _teacher_t <= 0:
		_teacher_state = "板书" if _teacher_state == "讲课" else "讲课"
		_teacher_t = randf_range(3, 6) if _teacher_state == "板书" else randf_range(4, 8)
		_teacher_goal = mid + randf_range(-1.8, 1.8)
	if teacher:
		var step := clampf(_teacher_goal - _teacher_z, -dt * 0.8, dt * 0.8)
		_teacher_z += step
		teacher.position = Vector3(-half + (0.55 if _teacher_state == "板书" else 1.15), 0, _teacher_z)
		var stride := sin(Time.get_ticks_msec() * 0.008) * 0.35 if absf(step) > 0.0001 else 0.0
		teacher.pose(PI / 2 if _teacher_state == "板书" else -PI / 2, 0, stride, false, false)
		if _teacher_state == "板书": teacher.reach(1, Vector3(0.25, 1.75, -0.45))
	_idle_t -= dt
	if _idle_t <= 0 and not mates.is_empty():
		_idle_t = 0.7
		var m: Array = mates[randi() % mates.size()]
		var lazy: bool = m[4] > 0.85
		m[0].sit(PI / 2, (1.0 if lazy and randf() < 0.6 else randf() * 0.25), (1 if not question.is_empty() and m[4] < 0.4 else -1))
	if not seated: return
	var life_data: Dictionary = life.player.life.data
	hand_t = maxf(0, hand_t - dt)
	if standing: return
	match mode:
		"听讲": _study(dt)
		"走神": life.player.life.change(5, dt * 0.05)
		"睡觉": life.player.life.change(3, dt * 0.25)
		"玩手机":
			life.player.life.change(5, dt * 0.1)
			story().risks[4] = minf(100, story().risks[4] + dt * 0.004)
	# 老师面向大家时，开小差有可能被抓
	if _teacher_state == "讲课" and mode in ["走神","睡觉","玩手机"]:
		var p: float = CATCH[kind] * (2.0 if mode != "走神" else 1.0)
		if kind == "偏心" and t.get("f", 50) >= 70: p *= 0.3
		if randf() < p * dt:
			match mode:
				"睡觉": _warn("%s：%s，站起来！上课睡觉，站到下课" % [t.n, story().name])
				"玩手机":
					phone_taken = true
					_warn("%s把你的手机没收了，罚站到下课" % t.n)
				_: _warn("%s：%s，看哪儿呢？站着听" % [t.n, story().name])
			standing = true
			mode = "听讲"
			_camera()
	# 提问
	_ask_t -= dt
	if question.is_empty() and _ask_t <= 0 and _teacher_state == "讲课":
		_ask()
	elif not question.is_empty():
		question.t -= dt
		if question.t <= 0:
			if question.me: _tell("%s：答不上来？坐下再想想" % t.n)
			question = {}
			_ask_t = randf_range(10, 16)

func _study(seconds: float) -> void:
	if period < 0: return
	var sub := subject_of(period)
	var s := story()
	var energy: float = life.player.life.data.needs[3]
	var focus := clampf(0.4 + energy / 120.0, 0.3, 1.0)
	s.skills[sub] = clampf(s.skills[sub] + (98.0 - s.skills[sub]) * 0.0007 * seconds * focus, 0, 100)
	life.player.life.change(3, -seconds * 0.02)
	_gain += seconds

func _ask() -> void:
	var t: Dictionary = teacher_info
	var sub: String = t.sub
	var q := _make_question(sub)
	var picked_me := (hand_t > 0 and randf() < 0.65) or randf() < (0.15 if Story.TEACHER_TYPES[t.get("t", 1)] == "严厉" else 0.06)
	q.me = picked_me
	q.t = 9.0 if picked_me else 3.0
	question = q
	if picked_me:
		_tell("%s：%s，你来回答。　%s" % [t.n, story().name, q.text])
	else:
		var who: Dictionary = mates[randi() % mates.size()][1] if not mates.is_empty() else {"n":"同学"}
		_tell("%s点了%s回答：%s" % [t.n, who.n, q.text])

func _make_question(sub: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var text := ""
	var answer := ""
	var wrong := []
	match sub:
		"数学" when small:
			var a := rng.randi_range(2, 9)
			var b := rng.randi_range(2, 9)
			var times := rng.randf() < 0.5
			text = "%d %s %d = ?" % [a, "×" if times else "+", b]
			var right := a * b if times else a + b
			answer = str(right)
			wrong = [str(right + rng.randi_range(1, 3)), str(right - rng.randi_range(1, 2))]
		"理科" when small:
			var pick: Array = [["植物长大需要什么？","阳光和水","可乐","黑暗"],["磁铁能吸住什么？","铁钉","木块","塑料尺"],
				["一年有几个季节？","四个","三个","五个"]][rng.randi_range(0, 2)]
			text = pick[0]
			answer = pick[1]
			wrong = [pick[2], pick[3]]
		"文科" when small:
			var pick: Array = [["过马路要走哪里？","斑马线","哪儿近走哪儿","翻护栏"],["路口红灯亮了应该？","停下来等","快跑过去","低头看手机走"],
				["在学校受了欺负应该？","告诉老师和爸妈","憋在心里","偷偷报复"]][rng.randi_range(0, 2)]
			text = pick[0]
			answer = pick[1]
			wrong = [pick[2], pick[3]]
		"数学":
			var a := rng.randi_range(3, 15)
			var b := rng.randi_range(2, 9)
			var c := rng.randi_range(-20, 20)
			text = "%d × %d %s %d = ?" % [a, b, "+" if c >= 0 else "-", absi(c)]
			answer = str(a * b + c)
			wrong = [str(a * b + c + rng.randi_range(1, 6)), str(a * b - c)]
		"语文":
			var pick: Array = [["床前明月光", "疑是地上霜", "低头思故乡", "举头望明月"], ["白日依山尽", "黄河入海流", "更上一层楼", "欲穷千里目"],
				["敕勒川，阴山下", "天似穹庐", "风吹草低见牛羊", "天苍苍，野茫茫"], ["学而时习之", "不亦说乎", "人不知而不愠", "有朋自远方来"]][rng.randi_range(0, 3)]
			text = "「%s」下一句是？" % pick[0]
			answer = pick[1]
			wrong = [pick[2], pick[3]]
		"英语":
			var pick: Array = [["library","图书馆","实验室","操场"],["teacher","老师","学生","校长"],["breakfast","早饭","午饭","晚饭"],["river","河","山","湖"]][rng.randi_range(0, 3)]
			text = "%s 是什么意思？" % pick[0]
			answer = pick[1]
			wrong = [pick[2], pick[3]]
		"理科":
			var pick: Array = [["一个标准大气压下，水的沸点是？","100 ℃","90 ℃","120 ℃"],["植物进行光合作用的场所是？","叶绿体","线粒体","细胞核"],
				["声音在哪种介质里不能传播？","真空","水","钢铁"]][rng.randi_range(0, 2)]
			text = pick[0]
			answer = pick[1]
			wrong = [pick[2], pick[3]]
		_:
			var pick: Array = [["呼和浩特是哪个自治区的首府？","内蒙古","宁夏","新疆"],["秦始皇统一六国是在哪一年？","公元前 221 年","公元前 206 年","公元 220 年"],
				["流经呼和浩特的扎达盖河最终汇入？","黄河","长江","辽河"]][rng.randi_range(0, 2)]
			text = pick[0]
			answer = pick[1]
			wrong = [pick[2], pick[3]]
	var options: Array = [answer] + wrong
	options.shuffle()
	return {"text":text, "options":options, "answer":options.find(answer), "sub":sub}

func _answer(i: int) -> void:
	var s := story()
	var sub: String = question.sub
	if i == question.answer:
		s.skills[sub] = minf(100, s.skills[sub] + 1.2)
		teacher_info.f = clampi(teacher_info.f + 5, 0, 100)
		life.player.life.change(5, 6)
		_tell("%s：答得好！坐下吧" % teacher_info.n)
	else:
		life.player.life.change(5, -3)
		_tell("%s：不对哦，正确答案是「%s」" % [teacher_info.n, question.options[question.answer]])
	question = {}
	hand_t = 0
	_ask_t = randf_range(10, 16)

# ---------------------------------------------------------------- 画面

func _draw_ui() -> void:
	# 课桌上的一张作业纸：墨字，老师在看你时用窗花红提醒。
	var w := ui.size.x
	var y0 := ui.size.y - 214
	var x := w * 0.5 - 404
	Look.slip(ui, Rect2(Vector2(w * 0.5 - 430, y0), Vector2(860, 196)))
	var t: Dictionary = teacher_info
	var head := "课间休息" if period < 0 else "第 %d 节  %s课  ·  %s（%s）" % [period + 1, sub_label(subject_of(period)), t.get("n", ""), Story.TEACHER_TYPES[t.get("t", 1)]]
	var state := "" if period < 0 else ("老师背对着大家写板书" if _teacher_state == "板书" else "老师正看着大家")
	_text(Vector2(x, y0 + 34), head, 22, Look.INK, _bold)
	_text(Vector2(w * 0.5 + 120, y0 + 34), state, 19, Look.RED if _teacher_state == "讲课" and period >= 0 else Look.BLUE)
	ui.draw_line(Vector2(x, y0 + 48), Vector2(w * 0.5 + 404, y0 + 48), Look.WORN, 1.5)
	var me := "罚站中" if standing else mode
	_text(Vector2(x, y0 + 78), "你：%s　精力 %d　心情 %d　%s %d" % [me, life.player.life.data.needs[3], life.player.life.data.needs[5],
		sub_label(subject_of(period)) if period >= 0 else "学业", story().skills[subject_of(period)] if period >= 0 else int(Story.avg_study(story()))], 19, Look.INK)
	if not question.is_empty() and question.me:
		_text(Vector2(x, y0 + 112), question.text, 21, Look.RED, _bold)
		var opts := ""
		for i in question.options.size(): opts += "%d  %s　　" % [i + 1, question.options[i]]
		_text(Vector2(x, y0 + 146), opts, 20, Look.BLUE)
	else:
		if _say_t > 0: _text(Vector2(x, y0 + 112), _say, 19, Look.BLUE)
		_text(Vector2(x, y0 + 146), "1 听讲　2 举手　3 走神　4 睡觉　" + ("" if small else "5 玩手机　") + "6 传纸条", 18, Look.MUTED)
	var action := "认真上完这节" if period >= 0 else "等到上课"
	if small and period < 0:
		var activity: String = life.schoolday.recess()
		if activity != "": action = activity
	_text(Vector2(x, y0 + 178), "空格 " + action + "　E 起身离开　鼠标 环顾", 18, Look.MUTED)

func _text(at: Vector2, words: String, fs: int, color: Color, font: Font = FONT) -> void:
	ui.draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, 820, fs, color)
