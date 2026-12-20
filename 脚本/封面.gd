extends Control
## 封面：点按钮才进村。村子在后台加载，加载完再切过去。

const VILLAGE := "res://场景/主场景.tscn"
var settings := preload("res://脚本/设置.gd").new()
const Saves := preload("res://脚本/存档.gd")
var _loading := false
var _resume: Button
var _setup: Button
var _broken := false  # 存档和备份都读不出来

func _ready() -> void:
	add_child(settings)
	if settings.mobile(): $按键.text = "左手移动　·　右手滑动转向　·　对准物品后点互动"
	$进入.pressed.connect(_enter)
	var row := 1
	if FileAccess.file_exists(Saves.PATH) or FileAccess.file_exists(Saves.BACKUP):
		_resume = _below(row, "继续上次进度")
		row += 1
		_resume.pressed.connect(_enter.bind(true))
		if Saves.read_file(Saves.PATH).is_empty():
			_broken = Saves.read_file(Saves.BACKUP).is_empty()
			_resume.text = "存档无法读取" if _broken else "从备份继续"
	_setup = _below(row, "设置")
	_setup.pressed.connect(func():
		_enable(false)
		settings.open_menu())
	settings.closed.connect(_enable.bind(true))
	_enable(true)
	set_process(false)

# 照“走进村子”的样子，在它下面第 row 排放一个按钮
func _below(row: int, title: String) -> Button:
	var b := $进入.duplicate(0) as Button
	add_child(b)
	b.offset_top += 76 * row
	b.offset_bottom += 76 * row
	b.text = title
	return b

func _enable(v: bool) -> void:
	$进入.disabled = not v
	_setup.disabled = not v
	if _resume: _resume.disabled = not v or _broken

func _enter(resume := false) -> void:
	if _loading: return
	if ResourceLoader.load_threaded_request(VILLAGE) != OK: return _fail()
	Saves.pending = resume
	_loading = true
	_enable(false)
	$进入.text = "正在读档……" if resume else "正在进入……"
	set_process(true)

func _process(_dt: float) -> void:
	match ResourceLoader.load_threaded_get_status(VILLAGE):
		ResourceLoader.THREAD_LOAD_IN_PROGRESS: return
		ResourceLoader.THREAD_LOAD_LOADED:
			set_process(false)
			if get_tree().change_scene_to_packed(ResourceLoader.load_threaded_get(VILLAGE)) != OK: _fail()
		_: _fail()

func _fail() -> void:
	Saves.pending = false
	set_process(false)
	_loading = false
	_enable(true)
	$进入.text = "走进村子"
	$小字.text = "没能打开村子，请重新启动游戏"

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		if settings.panel.visible: settings.close_menu()
		elif not _loading: get_tree().quit()

func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo: return
	match e.physical_keycode:
		KEY_Q: get_tree().quit()
