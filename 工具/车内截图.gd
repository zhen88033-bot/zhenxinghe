extends SceneTree
## 能开的车坐在驾驶位上的固定机位，改前改后各跑一遍好做对比。要开窗口，不能加 --headless：
##   DREAM_TEST=1 APPDATA=.godot/test/… godot --path . --windowed --audio-driver Dummy --script res://工具/车内截图.gd -- 改后 [皮卡 跑车 …]
## 图存到 .godot/车内/<改前|改后>_车名_机位.png
const OUT := "res://.godot/车内/"
const CARS := {"皮卡":"旷野/东院外皮卡","跑车":"旷野/东院外跑车","流星":"旷野/东院外流星","逐日":"旷野/东院外逐日","破晓":"旷野/东院外破晓"}
# 机位：眼睛挪多少，往哪儿看（车头 +X），几点，开不开灯
const SHOTS := [
	["正前", Vector3.ZERO, Vector3(1,-0.28,0.1), 11.0, false],
	["中控", Vector3(0,0,0.08), Vector3(1,-0.62,0.75), 11.0, false],
	["副驾", Vector3(0,0.04,0), Vector3(0.25,-0.45,1), 11.0, false],
	["全景", Vector3(-0.32,0.12,0.42), Vector3(1,-0.42,-0.05), 11.0, false],
	["夜里", Vector3.ZERO, Vector3(1,-0.34,0.25), 22.0, true],
	["操作", Vector3(-0.10,0.05,0.30), Vector3(1,-0.30,0.18), 11.0, false],   # 手套箱、遮阳板打开，摇下右窗，放着收音机
]
var cam := Camera3D.new()

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var args := OS.get_cmdline_user_args()
	var tag: String = args[0] if args.size() else "改后"
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui = current_scene.get_node("界面")
	var world: Travel = ui.travel
	var p: Player = world.player
	var day := world.day_night
	day.running = false
	day.set_season(1)
	day.preview = 2
	ui.hide()
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,800)
	cam.fov = 72
	cam.near = 0.03
	current_scene.add_child(cam)
	for title: String in CARS:
		if args.size() > 1 and not title in args.slice(1): continue
		var v := current_scene.get_node(CARS[title]) as DriveVehicle
		p.can_drive = true
		v.mount(p,false)
		p.look_to(v.yaw(),-0.05)
		for s in SHOTS:
			var cabin = v.get("cabin")
			if s[0]=="操作":
				if not cabin: continue
				for k in ["手套箱","遮阳板右","车窗右"]: if cabin.open.has(k): cabin.open[k] = true
				cabin.tune(1)
				cabin.hazard = true
				for i in 60: await process_frame
			day.hour = s[3]
			v.lamp = s[4]
			var eye: Transform3D = v.get_node("车架/眼睛").global_transform
			cam.global_position = eye*s[1]
			cam.look_at(cam.global_position+v.global_basis*s[2])
			cam.make_current()
			for i in 40: await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OUT+"%s_%s_%s.png"%[tag,title,s[0]])
		v.release()
		print("拍好 ",title)
	quit()
