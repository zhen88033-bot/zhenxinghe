class_name Dream
extends Node
## 枕河：天黑以后，枕上“星河枕”睡一觉，才看得见星河夜景；醒着时是真实的夜空。
## 入梦：躺下 → 合眼 → 在“梦里的地方”睁眼。醒来：R 键，或再枕一次枕头，人回到睡前站的地方，还是睡前的时辰。

signal notice(text: String)
signal changed(dreaming: bool)

@export var player: Player
@export var day_night: DayNight
@export var spot: Node3D  ## 梦里睁眼的地方，朝向就是它的 -Z

enum {AWAKE, BUSY, DREAMING}
const TOO_BRIGHT := -5.0  # 太阳比这还高就睡不着
var state := AWAKE
var _pillow: Pillow
var _from: Vector3  # 睡前站在哪
var _yaw := 0.0
var _pitch := 0.0
@onready var _lid: ColorRect = $眼帘/眼皮
@onready var _poem: Control = $眼帘/诗

func _ready() -> void:
	_lid.material.set_shader_parameter("open", 1.0)
	_lid.hide()
	_poem.modulate.a = 0.0

func _unhandled_key_input(e: InputEvent) -> void:
	if e.pressed and not e.echo and e.physical_keycode == KEY_R: wake()

## 枕头上显示的字
func prompt() -> String:
	if state == DREAMING: return "醒来"
	return "枕河入梦" if sleepy() else "天黑了才好枕河入梦"

func sleepy() -> bool:
	return day_night.sun_height < TOO_BRIGHT

func sleep(pillow: Pillow) -> void:
	if state == DREAMING: wake()
	if state != AWAKE: return
	if not sleepy():
		notice.emit("天还亮着，睡不着")
		return
	_pillow = pillow
	_hold()
	_from = player.global_position
	_yaw = player.cam.rotation.y
	_pitch = player.cam.rotation.x
	await _glide(pillow.eye(), pillow.yaw(), 1.15, 2.4)
	_lid.show()
	for q in [[0.30, 1.1], [0.62, 0.7], [0.0, 1.5]]: await _open(q[0], q[1])  # 眼皮打架
	day_night.enter_dream()
	player.global_position = spot.global_position
	_lie(spot.global_position + Vector3.UP * 0.4, spot.global_rotation.y, 1.2)
	await _fade_poem(1.0, 1.4)
	await _wait(1.8)
	await _fade_poem(0.0, 1.2)
	await _open(0.45, 1.6)
	await _open(1.0, 2.2)
	_lid.hide()
	await _wait(1.2)
	await _glide(player.eye(), spot.global_rotation.y, 0.45, 2.6)
	_release(DREAMING)
	changed.emit(true)
	notice.emit("梦 里")

func wake() -> void:
	if state != DREAMING: return
	_hold()
	_lid.show()
	await _open(0.0, 0.9)
	day_night.leave_dream()
	player.global_position = _from
	_lie(_pillow.eye(), _pillow.yaw(), 1.15)
	changed.emit(false)
	await _wait(0.8)
	for q in [[0.35, 0.7], [0.1, 0.4], [1.0, 1.3]]: await _open(q[0], q[1])
	_lid.hide()
	await _glide(player.eye(), _yaw, _pitch, 1.8)
	_release(AWAKE)
	notice.emit("醒了　" + day_night.clock())

func _hold() -> void:
	state = BUSY
	day_night.dream_transition = true
	if player.flying: player.set_flying(false)
	player.locked = true

func _release(next_state: int) -> void:
	state = next_state
	day_night.dream_transition = false
	player.locked = false

func _lie(at: Vector3, yaw: float, pitch: float) -> void:
	player.cam.global_position = at
	player.look_to(yaw, pitch)

func _glide(to: Vector3, yaw: float, pitch: float, sec: float) -> void:
	var p := player.cam.global_position
	var y := player.cam.rotation.y
	var x := player.cam.rotation.x
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_method(func(k: float): _lie(p.lerp(to, k), lerp_angle(y, yaw, k), lerpf(x, pitch, k)), 0.0, 1.0, sec)
	await tw.finished

func _open(v: float, sec: float) -> void:
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_lid.material, "shader_parameter/open", v, sec)
	await tw.finished

func _fade_poem(a: float, sec: float) -> void:
	var tw := create_tween()
	tw.tween_property(_poem, "modulate:a", a, sec)
	await tw.finished

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, false).timeout

func restore_sleep(pillow: Pillow, home: Vector3, look: Vector2, hour: float, running: bool) -> void:
	_pillow = pillow
	_from = home
	_yaw = look.x
	_pitch = look.y
	day_night.running = running
	day_night.hour = hour
	if pillow:
		day_night.enter_dream()
		state = DREAMING
	else:
		day_night.dream = 0.0
		state = AWAKE
	changed.emit(pillow != null)
