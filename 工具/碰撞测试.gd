extends "res://工具/街上测试.gd"
## 街车、骑手、行人和玩家、自驾车之间的碰撞。用 --headless --fixed-fps 60 运行。
var travel: Travel
var flow
var p: Player
var car: DriveVehicle

func frames(n: int) -> void:
	for i in n: await physics_frame

func clear() -> void:
	for a in flow.cars+flow.riders+flow.people:
		flow._drop(a)
		a.lead = null
	flow.timer = 1e9
	flow.last = Vector2(travel.where().x,travel.where().z)

func to_world(at: Vector3) -> Vector3:
	return at-travel.origin()

# 把自驾车摆在 a 身后（或身前）gap 米，朝着同一个方向
func aim(a, gap: float, speed: float) -> void:
	var d: Vector3 = -a.basis.z.normalized()
	car.global_transform = Transform3D(Basis(Vector3.UP,atan2(-d.z,d.x)),to_world(a.position)-d*gap+Vector3.UP*0.1)
	car.condition = 100
	if car.rider: car.release()
	car.mount(p,false)
	p.set_physics_process(false)
	car.speed = speed

func walker(e: int, along: float):
	var a = flow.people[0]
	flow._dress(a,"测试",9,"遛弯")
	a.edge = e
	a.along = along
	a.offset = Vector2.ZERO
	a.trek = []
	a.rest = 0
	flow._place(a,0)
	a.show()
	return a

func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	travel = current_scene.get_node("界面").travel
	flow = travel.get_node("街上")
	p = travel.player
	car = current_scene.get_node("市区/广场皮卡")
	travel.day_night.running = false
	travel.day_night.hour = 12
	travel.arrange(true)
	p.set_physics_process(false)
	p.global_position = Vector3.ZERO
	await frames(3)
	var street = flow.cars[0]
	line_up(flow,street,18)
	p.global_position = to_world(street.position)+Vector3(0,30,0)
	await frames(3)
	clear()
	var q := line_up(flow,street,18)
	check(not q.is_empty(),"找到直路")
	street.stun = 1e9
	street.speed = 0
	await frames(2)
	# 人走不进车里
	var side: Vector3 = street.basis.x.normalized()
	p.global_position = to_world(street.position)+side*3+Vector3.UP*0.1
	p.look_to(atan2(side.x,side.z),0)
	for i in 120:
		p.step_move(1,0,0,true,1.0/60)
		await physics_frame
	var gap := absf((p.global_position-to_world(street.position)).dot(side))
	check(gap>street.wide+0.2 and gap<street.wide+0.5,"跑步撞上街车被挡住，离中线 %.2f 米" % gap)
	# 开车追尾
	aim(street,14,9)
	var spot: Vector3 = street.position
	for i in 90:
		p._ride_move(1,0,false,1.0/60)
		await physics_frame
	var room: float = car.global_position.distance_to(to_world(street.position))
	check(street.stun>0 and car.speed<1 and room>street.half+2.1,"追尾停在车后 %.2f 米" % room)
	check(car.condition<100,"追尾掉车况 %.1f" % car.condition)
	check(street.position.distance_to(spot)>0.3,"前车被顶出 %.2f 米" % street.position.distance_to(spot))
	# 撞上以后不倒车，给着油打方向也能绕开
	street.stun = 1e9
	street.speed = 0
	var stopped := car.global_position
	for i in 180:
		p._ride_move(1,-1,false,1.0/60)
		await physics_frame
	check(car.global_position.distance_to(stopped)>4,"追尾后打方向绕开，走了 %.2f 米" % car.global_position.distance_to(stopped))
	street.stun = 0.5
	await frames(60)
	check(street.speed>0,"前车缓过来接着开")
	# 开车撞行人
	clear()
	street.stun = 0
	var e: int = street.edge
	var road: Dictionary = flow.cross.entries[e]
	var a = walker(e,road.along-30)
	await frames(2)
	a.rest = 1e9
	aim(a,9,9)
	var before: float = 0
	for i in 80:
		p._ride_move(0.5,0,false,1.0/60)
		if not a.fall: before = car.speed
		else: break
		await physics_frame
	check(a.fall!=null and a.neighbor.collision_layer==0,"撞倒行人")
	check(car.speed>before*0.7 and car.speed<before*0.9 and car.condition>99,"撞人后车速 %.1f → %.1f" % [before,car.speed])
	a.rest = 0
	spot = a.position
	for i in 30: 
		p._ride_move(0,0,true,1.0/60)
		await physics_frame
	check(absf(a.rotation.x)>1.4 and a.position.distance_to(spot)>1,"倒在地上，滑出 %.2f 米" % a.position.distance_to(spot))
	check(flow.escape(a.position,a.fall)==Vector3.ZERO,"刹得住的车压不着人")
	# 故意把车挪到人身上停着，人要先挪出来再起身
	car.global_position = to_world(a.position)
	await physics_frame
	check(flow.escape(a.position,a.fall)!=Vector3.ZERO,"车压在人身上")
	var safe := true
	var crouched := false
	for i in 500:
		if not a.fall: break
		if absf(a.fall.risen()-.5)<.025:
			var hip: Vector3 = a.view.to_global(Vector3.UP*.846)
			var height: float = (hip.y-a.global_position.y)/a.scale.y
			crouched = height>.18 and height<.6 and a.limbs[3].get_child(0).rotation.x < -1
		if a.fall.risen()>0 and flow.escape(a.position,a.fall)!=Vector3.ZERO: safe = false
		await physics_frame
	check(crouched and a.view.position.is_zero_approx(),"先屈膝撑起，站稳后清除偏移")
	check(safe and overlap(a)>0,"从车底下挪出来才起身")
	spot = a.position
	check(a.fall==null and a.rotation.x==0 and a.neighbor.collision_layer==2|DriveVehicle.CROWD_MASK,"自己爬起来")
	var jump := 0.0
	var last: Vector3 = a.position
	for i in 120:
		await physics_frame
		jump = maxf(jump,a.position.distance_to(last))
		last = a.position
	check(a.position.distance_to(spot)>1 and jump<0.12,"接着走路，不闪现 %.2f %.3f" % [a.position.distance_to(spot),jump])
	# 慢慢蹭只是挡住
	clear()
	a = walker(e,road.along-30)
	a.rest = 1e9
	await frames(2)
	aim(a,4,1)
	for i in 120:
		car.speed = minf(car.speed,1.2)
		p._ride_move(0.1,0,false,1.0/60)
		await physics_frame
	check(a.fall==null and car.global_position.distance_to(to_world(a.position))>2.4,"慢车被人挡住，不撞倒")
	# 步行撞行人
	car.release()
	car.global_position += side*30
	p.global_position = to_world(a.position)+side*2+Vector3.UP*0.1
	p.look_to(atan2(side.x,side.z),0)
	for i in 90:
		p.step_move(1,0,0,false,1.0/60)
		await physics_frame
	gap = Vector2(p.global_position.x,p.global_position.z).distance_to(Vector2(to_world(a.position).x,to_world(a.position).z))
	check(gap>0.4 and gap<1,"走路撞上行人被挡住 %.2f 米" % gap)
	# 结伴的一个倒了，另一个等着
	clear()
	a = walker(e,road.along-30)
	p.global_position = to_world(a.position)+Vector3(0,30,0)
	flow._pair(a,flow.people,1)
	var mate = null
	for b in flow.people: if b.lead==a: mate = b
	await frames(3)
	flow._bumped(Vector3(6,0,2),Vector3.UP,mate)
	spot = a.position
	await frames(150)
	check(mate.fall!=null and a.position.distance_to(spot)<0.1,"同伴停下来等")
	jump = 0
	last = mate.position
	for i in 420:
		await physics_frame
		jump = maxf(jump,mate.position.distance_to(last))
		last = mate.position
	check(mate.fall==null and not mate.astray and jump<0.12 and a.position.distance_to(spot)>0.5,"起来以后跟上同伴 %.3f" % jump)
	# 骑手
	clear()
	var r = flow.riders[0]
	r.edge = e
	r.along = road.along-40
	r.offset = Vector2.ZERO
	flow._place(r,0)
	r.stun = 2
	r.show()
	await frames(2)
	aim(r,9,9)
	for i in 80:
		p._ride_move(0.5,0,false,1.0/60)
		if r.fall: break
		await physics_frame
	check(r.fall!=null,"撞倒骑车的")
	await frames(40)
	check(absf(r.rotation.z)>1.2,"车身侧倒")
	if not r.view.actor: r.view.build()
	r.view.act()
	check(r.view.actor.suit.grips.is_empty() and r.view.position.length()>1,"骑手松手离座")
	var stood := false
	var boarded := false
	car.release()
	car.global_position += side*30
	jump = 0
	last = r.position
	for i in 420:
		await physics_frame
		if r.fall:
			r.view.act()
			if r.fall.done() and absf(r.rotation.z)>1.2:
				stood = stood or (r.basis*r.view.basis).y.y>.99 and absf(r.view.actor.body.rotation.x)<.4
			if r.rotation.z==0 and r.view.position.length()>.2:
				boarded = boarded or not r.view.actor.suit.grips.is_empty()
		if i>60: jump = maxf(jump,r.position.distance_to(last))
		last = r.position
	check(stood and boarded,"先起身再扶车上座")
	check(r.view.transform==Transform3D.IDENTITY and not r.view.crash,"骑行姿势复原")
	check(jump<0.2,"骑手起身不闪现 %.3f" % jump)
	check(r.fall==null and r.rotation.z==0 and r.speed>0,"扶车接着骑")
	# 自驾车停在车道上，街车和行人都要绕开或停下
	clear()
	line_up(flow,street,28)
	street.lane = 1
	street.stun = 0
	aim(street,-13,0)
	car.release()
	# 模拟车流索引隔三步才重建，自驾车期间跨格再返回。
	var origin := car.global_position
	var parked_at := origin+travel.origin()
	flow._index()
	flow._hulls(parked_at)
	var proxy = null
	for h in flow._around(parked_at):
		if h in flow.hulls and h.position.is_equal_approx(parked_at): proxy = h
	check(proxy!=null,"找到停放车辆的替身")
	if proxy:
		var nearby: Array = flow._around(parked_at)
		flow._hulls(parked_at)
		check(is_same(nearby,flow._around(parked_at)),"停在原格复用附近车辆")
		flow._cells.clear()
		flow._near_cars.clear()
		flow._hulls(parked_at)
		check(flow._around(parked_at).count(proxy)==1,"事故撤场清索引后恢复替身")
		flow._index()
		flow._hulls(parked_at)
		car.global_position += Vector3.RIGHT*80
		flow._hulls(parked_at)
		check(not flow._around(parked_at).has(proxy) and flow._around(parked_at+Vector3.RIGHT*80).count(proxy)==1,"跨格后旧位置不留替身")
		car.global_position = origin
		flow._hulls(parked_at)
		check(flow._around(parked_at).count(proxy)==1,"回到原格只查到一次")
	var worst := INF
	p.global_position = to_world(street.position)+Vector3(0,30,0)
	flow.last = Vector2(travel.where().x,travel.where().z)
	for i in 300:
		await physics_frame
		if street.visible: worst = minf(worst,overlap(street))
	check(worst>0,"街车不穿过停着的自驾车，最近 %.2f 米" % worst)
	clear()
	a = walker(e,road.along-40)
	await frames(2)
	aim(a,-9,0)
	car.release()
	flow.last = Vector2(travel.where().x,travel.where().z)
	p.global_position = to_world(a.position)+Vector3(0,30,0)
	spot = a.position
	worst = INF
	for i in 1000:
		await physics_frame
		worst = minf(worst,overlap(a))
		if a.position.distance_to(spot)>14: break
	check(worst>0.15 and a.position.distance_to(spot)>14,"行人绕过停在人行道上的车，最近 %.2f 米" % worst)
	# 街坊
	var life = flow.neighborhood
	p.global_position = to_world(life.sites["星华广场"].origin)+Vector3.UP*20
	travel.day_night.date = travel.day_night.day_of(2026,9,7)
	travel.day_night.hour = 6.6
	await frames(3)
	clear()
	await frames(2)
	var old = life.get_node("韩姨")
	check(old.visible and old.collision_layer==2|DriveVehicle.CROWD_MASK,"街坊挡人")
	p.global_position = to_world(old.position)-old.basis.z*2.5
	worst = INF
	jump = 0
	last = old.position
	for i in 360:
		await physics_frame
		var v: Vector3 = to_world(old.position)-p.global_position
		worst = minf(worst,Vector2(v.x,v.z).length())
		jump = maxf(jump,old.position.distance_to(last))
		last = old.position
	check(worst>0.7 and jump<0.12,"街坊从玩家旁边让过去，最近 %.2f 米，步幅 %.3f" % [worst,jump])
	p.global_position += Vector3.UP*20
	old.bumped(Vector3(7,0,0),Vector3.LEFT)
	await frames(60)
	check(old.fall!=null and absf(old.body.rotation.x)>1.4 and old.collision_layer==0,"街坊倒下")
	jump = 0
	last = old.position
	for i in 900:
		await physics_frame
		jump = maxf(jump,old.position.distance_to(last))
		last = old.position
	check(old.fall==null and old.lag==Vector3.ZERO and old.body.rotation.x==0 and jump<0.12,"街坊起来追上日程 %.3f" % jump)
	unload_current_scene()
	await create_timer(0.3).timeout
	quit(int(failed))

# a 和停着的自驾车之间的空隙，负数是压在一起
func overlap(a) -> float:
	var v: Vector3 = car.global_transform.affine_inverse()*to_world(a.position)
	var f: Vector3 = car.global_basis.inverse()*(-a.basis.z.normalized())
	var box: Vector3 = car._shape.shape.size/2
	var w: float = a.wide if a.kind!="" else 0.25
	var h: float = a.half if a.kind!="" else 0.25
	return maxf(absf(v.x)-box.x-h*absf(f.x)-w*absf(f.z),absf(v.z)-box.z-h*absf(f.z)-w*absf(f.x))
