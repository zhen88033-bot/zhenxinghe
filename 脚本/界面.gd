extends CanvasLayer
## 提示文字、地名、暂停。地名来自“地名”分组里的 Area3D：新地方放一个盒子、起好名字就会显示。

@export var player: Player
@export var day_night: DayNight
@export var dream: Dream
@export var travel: Travel
const Saves := preload("res://脚本/存档.gd")
var _confirm_load := false
var _feedback: Label  # 存读档的回话，关了提示也要看得见
var _feedback_time := 0.0
var _help_t := 14.0
var _msg_t := 0.0
var _zone := ""
var _zone_t := 0.0
var settings := preload("res://脚本/设置.gd").new()
var _sample_position := Vector3.INF
var _sample_zone := ""
var metro := preload("res://脚本/地铁.gd").new()
var daily := preload("res://脚本/生活面板.gd").new()
var phone := preload("res://脚本/手机.gd").new()
var atlas := preload("res://脚本/地图.gd").new()
var _sample_age := 0.0

func _ready() -> void:
	add_child(settings)
	if travel:
		add_child(atlas)
		atlas.setup(travel)
		add_child(daily)
		daily.setup(atlas)
		daily.closed.connect(_pause.bind(false))
		move_child(daily, $幕布.get_index())
		add_child(metro)
		metro.setup(travel,atlas)
		preload("res://脚本/街上.gd").new().setup(travel,atlas.network)
		atlas.arrived.connect(say)
		atlas.closed.connect(toggle_map)
		move_child(atlas, daily.get_index())
		if settings.mobile(): add_child(preload("res://脚本/触屏.gd").new())
		add_child(phone)
		phone.setup.call_deferred(atlas)
	else:
		phone.free()
		daily.free()
		atlas.free()
		metro.free()
	settings.closed.connect(_pause.bind(false))
	if day_night.is_node_ready():
		settings.bind_world(player, day_night)
	else:
		day_night.ready.connect(settings.bind_world.bind(player, day_night))
	player.hint.connect(func(s): $互动.text = "" if s.is_empty() or not settings.v.hud or not settings.v.interaction else s if settings.mobile() else "[E]  " + s)
	settings.save_asked.connect(_save_game)
	settings.load_asked.connect(_ask_load)
	_feedback = $地名.duplicate()
	add_child(_feedback)
	_feedback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feedback.anchor_top = 0.12
	_feedback.anchor_bottom = 0.12
	_feedback.hide()
	if Saves.pending:
		Saves.pending = false
		_load_game.call_deferred()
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
	if settings.mobile():
		$按键.text = "左侧摇杆移动　·　推到底加速　·　右侧滑动转向"
		return
	var more := "[R] 醒来" if dream and dream.state == Dream.DREAMING else "[Z X] 拨时间    [T] 停住时间    " + ("[G] 回村" if travel and travel.in_city else "[G] 进城") + ("    [J] 城市的家    [K] 十九中    [B] 附中    [U] 内大南校区" if travel and travel.house else "")
	$按键.text = "[空格] 起飞、爬升    [C] 下降    [W] 加速    [Shift+W] 加力    [S] 减速悬停    [A D] 转向    [中键] 回正    [E] 落地离机" if player.riding is SkyFalcon else \
		"[W] 加速    [S] 刹车、长按倒车    [A D] 转向    [空格] 急刹    [V] 切换视角    [中键] 回正    [L] 车灯    [E] 下车、开关门    " + more if player.riding \
		else "[W A S D] 飞行    [V] 切换视角    [空格] 上升    [C] 下降    滚轮 调速度    [Shift] 加速    [F] 落地    " + more if player.flying \
		else "[I] 生活  [V] 视角  [WASD] 走  [Shift] 跑  [空格] 跳  [F] 飞  [E] 互动    " + more + "  [M] 声音  [H] 提示  [F5] 存档  [Esc] 设置"

func say(s: String, sec := 2.6) -> void:
	$地名.text = s
	_msg_t = sec

func toggle_map() -> void:
	if not atlas.expanded and (get_tree().paused or _midway()): return
	if not atlas.expanded: atlas.update_map(1,true)
	atlas.set_expanded(not atlas.expanded)
	if atlas.expanded:
		get_tree().paused = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		_pause(false)
		atlas.update_map(1,settings.v.hud)

func _pause(v: bool) -> void:
	if travel and phone.visible:
		phone.hide()
		phone.casting = false
	if travel and daily.opened: daily.show_menu(false)
	if travel and atlas.expanded: atlas.set_expanded(false)
	_confirm_load = false
	_feedback.hide()
	get_tree().paused = v
	if v: settings.open_menu()
	if travel and metro.phase == metro.Phase.CHOOSE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	# 自动测试时不锁鼠标，免得影响正在用电脑的人
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if v or settings.mobile() or OS.has_environment("DREAM_TEST") else Input.MOUSE_MODE_CAPTURED

func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE  # 退出前一定放开鼠标

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		if settings.panel.visible: settings.close_menu()
		elif travel and atlas.expanded: toggle_map()
		elif travel and metro.phase == metro.Phase.CHOOSE: metro.cancel_menu()
		else: _pause(true)
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not OS.has_environment("DREAM_TEST"): _pause(true)

func _report(message: String) -> void:
	if get_tree().paused:
		settings.tell(message)
	else:
		_feedback.text = message
		_feedback.show()
		_feedback_time = 3.0

# 入梦、醒来、进城的半道上不能存读
func _midway() -> bool:
	return dream == null or dream.state == Dream.BUSY or player.locked

func _save_game() -> void:
	_confirm_load = false
	if _midway(): _report("请等出站或场景切换结束后再存档")
	else: _report("已存档" if Saves.save_game(get_parent(), dream, travel) else "存档失败，请检查磁盘空间")

# 第一次问一声，再来一次才读
func _ask_load() -> void:
	if _midway(): _report("请等出站或场景切换结束后再读档")
	elif _confirm_load:
		settings.close_menu()
		_load_game()
	elif not FileAccess.file_exists(Saves.PATH) and not FileAccess.file_exists(Saves.BACKUP): _report("还没有存档，请先存档")
	else:
		_pause(true)
		_confirm_load = true
		settings.tell("没存的会丢，再点读档确认")

func _load_game() -> void:
	if travel:
		daily.showtime.pending_fall = false
		atlas.clear()
	_sample_position = Vector3.INF
	_zone = ""
	_zone_t = 0
	_msg_t = 0
	$互动.text = ""
	_report(Saves.restore(get_parent(), dream, travel))
	if travel:
		phone.city.sync()
		if player.life.data.city.route: phone.route(phone.target())
	if travel and player.life.data.job and dream.state == Dream.AWAKE:
		daily._route(player.life.data.job,true)
	settings.change("running", day_night.running)

func open_daily() -> void:
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	daily.show_menu(true)

func _input(e: InputEvent) -> void:
	if travel and e is InputEventKey and e.pressed and not e.echo:
		if phone.visible:
			if e.physical_keycode in [KEY_P, KEY_ESCAPE]: phone.close()
			get_viewport().set_input_as_handled()
			return
		if e.physical_keycode == KEY_P and not get_tree().paused and not _midway() and dream.state == Dream.AWAKE:
			get_viewport().set_input_as_handled()
			if not player.life.data.enabled: say("按 I 开启生存玩法后使用手机")
			elif player.flying or (player.riding and absf(player.riding.speed) > .3) or (not player.riding and not player.is_on_floor()): say("请先落地或停车")
			else: phone.open()
			return
		if daily.showtime.action and not get_tree().paused and e.physical_keycode == KEY_SPACE:
			daily.showtime.finish()
			get_viewport().set_input_as_handled()
			return
		if daily.opened:
			if e.physical_keycode in [KEY_I,KEY_ESCAPE]: _pause(false)
			get_viewport().set_input_as_handled()
			return
		if e.physical_keycode == KEY_I and not get_tree().paused and not _midway() and dream.state == Dream.AWAKE:
			get_viewport().set_input_as_handled()
			if player.riding or player.flying or not player.is_on_floor():
				say("请先下车、落地再打开生活面板")
				return
			open_daily()
			return
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode in [KEY_F5, KEY_F9]:
		get_viewport().set_input_as_handled()
		if e.physical_keycode == KEY_F5: _save_game()
		else: _ask_load()
		return
	if get_tree().paused: return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_N:
				if travel: toggle_map()
			KEY_ESCAPE:
				if travel and metro.phase == metro.Phase.CHOOSE: metro.cancel_menu()
				else: _pause(true)
			KEY_H:
				settings.change("hud", not settings.v.hud)
				if settings.v.hud: _help(12)

func _process(dt: float) -> void:
	if get_tree().paused: return
	if _feedback.visible:
		_feedback_time -= dt
		if _feedback_time <= 0: _feedback.hide()
	var asleep := dream != null and dream.state == Dream.BUSY  # 合眼、睁眼的时候不显示字
	if travel and daily.showtime.action:
		daily.hide()
		$地名.hide()
		atlas.hide()
		$按键.text = "[空格] 跳过"
		$按键.modulate.a = float(settings.v.hud and settings.v.keys)
		return
	if $按键.text == "[空格] 跳过": _help(0)
	if travel: daily.tick(dt,settings.v.hud and not player.locked and not metro.visible)
	if travel: atlas.update_map(dt,settings.v.hud and not asleep and not player.locked)
	if travel:
		$按键.visible = not metro.visible
		$地名.visible = not metro.visible
		if metro.visible: return
	var car := player.riding
	$仪表.visible = car != null and settings.v.hud and not asleep
	if $仪表.visible:
		var gear := "倒车" if car.speed < -0.05 else ("前进" if car.speed > 0.05 else "静止")
		$仪表.text = "%s　%s　%03d km/h　%s" % [car.model, gear, roundi(absf(car.speed) * 3.6), "灯亮" if car.lamp else "灯灭"]
		if car is SkyFalcon: $仪表.text = car.display()
		elif car is DawnJet:
			$仪表.text += "\n" + car.jet_display()
	_help_t -= dt
	_msg_t -= dt
	var k := 1 - exp(-dt * 4)
	$按键.modulate.a = lerpf($按键.modulate.a, 1.0 if _help_t > 0 and settings.v.keys and settings.v.hud and not asleep else 0.0, k)
	$地名.modulate.a = lerpf($地名.modulate.a, 1.0 if _msg_t > 0 and settings.v.hud and not asleep else 0.0, k)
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
			if z and settings.v.places and not asleep: say(z)

func _find_zone(p: Vector3) -> String:
	var best := ""
	var vol := INF
	for a: Node3D in get_tree().get_nodes_in_group("地名"):
		if a.has_method("contains_local") and a.contains_local(a.to_local(p)):
			return a.name
		for c in a.get_children():
			if c is CollisionShape3D and c.shape is BoxShape3D:
				var s: Vector3 = c.shape.size
				var q: Vector3 = (c.global_transform.affine_inverse() * p).abs() * 2
				if q.x < s.x and q.y < s.y and q.z < s.z and s.x * s.y * s.z < vol:
					vol = s.x * s.y * s.z
					best = a.name
	return best
