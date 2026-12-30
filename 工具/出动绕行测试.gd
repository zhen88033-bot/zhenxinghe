extends SceneTree
## 固定路网，直行堵死时可从右侧街区绕回，单独验证借道、回道和路口让行。
const Dispatch := preload("res://脚本/出动车.gd")
const Street := preload("res://脚本/街上.gd")
var errors := 0

class Driver extends Node3D:
	var siren := true
	func roll(_distance: float) -> void: pass

func where() -> Vector3: return Vector3(0,0,1000)

func check(ok: bool, label: String) -> void:
	print("通过 " if ok else "没过 ",label)
	if not ok: errors += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var net := Street.Network.new()
	net.points = PackedVector2Array([Vector2(0,60),Vector2.ZERO,Vector2(0,-60),Vector2(0,-120),Vector2(30,0),Vector2(30,-60)])
	net.edges = PackedInt32Array([0,1,1,2,2,3,1,4,4,5,5,2])
	net.widths = PackedFloat32Array([9,9,9,9,9,9])
	var flow := Street.new()
	root.add_child(flow)
	flow.set_physics_process(false)
	flow.kinds = PackedByteArray([2,2,2,2,2,2])
	flow.levels = PackedVector2Array()
	flow.levels.resize(6)
	flow.setup_network(net)
	var c := Dispatch.new()
	c.flow = flow
	c.ride = flow.new_actor()
	flow.add_child(c.ride)
	c.ride.half = 4.1
	c.ride.wide = 1.22
	c.trip = "去"
	c.state = "走"
	c._goal = [4,30.0]
	var r := c._trace([0,10.0],c._goal,PackedInt32Array([0,2,4]),140)
	c._routes[c.trip] = r
	c.at = r.stop+8
	c._pose(c.ride.half)
	var block := flow.new_actor()
	flow.add_child(block)
	block.position = c.ride.position+Vector3.FORWARD*20
	var pass_by := c._passing(r,0,[block],Vector3.INF)
	check(pass_by<0,"消防车在空旷直路提前借道")
	var incoming := flow.new_actor()
	flow.add_child(incoming)
	incoming.rotation.y = PI
	incoming.speed = 12
	incoming.position = c.ride.position+Vector3(-4.5,0,-38)
	check(c._passing(r,0,[block,incoming],Vector3.INF)==0,"迎面来车时禁止借道")
	check(c._passing(r,0,[block],incoming.position+Vector3.BACK*20)==0,"借道方向有人时等待")
	c._shift = pass_by
	c.ride.position.x += pass_by
	check(c._passing(r,0,[block],Vector3.INF)==pass_by,"未越过堵车前保持借道")
	block.position.z = c.ride.position.z+11
	check(c._passing(r,0,[block],Vector3.INF)==0,"车尾通过后回到原车道")
	c._shift = 0
	c._pose(c.ride.half)
	var start := c.ride.position
	block.edge = 2
	check(not c._divert(r,0,[block]),"一辆慢车不触发整段改道")
	block.held_up = true
	var changed := c._divert(r,0,[block])
	var route: Dictionary = c._routes[c.trip]
	check(changed and 2 not in route.edges and 6 in route.edges,"事故堵死下一段时从支路绕行")
	c._pose(c.ride.half)
	check(start.distance_to(c.ride.position)<.05 and c.place(route,route.goal).distance_to(c.place(r,r.goal))<.05,"改道保留车位和目的地")
	flow.louds.append(c.ride)
	c.ride.speed = 12
	block.rotation.y = -PI/2
	block.position = c.ride.position+Vector3(-7,0,-12)
	check(absf(flow._give_way(block,{},[]))<4,"横向车流在冲突点前刹车")
	block.position.y += 6
	check(flow._give_way(block,{},[])==INF,"高架上下互不干扰")
	# 按真实物理步开过一辆抛锚车，再验证未登记到车流的行人也能拦停。
	c.num = "120"
	c.car = Driver.new()
	c.ride.add_child(c.car)
	c.life = Dispatch.Host.new()
	c.life.world = self
	c._routes[c.trip] = r
	c.at = r.stop+8
	c._pose(c.ride.half)
	c._fit_body()
	c.ride.speed = 10
	block.edge = 0
	block.position = start+Vector3.FORWARD*20
	block.rotation = Vector3.ZERO
	flow.guests.append(block)
	flow._index()
	var safe := true
	for tick in 540:
		c._step(r,1.0/60)
		var delta := block.position-c.ride.position
		if absf(delta.x)<block.wide+c.ride.wide and absf(delta.z)<block.half+c.ride.half: safe = false
	check(safe and c.ride.position.z<block.position.z-10 and is_zero_approx(c._shift),"逐帧绕开故障车并回道，全程车身不重叠")
	var person := Node3D.new()
	flow.add_child(person)
	Street.Neighbor.street_body(person)
	var solid: StaticBody3D = person.get_child(0)
	person.reparent(c.ride,false)
	check(not solid.collision_layer,"上车后撤掉行人碰撞")
	person.reparent(flow,false)
	check(bool(solid.collision_layer & DriveVehicle.CROWD_MASK),"下车后恢复行人碰撞")
	person.position = c.ride.position+Vector3.FORWARD*14
	await physics_frame
	await physics_frame
	for tick in 420: c._step(r,1.0/60)
	check(c.ride.speed<.1 and c.ride.position.z-person.position.z>c.ride.half,"堵住七秒仍不穿过未登记行人，车速 %.2f，车头距离 %.2f"%[c.ride.speed,c.ride.position.z-person.position.z-c.ride.half])
	person.hide()
	check(not solid.collision_layer,"行人离场不留下隐形墙")
	await physics_frame
	for tick in 120: c._step(r,1.0/60)
	check(c.ride.speed>2,"行人离开后重新起步")
	c.free()
	# 本测试未调用完整城市 setup，释放尚未挂进场景树的配套节点。
	flow.neighborhood.road.free()
	flow.neighborhood.free()
	flow.buses.stops.free()
	flow.buses.still.free()
	flow.buses._hum.free()
	flow.buses._bell.free()
	flow.buses.free()
	flow.streets.free()
	flow.free()
	quit(1 if errors else 0)
