extends SceneTree
## 能走进去的居民楼和写字楼：玩家自己开门、爬楼、坐电梯进人家，进大堂、坐电梯到公司；住在里头的人出门上班、坐到工位上、下班回家。
## 要开窗口跑（无界面模式读不到批量楼房），画面关着、不抢焦点，几项可以同时跑：
##   $env:DREAM_TEST=1; Godot --path . --windowed --resolution 320x180 --disable-vsync --fixed-fps 60 --audio-driver Dummy --script res://工具/楼里测试.gd -- 板楼
## 后面写 名册、板楼、高层、写字楼、同楼、上班、下班、下楼、存档 只测一项；不写全测。
const Folk := preload("res://脚本/户籍.gd")
const Saves := preload("res://脚本/存档.gd")
var fails := 0
var ui
var p: Player
var world: Travel
var city: City
var T
var day: DayNight
var said := ""

func _initialize() -> void:
	OS.set_environment("DREAM_TEST", "1")
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	run.call_deferred()

func check(value: bool, label: String) -> bool:
	print(("通过  " if value else "失败  ") + label)
	if not value: fails += 1
	return value

func frames(n: int) -> void:
	for i in n: await physics_frame

func run() -> void:
	if DisplayServer.get_name() == "headless":
		print("失败  这个测试要开窗口跑，去掉 --headless")
		quit(1)
		return
	change_scene_to_file("res://场景/主场景.tscn")
	await frames(30)
	root.disable_3d = true
	ui = current_scene.get_node("界面")
	world = ui.travel
	city = world.city
	T = city.tenants
	p = ui.player
	day = world.day_night
	day.running = false
	day.date = 20804      # 星期四
	day.hour = 10.5
	await world.go(true, city.get_node("进城的地方"))
	world.notice.connect(func(words): said = words)
	var want := OS.get_cmdline_user_args()
	if want.is_empty(): want = ["名册", "板楼", "高层", "写字楼", "同楼", "上班", "下班", "下楼", "存档"]
	for k in want:
		match k:
			"名册": roster()
			"板楼", "高层": await flat(k)
			"写字楼": await office()
			"同楼": await together()
			"上班": await commute(true)
			"下班": await commute(false)
			"下楼": await leave("板楼"); await leave("高层")
			"存档": await saves()
	T.clear()
	await frames(3)
	unload_current_scene()
	await frames(5)
	print("楼里测试完成，失败 %d 项" % fails)
	quit(1 if fails else 0)

func put(at: Vector3) -> void:      # 市区坐标
	p.global_position = city.to_global(at)
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()
	city.follow(p.global_position)
	await frames(30)
	p.global_position = city.to_global(at)

func here() -> Vector3: return city.to_local(p.global_position)

## 自己走过去，to 是 frame 的坐标，y 不管
func walk(frame: Node3D, to: Vector2, why: String, seconds := 12.0) -> bool:
	for i in int(seconds * 60):
		var q := frame.to_local(p.global_position)
		var d := to - Folk.flat(q)
		if d.length() < .16:
			p.touch_keys.clear()
			return true
		var dir := frame.global_basis * Vector3(d.x, 0, d.y)
		p.look_to(atan2(-dir.x, -dir.z), 0)
		p.touch_keys[KEY_W] = 1.0
		p.touch_keys[KEY_SHIFT] = 1.0 if d.length() > 1.2 else 0.0
		await physics_frame
	p.touch_keys.clear()
	return check(false, "%s：卡在 %s，要去 %s" % [why, frame.to_local(p.global_position), to])

# ───────── 名册 ─────────
func roster() -> void:
	var t: Dictionary = Folk.around(city, Vector2(300, 700), 800, "towers")[0]
	var r := Folk.roster(city, t)
	var ids := {}
	var walkers := 0
	var bad := 0
	for team in r.staff:
		for w in team:
			ids[w.id] = true
			if w.home.is_empty(): continue
			walkers += 1
			var hh := Folk.household(city, w.home.b, w.home.col, w.home.storey)
			if not hh.people.any(func(q): return q.id == w.id): bad += 1
	check(ids.size() == t.storeys * Folk.DESKS, "每层 %d 张桌子各有各的人，一共 %d 个" % [Folk.DESKS, ids.size()])
	check(walkers > 20 and bad == 0, "%d 个走着上班的，回家都查得到这个人" % walkers)
	var homes := {}
	for team in r.staff:
		for w in team: if w.home: homes[w.home.key] = homes.get(w.home.key, 0) + 1
	check(homes.values().max() <= 2, "一户最多两口子")
	var first := JSON.stringify(r.staff.map(func(team): return team.map(func(w): return [w.name, w.job, w.home.get("key")])))
	Folk._rosters.clear()
	Folk._homes.clear()
	check(first == JSON.stringify(Folk.roster(city, t).staff.map(func(team): return team.map(func(w): return [w.name, w.job, w.home.get("key")]))), "重来一遍还是同一批人")
	var late := 0
	for w in r.staff[3]:
		var sh := Folk.shift(w, 20804)
		if sh.size() != 4 or not (sh[0] < sh[1] and sh[1] < sh[2] and sh[2] < sh[3]) or sh[0] < 6 or sh[3] > 23.9: late += 1
	check(late == 0, "平日人人有班，钟点前后不乱")
	check(r.staff[3].filter(func(w): return Folk.shift(w, 20806).size()).size() < 9, "周末大多不上班")

# ───────── 居民楼 ─────────
func flat(kind: String) -> void:
	var b := {}
	for q in Folk.around(city, Vector2(300, 700), 900, "homes"):
		if q.kind == kind and q.units.size() and q.storeys >= 5:
			b = q
			break
	var col: int = b.units[0]
	var g := Folk.doorstep(b, col)
	await put(Vector3(g.x, .2, g.y))
	if not check(not T.house.is_empty() and T.house.b.at == b.at and T.house.col == col, "%s 走到单元门前，这个单元就能进" % kind): return
	check(city.box_at(b.at).is_empty(), kind + " 原来那坨实心的碰撞收走了")
	var site: Node3D = T.house.site
	var block: Node3D = T.house.block
	var d: float = T.house.plan.d
	var dx: float = (block.entrance().x + block.entrance().y) / 2
	var gate := block.get_node("单元门") as Door
	await walk(site, Vector2(dx, block.deep + 2.2), kind + " 到门口")
	await frames(5)
	gate.toggle()
	await frames(70)
	if not check(await walk(site, Vector2(dx, block.deep - 1.6), kind + " 进单元"), kind + " 走进单元门"): return
	var to := 3
	if kind == "板楼": await climb(site, block, to)
	else:
		var z: float = d + 1.1
		await walk(site, Vector2(-block.h + .1 + block.PASS / 2, z + .4), kind + " 过道")
		await walk(site, Vector2(block.h * .6, z), kind + " 大堂")
		await walk(site, Vector2(block.cw, z), kind + " 电梯口")
		to = 5
		await ride(block.lift, 0, to - 1, func(): return await walk(site, Vector2(block.cw, block.lift.position.z), kind + " 进电梯"))
		await walk(site, Vector2(block.cw, z), kind + " 出电梯")
		await walk(site, Vector2(block.h * .6, z), kind + " 楼道")
	check(absf(site.to_local(p.global_position).y - (to - 1) * block.fh) < .3, "%s 上到 %d 楼" % [kind, to])
	await frames(10)
	if not check(T.house.floor == to and T.house.room != null, "%s %d 楼这户布置出来了" % [kind, to]): return
	print("  ", T.house.hh.address, " ", T.house.hh.people.map(func(q): return q.name + " " + q.job))
	T._knocks[0].use()
	check(said != "", kind + " 敲邻居的门：" + said)
	var room: Node3D = T.house.room
	await walk(room, Vector2(0, d + .8), kind + " 到家门口")
	(room.get_node("家门") as Door).toggle()
	await frames(70)
	check(await walk(room, Vector2(0, d - 1.4), kind + " 进门"), kind + " 走进这户人家")
	day.hour = 20.6
	await frames(60)
	var at_home: Array = T.people.filter(func(q): return q.zone == "家")
	check(at_home.size() > 0, "%s 晚上家里有人：%s" % [kind, at_home.map(func(q): return q.data.name + " " + q.act)])
	for q in at_home: check(absf(q.actor.global_position.y - room.global_position.y) < 1.2 and Folk.flat(q.at).length() < 14, q.data.name + " 待在自己家里")
	if at_home.size():
		T._talk(at_home[0])
		check(said.begins_with(at_home[0].data.name) and p.life.data.neighbors.has(at_home[0].data.id), kind + " 搭话：" + said)
	# 走远，楼变回去
	await put(Vector3(g.x + 260, .5, g.y + 40))
	await frames(40)
	check(T.house.is_empty() or T.house.b.at != b.at, kind + " 走远了单元收起来")
	check(not city.box_at(b.at).is_empty(), kind + " 那栋楼还原，照旧挡人")
	check(T.people.all(func(q): return q.zone != "家"), kind + " 屋里的人也收走了")

func climb(site: Node3D, block: Node3D, to: int) -> void:
	var X: float = block.h - .1
	var a0: float = -X + block.PASS + .05
	var mid := (a0 + X) / 2
	var xa := (a0 + mid) / 2
	var xb := (mid + X) / 2
	var zs: float = block.deep - block.RUN - block.MID - .4
	var zm: float = block.deep - .55
	await walk(site, Vector2(-X + block.PASS / 2, zs), "到楼梯口")
	for n in to - 1:
		for q in [Vector2(xa, zs), Vector2(xa, zm), Vector2(xb, zm), Vector2(xb, zs)]:
			if not await walk(site, q, "上 %d 楼" % (n + 2)): return

func ride(lift: Lift, from: int, to: int, get_in: Callable) -> void:
	(lift.get_node("层门%d/叫梯" % lift.floors[from]) as LiftButton).use()
	for i in 60 * 60:
		if lift.stop == from and not lift.moving and lift._door == 1.0: break
		await physics_frame
	await get_in.call()
	check(lift.inside(), "站进轿厢")
	(lift.get_node("轿厢/按钮%d" % lift.floors[to]) as LiftButton).use()
	for i in 60 * 90:
		if lift.stop == to and not lift.moving and lift._door == 1.0: break
		await physics_frame
	check(lift.stop == to and lift.inside(), "电梯坐到 %d 层" % lift.floors[to])

# ───────── 写字楼 ─────────
func office() -> void:
	# 住宅用例会把钟拨到晚上。单跑和连续跑都按正常上班时间验收。
	day.hour = 10.5
	var t: Dictionary = Folk.around(city, Vector2(508, 1025), 60, "towers")[0]
	var g := Folk.lobby_step(t)
	await put(Vector3(g.x, .2, g.y))
	if not check(T.tower != null and T.tower.info.at == t.at, "走到写字楼门前，大堂就开着"): return
	var o: Node3D = T.tower
	await frames(60)
	check(o._open > .9, "自动门给你开了")
	var passing := [0.0]
	var watch := func(): passing[0] = maxf(passing[0], o.live._pass.max())
	physics_frame.connect(watch)
	check(await walk(o, Vector2(0, -o.hz + 2), "进大堂") and await walk(o, Vector2(.56, -o.hz + 5.5), "闸机前") and await walk(o, Vector2(.56, -3.2), "过闸机"), "走进大堂、过了闸机")
	check(T.people.any(func(q): return q.zone == "岗"), "大堂有保安坐着")
	check(passing[0] > .9, "走到跟前闸机的玻璃翅收开，开了 %.2f" % passing[0])
	await frames(60)
	check(o.live._pass.max() == 0, "人过去又合上")
	await walk(o, Vector2(o.LX, -1.7), "电梯口")
	var n := 3
	await ride(o.lift, 0, o.stop_of(n), func(): return await walk(o, Vector2(o.LX, o.lift.position.z), "进电梯"))
	check(await walk(o, Vector2(o.LX, -2.0), "出电梯") and o.storey == n, "出了电梯就是%s" % Folk.firm(t, n).n)
	await frames(60)
	var staff: Array = T.people.filter(func(q): return q.zone == "司")
	check(staff.size() >= 18, "这层上班的有 %d 个" % staff.size())
	var sunk := staff.filter(func(q): return absf(q.actor.global_position.y - o.global_position.y - o.level(n)) > .6)
	check(sunk.is_empty(), "人都在这层地面上，没陷下去")
	physics_frame.disconnect(watch)
	await lively(o, n, staff)
	var places := {}
	for q in staff: places[q.place] = places.get(q.place, 0) + 1
	check(places.values().max() == 1, "没有两个人坐一张椅子")
	check(await walk(o, Vector2(o.CX + 1.45, -2.0), "往右") and await walk(o, Vector2(o.CX + 1.45, 5.6), "绕到茶水间") and await walk(o, Vector2(0, 5.75), "茶水间"), "从前台走到茶水间")
	day.hour = 12.2
	await frames(80)
	check(T.people.filter(func(q): return q.act == "用餐").size() > 10, "到点吃午饭")
	day.hour = 3.0
	await frames(80)
	check(T.people.is_empty(), "半夜没人")
	day.hour = 10.5
	await walk(o, Vector2(o.CX + 1.45, 5.6), "回去")
	await walk(o, Vector2(o.CX + 1.45, -2.0), "回去")
	await walk(o, Vector2(o.LX, -2.0), "回电梯口")
	await ride(o.lift, o.stop_of(n), 0, func(): return await walk(o, Vector2(o.LX, o.lift.position.z), "进电梯"))
	check(await walk(o, Vector2(o.LX, -3.2), "出电梯") and await walk(o, Vector2(.56, -3.2), "闸机") and await walk(o, Vector2(.56, -o.hz + 5.5), "闸机") and await walk(o, Vector2(0, -o.hz - 3), "出门"), "下楼走回街上")
	await put(Vector3(g.x + 200, .5, g.y))
	await frames(40)
	check((T.tower == null or T.tower.info.at != t.at) and not city.box_at(t.at).is_empty(), "走远了写字楼还原")

# 楼上会动的：屏幕跟着人亮，坐到空工位上，关灯、放卷帘
func lively(o: Node3D, n: int, staff: Array) -> void:
	var live = o.live
	var y: float = o.level(n)
	var seated := staff.filter(func(q): return q.place.begins_with("位") and q.steps.is_empty() and q.ease >= 1 and q.act != "伸懒腰")
	var dark := seated.filter(func(q): return not live.sheets.any(func(s): return s.get("to", 0.0) == 1.0 and Vector2(s.seat.x - o.to_local(q.actor.global_position).x, s.seat.z - o.to_local(q.actor.global_position).z).length() < .7))
	check(seated.size() > 5 and dark.is_empty(), "坐着的 %d 个人屏幕都亮着 %s" % [seated.size(), dark.map(func(q): return q.place)])
	check(live.sheets.any(func(s): return s.get("to", 0.0) == 0.0), "没人的位子屏是黑的")
	var was := here()
	var desk: Dictionary = o.rests.filter(func(q): return q.words == "坐到空工位上")[0]
	check(o._later.is_empty() and o.room.get_children().filter(func(q): return q.name.begins_with("角落")).size() == o._blocks.size() and o._blocks.size() > 0, "分帧搭的都搭完了，%d 处角落" % o._blocks.size())
	check(o.rests.all(func(q): return not Geometry2D.is_point_in_polygon(Vector2(q.out.x, q.out.z), PackedVector2Array([Vector2(-o.CX, 0), Vector2(o.CX, 0), Vector2(o.CX, o.CZ), Vector2(-o.CX, o.CZ)])) and absf(q.out.x) < o.tx and absf(q.out.z) < o.tz), "%d 个空位起身都站在屋里" % o.rests.size())
	p.global_position = o.to_global(desk.out + Vector3(0, y + .1, 0))
	await frames(5)
	live.sit(desk.at + Vector3.UP * y, desk.look, desk.out + Vector3.UP * y)
	await frames(40)
	var mine: Array = live.sheets.filter(func(s): return Vector2(s.seat.x - desk.at.x, s.seat.z - desk.at.z).length() < .1)
	check(p.held and mine.size() > 0 and mine.all(func(s): return s.to == 1.0), "坐到空工位上，跟前的屏亮了")
	check(o.storey == n and T._in_tower(T._you), "坐着还算在这层楼里")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_W
	key.pressed = true
	Input.parse_input_event(key)
	await frames(4)
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	await frames(20)
	check(not p.held and p.sunk == 0 and p.is_on_floor() and absf(o.to_local(p.global_position).y - y) < .1, "迈一步就起身，站在地上")
	p.global_position = city.to_global(was)
	await frames(30)
	live.switch()
	await frames(60)
	check(live.zones.all(func(z): return z.k == 0.0 and not z.lamps[0][0].visible) and live.switch_words() == "开灯", "按开关，灯全灭")
	live.switch()
	await frames(60)
	check(live.zones.all(func(z): return z.k == 1.0), "再按，全亮")
	live.pull(1)
	await frames(180)
	check(live.blinds[1].k == 1.0 and live.pull_words(1) == "收起卷帘" and live.blinds[0].k == 0.0, "放下一面卷帘，别的面不动")
	live.pull(1)

# 过道最窄处有多宽：沿着 x 那条线，每隔一段往两边打射线
func aisle(door: Node3D, x: float) -> float:
	var space := p.get_world_3d().direct_space_state
	var gap := 9.0
	for i in 17:
		for y: float in [.3, .8]:
			var wide := 0.0
			for k: float in [-1.0, 1.0]:
				var from := door.to_global(Vector3(x, y, -1.5 - i * .25))
				var ray := PhysicsRayQueryParameters3D.create(from, from + door.global_basis.x * k * 2.0, 1, [p.get_rid()])
				ray.hit_from_inside = true
				var hit := space.intersect_ray(ray)
				wide += from.distance_to(hit.position) if hit else 2.0
			gap = minf(gap, wide)
	return gap

# 裙楼底下的店铺（沿街内景.gd）和正中的大堂在同一栋楼里，两边都得进得去
func together() -> void:
	var t: Dictionary = Folk.around(city, Vector2(508, 1025), 60, "towers")[0]
	var g := Folk.lobby_step(t)
	await put(Vector3(g.x, .2, g.y))
	await frames(60)
	var o: Node3D = T.tower
	if not check(o != null, "大堂开着"): return
	var shops: Array = city._details.interiors.active.values().filter(func(b): return b.near and Vector2(b.center.x, b.center.z).distance_to(t.at) < .3)
	if not check(shops.size() > 0, "同一栋楼底下开着 %d 家店" % shops.size()): return
	check(not o._podium[0].visible and shops[0].item[3].get_instance_transform(shops[0].item[4]).basis.x.length() < .1, "裙楼没有画重")
	shops.sort_custom(func(a, b): return a.face.origin.distance_to(Vector3(g.x, 0, g.y)) < b.face.origin.distance_to(Vector3(g.x, 0, g.y)))
	var b: Dictionary = shops[0]
	var door := Node3D.new()
	door.transform = b.face
	city.add_child(door)
	await walk(door, Vector2(b.door, 1.6), b.title + " 门口")
	# 店中间可能摆着中岛：从右边过道走到柜台前，绕过去从左边出来，两边都得走得通
	const Extra := preload("res://脚本/店铺添置.gd")
	var art = city._details.interiors.art
	var right: float = Extra.lane(b, 1.0, art.widths)
	var left: float = Extra.lane(b, -1.0, art.widths)
	if Extra.ISLE.has(b.layout):
		for x: float in [right, left]:
			var gap := aisle(door, x)
			check(gap > .7, "%s %s边过道净宽 %.2f 米" % [b.title, "右" if x > 0 else "左", gap])
	check(await walk(door, Vector2(b.door, -.87), b.title + " 进店") and await walk(door, Vector2(right, -1.4), "右边过道口") and await walk(door, Vector2(right, -5.5), "顺着右边过道往里走") and city.in_shop(here()), "走进大堂隔壁的「%s」" % b.title)
	await frames(60)
	check(p.is_on_floor() and T.tower == o, "在店里站得稳，楼也没换")
	check(await walk(door, Vector2(left, -5.5), "绕过中岛") and await walk(door, Vector2(left, -1.4), "左边过道出来"), "绕着中岛转一圈")
	for q in [Vector2(b.door, -.87), Vector2(b.door, 1.6)]: await walk(door, q, "出店")
	check(await walk(o, Vector2(0, -o.hz - 1.6), "大堂门口") and await walk(o, Vector2(0, -o.hz + 3), "进大堂"), "再走进大堂")
	p.global_position = o.to_global(Vector3(0, o.level(3) + .1, -3))
	await frames(40)
	check(p.is_on_floor() and T.tower == o and o._podium[0].visible, "上了楼，底下的店收起来，裙楼自己画")
	await put(Vector3(g.x, .2, g.y))
	await frames(40)
	check(not o._podium[0].visible, "下楼，店又开了")
	var was: Vector3 = b.center
	await put(Vector3(g.x + 150, .5, g.y))
	await frames(60)
	check(T.tower == null or T.tower.info.at != t.at, "走远了写字楼收起来")
	check(b.item[3].get_instance_transform(b.item[4]).basis.x.length() > 1, "裙楼还原")
	check(not city.box_at(Vector2(was.x, was.z)).is_empty(), "照旧挡人")
	door.queue_free()

# ───────── 上下班 ─────────
# 挑一个路最近的，跟在他身后走完全程
func commute(going: bool) -> void:
	var name_ := "上班" if going else "下班"
	var t: Dictionary = Folk.around(city, Vector2(508, 1025), 60, "towers")[0]
	var g := Folk.lobby_step(t)
	await put(Vector3(g.x, .2, g.y))
	for i in 600:
		if T._street: break
		await physics_frame
	var who = null
	var short := INF
	for team in Folk.roster(city, t).staff:
		for w in team:
			if w.home.is_empty() or w.home.storey > 5: continue
			var way: PackedVector2Array = T._way(w)
			if way.size() > 1 and T._length(way) + w.home.storey * 12 < short and T._shift(w).size():
				short = T._length(way) + w.home.storey * 12
				who = w
	if not check(who != null, name_ + " 找到走得通的路"): return
	var sh: Array = T._shift(who)
	print("  %s，%s，住 %s，走 %d 米，%s" % [who.name, who.job, Folk.address(city, who.home.b, who.home.col, who.home.storey), T._length(T._way(who)), sh.map(func(v): return "%d:%02d" % [int(v), int(fmod(v, 1) * 60)])])
	p.set_physics_process(false)
	day.hour = sh[0] - .04 if going else sh[2] - .04
	if going:
		var e := Folk.doorstep(who.home.b, who.home.col)
		await put(Vector3(e.x, .2, e.y))
		T._fill_flat(who.home.storey)
		p.global_position = T.house.site.to_global(Vector3(0, (who.home.storey - 1) * T.house.block.fh + .1, 1.5))
	else: p.global_position = T.tower.to_global(Vector3(0, T.tower.level(who.storey) + .1, -3.5))
	city.follow(p.global_position)
	await frames(40)
	var body = null
	for q in T.people: if q.data.id == who.id: body = q
	if not check(body != null and body.zone == ("家" if going else "司"), name_ + " 出发前人在" + ("家里" if going else "公司")): return
	day.running = true
	Engine.time_scale = 2.0      # 路长，快放一倍；每个物理步子还是六十分之一秒
	var seen := {}
	var slow := 0
	var jump := 0.0
	var last: Vector3 = body.actor.global_position
	var done := false
	for i in 60 * 240:
		await physics_frame
		if not body in T.people:
			print("  人没了：", seen.keys(), " ", body.steps.slice(0, 2), " 层 ", T.house.get("floor"), " ", T.tower.storey if T.tower else null)
			break
		var at: Vector3 = body.actor.global_position
		jump = maxf(jump, at.distance_to(last))
		last = at
		var frame := "街上" if body.frame == T else ("写字楼" if body.frame == T.tower else ("楼道" if not T.house.is_empty() and body.frame == T.house.site else "屋里"))
		seen[frame] = true
		if body.steps.size():
			if body.steps[0][0] == "梯": seen["电梯"] = true
			if T.leading == null and frame != "屋里" and body.zone == "路": T.leading = body
			if day.pace <= Folk.SLOW: slow += 1
		elif body.zone == ("司" if going else "家") and body.ease >= 1:
			done = true
			break
		# 跟着他：平时隔两步，坐电梯就直接到那头等着
		var follow: Vector3 = at + Vector3(0, .1, 0) + body.actor.global_basis.z * 2.2
		if body.steps.size() and body.steps[0][0] == "梯":
			var lift: Lift = T.tower.lift if frame == "写字楼" else T.house.block.lift
			follow = body.frame.to_global(T._hall(lift, body.steps[0][2]) + Vector3(1.2, .1, -.8))
		p.global_position = follow
		if i % 1200 == 1199: print("  %d 秒，%s，在%s，还剩 %d 步 %s，跑了 %d 秒" % [(i + 1) / 60, str(at.round()), frame, body.steps.size(), body.steps.slice(0, 1), Time.get_ticks_msec() / 1000])
	day.running = false
	Engine.time_scale = 1.0
	if not check(done, "%s 从头走到尾，经过 %s" % [name_, seen.keys()]): return
	check(seen.has("街上") and seen.has("写字楼") and seen.has("楼道") and seen.has("电梯"), name_ + " 下楼、走街、坐电梯一样不少")
	check(jump < 1.2, "%s 一路没有瞬移（一步最多 %.2f 米）" % [name_, jump])
	check(slow > 600, name_ + " 跟着走的时候钟走得慢")
	check(day.hour < (sh[1] if going else sh[3]) + .35, "%s 到的时候 %d:%02d，跟班次对得上" % [name_, int(day.hour), int(fmod(day.hour, 1) * 60)])
	if going: check(body.place.length() > 0 and T.tower.spots.has(body.place), "坐到了 %s，在%s" % [body.place, body.act])
	else: check(body.frame == T.house.room, "回到自己家，在" + body.act)

# 住在楼上的人出门：板楼一级级走楼梯，高层坐电梯，脚一直踩在地上
func leave(kind: String) -> void:
	var b := {}
	for q in Folk.around(city, Vector2(300, 700), 900, "homes"):
		if q.kind == kind and q.units.size() and q.storeys >= 5 and not Folk.household(city, q, q.units[0], 4).people.is_empty():
			b = q
			break
	var e := Folk.doorstep(b, b.units[0])
	day.hour = 21.5
	await put(Vector3(e.x, .2, e.y))
	T._fill_flat(4)
	p.set_physics_process(false)
	var site: Node3D = T.house.site
	p.global_position = site.to_global(Vector3(0, 3 * T.house.block.fh + .1, 1.5))
	await frames(40)
	var home: Array = T.people.filter(func(q): return q.zone == "家")
	if not check(home.size() > 0, kind + " 四楼有人在家"): return
	var body = home[0]
	T._depart(body, "外")
	var off := 0.0
	var where := Vector3.ZERO
	var done := false
	for i in 60 * 90:
		await physics_frame
		if not body in T.people: break
		if body.frame == T:
			done = true
			break
		var a: Vector3 = body.actor.global_position
		if body.steps.is_empty() or body.steps[0][0] != "走": continue
		var hit := body.actor.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a + Vector3.UP * .7, a + Vector3.DOWN * 1.5, 1)) as Dictionary
		var gap := absf(a.y - hit.position.y) if hit else 9.0
		if gap > off:
			off = gap
			where = site.to_local(a)
	check(done, kind + " 从四楼家里走到了街上")
	check(off < .2, "%s 脚离地最多 %.2f 米 %s" % [kind, off, where])
	p.set_physics_process(true)

# ───────── 存读档 ─────────
func saves() -> void:
	var t: Dictionary = Folk.around(city, Vector2(508, 1025), 60, "towers")[0]
	var g := Folk.lobby_step(t)
	await put(Vector3(g.x, .2, g.y))
	var o: Node3D = T.tower
	p.global_position = o.to_global(Vector3(0, o.level(6) + .05, -2.6))
	await frames(40)
	check(p.is_on_floor(), "站在写字楼八层")
	var was := here()
	check(Saves.save_game(current_scene, ui.dream, world), "在写字楼里存档")
	await put(Vector3(g.x + 300, .5, g.y))
	check(T.tower == null or T.tower.info.at != t.at, "走远")
	Saves.restore(current_scene, ui.dream, world)
	await frames(60)
	check(here().distance_to(was) < .4 and p.is_on_floor() and T.tower != null and T.tower.storey == 6, "读档还在八层 %s" % (here() - was))
	var b := {}
	for q in Folk.around(city, Vector2(300, 700), 900, "homes"):
		if q.kind == "板楼" and q.units.size() and q.storeys >= 5:
			b = q
			break
	var e := Folk.doorstep(b, b.units[0])
	await put(Vector3(e.x, .2, e.y))
	p.global_position = T.house.site.to_global(Vector3(0, 3 * T.house.block.fh + .1, 2.6))
	await frames(40)
	was = here()
	check(T.house.floor == 4 and p.is_on_floor(), "站在四楼人家屋里")
	check(Saves.save_game(current_scene, ui.dream, world), "在人家里存档")
	await put(Vector3(e.x + 300, .5, e.y))
	Saves.restore(current_scene, ui.dream, world)
	await frames(60)
	check(here().distance_to(was) < .4 and p.is_on_floor() and not T.house.is_empty() and T.house.floor == 4, "读档还在四楼 %s" % (here() - was))
