extends "res://工具/童年新增玩法实测.gd"
## 有显卡的电脑：DREAM_TEST=1 + 独立 XDG_DATA_HOME / APPDATA，
## godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/童年新增玩法实拍.gd
var camera: Camera3D
func run()->void:
	if DisplayServer.get_name()=="headless": print("实拍需实际游戏窗口");quit(2);return
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.godot/童年新增实拍/"))
	await super()
func photo(title:String,at:Vector3,look:Vector3)->void:
	if not is_instance_valid(camera):
		camera=Camera3D.new()
		current_scene.add_child(camera)
		camera.far=140
	camera.look_at_from_position(at,look)
	ui.hide()
	camera.current=true
	for i in 12: await RenderingServer.frame_post_draw
	var err:=root.get_texture().get_image().save_png("res://.godot/童年新增实拍/"+title+".png")
	print(title," 实拍 ",err)
	if err!=OK:fails+=1
	p.cam.current=true
	ui.show()
