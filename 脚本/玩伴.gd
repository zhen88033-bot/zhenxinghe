extends Node3D
## 楼下跟你差不多大的小朋友，是坐着晒太阳那位老人的孙辈，天好时跟着下来玩。一岁到三岁，你下了地就能一块儿玩：
## 皮球是真的，他踢过来，你抓起来扔回去；冲他咿呀一声，他咯咯笑着跑，追上了换他追你；手里有东西举给他，他玩一会儿还你。
## 不理他也行，他自己蹲着看蚂蚁、踢球。挂在 出门.gd 摆的老人旁边，位置用世界坐标。
const Baby := preload("res://脚本/小宝宝.gd")
const Story := preload("res://脚本/人生档案.gd")
const BOYS := ["虎子","豆豆","石头","壮壮"]
const GIRLS := ["妞妞","朵朵","果果","圆圆"]
const AGES := Vector2(.95, 3.0)
const ROOM := 5.5            ## 离老人多远以内跑着玩
const FRIEND := 6            ## 玩熟到几分算小伙伴

var trip
var life
var player: Player
var elder: Node3D            # 带他的老人
var title := ""
var girl := false
var body := Baby.new()
var ball: RigidBody3D = null
var mode := "蹲"             # 蹲、逛、凑、踢、跑、追、玩、笑
var rally := 0               # 一来一回几次了
var given: RigidBody3D = null

var _t := 0.0
var _rest := 0.0
var _goal := Vector3.INF
var _phase := 0.0
var _speed := 0.0
var _yaw := 0.0
var _ground := 0.0
var _probe := 0.0
var _laugh := 0.0
var _was_held := false
var _hint := 0.0

func setup(owner_trip, by: Node3D) -> void:
	trip = owner_trip
	life = trip.life
	player = trip.player
	elder = by
	var n: int = hash([life.s.seed, "玩伴"])
	girl = posmod(n, 2) == 1
	title = (GIRLS if girl else BOYS)[posmod(n / 7, 4)]
	name = "玩伴"
	body.girl = girl
	body.top = [Color("d9584a"), Color("5b9b6a"), Color("4f86b8"), Color("c86f9a")][posmod(n / 3, 4)]
	body.bottom = [Color("4a4f6b"), Color("7a5a44"), Color("3f6b63")][posmod(n / 5, 3)]
	add_child(body)
	hide()

func _home() -> Vector3: return elder.global_position + elder.global_basis * Vector3(-.9, 0, -1.3)

func _flat(v: Vector3) -> Vector3: return Vector3(v.x, 0, v.z)

func _far(v: Vector3) -> float: return _flat(v - global_position).length()

## 这儿站得下、不在马路上
func _open(g: Vector3) -> bool:
	var q: Vector3 = trip.city.to_local(g)
	return not trip._road(Vector2(q.x, q.z)) and trip.way.fits(Vector3(q.x, 0, q.z))

func _exit_tree() -> void: _drop_ball()

func _drop_ball() -> void:
	if is_instance_valid(ball):
		trip.nurse.hands.toys.erase(ball)
		if trip.nurse.hands.grasp == ball: trip.nurse.hands.let_loose()
		ball.queue_free()
	ball = null

func _bring_ball() -> void:
	var hands = trip.nurse.hands
	if is_instance_valid(ball) and ball in hands.toys: return
	ball = hands._add("皮球", hands.home.to_local(global_position + body.global_basis * Vector3(0, .12, -.45)), 0)
	ball.outdoors = true

## out：这会儿老人在不在楼下
func tick(dt: float, out: bool) -> void:
	var a: float = life.years()
	var on: bool = out and a >= AGES.x and a < AGES.y
	if on != visible:
		visible = on
		if on:
			global_position = trip._on_ground(_home())
			_ground = global_position.y
			body.scale = Vector3.ONE * clampf(Story.height(life.s, life.now()) * 1.03, .74, .98) / .75
			_go("蹲")
		else:
			_drop_ball()
			if is_instance_valid(given): given.put(trip.home.to_global(given.lay_at))   # 他回家了，你的东西大人替你带上楼
			given = null
	if not on: return
	_bring_ball()
	_t += dt
	_rest -= dt
	_hint -= dt
	_laugh = maxf(0, _laugh - dt)
	_speed = 0.0
	if given != null and not is_instance_valid(given): given = null
	var hands = trip.nurse.hands
	var you := player.global_position
	var down: bool = player.baby != null and not player.held and not player.riding and absf(you.y - global_position.y) < 1.2
	var near: bool = down and _far(you) < 6.0
	if player.held and _far(you) < 4.5 and trip.stage == "遛弯" and _hint <= 0 and trip.nurse.steps and trip.nurse.steps[0][0] in ["溜达", "串门"]:
		_hint = 60.0
		_go("凑")
		life.hud.say("%s仰着脸看你，手里的球举得高高的。按住 S 打挺，下去跟%s玩" % [title, "她" if girl else "他"], 6)
	if _was_held and hands.grasp != ball and near: _go("追球") # 你把球扔出来了
	_was_held = hands.grasp == ball
	match mode:
		"蹲":
			if _t > 5: _go("踢" if near or randf() < .6 else "逛")
		"逛":
			if _goal == Vector3.INF: _goal = _wander_spot()
			if _walk(_goal, dt, .8) or _t > 9: _go("蹲")
		"凑":   # 走过来仰头看着你
			if _far(you) > 1.3: _walk(you, dt, .9)
			else: _face(you, dt)
			if _t > 6: _go("踢" if near else "蹲")
		"踢", "追球":
			if _was_held:   # 球在你手里：伸手要
				if _far(you) > .95: _walk(you, dt, 1.1)
				else:
					_face(you, dt)
					if _t > 14:
						life.hud.say("%s伸着两只手：球，球！" % title, 3)
						_t = 0.0
			elif not is_instance_valid(ball) or _t > 25 or _flat(ball.global_position - elder.global_position).length() > ROOM * 2.4 or absf(ball.global_position.y - global_position.y) > 2:
				_drop_ball()   # 滚远了，老人捡回来
				_go("蹲")
			elif mode == "追球" and ball.linear_velocity.length() > 1.4 and _t < 3: _face(ball.global_position, dt)
			elif _far(ball.global_position) > .42: _walk(ball.global_position, dt, 1.35)
			else: _kick(you if near else _wander_spot(), near)
		"跑":
			if not near: _go("蹲")
			else:
				if _goal == Vector3.INF or _far(_goal) < .4: _goal = _flee(you)
				_walk(_goal, dt, 1.0)
				if _far(you) < .62:
					_cheer(2)
					life.hud.say("抓到%s啦！%s咯咯笑成一团：换我，换我追你！" % [title, title], 4)
					_go("追")
				elif _t > 25: _go("蹲")
		"追":
			if not near or _t > 20: _go("蹲")
			elif _t < 1.2: _face(you, dt)
			else:
				_walk(you, dt, 1.0)
				if _far(you) < .55:
					_cheer(2)
					life.hud.say("%s一把抱住你，两个人一屁股坐在地上，笑得直打嗝" % title, 4)
					_go("笑")
		"玩":
			if given == null: _go("蹲")
			else:
				_face(you, dt)
				given.global_position = body.torso.global_transform * Vector3(0, .13, -.2)
				if _t > 7:
					var toy := given
					given = null
					toy.put(global_position + body.global_basis.orthonormalized() * Vector3(0, .35, -.35))
					life.hud.say("%s看够了，把%s塞回来：给你" % [title, toy.title], 3)
					_go("凑")
		"笑":
			if _t > 3: _go("踢")
	_pose(dt)

func _go(what: String) -> void:
	mode = what
	_t = 0.0
	_goal = Vector3.INF

func _wander_spot() -> Vector3:
	for i in 10:
		var q := _home() + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * ROOM * .6
		if _open(q): return q
	return _home()

## 往离你远的那边跑，前头得是空地，也别跑出老人的眼
func _flee(you: Vector3) -> Vector3:
	var best := _home()
	var most := -INF
	for i in 12:
		var way := Vector3(sin(TAU * i / 12), 0, cos(TAU * i / 12))
		var q := global_position + way * 1.8
		if not _open(q) or not _open(global_position + way * .9): continue
		var v := _flat(q - you).length() - maxf(0, _flat(q - elder.global_position).length() - ROOM) * 3.0
		if v > most:
			most = v
			best = q
	return best

func _face(to: Vector3, dt: float) -> void:
	var v := to - global_position
	if Vector2(v.x, v.z).length() > .05: _yaw = rotate_toward(_yaw, atan2(-v.x, -v.z), dt * 7.0)

func _walk(to: Vector3, dt: float, pace: float) -> bool:
	var v := _flat(to - global_position)
	if v.length() < .12: return true
	_face(to, dt)
	_probe -= dt
	if _probe <= 0:
		_probe = .2
		var dir := v.normalized()
		if v.length() > .7 and not _open(global_position + dir * .55):   # 前头有东西，往边上让
			for k: float in [.8, -.8, 1.5, -1.5]:
				if _open(global_position + dir.rotated(Vector3.UP, k) * .6):
					_side = k
					_dodge = .5
					break
		_ground = trip._on_ground(global_position).y
	_dodge -= dt
	var go := v.normalized().rotated(Vector3.UP, _side if _dodge > 0 else 0.0)
	var at := global_position + go * minf(v.length(), pace * dt)
	at.y = lerpf(global_position.y, _ground, 1 - exp(-dt * 12))
	global_position = at
	_speed = pace
	_phase += dt * 9.5 * pace
	return false

var _side := 0.0
var _dodge := 0.0

func _kick(to: Vector3, at_you: bool) -> void:
	var way := _flat(to - ball.global_position).normalized()
	ball.sleeping = false
	ball.linear_velocity = way * clampf(_flat(to - ball.global_position).length() * .75, 1.3, 3.2) + Vector3.UP * .7
	_laugh = 1.5
	if at_you:
		rally += 1
		if rally == 1: life.hud.say("%s一脚把球踢了过来：球！　抓起来，按住 E 一甩扔回去" % title, 5)
		elif rally % 3 == 0: _cheer(1)
	_go("凑" if at_you else "蹲")

## 又熟了一点。玩熟了就记下来
func _cheer(much: int) -> void:
	_laugh = 2.5
	player.life.change(5, 4)
	var old: int = life.s.get("pal", 0)
	life.s.pal = mini(old + much, 99)
	if old < FRIEND and life.s.pal >= FRIEND: Story.remember(life.s, life.day.date, "楼下%s家的%s，成了我头一个小伙伴。" % [elder.title, title])

# ───────── 你这边 ─────────
func _watching() -> bool:
	var to := body.torso.global_position + Vector3.UP * .15 - player.eye()
	return visible and to.length() < 1.8 and to.angle_to(-player.cam.global_basis.z) < .45

## 手里攥着东西看着他：准星下面写什么（小手.gd 问）
func wants(toy) -> String:
	return "给%s" % title if given == null and mode not in ["跑", "追"] and not player.held and _watching() else ""

## 你把东西递给他。返回真就是他接了
func take(toy) -> bool:
	if wants(toy) == "": return false
	trip.nurse.hands.let_loose()
	_cheer(1)
	if toy == ball:
		toy.put(global_position + body.global_basis.orthonormalized() * Vector3(0, .1, -.35))
		life.hud.say("%s抱住球，乐得直蹦" % title, 3)
		_was_held = false
		_go("踢")
		return true
	toy.hold_still(true)
	given = toy
	life.hud.say("你把%s递过去。%s翻过来倒过去地看：这个！" % [toy.title, title], 4)
	_go("玩")
	return true

## 你冲他咿呀一声
func babble() -> bool:
	if not visible or player.held or _far(player.global_position) > 3.2 or mode in ["跑", "追", "玩"] or trip.nurse.hands.grasp != null: return false
	trip.nurse._coo.pitch_scale = 1.25
	trip.nurse._coo.play()
	_laugh = 2.0
	life.hud.say("%s咯咯一笑，扭头就跑：来追我呀！" % title, 3)
	_go("跑")
	return true

func _pose(_dt: float) -> void:
	body.rotation.y = _yaw - global_rotation.y   # 挂在家下面，家的朝向各不一样
	body.position.y = 0
	var clock := Time.get_ticks_msec() * .001
	body.pose(clock, 1.0 if _laugh > 0 else 0.0)
	if _speed > 0: body.walk(_phase, 1.0)
	elif mode in ["蹲", "笑", "玩"]: body.sit(1.0)
	if mode == "蹲": body.face.rotation.x -= .45
	var to: Vector3 = body.to_local(player.eye()) - Vector3(0, .6, 0)
	if mode in ["凑", "追", "玩"] and _speed == 0 and to.z < 0: body.face.rotation.x = clampf(atan2(to.y, -to.z), -.4, .7)
	# 伸着手要球、要抱，追人时也张着
	if mode in ["追", "凑"] or mode in ["踢", "追球"] and _was_held:
		for i in 2: body.arms[i].rotation = Vector3(1.35 + .12 * sin(clock * 6 + i), 0, (i * 2 - 1) * .2)
	elif mode == "玩":
		for i in 2: body.arms[i].rotation = Vector3(1.15, 0, (i * 2 - 1) * -.1)
