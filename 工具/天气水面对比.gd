extends SceneTree
## 视觉回归：实际主世界河湖及云层。窗口版输出同机位晴/雨/雨后/雪/梦截图；headless 仅验证资源和天气，不能验证像素或 GPU 性能。
## DREAM_TEST=1 godot --path . --windowed --resolution 1280x720 --fixed-fps 30 --audio-driver Dummy --script res://工具/天气水面对比.gd -- 改前
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, title: String) -> void:
	print("通过 " if ok else "失败 ", title)
	if not ok:
		failed += 1

func run() -> void:
	if OS.get_environment("DREAM_TEST") != "1":
		push_error("必须用 DREAM_TEST=1，避免影响存档和鼠标")
		quit(2)
		return
	if not OS.get_user_data_dir().replace("\\", "/").contains("/.godot/test/"):
		push_error("APPDATA 或 XDG_DATA_HOME 必须指向 .godot/test/ 下的隔离目录")
		quit(2)
		return
	seed(20261229)
	var headless := DisplayServer.get_name() == "headless"
	var args := OS.get_cmdline_user_args()
	var tag := args[0] if not args.is_empty() else "现在"
	var out := "res://.godot/天气水面对比/%s/" % tag
	if not headless:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1280, 720)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui := current_scene.get_node("界面")
	var travel: Travel = ui.travel
	var day: DayNight = ui.day_night
	day.running = false
	travel.arrange(true)
	travel.player.set_physics_process(false)
	travel.set_physics_process(false)
	ui.hide()
	var river := travel.city.get_node_or_null("水/河湖") as MeshInstance3D
	var cloud := current_scene.get_node_or_null("星空/辉光与云") as MeshInstance3D
	var water_mat := river.mesh.surface_get_material(0) as ShaderMaterial if river and river.mesh else null
	var cloud_mat := cloud.material_override as ShaderMaterial if cloud else null
	check(water_mat != null and water_mat.shader != null and water_mat.shader.resource_path.ends_with("水面.gdshader"), "实际市区河湖加载水面 shader")
	check(water_mat != null and water_mat.get_shader_parameter("noise_tex") != null, "实际河湖噪声贴图绑定")
	check(cloud_mat != null and cloud_mat.shader != null and cloud_mat.shader.resource_path.ends_with("星带与云.gdshader"), "实际星空云层加载 shader")
	check(cloud_mat != null and cloud_mat.get_shader_parameter("sky_cube") != null, "实际云层天空贴图绑定")
	var cam := Camera3D.new()
	cam.far = 5000.0
	cam.fov = 65.0
	current_scene.add_child(cam)
	cam.make_current()
	var from := Vector3(367, 3.2, 9938)
	var target := Vector3(358, 0.5, 9912)
	travel.player.global_position = travel.city.to_global(from)
	cam.look_at_from_position(travel.city.to_global(from), travel.city.to_global(target))
	travel._surround(true)
	# 同一天/同一机位；晴天、雨天、雨后、冬季与梦境都需在窗口实拍检查。
	for state in [["晴天", 7, 2, 12.0], ["雷雨", 7, 3, 12.0], ["雨后", 7, 4, 12.0], ["晴雪", 1, 7, 12.0], ["晚霞", 7, 2, 19.0], ["梦境", 7, 2, 0.0]]:
		day.date = DayNight.day_of(2027, state[1], 15)
		day.preview = state[2]
		day.hour = state[3]
		day.dream = 1.0 if state[0] == "梦境" else 0.0
		travel._surround(true)
		check(day.weather_mode == state[2], state[0] + " 天气预览")
		check((day.sky_state.y > 0.0) == (state[0] == "雷雨"), state[0] + " 雷雨视觉输入")
		check((day.sky_state.z > 0.0) == (state[0] == "雨后"), state[0] + " 雨后视觉输入")
		check((day.climate.w > 0.0) == (state[0] == "晴雪"), state[0] + " 冰雪视觉输入")
		if headless:
			await physics_frame
			continue
		for i in 45:
			travel.player.global_position = travel.city.to_global(from)
			cam.look_at_from_position(travel.city.to_global(from), travel.city.to_global(target))
			await RenderingServer.frame_post_draw
		var shot := root.get_texture().get_image()
		check(shot != null and not shot.is_empty(), state[0] + " 真实窗口截图")
		if shot != null and not shot.is_empty():
			check(shot.save_png(out + state[0] + ".png") == OK, state[0] + " 保存图片")
	print("天气水面检查：", failed, " 失败；", "仅 headless 资源与状态检查，无 GPU 实拍" if headless else out)
	quit(0 if failed == 0 else 1)
