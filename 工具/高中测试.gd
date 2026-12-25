extends SceneTree
## 星河高级中学院子里的东西：该亮的亮、该动的动，路通、长椅坐得下、同名节点没被改名。
## APPDATA 指向 .godot/test/roaming 后，用 --headless --fixed-fps 60 运行。教室、场馆进出另见 附中测试.gd、附中内景测试.gd。
var failures := 0
var school: Node3D
var player: Player
var travel: Travel

func _initialize() -> void:
	OS.set_environment("DREAM_TEST", "1")
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error(what)

func wait(frames: int) -> void:
	for i in frames: await physics_frame

func put(at: Vector3) -> void:
	player.global_position = school.to_global(at)
	player.velocity = Vector3.ZERO

func run() -> void:
	if not OS.get_user_data_dir().replace("\\", "/").contains("/.godot/test/"):
		quit(2)
		return
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	travel = current_scene.get_node("远行")
	player = travel.player
	player.set_physics_process(false)
	school = travel.city.get_node("星河高级中学")
	travel.arrange(true)
	var day := travel.day_night
	day.running = false
	day.date = day.day_of(2026, 9, 8)
	var life = school.get_node("动静")
	# 白天：国旗升着，吊扇转，喷泉喷，有人散步
	day.hour = 10.0
	put(Vector3(214, 0.1, 150))
	await wait(420)
	check(life._fans.size() >= 100, "教室吊扇 %d" % life._fans.size())
	check(life._windows.size() >= 85, "夜窗、夜廊 %d" % life._windows.size())
	check(life._windows.filter(func(q): return q[0].visible).is_empty(), "白天不亮夜窗")
	check(life._flag.visible and life._flag.position.y > 10, "国旗升到顶")
	check(life._jets.all(func(p): return p.emitting), "喷泉开着")
	check(life.strollers.size() == 6, "散步的同学 %d" % life.strollers.size())
	var was: Array = life.strollers.map(func(q): return q.node.position)
	await wait(120)
	for i in was.size(): check(life.strollers[i].node.position.distance_to(was[i]) > 0.4 or life.strollers[i].node.position.distance_to(Vector3(214, 0.1, 150)) < 2, "散步的同学 %d 在走" % i)
	# 散步的路上没有东西挡着
	var space := school.get_world_3d().direct_space_state
	for path: Array in life.STROLL:
		for i in path.size():
			var ray := PhysicsRayQueryParameters3D.create(school.to_global(path[i]+Vector3.UP), school.to_global(path[(i+1)%path.size()]+Vector3.UP), 1)
			ray.exclude = [player.get_rid()]
			check(space.intersect_ray(ray).is_empty(), "散步路线 %s 第 %d 段挡住了" % [path[0], i])
	# 学生上学走的中轴
	for x: float in [217.0, 218.0, 219.0]:
		var ray := PhysicsRayQueryParameters3D.create(school.to_global(Vector3(x, 0.5, -14)), school.to_global(Vector3(x, 0.5, 60)), 1)
		ray.exclude = [player.get_rid()]
		check(space.intersect_ray(ray).is_empty(), "中轴 x=%s 空着" % x)
	# 每把椅子前面站得下人
	var ball := SphereShape3D.new()
	ball.radius = 0.22
	for q in school.moving.seats:
		var probe := PhysicsShapeQueryParameters3D.new()
		probe.shape = ball
		probe.collision_mask = 1
		probe.transform.origin = school.to_global(q[0]+q[1]*0.8+Vector3.UP*0.6)
		probe.exclude = [player.get_rid()]
		check(space.intersect_shape(probe, 1).is_empty(), "座位 %s 前面挡住了" % q[0])
	# 树、灯没有长在一起
	for q in school.moving.lamps:
		for r in school.moving.seats: check(Vector2(q.x-r[0].x, q.z-r[0].z).length() > 0.9, "灯 %s 和座位太近" % q)
	# 中午：食堂有师傅、冒热气
	day.hour = 12.0
	put(Vector3(300, 0.1, 262))
	await wait(200)
	check(life.cooks.size() == 4 and life._steam.visible, "开饭了 %d" % life.cooks.size())
	# 整点敲钟
	day.hour = 12.99
	await wait(60)
	day.hour = 13.01
	await wait(40)
	check(life._struck == 13, "十三点敲钟")
	# 晚上：窗亮、操场灯亮、国旗降下
	day.hour = 20.2
	put(Vector3(206, 0.1, 14))
	await wait(80)
	var lit: int = life._windows.filter(func(q): return q[0].visible).size()
	check(lit > 30, "晚自习亮着的窗 %d" % lit)
	check(life._floods.all(func(l): return l.visible) and not life._flag.visible, "操场灯亮、国旗降了")
	day.hour = 23.5
	await wait(80)
	check(life._windows.all(func(q): return not q[0].visible), "夜深熄灯")
	check(life._rooms_lit.all(func(q): return not q[0].visible or not q[0].get_meta("indoor", false)), "屋里灯也关了")
	print("星河高级中学院子测试失败数 ", failures)
	unload_current_scene()
	await wait(20)
	quit(int(failures > 0))
