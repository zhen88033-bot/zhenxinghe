extends SceneTree
## APPDATA 指向 .godot/test/roaming，Godot --headless --fixed-fps 60 --script res://工具/入梦引导测试.gd
var failures := 0
var hud: CanvasLayer
var player: Player
var yard: Node3D
var atlas: Control

func _initialize() -> void:
	OS.set_environment("DREAM_TEST", "1")
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event)

func look_at_point(point: Vector3) -> void:
	var dir := (point - player.eye()).normalized()
	player.look_to(atan2(-dir.x, -dir.z), asin(dir.y))
	player._find_target()

func stand(local: Vector3) -> void:
	player.global_position = yard.to_global(local)
	player.velocity = Vector3.ZERO
	player.look_to(yard.rotation.y, 0)
	player._find_target()
	atlas.update_map(1, true)

func go_inside(label: String) -> void:
	var door_names := []
	var last := ""
	var pillow := current_scene.get_node("星河枕")
	# 只跟随当前星标，不另写一条能绕过导航错误的测试路线。
	for tick in 1600:
		atlas.update_map(1, true)
		var point: Vector3 = atlas.guide.point
		if not point.is_finite(): break
		var word: String = atlas.guide.title
		if word != last:
			print(label, " → ", word, " ", yard.to_local(player.global_position))
			last = word
		look_at_point(point)
		if player.target == pillow: break
		if player.target is Door and not player.target.is_open:
			door_names.append(player.target.title)
			key(KEY_E)
			for i in 45: await physics_frame
		player.step_move(1, 0, 0, false, 1.0/60)
		await physics_frame
	atlas.update_map(1, true)
	check(player.target == pillow and not atlas.seeking_pillow(), "%s 没对准枕头，停在 %s" % [label, yard.to_local(player.global_position)])
	if label == "大门外":
		check(door_names == ["大门", "中间屋门", "西间内门"], "未逐扇开门 " + str(door_names))

func run() -> void:
	if not OS.get_user_data_dir().replace("\\", "/").contains("/.godot/test/"):
		quit(2)
		return
	var before := Node.get_orphan_node_ids().size()
	change_scene_to_file("res://场景/封面.tscn")
	await scene_changed
	await process_frame
	var cover := current_scene
	check(cover.get_node("进入").has_focus() or cover._resume and cover._resume.has_focus(), "封面默认焦点")
	cover._setup.grab_focus()
	key(KEY_ENTER)
	await process_frame
	check(cover.settings.panel.visible, "键盘打开封面设置")
	key(KEY_ESCAPE)
	check(cover._setup.has_focus() and not cover.settings.panel.visible, "设置返回焦点")
	cover.get_node("进入").grab_focus()
	key(KEY_ENTER)
	check(cover._loading and cover.get_node("进度").visible, "回车进村")
	if not cover._loading:
		quit(1)
		return
	await scene_changed
	await physics_frame
	hud = current_scene.get_node("界面")
	player = hud.player
	yard = current_scene.get_node("东院")
	atlas = hud.atlas
	var day: DayNight = hud.day_night
	var dream: Dream = hud.dream
	day.running = false
	day.hour = 22.25
	key(KEY_F1)
	await process_frame
	check(paused and hud.settings._guide.is_visible_in_tree() and not hud.settings._reset.visible, "F1 显示指南")
	key(KEY_F1)
	check(not paused and not hud.settings.panel.visible, "F1 返回")
	key(KEY_ESCAPE)
	check(paused and not hud.settings._guide.is_visible_in_tree() and hud.settings._reset.visible, "Esc 仍打开设置")
	key(KEY_ESCAPE)
	check(not paused, "Esc 恢复游戏")
	player.set_physics_process(false)
	var initial := yard.to_local(player.global_position)
	key(KEY_P)
	atlas.update_map(1, true)
	check(atlas.seeking_pillow() and atlas.path.size() >= 5 and atlas.guide.visible, "出生点寻枕")
	key(KEY_N)
	check(paused and not atlas.guide.visible and atlas.expanded, "大地图隐藏星标")
	key(KEY_P)
	check(not atlas.seeking_pillow(), "地图中按 P 取消")
	atlas._action("星河枕")
	key(KEY_N)
	check(not paused and atlas.guide.visible, "地图星河枕快捷按钮")
	stand(Vector3(1.75, 0.1, -7.4))
	check(atlas.seeking_pillow() and atlas.remaining > 10, "隔窗不应算到达")
	stand(Vector3(1.75, 4, -10))
	check(atlas.seeking_pillow(), "屋顶不应算到达")
	stand(initial)
	key(KEY_H)
	await process_frame
	await process_frame
	check(not atlas.visible and not atlas.guide.visible, "H 隐藏星标")
	key(KEY_H)
	stand(initial)
	await go_inside("出生点")
	day.hour = 12
	key(KEY_E)
	check(dream.state == Dream.AWAKE and not player.locked, "白天不能入梦")
	day.hour = 22.25
	stand(Vector3(12.96, 0.15, 16.6))
	for path in ["中间/中间屋门", "西间/西间内门"]:
		yard.get_node(path).restore_open(false)
	key(KEY_P)
	await go_inside("大门外")
	var sleep_position := player.global_position
	Engine.time_scale = 10
	key(KEY_E)
	check(dream.state == Dream.BUSY, "互动入梦")
	await create_timer(20).timeout
	check(dream.state == Dream.DREAMING and day.dream == 1 and day.hour == 0 and not atlas.seeking_pillow(), "梦里固定午夜并停止引路")
	key(KEY_R)
	await create_timer(7).timeout
	Engine.time_scale = 1
	check(dream.state == Dream.AWAKE and day.hour == 22.25 and not day.running, "R 醒来恢复时辰")
	check(player.global_position.distance_to(sleep_position) < 0.3, "回到睡前站位")
	var travel: Travel = hud.travel
	await travel.go(true)
	key(KEY_P)
	check(atlas.seeking_pillow() and atlas.path.size() > 100 and not atlas.guide.visible, "市区先导航到东院大门")
	# 固定帧率的测试能跑得比混音线程快，先停掉两个循环声源再卸载。
	for sound in current_scene.find_children("*", "AudioStreamPlayer", true, false):
		sound.stop()
	await process_frame
	unload_current_scene()
	await create_timer(0.6).timeout
	check(Node.get_orphan_node_ids().size() == before, "进城后退出不应留下孤立节点")
	print("入梦引导测试失败数 ", failures)
	quit(int(failures > 0))
