extends Control
## 封面：点按钮才进村。村子在后台加载，加载完再切过去。

const VILLAGE := "res://场景/主场景.tscn"
var _loading := false

func _ready() -> void:
	$进入.pressed.connect(_enter)
	set_process(false)

func _enter() -> void:
	if _loading: return
	if ResourceLoader.load_threaded_request(VILLAGE) != OK: return _fail()
	_loading = true
	$进入.disabled = true
	$进入.text = "正在进入……"
	set_process(true)

func _process(_dt: float) -> void:
	match ResourceLoader.load_threaded_get_status(VILLAGE):
		ResourceLoader.THREAD_LOAD_IN_PROGRESS: return
		ResourceLoader.THREAD_LOAD_LOADED:
			set_process(false)
			if get_tree().change_scene_to_packed(ResourceLoader.load_threaded_get(VILLAGE)) != OK: _fail()
		_: _fail()

func _fail() -> void:
	set_process(false)
	_loading = false
	$进入.disabled = false
	$进入.text = "走进村子"
	$小字.text = "没能打开村子，请先用“导入并进入.bat”导入资源"

func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo: return
	match e.physical_keycode:
		KEY_Q: get_tree().quit()
		KEY_F11:
			var w := get_window()
			w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
