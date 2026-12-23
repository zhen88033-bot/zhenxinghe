extends SceneTree
## 给各个界面拍截图，存在 .godot/界面截图/，用来比对界面风格是否统一。
## 不能加 --headless：& Godot_console.exe --path . --audio-driver Dummy --windowed --resolution 1600x900 --script res://工具/界面截图.gd
## 只拍封面：-- 封面
var out := "res://.godot/界面截图/"

func _initialize() -> void:
	OS.set_environment("DREAM_TEST", "1")
	run.call_deferred()

func shot(name: String, frames := 6) -> void:
	for i in frames: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(out + name + ".png"))
	print("截图 ", name)

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var only := OS.get_cmdline_user_args()
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1600, 900)
	change_scene_to_file("res://场景/封面.tscn")
	await scene_changed
	root.mode = Window.MODE_WINDOWED
	await create_timer(1.6).timeout
	await shot("封面")
	var cover := current_scene
	cover.settings.open_menu()
	await shot("封面_设置")
	cover.settings.close_menu()
	if "封面" in only: return quit()
	# 进人生：投胎后打开人生面板、出行、地铁、课堂。
	const Saves := preload("res://脚本/存档.gd")
	Saves.fresh_life = true
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	root.mode = Window.MODE_WINDOWED
	for i in 120: await physics_frame
	var ui = current_scene.get_node("界面")
	var life = ui.life_story
	life._curtain = 0.0
	await shot("游戏", 20)
	if life:
		life.open()
		await shot("人生面板")
		life.page = "记事"
		life.refresh()
		await shot("人生记事")
		life.close()
	ui.daily.show_menu(true)
	await shot("生活面板")
	ui.daily.show_menu(false)
	ui.transport.open()
	await shot("出行")
	ui.transport.close()
	ui.metro.station = "星华广场"
	ui.metro.show()
	ui.metro.choose()
	await shot("地铁")
	for child in ui.metro.menu.get_children(): child.queue_free()
	ui.metro.menu.hide()
	ui.metro.phase = ui.metro.Phase.STREET
	ui.metro.hide()
	quit()
