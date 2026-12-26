extends Node
## 你自己爬出了家门，屋里的人又没顾上：对门的邻居开门看见，走过来抱起你，送回家里，跟家里人打声招呼再走。
## 平房、别墅没有对门，是隔壁的从巷子里走过来，推开院门。路上打挺，她就把你放下，在旁边守着。挂在 抱娃.gd 下面，坐标用家里的。
const Actor := preload("res://脚本/旅人.gd")
const Looks := preload("res://脚本/父母造型.gd")
const Story := preload("res://脚本/人生档案.gd")
const SURNAMES := ["孙","何","高","马","周","吴","郑","杨"]
const PACE := 1.2

var nurse
var life
var home: Node3D
var player: Player
var step := ""               # 空的是没她的事；来、抱、送、放、守、说、走
var holding := false
var title := ""
var actor: Actor
var at := Vector3.ZERO
var yaw := 0.0

var _t := 0.0
var _phase := 0.0
var _path: Array[Vector3] = []   # 她来的路，走的时候倒着走
var _todo: Array[Vector3] = []
var _way: Array[Vector3] = []    # 从家门里到你跟前
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _kick := 0.0
var _gate := false
var _fade := 1.0

func setup(owner_nurse) -> void:
	nurse = owner_nurse
	life = nurse.life
	home = nurse.home
	player = nurse.player
	name = "对门"

func _exit_tree() -> void:
	if holding and is_instance_valid(player): player.held = false

## 你还归她管着；送到家说完话往回走时就不算了
func busy() -> bool: return step != "" and step != "走"

## 这个钟点她在家、醒着
func around() -> bool: return life.day.hour >= 7 and life.day.hour < 21.5

func _make() -> void:
	if is_instance_valid(actor): return
	var n: int = hash([life.s.home.get("x", 0.0), life.s.home.get("z", 0.0), "对门"])
	title = SURNAMES[posmod(n, SURNAMES.size())] + "阿姨"
	actor = Actor.new()
	actor.gear = false
	actor.look = Looks.look(1, "", 1, posmod(n, 4), 36 + posmod(n, 9), n)
	home.add_child(actor)
	actor.scale = Vector3.ONE * actor.look.height

func come(trail: Array) -> void:
	_make()
	_way.assign(trail)
	var b = home.block
	var d: float = home.plan.d
	_path.clear()
	if b.flats():
		# 左手边那户的门口
		_path.append(Vector3(-b.h + .1 + .45, 0, d + .84))
	else:
		var out: Array = life.household._way_out()
		_path.assign([out[-1][1] - Vector3(5, 0, 0), out[-2][1]])
		if nurse._you().z < b.gate.position.z - 1.5: _path.append_array([out[2][1], out[0][1]])   # 你还在院子里：推门进来
	at = _path[0]
	_todo.assign(_path.slice(1))
	# 从离得最近的那个脚印接上，往你那边走
	var k := 0
	for i in _way.size(): if _way[i].z > d and (_way[k].z <= d or _way[i].distance_to(_path[-1]) < _way[k].distance_to(_path[-1])): k = i
	_todo.append_array(_way.slice(k))
	step = "来"
	_t = 0.0
	_fade = 1.0
	_kick = 0.0
	actor.show()
	_look_faded()
	var you: Vector3 = nurse._you() - at
	yaw = atan2(-you.x, -you.z)
	life.hud.say("%s：%s" % [title, "哟！这不是对门的宝宝吗？怎么自己跑出来了？" if b.flats() else "哎哟，谁家孩子？这不是隔壁的宝宝吗！"], 5)

func stop() -> void:
	if holding:
		holding = false
		if is_instance_valid(player): player.held = false
	if step != "" and is_instance_valid(actor): actor.hide()
	_shut_gate()
	step = ""

func _shut_gate() -> void:
	if not _gate: return
	_gate = false
	var door = life.household._door("院门")
	if door and door.is_open: door.toggle()

func _look_faded() -> void:
	for part: GeometryInstance3D in actor.find_children("*", "GeometryInstance3D", true, false): part.transparency = _fade

func _next(what: String) -> void:
	step = what
	_t = 0.0

func _turn(to: Vector3, dt: float) -> void:
	var v := to - at
	if Vector2(v.x, v.z).length() > .05: yaw = rotate_toward(yaw, atan2(-v.x, -v.z), dt * 7.0)

func _stand() -> void:
	actor.position = at
	actor.pose(yaw, 0, 0, false, false)

func _walk(to: Vector3, dt: float, pace := PACE) -> bool:
	_turn(to, dt)
	_phase += dt * 7.4 * pace
	at = at.move_toward(to, pace * dt)
	actor.position = at
	actor.pose(yaw, 0, _phase, false, false, false, false, false, Vector3(0, 0, -pace))
	# 院门在当中：到跟前推开
	if not home.block.flats():
		var z: float = home.block.gate.position.z - 1.6
		if absf(at.z - z) < 1.3 and absf(at.x) < 1.2 and not _gate:
			var door = life.household._door("院门")
			if door and not door.is_open:
				door.toggle()
				_gate = true
		elif _gate and absf(at.z - z) > 1.8: _shut_gate()
	return at.distance_to(to) < .05

func _stoop(k: float, hand: Vector3) -> void:
	_stand()
	actor.squat(1.3 * k)
	actor.position.y += at.y + .018 * k
	actor.bend(-.62 * k)
	var h: Vector3 = actor.to_local(hand)
	for i in 2: actor.reach(i, Vector3((i * 2 - 1) * .24, 1.0, -.2).lerp(h + Vector3((i * 2 - 1) * .09, -.06, .02), k))
	actor.head.rotation.x = -.35 * k

func _cradle() -> void:
	actor.reach(0, nurse.ARMS + Vector3(-.03, -.27, .03))
	actor.reach(1, nurse.ARMS + Vector3(.12, -.17, .02))
	actor.head.rotation = Vector3(-.3, .3, 0)

func tick(dt: float) -> void:
	if step == "": return
	_t += dt
	if _fade > 0 and step != "走":
		_fade = maxf(0, _fade - dt * 2)
		_look_faded()
	var you: Vector3 = nurse._you()
	if holding:
		_kick = _kick + dt if player._key(KEY_S) + player._key(KEY_DOWN) > 0 else 0.0
		if _kick > .3 and step == "送":
			_kick = 0.0
			life.hud.say("你使劲打挺。%s：哎哎，好，下来下来，阿姨看着你" % title, 3)
			_next("放")
	match step:
		"来":
			if life.at_home(): return _leave()   # 你自己爬回去了
			if at.distance_to(you) < .7 or _todo.is_empty() and at.distance_to(you) < 1.2: return _next("抱")
			# 你还在爬，就跟着你的脚印
			if nurse._trail.size() > _way.size():
				_todo.append_array(nurse._trail.slice(_way.size()))
				_way.assign(nurse._trail)
			if _todo.is_empty(): _walk(Vector3(you.x, at.y, you.z), dt)
			elif _walk(_todo[0], dt, PACE * 1.25): _todo.remove_at(0)
			if _t > 60: stop()
		"抱": _lift(dt)
		"送":
			if _way.is_empty(): return _next("放")
			var goal := _way[-1]
			var door: Door = nurse._door()
			if goal.z < home.plan.d + .1 and door._t < .85:   # 到你家门口了
				_turn(goal, dt)
				_stand()
				_cradle()
				if _t > 1.2 and not door.is_open: door.toggle()
			elif _walk(goal, dt): _way.pop_back()
			_cradle()
			player.carried(actor.to_global(nurse.ARMS), 0, dt)
		"放": _lower(dt)
		"守":
			if life.at_home(): return _thanks()
			if at.distance_to(you) > 1.1: _walk(Vector3(you.x, at.y, you.z), dt)
			else:
				_turn(you, dt)
				_stand()
				actor.head.rotation.x = -.4
			if _t > 9 or nurse.crying and _t > 1:
				_way.assign(nurse._trail)
				life.hud.say("%s：来，阿姨抱你回家，妈妈该着急了" % title if Story.at_home(life.s, 1) else "%s：来，阿姨抱你回家，家里该着急了" % title, 3)
				_next("抱")
		"说":
			_turn(you, dt)
			_stand()
			actor.head.rotation.x = -.35
			actor.reach(1, Vector3(.3, 1.35 + .05 * sin(_t * 9), -.3))
			if _t > 2.6: _leave()
		"走":
			if _todo.size():
				if _walk(_todo[0], dt): _todo.remove_at(0)
				_t = 0.0
				_close_door()
			elif nurse._door().is_open and life.at_home() and _t < 12:   # 等你离门口远了，替你家带上门
				_stand()
				_close_door()
			else:
				_stand()
				_fade += dt * 2
				_look_faded()
				if _fade >= 1:
					_shut_gate()
					actor.hide()
					step = ""

func _close_door() -> void:
	var door: Door = nurse._door()
	if door.is_open and life.at_home() and at.z > home.plan.d + .6 and nurse._you().z < home.plan.d - .9: door.toggle()

func _lift(dt: float) -> void:
	var u := _t / 1.3
	if not holding:
		_turn(nurse._you(), dt)
		_stoop(smoothstep(0, .42, u), player.eye())
		if u < .45: return
		if player.eye().distance_to(actor.global_position) > 1.7: return _next("守")
		holding = true
		player.held = true
		_from = player.eye()
		_way.assign(nurse._trail)
		life.hud._help(6)
	var up := smoothstep(.45, 1, u)
	_stoop(1 - up, _from.lerp(actor.to_global(nurse.ARMS), up))
	if up > .6: _cradle()
	player.carried(_from.lerp(actor.to_global(nurse.ARMS), up), 0, dt)
	if u < 1: return
	# 倒着走回去：从离她最近的脚印起
	while _way.size() > 1 and _way[-1].distance_to(at) > _way[-2].distance_to(at): _way.pop_back()
	_next("送")

func _lower(dt: float) -> void:
	var u := _t / 1.3
	if holding:
		if _t <= dt * 1.5 or _to == Vector3.ZERO:
			var ahead := Vector3(-sin(yaw), 0, -cos(yaw))
			_to = home.to_global(at + ahead * .3) if not life.at_home() else home.to_global(home.floor_near(at + ahead * .5))
			_to += Vector3.UP * (.03 + player._cam_y)
		var down := smoothstep(0, .55, u)
		_stand()
		var arms := actor.to_global(nurse.ARMS)
		_stoop(down, arms.lerp(_to, down))
		player.carried(arms.lerp(_to, down), 0, dt)
		if u >= .55:
			holding = false
			player.held = false
			player.lie_yaw = player.facing()
			life.hud._help(6)
		return
	_stoop(1 - smoothstep(.6, 1, u), _to)
	if u < 1: return
	_to = Vector3.ZERO
	if life.at_home(): _thanks()
	else: _next("守")

## 送到了：家里有人醒着就过来接，道声谢
func _thanks() -> void:
	_next("说")
	nurse._trail.clear()
	nurse._away = 0.0
	nurse.caught += 1
	life.player.life.change(5, 4)
	var p = nurse._nearest_of(nurse._awake())
	var words := "%s把你送进屋，冲里头喊：你家宝宝自己跑楼道里去啦！" % title if home.block.flats() else "%s把你送进屋，冲里头喊：你家宝宝自己跑院子里去啦！" % title
	if p != null:
		nurse._start(p, "%s　%s：哎呀！谢谢谢谢，我就转了个身" % [words, nurse.NAMES[p.who]], [["起"], ["追"], ["抱"], ["到", home.floor_near(nurse.RUG)], ["放", ""]])
	else: life.hud.say(words, 5)
	if not life.s.has("neighbour"):
		life.s.neighbour = true
		Story.remember(life.s, life.day.date, "我趁门没关爬了出去，是%s把我抱回来的。" % title)

func _leave() -> void:
	_next("走")
	_todo.clear()
	if at.z < home.plan.d: _todo.append_array([Vector3(0, 0, home.plan.d - .75), Vector3(0, 0, home.plan.d + .85)])
	for i in range(_path.size() - 1, -1, -1): _todo.append(_path[i])
