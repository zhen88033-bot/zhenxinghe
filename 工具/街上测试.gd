extends SceneTree
const Riding := preload("res://脚本/骑行造型.gd")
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
	for pool in [flow.cars,flow.riders,flow.people]:
		var count := 0
		var moving := 0
		for a in pool:
			if not a.visible: continue
			count += 1
			var before: Vector3 = a.position
			for i in 4: flow._advance(a,0.1,flow.world.where()+Vector3.UP*50)
			if a.visible and a.position.distance_to(before) > 0.05: moving += 1
		# 村里没有骑车上路的也算正常。
		if pool==flow.riders and count==0 and label=="星兜沟": continue
		check(count >= 2 and moving >= 2,label+(" 行人" if pool[0].foot else " 骑车的" if pool==flow.riders else " 车辆")+" %d/%d" % [moving,count])
	for i in 400:
		flow._physics_process(0.05)
		for car in flow.cars+flow.riders:
			if car.visible and not flow._allowed(car.edge,false):
				check(false,"禁止逆行")
				return
	for car in flow.cars:
		if not car.visible or not car.turn.is_empty(): continue
		car.speed = 0
		car.waited = 0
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

# 找一条够长、尽头有红绿灯的宽路，把车摆在离停止线 gap 米的地方。
func line_up(flow, car, gap: float) -> Dictionary:
	for a in flow.cars+flow.riders+flow.people: flow._drop(a)
	var best := INF
	var e := -1
	for i in flow.net.edges.size():
		if flow.net.widths[i>>1]<11 or not flow._allowed(i,false) or not flow._fits(car,i): continue
		var dist: float = flow._start(i^1).distance_to(flow.streets.base)
		if dist>=best or flow.signal_phase(i)<0 or flow.cross.entries[i].along<30: continue
		best = dist
		e = i
	if e<0: return {}
	var q: Dictionary = flow.cross.entries[e]
	car.edge = e
	car.lane = 1
	car.plan = {}
	car.waited = 0
	car.cooldown = 0
	car.along = q.along-car.half-gap
	car.speed = 9
	car.offset = Vector2.ZERO
	flow._place(car,0)
	car.show()
	return q

func intersections(flow) -> void:
	var car = flow.cars[0]
	var q := line_up(flow,car,12)
	check(not q.is_empty(),"找到宽路信号灯")
	if q.is_empty(): return
	var e: int = car.edge
	var outside: Vector3 = car.position+Vector3.UP*100
	flow._index()
	var at: Vector3 = car.position
	var nearby: Array = flow._around(at)
	flow._index()
	check(is_same(nearby,flow._around(at)),"人车没换格时复用附近车辆")
	car.position.x += 80
	flow._index()
	check(not flow._around(at).has(car) and flow._around(car.position).count(car)==1,"街车跨格更新附近车辆")
	car.position = at
	flow._index()
	check(flow._around(at).count(car)==1,"街车返回原格不重复")
	flow.cross.set_green(q.j,1-q.arm.group)
	check(flow.signal_phase(e)==2,"另一条路放行时这边是红灯")
	check(flow.stop_distance(car.position,-car.basis.z,5)<10,"乘车视角同向红灯")
	for i in 180:
		flow._index()
		flow._advance(car,1.0/60,outside)
	var gap: float = q.along-car.along-car.half
	check(car.edge==e and gap>0 and gap<1 and car.speed<0.1,"红灯停在停止线后 %.2f 米" % gap)
	flow.cross.set_green(q.j,q.arm.group)
	for i in 20: flow._advance(car,0.02,outside)
	check(car.speed>0,"绿灯起步")
	var crossed := false
	for i in 900:
		flow._index()
		flow._advance(car,1.0/60,outside)
		if not car.turn.is_empty(): crossed = true
		if crossed and car.turn.is_empty(): break
	check(crossed and car.turn.is_empty() and car.edge!=e,"沿弯道走出路口")
	q = line_up(flow,car,flow.cross.entries[e].along-car.half*2-1)
	var blocker = flow.cars[1]
	blocker.edge = car.edge
	blocker.lane = 1
	blocker.speed = 0
	blocker.position = car.position-car.basis.z*9
	car.pace = 1.0  # 车速各有快慢，固定下来才知道多近该变道
	blocker.show()
	var sides := [flow.cars[2],flow.cars[3]]
	for k in 2:
		sides[k].edge = car.edge
		sides[k].lane = k*2
		sides[k].rotation = car.rotation
		sides[k].position = car.position+car.basis.x*3.2*(k*2-1)
		sides[k].show()
	flow._index()
	flow._advance(car,0.1,outside)
	check(car.lane==1,"两侧有车不变道")
	for a in sides: a.hide()
	flow._index()
	flow._advance(car,0.1,outside)
	check(car.lane!=1 and car.cooldown>0,"宽路检查空隙后变道")

# 车流里混着面包车和骑手，公交按线路跑；长车停线时车头不越线；结伴的行人贴着同伴走。
func variety(flow) -> void:
	var kinds := {}
	for a in flow.cars+flow.riders: kinds[a.kind] = true
	for b in flow.buses.live: kinds["bus"] = true
	check(kinds.has("van") and kinds.has("bus") and kinds.has("rider"),"车型齐全 %s" % [kinds.keys()])
	# 公交按线路开，停线、让行在 公交车流测试.gd 里查；这里拿货车试长车
	var bus = null
	for a in flow.cars:
		if a.kind == "van" and a.half>2.7 and not bus: bus = a
	var q := line_up(flow,bus,14)
	if not q.is_empty():
		var initial: float = bus.phase
		flow._place(bus,bus.radius)
		check(is_equal_approx(bus.phase,fposmod(initial+1.0,TAU)),"长车轮毂按路程转动")
		flow.cross.set_green(q.j,1-q.arm.group)
		for i in 240: flow._advance(bus,1.0/60,bus.position+Vector3.UP*100)
		check(bus.turn.is_empty() and bus.along+bus.half<q.along and bus.speed<0.1,"长车车头停在线前")
		bus.hide()
	var turned: float = flow.riders[1].limbs[0].get_meta("turn")
	Riding.pedal(flow.riders[1].limbs,0.5)
	check(flow.riders[1].limbs[0].get_meta("turn")!=turned,"自行车蹬得动")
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

func student_models(flow) -> void:
	var a = flow.people[0]
	for seed_id in [24001,16002,3,24001]:
		flow._dress(a,"测试路人%d"%seed_id,seed_id,"上学")
		a.show()
		var view = a.get_node("人群底模")
		view.build()
		var person = view.actor
		check(person.find_children("*","Skeleton3D",true,false).size() == 1,"人群底模")
		if seed_id == 3:
			check(not person.look.is_empty(),"换回成年路人")
			continue
		var style := "双马尾" if seed_id == 24001 else "长直发"
		check(not person.male and person.style == style,style+"路人")
		a.speed = 1.2
		var ground: float = a.position.y
		var last_leg: Transform3D = a.limbs[1].transform
		a.walk(.25)
		check(a.limbs[1].transform==last_leg and is_equal_approx(a.position.y,ground-a.drop) and a.drop>0,style+"先更新脚步高度")
		a.umbrella.show()
		view._process(0)
		check(a.stride<0 and person.legs[0].transform == a.limbs[1].transform and person.hands[0].position.is_equal_approx(Vector3(-.226,.96,-.32)),style+"走路撑伞")
		a.position.y = ground
		a.rest = 1
		a.speed = 0
		a.walk(0)
		view.act()
		check(is_equal_approx(a.limbs[2].rotation.x,1.25) and a.drop==0,style+"停下抬手")
		a.rest = 0
		check(a.neighbor.collision_layer != 0 and a.neighbor.prompt().contains("上学"),style+"可以交谈")

func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var travel: Travel = current_scene.get_node("界面").travel
	var flow = travel.get_node("街上")
	travel.day_night.hour = 12
	sample(flow,"星兜沟")
	var before := travel.where()
	travel.arrange(true)
	travel.player.global_position = Vector3.ZERO
	sample(flow,"星华广场")
	check(flow.global_position.is_equal_approx(-travel.origin()),"浮动原点")
	var ids := {}
	var met = null
	for a in flow.people:
		if not a.visible: continue
		var n = a.neighbor
		check(n.title!="" and n.activity!="" and n.collision_layer==2|DriveVehicle.CROWD_MASK and not ids.has(n.identity),"路人 "+n.prompt())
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
	student_models(flow)
	travel.arrange(false)
	travel.player.global_position = before
	await process_frame
	unload_current_scene()
	await create_timer(0.5).timeout
	quit(int(failed))
