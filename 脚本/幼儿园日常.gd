extends Node3D
## 平日里的幼儿园：早上家长送来，吃饭、做操、上课、午睡，户外时间满院子玩，四点一刻陆续接走。周末和夜里没人。
## 人走到跟前（NEAR 米内）才有小朋友，一帧做一个。人生里正在上的那所归 人生幼儿园.gd，这里不出来。
const Actor := preload("res://脚本/旅人.gd")
const Spot := preload("res://脚本/人生互动.gd")
const Story := preload("res://脚本/人生档案.gd")
const Looks := preload("res://脚本/父母造型.gd")
const Art := preload("res://脚本/幼儿园造型.gd")
const NEAR := 65.0
const FAR := 85.0
const KIDS := 10
const PLAN := [[0.0,""],[7.0,"入园"],[7.5,"吃饭"],[8.4,"做操"],[9.0,"户外"],[9.75,"上课"],[11.0,"吃饭"],[12.0,"午睡"],[14.5,"画画"],[15.25,"户外"],[16.25,"放学"],[17.0,""]]
const CHAT := {"入园":["早上好！","我今天自己穿的鞋！"],"吃饭":["今天有胡萝卜，我全吃光了。","你也饿了吗？"],"做操":["伸伸手，弯弯腰！","你也来跟着做呀。"],
	"户外":["秋千荡高高的，能看见外面的树！","小兔子吃菜叶，你去摸摸它吧。","滑梯我能滑十次！","菜地里的西红柿是我们种的。"],"上课":["嘘，老师在讲故事呢。","我会数到二十了。"],
	"午睡":["嘘……他们都睡着啦。"],"画画":["我画的是大彩虹。","你看，这是我家的小猫。"],"放学":["妈妈来接我啦！","明天见！"]}
const TEACHER := {"入园":"早上好，欢迎来我们园里看看。","吃饭":"孩子们正吃饭，小声一点哦。","做操":"跟着节奏活动活动，一起来吧。","户外":"院子里的秋千、转椅都能玩，看着点脚下。",
	"上课":"正上课呢，后面有空地方，坐下来听也行。","午睡":"嘘，孩子们睡着了。","画画":"今天画自己喜欢的东西，墙上都是他们画的。","放学":"家长们慢点，牵好小朋友的手。"}

var garden
var toys
var what := ""
var clock := 0.0
var kids := []        # {a, i, q 动作串, t, yaw}
var grown := []       # 老师两位、家长三位，写法同上
var _looks := []      # [模样, 任务, 做好的衣服]
var _spawned := 0

func setup(owner_garden) -> void:
	garden = owner_garden
	toys = garden.toys
	name = "日常"
	toys.friend = _join

func _exit_tree() -> void: _finish_looks()

func _finish_looks() -> void:
	for q in _looks: if q[1]>=0:
		WorkerThreadPool.wait_for_task_completion(q[1])
		q[1] = -1

func activity() -> String:
	var day: DayNight = garden.city.travel.day_night
	if not Story.school_day(day.date): return ""
	var r := ""
	for q in PLAN: if day.hour>=q[0]: r = q[1]
	if r in ["做操","户外"] and garden.raining(): r = "画画"
	return r

func clear() -> void:
	_finish_looks()
	for q in kids+grown: q.a.queue_free()
	kids.clear()
	grown.clear()
	_looks.clear()
	_spawned = 0
	what = ""

func _process(dt: float) -> void:
	var travel: Travel = garden.city.travel
	if not travel: return
	var d: float = garden.to_local(travel.player.global_position).distance_to(Vector3(18,0,5.5)) if travel.in_city else INF
	if d>FAR or garden.storied():
		if _spawned or _looks: clear()
		return
	var now := activity()
	if _spawned<KIDS+5:
		if d<NEAR and now!="": _spawn(now)
		if _spawned==0: return
	clock += dt
	if now!=what:
		var first := what==""
		what = now
		for q in kids+grown: _assign(q,first)
	for q in kids+grown: _act(q,dt)

func _spawn(now: String) -> void:
	if _looks.is_empty():   # 大人的衣裳先在别的线程里裁好
		var seed_id := absi(hash(garden.title))
		for i in 5:
			var woman := i!=3
			var look := Looks.look(int(woman),"小学老师" if i<2 else ["会计","开出租的","公务员"][i-2],1,(seed_id+i)%4,27+i*3,seed_id%50+i)
			var entry := [look,-1,{}]
			entry[1] = WorkerThreadPool.add_task(func() -> void: entry[2] = Actor.tailor_data(look),false,"幼儿园大人")
			_looks.append(entry)
		return
	var i := _spawned
	var a := Actor.new()
	a.gear = false
	if i<KIDS:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(garden.title)+i*977
		a.coat = (garden.paint().p[i%4] as Color).lerp(Color("f4efe4"),0.12+0.2*rng.randf())
		a.pants = [Color("2f4a7a"),Color("6d4a5f"),Color("3d4a46"),Color("7a6248")][rng.randi()%4]
		a.hair = Color("1d1719").lerp(Color("5a3b2b"),rng.randf()*0.5)
		a.skin_tone = Color("f3c6a2").lerp(Color("cf9470"),rng.randf()*0.4)
		a.male = i%2==0
		a.long_hair = i%2==1 and rng.randf()<0.7
		a.trim = 0.9 if not a.long_hair else 0.45
		add_child(a)
		a.scale = Vector3.ONE*rng.randf_range(0.58,0.66)
		var q := {a = a, i = i, q = [], t = 0.0, yaw = 0.0}
		q.spot = Spot.make(a,Vector3.ZERO,Vector3(0.6,1.7,0.6),"和小朋友打招呼",_chat.bind(q))
		kids.append(q)
		_assign(q,true,now)
	else:
		var entry: Array = _looks[i-KIDS]
		if entry[1]>=0:
			if not WorkerThreadPool.is_task_completed(entry[1]): return
			WorkerThreadPool.wait_for_task_completion(entry[1])
			entry[1] = -1
		a.look = entry[0]
		a.prepared = entry[2]
		add_child(a)
		a.scale = Vector3.ONE*entry[0].get("height",1.0)
		var q := {a = a, i = i-KIDS, q = [], t = 0.0, yaw = 0.0}
		if i-KIDS<2: q.spot = Spot.make(a,Vector3.ZERO,Vector3(0.6,1.75,0.6),"和老师说话",_teacher.bind(q))
		grown.append(q)
		_assign(q,true,now)
	what = now
	_spawned += 1

func say(words: String) -> void: toys.say(words)

func _chat(q: Dictionary) -> void:
	if not CHAT.has(what): return
	var line: Array = CHAT[what]
	say("小朋友：“%s”" % line[(q.i+int(clock/7))%line.size()])
	if what!="午睡" and not _busy(q): _face(q,1.8,"拍手" if q.i%2 else "招手")

func _teacher(q: Dictionary) -> void:
	say("老师：“%s”" % TEACHER.get(what,"慢走，欢迎再来。"))
	if what!="午睡": _face(q,2.5,"招手")

func _busy(q: Dictionary) -> bool: return q.q.size()>0 and (q.q[0].has("seat") or q.q[0].has("from"))

func _face(q: Dictionary, sec: float, pose: String) -> void:
	var me: Vector3 = garden.to_local(garden.city.travel.player.global_position)
	var d: Vector3 = me-q.a.position
	q.q.push_front({pose = pose, d = sec, yaw = atan2(-d.x,-d.z)})
	q.t = 0.0

## 玩家坐上跷跷板，叫离得最近的一个小朋友来坐另一头
func _join(seat) -> void:
	if garden.storied():
		garden.get_node("人生幼儿园").join(seat)
		return
	if what!="户外": return
	var best := {}
	for q in kids: if not _busy(q) and (best.is_empty() or q.a.position.distance_to(seat.step)<best.a.position.distance_to(seat.step)): best = q
	if best: _go(best,seat.step,[{seat = seat, d = 30.0}],2.4,true)

# ───────── 各干各的 ─────────
func _room(i: int) -> float: return Art.ROOMS[i%2]

func _chair(i: int) -> Array:
	var x := _room(i)
	var k := i/2
	var cx := x+(-2.6 if k%2==0 else 2.6)
	var z := -6.4 if k<2 or k==4 else -9.2
	var dx := 0.39 if k==4 else -0.39
	return [Vector3(cx+dx,0.1,z-0.7),PI]

func _go(q: Dictionary, to: Vector3, then: Array, speed := 1.5, now := false) -> void:
	if now: q.q.clear()
	for p: Vector3 in garden.way(q.a.position,to): q.q.append({to = p, v = speed})
	q.q.append_array(then)
	q.t = 0.0

## 这会儿该在哪、做什么。at_once 是人刚走到附近，直接摆好，不用从头走
func _assign(q: Dictionary, at_once: bool, now := "") -> void:
	if now=="": now = what
	var a: Node3D = q.a
	var i: int = q.i
	var adult: bool = q in grown or a.look
	q.q.clear()
	a.visible = now!="" and not (adult and i>=2 and now not in ["入园","放学"])
	if q.has("spot"): q.spot.collision_layer = 2 if a.visible else 0
	if not a.visible: return
	var to: Vector3
	var then := []
	if adult:
		if i>=2:
			at_once = true
			to = Vector3(-2.6,0.06,1.1+(i-2)*0.95)
			then = [{pose = "站", d = 9999.0, yaw = -PI/2}]
		else:
			match now:
				"入园","放学":
					to = Vector3(2.4,0.08,1.6 if i==0 else -1.7)
					then = [{pose = "站", d = 9999.0, yaw = PI/2}]
				"做操":
					to = Vector3(12.0+i*8,0.08,4.7)
					then = [{pose = "做操", d = 9999.0, yaw = PI}]
				"户外":
					to = Vector3(22.4,0.08,11.6) if i==0 else Vector3(10.8,0.08,18.4)
					then = [{pose = "站", d = 9999.0, yaw = PI/2 if i else -PI/2}]
				"午睡":
					to = Vector3(_room(i)+3.6,0.1,-5.0)
					then = [{pose = "站", d = 9999.0, yaw = 0.4}]
				_:
					to = Vector3(_room(i),0.1,-11.0)
					then = [{pose = "讲课" if now=="上课" else "站", d = 9999.0, yaw = PI}]
	else:
		match now:
			"入园":
				to = Vector3(4.0+i*0.9,0.08,1.4)
				then = [{pose = "拍手" if i%3==0 else "站", d = 9999.0, yaw = PI/2+0.5*sin(i*2.0)}]
			"做操":
				to = Vector3(9.0+(i%5)*3.0,0.08,6.6+(i/5)*1.8)
				if i==9: to.x = 19.8
				then = [{pose = "做操", d = 9999.0, yaw = 0.0}]
			"户外":
				if at_once: a.position = _open_spot()
				_play(q)
				return
			"午睡":
				var x := _room(i)+(-1.0 if i%4<2 else 1.0)*(1.6+(i/4)*1.15)
				to = Vector3(x,0.1,-11.2)
				then = [{pose = "睡", d = 9999.0, at = Vector3(x,0.6,-13.3), yaw = 0.0}]
			"放学":
				to = Vector3(3.0+i*0.7,0.08,1.0)
				then = [{pose = "站", d = 3.0+i*2.2, yaw = PI/2},{to = Vector3(0.4,0.08,0.9), v = 1.5},{to = Vector3(-3.0,0.06,1.6), v = 1.5},{to = Vector3(-3.6,0.06,8.0+i%3*4), v = 1.2},{gone = true}]
			_:
				var seat := _chair(i)
				to = seat[0]
				then = [{pose = "坐", d = 9999.0, yaw = seat[1]}]
	if at_once:
		a.position = to
		q.q = then
		q.t = 0.0
	else:
		q.q.append({pose = "站", d = i*0.35, yaw = a.rotation.y})
		_go(q,to,then,1.7)

func _open_spot() -> Vector3:
	return [Vector3(5.5,0,6.5),Vector3(9,0,12),Vector3(12.5,0,6),Vector3(18,0,7),Vector3(22,0,12),Vector3(29,0,6),Vector3(30.5,0,12.5),Vector3(11,0,17.5),Vector3(17.2,0,21.5),Vector3(10.8,0,21),Vector3(23.2,0,18),Vector3(30.8,0,20.6),Vector3(25.6,0,19.4)].pick_random()+Vector3(randf_range(-0.8,0.8),0.08,randf_range(-0.8,0.8))

## 户外：坐玩具、滑滑梯、挖沙子、看兔子、追着跑
func _play(q: Dictionary) -> void:
	var luck := randf()
	if luck<0.42:
		var seat = toys.free_seat()
		if seat and not kids.any(func(o): return o.q.any(func(s): return s.get("seat")==seat)):
			_go(q,seat.step,[{seat = seat, d = randf_range(9,20)}],2.0)
			return
	if luck<0.56 and not kids.any(func(o): return o!=q and o.q.any(func(s): return s.has("from"))):
		_go(q,Vector3(28.9,0.08,9),[{from = Vector3(28.6,0.08,9), to = Vector3(25.9,1.5,9), d = 1.9},{pose = "站", d = 0.4, yaw = PI/2},
			{from = Vector3(25.9,1.5,9), to = Vector3(24.1,1.5,9), d = 0.8},{from = Vector3(24.1,1.5,9), to = Vector3(20.8,0.12,9), d = 1.1, down = true},{pose = "拍手", d = 0.8, yaw = PI/2}],2.0)
	elif luck<0.68: _go(q,Vector3(14.8+q.i%4*1.15,0.16,10.7+q.i%3*0.8),[{pose = "挖沙", d = randf_range(6,12), yaw = randf()*TAU}])
	elif luck<0.76: _go(q,Vector3(30.55,0.1,18.1+q.i%3*0.5),[{pose = "蹲看", d = randf_range(4,8), yaw = -PI/2}])
	else: _go(q,_open_spot(),[{pose = ["站","拍手","跳舞","招手"][randi()%4], d = randf_range(1.2,3.5), yaw = randf()*TAU}],[1.3,2.6][randi()%2])

func _act(q: Dictionary, dt: float) -> void:
	var a: Node3D = q.a
	if not a.visible: return
	if q.q.is_empty():
		if what=="户外" and not a.look: _play(q)
		else: a.pose(q.yaw,0,0,false,false)
		return
	var s: Dictionary = q.q[0]
	q.t += dt
	var over := false
	if s.has("gone"):
		a.hide()
		if q.has("spot"): q.spot.collision_layer = 0
		q.q.clear()
		return
	if s.has("seat"):
		over = q.t>s.d or not toys.put(a,s.seat)
		if over:
			a.position = s.seat.step
			if s.seat.guest==a: s.seat.guest = null
	elif s.has("from"):
		var u: float = clampf(q.t/s.d,0,1)
		a.position = (s.from as Vector3).lerp(s.to,u*u if s.has("down") else u)
		if s.has("down"):
			a.sit(PI/2,-0.2)
			a.position.y -= 0.76*a.scale.y
		else: a.pose(PI/2,0,clock*9,false,false,false,false,false,Vector3(0,0,-0.9))
		over = u>=1.0
	elif s.has("to"):
		var d: Vector3 = s.to-a.position
		d.y = 0
		if d.length()<0.07: over = true
		else:
			a.position += d.normalized()*minf(d.length(),dt*s.v)
			a.position.y = garden.level(a.position.z,a.position.x) if a.position.x>0 else 0.06
			q.yaw = lerp_angle(a.rotation.y,atan2(-d.x,-d.z),1-exp(-dt*10))
			a.pose(q.yaw,0,clock*(6.5+s.v*2.2)+q.i,false,false,false,false,false,Vector3(0,0,-s.v))
	else:
		if s.has("at"): a.position = s.at
		q.yaw = s.yaw
		_pose(a,s.pose,clock+q.i*(0.0 if s.pose=="做操" else 1.7),s.yaw)
		over = q.t>s.d
	if over:
		q.q.pop_front()
		q.t = 0.0

func _pose(a: Node3D, m: String, t: float, yaw: float) -> void:
	match m:
		"坐":
			a.position.y = 0.49-0.83*a.scale.y
			a.sit(yaw,0.13+0.08*sin(t),1 if what=="上课" and fmod(t,11.0)>8.5 else -1)
			a.head.rotation.y = 0.2*sin(t*0.9)
			if what in ["吃饭","画画"]: a.reach(1,Vector3(0.17,1.08+0.14*sin(t*3.0),-0.34))
			return
		"睡":
			a.pose(0,0,0,false,false)
			a.rotation = Vector3(PI/2,0,0)
			a.expression(0)
			a.scale.z = a.scale.x*(1.0+0.02*sin(t*1.4))
			return
	a.pose(yaw,0,0,false,false)
	a.scale = Vector3.ONE*a.scale.x
	var base: float = garden.level(a.position.z,a.position.x) if a.position.x>0 else 0.06
	if a.position.y<1.0 or m!="站": a.position.y = base
	match m:
		"拍手":
			var gap := 0.03+0.1*absf(sin(t*8))
			for i in 2: a.reach(i,Vector3((i*2-1)*gap,1.12,-0.34))
		"招手": a.reach(1,Vector3(0.34+0.1*sin(t*8),1.72,-0.12))
		"跳舞":
			a.position.y = base+absf(sin(t*4.2))*0.06
			for i in 2: a.reach(i,Vector3((i*2-1)*0.42,1.25+0.4*sin(t*4.2+i*PI),-0.12))
		"讲课":
			a.head.rotation.y = 0.35*sin(t*0.7)
			a.reach(0,Vector3(-0.42,1.4+0.2*sin(t*1.7),-0.3))
		"做操":
			match int(clock/4)%3:
				0: for i in 2: a.reach(i,Vector3((i*2-1)*0.5,1.3+0.55*sin(clock*3),-0.05))
				1:
					a.bend(-0.45*absf(sin(clock*1.6)))
					for i in 2: a.reach(i,Vector3((i*2-1)*0.25,0.9,-0.4))
				2:
					a.position.y = base+0.12*absf(sin(clock*4))
					for i in 2: a.reach(i,Vector3((i*2-1)*(0.2+0.4*absf(sin(clock*4))),1.5,-0.05))
		"挖沙","蹲看":
			a.squat(1.05)
			a.position.y = base-(Actor.HIP.y-0.11)*(1-cos(1.05))*a.scale.y
			a.head.rotation.x = -0.4
			for i in 2: a.reach(i,Vector3((i*2-1)*0.14,(0.3 if m=="挖沙" else 0.75)+(0.12*sin(t*6+i*PI) if m=="挖沙" else 0.0),-0.42))
