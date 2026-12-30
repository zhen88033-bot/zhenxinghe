extends "res://工具/报警测试.gd"
## 打 122 的事和路口的交警：真按键拨号，自己摆三角牌、推车、站到路口当中指挥；交警真开车来、真下车办事。
##   DREAM_TEST=1 APPDATA=.godot/test/… godot --headless --fixed-fps 60 --script res://工具/交通应急测试.gd [-- 只跑哪几段]
## 段名：剐蹭 绕行 抛锚 灯坏 追尾 逃逸 实体 让路 站岗 红灯 不停 趴窝 收拾。每段互不相干。
const Junctions := preload("res://脚本/路口.gd")
var flow
var whole := false

func _initialize() -> void:
	sections = ["剐蹭","绕行","抛锚","灯坏","追尾","逃逸","实体","让路","站岗","红灯","不停","趴窝","收拾"]
	super()

## 车从四百米外开过来要半分钟，只有「剐蹭」跑全程，别的段落放到跟前再开
func arrive(num: String) -> bool:
	if e.teams.has(num) and whole==false:
		var c = e.teams[num].car
		c.at = maxf(c.at,c._routes["去"].goal-45)
		# 快进时车身和里程必须一起变，不能让碰撞检测扫过跳过的几百米。
		c._pose(c.ride.half)
		c.ride.reset_physics_interpolation()
	return await super(num)

func state() -> String:
	var m = e.teams.get("122")
	if not m: return "没有队伍"
	return "%s %.0f 秒，人 %s，车后 %s，推了 %s"%[m.stage,m.t,m.crew.map(func(w): return [w.at.snapped(Vector3.ONE*0.1),snappedf(w.stuck,0.1)]),e.road._rear(e.event).snapped(Vector3.ONE*0.1) if e.event and e.event.cars else "",e.event.aside if e.event else ""]

## 站到大路口边上
func by_junction() -> void:
	flow = travel.get_node("街上")
	p.global_position = travel.city.get_node("进城的地方").global_position+Vector3(-300,1,0)
	await frames(40)
	var best = null
	for j in flow.streets.crossings: if j.arms.size()>3 and (best==null or j.center.distance_to(e.flat(e.here()))<best.center.distance_to(e.flat(e.here()))): best = j
	var q: Vector2 = best.corners[2].walk[6]
	q += best.center.direction_to(q)*18
	await stand(Vector3(q.x,best.y,q.y))

func at_world(v: Vector3) -> Vector3: return v-travel.origin()

func road_event(kind: String) -> bool:
	flow = travel.get_node("街上")
	e.post.on = false
	e.post.reset()
	var ok: bool = e.happen(kind)
	check(ok,"附近出了事："+kind)
	if ok: print("    离我 %.0f 米"%e.far(e.event.at,e.here()))
	return ok

func stand(v: Vector3) -> void:   # 村庄坐标
	p.velocity = Vector3.ZERO
	p.global_position = at_world(v)+Vector3.UP*0.3
	await frames(20)

func _三角牌() -> void:
	var v = e.event
	var rear = v.cars[-1]
	await use(v.props.filter(func(n): return n is StaticBody3D)[0],"后备箱",at_world(rear.position+rear.basis.z*(rear.half+1.7)+Vector3.UP*0.1))
	check(v.board=="手里","三角牌拿在手里")
	await frames(3)
	check(e.road._hand.visible and v.lane.ring.visible,"手里看得见，地上有圈")
	var ring: Vector3 = v.lane.ring.position
	await use(v.lane.drop,"地上的圈",at_world(ring+Basis(Vector3.UP,v.yaw)*Vector3(0,0.1,1.4)))
	check(v.board=="摆好" and is_instance_valid(v.lane.sign),"三角牌摆好，离车尾 %.0f 米"%e.far(ring,rear.position))

func _drive_by(seconds: float) -> int:
	# 事故后头的车能不能绕过去
	var v = e.event
	var behind := {}
	var past := {}
	var hit := 0
	for i in int(seconds*60):
		await physics_frame
		if i%6: continue
		for a in flow.cars:
			if not a.visible or a.edge!=v.lane.e or a in v.cars: continue
			if a.along<v.lane.along-8: behind[a] = true
			elif behind.has(a) and a.along>v.lane.along+6: past[a] = true
			for c in v.cars:
				var d: Vector3 = c.global_basis.inverse()*(a.global_position-c.global_position)
				if absf(d.x)<a.wide+c.wide-0.25 and absf(d.z)<a.half+c.half-0.3: hit += 1
	check(hit==0,"绕行的车没压着事故车 %d"%hit)
	return past.size()

## 不摆三角牌：在事故车后头放几辆街车，看它们绕不绕得出去
func _绕行() -> void:
	if not await road_event("剐蹭"): return
	var v = e.event
	for o in flow.cars+flow.riders: if not o.held_up: flow._drop(o)
	var list := []
	for i in 3:
		var a = flow.cars.filter(func(q): return not q.held_up and not q in list)[0]
		a.lane = v.lane.lane
		a.stun = 0
		a.cooldown = 0
		e.road._put(a,v.lane.e,maxf(6,v.lane.along-20-i*12),v.lane.side,0)
		a.speed = 9
		a.show()
		list.append(a)
	var out := {}
	var hit := 0
	for i in 60*45:
		await physics_frame
		for a in list:
			if not a.visible or a.edge!=v.lane.e or a.along>v.lane.along+6: out[a] = true
			elif i%6==0: for c in v.cars:
				var d: Vector3 = c.global_basis.inverse()*(a.global_position-c.global_position)
				if absf(d.x)<a.wide+c.wide-0.1 and absf(d.z)<a.half+c.half-0.1: hit += 1
		if out.size()==3: break
	check(out.size()==3,"没摆三角牌，后头三辆也绕出去了 %d"%out.size())
	check(hit==0,"没蹭着事故车 %d"%hit)

func _剐蹭() -> void:
	whole = true
	if not await road_event("剐蹭"): return
	var v = e.event
	check(v.cars.size()==2 and v.cars.all(func(a): return a.visible and a.held_up),"两辆车停在道上")
	for who in ["甲","乙"]:
		await use(v.folk[who].spot,who,at_world(v.folk[who].at-flow_right(v)*-1.5+Vector3.UP*0.2))
	check(v.heard.size()==2,"两位司机都问了")
	await _三角牌()
	await stand(e.road._kerb(v,v.lane.along-8,1.6))
	print("    绕过去 %d 辆"%await _drive_by(30))
	await phone("122")
	await answer(KEY_1)
	await answer(KEY_1)
	await answer(KEY_1)
	if not await arrive("122"): return
	var m = e.teams["122"]
	check(m.car.car.find_children("*","Label3D",true,false).any(func(l): return l.text=="交 警"),"车门上写着交警")
	check(await until(func(): return m.stage=="勘查",40),"交警到位，等了 %.0f 秒"%m.t)
	await frames(30)
	var lead = m.crew[0]
	await use(lead.spot,"交警",at_world(lead.at+flow_right(v)*1.4+Vector3.UP*0.2))
	check(m.told,"说了看见的")
	check(await until(func(): return v.over,15),"划了责任")
	whole = false
	check(await until(func(): return v.cars.all(func(a): return not a.held_up),30),"两辆车开走了")
	await frames(300)
	check(v.cars.any(func(a): return not a.visible or a.speed>1 or e.far(a.position,v.at)>8),"真的动了")
	check(not is_instance_valid(v.lane.get("sign")) and not v.lane.has("block"),"三角牌收了")
	check(await until(func(): return m.stage=="收队",40),"收队")
	p.global_position += Vector3(260,0,0)
	check(await until(func(): return e.teams.is_empty() and e.event==null,60),"都收拾干净")

func flow_right(v) -> Vector3:
	var r: Vector2 = flow.right(v.lane.e)
	return Vector3(r.x,0,r.y)

func _抛锚() -> void:
	if not await road_event("抛锚"): return
	var v = e.event
	await _三角牌()
	# 先自己推一段，再撒手，再等交警来一起推
	var trunk = v.props.filter(func(n): return n is StaticBody3D)[0]
	var car = v.cars[0]
	await use(trunk,"车尾",at_world(car.position+car.basis.z*(car.half+1.5)+Vector3.UP*0.1))
	check(v.pushing,"搭上手了")
	p.look_to(car.global_rotation.y,-0.2)
	p.touch_keys[KEY_W] = 1.0
	check(await until(func(): return v.aside>0.25,60),"推着往前走，推了 %.0f%%"%(v.aside*100))
	p.touch_keys.clear()
	p.touch_keys[KEY_S] = 1.0
	await until(func(): return not v.pushing,20)
	p.touch_keys.clear()
	var was: float = v.aside
	check(not v.pushing,"走开就松手")
	await frames(60)
	check(v.aside==was,"没人推就不动")
	await stand(e.road._kerb(v,v.lane.along-6,1.6))
	await phone("122")
	await answer(KEY_2)
	await answer(KEY_1)
	await answer(KEY_2)
	if not await arrive("122"): return
	var m = e.teams["122"]
	check(await until(func(): return v.aside>=1,90),"交警帮着推到路边　"+state())
	var half: float = flow.net.widths[v.lane.e>>1]/2
	check(car.offset.length()+car.wide<half and car.offset.length()+car.wide>half-0.6,"贴着路沿停，离路沿 %.2f 米"%(half-car.offset.length()-car.wide))
	check(await until(func(): return m.stage=="收队",40),"收队")
	p.global_position += Vector3(260,0,0)
	check(await until(func(): return e.teams.is_empty() and e.event==null,60) and not car.held_up,"都收拾干净")

func _灯坏() -> void:
	await by_junction()
	if not await road_event("灯坏"): return
	var v = e.event
	var j = v.j
	await frames(90)
	var heads: Array = flow.streets.heads.filter(func(q): return q.j==j)
	check(heads.size()>0 and heads.all(func(q): return q.phase==9),"%d 盏灯都只闪黄"%heads.size())
	var ring: Vector3 = v.lane.ring.position
	await use(v.lane.drop,"路口当中",at_world(ring+Vector3(1.3,0.1,0)))
	check(v.pushing and p.full!="","站上去指挥")
	await stand(ring)
	for turn in 4:
		var arm = j.arms.filter(func(a): return a.group==turn%2)[0]
		p.look_to(atan2(-arm.axis.x,-arm.axis.y),-0.05)
		await frames(3)
		if j.hand!=turn%2: await tap(KEY_E)
		check(j.hand==turn%2,"放行面朝的那条路")
		check(flow.cross.light(j,1-turn%2)[0]!=0,"另一条拦着")
		await frames(60*14)
	check(v.passed.size()>0,"放过去 %d 辆"%v.passed.size())
	check(e.far(e.here(),ring)<2,"站着没让车挤走，挪了 %.1f 米"%e.far(e.here(),ring))
	await phone("122")
	await answer(KEY_3)
	await answer(KEY_1)
	await answer(KEY_3)
	if not await arrive("122"): return
	var m = e.teams["122"]
	check(await until(func(): return m.stage=="指挥",60),"交警接手")
	check(not v.pushing and p.full=="","换你下来")
	await stand(v.at+Vector3(v.lane.look.x,0,v.lane.look.y)*-2)
	var hands := {}
	check(await until(func():
		hands[j.hand] = true
		return not j.fault,120),"灯修好了")
	check(hands.has(0) and hands.has(1),"两边轮着放行")
	await frames(70)
	check(heads.all(func(q): return q.phase!=9),"灯又亮了")
	check(await until(func(): return m.stage=="收队",40),"收队")

## 开一辆借来的车，摆在某条街车后头
func _car() -> DriveVehicle:
	flow = travel.get_node("街上")
	var car: DriveVehicle = load("res://脚本/街车驾驶.gd").of("轿车")
	travel.city.add_child(car)
	car.set_terrain.callv(travel.terrain)
	return car

func _ram() -> DriveVehicle:
	e.post.on = false
	e.post.reset()
	e.road.watch = true
	var car := _car()
	# 借找事故地点的办法找条直路，前头停一辆街车
	if not e.happen("抛锚"): return null
	var v = e.event
	var lane: Dictionary = v.lane.duplicate()
	var a = v.cars[0]
	e._clear_event()
	for o in flow.cars+flow.riders: flow._drop(o)
	a.lane = lane.lane
	a.stun = 6.0
	e.road._put(a,lane.e,lane.along,lane.side,0)
	a.show()
	car.global_transform = Transform3D(Basis(Vector3.UP,a.rotation.y+PI/2),at_world(a.position+a.basis.z*22+Vector3.UP*0.1))
	car.mount(p,false)
	await frames(5)
	car.speed = 13
	p.touch_keys[KEY_W] = 1.0
	await until(func(): return e.event!=null,6)
	p.touch_keys.clear()
	check(e.event!=null and e.event.kind=="追尾","追了尾，对方停下来了")
	return car

func _追尾() -> void:
	var car := await _ram()
	if not car or not e.event: return
	var v = e.event
	await until(func(): return absf(car.speed)<0.2,5)
	await tap(KEY_E)
	check(p.riding==null,"下车")
	await frames(420)
	var cash: int = p.life.data.cash
	var w = v.folk["乙"]
	await use(w.spot,"对方司机",at_world(w.at+flow_right(v)*1.4+Vector3.UP*0.2))
	check(v.asked and p.life.data.cash==cash,"先说条件，没扣钱")
	await phone("122")
	await answer(KEY_1)
	await answer(KEY_1)
	await answer(KEY_1)
	if not await arrive("122"): return
	var m = e.teams["122"]
	check(await until(func(): return v.over,80),"交警断完了")
	check(p.life.data.cash==cash-e.road.COVER,"自己出 ¥%d"%(cash-p.life.data.cash))
	check(await until(func(): return not v.cars[0].held_up,30),"对方开走了")
	car.queue_free()
	# 再撞一回，这次私了
	e.reset()
	car = await _ram()
	if not e.event: return
	v = e.event
	await until(func(): return absf(car.speed)<0.2,5)
	await tap(KEY_E)
	await frames(420)
	cash = p.life.data.cash
	w = v.folk["乙"]
	await use(w.spot,"对方司机",at_world(w.at+flow_right(v)*1.4+Vector3.UP*0.2))
	await tap(KEY_E)
	check(v.over and p.life.data.cash==cash-e.road.DEAL,"私了赔了 ¥%d"%(cash-p.life.data.cash))
	car.queue_free()

func _逃逸() -> void:
	var car := await _ram()
	if not car or not e.event: return
	p.life.data.cash = 500
	var v = e.event
	car.leave() if absf(car.speed)<1 else car.release()
	p.global_position += Vector3(150,0,0)
	await frames(20)
	check(v.over and p.life.data.cash==500-e.road.RUN_FINE,"一走了之，罚了 ¥%d"%(500-p.life.data.cash))
	check(await until(func(): return e.event==null,30) and not v.cars[0].held_up,"收拾干净")
	car.queue_free()

func _让路() -> void:
	# 同一段路上摆三辆街车，后头来一辆拉警笛的，前头的往左并、旁边的压速
	if not await road_event("抛锚"): return
	var lane: Dictionary = e.event.lane.duplicate()
	e._clear_event()
	for o in flow.cars+flow.riders: flow._drop(o)
	var n: int = flow._lanes(lane.e)[0]
	var a = flow.cars[0]
	a.lane = n-1
	a.stun = 0
	a.cooldown = 0
	e.road._put(a,lane.e,maxf(24,lane.along-20),flow._lane_side(lane.e,n-1),0)
	a.speed = 6
	a.show()
	var siren = flow.new_actor()
	siren.edge = -1
	siren.kind = "car"
	siren.loud = true
	flow.add_child(siren)
	flow.guests.append(siren)
	for i in 60:
		siren.position = a.position+a.basis.z*20
		siren.rotation = a.rotation
		await physics_frame
	check(a.lane==n-2 or a.edge!=lane.e,"听见警笛，让出最右边的车道")
	flow.guests.erase(siren)
	siren.queue_free()
	flow._cells.clear()
	flow._near_cars.clear()

func _站岗() -> void:
	await by_junction()
	e.post.on = true
	ui.day_night.hour = 11
	check(await until(func(): return e.post.w!=null,5),"路口有交警")
	var post = e.post
	if not post.w: return
	print("    离我 %.0f 米，大路口 %s"%[e.far(post.w.at,e.here()),post.j.big])
	await use(post.w.spot,"交警",at_world(post.w.at+Vector3(post.w.at.x-post.j.center.x,0,post.w.at.z-post.j.center.y).normalized()*1.4+Vector3.UP*0.2))
	ui.day_night.hour = 8
	check(await until(func(): return e.far(post.w.at,post.home())<0.4 and post._middle(),60),"高峰站到路口当中")
	var where: Vector3 = post.w.at
	var hit := 0
	for i in 40*60:
		await physics_frame
		if i%6: continue
		for a in post.flow.cars+post.flow.buses.actors+post.flow.riders:
			if not a.visible: continue
			var d: Vector3 = a.global_basis.inverse()*(post.w.actor.global_position-a.global_position)
			if absf(d.x)<a.wide+0.15 and absf(d.z)<a.half and absf(d.y)<2: hit += 1
	check(hit==0,"四十秒里没有车从他身上过 %d"%hit)
	check(where.distance_to(post.w.at)<0.5,"没挪地方")
	ui.day_night.hour = 21
	check(await until(func(): return post.w==null,5),"晚上下班了")
	ui.day_night.hour = 11

# 开车从停止线后头冲过去
## 前头正好有公交等灯就开不起来，让它走了再来一回
func _run_red(light: int, far := 999.0) -> DriveVehicle:
	var car: DriveVehicle
	for i in 5:
		car = await _dash(light,far)
		if _went>minf(far,20): break
		print("    前头堵着，重来")
		car.release()
		car.queue_free()
		car = null
		e.post.reset()
		await frames(600)
	if not car:
		check(false,"路一直堵着，开不起来")
		car = _car()
	return car

var _went := 0.0
func _dash(light: int, far: float) -> DriveVehicle:
	await by_junction()
	e.post.on = true
	await until(func(): return e.post.w!=null,5)
	var post = e.post
	var car := _car()
	var j = post.j
	var cross = flow.cross
	var arm = null
	for a in j.arms:
		if a.roads.any(func(r): return r.coming_in) and j.arms.any(func(b): return b!=a and cross.turn_kind(a,b)==Junctions.AHEAD): arm = a
	var road = arm.roads.filter(func(r): return r.coming_in)[0]
	for o in flow.cars+flow.riders: flow._drop(o)
	var side: float = cross._side(j,arm,road,arm.stop)-(0.0 if not road.going_out else road.half/2)
	var from: Vector2 = arm.at(j.center,arm.stop+14,side)
	cross.set_green(j,arm.group if light==0 else 1-arm.group)
	car.global_transform = Transform3D(Basis(Vector3.UP,atan2(arm.axis.y,-arm.axis.x)),at_world(Vector3(from.x,j.y+0.2,from.y)))
	car.mount(p,false)
	await frames(5)
	for i in 60*7:   # 匀速 50 公里，别又算成超速
		car.speed = 14
		await physics_frame
		if post.state!="站岗" or from.distance_to(e.flat(e.here()))>far or (e.flat(e.here())-j.center).dot(-arm.axis)>j.arms[0].stop+16: break
	_went = from.distance_to(e.flat(e.here()))
	return car

func _红灯() -> void:
	flow = travel.get_node("街上")
	e.post.strikes = 0
	var car := await _run_red(0)
	check(e.post.state=="站岗","绿灯过去没人管 "+e.post.fault)
	car.release()
	car.queue_free()
	e.post.reset()
	car = await _run_red(2,14)
	for i in 90:
		car.speed = 0
		await physics_frame
	check(e.post.state=="站岗","压过停止线一点就停住，不算闯")
	car.release()
	car.queue_free()
	e.post.reset()
	car = await _run_red(2)
	check(e.post.state=="叫停" and e.post.fault=="红灯","闯红灯被叫停")
	var cash: int = p.life.data.cash
	p.touch_keys[KEY_SPACE] = 1.0
	await until(func(): return absf(car.speed)<0.1,8)
	p.touch_keys.clear()
	check(await until(func(): return e.post.state=="说话",70),"交警走到车跟前")
	print("    离车 %.1f 米"%e.far(e.post.w.at,e.here()))
	check(p.life.data.cash==cash and e.post.strikes==1,"头一回只警告")
	check(p.riding==car,"人还在车上，随时能开走")
	check(await until(func(): return e.post.state=="站岗",80),"他走回岗位")
	car.release()
	car.queue_free()

func _不停() -> void:
	flow = travel.get_node("街上")
	e.post.strikes = 1
	p.life.data.cash = 500
	var car := await _run_red(2)
	check(e.post.state=="叫停","又被叫停")
	car.release()
	car.queue_free()
	p.global_position += Vector3(170,0,0)
	await frames(30)
	check(p.life.data.cash==300,"没停车，收到加倍罚单，扣了 ¥%d"%(500-p.life.data.cash))

func _趴窝() -> void:
	await _路边()
	e.pranks = 0
	var car := _car()
	car.global_position = p.global_position+Vector3(5,0,5)
	car.fuel = 0
	await phone("122")
	await answer(KEY_2)
	await answer(KEY_1)
	await answer(KEY_1)
	if await _找来("122"): check(car.fuel>=15 and e.pranks==0,"没油的车给加了一点，不算谎报")
	car.queue_free()

func _收拾() -> void:
	for kind in ["剐蹭","抛锚","灯坏"]:
		if kind=="灯坏": await by_junction()
		if not await road_event(kind): continue
		var v = e.event
		await frames(30)
		# 物流、公交等也会登记在 guests 中，单独跟踪这次事故的占道物和出动车。
		var involved := []
		if v.lane.has("block"): involved.append(v.lane.block)
		for team in e.teams.values():
			if team.car.ride: involved.append(team.car.ride)
		p.life.restored.emit()
		await frames(5)
		check(e.event==null and v.cars.all(func(a): return not a.held_up) and not (v.j and v.j.fault) and e.teams.is_empty() and not v.lane.has("block") and involved.all(func(a): return not flow.guests.has(a)),"读档收走："+kind)

func _实体() -> void:
	flow = travel.get_node("街上")
	var dispatch := preload("res://脚本/出动车.gd").new()
	root.add_child(dispatch)
	dispatch.prepare(travel,ui)
	var space := p.get_world_3d().direct_space_state
	for num in ["110","119","120","122"]:
		var sent := dispatch.send(num,e.flat(e.here()))
		check(sent,num+" 出车")
		if not sent: continue
		await frames(3)
		var ride := dispatch.ride
		var ray := PhysicsRayQueryParameters3D.create(ride.to_global(Vector3(0,1,-ride.half-1)),ride.to_global(Vector3.UP),DriveVehicle.CROWD_MASK)
		var hit := space.intersect_ray(ray)
		check(ride.speed>0 and hit.get("collider")==dispatch._body.get_parent(),num+" 行驶中车头挡住射线")
		dispatch._drop()
	dispatch.queue_free()
	var visible := 0
	for a in flow.people:
		if a.is_visible_in_tree() and not a.fall:
			visible += 1
			check(bool(a.neighbor.collision_layer & DriveVehicle.CROWD_MASK),"沿街行人实体")
	check(visible>0,"街上有人")
