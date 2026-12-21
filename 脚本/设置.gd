extends CanvasLayer
## 每个场景一份。数值项依次为标题、默认值、下限、上限、步长、单位。
signal closed
signal save_asked
signal load_asked
static func mobile() -> bool:
	return OS.has_feature("android") or OS.has_environment("DREAM_TOUCH")

const MOBILE_DEFAULTS := {"fps":false, "cap":1, "scale":70, "msaa":0, "ao":false, "volume_fog":false, "distance":30, "shadow":false}
const FILE := "user://settings.cfg"
const CAPS := [0, 30, 45, 60, 75, 90, 120, 144, 165, 240]
const SESSION := ["season"]  # 只管眼下这一局，不存进设置文件、不随“恢复默认”重置
const MOONS := [-1, 0, 40, 90, 135, 180, 270, 318]  # 和“月相”的选项一一对应，度；-1 照电脑的日期算
const PAGES := {
	"显示": {
		"fps": ["帧率显示    F3", true],
		"ms": ["显示平均帧时", false],
		"corner": ["统计位置", 0, ["左上", "右上", "左下", "右下"]],
		"fullscreen": ["全屏    F11", true],
		"vsync": ["垂直同步", true],
		"cap": ["帧率上限", 0, ["不限", "30", "45", "60", "75", "90", "120", "144", "165", "240"]],
		"scale": ["3D 渲染比例", 100, 50, 150, 5, "%"],
		"msaa": ["多重采样", 1, ["关闭", "2×", "4×", "8×"]],
		"fxaa": ["快速抗锯齿 FXAA", false],
		"taa": ["时间抗锯齿 TAA", false],
	},
	"光影": {
		"lamp": ["村灯亮度", 100, 0, 200, 5, "%"],
		"shadow": ["日光、月光与星光阴影", true],
		"distance": ["阴影距离", 72, 12, 180, 2, " 米"],
		"ao": ["环境光遮蔽", true],
		"fog": ["远景雾", true],
		"volume_fog": ["体积雾", true],
		"glow": ["辉光强度", 50, 0, 150, 5, "%"],
		"exposure": ["曝光", 100, 50, 200, 5, "%"],
		"contrast": ["对比度", 100, 50, 150, 5, "%"],
		"saturation": ["饱和度", 100, 0, 200, 5, "%"],
	},
	"声音": {
		"mute": ["静音    M", false],
		"master": ["主音量", 100, 0, 100, 1, "%"],
		"wind": ["夜风", 100, 0, 100, 1, "%"],
		"bugs": ["虫鸣", 100, 0, 100, 1, "%"],
		"steps": ["脚步", 100, 0, 100, 1, "%"],
		"doors": ["开关门", 100, 0, 100, 1, "%"],
		"trike": ["车辆", 100, 0, 100, 1, "%"],
	},
	"操控": {
		"fov": ["垂直视野", 72, 45, 110, 1, "°"],
		"sense": ["鼠标灵敏度", 100, 10, 300, 5, "%"],
		"invert": ["反转上下视角", false],
		"bob": ["走路镜头起伏", 100, 0, 150, 5, "%"],
		"walk": ["步行速度", 2.6, 1, 4, 0.1, " 米/秒"],
		"run": ["跑步速度", 5.4, 4, 10, 0.1, " 米/秒"],
		"jump": ["起跳速度", 4.6, 3, 8, 0.1, " 米/秒"],
		"fly": ["飞行速度", 9, 2, 80, 1, " 米/秒"],
		"boost": ["飞行加速倍率", 2.6, 1, 4, 0.1, "×"],
	},
	"昼夜": {
		"season": ["当前季节（立刻换季）", 0, ["春", "夏", "秋", "冬"]],
		"start": ["进村日期（下次进村）", 0, ["今天", "春（4月15日）", "夏（7月15日）", "秋（10月1日）", "冬（1月15日）"]],
		"arrival": ["进村时刻（下次进村）", 1290, 0, 1435, 5, ""],
		"running": ["时间流动    T", true],
		"minutes": ["昼夜周期（1440 与现实同速）", 24, 1, 1440, 1, " 分钟"],
		"scrub": ["拨时速度    Z / X", 1.5, 0.1, 6, 0.1, " 小时/秒"],
		"ambient": ["清醒时夜间亮度", 34, 0, 100, 1, "%"],
		"star": ["清醒时星光强度", 15, 0, 100, 1, "%"],
		"moon": ["月相", 0, ["今天的真实月相", "新月（初一）", "娥眉月（初四）", "上弦月（初八）", "盈凸月（十二）", "满月（十五）", "下弦月（廿三）", "残月（廿七）"]],
		"moonlight": ["清醒时月光强度", 70, 0, 100, 1, "%"],
		"moon_size": ["月亮大小（真实为 1）", 3, 1, 8, 0.1, " 倍"],
		"galaxy": ["清醒时银河亮度", 100, 0, 250, 5, "%"],
		"flies": ["萤火虫", true],
		"smoke": ["炊烟", true],
	},
	"提示": {
		"hud": ["显示提示    H", true],
		"keys": ["操作指引", true],
		"places": ["地名提示", true],
		"interaction": ["互动提示", true],
		"clock": ["显示村中时间", false],
		"dot": ["中心准星", false],
		"size": ["准星直径", 5, 2, 14, 1, " 像素"],
	},
}

var v := {}
var panel := ColorRect.new()
var stats := Label.new()
var dot := Panel.new()
var player: Player
var day: DayNight
var _rows := {}
var _tabs := TabContainer.new()
var _guide := preload("res://脚本/操作指南.gd").new()
var _last_page := 0
var _reset: Button
var _save := Timer.new()
var _status := Label.new()
var _saves := HBoxContainer.new()  # 存档、读档，进了村才有
var _elapsed := 0.0
var _started := Time.get_ticks_msec()
var _wind: AudioStreamPlayer
var _wind_db: float
var _step_db: float
const PAPER := Color("efe6d2")
const SLIP := Color("f7f0e0")
const INK := Color("23201c")
const MUTED := Color("5c5347")
const BLUE := Color("1f3e7a")
const RED := Color("b8322a")
var _kang: StyleBox = preload("res://脚本/炕围框.gd").new()
var _on: Dictionary = {}  # “开启”时的搪瓷牌：蓝底白字

func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	var cfg := ConfigFile.new()
	if not OS.has_environment("DREAM_BENCHMARK"): cfg.load(FILE)
	for page in PAGES.values():
		for key in page:
			var spec: Array = page[key]
			var value = cfg.get_value("settings", key, MOBILE_DEFAULTS.get(key, spec[1]) if mobile() else spec[1])
			if spec.size() == 2:
				v[key] = value if value is bool else spec[1]
			else:
				if not (value is float or value is int) or not is_finite(value): value = spec[1]
				v[key] = clampi(int(value), 0, spec[2].size()-1) if spec.size() == 3 else clampf(value, spec[2], spec[3])
	add_child(_save)
	_save.one_shot = true
	_save.timeout.connect(_flush)
	_build()
	if OS.has_environment("DREAM_BENCHMARK"):
		hide()
		return
	_apply_display()
	_apply_sound()
	_update_stats()

func bind_world(p: Player, d: DayNight) -> void:
	player = p
	day = d
	_wind = day.get_node("../夜风")
	_wind_db = _wind.volume_db
	_step_db = player.steps.volume_db
	if v.start > 0:
		var year: int = Time.get_date_dict_from_unix_time(DayNight.today() * 86400).year
		day.date = DayNight.day_of(year, [4, 7, 10, 1][v.start - 1], [15, 15, 1, 15][v.start - 1])
	day.hour = v.arrival / 60.0
	_set_moon()
	_sync_season()
	for bus in ["Doors", "Trike"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	for sound in day.owner.find_children("*", "AudioStreamPlayer3D", true, false):
		if sound.get_parent() is Door: sound.bus = "Doors"
		elif sound.get_parent() is DriveVehicle: sound.bus = "Trike"
	_saves.show()
	day.flow_changed.connect(func(on): change("running", on))
	# 滚轮能调到每秒 1500 米，这里只记住起飞时用得上的部分，不去改正在飞的速度
	player.speed_changed.connect(func(speed):
		v.fly = minf(speed, PAGES["操控"].fly[3])
		_sync("fly")
		_save.start(0.35))
	_apply_sound()
	_apply_world()
	_update_stats()

func _apply_display() -> void:
	var w := get_window()
	if not mobile() and DisplayServer.get_name() != "headless" and not OS.has_environment("DREAM_TEST"):
		var mode := Window.MODE_FULLSCREEN if v.fullscreen else Window.MODE_WINDOWED
		if w.mode != mode: w.mode = mode
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if v.vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = CAPS[v.cap]
	w.scaling_3d_scale = v.scale / 100.0
	w.msaa_3d = v.msaa
	w.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if v.fxaa else Viewport.SCREEN_SPACE_AA_DISABLED
	w.use_taa = v.taa

func _gain(percent: float) -> float:
	return linear_to_db(percent / 100.0) if percent > 0 else -100.0

func _apply_sound() -> void:
	AudioServer.set_bus_mute(0, v.mute or v.master == 0)
	AudioServer.set_bus_volume_db(0, _gain(v.master))
	if not day: return
	_wind.volume_db = _wind_db + _gain(v.wind)
	player.steps.volume_db = _step_db + _gain(v.steps)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Doors"), _gain(v.doors))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Trike"), _gain(v.trike))
	day.cricket_gain_db = _gain(v.bugs)
	day.refresh_crickets()

func _apply_world(page := "") -> void:
	if not day: return
	if page == "" or page == "操控":
		player.base_fov = v.fov
		player.cam.fov = v.fov
		player.mouse_sense = 0.00215 * v.sense / 100.0
		player.invert_y = v.invert
		player.bob_scale = v.bob / 100.0
		player.walk_speed = v.walk
		player.run_speed = v.run
		player.jump_speed = v.jump
		if page == "": player.fly_speed = v.fly
		player.boost = v.boost
	if page == "" or page == "光影":
		var env := day.world.environment
		env.ssao_enabled = v.ao
		env.fog_enabled = v.fog
		env.volumetric_fog_enabled = v.volume_fog
		env.glow_enabled = v.glow > 0
		env.glow_intensity = v.glow / 100.0
		env.tonemap_exposure = v.exposure / 100.0
		env.adjustment_enabled = v.contrast != 100 or v.saturation != 100
		env.adjustment_contrast = v.contrast / 100.0
		env.adjustment_saturation = v.saturation / 100.0
		day.shadow_distance = v.distance
		for light in [day.sunlight, day.starlight]:
			light.shadow_enabled = v.shadow
		day.set_shadow_reach(v.distance)
		day.lamp_scale = v.lamp / 100.0
	if page == "" or page == "昼夜":
		day.running = v.running
		day.day_minutes = v.minutes
		day.scrub_speed = v.scrub
		day.night_ambient = v.ambient / 100.0
		day.night_starlight = v.star / 100.0
		day.night_moonlight = v.moonlight / 100.0
		day.moon_scale = v.moon_size
		day.show_fireflies = v.flies
		if day.smoke: day.smoke.visible = v.smoke
		day.world.environment.sky.sky_material.set_shader_parameter("milky_light", 2.1 * v.galaxy / 100.0)
	if page != "操控": day.refresh_settings()

func _set_moon() -> void:
	if day: day.set_moon(MOONS[v.moon] if v.moon > 0 else DayNight.real_moon(day.unix_time()).x)

## 季节跟着眼下的日期走（F6 换季、时间流过都会变）；没进村时不能调
func _sync_season() -> void:
	if not _rows.has("season"): return
	_rows.season[0].disabled = day == null
	if day: v.season = day.quarter()
	_sync("season")

func change(key: String, value: Variant) -> void:
	v[key] = value
	_sync(key)
	if key in ["fps", "ms", "corner", "arrival", "start"]: pass
	elif key == "season":
		if day:
			day.set_season(value)
			if v.moon > 0: _set_moon()  # 定了月相的，换季后月相不变
	elif key == "moon": _set_moon()
	elif key in PAGES["显示"]: _apply_display()
	elif key in PAGES["声音"]: _apply_sound()
	elif key in PAGES["操控"]:
		if key == "fly" and player: player.fly_speed = value
		_apply_world("操控")
	elif key in PAGES["光影"]: _apply_world("光影")
	elif key in PAGES["昼夜"]: _apply_world("昼夜")
	_update_stats()
	_save.start(0.35)

func _flush() -> void:
	_save.stop()
	var cfg := ConfigFile.new()
	for key in v:
		if key not in SESSION: cfg.set_value("settings", key, v[key])
	if cfg.save(FILE) != OK:
		_status.text = "无法保存设置"
		push_warning(_status.text)

func _exit_tree() -> void:
	if not _save.is_stopped(): _flush()

func _process(dt: float) -> void:
	_elapsed += dt
	if _elapsed >= 0.5:
		_elapsed = 0
		_update_stats()

func _update_stats() -> void:
	var parts := PackedStringArray()
	var fps := Engine.get_frames_per_second()
	if v.fps: parts.append("%d FPS" % fps if Time.get_ticks_msec() - _started >= 1000 else "… FPS")
	if v.ms and fps > 0 and Time.get_ticks_msec() - _started >= 1000: parts.append("%.1f ms" % (1000.0 / fps))
	if day and v.clock: parts.append(day.clock())
	stats.text = "   ·   ".join(parts)
	stats.visible = not parts.is_empty()
	stats.reset_size()
	var right := int(v.corner) % 2 == 1
	var bottom: bool = v.corner >= 2
	stats.set_anchors_and_offsets_preset([Control.PRESET_TOP_LEFT, Control.PRESET_TOP_RIGHT, Control.PRESET_BOTTOM_LEFT, Control.PRESET_BOTTOM_RIGHT][v.corner], Control.PRESET_MODE_KEEP_SIZE)
	stats.position += Vector2(-22 if right else 22, -18 if bottom else 18)
	dot.visible = player != null and v.dot and not panel.visible and not player.locked
	dot.size = Vector2.ONE * v["size"]
	dot.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)

func _box(color: Color, radius := 8) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.set_content_margin_all(8)
	return box

## 设置面板的样子：在界面主题上加纸面分页、滑块、下拉菜单和滚动条。
func _paper_theme() -> Theme:
	var theme: Theme = preload("res://资源/界面主题.tres").duplicate()
	theme.set_font_size("font_size", "Button", 20)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var style: StyleBox = theme.get_stylebox(state, "Button").duplicate()
		style.content_margin_left = 16
		style.content_margin_right = 16
		if state == "disabled": style.chipped = false
		theme.set_stylebox(state, "Button", style)
	for state in ["normal", "hover", "focus"]: _on[state] = theme.get_stylebox("hover", "Button")
	# 分页像一摞纸条：当前页白纸墨边，其余页旧麻纸。
	var tab := _box(SLIP, 0)
	tab.set_border_width_all(2)
	tab.border_width_bottom = 0
	tab.border_color = INK
	tab.content_margin_left = 16
	tab.content_margin_right = 16
	var old := tab.duplicate()
	old.bg_color = Color("e2d5b8")
	old.border_color = Color("8a7e68")
	var hover := old.duplicate()
	hover.border_color = BLUE
	theme.set_stylebox("tab_selected", "TabContainer", tab)
	theme.set_stylebox("tab_unselected", "TabContainer", old)
	theme.set_stylebox("tab_hovered", "TabContainer", hover)
	theme.set_stylebox("tab_focus", "TabContainer", StyleBoxEmpty.new())
	var sheet := _box(SLIP, 0)
	sheet.set_border_width_all(2)
	sheet.border_color = INK
	sheet.set_content_margin_all(14)
	theme.set_stylebox("panel", "TabContainer", sheet)
	theme.set_color("font_selected_color", "TabContainer", INK)
	theme.set_color("font_unselected_color", "TabContainer", MUTED)
	theme.set_color("font_hovered_color", "TabContainer", BLUE)
	# 滑块：一道墨线，走过的部分是搪瓷蓝，捏手是一粒蓝边白瓷。
	var track := _box(INK, 2)
	track.set_content_margin_all(0)
	track.content_margin_top = 2
	track.content_margin_bottom = 2
	var filled := _box(BLUE, 2)
	filled.set_content_margin_all(0)
	theme.set_stylebox("slider", "HSlider", track)
	theme.set_stylebox("grabber_area", "HSlider", filled)
	theme.set_stylebox("grabber_area_highlight", "HSlider", filled)
	theme.set_icon("grabber", "HSlider", _knob(BLUE))
	theme.set_icon("grabber_highlight", "HSlider", _knob(RED))
	# 下拉菜单：一张字条，悬停的一行反成搪瓷蓝。
	var menu := _box(SLIP, 0)
	menu.set_border_width_all(2)
	menu.border_color = INK
	theme.set_stylebox("panel", "PopupMenu", menu)
	theme.set_stylebox("hover", "PopupMenu", _box(BLUE, 4))
	theme.set_color("font_color", "PopupMenu", INK)
	theme.set_color("font_hover_color", "PopupMenu", SLIP)
	theme.set_color("font_color", "OptionButton", BLUE)
	theme.set_font("font", "OptionButton", theme.get_font("font", "Button"))
	theme.set_icon("arrow", "OptionButton", _arrow())
	theme.set_constant("arrow_margin", "OptionButton", 18)
	for c in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		theme.set_color(c, "OptionButton", SLIP)
	var bar := _box(Color("e2d5b8"), 4)
	bar.set_content_margin_all(4)
	theme.set_stylebox("scroll", "VScrollBar", bar)
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		theme.set_stylebox(state, "VScrollBar", _box(BLUE if state != "grabber" else Color("8a7e68"), 4))
	var line := StyleBoxLine.new()
	line.color = INK
	line.thickness = 1
	theme.set_stylebox("separator", "HSeparator", line)
	return theme

## 滑块捏手：蓝（或红）边的一粒白瓷，中间一个点。
func _knob(rim: Color) -> ImageTexture:
	var n := 26
	var image := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	for x in n:
		for y in n:
			var r := Vector2(x + 0.5, y + 0.5).distance_to(Vector2(n, n) * 0.5)
			var c := Color(0, 0, 0, 0)
			if r < 12.5: c = rim
			if r < 8.5: c = SLIP
			if r < 3: c = rim
			c.a *= clampf(12.5 - r + 0.5, 0, 1)
			image.set_pixel(x, y, c)
	return ImageTexture.create_from_image(image)

## 下拉框的小三角：蓝色，描一圈纸色边，悬停变蓝底时也看得清。
func _arrow() -> ImageTexture:
	var image := Image.create_empty(20, 14, false, Image.FORMAT_RGBA8)
	for x in 20:
		for y in 14:
			var edge := 8.0 - (y - 2 + 0.5) * 0.8 - absf(x + 0.5 - 10)  # 到三角斜边的距离，正数在里面
			var c := Color(0, 0, 0, 0)
			if y >= 1 and edge > -1.6: c = SLIP
			if y >= 2 and y <= 11 and edge > 0: c = BLUE
			image.set_pixel(x, y, c)
	return ImageTexture.create_from_image(image)

func _button(parent: Control, title: String, action: Callable) -> Button:
	var b := Button.new()
	parent.add_child(b)
	b.text = title
	b.custom_minimum_size = Vector2(160, 58 if mobile() else 40)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(action)
	return b

func _build() -> void:
	add_child(dot)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var circle := _box(Color.WHITE, 10)
	circle.set_content_margin_all(0)
	circle.set_border_width_all(1)
	circle.border_color = Color.BLACK
	dot.add_theme_stylebox_override("panel", circle)
	add_child(panel)
	panel.hide()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.color = Color(INK, 0.55)
	var theme := _paper_theme()
	panel.theme = theme
	var card := PanelContainer.new()
	panel.add_child(card)
	card.size = Vector2(870, 760)
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	_kang.set_content_margin_all(34)
	card.add_theme_stylebox_override("panel", _kang)
	var layout := VBoxContainer.new()
	card.add_child(layout)
	layout.add_theme_constant_override("separation", 16)
	var title := Label.new()
	var head := HBoxContainer.new()
	layout.add_child(head)
	head.add_child(title)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_saves)
	_saves.add_theme_constant_override("separation", 12)
	_saves.hide()
	_button(_saves, "存档" if mobile() else "存档  F5", save_asked.emit)
	_button(_saves, "读档" if mobile() else "读档  F9", load_asked.emit)
	title.text = "枕星河   /   设置"
	title.add_theme_font_size_override("font_size", 30)
	var heavy := FontVariation.new()
	heavy.base_font = preload("res://资源/字体.tres")
	heavy.variation_embolden = 0.9
	title.add_theme_font_override("font", heavy)
	layout.add_child(_tabs)
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.tab_alignment = TabBar.ALIGNMENT_CENTER
	for page in PAGES:
		var scroll := ScrollContainer.new()
		scroll.name = page
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.follow_focus = true
		_tabs.add_child(scroll)
		var list := VBoxContainer.new()
		scroll.add_child(list)
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for key in PAGES[page]: _add_row(list, key, PAGES[page][key])
	_guide.name = "指南"
	_guide.touch = mobile()
	_tabs.add_child(_guide)
	var footer := HBoxContainer.new()
	layout.add_child(footer)
	footer.add_theme_constant_override("separation", 12)
	footer.add_child(_status)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.add_theme_color_override("font_color", MUTED)
	_reset = _button(footer, "本页恢复默认", _reset_page)
	_tabs.tab_changed.connect(func(index: int):
		_reset.visible = _tabs.get_tab_control(index) != _guide
		if _reset.visible: _last_page = index)
	_button(footer, "退出游戏" if mobile() else "退出游戏  Q", func(): get_tree().quit())
	_button(footer, "返回" if mobile() else "返回  Esc", close_menu)
	add_child(stats)
	stats.theme = theme
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var slip := _box(SLIP, 0)
	slip.set_border_width_all(2)
	slip.border_color = INK
	stats.add_theme_stylebox_override("normal", slip)

func _add_row(parent: Control, key: String, spec: Array) -> void:
	var row := HBoxContainer.new()
	row.visible = not mobile() or key not in ["fullscreen","taa","ao","volume_fog"]
	parent.add_child(row)
	row.custom_minimum_size.y = 66 if mobile() else 48
	row.add_theme_constant_override("separation", 18)
	var label := Label.new()
	row.add_child(label)
	label.text = spec[0].get_slice("    ", 0) if mobile() else spec[0]
	label.custom_minimum_size.x = 265
	var control: Control
	if spec.size() == 2:
		control = _button(row, "", func(): change(key, not v[key]))
	elif spec.size() == 3:
		var options := OptionButton.new()
		row.add_child(options)
		for item in spec[2]: options.add_item(item)
		options.item_selected.connect(func(index): change(key, index))
		control = options
	else:
		var slider := HSlider.new()
		row.add_child(slider)
		slider.min_value = spec[2]
		slider.max_value = spec[3]
		slider.step = spec[4]
		slider.scrollable = false
		slider.value_changed.connect(func(value): change(key, value))
		control = slider
	if mobile(): control.custom_minimum_size.y = 58
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var readout := Label.new()
	row.add_child(readout)
	readout.custom_minimum_size.x = 160
	readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	readout.add_theme_color_override("font_color", BLUE)
	_rows[key] = [control, readout, spec]
	_sync(key)

func _sync(key: String) -> void:
	var row: Array = _rows[key]
	match row[2].size():
		2:
			row[0].text = "开启" if v[key] else "关闭"
			for state in _on:
				if v[key]: row[0].add_theme_stylebox_override(state, _on[state])
				else: row[0].remove_theme_stylebox_override(state)
			for c in ["font_color", "font_focus_color"]:
				if v[key]: row[0].add_theme_color_override(c, SLIP)
				else: row[0].remove_theme_color_override(c)
		3: row[0].select(v[key])
		_:
			row[0].set_value_no_signal(v[key])
			if key == "arrival":
				row[1].text = "%02d:%02d" % [int(v[key] / 60.0), int(v[key]) % 60]
				return
			row[1].text = (("%.1f" if row[2][4] < 1 else "%d") % v[key]) + row[2][5]

func _reset_page() -> void:
	var page: Dictionary = PAGES[_tabs.get_tab_title(_tabs.current_tab)]
	for key in page:
		if key in SESSION: continue
		change(key, MOBILE_DEFAULTS.get(key,page[key][1]) if mobile() else page[key][1])

func open_menu(guide := false) -> void:
	if guide: _tabs.current_tab = _tabs.get_tab_idx_from_control(_guide)
	panel.show()
	if day: _kang.season(day.quarter())
	_sync_season()
	_status.text = "已暂停  ·  设置自动保存" if mobile() else "已暂停  ·  F1 操作指南"
	if not day: _status.text = "设置自动保存  ·  进村后生效"
	_update_stats()

func tell(message: String) -> void:
	_status.text = message

func close_menu() -> void:
	if not _save.is_stopped(): _flush()
	panel.hide()
	_tabs.current_tab = _last_page
	_update_stats()
	closed.emit()

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	match event.physical_keycode:
		KEY_F1:
			if not panel.visible: return
			if _tabs.get_current_tab_control() == _guide: close_menu()
			else: _tabs.current_tab = _tabs.get_tab_idx_from_control(_guide)
		KEY_F3: change("fps", not v.fps)
		KEY_F11: change("fullscreen", not v.fullscreen)
		KEY_M: change("mute", not v.mute)
		KEY_ESCAPE:
			if not panel.visible: return
			close_menu()
		KEY_Q:
			if not panel.visible: return
			get_tree().quit()
		_: return
	get_viewport().set_input_as_handled()
