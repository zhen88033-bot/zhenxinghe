extends "res://脚本/单位.gd"
## 电、热、气、水这几处的底子：外头开场就搭，里头的人和机器走近了才搭（网格和衣服在别的线程做好）。
## 热电厂.gd、供电所.gd、自来水厂.gd、公用园.gd 都从这儿来。
const Valve := preload("res://脚本/手上动作/阀门.gd")
const Dial := preload("res://脚本/手上动作/表盘.gd")
const Carry := preload("res://脚本/手上动作/搬.gd")
const Fire := preload("res://脚本/火场.gd")
const F := 0.06
const PALE := Color("e8e9e4")
const WARN := Color("e9b93a")
const RED := Color("d2261c")
const NO_TRIAL := "这会儿没有合适的活给你试，过会儿再来"
var ASK := []
var PITCH := ""
var centre := Vector3.ZERO     # 离这儿多近算走近了
var folk := []                 # [名字, 女, 工服, 年纪, 种子, 站哪, 朝哪, 闲话]，头一个是管事的
var ready_ := false
var tool := Carry.new()
var workers := {}              # 名字 -> [人, 位置, 朝向]
var night := false
var _inner: Node3D
var _job := -1
var _drawn := {}
var _slow := 0.0
var _said := 0
var _outdoor: Array[Light3D] = []

func _setup_tool() -> void:
	add_child(tool)
	tool.build()

func link(travel: Travel, owner_hud) -> void:
	player = travel.player
	tool.player = player
	link_post(job_title(),travel,owner_hud)

func job_title() -> String: return ""
func hiring_post() -> bool: return is_instance_valid(post)

# ───────── 走近了才搭 ─────────
func inside(_s: Shaper) -> void: pass      # 在别的线程里画，只许碰 s
func furnish() -> void: pass               # 会动的、能按的
func work(_dt: float, _here: Vector3) -> void: pass
func slow() -> void: pass

func _begin() -> void:
	_drawn = {s=Shaper.quick(),looks=folk.map(func(q): return Looks.look(int(q[1]),q[2],1,q[4]%4,q[3],q[4]))}
	var d := _drawn
	_job = WorkerThreadPool.add_task(func() -> void:
		inside(d.s)
		d.cut = d.looks.map(func(l): return Actor.tailor_data(l)),false,"搭"+String(name))

func _arrive() -> void:
	WorkerThreadPool.wait_for_task_completion(_job)
	_job = -1
	_inner = Node3D.new()
	_inner.name = "里头"
	add_child(_inner)
	_inner.add_child(_drawn.s.build("陈设"))
	for i in folk.size():
		var q: Array = folk[i]
		var a := Actor.new()
		a.gear = false
		a.look = _drawn.looks[i]
		a.long_hair = a.look.woman
		a.prepared = _drawn.cut[i]
		_inner.add_child(a)
		a.scale = Vector3.ONE*a.look.height
		if i==0 and hiring_post(): _chief(a,q[5],q[6])
		else:
			workers[q[0]] = [a,q[5],q[6]]
			var sp := Spot.make(a,Vector3.ZERO,Vector3(0.75,1.8,0.75),"跟%s说话"%q[0],_chat.bind(i))
			a.set_meta("spot",sp)
	furnish()
	_drawn = {}
	ready_ = true
	slow()

func _chat(i: int) -> void:
	_said += 1
	hud.say("%s：%s"%[folk[i][0],folk[i][7][_said%folk[i][7].size()]],4.5)

## 马上搭好，测试、截图用
func finish_now() -> void:
	if ready_: return
	if _job<0: _begin()
	_arrive()

func _exit_tree() -> void:
	if not _cash.get_parent(): _cash.free()  # 未搭好内景或不设岗位时，钱还没挂到管事人旁边
	if _job>=0: WorkerThreadPool.wait_for_task_completion(_job)
	_job = -1

func boss_near() -> bool: return ready_ and is_instance_valid(chief.actor) and super()

func _physics_process(dt: float) -> void:
	if not world: return
	var here := to_local(player.global_position)
	var far := Vector2(here.x-centre.x,here.z-centre.z).length() if world.in_city else INF
	_slow -= dt
	if _slow<=0:
		_slow = 0.5
		var h: float = world.day_night.hour
		night = h<6.8 or h>18.5
		for l in _outdoor: l.visible = night
		if hiring_post(): post.remind()
		if ready_: slow()
	if not ready_:
		if _job>=0:
			if WorkerThreadPool.is_task_completed(_job): _arrive()
		elif far<AWAKE: _begin()
		return
	var near := far<AWAKE*1.2
	if _inner.visible!=near: _inner.visible = near
	if far>AWAKE and not (hiring_post() and (post.duty or post.piece)): return
	if is_instance_valid(chief.actor): _tick_chief(dt)
	for title: String in workers: _tick_worker(workers[title],title)
	work(dt,here)

func _tick_worker(w: Array, title: String) -> void:
	var a: Node3D = w[0]
	if not a.is_visible_in_tree(): return
	var to: Vector3 = to_local(player.global_position)-w[1]
	var yaw: float = w[2]
	if Vector2(to.x,to.z).length()<2.6 and absf(to.y)<2: yaw = atan2(-to.x,-to.z)
	if w.size()<4: w.append(yaw)
	w[3] = lerp_angle(w[3],yaw,0.08)
	a.position = w[1]
	a.pose(w[3],0,0,false,false)
	busy(a,title,Time.get_ticks_msec()*0.001)

func busy(_a: Node3D, _title: String, _t: float) -> void: pass

func _idle(a: Node3D, t: float) -> void:   # 翻记录本
	a.head.rotation.x = -0.35
	a.reach(0,Vector3(-0.14,0.98,-0.4))
	a.reach(1,Vector3(0.12+0.05*sin(t*1.7),1.0,-0.42))

# ───────── 派活 ─────────
func geared(on: bool) -> void:
	if on or not ready_: return
	tool.free_hands()

# ───────── 常用的零件 ─────────
func _light(at: Vector3, reach: float, power: float, outdoor := false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.omni_range = reach
	l.light_energy = power
	l.light_color = Color("ffe2b4") if outdoor else Color("fff6e8")
	l.distance_fade_enabled = true
	l.distance_fade_begin = 70
	l.distance_fade_length = 20
	if outdoor: _outdoor.append(l)
	add_child(l)
	return l

func _put(s: Shaper, title: String, at := Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var mi := s.build(title)
	mi.position = at
	(parent if parent else _inner).add_child(mi)
	return mi

## 按住 E 干的一处。words 每次现问
func hold_spot(at: Vector3, size: Vector3, words: Callable, parent: Node3D = null) -> StaticBody3D:
	var b := Spot.make(parent if parent else _inner,at,size,"",Callable())
	b.action = func() -> void: _held = b
	b.words = words
	return b

func lamp(at: Vector3, r: float, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := SphereMesh.new()
	b.radius = r
	b.height = r*2
	b.radial_segments = 14
	b.rings = 7
	b.material = StandardMaterial3D.new()
	b.material.emission_enabled = true
	mi.mesh = b
	mi.position = at
	parent.add_child(mi)
	return mi

static func tone(mi: MeshInstance3D, c: Color, glow := 2.0) -> void:
	var m: StandardMaterial3D = mi.mesh.material
	m.albedo_color = c.darkened(0.0 if glow>0 else 0.55)
	m.emission = c
	m.emission_energy_multiplier = glow

## 蒙在东西上的一层灰、一层泥，alpha 是还剩多少
static func film(mi: GeometryInstance3D, tint: Color, a := 0.75) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 1.0
	m.albedo_color = Color(tint,a)
	mi.material_overlay = m
	return m

## 脚下的地有多高
func level(p: Vector3) -> float:
	var from := to_global(p+Vector3.UP*1.0)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,from+Vector3.DOWN*2.2,1 | DriveVehicle.ROAD_MASK,[player.get_rid()]))
	return to_local(hit.position).y if hit else p.y

# ───────── 值班房 ─────────
## 一层平房，18 米宽、10 米深，门朝 +Z；o 是门脸左下角。左边管事的办公室，当中过道，右边更衣室
static func house(s: Shaper, o: Vector3, tint: Color) -> void:
	s.at(o.x,0,o.z)
	s.solid_box(0,-0.3,-10,18,F+0.01,0,Shaper.FLOOR_TILE,Color("d8d6cc"))
	s.wall_x(0,18,0,0.24,F,3.4,[[1.5,6.5,1.0,2.4],[9,11,F,2.5],[14.6,17,1.0,2.4]],Shaper.WALL_TILE,PALE)
	s.wall_x(0,18,-10,0.24,F,3.4,[[2,6,1.2,2.4],[13,17,1.6,2.4]],Shaper.WALL_TILE,PALE)
	for x: float in [0.0,18.0]: s.wall_z(-10,0,x,0.24,F,3.4,[],Shaper.WALL_TILE,PALE)
	for q in [[1.5,6.5,1.0,0.0],[14.6,17,1.0,0.0],[2,6,1.2,-10.0],[13,17,1.6,-10.0]]:
		s.glass(Vector3(q[0],q[2],q[3]),Vector3(q[1],q[2],q[3]),Vector3(q[1],2.4,q[3]),Vector3(q[0],2.4,q[3]),Vector3(0,0,1 if q[3]>-5 else -1))
		s.col(q[0],q[2],q[3]-0.05,q[1],2.4,q[3]+0.05)
		for k in 4: s.box(lerpf(q[0],q[1]-0.06,k/3.0),q[2],q[3]-0.07,lerpf(q[0],q[1]-0.06,k/3.0)+0.06,2.4,q[3]+0.07,Shaper.CHROME,STEEL)
	for x: float in [8.0,12.0]: s.wall_z(-9.9,-0.1,x,0.14,F,3.3,[[-4.2,-2.6,F,2.4]],Shaper.PLASTER,Color("f1f0ea"))
	s.solid_box(-0.4,3.4,-10.4,18.4,3.6,0.4,Shaper.CONCRETE,Color("cfccc2"))
	s.box(-0.45,3.3,0.38,18.45,4.1,0.5,Shaper.PAINT,tint)
	s.box(-0.02,F,0.12,18.02,0.7,0.16,Shaper.PAINT,tint,{})
	s.box(9,F,0.11,11,0.71,0.17,Shaper.FLOOR_TILE,Color("d8d6cc"))
	# 管事的桌椅
	s.solid_box(2.3,F+0.7,-6.0,5.7,F+0.76,-5.2,Shaper.WOOD,Color("a87a4c"))
	for x: float in [2.35,5.05]: s.solid_box(x,F,-5.95,x+0.6,F+0.7,-5.25,Shaper.WOOD,Color("8d6440"))
	s.box(4.5,F+0.76,-5.8,5.1,F+0.78,-5.4,Shaper.PLAIN,Color("f4f2ea"))
	s.lathe(Vector3(2.7,F+0.76,-5.6),[[0.05,0],[0.05,0.1],[0,0.1]],14,Shaper.GLOSS,Color("e9ecec"))
	s.box(3.76,F+0.36,-7.1,4.24,F+0.42,-6.6,Shaper.CLOTH,DARK)
	s.box(3.76,F+0.42,-7.18,4.24,F+0.95,-7.1,Shaper.CLOTH,DARK)
	s.tube(Vector3(4,F,-6.85),Vector3(4,F+0.36,-6.85),0.03,0.03,8,Shaper.METAL,DARK)
	for i in 3: s.solid_box(0.3+i*0.95,F,-9.8,1.2+i*0.95,F+1.9,-9.2,Shaper.PAINT,Color("9fb0ac"))
	s.box(7.9,1.2,-8.8,7.93,2.6,-5.2,Shaper.GLOSS,Color("f6f7f5"))
	# 更衣柜、长凳
	for i in 8:
		var x := 12.3+i*0.66
		s.solid_box(x,F,-9.86,x+0.63,F+1.85,-9.36,Shaper.PAINT,tint.lightened(0.45))
		s.box(x+0.03,F+0.06,-9.36,x+0.6,F+1.8,-9.345,Shaper.PAINT,tint.lightened(0.55))
		s.box(x+0.5,F+0.95,-9.345,x+0.53,F+1.1,-9.32,Shaper.CHROME,STEEL)
	s.solid_box(13.2,F+0.4,-7.0,17,F+0.46,-6.6,Shaper.WOOD,Color("a87a4c"))
	for x: float in [13.4,16.7]: s.box(x,F,-6.95,x+0.08,F+0.4,-6.65,Shaper.METAL,DARK)
	for x: float in [4,10,15]: Parts.lit(s,x-0.6,3.3,-5.2,x+0.6,3.34,-4.8,Color("fff4e0"),1.6)
	s.pop()

## 值班房里要能按的：红纸、更衣柜
func _house_marks(o: Vector3, sign_: String, title: String, rows: String) -> void:
	_word(sign_,o+Vector3(9,3.7,0.52),0.5)
	_red_paper(Transform3D(Basis.IDENTITY,o+Vector3(12.8,1.6,0.14)),title,rows)
	Spot.make(self,o+Vector3(12.8,1.1,0.15),Vector3(1.2,1.1,0.16),"",func() -> void: hud.say("红纸上写着：%s"%PITCH,6)).words = func() -> String: return "看看招工的红纸" if post.hiring() else "墙上留着红纸的浆糊印"
	_word("办公室",o+Vector3(8.09,2.65,-3.4),0.2,DARK,PI/2)
	_word("更衣室",o+Vector3(11.91,2.65,-3.4),0.2,DARK,-PI/2)
	var locker := Spot.make(self,o+Vector3(14.9,F,-9.6),Vector3(5.2,1.9,0.6),"",post.locker)
	locker.words = post.locker_words
	_light(o+Vector3(4,2.9,-4.6),7,1.2)
	_light(o+Vector3(10,2.9,-4),5,1.0)
	_light(o+Vector3(15,2.9,-5),7,1.2)
	_light(o+Vector3(10,3.1,2),9,1.8,true)
