extends SceneTree
## Godot --headless --fixed-fps 10 --script res://工具/枕河计时测试.gd

var failed := false

func _initialize() -> void:
	OS.set_environment("DREAM_TEST", "1")
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)

func _wait_transition(dream: Dream) -> void:
	var deadline := create_timer(30.0)
	while dream.state == Dream.BUSY and deadline.time_left > 0:
		await process_frame
	_check(dream.state != Dream.BUSY, "枕河状态切换超时")

func _hold_key(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	Input.parse_input_event(event)
	await create_timer(0.5).timeout
	_check(Input.is_physical_key_pressed(key), "未能模拟拨动时间")
	event.pressed = false
	Input.parse_input_event(event)
	await process_frame

func _run() -> void:
	var scene := preload("res://场景/主场景.tscn").instantiate()
	root.add_child(scene)
	var time: DayNight = scene.get_node("昼夜")
	var dream: Dream = scene.get_node("枕河")
	var pillow: Pillow = scene.get_node("星河枕")
	time.hour = 12.0
	pillow.use()
	_check(dream.state == Dream.AWAKE and not dream.player.locked, "白天应拒绝入梦")
	for running in [true, false]:
		time.running = running
		time.hour = 23.999
		var before := time.hour
		pillow.use()
		var toggle := InputEventKey.new()
		toggle.physical_keycode = KEY_T
		toggle.pressed = true
		time._unhandled_key_input(toggle)
		_check(time.running == running, "躺下时 T 改变了计时状态")
		time.running = running
		await _hold_key(KEY_X)
		_check(time.hour == before, "躺下时睡前时刻发生了变化")
		await _wait_transition(dream)
		await _hold_key(KEY_Z)
		_check(dream.state == Dream.DREAMING and time.hour == 0.0, "梦里应固定在午夜")
		if running: dream.wake()
		else: pillow.use()
		await create_timer(2.0).timeout
		time._unhandled_key_input(toggle)
		_check(time.running == running, "起身时 T 改变了计时状态")
		time.running = running
		await _hold_key(KEY_Z)
		await _wait_transition(dream)
		_check(time.hour == before and dream.state == Dream.AWAKE, "醒来没有恢复睡前时刻")
		await create_timer(1.0).timeout
		_check(time.hour < 1.0 if running else time.hour == before, "醒来后走时或暂停异常")
	print("枕河计时测试", "失败" if failed else "通过")
	quit(1 if failed else 0)
