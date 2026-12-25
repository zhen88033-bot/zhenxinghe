extends "res://工具/楼房截图.gd"
## 与楼房截图相同的窗口参数。直接从市区的近景格选店，含商场实景与日夜采样。
## 二十五种店全拍要好几分钟，后面带「-- 段 第几段 共几段」只拍一段；最后一段连商场一起拍。
var travel: Travel
var cam := Camera3D.new()
var stream
var shots := {}
var out := "res://.godot/沿街实拍/"
const TITLES := ["便利烟酒","水果粮油","药店","文具","鲜花礼品","面馆小吃","奶茶咖啡","火锅烤肉","鞋店","美发","服装","手机","珠宝眼镜","洗衣","宾馆","宠物","书店","琴行","托管","花圈","鲜肉熟食","茶叶","五金","窗帘","打印"]

func run() -> void:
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
	travel.day_night.hour = 10.5
	ui.hide()
	current_scene.add_child(cam)
	cam.far = 9000
	cam.current = true
	cam.fov = 73
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	var city := travel.city
	stream = city._details.interiors
	var malls := city.places.filter(func(p): return p.k=="商场" and not p.has("quiet") and not p.has("plot"))
	malls.sort_custom(func(a,b): return a.w>b.w)
	print("商场 ",malls.size()," 极值 ",malls.front().w," ",malls.back().w)
	var points := [Vector3(1200,0,-1300)]
	for kind in ["医院","商场","菜市场","小学","商场","医院"]:
		var best := INF
		var point := Vector3.ZERO
		for p in city.places:
			if p.k!=kind or p.has("quiet"): continue
			var c := Vector3(p.get("gx",p.x),0,p.get("gz",p.z))
			if points.has(c): continue
			var d := c.distance_to(points[0])
			if d<best:
				best = d
				point = c
		points.append(point)
	for p in points:
		city.follow(city.to_global(p))
		for node in city._details.live.values():
			if not node or not node.has_meta("bays"): continue
			for b in node.get_meta("bays"):
				if b.i==0 or b.index==0: continue
				if not shots.has(b.layout) or b.title in ["童装童鞋","鲜花礼品","便民大药房","水果超市","精品女装"]: shots[b.layout] = [b.face,b.title,b.door]
		if shots.size()==TITLES.size(): break
	print("采集到 ",shots.size()," 类")
	var args := OS.get_cmdline_user_args()
	var part := [int(args[1]),int(args[2])] if args.size()==3 else [0,1]
	for k in shots:
		if k%part[1]!=part[0]: continue
		var f: Transform3D = city.global_transform*shots[k][0]
		print(TITLES[k]," ",shots[k][1])
		await pair(TITLES[k],f,Vector3(shots[k][2]*0.55,1.57,-0.66),Vector3(0,1.22,-5.8))
	for mall in [malls.front(),malls.back()] if part[0]==part[1]-1 else []:
		var f := city.global_transform*Transform3D(Basis(Vector3.UP,mall.gyaw),Vector3(mall.gx,0,mall.gz))
		var start := f*Vector3(4.35,1.7,8)
		travel.day_night.hour = 10.5
		travel.player.global_position = start
		travel._surround(true)
		stream.peak = 0
		for i in 48:
			city.follow(start)
			await RenderingServer.frame_post_draw
		if stream.current.is_empty():
			push_error("商场未加载 "+mall.n)
			continue
		print("实景 ",mall.n," 分帧峰值 ",stream.peak)
		if mall==malls.front():
			await pair("商场一楼",f,Vector3(4.3,1.65,-7.7),Vector3(-1,2.9,-17))
			await pair("商场二楼",f,Vector3(43,6.88,-21),Vector3(52,7.05,-13))
			await pair("中庭",f,Vector3(-6.7,6.9,-26.3),Vector3(1,8,-15))
		else: await pair("窄商场",f,Vector3(5,1.68,-7),Vector3(-1,3,-17))
	unload_current_scene()
	await create_timer(0.2).timeout
	quit()

func pair(title: String,face: Transform3D,eye: Vector3,target: Vector3) -> void:
	stream.peak = 0
	cam.look_at_from_position(face*eye,face*target)
	travel.player.global_position = face*eye
	travel._surround(true)
	for tag in ["日","夜"]:
		travel.day_night.hour = 10.5 if tag=="日" else 19.95
		for i in (39 if tag=="日" else 12):
			travel.city.follow(face*eye)
			await RenderingServer.frame_post_draw
		var gpu := 0.0
		for i in 10:
			await RenderingServer.frame_post_draw
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())/10
		root.get_texture().get_image().save_png(out+title+tag+".png")
		print("%s GPU %.2f 绘制 %d 图元 %d 峰值 %d" % [title+tag,gpu,root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),stream.peak])
