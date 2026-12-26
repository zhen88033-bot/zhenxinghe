extends "res://工具/住宅测试.gd"
## DREAM_TEST=1，APPDATA 隔离到 .godot/test/ 下，--headless --script res://工具/拟音测试.gd

func run() -> void:
	if not OS.get_user_data_dir().replace("\\", "/").contains("/.godot/test/"):
		return quit(2)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await frames(30)
	ui = current_scene.get_node("界面")
	life = ui.life_story
	world = ui.travel
	p = ui.player
	world.day_night.hour = 11.0
	await world.go(true, world.city.get_node("进城的地方"))
	var st := born(42)
	st.born = world.day_night.date - 14 * 365
	await move_in(st)
	var tap: Node3D = world.birth_home.controls["水龙头"]
	var flow: AudioStreamPlayer3D = tap.find_children("*", "AudioStreamPlayer3D", false, false)[0]
	check(not flow.playing and flow.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "水龙头初始静音，水声可循环")
	tap.use()
	await frames(30)
	check(flow.playing, "打开水龙头")
	tap.use()
	await frames(30)
	check(not flow.playing, "关闭水龙头")
	var source := Node3D.new()
	p.cam.add_child(source)
	source.position.z = -30
	Foley.play(source, Foley.PAPER)
	check(source.get_child_count(true) == 0, "远处不创建播放器")
	source.position.z = -1
	source.hide()
	Foley.play(source, Foley.PAPER)
	check(source.get_child_count(true) == 0, "隐藏物件不出声")
	source.show()
	for i in 8: Foley.play(source, Foley.PAPER)
	check(source.get_child_count(true) == 1 and source.get_child_count() == 0, "防连响，不占用物件编号")
	source.hide()
	await frames(3)
	check(source.get_child_count(true) == 0, "隐藏后停声")
	source.show()
	Foley.play(source, Foley.SCAN)
	for i in 180:
		if not source.get_child_count(true): break
		await physics_frame
	check(source.get_child_count(true) == 0, "播完回收")
	unload_current_scene()
	await frames(5)
	print("拟音测试失败 ", fails)
	quit(int(fails > 0))
