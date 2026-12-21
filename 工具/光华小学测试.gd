extends SceneTree

var failed := false

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)

func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		quit(2)
		return
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var travel: Travel = current_scene.get_node("远行")
	var school: Area3D = travel.city.get_node("新城区光华小学")
	var hud = current_scene.get_node("界面")
	await travel.go(true,school.get_node("校门口"),school.name)
	await physics_frame
	var here := travel.where()
	check(hud.atlas.places["光华小学"].distance_to(Vector2(here.x,here.z))<0.5,"校门地图定位")
	check(hud._find_zone(travel.player.global_position) == school.name,"校门地名")
	var space := school.get_world_3d().direct_space_state
	var player := travel.player
	for line in [[-57,-6,34,-6],[-57,-6,-57,133],[-31.5,-6,-31.5,-14],[4.5,-6,4.5,-14],[-20,-28,-20,-43],[48,18.5,55,18.5],[48,27.5,55,27.5]]:
		for y in [0.35,1.6]:
			var ray := PhysicsRayQueryParameters3D.create(school.to_global(Vector3(line[0],y,line[1])),school.to_global(Vector3(line[2],y,line[3])),1,[player.get_rid()])
			var hit := space.intersect_ray(ray)
			if not hit.is_empty():
				check(false,"通道 %s 在 %s 遇到 %s"%[line,school.to_local(hit.position),hit.collider.get_path()])
	for line in [[-21,44,-21,50],[-46,11,-55,11],[55,6,62,6]]:
		var ray := PhysicsRayQueryParameters3D.create(school.to_global(Vector3(line[0],1.5,line[1])),school.to_global(Vector3(line[2],1.5,line[3])),1,[player.get_rid()])
		check(not space.intersect_ray(ray).is_empty(),"校界 %s"%[line])
	check(not school.contains_local(Vector3(0,1,55)) and not school.contains_local(Vector3(35,1,-28)),"排除初中与住宅")
	player.set_physics_process(false)
	for x in [-31.5,4.5]:
		await walk(player,school,Vector3(x,0.06,-7),-14)
	for block in [[-15,-12,5],[-20,-40,3]]:
		for level in block[2]-1:
			var y: float = 0.095+level*3.6
			var z: float = block[1]+(-1.4)
			var top: float = block[1]-11
			await walk(player,school,Vector3(block[0],y,z),top)
			check(absf(school.to_local(player.global_position).y-y-3.6)<0.15,"上楼 %s"%level)
			await walk(player,school,Vector3(block[0],y+3.6,top),z)
			check(absf(school.to_local(player.global_position).y-y)<0.15,"下楼 %s"%level)
		await walk(player,school,Vector3(block[0]+4.15,0.095,block[1]-1.5),block[1]-5)
	print("光华小学测试 ", "FAIL" if failed else "PASS")
	player.set_physics_process(true)
	await travel.go(false)
	quit(int(failed))

func walk(player: Player, school: Area3D, start: Vector3, end: float) -> void:
	player.global_position = school.to_global(start)
	player.velocity = Vector3.ZERO
	player.look_to(school.global_rotation.y, 0)
	var direction := signf(start.z-end)
	for i in ceili(absf(start.z-end)*25)+60:
		player.step_move(direction, 0, 0, false, 1.0/60)
		await physics_frame
		if (school.to_local(player.global_position).z-end)*direction<=0:
			return
	check(false, "从 %s 走到 z=%s 受阻于 %s" % [start, end, school.to_local(player.global_position)])
