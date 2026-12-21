extends SceneTree
## 给布袋沟拍一组固定机位的截图，存在 .godot/村子截图/，用来比对改动前后。
## 不能加 --headless，要加 --windowed：& Godot_console.exe --path . --windowed --resolution 1600x900 --audio-driver Dummy --script res://工具/村子截图.gd
## 只拍某几张：-- 巷子 空地
const SHOTS := [
	# 名字, 村子坐标, 朝向（度，0 朝 -Z 北，正数往西转）, 俯仰（度）, 时辰, 季节（0 春 1 夏 2 秋 3 冬）, 天气（见 昼夜.gd 的 weather）
	["俯瞰", Vector3(330, 40, 330), 10.0, -30.0, 15.5, 1, 2],
	["巷子", Vector3(70, 1.6, 51.5), -95.0, -3.0, 16.5, 1, 2],
	["标语", "人家/人家08/标语", 9.0, 0.0, 10.0, 1, 2],
	["羊圈", Vector3(9, 4.0, -84), Vector3(7, 0.5, -94), 0.0, 9.0, 1, 2],
	["机井", Vector3(100, 2.2, -282), Vector3(120, 1.2, -264), 0.0, 8.5, 1, 2],
	["井房", "田野/机井房", 6.0, 8.0, 8.5, 1, 2],
	["暖廊", Vector3(-12, 3.2, -99.5), Vector3(-17, 1.2, -107), 0.0, 15.0, 1, 2],
	["屋檐", Vector3(345, 4.5, 262), 20.0, -12.0, 10.0, 1, 2],
	["后墙", Vector3(330, 1.6, 207), 160.0, 3.0, 14.0, 1, 2],
	["空地", Vector3(60, 1.6, 252), 10.0, -2.0, 17.5, 1, 2],
	["村边", Vector3(122, 1.8, -250), 175.0, -4.0, 9.0, 1, 2],
	["夜巷", Vector3(70, 1.6, 51.5), -95.0, 0.0, 21.5, 1, 2],
	["冬巷", Vector3(300, 1.6, 258), -90.0, -2.0, 11.0, 3, 7],
]
var out := "res://.godot/村子截图/"

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var only := Array(OS.get_cmdline_user_args()).filter(func(a): return not a.begins_with("--"))
	var tag := "后" if "--after" in OS.get_cmdline_user_args() else "前"
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var world: Travel = current_scene.get_node("界面").travel
	var day := world.day_night
	var village: Node3D = current_scene.get_node("村子")
	day.running = false
	current_scene.get_node("界面").hide()
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1600, 900)
	var player := world.player
	player.flying = true
	for s in SHOTS:
		if only.size() and not s[0] in only: continue
		day.set_season(s[5])
		day.preview = s[6]
		day.hour = s[4]
		var at: Vector3
		var yaw: float
		var pitch := deg_to_rad(s[3])
		if s[1] is String:  # 对着某个节点的正面，退开 s[2] 米
			var n: Node3D = village.get_node(s[1])
			var bz := n.global_basis.z.normalized()
			at = n.global_position + bz * s[2]
			at.y = 1.6
			yaw = atan2(bz.x, bz.z)
		else:
			at = village.to_global(s[1])
			yaw = deg_to_rad(s[2]) if s[2] is float else 0.0
			if s[2] is Vector3:  # 看向某一点
				var d: Vector3 = village.to_global(s[2]) - at
				yaw = atan2(-d.x, -d.z)
				pitch = atan2(d.y, Vector2(d.x, d.z).length())
		player.global_position = at - Vector3.UP * 1.5
		player.look_to(yaw, pitch)
		player.velocity = Vector3.ZERO
		for i in 60: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out + s[0] + "_" + tag + ".png")
		print("拍好 ", s[0])
	quit()
