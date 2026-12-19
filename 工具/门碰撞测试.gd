extends SceneTree
## Godot --headless --fixed-fps 60 --script res://工具/门碰撞测试.gd

var failed := false

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)

func _ticks(count: int) -> void:
	for i in count: await physics_frame

func _run() -> void:
	var yard := preload("res://场景/东院.tscn").instantiate()
	var gate := yard.get_node("大门") as Node3D
	yard.remove_child(gate)
	yard.free()
	gate.rotation.y = 0.7
	root.add_child(gate)
	var left := gate.get_node("大门") as Door
	var right := left.other_leaf
	left.get_node("声音").free()
	right.get_node("声音").free()
	var player := preload("res://场景/玩家.tscn").instantiate() as Player
	root.add_child(player)
	player.set_physics_process(false)
	player.steps.stream = null
	var center := left.to_global(Vector3(0.65, 0, 0))
	var side := left.to_global(Vector3(-1, 0, 0))
	var normal := left.global_basis.z
	# 左扇内侧停着三轮车，从右扇测试完整通行。
	player.global_position = right.to_global(Vector3(-0.65, 0, 1))
	await _ticks(3)
	var hit := KinematicCollision3D.new()
	_check(player.test_move(player.global_transform, -normal * 2, hit) and hit.get_collider() == right, "关闭的门没有挡住玩家")
	right.toggle()
	await _ticks(2)
	_check(left.collision_layer == 2 and right.collision_layer == 2, "转动时应仅保留互动层")
	await _ticks(45)
	_check(not left.is_physics_processing() and not right.is_physics_processing(), "开门后未休眠")
	if player.test_move(player.global_transform, -normal * 2, hit):
		_check(false, "开门后撞到 %s" % hit.get_collider().get_path())
	player.global_position = center
	left.toggle()
	await _ticks(55)
	_check(left.collision_layer == 2 and right.collision_layer == 3, "只应延迟被挡住的门扇")
	player.global_position = side
	await _ticks(9)
	_check(left.collision_layer == 3 and not left.is_physics_processing(), "沿门侧离开后未恢复")
	player.global_position = center + Vector3.UP * 4
	left.toggle()
	await _ticks(15)
	right.toggle()
	await _ticks(22)
	_check(left.collision_layer == 3 and right.collision_layer == 3, "门上方的玩家影响了中途反向关门")
	# 连续迈过两级门槛，验证复用碰撞结果时不会沿用上一次的落点。
	for i in 3:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		body.add_child(shape)
		body.position = Vector3(0, -0.5 + i * 0.15, -i)
		root.add_child(body)
	player.global_position = Vector3.ZERO
	player.look_to(0, 0)
	for i in 52:
		await physics_frame
		player.step_move(1, 0, 0, false, 1.0 / 60.0)
	_check(player.global_position.z < -1.5 and absf(player.global_position.y - 0.3) < 0.01, "连续迈门槛失败")
	if not failed: print("门碰撞测试通过")
	quit(1 if failed else 0)
