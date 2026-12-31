extends Node3D
## 校内短局。局部 -Z 是玩家进攻方向，位置与击球都取自场上的本人。
const Models := preload("res://脚本/街景造型.gd")
enum { FOOT, BASKET, VOLLEY, TABLE, BIRD, TENNIS }
const NAMES := ["足球","篮球","排球","乒乓球","羽毛球","网球"]
const CENTERS := [Vector3(54,.09,140),Vector3(81.4,.10,33),Vector3(136,.08,72),
	Vector3(195.8,.075,133.6),Vector3(136,.08,196),Vector3(136,.08,212)]
const WIDTH := [33.4,7.5,4.5,.76,2.59,4.115]
const END := [40.,14.,9.,1.37,6.7,11.89]
const NET := [0.,0.,2.42,.91,1.55,.92]
const R := [.11,.12,.105,.036,.04,.058]
const HELP := ["随步带球　, 传中　. 射门　/ 铲断","随步运球　, 传球　. 投篮　/ 抢板或断球",
	", 垫球　. 自传　/ 发球或高点击扣",", 推挡　. 上旋　/ 侧旋　落台后回击",
	", 高远　. 吊球　/ 高点击杀",", 抽击　. 挑高　/ 截击　发球须先落地"]
const KEYS := [KEY_COMMA,KEY_PERIOD,KEY_SLASH]
var player: Player
var kind := -1
var active := false
var practice := false
var score := [0,0]
var hud := Label.new()
var ball: MeshInstance3D
var marker: MeshInstance3D
var bots := []
var holder := 0 # 0 本人，1 对手，2 队友，-1 飞行
var last := 0
var v := Vector3.ZERO
var elapsed := 0.
var flight := 0.
var pause := 0.
var status := ""
var serving := false
var bounces := 0
var touches := 0
var spin := 0.
var rally := 0
var faults := 0
var finished := false
var receiver := -1
var rebound := false
var swing := 0.
var racket: Node3D
var buffered := -1
var buffer_time := 0.
var challenge := 0.

func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hud.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hud.position.y = 92
	hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_theme_font_size_override("font_size",21)
	hud.add_theme_constant_override("outline_size",7)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.hide()

func _here() -> Vector3:
	return to_local(player.global_position) * Vector3(1,0,1)

func _eligible() -> bool:
	return is_instance_valid(player) and not (player.locked or player.riding or player.flying or player.held or player.baby or player.full or player.shop_seated or player.sunk>0 or get_viewport().has_meta("using_pc"))

func _physics_process(dt: float) -> void:
	if not _eligible():
		_leave()
		return
	if not active:
		kind = -1
		var local: Vector3 = get_parent().to_local(player.global_position)
		for i in 6:
			var p: Vector3 = local-CENTERS[i]
			var turn := i in [VOLLEY,BIRD,TENNIS]
			if turn: p = p.rotated(Vector3.UP,-PI/2)
			if absf(p.y)>1.6 or absf(p.x)>WIDTH[i]+1 or absf(p.z)>END[i]+1.6: continue
			kind = i
			position = CENTERS[i]
			rotation.y = PI/2 if turn else 0.
			if p.z<0: rotation.y += PI
			hud.text = "%s　[ 陪练　] 友谊赛　朝场地另一端进攻" % NAMES[i]
			break
		hud.visible = kind>=0
		return
	var me := _here()
	if absf(me.x)>WIDTH[kind]+2 or absf(me.z)>END[kind]+2.6 or absf(to_local(player.global_position).y)>2.5 or (kind>=VOLLEY and me.z<-.15):
		_leave()
		return
	elapsed += dt
	swing = maxf(0,swing-dt)
	if racket:
		racket.position = me+Vector3(.36,1.05+sin(swing*12)*.35,-.38)
		racket.rotation.x = -swing*4
	challenge = maxf(0,challenge-dt)
	_pose()
	if pause>0:
		pause -= dt
		if pause<=0:
			if finished:
				_leave()
				return
			_reset()
	else:
		buffer_time -= dt
		if buffer_time>0 and buffered>=0 and _contact(0):
			_return_ball(0,buffered)
			buffered = -1
		_update_bots(dt)
		if holder>=0: ball.position = _held(holder)
		else: _fly(dt)
	marker.position = Vector3(ball.position.x,.016,ball.position.z)
	if kind==TABLE: marker.position.y = .77
	var title := "陪练" if practice else "友谊赛"
	var hint: String = HELP[kind]
	if kind>=VOLLEY and holder==0: hint = "瞄准对面　按 , . / 发球　"+hint
	hud.text = "%s · %s　%s — %s　熟练 %d　精力 %d　退格离场\n%s\n%s" % [NAMES[kind],title,_points(0),_points(1),_skill(),player.life.data.needs[3],hint,status]

func _pose() -> void:
	var body := player._avatar
	if not body.visible: return
	var strike := sin(swing*PI*4)
	if racket:
		body.reach(1,body.to_local(racket.global_position))
	elif kind==FOOT:
		if swing>0: body.legs[1].rotation.x = strike*1.2
	elif kind==BASKET and holder==0:
		body.reach(1,Vector3(.27,.82+absf(sin(elapsed*6))*.35,-.32))
	elif swing>0 or holder==0:
		for i in 2:
			body.reach(i,Vector3((2*i-1)*.18,1.15+strike*.56,-.42))

func _points(i: int) -> String:
	if kind!=TENNIS: return str(score[i])
	if finished: return "胜" if score[i]>score[1-i] else "负"
	if score.min()>=3: return "占先" if score[i]>score[1-i] else "40"
	return str([0,15,30,40][mini(score[i],3)])

func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo or kind<0 or not _eligible(): return
	var k: int = e.physical_keycode
	if not active:
		if k not in [KEY_BRACKETLEFT,KEY_BRACKETRIGHT]: return
		_start(k==KEY_BRACKETLEFT)
	elif k==KEY_BACKSPACE: _leave()
	elif k in KEYS and pause<=0: _play(KEYS.find(k))
	else: return
	get_viewport().set_input_as_handled()

func _leave() -> void:
	if active:
		for n in get_children():
			if n is Node3D: n.queue_free()
		bots.clear()
		racket = null
	active = false
	kind = -1
	hud.hide()

func _mesh(parent: Node3D, shape: PrimitiveMesh, tone: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tone
	shape.material = mat
	m.mesh = shape
	parent.add_child(m)
	return m

func _bat(parent: Node3D) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	var stick := CylinderMesh.new()
	stick.top_radius = .018
	stick.bottom_radius = .022
	stick.height = .15 if kind==TABLE else .4
	_mesh(n,stick,Color("513733"))
	var head := SphereMesh.new()
	head.radius = .09 if kind==TABLE else .16
	head.height = head.radius*2.5
	var face := _mesh(n,head,Color("dc4537" if kind==TABLE else "d0ecea"))
	face.scale.z = .09
	face.position.y = stick.height*.5+head.radius
	return n

func _start(training: bool) -> void:
	active = true
	practice = training
	score = [0,0]
	finished = false
	faults = 0
	pause = 0
	elapsed = 0
	var shape := SphereMesh.new()
	shape.radius = R[kind]
	shape.height = 2*shape.radius
	ball = _mesh(self,shape,[Color.WHITE,Color.CORAL,Color.GOLD,Color.ORANGE,Color.WHITE,Color.GREEN_YELLOW][kind])
	if kind in [FOOT,BASKET,VOLLEY,TENNIS]:
		for axis in 3:
			var band := TorusMesh.new()
			band.inner_radius = shape.radius*.94
			band.outer_radius = shape.radius*1.02
			var seam := _mesh(ball,band,Color("3c3634") if kind<=BASKET else Color.WHITE)
			seam.rotation[axis] = PI/2
	if kind==BIRD:
		var skirt := CylinderMesh.new()
		skirt.top_radius = .085
		skirt.bottom_radius = .032
		skirt.height = .14
		_mesh(ball,skirt,Color.WHITE).position.y = .09
	var ring := TorusMesh.new()
	ring.inner_radius = .055 if kind==TABLE else .19
	ring.outer_radius = ring.inner_radius*1.33
	marker = _mesh(self,ring,Color.GOLD)
	if kind>=TABLE: racket = _bat(self)
	for i in (2 if kind<=BASKET else 1):
		var n := Node3D.new()
		add_child(n)
		var limbs := Models.pedestrian(n,Models.walker(Color("c34b39" if i==0 else "306891"),i==0,"高中生",Models.DARK,3+i))
		var label := Label3D.new()
		label.text = ("陪练" if practice else "对手") if i==0 else "队友"
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.position.y = 2
		label.pixel_size = .005
		n.add_child(label)
		if kind>=TABLE: _bat(n).position = Vector3(.35,1,-.45)
		bots.append({node=n,limbs=limbs,phase=0.,hit=0.})
	_reset()

func _reset() -> void:
	last = 0
	holder = 0
	buffered = -1
	receiver = -1
	rebound = false
	serving = false
	rally = 0
	touches = 0
	flight = 0
	spin = 0
	status = "看向目标，左右转身控制方向"
	bots[0].node.position = Vector3(0,0,-END[kind]*.72)
	if kind==TABLE: bots[0].node.position.z = -1.83
	if kind<=BASKET:
		bots[0].node.position.z = maxf(-END[kind]+1,_here().z-6)
		bots[1].node.position = _support()
	ball.position = _held(0)

func _skill() -> int:
	return int(player.life.data.get("sports",{}).get(NAMES[kind],0))

func _train() -> void:
	var life := player.life
	if life.data.enabled: life.change(3,-.22)
	if not life.data.has("sports"): life.data.sports = {}
	life.data.sports[NAMES[kind]] = mini(100,_skill()+1)
	swing = .25

func _point(side: int, reason: String, amount := 1) -> void:
	score[side] += amount
	faults = 0
	var limit: int = [3,7,5,11,7,4][kind]
	finished = not practice and score[side]>=limit and (kind<=BASKET or score[side]-score[1-side]>=2)
	status = reason+("　我方得分" if side==0 else "　对方得分")+"　回合 %d"%rally
	if finished:
		status += "　比赛结束"
		player.notice.emit(status)
	pause = 2.5 if finished else 1.35

func _at(i: int) -> Vector3:
	return _here() if i==0 else bots[i-1].node.position

func _held(i: int) -> Vector3:
	var dir := 1 if i==1 else -1
	var h := 1.2
	if kind==FOOT:
		h = .11
		if i==0:
			var movement := global_basis.inverse()*player.velocity
			movement.y = 0
			if movement.length()>.5:
				return _here()+Vector3.UP*h+movement.normalized()*(.53+.18*sin(elapsed*9))
	if kind==BASKET: h = .13+absf(sin(elapsed*6))*.94
	return _at(i)+Vector3(.23,h,dir*(.62 if kind==FOOT else .35))

func _support() -> Vector3:
	var p := _here()
	return Vector3(clampf(p.x+(-4 if p.x>0 else 4),-WIDTH[kind]+1,WIDTH[kind]-1),0,maxf(-END[kind]+3,p.z-4))

func _aim() -> float:
	var look := global_basis.inverse()*-player.cam.global_basis.z
	return clampf(look.x/maxf(.2,-look.z),-2,2)

func _play(key: int) -> void:
	if kind<=BASKET:
		_team_play(key)
	else:
		_return_ball(0,key)

func _launch(target: Vector3, time: float, gravity: float) -> void:
	holder = -1
	flight = 0
	v = (target-ball.position)/time+Vector3.UP*gravity*time*.5
	accel = Vector3.DOWN*gravity

var accel := Vector3.ZERO
var value := 2

func _team_play(key: int) -> void:
	if holder==0:
		if key==2: return
		_train()
		_team_throw(0,key==0)
	elif key==2 and challenge<=0:
		challenge = .48
		var reach := 1.7+_skill()*.004
		if ball.position.y<2.45 and _here().distance_to(ball.position*Vector3(1,0,1))<reach:
			status = "抢到篮板" if rebound else "夺回球权"
			holder = 0
			last = 0
			receiver = -1
			rebound = false
			flight = 0
			_train()
		else: status = "再靠近些，等球落下来"
	elif holder==2 and key==0:
		_team_throw(2,true)

func _team_throw(i: int, passing: bool) -> void:
	last = i
	if i>0: bots[i-1].hit = .3
	ball.position = _held(i)
	var dir := 1 if i==1 else -1
	receiver = (2 if i==0 else 0) if passing else -1
	rebound = false
	rally += 1
	var target := Vector3(0,.75,dir*END[kind])
	if kind==BASKET: target = Vector3(0,3.05,dir*12.57)
	if passing:
		target = _at(receiver)+Vector3.UP*(.12 if kind==FOOT else 1.1)
	var d := ball.position.distance_to(target)
	if not passing:
		if i==0:
			target.x = (ball.position.x+_aim()*absf(target.z-ball.position.z))*(.8 if kind==FOOT else .24)
		else: target.x = sin(elapsed*3)*(2.3 if kind==FOOT else .34)
	value = 3 if d>7 else 2
	status = ("传球" if passing else ("射门" if kind==FOOT else "%d 分出手"%value))
	if kind==FOOT: _launch(target,maxf(.22,d/(13 if passing else 23)),2.0 if passing else 3.8)
	else: _launch(target,maxf(.3,d/13) if passing else 1.1+d*.032,9.8)

func _update_bots(dt: float) -> void:
	for j in bots.size():
		var q: Dictionary = bots[j]
		var n: Node3D = q.node
		var old := n.position
		var dest := ball.position+v*.18 if holder<0 else ball.position
		dest.y = 0
		var speed := 4.1
		if j==1:
			dest = _support() if receiver!=2 or holder>=0 else n.position
			if holder==2: dest = Vector3(0,0,-END[kind]+2)
		elif kind<=BASKET:
			if holder==1: dest = Vector3(0,0,END[kind]-2)
			elif practice: dest = Vector3(0,0,-END[kind]+1)
			elif holder>=0: dest.z -= .38
		else:
			speed = 2.1 if kind==TABLE else 4.8
			if last==1 or holder==0 or dest.z>0: dest = Vector3(0,0,-END[kind]*.7)
			dest.z = -1.83 if kind==TABLE else clampf(dest.z,-END[kind]-.35,-.6)
		dest.x = clampf(dest.x,-WIDTH[kind],WIDTH[kind])
		n.position = old.move_toward(dest,dt*speed)
		var delta := ball.position-n.position
		if holder==j+1: delta = dest-n.position
		n.rotation.y = atan2(-delta.x,-delta.z)
		var moving := old.distance_to(n.position)/dt
		q.phase += dt*moving*3.5
		Models.walk_cycle(q.limbs,q.phase,minf(moving,1))
		q.hit -= dt
		if q.hit>0:
			q.limbs[1 if kind==FOOT else 2].rotation.x = 1.35
		elif kind>=TABLE: q.limbs[2].rotation.x = .85
	flight += dt
	if kind>=VOLLEY:
		if holder<0 and last==0 and _contact(1):
			_return_ball(1,rally%3)
		return
	var gap := _at(1).distance_to(ball.position*Vector3(1,0,1))
	if holder==2 and flight>1.25: _team_throw(2,_at(2).z>-END[kind]+8)
	elif holder==1 and flight>.8 and _at(1).z>END[kind]-8: _team_throw(1,false)
	elif not practice and holder!=1 and last!=1 and gap<.85 and ball.position.y<1.85 and flight>.28:
		holder = 1
		flight = 0
		status = "被断球，追上按 / 反抢"
	elif holder<0 and rebound and ball.position.y<1.6 and gap<1.1 and not practice:
		holder = 1
		flight = 0

func _contact(i: int) -> bool:
	if holder>=0: return i==0
	var p := ball.position
	if (i==0 and p.z<0) or (i==1 and p.z>0): return false
	if last==i and (kind!=VOLLEY or serving or touches>=3 or flight<.22): return false
	if kind==TABLE and bounces!=1: return false
	if kind==TENNIS and serving and bounces==0: return false
	var reach := .99 if kind==TABLE else 1.65
	if i==0: reach += _skill()*.003
	return p.y<=(1.65 if kind==TABLE else 3.2) and _at(i).distance_to(p*Vector3(1,0,1))<=reach

func _return_ball(i: int,key: int) -> void:
	if not _contact(i):
		if i==0:
			status = "靠近落点，等球到身前"
			buffered = key
			buffer_time = .19
		return
	var serve := holder==0
	var p := ball.position
	if serve and (p.z<=0 or (kind==TABLE and _here().z<1.37) or (kind==TENNIS and _here().z<11.89)):
		status = "退到本方底线后发球"
		return
	if not serve and key==2 and kind in [VOLLEY,BIRD] and p.y<1.65:
		if i==0:
			status = "击点太低，改用 , 救球"
			return
		key = 0
	if i==0: _train()
	else: bots[0].hit = .32
	touches = touches+1 if last==i else 1
	last = i
	serving = serve
	bounces = 0
	rally += 1
	spin = 0
	var dir := -1 if i==0 else 1
	var depth: float = END[kind]*.73
	var time := 1.55
	var gravity := 9.8
	var floor_y: float = R[kind]
	var action := ""
	match kind:
		VOLLEY:
			action = ["垫起","托传","扣球"][key]
			if not serve and i==0 and key<2 and touches<3:
				_launch(_here()+Vector3(0,1.4,-.3),1.32 if key==0 else 1.6,9.8)
				status = "%s · 第 %d 触　跟进按 / 扣球"%[action,touches]
				return
			time = 1.85 if serve or key!=2 else .87
		TABLE:
			floor_y += .76
			action = ["推挡","上旋","侧旋"][key]
			spin = [0.,1.,-1.][key]
			time = [.72,.58,.77][key]
			gravity = 6.8 if key!=1 else 9.
		BIRD:
			action = ["高远球","网前吊球","扣杀"][key]
			depth = [5.9,2.3,4.7][key]
			time = [2.05,1.38,.72][key]
			if serve: time = maxf(time,1.4)
		TENNIS:
			action = ["抽击","挑高","截击"][key]
			time = [1.23,1.85,.96][key]
			if serve:
				depth = 5.4
				time = 1.22
	var x: float = p.x+_aim()*(absf(p.z)+depth) if i==0 else sin(rally*2.3)*WIDTH[kind]*(.24 if practice else .69)
	if serve and kind in [BIRD,TENNIS]:
		x = (-1 if _here().x>=0 else 1)*maxf(.45,absf(x))
	var target := Vector3(x,floor_y,dir*depth)
	if serve and kind==TABLE:
		# 第一跳先落本方，再按拍面旋转转向对面
		table_target = target
		target = Vector3(p.x*.72,.796,.64)
		time = .32
		bounces = -1
	_launch(target,time,gravity)
	if kind==BIRD:
		# 水平阻力，初速按阻力积分反算
		var factor := 1.55*time/(1-exp(-1.55*time))
		v.x *= factor
		v.z *= factor
	status = ("发球 · " if serve else "")+action+"　回合 %d"%rally

var table_target := Vector3.ZERO

func _fly(dt: float) -> void:
	var old := ball.position
	if kind==BIRD:
		var drag := exp(-1.55*dt)
		v.x *= drag
		v.z *= drag
		ball.quaternion = Quaternion(Vector3.UP,-v.normalized())
	if kind!=BIRD: ball.rotate_x(dt*v.z*2)
	ball.position += (v+accel*dt*.5)*dt
	v += accel*dt
	var p := ball.position
	if kind<=BASKET:
		_team_flight(old,p)
		return
	if old.z*p.z<=0 and old.z!=p.z and p.y<NET[kind]+R[kind]:
		_fault("触网")
		return
	var floor_y: float = R[kind]+(.76 if kind==TABLE else 0.)
	if p.y>floor_y or v.y>=0: return
	if bounces==1:
		_point(last,"二跳未接")
	elif absf(p.x)>WIDTH[kind] or absf(p.z)>END[kind]:
		_fault("出台" if kind==TABLE else "出界")
	elif bounces==-1:
		if p.z<=0:
			_fault("发球未先落本台")
			return
		bounces = 0
		ball.position.y = floor_y
		_launch(table_target,.56,7.)
	elif (p.z>0)==(last==0): _fault("未过网")
	elif kind in [TABLE,TENNIS]:
		if serving and kind==TENNIS and absf(p.z)>6.4:
			_fault("发球长了")
			return
		bounces = 1
		faults = 0
		ball.position.y = floor_y
		v.y = -v.y*(.68 if kind==TABLE else .56)
		v.z *= 1.18 if spin>0 else .72
		if spin<0: v.x += 1.55
		status = "落台 · 现在拍击" if kind==TABLE else "一跳 · 二跳前回击"
	else: _point(last,"界内落地")

func _fault(reason: String) -> void:
	if kind==TENNIS and serving and faults==0:
		faults = 1
		status = reason+"　第二发"
		pause = 1.
	else: _point(1-last,reason)

func _team_flight(old: Vector3,p: Vector3) -> void:
	if receiver>=0 and p.distance_to(_at(receiver)+Vector3.UP*(.12 if kind==FOOT else 1.1))<.72:
		holder = receiver
		receiver = -1
		last = holder
		flight = 0
		status = "队友接应　按 , 要球" if holder==2 else "接到回传"
		return
	var side := 1 if last==1 else 0
	if kind==FOOT and absf(p.z)>=40:
		if absf(p.x)<2.89 and p.y<2.19: _point(0 if p.z<0 else 1,"进球！")
		else: _dead("偏出球门")
		return
	if kind==BASKET and old.y>=3.05 and p.y<3.05 and not rebound:
		var cross_at := old.lerp(p,(old.y-3.05)/(old.y-p.y))
		if Vector2(cross_at.x,absf(cross_at.z)-12.57).length()<.22:
			_point(side,"%d 分命中"%value,value)
			return
		rebound = true
		if absf(p.x)<1 and absf(p.z)>12: v.z *= -.38
		status = "未中　靠近按 / 抢篮板"
	if p.y<R[kind]:
		ball.position.y = R[kind]
		v.y = absf(v.y)*.61
		v.x *= .7
		v.z *= .7
		rebound = true
	if absf(p.z)>END[kind]+.2 or absf(p.x)>WIDTH[kind] or flight>5: _dead("死球")

func _dead(reason: String) -> void:
	status = reason+"　重新开球"
	pause = 1.
