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

func intersections(flow) -> void:
	for a in flow.cars+flow.people: a.hide()
	var car = flow.cars[0]
	var e := -1
	for i in flow.net.edges.size():
		if flow.net.widths[i>>1]<13 or not flow._allowed(i,false): continue
		if flow._start(i).distance_to(flow._start(i^1))<36 or flow.signal_phase(i)<0: continue
		e = i
		break
	check(e>=0,"找到宽路信号灯")
	if e<0: return
	var length: float = flow._start(e).distance_to(flow._start(e^1))
	car.edge = e
	car.outer = false
	car.cooldown = 0
	car.along = length-13
	car.speed = 9
	car.offset = flow._lane(e,false).normalized()*1.7
	flow._place(car,0)
	car.show()
	var outside: Vector3 = car.position+Vector3.UP*100
	while flow.signal_phase(e)!=2: flow.clock += 1
	flow.signals([e>>1] as Array[int],flow._start(e^1))
	check(flow.stop_distance(car.position,-car.basis.z,5)<10,"乘车视角同向红灯")
	for i in 180: flow._advance(car,1.0/60,outside)
	check(car.edge==e and car.along<length-4.4 and car.speed<0.1,"红灯前停车")
	while flow.signal_phase(e)!=0: flow.clock += 1
	flow._advance(car,0.1,outside)
	check(car.speed>0,"绿灯起步")
	car.along = 2
	flow._place(car,0)
	var blocker = flow.cars[1]
	blocker.position = car.position-car.basis.z*12
	blocker.show()
	var adjacent = flow.cars[2]
	adjacent.position = car.position+car.basis.x*3.2
	adjacent.show()
	flow._advance(car,0.1,outside)
	check(not car.outer,"侧方有车不变道")
	adjacent.hide()
	flow._advance(car,0.1,outside)
	check(car.outer and car.cooldown>0,"宽路检查空隙后变道")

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
	intersections(flow)
	travel.arrange(false)
	travel.player.global_position = before
	await process_frame
	unload_current_scene()
	await create_timer(0.5).timeout
	quit(int(failed))
