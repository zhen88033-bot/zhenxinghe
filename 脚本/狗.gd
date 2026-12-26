extends Node3D
## 狗：你走近就扭头看你，再近一点会摇尾巴。

@export var phase := 0.0
@export var notice_distance := 11.0  ## 多近开始看你
@export var wag_distance := 6.0      ## 多近开始摇尾巴
var _t := 0.0
var _yaw := 0.0
var _pitch := 0.0

var _greeted := false
var _cooldown := 0.0

func _process(dt: float) -> void:
	_t += dt
	$身.scale.y = 1 + 0.01 * sin(_t * 2.3 + phase)
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var e := to_local(cam.global_position)
	var d := Vector2(e.x, e.z).length()
	var near := d < notice_distance
	_cooldown -= dt
	if not near: _greeted = false
	if not _greeted and d < wag_distance and _cooldown <= 0:
		_greeted = true
		_cooldown = 22.0
		Foley.animal(self, Foley.DOG)
	var yaw := atan2(-e.z, e.x) if near else 0.3 * sin(_t * 0.3)
	if absf(yaw) > 1.75: yaw = signf(yaw) * 1.3
	var pitch := clampf(atan2(e.y - 0.75, d), -0.3, 1.0) if near else 0.0
	var k := 1 - exp(-dt * 4)
	_yaw = lerpf(_yaw, yaw, k)
	_pitch = lerpf(_pitch, pitch, k)
	$头.basis = Basis(Vector3.UP, _yaw) * Basis(Vector3.BACK, _pitch)
	$尾.basis = Basis(Vector3.UP, sin(_t * 13) * 0.55 if d < wag_distance else sin(_t * 0.7) * 0.08)
