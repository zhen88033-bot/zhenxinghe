extends "res://脚本/出动车.gd"
## 物流园的货车和送外卖的电动车：选路、跟车、看灯和出动车一样，只是没有警笛，红灯老实停。
## 货车能从园区车位开出大门再上路，回来也开进院子停好，见 dispatch 的 yard。
const Riding := preload("res://脚本/骑行造型.gd")
const BRAND := Color("e07b2a")

## 出动车.gd 要问车身有没有警笛、轮子转多少；这里的车身就是 ride 自己
class Shell extends Node3D:
	var siren := false
	var dazzle := false
	var flow
	func roll(_go: float) -> void: pass

var freight := ""        ## 货车、骑手
var _figure: Array[Node] = []

func _length_of() -> float: return 2.95 if freight=="货车" else 0.95

## 从 from 开到 to（村庄坐标的平面）。yard 是起步前在院子里走的几个点，最后一个在大门口。开不到返回假
func dispatch(kind: String, from: Vector2, to: Vector2, yard: Array = []) -> bool:
	_drop()
	freight = kind
	num = "120"   # 只为走 car.roll 那条路
	var r := {}
	var starts := kerbs(from,1)+kerbs(from,3)
	for end in kerbs(to,3):
		for start in starts:
			r = _best_route([start],[end],to)
			if not r.is_empty(): break
		if not r.is_empty():
			_goal = end
			break
	if r.is_empty(): return false
	if yard: r = _splice(r,yard,true)
	return _install_dispatch(kind,r,_goal)

## 供货专用：村口真实道路被地图细分成8米的小边，原 kerbs 只找长边不能停靠。
## 农场有自己的硬地装卸点，因此允许从短边加入，仍严格使用机动车允许的有向边与真实路网。
func _supply_starts(from: Vector2,rural: bool, yard:=false) -> Array:
	var picks := []
	var seen := {}
	# 对真实街道靠站位先保留原有算法；工业园短分段另外从真实边严格取样。
	if not rural:
		for q in kerbs(from,45,2):
			var gap: float = _spot_of(q).distance_to(from)
			if gap<=340:
				picks.append([gap,q])
				seen[q[0]]=true
	var tile := Vector2i((from/Street.Network.TILE).floor())
	for x in range(-1,2):
		for z in range(-1,2):
			for i in flow.net.tiles.get(tile+Vector2i(x,z),[]):
				for e in [i*2,i*2+1]:
					if seen.has(e) or not flow._allowed(e,false): continue
					if maxf(flow.levels[e>>1].x,flow.levels[e>>1].y)>.25: continue
					var p: Vector2 = flow._start(e)
					var span: float = p.distance_to(flow._start(e^1))
					if span<.5: continue
					var along := clampf((from-p).dot(flow._direction(e)),.1,span-.1)
					var gap: float = (p+flow._direction(e)*along).distance_to(from)
					if gap>(45.0 if rural or yard else 340.0): continue
					if not rural and not yard:
						var found := false
						for shift in [0.0,-2.0,2.0,-4.0,4.0,-8.0,8.0]:
							var m: float = along+shift
							if m<.2 or m>span-.2 or not flow.cross.usable(e,m,false): continue
							along=m;found=true;break
						if not found: continue
					picks.append([(p+flow._direction(e)*along).distance_to(from),[e,along]])
	picks.sort_custom(func(a,b):return a[0]<b[0])
	var out := []
	for i in mini(70,picks.size()): out.append(picks[i][1])
	return out

## 只验证和返回路线，不生成车、不扣货。不能把不通的路线接到几百米外假装连通。
func supply_plan(from: Vector2,to: Vector2,rural:=false, yard_out: Array = [],yard_in: Array = []) -> Dictionary:
	freight = "货车"
	var starts := _supply_starts(from,rural,not yard_out.is_empty())
	if starts.size()>12: starts.resize(12)
	var ends := _supply_starts(to,false,not yard_in.is_empty())
	for end in ends:
		if _spot_of(end).distance_to(to)>(45.0 if yard_in else 340.0): continue
		for start in starts:
			if _spot_of(start).distance_to(from)>(45.0 if rural or yard_out else 340.0): continue
			var r := _best_route([start],[end],to)
			if r.is_empty(): continue
			if yard_out:
				if _sample(r,r.stop+11).distance_to(yard_out[-1])>45: continue
				r = _splice(r,yard_out,true)
			if yard_in:
				if _sample(r,r.goal-11).distance_to(yard_in[0])>45: continue
				r = _splice(r,yard_in,false)
			if r.goal-r.stop<5: continue
			return {route=r,goal=end,meters=r.goal-r.stop}
	return {}

func supply_spawn(plan: Dictionary) -> bool:
	if plan.is_empty() or not plan.has("route"): return false
	_drop()
	return _install_dispatch("货车",plan.route,plan.goal)

func supply_hold() -> void:
	if ride:
		state = "等"
		ride.speed = 0.0
		arrived = false
		crewed(false)

func supply_resume() -> void:
	if ride:
		state = "走"
		arrived = false
		_halt = false
		ride.speed = 1.0
		crewed(true)

## 只给已发出的供货单离屏推进；调用者负责可见性与到货验收，不能凭空入库存。
func supply_advance(meters: float) -> void:
	if not ride or _routes.is_empty() or state!="走": return
	var r: Dictionary = _routes["去"]
	at = clampf(maxf(at,meters),r.stop,r.goal)
	_pose(ride.half)
	ride.reset_physics_interpolation()

func _install_dispatch(kind: String,r: Dictionary,goal: Array) -> bool:
	freight = kind
	num = "120"
	_goal = goal
	_routes = {"去":r}
	trip = "去"
	by = "开车"
	ride = Street.Actor.new()
	ride.edge = -1
	ride.name = "物流的车"
	ride.kind = "car"
	ride.half = _length_of()
	ride.wide = 1.05 if kind=="货车" else 0.4
	flow.add_child(ride)
	flow.guests.append(ride)
	car = Shell.new()
	ride.add_child(car)
	if kind=="货车": paint(ride)
	else:
		ride.limbs = Riding.assemble(ride,20)
		ride.radius = Riding.wheel_radius(ride.limbs)
		for n in ride.get_children():
			if n!=car and not (n is MeshInstance3D and n.mesh==Riding.Bikes.crate()): _figure.append(n)
	at = r.stop
	state = "走"
	arrived = false
	_arrived = false
	_halt = false
	_stuck = 0.0
	ride.speed = 1.0
	var body := StaticBody3D.new()
	_body = CollisionShape3D.new()
	_body.shape = BoxShape3D.new()
	_body.shape.size = Vector3(ride.wide*2,2.4 if kind=="货车" else 1.2,ride.half*2)
	_body.position.y = _body.shape.size.y/2+.12
	_body.disabled = true
	body.add_child(_body)
	ride.add_child(body)
	_pose(ride.half)
	ride.reset_physics_interpolation()
	return true

## 送完回去。yard 是进了大门以后在院子里走的几个点
func home(to: Vector2, yard: Array = []) -> bool:
	if not onward(to,false): return false
	if yard: _routes["去"] = _splice(_routes["去"],yard,false)
	return true

static func paint(m: MeshInstance3D) -> void:
	m.mesh = Street.Models.Vehicle.model("货车").mesh
	m.set_instance_shader_parameter("coat",BRAND)
	m.set_instance_shader_parameter("plate",36.0)
	m.set_instance_shader_parameter("crew",1.0)
	for side: float in [-1,1]:
		preload("res://脚本/搬货.gd").text(m,"枕星物流",Vector3(side*1.07,2.12,1.0),0.46,Color("2b3346"),side*PI/2,90)

## 把院子里的一段接在路线前头（out）或后头。路线里 stop、goal 是第几米，跟着改
func _splice(r: Dictionary, yard: Array, out: bool) -> Dictionary:
	var pts: Array = []
	var speeds: Array = []
	var cut: float = r.stop+11 if out else r.goal-11
	if out:
		for p in yard:
			pts.append(p)
			speeds.append(4.0)
		pts.append(_sample(r,cut))
		speeds.append(r.speeds[clampi(r.acc.bsearch(cut)-1,0,r.speeds.size()-1)])
		for i in r.pts.size():
			if r.acc[i]>cut+0.5:
				pts.append(r.pts[i])
				speeds.append(r.speeds[i])
	else:
		for i in r.pts.size():
			if r.acc[i]<cut-0.5:
				pts.append(r.pts[i])
				speeds.append(r.speeds[i])
		pts.append(_sample(r,cut))
		speeds.append(4.0)
		for p in yard:
			pts.append(p)
			speeds.append(4.0)
	var acc := PackedFloat32Array()
	var total := 0.0
	for i in pts.size():
		if i: total += pts[i-1].distance_to(pts[i])
		acc.append(total)
	var n := r.duplicate()
	n.pts = PackedVector3Array(pts)
	n.acc = acc
	n.speeds = PackedFloat32Array(speeds)
	n.total = total
	if out:
		n.stop = _length_of()*0.75
		n.stop_pull = 0.0
		n.goal = r.goal+(total-r.total)
	else:
		n.goal = total-_length_of()*0.75
		n.goal_pull = 0.0
	return n

## 司机、骑手下来了没有
func crewed(on: bool) -> void:
	if not is_instance_valid(ride): return
	if freight=="货车": ride.set_instance_shader_parameter("crew",1.0 if on else 0.0)
	for n in _figure: if is_instance_valid(n) and n is Node3D: n.visible = on

func _drop() -> void:
	super()
	_figure.clear()


# 货运沿用停车后启用碰撞、长时间受阻后低速挪车的规则。
func _refresh_spot() -> void:
	if not _body: return
	var q: Vector3 = ride.to_local(life.player.global_position)
	if not _parked() or aboard: _body.disabled = true
	elif absf(q.x)>ride.wide+.35 or absf(q.z)>ride.half+.35: _body.disabled = false

func _traffic(room: float, dt: float) -> Vector2:
	var top := INF
	var free := INF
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
	return Vector2(free,top)
