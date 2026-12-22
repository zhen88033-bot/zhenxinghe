extends SceneTree
## APPDATA 指向 .godot/test/roaming 后，用 --headless --fixed-fps 60 运行。
var failures := 0

func _initialize() -> void:
	OS.set_environment("DREAM_TEST", "1")
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error(what)

func run() -> void:
	if not OS.get_user_data_dir().replace("\\", "/").contains("/.godot/test/"):
		quit(2)
		return
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var travel: Travel = current_scene.get_node("远行")
	var school: Area3D = travel.city.get_node("星河高级中学")
	var player := travel.player
	var atlas = current_scene.get_node("界面").atlas
	atlas.update_map(1,true)
	atlas._action("星河高级中学")
	check(atlas.destination == "星河高级中学" and atlas.path.size()>100, "从村里导航到星河高级中学")
	atlas.clear()
	var start := player.global_position
	var key := InputEventKey.new()
	key.physical_keycode = KEY_B
	key.pressed = true
	travel._unhandled_key_input(key)
	await create_timer(2.6).timeout
	await physics_frame
	var local := school.to_local(player.global_position)
	check(travel.in_city and local.distance_to(Vector3(218, 0, -14)) < 0.5, "B 键落在校门外 %s" % local)
	check(current_scene.get_node("界面")._find_zone(player.global_position) == school.name, "校门显示地名")
	var here := travel.where()
	check(atlas.shortcuts["星河高级中学"].distance_to(Vector2(here.x, here.z)) < 0.5, "地图上的星河高级中学就在校门口")
	check(school.has_node("教学楼/5层") and school.has_node("南教学楼/5层"), "两栋楼已生成")
	var space := school.get_world_3d().direct_space_state
	for floor_index in 5:
		var y := floor_index*3.6+1.5
		var ray := PhysicsRayQueryParameters3D.create(school.to_global(Vector3(218,y,76)),school.to_global(Vector3(218,y,78)))
		check(space.intersect_ray(ray).is_empty() == (floor_index < 2), "正面只在一二层开门")
	player.set_physics_process(false)
	await walk(player, school, Vector3(218, 0.2, -14), 80)
	check(school.to_local(player.global_position).y > 3.5, "沿正门台阶上二楼")
	await walk(player, school, Vector3(218, 3.8, 80), 63)
	await walk(player, school, Vector3(220, 0.2, 186), 177)
	await walk(player, school, Vector3(54, 0.2, 110), 150)
	player.set_physics_process(true)
	await travel.go(false)
	check(not travel.in_city and player.global_position.distance_to(start) < 0.6, "回到村里原处")
	print("星河高级中学测试失败数 ", failures)
	unload_current_scene()
	for i in 30: await process_frame
	quit(int(failures > 0))


func walk(player: Player, school: Area3D, start: Vector3, end: float) -> void:
	player.global_position = school.to_global(start)
	player.velocity = Vector3.ZERO
	player.look_to(school.global_rotation.y, 0)
	var direction := signf(start.z-end)
	for i in 2500:
		player.step_move(direction, 0, 0, false, 1.0/60)
		await physics_frame
		if (school.to_local(player.global_position).z-end)*direction<=0:
			return
	check(false, "从 %s 走到 z=%s 受阻于 %s" % [start, end, school.to_local(player.global_position)])
