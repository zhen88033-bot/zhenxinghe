extends Node
## 一扇会开合的车门（破晓是座舱盖）。挂在车底下，动的时候才占用每帧时间。
const OPEN := preload("res://资源/街声/车门开.wav")
const SHUT := preload("res://资源/街声/车门关.wav")
var leaf: Node3D
var side := -1.0
var wide := 1.05          # 开到多大，弧度
var lid := false          # 从后头往上掀
var at := 0.0             # 开了几成
var goal := 0.0
var rate := 2.6
var hold := 0.0           # 开着等多久自己关，负的是一直开着
var _room := 1.0          # 旁边有墙就少开点
var _say: AudioStreamPlayer3D
signal moved(at: float)

func setup(node: Node3D, which: float, upward := false) -> void:
	leaf = node
	side = which
	lid = upward
	if lid: wide = 1.0
	set_process(false)

## 打开，开着 wait 秒后自己关上；wait 为负就开着不管
func swing(wait := -1.0) -> void:
	if goal == 0.0:
		_room = _clearance()
		_sound(OPEN)
	goal = 1.0
	hold = wait
	set_process(true)

func shut() -> void:
	goal = 0.0
	set_process(true)

func put(v: float) -> void:
	at = v
	goal = v
	hold = -1.0
	_room = 1.0
	_pose()

func _process(dt: float) -> void:
	if at != goal:
		var old := at
		at = move_toward(at, goal, dt * rate)
		_pose()
		if at == 0.0 and old > 0.0: _sound(SHUT)
	if goal > 0.0 and hold >= 0.0:
		hold -= dt
		if hold < 0.0: goal = 0.0
	if at == goal and (goal == 0.0 or hold < 0.0): set_process(false)

func _pose() -> void:
	var a := smoothstep(0.0, 1.0, at) * wide * _room
	if lid: leaf.rotation.z = a
	else: leaf.rotation.y = side * a
	moved.emit(at)

# 门扇外头一米多有没有墙、别的车
func _clearance() -> float:
	if lid or not leaf.is_inside_tree() or not get_parent() is CollisionObject3D: return 1.0
	var hinge := leaf.global_position + Vector3.UP * 0.9
	var out := leaf.global_basis.z.normalized() * side
	var back := -leaf.global_basis.x.normalized()
	var space := leaf.get_world_3d().direct_space_state
	for a: float in [wide, wide * 0.75, wide * 0.5, wide * 0.3]:
		var tip := hinge + (back * cos(a) + out * sin(a)) * 1.2
		var q := PhysicsRayQueryParameters3D.create(hinge + out * 0.05, tip, 1 | DriveVehicle.CROWD_MASK, [get_parent().get_rid()])
		if space.intersect_ray(q).is_empty(): return a / wide
	return 0.2

func _sound(what: AudioStream) -> void:
	if not _say:
		_say = AudioStreamPlayer3D.new()
		_say.bus = "Trike" if AudioServer.get_bus_index("Trike") >= 0 else "Master"
		_say.volume_db = -6
		_say.unit_size = 5
		_say.max_distance = 45
		leaf.add_child(_say)
	_say.stream = what
	_say.play()
