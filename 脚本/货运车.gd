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
