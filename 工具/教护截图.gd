extends SceneTree
## 在有桌面渲染的设备上实际游戏同视角前/后截图。
## DREAM_TEST=1 XDG_DATA_HOME=.godot/test/教护截图 godot --path . --windowed --resolution 1280x720 --script res://工具/教护截图.gd
func _initialize() -> void: run.call_deferred()

func run() -> void:
	if OS.get_environment("DREAM_TEST")!="1" or DisplayServer.get_name()=="headless":
		push_error("请在有显示的桌面设备上开窗口运行，设置 DREAM_TEST=1")
		quit(2)
		return
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	seed(7)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	for i in 8: await physics_frame
	var ui=current_scene.get_node("界面")
	var w=ui.travel
	w.day_night.running=false
	w.day_night.hour=10.2
	w.arrange(true)
	var p=w.player
	p.life.data.enabled=true
	p.set_physics_process(false)
	var cam:=Camera3D.new()
	current_scene.add_child(cam)
	cam.current=true
	ui.hide()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.godot/教护实拍"))
	for u in w.city.units:
		if not u.name in ["星河小学教学助理","附属医院护理助理"]: continue
		var view:=Vector3(3.75,1.73,-1.2) if not u.care else Vector3(.65,1.7,-2.2)
		var toward:=Vector3(-3.85,1.45,-5.9) if not u.care else Vector3(-1.35,1.25,-4.5)
		p.global_position=u.to_global(view)
		w._surround(true)
		cam.look_at_from_position(u.to_global(view),u.to_global(toward))
		for i in 30: await RenderingServer.frame_post_draw
		u.visible=false
		for i in 4: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/教护实拍/"+String(u.name)+"-改前.png")
		u.visible=true
		u.post._try()
		if not u.care and u.post.piece:
			u.show_result(u.post.piece,1)
		for i in 25: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/教护实拍/"+String(u.name)+"-改后.png")
		u.post.reset()
	quit()
