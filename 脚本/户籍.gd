extends RefCounted
## 居民楼和写字楼里都是谁：哪栋楼有几个单元、哪户住着谁、谁在哪栋写字楼几层哪张桌子上班。
## 全按楼的位置推出来，不存档：同一户、同一张桌子，什么时候来都是同一个人。
## 一户人家只跟 NEAR 米内最近的那栋写字楼有关系，所以从家查单位、从单位查家，两头对得上。
const Story := preload("res://脚本/人生档案.gd")
const Place := preload("res://脚本/落户.gd")
const NEAR := 210.0        ## 走着上班的人住得离公司多近
const DESKS := 24          ## 写字楼每层多少人：0 前台，1 经理，其余在工位上
const STRIDE := 1.4        ## 上下班走多快，米/秒
const SLOW := 0.25         ## 跟着人走路时钟走几成快，见 楼里.gd
const FIRMS := [
	{n = "软件", jobs = ["程序员", "程序员", "设计师", "测试员", "产品经理"], late = .45},
	{n = "会计师事务所", jobs = ["会计", "会计", "审计员", "出纳"], late = .2},
	{n = "设计院", jobs = ["工程师", "工程师", "绘图员", "设计师"], late = .3},
	{n = "律师事务所", jobs = ["律师", "律师", "律师助理", "文员"], late = .25},
	{n = "乳业销售", jobs = ["销售", "销售", "客服", "文员"], late = .15},
	{n = "保险", jobs = ["业务员", "业务员", "客服", "核保员"], late = .1},
	{n = "旅行社", jobs = ["计调", "导游", "客服", "文员"], late = .1},
	{n = "文化传媒", jobs = ["编辑", "记者", "设计师", "剪辑师"], late = .35},
	{n = "人力资源", jobs = ["招聘专员", "培训师", "文员", "客服"], late = .1}]
const HEADS := ["月城", "牧云川", "云上", "塞北", "禾州", "朔原", "落雁", "北疆", "草原情", "苍岚山", "归远", "启明", "恒信", "天和", "百川", "远山"]
const TOWERS := ["银桥", "银河", "牧云", "云上", "禾州", "沧海", "月城", "瑞景", "东篱", "长乐", "兴安", "塞上"]
const COATS := ["35506e", "7a4b52", "4f6f5f", "8a7a5c", "5a5f73", "b7bfc6", "3a3f4c", "a5674a", "6d84a3", "8c8f86", "c9bfa8", "57486a"]
const LEGS := ["243149", "2b2d33", "4a4438", "3c4654", "51443c"]
const HAIRS := ["2b2326", "35261f", "231f25", "3d2c24", "4b3427"]
const SKINS := ["edb58d", "e3a67c", "f3c6a2", "d99a70"]

static var _city := 0
static var _indexed := {}     # 批量 -> {homes, towers}
static var _rosters := {}
static var _homes := {}

static func _fresh(city: City) -> void:
	if _city == city.get_instance_id(): return
	_city = city.get_instance_id()
	_indexed.clear()
	_rosters.clear()
	_homes.clear()

## 楼门开在哪几个开间（从楼的 -X 那头数）。近景里画的单元门、能走进去的单元，都照这个来
static func units(size: Vector3, turn: float) -> Array[int]:
	var cols := maxi(1, floori(size.x / Place.BAY + .001))
	var shift := floori(turn * 7)
	var r: Array[int] = []
	for c in range(1, cols - 1):
		if posmod(c + shift, 6) == 1: r.append(c)
	if r.is_empty() and cols >= 3:
		for c in range(1, cols - 1):
			if posmod(c + shift, 3) != 0 and (r.is_empty() or absf(c - (cols - 1) * .5) < absf(r[0] - (cols - 1) * .5)): r = [c]
	return r

static func home_kind(size: Vector3) -> String:
	if absf(size.z - 12.0) < .01 and size.y < 26: return "板楼"
	if absf(size.z - 14.5) < .01: return "高层"
	return ""

static func flat(v: Vector3) -> Vector2: return Vector2(v.x, v.z)
static func key_of(p: Vector2, col: int, storey: int) -> Vector4i: return Vector4i(roundi(p.x), roundi(p.y), col, storey)

# 把一批楼里能进的挑出来。换成能进的楼以后实例会藏起来，所以只在第一次见到时读
static func _read(mi: MultiMeshInstance3D) -> Dictionary:
	if _indexed.has(mi): return _indexed[mi]
	var r := {homes = [], towers = [], wards = []}
	var podiums := {}
	var tops := []
	var mm := mi.multimesh
	for i in mm.instance_count:
		var d := mm.get_instance_custom_data(i)
		var kind := roundi(d.r)
		if kind > 2 and kind != 6: continue
		var t := mi.transform * mm.get_instance_transform(i)
		var size := t.basis.get_scale()
		if size.x < 1: continue
		if kind == 6:   # 医院的楼，是不是医院由 楼里.gd 看它在谁家院里
			if t.origin.y < 1 and size.x > 31 and size.y > 10: r.wards.append({at = flat(t.origin), form = t.orthonormalized(), size = size, storeys = roundi(size.y / d.g), color = mm.get_instance_color(i), data = d})
			continue
		if kind == 0 and t.origin.y < 1:
			var k := home_kind(size)
			if k == "": continue
			var turn := d.b
			r.homes.append({at = flat(t.origin), form = t.orthonormalized(), size = size, turn = turn, kind = k, units = units(size, turn),
				storeys = Place.storeys_of(k, size.y), color = mm.get_instance_color(i), data = d})
		elif kind == 2 and t.origin.y < 1: podiums[Vector2i((flat(t.origin) * 4).round())] = {t = t, size = size, color = mm.get_instance_color(i), data = d}
		elif kind == 1 and t.origin.y > 1: tops.append({t = t, size = size, color = mm.get_instance_color(i), data = d})
	for q in tops:
		var low = podiums.get(Vector2i((flat(q.t.origin) * 4).round()))
		if low == null: continue
		r.towers.append({at = flat(q.t.origin), form = (low.t as Transform3D).orthonormalized(), low = low, high = q,
			storeys = roundi(q.size.y / q.data.g), seed = hash(Vector2i(flat(q.t.origin).round()))})
	_indexed[mi] = r
	return r

## p 周围 reach 米里的居民楼（homes）、写字楼（towers）、机关医院的楼（wards），按远近排
static func around(city: City, p: Vector2, reach: float, what: String) -> Array:
	_fresh(city)
	var r := []
	for mi: MultiMeshInstance3D in city.get_node("楼").get_children():
		if not (mi.transform * mi.multimesh.custom_aabb).grow(reach).has_point(Vector3(p.x, 1, p.y)): continue
		for q in _read(mi)[what]: if q.at.distance_to(p) < reach: r.append(q)
	r.sort_custom(func(a, b): return a.at.distance_squared_to(p) < b.at.distance_squared_to(p))
	return r

## 单元门外站的地方，市区坐标
static func doorstep(b: Dictionary, col: int) -> Vector2:
	var cols := maxi(1, floori(b.size.x / Place.BAY + .001))
	return flat(b.form * Vector3((col + .5) * b.size.x / cols - b.size.x / 2, 0, -b.size.z / 2 - 2.6))

static func lobby_step(t: Dictionary) -> Vector2: return flat(t.form * Vector3(0, 0, -t.low.size.z / 2 - 1.8))

## 大堂占门脸正中几个开间，左右对称：[从第几个, 几个, 一个多宽]
static func lobby(size: Vector3) -> Array:
	var cols := maxi(1, floori(size.x / 4.2 + .001))
	var n := 2 if cols % 2 == 0 else 3
	return [(cols - n) / 2, n, size.x / cols]

static func tower_name(city: City, t: Dictionary) -> String:
	for p: Dictionary in city.places:
		if p.k == "写字楼" and absf(p.x - t.at.x) < 260 and absf(p.z - t.at.y) < 260 and Geometry2D.is_point_in_polygon(t.at, p.poly): return p.n
	return TOWERS[t.seed % TOWERS.size()] + ["大厦", "国际", "中心"][t.seed / 13 % 3]

static func firm(t: Dictionary, storey: int) -> Dictionary:
	var h := absi(hash([t.seed, storey, "公司"]))
	var f: Dictionary = FIRMS[h % FIRMS.size()]
	return {n = HEADS[h / 31 % HEADS.size()] + f.n, jobs = f.jobs, late = f.late, color = Color(["2f6f8f", "8a4b3c", "4c7a5a", "6a5a8c", "b0803a", "3f5f9f"][h / 7 % 6])}

static func _person(seed_value: int, woman: bool, surname := "") -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var full: String = Story.person_name(rng, woman)
	return {seed = seed_value, woman = woman, name = surname + full.substr(1) if surname else full, coat = Color(COATS[rng.randi() % COATS.size()]), pants = Color(LEGS[rng.randi() % LEGS.size()]),
		hair = Color(HAIRS[rng.randi() % HAIRS.size()]), skin = Color(SKINS[rng.randi() % SKINS.size()]), tall = rng.randf_range(.91, .97) if woman else rng.randf_range(.97, 1.05), age = rng.randi_range(24, 52)}

## 一栋写字楼的花名册：{staff = 每层的人, homes = 户 -> 住那儿的职员}
static func roster(city: City, t: Dictionary) -> Dictionary:
	_fresh(city)
	if _rosters.has(t.at): return _rosters[t.at]
	var doors := []
	for b in around(city, t.at, NEAR, "homes"):
		if around(city, b.at, NEAR, "towers")[0].at != t.at: continue
		for col in b.units:
			for storey in range(1, b.storeys + 1): doors.append([b, col, storey])
	var rng := RandomNumberGenerator.new()
	rng.seed = t.seed
	for i in range(doors.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var keep = doors[i]
		doors[i] = doors[j]
		doors[j] = keep
	var r := {staff = [], homes = {}}
	var next := 0
	for storey in t.storeys:
		var f := firm(t, storey)
		var team := []
		for desk in DESKS:
			var w := _person(hash([t.seed, storey, desk]), rng.randf() < .5)
			w.tower = t
			w.storey = storey
			w.desk = desk
			w.firm = f.n
			w.job = "前台" if desk == 0 else ("经理" if desk == 1 else f.jobs[rng.randi() % f.jobs.size()])
			w.id = "写_%d_%d_%d_%d" % [roundi(t.at.x), roundi(t.at.y), storey, desk]
			w.late = f.late
			w.home = {}
			# 六成的人走着上班，一家住两口；剩下的住得远，出门去坐车
			if rng.randf() < .6 and next < doors.size():
				var q: Array = doors[next]
				var key := key_of(q[0].at, q[1], q[2])
				var mates: Array = r.homes.get_or_add(key, [])
				if mates.size(): _wed(w, mates[0])
				w.home = {key = key, b = q[0], col = q[1], storey = q[2]}
				mates.append(w)
				if mates.size() > 1 or rng.randf() < .55: next += 1
			team.append(w)
		r.staff.append(team)
	_rosters[t.at] = r
	return r

# 住一起的两口子，一男一女
static func _wed(w: Dictionary, mate: Dictionary) -> void:
	if w.woman != mate.woman: return
	var fresh := _person(w.seed + 1, not mate.woman)
	for k in fresh: w[k] = fresh[k]

## 楼里的门牌：几号楼几单元几零二
static func address(city: City, b: Dictionary, col: int, storey: int) -> String:
	return Place.address(city, {x = b.at.x, z = b.at.y, kind = b.kind, col = col, floor = storey})

## 一户人家：{st = 给 人生住宅.gd、家人作息.gd 用的档案, people = 大人, address}
static func household(city: City, b: Dictionary, col: int, storey: int) -> Dictionary:
	_fresh(city)
	var key := key_of(b.at, col, storey)
	if _homes.has(key): return _homes[key]
	if _homes.size() > 400: _homes.clear()
	var workers := []
	var near := around(city, b.at, NEAR, "towers")
	if near.size(): workers = roster(city, near[0]).homes.get(key, [])
	var seed_value := absi(hash([key, "住户"])) % 1000000
	var st := Story.born(seed_value, 0)
	st.away = [false, false]
	if st.family == "留守": st.family = "工薪双职工"
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var alone := rng.randf() < .22
	var first := rng.randi() % 2
	var people := []
	for who in 2:
		var mine := workers.filter(func(w): return w.woman == (who == 1))
		var p: Dictionary
		if mine.size():
			p = mine[0]
			st["mjob" if who else "fjob"] = p.job
		elif alone and (workers.size() > 0 or who != first):   # 一个人住
			st.away[who] = true
			continue
		else:
			p = _person(hash([key, who]), who == 1)
			if rng.randf() < .18: p.age = rng.randi_range(62, 74)
			for bad in ["在家照顾你", "在外地"]:
				if (st.mjob if who else st.fjob).contains(bad): st["mjob" if who else "fjob"] = "家政阿姨" if who else "电工"
			p.job = "退休" if p.age >= 60 else (st.mjob if who else st.fjob)
			p.id = "住_%d_%d_%d_%d_%d" % [key.x, key.y, key.z, key.w, who]
			p.home = {key = key, b = b, col = col, storey = storey}
		p.who = who
		people.append(p)
	if st.away.has(true): st.family = "单亲"
	elif workers.size(): st.family = "专业技术"
	st["father"] = ""
	for p in people: st.kin[p.who] = p.age - 20   # 孩子按二十岁算，早就离家了
	st.hours = {}
	var r := {key = key, st = st, people = people, address = address(city, b, col, storey), alone = people.size() == 1}
	_homes[key] = r
	return r

static func weekend(date: int) -> bool:
	return posmod(date + 3, 7) >= 5

static func dice(w: Dictionary, date: int, salt: String) -> float:
	return (hash([w.seed, date, salt]) & 0xffff) / 65536.0

## 路上要多久（游戏小时）。楼里上下也算进去
static func trip(w: Dictionary) -> float:
	if w.home.is_empty(): return .45
	if not w.has("way"): w.way = doorstep(w.home.b, w.home.col).distance_to(lobby_step(w.tower)) * 1.3
	return w.way / STRIDE * SLOW / 60.0 + .2

## 职员这一天：[出家门, 到公司, 离开公司, 到家]，不上班给空的
static func shift(w: Dictionary, date: int) -> Array:
	if weekend(date) and dice(w, date, "周末") > .08: return []
	var start := 8.45 + dice(w, 0, "上班") * .55 + dice(w, date, "上班") * .12
	var stop := 17.55 + dice(w, date, "下班") * .7
	if dice(w, date, "加班") < w.late: stop += 1.0 + dice(w, date, "加到几点") * 1.7
	if w.desk == 0:
		start = 8.2
		stop = 17.6
	var t := trip(w)
	return [start - t, start, stop, stop + t]

## 在公司这会儿做什么
static func office_act(w: Dictionary, hour: float, date: int) -> String:
	if w.desk == 0: return "用餐" if hour >= 12.1 and hour < 12.6 else "办公"
	if hour >= 12.0 and hour < 12.5: return "用餐"
	if hour >= 12.5 and hour < 13.3: return "午睡" if dice(w, date, "午睡") < .55 else "刷手机"
	var team := 0 if w.desk < 7 else (1 if w.desk < 13 else (2 if w.desk < 17 else 3))      # 前两组用会议室，第三组用洽谈室
	if hour >= [10.0, 15.0, 9.6, 99.0][team] and hour < [10.8, 15.8, 10.3, 99.0][team] and dice({seed = w.tower.seed + w.storey * 10 + team}, date, "开会") < .75: return "开会"
	var slot := floori(hour * 2.5)
	var d := dice(w, date * 100 + slot, "杂事")
	if w.desk == 1: return "打电话" if d < .35 else "办公"
	if d < .09: return "接水"
	if d < .17: return "打印"
	if d < .26: return "打电话"
	if d < .33: return "伸懒腰"
	return "办公"
