extends SceneTree
## 真游戏、固定机位、同分辨率；DREAM_TEST=1 XDG_DATA_HOME="$PWD/.godot/test/o/data" godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/居民服务实拍.gd
## .godot/居民服务实拍/<门店>改前/改后.png
var ui
var travel: Travel
var p: Player
var stream
var folk
var camera: Camera3D
var caption: Label
var out := "res://.godot/居民服务实拍/"
var failed := 0
func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()
func frames(n: int) -> void:
	for i in n: await physics_frame
func run() -> void:
	if DisplayServer.get_name()=="headless": quit(2); return
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	ui = current_scene.get_node("界面")
	travel = ui.travel
	p = travel.player
	ui.day_night.running = false
	ui.day_night.date = DayNight.day_of(2026,10,14)
	ui.day_night.hour = 12.0
	travel.arrange(true)
	travel.day_night.set_season(1)
	travel.day_night.preview = 2
	travel.day_night.hour = 12
	stream = travel.city._details.interiors
	folk = stream.folk
	# 真实店面数据与现有店面实拍工具采用同一搜索方式。
	var places := [Vector3(1200,0,-1300)]
	for kind in ["医院","小学","商场","菜市场"]:
		var list := travel.city.places.filter(func(q): return q.k==kind)
		list.sort_custom(func(a,b): return Vector2(a.x-1200,a.z+1300).length()<Vector2(b.x-1200,b.z+1300).length())
		for q in list.slice(0,4): places.append(Vector3(q.get("gx",q.x),0,q.get("gz",q.z)))
	var found := {}
	p.set_physics_process(false)
	for place in places:
		await process_frame
		travel.city.follow(travel.city.to_global(place))
		for cell in travel.city._details.live.values():
			if not cell or not cell.has_meta("bays"): continue
			for b in cell.get_meta("bays"):
				if preload("res://脚本/居民服务岗位.gd").supports(b) and not found.has(b.layout) and stream.business(b.seed_id,b.index,12.0): found[b.layout] = b.face
		if found.size()==3: break
	p.set_physics_process(true)
	camera = Camera3D.new()
	camera.far = 3500
	camera.fov = 68
	current_scene.add_child(camera)
	camera.current = true
	ui.hide()
	var marks := CanvasLayer.new()
	marks.layer = 99
	current_scene.add_child(marks)
	caption = Label.new()
	caption.add_theme_font_override("font",preload("res://资源/字体.tres"))
	caption.add_theme_font_size_override("font_size",38)
	caption.add_theme_color_override("font_outline_color",Color.BLACK)
	caption.add_theme_constant_override("outline_size",10)
	caption.position = Vector2(28,18)
	marks.add_child(caption)
	for kind in [9,13,11]:
		if not found.has(kind):
			print("未找到真实",kind,"店面")
			failed += 1
			continue
		var face: Transform3D = found[kind]
		p.global_position = travel.city.to_global(face*Vector3(0,.14,1.25))
		travel._surround(true)
		await frames(40)
		p.global_position = travel.city.to_global(face*Vector3(0,.14,-3.8))
		var s := {}
		for i in 240:
			await physics_frame
			for q in folk.shops.values():
				if q.b.face.origin.distance_to(face.origin)<.5: s = q
			if s and is_instance_valid(s.get("resident_work")): break
		if s.is_empty() or not is_instance_valid(s.get("resident_work")):
			failed += 1
			continue
		await shot(s.resident_work)
	var garage = travel.city.units.filter(func(u): return u.get_script() == preload("res://脚本/居民服务岗位.gd") and u.kind==3)
	if garage.size()==1:
		p.global_position = garage[0].to_global(Vector3(0,.16,5.9))
		travel._surround(true)
		await frames(35)
		p.global_position = garage[0].to_global(Vector3(3.9,.15,-2.5))
		await frames(10)
		await shot(garage[0])
	else: failed+=1
	quit(1 if failed else 0)
func shot(u) -> void:
	# 只隐藏本次新增的岗位物件即是旧店铺画面；原有店内顾客/家具不动。
	var from := Vector3(0,1.72,-.8) if u.kind!=3 else Vector3(-3.2,1.8,4.2)
	var look := Vector3(0,1.13,-5.2) if u.kind!=3 else Vector3(.1,.86,.8)
	camera.look_at_from_position(u.to_global(from),u.to_global(look))
	var title: String = u.post.job
	u.hide()
	caption.text = "改前 · "+title
	var before := await capture(out+title+"改前.png")
	u.show()
	u.post._try()
	if not u.post.piece:
		print(title,"无空工位")
		failed+=1
		return
	caption.text = "改后 · "+title
	var after := await capture(out+title+"改后.png")
	var both := Image.create_empty(before.get_width()*2,before.get_height(),false,before.get_format())
	both.blit_rect(before,Rect2i(Vector2i.ZERO,before.get_size()),Vector2i.ZERO)
	both.blit_rect(after,Rect2i(Vector2i.ZERO,after.get_size()),Vector2i(before.get_width(),0))
	both.save_png(out+title+"实景对比.png")
	u.post.reset()
func capture(path: String) -> Image:
	for i in 9: await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	im.save_png(path)
	print(path)
	return im
