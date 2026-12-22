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
	var garden: Area3D = travel.city.get_node("星河幼儿园")
	var hud = current_scene.get_node("界面")
	await travel.go(true,garden.get_node("园门口"),garden.name)
	await physics_frame
	var here := travel.where()
	check(hud.atlas.places["星河幼儿园"].distance_to(Vector2(here.x,here.z))<0.5,"园门地图定位")
	check(hud._find_zone(travel.player.global_position) == garden.name,"园门地名")
	var space := garden.get_world_3d().direct_space_state
	for y in [0.35,1.6]:
		for offset in [-0.45,0.0,0.45]:
			var ray := PhysicsRayQueryParameters3D.create(garden.to_global(Vector3(-6,y,offset)),garden.to_global(Vector3(34,y,offset)),1,[travel.player.get_rid()])
			check(space.intersect_ray(ray).is_empty(),"园门与院内通道")
			for x in [8,18,28]:
				ray.from = garden.to_global(Vector3(x+offset,y,0))
				ray.to = garden.to_global(Vector3(x+offset,y,-13))
				check(space.intersect_ray(ray).is_empty(),"教室通道 x=%s"%x)
				ray.to = garden.to_global(Vector3(x+offset,y,-15))
				check(not space.intersect_ray(ray).is_empty(),"教室后墙")
	print("星河幼儿园测试 ", "FAIL" if failed else "PASS")
	quit(int(failed))
