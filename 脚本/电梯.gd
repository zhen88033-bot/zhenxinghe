class_name Lift
extends Node3D
## 真会上下走的电梯。轿厢从 stops[0] 的高度走到 stops[1] 的高度，里面的人跟着走。
## 轿厢是不带速度的静态体，人由这里挪，两样东西在同一个物理帧里动，站着不会抖。

signal arrived(stop: int)

@export var stops: Array[float] = [0.0, 35.4]        ## 每个停站的轿厢地面高度
@export var floors: Array[int] = [1, 13]             ## 每个停站是几层
@export var floor_height := 2.95
@export var max_speed := 2.5
@export var acceleration := 1.1
@export var hold_seconds := 5.0                      ## 门开着等多久
@export var half := Vector2(0.86, 0.80)              ## 轿厢里面的半宽、半深

const PANEL := 0.47  # 一扇门多宽
var stop := 0      ## 停在哪一站；走着的时候是出发的那站
var want := -1     ## 要去哪一站，-1 没人按
var moving := false
var speed := 0.0
var _door := 0.0   # 0 关 1 开
var _hold := 0.0
var _serve := 0.0 # 刚到站：门至少全开这么久，别的楼层再怎么按也得先让人下去
var _shown := ""
var _player: Player
@onready var car: StaticBody3D = $轿厢

func _ready() -> void:
	restore(Vector3(stops[0], 0, -1))

## 有人按了第 i 站
func call_to(i: int) -> void:
	if moving:
		return
	if i == stop and want < 0: _hold = hold_seconds
	elif i != stop: want = i

func _physics_process(dt: float) -> void:
	if moving: _travel(dt)
	else: _doors(dt)

func _doors(dt: float) -> void:
	var open := _hold > 0.0 and (want < 0 or _serve > 0.0)
	if _door > 0.0 and not open and _doorway(): # 门口有人就不关
		open = true
		_hold = maxf(_hold, 0.6)
	var to := 1.0 if open else 0.0
	if _door != to:
		_door = move_toward(_door, to, dt / 1.2)
		_slide()
	elif open:
		_hold -= dt
		_serve -= dt
	if _door == 0.0 and want >= 0:
		moving = true
		speed = 0.0
		$轿厢/运行声.play()

func _travel(dt: float) -> void:
	var y := car.position.y
	var left := absf(stops[want] - y)
	speed = minf(minf(speed + acceleration * dt, max_speed), maxf(sqrt(2.0 * acceleration * left), 0.06))
	var to := move_toward(y, stops[want], speed * dt)
	var aboard := inside()
	car.position.y = to
	car.force_update_transform()  # 马上告诉物理引擎，人这一帧就踩在新的地面上
	if aboard: _player.global_position.y += to - y
	_display()
	if to != stops[want]: return
	moving = false
	stop = want
	want = -1
	_hold = hold_seconds
	_serve = minf(1.5, hold_seconds)
	$轿厢/运行声.stop()
	$轿厢/到站声.play()
	_display()
	arrived.emit(stop)

func _find_player() -> bool:
	if not is_instance_valid(_player): _player = get_tree().get_first_node_in_group("玩家") as Player
	return _player != null

## 人在轿厢里
func inside() -> bool:
	if not _find_player(): return false
	var p := car.to_local(_player.global_position)
	return absf(p.x) < half.x and absf(p.z) < half.y + 0.1 and p.y > -0.5 and p.y < 2.3

func _doorway() -> bool:
	if not _find_player(): return false
	var p := car.to_local(_player.global_position)
	return absf(p.x) < PANEL + 0.3 and p.z < -half.y + 0.28 and p.z > -half.y - 0.55 and p.y > -0.5 and p.y < 2.3

func _slide() -> void:
	var k := smoothstep(0.0, 1.0, _door) * (PANEL - 0.02)
	for i in floors.size() + 1:
		var d: Node3D = $轿厢/轿门 if i == 0 else get_node("层门%d" % floors[i - 1])
		var mine: bool = i == 0 or i - 1 == stop
		d.get_node("左").position.x = -k if mine else 0.0
		d.get_node("右").position.x = k if mine else 0.0
		var shut := not mine or _door < 0.75
		d.get_node("挡/形状").disabled = not shut

func _display() -> void:
	var n := clampi(roundi((car.position.y - stops[0]) / floor_height) + floors[0], floors[0], floors[-1])
	var arrow := "" if not moving else ("▲" if stops[want] > stops[stop] else "▼")
	var s := arrow + str(n)
	if s == _shown: return
	_shown = s
	for l in find_children("楼层显示*", "Label3D", true, false): l.text = s

## 存档用：轿厢高度、停站、要去哪
func snapshot() -> Vector3:
	return Vector3(car.position.y, stop, want if moving else -1)

func restore(v: Vector3) -> void:
	stop = clampi(int(v.y), 0, stops.size() - 1)
	want = clampi(int(v.z), -1, stops.size() - 1)
	moving = want >= 0 and want != stop
	if not moving: want = -1
	speed = 0.0
	car.position.y = clampf(v.x, stops[0], stops[-1]) if moving else stops[stop]
	car.force_update_transform()
	_door = 0.0
	_serve = 0.0
	_hold = 0.0 if moving or not is_inside_tree() or not inside() else hold_seconds
	if moving: $轿厢/运行声.play()
	else: $轿厢/运行声.stop()
	_slide()
	_shown = ""
	_display()
