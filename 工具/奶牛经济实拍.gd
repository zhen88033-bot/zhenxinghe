extends "res://工具/农业供货实拍.gd"
## 本机图形会话，DREAM_TEST=1 XDG_DATA_HOME=隔离目录 --windowed --resolution 1280x720。
func run()->void:
	if OS.get_environment("DREAM_TEST")!="1" or DisplayServer.get_name()=="headless" or not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		quit(2);return
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.godot/农业供货实拍/"))
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed;await frames(4)
	ui=current_scene.get_node("界面");travel=ui.travel;p=travel.player
	f=current_scene.get_node("农场");ui.day_night.running=false
	p.life.data.enabled=true;p.life.data.cash=1000
	ui.hide();current_scene.add_child(cam);cam.far=9000;cam.current=true
	p.set_physics_process(false)
	var a=f.areas["牧场"]
	await near(a,Vector3(14.1,.1,-15.6),9)
	await shot(a,Vector3(16.6,1.7,-14.2),Vector3(14.6,1.1,-16.2),"奶牛经营台和饲草")
	a._buy_feed();await frames(2)
	await shot(a,Vector3(13.8,1.6,-13.7),Vector3(14.1,1.1,-15.6),"实际持草包")
	p.global_position=a.to_global(Vector3(-10.5,.1,-28.1));a._feed_use()
	await frames(5)
	await shot(a,Vector3(-8.7,1.65,-27.2),Vector3(-10.5,.6,-29),"饲喂点与牛群")
	quit(1 if bad else 0)
