extends SceneTree
## 出生的家：随机落在城里已有的楼里，从屋里一路走到单元门外（板楼走楼梯，高层坐电梯，平房和别墅过院子），再搬走看楼还不还原。
## 用法（APPDATA 指向 .godot/test/ 下的空目录，不碰真存档）：
## Godot --headless --fixed-fps 60 --script res://工具/住宅测试.gd -- 板楼
## 后面写 板楼、高层、平房、别墅 只测一类（板楼/0/3 是分三份跑第一份），写 规则 只测抽签和存档；不写全测。去掉 --headless（加 --windowed）会在 .godot/住宅截图/ 存图。
const Home := preload("res://脚本/人生住宅.gd")
const Place := preload("res://脚本/落户.gd")
const Story := preload("res://脚本/人生档案.gd")
const Saves := preload("res://脚本/存档.gd")
var fails := 0
var ui
var life
var p: Player
var world: Travel
var shots := DisplayServer.get_name() != "headless"

func _initialize() -> void:
	OS.set_environment("DREAM_TEST", "1")
	run.call_deferred()

func check(value: bool, label: String) -> void:
	print(("通过  " if value else "失败  ") + label)
	if not value: fails += 1

func frames(n: int) -> void:
	for i in n: await physics_frame

func shot(title: String) -> void:
	if not shots: return
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://.godot/住宅截图")
	root.get_texture().get_image().save_png("res://.godot/住宅截图/%s.png" % title)

func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	for i in 30: await physics_frame
	ui = current_scene.get_node("界面")
	life = ui.life_story
	world = ui.travel
	p = ui.player
	world.day_night.hour = 11.0
	await world.go(true, world.city.get_node("进城的地方"))
	var want := OS.get_cmdline_user_args()
	if want.is_empty(): want = ["规则", "板楼", "高层", "平房", "别墅"]
	if "规则" in want: await rules()
	for kind in Place.KINDS:
		for w in want:
			if w.get_slice("/", 0) != kind: continue
			await visit(kind, int(w.get_slice("/", 1)) if w.contains("/") else 0, int(w.get_slice("/", 2)) if w.contains("/") else 1)
	unload_current_scene()
	await frames(5)
	print("住宅测试完成，失败 %d 项" % fails)
	quit(1 if fails else 0)

func born(seed_value: int) -> Dictionary:
	var st := Story.born(seed_value, world.day_night.date)
	st.last = world.day_night.date - 1
	st.home = Place.pick(world.city, st)
	return st

func move_in(st: Dictionary) -> void:
	p.life.data = load("res://脚本/生存.gd").INITIAL.duplicate(true)
	p.life.data.story = st
	life._restored()
	var spot: Marker3D = world.birth_home.entry
	p.global_position = spot.global_position
	p.velocity = Vector3.ZERO
	world._rebase(world._base_for(world.city.to_local(p.global_position)))
	world.city.follow(p.global_position)
	p.look_to(spot.global_rotation.y, 0)
	await frames(20)

func rules() -> void:
	var where := {}
	var kinds := {}
	var rooms := {}
	var bad := 0
	for i in 400:
		var st := born(i)
		if st.home.is_empty() or not Place.valid(st.home) or not Story.valid(st):
			bad += 1
			continue
		where[Vector2(st.home.x, st.home.z)] = true
		kinds[st.home.kind] = kinds.get(st.home.kind, 0) + 1
		rooms.get_or_add(st.wealth, []).append(st.home.bays)
	check(bad == 0, "400 次投胎都落了户")
	check(where.size() > 390, "落在 %d 栋不同的楼里" % where.size())
	check(kinds.size() == 4, "四种房子都抽得到 %s" % kinds)
	var mean := func(a: Array) -> float: return a.reduce(func(x, y): return x + y, 0) / float(a.size())
	check(mean.call(rooms[2]) > mean.call(rooms[0]) + .8, "宽裕的人家屋子更多")
	check(born(5).home == born(5).home, "同一个种子落在同一户")
	var broken := born(6)
	broken.home.floor = 900
	check(not Story.valid(broken), "乱写的落户记录不认")
	# 存读档：同一户，家门照旧开着；老存档没有落户记录会补抽
	await move_in(born(8))
	var before := world.birth_home.info
	var door := world.birth_home.get_node("家门") as Door
	door.toggle()
	await frames(80)
	check(Saves.save_game(current_scene, ui.dream, world), "家门开着时存档")
	p.life.data.erase("story")
	life._restored()
	check(world.birth_home == null and not ui.atlas.places.has("出生的家"), "自由探索里没有出生的家")
	check(not world.city.box_at(Vector2(before.home.x, before.home.z)).is_empty(), "搬走后那栋楼还原，照旧挡人")
	Saves.restore(current_scene, ui.dream, world)
	await frames(10)
	check(life.at_home() and world.birth_home.info == before and world.birth_home.get_node("家门").is_open, "读档回到同一户，门还开着")
	p.life.data.story.erase("home")
	p.global_position = world.city.to_global(Vector3(-512, .2, -1501))
	life._restored()
	await frames(10)
	check(not life.s.home.is_empty() and life.at_home(), "老存档补抽一户，人从拆掉的小屋挪到新家")
	p.life.data.story.erase("home")
	p.global_position = world.city.to_global(Vector3(300, .2, 300))
	life._restored()
	await frames(10)
	check(not life.s.home.is_empty() and not life.at_home(), "老存档里人在外头的，不挪动")

## 朝家里坐标的一点走过去；y 不管
func walk(to: Vector2, why: String, seconds := 14.0) -> bool:
	var room := world.birth_home
	for i in int(seconds * 60):
		var q := room.to_local(p.global_position)
		var d := to - Vector2(q.x, q.z)
		if d.length() < .16:
			p.touch_keys.clear()
			return true
		var dir := room.global_basis * Vector3(d.x, 0, d.y)
		p.look_to(atan2(-dir.x, -dir.z), 0)
		p.touch_keys[KEY_W] = 1.0
		p.touch_keys[KEY_SHIFT] = 1.0 if d.length() > 1.2 else 0.0
		await physics_frame
	p.touch_keys.clear()
	var at := room.to_local(p.global_position)
	check(false, "%s：卡在 %s，要去 %s" % [why, at, to])
	var shape := CylinderShape3D.new()
	shape.radius = .32
	shape.height = 1.5
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = p.collision_mask
	query.exclude = [p.get_rid()]
	query.transform.origin = p.global_position + Vector3.UP * .95
	for hit in p.get_world_3d().direct_space_state.intersect_shape(query): print("  挡着的：", hit.collider.get_path())
	return false

## 每种家庭各走一户。part、of 把活分给几个进程
func visit(kind: String, part: int, of: int) -> void:
	var families := Place.TASTE.keys().filter(func(f): return Place.TASTE[f][Place.KINDS.find(kind)] >= 15)
	for n in families.size():
		if n % of != part: continue
		for i in range(n * 1000, n * 1000 + 5000):
			if Story.family_of(Story.born(i, world.day_night.date)) != families[n]: continue
			var st := born(i)
			if st.home.kind != kind: continue
			await tour(st, "%s·%s" % [kind, families[n]], n == part)
			break

func tour(st: Dictionary, title: String, full: bool) -> void:
	st.born = world.day_night.date - int(20 * 365.25)  # 大人的个头，过得去小孩也过得去
	st.track = "待业"
	await move_in(st)
	var room := world.birth_home
	var block = room.block
	var d: float = room.plan.d
	print(title, "　", room.plan.address, "　%d ㎡　%d 开间　%d 层" % [room.plan.area, room.plan.home.bays, room.plan.home.floor])
	check(life.at_home() and p.is_on_floor(), title + " 落在自家地上")
	await shot(title + "·客厅")
	p.look_to(room.global_rotation.y + PI, -.05)
	await shot(title + "·门口")
	var h: float = block.h
	# 屋里每间都进得去
	if full or shots:
		await walk(Vector2(-h + .55, 3.98), title + " 去过道")
		if await walk(Vector2(-h - .7, 3.98), title + " 进过道"):
			await shot(title + "·过道")
			var b: Vector2 = room._bay_x(-1)
			if await walk(Vector2(b.y - .63, 3.98), title + " 卧室门口") and await walk(Vector2(b.y - .63, 2.4), title + " 进卧室"):
				p.look_to(room.global_rotation.y + .75, -.25)
				await shot(title + "·卧室")
				check(true, title + " 走进卧室")
				await walk(Vector2(b.y - .63, 3.98), title + " 出卧室")
			await walk(Vector2(-h - .7, 3.98), title + " 回过道")
			await walk(Vector2(-h + .55, 3.98), title + " 回客厅")
		if room.plan.right > 0:
			await walk(Vector2(h - .75, 2.85), title + " 去厨房")
			if await walk(Vector2(h + .62, 2.85), title + " 进厨房"):
				p.look_to(room.global_rotation.y - .5, -.2)
				await shot(title + "·厨房")
				await walk(Vector2(h + .62, 4.3), title + " 进卫生间")
				await walk(Vector2(h + .62, 2.85), title + " 出卫生间")
			await walk(Vector2(h - .75, 2.85), title + " 从厨房回来")
	if room.villa(): await upstairs(room, title)
	await walk(Vector2(0, d - .9), title + " 到门口")
	var door := room.get_node("家门") as Door
	door.toggle()
	await frames(70)
	check(await walk(Vector2(0, d + .75), title + " 出家门"), title + " 走出家门")
	if block.flats():
		check(not life.at_home() and room.indoors(p.global_position), title + " 在楼道里")
		p.look_to(room.global_rotation.y + PI + .5, -.1)
		await shot(title + "·楼道")
		if block.high(): await ride(room, title)
		else: await stairs(room, title, room.plan.home.floor)
		var x: float = (block.entrance().x + block.entrance().y) / 2
		await walk(Vector2(x, block.deep - 1.6), title + " 到单元门")
		p.look_to(room.global_rotation.y + PI, 0)
		await shot(title + "·门厅")
		block.get_node("单元门").toggle()
		await frames(70)
		check(await walk(Vector2(x, block.deep + 2.8), title + " 出单元门"), title + " 走到楼外")
	else:
		await shot(title + "·院子")
		await walk(Vector2(0, block.gate.position.z - 2.8), title + " 过院子")
		block.get_node("院门").toggle()
		await frames(70)
		check(await walk(Vector2(0, block.gate.position.z), title + " 出院门"), title + " 走出院门")
	check(p.is_on_floor() and absf(world.city.to_local(p.global_position).y) < .6, title + " 站在外头地上")
	if shots:
		var home_at: Vector3 = room.block.gate.global_position
		p.global_position = room.block.to_global(room.block.gate.position + Vector3(6, .2, 9 if block.flats() else 6))
		await frames(10)
		var to: Vector3 = room.block.to_global(Vector3(0, 3 if not block.flats() else 7, 5)) - p.eye()
		p.look_to(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
		await shot(title + "·外观")
		p.global_position = room.block.to_global(Vector3(3, 1, -12))
		await frames(10)
		to = room.global_position + Vector3.UP * 1.5 - p.eye()
		p.look_to(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
		await shot(title + "·背面")

func stairs(room: Node3D, title: String, from: int) -> void:
	var b = room.block
	var X: float = b.h - .1
	var a0: float = -X + b.PASS + .05
	var mid := (a0 + X) / 2
	var xa := (a0 + mid) / 2
	var xb := (mid + X) / 2
	var zs: float = b.deep - b.RUN - b.MID - .4
	var zm: float = b.deep - .55
	var ok := true
	for n in range(from, 1, -1):
		for q in [Vector2(xb, zs), Vector2(xb, zm), Vector2(xa, zm), Vector2(xa, zs)]:
			if ok: ok = await walk(q, "%s 下 %d 层楼梯" % [title, n])
	var y: float = b.to_local(p.global_position).y
	check(ok and absf(y) < .3, "%s 走楼梯从 %d 层下到一层" % [title, from])
	if ok and from > 1:  # 再上一层，别只会下
		for q in [Vector2(xa, zs), Vector2(xa, zm), Vector2(xb, zm), Vector2(xb, zs)]:
			if ok: ok = await walk(q, title + " 上楼")
		check(ok and absf(b.to_local(p.global_position).y - b.fh) < .3, title + " 走楼梯上到二层")
		await shot(title + "·楼梯")
		for q in [Vector2(xb, zs), Vector2(xb, zm), Vector2(xa, zm), Vector2(xa, zs)]:
			if ok: ok = await walk(q, title + " 再下来")
	await walk(Vector2(-X + b.PASS / 2, zs), title + " 到过道")

func ride(room: Node3D, title: String) -> void:
	var b = room.block
	var lift: Lift = b.lift
	var z: float = room.plan.d + 1.1
	await walk(Vector2(b.h * .6, z), title + " 出楼梯间")
	await walk(Vector2(b.cw, z), title + " 到电梯口")
	p.look_to(room.global_rotation.y + PI, 0)
	var home: int = room.plan.home.floor - 1
	(lift.get_node("层门%d/叫梯" % (home + 1)) as LiftButton).use()
	for i in 60 * 60:
		if lift.stop == home and not lift.moving and lift._door == 1.0: break
		await physics_frame
	check(lift.stop == home and lift._door == 1.0, title + " 电梯来到 %d 层" % (home + 1))
	await shot(title + "·电梯厅")
	await walk(Vector2(b.cw, lift.position.z), title + " 进电梯")
	check(lift.inside(), title + " 站进轿厢")
	p.look_to(room.global_rotation.y - .75, -.2)
	await shot(title + "·轿厢")
	(lift.get_node("轿厢/按钮1") as LiftButton).use()
	for i in 60 * 60:
		if lift.stop == 0 and not lift.moving and lift._door == 1.0: break
		await physics_frame
	check(lift.stop == 0 and lift.inside() and absf(b.to_local(p.global_position).y) < .3, title + " 坐到一层")
	await walk(Vector2(b.cw, z), title + " 出电梯")
	await walk(Vector2(b.h * .6, z), title + " 到大堂")
	await walk(Vector2(-b.h + .1 + b.PASS / 2, z + .4), title + " 去过道")

func upstairs(room: Node3D, title: String) -> void:
	var h: float = room.block.h
	var d: float = room.plan.d
	await walk(Vector2(-h + .55, 3.98), title + " 去楼梯")
	await walk(Vector2(-h - .5, 4.1), title + " 楼梯前")
	await walk(Vector2(-h - .5, d - .52), title + " 楼梯口")
	var ok := await walk(Vector2(-h - 5.75, d - .52), title + " 上二楼")
	check(ok and room.to_local(p.global_position).y > 2.7, title + " 上了二楼")
	await walk(Vector2(-h - 5.75, 3.9), title + " 二楼起居厅")
	p.look_to(room.global_rotation.y - PI / 2 + .3, -.15)
	await shot(title + "·二楼")
	await walk(Vector2(-h - 5.75, d - .52), title + " 回楼梯")
	await walk(Vector2(-h - .5, d - .52), title + " 下楼")
	await walk(Vector2(-h - .5, 4.1), title + " 下来了")
	await walk(Vector2(-h + .55, 3.98), title + " 回客厅")
