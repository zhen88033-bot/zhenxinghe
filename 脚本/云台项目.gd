extends "res://脚本/游乐设施.gd"
## 闸口按到达顺序放行。人离开队列不保留位置，扣款只发生在 board。
const Spot := preload("res://脚本/人生互动.gd")
enum { SKY, CUP, STAR }
var kind: int
var line: Array = []
var gate: StaticBody3D
var timer := 0.0
var phase := 0.0
var control := 0.0
var rotor := Node3D.new()
var target := Node3D.new()
var cursor := Node3D.new()
var score := 0
var pressed := false
var flash := 0.0
var round_id := 0

func _init(k: int) -> void:
	kind = k
	title = ["浮云气球","蜜桃转杯","追星工坊"][k]
	price = [12,8,5][k]
	least = [1.2,0.9,0.9][k]
	dry = k!=STAR

func build() -> void:
	var s := Shaper.quick()
	add_child(rotor)
	var c := [BLUE,PINK,TEAL][kind] as Color
	s.lathe(Vector3.ZERO,[[5.2,0],[5.1,0.23],[4.9,0.32],[0,0.32]],48,Shaper.PAINT,c)
	s.col(-3.65,0,-3.65,3.65,0.35,3.65)
	var lights := []
	for i in 32:
		var a := Vector3.BACK.rotated(Vector3.UP,i*TAU/32)*5.35
		var b := a.rotated(Vector3.UP,TAU/32)
		if i>=2 and i<30: rail(s,a,b,c)
		lights.append(a+Vector3.UP*0.38)
	bulbs(self,lights,0.18,[c.to_html(false),"ffe8a4"])
	for x: float in [-1.35,1.35]:
		rail(s,Vector3(x,0,6),Vector3(x,0,11),GOLD)
		s.solid_box(x-0.09,0,5.85,x+0.09,3,6.05,Shaper.METAL,c)
	s.box(-2.4,2.55,5.8,2.4,3.45,6.2,Shaper.PAINT,c)
	s.solid_box(-1.32,0,5.94,1.32,1.05,6.14,Shaper.PLANK,CREAM)
	word(title+"  ¥%d"%price,Vector3(0,3,6.23),0.48)
	word("排队  ·  E 购票",Vector3(0,0.72,6.18),0.28,DARK)
	gate = Spot.make(self,Vector3(0,0,6.2),Vector3(2.55,2.3,0.32),"",_ticket)
	gate.words = _offer
	if kind==STAR:
		_gallery(s)
	else:
		if kind==SKY:
			s.lathe(Vector3.ZERO,[[0.6,0],[0.28,18],[0.65,18.3],[0,19]],16,Shaper.METAL,GOLD)
		else:
			s.lathe(Vector3.ZERO,[[0.55,0],[1,2],[0.35,2.5],[0,3]],20,Shaper.GLOSS,CREAM)
			s.ell(Vector3(0,3,0),Vector3.ONE*0.68,16,10,Shaper.GLOSS,RED)
		for i in 4: _pod(i)
	done(s,title)
	for q in seats: q.spot.collision_layer = 0
	_pose()

func _pod(i: int) -> void:
	var pod := Node3D.new()
	rotor.add_child(pod)
	pod.position = Vector3.BACK.rotated(Vector3.UP,i*PI/2)*3.3
	var s := Shaper.quick()
	var color := Color(CANDY[i*2])
	if kind==SKY:
		s.lathe(Vector3.ZERO,[[0,0.35],[0.75,0.35],[1,1.3],[0.88,1.3],[0.7,0.45],[0,0.45]],20,Shaper.PLANK,Color("ba703c"))
		for j in 6:
			var d := Vector3.BACK.rotated(Vector3.UP,j*TAU/6)
			s.tube(d+Vector3.UP*1.3,d*0.65+Vector3.UP*3,0.032,0.032,6,Shaper.METAL,GOLD)
			s.ell(d*0.68+Vector3.UP*4.55,Vector3(0.93,1.94,0.93),12,10,Shaper.CLOTH,color if j%2 else CREAM)
		s.lathe(Vector3.ZERO,[[0.62,2.75],[0.75,3.15]],12,Shaper.METAL,DARK)
		bulbs(pod,[Vector3.UP*2.8],0.55,["ffbf47"])
	else:
		s.lathe(Vector3.ZERO,[[0,0.35],[0.8,0.35],[1.22,1.22],[1.1,1.22],[0.72,0.45],[0,0.45]],32,Shaper.GLOSS,color)
		s.lathe(Vector3.ZERO,[[1.19,1.12],[1.24,1.24],[1.08,1.24]],32,Shaper.METAL,GOLD)
		s.path([Vector3(1,1.13,0),Vector3(1.65,1.15,0),Vector3(1.55,0.72,0),Vector3(0.9,0.55,0)],0.11,8,Shaper.GLOSS,CREAM)
	s.box(-0.48,0.46,-0.34,0.48,0.89,0.34,Shaper.CLOTH,CREAM)
	done(s,"座舱",pod)
	add_seat(pod,Transform3D(Basis.IDENTITY,Vector3.UP*0.9))

func _gallery(s: Shaper) -> void:
	s.solid_box(-4,0,-3.1,4,4,-2.75,Shaper.PAINT,Color("192349"))
	for x: float in [-3.9,3.9]:
		s.solid_box(x-0.1,0,2,x+0.1,4,2.2,Shaper.PAINT,TEAL)
	for i in 12:
		s.box(-4.2+i*0.7,4,-3.4,-3.5+i*0.7,4.24,2.8,Shaper.CLOTH,CREAM if i%2 else TEAL)
		s.box(-3+i*0.5,1.1,-2.74,-2.97+i*0.5,1.34,-2.71,Shaper.PAINT,GOLD)
	s.box(-0.6,0.32,1.4,0.6,0.86,2.3,Shaper.CLOTH,RED)
	add_seat(self,Transform3D(Basis.IDENTITY,Vector3(0,0.87,1.85)))
	add_child(target)
	add_child(cursor)
	var star := Shaper.quick()
	for i in 5:
		var tip := Vector3.UP.rotated(Vector3.FORWARD,i*TAU/5)*0.54
		star.tube(Vector3.ZERO,tip,0.29,0.02,6,Shaper.GLOSS,GOLD)
	done(star,"流星",target)
	var ring := []
	for i in 24: ring.append(Vector3.UP.rotated(Vector3.FORWARD,i*TAU/24)*0.62)
	bulbs(cursor,ring,0.1,["85ffff"])
	word("A D 移环   空格摘星",Vector3(0,3.22,-2.65),0.37)

func _offer() -> String:
	var why: String = park._why(self,0)
	if why!="" and not (running and park.runs(self)): return title+"　"+why
	if not line.is_empty() and line.front()==park.player and not running and seats[0].guest==null: return "购票上场  "+title+(" ¥%d"%price if park.player.life.data.enabled else "")
	if not line.is_empty() and line.front()==park.player: return "已排到，停稳后按 E 购票"
	return "前面还有 %d 人，离开队道取消"%line.find(park.player) if park.player in line else "排队  "+title

func _ticket() -> void:
	var p: Player = park.player
	if not park.runs(self) or p.held: return
	if p not in line: line.append(p)
	if line.front()==p and not seats[0].guest and not running:
		park.board(self,0)
		if rider>=0: line.pop_front()
	else: park.travel.notice.emit(_offer())

func _pose() -> void:
	if kind==STAR:
		target.position = Vector3(2.7*sin(phase),2,-2.5)
		cursor.position = Vector3(control,2,-2.36)
		target.rotation.z = phase
		target.scale = Vector3.ONE*(1+flash)
	else:
		rotor.rotation.y = phase
		for i in seats.size():
			var pod := seats[i].holder
			if kind==SKY:
				pod.position.y = control
				pod.rotation.y = PI+i*PI/2
			else: pod.rotation.y = control*(1 if i%2==0 else -1)

func tick(dt: float, available: bool) -> void:
	var p: Player = park.player
	if p in line:
		var at := to_local(p.global_position)
		if absf(at.x)>1.6 or at.z<5 or at.z>12 or absf(at.y)>2 or p.held or not available: line.erase(p)
	if not running:
		if park.ride==self and park._slide: return
		if rider<0 and seats[0].guest==null: return
		if not due(dt,available): return
		timer = 0
		score = 0
		round_id += 1
	timer += dt
	var braking := cut or timer>=18 or not available
	var axis := p._key(KEY_D)-p._key(KEY_A) if rider>=0 else sin(timer)
	match kind:
		SKY:
			var lift := p._key(KEY_W)-p._key(KEY_S) if rider>=0 else sin(timer*0.5)
			control = move_toward(control,0 if braking else 8+6*lift,dt*(6 if braking else 3))
			phase += dt*control*0.023
		CUP:
			phase += dt*0.72
			control += dt*(0.6+axis*1.9)
		STAR:
			phase += dt*1.48
			control = clampf(control+dt*axis*5,-3,3)
			flash = maxf(0,flash-dt*3)
			var fire := p._key(KEY_SPACE)>0 if rider>=0 else absf(control-target.position.x)<0.35
			if fire and not pressed and flash==0 and absf(control-target.position.x)<0.53:
				score += 1
				flash = 0.8
				phase += PI*0.58
				park.ding(target.global_position)
			pressed = fire
	_pose()
	if braking and (kind!=SKY or control<=0):
		finish(5)
		if rider>=0:
			park.leave()
			if kind==STAR: park.travel.notice.emit("摘到 %d 颗星"%score)

func exit_at(_i: int) -> Vector3:
	return Vector3.INF if running else to_global(Vector3(2.4,0.08,6.7))

func hint() -> String:
	return ["W 升高  S 降低","A / D 反转、加速","A / D 移环  空格摘星  ×%d"%score][kind]+"   E 离开"
