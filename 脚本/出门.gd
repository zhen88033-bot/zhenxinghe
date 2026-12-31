extends Node
## 抱着你出家门：出生那天从产房抱起来、走到路边坐车、一路开回家放进摇篮；平时下楼遛弯、见邻居、去自家铺子。
## 一直是同一个大人抱着你，中间不换人、不切镜头、不黑屏。挂在 抱娃.gd 下面，它的每一步交给这里的 step()。
## 人的位置仍用家里的坐标（哪怕人在医院），找路和量地方用市区坐标。
const Story := preload("res://脚本/人生档案.gd")
const Plan := preload("res://脚本/家人作息.gd")
const Car := preload("res://脚本/出门车.gd")
const Way := preload("res://脚本/探路.gd")
const Neighbour := preload("res://脚本/邻居.gd")
const Shop := preload("res://脚本/小铺.gd")
const Pal := preload("res://脚本/玩伴.gd")
const Pram := preload("res://脚本/婴儿车.gd")
const YOUNG := .16          ## 满俩月才抱下楼
const RANGE := 170.0        ## 遛弯离单元门最远
const BESIDE := [Vector3(-22.15, .08, -5.78), Vector3(-19.85, .08, -5.78)]   ## 产床两边（医院坐标）
const LEAN := .58    ## 俯身伸手指时弯多深
const TWIST := .4    ## 伸手那边的肩膀往前送多少
const CLOSE := .68    ## 伸手指的那位凑到离床中线这么近，才够得着你
const SHY := Vector2(.58, 1.6)   ## 这个岁数认生

## 大人伸到你手心里的手指
class Finger extends Node3D:
	var trip
	func prompt() -> String: return trip.finger_words()
	func use() -> void: trip.grip()

var nurse
var life
var house
var home: Node3D
var player: Player
var world: Travel
var city: City
var stage := ""              # 空的是没出门；产房、回家、遛弯
var car := Car.new()
var way: Way
var mate = null              # 跟着一块儿走的那位
var shop: Shop
var neighbours: Array[Neighbour] = []
var pal: Pal = null          # 楼下的小伙伴
var pram: Pram = null        # 停在单元门外的婴儿车
var elsewhere := false       # 你这会儿不在自家大人怀里（邻居抱着）
var gripped := false
var _time := 0.0             # 产房里过了多久，手指轻晃用
var _back := Vector3.INF     # 抱起你以后退回到哪儿
var _curl := 0.0             # 小手攥得多紧
var minding := false         # 你在提篮里

var _finger := Finger.new()
var _driver = null
var _list := []              # 产房里守着的人
var _wait := 0.0
var _path := PackedVector3Array()
var _seeking := false
var _goal := Vector3.INF
var _force := 0.0
var _check := 0.0
var _idle := 0.0
var _strayed := false
var _crumbs: Array[Vector3] = []
var _side := 0               # 另一位走在哪边：-1 左、1 右、0 跟在后头
var _side_check := 0.0
var _heading := 0.0          # 抱着你的人往哪边走，拐弯时慢慢转过来
var _lead_at := Vector3.INF
var _lead_pace := Vector3.ZERO
var _mate_pace := Vector3.ZERO
var _mate_way: Way           # 隔着床、隔着柱子落下了，自己找路赶上来
var _mate_path := PackedVector3Array()
var _mate_seeking := false
var _plans := []
var _out := 0.0
var _lone := 0.0
var _ask := 0.0
var _asked := -1
var _near := 0.0
var _roads := {}
var _on_road := false
var _yes := 0.0
var _lap: Neighbour = null
var _still := 0.0
var _ground := 0.0
var _sights := {}
var _shop_try := 0
var _shop_spots := []

func setup(owner_nurse) -> void:
	nurse = owner_nurse
	life = nurse.life
	house = nurse.house
	home = nurse.home
	player = nurse.player
	world = life.world
	city = world.city
	name = "出门"
	way = Way.new(city, player)
	_mate_way = Way.new(city, player)
	_finger.trip = self
	add_child(_finger)
	add_child(car)
	car.prepare(self)

func _exit_tree() -> void:
	car.outing = null   # 家都拆了，车里的人跟着没
	car._drop()
	_let_go()
	if is_instance_valid(player): player.glide = Vector3.ZERO

## 眼睛从 old 挪到 new：不一下子跳过去
func ease_from(old: Vector3, new: Vector3) -> void: player.glide = old - new

# ───────── 坐标 ─────────
func here(p) -> Vector3: return city.to_local(home.to_global(p.at))
func to_home(q: Vector3) -> Vector3: return home.to_local(city.to_global(q))
func _flat(v: Vector3) -> Vector2: return Vector2(v.x, v.z)
func _gap(a: Vector3, b: Vector3) -> float: return _flat(a).distance_to(_flat(b))
func _gate() -> Vector3: return city.to_local(home.outside.global_position)
func ward(q: Vector3) -> Vector3: return city.to_local(life.hospital.to_global(q))

func owns(p) -> bool: return stage != "" and (p == mate or p == _driver or p in _list)
func outside(p) -> bool: return stage != "" and (p == nurse.who or p == mate)
func in_basket() -> bool: return shop != null and minding and player.global_position.distance_to(shop.basket()) < .6

## 这会儿抱出去合适吗
func fine() -> bool:
	var h: float = life.day.hour
	return h >= 7.5 and h < 19.2 and not raining()

func raining() -> bool:
	var sky: Vector4 = life.day.sky_state
	return sky.x > .1 or sky.y > .1 or life.day.climate.w > .02

# ───────── 出生那天 ─────────
## 幕还没掀：爸妈守在产床两边，车停在医院外头
func born() -> void:
	stage = "产房"
	_wait = 0.0
	gripped = false
	_curl = 0.0
	_list = house.people.filter(func(q): return house.present(q)).slice(0, 2)
	for q in _list: _borrow(q)
	var from: Vector3 = ward(Vector3(0, 0, 15)) + world._city_at
	var to: Vector3 = _gate() + world._city_at
	if not car.bring(_flat(from), _flat(to), life.s.wealth == 2 and _list.size() > 1): push_warning("出门：家附近没有能通到医院的马路")
	bedside(0.0)

func _borrow(q) -> void:
	house._release(q)
	q.act = "照看"
	q.place = ""
	q.ease = 0.0
	q.stay = 0.0
	q.out = true
	house._show(q, true)
	q.spot.collision_layer = 0
	q.actor.wear(false)

## 守在床边：俯着身子看你。有一位凑到跟前，把手指伸到你手心里
func bedside(dt: float) -> void:
	_wait += 0.0 if player.locked or gripped else dt
	_time += dt
	var u := smoothstep(.4, 1.8, _wait) if _wait < 1.8 else 1.0
	for i in _list.size():
		var q = _list[i]
		q.at = to_home(ward(BESIDE[i]))
		if i < _list.size() - 1: house._turn(q, nurse._you(), dt)
		q.actor.position = q.at
		q.actor.pose(q.yaw, 0, 0, false, false)
		q.actor.bend(-.3 * u)
		for k in 2: q.actor.reach(k, Vector3((k * 2 - 1) * .2, lerpf(.75, 1.02, u), lerpf(-.12, -.55, u)))
		if i == _list.size() - 1: _offer(q, BESIDE[i], u, dt)
		var face: Vector3 = q.actor.to_local(player.eye())
		q.actor.head.rotation = Vector3(-.28 * u, clampf(atan2(-face.x, -face.z), -.7, .7) * u, .05 * sin(_wait * 1.3 + i))

## 站到床跟前，一只手撑着床沿，另一只伸出食指横在你手心里；你也把那只小手举起来
func _offer(q, from: Vector3, u: float, dt: float) -> void:
	if player.baby == null: return
	_curl = move_toward(_curl, 1.0 if gripped else 0.0, dt * 4.0)
	var size: float = player.baby.scale.x
	var bed: Vector3 = life.hospital.birth.position
	var side := signf(from.x - bed.x)
	var lie := Basis(Vector3.UP, player.lie_yaw)
	# 小手离得近的那只，举在胸口斜上方；没攥住时手指轻轻逗着，攥住了两只手一起微微地晃
	var arm := 1 if (lie.inverse() * (q.actor.global_position - player.global_position)).x > 0 else 0
	var sway := Vector3(0, .004 * sin(_time * 1.9), .003 * sin(_time * 1.3)) * _curl
	var at: Vector3 = player.global_position + lie * (Vector3((arm * 2 - 1) * .16, .29, -.22) * size + sway)
	var spot := Vector3(bed.x + side * CLOSE, from.y, life.hospital.to_local(at).z - .19)
	q.at = to_home(ward(from.lerp(spot, u)))
	house._turn(q, to_home(ward(Vector3(bed.x, 0, spot.z - .8 * TWIST))), dt)
	q.actor.position = q.at
	q.actor.pose(q.yaw, 0, 0, false, false)
	q.actor.bend(-LEAN * u)
	var body = q.actor
	var near := 0 if body.to_local(at).x < 0 else 1
	var dir: Vector3 = (life.hospital.global_basis * Vector3(-side, -.3, 0)).normalized()
	var tickle: Vector3 = dir * (.008 * sin(_time * 4.0) - .03 * (1.0 - u)) * (1.0 - _curl)
	var here: Vector3 = body.to_local(at + tickle)
	var pointing: Vector3 = (body.global_basis.inverse() * dir).normalized()
	var edge: Vector3 = body.to_local(life.hospital.to_global(Vector3(bed.x + side * .5, .9, spot.z - .22)))
	body.reach(1 - near, Vector3((1 - near * 2) * .2, .75, -.12).lerp(edge, u))
	body.reach(near, Vector3((near * 2 - 1) * .2, .75, -.12).lerp(here - pointing * body.suit.KNUCKLE, u))
	body.suit.point = {i = near, at = here, dir = pointing} if u > .5 else {}
	player.baby.holding = {i = arm, at = at, axis = dir, curl = _curl} if u > .5 else {}
	_finger.global_position = at

## 手抽回来
func _let_go() -> void:
	if is_instance_valid(player) and player.baby: player.baby.holding = {}
	for q in _list: if is_instance_valid(q.actor): q.actor.suit.point = {}

func aim() -> Node3D: return _finger if stage == "产房" and nurse.who == null and _list and _wait + float(gripped) > 1.5 else null
func _last_name() -> String: return nurse.NAMES[_list[-1].who]
func finger_words() -> String: return "松开手指" if gripped else "攥住%s的手指" % _last_name()

func grip() -> void:
	gripped = not gripped
	if gripped:
		nurse._say("你攥住了%s的一根手指。%s一动也不敢动：看，他不撒手" % [_last_name(), _last_name()] if life.s.sex == "男" else "你攥住了%s的一根手指。%s一动也不敢动：看，她不撒手" % [_last_name(), _last_name()], 0, 5)
		player.life.change(5, 6)
		if _wait < 900:
			_wait = 900   # 头一回才记；攥过以后松开，就该出院了
			nurse._warm(_list[-1].who, 3)
			Story.remember(life.s, life.day.date, "出生那天，我攥着%s的一根手指，攥了好久。" % _last_name())
	else: _wait = 900 + 0.01

## 护士台上「办理出院」
func discharge() -> void:
	if stage == "产房" and nurse.who == null: _take()
	else: life.hud.say("护士：手续都办好了，路上慢点儿", 3)

func _in_ward(dt: float) -> void:
	bedside(dt)
	if nurse.crying and nurse._cried > .8:
		nurse._say("护士：哭了哭了，嗓门真亮！%s长长地松了一口气" % _last_name(), 0, 5)
		_take()
	elif not gripped and (_wait > 24 and _wait < 900 or _wait > 908): _take()

func _take() -> void:
	gripped = false
	_let_go()
	var p = _list[-1]
	mate = _list[0] if _list.size() > 1 else null
	_back = to_home(ward(BESIDE[_list.size() - 1]))
	_list = []
	_crumbs.clear()
	stage = "回家"
	_strayed = false
	_idle = 9.0
	nurse._start(p, "", [["抱"], ["话", "%s：来，咱们回家喽" % nurse.NAMES[p.who]]] + _homeward())
	nurse.t = .39   # 本来就俯着身子，接着往下抱，不先直起腰
	life.hud._help(12)

func _homeward() -> Array:
	var r := [["走", "车"], ["上车"], ["乘"]] if is_instance_valid(car.ride) else []
	return r + _upstairs()

func _upstairs() -> Array:
	return [["走", "楼下"], ["上楼"], ["到", home.spots["摇篮"].at if player.lying else home.floor_near(nurse.RUG)], ["放", "摇篮" if player.lying else ""]]

# ───────── 每一帧（抱娃.gd 调） ─────────
func tick(dt: float) -> void:
	_around(dt)
	if stage == "": return _indoors(dt)
	if stage == "产房": return _in_ward(dt)
	_out += dt
	if stage == "回家" and nurse.held: _bottle()
	if _back.is_finite() and nurse.held:   # 抱起来，顺势从床跟前退开半步
		nurse.who.at = nurse.who.at.move_toward(_back, dt * .75)
		if nurse.who.at.is_equal_approx(_back) or nurse.steps[0][0] != "抱": _back = Vector3.INF
	if mate: _tag_along(mate, dt)
	if _driver and not is_instance_valid(car.ride):   # 停好车了，从街上走回来
		var q = _driver
		_driver = null
		_give_back(q)

## 回家的路再长也饿不着你：包里带着奶瓶
func _bottle() -> void:
	var n: Array = player.life.data.needs
	if minf(n[1], n[2]) > 15: return
	for i in [1, 2]: n[i] = maxf(n[i], 60.0)
	nurse._say("%s从包里摸出奶瓶，喂了你几口：饿了吧？就快到家了" % nurse.NAMES[nurse.who.who], 0, 4)

## 楼下的邻居、自家的铺子：人在附近才摆出来
func _around(dt: float) -> void:
	var close: bool = world.in_city and _gap(city.to_local(player.global_position), _gate()) < 80
	_near = _near + dt if close else 0.0
	if _near > 3.0 and neighbours.size() < 2: _near = 2.0 if _seat_neighbour() else -20.0
	elif _near > 4.0 and shop == null and Shop.of(life.s) and _shop_try < 3: _open_shop()
	var h: float = life.day.hour
	var out: bool = fine() and (h > 8.3 and h < 11.6 or h > 14.3 and h < 18.8)
	for n in neighbours: n.tick(dt, out and close)
	if pal == null and neighbours.size() and close:
		pal = Pal.new()
		pal.setup(self, neighbours[0])
		home.add_child(pal)
	if pal: pal.tick(dt, out and close)
	if pram == null and close and life.years() >= YOUNG and life.years() < 3:
		pram = Pram.new()
		pram.setup(self)
		home.add_child(pram)
	if pram:
		if _near > 3.4 and not pram.placed and pram._tried < 4 and neighbours.size() == 2: pram.place()
		pram.tick(dt, close)
	if shop: shop.tick(dt, close and h > 7.5 and h < 19.5 and house.people.any(func(p): return _opening(p) or at_work(p)), func(q): return way.fits(city.to_local(q)))

## 没出门的时候：没人管的娃娃得有人来接；下午天好，看你的人会抱你下楼
func _indoors(dt: float) -> void:
	if nurse.who != null or player.locked or not world.in_city: 
		_lone = 0.0
		return
	if not life.at_home(): return alone(dt)
	_lone = 0.0
	if _asked == life.day.date or life.day.hour < 15.45 or life.day.hour > 16.8 or life.years() < YOUNG or life.years() > 2.5 or not fine(): return
	if nurse.first.mode != "" or nurse._rest > 0 or player.velocity.length() > .1: return
	var who: int = Plan.minder(life.s, life.day.date)
	for p in nurse._awake():
		if p.who != who or p.act not in nurse.PLAYFUL or not p.steps.is_empty(): continue
		_asked = life.day.date
		if Plan.dice(life.s, life.day.date, who, "遛弯") > .7: return
		nurse._start(p, "%s：外头太阳正好，走，咱们下楼转转" % nurse.NAMES[p.who], [["起"], ["追"], ["抱"]] + stroll())
		return

## 读档时正在半路上，或者自己跑丢了：家里人抱起来，往家走；远就拦辆车
func alone(dt: float) -> void:
	if not world.in_city or player.locked or player.baby == null: return
	var lost: bool = life.years() < 1.5 and nurse.who == null and nurse._trail.is_empty() and (player.lying or player.global_position.distance_to(life.hospital.global_position) > 60)
	_lone = _lone + dt if lost else 0.0
	if _lone > 2.5: _rescue()

func _rescue() -> void:
	_lone = 0.0
	var all: Array = house.people.filter(func(q): return house.present(q))
	if all.is_empty(): return
	var p = all[-1]
	_borrow(p)
	stage = "回家"
	_crumbs.clear()
	mate = null
	p.at = home.to_local(player.global_position + Vector3(.6, 0, 0))
	p.at.y = _floor_under(p)
	var steps: Array = _upstairs()
	if _gap(here(p), _gate()) > 400 and car.bring(_flat(world.where()), _flat(_gate() + world._city_at), false): steps = _homeward()
	nurse._start(p, "%s把你抱了起来：走，回家" % nurse.NAMES[p.who], [["抱"]] + steps)

func stop() -> void:
	if stage == "" and not is_instance_valid(car.ride): return
	_let_go()
	_back = Vector3.INF
	var all := _list.duplicate()
	for q in [mate, _driver]: if q: all.append(q)
	stage = ""
	player.glide = Vector3.ZERO
	elsewhere = false
	if pram: pram.go_home()
	if _lap: _lap.arms = false
	_lap = null
	minding = false
	mate = null
	_driver = null
	_list = []
	_path.clear()
	_seeking = false
	car._drop()
	if nurse.who: _borrow_back(nurse.who)
	for q in all: _give_back(q)

func _borrow_back(q) -> void:
	q.steps.clear()
	q.out = false

func _give_back(q) -> void:
	house._release(q)
	q.act = ""
	house._settle_now(q)

## 车要收走了，先让坐着的人下来
func unload() -> void:
	for p in house.people:
		if is_instance_valid(p.actor) and p.actor.get_parent() != home:
			p.at = home.to_local(car.beside())
			p.actor.reparent(home, false)
			p.actor.position = p.at

## 跟你们一块儿走的那位：并着肩走在旁边，不时侧过头看看你；门窄、路窄的地方才让到后头跟着
func _tag_along(q, dt: float) -> void:
	if nurse.who == null or q.actor.get_parent() != home or dt <= 0: return
	var p = nurse.who
	var lead: Vector3 = p.at
	var pace := (lead - _lead_at).slide(Vector3.UP) / dt if _lead_at.is_finite() else Vector3.ZERO
	_lead_at = lead
	if pace.length() > 6: pace = Vector3.ZERO   # 往前挪了一截，不是走的
	_lead_pace = _lead_pace.lerp(pace, 1 - exp(-dt * 6))
	if _crumbs.is_empty() or _crumbs[-1].distance_to(lead) > .3: _crumbs.append(lead)
	if q.at.distance_to(lead) > 25: q.at = _crumbs[0]
	var moving := _lead_pace.length() > .3
	if moving: _heading = lerp_angle(_heading, atan2(-_lead_pace.x, -_lead_pace.z), 1 - exp(-dt * 3))
	_side_check -= dt
	if _side_check <= 0:
		_side_check = .2
		_pick_side(q, lead)
	# 旁边有地方就去旁边；没有就踩着前头的脚印，隔一步跟着
	var to: Vector3 = lead + _abreast(_side)
	if _side == 0:
		var next := 0   # 从离得最近的那个脚印接着踩
		for i in _crumbs.size(): if _crumbs[i].distance_to(q.at) < _crumbs[next].distance_to(q.at): next = i
		_crumbs = _crumbs.slice(next)
		while _crumbs.size() > 1 and _crumbs[0].distance_to(q.at) < .35: _crumbs.pop_front()
		to = _crumbs[0] if q.at.distance_to(lead) > 1.15 else q.at
	elif _crumbs.size() > 10: _crumbs.pop_front()
	var gap: float = q.at.distance_to(lead)
	if _side != 0 and gap < 1.6 or gap < 1.0:
		_mate_path.clear()
		_mate_seeking = false
	elif _side == 0 and gap > 1.5 and _mate_path.is_empty():
		if not _mate_seeking:
			_mate_seeking = true
			_mate_way.start(here(q), here(p))
		if _mate_way.work(2.0):
			_mate_seeking = false
			_mate_path = _mate_way.path.duplicate()
	while _mate_path.size() and _gap(here(q), _mate_path[0]) < .25: _mate_path.remove_at(0)
	if _mate_path.size(): to = to_home(_mate_path[0])
	var go: Vector3 = (to - q.at).slide(Vector3.UP)
	var fast: float = maxf(house.PACE * 1.5, _lead_pace.length() * (1.55 if gap < 2.0 else 1.9))
	var want: Vector3 = go * 2.2 + (_lead_pace if _side != 0 else Vector3.ZERO)
	if _mate_path.size(): want = go.normalized() * fast
	elif not moving and go.length() < .3: want = Vector3.ZERO
	want = want.limit_length(fast)
	# 换边、赶上来时别从抱着你的人身上穿过去
	var apart: Vector3 = (q.at - lead).slide(Vector3.UP)
	if apart.length() < .62 and apart.length() > .01:
		var away := apart.normalized()
		want += away * maxf(0, _lead_pace.dot(away) - want.dot(away) + (.62 - apart.length()) * 4.0)
	_mate_pace = _mate_pace.lerp(want, 1 - exp(-dt * 7))
	var speed := _mate_pace.length()
	if speed < .12:
		house._turn(q, lead, dt * .5)
		_keep_down(q, dt)
		house._idle(q)
	else:
		q.at = _sidestep(q.at, _mate_pace * dt, lead)
		_keep_down(q, dt)
		var way := atan2(-_mate_pace.x, -_mate_pace.z)
		q.yaw = rotate_toward(q.yaw, way, dt * 5.0)
		q.phase += dt * 7.4 * clampf(speed, .6, 2.2)
		q.actor.position = q.at
		q.actor.pose(q.yaw, 0, q.phase, false, false, false, false, false, Vector3(0, 0, -speed))
	var you: Vector3 = q.actor.to_local(player.eye())
	var glance := smoothstep(.1, .6, sin(_out * .8)) if speed >= .12 else 1.0
	if you.z < .5: q.actor.head.rotation.y = clampf(atan2(-you.x, -you.z), -1.0, 1.0) * glance

## 迈一步：前头是墙就顺着墙边绕，绕不开就等一等；也不往抱着你的人身上叠
func _sidestep(at: Vector3, step: Vector3, lead: Vector3) -> Vector3:
	var fits := func(q: Vector3) -> bool:
		var there := city.to_local(home.to_global(q))
		return way.fits(Vector3(there.x, 0, there.z))
	var free: bool = fits.call(at)
	var to := at
	for turn: float in [0.0, .5, -.5, 1.1, -1.1, 1.5, -1.5]:
		var q := at + step.rotated(Vector3.UP, turn) * cos(turn * .8)
		if free and not fits.call(q): continue
		to = q
		break
	var apart := (to - lead).slide(Vector3.UP)
	if apart.length() < .45:
		var out := (apart.normalized() if apart.length() > .01 else Basis(Vector3.UP, _heading) * Vector3.BACK) * minf(.45 - apart.length(), step.length() + .02)
		if fits.call(to + out): to += out
	if to == at and _side != 0:   # 卡住了：先让到后头去
		_side = 0
		_side_check = .8
	return to

## 并肩的位置：错开大半步，比抱着你的人稍稍靠前一点，你扭头就看得见
func _abreast(side: int) -> Vector3: return Basis(Vector3.UP, _heading) * Vector3(side * .85, 0, -.2)

func _pick_side(q, lead: Vector3) -> void:
	var clear := func(side: int) -> bool:
		for ahead: float in [0.0, .7]:
			var at := city.to_local(home.to_global(lead + _abreast(side) + Basis(Vector3.UP, _heading) * Vector3(0, 0, -ahead)))
			at.y = 0
			if not way.fits(at) or _road(_flat(at)) and not _road(_flat(city.to_local(home.to_global(lead)))): return false
		# 从这会儿站的地方过去，中间不能隔着墙
		var from := city.to_local(home.to_global(q.at))
		var there := city.to_local(home.to_global(lead + _abreast(side)))
		for k: float in [.35, .7]:
			var at := from.lerp(there, k)
			at.y = 0
			if not way.fits(at): return false
		return true
	var near := 1 if (Basis(Vector3.UP, -_heading) * (q.at - lead)).x >= 0 else -1
	for side: int in ([_side, -_side] if _side != 0 else [near, -near]):
		if clear.call(side):
			_side = side
			return
	_side = 0

# ───────── 大人的每一步 ─────────
func step(p, what: Array, dt: float) -> void:
	if pram:
		# 上楼前把车推回车位；进铺子前先抱出来，车搁在门口，出来接着坐
		if what[0] == "上楼" and what.size() < 2 and (pram.on or pram.away()):
			_path.clear()
			_seeking = false
			nurse.steps = ([] if pram.on else [["走", "婴儿车"], ["坐婴儿车"]]) + [["走", "车位"], ["停婴儿车"]] + nurse.steps
			nurse.t = 0.0
			return
		if what[0] == "进铺" and pram.on:
			nurse.steps.push_front(["抱出来"])
			nurse.t = 0.0
			return
		if pram.step(p, what, dt): return
	match what[0]:
		"话":
			nurse._say(what[1], 0, 3.5)
			nurse._next()
		"走": _walk(p, what[1], dt)
		"赶":   # 你在外头爬开了
			if nurse.t > 20 or _gap(p.at, nurse._you()) < .55: return nurse._next()
			_follow_you(p, dt, .5)
		"上车": _board(p)
		"乘": _ride(p)
		"歇脚":
			if _lean(p, dt): nurse.t = 0.0
			else: house._idle(p)
			if nurse.t > 7: nurse._next()
		"上楼": _stairs(p, what, dt, false)
		"下楼": _stairs(p, what, dt, true)
		"停":
			p.actor.position = p.at + Vector3(.05 * sin(nurse.t * 2.2), .01 * absf(sin(nurse.t * 2.2)), 0)
			p.actor.pose(p.yaw, 0, 0, false, false)
			if nurse.t > what[1]: nurse._next()
		"跟着": _heel(p, dt)
		"溜达": _wander(p, dt)
		"串门": _visit(p, neighbours[what[1]], dt)
		"进铺": _enter(p, what, dt, false)
		"出铺": _enter(p, what, dt, true)
		"守店": _mind_shop(p, dt)
		_: nurse._next()

## 打挺：能下地的下地，下不了的也得有个说法。返回真就是这里管了
func kick() -> bool:
	if stage == "": return false
	var p = nurse.who
	var me: String = nurse.NAMES[p.who]
	var now: String = nurse.steps[0][0]
	if pram and now in ["坐婴儿车", "抱出来", "停婴儿车"]: return true
	if pram and pram.on:
		nurse._say("%s：不坐啦？来，抱抱" % me, 0, 3)
		nurse.steps.push_front(["抱出来"])
		nurse.t = 0.0
		return true
	if _lap:
		_back_from(p, "%s把你递回%s怀里" % [_lap.title, me])
		return true
	if now == "乘":
		if car.state == "走" and not car._halt:
			car._halt = true
			nurse._say("%s：不坐了？好，靠边停一下，下来透口气" % me, 0, 4)
		return true
	if now in ["放", "上车"]: return true
	if now == "下楼" and p.at.z < home.plan.d - .3:   # 还没出家门呢，不去就不去
		house._release(p)
		stage = ""
		return false
	if now == "进铺" or now == "出铺": return true
	if player.lying:
		if stage == "回家" and _gap(here(p), ward(Vector3(-21, 0, -5))) < 45:
			nurse._say("%s：还不想走呀？那再躺会儿" % me, 0, 3)
			_path.clear()
			nurse._then([["走", "产床"], ["放", "产床"]])
		elif stage == "遛弯" and now not in ["上楼", "下楼"]:
			nurse._say("%s：不逛了？好，咱们回家" % me, 0, 3)
			_path.clear()
			nurse._then(_upstairs())
		elif now != "停":
			nurse._say("%s停下来拍拍你：外头凉，可不能往地上躺。歇会儿再走" % me, 0, 4)
			nurse.steps.push_front(["停", 4.0])
			nurse.t = 0.0
		return true
	if now in ["上楼", "下楼"] and not _level(p): return true   # 楼梯半中间放不下，到平台再说
	nurse._say("你使劲打挺。%s：好好好，下来，下来" % me, 0, 3)
	nurse.steps = [["放", ""], ["跟着"], ["抱"]] + nurse.steps
	nurse.t = 0.0
	return true

func _level(p) -> bool:
	var rise := fposmod(p.at.y + .05, home.block.fh)
	return rise < .1 or p.at.z > home.block.deep

## 放到哪儿（世界坐标）；空的就是照老办法放
func spot_for(place: String) -> Vector3:
	if place == "提篮": return shop.basket()
	if place == "产床": return life.hospital.birth.global_position - Vector3.UP * .05
	var p = nurse.who
	if stage == "" or p.at.z < home.plan.d: return Vector3.INF
	var ahead: Vector3 = home.global_basis * Vector3(-sin(p.yaw), 0, -cos(p.yaw))
	for k: float in [0.0, .8, -.8, 1.6, -1.6, 2.4, -2.4]:
		var q: Vector3 = home.to_global(p.at) + ahead.rotated(Vector3.UP, k) * .55
		if not player.test_move(Transform3D(Basis.IDENTITY, home.to_global(p.at) + Vector3.UP * .12), q - home.to_global(p.at)): return q + Vector3.UP * .05
	return home.to_global(p.at + Vector3.UP * .05)

## 放稳以后没有下一步了：回到产床上就重新守着
func settled(place: String) -> bool:
	if place != "产床": return false
	stage = "产房"
	_wait = 2.0
	_list = [nurse.who]
	if mate: _list.push_front(mate)
	mate = null
	nurse.who = null
	nurse.steps.clear()
	return true

# ───────── 在外头走 ─────────
func _target(key: String) -> Vector3:
	match key:
		"车": return city.to_local(car.beside())
		"产床": return ward(Vector3(-20.1, .08, -4.7))
		"楼下": return _gate()
		"铺子": return city.to_local(shop.to_global(Shop.DOORWAY + Vector3(0, 0, .9 if pram and pram.on else 0.0)))
		"婴儿车": return pram.behind()
		"车位": return pram.behind(true)
	var n: Neighbour = neighbours[int(key)]
	return city.to_local(n.to_global(Vector3(0, 0, -2.1 if pram and pram.on else -1.15)))

func _floor_under(p) -> float:
	var g: Vector3 = home.to_global(p.at)
	var q := PhysicsRayQueryParameters3D.create(g + Vector3.UP * .9, g + Vector3.DOWN * 2.5, 1, [player.get_rid()])
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	return home.to_local(hit.position).y if hit else p.at.y

func _keep_down(p, dt: float) -> void:
	p.at.y = lerpf(p.at.y, _floor_under(p), 1 - exp(-dt * 12))

func _walk(p, key: String, dt: float) -> void:
	if key == "车" and not is_instance_valid(car.ride): return nurse._then(_upstairs())
	_keep_down(p, dt)
	if _lean(p, dt):
		if stage == "遛弯" and nurse.steps[0][0] == "走":   # 你想去别处：先不串门、不回家
			while nurse.steps and nurse.steps[0][0] not in ["溜达", "上楼"]: nurse.steps.pop_front()
			if nurse.steps[0][0] == "上楼": nurse.steps = [["溜达"], ["走", "楼下"]] + nurse.steps
			nurse.t = 0.0
		return
	var goal := _target(key)
	var at := here(p)
	if _gap(at, goal) < .5:
		_path.clear()
		_seeking = false
		_strayed = false
		return nurse._next()
	if _strayed and _idle < 3.0: return _look_around(p, dt)
	if _strayed and stage == "回家": nurse._say("%s：看够了？走，回家" % nurse.NAMES[p.who], 20, 3)
	_strayed = false
	_travel(p, goal, dt)

func _travel(p, goal: Vector3, dt: float) -> void:
	var at := here(p)
	_force = maxf(0, _force - dt)
	if _path.is_empty() or _goal.distance_to(goal) > 1.0:
		if not _seeking or _goal.distance_to(goal) > 1.0:
			_goal = goal
			_seeking = true
			_path.clear()
			way.start(at, goal)
		_look_around(p, dt)
		if not way.work(6.0): return
		_seeking = false
		_path = way.path.duplicate()
		if way.short and (_path.is_empty() or _gap(_path[-1], at) < 2.0):
			# 四面都绕不过去：挤过眼前这一道再接着找
			_path = PackedVector3Array([at + (goal - at).slide(Vector3.UP).limit_length(6.0)])
			_force = 8.0
		return
	var to := to_home(_path[0])
	to.y = p.at.y
	_check -= dt
	if _check <= 0 and _force <= 0:
		_check = .25
		var ahead := (_path[0] - at).slide(Vector3.UP)
		if ahead.length() > .9 and not way.fits(Vector3(at.x, 0, at.z) + ahead.normalized() * .7):
			_path.clear()
			return
	if house._walk(p, to, dt * 1.3): _path.remove_at(0)

func _look_around(p, dt: float) -> void:
	house._idle(p)
	p.actor.head.rotation.y = .5 * sin(_out * .9)

## 你往哪边探身，就往哪边去。返回真就是正探着
func _lean(p, dt: float) -> bool:
	var f: float = clampf(player._key(KEY_W) + player._key(KEY_UP), 0, 1)
	var s: float = clampf(player._key(KEY_D) + player._key(KEY_RIGHT) - player._key(KEY_A) - player._key(KEY_LEFT), -1, 1)
	if f == 0 and s == 0 or not nurse.held:
		_idle += dt
		return false
	_idle = 0.0
	_strayed = true
	_path.clear()
	_seeking = false
	nurse.leaning = true
	var dir := Vector3(s, 0, -f).rotated(Vector3.UP, player._yaw).normalized()
	dir = (city.global_basis.inverse() * dir).normalized()
	var at := here(p)
	# 在单元门口继续往里探身，接上家人的进门和上楼路线。
	if stage == "遛弯" and _gap(at, _gate()) < .75 and dir.dot(city.global_basis.inverse() * (home.global_basis * Vector3.FORWARD)) > .7:
		_strayed = false
		nurse._then(_upstairs().slice(1))
		return true
	var me: String = nurse.NAMES[p.who]
	# 不离开单元门、医院、等着的车太远
	var hubs := [[_gate(), RANGE], [ward(Vector3(0, 0, 6)), 75.0]]
	if stage == "遛弯": hubs.pop_back()
	elif is_instance_valid(car.ride): hubs.append([city.to_local(car.ride.global_position), 50.0])
	var close := hubs.filter(func(h): return _gap(at, h[0]) < h[1])
	hubs.sort_custom(func(x, y): return _gap(at, x[0]) < _gap(at, y[0]))
	if close.is_empty() and _gap(at + dir, hubs[0][0]) > _gap(at, hubs[0][0]):
		nurse._say("%s：再走就远了，咱们就在这近边儿转转" % me, 10, 3)
	else:
		_check -= dt
		if _check <= 0:
			_check = .2
			_on_road = _road(_flat(at + dir * 1.2)) and not _road(_flat(at))
		if _on_road: nurse._say("%s把你搂紧了：马路上车多，咱们不过去" % me, 8, 3)
		else:
			var here_ := Vector3(at.x, 0, at.z)
			var free := way.fits(here_)   # 已经蹭着东西了，就只看走不走得出去
			for k: float in [0.0, .5, -.5, 1.0, -1.0, 1.4, -1.4]:
				var d := dir.rotated(Vector3.UP, k)
				var q := here_ + d * .45
				# 光看落脚的地方，会从细柱子、墙角中间蹭过去
				if not way.fits(q) or free and not (way.fits(here_ + d * .05) and way.fits(here_ + d * .15) and way.fits(here_ + d * .3)): continue
				_keep_down(p, dt)
				var to := to_home(q)
				to.y = p.at.y
				house._walk(p, to, dt)
				return true
	house._turn(p, p.at + home.global_basis.inverse() * (city.global_basis * dir), dt)
	house._idle(p)
	return true

## 这儿是不是走汽车的宽马路（市区坐标）
func _road(q: Vector2) -> bool:
	var v := q + _flat(world._city_at)
	var net = car.flow.net
	var k := Vector2i((v / 30.0).floor())
	if not _roads.has(k):   # 附近有哪些宽马路，记下来，免得每回都翻一大片
		var list := []
		var tile := Vector2i((v / net.TILE).floor())
		for x in range(-1, 2):
			for z in range(-1, 2):
				for i: int in net.tiles.get(tile + Vector2i(x, z), []):
					if net.widths[i] < 9 or maxf(car.flow.levels[i].x, car.flow.levels[i].y) > .15: continue
					var a: Vector2 = net.points[net.edges[2 * i]]
					var b: Vector2 = net.points[net.edges[2 * i + 1]]
					if Geometry2D.get_closest_point_to_segment(v, a, b).distance_to(v) < 60: list.append([a, b, net.widths[i] * .5 - .4])
		_roads[k] = list
	return _roads[k].any(func(r): return Geometry2D.get_closest_point_to_segment(v, r[0], r[1]).distance_to(v) < r[2])

# ───────── 坐车 ─────────
func _board(p) -> void:
	house._turn(p, home.to_local(car.ride.global_position), .016)
	house._idle(p)
	if nurse.t < .7 or mate and mate.at.distance_to(p.at) > 3.5 and nurse.t < 7: return
	var me: String = nurse.NAMES[p.who]
	car.sit_in(p.actor, "后")
	p.yaw = 0.0
	if mate:
		car.sit_in(mate.actor, "前" if car.taxi else "开")
		if not car.taxi:
			_driver = mate
			mate = null
	car.start_off(p.actor)
	_crumbs.clear()
	nurse._say("%s：师傅，回%s，开稳点儿，刚出生的" % [me, home.plan.address.get_slice("·", 0)] if car.taxi else "%s回头看了你一眼：都坐好了？回家喽，我慢慢开" % nurse.NAMES[_driver.who], 0, 5)
	nurse._next()

func _ride(p) -> void:
	nurse._cradle(p)
	_ask -= get_process_delta_time()
	if _ask > 0 or car.state != "走": return
	_ask = 1.0
	# 路过有名有姓的地方，指给你看
	var at := city.to_local(car.ride.global_position)
	var best: Array = city.estates.nearest(_flat(at), ["公园", "学校", "小学", "中学", "商场", "医院", "菜市场"], 130.0)
	if best[1].is_empty() or not best[1].get("n", "") or _sights.has(best[1].n): return
	if best[0] > 130: return
	_sights[best[1].n] = true
	_ask = 14.0
	nurse._say("%s：你看，那边是%s" % [nurse.NAMES[p.who], best[1].n], 0, 4)

## 停稳了，抱着你下车。done 是到地方了
func alight(done: bool) -> void:
	if stage == "" or nurse.who == null or not car.aboard: return
	var p = nurse.who
	var drove = _driver
	var eye := player.eye()
	car._release()
	var door: Vector3 = home.to_local(car.beside())
	var facing: float = car.ride.global_rotation.y - PI / 2 - home.global_rotation.y
	for q in [p, mate]:
		if q == null: continue
		q.actor.reparent(home, false)
		q.at = door if q == p else door + Basis(Vector3.UP, facing) * Vector3(.5, 0, .5)
		q.at.y = _floor_under(q)
		q.yaw = facing
		house._idle(q)
		q.actor.reset_physics_interpolation()
	if drove:
		if done: drove.actor.hide()
		else:   # 半路歇脚，开车的也下来
			mate = drove
			_driver = null
			mate.actor.reparent(home, false)
			mate.at = door + Basis(Vector3.UP, facing) * Vector3(.5, 0, .5)
			mate.at.y = _floor_under(mate)
	ease_from(eye, p.actor.to_global(nurse.ARMS))
	_crumbs.clear()
	_path.clear()
	_idle = 0.0
	nurse.t = 0.0
	if done:
		nurse._say("%s：到了，下车喽" % nurse.NAMES[p.who] if car.taxi else "%s：你们先上楼，我去停车" % nurse.NAMES[drove.who], 0, 4)
		car._go()
		nurse._next()
	else: nurse._then([["歇脚"], ["走", "车"], ["上车"]] + nurse.steps)

# ───────── 上楼、下楼 ─────────
func _stairs(p, what: Array, dt: float, down: bool) -> void:
	if what.size() < 2:
		what.append(true)
		p.out = not down
		p.steps = house.way_down(p) if down else house.way_up()
		if not down and mate:   # 另一位自己跟上来，进门各忙各的
			var q = mate
			mate = null
			house._show(q, true)
			house.come_in(q)
	if p.steps.size():
		house._step(p, dt * 1.12)
		return
	p.out = down
	if down:
		stage = "遛弯"
		_plans = ["邻居", "铺子"]
		_out = 0.0
		_idle = 0.0
	else: _arrive()
	nurse._next()

func _arrive() -> void:
	if stage == "回家" and not life.s.has("came_home"):
		life.s.came_home = true
		nurse._say("%s：到家啦。这儿就是咱们家，%s" % [nurse.NAMES[nurse.who.who], home.plan.address], 0, 6)
	stage = ""
	_path.clear()
	if _driver == null and not is_instance_valid(car.ride): return

# ───────── 遛弯 ─────────
func stroll() -> Array:
	return [["下楼"], ["溜达"]] + _upstairs()

## 在家里抱着你，你往门口探身。返回大人说的话，空的就是走
func refuse() -> String:
	if life.years() < YOUNG: return "想出去呀？还太小，过俩月再下楼"
	if raining(): return "外头刮风下雨的，咱们不出去"
	if not fine(): return "天都黑了，明儿再下楼" if life.day.hour > 12 else "天还没亮透呢，等会儿再下楼"
	if nurse.first.ceremony(): return "今天抓周，大伙儿都等着你呢"
	return ""

func set_out() -> void:
	stage = "遛弯"
	_plans = ["邻居", "铺子"]
	_strayed = false
	nurse._say("%s颠了颠你：想出去呀？走，下楼转转" % nurse.NAMES[nurse.who.who], 0, 3)
	if not life.s.has("first_out"):
		life.s.first_out = nurse.NAMES[nurse.who.who]
		Story.remember(life.s, life.day.date, "%s头一回抱我下楼，外头的光真亮。" % life.s.first_out)
	nurse._then(stroll())

func _wander(p, dt: float) -> void:
	_keep_down(p, dt)
	if _lean(p, dt): return
	_look_around(p, dt)
	if pram and pram.visible and not pram.on and nurse.t > 1.5: nurse._say("婴儿车停在门边上。看着它按 E，坐进去推着走", 900, 5)
	var me: String = nurse.NAMES[p.who]
	var why := ""
	if nurse.crying and nurse.t > 1.0 and nurse._cried > 0 or nurse.crying and nurse.loud > .5: why = "%s：不逛了不逛了，咱们回家" % me
	elif nurse._worst() < nurse.LOW: why = "%s：该%s了，回家" % [me, {"饿":"喂奶", "尿":"换尿布", "困":"睡觉"}.get(nurse.need(), "回去歇")]
	elif not fine(): why = "%s抬头看了看天：不早了，回家吧" % me if not raining() else "%s：变天了，快回家" % me
	if why:
		nurse._say(why, 0, 3)
		return nurse._next()
	if _idle < 4.0: return
	while _plans:
		var what: String = _plans.pop_front()
		if what == "邻居":
			for i in neighbours.size():
				if not neighbours[i].visible or _told_today("邻居%d" % i): continue
				_plans.push_front("邻居")
				nurse.steps = [["走", str(i)], ["串门", i]] + nurse.steps
				nurse.t = 0.0
				return
		elif shop and (shop.open or _keeps(p)):
			nurse._say(("%s：走，看看咱家铺子去" if shop.open else "%s：走，跟我开店门去") % me, 0, 3)
			nurse.steps = [["走", "铺子"], ["进铺"], ["放", "提篮"], ["守店"], ["抱"], ["出铺"]] + nurse.steps
			nurse.t = 0.0
			return
	if _idle < 25.0: return   # 没处可去了，再站一会儿晒晒太阳
	nurse._say("%s：晒够太阳了，咱们回家" % me, 0, 3)
	nurse._next()

var _met := {}
func _told_today(key: String) -> bool:
	if _met.get(key, -1) == life.day.date: return true
	_met[key] = life.day.date
	return false

## 站在邻居跟前。小的时候他逗你；认生的岁数他伸手要抱，你往哪边躲、往哪边探都行
func _visit(p, n: Neighbour, dt: float) -> void:
	var t: float = nurse.t
	var me: String = nurse.NAMES[p.who]
	var a: float = life.years()
	_keep_down(p, dt)
	house._turn(p, home.to_local(n.global_position), dt)
	house._idle(p)
	if _lap:
		player.carried(n.actor.to_global(nurse.ARMS), 0.0, dt)
		if t < 18 and not (nurse.crying and nurse.loud > .15) and player._key(KEY_E) == 0: return
		return _back_from(p, "%s：哎哟，想%s了，给你给你" % [n.title, me] if nurse.crying else "%s：真沉啦！来，还给%s" % [n.title, me])
	if t <= dt:
		n.offer = 0.0
		_yes = 0.0
		nurse._say("%s：哟，%s带宝宝下来啦！%s" % [n.title, me, "这才多大点儿，睫毛真长" if a < .4 else "又长胖啦" if a < 1 else "都这么高啦"], 0, 4)
		player.life.change(5, 4)
	var f: float = clampf(player._key(KEY_W) + player._key(KEY_UP), 0, 1)
	var s: float = clampf(player._key(KEY_D) + player._key(KEY_RIGHT) - player._key(KEY_A) - player._key(KEY_LEFT), -1, 1)
	var toward := 0.0
	if f != 0 or s != 0:
		nurse.leaning = true
		var dir := Vector3(s, 0, -f).rotated(Vector3.UP, player._yaw).normalized()
		toward = dir.dot((n.global_position - home.to_global(p.at)).slide(Vector3.UP).normalized())
	var asks: bool = a >= SHY.x and a < SHY.y and t > 3.5 and not (pram and pram.on)
	n.offer = move_toward(n.offer, 1.0 if asks else 0.0, dt * 1.4)
	if asks: nurse._say("%s伸出手：来，让%s抱抱" % [n.title, n.title.substr(1)], 30, 4)
	if asks and nurse.crying:
		player.life.change(5, -3)
		return _part(p, n, "你把脸埋进%s肩膀里哭。%s：认生呢，过两天熟了就好了" % [me, me])
	if toward > .4 and asks:
		_yes += dt
		if _yes > .8:
			_lap = n
			ease_from(player.eye(), n.actor.to_global(nurse.ARMS))
			elsewhere = true
			n.offer = 0.0
			n.arms = true
			nurse.t = 1.0
			player.life.change(5, 6)
			nurse._say("你张着胳膊扑过去，%s一把接住，乐得合不拢嘴" % n.title, 0, 4)
		return
	if toward < -.2 or toward != 0 and not asks:   # 你想去别处
		_yes -= dt
		if _yes < -.5: return _part(p, n, "你一个劲儿往%s怀里躲。%s：认生呢" % [me, me] if asks else "")
		return
	if t > (13.0 if asks else 9.0): _part(p, n, "%s：走啦，跟%s再见" % [me, n.title])

func _part(p, n: Neighbour, words: String) -> void:
	n.offer = 0.0
	nurse._say(words, 0, 3.5)
	if words.contains("认生"): nurse._warm(p.who, 2)
	_idle = 0.0
	nurse._next()

func _back_from(p, words: String) -> void:
	ease_from(player.eye(), p.actor.to_global(nurse.ARMS))
	_lap.arms = false
	_lap = null
	elsewhere = false
	nurse._kick = 0.0
	nurse._say(words, 0, 3.5)
	_idle = 0.0
	nurse._next()

# ───────── 下了地 ─────────
## 你自己爬、自己走，他在后头跟着
func _heel(p, dt: float) -> void:
	p.spot.collision_layer = 2
	if nurse.t <= dt: _still = 0.0
	_still = _still + dt if player.velocity.length() < .06 else 0.0
	if life.at_home():   # 自己爬回屋了
		stage = ""
		mate = null
		house._release(p)
		p.out = false
		return nurse._free()
	_follow_you(p, dt, 1.1)
	var me: String = nurse.NAMES[p.who]
	if stage == "遛弯" and _road(_flat(city.to_local(player.global_position))): nurse._say("%s几步赶过来：哎！马路上可不行" % me, 0, 3)
	elif nurse.crying and nurse._cried > .4: nurse._say("%s：来，抱抱" % me, 0, 2)
	elif not fine() or nurse._worst() < nurse.LOW: nurse._say("%s：不早了，来，抱你回家" % me, 0, 3)
	elif _still > 22: nurse._say("%s：地上凉，来，抱起来" % me, 0, 3)
	elif player.global_position.distance_to(home.outside.global_position) > RANGE and stage == "遛弯": nurse._say("%s：跑远啦，回来" % me, 0, 3)
	else: return
	nurse._next()

func pick_up() -> void:
	if nurse.steps and nurse.steps[0][0] in ["跟着", "守店"]: nurse._next()

func _follow_you(p, dt: float, near: float) -> void:
	var you: Vector3 = nurse._you()
	if _gap(p.at, you) <= near:
		house._turn(p, you, dt)
		house._idle(p)
		p.actor.head.rotation.x = -.4
		return
	var inside: bool = p.at.z < home.block.deep
	if not inside: _keep_down(p, dt)
	var to := you
	to.y = p.at.y
	house._walk(p, p.at.move_toward(to, 1.0), dt * 1.25)

# ───────── 自家铺子 ─────────
## 谁这会儿在铺子里看着（家人.gd 问）
## 这铺子是不是他在看
func _keeps(p) -> bool: return Shop.KINDS.has([life.s.fjob, life.s.mjob][p.who] if p.who < 2 else "") or p.who == 1 and life.s.mjob == "在自家店里帮忙"

## 看店的那位抱着你去开门、或者正在铺子里
func _opening(p) -> bool:
	if p != nurse.who or nurse.steps.is_empty(): return false
	return minding or _keeps(p) and (nurse.steps[0][0] in ["进铺", "出铺", "守店"] or nurse.steps[0] == ["走", "铺子"])

func at_work(p) -> bool:
	if shop == null or p.act != "上班" or not p.out or p.steps.size() or owns(p) or nurse.owns(p): return false
	return _keeps(p)

func work(p, dt: float) -> void:
	var on := at_work(p) and player.global_position.distance_to(shop.global_position) < 90
	if p.actor.visible != on: house._show(p, on)
	if not on: return
	var i: int = 1 if p.who == 1 and house.people.any(func(q): return q.who == 0 and at_work(q)) else 0
	p.at = home.to_local(shop.to_global(Shop.OWNER + Vector3(.55 * i, 0, -.75 * i)))
	p.yaw = lerp_angle(p.yaw, shop.global_rotation.y + PI - home.global_rotation.y, minf(1, dt * 5))
	p.beat += dt
	house._idle(p)
	p.actor.wear(true)
	if p.stay > 0:
		p.stay -= dt
		return house._glance(p)
	var t: float = p.beat
	p.actor.bend(-.1)
	for k in 2: p.actor.reach(k, Vector3((k * 2 - 1) * .16 + .05 * sin(t * 2.1 + k), 1.05 + (.12 * absf(sin(t * 1.7)) if shop.customer else 0.0), -.4))
	p.actor.head.rotation = Vector3(-.2 if shop.customer == null else .02, .25 * sin(t * .5), 0)

func _enter(p, what: Array, dt: float, leaving: bool) -> void:
	if what.size() < 2:
		var list: Array = Shop.ENTER.duplicate()
		if leaving:
			list.reverse()
			list = list.slice(1) + [Shop.DOORWAY]
		what.append(list)
	if what[1].is_empty():
		minding = not leaving
		if leaving:
			_idle = 0.0
			if pram and pram.away(): nurse.steps = [[], ["走", "婴儿车"], ["坐婴儿车"]] + nurse.steps.slice(1)
		return nurse._next()
	var to: Vector3 = home.to_local(shop.to_global(what[1][0]))
	if house._walk(p, to, dt): what[1].pop_front()

func _mind_shop(p, dt: float) -> void:
	p.spot.collision_layer = 2
	var t: float = nurse.t
	if t <= dt:
		player.lie_yaw = shop.global_rotation.y
		if not life.s.has("first_shop"):
			life.s.first_shop = true
			Story.remember(life.s, life.day.date, "我躺在自家%s的柜台后头，看外头人来人往。" % shop.trade[0])
		nurse._say("你躺在柜台后头的提篮里。来人了，冲他咿呀一声（点一下空格）；想走就哭", 0, 7)
	house._turn(p, home.to_local(shop.to_global(Vector3(-.5, 0, 3))), dt)
	house._idle(p)
	if fmod(t, 9.0) > 6.0: p.actor.head.rotation = Vector3(-.45, .5, 0)   # 隔一会儿低头看看你
	var away: bool = player.global_position.distance_to(shop.basket()) > 1.6
	if away:
		minding = false
		nurse.steps = [["跟着"]] + nurse.steps.slice(1)
		nurse.t = 0.0
	elif t > 110 or nurse.crying and nurse._cried > .6 or not fine() or nurse._worst() < nurse.LOW:
		nurse._say("%s：%s" % [nurse.NAMES[p.who], "哎，来了来了" if nurse.crying else "看够了吧？走，咱们回家"], 0, 3)
		minding = false
		nurse._next()

func babble() -> bool: return pal != null and pal.babble() or shop != null and in_basket() and shop.babble()

# ───────── 眼皮合上 ─────────
func drowsy() -> bool:
	if pram and pram.on: return pram.cosy()
	if stage != "回家" or not nurse.held or nurse.steps.is_empty(): return false
	return nurse.steps[0][0] == "乘" and car.state == "走" or nurse.steps[0][0] == "走" and nurse.steps[0][1] == "楼下" and _path.size() and not _strayed

func nap() -> void:
	if pram and pram.on: return pram.nap()
	if nurse.steps[0][0] == "乘":
		car.skip()
		return
	# 抱在怀里睡着了：睁眼已经快到楼下
	var p = nurse.who
	var at := here(p)
	var left := 0.0
	for q in _path:
		left += _gap(at, q)
		at = q
	if left < 45 or way.short: return
	var skip := left - 22
	at = here(p)
	while _path.size() > 1 and skip > _gap(at, _path[0]):
		skip -= _gap(at, _path[0])
		at = _path[0]
		_path.remove_at(0)
	at = at.move_toward(Vector3(_path[0].x, at.y, _path[0].z), skip)
	life.day.advance_time(left / 4000.0)
	p.at = to_home(at)
	if mate: mate.at = p.at
	_crumbs.clear()
	house._idle(p)
	player.carried(p.actor.to_global(nurse.ARMS), 0, 0.0)
	player.reset_physics_interpolation()
	city.follow(player.global_position)

# ───────── 摆邻居、摆铺子 ─────────
## 从单元门口笔直走得过去吗
func _open_line(a: Vector3, b: Vector3) -> bool:
	var n := ceili(a.distance_to(b) / .5)
	for i in range(1, n + 1):
		if not way.fits(a.lerp(b, float(i) / n)): return false
	return true

func _seat_neighbour() -> bool:
	var gate := _gate()
	gate.y = 0
	var out: float = (home.global_rotation - city.global_rotation).y
	var i := neighbours.size()
	for r: float in [6.0, 7.5, 9.0, 11.0, 4.5]:
		for k: float in [.95, -.95, .6, -.6, 1.3, -1.3, .3, -.3]:
			var q := gate + Vector3(sin(out + k), 0, cos(out + k)) * r
			if neighbours.any(func(n): return _gap(city.to_local(n.global_position), q) < 2.0) or shop and _gap(city.to_local(shop.global_position), q) < 5: continue
			if _road(_flat(q)) or not _open_line(gate, q) or not way.fits(q + Vector3(.5, 0, 0)) or not way.fits(q - Vector3(.5, 0, 0)): continue
			var n := Neighbour.new()
			n.setup(life, i)
			home.add_child(n)
			n.global_position = _on_ground(city.to_global(q))
			var face := gate - q
			n.global_rotation = Vector3(0, city.global_rotation.y + atan2(-face.x, -face.z), 0)
			neighbours.append(n)
			return true
	return false

func _on_ground(g: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(g + Vector3.UP * 1.2, g + Vector3.DOWN * 2, 1, [player.get_rid()])
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if hit else g

## 铺子摆在单元门附近一块空地上：身后身前都没东西，不压马路，走得过去
func _open_shop() -> void:
	var gate := _gate()
	gate.y = 0
	if _shop_spots.is_empty() and _shop_try == 0:
		var box := BoxShape3D.new()
		box.size = Vector3(5.4, 1.7, 6.6)
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = box
		query.collision_mask = 1
		query.exclude = [player.get_rid()]
		for r in range(13, 48, 3):
			for k in 20:
				var q := gate + Vector3(sin(TAU * k / 20), 0, cos(TAU * k / 20)) * r
				var turn := atan2(gate.x - q.x, gate.z - q.z)
				var b := Basis(Vector3.UP, turn)
				query.transform = city.global_transform * Transform3D(b, q + b * Vector3(0, 1.35, 1.5))
				if player.get_world_3d().direct_space_state.intersect_shape(query, 1).size() or neighbours.any(func(n): return _gap(city.to_local(n.global_position), q) < 5): continue
				if way._in_building(_flat(q)) or [-3.0, 0.0, 4.0].any(func(z): return _road(_flat(q + b * Vector3(0, 0, z)))): continue
				_shop_spots.append([q, turn])
	while _shop_spots:
		var spot: Array = _shop_spots.pop_front()
		var b := Basis(Vector3.UP, spot[1])
		var door: Vector3 = spot[0] + b * Shop.DOORWAY
		if not _open_line(gate, door):
			if _seeking: return _shop_spots.push_front(spot)
			way.start(gate, door)
			way.work(25.0)
			var far: bool = not way.done or way.short
			way.done = true
			if far: 
				if _shop_spots.size() % 4 == 0: return   # 分几帧试，别卡住
				continue
		var area := PackedVector2Array()
		for c in [Vector3(-3, 0, -2), Vector3(3, 0, -2), Vector3(3, 0, 4), Vector3(-3, 0, 4)]: area.append(_flat(spot[0] + b * c))
		city.clear_props(area)
		shop = Shop.new()
		shop.setup(life, Shop.of(life.s)[0])
		home.add_child(shop)
		shop.global_position = _on_ground(city.to_global(spot[0]))
		shop.global_rotation = Vector3(0, city.global_rotation.y + spot[1], 0)
		return
	_shop_try += 1
