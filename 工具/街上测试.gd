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
		var angle: float = car.phase
		var before: Vector3 = car.position
		flow._advance(car,0.1,before-car.basis.z*3)
		check(car.position == before,label+" 玩家挡路停车")
		car.speed = 5
		flow._advance(car,0.1,before-car.basis.z*3)
		check(car.position == before and car.speed == 0,label+" 近距离急停")
		if car.kind!="rider": check(car.phase==angle,label+" 停车时轮毂静止")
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

# 车流里混着面包车、公交和骑手；长车停线时车头不越线；结伴的行人贴着同伴走。
func variety(flow) -> void:
	var kinds := {}
	for a in flow.cars: kinds[a.kind] = true
	check(kinds.has("van") and kinds.has("bus") and kinds.has("rider"),"车型齐全 %s" % [kinds.keys()])
	var bus = null
	for a in flow.cars:
		a.hide()
		if a.kind == "bus" and not bus: bus = a
	var e := -1
	for i in flow.net.edges.size():
		if flow.net.widths[i>>1]<13 or not flow._fits(bus,i): continue
		if flow._start(i).distance_to(flow._start(i^1))<40 or flow.signal_phase(i)<0: continue
		e = i
		break
	if e >= 0:
		var length: float = flow._start(e).distance_to(flow._start(e^1))
		bus.edge = e
		bus.outer = false
		bus.along = length-20
		bus.speed = 8
		bus.offset = flow._lane(e,false).normalized()*1.7
		var initial: float = bus.phase
		flow._place(bus,0.48)
		check(is_equal_approx(bus.phase,fposmod(initial+1.0,TAU)),"公交轮毂按路程转动")
		bus.show()
		while flow.signal_phase(e)!=2: flow.clock += 1
		for i in 240: flow._advance(bus,1.0/60,bus.position+Vector3.UP*100)
		check(bus.edge==e and bus.along+bus.half<length-2.5 and bus.speed<0.1,"公交车头停在线前")
		bus.hide()
	flow.timer = 0
	flow._physics_process(0.05)
	var lead = null
	for a in flow.people:
		if a.visible and not a.lead:
			lead = a
			break
	check(lead != null,"重新铺人")
	if lead:
		flow._pair(lead,flow.people,0)
		var mate = null
		for a in flow.people:
			if a.lead == lead: mate = a
		for i in 40: flow._physics_process(0.05)
		check(mate != null and (not lead.visible or (mate.visible and mate.position.distance_to(lead.position)<1.0)),"结伴同行")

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
	var ids := {}
	var met = null
	for a in flow.people:
		if not a.visible: continue
		var n = a.neighbor
		check(n.title!="" and n.activity!="" and n.collision_layer==2 and not ids.has(n.identity),"路人 "+n.prompt())
		ids[n.identity] = n.title
		if not a.lead and met==null: met = a
	if met:
		var n = met.neighbor
		var id: String = n.identity
		var title: String = n.title
		var seed_id: int = n.person_seed
		n.use()
		n.use()
		check(travel.player.life.data.neighbors[id].score==1,"路人记住招呼")
		met.hide()
		check(n.collision_layer==0,"离场不挡射线")
		flow._dress(met,id,seed_id,n.activity)
		check(n.title==title and n.identity==id,"再次相遇身份不变")
	intersections(flow)
	variety(flow)
	travel.arrange(false)
	travel.player.global_position = before
	await process_frame
	unload_current_scene()
	await create_timer(0.5).timeout
	quit(int(failed))
