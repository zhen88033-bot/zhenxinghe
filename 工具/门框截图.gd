extends SceneTree
## 拍东院北房两扇屋门的门框，和两户邻居的院门口，存在 .godot/门框截图/，比对改动前后用。
## 不能加 --headless：& Godot_console.exe --path . --windowed --audio-driver Dummy --script res://工具/门框截图.gd
## 只拍某几张：-- 中门 人家24
const SHOTS := [
	# 名字, 局部坐标, 朝向, 俯仰（度）, 相对谁（不写就是东院）
	["中门", Vector3(7.4, 1.6, -5.6), 17.0, -5.0],
	["中门上角", Vector3(6.75, 1.6, -7.0), 25.0, 22.0],
	["中门门槛", Vector3(6.75, 1.6, -6.9), 18.0, -48.0],
	["中门屋里", Vector3(6.6, 1.6, -10.4), 180.0, -8.0],
	["东门", Vector3(14.0, 1.6, -5.9), 17.0, -5.0],
	["人家24", Vector3(0.3, 1.6, 2.4), 5.0, -38.0, "村子/人家/人家24/大门"],
	["人家24院里", Vector3(0.3, 1.6, -3.0), 180.0, -38.0, "村子/人家/人家24/大门"],
	["人家56", Vector3(0.3, 1.6, 2.4), 5.0, -38.0, "村子/人家/人家56/大门"],
	["人家56院里", Vector3(0.3, 1.6, -3.0), 180.0, -38.0, "村子/人家/人家56/大门"],
]
var out := "res://.godot/门框截图/"

func _initialize() -> void:
	OS.set_environment("DREAM_TEST", "1")
	run.call_deferred()

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var world: Travel = current_scene.get_node("界面").travel
	var day := world.day_night
	var east: Node3D = current_scene.get_node("东院")
	day.running = false
	current_scene.get_node("界面").hide()
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280, 720)
	var player := world.player
	player.flying = true
	day.set_season(1)
	day.preview = 2
	day.hour = 11.0
	var only := OS.get_cmdline_user_args()
	for s in SHOTS:
		if only.size() and not s[0] in only: continue
		var at: Node3D = current_scene.get_node(s[4]) if s.size() > 4 else east
		if s.size() > 4:   # 敞开院门，看得见门槛
			for d in at.get_children(): if d is Door: d.restore_open(true)
		player.global_position = at.to_global(s[1]) - Vector3.UP * 1.5
		player.look_to(at.global_rotation.y + deg_to_rad(s[2]), deg_to_rad(s[3]))
		player.velocity = Vector3.ZERO
		for i in 60: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out + s[0] + ".png")
		print("拍好 ", s[0])
	quit()
