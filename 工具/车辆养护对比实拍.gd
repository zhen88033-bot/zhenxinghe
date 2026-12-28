extends SceneTree
## 把本脚本也复制到 55bbdab（改前）工作区；两次使用相同窗口分辨率、固定时刻、视角和车辆。
## DREAM_TEST=1 <隔离 XDG> godot --windowed --resolution 1280x720 --script res://工具/车辆养护对比实拍.gd -- 前|后 <绝对目录>
var w:Travel
var p:Player
var cam:Camera3D
var caption:Label
var folder:=""
var side:=""
func _initialize()->void:run.call_deferred()
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if OS.get_environment("DREAM_TEST")!="1" or args.size()!=2 or args[0] not in ["前","后"] or DisplayServer.get_name()=="headless" or not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		quit(2);return
	side=args[0];folder=args[1]
	DirAccess.make_dir_recursive_absolute(folder)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	change_scene_to_file("res://场景/主场景.tscn");await scene_changed
	var ui=current_scene.get_node("界面")
	w=ui.travel;p=w.player
	w.arrange(true);w.day_night.running=false;w.day_night.date=20000;w.day_night.hour=12
	p.life.data.city.car=true
	for i in 25:await physics_frame
	var street:=w.city.get_node("星华商业街")
	var car:DriveVehicle
	for v in get_nodes_in_group("自驾车"):
		if v is DriveVehicle and v.model=="私家车":car=v;break
	if car==null:quit(3);return
	car.show()
	p.life.data.car=car.model;car.fuel=30;car.condition=55
	ui.hide()
	cam=Camera3D.new();cam.fov=64;cam.far=5000;current_scene.add_child(cam);cam.current=true
	var layer:=CanvasLayer.new();layer.layer=100;current_scene.add_child(layer)
	caption=Label.new();caption.position=Vector2(24,20)
	caption.add_theme_font_override("font",preload("res://资源/字体.tres"));caption.add_theme_font_size_override("font_size",28);layer.add_child(caption)
	var room:Node3D=street.rooms["加油站"]
	car.global_position=room.to_global(Vector3(-6,0,16.7))
	car.global_rotation.y=room.global_rotation.y+PI/2
	await shot(room,Vector3(-2,2.55,22.7),Vector3(-6,.9,14.5),"加油车位")
	room=street.rooms["汽修店"]
	car.global_position=room.to_global(Vector3(0,0,8.7))
	car.global_rotation.y=room.global_rotation.y+PI/2
	await shot(room,Vector3(5.0,2.7,13.3),Vector3(0,1.0,5.0),"维修临停")
	quit()
func shot(room:Node3D,eye:Vector3,focus:Vector3,title:String)->void:
	p.global_position=room.to_global(eye)
	p.velocity=Vector3.ZERO
	w.city.follow(p.global_position)
	for i in 20:await physics_frame
	cam.global_position=room.to_global(eye)
	cam.look_at(room.to_global(focus),Vector3.UP)
	caption.text="改"+side+" · "+title
	for i in 5:await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	if image and not image.is_empty():
		image.save_png(folder.path_join(title+"-"+side+".png"))
