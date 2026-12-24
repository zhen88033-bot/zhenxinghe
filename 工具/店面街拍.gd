extends "res://工具/楼房截图.gd"
## 在真实城区里给沿街店铺拍固定机位：门口、进门、店中，白天夜里各一张，改前改后各跑一遍好对比：
##   DREAM_TEST=1 godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/店面街拍.gd -- 改前 0 5 7
## 数字是行当编号（见 沿街陈设.gd）。图在 .godot/店面街拍/<第一个参数>/，同时打印显卡用时。
const SHOTS := {"门口":[Vector3(1.1,1.62,3.6),Vector3(-0.1,1.35,-3)],"进门":[Vector3(0.35,1.6,-0.6),Vector3(0,1.2,-6)],"店中":[Vector3(0.95,1.6,-5.9),Vector3(-0.35,1.15,-1.2)]}

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := "res://.godot/店面街拍/%s/" % args[0]
	var kinds := Array(args.slice(1)).map(func(a: String) -> int: return int(a))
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
	travel.day_night.set_season(1)
	travel.day_night.preview = 2
	travel.day_night.hour = 11.0
	ui.hide()
	var cam := Camera3D.new()
	current_scene.add_child(cam)
	cam.far = 9000
	cam.fov = 73
	cam.current = true
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	var stream = city._details.interiors
	var spots := [Vector3(1200,0,-1300)]
	for kind in ["医院","小学","商场","菜市场"]:
		var list := city.places.filter(func(p): return p.k==kind)
		list.sort_custom(func(a,b): return Vector2(a.x-1200,a.z+1300).length()<Vector2(b.x-1200,b.z+1300).length())
		for p in list.slice(0,4): spots.append(Vector3(p.get("gx",p.x),0,p.get("gz",p.z)))
	var found := {}
	for p: Vector3 in spots:
		await process_frame
		city.follow(city.to_global(p))
		for cell in city._details.live.values():
			if not cell or not cell.has_meta("bays"): continue
			for b in cell.get_meta("bays"):
				if b.front<8 and b.layout in kinds and not found.has(b.layout) and stream.business(b.seed_id,b.index,11.0) and stream.business(b.seed_id,b.index,19.95): found[b.layout] = [b.face,b.title,b.door]
		if found.size()==kinds.size(): break
	for kind: int in found:
		var face: Transform3D = found[kind][0]
		for hour: float in [11.0,19.95]:
			travel.day_night.hour = hour
			for shot: String in SHOTS:
				var eye: Vector3 = SHOTS[shot][0]
				var to: Vector3 = SHOTS[shot][1]
				if shot!="店中": eye.x += found[kind][2]*0.6
				for i in 40 if shot=="门口" else 18:   # 店员顾客都到位，曝光也稳下来
					var f: Transform3D = city.global_transform*face
					travel.player.global_position = f*eye
					cam.look_at_from_position(f*eye,f*to)
					if i==3: travel._surround(true)
					city.follow(f*eye)
					await RenderingServer.frame_post_draw
				var times := []
				for i in 25:
					await RenderingServer.frame_post_draw
					times.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
				times.sort()
				var gpu: float = times[12]
				root.get_texture().get_image().save_png("%s%02d·%s·%s.png" % [out,kind,shot,"日" if hour<18 else "夜"])
				print("%d %s %s %.0f点 显卡 %.2f ms" % [kind,found[kind][1],shot,hour,gpu])
	quit()
