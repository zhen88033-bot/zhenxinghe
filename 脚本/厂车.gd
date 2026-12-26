extends "res://脚本/上学路.gd"
## 爸妈是「工厂工人」的，真的去厂里上班：下楼走到路边，坐厂车，进厂门、换工服、站到线上；到点收工，再坐厂车回来。
## 你可以一路跟着，也能半路下车、自己逛走。没人看见的那段只推算，几点出门、几点到家都照 家人作息.gd。
## 车怎么开、怎么叫停、怎么在车里走跟 上学路.gd 一样。屋里到单元门口归 家人.gd，出了门归这里，回到单元门口再交回去。
## 坐标：路上的人用市区坐标，挂在市区下面。
const Way := preload("res://脚本/探路.gd")
const Table := preload("res://脚本/厂子表.gd")
const JOB := "工厂工人"
## 门口就是大路、厂车停得下的几家，挑离家最近的
const PLANTS := ["光明食品厂","东篱水泥制品厂","枕钢机械厂","牧歌制药厂"]
const POST := 0                ## 顶线上哪个工友的位子，见 厂子.gd 的 POSTS
const HOMEWARD := .75          ## 到家前多久收工，钟点
const LOST := 170.0            ## 离他这么远就不演了
const PACE := 1.35
const COLOR := Color("3b6f9e")
const BAND := Color("f0c24b")
## 从大门到线上，厂子自己的坐标。"换" 是在更衣柜前换衣服
const INWARD := [Vector3(-1,0,-6),Vector3(-2,0,-17),Vector3(-2,0,-23.4),Vector3(2.4,0,-23.4),Vector3(2.6,0,-24.7),"换",Vector3(2.4,0,-23.4),Vector3(-2,0,-23.4),Vector3(-2,0,-28),Vector3(-16.4,0,-28),Vector3(-16.4,0,-29.7)]

var worker := -1               ## 0 爸爸，1 妈妈，都不是工人就 -1
var plant: Node3D              ## 他在哪家厂，厂子.gd
## 他走到哪一步：空的是在家或在屋里走；去走、上车、乘、自己走、进厂、干活、出厂、回走
var leg := ""
var dad: Actor                 ## 这会儿看得见的他
var place_at := Vector3.ZERO   ## 脚下，市区坐标
var _yaw := 0.0
var _phase := 0.0
var _way: Way
var _path := PackedVector3Array()
var _goal := Vector3.INF
var _seeking := false
var _list := []
var _wait := 0.0
var _slack := 0.0              # 停下来等你，最多再等几秒
var _with := false             # 你跟着呢
var _dressed := false
var _handed := false           # 刚交回 家人.gd，别淡入
var _left_to_try := []
var _found := {}
var _looks := {}               # 名字 -> {look, data}
var _task := -1
var _t := 0.0
var _far := 0.0
var _said := -1
var _calls := 0

func setup(owner_life) -> void:
	super(owner_life)
	name = "厂车"
	process_physics_priority = 12   # 排在 上学路.gd 后头：它每帧把钟拨回平常的快慢
	_way = Way.new(life.world.city,life.player)

func _exit_tree() -> void:
	if _task>=0: WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1

func mode(_way_ := "去") -> String: return "公交"
func driver(_way_: String) -> int: return -1
func wanted() -> String: return ""

func me() -> String: return NAMES[worker]
func _city() -> City: return life.world.city
func _player_at() -> Vector3: return _city().to_local(life.player.global_position)
func _gap_to(p: Vector3) -> float: return _flat(_player_at()).distance_to(_flat(p))

func reset() -> void:
	cancel()
	_key = []
	_routes = {}
	_found = {}
	_left_to_try = []
	plant = null
	worker = -1

## 人和车都收走，他按钟点该在哪儿就在哪儿
func cancel() -> void:
	_drop()
	_remove()
	leg = ""
	_handed = false

## 睡了一觉、钟跳过去了
func skip() -> void: if not aboard: cancel()

func _drop() -> void:
	if is_instance_valid(dad) and is_instance_valid(ride) and dad.get_parent()==ride: dad = null
	super()

func _remove() -> void:
	if is_instance_valid(dad):
		dad.hide()
		dad.queue_free()
	dad = null
	_dressed = false
	_path.clear()
	_seeking = false
	_list = []
	if is_instance_valid(plant):
		plant.kin = -1
		plant.guest = false
		plant.kin_at = Vector3.INF

# ───────── 哪家厂 ─────────
func _me():
	if life.household==null or not is_instance_valid(life.household) or worker<0: return null
	for q in life.household.people: if q.who==worker: return q
	return null

func _find() -> int:
	for i in 2:
		if [life.s.fjob,life.s.mjob][i]==JOB and Story.at_home(life.s,i) and not Plan.retired(life.s,i,day_key()): return i
	return -1

## 通学公交也停家门口那段路边，错开一个车位；斑马线、路口不能停
func kerbs(p: Vector2, count: int, reach := 1) -> Array:
	var all := super(p,count,reach)
	for q in all:
		for d: float in [15.0,-15.0,22.0,-22.0]:
			var s: float = q[1]+d
			if s<16 or s>_length(q[0])-16 or not flow.cross.usable(q[0],s,false): continue
			q[1] = s
			break
	return all

## 换了家才重挑。一帧试一家，路最近的那家留下
func survey() -> void:
	var door := _where(life.world.birth_home.outside)
	if _key!=[door]:
		_key = [door]
		_routes = {}
		plant = null
		_found = {}
		_left_to_try = _city().units.filter(func(u): return String(u.name) in PLANTS)
	if _left_to_try.is_empty(): return
	var u: Node3D = _left_to_try.pop_front()
	var r := plan_routes(_flat(door),_flat(u.transform*u.gate+life.world._city_at))
	if r and (_found.is_empty() or r["去"].meters<_found.r["去"].meters): _found = {u=u,r=r}
	if _left_to_try or _found.is_empty(): return
	plant = _found.u
	_routes = _found.r
	_tailor()

## 衣服先在别的线程裁好
func _tailor() -> void:
	if _task>=0 and not WorkerThreadPool.is_task_completed(_task): return
	if _task>=0: WorkerThreadPool.wait_for_task_completion(_task)
	var mine := Looks.of(life.s,worker,life.years())
	var list := {"便服":mine,"工服":Looks.look(worker,plant.post.info().uniform,mine.wealth,mine.temper,mine.age,mine.seed),
		"司机":Looks.look(0,"公交司机",1,3,45,31),"工友0":Looks.look(1,"工厂工人",1,1,38,521),"工友1":Looks.look(0,"电工",1,2,51,522)}
	_looks = {}
	for k in list: _looks[k] = {look=list[k],data={}}
	var all := _looks
	_task = WorkerThreadPool.add_task(func() -> void: for k in all: all[k].data = Actor.tailor_data(all[k].look),false,"厂车衣裳")

func _body_of(title: String, parent: Node3D) -> Actor:
	if _task>=0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	var a := Actor.new()
	a.gear = false
	a.look = _looks[title].look
	a.prepared = _looks[title].data
	parent.add_child(a)
	a.scale = Vector3.ONE*a.look.height
	return a

# ───────── 跟 家人.gd 交接 ─────────
## 这会儿他归这里管
func holds(p) -> bool: return p.who==worker and not leg in ["","干活"]
## 单元门口不淡出淡入：人真的接着往前走
func seamless(p) -> bool: return p.who==worker and plant!=null and (p.act=="上班" or _handed)

## 走到单元门外了，接着去坐车
func depart(p) -> void:
	if p.who!=worker or p.act!="上班" or plant==null or leg!="" or ride or not life.world.in_city: return
	_handed = false
	place_at = _city().to_local(life.household.home.to_global(p.at))
	_yaw = p.yaw+life.household.home.global_rotation.y-_city().global_rotation.y
	_appear("便服")
	_spawn("去",true)
	_begin("去走")
	if _gap_to(place_at)<25 and life.years()>=3: life.hud.say("%s：厂车在路边等着呢。想去厂里看看，就跟着我走"%me(),6)

func _begin(what: String) -> void:
	leg = what
	_t = 0.0
	_wait = 0.0
	_slack = 12.0
	_far = 0.0
	_path.clear()
	_seeking = false

func _appear(title: String) -> void:
	if is_instance_valid(dad): dad.queue_free()
	dad = _body_of(title,_city())
	_dressed = title=="工服"
	dad.wear(true)
	Spot.make(dad,Vector3.ZERO,Vector3(.7,1.8,.7),"",_chat).words = func() -> String: return "和%s说话"%me()
	_stand()

func _stand() -> void:
	dad.position = place_at
	dad.pose(_yaw,0,0,false,false)

func _chat() -> void:
	_calls += 1
	if _said!=day_key():
		_said = day_key()
		life.player.life.change(5,6)
	var kid: bool = life.years()<18
	var lines: Array = {
		"去走":["厂车就停前头路边，走两步就到","赶不上这班可就得走着去了"],
		"上车":["坐稳了，找个靠窗的位子" if aboard else "上来啊，车要开了"],
		"进厂":["进厂先换衣服，规矩不能省","跟紧点，院里有货车"],
		"干活":["站这儿看可以，手别往机器上伸" if kid else "你也来看看我这摊活","这活看着简单，一站就是一天","%s，听见没有？干熟了听声音就知道对不对"%plant.info.chat[_calls%plant.info.chat.size()],"累了就去参观廊坐会儿，收工我叫你"],
		"出厂":["收工！走，坐厂车回家","今天这班可算站下来了"],
		"回走":["到家先洗手，一身的灰","走，看看今晚吃什么"]}.get(leg,["来，跟着我"])
	life.hud.say("%s：%s"%[me(),lines[_calls%lines.size()]],4)
	_slack = maxf(_slack,3.0)

# ───────── 走路 ─────────
func _floor(p: Vector3) -> float:
	var g := _city().to_global(p)
	var q := PhysicsRayQueryParameters3D.create(g+Vector3.UP*.9,g+Vector3.DOWN*2.5,1,[life.player.get_rid()])
	var hit: Dictionary = life.player.get_world_3d().direct_space_state.intersect_ray(q)
	return _city().to_local(hit.position).y if hit else p.y

## 你跟着却落下了，站住等等你
func _waiting(dt: float) -> bool:
	var d := _gap_to(place_at)
	if d<6: 
		_slack = 12.0
		_with = true
	if d>45: _with = false
	if aboard or not _with or d<9 or _slack<=0: return false
	_slack -= dt
	var v := _player_at()-place_at
	_yaw = rotate_toward(_yaw,atan2(-v.x,-v.z),dt*5)
	_stand()
	dad.reach(1,Vector3(.28+.06*sin(_t*7),1.7,-.1))
	return true

func _walk(to: Vector3, dt: float) -> bool:
	var go := (to-place_at).slide(Vector3.UP)
	if go.length()<.06: return true
	var you := _player_at()-place_at
	if not aboard and absf(you.y)<1 and _flat(you).length()<.7 and you.dot(go)>0 and _wait<1.5:   # 你挡在正前头
		_wait += dt
		_stand()
		return false
	_yaw = rotate_toward(_yaw,atan2(-go.x,-go.z),dt*6)
	place_at += go.limit_length(PACE*dt)
	place_at.y = lerpf(place_at.y,_floor(place_at),1-exp(-dt*12))
	_phase += dt*7.4*PACE
	dad.position = place_at
	dad.pose(_yaw,0,_phase,false,false,false,false,false,Vector3(0,0,-PACE))
	if go.length()>PACE*dt+.02: return false
	_wait = 0.0
	return true

## 绕着楼和车找路走过去
func _travel(to: Vector3, dt: float) -> bool:
	if _flat(place_at).distance_to(_flat(to))<.5:
		_path.clear()
		return true
	if _t>240: return _walk(to,dt)   # 怎么都绕不过去，直着走
	if _path.is_empty() or _goal.distance_to(to)>1.5:
		if not _seeking or _goal.distance_to(to)>1.5:
			_goal = to
			_seeking = true
			_path.clear()
			_way.start(place_at,to)
		_stand()
		if not _way.work(4.0): return false
		_seeking = false
		_path = _way.path.duplicate()
		if _way.short and (_path.is_empty() or _flat(_path[-1]).distance_to(_flat(place_at))<2): _path = PackedVector3Array([place_at+(to-place_at).slide(Vector3.UP).limit_length(6)])
		return false
	if _walk(_path[0],dt): _path.remove_at(0)
	return false

func _inside(v: Vector3) -> Vector3: return plant.transform*(v+Vector3.UP*plant.F)
func _door_at() -> Vector3: return _city().to_local(ride.to_global(Vector3(Shapes.WIDE+.75,.1,(Shapes.DOOR.x+Shapes.DOOR.y)/2)))
func _home_at() -> Vector3: return _city().to_local(life.household.home.to_global(life.household._way_out()[-1][1]))

# ───────── 车 ─────────
func _spawn(way: String, parked: bool) -> void:
	super(way,parked)
	_spot.words = func() -> String: return "上厂车  ·  "+(String(plant.name) if trip=="去" else "回家")

func _shell(_inside_: bool) -> void:
	if _leaf: return
	ride.mesh = Shapes.bus(COLOR,BAND)
	_leaf = MeshInstance3D.new()
	_leaf.mesh = Shapes.leaf(COLOR)
	ride.add_child(_leaf)
	for z: float in [-Shapes.HALF-.01,Shapes.HALF+.01]:
		var text := Label3D.new()
		text.font = preload("res://资源/字体.tres")
		text.font_size = 40
		text.pixel_size = .005
		text.text = "厂车　"+String(plant.name)
		text.modulate = Color("ffc04a")
		text.outline_size = 0
		text.position = Vector3(0,2.46,z)
		text.rotation.y = PI if z<0 else 0.0
		text.visibility_range_end = 90
		ride.add_child(text)

func _staff() -> void:
	var a := _body_of("司机",ride)
	_sit(a,-.7,.98,-3.06)
	a.reach(0,Vector3(-.17,1.2,-.48))
	a.reach(1,Vector3(.17,1.2,-.48))
	_crew = [a]
	for i in 2:
		var b := _body_of("工友%d"%i,ride)
		_sit(b,[.92,-.92][i],Shapes.FLOOR+Shapes.SEAT,Shapes.ROWS[[3,4][i]])
		_crew.append(b)

func _get_in() -> void:
	dad.reparent(ride,false)
	_sit(dad,-.55,Shapes.FLOOR+Shapes.SEAT,Shapes.ROWS[1])
	for i in 2: dad.reach(i,Vector3((i*2-1)*.15,1.0,-.3))
	dad.reset_physics_interpolation()

func _get_out() -> void:
	place_at = _door_at()
	place_at.y = _floor(place_at)
	_yaw = ride.rotation.y-PI/2
	dad.reparent(_city(),false)
	_stand()
	dad.reset_physics_interpolation()

func board() -> void:
	var player: Player = life.player
	if aboard or not ride or not _parked() or _arrived or player.locked or player.riding: return
	if player.baby or life.years()<3: return life.hud.say("司机：这么小可不能坐厂车",3)
	aboard = true
	_halt = false
	_standing = false
	_seat = Vector3(.86,Shapes.FLOOR+Shapes.SEAT+.64,Shapes.ROWS[1])
	player.held = true
	_view = player.third_person
	player.third_person = false
	player.look_to(ride.global_rotation.y,-.05)
	_refresh_spot()
	_hint = ""
	life.hud._help(14)
	if state=="停": state = "走"   # 半路下去过，接着坐
	life.hud.say("司机：坐稳，%s还有 %.1f 公里"%["到厂里" if trip=="去" else "到你家",(_routes[trip].goal-at)/1000],5)

func leave() -> void:
	if not aboard or not _parked(): return
	var player: Player = life.player
	var from := player.eye()
	_release()
	player.global_position = _city().to_global(_city().outside(_door_at()+(ride.basis.z*(1.1 if leg!="乘" else 0.0))))
	player._slip = from-player.eye()
	_patience = 40.0
	if not _arrived and leg=="乘": life.hud.say("你在半路下了车。%s：想走了就上来，厂车等一小会儿"%me(),4)
	_refresh_spot()

func _reached() -> void: life.hud.say("到%s了，按 E 下车"%(String(plant.name)+"门口" if trip=="去" else "家附近"),5)

func key(code: int) -> bool:
	if not aboard or life.get_tree().paused: return false
	if code!=KEY_E: return super(code)
	if _nap: return true
	if _parked(): leave()
	else:
		_halt = not _halt
		life.hud.say("%s：师傅，靠边停一下"%me() if _halt else "不下了，接着走",3)
	return true

func doze() -> void:
	if _nap or state!="走" or _halt or _routes[trip].goal-at<320:
		if not _nap and state=="走": life.hud.say("马上就到了，别睡了",2)
		return
	_nap = true
	var mine := ride
	await life.world._fade(1.0,.7)
	if aboard and ride==mine and state=="走":
		var to: float = _routes[trip].goal-160
		if to>at:
			_clock((to-at)/TRAFFIC)
			at = to
			ride.speed = 8.0
			_pose(ride.half)
			ride.reset_physics_interpolation()
			_carry(0.0)
			life.player.reset_physics_interpolation()
			_city().follow(life.player.global_position)
			life.hud.say("%s拍拍你：醒醒，快到%s了"%[me(),"厂里" if trip=="去" else "家"],3)
	_nap = false
	await life.world._fade(0.0,.8)

# ───────── 每一帧 ─────────
func _physics_process(dt: float) -> void:
	if life==null or life.world.dream.state!=Dream.AWAKE: return
	if not life.active() or not life.s.alive or life.world.birth_home==null or life.household==null or not is_instance_valid(life.household):
		if worker>=0: reset()
		return
	var now := _find()
	if now!=worker:
		reset()
		worker = now
	if worker<0: return
	if not life.world.in_city or aboard and life.player.locked:
		if leg!="" or ride: cancel()
		return
	var shift: Vector3 = -life.world.origin()
	if flow.position!=shift: flow.position = shift
	if plant==null or _key!=[_where(life.world.birth_home.outside)]:
		if leg!="" or ride: cancel()
		survey()
		return
	var q = _me()
	if q==null or not life.household.present(q):
		if leg!="" or ride: cancel()
		return
	_t += dt
	_tick(q,dt)
	if ride:
		if state=="离" and (at>=_routes[trip].total-ride.half-1 or _to(ride.position)>320): _drop()
		else:
			if _arrived and not aboard and state!="离" and (leg in ["进厂","干活","回走",""] and _to(ride.position)>9): _go()
			_drive(dt)
	if ride:
		_door = move_toward(_door,1.0 if _parked() and not _nap else 0.0,dt*1.3)
		_leaf.position = Vector3(Shapes.WIDE-.02+.07*minf(_door*4,1),Shapes.FLOOR,Shapes.DOOR.x+.97*_door)
		_refresh_spot()
		if aboard: _carry(dt)
	if aboard or _with and leg in ["去走","上车","进厂","出厂","回走"]: life.day.pace = WALK_PACE   # 跟着他赶路，钟走得慢

func _tick(q, dt: float) -> void:
	var gone: bool = q.act=="上班" and q.out and q.steps.is_empty()
	var walking := leg in ["去走","进厂","出厂","回走"]
	if walking and not aboard and _gap_to(place_at)>LOST:   # 没人看着了
		_drop()
		if leg in ["去走","进厂"]:
			_remove()
			_begin("干活")
		else: _hand_back(q,false)
		return
	match leg:
		"": if gone: _begin("干活")
		"去走","出厂":
			if leg=="出厂" and _inward(dt): return
			if ride==null: _spawn("去" if leg=="去走" else "回",true)
			if _waiting(dt) or not _travel(_door_at(),dt): return
			_get_in()
			_begin("上车")
			if not aboard and _with: life.hud.say("%s上了厂车，冲你招手：上来，按 E"%me(),4)
		"上车":
			if aboard:
				if _t<1.2: return
				state = "走"
				_begin("乘")
				life.hud.atlas.navigate(_flat(door_side(trip,"goal")),String(plant.name) if trip=="去" else "回家下车的地方")
			elif _t>(45.0 if _to(ride.position)<40 else 4.0): _alone()
		"乘":
			if _arrived and _door>.8:
				_get_out()
				_with = true
				_begin("进厂" if trip=="去" else "回走")
				_list = [plant.gate]+INWARD.duplicate() if trip=="去" else []
			elif state=="停" and not aboard:
				_patience -= dt
				if _patience<=0 or _to(ride.position)>120: _alone()
		"自己走":
			if ride==null:
				if trip_was=="去": _begin("干活")
				else: _hand_back(q,false)
		"进厂":
			if aboard and _t<25: return _stand()   # 等你下车
			if _inward(dt): return
			_begin("干活")
			_yaw = plant.rotation.y
			if _gap_to(place_at)<20: life.hud.say("%s站到线上：我干活了。你就在这附近看，想回家自己走，或者等我收工"%me(),6)
		"干活": _work(q,gone,dt)
		"回走":
			if aboard and _t<25: return _stand()
			if _waiting(dt) or not _travel(_home_at(),dt): return
			_hand_back(q,true)

var trip_was := ""
## 没带上你，车开走了
func _alone() -> void:
	trip_was = trip
	_go()
	_begin("自己走")
	if _to(ride.position)<60: life.hud.say("厂车开走了，%s隔着窗冲你摆摆手"%me(),4)

## 顺着厂里那几个点走。还没走完返回真
func _inward(dt: float) -> bool:
	if _list.is_empty(): return false
	if _waiting(dt): return true
	if _list[0] is String:
		_wait += dt
		_yaw = rotate_toward(_yaw,plant.rotation.y,dt*6)
		_stand()
		for i in 2: dad.reach(i,Vector3((i*2-1)*.14,1.1+.12*sin(_wait*5+i*2),-.36))
		if _wait>2.6:
			_wait = 0.0
			_list.pop_front()
			_appear("便服" if leg=="出厂" else "工服")
		return true
	var to := _inside(_list[0])
	# 大门外头要绕着走，进了院子就直走
	if _list.size()>INWARD.size():
		if _travel(to,dt):
			_list.pop_front()
			_t = 0.0
	elif _walk(to,dt): _list.pop_front()
	plant.guest = true
	plant.kin_at = plant.transform.affine_inverse()*place_at
	return true

## 在线上：厂里搭好了、你在附近才看得见
func _work(q, gone: bool, dt: float) -> void:
	if not gone:
		cancel()
		return
	var see: bool = plant.ready_ and _gap_to(plant.position)<plant.AWAKE
	plant.kin = POST if see else -1
	plant.guest = see
	plant.kin_at = Vector3.INF
	if not see:
		if dad: _remove()
		return
	var spot: Array = plant.POSTS[POST]
	place_at = plant.transform*spot[0]
	if dad==null or not _dressed: _appear("工服")
	dad.visible = true
	dad.position = place_at
	var you := plant.to_local(life.player.global_position)-Vector3(spot[0])
	var turned: float = atan2(-you.x,-you.z) if _slack>0 and _calls>0 and _flat(you).length()<4 else spot[1]
	_yaw = lerp_angle(_yaw,plant.rotation.y+turned,1-exp(-dt*5))
	dad.pose(_yaw,0,0,false,false)
	_slack -= dt
	if turned==spot[1] and not plant.outage:
		var k := sin(_t*1.8)
		dad.head.rotation.x = -.3
		dad.reach(0,Vector3(-.2+.08*k,1.02+.06*absf(k),-.42))
		dad.reach(1,Vector3(.2+.08*k,1.02+.06*(1-absf(k)),-.42))
	var h: float = life.day.hour
	var t := Plan.shift(life.s,worker,day_key(),life.household._stay_home)
	if h>=t.y-HOMEWARD and h<t.y and t!=Vector2.ZERO:
		if ride: _drop()
		plant.kin = -1
		_begin("出厂")
		_with = _gap_to(place_at)<40
		_list = INWARD.duplicate()
		_list.reverse()
		_list.append(plant.gate)
		life.hud.say("%s摘下手套：收工了！走，坐厂车回家"%me() if _with else "厂里打铃了，%s收工往外走"%me(),6)

## 到单元门口了，交回 家人.gd；seen 是你看着他走回来的
func _hand_back(q, seen: bool) -> void:
	_remove()
	leg = ""
	_handed = seen
	# 比平常到得早，今天的班就算到这会儿
	var h: float = life.day.hour
	for i in range(1,q.plan.size()):
		if q.plan[i-1][1]=="上班" and q.plan[i][0]>h:
			q.plan[i][0] = h
			break
