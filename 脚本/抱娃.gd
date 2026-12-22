extends Node
## 婴儿时期：哭一声有人来，被抱着时往哪边探身大人就往哪边走，打挺就下地。
## 大人是 家人.gd 里的那个人，被你叫来时先放下手里的事（归这里管），完了接着过自己的日子。
## 坐标用家里的。设计见 婴儿时期设计.md。
const Story := preload("res://脚本/人生档案.gd")
const Plan := preload("res://脚本/家人作息.gd")
const Place := preload("res://脚本/落户.gd")
const NAMES := ["爸爸","妈妈","爷爷","奶奶"]
const ARMS := Vector3(-.09, 1.31, -.31)   ## 抱在怀里时你的眼睛在大人身上的位置
const TAP := .25        ## 比这短是咿呀，长了是哭
const LOW := 25.0       ## 需求低到这儿，不用哭也有人来
const TIRED := 150.0    ## 抱这么久胳膊就酸了，要坐下
const RUG := Vector3(0, 0, 2.6)

var life                # 人生.gd
var house               # 家人.gd
var home: Node3D
var player: Player
var who = null          # 正在照看你的那个人（家人.gd 的 Person）
var held := false       # 在怀里
var steps := []         # 接下来要做的：[名字, 参数…]
var t := 0.0            # 这一步做了多久
var loud := 0.0         # 哭得多响，0 到 1
var crying := false
var leaning := false

var _press := 0.0
var _cried := 0.0
var _path := PackedVector3Array()
var _goal := Vector3.INF
var _repath := 0.0
var _from := Vector3.ZERO    # 抱起来以前眼睛在哪（世界坐标）
var _to := Vector3.ZERO      # 放下以后眼睛在哪
var _tried := []
var _idle := 0.0
var _hold := 0.0
var _kick := 0.0
var _gaze := 0.0
var _said := {}              # 同一句话隔一阵再说
var _clock := 0.0
var _rest := 0.0
var _voice := AudioStreamPlayer.new()
var _coo := AudioStreamPlayer.new()
static var _sounds := {}

func setup(owner_life, household, room: Node3D) -> void:
	life = owner_life
	house = household
	home = room
	player = life.player
	name = "照看"
	_clock = life.now()
	for s in [_voice, _coo]: add_child(s)
	_voice.stream = sound(true)
	_coo.stream = sound(false)
	_coo.volume_db = -14

func owns(p) -> bool: return p == who

func _exit_tree() -> void:
	if held and is_instance_valid(player): player.held = false

## 撂下手里的事：读档、睡了一觉、坐车、换场景。place 为真时把你放稳
func reset(place := true) -> void:
	if who != null: _free()
	_silence()
	_rest = 1.0
	_clock = life.now()
	if held:
		held = false
		player.held = false
	if place and life.at_home() and player.baby and not player.locked:
		var you := _you()
		# 存档时在怀里，读回来就悬在半空：放到地上
		if you.y > .15 and not in_crib() and you.y < 1.8: player.global_position = home.to_global(home.floor_near(you) + Vector3.UP * .03)
	player.lie_yaw = player._yaw

## 按 E 伸手要抱
func ask(i: int) -> void:
	if who != null: return
	for p in house.people:
		if p.who == i and _free_hands(p): return _come(p)

# ───────── 每一帧（家人.gd 调） ─────────
func tick(dt: float) -> void:
	if player.locked or player.riding:
		if who != null or held: reset(false)
		return
	if life.years() >= 3:
		if who != null or held: reset()
		return
	_body()
	_listen(dt)
	_rest = maxf(0, _rest - dt)
	if who == null:
		if crying: _cried += dt
		if not life.at_home():
			if crying and loud > .6 and _cried > 3.0:
				_cried = 0.0
				life._go_home("家人循着哭声找过来，把你抱了回去")
			return
		if crying and _cried > .5:
			var p = _nearest(lerpf(3.0, 34.0, loud))
			if p != null: _come(p)
		elif _rest <= 0 and _worst() < LOW:
			var p = _nearest(INF)
			if p != null: _come(p)
	elif not house.present(who): reset()
	if who != null: _drive(dt)

## 小孩子饿得快，尿布也湿得快；身子不舒服时自己觉得出来
func _body() -> void:
	var h: float = (life.now() - _clock) * 24.0
	_clock = life.now()
	if h <= 0 or h > 1 or life.years() >= 1.2: return
	var needs = player.life
	needs.change(1, -h * 6)
	needs.change(2, -h * 5)
	needs.change(3, -h * 3)
	needs.change(4, -h * 6)
	if who == null:
		var feel: String = {"饿":"肚子咕噜咕噜地叫","尿":"屁股底下凉飕飕、湿乎乎的","困":"眼皮沉得抬不起来"}.get(need(), "")
		if feel: _say(feel, 45, 4)

func need() -> String:
	var n: Array = player.life.data.needs
	var list := [["饿", minf(n[1], n[2]), 45.0], ["尿", n[4], 50.0], ["困", n[3], 35.0]].filter(func(q): return q[1] < q[2])
	if list.is_empty(): return ""
	list.sort_custom(func(a, b): return a[1] / a[2] < b[1] / b[2])
	return list[0][0]

func _worst() -> float:
	var n: Array = player.life.data.needs
	return minf(minf(n[1], n[2]), minf(n[3], n[4]))

# ───────── 出声 ─────────
func _listen(dt: float) -> void:
	var down: bool = player._key(KEY_SPACE) > 0 and (held or player.crawling)
	if down: _press += dt
	else:
		if _press > 0 and _press <= TAP: _babble()
		_press = 0.0
	crying = down and _press > TAP
	if crying:
		loud = clampf((_press - TAP) / 2.0, .1, 1)
		if not _voice.playing: _voice.play()
		_voice.volume_db = lerpf(-24, -9, loud)
	elif _voice.playing: _silence()
	if not crying: _cried = maxf(0, _cried - dt)

func _silence() -> void:
	crying = false
	loud = 0.0
	_press = 0.0
	_voice.stop()

func _babble() -> void:
	_coo.pitch_scale = randf_range(.9, 1.2)
	_coo.play()
	if held: _say("%s学着你的声音：%s" % [NAMES[who.who], ["啊——呜——","哦？是吗？","咿呀，咿呀"].pick_random()], 6, 2.5)

## 哭声是一秒两下、来回接着放；咿呀是短短一声
static func sound(cry: bool) -> AudioStreamWAV:
	if _sounds.has(cry): return _sounds[cry]
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = 22050
	var n := 22050 if cry else 9000
	var samples := PackedByteArray()
	samples.resize(n * 2)
	var phase := 0.0
	for i in n:
		var u := fmod(float(i) / wave.mix_rate, .5) * 2 if cry else float(i) / n
		phase += TAU * ((460 + 185 * sin(u * PI) - 120 * u + 14 * sin(38 * u)) if cry else 330 + 110 * sin(u * PI * 1.4)) / wave.mix_rate
		samples.encode_s16(2 * i, int((19000 if cry else 12000) * sin(PI * u) * (sin(phase) + .28 * sin(2 * phase)) / 1.28))
	wave.data = samples
	if cry:
		wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wave.loop_end = n
	_sounds[cry] = wave
	return wave

# ───────── 谁来 ─────────
func _you() -> Vector3: return home.to_local(player.global_position)

func in_crib() -> bool:
	return _you().distance_to(home.crib.position) < .5

func _free_hands(p) -> bool:
	return house.present(p) and not p.out and p.act not in Plan.OUT and p.at.z < home.plan.d - .3 and absf(p.at.y) < .3

func _nearest(reach: float):
	var best = null
	var least := INF
	for p in house.people:
		if not _free_hands(p): continue
		var far := 0.0
		var a: Vector3 = p.at
		for q in home.route(p.at, _beside(p)):
			far += a.distance_to(q)
			a = q
		var asleep: bool = p.act == "睡觉"
		if far + (6 if asleep else 0) > reach: continue
		# 两个人都睡着时轮着起来
		far += (4.0 + 3.0 * ((p.who + life.day.date) % 2)) if asleep else (3.0 if p.act == "做饭" else 0.0)
		if far < least:
			least = far
			best = p
	return best

func _come(p) -> void:
	house._release(p)
	who = p
	_tried.clear()
	_cried = 0.0
	_hold = 0.0
	var me: String = NAMES[p.who]
	var words := "%s：哎，来啦" % me
	var pause := .3
	match p.act:
		"睡觉":
			words = "%s摸黑坐起来：不哭不哭，来了……" % me
			pause = 1.0
		"做饭":
			words = "%s：来了来了！先把火关上" % me
			pause = 1.8
		"吃饭": words = "%s放下筷子：怎么啦？" % me
		"打电话": words = "%s：先不说了，孩子哭了" % me
	_say(words, 0, 3)
	steps = [["起"], ["应", pause], ["来"], ["抱"], ["猜"]]
	t = 0.0

func _free() -> void:
	var p = who
	who = null
	steps.clear()
	_rest = 4.0
	p.spot.collision_layer = 2 if p.actor.visible else 0
	p.act = ""      # 家人.gd 看见空的，就照作息接着过
	p.place = ""
	p.ease = 0.0
	p.beat = 0.0
	p.wait = 0.0

func _beside(p) -> Vector3:
	if in_crib(): return home.spots["摇篮"].at
	var you := _you()
	var side: Vector3 = (p.at - you).slide(Vector3.UP)
	side = side.normalized() if side.length() > .1 else Vector3.BACK
	return home.floor_near(you + side * .45)

# ───────── 一步一步做 ─────────
func _next(more := []) -> void:
	steps.pop_front()
	steps = more + steps
	t = 0.0
	_goal = Vector3.INF

func _then(list: Array) -> void:
	steps = list
	t = 0.0
	_goal = Vector3.INF

func _drive(dt: float) -> void:
	var p = who
	var a: Node3D = p.actor
	var facing: float = p.yaw
	var me: String = NAMES[p.who]
	leaning = false
	t += dt
	p.beat += dt
	p.spot.collision_layer = 0   # 已经在照看你了，不用再按 E
	if held:
		_hold += dt
		# 打挺：不管他正在做什么，都把你放下
		_kick = _kick + dt if player._key(KEY_S) + player._key(KEY_DOWN) > 0 else 0.0
		if _kick > .3 and steps[0][0] != "放":
			_kick = 0.0
			_say("你使劲打挺。%s：好好好，下来，下来" % me, 0, 3)
			_put_down(false)
	var what: Array = steps[0]
	match what[0]:
		"起":
			p.ease = maxf(0, p.ease - dt * 1.4)
			house._do(p, dt)
			if p.ease <= 0: _next()
		"应":
			house._stand(p, dt)
			if t >= what[1]:
				p.act = "照看"
				p.place = ""
				_next()
		"来":
			if absf(_you().y) > 1.2 or not life.at_home() or t > 40: return _free()
			if _go(p, _beside(p), dt):
				_next()
		"抱": _lift(p, dt)
		"猜": _guess()
		"到":
			if _go(p, what[1], dt): _next()
		"坐":
			p.place = "沙发%d" % (p.who % 2)
			p.ease = minf(1, p.ease + dt * 1.2)
			house._do(p, dt)
			if p.ease >= 1: _next()
		"站":
			p.ease = maxf(0, p.ease - dt * 1.4)
			house._do(p, dt)
			if p.ease <= 0:
				p.place = ""
				_next()
		"冲奶":
			_face(p, home.spots["灶台"].look, dt)
			if t > 2.2: _next()
		"喂":
			house._do(p, dt)
			_feed()
		"看尿布":
			_face(p, home.crib.position, dt)
			_change()
		"哄":
			p.actor.position = p.at + Vector3(.05 * sin(t * 2.2), .012 * absf(sin(t * 2.2)), 0)
			p.actor.pose(p.yaw + .12 * sin(t * 1.1), 0, 0, false, false)
			_lull()
		"歇":
			if p.ease > 0: house._do(p, dt)
			_carry(p, dt)
		"放": _lower(p, dt)
	if who == null: return
	if held and steps and steps[0][0] not in ["抱", "放"]:
		_cradle(p)
		player.carried(a.to_global(ARMS), 0.0 if leaning else angle_difference(facing, p.yaw), dt)
	_props(p)

func _go(p, to: Vector3, dt: float) -> bool:
	_repath -= dt
	if _goal.distance_to(to) > .15 and _repath <= 0 or _goal == Vector3.INF:
		_goal = to
		_repath = .4
		_path = home.route(p.at, to)
	if _path.is_empty():
		house._idle(p)
		return p.at.distance_to(to) < .3
	if house._walk(p, _path[0], dt): _path.remove_at(0)
	return _path.is_empty() and p.at.distance_to(to) < .3

func _face(p, at: Vector3, dt: float) -> void:
	house._turn(p, at, dt)
	house._idle(p)

# 一手托着屁股，一手护着背
func _cradle(p) -> void:
	p.actor.reach(0, ARMS + Vector3(-.03, -.27, .03))
	p.actor.reach(1, ARMS + Vector3(.12, -.17, .02))
	p.actor.head.rotation = Vector3(-.3, .3, 0)

# 弯腰伸手：k 是弯下去几成，at 是手要够到的地方（世界坐标）
func _stoop(p, k: float, at: Vector3) -> void:
	_idle_pose(p)
	if home.to_local(at).y < .4:
		p.actor.squat(1.3 * k)
		p.actor.position.y += .018 * k
	p.actor.bend(-.62 * k)
	var hand: Vector3 = p.actor.to_local(at)
	for i in 2: p.actor.reach(i, Vector3((i * 2 - 1) * .24, 1.0, -.2).lerp(hand + Vector3((i * 2 - 1) * .09, -.06, .02), k))
	p.actor.head.rotation.x = -.35 * k

func _idle_pose(p) -> void:
	p.actor.position = p.at
	p.actor.pose(p.yaw, 0, 0, false, false)

func _lift(p, dt: float) -> void:
	var u := t / 1.3
	if not held:
		house._turn(p, _you(), dt)
		_stoop(p, smoothstep(0, .42, u), player.eye())
		if u < .45: return
		if player.eye().distance_to(p.actor.global_position) > 1.7:   # 你爬开了，跟过去
			_then([["来"], ["抱"], ["猜"]])
			return
		held = true
		player.held = true
		_from = player.eye()
		_hint("探身", "看着想去的地方按 W，%s就抱你过去；按住 S 打挺就能下来" % NAMES[p.who])
		life.hud._help(8)
	var up := smoothstep(.45, 1, u)
	_stoop(p, 1 - up, _from.lerp(p.actor.to_global(ARMS), up))
	var arms: Vector3 = p.actor.to_global(ARMS)
	if up > .6: _cradle(p)
	player.carried(_from.lerp(arms, up), 0, dt)
	if u >= 1: _next()

## 放下：crib 为真放摇篮或地毯，不然就放在脚边。还不会爬的总是挑近的摇篮、地毯放
func _put_down(crib: bool) -> void:
	var p = who
	var get_up: Array = [["站"]] if p.ease > 0 else []
	if not crib and not player.lying: return _then(get_up + [["放", ""]])
	var bed: Vector3 = home.spots["摇篮"].at
	var rug: Vector3 = home.floor_near(RUG)
	var in_bed: bool = _length(p.at, bed) < _length(p.at, rug) or life.day.hour > 20 or life.day.hour < 6
	_then(get_up + [["到", bed if in_bed else rug], ["放", "摇篮" if in_bed else ""]])

func _length(a: Vector3, b: Vector3) -> float:
	var r := 0.0
	for q in home.route(a, b):
		r += a.distance_to(q)
		a = q
	return r

func _spot_for(place: String) -> Vector3:
	if place == "摇篮": return home.crib.global_position
	var p = who
	var ahead := Vector3(-sin(p.yaw), 0, -cos(p.yaw))
	# 面前是墙或家具就换个方向，别把你放进柜子里
	for k: float in [0.0, .8, -.8, 1.6, -1.6, 2.4, -2.4, PI]:
		var q: Vector3 = p.at + ahead.rotated(Vector3.UP, k) * .5
		if home.floor_near(q).distance_to(q) < .1 and _length(p.at, q) < .8: return home.to_global(q + Vector3.UP * .03)
	return home.to_global(p.at + Vector3.UP * .03)

func _lower(p, dt: float) -> void:
	var u := t / 1.3
	if held and (t <= dt or _to == Vector3.ZERO): _to = _spot_for(steps[0][1]) + Vector3.UP * player._cam_y
	var down := smoothstep(0, .55, u)
	if held:
		house._turn(p, home.to_local(_to), dt)
		_idle_pose(p)
		_from = p.actor.to_global(ARMS)
		var at := _from.lerp(_to, down)
		_stoop(p, down, at)
		player.carried(at, 0, dt)
		if u >= .55:
			held = false
			player.held = false
			player.lie_yaw = home.crib.global_rotation.y if steps[0][1] == "摇篮" else player._yaw
			life.hud._help(6)
		return
	_stoop(p, 1 - smoothstep(.6, 1, u), _to)
	if u < 1: return
	_to = Vector3.ZERO
	if steps.size() > 1: _next()
	else: _free()

# ───────── 猜你要什么 ─────────
func close_to(i: int) -> float:
	return life.s.get("close", {}).get(NAMES[i], 0.0)

func _warm(i: int, much: float) -> void:
	var all: Dictionary = life.s.get_or_add("close", {})
	all[NAMES[i]] = clampf(all.get(NAMES[i], 0.0) + much, 0, 100)

## 带你越多猜得越准；头一回带孩子的，一半靠蒙
func _guess() -> void:
	var p = who
	var real := need()
	if real == "" or _tried.size() >= 3:
		_say(_soothe(p.who), 12, 3.5)
		player.life.change(5, 8)
		_warm(p.who, 1)
		_then([["歇"]])
		return
	var left := ["饿","尿","困"].filter(func(k): return k not in _tried)
	var guess := real
	if real in left and left.size() > 1 and life.rng.randf() > .45 + .5 * close_to(p.who) / 60.0:
		left.erase(real)
		guess = left[life.rng.randi_range(0, left.size() - 1)]
	_try(guess)

func _try(guess: String) -> void:
	var p = who
	var me: String = NAMES[p.who]
	_tried.append(guess)
	match guess:
		"饿":
			_say("%s：是不是饿了？给你冲奶" % me, 0, 3)
			_then([["到", home.spots["灶台"].at], ["冲奶"], ["到", home.spots["沙发%d" % (p.who % 2)].at], ["坐"], ["喂"]])
		"尿":
			_say("%s摸了摸你的屁股：我看看，是不是尿了" % me, 0, 3)
			_then([["到", home.spots["摇篮"].at], ["放", "摇篮"], ["看尿布"], ["抱"], ["猜"]])
		"困":
			_say("%s：困了吧？来，睡觉觉" % me, 0, 3)
			_then([["哄"]])

func _feed() -> void:
	var me: String = NAMES[who.who]
	var n: Array = player.life.data.needs
	if t < 1.6: return
	if minf(n[1], n[2]) > 80 and t < 6:
		_say("你把头一扭，奶嘴顶在腮帮子上。%s：哦，不饿呀" % me, 0, 3)
		return _then([["站"], ["猜"]])
	_say("你咕咚咕咚地喝，暖和从肚子里漫上来", 20, 3)
	if t < 7: return
	player.life.change(1, 60)
	player.life.change(2, 60)
	_done()

func _change() -> void:
	var me: String = NAMES[who.who]
	var a: Node3D = who.actor
	a.bend(-.55)
	for i in 2: a.reach(i, a.to_local(player.eye()) + Vector3((i * 2 - 1) * .08 + .03 * sin(t * 6 + i * 2), -.02, .34))
	if t < 1.4: return
	if player.life.data.needs[4] > 80 and t < 3.6:
		_say("%s：干的呀，不是这个" % me, 0, 3)
		return _next()
	if t < 3.8: return
	player.life.change(4, 60)
	_next()
	_solved("小屁股干干爽爽的，你蹬了蹬腿")

func _lull() -> void:
	var me: String = NAMES[who.who]
	if t < 1.5: return
	if player.life.data.needs[3] > 60 and t < 4:
		_say("你眼睛睁得溜圆。%s：一点儿都不困嘛" % me, 0, 3)
		return _then([["猜"]])
	_say(["%s哼着不成调的歌，一下一下拍着你","%s扮了个鬼脸，又赶紧压低了嗓子","%s小声念着“床前明月光”，念了一遍又一遍","%s抱着你，一步一步慢慢地晃"][Plan._trait(life.s, who.who)] % me, 20, 4)
	if t < 7: return
	player.life.change(3, 45)
	_done()

func _done() -> void:
	var get_up: bool = steps[0][0] == "喂"
	_solved({"饿":"肚子圆滚滚的，打了个小奶嗝","困":"你迷糊了一小会儿，又精神了"}.get(_tried.back(), ""))
	_then([["站"], ["猜"]] if get_up else [["猜"]])

func _solved(words: String) -> void:
	_say(words, 0, 3)
	player.life.change(5, 10)
	_warm(who.who, 4)
	_tried.clear()

func _soothe(i: int) -> String:
	return "%s：%s" % [NAMES[i], ["哪儿也没不舒服，就是想人了吧","乖，在这儿呢","是不是睡醒没看见人呀","来，咱们转转"][life.rng.randi_range(0, 3)]]

# ───────── 抱着走 ─────────
func _carry(p, dt: float) -> void:
	var f: float = clampf(player._key(KEY_W) + player._key(KEY_UP), 0, 1)
	var s: float = clampf(player._key(KEY_D) + player._key(KEY_RIGHT) - player._key(KEY_A) - player._key(KEY_LEFT), -1, 1)
	_idle += dt
	_watch(dt)
	if fmod(_hold, 20.0) < dt: _warm(p.who, 1)
	if f != 0 or s != 0:
		_idle = 0.0
		leaning = true
		if p.ease > 0:   # 坐着歇胳膊呢，先站起来
			_then([["站"], ["歇"]])
			return
		var dir := Vector3(s, 0, -f).rotated(Vector3.UP, player._yaw)
		dir = (home.global_basis.inverse() * dir).slide(Vector3.UP).normalized()
		if _warn(p, dir): house._idle(p)
		else: _toward(p, dir, dt)
		return
	if p.ease <= 0: house._idle(p)
	if crying and _idle > 1.0 and need() != "":   # 抱着还哭：接着猜
		_tried.clear()
		return _then(([["站"]] if p.ease > 0 else []) + [["猜"]])
	if _worst() < LOW and _idle > 4:
		_tried.clear()
		return _then(([["站"]] if p.ease > 0 else []) + [["猜"]])
	# 他也有自己的日子：到点做饭、上班、睡觉，就把你放下
	var act: String = house._wanted(p)
	if _idle > (8.0 if act in Plan.OUT else 20.0) and not crying and act in Plan.OUT + ["做饭","吃饭","睡觉","洗漱"]:
		_say("%s：%s，你先自己待会儿" % [NAMES[p.who], "我得走了" if act in Plan.OUT else "我去%s" % act], 0, 3.5)
		return _put_down(true)
	if _hold > TIRED and _idle > 6 and p.ease <= 0:
		_hold = 0.0
		_say("%s：胳膊都酸了，咱们坐会儿" % NAMES[p.who], 0, 3)
		_then([["到", home.spots["沙发%d" % (p.who % 2)].at], ["坐"], ["歇"]])

## 往你探身的方向走。挡着家具、门框就绕，绕太远就算那边过不去
func _toward(p, dir: Vector3, dt: float) -> void:
	_repath -= dt
	if _repath <= 0 or _path.is_empty():
		_repath = .15
		_path.clear()
		for far: float in [1.4, .7, .3]:
			var goal: Vector3 = home.floor_near(p.at + dir * far)
			if (goal - p.at).dot(dir) < .12 or _length(p.at, goal) > far * 1.8 + .4: continue
			_path = home.route(p.at, goal)
			break
	if _path.is_empty():
		house._turn(p, p.at + dir, dt)
		house._idle(p)
	elif house._walk(p, _path[0], dt): _path.remove_at(0)

## 有些地方不能去
func _warn(p, dir: Vector3) -> bool:
	var me: String = NAMES[p.who]
	var stove: Vector3 = home.spots["灶台"].look
	var to: Vector3 = (stove - p.at).slide(Vector3.UP)
	if to.length() < 1.15 and to.normalized().dot(dir) > .5:
		_say("%s侧过身子护住你：那个烫，不能摸" % me, 8, 3)
		return true
	to = Vector3(0, 0, home.plan.d) - p.at
	if to.length() < 1.3 and to.normalized().dot(dir) > .7:
		_say("%s颠了颠你：想出去呀？等会儿再下楼" % me, 8, 3)
		return true
	return false

## 看着窗外待一会儿，头一回就记下来
func _watch(dt: float) -> void:
	_gaze = _gaze + dt if at_window() else 0.0
	if _gaze < 2.0 or life.s.has("first_view"): return
	var me: String = NAMES[who.who]
	life.s.first_view = me
	Story.remember(life.s, life.day.date, "%s抱我看呼和浩特，我伸手去抓窗外的光。" % me)
	player.life.change(5, 15)
	_warm(who.who, 5)
	_say("%s：看见没有？那么多楼，那么多人，都是咱们呼和浩特" % me, 0, 5)

func at_window() -> bool:
	var eye := home.to_local(player.cam.global_position)
	var look: Vector3 = home.global_basis.inverse() * -player.cam.global_basis.z
	if look.z > -.2: return false
	var far := eye.z / -look.z
	var hit := eye + look * far
	var base: float = Place.GROUND + (home.plan.home.floor - 1) * home.block.fh
	return far < 3.2 and home.block.holes_back.any(func(q): return hit.x > q[0] and hit.x < q[1] and hit.y > q[2] - base and hit.y < q[3] - base)

func _props(p) -> void:
	var a: Node3D = p.actor
	match steps[0][0] if steps else "":
		"冲奶":
			var at := Vector3(.2, 1.12 + .03 * sin(t * 14), -.42)
			a.reach(1, at)
			a.props.put("奶瓶", at + Vector3(0, .05, -.02), Vector3(.3 * sin(t * 14), 0, 0))
		"喂":
			var at := ARMS + Vector3(.1, -.05, -.16)
			a.reach(1, at + Vector3(.03, -.02, -.02))
			a.props.put("奶瓶", at, Vector3(1.15, .45, 0))
		"看尿布":
			if t > 1.6: a.props.put("尿布", a.to_local(player.eye()) + Vector3(.02, .0, .3))

func _hint(key: String, words: String) -> void:
	_say(words, 600, 7)

## 同一句话 gap 秒内不重复
func _say(words: String, gap: float, sec: float) -> void:
	if words == "": return
	var now := Time.get_ticks_msec() * .001 if gap else 0.0
	if gap and _said.has(words) and now - _said[words] < gap: return
	if gap: _said[words] = now
	life.hud.say(words, sec)
