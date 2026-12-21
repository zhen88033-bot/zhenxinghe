extends Control
## 点击后才加载主场景。封面只用一张东院实景，菜单不会提前跑村庄物理。

const VILLAGE := "res://场景/主场景.tscn"
const Saves := preload("res://脚本/存档.gd")
const GOLD := Color("ffdb96")
const RED := Color("b8322a")  # 窗花红
const BLUE := Color("1f3e7a")  # 搪瓷蓝边
const WORN := Color("8a8272")  # 褪了色的瓷
var settings := preload("res://脚本/设置.gd").new()
var _loading := false
var _resume: Button
var _setup: Button
var _life: Button
var _broken := false
var _items: Array[Button] = []
var _selected: Button
var _phase := 0.0

func _ready() -> void:
	add_child(settings)
	for n in [$大字, $印, $小字]:  # 竖排：一字一行
		var column := PackedStringArray()
		for c in n.text: column.append(c)
		n.text = "\n".join(column)
	if settings.mobile(): _hints([["", "左手移动　·　右手滑动转向　·　对准物品后点互动"]])
	else: _hints([["↑", ""], ["↓", "选择"], ["回车", "确认"], ["F11", "全屏"], ["Q", "退出"]])
	if FileAccess.file_exists(Saves.PATH) or FileAccess.file_exists(Saves.BACKUP):
		var data := Saves.read_file(Saves.PATH)
		_resume = $进入.duplicate(0)
		add_child(_resume)
		_resume.text = "继续上次进度"
		if data.is_empty():
			data = Saves.read_file(Saves.BACKUP)
			_broken = data.is_empty()
			_resume.text = "存档无法读取" if _broken else "从备份继续"
		_resume.pressed.connect(_enter.bind(true))
		_resume.disabled = _broken
		_items.append(_resume)
		$存档.text = "存档和备份均不可用" if _broken else _summary(data)
		$存档.show()
	$进入.pressed.connect(_enter)
	_life = $进入.duplicate(0)
	_life.text = "开始一生"
	add_child(_life)
	_life.pressed.connect(_enter.bind(false, true))
	_setup = $进入.duplicate(0)
	_setup.text = "设置"
	add_child(_setup)
	_setup.pressed.connect(func():
		_enable(false)
		settings.open_menu())
	settings.closed.connect(_enable.bind(true))
	_items.append($进入)
	_items.append(_life)
	_items.append(_setup)
	for i in _items.size():
		var b := _items[i]
		b.offset_top += 73 * i + (36 if _resume and i > 0 else 0)
		b.offset_bottom = b.offset_top + 65
		b.mouse_entered.connect(func(): if not b.disabled: b.grab_focus())
		b.focus_entered.connect(func(): _selected = b)
		# 打开设置时按钮只是暂时停用，照常显示；只有读不了的存档才露出磕痕。
		if not (b == _resume and _broken):
			b.add_theme_stylebox_override("disabled", b.get_theme_stylebox("normal"))
			b.add_theme_color_override("font_disabled_color", BLUE)
	move_child($题花, -1)  # 选中的窗花画在按钮上面
	_selected = $进入 if _broken else _items[0]
	$题花.draw.connect(_ornaments)
	_enable(true)

func _summary(d: Dictionary) -> String:
	var story: Dictionary = d.get("life", {}).get("story", {})
	if not story.is_empty():
		var years: float = (DayNight.from_legacy(int(d.get("date", 3))) + d.hour / 24.0 - story.born) / 365.25
		return "人生　·　%s　·　%d 岁" % [story.name, int(years)] if story.alive else "人生　·　%s 的一生已经走完" % story.name
	var place := "呼和浩特" if d.in_city else "布袋沟村"
	if not d.in_city and Vector2(d.position.x, d.position.z).length() > 1500: place = "旷野"
	if d.pillow: return "梦里的布袋沟　·　点醒来" if settings.mobile() else "梦里的布袋沟　·　R 醒来"
	var minutes := int(d.hour * 60.0)
	var mode := "驾驶中" if d.riding else ("飞行中" if d.flying else "步行")
	return "%s　·　%02d:%02d　·　%s" % [place, minutes / 60, minutes % 60, mode]

func _hints(pairs: Array) -> void:
	# 按键做成小搪瓷牌，后面跟一句说明。
	for pair in pairs:
		if pair[0] != "":
			var cap := Label.new()
			cap.theme_type_variation = &"KeyCap"
			cap.text = pair[0]
			cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			$按键.add_child(cap)
		if pair[1] != "":
			var words := Label.new()
			words.text = pair[1] + "　"
			words.add_theme_font_size_override("font_size", 17)
			words.add_theme_color_override("font_color", Color("efe6d2", 0.9))
			$按键.add_child(words)

func _enable(v: bool) -> void:
	for b in _items: b.disabled = not v or (b == _resume and _broken)
	if v: _selected.grab_focus()

func _ornaments() -> void:
	var art: Control = $题花
	# 地面几点萤火，和菜单选择用的四角星。
	for i in 15:
		var t := _phase * (0.33 + 0.02 * i) + 4.2 * i
		var p := art.size * Vector2(0.42 + fmod(i * 0.347, 0.57), 0.8 + 0.14 * sin(i * 3.7))
		p += Vector2(sin(t) * 31, cos(t * 1.4) * 19)
		var light := pow(maxf(0, sin(t * 2.1)), 3)
		for r in [10, 7, 4]:
			art.draw_circle(p, r, Color(GOLD, light * 0.42 / r), true, -1, true)
		art.draw_circle(p, 1.6, Color(GOLD, light * 0.93), true, -1, true)
	if _loading: return
	for b in _items:
		var center := b.position + Vector2(28, b.size.y / 2)
		if b.is_pressed(): center.y += 4
		if b != _selected or b.disabled:
			# 没选中：一粒小菱形。
			var d := 4.5
			art.draw_colored_polygon(PackedVector2Array([center + Vector2(0, -d), center + Vector2(d, 0),
				center + Vector2(0, d), center + Vector2(-d, 0)]), WORN if b.disabled and b == _resume and _broken else BLUE)
			continue
		# 选中：一朵剪纸八角花，两块方纸错开 45 度叠起来，中间剪个圆孔。
		for turn in [0.0, PI / 4]:
			var square := PackedVector2Array()
			for j in 4: square.append(center + Vector2(10, 10).rotated(turn + j * PI / 2))
			art.draw_colored_polygon(square, RED)
		art.draw_circle(center, 3.4, BLUE, true, -1, true)

func _enter(resume := false, life := false) -> void:
	if _loading: return
	if ResourceLoader.load_threaded_request(VILLAGE) != OK: return _fail()
	Saves.pending = resume
	Saves.fresh_life = life
	_loading = true
	_enable(false)
	for b in _items: b.hide()
	$存档.hide()
	$按键.hide()
	$状态.text = "正在读取存档…" if resume else ("正在投胎…" if life else "正在走进村子…")
	$状态.show()
	$进度.value = 0
	$进度.show()

func _process(dt: float) -> void:
	_phase += dt
	$题花.queue_redraw()
	if not _loading: return
	var progress := []
	match ResourceLoader.load_threaded_get_status(VILLAGE, progress):
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if not progress.is_empty(): $进度.value = maxf($进度.value, progress[0])
		ResourceLoader.THREAD_LOAD_LOADED:
			$进度.value = 1.0
			$状态.text = "正在布置场景…"
			set_process(false)
			# 在主线程实例化大场景之前，先让进度条画完最后一帧。
			await get_tree().process_frame
			if get_tree().change_scene_to_packed(ResourceLoader.load_threaded_get(VILLAGE)) != OK: _fail()
		_: _fail()

func _fail() -> void:
	Saves.pending = false
	Saves.fresh_life = false
	set_process(true)
	_loading = false
	for b in _items: b.show()
	$存档.visible = _resume != null
	$按键.show()
	$进度.hide()
	_enable(true)
	$状态.text = "没能打开村子，请重新启动游戏" if settings.mobile() else "没能打开村子，请先用“导入并进入.bat”导入资源"
	$状态.position.y = _items[-1].position.y + 84
	$状态.show()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		if settings.panel.visible: settings.close_menu()
		elif not _loading: get_tree().quit()

func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo: return
	if e.physical_keycode == KEY_Q: get_tree().quit()
