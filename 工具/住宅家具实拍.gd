extends "res://工具/住宅家具实测.gd"
## 本地图形会话，DREAM_TEST=1 APPDATA=隔离目录 --windowed --resolution 1280x720。
var camera:Camera3D
func run()->void:
	if DisplayServer.get_name()=="headless":quit(2);return
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.godot/住宅家具实拍"))
	await super()
func photo(title:String,at:Vector3,to:Vector3)->void:
	if not is_instance_valid(camera):
		camera=Camera3D.new();current_scene.add_child(camera);camera.far=50
	camera.look_at_from_position(at,to)
	ui.hide();camera.current=true
	for i in 10:await RenderingServer.frame_post_draw
	var e:=root.get_texture().get_image().save_png("res://.godot/住宅家具实拍/"+title+".png")
	check(e==OK,title+"实际实拍")
	p.cam.current=true;ui.show()
