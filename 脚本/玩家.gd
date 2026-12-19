class_name Player
extends CharacterBody3D
## 第一人称：走、跑、跳、飞，鼠标直接转视角。

signal hint(text: String)
signal notice(text: String)
signal fly_changed(flying: bool)

@export var walk_speed := 2.6
@export var run_speed := 5.4
@export var fly_speed := 9.0
@export var mouse_sense := 0.00215
@export var max_height := 420.0
@export var max_radius := 620.0
@export var center := Vector2(110, 85)  ## 活动范围的圆心，在村子中间

const STEP := 0.42
var flying := false
var target: Node3D  ## 准星对着的东西。带 prompt() 和 use() 的就能互动：门、枕头
var locked := false: set = set_locked  ## 躺下、入梦时不听使唤，镜头由 枕河.gd 管
var _yaw := 0.0
var _pitch := 0.0
var _bob := 0.0
var _cam_y := 0.0
var _drop := 0.0  # 上台阶后镜头平滑跟上
@onready var cam: Camera3D = $镜头
@onready var ray: RayCast3D = $镜头/视线
@onready var steps: AudioStreamPlayer = $脚步

func _ready() -> void:
	ray.enabled = false  # 移动后手动刷新，避免每个物理帧重复检测
	_yaw = rotation.y
	rotation.y = 0
	_pitch = cam.rotation.x
	_cam_y = cam.position.y
	_look()

func _unhandled_input(e: InputEvent) -> void:
	if locked: return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_yaw -= e.relative.x * mouse_sense
		_pitch = clampf(_pitch - e.relative.y * mouse_sense, -1.55, 1.55)
		_look()
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT and target: target.use()
		elif flying and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			fly_speed = clampf(fly_speed * (1.15 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1 / 1.15), 2, 80)
			notice.emit("飞行速度 %d 米/秒" % roundi(fly_speed))
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_F: set_flying(not flying)
			KEY_E: if target: target.use()
			KEY_SPACE: if not flying and is_on_floor(): velocity.y = 4.6

func set_flying(v: bool) -> void:
	flying = v
	if v: velocity.y = 3.2
	fly_changed.emit(v)
	notice.emit("起飞" if v else "落下")

func set_locked(v: bool) -> void:
	locked = v
	set_physics_process(not v)
	velocity = Vector3.ZERO
	if v:
		target = null
		hint.emit("")
	else:
		_drop = 0.0
		cam.position = Vector3(0, _cam_y, 0)

## 站着时眼睛的位置
func eye() -> Vector3:
	return global_position + Vector3.UP * _cam_y

func look_to(yaw: float, pitch: float) -> void:
	_yaw = yaw
	_pitch = pitch
	_look()

func _look() -> void:
	cam.rotation = Vector3(_pitch, _yaw, 0)

func _key(k: Key) -> float:
	return 1.0 if Input.is_physical_key_pressed(k) else 0.0

func _physics_process(dt: float) -> void:
	var f := clampf(_key(KEY_W) + _key(KEY_UP) - _key(KEY_S) - _key(KEY_DOWN), -1, 1)
	var s := clampf(_key(KEY_D) + _key(KEY_RIGHT) - _key(KEY_A) - _key(KEY_LEFT), -1, 1)
	step_move(f, s, _key(KEY_SPACE) - _key(KEY_C), _key(KEY_SHIFT) > 0, dt)

func step_move(f: float, s: float, up: float, run: bool, dt: float) -> void:
	var b := cam.basis
	if flying:
		var w := (-b.z * f + b.x * s + Vector3.UP * up).limit_length()
		velocity = velocity.lerp(w * fly_speed * (2.6 if run else 1.0), 1 - exp(-dt * 4.5))
		motion_mode = MOTION_MODE_FLOATING
		move_and_slide()
	else:
		motion_mode = MOTION_MODE_GROUNDED
		var h := Basis(Vector3.UP, _yaw)
		var w := (-h.z * f + h.x * s).limit_length() * (run_speed if run else walk_speed)
		var k := 1 - exp(-dt * (11.0 if is_on_floor() else 2.0))
		velocity.x = lerpf(velocity.x, w.x, k)
		velocity.z = lerpf(velocity.z, w.z, k)
		velocity.y = maxf(velocity.y - 11.0 * dt, -26)
		if not _step_up(dt): move_and_slide()
	var r := Vector2(global_position.x, global_position.z) - center
	if r.length() > max_radius:
		r = r.normalized() * max_radius + center
		global_position.x = r.x
		global_position.z = r.y
	global_position.y = minf(global_position.y, max_height)
	var sp := Vector2(velocity.x, velocity.z).length()
	var bob := 0.0
	if is_on_floor() and not flying and sp > 0.4:
		var old := _bob
		_bob += dt * sp * 2.35
		if floori(old / PI) != floori(_bob / PI):
			steps.pitch_scale = randf_range(0.85, 1.15)
			steps.play()
		bob = sin(_bob * 2) * 0.016 * minf(1, sp / 2.5)
	_drop = lerpf(_drop, 0, 1 - exp(-dt * 14))
	cam.position.y = _cam_y + bob - _drop
	_find_target()

# 迈上门槛、台阶这类不高的坎
func _step_up(dt: float) -> bool:
	if not is_on_floor() or velocity.y > 0: return false
	var m := Vector3(velocity.x, 0, velocity.z) * dt
	if m.length() < 0.0005 or not test_move(global_transform, m): return false
	var t := global_transform
	var up := KinematicCollision3D.new()
	var rise := STEP
	if test_move(t, Vector3.UP * STEP, up): rise = up.get_travel().y
	t.origin.y += rise
	var ahead := m.normalized() * maxf(m.length(), 0.06)
	if test_move(t, ahead): return false
	t.origin += ahead
	var down := KinematicCollision3D.new()
	if not test_move(t, Vector3.DOWN * (rise + 0.05), down): return false
	if down.get_normal().y < 0.7: return false
	t.origin += down.get_travel()
	var d := t.origin.y - global_position.y
	if d < 0.015 or d > STEP: return false
	_drop += d
	global_position = t.origin
	velocity.y = 0
	apply_floor_snap()
	return true

func _find_target() -> void:
	var d: Node3D = null
	ray.force_raycast_update()
	if ray.is_colliding(): d = ray.get_collider() as Node3D
	if d and not d.has_method("use"): d = null
	target = d
	hint.emit("" if d == null else d.prompt())
