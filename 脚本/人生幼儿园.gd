extends Node3D
## 人生模式的幼儿园一天：星河幼儿园。
## 家长送到园门口，园里按钟点过：早饭、户外游戏、午饭、午睡、下午画画和游戏，四点半家长来接。
## 可以和小朋友玩（玩到要好就结识第一批朋友）、自己爬上滑梯滑下来、在沙坑堆沙堡、拉着老师说话、吃饭、睡午觉，也可以趴在园门口哭着找妈妈。
## 这些都在园里亲身做，不锁人：只有坐上滑道往下滑的一秒多由滑梯带着走，别的时候想走就走。
## 小朋友、老师和家长是有动作的模型：会跑过来抢玩具、蹲下挖沙、自己去滑滑梯、哭、鞠躬、跳舞、拍手。
## 少量事件：户外和画画时小朋友会抢你的玩具；六一儿童节上午操场上演节目；生病了家里给请假（在 人生.gd）。
## 上学时间溜出园门会被老师领回来。
## 节点挂在 星河幼儿园 下面，坐标和 幼儿园造型.gd 一致：原点在西门，园子占 x 0..36、z -16..27，
## 三间活动室中心 x = 8 / 18 / 28，门在 z = -4，桌子在 z = -6.4 / -9.2，小床在 z -13.4..-11.6；操场在 z 4..14，
## 滑梯台子在 (25, 9)，梯子朝 +x、滑道朝 -x 落到 x≈20.8；沙坑 x 14..19.4、z 10..13.4。
const Story := preload("res://脚本/人生档案.gd")
const Npc:=preload("res://脚本/NPC人生接入.gd")
const Actor := preload("res://脚本/旅人.gd")
const Spot := preload("res://脚本/人生互动.gd")
const KIDS := 9
## 一天的安排：[开始钟点, 做什么]
const PLAN := [[7.0,"入园"],[7.5,"早饭"],[8.4,"早操"],[9.0,"户外"],[9.75,"数学"],[10.33,"语文"],[11.0,"午饭"],[12.0,"午睡"],[14.5,"画画"],[15.25,"户外"],[16.25,"等家长"],[16.5,"放学"]]
const SAY := {"入园":"早上好！快来找朋友吧","早操":"到操场跟我做操吧","数学":"一起来数数，看黑板上的题目","语文":"读拼音，拼出一个字","早饭":"早饭时间，小朋友们坐好吃早饭", "户外":"到操场上玩啦，滑梯排好队", "午饭":"洗手吃午饭咯",
	"午睡":"午睡时间到了，找到自己的小床躺好", "画画":"起床啦，回活动室画画", "等家长":"收拾好小书包，等爸爸妈妈来接",
	"六一":"六一儿童节快乐！爸爸妈妈都来看表演啦，小朋友们站好队，挨个上台"}
var staff := {}
var room
var yard
var welcome
var home
var leaving := false
var guardian: Actor
var hand
var escorts := []
var clock := 0.0
var holding := false
const TEACH := ["想妈妈了？四点半妈妈就来接你啦","慢慢吃，不着急","今天表现真棒，奖励你一朵小红花","鞋带开了，老师给你系上",
	"要和小朋友好好玩，不许抢玩具哦"]
const SLIDE_END := Vector3(20.2, 0.06, 9)
## 滑梯上的几处：梯子底、台子顶、滑道口、滑道底（局部坐标，脚底高度）
const LADDER := Vector3(28.9, 0.06, 9)
const TOP := Vector3(25.6, 1.56, 9)
const CHUTE := Vector3(24.3, 1.56, 9)
const BOTTOM := Vector3(20.8, 0.12, 9)
const SAND_COLOR := Color("d9bf80")
const STAGE := Vector3(16.4, 0.06, 6.6)
const SHOW_TIME := 4.0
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
var busy := false         # 正坐在滑道上往下滑
var _perf := -1.0         # 台前表演了几秒，-1 是没在演
var _perf_good := false
var activity := ""
var room_x := 8.0
var _played := {}
var _ate := false
var _napped := false
var _picked := -1
var _built_for := ""
var _day := -1
var _reminded := -1       # 哪天提醒过你东西忘拿了

func setup(owner_life: Control) -> void:
	life = owner_life
	name = "人生幼儿园"
	teacher_spot = Spot.make(self, Vector3.ZERO, Vector3(0.7, 1.8, 0.7), "拉着老师说话", _teacher_talk)
	bed_spot = Spot.make(self, Vector3.ZERO, Vector3(0.8, 0.6, 1.8), "躺到小床上睡午觉", _nap)
	meal_spot = Spot.make(self, Vector3.ZERO, Vector3(1.4, 0.8, 0.84), "吃饭", _eat)
	slide_spot = Spot.make(self, Vector3(24.9, 1.5, 9), Vector3(1.6, 1.2, 1.4), "坐上滑道滑下去", _slide)
	sand_spot = Spot.make(self, SAND, Vector3(5.4, 0.5, 3.4), "蹲下来玩沙子", _play_sand)
	cry_spot = Spot.make(self, Vector3(1.0, 0, 0), Vector3(1.2, 1.6, 3.6), "趴在园门口哭着找妈妈", _cry)
	show_spot = Spot.make(self, STAGE, Vector3(2.4, 1.6, 1.6), "站到台前表演节目", _perform)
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
		if is_instance_valid(room): room.stand()
		_clear()
		_built_for = key
	if is_instance_valid(home) and (not on or home.get_parent() != life.world.birth_home):
		if is_instance_valid(life.household) and home.get_parent() == life.world.birth_home:
			life.household.set_escort(-1)
		home.queue_free()
		home = null
	if on and life.world.birth_home and not is_instance_valid(home):
		home = preload("res://脚本/幼儿起居.gd").new()
		life.world.birth_home.add_child(home)
		home.setup(self)
	if on: _picked = story().get("接走日期",-1)
	holding = on and story().get("园内托管",false)
	_spots()

func _clear() -> void:
	for k in kids: k[0].queue_free()
	kids.clear()
	for a in staff.values() + escorts + [guardian, room, yard, welcome]:
		if is_instance_valid(a): a.queue_free()
	teacher = null
	guardian = null
	room = null
	yard = null
	staff.clear()
	escorts.clear()
	_day = -1
	_picked = -1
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
	return holding or Story.school_day(life.day.date) and h >= PLAN[0][0] and h < PLAN[-1][0]

func activity_at(h: float) -> String:
	if due(): return "等家长"
	var now := ""
	for p in PLAN:
		if h >= p[0]: now = p[1]
	if h >= 9 and h < 11.0 and Story.children_day(life.day.date): now = "六一"
	return now if h < PLAN[-1][0] and h >= PLAN[0][0] else ""

func inside() -> bool:
	if not enabled or not life.world.in_city: return false
	var p := to_local(life.player.global_position)
	return p.x > 0.3 and p.x < 36 and p.z > -16 and p.z < 27 and absf(p.y) < 3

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
		a.male = info.s == "男"
		a.long_hair = info.s == "女" and rng.randf() < 0.6
		a.trim = .9 if not a.long_hair else .45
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
	t.grown("小学老师", true, s.seed + 5, 29)
	add_child(t)
	teacher = t
	teacher.set_meta("名字", s.teachers[0].n if not s.teachers.is_empty() else "李老师")
	staff["班主任"] = teacher
	for row in [["数学","林老师","287d78"],["语文","苏老师","ce8037"],["体育","高老师","346ab4"]]:
		staff[row[0]] = adult(row[2],row[0] != "体育")
		staff[row[0]].set_meta("名字",row[1])
	Npc.class_roster(life.player.life,s,npc_school(),life.day.date,false,kids.size())
	for key in staff:
		var teacher_info:Dictionary={"n":staff[key].get_meta("名字","老师"),"k":key}
		var tp:=Npc.teacher(life.player.life,s,teacher_info,npc_school(),life.day.date)
		if not tp.is_empty():
			for child_row in kids:
				var child:=Npc.mate(life.player.life,s,child_row[1],npc_school(),life.day.date)
				if not child.is_empty():Npc.link(life.player.life,tp.id,child.id,"学生",life.day.date)
	guardian = kin()
	guardian.hide()
	leaving = false
	hand = Spot.make(guardian,Vector3.ZERO,Vector3(.7,1.8,.7),"",meet)
	for i in kids.size(): escorts.append(adult(["745679","477986","bc7848"][i%3],i%2==0))
	room = preload("res://脚本/幼儿活动室.gd").new()
	yard = preload("res://脚本/幼儿操场.gd").new()
	welcome = preload("res://脚本/幼儿迎新.gd").new()
	for node in [room,yard,welcome]:
		add_child(node)
		node.setup(self)
	activity = ""

## 来接送的家长，和家里的是同一个人
func kin() -> Actor:
	var a := Actor.new()
	a.look = preload("res://脚本/父母造型.gd").of(story(), life.household.NAMES.find(carer()), life.years())
	a.scale = Vector3.ONE * a.look.height
	add_child(a)
	a.hide()
	return a

func adult(color: String, hair: bool) -> Actor:
	var a := Actor.new()
	a.coat = Color(color)
	a.long_hair = hair
	a.gear = false
	a.grown("小学老师" if hair else "公务员", hair, color.hash(), 31)
	add_child(a)
	a.hide()
	return a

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
	var previous_helper: Actor = staff["班主任"]
	var from_helper := previous_helper.position
	var walking := activity != "" and what != "六一" and activity != "六一"
	clock = 0
	activity = what
	_ate = false
	yard.stop()
	for a in escorts: a.hide()
	teacher = staff.get(what,staff["体育"] if what in ["早操","户外"] else staff["班主任"])
	room.change()
	for t in staff.values():
		if t != teacher: t.hide()
	var start := teacher.position if teacher.visible else Vector3(room_x,.1,-3)
	teacher.show()
	_played.clear()
	_grab = -1
	var parent_action: Dictionary = _acts.get(guardian,{})
	_acts.clear()
	if not parent_action.is_empty(): _acts[guardian] = parent_action
	_perf = -1.0
	for a in parents: a.visible = what == "六一"
	if what == "六一" and parents.is_empty(): _audience()
	if what in ["数学","语文","早操","户外"]:
		var helper: Actor = staff["班主任"]
		helper.show()
		var pos := Vector3(room_x+1.7,.1,-5.05) if what in ["数学","语文"] else Vector3(19.9,.08,10.1)
		_stand(helper,pos,0)
		if walking:
			helper.position = from_helper
			act(helper,_route(helper.position,pos))
	for k in kids:
		k[4].label = ("和%s悄悄说话" if what=="午睡" else "和%s玩") % k[1].n
		var old: Vector3 = k[0].position
		var move: bool = walking and k[0].visible
		_put(k, what, true)
		if move and old.distance_to(k[0].position) > .5:
			var dest: Vector3 = k[0].position
			_stand(k[0],old,0)
			act(k[0],[{"m":"站","d":k[5]*.11}] + _route(old,dest))
	if teacher:
		match what:
			"六一": _stand(teacher, Vector3(11.0, 0.06, 6.4), -PI / 2)
			"入园": _stand(teacher,Vector3(2,.08,1.4),PI/2)
			"早操","户外": _stand(teacher, Vector3(18, 0.06, 4.5), PI)
			"等家长": _stand(teacher, Vector3(1.6, 0.06, 0), -PI / 2)
			_: _stand(teacher, Vector3(room_x, 0.1, -10.6 if what != "午睡" else -5.0), PI if what != "午睡" else 0.0)
		if walking:
			var end := teacher.position
			teacher.position = start
			act(teacher,_route(start,end))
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
		"早操": _stand(a,Vector3(16+i%3*2,.08,6+i/3*1.4),0)
		"入园": _stand(a,Vector3(4+i*1.25,.08,1.75),0)
		"早饭","午饭","画画","数学","语文":
			var seat: Array = _table_seat(i + 1)
			a.position = Vector3(seat[0].x, 0.49 - 0.83 * a.scale.y, seat[0].z)
			a.sit(seat[1], 0.2)
		"户外":
			if fresh: a.position = Vector3(6 + 2.7*i,.08,randf_range(5,7))
			a.position.y = 0.06
			k[2] = a.position
			k[3] = randf() * 2.0
			a.pose(randf() * TAU, 0, 0, false, false)
		"午睡":
			a.pose(0,0,0,false,false)
			a.position = (room.cot(i) if i >= 5 else _bed(i+1)) + Vector3(0,.1,-.85)
			a.rotation = Vector3(PI / 2, 0, 0)
			for eye in a.eyes: eye.scale.y = 0.004
		"等家长":
			a.position = Vector3(2.8+i*.95,.08,1.3)
			a.pose(PI / 2 + randf_range(-0.4, 0.4), 0, 0, false, false)

func _spots() -> void:
	var on := enabled and school_time() and teacher != null
	for k in kids: k[4].collision_layer = 2 if on and k[0].visible else 0
	teacher_spot.collision_layer = 2 if on else 0
	if teacher: teacher_spot.position = teacher.position
	bed_spot.collision_layer = 2 if on and activity == "午睡" and not _napped else 0
	bed_spot.position = _bed(0) - Vector3(0, 0.39, 0)
	meal_spot.collision_layer = 2 if on and activity == "午饭" and not _ate else 0
	var seat: Array = _table_seat(0)
	meal_spot.position = Vector3(seat[0].x, 0.1, seat[0].z)
	slide_spot.collision_layer = 2 if on and activity == "户外" else 0
	sand_spot.collision_layer = 2 if on and activity == "户外" else 0
	cry_spot.collision_layer = 2 if on and activity not in ["等家长", "午睡"] else 0
	show_spot.collision_layer = 2 if on and activity == "六一" and _shown != life.day.date and _perf < 0 else 0
	if not teacher: return
	var who: String = teacher.get_meta("名字", "老师")
	teacher_spot.label = ("告诉%s：%s抢我的%s" % [who, kids[_grab][1].n, _toy]) if _grab >= 0 else ("向%s问好" % who if activity == "入园" else "和%s说话" % who)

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
		if i in [3, 4] and Story.at_home(story(), i - 3): a.look = preload("res://脚本/父母造型.gd").of(story(), i - 3, life.years())  # 自己的爸妈站在正中间
		else: a.grown(["会计", "公务员", "律师"][i % 3] if a.long_hair else ["公务员", "事业单位职员", "开出租的"][i % 3], a.long_hair, rng.randi(), 33)
		add_child(a)
		a.position = Vector3(13.0 + i * 1.1, 0.06, 9.3 + rng.randf_range(-0.15, 0.1))
		a.pose(0, 0, 0, false, false)
		parents.append(a)

# ---------------------------------------------------------------- 互动

func npc_school()->String:return "幼儿园"

func _play(i: int) -> void:
	if is_instance_valid(room) and room.workshop.role<0 and not yard.owns(i) and room.puzzle.interact(i): return
	var k: Array = kids[i]
	var info: Dictionary = k[1]
	var np:=Npc.mate(life.player.life,story(),info,npc_school(),life.day.date)
	Npc.encounter(life.player.life,np,life.day.date,npc_school(),"共同玩耍","同学","合作" if i!=_grab else "冲突")
	if i == _grab:
		_snatch()
		return
	if yard.interact(i) or room.interact(i): return
	if _played.has(i):
		life.hud.say("%s跑去找别的小朋友玩了" % info.n, 3)
		return
	_played[i] = true
	var s := story()
	info.f = clampi(info.f + 5 + int(s.skills["社交"] / 25), 0, 100)
	s.skills["社交"] = minf(100, s.skills["社交"] + 0.4)
	life.player.life.change(5, 6)
	var line: String = ["我刚刚看到一只小蜗牛！","你喜欢红色还是蓝色？","等一会儿我们一起玩吧！"][i%3]
	if activity == "午睡": line = "嘘……我梦见沙堡长出翅膀啦。"
	elif activity in ["数学","语文"]: line = "老师在看我们，先听讲吧！"
	elif activity == "午饭" and not _ate and not room.shared:
		line = "谢谢你分给我一口！"
		room.share(i)
	elif activity == "早饭": line = "我喜欢吃鸡蛋，你呢？"
	elif activity != "六一" and not _acts.has(k[0]):
		act(k[0],_visit(k[0],to_local(life.player.global_position),[{"m":"拍手","d":1.6}]))
	_befriend(info)
	life.hud.say("%s：%s" % [info.n,line],4)

## 头一回要好到 70，记进人生记事：这就是第一批朋友
func _befriend(info: Dictionary) -> void:
	if info.f < 70 or info.get("好", false): return
	info["好"] = true
	var np:=Npc.mate(life.player.life,story(),info,npc_school(),life.day.date)
	Npc.encounter(life.player.life,np,life.day.date,npc_school(),"成为好朋友","朋友","帮助")
	var count := 0
	for m in story().mates:
		if m.get("好", false): count += 1
	Story.remember(story(), life.day.date, "在幼儿园认识了%s朋友%s" % ["第一个好" if count == 1 else "好", info.n])

## 自己从梯子爬上台子，在滑道口按 E 坐下滑下去
func _slide() -> void:
	var s := story()
	var p: Player = life.player
	if to_local(p.global_position).y < 1.2:
		life.hud.say("先从梯子爬到滑梯顶上", 3)
		return
	if busy or p.locked: return
	_slides += 1
	s.skills["运动"] = minf(100, s.skills["运动"] + 0.15)
	if _slides > 4: life.player.life.change(3, -3)
	else: life.player.life.change(5, 5)
	# 坐下来往下滑，镜头压低，越滑越快；滑到底就站起来自己走
	busy = true
	p.locked = true
	_look(PI / 2, -0.3)
	await _glide(Vector3(CHUTE.x, CHUTE.y, CHUTE.z), BOTTOM, 1.0, 0.0, true, -0.45)
	await _glide(BOTTOM, SLIDE_END, 0.3, 0.0, false, -0.45)
	_cam(0.0)
	busy = false
	if is_instance_valid(p): p.locked = false
	var lines := ["呼——一下就滑到了底","排在后面的小朋友喊：快点快点！","你张着手滑下来，老师说要坐稳"]
	life.hud.say("已经滑了好多趟，腿都爬软了" if _slides > 4 else lines[(_slides - 1) % 3], 3)

## 在沙坑里按一下挖一下，沙堡一点点堆高，走开再回来接着堆
func _play_sand() -> void:
	var s := story()
	life.player.life.change(4, -4)
	var here := to_local(life.player.global_position)
	var spot := Vector3(clampf(here.x, 14.4, 19.0), 0.13, clampf(here.z, 10.4, 13.0))
	var castle: Node3D = null
	for c in _castles:
		if c.position.distance_to(spot) < 1.2: castle = c
	if castle == null:
		if _castles.size() >= 4:
			life.hud.say("沙坑里已经堆满了沙堡，手上、鞋里全是沙子", 3)
			return
		castle = _castle(spot)
	var grow: int = castle.get_meta("层", 0) + 1
	castle.set_meta("层", grow)
	castle.scale = Vector3.ONE * minf(1.0, grow / 3.0)
	if grow > 3:
		life.hud.say("沙堡已经堆好了，你拍拍城墙，又插上一根小树枝", 3)
		return
	_sand += 1
	life.player.life.change(5, 3)
	s.skills["手艺"] = minf(100, s.skills["手艺"] + 0.1)
	var line: String = ["你蹲下来挖了一铲沙，拍成一个小土堆","你给沙堆捏出了尖顶","沙堡堆好了，还挖了一圈护城河"][grow - 1]
	# 沙坑附近的小朋友会凑过来一起挖
	if grow == 1:
		for k in kids:
			if k[0].visible and not _acts.has(k[0]) and not yard.owns(k[5]) and k[0].position.distance_to(SAND) < 6.0:
				k[1].f = clampi(k[1].f + 3, 0, 100)
				_befriend(k[1])
				line = "%s凑过来，蹲在旁边和你一起挖" % k[1].n
				var by := castle.position + Vector3(0.5, -0.07, -0.15)
				act(k[0], _route(k[0].position, by) + [{"m":"挖沙", "d":2.5, "yaw":_yaw_to(by, castle.position),"castle":castle}])
				break
	life.hud.say(line, 3)

## 沙坑里堆起来的沙堡，当天一直留着
func _castle(at: Vector3) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	root.position = at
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
	for part in [[Vector3(0, 0.08, 0), pile], [Vector3(0, 0.22, 0), tower], [Vector3(0.12, 0.07, 0.08), tower], [Vector3(-0.12, 0.07, 0.06), tower]]:
		var m := MeshInstance3D.new()
		m.mesh = part[1]
		m.position = part[0]
		root.add_child(m)
	_castles.append(root)
	return root

## 扒着园门哭，老师跑过来蹲下哄。哭完想去哪就去哪
func _cry() -> void:
	var s := story()
	var who := "妈妈" if Story.at_home(s, 1) else ("爸爸" if Story.at_home(s, 0) else "奶奶")
	var teacher_name: String = teacher.get_meta("名字", "老师") if teacher else "老师"
	life.player.life.change(5, 4)
	if _cried == life.day.date:
		life.hud.say("你又哭了一会儿。%s：%s四点半就来，我们先去玩滑梯好不好" % [teacher_name, who], 4)
	else:
		_cried = life.day.date
		var first: bool = not s.memories.any(func(m): return "哭着找" in m[1])
		if first: Story.remember(s, life.day.date, "在幼儿园门口哭着找%s，%s抱了你好久" % [who, teacher_name])
		life.hud.say("你扒着园门哭着喊%s。%s跑过来蹲下给你擦眼泪：%s下午就来接你" % [who, teacher_name, who], 5)
	var me := to_local(life.player.global_position)
	me.y = 0.06
	if teacher and not _acts.has(teacher): act(teacher, _visit(teacher, me, [{"m":"蹲哄", "d":3.5}]))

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
		act(a, [{"m":"伸手", "d":1.0, "yaw":_yaw_to(a.position, to_local(life.player.global_position))}, {"m":"抱着", "d":1.2, "yaw":a.rotation.y + PI}])
	else:
		info.f = clampi(info.f - 8, 0, 100)
		life.player.life.change(5, -4)
		life.hud.say("你和%s扭成一团，两个人都哭了。%s把你们拉开：有话好好说，不许抢" % [info.n, who], 5)
		act(a, [{"m":"哭", "d":3.6, "yaw":a.rotation.y}])
		if teacher: act(teacher, _visit(teacher, a.position, [{"m":"蹲哄", "d":2.2}]))
	_end_grab()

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

## 站到台前按 E 开始演，演完台下鼓掌。演到一半走开就算跑下了台
func _perform() -> void:
	if _shown == life.day.date or _perf >= 0: return
	var s := story()
	var best := "社交"
	for k in SHOW:
		if s.skills[k] > s.skills[best]: best = k
	var rng := RandomNumberGenerator.new()
	rng.seed = s.seed + life.day.date
	_perf_good = s.skills[best] + rng.randf_range(-15, 15) >= 45
	_perf = 0.0
	life.hud.say("%s：下面请%s小朋友表演！你%s……" % [teacher_name(), s.name, SHOW[best]], 4)
	_spots()

func _perform_tick(dt: float) -> void:
	if _perf < 0: return
	_perf += dt
	var s := story()
	var here := to_local(life.player.global_position)
	var left: bool = Vector2(here.x - STAGE.x, here.z - STAGE.z).length() > 2.5
	if not left and _perf < SHOW_TIME: return
	_perf = -1.0
	_shown = life.day.date
	var best := "社交"
	for k in SHOW:
		if s.skills[k] > s.skills[best]: best = k
	var act_name: String = SHOW[best]
	var who := "妈妈" if Story.at_home(s, 1) else ("爸爸" if Story.at_home(s, 0) else "奶奶")
	_clap_until = Time.get_ticks_msec() * 0.001 + 4.0
	if left:
		life.player.life.change(5, -2)
		Story.remember(s, life.day.date, "六一儿童节在幼儿园表演到一半跑下了台")
		life.hud.say("你演到一半跑下了台，台下的家长都笑了，还是给你鼓了鼓掌", 4)
		_spots()
		return
	s.skills[best] = minf(100, s.skills[best] + 0.6)
	s.skills["社交"] = minf(100, s.skills["社交"] + 0.4)
	life.player.life.change(5, 8 if _perf_good else 2)
	Story.remember(s, life.day.date, "六一儿童节在幼儿园%s%s" % [act_name, "，台下掌声一片" if _perf_good else "，中间忘了词"])
	if _perf_good: life.hud.say("演完了！台下的家长使劲鼓掌，%s举着手机给你录像" % who, 5)
	else: life.hud.say("中间愣住了一下，老师在旁边小声提醒。演完大家还是给你鼓了掌", 5)
	_spots()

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
	var home: Array = _home.get(a, [a.position, a.rotation.y]) if a in staff.values() else [a.position,a.rotation.y]
	return _route(a.position, near_at) + what + _route(near_at, home[0]) + [{"m":"站", "d":0.05, "yaw":home[1]}]

## 屋里屋外之间走活动室的门，绕开桌子、滑梯
func _route(from: Vector3, to: Vector3) -> Array:
	return get_parent().way(from, to).map(func(p): return {"m":"跑", "to":p})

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
			"坐玩具":
				done = st.t >= step.d or not get_parent().toys.put(a, step.seat)
				if done:
					a.position = step.seat.step
					if step.seat.guest == a: step.seat.guest = null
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
			if step.has("castle") and is_instance_valid(step.castle):
				var castle: Node3D = step.castle
				var level: int = castle.get_meta("层",1)
				if level<3:
					castle.set_meta("层",level+1)
					castle.scale = Vector3.ONE*(level+1)/3.0
			st.q.pop_front()
			st.t = 0.0

## 动作串走完：回到这项活动该在的样子
func _settle(a: Actor) -> void:
	for k in kids:
		if k[0] == a:
			if activity == "等家长" and a.position.x < -3: return
			if activity == "户外":
				_put(k, "户外")
			elif activity != "":
				_put(k, activity)
			return
	if a == guardian:
		if leaving:
			guardian.hide()
			leaving = false
		else: a.pose(_yaw_to(a.position,to_local(life.player.global_position)),0,0,false,false)
		return
	if a in escorts: return
	if _home.has(a):
		a.position = _home[a][0]
		a.pose(_home[a][1], 0, 0, false, false)

## 原地的姿势。t 是这个动作做了几秒，base 是脚底高度
func pose_mode(a: Actor, m: String, t: float, yaw: float, base: float) -> void:
	a.pose(yaw, 0, 0, false, false)
	a.position.y = base
	match m:
		"挥手":
			a.reach(1,Vector3(.44+.19*sin(t*10),1.78,-.24))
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

## 玩家从 from 移到 to（局部坐标，脚底）。bob 是走路的颠簸，ease_in 越来越快，low 是镜头压低多少
func _glide(from: Vector3, to: Vector3, sec: float, bob := 0.0, ease_in := false, low := 0.0) -> void:
	var p: Player = life.player
	await _during(sec, func(k: float):
		p.global_position = to_global(from.lerp(to, k * k if ease_in else k))
		_cam(low + bob * absf(sin(k * sec * 9.0))))

func _teacher_talk() -> void:
	if is_instance_valid(teacher):
		for key in staff:
			if staff[key]==teacher:
				var np:=Npc.teacher(life.player.life,story(),{"n":teacher.get_meta("名字","老师"),"k":key},npc_school(),life.day.date)
				Npc.encounter(life.player.life,np,life.day.date,npc_school(),"向老师说话","学生")
				break
	if activity=="早操":
		yard.copy_move()
		return
	if activity in ["数学","语文"]:
		life.hud.say(teacher_name()+"："+room.board.text.replace("\n","  ")+"  试试举起答案卡。",4)
		return
	if activity=="入园":
		act(teacher,[{"m":"蹲哄","d":1.5,"yaw":PI/2}])
		life.hud.say(teacher_name()+"：早上好！今天也来找朋友啦。",3)
		return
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
	if activity=="午睡" and not _napped: room.rest.toggle()

# ---------------------------------------------------------------- 每帧

func _process(dt: float) -> void:
	if not enabled or get_tree().paused: return
	var h: float = life.day.hour
	if _day != life.day.date:
		for c in _castles: c.queue_free()
		_castles.clear()
		_played.clear()
		_day = life.day.date
		_ate = false
		_napped = false
		_slides = 0
		_sand = 0
	if inside() and school_time() and not holding and _picked != life.day.date:
		holding = true
		story()["园内托管"] = true
		story()["入园日期"] = life.day.date
	var on := school_time()
	if near() and on and kids.is_empty(): _build()
	if on and near() and not story().has("迎新日") and (inside() or to_local(life.player.global_position).length()<4):
		story()["迎新日"] = life.day.date if not story().has("接走日期") else -1
	if kids.is_empty(): return
	var now := activity_at(h) if on else ""
	if now != activity:
		if now == "":
			for k in kids: k[0].hide()
			for t in staff.values(): t.hide()
			_acts.clear()
			leaving = false
			for a in escorts: a.hide()
			yard.stop()
			room.disable()
			welcome.enable(false)
			activity = ""
			_spots()
		else:
			_place(now)
			if inside():
				story().class_today += 1
				if SAY.has(now): life.hud.say("%s：%s" % [teacher.get_meta("名字", "老师"), SAY[now]], 4)
	if activity in ["户外", "画画"] and yard.game=="" and room.workshop.role<0 and not room.puzzle.engaged() and _grab < 0 and _grab_day != life.day.date and inside(): _maybe_grab(h)
	if activity == "户外" and near(): _wander(dt)
	if activity == "六一": _show_day()
	_perform_tick(dt)
	_animate(dt)
	if activity != "" and near():
		clock += dt
		teacher_spot.position = teacher.position
		var helper: Actor = staff["班主任"]
		if teacher != helper and not _acts.has(helper):
			helper.pose(_yaw_to(helper.position,kids[int(clock/4)%kids.size()][0].position),0,0,false,false)
			helper.head.rotation.y = .2*sin(clock)
		welcome.tick(dt)
		room.tick(dt)
		yard.tick(dt)
		if activity == "等家长": dismiss()
	_guard()
	_pickup()

## 六一：小朋友在台前跳舞，家长拍手；轮到你上台时大家停下来看，演完一起鼓掌
func _show_day() -> void:
	var now := Time.get_ticks_msec() * 0.001
	var clap := now < _clap_until
	for k in kids:
		if _acts.has(k[0]): continue
		var m := "拍手" if clap else ("站" if _perf >= 0 else "跳舞")
		pose_mode(k[0], m, now + k[5] * 0.4, PI, 0.06)
	for a in parents:
		pose_mode(a, "拍手" if clap or _perf < 0 else "站", now * (1.0 if clap else 0.45) + a.position.x, 0.0, 0.06)

## 户外或画画开始一会儿后，有时会有小朋友来抢你的玩具。一天最多一回
func _maybe_grab(h: float) -> void:
	var start := 0.0
	for p in PLAN:
		if p[1] == activity and p[0]<=h: start = p[0]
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
		if _acts.has(a) or yard.owns(k[5]): continue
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
				if k[5] == 8 and not _acts.has(kids[7][0]) and randf()<.45:
					var friend: Actor = kids[7][0]
					var pos := Vector3(11,.08,11.5)
					act(a,_route(a.position,pos)+[{"m":"拍手","d":3,"yaw":-PI/2}])
					act(friend,_route(friend.position,pos+Vector3.RIGHT)+[{"m":"拍手","d":3,"yaw":PI/2}])
				elif k[5] in [6,7] and randf()<.55:
					var by := Vector3(15+k[5]%2*2,.08,11)
					act(a,_route(a.position,by)+[{"m":"挖沙","d":4,"yaw":PI}])
				elif randf() < 0.25 and get_parent().done and get_parent().toys.free_seat():
					ride(k, get_parent().toys.free_seat(), randf_range(8, 16))
				elif not sliding and randf() < 0.2:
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

## 去南边坐秋千、跷跷板、转椅，坐够了再回来
func ride(k: Array, seat, sec: float) -> void:
	if kids.any(func(o): return _acts.has(o[0]) and _acts[o[0]].q.any(func(s): return s.get("seat") == seat)): return
	act(k[0], _route(k[0].position, seat.step) + [{"m":"坐玩具", "seat":seat, "d":sec}] + _route(seat.step, k[2]))

## 玩家坐上跷跷板，叫个小朋友来坐另一头
func join(seat) -> void:
	if activity != "户外": return
	for k in kids:
		if _acts.has(k[0]) or yard.owns(k[5]): continue
		ride(k, seat, 30.0)
		return

func carer() -> String:
	return "妈妈" if Story.at_home(story(),1) else ("爸爸" if Story.at_home(story(),0) else "奶奶")

func due() -> bool:
	return holding and (life.day.hour >= 16.5 or story().get("入园日期") != life.day.date)

func _guard() -> void:
	if not holding or life.player.locked or not life.world.in_city or not near(): return
	if not inside():
		life.player.global_position = to_global(Vector3(1.45,.2,0))
		life.hud.say("到园门口找%s，牵好手再一起回家。" % carer(),3)

func dismiss() -> void:
	for k in kids:
		var i: int = k[5]
		var a: Actor = k[0]
		var parent: Actor = escorts[i]
		if clock < i*2.0 or not a.visible or _acts.has(a): continue
		if not parent.visible:
			parent.show()
			_stand(parent,Vector3(-4,.08,-.65),-PI/2)
			act(parent,_route(parent.position,Vector3(a.position.x,.08,.55)))
		elif not _acts.has(parent):
			if a.position.x < -3:
				a.hide()
				parent.hide()
				k[4].collision_layer = 0
			else:
				act(a,_route(a.position,Vector3(-4,.08,1.25)))
				act(parent,_route(parent.position,Vector3(-4,.08,.55)))

func farewell(world_at: Vector3) -> void:
	if not is_instance_valid(guardian) or leaving: return
	leaving = true
	guardian.show()
	hand.collision_layer = 0
	var at := to_local(world_at)
	at.y = .08
	guardian.position = at
	var yaw := _yaw_to(at,to_local(life.player.global_position))
	act(guardian,[{"m":"挥手","d":2.2,"yaw":yaw}]+_route(at,Vector3(-5,.08,-1.2)))

func _pickup() -> void:
	if leaving and not due(): return
	if leaving:
		guardian.hide()
		leaving = false
	var drop: bool = home.destination=="" and not holding and school_time() and life.day.hour < 11.5 and near()
	if (due() or drop) and (not guardian.visible or (due() and guardian.position.x<.5 and not _acts.has(guardian))):
		guardian.show()
		_stand(guardian,Vector3(-3,.08,-1.22),-PI/2)
		act(guardian,_route(guardian.position,Vector3(1.35 if due() else -.6,.08,-1.22)))
		if due(): life.hud.say("%s来接你了！去园门口牵手回家。" % carer(),5)
	elif holding and guardian.visible and not due():
		farewell(guardian.global_position)
		return
	elif not due() and not drop:
		guardian.hide()
		_acts.erase(guardian)
	hand.collision_layer = 2 if guardian.visible else 0
	hand.label = "牵着%s回家" % carer() if due() else "和%s说再见" % carer()

func meet() -> void:
	if life.player.locked or not guardian.visible or guardian.global_position.distance_to(life.player.global_position) > 3: return
	if not due():
		life.hud.say("%s：进去和老师打个招呼吧，放学我还在这里等你。" % carer(),4)
		return
	if guardian.position.x < .5: return
	if life.keep.in_kinder() and _reminded != life.day.date:
		_reminded = life.day.date
		life.hud.say("%s：你的%s还在里头呢，要不要去拿？不拿就让它在这儿睡一晚" % [carer(), life.keep.toy.title], 5)
		return
	_picked = life.day.date
	story()["接走日期"] = _picked
	holding = false
	story()["园内托管"] = false
	guardian.hide()
	home.journey("出生的家")
