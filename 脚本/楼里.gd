extends Node3D
## 能走进去的居民楼和写字楼，以及住在里头、在里头上班的人。挂在市区下面，坐标就是市区坐标。
## 走近哪个单元门，哪个单元就打开；走近哪栋写字楼，大堂就打开。上到哪层，哪层的人家、公司才布置出来。
## 人是谁、住哪、在哪上班由 户籍.gd 定；几点做什么，在家按 家人作息.gd，在公司按 户籍.gd。
## 上班的人真的开门、下楼、出单元、沿街走到公司、等电梯、坐到自己的工位上；下班原路走回家。可以一路跟着。
const Folk := preload("res://脚本/户籍.gd")
const Npc := preload("res://脚本/NPC人生接入.gd")
const Place := preload("res://脚本/落户.gd")
const Home := preload("res://脚本/人生住宅.gd")
const Block := preload("res://脚本/住宅楼.gd")
const Tower := preload("res://脚本/写字楼.gd")
const Ward := preload("res://脚本/医院楼.gd")
const Family := preload("res://脚本/家人.gd")
const Plan := preload("res://脚本/家人作息.gd")
const Actor := preload("res://脚本/旅人.gd")
const Spot := preload("res://脚本/人生互动.gd")
const Grid := preload("res://脚本/走格.gd")
const G := Place.GROUND
const SEE := 62.0          ## 路上的人走到多近才现身
const LOSE := 95.0         ## 走到多远就不演了
const CROWD := 14          ## 路上、楼道里最多同时几个人
const AREA := 270.0        ## 街上的走格铺多大一片（半边）
const DOING := {"睡觉":"睡着了", "吃饭":"正在吃饭", "看电视":"正在看电视", "办公":"正在忙", "用餐":"正在吃午饭", "午睡":"趴着午睡", "开会":"正在开会", "接水":"接杯水", "打印":"等打印", "打电话":"正在打电话", "伸懒腰":"站起来活动活动", "刷手机":"在看手机"}

class Body extends Family.Person:
	var data: Dictionary    # 户籍.gd 里的这个人
	var frame: Node3D       # 站在谁的坐标里：屋里、楼里、写字楼、街上（就是 楼里.gd 自己）
	var zone := ""          # 家、司、路
	var goal := ""          # 正往哪儿去
	var slot := 0           # 电梯里站哪
	var ground := 0.0       # 踩着的地面多高
	var gait := 1.0
	var close := 0.0        # 你在跟前跟了几秒
	var born := 0.0         # 现身多久了
	var leaving := false    # 正在淡出
	var chat := -10000

# 家里的坐、躺、做饭这些动作照用 家人.gd 的
class Moves extends Family:
	func present(_p) -> bool: return true

class Host:
	var player: Player
	var home_scenes := {busy = "", _gesture = "", _gesture_who = -1}
	func years() -> float: return 30.0
	func at_home() -> bool: return true

var city: City
var world: Travel
var house := {}            # 打开着的单元：{b, col, site, block, boxes, floor, room, hh, moves}
var tower: Tower           # 打开着的写字楼
var ward: Ward             # 打开着的医院的楼
var _ward_boxes := []
var _ward_of := {}         # 楼的位置 -> 是哪家医院的什么楼，不是医院就是空的
var people: Array[Body] = []
var anchor := Vector3.INF  # 楼离原点太远时，原点挪到这儿，见 远行.gd
var leading: Body          # 你跟着谁走
var _tower_boxes := []
var _you := Vector3.INF    # 玩家，市区坐标
var _wait := 0.0
var _beat := 0.0
var _clock := -1.0
var _paths := {}
var _street                # 街上的走格
var _street_at := Vector2.INF
var _laying := -1
var _laid := {}
var _knocks: Array[StaticBody3D] = []
var _host := Host.new()
var _slowed := false
var _turn := 0
var _denied := {}
var _fresh_flat := false
var _fresh_floor := false
var burning := {}          # 着火的楼：谁报的（急事、值班）-> {what = 楼道 / 大堂, at, col}，见 街头急事.gd、消防站.gd

func setup(parent: City) -> void:
	city = parent
	name = "楼里"
	process_physics_priority = 20
	city.add_child(self)

func bind(travel: Travel) -> void:
	world = travel
	_host.player = travel.player

func _exit_tree() -> void:
	if _laying >= 0:
		WorkerThreadPool.wait_for_task_completion(_laying)
		_laying = -1

func _day() -> DayNight: return world.day_night

func now() -> float: return _day().date + _day().hour / 24.0

# ───────── 着火 ─────────
## 居民楼 b 第 col 个单元的楼道里着火时，火、门口在哪。都是市区坐标，+Z 朝楼外
func stairwell(b: Dictionary, col: int) -> Dictionary:
	var block := Block.new()
	block.measure(_plan_of(b, col), [b.size.x / 2, b.size.z / 2, b.size.y], b.data)
	var site: Transform3D = _site_of(b, block)
	var d := block.entrance()
	var x := (d.x + d.y) / 2
	var z := block.deep + Block.T
	var r := {fire = site * Transform3D(Basis.IDENTITY, Vector3(d.x + .42, 0, block.deep - 1.9)), top = site * Vector3(x, 2.0, z + .25), door = site * Vector3(x, 0, z + 2.6),
		stands = [site * Vector3(x - .3, 0, z + 1.1), site * Vector3(x + .3, 0, z + 2.1)]}
	block.gate.free()
	block.free()
	return r

## 写字楼 t 的大堂里着火：烧的是等人那块地方的沙发
func foyer(t: Dictionary) -> Dictionary:
	var hz: float = t.low.size.z / 2
	var bays := Folk.lobby(t.low.size)
	var w: float = bays[1] * bays[2] / 2
	var dz := -hz + (5.2 if hz > 12 else 4.6)      # 和 写字楼.gd 的 _lobby() 一致
	var f: Transform3D = t.form * Transform3D(Basis.IDENTITY, Vector3(0, G, 0))
	return {fire = f * Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-w + .75, 0, dz - 1.2)), top = f * Vector3(0, 2.3, -hz - .3), door = f * Vector3(0, 0, -hz - 1.8),
		stands = [f * Vector3(.2, 0, -hz + 2.0), f * Vector3(.7, 0, -hz + 3.6)]}

## 记下哪栋楼着火，门敞开，底下的人都出去；空的是没有火了
func ignite(who: String, where: Dictionary) -> void:
	if where.is_empty(): burning.erase(who)
	else: burning[who] = where
	_wait = 0.0

func _alight(what: String, at: Vector2, col := -1) -> bool:
	return burning.values().any(func(q: Dictionary) -> bool: return q.what == what and q.at == at and q.col == col)

func _tend_fire() -> void:
	var hall := tower != null and _alight("大堂", tower.info.at)
	if tower: tower.alight = hall
	var stairs := not house.is_empty() and _alight("楼道", house.b.at, house.col)
	if stairs:
		var gate := house.block.get_node_or_null("单元门") as Door
		if gate and not gate.is_open: gate.toggle()
	if not hall and not stairs: return
	for p in people.duplicate(): if p.actor.position.y < 2.0 and (hall and p.frame == tower or stairs and p.frame == house.site): _drop(p)

func _plan_of(b: Dictionary, col: int) -> Dictionary:
	return {home = {x = b.at.x, z = b.at.y, kind = b.kind, front = -1, col = col, bays = 3, floor = 0}, d = {"板楼":6.5, "高层":7.0}[b.kind]}

func _site_of(b: Dictionary, block: Node3D) -> Transform3D:
	return b.form * Transform3D(Basis(Vector3.UP, PI), Vector3(block.xc, 0, block.deep / 2)) * Transform3D(Basis.IDENTITY, Vector3(0, G, 0))

# ───────── 开门、关门 ─────────
## 玩家走到哪儿了，市区坐标。脚本/市区.gd 每个物理帧告诉它
func follow(p: Vector3) -> void:
	_you = p
	if world == null: return
	_furnish_near()
	if ward: ward.follow()
	_wait -= get_physics_process_delta_time()
	if _wait > 0: return
	_wait = .3
	if world.dream.state != Dream.AWAKE: return
	_lay_street()
	if city.in_shop(_you): return     # 人在底下的店里，楼先别换
	if ward and ward.inside(city.to_global(_you)): return
	if not _choose_ward() and not _choose_house(): _choose_tower()

func clear() -> void:
	_close_house()
	_close_tower()
	_close_ward()
	for p in people.duplicate(): _drop(p)
	_paths.clear()
	_denied.clear()

func _in_house(p: Vector3) -> bool:
	if house.is_empty(): return false
	var q: Vector3 = house.site.transform.affine_inverse() * p
	var block: Node3D = house.block
	return q.x > -1.6 * block.cw and q.x < 1.6 * block.cw and q.z > -.3 and q.z < block.deep + .3 and q.y > -.6 and q.y < block.tall + .5

func _in_tower(p: Vector3) -> bool:
	return tower != null and tower.inside(city.to_global(p))

## 人在这些楼里，影子不用画远
func indoors(p: Vector3) -> bool:
	return _in_house(p) or _in_tower(p) or ward != null and ward.inside(city.to_global(p))

func _gate(b: Dictionary, col: int) -> Vector3:
	var q := Folk.doorstep(b, col)
	return Vector3(q.x, 0, q.y)

func _choose_house() -> bool:
	if _in_house(_you): return false
	var best := {}
	var near := INF
	var on_foot := world.player.riding == null or absf(world.player.riding.speed) < 7
	if _you.y < 25 and on_foot:
		for b in Folk.around(city, Folk.flat(_you), 62.0, "homes"):
			if _denied.has(b.at): continue
			for col in b.units:
				var d := _you.distance_to(_gate(b, col))
				if leading and leading.goal == "家" and not leading.data.home.is_empty() and leading.data.home.b.at == b.at and leading.data.home.col == col and d < 48: d = 0.0
				if _alight("楼道", b.at, col): d = maxf(0, d - 14)     # 着火的先开，远处就看得见
				if d < near:
					near = d
					best = {b = b, col = col}
	var old := INF
	if not house.is_empty():
		old = _you.distance_to(_gate(house.b, house.col))
		if best and best.b.at == house.b.at and best.col == house.col: return false
	if best and near < 34 and near + 5 < old:
		_close_house()
		_open_house(best.b, best.col)
		return true
	if old < INF and old > 85: _close_house()
	return false

func _choose_tower() -> void:
	if _in_tower(_you): return
	var best := {}
	var near := INF
	if _you.y < 40 and (world.player.riding == null or absf(world.player.riding.speed) < 7):
		for t in Folk.around(city, Folk.flat(_you), 80.0, "towers"):
			if _denied.has(t.at): continue
			var q := Folk.lobby_step(t)
			var d := _you.distance_to(Vector3(q.x, 0, q.y))
			if leading and leading.goal == "司" and leading.data.tower.at == t.at and d < 60: d = 0.0
			if _alight("大堂", t.at): d = maxf(0, d - 14)
			if d < near:
				near = d
				best = t
	var old := INF
	if tower:
		var q := Folk.lobby_step(tower.info)
		old = _you.distance_to(Vector3(q.x, 0, q.y))
		if best and best.at == tower.info.at: return
	if best and near < 48 and near + 8 < old:
		_close_tower()
		_open_tower(best)
	elif old < INF and old > 110: _close_tower()

# ───────── 医院 ─────────
const WINGS := [[-62.0, 40.0, "急诊"], [62.0, 40.0, "医技"], [-62.0, 72.0, "发热"], [62.0, 72.0, "体检"]]
## 这栋楼是哪家医院的什么楼：按规划里离大门的位置认（工具/城区规划.gd 的 _hospital）
func ward_info(t: Dictionary) -> Dictionary:
	if _ward_of.has(t.at): return _ward_of[t.at]
	var r := {}
	for p: Dictionary in city.places:
		if p.k != "医院" or not p.has("gyaw") or p.n == "附属医院" or Vector2(p.gx, p.gz).distance_to(t.at) > 130 or not Geometry2D.is_point_in_polygon(t.at, p.poly): continue
		var out := Vector2(sin(p.gyaw), cos(p.gyaw))
		var off: Vector2 = t.at - Vector2(p.gx, p.gz)
		var x := off.dot(Vector2(out.y, -out.x))
		var back := -off.dot(out)
		var kind := ""
		if absf(x) < 3: kind = "门诊" if back < 42 else "住院"
		for q in WINGS: if absf(x - q[0]) < 3 and absf(back - q[1]) < 3: kind = q[2]
		if kind == "": continue
		r = t.duplicate()
		r.merge({kind = kind, hospital = p.n, seed = absi(hash(Vector2i(t.at.round()))) % 100000, tone = city.estates.RED if kind == "急诊" else city.estates.TEAL})
	_ward_of[t.at] = r
	return r

func _ward_step(t: Dictionary) -> Vector3: return t.form * Vector3(0, 0, -t.size.z / 2 - 1.8)

func _choose_ward() -> bool:
	var best := {}
	var near := INF
	if _you.y < 60 and (world.player.riding == null or absf(world.player.riding.speed) < 7):
		for t in Folk.around(city, Folk.flat(_you), 80.0, "wards"):
			var q := ward_info(t)
			if q.is_empty() or _denied.has(t.at): continue
			var d := _you.distance_to(_ward_step(t))
			if d < near:
				near = d
				best = q
	var old := INF
	if ward:
		old = _you.distance_to(_ward_step(ward.info))
		if best and best.at == ward.info.at: return false
	if best and near < 40 and near + 6 < old:
		_close_ward()
		return _open_ward(best)
	if old < INF and old > 100: _close_ward()
	return false

func _open_ward(t: Dictionary) -> bool:
	var front: Transform3D = t.form * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -t.size.z / 2))
	var facade_half := 9.0 if t.kind == "门诊" else 2.6
	if not city._details.take(city, t, front, Vector2(4.5, 5.0), {ward = true, facade_half = facade_half}): return false
	_ward_boxes = city.lift_box(t.at)
	if _ward_boxes.is_empty():
		city._details.give(city, t.at)
		_denied[t.at] = true
		return false
	ward = Ward.new()
	ward.setup(t, city, world)
	city.add_child(ward)
	_far_origin(t.at)
	return true

func _close_ward() -> void:
	if ward == null: return
	ward.close()
	city.drop_box(_ward_boxes)
	city._details.give(city, ward.info.at)
	city.remove_child(ward)
	ward.queue_free()
	ward = null

func _far_origin(p: Vector2) -> void:
	if Vector2(world._base.x, world._base.z).distance_to(p) > world.TO_HOUSE: anchor = Vector3(p.x, 0, p.y)

func _open_house(b: Dictionary, col: int) -> bool:
	var plan := _plan_of(b, col)
	var block := Block.new()
	block.every = true
	block.measure(plan, [b.size.x / 2, b.size.z / 2, b.size.y], b.data)
	var ground: Transform3D = b.form * Transform3D(Basis(Vector3.UP, PI), Vector3(block.xc, 0, block.deep / 2))
	var front := ground.translated_local(Vector3(0, 0, block.deep + .2))
	if not city._details.take(city, b, front, Vector2(2.5, 5.0), {col = col, mine = [col - 1, col, col + 1]}):
		block.gate.free()
		block.free()
		return false
	var boxes := city.lift_box(b.at)
	if boxes.is_empty():      # 出生的家占着这栋楼
		city._details.give(city, b.at)
		_denied[b.at] = true
		block.gate.free()
		block.free()
		return false
	var site := Node3D.new()
	site.name = "单元"
	site.transform = ground.translated_local(Vector3(0, G, 0))
	block.build({half = Vector2(b.size.x / 2, b.size.z / 2), color = b.color, data = b.data}, 0.0)
	site.add_child(block)
	city.add_child(site)
	house = {b = b, col = col, site = site, block = block, boxes = boxes, floor = 0, room = null, hh = {}, moves = null, plan = plan, seen = {}}
	_far_origin(b.at)
	for side in 2: _knocks.append(Spot.make(site, Vector3.DOWN * 9, Vector3(.9, 1.9, .9), "敲门", _knock.bind(side)))
	_place_knocks(1)
	return true

func _close_house() -> void:
	if house.is_empty(): return
	_empty_flat()
	for p in people.duplicate(): if p.frame == house.site: _drop(p)
	city.drop_box(house.boxes)
	city._details.give(city, house.b.at)
	_knocks.clear()
	city.remove_child(house.site)
	house.site.queue_free()
	house = {}

func _open_tower(t: Dictionary) -> bool:
	var front: Transform3D = t.form * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -t.low.size.z / 2))
	city._details.interiors.leave(t.at)
	if not city._details.take(city, t, front, Vector2(4.5, 5.0), {lobby = true}): return false
	_tower_boxes = city.lift_box(t.at)
	if _tower_boxes.is_empty():
		city._details.give(city, t.at)
		_denied[t.at] = true
		return false
	tower = Tower.new()
	tower.setup(t, city)
	tower.drink = _drink
	city.add_child(tower)
	_far_origin(t.at)
	Folk.roster(city, t)
	return true

func _close_tower() -> void:
	if tower == null: return
	tower.close_jobs()
	for p in people.duplicate(): if p.frame == tower: _drop(p)
	city._details.interiors.leave(tower.info.at)
	city.drop_box(_tower_boxes)
	city._details.give(city, tower.info.at)
	city.remove_child(tower)
	tower.queue_free()
	tower = null

## 读档、瞬移落在楼里：把那栋楼打开，人还站在原来那层。p 是市区坐标；不在能走的地方就返回 false
func arrive(p: Vector3) -> bool:
	if world == null: return false
	clear()
	_you = p
	city._details.update(city, p)
	var q2 := Folk.flat(p)
	for b in Folk.around(city, q2, 60.0, "homes"):
		var q: Vector3 = b.form.affine_inverse() * p
		if absf(q.x) > b.size.x / 2 or absf(q.z) > b.size.z / 2 or b.units.is_empty(): continue
		var cw: float = b.size.x / maxi(1, floori(b.size.x / Place.BAY + .001))
		var col: int = b.units[0]
		for c in b.units: if absf((c + .5) * cw - b.size.x / 2 - q.x) < absf((col + .5) * cw - b.size.x / 2 - q.x): col = c
		if not _open_house(b, col): return false
		var at: Vector3 = house.site.transform.affine_inverse() * p
		if absf(at.x) > 1.6 * house.block.cw:
			_close_house()
			return false
		var n := clampi(roundi(at.y / house.block.fh) + 1, 1, b.storeys)
		_fill_flat(n)
		_settle_lift(house.block.lift, house.site, at)
		return true
	for t in Folk.around(city, q2, 60.0, "wards"):
		var q: Vector3 = t.form.affine_inverse() * p
		if absf(q.x) > t.size.x / 2 or absf(q.z) > t.size.z / 2 or q.y > t.size.y: continue
		var w := ward_info(t)
		if w.is_empty() or not _open_ward(w): return false
		ward.arrive()
		return true
	for t in Folk.around(city, q2, 60.0, "towers"):
		var q: Vector3 = t.form.affine_inverse() * p
		if absf(q.x) > t.low.size.x / 2 or absf(q.z) > t.low.size.z / 2: continue
		var bays := Folk.lobby(t.low.size)
		if q.y < t.low.size.y - 1 and absf(q.x) > maxf(bays[1] * bays[2] / 2, Tower.CX): continue
		if not _open_tower(t): return false
		if not _in_tower(p):
			_close_tower()
			return false
		tower.furnish(tower.storey_at(city.to_global(p)))
		_fresh_floor = true
		_settle_lift(tower.lift, tower, tower.transform.affine_inverse() * p)
		return true
	return false

# 人在电梯井里：轿厢送到最近的一层，人跟着站上去
func _settle_lift(lift: Lift, frame: Node3D, at: Vector3) -> void:
	if lift == null or absf(at.x - lift.position.x) > 1.0 or absf(at.z - lift.position.z) > .95: return
	var best := 0
	for i in lift.stops.size(): if absf(lift.stops[i] - at.y) < absf(lift.stops[best] - at.y): best = i
	lift.restore(Vector3(0, best, -1))
	at.y = lift.stops[best] + .05
	world.player.global_position = frame.global_transform * at
	lift._hold = lift.hold_seconds

# ───────── 上到哪层，布置哪层 ─────────
func _furnish_near() -> void:
	if not house.is_empty() and _in_house(_you):
		var q: Vector3 = house.site.transform.affine_inverse() * _you
		var block: Node3D = house.block
		var n := 0
		if block.lift and block.lift.moving and block.lift.inside(): n = block.lift.want + 1
		elif absf(q.y - roundf(q.y / block.fh) * block.fh) < .9: n = roundi(q.y / block.fh) + 1
		if n >= 1 and n <= block.storeys and n != house.floor:
			_fill_flat(n)
			return
	if tower and _in_tower(_you):
		var n := tower.storey_at(city.to_global(_you))
		if tower.lift.moving and tower.lift.inside(): n = tower.lift.want - 1
		if n >= 0 and n != tower.storey:
			for p in people.duplicate(): if p.frame == tower and p.at.y > 5 and (p.steps.is_empty() or p.steps[0][0] != "梯"): _drop(p)
			tower.furnish(n)
			_fresh_floor = true
			_beat = 0.0

func _empty_flat() -> void:
	if house.is_empty() or house.room == null: return
	for p in people.duplicate(): if p.frame == house.room: _drop(p)
	var node: Node3D = house.block.shut[house.floor]
	node.show()
	node.get_node("碰撞").collision_layer = 1
	house.moves.nurse.free()
	house.moves.free()
	city.remove_child(house.room)
	house.room.queue_free()
	house.room = null
	house.floor = 0

func _fill_flat(n: int) -> void:
	_empty_flat()
	var b: Dictionary = house.b
	var hh := Folk.household(city, b, house.col, n)
	hh.st.home = {x = b.at.x, z = b.at.y, kind = b.kind, front = -1, col = house.col, bays = 3, floor = n}
	var room := Home.new()
	house.block.holes_back = []
	house.block.holes_front = []
	room.build(Home.describe(hh.st, city), city, house.block)
	house.block.reface()
	room.name = "住家"
	room.clock_day = _day()
	room.restore_controls(hh.st)
	city.add_child(room)
	room.grow(20)
	var node: Node3D = house.block.shut[n]
	node.hide()
	node.get_node("碰撞").collision_layer = 0
	var moves := Moves.new()
	moves.life = _host
	moves.home = room
	moves.block = house.block
	house.floor = n
	house.room = room
	house.hh = hh
	house.moves = moves
	_fresh_flat = true
	_beat = 0.0
	_place_knocks(n)

# 两边邻居的门，跟着你走到哪层
func _place_knocks(n: int) -> void:
	var block: Node3D = house.block
	var X: float = block.h - .1
	var y: float = (n - 1) * block.fh
	_knocks[0].position = Vector3(-X - .2, y, house.plan.d + .84)
	_knocks[1].position = Vector3(X + .2, y, house.plan.d + .84) if not block.high() else Vector3(3 * block.h + .1, y, house.plan.d + .12 + block.LOBBY / 2)

func _knock(side: int) -> void:
	var n := roundi((house.site.transform.affine_inverse() * _you).y / house.block.fh) + 1
	var luck := Folk.dice({seed = hash([house.b.at, house.col, n, side])}, _day().date * 24 + int(_day().hour), "敲门")
	var night: bool = _day().hour >= 22.5 or _day().hour < 6.5
	if house.block.has_node("单元门/声音"): house.block.get_node("单元门/声音").play()
	var away: bool = _day().hour > 8.5 and _day().hour < 17.5 and not Folk.weekend(_day().date)
	if luck < (.7 if away else .3): _say("敲了几下，屋里没人")
	elif night: _say("门里头：大半夜的，敲什么敲！")
	else: _say(["门里头：谁啊？查水表的上礼拜来过了", "门里头：找对门的吧？你敲错了", "门里头：等会儿，炒着菜呢！……你找谁？", "门里头传来电视声，有人喊：物业费交过啦"][int(luck * 97) % 4])

func _say(words: String) -> void: world.notice.emit(words)

func _drink(what: String) -> void:
	if world.player.life.data.enabled:
		world.player.life.change(2, 30 if what == "水" else 15)
		if what == "咖啡": world.player.life.change(3, 8)
	_say("接了杯温水，咕咚咕咚喝完了" if what == "水" else "咖啡机嗡嗡响了一阵，出了一小杯，挺苦，提神")

# ───────── 街上怎么走 ─────────
# 以打开的楼为中心铺一片走格，在后台线程里铺
func _lay_street() -> void:
	if _laying >= 0:
		if not WorkerThreadPool.is_task_completed(_laying): return
		WorkerThreadPool.wait_for_task_completion(_laying)
		_laying = -1
		_street = _laid.grid
		_paths.clear()
	var want := Vector2.INF
	if tower: want = tower.info.at
	elif not house.is_empty(): want = house.b.at
	if want == Vector2.INF or _street and _street_at.distance_to(want) < 60: return
	_street_at = want
	var area := Rect2(want - Vector2.ONE * AREA, Vector2.ONE * AREA * 2)
	var boxes := PackedFloat32Array()
	var lo := Vector2i((area.position / city.chunk).floor())
	var hi := Vector2i((area.end / city.chunk).floor())
	for x in range(lo.x, hi.x + 1):
		for z in range(lo.y, hi.y + 1):
			var b: PackedFloat32Array = city.boxes.get(Vector2i(x, z), PackedFloat32Array())
			for i in range(0, b.size(), 7):
				if b[i + 2] > 0 and b[i + 5] < 2 and area.grow(30).has_point(Vector2(b[i], b[i + 1])): boxes.append_array(b.slice(i, i + 7))
	for q in [house.get("b", {}), tower.info.merged({size = tower.info.low.size}) if tower else {}]:   # 打开着的楼碰撞收走了，照样绕着走
		if q.is_empty(): continue
		boxes.append_array([q.at.x, q.at.y, q.size.x / 2, q.size.z / 2, (q.form as Transform3D).basis.get_euler().y, 0.0, 10.0])
	if city.station: boxes.append_array(city.station.footprint())
	for u in city.units: if u.has_method("footprint"): boxes.append_array(u.footprint())
	var roads := []
	var net = world.get_node("街上").net
	var off := Folk.flat(world._city_at)
	var c := Vector2i(((want + off) / net.TILE).floor())
	for x in range(c.x - 1, c.x + 2):
		for z in range(c.y - 1, c.y + 2):
			for i in net.tiles.get(Vector2i(x, z), []): roads.append([net.points[net.edges[2 * i]] - off, net.points[net.edges[2 * i + 1]] - off, net.widths[i] / 2])
	_laid = {grid = null}
	var into := _laid
	_laying = WorkerThreadPool.add_task(func(): into.grid = Grid.street(area, boxes, roads), false, "街上的走格")

## 从家门口走到公司门口，市区坐标；走不通是空的
func _way(w: Dictionary) -> PackedVector2Array:
	if _street == null: return PackedVector2Array()
	var from := Folk.doorstep(w.home.b, w.home.col)
	var to := Folk.lobby_step(w.tower)
	var key := [from, to]
	if not _paths.has(key):
		var r := PackedVector2Array()
		if _street_at.distance_to(from) < AREA and _street_at.distance_to(to) < AREA:
			r = _street.route(from, to)
			if r.size():
				r.insert(0, from)
				r[-1] = to
		_paths[key] = r
	return _paths[key]

## 沿街绕开楼和围墙，从 a 走到 b，市区坐标，不含起点；没铺到、走不通是空的
func footpath(a: Vector2, b: Vector2) -> PackedVector2Array:
	if _street == null or _street_at.distance_to(a) > AREA or _street_at.distance_to(b) > AREA: return PackedVector2Array()
	var r: PackedVector2Array = _street.route(a, b)
	if r.size(): r[-1] = b
	return r

## 出门去远处：沿街走一截，拐过去就看不见了
func _stroll(from: Vector2, seed_value: int) -> PackedVector2Array:
	var key := [from, seed_value % 5]
	if not _paths.has(key):
		var r := PackedVector2Array([from])
		if _street:
			for i in 8:
				var to: Vector2 = _street.near(from + Vector2.from_angle((seed_value % 5) * 1.3 + i * .8) * 55.0)
				var q: PackedVector2Array = _street.route(from, to)
				if q.is_empty() or _length(q) > 130 or q[-1].distance_to(from) < 30: continue
				r.append_array(q)
				break
		_paths[key] = r
	return _paths[key]

static func _length(p: PackedVector2Array) -> float:
	var l := 0.0
	for i in range(1, p.size()): l += p[i].distance_to(p[i - 1])
	return l

# ───────── 谁该在场 ─────────
func _has(id: String) -> bool: return people.any(func(p): return p.data.id == id)

func _shift(w: Dictionary) -> Array:
	var date := _day().date
	if w.get("on", -1) != date:
		w.on = date
		w.sh = Folk.shift(w, date)
	return w.sh

func _plans(hh: Dictionary) -> Array:
	var date := _day().date
	if hh.get("on", -1) != date:
		hh.on = date
		hh.st.born = date - 7305
		hh.st.hours = {}
		for p in hh.people: if p.has("tower"):
			var sh := _shift(p)
			hh.st.hours[p.who] = Vector2(sh[0], sh[3]) if sh.size() else Vector2.ZERO
		hh.plans = [null, null]
		for p in hh.people: hh.plans[p.who] = Plan.plan(hh.st, p.who, date)
	return hh.plans

## 这个人这会儿该在哪：[家/司/外, 做什么]
func _wanted(d: Dictionary, hour: float) -> Array:
	if d.has("tower"):
		var sh := _shift(d)
		if sh.size() and hour >= sh[0] and hour < sh[2]: return ["司", Folk.office_act(d, hour, _day().date)]
		if d.home.is_empty(): return ["外", "下班"]
	var hh := Folk.household(city, d.home.b, d.home.col, d.home.storey)
	var act := Plan.act_at(_plans(hh)[d.who], hour)
	if act in Plan.OUT: return ["外", act] if not d.has("tower") else ["家", "收拾东西"]
	return ["家", act]

func _spawn(d: Dictionary, frame: Node3D, at: Vector3, zone: String) -> Body:
	var p := Body.new()
	p.data = d
	p.who = d.get("who", 1 if d.woman else 0)
	var a := Actor.new()
	a.gear = false
	a.coat = d.coat
	a.pants = d.pants
	a.hair = d.hair
	a.skin_tone = d.skin
	a.long_hair = d.woman
	var guard: bool = d.get("job","") == "保安"
	a.grown("保安队长" if guard else ["公务员","会计","大学老师","律师"][d.seed%4] if d.woman else ["公务员","事业单位职员","程序员","大学老师"][d.seed%4],d.woman,d.seed,d.age,not guard)
	a.look.merge({"hair":d.hair,"skin":d.skin},true)
	frame.add_child(a)
	a.scale = Vector3.ONE * d.tall
	p.actor = a
	p.spot = Spot.make(a, Vector3.ZERO, Vector3(.6, 1.8, .6), "", _talk.bind(p))
	p.frame = frame
	p.spot.collision_layer = (2 | DriveVehicle.CROWD_MASK) if frame == self else 2
	p.zone = zone
	p.at = at
	p.gait = .94 + (d.seed % 13) * .01
	a.position = at
	people.append(p)
	return p

func _drop(p: Body) -> void:
	people.erase(p)
	if leading == p: leading = null
	if p.opened: _let_go(p)
	if is_instance_valid(p.actor):
		if p.actor.get_parent(): p.actor.get_parent().remove_child(p.actor)
		p.actor.queue_free()

func _moving() -> int:
	return people.reduce(func(n, p): return n + int(not p.steps.is_empty()), 0)

func _muster() -> void:
	var hour := _day().hour
	var made := people.size()
	if tower and tower.storey >= 0:
		for w in Folk.roster(city, tower.info).staff[tower.storey]:
			if _has(w.id): continue
			var sh := _shift(w)
			if sh.is_empty() or hour < sh[1] or hour >= sh[2]: continue
			if _fresh_floor:
				if people.size() - made >= 2:      # 一帧上两个人，免得卡一下
					_beat = 0.0
					return
				_seat(_spawn(w, tower, Vector3.ZERO, "司"))
			elif _moving() < CROWD:      # 你在这层等着，他从电梯里出来
				var p := _spawn(w, tower, _hall(tower.lift, 0), "路")
				p.goal = "司"
				p.steps = _up_to_desk(w)
	_fresh_floor = false
	if tower and tower.storey == -1 or tower and _you.y < 6 and _in_tower(_you): _doorman()
	if not house.is_empty() and house.room:
		for d in house.hh.people:
			if _has(d.id): continue
			var want := _wanted(d, hour)
			if want[0] != "家": continue
			if d.has("tower") and _shift(d).size() and hour >= _shift(d)[2] and hour < _shift(d)[3]: continue   # 还在回来的路上
			if _fresh_flat: _settle(_spawn(d, house.room, Vector3.ZERO, "家"), want[1])
			else: _come_home(_spawn(d, house.site, house.block.gate.position + Vector3(6, -.1, 0), "路"))
	_fresh_flat = false
	_commuters(hour)
	_neighbours(hour)

# 大堂的保安，早七点到晚十点
func _doorman() -> void:
	var id := "写_%d_%d_保安" % [roundi(tower.info.at.x), roundi(tower.info.at.y)]
	var on := _day().hour >= 7 and _day().hour < 22 and not _alight("大堂", tower.info.at)
	if _has(id):
		if not on: for p in people.duplicate(): if p.data.id == id: _drop(p)
		return
	if not on: return
	var d := Folk._person(hash([tower.info.seed, "保安"]), false)
	d.merge({id = id, job = "保安", coat = Color("2c3850"), pants = Color("20252f"), home = {}, desk = -1, firm = tower.title, tower = tower.info, storey = -1, late = 0.0}, true)
	var p := _spawn(d, tower, tower.spots["保安"].at, "岗")
	p.place = "保安"
	p.act = "看门"
	p.ease = 1.0

# 上下班路上的：钟点到了，该走到你附近的就现身
func _commuters(hour: float) -> void:
	if tower == null or _alight("大堂", tower.info.at) or _street == null or _you.y > 9 and not _in_tower(_you): return
	var staff: Array = Folk.roster(city, tower.info).staff
	var room := CROWD - _moving()
	for team in staff:
		for w in team:
			if room <= 0: return
			var sh := _shift(w)
			if sh.is_empty(): continue
			var coming: bool = hour > sh[0] and hour < sh[1]
			var going: bool = hour > sh[2] and hour < sh[3]
			if not coming and not going or _has(w.id): continue
			var way := _way(w) if w.home else _stroll(Folk.lobby_step(tower.info), w.seed)
			if way.size() < 2: continue
			if w.home.is_empty() == coming: way = _back(way)   # 有家的路从家画到公司，住得远的从公司往外画
			var f: float = (hour - sh[0]) / (sh[1] - sh[0]) if coming else (hour - sh[2]) / (sh[3] - sh[2])
			if going and f < .12 and _in_tower(_you) and _you.y < 6 and room > CROWD - 6:   # 你在大堂里：从楼上坐电梯下来
				var p := _spawn(w, tower, Vector3(tower.lift.position.x, tower.level(w.storey), tower.lift.position.z - 2.0), "路")
				p.goal = "家"
				p.steps = _out_of_tower(w)
				room -= 1
				continue
			var hit := _along(way, clampf((f - .08) / .84, 0, 1) * _length(way))
			if Vector2(_you.x, _you.z).distance_to(hit[0]) > SEE or _you.y > 9: continue
			var p := _spawn(w, self, Vector3(hit[0].x, .1, hit[0].y), "路")
			p.goal = "司" if coming else "家"
			p.fade = 1.0
			for i in range(hit[1], way.size()): p.steps.append(["走", Vector3(way[i].x, .1, way[i].y)])
			p.steps.append(["进司"] if coming else (["进家"] if w.home else ["没影"]))
			room -= 1

static func _back(p: PackedVector2Array) -> PackedVector2Array:
	var r := p.duplicate()
	r.reverse()
	return r

static func _along(p: PackedVector2Array, s: float) -> Array:
	for i in range(1, p.size()):
		var l := p[i].distance_to(p[i - 1])
		if s <= l: return [p[i - 1].move_toward(p[i], s), i]
		s -= l
	return [p[-1], p.size() - 1]

# 打开的单元里别的楼层：到点出门、到点回来。一次看一户
func _neighbours(hour: float) -> void:
	if house.is_empty() or _moving() >= CROWD or _alight("楼道", house.b.at, house.col): return
	var block: Node3D = house.block
	if _you.distance_to(_gate(house.b, house.col)) > 45 and not _in_house(_you): return
	for again in 3:
		_turn = _turn % int(block.storeys) + 1
		if _turn == house.floor: continue
		var hh := Folk.household(city, house.b, house.col, _turn)
		_plans(hh)
		for d in hh.people:
			if _has(d.id): continue
			var here: String = _wanted(d, hour)[0]
			var was: String = _wanted(d, maxf(0, hour - .1))[0]
			var soon: String = _wanted(d, minf(23.99, hour + .1))[0]
			if was == "家" and here != "家":
				var p := _spawn(d, house.site, _landing(_turn), "路")
				p.goal = here
				p.steps = _downstairs(_turn) + [["上街"]]
			elif here == "外" and soon == "家": _come_home(_spawn(d, self, Vector3.ZERO, "路"))

# 从街上走回来
func _come_home(p: Body) -> void:
	p.goal = "家"
	if p.frame != self:
		_reframe(p, self)
		p.steps = [["进家"]]
		return
	var way := _back(_stroll(Folk.doorstep(house.b, house.col), p.data.seed))
	p.at = Vector3(way[0].x, .1, way[0].y)
	p.fade = 1.0
	for i in range(1, way.size()): p.steps.append(["走", Vector3(way[i].x, .1, way[i].y)])
	p.steps.append(["进家"])

# ───────── 路线 ─────────
func _landing(storey: int) -> Vector3: return Vector3(0, (storey - 1) * house.block.fh, house.plan.d + .85)

# 从自家门口下到单元门外，单元的坐标
func _downstairs(storey: int) -> Array:
	var r := []
	var block: Node3D = house.block
	var d: float = house.plan.d
	var X: float = block.h - .1
	var door: Vector2 = block.entrance()
	var dx: float = (door.x + door.y) / 2
	var zs: float = block.deep - block.RUN - block.MID
	var pass_x: float = -X + block.PASS / 2
	var y0: float = (storey - 1) * block.fh
	if block.high():
		var z: float = d + 1.1
		r.append(["走", Vector3(block.h * .6, y0, z)])
		if storey > 1: r.append(["梯", storey - 1, 0])
		r.append_array([["走", Vector3(block.h * .6, 0, z)], ["走", Vector3(pass_x, 0, z + .4)]])
	else:
		var a0: float = -X + block.PASS + .05
		var mid: float = (a0 + X) / 2
		var xa: float = (a0 + mid) / 2
		var xb: float = (mid + X) / 2
		for n in range(storey - 1, 0, -1):
			var y: float = n * block.fh
			var half: float = y - block.fh / 2
			for q in [Vector3(xb, y, zs - .4), Vector3(xb, y, zs), Vector3(xb, half, zs + block.RUN), Vector3(xb, half, block.deep - .55), Vector3(xa, half, block.deep - .55), Vector3(xa, half, zs + block.RUN), Vector3(xa, y - block.fh, zs), Vector3(xa, y - block.fh, zs - .4)]: r.append(["走", q])
		r.append(["走", Vector3(pass_x, 0, zs - .4)])
	r.append_array([["走", Vector3(dx, 0, block.deep - 1.4)], ["门", "单元门", true], ["走", Vector3(dx, 0, block.deep + 1.0)], ["门", "单元门", false], ["走", Vector3(dx, -G + .02, block.gate.position.z)]])
	return r

func _upstairs(storey: int) -> Array:
	var r := []
	var way := _downstairs(storey)
	way.reverse()
	for q in way:
		if q[0] == "梯": r.append(["梯", q[2], q[1]])
		elif q[0] == "门": r.append(["门", q[1], not q[2]])
		else: r.append(q)
	r.append(["走", _landing(storey)])
	return r

func _hall(lift: Lift, stop: int) -> Vector3: return Vector3(lift.position.x, lift.stops[stop], lift.position.z - 2.0)

func _desk_of(w: Dictionary) -> String: return "位%d" % w.desk

func _up_to_desk(w: Dictionary) -> Array:
	var r := [["梯", 0, tower.stop_of(w.storey)]]
	r.append(["上工"])
	return r

func _walk_floor(p: Body, to: Vector3) -> void:
	for q in tower.grid.route(Folk.flat(p.at), Folk.flat(to)): p.steps.append(["走", Vector3(q.x, tower.level(tower.storey), q.y)])

func _out_of_tower(w: Dictionary) -> Array:
	var r := [["梯", tower.stop_of(w.storey), 0]]
	for q in tower.ground.route(Folk.flat(_hall(tower.lift, 0)), Vector2(0, -tower.hz + 1.4)): r.append(["走", Vector3(q.x, 0, q.y)])
	r.append_array([["走", Vector3(.45, 0, -tower.hz - .6)], ["走", Vector3(.45, -G + .02, -tower.hz - 1.9)], ["上街"]])
	return r

# 动身：从坐着的地方走到要去的地方
func _depart(p: Body, goal: String) -> void:
	p.goal = goal
	p.place = ""
	p.act = "上班" if goal == "司" else ("回家" if p.zone == "司" else "出门")
	if p.zone == "家":
		var d: float = house.plan.d
		for q in house.room.route(p.at, Vector3(0, 0, d - .75)): p.steps.append(["走", q])
		p.steps.append_array([["门", "家门", true], ["走", Vector3(0, 0, d + .85)], ["门", "家门", false], ["出屋"]])
		p.steps.append_array(_downstairs(house.floor))
		p.steps.append(["上街"])
	elif p.zone == "司":
		_walk_floor(p, _hall(tower.lift, tower.stop_of(p.data.storey)))
		p.steps.append_array(_out_of_tower(p.data))
	p.zone = "路"

func _reframe(p: Body, frame: Node3D) -> void:
	if p.frame == frame: return
	var from := Transform3D.IDENTITY if p.frame == self else p.frame.transform
	var to := Transform3D.IDENTITY if frame == self else frame.transform
	var turn := to.affine_inverse() * from
	p.at = turn * p.at
	p.yaw += turn.basis.get_euler().y
	p.actor.reparent(frame, false)
	p.actor.position = p.at
	p.frame = frame
	p.spot.collision_layer = (2 | DriveVehicle.CROWD_MASK) if frame == self else 2
	p.actor.reset_physics_interpolation()

func _you_in(p: Body) -> Vector3: return p.frame.to_local(world.player.global_position)

# 直接坐到工位上
func _seat(p: Body) -> void:
	p.zone = "司"
	p.goal = "司"
	p.act = _wanted(p.data, _day().hour)[1]
	p.place = _office_place(p, p.act)
	p.at = tower.spots[p.place].at
	p.ease = 1.0
	_work(p, 0)

func _settle(p: Body, act: String) -> void:
	p.zone = "家"
	p.goal = "家"
	p.act = act
	_join(p)
	p.place = house.moves._place_of(p, act)
	p.at = house.moves._target(p, act)
	p.ease = 1.0
	house.moves._do(p, 0.0)

func _join(p: Body) -> void:
	var list: Array = house.moves.people
	for i in range(list.size() - 1, -1, -1): if not list[i] in people: list.remove_at(i)
	if not p in list: list.append(p)

func _office_place(p: Body, act: String) -> String:
	var used := func(k: String) -> bool: return people.any(func(q): return q != p and q.frame == p.frame and q.place == k)
	match act:
		"接水":
			for k in ["水", "咖啡"]: if not used.call(k): return k
		"打印": if not used.call("打印"): return "打印"
		"打电话": if p.data.desk != 1 and not used.call("窗边"): return "窗边"
		"开会":
			var room := "谈" if p.data.desk >= 13 else "会"
			for i in (6 if room == "会" else 4): if tower.spots.has(room + str(i)) and not used.call(room + str(i)): return room + str(i)
		"用餐": for i in 4: if not used.call("餐%d" % i): return "餐%d" % i
	return _desk_of(p.data)

# ───────── 每一帧 ─────────
func _physics_process(_dt: float) -> void:
	if world == null: return
	# 跟着人走路时钟走慢些，不然几百步就走掉半天
	if leading and not leading.steps.is_empty():
		_day().pace = minf(_day().pace, Folk.SLOW)
		_slowed = true
	elif _slowed:
		_slowed = false
		_day().pace = 1.0

func _process(dt: float) -> void:
	if world == null or not world.in_city: return
	if house.is_empty() and tower == null and people.is_empty(): return
	_tend_fire()
	var t := now()
	var skipped := _clock >= 0 and absf(t - _clock) * 24.0 > .08   # 睡了一觉、拨了钟：路上的都算走完了
	_clock = t
	if skipped:
		for p in people.duplicate(): _drop(p)
		_fresh_flat = true
		_fresh_floor = true
		_beat = 0.0
	_beat -= dt
	if _beat <= 0:
		_beat = .5
		_muster()
	if tower:
		tower.callers = [world.player.global_position]
		for p in people: if p.frame == tower or p.frame == self: tower.callers.append(p.actor.global_position)
		_dispatch(tower.lift, tower)
	if not house.is_empty() and house.block.lift: _dispatch(house.block.lift, house.site)
	for p in people.duplicate(): _live(p, dt)
	_lead(dt)
	if not house.is_empty() and house.room:
		var home := people.filter(func(p): return p.frame == house.room and p.steps.is_empty())
		var doing := func(act: String) -> bool: return home.any(func(p): return p.act == act)
		house.room.household(doing.call("看电视"), doing.call("做饭"), doing.call("吃饭"), doing.call("睡觉") and home.all(func(p): return p.act == "睡觉"))
		for i in 2: house.room.covers[i].visible = home.any(func(p): return p.act == "睡觉" and p.who == i and p.ease > .9)

# 你跟着谁：搭过话的，或者在他身后跟了几秒的
func _lead(dt: float) -> void:
	var v: Vector3 = world.player.velocity
	var still := Vector2(v.x, v.z).length() < .4
	if leading:
		if not leading in people or leading.steps.is_empty() or leading.actor.global_position.distance_to(world.player.global_position) > 16: leading = null
		return
	for p in people:
		if p.zone != "路" or p.steps.is_empty(): continue
		var d := p.actor.global_position.distance_to(world.player.global_position)
		p.close = p.close + dt if d < 6.5 and not still else maxf(0, p.close - dt)
		if p.close > 2.5 and world.player.riding == null:
			leading = p
			_say("跟着%s走　%s" % [p.data.name, "去%s上班" % p.data.firm if p.goal == "司" else ("下班回家" if p.data.has("tower") else p.data.job)])
			return

func _live(p: Body, dt: float) -> void:
	p.born += dt
	p.stay = maxf(0, p.stay - dt)
	if p.leaving:
		_tint(p, p.fade + dt * 1.2)
		if p.fade >= 1: _drop(p)
		return
	if p.fade > 0: _tint(p, p.fade - dt * 1.2)
	var words: String = DOING.get(p.act, Family.DOING.get(p.act, ""))
	if not p.steps.is_empty(): words = "上班去" if p.goal == "司" else ("回家" if p.goal == "家" else "出门")
	p.spot.label = "和%s说话 · %s%s" % [p.data.name, p.data.job, " · " + words if words else ""]
	if p.frame == self and _you.distance_to(p.at) > LOSE: return _drop(p)
	if p.zone == "岗":
		p.beat += dt
		return _work(p, dt)
	if p.steps.is_empty():
		var want := _wanted(p.data, _day().hour)
		if want[0] != p.zone:
			if p.stay <= 0: _depart(p, "家" if want[0] == "外" and p.zone == "司" else want[0])
		elif want[1] != p.act and p.stay <= 0:
			p.act = want[1]
			p.beat = 0
			if p.zone == "家":
				p.place = house.moves._place_of(p, p.act)
				for q in house.room.route(p.at, house.moves._target(p, p.act)): p.steps.append(["走", q])
			else:
				var place := _office_place(p, p.act)
				if place != p.place:
					p.place = place
					_walk_floor(p, tower.spots[place].at)
	if not p.steps.is_empty():
		if p.ease > 0:    # 先站起来
			p.ease = maxf(0, p.ease - dt * 1.4)
			_act(p, dt)
		elif p.stay > 0: _face_you(p, dt)
		else: _step(p, dt)
		return
	p.ease = minf(1, p.ease + dt * 1.2)
	p.beat += dt
	if p.zone == "家" and p.act == "扫地" and fposmod(p.beat, 9.0) < dt:
		for q in house.room.route(p.at, house.moves._sweep_point(int(p.beat / 9.0) + p.who)): p.steps.append(["走", q])
	_act(p, dt)

func _act(p: Body, dt: float) -> void:
	if p.zone == "家": house.moves._do(p, dt)
	elif p.zone == "路": _idle(p)
	else: _work(p, dt)

func _tint(p: Body, v: float) -> void:
	p.fade = clampf(v, 0, 1)
	for part: GeometryInstance3D in p.actor.find_children("*", "GeometryInstance3D", true, false): part.transparency = p.fade

func _idle(p: Body) -> void:
	p.actor.position = p.at
	p.actor.pose(p.yaw, 0, 0, false, false)

func _turn_to(p: Body, to: Vector3, dt: float) -> void:
	var v := to - p.at
	if Vector2(v.x, v.z).length() < .05: return
	var want := atan2(-v.x, -v.z)
	p.yaw = want if dt == 0 else rotate_toward(p.yaw, want, dt * 7.0)

func _face_you(p: Body, dt: float) -> void:
	_turn_to(p, _you_in(p), dt)
	_idle(p)
	var to: Vector3 = p.actor.to_local(world.player.eye()) - Vector3(0, 1.55, 0)
	p.actor.head.rotation = Vector3(clampf(atan2(to.y, Vector2(to.x, to.z).length()), -.6, .4), clampf(atan2(-to.x, -to.z), -1.0, 1.0), 0)

func _walk(p: Body, to: Vector3, dt: float) -> bool:
	var pace: float = Folk.STRIDE * p.gait
	var ahead := to - p.at
	var you := _you_in(p) - p.at
	# 你挡在正前头就等一等，等不来再过去
	if absf(you.y) < 1 and Vector2(you.x, you.z).length() < .7 and you.dot(ahead) > 0 and p.wait < 1.5:
		p.wait += dt
		_idle(p)
		return false
	if p.frame == self: ahead.y = 0
	if ahead.length() > .01:
		_turn_to(p, to, dt)
		p.phase += dt * 7.0 * pace
	if p.frame == self:   # 街上高低不平，脚踩实地
		var y := p.at.y
		p.at = p.at.move_toward(Vector3(to.x, y, to.z), pace * dt)
		var from := city.to_global(p.at + Vector3.UP * 1.0)
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 2.4, 1))
		p.at.y = lerpf(y, city.to_local(hit.position).y if hit else 0.09, minf(1, dt * 12))
	else: p.at = p.at.move_toward(to, pace * dt)
	p.actor.position = p.at
	p.actor.pose(p.yaw, 0, p.phase, false, false, false, false, false, Vector3(0, 0, -pace))
	if Vector2(p.at.x - to.x, p.at.z - to.z).length() > .001 or p.frame != self and p.at != to: return false
	p.wait = 0.0
	return true

func _door(p: Body, title: String) -> Door:
	if house.is_empty(): return null
	return (house.room.get_node_or_null(title) if title == "家门" and house.room else house.block.get_node_or_null(title)) as Door

func _let_go(p: Body) -> void:
	var door := _door(p, p.opened)
	if door and door.is_open: door.toggle()
	p.opened = ""

func _step(p: Body, dt: float) -> void:
	var q: Array = p.steps[0]
	match q[0]:
		"走": if _walk(p, q[1], dt): p.steps.pop_front()
		"门":
			var door := _door(p, q[1])
			_idle(p)
			if door == null: p.steps.pop_front()
			elif q[2]:
				if not door.is_open:
					door.toggle()
					p.opened = q[1]
				if door._t > .85: p.steps.pop_front()
			else:
				# 后头有人（你或者邻居）就给留着门
				p.wait += dt
				var other := people.any(func(o): return o != p and o.frame == p.frame and o.steps.size() and o.steps[0][0] in ["门", "走"] and o.at.distance_to(p.at) < 2.2)
				if p.opened == q[1] and (door.to_local(world.player.global_position).length() < 2.2 or other) and p.wait < 2.5: return
				if p.opened == q[1]: _let_go(p)
				p.wait = 0.0
				p.steps.pop_front()
		"梯": _ride(p, q, dt)
		"出屋":
			_reframe(p, house.site)
			p.steps.pop_front()
		"上街":
			p.steps.pop_front()
			_reframe(p, self)
			var here := Folk.flat(p.at)
			var way := PackedVector2Array()
			if p.data.has("tower") and p.data.home and p.goal in ["司", "家"]:
				way = _way(p.data)
				if p.goal == "家": way = _back(way)
			var end := ["进司"] if p.goal == "司" else ["进家"]
			if way.size() < 2:
				way = _stroll(here, p.data.seed)
				end = ["没影"]
			for i in range(1, way.size()): p.steps.append(["走", Vector3(way[i].x, .1, way[i].y)])
			p.steps.append(end)
		"进司":
			p.steps.pop_front()
			if tower == null or tower.info.at != p.data.tower.at:
				p.leaving = true
				return
			_reframe(p, tower)
			p.steps.append_array([["走", Vector3(-.45, -G + .02, -tower.hz - 1.9)], ["走", Vector3(-.45, 0, -tower.hz - .5)], ["走", Vector3(-.45, 0, -tower.hz + 1.4)]])
			for g in tower.ground.route(Vector2(-.45, -tower.hz + 1.4), Folk.flat(_hall(tower.lift, 0))): p.steps.append(["走", Vector3(g.x, 0, g.y)])
			p.steps.append_array(_up_to_desk(p.data))
		"上工":
			p.steps.pop_front()
			if tower.storey != p.data.storey: return _drop(p)
			p.zone = "司"
			p.act = _wanted(p.data, _day().hour)[1]
			p.place = _office_place(p, p.act)
			p.beat = 0
			_walk_floor(p, tower.spots[p.place].at)
		"进家":
			p.steps.pop_front()
			var home: Dictionary = p.data.home
			if home.is_empty() or house.is_empty() or house.b.at != home.b.at or house.col != home.col:
				p.leaving = true
				return
			_reframe(p, house.site)
			p.steps.append_array(_upstairs(home.storey))
			p.steps.append(["进屋"])
		"进屋":
			p.steps.pop_front()
			if house.floor != p.data.home.storey or house.room == null: return _drop(p)
			var d: float = house.plan.d
			_reframe(p, house.room)
			p.zone = "家"
			_join(p)
			p.act = _wanted(p.data, _day().hour)[1]
			if p.act in Plan.OUT: p.act = "收拾东西"
			p.place = house.moves._place_of(p, p.act)
			p.beat = 0
			p.steps = [["门", "家门", true], ["走", Vector3(0, 0, d - .75)], ["门", "家门", false]]
			for g in house.room.route(Vector3(0, 0, d - .75), house.moves._target(p, p.act)): p.steps.append(["走", g])
		"没影": p.leaving = true

# ───────── 坐电梯 ─────────
# 一部电梯大家坐：先下后上，坐满五个就走，先送车上的，再去接等着的。你按的楼层一样算
func _dispatch(lift: Lift, frame: Node3D) -> void:
	var trips := people.filter(func(p): return p.frame == frame and not p.steps.is_empty() and p.steps[0][0] == "梯")
	if trips.is_empty() or lift.moving: return
	var s := lift.stop
	var aboard := 0
	for p in trips:
		if p.steps[0].size() < 4: p.steps[0].append(0)
		if p.steps[0][3] in [1, 2]: aboard += 1
	var busy := false
	for p in trips:
		var q: Array = p.steps[0]
		if q[3] == 2 and q[2] == s: q[3] = 3
		if q[3] == 0 and q[1] == s and aboard < 5 and p.at.distance_to(_hall(lift, s)) < 2.2 and (lift.want < 0 or lift._door > .5):
			var taken := trips.filter(func(o): return o.steps[0][3] in [1, 2]).map(func(o): return o.slot)
			for i in 5: if not i in taken:
				p.slot = i
				break
			q[3] = 1
			aboard += 1
		if q[3] in [1, 3]: busy = true
	if busy:
		if lift.want < 0 and lift._door < 1.0: lift.call_to(s)
		lift._hold = maxf(lift._hold, 1.0)
		lift._serve = maxf(lift._serve, .5)
		return
	if lift.want >= 0 or lift._serve > 0 and lift._door > 0: return
	var next := -1
	for p in trips:
		var q: Array = p.steps[0]
		if q[3] == 2 and (next < 0 or absi(q[2] - s) < absi(next - s)): next = q[2]
	if next < 0:
		# 你站在轿厢里还没按楼层，先不把你带走
		if lift.inside() and lift._hold > 0: return
		for p in trips:
			var q: Array = p.steps[0]
			if q[3] == 0 and (next < 0 or absi(q[1] - s) < absi(next - s)): next = q[1]
	if next >= 0: lift.call_to(next)

func _ride(p: Body, q: Array, dt: float) -> void:
	var lift: Lift = tower.lift if p.frame == tower else house.block.lift
	if q.size() < 4: q.append(0)
	var y := lift.car.position.y
	var inside: Vector3 = lift.position + [Vector3(-.5, 0, .4), Vector3(.05, 0, .42), Vector3(.5, 0, .4), Vector3(-.45, 0, -.12), Vector3(.4, 0, -.1)][p.slot]
	match q[3]:
		0:   # 等电梯，挨着站开
			var spot := _hall(lift, q[1]) + Vector3((p.data.seed % 3 - 1) * .5, 0, -(p.data.seed / 3 % 2) * .5)
			if p.at.distance_to(spot) > .05 and p.at.distance_to(spot) < 3 and p.beat < 3:
				p.beat += dt
				_walk(p, spot, dt)
				return
			_turn_to(p, Vector3(lift.position.x, p.at.y, lift.position.z), dt)
			_idle(p)
		1:
			if lift._door < 1.0: return _idle(p)
			if _walk(p, Vector3(inside.x, y, inside.z), dt): q[3] = 2
		2:
			_turn_to(p, Vector3(lift.position.x, p.at.y, lift.position.z - 3), dt)
			p.at.y = y
			_idle(p)
		3:
			if lift._door < 1.0: return _idle(p)
			if _walk(p, _hall(lift, q[2]), dt):
				p.beat = 0
				p.steps.pop_front()

# ───────── 在公司手上做什么 ─────────
func _work(p: Body, dt: float) -> void:
	var a: Node3D = p.actor
	var spot: Dictionary = tower.spots[p.place]
	var t: float = p.beat + (p.data.seed % 97) * .37
	var k := smoothstep(0, 1, p.ease)
	if not spot.has("seat"):
		if p.stay > 0: return _face_you(p, dt)
		_turn_to(p, spot.look, dt)
		a.position = p.at
		a.pose(p.yaw, 0, 0, false, false)
		match p.act:
			"接水":
				a.reach(1, Vector3(.14, 1.0, -.42))
				a.props.put("茶杯", Vector3(.14, 1.02, -.45))
				a.head.rotation.x = -.3
			"打印":
				a.reach(0, Vector3(-.2, 1.08, -.4))
				a.reach(1, Vector3(.2, 1.06 + .05 * maxf(0, sin(t * 1.3)), -.4))
				a.head.rotation.x = -.35
			"打电话": _phone(a, t)
		return
	var seat: Vector3 = spot.seat
	var yaw := atan2(-(spot.look.x - seat.x), -(spot.look.z - seat.z))
	p.yaw = yaw if dt == 0 else rotate_toward(p.yaw, yaw, dt * 6.0)
	if p.act == "伸懒腰" and p.ease >= 1:      # 站起来转转脖子
		a.position = p.at
		a.pose(yaw, 0, 0, false, false)
		var up := smoothstep(-.2, .8, sin(t * .9))
		for i in 2: a.reach(i, Vector3((i * 2 - 1) * lerpf(.3, .22, up), lerpf(.8, 1.86, up), -.1))
		a.head.rotation = Vector3(.2 * up, .4 * sin(t * .6), 0)
		return
	if k < .35:
		a.position = p.at
		a.pose(p.yaw, 0, 0, false, false)
		return
	a.position = p.at.lerp(seat, smoothstep(.35, 1, k))
	a.position.y += .83 * (1 - a.scale.y) * smoothstep(.35, 1, k)
	p.yaw = yaw
	a.sit(yaw, 1.0 if p.act == "午睡" else 0.0)
	match p.act:
		"午睡":
			for i in 2: a.reach(i, Vector3((i * 2 - 1) * -.1, 1.13, -.42))
			if p.stay > 0: a.expression(.8)
		"用餐":
			var bite := smoothstep(-.1, .7, sin(t * 1.5))
			var hand := Vector3(.1, 1.18, -.42).lerp(Vector3(.05, 1.42, -.24), bite)
			a.reach(0, Vector3(-.16, 1.13, -.38))
			a.reach(1, hand)
			a.props.put("便当", Vector3(0, 1.13, -.5))
			a.props.put("筷子", hand + Vector3(0, .02, -.02), Vector3(0, -.9, -.2))
			a.head.rotation = Vector3(-.12 + .1 * bite, .22 * sin(t * .37), 0)
		"打电话": _phone(a, t)
		"刷手机":
			a.reach(1, Vector3(.08, 1.18, -.33))
			a.props.put("手机", Vector3(.08, 1.24, -.35), Vector3(-.5, 0, 0))
			a.head.rotation.x = -.3
		"开会":
			var mine := fposmod(t, 24.0) < 7      # 轮着说话，说的人比划，别的人看着他、记两笔
			for i in 2: a.reach(i, Vector3((i * 2 - 1) * .2, 1.13 + (.16 * maxf(0, sin(t * 2.3 + i * 1.7)) if mine else 0.0), -.38 + (0.0 if mine or i == 0 else .03 * sin(t * 6))))
			a.head.rotation = Vector3(-.05 if mine else -.22 * float(sin(t * .3) > .3), .5 * sin(t * .43), 0)
		"看门":
			for i in 2: a.reach(i, Vector3((i * 2 - 1) * .18, 1.12, -.36))
			a.head.rotation = Vector3(0, .7 * sin(t * .35), 0)
		_:
			# 敲键盘；隔一会儿右手去摸鼠标，或者端起杯子
			var phase := fposmod(t, 17.0)
			for i in 2:
				var tap := .012 * sin(t * (13 + i * 2)) * float(sin(t * 1.1) > -.5)
				a.reach(i, Vector3((i * 2 - 1) * .11, 1.13 + tap, -.44))
			if phase > 9 and phase < 13: a.reach(1, Vector3(.27 + .02 * sin(t * 3), 1.13, -.44 + .02 * cos(t * 2.3)))
			elif phase > 15:
				var sip := sin((phase - 15) / 2 * PI)
				var hand := Vector3(.26, 1.16, -.42).lerp(Vector3(.05, 1.42, -.22), smoothstep(.2, .8, sip))
				a.reach(1, hand)
				a.props.put("茶杯", hand + Vector3(0, .03, -.03))
			a.head.rotation = Vector3(-.1, .1 * sin(t * .5), 0)
	if p.stay > 0 and p.act != "午睡":
		var you := _you_in(p) - a.position
		a.head.rotation = Vector3(.12, clampf(angle_difference(p.yaw, atan2(-you.x, -you.z)), -1.2, 1.2), 0)

func _phone(a: Node3D, t: float) -> void:
	a.reach(1, Vector3(.17, 1.5, -.05))
	a.props.put("手机", Vector3(.165, 1.55, -.05), Vector3(0, PI / 2, 0))
	a.reach(0, Vector3(-.2, 1.1 + .1 * maxf(0, sin(t * 2.1)), -.34))
	a.head.rotation = Vector3(.05 * sin(t * 2.4), .15 * sin(t * .8), .08)

# ───────── 搭话 ─────────
func _npc_profile(d:Dictionary,date:int)->Dictionary:
	var home:String=Folk.address(city,d.home.b,d.home.col,d.home.storey) if d.get("home",{}) else ""
	return Npc.office_person(world.player.life,d,home,date)

func _npc_contacts(d:Dictionary,profile:Dictionary,date:int)->void:
	if profile.is_empty():return
	var life=world.player.life
	if d.get("home",{}) and d.home.has("b"):
		var hh:=Folk.household(city,d.home.b,d.home.col,d.home.storey)
		for m in hh.people:
			if m.id==d.id:continue
			var other:=_npc_profile(m,date)
			if not other.is_empty():
				Npc.link(life,profile.id,other.id,"同住家人",date)
				# 原户籍确实是一家同住；不假定房屋产权或婚姻。
				var background:String=hh.st.get("family","普通家庭")
				for member in [profile,other]:
					var meta:Dictionary={"background":background,"inferred":["background"]}
					if member.housing=="未知":meta.housing="家庭同住"
					Npc.Book.observe(member,meta,date)
	if d.has("tower"):
		var team: Array=Folk.roster(city,d.tower).staff[d.storey]
		for w in team:
			if w.id==d.id or absi(int(w.desk)-int(d.desk))>3:continue
			var other:=_npc_profile(w,date)
			if not other.is_empty():Npc.link(life,profile.id,other.id,"同事",date)

func _talk(p: Body) -> void:
	if world.player.riding: return
	var d := p.data
	var profile:=_npc_profile(d,_day().date)
	_npc_contacts(d,profile,_day().date)
	if not profile.is_empty():
		Npc.encounter(world.player.life,profile,_day().date,{"家":"家里","司":"公司"}.get(p.zone,"路上"),p.act,"邻居" if p.zone=="家" else "")
		# 真实见面时停留时长由NPC自己的情绪和对玩家的印象决定。
		var imp:=Npc.Book.impression(profile,Npc.player_id(world.player.life))
		p.stay=2.0 if profile.mood<35 else 6.0 if imp.familiarity>=30 else 4.0
		if p.zone=="司" and p.act=="开会":
			for colleague in people:
				if colleague!=p and colleague.zone=="司" and colleague.act=="开会" and colleague.data.get("firm","")==d.get("firm",""):
					var other:=_npc_profile(colleague.data,_day().date)
					if not other.is_empty():Npc.link(world.player.life,profile.id,other.id,"同事",_day().date);Npc.social(world.player.life,profile.id,other.id,_day().date)
					break
	else:p.stay=4.0
	var records: Dictionary = world.player.life.data.get_or_add("neighbors", {})
	var old: Dictionary = records.get(d.id, {})
	var ms := Time.get_ticks_msec()
	var again := ms - p.chat < 6000
	var line := ""
	var home_at: String = Folk.address(city, d.home.b, d.home.col, d.home.storey) if d.home else ""
	if p.zone == "岗": line = "%s在楼上办公，楼层牌在电梯边上。找哪家？" % tower.title if not again else "十点就锁门了，早点下来啊"
	elif p.zone == "路":
		leading = p
		if p.goal == "司": line = "上班去，%s %d 层的%s。快迟到了，边走边说" % [Folk.tower_name(city, d.tower), d.storey + 2, d.firm] if not again else "你也去那边？那一道走"
		elif d.has("tower"): line = ("总算下班了，回%s。顺路就一起走走" % home_at if home_at else "下班了，我住得远，去前头坐车") if not again else "今天在公司坐了一天，走走路挺好"
		elif p.goal == "家": line = "刚回来，就住这楼上，%d 楼" % d.home.storey
		else: line = {"上班":"上班去，我是%s，回头聊" % d.job, "买菜":"去趟菜市场，去晚了没好菜", "晨练":"下楼活动活动，你也起这么早", "下楼遛弯":"吃饱了下楼转转", "应酬":"晚上有个饭局"}.get(_wanted(d, _day().hour)[1], "出去一趟")
	elif p.zone == "司":
		match p.act:
			"午睡": line = "……嗯？开会了？"
			"开会": line = "（小声）正开着会呢，等会儿说"
			"用餐": line = "你也没吃？楼下快餐还行，我自己带的饭"
			"接水", "伸懒腰": line = "坐久了腰疼，起来活动活动"
			"打电话": line = "（捂住话筒）稍等啊"
			"打印": line = "这打印机又卡纸了"
			_:
				if d.desk == 0: line = "您好，%s。找人的话往里走，会议室在这边" % d.firm
				elif again and home_at: line = "我住%s，走着就来上班了" % home_at
				elif again: line = "我住得远，每天路上得一个多钟头"
				else: line = {"经理":"你是来谈合作的？先坐", "程序员":"这个问题改了一上午了，刚有点眉目", "会计":"月底了，账都堆一块儿了", "律师":"下午还要去趟法院", "客服":"不好意思，我这儿还有个电话要回"}.get(d.job, "手头这点活儿干完就能歇会儿")
	else:
		var known: bool = int(old.get("score", 0)) >= 2
		match p.act:
			"睡觉": line = "谁啊……几点了还不睡"
			"做饭": line = "来得巧，饭马上好，坐下一块儿吃" if known else "你找谁？……新搬来的邻居啊，进来坐，我这儿锅上走不开"
			"吃饭": line = "吃了没？添双筷子"
			"看电视": line = "坐，这集正演到要紧的地方" if known else "你是……几楼的？进来坐吧"
			_: line = "又来串门啦，随便坐" if known else "你好，找谁？哦，邻居啊，进来坐"
		if again: line = "我在%s上班，%s，就在%s" % [d.firm, d.job, Folk.tower_name(city, d.tower)] if d.has("tower") else ("退休了，在家没事种种花" if d.job == "退休" else "我是%s，忙是忙点，日子过得去" % d.job)
	var score := int(old.get("score", 0))
	if not again or old.is_empty(): score = mini(10, score + 1)
	p.chat = ms
	records[d.id] = {score = score, place = {"家":"家里", "司":"公司"}.get(p.zone, "路上"), action = p.act}
	if not profile.is_empty() and (again or old.is_empty()):line+="　"+Npc.personal_line(world.player.life,profile,_day().date)
	_say("%s：%s" % [d.name, line])

## 街上的车前头有没有人在过马路：离车头多远。car 是 街上.gd 的车，用村子的坐标
func ahead(car: Node3D) -> float:
	var gap := INF
	for p in people:
		if p.frame != self: continue
		var q: Vector3 = car.transform.affine_inverse() * (p.at + world._city_at)
		if absf(q.x) < 1.7 and absf(q.y) < 2.5 and q.z < -1.5 and q.z > -16: gap = minf(gap, -q.z - 1.0)
	return gap
