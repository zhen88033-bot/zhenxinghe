extends Node3D
## 人生模式的课堂。初中在星河中学博学楼一层东头那间教室；
## 小学在星河小学，几年级就去教学楼几层西头那间，六年级在综合楼一层。
## 同学坐满座位，老师按课表来上课。坐下以后可以听讲、举手、走神、睡觉、玩手机、传纸条。
## 初中分科，每门课一位老师；班主任时不时在后门窗外看一眼，课间会进来。上课铃响全班起立，
## 老师会下来巡视；放学前各科留作业，讲台上摞起作业本。期末、中考那天教室当考场，课桌上摆着卷子。
## 星河中学的坐标和 十九中.gd 一致：一层楼板在 (0, 1.51, -59)，教室在其中 (15, 0, -12)，转了半圈。
## 星河小学的教室是 校园.gd 的 _room，原点在走廊侧墙中点，黑板在局部 -X。
const Growth := preload("res://脚本/校园成长账.gd")
const Extra := preload("res://脚本/校园成长现场.gd")
const Story := preload("res://脚本/人生档案.gd")
const Npc := preload("res://脚本/NPC人生接入.gd")
const Actor := preload("res://脚本/旅人.gd")
const Spot := preload("res://脚本/人生互动.gd")
const FONT := preload("res://资源/字体.tres")
const Look := preload("res://脚本/界面样式.gd")
const ROOM := Transform3D(Basis(Vector3.UP, PI), Vector3(15, 1.51, -71))
const MODES := ["听讲","举手","走神","睡觉","玩手机","传纸条"]
const SMALL_NAMES := {"理科":"科学", "文科":"道德与法治"}
const CATCH := {"严厉":0.11, "温和":0.035, "幽默":0.06, "偏心":0.07}
const TOPICS := {"语文":["《春》 朱自清","古诗四首","《背影》","文言文：《论语》十二章"],
	"数学":["一元一次方程","有理数的乘方","平行线的性质","一次函数"],
	"英语":["Unit 3  My School","Unit 5  Do you have a soccer ball?","Unit 7  How much are these socks?"],
	"理科":["生物：细胞是生命活动的基本单位","物理：声音的产生与传播","化学：物质的变化和性质"],
	"文科":["地理：中国的疆域","历史：秦统一中国","道德与法治：珍爱生命"]}
## 初中分科以后各门课讲什么
const COURSE_TOPICS := {"物理":["声音的产生与传播","光的反射","牛顿第一定律","欧姆定律"],"化学":["物质的变化和性质","空气的组成","质量守恒定律"],
	"生物":["细胞是生命活动的基本单位","绿色植物的光合作用","人体的消化与吸收"],"历史":["秦统一中国","丝绸之路","辛亥革命"],
	"地理":["中国的疆域","黄河与长江","内蒙古高原"],"道德与法治":["珍爱生命","做守法的公民","青春的心弦"]}
## 各种脾气的老师进门第一句
const OPENERS := {"严厉":"上课！手机都收起来，谁再让我看见就没收","温和":"同学们好，咱们接着上回讲","幽默":"昨天谁的作业把我逗乐了，自己心里清楚啊",
	"偏心":"课代表先把作业发下去，前几排的认真听"}
const HW_WORDS := ["练习册第 %d 页","一张卷子","课后题 %d 道","背课文、抄生字","错题本订正"]
## 巡视的概率，按老师脾气
const PATROL := {"严厉":0.45, "温和":0.15, "幽默":0.2, "偏心":0.25}
## 每科卷子出几道题
const EXAM_Q := {"期末":3, "中考":4, "高考":5}
## 第一排最容易被发现，也最听得进去
const ROW_CATCH := [1.6, 1.1, 0.9, 0.7]
const ROW_FOCUS := [1.12, 1.05, 1.0, 0.92]
const SMALL_LINES := ["下课去操场跳绳吧！","你带橡皮了吗？借我用用","我家养了只小狗，叫豆豆","今天中午吃什么呀？",
	"我们玩老鹰捉小鸡吧","你会背乘法口诀了吗？","我新买的自动铅笔，好看吧","放学你妈妈来接你吗？"]
const LINES := ["你看昨天那集了吗？","下节课要小测，你复习了吗？","放学一起去小卖部？","借我抄一下数学作业呗",
	"听说下周要开运动会","这次月考你考了多少？","你那橡皮能借我用一下吗","食堂今天中午有烩菜"]

const Course := preload("res://脚本/小学课程.gd")
const HighCourse := preload("res://脚本/高中课程.gd")
var starts := Story.PERIODS
var duration := Story.PERIOD_HOURS

func subjects() -> Array:
	return Story.subjects(story(),life.day.date) if small else Story.SUBJECTS

func primary_course(p:int) -> String:
	if exam != "" and p >= 0 and p < subjects().size(): return sub_label(subjects()[p])
	return Course.course(life.schoolday.grade(),life.day.date,p)

var life: Control  # 人生.gd
var small := false         # 小学课堂
var high := false          # 高中现有真实教室
var stages: Array = ["初中","初三复读"]
var half := 4.0            # 教室半宽
var mid := -6.0            # 讲台、黑板正对的那一排
var depth := 12.5          # 教室进深
var room := Node3D.new()
var ui := Control.new()
var _bold := Look.bold()
var mates: Array = []      # [Actor, 档案, 座位号]
var _coming: Array = []    # 还没做齐的全班，做齐了才放进 mates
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
var _topic_index := 0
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
var _rng := RandomNumberGenerator.new()
var _route: Array[Vector3] = []  # 老师要走过的点
var _teacher_pos := Vector3.ZERO
var _phase := 0.0
var exam := ""             # 今天是考场：期末、中考
var _exam_date := -1
var exam_q := 0            # 这一科答到第几题
var exam_right := 0
var exam_cheat := false
var papers: Array[MeshInstance3D] = []  # 课桌上的卷子
var stacks: Array[MeshInstance3D] = []  # 讲台上的作业本
var head: Actor            # 班主任
var head_spot: StaticBody3D
var head_info := {}
var _head_t := 0.0         # 班主任在后门还待多久
var _head_in := false      # 课间进了教室
var _head_talked := -1
var _rise_t := 0.0         # 起立
var _opener := ""
var note: MeshInstance3D   # 飞过去的纸条
var _note_busy := false
var chart: Label3D         # 后墙上的座位表
var _chart_paper: MeshInstance3D
var _crush_near := false
var _caught_day := -1
var growth_extra := Extra.new()

func setup(owner_life: Control, primary := false, senior := false) -> void:
	life = owner_life
	small = primary
	high = senior
	if small:
		stages = ["小学"]
		starts = Course.START.map(func(t): return t/60.0)
		duration = 40.0/60
	room.transform = ROOM
	if high:
		stages=["高中","高三复读"]
		half=5.5;depth=12.46;mid=-depth/2.0
		room.transform=Transform3D(Basis(Vector3.UP,PI),Vector3(209.5,3.695,80.3))
		starts=[8.0,8.92,9.83,10.75,14.0,14.92,19.0,19.92]
	room.name = "人生教室"
	add_child(room)
	if high:
		_board=Label3D.new();_board.font=FONT;_board.font_size=48;_board.pixel_size=.006;_board.outline_size=2
		_board.position=Vector3(-half+.22,1.78,mid);_board.rotation.y=PI/2;_board.set_meta("原文","");room.add_child(_board)
		_sign=Label3D.new();_sign.font=FONT;_sign.font_size=36;_sign.pixel_size=.004;_sign.position=Vector3(-4.35,2.34,.19);_sign.set_meta("原文","");room.add_child(_sign)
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
		if not high: growth_extra.clear()
		if seated: stand_up()
		_dismiss()
		_built_for = ""
		if teacher:
			teacher.queue_free()
			teacher = null
		if head: _head_leave()
		return
	var s := story()
	if s.mates.is_empty() or (not small and not high and s.mates.size()==49) or (high and s.mates.size()!=31):
		var rng := RandomNumberGenerator.new()
		rng.seed = s.seed + 12
		Story.new_class(s, rng, not small,31 if high else 17)
	if small: life.schoolday.roster()
	if not high: growth_extra.setup(self)
	# 初中按班主任排的座位坐；小学和老存档坐中间或后排，看得见前面的同学
	my_seat = posmod(int(s.seat), seats.size()) if s.has("seat") and not small else 6 + posmod(s.seed, seats.size() - 6)
	if small: my_seat = 10 + posmod(s.seed,40)
	seat_spot.position = seats[my_seat] + (Vector3(0,.81,0) if small else Vector3.ZERO)
	_rng.randomize()
	_make_props()
	_update_chart()
	var key: String = s.mates[0].n + str(s.seed) + str(room.position) + str(my_seat)
	if key != _built_for:
		_dismiss()
		_built_for = key

func _make_seats() -> void:
	# 每排 3 张课桌，每张两个座位，学生面朝黑板（教室局部 -X）。最多坐 4 排
	seats.clear()
	if small:
		for row in 5:
			for col in 5:
				for side in [-1,1]:
					seats.append(Vector3(-half+3.06+row*1.3,0,mid+(col-2)*2.02+side*.34))
		return
	if high:
		for row in floori((2*half-3.6)/1.12):
			for col in 4:
				for side in [-1,1]:seats.append(Vector3(-half+3.25+row*1.12,0,mid+(col-1.5)*2.35+side*.325))
		return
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
	if small or high: return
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
					if label.text.begins_with("观沧海"):
						_board = label
						_board.set_meta("原文", label.text)

## 现在第几节课，没在上课返回 -1
func period_at(hour: float) -> int:
	if small:
		for i in Course.START.size():
			var minute := floori(hour*60+.000001)
			if minute >= Course.START[i] and minute < Course.START[i]+40: return i
		return -1
	for i in starts.size():
		if hour >= starts[i] and hour < starts[i] + duration: return i
	return -1

func _next_period() -> int:
	for i in starts.size():
		if starts[i] > life.day.hour: return i
	return -1

func subject_of(p: int) -> String:
	if small: return Story.skill_of(story(),primary_course(p))
	if exam != "" and p >= 0 and p < subjects().size(): return subjects()[p]
	var weekday: int = Time.get_date_dict_from_unix_time(life.day.date * 86400).weekday
	return subjects()[(p + weekday * 2) % subjects().size()]

## 这节实际上的课：小学叫科学、道德与法治，初中按年级分成物理、化学、历史……
func course_of(p: int) -> String:
	var sub := subject_of(p)
	if small: return primary_course(p)
	return Story.course_of(story(), sub, life.now(), p + life.day.date)

func _teacher_for(course: String) -> Dictionary:
	var t := Story.teacher_of(story(), course)
	if not t.is_empty(): return t
	return {"n":"王老师","sub":course,"t":1,"f":50,"s":"女"}

func school_time() -> bool:
	var h: float = life.day.hour
	return Story.school_day(life.day.date) and h >= 7.3 and h < (17.5 if small else (21.0 if high and exam=="" else 16.3))

func inside() -> bool:
	if not enabled: return false
	var p := room.to_local(life.player.global_position)
	return absf(p.x) < half and p.z < 0.3 and p.z > -depth and absf(p.y) < 2

func near() -> bool:
	return enabled and life.world.in_city and room.global_position.distance_to(life.player.global_position) < 90

## 导航到教室门口
func guide() -> void:
	if small and life.commute.lead(): return  # 离学校远，先去坐车
	var atlas: Control = life.hud.atlas
	var door := room.to_global(Vector3(-4.35,0,0.65) if high else Vector3(half - 1.2, 0, -0.5))
	atlas.navigate(atlas._city + atlas.flat(life.world.city.to_local(door)), class_title())

# ---------------------------------------------------------------- 人

func _dismiss() -> void:
	for m in mates + _coming: m[0].queue_free()
	mates.clear()
	_coming.clear()

## 把全班摆出来。一次做完要卡一秒多，所以每帧只做几毫秒，做齐了再一起露面，返回真
func _build() -> bool:
	var began := Time.get_ticks_usec()
	var s := story()
	var k: float = Story.height(s, life.now()) / 1.7
	var free := _free_seats()
	var count := mini(s.mates.size(), free.size())
	while _coming.size() < count:
		var i := _coming.size()
		var info: Dictionary = s.mates[i]
		var a := Actor.new()
		var rng := a.classmate(info, "" if small else ("高中" if high else "初中"))
		a.gear = false
		a.hide()
		room.add_child(a)
		a.scale = Vector3.ONE * k * rng.randf_range(0.94, 1.06)
		var spot := Spot.make(a, Vector3(0, 0, 0), Vector3(0.55, 1.6, 0.55), "和%s聊天" % info.n, _chat.bind(i))
		spot.collision_layer = 0
		_coming.append([a, info, free[i], spot, rng.randf()])
		if Time.get_ticks_usec() - began > 4000 and _coming.size() < count: return false
	mates = _coming
	_coming = []
	Npc.class_roster(life.player.life,s,String(get_parent().name),life.day.date)
	_seat_all()
	_update_chart()
	return true

## 除了自己的座位，同学按顺序坐
func _free_seats() -> Array:
	var free := []
	for i in seats.size():
		if i != my_seat: free.append(i)
	return free

func _seat_all() -> void:
	_crush_near = false
	for m in mates:
		var a: Actor = m[0]
		var at: Vector3 = seats[m[2]]
		a.position = Vector3(at.x, 0.47 - 0.83 * a.scale.y, at.z)
		a.sit(PI / 2, 0.0)
		m[3].collision_layer = 0

## 起立：全班站在座位边上，班长喊口令
func _stand_all() -> void:
	for m in mates:
		var a: Actor = m[0]
		var at: Vector3 = seats[m[2]]
		a.position = Vector3(at.x + 0.12, 0.0, at.z)
		a.pose(PI / 2, 0, 0, false, false)

## 同桌：同一张课桌另一边的人
func deskmate() -> Array:
	for m in mates:
		if m[2] == (my_seat ^ 1): return m
	return []

## 喜欢的那个人，要在这个班里才算
func crush_mate() -> Array:
	var c: Dictionary = story().get("crush", {})
	if small or c.is_empty() or c.st == "分手": return []
	for m in mates:
		if m[1].n == c.n: return m
	return []

## 下课了：一半人站起来在过道里说话，可以过去聊天；在一起的那个人会走到你桌边
func _recess() -> void:
	for m in mates:
		var a: Actor = m[0]
		var at: Vector3 = seats[m[2]]
		if small and life.schoolday.recess() in ["课间操","户外"]:
			var i:int=m[2]
			var pos:=Vector3(-13+(i%10)*1.65,.14,2+(i/10)*1.9)
			if life.schoolday.recess()=="户外":
				pos=Vector3(-34+(i%10)*3.3,.14,7.5+(i/10)*2.4)
			a.global_position=get_parent().to_global(pos)
			a.pose(0 if life.schoolday.recess()=="课间操" else m[4]*TAU,0,0,false,false)
		elif small and m[2]%2==0 and m[4]<.65:
			a.position=at+Vector3(0,0,-.67)
			a.pose(PI,0,0,false,false)
		elif not small and m[4] < 0.5:
			a.position = Vector3(at.x + 0.45, 0.0, at.z + (0.95 if at.z < mid else -0.95))
			a.pose(randf() * TAU, 0, 0, false, false)
		else:
			a.position = Vector3(at.x, 0.47 - 0.83 * a.scale.y, at.z)
			a.sit(PI / 2, 0.15)
		m[3].collision_layer = 2
	var love := crush_mate()
	if not love.is_empty() and Story.dating(story()) and _rng.randf() < 0.7:
		var mine: Vector3 = seats[my_seat]
		var a: Actor = love[0]
		a.position = Vector3(mine.x + 0.35, 0.0, mine.z + (0.75 if mine.z < mid else -0.75))
		var to := mine - a.position
		a.pose(atan2(-to.x, -to.z), 0, 0, false, false)
		_crush_near = true

func _chat(i: int) -> void:
	var m: Array = mates[i]
	var info: Dictionary = m[1]
	var pf:=Npc.mate(life.player.life,story(),info,String(get_parent().name),life.day.date)
	if not pf.is_empty():Npc.encounter(life.player.life,pf,life.day.date,String(get_parent().name),"课间聊天","同学")
	if high and life.promise.chat(m,pf):return
	if small:
		_face(m,life.player.global_position)
		life.schoolday.talk(info)
		return
	var s := story()
	if not high: growth_extra.chat(info)
	if _chatted.has(i):
		life.hud.say("%s：快上课了，回头再聊" % info.n)
		return
	_chatted[i] = true
	if not high and not Growth.once(s,life.day.date,"初中聊天:"+str(info.k)):
		life.hud.say("%s：回头再一起聊。"%info.n)
		return
	info.f = clampi(info.f + 4 + int(s.skills["社交"] / 25), 0, 100)
	s.skills["社交"] = minf(100, s.skills["社交"] + 0.3)
	life.player.life.change(5, 4)
	_face(m, life.player.global_position)
	var c: Dictionary = s.get("crush", {})
	if not small and c.get("n", "") == info.n and c.st != "分手":
		life.player.life.change(5, 6)
		var words := "%s冲你笑了笑，你们说着说着都不说话了" % info.n if c.st == "在一起" else "你和%s说了几句话，心怦怦直跳" % info.n
		life.hud.say(words, 4)
		if c.st == "在一起" and _head_in and _caught_day != life.day.date: _caught_dating()
		return
	# 很要好的异性同学：说着说着就动了心
	if not small and info.s != s.sex and info.f >= 75 and Story.age(s, life.now()) >= 12.5 and (c.is_empty() or c.st == "分手"):
		s.crush = {"n":info.n, "st":"暗恋", "d":life.day.date}
		Story.remember(s, life.day.date, "心里悄悄喜欢上了%s" % info.n)
		life.hud.say("%s笑起来真好看……你突然有点不敢看%s的眼睛了" % [info.n, "她" if info.s == "女" else "他"], 5)
		return
	var lines: Array = SMALL_LINES if small else LINES
	var line: String = lines[(i + life.day.date) % lines.size()]
	var close := "（你们越来越熟了）" if info.f >= 70 else ""
	if not pf.is_empty() and info.f>=70:line+="　"+Npc.personal_line(life.player.life,pf,life.day.date)
	life.hud.say("%s：%s%s" % [info.n, line, close], 4)

## 让一个同学转过身看着某处
func _face(m: Array, target: Vector3) -> void:
	var a: Actor = m[0]
	var to := room.to_local(target) - a.position
	if a.position.y < -0.05: a.sit(atan2(-to.x, -to.z), 0.05)
	else: a.pose(atan2(-to.x, -to.z), 0, 0, false, false)

func _person(info: Dictionary) -> Actor:
	var rng := RandomNumberGenerator.new()
	rng.seed = info.n.hash()
	var a := Actor.new()
	a.coat = [Color("6b4e3d"), Color("3f5163"), Color("7d3f4f"), Color("4f6b4a")][rng.randi_range(0, 3)]
	if small: a.coat = Color.from_hsv(info.get("tone",.5),.55,.62)
	a.long_hair = info.get("s", "女") == "女"
	a.hair = Color("1f1a1c") if rng.randf() < 0.7 else Color("6a6460")
	a.gear = false
	var tag: int = absi(info.n.hash())
	a.grown(["小学老师", "大学老师", "公务员"][tag / 7 % 3] if a.long_hair else ["中学老师", "公务员", "事业单位职员"][tag / 7 % 3], a.long_hair, tag, 28 + tag / 5 % 26)
	room.add_child(a)
	return a

func _make_teacher(info: Dictionary) -> void:
	if teacher: teacher.queue_free()
	teacher = _person(info)
	_teacher_pos = Vector3(-half + 1.15, 0, mid)
	_route.clear()
	teacher.position = _teacher_pos
	teacher.pose(-PI / 2, 0, 0, false, false)
	teacher_info = info
	Npc.teacher(life.player.life,story(),info,String(get_parent().name),life.day.date)

# ---------------------------------------------------------------- 班主任

func _ensure_head() -> void:
	var info := Story.head_teacher(story())
	if info.is_empty(): return
	if head == null or head_info.get("n") != info.n:
		if head: head.queue_free()
		head = _person(info)
		head_spot = Spot.make(head, Vector3.ZERO, Vector3(0.6, 1.8, 0.6), "", _talk_head)
		head.hide()
		head_spot.collision_layer = 0
	head_info = info
	head_spot.label = "和班主任%s说话" % info.n

func head_watching() -> bool:
	return head != null and head.visible and not _head_in

## 上课时在后门窗户外面站一会儿，往里看
func _head_peek(sec: float) -> void:
	_ensure_head()
	if head == null or teacher_info.get("n") == head_info.n: return
	head.show()
	_head_in = false
	_head_t = sec
	head.position = Vector3(half - 1.15, 0, 0.45)
	head.pose(0, 0, 0, false, false)
	head_spot.collision_layer = 0

## 课间从后门进来，站在教室后头
func _head_enter() -> void:
	_ensure_head()
	if head == null: return
	head.show()
	_head_in = true
	_head_t = 0.0
	head.position = Vector3(half - 1.0, 0, -1.3)
	head.pose(PI / 2, 0, 0, false, false)
	head_spot.collision_layer = 2

func _head_leave() -> void:
	if head == null: return
	head.hide()
	_head_in = false
	_head_t = 0.0
	head_spot.collision_layer = 0

func _talk_head() -> void:
	var s := story()
	var t := head_info
	var pf:=Npc.teacher(life.player.life,s,t,String(get_parent().name),life.day.date)
	if not pf.is_empty():Npc.encounter(life.player.life,pf,life.day.date,String(get_parent().name),"班主任谈话","学生")
	head.reach(1, Vector3(0.3, 1.32, -0.4))  # 边说边比划
	var r: Dictionary = s.get("result", {})
	var c: Dictionary = s.get("crush", {})
	var line := "好好学，有什么难处跟我说"
	if s.warn >= 2: line = "最近上课老开小差，再这样我可要给你家里打电话了"
	elif not c.is_empty() and c.st == "在一起": line = "听说你跟%s走得挺近？这个年纪，心思要放在学习上" % c.n
	elif s.get("rebel", 0.0) >= 55: line = "我知道你心里有不服气，有话可以跟我说，别跟家里硬顶"
	elif r.get("kind", "") == "期末" and r.get("rank", 99) <= 5: line = "这回考了第 %d 名，别骄傲，保持住" % r.rank
	elif r.get("kind", "") == "期末" and r.get("rank", 0) > r.get("n", 18) * 0.7: line = "这回第 %d 名，哪科拉了分自己心里要有数" % r.rank
	elif s.get("post", "") != "": line = "%s的事你多操心，大家都看着你呢" % s.post
	if _head_talked != life.day.date:
		_head_talked = life.day.date
		t.f = clampi(t.f + 2, 0, 100)
		s.rebel = maxf(0, s.get("rebel", 0.0) - 1.5)
	life.hud.say("班主任%s：%s" % [t.n, line], 5)

## 早恋被班主任撞见：叫到办公室，叫家长
func _caught_dating() -> void:
	_caught_day = life.day.date
	var words := Story.caught_dating(story(), life.day.date, _rng)
	if _head_in and head:
		var love := crush_mate()
		if not love.is_empty(): head.reach(1, Vector3(0.25, 1.4, -0.55))  # 指着你们俩
	_warn("班主任%s把你和%s叫到了办公室。%s" % [head_info.get("n", ""), story().crush.n, words.split("。")[-1]])

# ---------------------------------------------------------------- 卷子、作业本、座位表

func _make_props() -> void:
	if not papers.is_empty(): return
	var white := StandardMaterial3D.new()
	white.albedo_color = Color("f4f1e6")
	white.roughness = 0.95
	for i in seats.size():
		var sheet := MeshInstance3D.new()
		var m := BoxMesh.new()
		m.size = Vector3(0.21, 0.003, 0.29)
		m.material = white
		sheet.mesh = m
		room.add_child(sheet)
		sheet.hide()
		papers.append(sheet)
	var covers := [Color("3d6fb0"), Color("c0453b"), Color("3f8a55"), Color("d0a03a"), Color("7a4f9a")]
	for i in 5:
		var pile := MeshInstance3D.new()
		var m := BoxMesh.new()
		m.size = Vector3(0.2, 0.16, 0.27)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = covers[i]
		mat.roughness = 0.9
		m.material = mat
		pile.mesh = m
		room.add_child(pile)
		pile.hide()
		stacks.append(pile)
	note = MeshInstance3D.new()
	var nm := BoxMesh.new()
	nm.size = Vector3(0.06, 0.012, 0.045)
	nm.material = white
	note.mesh = nm
	room.add_child(note)
	note.hide()
	_chart_paper = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.5, 0.95)
	q.material = white
	_chart_paper.mesh = q
	room.add_child(_chart_paper)
	chart = Label3D.new()
	chart.font = FONT
	chart.font_size = 40
	chart.pixel_size = .0009 if small else .0021
	chart.modulate = Color("2a2a2a")
	chart.outline_size = 0
	chart.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	room.add_child(chart)

## 课桌上的卷子跟着座位摆
func _lay_papers(on: bool) -> void:
	for i in papers.size():
		var at := seats[i] if i < seats.size() else Vector3.ZERO
		papers[i].position = Vector3(at.x - 0.62, 0.785, at.z)
		papers[i].visible = on and i < seats.size() and (i == my_seat or mates.any(func(m): return m[2] == i))

## 讲台上一摞摞作业本：今天留了几科就摞几摞
func _lay_stacks() -> void:
	var hw: Array = story().get("hw", [])
	var today: bool = int(story().get("hw_day", -1)) == life.day.date
	for i in stacks.size():
		var on: bool = today and i < hw.size() and school_time()
		if on and not stacks[i].visible:
			stacks[i].position = Vector3(-half + 1.25, 1.6, mid - 0.8 + i * 0.32)
			create_tween().tween_property(stacks[i], "position:y", 1.05 + 0.08, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		stacks[i].visible = on

## 后墙边贴的座位表和班委名单
func _update_chart() -> void:
	if chart == null: return
	var s := story()
	var at := Vector3(half - 3.3, 1.45, -0.09)
	_chart_paper.position = at + Vector3(0, 0, -0.004)
	_chart_paper.rotation.y = PI
	chart.position = at + Vector3(0, 0, -0.008)
	chart.rotation.y = PI
	var names := {}
	names[my_seat] = s.name
	var free := _free_seats()
	for i in mini(s.mates.size(), free.size()): names[free[i]] = s.mates[i].n
	var text := "%s　座位表\n讲　台\n" % class_title()
	var width := 10 if small else (8 if high else 6)
	for row in seats.size() / width:
		var line := "第%d排 " % (row + 1)
		for i in width:
			line += String(names.get(row * width + i, "　　")).substr(0, 3).rpad(3, "　") + ("　" if i % 2 == 1 else "")
		text += line + "\n"
	if not small and not s.mates.is_empty():
		var posts := []
		for i in 3:
			var post: String = ["班长","学习委员","体育委员"][i]
			posts.append("%s %s" % [post, s.name if s.get("post", "") == post else s.mates[posmod(s.seed + i * 5, s.mates.size())].n])
		var mine: String = s.get("post", "")
		if mine.ends_with("课代表"): posts.append("%s %s" % [mine, s.name])
		text += "班委　" + "　".join(posts)
	chart.text = text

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
	elif exam != "": life.hud.say("今天%s，空格等到开考" % exam, 3)
	else: life.hud.say("还没上课，空格等到上课铃", 3)

func _camera() -> void:
	var p: Player = life.player
	var k: float = Story.height(story(), life.now()) / 1.7
	var up := standing or _rise_t > 0
	var eye := (0.47 + 0.72 * k) if not up else 1.55 * k
	if mode == "睡觉" and not up: eye -= 0.3 * k
	p.cam.position = Vector3(0, eye, 0)
	var down := -0.5 if mode == "玩手机" or mode == "睡觉" else (-0.38 if exam != "" and period >= 0 and not up else 0.0)
	if small and mode in ["记笔记","画画","课外书"]: down = -.6
	p.look_to(_yaw + _look.x + (1.15 if mode == "看窗外" else (-.8 if mode == "聊天" else 0.0)), -0.06 + _look.y + down)

func stand_up() -> void:
	if not seated: return
	seated = false
	if small: life.schoolday.clear_pose()
	standing = false
	question = {}
	ui.hide()
	var p: Player = life.player
	var at: Vector3 = seats[my_seat]
	p.global_position = room.to_global(Vector3(at.x + 0.6, 0.05, at.z + (0.95 if at.z < mid else -0.95)))
	if small or high:
		var aisle := 1.0 if my_seat%2==1 else -1.0
		p.global_position = room.to_global(at+Vector3(0,.06,.67*aisle))
	p.locked = false
	p.look_to(_yaw, 0)
	seat_spot.collision_layer = 2 if enabled else 0
	if period >= 0 and life.active() and story().alive:
		_warn(("考到一半离开了考场，%s记下了你的名字" if exam != "" else "逃课被%s抓了个正着") % teacher_info.get("n", "老师"))

func _warn(words: String) -> void:
	var s := story()
	s.warn += 1
	if teacher_info: teacher_info.f = clampi(teacher_info.f - 6, 0, 100)
	life.player.life.change(5, -8)
	# 叛逆的时候忍不住顶嘴
	if not small and s.get("rebel", 0.0) >= 55 and _rng.randf() < 0.35:
		words += "　·　你顶了一句嘴，老师脸都青了"
		s.rebel = minf(100, s.rebel + 2)
		if teacher_info: teacher_info.f = clampi(teacher_info.f - 4, 0, 100)
	if s.warn >= 3:
		s.warn = 0
		var more := "" if small else Story.punish(s, life.day.date)
		Story.remember(s, life.day.date, "上课%s，被叫了家长" % words.substr(0, 8))
		words += "　·　被叫了家长" + more
	_tell(words)

func _tell(words: String) -> void:
	_say = words
	_say_t = 4.0
	life.hud.say(words, 4)

# ---------------------------------------------------------------- 按键

func key(code: int) -> bool:
	if not seated: return false
	if small and code in [KEY_W,KEY_A,KEY_S,KEY_D]:
		stand_up()
		return true
	if not question.is_empty() and question.get("me", false) and code in [KEY_1, KEY_2, KEY_3]:
		_answer(code - KEY_1)
		return true
	if small and exam == "":
		if period < 0 and life.schoolday.reading(self,code): return true
		if code in [KEY_7,KEY_8,KEY_9,KEY_0]:
			_set_mode({KEY_7:"画画",KEY_8:"聊天",KEY_9:"看窗外",KEY_0:"课外书"}[code])
			if mode == "聊天" and not deskmate().is_empty():
				var mate:Dictionary=deskmate()[1]
				life.schoolday.bond(mate,"悄悄话")
				_tell(mate.n+"：下课一起去"+mate.interest+"社看看？")
			return true
	match code:
		KEY_1: _set_mode("听讲")
		KEY_2: _raise()
		KEY_3: _set_mode("走神")
		KEY_4: _set_mode("睡觉")
		KEY_5:
			if small and exam!="": _tell("考试期间请独立完成试卷")
			elif small: _set_mode("记笔记")
			elif phone_taken: _tell("手机被没收了，放学才还")
			elif exam != "" and period >= 0: _tell("考场里不许碰手机，被看见就按作弊算")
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
	_look.x = clampf(_look.x - turn.x, -1.95, 1.95)  # 能扭头看到后门窗外
	_look.y = clampf(_look.y - turn.y, -0.6, 0.5)
	_camera()

func _set_mode(m: String) -> void:
	if standing:
		_tell("还在罚站呢")
		return
	if mode != m:
		if m in ["记笔记", "画画"]: Foley.play(life.player, Foley.PENCIL, -12.0)
		elif m == "课外书": Foley.play(life.player, Foley.PAPER)
	mode = m
	_camera()

func _raise() -> void:
	if standing or period < 0: return
	if exam != "":
		_tell("%s：考试期间不许说话，有事举手——哦，那你说吧？……没事就好好答" % teacher_info.get("n", "监考老师"))
		return
	mode = "听讲"
	hand_t = 4.0
	if small and question.is_empty() and _ask_t>0: _ask()
	_camera()

## 传纸条：喜欢的人在班里就传给那个人，不然传给同桌。纸条真的从桌上飞过去
func _note() -> void:
	if period < 0 or standing or _note_busy: return
	if exam != "":
		_peek()
		return
	var target := crush_mate()
	var love := not target.is_empty()
	if not love: target = deskmate()
	if target.is_empty():
		for m in mates:
			if target.is_empty() or seats[m[2]].distance_to(seats[my_seat]) < seats[target[2]].distance_to(seats[my_seat]): target = m
	if target.is_empty(): return
	var watched := _teacher_state != "板书" or head_watching()
	var caught := watched and _rng.randf() < (0.5 if head_watching() else 0.35)
	var from: Vector3 = seats[my_seat] + Vector3(-0.5, 0.8, 0)
	var to: Vector3 = seats[target[2]] + Vector3(-0.5, 0.8, 0)
	if caught and teacher: to = _teacher_pos + Vector3(0.3, 1.1, 0)
	note.position = from
	note.show()
	_note_busy = true
	Foley.play(note, Foley.PAPER, -11.0)
	var tw := create_tween()
	tw.tween_method(_note_at.bind(from, to), 0.0, 1.0, 1.0)
	tw.tween_callback(_note_done.bind(target, love, caught))

func _note_at(t: float, from: Vector3, to: Vector3) -> void:
	note.position = from.lerp(to, t) + Vector3.UP * sin(t * PI) * 0.3
	note.rotation.y = t * 7.0

func _note_done(target: Array, love: bool, caught: bool) -> void:
	note.hide()
	_note_busy = false
	var s := story()
	var info: Dictionary = target[1]
	if caught:
		if teacher: teacher.reach(1, Vector3(0.2, 1.45, -0.45))  # 举着纸条
		if love and Story.dating(s):
			_caught_dating()
		elif love:
			_warn("纸条被%s截住了，当着全班念了出来，你的脸红到了耳根" % teacher_info.n)
		else:
			_warn("传纸条被%s发现了" % teacher_info.n)
		return
	_face(target, life.player.global_position)
	var c: Dictionary = s.get("crush", {})
	if love and c.st == "暗恋":
		if Story.confess(s, life.day.date, 0.6):
			info.f = clampi(info.f + 8, 0, 100)
			life.player.life.change(5, 15)
			_tell("%s回过头看了你一眼，传回来一张纸条：「好。」" % info.n)
		else:
			life.player.life.change(5, -8)
			_tell("%s把纸条夹进了书里，一直没回" % info.n)
		return
	info.f = clampi(info.f + (3 if love else 5), 0, 100)
	life.player.life.change(5, 6 if love else 2)
	_tell(("你和%s传了一节课的纸条" if love else "你给%s传了张纸条，%s偷偷笑了") % ([info.n] if love else [info.n, "她" if info.s == "女" else "他"]))

## 考场上偷看同桌的卷子：可能瞄到答案，也可能被监考抓住
func _peek() -> void:
	if question.is_empty() or not question.get("exam", false): return
	if _rng.randf() < (0.3 if exam == "期末" else 0.45):
		exam_cheat = true
		question = {}
		_warn("%s：%s，眼睛往哪儿看？这科卷子收了，按作弊算" % [teacher_info.get("n", "监考老师"), story().name])
		return
	var dm := deskmate()
	var lv := Story.mate_level(dm[1], life.day.date) / 100.0 if not dm.is_empty() else 0.4
	var pick: int = question.answer if _rng.randf() < lv else (question.answer + 1 + _rng.randi_range(0, 1)) % 3
	_tell("你斜着眼瞄到%s选的是「%s」" % [dm[1].n if not dm.is_empty() else "旁边的人", question.options[pick]])

## 空格：认真上完这节，考试就交卷；下课时等到下一节
func _finish() -> void:
	var h: float = life.day.hour
	if period < 0:
		if small and life.schoolday.recess() == "放学":
			stand_up()
			return
		for i in starts.size():
			if exam != "" and i >= subjects().size(): break
			if starts[i] > h:
				life.day.advance_time(starts[i] - h + 0.01)
				return
		_tell("今天的%s都完了" % ("考试" if exam != "" else "课"))
		return
	var left: float = starts[period] + duration - h
	if exam == "" and mode in ["听讲","记笔记"] and not standing: _study(left * (72.0 if mode=="记笔记" else 60.0))
	if exam != "": question = {}
	life.day.advance_time(left + 0.005)

# ---------------------------------------------------------------- 上课

func _process(dt: float) -> void:
	if not enabled or get_tree().paused: return
	if not high: growth_extra.tick(dt)
	var close := near()
	var h: float = life.day.hour
	if _exam_date != life.day.date:
		_exam_date = life.day.date
		exam = Story.exam_kind(story(), life.day.date)
		exam_q = 0
		exam_right = 0
		exam_cheat = false
	var now_period := period_at(h) if Story.school_day(life.day.date) else -1
	if exam != "" and now_period >= subjects().size(): now_period = -1  # 考完就放学
	if now_period != period:
		_bell(period, now_period)
		period = now_period
	if close and school_time() and mates.is_empty():
		if _build() and small and period<0: _recess()
	var present := school_time()
	for m in mates:
		var away:bool=small and life.schoolday.sites.peer.get("k",-1)==m[1].k
		if not small and not high and is_instance_valid(growth_extra.peer_actor) and growth_extra.peer.get("k",-1)==m[1].k: away=true
		m[0].visible=present and not away
		m[3].collision_layer=2 if present and period<0 and not away else 0
	if teacher: teacher.visible = period >= 0
	if head and head.visible:
		if not school_time(): _head_leave()
		elif not _head_in:
			_head_t -= dt
			if _head_t <= 0: _head_leave()
	elif close and head and period >= 0 and exam == "" and _rng.randf() < dt * 0.012:
		_head_peek(_rng.randf_range(5.0, 9.0))
	if _rise_t > 0:
		_rise_t -= dt
		if _rise_t <= 0:
			if not mates.is_empty(): _seat_all()
			if seated or close: _tell("%s：%s" % [teacher_info.get("n", "老师"), _opener])
	if seated:
		if small: life.schoolday.pose(self,dt)
		_camera()
		if period >= 0: _lesson(dt)
		if not school_time() and h >= (17.5 if small else (21.0 if high and exam=="" else 16.3)): stand_up()
	elif close and period >= 0: _lesson(dt)
	if period < 0 and _head_in and _crush_near and Story.dating(story()) and _caught_day != life.day.date and _rng.randf() < dt * 0.2:
		_caught_dating()
	if close and papers.size() > 0 and not stacks.is_empty(): _lay_stacks()
	if _say_t > 0: _say_t -= dt
	if ui.visible: ui.queue_redraw()

func _bell(old: int, now_period: int) -> void:
	var s := story()
	if old >= 0:
		_rise_t = 0.0
		if exam != "": _hand_paper(old)
		elif not small or course_of(old) in ["语文","数学","英语"]:
			var course := course_of(old)
			if Story.assign_hw(s, course, life.day.date):
				life.home_scenes.refresh()
			if (seated or near()) and course in s.hw:
				var words: String = HW_WORDS[(old + life.day.date) % HW_WORDS.size()]
				if words.contains("%d"): words = words % (12 + (old * 7 + life.day.date) % 60)
				life.hud.say("%s：今天的%s作业，%s" % [teacher_info.get("n", "老师"), course, words], 3)
		if attended == old:
			s.class_today += 1
			attended = -1
		standing = false
		question = {}
		_chatted.clear()
		if near() and exam == "": life.hud.say("下课铃响了" + ("　·　放学了" if old == starts.size() - 1 else ""), 3)
		if not mates.is_empty(): _recess()
		if teacher:
			teacher.queue_free()
			teacher = null
		if old == starts.size() - 1: phone_taken = false
		if head and not _head_in: _head_leave()
		if not small and exam == "" and school_time() and _rng.randf() < 0.45: _head_enter()
	if now_period >= 0:
		question={}
		mode="听讲"
		if head: _head_leave()
		# 早上第一次打铃时交作业，昨晚没写完的被点名
		var missed := Story.hand_in(s, life.day.date)
		if not missed.is_empty():
			life.player.life.change(5, -5)
			if seated or near(): _tell("%s作业没交，被老师当着全班点了名" % "、".join(missed))
		if exam != "":
			_start_exam(now_period)
		else:
			var course := course_of(now_period)
			_make_teacher(_teacher_for(course))
			var topics: Array = [Course.lesson(course,life.schoolday.grade(),life.day.date)[0]] if small else ([HighCourse.topic(course,life.day.date+now_period)] if high else COURSE_TOPICS.get(course, TOPICS[subject_of(now_period)]))
			if _board: _board.text = "%s\n%s" % [course, topics[(now_period + life.day.date) % topics.size()]]
			_teacher_state = "讲课"
			_teacher_t = 5.0
			_topic_index = 0
			_ask_t = randf_range(8, 14)
			_opener = OPENERS[Story.TEACHER_TYPES[teacher_info.get("t", 1)]]
			# 上课铃：全班起立，班长喊口令
			if not mates.is_empty():
				_stand_all()
				_rise_t = 1.6
				var cry := "你喊：「起立！」全班：「老师好——」" if s.get("post", "") == "班长" else "班长：「起立！」全班：「老师好——」"
				if seated or near(): life.hud.say(cry, 2)
			if near() and not seated: life.hud.say("上课铃响了，第 %d 节%s课" % [now_period + 1, course], 3)
		if not mates.is_empty() and _rise_t <= 0: _seat_all()
		if seated: attended = now_period
	elif _board and exam == "":
		_board.text = "值日生：%s\n%s" % [s.mates[life.day.date % s.mates.size()].n, "下节课  " + course_of(_next_period())] if _next_period() >= 0 else "放学了"
	_lay_papers(exam != "" and now_period >= 0)

## 开考：老师换成监考，黑板写上科目，每张桌上一份卷子
func _start_exam(p: int) -> void:
	var s := story()
	var sub: String = subjects()[p]
	var t: Dictionary = s.teachers[(p + 2) % s.teachers.size()] if not s.teachers.is_empty() else {"n":"监考老师","t":0}
	if exam in ["中考","高考"]: t = {"n":"监考老师", "t":0, "s":"男" if p % 2 else "女", "f":50}
	_make_teacher(t)
	_teacher_state = "讲课"
	_teacher_t = 4.0
	exam_q = 0
	exam_right = 0
	exam_cheat = false
	question = {}
	var name := sub_label(sub) if small else sub
	if _board: _board.text = (exam+"　第 07 考场\n%s　%s" if exam in ["中考","高考"] else "期末考试\n%s　%s") % [name, "%d:%02d 开考" % [int(starts[p]), roundi(fmod(starts[p], 1.0) * 60)]]
	if seated or near(): _tell("%s：开始答题。把书包放到前面去，别交头接耳" % t.n)

## 收卷：按答对几题算这一科的分
func _hand_paper(old: int) -> void:
	var s := story()
	var sub: String = subjects()[old]
	var full := 150 if exam in ["中考","高考"] else 100
	if s.get("paper", {}).get("day", -1) != life.day.date: s.paper = {"day":life.day.date, "subs":{}}
	if attended == old:
		s.paper.subs[sub] = -2 if exam_cheat else Story.paper_score(s, sub, full, exam_right, EXAM_Q[exam], Story.state_bonus(life.player.life.data.needs), _rng)
	question = {}
	exam_q = 0
	exam_right = 0
	exam_cheat = false
	if old < subjects().size() - 1:
		if seated or near(): life.hud.say("交卷铃响了，下一科 %s" % (sub_label(subjects()[old + 1]) if small else subjects()[old + 1]), 3)
		return
	# 最后一科：期末当场判出来，班主任进来念名次；中考等七月十号出分
	var subs := {}
	for k in subjects(): subs[k] = int(s.paper.subs.get(k, -1))
	var r := Story.grade_exam(s, life.day.date, exam, subs)
	s.result = r
	if small:
		if s.pupil.records.is_empty() or s.pupil.records.back().day!=r.day: s.pupil.records.append(r.duplicate(true))
	if exam in ["中考","高考"]:
		if _board: _board.text = exam+"结束\n"+("六月二十五日" if high else "七月十日")+"出分"
		if seated or near(): _tell("最后一科交卷了。走出考场，三年"+("高中" if high else "初中")+"就这么过完了")
		return
	if _board: _board.text = _rank_board(r)
	_head_enter()
	if seated or near(): _tell("班主任%s：成绩出来了。%s，总分 %d，第 %d 名" % [head_info.get("n", ""), s.name, r.total, r.rank])

## 黑板上的名次：前三名和你
func _rank_board(r: Dictionary) -> String:
	var s := story()
	var list := []
	for m in s.mates: list.append([Story.mate_level(m, life.day.date) * subjects().size(), m.n])
	list.append([r.total * 100.0 / r.full, s.name])
	list.sort_custom(func(x, y): return x[0] > y[0])
	var text := "期末成绩"
	for i in 3: text += "\n%d. %s　%d" % [i + 1, list[i][1], roundi(list[i][0] * r.full / 100.0)]
	if r.rank > 3: text += "\n……\n%d. %s　%d" % [r.rank, s.name, r.total]
	return text

func _lesson(dt: float) -> void:
	var t: Dictionary = teacher_info
	var kind: String = Story.TEACHER_TYPES[t.get("t", 1)]
	# 老师在讲台上走走，时不时转身写板书，也会下来在过道里巡视。背对着的时候走神、睡觉没人管
	_teacher_t -= dt
	if _teacher_t <= 0 and _route.is_empty():
		var was := _teacher_state
		if was != "讲课": _teacher_state = "讲课"
		elif exam != "" or _rng.randf() < PATROL[kind]: _teacher_state = "巡视"
		else: _teacher_state = "板书"
		_route.clear()
		match _teacher_state:
			"讲课":
				_teacher_t = randf_range(4, 8)
				_route.append(Vector3(-half + 1.15, 0, mid + randf_range(-1.8, 1.8)))
			"板书":
				_teacher_t = randf_range(3, 6)
				_route.append(Vector3(-half + 0.55, 0, mid + randf_range(-1.8, 1.8)))
			"巡视": start_patrol()
	_walk_teacher(dt)
	_idle_t -= dt
	if _idle_t <= 0 and not mates.is_empty() and _rise_t <= 0:
		_idle_t = 0.7
		var m: Array = mates[randi() % mates.size()]
		var lazy: bool = m[4] > 0.85 and exam == ""
		m[0].sit(PI / 2, (1.0 if lazy and randf() < 0.6 else (0.35 if exam != "" else randf() * 0.25)), (1 if not question.is_empty() and m[4] < 0.4 and exam == "" else -1))
	if not seated: return
	hand_t = maxf(0, hand_t - dt)
	if standing or _rise_t > 0: return
	if exam != "":
		_exam_tick()
	else:
		match mode:
			"听讲","记笔记": _study(dt * (1.2 if mode == "记笔记" else 1.0))
			"走神": life.player.life.change(5, dt * 0.05)
			"睡觉": life.player.life.change(3, dt * 0.25)
			"玩手机":
				life.player.life.change(5, dt * 0.1)
				story().risks[4] = minf(100, story().risks[4] + dt * 0.004)
	# 老师面向大家、在过道里走到你旁边，或者班主任在后门窗外时，开小差有可能被抓。坐得越靠前越容易
	var seen := _teacher_state != "板书" or head_watching()
	if seen and mode in ["走神","睡觉","玩手机","画画","聊天","看窗外","课外书"]:
		var p: float = CATCH[kind] * (2.0 if mode != "走神" else 1.0) * ROW_CATCH[clampi(my_seat / (8 if high else 6), 0, 3)]
		if _teacher_state == "巡视" and _teacher_pos.distance_to(seats[my_seat]) < 2.2: p *= 3.0
		if head_watching(): p = maxf(p, 0.18)
		if kind == "偏心" and t.get("f", 50) >= 70: p *= 0.3
		if randf() < p * dt:
			var who: String = ("班主任" + head_info.n) if head_watching() else t.n
			if small and kind in ["温和","幽默"] and exam=="":
				_tell(who + ("：先听听这道题，课后我们一起聊。" if kind == "温和" else "：窗外的小鸟也在听课呢！"))
				mode = "听讲"
				return
			match mode:
				"睡觉": _warn("%s：%s，站起来！上课睡觉，站到下课" % [who, story().name])
				"玩手机":
					phone_taken = true
					_warn("%s把你的手机没收了，罚站到下课" % who)
				_: _warn("%s：%s，看哪儿呢？站着听" % [who, story().name])
			standing = true
			mode = "听讲"
			_camera()
	if exam != "": return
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

## 下讲台，顺着一条过道走到教室后头再走回来
func start_patrol() -> void:
	_teacher_state = "巡视"
	_teacher_t = 0.5
	var aisle := mid + (1.32 if _rng.randf() < 0.5 else -1.32)
	var back := half-.75 if high else -half + 2.55 + (seats.size() / 6 - 1) * 1.3 + 0.9
	if small:
		aisle=mid+(_rng.randi_range(0,3)-1.5)*2.02
		back=half-.65
	_route.clear()
	_route.append_array([Vector3(-half + 1.9, 0, aisle), Vector3(back, 0, aisle), Vector3(-half + 1.9, 0, aisle), Vector3(-half + 1.15, 0, mid)])

## 老师沿着路线走，走路时摆腿；停下来就面对大家或者黑板
func _walk_teacher(dt: float) -> void:
	if teacher == null: return
	var moving := false
	var yaw := PI / 2 if _teacher_state == "板书" else -PI / 2
	if not _route.is_empty():
		var to := _route[0] - _teacher_pos
		var step := dt * 0.9
		if to.length() <= step:
			_teacher_pos = _route[0]
			_route.remove_at(0)
		else:
			_teacher_pos += to.normalized() * step
			moving = true
			yaw = atan2(-to.x, -to.z)
	_phase += dt * 6.5 if moving else 0.0
	teacher.position = _teacher_pos
	teacher.pose(yaw, 0, _phase, false, false, false, false, false, Vector3(0, 0, -0.9) if moving else Vector3.ZERO)
	if _teacher_state == "板书" and not moving: teacher.reach(1, Vector3(0.25, 1.75, -0.45))
	elif exam != "" and not moving: teacher.reach(0, Vector3(-0.15, 1.0, -0.2))  # 背着手看考场

## 考场：一题一题出在卷子上，答完就等收卷
func _exam_tick() -> void:
	if exam_cheat or exam_q >= EXAM_Q[exam] or not question.is_empty(): return
	var q := _make_question(subject_of(period))
	q.me = true
	q.t = 9999.0
	q.exam = true
	question = q

func _study(seconds: float) -> void:
	if period < 0: return
	var sub := subject_of(period)
	var s := story()
	var energy: float = life.player.life.data.needs[3]
	var focus: float = clampf(0.4 + energy / 120.0, 0.3, 1.0) * (1.0 if small else ROW_FOCUS[clampi(my_seat / (8 if high else 6), 0, 3)])
	s.skills[sub] = clampf(s.skills[sub] + (98.0 - s.skills[sub]) * 0.0007 * seconds * focus, 0, 100)
	life.player.life.change(3, -seconds * 0.02)
	_gain += seconds

func _ask() -> void:
	var t: Dictionary = teacher_info
	var sub: String = subject_of(period)
	var q := _make_question(sub)
	var picked_me := (hand_t > 0 and randf() < 0.65) or randf() < (0.15 if Story.TEACHER_TYPES[t.get("t", 1)] == "严厉" else 0.06)
	if small:
		picked_me = true
		if _board:
			var name:=course_of(period)
			_board.text=name+"\n"+Course.lesson(name,life.schoolday.grade(),life.day.date,_topic_index)[0]
		_topic_index+=1
	q.me = picked_me
	q.t = 9.0 if picked_me else 3.0
	question = q
	if picked_me:
		_tell("%s：%s，你来回答。　%s" % [t.n, story().name, q.text])
	else:
		var who: Dictionary = mates[randi() % mates.size()][1] if not mates.is_empty() else {"n":"同学"}
		_tell("%s点了%s回答：%s" % [t.n, who.n, q.text])

func _make_question(sub: String) -> Dictionary:
	if small:
		var name := course_of(period) if period >= 0 else sub_label(sub)
		return Course.question(name,life.schoolday.grade(),life.day.date,exam_q if exam != "" else _topic_index)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	if high:return HighCourse.question(sub,rng)
	var text := ""
	var answer := ""
	var wrong := []
	match sub:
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
			var pick: Array = [["枕川是哪个自治区的首府？","朔原","宁夏","新疆"],["秦始皇统一六国是在哪一年？","公元前 221 年","公元前 206 年","公元 220 年"],
				["流经枕川的揽月河最终汇入？","黄河","长江","辽河"]][rng.randi_range(0, 2)]
			text = pick[0]
			answer = pick[1]
			wrong = [pick[2], pick[3]]
	var options: Array = [answer] + wrong
	options.shuffle()
	return {"text":text, "options":options, "answer":options.find(answer), "sub":sub}

func _answer(i: int) -> void:
	var s := story()
	var sub: String = question.sub
	if question.has("reading"):
		if i == question.answer:
			if question.reading=="补作业" and not s.hw.is_empty():
				s.hw.pop_front()
				life.home_scenes.refresh()
			if life.schoolday.reward(question.reading): life.schoolday.gain(sub,.2)
			_tell("早读 · "+question.reading+"完成")
		else: _tell("再想想，正确答案是 "+question.options[question.answer])
		question={}
		return
	if question.get("exam", false):
		# 考场上不说对错，落笔就算
		Foley.play(life.player, Foley.PENCIL, -12.0)
		if i == question.answer: exam_right += 1
		exam_q += 1
		question = {}
		if exam_q >= EXAM_Q[exam]: _tell("卷子答完了。可以再检查检查，空格交卷")
		return
	if i == question.answer:
		if small and not life.schoolday.reward("答题%d-%s"%[period,question.text]):
			_tell("答对了，试试下一道。")
			question={}
			hand_t=0
			return
		if not small and not high and not Growth.once(s,life.day.date,"初中课堂:%d:%s"%[period,question.text]):
			_tell("今天这道题已经答过，继续学习。")
			question={}
			hand_t=0
			return
		if small and life.schoolday.grade()>=5 and not deskmate().is_empty():
			life.schoolday.bond(deskmate()[1],"课堂竞答")
		s.skills[sub] = minf(100, s.skills[sub] + 1.2)
		teacher_info.f = clampi(teacher_info.f + 5, 0, 100)
		var pf:=Npc.teacher(life.player.life,s,teacher_info,String(get_parent().name),life.day.date)
		if not pf.is_empty():Npc.encounter(life.player.life,pf,life.day.date,String(get_parent().name),"真实课堂答题正确","学生","合作")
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
	# 课桌上的一张作业纸：墨字，老师在看你时用窗花红提醒。考试时是一张卷子
	var w := ui.size.x
	var y0 := ui.size.y - 214
	var x := w * 0.5 - 404
	Look.slip(ui, Rect2(Vector2(w * 0.5 - 430, y0), Vector2(860, 196)))
	var t: Dictionary = teacher_info
	var s := story()
	var boss := "，班主任" if not small and t.get("n") == Story.head_teacher(s).get("n") else ""
	var head_line := "课间休息" if period < 0 else "第 %d 节  %s课  ·  %s（%s%s）" % [period + 1, course_of(period), t.get("n", ""), Story.TEACHER_TYPES[t.get("t", 1)], boss]
	if exam != "" and period >= 0:
		head_line = "%s · %s  第 %d / %d 题  ·  监考 %s" % [exam, course_of(period), mini(exam_q + 1, EXAM_Q[exam]), EXAM_Q[exam], t.get("n", "")]
	var state := ""
	var alarm := false
	if period >= 0:
		match _teacher_state:
			"板书": state = "老师背对着大家写板书"
			"巡视": state = "老师在过道里来回走"
			_: state = "老师正看着大家"
		alarm = _teacher_state != "板书"
	if head_watching():
		state = "班主任在后门窗外看着！"
		alarm = true
	elif _head_in and period < 0:
		state = "班主任站在教室后头"
	_text(Vector2(x, y0 + 34), head_line, 22, Look.INK, _bold)
	_text(Vector2(w * 0.5 + 150, y0 + 34), state, 19, Look.RED if alarm else Look.BLUE)
	ui.draw_line(Vector2(x, y0 + 48), Vector2(w * 0.5 + 404, y0 + 48), Look.WORN, 1.5)
	var me := "罚站中" if standing else ("起立" if _rise_t > 0 else mode)
	var dm := deskmate()
	var mate_word: String = ("　同桌 " + dm[1].n) if not dm.is_empty() and not small else ""
	_text(Vector2(x, y0 + 78), "你：%s　精力 %d　心情 %d　%s %d%s" % [me, life.player.life.data.needs[3], life.player.life.data.needs[5],
		course_of(period) if period >= 0 else "学业", s.skills[subject_of(period)] if period >= 0 else int(Story.avg_study(s)), mate_word], 19, Look.INK)
	if not question.is_empty() and question.me:
		_text(Vector2(x, y0 + 112), question.text, 21, Look.RED, _bold)
		var opts := ""
		for i in question.options.size(): opts += "%d  %s　　" % [i + 1, question.options[i]]
		_text(Vector2(x, y0 + 146), opts, 20, Look.BLUE)
	elif exam != "" and period >= 0:
		_text(Vector2(x, y0 + 112), _say if _say_t > 0 else ("这科卷子被收走了" if exam_cheat else "卷子答完了，等收卷"), 19, Look.BLUE)
		if not life.hud.touch: _text(Vector2(x, y0 + 146), "1–3 作答　6 偷看同桌　3 发呆　4 趴着", 18, Look.MUTED)
	else:
		if _say_t > 0: _text(Vector2(x, y0 + 112), _say, 19, Look.BLUE)
		elif small and period >= 0: _text(Vector2(x,y0+112),_board.text.get_slice("\n",1),20,Look.BLUE)
		if not life.hud.touch: _text(Vector2(x, y0 + 146), "1 听讲  2 举手  3 发呆  4 睡觉  5 笔记  6 纸条  7 画画  8 聊天  9 窗外  0 读书" if small else "1 听讲　2 举手　3 走神　4 睡觉　5 玩手机　6 传纸条", 18, Look.MUTED)
	var action := "等到上课" if period < 0 else ("交卷" if exam != "" else ("保持当前状态到下课" if small else "认真上完这节"))
	if small and period < 0 and exam=="":
		var activity: String = life.schoolday.recess()
		if activity == "早读": action = "等铃　7 背课文  8 背单词  9 补作业"
		elif activity in ["课间操","户外","午休"]: action = "等铃　"+activity+"时间，起身可自由活动"
		elif activity == "放学": action = "离开"
	if life.hud.touch: _text(Vector2(x, y0 + 178), "随时可以起身离开教室　滑动画面环顾四周", 18, Look.MUTED)
	else: _text(Vector2(x, y0 + 178), "空格 " + action + "　E 起身离开　鼠标 环顾", 18, Look.MUTED)

func _text(at: Vector2, words: String, fs: int, color: Color, font: Font = FONT) -> void:
	ui.draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, 820, fs, color)
