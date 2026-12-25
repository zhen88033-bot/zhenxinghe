extends SceneTree
## 写字楼二层（塔楼头一层）正好坐在裙楼屋顶上，屋顶的机房、水箱、冷却塔、通风帽不能戳进办公室。
## 全城的写字楼一栋栋打开来量，再拍两栋的二层。要开窗口跑，先设 DREAM_TEST=1、APPDATA 指到空目录：
##   godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/写字楼二层测试.gd -- 改后 [拍 | 量 第几份 共几份]
## 几份可以同时跑；后头什么都不写就全量一遍再拍。图存到 .godot/写字楼二层/<第一个参数>/
const Folk := preload("res://脚本/户籍.gd")
const PROPS := {"冷却塔": 1.36, "通风帽": .23}      # 零件 -> 半宽
var fails := 0

func _initialize() -> void:
	OS.set_environment("DREAM_TEST", "1")
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	run.call_deferred()

func check(value: bool, label: String) -> void:
	print(("通过  " if value else "失败  ") + label)
	if not value: fails += 1

# 照 楼房.gdshader 的 massing() 抄的：商铺裙楼（种类 2）屋顶上的体块占哪块地，俯视
func plot(part: int, n: int, S: Vector3) -> Rect2:
	var c := Vector2.ZERO
	var e := Vector2.ZERO
	if part == 3:
		e = [Vector2(4, minf(5, S.z * .5)), Vector2(2.6, 1.8), Vector2(5, .9)][n]
		c = Vector2([-.3, .1, .32][n] * S.x, [-.15, .12, .12][n] * S.z)
	elif part == 4:
		e = Vector2(1.5, 1.5)
		c = Vector2((n - 1.5) * S.x * .24 + 2.6, S.z * .2)
	elif part == 1:
		var s := 1.0 if n % 2 == 0 else -1.0
		e = Vector2(S.x - .04, .2) if n < 2 else Vector2(.2, S.z - .44)
		c = Vector2(0, s * (S.z / 2 - .12)) if n < 2 else Vector2(s * (S.x / 2 - .12), 0)
	return Rect2(c - e / 2, e)

# 裙楼朝上的面有没有伸进塔楼的地面，foot 是塔楼里皮占裙楼的几分之几
func roofed(mesh: Mesh, foot: Vector2) -> bool:
	var a := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] else PackedInt32Array(range(points.size()))
	for i in range(0, idx.size(), 3):
		if a[Mesh.ARRAY_NORMAL][idx[i]].y < .5: continue
		for x in 9: for z in 9:
			if Geometry2D.point_is_inside_triangle(Vector2(x - 4, z - 4) / 8.02 * foot, Folk.flat(points[idx[i]]), Folk.flat(points[idx[i + 1]]), Folk.flat(points[idx[i + 2]])): return true
	return false

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := "res://.godot/写字楼二层/%s/" % (args[0] if args.size() else "改后")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	change_scene_to_file("res://场景/主场景.tscn")
	for i in 20: await physics_frame
	var ui = current_scene.get_node("界面")
	var world: Travel = ui.travel
	var p: Player = ui.player
	ui.hide()
	var cam := Camera3D.new()
	current_scene.add_child(cam)
	cam.fov = 78
	cam.far = 9000
	var day: DayNight = world.day_night
	day.running = false
	day.set_season(1)
	day.preview = 2
	day.date = 20804
	day.hour = 10.5
	world.arrange(true)
	p.set_physics_process(false)
	var city := world.city
	var all := Folk.around(city, Vector2.ZERO, 6000, "towers")
	print("全城写字楼 ", all.size(), " 栋")
	check(all.size() > 0, "找得到写字楼")
	var bad := []
	var kept := 0
	var opened := 0
	var shoot := args.size() < 2 or args[1] == "拍"
	var share := 0 if args.size() < 3 else int(args[2])
	var parts := 1 if args.size() < 4 else int(args[3])
	var due := 0
	var covered := 0
	for j in all.size():
		if j % parts != share or args.size() == 2 and shoot: continue
		var t: Dictionary = all[j]
		due += 1
		var gate := Folk.lobby_step(t)
		var at := city.to_global(Vector3(gate.x, .2, gate.y))
		p.global_position = at
		p.velocity = Vector3.ZERO
		city.follow(at)
		for i in 60:
			await physics_frame
			if i > 8 and city.tenants.tower and city.tenants.tower.info.at.distance_to(t.at) < .3: break
		var o: Node3D = city.tenants.tower
		if o == null or o.info.at.distance_to(t.at) > .3:
			print("  没打开 ", t.at, " 开着 ", o.info.at if o else null, " 拒过 ", city.tenants._denied.has(t.at))
			continue
		opened += 1
		var foot := Rect2(-t.high.size.x / 2, -t.high.size.z / 2, t.high.size.x, t.high.size.z)
		var seen := {}
		var a: Array = o._podium[1].multimesh.mesh.surface_get_arrays(0)
		for uv: Vector2 in a[Mesh.ARRAY_TEX_UV2]: seen[Vector2i(uv.round())] = true
		var hits := []
		for k: Vector2i in seen:
			if k.x not in [1, 3, 4]: continue
			if plot(k.x, k.y, t.low.size).intersects(foot): hits.append("部件%d-%d" % [k.x, k.y])
			elif k.x > 1: kept += 1
		var back: Transform3D = o.global_transform.affine_inverse()
		for cell in city._details.live.values():
			if not cell: continue
			for key: String in PROPS:
				var mi: MultiMeshInstance3D = cell.get_node_or_null(key)
				if mi == null: continue
				for i in mi.multimesh.instance_count:
					var q: Vector3 = back * (mi.global_transform * mi.multimesh.get_instance_transform(i).origin)
					if absf(q.y - o.base) < .5 and foot.grow(PROPS[key]).has_point(Vector2(q.x, q.z)): hits.append(key)
		if hits: bad.append([t, hits])
		if roofed(o._podium[0].multimesh.mesh, Vector2(o.tx * 2, o.tz * 2) / Vector2(t.low.size.x, t.low.size.z)): covered += 1
	print("开着量过 ", opened, " 栋，屋顶上留着的体块 ", kept, " 个")
	check(opened == due, "该量的 %d 栋都打开量过" % due)
	check(covered == 0, "裙楼屋面没有盖在二层地毯上（盖着的有 %d 栋）" % covered)
	for q in bad.slice(0, 6): print("  ", Folk.tower_name(city, q[0]), " ", q[0].at, " ", q[1])
	check(bad.is_empty(), "屋顶的东西没有戳进二层（戳进去的有 %d 栋）" % bad.size())
	# 拍两栋：离星华广场近的、楼最大的
	all.sort_custom(func(x, y): return x.high.size.x * x.high.size.z > y.high.size.x * y.high.size.z)
	for j in 2:
		if not shoot: break
		var t: Dictionary = all[j * (all.size() / 3)]
		var gate := Folk.lobby_step(t)
		p.global_position = city.to_global(Vector3(gate.x, .2, gate.y))
		city.follow(p.global_position)
		for i in 60: await physics_frame
		var o: Node3D = city.tenants.tower
		var g := o.global_transform
		var y: float = o.level(0)
		print("拍 ", Folk.tower_name(city, t), " 塔楼 ", t.high.size, " 裙楼 ", t.low.size)
		p.global_position = g * Vector3(0, y + .1, -2)
		city.follow(p.global_position)
		for i in 60: await physics_frame
		var X: float = o.tx
		var Z: float = o.tz
		for v in [["右前", Vector3(4.2, 1.7, -Z + 1), Vector3(X - 2, .9, Z - 2)], ["右后", Vector3(X - .8, 1.9, Z - 3), Vector3(3, .8, -3)], ["左前", Vector3(-4.2, 1.7, 3.6), Vector3(-X + 2, .9, -Z + 2)], ["左后", Vector3(-X + .8, 1.9, -Z + 1), Vector3(-3.5, .8, 3)], ["屋顶", Vector3(-X - 12, 9, -Z - 12), Vector3(0, 0, 0)]]:
			cam.look_at_from_position(g * (v[1] + Vector3.UP * y), g * (v[2] + Vector3.UP * y))
			cam.current = true
			for i in 14: await physics_frame
			for i in 6: await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out + "%d%s.png" % [j, v[0]])
	print("完成，失败 %d" % fails)
	unload_current_scene()
	await create_timer(.2).timeout
	quit(1 if fails else 0)
