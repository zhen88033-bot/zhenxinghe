extends SceneTree
## 检查东院的活气跟着天气、季节、时辰和梦走对没有。
## & Godot_console.exe --headless --path . --fixed-fps 60 --audio-driver Dummy --script res://工具/东院生气测试.gd
var failed := false

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(label, " ", "通过" if ok else "没通过")
	if not ok:
		failed = true
		push_error(label)

func frames(n: int) -> void:
	for i in n: await process_frame

func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	var world: Travel = current_scene.get_node("界面").travel
	var day := world.day_night
	var east: Node3D = current_scene.get_node("东院")
	var life = east.get_node("生气")
	var player := world.player
	day.running = false
	player.flying = true
	player.global_position = east.to_global(Vector3(9, 1, 6))
	await frames(10)

	day.set_season(1)
	day.preview = 2
	day.hour = 10
	await frames(3)
	check(life._cloth[0].visible, "夏天晴天晾着衣裳")
	check(not life._fire.visible, "夏天不生火")
	check(life._birds[0].root.visible, "白天麻雀在院里")
	check(not life._moths[0].visible, "白天没有飞蛾")
	check(not life._leaves.emitting, "夏天不落叶")
	day.preview = 3
	day.hour = 10.01
	await frames(3)
	check(not life._cloth[0].visible, "下雨收衣裳")
	check(not life._birds[0].root.visible, "下雨麻雀躲起来")

	day.preview = 2
	day.hour = 22.5
	await frames(3)
	check(life._moths[0].visible, "夏夜檐灯下有飞蛾")
	check(not life._birds[0].root.visible, "夜里麻雀回窝")

	day.set_season(3)
	day.preview = 7
	day.hour = 22.5
	await frames(3)
	check(life._fire.visible and life._crackle.playing, "冬天生火，有噼啪声")
	check(not life._moths[0].visible, "冬天没有飞蛾")

	day.set_season(2)
	day.preview = 5
	day.hour = 15
	await frames(3)
	check(life._leaves.emitting, "秋天落叶")
	check(not life._fire.visible, "秋天下午不生火")
	day.hour = 18
	await frames(3)
	check(life._fire.visible, "秋天傍晚生火")

	# 摆钟：指针跟着时辰，正午敲十二下，平常整点敲一下
	await frames(5)
	check(life._clock != null, "摆钟挂上了")
	var wall := east.to_local(life._clock.global_position)
	check(wall.x > 8.2 and wall.x < 8.7, "摆钟挂在前屋东墙上 x=%.2f" % wall.x)
	day.hour = 15.0
	await frames(2)
	check(absf(life._hour_hand.rotation.z + TAU * 0.25) < 0.01, "三点钟时针朝右")
	day.hour = 11.98
	await frames(2)
	day.hour = 12.02
	await frames(2)
	check(life._strikes >= 10, "正午敲十二下")
	life._strikes = 0
	life._gong.stop()
	day.hour = 13.98
	await frames(2)
	day.hour = 14.02
	await frames(2)
	check(life._strikes == 0 and life._gong.playing, "两点敲一下")
	day.hour = 20.0
	await frames(2)
	day.hour = 3.0
	await frames(2)
	check(life._strikes == 0, "拨时间不乱敲")

	# 麻雀：人走过去就飞走
	day.set_season(1)
	day.preview = 2
	day.hour = 9.5
	await frames(3)
	var bird = life._birds[0]
	bird.state = 0
	player.global_position = bird.root.global_position + Vector3(0.6, 0.2, 0)
	await frames(4)
	var away := 0
	for b in life._birds:
		if b.state != 0: away += 1
	check(away == life._birds.size(), "一只受惊，一群都飞")
	await frames(240)
	var perched := 0
	for b in life._birds:
		if b.state == 2: perched += 1
		var p: Vector3 = east.to_local(b.root.global_position)
		check(p.y > 1.5, "落在高处 %.1f,%.1f,%.1f" % [p.x, p.y, p.z])
	check(perched == life._birds.size(), "都落到墙头和绳上")
	player.global_position = east.to_global(Vector3(30, 1, 30))
	for b in life._birds: b.wait = 0.0
	await frames(240)
	var landed := 0
	for b in life._birds:
		if b.state == 0:
			landed += 1
			check(east.to_local(b.root.global_position).y < 0.25, "落回地面")
	check(landed == life._birds.size(), "人走远了又飞回院里")

	# 梦里的院子保持原样
	day.dream = 1.0
	await frames(3)
	check(not life.visible and life._rustle.stream_paused, "梦里收起来，不出声")
	day.dream = 0.0
	await frames(3)
	check(life.visible and not life._rustle.stream_paused, "醒来恢复")

	print("东院活气测试", "没通过" if failed else "通过")
	quit(1 if failed else 0)
