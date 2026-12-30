extends Node
## 小学上学、放学怎么走：离得近自己走；远的坐通学公交；家境宽裕、爸妈那会儿又腾得出手，就开车接送。
## 公交和爸妈的车都是真的开在街上：走到路边站牌或车跟前按 E 上车，车沿着马路开，看灯、跟车，
## 车上能扭头看、能在公交过道里走，半路随时能叫停下车。车的模型在 通学造型.gd。
const Story := preload("res://脚本/人生档案.gd")
const Plan := preload("res://脚本/家人作息.gd")
const Street := preload("res://脚本/街上.gd")
const Shapes := preload("res://脚本/通学造型.gd")
const Actor := preload("res://脚本/旅人.gd")
const Looks := preload("res://脚本/父母造型.gd")
const Spot := preload("res://脚本/人生互动.gd")
const NAMES := ["爸爸","妈妈"]
const WALK := 1000.0      ## 离学校直线这么近就走着去，米
const NEAR := 700.0       ## 离学校这么近就不再往车站领了
const LEAD := 110.0       ## 公交从站前多远开过来；开走时也留这么长一段路
const TRAFFIC := 30000.0  ## 路上的钟按每小时开这么多米走
const WALK_PACE := 0.06   ## 赶路时钟走得慢：平常一秒顶一分钟，照那样走，几百米也要迟到
const COAT := Color("20262e")

var life
var flow
var ride: Street.Actor      ## 现在在路上的那辆车
var trip := ""              ## 这辆车跑的是「去」还是「回」
var by := ""                ## 「公交」还是「开车」
var state := ""             ## 来、等、走、停、离
var aboard := false
var at := 0.0               ## 车开到路线的第几米
var who := -1               ## 开车的是爸爸还是妈妈
var _routes := {}
var _key := []
var _straight := INF
var _parent: Actor
var _crew: Array = []
var _leaf: MeshInstance3D
var _door := 0.0
var _spot: StaticBody3D
var _body: CollisionShape3D
var _signs: Array[Node3D] = []
var _seat := Vector3.ZERO
var _standing := false
var _halt := false
var _nap := false
var _patience := 0.0
var _gap := 0.0             # 下一趟公交还有几秒来
var _stuck := 0.0
var _bold := 0.0
var _arrived := false
var _done := {}             # 「去」「回」-> 哪天已经送到了
var _told := {}
var _home := true
var _best := INF
var _view := false
var _hint := ""
var _drivers := {}

func setup(owner_life) -> void:
	life = owner_life
	name = "上学路"
	process_mode = PROCESS_MODE_PAUSABLE
	process_physics_priority = 10   # 等玩家、街车都动完
	flow = life.world.get_node("街上")

func day_key() -> int: return life.day.date

## 读档、投胎、搬家、过完日子：路上的车收走，路线重算
func reset() -> void:
	_drop()
	_gap = 0.0
	_best = INF
	_home = life.active() and life.at_home()
	_drivers.clear()
	if not _pupil():
		_clear_signs()
		_key = []
		_routes = {}
		life.day.pace = 1.0
		return
	survey()

func _pupil() -> bool:
	return life.active() and life.s.alive and life.world.birth_home != null and life.stage() == "小学"

# ───────── 算路 ─────────
## 市区里一个节点在村庄坐标里的位置，街上.gd 用的就是这套
func _where(n: Node3D) -> Vector3:
	return life.world.city.to_local(n.global_position) + life.world._city_at

func _flat(p: Vector3) -> Vector2: return Vector2(p.x, p.z)

func gate() -> Node3D: return life.world.city.get_node(life.PRIMARY + "/校门口")

## 家换了才重算
func survey() -> void:
	var door := _where(life.world.birth_home.outside)
	if _key == [door]: return
	_key = [door]
	_routes = {}
	_clear_signs()
	var school := _where(gate())
	_straight = _flat(door).distance_to(_flat(school))
	if _straight <= WALK: return
	_routes = plan_routes(_flat(door), _flat(school))
	if _routes.is_empty():
		push_warning("上学路：家附近没有能通到学校的马路")
		return
	_signpost("去", "stop")
	_signpost("回", "stop")

## 来回两条路线。最近的几条马路要是断头路、跟外头不通，就再往远处找
func plan_routes(door: Vector2, school: Vector2) -> Dictionary:
	var theirs := kerbs(school, 1)
	var r := {}
	var ours := kerbs(door, 3)
	for way in ["去", "回"]:
		var q := _best_route(ours if way == "去" else theirs, theirs if way == "去" else ours, door)
		if q.is_empty():
			for one in kerbs(door, 600, 3):   # 由近到远一条条试，不通的一试就知道，很快
				q = _best_route([one] if way == "去" else theirs, theirs if way == "去" else [one], door)
				if not q.is_empty(): break
		if q.is_empty(): return {}
		r[way] = q
	return r

## 离 p 最近的几条能停车的地面马路，每条两个方向：[有向边, 停在第几米]
func kerbs(p: Vector2, count: int, reach := 1) -> Array:
	var tile := Vector2i((p / Street.Network.TILE).floor())
	var found := []
	for x in range(-reach, reach + 1):
		for z in range(-reach, reach + 1):
			for i: int in flow.net.tiles.get(tile + Vector2i(x, z), []):
				if flow.net.widths[i] < 5.5 or (flow.kinds[i] & 7) < 1: continue
				if maxf(flow.levels[i].x, flow.levels[i].y) > 0.15: continue
				var a: Vector2 = flow._start(2 * i)
				var b: Vector2 = flow._start(2 * i + 1)
				if a.distance_to(b) < 20: continue
				found.append([Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p), i])
	found.sort_custom(func(q, w): return q[0] < w[0])
	var seen := {}
	var r := []
	for q in found:
		if seen.has(q[1]): continue
		seen[q[1]] = true
		var any := false
		for e: int in [2 * q[1], 2 * q[1] + 1]:
			if not flow._allowed(e, false): continue
			var length: float = flow._start(e).distance_to(flow._start(e ^ 1))
			var along := clampf((p - flow._start(e)).dot(flow._direction(e)), 8, length - 8)
			for shift in [0, 8, -8, 16, -16, 28, -28, 44, -44, 60, -60]:
				var s: float = along + shift
				if s < 7 or s > length - 7 or not flow.cross.usable(e, s, false): continue
				r.append([e, s])
				any = true
				break
		if any: count -= 1
		if count <= 0: break
	return r

func _spot_of(q: Array) -> Vector2: return flow._start(q[0]) + flow._direction(q[0]) * q[1]

func _length(e: int) -> float: return flow._start(e).distance_to(flow._start(e ^ 1))

func _best_route(from: Array, to: Array, door: Vector2) -> Dictionary:
	var best := INF
	var pick := []
	for a in from:
		for b in to:
			var chain: PackedInt32Array = flow.drive_chain(a[0], b[0], a[1] < b[1])
			if chain.is_empty(): continue
			var meters: float = b[1] - a[1]
			for i in chain.size() - 1: meters += _length(chain[i])
			# 少走路要紧，宁可车多绕一点
			var cost: float = meters + 4.0 * minf(_spot_of(a).distance_to(door), _spot_of(b).distance_to(door))
			if cost < best:
				best = cost
				pick = [a, b, chain, meters]
	return {} if pick.is_empty() else _trace(pick[0], pick[1], pick[2], pick[3])

# 顺着前一条、后一条马路多接一段，车才有地方开过来、开走
func _extend(e: int, back: bool) -> int:
	var node: int = flow.net.edges[e] if back else flow.net.edges[e ^ 1]
	var k: int = flow.first[node]
	var best := -1
	var score := -0.3
	while k >= 0:
		var c: int = k ^ 1 if back else k
		if c != (e ^ 1) and flow._allowed(c, false):
			var v: float = flow._direction(c).dot(flow._direction(e))
			if v > score:
				score = v
				best = c
		k = flow.following[k]
	return best

func _trace(a: Array, b: Array, chain: PackedInt32Array, meters: float) -> Dictionary:
	var head: float = a[1]
	while head < LEAD:
		var e := _extend(chain[0], true)
		if e < 0 or e in chain: break
		chain.insert(0, e)
		head += _length(e)
	var tail: float = _length(b[0]) - b[1]
	while tail < LEAD:
		var e := _extend(chain[-1], false)
		if e < 0 or e in chain: break
		chain.append(e)
		tail += _length(e)
	var pts := PackedVector3Array()
	var acc := PackedFloat32Array()
	var speeds := PackedFloat32Array()
	var total := 0.0
	for e in chain:
		var side: Vector2 = flow._lane(e, false)
		var y: Vector2 = flow.levels[e >> 1]
		var p: Vector2 = flow._start(e) + side
		var q: Vector2 = flow._start(e ^ 1) + side
		pts.append_array([Vector3(p.x, y[e % 2], p.y), Vector3(q.x, y[1 - e % 2], q.y)])
		speeds.append_array([[19.0, 16.0, 14.0, 12.0, 10.0, 8.0][mini(flow.kinds[e >> 1] & 7, 5)], 6.0])
	for i in pts.size():
		if i > 0: total += pts[i - 1].distance_to(pts[i])
		acc.append(total)
	var r := {"edges": chain, "pts": pts, "acc": acc, "speeds": speeds, "total": total, "meters": meters}
	for k in [["stop", a], ["goal", b]]:
		var e: int = k[1][0]
		var i := chain.find(e) * 2 if k[0] == "stop" else chain.rfind(e) * 2
		r[k[0]] = acc[i] + k[1][1]
		r[k[0] + "_pull"] = maxf(0, flow.net.widths[e >> 1] * 0.5 - flow._lane_side(e, 99) - 1.55)
	return r

func _sample(r: Dictionary, s: float) -> Vector3:
	s = clampf(s, 0, r.total)
	var i := clampi(r.acc.bsearch(s) - 1, 0, r.pts.size() - 2)
	var span: float = r.acc[i + 1] - r.acc[i]
	return r.pts[i].lerp(r.pts[i + 1], (s - r.acc[i]) / span if span > 0.001 else 0.0)

# 折线拐角抹圆，靠站时往路边让
func place(r: Dictionary, s: float) -> Vector3:
	var reach := minf(7.0, minf(s, r.total - s))
	var p := Vector3.ZERO
	for i in 7: p += _sample(r, s + reach * (i - 3) / 3.0) / 7.0
	var pull := 0.0
	for k in ["stop", "goal"]: pull = maxf(pull, r[k + "_pull"] * (1.0 - smoothstep(5.0, 24.0, absf(s - r[k]))))
	if pull > 0:
		var d := (_sample(r, s + 3) - _sample(r, s - 3)).normalized()
		p += Vector3(-d.z, 0, d.x) * pull
	return p

func _pose(half: float) -> void:
	var r: Dictionary = _routes[trip]
	var front := place(r, minf(at + half * 0.7, r.total))
	var rear := place(r, maxf(at - half * 0.7, 0))
	var d := front - rear
	if d.length() < 0.5: return
	ride.position = (front + rear) * 0.5
	ride.rotation = Vector3(atan2(d.y, _flat(d).length()), atan2(-d.x, -d.z), 0)

# ───────── 今天怎么走 ─────────
## 这会儿谁能开车接送，没人就是 -1。上班早、下夜班、晚下班的都指望不上
func driver(way: String) -> int:
	var key := "%d%s" % [day_key(), way]
	if _drivers.has(key): return _drivers[key]
	var r := -1
	if life.s.wealth == 2:
		for i in 2:
			if r >= 0 or i not in Plan.members(life.s, day_key()): continue
			var t := Plan.shift(life.s, i, day_key())
			var last := Plan.shift(life.s, i, day_key() - 1)
			var free := t == Vector2.ZERO or (t.x >= 7.5 if way == "去" else t.y <= 16.7 or t.x > 18.5)
			if way == "去" and last.y > 30.3: free = false
			if free: r = i
	_drivers[key] = r
	return r

func mode(way := "去") -> String:
	if _routes.is_empty(): return "步行"
	return "开车" if driver(way) >= 0 else "公交"

func title(way := "去") -> String:
	return "通学公交站" if mode(way) == "公交" else NAMES[driver(way)] + "的车"

func kilometers() -> String:
	var d: float = _routes["去"].meters if not _routes.is_empty() else _straight * 1.3
	return "%.1f 公里" % (d / 1000) if d >= 1000 else "%d 米" % (roundi(d / 10) * 10)

func words(way := "去") -> String:
	match mode(way):
		"公交": return "学校离家 %s，坐通学公交去。站牌在路边，车来了按 E 上" % kilometers()
		"开车": return "学校离家 %s，%s开车送你，车停在楼外路边" % [kilometers(), NAMES[driver(way)]]
	return "学校离家 %s，走着去就行" % kilometers()

## 直接从面板过去时怎么说
func ride_text() -> String:
	match mode():
		"公交": return "坐通学公交到了"
		"开车": return NAMES[driver("去")] + "开车送你到了"
	return "走着到了"

func door_side(way: String, key: String) -> Vector3:
	var r: Dictionary = _routes[way]
	var d := (_sample(r, r[key] + 3) - _sample(r, r[key] - 3)).normalized()
	return place(r, r[key]) + Vector3(-d.z, 0, d.x) * 2.6 + d * 2.0

func at_school() -> bool:
	return life.world.in_city and life.world.city.get_node(life.PRIMARY).contains_local(life.world.city.get_node(life.PRIMARY).to_local(life.player.global_position))

func _to(p: Vector3) -> float: return _flat(life.world.where()).distance_to(_flat(p))

## 现在该是哪一趟，没有就是空的
func wanted() -> String:
	if not _pupil() or not life.world.in_city or _routes.is_empty() or not Story.school_day(day_key()): return ""
	if life.s.injury != "": return ""
	var h: float = life.day.hour
	if h >= 6.3 and h < 11.5 and _done.get("去", -1) != day_key() and not at_school(): return "去"
	if h >= 16.45 and h < 18.5 and _done.get("回", -1) != day_key() and not life.at_home() and _to(_where(gate())) < 450: return "回"
	return ""

## 课堂要导航到教室时先问这里：还没坐上车就先往车那儿领
func lead() -> bool:
	if aboard: return true
	var way := wanted()
	if way == "" or way == "去" and _to(_where(gate())) < NEAR: return false
	if _to(door_side(way, "stop")) > 1500: return false
	life.hud.atlas.navigate(_flat(door_side(way, "stop")), title(way))
	return true

# ───────── 站牌 ─────────
func _clear_signs() -> void:
	for n in _signs: if is_instance_valid(n): n.queue_free()
	_signs.clear()

func _signpost(way: String, key: String) -> void:
	var r: Dictionary = _routes[way]
	var d := (_sample(r, r[key] + 3) - _sample(r, r[key] - 3)).normalized()
	var root := Node3D.new()
	root.name = "通学公交站牌"
	life.world.city.add_child(root)
	var right := Vector3(-d.z, 0, d.x)
	root.position = place(r, r[key]) + right * 2.5 + d * 5.2 - life.world._city_at
	root.rotation.y = atan2(-d.x, -d.z)
	var s := Shaper.new(314)
	s.tube(Vector3(0, 0, 0), Vector3(0, 2.75, 0), .04, .04, 10, Shaper.METAL, Shapes.STEEL, true)
	s.tube(Vector3(0, 0, 0), Vector3(0, .08, 0), .2, .17, 14, Shaper.CONCRETE, Color("8d9095"), true)
	s.box(.05, 1.5, -.02, .95, 2.7, .02, Shaper.PAINT, Shapes.TRIM)
	s.box(.05, 2.3, -.024, .95, 2.7, .024, Shaper.PAINT, Color("b5322a"))
	var pole := MeshInstance3D.new()
	pole.mesh = s.mesh()
	pole.visibility_range_end = 220
	root.add_child(pole)
	preload("res://脚本/街边造型.gd").block(root,"站杆",Transform3D.IDENTITY)
	for face: float in [-1, 1]:
		for row in [["通学公交", 2.5, .0042], ["星河小学\n%s" % ("往学校" if way == "去" else "回家"), 1.92, .0036]]:
			var text := Label3D.new()
			text.font = preload("res://资源/字体.tres")
			text.font_size = 48
			text.pixel_size = row[2]
			text.text = row[0]
			text.modulate = Color("fff7e0")
			text.outline_size = 0
			text.position = Vector3(.5, row[1], face * .03)
			text.rotation.y = 0.0 if face > 0 else PI
			text.visibility_range_end = 60
			root.add_child(text)
	var c: Vector3 = place(r, r[key]) + right * 2.4 - life.world._city_at
	var area := PackedVector2Array()
	for q in [Vector2(-5, -1.6), Vector2(6, -1.6), Vector2(6, 1.9), Vector2(-5, 1.9)]:
		var p: Vector3 = c + d * q.x + right * q.y
		area.append(Vector2(p.x, p.z))
	life.world.city.clear_props(area)
	_signs.append(root)

# ───────── 车 ─────────
func _spawn(way: String, parked: bool) -> void:
	_drop()
	trip = way
	by = mode(way)
	who = driver(way)
	ride = Street.Actor.new()
	ride.edge = -1
	ride.name = "通学车"
	ride.kind = "bus" if by == "公交" else "car"
	ride.half = Shapes.HALF if by == "公交" else 2.32
	ride.wide = Shapes.WIDE if by == "公交" else 0.945
	flow.add_child(ride)
	flow.guests.append(ride)
	at = _routes[way].stop if parked else ride.half
	state = "等" if parked else "来"
	_door = 1.0 if parked else 0.0
	_arrived = false
	_halt = false
	_patience = 75.0
	_shell(false)
	if by == "公交": _staff()
	_spot = Spot.make(ride, Vector3(ride.wide + .12, .2, (Shapes.DOOR.x + Shapes.DOOR.y) / 2 if by == "公交" else .7), Vector3(.5, 2.2, 1.3 if by == "公交" else 1.5), "上车  ·  " + ("通学公交　" if by == "公交" else NAMES[who] + "的车　") + ("往学校" if way == "去" else "回家"), board)
	var body := StaticBody3D.new()
	_body = CollisionShape3D.new()
	_body.shape = BoxShape3D.new()
	_body.shape.size = Vector3(ride.wide * 2, 2.4 if by == "公交" else 1.6, ride.half * 2)
	_body.position.y = _body.shape.size.y / 2 + .1
	_body.disabled = true
	body.add_child(_body)
	ride.add_child(body)
	_pose(ride.half)
	ride.reset_physics_interpolation()
	_refresh_spot()

# 公交里外一个样；爸妈的车从外面看是街车，坐进去换成车厢
func _shell(inside: bool) -> void:
	if by == "公交":
		ride.mesh = Shapes.bus()
		if not _leaf:
			_leaf = MeshInstance3D.new()
			_leaf.mesh = Shapes.leaf()
			ride.add_child(_leaf)
			for z: float in [-Shapes.HALF - .01, Shapes.HALF + .01]:
				var text := Label3D.new()
				text.font = preload("res://资源/字体.tres")
				text.font_size = 40
				text.pixel_size = .005
				text.text = "通学公交　星河小学"
				text.modulate = Color("ffc04a")
				text.outline_size = 0
				text.position = Vector3(0, 2.46, z)
				text.rotation.y = PI if z < 0 else 0.0
				text.visibility_range_end = 90
				ride.add_child(text)
	else:
		_furnish("越野", inside)
		ride.set_instance_shader_parameter("coat", COAT)
		ride.set_instance_shader_parameter("crew", .3)   # 车里坐着真人，只要亮灯
		ride.set_instance_shader_parameter("plate", 77.0)

# 车身不换，坐进去就把粗的座椅换成细的内饰
func _furnish(title: String, inside: bool) -> void:
	ride.mesh = Street.Models.Vehicle.model(title).mesh
	ride.set_instance_shader_parameter("bare", float(inside))
	var room: Node3D = ride.get_node_or_null("内饰")
	if inside and not room:
		room = Street.Drivable.furnish(ride, title)
		room.name = "内饰"
	if room: room.visible = inside

func _person(place_at: Vector3, look := {}, k := 1.0, pupil := false) -> Actor:
	var a := Actor.new()
	a.male = pupil and _crew.size() % 2 == 0
	a.gear = false
	a.look = look
	ride.add_child(a)
	a.scale = Vector3.ONE * (look.height if look else k)
	a.position = place_at
	return a

func _sit(a: Actor, x: float, top: float, z: float) -> void:
	a.position = Vector3(x, top - .83 * a.scale.y, z)
	a.sit(0.0)

func _staff() -> void:
	var driver_seat := _person(Vector3.ZERO, Looks.look(0, "公交司机", 1, 3, 45, 31))
	_sit(driver_seat, -.7, .98, -3.06)
	driver_seat.reach(0, Vector3(-.17, 1.2, -.48))
	driver_seat.reach(1, Vector3(.17, 1.2, -.48))
	var helper := _person(Vector3(-.62, Shapes.FLOOR, -2.05), Looks.look(1, "社区网格员", 1, 0, 40, 32))   # 照管员，站在前门旁边
	helper.pose(PI, 0, 0, false, false)
	_crew = [driver_seat, helper]
	for q in [[-1, 0], [1, 3], [-1, 4]]:
		var kid := _person(Vector3.ZERO, {}, .72, true)
		_sit(kid, q[0] * .92, Shapes.FLOOR + Shapes.SEAT, Shapes.ROWS[q[1]])
		_crew.append(kid)

func _drop() -> void:
	if aboard: _release()
	if is_instance_valid(ride):
		flow.guests.erase(ride)
		ride.hide()
		ride.queue_free()
	ride = null
	_leaf = null
	_parent = null
	_spot = null
	_body = null
	_crew = []
	state = ""
	trip = ""
	if who >= 0 and life.household and is_instance_valid(life.household) and life.household.escort == who: life.household.set_escort(-1)
	who = -1

func _parked() -> bool: return state in ["等", "停"]

func _refresh_spot() -> void:
	if _spot: _spot.collision_layer = 2 if _parked() and not aboard and not _arrived else 0
	if not _body: return
	var q: Vector3 = ride.to_local(life.player.global_position)
	var clear: bool = absf(q.x) > ride.wide + .35 or absf(q.z) > ride.half + .35
	if not _parked() or aboard: _body.disabled = true
	elif clear: _body.disabled = false

# 你出了家门，开车的那位已经在车边等着了
func _chauffeur() -> void:
	if by != "开车": return
	var out: bool = aboard or trip == "回" or not life.at_home()
	if out and not _parent:
		_parent = _person(Vector3.ZERO, Looks.of(life.s, who, life.years()))
		_seat_parent()
	if _parent: _parent.visible = out
	if life.household and is_instance_valid(life.household): life.household.set_escort(who if out else -1)

func _seat_parent() -> void:
	if not _parent: return
	if aboard or _arrived or not _parked():
		_sit(_parent, -.37, .68, .0)
		_parent.reach(0, Vector3(-.15, 1.18, -.46))
		_parent.reach(1, Vector3(.15, 1.18, -.46))
		_parent.visible = aboard
	else:
		_parent.position = Vector3(ride.wide + .42, 0, -.75)
		_parent.pose(-PI / 2, 0, 0, false, false)

# ───────── 上车、下车 ─────────
func board() -> void:
	var player: Player = life.player
	if aboard or not ride or not _parked() or player.locked or player.riding: return
	aboard = true
	state = "走"
	_halt = false
	_gap = 0.0
	_standing = false
	_seat = Vector3(.86, Shapes.FLOOR + Shapes.SEAT + .64, Shapes.ROWS[1]) if by == "公交" else Vector3(.12, 1.29, .72)
	player.held = true
	_view = player.third_person
	player.third_person = false
	player.look_to(ride.global_rotation.y, -.05)
	_shell(true)
	_seat_parent()
	_refresh_spot()
	_hint = ""
	var pal: Node3D = life.schoolday.sites.friend
	if is_instance_valid(pal): pal.hide()
	life.hud.atlas.navigate(_flat(door_side(trip, "goal")), "星河小学" if trip == "去" else "回家下车的地方")
	life.hud._help(14)
	var left := "%.1f 公里" % ((_routes[trip].goal - at) / 1000)
	if by == "公交": life.hud.say("照管员：坐好扶稳，%s还有 %s" % ["到学校" if trip == "去" else "到你家", left], 5)
	else: life.hud.say("%s：%s系好安全带，%s" % [NAMES[who], "书包放边上，" if trip == "去" else "今天在学校怎么样？", "咱们出发" if trip == "去" else "回家"], 5)

# 只放开人，不挪位置
func _release() -> void:
	aboard = false
	var player: Player = life.player
	player.held = false
	player.third_person = _view
	player.velocity = Vector3.ZERO
	player.hint.emit("")
	life.day.pace = 1.0
	life.hud._help(6)

func leave() -> void:
	if not aboard or not _parked(): return
	var player: Player = life.player
	var door := Vector3(ride.wide + .75, .15, (Shapes.DOOR.x + Shapes.DOOR.y) / 2 if by == "公交" else .7)
	var from := player.eye()
	_release()
	player.global_position = life.world.city.to_global(life.world.city.outside(life.world.city.to_local(ride.to_global(door))))
	player._slip = from - player.eye()
	_shell(false)
	_patience = 40.0
	var pal: Node3D = life.schoolday.sites.friend
	if is_instance_valid(pal):
		life.schoolday.sites.trail.clear()
		pal.global_position = player.global_position + ride.global_basis.z * 1.2
		pal.show()
	if _arrived:
		_done[trip] = day_key()
		if trip == "去":
			life.classroom.guide()
			life.hud.say("%s：好好上课" % NAMES[who] if by == "开车" else "到学校了，跟着导航去教室", 4)
		else:
			life.hud.atlas.navigate(life.hud.atlas.places["出生的家"], "出生的家")
			life.hud.say("%s：你先上楼，我去停车" % NAMES[who] if by == "开车" else "到家附近了，跟着导航回家", 4)
	else:
		life.hud.say("%s把车靠边停下等你，想走了再上车" % NAMES[who] if by == "开车" else "你在半路下了车，公交等一小会儿就走", 4)
	_seat_parent()
	_refresh_spot()

## 坐在车上时的按键。返回真就是这儿收下了
func key(code: int) -> bool:
	if not aboard or life.get_tree().paused: return false
	match code:
		KEY_E:
			if _nap: return true
			if _parked(): leave()
			else:
				_halt = not _halt
				life.hud.say(("%s：好，前面靠边" % NAMES[who] if by == "开车" else "照管员：师傅，靠边停一下") if _halt else "不下了，接着走", 3)
		KEY_SPACE: pass   # 车里跳不起来
		KEY_ENTER, KEY_KP_ENTER: doze()
		KEY_C:
			if by == "公交" and _standing:
				var row := 0
				for i in Shapes.ROWS.size():
					if absf(Shapes.ROWS[i] - _seat.z) < absf(Shapes.ROWS[row] - _seat.z): row = i
				_standing = false
				_seat = Vector3(.86, Shapes.FLOOR + Shapes.SEAT + .64, Shapes.ROWS[row])
				if row == 3: _seat.x = .5   # 靠窗坐着别的同学
		KEY_O: life.hud.say("先下车再叫别的车", 3)
		KEY_V: life.hud.say("坐在车里只看得见车窗外", 2)
		_: return false
	return true

func help() -> Dictionary:
	var keys := {"鼠标": "看窗外", "回车": "打个盹", "E": "下车"}
	if by == "公交": keys.merge({"WASD": "在车里走", "C": "坐下"})
	return keys

## 靠着窗户眯一会儿，快到了再醒
func doze() -> void:
	var r: Dictionary = _routes[trip]
	if _nap or state != "走" or _halt or r.goal - at < 320:
		if not _nap and state == "走": life.hud.say("马上就到了，别睡了", 2)
		return
	_nap = true
	var mine := ride
	await life.world._fade(1.0, .7)
	if aboard and ride == mine and state == "走":
		var to: float = r.goal - 160
		if to > at:
			_clock((to - at) / TRAFFIC)
			at = to
			ride.speed = 8.0
			_pose(ride.half)
			ride.reset_physics_interpolation()
			_carry(0.0)
			life.player.reset_physics_interpolation()
			life.world.city.follow(life.player.global_position)
			life.hud.say("一睁眼，%s快到了" % ("学校" if trip == "去" else "家"), 3)
	_nap = false
	await life.world._fade(0.0, .8)

func _clock(hours: float) -> void:
	if life.day.running: life.day.advance_time(hours)

# ───────── 每一帧 ─────────
func _physics_process(dt: float) -> void:
	if life == null: return
	if not _pupil():
		if ride or not _signs.is_empty(): reset()
		life.day.pace = 1.0
		return
	if life.world.dream.state != Dream.AWAKE: return
	var shift: Vector3 = -life.world.origin()
	if flow.position!=shift: flow.position = shift  # 没变就别写，见 街上.gd
	if aboard and (life.player.locked or not life.world.in_city):
		_drop()   # 面板里直接回家、去医院了
		return
	var way := wanted()
	if not aboard:
		_notice(way)
		_pace(way)
		_dispatch(way, dt)
	if not ride: return
	_chauffeur()
	_drive(dt)
	if not ride: return
	var open := _parked() and not _nap
	_door = move_toward(_door, 1.0 if open else 0.0, dt * 1.3)
	if _leaf: _leaf.position = Vector3(Shapes.WIDE - .02 + .07 * minf(_door * 4, 1), Shapes.FLOOR, Shapes.DOOR.x + .97 * _door)
	_refresh_spot()
	if aboard: _carry(dt)

# 出家门、放学时提醒一句怎么走
func _notice(way: String) -> void:
	var here: bool = life.at_home()
	var h: float = life.day.hour
	if _home and not here and h >= 6.3 and h < 11.5 and life.world.in_city and Story.school_day(day_key()) and _told.get("去", -1) != day_key() and _done.get("去", -1) != day_key() and not at_school():
		_told["去"] = day_key()
		_best = INF
		life.classroom.guide()
		life.hud.say(words(), 7)
	_home = here
	if way == "回" and h >= 16.5 and _told.get("回", -1) != day_key() and life.classroom.period < 0 and not life.classroom.seated:
		_told["回"] = day_key()
		_best = INF
		lead()
		life.hud.say("放学了。%s" % ("通学公交停在学校外头，18:30 开末班" if mode(way) == "公交" else NAMES[driver(way)] + "开车来接你了，车停在学校外头路边"), 7)

# 往车站、学校、家赶的路上钟走慢些；掉头去玩就照平常走
func _pace(way: String) -> void:
	life.day.pace = 1.0
	if life.at_home() or at_school() or not life.world.in_city or not Story.school_day(day_key()): return
	var h: float = life.day.hour
	var goal := Vector3.INF
	if h >= 6.3 and h < 8.0:
		goal = _where(gate())
		if way == "去" and _to(goal) > NEAR: goal = door_side("去", "stop")
	elif h >= 16.5 and h < 18.5:
		goal = _where(life.world.birth_home.outside)
		if way == "回": goal = door_side("回", "stop")
	if not goal.is_finite(): return
	var d := _to(goal)
	if d > 2500: return
	_best = minf(_best, d)
	if d < _best + 90: life.day.pace = WALK_PACE

func _dispatch(way: String, dt: float) -> void:
	_gap = maxf(0, _gap - dt)
	if ride:
		var away := _to(ride.position)
		if state == "离":
			if at >= _routes[trip].total - ride.half - 1 or away > 320: _drop()
			return
		if _arrived:
			if away > 5: _go()
			return
		if state == "停":
			if by == "公交": _patience -= dt
			if _patience <= 0 or away > 120: _go()
			return
		if way != trip and away > 40:
			_go()
			return
		if state == "等" and by == "公交" and trip == "去":
			if away < 12: _patience = maxf(_patience, 12)
			_patience -= dt
			if _patience <= 0:
				_go()
				_gap = 12.0
		return
	if way == "": return
	if mode(way) == "开车" or way == "回": _spawn(way, true)
	elif _gap <= 0 and not life.at_home() and _to(door_side(way, "stop")) < 60: _spawn(way, false)

# 没带上你，开走了
func _go() -> void:
	state = "离"
	if _parent: _parent.hide()
	_refresh_spot()

func _drive(dt: float) -> void:
	var r: Dictionary = _routes[trip]
	if _parked():
		if aboard: _clock(dt * 1.5 / 3600)
		return
	_step(r, dt)

func _step(r: Dictionary, dt: float) -> void:
	var goal: float = {"来": r.stop, "走": r.goal, "离": r.total - ride.half}[state]
	if state == "走" and aboard and _door > .02: return   # 门关严了才走
	var i := clampi(r.acc.bsearch(at) - 1, 0, r.speeds.size() - 1)
	var top: float = maxf(r.speeds[i], 6.0) * (.8 if by == "公交" else 1.0) * (.75 if flow.rush() else 1.0)
	if r.speeds[i] <= 6.0: top = maxf(top, ride.speed * .98)
	# 前头要拐弯就先收油
	for ahead: float in [6.0, 14.0]:
		var a := _flat(_sample(r, at + ahead + 5) - _sample(r, at + ahead))
		var b := _flat(_sample(r, at + 1) - _sample(r, at - 4))
		if a.length() > .1 and b.length() > .1 and absf(a.angle_to(b)) > .45: top = minf(top, 5.5 if ahead < 10 else 8.0)
	var room := goal - at
	top = minf(top, sqrt(2 * 2.0 * maxf(room, 0)) + .25)
	var free := INF
	if _bold > 0: _bold -= dt
	else:
		var line: float = flow.stop_distance(ride.position, -ride.basis.z, ride.half)
		free = line
		top = minf(top, sqrt(2 * 3.0 * maxf(line, 0)))
		var me: Vector3 = Vector3(1e6, 0, 1e6) if aboard else life.world.where()
		var look: Vector2 = flow._look(ride, flow._around(ride.position), me)
		free = minf(free, look.x)
		top = minf(top, look.y)
		# 街车堵死了就从旁边蹭过去，不能把人困在路上
		_stuck = _stuck + dt if ride.speed < .3 and line > 3 and look.x < 3 and (aboard or _to(ride.position) > 8) else 0.0
		if _stuck > 7:
			_stuck = 0
			_bold = 2.5
	if _halt: top = 0
	ride.speed = move_toward(ride.speed, top, dt * (6.0 if top < ride.speed else 1.8))
	var go := minf(minf(ride.speed * dt, maxf(free, 0)), maxf(room, 0))
	at += go
	flow._roll(ride, go)
	_pose(ride.half)
	if aboard: _clock(maxf(go / TRAFFIC, dt * 1.5 / 3600 if ride.speed < .3 else 0.0))
	if room <= .25 and state != "离":
		ride.speed = 0
		if state == "走":
			_arrived = true
			_reached()
		state = "等"
		_patience = 75.0
	elif _halt and ride.speed <= .01:
		_halt = false
		state = "停"
		leave()

func _reached() -> void:
	life.hud.say("到%s了，按 E 下车" % ("学校" if trip == "去" else "家"), 5)

# 人跟着车走：坐着看窗外，公交里站起来能沿过道走
func _carry(dt: float) -> void:
	var player: Player = life.player
	if by == "公交":
		var f := player._key(KEY_W) + player._key(KEY_UP) - player._key(KEY_S) - player._key(KEY_DOWN)
		var s := player._key(KEY_D) + player._key(KEY_RIGHT) - player._key(KEY_A) - player._key(KEY_LEFT)
		if f != 0 or s != 0:
			if not _standing:
				_standing = true
				_seat = Vector3(.12, 0, _seat.z - .3)
			var turn: float = player._yaw - ride.global_rotation.y
			var step := Basis(Vector3.UP, turn) * Vector3(s, 0, -f).limit_length() * dt * 1.3
			_seat = Vector3(clampf(_seat.x + step.x, -.13, .13), 0, clampf(_seat.z + step.z, -2.15, 3.5))
		if _standing: _seat.y = Shapes.FLOOR + player._cam_y
	var yaw := ride.rotation.y
	var turned := 0.0 if dt == 0 or not ride.has_meta("yaw") else angle_difference(ride.get_meta("yaw"), yaw)
	ride.set_meta("yaw", yaw)
	player.third_person = false
	player.carried(ride.position - life.world.origin() + ride.basis * _seat, turned, dt)
	var tip := "下车" if _parked() else ("不下了，接着走" if _halt else "叫停，半路下车")
	if tip != _hint:
		_hint = tip
		player.hint.emit(tip)
