extends SceneTree
## 按手机 20:9 的比例拍触屏界面，存到 .godot/触屏截图/。APPDATA 指向空目录，免得碰到真存档。
## Godot_console.exe --path . --audio-driver Dummy --windowed --resolution 1600x720 --rendering-method mobile --script res://工具/触屏截图.gd -- 改后
const Story := preload("res://脚本/人生档案.gd")
const Saves := preload("res://脚本/存档.gd")
var out := "res://.godot/触屏截图/"

func _initialize() -> void:
	OS.set_environment("DREAM_TEST", "1")
	OS.set_environment("DREAM_TOUCH", "1")
	run.call_deferred()

func frames(n: int) -> void:
	for i in n: await physics_frame
	for i in 3: await process_frame

func shot(title: String) -> void:
	await frames(12)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(out + title + ".png"))
	print("截图 ", title)

## 季节、天气、时刻都定住，改前改后才好比
func still(ui) -> void:
	seed(7)
	ui.settings.change("season", 1)
	ui.settings.change("weather", 1)
	ui.day_night.hour = 11.0
	ui.day_night.running = false

func world() -> Node:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1600, 720)
	await frames(90)
	return current_scene.get_node("界面")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	out += (args[0] if args else "改后") + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	root.size = Vector2i(1600, 720)
	var ui = await world()
	still(ui)
	await create_timer(3).timeout
	await shot("自由探索")
	var pad = ui.get_node("触控")
	pad.more = true
	await shot("更多")
	seed(7)
	Saves.fresh_life = true
	ui = await world()
	var p: Player = ui.player
	var life = ui.life_story
	for i in 400:
		if life.active() and not p.locked: break
		await physics_frame
	await shot("婴儿")
	while ui.travel._busy: await physics_frame
	var s: Dictionary = life.s
	var day: DayNight = ui.day_night
	day.date = floori(Time.get_unix_time_from_datetime_string("2026-10-11") / 86400.0)  # 定在同一天，光线才好比
	while not Story.school_day(day.date) or not life.schoolday.monday(): day.date += 1
	s.seed = 43210
	s.born = day.date - int(7.3 * 365.25)
	s.last = day.date - 1
	day.hour = 6.5
	life._restored()
	ui.settings.change("weather", 1)
	await life.go_home()
	await frames(20)
	s.hw = ["数学", "语文"]
	s.hw_day = day.date
	life.home_scenes.refresh()
	await shot("小学生在家")
	life.home_scenes._sit_homework()
	await create_timer(2).timeout
	await shot("写作业")
	life.home_scenes.stand()
	await life.go_school()
	await frames(10)
	var room: Node3D = life.classroom
	var at: Vector3 = room.seats[room.my_seat]
	p.global_position = room.room.to_global(Vector3(at.x + 0.6, 0.3, at.z + 0.95))
	day.hour = 7.9
	for i in 600:
		if not room.mates.is_empty(): break
		await process_frame
	room.sit()
	day.hour = 8.02
	ui.settings.change("weather", 1)
	await create_timer(4).timeout
	await shot("上课")
	quit()
