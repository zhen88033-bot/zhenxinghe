extends Node
## 婴儿的头几回：叫出第一声、扶着站、松手走、抓周、认准一样东西抱着不放、睡着就长大。
## 都在屋里自己做，没有旁观镜头，也没有按钮。挂在 抱娃.gd 下面，手和翻身在 小手.gd。
const Story := preload("res://脚本/人生档案.gd")
const Toy := preload("res://脚本/小物件.gd")
const WORD := 8.0 / 12       ## 几岁嘴里有词了
const STAND := 9.5 / 12      ## 几岁能扶着站
const LET_GO := 11.3 / 12    ## 几岁敢松手
const TALL := .62            ## 站着时眼睛多高
const TOPPLE := .55          ## 歪到这儿就摔了
const STEPS := 4             ## 连着走稳几步算会走
const CALLS := {"布老虎":"虎虎", "皮球":"球球", "小鸭子":"鸭鸭", "摇铃":"铃铃", "木勺":"勺勺", "积木":"木木", "小汽车":"车车", "蜡笔":"笔笔", "饼干":"饼饼", "拖鞋":"鞋鞋"}
## 抓周摆的：东西 -> [添一点哪样天赋, 大人怎么说]
const RING := {
	"书本":["语文", "抓着书了！将来是个念书的"],
	"算盘":["数学", "哟，算盘！往后家里的账归你管"],
	"听诊器":["理科", "听诊器！将来当大夫，给我们看病"],
	"炒勺":["手艺", "炒勺！行，将来饿不着"],
	"小汽车":["运动", "小汽车！这是坐不住的，将来满世界跑"]}
const TALENT := 2.0

## 扶站、松手也是对着东西按 E，这就是准星碰到的那个「东西」
class Grip extends Node3D:
	var first
	func prompt() -> String: return first.offer()
	func use() -> void: first.take_offer()

var nurse
var life
var home: Node3D
var player: Player
var hands
var mode := ""               # 空的是爬，扶、走、跌
var lean := 0.0              # 身子往哪边歪，右边是正
var steps := 0               # 这一回松手走了几步
var lids := 0.0              # 眼皮合上几成

var _grip := Grip.new()
var _way := Vector3.ZERO     # 扶着的家具在哪个方向（世界坐标）
var _tip := 0.0
var _bias := 1.0            # 这一阵老往哪边栽
var _stride := 0.0           # 这一步还剩多久
var _down := 0.0
var _tries := 0
var _phase := 0.0
var _still := 0.0            # 多久没动弹了
var _later := []             # 过一会儿再说的话：[几秒, 话]
var _ring := false
var _prizes := []
var _lid: Array[ColorRect] = []
var _asleep := false
var _probe := 0.0
var _near_edge := -1.0

func setup(owner_nurse) -> void:
	nurse = owner_nurse
	life = nurse.life
	home = nurse.home
	player = nurse.player
	hands = nurse.hands
	name = "第一次"
	_grip.first = self
	add_child(_grip)
	player.aid = aim
	for i in 2:
		var lid := ColorRect.new()
		lid.color = Color("1a1013")
		lid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lid.hide()
		life.hud.add_child(lid)
		life.hud.move_child(lid, 0)
		_lid.append(lid)

func _exit_tree() -> void:
	for lid in _lid:
		if is_instance_valid(lid): lid.queue_free()
	if is_instance_valid(player):
		if player.aid.get_object() == self: player.aid = Callable()
		player.steady = false
		player.posture = ""

## 手边有小东西就抓小东西，不然看看有没有能扶的
func aim() -> Node3D:
	var toy: Node3D = hands.nearest()
	if toy: return toy
	if nurse.trip.aim(): return nurse.trip.aim()
	if nurse.trip.pram and nurse.trip.pram.aim(): return nurse.trip.pram.aim()
	if nurse.toddle.aim(): return nurse.toddle.aim()
	for q in nurse.seats: if q.aim(): return q.aim()
	return _grip if offer() else null

# ───────── 每一帧 ─────────
func tick(dt: float) -> void:
	if _later:
		_later[0] -= dt
		if _later[0] <= 0:
			life.hud.say(_later[1], 3)
			_later = []
	if player.held or not player.crawling or nurse.toddle.low or player.lying or not life.at_home() and mode == "扶":
		if mode: stop()
	else: _body(dt)
	_drowse(dt)
	_favourite(dt)
	_first_birthday()
	if life.years() >= WORD and not life.s.has("first_word"):
		if nurse.who != null and player.held and nurse.steps and nurse.steps[0][0] == "歇":
			var n: String = nurse.NAMES[nurse.who.who]
			nurse._say("%s指着自己的嘴：跟我念，%s——%s——" % [n, n[0], n[1]], 45, 3)
		elif watched() != null: nurse._say("有个音在舌尖上打转。看着谁，或者看着一样东西，空格连点两下", 240, 6)

# ───────── 第一声 ─────────
## 你盯着什么：[叫什么, 是谁（东西就是 -1）]。没盯着就是空的
func watched():
	var eye: Vector3 = player.eye()
	var look := -player.cam.global_basis.z
	var best = null
	var least := 1.0
	for p in nurse.house.people:
		if not nurse._free_hands(p): continue
		var to: Vector3 = p.actor.to_global(Vector3(0, 1.5, -.1)) - eye
		var off := to.angle_to(look) / (.55 if to.length() < .8 else .24)
		if to.length() < 5 and off < least and (nurse.owns(p) or hands._clear(eye, eye + to * .9)):
			least = off
			best = [nurse.NAMES[p.who], p.who]
	var things := []
	for toy in hands.toys:
		if toy.title == "积木" and life.years() >= nurse.toddle.COLORS: continue
		if CALLS.has(toy.title): things.append([CALLS[toy.title], toy.global_position, .16, 2.5])
	for lamp in home.lamps: things.append(["灯灯", lamp.global_position + Vector3.UP * .25, .2, 4.5])
	things.append(["门门", home.to_global(Vector3(0, 1.1, home.plan.d)), .2, 4.0])
	things.append(["花花", home.to_global(home.spots["花0"].look), .16, 3.0])
	things.append_array(nurse.toddle.named())
	for q in things:
		var to: Vector3 = q[1] - eye
		var off: float = to.angle_to(look) / q[2]
		if to.length() < q[3] and off < least and hands._clear(eye, eye + to * .85):
			least = off
			best = [q[0], -1]
	return best

## 空格连点两下。叫得出来返回 true
func speak() -> bool:
	if life.years() < WORD: return false
	var it = watched()
	if it == null: return false
	if nurse.toddle.speak(it):
		nurse.explore.taught(it[0])
		return true
	var word: String = it[0]
	nurse._coo.pitch_scale = 1.15
	nurse._coo.play()
	var fresh: bool = not life.s.has("first_word")
	var said := "“%s……%s！”" % [word[0], word]
	if fresh:
		life.s.first_word = word
		player.life.change(5, 20)
	var hear = null
	for p in nurse._awake():
		if it[1] == p.who or hear == null and home.to_local(player.global_position).distance_to(p.at) < 7: hear = p
	if it[1] >= 0:
		if nurse.who == null: nurse.house.attend(it[1], 4.0)
		nurse._warm(it[1], 6 if fresh else 1)
		life.hud.say("%s　%s：哎！哎！%s" % [said, word, "再叫一声？" if fresh else "在这儿呢"], 5)
		if fresh:
			Story.remember(life.s, life.day.date, "我第一次叫了“%s”，一声换来好多声“哎”。" % word)
			for p in nurse._awake():
				if p.who != it[1]: _later = [4.0, "%s凑过来：叫我，叫我一声！" % nurse.NAMES[p.who]]
	else:
		life.hud.say(said + ("　%s：%s！听见没有，会说%s了！" % [nurse.NAMES[hear.who], word, word[0]] if hear != null and fresh else ("　%s：对，%s" % [nurse.NAMES[hear.who], word] if hear != null else "")), 5)
		if fresh:
			Story.remember(life.s, life.day.date, "我会说的第一个词是“%s”，不是叫谁，全家笑了半天。" % word)
			if hear != null: _later = [4.0, "%s：那我呢？叫我一声呀" % nurse.NAMES[hear.who]]
	nurse.explore.taught(word)
	return true

# ───────── 站 ─────────
func _ray(a: Vector3, b: Vector3) -> Dictionary:
	return player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1, [player.get_rid()]))

## 朝 way 走多远有个扶得住的边：沙发、床沿、柜子、饭桌。没有是 -1
func edge(foot: Vector3, way: Vector3) -> float:
	if _ray(foot + Vector3.UP * .82, foot + Vector3.UP * .82 + way * .5): return -1.0
	for i in 8:
		var d := .1 + i * .05
		var hit := _ray(foot + way * d + Vector3.UP * .82, foot + way * d + Vector3.UP * .27)
		if hit and hit.normal.y > .7: return d
	return -1.0

func _ahead() -> Vector3: return Vector3(-sin(player._yaw), 0, -cos(player._yaw))

## 家具都是横平竖直的，扶的时候正对着它
func _square(way: Vector3) -> Vector3:
	var v: Vector3 = home.global_basis.inverse() * way
	v = Vector3(signf(v.x), 0, 0) if absf(v.x) > absf(v.z) else Vector3(0, 0, signf(v.z))
	return (home.global_basis * v).normalized()

func offer() -> String:
	if player.held or player.lying or not player.crawling or nurse.toddle.low: return ""
	match mode:
		"": return "扶着站起来" if life.years() >= STAND and _near_edge > 0 else ""
		"扶": return "松开手" if life.years() >= LET_GO else ""
	return ""

func take_offer() -> void:
	if mode == "" and offer(): _hold_on(_square(_ahead()))
	elif mode == "扶" and offer():
		mode = "走"
		steps = 0
		lean = 0.0
		_tip = 0.0
		_stride = 0.0
		_bias = 1.0 if life.rng.randf() < .5 else -1.0
		nurse._say("松手了！按 W 迈步，身子往哪边歪，就按另一边（A / D）扳回来", 200, 6)
		life.hud._help(8)

func _hold_on(way: Vector3) -> void:
	var d := edge(player.global_position, way)
	if d < 0: return
	_way = way
	if d > .2: player.move_and_collide(way * (d - .2))
	var before := mode
	mode = "扶"
	lean = 0.0
	player.steady = true
	life.hud._help(8)
	if before == "走": nurse._say("你一把扶住了，没摔", 15, 2.5)
	elif not life.s.has("stood"):
		life.s.stood = true
		player.life.change(5, 5)
		Story.remember(life.s, life.day.date, "我扶着边儿站起来了，头一回看见桌面上摆着什么。")
		nurse._say("你站起来了！原来上面是这个样子　A / D 扶着横着挪", 0, 5)

## 坐回地上，接着爬
func stop() -> void:
	mode = ""
	lean = 0.0
	player.steady = false
	player.posture = ""
	player.tilt = 0.0
	life.hud._help(6)

func _body(dt: float) -> void:
	dt = minf(dt, .05)
	_probe -= dt
	if _probe <= 0:
		_probe = .12
		_near_edge = edge(player.global_position, _square(_ahead())) if mode == "" and life.years() >= STAND else -1.0
	player.posture = mode
	if mode == "": return
	player.steady = true
	var side: float = clampf(player._key(KEY_D) + player._key(KEY_RIGHT) - player._key(KEY_A) - player._key(KEY_LEFT), -1, 1)
	if mode != "跌" and player._key(KEY_S) + player._key(KEY_DOWN) > 0: return stop()
	match mode:
		"扶": _cruise(side, dt)
		"走": _toddle(side, dt)
		"跌":
			_down += dt
			player.tilt = lerpf(player.tilt, 0, 1 - exp(-dt * 6))
			player._cam_y = lerpf(player._cam_y, .3, 1 - exp(-dt * 11))
			if _down > 1.4: stop()
			return
	if mode in ["扶", "走"]:
		player._cam_y = lerpf(player._cam_y, TALL - .02 * absf(sin(_phase)), 1 - exp(-dt * 5))
		if life.years() >= LET_GO: nurse.welcome()
	player.sway = lean
	player.pace = _phase

func _cruise(side: float, dt: float) -> void:
	player.tilt = .015 * sin(_phase * 2)
	if side == 0: return
	var right := _way.rotated(Vector3.UP, -PI / 2)
	# 扭头看着别处时，按哪边就往看见的哪边挪
	if right.dot(player.cam.global_basis.x) < -.2: right = -right
	var from := player.global_position
	player.move_and_collide(right * side * .3 * dt)
	_phase += dt * 5
	if edge(player.global_position, _way) < 0: player.global_position = from   # 到头了

func _toddle(side: float, dt: float) -> void:
	var easy := 1.0 - .13 * mini(_tries, 4)
	# 头重脚轻：歪了会越歪越快，得自己扳回来
	_tip += (2.4 * lean + 3.2 * side + life.rng.randf_range(-.5, .5) * easy - .8 * _tip) * dt
	lean += _tip * dt
	player.tilt = -lean * .55
	if absf(lean) > TOPPLE: return _fall()
	if _stride > 0:
		_stride -= dt
		var way := _ahead()
		player.move_and_collide(way * .3 * dt)
		_phase += dt * PI / .6
		if _stride <= 0:
			steps += 1
			if steps == STEPS: _walked()
			elif steps < STEPS: nurse._say(["", "一步……", "两步……", "三步！"][steps], 0, 1.5)
		if steps and mode == "走":
			var d := edge(player.global_position, _square(way))
			if d > 0 and d < .24: _hold_on(_square(way))
	elif player._key(KEY_W) + player._key(KEY_UP) > 0:
		_stride = .6
		# 每迈一步都往一边栽，栽哪边会变，不扳回来两三步就坐下了
		if life.rng.randf() < .15: _bias = -_bias
		_tip += (.45 * easy + life.rng.randf_range(0, .08)) * _bias

func _fall() -> void:
	mode = "跌"
	player.posture = mode
	_down = 0.0
	_tries += 1
	life.hud._help(6)
	var by = nurse.who
	for p in nurse._awake():
		if by == null and nurse.sees(p): by = p
	life.hud.say("扑通，你一屁股坐在地上。" + ("%s：没事没事，自己起来" % nurse.NAMES[by.who] if by != null else "疼倒不疼，吓了一跳"), 3.5)

## 最亲近的那个
static func closest(s: Dictionary) -> String:
	var best: String = Story.carers(s).back()
	var most := 0.0
	for k in s.get("close", {}):
		if s.close[k] > most:
			most = s.close[k]
			best = k
	return best

func _walked() -> void:
	if life.s.has("first_steps"): return
	var to = nurse.who if nurse.who != null and nurse.steps[0][0] == "迎" and home.to_local(player.global_position).distance_to(nurse.who.at) < 1.5 else null
	var from := player.global_position
	life.s.first_steps = nurse.NAMES[to.who] if to != null else closest(life.s)
	Story.remember(life.s, life.day.date, "我松开手，自己走了四步，%s。" % ("一头扑进%s怀里" % nurse.NAMES[to.who] if to != null else "谁也没扶"))
	player.life.change(5, 25)
	stop()
	life._apply_age()
	player.global_position = from
	life.hud.say("四步！" + ("%s一把接住你：你自己走过来的呀！" % nurse.NAMES[to.who] if to != null else "你自己走起来了"), 6)
	life.hud._help(8)
	if to != null: nurse.catch_hug()

# ───────── 抓周 ─────────
## 满周岁这天上午，全家围着地毯坐一圈
func ceremony() -> bool:
	if life.s.has("zhua") or life.years() < 1: return false
	var day: int = life.day.date - Story.birthday(life.s)
	return day >= 0 and day < 3 and life.day.hour >= 8 and life.day.hour < 13

func _first_birthday() -> void:
	if ceremony():
		if not _ring and life.at_home(): _lay_ring()
	elif _ring and not life.s.has("zhua"): _chose("", null)

func lay() -> void:
	_ring = false
	_prizes.clear()

func _lay_ring() -> void:
	_ring = true
	var mine := []
	for i in 2: mine.append(Toy.keepsake([life.s.fjob, life.s.mjob][i])[0])
	var titles: Array = RING.keys() + mine + [favourite(life.s)]
	# 平时的玩具先挪到一边
	for toy in hands.toys:
		if toy.title in Toy.PLAYTHINGS and toy.title not in titles and not toy.freeze and toy != hands.grasp: toy.put(home.to_global(home.floor_near(Vector3(-.4 + .2 * (hash(toy.title) % 5), 0, 3.9)) + Vector3.UP * .08))
	var list := []
	for title in titles:
		if title not in list: list.append(title)
	for i in list.size():
		var a := TAU * i / list.size()
		var at := Vector3(sin(a) * .98, .09, 2.38 + cos(a) * .86)
		var it = null
		for toy in hands.toys:
			if toy.title == list[i]: it = toy
		if it == null: it = hands._add(list[i], at)
		if it != hands.grasp: it.put(home.to_global(at))
		_prizes.append(it)
	life.hud.say("满周岁了，今天抓周。地毯上摆了一圈，想拿什么拿什么；都看不上，爬走也行", 8)

## 手里抓到一样
func picked(toy) -> void:
	if _ring and toy in _prizes and not life.s.has("zhua"): _chose(toy.title, toy)

func _chose(title: String, toy) -> void:
	life.s.zhua = title if title else "空手"
	_ring = false
	var by: Array = nurse._awake()
	var me: String = nurse.NAMES[by[0].who] if by else closest(life.s)
	settle_prize(life.s, title, toy.owner_who if toy != null else -1)
	Story.remember(life.s, life.day.date, "抓周那天，我%s。" % ("一把抓住了%s" % title if title else "什么也没拿，自顾自爬走了"))
	player.life.change(5, 10)
	life.hud.say("%s：%s" % [me, words_for(title)], 6)
	if by.size() > 1: _later = [5.0, "%s：%s" % [nurse.NAMES[by[1].who], "我说什么来着，随我！" if title else "这孩子有主意，谁也别想安排他"]]

static func words_for(title: String) -> String:
	if title == "": return "哎，哪儿去？什么都不稀罕呀"
	if RING.has(title): return RING[title][1]
	return "%s！还是跟它最亲" % title if title in Toy.PLAYTHINGS else "%s！这是要接咱家的班呀" % title

## 彩头：对应的天赋添一点点
static func settle_prize(s: Dictionary, title: String, _who := -1) -> void:
	if title == "": return
	var skill: String = RING[title][0] if RING.has(title) else ("社交" if title in Toy.PLAYTHINGS else "手艺")
	if s.skills.has(skill): s.skills[skill] = minf(100, s.skills[skill] + TALENT)

# ───────── 认准一样 ─────────
static func favourite(s: Dictionary) -> String:
	if s.has("comfort"): return s.comfort
	var best := "布老虎"
	var most := 0.0
	for k in s.get("hugs", {}):
		if s.hugs[k] > most:
			most = s.hugs[k]
			best = k
	return best

func _favourite(dt: float) -> void:
	if hands.grasp == null or hands.grasp.title not in Toy.PLAYTHINGS: return
	var title: String = hands.grasp.title
	if life.s.get("comfort", "") == title:   # 攥着它，心里踏实
		player.life.change(5, dt * .06)
		return
	if life.s.has("comfort"): return
	var all: Dictionary = life.s.get_or_add("hugs", {})
	all[title] = minf(all.get(title, 0.0) + dt, 9999)
	if life.years() < STAND or all[title] < 45: return
	life.s.comfort = favourite(life.s)
	Story.remember(life.s, life.day.date, "我认准了那个%s，走到哪儿攥到哪儿，睡觉也不撒手。" % life.s.comfort)
	nurse._say("你把%s搂得紧紧的，谁要也不给" % life.s.comfort, 0, 4)

# ───────── 睡着就长大 ─────────
func _night() -> bool: return life.day.hour >= 19.5 or life.day.hour < 5.5

## 躺在摇篮里或者怀里，困了不动弹，眼皮就慢慢合上；动一动就又睁开
func _drowse(dt: float) -> void:
	if _asleep: return
	var n: Array = player.life.data.needs
	var cosy: bool = nurse.in_crib() and mode == "" or player.held and nurse.steps and nurse.steps[0][0] in ["歇", "哄"]
	var riding: bool = nurse.trip.drowsy()
	cosy = cosy or riding
	var tired: bool = _night() or n[3] < 40 or riding
	var awake: bool = hands._spin.length() > .04 or [KEY_W, KEY_A, KEY_S, KEY_D, KEY_E, KEY_SPACE, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT].any(func(k): return player._key(k) > 0)
	if player.baby != null and cosy and tired and not awake and not life._busy and minf(minf(n[1], n[2]), n[4]) > nurse.LOW: _still += dt
	else: _still = maxf(0, _still - dt * 8)
	if _still > 2.5: nurse._say("眼皮越来越沉……%s" % ("小车一颠一颠的，睡一会儿。还想看就动一动" if riding and nurse.trip.pram and nurse.trip.pram.on else "睡一觉，睁眼就快到家了。想看窗外就动一动" if riding else "睡着了，醒来就又长大一截。不想睡就动一动" if _night() else "动一动就能醒着"), 40, 5)
	lids = smoothstep(4.0, 10.0, _still)
	_draw_lids()
	if _still > 11.0: _sleep()

func _draw_lids() -> void:
	var size := player.get_viewport().get_visible_rect().size
	for i in 2:
		_lid[i].visible = lids > .01
		_lid[i].size = Vector2(size.x, size.y * .5 * lids + 1)
		_lid[i].position = Vector2(0, 0 if i == 0 else size.y - _lid[i].size.y)

func _sleep() -> void:
	_asleep = true
	_still = 0.0
	if nurse.trip.drowsy():   # 回家路上睡着了：眼睛闭一会儿，睁开快到了
		nurse.trip.nap()
		await get_tree().create_timer(.8, false).timeout
		while is_instance_valid(self) and lids > .01:
			lids = move_toward(lids, 0, get_process_delta_time() * .9)
			_draw_lids()
			await get_tree().process_frame
		_asleep = false
		return
	var grow := _night()
	var life_ = life
	if grow: await life_.pass_days(true)
	else: await life_.sleep(1.5)
	if not is_instance_valid(self): return
	_asleep = false
	lids = 0.0
	_draw_lids()

## 醒来先看见变了什么
static func woke(a: float) -> String:
	if a < .3: return "一觉醒来，屋里看得清了，远处原来还有那么多东西"
	if a < .5: return "一觉醒来，手听使唤了，摇篮好像也窄了一点"
	if a < .75: return "一觉醒来，胳膊腿都有了劲，摇篮矮了一截，袖子也短了"
	if a < 1: return "一觉醒来，牙床痒痒的，腿老想往下蹬"
	if a < 1.1: return "一觉醒来，家里比平时热闹，都起得这么早"
	if a < 1.5: return "一觉醒来，桌子好像没那么高了，地毯上多了一堆积木"
	if a < 1.8: return "一觉醒来，地毯上有根蜡笔，墙那么大一片，空着"
	if a < 2.2: return "一觉醒来，话到了嘴边，一个词后头又跟出来一个词"
	if a < 2.5: return "一觉醒来，手稳多了，跑起来也不怎么摔了"
	if a < 2.8: return "一觉醒来，袖子又短了，他们说夏天的衣裳都穿不下了"
	if a < 3: return "一觉醒来，听见他们在商量，过些天送你去幼儿园"
	return "一觉醒来，床头放着一个新书包"

## 日子是跳过去的：错过的头几回，按家里的情形补上
static func fill(s: Dictionary, date: int, rng: RandomNumberGenerator) -> void:
	var a := Story.age(s, date)
	if a >= 1.1 and not s.has("first_word"):
		s.first_word = closest(s)
		Story.remember(s, date, "我会叫人了，头一个叫的是“%s”。" % s.first_word)
	if a >= 1.02 and not s.has("zhua"):
		var title: String = RING.keys()[rng.randi_range(0, RING.size() - 1)]
		s.zhua = title
		settle_prize(s, title)
		Story.remember(s, date, "周岁抓周，我抓了%s。" % title)
	if a >= 1.1 and not s.has("comfort"): s.comfort = favourite(s)
	if a >= 1.2 and not s.has("first_steps"):
		s.first_steps = closest(s)
		Story.remember(s, date, "我会走了，摇摇晃晃扑向%s。" % s.first_steps)
