extends "res://脚本/上学路.gd"
## 抱着孩子出远门坐的车：出院回家时停在医院外头，开到家附近的路边。手头宽裕的自己开，别的人家打车。
## 怎么选路、靠边、看灯、让车都跟 上学路.gd 一样，这里只管谁坐哪儿、什么时候上下。什么时候叫车由 出门.gd 定。
const TAXI := Color("2f8f86")
const SEATS := {"开":Vector3(-.37, .68, .0), "前":Vector3(.37, .68, .0), "后":Vector3(.345, .68, .92)}
const LOW := .18            # 出租车是轿车，坐得比自家的越野低

var outing                  # 出门.gd
var holder: Node3D          # 抱着你的那个人
var taxi := true
var _cabbie: Actor

func prepare(owner_outing) -> void:
	outing = owner_outing
	setup(outing.life)
	name = "出门的车"
	process_physics_priority = 11   # 排在 上学路.gd 后头：它每帧把钟拨回平常的快慢

func _pupil() -> bool: return true
func reset() -> void: pass
func _refresh_spot() -> void:
	if not _body: return
	var q: Vector3 = ride.to_local(life.player.global_position)
	if not _parked() or aboard: _body.disabled = true
	elif absf(q.x) > ride.wide + .35 or absf(q.z) > ride.half + .35: _body.disabled = false

## 从 from 附近的路边到 to 附近的路边（村庄坐标）。没有路就是假
func bring(from: Vector2, to: Vector2, own: bool) -> bool:
	_drop()
	var theirs := kerbs(from, 2)
	var r := _best_route(theirs, kerbs(to, 3), to)
	if r.is_empty():
		for one in kerbs(to, 600, 3):
			r = _best_route(theirs, [one], to)
			if not r.is_empty(): break
	if r.is_empty(): return false
	_routes = {"回": r}
	trip = "回"
	by = "开车"
	taxi = not own
	ride = Street.Actor.new()
	ride.edge = -1
	ride.name = "接你回家的车"
	ride.kind = "car"
	ride.half = 2.32
	ride.wide = .945
	flow.add_child(ride)
	flow.guests.append(ride)
	at = r.stop
	state = "等"
	_door = 1.0
	_arrived = false
	_halt = false
	_shell(false)
	if taxi:
		_cabbie = _person(Vector3.ZERO, Looks.look(0, "开出租的", 0, 1, 44, int(life.s.seed) + 9))
		sit_in(_cabbie, "开")
		_cabbie.hide()
	var body := StaticBody3D.new()
	_body = CollisionShape3D.new()
	_body.shape = BoxShape3D.new()
	_body.shape.size = Vector3(ride.wide * 2, 1.6, ride.half * 2)
	_body.position.y = .9
	_body.disabled = true
	body.add_child(_body)
	ride.add_child(body)
	_pose(ride.half)
	ride.reset_physics_interpolation()
	return true

func _shell(inside: bool) -> void:
	_furnish("出租" if taxi else "越野", inside)
	if taxi:
		ride.set_instance_shader_parameter("coat", Color("f2b23c"))
		ride.set_instance_shader_parameter("trim", TAXI)
	else: ride.set_instance_shader_parameter("coat", COAT)
	ride.set_instance_shader_parameter("crew", 1.0 if taxi and not inside else .3)   # 坐着真人时只要亮灯
	ride.set_instance_shader_parameter("plate", 208.0 if taxi else 77.0)
	if _cabbie: _cabbie.visible = inside

func sit_in(a: Node3D, where: String) -> void:
	if a.get_parent() != ride: a.reparent(ride, false)
	var q: Vector3 = SEATS[where]
	_sit(a, q.x, q.y - (LOW if taxi else 0.0), q.z)
	a.show()
	if where == "后": a.rotation.y = -.45   # 侧一点坐，你看得见窗外
	if where == "开":
		a.reach(0, Vector3(-.15, 1.18, -.46))
		a.reach(1, Vector3(.15, 1.18, -.46))
	a.reset_physics_interpolation()

## 车门外头站人的地方（世界坐标）
func beside() -> Vector3: return ride.to_global(Vector3(ride.wide + .72, 0, .7))

func start_off(who_holds: Node3D) -> void:
	holder = who_holds
	aboard = true
	state = "走"
	_halt = false
	_view = life.player.third_person
	life.player.third_person = false
	life.player.look_to(ride.global_rotation.y - .95, 0)
	ride.set_meta("yaw", ride.rotation.y)
	_shell(true)
	outing.ease_from(life.player.eye(), eye_at())

## 坐在车里时你的眼睛在哪（世界坐标）
func eye_at() -> Vector3: return ride.to_global(holder.transform * outing.nurse.ARMS)

func _release() -> void:
	aboard = false
	life.player.third_person = _view
	if is_instance_valid(ride): _shell(false)

func _drop() -> void:
	if outing: outing.unload()
	super()
	_cabbie = null

func leave() -> void: outing.alight.call_deferred(false)
func _reached() -> void: outing.alight.call_deferred(true)

## 眼皮合上再睁开，车已经快到了
func skip() -> void:
	var to: float = _routes[trip].goal - 150
	if state != "走" or to < at + 100: return
	_clock((to - at) / TRAFFIC)
	at = to
	ride.speed = 8.0
	_pose(ride.half)
	ride.reset_physics_interpolation()
	_carry(0.0)
	life.player.reset_physics_interpolation()
	life.world.city.follow(life.player.global_position)

func _physics_process(dt: float) -> void:
	if life == null or not is_instance_valid(ride) or life.world.dream.state != Dream.AWAKE: return
	if outing.stage == "回家": life.day.pace = WALK_PACE   # 照平常走，几公里路要开掉大半天
	var shift: Vector3 = -life.world.origin()
	if flow.position!=shift: flow.position = shift  # 没变就别写，见 街上.gd
	if state == "离" and (at >= _routes[trip].total - ride.half - 1 or _to(ride.position) > 250): return _drop()
	_door = move_toward(_door, 1.0 if _parked() else 0.0, dt * 1.3)
	_drive(dt)
	if not is_instance_valid(ride): return
	_refresh_spot()
	if aboard: _carry(dt)

func _carry(dt: float) -> void:
	var yaw := ride.rotation.y
	var turned := 0.0 if dt == 0 else angle_difference(ride.get_meta("yaw", yaw), yaw)
	ride.set_meta("yaw", yaw)
	life.player.third_person = false
	life.player.carried(ride.position - life.world.origin() + ride.basis * (holder.transform * outing.nurse.ARMS), turned, dt)
