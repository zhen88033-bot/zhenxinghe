extends SceneTree
## 只摆沿街店铺内景的小展台，不加载整座城，一分钟看完二十五种店。改陈设时先看它，再用 沿街实拍.gd 在城里拍：
##   DREAM_TEST=1 godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/店面展台.gd -- 改前 [配色 1] [行当编号 …]
## 每家四张：全景、左侧、右侧、柜台，存到 .godot/店面展台/<第一个参数>/。只拍其中几张就在后面写图名。
const NAMES := ["便利烟酒","水果粮油","药店","文具","鲜花礼品","面馆小吃","奶茶咖啡","火锅烤肉","鞋店","美发","服装","手机","珠宝眼镜","洗衣","宾馆","宠物","书店","琴行","托管","花圈","鲜肉熟食","茶叶","五金","窗帘","打印"]
const VIEWS := {"全景":[Vector3(0.35,1.6,-0.5),Vector3(0,1.2,-6)],"左侧":[Vector3(0.75,1.6,-2.3),Vector3(-1.75,1.05,-4.1)],"右侧":[Vector3(-0.75,1.6,-2.3),Vector3(1.75,1.05,-4.1)],"柜台":[Vector3(0.5,1.62,-5.2),Vector3(-0.1,1.35,-7.4)]}
var art := preload("res://脚本/沿街陈设.gd").new()

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func run() -> void:
	var began := Time.get_ticks_msec()
	var args := Array(OS.get_cmdline_user_args())
	var out := "res://.godot/店面展台/%s/" % (args[0] if args else "现在")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var v := 1 if "配色" in args else 0
	var kinds := args.slice(1).filter(func(a: String) -> bool: return a.is_valid_int()).map(func(a: String) -> int: return int(a))
	var views := args.filter(func(a: String) -> bool: return VIEWS.has(a))
	RenderingServer.global_shader_parameter_set("weather_sky",Vector4(0,0,0,12))
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("b9c6cf")
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("cfd8e0")
	world.environment.ambient_light_energy = 0.6
	world.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment.ssao_enabled = true   # 和 资源/夜.tres 一样
	world.environment.ssao_radius = 1.2
	world.environment.ssao_intensity = 2.2
	root.add_child(world)
	var cam := Camera3D.new()
	cam.fov = 73
	cam.near = 0.05
	root.add_child(cam)
	cam.make_current()
	art.warm()   # 和游戏里一样分线程搭，先搭好再拍
	print("二十五种全搭好 %d ms" % (Time.get_ticks_msec()-began))
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	for kind in (kinds if kinds else range(art.KINDS)):
		var room := Node3D.new()
		root.add_child(room)
		art.room(room,{w=4.2,door=0.0,layout=kind,variant=v,title=NAMES[kind]},true)
		var tris: int = art.model(kind,v,true).get_faces().size()/3
		var gpu := 0.0
		for name: String in (views if views else VIEWS.keys()):
			cam.look_at_from_position(VIEWS[name][0],VIEWS[name][1])
			for i in 6: await RenderingServer.frame_post_draw
			gpu = maxf(gpu,RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
			root.get_texture().get_image().save_png("%s%02d%s·%s.png" % [out,kind,NAMES[kind],name])
		print("%d %s 近 %d 面 远 %d 面 显卡 %.2f ms " % [kind,NAMES[kind],tris,art.model(kind,v,false).get_faces().size()/3,gpu])
		room.free()
	quit()
