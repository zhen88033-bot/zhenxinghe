extends SceneTree
## 只摆一座商场的内景，不加载整座城，半分钟出图。改 商场内景.gd 时先看它，再用 商场实拍.gd 在城里拍：
##   DREAM_TEST=1 godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/商场展台.gd -- [窄] [夜] [机位名 …]
## 存到 .godot/商场展台/。
const VIEWS := {"进门":[Vector3(4.3,1.65,-2.6),Vector3(-1,3.4,-20)],"中庭":[Vector3(-6.7,6.9,-26.3),Vector3(1,6.4,-14)],"仰看":[Vector3(6.5,1.65,-12.5),Vector3(-3,14,-20)],"俯看":[Vector3(10.5,17.3,-9.6),Vector3(-4,3,-21)],
	"两翼":[Vector3(12,1.65,-25.5),Vector3(50,2.2,-15)],"二楼":[Vector3(20,6.88,-10),Vector3(52,7.4,-19)],"店门":[Vector3(38,1.65,-13.5),Vector3(46,1.9,-7)],"扶梯":[Vector3(3.2,1.65,-12.4),Vector3(0.6,3.2,-20)],
	"冰场":[Vector3(-9,2.0,-28.5),Vector3(6,0.9,-41)],"电玩城":[Vector3(-3,6.9,-29),Vector3(1,6.4,-46)],"娃娃机":[Vector3(-13.6,6.9,-43.6),Vector3(-12.6,6.4,-46)],"投篮":[Vector3(9.2,6.95,-41.5),Vector3(8.4,7.4,-46.5)],
	"乐园":[Vector3(-15,12.2,-29),Vector3(-1,10.8,-40)],"球池":[Vector3(9.5,12.1,-31),Vector3(1,10.9,-40)],"影城":[Vector3(-6,17.3,-26.5),Vector3(2,17.2,-34)],"放映厅":[Vector3(-9.4,18.1,-40),Vector3(17,17.6,-40)],"扭蛋":[Vector3(11.8,1.6,-18.8),Vector3(14.4,0.8,-17.6)],"冰淇淋":[Vector3(-11.4,1.6,-18.8),Vector3(-14.4,1.0,-17.6)]}

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	create_timer(70,true,false,true).timeout.connect(quit.bind(1))
	run.call_deferred()

func run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	var out := "res://.godot/商场展台/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var night := "夜" in args
	RenderingServer.global_shader_parameter_set("weather_sky",Vector4(0,0,0,20.5 if night else 14.0))
	RenderingServer.global_shader_parameter_set("day_horizon",Vector3(.03,.035,.06) if night else Vector3(.62,.74,.88))
	RenderingServer.global_shader_parameter_set("day_zenith",Vector3(.01,.015,.04) if night else Vector3(.24,.42,.78))
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("b9c6cf")
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("cfd8e0")
	world.environment.ambient_light_energy = 0.6
	world.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment.ssao_enabled = true
	world.environment.ssao_radius = 1.2
	world.environment.ssao_intensity = 2.2
	root.add_child(world)
	var cam := Camera3D.new()
	cam.fov = 70
	cam.near = 0.05
	root.add_child(cam)
	cam.make_current()
	var stream = preload("res://脚本/沿街内景.gd").new()
	var began := Time.get_ticks_msec()
	stream.art.warm()
	print("铺子 %d ms" % (Time.get_ticks_msec()-began))
	began = Time.get_ticks_msec()
	var mall = stream.mall
	mall.stock = stream.art
	mall.warm()
	print("共用模型 %d ms" % (Time.get_ticks_msec()-began))
	var node := Node3D.new()
	root.add_child(node)
	var b := {key=Vector3.ZERO,face=Transform3D.IDENTITY,seed_id=20313,w=39.24 if "窄" in args else 118.0,depth=39.6 if "窄" in args else 66.0,height=26.0,title="展台"}
	stream.current = b
	var worst := [0,""]
	began = Time.get_ticks_usec()
	mall.start(node,b)
	print("碰撞 %.1f ms　%d 件活" % [(Time.get_ticks_usec()-began)/1000.0,mall.jobs.size()])
	while mall.jobs.size():
		var name: String = str(mall.jobs[0].get_method())
		began = Time.get_ticks_usec()
		mall.step()
		var t := Time.get_ticks_usec()-began
		if t>worst[0]: worst = [t,name]
		if t>6000: print("  %s %.1f ms" % [name,t/1000.0])
	print("最久一件 %s %.1f ms" % [worst[1],worst[0]/1000.0])
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	var only := args.filter(func(a): return VIEWS.has(a))
	for title: String in (only if only else VIEWS.keys()):
		var v: Array = VIEWS[title]
		cam.look_at_from_position(v[0],v[1])
		for i in 14:
			stream.tend(v[0]-Vector3.UP*1.6,0.016)
			await RenderingServer.frame_post_draw
		var gpu := 0.0
		for i in 6:
			await RenderingServer.frame_post_draw
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())/6
		root.get_texture().get_image().save_png(out+title+("窄" if "窄" in args else "")+("夜" if night else "")+".png")
		print("%s 显卡 %.2f ms 绘制 %d 图元 %d" % [title,gpu,root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)])
	node.free()
	quit()
