extends Node3D
## 商场大厅和主力店里的人和玩法。铺子里头的店员、买卖归 沿街店面.gd，这里管大厅：逛街的人、服务台、长凳、扭蛋、冰淇淋、
## 冰场、抓娃娃、投篮、打地鼠、蹦床、滑梯、海洋球、电影。都是走到跟前动手，玩到一半随时能走开；全是临时状态，不进存档。
## 位置来自 商场内景.gd 的 marks、steps、benches，都是商场坐标。
const Person := preload("res://脚本/旅人.gd")
const Resident := preload("res://脚本/沿街居民.gd")
const H := 5.2
const PACE := 1.1
const CROWD := 9
const TOYS := ["小熊","白兔","蓝猫","粉熊","绿兔","棕猫"]
const FLAVOURS := [["奶油","f5ead2"],["草莓","e88a9a"],["巧克力","6b4430"],["抹茶","a9cf9a"],["蓝莓","8f9fd8"],["芒果","f0c060"]]
const CHATTER := ["孩子非要去三楼滑滑梯，我在这儿歇会儿。","四楼火锅店要排号，先逛一圈。","说好只看看，手里已经拎了两袋。","外头冷，进来暖和暖和。","一楼冰场你去滑了吗？我摔了三跤。","等朋友，他们说到了，其实刚出门。",
	"换季打折，给我妈挑件外套。","今晚的电影还有好位置，要看赶紧。","这儿的扭蛋机我投了五回，回回都是同一只兔子。"]

var city: City
var stream
var folk
var mall
var player: Player
var b := {}
var root: Node3D
var lamp: OmniLight3D
var todo := []
var people := []
var staff := {}
var seat := {}
var hand := Node3D.new()
var held := {}            # 手里的：{kind, left, t}
var tickets := 0          # 电玩城的奖票，出了商场作废
var film := false         # 买了电影票
var skate := {}           # 穿着冰鞋：{lap, turn, last, t}
var claws := []
var hoops := []
var moles := {}
var stars := []
var billiards:Node3D
var balls := []           # 飞着的篮球
var floor_at := -1
var _soak := 0.0

func setup(c: City,s) -> void:
	city = c
	stream = s
	folk = s.folk
	mall = s.mall
	name = "商场里的人"

func _notification(what: int) -> void:
	if what==NOTIFICATION_PREDELETE and is_instance_valid(hand) and hand.get_parent()==null: hand.free()

func _exit_tree() -> void: close()

func say(words: String) -> void: if player: player.notice.emit(words)

func open(site: Dictionary) -> void:
	close()
	b = site
	root = Node3D.new()
	root.name = "人·"+b.get("title","商场")
	root.transform = b.face
	add_child(root)
	# 陈设自带亮度，人没有。这盏灯只照人那一层，跟着你走
	lamp = OmniLight3D.new()
	lamp.omni_range = 19
	lamp.omni_attenuation = 0.55
	lamp.light_energy = 0.75
	lamp.light_color = Color("fff1dc")
	lamp.light_specular = 0.2
	lamp.light_cull_mask = folk.LAYER
	root.add_child(lamp)
	todo = [_lobby,_seats,_rink,_claws,_hoops,_moles,_billiards,_stars,_cinema]

func close() -> void:
	stand()
	_free_step()
	_drop()
	skate = {}
	film = false
	tickets = 0
	floor_at = -1
	for q in [todo,people,claws,hoops,stars,balls]: q.clear()
	staff.clear()
	moles = {}
	billiards=null
	if is_instance_valid(root):
		root.hide()
		root.queue_free()
	root = null
	b = {}

func _free_step() -> void:
	if is_instance_valid(player):
		player.grip = 1.0
		player.stride = 1.0

func _spot(parent: Node3D,pos: Vector3,size: Vector3,words: Callable,act: Callable): return folk._spot({},parent,pos,size,words,act)
func _ring(pitch: float,length: float,at: Vector3,loud: float,rough := 0.0) -> void: folk._ring(pitch,length,root.to_global(at),loud,rough)
func _mesh(key: String,draw: Callable) -> MeshInstance3D: return folk._shaped("商场"+key,draw)

func _toy(i: int) -> MeshInstance3D:
	return _mesh("玩偶%d" % i,func(q: Shaper):
		mall.s = q
		mall.toy(i))

# ───────── 每一拍 ─────────
func _physics_process(dt: float) -> void:
	if b.is_empty(): return
	if city.travel: player = city.travel.player
	elif folk.player: player = folk.player
	if not player or not is_visible_in_tree(): return
	var p := root.to_local(player.global_position)
	var within: bool = stream.inside(b,city.to_local(player.global_position)) and p.z<0
	lamp.position = Vector3(p.x,floorf(clampf(p.y+0.5,0,15.7)/H)*H+4.3,p.z)
	if mall.jobs.is_empty() and todo: todo.pop_front().call()
	if not within:
		if skate or held or film or tickets: _leave()
		if player.grip!=1.0 or player.stride!=1.0: _free_step()
	var f := clampi(floori((p.y+0.6)/H),0,3)
	if todo.is_empty(): _crowd(f,p,dt)
	if seat: _sitting(dt)
	if held: _hold(dt)
	_ground(p,f,within,dt)
	for q in claws: _claw(q,dt)
	for q in hoops: _hoop(q,p,dt)
	for q in balls.duplicate(): _fly(q,dt)
	if moles: _mole(p,dt)
	_catch(p,dt)

func _leave() -> void:
	if skate: say("冰鞋还给柜台了")
	elif tickets: say("%d 张奖票没换，出门就作废了" % tickets)
	skate = {}
	film = false
	tickets = 0
	_drop()

# ───────── 逛街的人 ─────────
func _hire(key: String,outfit: int,at: Vector3,yaw: float,words: Callable,act: Callable) -> void:
	var p: Person = folk.person(outfit)
	root.add_child(p)
	folk._lit(p)
	_shade(p)
	p.position = at
	var pick := absi(hash([b.seed_id,key]))
	staff[key] = {node=p,name=Resident.SURNAMES[pick%20]+Resident.LAST[pick/20%20],yaw=yaw,home=yaw,phase=float(pick%7),f=roundi((at.y-0.05)/H)}
	_spot(p,Vector3.ZERO,Vector3(0.75,1.85,0.62),words,act)

func _shade(p: Node3D) -> void:
	for mi in p.find_children("*","GeometryInstance3D",true,false): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## 绕着大厅走的那一圈，再从圈上拐去扶梯、花坛、主力店门口
func _loop(f: int) -> Array:
	var x: float = b.w/2-(9.5 if b.w>=80 else 4.5)
	var y := H*f+0.05
	return [Vector3(-x,y,-9.75),Vector3(x,y,-9.75),Vector3(x,y,-26.4),Vector3(-x,y,-26.4)]

func _walk_to(g: Dictionary,to: Vector3) -> void:   # 顺着圈走到离目标最近的地方
	var ring := _loop(g.f)
	var from: Vector3 = g.path[-1].at if g.path else g.node.position
	var z0: float = -9.75 if from.z>-18 else -26.4
	var z1: float = -9.75 if to.z>-18 else -26.4
	var add := func(v: Vector3) -> void: g.path.append({at=v,ride=0.0})
	add.call(Vector3(clampf(from.x,ring[0].x,ring[1].x),ring[0].y,z0))
	if z0!=z1:
		var side: float = 11.5*(1.0 if (from.x+to.x)*0.5+g.lean>0 else -1.0)
		add.call(Vector3(side,ring[0].y,z0))
		add.call(Vector3(side,ring[0].y,z1))
	add.call(Vector3(to.x,ring[0].y,z1))
	if absf(to.z-z1)>0.05: add.call(to)

func _errand(g: Dictionary) -> void:
	var r: RandomNumberGenerator = g.rng
	var y: float = H*g.f+0.05
	var x: float = b.w/2-(9.5 if b.w>=80 else 4.5)
	if r.randf()<0.34:   # 坐扶梯换一层
		var ways: Array = mall.steps.filter(func(q): return (q.floor if q.up else q.floor+1)==g.f)
		var q: Dictionary = ways[r.randi()%ways.size()]
		var a: Vector3 = q.low if q.up else q.high
		var z: Vector3 = q.high if q.up else q.low
		var out := signf(a.z-z.z)
		var mouth := a+Vector3(0,0,out*1.35)
		_walk_to(g,Vector3(mouth.x,y,mouth.z))
		g.path.append({at=a,ride=0.0})
		g.path.append({at=z,ride=mall.SPEED*Vector2(1,0.5).length()})
		g.path.append({at=z-Vector3(0,0,out*1.35),ride=0.0})
		g.f = q.floor+1 if q.up else q.floor
		return
	# 到哪家铺子跟前看看橱窗
	var front := r.randf()<0.6
	var tx := r.randf_range(-x,x)
	if g.f==0 and front and absf(tx)<9.5: tx = 11.0*signf(tx+0.01)
	_walk_to(g,Vector3(tx,y,-9.0 if front else -27.2))
	g.path.append({look=0.0 if not front else PI,time=r.randf_range(3,9)})

func _join(f: int) -> void:
	var g := {rng=RandomNumberGenerator.new(),phase=0.0,yaw=0.0,t=0.0,wait=0.0,path=[],f=f,lean=0.0,due=0,lag=0.0}
	g.rng.seed = hash([b.seed_id,people.size(),floori(stream.hour*4)])
	g.lean = g.rng.randf_range(-6,6)
	g.node = folk.person([10,8,11,6,5,7,4][people.size()%7])
	g.words = CHATTER[g.rng.randi()%CHATTER.size()]
	var pick: int = g.rng.randi()
	g.name = Resident.SURNAMES[pick%20]+Resident.LAST[pick/20%20]
	root.add_child(g.node)
	folk._lit(g.node)
	_shade(g.node)
	_place(g,f)
	_spot(g.node,Vector3.ZERO,Vector3(0.6,1.8,0.6),func(): return "和%s聊两句" % g.name,func(): say("%s：%s" % [g.name,g.words]))
	people.append(g)

func _place(g: Dictionary,f: int) -> void:
	var ring := _loop(f)
	g.f = f
	g.path.clear()
	g.node.position = Vector3(g.rng.randf_range(ring[0].x,ring[1].x),ring[0].y,-9.75 if g.rng.randf()<0.5 else -26.4)
	if f==0 and absf(g.node.position.x)<9 and g.node.position.z>-10: g.node.position.x = 12.0*signf(g.node.position.x+0.01)

func _crowd(f: int,you: Vector3,dt: float) -> void:
	var opened: bool = stream.hour>=10 and stream.hour<22
	if opened and people.size()<CROWD+3 and Engine.get_physics_frames()%6==0: _join(f)
	for i in people.size():
		var g: Dictionary = people[i]
		var p: Person = g.node
		# 你换了楼层，别的楼层上看不见的人也跟过来，留两个在原处
		if absi(g.f-f)>=1 and g.path.is_empty() and i>4 and not g.has("ice") and p.position.distance_to(you)>9 and not p.suit._seen.is_on_screen(): _place(g,f)
		p.visible = opened or p.position.distance_to(you)<20
		_stroll(g,you,dt)
	for key in staff:
		var c: Dictionary = staff[key]
		c.node.visible = opened and absi(c.f-f)<2
		if not c.node.visible or not folk.city or c.f!=f: continue
		if not _moves(c,dt): continue
		var gap: Vector3 = you-c.node.position
		c.yaw = lerp_angle(c.yaw,atan2(-gap.x,-gap.z) if gap.length()<3.5 else c.home,1-exp(-c.lag*5))
		c.phase += c.lag
		c.lag = 0.0
		c.node.pose(c.yaw,0,0,false,false)
		if c.get("busy",0.0)>0:
			c.busy -= dt
			for k in 2: c.node.reach(k,Vector3((k*2-1)*0.12,1.08+0.05*sin(c.phase*9+k),-0.42))

## 眼前的每拍摆手脚，远的、画面外的隔几拍
func _moves(q: Dictionary,dt: float) -> bool:
	q.lag = q.get("lag",0.0)+dt
	var tick := Engine.get_physics_frames()
	if tick<q.get("due",0): return false
	var d: float = q.node.global_position.distance_to(player.global_position)
	var gap := 1 if d<7 else 2 if d<14 else 4
	if d>=7 and not q.node.suit._seen.is_on_screen(): gap = 12
	q.due = tick+gap
	return true

func _stroll(g: Dictionary,you: Vector3,dt: float) -> void:
	var p: Person = g.node
	if g.has("ice"): return _glide(g,dt)
	if g.path.is_empty(): return _errand(g)
	var next: Dictionary = g.path[0]
	if next.has("look"):
		g.t += dt
		if _moves(g,dt):
			g.yaw = lerp_angle(g.yaw,next.look,1-exp(-g.lag*6))
			g.lag = 0.0
			p.pose(g.yaw,-0.2,0,false,false)
			var beat := fmod(g.t,4.2)
			if beat<2.0: p.reach(1,Vector3(0.27,0.75,-0.1).lerp(Vector3(0.10,1.30,-0.46),sin(beat/2.0*PI)))
		if g.t>=next.time:
			g.t = 0.0
			g.path.pop_front()
		return
	var gap: Vector3 = next.at-p.position
	var dir := Vector3(gap.x,0,gap.z).normalized()
	var ahead := func(q: Vector3) -> bool: return (q-p.position).length()<0.85 and (q-p.position).dot(dir)>0.25
	var ride: float = next.ride
	if ride==0 and g.wait<2.0 and (ahead.call(you) or people.any(func(o): return not is_same(o,g) and ahead.call(o.node.position))):
		g.wait += dt
		if _moves(g,dt):
			g.lag = 0.0
			p.pose(g.yaw,0,0,false,false)
		return
	g.wait = maxf(0,g.wait-dt*0.6)
	var speed := ride if ride>0 else PACE
	p.position = p.position.move_toward(next.at,speed*dt)
	if gap.length()>0.05: g.yaw = lerp_angle(g.yaw,atan2(-dir.x,-dir.z),1-exp(-dt*8))
	if ride==0: g.phase += PACE*dt*3.85
	if _moves(g,dt):
		g.lag = 0.0
		p.pose(g.yaw,0,g.phase if ride==0 else 0.0,false,false,false,false,false,Vector3(0,0,-PACE) if ride==0 else Vector3.ZERO)
		if ride>0: p.reach(1,Vector3(0.45,1.02,-0.30))   # 扶着扶手
	if p.position.distance_to(next.at)<0.03: g.path.pop_front()

## 冰场里那几位绕着圈滑，一脚一脚蹬
func _glide(g: Dictionary,dt: float) -> void:
	g.t += dt
	if not _moves(g,dt): return
	g.lag = 0.0
	var r: Rect2 = mall.marks["冰"]
	var c := r.get_center()
	var a: float = g.t*(0.26+0.05*fmod(g.node.get_instance_id(),3))
	var wide := r.size/2-Vector2.ONE*(1.1+0.5*sin(g.t*0.3))
	var at := func(u: float) -> Vector3: return Vector3(c.x+cos(u)*wide.x,0.065,c.y+sin(u)*wide.y)
	var p: Vector3 = at.call(a)
	var d: Vector3 = at.call(a+0.05)-p
	g.node.position = p
	g.node.pose(atan2(-d.x,-d.z),0,g.t*2.4,false,false,false,false,false,Vector3(0,0,-0.9))
	for k in 2: g.node.reach(k,Vector3((k*2-1)*0.52,1.02+0.08*sin(g.t*2.4+k*PI),-0.05))

# ───────── 门厅、长凳、扭蛋、冰淇淋 ─────────
func _lobby() -> void:
	var tips := ["一楼往里走是冰场，换了鞋再上冰，不会滑也不怕，扶着边走。","二楼里头是电玩城：抓娃娃、投篮、打地鼠，中央有免费七球练习桌。","三楼儿童乐园，蹦床上头挂着星星，够着就算你的。","四楼影城买张票就能进，随到随看，看一半走也行。","扶梯靠右站，左边留给赶时间的人。"]
	var n := [0]
	_hire("服务台",5,Vector3(0,0.05,-7.35),PI,func(): return "问问有什么好玩的",func():
		say("%s：%s" % [staff["服务台"].name,tips[n[0]%tips.size()]])
		n[0] += 1)
	_gashapon(mall.marks["扭蛋"])
	_ice(mall.marks["冰淇淋"])

func _seats() -> void:
	for q in mall.benches: _chair(q[0],q[1],0.5,"坐下歇歇")
	for q in mall.marks["座"]: _chair(q[0],q[1],0.62,"坐这儿")

func _chair(at: Vector3,yaw: float,wide: float,words: String) -> void:
	_spot(root,at,Vector3(wide,0.62,wide),func() -> String:
		if seat and seat.at==at: return "歇着 · 移动起身" if words=="坐下歇歇" else _watch_words()
		return words,func():
		if not (seat and seat.at==at): sit(at,yaw,words!="坐下歇歇")
		elif seat.show: _nibble())

func sit(at: Vector3,yaw: float,show: bool) -> void:
	folk.stand()
	stand()
	seat = {at=at,yaw=yaw,show=show,body=mall.seats_body,t=0.0}
	player.add_collision_exception_with(seat.body)
	player.global_position = root.to_global(at+Vector3.UP*0.03)
	player.velocity = Vector3.ZERO
	player.shop_seated = true
	player.look_to(yaw+root.global_rotation.y,0.06 if show else -0.04)
	player.reset_physics_interpolation()
	if show: seat.bite = _spot(root,at,Vector3(0.3,0.3,0.3),_watch_words,_nibble)

func stand() -> void:
	if not seat: return
	var q := seat
	seat = {}
	if is_instance_valid(q.get("bite")): q.bite.queue_free()
	if not is_instance_valid(player): return
	player.shop_seated = false
	if is_instance_valid(q.body): player.remove_collision_exception_with(q.body)
	if is_instance_valid(root) and not player.riding and root.to_local(player.global_position).distance_to(q.at)<1.2:
		player.global_position = root.to_global(q.at+Basis(Vector3.UP,q.yaw)*Vector3(0,0.05,-0.72))
		player.reset_physics_interpolation()

func _sitting(dt: float) -> void:
	seat.t += dt
	if seat.t<0.15: return
	if player.locked or player.flying or player.riding or player.held or player.steering() or root.to_local(player.global_position).distance_to(seat.at)>0.6: return stand()
	var bite: Node3D = seat.get("bite")   # 手边的爆米花：看着银幕也按得到
	if bite:
		bite.collision_layer = 2 if held and held.kind=="爆米花" else 0
		bite.global_position = player.ahead()
	folk.feel(3,dt*0.3)
	if seat.show and film: folk.feel(5,dt*0.35)

func _gashapon(t: Transform3D) -> void:
	for i in 6:
		var x := (i-2.5)*0.58
		var knob := _mesh("旋钮",func(q: Shaper):
			q.tube(Vector3.ZERO,Vector3(0,0,0.03),0.075,0.075,18,Shaper.METAL,Color("c9ced0"),true)
			q.box(-0.065,-0.016,0.03,0.065,0.016,0.06,Shaper.METAL,Color("e8b23a")))
		root.add_child(knob)
		knob.transform = t*Transform3D(Basis.IDENTITY,Vector3(x-0.10,0.46,0.285))
		var m := {ball=null,busy=false,prize=0}
		_spot(root,t*Vector3(x,0.05,0.22),Vector3(0.5,1.2,0.5),func() -> String:
			return "扭着呢" if m.busy else ("打开扭蛋" if m.ball else "扭一个 ¥5"),func():
			if m.busy: return
			if m.ball:
				m.ball.queue_free()
				m.ball = null
				_give("玩偶",_toy(m.prize),12.0)
				folk.feel(5,5)
				say("扭到一只%s！挂在手上晃来晃去" % TOYS[m.prize])
				return
			if not folk.pay(5): return
			m.busy = true
			m.prize = randi()%6
			var c := Color.from_hsv(m.prize/6.0,0.6,0.95)
			var ball := _mesh("扭蛋%d" % m.prize,func(q: Shaper):
				q.ell(Vector3.ZERO,Vector3.ONE*0.055,14,10,Shaper.PLAIN,c)
				q.tube(Vector3(0,-0.006,0),Vector3(0,0.006,0),0.058,0.058,16,Shaper.PLAIN,Color.WHITE,true))
			for k in 6: get_tree().create_timer(0.12*k).timeout.connect(func(): if is_instance_valid(root): _ring(700+k*40,0.05,t*Vector3(x,0.5,0.3),0.2,0.5))
			var move := knob.create_tween()
			move.tween_property(knob,"rotation:z",knob.rotation.z-TAU,0.8)
			move.tween_callback(func():
				root.add_child(ball)
				ball.position = t*Vector3(x+0.05,0.42,0.24)
				var fall := ball.create_tween()
				fall.tween_property(ball,"position",t*Vector3(x+0.05,0.19,0.33),0.28).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
				fall.parallel().tween_property(ball,"rotation",Vector3(4,2,0),0.28)
				fall.tween_callback(func():
					_ring(320,0.08,t*Vector3(x,0.2,0.33),0.3)
					m.ball = ball
					m.busy = false)))

func _ice(t: Transform3D) -> void:
	_hire("冰淇淋",3,t*Vector3(0,0,-0.85),t.basis.get_euler().y+PI,func(): return "聊两句",func(): say("%s：芒果的今天卖得最好，草莓是真果肉。" % staff["冰淇淋"].name))
	for i in 6:
		var o: Array = FLAVOURS[i]
		_spot(root,t*Vector3((i-2.5)*0.30,0.92,0.05),Vector3(0.28,0.42,0.28),func(): return "来一支%s甜筒 ¥8" % o[0],func():
			if staff["冰淇淋"].get("busy",0.0)>0: return
			if held:
				say("手里还拿着东西呢")
				return
			if not folk.pay(8): return
			staff["冰淇淋"].busy = 1.4
			get_tree().create_timer(1.4).timeout.connect(func():
				if not is_instance_valid(root): return
				_give("甜筒",_mesh("甜筒"+o[0],func(q: Shaper):
					q.tube(Vector3(0,-0.02,0),Vector3(0,0.13,0),0.004,0.042,14,Shaper.PLAIN,Color("d9a45c"))
					q.ell(Vector3(0,0.155,0),Vector3(0.052,0.046,0.052),14,9,Shaper.PLAIN,Color(o[1]))
					q.ell(Vector3(0.008,0.21,0),Vector3(0.038,0.036,0.038),14,9,Shaper.PLAIN,Color(o[1]).lightened(0.12))),28.0)
				say("%s甜筒，边走边吃" % o[0])))

# ───────── 手里拿着的 ─────────
func _give(kind: String,mesh: Node3D,time: float) -> void:
	_drop()
	held = {kind=kind,left=time,all=time}
	hand.add_child(mesh)
	_hold(0)

func _drop() -> void:
	held = {}
	if not is_instance_valid(hand): return
	for c in hand.get_children():
		c.hide()
		c.queue_free()

func _hold(dt: float) -> void:
	var holder: Node3D = player._avatar if player.third_person else player.cam
	if hand.get_parent()!=holder:
		if hand.get_parent(): hand.reparent(holder,false)
		else: holder.add_child(hand)
	hand.position = Vector3(0.34,0.95,-0.30) if player.third_person else Vector3(0.25,-0.29,-0.5)
	hand.rotation = Vector3(0,PI-0.3,0) if player.third_person else Vector3(0.05,PI-0.35,0)
	var k := 1.0 if player.third_person else 0.75
	held.left -= dt
	if held.kind=="甜筒":   # 一口口变小
		k *= lerpf(0.72,1.0,clampf(held.left/held.all,0,1))
		folk.feel(5,dt*0.45)
		folk.feel(1,dt*0.35)
	hand.scale = Vector3.ONE*k
	if held.left<=0 and held.kind!="爆米花":
		if held.kind=="甜筒": say("甜筒吃完了，手指有点黏")
		_drop()

# ───────── 脚底下：冰面、海洋球、蹦床 ─────────
func _ground(p: Vector3,f: int,within: bool,dt: float) -> void:
	var m: Dictionary = mall.marks
	if not within or not m.has("座"): return
	var on: bool = f==0 and p.y<0.4 and (m["冰"] as Rect2).has_point(Vector2(p.x,p.z))
	var pool: bool = f==2 and p.y<H*2+0.5 and (m["球池"] as Rect2).has_point(Vector2(p.x,p.z))
	player.grip = (0.10 if skate else 0.14) if on else 1.0
	player.stride = (1.75 if skate else 0.45) if on else 0.5 if pool else 1.0
	var speed := Vector2(player.velocity.x,player.velocity.z).length()
	if pool and speed>0.5:
		_soak += dt
		if _soak>0.45:
			_soak = 0.0
			_ring(randf_range(180,260),0.08,p,0.18,0.5)
			folk.feel(5,0.4)
	if on and speed>1.2:
		_soak += dt
		if _soak>0.55:
			_soak = 0.0
			_ring(randf_range(1500,1900),0.22,p,0.10,0.92)
	if on and skate:
		var c: Vector2 = (m["冰"] as Rect2).get_center()
		var a := atan2(p.z-c.y,p.x-c.x)
		skate.t += dt
		if skate.last<9: skate.turn += wrapf(a-skate.last,-PI,PI)
		skate.last = a
		if absf(skate.turn)>=TAU:
			skate.turn = 0.0
			skate.lap += 1
			_ring(1046,0.4,p,0.25)
			say("滑完第 %d 圈 · %.1f 秒%s" % [skate.lap,skate.t,"　比上一圈快" if skate.get("best",INF)<INF and skate.t<skate.best else ""])
			skate.best = minf(skate.get("best",INF),skate.t)
			skate.t = 0.0
			if skate.lap<=10: folk.feel(5,4)
	elif skate: skate.last = 9.0
	# 蹦床：一落上去就弹起来，按着跳跃弹得更高
	if f==2 and player.is_on_floor() and player.velocity.y<=0.1 and p.y<H*2+0.5 and (m["蹦床"] as Rect2).grow(-0.1).has_point(Vector2(p.x,p.z)):
		player.velocity.y = 7.0 if player._key(KEY_SPACE)>0 else 4.8
		_ring(110,0.18,p,0.35,0.2)

# ───────── 冰场 ─────────
func _rink() -> void:
	var at: Vector3 = mall.marks["冰鞋"]
	_hire("冰场",9,at+Vector3(0,0,-0.95),PI,func(): return _skate_words(),_skate_use)
	_spot(root,at,Vector3(3.6,1.3,1.0),_skate_words,_skate_use)
	for i in 3:
		var p: Person = folk.person([8,10,4][i])
		root.add_child(p)
		folk._lit(p)
		_shade(p)
		people.append({node=p,ice=true,rng=RandomNumberGenerator.new(),path=[],f=0,t=i*2.1,yaw=0.0,phase=0.0,lag=0.0,due=0,wait=0.0,lean=0.0,name="",words=""})
		_spot(p,Vector3.ZERO,Vector3(0.6,1.8,0.6),func(): return "打个招呼",func(): say(["“别看脚，看前头就不摔！”","“我第三回来，总算敢松手了。”","“你先滑，我靠边。”"][i]))

func _skate_words() -> String: return "还冰鞋" if skate else "换冰鞋上冰 ¥15"

func _skate_use() -> void:
	if skate:
		say("%s：滑了 %d 圈，不错。鞋放这儿就行。" % [staff["冰场"].name,skate.lap])
		skate = {}
		return
	if not folk.pay(15): return
	skate = {lap=0,turn=0.0,last=9.0,t=0.0}
	say("%s：鞋带系紧。门在左边，绕着圈滑，冰上收不住脚就靠边。" % staff["冰场"].name)

# ───────── 抓娃娃 ─────────
func _claws() -> void:
	for t: Transform3D in mall.marks["娃娃机"]:
		var q := {t=t,at=Vector2(0.1,-0.1),down=0.0,step="",time=0.0,toys=[],grab=null,out=null,grip=false,rig=Node3D.new()}
		root.add_child(q.rig)
		q.claw = _mesh("爪子",func(s: Shaper):
			s.tube(Vector3(0,0,0),Vector3(0,0.05,0),0.045,0.045,14,Shaper.METAL,Color("d5d8da"),true)
			for i in 3:
				var a := i*TAU/3
				var u := Vector3(cos(a),0,sin(a))
				s.path([u*0.03,u*0.085-Vector3.UP*0.03,u*0.095-Vector3.UP*0.09,u*0.045-Vector3.UP*0.14],0.009,6,Shaper.METAL,Color("d5d8da")))
		q.wire = _mesh("爪绳",func(s: Shaper): s.tube(Vector3.ZERO,Vector3.UP,0.006,0.006,6,Shaper.PLAIN,Color("33373b")))
		q.rig.add_child(q.claw)
		q.rig.add_child(q.wire)
		for i in 13:
			var spot := Vector2(-0.36+(i%4)*0.23+randf_range(-0.04,0.04),-0.36+(i/4)*0.21+randf_range(-0.03,0.03))
			if spot.x<-0.05 and spot.y>0.05: continue   # 井口上不放
			var n := randi()%6
			var o := _toy(n)
			root.add_child(o)
			o.scale = Vector3.ONE*0.82
			o.position = t*Vector3(spot.x,0.865,spot.y)
			o.rotation.y = randf()*TAU
			q.toys.append({node=o,at=spot,n=n})
		# 操作台上五个键，各是各的
		for d in [["左",Vector3(-0.38,0,0.66),Vector2(-1,0)],["右",Vector3(-0.20,0,0.66),Vector2(1,0)],["里",Vector3(-0.02,0,0.61),Vector2(0,-1)],["外",Vector3(-0.02,0,0.73),Vector2(0,1)],["抓",Vector3(0.28,0,0.66),Vector2.ZERO]]:
			var grab: bool = d[0]=="抓"
			var key := _mesh("键"+d[0],func(s: Shaper): s.tube(Vector3.ZERO,Vector3(0,0.022,0),0.055 if grab else 0.036,0.05 if grab else 0.032,16,Shaper.GLOW if grab else Shaper.PLAIN,Color("e8403c") if grab else Color("ffd24a"),true))
			root.add_child(key)
			key.position = t*(d[1]+Vector3(0,0.772,0))
			var flat := Vector3(0.30,0.12,0.24) if grab else Vector3(0.17,0.12,0.24 if d[2].x!=0 else 0.12)
			_spot(root,t*(d[1]+Vector3(0,0.75,0)),flat,func(): return _claw_words(q,d[0]),func(): _claw_key(q,d[0],d[2],key))
		_spot(root,t*Vector3(-0.30,0.18,0.60),Vector3(0.40,0.40,0.24),func(): return "拿出%s" % TOYS[q.out.n] if q.out else "",func():
			if not q.out: return
			q.out.node.queue_free()
			_give("玩偶",_toy(q.out.n),20.0)
			say("抓到的%s归你了！" % TOYS[q.out.n])
			folk.feel(5,14)
			q.out = null)
		claws.append(q)

func _claw_words(q: Dictionary,key: String) -> String:
	if q.step=="": return "投币 ¥3 · 三十秒"
	if q.step!="玩": return "爪子动着呢"
	return "下爪！" if key=="抓" else "往%s挪 · 还剩 %d 秒" % [key,ceili(30-q.time)]

func _claw_key(q: Dictionary,key: String,way: Vector2,button: Node3D) -> void:
	var home: float = (q.t*Vector3(0,0.772,0)).y
	button.position.y = home-0.012
	button.create_tween().tween_property(button,"position:y",home,0.15)
	Foley.play(button, Foley.CLICK, -9.0, .84 if key=="抓" else 1.04)
	if q.step=="":
		if not folk.pay(3): return
		q.step = "玩"
		q.time = 0.0
		return
	if q.step!="玩": return
	if key=="抓":
		q.step = "下"
		q.time = 0.0
	else: q.goal = (q.get("goal",q.at)+way*0.07).clamp(Vector2(-0.38,-0.38),Vector2(0.38,0.38))

func _claw(q: Dictionary,dt: float) -> void:
	q.time += dt
	var well := Vector2(-0.29,0.30)
	match q.step:
		"玩":
			q.at = q.at.move_toward(q.get("goal",q.at),dt*0.30)
			if q.time>30: q.step = "下"
			if q.step=="下": q.time = 0.0
		"下":
			q.down = minf(1,q.down+dt*1.1)
			if q.down>=1:
				q.step = "收"
				q.time = 0.0
				var best := 0.105
				q.grab = null
				for o in q.toys:
					if o.at.distance_to(q.at)<best:
						best = o.at.distance_to(q.at)
						q.grab = o
				q.slip = INF if randf()<0.62+(0.105-best)*3 else randf_range(0.35,0.9)   # 抓得越正越牢
				_ring(260,0.12,q.t*Vector3(q.at.x,1,q.at.y),0.25)
		"收": if q.time>0.4: q.step = "上"
		"上":
			q.down = maxf(0,q.down-dt*0.9)
			if q.grab and 1-q.down>q.slip: _slip(q)
			if q.down<=0: q.step = "回"
		"回":
			q.at = q.at.move_toward(well,dt*0.32)
			if q.at==well:
				q.step = ""
				q.erase("goal")
				if q.grab:
					var o: Dictionary = q.grab
					q.toys.erase(o)
					q.grab = null
					if q.out: q.out.node.queue_free()
					q.out = o
					var fall: Tween = o.node.create_tween()
					fall.tween_property(o.node,"position",q.t*Vector3(-0.29,0.55,0.32),0.35).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
					fall.tween_property(o.node,"position",q.t*Vector3(-0.30,0.24,0.60),0.25)
					_ring(1318,0.5,o.node.position,0.35)
					say("掉进出货口了！")
				else: say("差一点。瞄准了再下爪")
	var y := lerpf(1.95,1.06,q.down)
	q.rig.position = q.t*Vector3(q.at.x,y,q.at.y)
	var shut := 0.72 if q.step in ["收","上","回"] else 1.15
	q.claw.scale = Vector3(shut,1,shut)
	q.wire.scale = Vector3(1,maxf(0.01,2.08-y),1)
	if q.grab: q.grab.node.position = q.rig.position-Vector3.UP*0.30

func _slip(q: Dictionary) -> void:
	var o: Dictionary = q.grab
	q.grab = null
	o.at = q.at
	o.node.create_tween().tween_property(o.node,"position",q.t*Vector3(q.at.x,0.865,q.at.y),0.3).set_ease(Tween.EASE_IN)
	say("爪子一松，又掉回去了")

# ───────── 台球自由练习 ─────────
func _billiards() -> void:
	if not mall.marks.has("台球"):return
	billiards=preload("res://脚本/台球桌.gd").new()
	root.add_child(billiards)
	billiards.position=mall.marks["台球"]
	billiards.setup(player,folk._ring)

# ───────── 投篮 ─────────
func _hoops() -> void:
	for t: Transform3D in mall.marks["投篮"]:
		var q := {t=t,time=-1.0,score=0,run=0}
		q.board = mall.signboard("¥3 一局",t*Transform3D(Basis.IDENTITY,Vector3(0,3.28,-0.30)),0.006,Color("ffb84a"),root)
		var words := func() -> String: return "投币开球 ¥3 · 四十秒" if q.time<0 else "投！　准星对着篮筐 · %d 分" % q.score
		var act := func():
			if q.time<0:
				if folk.pay(3):
					q.time = 40.0
					q.score = 0
					q.run = 0
				return
			_throw(q)
		_spot(root,t*Vector3(0,1.6,0.2),Vector3(2.6,2.4,1.3),words,act)
		_spot(root,t*Vector3(0,0.6,2.6),Vector3(1.9,0.5,0.5),words,act)
		q.shot = _spot(root,t.origin,Vector3(0.3,0.3,0.3),words,act)   # 球在手里，隔着几米也投得出去
		q.shot.collision_layer = 0
		hoops.append(q)

## 抛物线刚好经过准星指着的地方：对准篮筐正中就进，偏了就砸筐
func _throw(q: Dictionary) -> void:
	if Time.get_ticks_msec()-q.get("last",0)<420: return
	q.last = Time.get_ticks_msec()
	var from: Vector3 = root.to_local(player.eye())+Vector3(0,-0.12,0)
	var d: Vector3 = root.global_basis.inverse()*(-player.cam.global_basis.z)
	var ring: Vector3 = q.t*Vector3(0,2.55,0)
	var flat := Vector3(d.x,0,d.z).normalized()
	var reach := maxf(1.0,(ring-from).dot(flat))
	var aim := from+flat*reach+Vector3.UP*(reach*d.y/maxf(0.2,Vector2(d.x,d.z).length())+0.12)
	aim += Vector3(randf_range(-0.05,0.05),randf_range(-0.03,0.03),randf_range(-0.05,0.05))
	var up := aim.y-from.y
	var a := maxf(1.02,atan2(up,reach)+0.42)
	var speed := sqrt(9.8*reach*reach/(2*pow(cos(a),2)*maxf(0.1,reach*tan(a)-up)))
	var ball := _mesh("篮球",func(s: Shaper):
		s.ell(Vector3.ZERO,Vector3.ONE*0.12,18,12,Shaper.PLAIN,Color("d9702c"))
		for k in 2: s.path(range(17).map(func(i): return Basis(Vector3.UP,k*PI/2)*Vector3(cos(i*TAU/16)*0.121,sin(i*TAU/16)*0.121,0)),0.004,4,Shaper.PLAIN,Color("33201a")))
	root.add_child(ball)
	ball.position = from+flat*0.3
	balls.append({node=ball,v=flat*speed*cos(a)+Vector3.UP*speed*sin(a),game=q,t=0.0,done=false})

func _fly(o: Dictionary,dt: float) -> void:
	o.t += dt
	var n: Node3D = o.node
	var was := n.position
	o.v.y -= 9.8*dt
	n.position += o.v*dt
	n.rotate_x(-dt*7)
	var q: Dictionary = o.game
	var a: Vector3 = q.t.affine_inverse()*was
	var c: Vector3 = q.t.affine_inverse()*n.position
	if c.z<-0.19 and a.z>=-0.19 and c.y>2.2 and c.y<3.65 and absf(c.x)<0.9:   # 打板
		o.v.z = absf(o.v.z)*0.45
		n.position.z = (q.t*Vector3(0,0,-0.18)).z
		Foley.play(root, Foley.BALL, -8.0, 1.16, n.position)
	if not o.done and a.y>=2.55 and c.y<2.55:
		var r := Vector2(c.x,c.z).length()
		if r<0.17:
			o.done = true
			o.v = Vector3(o.v.x*0.15,o.v.y*0.55,o.v.z*0.15)
			Foley.play(root, Foley.NET, -6.0, 1.0, n.position)
			if q.time>=0:
				q.run += 1
				q.score += 3 if q.run>=3 else 2
		elif r<0.36:   # 砸筐
			var away := Vector3(c.x,0,c.z).normalized()
			o.v = q.t.basis*(away*1.3)+Vector3.UP*absf(o.v.y)*0.45
			Foley.play(root, Foley.HIT, -8.0, 1.4, n.position)
			o.done = true
			q.run = 0
	var ground: float = 0.95+q.t.origin.y if c.z<2.9 and absf(c.x)<1 else q.t.origin.y+0.12
	if n.position.y<ground:
		n.position.y = ground
		o.v = Vector3(o.v.x*0.6,absf(o.v.y)*0.55,o.v.z*0.6)
		if absf(o.v.y)>1: Foley.play(root, Foley.BALL, minf(-7.0, -17.0 + absf(o.v.y)*2), 1.0, n.position)
		if not o.done: q.run = 0
		o.done = true
	if o.t>2.6:
		n.queue_free()
		balls.erase(o)

func _hoop(q: Dictionary,p: Vector3,dt: float) -> void:
	var o: Vector3 = q.t.affine_inverse()*p
	var facing: bool = (root.global_basis*q.t.basis.z).dot(player.cam.global_basis.z)>0.5
	var ready: bool = q.time>=0 and facing and absf(o.x)<1.6 and o.z>0.6 and o.z<6
	q.shot.collision_layer = 2 if ready else 0
	if ready: q.shot.global_position = player.ahead()
	if q.time<0: return
	q.time -= dt
	var away: bool = p.distance_to(q.t*Vector3(0,0,3.4))>7
	if q.time<=0 or away:
		q.time = -1.0
		_prize(q.score/2,"投篮 %d 分" % q.score)
		q.board.text = "上局 %d 分　¥3" % q.score
	else: q.board.text = "%d 分　　%d 秒" % [q.score,ceili(q.time)]

func _prize(n: int,words: String) -> void:
	tickets += n
	if n: folk.feel(5,minf(10,n))
	say("%s，吐出 %d 张奖票　手里一共 %d 张" % [words,n,tickets] if n else words+"，再来一局？")

# ───────── 打地鼠、换奖品 ─────────
func _moles() -> void:
	var t: Transform3D = mall.marks["地鼠"]
	moles = {t=t,time=-1.0,score=0,next=0.0,list=[]}
	for i in 9:
		var o := _mesh("地鼠",func(s: Shaper):
			s.tube(Vector3(0,-0.2,0),Vector3(0,0.10,0),0.105,0.105,16,Shaper.PLAIN,Color("8a5f42"))
			s.ell(Vector3(0,0.10,0),Vector3(0.105,0.085,0.105),16,9,Shaper.PLAIN,Color("8a5f42"))
			s.ell(Vector3(0,0.09,0.085),Vector3(0.05,0.036,0.035),12,7,Shaper.PLAIN,Color("e8c9a0"))
			s.ell(Vector3(0,0.108,0.118),Vector3(0.016,0.012,0.012),8,5,Shaper.PLAIN,Color("33201a"))
			for k: float in [-1,1]:
				s.ell(Vector3(k*0.04,0.142,0.082),Vector3(0.013,0.016,0.010),8,5,Shaper.PLAIN,Color("1a1614"))
				s.ell(Vector3(k*0.075,0.165,0),Vector3(0.025,0.025,0.013),8,5,Shaper.PLAIN,Color("7a5238"))
				s.box(k*0.011-0.009,0.045,0.108,k*0.011+0.009,0.072,0.116,Shaper.PLAIN,Color.WHITE))
		root.add_child(o)
		var at := Vector3((i%3-1)*0.52,0.79,(i/3-1)*0.37)
		moles.list.append({node=o,at=at,up=0.0,want=0.0,left=0.0})
		o.position = t*(at-Vector3.UP*0.26)
		o.hide()
	moles.board = mall.signboard("打地鼠　¥3",t*Transform3D(Basis.IDENTITY,Vector3(0,1.55,-0.56)),0.005,Color("5a2f10"),root)
	_spot(root,t*Vector3(0,0.70,0),Vector3(1.75,0.5,1.25),func() -> String:
		return "投币开始 ¥3 · 三十秒" if moles.time<0 else "敲！　%d 只" % moles.score,_whack)
	var at: Vector3 = mall.marks["奖品"]
	_hire("电玩城",3,at+Vector3(0,0,-0.75),PI,_swap_words,_swap)
	_spot(root,at,Vector3(3.2,1.4,1.0),_swap_words,_swap)

func _whack() -> void:
	if moles.time<0:
		if folk.pay(3):
			moles.time = 30.0
			moles.score = 0
			moles.next = 0.4
		return
	var eye: Vector3 = root.to_local(player.eye())
	var d: Vector3 = (root.global_basis.inverse()*(-player.cam.global_basis.z)).normalized()
	var hit: Dictionary = {}
	var best := 0.17
	for m in moles.list:   # 准星离哪个洞最近
		var v: Vector3 = moles.t*(m.at+Vector3.UP*0.07)-eye
		var off := (v-d*v.dot(d)).length()
		if off<best:
			best = off
			hit = m
	var at: Vector3 = moles.t*(hit.at if hit else Vector3(0,0.79,0))
	var hammer := _mesh("锤子",func(s: Shaper):
		s.tube(Vector3(0,0,0.42),Vector3(0,0,0),0.014,0.014,8,Shaper.PLAIN,Color("e8c23a"),true)
		s.tube(Vector3(0,-0.10,0),Vector3(0,0.10,0),0.065,0.065,16,Shaper.PLAIN,Color("e8403c"),true))
	root.add_child(hammer)
	hammer.position = at+Vector3.UP*0.42
	hammer.rotation.x = 0.8
	var move := hammer.create_tween()
	move.tween_property(hammer,"rotation:x",0.0,0.07)
	move.parallel().tween_property(hammer,"position:y",at.y+0.24,0.07)
	move.tween_interval(0.08)
	move.tween_callback(hammer.queue_free)
	if hit and hit.up>0.35:
		hit.want = 0.0
		hit.up *= 0.4
		moles.score += 1
		Foley.play(root, Foley.HIT, -8.0, 1.1, at)
		_ring(520+moles.score*22,0.14,at,0.35)
	else: Foley.play(root, Foley.HIT, -10.0, .82, at)

func _mole(p: Vector3,dt: float) -> void:
	if moles.time>=0:
		moles.time -= dt
		moles.next -= dt
		var quick: float = 1-moles.time/30.0
		if moles.next<=0:
			moles.next = lerpf(0.85,0.42,quick)
			var m: Dictionary = moles.list[randi()%9]
			if m.want==0:
				m.want = 1.0
				m.left = lerpf(1.35,0.70,quick)
		moles.board.text = "%d 只　　%d 秒" % [moles.score,ceili(moles.time)]
		if moles.time<=0 or p.distance_to(moles.t.origin)>6:
			moles.time = -1.0
			_prize(moles.score/2,"敲中 %d 只" % moles.score)
			moles.board.text = "上局 %d 只　¥3" % moles.score
			for m in moles.list: m.want = 0.0
	for m in moles.list:
		m.left -= dt
		if m.left<=0: m.want = 0.0
		if m.up==m.want: continue
		m.up = move_toward(m.up,m.want,dt*7)
		m.node.visible = m.up>0.02
		m.node.position = moles.t*(m.at+Vector3.UP*lerpf(-0.26,0.0,m.up))

func _swap_words() -> String: return "换玩偶 · 十二张奖票，手里 %d 张" % tickets

func _swap() -> void:
	if tickets<12: return say("%s：满十二张换一只玩偶。投篮、打地鼠都出票。" % staff["电玩城"].name)
	tickets -= 12
	var n := randi()%6
	_give("玩偶",_toy(n),20.0)
	folk.feel(5,10)
	say("%s：这只%s归你了。" % [staff["电玩城"].name,TOYS[n]])

# ───────── 蹦床上头的星星 ─────────
func _stars() -> void:
	var r: Rect2 = mall.marks["蹦床"]
	for i in 8:
		var o := _mesh("星星",func(s: Shaper):
			for k in 5:
				var a := k*TAU/5+PI/2
				var u := Vector3(cos(a),sin(a),0)
				var v := Vector3(-u.y,u.x,0)
				for z: float in [1,-1]:
					for w: float in [1,-1]:
						s.v(Vector3(0,0,z*0.05),Vector3(0,0,z),Color("ffd24a"),Shaper.GLOW)
						s.v(u*0.17,Vector3(0,0,z),Color("ffd24a"),Shaper.GLOW)
						s.v(u*0.05+v*w*0.05,Vector3(0,0,z),Color("ffd24a"),Shaper.GLOW))
		root.add_child(o)
		var at := Vector3(r.position.x+0.9+(i%4)*(r.size.x-1.8)/3,H*2+[2.75,3.15,3.45,2.95,3.3,2.8,3.05,3.5][i],r.position.y+1.6+(i/4)*3.3)
		o.position = at
		stars.append({node=o,at=at,back=0.0})

func _catch(p: Vector3,dt: float) -> void:
	if stars.is_empty(): return
	var near := absf(p.y-H*2)<H
	var head := root.to_local(player.eye())
	var got := 0
	for q in stars:
		if q.back>0:
			got += 1
			q.back -= dt
			if q.back<=0: q.node.show()
			continue
		if not near: continue
		q.node.rotation.y += dt*1.6
		if head.distance_to(q.at)<0.62:
			q.back = 25.0
			q.node.hide()
			got += 1
			_ring(880*pow(1.0595,got*2),0.35,q.at,0.35)
			folk.feel(5,2)
			say("够着第 %d 颗星星" % got if got<8 else "八颗星星全够着了！")
			if got==8: folk.feel(5,8)

# ───────── 看电影 ─────────
func _cinema() -> void:
	var at: Vector3 = mall.marks["影城柜台"]
	var hello := func(): say("%s：%s" % [staff["影城"].name,"票在你手里了，左边门进去，坐哪儿都行。" if film else "今天放《草原上的星河》，随到随看。"])
	_hire("影城",0,at+Vector3(-0.8,0,-0.85),PI,func(): return "问问今天放什么",hello)
	_spot(root,at+Vector3(-1.9,0.9,0.1),Vector3(2.4,0.6,0.8),func(): return "电影票在手里了" if film else "买张电影票 ¥25",func():
		if film:
			hello.call()
			return
		if folk.pay(25):
			film = true
			say("一张《草原上的星河》，1 号厅，座位随便挑"))
	_spot(root,at+Vector3(1.6,0.9,0.1),Vector3(3.2,1.0,0.8),func(): return "来一桶爆米花 ¥12",func():
		if held:
			say("手里还拿着东西呢")
			return
		if not folk.pay(12): return
		_give("爆米花",_mesh("爆米花",func(s: Shaper):
			mall.s = s
			mall._bucket(0,0,0)),1.0)
		held.bites = 10
		say("热的，坐下慢慢吃"))

func _watch_words() -> String:
	if held and held.kind=="爆米花": return "吃爆米花 · 还剩 %d 把" % held.bites
	return "看电影 · 随时能起身" if film else "还没买票 · 柜台在外头"

func _nibble() -> void:
	if not held or held.kind!="爆米花": return
	held.bites -= 1
	folk.feel(1,2)
	folk.feel(5,1)
	Foley.play(player, Foley.BAG, -15.0, 1.47)
	if held.bites<=0:
		say("桶底只剩几粒没爆开的")
		_drop()
