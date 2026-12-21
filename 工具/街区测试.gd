extends SceneTree
var failed := false

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool,title: String) -> void:
	if not ok:
		failed = true
		push_error(title)

func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame  # 等手机和车辆完成初始化，再切换到市区
	var hud = current_scene.get_node("界面")
	var t: Travel = hud.travel
	t.arrange(true)
	t.day_night.hour = 12
	var c := t.city
	t.player.global_position = c.get_node("进城的地方").global_position
	await physics_frame
	await physics_frame
	check(c.get_node("地标/新华广场").position.x<0,"广场位于路口西南")
	var space := c.get_world_3d().direct_space_state
	for key in preload("res://脚本/街区.gd").DEST:
		var p: Vector2 = preload("res://脚本/街区.gd").DEST[key]
		var v := c.to_global(Vector3(p.x,0,p.y))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(v+Vector3.UP*500,v+Vector3.DOWN))
		print(key," ",hit.get("position")," ",hit.get("collider"))
		check(not hit.is_empty() and (hit.position.y>150 if key=="大青山观景台" else hit.position.y<1.0),key+" 落点")
	for hall in ["呼和浩特站候车厅","呼和浩特东站候车厅"]:
		var n: Node3D = c.get_node(hall)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(n.to_global(Vector3(0,1,95)),n.to_global(Vector3(0,1,-60))))
		check(hit.is_empty(),hall+" 到站台")
	for gate in ["通道西口","通道东口"]:
		var n = c.get_node(gate)
		n.use()
		check(t.player.global_position.distance_to(n.other.global_position)<4,"过街")
	if DisplayServer.get_name()!="headless":
		hud.hide()
		var cam := Camera3D.new()
		c.add_child(cam)
		cam.far = 5000
		cam.make_current()
		for row in [["商圈",Vector3(-135,250,-165),Vector3(36,12,424)],["老街",Vector3(-1245,4,2519),Vector3(-1349,3,2536)],["东站",Vector3(8280,85,-2930),Vector3(8237,15,-3178)],["大青山",Vector3(-2500,380,-7600),Vector3(-2500,150,-9000)]]:
			cam.position = row[1]
			cam.look_at(c.to_global(row[2]))
			for i in 6: await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.godot/ref/"+row[0]+".png")
	print("街区测试 ",not failed)
	quit(int(failed))
