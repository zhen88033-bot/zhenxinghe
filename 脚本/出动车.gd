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
func _refresh_spot() -> void:
	if not _body: return
	var q: Vector3 = ride.to_local(life.player.global_position)
	if not _parked() or aboard: _body.disabled = true
	elif absf(q.x)>ride.wide+.35 or absf(q.z)>ride.half+.35: _body.disabled = false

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
	var body := StaticBody3D.new()
	_body = CollisionShape3D.new()
	_body.shape = BoxShape3D.new()
	_body.shape.size = Vector3(ride.wide*2,{"110":1.4,"119":2.8,"120":2.4,"122":1.4}[num],ride.half*2)
	_body.position.y = _body.shape.size.y/2+.15
	_body.disabled = true
	body.add_child(_body)
	ride.add_child(body)
	_pose(ride.half)
	ride.reset_physics_interpolation()
	return true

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
	if _bold>0:
		_bold -= dt
		top = minf(top,4.0)
		# 蹭过堵着的车可以，前头站着人不行
		var me := ride.to_local(life.player.global_position)
		if not aboard and absf(me.x)<ride.wide+.6 and me.z<0 and me.z> -ride.half-5: top = 0
	else:
		var me: Vector3 = Vector3(1e6,0,1e6) if aboard else life.world.where()
		var look: Vector2 = flow._look(ride,flow._around(ride.position),me)
		free = minf(free,look.x)
		top = minf(top,look.y)
		_stuck = _stuck+dt if ride.speed<.4 and look.x<3 and room>3 else 0.0
		if _stuck>2.5:
			_stuck = 0
			_bold = 3.0
	if _halt: top = 0
	ride.speed = move_toward(ride.speed,top,dt*(7.0 if top<ride.speed else 2.6))
	var go := minf(minf(ride.speed*dt,maxf(free,0)),maxf(room,0))
	at += go
	flow._roll(ride,go)
	if num=="120": car.roll(go)
	else:
		for w in car.wheels: w.rotation.z = fposmod(w.rotation.z-go/car.radius,TAU)
		if num!="119": car._turn_wheels()
	_pose(ride.half)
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
	super()
	car = null
	_goal = []
	arrived = false
