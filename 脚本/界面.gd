extends CanvasLayer
## 提示文字、地名、暂停。地名来自“地名”分组里的 Area3D：新地方放一个盒子、起好名字就会显示。

@export var player: Player
@export var day_night: DayNight
@export var dream: Dream
@export var travel: Travel
const Saves := preload("res://脚本/存档.gd")
const Cover := preload("res://脚本/加载幕.gd")
var _confirm_load := false
var _confirm_menu := false
const AUTOSAVE_EVERY := 180.0  ## 玩着的时候每隔几秒自动存一次，暂停时不计
var autosave := not OS.has_environment("DREAM_TEST")  ## 测试里默认关掉，免得盖掉测试自己存的档
var _autosave_t := 0.0
var _autosave_due := false  ## 入梦、醒来、进城回村后要存；半道上存不了，等落定了再存
var _feedback: Label  # 存读档的回话，关了提示也要看得见
var _feedback_time := 0.0
var _help_t := 14.0
var _msg_t := 0.0
var _zone := ""
var _zone_t := 0.0
var _place_shown := false  ## 字条上现在是地名，不是别的话
var settings := preload("res://脚本/设置.gd").new()
var _sample_position := Vector3.INF
var _sample_zone := ""
var transport := preload("res://脚本/出行.gd").new()
var metro := preload("res://脚本/地铁.gd").new()
var daily := preload("res://脚本/生活面板.gd").new()
var phone := preload("res://脚本/手机.gd").new()
var emergency := preload("res://脚本/街头急事.gd").new()  ## 街上的急事和 110、119、120、122
var asks := preload("res://脚本/问答.gd").new()  ## 跟人当面谈事，按 1、2、3 回话
var freight := preload("res://脚本/物流.gd").new()  ## 物流：货车、快递、外卖
var atlas := preload("res://脚本/地图.gd").new()
var touch: Control  ## 触屏按钮，只有手机上有
var bag: Control
var life_story: Control  ## 人生模式，Tab 打开
var _sample_age := 0.0
var _showing_skip := false

var online := false

func _ready() -> void:
	online = get_tree().has_meta("room_options")
	if online:
		autosave = false
		get_parent().set_meta("online",true)
		get_parent().add_child.call_deferred(preload("res://脚本/同游.gd").new())
		hide()
	add_child(settings)
	if travel:
		add_child(atlas)
		atlas.preferences = settings.v
		atlas.setup(travel)
		add_child(daily)
		daily.setup(atlas)
		daily.closed.connect(_pause.bind(false))
		add_child(metro)
		metro.setup(travel,atlas)
		daily.actions.place_lockers()
		var shops := preload("res://脚本/商业街.gd").new()
		travel.city.add_child(shops)
		travel.city.estates.say = func(words: String) -> void: say(words,8)
		shops.setup(daily,metro)
		var traffic := preload("res://脚本/街上.gd").new()
		traffic.setup(travel,atlas.network,metro.gates)
		add_child(transport)
		transport.setup(travel,atlas,traffic)
		emergency.setup(travel,self)
		asks.setup(self)
		add_child(asks)
		for u in travel.city.units: u.link(travel,self)
		var court := travel.city.get_node_or_null("星华法院·公开庭审")
		if court: court.link(travel,self)
		travel.city.crafts.link(travel,self)
		freight.setup(travel,self,shops)
		travel.city.coal.link(travel,self)
		travel.city.gravel.link(travel,self)
		travel.city.works.link(travel,self)
		var farm := get_node_or_null("../农场")
		if farm: farm.setup(travel,self)
		atlas.arrived.connect(say)
		atlas.closed.connect(toggle_map)
		move_child(atlas, -1)
		move_child(atlas.guide, atlas.get_index())
		if settings.mobile():
			touch = preload("res://脚本/触屏.gd").new()
			add_child(touch)
		add_child(phone)
		phone.setup.call_deferred(atlas)
		life_story = preload("res://脚本/人生.gd").new()
		add_child(life_story)
		life_story.setup(self)
		bag = preload("res://脚本/背包.gd").new()
		add_child(bag)
		bag.setup(self)
	else:
		emergency.talk.free()
		emergency.free()
		asks.free()
		freight.free()
		phone.free()
		daily.free()
		atlas.free()
		metro.free()
		transport.free()
	settings.closed.connect(_pause.bind(false))
	if travel: settings.closed.connect(func(): atlas.update_map(1, settings.v.hud and not player.locked))
	if day_night.is_node_ready():
		settings.bind_world(player, day_night)
	else:
		day_night.ready.connect(settings.bind_world.bind(player, day_night))
	if settings.mobile(): $互动.interaction_key = "互动"
	player.hint.connect(func(s: String): $互动.prompt(touch.words(s) if touch else s))
	settings.save_asked.connect(_save_game)
	settings.load_asked.connect(_ask_load)
	settings.menu_asked.connect(_ask_menu)
	settings.quitting.connect(_autosave_now)
	_feedback = $地名.duplicate()
	add_child(_feedback)
	_feedback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feedback.anchor_top = 0.12
	_feedback.anchor_bottom = 0.12
	_feedback.modulate.a = 1.0
	_feedback.hide()
	var resume := Saves.pending
	if resume:
		Saves.pending = false
		_load_game.call_deferred()
	player.notice.connect(say)
	day_night.notice.connect(say)
	player.fly_changed.connect(func(_f): _help(8))
	player.ride_changed.connect(func(v): _help(12 if v else 6))
	if travel: transport.fleet.sat.connect(func(): _help(8))
	if dream:
		dream.notice.connect(say)
		dream.changed.connect(func(_d):
			_help(12)
			_autosave_due = true)
	if travel:
		travel.notice.connect(say)
		BackgroundMusic.set_city(travel.in_city)
		travel.moved.connect(BackgroundMusic.set_city)
		travel.moved.connect(func(_c):
			_help(8)
			_autosave_due = true)
	_help(12)
	_pause(false)
	if not resume and not online: _opening()

func _opening() -> void:
	while Cover.up():  # 加载幕撤了再开始计时
		await get_tree().process_frame
		if not is_inside_tree(): return  # 幕还没撤完就回了主菜单
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	tw.tween_interval(3.85)
	tw.tween_callback(_first_night)

func _first_night() -> void:
	if not travel or _midway() or dream.state != Dream.AWAKE or not settings.v.keys: return
	if player.riding or player.flying or atlas.target.is_finite() or travel.in_city: return
	if player.global_position.distance_to(dream.spot.global_position) > 28: return
	if settings.mobile():
		say("点地图，选星河枕寻路" if dream.sleepy() else "点更多，按住快进拨到天黑", 5)
	elif dream.sleepy(): say("夜深了，按 P 找炕头的星河枕", 5)
	else: say("按住 X 拨到天黑，再去西间枕河入梦", 5)

func _help(sec: float) -> void:
	_help_t = sec * settings.v.tips_time / 100.0
	if settings.mobile():
		$按键.set_items({"摇杆":"推到底加速", "右侧滑动":"转向"}.merged({"人生":"近况、出门"} if life_story and life_story.active() else {"地图":"寻枕"}))
		return
	var keys: Dictionary
	if travel and phone.visible:
		$按键.set_items(phone.help())
		return
	if player.riding is SkyFalcon:
		keys = {"空格":"爬升", "C":"下降", "W":"加速", "Shift+W":"加力", "S":"悬停", "A D":"转向", "E":"离机"}
	elif player.riding and player.riding.name=="叉车":
		keys = {"W S":"前后", "A D":"转向", "Q":"举叉", "C":"落叉", "空格":"急刹", "V":"视角", "E":"下车"}
	elif player.riding and player.riding.name=="推土机":
		keys = {"W S":"前后", "A D":"转向", "Q":"抬铲", "C":"落铲", "空格":"急刹", "V":"视角", "E":"下车"}
	elif player.riding and player.riding.name in ["铁球吊车","破碎锤挖掘机"]:
		keys = {"W S":"前后", "A D":"转向", "Q C":"升降臂", "按住 R":"摆球" if player.riding.name=="铁球吊车" else "破碎", "空格":"急刹", "V":"视角", "E":"下车"}
	elif player.riding and player.riding.name=="装载机":
		keys = {"W S":"前后", "A D":"转向", "Q":"举斗", "C":"落斗", "按住 R":"翻斗", "空格":"急刹", "V":"视角", "E":"下车"}
	elif player.riding:
		keys = {"W":"加速", "S":"刹车或倒车", "A D":"转向", "空格":"急刹", "V":"视角", "L":"车灯", "E":"下车"}
	elif travel and transport.fleet.seated():
		keys = {"E":"起身", "回车":"眯一会儿", "鼠标":"看"}
	elif travel and travel.city.park and travel.city.park.ride:
		keys = travel.city.park.help()
	elif travel and (travel.city.firehouse and travel.city.firehouse.climb.on or travel.city.works.climb.on or travel.city.units.any(func(u): return "climb" in u and u.climb.on)):
		keys = {"W":"往上爬", "S":"往下爬", "E":"松手", "V":"视角"}
	elif travel and travel.city.firehouse and travel.city.firehouse.gun.kind:
		keys = {"WASD":"走动", "按住 E":"喷", "V":"视角"}
	elif travel and travel.city.sanitation.tool.kind:
		keys = {"WASD":"走动", {"扫帚":"按住 E","铁锹":"E","盐桶":"按住 E"}[travel.city.sanitation.tool.kind]:{"扫帚":"扫","铁锹":"铲","盐桶":"撒盐"}[travel.city.sanitation.tool.kind], "V":"视角"}
	elif player.flying:
		keys = {"WASD":"飞行", "空格":"上升", "C":"下降", "滚轮":"调速", "Shift":"加速", "F":"落下"}
	else:
		keys = {"WASD":"走动", "Shift":"跑", "空格":"跳", "E":"互动", "V":"视角", "F":"飞行"}
	if player.baby:
		keys = {"按住空格":"哭"}
		var hands: bool = life_story.years() >= .25
		if player.held: keys.merge({"W A D":"探身，往那边去", "按住 S":"打挺下来"})
		elif not player.lying: keys = {"WASD":"爬" if player.crawling else "走动", "E":"抓东西、要抱"}.merged(keys)
		elif life_story.years() >= 4.0 / 12: keys.merge({"A D":"左右晃，翻身", "按住 W":"趴着抬头"})
		if not player.held and life_story.household and life_story.household.nurse.toddle.walker(): keys["按住 C"] = "趴下来钻"
		var up: String = life_story.household.nurse.first.mode if life_story.household else ""
		if up == "扶": keys = {"A D":"扶着横着挪", "E":"松手", "S":"坐下", "按住空格":"哭"}
		elif up == "走": keys = {"W":"迈步", "A D":"歪了就往另一边扳", "S":"坐下", "按住空格":"哭"}
		if life_story.household and life_story.household.nurse.trip.car.aboard: keys = {"按住 S":"靠边下车", "按住空格":"哭", "不动":"睡一觉"}
		var chair = life_story.household.nurse.seat() if life_story.household else null
		if chair == null and life_story.household and life_story.household.nurse.trip.pram and (life_story.household.nurse.trip.pram.on or life_story.household.nurse.trip.pram.pushing): chair = life_story.household.nurse.trip.pram
		if chair: keys = chair.help()
		if life_story.years() >= 8.0 / 12 and not player.full and not chair: keys["空格两下"] = "叫人"
		if player.full and not player.pushing: keys.merge({"E":"松手，按住一甩就扔", "点空格":"塞嘴里"}, true)
		elif hands and not keys.has("E"): keys["E"] = "抓"
		keys.merge({"鼠标":"看", "V":"视角", "Tab":"人生", "F1":"指南", "Esc":"设置"})
		$按键.set_items(keys)
		return
	if dream and dream.state == Dream.DREAMING: keys["R"] = "醒来"
	elif travel:
		if not player.riding and not player.flying:
			keys["I"] = "生活"
			keys["F2"] = "背包"
			if player.life.data.enabled: keys["1/2"] = "吃喝"
		if player.life.data.enabled: keys["Y"] = "手机"
		if travel.in_city: keys["G"] = "回村"
		elif not player.riding and not player.flying: keys["P"] = "寻枕"
		keys["O"] = "救援停车" if player.riding else "出行"
	if travel: keys["N"] = "地图"
	if life_story and life_story.bus.aboard:
		$按键.set_items(life_story.bus.help().merged({"N":"地图", "Tab":"人生", "Esc":"设置"}))
		return
	if life_story and life_story.active():
		for k in ["F","G","P"]: keys.erase(k)
		keys["Tab"] = "人生"
	keys["F1"] = "指南"
	keys["Esc"] = "设置"
	$按键.set_items(keys)

func _pillow_navigation() -> void:
	if not travel or _midway(): return
	if atlas.seeking_pillow():
		atlas.clear()
		say("已取消星河枕导航")
	else:
		atlas.update_map(1, settings.v.hud)
		atlas.navigate(atlas.shortcuts["星河枕"], "星河枕")
		if not atlas.seeking_pillow(): return
		if travel.in_city: say("星河枕在星兜沟东院，按 G 回村", 5)
		elif not dream.sleepy(): say("天还亮着，按住 X 拨到天黑", 5)
		else: say("跟着金色星标走，按 P 取消导航", 4)
	if not settings.v.hud: _report("按 H 显示导航" if atlas.seeking_pillow() else "已取消导航")

func say(s: String, sec := 2.6) -> void:
	$地名.text = touch.words(s) if touch else s
	_place_shown = false
	_fit($地名)
	_msg_t = sec * settings.v.message_time / 100.0

func toggle_map() -> void:
	if bag: bag.close()
	if not atlas.expanded and (get_tree().paused or _midway()): return
	if not atlas.expanded: atlas.update_map(1,true)
	atlas.set_expanded(not atlas.expanded)
	if atlas.expanded:
		get_tree().paused = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		_pause(false)
		atlas.update_map(1,settings.v.hud)

func _pause(v: bool, guide := false) -> void:
	if bag: bag.close()
	if travel and phone.visible: phone.stow()
	if travel and daily.opened: daily.show_menu(false)
	if travel and atlas.expanded: atlas.set_expanded(false)
	_confirm_load = false
	_confirm_menu = false
	_feedback.hide()
	get_tree().paused = v
	if v:
		if touch: touch._reset()
		settings.open_menu(guide)
	aim(v)

## 鼠标归谁：有菜单时放开，走路时锁着转头。自动测试时不锁，免得影响正在用电脑的人
func aim(menu := false) -> void:
	if travel and (metro.phase == metro.Phase.CHOOSE or transport.riding): menu = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if menu or is_instance_valid(computer) or settings.free_mouse() else Input.MOUSE_MODE_CAPTURED

func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE  # 退出前一定放开鼠标

var _safe := Rect2()

func _mobile_layout() -> void:
	var area := settings.safe_rect(get_viewport().get_visible_rect().size)
	if _safe == area: return
	_safe = area
	touch._reset()
	phone.cancel_touch()
	atlas.safe_layout(area)
	daily.corner = area.position + Vector2(48,154)
	daily.queue_redraw()
	life_story._layout()
	life_story.queue_redraw()
	$按键.offset_left = area.position.x + 22
	# 左下摇杆中心距底边 194，半径 124。
	$按键.offset_bottom = area.end.y - get_viewport().get_visible_rect().size.y - 340

func _notification(what: int) -> void:
	if online: return
	if Cover.busy: return  # 世界还没搭完，这时存档、暂停都会碰到半成品
	if touch and is_node_ready():
		# 无窗口回归时，加载幕会补发无焦点通知；系统暂停仍照常处理。
		if what == NOTIFICATION_APPLICATION_FOCUS_OUT and Cover.up() and DisplayServer.get_name() == "headless": return
		if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_RESUMED]:
			touch._reset()
			phone.cancel_touch()
			atlas.cancel_touch()
			if what == NOTIFICATION_APPLICATION_RESUMED:
				_mobile_layout()
				return
			if not get_tree().paused: _pause(true)
			if what == NOTIFICATION_APPLICATION_PAUSED and autosave:
				_autosave_due = true
				_autosave_now()
			return
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		if is_instance_valid(computer) and not get_tree().paused: computer.close()
		elif settings.panel.visible: settings.close_menu()
		elif travel and phone.visible: phone.key(KEY_ESCAPE)
		elif life_story and life_story.opened:
			if life_story.page != "回顾": life_story.close()
		elif travel and daily.opened: _pause(false)
		elif travel and transport.visible and not transport.riding: transport.close()
		elif travel and atlas.expanded: toggle_map()
		elif travel and metro.phase == metro.Phase.CHOOSE: metro.cancel_menu()
		elif touch and touch.placing(): player.spare.cancel()
		elif touch and touch.more: touch._reset()
		else: _pause(true)
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not OS.has_environment("DREAM_TEST") and not get_tree().paused and settings.v.pause_background: _pause(true)
	# 点窗口右上角关掉，或者手机切到后台（随时可能被系统杀掉），都先存一下
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED] and is_node_ready(): _autosave_now()

## 醒着是麻纸字条，梦里换成蓝印花布
var _dreaming := false
func _dress(dreaming: bool) -> void:
	if dreaming == _dreaming: return
	_dreaming = dreaming
	$按键.dreaming = dreaming
	$互动.dreaming = dreaming
	for label: Label in [$地名, _feedback]:
		label.theme_type_variation = &"ClothSlip" if dreaming else &"PaperSlip"
		_fit(label)

## 字条按字数收放，始终居中
func _fit(label: Label) -> void:
	var half := ceilf(label.get_minimum_size().x * 0.5)
	label.offset_left = -half
	label.offset_right = half

func _report(message: String) -> void:
	if get_tree().paused:
		settings.tell(message)
	else:
		_feedback.text = message
		_fit(_feedback)
		_feedback.show()
		_feedback_time = 3.0

# 入梦、醒来、进城的半道上不能存读
func _midway() -> bool:
	return dream == null or dream.state == Dream.BUSY or player.locked

func _save_game() -> void:
	if online: return
	_confirm_load = false
	if _midway(): _report("请等出站或场景切换结束后再存档")
	elif Saves.save_game(get_parent(), dream, travel):
		_autosave_t = 0
		_report("已存档")
	else: _report("存档失败，请检查磁盘空间")

## 自动存档：不打扰，只在角落提一句。入梦醒来的半道上存不了，返回 false 留到下回。
func _autosave_now() -> bool:
	if not autosave or _midway() or (touch and (travel._busy or Cover.up())): return false
	_autosave_due = false
	_autosave_t = 0
	if not Saves.save_game(get_parent(), dream, travel): return false
	if not get_tree().paused: _report("已自动存档")
	return true

# 第一次问一声，再来一次才读
func _ask_load() -> void:
	if online: return
	if _midway(): _report("请等出站或场景切换结束后再读档")
	elif _confirm_load:
		settings.close_menu()
		_load_game()
	elif not FileAccess.file_exists(Saves.PATH) and not FileAccess.file_exists(Saves.BACKUP): _report("还没有存档，请先存档")
	else:
		_pause(true)
		_confirm_load = true
		_confirm_menu = false
		settings.tell("没存的会丢，再点读档确认")

# 回封面前先存一下；半道上存不了就问一声，再点一次才走
func _ask_menu() -> void:
	if not _autosave_now() and not _confirm_menu:
		_confirm_menu = true
		_confirm_load = false
		settings.tell("现在存不了档，没存的会丢，再点一次返回")
		return
	get_tree().paused = false
	get_tree().change_scene_to_file("res://场景/封面.tscn")

func _load_game() -> void:
	if travel:
		daily.showtime.pending_fall = false
		atlas.clear()
	_sample_position = Vector3.INF
	_zone = ""
	_zone_t = 0
	_msg_t = 0
	$互动.prompt("")
	_report(Saves.restore(get_parent(), dream, travel))
	# 手机延迟初始化，开局立刻读档时城市生活还没就绪。
	if travel and phone.city.world:
		phone.city.sync()
		if player.life.data.city.route: phone.route(phone.target())
	if travel and player.life.data.job and dream.state == Dream.AWAKE:
		daily._route(player.life.data.job,true)
	settings.change("running", day_night.running)
	_help(8)

func open_daily() -> void:
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	atlas.guide.hide()
	daily.show_menu(true)

var computer: Node2D

func _input(e: InputEvent) -> void:
	if online: return
	if bag and bag.visible and not get_tree().paused:
		if e is InputEventMouseButton and e.pressed:
			if e.button_index == MOUSE_BUTTON_LEFT and not bag.tap(e.position): bag.close()
			get_viewport().set_input_as_handled()
			return
		if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode in [KEY_ESCAPE,KEY_F2,KEY_I,KEY_TAB,KEY_N,KEY_Y,KEY_O,KEY_E,KEY_F1,KEY_F9]:
			bag.close()
			if e.physical_keycode in [KEY_ESCAPE,KEY_F2]:
				get_viewport().set_input_as_handled()
				return
	if is_instance_valid(computer) and not get_tree().paused:
		computer.handle(e)
		get_viewport().set_input_as_handled()
		return
	if travel and e is InputEventKey and e.pressed and not e.echo and not get_tree().paused and (emergency.key(e.physical_keycode) or asks.key(e.physical_keycode)):
		get_viewport().set_input_as_handled()
		return
	if travel and phone.visible and not get_tree().paused and e is InputEventKey and e.pressed and not e.echo:
		if phone.key(e.physical_keycode):
			get_viewport().set_input_as_handled()
			return
	if life_story and life_story.handle(e):
		get_viewport().set_input_as_handled()
		return
	if travel and e is InputEventKey and e.pressed and not e.echo:
		if transport.visible and not transport.riding:
			if get_viewport().gui_get_focus_owner() is LineEdit and e.physical_keycode != KEY_ESCAPE: return  # 正在输站名
			if e.physical_keycode in [KEY_O,KEY_ESCAPE]: transport.close()
			get_viewport().set_input_as_handled()
			return
		if transport.riding and e.physical_keycode == KEY_ENTER and not get_tree().paused:
			transport.skip()
			get_viewport().set_input_as_handled()
			return
		if transport.fleet.seated() and e.physical_keycode in [KEY_ENTER, KEY_KP_ENTER] and not get_tree().paused:
			get_viewport().set_input_as_handled()
			transport.fleet.nap()
			return
		if e.physical_keycode == KEY_O and not get_tree().paused and not daily.showtime.action:
			transport.open()
			get_viewport().set_input_as_handled()
			return
		if e.physical_keycode == KEY_Y and not get_tree().paused and not _midway() and dream.state == Dream.AWAKE:
			get_viewport().set_input_as_handled()
			if not player.life.data.enabled: say("按 I 开启生存玩法后使用手机")
			elif player.flying or (player.riding and absf(player.riding.speed) > .3) or (not player.riding and not player.is_on_floor()): say("请先落地或停车")
			else: phone.open()
			return
		if e.physical_keycode in [KEY_PERIOD,KEY_SLASH] and not player.secondary_keys.has(e.physical_keycode):
			if bag and not bag.visible and not phone.visible and not daily.opened and not get_tree().paused and is_instance_valid(player._treat) and player.life.data.in_hand:
				bag.selected=bag.keys.find(player.life.data.in_hand)
				if e.physical_keycode==KEY_PERIOD: bag.consume()
				else: say(bag.put_down())
				get_viewport().set_input_as_handled()
				return
		if e.physical_keycode == KEY_3 and not get_tree().paused and not _midway() and dream.state == Dream.AWAKE and not phone.visible and not bag.visible and not player.secondary_keys.has(KEY_3):
			get_viewport().set_input_as_handled()
			daily.actions.change_clothes()
			return
		if daily.showtime.action in daily.showtime.INTERRUPTIBLE and not get_tree().paused and e.physical_keycode == KEY_E:
			daily.showtime.interrupt()
			get_viewport().set_input_as_handled()
			return
		if daily.showtime.action and not get_tree().paused and e.physical_keycode == KEY_SPACE:
			daily.showtime.finish()
			get_viewport().set_input_as_handled()
			return
		if daily.showtime.action and not get_tree().paused and e.physical_keycode == KEY_E and daily.showtime.reel():
			get_viewport().set_input_as_handled()
			return
		if e.physical_keycode in [KEY_1,KEY_2] and not get_tree().paused and not _midway() and dream.state == Dream.AWAKE:
			get_viewport().set_input_as_handled()
			daily.actions.quick(1 if e.physical_keycode == KEY_1 else 2)
			return
		if daily.opened:
			if e.physical_keycode in [KEY_I,KEY_ESCAPE]: _pause(false)
			get_viewport().set_input_as_handled()
			return
		if e.physical_keycode == KEY_F2 and not get_tree().paused and not _midway() and dream.state == Dream.AWAKE:
			get_viewport().set_input_as_handled()
			bag.toggle()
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
			KEY_F1: _pause(true, true)
			KEY_P: _pillow_navigation()
			KEY_N:
				if travel: toggle_map()
			KEY_ESCAPE:
				if travel and metro.phase == metro.Phase.CHOOSE: metro.cancel_menu()
				else: _pause(true)
			KEY_H:
				settings.change("hud", not settings.v.hud)
				if settings.v.hud: _help(12)

func _process(dt: float) -> void:
	if online: return
	if touch: _mobile_layout()
	if get_tree().paused: return
	if is_instance_valid(player) and day_night:player.life.sync_npcs(day_night.date)
	var weather := -1 if day_night.dream > 0.5 else day_night.weather_mode
	BackgroundMusic.set_context(player.flying, weather, day_night.sun_height < -3.0)
	_autosave_t += dt
	if _autosave_t >= AUTOSAVE_EVERY: _autosave_due = true
	if _autosave_due and autosave and not _midway(): _autosave_now()
	# 字条按看得见的时间算：加载幕盖着时不走，卡一下也最多算 0.1 秒
	var seen := 0.0 if Cover.up() else minf(dt, 0.1)
	if _feedback.visible:
		_feedback_time -= seen
		if _feedback_time <= 0: _feedback.hide()
	var asleep := dream != null and dream.state == Dream.BUSY  # 合眼、睁眼的时候不显示字
	_dress(dream != null and dream.state == Dream.DREAMING)
	$互动.visible = settings.v.hud and settings.v.interaction and not player.locked
	if travel and daily.showtime.action:
		daily.hide()
		atlas.hide()
		atlas.guide.hide()
		# 钓鱼要看提示等咬钩，其他动作收起地名
		var fishing: bool = daily.showtime.action == "钓鱼"
		_msg_t -= seen
		$地名.visible = fishing and settings.v.hud
		$地名.modulate.a = 1.0 if _msg_t > 0 else 0.0
		var skip := "钓鱼" if fishing else "跳过"
		if fishing and daily.showtime.biting(): skip = "咬钩"
		if $按键.get_meta("skip","") != skip:
			_showing_skip = true
			$按键.set_meta("skip",skip)
			$按键.set_items({"E":"提竿！","空格":"收竿"} if skip == "咬钩" else {"E":"提竿","空格":"收竿"} if fishing else {"空格":"跳过"})
		$按键.visible = settings.v.hud and settings.v.keys and not settings.mobile()
		$按键.modulate.a = 1.0
		return
	if _showing_skip:
		_showing_skip = false
		$按键.set_meta("skip","")
		$按键.modulate.a = 0.0
		_help(0)
	if travel: daily.tick(dt,settings.v.hud and settings.v.needs_hud and not player.locked and not metro.visible)
	if travel: atlas.update_map(dt,settings.v.hud and not asleep and not player.locked)
	if travel:
		var passenger := metro.visible or transport.riding
		$按键.visible = settings.v.hud and not player.locked and not passenger
		$地名.visible = settings.v.hud and not asleep and not passenger
		if passenger:
			$仪表.hide()
			return
	var car := player.riding
	$仪表.visible = car != null and settings.v.dashboard and settings.v.hud and not asleep
	if $仪表.visible:
		var gear := "倒车" if car.speed < -0.05 else ("前进" if car.speed > 0.05 else "静止")
		var unit: int = settings.v.units
		var speed := roundi(absf(car.speed) * [3.6, 2.236936, 1.0][unit])
		var speed_text := "%03d %s" % [speed, ["km/h", "mph", "m/s"][unit]]
		$仪表.text = "%s　%s　%s　%s" % [car.model, gear, speed_text, "灯亮" if car.lamp else "灯灭"]
		if car is SkyFalcon: $仪表.text = car.display(speed_text)
		else:
			$仪表.text += "\n车况 %d%%　"%ceili(car.condition)
			if not car.pedal: $仪表.text += ("电量" if car.model == "共享电动车" else "油量")+" %d%%　"%ceili(car.fuel)
			$仪表.text += ("点出行救援／停车" if life_story.active() else "更多 → 出行") if touch else "O 救援／停车"
			if car is DawnJet: $仪表.text += "\n" + car.jet_display()
		_fit($仪表)
	_help_t -= dt
	_msg_t -= seen
	var k := 1 - exp(-dt * 4)
	$按键.modulate.a = lerpf($按键.modulate.a, 1.0 if _help_t > 0 and settings.v.keys and settings.v.hud and not asleep else 0.0, k)
	$地名.modulate.a = lerpf($地名.modulate.a, 1.0 if _msg_t > 0 and settings.v.hud and not asleep else 0.0, k)
	# 静止时复用结果，定期刷新以兼容移动或新加入的地名区域。
	_sample_age += dt
	if _sample_age >= (0.1 if _sample_position != player.global_position else 0.2):
		_sample_position = player.global_position
		_sample_zone = _find_zone(_sample_position + Vector3.UP * 0.5)
		_sample_age = 0.0
	var z := _sample_zone
	if z == _zone: _zone_t = 0
	else:
		_zone_t += seen
		# 正说着别的话就等它说完，再报地名
		if _zone_t > 0.35 and (_place_shown or _msg_t <= 0):
			_zone = z
			if z and settings.v.places and not asleep:
				say(z)
				_place_shown = true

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
					best = preload("res://脚本/路网.gd").station_name(a.name)
	return best
