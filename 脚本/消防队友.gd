extends "res://脚本/消防行人.gd"
## 跟车的驾驶员：你开车出警他坐副驾，到了地方自己下车，拉第二支水枪压着火，救猫时扶梯子。火还得靠你扑，他只帮着压。
const Look := preload("res://脚本/父母造型.gd")
const Gun := preload("res://脚本/水枪.gd")
const SEAT := Vector3(2.62,0.72,0.62)
const POWER := 0.2
var station: Node3D
var where := "站里"      # 站里、车上、走位、干活、等着
var gun := Gun.new()
var post := Vector3.ZERO   # 站在哪儿喷
var _aim := Vector3.ZERO
var _via := []             # 火在楼里：走到站的地方之前、出来之前，先过门口
var _time := 0.0
var _think := 0.0

func setup(at: Node3D) -> void:
	station = at
	name = "跟车队友"
	dress(Look.look(0,"消防员",1,3,28,11))
	gun.station = at
	gun.mate = self
	gun.power = POWER
	at.add_child(gun)
	gun.build()
	hide()

func out() -> bool: return where!="站里"

func home() -> void:
	if not station: return
	_drop()
	_to(station)
	where = "站里"
	hide()

func _drop() -> void:
	if gun.kind: gun.drop()

func _to(parent: Node3D) -> void: if get_parent()!=parent: reparent(parent,false)

func _aboard() -> bool: return get_parent()!=station

func _board() -> void:
	_drop()
	where = "车上"
	_to(station.truck.get_node("车架"))
	transform = Transform3D(Basis.IDENTITY,SEAT)
	show()

## 从车的哪一边下来：先挑离火近、站得下人的那边
func _alight(goal: Vector3) -> void:
	var truck: Node3D = station.truck
	var spots := []
	for z: float in [-2.1,2.1]: spots.append(station.to_local(truck.to_global(Vector3(1.6,0.3,z))))
	spots.sort_custom(func(a: Vector3,b: Vector3) -> bool: return a.distance_to(goal)<b.distance_to(goal))
	_to(station)
	transform = Transform3D.IDENTITY
	position = spots[0]
	for q: Vector3 in spots:
		var mid := station.to_local(truck.global_position)+Vector3.UP*1.4
		var hit := ray(q+Vector3.UP*1.4,q+Vector3.UP*1.4+(q-mid).normalized()*0.4)
		if not hit:
			position = q
			break
	settle()
	where = "走位"
	_time = 0.0

## 火四周挑个看得见火、离自己近的地方
func _pick(fire: Node3D) -> Vector3:
	var best := position
	var least := INF
	for i in 16:
		var a := fire.position+Vector3(sin(TAU*i/16),0,cos(TAU*i/16))*5.4
		var far := a.distance_to(position)+(4.0 if a.distance_to(station.to_local(station.player.global_position))<2.0 else 0.0)
		if far>least or ray(a+Vector3.UP*1.3,a.lerp(fire.position,0.55)+Vector3.UP*1.3): continue
		if ray(a+Vector3.UP*1.8,a+Vector3.UP*0.35): continue
		best = a
		least = far
	return best

func _indoor(job: Node3D) -> bool: return job==station.fire and not station.place.is_empty()

func tick(dt: float) -> void:
	if where=="站里" and not station.duty: return
	var truck: Node3D = station.truck
	var p: Player = station.player
	var job: Node3D = station.fire if station.fire and not station.fire.out else station.rescue.scene()
	if not station.duty: return home()
	if p.riding==truck:
		if where=="站里" and truck.position.distance_to(station.HOME)<14 or where in ["走位","干活","等着"] and position.distance_to(truck.position)<45: _board()
		elif where in ["走位","干活","等着"]: home()   # 你自己开走了，他跟别的车回站
	elif where=="车上":
		if truck.position.distance_to(station.HOME)<14 and absf(truck.speed)<0.3: return home()
		if job and absf(truck.speed)<0.3 and job.global_position.distance_to(truck.global_position)<(50 if _indoor(job) else 34):   # 楼在小区里，车停得远些
			_alight(job.position)
			_via = [station.place.door] if _indoor(job) else []
			post = station.place.stands[1] if _indoor(job) else _pick(job) if job==station.fire else _beside(job)
			station._say("驾驶员：我接第二支水枪压着，你找火根打" if job==station.fire else "驾驶员：我来扶梯子")
	elif out() and (station._astray()==false or position.distance_to(truck.position)>120): return home()
	if where=="车上": actor.sit(-PI/2)
	elif where=="走位":
		_time += dt
		if not job: where = "等着"
		elif _via:
			if go(_via[0],2.6,dt,0.7) or _time>30: _via.clear()
		elif go(post,2.4,dt) or _time>(38 if _indoor(job) else 25): where = "干活"
	elif where=="干活":
		if not job:
			_drop()
			where = "等着"
			_via = [station.place.door] if station.place else []
		elif job==station.fire: _fight(job,dt)
		else:
			post = _beside(job)
			if go(post,1.6,dt,0.3):
				stand(face(job.position))
				if station.rescue.leaning() and not station.rescue.arms: for i in 2: actor.reach(i,Vector3((i*2-1)*0.2,1.35,-0.45))
	elif where=="等着":
		var by := station.to_local(truck.to_global(Vector3(0.4,0,2.3)))
		if _via:
			if go(_via[0],1.7,dt,0.7): _via.clear()
		elif go(by,1.7,dt,0.6): stand(face(station.to_local(p.global_position)))
	if gun.kind or gun.flying(): gun.tick(dt,true)

func _beside(tree: Node3D) -> Vector3:
	var at: Vector3 = station.rescue.foot() if station.rescue.leaning() else tree.position+Vector3(1.6,0,1.6)
	var d := Vector3(at.x-tree.position.x,0,at.z-tree.position.z).normalized()
	return at+Vector3(-d.z,0,d.x)*(2.3 if station.rescue.arms or not station.rescue.leaning() else 0.75)

func _fight(fire: Node3D, dt: float) -> void:
	if position.distance_to(fire.position)>11:
		stand(face(fire.position))
		return
	if gun.kind=="": gun.take("水带",station.truck.port,station.truck)
	_think -= dt
	if _think<=0:
		_think = 0.6
		var most := 0.0
		for c in fire.cells:
			if c.heat>most:
				most = c.heat
				_aim = fire.position+fire.basis*(c.at+Vector3.UP*0.35*c.size)
	var yaw := face(_aim)
	stand(yaw)
	for i in 2: actor.reach(i,Vector3(0.12+(i*2-1)*0.06,1.08,-0.36-0.14*i))

func spraying() -> bool: return where=="干活" and gun.kind!=""

## 枪口在哪、朝哪（世界坐标），抬高一点抵掉水往下落
func muzzle() -> Transform3D:
	var yaw := face(_aim)
	var at := position+Basis(Vector3.UP,yaw)*Vector3(0.12,1.08,-0.42)
	var far := at.distance_to(_aim)
	var to := _aim+Vector3.UP*far*far*4.9/pow(gun._speed(),2)
	return station.global_transform*Transform3D(Basis.looking_at((to-at).normalized()),at)
