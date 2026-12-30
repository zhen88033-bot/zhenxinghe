extends Control
## 点击后才加载主场景。封面背景是着色器画的雾中星河，不露实景，菜单不会提前跑村庄物理。

const VILLAGE := "res://场景/主场景.tscn"
const Saves := preload("res://脚本/存档.gd")
const Cover := preload("res://脚本/加载幕.gd")
const RED := Color("b8322a")  # 窗花红
const BLUE := Color("1f3e7a")  # 搪瓷蓝边
const MOTE := Color("cdd8ff")  # 雾里浮起的微光
var settings := preload("res://脚本/设置.gd").new()
var _loading := false
var _setup: Button
var _quit: Button
var _items: Array[Button] = []
var _main_items: Array[Button] = []
var _free_button: Button
var _selected: Button
var _confirm: Button  ## 已有存档时，新开要再按一次确认
var _has_save := false
var _phase := 0.0

func _ready() -> void:
	BackgroundMusic.set_city(false)
	BackgroundMusic.set_context(false, -1, false)
	add_child(settings)
	for n in [$大字]:  # 竖排：一字一行
		var column := PackedStringArray()
		for c in n.text: column.append(c)
		n.text = "\n".join(column)
	if settings.mobile(): _hints([["", "左手移动　·　右手滑动转向　·　对准物品后点互动"]])
	else: _hints([["↑", ""], ["↓", "选择"], ["回车", "确认"], ["F11", "全屏"], ["Q", "退出"]])
	_has_save = Saves.has_save()
	if _has_save:
		var resume := $进入.duplicate(0)
		resume.text = "继续游戏"
		add_child(resume)
		resume.pressed.connect(_enter.bind(false, true))
		_items.append(resume)
	$进入.text = "新游戏"
	$进入.pressed.connect(_start.bind($进入, false))
	var free := $进入.duplicate(0)
	free.text = "自由探索"
	_free_button = free
	add_child(free)
	free.pressed.connect(_start.bind(free, true))
	_setup = $进入.duplicate(0)
	_setup.text = "设置"
	add_child(_setup)
	_setup.pressed.connect(func():
		_enable(false)
		settings.open_menu())
	settings.closed.connect(_enable.bind(true))
	_items.append($进入)
	_items.append(free)
	if not settings.mobile():
		var online := $进入.duplicate(0)
		online.text = "多人同游"
		add_child(online)
		online.pressed.connect(_online)
		_items.append(online)
	_items.append(_setup)
	if not settings.mobile():  # 安卓用返回键退出
		_quit = $进入.duplicate(0)
		_quit.text = "退出"
		add_child(_quit)
		_quit.pressed.connect(get_tree().quit)
		_items.append(_quit)
	# 五个按钮时收紧一点、往上提，免得压到底下的按键说明
	var step := 68 if _items.size() > 4 else 73
	var lift := -30 - maxi(0,_items.size()-5)*68 if _items.size() > 4 else 0
	for i in _items.size():
		var b := _items[i]
		b.offset_top += step * i + lift
		b.offset_bottom = b.offset_top + 65
		b.mouse_entered.connect(func(): if not b.disabled: b.grab_focus())
		b.focus_entered.connect(func():
			_selected = b
			if _confirm and b != _confirm: _cancel_confirm())
		# 打开设置时按钮只是暂时停用，照常显示。
		b.add_theme_stylebox_override("disabled", b.get_theme_stylebox("normal"))
		b.add_theme_color_override("font_disabled_color", BLUE)
	move_child($题花, -1)  # 选中的窗花画在按钮上面
	_selected = _items[0]
	$题花.draw.connect(_ornaments)
	_enable(true)
	_arrive()
	if get_tree().has_meta("room_notice"):
		$状态.text = get_tree().get_meta("room_notice")
		get_tree().remove_meta("room_notice")
		$状态.position.y = _items[0].position.y - 60
		$状态.show()

func _online() -> void:
	_enable(false)
	$状态.hide()
	var panel := preload("res://脚本/同游入口.gd").new()
	add_child(panel)
	panel.back.connect(func():
		panel.queue_free()
		_enable(true))
	panel.chosen.connect(func(options: Dictionary):
		panel.queue_free()
		get_tree().set_meta("room_options",options)
		_enter(true))

func _arrive() -> void:
	# 进封面时红条从上面垂下来，按钮一块块挂上去。挪 offset，不碰 position，免得锚点把尺寸算歪。
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var strip: Control = $大字
	_slide(tw, strip, "offset_top", "offset_bottom", -120, 0.0, 0.7)
	strip.modulate.a = 0
	tw.tween_property(strip, "modulate:a", 1.0, 0.45)
	for n in [$按键]:
		n.modulate.a = 0
		tw.tween_property(n, "modulate:a", 1.0, 0.8).set_delay(0.35)
	for i in _items.size():
		var b := _items[i]
		var wait := 0.25 + 0.07 * i
		_slide(tw, b, "offset_left", "offset_right", -36, wait, 0.45)
		b.modulate.a = 0
		tw.tween_property(b, "modulate:a", 1.0, 0.35).set_delay(wait)

func _slide(tw: Tween, n: Control, a: String, b: String, by: float, wait: float, time: float) -> void:
	for side in [a, b]:
		var end: float = n.get(side)
		n.set(side, end + by)
		tw.tween_property(n, side, end, time).set_delay(wait)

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
	for b in _items: b.disabled = not v
	if v: _selected.grab_focus()

func _ornaments() -> void:
	var art: Control = $题花
	# 几粒微光从雾里慢慢浮上去，说不清是星屑还是别的什么。
	for i in 12:
		var t := _phase * (0.05 + 0.006 * i) + 0.37 * i
		var rise := fmod(t, 1.0)
		var p := art.size * Vector2(0.4 + fmod(i * 0.347, 0.56), 0.95 - 0.55 * rise)
		p.x += sin(_phase * 0.4 + i * 2.3) * 22
		var light := sin(rise * PI) * (0.6 + 0.4 * sin(_phase * 1.3 + i))
		for r in [9, 5]:
			art.draw_circle(p, r, Color(MOTE, light * 0.22 / r), true, -1, true)
		art.draw_circle(p, 1.3, Color(MOTE, light * 0.7), true, -1, true)
	if _loading: return
	for b in _items:
		var center := b.position + Vector2(28, b.size.y / 2)
		var a := b.modulate.a  # 进场时跟着按钮一起显出来
		if b.is_pressed(): center.y += 4
		if b != _selected or b.disabled:
			# 没选中：一粒小菱形。
			var d := 4.5
			art.draw_colored_polygon(PackedVector2Array([center + Vector2(0, -d), center + Vector2(d, 0),
				center + Vector2(0, d), center + Vector2(-d, 0)]), Color(BLUE, a))
			continue
		# 选中：一朵剪纸八角花，两块方纸错开 45 度叠起来，中间剪个圆孔。
		for turn in [0.0, PI / 4]:
			var square := PackedVector2Array()
			for j in 4: square.append(center + Vector2(10, 10).rotated(turn + j * PI / 2))
			art.draw_colored_polygon(square, Color(RED, a))
		art.draw_circle(center, 3.4, Color(BLUE, a), true, -1, true)

# 新游戏和自由探索玩一会儿就会自动存档，把原来的存档盖掉，所以有存档时先问一句
func _start(b: Button, free: bool) -> void:
	if _loading: return
	if not _has_save or _confirm == b:
		if free: _choose_explorer()
		else: _enter()
		return
	_confirm = b
	$状态.text = "已有存档，新开后自动存档会把它盖掉。再按一次确认"
	$状态.position.y = _items[-1].position.y + 84
	$状态.show()

func _choose_explorer() -> void:
	_cancel_confirm()
	_main_items = _items
	_items = []
	for b in _main_items: b.hide()
	$状态.text = "自由探索　·　选择成年角色"
	$状态.offset_top = -42
	$状态.offset_bottom = 2
	$状态.show()
	for sex in ["男", "女", ""]:
		var b: Button = $进入.duplicate(0)
		b.text = "成年%s性" % sex if sex else "返回"
		b.modulate.a = 1
		b.offset_left = 0
		b.offset_right = 360
		b.offset_top = 20 + 73 * _items.size()
		b.offset_bottom = b.offset_top + 65
		add_child(b)
		b.show()
		b.mouse_entered.connect(b.grab_focus)
		b.focus_entered.connect(func(): _selected = b)
		if sex: b.pressed.connect(_enter.bind(true, false, sex))
		else: b.pressed.connect(_back_to_menu)
		_items.append(b)
	move_child($题花, -1)
	_items[0].grab_focus()

func _back_to_menu() -> void:
	if _loading: return
	for b in _items:
		b.hide()
		b.queue_free()
	_items = _main_items
	_main_items = []
	for b in _items: b.show()
	$状态.hide()
	_free_button.grab_focus()

func _cancel_confirm() -> void:
	_confirm = null
	$状态.hide()

func _enter(free := false, resume := false, sex := "男") -> void:
	if _loading: return
	if ResourceLoader.load_threaded_request(VILLAGE) != OK: return _fail()
	_confirm = null
	Saves.pending = resume  # 进村以后由界面读档
	if free: get_tree().set_meta("explorer_sex", sex)
	Saves.fresh_life = not free and not resume  # 新游戏就是开始一生；自由探索不走人生，直接在村里自由活动
	_loading = true
	_enable(false)
	for b in _items: b.hide()
	$按键.hide()
	$状态.text = "正在回到上次…" if resume else "正在进入村子…" if free else "正在投胎…"
	$状态.position.y = _items[0].position.y  # 确认提示挪过位置，这里放回第一个按钮处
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
			if not progress.is_empty(): $进度.value = maxf($进度.value, progress[0] * Cover.LOADED)
		ResourceLoader.THREAD_LOAD_LOADED:
			set_process(false)
			_build_world()
		_: _fail()

# 搭世界要好几秒，加载幕会一边搭一边补画，见 脚本/加载幕.gd
func _build_world() -> void:
	$状态.text = "正在布置场景…"
	var tree := get_tree()
	Cover.raise(self, [$星夜, $大字, $状态, $进度], $进度)
	var cover := Cover._cover
	await tree.process_frame
	await tree.process_frame
	cover.start()
	if tree.change_scene_to_packed(ResourceLoader.load_threaded_get(VILLAGE)) != OK:
		cover.cancel(self)
		return _fail()
	tree.scene_changed.connect(cover.lower, CONNECT_ONE_SHOT)

func _fail() -> void:
	get_tree().remove_meta("explorer_sex")
	get_tree().remove_meta("room_options")
	Saves.pending = false
	Saves.fresh_life = false
	set_process(true)
	_loading = false
	if not _main_items.is_empty(): _back_to_menu()
	for b in _items: b.show()
	$按键.show()
	$进度.hide()
	_enable(true)
	$状态.text = "没能打开村子，请重新启动游戏" if settings.mobile() else "没能打开村子，请先用“导入并进入.bat”导入资源"
	$状态.position.y = _items[-1].position.y + 84
	$状态.show()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		if settings.panel.visible: settings.close_menu()
		elif not _main_items.is_empty(): _back_to_menu()
		elif not _loading: get_tree().quit()

func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo: return
	if e.is_action_pressed("ui_cancel") and not _main_items.is_empty(): _back_to_menu()
	if e.physical_keycode == KEY_Q: get_tree().quit()
