extends SceneTree
## 第三人称骑三轮车的实拍。要开窗口，不能加 --headless：
##   DREAM_TEST=1 APPDATA=.godot/test/… godot --path . --windowed --resolution 960x540 --audio-driver Dummy --script res://工具/三轮车骑手截图.gd -- 改后
## 图存到 .godot/三轮车骑手/。
var out := ProjectSettings.globalize_path("res://.godot/三轮车骑手/")
var tag := "改后"
var p: Player

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func run() -> void:
	if not OS.get_cmdline_user_args().is_empty(): tag = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui := current_scene.get_node("界面")
	p = ui.player
	ui.day_night.running = false
	ui.day_night.preview = 2   # 夏天晴天，改前改后才好比
	ui.day_night.hour = 10.0
	p.preferences.car_distance = 3.0
	p.preferences.recenter = false
	p.third_person = true
	ui.hide()
	var trike := current_scene.get_node("东院/大门/三轮车") as Trike
	trike.global_transform = Transform3D(Basis(Vector3.UP,-PI/2),Vector3(59,0.05,34))
	p.global_position = trike.global_position+Vector3(2,0,0)
	for i in 60: await physics_frame
	trike.mount(p,false)
	await look(trike,"1身后",0.0,-0.2,0.0)
	await look(trike,"2斜前",PI*0.75,-0.15,0.0)
	# 近处另架一台相机，看屁股、手、脚对不对得上
	var near := Camera3D.new()
	near.fov = 45
	current_scene.add_child(near)
	for q in [["3近侧",Vector3(0.6,1.2,2.6),0.0],["4近左转",Vector3(2.4,1.7,-1.6),0.7],["5近右转",Vector3(-0.9,2.1,-2.0),-0.7],["6工服",Vector3(2.0,1.3,2.0),0.0]]:
		if q[0]=="6工服": p._avatar.uniform("环卫工")
		await look(trike,q[0],0.0,-0.2,q[2],near,q[1])
	p.cam.make_current()
	p._avatar.uniform("")
	p.look_to(trike.yaw()+PI*0.6,-0.15)
	# 真的开起来
	for i in 60:
		p.set_physics_process(false)
		p._ride_move(1,0.4,false,1.0/60)
		await physics_frame
	p.set_physics_process(true)
	await shot("7开着")
	trike.speed = 0
	trike.leave()
	for i in 30: await physics_frame
	await shot("8下车")
	quit()

func look(trike: Trike, title: String, yaw: float, pitch: float, steer: float, near: Camera3D = null, from := Vector3.ZERO) -> void:
	p.look_to(trike.yaw()+yaw,pitch)
	for i in 20: await physics_frame
	p.set_physics_process(false)
	trike.steer = steer
	trike._turn_wheels()
	p._follow(0.0)
	if near:
		near.look_at_from_position(trike.to_global(from),trike.to_global(Vector3(0.4,0.95,0)))
		near.make_current()
	for i in 3: await process_frame
	await shot(title)
	p.set_physics_process(true)

func shot(title: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out+tag+"_"+title+".png")
