extends SceneTree
const Park = preload("res://脚本/游乐园.gd")
func _initialize():
	if OS.get_environment("DREAM_TEST")!="1":
		quit(2)
		return
	run.call_deferred()
func run():
	var out := "res://.godot/云台/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var scene = Node3D.new()
	root.add_child(scene)
	var plaza = Node3D.new()
	plaza.name = "星华广场实景"
	scene.add_child(plaza)
	var park = Park.new()
	scene.add_child(park)
	park.build()
	var env = WorldEnvironment.new()
	scene.add_child(env)
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("93ccff")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("c6daff")
	env.environment.ambient_light_energy = 0.62
	var sun = DirectionalLight3D.new()
	scene.add_child(sun)
	sun.rotation_degrees = Vector3(-52,-38,0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 130
	var cam = Camera3D.new()
	scene.add_child(cam)
	# 单独运行正式园区，避开软件渲染整座城市的内存峰值。首张固定静态机位。
	var travel := Travel.new()
	travel.player = load("res://场景/玩家.tscn").instantiate()
	scene.add_child(travel.player)
	travel.player.set_physics_process(false)
	travel.player.position = Vector3(-47,4.2,-22)
	cam.current = true
	travel.day_night = DayNight.new()
	travel.day_night.hour = 14
	travel.day_night.date = DayNight.day_of(2026,6,20)
	travel.day_night.climate = Vector4.ZERO
	park.link(travel)
	park.set_physics_process(false)
	for q in [["云台",Vector3(-38,43,28),Vector3(-38,3,-28)],["园内",Vector3(-47,7,-22),Vector3(-39,7,-40)],["亲子",Vector3(-33,6.3,-33),Vector3(-38,5.5,-39)],["夜景",Vector3(-22,11,-21),Vector3(-41,7,-41)]]:
		if q[0]=="园内":
			park._hours()
			for i in 1400:
				for ride in park.rides: ride.tick(0.1,true)
				park.crowd.tick(0.1,q[1])
				park.deck.visitors.tick(0.1,q[1])
				if park.deck.visitors.groups[0].state=="乘坐" and park.deck.games[1].running and park.deck.games[1].timer>4: break
		if q[0]=="夜景":
			travel.day_night.hour = 20
			park._hours()
			env.environment.background_color = Color("192950")
			env.environment.ambient_light_energy = 0.27
			sun.light_energy = 0.13
		cam.look_at_from_position(q[1],q[2])
		for i in 4: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(out+q[0]+".jpg",0.95)
	travel.player.free()
	travel.day_night.free()
	travel.free()
	quit()
