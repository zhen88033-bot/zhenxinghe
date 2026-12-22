extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var p: Player = load("res://场景/玩家.tscn").instantiate()
	root.add_child(p)
	p.look_to(0, 0)
	p.set_flying(true)
	p.velocity = Vector3.ZERO
	var key := InputEventKey.new()
	key.physical_keycode = KEY_V
	key.pressed = true
	p._unhandled_input(key)
	for i in 40: await physics_frame
	assert(p.third_person and p._avatar.visible and p.cam.position.z > 3)
	# 两次物理更新之间连续转动，眼睛在镜头坐标系中的位置应保持稳定。
	var anchor := p.cam.to_local(p.eye())
	for i in 120:
		p.look_to(i * TAU / 120, sin(i * 0.1) * 0.8)
		assert(p.cam.to_local(p.eye()).distance_to(anchor) < 0.001, "转向时镜位滞后")
		assert(absf(angle_difference(p._avatar.rotation.y, p.cam.rotation.y)) < 0.001)
	p.look_to(0, 0)
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4, 5, .1)
	shape.shape = box
	wall.add_child(shape)
	wall.position.z = 1
	root.add_child(wall)
	for i in 3: await physics_frame
	assert(p.cam.position.z < .9 and p.cam.position.z > .6)
	# 背着墙慢慢爬开（婴儿的速度），镜头要匀着退，不能停一下跳一格
	p.set_physics_process(false)
	p.global_position = Vector3.ZERO
	p.look_to(0, 0)
	for i in 30: p._follow(1 / 60.0)
	var boom := p._boom
	for i in 120:
		p.global_position.z -= 0.55 / 60
		p._follow(1 / 60.0)
		assert(absf(p._boom - boom - 0.55 / 60) < 0.002, "慢慢离开墙时镜头一格一格地跳")
		boom = p._boom
	p.global_position = Vector3.ZERO
	p.set_physics_process(true)
	wall.queue_free()
	for i in 30: await physics_frame
	assert(p.cam.position.z > 3)
	p.locked = true
	p._unhandled_input(key)
	assert(p.third_person and not p._avatar.visible)
	p.locked = false
	p._unhandled_input(key)
	for i in 3: await physics_frame
	assert(not p.third_person and p.cam.global_position.is_equal_approx(p.eye()))
	assert(p.ray.position == Vector3.ZERO)
	print("视角切换与避障通过")
	quit()
