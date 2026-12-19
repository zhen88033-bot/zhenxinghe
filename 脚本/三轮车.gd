class_name Trike
extends CharacterBody3D
## 能骑的农用三轮车：对着它按 E 上车，停稳了再按 E 下车。按键由 玩家.gd 读，骑着的时候每个物理帧调一次 drive()。
## 车头朝 +x，原点在地面上。物件/三轮车.tscn 拖到哪儿都能骑；模型由 工具/三轮车.gd 造。

@export var max_speed := 6.0  ## 平常骑多快，米/秒
@export var fast_speed := 11.0  ## 按住 Shift 加大油门
@export var back_speed := 2.2  ## 倒车
@export var cargo: Mesh  ## 车斗里装的东西，可以空着

# 轮子的位置，造模型时也用这几个数
const FRONT := 1.2
const REAR := -0.8
const TRACK := 0.5
const WHEEL := 0.29
const MAX_STEER := 0.7
const GRIP := 4.0  # 转弯时最大的侧向加速度：越快，车把能打的角度越小

var rider: Player
var speed := 0.0  ## 往前为正
var steer := 0.0  ## 往左为正，弧度
var lamp := false: set = set_lamp
var _fall := 0.0
var _light: SpotLight3D
var _bar_rest: Basis
var _probe := PhysicsShapeQueryParameters3D.new()
@onready var _frame: Node3D = $车架
@onready var _bar: MeshInstance3D = $车架/车把
@onready var _shape: CollisionShape3D = $形状
@onready var _sound: AudioStreamPlayer3D = $声音

func _ready() -> void:
	_bar_rest = _bar.basis
	$车架/货.mesh = cargo
	var b := BoxShape3D.new()
	b.size = _shape.shape.size - Vector3.ONE * 0.04
	_probe.shape = b
	_probe.collision_mask = collision_mask
	_probe.exclude = [get_rid()]
	set_lamp(false)

func prompt() -> String:
	return "骑三轮车"

func use() -> void:
	var p := get_tree().get_first_node_in_group("玩家") as Player
	if p == null or p.riding: return
	mount(p)
	var dream := get_tree().get_first_node_in_group("枕河") as Dream
	lamp = dream == null or dream.day_night.sun_height < 2.0  # 天黑了顺手开灯

func mount(p: Player, smooth := true) -> void:
	rider = p
	speed = 0.0
	p.ride(self, smooth)
	_sound.play()
	_hum(0.0)

## 读档：停到存的地方。at 是相对上一级节点的，人在城里、村子不在场景里时也能存
func park(at: Transform3D) -> void:
	transform = at
	speed = 0.0
	steer = 0.0
	_fall = 0.0
	_frame.rotation = Vector3.ZERO
	_bar.basis = _bar_rest

## 骑车的人眼睛在哪、脸朝哪
func eye() -> Vector3:
	return $车架/眼睛.global_position

func yaw() -> float:
	return global_rotation.y - PI / 2

## 下车，没有站得下人的地方就不下
func leave() -> void:
	if absf(speed) > 1.0:
		rider.notice.emit("停稳了再下车")
		return
	if _spot() == Vector3.INF: rider.notice.emit("这儿挤得下不去车")
	else: release()

## 熄火，人站到车旁边。进城、醒来时人马上要被带走，也从这儿下车
func release() -> void:
	var p := _spot()
	rider.get_off(rider.global_position if p == Vector3.INF else p)
	rider = null
	speed = 0.0
	lamp = false
	_sound.stop()

## gas、turn 在 -1 到 1 之间，turn 往右为正
func drive(gas: float, turn: float, brake: bool, fast: bool, dt: float) -> void:
	var top := fast_speed if fast else max_speed
	if brake: speed = move_toward(speed, 0, 9 * dt)
	elif gas > 0: speed = move_toward(speed, top * gas, (7.0 if speed < 0 else 2.8) * dt)
	elif gas < 0: speed = move_toward(speed, back_speed * gas, (6.0 if speed > 0 else 1.8) * dt)
	else: speed = move_toward(speed, 0, 1.3 * dt)
	var most := minf(MAX_STEER, atan(GRIP * (FRONT - REAR) / maxf(speed * speed, 0.01)))
	steer = clampf(move_toward(steer, -turn * most, (1.5 if turn else 2.2) * dt), -most, most)
	_roll(dt)
	_settle(dt)
	_bar.basis = _bar_rest * Basis(Vector3.UP, steer)
	for n: Node3D in [$车架/左后轮, $车架/右后轮, $车架/车把/前轮]: n.rotation.z = fposmod(n.rotation.z - speed * dt / WHEEL, TAU)
	_hum(gas)

# 后轮顺着车身走，前轮带着车头转
func _roll(dt: float) -> void:
	var from := global_position
	var old := global_basis
	var to := old.rotated(Vector3.UP, speed * tan(steer) / (FRONT - REAR) * dt)
	# 转过去会蹭进墙里就先不转；已经蹭着了（比如关门夹住）就随它转出来
	if to != old and _blocked(to) and not _blocked(old): to = old
	global_basis = to.orthonormalized()
	velocity = (old.x + to.x).normalized() * speed + (old.x - to.x) * REAR / dt
	velocity.y = 0
	move_and_slide()
	if get_slide_collision_count() > 0:
		var real := (global_position - from).dot(global_basis.x) / dt
		speed = clampf(real, minf(speed, 0), maxf(speed, 0))
	if rider:
		var p := rider.bounded(global_position)
		if p != global_position:
			global_position = p
			speed = 0.0

func _blocked(b: Basis) -> bool:
	_probe.transform = Transform3D(b, global_position) * _shape.transform
	return not get_world_3d().direct_space_state.intersect_shape(_probe, 1).is_empty()

# 三个轮子各自找地面，车身跟着起伏、倾斜
func _settle(dt: float) -> void:
	var f := _ground(Vector3(FRONT, 0, 0))
	var l := _ground(Vector3(REAR, 0, -TRACK))
	var r := _ground(Vector3(REAR, 0, TRACK))
	var y := lerpf((l + r) / 2, f, -REAR / (FRONT - REAR))
	var k := 1 - exp(-dt * 14)
	if global_position.y - y > 0.35:
		_fall += 11 * dt
		global_position.y = maxf(y, global_position.y - _fall * dt)
	else:
		_fall = 0.0
		global_position.y = lerpf(global_position.y, y, k)
	_frame.rotation.z = lerpf(_frame.rotation.z, atan2(f - (l + r) / 2, FRONT - REAR), k)
	_frame.rotation.x = lerpf(_frame.rotation.x, atan2(l - r, TRACK * 2), k)

func _ground(at: Vector3) -> float:
	var hit := _cast(global_transform * at + Vector3.UP * 0.5, global_transform * at + Vector3.DOWN * 30)
	return hit.position.y if hit else global_position.y

func _cast(a: Vector3, b: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1, [get_rid()]))

# 车旁边站得下人的地方，先看左边
func _spot() -> Vector3:
	for q: Vector2 in [Vector2(0.35, -1.0), Vector2(0.35, 1.0), Vector2(-0.6, -1.0), Vector2(-0.6, 1.0), Vector2(1.85, 0), Vector2(-1.9, 0)]:
		var p := _standing(global_transform * Vector3(q.x, 0, q.y))
		if p != Vector3.INF: return p
	return Vector3.INF

func _standing(p: Vector3) -> Vector3:
	var chest := global_position + Vector3.UP * 1.2
	if _cast(chest, Vector3(p.x, chest.y, p.z)): return Vector3.INF  # 隔着墙
	var hit := _cast(p + Vector3.UP * 0.9, p + Vector3.DOWN * 1.5)
	if hit.is_empty(): return Vector3.INF
	var body: CollisionShape3D = rider.get_node("身体")
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = body.shape
	q.transform = Transform3D(Basis.IDENTITY, hit.position + Vector3.UP * 0.04) * body.transform
	q.collision_mask = 1
	return hit.position + Vector3.UP * 0.03 if get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty() else Vector3.INF

func _hum(gas: float) -> void:
	var k := absf(speed) / fast_speed
	_sound.pitch_scale = lerpf(_sound.pitch_scale, 0.8 + k * 1.1 + absf(gas) * 0.12, 0.12)
	_sound.volume_db = lerpf(-13.0, -6.0, k)

func set_lamp(v: bool) -> void:
	lamp = v
	if v and _light == null:
		# 骑上才造，免得昼夜把它当成各家的灯来管
		_light = SpotLight3D.new()
		_light.light_color = Color(1, 0.88, 0.68)
		_light.light_energy = 18.0
		_light.spot_range = 45.0
		_light.spot_angle = 34.0
		_light.spot_attenuation = 0.8
		_light.shadow_enabled = true
		_frame.add_child(_light)
		_light.transform = Transform3D(Basis.looking_at(Vector3(1, -0.09, 0)), Vector3(1.24, 0.97, 0))
		_light.reparent(_bar)  # 跟着车把转
	if _light: _light.visible = v
	_bar.set_instance_shader_parameter("glow", 7.0 if v else 0.0)
	$车架/车身.set_instance_shader_parameter("glow", 3.0 if v else 0.0)
