extends StaticBody3D
## 婴儿车：停在单元门外。在怀里看着它按 E，大人就把你放进去推着走；躺着看天、看楼、看树从头顶过去，往哪边探身就往哪边推。
## 前头横杆上的风车走快了自己转，伸手也能拨；头顶的篷能自己拉上拉下。打挺就抱出来，车留在原地，回家前大人会把它推回去。
## 会走了能自己推，手里的布老虎也能放进去坐。归 出门.gd 管，挂在家的节点下面，位置用世界坐标。
const Sound := preload("res://脚本/东院生气.gd")
const Seat := preload("res://脚本/坐处.gd")
const YOUNG := .16
const HANDLE := .86          ## 推车的人离车正中多远
const EYE := Vector3(0, .86, .07)
const GRIP := Vector3(.17, .98, .52)
const PIN := Vector3(0, .80, -.40)   ## 风车
const TURN := 1.5            ## 车一秒最多拐多少

var trip
var nurse
var life
var home: Node3D
var player: Player
var placed := false
var on := false              # 你坐在里头（nurse.held 照旧是真的，只是不在怀里）
var pushing := false:        # 你自己推着
	set(v):
		pushing = v
		if is_instance_valid(player): player.pushing = v
var hood := 1.0              # 篷拉下来几成
var rider: RigidBody3D = null   # 坐在车里的玩具

var _spot := Transform3D.IDENTITY   # 平时停哪儿
var _want_hood := 1.0
var _spin := 0.0
var _speed := 0.0
var _last := Vector3.INF     # 推车的人上一帧在哪（家里坐标）
var _yaw := 0.0
var _seen := Vector3.INF
var _key := false
var _tried := 0
var _smooth := 0.0
var _hood: Array[Node3D] = []
var _wheels: Array[Node3D] = []
var _vane: Node3D
var _roll := AudioStreamPlayer3D.new()
var _tap := Seat.Mark.new()
var _pull := Seat.Mark.new()

func setup(owner_trip) -> void:
	trip = owner_trip
	nurse = trip.nurse
	life = trip.life
	home = trip.home
	player = trip.player
	name = "婴儿车"
	collision_layer = 0
	collision_mask = 0
	_tap.words = func() -> String: return "拨一下风车"
	_tap.act = flick
	_pull.words = func() -> String: return "推开遮阳篷" if _want_hood > .5 else "拉下遮阳篷"
	_pull.act = func() -> void:
		Foley.play(self,Foley.CLOTH,-11.0,0.9,EYE)
		_want_hood = 0.0 if _want_hood > .5 else 1.0
		nurse._say("篷往后一折，天整个儿露了出来" if _want_hood < .5 else "篷拉下来，光一下子软了", 20, 3)
	add_child(_tap)
	add_child(_pull)
	_build()
	hide()

func _exit_tree() -> void: pushing = false

func _build() -> void:
	var cloth: Color = [Color("4d7f8f"), Color("c8664f"), Color("6f8f5a")][int(life.s.seed) % 3]
	var steel := Color("aeb5b8")
	var s := Shaper.quick()
	# 架子：两根斜撑交叉着，后头翘起来是推把
	for x: float in [-1, 1]:
		s.tube(Vector3(.21 * x, .13, -.33), Vector3(.21 * x, .98, .50), .012, .012, 10, Shaper.CHROME, steel, true)
		s.tube(Vector3(.21 * x, .13, .31), Vector3(.21 * x, .60, -.20), .012, .012, 10, Shaper.CHROME, steel, true)
		s.tube(Vector3(.195 * x, .60, -.20), Vector3(.195 * x, .69, -.40), .011, .011, 10, Shaper.CHROME, steel, true)
	s.tube(Vector3(-.215, .98, .50), Vector3(.215, .98, .50), .017, .017, 14, Shaper.PLAIN, Color("2f3236"), true)
	s.tube(Vector3(-.2, .69, -.40), Vector3(.2, .69, -.40), .017, .017, 14, Shaper.CLOTH, cloth.darkened(.2), true)
	s.tube(Vector3(-.21, .861, .384), Vector3(.21, .861, .384), .011, .011, 10, Shaper.CHROME, steel, true)   # 小孩够得着的横杠
	for z: float in [-.33, .31]: s.tube(Vector3(-.24, .13, z), Vector3(.24, .13, z), .010, .010, 8, Shaper.CHROME, steel, true)
	# 布兜：半躺的椅面、靠背、两边的帮
	var seat := [Vector3(0, .43, -.34), Vector3(0, .40, -.10), Vector3(0, .44, .10), Vector3(0, .86, .34)]
	for i in 3:
		var a: Vector3 = seat[i]
		var b: Vector3 = seat[i + 1]
		var up := (b - a).cross(Vector3.RIGHT).normalized()
		if up.y < 0: up = -up
		for q in [[0.0, cloth.lightened(.45)], [-.022, cloth]]:
			var off: Vector3 = up * q[0]
			s.quad(a + off + Vector3.LEFT * .185, b + off + Vector3.LEFT * .185, b + off + Vector3.RIGHT * .185, a + off + Vector3.RIGHT * .185, up if q[0] == 0.0 else -up, Shaper.CLOTH, q[1])
		for x: float in [-1, 1]:
			var rise := .15 if i < 2 else .09
			var w := Vector3(.19 * x, 0, 0)
			var lift := Vector3(0, rise, 0) if i < 2 else Vector3(0, .05, -.10)
			for t: float in [0.0, .006]:
				var e := Vector3(t * x, 0, 0)
				s.quad(a + w + e, b + w + e, b + w + e + lift, a + w + e + (Vector3(0, .15, 0) if i < 2 else Vector3(0, .15, 0)), Vector3(x if t else -x, 0, 0), Shaper.CLOTH, cloth if t else cloth.lightened(.25))
	s.box(-.13, .28, -.40, .13, .295, -.30, Shaper.PLAIN, Color("3a3e42"))
	for d: float in [-1,1]:
		var x := d*.20
		s.path([Vector3(x,.58,-.34),Vector3(x,.55,-.10),Vector3(x,.59,.10),Vector3(x,.91,.24)],.009,8,Shaper.CLOTH,Color("ffe6bc"))
		var p := Vector3(d*.21,.375,-.09)
		s.tube(p,p+Vector3.RIGHT*d*.025,.039,.032,14,Shaper.METAL,steel,true,Shaper.GLOSS,cloth)
	# 车底的网兜，里头塞着奶瓶和一卷尿布
	s.box(-.18, .17, -.16, .18, .185, .24, Shaper.CLOTH, Color("4a4f55"))
	for q in [[-.18, -.16, -.172, .24], [.172, -.16, .18, .24], [-.18, -.16, .18, -.152], [-.18, .232, .18, .24]]: s.box(q[0], .185, q[1], q[2], .27, q[3], Shaper.CLOTH, Color("565c63"))
	s.tube(Vector3(-.09, .215, -.05), Vector3(-.09, .215, .09), .028, .028, 16, Shaper.GLOSS, Color("f4efe2"), true)
	s.tube(Vector3(-.09, .215, -.08), Vector3(-.09, .215, -.05), .02, .029, 14, Shaper.GLOSS, Color("e59a9a"), true)
	s.box(.0, .19, -.02, .14, .27, .17, Shaper.CLOTH, Color("f4f3ec"))
	s.box(-.002, .215, -.022, .142, .238, .172, Shaper.CLOTH, Color("a9d3e6"))
	s.tube(PIN + Vector3(0, -.115, 0), PIN, .005, .005, 8, Shaper.WOOD, Color("d3ab74"), true)
	_part(self, s, Vector3.ZERO)
	for z: float in [-.33, .31]:
		for x: float in [-1, 1]:
			var w := Shaper.quick()
			w.tube(Vector3(-.016, 0, 0), Vector3(.016, 0, 0), .115, .115, 24, Shaper.PLAIN, Color("2a2c2f"), true)
			w.tube(Vector3(-.019, 0, 0), Vector3(.019, 0, 0), .078, .078, 20, Shaper.PLAIN, Color("d9dcdc"), true)
			for k in 5: w.ell(Vector3(.019 * x, .05 * cos(TAU * k / 5), .05 * sin(TAU * k / 5)), Vector3(.003, .015, .015), 10, 5, Shaper.PLAIN, Color("565c63"))
			_wheels.append(_part(self, w, Vector3(.25 * x, .116, z)))
	# 遮阳篷：四瓣布绕着一根轴折起来、张开去
	for i in 4:
		var rib := Node3D.new()
		rib.position = Vector3(0, .74, .19)
		add_child(rib)
		_hood.append(rib)
		var c := Shaper.quick()
		var wide := .215
		var rows := []
		for k in 9:
			var u := PI * k / 8
			rows.append(Vector3(-cos(u) * wide, 0, 0) + Vector3(0, pow(sin(u), .6) * .40, 0))
		for k in 8:
			var turn := Basis(Vector3.RIGHT, -.42)
			var a: Vector3 = rows[k]
			var b: Vector3 = rows[k + 1]
			var na := Vector3(a.x * 3, a.y, 0).normalized()
			var nb := Vector3(b.x * 3, b.y, 0).normalized()
			c.patch(a, b, turn * b, turn * a, na, nb, turn * nb, turn * na, cloth.lightened(.06 * (i % 2)), Shaper.CLOTH)
			c.patch(a * .988, b * .988, turn * b * .988, turn * a * .988, -na, -nb, -(turn * nb), -(turn * na), cloth.lightened(.35), Shaper.CLOTH)
			c.tube(a, b, .005, .005, 6, Shaper.PLAIN, cloth.darkened(.3))
		_part(rib, c, Vector3.ZERO)
	_vane = Node3D.new()
	_vane.position = PIN + Vector3(0, 0, .012)
	add_child(_vane)
	var v := Shaper.quick()
	for i in 4:
		v.push(Transform3D(Basis(Vector3.BACK, TAU * i / 4), Vector3.ZERO))
		var tint: Color = [Color("e4584a"), Color("f2c443"), Color("4f9fc4"), Color("6bb067")][i]
		for d: float in [1, -1]:
			v.quad(Vector3.ZERO, Vector3(.062, 0, 0), Vector3(.062, .038, .016), Vector3(.012, .030, .012), Vector3(0, -.3, d).normalized(), Shaper.PLAIN, tint if d > 0 else tint.darkened(.15))
		v.pop()
	v.ell(Vector3(0, 0, .006), Vector3(.008, .008, .006), 12, 6, Shaper.GLOSS, Color("fff6e6"))
	_part(_vane, v, Vector3.ZERO)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(.5, .5, .86)
	shape.position = Vector3(0, .27, 0)
	add_child(shape)
	var out := PackedFloat32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var low := 0.0
	for i in 16000:
		low = lerpf(low, rng.randf_range(-1, 1), .10)
		out.append(low * (.8 + .2 * sin(TAU * i / 2000.0)))
	_roll.stream = Sound._pack(out, 16000, true)
	_roll.unit_size = 2
	_roll.max_distance = 20
	_roll.volume_db = -60
	add_child(_roll)
	_fold()

func _part(parent: Node3D, s: Shaper, at: Vector3) -> MeshInstance3D:
	var q := MeshInstance3D.new()
	q.mesh = s.mesh()
	q.position = at
	q.visibility_range_end = 60
	parent.add_child(q)
	return q

func _fold() -> void:
	for i in 4: _hood[i].rotation.x = lerpf(1.05 - .08 * i, .62 - .42 * i, hood)

# ───────── 停在哪儿 ─────────
## 单元门外靠边一点：不堵门，不压马路，推把那头站得下人。找到了返回真
func place() -> bool:
	_tried += 1
	var way = trip.way
	var city = trip.city
	var gate: Vector3 = trip._gate()
	gate.y = 0
	var out: float = (home.global_rotation - city.global_rotation).y
	for r: float in [2.2, 2.8, 3.5, 4.4, 5.5]:
		for k: float in [1.15, -1.15, .85, -.85, 1.4, -1.4, .55, -.55]:
			var q := gate + Vector3(sin(out + k), 0, cos(out + k)) * r
			if trip._road(Vector2(q.x, q.z)) or trip.neighbours.any(func(n): return trip._gap(city.to_local(n.global_position), q) < 1.7): continue
			for turn: float in [out + PI / 2, out - PI / 2, out + PI, out]:
				var b := Basis(Vector3.UP, turn)
				if not [-.45, 0.0, .45, HANDLE].all(func(z): return way.fits(q + b * Vector3(0, 0, z))): continue
				if not trip._open_line(gate, q + b * Vector3(0, 0, HANDLE)): continue
				_spot = Transform3D(Basis(Vector3.UP, city.global_rotation.y + turn), trip._on_ground(city.to_global(q)))
				placed = true
				go_home()
				return true
	return false

func go_home() -> void:
	leave()
	pushing = false
	unseat()
	if not placed: return
	global_transform = _spot
	reset_physics_interpolation()
	_yaw = _spot.basis.get_euler().y
	_rest(true)

func away() -> bool: return placed and global_position.distance_to(_spot.origin) > .4

func _rest(on_ground: bool) -> void:
	collision_layer = 3 if on_ground and visible else 0
	_speed = 0.0

func leave() -> void:
	if not on: return
	on = false
	trip.elsewhere = false

## 推把后头、车位后头站人的地方（市区坐标）
func behind(parked := false) -> Vector3:
	var x := _spot if parked else global_transform
	return trip.city.to_local(x * Vector3(0, 0, HANDLE))

func eye_at() -> Vector3: return global_transform * EYE

# ───────── 按得到的 ─────────
func facing(at: Vector3, off: float, far: float) -> bool:
	var to := at - player.cam.global_position
	return to.length() < far and to.angle_to(-player.cam.global_basis.z) < off

func aim() -> Node3D:
	if not visible or nurse.hands.grasp != null: return null
	if on:
		if facing(global_transform * PIN, .24, .9): return _tap
		var look := (global_basis.inverse() * -player.cam.global_basis.z).normalized()
		return _pull if look.y > .62 else null
	if trip.stage == "遛弯" and nurse.held and not trip.elsewhere and nurse.steps and nurse.steps[0][0] in ["溜达", "走"]: return self if facing(global_transform * Vector3(0, .6, 0), .3, 7.0) else null
	return null

func can_use() -> bool: return prompt() != ""

func prompt() -> String:
	if on or pushing or not visible: return ""
	if nurse.held: return "坐婴儿车"
	return "推婴儿车" if can_push() else ""

func use() -> void:
	if nurse.held: get_in()
	elif can_push(): push_on()

## 正抱着你：走过去，放进车里
func get_in() -> void:
	if on or trip.stage != "遛弯" or not nurse.held: return
	nurse._say("%s：坐车车呀？好，给你扣好带子" % nurse.NAMES[nurse.who.who], 0, 3)
	var rest: Array = nurse.steps
	while rest and rest[0][0] not in ["溜达", "上楼"]: rest.pop_front()
	if rest and rest[0][0] == "上楼": rest = [["溜达"], ["走", "楼下"]] + rest
	trip._path.clear()
	trip._seeking = false
	nurse.steps = [["走", "婴儿车"], ["坐婴儿车"]] + rest
	nurse.t = 0.0
	trip._idle = 9.0
	trip._strayed = false

func flick() -> void:
	_spin = 26.0
	Foley.play(self,Foley.VANE,-12.0,1.0,PIN)
	player.life.change(5, 1.5)
	nurse._say("风车哗啦啦转成了一朵花", 12, 2.5)

# ───────── 大人推着 ─────────
## 出门.gd 的 step 转过来。返回假就是不认识这一步
func step(p, what: Array, dt: float) -> bool:
	var t: float = nurse.t
	match what[0]:
		"坐婴儿车":
			if not visible: nurse._next(); return true
			_bend(p, dt, t / 1.5)
			if t > .7 and not on:
				var old := player.eye()
				unseat()
				on = true
				Foley.play(self,Foley.CLICK,-12.0,0.82,EYE)
				trip.elsewhere = true
				_last = Vector3.INF
				trip.ease_from(old, eye_at())
				_rest(false)
				life.hud._help(10)
				nurse._say("你陷进软软的布兜里，天从篷子边上露出来一块。往哪边探身，就往哪边推", 200, 6)
				if not life.s.has("pram"):
					life.s.pram = true
					player.life.change(5, 5)
					_remember("%s头一回用小车推着我走，树和楼都从头顶上慢慢过去。" % nurse.NAMES[p.who])
			if t > 1.5:
				trip._idle = 0.0
				nurse._next()
		"抱出来", "停婴儿车":
			if what[0] == "停婴儿车" and on:   # 推到车位上，摆正
				global_transform = global_transform.interpolate_with(_spot, 1 - exp(-dt * 5))
				_yaw = global_rotation.y
			_bend(p, dt, t / 1.5)
			if t > .8 and on:
				var old := player.eye()
				leave()
				trip.ease_from(old, p.actor.to_global(nurse.ARMS))
				if what[0] == "停婴儿车": global_transform = _spot
				_yaw = global_rotation.y
				_rest(true)
				life.hud._help(6)
			if t > 1.5: nurse._next()
		_: return false
	return true

func _remember(words: String) -> void: trip.Story.remember(life.s, life.day.date, words)

func _bend(p, dt: float, u: float) -> void:
	trip._keep_down(p, dt)
	nurse.house._turn(p, home.to_local(global_position), dt)
	nurse._idle_pose(p)
	var k := sin(PI * clampf(u, 0, 1))
	p.actor.bend(-.5 * k)
	for i in 2: p.actor.reach(i, Vector3((i * 2 - 1) * .16, lerpf(1.05, .86, k), lerpf(-.3, -.55, k)))

## 大人这一步走完以后调：车顶在他前头，拐弯慢慢拐
func follow(p, dt: float) -> void:
	if not on or dt <= 0 or nurse.steps.is_empty() or nurse.steps[0][0] in ["坐婴儿车", "抱出来", "停婴儿车"]: return
	var base: float = home.global_rotation.y
	if _last == Vector3.INF:
		_last = home.to_local(global_transform * Vector3(0, 0, HANDLE))
		_last.y = p.at.y
	# 对着哪边才走得动：先把车头拐过来
	var turned := rotate_toward(_yaw, p.yaw + base, dt * TURN)
	var ahead := home.global_basis.inverse() * Vector3(-sin(turned), 0, -cos(turned))
	var move: Vector3 = p.at - _last
	var flat := move.slide(Vector3.UP)
	if flat.length() > 1.0: flat = Vector3.ZERO   # 挪了地方，不是走的
	var k := clampf(flat.normalized().dot(ahead) * 1.6 - .5, 0, 1) if flat.length() > .0005 else 0.0
	var to: Vector3 = _last + flat * k + Vector3.UP * move.y if move.length() < 2 else p.at
	if nurse.leaning and k > 0 and not _clear(home.to_global(to + ahead * (HANDLE + .2))) and _clear(home.to_global(_last + ahead * HANDLE)):
		to = Vector3(_last.x, to.y, _last.z)   # 车头顶着东西了
		nurse._say("车轱辘咯噔一下，顶住了，往别处推", 12, 2)
	var was := home.to_global(_last) + Basis(Vector3.UP, _yaw) * Vector3(0, 0, -HANDLE)
	if not _clear(home.to_global(to + ahead * HANDLE)) and _clear(was):
		# 这一拐车身要甩到墙上：车原地转，人绕到后头去；人也绕不开就先不动
		var round_: Vector3 = home.to_local(was) - ahead * HANDLE
		if _clear(home.to_global(round_)): to = Vector3(round_.x, to.y, round_.z)
		elif nurse.leaning:
			turned = _yaw
			ahead = home.global_basis.inverse() * Vector3(-sin(turned), 0, -cos(turned))
			to = Vector3(_last.x, to.y, _last.z)
	p.at = to
	p.yaw = turned - base
	_settle(home.to_global(p.at + ahead * HANDLE), turned, dt)
	p.actor.position = p.at
	p.actor.rotation.y = p.yaw
	for i in 2: p.actor.reach(i, p.actor.to_local(global_transform * Vector3((i * 2 - 1) * GRIP.x, GRIP.y, GRIP.z)))
	_last = p.at

func _clear(g: Vector3) -> bool:
	var q: Vector3 = trip.city.to_local(g)
	return trip.way.fits(Vector3(q.x, 0, q.z))

## 车摆到这儿：四个轱辘贴着地，过坎时颠一下
func _settle(at: Vector3, yaw: float, dt: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	var front := _ground(at + b * Vector3(0, 0, -.33))
	var rear := _ground(at + b * Vector3(0, 0, .31))
	var pitch := clampf(atan2(front - rear, .64), -.3, .3)
	var ease_ := 1 - exp(-dt * 14)
	_smooth = lerp_angle(_smooth, pitch, ease_)
	var y := (front + rear) / 2
	at.y = lerpf(global_position.y, y, ease_) if absf(global_position.y - y) < 1 else y
	var moved := (at - global_position).slide(Vector3.UP)
	var run := moved.dot(b * Vector3.FORWARD)
	if moved.length() > 1: run = 0.0
	global_transform = Transform3D(b * Basis(Vector3.RIGHT, _smooth), at)
	_yaw = yaw
	_speed = lerpf(_speed, run / dt, 1 - exp(-dt * 8))
	for w in _wheels: w.rotate_x(-run / .115)

func _ground(g: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(g + Vector3.UP * .8, g + Vector3.DOWN * 1.5, 1, [player.get_rid(), get_rid()])
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if hit and hit.normal.y > .6 else global_position.y

# ───────── 自己推 ─────────
func can_push() -> bool:
	if not visible or on or pushing or nurse.held or player.held or nurse.hands.grasp != null or not nurse.toddle.walker() or nurse.toddle.low or nurse.toddle.carrying: return false
	return player.global_position.distance_to(global_position) < 1.25

func push_on() -> void:
	pushing = true
	_key = true
	_seen = Vector3.INF
	_rest(false)
	life.hud._help(10)
	# 绕到推把那头去
	var old := player.eye()
	var behind_ := global_transform * Vector3(0, 0, .70)
	if _clear(behind_):
		player.global_position = Vector3(behind_.x, player.global_position.y, behind_.z)
		player._slip = old - player.eye()
	player.look_to(global_rotation.y, player._pitch)
	nurse._say("你两手举得高高的，抓住底下的横杠。W 往前推，转头就拐弯，再按一下 E 撒手", 200, 5)
	if life.s.has("pushed"): return
	life.s.pushed = true
	player.life.change(5, 6)
	_remember("我不肯坐车了，非要自己推，车比我还高。")

func let_go() -> void:
	if not pushing: return
	pushing = false
	player.full = ""
	_rest(true)

func _push(dt: float) -> void:
	var down: bool = nurse.hands._key_down()
	if player.held or player.crawling or player.locked or down and not _key or global_position.distance_to(player.global_position) > 1.6:
		_key = down
		return let_go()
	_key = down
	var turned := rotate_toward(_yaw, player.facing(), dt * 2.2)
	var b := Basis(Vector3.UP, turned)
	var at := player.global_position + b * Vector3(0, 0, -.70)
	if _seen.is_finite() and not _clear(player.global_position + b * Vector3(0, 0, -.95)) and _clear(_seen + Basis(Vector3.UP, _yaw) * Vector3(0, 0, -.70)):
		player.global_position = Vector3(_seen.x, player.global_position.y, _seen.z)   # 车顶着东西，人也过不去
		player.velocity *= Vector3.UP
		return
	_seen = player.global_position
	_settle(at, turned, dt)
	if nurse.who != null and fmod(trip._out, 20.0) < dt and _speed > .3: nurse._say("%s在后头虚扶着：慢点儿，看着路" % nurse.NAMES[nurse.who.who], 30, 3)

# ───────── 让玩具坐车 ─────────
func wants(toy) -> String:
	if on or not visible or rider != null or toy.outdoors or player.held and not nurse.held: return ""
	return "放进车里" if facing(global_transform * Vector3(0, .6, 0), .4, 1.5) else ""

func take(toy) -> bool:
	if wants(toy) == "": return false
	nurse.hands.let_loose()
	rider = toy
	toy.hold_still(false)
	toy.settle(true)
	player.life.change(5, 3)
	nurse._say("%s稳稳当当坐进了车里" % toy.title, 0, 3)
	return true

## 有人要坐、要收车了：玩具先拿走，回家等着
func unseat() -> void:
	if is_instance_valid(rider) and rider != nurse.hands.grasp: rider.put(home.to_global(rider.lay_at))
	rider = null

# ───────── 每一帧（出门.gd 调） ─────────
func tick(dt: float, close: bool) -> void:
	var a: float = life.years()
	var show_ := close and placed and a >= YOUNG and a < 3
	if show_ != visible:
		visible = show_
		if not show_ and not on: go_home()
		_rest(show_)
	if not visible: return
	if rider != null:
		if not is_instance_valid(rider) or rider == nurse.hands.grasp or not rider.firm: rider = null
		else: rider.global_transform = global_transform * Transform3D(Basis(Vector3.RIGHT, .5), Vector3(0, .53, .03))
	if pushing: _push(dt)
	hood = move_toward(hood, _want_hood, dt * 1.6)
	_fold()
	_spin = maxf(_spin * exp(-dt * .9), absf(_speed) * 9.0)
	_vane.rotate_z(_spin * dt)
	if not on and not pushing: _speed = 0.0
	_roll.volume_db = lerpf(-46, -20, clampf(absf(_speed) / 1.4, 0, 1))
	if absf(_speed) > .08 and not _roll.playing: _roll.play()
	elif absf(_speed) < .04 and _roll.playing: _roll.stop()

## 坐在里头时眼睛跟着车走
func carry(dt: float) -> void:
	if not on: return
	var turn := angle_difference(_eye_yaw, _yaw) if _eye_yaw < INF else 0.0
	_eye_yaw = _yaw
	player.carried(eye_at() + Vector3.UP * .003 * sin(trip._out * 31) * clampf(absf(_speed), 0, 1), 0.0 if nurse.leaning else turn, dt)
	player.body_yaw = _yaw   # 身子跟着车，头随便转
	player.life.change(5, dt * .05)

var _eye_yaw := INF

func help() -> Dictionary: return {"W":"往前推", "鼠标左右":"拐弯", "E":"撒手", "按住空格":"哭"} if pushing else {"W A D":"探身，往那边推", "E":"拨风车、拉遮阳篷", "按住 S":"抱出来", "不动":"睡一觉", "按住空格":"哭"}

## 摇摇晃晃地推着，篷拉下来，就爱犯困
func cosy() -> bool: return on and hood > .5 and player.life.data.needs[3] < 70

func nap() -> void:
	player.life.change(3, 35)
	life.day.advance_time(.5)
	nurse._say("你在车里睡了小半个钟头，醒来身上多盖了件外套", 0, 4)
