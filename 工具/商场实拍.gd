extends SceneTree
## 商场的固定机位，改前、改后各拍一套，图在 .godot/商场/<第一个参数>/：
##   DREAM_TEST=1 godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/商场实拍.gd -- 改后 [机位名 …]
## 机位按商场正门的坐标写，-Z 朝里。商圈那几座没有内景的提交拍出来就是外墙。
const PLOTS := {"振远广场":[971980269,6],"维月里购物中心":[971980270,7],"海阔广场":[691550111,1],"百族商场":[971983765,0],"万汇广场":[761169400,8]}
var travel: Travel
var cam := Camera3D.new()

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	create_timer(420,true,false,true).timeout.connect(func():
		push_error("实拍超时")
		quit(1))
	run.call_deferred()

func gate(title: String) -> Transform3D:
	var p := PackedVector2Array(preload("res://脚本/街区数据.gd").PLOTS[PLOTS[title][0]])
	var a := p[PLOTS[title][1]]
	var b := p[(PLOTS[title][1]+1)%p.size()]
	var m := (a+b)/2
	var n := (b-a).orthogonal().normalized()
	if Geometry2D.is_point_in_polygon(m+n*0.1,p): n = -n
	return Transform3D(Basis(Vector3.UP,atan2(n.x,n.y)),Vector3(m.x,0,m.y))

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := "res://.godot/商场/%s/" % (args[0] if args else "现在")
	DirAccess.make_dir_recursive_absolute(out)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui := current_scene.get_node("界面")
	travel = ui.travel
	ui.day_night.running = false
	travel.arrange(true)
	travel.player.set_physics_process(false)
	travel.day_night.set_season(1)
	travel.day_night.preview = 2
	ui.hide()
	current_scene.add_child(cam)
	cam.far = 9000
	cam.fov = 70
	cam.current = true
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	var city := travel.city
	var malls := city.places.filter(func(p): return p.k=="商场" and not p.has("quiet") and not p.has("plot"))
	malls.sort_custom(func(a,b): return a.w>b.w or a.w==b.w and a.n<b.n)
	var sizes := {}
	for m in malls: sizes[Vector2i(roundi(m.w),roundi(m.h/5.2))] = sizes.get(Vector2i(roundi(m.w),roundi(m.h/5.2)),0)+1
	print("独栋商场 ",malls.size()," 座，宽、层数 ",sizes)
	var at := func(p: Dictionary) -> Transform3D: return Transform3D(Basis(Vector3.UP,p.gyaw),Vector3(p.gx,0,p.gz))
	var big: Transform3D = at.call(malls.front())
	var small: Transform3D = at.call(malls.back())
	var shop: Node3D = city.get_node("星华商业街/商场")
	var xin: Transform3D = city.global_transform.affine_inverse()*shop.global_transform
	var views := {
		"外景":[big,Vector3(14,4,34),Vector3(0,9,0),16.5],
		"进门":[big,Vector3(4.3,1.65,-2.6),Vector3(-1,3.4,-20),14.0],
		"中庭":[big,Vector3(-6.7,6.9,-26.3),Vector3(1,6.4,-14),14.0],
		"中庭夜":[big,Vector3(-6.7,6.9,-26.3),Vector3(1,6.4,-14),20.5],
		"两翼":[big,Vector3(13,1.65,-23),Vector3(50,2.2,-18),14.0],
		"店门":[big,Vector3(45,1.65,-12),Vector3(53,1.9,-14),14.0],
		"二楼":[big,Vector3(43,6.88,-21),Vector3(52,7.05,-13),14.0],
		"扶梯上来":[big,Vector3(3.2,12.05,-26.6),Vector3(-6,11.6,-14),14.0],
		"冰场":[big,Vector3(-9.6,1.7,-34),Vector3(6,0.9,-41),14.0],
		"电玩城":[big,Vector3(-9.5,6.9,-40.5),Vector3(-12.6,6.3,-46),14.0],
		"儿童乐园":[big,Vector3(9,12.2,-31),Vector3(-6,11.0,-40),14.0],
		"影城":[big,Vector3(8,17.2,-28.6),Vector3(-4,16.8,-33),14.0],
		"放映厅":[big,Vector3(-8.5,18.3,-40),Vector3(17,17.8,-40),14.0],
		"窄商场":[small,Vector3(5,1.68,-7),Vector3(-1,3,-17),14.0],
		"星华商场":[xin,Vector3(3.6,1.65,4.2),Vector3(-1.5,2.4,-4),14.0],
		"星华商场货架":[xin,Vector3(0.9,1.65,3.9),Vector3(-4.2,1.1,-1.8),14.0],
		"星华商场扶梯":[xin,Vector3(-1.6,1.65,4.4),Vector3(3.4,1.9,-0.6),14.0],
		"星华商场二楼":[xin,Vector3(1.5,5.25,4.4),Vector3(-3.0,4.5,-2.6),14.0]}
	for title: String in PLOTS:
		views[title] = [gate(title),Vector3(13,3,30),Vector3(0,7,0),16.5]
		views[title+"进门"] = [gate(title),Vector3(4.3,1.65,9 if args and args[0]=="改前" else -2.6),Vector3(-1,3.4,-20),14.0]
	for title: String in views:
		if args.size()>1 and not title in args.slice(1): continue
		var v: Array = views[title]
		await shot(out+title,v[0]*v[1],v[0]*v[2],v[3])
	unload_current_scene()
	await create_timer(0.2).timeout
	quit()

func shot(path: String,eye: Vector3,aim: Vector3,hour: float) -> void:
	var city := travel.city
	travel.day_night.hour = hour
	var worst := 0
	for i in 110:
		travel.player.global_position = city.to_global(eye)-Vector3.UP*1.6
		cam.look_at_from_position(city.to_global(eye),city.to_global(aim))
		if i==4: travel._surround(true)
		var t := Time.get_ticks_usec()
		city.follow(city.to_global(eye))
		if i>30: worst = maxi(worst,Time.get_ticks_usec()-t)
		await RenderingServer.frame_post_draw
	var gpu := 0.0
	for i in 12:
		await RenderingServer.frame_post_draw
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())/12
	root.get_texture().get_image().save_png(path+".png")
	print("%s 显卡 %.2f ms 绘制 %d 图元 %d 布置最久 %.1f ms" % [path.get_file(),gpu,root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),worst/1000.0])
