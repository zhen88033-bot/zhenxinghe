extends SceneTree
## 使用隔离的 APPDATA（.godot/test/ 下），避免覆盖玩家偏好。
const Settings := preload("res://脚本/设置.gd")
var failed := false

func _initialize() -> void:
	OS.set_environment("DREAM_TEST", "1")
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)

func press(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)

func check_pages(s: Settings) -> void:
	s.open_menu()
	await process_frame
	var count := 0
	for i in s._tabs.get_tab_count() - 1:
		s._tabs.current_tab = i
		await process_frame
		await process_frame
		var page := s._tabs.get_current_tab_control()
		for key in Settings.PAGES[page.name]:
			var row: Control = s._rows[key][0].get_parent()
			if not row.visible: continue
			count += 1
			check(row.size.x <= page.size.x + 1, "选项超宽 " + key)
		check(page.size.y > 300, "页面高度 " + str(page.name))
	print("可见设置 ", count, "  分类 ", s._tabs.get_tab_count() - 1)
	s._tabs.current_tab = 0

func run() -> void:
	if not OS.get_user_data_dir().replace("\\", "/").contains("/.godot/test/"):
		quit(2)
		return
	# 帧率上限：[旧设置, 应该读成第几项]。1 是 30，3 是 60，6 是 120。没有 cap120_version 的，30 和 60 都升到 120 一次
	for q in [[{}, 6], [{"cap30_version":1, "cap":1, "fxaa":true}, 6],
			[{"fps200_version":1, "cap":10}, 6], [{"fps200_version":1, "cap30_restored":1, "cap":10}, 10],
			[{"fps200_version":1, "cap":0}, 0], [{"fps200_version":1, "cap":1}, 6], [{"cap":9}, 9], [{"fps120_version":1, "cap":6}, 6], [{"fps120_version":1, "cap":3}, 6], [{"fps200_version":1, "cap120_version":1, "cap":1}, 1], [{"fps200_version":1, "cap120_version":1, "cap":3}, 3], [{"fps120_version":1, "cap30_version":1, "cap":6}, 6]]:
		var old := ConfigFile.new()
		for key in q[0]: old.set_value("settings", key, q[0][key])
		old.save(Settings.FILE)
		var m := Settings.new()
		root.add_child(m)
		check(not m.v.taa and not m.v.fxaa and not root.use_taa and root.screen_space_aa == Viewport.SCREEN_SPACE_AA_DISABLED, "默认关闭两种抗锯齿")
		check(m.v.cap == q[1] and Settings.CAPS[m._defaults.cap] == 120 and Engine.max_fps == Settings.CAPS[q[1]], "帧率上限 " + str(q))
		m._flush()
		old.load(Settings.FILE)
		check(old.get_value("settings", "cap30_restored", 0) == 1 and old.get_value("settings", "cap") == q[1], "帧率上限存盘 " + str(q))
		m.free()
	# 自动稳帧：显卡拖慢就降档，见效留着，宽裕久了升回来；卡在处理器上不降
	var steady := preload("res://脚本/稳帧.gd").new()
	root.add_child(steady)
	steady.setup(true, 120, 1.0, true)
	check(Engine.physics_ticks_per_second == 120 and is_equal_approx(root.scaling_3d_scale, 1.0), "稳帧起步按原尺寸画、物理跟到 120")
	steady.judge(.5, 16.0, 15.0)
	check(steady.level == 2 and root.scaling_3d_scale < .8 and root.use_taa, "差得多一次降两档")
	steady.judge(.5, 8.33, 7.9)
	check(steady.level == 2, "够了就不再动")
	for i in 7: steady.judge(.5, 8.33, 4.0)
	check(steady.level == 2, "宽裕不久先不升")
	for i in 2: steady.judge(.5, 8.33, 4.0)
	check(steady.level == 1, "宽裕久了升一档")
	steady.judge(.5, 12.0, 7.5)
	steady.judge(.5, 12.0, 7.3)
	check(steady.level == 1, "降了没变快就退回去")
	steady.judge(.5, 12.0, 7.5)
	check(steady.level == 1, "退回去以后一阵子不再试")
	for i in 5: steady.judge(.5, 14.0, 4.0)
	check(Engine.physics_ticks_per_second == 60, "处理器跟不上时物理退回 60 步")
	steady.setup(false, 120, 1.0, false)
	check(Engine.physics_ticks_per_second == 60 and is_equal_approx(root.scaling_3d_scale, 1.0) and not root.use_taa, "关掉稳帧复原")
	# FSR 2：代替 TAA，稳帧升降都用它；没开稳帧也能用；比例超过 100% 时退回 TAA
	steady.setup(true, 120, 1.0, true, true)
	check(root.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR2 and not root.use_taa, "FSR 2 不降比例也开着，不叠 TAA")
	steady.judge(.5, 16.0, 15.0)
	check(steady.level == 2 and root.scaling_3d_scale < .8 and root.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR2, "稳帧降档仍用 FSR 2")
	steady.setup(false, 120, .7, false, true)
	check(root.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR2 and is_equal_approx(root.scaling_3d_scale, .7), "不开稳帧也能用 FSR 2")
	steady.setup(false, 120, 1.5, false, true)
	check(root.scaling_3d_mode == Viewport.SCALING_3D_MODE_BILINEAR and root.use_taa, "超采样时 FSR 2 退回 TAA")
	steady.setup(true, 120, .7, false)
	check(root.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR, "没开 FSR 2 时照旧用 FSR 1")
	steady.setup(false, 120, 1.0, false)
	check(root.scaling_3d_mode == Viewport.SCALING_3D_MODE_BILINEAR and not root.use_taa, "关掉 FSR 2 复原")
	steady.free()
	# 阴影和遮蔽：[旧设置, 应该开着阴影吗, 应该开着遮蔽吗]。上一版整组关掉的重新打开阴影，只迁移一次；改过的组合保留
	for q in [[{}, true, false], [{"fps200_version":1, "shadow":true, "ao":true}, true, true], [{"fps120_version":1, "shadow":false, "ao":false}, true, false], [{"fps120_version":1, "shadow":false, "ao":true}, false, true],
			[{"fps200_version":1, "shadow_version":1, "shadow":false, "ao":false}, true, false], [{"fps200_version":1, "shade_version":1, "shadow":false, "ao":false}, false, false]]:
		var old := ConfigFile.new()
		for key in q[0]: old.set_value("settings", key, q[0][key])
		old.save(Settings.FILE)
		var m := Settings.new()
		root.add_child(m)
		check(m.v.shadow == q[1] and m.v.ao == q[2], "阴影默认值 " + str(q))
		m._flush()
		old.load(Settings.FILE)
		check(old.get_value("settings", "shadow_version", 0) == 1 and old.get_value("settings", "shadow") == q[1], "阴影存盘 " + str(q))
		m.free()
	var cfg := ConfigFile.new()
	cfg.set_value("settings", "shoulder", 888)
	cfg.set_value("settings", "fov", "bad")
	cfg.save(Settings.FILE)
	var menu := Settings.new()
	root.add_child(menu)
	check(menu.v.shoulder == 2 and menu.v.fov == 72, "旧配置容错")
	await check_pages(menu)
	menu.change("follow", 4.75)
	menu.change("camera_key", 1)
	menu.change("use_key", 1)
	check(menu.v.use_key == 0, "禁止备用键冲突")
	menu.change("map_key", 2)
	menu.change("brightness", 120)
	menu.change("thunder", 30)
	menu.change("third", true)
	check(not menu.v.fsr2, "FSR 2 默认关闭")
	menu.change("taa", true)
	menu.change("fsr2", true)
	check(root.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR2 and not root.use_taa and not menu._sharpen.visible, "设置里打开 FSR 2")
	menu.close_menu()
	menu.free()
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var hud = current_scene.get_node("界面")
	var s: Settings = hud.settings
	var p: Player = hud.player
	check(p.third_person and p.preferences.follow == 4.75, "重载视角")
	check(s.v.fsr2 and root.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR2, "重载 FSR 2")
	s.change("fsr2", false)
	check(root.scaling_3d_mode != Viewport.SCALING_3D_MODE_FSR2 and root.use_taa, "关掉 FSR 2 换回 TAA")
	s.change("taa", false)
	check(is_equal_approx(s.day.world.environment.adjustment_brightness, 1.2), "重载亮度")
	check(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Thunder"))), .3), "雷声总线")
	press(KEY_3)
	check(not p.third_person, "备用视角键")
	var music: AudioStreamPlayer = root.get_node("BackgroundMusic")
	s.change("music", 50)
	check(is_equal_approx(music.volume_linear, .5) and music.stream != null and not music.stream_paused, "配乐音量")
	s.change("music", 0)
	check(music.stream_paused, "配乐关掉")
	s.change("minimap", false)
	hud.atlas.update_map(1, true)
	check(not hud.atlas.visible, "关闭小地图")
	press(KEY_4)
	check(hud.atlas.visible and hud.atlas.expanded, "备用地图键")
	press(KEY_4)
	check(not hud.atlas.expanded and not paused, "备用键关闭地图")
	s.change("weather", 4)
	check(s.day.quarter() == 1 and s.day.weather_mode == 3, "天气联动")
	s.change("flash", 0)
	s.change("rain", 0)
	var air = hud.travel.get_node("气象")
	check(air.thunder.bus == "Thunder" and air.bed.bus == "Weather", "天气声音路由")
	check(hud.daily.showtime.sound.bus == "Actions", "生活声音路由")
	air.storm_wait = 0
	air._physics_process(.1)
	check(s.day.flash == 0 and not air.layers[3].emitting, "关闭闪电和雨滴")
	s.change("hunger", 0)
	var food: float = p.life.data.needs[1]
	p.life.advance(1)
	check(food == p.life.data.needs[1], "饱腹消耗")
	s.change("invert_x", true)
	check(p.look_delta(Vector2.ONE).x < 0, "反转水平")
	s._rows.invert_x[3].pressed.emit()
	check(p.look_delta(Vector2.ONE).x > 0, "单项还原")
	hud._pause(true)
	for i in s._tabs.get_tab_count() - 1:
		s._tabs.current_tab = i
		s._reset_page()
	for key in s._rows:
		if key not in Settings.SESSION: check(s.v[key] == s._defaults[key], "整页还原 " + key)
	s.close_menu()
	cfg.load(Settings.FILE)
	check(not cfg.has_section_key("settings", "weather"), "天气不写入全局偏好")
	current_scene.free()
	await process_frame
	OS.set_environment("DREAM_TOUCH", "1")
	menu = Settings.new()
	root.add_child(menu)
	await check_pages(menu)
	check(not menu._rows.has("forward") and menu._rows.has("swipe"), "触屏选项")
	menu.change("swipe", 150)
	menu.change("pad_opacity", 60)
	menu._tabs.current_tab = menu._tabs.get_tab_idx_from_control(menu._tabs.get_node("触屏"))
	menu._reset_page()
	check(menu.v.swipe == 100 and menu.v.pad_opacity == 100, "触屏还原")
	menu.free()
	print("设置测试 ", "FAIL" if failed else "PASS")
	quit(int(failed))
