extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	if OS.get_environment("DREAM_TEST")!="1" or not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		quit(2)
		return
	var w: Travel
	var p: Player
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	change_scene_to_file("res://场景/主场景.tscn");await scene_changed
	var ui=current_scene.get_node("界面")
	w=ui.travel;p=w.player
	for i in 18:await physics_frame
	w.arrange(true);w.day_night.running=false;w.day_night.date=20000;w.day_night.hour=12
	p.life.data.city.car=true
	for i in 25:await physics_frame
	var street:=w.city.get_node("星华商业街")
	var car:DriveVehicle
	for v in get_nodes_in_group("自驾车"):
		if v is DriveVehicle and v.model=="私家车":car=v;break
	if car==null:quit(3);return
	ui.hide()
	var room:Node3D=street.rooms["汽修店"]
	car.global_position=room.to_global(Vector3(0,0,12.7))
	car.global_rotation.y=room.global_rotation.y-PI/2
	car.show()
	p.global_position=car.to_global(Vector3(6,0,6))
	w.city.follow(p.global_position)
	var cam:=Camera3D.new()
	current_scene.add_child(cam)
	cam.fov=47
	cam.current=true
	for i in 20:await physics_frame
	cam.global_position=car.to_global(Vector3(4.4,2.35,4.7))
	cam.look_at(car.to_global(Vector3(.15,1.45,0)))
	# 同一车况关闭新增效果，保留原版外观，镜头固定。
	car.damage_fx.set_process(false)
	car.condition=55
	await snap("before",6)
	car.damage_fx.set_process(true)
	await snap("dent",6)
	car.condition=30
	await snap("smoke",50)
	car.impact_damage(32.0)
	await snap("fire",78)
	await snap("blast",109)
	await snap("wreck",150)
	quit()

func snap(tag:String,frames:int):
	for i in frames:await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/test/carfx/"+tag+".png")
