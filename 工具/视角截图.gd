extends SceneTree
## 第三人称环顾和自动回正的实拍。要开窗口，不能加 --headless：
##   DREAM_TEST=1 APPDATA=.godot/test/… godot --path . --windowed --resolution 960x540 --audio-driver Dummy --script res://工具/视角截图.gd -- 改后
## 图存到 .godot/视角截图/。
func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func run() -> void:
	var tag: String = (OS.get_cmdline_user_args()+PackedStringArray(["改后"]))[0]
	var out := ProjectSettings.globalize_path("res://.godot/视角截图/")
	DirAccess.make_dir_recursive_absolute(out)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui := current_scene.get_node("界面")
	var p: Player = ui.player
	ui.day_night.running = false
	ui.day_night.hour = 10.0
	p.third_person = true
	var start := p._yaw
	p.look_to(start,-0.12)
	for i in 150: await physics_frame
	await shot(out+tag+"_1站着")
	# 跟真转鼠标走同一条路，半秒转过 110 度
	for i in 30:
		p._mouse_look(Vector2(-deg_to_rad(110)/30/p.mouse_sense,0))
		await physics_frame
	await shot(out+tag+"_2转视角")
	for i in 240: await physics_frame
	await shot(out+tag+"_3停手四秒")
	print("镜头偏了 %.0f 度，身子转了 %.0f 度"%[rad_to_deg(angle_difference(start,p._yaw)),rad_to_deg(angle_difference(start,p._avatar.rotation.y))])
	quit()

func shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path+".png")
