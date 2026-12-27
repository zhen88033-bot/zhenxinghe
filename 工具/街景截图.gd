extends SceneTree
## 市区楼房、树木、商铺的固定机位截图，改前改后各拍一次方便对比。要开窗口渲染，不能加 --headless：
##   godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/街景截图.gd -- 改前 [机位名 …]
## 图存到 .godot/街景截图/<第一个参数>/，同时打印每个机位的图元数和帧耗时。

var out := "res://.godot/街景截图/%s/"
var travel: Travel
var cam: Camera3D

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	seed(120)
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	out = out % (args[0] if args.size() else "现在")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui := current_scene.get_node("界面")
	travel = ui.travel
	travel.get_node("街上").rng.seed = 728
	ui.day_night.running = false
	ui.day_night.preview = 2
	ui.settings.v.fps = false
	ui.settings._update_stats()
	# 先让村庄探针完成，移出场景时不会打断仍在拍摄的室内反射。
	for i in 100: await RenderingServer.frame_post_draw
	travel.arrange(true)
	travel.player.set_physics_process(false)
	travel.day_night.set_season(1)  # 每次开局季节是随机的，固定成夏天才好比
	travel.day_night.hour = 10.5
	ui.hide()
	Engine.max_fps = 0  # 设置里的帧率上限会盖住真实耗时
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	cam = Camera3D.new()
	current_scene.add_child(cam)
	cam.current = true
	var views := _views()
	for title: String in views:
		if args.size() > 1 and not title in args.slice(1): continue
		await _shot(title,views[title][0],views[title][1])
	unload_current_scene()
	await create_timer(0.5).timeout
	quit()

## 市区里的东西只按烘焙数据找，改了造型机位也不会变
func _views() -> Dictionary:
	var home := _nearest("楼",Vector3(-900,0,500),func(t: Transform3D,d: Color) -> bool: return roundi(d.r)==0 and absf(t.basis.get_scale().y-17.5)<1.5)
	var tower := _nearest("楼",Vector3(1500,0,900),func(t: Transform3D,d: Color) -> bool: return roundi(d.r)==0 and t.basis.get_scale().y>45)
	var shop := _nearest("楼",Vector3(-700,0,300),func(t: Transform3D,d: Color) -> bool: return roundi(d.r)==2 and t.basis.get_scale().y<15 and t.basis.get_scale().z<17.5)
	var tree := _nearest("树",Vector3(-400,0,160),func(t: Transform3D,_d: Color) -> bool: return t.basis.get_scale().y>1.05)
	var views := {}
	var h := home.basis.get_scale()
	var b := home.basis.orthonormalized()
	views["住宅楼"] = [home.origin+b*Vector3(h.x*0.5+13,1.8,3),home.origin+b*Vector3(h.x*0.5,5,-2)]
	views["草坪"] = [home.origin+b*Vector3(h.x*0.5+2.5,1.5,h.z*0.2),home.origin+b*Vector3(h.x*0.5+9,0.1,-h.z*0.2-5)]
	views["墙面近看"] = [home.origin+b*Vector3(h.x*0.5+3,1.7,h.z*0.2),home.origin+b*Vector3(h.x*0.5,2.2,-h.z*0.15)]
	h = tower.basis.get_scale()
	b = tower.basis.orthonormalized()
	views["高层"] = [tower.origin+b*Vector3(h.x*0.5+18,12,h.z*0.5+38),tower.origin+b*Vector3(0,h.y*0.5,0)]
	h = shop.basis.get_scale()
	b = shop.basis.orthonormalized()
	views["临街楼"] = [shop.origin+b*Vector3(h.x*0.3,1.9,h.z*0.5+8.5),shop.origin+b*Vector3(-h.x*0.15,4,h.z*0.5)]
	views["树木"] = [tree.origin+Vector3(6.5,1.8,8.5),tree.origin+Vector3(0,4.1,0)]
	views["树冠近看"] = [tree.origin+Vector3(3,1.7,3.6),tree.origin+Vector3(0,3.7,0)]
	views["街道"] = [Vector3(41,2.5,-6),Vector3(-5,3,6)]
	views["街区俯看"] = [home.origin+Vector3(60,42,75),home.origin+Vector3(0,5,0)]
	views["远景"] = [Vector3(300,120,900),Vector3(-300,10,0)]
	views["临街正面"] = [shop.origin+b*Vector3(-h.x*0.3,1.8,-h.z*0.5-9),shop.origin+b*Vector3(h.x*0.05,3,-h.z*0.5)]
	var mall := travel.city.get_node("星华商业街/便利店") as Node3D
	views["商业街"] = [mall.to_global(Vector3(5.5,1.9,14)),mall.to_global(Vector3(0,2.1,4))]
	views["望山商圈"] = [Vector3(60,75,760),Vector3(-140,30,560)]
	var school := travel.city.get_node("星河小学") as Node3D
	views["校园"] = [school.to_global(Vector3(20,3,38)),school.to_global(Vector3(50,4,8))]
	return views

func _nearest(group: String,at: Vector3,ok: Callable) -> Transform3D:
	var best := Transform3D()
	var dist := INF
	for mi: MultiMeshInstance3D in travel.city.get_node(group).get_children():
		var bounds := (mi.transform*mi.multimesh.custom_aabb).grow(400)
		if not bounds.has_point(Vector3(at.x,1,at.z)): continue
		for i in mi.multimesh.instance_count:
			var t := mi.transform*mi.multimesh.get_instance_transform(i)
			var d := t.origin.distance_to(at)
			if d>=dist or t.basis.x.length()<0.01: continue
			if not ok.call(t,mi.multimesh.get_instance_custom_data(i) if group=="楼" else Color()): continue
			dist = d
			best = t
	return best

func _shot(title: String,from: Vector3,to: Vector3) -> void:
	# 走近、离开能进去的楼时，远行.gd 会把世界原点挪过去，有时晚好几帧。每帧都按市区坐标重摆，不然拍到的是别处
	for i in 45:
		travel.player.global_position = travel.city.to_global(from)
		cam.global_position = travel.city.to_global(from)
		cam.look_at(travel.city.to_global(to))
		if i == 8: travel._surround(true)
		await RenderingServer.frame_post_draw
	var start := Time.get_ticks_usec()
	var gpu := 0.0
	for i in 60:
		await RenderingServer.frame_post_draw
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())/60
	print("%s 每帧 %.2f ms 显卡 %.2f ms 绘制 %d 图元 %d 阴影图元 %d" % [title,(Time.get_ticks_usec()-start)/60000.0,gpu,
		root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
		root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)])
	root.get_texture().get_image().save_png(out+title+".png")
