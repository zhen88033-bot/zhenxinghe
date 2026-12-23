extends SceneTree
## 给东院拍一组固定机位的截图，存在 .godot/东院截图/，用来比对改动前后。
## 不能加 --headless：& Godot_console.exe --path . --audio-driver Dummy --script res://工具/东院截图.gd
## 只拍某几张：-- 院子 炕头
const SHOTS := [
	["北房近景", Vector3(8.7,1.6,-1.25), 27.0, -4.0, 21.5, 1, 2],
	["灶间", Vector3(5.86,1.57,-12.85), -90.0, -10.0, 21.0, 3, 7],
	["东墙棚", Vector3(11.9,1.58,-2.05), -34.0, 0.0, 18.0, 1, 2],
	# 名字, 东院局部坐标, 朝向（度，0 朝 -Z 北，正数往西转）, 俯仰（度）, 时辰, 季节（0 春 1 夏 2 秋 3 冬）, 天气（见 昼夜.gd 的 weather）
	["俯瞰", Vector3(9, 14, 14), 0.0, -38.0, 16.5, 1, 2],
	["院子", Vector3(4.5, 1.6, 4.5), -20.0, -6.0, 18.2, 1, 2],
	["晾衣", Vector3(6.2, 1.6, 3.8), 8.0, 4.0, 10.0, 1, 2],
	["麻雀", Vector3(9, 1.6, 6.5), 29.0, -15.0, 9.5, 1, 2],
	["檐下", Vector3(11, 1.6, -1.5), 30.0, -4.0, 21.0, 1, 2],
	["檐灯", Vector3(7.5, 1.7, -4.5), 22.0, 15.0, 22.5, 1, 2],
	["夜院", Vector3(12, 1.6, 5), 25.0, 6.0, 22.5, 1, 2],
	["菜园", Vector3(14, 1.6, 2), -100.0, -12.0, 7.5, 1, 2],
	["秋叶", Vector3(6.5, 1.6, 5.5), 58.0, 12.0, 15.5, 2, 5],
	["西间", Vector3(3.2, 1.5, -9.5), 110.0, -14.0, 22.0, 1, 2],
	["前屋", Vector3(4.95, 1.55, -10.9), -99.0, -6.0, 21.0, 3, 7],
	["炕屋", Vector3(11, 1.5, -9.5), 60.0, -12.0, 20.5, 3, 7],
	["冬夜", Vector3(4.5, 1.6, 4.5), -20.0, 8.0, 21.5, 3, 7],
]
var out := "res://.godot/东院截图/"

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var only := OS.get_cmdline_user_args()
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var world: Travel = current_scene.get_node("界面").travel
	var day := world.day_night
	var east: Node3D = current_scene.get_node("东院")
	day.running = false
	current_scene.get_node("界面").hide()
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1600,900)
	var player := world.player
	player.flying = true
	for s in SHOTS:
		if only.size() and not s[0] in only: continue
		day.set_season(s[5])
		day.preview = s[6]
		day.hour = s[4]
		player.global_position = east.to_global(s[1]) - Vector3.UP * 1.5
		player.look_to(east.global_rotation.y + deg_to_rad(s[2]), deg_to_rad(s[3]))
		player.velocity = Vector3.ZERO
		for i in 40: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out + s[0] + ".png")
		print("拍好 ", s[0])
	quit()
