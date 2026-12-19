extends SceneTree
var failed := false

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(label," ",ok)
	if not ok:
		failed = true
		push_error(label)

func sample(flow, label: String) -> void:
	flow.rng.seed = 728
	flow.last = Vector2.INF
	flow._physics_process(0.05)
	for pool in [flow.cars,flow.people]:
		var count := 0
		var moving := 0
		for a in pool:
			if not a.visible: continue
			count += 1
			var before: Vector3 = a.position
			flow._advance(a,0.1,flow.world.where())
			if a.visible and a.position.distance_to(before) > 0.05: moving += 1
		check(count >= 2 and moving >= 2,label+(" 行人" if pool[0].foot else " 车辆")+" %d/%d" % [moving,count])
	for i in 400:
		flow._physics_process(0.05)
		for car in flow.cars:
			if car.visible and not flow._allowed(car.edge,false):
				check(false,"禁止逆行")
				return
	for car in flow.cars:
		if not car.visible: continue
		car.speed = 0
		var before: Vector3 = car.position
		flow._advance(car,0.1,before-car.basis.z*3)
		check(car.position == before,label+" 玩家挡路停车")
		car.speed = 5
		flow._advance(car,0.1,before-car.basis.z*3)
		check(car.position == before and car.speed == 0,label+" 近距离急停")
		return
	check(false,label+" 持续车流")

func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var travel: Travel = current_scene.get_node("界面").travel
	var flow = travel.get_node("街上")
	travel.day_night.hour = 12
	sample(flow,"布袋沟")
	var before := travel.where()
	travel.arrange(true)
	travel.player.global_position = Vector3.ZERO
	sample(flow,"新华广场")
	check(flow.global_position.is_equal_approx(-travel.origin()),"浮动原点")
	travel.arrange(false)
	travel.player.global_position = before
	await process_frame
	unload_current_scene()
	await create_timer(0.5).timeout
	quit(int(failed))
