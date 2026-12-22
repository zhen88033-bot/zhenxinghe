extends SceneTree
var failures := 0

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool,what: String) -> void:
	if not ok:
		failures+=1
		push_error(what)

func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		quit(2)
		return
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var travel: Travel = current_scene.get_node("远行")
	var campus: Node3D = travel.city.get_node("星河大学南校区")
	var ui = current_scene.get_node("界面")
	for station_name in ["星河大学南校区","澄光艺术学院"]:
		check(ui.atlas.places.has(station_name) and ui.metro.gates.has(station_name),"地图和地铁共用站名 "+station_name)
	var university_sign := false
	for label: Label3D in campus.find_children("*","Label3D",true,false):
		if label.text.replace(" ","") == "星河大学": university_sign = true
	check(university_sign,"大学校牌使用虚构校名")
	var player := travel.player
	var key := InputEventKey.new()
	key.physical_keycode = KEY_U
	key.pressed = true
	root.push_input(key)
	await create_timer(2.7).timeout
	await physics_frame
	var at := campus.to_local(player.global_position)
	print("北门 ",at)
	check(travel.in_city and at.distance_to(Vector3(0,0,-17))<0.6,"U 键到北门")
	check(ui._find_zone(player.global_position)==campus.name,"北门地名")
	check(ui._find_zone(campus.to_global(Vector3(-650,1,20)))==campus.name,"西院地名")
	var here := travel.where()
	check(ui.atlas.shortcuts["星河大学北门"].distance_to(Vector2(here.x,here.z))<0.5,"地图北门位置")
	var station: Vector3 = campus.to_local(ui.metro.gates["星河大学南校区"].global_position+Vector3(0,1,4))
	print("地铁出口 ",station)
	check(station.distance_to(Vector3(486,1,482))<180,"地铁站靠近东门")
	var space := campus.get_world_3d().direct_space_state
	for pair in [[Vector3(0,1,-17),Vector3(0,1,310),false],[Vector3(505,1,482),Vector3(445,1,482),false],
			[Vector3(0,1,310),Vector3(0,1,346),false],[Vector3(-90,1,487),Vector3(-116,1,487),false],
			[Vector3(0,1,5),Vector3(-60,1,5),false],[station,Vector3(486,1,482),false]]:
		var ray := PhysicsRayQueryParameters3D.create(campus.to_global(pair[0]),campus.to_global(pair[1]))
		ray.exclude = [player.get_rid()]
		var hit := space.intersect_ray(ray)
		check((not hit.is_empty())==pair[2],"通行检查 %s 至 %s，碰撞 %s" % [pair[0],pair[1],hit.get("collider")])
	player.set_physics_process(false)
	for i in 360:
		player.step_move(1,0,0,true,1.0/60)
		await physics_frame
		if campus.to_local(player.global_position).z>12: break
	at = campus.to_local(player.global_position)
	print("进校 ",at)
	check(at.z>12 and absf(at.y-0.14)<0.05 and player.is_on_floor(),"穿过北门并站稳")
	for title in ["卓越楼","图书馆","南区食堂","体育馆"]:
		var hall: Node3D = campus.get_node(title+"内景")
		player.global_position = hall.to_global(Vector3(0,0.1,3))
		player.look_to(hall.global_rotation.y,0)
		player.velocity = Vector3.ZERO
		for direction in [1,-1]:
			for i in 130:
				player.step_move(direction,0,0,true,1.0/60)
				await physics_frame
				if hall.to_local(player.global_position).z*direction < -3: break
			var pos := hall.to_local(player.global_position)
			print(title," 进出 ",pos)
			check(pos.z*direction < -3 and absf(pos.y)<0.12 and player.is_on_floor(),title+"进出门槛")
		var ray := PhysicsRayQueryParameters3D.create(hall.to_global(Vector3(0,1,-3)),hall.to_global(Vector3(0,1,-48)))
		ray.exclude = [player.get_rid()]
		check(not space.intersect_ray(ray).is_empty(),title+"室内有实体阻挡")
	player.set_physics_process(true)
	ui.atlas.set_expanded(true)
	ui.atlas.origin = ui.atlas.places["卓越楼"]
	ui.atlas.zoom = 0.7
	await process_frame
	await process_frame
	ui.atlas.set_expanded(false)
	await travel.go(false)
	check(not travel.in_city,"回村")
	print("南校区测试失败数 ",failures)
	unload_current_scene()
	for i in 20: await process_frame
	quit(int(failures>0))
