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
	await orbit(p)
	p.locked = true
	p._unhandled_input(key)
	assert(p.third_person and not p._avatar.visible)
	p.locked = false
	p._unhandled_input(key)
	for i in 3: await physics_frame
	assert(not p.third_person and p.cam.global_position.is_equal_approx(p.eye()))
	assert(p.facing() == p._yaw)
	assert(p.ray.position == Vector3.ZERO)
	print("视角切换与避障通过")
	quit()

func turn(p: Player, angle: float) -> void:
	p._mouse_look(Vector2(-angle / p.mouse_sense, 0))

func off(p: Player) -> float: return absf(angle_difference(p._yaw, p._avatar.rotation.y))

## 环顾时身子不动，停手后镜头自己回到身后；迈步、动手时身子才转过去
func orbit(p: Player) -> void:
	p.look_to(0, 0)
	for i in 30:
		turn(p, 0.07)
		await physics_frame
	assert(absf(p._yaw - 2.1) < 0.01 and absf(p._avatar.rotation.y) < 0.001, "环顾带着身子转")
	assert(p.cam.position.x > 1.5, "镜头没有绕过去")
	for i in 60: await physics_frame
	assert(off(p) > 2.0, "没到时间就回正")
	for i in 150: await physics_frame
	assert(off(p) < 0.02 and absf(p._avatar.rotation.y) < 0.001, "没有自动回正")
	# 再动鼠标能打断；关掉设置就不回正，中键照样能回
	turn(p, 1.5)
	for i in 80: await physics_frame
	turn(p, 0.1)
	var held := p._yaw
	for i in 30: await physics_frame
	assert(is_equal_approx(p._yaw, held), "动鼠标没打断回正")
	p.preferences = {"recenter": false}
	for i in 120: await physics_frame
	assert(is_equal_approx(p._yaw, held), "关了还在回正")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_MIDDLE
	click.pressed = true
	p._unhandled_input(click)
	for i in 100: await physics_frame
	assert(off(p) < 0.02, "中键没有回正")
	p.preferences = {}
	# 迈步：朝镜头看的方向走，身子转过去，镜头不动
	turn(p, 1.5)
	held = p._yaw
	p.touch_keys[KEY_W] = 1.0
	for i in 40: await physics_frame
	assert(is_equal_approx(p._yaw, held) and off(p) < 0.02, "走起来身子没转向前方")
	assert(p.velocity.normalized().dot(-Basis(Vector3.UP, held).z) > 0.99)
	p.touch_keys.clear()
	# 动手：手里有活、按着 E，身子也转过去
	turn(p, 1.5)
	p.full = "按住"
	p.touch_keys[KEY_E] = 1.0
	for i in 40: await physics_frame
	assert(off(p) < 0.02, "动手时没转向")
	p.touch_keys.clear()
	p.full = ""
	# 坐着、被抱着：环顾不带身子，座位转身子跟着转
	p.held = true
	p.look_to(0, 0)
	turn(p, 1.0)
	for i in 10:
		p.carried(p.eye(), 0.02, 1 / 60.0)
		await physics_frame
	assert(absf(p._avatar.rotation.y - 0.2) < 0.01 and absf(p._yaw - 1.2) < 0.01, "坐着环顾带着身子转")
	p.held = false
	p.global_position = Vector3.ZERO
	p.velocity = Vector3.ZERO
	p.look_to(0, 0)
	print("环顾与自动回正通过")
