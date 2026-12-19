extends Node3D
## 东院老树下。局部 +Z 朝前，两只猫分别从窝的两侧出发，回窝时并排趴下。
@export var ginger := false

enum State { NAP, WALK, WATCH, SNIFF, RETURN }
const CREAM := Color("fff4dc")
const GOLD := Color("eda54c")
const STRIPE := Color("c77933")
const PINK := Color("e69484")
const INK := Color("38251f")

var body: MeshInstance3D
var head: MeshInstance3D
var eyes: MeshInstance3D
var tail: MeshInstance3D
var legs: Array[MeshInstance3D] = []
var home: Vector3
var target: Vector3
var state := State.NAP
var timer := 0.0
var stops := 0
var time := 0.0
var stride := 0.0
var rise := 0.0
var attention := 0.0
var cuddle := 0.0
var companion: Node3D
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	home = position
	companion = get_node("../橘猫") if not ginger else null
	cuddle = 1.0 if companion else 0.0
	timer = 22.0 if ginger else 12.0
	time = 1.7 if ginger else 0.0
	_make_cat()
	_pose(0.0, Vector3.ZERO)

func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam and global_position.distance_squared_to(cam.global_position) > 45 * 45:
		return
	time += dt
	_step(dt)
	_pose(dt, to_local(cam.global_position) if cam else Vector3.ZERO)

func _step(dt: float) -> void:
	timer -= dt
	match state:
		State.NAP:
			rotation.y = rotate_toward(rotation.y, 0, dt * 4)
			if absf(angle_difference(rotation.y, 0.0)) < 0.1:
				rise = move_toward(rise, 0, dt * 1.6)
			if timer <= 0:
				stops = rng.randi_range(1, 2 if ginger else 4)
				_roam()
		State.WATCH, State.SNIFF:
			if timer <= 0:
				if stops > 0:
					_roam()
				else:
					state = State.RETURN
					target = home
		State.WALK, State.RETURN:
			rise = move_toward(rise, 1, dt * 1.7)
			var offset := target - position
			var yaw := atan2(offset.x, offset.z)
			if rise < 1:
				return
			rotation.y = rotate_toward(rotation.y, yaw, dt * 3.6)
			if absf(angle_difference(rotation.y, yaw)) > 0.1:
				return
			var distance := minf(offset.length(), dt * (0.48 if ginger else 0.66))
			position = position.move_toward(target, distance)
			stride += distance * TAU / 0.44
			if position.is_equal_approx(target):
				position = target
				if state == State.RETURN:
					state = State.NAP
					timer = rng.randf_range(24, 38) if ginger else rng.randf_range(14, 24)
				else:
					state = State.SNIFF if rng.randf() < 0.55 else State.WATCH
					timer = rng.randf_range(2, 5)

func _roam() -> void:
	# 院内空地，避开树干、砖路和门口。回程也沿各自一侧走。
	stops -= 1
	state = State.WALK
	target = home + Vector3(rng.randf_range(-1.2, -0.65) if ginger else rng.randf_range(0.8, 5.6),
			0, rng.randf_range(-5.4, 4.8))

func _pose(dt: float, viewer: Vector3) -> void:
	var near := viewer.length_squared() > 0 and viewer.length_squared() < 12.25
	attention = move_toward(attention, float(near), dt * 2.5)
	var resting := 1.0 - rise
	var walking := state in [State.WALK, State.RETURN] and rise >= 1 and absf(
			angle_difference(rotation.y, atan2(target.x-position.x, target.z-position.z))) < 0.1
	var sniff := state == State.SNIFF and not near
	var bob := absf(sin(stride)) * 0.009 if walking else 0.0
	body.position.y = 0.086 + rise * 0.112 + bob
	body.scale.y = 1.0 + sin(time * 2.6) * 0.018
	var lift := lerpf(0.015 if ginger else 0.074, 0.098, attention)
	head.position = Vector3(0, body.position.y + lerpf(lift, 0.064, rise), 0.188)
	var yaw := 0.22 * sin(time * 1.6)
	var pitch := -0.08
	if near:
		yaw = clampf(atan2(viewer.x, viewer.z), -1.15, 1.15)
		pitch = -clampf(atan2(viewer.y - head.position.y, Vector2(viewer.x,viewer.z).length()), -0.25, 0.85)
	elif sniff:
		pitch = 0.85
	elif walking:
		yaw = 0
	var blend := 1.0 - exp(-dt * 6)
	head.position.y -= 0.14 * maxf(head.rotation.x, 0.0)
	head.rotation.x = lerpf(head.rotation.x, pitch, blend)
	head.rotation.y = lerpf(head.rotation.y, yaw, blend)
	head.rotation.z = resting * (0.74 if ginger else -0.14) * (1 - attention)
	eyes.scale.y = 0.08 if (ginger and resting > 0.8 and not near) or fmod(time, 4.7) < 0.14 else 1.0
	tail.position = Vector3(0, body.position.y - 0.024, -0.17)
	tail.rotation.x = rise * (1.0 + 0.15 * sin(time * 2))
	tail.rotation.y = (1 if ginger else -1) * (0.8 * resting + 0.24 * sin(time * 2.4))
	if companion:
		var together: bool = state == State.NAP and companion.state == State.NAP and companion.rise < 0.1
		cuddle = move_toward(cuddle, resting if together else 0.0, dt * 3)
	for i in 4:
		var leg := legs[i]
		var front := i < 2
		var swing := sin(stride) * (1 if i in [0, 3] else -1) if walking else 0.0
		leg.position.y = body.position.y - 0.018
		var fold := acos(clampf((leg.position.y - .022) / .158, 0, 1))
		leg.rotation.x = (-fold if front else fold) + swing * 0.46
		# 白猫把靠里的前爪搭在橘猫身上。
		if not ginger and i == 0:
			leg.position.z = .119 - .065 * cuddle
			leg.position.y += .029 * cuddle
			leg.rotation.z = -2.08 * cuddle
			leg.rotation.x *= 1 - cuddle

func _make_cat() -> void:
	var coat := GOLD if ginger else CREAM
	var s := Shaper.new()
	s.ell(Vector3.ZERO, Vector3(.098,.089,.212), 20, 12, 0, coat)
	s.ell(Vector3(0,-.014,.12), Vector3(.085,.073,.083), 14, 9, 0, CREAM)
	if ginger:
		for i in 5:
			s.ell(Vector3(0,.012,(i-2)*.052), Vector3(.097,.081,.014) * (1.0 - absf(i-2)*.038), 16, 10, 0, STRIPE)
	else:
		s.ell(Vector3(.039,.048,-.066), Vector3(.054,.041,.082), 16, 10, 0, GOLD)
		s.ell(Vector3(-.022,.054,.078), Vector3(.043,.032,.046), 14, 9, 0, GOLD)
	body = s.build("身")
	add_child(body)
	s = Shaper.new()
	s.ell(Vector3.ZERO, Vector3(.091,.078,.078), 20, 14, 0, coat)
	s.ell(Vector3(0,.052,.01), Vector3(.066,.029,.05), 16, 9, 0, GOLD)
	for side in [-1.0,1.0]:
		var base := Vector3(.052*side,.046,0)
		var tip := Vector3(.079*side,.127,.004)
		s.tube(base, tip, .037,.004, 9, 0, GOLD)
		s.tube(base + Vector3(0,.009,.018),tip + Vector3(-.004*side,-.012,.007),.02,.002,8,0,PINK)
		s.ell(Vector3(.018*side,-.026,.064), Vector3(.029,.023,.023), 12, 8, 0, CREAM)
		for j in 3:
			s.tube(Vector3(.025*side,-.024,.081), Vector3(.119*side,-.042+j*.017,.095),.0012,.0003,4,0,CREAM)
	for i in [-1,0,1]:
		s.tube(Vector3(i*.026,.063,.042),Vector3(i*.019,.036,.069),.006,.002,6,0,STRIPE)
	s.ell(Vector3(0,-.013,.086), Vector3(.012,.008,.007), 10, 6, 0, PINK)
	head = s.build("头")
	add_child(head)
	s = Shaper.new()
	for side in [-1,1]:
		s.at(side*.037,0,.069,side*.35)
		s.ell(Vector3.ZERO,Vector3(.019,.015,.007),14,8,0,INK)
		s.ell(Vector3(0,0,.003),Vector3(.016,.012,.006),14,8,0,Color("c8a64c"))
		s.ell(Vector3(0,0,.008),Vector3(.005,.012,.003),10,6,0,INK)
		s.ell(Vector3(-.004,.005,.011),Vector3.ONE*.003,8,5,0,Color.WHITE)
		s.pop()
	eyes = s.build("眼睛")
	eyes.position.y = .009
	head.add_child(eyes)
	for i in 4:
		s = Shaper.new()
		s.tube(Vector3.ZERO,Vector3(0,-.157,0),.032,.019,10,0,coat)
		s.ell(Vector3(0,-.158,.01),Vector3(.025,.022,.035),12,8,0,CREAM)
		var leg := s.build("腿%d" % i)
		leg.position = Vector3(-.047 if i%2 == 0 else .047,0,.119 if i<2 else -.116)
		legs.append(leg)
		add_child(leg)
	s = Shaper.new()
	var p := Vector3.ZERO
	for i in 10:
		var q := p + Vector3(0,.003 * maxf(i-5,0),-.031)
		s.tube(p,q,.021-i*.0006,.0204-i*.0006,10,0,GOLD if i%3 else STRIPE)
		p = q
	s.ell(p,Vector3.ONE*.016,10,6,0,CREAM)
	tail = s.build("尾巴")
	add_child(tail)
