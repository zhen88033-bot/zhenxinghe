extends Node3D
## 人生模式的幼儿园一天：祥泰幼儿园（人生模式里挂星河幼儿园的牌子）。
## 家长送到园门口，园里按钟点过：早饭、户外游戏、午饭、午睡、下午画画和游戏，四点半家长来接。
## 可以和小朋友玩（玩到要好就结识第一批朋友）、滑滑梯、玩沙坑、拉着老师说话、吃饭、睡午觉，也可以趴在园门口哭着找妈妈。
## 少量事件：户外和画画时小朋友会抢你的玩具；六一儿童节上午操场上演节目；生病了家里给请假（在 人生.gd）。
## 上学时间溜出园门会被老师领回来。
## 节点挂在 祥泰幼儿园 下面，坐标和 祥泰幼儿园.gd 一致：原点在西门，园子占 x 0..36、z -16..16，
## 三间活动室中心 x = 8 / 18 / 28，门在 z = -4，桌子在 z = -6.4 / -9.2，小床在 z -13.4..-11.6；操场在 z 4..14，
## 滑梯台子在 (25, 9)，梯子朝 +x、滑道朝 -x 落到 x≈20.8；沙坑 x 14..19.4、z 10..13.4。
const Story := preload("res://脚本/人生档案.gd")
const Actor := preload("res://脚本/旅人.gd")
const Spot := preload("res://脚本/人生互动.gd")
const KIDS := 9
## 一天的安排：[开始钟点, 做什么]
const PLAN := [[7.5,"早饭"],[9.0,"户外"],[11.0,"午饭"],[12.0,"午睡"],[14.5,"画画"],[15.25,"户外"],[16.25,"等家长"],[16.5,"放学"]]
const SAY := {"早饭":"早饭时间，小朋友们坐好吃早饭", "户外":"到操场上玩啦，滑梯排好队", "午饭":"洗手吃午饭咯",
	"午睡":"午睡时间到了，找到自己的小床躺好", "画画":"起床啦，回活动室画画", "等家长":"收拾好小书包，等爸爸妈妈来接",
	"六一":"六一儿童节快乐！爸爸妈妈都来看表演啦，小朋友们站好队，挨个上台"}
const PLAY := ["你们一起玩了老鹰捉小鸡","你们排队滑了好几趟滑梯","你们在格子上跳房子","你们比谁跑得快，你赢了",
	"你们蹲在地上看蚂蚁搬家","你们手拉手转圈圈"]
const TEACH := ["想妈妈了？四点半妈妈就来接你啦","慢慢吃，不着急","今天表现真棒，奖励你一朵小红花","鞋带开了，老师给你系上",
	"要和小朋友好好玩，不许抢玩具哦"]
const SLIDE_FOOT := Vector3(28.7, 0, 9)
const SLIDE_END := Vector3(20.2, 0.06, 9)
## 滑梯上的几处：梯子底、台子顶、滑道口、滑道底（局部坐标，脚底高度）
const LADDER := Vector3(28.9, 0.06, 9)
const TOP := Vector3(25.6, 1.56, 9)
const CHUTE := Vector3(24.3, 1.56, 9)
const BOTTOM := Vector3(20.8, 0.12, 9)
const SAND_COLOR := Color("d9bf80")
const SAND := Vector3(16.7, 0, 11.7)
## 六一的节目：看哪项本事最好就演哪个
const SHOW := {"运动":"跳了一段兔子舞", "社交":"领唱了一首儿歌", "语文":"背了一首《咏鹅》", "手艺":"表演了手影，变出小狗和老鹰"}

var life: Control  # 人生.gd
var enabled := false
var kids: Array = []      # [Actor, 档案, 目标点, 停留, Spot]
var teacher: Actor
var teacher_spot: StaticBody3D
var bed_spot: StaticBody3D
var meal_spot: StaticBody3D
var slide_spot: StaticBody3D
var sand_spot: StaticBody3D
var cry_spot: StaticBody3D
var show_spot: StaticBody3D
var parents: Array = []   # 六一来看表演的家长
var _grab := -1           # 抢了你玩具的小朋友，-1 是没有
var _toy := ""
var _grab_day := -1
var _cried := -1
var _slides := 0
var _sand := 0
var _shown := -1
var leave_day := -1       # 请了假的那天
## 演出：园里的人各按一串动作走，见 act()。Actor -> {q: 动作串, t: 这步过了几秒}
var _acts := {}
var _home := {}           # Actor -> [位置, 朝向]，演完回原处
var _castles: Array[Node3D] = []
var _clap_until := 0.0
var busy := false         # 玩家自己在演（滑滑梯、挖沙、哭、上台），这时锁住操作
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
	slide_spot = Spot.make(self, SLIDE_FOOT, Vector3(0.9, 1.4, 1.4), "爬上去滑滑梯", _slide)
	sand_spot = Spot.make(self, SAND, Vector3(5.4, 0.5, 3.4), "蹲下来玩沙子", _play_sand)
	cry_spot = Spot.make(self, Vector3(1.0, 0, 0), Vector3(1.2, 1.6, 3.6), "趴在园门口哭着找妈妈", _cry)
	show_spot = Spot.make(self, Vector3(16.4, 0, 6.6), Vector3(2.4, 1.6, 1.2), "上台表演节目", _perform)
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
	for a in parents: a.queue_free()
	parents.clear()
	for c in _castles: c.queue_free()
	_castles.clear()
	_acts.clear()
	_home.clear()
	activity = ""
	_grab = -1

func teacher_name() -> String:
	if teacher: return teacher.get_meta("名字", "老师")
	var t: Array = story().teachers
	return t[0].n if not t.is_empty() else "李老师"

func class_name_text() -> String:
	return ["太阳小班","月亮中班","星星大班"][int((room_x - 8.0) / 10.0)]

func school_time() -> bool:
	var h: float = life.day.hour
	return Story.school_day(life.day.date) and h >= PLAN[0][0] and h < PLAN[-1][0]

func activity_at(h: float) -> String:
	var now := ""
	for p in PLAN:
		if h >= p[0]: now = p[1]
	if now == "户外" and h < 11.0 and Story.children_day(life.day.date): now = "六一"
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
	_grab = -1
	_acts.clear()
	for a in parents: a.visible = what == "六一"
	if what == "六一" and parents.is_empty(): _audience()
	for k in kids:
		k[4].label = "和%s玩" % k[1].n
		_put(k, what, true)
	if teacher:
		match what:
			"六一": _stand(teacher, Vector3(11.0, 0.06, 6.4), -PI / 2)
			"户外": _stand(teacher, Vector3(18, 0.06, 4.5), PI)
			"等家长": _stand(teacher, Vector3(1.6, 0.06, 0), -PI / 2)
			_: _stand(teacher, Vector3(room_x, 0.1, -10.6 if what != "午睡" else -5.0), PI if what != "午睡" else 0.0)
	_spots()

func _stand(a: Actor, at: Vector3, yaw: float) -> void:
	a.position = at
	a.rotation = Vector3.ZERO
	a.pose(yaw, 0, 0, false, false)
	_home[a] = [at, yaw]

## 把一个小朋友摆到这项活动的位置上。fresh 是活动刚开始，户外要撒到操场上
func _put(k: Array, what: String, fresh := false) -> void:
	var a: Actor = k[0]
	var i: int = k[5]
	a.visible = true
	a.rotation = Vector3.ZERO
	match what:
		"六一":
			# 台前站一排，脸朝看台
			_stand(a, Vector3(12.6 + i * 1.2, 0.06, 5.6), PI)
		"早饭","午饭","画画":
			var seat: Array = _table_seat(i + 1)
			a.position = Vector3(seat[0].x, 0.49 - 0.83 * a.scale.y, seat[0].z)
			a.sit(seat[1], 0.2)
		"户外":
			if fresh: a.position = Vector3(randf_range(6, 30), 0.06, randf_range(5, 13))
			a.position.y = 0.06
			k[2] = a.position
			k[3] = randf() * 2.0
			a.pose(randf() * TAU, 0, 0, false, false)
		"午睡":
			if i >= 5:
				a.visible = false
				return
			a.pose(0, 0, 0, false, false)
			a.position = _bed(i + 1) + Vector3(0, 0.1, -0.85)
			a.rotation = Vector3(PI / 2, 0, 0)
			for eye in a.eyes: eye.scale.y = 0.004
		"等家长":
			a.position = Vector3(randf_range(2.5, 6.5), 0.06, randf_range(-1.6, 1.6))
			a.pose(PI / 2 + randf_range(-0.4, 0.4), 0, 0, false, false)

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
	slide_spot.collision_layer = 2 if on and activity == "户外" else 0
	sand_spot.collision_layer = 2 if on and activity == "户外" else 0
	cry_spot.collision_layer = 2 if on and activity not in ["等家长", "午睡"] else 0
	show_spot.collision_layer = 2 if on and activity == "六一" and _shown != life.day.date and not busy else 0
	if not teacher: return
	var who: String = teacher.get_meta("名字", "老师")
	teacher_spot.label = ("告诉%s：%s抢我的%s" % [who, kids[_grab][1].n, _toy]) if _grab >= 0 else "拉着老师说话"

## 六一来看表演的家长，站在沙坑和跳房子之间一排，脸朝台前
func _audience() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = story().seed + 61
	for i in 7:
		var a := Actor.new()
		a.coat = [Color("3d4f6b"), Color("8a5a44"), Color("b8b2a6"), Color("6b3d4f"), Color("4f6b55")][rng.randi_range(0, 4)]
		a.pants = Color("2e3038")
		a.long_hair = rng.randf() < 0.5
		a.hair = Color("1d1719")
		a.gear = false
		add_child(a)
		a.position = Vector3(13.0 + i * 1.1, 0.06, 9.3 + rng.randf_range(-0.15, 0.1))
		a.pose(0, 0, 0, false, false)
		parents.append(a)

# ---------------------------------------------------------------- 互动

func _play(i: int) -> void:
	var k: Array = kids[i]
	var info: Dictionary = k[1]
	if i == _grab:
		_snatch()
		return
	if _played.has(i):
		life.hud.say("%s跑去找别的小朋友玩了" % info.n, 3)
		return
	_played[i] = true
	var s := story()
	info.f = clampi(info.f + 5 + int(s.skills["社交"] / 25), 0, 100)
	s.skills["社交"] = minf(100, s.skills["社交"] + 0.4)
	life.player.life.change(5, 6)
	var what: String = PLAY[(i + life.day.date) % PLAY.size()] if activity == "户外" else ("你们一起画了一只大熊猫" if activity == "画画" else "%s把小饼干分了你一块" % info.n)
	if activity == "六一": what = "你们在台下互相帮着整理小领结"
	_befriend(info)
	life.hud.say("%s　·　和%s%s" % [what, info.n, "成了好朋友" if info.f >= 70 else "玩得很开心"], 4)

## 头一回要好到 70，记进人生记事：这就是第一批朋友
func _befriend(info: Dictionary) -> void:
	if info.f < 70 or info.get("好", false): return
	info["好"] = true
	var count := 0
	for m in story().mates:
		if m.get("好", false): count += 1
	Story.remember(story(), life.day.date, "在幼儿园认识了%s朋友%s" % ["第一个好" if count == 1 else "好", info.n])

func _slide() -> void:
	var s := story()
	if _slides >= 4:
		life.player.life.change(3, -3)
		life.hud.say("已经滑了好多趟，腿都爬软了，后面的小朋友在催你", 3)
		return
	if not _lock(): return
	_slides += 1
	s.skills["运动"] = minf(100, s.skills["运动"] + 0.15)
	life.player.life.change(5, 5)
	var p: Player = life.player
	var from := to_local(p.global_position)
	from.y = LADDER.y
	_look(PI / 2, 0.2)
	await _glide(from, LADDER, clampf(from.distance_to(LADDER) / 2.0, 0.1, 1.0), 0.03)
	await _glide(LADDER, TOP, 1.4, 0.05)
	_look(PI / 2, -0.32)
	await _hold(0.35)
	await _glide(TOP, CHUTE, 0.4)
	# 坐下来往下滑，镜头压低，越滑越快
	await _glide(CHUTE, BOTTOM, 1.0, 0.0, true, -0.45)
	await _glide(BOTTOM, SLIDE_END, 0.35, 0.0, false, -0.45)
	life.hud.say(["呼——一下就滑到了底","排在后面的小朋友喊：快点快点！","你张着手滑下来，老师说要坐稳"][(_slides - 1) % 3], 3)
	_unlock()

func _play_sand() -> void:
	var s := story()
	life.player.life.change(4, -6)
	if _sand >= 3:
		life.hud.say("手上、鞋里全是沙子，老师让你去洗洗手", 3)
		return
	if not _lock(): return
	_sand += 1
	life.player.life.change(5, 5)
	s.skills["手艺"] = minf(100, s.skills["手艺"] + 0.2)
	var p: Player = life.player
	var here := to_local(p.global_position)
	var spot := Vector3(clampf(here.x, 14.6, 18.8), 0.13, clampf(here.z, 10.9, 13.0))
	var castle_at := spot + Vector3(0, 0, -0.55)
	# 沙坑附近的小朋友会凑过来一起挖
	var mate: Array = []
	for k in kids:
		if k[0].visible and not _acts.has(k[0]) and k[0].position.distance_to(SAND) < 6.0:
			mate = k
			break
	var line: String = ["你用小铲子堆了一座沙堡","你挖了一条小河，倒了点水进去","你把沙子拍得平平的，又插上一根小树枝"][(_sand - 1) % 3]
	if not mate.is_empty():
		mate[1].f = clampi(mate[1].f + 3, 0, 100)
		_befriend(mate[1])
		line = "%s凑过来，和你一起堆了一座带城门的沙堡" % mate[1].n
		var by := castle_at + Vector3(0.55, -0.07, -0.1)
		act(mate[0], _route(mate[0].position, by) + [{"m":"挖沙", "d":3.2, "yaw":_yaw_to(by, castle_at)}])
	life.hud.say(line, 3)
	_look(0.0, -0.3)
	await _glide(Vector3(here.x, 0.13, here.z), spot, clampf(here.distance_to(spot) / 2.0, 0.1, 1.0))
	# 蹲下来，低头挖
	var castle := _castle(castle_at)
	await _during(0.35, func(k: float):
		_cam(-0.45 * k)
		_look(0.0, -0.3 - 0.75 * k))
	await _during(2.2, func(k: float):
		_cam(-0.45 - 0.035 * absf(sin(k * 30.0)))
		castle.scale = Vector3.ONE * maxf(0.05, k))
	await _during(0.35, func(k: float):
		_cam(-0.45 * (1.0 - k))
		_look(0.0, -1.05 + 0.75 * k))
	_unlock()

## 沙坑里堆起来的沙堡，当天一直留着
func _castle(at: Vector3) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	root.position = at
	root.scale = Vector3.ONE * 0.05
	var mat := StandardMaterial3D.new()
	mat.albedo_color = SAND_COLOR
	mat.roughness = 1.0
	var pile := CylinderMesh.new()
	pile.top_radius = 0.09
	pile.bottom_radius = 0.24
	pile.height = 0.16
	pile.material = mat
	var tower := CylinderMesh.new()
	tower.top_radius = 0.035
	tower.bottom_radius = 0.05
	tower.height = 0.14
	tower.material = mat
	for at_y in [[Vector3(0, 0.08, 0), pile], [Vector3(0, 0.22, 0), tower], [Vector3(0.12, 0.07, 0.08), tower], [Vector3(-0.12, 0.07, 0.06), tower]]:
		var m := MeshInstance3D.new()
		m.mesh = at_y[1]
		m.position = at_y[0]
		root.add_child(m)
	_castles.append(root)
	if _castles.size() > 4: _castles.pop_front().queue_free()
	return root

func _cry() -> void:
	var s := story()
	var who := "妈妈" if Story.at_home(s, 1) else ("爸爸" if Story.at_home(s, 0) else "奶奶")
	var teacher_name: String = teacher.get_meta("名字", "老师") if teacher else "老师"
	if not _lock(): return
	life.player.life.change(5, 4)
	if _cried == life.day.date:
		life.hud.say("你又哭了一会儿。%s：%s四点半就来，我们先去玩滑梯好不好" % [teacher_name, who], 4)
	else:
		_cried = life.day.date
		var first: bool = not s.memories.any(func(m): return "哭着找" in m[1])
		if first: Story.remember(s, life.day.date, "在幼儿园门口哭着找%s，%s抱了你好久" % [who, teacher_name])
		life.hud.say("你扒着园门哭着喊%s。%s把你抱起来擦眼泪：%s下午就来接你" % [who, teacher_name, who], 5)
	var p: Player = life.player
	var me := to_local(p.global_position)
	me.y = 0.06
	if teacher: act(teacher, _visit(teacher, me, [{"m":"蹲哄", "d":3.0}]))
	# 朝着园门抽抽搭搭
	_look(PI / 2, -0.15)
	await _during(1.6, func(k: float): _cam(-0.08 - 0.035 * absf(sin(k * 26.0))))
	if teacher: _look(_yaw_to(me, teacher.position), -0.35)
	await _during(2.2, func(k: float): _cam(-0.08 - 0.02 * absf(sin(k * 14.0)) * (1.0 - k)))
	_unlock()

# ---------------------------------------------------------------- 抢玩具

## 第 i 个小朋友跑过来抢走你手里的玩具，抱着跑开。去找老师，或者自己抢回来
func start_grab(i: int) -> void:
	_grab = i
	_toy = "蜡笔" if activity == "画画" else ["小铲子","皮球","小汽车"][life.day.date % 3]
	var info: Dictionary = kids[i][1]
	kids[i][4].label = "把%s抢回来" % _toy
	life.hud.say("%s一把抢走了你的%s！" % [info.n, _toy], 4)
	var a: Actor = kids[i][0]
	var me := to_local(life.player.global_position)
	me.y = _floor(me)
	var off := a.position - me
	off.y = 0
	off = off.normalized() if off.length() > 0.1 else Vector3.BACK
	var front := me + off * 0.55
	var away := me + off * 2.6
	away = Vector3(clampf(away.x, 4, 32), _floor(away), clampf(away.z, 4.5, 13.5)) if me.z > 0 else Vector3(clampf(away.x, room_x - 4, room_x + 4), 0.1, clampf(away.z, -12, -5))
	act(a, _route(a.position, front) + [{"m":"伸手", "d":0.5, "yaw":_yaw_to(front, me)}, {"m":"跑", "to":away, "v":2.6},
		{"m":"抱着", "d":999.0, "yaw":_yaw_to(away, me)}])
	_spots()

func _snatch() -> void:
	var s := story()
	var k: Array = kids[_grab]
	var info: Dictionary = k[1]
	var who: String = teacher.get_meta("名字", "老师") if teacher else "老师"
	var calm: bool = s.skills["社交"] >= 55
	var a: Actor = k[0]
	if calm:
		info.f = clampi(info.f - 2, 0, 100)
		life.hud.say("你说「这是我先拿的」，%s不情愿地把%s还给了你" % [info.n, _toy], 4)
		act(a, [{"m":"伸手", "d":1.0, "yaw":_yaw_to(a.position, to_local(life.player.global_position))}, {"m":"鞠躬", "d":0.9}])
	else:
		info.f = clampi(info.f - 8, 0, 100)
		life.player.life.change(5, -4)
		life.hud.say("你和%s扭成一团，两个人都哭了。%s把你们拉开：有话好好说，不许抢" % [info.n, who], 5)
		act(a, [{"m":"哭", "d":3.6, "yaw":a.rotation.y}])
		if teacher: act(teacher, _visit(teacher, a.position, [{"m":"蹲哄", "d":2.2}]))
	_end_grab()
	if not _lock(): return
	# 扑过去抢
	var p: Player = life.player
	var me := to_local(p.global_position)
	var to := a.position - me
	to.y = 0
	_look(_yaw_to(me, a.position), -0.2)
	var reach := me + to.normalized() * maxf(0.0, to.length() - 0.5)
	reach.y = me.y
	await _glide(me, reach, 0.3)
	if calm: await _hold(1.2)
	else: await _during(2.6, func(k: float): _cam(-0.1 - 0.035 * absf(sin(k * 24.0))))
	_unlock()

func _tell_teacher() -> void:
	var k: Array = kids[_grab]
	var info: Dictionary = k[1]
	var who: String = teacher.get_meta("名字", "老师") if teacher else "老师"
	info.f = clampi(info.f + 4, 0, 100)
	life.player.life.change(5, 3)
	_befriend(info)
	life.hud.say("%s让%s把%s还给你，%s小声说了对不起，你们又一起玩了" % [who, info.n, _toy, info.n], 5)
	var a: Actor = k[0]
	var me := to_local(life.player.global_position)
	me.y = _floor(me)
	if teacher: act(teacher, _visit(teacher, a.position, [{"m":"伸手", "d":1.4}]))
	var off := a.position - me
	off.y = 0
	var front := me + (off.normalized() if off.length() > 0.1 else Vector3.BACK) * 0.55
	act(a, [{"m":"抱着", "d":1.6, "yaw":a.rotation.y}] + _route(a.position, front) + [{"m":"伸手", "d":0.9, "yaw":_yaw_to(front, me)}, {"m":"鞠躬", "d":1.0, "yaw":_yaw_to(front, me)}])
	_end_grab()

func _end_grab() -> void:
	if _grab >= 0: kids[_grab][4].label = "和%s玩" % kids[_grab][1].n
	_grab = -1
	_spots()

# ---------------------------------------------------------------- 六一

func _perform() -> void:
	if _shown == life.day.date or not _lock(): return
	_shown = life.day.date
	var s := story()
	var best := "社交"
	for k in SHOW:
		if s.skills[k] > s.skills[best]: best = k
	var rng := RandomNumberGenerator.new()
	rng.seed = s.seed + life.day.date
	var good: bool = s.skills[best] + rng.randf_range(-15, 15) >= 45
	var who := "妈妈" if Story.at_home(s, 1) else ("爸爸" if Story.at_home(s, 0) else "奶奶")
	var act_name: String = SHOW[best]
	s.skills[best] = minf(100, s.skills[best] + 0.6)
	s.skills["社交"] = minf(100, s.skills["社交"] + 0.4)
	life.player.life.change(5, 8 if good else 2)
	Story.remember(s, life.day.date, "六一儿童节在幼儿园%s%s" % [act_name, "，台下掌声一片" if good else "，中间忘了词"])
	_spots()
	life.hud.say("%s：下面请%s小朋友上台！" % [teacher_name(), s.name], 3)
	# 走到台前，面朝家长
	var p: Player = life.player
	var me := to_local(p.global_position)
	var stage := Vector3(16.4, 0.06, 6.6)
	_look(_yaw_to(me, stage), 0.0)
	await _glide(Vector3(me.x, 0.06, me.z), stage, clampf(me.distance_to(stage) / 1.8, 0.2, 1.6), 0.03)
	_look(PI, 0.02)
	await _hold(0.4)
	# 边演边蹦；演砸了中间愣住一下
	await _during(3.4, func(k: float):
		var still: bool = not good and k > 0.4 and k < 0.7
		_cam(0.0 if still else 0.07 * absf(sin(k * 40.0)))
		_look(PI + (0.0 if still else 0.12 * sin(k * 20.0)), 0.02))
	_clap_until = Time.get_ticks_msec() * 0.001 + 4.0
	if good: life.hud.say("你%s。台下的家长使劲鼓掌，%s举着手机给你录像" % [act_name, who], 5)
	else: life.hud.say("你%s，演到一半愣住了，老师在旁边小声提醒。大家还是给你鼓了掌" % act_name, 5)
	await _hold(1.5)
	_unlock()

# ---------------------------------------------------------------- 演出

## 让一个人按动作串走。每步是 {m: 动作, d: 秒, to: 目标, yaw: 朝向, v: 跑多快}
## 动作：跑（走到 to）、爬、滑（从 from 线性移到 to）、站、挖沙、伸手、抱着、哭、鞠躬、拍手、跳舞、蹲哄
func act(a: Actor, steps: Array) -> void:
	_acts[a] = {"q": steps.duplicate(true), "t": 0.0}

## 走过去做点什么，再回原处
func _visit(a: Actor, to: Vector3, what: Array) -> Array:
	var off := a.position - to
	off.y = 0
	var near_at := to + (off.normalized() if off.length() > 0.1 else Vector3.BACK) * 0.7
	near_at.y = _floor(near_at)
	var face := _yaw_to(near_at, to)
	for w in what: w["yaw"] = face
	var home: Array = _home.get(a, [a.position, a.rotation.y])
	return _route(a.position, near_at) + what + _route(near_at, home[0]) + [{"m":"站", "d":0.05, "yaw":home[1]}]

## 屋里屋外之间要走活动室的门
func _route(from: Vector3, to: Vector3) -> Array:
	var out := []
	var door := Vector3(room_x, 0.1, -3.0)
	if from.z < -3.6 and to.z >= -3.6: out.append({"m":"跑", "to":Vector3(room_x, 0.1, -4.6)})
	if (from.z < -3.6) != (to.z < -3.6): out.append({"m":"跑", "to":door})
	if from.z >= -3.6 and to.z < -3.6: out.append({"m":"跑", "to":Vector3(room_x, 0.1, -4.6)})
	out.append({"m":"跑", "to":to})
	return out

func _yaw_to(from: Vector3, to: Vector3) -> float:
	var d := to - from
	return atan2(-d.x, -d.z)

## 地面高度：活动室里铺了地砖
func _floor(at: Vector3) -> float:
	return 0.1 if at.z < -3.2 and at.x > 3 and at.x < 33 else 0.06

func _animate(dt: float) -> void:
	var now := Time.get_ticks_msec() * 0.001
	for key in _acts.keys():
		if not is_instance_valid(key):
			_acts.erase(key)
			continue
		var a: Actor = key
		var st: Dictionary = _acts[a]
		if st.q.is_empty():
			_acts.erase(a)
			_settle(a)
			continue
		var step: Dictionary = st.q[0]
		st.t += dt
		var m: String = step.m
		var done := false
		match m:
			"跑":
				var to: Vector3 = step.to
				var d := to - a.position
				d.y = 0
				var v: float = step.get("v", 2.0)
				if d.length() < 0.06:
					done = true
				else:
					a.position += d.normalized() * minf(d.length(), dt * v)
					a.position.y = _floor(a.position)
					a.pose(atan2(-d.x, -d.z), 0, now * 11.0 * v / 1.1 + a.get_instance_id() % 7, false, false, false, false, false, Vector3(0, 0, -v))
			"爬","滑":
				var k := clampf(st.t / step.d, 0, 1)
				a.position = (step.from as Vector3).lerp(step.to, k * k if m == "滑" else k)
				if m == "滑":
					a.sit(PI / 2, -0.2)
					a.position.y -= 0.83 * a.scale.y - 0.06
				else:
					a.pose(PI / 2, 0, now * 9.0, false, false, false, false, false, Vector3(0, 0, -0.8))
				done = k >= 1
			_:
				pose_mode(a, m, st.t, step.get("yaw", a.rotation.y), step.get("y", _floor(a.position)))
				done = st.t >= step.d
		if done:
			st.q.pop_front()
			st.t = 0.0

## 动作串走完：回到这项活动该在的样子
func _settle(a: Actor) -> void:
	for k in kids:
		if k[0] == a:
			if activity == "户外":
				_put(k, "户外")
			elif activity != "":
				_put(k, activity)
			return
	if _home.has(a):
		a.position = _home[a][0]
		a.pose(_home[a][1], 0, 0, false, false)

## 原地的姿势。t 是这个动作做了几秒，base 是脚底高度
func pose_mode(a: Actor, m: String, t: float, yaw: float, base: float) -> void:
	a.pose(yaw, 0, 0, false, false)
	a.position.y = base
	match m:
		"挖沙":
			_crouch(a, 1.05, base)
			a.head.rotation.x = -0.55
			for i in 2: a.reach(i, Vector3((i * 2 - 1) * 0.14, 0.3 + 0.12 * sin(t * 7.0 + i * PI), -0.44))
		"蹲哄":
			_crouch(a, 0.9, base)
			a.head.rotation.x = -0.25
			for i in 2: a.reach(i, Vector3((i * 2 - 1) * 0.2, 0.92, -0.44))
		"伸手":
			for i in 2: a.reach(i, Vector3((i * 2 - 1) * 0.1, 1.08, -0.5))
		"抱着":
			a.head.rotation.y = 0.35 * sin(t * 1.3)
			for i in 2: a.reach(i, Vector3((i * 2 - 1) * 0.08, 1.0, -0.26))
		"哭":
			a.bend(-0.22 - 0.05 * sin(t * 15.0))
			a.head.rotation.x = -0.35
			a.expression(0.1)
			for i in 2: a.reach(i, Vector3((i * 2 - 1) * 0.07, 1.36, -0.2))
		"鞠躬":
			a.bend(-0.5 * sin(clampf(t / 0.9, 0, 1) * PI))
		"拍手":
			var gap := 0.03 + 0.1 * absf(sin(t * 9.0))
			for i in 2: a.reach(i, Vector3((i * 2 - 1) * gap, 1.12, -0.34))
		"跳舞":
			a.position.y = base + absf(sin(t * 4.2)) * 0.07
			a.body.rotation.z = 0.16 * sin(t * 2.1)
			a.body.position = Actor.HIP - a.body.basis * Actor.HIP
			for i in 2: a.reach(i, Vector3((i * 2 - 1) * 0.42, 1.25 + 0.4 * sin(t * 4.2 + i * PI), -0.12))

func _crouch(a: Actor, angle: float, base: float) -> void:
	a.squat(angle)
	a.position.y = base - (Actor.HIP.y - 0.11) * (1 - cos(angle)) * a.scale.y

# ---------------------------------------------------------------- 玩家演出

func _lock() -> bool:
	var p: Player = life.player
	if busy or p.locked: return false
	busy = true
	p.locked = true
	_cam(0.0)
	return true

func _unlock() -> void:
	busy = false
	var p: Player = life.player
	if not is_instance_valid(p): return
	_cam(0.0)
	p.locked = false

func _cam(offset: float) -> void:
	var p: Player = life.player
	p.cam.position = Vector3(0, p._cam_y + offset, 0)

func _look(yaw: float, pitch: float) -> void:
	life.player.look_to(yaw + global_rotation.y, pitch)

## 每帧调一次 f(进度 0..1)，暂停时不走
func _during(sec: float, f: Callable) -> void:
	var t := 0.0
	while t < sec:
		await get_tree().process_frame
		if not is_inside_tree(): return
		if get_tree().paused: continue
		t = minf(sec, t + get_process_delta_time())
		f.call(t / sec)

func _hold(sec: float) -> void:
	await _during(sec, func(_k: float): pass)

## 玩家从 from 移到 to（局部坐标，脚底）。bob 是走路的颠簸，ease_in 越来越快，low 是镜头压低多少
func _glide(from: Vector3, to: Vector3, sec: float, bob := 0.0, ease_in := false, low := 0.0) -> void:
	var p: Player = life.player
	await _during(sec, func(k: float):
		p.global_position = to_global(from.lerp(to, k * k if ease_in else k))
		_cam(low + bob * absf(sin(k * sec * 9.0))))

func _teacher_talk() -> void:
	if _grab >= 0:
		_tell_teacher()
		return
	var who: String = teacher.get_meta("名字", "老师") if teacher else "老师"
	var line: String = TEACH[(life.day.date + int(life.day.hour * 3)) % TEACH.size()]
	if activity == "午睡": line = "嘘——小朋友们都在睡觉呢，快躺好"
	if activity == "六一": line = "别紧张，就像平时练的那样，爸爸妈妈都在下面看着你呢"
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
		_slides = 0
		_sand = 0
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
	if activity in ["户外", "画画"] and _grab < 0 and _grab_day != life.day.date and inside(): _maybe_grab(h)
	if activity == "户外": _wander(dt)
	if activity == "六一": _show_day()
	_animate(dt)
	if activity == "等家长":
		# 家长陆续把小朋友接走
		var gone := int((h - 16.25) / 0.25 * kids.size())
		for k in kids: k[0].visible = k[5] >= gone
	_guard()
	_pickup()

## 六一：小朋友在台前跳舞，家长拍手；轮到你上台时大家停下来看，演完一起鼓掌
func _show_day() -> void:
	var now := Time.get_ticks_msec() * 0.001
	var clap := now < _clap_until
	for k in kids:
		if _acts.has(k[0]): continue
		var m := "拍手" if clap else ("站" if busy else "跳舞")
		pose_mode(k[0], m, now + k[5] * 0.4, PI, 0.06)
	for a in parents:
		pose_mode(a, "拍手" if clap or not busy else "站", now * (1.0 if clap else 0.45) + a.position.x, 0.0, 0.06)

## 户外或画画开始一会儿后，有时会有小朋友来抢你的玩具。一天最多一回
func _maybe_grab(h: float) -> void:
	var start := 0.0
	for p in PLAN:
		if p[1] == activity: start = p[0]
	if h < start + 0.3: return
	_grab_day = life.day.date
	var rng := RandomNumberGenerator.new()
	rng.seed = story().seed * 31 + life.day.date
	if rng.randf() < 0.3:
		var i := rng.randi_range(0, kids.size() - 1)
		if kids[i][0].visible: start_grab(i)

func _wander(dt: float) -> void:
	var sliding := false
	for k in kids: sliding = sliding or (_acts.has(k[0]) and _acts[k[0]].q.any(func(s): return s.m == "滑"))
	for k in kids:
		var a: Actor = k[0]
		if _acts.has(a): continue
		var goal: Vector3 = k[2]
		var to := goal - a.position
		to.y = 0
		if to.length() < 0.2:
			k[3] -= dt
			a.pose(a.rotation.y, 0, 0, false, false)
			if k[3] <= 0:
				k[2] = Vector3(randf_range(5, 31), 0.06, randf_range(4.5, 13.5))
				k[3] = randf_range(1.0, 4.0)
				# 时不时有人去滑一趟滑梯，一次只上一个
				if not sliding and randf() < 0.2:
					sliding = true
					act(a, [{"m":"跑", "to":LADDER}, {"m":"爬", "from":LADDER, "to":TOP, "d":1.6},
						{"m":"站", "d":0.4, "yaw":PI / 2, "y":TOP.y}, {"m":"爬", "from":TOP, "to":CHUTE, "d":0.5},
						{"m":"滑", "from":CHUTE, "to":BOTTOM, "d":1.0}, {"m":"跑", "to":BOTTOM + Vector3(-1.2, -0.06, randf_range(-1.5, 1.5))}])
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
