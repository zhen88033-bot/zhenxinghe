extends SceneTree
## 纯新增的现场实拍。DREAM_TEST=1 godot --windowed --resolution 1280x720 --script res://工具/便民服务截图.gd -- <绝对输出目录>
func _initialize(): run.call_deferred()
func snap(path: String):
	for i in 24: await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image and not image.is_empty(): image.save_png(path)
func run():
	if OS.get_environment("DREAM_TEST")!="1" or DisplayServer.get_name()=="headless":
		push_error("实拍必须 DREAM_TEST=1 并打开窗口")
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	var folder := args[0] if args else ProjectSettings.globalize_path("res://.godot/便民服务实拍")
	DirAccess.make_dir_recursive_absolute(folder)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	for i in 15: await physics_frame
	var ui = current_scene.get_node("界面")
	var w = ui.travel
	var p: Player = w.player
	ui.day_night.running = false
	w.day_night.hour = 11
	w.arrange(true)
	p.life.data.enabled = true
	p.set_physics_process(false)
	var cam := Camera3D.new()
	current_scene.add_child(cam)
	cam.current = true
	ui.hide()
	for u in w.city.units:
		if u.get_script() != preload("res://脚本/便民服务班.gd"): continue
		p.global_position = u.to_global(Vector3(0,.2,5))
		w._surround(true)
		u.post.trying = true
		u.post._start(u.next_piece())
		if u.id==0 and u.post.piece.home:
			# 预约单另在真实住宅，现场拍的是另一张公共清洁工单。
			u.post.piece.clear()
			u.post.piece.home.clear()
			u.post.piece.house_order = ""
			u.post.piece.batch = Node3D.new()
			u.add_child(u.post.piece.batch)
			u.post.piece.cleaning(u.post.piece.batch)
		for i in 2:
			var piece = u.post.piece
			if i==0:
				cam.look_at_from_position(u.to_global(Vector3(5,2.2,8.9)),u.to_global(Vector3(0,1,-3.8)))
				await snap(folder.path_join(u.name+"_全景.png"))
			else:
				if u.id==1:
					piece.pickup(0)
					piece.weigh()
					piece.compress()
				elif u.id==2:
					piece.pickup(0)
					piece.deliver(0)
				cam.look_at_from_position(u.to_global(Vector3(0,1.8,1.4)),u.to_global(Vector3(2,1,-6.4)))
				await snap(folder.path_join(u.name+"_工单.png"))
		u.post.reset()
	quit()
