extends SceneTree
## 从楼下走进城市的家，坐电梯上下，开关门、灯、窗帘，存档读档。只在隔离的用户目录里运行：
## 先把环境变量 APPDATA 指到项目里的 .godot/test，再：
## Godot --headless --fixed-fps 60 --script res://工具/城市的家测试.gd
## 坐标都是平面图坐标，见 工具/城市的家.gd 开头
const Saves := preload("res://脚本/存档.gd")
const DT := 1.0 / 60
var failures := 0
var travel: Travel
var p: Player
var house: CityHome
var home: Node3D
var lift: Lift

func _initialize() -> void:
	OS.set_environment("DREAM_TEST", "1")
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if ok: return
	failures += 1
	push_error(label)

## 平面图坐标 -> 世界坐标。low 是一层
func at(x: float, y: float, z: float, low := false) -> Vector3:
	return home.to_global(Vector3(x, y - (lift.stops[1] if low else 0.0), z))

func here() -> Vector3:
	return home.to_local(p.global_position)

## 走过一串路点，每个点都要走得到
func walk(points: Array, label: String) -> void:
	for q in points:
		var ok := false
		for i in 600:
			var d := home.to_global(Vector3(q[0], here().y, q[1])) - p.global_position
			d.y = 0
			if d.length() < 0.06:
				ok = true
				break
			p.look_to(atan2(-d.x, -d.z), 0)
			await physics_frame
			p.step_move(1.0 if d.length() > 0.25 else 0.35, 0, 0, false, DT)
		check(ok, "%s：走到 %s，停在 %s" % [label, q, here()])
		if not ok: p.global_position = home.to_global(Vector3(q[0], here().y, q[1]))

func wait(n: int) -> void:
	for i in n:
		await physics_frame
		p.step_move(0, 0, 0, false, DT)

## 看着 o，准星要选中它，按一下
func press(o: Vector3, words: String) -> Node3D:
	var d := o - p.eye()
	p.look_to(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
	await wait(1)
	var t := p.target
	check(t != null and t.prompt() == words, "准星对着“%s”，实际是 %s" % [words, t.prompt() if t else "空"])
	if t: t.use()
	return t

func ride(stop: int) -> void:
	var gap := 0.0
	var shaken := 0.0
	var last := lift.car.to_local(p.global_position)
	for i in 3000:
		await wait(1)
		var now := lift.car.to_local(p.global_position)
		gap = maxf(gap, absf(now.y))
		shaken = maxf(shaken, now.distance_to(last))
		last = now
		if lift.stop == stop and not lift.moving and lift._door == 1.0: break
	check(lift.stop == stop and not lift.moving and lift._door == 1.0, "电梯到了第 %d 站，开了门" % stop)
	check(lift.inside() and gap < 0.03 and shaken < 0.03, "人一直站在轿厢地面上，离地 %.3f，抖 %.3f" % [gap, shaken])

func run() -> void:
	if not OS.get_user_data_dir().replace("\\", "/").contains("/.godot/test/"):
		quit(2)
		return
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	travel = current_scene.get_node("远行")
	p = travel.player
	house = travel.house
	home = house.get_node("家")
	lift = house.lift
	travel.day_night.running = false
	var village_spot := p.global_position
	# 东北方向，离新华广场六公里多；旧楼的碰撞已经挪走
	check(house.position.x > 3000 and house.position.z < -3000 and house.position.length() < 9000, "在城区东北")
	check(current_scene.find_children("*", "CityHome", true, false).size() == 1, "只有一个城市的家")
	var k := Vector2i(floori(house.position.x / travel.city.chunk), floori(house.position.z / travel.city.chunk))
	var b: PackedFloat32Array = travel.city.boxes.get(k, PackedFloat32Array())
	for i in range(0, b.size(), 7): check(Vector2(b[i] - house.position.x, b[i + 1] - house.position.z).length() > 8, "原来的楼挪走了")
	p.set_physics_process(false)
	Engine.time_scale = 12
	await travel.go(true, house.get_node("家楼下"), "回家")
	Engine.time_scale = 1
	check(travel.in_city and p.global_position.length() < 60, "原点挪到家楼下")
	await wait(20)
	# 地图：原点挪到了家楼下，活动范围还是以村子和城的中点为圆心
	var map = current_scene.get_node("界面").atlas
	map.update_map(1, true)
	check(map.here.distance_to(map.places["城市的家"]) < 1.0, "地图上人在家楼下")
	var middle: Vector2 = map._city / 2
	var side: Vector2 = map.flat(house.position).normalized()
	for q in [side, -side]:
		map.navigate(middle + q * 39500, "范围里")
		check(map._warning == "" and map.target.is_finite(), "四十公里以内能导航")
		map.clear()
		map.navigate(middle + q * 40500, "范围外")
		check(map._warning != "" and not map.target.is_finite(), "四十公里以外不导航")
	map._action("星华广场")
	check(map.path.size() > 50 and map.remaining > 6400 and map.remaining < 16000, "从家沿路到星华广场，%d 米" % map.remaining)
	map.clear()
	# 进单元门，叫电梯
	await walk([[9.8, -2.4]], "楼前")
	await press(at(9.45, 1.1, -0.12, true), "打开单元门")
	await wait(60)
	await walk([[9.8, 1.5], [10.9, 4.3]], "门厅")
	await press(at(11.45, 1.12, 5.18, true), "叫电梯")
	await wait(90)
	check(lift._door == 1.0, "一层电梯门开了")
	await walk([[10.7, 5.2], [10.7, 6.4]], "进电梯")
	await press(lift.car.to_global(Vector3(0.82, 1.27, -0.53)), "按 13 层")
	await ride(1)
	check(absf(here().y) < 0.02, "轿厢和 13 层地面一样高")
	await walk([[10.7, 4.4], [7.8, 4.4]], "13 层楼道")
	await wait(500)
	check(lift._door == 0.0, "没人了自己关门")
	await press(at(7.8, 1.0, 3.6), "打开家门")
	await wait(60)
	await walk([[7.85, 2.7]], "进家门")
	check(house.at_home(p.global_position), "到家了")
	# 每间屋走一遍
	await walk([[7.35, 2.4], [7.35, 1.5], [7.35, 0.95], [7.35, 2.4]], "卫生间")
	await walk([[8.75, 2.45], [8.75, 1.4], [10.0, 1.2], [10.6, 1.2], [8.9, 1.3], [8.75, 2.45]], "厨房")
	await walk([[7.0, 2.8], [3.75, 2.7], [3.7, 0.45]], "客厅")
	await walk([[3.75, 2.75], [2.75, 2.8], [2.1, 2.45], [1.35, 2.35]], "卧室")
	# 窗帘、灯、门
	var cloth: Curtain = await press(at(0.17, 1.5, 1.6), "拉开窗帘")
	await wait(90)
	check(cloth != null and cloth.is_open and cloth._shape.shape.size.x < 0.6, "窗帘收拢")
	var sw: LampSwitch = await press(at(2.2, 1.25, 3.35), "关卧室灯")
	check(sw != null and not home.get_node("卧室灯/光").visible, "卧室灯灭了")
	await walk([[2.1, 2.5], [2.75, 2.8], [3.75, 2.7], [3.75, 0.5]], "回客厅")
	await press(at(3.9, 1.4, 0.1), "拉开窗帘")
	await wait(90)
	await press(at(3.9, 1.0, -0.12), "打开阳台门")
	await wait(60)
	await walk([[3.95, -0.8], [5.4, -0.75], [3.95, -0.8], [3.8, 0.6], [3.75, 2.7], [6.9, 2.75]], "阳台")
	for q in [["关客厅灯", 6.62, 1.25, 3.35], ["关卫生间灯", 7.92, 1.25, 2.0], ["关厨房灯", 8.14, 1.25, 2.0]]: await press(at(q[1], q[2], q[3]), q[0])
	await walk([[8.3, 2.5]], "鞋柜前")
	await press(at(9.3, 1.25, 2.72), "关门厅灯")
	# 存档：家里的开关、门、电梯停在哪
	travel.day_night.hour = 21.0
	var spot := here()
	check(Saves.save_game(current_scene, travel.dream, travel), "在家存档")
	await walk([[7.85, 2.75], [7.85, 4.4], [10.7, 4.4]], "出门")
	home.get_node("卧室开关").use()
	lift.restore(Vector3(0, 0, -1))
	Engine.time_scale = 12
	await travel.go(false)
	Engine.time_scale = 1
	check(not travel.in_city and p.global_position.distance_to(village_spot) < 0.6, "按 G 回村")
	check(Saves.restore(current_scene, travel.dream, travel) == "已读取存档", "读档")
	check(here().distance_to(spot) < 0.02, "读回家里原来的地方，差 %.3f" % here().distance_to(spot))
	check(not home.get_node("卧室灯/光").visible and home.get_node("卧室窗帘").is_open and home.get_node("家门").is_open, "灯、窗帘、门都记得")
	check(lift.stop == 1 and not lift.moving, "电梯还停在 13 层")
	await wait(30)
	check(absf(here().y) < 0.03, "读档后站在地上")
	# 下楼，半路存一次再读
	await walk([[7.85, 2.75], [7.85, 4.4], [10.9, 4.4]], "出门")
	await press(at(11.45, 1.12, 5.18), "叫电梯")
	await wait(90)
	await walk([[10.7, 5.2], [10.7, 6.4]], "进电梯")
	await press(lift.car.to_global(Vector3(0.82, 1.10, -0.53)), "按 1 层")
	for i in 900:
		await wait(1)
		if lift.moving and lift.car.position.y < 20: break
	check(lift.moving, "电梯在往下走")
	check(Saves.save_game(current_scene, travel.dream, travel), "电梯里存档")
	await wait(60)
	check(Saves.restore(current_scene, travel.dream, travel) == "已读取存档" and lift.moving and lift.inside(), "读档后还在走着的电梯里")
	await ride(0)
	await walk([[10.7, 4.4], [9.8, 1.5], [9.8, -2.4], [9.8, -8.0]], "走出楼")
	# 走远了原点换回新华广场，人不跳
	var before := travel.saved_position()
	p.global_position += Vector3(1600, 0, 0)
	travel._physics_process(DT)
	check(travel.saved_position().distance_to(before + Vector3(1600, 0, 0)) < 0.05 and travel.city.position == Vector3.ZERO, "走远后原点回到星华广场")
	travel.player.global_position = travel.city.get_node("进城的地方").global_position
	map.update_map(1, true)
	map._action("城市的家")
	check(map.path.size() > 50 and map.path[-1].distance_to(map.places["城市的家"]) < 200, "从广场沿路导航到家，路离单元门 %d 米" % (map.path[-1].distance_to(map.places["城市的家"]) if map.path else -1.0))
	map.clear()
	# 没有电梯这一项的旧存档照样能读
	var old := Saves.read_file(Saves.PATH)
	old.erase("lift")
	check(Saves._valid(old), "旧存档仍然有效")
	print("城市的家测试 ", "通过" if failures == 0 else "失败 %d 项" % failures)
	quit(mini(failures, 1))
