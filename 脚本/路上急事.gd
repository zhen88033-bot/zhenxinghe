extends RefCounted
## 归 122 管的事，由 街头急事.gd 带着跑，坐标也是村庄坐标。
##   剐蹭：两辆街车撞在一块，占了一条道。问问两位司机，从后备箱拿三角牌摆到车后头，打 122；交警来了说说看见的。
##   抛锚：一辆车坏在路当中。摆三角牌、搭把手推到路边，交警来了也会一起推。
##   灯坏：路口只闪黄灯。站到路口当中就能自己指挥，面朝哪条路按 E 就放行哪条；交警来了接手，另一位去修信号机。
##   追尾：玩家开车撞了街车。下车找对方司机私了，或者打 122 划责任；一走了之算逃逸。
## 出事的车就是车流里的街车，停住（held_up）让别的车绕着走，办完了接着开。
const Street := preload("res://脚本/街上.gd")
const Fire := preload("res://脚本/火场.gd")
const Spot := preload("res://脚本/人生互动.gd")
const Post := preload("res://脚本/交警岗.gd")
const Props := preload("res://脚本/街边造型.gd")
const KINDS := ["剐蹭","抛锚","灯坏","追尾"]
const BACK := 20.0         # 三角牌摆在车尾后头多远
const PUSH := 13.0         # 坏车往前推多远才靠到路边
const DEAL := 80           # 私了赔多少
const COVER := 60          # 走 122、上保险，自己掏多少
const RUN_FINE := 200      # 逃逸罚多少
const HARD := 5.0          # 撞得多重才算事故，米/秒
const REPAIR := 50.0       # 交警到了以后多久修好灯

var h                      # 街头急事.gd
var flow
var watch := false         # 测试里也管自己撞车
var _hand := MeshInstance3D.new()
var _cue := ""             # 站着指挥时准星下的提示，占着它就不会对上路过的车
static var _board: Mesh
static var _ring: Mesh

func setup(owner_help) -> void:
	h = owner_help
	flow = h.flow
	_shapes()
	_hand.mesh = _board
	_hand.name = "手里的三角牌"
	_hand.hide()
	h.add_child(_hand)
	flow.crashed.connect(_crash)

static func _shapes() -> void:
	if _board: return
	var s := Shaper.quick()
	var p := [Vector3(-0.27,0.07,0),Vector3(0.27,0.07,0),Vector3(0,0.54,0)]
	for i in 3:
		s.tube(p[i],p[(i+1)%3],0.034,0.034,4,Shaper.GLOSS,Color("d8261c"),true)
		s.tube(p[i].lerp(Vector3(0,0.22,0),0.24),p[(i+1)%3].lerp(Vector3(0,0.22,0),0.24),0.02,0.02,4,Shaper.PLAIN,Color("ff8a4a"),true)
	for side: float in [-1,1]: s.box(side*0.2-0.02,0,-0.16,side*0.2+0.02,0.05,0.16,Shaper.METAL,Color("30343a"))
	_board = s.mesh()
	s = Shaper.quick()
	for k in 28: s.tube(Vector3(cos(k*TAU/28),0.05,sin(k*TAU/28))*Vector3(0.42,1,0.42),Vector3(cos((k+1)*TAU/28),0.05,sin((k+1)*TAU/28))*Vector3(0.42,1,0.42),0.022,0.022,4,Shaper.PLAIN,Color("f1e36b"))
	_ring = s.mesh()

# ───────── 找地方 ─────────
func _on(e: int, along: float, side: float, y := NAN) -> Vector3:
	var p: Vector2 = flow._start(e)+flow._direction(e)*along+flow.right(e)*side
	var levels: Vector2 = flow.levels[e>>1]
	return Vector3(p.x,lerpf(levels[e%2],levels[1-e%2],clampf(along/flow._lengths[e>>1],0,1)) if is_nan(y) else y,p.y)

func _yaw(e: int) -> float:
	var d: Vector2 = flow._direction(e)
	return atan2(-d.x,-d.y)

## 路沿外头的人行道上
func _kerb(v, along: float, out := 1.0) -> Vector3:
	var e: int = v.lane.e
	return _on(e,along,flow.net.widths[e>>1]*0.5+out)

func _seen(p: Vector3) -> bool:
	var cam: Camera3D = h.get_viewport().get_camera_3d()
	return cam!=null and cam.is_position_in_frustum(h.to_global(p+Vector3.UP))

# 有两条以上车道的路段，占右边第二条，右边那条留给公交、骑车的和赶来的警车
func _find_lane(kind: String) -> Dictionary:
	var me: Vector2 = h.flat(h.here())
	var tile := Vector2i((me/Street.Network.TILE).floor())
	var best := {}
	var score := INF
	for x in range(-1,2):
		for z in range(-1,2):
			for i: int in flow.net.tiles.get(tile+Vector2i(x,z),[]):
				for e: int in [2*i,2*i+1]:
					if not flow.streets.active.has(e) or not flow._allowed(e,false): continue
					var lanes: Array = flow._lanes(e)
					if flow.cross.holes.has(e): continue   # 中间横着个路口，不在这儿出事
					if lanes[0]<2 or maxf(flow.levels[i].x,flow.levels[i].y)>0.15: continue
					var length: float = flow._lengths[i]
					var a: Vector2 = flow._start(e)
					var d: Vector2 = flow._direction(e)
					if Geometry2D.get_closest_point_to_segment(me,a,a+d*length).distance_to(me)>95: continue
					var span: Vector2 = flow.cross.limits.get(e,Vector2(0,INF))
					var s := maxf(span.x,0)+BACK+13
					var end := minf(span.y,length)-(24 if span.y<INF else 10)-(PUSH if kind=="抛锚" else 0.0)
					var bays: Array[Vector2] = flow.buses.stops.reserved(a,d,length)
					while s<=end:
						var p := _on(e,s,0)
						var gap: float = h.far(p,h.here())
						if gap>32 and gap<95 and not bays.any(func(q: Vector2) -> bool: return s>q.x-14 and s<q.y+PUSH+6):
							var rank := absf(gap-50)+(60.0 if _seen(p) and gap<70 else 0.0)+randf()*12
							if rank<score:
								score = rank
								best = {e=e,along=s,side=flow._lane_side(e,lanes[0]-2),lane=lanes[0]-2}
						s += 8
	return best

# 从车流里要一辆：先挑没露面的，再挑离得远、看不见的
func _seize(styles: Array, taken := []) -> Street.Actor:
	var pick: Street.Actor = null
	var best := INF
	for a: Street.Actor in flow.cars.slice(0,22):
		if a in taken or a.held_up or a.wreck or a.hail>0: continue
		var gap: float = h.far(a.position,h.here())
		if a.visible and (gap<90 or _seen(a.position)): continue
		var rank := (0.0 if a.style in styles else 5.0)+(10.0 if a.visible else 0.0)
		if rank<best:
			best = rank
			pick = a
	return pick

func _halt(a: Street.Actor, v, along: float, side: float, twist: float) -> void:
	flow._drop(a)
	a.stand()
	a.lane = v.lane.lane
	a.held_up = true
	a.stun = 1e9
	a.hail = 0.0
	a.shy = 0.0
	a.speed = 0.0
	a.waited = 0.0
	a.lead = null
	a.set_instance_shader_parameter("crew",0.0)
	a.set_instance_shader_parameter("signal",6.0)
	a.lamps = 6
	_put(a,v.lane.e,along,side,twist)
	a.show()

func _put(a: Street.Actor, e: int, along: float, side: float, twist: float) -> void:
	a.edge = e
	a.along = along
	a.offset = flow.right(e)*side
	a.position = _on(e,along,side)
	a.rotation = Vector3(0,_yaw(e)-twist,0)

func _let_go(a: Street.Actor) -> void:
	if not a.held_up: return
	a.held_up = false
	if a.wreck: flow._drop(a)
	a.stun = 0.0
	a.waited = 0.0
	a.nap = 0.0
	a.cooldown = 2.0
	a.plan = {}
	a.set_instance_shader_parameter("crew",1.0)

# ───────── 出事 ─────────
func start(kind: String) -> bool:
	if kind=="灯坏": return _lights_out()
	if kind=="追尾": return false
	var q := _find_lane(kind)
	if q.is_empty(): return false
	var v = h.Event.new()
	v.kind = kind
	v.lane = q
	var a := _seize(["轿车","越野","两厢"])
	if not a: return false
	var b: Street.Actor = _seize(["轿车","出租","两厢"],[a]) if kind=="剐蹭" else null
	if kind=="剐蹭" and not b: return false
	for pool in [flow.cars,flow.riders]:
		for o: Street.Actor in pool:
			if not o.visible: continue
			var near: Vector2 = h.flat(o.position)-flow._start(q.e)
			var gone: float = near.dot(flow._direction(q.e))-q.along
			if absf(near.dot(flow.right(q.e))-q.side)<2.4 and gone>-BACK-14 and gone<9: flow._drop(o)
	_halt(a,v,q.along,q.side,0.0)
	v.cars = [a]
	if b:
		_halt(b,v,q.along-a.half-b.half+0.10,q.side+0.32,0.13)
		v.cars.append(b)
	v.at = a.position
	v.yaw = _yaw(q.e)
	h.event = v
	_furnish(v)
	if b:
		_driver(v,"甲",q.along-1.2,0.95)
		_driver(v,"乙",q.along-3.4,1.05)
		_shards(v,q.along-a.half,q.side+0.2)
	else:
		_driver(v,"乙",q.along-0.5,1.0)
		var steam := Fire.puff(Color(0.92,0.94,0.96,0.55),30,1.7,0.3,0.9)
		steam.emission_sphere_radius = 0.22
		steam.position = Vector3(0,0.95,-a.half+0.55)
		a.add_child(steam)
		steam.emitting = true
		v.props.append(steam)
	return true

func _driver(v, who: String, along: float, out: float) -> void:
	var at := _kerb(v,along,out)
	var y: float = h._floor(at,1.6,3.0)
	if not is_nan(y): at.y = y
	var w = h._person(who,at,_driver_words.bind(who),_driver_use.bind(who))
	w.yaw = _yaw(v.lane.e)+PI/2
	v.folk[who] = w

# 三角牌在最后一辆的后备箱里；地上画个圈，是该摆的地方
func _furnish(v) -> void:
	var rear: Street.Actor = v.cars[-1]
	var trunk := Spot.make(rear,Vector3(0,0.25,rear.half+0.08),Vector3(1.6,1.25,0.5),"",_trunk_use)
	trunk.words = _trunk_words
	v.props.append(trunk)
	var span: Vector2 = flow.cross.limits.get(v.lane.e,Vector2(0,INF))
	var along := maxf(rear.along-rear.half-BACK,maxf(span.x,0)+1.5)
	var ring := MeshInstance3D.new()
	ring.mesh = _ring
	h.add_child(ring)
	ring.position = _on(v.lane.e,along,v.lane.side)
	ring.rotation.y = _yaw(v.lane.e)
	ring.hide()
	var drop := Spot.make(ring,Vector3.ZERO,Vector3(1.1,0.9,1.1),"把三角牌摆在这儿",_plant)
	drop.collision_layer = 0
	v.props.append(ring)
	v.lane.ring = ring
	v.lane.drop = drop

func _shards(v, along: float, side: float) -> void:
	var s := Shaper.quick()
	for i in 26:
		var p := Vector3(randf_range(-0.9,0.9),0.02,randf_range(-0.7,0.9))
		var r := randf_range(0.015,0.05)
		s.box(p.x-r,0.005,p.z-r*0.6,p.x+r,0.012+r*0.3,p.z+r*0.6,Shaper.GLOSS,[Color("c9ced0"),Color("d23a2a"),Color("e8f0f2")][i%3])
	var m := MeshInstance3D.new()
	m.mesh = s.mesh()
	m.visibility_range_end = 60
	h.add_child(m)
	m.position = _on(v.lane.e,along,side)
	m.rotation.y = v.yaw
	v.props.append(m)

func clear(v) -> void:
	if not v.kind in KINDS: return
	_lower(v)
	for n in v.props: if is_instance_valid(n): n.queue_free()
	v.props.clear()
	for a: Street.Actor in v.cars:
		if not a.held_up: continue
		_let_go(a)
		flow._drop(a)
	if v.j:
		v.j.fault = false
		v.j.hand = -1
	_step_down(v,"")
	_hand.hide()

# 三角牌收走
func _lower(v) -> void:
	v.board = "收了"
	if v.lane.has("block"):
		flow.guests.erase(v.lane.block)
		flow._cells.clear()       # 格子里还记着它，下一次重建之前别再用
		flow._near_cars.clear()
		v.lane.block.free()
		v.lane.erase("block")
	if v.lane.has("sign") and is_instance_valid(v.lane.sign): v.lane.sign.queue_free()
	v.lane.erase("sign")

# ───────── 三角牌、推车 ─────────
func _rear(v) -> Vector3:
	var a: Street.Actor = v.cars[-1]
	return a.position+a.basis.z*(a.half+0.55)

func _trunk_words() -> String:
	var v = h.event
	if not v or v.over or v.kind=="追尾": return ""
	if v.board=="箱里": return "从后备箱拿三角牌"
	if v.kind!="抛锚" or v.aside>=1 or v.board=="手里": return ""
	return "松开手" if v.pushing else "搭把手推车"

func _trunk_use() -> void:
	var v = h.event
	if _trunk_words()=="": return
	if v.board=="箱里":
		v.board = "手里"
		Foley.play(h.player,Foley.WRENCH,-13.0)
		h.say("拿到三角牌了。往来车那头走二十来米，摆在地上的黄圈里")
	else:
		v.pushing = not v.pushing
		if v.pushing: h.say("司机：我来把方向，你在后头使劲！（往前走着推，走开就松手）" if not v.heard.has("推过") else "接着推",3)
		v.heard["推过"] = true

func _plant() -> void:
	var v = h.event
	if not v or v.board!="手里": return
	v.board = "摆好"
	var ring: Node3D = v.lane.ring
	var m := MeshInstance3D.new()
	m.name = "三角牌"
	m.mesh = _board
	h.add_child(m)
	m.position = ring.position
	m.rotation.y = v.yaw
	v.lane.sign = m
	Foley.play(m,Foley.BLOCKS,-10.0,0.9)
	# 后头的车远远看见牌子就并道，不用冲到车尾才刹
	var block := Street.Actor.new()
	block.edge = -1
	block.held_up = true
	block.kind = "car"
	block.half = 0.3
	block.wide = 0.5
	block.position = ring.position
	block.rotation.y = v.yaw
	flow.guests.append(block)
	v.lane.block = block
	h.player.life.change(2,5)
	h.say("三角牌摆好了，后头的车远远就开始并道"+("" if v.called else "。接着打 122"))

func _push(v, dt: float) -> void:
	var m = h.teams.get("122")
	var mate: bool = m!=null and m.event==v and m.stage=="推车" and m.crew[1].has_meta("推着")
	var gap: float = h.far(h.here(),_rear(v))
	if v.pushing and gap>4.5:
		v.pushing = false
		h.say("你松了手，车停下了",2.5)
	if v.aside>=1 or not (v.pushing or mate): return
	# 司机先坐回去把着方向
	if v.folk.has("乙"):
		var a: Street.Actor = v.cars[0]
		var w = v.folk["乙"]
		if not h._walk(w,a.position+a.basis.x*(a.wide+0.45),2.4,dt,0.35) and v.clock<9:
			v.clock += dt
			return
		_aboard(v,"乙",a)
	var pace := (0.8 if v.pushing and gap<1.9 else 0.0)+(0.55 if mate else 0.0)
	if pace==0: return
	var a: Street.Actor = v.cars[0]
	v.aside = minf(1,v.aside+pace*dt/PUSH)
	var k: float = v.aside
	var kerb: float = flow.net.widths[v.lane.e>>1]*0.5-a.wide-0.25
	var before := a.along
	_put(a,v.lane.e,v.lane.along+PUSH*k,lerpf(v.lane.side,kerb,smoothstep(0,1,k)),atan(6*k*(1-k)*(kerb-v.lane.side)/PUSH))
	flow._roll(a,a.along-before)
	if k<1: return
	v.pushing = false
	v.at = a.position
	_lower(v)
	h.player.life.change(3,6)
	h.say("车靠到路边了，路让出来了")
	if not v.called:
		v.over = true
		var rescue := h.world.city.get_node_or_null("星华停车楼搭手") as Node3D
		if rescue and rescue.roadside(a): return
		h.say("车靠到路边了。司机：太谢谢了！拖车我自己叫，你忙你的",6)

func _aboard(v, who: String, a: Street.Actor) -> void:
	var w = v.folk[who]
	v.folk.erase(who)
	w.actor.queue_free()
	a.set_instance_shader_parameter("crew",1.0)

# ───────── 司机 ─────────
func _driver_words(who: String) -> String:
	var v = h.event
	if not v or v.over: return ""
	if v.kind=="追尾": return "跟对方司机说话" if not v.asked else "赔 ¥%d 私了"%DEAL if h.player.life.data.enabled else "赔个不是"
	return "问问%s"%("司机" if v.kind=="抛锚" else "前车司机" if who=="甲" else "后车司机")

func _driver_use(who: String) -> void:
	var v = h.event
	if not v or v.over: return
	match v.kind:
		"剐蹭":
			v.heard[who] = true
			var words: String = {"甲":"前车司机：我正常减速，他从后头咣一下就顶上来了","乙":"后车司机：他刹得太急，我跟得是近了点……"}[who]
			if v.board=="箱里": words += "　（后车后备箱里有三角牌，先摆上）"
			elif not v.called and v.heard.size()>1: words += "　（两边都不肯让，打 122 吧）"
			h.say(words,6)
		"抛锚":
			h.say("司机：水温一下顶到头，再也打不着了。后备箱里有三角牌，帮我摆后头行吗？" if v.board=="箱里" else "司机：停这儿太险了，要不咱俩把它推到路边？你到车尾去" if v.aside<1 else "司机：多亏你了",6)
		"追尾":
			if not v.asked:
				v.asked = true
				h.say("对方司机：你怎么看路的！要么赔 ¥%d 私了，要么打 122，让交警来断"%DEAL if h.player.life.data.enabled else "对方司机：你怎么看路的！赔个不是，要么就打 122",6)
				return
			var d: Dictionary = h.player.life.data
			if d.enabled:
				if d.cash<DEAL:
					h.say("你身上钱不够。对方司机：那就打 122，走保险")
					return
				d.cash -= DEAL
			v.paid = true
			h.say("对方司机：行，下回开车看着点")
			_settle(v)

# 各回各车，接着开
func _settle(v) -> void:
	v.over = true
	v.heard["走"] = true
	_lower(v)

func _leave(v, dt: float) -> void:
	v.clock += dt
	for who: String in v.folk.keys():
		var a: Street.Actor = v.cars[0] if who=="甲" else v.cars[-1]
		if h._walk(v.folk[who],a.position+a.basis.x*(a.wide+0.4),2.2,dt,0.4) or v.clock>12: _aboard(v,who,a)
	# 前车先走，后车等它让开
	if not v.folk.is_empty(): return
	for a in v.cars: _let_go(a)
	v.heard.erase("走")

# ───────── 自己撞的 ─────────
func _crash(a: Street.Actor, force: float) -> void:
	if not h.auto and not watch or force<HARD: return
	if h.event or not h.teams.is_empty() or a.held_up or not a.turn.is_empty() or a.edge<0 or not a in flow.cars: return
	var car: DriveVehicle = h.player.riding
	if not car or car.wheels.size()<4 or not h.world.in_city or not h._sewn(): return
	if h.world.city.station.cases.duty or h.world.city.firehouse.duty: return
	var v = h.Event.new()
	v.kind = "追尾"
	Foley.play(a,Foley.CRUMPLE,-5.0)
	v.lane = {e=a.edge,along=a.along,side=a.offset.dot(flow.right(a.edge)),lane=a.lane}
	if a.wreck:
		var delta: Vector2 = Vector2(a.position.x,a.position.z)-flow._start(a.edge)
		v.lane.along = clampf(delta.dot(flow._direction(a.edge)),0,flow._lengths[a.edge>>1])
	v.cars = [a]
	v.at = a.position
	v.yaw = a.rotation.y
	v.seen = true
	v.board = "收了"
	a.held_up = true
	a.stun = 1e9
	a.speed = 0.0
	a.plan = {}
	a.set_instance_shader_parameter("crew",0.0)
	h.event = v
	if a.wreck:
		_driver(v,"乙",v.lane.along,1.0)
	else:
		var w = h._person("乙",a.position+a.basis.x*(a.wide+0.55),_driver_words.bind("乙"),_driver_use.bind("乙"))
		w.yaw = a.rotation.y-PI/2
		v.folk["乙"] = w
	h.say("撞得不轻，对方司机下车往路边去了。停稳下车跟他说，或者打 122",7)

func _pay(v, most: int) -> int:
	var d: Dictionary = h.player.life.data
	var sum := mini(most,d.cash) if d.enabled else 0
	d.cash -= sum
	v.paid = true
	return sum

# ───────── 红绿灯坏了 ─────────
func _lights_out() -> bool:
	var pick = null
	var best := INF
	for j in flow.streets.crossings:
		var gap: float = h.flat(h.here()).distance_to(j.center)
		if j.arms.size()<4 or gap<18 or gap>150 or flow.cross.stand(j)==Vector2.INF: continue
		if gap+(80.0 if h.post.j==j else 0.0)<best:
			best = gap+(80.0 if h.post.j==j else 0.0)
			pick = j
	if not pick: return false
	if h.post.j==pick: h.post.reset()
	var v = h.Event.new()
	v.kind = "灯坏"
	v.j = pick
	pick.fault = true
	pick.hand = -1
	pick.hand_was = -1
	v.board = "收了"
	# 信号机箱立在离人最近的那个转角
	var spot := Vector2.INF
	for q in pick.corners:
		var p: Vector2 = q.inner[6].lerp(q.outer[6],0.8)
		if spot==Vector2.INF or p.distance_to(h.flat(h.here()))<spot.distance_to(h.flat(h.here())): spot = p
	var look: Vector2 = spot.direction_to(pick.center)
	var box := Node3D.new()
	h.add_child(box)
	box.position = Vector3(spot.x,pick.y+0.06,spot.y)
	box.rotation.y = atan2(-look.x,-look.y)
	var shell := MeshInstance3D.new()
	shell.mesh = flow.streets.models.model("配电箱")
	box.add_child(shell)
	Props.block(box,"配电箱",Transform3D.IDENTITY)
	v.props.append(box)
	v.at = box.position
	v.yaw = box.rotation.y
	v.lane = {box=box,look=look}
	var post: Vector2 = flow.cross.stand(pick)
	var ring := MeshInstance3D.new()
	ring.mesh = _ring
	h.add_child(ring)
	ring.position = Vector3(post.x,pick.y+0.02,post.y)
	ring.scale = Vector3(1.6,1,1.6)
	var on := Spot.make(ring,Vector3.ZERO,Vector3(0.9,1.0,0.9),"",_step_up)
	on.words = func() -> String: return "" if v.pushing or _taken(v) else "站上来指挥交通"
	v.props.append(ring)
	v.lane.ring = ring
	v.lane.drop = on
	h.event = v
	return true

# 交警已经接手了
func _taken(v) -> bool: return h.teams.has("122") and h.teams["122"].event==v and h.teams["122"].stage in ["指挥","上车"]

func _step_up() -> void:
	var v = h.event
	if not v or v.over or _taken(v): return
	v.pushing = true
	h.say("你站到了路口当中。面朝哪条路按 E，就放行哪条路，另一条先拦住",6)

func _step_down(v, words: String) -> void:
	if v.pushing and v.kind=="灯坏" and words: h.say(words)
	v.pushing = false
	if _cue and h.player.full==_cue: h.player.full = ""
	_cue = ""

func _facing(j) -> int:
	var look := Vector2(-sin(h.player._yaw),-cos(h.player._yaw))
	var best := 0.0
	var r := 0
	for a in j.arms:
		var k := absf(a.axis.dot(look))
		if k>best:
			best = k
			r = a.group
	return r

func _wave_on() -> void:
	var v = h.event
	if _facing(v.j)==v.j.hand: return
	flow.cross.conduct(v.j,_facing(v.j))
	h.post.whistle(h.here()+Vector3.UP*1.5)

## 站着指挥时 E 只管放行
func key(code: int) -> bool:
	if code!=KEY_E or not h.event or h.event.kind!="灯坏" or not h.event.pushing: return false
	_wave_on()
	return true

# ───────── 每一步 ─────────
func tick(v, dt: float) -> void:
	var me: Vector3 = h.here()
	if v.kind=="灯坏":
		v.lane.ring.visible = not v.over and not v.pushing and not _taken(v)
		v.lane.drop.collision_layer = 2 if v.lane.ring.visible else 0
		if not v.pushing: return
		_cue = "正在放行这条路" if _facing(v.j)==v.j.hand else "放行眼前这条路"
		h.player.full = _cue
		for a in v.j.inside: v.passed[a] = true
		if h.far(me,v.lane.ring.position)>2.6 or h.player.riding or h.player.flying:
			v.j.hand = -1
			_step_down(v,"你从路口当中走开了，刚才放过去 %d 辆车"%v.passed.size())
		return
	if v.heard.has("走"): _leave(v,dt)
	elif v.kind=="抛锚": _push(v,dt)
	if v.lane.has("drop"): v.lane.drop.collision_layer = 2 if v.board=="手里" else 0
	if v.lane.has("ring"): v.lane.ring.visible = v.board=="手里"
	if v.board=="手里" and (h.far(me,v.at)>70 or h.player.riding):
		v.board = "箱里"
		h.say("三角牌放回后备箱了",2.5)
	for who: String in v.folk:
		var w = v.folk[who]
		if not v.heard.has("走") and not v.pushing:
			if v.kind=="追尾" and h.far(w.at,_kerb(v,v.lane.along,1.0))>0.3 and v.age<14: h._walk(w,_kerb(v,v.lane.along,1.0),1.9,dt,0.3)
			elif h.far(w.at,me)<5: h._face(w,me,dt)
			else: h._face(w,v.folk["乙" if who=="甲" else "甲"].at if v.kind=="剐蹭" and v.folk.size()>1 else v.cars[0].position,dt)
		h._show(w)
		if v.kind=="剐蹭" and w.speed==0 and not v.over:   # 两个人比划着争
			var beat := maxf(0,sin(v.age*2.3+(0.0 if who=="甲" else PI)))
			w.actor.reach(1,Vector3(0.26-0.08*beat,1.05+0.2*beat+0.05*sin(v.age*8),-0.3-0.22*beat))
		w.spot.collision_layer = 2 if _driver_words(who)!="" and not v.pushing else 0
	if v.kind=="追尾" and not v.over and h.far(v.at,me)>110 and not v.paid:
		var sum := _pay(v,RUN_FINE)
		h.say("你撞了人家的车就走，对方记下车牌打了 122。肇事逃逸"+("，罚款 ¥%d"%sum if sum else "是违法的"),7)
		_settle(v)

## 站在车道上的人在车流里都有个替身，街车看见了会停
func stand_in() -> void:
	var at: Array[Vector3] = []
	var m = h.teams.get("122")
	if m: for w in m.crew: if w.actor.visible: at.append(w.at)
	if h.event and h.event.kind in KINDS: for w in h.event.folk.values(): at.append(w.at)
	if h.post.w: at.append(h.post.w.at)
	while flow.marshals.size()<at.size(): flow.marshals.append(Street.Actor.new())
	while flow.marshals.size()>at.size():
		flow.marshals.pop_back().free()
		flow._crowds.clear()
		flow._near_walkers.clear()
	for i in at.size(): flow.marshals[i].position = at[i]

## 手里拿着的三角牌、第三人称的手势
func hold() -> void:
	var v = h.event
	var p: Player = h.player
	_hand.visible = v!=null and v.board=="手里" and not p.riding and not p.held
	if _hand.visible:
		if p.third_person and p._avatar.visible:
			p._avatar.reach(1,Vector3(0.27,0.92,-0.22))
			_hand.global_transform = p._avatar.global_transform*Transform3D(Basis.from_euler(Vector3(0,0.3,0)),Vector3(0.27,0.42,-0.3))
		else: _hand.global_transform = p.cam.global_transform*Transform3D(Basis.from_euler(Vector3(-0.2,0.35,0.05)).scaled(Vector3.ONE*0.8),Vector3(0.36,-0.58,-0.72))
	if v and v.kind=="灯坏" and v.pushing and p.third_person and p._avatar.visible and v.j.hand>=0:
		var on: bool = _facing(v.j)==v.j.hand
		for i in 2: p._avatar.reach(i,Vector3((i*2-1)*0.3,1.3,-0.6) if on else Vector3((i*2-1)*0.85,1.3,0))

# ───────── 交警来了 ─────────
## 警车最好停在哪：同一条路上，出事的车后头
func beside(v) -> Array:
	if not v or not v.kind in KINDS or v.kind=="灯坏": return []
	var s: float = v.cars[-1].along-15
	return [[v.lane.e,s]] if s>7 and flow.cross.usable(v.lane.e,s,false) else []

func reach(m, v, lead, mate, dt: float) -> void:
	var a := false
	var b := false
	if v.kind=="灯坏":
		var post: Vector2 = flow.cross.stand(v.j)
		a = h._walk(lead,Vector3(post.x,v.j.y,post.y),2.6,dt,0.2)
		b = h._walk(mate,_box_side(v),2.2,dt,0.25)
		if not a and m.t<40: return
		if not b and m.t<40 and not a: return
		if v.pushing:
			h.player.life.change(5,10)
			_step_down(v,"交警：辛苦了，指挥得不错，放过去 %d 辆了，接下来交给我"%v.passed.size())
		else: h.say("交警：我来指挥，同事去修信号机，几十秒就好")
		if v.j.hand<0: flow.cross.conduct(v.j,0)
		h._go(m,"指挥")
		return
	var by: Vector3 = _kerb(v,v.cars[0].along+1.0,1.0)
	a = h._walk(lead,by,2.8,dt,0.4)
	var rear: Vector3 = _rear(v)+v.cars[-1].basis.z*1.6
	b = h._walk(mate,rear,2.6,dt,0.4)
	if (not a or not b) and m.t<25: return
	match v.kind:
		"剐蹭": h.say("交警：人都没事吧？车先别动，我看看。旁边那位，你看见怎么撞的了？",6)
		"追尾": h.say("交警：谁开的后车？过来说说",5)
		"抛锚": h.say("交警：停在这儿太危险，先推到路边。有劲的搭把手！" if v.aside<1 else "交警：已经推开了？好，剩下的交给我们",6)
	h._go(m,"勘查")

func _box_side(v) -> Vector3: return v.at+Vector3(v.lane.look.x,0,v.lane.look.y)*0.95

func work(m, v, lead, mate, dt: float) -> void:
	if not v or v.over:
		h._go(m,"上车")
		return
	var me: Vector3 = h.here()
	match m.stage:
		"指挥":
			h._face(mate,v.at,dt)
			lead.speed = 0
			if flow.cross.elapsed-v.j.hand_at>v.j.hand_for: flow.cross.conduct(v.j,1-v.j.hand)
			if m.t>REPAIR and h.far(mate.at,_box_side(v))<4 or m.t>REPAIR*2:
				v.j.fault = false
				v.j.hand = -1
				_done(m,v,"交警：信号灯修好了，按灯走吧")
			elif h.far(mate.at,_box_side(v))>0.4: h._walk(mate,_box_side(v),2.2,dt,0.3)
		"推车":
			var a: Street.Actor = v.cars[0]
			h._face(lead,a.position,dt)
			var to := _rear(v)+a.basis.x*0.5
			if v.aside>=1: _done(m,v,"交警：好，路通了。拖车一会儿就到，谢谢你搭把手" if v.heard.has("推过") else "交警：好，路通了，拖车一会儿就到")
			elif mate.has_meta("推着") or h._walk(mate,to,2.2,dt,0.3) or m.t>9:
				mate.set_meta("推着",true)
				mate.at = Vector3(to.x,mate.at.y,to.z)
				mate.yaw = a.rotation.y
				mate.speed = 0.9 if not v.folk.has("乙") else 0.0
				mate.phase += dt*mate.speed*2.9
				h._step(mate,dt)
		"勘查":
			if v.kind=="抛锚":
				if v.aside>=1: _done(m,v,"交警：拖车一会儿就到。多亏你先把车推开了")
				elif m.t>2: h._go(m,"推车")
				return
			h._face(mate,mate.at+v.cars[-1].basis.z*5,dt)
			h._face(lead,me if h.far(me,lead.at)<7 else v.cars[0].position,dt)
			if m.told and m.t<21: m.t = 21
			if m.t>25: _verdict(m,v)

func _verdict(m, v) -> void:
	_settle(v)
	if v.kind=="剐蹭":
		_done(m,v,"交警：后车没保持车距，全责，走保险。车都能动，别堵着，先开走")
		return
	var sum := _pay(v,COVER) if not v.paid else 0
	_done(m,v,"交警：追尾，后车全责。保险赔大头"+("，你自己出 ¥%d"%sum if sum else "")+"。下回保持车距")

func _done(m, v, words: String) -> void:
	v.over = true
	if v.board!="收了": _lower(v)
	if h.far(h.here(),m.at)<60 and v.kind!="追尾": h.player.life.change(4,6)
	m.crew[1].remove_meta("推着")
	h.say(words,6)
	h._go(m,"上车")

func lead_words(m) -> String:
	if m.told or m.stage!="勘查" or not m.event or m.event!=h.event: return ""
	return {"剐蹭":"跟交警说说你看见的","追尾":"跟交警说清楚"}.get(m.event.kind,"")

func tell(m) -> void:
	if lead_words(m)=="": return
	m.told = true
	if m.event.kind=="追尾": h.say("你：是我没刹住。　交警：认得清楚就好，我开责任书")
	elif m.event.heard.has("甲") and m.event.heard.has("乙"): h.say("你把两边司机说的都讲了。　交警：跟刹车印对得上，谢谢你作证",5)
	else: h.say("你：后头那辆跟得太近，没刹住。　交警：跟刹车印对得上，谢谢",5)

## 打 122 说的是自己的车趴窝了：交警带了油，够开到加油站
func rescue(m) -> bool:
	for c: DriveVehicle in h.get_tree().get_nodes_in_group("自驾车"):
		if c.fuel>0 and c.condition>0 or c.global_position.distance_to(h.player.global_position)>30: continue
		c.fuel = maxf(c.fuel,15)
		c.condition = maxf(c.condition,15)
		c._push_life(c._life_state())
		h.say("交警：车我们给弄着了，油加了一点。直接开去加油修车，别再跑远",6)
		h._go(m,"上车")
		return true
	return false

## 摆好姿势以后再动手
func gesture(m, w, is_lead: bool) -> void:
	var v = m.event
	if not v or v!=h.event or v.over: return
	if m.stage=="指挥":
		if is_lead: h.post.direct(w,v.j,h.get_physics_process_delta_time())
		elif w.speed==0: h._kneel(w)
	elif is_lead or w.speed>0 and not w.has_meta("推着"): return
	elif m.stage=="推车":
		if w.has_meta("推着"): for i in 2: w.actor.reach(i,Vector3((i*2-1)*0.2,1.02,-0.55))
	elif m.stage=="勘查":   # 招呼后头的车靠边绕过去
		var k := sin(m.t*3.2)
		w.actor.reach(0,Vector3(-0.35-0.3*k,1.35,-0.42+0.12*absf(k)))
		w.actor.reach(1,Vector3(0.3,1.5,-0.42))
