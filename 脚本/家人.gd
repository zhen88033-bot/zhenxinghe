extends Node3D
## 出生的家里的人过自己的日子：作息表（家人作息.gd）说几点做什么，这里管他们走过去、动手做。
## 出门是真的开门、下楼（高层等电梯）、出单元门，沿着楼边走远；回来原路走回家。你可以跟着走，也可以路上搭话。
## 坐标用家里的：和 人生住宅.gd 一致，挂在那个节点下面。
const Plan := preload("res://脚本/家人作息.gd")
const Story := preload("res://脚本/人生档案.gd")
const NAMES := ["爸爸","妈妈","爷爷","奶奶"]
const NEAR := 90.0      ## 离家和单元门都比这远，就只推算人在哪，不演走路
const PACE := 1.25
const STREET := 11.0    ## 出了单元门沿楼边走多远才算走远了
const DOING := {"睡觉":"睡着了","洗漱":"正在洗漱","做饭":"正在做饭","吃饭":"正在吃饭","洗碗":"正在洗碗","扫地":"正在扫地","浇花":"正在浇花",
	"看书":"正在看书","打电话":"正在打电话","看电视":"正在看电视","看手机":"正在看手机","收拾东西":"正在收拾东西","陪你":"陪着你","抓周":"围着看你抓周","叫你起床":"喊你起床","陪你写作业":"看你写作业"}

class Person:
	var who: int
	var actor: Node3D
	var spot: StaticBody3D
	var plan := []
	var act := ""          # 正在做的事
	var steps := []        # 还要走的路：["走", 点] ["门", 名字, 开不开] ["梯", 从哪站, 到哪站] ["进屋"] ["没影"] ["现身", 点]
	var out := false       # 在外头
	var at := Vector3.ZERO # 脚下
	var yaw := 0.0
	var phase := 0.0
	var ease := 0.0        # 坐下、躺下到了几成
	var place := ""        # 用着哪个地方
	var stay := 0.0        # 停下来听你说话还剩几秒
	var wait := 0.0
	var beat := 0.0        # 这件事做了多久
	var opened := ""       # 自己打开、还没关上的门
	var fade := 0.0

var life                    # 人生.gd
var home: Node3D            # 人生住宅.gd
var block: Node3D
var people: Array[Person] = []
var _day := -1
var _stay_home := false
var _clock := 0.0
var _inside := true         # 你刚才在不在家
var _left := 0.0            # 你什么时候出的门
var _greet := -1.0
var _chat := ""             # 今天这顿饭聊过了没有
var _tick := 0.0
var nurse := preload("res://脚本/抱娃.gd").new()   # 你还小的时候，谁被你哭来了归它管

func setup(owner_life, room: Node3D, actors: Array) -> void:
	life = owner_life
	home = room
	block = room.block
	name = "家人"
	for i in actors.size():
		var p := Person.new()
		p.who = i
		p.actor = actors[i]
		p.spot = actors[i].get_child(-1)
		people.append(p)
	add_child(nurse)
	nurse.setup(life, self, home)
	refresh()

## 过了一天、家里人有了变化：重新排钟点，手上的事不打断
func recheck() -> void:
	_day = -1
	_schedule()
	for p in people:
		if present(p) and p.act == "": _settle_now(p)

## 换上新做的模型（年纪大了、爷爷奶奶来了），人还在原处
func swap(i: int, fresh: Node3D) -> void:
	var p := people[i]
	fresh.position = p.actor.position
	fresh.rotation = p.actor.rotation
	fresh.visible = p.actor.visible
	var spot: StaticBody3D = fresh.get_child(-1)
	spot.label = p.spot.label
	spot.collision_layer = p.spot.collision_layer
	p.actor.hide()
	p.spot.collision_layer = 0
	p.actor = fresh
	p.spot = spot
	p.fade = 0.0

## 读档、投胎、过完日子：按现在几点直接各就各位
func refresh() -> void:
	_day = -1
	_inside = life.at_home()
	_left = life.now()
	_clock = life.now()
	_schedule()
	nurse.reset()
	nurse.hands.lay()
	for p in people: _settle_now(p)

func _schedule() -> void:
	var date: int = life.day.date
	var sick: bool = life.s.injury != "" or life.kinder.leave_day == date
	if date == _day and sick == _stay_home: return
	_day = date
	_stay_home = sick
	life.dress_family()
	for p in people: p.plan = Plan.plan(life.s, p.who, date, sick)

# 亲子同行时由路上的模型接管，交接完成后按当前作息归位。
var escort := -1

func set_escort(who: int) -> void:
	if escort == who: return
	var old := escort
	escort = who
	for p in people:
		if p.who == old or p.who == who: _settle_now(p)

func present(p: Person) -> bool:
	return p.who != escort and life.active() and life.s.alive and p.who in Plan.members(life.s, life.day.date)

## 在屋里、能搭上话的人
func at_home_names() -> Array[String]:
	var r: Array[String] = []
	for p in people:
		if present(p) and not p.out and p.steps.is_empty(): r.append(NAMES[p.who])
	return r

func _wanted(p: Person) -> String:
	if nurse.first.ceremony(): return "抓周"   # 周岁这天上午，谁也不出门
	var act: String = Plan.act_at(p.plan, life.day.hour)
	# 你趴在桌上写作业，闲着的那个过来看两眼
	if life.home_scenes.busy == "作业" and act in ["看电视","看手机","看书","打电话","浇花"] and _first_free(p): return "陪你写作业"
	return act

func _first_free(p: Person) -> bool:
	for q in people:
		if q == p: return true
		if present(q) and not q.out and q.act in ["陪你写作业"]: return false
	return true

func _process(dt: float) -> void:
	if life == null or not life.active() or not life.s.alive: return
	var now: float = life.now()
	var skipped := absf(now - _clock) * 24.0 > 0.08   # 睡了一觉、坐了车：钟一下跳过去了
	_clock = now
	_schedule()
	var near := _near()
	if (skipped or not near) and nurse.trip.stage == "":
		nurse.reset(near)
		if not near and not skipped: nurse.trip.alone(dt)
	else: nurse.tick(dt)
	for p in people:
		if nurse.owns(p) or nurse.trip.owns(p): continue
		if not present(p):
			_show(p, false)
			continue
		if life.shuttle.holds(p):   # 正在上下班的路上，归 厂车.gd
			if not skipped or life.shuttle.aboard: continue
			life.shuttle.skip()
		var act := _wanted(p)
		if skipped or not near:
			if act != p.act or not p.steps.is_empty() or skipped and act in ["陪你","陪你写作业"]:
				_settle_now(p)
			if not near: continue
		if life.home_scenes._gesture != "" and life.home_scenes._gesture_who == p.who: continue
		if act != p.act and p.steps.is_empty() and p.stay <= 0: _begin(p, act)
		_live(p, dt)
	var watching := false
	var cooking := false
	var eating := false
	var asleep := false
	var awake := false
	for p in people:
		if not present(p) or not p.steps.is_empty(): continue
		match p.act:
			"看电视": watching = true
			"做饭": cooking = true
			"吃饭": eating = true
			"睡觉": asleep = true
		if p.act != "睡觉" and p.actor.visible: awake = true
	home.household(watching, cooking, eating, asleep and not awake)
	if home.tv_glow.visible:
		var t := Time.get_ticks_msec() * .001
		home.tv_glow.material_override.albedo_color = Color.from_hsv(fposmod(floorf(t / 3.1) * .37, 1), .35, .62 + .16 * sin(floorf(t * 2.3) * 1.9))
	for i in 2: home.covers[i].visible = people.any(func(p): return p.act == "睡觉" and _slot(p) == i and p.steps.is_empty() and p.ease > .9 and present(p))
	if near: _notice(dt)

func _near() -> bool:
	if not life.world.in_city: return false
	var q: Vector3 = life.player.global_position
	return q.distance_to(home.global_position) < NEAR or q.distance_to(home.outside.global_position) < NEAR

# ───────── 去哪儿 ─────────
func _slot(p: Person) -> int: return p.who % 2

func _place_of(p: Person, act: String) -> String:
	var i := _slot(p)
	var other := func(title: String) -> bool: return people.any(func(q): return q != p and present(q) and q.place == title and not q.out)
	match act:
		"睡觉": return "床%d" % i
		"洗漱": return "洗手" if not other.call("洗手") else "台子%d" % i
		"做饭": return "灶台"
		"洗碗": return "水池"
		"吃饭": return "饭桌%d" % i
		"看电视","看书","打电话","看手机": return "沙发%d" % i
		"浇花": return "花%d" % i
		"收拾东西": return "台子%d" % i
	return ""   # 扫地、陪你：没有固定的地方

# 站到你跟前：一步开外、走得到的地方
func _beside_you(p: Person) -> Vector3:
	var you := home.to_local(life.player.global_position)
	if not life.at_home() or you.y > 1.5 or nurse.held: return home.spots["沙发%d" % _slot(p)].at
	if nurse.in_crib(): return home.spots["摇篮"].at
	if nurse.seat():   # 你在澡盆、餐椅里，另一位正伺候着，站旁边看
		var seat = nurse.seat()
		var out: Vector3 = seat.side - seat.prop.position
		return home.floor_near(seat.side + out.cross(Vector3.UP).normalized() * .9)
	var side := (p.at - you).slide(Vector3.UP)
	side = side.normalized() if side.length() > .1 else Vector3.BACK
	return home.floor_near(you + side * 1.0)

func _sweep_point(n: int) -> Vector3:
	var h: float = block.h
	var d: float = home.plan.d
	return home.floor_near([Vector3(0, 0, 2.0), Vector3(.5, 0, d - 1.5), Vector3(-h - .8, 0, 3.95), Vector3(-.4, 0, 3.0), Vector3(-h - 1.2, 0, 2.7)][n % 5])

func _target(p: Person, act: String) -> Vector3:
	if p.place: return home.spots[p.place].at
	if act == "抓周": return home.floor_near([Vector3(-.75, 0, 3.75), Vector3(.75, 0, 3.75), Vector3(-1.45, 0, 3.0), Vector3(1.45, 0, 3.0)][p.who])
	if act == "扫地": return _sweep_point(int(p.beat))
	return _beside_you(p)

func _begin(p: Person, act: String) -> void:
	var leaving: bool = act in Plan.OUT
	p.act = act
	p.beat = 0.0
	p.wait = 0.0
	if p.out and leaving: return
	p.place = "" if leaving else _place_of(p, act)
	var d: float = home.plan.d
	if leaving:
		p.steps = way_down(p)
		p.steps.append(["走", _way_out()[-1][1]])
		p.steps.append(["没影"])
	elif p.out:
		p.steps.append(["现身", _way_out()[-1][1]])
		p.steps.append_array(way_up())
		for q in home.route(Vector3(0, 0, d - .75), _target(p, act)): p.steps.append(["走", q])
	else:
		for q in home.route(p.at, _target(p, act)): p.steps.append(["走", q])

## 从屋里走到单元门外
func way_down(p: Person) -> Array:
	var d: float = home.plan.d
	var r := []
	for q in home.route(p.at, Vector3(0, 0, d - .75)): r.append(["走", q])
	r.append_array([["门", "家门", true], ["走", Vector3(0, 0, d + .85)], ["门", "家门", false]])
	r.append_array(_way_out().slice(0, -1))
	return r

## 从单元门外走进屋里
func way_up() -> Array:
	var d: float = home.plan.d
	var r := []
	var back := _way_out().slice(0, -1)
	back.reverse()
	for q in back:
		if q[0] == "梯": r.append(["梯", q[2], q[1]])
		elif q[0] == "门": r.append(["门", q[1], not q[2]])
		else: r.append(q)
	r.append_array([["走", Vector3(0, 0, d + .85)], ["门", "家门", true], ["走", Vector3(0, 0, d - .75)], ["进屋"], ["门", "家门", false], ["换鞋"]])
	return r

## 已经走到单元门外了，跟着进屋，再去忙自己的
func come_in(p: Person) -> void:
	_release(p)
	p.act = _wanted(p)
	p.beat = 0.0
	if p.act in Plan.OUT: return _settle_now(p)
	p.out = true
	p.place = _place_of(p, p.act)
	p.steps = way_up()
	for q in home.route(Vector3(0, 0, home.plan.d - .75), _target(p, p.act)): p.steps.append(["走", q])

## 从自家门口走到街上。点都是家里坐标，每层往下 fh
func _way_out() -> Array:
	var r := []
	var d: float = home.plan.d
	var level: float = -home.block.position.y        # 这一户在楼里多高
	var floor_y := func(n: int) -> float: return n * block.fh - level
	var out_y: float = -level - block.G + .02
	var gate: Vector3 = block.gate.position + Vector3.DOWN * level
	if block.flats():
		var X: float = block.h - .1
		var pass_x: float = -X + block.PASS / 2
		var door: Vector2 = block.entrance()
		var dx: float = (door.x + door.y) / 2
		var zs: float = block.deep - block.RUN - block.MID
		if block.high():
			var z: float = d + 1.1
			var top: int = home.plan.home.floor - 1
			r.append_array([["走", Vector3(block.h * .6, 0, z)], ["走", Vector3(block.cw, 0, z)]])
			if top > 0: r.append_array([["梯", top, 0]])
			else: r.append(["走", Vector3(block.cw, 0, z)])
			r.append_array([["走", Vector3(block.cw, floor_y.call(0), z)], ["走", Vector3(block.h * .6, floor_y.call(0), z)], ["走", Vector3(pass_x, floor_y.call(0), z + .4)]])
		else:
			var a0: float = -X + block.PASS + .05
			var mid: float = (a0 + X) / 2
			var xa: float = (a0 + mid) / 2
			var xb: float = (mid + X) / 2
			for n in range(home.plan.home.floor - 1, 0, -1):
				var y: float = floor_y.call(n)
				var half: float = y - block.fh / 2
				for q in [Vector3(xb, y, zs - .4), Vector3(xb, y, zs), Vector3(xb, half, zs + block.RUN), Vector3(xb, half, block.deep - .55), Vector3(xa, half, block.deep - .55), Vector3(xa, half, zs + block.RUN), Vector3(xa, y - block.fh, zs), Vector3(xa, y - block.fh, zs - .4)]:
					r.append(["走", q])
			r.append(["走", Vector3(pass_x, floor_y.call(0), zs - .4)])
		r.append(["走", Vector3(dx, floor_y.call(0), block.deep - 1.4)])
		r.append_array([["门", "单元门", true], ["走", Vector3(dx, floor_y.call(0), block.deep + 1.0)], ["门", "单元门", false], ["走", Vector3(dx, out_y, gate.z - 1.0)]])
	else:
		r.append_array([["走", Vector3(0, 0, gate.z - 2.7)], ["门", "院门", true], ["走", Vector3(0, out_y, gate.z - .7)], ["门", "院门", false]])
	r.append(["走", Vector3(gate.x, out_y, gate.z)])
	r.append(["走", Vector3(gate.x + STREET, out_y, gate.z)])
	return r

# 不演路上，直接到位
func _settle_now(p: Person) -> void:
	_release(p)
	if not present(p):
		_show(p, false)
		return
	p.act = _wanted(p)
	p.beat = 0.0
	p.stay = 0.0
	p.out = p.act in Plan.OUT
	_show(p, not p.out)
	if p.out:
		p.place = ""
		return
	p.place = _place_of(p, p.act)
	p.at = _target(p, p.act)
	p.ease = 1.0
	_do(p, 0.0)
	p.actor.reset_physics_interpolation()

# 走到半路被打断：自己开的门得关上，电梯里的状态清掉
func _release(p: Person) -> void:
	if p.opened:
		var door := _door(p.opened)
		if door and door.is_open: door.toggle()
		p.opened = ""
	p.steps.clear()
	p.wait = 0.0
	_fade(p, 0.0)

func _door(title: String) -> Door:
	return (home.get_node_or_null(title) if title == "家门" else block.get_node_or_null(title)) as Door

func _show(p: Person, on: bool) -> void:
	p.actor.visible = on
	p.spot.collision_layer = 2 if on else 0

func _fade(p: Person, v: float) -> void:
	if p.fade == v: return
	p.fade = v
	for part: GeometryInstance3D in p.actor.find_children("*", "GeometryInstance3D", true, false): part.transparency = v

# ───────── 每一帧 ─────────
func _live(p: Person, dt: float) -> void:
	p.actor.wear(p.out or p.act in Plan.OUT)   # 安全帽、警帽出门才戴，在家摘了
	p.stay = maxf(0, p.stay - dt)
	var words := "走在路上"
	if p.steps.is_empty(): words = DOING.get(p.act, "")
	elif p.act in Plan.OUT: words = "正要出门"
	elif p.out: words = "刚回来"
	p.spot.label = "和%s说话%s" % [NAMES[p.who], ("　·　" + words) if words else ""]
	if life.years() < 3:
		p.spot.label = "%s · 伸手要抱" % NAMES[p.who]
	if p.out and p.steps.is_empty(): return nurse.trip.work(p, dt)
	if not p.steps.is_empty():
		if p.ease > 0:   # 先站起来
			p.ease = maxf(0, p.ease - dt * 1.4)
			_do(p, dt)
		elif p.stay > 0: _stand(p, dt)
		else: _step(p, dt)
		return
	p.ease = minf(1, p.ease + dt * 1.2)
	p.beat += dt
	# 人到跟前并开始做事才出声，错开一家人同时动筷的时刻。
	if p.stay <= 0 and p.ease >= 1.0 and fposmod(p.beat - 1.0 - p.who * .63, 10.0 + p.who) < dt:
		match p.act:
			"吃饭": Foley.play(p.actor, Foley.PLATE, -16.0)
			"做饭": Foley.play(p.actor, Foley.WOK, -13.0)
			"浇花", "洗碗", "洗漱": Foley.play(p.actor, Foley.WATER, -15.0)
			"看书": Foley.play(p.actor, Foley.PAPER, -14.0)
			"扫地": Foley.play(p.actor, Foley.SWEEP, -15.0)
			"收拾东西": Foley.play(p.actor, Foley.CLOTH, -16.0)
	if p.act == "扫地" and p.stay <= 0 and fposmod(p.beat, 9.0) < dt:
		for q in home.route(p.at, _sweep_point(int(p.beat / 9.0) + p.who)): p.steps.append(["走", q])
	elif p.act in ["陪你","叫你起床","陪你写作业"] and life.at_home() and not nurse.held:
		var you := home.to_local(life.player.global_position)
		if you.slide(Vector3.UP).distance_to(p.at) > 2.0 and you.y < 1.5:
			for q in home.route(p.at, _beside_you(p)): p.steps.append(["走", q])
	_do(p, dt)
	nurse.peek(p)

func _turn(p: Person, to: Vector3, dt: float) -> void:
	var v := to - p.at
	if Vector2(v.x, v.z).length() < .05: return
	var want := atan2(-v.x, -v.z)
	p.yaw = want if dt == 0 else rotate_toward(p.yaw, want, dt * 7.0)

func _stand(p: Person, dt: float) -> void:
	_turn(p, home.to_local(life.player.global_position), dt)
	p.actor.position = p.at
	p.actor.pose(p.yaw, 0, 0, false, false)
	var you := home.to_local(life.player.global_position)
	if life.years() < 1.5 and not nurse.held and p.stay > 0 and you.y < .3 and you.distance_to(p.at) < 2.2:   # 你还趴在地上：蹲下来听
		var low := smoothstep(0, .5, minf(p.stay, 4.0 - p.stay + .5))
		p.actor.squat(1.32 * low)
		p.actor.position.y += p.at.y + .018 * low
		p.actor.bend(-.35 * low)
		for i in 2: p.actor.reach(i, Vector3((i * 2 - 1) * .2, lerpf(.85, .98, low), -.2 - .3 * low))
		p.actor.head.rotation = Vector3(.05, 0, .07 * sin(p.stay * 5))
		return
	_glance(p)

## 站在跟前说话时看着你的脸，你矮就低下头
func _glance(p: Person) -> void:
	var to: Vector3 = p.actor.to_local(life.player.eye()) - Vector3(0, 1.55, 0)
	var yaw := atan2(-to.x, -to.z)
	if to.length() > 4 or absf(yaw) > 1.6: return
	p.actor.head.rotation = Vector3(clampf(atan2(to.y, Vector2(to.x, to.z).length()), -.6, .4), clampf(yaw, -1.0, 1.0), 0)

func _step(p: Person, dt: float) -> void:
	var q: Array = p.steps[0]
	match q[0]:
		"现身":
			p.at = q[1]
			p.out = true
			p.ease = 0.0
			_show(p, true)
			p.steps.pop_front()
		"进屋":
			p.out = false
			p.steps.pop_front()
		"没影":
			p.out = true
			_fade(p, 0.0)
			_show(p, false)
			p.steps.pop_front()
			life.shuttle.depart(p)
		"走":
			if _walk(p, q[1], dt): p.steps.pop_front()
		"门":
			var door := _door(q[1])
			_idle(p)
			if door == null:
				p.steps.pop_front()
			elif q[2]:
				if not door.is_open:
					door.toggle()
					p.opened = q[1]
				if door._t > .85: p.steps.pop_front()
			else:
				# 你跟在后头就给你留着门
				var you: Vector3 = door.to_local(life.player.global_position)
				p.wait += dt
				if p.opened == q[1] and you.length() < 2.2 and p.wait < 2.5 and not nurse.owns(p): return
				if p.opened == q[1] and door.is_open: door.toggle()
				p.opened = ""
				p.wait = 0.0
				p.steps.pop_front()
		"换鞋":
			if nurse.toddle.at_door(p, dt):
				p.wait = 0.0
				p.steps.pop_front()
		"梯":
			_ride(p, q, dt)

func _idle(p: Person) -> void:
	p.actor.position = p.at
	p.actor.pose(p.yaw, 0, 0, false, false)

func _walk(p: Person, to: Vector3, dt: float) -> bool:
	var pace := PACE * (.75 if p.who >= 2 or life.years() > 40 else 1.0)
	# 你挡在正前头就等一等，等不来再侧身过去
	var ahead := to - p.at
	var you := home.to_local(life.player.global_position) - p.at
	if not nurse.owns(p) and absf(you.y) < 1 and Vector2(you.x, you.z).length() < .7 and you.dot(ahead) > 0 and p.wait < 1.5:
		p.wait += dt
		_idle(p)
		return false
	if ahead.length() > .01:
		_turn(p, to, dt)
		p.phase += dt * 7.4 * pace
	p.at = p.at.move_toward(to, pace * dt)
	p.actor.position = p.at
	p.actor.pose(p.yaw, 0, p.phase, false, false, false, false, false, Vector3(0, 0, -pace))
	# 街上走远了、刚走来：淡出淡入
	var edge: float = block.gate.position.x + STREET - p.at.x
	_fade(p, 1.0 - smoothstep(0, 1.6, edge) if p.at.z > block.deep and edge < 2.0 and not nurse.trip.outside(p) and not life.shuttle.seamless(p) else 0.0)
	if p.at != to: return false
	p.wait = 0.0
	return true

## 叫电梯、进去、坐到那层、出来。你也可以跟着一块儿坐
func _ride(p: Person, q: Array, dt: float) -> void:
	var lift: Lift = block.lift
	var x: float = block.cw
	var inside := Vector3(x + (.38 if _slot(p) else -.38), 0, lift.position.z + .25)
	var car_y: float = lift.car.position.y + block.position.y
	var hall_z: float = home.plan.d + 1.1
	var phase: int = q[3] if q.size() > 3 else 0
	if q.size() < 4: q.append(0)
	match phase:
		0:   # 等电梯
			_turn(p, Vector3(x, p.at.y, lift.position.z), dt)
			_idle(p)
			if lift.stop == q[1] and not lift.moving and lift.want < 0:
				lift.call_to(q[1])
				if lift._door >= 1.0: q[3] = 1
			elif not lift.moving:
				# 另一人刚到站时，先让他开门走出轿厢，避免两层来回抢梯。
				for other in people:
					if other == p or other.steps.is_empty(): continue
					var trip: Array = other.steps[0]
					if trip[0] == "梯" and trip.size() >= 4 and trip[3] >= 1: return
				lift.call_to(q[1])
		1:   # 进去；门开着别让它关上
			lift._hold = maxf(lift._hold, 1.5)
			if _walk(p, Vector3(inside.x, car_y, inside.z), dt): q[3] = 2
		2:
			_turn(p, Vector3(x, p.at.y, hall_z), dt)
			p.at.y = car_y
			_idle(p)
			if lift.stop == q[2] and not lift.moving:
				lift._hold = maxf(lift._hold, 1.5)
				if lift._door >= 1.0: q[3] = 3
			elif not lift.moving:
				p.wait += dt
				if p.wait > 1.2: lift.call_to(q[2])   # 顿一下再按，来得及跟进来
		3:
			lift._hold = maxf(lift._hold, 1.5)
			if _walk(p, Vector3(x, car_y, hall_z), dt): p.steps.pop_front()

# ───────── 手上的动作 ─────────
func _do(p: Person, dt: float) -> void:
	var a: Node3D = p.actor
	var spot: Dictionary = home.spots.get(p.place, {})
	var look: Vector3 = spot.get("look", home.to_local(life.player.global_position))
	var t := p.beat + p.who * 1.7
	var k := smoothstep(0, 1, p.ease)
	if p.stay > 0 and not spot.has("seat"): return _stand(p, dt)
	if p.act == "睡觉":
		_lie(p, spot, k)
		return
	if spot.has("seat"):
		# 坐下：从跟前挪到座位上
		var seat: Vector3 = spot.seat
		var yaw := atan2(-(look.x - seat.x), -(look.z - seat.z))
		p.yaw = yaw if dt == 0 else rotate_toward(p.yaw, yaw, dt * 6.0)
		if k < .35:
			a.position = p.at
			a.pose(p.yaw, 0, 0, false, false)
			return
		a.position = p.at.lerp(seat, smoothstep(.35, 1, k))
		p.yaw = yaw
		a.position.y += .83 * (1 - a.scale.y) * smoothstep(.35, 1, k)   # 个子矮的也坐在垫子上，不陷进去
		_sit(p, t)
		return
	if p.act == "扫地": look = p.at + Vector3(sin(p.yaw), 0, cos(p.yaw)) * -1.0
	_turn(p, look, dt)
	a.position = p.at
	a.pose(p.yaw, 0, 0, false, false)
	match p.act:
		"做饭":
			a.bend(-.16)
			var stir := Vector3(.14 + .06 * cos(t * 4), 1.13 + .02 * sin(t * 8), -.42 + .05 * sin(t * 4))
			a.reach(1, stir)
			a.reach(0, Vector3(-.2, 1.0, -.36))
			a.props.put("锅铲", stir + Vector3(0, -.03, -.04), Vector3(.5, 0, .2 * sin(t * 4)))
			a.head.rotation.x = -.28
		"洗碗":
			a.bend(-.2)
			for i in 2: a.reach(i, Vector3((i * 2 - 1) * .1 + .04 * sin(t * 5 + i), .98 + .02 * cos(t * 5 + i * 2), -.44))
			a.head.rotation.x = -.3
		"洗漱":
			var up := smoothstep(-.2, .5, sin(t * 1.6))
			a.bend(-.3 + .15 * up)
			for i in 2: a.reach(i, Vector3((i * 2 - 1) * .08, lerpf(.95, 1.42, up), lerpf(-.5, -.34, up)))
			if up > .6: a.props.put("毛巾", Vector3(0, 1.45, -.36))
		"浇花":
			a.bend(-.22)
			a.reach(1, Vector3(.12, .98 + .02 * sin(t), -.46))
			a.props.put("喷壶", Vector3(.12, .95 + .02 * sin(t), -.48), Vector3(-.45 - .1 * sin(t * 1.3), 0, 0))
			a.head.rotation.x = -.3
		"扫地":
			var s := sin(t * 2.6)
			a.bend(-.2)
			a.reach(0, Vector3(-.02 + .05 * s, 1.12, -.26))
			a.reach(1, Vector3(.1 + .1 * s, .86, -.36))
			a.props.put("扫帚", Vector3(.04 + .1 * s, .98, -.36), Vector3(.24, 0, .3 * s))
			a.head.rotation.x = -.3
		"收拾东西":
			a.bend(-.14)
			a.reach(0, Vector3(-.18 + .07 * sin(t * 1.4), .95, -.44))
			a.reach(1, Vector3(.18 + .09 * sin(t * 1.9), .95 + .12 * maxf(0, sin(t * 1.1)), -.42))
			a.head.rotation = Vector3(-.25, .2 * sin(t * .7), 0)
		"叫你起床":
			a.bend(-.2)
			a.reach(1, Vector3(.18, 1.0 + .05 * sin(t * 6), -.5))
		"抓周":   # 蹲在地毯边上，冲你招手
			a.squat(1.3)
			a.position.y += .018
			a.bend(-.35)
			var beat := maxf(0, sin(t * 3.4))
			a.reach(0, Vector3(-.2, .72, -.3))
			a.reach(1, Vector3(.2, 1.0 + .16 * beat, -.5 + .1 * beat))
			a.head.rotation = Vector3(.12, 0, .06 * sin(t * 1.5))
		"陪你":
			if nurse.held: _glance(p)
			elif nurse.in_crib():   # 趴在摇篮边上逗你
				a.bend(-.5)
				for i in 2: a.reach(i, Vector3((i * 2 - 1) * (.12 + .06 * absf(sin(t * 3))), .92, -.52))
				a.head.rotation = Vector3(-.2, 0, .1 * sin(t * 1.5))
			elif life.years() < 3:   # 蹲下来逗你
				a.squat(1.3)
				a.position.y += .018
				a.bend(-.4)
				for i in 2: a.reach(i, Vector3((i * 2 - 1) * (.12 + .08 * absf(sin(t * 3))), .9, -.45))
				a.head.rotation = Vector3(.1, 0, .1 * sin(t * 1.5))
			else: _glance(p)
		"陪你写作业":
			a.bend(-.12)
			a.head.rotation.x = -.25

func _sit(p: Person, t: float) -> void:
	var a: Node3D = p.actor
	a.sit(p.yaw, 0.0 if p.act == "吃饭" else -.35)
	for i in 2: a.reach(i, Vector3((i * 2 - 1) * .15, 1.0, -.3))   # 手搭在腿上
	match p.act:
		"吃饭":
			var bite := smoothstep(-.1, .7, sin(t * 1.5))
			var hand := Vector3(.1, 1.2, -.42).lerp(Vector3(.05, 1.42, -.24), bite)
			a.reach(0, Vector3(-.16, 1.17, -.38))
			a.reach(1, hand)
			a.props.put("筷子", hand + Vector3(0, .02, -.02), Vector3(0, -.9, -.2))
			a.head.rotation = Vector3(-.12 + .1 * bite, .22 * sin(t * .37), 0)
		"看书":
			for i in 2: a.reach(i, Vector3((i * 2 - 1) * .14, 1.12, -.32))
			a.props.put("书", Vector3(0, 1.16, -.35), Vector3(.75, 0, 0))
			a.head.rotation = Vector3(-.32, .12 * sin(t * .5), 0)
		"看手机":
			a.reach(1, Vector3(.08, 1.18, -.33))
			a.props.put("手机", Vector3(.08, 1.24, -.35), Vector3(-.5, 0, 0))
			a.head.rotation.x = -.3
		"打电话":
			a.reach(1, Vector3(.17, 1.5, -.05))
			a.props.put("手机", Vector3(.165, 1.55, -.05), Vector3(0, PI / 2, 0))
			a.reach(0, Vector3(-.2, 1.05 + .1 * maxf(0, sin(t * 2.1)), -.36))
			a.head.rotation = Vector3(.05 * sin(t * 2.4), .15 * sin(t * .8), .08)
		"看电视":
			var tv: Vector3 = home.spots["电视"].look - a.position
			a.head.rotation.y = clampf(angle_difference(p.yaw, atan2(-tv.x, -tv.z)), -1.1, 1.1)
			if sin(t * .23) > .6:   # 端起杯子喝一口
				var sip := smoothstep(.6, .9, sin(t * .23))
				var hand := Vector3(.16, 1.1, -.32).lerp(Vector3(.05, 1.4, -.22), sip)
				a.reach(1, hand)
				a.props.put("茶杯", hand + Vector3(0, .03, -.03))
	if p.stay > 0:   # 坐着听你说话，扭过头来
		var you := home.to_local(life.player.global_position) - a.position
		a.head.rotation = Vector3(-.05, clampf(angle_difference(p.yaw, atan2(-you.x, -you.z)), -1.2, 1.2), 0)

func _lie(p: Person, spot: Dictionary, k: float) -> void:
	var a: Node3D = p.actor
	if k < .3:
		a.position = p.at
		a.pose(p.yaw, 0, 0, false, false)
		return
	a.reset_pose(false)
	a.position = p.at.lerp(spot.seat, smoothstep(.3, 1, k))
	# 平躺：头朝床头，脸朝上
	a.basis = Basis(Vector3.RIGHT, -PI / 2 * smoothstep(.3, 1, k)) * Basis(Vector3.UP, PI) * Basis.from_scale(a.scale)
	for leg in a.legs: leg.visible = k < .95   # 腿在被子里
	for i in 2:
		a.reach(i, Vector3((i * 2 - 1) * .25, .73, -.02))   # 胳膊顺在身子两边，盖在被子里
	a.suit.tucked = p.ease > .9   # 和被子一块儿显出来
	a.expression(.9 if p.stay > 0 else 0.0)

# ───────── 跟你有关的 ─────────
## 停下手里的事听你说话
func attend(who: int, seconds := 4.0) -> void:
	for p in people:
		if p.who == who: p.stay = seconds

## 要做大动作：先站起来，站到地上
func stand_up(who: int) -> void:
	for p in people:
		if p.who != who: continue
		p.ease = 0.0
		p.actor.position = p.at

func doing(who: int) -> String:
	for p in people:
		if p.who == who and p.steps.is_empty(): return p.act
	return ""

## 忙着自己的事时说的话；没什么可说就是空的
func line(who: int) -> String:
	var me: String = NAMES[who]
	var p: Person = null
	for q in people:
		if q.who == who: p = q
	if p == null: return ""
	if not p.steps.is_empty() and p.act in Plan.OUT:
		return "%s：%s" % [me, {"上班":"厂车在路边等着，想去厂里看看就跟我走" if life.shuttle.seamless(p) and life.years() >= 3 else "我上班去了，%s" % ("在家听话啊" if life.years() < 18 else "你也早点歇着"),"买菜":"我去趟菜市场，想吃什么？","应酬":"晚上有个饭局，别等我了","晨练":"我下楼活动活动","下楼遛弯":"我下楼转转，一会儿就回来"}[p.act]]
	if not p.steps.is_empty() and p.out: return "%s：可算到家了，累坏我了" % me
	var job: String = [life.s.fjob, life.s.mjob][who] if who < 2 else ""
	match p.act:
		"睡觉": return "%s迷迷糊糊睁开眼：怎么了？快去睡吧……" % me
		"做饭": return "%s：别进来，油烟大。再等一会儿就能吃了" % me
		"吃饭": return "%s：快坐下吃，菜要凉了" % me
		"洗碗": return "%s：放那儿吧，我来洗" % me
		"扫地": return "%s：抬抬脚，这儿还没扫" % me
		"浇花": return "%s：你看，这盆又冒新芽了" % me
		"看书": return "%s把书扣在腿上：这本写得真好，等你看得懂了给你看" % me if life.years() < 12 else "%s把书扣在腿上：这本写得真好，你也翻翻" % me
		"打电话": return "%s捂住话筒：等会儿啊，跟你姨说两句" % me
		"看电视": return "%s往旁边挪了挪：来，坐这儿一块儿看" % me
		"看手机": return "%s：没看什么，歇一会儿" % me
		"洗漱": return "%s满脸是水：等我洗完脸" % me
		"收拾东西": return "%s：%s" % [me, "我把上班用的东西归置归置" if job and not Plan.retired(life.s, who, life.day.date) else "屋里东西越攒越多，得理一理"]
		"陪你写作业": return "%s：别急，把题再读一遍" % me
	return ""

## 你进门有人招呼；半夜才回来会惊醒人；一家子吃饭时会聊两句
func _notice(dt: float) -> void:
	_tick -= dt
	if _greet > 0:
		_greet -= dt
		if _greet <= 0: _welcome()
	if _tick > 0: return
	_tick = .4
	var here: bool = life.at_home()
	if here != _inside:
		_inside = here
		if not here: _left = life.now()
		elif (life.now() - _left) * 24 > .5 and life.years() >= 3: _greet = 2.5
	if not here or life.years() < 3 or life.player.locked: return
	var meal: String = "%d %d" % [life.day.date, int(life.day.hour / 5)]
	if _chat == meal: return
	var eating := people.filter(func(p): return p.act == "吃饭" and p.steps.is_empty() and present(p) and p.beat > 6)
	if eating.size() < 2 or eating[0].actor.global_position.distance_to(life.player.global_position) > 5: return
	_chat = meal
	var i := hash(meal + str(life.s.seed)) % 5
	var x: String = NAMES[eating[0].who]
	var y: String = NAMES[eating[1].who]
	life.hud.say([
		"%s：今天这菜咸了点吧？　%s：你做一顿我尝尝" % [x, y],
		"%s：楼下老李家要搬走了　%s：是吗？住了这么些年" % [x, y],
		"%s：这个月水电费又涨了　%s：省着点吧，孩子还得用钱" % [x, y],
		"%s：今天累得腰都直不起来　%s：吃完你歇着，碗我来洗" % [x, y],
		"%s：周末去看看你妈？　%s：行，顺路买点水果" % [x, y]][i], 5)

func _welcome() -> void:
	if not life.at_home() or life.opened: return
	var night: bool = life.day.hour >= 22.5 or life.day.hour < 5
	for p in people:
		if not present(p) or p.out or not p.steps.is_empty(): continue
		if p.act == "睡觉" and not (night and life.years() < 18): continue
		p.stay = 3.5
		var words := "回来啦"
		if night and life.years() < 18: words = "几点了才回来？快洗洗睡"
		elif p.act == "做饭": words = "回来啦？洗洗手，饭马上好"
		elif p.act == "吃饭": words = "回来得正好，快坐下吃饭"
		elif life.years() >= 18: words = "回来啦，外头冷不冷？" if life.day.date % 2 else "回来啦，吃了没有？"
		else: words = "放学啦？先喝口水歇歇" if Story.school_day(life.day.date) and life.day.hour > 15 else "回来啦，外头好玩吗？"
		life.hud.say("%s：%s" % [NAMES[p.who], words], 4)
		return
