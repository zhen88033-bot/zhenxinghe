extends "res://工具/重叠面测试.gd"
## 写字楼里有没有叠在一起会闪的面：打开一栋，查大堂和几层楼的墙、家具、吊顶、角落。要开窗口跑（无界面读不到批量楼房），先设 DREAM_TEST=1、APPDATA 指到空目录：
##   godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/写字楼叠面测试.gd -- 大堂|第几层…
##   godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/写字楼叠面测试.gd -- 拍 改后
## 可以几份同时跑。图存到 .godot/写字楼叠面/<名字>/
const Folk := preload("res://脚本/户籍.gd")

var tower: Node3D

# 大堂四面的外皮埋在裙楼里；楼上高过吊顶的给吊顶挡着，朝着楼芯肚子里的面埋在墙里
func hidden(title: String, at: Vector3, n: Vector3) -> bool:
	if title.begins_with("大堂"): return at.y > 4.19 or at.x * n.x > tower.wide / 2 - .02 and absf(n.x) > .9 or at.z > .24 and n.z > .9 or at.z < -tower.hz + .021 and n.z < -.9
	if absf(at.x) < tower.CX + .001 and at.x * n.x < 0 and at.z > 0 and at.z < tower.CZ: return true
	return at.y > tower.level(tower.storey) + tower.HT - .001

func _initialize() -> void:
	OS.set_environment("DREAM_TEST", "1")
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty(): args = ["大堂", "0", "1", "2"]
	change_scene_to_file("res://场景/主场景.tscn")
	for i in 20: await physics_frame
	var ui = current_scene.get_node("界面")
	var world: Travel = ui.travel
	var city := world.city
	var p: Player = ui.player
	var day: DayNight = world.day_night
	ui.hide()
	day.running = false
	day.set_season(1)
	day.preview = 2
	day.date = 20804
	day.hour = 10.5
	world.arrange(true)
	p.set_physics_process(false)
	var all := Folk.around(city, Vector2.ZERO, 6000, "towers")
	all.sort_custom(func(x, y): return x.high.size.x * x.high.size.z > y.high.size.x * y.high.size.z)
	var gate := Folk.lobby_step(all[0])
	p.global_position = city.to_global(Vector3(gate.x, .2, gate.y))
	for i in 60:
		city.follow(p.global_position)
		await physics_frame
	var o: Node3D = city.tenants.tower
	tower = o
	if args[0] == "拍": await shoot(o, p, city, args[1] if args.size() > 1 else "改后")
	else:
		for what in args:
			var from: Node = o.hall
			if what != "大堂":
				o.furnish(int(what))
				while o._later: o._process(0.0)
				from = o.room
			for mi: Node in from.find_children("*", "MeshInstance3D", true, false):
				if mi.mesh is ArrayMesh and mi.is_visible_in_tree(): check("%s·%s" % [what, mi.name], func(): return mi.mesh)
		print("写字楼叠面测试 ", "有要改的" if failed else "全过", "，查了 %d 样" % seen)
	unload_current_scene()
	await create_timer(.2).timeout
	quit(int(failed))

func shoot(o: Node3D, p: Player, city: City, title: String) -> void:
	var out := "res://.godot/写字楼叠面/%s/" % title
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var cam := Camera3D.new()
	current_scene.add_child(cam)
	cam.fov = 75
	cam.far = 9000
	var g := o.global_transform
	for n in 2:
		var y: float = o.level(n)
		p.global_position = g * Vector3(0, y + .1, -2)
		city.follow(p.global_position)
		for i in 60: await physics_frame
		for v in [["左角", Vector3(-4.6, 1.6, -2.6), Vector3(-3.1, 1.1, 0)], ["左角近", Vector3(-3.9, .9, -1.1), Vector3(-3.15, .5, 0)], ["右角", Vector3(4.6, 1.6, -2.6), Vector3(3.1, 1.1, 0)], ["电梯厅", Vector3(-1.6, 1.7, -4.1), Vector3(-2.9, 1.0, 0)], ["后角", Vector3(-4.9, 1.6, 6.6), Vector3(-3.1, 1.2, 4.5)]]:
			cam.look_at_from_position(g * (v[1] + Vector3.UP * y), g * (v[2] + Vector3.UP * y))
			cam.current = true
			for i in 10: await physics_frame
			for i in 6: await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out + "%d%s.png" % [n, v[0]])
	print("拍好了")
