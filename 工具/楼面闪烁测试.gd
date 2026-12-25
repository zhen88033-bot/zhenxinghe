extends "res://工具/楼房截图.gd"
## 楼面有没有两层皮叠在一起闪：到玩家报过的几处，镜头每帧只挪一点点，连拍 9 张。
##   DREAM_TEST=1 godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/楼面闪烁测试.gd -- 改前 [写字楼] [底商] [窗上反光]
## 图存到 .godot/闪烁测试/<第一个参数>/，用 工具/闪烁对比.py 算闪烁的程度和位置。
const Folk := preload("res://脚本/户籍.gd")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := "res://.godot/闪烁测试/%s/" % (args[0] if args.size() else "现在")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui := current_scene.get_node("界面")
	var travel: Travel = ui.travel
	var city := travel.city
	ui.day_night.running = false
	travel.arrange(true)
	travel.player.set_physics_process(false)
	travel.day_night.set_season(2)
	travel.day_night.preview = 2
	travel.day_night.hour = 10.5
	ui.hide()
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var only := args.slice(1)
	var cam := Camera3D.new()
	current_scene.add_child(cam)
	cam.far = 9000
	cam.fov = 75
	cam.current = true
	root.use_taa = false
	var hidden := _clear_road.bind(travel.get_node("街上"))
	RenderingServer.frame_pre_draw.connect(hidden)
	var views := {}
	var best := INF
	for t in Folk.around(city,Vector2(120,-65),300,"towers"):
		var d: float = t.at.distance_to(Vector2(120,-65))
		if Folk.tower_name(city,t)!="光明国际" or d>best: continue
		best = d
		var f: Transform3D = t.form
		var z: float = -t.low.size.z/2
		print("光明国际 ",t.at," 裙楼 ",t.low.size," ",t.low.data," 塔楼 ",t.high.size)
		views["窗上反光"] = [f*Vector3(3.1,5,z-6),f*Vector3(3.1,9.6,z)]
		views["写字楼"] = [f*Vector3(0,3.6,z-9),f*Vector3(0,3.6,z)]
	# 山墙底下开着店、楼上还压着住宅的那一面。先找茶叶专卖、熟食凉菜、宠物用品挨着的，没有就拿最近的
	best = INF
	if only.is_empty() or "底商" in only:
		for x in [-120,0,120]:
			for y in [-120,0,120]:
				city.follow(city.to_global(Vector3(120+x,0,-65+y)))
				await process_frame
				for cell in city._details.live.values():
					if not cell or not cell.has_meta("bays"): continue
					for b in cell.get_meta("bays"):
						if b.side%2==0 or b.i!=1 or b.item[1].basis.y.length()>5: continue
						var row: Array = cell.get_meta("bays").filter(func(q): return q.center==b.center and q.side==b.side).map(func(q): return q.title)
						var d: float = Vector2(b.face.origin.x-120,b.face.origin.z+65).length()+(0 if "熟食凉菜" in row and "茶叶专卖" in row else 1000)
						if d>=best: continue
						best = d
						views["底商"] = [b.face*Vector3(0,6.5,8),b.face*Vector3(0,4.6,0)]
						print("底商 ",row," ",b.face.origin," ",b.item[1].basis.get_scale())
	for title: String in views:
		if only.size() and not title in only: continue
		var v: Array = views[title]
		for i in 90:
			var p: Vector3 = city.to_global(v[0])
			travel.player.global_position = p
			city.follow(p)
			cam.look_at_from_position(p,city.to_global(v[1]))
			if i==4: travel._surround(true)
			await RenderingServer.frame_post_draw
		print(title," 市区坐标 ",v[0]," 开着的楼 ",city.tenants.tower)
		paused = true
		var at := cam.global_position
		for i in 9:
			cam.global_position = at-cam.global_basis.z*0.003*i
			for k in 2: await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out+title+str(i)+".png")
		paused = false
	RenderingServer.frame_pre_draw.disconnect(hidden)
	unload_current_scene()
	await create_timer(0.2).timeout
	quit()
