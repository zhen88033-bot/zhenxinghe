extends Node3D
## 东院老树下。局部 +Z 朝前，两只猫分别从窝的两侧出发，回窝时并排趴下。
@export var ginger := false

enum State { NAP, WALK, WATCH, SNIFF, RETURN }
const CREAM := Color("fff9ef")
const GOLD := Color("eeb365")
const STRIPE := Color("c77933")
const PINK := Color("e69484")
const INK := Color("38251f")

var sitting := 0.0
var glance := 1.0
var openness := 0.0
var ears: Array[MeshInstance3D] = []
var body: MeshInstance3D
var head: MeshInstance3D
var lids: MeshInstance3D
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
	openness = 0.0 if ginger else 1.0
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
			if rise < 1 or sitting > 0:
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
					if state == State.WATCH:
						Foley.animal(self, Foley.CAT, 1.08 if ginger else .96)
						glance = rng.randf_range(.92, 1.28) * (-1 if rng.randf() < .5 else 1)
						timer = rng.randf_range(4, 6)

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
	var walking := state in [State.WALK, State.RETURN] and rise >= 1 and sitting == 0 and absf(
			angle_difference(rotation.y, atan2(target.x-position.x, target.z-position.z))) < 0.1
	var sniff := state == State.SNIFF and not near
	var bob := absf(sin(stride)) * 0.009 if walking else 0.0
	sitting = move_toward(sitting, float(state == State.WATCH), dt * 1.8)
	var sit := smoothstep(0, 1, sitting)
	body.rotation.x = -.62 * sit
	body.position.y = .089 + rise * .109 + bob - .043 * sit
	body.scale.y = 1.0 + sin(time * 2.6) * 0.018
	var lift := lerpf(0.015 if ginger else 0.074, 0.098, attention)
	head.position = Vector3(0, body.position.y + lerpf(lift, 0.064, rise), 0.188 - .059 * sit)
	head.position.y += .078 * sit
	var yaw := 0.15 * sin(time * 1.2) * rise
	var pitch := -0.08
	if near:
		yaw = clampf(atan2(viewer.x, viewer.z), -1.15, 1.15)
		pitch = -clampf(atan2(viewer.y - head.position.y, Vector2(viewer.x,viewer.z).length()), -0.25, 0.85)
	elif state == State.WATCH:
		yaw = glance * smoothstep(.1, 1.2, timer) * (1.0 - smoothstep(2.7, 3.4, timer))
		pitch = .11 * cos(time * 2)
	elif sniff:
		pitch = 0.85
	elif walking:
		yaw = 0
	var blend := 1.0 - exp(-dt * 6)
	head.position.y -= 0.14 * maxf(head.rotation.x, 0.0)
	head.rotation.x = lerpf(head.rotation.x, pitch, blend)
	head.rotation.y = lerpf(head.rotation.y, yaw, blend)
	head.rotation.z = resting * (0.74 if ginger else -0.14) * (1 - attention)
	var doze := resting * (1.0 - attention)
	var sleepy := doze * (1.0 if ginger else smoothstep(3, 6, timer) * smoothstep(0, 3, time))
	if not ginger:
		head.position.y -= .039 * sleepy
		head.position.x = -.019 * cuddle * sleepy
	var blink := smoothstep(.025, .16, absf(fmod(time, 4.3 if ginger else 5.1) - 2.1))
	openness = move_toward(openness, (1.0 - sleepy) * blink, dt * 8)
	eyes.scale.y = lerpf(.075, 1, openness)
	eyes.visible = openness > .12
	lids.visible = not eyes.visible
	for i in 2:
		var flick := maxf(0, sin(time * 1.6 + i * 2.7) - .94) * 4
		ears[i].rotation.z = (1 if i == 0 else -1) * (.22 * doze + flick)
		ears[i].rotation.y = head.rotation.y * .32
	tail.position = Vector3(0, body.position.y - 0.024 - .071 * sit, -0.17)
	tail.rotation.x = rise * (1 - sit) * (1.0 + 0.15 * sin(time * 2))
	tail.rotation.y = (1 if ginger else -1) * (0.8 * resting + 1.1 * sit + (.22 - .17 * resting) * sin(time * 2.4))
	if companion:
		var together: bool = state == State.NAP and companion.state == State.NAP and companion.rise < 0.1
		cuddle = move_toward(cuddle, resting if together else 0.0, dt * 3)
	for i in 4:
		var leg := legs[i]
		var front := i < 2
		var swing := sin(stride) * (1 if i in [0, 3] else -1) if walking else 0.0
		leg.position.y = body.position.y - .018 + (.043 if front else -.052) * sit
		leg.position.z = (.119 - .018 * sit) if front else (-.116 + .026 * sit)
		var fold := acos(clampf((leg.position.y - .022) / .158, 0, 1))
		leg.rotation.x = (-fold if front else fold * (1 - 2 * sit)) + swing * 0.46
		# 后脚从身后收至腹下，脚掌沿地面滑过髋部下方。
		if not front:
			leg.scale.y = cos(fold) / maxf(.25, cos(fold * (1 - 2 * sit)))
		# 白猫把靠里的前爪搭在橘猫身上。
		if not ginger and i == 0:
			leg.position.z -= .065 * cuddle
			leg.position.y += .045 * cuddle
			leg.rotation.z = -2.08 * cuddle
			leg.rotation.x *= 1 - cuddle

func _make_cat() -> void:
	var coat := GOLD if ginger else CREAM
	var s := Shaper.new()
	# 背纹沿曲面着色，侧面保持连续的轮廓。
	var radius := Vector3(.098,.089,.212)
	for i in 40:
		for j in 32:
			for corner: int in [0,1,2,0,2,3]:
				var a := (i + int(corner in [1,2])) * PI / 40
				var b := (j + int(corner >= 2)) * TAU / 32
				var u := Vector3(sin(a)*sin(b), sin(a)*cos(b), cos(a))
				var color := coat
				if ginger:
					var band := cos(25*u.z + 2.7*u.y + .45*sin(10*u.z))
					color = GOLD.lerp(STRIPE, smoothstep(.29,.98,band) * smoothstep(-.42,.76,u.y))
					color = color.lerp(CREAM, smoothstep(.28,.88,-u.y))
				elif u.y > .45 + .22*sin(11*u.z + u.x*3) and (absf(u.z+.37)<.32 or absf(u.z-.48)<.19):
					color = GOLD.lerp(STRIPE, .27 + .24*cos(32*u.z+u.y*3))
				s.v(u*radius, (u/radius).normalized(), color, 0)
	s.ell(Vector3(0,-.014,.12), Vector3(.085,.073,.083), 14, 9, 0, CREAM)
	body = s.build("身")
	add_child(body)
	s = Shaper.new()
	s.ell(Vector3.ZERO, Vector3(.091,.078,.078), 20, 14, 0, coat)
	s.ell(Vector3(0,.052,.01), Vector3(.066,.029,.05), 16, 9, 0, GOLD)
	for side in [-1.0,1.0]:
		var ear := Shaper.new()
		var left := Vector3(-.043,0,.014)
		var right := Vector3(.038,0,.012)
		var back := Vector3(0,-.009,-.031)
		var tip := Vector3(.026*side,.079,.005)
		for edge in [[left,right],[right,back],[back,left]]:
			var normal: Vector3 = (edge[1]-edge[0]).cross(tip-edge[0]).normalized()
			for point in [edge[0],edge[1],tip]:
				ear.v(point,normal,GOLD,0)
		for point in [Vector3(-.027,.006,.015),Vector3(.027,.006,.015),tip*.81+Vector3(0,0,.006)]:
			ear.v(point,Vector3.BACK,PINK,0)
		var pinna := ear.build("耳")
		pinna.position = Vector3(.05*side,.04,0)
		ears.append(pinna)
		s.ell(Vector3(.018*side,-.026,.064), Vector3(.029,.023,.023), 12, 8, 0, CREAM)
		for j in 3:
			s.tube(Vector3(.025*side,-.024,.081), Vector3(.119*side,-.042+j*.017,.095),.0012,.0003,4,0,CREAM)
	for i in [-1,0,1]:
		s.tube(Vector3(i*.026,.063,.042),Vector3(i*.019,.036,.069),.006,.002,6,0,STRIPE)
	s.ell(Vector3(0,.001,.073),Vector3(.013,.036,.009),12,8,0,CREAM)
	for side in [-1,1]:
		s.path([Vector3(0,-.018,.089),Vector3(0,-.029,.086),Vector3(.01*side,-.034,.087),Vector3(.018*side,-.032,.087)],.0013,5,0,INK)
	s.ell(Vector3(0,-.013,.086), Vector3(.012,.008,.007), 10, 6, 0, PINK)
	head = s.build("头")
	add_child(head)
	for ear in ears:
		head.add_child(ear)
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
	s = Shaper.new()
	for side in [-1,1]:
		s.at(side*.037,.009,.069,side*.35)
		s.path([Vector3(-.016,.002,0),Vector3(-.009,-.002,.003),Vector3(0,-.003,.004),Vector3(.009,-.002,.003),Vector3(.016,.002,0)],.0018,6,0,INK)
		s.pop()
	lids = s.build("弯眼")
	head.add_child(lids)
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
