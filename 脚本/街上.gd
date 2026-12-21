extends Node3D
## 以村庄坐标模拟，整组平移跟随远行的浮动原点。
const Network := preload("res://脚本/路网.gd")
const Models := preload("res://脚本/街景造型.gd")
var net: Network
var world: Travel
var levels: PackedVector2Array = Network.DATA.get_meta("levels")
var kinds: PackedByteArray = Network.DATA.get_meta("kinds")
var people: Array[Actor] = []
var cars: Array[Actor] = []
var timer := 0.0
var last := Vector2.INF
var rng := RandomNumberGenerator.new()
# 有向边编号也是起点在 edges 里的下标。链表避免给每个路口分配数组。
var first := PackedInt32Array()
var following := PackedInt32Array()

class Actor extends MeshInstance3D:
	var umbrella: MeshInstance3D
	var foot := false
	var edge := 0
	var along := 0.0
	var speed := 0.0
	var pace := 1.0
	var phase := 0.0
	var offset := Vector2.ZERO
	var limbs: Array[MeshInstance3D] = []

	func walk(distance: float) -> void:
		phase += distance*4.8
		var swing := sin(phase)*0.43*minf(speed,1)
		for i in 4:
			limbs[i].rotation.x = swing if i in [0,3] else -swing

func setup(travel: Travel, network: Network) -> void:
	world = travel
	net = network
	name = "街上"
	world.add_child(self)
	first.resize(net.points.size())
	first.fill(-1)
	following.resize(net.edges.size())
	for e in net.edges.size():
		var id := net.edges[e]
		following[e] = first[id]
		first[id] = e
	for paint in ["d8d8ce","384b68","963936","5c736d","aaaeb3","34323b"]:
		var wagon := cars.size()%8 == 0
		var body := Models.car(Color(paint),wagon)
		var canopy := Models.umbrella(Color(paint))
		var person := Models.walker(Color(paint).lightened(0.12),wagon)
		for i in 4:
			var car := Actor.new()
			car.mesh = body
			var blades := preload("res://脚本/雨刷.gd").new()
			car.add_child(blades)
			blades.fit(Vector3(0,.98,-1.318),Vector3(0,.64 if wagon else .48,.56),Vector3.RIGHT)
			_pool(car,cars)
			var walker := Actor.new()
			walker.foot = true
			walker.mesh = person[0]
			walker.scale *= rng.randf_range(0.9,1.06)
			for side in [-1,1]:
				for arm in [true,false]:
					var limb := MeshInstance3D.new()
					limb.mesh = person[1 if arm else 2]
					limb.position = Vector3(side*0.226,1.35,0) if arm else Vector3(side*0.1,0.846,0)
					walker.add_child(limb)
					walker.limbs.append(limb)
			walker.umbrella = MeshInstance3D.new()
			walker.umbrella.mesh = canopy
			walker.add_child(walker.umbrella)
			_pool(walker,people)

func _pool(actor: Actor, pool: Array[Actor]) -> void:
	actor.hide()
	actor.pace = rng.randf_range(0.86,1.13)
	add_child(actor)
	pool.append(actor)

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
	return -_direction(e).orthogonal()*shift

func _next(a: Actor) -> int:
	var e := first[net.edges[a.edge^1]]
	var best := -1
	var score := -0.65
	var forward := _direction(a.edge)
	while e >= 0:
		if e != (a.edge^1) and _allowed(e,a.foot) and absf(levels[e>>1][e%2]-levels[a.edge>>1][1-a.edge%2]) < 0.9:
			var value := forward.dot(_direction(e))+rng.randf_range(0,0.22)
			if value > score:
				score = value
				best = e
		e = following[e]
	return best

func _place(a: Actor, distance: float) -> void:
	var e := a.edge
	var d := _direction(e)
	a.offset = a.offset.move_toward(_lane(e,a.foot),distance*0.8)
	var p := _start(e)+d*a.along+a.offset
	var y := levels[e>>1]
	var length := _start(e).distance_to(_start(e^1))
	a.position = Vector3(p.x,lerpf(y[e%2],y[1-e%2],a.along/length),p.y)
	var yaw := atan2(-d.x,-d.y)
	a.rotation.y = yaw if distance == 0 else rotate_toward(a.rotation.y,yaw,distance*0.6)
	if a.foot: a.walk(distance)

func _cruise(a: Actor) -> float:
	if a.foot: return 1.32*a.pace
	return a.pace*[20.0,16.0,12.0,10.0,8.0,6.0][kinds[a.edge>>1]&7]

func _seed_pool(pool: Array[Actor], near: Array[int], center: Vector2, initial: bool, cap: int) -> void:
	for i in range(cap,pool.size()):
		var p := pool[i].position
		if center.distance_to(Vector2(p.x,p.z)) > 65: pool[i].hide()
	if near.is_empty(): return
	for i in cap:
		var a := pool[i]
		if a.visible: continue
		for attempt in 14:
			var e := near[rng.randi_range(0,near.size()-1)]*2
			if rng.randf() < 0.5 and _allowed(e+1,a.foot): e += 1
			if not _allowed(e,a.foot): continue
			var length := _start(e).distance_to(_start(e^1))
			if length < 1: continue
			a.edge = e
			a.along = rng.randf()*length
			a.offset = _lane(e,a.foot)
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

func _populate(center: Vector2, initial: bool) -> void:
	var near: Array[int] = []
	var tile := Vector2i((center/Network.TILE).floor())
	for x in range(-1,2):
		for z in range(-1,2):
			for i in net.tiles.get(tile+Vector2i(x,z),[]):
				if center.distance_squared_to(_start(2*i)) < 300*300: near.append(i)
	var urban := world.in_city
	var late := world.day_night.hour < 5 or world.day_night.hour >= 23
	_seed_pool(cars,near,center,initial,(22 if urban else 6) >> int(late))
	_seed_pool(people,near,center,initial,(24 if urban else 10) >> int(late))

func _gap(a: Actor, obstacle: Vector3, width: float) -> float:
	var v := obstacle-a.position
	var d := -a.basis.z.normalized()
	if absf(v.y) > 2.5 or v.dot(d) <= 0 or absf(v.dot(a.basis.x.normalized())) > width: return INF
	return v.dot(d)

func _advance(a: Actor, dt: float, player: Vector3) -> void:
	var target := _cruise(a)
	var driving := world.player.riding != null
	var gap := _gap(a,player,2.4 if driving else (0.75 if a.foot else 1.45)) - (3 if driving else 1)
	if not a.foot:
		for other in cars:
			if other != a and other.visible and a.position.distance_squared_to(other.position) < 1600:
				gap = minf(gap,_gap(a,other.position,1.95)-2.6)
		for walker in people:
			if walker.visible and a.position.distance_squared_to(walker.position) < 625:
				gap = minf(gap,_gap(a,walker.position,1.28)-0.6)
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
	_place(a,step)
	if not a.foot: a.set_instance_shader_parameter("glow",1.0 if world.day_night.sun_height < 4 else 0.05)

func _physics_process(dt: float) -> void:
	position = -world.origin()
	var player := world.where()
	var center := Vector2(player.x,player.z)
	var initial := last.distance_to(center) > 260
	visible = world.dream.state == Dream.AWAKE
	if not visible: return
	for pool in [cars,people]:
		for a: Actor in pool:
			if not a.visible: continue
			if initial or center.distance_to(Vector2(a.position.x,a.position.z)) > (175 if a.foot else 275):
				a.hide()
			else: _advance(a,dt,player)
	timer -= dt
	if initial or timer <= 0:
		_populate(center,initial)
		timer = 1.0
	for person in people:
		person.umbrella.visible = world.day_night.sky_state.y > 0
		if person.umbrella.visible: person.limbs[0].rotation.x = .52
	last = center
