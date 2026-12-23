extends SceneTree
## 楼房、店铺、商场、医院的固定机位截图，改前改后各拍一次。要开窗口渲染，不能加 --headless：
##   godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/楼房截图.gd -- 改前 [夜里] [藏车] [时=7.5,17.5] [设=shadow:1,ao:0] [机位名 …]
## 时= 一次拍好几个时辰；藏车 把街上的车和人藏掉，免得挡镜头；设= 临时改 设置.gd 里的项，用来比较开关前后，不存盘
## 图存到 .godot/楼房截图/<第一个参数>/，同时打印每个机位的帧时间和图元数。

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var night := "夜里" in args
	var only := Array(args.slice(1)).filter(func(a: String) -> bool: return not a in ["夜里","藏车"] and not "=" in a)
	var hours := [20.5 if night else 10.5]
	var tweak := {}
	for a in args:
		if a.begins_with("时="): hours = Array(a.trim_prefix("时=").split_floats(","))
		elif a.begins_with("设="):
			for q in a.trim_prefix("设=").split(","): tweak[q.get_slice(":",0)] = q.get_slice(":",1).to_float()
	var out := "res://.godot/楼房截图/%s/" % (args[0] if args.size() else "现在")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui := current_scene.get_node("界面")
	var travel: Travel = ui.travel
	ui.day_night.running = false
	travel.arrange(true)
	travel.player.set_physics_process(false)
	travel.day_night.set_season(1)
	travel.day_night.preview = 2
	travel.day_night.hour = hours[0]
	travel.day_night.set_moon(135)
	for key: String in tweak: ui.settings.v[key] = tweak[key] if ui.settings.v[key] is float else (tweak[key]>0 if ui.settings.v[key] is bool else int(tweak[key]))
	ui.settings._apply_world()
	travel.day_night.running = false
	Engine.max_fps = 0
	ui.hide()
	var cam := Camera3D.new()
	current_scene.add_child(cam)
	cam.far = 9000
	cam.fov = 65
	cam.current = true
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	var hidden := _clear_road.bind(travel.get_node("街上"))  # 车和人每帧都会自己显出来，画之前再藏
	if "藏车" in args: RenderingServer.frame_pre_draw.connect(hidden)
	var views := _views(travel.city)
	for title: String in views: views[title] = views[title].map(func(p: Vector3) -> Vector3: return travel.city.to_local(p))
	for title: String in views:
		if only.size() and not title in only: continue
		var v: Array = views[title]
		var t := Time.get_ticks_usec()
		var worst := 0
		for i in 45:  # 小区一帧搭一处，等它们搭完。走近能进的楼时世界原点会挪，所以每帧按市区坐标重摆
			travel.player.global_position = travel.city.to_global(v[0])
			cam.look_at_from_position(travel.city.to_global(v[0]),travel.city.to_global(v[1]))
			if i==4: travel._surround(true)
			travel.city.follow(travel.city.to_global(v[0]))
			worst = maxi(worst,Time.get_ticks_usec()-t)
			await RenderingServer.frame_post_draw
			t = Time.get_ticks_usec()
		for hour: float in hours:
			travel.day_night.hour = hour
			for i in 20: await RenderingServer.frame_post_draw  # 天光、自动曝光、阴影要几帧才跟上
			var gpu := 0.0
			for i in 20:
				await RenderingServer.frame_post_draw
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())/20
			var mark := ("夜" if night else "") if hours.size()==1 else "_%04.1f" % hour
			root.get_texture().get_image().save_png(out+title+mark+".png")
			print("%s%s 显卡 %.2f ms 绘制 %d 图元 %d 阴影图元 %d 搭建最久一帧 %.1f ms" % [title,mark,gpu,root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
				root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),worst/1000.0])
	if "藏车" in args: RenderingServer.frame_pre_draw.disconnect(hidden)
	unload_current_scene()
	await create_timer(0.2).timeout
	quit()

func _clear_road(flow: Node) -> void:
	for a in flow.people+flow.cars+flow.riders+flow.guests: if is_instance_valid(a): a.visible = false
	flow.buses.visible = false

func _views(city: City) -> Dictionary:
	var r := {}
	for q in [["商场","商场",[0.0,46.0,6.0],[0.0,0.0,11.0]],["商场门口","商场",[9.0,19.0,1.7],[0.0,0.0,3.2]],["医院","医院",[14.0,26.0,7.0],[0.0,-30.0,9.0]],["医院门诊","医院",[9.0,-6.0,1.7],[0.0,-20.0,4.0]],
			["板楼","板楼",[4.0,-24.0,1.8],[0.0,0.0,0.0]],["高层","高层",[4.0,-24.0,1.8],[0.0,0.0,0.0]],["写字楼","写字楼",[0.0,0.0,0.0],[0.0,0.0,0.0]]]:
		var best := {}
		var dist := INF
		for p: Dictionary in city.places:
			var d := Vector2(p.x-1200,p.z+1300).length()
			if p.k!=q[1] or p.n=="附属医院" or p.has("quiet") or d>=dist or q[1]!="写字楼" and not p.has("gyaw"): continue
			best = p
			dist = d
		if best.is_empty(): continue
		var at := Vector3(best.get("gx",best.x),0,best.get("gz",best.z))
		var basis := Basis(Vector3.UP,best.get("gyaw",best.yaw))
		if q[1] in ["板楼","高层","写字楼"]:  # 找离中心最近的一栋，站在它南面斜着看
			var h := _tower(city,Vector2(best.x,best.z),{"板楼":0,"高层":0,"写字楼":2}[q[1]])
			if h.is_empty(): continue
			var t: Transform3D = h[0]
			var size := t.basis.get_scale()
			var o := t.orthonormalized()
			r[q[0]] = [o*Vector3(size.x*0.3,2.2,size.z/2+19),o*Vector3(-size.x*0.08,7.5,0)]
			if q[1]=="写字楼":
				r[q[0]] = [o*Vector3(size.x*0.45,2.2,-size.z/2-21),o*Vector3(-2,9,0)]
				r["写字楼仰看"] = [o*Vector3(size.x*0.5+26,1.8,-size.z/2-34),o*Vector3(0,34,0)]
				r["写字楼远看"] = [o*Vector3(size.x*0.5+130,30,-size.z/2-190),o*Vector3(0,34,0)]
			if q[1]=="高层": r["高层正面"] = [o*Vector3(size.x*0.35,1.8,-size.z/2-24),o*Vector3(-size.x*0.1,13,0)]
			if q[1]=="板楼": r["楼背面"] = [o*Vector3(size.x*0.25,1.8,-size.z/2-13),o*Vector3(-size.x*0.05,4.5,0)]
			continue
		r[q[0]] = [at+basis*Vector3(q[2][0],q[2][2],q[2][1]),at+basis*Vector3(q[3][0],q[3][2],q[3][1])]
	# 离广场东北角最近的一排底商
	var shop := _tower(city,Vector2(1200,-1300),2)
	var o := (shop[0] as Transform3D).orthonormalized()
	var deep: float = (shop[0] as Transform3D).basis.get_scale().z/2
	r["店铺"] = [o*Vector3(9,1.7,-deep-8),o*Vector3(0,2.3,-deep)]
	r["店铺近看"] = [o*Vector3(2,1.6,-deep-4.6),o*Vector3(-1.4,1.75,-deep)]
	r["沿街"] = [o*Vector3(34,1.7,-deep-9),o*Vector3(-30,5,-deep-3)]
	r["街道"] = [city.to_global(Vector3(41,2.5,-6)),city.to_global(Vector3(-5,3,6))]
	r["街区俯看"] = [o*Vector3(70,55,-deep-80),o*Vector3(0,5,0)]
	var h := city.global_transform*Transform3D(Basis(Vector3.UP,0.25),Vector3(-1090,0,248))  # 位置见 脚本/附属医院.gd
	r["附属医院"] = [h*Vector3(24,6,44),h*Vector3(0,13,0)]
	r["附属医院门口"] = [h*Vector3(9,1.7,27),h*Vector3(-1,3.6,10)]
	var mall: Node3D = city.get_node("新华商业街/商场")
	r["新华商场"] = [mall.to_global(Vector3(19,3,30)),mall.to_global(Vector3(-2,9,0))]
	var street: Node3D = city.get_node("新华商业街/便民药房")
	r["新华里"] = [street.to_global(Vector3(9,1.8,17)),street.to_global(Vector3(-3,3.6,5))]
	r["振华广场"] = _plot(city,971980269,6)
	return r

func _plot(city: City,id: int,edge: int) -> Array:
	var p: Array = preload("res://脚本/街区数据.gd").PLOTS[id]
	var a: Vector2 = p[edge]
	var b: Vector2 = p[(edge+1)%p.size()]
	var m := (a+b)/2
	var n := (b-a).orthogonal().normalized()
	if Geometry2D.is_point_in_polygon(m+n,PackedVector2Array(p)): n = -n
	var e := m+n*34+(b-a).normalized()*18
	return [city.to_global(Vector3(e.x,3,e.y)),city.to_global(Vector3(m.x,11,m.y))]

func _tower(city: City,near: Vector2,kind: int) -> Array:
	var best := []
	var dist := INF
	for mi: MultiMeshInstance3D in city.get_node("楼").get_children():
		if not (mi.transform*mi.multimesh.custom_aabb).grow(300).has_point(Vector3(near.x,1,near.y)): continue
		for i in mi.multimesh.instance_count:
			var t := mi.transform*mi.multimesh.get_instance_transform(i)
			var c := mi.multimesh.get_instance_custom_data(i)
			if roundi(c.r)!=kind or absf(t.origin.y)>0.5 or t.basis.x.length()<20: continue
			var d := Vector2(t.origin.x,t.origin.z).distance_to(near)
			if d<dist:
				dist = d
				best = [city.global_transform*t,c]
	return best
