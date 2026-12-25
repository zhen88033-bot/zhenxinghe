extends "res://工具/初中截图.gd"
## 各片高中的固定机位截图。要开窗口渲染，不能加 --headless；不锁鼠标、不开全屏。
## 用法（APPDATA 指向 .godot/test/ 下的空目录，DREAM_TEST=1）：
## Godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/片区高中截图.gd -- 标签 [校名头两个字，默认第一所] [只拍名字里带这几个字的]
## 图存到 .godot/片区高中截图/<标签>/。
const SHOTS := [
	["校门", 9.5, Vector3(6,1.7,6.5), Vector3(-3,5.4,-14), 70],
	["前院", 9.5, Vector3(24,1.75,-4), Vector3(-12,8,-46), 72],
	["食堂外", 10.0, Vector3(-20,1.75,-100), Vector3(-46,2.6,-84), 72],
	["食堂里", 12.0, Vector3(-46.5,1.75,-101), Vector3(-60,1.3,-82), 78],
	["打饭窗口", 12.0, Vector3(-57.5,1.75,-91.5), Vector3(-63,1.5,-84), 72],
	["教室", 10.0, Vector3(-3.7,1.75,-57), Vector3(-13,1.4,-51.5), 76],
	["球场", 16.0, Vector3(8,1.9,-69), Vector3(36,2,-96), 70],
	["实验楼", 10.0, Vector3(40,1.75,-70), Vector3(54,4,-86), 62],
	["操场", 16.0, Vector3(-58,3.0,-116), Vector3(20,0.5,-146), 68],
	["俯瞰", 9.5, Vector3(-105,85,-215), Vector3(2,0,-85), 58],
	["夜前院", 20.0, Vector3(24,1.75,-4), Vector3(-12,8,-46), 72],
	["晚自习", 20.0, Vector3(-3.7,1.75,-57), Vector3(-13,1.4,-51.5), 76],
]

func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		print("请把 APPDATA 指向 .godot/test/ 下的空目录再跑")
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	out = "res://.godot/片区高中截图/%s/" % (args[0] if args else "现在")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui := current_scene.get_node("界面")
	travel = ui.travel
	travel.day_night.running = false
	travel.player.set_physics_process(false)
	travel.arrange(true)
	travel.day_night.date = travel.day_night.day_of(2026,9,8)
	ui.hide()
	current_scene.add_child(cam)
	cam.far = 4000
	cam.current = true
	var who: String = args[1] if args.size()>1 else ""
	var only: String = args[2] if args.size()>2 else ""
	for q in travel.city.seniors.list:
		if who and not q.name.begins_with(who): continue
		travel.player.global_position = travel.city.to_global(q.at*Vector3(0,0.3,6))
		var t := Time.get_ticks_msec()
		while q.node==null or q.job>=0 or not q.node.ready_now: await physics_frame
		print(q.name," 搭好用了 ",Time.get_ticks_msec()-t," 毫秒")
		for v in SHOTS:
			if only and not only in v[0]: continue
			await campus(q.node,[v],"",q.name)
		break
	quit()

## 屋里要等同学、师傅一个个来齐
func shot(title: String, wait := 20) -> void:
	await super(title,260 if title.right(3) in ["食堂里","饭窗口","晚自习"] or title.ends_with("教室") else wait)
