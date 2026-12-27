extends SceneTree
## 两版共用此脚本（复制进改前 worktree 工具目录即可），固定同机位、时间、分辨率与试工状态。
## DREAM_TEST=1 godot --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/文体公益截图.gd -- 前 /绝对路径/对比目录
## 后一版将“前”改为“后”，输出文件名按版标注。同一目录可交给 文体公益对比.py 合成。
func _initialize() -> void: run.call_deferred()
func capture(path: String,cam: Camera3D,n: Node3D,eye: Vector3,target: Vector3,world) -> void:
	world.player.global_position = n.to_global(eye)
	world._surround(true)
	cam.look_at_from_position(n.to_global(eye),n.to_global(target))
	for i in 45: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)

func wait_for(test: Callable,seconds: float) -> bool:
	for i in int(120*seconds):
		if test.call(): return true
		await physics_frame
	return false

func run() -> void:
	if not OS.has_environment("DREAM_TEST") or DisplayServer.get_name()=="headless":
		quit(2)
		return
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	seed(7)
	var args := OS.get_cmdline_user_args()
	var tag: String = args[0] if args.size()>0 else "后"
	var folder: String = args[1] if args.size()>1 else ProjectSettings.globalize_path("res://.godot/文体公益实拍")
	DirAccess.make_dir_recursive_absolute(folder)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	for i in 8: await physics_frame
	var ui = current_scene.get_node("界面")
	var w = ui.travel
	w.day_night.running = false
	w.arrange(true)
	w.day_night.hour = 10
	w.day_night.set_season(1)
	w.day_night.climate = Vector4.ZERO
	w.player.life.data.enabled = true
	w.player.set_physics_process(false)
	var cam := Camera3D.new()
	current_scene.add_child(cam)
	cam.current = true
	ui.hide()
	var park = w.city.get_node("星河乐园场务站")
	var vol = w.city.get_node("星华广场志愿服务站")
	# 都在同一开放世界实景里，玩家位置跟随相机以激活完整场景。
	w.player.global_position = park.to_global(Vector3(7.8,2.4,7.6))
	w._surround(true)
	park.post._try()
	park.post.piece.use(0)
	for i in 150: await physics_frame
	await capture(folder.path_join(tag+"_R5_乐园站整体.png"),cam,park,Vector3(7.8,2.4,7.6),Vector3(.1,1.35,0),w)
	await capture(folder.path_join(tag+"_R5_身高与教学座.png"),cam,park,Vector3(7.1,1.8,3.75),Vector3(4.15,1.08,-.05),w)
	await capture(folder.path_join(tag+"_R5_控制台.png"),cam,park,Vector3(-5.8,1.75,2.2),Vector3(-3.67,1.07,-.3),w)
	w.day_night.hour = 18.3
	await capture(folder.path_join(tag+"_R5_傍晚站灯.png"),cam,park,Vector3(7.8,2.4,7.6),Vector3(.1,1.35,0),w)
	# 恢复白天，同一实体任务进入运行后再取清扫区/入口的画面。
	w.day_night.hour = 10
	await wait_for(func(): return park.measure_text.text!="测量中",5)
	park.post.piece.use(1)
	park.post.piece.use(3)
	await wait_for(func(): return absf(park.restraint.rotation.x)<.02 and not park.ship.running,70)
	park.post.piece.use(4)
	if await wait_for(func(): return park.post.piece.stage==4,5):
		await capture(folder.path_join(tag+"_R5_清扫分类区.png"),cam,park,Vector3(8.5,2.0,3.0),Vector3(6.1,.60,.90),w)
	await capture(folder.path_join(tag+"_R5_园路入口.png"),cam,park,Vector3(-6.2,2.3,4.5),Vector3(-6.8,1.0,-2.9),w)
	park.post.reset()
	w.day_night.hour = 10
	w.player.global_position = vol.to_global(Vector3(6.5,2.5,7.6))
	w._surround(true)
	vol.post._try()
	vol.post.piece.use(0)
	# 第三轮需用户按实体板确认；第二轮基准无此步骤，本脚本兼容两版。
	if vol.has_method("_map_route"): vol.post.piece.use(3+vol.post.piece.variant)
	await capture(folder.path_join(tag+"_S8_志愿服务站.png"),cam,vol,Vector3(6.5,2.5,7.6),Vector3(.1,1.2,0),w)
	await capture(folder.path_join(tag+"_S8_导览台.png"),cam,vol,Vector3(1.9,1.95,1.8),Vector3(1.12,.96,-.07),w)
	await capture(folder.path_join(tag+"_S8_北段导览牌.png"),cam,vol,Vector3(-5.6,1.95,3.2),Vector3(-4.25,1.51,-.56),w)
	vol.post.piece.use(1)
	await capture(folder.path_join(tag+"_S8_游客接图.png"),cam,vol,Vector3(5.1,1.85,3.75),Vector3(3.1,1.1,1.6),w)
	var at: Vector3 = vol.marker.position
	await capture(folder.path_join(tag+"_S8_双面路牌.png"),cam,vol,at+Vector3(1,1.7,2.1),at+Vector3(0,1.25,0),w)
	vol.post.reset()
	quit()
