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
	quit()
