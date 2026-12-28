extends "res://工具/农民职业实测.gd"
## 有显卡和窗口时实际运行：DREAM_TEST=1 XDG_DATA_HOME=独立测试目录
## godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --fixed-fps 60 --script res://工具/农民职业实拍.gd
var camera:Camera3D
func run()->void:
	if DisplayServer.get_name()=="headless":print("实际实拍需要图形窗口");quit(2);return
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.godot/农民职业实拍/"))
	await super()
func photo(title:String,at:Vector3,look:Vector3)->void:
	if not is_instance_valid(camera):
		camera=Camera3D.new();current_scene.add_child(camera);camera.far=9000
	camera.look_at_from_position(at,look)
	ui.hide();camera.current=true
	for i in 20:await RenderingServer.frame_post_draw
	var err:=root.get_texture().get_image().save_png("res://.godot/农民职业实拍/"+title+".png")
	print(title," 实拍 ",err)
	if err!=OK:failed+=1
	p.cam.current=true;ui.show()
