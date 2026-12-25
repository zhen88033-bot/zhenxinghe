extends Node
signal scaled(on: bool)  ## 正在放大。FSR 自己会锐化，外面那遍锐化就不用了
## 盯着帧率上限跑：显卡赶不上时把 3D 渲染比例降一档，抗锯齿在小画面上做，再用 FSR 1 放大锐化（FSR 2 光自己在 4K 上就要近 3 毫秒，省下的又花掉了，所以默认不用，设置里可以开）；宽裕了再升回去。界面和文字始终按原尺寸画。
## 物理步也跟着帧率走，不然画面有 120 帧，人和车还是一秒动 60 下。跟不上时退回 60 步。
const STEPS := [1.0, 0.85, 0.77, 0.7, 0.64, 0.58, 0.5, 0.42]
const LOOK := 0.5       # 多久看一次，秒
static var thrifty := false  ## 正冲着 90 帧以上跑：远处的、看不见的可以隔几步、隔几帧算一次
var on := false
var target := 0         # 要跑多少帧，0 是不限
var level := 0          # 现在是 STEPS 第几档
var ceiling := 1.0      # 设置里的 3D 渲染比例，只往下降，不超过它
var smooth := false     # 设置里开没开 TAA
var fsr2 := false       # 设置里开没开 FSR 2。它自带时间抗锯齿，不降比例时也用它，免得一升一降画面变样
var _time := 0.0
var _frames := 0
var _gpu := 0.0
var _calm := 0.0        # 宽裕了多久
var _wait := 4.0        # 要宽裕多久才升一档。刚升就掉回来的话加倍，免得来回跳
var _since := INF       # 上次升档过了多久
var _before := 0.0      # 刚降档前一帧多少毫秒，0 是没在看
var _was := 0           # 降之前在第几档
var _hold := 0.0        # 降了也没用（卡在处理器上），这么久以内别再降
var _slow := 0.0
var _rest := 0.0        # 物理退回 60 步以后，多久再试
var _penalty := 5.0

func setup(active: bool, cap: int, scale: float, taa: bool, second := false) -> void:
	if ceiling != scale or active != on or cap != target:
		level = 0
		_calm = 0
		_wait = 4
		_since = INF
	on = active
	thrifty = active and (cap==0 or cap>90)
	target = cap
	ceiling = scale
	smooth = taa
	fsr2 = second
	RenderingServer.viewport_set_measure_render_time(get_window().get_viewport_rid(),on)
	_reset()
	_before = 0
	_hold = 0
	_rest = 0
	_penalty = 5
	_physics(on)
	set_process(on)
	show_scale()

func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE:
		_physics(false)
		thrifty = false

func _physics(quick: bool) -> void:
	Engine.physics_ticks_per_second = clampi(target if target else 120,60,120) if quick else 60

func show_scale() -> void:
	var w := get_window()
	var s: float = ceiling*STEPS[level]
	var rebuilt := on and s < 0.999
	# FSR 2 只能放大。比例超过 100% 是往回缩，这时改用 TAA 顶上
	var second := fsr2 and s <= 1.001
	w.use_taa = (smooth or fsr2) and not second
	w.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2 if second else Viewport.SCALING_3D_MODE_FSR if rebuilt else Viewport.SCALING_3D_MODE_BILINEAR
	w.fsr_sharpness = 0.2
	w.scaling_3d_scale = s
	# 有时间抗锯齿抹匀，影子边少采几次样看不出来，4K 下能省 3 毫秒多
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW if on and (smooth or fsr2) else ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality"))
	scaled.emit(rebuilt)

func _reset() -> void:
	_time = 0
	_frames = 0
	_gpu = 0

func _process(_dt: float) -> void:
	# dt 有封顶，用真的钟
	var now := Time.get_ticks_usec()*1e-6
	var dt := now-_last
	_last = now
	if get_tree().paused or (not get_window().has_focus() and not OS.has_environment("DREAM_STEADY")) or dt > 0.25 or preload("res://脚本/加载幕.gd").up():
		_reset()
		return
	_time += dt
	_frames += 1
	_gpu += RenderingServer.viewport_get_measured_render_time_gpu(get_window().get_viewport_rid())
	if _time < LOOK: return
	judge(_time,_time*1000.0/_frames,_gpu/_frames)
	_reset()
var _last := 0.0

## 过了 span 秒，平均一帧 frame 毫秒，其中显卡 gpu 毫秒
func judge(span: float, frame: float, gpu: float) -> void:
	var goal := 1000.0/(target if target else 120)
	_since += span
	_hold -= span
	if _before > 0:
		# 降了一档却没快起来，说明不是显卡的事，别白白变糊
		if frame > goal*1.03 and frame > _before*0.97:
			level = _was
			_hold = 20
			show_scale()
			_before = 0
			return
		_before = 0
	# 只有真的没跑到，而且是显卡拖的，才降。笔记本显卡闲下来会降频，光看耗时会误判
	if frame > goal*1.03 and gpu > goal*0.85 and _hold <= 0:
		_calm = 0
		if level < STEPS.size()-1:
			if _since < 10: _wait = minf(_wait*2,60)
			_before = frame
			_was = level
			level = mini(level+(2 if gpu > goal*1.35 else 1),STEPS.size()-1)
			show_scale()
	elif level > 0:
		var more: float = STEPS[level-1]/STEPS[level]
		_calm = _calm+span if gpu*more*more < goal*0.85 else 0.0
		if _calm >= _wait:
			_calm = 0
			_since = 0
			level -= 1
			show_scale()
	# 处理器跟不上：一帧里要补跑好几步物理，越补越慢
	if Engine.physics_ticks_per_second > 60:
		_slow = _slow+span if frame > goal*1.35 and gpu < frame*0.8 else 0.0
		if _slow >= 1.5:
			_slow = 0
			_rest = _penalty
			_penalty = minf(_penalty*2,120)
			_physics(false)
	elif _rest > 0:
		_rest -= span
		if _rest <= 0: _physics(true)
