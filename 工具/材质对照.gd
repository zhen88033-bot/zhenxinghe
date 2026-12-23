extends SceneTree
## 改材质前后各拍一遍，比较质感。默认正午、隐藏界面，固定五个视角：院子、新华广场、街景、便利店、地铁站厅。
## 图存在 .godot/材质/<视角>_<标签>.png，标签取环境变量 MAT_TAG（默认 now）。要用实际渲染器跑：
##   $env:MAT_TAG="before"; & 'C:\Godot\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe' --path . --windowed --resolution 1600x900 --audio-driver Dummy --script res://工具/材质对照.gd

var tag := "now"
var hour := 12.0  # 环境变量 MAT_HOUR 可改成别的钟点，比如 21 看夜景

func _initialize() -> void:
	OS.set_environment("DREAM_TEST", "1")
	tag = OS.get_environment("MAT_TAG") if OS.has_environment("MAT_TAG") else "now"
	if OS.has_environment("MAT_HOUR"): hour = OS.get_environment("MAT_HOUR").to_float()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.godot/材质"))
	run.call_deferred()

func shot(title: String) -> void:
	for i in 40: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/材质/%s_%s.png" % [title, tag])
	print("拍好 ", title)

func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var hud := current_scene.get_node("界面")
	var t: Travel = hud.travel
	var p := t.player
	var day := t.day_night
	day.running = false
	day.hour = hour
	for i in 32: await RenderingServer.frame_post_draw
	hud.hide()
	p.set_physics_process(false)
	var cam := p.get_node("镜头") as Camera3D
	# 院子
	cam.rotation.x = -0.2
	await shot("院子")
	# 新华广场：进城的地方
	t.arrange(true)
	day.hour = hour
	var gate := t.city.get_node("进城的地方") as Node3D
	p.global_position = gate.global_position
	p.look_to(gate.global_rotation.y, 0)
	t.city.follow(p.global_position)
	cam.rotation.x = 0.02
	await shot("广场")
	# 侧过身看两边的楼
	p.look_to(gate.global_rotation.y + 1.2, 0)
	cam.rotation.x = 0.12
	await shot("街景")
	# 便利店里
	var s := t.city.get_node("星华商业街")
	var shop: Node3D = s.rooms["便利店"]
	p.global_position = shop.to_global(Vector3(0, 0.1, 3.8))
	p.look_to(shop.global_rotation.y, 0)
	cam.rotation.x = -0.05
	await shot("便利店")
	# 回到广场再进地铁
	p.global_position = gate.global_position
	t.city.follow(p.global_position)
	await physics_frame
	hud.metro.second["星华广场"].use()
	for i in 10: await physics_frame
	await shot("站厅")
	quit()
