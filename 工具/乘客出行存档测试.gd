extends SceneTree
## 共同安全存档协议；用完整主场景验证 Travel 坐标和真实挂载位置，而不是假机舱实现。
var failed := 0
class TransitFixture extends Node3D:
	var safe: Variant = null
	func safe_saved_position() -> Variant: return safe
func check(ok: bool, title: String) -> void:
	print("通过 " if ok else "没过 ",title)
	if not ok: failed += 1
func _initialize() -> void: run.call_deferred()
func frames(n: int) -> void:
	for i in n: await physics_frame
func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui = current_scene.get_node("界面")
	var travel: Travel = ui.travel
	travel.arrange(true)
	await frames(5)
	check(travel.in_city,"真实城市保存坐标")
	var ordinary: Vector3 = travel.saved_position()
	var outside := TransitFixture.new()
	current_scene.add_child(outside)
	outside.add_to_group("passenger_transit")
	outside.safe = Vector3(432,0,123)
	check(travel.saved_position()==ordinary,"非本城市交通节点不能覆盖存档位置")
	var fake := TransitFixture.new()
	travel.city.add_child(fake)
	fake.add_to_group("passenger_transit")
	check(travel.saved_position()==ordinary,"没有搭乘客运的普通存档路径不变")
	fake.safe = INF
	check(travel.saved_position()==ordinary,"非坐标数据不覆盖存档")
	fake.safe = Vector3(INF,0,0)
	check(travel.saved_position()==ordinary,"有无限分量的坐标不覆盖存档")
	fake.safe = Vector3(-185,0.16,-1030)
	check(travel.saved_position()==fake.safe,"在旅途中保存为安全车站市区坐标")
	fake.safe = null
	check(travel.saved_position()==ordinary,"旅途结束回到正常保存坐标")
	fake.queue_free()
	outside.queue_free()
	await frames(2)
	check(travel.saved_position()==ordinary,"客运对象卸载后没有遗留引用")
	print("乘客出行安全存档失败数 ",failed)
	quit(0 if failed==0 else 1)
