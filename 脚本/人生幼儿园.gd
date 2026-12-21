extends Node3D
## 人生模式的幼儿园一天：祥泰幼儿园（人生模式里挂星河幼儿园的牌子）。
## 家长送到园门口，园里按钟点过：早饭、户外游戏、午饭、午睡、下午画画和游戏，四点半家长来接。
## 可以和小朋友玩、拉着老师说话、午饭吃饭、躺到自己的小床上睡午觉。上学时间溜出园门会被老师领回来。
## 节点挂在 祥泰幼儿园 下面，坐标和 祥泰幼儿园.gd 一致：原点在西门，园子占 x 0..36、z -16..16，
## 三间活动室中心 x = 8 / 18 / 28，门在 z = -4，桌子在 z = -6.4 / -9.2，小床在 z -13.4..-11.6；操场在 z 4..14。
const Story := preload("res://脚本/人生档案.gd")
const Actor := preload("res://脚本/旅人.gd")
const Spot := preload("res://脚本/人生互动.gd")
const KIDS := 9
## 一天的安排：[开始钟点, 做什么]
const PLAN := [[7.5,"早饭"],[9.0,"户外"],[11.0,"午饭"],[12.0,"午睡"],[14.5,"画画"],[15.25,"户外"],[16.25,"等家长"],[16.5,"放学"]]
const SAY := {"早饭":"早饭时间，小朋友们坐好吃早饭", "户外":"到操场上玩啦，滑梯排好队", "午饭":"洗手吃午饭咯",
	"午睡":"午睡时间到了，找到自己的小床躺好", "画画":"起床啦，回活动室画画", "等家长":"收拾好小书包，等爸爸妈妈来接"}
const PLAY := ["你们一起玩了老鹰捉小鸡","你们排队滑了好几趟滑梯","你们在格子上跳房子","你们比谁跑得快，你赢了",
	"你们蹲在地上看蚂蚁搬家","你们手拉手转圈圈"]
const TEACH := ["想妈妈了？四点半妈妈就来接你啦","慢慢吃，不着急","今天表现真棒，奖励你一朵小红花","鞋带开了，老师给你系上",
	"要和小朋友好好玩，不许抢玩具哦"]

var life: Control  # 人生.gd
var enabled := false
var kids: Array = []      # [Actor, 档案, 目标点, 停留, Spot]
var teacher: Actor
var teacher_spot: StaticBody3D
var bed_spot: StaticBody3D
var meal_spot: StaticBody3D
var activity := ""
var room_x := 8.0
var _played := {}
var _ate := false
var _napped := false
var _picked := -1
var _was_in := false
var _built_for := ""
var _day := -1

func setup(owner_life: Control) -> void:
	life = owner_life
	name = "人生幼儿园"
	teacher_spot = Spot.make(self, Vector3.ZERO, Vector3(0.7, 1.8, 0.7), "拉着老师说话", _teacher_talk)
	bed_spot = Spot.make(self, Vector3.ZERO, Vector3(0.8, 0.6, 1.8), "躺到小床上睡午觉", _nap)
	meal_spot = Spot.make(self, Vector3.ZERO, Vector3(1.4, 0.8, 0.84), "吃饭", _eat)
	hide()

func story() -> Dictionary:
	return life.s

func refresh() -> void:
	var on: bool = life.active() and life.s.alive and life.stage() == "幼儿园"
	enabled = on
	visible = on
	if on:
		# 小班、中班、大班各一间
		room_x = 8.0 + 10.0 * clampi(int(Story.age(life.s, life.now()) - 3), 0, 2)
	var key: String = (str(life.s.seed) + str(room_x)) if on else ""
	if key != _built_for:
		_clear()
		_built_for = key
	_spots()

func _clear() -> void:
	for k in kids: k[0].queue_free()
	kids.clear()
	if teacher:
		teacher.queue_free()
		teacher = null
	activity = ""

func class_name_text() -> String:
	return ["太阳小班","月亮中班","星星大班"][int((room_x - 8.0) / 10.0)]

func school_time() -> bool:
	var h: float = life.day.hour
	return Story.school_day(life.day.date) and h >= PLAN[0][0] and h < PLAN[-1][0]

func activity_at(h: float) -> String:
	var now := ""
	for p in PLAN:
		if h >= p[0]: now = p[1]
	return now if h < PLAN[-1][0] and h >= PLAN[0][0] else ""

func inside() -> bool:
	if not enabled or not life.world.in_city: return false
	var p := to_local(life.player.global_position)
	return p.x > 0.3 and p.x < 36 and absf(p.z) < 16 and absf(p.y) < 3

func near() -> bool:
	return enabled and life.world.in_city and global_position.distance_to(life.player.global_position) < 120

## 导航到自己班的活动室门口
func guide() -> void:
	var atlas: Control = life.hud.atlas
	var door := to_global(Vector3(room_x, 0, -3.2))
	atlas.navigate(atlas._city + atlas.flat(life.world.city.to_local(door)), class_name_text())

# ---------------------------------------------------------------- 人

func _build() -> void:
	var s := story()
	if s.mates.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = s.seed + 3
		Story.new_class(s, rng)
	var k: float = Story.height(s, life.now()) / 1.7
	for i in mini(KIDS, s.mates.size()):
		var info: Dictionary = s.mates[i]
		var rng := RandomNumberGenerator.new()
		rng.seed = info.k
		var a := Actor.new()
		a.coat = [Color("e46a5a"), Color("f0b83c"), Color("5aa7d6"), Color("7cc070"), Color("d47fb0")][rng.randi_range(0, 4)]
		a.pants = [Color("2f4a7a"), Color("6d4a8f"), Color("3d3d46")][rng.randi_range(0, 2)]
		a.hair = Color("1d1719").lerp(Color("5a3b2b"), rng.randf() * 0.5)
		a.skin_tone = Color("f3c6a2").lerp(Color("cf9470"), rng.randf() * 0.5)
		a.long_hair = info.s == "女" and rng.randf() < 0.6
		a.gear = false
		add_child(a)
		a.scale = Vector3.ONE * k * rng.randf_range(0.92, 1.08)
		var spot := Spot.make(a, Vector3.ZERO, Vector3(0.5, 1.4, 0.5), "和%s玩" % info.n, _play.bind(i))
		kids.append([a, info, Vector3.ZERO, rng.randf() * 2.0, spot, i])
	var t := Actor.new()
	t.coat = Color("c8667a")
	t.pants = Color("39404f")
	t.long_hair = true
	t.hair = Color("2a1f1f")
	t.gear = false
	add_child(t)
	teacher = t
	teacher.set_meta("名字", s.teachers[0].n if not s.teachers.is_empty() else "李老师")
	activity = ""

## 第 i 个小朋友在桌边哪个座位。四张桌子，每桌四个小凳
func _table_seat(i: int) -> Array:
	var table := i % 4
	var cx: float = room_x + (-2.6 if table < 2 else 2.6)
	var z: float = -6.4 if table % 2 == 0 else -9.2
	var slot := i / 4
	var dx: float = [-0.39, 0.39, -0.39, 0.39][slot % 4]
	var dz: float = [-0.7, 0.7, 0.7, -0.7][slot % 4]
	return [Vector3(cx + dx, 0.1, z + dz), PI if dz < 0 else 0.0]

func _bed(i: int) -> Vector3:
	var side := -1 if i % 2 == 0 else 1
	return Vector3(room_x + side * (1.6 + (i / 2) * 1.15), 0.49, -12.5)

func _place(what: String) -> void:
	activity = what
	_played.clear()
	for k in kids:
		var a: Actor = k[0]
		var i: int = k[5]
		a.visible = true
		a.rotation = Vector3.ZERO
		match what:
			"早饭","午饭","画画":
				var seat: Array = _table_seat(i + 1)
				a.position = Vector3(seat[0].x, 0.49 - 0.83 * a.scale.y, seat[0].z)
				a.sit(seat[1], 0.2)
			"户外":
				a.position = Vector3(randf_range(6, 30), 0.06, randf_range(5, 13))
				k[2] = a.position
				k[3] = randf() * 2.0
				a.pose(randf() * TAU, 0, 0, false, false)
			"午睡":
				if i >= 5:
					a.visible = false
					continue
				a.pose(0, 0, 0, false, false)
				a.position = _bed(i + 1) + Vector3(0, 0.1, -0.85)
				a.rotation = Vector3(PI / 2, 0, 0)
				for eye in a.eyes: eye.scale.y = 0.004
			"等家长":
				a.position = Vector3(randf_range(2.5, 6.5), 0.06, randf_range(-1.6, 1.6))
				a.pose(PI / 2 + randf_range(-0.4, 0.4), 0, 0, false, false)
	if teacher:
		match what:
			"户外":
				teacher.position = Vector3(18, 0.06, 4.5)
				teacher.pose(PI, 0, 0, false, false)
			"等家长":
				teacher.position = Vector3(1.6, 0.06, 0)
				teacher.pose(-PI / 2, 0, 0, false, false)
			_:
				teacher.position = Vector3(room_x, 0.1, -10.6 if what != "午睡" else -5.0)
				teacher.pose(PI if what != "午睡" else 0.0, 0, 0, false, false)
	_spots()

func _spots() -> void:
	var on := enabled and school_time() and teacher != null
	for k in kids: k[4].collision_layer = 2 if on and k[0].visible and activity != "午睡" else 0
	teacher_spot.collision_layer = 2 if on else 0
	if teacher: teacher_spot.position = teacher.position
	bed_spot.collision_layer = 2 if on and activity == "午睡" and not _napped else 0
	bed_spot.position = _bed(0) - Vector3(0, 0.39, 0)
	meal_spot.collision_layer = 2 if on and activity in ["早饭","午饭"] and not _ate else 0
	var seat: Array = _table_seat(0)
	meal_spot.position = Vector3(seat[0].x, 0.1, seat[0].z)

# ---------------------------------------------------------------- 互动

func _play(i: int) -> void:
	var k: Array = kids[i]
	var info: Dictionary = k[1]
	if _played.has(i):
		life.hud.say("%s跑去找别的小朋友玩了" % info.n, 3)
		return
	_played[i] = true
	var s := story()
	info.f = clampi(info.f + 5 + int(s.skills["社交"] / 25), 0, 100)
	s.skills["社交"] = minf(100, s.skills["社交"] + 0.4)
	life.player.life.change(5, 6)
	var what: String = PLAY[(i + life.day.date) % PLAY.size()] if activity == "户外" else ("你们一起画了一只大熊猫" if activity == "画画" else "%s把小饼干分了你一块" % info.n)
	life.hud.say("%s　·　和%s%s" % [what, info.n, "成了好朋友" if info.f >= 70 else "玩得很开心"], 4)

func _teacher_talk() -> void:
	var who: String = teacher.get_meta("名字", "老师") if teacher else "老师"
	var line: String = TEACH[(life.day.date + int(life.day.hour * 3)) % TEACH.size()]
	if activity == "午睡": line = "嘘——小朋友们都在睡觉呢，快躺好"
	life.player.life.change(5, 3)
	life.hud.say("%s：%s" % [who, line], 4)

func _eat() -> void:
	_ate = true
	life.player.life.change(1, 45)
	life.player.life.change(2, 25)
	life.hud.say("%s吃得干干净净，老师夸你是光盘小能手" % ("早饭" if activity == "早饭" else "午饭"), 4)
	_spots()

func _nap() -> void:
	if _napped: return
	_napped = true
	life.player.life.change(3, 40)
	life.player.life.change(5, 4)
	life.day.advance_time(maxf(0.0, 14.5 - life.day.hour) + 0.01)
	life.hud.say("你在小床上睡了一个香甜的午觉", 4)
	_spots()

# ---------------------------------------------------------------- 每帧

func _process(dt: float) -> void:
	if not enabled or get_tree().paused: return
	var h: float = life.day.hour
	if _day != life.day.date:
		_day = life.day.date
		_ate = false
		_napped = false
	var on := school_time()
	if near() and on and kids.is_empty(): _build()
	if kids.is_empty(): return
	var now := activity_at(h) if on else ""
	if now != activity:
		if now == "":
			for k in kids: k[0].hide()
			if teacher: teacher.hide()
			activity = ""
			_spots()
		else:
			if teacher: teacher.show()
			_place(now)
			if inside():
				story().class_today += 1
				if SAY.has(now): life.hud.say("%s：%s" % [teacher.get_meta("名字", "老师"), SAY[now]], 4)
	if activity == "户外": _wander(dt)
	if activity == "等家长":
		# 家长陆续把小朋友接走
		var gone := int((h - 16.25) / 0.25 * kids.size())
		for k in kids: k[0].visible = k[5] >= gone
	_guard()
	_pickup()

func _wander(dt: float) -> void:
	for k in kids:
		var a: Actor = k[0]
		var goal: Vector3 = k[2]
		var to := goal - a.position
		to.y = 0
		if to.length() < 0.2:
			k[3] -= dt
			a.pose(a.rotation.y, 0, 0, false, false)
			if k[3] <= 0:
				k[2] = Vector3(randf_range(5, 31), 0.06, randf_range(4.5, 13.5))
				k[3] = randf_range(1.0, 4.0)
			continue
		var step := to.normalized() * minf(to.length(), dt * 1.1)
		a.position += step
		var phase: float = Time.get_ticks_msec() * 0.012 + k[5]
		a.pose(atan2(-to.x, -to.z), 0, phase, false, false, false, false, false, Vector3(0, 0, -1.1))
	_spots()

## 上学时间不能自己溜出园门，老师会把你领回来
func _guard() -> void:
	var now_in := inside()
	if _was_in and not now_in and school_time() and activity != "等家长" and not life.player.locked and life.world.in_city:
		var p: Player = life.player
		p.global_position = to_global(Vector3(3.0, 0.3, 0))
		life.hud.say("%s一把拉住你：小朋友不能自己出园门，等爸爸妈妈来接" % (teacher.get_meta("名字", "老师") if teacher else "老师"), 4)
		now_in = true
	_was_in = now_in

## 四点半家长来接，人还在园里就跟着回家
func _pickup() -> void:
	if _picked == life.day.date or life.day.hour < PLAN[-1][0] or not Story.school_day(life.day.date): return
	if not inside() or life.player.locked or life.opened: return
	_picked = life.day.date
	var who := "妈妈" if Story.at_home(story(), 1) else ("爸爸" if Story.at_home(story(), 0) else "奶奶")
	life.go_home_with("%s来幼儿园接你回家了" % who)
