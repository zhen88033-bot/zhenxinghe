extends Node3D
## 以村庄坐标模拟，整组平移跟随远行的浮动原点。
const Neighbor := preload("res://脚本/沿街居民.gd")
var looks := []
var last_hour := -1.0
var last_date := -1
const Network := preload("res://脚本/路网.gd")
const Models := preload("res://脚本/街景造型.gd")
var neighborhood := preload("res://脚本/街坊.gd").new()
var net: Network
var world: Travel
var levels: PackedVector2Array = Network.DATA.get_meta("levels")
var kinds: PackedByteArray = Network.DATA.get_meta("kinds")
var people: Array[Actor] = []
var cars: Array[Actor] = []
var timer := 0.0
var last := Vector2.INF
var rng := RandomNumberGenerator.new()
var clock := 0.0
var lamps := {}
var junctions := {}
var builder := preload("res://脚本/地铁车厢.gd").new()

func _exit_tree() -> void:
	builder.free()

func rush() -> bool:
	var hour := world.day_night.hour
	return world.in_city and ((hour >= 7 and hour < 9) or (hour >= 17 and hour < 19))

func signal_phase(e: int) -> int:
	var node := net.edges[e^1]
	if not junctions.has(node):
		var count := 0
		var k := first[node]
		while k >= 0:
			if net.widths[k>>1] >= 6: count += 1
			k = following[k]
		junctions[node] = count >= 3
	if not junctions[node]: return -1
	var d := _direction(e)
	var t := fmod(clock + node%34 + (17 if absf(d.x)>absf(d.y) else 0),34)
	return 0 if t < 14 else (1 if t < 16 else 2)

func signals(near: Array[int], center: Vector2) -> void:
	var keep := {}
	for i in near:
		for e in [2*i,2*i+1]:
			if not _allowed(e,false) or center.distance_to(_start(e^1)) > 120: continue
			if signal_phase(e) < 0: continue
			keep[e] = true
			if lamps.has(e): continue
			var pole := Node3D.new()
			add_child(pole)
			var d := _direction(e)
			var p := _start(e^1)-d*4-d.orthogonal()*(net.widths[i]*0.5+0.3)
			pole.position = Vector3(p.x,levels[i][1-e%2],p.y)
			pole.rotation.y = atan2(-d.x,-d.y)
			builder.box(pole,Vector3(0,2,0),Vector3(0.11,4,0.11),"364752")
			builder.box(pole,Vector3(0,3.6,0),Vector3(0.52,1.4,0.3),"18222a")
			for n in 3:
				var tint: String = ["20ff91","ffc637","ff3535"][n]
				builder.box(pole,Vector3(0,3.18+n*0.42,0.17),Vector3(0.32,0.32,0.05),tint).mesh.material = DetailMat.paint(tint,DetailMat.PAINT,true,1.0)
			lamps[e] = pole
	for e in lamps.keys():
		if not keep.has(e):
			lamps[e].queue_free()
			lamps.erase(e)

# 出租车使用独立有向图，避免改动支持步行的地图导航。
var driving_graph: AStar2D

func taxi_path(a: Vector2, b: Vector2) -> PackedVector3Array:
	if not driving_graph:
		driving_graph = AStar2D.new()
		driving_graph.reserve_space(net.points.size())
		for i in net.widths.size():
			if net.widths[i]<5.5: continue
			var start := net.edges[2*i]
			var end := net.edges[2*i+1]
			if not driving_graph.has_point(start): driving_graph.add_point(start,net.points[start])
			if not driving_graph.has_point(end): driving_graph.add_point(end,net.points[end])
			driving_graph.connect_points(start,end,not (kinds[i]&8))
	var from := driving_graph.get_closest_point(a)
	var to := driving_graph.get_closest_point(b)
	var path := PackedVector3Array()
	if net.points[from].distance_to(a)>500 or net.points[to].distance_to(b)>500: return path
	var ids := driving_graph.get_id_path(from,to)
	for i in ids.size()-1:
		var e := first[ids[i]]
		while e>=0 and (net.edges[e^1]!=ids[i+1] or not _allowed(e,false)): e = following[e]
		if e<0: return []
		var lane := _lane(e,false)
		var p := net.points[ids[i]]+lane
		var q := net.points[ids[i+1]]+lane
		path.append(Vector3(p.x,levels[e>>1][e%2]+0.12,p.y))
		if i==ids.size()-2:
			path.append(Vector3(q.x,levels[e>>1][1-e%2]+0.12,q.y))
	return path

# 乘客车辆和周围的街车共用同一套信号。只检查同层同向、尚未越过的停车线。
func stop_distance(at: Vector3, forward: Vector3, half_length: float) -> float:
	var d := Vector2(forward.x,forward.z).normalized()
	var gap := INF
	for e in lamps:
		if signal_phase(e)<=0 or d.dot(_direction(e))<0.84: continue
		if absf(at.y-levels[e>>1][1-e%2])>3: continue
		var delta := _start(e^1)-Vector2(at.x,at.z)
		var ahead := delta.dot(d)
		if ahead<half_length or absf(delta.cross(d))>net.widths[e>>1]*0.5+2: continue
		gap = minf(gap,maxf(0,ahead-half_length-3))
	return gap

# 有向边编号也是起点在 edges 里的下标。链表避免给每个路口分配数组。
var first := PackedInt32Array()
var following := PackedInt32Array()
var streets := preload("res://脚本/街道设施.gd").new()

class Actor extends MeshInstance3D:
	var taxi := false
	## car、van、bus、rider；行人为空。half 是半个车长，跟车和停线都按它算。
	var kind := ""
	var half := 2.1
	## 结伴的行人跟着 lead 走，自己不找路。
	var neighbor: Neighbor
	var lead: Actor
	## 行人偶尔停下看手机，剩余秒数。
	var rest := 0.0
	var outer := false
	var cooldown := 0.0
	var umbrella: MeshInstance3D
	var foot := false
	var edge := 0
	var along := 0.0
	var speed := 0.0
	var pace := 1.0
	var phase := 0.0
	var drop := 0.0
	var offset := Vector2.ZERO
	var limbs: Array[MeshInstance3D] = []

	func walk(distance: float) -> void:
		phase += distance*4.8
		drop = Models.walk_cycle(limbs,phase,minf(speed,1))
		position.y -= drop
		for i in [1,3]: limbs[i].position.y += drop

func setup(travel: Travel, network: Network, gates: Dictionary) -> void:
	world = travel
	net = network
	name = "街上"
	world.add_child(self)
	streets.setup(self,gates)
	neighborhood.setup(world,self)
	first.resize(net.points.size())
	first.fill(-1)
	following.resize(net.edges.size())
	for e in net.edges.size():
		var id := net.edges[e]
		following[e] = first[id]
		first[id] = e
	var taxi_body := Models.car(Color("ffbc46"),false)
	for paint in ["d8d8ce","384b68","963936","5c736d","aaaeb3","34323b"]:
		var wagon := cars.size()%8 == 0
		var body := Models.car(Color(paint),wagon)
		for i in 7:
			var car := Actor.new()
			car.taxi = i == 1
			car.kind = "taxi" if car.taxi else "car"
			car.mesh = taxi_body if car.taxi else body
			if car.taxi:
				builder.box(car,Vector3(0,1.55,0),Vector3(0.84,0.24,0.32),"128579")
				builder.sign_text(car,Vector3(0,1.55,0.17),"TAXI",0.0025)
			var blades := preload("res://脚本/雨刷.gd").new()
			car.add_child(blades)
			blades.fit(Vector3(0,.98,-1.318),Vector3(0,.64 if wagon and not car.taxi else .48,.56),Vector3.RIGHT)
			_pool(car,cars)
	_vehicles()
	_walkers()

# 面包车、小货车、公交和骑电动车送外卖的，混进车流里。前三辆保持轿车，测试要用。
func _vehicles() -> void:
	var extra: Array[Actor] = []
	for i in 6:
		var van := Actor.new()
		van.kind = "van"
		van.half = 2.3
		van.mesh = Models.van(Color(["f0efe8","2e5d8a","c7c2b5","8a2f2a","e8e4d8","4c6b52"][i]),i%2==1)
		extra.append(van)
	for paint in ["1d8a5a","2a6fb0","c6452f"]:
		var bus := Actor.new()
		bus.kind = "bus"
		bus.half = 5.5
		bus.mesh = Models.bus(Color(paint))
		extra.append(bus)
	for i in 8:
		var coat := Color(["f2b51d","1f8fe0","f2b51d","2fa86a","1f8fe0","e0643a","f2b51d","1f8fe0"][i])
		var rider := Actor.new()
		rider.kind = "rider"
		rider.half = 0.9
		var parts := Models.walker(coat,i%3==2,"外卖骑手",Color("2b2e36"))
		rider.mesh = parts[0]
		for side in [-1,1]:
			var arm := MeshInstance3D.new()
			arm.mesh = parts[1]
			arm.position = Vector3(side*0.226,1.35,0)
			arm.rotation.x = 1.1
			rider.add_child(arm)
			var leg := MeshInstance3D.new()
			leg.mesh = parts[2]
			leg.position = Vector3(side*0.1,0.846,0)
			rider.add_child(leg)
		extra.append(rider)
	for a in extra: _pool(a,cars)
	# 固定种子打散，避免少车时全是同一种。
	var shuffle := RandomNumberGenerator.new()
	shuffle.seed = 9071
	for i in range(cars.size()-1,3,-1):
		var j := shuffle.randi_range(3,i)
		var t := cars[i]
		cars[i] = cars[j]
		cars[j] = t

# 外套、裤子、发型和背包各不相同，下雨时各撑各的伞。
func _walkers() -> void:
	var coats := ["d8d8ce","384b68","963936","5c736d","aaaeb3","34323b","c9894a","6d4f7c","2f6f8f","b8a07a","8c2f3f","476b3a","e0c9a6","1f2c3a"]
	var pants := [Models.DARK,Color("3a4a63"),Color("5a4a3c"),Color("26221f"),Color("6b6f75")]
	for v in Neighbor.ROLES.size()*3:
		var coat := Color(coats[v%coats.size()])
		var role: String = Neighbor.ROLES[v%Neighbor.ROLES.size()]
		if role=="护士": coat = Color("b0dedb")
		looks.append([Models.walker(coat.lightened(.08),v%3==1,role,pants[v%pants.size()],v+1),Models.umbrella(Color(coats[(v+5)%coats.size()]))])
	for i in 52:
		var walker := Actor.new()
		walker.foot = true
		walker.half = 0.3
		walker.visibility_range_end = 120
		walker.limbs = Models.pedestrian(walker,looks[0][0],120)
		walker.umbrella = MeshInstance3D.new()
		walker.umbrella.visibility_range_end = 120
		walker.add_child(walker.umbrella)
		walker.neighbor = Neighbor.new()
		walker.add_child(walker.neighbor)
		walker.neighbor.setup(world)
		_pool(walker,people)

func _dress(a: Actor, id: String, person_seed: int, action: String) -> void:
	var n := a.neighbor
	n.assign(id,person_seed,action)
	var role := person_seed%Neighbor.ROLES.size()
	var look: Array = looks[role+n.variant*Neighbor.ROLES.size()]
	var parts: Array = look[0]
	a.mesh = parts[0]
	a.umbrella.mesh = look[1]
	a.scale = Vector3.ONE*([.69,.86,.92,.95,.96,.87,.95,.93,.94,.92][role]+.01*(int(person_seed/29.0)%10))
	a.pace = (.72 if role==5 else 1.42 if action=="夜跑" else .9)+n.variant*.09
	for i in [0,2]:
		a.limbs[i].mesh = parts[1]
		a.limbs[i].get_child(0).mesh = parts[5]
		a.limbs[i+1].mesh = parts[2]
		var knee := a.limbs[i+1].get_child(0)
		knee.mesh = parts[3]
		knee.get_child(0).mesh = parts[4]

# 跨区时只恢复附近正在出门的住户，模型池换人不影响姓名、衣着和交情。
func _locals(near: Array[int], center: Vector2, initial: bool, cap: int) -> void:
	var day := world.day_night
	var jumped := last_date != day.date or absf(last_hour-day.hour)>.25
	last_date = day.date
	last_hour = day.hour
	var school := Neighbor.Story.school_day(day.date)
	var weekend := posmod(day.date+3,7)>=5
	var present := {}
	var free: Array[Actor] = []
	for a in people:
		if jumped: a.hide()
		if a.visible and not a.lead:
			var n := a.neighbor
			if Neighbor.outing(n.person_seed,day.hour,school,weekend)!=n.activity: a.hide()
			else: present[n.identity] = true
		if not a.visible: free.append(a)
	if present.size()>=cap: return
	var choices := []
	for road in near:
		var e := road*2
		if not _allowed(e,true): continue
		var length := _start(e).distance_to(_start(e^1))
		if length<4: continue
		for slot in 16:
			var id := "街邻%d_%d" % [road,slot]
			if present.has(id): continue
			var person_seed := absi(hash(road*16+slot))
			var action := Neighbor.outing(person_seed,day.hour,school,weekend)
			if action.is_empty(): continue
			var side := (person_seed>>8)&1
			if action in ["放学","下班","下夜班","收摊回家"]: side ^= 1
			var edge := e+side
			var along := length*fposmod(person_seed*.000173+day.hour*60/length,1)
			var pos := _start(edge)+_direction(edge)*along+_lane(edge,true)
			var dist := pos.distance_to(center)
			if dist<(10 if initial or jumped else 65) or dist>145: continue
			choices.append([dist,id,person_seed,action,edge,along,pos])
	choices.sort_custom(func(a,b): return a[0]<b[0])
	for choice in choices:
		if free.is_empty() or present.size()>=cap: break
		var clear := true
		for other in people:
			if other.visible and choice[6].distance_squared_to(Vector2(other.position.x,other.position.z))<36:
				clear = false
				break
		if not clear: continue
		var a: Actor = free.pop_front()
		if a.visible: continue
		_dress(a,choice[1],choice[2],choice[3])
		a.edge = choice[4]
		a.along = choice[5]
		a.lead = null
		a.rest = 0
		a.offset = _lane(a.edge,true)
		a.speed = _cruise(a)
		_place(a,0)
		a.show()
		present[choice[1]] = true
		if choice[2]%7==0: _pair(a,people,cap)

func _pool(actor: Actor, pool: Array[Actor]) -> void:
	actor.hide()
	actor.pace = rng.randf_range(0.86,1.13)
	add_child(actor)
	pool.append(actor)

func nearby_taxi() -> Actor:
	for car in cars:
		if car.taxi and car.visible and world.where().distance_to(car.position)<45: return car
	return null

func _start(e: int) -> Vector2:
	return net.points[net.edges[e]]

func _direction(e: int) -> Vector2:
	return _start(e).direction_to(_start(e^1))

func _allowed(e: int, foot: bool) -> bool:
	var kind := kinds[e>>1]
	if foot: return (kind & 7) >= 2 and maxf(levels[e>>1].x,levels[e>>1].y) < 1.0
	return net.widths[e>>1] >= 5.5 and (e%2 == 0 or not (kind & 8))

func _lane(e: int, foot: bool) -> Vector2:
	var w := net.widths[e>>1]
	var shift := w*0.5-0.45 if foot else minf(w*0.25,2.8)
	if foot and streets.active.has(e): shift = w*0.5+1.35
	elif foot and streets.active.has(e^1): shift = -w*0.5-1.35
	return -_direction(e).orthogonal()*shift

# 骑手不上高架，公交不进窄路。
func _fits(a: Actor, e: int) -> bool:
	if not _allowed(e,a.foot): return false
	if a.kind == "rider": return maxf(levels[e>>1].x,levels[e>>1].y) < 1.0
	if a.kind == "bus": return net.widths[e>>1] >= 7
	return true

func _next(a: Actor) -> int:
	var e := first[net.edges[a.edge^1]]
	var best := -1
	var score := -0.65
	var forward := _direction(a.edge)
	while e >= 0:
		if e != (a.edge^1) and _fits(a,e) and absf(levels[e>>1][e%2]-levels[a.edge>>1][1-a.edge%2]) < 0.9:
			var value := forward.dot(_direction(e))+rng.randf_range(0,1.6 if not a.foot else 0.22)
			if value > score:
				score = value
				best = e
		e = following[e]
	return best

func _place(a: Actor, distance: float) -> void:
	var e := a.edge
	var d := _direction(e)
	var lane := _lane(e,a.foot)
	if not a.foot and net.widths[e>>1] >= 13:
		lane = lane.normalized()*(4.9 if a.outer else 1.7)
	if a.kind == "rider":
		lane = lane.normalized()*maxf(net.widths[e>>1]*0.5-1.1,1.2)
	a.offset = a.offset.move_toward(lane,distance*0.32)
	var p := _start(e)+d*a.along+a.offset
	var y := levels[e>>1]
	var length := _start(e).distance_to(_start(e^1))
	a.position = Vector3(p.x,lerpf(y[e%2],y[1-e%2],a.along/length),p.y)
	var yaw := atan2(-d.x,-d.y)
	a.rotation.y = yaw if distance == 0 else rotate_toward(a.rotation.y,yaw,distance*0.6)
	if a.foot: a.walk(distance)
	elif a.kind!="rider" and distance>0:
		var radius := 0.48 if a.kind=="bus" else (0.34 if a.kind=="van" else 0.32)
		a.phase = fposmod(a.phase+distance/radius,TAU)
		a.set_instance_shader_parameter("wheel_angle",a.phase)

func _cruise(a: Actor) -> float:
	if a.foot: return 1.32*a.pace
	var road: float = (0.55 if rush() else 1.0)*a.pace*[20.0,16.0,12.0,10.0,8.0,6.0][kinds[a.edge>>1]&7]
	match a.kind:
		"rider": return minf(road,7.5*a.pace)
		"bus": return road*0.78
		"van": return road*0.92
	return road

func _seed_pool(pool: Array[Actor], near: Array[int], center: Vector2, initial: bool, cap: int) -> void:
	for i in range(cap,pool.size()):
		if pool[i].lead and pool[i].lead.visible: continue
		var p := pool[i].position
		if center.distance_to(Vector2(p.x,p.z)) > 65: pool[i].hide()
	if near.is_empty(): return
	for i in cap:
		var a := pool[i]
		if a.visible: continue
		for attempt in 14:
			var e := near[rng.randi_range(0,near.size()-1)]*2
			if rng.randf() < 0.5 and _fits(a,e+1): e += 1
			if not _fits(a,e): continue
			var length := _start(e).distance_to(_start(e^1))
			if length < 1: continue
			a.edge = e
			a.outer = false
			a.cooldown = 0
			a.lead = null
			a.rest = 0
			a.along = rng.randf()*length
			a.offset = _lane(e,a.foot)
			if not a.foot and net.widths[e>>1]>=13: a.offset = a.offset.normalized()*1.7
			_place(a,0)
			var dist := Vector2(a.position.x,a.position.z).distance_to(center)
			if dist < (10 if initial else 65) or dist > (145 if a.foot else 240): continue
			var clear := true
			for other in pool:
				if other.visible and a.position.distance_to(other.position) < (7 if a.foot else 20):
					clear = false
					break
			if clear:
				a.speed = _cruise(a)
				a.show()
				break

# 从名额外的空闲行人里找一个陪着走。
func _pair(a: Actor, pool: Array[Actor], cap: int) -> void:
	for i in range(cap,pool.size()):
		var b := pool[i]
		if b.visible: continue
		_dress(b,a.neighbor.identity+"伴",a.neighbor.person_seed+8420,a.neighbor.activity)
		b.lead = a
		b.rest = 0
		b.edge = a.edge
		b.along = a.along
		b.speed = a.speed
		_follow(b,0)
		b.show()
		return

func _follow(a: Actor, step: float) -> void:
	var l := a.lead
	var side := l.offset.normalized() if l.offset.length_squared() > 0.01 else -_direction(l.edge).orthogonal()
	a.edge = l.edge
	a.along = l.along
	a.speed = l.speed
	a.offset = l.offset+side*0.62
	a.position = l.position+Vector3.UP*l.drop+Vector3(side.x,0,side.y)*0.62+l.basis.z*0.18
	a.rotation.y = l.rotation.y
	a.walk(step)
	a.limbs[2].rotation.x = l.limbs[2].rotation.x if l.rest > 0 else a.limbs[2].rotation.x

# 按钟点估人车多少：早晚高峰最多，午饭和傍晚街上人多，深夜减半。
func _crowd(urban: bool) -> Vector2i:
	if not urban: return Vector2i(6,10)
	var hour := world.day_night.hour
	if rush(): return Vector2i(48,40)
	var people_cap := 38 if (hour >= 11.5 and hour < 14) or (hour >= 18 and hour < 21.5) else 32
	var car_cap := 30 if hour >= 6 and hour < 21 else 22
	return Vector2i(car_cap,people_cap)

func _populate(center: Vector2, initial: bool) -> void:
	var near: Array[int] = []
	var tile := Vector2i((center/Network.TILE).floor())
	for x in range(-1,2):
		for z in range(-1,2):
			for i in net.tiles.get(tile+Vector2i(x,z),[]):
				if center.distance_squared_to(_start(2*i)) < 300*300: near.append(i)
	signals(near,center)
	var late := world.day_night.hour < 5 or world.day_night.hour >= 23
	var crowd := _crowd(world.in_city)
	_seed_pool(cars,near,center,initial,crowd.x >> int(late))
	_locals(near,center,initial,crowd.y >> int(late))

func _gap(a: Actor, obstacle: Vector3, width: float) -> float:
	var v := obstacle-a.position
	var d := -a.basis.z.normalized()
	if absf(v.y) > 2.5 or v.dot(d) <= 0 or absf(v.dot(a.basis.x.normalized())) > width: return INF
	return v.dot(d)

func _advance(a: Actor, dt: float, player: Vector3) -> void:
	var target := _cruise(a)
	var driving := world.player.riding != null
	# 车长超出轿车的部分，跟车、停线和让人都要多留出来。
	var extra := 0.0 if a.foot else a.half-2.1
	var gap := _gap(a,player,2.4 if driving else (0.75 if a.foot else 1.45)) - (3 if driving else 1) - extra
	if a.foot and a.rest > 0:
		a.rest -= dt
		target = 0
	if not a.foot:
		gap = minf(gap,streets.stop_gap(a.edge,a.along)+2.5-extra)
		gap = minf(gap,neighborhood.stop_distance(a)-extra)
		for other in cars:
			if other != a and other.visible and a.position.distance_squared_to(other.position) < 1600+other.half*other.half*4:
				gap = minf(gap,_gap(a,other.position,1.95)-(a.half+other.half-1.6))
		a.cooldown -= dt
		var left := _start(a.edge^1).distance_to(_start(a.edge))-a.along
		if gap < 17 and left > 23+extra and net.widths[a.edge>>1] >= 13 and a.cooldown <= 0 and a.kind != "rider":
			var side := a.basis.x*(-3.2 if a.outer else 3.2)
			var safe := player.distance_to(a.position+side) > 10
			for other in cars:
				if other == a or not other.visible: continue
				var relative := other.position-a.position-side
				if absf(relative.dot(a.basis.x)) < 2.4 and relative.length() < 16+other.half+extra: safe = false
			if safe:
				a.outer = not a.outer
				a.cooldown = 5
		if signal_phase(a.edge) > 0 and left > 2.5:
			# 按剩余刹车距离限速，到线后保持静止，绿灯时重新加速。
			var free := maxf(0,left-5-extra)
			target = minf(target,sqrt(12*free))
			if free < 0.04: target = 0
			if free < a.speed*dt: gap = minf(gap,free+2.5)
		for walker in people:
			if walker.visible and a.position.distance_squared_to(walker.position) < 625:
				gap = minf(gap,_gap(a,walker.position,1.28)-0.6-extra)
	target = clampf((gap-(0.45 if a.foot else 3.0))*1.3,0,target)
	a.speed = move_toward(a.speed,target,dt*(12 if target < a.speed else 3))
	var step := minf(a.speed*dt,maxf(0,gap-(0.3 if a.foot else 2.5)))
	if step == 0: a.speed = 0
	a.along += step
	while true:
		var length := _start(a.edge).distance_to(_start(a.edge^1))
		if a.along < length: break
		a.along -= length
		a.edge = _next(a)
		if a.edge < 0:
			a.hide()
			return
		if a.foot and rng.randf() < 0.07: a.rest = rng.randf_range(2.5,7)
	_place(a,step)
	if a.rest > 0: a.limbs[2].rotation.x = 1.25
	if not a.foot: a.set_instance_shader_parameter("glow",1.0 if world.day_night.sun_height < 4 else 0.05)

func _physics_process(dt: float) -> void:
	clock += dt
	for e in lamps:
		var phase := signal_phase(e)
		for i in 3: lamps[e].get_child(i+2).visible = i == phase
	position = -world.origin()
	var player := world.where()
	var center := Vector2(player.x,player.z)
	var initial := last.distance_to(center) > 260
	visible = world.dream.state == Dream.AWAKE
	neighborhood.tick(dt,player,visible)
	if not visible: return
	streets.update(center,dt)
	for pool in [cars,people]:
		for a: Actor in pool:
			if not a.visible or a.lead: continue
			if initial or center.distance_to(Vector2(a.position.x,a.position.z)) > (175 if a.foot else 275):
				a.hide()
			else: _advance(a,dt,player)
	for a in people:
		if not a.visible or not a.lead: continue
		if a.lead.visible and a.neighbor.identity==a.lead.neighbor.identity+"伴": _follow(a,a.lead.speed*dt)
		else:
			a.hide()
			a.lead = null
	timer -= dt
	if initial or timer <= 0:
		_populate(center,initial)
		timer = 1.0
	for person in people:
		person.umbrella.visible = world.day_night.sky_state.y > 0
		if person.umbrella.visible: person.limbs[0].rotation.x = .52
	last = center
