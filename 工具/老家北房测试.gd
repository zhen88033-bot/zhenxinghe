extends SceneTree
## APPDATA 和 LOCALAPPDATA 指向项目 .godot/test，用 --headless --fixed-fps 60 运行。
var player: Player
var east: Node3D
var failures := 0

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func route(points: Array, y := 0.2) -> void:
	for i in range(1,points.size()):
		var a := east.to_global(Vector3(points[i-1][0],y,points[i-1][1]))
		var b := east.to_global(Vector3(points[i][0],y,points[i][1]))
		var hit := KinematicCollision3D.new()
		if player.test_move(Transform3D(east.global_basis,a),b-a,hit):
			failures += 1
			push_error("%s 至 %s 被 %s 挡住" % [points[i-1],points[i],hit.get_collider().get_path()])

func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	east = current_scene.get_node("东院")
	player = current_scene.get_node("玩家")
	player.set_physics_process(false)
	for path in ["东间/东间屋门","铁栅门"]:
		var door := east.get_node(path) as Door
		if not door.is_open: door.toggle()
	for i in 50: await physics_frame
	route([[6.5,-7],[6.5,-11],[1.8,-11],[1.8,-10.8]])
	var pantry := east.get_node("北房与东院/后洞洞门") as Door
	var start := east.to_global(Vector3(5.3,0.2,-12.88))
	var hit := KinematicCollision3D.new()
	if not player.test_move(Transform3D(east.global_basis,start),east.global_basis*Vector3.LEFT*1.6,hit) or hit.get_collider()!=pantry:
		failures += 1
		push_error("后洞洞关门碰撞异常")
	pantry.toggle()
	for i in 48: await physics_frame
	route([[6.5,-11],[6.5,-12.88],[4.45,-12.88],[1.3,-12.88],[6.94,-12.88]])
	route([[6.5,-11],[10.5,-11],[10.5,-11.59]])
	route([[13.35,-7],[13.35,-10.79],[16.43,-10.79]])
	for x in [12.99,14.69,16.43]:
		route([[x,-10.79],[x,-12.74]])
	route([[9.6,6],[9.6,-5.7],[6.5,-5.7],[6.5,-7]])
	route([[9.6,6],[9.6,8.3],[-4,8.3],[-4,5]],0.06)
	var pillow := east.to_local(current_scene.get_node("星河枕").global_position)
	var query := PhysicsRayQueryParameters3D.create(east.to_global(pillow+Vector3.UP*0.31),east.to_global(pillow-Vector3.UP*0.1),1)
	var support := east.get_world_3d().direct_space_state.intersect_ray(query)
	if support.is_empty() or absf(support.position.y-pillow.y)>0.01:
		failures += 1
		push_error("枕头没有贴在铺面上")
	unload_current_scene()
	await process_frame
	if not failures: print("老家北房通行和枕头位置测试通过")
	quit(1 if failures else 0)
