extends Node3D
## 路口站岗的交警：白天在玩家附近的大路口，早晚高峰站到路口当中，跟着红绿灯打手势；平常站在转角看着。
## 开着四轮车在他眼皮底下闯红灯、开过 80，他会吹哨叫你靠边：停下来，他走到车窗前说你两句；
## 头一回只警告，再犯罚款；不停就走，过后收到加倍的罚单。随时都能开走，不锁人。
## 坐标是村庄坐标，挂在 街头急事.gd 底下。
const Sound := preload("res://脚本/东院生气.gd")
const SIGHT := 75.0        # 看得见多远的违章
const FAST := 22.3         # 80 公里每小时
const FINES := {"红灯":100,"超速":60}

var h
var flow
var j                      # 守着哪个路口
var w                      # 人，街头急事.gd 的 Walker
var state := "站岗"        # 站岗、叫停、过来、说话、回去
var fault := ""            # 为什么叫停
var strikes := 0           # 这回玩抓过几次，不存档
var on := true             # 拍照、测试时关掉
var _t := 0.0
var _look := 0.0
var _left := {}            # 每条来路：离停止线还有多远
var _run := {}             # 压过停止线了，还不知道往哪拐
var _still := 0.0
var _car: DriveVehicle
var _last := []
var _pipe := AudioStreamPlayer3D.new()
static var _toot: AudioStreamWAV

func setup(owner_help) -> void:
	h = owner_help
	flow = h.flow
	name = "交警岗"
	if not _toot:
		var rate := 16000
		var out := PackedFloat32Array()
		var ph := 0.0
		for i in int(rate*0.55):   # 哨子里的珠子一颤一颤
			var t := float(i)/rate
			ph += TAU*(2750+170*sin(TAU*34*t))/rate
			out.append(sin(ph)*(0.72+0.28*sin(TAU*34*t))*smoothstep(0,0.02,t)*(1-smoothstep(0.45,0.55,t)))
		_toot = Sound._pack(out,rate,false)
	_pipe.stream = _toot
	_pipe.unit_size = 7
	_pipe.max_distance = 90
	_pipe.volume_db = -14
	add_child(_pipe)

func whistle(at: Vector3) -> void:
	_pipe.position = at
	_pipe.play()

func reset() -> void:
	if w: w.actor.queue_free()
	w = null
	j = null
	state = "站岗"
	_left.clear()
	_run.clear()
	_last = []

# ───────── 站哪 ─────────
func _middle() -> bool: return flow.rush() and flow.cross.stand(j)!=Vector2.INF

func home() -> Vector3:
	if _middle():
		var p: Vector2 = flow.cross.stand(j)
		return Vector3(p.x,j.y+0.03,p.y)
	var q: Dictionary = j.corners[0]
	var p: Vector2 = q.inner[6].lerp(q.outer[6],0.24)
	return Vector3(p.x,j.y+0.06,p.y)

func _choose() -> void:
	var hour: float = h.world.day_night.hour
	var me: Vector2 = h.flat(h.here())
	if j and (not on or hour<7 or hour>=20 or not h.world.in_city or j.fault or me.distance_to(j.center)>200): reset()
	if j or not on or hour<7 or hour>=20 or not h.world.in_city or not h._sewn() or h.player.global_position.y>60: return
	var best := INF
	for q in flow.streets.crossings:
		var gap: float = me.distance_to(q.center)
		if q.arms.size()<4 or q.fault or gap>165: continue
		var rank := gap+(0.0 if q.big else 90.0)
		if rank<best:
			best = rank
			j = q
	if not j: return
	w = h._person("岗",home(),_words,_talk)
	w.yaw = randf()*TAU

# ───────── 手势 ─────────
## 照灯打手势：放行时两臂顺着车走的方向平伸，右手一下一下往里摆；黄灯时举起左手拦住
func direct(who, q, dt: float) -> void:
	var state_ := 2
	var group := 0
	for g in 2:
		for left in [false,true]:
			if left and (not q.big or q.fault): continue
			var s: Array = flow.cross.light(q,g,left)
			if s[0]<state_:
				state_ = s[0]
				group = g
	var axis := Vector2.RIGHT
	for a in q.arms: if a.group==group: axis = a.axis
	if state_==0:
		var f := axis.orthogonal()
		var yaw := atan2(-f.x,-f.y)
		if absf(angle_difference(who.yaw,yaw))>PI/2: yaw += PI
		who.yaw = lerp_angle(who.yaw,yaw,1-exp(-dt*5))
	who.actor.rotation.y = who.yaw
	if state_==0:
		var k := smoothstep(0,1,0.5-0.5*cos(who.phase*2.6))
		who.phase += dt
		who.actor.reach(0,Vector3(-0.85,1.32,0))
		who.actor.reach(1,Vector3(0.85,1.32,0).lerp(Vector3(0.02,1.27,-0.5),k))
	else:
		who.actor.reach(0,Vector3(-0.3,1.9,-0.32))
		who.actor.reach(1,Vector3(0.3,0.72,0))
	var now := [group,state_]
	if who==w and now!=_last:
		if state_<2 and not _last.is_empty() and h.far(who.at,h.here())<80: whistle(who.at+Vector3.UP*1.6)
		_last = now

# ───────── 说话 ─────────
func _words() -> String: return "跟交警说句话" if state=="站岗" else ""

func _talk() -> void:
	var v = h.event
	if v and not v.over and not v.called and h.far(v.at,w.at)<160:
		var num: String = h.OWNER[v.kind]
		if h.report(num,"")[0]:
			h.say("你指了指那边出的事。　交警：收到，我用对讲机叫人，%s马上到"%h.COMING[num],6)
			return
	h.say(["交警：高峰期车多，过街走斑马线，看着灯","交警：开车系好安全带，路口提前减速"][randi()%2] if flow.rush() else
		["交警：路上撞了车、车坏了，打 122，人先撤到路边","交警：车坏在路上，三角牌往后头摆远点，后车才来得及并道","交警：听见警笛就往边上让一让，救人的车耽误不起"][randi()%3],5)

# ───────── 违章 ─────────
func _exempt(car: DriveVehicle) -> bool:
	return "siren" in car and car.siren or h.world.city.station.cases.duty or h.world.city.firehouse.duty

func _watch(dt: float) -> void:
	var car: DriveVehicle = h.player.riding
	if not car or car.wheels.size()<4 or car is SkyFalcon or _exempt(car) or h.far(h.here(),w.at)>SIGHT:
		_left.clear()
		_run.clear()
		return
	var at: Vector2 = h.flat(car.global_position+h.world.origin())
	if absf(car.global_position.y+h.world.origin().y-j.y)>3: return    # 从高架上过去的不算
	var go := Vector2(car.global_basis.x.x,car.global_basis.x.z).normalized()*signf(car.speed)
	if absf(car.speed)>FAST:
		_catch(car,"超速")
		return
	var from: Vector2 = at-j.center
	if _run:
		_run.t += dt
		for a in j.arms:
			var out: float = from.dot(a.axis)
			var side: float = from.dot(a.right)
			if out<a.leave or side<a.lo-1 or side>a.hi+1: continue
			if a==_run.arm and go.dot(a.axis)<0.7: continue   # 刚压过线，还没掉头
			var kind: int = flow.cross.turn_kind(_run.arm,a) if a!=_run.arm else flow.cross.LEFT
			var red: bool = _run.ahead and kind==flow.cross.AHEAD or _run.ahead and _run.left and kind==flow.cross.LEFT
			_run = {}
			if red: _catch(car,"红灯")
			return
		if _run.t>14: _run = {}
		return
	var half: float = car._shape.shape.size.x/2
	for a in j.arms:
		var left: float = from.dot(a.axis)-a.stop-half
		var before: float = _left.get(a,-1.0)
		_left[a] = left
		if before<=0 or left>0 or before>6 or go.dot(-a.axis)<0.7: continue
		var lane := false
		for r in a.roads: if r.coming_in and absf(from.dot(a.right)-flow.cross._side(j,a,r,a.stop))<r.half: lane = true
		if not lane: continue
		_run = {arm=a,t=0.0,ahead=flow.cross.light(j,a.group)[0]==2,left=flow.cross.light(j,a.group,true)[0]==2}

func _catch(car: DriveVehicle, why: String) -> void:
	_run = {}
	_left.clear()
	fault = why
	state = "叫停"
	_car = car
	_t = 0
	_still = 0
	whistle(w.at+Vector3.UP*1.6)
	h.say("交警吹响了哨子：%s！靠边停车"%{"红灯":"前面那辆，闯红灯","超速":"前面那辆，开得太快了"}[why],5)

func _fine(sum: int) -> int:
	var d: Dictionary = h.player.life.data
	sum = mini(sum,d.cash) if d.enabled else 0
	d.cash -= sum
	return sum

func _fled() -> void:
	strikes += 1
	state = "回去"
	var sum := _fine(FINES[fault]*2)
	h.say("你没停车。手机收到罚单：%s，不服从指挥"%{"红灯":"闯红灯","超速":"超速"}[fault]+("，罚款 ¥%d"%sum if sum else ""),6)
	h.hud.phone.receive("枕川交警","您驾驶的车辆%s，并且不服从指挥%s。请遵守交通规则。"%[{"红灯":"闯红灯","超速":"超速"}[fault],"，罚款 ¥%d"%sum if sum else ""])

func _lecture() -> void:
	strikes += 1
	state = "说话"
	_t = 0
	var what: String = {"红灯":"刚才那是红灯，横着过来的车刹不住怎么办","超速":"市区限速 60，你这都过 80 了"}[fault]
	if strikes==1: h.say("交警敬了个礼：您好。%s？头一回，警告一次，下回要罚的"%what,7)
	else:
		var sum := _fine(FINES[fault])
		h.say("交警敬了个礼：又是你。%s？"%what+("罚款 ¥%d，开慢点"%sum if sum else "再这样就扣车了"),7)

# 车窗外头站哪儿
func _window() -> Vector3:
	if not is_instance_valid(_car) or h.player.riding!=_car: return h.here()
	var at: Vector3 = _car.global_position+h.world.origin()
	var out: float = _car._shape.shape.size.z/2+0.75
	var side: float = 1.0 if (w.at-at).dot(_car.global_basis.z)>0 else -1.0
	return at+_car.global_basis.x*0.1+_car.global_basis.z*side*out

func tick(dt: float) -> void:
	_look -= dt
	if _look<=0:
		_look = 1.0
		_choose()
	if not w: return
	_t += dt
	match state:
		"站岗":
			if h.far(w.at,home())>0.35: h._walk(w,home(),1.7,dt,0.2)
			else:
				w.speed = 0
				if not _middle(): h._face(w,h.here() if h.far(w.at,h.here())<5 else Vector3(j.center.x,0,j.center.y),dt)
			_watch(dt)
		"叫停":
			h._face(w,h.here(),dt)
			var gone: bool = h.far(w.at,h.here())>140
			_still = _still+dt if not h.player.riding or absf(h.player.riding.speed)<0.4 else 0.0
			if _still>0.8 and h.far(w.at,h.here())<110: state = "过来"
			elif gone or _t>28: _fled()
			if state=="过来": _t = 0
		"过来":
			var to := _window()
			if h.player.riding and absf(h.player.riding.speed)>3 or h.far(w.at,h.here())>140 or _t>60: _fled()
			elif h.far(w.at,to)<(0.6 if h.player.riding else 1.8) or h._walk(w,to,4.4 if h.far(w.at,to)>9 else 2.0,dt,0.5): _lecture()
		"说话":
			h._face(w,h.here(),dt)
			if _t>5: state = "回去"
		"回去":
			if h._walk(w,home(),2.4,dt,0.3) or _t>90:
				w.at = home()
				w.stuck = 0
				state = "站岗"
	if not w: return
	h._show(w)
	w.spot.collision_layer = 2 if state=="站岗" else 0
	if state=="站岗" and w.speed==0 and _middle(): direct(w,j,dt)
	elif state=="叫停":
		w.actor.reach(0,Vector3(-0.28,1.88,-0.34))
		w.actor.reach(1,Vector3(0.3,1.3,-0.55))
	elif state=="说话" and _t<1.8: w.actor.reach(1,Vector3(0.17,1.62,-0.16))
