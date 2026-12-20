extends SceneTree
## APPDATA 指向 .godot/test/roaming 后，用 --headless --fixed-fps 60 运行。
## 可在 -- 后写组名只跑一组：教学楼、科创中心、体育馆、食堂礼堂、天文台。
var failures := 0
var school: Area3D
var player: Player

func _initialize() -> void:
	OS.set_environment("DREAM_TEST", "1")
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error(what)

func run() -> void:
	if not OS.get_user_data_dir().replace("\\", "/").contains("/.godot/test/"):
		quit(2)
		return
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var travel: Travel = current_scene.get_node("远行")
	school = travel.city.get_node("内蒙古师范大学附属中学")
	player = travel.player
	await travel.go(true, school.get_node("校门口"), school.name)
	player.set_physics_process(false)
	var groups := {"教学楼": _teaching, "科创中心": _steam, "体育馆": _gym, "食堂礼堂": _canteen, "天文台": _dome}
	var only := OS.get_cmdline_user_args()
	for title: String in groups:
		if only.is_empty() or title in only:
			await groups[title].call()
			print("走完 ", title)
	print("附中内景测试失败数 ", failures)
	unload_current_scene()
	for i in 30: await process_frame
	quit(int(failures > 0))

func _teaching() -> void:
	var signs := school.get_node("教学楼").find_children("*", "Label3D", true, false) + school.get_node("南教学楼").find_children("*", "Label3D", true, false)
	var words := signs.map(func(l: Label3D) -> String: return l.text)
	for title in ["219  信息技术教室", "314  会议室", "523  录播教室", "101  校史馆", "高一（1）班", "高三（21）班"]:
		check(words.any(func(w: String) -> bool: return w.contains(title)), "门牌 " + title)
	# 每间房都从走廊走进门，再走到外窗前；教室两头没有配楼的墙挡着。
	for level in [0, 3]:
		for slot in 8:
			var x := 218-(-41.5+11*slot if slot < 4 else 8.5+11*(slot-4))
			await walk([Vector3(x+4.3, level*3.6+0.2, 78.7), Vector3(x+4.3, 0, 82.2)], "教学楼 %d 层第 %d 间" % [level+1, slot+1])
			clear_line(Vector3(x-5.3, level*3.6+3.2, 92.5), Vector3(x+5.3, level*3.6+3.2, 92.5), "教学楼 %d 层第 %d 间里没有外墙" % [level+1, slot+1])
	for slot in 10:
		var x := 220+(-43.5+9*slot if slot < 5 else 7.5+9*(slot-5))
		for level in [0, 1, 4]:
			await walk([Vector3(x-3.35, level*3.6+0.2, 178.3), Vector3(x-3.35, 0, 174.8)], "南楼 %d 层第 %d 间" % [level+1, slot+1])

func _steam() -> void:
	await walk([Vector3(220, 0.2, 120), Vector3(220, 0, 128), Vector3(218.8, 0, 133), Vector3(218.8, 0, 138.75), Vector3(208.2, 0, 138.75), Vector3(208.2, 0, 136.8), Vector3(216, 3.6, 136.8)], "科创中心一层上二层")
	await walk([Vector3(216, 3.8, 136.8), Vector3(230.9, 0, 137.5), Vector3(230.9, 0, 134.6), Vector3(219.5, 0, 134.8), Vector3(212.8, 3.6, 134.8)], "从后门进学术报告厅走到台前")
	await walk([Vector3(216.2, 3.8, 138.75), Vector3(208.2, 7.2, 138.75), Vector3(208.2, 0, 136.8), Vector3(216.2, 10.8, 136.8), Vector3(218.2, 0, 137.5), Vector3(218.2, 10.8, 134)], "上到数字化探究实验室")
	await walk([Vector3(221.8, 11, 137.5), Vector3(221.8, 10.8, 133.9)], "进创客空间")

func _gym() -> void:
	await walk([Vector3(156, 0.2, 171.5), Vector3(141, 0, 170.5), Vector3(141, 0.08, 150)], "体育馆门厅到足球场")
	await walk([Vector3(148.5, 0.3, 175.5), Vector3(138.8, 3.6, 175.5), Vector3(131, 7.2, 175.5), Vector3(130, 0, 172), Vector3(134, 7.2, 140)], "上二层篮球馆")
	await walk([Vector3(130.8, 7.4, 175.5), Vector3(138.8, 3.6, 175.5), Vector3(148, 0.08, 175.5)], "篮球馆下楼")

func _canteen() -> void:
	await walk([Vector3(305, 0.2, 255), Vector3(305, 0, 266.9), Vector3(281, 0.08, 266.9)], "食堂从正门走到西头")
	await walk([Vector3(278.55, 0.3, 260), Vector3(278.55, 3.6, 269), Vector3(290, 3.6, 268.9)], "上食堂回廊")
	await walk([Vector3(246, 0.2, 245), Vector3(246, 0, 251), Vector3(236, 0, 251.6), Vector3(193, 0, 251.6), Vector3(188, 1, 251.6)], "美育中心到礼堂舞台")

func _dome() -> void:
	var path: Array[Vector3] = [Vector3(302, 0.2, 141)]
	for i in 5:
		path.append_array([Vector3(302, 0, 137.6), Vector3(302, (i+1)*3.6, 129.8)])
		if i < 4:
			path.append_array([Vector3(303.75, 0, 129.8), Vector3(303.75, 0, 137.6)])
	path.append_array([Vector3(302.6, 18.5, 127), Vector3(302, 0, 125.5), Vector3(302, 18.5, 121.5)])
	await walk(path, "上天文台")
	await walk([Vector3(285, 0.2, 208), Vector3(297, 0.08, 208)], "进生态温室")

func clear_line(a: Vector3, b: Vector3, what: String) -> void:
	var ray := PhysicsRayQueryParameters3D.create(school.to_global(a), school.to_global(b), 1)
	check(school.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(), what)

# 依次走过各点；点的 y 不为 0 时，走到后核对脚下高度。
func walk(points: Array, what: String) -> void:
	player.global_position = school.to_global(points[0])
	player.velocity = Vector3.ZERO
	for i in range(1, points.size()):
		var goal: Vector3 = points[i]
		var there := false
		for step in 1500:
			var at := school.to_local(player.global_position)
			var way := Vector2(goal.x-at.x, goal.z-at.z)
			if way.length() < 0.15:
				there = true
				break
			player.look_to(atan2(-way.x, -way.y)+school.global_rotation.y, 0)
			player.step_move(1, 0, 0, true, 1.0/60)
			await physics_frame
		var now := school.to_local(player.global_position)
		if not there:
			check(false, "%s：去第 %d 点 %s 时停在 %s" % [what, i, goal, now])
			return
		if goal.y != 0:
			check(absf(now.y-goal.y) < 0.25, "%s：第 %d 点高度 %.2f，应为 %.2f" % [what, i, now.y, goal.y])
