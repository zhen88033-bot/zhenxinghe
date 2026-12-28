extends SceneTree
## 主场景实际铁路入口、车票、站台、车厢和行驶双向验证。
const Rail := preload("res://脚本/铁路系统.gd")
var failed := false
var hud
var world: Travel
var p: Player
var rail
var passed := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, words: String) -> void:
	print(words," ",ok)
	if ok: passed += 1
	else:
		failed = true
		push_error(words)
func frames(n: int) -> void:
	for i in n: await physics_frame
func halt() -> void:
	p.touch_keys.clear()
	await frames(5)
func walk(at: Callable, seconds := 12.0, tolerance := .17) -> bool:
	for i in int(seconds*60):
		var v: Vector3 = at.call()-p.global_position
		v.y = 0
		if v.length()<tolerance:
			await halt()
			return true
		p.look_to(atan2(-v.x,-v.z),0)
		p.touch_keys[KEY_W] = minf(1,v.length()*3+.25)
		await physics_frame
	await halt()
	print("  没走到: ",world.city.to_local(p.global_position)," 目标 ",world.city.to_local(at.call()))
	return false
func station_at(s, at: Vector3) -> Callable: return func() -> Vector3: return s.to_global(at)
func place(at: Vector3) -> void:
	p.global_position = at
	p.velocity = Vector3.ZERO
	await frames(10)
func use_near(owner: Node3D, at: Vector3, matching: String) -> bool:
	for child in owner.get_children():
		if child.has_method("prompt") and child.has_method("use") and child.prompt().contains(matching):
			if child.global_position.distance_to(at)<2.5:
				child.use()
				return true
	return false
func journey(index: int, track: int) -> void:
	var s = rail.stations[index]
	var train = rail.trains[track]
	var traveler = rail.traveler_journeys[track]
	var human_id: int = traveler.identity
	train.dwell = 1000.0
	await place(s.to_global(s.kiosks[track]+Vector3(0,.14,1.05)))
	var before: int = p.life.data.cash
	check(use_near(s,p.global_position,"购买"),"使用真实售票机")
	check(rail.ticket().get("state")=="paid" and p.life.data.cash==before-rail.FARES[track],"车票、对应车次和扣款")
	check(not rail.buy(index,track),"禁止重复购买")
	check(not rail.check_ticket(index),"远程检票拒绝")
	var x := -1.3
	await place(s.to_global(s.gate+Vector3(x,.15,1.05)))
	check(use_near(s,p.global_position,"刷票检票"),"使用检票机")
	check(rail.ticket().get("state")=="checked","票据验证通过")
	# 实际步行从候车厅跨天桥，沿站台梯走下，不瞬移。
	var start: float = -s.depth+11.8
	check(await walk(station_at(s,Vector3(0,0,start+1.0)),15.0),"步行到天桥楼梯")
	var crossed := await walk(station_at(s,Vector3(0,5.05,s.platform_center.z)),28.0,.40)
	check(crossed,"步行跨线天桥")
	if not crossed: return
	print("  天桥实际高度 ",p.global_position.y)
	check(absf(p.global_position.y-5.05)<.35,"身体实际站在天桥上")
	if absf(p.global_position.y-5.05)>.35: return
	check(await walk(station_at(s.platform,Vector3(13.3,.9,0)),22.0,.4),"步行沿另一端下楼梯")
	check(absf(p.global_position.y-.90)<.18,"身体落到实际站台")
	if absf(p.global_position.y-.90)>.18: return
	check(await walk(station_at(s.platform,Vector3(13.5,.9,1.1)),5.0,.18),"走到站台侧通道")
	check(await walk(station_at(s.platform,Vector3(-5.4,.9,1.1)),18.0,.20),"站台侧通道行走")
	check(await walk(station_at(s.platform,Vector3(-5.4,.9,0)),5.0,.15),"站台上自由行走到车门")
	var door_side := -1.0 if track==0 else 1.0
	check(await walk(station_at(train.passenger_car,Vector3(-5.4,.54,door_side*.62)),10.0,.2),"真实穿过敞开的列车门")
	check(rail.aboard==train and not p.locked and train.inside(p.global_position),"真实登车且不锁玩家")
	if rail.aboard!=train: return
	check(traveler.person.get_instance_id()==human_id and traveler.person.get_parent()==train.passenger_car and traveler.crossings==1,"实际候车NPC步行登同一车，不消失")
	check(await walk(station_at(train.passenger_car,Vector3(-5.4,.54,0)),6.0,.13),"门厅转入中央过道")
	check(await walk(station_at(train.passenger_car,Vector3(2.2,.54,0)),12.0,.13),"车厢内自由步行")
	check(use_near(train.passenger_car,p.global_position,"坐下") and rail.seated_at!=null and p.held,"真实座位坐下")
	p.touch_keys[KEY_W] = 1.0
	await frames(8)
	await halt()
	check(rail.seated_at==null and not p.held and rail.aboard==train,"方向键随时起身")
	check(rail.safe_saved_position() is Vector3,"车内安全保存位置")
	train.dwell = .01
	await frames(70)
	check(train.station==-1 and train.speed>0 and not train.doors_open,"车门关闭后沿轨道发车")
	var travel_start: Vector3 = world.city.to_local(p.global_position)
	# 加速测试时钟，不改车的坐标；调用与真实游戏相同的运动和携带逻辑。
	rail.set_physics_process(false)
	p.set_physics_process(false)
	var steps := 0
	while train.station<0 and steps<2500:
		rail._physics_process(.2)
		steps += 1
		if steps%10==0: await physics_frame
	rail.set_physics_process(true)
	p.set_physics_process(true)
	await frames(8)
	check(train.station==1-index and train.doors_open and train.speed==0,"到达对端实体站台并开门")
	check(rail.ticket().state=="used","抵达终点即核销，防止已乘票退费")
	check(world.city.to_local(p.global_position).distance_to(travel_start)>8000 and rail.aboard==train and not p.locked,"同世界移动逾八公里、玩家仍在车厢")
	check(traveler.person.get_instance_id()==human_id and traveler.departed and traveler.ridden_meters>8000,"同一NPC实际随车跨站超过8km")
	train.dwell = 1000.0
	check(await walk(station_at(train.passenger_car,Vector3(-5.4,.54,0)),16.0,.2),"走回门口")
	check(await walk(station_at(rail.stations[1-index].platform,Vector3(-5.4,.9,0)),10.0,.2),"真实步行下车返回站台")
	check(rail.aboard==null and rail.ticket().state=="used" and rail.safe_saved_position()==null,"行程完结、恢复自由")
	var exit_station = rail.stations[1-index]
	check(await walk(station_at(exit_station.platform,Vector3(-5.4,.9,1.1)),5.0,.18),"下车后步行至出站侧通道")
	check(await walk(station_at(exit_station.platform,Vector3(13.5,.9,1.1)),18.0,.20),"出站侧通道沿站台步行")
	check(await walk(station_at(exit_station.platform,Vector3(13.5,.9,0)),5.0,.15),"到出站坡道口")
	var upper := await walk(station_at(exit_station.platform,Vector3(0,5.05,0)),16.0,.30)
	check(upper and absf(p.global_position.y-5.05)<.35,"反向步行上天桥")
	if not upper: return
	check(await walk(station_at(exit_station,exit_station.gate+Vector3(0,.10,1.5)),35.0,.30) and absf(p.global_position.y-.08)<.20,"沿实际天桥回到对端候车厅")
	# 玩家让开门厅，NPC 自主继续完成站台和天桥步行（同一真实逻辑加速测试）。
	await walk(station_at(exit_station,exit_station.gate+Vector3(3.3,.10,2.5)),8.0,.20)
	var waiting_player := world.city.to_local(p.global_position)
	rail.set_physics_process(false)
	p.set_physics_process(false)
	for i in 1000:
		if traveler.stage=="已到站厅": break
		rail._physics_process(.1)
		if i%8==0: await physics_frame
	rail.set_physics_process(true)
	p.set_physics_process(true)
	await frames(6)
	check(traveler.stage=="已到站厅" and traveler.person.get_parent()==exit_station and traveler.crossings==2 and traveler.person.get_instance_id()==human_id,"同一NPC实际下车、走过桥回到另一站大厅")
	check(world.city.to_local(p.global_position).distance_to(waiting_player)<.12,"NPC同行不挤走玩家")
	print("NPC 跨站 ",traveler.ridden_meters,"m，状态 ",traveler.stage,"，同一对象 ",human_id)
func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await frames(8)
	hud = current_scene.get_node("界面")
	world = hud.travel
	p = world.player
	rail = hud.transport.railway
	world.day_night.running = false
	world.day_night.hour = 11.0
	world.arrange(true)
	p.life.data.enabled = true
	p.life.data.cash = 100
	await frames(15)
	check(rail.stations.size()==2 and rail.trains.size()==2,"双站双列车实际主场景加载")
	check(rail.is_in_group("passenger_transit") and Rail.valid_ticket({}) and not Rail.valid_ticket({origin=8}),"安全存档接口与票账校验")
	for train in rail.trains:
		check(train.route.stops.size()==2 and train.route.stops[1]-train.route.stops[0]>8000,"精确轨道路网长度")
		train.dwell = 1000
	await place(world.city.to_global(hud.transport.WEST+Vector3.UP*.2))
	var before := world.city.to_local(p.global_position)
	hud.transport.open()
	var clicked := false
	for b in hud.transport.list.get_children():
		if b is Button and b.text.contains("步行前往实体售票厅"):
			b.pressed.emit()
			clicked = true
			break
	check(clicked and not hud.transport.riding and not p.locked and hud.atlas.target.is_finite() and world.city.to_local(p.global_position).distance_to(before)<.10,"O 出行铁路只导航，不锁人、不瞬移")
	var shops = world.city.get_node_or_null("星华商业街")
	if not shops: shops = hud.shops
	if shops:
		var money: int = p.life.data.cash
		var reply: String = shops.transact("乘车")
		check(reply.contains("导航") and p.life.data.cash==money and p.global_position.distance_to(world.city.to_global(before))<.1,"老铁路服务只导航，不扣款不瞬移")
	var distant_before := world.city.to_local(p.global_position)
	rail.trains[1].dwell=.01
	rail._physics_process(.2)
	check(world.city.to_local(p.global_position).distance_to(distant_before)<.1 and rail.aboard==null,"没在车上的玩家不跟随")
	# 恢复返程车到实际东站（仅测试布置）。
	var other = rail.trains[1]
	other.station=1
	other.distance=other.route.stops[1]
	other.dwell=1000
	other.place()
	other.set_doors(true)
	await journey(0,0)
	if rail.ticket().get("state")=="used": await journey(1,1)
	print("铁路专项通过 ",passed," 项，失败 ",failed)
	quit(1 if failed else 0)