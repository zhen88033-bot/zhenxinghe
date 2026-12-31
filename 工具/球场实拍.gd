extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var yard := preload("res://脚本/附中院子.gd").new()
	root.add_child(yard)
	var s := Shaper.new(1960)
	s.solid_box(3,-0.1,0,321,0.055,229,Shaper.SLAB,yard.PAVING)
	yard._sports(s)
	yard._courtyard(s)
	yard.add_child(s.build("运动场"))
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55,30,0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(143,22,224)
	cam.look_at(Vector3(136,0,204))
	for i in 4: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0]+".png")
	if OS.get_environment("DREAM_TEST")=="1" and "play" in OS.get_cmdline_user_args():
		await play(yard,cam,sun)
	quit()

func play(yard: Node3D, cam: Camera3D, sun: DirectionalLight3D) -> void:
	var p: Player = load("res://场景/玩家.tscn").instantiate()
	root.add_child(p)
	p.set_physics_process(false)
	var g := preload("res://脚本/球友.gd").new()
	yard.add_child(g)
	g.player = p
	g.set_physics_process(false)
	cam.make_current()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("a0c4dc")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e8f1ff")
	env.ambient_light_energy = .68
	cam.environment = env
	sun.light_energy = 1.5
	for i in 6:
		var z: float = [-27.,-5.,7.6,1.95,5.7,12.35][i]
		var turn := PI/2 if i in [2,4,5] else 0.
		var t := Transform3D(Basis(Vector3.UP,turn),g.CENTERS[i])
		p.position = t*Vector3(0,0,absf(z))
		p.look_to(turn,0)
		g._physics_process(1./60)
		g._start(false)
		p.position = t*Vector3(0,0,z)
		p._avatar.show()
		p._avatar.pose(turn,0,0,false,false)
		cam.position = t*(Vector3(1.45,2.25,3.7) if i==3 else Vector3(2.1,3.45,z+3.9))
		cam.look_at(t*Vector3(0,1.23,0 if i>=2 else z-6))
		g._reset()
		g._physics_process(1./60)
		g._play(1 if i<2 else 0)
		for frame in (10 if i==3 else 13): g._physics_process(1./60)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var file := OS.get_cmdline_user_args()[0]+str(i)+".png"
		print(file," ",g.status," ",g.ball.position)
		root.get_texture().get_image().save_png(file)
		g._leave()
