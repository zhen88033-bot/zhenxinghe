extends Control
## 各手指只控制按下时命中的区域。菜单沿用 Godot 的触摸转鼠标。
const FONT := preload("res://资源/字体.tres")
const STICK := -1
const LOOK := -2
const MORE := -3
const CENTER := -4
const FASTER := -5
const SLOWER := -6
const SKIP := -7
@onready var hud = get_parent()
@onready var player: Player = hud.player
var fingers := {}
var buttons := {}
var stick := Vector2.ZERO
var axis := Vector2.ZERO
var more := false
var state := []

func _ready() -> void:
	name = "触控"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(_reset)
	_process(0)

func _reset() -> void:
	fingers.clear()
	axis = Vector2.ZERO
	more = false
	state.clear()
	if is_node_ready():
		player.touch_keys.clear()
		hud.day_night.touch_turn = 0.0
	queue_redraw()

func _active() -> bool:
	return not get_tree().paused and hud.metro.phase != hud.metro.Phase.CHOOSE and (not player.locked or hud.metro.visible or _acting())

# 生活动画期间只留“跳过”
func _acting() -> bool:
	return hud.daily.showtime.action != ""

func _process(_dt: float) -> void:
	if not _active():
		if visible:
			hide()
			_reset()
		return
	show()
	modulate.a = hud.settings.v.pad_opacity / 100.0
	var next := [player.riding, player.flying, hud.metro.visible, hud.travel.in_city, hud.dream.state, more, size, hud.daily.showtime.action, player.life.data.enabled]
	if state == next: return
	if _acting(): _reset()
	state = next
	buttons.clear()
	stick = Vector2(215, size.y-194)
	var right := size.x-135
	var bottom := size.y-130
	if _acting():
		var fishing: bool = hud.daily.showtime.action == "钓鱼"
		_add(SKIP,"收竿" if fishing else "跳过",right,bottom,124)
		if fishing: _add(KEY_E,"提竿",right-150,bottom,124)
		queue_redraw()
		return
	_add(KEY_ESCAPE,"设置",100,84)
	_add(KEY_E,"互动",right-150,bottom,124)
	if hud.metro.visible:
		_add(KEY_SPACE,"变速",right,bottom)
		_add(KEY_ENTER,"跳过",right,bottom-128)
		_add(KEY_Q,"出口／换乘",right-150,bottom-128)
	else:
		_add(KEY_N,"地图",218,84)
		_add(MORE,"收起" if more else "更多",336,84)
		if hud.dream.state == Dream.AWAKE:
			_add(KEY_Y,"手机",454,84)
			if not player.riding and not player.flying:
				_add(KEY_I,"生活",572,84)
				if player.life.data.enabled:
					_add(KEY_1,"吃饭",690,84)
					_add(KEY_2,"喝水",808,84)
		var air := player.flying or player.riding is SkyFalcon
		_add(KEY_SPACE,"上升" if air else ("急刹" if player.riding else "跳跃"),right,bottom,124)
		_add(KEY_V,"视角",right-294,bottom)
		if air: _add(KEY_C,"下降",right,bottom-144)
		if player.riding:
			_add(CENTER,"回正",right-150,bottom-144)
			if not air: _add(KEY_L,"车灯",right,bottom-144)
		else:
			_add(KEY_F,"落地" if air else "飞行",right-150,bottom-144)
			if air:
				_add(FASTER,"速＋",right-294,bottom-144)
				_add(SLOWER,"速－",right-414,bottom-144)
		if hud.dream.state == Dream.DREAMING:
			_add(KEY_R,"醒来",454,84)
		if more and hud.dream.state != Dream.DREAMING:
			_add(KEY_G,"回村" if hud.travel.in_city else "进城",100,208)
			_add(KEY_J,"回家",218,208)
			_add(KEY_K,"十九中",336,208)
			_add(KEY_B,"附中",454,208)
			_add(KEY_U,"内大",572,208)
			_add(KEY_Z,"倒时",100,326)
			_add(KEY_T,"停／走",218,326)
			_add(KEY_X,"快进",336,326)
			_add(KEY_O,"出行",454,326)
	queue_redraw()

func _add(code: int, title: String, x: float, y: float, width := 104) -> void:
	buttons[code] = [Rect2(Vector2(x,y)-Vector2(width,width)*0.5,Vector2(width,width)),title]

func _draw() -> void:
	var ink := Color("102039b8")
	var rim := Color("d3e6ff99")
	if not _acting():
		draw_circle(stick,124,ink)
		draw_arc(stick,124,0,TAU,64,rim,2,true)
		draw_circle(stick+axis*87,44,Color("dceaffbb"))
	for code in buttons:
		var rect: Rect2 = buttons[code][0]
		var center := rect.get_center()
		var radius := rect.size.x*0.5
		draw_circle(center,radius,Color("467394da") if fingers.values().has(code) else ink)
		draw_arc(center,radius,0,TAU,48,rim,2,true)
		draw_string(FONT,rect.position+Vector2(0,radius+9),buttons[code][1],HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,26,Color("fff1d3"))

func _sync() -> void:
	var held := fingers.values()
	if STICK not in held: axis = Vector2.ZERO
	var keys := player.touch_keys
	keys.clear()
	keys[KEY_W] = maxf(0,-axis.y)
	keys[KEY_S] = maxf(0,axis.y)
	keys[KEY_A] = maxf(0,-axis.x)
	keys[KEY_D] = maxf(0,axis.x)
	if axis.length() >= hud.settings.v.sprint / 100.0 - 0.00001: keys[KEY_SHIFT] = 1.0
	for code in [KEY_SPACE,KEY_C]:
		if code in held: keys[code] = 1.0
	hud.day_night.touch_turn = float(KEY_X in held)-float(KEY_Z in held)
	queue_redraw()

func _press(code: int) -> void:
	match code:
		MORE: more = not more
		CENTER: player._center_view()
		SKIP: hud.daily.showtime.finish()
		FASTER,SLOWER:
			var wheel := InputEventMouseButton.new()
			wheel.pressed = true
			wheel.button_index = MOUSE_BUTTON_WHEEL_UP if code == FASTER else MOUSE_BUTTON_WHEEL_DOWN
			player._unhandled_input(wheel)
		KEY_ESCAPE: hud._pause(true)
		KEY_N: hud.toggle_map()
		_:
			if code < 0: return
			var key := InputEventKey.new()
			key.physical_keycode = code
			key.pressed = true
			get_viewport().push_input(key,true)
			if code in [KEY_G,KEY_J,KEY_K,KEY_B,KEY_U]: more = false
	_process(0)

func _input(event: InputEvent) -> void:
	if not _active(): return
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag): return
	var id: int = event.index
	var pos: Vector2 = event.position
	get_viewport().set_input_as_handled()
	if event is InputEventScreenTouch:
		if not event.pressed or event.canceled:
			fingers.erase(id)
			_sync()
			return
		for code in buttons:
			if buttons[code][0].has_point(pos):
				fingers[id] = code
				_sync()
				_press(code)
				return
		if _acting(): return
		if pos.distance_to(stick) < 186 and not fingers.values().has(STICK):
			fingers[id] = STICK
		elif pos.x > size.x*0.34 and not fingers.values().has(LOOK):
			fingers[id] = LOOK
	if fingers.get(id) == STICK:
		axis = ((pos-stick)/(1.14 * hud.settings.v.stick_range)).limit_length()
		if axis.length() < hud.settings.v.deadzone / 100.0: axis = Vector2.ZERO
		_sync()
	elif fingers.get(id) == LOOK and event is InputEventScreenDrag:
		if hud.metro.visible:
			var motion := InputEventMouseMotion.new()
			motion.relative = event.relative * hud.settings.v.swipe / 100.0
			hud.metro._unhandled_input(motion)
		else: player._mouse_look(event.relative * hud.settings.v.swipe / 100.0)
