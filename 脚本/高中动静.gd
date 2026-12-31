extends "res://脚本/初中动静.gd"
## 星河高级中学院里会动的：初中那一套（升旗、夜灯、吊扇、打铃、跑步打球的同学、能踢能投的球）之外，
## 还有荷花池喷泉、整点钟声、在院里散步的同学、开饭时食堂打饭的师傅和热气，教室白天也开着灯。
const STROLL := [
	[Vector3(219.5,0.08,146),Vector3(219.5,0.08,163),Vector3(214.2,0.08,163),Vector3(214.2,0.08,143),Vector3(183,0.08,143),Vector3(183,0.08,141.5),Vector3(214,0.08,141.5)],
	[Vector3(168,0.08,206.2),Vector3(222,0.08,206.2),Vector3(272,0.08,206.2),Vector3(272,0.08,207.7),Vector3(222,0.08,207.7),Vector3(168,0.08,207.7)],
	[Vector3(214.6,0.08,8),Vector3(214.6,0.08,52),Vector3(221.6,0.08,56),Vector3(221.6,0.08,10)],
]
const HALLS := ["科创中心","科技探索馆","学术报告厅","创客空间","笼式足球场","篮球馆","学生食堂","美育中心礼堂","天文台","生态温室"]
const KITCHEN := Vector3(295,0.05,265)   ## 食堂正中
var strollers := []
var cooks := []
var _jets := []
var _steam: MeshInstance3D
var _chime := AudioStreamPlayer3D.new()
var _struck := -1
var _strokes := 0
var _gap := 0.0

const Games := preload("res://脚本/球友.gd")
var games: Games

func setup(owner_school: Node3D, in_city: City, given: Dictionary) -> void:
	super(owner_school,in_city,given)
	games = Games.new()
	games.name = "球友"
	owner_school.add_child(games)
	own_lights()
	for i in 7: _jet(spec.fountain+(Vector3.ZERO if i==0 else Vector3(cos(i*TAU/6)*0.34,-0.05,sin(i*TAU/6)*0.34)),
		Vector3.UP if i==0 else Vector3(cos(i*TAU/6)*0.34,1,sin(i*TAU/6)*0.34),5.4 if i==0 else 4.2)
	_steam = _mist()
	for l in _floods: l.spot_range = 95   # 四百米的大操场，灯要照得远
	_chime.stream = preload("res://资源/声音/ding.wav")
	_chime.pitch_scale = 0.42
	_chime.volume_db = 4
	_chime.unit_size = 38
	_chime.max_distance = 260
	add_child(_chime)
	_chime.position = spec.tower+Vector3.UP*4

## 一股水：往上喷、落回池里
func _jet(at: Vector3, d: Vector3, speed: float) -> void:
	var p := CPUParticles3D.new()
	p.name = "喷泉"
	p.amount = 90
	p.lifetime = 1.05
	p.preprocess = 1.0
	p.direction = d
	p.spread = 3.5
	p.initial_velocity_min = speed*0.92
	p.initial_velocity_max = speed
	p.gravity = Vector3.DOWN*G
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	var drop := SphereMesh.new()
	drop.radius = 0.022
	drop.height = 0.075
	drop.radial_segments = 5
	drop.rings = 2
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.82,0.9,0.94,0.62)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.1
	drop.material = m
	p.mesh = drop
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_range_end = 95
	p.emitting = false
	add_child(p,true)
	p.position = at
	_jets.append(p)

## 八个打饭窗口上的热气，一个网格
func _mist() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		for k in 2:
			for q: Vector2 in [Vector2(0,1),Vector2(0,0),Vector2(1,0),Vector2(0,1),Vector2(1,0),Vector2(1,1)]:
				st.set_uv(q)
				st.set_uv2(Vector2(0.42,0.95))
				st.add_vertex(Vector3(-14.1+i*4.11+k*1.9,1.08,5.25))
	var m := ShaderMaterial.new()
	m.shader = preload("res://着色器/热气.gdshader")
	st.set_material(m)
	var mi := MeshInstance3D.new()
	mi.name = "热气"
	mi.mesh = st.commit()
	mi.custom_aabb = AABB(Vector3(-16,1,4.5),Vector3(33,1.3,1.5))
	mi.visibility_range_end = 60
	mi.hide()
	add_child(mi)
	mi.position = KITCHEN
	return mi

func _process(dt: float) -> void:
	if city and city.travel: games.player = city.travel.player if city.travel.in_city else null
	super(dt)
	if not city or not city.travel or not city.travel.in_city: return
	for i in strollers.size(): _wander(strollers[i],dt)
	for i in cooks.size():   # 师傅一勺一勺地打
		var q: Dictionary = cooks[i]
		var wave := sin(_clock*2.1+i*1.7)
		q.limbs[2].rotation.x = 0.95+0.28*wave
		q.limbs[2].get_child(0).rotation.x = 0.75-0.3*wave
		q.limbs[0].rotation.x = 0.7
		q.limbs[0].get_child(0).rotation.x = 0.9
	if _strokes>0:
		_gap -= dt
		if _gap<=0:
			_gap = 1.7
			_strokes -= 1
			_chime.play()

func _slow(day: DayNight, you: Vector3) -> void:
	super(day,you)
	var hour := day.hour
	var near: bool = city.travel.in_city and (you-middle).length()<330
	# 上课、开放的时候屋里开灯：白天亮一点就够，别把窗外的日光比下去
	var busy := hour>6.8 and hour<22.0
	var dark := 1.0-smoothstep(DayNight.LAMP_LOW,DayNight.LAMP_HIGH,day.sun_height)
	for q in _rooms_lit:
		if not q[0].has_meta("indoor"): q[0].set_meta("indoor",_indoors(q[0]))
		if not q[0].get_meta("indoor"): continue
		var power: float = maxf(dark,0.4) if busy else 0.0
		q[0].visible = near and power>0
		q[0].light_energy = q[1]*power*day.lamp_scale
	for l in _floods: l.light_energy = 42.0*dark*day.lamp_scale
	for p in _jets: p.emitting = near and you.distance_to(spec.fountain)<110 and hour>7.5 and hour<21.5 and day.climate.w<=0
	var meal := (hour>11.2 and hour<13.2) or (hour>17.0 and hour<18.9)
	_steam.visible = meal and near
	_crew(meal and near and you.distance_to(KITCHEN)<55)
	var fit := near and Story.school_day(day.date) and day.climate.y<0.3 and hour>7.3 and hour<21.3
	_walkers(fit and (you-middle).length()<200)
	# 整点敲钟，几点敲几下；开着的时间才敲
	var now := int(hour)
	if _struck<0: _struck = now
	if now!=_struck:
		_struck = now
		if near and now>=7 and now<=21 and fmod(hour,1.0)<0.2:
			_strokes = (now-1)%12+1
			_gap = 0.0

func _indoors(l: Node) -> bool:
	var up := l.get_parent()
	return up!=school and not is_ancestor_of(l)

## 一回只叫一个人出来，免得卡
func _walkers(on: bool) -> void:
	if not on:
		for q in strollers: q.node.queue_free()
		strollers.clear()
		return
	if strollers.size()>=6: return
	var i := strollers.size()
	var q := _body(pupil,i%2==0,i+20,Color("243a68"))
	q.path = STROLL[i/2]
	q.leg = 0 if i%2==0 else 2
	q.pace = 1.05+0.06*(i%3)
	q.side = 0.0 if i%2==0 else 0.55
	q.node.position = q.path[q.leg]
	strollers.append(q)

func _crew(on: bool) -> void:
	if not on:
		for q in cooks: q.node.queue_free()
		cooks.clear()
		return
	if cooks.size()>=4: return
	var i := cooks.size()
	var q := _body("店员",i%2==1,i+40,Color("e4e6e2"))
	q.node.position = KITCHEN+Vector3(-13.2+i*8.22,0.03,5.78)   # 站在台子后头，脸朝食堂里
	cooks.append(q)

func _body(role: String, woman: bool, style: int, coat: Color) -> Dictionary:
	var n := Node3D.new()
	add_child(n)
	n.scale = Vector3.ONE*(0.94+0.02*(style%4))
	return {node = n, limbs = Models.pedestrian(n,Models.walker(coat,woman,role,Models.DARK,style),70), phase = style*1.3, yaw = 0.0}

func _wander(q: Dictionary, dt: float) -> void:
	var goal: Vector3 = q.path[(q.leg+1)%q.path.size()]+Vector3(q.side,0,q.side)
	var d: Vector3 = goal-q.node.position
	d.y = 0
	if d.length()<0.25:
		q.leg = (q.leg+1)%q.path.size()
		return
	var at: Vector3 = q.node.position
	var gap := at.distance_to(school.to_local(city.travel.player.global_position))
	var pace: float = q.pace if gap>1.1 else 0.0   # 撞到人跟前就停下等一等
	at += d.normalized()*pace*dt
	at.y = 0.08
	q.node.position = at
	_face(q,d,dt)
	_step(q,dt,pace,clampf(pace,0,1))

func _dismiss() -> void:
	super()
	_walkers(false)
	_crew(false)
