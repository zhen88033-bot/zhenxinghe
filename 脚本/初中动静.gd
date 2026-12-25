extends Node3D
## 初中院里会动的、能玩的：升降的国旗、天黑亮起的灯和窗、教室吊扇、上下课铃，操场上跑步的学生、打球的同学。
## 球踢得动也投得进，跑道上从起跑线跑一圈会报成绩，长椅能坐。
## 挂在校舍底下，坐标就是学校自己的。摆在哪由 初中校舍.gd 的 moving 给。人走远了只剩灯、窗和国旗。
const Models := preload("res://脚本/街景造型.gd")
const Spot := preload("res://脚本/人生互动.gd")
const Glow := preload("res://脚本/园灯.gd")
const Story := preload("res://脚本/人生档案.gd")
const NEAR := 95.0          ## 人离操场、球场多近才有学生
const G := 9.8
const HOOP := 0.23
const MOODS := ["好球！","这球漂亮！","空心！"]

var school: Node3D
var middle := Vector3.ZERO  ## 校园正中，原点在角上的学校要给；离得远近从这里量
var pupil := "初中生"
var city: City
var spec := {}
var balls := []             ## {node, v, kind, held, spot, ...}
var score := 0
var runners := []
var hoopers := []
var paddlers := []
var lap := {on = false, at = 0.0, gone = 0.0, t = 0.0}
var best := INF
var _flag: MeshInstance3D
var _windows := []          # [夜窗, 这间几点熄灯]
var _fans := []
var _rooms_lit := []        # 不归 昼夜.gd 管的灯：[灯, 多亮]
var _floods := []
var _hop := {}              # 打球那几个人的球走到哪一步
var _rally := {}
var _tick := 0.0
var _rung := -1
var _clock := 0.0
var _turn := 0.0
var _bell := AudioStreamPlayer3D.new()

func setup(owner_school: Node3D, in_city: City, given: Dictionary) -> void:
	school = owner_school
	city = in_city
	spec = given
	name = "动静"
	middle = spec.get("middle",Vector3.ZERO)
	pupil = spec.get("pupil","初中生")
	if spec.flag.is_finite(): _hoist()
	var glow := Glow.new()
	glow.setup(city,spec.lamps)
	add_child(glow)
	for q in spec.masts:
		var l := SpotLight3D.new()
		l.spot_range = 62
		l.spot_angle = 52
		l.spot_attenuation = 0.8
		l.light_color = Color("e8f0ff")
		l.light_specular = 0.25
		l.distance_fade_enabled = true
		l.distance_fade_begin = 180
		l.distance_fade_length = 40
		l.add_to_group("自管灯")
		l.visible = false
		add_child(l)
		l.transform = Transform3D(Basis.looking_at(q[1]-q[0]),q[0])
		_floods.append(l)
	var rest := preload("res://脚本/公园.gd").new()
	rest.city = city
	rest.name = "长椅"
	add_child(rest)
	for q in spec.seats: rest.seat_at(q[0],q[1],Vector3(1.7,0.95,1.0) if absf(q[1].z)>0.7 else Vector3(1.0,0.95,1.7),"在长椅上坐会儿")
	for q in spec.balls: _ball(q)
	_bell.stream = preload("res://资源/声音/ding.wav")
	_bell.volume_db = 2
	_bell.unit_size = 30
	_bell.max_distance = 220
	add_child(_bell)
	_bell.position = spec.bell
	for n in school.find_children("夜窗","MeshInstance3D",true,false):
		var h := absi(hash(Vector3i((_place(n)*3).round())))
		_windows.append([n,(18.6+h%7*0.6) if h%5 else 0.0])   # 五间里有一间不开灯，其余晚自习下了陆续熄
	for n in school.find_children("夜廊*","MeshInstance3D",true,false): _windows.append([n,22.0])
	_fans = school.find_children("吊扇*","MeshInstance3D",true,false).map(func(n): return [n,_place(n)])

## 在学校里的位置。搭的时候还没进场景树，自己往上乘
func _place(n: Node3D) -> Vector3:
	var t := n.transform
	var up := n.get_parent()
	while up!=school:
		if up is Node3D: t = up.transform*t
		up = up.get_parent()
	return t.origin

## 后搭的学校赶不上 昼夜.gd 开场时收灯，屋里的灯由这里开关
func own_lights() -> void:
	for l: Light3D in school.find_children("*","OmniLight3D",true,false):
		if is_ancestor_of(l): continue
		l.add_to_group("自管灯")
		_rooms_lit.append([l,l.light_energy])

func _hoist() -> void:
	_flag = MeshInstance3D.new()
	_flag.name = "国旗"
	var cloth := PlaneMesh.new()
	cloth.orientation = PlaneMesh.FACE_Z
	cloth.size = Vector2(5.76,3.84)
	cloth.subdivide_width = 24
	cloth.subdivide_depth = 8
	var m := ShaderMaterial.new()
	m.shader = load("res://着色器/国旗.gdshader")
	cloth.material = m
	_flag.mesh = cloth
	_flag.scale = Vector3.ONE*0.46
	_flag.extra_cull_margin = 2
	_flag.visibility_range_end = 500
	add_child(_flag)

func _process(dt: float) -> void:
	if not city or not city.travel: return
	var day := city.travel.day_night
	var you := school.to_local(city.travel.player.global_position)-middle
	var here := you+middle
	_tick -= dt
	if _tick<=0:
		_tick = 0.4
		_slow(day,here)
	if not city.travel.in_city: return
	if you.length()>420: return
	if _flag and _flag.visible:
		var up := smoothstep(6.9,7.05,day.hour)*(1.0-smoothstep(18.9,19.05,day.hour))
		_flag.position = spec.flag+Vector3(1.36,lerpf(-9.6,-1.0,up),0)
	if _open(day) and day.climate.w<=0:
		_turn = fposmod(_turn+dt*7.0,TAU)
		for q in _fans: if q[1].distance_squared_to(here)<500: q[0].rotation.y = _turn
	for b in balls: _roll(b,dt,here)
	if spec.track: _race(dt,here)
	_clock += dt
	for i in runners.size(): _run(runners[i],i,dt)
	if hoopers: _play(dt)
	if paddlers: _hit(dt)

func _open(day: DayNight) -> bool: return Story.school_day(day.date) and day.hour>7.2 and day.hour<18.3

## 隔一会儿才看一次的：灯、窗、铃、要不要有学生
func _slow(day: DayNight, you: Vector3) -> void:
	var dark := 1.0-smoothstep(DayNight.LAMP_LOW,DayNight.LAMP_HIGH,day.sun_height)
	var hour := day.hour
	if _flag: _flag.visible = hour>6.9 and hour<19.05
	for q in _windows: q[0].visible = dark>0.5 and hour>12 and hour<q[1]
	for q in _rooms_lit:
		q[0].visible = dark>0.05
		q[0].light_energy = q[1]*dark*day.lamp_scale
	for l in _floods:
		l.visible = dark>0.05 and hour>12 and hour<21.7
		l.light_energy = 14.0*dark*day.lamp_scale
	if spec.has("led") and you.distance_to(spec.led.position)<120:
		var week: String = "日一二三四五六"[posmod(day.date+4,7)]
		spec.led.text = "%02d:%02d　星期%s　%s" % [int(hour),int(fmod(hour,1.0)*60),week,["欢迎来到"+String(school.get("title") if school.get("title") else school.name),"文明礼让　平安上学","好好学习　天天向上"][int(hour*6)%3]]
	if not city.travel.in_city:
		_dismiss()
		return
	if Story.school_day(day.date) and (you-middle).length()<330:
		var mark := -1
		for i in Story.PERIODS.size():
			for k in 2:
				var at: float = Story.PERIODS[i]+k*Story.PERIOD_HOURS
				if hour>=at and hour<at+0.12: mark = i*2+k
		if mark!=_rung and mark>=0: _bell.play()
		_rung = mark
	var fit := day.climate.y<0.3 and day.climate.w<=0 and hour>8.0 and hour<18.4
	var study := Story.school_day(day.date)
	_people(runners,fit and study and spec.track and _by(spec.track.get("at",Transform3D.IDENTITY).origin if spec.track else Vector3.INF,you),4)
	var court: Array = spec.balls.filter(func(q): return q.kind=="篮球")
	_people(hoopers,fit and court.size()>0 and _by(court[0].at if court else Vector3.INF,you),3)
	_people(paddlers,fit and study and spec.tables.size()>0 and _by(spec.tables[0] if spec.tables else Vector3.INF,you),2)

func _by(at: Vector3, you: Vector3) -> bool: return at.is_finite() and at.distance_to(you)<NEAR

## 一回只叫一个人出来，免得一下子卡住
func _people(list: Array, on: bool, count: int) -> void:
	if not on:
		for q in list: q.node.queue_free()
		list.clear()
		if list==hoopers and _hop:
			_hop.ball.queue_free()
			_hop = {}
		if list==paddlers and _rally:
			_rally.ball.queue_free()
			_rally = {}
		return
	if list.size()>=count: return
	var i := list.size()
	var kind := 0 if is_same(list,runners) else 1 if is_same(list,hoopers) else 2
	var woman := (i+kind)%2==1
	var n := Node3D.new()
	add_child(n)
	n.scale = Vector3.ONE*(0.9+0.02*((i*3+kind)%4))
	var limbs := Models.pedestrian(n,Models.walker(Color("3163a3"),woman,pupil,Models.DARK,i+kind*4),70)
	var q := {node = n, limbs = limbs, phase = i*1.3, yaw = 0.0, to = Vector3.INF}
	list.append(q)
	if kind==0: q.s = i*6.5+3
	if kind==1:
		n.position = _court()*Vector3(-8.0-i*1.5,0.03,(i-1)*3.0)
		if i==count-1: _hop = {who = 0, state = "带球", t = 0.0, from = Vector3.ZERO, ball = _sphere("篮球",0.12)}
	if kind==2:
		n.position = spec.tables[0]+Vector3(0,0,1.95 if i==0 else -1.95)
		n.rotation.y = 0.0 if i==0 else PI
		if i==1: _rally = {t = 0.0, side = 1.0, x = 0.0, next = 0.2, ball = _sphere("乒乓球",0.022)}

func _dismiss() -> void:
	for list in [runners,hoopers,paddlers]: _people(list,false,0)

func _court() -> Transform3D:
	for q in spec.balls: if q.kind=="篮球": return q.home
	return Transform3D.IDENTITY

func _step(q: Dictionary, dt: float, speed: float, weight := 1.0) -> void:
	q.phase += speed*dt*(4.6 if speed<2.5 else 3.3)
	var drop := Models.walk_cycle(q.limbs,q.phase,weight)
	q.node.position.y -= drop*q.node.scale.y
	if speed>2.5:   # 跑起来胳膊弯着、甩得开
		for k in 2:
			q.limbs[k*2].rotation.x *= 1.7
			q.limbs[k*2].get_child(0).rotation.x = 1.45

func _face(q: Dictionary, ahead: Vector3, dt: float) -> void:
	if Vector2(ahead.x,ahead.z).length()<0.01: return
	q.yaw = lerp_angle(q.yaw,atan2(-ahead.x,-ahead.z),1-exp(-dt*8))
	q.node.rotation.y = q.yaw

# ───────── 跑道 ─────────
## 跑道内沿走了 s 米的位置，out 是往外多少。逆时针，起跑线是 0
static func along(t: Dictionary, s: float, out: float) -> Vector3:
	var h: float = t.half
	var r: float = t.r
	var bend := PI*r
	s = fposmod(s,4*h+2*bend)
	var q := r+out
	if s<2*h: return Vector3(q,0,h-s)
	s -= 2*h
	if s<bend: return Vector3(q*cos(s/r),0,-h-q*sin(s/r))
	s -= bend
	if s<2*h: return Vector3(-q,0,-h+s)
	s -= 2*h
	return Vector3(-q*cos(s/r),0,h+q*sin(s/r))

static func length_of(t: Dictionary) -> float: return 4*t.half+TAU*t.r

## p 在跑道上的哪儿：[走了多少米, 离内沿多远]
static func locate(t: Dictionary, p: Vector3) -> Array:
	var h: float = t.half
	var r: float = t.r
	if absf(p.z)<=h: return [h-p.z,p.x-r] if p.x>0 else [2*h+PI*r+p.z+h,-p.x-r]
	if p.z<-h: return [2*h+r*atan2(-(p.z+h),p.x),Vector2(p.x,p.z+h).length()-r]
	return [4*h+PI*r+r*atan2(p.z-h,-p.x),Vector2(p.x,p.z-h).length()-r]

func _run(q: Dictionary, i: int, dt: float) -> void:
	var t: Dictionary = spec.track
	var pace := 3.1-0.12*i
	q.s += pace*dt
	var out: float = 0.6+1.2*(i%2)
	var at: Vector3 = t.at*along(t,q.s,out)
	var ahead: Vector3 = t.at*along(t,q.s+0.5,out)-at
	q.node.position = at
	_face(q,ahead,dt)
	_step(q,dt,pace)

## 自己跑一圈：从起跑线冲过去开始计时，沿跑道绕回来报成绩；离开跑道就不算
func _race(dt: float, you: Vector3) -> void:
	var player := city.travel.player
	var t: Dictionary = spec.track
	var p: Vector3 = t.at.affine_inverse()*you
	var q := locate(t,p)
	var whole := length_of(t)
	if absf(p.y)>1.5 or q[1]<-0.8 or q[1]>t.lanes*1.2+0.8 or player.riding or player.flying:
		lap.on = false
		lap.at = -1.0
		return
	if lap.at<0: lap.at = q[0]
	var gone := wrapf(q[0]-lap.at,-whole/2,whole/2)
	var crossed: bool = gone>0 and q[0]<lap.at
	lap.at = q[0]
	if absf(gone)>6: lap.on = false
	lap.gone += gone
	lap.t += dt
	if crossed:
		if lap.on and lap.gone>whole*0.9:
			var better: bool = lap.t<best
			best = minf(best,lap.t)
			city.travel.notice.emit("一圈 %d 米，用了 %.1f 秒%s" % [roundi(whole),lap.t,"，这是你在这儿最快的一回" if better else ""])
		elif not lap.on and Vector2(player.velocity.x,player.velocity.z).length()>2.0: city.travel.notice.emit("踩过起跑线，开始计时，沿跑道跑一圈")
		lap.on = true
		lap.gone = 0.0
		lap.t = 0.0

# ───────── 球 ─────────
static var _spheres := {}
func _sphere(kind: String, r: float) -> MeshInstance3D:
	if not _spheres.has(kind):
		var s := Shaper.new()
		var tone: Color = {"足球":Color("e6e5de"),"篮球":Color("b8602e"),"乒乓球":Color("f0efe6")}[kind]
		s.ell(Vector3.ZERO,Vector3.ONE*r,20,12,Shaper.PAINT,tone)
		if kind=="足球":
			for i in 12:   # 正二十面体的十二个角上各一块黑皮
				var d := Vector3(0,1 if i==0 else -1,0)
				if i>1:
					var a := (i-2)*TAU/5+(0.0 if i<7 else PI/5)
					d = Vector3(cos(a)*0.894,0.447 if i<7 else -0.447,sin(a)*0.894)
				s.tube(d*r*0.94,d*r*1.012,r*0.34,r*0.3,5,Shaper.PAINT,Color("22272b"),true)
		if kind=="篮球":
			for k in 3:
				var ring := []
				for i in 25:
					var a := i*TAU/24
					ring.append([Vector3(cos(a),sin(a),0),Vector3(0,cos(a),sin(a)),Vector3(cos(a),0,sin(a))][k]*r*1.002)
				s.path(ring,r*0.025,4,Shaper.PLAIN,Color("2a211c"))
		_spheres[kind] = s.mesh()
	var mi := MeshInstance3D.new()
	mi.name = kind
	mi.mesh = _spheres[kind]
	mi.visibility_range_end = 90
	add_child(mi)
	return mi

func _ball(q: Dictionary) -> void:
	var b := {kind = q.kind, r = 0.12 if q.kind=="篮球" else 0.11, v = Vector3.ZERO, held = false, home = q.at, area = q.area, flying = false,
		frame = q.home if q.has("home") else Transform3D(spec.track.at.basis,spec.track.at.origin)}
	b.floor = q.at.y-0.14+0.025
	b.node = _sphere(q.kind,b.r)
	b.node.position = q.at
	b.spot = Spot.make(self,q.at,Vector3.ONE,"踢一脚" if q.kind=="足球" else "捡起篮球",_use.bind(b))
	b.spot.words = func() -> String: return "踢一脚" if b.kind=="足球" else ("对着篮筐，投！" if b.held else "捡起篮球")
	balls.append(b)

func _use(b: Dictionary) -> void:
	var player := city.travel.player
	if player.held or player.riding: return
	var look: Vector3 = school.global_basis.inverse()*-player.cam.global_basis.z
	if b.kind=="足球":
		var d := Vector3(look.x,0,look.z).normalized()
		b.v = d*12.5+Vector3.UP*clampf(3.4+look.y*7,1.2,7)
		b.flying = true
		return
	if not b.held:
		b.held = true
		return
	b.held = false
	b.flying = true
	var p: Vector3 = b.node.position
	b.v = look*7.5+Vector3.UP*3.5
	for h in spec.hoops:   # 朝着筐投：准头看你对得正不正，远近自己有数
		if h.kind!="篮筐": continue
		var to: Vector3 = h.at-p
		var flat := Vector3(to.x,0,to.z)
		var aim := Vector3(look.x,0,look.z).normalized()
		if flat.length()>13 or flat.length()<0.6 or aim.dot(flat.normalized())<0.94: continue
		var t := 0.75+flat.length()*0.055
		var miss := flat.length()*0.012
		var side := aim.signed_angle_to(flat.normalized(),Vector3.UP)
		b.v = flat.normalized().rotated(Vector3.UP,-side*0.35)*(flat.length()+randf_range(-miss,miss))/t+Vector3.UP*(to.y/t+G*t/2)
		b.shot = true
		return

func _roll(b: Dictionary, dt: float, you: Vector3) -> void:
	var n: Node3D = b.node
	var player := city.travel.player
	if b.held:
		if player.riding or player.held or you.distance_to(n.position)>40: b.held = false
		var eye := player.cam.global_transform
		n.position = school.to_local(eye*Vector3(0.12,-0.34,-0.72))
		b.spot.position = n.position-Vector3.UP*0.5
		return
	if you.distance_squared_to(n.position)>6400 and b.v==Vector3.ZERO: return
	dt = minf(dt,0.04)
	var p := n.position
	var was := p
	var flat := Vector3(p.x-you.x,0,p.z-you.z)
	if flat.length()<0.42 and absf(p.y-you.y)<0.9 and player.velocity.length()>0.5:   # 走过去碰着就滚开
		var push: Vector3 = school.global_basis.inverse()*player.velocity
		push.y = 0
		if flat.dot(push)>-0.05: b.v = push*1.35+flat.normalized()*0.8+Vector3.UP*maxf(b.v.y,0.4)
	var low: float = b.floor+b.r
	if b.v!=Vector3.ZERO:
		b.v.y -= G*dt
		p += b.v*dt
		if p.y<low:
			p.y = low
			var bounce := 0.68 if b.kind=="篮球" else 0.5
			b.v.y = -b.v.y*bounce if b.v.y<-0.9 else 0.0
			b.v.x *= 0.86 if b.v.y>0 else 1.0
			b.v.z *= 0.86 if b.v.y>0 else 1.0
		if p.y<=low+0.01:
			var drag := exp(-dt*(0.9 if b.kind=="篮球" else 1.25))
			b.v.x *= drag
			b.v.z *= drag
			if Vector2(b.v.x,b.v.z).length()<0.08 and absf(b.v.y)<0.3: b.v = Vector3.ZERO
		var q: Vector3 = b.frame.affine_inverse()*p   # 出了场地弹回来
		var w: Vector3 = b.frame.basis.inverse()*b.v
		for axis in [0,2]:
			if absf(q[axis])>b.area[axis]:
				q[axis] = signf(q[axis])*b.area[axis]
				w[axis] = -w[axis]*0.45
		p = b.frame*q
		b.v = b.frame.basis*w
		_target(b,was,p)
		p = _backboard(b,was,p)
		var spin := Vector3(b.v.z,0,-b.v.x)
		if spin.length()>0.01: n.basis = Basis(spin.normalized(),spin.length()*dt/b.r)*n.basis.orthonormalized()
	n.position = p
	b.spot.position = p-Vector3.UP*0.5

func _target(b: Dictionary, was: Vector3, p: Vector3) -> void:
	for h in spec.hoops:
		if h.kind=="篮筐" and b.kind=="篮球" and was.y>h.at.y and p.y<=h.at.y:
			var cross := was.lerp(p,(was.y-h.at.y)/maxf(was.y-p.y,0.001))
			var off := Vector2(cross.x-h.at.x,cross.z-h.at.z).length()
			if off<HOOP*0.85:
				b.v = Vector3(b.v.x*0.12,-2.2,b.v.z*0.12)
				score += 1
				city.travel.notice.emit("%s　投进 %d 个" % [MOODS[score%3],score])
			elif off<HOOP+b.r: b.v = Vector3((cross.x-h.at.x)*6,2.2,(cross.z-h.at.z)*6)
		elif h.kind=="球门" and b.kind=="足球" and b.flying:
			var d: Vector3 = (p-h.at).abs()
			var size: Vector3 = (h.size as Vector3).abs()
			if d.x<size.x and d.y<size.y and d.z<size.z:
				b.flying = false
				b.v *= 0.12
				city.travel.notice.emit("球进了！")

func _backboard(b: Dictionary, was: Vector3, p: Vector3) -> Vector3:
	if b.kind!="篮球": return p
	for h in spec.hoops:
		if h.kind!="篮筐": continue
		var t: Transform3D = b.frame
		var a: Vector3 = t.affine_inverse()*was
		var c: Vector3 = t.affine_inverse()*p
		var e: Vector3 = t.affine_inverse()*h.at
		var side := signf(e.x)
		var wall: float = e.x+side*(0.31-b.r)
		if c.y>2.9 and c.y<3.95 and absf(c.z)<0.9 and a.x*side<=wall*side and c.x*side>wall*side:
			var w: Vector3 = t.basis.inverse()*b.v
			w.x = -w.x*0.55
			b.v = t.basis*w
			c.x = wall
			return t*c
	return p

# ───────── 同学 ─────────
## 三个人半场投篮：带球、出手、抢板，换下一个
func _play(dt: float) -> void:
	var t := _court()
	if _hop.is_empty():
		for q in hoopers: _step(q,dt,0.0,0.0)
		return
	_hop.t += dt
	var spots := [Vector3(-7.4,0.03,2.6),Vector3(-6.4,0.03,-1.2),Vector3(-9.2,0.03,-4.2),Vector3(-9.6,0.03,4.6)]
	var ring := Vector3(-12.57,3.05,0)
	var ball: Node3D = _hop.ball
	for i in hoopers.size():
		var q: Dictionary = hoopers[i]
		var here: Vector3 = t.affine_inverse()*q.node.position
		here.y = 0.03
		var goal: Vector3 = spots[(i+int(_clock/7.0))%4]
		if i==_hop.who:
			if _hop.state=="抢板": goal = Vector3(-11.6,0.03,0.4)
			elif _hop.state=="出手": goal = here
			else: goal = spots[(i*2+int(_clock/11.0))%4]
		var d := goal-here
		var pace := minf(d.length()*2.0,3.2 if _hop.state=="抢板" and i==_hop.who else 1.9)
		if d.length()>0.08: here += d.normalized()*pace*dt
		else: pace = 0.0
		q.node.position = t*here
		_face(q,t.basis*(d if pace>0.4 and i!=_hop.who else ring*Vector3(1,0,1)-here*Vector3(1,0,1)),dt)
		_step(q,dt,pace,clampf(pace/1.4,0,1))
		if i!=_hop.who: continue
		var hand: Vector3 = here+(t.basis.inverse()*(q.node.basis.orthonormalized()*Vector3(0.24,0,-0.34)))
		match _hop.state:
			"带球":
				ball.position = t*(hand+Vector3.UP*(0.12+0.72*absf(sin(_hop.t*5.6))))
				q.limbs[2].rotation.x = 0.75-0.3*absf(sin(_hop.t*5.6))
				q.limbs[2].get_child(0).rotation.x = 0.7
				if _hop.t>2.6: _next("出手",hand+Vector3.UP*1.9)
			"出手":
				for k in 2:
					q.limbs[k*2].rotation.x = 2.7
					q.limbs[k*2].get_child(0).rotation.x = 0.35
				var u: float = _hop.t/1.05
				if u<1:
					ball.position = t*(_hop.from.lerp(ring,u)+Vector3.UP*4.0*1.15*u*(1-u))
				else:   # 落地弹两下
					var f: float = _hop.t-1.05
					ball.position = t*Vector3(ring.x+minf(f,1.4)*0.6,maxf(0.14,3.05-4.9*f*f) if f<0.77 else 0.14+0.8*absf(sin((f-0.77)*4.2))*exp(-(f-0.77)*1.6),0.3*minf(f,1.4))
					if f>0.9:
						_hop.who = (_hop.who+1)%hoopers.size()
						_next("抢板",t.affine_inverse()*ball.position)
			"抢板":
				ball.position = t*Vector3(_hop.from.x,0.14,_hop.from.z)
				if here.distance_to(goal)<0.5: _next("带球",Vector3.ZERO)

func _next(state: String, from: Vector3) -> void:
	_hop.state = state
	_hop.from = from
	_hop.t = 0.0

func _hit(dt: float) -> void:
	for i in paddlers.size():
		var q: Dictionary = paddlers[i]
		var base: Vector3 = spec.tables[0]+Vector3(0,0,1.95 if i==0 else -1.95)
		var want: float = 0.0
		if _rally: want = _rally.next if (_rally.side>0)==(i==1) else _rally.x*0.5
		q.node.position = Vector3(move_toward(q.node.position.x,base.x+want-(0.25 if i==0 else -0.25),dt*1.2),base.y,base.z)
		_step(q,dt,0.8,0.25)
		q.limbs[2].rotation.x = 0.8
		q.limbs[2].get_child(0).rotation.x = 0.9
	if _rally.is_empty(): return
	_rally.t += dt/0.62
	if _rally.t>=1:
		_rally.t = 0.0
		_rally.side = -_rally.side
		_rally.x = _rally.next
		_rally.next = randf_range(-0.5,0.5)
	var u: float = _rally.t
	var z: float = lerpf(1.5,-1.5,u)*_rally.side
	var y: float = 1.0+0.55*u*(0.72-u)*4 if u<0.72 else 0.79+0.26*sin((u-0.72)/0.28*PI/2)
	if u<0.72: y = lerpf(1.02,0.79,u/0.72)+0.34*sin(u/0.72*PI)
	_rally.ball.position = spec.tables[0]+Vector3(lerpf(_rally.x,_rally.next,u),y,z)
	var hitter: Dictionary = paddlers[0 if _rally.side>0 else 1] if paddlers.size()==2 else {}
	if hitter: hitter.limbs[2].rotation.x = 0.8+0.7*exp(-u*6)
