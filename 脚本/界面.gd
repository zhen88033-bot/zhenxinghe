extends CanvasLayer
## 提示文字、地名、暂停。地名来自“地名”分组里的 Area3D：新地方放一个盒子、起好名字就会显示。

@export var player: Player
@export var day_night: DayNight
@export var dream: Dream
@export var travel: Travel
var _help_t := 14.0
var _msg_t := 0.0
var _zone := ""
var _zone_t := 0.0
var _hidden := false
var _sample_position := Vector3.INF
var _sample_zone := ""
var _sample_age := 0.0

func _ready() -> void:
	player.hint.connect(func(s): $互动.text = "" if s.is_empty() or _hidden else "[E]  " + s)
	player.notice.connect(say)
	day_night.notice.connect(say)
	player.fly_changed.connect(func(_f): _help(8))
	player.ride_changed.connect(func(v): _help(12 if v else 0))
	if dream:
		dream.notice.connect(say)
		dream.changed.connect(func(_d): _help(12))
	if travel:
		travel.notice.connect(say)
		travel.moved.connect(func(_c): _help(8))
	_help(14)
	_pause(false)
	$幕布.visible = true
	var tw := create_tween()
	tw.tween_interval(1.2)
	tw.tween_property($幕布, "modulate:a", 0.0, 2.2)
	tw.tween_callback($幕布.hide)
	tw.tween_interval(2.0)
	tw.tween_callback(func(): if dream and dream.state == Dream.AWAKE and dream.sleepy(): say("困了就回屋，枕上炕头那只星河枕", 6))

func _help(sec: float) -> void:
	_help_t = sec
	var more := "[R] 醒来" if dream and dream.state == Dream.DREAMING else "[Z X] 拨时间    [T] 停住时间    " + ("[G] 回村" if travel and travel.in_city else "[G] 进城")
	$按键.text = "[W] 走    [S] 刹车、倒车    [A D] 拐弯    [Shift] 加油门    [空格] 急刹    [L] 车灯    [E] 停稳下车、开关门    " + more if player.riding \
		else "[W A S D] 朝视线方向飞    [空格] 上升    [C] 下降    滚轮 调速度    [Shift] 加速    [F] 落地    " + more if player.flying \
		else "移动鼠标 看四周    [W A S D] 走动    [Shift] 跑    [空格] 跳    [F] 飞行    [E] 开关门    " + more + "    [M] 声音    [H] 隐藏提示    [Esc] 暂停"

func say(s: String, sec := 2.6) -> void:
	$地名.text = s
	_msg_t = sec

func _pause(v: bool) -> void:
	get_tree().paused = v
	$暂停.visible = v
	# 自动测试时不锁鼠标，免得影响正在用电脑的人
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if v or OS.has_environment("DREAM_TEST") else Input.MOUSE_MODE_CAPTURED

func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE  # 退出前一定放开鼠标

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not OS.has_environment("DREAM_TEST"): _pause(true)

func _input(e: InputEvent) -> void:
	if get_tree().paused:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_pause(false)
			get_viewport().set_input_as_handled()
		elif e is InputEventKey and e.pressed and not e.echo:
			if e.physical_keycode == KEY_Q: get_tree().quit()
			elif e.physical_keycode == KEY_ESCAPE: _pause(false)
		return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_ESCAPE: _pause(true)
			KEY_H:
				_hidden = not _hidden
				if not _hidden: _help(12)
			KEY_M:
				AudioServer.set_bus_mute(0, not AudioServer.is_bus_mute(0))
				say("声音关" if AudioServer.is_bus_mute(0) else "声音开")
			KEY_F11:
				var w := get_window()
				w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN

func _process(dt: float) -> void:
	if get_tree().paused: return
	var asleep := dream != null and dream.state == Dream.BUSY  # 合眼、睁眼的时候不显示字
	_help_t -= dt
	_msg_t -= dt
	var k := 1 - exp(-dt * 4)
	$按键.modulate.a = lerpf($按键.modulate.a, 1.0 if _help_t > 0 and not _hidden and not asleep else 0.0, k)
	$地名.modulate.a = lerpf($地名.modulate.a, 1.0 if _msg_t > 0 and not _hidden and not asleep else 0.0, k)
	# 静止时复用结果，定期刷新以兼容移动或新加入的地名区域。
	_sample_age += dt
	if _sample_position != player.global_position or _sample_age >= 0.2:
		_sample_position = player.global_position
		_sample_zone = _find_zone(_sample_position + Vector3.UP * 0.5)
		_sample_age = 0.0
	var z := _sample_zone
	if z == _zone: _zone_t = 0
	else:
		_zone_t += dt
		if _zone_t > 0.35:
			_zone = z
			if z and not asleep: say(z)

func _find_zone(p: Vector3) -> String:
	var best := ""
	var vol := INF
	for a: Node3D in get_tree().get_nodes_in_group("地名"):
		for c in a.get_children():
			if c is CollisionShape3D and c.shape is BoxShape3D:
				var s: Vector3 = c.shape.size
				var q: Vector3 = (c.global_transform.affine_inverse() * p).abs() * 2
				if q.x < s.x and q.y < s.y and q.z < s.z and s.x * s.y * s.z < vol:
					vol = s.x * s.y * s.z
					best = a.name
	return best
