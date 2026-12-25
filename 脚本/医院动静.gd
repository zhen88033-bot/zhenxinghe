extends Node3D
## 附属医院里会动的东西：自动门、扶梯、挂钟、纸鹤、旗子、救护车警灯、夜里亮起的窗，还有来看病的人和推车的护士。
## 坐标是医院自己的，挂在 附属医院.gd 底下。人离得远时只有外头的灯和旗在动。
const Art := preload("res://脚本/医院陈设.gd")
const Actor := preload("res://脚本/旅人.gd")
const PACE := 1.05          ## 走路多快，米每秒
const BELT := .55           ## 扶梯多快，沿水平方向
const AISLE := 15.8         ## 候诊椅中间的过道
const HALLWAY := 1.35       ## 诊室门前的走廊
const CORNER := Vector3(25.4,.08,-12)  ## 来的人从楼角后头出现，走的人到这儿就不见了
const CARE := 32.0          ## 在诊室里坐多久，秒
const PATROL := [Vector3(-20.6,.08,.15),Vector3(20.6,.08,.15)]

var h: Node3D               # 附属医院
var open: Array[float] = [0,0,0,0,0,0,0,0]   ## 八间诊室的门开了多少
var walkers := []           ## {node, path, then, phase, dept, seat, wait}，同一个字典也在 h.people 里
var night: Node3D
var _leaves := []           # [左扇, 右扇]
var _gates := []            # [左扇, 右扇, 门中点 x, 宽, 开了多少]
var _stairs := []           # [梯级, 1 上 -1 下]
var _phase := 0.0
var _hands: Array[Node3D] = []
var _cranes := Node3D.new()
var _flag: MeshInstance3D
var _beacons := []          # [红的那组, 蓝的那组]
var _nurse := {}
var _busy := {}             # 哪间诊室里坐着人
var _ding := AudioStreamPlayer3D.new()

func setup(hospital: Node3D) -> void:
	h = hospital
	name = "动静"
	h.add_child(self)

func _mesh(title: String,parent: Node3D,draw: Callable) -> MeshInstance3D:
	var s := Shaper.quick()
	draw.call(s)
	var mi := s.build(title)
	parent.add_child(mi)
	return mi

## 院内的：跟着 hall 一起藏
func inside() -> void:
	var made := []
	for k in [-1.0,1.0]: made.append(_mesh("门扇",h.hall,Art.leaf.bind(k)))
	for i in 8:
		var pair := []
		for j in 2:
			var leaf := MeshInstance3D.new()
			leaf.mesh = made[1-j].mesh
			leaf.name = "%s门%d" % [h.ROOMS[i],j]
			leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			h.hall.add_child(leaf)
			pair.append(leaf)
		_leaves.append(pair)
	for m in made: m.queue_free()
	for q in [[-7.4,1.0],[7.4,-1.0]]:
		var belt := _mesh("梯级",h.hall,Art.steps)
		belt.position.x = q[0]
		belt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_stairs.append([belt,q[1]])
		_belt(q[0],q[1])
	var face := _mesh("挂钟",h.hall,Art.clock.bind(.62))
	face.position = Vector3(0,6.0,-.8)
	for q in [[.34,.045],[.5,.03]]:
		var hand := _mesh("表针",face,func(s: Shaper) -> void: s.box(-q[1]/2,-.08,.062,q[1]/2,q[0],.07,Shaper.PLAIN,Color("2a3033")))
		_hands.append(hand)
	h.hall.add_child(_cranes)
	_cranes.position = Vector3(0,Art.SKY,7.9)
	_mesh("纸鹤",_cranes,Art.cranes)
	h.hall.add_child(_ding)
	_ding.stream = preload("res://资源/声音/ding.wav")
	_ding.volume_db = -17
	_ding.max_distance = 16
	_ding.position = Vector3(AISLE,3.2,9.7)

## 外头看得见的：大门、旗、警灯、夜窗
func outside(ambulance: Node3D) -> void:
	for q in [[0.0,2.6],[18.65,1.3]]:
		var w: float = q[1]/2
		var pair := []
		for j in 2: pair.append(_mesh("自动门",self,Art.glass_leaf.bind(w,2.98)))
		_gates.append([pair[0],pair[1],q[0],w,0.0])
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
	_flag.scale = Vector3.ONE*.42
	_flag.extra_cull_margin = 2
	add_child(_flag)
	for k: float in [-1.0,1.0]:
		var set_ := Node3D.new()
		ambulance.add_child(set_)
		var c := Color("ff3b30") if k>0 else Color("3f7bff")
		_mesh("警灯",set_,func(s: Shaper) -> void: h.Parts.lit(s,minf(k*.11,k*.73),2.415,.29,maxf(k*.11,k*.73),2.59,.63,c,3.2)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var l := OmniLight3D.new()
		l.position = Vector3(k*.5,2.9,.4)
		l.light_color = c
		l.light_energy = 1.6
		l.omni_range = 7
		l.distance_fade_enabled = true
		l.distance_fade_begin = 40
		set_.add_child(l)
		_beacons.append(set_)

## 扶梯踩得住的坡，带着人走
func _belt(x: float,way: float) -> void:
	var b := StaticBody3D.new()
	b.name = "扶梯"
	var c := CollisionShape3D.new()
	var box := BoxShape3D.new()
	var rise := Art.DECK-.08
	var slope := atan2(rise,Art.RUN)
	box.size = Vector3(1.1,.2,Vector2(rise,Art.RUN).length()+.1)
	c.shape = box
	b.add_child(c)
	h.hall.add_child(b)
	b.transform = Transform3D(Basis(Vector3.RIGHT,slope),Vector3(x,(Art.DECK+.08)/2,(Art.FOOT+Art.EDGE)/2))
	b.position -= b.basis.y*.1
	b.set_meta("way",way)
	b.constant_linear_velocity = h.global_basis*Vector3(0,rise/Art.RUN,-1)*BELT*way

# ───────── 每一帧 ─────────
func _process(dt: float) -> void:
	if h==null or h.life==null: return
	var day: DayNight = h.life.day
	var t := Time.get_ticks_msec()*.001
	if night: night.visible = day.sun_height<1.0
	var up := smoothstep(6.0,6.25,day.hour)*(1.0-smoothstep(19.0,19.25,day.hour))
	_flag.visible = up>.01
	_flag.position = Vector3(1.29,lerpf(2.0,10.6,up),24.2)
	var on := fmod(t,1.1)
	_beacons[0].visible = on<.12 or on>.2 and on<.32
	_beacons[1].visible = on>.55 and on<.67 or on>.75 and on<.87
	var you := h.to_local(h.life.player.global_position)
	for g in _gates:
		var want: bool = _near(you,g[2],g[3]+.7,6.9,13.6) or walkers.any(func(q): return _near(q.node.position,g[2],g[3]+.7,7.6,12.6))
		g[4] = move_toward(g[4],float(want),dt*1.7)
		var k: float = smoothstep(0,1,g[4])*g[3]*.96
		g[0].position = Vector3(g[2]-g[3]-k,0,10.0)
		g[1].position = Vector3(g[2]+k,0,10.0)
	if not h.near: return
	_phase = fposmod(_phase+dt*BELT/.4,1.0)
	for q in _stairs:
		var u := _phase if q[1]>0 else 1.0-_phase
		q[0].position = Vector3(q[0].position.x,u*.245,-u*.4)
	_hands[0].rotation.z = -day.hour/12.0*TAU
	_hands[1].rotation.z = -fmod(day.hour,1.0)*TAU
	_cranes.rotation.y = t*.07
	for i in 8:
		var x: float = i*6-21
		var want: bool = you.y<3 and _near(you,x,1.7,-3.3,1.5) or walkers.any(func(q): return q!=_nurse and q.dept==i and _near(q.node.position,x,1.3,-3.3,1.6))
		open[i] = move_toward(open[i],float(want),dt*1.9)
		var k: float = smoothstep(0,1,open[i])
		_leaves[i][0].position = Vector3(x-1-k,0,-.835)
		_leaves[i][1].position = Vector3(x+k,0,-.835)
	for q in walkers.duplicate(): _walk(q,dt,you)

func _near(p: Vector3,x: float,wide: float,z0: float,z1: float) -> bool: return absf(p.x-x)<wide and p.z>z0 and p.z<z1 and p.y<2

# ───────── 走动的人 ─────────
func _walk(q: Dictionary,dt: float,you: Vector3) -> void:
	var a: Node3D = q.node
	if q.wait>0:
		q.wait -= dt
		if q.wait<=0 and q.then.is_valid(): q.then.call()
		return
	if q.path.is_empty(): return
	var to: Vector3 = q.path[0]-a.position
	to.y = 0
	var ahead := to.normalized()
	var gap := you-a.position
	var lead: float = 1.45 if q==_nurse else .95
	var blocked := gap.length()<lead and gap.normalized().dot(ahead)>.35   # 你挡在前头就等一等
	if q!=_nurse:   # 前头有人也让一让
		for o in walkers:
			if o==q: continue
			var d: Vector3 = o.node.position-a.position
			if d.length()<.8 and d.normalized().dot(ahead)>.6 and o.path and ahead.dot((o.path[0]-o.node.position).normalized())>-.2: blocked = true
	q.stuck = q.get("stuck",0.0)+dt if blocked else 0.0
	if q.stuck>1.4:   # 等了一会儿还不让，就从旁边绕过去
		q.stuck = 0.0
		var side := Vector3(-ahead.z,0,ahead.x)
		if gap.dot(side)>0: side = -side
		q.path.push_front(a.position+ahead*1.5+side*.95)
		q.path.push_front(a.position+ahead*.15+side*.95)
		return
	var pace := 0.0 if blocked else PACE*(.8 if q==_nurse else 1.0)
	if to.length()<=maxf(pace*dt,.03):
		a.position = Vector3(q.path[0].x,a.position.y,q.path[0].z)
		q.path.pop_front()
		if q.path.is_empty() and q.then.is_valid(): q.then.call()
		return
	a.position += ahead*pace*dt
	q.phase += pace*dt*5.8
	q.yaw = lerp_angle(q.yaw,atan2(-ahead.x,-ahead.z),1-exp(-dt*7))
	if not a.visible: return
	a.pose(q.yaw,0,q.phase,false,false,false,false,false,Vector3(0,0,-pace))
	if q==_nurse:
		for i in 2: a.reach(i,Vector3((i*2-1)*.2,.97,-.4))

func _go(q: Dictionary,path: Array,then: Callable) -> void:
	q.path = path
	q.then = then
	q.wait = 0.0
	if not q in walkers: walkers.append(q)

## 从外头拐进大门、走到一座椅子跟前
func _route(from_seat: bool,seat: Array) -> Array:
	var c := Art.chair(seat[0],seat[1])
	var ax := AISLE*signf(c.x)
	var r := [Vector3(ax,.08,HALLWAY),Vector3(ax,.08,c.z+.75),Vector3(c.x,.08,c.z+.75)]
	if from_seat: r.reverse()
	return r

func _hide_at(side: float) -> Array:   # 西头让开楼梯电梯那座楼
	var x := CORNER.x if side>0 else -31.0
	return [Vector3(0,.08,HALLWAY),Vector3(0,.08,11.4),Vector3(x,.08,11.4),Vector3(x,.08,CORNER.z)]

## 叫到号了：有人在等、那间也空着，就起身进去看病
func called(dept: int) -> void:
	if h.near and h.indoors(h.life.player.global_position): _ding.play()
	if _busy.has(dept) or h.pointer_dept()==dept: return
	var list: Array = h.people.filter(func(q): return q.seat and q.seat[0]<8 and not q in walkers)
	if list.is_empty(): return
	var q: Dictionary = list.pick_random()
	var seat: Array = q.seat
	q.seat = []
	q.phase = 0.0
	q.dept = dept
	_busy[dept] = true
	q.node.position = Art.chair(seat[0],seat[1])+Vector3(0,0,.6)
	var x := dept*6-21.0
	_go(q,_route(true,seat)+[Vector3(x,.08,HALLWAY),Vector3(x,.08,-2.4),Vector3(x-.2,.08,-5.6)],_seen_to.bind(q))

func _seen_to(q: Dictionary) -> void:
	var x: float = q.dept*6-21.0
	q.node.position = Vector3(x-.2,-.24,-6.2)
	q.node.sit(0,-.2)
	q.wait = CARE
	q.then = _leave.bind(q)

func _leave(q: Dictionary) -> void:
	var x: float = q.dept*6-21.0
	_busy.erase(q.dept)
	q.node.position = Vector3(x-.2,.08,-5.6)
	q.yaw = PI
	_go(q,[Vector3(x,.08,-2.4),Vector3(x,.08,HALLWAY)]+_hide_at(1.0 if x>0 else -1.0),_gone.bind(q))

func _gone(q: Dictionary) -> void:
	walkers.erase(q)
	h.people.erase(q)
	q.node.queue_free()

## 新来一位，从楼角走进来坐下。seat 先占着，别人坐不了
func arrive(guest: int,seat: Array) -> void:
	var a: Node3D = h.guest(guest)
	var side := signf(Art.chair(seat[0],seat[1]).x)
	var path := _hide_at(side)
	path.reverse()
	a.position = path[0]
	var q := {node=a,yaw=PI,seat=[],phase=0.0,path=[],then=Callable(),wait=0.0,dept=-1,booked=seat,guest=guest}
	h.people.append(q)
	_go(q,path+_route(false,seat),_settle.bind(q))

func _settle(q: Dictionary) -> void:
	walkers.erase(q)
	var seat: Array = q.booked
	q.booked = []
	if h.seat==seat or h._taken(seat[0],seat[1]):   # 位子让你先坐了，换一座
		var spare := range(5).filter(func(i): return not h._taken(seat[0],i) and h.seat!=[seat[0],i])
		if spare.is_empty(): return _go(q,_route(true,seat)+_hide_at(signf(Art.chair(seat[0],seat[1]).x)),_gone.bind(q))
		seat = [seat[0],spare[0]]
	h.sit_down(q,seat)

func nurse() -> void:
	var a := Actor.new()
	a.gear = false
	a.long_hair = true
	a.hair = Color("432f2b")
	a.coat = h.MINT
	a.grown("护士",true,4021,29)
	a.position = PATROL[0]
	h.add_child(a)
	h._shade(a)
	var cart := _mesh("小药车",a,Art.trolley)
	cart.position = Vector3(0,0,-.72)
	cart.layers = h.LAYER
	cart.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_nurse = {node=a,yaw=PI,seat=[],phase=0.0,path=[],then=Callable(),wait=0.0,dept=-1}
	h.people.append(_nurse)
	_round(1)

func _round(i: int) -> void: _go(_nurse,[PATROL[i]],func() -> void:
	_nurse.wait = 4.0
	_nurse.then = _round.bind(1-i))

## 人走远了，路上的都收掉
func clear() -> void:
	for q in walkers.duplicate():
		if q!=_nurse: _gone(q)
	_busy.clear()
