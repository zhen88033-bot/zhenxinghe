extends "res://工具/楼房截图.gd"
## 量地面和沿街店铺闪不闪：镜头每帧只往前挪一点点，连拍几张，再数走一段路时店铺换了几次样子。
##   godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/闪烁测试.gd -- 改前
## 图存到 .godot/闪烁测试/<第一个参数>/，用 工具/闪烁对比.py 算出闪烁的程度和位置。
const SHOTS := 9
var travel: Travel
var cam := Camera3D.new()
var out := ""

func run() -> void:
	var args := OS.get_cmdline_user_args()
	out = "res://.godot/闪烁测试/%s/" % (args[0] if args.size() else "现在")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui := current_scene.get_node("界面")
	travel = ui.travel
	ui.day_night.running = false
	travel.arrange(true)
	travel.player.set_physics_process(false)
	travel.set_physics_process(false)
	travel.day_night.set_season(1)
	travel.day_night.preview = 2
	travel.day_night.hour = 10.5
	ui.hide()
	current_scene.add_child(cam)
	cam.far = 9000
	cam.fov = 75
	cam.current = true
	root.use_taa = false
	var city := travel.city
	# 离星河大学北门最近的新村大门，就是玩家报闪烁的那条街
	var from: Vector3 = city.to_local((city.get_node("星河大学南校区/北门") as Node3D).global_position)
	var best := {}
	for p: Dictionary in city.places:
		if not p.has("gx") or not String(p.n).ends_with("新村"): continue
		if best.is_empty() or Vector2(p.gx-from.x,p.gz-from.z).length()<Vector2(best.gx-from.x,best.gz-from.z).length(): best = p
	print("新村 ",best.n," ",best.gx," ",best.gz)
	var gate := Transform3D(Basis(Vector3.UP,best.gyaw),Vector3(best.gx,0,best.gz))
	for i in 40:
		await follow(gate*Vector3(0,2,6))
	# 找门边上带侧墙的底商
	var stream = city._details.interiors
	var bay := {}
	for cell in city._details.live.values():
		if not cell or not cell.has_meta("bays"): continue
		for b in cell.get_meta("bays"):
			if b.i==0 and (bay.is_empty() or b.face.origin.distance_to(gate.origin)<bay.face.origin.distance_to(gate.origin)): bay = b
	var f: Transform3D = bay.face
	print("店 ",bay.title," ",f.origin," 开间 ",bay.w)
	var views := {
		"大门": [gate*Vector3(1,3,14),gate*Vector3(-9,1.2,-4)],
		"侧墙": [f*Vector3(-bay.w/2-5,1.9,4.5),f*Vector3(-bay.w/2,1.3,-2.5)],
		"店面": [f*Vector3(-3,1.7,6),f*Vector3(4,1.4,0)],
		"人行道": [f*Vector3(-3,3,4.5),f*Vector3(18,0,5)],
		"车道": [f*Vector3(-3,3,16),f*Vector3(14,0,17)],
	}
	for title: String in views:
		var v: Array = views[title]
		cam.look_at_from_position(v[0],v[1])
		for i in 28: await follow(v[0])
		paused = true
		var step := -cam.global_basis.z*0.003
		for i in SHOTS:
			cam.global_position = v[0]+step*i
			for k in 2: await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out+title+str(i)+".png")
		paused = false
	# 沿街走 60 米，边走边左右看，数店铺搭了几次、开着店时又露出旧橱窗几次
	var opened := 0
	var flashes := 0
	var known := {}
	for i in 240:
		var p := f*Vector3(i*0.25-5,1.7,5)
		cam.look_at_from_position(p,p+f.basis*Vector3(1,-0.05,-0.6+0.9*sin(i*0.1)))
		await follow(p)
		for key in known: if not stream.active.has(key) and stream.selected.has(key): flashes += 1
		var now := {}
		for key in stream.active:
			now[key] = stream.active[key].root.get_instance_id()
			if known.get(key,0)!=now[key]: opened += 1
		known = now
	print("走 60 米：搭店 ",opened," 次，开着的店露出旧橱窗 ",flashes," 次")
	unload_current_scene()
	await create_timer(0.2).timeout
	quit()

func follow(p: Vector3) -> void:
	travel.player.global_position = p
	travel.city.follow(p)
	await RenderingServer.frame_post_draw
