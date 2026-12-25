extends CanvasLayer
## 进村时盖在最上面的加载画面。
## 世界在主线程里一口气搭好，各处的先后互相依赖，不能拆到多帧。所以搭的过程中由 tick() 隔一会儿补画一帧，
## 星河照样流动，进度照实往前走，系统也不会以为游戏没有响应。等世界真正画出来了再淡出。

const STEP := 25000  ## 隔多少微秒补一帧
const LOADED := 0.2  ## 读文件占进度条的前两成，后面是搭建
const WORK := 775000.0  ## 搭完整个世界大约要拼多少块面，只用来算进度

static var busy := false  ## 正在搭世界。造型每拼一块面都会来看，要尽量省
static var holding := false  ## 幕后还在布置开场（比如投胎去产房），先别淡出，布置好了改回 false
static var _cover: CanvasLayer
static var _done := 0
static var _last := 0
static var _painting := false  # 处理系统消息时又加了节点，别套着画
var _fill := ColorRect.new()
var _shown := LOADED
var _lights := []
var _words := 0
var _three := false  # 原来的 disable_3d
var _warm: SubViewport  # 见 _start_warm

## 幕还盖着，玩家看不见底下
static func up() -> bool:
	return is_instance_valid(_cover)

## 把封面上要留着的几样挪过来，盖到换完场景
static func raise(page: Control, keep: Array[Control], bar: ProgressBar) -> void:
	var cover := new()
	cover.layer = 120  # 比设置还高
	cover.process_mode = Node.PROCESS_MODE_ALWAYS
	var sheet := Control.new()
	sheet.theme = page.theme
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.add_child(sheet)
	var root := page.get_tree().root
	root.add_child(cover)
	# 搭的时候窗口变宽变高，星空来不及跟着铺开，垫一大块夜色，免得边上露出底下的东西
	var night := ColorRect.new()
	night.color = Color(0.02, 0.024, 0.05)
	night.position = Vector2(-8000, -8000)
	night.size = Vector2(24000, 24000)
	night.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.add_child(night)
	for c in keep: c.reparent(sheet, false)
	bar.value = 0
	cover._fill.color = Color("e0a43a")
	cover._fill.position = Vector2(2, 2)
	cover._fill.size = bar.size - Vector2(4, 4)
	bar.add_child(cover._fill)
	cover._fill.scale.x = LOADED
	_cover = cover

## 从这里开始补帧，直到 lower()。世界没搭好之前不画三维，也不收按键，免得碰到半成品。
func start() -> void:
	_done = 0
	holding = false
	_last = Time.get_ticks_usec()
	_three = get_window().disable_3d
	get_window().disable_3d = true
	get_window().gui_disable_input = true
	# 窗口一变大小，引擎就按新的清晰度重做字形，旧贴图当场作废；搭的时候标签没空重画，字会变成一个个方块。
	# 所以先把清晰度定住，搭完再放开。
	get_window().oversampling_override = get_window().get_oversampling()
	_start_warm()
	get_tree().node_added.connect(_hold)
	busy = true

## 着色器管线要等三维真画起来才会编，全堆到掀幕前那一帧会停上一两秒。
## 所以搭的时候就在一块看不见的小画面里跟着画同一个世界，东西一进树，后台就把它的管线编好。
func _start_warm() -> void:
	var w := get_window()
	_warm = SubViewport.new()
	_warm.size = Vector2i(64, 64)
	_warm.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	# 这几样不一样，管线也不一样，要跟主画面相同
	_warm.msaa_3d = w.msaa_3d
	_warm.use_taa = w.use_taa
	if w.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR2: _warm.scaling_3d_mode = w.scaling_3d_mode
	_warm.screen_space_aa = w.screen_space_aa
	var eye := Camera3D.new()
	eye.cull_mask = 0  # 什么都不画，只登记
	_warm.add_child(eye)
	add_child(_warm)
	eye.make_current()

## 灯都亮了，再从主镜头的位置由近到远真画几遍，影子和贴图也分几帧备好
func _rehearse() -> void:
	var cam := get_window().get_camera_3d()
	if not cam: return
	var eye := _warm.get_camera_3d()
	eye.global_transform = cam.global_transform
	eye.fov = cam.fov
	eye.near = cam.near
	eye.cull_mask = cam.cull_mask
	var reach := cam.far  # 先记下：预热要好几帧，中途换了场景镜头就没了
	for far: float in [4.0, 12.0, 40.0, 150.0, 1000.0, reach]:
		eye.far = minf(far, reach)
		await get_tree().process_frame
		await get_tree().process_frame

func _stop_warm() -> void:
	if is_instance_valid(_warm): _warm.queue_free()

# 每盏灯都要跟周围的物件一一配对，全城几百盏一起亮会卡两秒。进树时先摁住，搭完再分批放开。
# 只动渲染端，不碰节点的 visible，别处照常管灯。
func _hold(n: Node) -> void:
	pulse()
	# 两千多块立体字都等到第一帧末尾才一起排版，在它们中间插着补帧
	if n is Label3D:
		_words += 1
		if _words % 16 == 0: pulse.call_deferred()
	if not n is Light3D: return
	_lights.append(n)
	RenderingServer.instance_set_visible(n.get_instance(), false)

## 搭建时随手叫一下，没到时间就什么也不做
static func tick() -> void:
	if OS.get_thread_caller_id() != OS.get_main_thread_id(): return
	_done += 1
	pulse()

## 只看时间，不算进度
static func pulse() -> void:
	if not busy: return
	var now := Time.get_ticks_usec()
	if now - _last < STEP or _painting: return
	_painting = true
	_cover._paint((now - _last) / 1e6)
	_painting = false
	_last = Time.get_ticks_usec()

func _paint(dt: float) -> void:
	# 这时节点的重画都还排着队，直接改画布上的变换才会马上生效
	_shown = maxf(_shown, lerpf(LOADED, 0.94, minf(1.0, _done / WORK)))
	RenderingServer.canvas_item_set_transform(_fill.get_canvas_item(), Transform2D(0, Vector2(_shown, 1), 0, _fill.position))
	DisplayServer.process_events()
	RenderingServer.force_draw(true, dt)

## 新场景已经在树上：先在幕后把头几帧的卡顿盖住，再淡出
func lower() -> void:
	var tree := get_tree()
	var w := get_window()
	await tree.process_frame
	await tree.process_frame
	tree.node_added.disconnect(_hold)
	var batch := 4
	var i := 0
	while i < _lights.size():
		var t := Time.get_ticks_usec()
		for l in _lights.slice(i, i + batch):
			if is_instance_valid(l) and l.is_inside_tree(): RenderingServer.instance_set_visible(l.get_instance(), l.is_visible_in_tree())
		i += batch
		_shown = maxf(_shown, lerpf(0.94, 1.0, minf(1.0, float(i) / _lights.size())))
		_fill.scale.x = _shown
		await tree.process_frame
		batch = maxi(2, batch / 2) if Time.get_ticks_usec() - t > STEP * 1.5 else mini(batch * 2, 64)
	# 投胎、搭出生的家也算在搭世界里，照样补帧。万一没人来放，也不能一直盖着
	var since := Time.get_ticks_msec()
	while holding and Time.get_ticks_msec() - since < 15000: await tree.process_frame
	holding = false
	busy = false
	w.oversampling_override = 0.0
	await _rehearse()
	w.disable_3d = _three
	await _settle()
	_stop_warm()
	w.gui_disable_input = false
	# 搭的时候切走了窗口，现在补上通知，该暂停就暂停
	if not w.has_focus() and tree.current_scene: tree.current_scene.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	# 按帧限着步子淡，偶尔卡一帧也不会一下子跳没
	var sheet: Control = get_child(0)
	while sheet.modulate.a > 0.0:
		await tree.process_frame
		sheet.modulate.a -= minf(get_process_delta_time(), 1.0 / 30) / 0.45
	queue_free()

## 三维头几帧要编着色器、传贴图，会一卡一卡的。等帧匀了再放人看，最多等两秒半。
func _settle() -> void:
	var recent := PackedInt64Array()
	var last := Time.get_ticks_msec()
	var since := last
	while true:
		await get_tree().process_frame
		var now := Time.get_ticks_msec()
		if recent.is_empty(): since = now
		recent.append(now - last)
		last = now
		if now - since > 2500: return
		if recent.size() < 8: continue
		var tail := Array(recent.slice(-6))
		if tail.max() < maxf(45, tail.min() * 1.7): return

## 没进成村：把东西原样还给封面
func cancel(page: Control) -> void:
	busy = false
	get_tree().node_added.disconnect(_hold)
	get_window().oversampling_override = 0.0
	get_window().disable_3d = _three
	get_window().gui_disable_input = false
	_fill.queue_free()
	get_child(0).get_child(0).free()  # 垫底的夜色不还
	for c in get_child(0).get_children(): c.reparent(page, false)
	queue_free()
