extends "res://脚本/坐处.gd"
## 辅食：满六个月，饭桌边多了一把餐椅。大人舀一勺递到嘴边，按 W 凑过去才吃得着；把头扭开就是不吃，点一下空格能噗出来。
## 勺子能抢过来自己喂，碗里能抓，抓急了整碗扣到地上。你爱吃什么、不爱吃什么，是这一口一口攒出来的，大人记得住。
## 不会一坐到底：打挺就抱下来，哭一声也行。
const FOODS := {
	"米糊":[.5, Color("f1e6cb"), "稠稠的，有股米香"],
	"南瓜泥":[.5, Color("e8963a"), "甜丝丝的，沙沙的"],
	"苹果泥":[.5, Color("ead58c"), "酸酸甜甜，舌头一缩"],
	"蛋黄泥":[.6, Color("f0bd3e"), "干干的，糊在上牙膛"],
	"菠菜泥":[.6, Color("6d9440"), "一股青草味"],
	"鱼肉泥":[.75, Color("e6dccb"), "鲜鲜的，一抿就化"]}
const SEAT := .47
const TRAY := .655
const BOWL := Vector3(.0, TRAY, -.27)
const ENOUGH := 8            ## 几口就饱了

var food := ""
var left := 0.0              # 碗里还剩几成
var bites := 0
var phase := ""              # 舀、送、等、收、自己、空（没勺了）
var loaded := false          # 你手里那把勺盛着饭
var spoon: RigidBody3D = null   # 抢到手的勺子
var mouthful := 0.0          # 嘴里这口还含着几秒
var no := 0                  # 连着几回不吃

var _t := 0.0
var _tip := Vector3.ZERO     # 勺尖在哪（世界坐标）
var _hand := Vector3.ZERO
var _away := 0.0
var _toward := 0.0
var _grabs := 0
var _refills := 0
var _swapped := false
var _fed := -9.0             # 上回吃是什么时候
var _bowl: Node3D
var _mush: MeshInstance3D
var _dab: MeshInstance3D
var _mess: Array[CPUParticles3D] = []
var _on_spoon := Mark.new()
var _on_bowl := Mark.new()
var _cook := ""

func _init() -> void:
	title = "餐椅"
	young = .5
	half = Vector2(.24, .34)
	gap = .34
	back = .05
	_on_spoon.words = func() -> String: return "抢勺子"
	_on_spoon.act = snatch
	_on_bowl.words = func() -> String: return "伸手抓一把"
	_on_bowl.act = dig
	add_child(_on_spoon)
	add_child(_on_bowl)

func rank(at: Vector3) -> float:   # 挨着饭桌
	var table: Vector3 = home.spots["饭桌0"].look if home.spots.has("饭桌0") else home.spots["灶台"].look
	return Vector2(at.x - table.x, at.z - table.z).length()

func seat_y() -> float: return SEAT

func build() -> void:
	var s := Shaper.quick()
	var wood: Color = home.wood.lightened(.3)
	var dark := wood.darkened(.18)
	for x: float in [-1, 1]:
		for z: float in [-1, 1]: s.tube(Vector3(.215 * x, 0, .235 * z), Vector3(.165 * x, SEAT, .15 * z), .015, .017, 12, Shaper.WOOD, wood, true)
		s.tube(Vector3(.19 * x, .235, -.19), Vector3(.19 * x, .235, .19), .010, .010, 8, Shaper.WOOD, dark)
		s.tube(Vector3(.165 * x, SEAT, .15), Vector3(.165 * x, .90, .19), .015, .013, 12, Shaper.WOOD, wood, true)
		s.tube(Vector3(.165 * x, TRAY - .015, .165), Vector3(.165 * x, TRAY - .015, -.2), .012, .012, 10, Shaper.WOOD, wood)
		s.tube(Vector3(.165 * x, SEAT, -.13), Vector3(.165 * x, TRAY - .015, -.13), .011, .011, 8, Shaper.WOOD, wood)
	for z: float in [-.2, .2]: s.tube(Vector3(-.195, .16, z * 1.05), Vector3(.195, .16, z * 1.05), .010, .010, 8, Shaper.WOOD, dark)
	s.box(-.185, SEAT - .022, -.17, .185, SEAT, .17, Shaper.WOOD, wood)
	s.box(-.15, .25, -.29, .15, .266, -.18, Shaper.WOOD, dark)   # 搁脚的横板
	for i in 3: s.box(-.16, .60 + .1 * i, .165 + .012 * i, .16, .665 + .1 * i, .178 + .012 * i, Shaper.WOOD, dark if i % 2 else wood)
	s.ell(Vector3(0, SEAT + .008, .01), Vector3(.15, .016, .14), 24, 6, Shaper.CLOTH, home.fabric.lightened(.25))
	# 托盘：浅浅一圈边
	s.box(-.20, TRAY - .014, -.39, .20, TRAY - .002, -.135, Shaper.PLAIN, Color("bfe0da"))
	for q in [[-.21, -.40, .21, -.385], [-.21, -.14, .21, -.128], [-.21, -.40, -.197, -.128], [.197, -.40, .21, -.128]]:
		s.box(q[0], TRAY - .016, q[1], q[2], TRAY + .012, q[3], Shaper.PLAIN, Color("e9a24a"))
	part(s)
	solid(Vector3(.42, SEAT, .44), Vector3(0, SEAT / 2, 0))
	solid(Vector3(.40, .014, .26), Vector3(0, TRAY - .009, -.262))
	solid(Vector3(.36, .34, .03), Vector3(0, .74, .18))
	_bowl = Node3D.new()
	_bowl.name = "碗"
	prop.add_child(_bowl)
	s = Shaper.quick()
	s.lathe(Vector3.ZERO, [[0, 0], [.032, 0], [.036, .006], [.054, .034], [.058, .044], [.0555, .046], [.052, .036], [.034, .010], [0, .008]], 28, Shaper.GLOSS, Color("fbf7ee"))
	s.lathe(Vector3.ZERO, [[.0553, .034], [.0587, .0415], [.0587, .0435]], 28, Shaper.GLOSS, Color("5b9bb8"))
	part(s, _bowl)
	_mush = MeshInstance3D.new()
	_bowl.add_child(_mush)
	_dab = MeshInstance3D.new()   # 你抢来的勺子上那一口
	var ball := SphereMesh.new()
	ball.radius = .012
	ball.height = .016
	_dab.mesh = ball
	home.add_child(_dab)
	_dab.hide()
	_mess.clear()
	_clear_table()

func _clear() -> void:
	if is_instance_valid(_dab): _dab.queue_free()
	_drop_spoon()
	super()

func _clear_table() -> void:
	food = ""
	phase = ""
	left = 0.0
	loaded = false
	mouthful = 0.0
	if is_instance_valid(_bowl): _bowl.hide()
	if is_instance_valid(_dab): _dab.hide()

func _drop_spoon() -> void:
	if is_instance_valid(spoon):
		if hands.grasp == spoon: hands.let_loose()
		if nurse._item == spoon: nurse._item = null
		hands.toys.erase(spoon)
		spoon.queue_free()
	spoon = null
	loaded = false

func help() -> Dictionary:
	return {"按住 W":"凑过去吃", "扭头":"不吃", "E":"抢勺子、抓碗", "按住 S":"要下来", "按住空格":"哭"}

# ───────── 什么时候吃 ─────────
func ready_to() -> bool:
	return is_instance_valid(prop) and not on and life.at_home()

func offer() -> String: return "拍拍餐椅" if patted() else ""

func aim() -> Node3D:
	if not on: return reach_out(TRAY)
	if hands.grasp != null: return null
	var bowl := _bowl.global_position + Vector3.UP * .03
	var spoon_near: bool = phase in ["送", "等"] and facing(_tip, .3, .75)
	if _bowl.visible and left > .05 and facing(bowl, .3, .9):   # 勺子、碗离得近，看得更正的算
		if not spoon_near or _off(bowl) < _off(_tip): return _on_bowl
	return _on_spoon if spoon_near else null

func _off(at: Vector3) -> float: return (at - player.cam.global_position).angle_to(-player.cam.global_basis.z)

func pat() -> void:
	if not patted(): return
	play("咚", 1.5)
	var p = helper()
	if p == null: return nurse._say("你把餐椅拍得啪啪响，这会儿没人腾得出手", 5, 3)
	var me: String = nurse.NAMES[p.who]
	if player.life.data.needs[1] > 92: return nurse._say("%s摸摸你的肚子：刚吃得圆滚滚的，还吃呀？" % me, 4, 3)
	pick()
	var words := "%s：饿啦？自己找着饭桌了。%s，好不好？" % [me, "给你弄" + _cook]
	if nurse.held:
		nurse._say(words, 0, 3)
		nurse._then((([["站"]] if p.ease > 0 else []) as Array) + to_table())
	else: nurse._start(p, words, [["起"], ["到", home.spots["灶台"].at], ["盛饭"], ["来"], ["抱"], ["到", side], ["放", "餐椅"], ["喂饭"]])

## 抱着你去盛饭，再坐到餐椅里
func to_table() -> Array: return [["到", home.spots["灶台"].at], ["盛饭"], ["到", side], ["放", "餐椅"], ["喂饭"]]

## 大人猜你饿了：白天、隔了些时候没正经吃，就喂饭，不冲奶
func instead_of_milk() -> bool:
	return ready_to() and life.day.hour > 6.5 and life.day.hour < 20 and absf(life.now() - _fed) * 24 > 2.0 and player.life.data.needs[1] < 82

## 今天做什么：你爱吃的常做，吐过的少做，没吃过的也想让你尝尝
func pick() -> String:
	var known: Dictionary = life.s.get("food", {})
	var best := -INF
	for k in FOODS:
		if life.years() < FOODS[k][0] or k == food: continue
		var v: float = clampf(known.get(k, 2), -4, 8) + life.rng.randf_range(0, 5)
		if v > best:
			best = v
			_cook = k
	return _cook

static func taste_of(s: Dictionary, k: String) -> int: return s.get("food", {}).get(k, 0)

func _score(by: int) -> void:
	var all: Dictionary = life.s.get_or_add("food", {})
	var before: int = all.get(food, 0)
	var now := clampi(before + by, -12, 20)
	all[food] = now
	if now >= 10 and before < 10 and not life.s.has("food_love"):
		life.s.food_love = food
		player.life.change(5, 5)
		Story.remember(life.s, life.day.date, "我最爱吃%s，勺子还没到嘴边，嘴就张开了。" % food)
	if now <= -5 and before > -5 and not life.s.has("food_hate"):
		life.s.food_hate = food
		Story.remember(life.s, life.day.date, "%s我一口也不吃，喂多少吐多少。" % food)

func _serve(what: String) -> void:
	food = what
	left = 1.0
	_grabs = 0
	no = 0
	_bowl.show()
	_bowl.position = BOWL
	_bowl.rotation = Vector3.ZERO
	var tint: Color = FOODS[food][1]
	_dab.material_override = _paste(tint)
	_mush.material_override = _paste(tint)
	for q in _mess: q.queue_free()
	_mess.clear()
	for i in 2: _mess.append(burst(tint, .006))
	_level()

func _paste(tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = .55
	return m

## 碗里的饭：越吃越浅，中间让勺子挖出个坑
func _level() -> void:
	_mush.visible = left > .04
	var r := lerpf(.034, .052, left)
	var y := lerpf(.010, .037, left)
	var s := CylinderMesh.new()
	s.top_radius = r
	s.bottom_radius = r * .9
	s.height = .006
	s.radial_segments = 28
	_mush.mesh = s
	_mush.position.y = y

# ───────── 坐在椅子里 ─────────
func got_in() -> void:
	_serve(_cook if _cook else pick())
	bites = 0
	_refills = 0
	_swapped = false
	_go("舀")
	mouthful = 0.0
	_tip = _bowl.global_position + Vector3.UP * .06
	nurse._say("餐椅高高的，桌面到了眼皮底下。勺子递过来：按住 W 凑上去就吃，把头扭开就是不吃", 300, 7)

func got_out() -> void:
	_drop_spoon()
	_clear_table()
	_fed = life.now()
	_cook = ""

func _go(what: String) -> void:
	phase = what
	_t = 0.0
	_away = 0.0
	_toward = 0.0

func seated(dt: float) -> void:
	_t += dt
	mouthful = maxf(0, mouthful - dt)
	if spoon != null and not is_instance_valid(spoon): spoon = null
	if spoon != null and hands.grasp == spoon and _bowl.visible and left > .04 and not loaded and facing(_bowl.global_position + Vector3.UP * .02, .34, .9):
		_away += dt
		if _away > .35:
			_away = 0.0
			loaded = true
			left = maxf(0, left - .09)
			_level()
			play("碗", 1.2, -12)
			nurse._say("勺子在碗里一搅，挖起来一坨。点空格往嘴里送", 40, 4)
	elif spoon != null: _away = 0.0
	_dab.visible = loaded and spoon != null
	if _dab.visible: _dab.global_position = spoon.global_transform * Vector3(0, .008, -.05)

func _eat(much: float) -> void:
	bites += 1
	Foley.play(player,Foley.SIP,-17.0,1.35)
	player.life.change(1, 9 * much)
	player.life.change(2, 4 * much)
	player.life.change(5, 1.5)
	mouthful = 3.2
	no = 0

## 含着一口的时候点空格：噗
func babble() -> bool:
	if not on or mouthful <= 0 or food == "": return false
	mouthful = 0.0
	bites = maxi(0, bites - 1)
	player.life.change(1, -5)
	player.life.change(5, 2)
	_score(-2)
	var way := (prop.global_basis.inverse() * -player.cam.global_basis.z).normalized()
	_spray(prop.to_local(player.eye()) + way * .1 + Vector3.DOWN * .04, way, .8)
	play("水", 1.7, -8)
	var p = nurse.who
	var hit: bool = p != null and facing(p.actor.to_global(Vector3(0, 1.45, -.1)), .75, 1.8)
	nurse._say("噗——%s喷了出来。%s" % [food, "" if p == null else ("%s抹了抹脸：行，我知道你什么意思了" if hit else "%s：不爱吃也别喷呀") % nurse.NAMES[p.who]], 0, 3.5)
	return true

func _spray(at: Vector3, way: Vector3, force: float) -> void:
	var b := _mess[randi() % _mess.size()]
	b.position = at
	b.amount = 8 + int(20 * force)
	b.direction = way
	b.initial_velocity_min = .5
	b.initial_velocity_max = 1.0 + force
	b.restart()
	var tint: Color = FOODS[food][1]
	for i in 3:
		if i < 2: blot(Vector3(clampf(at.x + randf_range(-.16, .16), -.17, .17), TRAY + .001 + .0004 * i, randf_range(-.36, -.17)), randf_range(.008, .019), tint, 120, prop)
		else: blot(home.to_local(prop.to_global(Vector3(randf_range(-.3, .3), 0, -.45 - .3 * force * randf()))), randf_range(.012, .028), tint, 60)

## 一把攥住大人递过来的勺子
func snatch() -> void:
	if not on or phase not in ["送", "等"] or hands.grasp != null: return
	_drop_spoon()
	spoon = hands._add("小勺", home.to_local(_tip))
	hands.take(spoon)
	loaded = true
	_go("自己")
	var p = nurse.who
	if p == null: return
	nurse._say(["%s举起两只手：好好好，你来，你自己来", "%s乐了：哟，要自己吃啦？", "%s把碗往你跟前推了推：试试看，慢慢来", "%s赶紧往你脖子底下垫了块布：吃吧，吃吧"][nurse.Plan._trait(life.s, p.who)] % nurse.NAMES[p.who], 0, 3)
	nurse._say("看着碗，勺子就挖起来；点空格往嘴里送", 200, 5)

## 拿着勺子点空格（小手.gd 转过来）
func self_feed() -> void:
	hands._mouth = 1.2
	if not loaded: return nurse._say("你咂了咂空勺子，铁味里还有点%s味" % food if food else "你咂了咂空勺子", 0, 2.5)
	loaded = false
	var skill := lerpf(.5, .95, clampf((life.years() - .5) / 1.3, 0, 1)) + .05 * mini(int(life.s.get("spoon", 0)), 6)
	if life.rng.randf() > skill:
		_spray(prop.to_local(player.eye()) + Vector3(.04, -.08, -.08), Vector3(randf_range(-.4, .4), .2, -.5), .3)
		return nurse._say(["勺子歪了，一多半糊在了腮帮子上", "眼看到嘴边，啪嗒掉在了托盘上", "送到了鼻子底下，凉飕飕的"].pick_random(), 0, 2.5)
	_eat(1.0)
	_score(1)
	life.s.spoon = mini(int(life.s.get("spoon", 0)) + 1, 99)
	nurse._say("自己送进去的，%s" % FOODS[food][2], 0, 2.5)
	if life.s.has("self_fed") or life.s.spoon < 3: return
	life.s.self_fed = true
	player.life.change(5, 10)
	Story.remember(life.s, life.day.date, "我把勺子抢过来自己吃，糊了半张脸，好歹吃进去三口。")

## 举着勺子还给他（抱娃.gd 的 shown 转过来）
func gift(toy) -> bool:
	if not on or toy != spoon or nurse.who == null: return false
	_drop_spoon()
	_go("舀")
	nurse._say("%s接过勺子：谢谢宝宝。来，我喂你" % nurse.NAMES[nurse.who.who], 0, 3)
	return true

## 直接下手抓。抓到第四把，碗就翻了
func dig() -> void:
	if not on or not _bowl.visible or left <= .05: return
	_grabs += 1
	left = maxf(0, left - .12)
	_level()
	_spray(_bowl.position + Vector3(0, .05, .02), Vector3(randf_range(-.5, .5), .8, randf_range(-.2, .5)), .35)
	play("碗", randf_range(.9, 1.1), -9)
	player.life.change(5, 2)
	if _grabs >= 4: return _flip()
	player.life.change(1, 3)
	nurse._say(["你一把抓下去，黏糊糊、热乎乎的，从指头缝里往外挤", "满手都是，抹到桌上，画出一道一道", "碗晃了晃，差一点就翻了"][_grabs - 1], 0, 3)

func _flip() -> void:
	var p = nurse.who
	var bowl := _bowl
	var down := Vector3(.10, .03, -.62)
	var tw := bowl.create_tween()
	tw.tween_property(bowl, "position", Vector3(.05, TRAY + .07, -.43), .16)
	tw.parallel().tween_property(bowl, "rotation", Vector3(-1.4, 0, .4), .16)
	tw.tween_property(bowl, "position", down, .30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(bowl, "rotation", Vector3(-PI, 0, .1), .30)
	var tint: Color = FOODS[food][1]
	tw.tween_callback(func() -> void:
		play("碗", .8)
		for i in 7: blot(home.to_local(prop.to_global(Vector3(.1 + randf_range(-.2, .2), 0, -.62 + randf_range(-.16, .16)))), randf_range(.02, .06) if i else .10, tint, 60))
	left = 0.0
	_level()
	_go("翻了")
	if p != null: nurse._say("碗扣到地上去了。%s" % (["%s叹了口气：得，今天又喂给地板了", "%s愣了一下，笑得直不起腰", "%s看看地，又看看你：重力，懂了吧？", "%s：我的地！……算了算了，你坐着别动"][nurse.Plan._trait(life.s, p.who)] % nurse.NAMES[p.who]), 0, 4)
	if life.s.has("flipped"): return
	life.s.flipped = true
	Story.remember(life.s, life.day.date, "我伸手去抓饭，把一整碗%s扣在了地上。" % food)

# ───────── 大人这边 ─────────
func step(p, what: Array, dt: float) -> bool:
	var t: float = nurse.t
	var a: Node3D = p.actor
	var me: String = nurse.NAMES[p.who]
	match what[0]:
		"盛饭":
			nurse._face(p, home.spots["灶台"].look, dt)
			a.bend(-.12)
			a.reach(1, Vector3(.14 + .05 * cos(t * 5), 1.08, -.40 + .05 * sin(t * 5)))
			a.props.put("小勺", Vector3(.14 + .05 * cos(t * 5), 1.07, -.43 + .05 * sin(t * 5)), Vector3(-1.1, 0, 0))
			if t > 3: nurse._next()
		"喂饭": _feed(p, dt)
		"擦嘴":
			_stand(p, dt)
			if on:
				var face: Vector3 = a.to_local(player.eye() + ahead() * .13 + Vector3.DOWN * .05)
				var rub := Vector3(.03 * sin(t * 9), .015 * sin(t * 6), 0)
				a.reach(1, face + rub + Vector3(0, 0, .03))
				a.props.put("澡巾", face + rub, Vector3(.1, 0, .2 * sin(t * 5)))
			if t > 1.8: nurse._next()
		_: return false
	return true

func _stand(p, dt: float) -> void:
	house._turn(p, prop.position, dt)
	nurse._idle_pose(p)
	var down := smoothstep(0, .6, nurse.t)   # 蹲低些，脸对着你的脸
	p.actor.squat(1.0 * down)
	p.actor.position.y += p.at.y + .012 * down
	p.actor.bend(-.34 * down)
	p.actor.head.rotation = Vector3(.12, 0, 0)

func _done(words: String) -> void:
	nurse._say(words, 0, 3.5)
	nurse._tried.clear()
	nurse._warm(nurse.who.who, 2)
	if bites >= 3: player.life.change(5, 5)
	if not life.s.has("ate"):
		life.s.ate = true
		Story.remember(life.s, life.day.date, "我头一回坐上餐椅，吃的是%s。" % food)
	nurse._then([["擦嘴"], ["抱"], ["歇"]])

func _feed(p, dt: float) -> void:
	if not on: return nurse._next()
	var a: Node3D = p.actor
	var me: String = nurse.NAMES[p.who]
	_stand(p, dt)
	if fussing(): return _done("%s：不坐啦？好，下来下来" % me)
	if nurse.crying and nurse._cried > 1.2:
		nurse._say("%s放下碗：怎么啦怎么啦，不吃了，抱抱" % me, 0, 3)
		return nurse._then([["抱"], ["猜"]])
	if nurse._item != null and nurse._item == spoon:   # 从地上捡回来了
		nurse._item = null
		_drop_spoon()
		_go("舀")
	var bowl: Vector3 = _bowl.global_position + Vector3.UP * .05
	a.reach(0, a.to_local(prop.to_global(Vector3(.17, TRAY + .03, -.30))))   # 一只手扶着托盘
	if phase in ["舀", "送", "等", "收"]:
		var eye := player.eye()
		# 勺子跟着你的嘴走，可你扭得太快、太偏，它就跟不上
		var look := (-player.cam.global_basis.z).slide(Vector3.UP).normalized()
		var off := clampf(ahead().signed_angle_to(look, Vector3.UP), -.45, .45)
		var mouth := eye + ahead().rotated(Vector3.UP, off) * .27 + Vector3.DOWN * .055
		var to: Vector3 = {"舀":bowl + Vector3(.02 * sin(_t * 8), -.025 * sin(PI * minf(_t / 1.1, 1)), .02 * cos(_t * 8)), "送":mouth, "等":mouth, "收":bowl}[phase]
		if phase == "等" and _toward > 0: to = to.lerp(eye + ahead() * .1 + Vector3.DOWN * .06, minf(1, _toward / .3))
		_tip = _tip.lerp(to, 1 - exp(-dt * (3.2 if phase in ["等", "送"] else 6.0)))
		var grip: Vector3 = a.to_local(_tip) + Vector3(.02, .015, .13)
		a.reach(1, grip)
		a.props.put("小勺", a.to_local(_tip), Vector3(-.12, 0, 0))
		_dab.visible = phase in ["送", "等"]
		if _dab.visible: _dab.global_position = _tip + Vector3.UP * .008 - ahead() * .012
	match phase:
		"舀":
			if _t > 1.2:
				if left <= .05 or bites >= ENOUGH or player.life.data.needs[1] > 97 and bites >= 3:
					return _done("%s：吃饱喽！%s" % [me, "碗底都见着了，真棒" if left < .3 else "小肚子都圆了"])
				left = maxf(0, left - .1)
				_level()
				_go("送")
		"送":
			if _t > 1.0:
				if bites + no == 0: nurse._say("%s自己先张大了嘴：啊——" % me, 0, 3)
				_go("等")
		"等": _wait(p, dt, me)
		"收":
			if _t > .9: _go("舀")
		"自己":
			if hands.grasp == spoon and spoon != null:
				a.reach(1, Vector3(.2, 1.02, -.3))
				if bites >= ENOUGH or left <= .05 and not loaded: return _done("%s：都是你自己吃的呀！我看看这张花脸" % me)
				if _t > 75: return _done("%s：玩得差不多啦，擦擦小手" % me)
			else: _pick_up(p, me)
		"翻了":
			if _t > 3.0: _done("%s：好，那就不吃了" % me)

func _wait(p, dt: float, me: String) -> void:
	p.actor.head.rotation = Vector3(.12, 0, .06 * sin(_t * 2))
	var to := _tip - player.cam.global_position
	var off := to.angle_to(-player.cam.global_basis.z)
	var lean: bool = player._key(KEY_W) + player._key(KEY_UP) > 0
	_toward = _toward + dt if lean and off < .8 else 0.0
	_away = _away + dt if off > .85 else maxf(0, _away - dt)
	if _toward > .32:
		_eat(1.0)
		_score(1)
		_dab.hide()
		var liked := taste_of(life.s, food)
		nurse._say("啊呜一口。%s" % FOODS[food][2] if bites == 1 or bites == 4 else ("%s：真香！再来一口" % me if bites % 3 == 2 else ("你吧嗒吧嗒嘴，又张开了" if liked > 6 else "")), 0, 2.5)
		return _go("收")
	if _away > 1.0 or _t > 13:
		no += 1
		_score(-1)
		left = minf(1, left + .1)
		_level()
		_go("收")
		if no < 3: return nurse._say(("%s：小飞机来喽，呜——" if no == 1 else "%s：就一口，最后一口") % me, 0, 3)
		if not _swapped and bites < 4:
			_swapped = true
			var was := food
			pick()
			nurse._say("%s尝了一口%s，皱了皱眉：是不好吃。换%s试试" % [me, was, _cook], 0, 4)
			return _serve(_cook)
		return _done("%s：不吃就不吃，饿了再说" % me)
	if _t > 6 and _t - dt <= 6: nurse._say("%s：张嘴，啊——" % me, 0, 2.5)

## 勺子脱了手：掉在托盘上你自己还够得着，掉到地上大人去捡，捡烦了就不给了
func _pick_up(p, me: String) -> void:
	if spoon == null: return _go("舀")
	if spoon.global_position.y > prop.global_position.y + TRAY - .05 and _t < 60:
		nurse._lost.clear()
		return
	if spoon.linear_velocity.length() > .25: return
	nurse._lost.clear()
	_refills += 1
	var at: Vector3 = home.to_local(spoon.global_position)
	var by: Vector3 = home.floor_near(at)
	if _refills > 3 or Vector2(by.x - at.x, by.z - at.z).length() > .8:
		_drop_spoon()
		_go("舀")
		return nurse._say(("%s换了把勺子，这回攥得紧紧的：不给了，我喂" if _refills > 3 else "%s：滚到里头去了，换一把") % me, 0, 3)
	nurse._say(["%s：勺子掉啦？我去捡，洗洗再用", "%s：又扔？你是听响儿呢吧", "%s：最后一回了啊"][_refills - 1] % me, 0, 3)
	nurse._then([["到", by], ["捡", spoon], ["到", side], ["喂饭"]])
