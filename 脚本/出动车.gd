extends "res://脚本/上学路.gd"
## 打了 110、119、120、122 以后开来的车：从派出所、消防站、附属医院沿马路过来，靠边停下，办完事再开走。
## 怎么选路、靠边、跟车、让人都跟 上学路.gd 一样，只是拉着警笛，红灯前看一眼就过。什么时候叫车、车上下来的人干什么由 街头急事.gd 管。
const Ambulance := preload("res://脚本/救护车.gd")
const Police := preload("res://脚本/警车.gd")
const Engine_ := preload("res://脚本/消防车.gd")
const FAR := 420.0         ## 离得远的从这么远的地方开过来，不叫人干等
const BASES := {"110":"派出所","119":"消防站","120":"附属医院","122":"派出所"}
const HALVES := {"110":2.32,"119":4.1,"120":Ambulance.HALF,"122":2.32}

## 上学路.gd 认的是人生模式，这里只借它几样东西
class Host:
	var world
	var player
	var hud
	var day

var num := ""
var car: Node3D            ## 警车、消防车、救护车的车身，挂在 ride 底下
var arrived := false       ## 这一趟开到了
var _goal := []            ## 停在哪条路边：[有向边, 第几米]
var _last_yaw := 0.0
var _short := 0.0         ## 离停车的地方只差几米，被挡住多久了
var seat := Vector3.INF    ## 人坐在车里哪儿，眼睛的位置（ride 里的坐标）

func prepare(travel, hud) -> void:
	var h := Host.new()
	h.world = travel
	h.player = travel.player
	h.hud = hud
	h.day = travel.day_night
	setup(h)
	name = "出动的车"
	process_physics_priority = 12

func _pupil() -> bool: return true
func reset() -> void: pass
var _shift := 0.0
var _target_shift := 0.0
var _scan := 0.0
var _reroute := 0.0
var _probe := PhysicsShapeQueryParameters3D.new()

func _refresh_spot() -> void:
	if _body: _body.get_parent().constant_linear_velocity = -ride.global_basis.z*ride.speed

## 站点在哪（村庄坐标，平面）
func base(what: String) -> Vector2:
	var city = life.world.city
	var n: Node3D = {"110":city.station,"122":city.station,"119":city.firehouse,"120":life.world.hospital}[what]
	return _flat(_where(n))

## 派车去 to 附近的路边。车开不到就是假。first 是最好停在哪：[[有向边, 第几米]]
func send(what: String, to: Vector2, first := []) -> bool:
	_drop()
	num = what
	var ends := first+kerbs(to,3).map(_past_rail)
	var r := {}
	# 站点门口那条街通不过来，就从事发地附近的路上来：正在外头巡逻的、刚送完人的
	for end in ends:
		for from in kerbs(base(num),3):
			r = _best_route([from],[end],to)
			if not r.is_empty(): break
		if r.is_empty():
			for from in kerbs(to+Vector2(260,0),4)+kerbs(to-Vector2(260,0),4):
				if from[0]==end[0]: continue
				r = _best_route([from],[end],to)
				if not r.is_empty(): break
		if not r.is_empty():
			_goal = end
			break
	if r.is_empty(): return false
	_routes = {"去":r}
	trip = "去"
	by = "开车"
	ride = Street.Actor.new()
	ride.edge = -1
	ride.name = "出动的"+{"110":"警车","119":"消防车","120":"救护车","122":"交警车"}[num]
	ride.kind = "car"
	ride.half = HALVES[num]
	ride.wide = {"110":.93,"119":1.22,"120":Ambulance.WIDE,"122":.93}[num]
	flow.add_child(ride)
	flow.guests.append(ride)
	if num=="120":
		car = Ambulance.new()
		ride.add_child(car)
	else:
		car = Engine_.make() if num=="119" else Police.make()
		if num=="122": for l: Label3D in car.find_children("*","Label3D",true,false): if l.text=="警 察": l.text = "交 警"
		car.collision_layer = 0
		car.collision_mask = 0
		ride.add_child(car)
		car.rotation.y = PI/2
		car.remove_from_group("自驾车")
		car.set_physics_process(false)
		if num!="119": car.get_node("车架/车身").set_instance_shader_parameter("crew",1.0)
	at = maxf(r.stop,r.goal-FAR)
	state = "走"
	arrived = false
	_arrived = false
	_halt = false
	_stuck = 0.0
	_door = 0.0
	ride.speed = 10.0
	car.siren = true
	_fit_body()
	_pose(ride.half)
	ride.reset_physics_interpolation()
	return true

func _fit_body() -> void:
	var body := StaticBody3D.new()
	_body = CollisionShape3D.new()
	_body.shape = BoxShape3D.new()
	_body.shape.size = Vector3(ride.wide*2,{"110":1.4,"119":2.8,"120":2.4,"122":1.4}[num],ride.half*2)
	_body.position.y = _body.shape.size.y/2+.15
	body.collision_layer = DriveVehicle.CROWD_MASK
	body.collision_mask = 0
	body.add_to_group(DriveVehicle.MOVING)
	_probe.shape = _body.shape
	_probe.collision_mask = DriveVehicle.CROWD_MASK
	_probe.exclude = [body.get_rid()]
	body.add_child(_body)
	ride.add_child(body)

## 路口过来头上十二米有护栏（见 街道设施.gd），停在那儿人和担架都过不去，往前挪到护栏外头
func _past_rail(q: Array) -> Array:
	var e: int = q[0]
	if flow.net.widths[e>>1]<10: return q
	var from := 0.0
	for s: Vector2 in flow.cross.curbs(e,_length(e)):
		if s.x<=q[1]+8: from = s.x
	if from>0: from += 9
	var clear: float = from+12+HALVES[num]+3
	if q[1]>=clear or q[1]<from-8 or clear>_length(e)-7 or not flow.cross.usable(e,clear,false): return q
	return [e,clear]

## 从现在停的地方接着开：送医院，或者回所里站里。
func onward(to: Vector2, loud: bool) -> bool:
	for end in kerbs(to,3):
		if end[0]==_goal[0] and end[1]<=_goal[1]: continue
		var r := _best_route([_goal],[end],to)
		if r.is_empty(): continue
		_routes = {"去":r}
		_goal = end
		at = r.stop
		state = "走"
		arrived = false
		_arrived = false
		_halt = false
		car.siren = loud
		return true
	return false

func left() -> float: return maxf(0,_routes[trip].goal-at) if ride and state=="走" else 0.0

func _reached() -> void: arrived = true
func leave() -> void: pass          ## 半路叫停只是停车，人下不下由 街头急事.gd 定
func resume() -> void: if ride and state=="停": state = "走"

# 前方路段已经排队，趁还没进路口，从当前路段的另一个合法出口到同一停车点。
func _divert(r: Dictionary, i: int, others: Array) -> bool:
	if i%2 or i+2>=r.acc.size() or r.acc[i+1]-at<10 or r.acc[i+1]-at>55: return false
	var e: int = r.edges[i>>1]
	var blocked: int = r.edges[(i>>1)+1]
	if blocked==_goal[0] or r.goal<=r.acc[i+2]: return false
	var count := 0
	for o: Street.Actor in others:
		if o.edge==blocked and o.speed<2: count += 3 if o.held_up else 1
	if count<3: return false
	var along: float = at-r.acc[i]
	var best := left()+350.0
	var choice := PackedInt32Array()
	var k: int = flow.first[flow.net.edges[e^1]]
	while k>=0:
		if k!=blocked and k!=(e^1) and flow._allowed(k,false):
			var path: PackedInt32Array = flow.drive_chain(k,_goal[0],true)
			if path and blocked not in path and e not in path and (e^1) not in path and (k^1) not in path:
				var cost: float = _length(e)-along+_goal[1]
				for j in path.size()-1: cost += _length(path[j])
				if cost<best:
					best = cost
					choice = path
		k = flow.following[k]
	if choice.is_empty(): return false
	choice.insert(0,e)
	var next := _trace([e,along],_goal,choice,best)
	# 新路线从当前里程接上，保留原出发点靠边量，避免刚出车就改道时横跳。
	var join_at: float = next.stop
	next.stop = r.stop+join_at-at
	next.stop_pull = r.stop_pull
	_routes[trip] = next
	at = join_at
	return true

# 直路上提前查看相邻车道。窄路仅在对向留有足够时间时低速借道。
func _passing(r: Dictionary, i: int, others: Array, me: Vector3) -> float:
	if i%2: return _shift
	if r.goal-at<9: return 0
	var edge: int = r.edges[i>>1]
	var lanes: Array = flow._lanes(edge)
	var offset: float = lanes[1] if lanes[0]>1 else flow._lane_side(edge,0)*2
	if offset<ride.wide*2+.4 or (lanes[0]==1 and flow.kinds[edge>>1]&8): return 0
	var right := ride.basis.x
	var ahead := -ride.basis.z
	var queued := false
	var clear := true
	var beside := false
	for o: Street.Actor in others:
		if o==ride: continue
		var v := o.position-ride.position
		if absf(v.y)>2.5: continue
		var x := right.dot(v)+_shift
		var z := ahead.dot(v)
		var side := absf(o.basis.z.dot(right))
		var width := ride.wide+o.wide+side*o.half+.35
		var span := ride.half+o.half+1.5
		if absf(x)<width and z> -span and z<span+22:
			if z<span+9: beside = true
			if o.speed<3 and z>span+2: queued = true
		var approaching := o.basis.z.dot(ahead)>.4
		if absf(x+offset)<width and z> -span-o.speed and z<span+maxf(23,o.speed*4 if approaching else 0): clear = false
	var straight: float = r.acc[i+1]
	var j := i+2
	while j<r.acc.size() and straight-at<40:
		var k: int = r.edges[j>>1]
		if flow._direction(k).dot(flow._direction(edge))<.98 or flow._lanes(k)!=lanes: break
		straight = r.acc[j+1]
		j += 2
	if not _shift and (not queued or not clear or minf(straight,r.goal)-at<32): return 0
	if _shift and not beside and (not queued or not clear or straight-at<16): return 0
	if _shift and not clear: return _shift
	if me.is_finite():
		var delta := me-ride.position
		if absf(delta.y)<2.5 and absf(delta.dot(right)+_shift+offset)<ride.wide+1.6 and absf(delta.dot(ahead))<25: return _shift
	return -offset

func _traffic(_room: float, dt: float) -> Vector2:
	var r: Dictionary = _routes[trip]
	var i := clampi(r.acc.bsearch(at)-1,0,r.speeds.size()-1)
	var me: Vector3 = Vector3(1e6,0,1e6) if aboard else life.world.where()
	var others: Array = flow._around(ride.position)
	var look: Vector2 = flow._look(ride,others,me)
	var free := look.x
	var top := look.y
	# 未编入车流的住户和现场人员也应提前刹车，换道时以本步实际扫掠为准。
	if not _shift and not _target_shift:
		var reach := minf(16,ride.speed*ride.speed/10+1.5)
		_probe.transform = _body.global_transform
		_probe.motion = -ride.global_basis.z*reach
		var fraction := ride.get_world_3d().direct_space_state.cast_motion(_probe)[0]
		if fraction<1:
			free = minf(free,maxf(0,reach*fraction-.6))
			top = minf(top,sqrt(10*maxf(0,reach*fraction-.8)))
	_scan -= dt
	_reroute -= dt
	if _scan<=0 and not _halt and (car.siren or _shift!=0):
		_scan = .2
		# 车流普通查询只保证 24 米，借道时还要看更远的迎面车。
		var distant: Array = others.duplicate()
		for o in flow._around(ride.position-ride.basis.z*44):
			if o not in distant: distant.append(o)
		if car.siren and _reroute<=0 and is_zero_approx(_shift):
			_reroute = 3.0
			if _divert(r,i,distant): return Vector2.ZERO
		_target_shift = _passing(r,i,distant,me)
	if _shift!=0 or _target_shift!=0: top = minf(top,5.5)
	return Vector2(free,top)

func _step(r: Dictionary, dt: float) -> void:
	var i := clampi(r.acc.bsearch(at)-1,0,r.speeds.size()-1)
	var top: float = maxf(r.speeds[i],6.0)*(1.25 if car.siren else .85)
	if r.speeds[i]<=6.0: top = maxf(top,ride.speed*.98)
	for ahead: float in [6.0,14.0]:
		var a := _flat(_sample(r,at+ahead+5)-_sample(r,at+ahead))
		var b := _flat(_sample(r,at+1)-_sample(r,at-4))
		if a.length()>.1 and b.length()>.1 and absf(a.angle_to(b))>.45: top = minf(top,6.0 if ahead<10 else 9.0)
	var room: float = r.goal-at
	top = minf(top,sqrt(2*2.4*maxf(room,0))+.25)
	var free := INF
	var line: float = flow.stop_distance(ride.position,-ride.basis.z,ride.half)
	if car.siren:
		if line<16: top = minf(top,6.5)     # 闯灯前先慢下来看两边
	else:
		free = line
		top = minf(top,sqrt(2*3.0*maxf(line,0)))
	var traffic := _traffic(room,dt)
	if not is_same(r,_routes[trip]): return
	free = minf(free,traffic.x)
	top = minf(top,traffic.y)
	if _halt: top = 0
	ride.speed = move_toward(ride.speed,top,dt*(7.0 if top<ride.speed else 2.6))
	var go := minf(minf(ride.speed*dt,maxf(free,0)),maxf(room,0))
	# 最后以真实车身扫过本步，连未编入车流索引的行人也不能穿过去。
	var old := ride.transform
	var previous := _shift
	_shift = move_toward(_shift,_target_shift,minf(1.6*dt,go*.42))
	at += go
	_pose(ride.half)
	ride.position += ride.basis.x*_shift
	_probe.transform = flow.global_transform * old * _body.transform
	_probe.motion = _body.global_position-_probe.transform.origin
	if _probe.shape and _probe.motion.length_squared()>0 and ride.get_world_3d().direct_space_state.cast_motion(_probe)[0]<1:
		ride.transform = old
		_shift = previous
		at -= go
		go = 0
	if go==0: ride.speed = 0
	flow._roll(ride,go)
	if num=="120": car.roll(go)
	else:
		for w in car.wheels: w.rotation.z = fposmod(w.rotation.z-go/car.radius,TAU)
		if num!="119": car._turn_wheels()
	# 就差几米，前头停着车过不去，就停在这儿下人
	_short = _short+dt if room<7 and ride.speed<.3 and not _halt else 0.0
	if room<=.25 or _short>4:
		_short = 0
		ride.speed = 0
		state = "等"
		_reached()
	elif _halt and ride.speed<=.01:
		_halt = false
		state = "停"

func _physics_process(dt: float) -> void:
	if life==null or not is_instance_valid(ride) or life.world.dream.state!=Dream.AWAKE: return
	var shift: Vector3 = -life.world.origin()
	if flow.position!=shift: flow.position = shift
	_drive(dt)
	ride.loud = car.siren
	_refresh_spot()
	if aboard: _carry(dt)

func _clock(_hours: float) -> void: pass   ## 坐救护车不另外拨钟

## 坐进车里
func sit(at_seat: Vector3) -> void:
	var p: Player = life.player
	aboard = true
	p.add_collision_exception_with(_body.get_parent())
	car.dazzle = false
	seat = at_seat
	_view = p.third_person
	p.third_person = false
	p.held = true
	_last_yaw = ride.rotation.y
	_refresh_spot()

func stand(at_world: Vector3) -> void:
	if not aboard: return
	var p: Player = life.player
	var from := p.eye()
	_release()
	p.global_position = at_world
	p._slip = from-p.eye()

func _release() -> void:
	aboard = false
	life.player.remove_collision_exception_with(_body.get_parent())
	if car and num=="120": car.dazzle = true
	var p: Player = life.player
	p.held = false
	p.third_person = _view
	p.velocity = Vector3.ZERO
	p.hint.emit("")

func _carry(dt: float) -> void:
	var p: Player = life.player
	var turned := angle_difference(_last_yaw,ride.rotation.y)
	_last_yaw = ride.rotation.y
	p.third_person = false
	p.carried(ride.position-life.world.origin()+ride.basis*seat,turned,dt)

func _drop() -> void:
	_shift = 0
	_target_shift = 0
	_scan = 0
	_reroute = 0
	_short = 0
	if _body: _body.get_parent().collision_layer = 0
	super()
	car = null
	_goal = []
	arrived = false
