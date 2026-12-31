extends Node
## 婴儿自己的身子：伸手抓、松手、甩着扔、塞嘴里；左右晃着翻身，趴着撑起头；爬到矮处自己低下头。
## 挂在 抱娃.gd 下面。东西在 小物件.gd，大人怎么捡、怎么管在 抱娃.gd。
const Story := preload("res://脚本/人生档案.gd")
const Toy := preload("res://脚本/小物件.gd")
const Baby := preload("res://脚本/小宝宝.gd")
const GRASP := 3.0 / 12     ## 几岁手才听使唤
const ROLL := 4.0 / 12      ## 几岁开始会翻身
const TOSS := .3
const FAR := .9
const REACH := .82          ## 胳膊够得着多远，从眼睛算
const SWING := 7.7          ## 翻身：身子往回倒的劲儿
const EYE := .32            ## 爬着时眼睛多高

var nurse
var life
var home: Node3D
var player: Player
var toys := []
var grasp: RigidBody3D = null   # 攥在手里的
var angle := 0.0                # 身子翻到哪儿：0 仰着，正负 PI 趴着
var lift := 0.0                 # 趴着时头抬起几成

var _turning := 0.0             # 翻的快慢
var _spent := false             # 刚翻过去，松开键才能接着使劲
var _side := 1.0
var _breath := 1.0              # 脖子还剩多少劲
var _charge := 0.0
var _armed := false             # 抓起来以后松过一次键了
var _down := false
var _spin := Vector2.ZERO       # 视线甩得多快
var _look := Vector2.ZERO
var _near := 0.0                # 手伸过去、收回来到了几成
var _from := Vector3.ZERO
var _mouth := 0.0
var _arm := Node3D.new()        # 第一人称看得见的小胳膊
var _stretch := 0.0

func setup(owner_nurse) -> void:
	nurse = owner_nurse
	life = nurse.life
	home = nurse.home
	player = nurse.player
	name = "小手"
	_arm.name = "小胳膊"
	var s := Baby.Figure.new()
	s.ell(Vector3(0, 0, .13), Vector3(.034, .034, .1), 16, 10, Shaper.CLOTH, Baby.GOLD)
	s.ell(Vector3(0, 0, .045), Vector3(.031, .031, .016), 16, 8, Shaper.CLOTH, Baby.MILK)
	s.ell(Vector3.ZERO, Vector3(.03, .026, .036), 16, 10, Baby.Figure.SKIN, Baby.SKIN)
	for i in 4: s.ell(Vector3(-.02 + i * .0125, .004, -.032), Vector3(.0075, .009, .015), 10, 7, Baby.Figure.SKIN, Baby.SKIN)
	s.ell(Vector3(-.031, .004, -.008), Vector3(.009, .009, .016), 10, 7, Baby.Figure.SKIN, Baby.SKIN)
	var part := MeshInstance3D.new()
	part.mesh = s.mesh()
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arm.add_child(part)
	_arm.hide()
	player.cam.add_child(_arm)

func _exit_tree() -> void:
	if is_instance_valid(_arm): _arm.queue_free()
	if is_instance_valid(player):
		player.full = ""
		player.tilt = 0.0

# ───────── 家里摆着的 ─────────
## 重新摆一遍：摇篮里、地毯上放玩具，床底桌底藏旧物。讲过来历的旧物收在地毯边上
func lay() -> void:
	drop()
	for toy in toys: toy.queue_free()
	toys.clear()
	angle = 0.0
	lift = 0.0
	nurse.first.lay()
	nurse.explore.lay()
	for q in nurse.seats: q.lay()
	nurse.toddle.lay()
	life.keep.lay()
	if not life.active(): return
	if life.years() >= 3:   # 小时候攥着不放的那样，大了还摆在床头
		return   # 摆在哪儿、怎么带着走归 随身.gd
	var cot: Vector3 = home.crib.position
	_add("布老虎", cot + Vector3(-.24, Toy.KINDS["布老虎"][0].y * .5, -.1))
	_add("摇铃", cot + Vector3(.24, Toy.KINDS["摇铃"][0].y * .5, .06))
	_add("皮球", Vector3(.75, .1, 2.9))
	_add("木勺", Vector3(-.5, .06, 2.75))
	_add("积木", Vector3(-.85, .08, 2.05))
	var pet: String = life.s.get("comfort", "布老虎")
	if pet != "布老虎":   # 认准的那样挨着枕头放
		for toy in toys:
			if toy.title == pet:
				toy.lay_at = cot + Vector3(-.05, Toy.KINDS[pet][0].y * .5, .2)
				toy.position = toy.lay_at
	if life.s.get("zhua", "") in nurse.first.RING: _add(life.s.zhua, Vector3(.95, .1, 2.2))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(life.s.seed) + 71
	var nooks: Array = home.nooks.duplicate()
	for i in range(nooks.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var q = nooks[i]
		nooks[i] = nooks[j]
		nooks[j] = q
	var list := []
	for i in 2: list.append(Toy.keepsake([life.s.fjob, life.s.mjob][i]) + [i])
	if list[0][0] == list[1][0]: list[1] = ["木夹子", "%s晾衣裳的夹子，少一个，袜子就老丢一只", 1]
	list.append(["旧照片", "这是我们俩刚认识那年在满月海公园照的，那会儿还没有你呢" if life.household == null or 0 in _members() else "这是你爸爸小时候，跟你一样，就爱往床底下钻", -1])
	list.append(["玻璃弹珠", "这是谁家孩子的弹珠？怕是上一家留下的，如今归你了", -1])
	for i in list.size():
		var found: bool = list[i][0] in life.s.get("finds", [])
		if not found and i >= nooks.size(): break
		var toy := _add(list[i][0], Vector3(-1.05 + .22 * i, .05, 3.12) if found else nooks[i] + Vector3.UP * .05)
		toy.told = list[i][1]
		toy.owner_who = list[i][2]

func _members() -> Array: return nurse.Plan.members(life.s, life.day.date)

func _add(what: String, at: Vector3, shade := 0) -> RigidBody3D:
	var toy := Toy.make(what, shade)
	toy.hand = self
	toy.lay_at = at
	home.add_child(toy)
	toy.position = at
	toys.append(toy)
	return toy

# ───────── 抓 ─────────
func can_grab(toy) -> bool:
	if grasp != null or player.locked or player.baby == null or life.years() < GRASP or toy.freeze and not toy.firm: return false
	return within(toy.global_position)

## 够得着吗。站着的时候，脚边的东西弯个腰就捡起来
func within(at: Vector3) -> bool:
	var to := at - player.eye()
	return to.length() < REACH or nurse.toddle.walker() and not nurse.toddle.low and not player.held and to.y < -.3 and Vector2(to.x, to.z).length() < .62

## 东西太小，准星不用正对着：眼前最近的那样就算
func nearest() -> Node3D:
	var best: Node3D = null
	var least := .24
	var eye := player.eye()
	for toy in toys:
		if not can_grab(toy): continue
		var to: Vector3 = toy.global_position - eye
		var off: float = to.angle_to(-player.cam.global_basis.z) * clampf(to.length() / .5, .45, 1.0)
		if off >= least or not _clear(eye, toy.global_position + Vector3.UP * .015): continue
		least = off
		best = toy
	return best

func _clear(a: Vector3, b: Vector3) -> bool:
	return player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1, [player.get_rid()])).is_empty()

func grab(toy) -> void:
	if not can_grab(toy): return
	take(toy)
	var age: float = life.years()
	if toy.title == "皮球" and age >= nurse.toddle.BOWL and not player.held:
		nurse._say("低头对准积木，按住 E 半秒再松开就能滚球。轻按 E 放下", 60, 6)
	elif toy.title == "积木" and age >= nurse.toddle.ALIGN:
		nurse._say("对准另一块积木，按住 E 半秒再松开，边角就能对齐", 60, 6)
	elif toy.title == "蜡笔":
		nurse._say("贴近墙面，按住 E 移动视线画画，松开就停笔", 60, 6)
	elif toy.title in Toy.PLAYTHINGS and age >= TOSS:
		nurse._say("轻按 E 放下，按住 E 半秒轻抛" + ("，一秒远抛" if age >= FAR else ""), 120, 5)
	elif not life.s.has("rolled") or life.day.date % 3 == 0:
		nurse._say("攥住了。再按 E 松手，按住 E 甩头松手就能扔出去", 600, 6)

## 到了手里：自己抓的，或者大人递过来的
func take(toy) -> void:
	drop()
	if toy.firm: nurse.toddle.loosen(toy)
	_charge = 0.0
	grasp = toy
	toy.away = 0.0
	toy.hold_still(true)
	_from = toy.global_position
	_near = 0.0
	_mouth = 0.0
	_armed = false
	player.full = "松手"
	life.hud._help(6)
	nurse.first.picked(toy)

## 松开手，东西掉下去
func drop() -> void:
	var toy := let_loose()
	if toy == null: return
	toy.put(_safe(toy.global_position))
	life.hud._help(5)

## 手里空了，东西怎么办由别人管
func let_loose() -> RigidBody3D:
	player.full = ""
	var toy := grasp
	grasp = null
	return toy if is_instance_valid(toy) else null

# 手伸到墙里去了，就从眼前松开
func _safe(at: Vector3) -> Vector3:
	var eye := player.eye()
	return at if _clear(eye, at) else eye.lerp(at, .2)

# 第二次按住才蓄力。对着人、篮子或积木时保留原来的递交和搭建动作。
func _charged_action() -> String:
	if _charge < .5 or _spin.length() >= 1.6 or life.years() < TOSS: return ""
	if grasp.title == "皮球" and life.years() >= nurse.toddle.BOWL and not player.held and player.cam.global_basis.z.y > .18:
		return "滚球"
	if grasp.title not in Toy.PLAYTHINGS: return ""
	return "远抛" if life.years() >= FAR and _charge >= 1 else "轻抛"

func _let_go() -> void:
	if _spin.length() < 1.6 and nurse.explore.put(grasp): return
	var to = _viewer()
	if to != null and _spin.length() < 2.5:
		_armed = false
		nurse.shown(to, grasp)
		return
	var toy := grasp
	if _spin.length() < 1.6 and nurse.trip.pal and nurse.trip.pal.take(toy): return
	if _spin.length() < 1.6 and nurse.trip.pram and nurse.trip.pram.take(toy): return
	if _spin.length() < 1.6 and nurse.toddle.stack(toy, _charge >= .5): return
	var action := _charged_action()
	drop()
	if action == "滚球":
		var dir := Vector3.FORWARD.rotated(Vector3.UP, player._yaw)
		var start := player.global_position + dir * .26 + Vector3.UP * .075
		if _clear(player.eye(), start):
			toy.put(start)
			toy.linear_velocity = dir * 2.2
			toy.angular_velocity = Vector3.UP.cross(toy.linear_velocity) / .065
	elif action != "":
		toy.linear_velocity = (-player.cam.global_basis.z + Vector3.UP * .32) * (4.3 if action == "远抛" else 1.65)
	if _spin.length() > 1.6:
		var strong := lerpf(.6, 1.0, clampf(life.years() / .9, 0, 1))
		var cam := player.cam.global_basis
		# 往哪边甩，就往哪边偏一点
		var way := (-cam.z - cam.x * clampf(_spin.x * .06, -.5, .5) + Vector3.UP * (.3 + clampf(_spin.y * .05, -.3, .4))).normalized()
		toy.linear_velocity = way * clampf(1.2 + .4 * _spin.length(), 1.6, 4.6) * strong
		toy.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
	if not toy.outdoors: nurse.lost(toy)

## 你举着东西看着谁
func _viewer():
	for p in nurse.house.people:
		if not nurse._free_hands(p) or p.act == "睡觉": continue
		for y in [1.55, 1.1]:
			var to: Vector3 = p.actor.to_global(Vector3(0, y, -.1)) - player.eye()
			if to.length() < 1.9 and to.angle_to(-player.cam.global_basis.z) < .3: return p
	return null

## 塞进嘴里尝尝
func taste() -> void:
	if grasp == null: return
	if grasp.title == "饼干": return nurse.toddle.eat(grasp)
	if grasp.title == "小勺": return nurse.meal.self_feed()
	_mouth = 2.6
	nurse._say("你把%s塞进嘴里：%s" % [grasp.title, Toy.KINDS[grasp.title][1]], 0, 3)
	if grasp.small(): nurse.spit_out(grasp)

func _key_down() -> bool:
	return player._key(KEY_E) > 0 or player.preferences.get("mouse_use", true) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)

# ───────── 每一帧（抱娃.gd 调） ─────────
func tick(dt: float) -> void:
	var now := Vector2(player._yaw, player._pitch)
	_spin = _spin.lerp(Vector2(angle_difference(_look.x, now.x), now.y - _look.y) / maxf(dt, .001), 1 - exp(-dt * 14))
	_look = now
	var down := _key_down()
	if grasp != null and not is_instance_valid(grasp): grasp = null
	if grasp != null:
		if down and _armed: _charge += dt
		if _down and not down:
			if _armed and not nurse.toddle.pen_up(): _let_go()
			else: _armed = true
		elif not down: _armed = true
	if not down: _charge = 0.0
	if grasp != null: nurse.toddle.scribble(down and _armed)
	if grasp != null:
		var to = _viewer()
		player.full = "给%s看" % nurse.NAMES[to.who] if to != null else "松手"
		if to == null and grasp.title == "蜡笔" and not nurse.toddle.wall().is_empty(): player.full = "按住画"
		elif to != null and nurse.toddle.awaits(to, grasp): player.full = "递给%s" % nurse.NAMES[to.who]
		elif to == null and nurse.toddle.perch() != null:
			player.full = "对齐搭稳" if _charge >= .5 and life.years() >= nurse.toddle.ALIGN else "搭上去"
		elif to == null and _charged_action(): player.full = "松开" + _charged_action()
		if to == null and nurse.explore.wants(grasp): player.full = nurse.explore.wants(grasp)
		if to == null and nurse.trip.pal and nurse.trip.pal.wants(grasp): player.full = nurse.trip.pal.wants(grasp)
		if to == null and nurse.trip.pram and nurse.trip.pram.wants(grasp): player.full = nurse.trip.pram.wants(grasp)
	else: player.full = nurse.toddle.full()
	_down = down
	_stretch = move_toward(_stretch, 1.0 if down and grasp == null and life.years() >= GRASP else 0.0, dt * 4)
	_hold(dt)
	for toy in toys:
		if toy.away > 0:
			toy.away -= dt
			if toy.away <= 0:
				toy.show()
				toy.put(home.to_global(toy.lay_at))
		elif not toy.outdoors and not toy.freeze and toy.position.y < -4: toy.put(home.to_global(toy.lay_at))
	if player.held or not player.crawling:
		angle = 0.0
		_turning = 0.0
		lift = 0.0
		player.tilt = 0.0
		player.roll = 0.0
		player.lift = 0.0
	elif player.lying: _rock(dt)
	elif nurse.first.mode == "": _duck(dt)

func _hold(dt: float) -> void:
	_near = minf(1, _near + dt * 3.5)
	_mouth = maxf(0, _mouth - dt)
	var first: bool = not player.third_person and player.baby != null
	_arm.visible = first and (grasp != null or _stretch > .02)
	var at := Vector3(.13, -.115, -.29).lerp(Vector3(.02, -.1, -.17), smoothstep(0, .35, _mouth))
	if grasp == null: at = Vector3(.16, -.2, -.14).lerp(Vector3(.05, -.07, -.36), smoothstep(0, 1, _stretch))
	if grasp != null:
		var k := smoothstep(0, 1, _near)
		var goal := Transform3D(player.cam.global_basis, player.cam.global_transform * at)
		if not first and player.baby:
			var elbow: Node3D = player.baby.elbows[1]
			goal = Transform3D(player.baby.global_basis.orthonormalized(), elbow.global_transform * Vector3(0, -.15, 0))
		grasp.global_transform = Transform3D(goal.basis, _from.lerp(goal.origin, k))
		at = player.cam.to_local(grasp.global_position)
	if _arm.visible:
		# 小东西捏在指尖上，别让手挡住
		_arm.position = at + (Vector3(.008, -.03, .035) if grasp and grasp.small() else Vector3(.012, -.012, .03))
		# 胳膊从右肩底下伸过来
		_arm.basis = Basis.looking_at((_arm.position - Vector3(.17, -.3, .06)).normalized(), Vector3.UP)

# ───────── 翻身 ─────────
func prone() -> bool: return cos(angle) < 0

func _rock(dt: float) -> void:
	var push: float = clampf(player._key(KEY_D) + player._key(KEY_RIGHT) - player._key(KEY_A) - player._key(KEY_LEFT), -1, 1)
	if push == 0: _spent = false
	if life.years() < ROLL: push = 0.0
	var across := Vector3.RIGHT.rotated(Vector3.UP, player.lie_yaw)
	if absf(sin(angle)) < .12:
		_side = -1.0 if across.dot(player.cam.global_basis.x) < 0 else 1.0
	var times: int = life.s.get("rolled", 0)
	# 头几回一把推不过去，得先往反方向晃一下借劲；练熟了就能直接翻
	var force: float = minf(.62 + .08 * times, .85) * push * _side if not _spent else 0.0
	var before := prone()
	var old := angle
	dt = minf(dt, .05)
	_turning += (SWING * (force - sin(2 * angle)) - .3 * _turning) * dt
	angle += _turning * dt
	if prone() != before:
		_spent = true
		_over(not before)
	if _spent and absf(sin(angle)) < .5: _turning *= exp(-dt * 9)
	if push == 0 and not _spent: _turning *= exp(-dt * 1.2)
	if not nurse.in_crib(): player.move_and_collide(across * (angle - old) * .1)
	# 趴着才用得上脖子
	var up: bool = prone() and player._key(KEY_W) + player._key(KEY_UP) > 0
	if up and _breath <= 0: nurse._say("脖子酸了，脸又埋了下去", 20, 2.5)
	_breath = clampf(_breath + (-dt / (3.0 + times) if up and lift > .3 else dt / 2.5), 0, 1) if _breath > 0 or not up else 0.0
	lift = move_toward(lift, 1.0 if up and _breath > 0 else 0.0, dt * 1.6)
	if prone(): player._pitch = minf(player._pitch, lerpf(player._pitch, lerpf(-.55, .5, lift), 1 - exp(-dt * 8)))
	player._cam_y = lerpf(.18, .09 + .16 * lift, (1 - cos(angle)) / 2)
	player.tilt = -_side * sin(2 * angle) * .42 if cos(angle) >= 0 else -_side * sin(2 * angle) * .2
	player.roll = angle
	player.lift = lift

func _over(face_down: bool) -> void:
	var times: int = life.s.get("rolled", 0)
	life.s.rolled = mini(times + 1, 9)
	player.life.change(5, 2)
	if times == 0:
		Story.remember(life.s, life.day.date, "我晃了两下，自己翻过去了，屋子一下子倒了个个儿。")
		nurse._say("咕咚，你翻过来了！　按住 W 把头撑起来看看", 0, 5)
	elif face_down: nurse._say("趴过来了，按住 W 抬头", 90, 3)
	nurse.cheer()

# ───────── 爬 ─────────
## 头顶矮就低下来，钻得进床底、桌底
func _duck(dt: float) -> void:
	player.tilt = 0.0
	player.roll = 0.0
	player._cam_y = lerpf(player._cam_y, minf(EYE, headroom() - .06), 1 - exp(-dt * 12))

func headroom() -> float:
	var r := .6
	var space := player.get_world_3d().direct_space_state
	var ahead := Vector3(-sin(player._yaw), 0, -cos(player._yaw)) * .13
	for off: Vector3 in [Vector3.ZERO, ahead, -ahead]:
		var foot := player.global_position + off + Vector3.UP * .06
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(foot, foot + Vector3.UP * .54, 1, [player.get_rid()]))
		if hit: r = minf(r, hit.position.y - player.global_position.y)
	return maxf(r, .16)

## 藏在什么东西底下（床、长凳、饭桌）
func hidden_under() -> bool:
	var foot := player.global_position + Vector3.UP * .06
	return not player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(foot, foot + Vector3.UP * .8, 1, [player.get_rid()])).is_empty()
