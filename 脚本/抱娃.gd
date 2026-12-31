extends Node
## 婴儿时期：哭一声有人来，被抱着时往哪边探身大人就往哪边走，打挺就下地。
## 自己待着时：东西扔远了有人捡；溜出大人的视线太久会来找，爬到灶台边、家门外会追过来抱走。手和身子在 小手.gd。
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
const PATIENCE := 32.0  ## 多久没看见你就要找
const HURRY := 1.55     ## 追你时比平常走路快多少
const FIELD := 1.15     ## 眼角余光能看到多偏
const PLAYFUL := ["陪你","看电视","看书","看手机","扫地","浇花","收拾东西"]   ## 干着这些会顺手给你捡东西
const Explore := preload("res://脚本/爬行探索.gd")
const Hands := preload("res://脚本/小手.gd")
const First := preload("res://脚本/第一次.gd")
const Trip := preload("res://脚本/出门.gd")
const Toddle := preload("res://脚本/学步.gd")
const Aunt := preload("res://脚本/对门.gd")
const Sight := preload("res://脚本/新生儿视野.gd")
const Bath := preload("res://脚本/洗澡.gd")
const Meal := preload("res://脚本/辅食.gd")
const BUSY := ["做饭","洗漱","打电话"]   ## 忙着这些，一时顾不上门口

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
var _low := false            # 是从床底、桌底抱出来的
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
var explore := Explore.new()
var hands := Hands.new()
var first := First.new()
var trip := Trip.new()
var toddle := Toddle.new()
var aunt := Aunt.new()       # 对门的邻居
var sight := Sight.new()
var bath := Bath.new()
var meal := Meal.new()
var seats := [bath, meal]    # 坐得进去的：澡盆、餐椅
var caught := 0              # 被追回来几回
var unseen := 0.0            # 多久没人看见你了
var _last := Vector3.ZERO    # 上回看见你在哪
var _blink := 0.0
var _lost: Array = []        # 你扔出去的东西：[哪样, 过了多久]
var _item: RigidBody3D = null   # 大人手里替你拿着的
var _fetches := 0            # 这一阵捡了几回
var _fetch_rest := 0.0
var _trail: Array[Vector3] = []   # 你爬出家门以后走过的路
var _at := 0                 # 大人顺着这条路走到第几个点
var _away := 0.0
var _places: Array[Vector3] = []
var _opened := false
var _still := Vector3.ZERO
var _cooed := false
var _time := 0.0
var _tap := -9.0
var _bed := 0.0
var _door_wish := 0.0        # 朝门口探身多久了
var _meet := Vector3.INF     # 张着胳膊等你走过来的地方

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
	add_child(hands)
	hands.setup(self)
	add_child(explore)
	explore.setup(self)
	add_child(first)
	first.setup(self)
	add_child(trip)
	trip.setup(self)
	add_child(toddle)
	toddle.setup(self)
	add_child(aunt)
	aunt.setup(self)
	add_child(sight)
	sight.setup(life)
	for q in seats:
		add_child(q)
		q.setup(self)

func owns(p) -> bool: return p == who

## 你正坐在澡盆、餐椅里；没坐就是空的
func seat():
	for q in seats: if q.on: return q
	return null

func _exit_tree() -> void:
	if held and is_instance_valid(player): player.held = false

## 撂下手里的事：读档、睡了一觉、坐车、换场景。place 为真时把你放稳
func reset(place := true) -> void:
	trip.stop()
	aunt.stop()
	if who != null: _free()
	_silence()
	hands.drop()
	explore.reset()
	toddle.reset()
	if first.mode: first.stop()
	unseen = 0.0
	_lost.clear()
	_trail.clear()
	_away = 0.0
	_rest = 1.0
	_clock = life.now()
	if seat(): seat().leave_to(seat().side)
	if held:
		held = false
		player.held = false
	if place and life.at_home() and player.baby and not player.locked:
		var you := _you()
		# 存档时在怀里，读回来就悬在半空：放到地上
		if you.y > .15 and not in_crib() and you.y < 1.8: player.global_position = home.to_global(home.floor_near(you) + Vector3.UP * .03)
	player.lie_yaw = player.facing()

## 按 E 伸手要抱
func ask(i: int) -> void:
	if trip.stage: return trip.pick_up()
	if who != null: return
	for p in house.people:
		if p.who == i and _free_hands(p): return _come(p)

# ───────── 每一帧（家人.gd 调） ─────────
func tick(dt: float) -> void:
	if player.locked and trip.stage == "产房": return trip.bedside(dt)
	if player.locked or player.riding:
		if who != null or held or seat(): reset(false)
		return
	if life.years() >= 3:
		if aunt.step: aunt.stop()
		if who != null or held or seat(): reset()
		return
	_body()
	_time += dt
	hands.tick(dt)
	explore.tick(dt)
	first.tick(dt)
	toddle.tick(dt)
	for q in seats: q.tick(dt)
	_listen(dt)
	_track(dt)
	_fetch_rest -= dt
	if _fetch_rest <= 0: _fetches = 0
	_rest = maxf(0, _rest - dt)
	if crying: _cried += dt
	trip.tick(dt)
	aunt.tick(dt)
	if aunt.busy(): return
	if who == null:
		if trip.stage: return
		if not life.at_home():
			if _trail.size() and _outside(dt): return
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
		elif _rest <= 0 and seat() == null: _mind(dt)
	elif not house.present(who): reset()
	if who != null: _drive(dt)
	if _item: _item.global_position = who.actor.hands[1].global_position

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
	var down: bool = player._key(KEY_SPACE) > 0 and (held or player.baby != null)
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
	_cooed = true
	var twice := _time - _tap < .7
	_tap = -9.0 if twice else _time
	if trip.babble() or meal.babble(): return
	if twice and first.speak(): return
	if hands.grasp:
		hands.taste()
		return
	if toddle.call_out(): return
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
	return _you().distance_to(home.crib.position) < .5 or trip.in_basket()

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
	_put_item(home.floor_near(p.at) + Vector3.UP * .1)
	if _opened and _door().is_open: _door().toggle()
	_opened = false
	unseen = 0.0
	if p.at.z > home.plan.d - .6: p.at = home.floor_near(Vector3(0, 0, home.plan.d - .75))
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
	if seat(): return seat().side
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
	if steps.is_empty(): _free()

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
			if trip.kick() or home.on_stairs(p.at): return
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
		"追":
			# 你往哪儿爬，他就往哪儿追
			if t > 40: return _free()
			if not life.at_home():
				if _trail.is_empty(): return _free()
				return _next([["跟"]])
			if _go(p, _beside(p), dt * _hurry()): _next([["逗"]] if toddle.tucked() else [])
		"喊":
			house._stand(p, dt)
			p.actor.head.rotation.y = .9 * sin(t * 3)
			if t > what[1]: _next()
		"找": _search(p, dt)
		"迎": _beckon(p, dt)
		"逗": _peekaboo(p, dt)
		"捡": _pick_up(p, what[1])
		"递": _hand_over(p, what[1], dt)
		"拿": _take_away(p, what[1], dt)
		"收":
			_face(p, home.spots["台子%d" % (p.who % 2)].look, dt)
			if t > .8:
				var toy := _item
				_item = null
				var top: Vector3 = home.spots["台子%d" % (p.who % 2)].look
				toy.global_position = home.to_global(Vector3(top.x, .81, top.z - .38))
				toy.away = 240.0
				_next()
		"开门":
			house._idle(p)
			if not _door().is_open:
				_door().toggle()
				_opened = true
			if _door()._t > .85: _next()
		"关门":
			house._idle(p)
			if _door().is_open: _door().toggle()
			_opened = false
			_next()
		"跟":
			if _trail.is_empty(): return _then([["关门"]])
			_at = mini(_at, _trail.size() - 1)
			if house._walk(p, _trail[_at], dt * _hurry()) and _at < _trail.size() - 1: _at += 1
			if life.at_home(): _then([["回"], ["关门"]])
			elif p.at.distance_to(_you()) < .75: _next()
		"陪":
			# 在外头被放下来了：跟在后头，让你自己爬一会儿
			_at = mini(_at, _trail.size() - 1)
			if p.at.distance_to(_you()) > 1.0 and _at < _trail.size() - 1:
				if house._walk(p, _trail[_at + 1], dt): _at += 1
			else: house._stand(p, dt)
			if life.at_home(): _then([["回"], ["关门"]])
			elif t > 25 or crying and t > 1: _next()
		"回":
			_at = mini(_at, _trail.size() - 1)
			if _at < 0 or house._walk(p, _trail[_at], dt): _at -= 1
			if _at < 0:
				_trail.clear()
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
		_:
			if not (toddle.step(p, what, dt) or bath.step(p, what, dt) or meal.step(p, what, dt)): trip.step(p, what, dt)
	if who == null: return
	if trip.pram: trip.pram.follow(p, dt)
	if _item and steps and steps[0][0] not in ["捡", "递", "拿"]: a.reach(1, Vector3(.22, 1.04, -.32))
	if held and steps and steps[0][0] not in ["抱", "放", "乘"] and not trip.elsewhere:
		_cradle(p)
		player.carried(a.to_global(ARMS), 0.0 if leaning else angle_difference(facing, p.yaw), dt)
	if held and trip.pram: trip.pram.carry(dt)
	_props(p)

## 会跑了，追你的人也得跑快些
func _hurry() -> float: return maxf(HURRY, player.run_speed * 1.15 / house.PACE)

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
	if _item == null and steps[0][0] not in ["捡", "放水", "擦", "盛饭"]: p.actor.reach(1, ARMS + Vector3(.12, -.17, .02))
	p.actor.head.rotation = Vector3(-.3, .3, 0)

# 弯腰伸手：k 是弯下去几成，at 是手要够到的地方（世界坐标）
func _stoop(p, k: float, at: Vector3) -> void:
	_idle_pose(p)
	if home.to_local(at).y - p.at.y < .4:
		p.actor.squat(1.3 * k)
		p.actor.position.y += p.at.y + .018 * k   # squat 按零点算高低；住楼上的，楼下的地在零点底下好几层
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
			steps.push_front(["赶"] if trip.stage else ["追"] if life.at_home() else ["跟"])
			t = 0.0
			_goal = Vector3.INF
			return
		_low = hands.hidden_under() and seat() == null
		if seat(): seat().leave()
		held = true
		player.held = true
		_from = player.eye()
		_hint("探身", "看着想去的地方按 W，%s就抱你过去；按住 S 打挺就能下来" % NAMES[p.who])
		life.hud._help(8)
	var up := smoothstep(.45, 1, u)
	_stoop(p, 1 - up, _from.lerp(p.actor.to_global(ARMS), up))
	var arms: Vector3 = p.actor.to_global(ARMS)
	if up > .6: _cradle(p)
	# 从床底、桌底先拖出来，再抱起来
	var out: Vector3 = home.to_global(p.at + Vector3(-sin(p.yaw), .25, -cos(p.yaw)) * Vector3(.35, 1, .35))
	player.carried(_from.lerp(arms, up) if not _low else _from.lerp(out, minf(up * 2, 1)).lerp(arms, maxf(0, up * 2 - 1)), 0, dt)
	if u >= 1: _next()

## 放下：crib 为真放摇篮或地毯，不然就放在脚边。还不会爬的总是挑近的摇篮、地毯放
func _put_down(crib: bool) -> void:
	var p = who
	var get_up: Array = [["站"]] if p.ease > 0 else []
	if p.at.z > home.plan.d: return _then([["放", ""], ["陪"], ["抱"], ["回"], ["关门"], ["到", home.floor_near(RUG)], ["放", ""]])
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
	var out := trip.spot_for(place)
	if out.is_finite(): return out
	if place == "摇篮": return home.crib.global_position
	for q in seats: if q.title == place and is_instance_valid(q.prop): return q.eye_at() - Vector3.UP * player._cam_y
	var p = who
	if p.at.z > home.plan.d: return home.to_global(p.at + Vector3.UP * .05)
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
			player.lie_yaw = home.crib.global_rotation.y if steps[0][1] == "摇篮" else player.facing()
			life.hud._help(6)
			for q in seats: if q.title == steps[0][1] and is_instance_valid(q.prop): q.sit()
		return
	_stoop(p, 1 - smoothstep(.6, 1, u), _to)
	if u < 1: return
	_to = Vector3.ZERO
	if trip.settled(steps[0][1]): return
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
			if meal.instead_of_milk():
				_say("%s：是不是饿了？走，给你弄%s吃" % [me, meal.pick()], 0, 3)
				return _then(meal.to_table())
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
	if _lost and p.ease <= 0 and not leaning:
		_lost[1] += dt
		var toy: RigidBody3D = _lost[0]
		if _lost[1] > 1.3 and is_instance_valid(toy) and not toy.freeze:
			_lost.clear()
			_then(_fetch(p, toy) + [["递", toy], ["歇"]])
			return _tidy(p, toy)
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
	if home.villa() and _take_stairs(p, dir, dt): return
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

## 梯段只沿坡面走，松手停在原地，反向探身就原路折返。
func _take_stairs(p, dir: Vector3, dt: float) -> bool:
	var up := dir.x < 0
	var entry: Vector3 = home.stair_foot if up else home.stair_top
	var exit: Vector3 = home.stair_top if up else home.stair_foot
	var midway: bool = home.on_stairs(p.at)
	if not midway and (absf(dir.x) < .65 or p.at.distance_to(entry) > .72): return false
	_path.clear()
	_goal = Vector3.INF
	if absf(dir.x) < .25: house._idle(p)
	elif midway or p.at == entry: house._walk(p, exit, dt)
	else: house._walk(p, entry, dt)
	return true

## 有些地方不能去
func _warn(p, dir: Vector3) -> bool:
	if home.villa() and p.at.y > 0: return false
	var me: String = NAMES[p.who]
	var stove: Vector3 = home.spots["灶台"].look
	var to: Vector3 = (stove - p.at).slide(Vector3.UP)
	if to.length() < 1.15 and to.normalized().dot(dir) > .5:
		_say("%s侧过身子护住你：那个烫，不能摸" % me, 8, 3)
		return true
	to = Vector3(0, 0, home.plan.d) - p.at
	if to.length() < 1.3 and to.normalized().dot(dir) > .7:
		_door_wish += get_process_delta_time()
		var no := trip.refuse()
		if no: _say("%s颠了颠你：%s" % [me, no], 8, 3)
		elif _door_wish > .7:
			_door_wish = 0.0
			trip.set_out()
		return true
	_door_wish = 0.0
	return false

## 看着窗外待一会儿，头一回就记下来
func _watch(dt: float) -> void:
	_gaze = _gaze + dt if at_window() else 0.0
	if _gaze < 2.0 or life.s.has("first_view"): return
	var me: String = NAMES[who.who]
	life.s.first_view = me
	Story.remember(life.s, life.day.date, "%s抱我看枕川，我伸手去抓窗外的光。" % me)
	player.life.change(5, 15)
	_warm(who.who, 5)
	_say("%s：看见没有？那么多楼，那么多人，都是咱们枕川" % me, 0, 5)

func at_window() -> bool:
	var eye := home.to_local(player.cam.global_position)
	var look: Vector3 = home.global_basis.inverse() * -player.cam.global_basis.z
	if look.z > -.2: return false
	var far := eye.z / -look.z
	var hit := eye + look * far
	var base: float = Place.GROUND + (home.plan.home.floor - 1) * home.block.fh
	return far < 3.2 and home.block.holes_back.any(func(q): return hit.x > q[0] and hit.x < q[1] and hit.y > q[2] - base and hit.y < q[3] - base)

# ───────── 看着你 ─────────
func _door() -> Door: return home.get_node("家门")

## 你扶着站、松了手：闲着的那个过来，蹲在几步外张开胳膊
func welcome() -> void:
	if who != null or _rest > 0 or life.s.has("first_steps"): return
	var p = _nearest_of(_awake().filter(func(q): return q.act in PLAYFUL + ["抓周"] and q.steps.is_empty() and _length(q.at, _you()) < 7))
	if p == null: return
	_meet = Vector3.INF
	_start(p, "%s：站住了？来，到%s这儿来" % [NAMES[p.who], NAMES[p.who]], [["起"], ["迎"]])

func _beckon(p, dt: float) -> void:
	var you := _you()
	if not life.at_home(): return _free()
	if _meet == Vector3.INF:
		# 挑一块离你一米多、中间没东西挡着的空地
		var best := 9.0
		for i in 12:
			var q: Vector3 = home.floor_near(you + Vector3(0, 0, 1.25).rotated(Vector3.UP, TAU * i / 12))
			var off := absf(q.distance_to(you) - 1.25) + .15 * q.distance_to(p.at) + (3.0 if _length(you, q) > 1.7 else 0.0)
			if off < best:
				best = off
				_meet = q
	var gap: float = Vector2(p.at.x - you.x, p.at.z - you.z).length()
	if p.at.distance_to(_meet) > .8:
		t = 0.0
		_go(p, _meet, dt)
		return
	p.at = p.at.move_toward(_meet, dt * .5)   # 蹲着往后挪
	house._turn(p, you, dt)
	_idle_pose(p)
	p.actor.squat(1.32)
	p.actor.position.y += p.at.y + .018
	p.actor.bend(-.4)
	for i in 2: p.actor.reach(i, Vector3((i * 2 - 1) * (.36 - .05 * sin(t * 3)), 1.08, -.62))
	p.actor.head.rotation.x = .1
	if crying and loud > .2: return _then([["来"], ["抱"], ["猜"]])
	if first.mode == "走" and gap < .75 and first.steps < first.STEPS:
		var back: Vector3 = home.floor_near(p.at + (p.at - you).slide(Vector3.UP).normalized() * .4)
		if _length(p.at, back) < .6: _meet = back
		_say("%s往后挪了挪：再来一步！" % NAMES[p.who], 6, 2)
	if first.mode in ["扶", "走"]: _idle = 0.0
	else: _idle += dt
	if _idle > 9 or t > 60 or gap > 3.5: _free()

## 走过来了，一把抱住
func catch_hug() -> void: _then([["抱"], ["歇"]])

## 他这会儿看得见你吗：在眼前这一片，中间没有墙、没有家具挡着
func sees(p) -> bool:
	if not _free_hands(p) or p.act == "睡觉" or toddle.veiled(): return false
	var eye: Vector3 = p.actor.to_global(Vector3(0, 1.5, -.12))
	var way := home.to_local(player.eye()) - home.to_local(eye)
	if way.length() > 7: return false
	if absf(angle_difference(p.yaw + p.actor.head.rotation.y, atan2(-way.x, -way.z))) > FIELD: return false
	return hands._clear(eye, player.eye())

## 手上忙着，隔一会儿扭头瞅一眼。只往上回看见你的地方瞅（家人.gd 摆好动作以后调）
func peek(p) -> void:
	if not player.crawling or player.lying or toddle.low or not p.steps.is_empty() or p.act in ["睡觉", "陪你"]: return
	var c := fmod(p.beat + p.who * 5.0, 13.0)
	if c > 1.8: return
	var way: Vector3 = _last - p.at
	p.actor.head.rotation.y = clampf(angle_difference(p.yaw, atan2(-way.x, -way.z)), -1.25, 1.25) * sin(PI * c / 1.8)
	if p.act == "洗碗" and c < .1 and _you().distance_to(p.at) < 6: _say("水声停了一下，%s回头看了一眼" % NAMES[p.who], 50, 2.5)

func _awake() -> Array: return house.people.filter(func(p): return _free_hands(p) and p.act != "睡觉")

## 不能待的地方：灶台边、开着的家门口、别墅的楼梯口。空的就是没事
func danger() -> String:
	var you := _you()
	var stove: Vector3 = home.spots["灶台"].look
	if Vector2(you.x - stove.x, you.z - stove.z).length() < 1.05: return "哎！那儿烫，可不能去！"
	if _door().is_open and you.z > home.plan.d - .9 and absf(you.x) < 1: return "哎！往哪儿跑！"
	if home.villa() and you.z > home.plan.d - 1.3 and you.x < -home.block.h - .5: return "哎！楼梯可爬不得！"
	return ""

func _mind(dt: float) -> void:
	if _lost: return _go_fetch(dt)
	# 晚了，把你抱去睡
	_bed -= dt
	if (life.day.hour >= 20.5 or life.day.hour < 5) and not in_crib() and _bed <= 0:
		var up = _nearest_of(_awake())
		if up != null:
			_bed = 150.0
			return _start(up, "%s：几点了还不困呀？走，睡觉去" % NAMES[up.who], [["起"], ["追"], ["抱"], ["到", home.spots["摇篮"].at], ["放", "摇篮"]])
	var walks := toddle.walker()
	if not walks and (not player.crawling or player.lying): return
	unseen = 0.0 if walks else unseen + dt
	_blink -= dt
	if _blink > 0: return
	_blink = .2
	var awake := _awake()
	for p in awake:
		if not sees(p): continue
		unseen = 0.0
		_last = _you()
		var words := toddle.danger() if walks else danger()
		if words:
			_start(p, "%s：%s" % [NAMES[p.who], words], [["起"], ["追"], ["抱"], ["到", home.floor_near(RUG)], ["放", ""]])
			caught += 1
		return
	if walks or unseen < PATIENCE: return
	var p = _nearest_of(awake)
	if p == null: return
	_places.assign([_last, RUG, home.spots["摇篮"].at, home.spots["灶台"].at, home.spots["洗手"].at])
	_start(p, "%s：咦，孩子呢？刚才还在这儿的" % NAMES[p.who], [["起"], ["喊", 1.2], ["找"], ["追"], ["抱"], ["到", home.floor_near(RUG)], ["放", ""]])

func _nearest_of(list: Array):
	var best = null
	for p in list:
		if best == null or _length(p.at, _you()) < _length(best.at, _you()): best = p
	return best

func _start(p, words: String, list: Array) -> void:
	house._release(p)
	who = p
	_tried.clear()
	_hold = 0.0
	_at = 0
	_say(words, 0, 3)
	_then(list)

## 一处一处找过去，看见你了就喊出来
func _search(p, dt: float) -> void:
	if not life.at_home(): return _then([["到", Vector3(0, 0, home.plan.d - .75)], ["开门"], ["跟"], ["抱"], ["回"], ["关门"], ["到", home.floor_near(RUG)], ["放", ""]])
	if t > .6 and sees(p) or p.at.distance_to(_you()) < 1.0 and not toddle.tucked():
		_say("%s：原来在这儿呢！" % NAMES[p.who], 0, 3)
		caught += 1
		return _next()
	if _cooed:   # 你自己出了声
		_cooed = false
		_places.assign([_you()])
		_goal = Vector3.INF
	if _places.is_empty():   # 都找遍了，那就是趴在哪儿底下
		caught += 1
		return _next()
	if _go(p, home.floor_near(_places[0]), dt * 1.15):
		_hold += dt
		p.actor.head.rotation.y = 1.2 * sin(_hold * 4)
		if _hold > 1.6:
			_hold = 0.0
			_places.pop_front()

## 你藏在底下不出声，他就装作找不着
func _peekaboo(p, dt: float) -> void:
	if t <= dt:
		_still = _you()
		_cooed = false
		_say("%s：咦——宝宝藏哪儿去了呀？床上没有……柜子里也没有……" % NAMES[p.who], 0, 4)
	if t < 4.5 and not _cooed and not crying:
		house._idle(p)
		p.actor.head.rotation.y = 1.1 * sin(t * 1.6)
		if _still.distance_to(_you()) > .35:   # 又爬走了
			steps.pop_front()
			steps.push_front(["追"])
			t = 0.0
			_goal = Vector3.INF
		return
	_say("%s：找——到——你——啦！" % NAMES[p.who], 0, 3)
	player.life.change(5, 10)
	_warm(p.who, 2)
	_next()

## 爬到家门外头去了，沿路记着，大人好顺着找过来
func _track(dt: float) -> void:
	if trip.stage: return
	if held or aunt.holding or not player.crawling and not toddle.walker() or player.lying: return
	if life.at_home():
		if who == null:
			_trail.clear()
			_away = 0.0
		return
	var you := _you()
	if _trail.is_empty():
		if you.length() > home.plan.d + 4: return   # 不是自己爬出来的
		_trail.append_array([Vector3(0, 0, home.plan.d - .75), Vector3(0, 0, home.plan.d + .3)])
		_away = 0.0
	if _trail[-1].distance_to(you) > .25: _trail.append(you)

## 出来找你。返回 true 就是有人管了
func _outside(dt: float) -> bool:
	_away += dt
	var p = _nearest_of(_awake())
	# 屋里的人正忙着，或者都睡着、不在跟前：对门的先看见你
	if _away >= 5 and (p == null and _away > 15 or aunt.around() and (p == null or p.act in BUSY)):
		aunt.come(_trail)
		return true
	if p == null and _away > 12: p = _nearest_of(house.people.filter(_free_hands))
	if p == null or _away < 5: return false
	caught += 1
	_start(p, "%s：门怎么开着？孩子呢！" % NAMES[p.who], [["起"], ["到", Vector3(0, 0, home.plan.d - .75)], ["开门"], ["跟"], ["抱"], ["回"], ["关门"], ["到", home.floor_near(RUG)], ["放", ""]])
	return true

## 头一回翻身，在跟前的人替你高兴
func cheer() -> void:
	for p in _awake():
		if (life.s.rolled == 1 or life.day.date % 4 == 0) and (sees(p) or p.act == "陪你"):
			_warm(p.who, 1)
			return _say("%s：哎哟，会翻身啦！真棒！" % NAMES[p.who], 40, 3)

# ───────── 捡东西 ─────────
## 东西从你手里出去了，过一会儿看看滚到哪儿了
func lost(toy) -> void: _lost = [toy, 0.0]

func _go_fetch(dt: float) -> void:
	var toy: RigidBody3D = _lost[0]
	_lost[1] += dt
	if not is_instance_valid(toy) or toy.freeze or _lost[1] > 12: return _lost.clear()
	if _lost[1] < 1.2 or toy.linear_velocity.length() > .3: return
	if hands.within(toy.global_position): return _lost.clear()
	var near := _awake().filter(func(q): return q.act in PLAYFUL and q.steps.is_empty() and _length(q.at, _you()) < 7)
	var p = _nearest_of(near)
	if p == null: return
	_lost.clear()
	_start(p, "", [["起"]] + _fetch(p, toy) + [["来"], ["递", toy]])
	_tidy(p, toy)

func _fetch(p, toy) -> Array:
	return [["到", home.floor_near(home.to_local(toy.global_position))], ["捡", toy]]

## 捡多了就不捡了，把东西收走。脾气好的捡得多，晚上累了捡得少
func _tidy(p, toy) -> void:
	_fetches += 1
	_fetch_rest = 90.0
	var most: int = [4, 7, 4, 3][Plan._trait(life.s, p.who)] - (1 if life.day.hour > 19 else 0)
	var me: String = NAMES[p.who]
	if _fetches <= most:
		return _say("%s：%s" % [me, ["哎哟，掉啦？给你捡", "又掉啦？", "你是不是故意的呀？", "嘿，扔上瘾了是吧", "再扔可不捡了啊", "最后一回了啊", "真是最后一回了"][mini(_fetches - 1, 6)]], 0, 3)
	_fetches = 0
	_say("%s笑着直摇头：不捡了不捡了，%s归我了" % [me, toy.title], 0, 3.5)
	player.life.change(5, 5)
	var end: Array = [["到", home.spots["台子%d" % (p.who % 2)].at], ["收", toy]]
	if held: end.append(["歇"])
	_then(([] if held else [["起"]]) + _fetch(p, toy) + end)

func _pick_up(p, toy) -> void:
	var u := t / 1.2
	if _item == null and (toy.freeze or toy.global_position.distance_to(home.to_global(p.at)) > 1.15):
		if not toy.freeze: _say("%s弯腰够了够：滚到里头去了，够不着" % NAMES[p.who], 0, 3)
		return _enough()
	_stoop(p, sin(PI * minf(u, 1)), toy.global_position if _item == null else home.to_global(p.at + Vector3(-sin(p.yaw), .1, -cos(p.yaw)) * Vector3(.4, 1, .4)))
	if u > .5 and _item == null:
		_item = toy
		toy.hold_still(true)
	if u >= 1:
		if toy.told: _tell(p, toy)
		_next()

## 手上这件事算了：抱着就接着抱，没抱就去忙自己的
func _enough() -> void:
	if held: _then([["歇"]])
	else: _free()

func _hand_over(p, toy, dt: float) -> void:
	var u := t / 1.1
	if not held:
		house._turn(p, _you(), dt)
		_stoop(p, sin(PI * minf(u, 1)), player.eye())
	else: p.actor.reach(1, ARMS + Vector3(.16, -.16, -.2))
	if u > .5 and _item:
		_item = null
		if hands.grasp == null and life.years() >= hands.GRASP: hands.take(toy)
		else: toy.put(player.eye() + Vector3.UP * .05)
	if u < 1: return
	if steps.size() > 1: _next()
	else: _enough()

func _put_item(at: Vector3) -> void:
	if _item == null: return
	var toy := _item
	_item = null
	toy.put(home.to_global(at))

## 你把手里的东西举给他看：旧物有来历，玩具逗你一句
func shown(p, toy) -> void:
	if meal.gift(toy) or toddle.gift(p, toy): return
	if who == null: house.attend(p.who, 3.5)
	if toy.told: return _tell(p, toy)
	player.life.change(5, 2)
	_say("%s：%s" % [NAMES[p.who], ["给我呀？谢谢宝宝。喏，还给你", "这是%s，%s" % [toy.title, toy.title], "哟，%s！宝宝真有劲儿" % toy.title][life.rng.randi_range(0, 2)]], 0, 3)

func _tell(p, toy) -> void:
	var words: String = toy.told
	if words.contains("%s"): words = words % ("我" if toy.owner_who == p.who else ["你爸爸", "你妈妈"][toy.owner_who])
	_say("%s接过%s看了半天：%s" % [NAMES[p.who], toy.title, words], 0, 6)
	var all: Array = life.s.get_or_add("finds", [])
	if toy.title in all: return
	all.append(toy.title)
	player.life.change(5, 8)
	_warm(p.who, 3)
	Story.remember(life.s, life.day.date, "我从家里的角落翻出一样%s，%s讲了它的来历。" % [toy.title, NAMES[p.who]])

## 小东西进了嘴，看见的人赶紧过来拿走
func spit_out(toy) -> void:
	if held:
		if steps and steps[0][0] == "歇":
			_say("%s：哎！这个不能吃，快吐出来" % NAMES[who.who], 0, 3)
			_then([["拿", toy], ["歇"]])
		return
	if who != null: return
	var p = _nearest_of(_awake().filter(func(q): return sees(q) or _length(q.at, _you()) < 3.5))
	if p != null: _start(p, "%s：哎！这个不能吃！快吐出来" % NAMES[p.who], [["起"], ["追"], ["拿", toy]])

func _take_away(p, toy, dt: float) -> void:
	var u := t / 1.1
	if not held:
		house._turn(p, _you(), dt)
		_stoop(p, sin(PI * minf(u, 1)), player.eye())
	if u > .5 and _item == null:
		if hands.grasp != toy: return _enough()   # 你先扔了
		hands.drop()
		_item = toy
		toy.hold_still(true)
	if u < 1: return
	if toy.told: _tell(p, toy)
	_put_item(home.floor_near(RUG + Vector3(-1, 0, .4)) + Vector3.UP * .1)
	if steps.size() > 1: _next()
	else: _free()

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
