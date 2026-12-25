extends SceneTree
## 能开的车的外观、驾驶位、开着门的样子，固定机位，改前改后各跑一遍好做对比。要开窗口，不能加 --headless：
##   DREAM_TEST=1 APPDATA=.godot/test/… godot --path . --windowed --audio-driver Dummy --script res://工具/车辆截图.gd -- 改后 [皮卡 警车 轿车 …]
## 图存到 .godot/车辆/<改前|改后>_车名_机位.png
const OUT := "res://.godot/车辆/"
const OWN := ["皮卡","跑车","流星","逐日","破晓"]
const Cars := preload("res://脚本/街车造型.gd")
var cam := Camera3D.new()
var world: Travel

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func _make(title: String) -> Node3D:
	var v: Node3D
	if title in OWN: v = load("res://物件/%s.tscn"%title).instantiate()
	elif title in ["警车","消防车"]:
		v = load("res://脚本/%s.gd"%title).make()
	elif ResourceLoader.exists("res://脚本/街车驾驶.gd"):
		v = load("res://脚本/街车驾驶.gd").of(title)
	else:   # 改前的街车不能开，直接摆模型
		v = Node3D.new()
		var frame := Node3D.new()
		frame.name = "车架"
		v.add_child(frame)
		var m := MeshInstance3D.new()
		m.mesh = Cars.model(title).mesh
		m.rotation.y = -PI/2
		m.set_instance_shader_parameter("coat",Color("f2b23c") if title=="出租" else Color("2c4a78"))
		frame.add_child(m)
		var eye := Marker3D.new()
		eye.name = "眼睛"
		var t: Dictionary = Cars.STYLES["轿车" if title=="出租" else title]
		eye.position = Vector3(-t.seats[0]-0.02,t.sit+0.67,-0.37)
		frame.add_child(eye)
	return v

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var args := OS.get_cmdline_user_args()
	var tag: String = args[0] if args.size() else "改后"
	var list: Array = args.slice(1) if args.size()>1 else OWN+["警车","消防车","出租","轿车","越野","两厢","面包","货车"]
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui = current_scene.get_node("界面")
	world = ui.travel
	var p := world.player
	var day := world.day_night
	day.running = false
	day.set_season(1)
	day.preview = 2
	ui.hide()
	root.size = Vector2i(1280,800)
	world.get_node("街上").set_physics_process(false)
	for a in world.get_node("街上").cars+world.get_node("街上").riders+world.get_node("街上").people: a.hide()
	var lot: Node3D = current_scene.get_node("旷野/东院外跑车")
	var at := lot.global_transform
	for t in OWN: current_scene.get_node("旷野/东院外"+t).hide()
	p.set_physics_process(false)
	p.global_position = at.origin+Vector3(0,30,0)
	p.hide()
	cam.near = 0.03
	current_scene.add_child(cam)
	for title: String in list:
		var v := _make(title)
		current_scene.add_child(v)
		v.global_transform = at
		if v is DriveVehicle: v.set_physics_process(false)
		var half := 2.3
		var tall := 1.45
		if v is DriveVehicle:
			half = v._shape.shape.size.x/2
			tall = v._shape.shape.size.y+0.4
		elif title in Cars.STYLES: half = Cars.STYLES[title].half
		var eye: Vector3 = v.get_node("车架/眼睛").position
		var mid := Vector3(0,tall*0.42,0)
		var l := half+1.5
		var shots := [["前",Vector3(l,tall*1.05,-l*0.82),mid,46,11.0],["侧",Vector3(0,tall*0.75,-l*1.75),mid,46,11.0],["后",Vector3(-l,tall*1.1,-l*0.82),mid,46,16.0],
			["座",eye,eye+Vector3(1,-0.28,0.10),72,11.0],["中控",eye+Vector3(-0.05,0.03,0.10),eye+Vector3(1,-0.55,0.75),72,11.0],["内",eye+Vector3(-0.35,0.05,-eye.z),eye+Vector3(1,-0.42,-eye.z),76,11.0],
			["后座",eye+Vector3(0.45,0.02,0.2),eye+Vector3(-1.0,-0.40,0.5),76,11.0],["夜",eye,eye+Vector3(1,-0.30,0.25),72,22.0]]
		if v.has_method("swing"): shots.append(["开门",Vector3(-0.6,tall*0.95,-half*1.55),Vector3(0.15,tall*0.5,0),50,11.0])
		for s in shots:
			day.hour = s[4]
			if v is DriveVehicle and v.get("cabin"):
				v.lamp = s[0]=="夜"
				v.cabin._shine(1.0 if s[0]=="夜" else 0.3)
			if s[0]=="开门": v.swing(-1,1.0)
			if v is DriveVehicle and v.get("cabin") and OS.has_environment("BLINK"):
				if not v.cabin._horn: v.cabin._build()
				for q in v.cabin._lamps: q.show()
			cam.fov = s[3]
			cam.global_position = v.global_transform*s[1]
			cam.look_at(v.global_transform*s[2])
			cam.make_current()
			for i in 14: await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OUT+"%s_%s_%s.png"%[tag,title,s[0]])
		v.free()
		print("拍好 ",title)
	quit()
