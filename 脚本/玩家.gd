class_name Player
extends CharacterBody3D
## 第一、第三人称：走、跑、跳、飞，鼠标直接转视角。

signal restroom(seat: Transform3D, squat: bool)
signal hint(text: String)
signal notice(text: String)
signal fly_changed(flying: bool)
signal ride_changed(riding: bool)
signal speed_changed(speed: float)  ## 滚轮调了飞行速度

@export var walk_speed := 2.6
@export var run_speed := 5.4
@export var fly_speed := 9.0
@export var max_fly_speed := 1500.0  ## 滚轮能调到多快。飞去城里有 54 公里，要快才行
@export var mouse_sense := 0.00215
@export var max_height := 420.0
@export var max_radius := 620.0
@export var center := Vector2(110, 85)  ## 活动范围的圆心，在村子中间

const STEP := 0.42
const BOOM_SLACK := 0.04  # 镜头收近时最多容许落后多少米
var preferences := {}  # 与设置面板共享，单独加载角色时沿用原值
## 这几样由 设置.gd 调
var invert_y := false
var bob_scale := 1.0
var jump_speed := 4.6
var boost := 2.6
var base_fov := 72.0

var life := preload("res://脚本/生存.gd").new()
var third_person := false
var can_fly := true  ## 人生模式里不能飞
var can_drive := true  ## 人生模式里不满 18 岁不能开车
var _avatar := preload("res://脚本/旅人.gd").new()
const Baby := preload("res://脚本/小宝宝.gd")
var baby: Baby
var pushing := false         # 小的时候两手举着推婴儿车
var crawling := false
var lying := false   ## 还不会爬，只能躺着转头
var held := false    ## 被大人抱着，位置由 抱娃.gd 管；坐公交时也是，由 公交.gd 管
var glide := Vector3.ZERO  ## 换个人抱、抱上车时眼睛从原处慢慢挪过去，还差多少
var sunk := 0.0      ## 坐着时眼睛低，脚底落到地板下面多少米；存档时加回来
var can_open := true ## 够得着门把手
var lie_yaw := 0.0   ## 躺着时脚朝哪边
var step_height := STEP
var full := ""       ## 手里攥着东西时准星下的提示；攥着就腾不出手来碰别的
var aid := Callable() ## 小娃娃够小东西时帮着找，见 小手.gd
var spare: Node3D = null ## 眼前没别的可按时，按 E 归它：手里抱着的东西放下来，见 随身.gd
var tilt := 0.0      ## 翻身时视线跟着歪
var roll := 0.0      ## 躺着翻到哪儿：0 仰着，正负 PI 趴着
var lift := 0.0      ## 趴着时头抬起几成
var steady := false  ## 扶着站、学走路时脚下由 第一次.gd 管
var posture := ""    ## 扶、走、跌；空的就是爬
var sway := 0.0      ## 学走路时身子歪多少
var pace := 0.0      ## 学走路迈到哪儿了

func set_baby(height: float, crawl: bool) -> void:
	crawling = crawl
	if height <= 0:
		if baby:
			baby.hide()
			baby.queue_free()
			baby = null
		return
	if not baby:
		baby = Baby.new()
		add_child(baby)
		baby.hide()
	baby.scale = Vector3.ONE * height/.75
	_avatar.hide()

## 身子多高，碰撞体就多高；小娃娃迈不上高坎
func set_body(height: float) -> void:
	var node: CollisionShape3D = $身体
	var shape: CapsuleShape3D = node.shape
	if is_equal_approx(shape.height, height): return
	shape = shape.duplicate()
	shape.radius = height * .47 if height < .4 else clampf(height * .2, .16, .25)   # 刚会走的身子也细
	shape.height = height
	node.shape = shape
	node.position.y = height * .5
	step_height = minf(STEP, height * .5)

## 在大人怀里：眼睛放到这儿，大人转身时视线跟着转
func carried(at: Vector3, turn: float, dt: float) -> void:
	velocity = Vector3.ZERO
	_drop = 0.0
	_slip = Vector3.ZERO
	_yaw += turn
	body_yaw += turn
	_turn_body(dt, steering())
	glide *= exp(-dt * 4.0)
	global_position = at + glide - Vector3.UP * _cam_y
	_look(dt)
	target = aid.call() if full == "" and aid.is_valid() else null
	hint.emit(full if full else (target.prompt() if target else ""))

var _camera_probe := PhysicsShapeQueryParameters3D.new()
var _boom := 0.0
var flying := false
var riding: DriveVehicle  ## 正在驾驶的车辆
var target: Node3D  ## 准星对着的东西。带 prompt() 和 use() 的就能互动：门、枕头
var locked := false: set = set_locked  ## 躺下、入梦时不听使唤，镜头由 枕河.gd 管
var _yaw := 0.0
var _pitch := 0.0
var body_yaw := 0.0   ## 第三人称时身子朝哪边：环顾时不跟着视角转，见 _turn_body()
var _acting := 0.0    # 刚对着东西按过键，身子还要朝它转多久
var _centering := false  # 按了中键，镜头这就回到身后
var _bob := 0.0
var _cam_y := 0.0
var shop_seated := false
var grip := 1.0   ## 脚底多抓地，冰面上小。见 商场活动.gd
var stride := 1.0   ## 走多快的倍数
var _drop := 0.0  # 上台阶后镜头平滑跟上
var _slip := Vector3.ZERO  # 上下车时镜头平滑挪过去
var _swing := Vector2.ZERO  # 上车后还要转多少才朝着车头：左右、俯仰
var _free_look_left := 0.0
var _reach: Vector3  # 站着时够得着多远
var _step_hit := KinematicCollision3D.new()
@onready var cam: Camera3D = $镜头
@onready var ray: RayCast3D = $镜头/视线
@onready var steps: AudioStreamPlayer = $脚步

func _ready() -> void:
	collision_mask |= DriveVehicle.CROWD_MASK
	_avatar.name = "旅人"
	_avatar.hide()
	add_child(_avatar)
	life.restored.connect(func(): set_outerwear(life.data.outerwear,life.data.inner))
	var sphere := SphereShape3D.new()
	sphere.radius = 0.16
	_camera_probe.shape = sphere
	_camera_probe.collision_mask = 1
	ray.enabled = false  # 移动后手动刷新，避免每个物理帧重复检测
	_yaw = rotation.y
	rotation.y = 0
	_pitch = cam.rotation.x
	_cam_y = cam.position.y
	_reach = ray.target_position
	_look()

func undress_more() -> bool:
	return not life.data.outerwear and not life.data.inner and _avatar.can_undress()

func set_outerwear(on: bool, inner := false) -> void:
	life.data.inner = inner and not on
	life.data.outerwear = on
	if _avatar.outerwear == on and _avatar.inner == life.data.inner: return
	_avatar.inner = life.data.inner
	_avatar.outerwear = on
	_avatar.refresh_outfit()

func _unhandled_input(e: InputEvent) -> void:
	if locked or (e is InputEventMouse and e.device == InputEvent.DEVICE_ID_EMULATION): return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_mouse_look(e.relative)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT and preferences.get("mouse_use", true) and target: target.use()
		elif e.button_index == MOUSE_BUTTON_MIDDLE and (riding or third_person):
			if riding: _center_view()
			else: _centering = true
		elif flying and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var up: bool = (e.button_index == MOUSE_BUTTON_WHEEL_UP) != preferences.get("wheel_reverse", false)
			var step := 1.4 if fly_speed > (70.0 if up else 100.0) else 1.15  # 慢的时候细调，快的时候大步调
			fly_speed = clampf(fly_speed * (step if up else 1 / step), 2, max_fly_speed)
			speed_changed.emit(fly_speed)
			notice.emit("飞行速度 %d 米/秒" % roundi(fly_speed))
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_V:
				if riding is SkyFalcon: notice.emit("天隼只有机外视角")
				else:
					third_person = not third_person
					_free_look_left = preferences.get("delay", 1.2)
					target = null
					notice.emit("第三人称" if third_person else "第一人称")
			KEY_F:
				if not can_fly and not flying: notice.emit("人不会飞")
				elif riding == null: set_flying(not flying)
			KEY_E:
				if target: target.use()
				elif riding: riding.leave()
			KEY_L: if riding: riding.lamp = not riding.lamp
			KEY_SPACE: if not flying and riding == null and is_on_floor(): velocity.y = jump_speed

func look_delta(delta: Vector2) -> Vector2:
	var x := -1.0 if preferences.get("invert_x", false) else 1.0
	var y := float(preferences.get("pitch_gain", 100)) / 100.0
	return delta * mouse_sense * Vector2(x, -y if invert_y else y)

func _mouse_look(delta: Vector2) -> void:
	if delta.is_zero_approx(): return
	if _outside():
		_free_look_left = preferences.get("delay", 1.2)
		_centering = false
		_swing = Vector2.ZERO
	var turn := look_delta(delta)
	_yaw -= turn.x
	_pitch = clampf(_pitch - turn.y, -1.55, 1.55)
	_look()

func set_flying(v: bool) -> void:
	flying = v
	if v:
		velocity.y = 3.2
		fly_speed = minf(fly_speed, 80)  # 上回飞得再快，起飞也从慢的开始
	fly_changed.emit(v)
	notice.emit("起飞" if v else "落下")

func set_locked(v: bool) -> void:
	locked = v
	set_physics_process(not v)
	velocity = Vector3.ZERO
	if v:
		_avatar.hide()
		if baby: baby.hide()
		_boom = 0.0
		if riding: riding.release()
		target = null
		hint.emit("")
	else:
		_walk = {}
		_drop = 0.0
		_slip = Vector3.ZERO
		cam.position = Vector3(0, _cam_y, 0)

## 上车；之后由车带着走，视线照样能转。读档时 smooth 为 false，直接坐好
func ride(t: DriveVehicle, smooth := true) -> void:
	if flying: set_flying(false)
	riding = t
	_free_look_left = preferences.get("delay", 1.2)
	target = null
	velocity = Vector3.ZERO
	_drop = 0.0
	if _walk and _walk.car == null: _walk = {}
	_slip = eye() + _slip - t.eye()
	_center_view()
	if not smooth:
		_walk = {}
		_slip = Vector3.ZERO
		_swing = Vector2.ZERO
		global_position = t.eye() - Vector3.UP * _cam_y
		cam.position = Vector3(0, _cam_y, 0)
	ray.add_exception(t)
	ray.target_position = _reach * 1.7  # 车身长，坐在座上也要够得着车后头的大门
	ride_changed.emit(true)

var _walk := {}   # 正在上下车：眼睛走的路。上车时是车里的坐标，下车时是离落脚处差多少

## 沿 pts 上车（car 是那辆车）或下车（car 为空）；wait 是等门打开的时间
func climb(pts: Array[Vector3], car: DriveVehicle, wait: float, span: float) -> void:
	_walk = {pts = pts, car = car, wait = wait, span = span, t = 0.0}
	if car == null: _slip = pts[0]

func climbing() -> bool: return not _walk.is_empty()

func _step_climb(dt: float, hurry: bool) -> void:
	var w := _walk
	var here := global_position
	var jumped: bool = w.car == null and w.has("at") and here.distance_to(w.at) > 0.6
	w.at = here
	if jumped: _slip = Vector3.ZERO
	if _slip == Vector3.ZERO:   # 别处把人直接摆到了新地方，不用再走
		_walk = {}
		return
	w.t += dt * (2.5 if hurry else 1.0)
	var k := clampf((w.t - w.wait) / w.span, 0, 1)
	k = k * k * (3 - 2 * k)
	var far := 0.0
	for i in w.pts.size() - 1: far += w.pts[i].distance_to(w.pts[i + 1])
	var left: float = far * k
	var at: Vector3 = w.pts[-1]
	for i in w.pts.size() - 1:
		var l: float = w.pts[i].distance_to(w.pts[i + 1])
		if left <= l and l > 0.0:
			at = w.pts[i].lerp(w.pts[i + 1], left / l)
			break
		left -= l
	# 拐点抹圆：往目标追，不直接跳过去
	var goal: Vector3 = w.car.global_transform * at - w.car.eye() if w.car else at
	_slip = goal if w.t < w.wait else _slip.lerp(goal, 1 - exp(-dt * 18))
	if w.t >= w.wait + w.span + 0.15: _walk = {}

## 在车里挪了座，镜头从原处慢慢挪过去
func shift_eye(by: Vector3) -> void: _slip += by

func _view_offset() -> Vector2:
	var pitch := -0.10 if riding.wheels.size() == 4 else -0.2
	return Vector2(angle_difference(_yaw, riding.yaw()), pitch - _pitch)

func _center_view() -> void:
	_swing = _view_offset()

func get_off(to: Vector3) -> void:
	_walk = {}
	_slip = global_position + _slip - to
	global_position = to
	cam.position = Vector3(0, _cam_y, 0) + _slip
	if riding is DawnJet: cam.fov = base_fov
	riding = null
	ray.clear_exceptions()
	ray.target_position = _reach
	ride_changed.emit(false)

func _ride_move(f: float, s: float, brake: bool, dt: float, jet := false) -> void:
	var y := riding.yaw()
	if riding is SkyFalcon: riding.touch_down = _key(KEY_C) > 0
	riding.drive(f, s, brake, dt, jet)
	if riding is DawnJet:
		var extra := float(preferences.get("jet_fov", 9)) if riding.boosting else 0.0
		cam.fov = lerpf(cam.fov, base_fov + extra, 1 - exp(-dt * 5))
	var k := 1 - exp(-dt * 7)
	_yaw += angle_difference(y, riding.yaw()) + _swing.x * k
	_pitch += _swing.y * k
	_swing -= _swing * k
	# 停车时可一直环顾。自动回正不写入中键的剩余转角，切回第一人称就停止。
	if _outside():
		_free_look_left = maxf(0.0, _free_look_left - dt)
		if preferences.get("recenter", true) and _free_look_left == 0.0 and absf(riding.speed) > 0.3 and _swing.length_squared() < 0.000001:
			_swing = Vector2.ZERO
			var correction := _view_offset() * (1.0 - exp(-dt * 4.5 * preferences.get("center_rate", 100) / 100.0))
			_yaw += correction.x
			_pitch += correction.y
	if _walk: _step_climb(dt, absf(riding.speed) > 1.0)
	else: _slip -= _slip * k
	global_position = riding.eye() - Vector3.UP * _cam_y
	_look(dt)
	_find_target()

## 站着时眼睛的位置
func eye() -> Vector3:
	return global_position + Vector3.UP * _cam_y

func look_to(yaw: float, pitch: float) -> void:
	_yaw = yaw
	body_yaw = yaw
	_acting = 0.0
	_pitch = pitch
	_look()

## 身子朝哪边，手里拿的、推的东西都照这个摆。第一人称、镜头贴在脑后时就是视线的方向
func facing() -> float:
	return body_yaw if third_person and (_boom > 0.65 or locked) else _yaw

# 骑车开车、第一人称、躺着时没有单独的身子朝向
func _one_yaw() -> bool: return not third_person or riding != null or lying

## 第三人称：站着环顾时身子不动，迈步或动手时才朝视线转过去；停手一会儿镜头自己回到身后
func _turn_body(dt: float, moving: bool) -> void:
	if _one_yaw():
		body_yaw = _yaw
		_acting = 0.0
		_centering = false
		return
	var press: bool = _key(KEY_E) > 0 or preferences.get("mouse_use", true) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if press and (target or full): _acting = 0.4
	else: _acting = maxf(0.0, _acting - dt)
	if moving or _acting > 0.0:
		body_yaw = lerp_angle(body_yaw, _yaw, 1.0 - exp(-dt * 12))
		_centering = false
		return
	# 正瞄着能按的东西时不回正，免得还没按就转走了；手里的活儿不算
	if target and target != spare: _free_look_left = preferences.get("delay", 1.2)
	else: _free_look_left = maxf(0.0, _free_look_left - dt)
	if _centering or preferences.get("recenter", true) and _free_look_left == 0.0:
		var off := angle_difference(_yaw, body_yaw)
		_yaw += off * (1.0 - exp(-dt * 4.5 * preferences.get("center_rate", 100) / 100.0))
		if absf(off) < 0.005: _centering = false

func _look(dt := 0.0) -> void:
	if _one_yaw(): body_yaw = _yaw
	cam.rotation = Vector3(_pitch, _yaw, tilt)
	# 鼠标输入可能落在两个物理帧之间，转向时同步更新镜位。
	# 只有物理帧推进镜头回弹，避免鼠标事件频率影响跟随速度。
	if not locked and (_outside() or dt > 0.0):
		_follow(dt)

var secondary_keys := {}
var touch_keys := {}
var phone_game_active := false

func _key(k: Key) -> float:
	if phone_game_active and k not in [KEY_W,KEY_A,KEY_S,KEY_D]: return 0.0
	if Input.is_physical_key_pressed(k): return 1.0
	if not secondary_keys.is_empty():
		var alternate = secondary_keys.find_key(k)
		if alternate != null and Input.is_physical_key_pressed(alternate): return 1.0
	return touch_keys.get(k, 0.0)

## 准星正前方一臂远的地方，手里的活儿放这儿，看着哪儿都按得到
func ahead() -> Vector3: return ray.global_position-ray.global_basis.z*0.6

## 正按着走路的键：坐着的人这就要起身，前头有桌子挡着也算
func steering() -> bool:
	for k in [KEY_W,KEY_S,KEY_A,KEY_D,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]: if _key(k)>0.2: return true
	return false

func running_input() -> bool:
	return (_key(KEY_SHIFT) > 0) != preferences.get("auto_run", false)

func _physics_process(dt: float) -> void:
	var f := clampf(_key(KEY_W) + _key(KEY_UP) - _key(KEY_S) - _key(KEY_DOWN), -1, 1)
	var s := clampf(_key(KEY_D) + _key(KEY_RIGHT) - _key(KEY_A) - _key(KEY_LEFT), -1, 1)
	if steady:
		f = 0
		s = 0
	if held: return
	if lying:
		f = 0
		s = 0
	if riding: _ride_move(f, s, _key(KEY_SPACE) > 0, dt, _key(KEY_SHIFT) > 0)
	else: step_move(f, s, _key(KEY_SPACE) - _key(KEY_C), _key(KEY_SHIFT) > 0 if flying else running_input(), dt)

func step_move(f: float, s: float, up: float, run: bool, dt: float) -> void:
	var b := cam.basis
	var landing := false
	if flying:
		var w := (-b.z * f + b.x * s + Vector3.UP * up).limit_length()
		velocity = velocity.lerp(w * fly_speed * (boost if run else 1.0), 1 - exp(-dt * 4.5 * preferences.get("fly_response", 100) / 100.0))
		motion_mode = MOTION_MODE_FLOATING
		move_and_slide()
	else:
		motion_mode = MOTION_MODE_GROUNDED
		var h := Basis(Vector3.UP, _yaw)
		var w := (-h.z * f + h.x * s).limit_length() * (run_speed if run and life.can_run() else walk_speed) * stride
		var k := 1 - exp(-dt * (11.0 * grip if is_on_floor() else 2.0))
		velocity.x = lerpf(velocity.x, w.x, k)
		velocity.z = lerpf(velocity.z, w.z, k)
		velocity.y = maxf(velocity.y - 11.0 * dt, -26)
		# 离原点一万多米时坐标只精确到一毫米上下，间隙还是一毫米就会粘在楼梯的坡面上，跟着放宽一点
		safe_margin = clampf(maxf(absf(global_position.x),absf(global_position.z))*4e-7,0.001,0.008)
		var fall_speed := -velocity.y
		if not _step_up(dt): move_and_slide()
		landing = is_on_floor() and fall_speed > 3.2
		if landing:
			Foley.play(self, Foley.LAND, clampf(fall_speed - 16.0, -13.0, -6.0))
	global_position = bounded(global_position)
	var sp := Vector2(velocity.x, velocity.z).length()
	var bob := 0.0
	if is_on_floor() and not flying and sp > 0.4:
		var old := _bob
		_bob += dt * sp * lerpf(3.85,2.35,smoothstep(walk_speed,run_speed,sp))
		if not landing and floori(old / PI) != floori(_bob / PI):
			steps.pitch_scale = randf_range(0.85, 1.15)
			steps.play()
		bob = sin(_bob * 2) * 0.016 * minf(1, sp / 2.5)
	_drop = lerpf(_drop, 0, 1 - exp(-dt * 14))
	if _walk: _step_climb(dt, sp > 0.8)
	else: _slip *= exp(-dt * 7)
	_turn_body(dt, f != 0 or s != 0 or steady and steering())
	cam.rotation = Vector3(_pitch, _yaw, tilt)
	_follow(dt, bob)
	_find_target()

## 走不出去的边界
func bounded(p: Vector3) -> Vector3:
	var r := Vector2(p.x, p.z) - center
	if r.length() > max_radius:
		r = r.normalized() * max_radius + center
		p.x = r.x
		p.z = r.y
	p.y = minf(p.y, max_height)
	return p

# 迈上门槛、台阶这类不高的坎
func _step_up(dt: float) -> bool:
	if not is_on_floor() or velocity.y > 0: return false
	var m := Vector3(velocity.x, 0, velocity.z) * dt
	var distance := m.length()
	if distance < 0.0005 or not test_move(global_transform, m): return false
	var t := global_transform
	var rise := step_height
	if test_move(t, Vector3.UP * step_height, _step_hit): rise = _step_hit.get_travel().y
	t.origin.y += rise
	var ahead := m if distance >= 0.06 else m * (0.06 / distance)
	if test_move(t, ahead): return false
	t.origin += ahead
	if not test_move(t, Vector3.DOWN * (rise + 0.05), _step_hit): return false
	if _step_hit.get_normal().y < 0.7: return false
	t.origin += _step_hit.get_travel()
	var d := t.origin.y - global_position.y
	if d < 0.015 or d > step_height: return false
	_drop += d
	global_position = t.origin
	velocity.y = 0
	apply_floor_snap()
	return true

# 从眼睛向肩侧、再向后扫球。遇墙立即收近，离墙缓慢拉远。
func _clear_distance(origin: Vector3, offset: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	_camera_probe.transform = Transform3D(Basis.IDENTITY, origin)
	_camera_probe.motion = Vector3.ZERO
	if not space.intersect_shape(_camera_probe, 1).is_empty(): return 0.0
	_camera_probe.motion = offset
	var hit := space.cast_motion(_camera_probe)
	var clear := hit[0]
	# 引擎只二分 8 次，3 米多的臂长一格就有 1.3 厘米，婴儿爬得慢，镜头会一格一格地跳。
	# 在碰上的地方前后再细扫一遍。要退一格再起扫：起点就贴着墙的话引擎会当没碰到。
	if clear < 1.0:
		var from := maxf(0.0, clear - (hit[1] - clear))
		_camera_probe.transform.origin = origin + offset * from
		_camera_probe.motion = offset * (hit[1] - from)
		clear = from + (hit[1] - from) * space.cast_motion(_camera_probe)[0]
	return offset.length() * clear

# 镜头在人或车外面。天隼始终从机外看。
func _outside() -> bool:
	return third_person or riding is SkyFalcon

var _treat: MeshInstance3D
var _flavour := ""

func _carry_treat() -> void:
	var cup := preload("res://脚本/茶点.gd").drink(_flavour)
	_treat.position = Vector3(.205,1.19 if cup else 1.22,-.51)
	_avatar.reach(1,_treat.position+Vector3(.062,.09,.05) if cup else _treat.position+Vector3(.02,-.04,.05))

## 躺卧时镜头与互动射线都从枕头出发，仍由玩家控制视角。
var pillow_view: Node3D

func _follow(dt: float, bob := 0.0) -> void:
	# 每次从角色重建支点，避免在上一次的镜位上累加偏移。
	ray.position = Vector3.ZERO
	var carry: bool = life.data.enabled and life.data.job != "" and not riding and not flying
	var weak := not life.can_run() and not riding and not flying
	var flavour: String = "" if carry or riding or baby or flying or locked or life.held else life.data.in_hand
	if flavour != _flavour:
		if _treat:
			_treat.hide()
			_treat.queue_free()
			_treat=null
		_flavour=flavour
		if flavour:
			_treat=preload("res://脚本/茶点.gd").model(flavour)
			_avatar.add_child(_treat)
	if not _outside():
		var breath := sin(Time.get_ticks_msec()*.006)*.014 if weak and preferences.get("breathing", true) else 0.0
		cam.position = Vector3(0, _cam_y - (0.36 if shop_seated else 0.0) + bob * bob_scale - _drop + breath, 0) + _slip
		if is_instance_valid(pillow_view): cam.global_position = pillow_view.global_position
		if baby:
			baby.visible = lying and not baby.holding.is_empty()
			if baby.visible: _lay()
			baby.only_arm(baby.visible)
		_avatar.visible = not baby and (carry or weak or _treat!=null)
		if _avatar.visible:
			_avatar.pose(_yaw,0,0,false,false,carry,weak,true)
			_avatar.transform = cam.transform.translated_local(Vector3(0,-1.47,0))
			if _treat: _carry_treat()
		_boom = 0.0
		return
	_camera_probe.exclude = [get_rid(), riding.get_rid()] if riding else [get_rid()]
	var b := cam.global_basis
	var side: float = [0.52, -0.52, 0.0][preferences.get("shoulder", 0)]
	var offset := b.y * (0.88 + riding.chase * 0.25) if riding else b.x * side
	var start := eye() + _slip - Vector3.UP * (_drop + (0.36 if shop_seated else 0.0))
	var pivot := start
	# 支点离墙留 2 厘米，正好贴着墙会被当成卡在墙里，臂长一下归零
	if not offset.is_zero_approx(): pivot += offset.normalized() * maxf(0.0, _clear_distance(start, offset) - 0.02)
	var length: float = preferences.get("follow", 3.25)
	if riding is SkyFalcon: length = preferences.get("sky_distance", 15)
	elif riding is DawnJet: length = preferences.get("dawn_distance", 8)
	elif riding: length = preferences.get("car_distance", 6) + riding.chase
	var limit := _clear_distance(pivot, b.z * length)
	if limit < _boom:
		# 仰视时地面几毫米的起伏会放大成镜头前后弹，差一点点就缓着收；探测球半径比 BOOM_SLACK 大得多，不会穿墙。
		_boom = minf(limit + BOOM_SLACK, lerpf(_boom, limit, 1.0 - exp(-dt * 10)))
	else:
		_boom = minf(limit, lerpf(_boom, length, 1.0 - exp(-dt * 10 * preferences.get("pullback", 100) / 100.0)))
	cam.global_position = pivot + b.z * _boom
	# 从准星线上与眼睛齐平的位置查找目标，镜头后退不改变交互距离。
	ray.position.z = -_boom
	_avatar.visible = not riding and _boom > 0.65 and _slip.length() < (0.35 if _walk.is_empty() else 0.9)
	if riding and _boom > 0.65:
		_sit_in()
		if _avatar.visible: return
	if baby:
		baby.visible = _avatar.visible
		_avatar.hide()
		if baby.visible:
			baby.only_arm(false)
			baby.rotation = Vector3(0,body_yaw,0)
			baby.position = Vector3.ZERO
			baby.pose(Time.get_ticks_msec()*.001)
			if held:
				baby.sit(.61)
				baby.position.y = _cam_y - .41*baby.scale.x   # 脸对着眼睛的位置
				return
			if lying:   # 仰面躺着，头在这儿，脚朝 lie_yaw
				_lay()
				baby.face.rotation.x += lift
				return
			var weight := clampf(Vector2(velocity.x,velocity.z).length()/walk_speed,0,1)
			if posture == "跌": baby.sit(1)
			elif posture:   # 扶着或者张着胳膊找平衡
				baby.walk(pace,1.0)
				baby.rotation.z = -sway*.6
				for i in 2:
					baby.arms[i].rotation = Vector3(1.35 if posture == "扶" else .5,0,(i*2-1)*(.15 if posture == "扶" else 1.1))
			elif crawling: baby.crawl(_bob*3,weight)
			else: baby.walk(_bob*2,weight)
			if pushing: for i in 2: baby.arms[i].rotation = Vector3(1.95,0,(i*2-1)*.08)
		return
	if _avatar.visible:
		if shop_seated:
			_avatar.position = Vector3.DOWN*0.36
			_avatar.sit(body_yaw)
			if _treat: _carry_treat()
			return
		_avatar.position = Vector3(_slip.x,0,_slip.z) if _walk else Vector3.ZERO   # 刚从车门里迈出来
		var motion := Basis(Vector3.UP,-body_yaw)*Vector3(velocity.x,0,velocity.z)
		_avatar.pose(body_yaw, _pitch, _bob, flying or not is_on_floor(), flying, carry, weak, false, motion)
		if _treat: _carry_treat()

# 第三人称看得见自己：上车时走到门边钻进去，坐好后手扶着方向盘
func _sit_in() -> void:
	if riding.has_method("saddle") and not baby:
		_straddle(riding.saddle())
		return
	var spot: Array = riding.perch() if riding.has_method("perch") else []
	if spot.is_empty() or baby: return
	_avatar.visible = true
	var size: float = _avatar.scale.y
	var frame: Node3D = riding._frame
	if _walk:
		var from := eye() + _slip
		var local := frame.global_transform.affine_inverse() * from
		var inside := clampf(1.0 - (absf(local.z) - absf(spot[0].z)) / 0.55, 0, 1)
		if inside < 0.5:
			_bob += 0.09
			var face := riding.global_position - from
			_avatar.pose(atan2(-face.x, -face.z), 0, _bob * 2, false, false, false, false, false, Vector3(0, 0, -1.2))
			_avatar.global_position = from - Vector3.UP * _cam_y
			return
		_avatar.at_wheel(spot[0].y - spot[1])
		_avatar.global_transform = frame.global_transform * Transform3D(Basis(Vector3.UP, -PI / 2) * Basis.from_scale(Vector3.ONE * size), Vector3(spot[0].x - 0.06, spot[0].y - 0.79 * size, local.z))
		return
	_avatar.at_wheel(spot[0].y - spot[1])
	_avatar.global_transform = frame.global_transform * Transform3D(Basis(Vector3.UP, -PI / 2) * Basis.from_scale(Vector3.ONE * size), spot[0] + Vector3(-0.06, -0.79 * size, 0))
	if "cabin" in riding and riding.cabin and riding.cabin.aside: return
	var hub: Node3D = spot[2]
	var into := _avatar.global_transform.affine_inverse() * hub.global_transform
	for i in 2:
		var a := (i * 2 - 1) * 1.25 + riding.steer * 2.0
		_avatar.reach(i, into * (Vector3(-0.02, cos(a), sin(a)) * 0.165 + Vector3(0, -0.01, 0)))

# 骑在敞着的车上：坐在车座上，脚踩踏板，手握车把
func _straddle(spot: Array) -> void:
	_avatar.visible = true
	var size: float = _avatar.scale.y
	var place := Transform3D(Basis(Vector3.UP, -PI / 2) * Basis.from_scale(Vector3.ONE * size), spot[0] - Vector3.UP * 0.76 * size)
	var into := place.affine_inverse()
	_avatar.astride(spot[1].map(func(q: Vector3) -> Vector3: return into * q), spot[2].map(func(q: Vector3) -> Vector3: return into * q))
	_avatar.global_transform = riding._frame.global_transform * place

func _lay() -> void:
	var size: float = baby.scale.x
	baby.pose(Time.get_ticks_msec()*.001)
	baby.basis = Basis(Vector3.UP,lie_yaw)*Basis(Vector3.FORWARD,roll)*Basis(Vector3.RIGHT,PI/2)*Basis.from_scale(Vector3.ONE*size)
	baby.position = Vector3(0,.1,-.63).rotated(Vector3.UP,lie_yaw)*size
	if not baby.holding.is_empty(): baby.hold()

func _find_target() -> void:
	if riding is SkyFalcon:
		target = null
		hint.emit("离机" if riding.height < .16 and riding.speed < .2 else "")
		return
	if full:
		target = null
		hint.emit(full)
		return
	if riding and not third_person and riding.get("cabin"):   # 坐在车里先看手边的东西
		var near: Node3D = riding.cabin.pick(cam.global_position, -cam.global_basis.z)
		if near:
			target = near
			hint.emit(near.prompt())
			return
	var d: Node3D = null
	ray.force_raycast_update()
	if ray.is_colliding(): d = ray.get_collider() as Node3D
	if d and (not d.has_method("use") or riding and not d is Door): d = null  # 坐在车上只管开关门
	if d and third_person:
		# 肩侧能看见的门也要从角色位置够得着，避免隔墙操作。
		var hit := ray.get_collision_point()
		var from := eye() + _slip
		var query := PhysicsRayQueryParameters3D.create(from, hit - cam.global_basis.z * 0.01, ray.collision_mask, _camera_probe.exclude)
		if from.distance_to(hit) > ray.target_position.length() or get_world_3d().direct_space_state.intersect_ray(query).get("collider") != d:
			d = null
	if d is Door and not can_open or d and d.has_method("can_use") and not d.can_use(): d = null
	if baby and aid.is_valid():
		var near: Node3D = aid.call() if d == null or lying else null
		# 躺着时伸到手边的手指比远处的台子要紧
		if d == null or near and not near is RigidBody3D: d = near
	if is_instance_valid(spare) and not riding and (d == null or spare.has_method("over") and spare.over(d)): d = spare
	target = d
	if d == null and riding and absf(riding.speed) < 0.3: hint.emit("下车")
	else: hint.emit("" if d == null else d.prompt())
