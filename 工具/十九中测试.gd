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
	var school: Area3D = travel.city.get_node("呼和浩特市第十九中学")
	var player := travel.player
	var start := player.global_position
	var key := InputEventKey.new()
	key.physical_keycode = KEY_K
	key.pressed = true
	travel._unhandled_key_input(key)
	await create_timer(2.6).timeout
	await physics_frame
	var local := school.to_local(player.global_position)
	check(travel.in_city and local.distance_to(Vector3(0, 0, 15)) < 0.5, "K 键落在校门外 %s" % local)
	check(current_scene.get_node("界面")._find_zone(player.global_position) == school.name, "校门显示地名")
	var atlas = current_scene.get_node("界面").atlas
	var here := travel.where()
	check(atlas.shortcuts["十九中"].distance_to(Vector2(here.x, here.z)) < 0.5, "地图上的十九中就在校门口")
	var space := school.get_world_3d().direct_space_state
	for x in [0, -7, 7]:
		var ray := PhysicsRayQueryParameters3D.create(school.to_global(Vector3(x, 1, 14)), school.to_global(Vector3(x, 1, -65)))
		ray.exclude = [player.get_rid()]
		var hit := space.intersect_ray(ray)
		var z := school.to_local(hit.position).z if not hit.is_empty() else -999.0
		check(absf(z - (-59.0 if x == 0 else -3.0)) < 0.5, "穿楼门洞与教学楼 x=%s z=%s" % [x, z])
	for x in range(-15, 47, 4):
		var ray := PhysicsRayQueryParameters3D.create(school.to_global(Vector3(x, 1, -149)), school.to_global(Vector3(x, 1, -295)))
		check(space.intersect_ray(ray).is_empty(), "跑道无旧楼碰撞 x=%s" % x)
	var passage := PhysicsRayQueryParameters3D.create(school.to_global(Vector3(-27, 1, -30)), school.to_global(Vector3(-27, 1, -150)))
	check(space.intersect_ray(passage).is_empty(), "前院到运动场的西侧通道")
	check(current_scene.get_node("界面")._find_zone(school.to_global(Vector3(15, 1, -221))) == school.name, "操场显示校名")
	player.set_physics_process(false)
	for i in 420:
		player.step_move(1, 0, 0, true, 1.0 / 60)
		await physics_frame
	check(school.to_local(player.global_position).z < -18, "跑过校门 %s" % school.to_local(player.global_position))
	player.set_physics_process(true)
	await travel.go(false)
	check(not travel.in_city and player.global_position.distance_to(start) < 0.6, "回到村里原处")
	print("十九中测试失败数 ", failures)
	unload_current_scene()
	for i in 30: await process_frame
	quit(int(failures > 0))
