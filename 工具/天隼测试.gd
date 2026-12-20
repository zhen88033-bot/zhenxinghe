extends SceneTree
## 隔离 APPDATA 到 .godot/test 后，用 --headless --fixed-fps 60 运行。
const Saves := preload("res://脚本/存档.gd")
var failures := 0

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func run() -> void:
	if not OS.get_user_data_dir().replace("\\", "/").contains("/.godot/test/"):
		quit(2)
		return
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	await physics_frame
	var travel := current_scene.get_node("远行") as Travel
	var p := travel.player
	var plane := current_scene.get_node("旷野/天隼") as SkyFalcon
	var start := plane.transform
	p.global_position = plane.global_transform * Vector3(2.4,0,-3)
	p.look_to(plane.global_rotation.y + PI, -.18)
	p._find_target()
	check(p.target == plane, "准星可选中天隼")
	plane.use()
	check(p.riding == plane, "登机")
	for i in 180: p._ride_move(0,0,true,1.0/60)
	for i in 40: p._ride_move(0,0,false,1.0/60)
	check(plane.height > 200 and not plane.gear.visible, "垂直爬升收轮")
	check(not p.third_person and p._boom > 14 and not p._avatar.visible, "始终机外跟随")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_V
	key.pressed = true
	p._unhandled_input(key)
	check(not p.third_person, "驾驶天隼不改视角偏好")
	plane.leave()
	check(p.riding == plane, "空中禁止离机")
	check(Saves.save_game(current_scene,travel.dream,travel), "空中保存")
	plane.park(start)
	check(Saves.restore(current_scene,travel.dream,travel) == "已读取存档", "读档")
	check(p.riding == plane and plane.clearance() > 200, "恢复空中位置")
	for i in 360: plane.fly(0,0,-1,1.0/60,false)
	plane.leave()
	check(p.riding == null, "着陆离机")
	p.step_move(0,0,0,false,1.0/60)
	check(p._boom == 0, "离机恢复第一人称")
	plane.mount(p)
	for i in 360: p._ride_move(0,0,true,1.0/60)
	for i in 650: p._ride_move(1,0,false,1.0/60,true)
	check(plane.speed == 1000 and plane.boost, "加力达到 3600 km/h")
	# 第一人称偏好下，机外镜头也要随鼠标同步转动，并在飞行中自动回正。
	var anchor := p.cam.to_local(p.eye())
	p._mouse_look(Vector2(-1, 0) / p.mouse_sense)
	check(p.cam.to_local(p.eye()).distance_to(anchor) < 0.001, "转向时镜位同步")
	check(p._view_offset().length() > 0.9, "飞行中环顾")
	for i in 220: p._ride_move(0,0,false,1.0/60)
	check(p._view_offset().length() < 0.01, "飞行中自动回正")
	for i in 2600:
		p._ride_move(1,0,false,1.0/60,true)
		if i % 60 == 0: travel._physics_process(1.0/60)
	check(travel.in_city and plane.global_position.length() < 8000, "跨区飞入市区")
	for i in 320: p._ride_move(-1,1,false,1.0/60)
	check(plane.speed == 0 and plane.height > 100 and not plane.boost, "减速悬停")
	travel.arrange(false)
	unload_current_scene()
	await create_timer(.5).timeout
	print("天隼测试失败数 ", failures)
	quit(failures)
