extends Node3D
## 以村庄坐标模拟，整组平移跟随远行的浮动原点。
signal crashed(a: Actor, force: float)   ## 玩家的车撞上了街车，force 是对着撞的速度，米/秒
const Neighbor := preload("res://脚本/沿街居民.gd")
var looks := []
var last_hour := -1.0
var last_date := -1
const Network := preload("res://脚本/路网.gd")
const Models := preload("res://脚本/街景造型.gd")
const Junctions := preload("res://脚本/路口.gd")
const Riding := preload("res://脚本/骑行造型.gd")
const Fall := preload("res://脚本/跌倒.gd")
const STROLL := 1.75          # 行人走在路灯（离路沿 1 米）和行道树（2.6 米）中间
const LOCAL_RANGE := 145.0   # 新出门的街邻离玩家最多多远
const SOLID_RANGE := 70.0      # 这么近的街车才开碰撞
var hulls: Array[Actor] = []   # 玩家能开的车在车流里的替身，停在路上时街车和行人都看得见
var _hull_cells: Array[Vector2i] = []
var _hulls_indexed := false
var _sidewalk_cars := {}  # 每格可能挡住人行道的自驾车，保持原来的避让顺序
var parked := 0                # 这一帧用了几个替身
var _boxes := {}               # 同款车共用一个碰撞盒
var neighborhood := preload("res://脚本/街坊.gd").new()
var buses := preload("res://脚本/公交.gd").new()   # 真实线路的公交车和站台
var net: Network
# 路网不动，方向按有向边存，长度由往返两条边共用。
var _directions := PackedVector2Array()
var _lengths := PackedFloat32Array()
var world: Travel
var levels: PackedVector2Array = Network.DATA.get_meta("levels")
var kinds: PackedByteArray = Network.DATA.get_meta("kinds")
var people: Array[Actor] = []
var cars: Array[Actor] = []
var guests: Array[Actor] = []  # 别处开着的车（上学路.gd 的通学车），街车照样避让
var riders: Array[Actor] = []  # 骑自行车、电动车的，走最右边的自行车道
var marshals: Array[Actor] = []  # 站在车道上的交警和司机的替身，街车看见了会停，由 路上急事.gd 摆
var louds: Array[Actor] = []   # 正拉着警笛的车，前头的车要让道
var cross := Junctions.new()
var _cells := {}   # 每帧把看得见的车按 24 米一格分好，免得两两相比
var timer := 0.0
var last := Vector2.INF
var rng := RandomNumberGenerator.new()
var builder := preload("res://脚本/地铁车厢.gd").new()

func _exit_tree() -> void:
	for h in hulls+marshals: h.free()
	hulls.clear()
	marshals.clear()
	builder.free()

func rush() -> bool:
	var hour := world.day_night.hour
	return world.in_city and ((hour >= 7 and hour < 9) or (hour >= 17 and hour < 19))

## 边 e 尽头的直行灯：0 绿 1 黄 2 红，没有路口是 -1
func signal_phase(e: int) -> int:
	cross.learn(e>>1)
	if not cross.entries.has(e): return -1
	var q: Dictionary = cross.entries[e]
	return cross.light(q.j,q.arm.group)[0]

# 出租车使用独立有向图，避免改动支持步行的地图导航。
var driving_graph: AStar2D

func _build_driving() -> void:
	if not driving_graph:
		driving_graph = AStar2D.new()
		driving_graph.reserve_space(net.points.size())
		for i in net.widths.size():
			if net.widths[i]<5.5: continue
			var start := net.edges[2*i]
			var end := net.edges[2*i+1]
			if not driving_graph.has_point(start): driving_graph.add_point(start,net.points[start])
			if not driving_graph.has_point(end): driving_graph.add_point(end,net.points[end])
			driving_graph.connect_points(start,end,not (kinds[i]&8))

## 从有向边 a 开到有向边 b 经过的边，头尾都算上；开不到就是空的。onward：同一条边上 b 的位置在前头
func drive_chain(a: int, b: int, onward: bool) -> PackedInt32Array:
	if a==b and onward: return [a]
	_build_driving()
	var r := PackedInt32Array([a])
	var ids := driving_graph.get_id_path(net.edges[a^1],net.edges[b])
	if ids.is_empty(): return []
	for i in ids.size()-1:
		var e := first[ids[i]]
		while e>=0 and (net.edges[e^1]!=ids[i+1] or not _allowed(e,false)): e = following[e]
		if e<0: return []
		r.append(e)
	r.append(b)
	return r

func taxi_path(a: Vector2, b: Vector2) -> PackedVector3Array:
	_build_driving()
	var from := driving_graph.get_closest_point(a)
	var to := driving_graph.get_closest_point(b)
	var path := PackedVector3Array()
	if net.points[from].distance_to(a)>500 or net.points[to].distance_to(b)>500: return path
	var ids := driving_graph.get_id_path(from,to)
	for i in ids.size()-1:
		var e := first[ids[i]]
		while e>=0 and (net.edges[e^1]!=ids[i+1] or not _allowed(e,false)): e = following[e]
		if e<0: return []
		var lane := _lane(e,false)
		var p := net.points[ids[i]]+lane
		var q := net.points[ids[i+1]]+lane
		path.append(Vector3(p.x,levels[e>>1][e%2]+0.12,p.y))
		if i==ids.size()-2:
			path.append(Vector3(q.x,levels[e>>1][1-e%2]+0.12,q.y))
	return path

# 乘客车辆和周围的街车共用同一套信号。只检查同层同向、尚未越过的停车线。
func stop_distance(at: Vector3, forward: Vector3, half_length: float) -> float:
	var d := Vector2(forward.x,forward.z).normalized()
	var p := Vector2(at.x,at.z)
	var gap := INF
	for q: Dictionary in cross.entries.values():
		var arm: Junctions.Arm = q.arm
		var j: Junctions.Junction = q.j
		if d.dot(-arm.axis)<0.84 or absf(at.y-j.y)>3 or p.distance_squared_to(j.center)>14400: continue
		if cross.light(j,arm.group)[0]==0: continue
		var left := (p-j.center).dot(arm.axis)-arm.stop-half_length
		if left<-1 or absf((p-j.center).dot(arm.right)-cross._side(j,arm,q.road,arm.stop))>q.road.half: continue
		gap = minf(gap,maxf(0,left-0.4))
	return gap

# 有向边编号也是起点在 edges 里的下标。链表避免给每个路口分配数组。
var first := PackedInt32Array()
var following := PackedInt32Array()
var streets := preload("res://脚本/街道设施.gd").new()

const NEAR := 25.0          # 物理步走得快时，这么近的人和车才每步都算
const SHADE_RANGE := 60.0  # 行人、骑手多近才投影子

class Actor extends MeshInstance3D:
	var taxi := false
	## car、van、bus、rider；行人为空。half 是半个车长，跟车和停线都按它算。
	var kind := ""
	var half := 2.1
	var wide := 0.93
	var radius := 0.33
	## 从左数第几条机动车道；骑车的用 slot 记偏左还是偏右
	var lane := 0
	var slot := 0.0
	## 过路口：plan 是打算走的弯道，turn 是正在走的弯道，turn_at 是走了多远
	var plan := {}
	var turn := {}
	var turn_at := 0.0
	var waited := 0.0
	var nap := 0.0  # 停稳以后隔一小会儿再看一次路况
	var sit := 0.0
	## 行人绕路口：剩下的路点、正在过的斑马线、走完后接着走的边
	var trek := []
	var trek_out := []
	var trek_j: Junctions.Junction
	var over: Junctions.Arm
	## 结伴的行人跟着 lead 走，自己不找路。
	var neighbor: Neighbor
	var lead: Actor
	var tuck := 0.0       # 跟在同伴身后几成，0 是并排
	var paired := false   # 带着同伴，往旁边让半个身位，两人都不蹭树和灯
	## 行人偶尔停下看手机，剩余秒数。
	var rest := 0.0
	var cooldown := 0.0
	var umbrella: MeshInstance3D
	var foot := false
	## 街车、骑手的碰撞体；行人的在 neighbor 上
	var shell: Shell
	var fall: Fall
	var ground := 0.0     # 倒下时脚底的高度
	var spot := Vector3.ZERO   # 骑手扶车回到哪
	var held_up := false  # 出了事故、抛了锚，停在路上不走，由 路上急事.gd 管
	var loud := false     # 拉着警笛
	var skirt := false    # 正从事故车旁边绕，慢慢斜着并出去
	var shy := 0.0        # 给警笛让路，往边上靠了几成
	var slid := Vector3.ZERO
	var regain := 0.0
	var regain_way := Vector3.ZERO
	var style := ""       # 车型，机动车才有
	var coat := Color.WHITE
	var trim := Color(0,0,0,0)
	var plate := 0.0
	var hail := 0.0       # 有人招手，停着等他几秒
	var stun := 0.0       # 被撞以后停着不走的秒数；行人是等同伴爬起来
	var jolt := 0.0
	var wreck: Wreck
	var jolt_way := Vector2.ZERO
	var dodge := 0.0      # 为了绕开停着的车往旁边让多少
	var bail := false     # 刚从车上下来，横穿到人行道去
	var drove := false    # 是开车来的，不照街坊的作息管
	var clear := -INF     # 先往车尾退到这儿再横穿，不从车里穿过去，也不挡在车头前
	var astray := false   # 刚爬起来，离原来的路线还远
	var edge := 0
	var along := 0.0
	var speed := 0.0
	var pace := 1.0
	var phase := 0.0
	var drop := 0.0
	var stride := -1.0  # 等待底模读取的步幅，负值表示没有新动作
	var offset := Vector2.ZERO
	var limbs: Array[MeshInstance3D] = []
	var view: Node3D      # 人群底模，照着手脚画出来的人
	var glow := -1.0      # 车灯现在多亮
	var lamps := 0        # 亮着哪些信号灯：1 刹车，2 左转，4 右转
	var was := 0.0        # 上一次的车速，看是不是在减速
	var press := 0        # 刹车灯至少亮到什么时候（毫秒），免得一闪一闪
	var shaded := true    # 手脚衣帽几十件都投影子很费，走远了就不投

	func shade(on: bool) -> void:
		if on==shaded: return
		shaded = on
		for m: Node in [self]+find_children("*","MeshInstance3D",true,false):
			m.cast_shadow = SHADOW_CASTING_SETTING_ON if on else SHADOW_CASTING_SETTING_OFF

	func leave_crossing() -> void:
		if over: over.walkers.erase(self)
		over = null
		trek = []

	## 画面里看不见，手脚不用摆
	func unseen() -> bool:
		if not Pace.thrifty: return false
		if not view: view = get_node_or_null("人群底模")
		return view and view.away

	func walk(distance: float) -> void:
		phase += distance*4.8
		if unseen():
			stride = -1
			drop = 0
			return
		# 碰撞、结伴和跌倒每步都需要身高。腿和胳膊只在骨架读取时算一次。
		stride = minf(speed,1)
		drop = Models.walk_drop(phase,stride)
		position.y -= drop

	func pose_walk() -> void:
		if stride<0 or fall: return
		var dip := Models.walk_cycle(limbs,phase,stride)
		stride = -1
		for i in [1,3]: limbs[i].position.y += dip
		if rest>0 or lead and lead.rest>0: limbs[2].rotation.x = 1.25
		if umbrella.visible: limbs[0].rotation.x = .52

	func stand() -> void:
		if not fall: return
		fall = null
		if foot: view.position = Vector3.ZERO
		elif view:
			view.crash = Callable()
			view.transform = Transform3D.IDENTITY
			if view.actor: view.act()
		rotation.x = 0
		rotation.z = 0
		if neighbor: neighbor._visibility()

class Shell extends StaticBody3D:
	var struck: Callable
	func bumped(v: Vector3, normal: Vector3) -> float:
		return struck.call(v,normal)

## 汽车的碰撞体，走近了能招手、借车
class CarShell extends Shell:
	func vehicle_hit(source: DriveVehicle,v: Vector3,n: Vector3,point: Vector3) -> float:
		return flow._impact(actor,source,v,n,point)
	var actor: Actor
	var flow
	func prompt() -> String: return "" if actor.held_up or actor.wreck else "招手让%s停一下" % flow.called(actor) if actor.speed>0.4 or not actor.turn.is_empty() else "跟司机借这辆%s开" % flow.called(actor)
	func use() -> void: flow.ask(actor)

func setup_network(network: Network) -> void:
	net = network
	cross.setup(self)
	first.resize(net.points.size())
	first.fill(-1)
	following.resize(net.edges.size())
	_directions.resize(net.edges.size())
	_lengths.resize(net.widths.size())
	for e in net.edges.size():
		var id := net.edges[e]
		if e%2 == 0:
			var delta := net.points[net.edges[e^1]]-net.points[id]
			_lengths[e>>1] = delta.length()
			_directions[e] = delta.normalized()
			_directions[e^1] = -_directions[e]
		following[e] = first[id]
		first[id] = e

func setup(travel: Travel, network: Network, gates: Dictionary) -> void:
	world = travel
	name = "街上"
	world.add_child(self)
	setup_network(network)
	streets.setup(self,gates)
	buses.setup(self)
	neighborhood.setup(world,self)
	# 前三辆保持轿车，测试要用；后面按固定种子打散，少车时也不会全是一种。
	var row := []
	for i in 42: row.append(["轿车","出租","越野","轿车","两厢","出租","越野"][i%7])
	for i in 7: row.append(["面包","货车"][i%2])
	for i in 4: row.append(["轿车","越野","两厢","面包"][i])
	var shuffle := RandomNumberGenerator.new()
	shuffle.seed = 9071
	for i in range(row.size()-1,3,-1):
		var j := shuffle.randi_range(3,i)
		var t: String = row[i]
		row[i] = row[j]
		row[j] = t
	row[1] = "出租"
	for i in row.size(): _pool(_vehicle(row[i],i),cars)
	for i in 34: _pool(_rider(i),riders)
	_walkers()

const PAINTS := ["e9eae6","20242b","8d949b","e9eae6","2c4a78","9c2f33","c9ccce","4d5a52","6b4a35","dfe2e4"]
func _vehicle(style: String, i: int) -> Actor:
	var car := Actor.new()
	car.taxi = style=="出租"
	car.kind = {"出租":"taxi","面包":"van","货车":"van"}.get(style,"car")
	var model := Models.Vehicle.model(style)
	car.mesh = model.mesh
	car.half = model.half
	car.wide = model.wide
	car.radius = model.r
	var paint := Color(PAINTS[(i*7+i/10)%PAINTS.size()])
	if car.taxi: paint = Color("f2b23c") if i%3 else Color("2f8f86")
	car.style = style
	car.coat = paint
	car.plate = float(i*29+7)
	if car.taxi: car.trim = Color("2f8f86") if i%3 else Color("e4e6e2")   # 双色车身
	car.set_instance_shader_parameter("coat",paint)
	car.set_instance_shader_parameter("plate",car.plate)
	car.set_instance_shader_parameter("crew",2.0 if i%3==1 and not car.taxi else 1.0)   # 有的副驾也坐着人
	preload("res://脚本/影子替身.gd").attach(car)
	if car.taxi:
		car.set_instance_shader_parameter("trim",car.trim)
		var dome := MeshInstance3D.new()
		dome.mesh = Models.Vehicle.taxi_sign()
		dome.position = Vector3(0,model.roof,0.12)
		dome.visibility_range_end = 160
		car.add_child(dome)
		for back: bool in [false,true]:
			var word := builder.sign_text(car,Vector3(0,model.roof+0.075,0.12+(0.082 if back else -0.082)),"出租",0.0016,not back)
			word.font = preload("res://资源/字体.tres")
			word.modulate = Color("16211f")
			word.visibility_range_end = 60
	if model.has("glass"):
		var blades := preload("res://脚本/雨刷.gd").new()
		car.add_child(blades)
		blades.fit(model.glass[0],model.glass[1],Vector3.RIGHT)
	return car

func _rider(i: int) -> Actor:
	var a := Actor.new()
	a.kind = "rider"
	a.half = 0.95
	a.wide = 0.36
	a.slot = [-0.45,0.45,0.0][i%3]
	a.limbs = Riding.assemble(a,i)
	a.view = a.get_node("人群底模")
	a.radius = Riding.wheel_radius(a.limbs)
	return a

# 外套、裤子、发型和背包各不相同，下雨时各撑各的伞。
func _walkers() -> void:
	var coats := ["d8d8ce","384b68","963936","5c736d","aaaeb3","34323b","c9894a","6d4f7c","2f6f8f","b8a07a","8c2f3f","476b3a","e0c9a6","1f2c3a"]
	var pants := [Models.DARK,Color("3a4a63"),Color("5a4a3c"),Color("26221f"),Color("6b6f75")]
	for v in Neighbor.ROLES.size()*3:
		var coat := Color(coats[v%coats.size()])
		var role: String = Neighbor.ROLES[v%Neighbor.ROLES.size()]
		if role=="护士": coat = Color("b0dedb")
		looks.append([Models.walker(coat.lightened(.08),v%3==1,role,pants[v%pants.size()],v+1),Models.umbrella(Color(coats[(v+5)%coats.size()]))])
	for i in 52:
		var walker := Actor.new()
		walker.foot = true
		walker.half = 0.3
		walker.visibility_range_end = 120
		walker.limbs = Models.pedestrian(walker,looks[0][0],120)
		walker.view = walker.get_node("人群底模")
		walker.view.prepare_pose = walker.pose_walk
		walker.umbrella = MeshInstance3D.new()
		walker.umbrella.visibility_range_end = 120
		walker.add_child(walker.umbrella)
		walker.neighbor = Neighbor.new()
		walker.add_child(walker.neighbor)
		_pool(walker,people)
		# 入池隐藏后再同步碰撞，避免未出场的行人在西院田地的世界原点挡住准星。
		walker.neighbor.setup(world)

func _dress(a: Actor, id: String, person_seed: int, action: String) -> void:
	a.stand()
	a.stride = -1
	a.stun = 0
	a.astray = false
	a.bail = false
	a.drove = false
	a.paired = false
	a.tuck = 0
	var n := a.neighbor
	n.assign(id,person_seed,action)
	var role := person_seed%Neighbor.ROLES.size()
	var index := role+n.variant*Neighbor.ROLES.size()
	var look: Array = looks[index]
	var parts: Dictionary = look[0].duplicate()
	a.umbrella.mesh = look[1]
	a.scale = Vector3.ONE*([.69,.86,.92,.95,.96,.87,.95,.93,.94,.92][role]+.01*(int(person_seed/29.0)%10))
	a.pace = (.72 if role==5 else 1.42 if action=="夜跑" else .9)+n.variant*.09
	if role <= 2 and not parts.male:
		parts.style = "双马尾" if (person_seed >> 14)&1 else "长直发"
	parts.seed = person_seed
	var view := a.get_node("人群底模") as Models.Crowd
	view.umbrella = a.umbrella
	view.change(parts)

# 跨区时只恢复附近正在出门的住户，模型池换人不影响姓名、衣着和交情。
func _locals(near: Array[int], center: Vector2, initial: bool, cap: int) -> void:
	var day := world.day_night
	var jumped := last_date != day.date or absf(last_hour-day.hour)>.25
	last_date = day.date
	last_hour = day.hour
	var school := Neighbor.Story.school_day(day.date)
	var weekend := posmod(day.date+3,7)>=5
	var present := {}
	var free: Array[Actor] = []
	for a in people:
		if jumped: a.hide()
		if a.visible and not a.lead:
			var n := a.neighbor
			if not a.drove and Neighbor.outing(n.person_seed,day.hour,school,weekend)!=n.activity: a.hide()
			else: present[n.identity] = true
		if not a.visible: free.append(a)
	if present.size()>=cap: return
	var choices := []
	for road in near:
		var e := road*2
		if not _allowed(e,true): continue
		var length := _lengths[e>>1]
		if length<4: continue
		# 先看整段路。两侧人行道离中线至多半个路宽加 STROLL，够不到的路不用逐户查作息。
		var reach := LOCAL_RANGE+net.widths[road]*0.5+STROLL+0.05
		var closest := Geometry2D.get_closest_point_to_segment(center,_start(e),_start(e+1))
		if closest.distance_squared_to(center)>reach*reach: continue
		for slot in 16:
			var person_seed := absi(hash(road*16+slot))
			var action := Neighbor.outing(person_seed,day.hour,school,weekend)
			if action.is_empty(): continue
			var side := (person_seed>>8)&1
			if action in ["放学","下班","下夜班","收摊回家"]: side ^= 1
			var edge := e+side
			var along := length*fposmod(person_seed*.000173+day.hour*60/length,1)
			if not _walkable(edge,along): continue
			var pos := _start(edge)+_direction(edge)*along+_lane(edge,true)
			var dist := pos.distance_to(center)
			if dist<(10 if initial or jumped else 65) or dist>LOCAL_RANGE: continue
			var id := "街邻%d_%d" % [road,slot]
			if present.has(id): continue
			choices.append([dist,id,person_seed,action,edge,along,pos])
	choices.sort_custom(func(a,b): return a[0]<b[0])
	for choice in choices:
		if free.is_empty() or present.size()>=cap: break
		var clear := true
		for other in people:
			if other.visible and choice[6].distance_squared_to(Vector2(other.position.x,other.position.z))<36:
				clear = false
				break
		if not clear: continue
		var a: Actor = free.pop_front()
		if a.visible: continue
		_dress(a,choice[1],choice[2],choice[3])
		a.edge = choice[4]
		a.along = choice[5]
		a.lead = null
		a.rest = 0
		a.leave_crossing()
		a.offset = _lane(a.edge,true)
		a.speed = _cruise(a)
		_place(a,0)
		a.show()
		present[choice[1]] = true
		if choice[2]%7==0: _pair(a,people,cap)

## 公交车也是一个 Actor，别的车照着它跟车、让行；怎么开由 公交.gd 管
func new_actor() -> Actor: return Actor.new()

# ───────── 借路上的车开 ─────────
const Drivable := preload("res://脚本/街车驾驶.gd")
const LEND := 4            # 最多同时借出去几辆，再借就把最远那辆收回去
var lent: Array[DriveVehicle] = []
var _tidy := 0.0

func called(a: Actor) -> String:
	return {"出租":"出租车","越野":"越野车","两厢":"小车","面包":"面包车"}.get(a.style,a.style)

## 对着街车按 E：开着的先招手叫停，停住的就跟司机借来开
func ask(a: Actor) -> void:
	var p := world.player
	if a.held_up or a.wreck: return
	if not p.can_drive:
		p.notice.emit("还没到能开车的年纪，可以按 O 坐车")
		return
	a.hail = 14.0
	ResourceLoader.load_threaded_request("res://物件/车内_%s.scn" % a.style)   # 趁车还在停，先把内饰读进来
	if a.speed>0.4 or not a.turn.is_empty():
		p.notice.emit("你招了招手，司机看见了，正在停车")
		return
	lend(a)

## 街车换成能开的那辆，司机开门下车走上人行道，车留给玩家
func lend(a: Actor) -> DriveVehicle:
	var at := Transform3D(Basis(Vector3.UP,a.global_rotation.y+PI/2),a.global_position)
	var crew: float = a.get_instance_shader_parameter("crew")
	var e := a.edge
	var car: DriveVehicle = Drivable.of(a.style,a.coat,a.trim,a.plate)
	car.name = "借来的"+a.style
	_drop(a)
	a.hail = 0.0
	a.shell.collision_layer = 0
	(world.city if world.in_city else world.wild).add_child(car,true)
	car.global_transform = at
	car.initial_transform = car.transform
	car.reset_physics_interpolation()
	car.set_terrain.callv(world.terrain)
	for q in lent.filter(func(v): return not is_instance_valid(v)): lent.erase(q)
	lent.append(car)
	car.set_meta("空着",0.0)
	while lent.size()>LEND:
		var far: DriveVehicle = null
		for v in lent:
			if v.rider or v==car: continue
			if not far or v.global_position.distance_squared_to(world.player.global_position)>far.global_position.distance_squared_to(world.player.global_position): far = v
		if not far: break
		lent.erase(far)
		far.queue_free()
	# 司机从左门出来；副驾有人也跟着下
	for side: float in ([-1.0,1.0] if crew>1.5 else [-1.0]):
		if car.doors.has(side): car.doors[side].swing(6.0 if side<0 else 1.6)
		var man := alight(car.to_global(Vector3(-Models.Vehicle.STYLES[car.style].seats[0]-0.2,0,side*(car._shape.shape.size.z/2+0.45)))+world.origin(),e,true)
		if man and side<0: man.clear = maxf(0.6,man.along-Models.Vehicle.STYLES[car.style].half-0.9+Models.Vehicle.STYLES[car.style].seats[0])
	world.notice.emit("司机下来了，把%s借给你开。用完停在路边就行" % called(a))
	return car

# 借来的车丢下走远了，司机自己来开走
func _reclaim(dt: float) -> void:
	_tidy -= dt
	if _tidy>0: return
	_tidy = 1.0
	for v in lent.duplicate():
		if not is_instance_valid(v):
			lent.erase(v)
			continue
		var idle: float = v.get_meta("空着")+1.0 if not v.rider else 0.0
		v.set_meta("空着",idle)
		if idle>25 and v.global_position.distance_to(world.player.global_position)>90:
			lent.erase(v)
			v.queue_free()

## 有人从公交后门、车门下来：借一个闲着的行人，从 at 走上人行道
func alight(at: Vector3, e: int, driver := false) -> Actor:
	if e<0 or not _allowed(e,true): return null
	var day := world.day_night
	for a in people:
		if a.visible or a.lead: continue
		for again in 30:
			var person_seed := rng.randi()&0x7fffffff
			var action := Neighbor.outing(person_seed,day.hour,Neighbor.Story.school_day(day.date),posmod(day.date+3,7)>=5)
			if driver:   # 开车的得是大人
				if not Neighbor.ROLES[person_seed%Neighbor.ROLES.size()] in ["上班族","店员","街坊"]: continue
				if action.is_empty(): action = "办事"
			if action.is_empty(): continue
			_dress(a,"乘客%d"%person_seed,person_seed,action)
			a.leave_crossing()
			a.edge = e
			var v := Vector2(at.x,at.z)-_start(e)
			a.along = clampf(v.dot(_direction(e)),0,_lengths[e>>1])
			a.offset = v-_direction(e)*a.along
			a.rest = 0
			a.lead = null
			a.bail = driver
			a.drove = driver
			a.clear = INF
			a.speed = 0.6
			_place(a,0.001)
			a.show()
			return a
		return null
	return null

func _pool(actor: Actor, pool: Array[Actor]) -> void:
	actor.hide()
	actor.pace = rng.randf_range(0.86,1.13)
	if actor.foot: actor.neighbor.struck = _bumped.bind(actor)
	else: _shell(actor)
	add_child(actor)
	pool.append(actor)

func _shell(a: Actor) -> void:
	var high := 1.65 if a.kind=="rider" else a.mesh.get_aabb().end.y
	var extent := Vector3(a.wide*2,high-0.05,a.half*2)
	if not _boxes.has(extent):
		_boxes[extent] = BoxShape3D.new()
		_boxes[extent].size = extent
	var shape := CollisionShape3D.new()
	shape.shape = _boxes[extent]
	shape.position.y = 0.05+extent.y/2
	if a.style:
		var own := CarShell.new()
		own.actor = a
		own.flow = self
		a.shell = own
	else: a.shell = Shell.new()
	a.shell.struck = _bumped.bind(a)
	a.shell.collision_layer = 0
	a.shell.collision_mask = 0
	a.shell.add_to_group(DriveVehicle.MOVING)
	a.shell.top_level = true  # 自己摆位置，远处的车就不用每帧搬动碰撞体
	a.shell.add_child(shape)
	a.add_child(a.shell)

# 只给脱离车道的车建刚体。普通车仍使用共享的静态碰撞盒。
const FallDamage := preload("res://脚本/街车落地.gd")
const PASSENGER_CARS := ["轿车","越野","两厢","面包"]

class Wreck extends RigidBody3D:
	var shell: CarShell

	func vehicle_hit(car: DriveVehicle,v: Vector3,n: Vector3,point: Vector3) -> float:
		return shell.vehicle_hit(car,v,n,point)

	var damage: FallDamage
	var landing := 0.0

	# 刚体求解后速度已反向。保留上一帧入射速度，只认承托车身的静态地面。
	func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
		for i in state.get_contact_count():
			var normal := state.get_contact_local_normal(i)
			var surface := state.get_contact_collider_object(i)
			if surface and surface.has_method("strike_prop") and -incoming.dot(normal)>2.5:
				prop_hits.append([surface,state.get_contact_collider_shape(i),incoming,global_position,normal])
			if incoming.y<=-2 and normal.y>=.6 and surface is StaticBody3D and not surface is Shell:
				landing = maxf(landing,-incoming.y)

	var elapsed := 0.0
	var rest := 0.0
	var force := 0.0
	var source: DriveVehicle
	var incoming := Vector3.ZERO
	var contacts: Array[CarShell] = []
	var prop_hits := []

	func record(other: Node) -> void:
		if other is CarShell: contacts.append(other)

func _impact(a: Actor,source: DriveVehicle,v: Vector3,n: Vector3,point: Vector3) -> float:
	var body := a.wreck
	var velocity := body.linear_velocity if body else -a.basis.z*a.speed
	var hit := -(v-velocity).dot(n)
	var blade := source.model=="楔形铲车" and source.speed>0 and -source.global_basis.x.dot(n)>.55
	var ramp := blade and source.speed>5
	var mass := source.tonnes()
	if body:
		if not blade: return 0.0
		if body.source or hit<=0: return 1.0
		body.freeze = false
		body.sleeping = false
		body.rest = 0
		if not ramp or hit<6:
			body.apply_central_impulse(-n*hit*body.mass*mass/(mass+_mass(a)))
			return .97
	elif a.held_up or mass<1 or hit<(6.0 if ramp else 10.0 if mass>4 else 17.0):
		return _bumped(v,n,a)
	var share := mass/(mass+_mass(a))
	var impulse := minf(38,hit*share)
	var sideways := clampf((point-a.global_position).cross(-n).y,-1,1)
	var lift := minf(13,impulse*(.5 if ramp else .29 if mass>4 else .16))
	var launch := velocity-n*impulse*(.52 if ramp else 1.08)
	launch.y = lift
	var axis := Vector3.UP.cross(-n)
	var spin := axis*minf(5.5,lift*.46)+Vector3.UP*sideways*3.4-n*lift*.27
	if body:
		# 复用原刚体和车损，避免重复创建追尾事件。
		body.linear_velocity = launch
		body.incoming = launch
		body.angular_velocity = spin
		body.elapsed = 0
		body.source = source
		body.add_collision_exception_with(source)
	else:
		_throw(a,launch,spin,source if ramp else null,hit)
	var loss := hit*(1-share)*(.52 if ramp else 1.08)
	source.recoil(n,loss,point)
	world.notice.emit("掀翻了前车！" if ramp else "撞上前面的车了！")
	return clampf(1-loss/maxf(1,v.length()),.06,.97)

func _mass(a: Actor) -> float:
	return {"货车":7.5,"越野":2.3,"面包":2.3,"两厢":1.2}.get(a.style,1.5)

func _throw(a: Actor,v: Vector3,spin: Vector3,source: DriveVehicle,hit: float) -> void:
	_stop_turn(a)
	a.leave_crossing()
	a.plan = {}
	a.speed = 0
	a.jolt = 0
	a.hail = 0
	a.shell.collision_layer = 0
	var body := Wreck.new()
	body.shell = a.shell
	a.wreck = body
	body.source = source
	body.force = hit
	body.mass = _mass(a)*1000
	body.collision_layer = DriveVehicle.CROWD_MASK
	body.collision_mask = 1 | DriveVehicle.CROWD_MASK
	body.continuous_cd = true
	body.contact_monitor = true
	body.max_contacts_reported = 12
	body.body_entered.connect(body.record)
	body.physics_material_override = PhysicsMaterial.new()
	body.physics_material_override.bounce = .24
	body.physics_material_override.friction = .65
	var shape := a.shell.get_child(0).duplicate() as CollisionShape3D
	body.add_child(shape)
	body.transform = a.transform
	body.linear_velocity = v
	body.incoming = v
	body.angular_velocity = spin
	add_child(body)
	if source: body.add_collision_exception_with(source)
	a.lamps = 6
	a.set_instance_shader_parameter("signal",6.0)

func _damage_car(a: Actor, level: int) -> void:
	var body := a.wreck
	if not body.damage:
		body.damage = FallDamage.new()
		body.add_child(body.damage)
		body.damage.attach(a)
	body.damage.raise_stage(a,level)

## 近处街车受到向外的冲量；连锁起火只传播两轮，给车流留出缓冲距离。
func _shock(a: Actor) -> void:
	var depth := a.wreck.damage.generation
	for b in cars:
		if b == a or not b.visible or b.held_up or not b.shell: continue
		var delta := b.position-a.position
		var distance := delta.length()
		if distance >= 9 or absf(delta.y)>3: continue
		if b.wreck and b.wreck.damage and b.wreck.damage.stage >= 4: continue
		var force := (9-distance)*1.6/_mass(b)
		var kick := (Vector3(delta.x,0,delta.z).normalized()+Vector3.UP*.54)*force
		if not b.wreck:
			_throw(b,-b.basis.z*b.speed+kick,Vector3.UP.cross(kick)*.32,null,0)
		else:
			b.wreck.apply_central_impulse(kick*b.wreck.mass)
		if b.style not in PASSENGER_CARS: continue
		var ignite := distance<5.5 and depth<2
		_damage_car(b,3 if ignite else 2 if distance<7 else 1)
		var fx := b.wreck.damage
		if ignite and fx.age == 0:
			fx.generation = depth+1
			fx.age = FallDamage.FUSE-1.6

func _wreck_step(a: Actor,dt: float,player: Vector3) -> void:
	var body := a.wreck
	body.elapsed += dt
	a.transform = body.transform
	if not a.held_up and (not a.visible or a.position.distance_squared_to(player)>120*120):
		_drop(a)
		return
	if body.landing > 0 and a.style in PASSENGER_CARS:
		var speed := body.landing
		body.landing = 0
		_damage_car(a,4 if speed>=11 else 3 if speed>=7.5 else 2 if speed>=4.5 else 1)
	if body.damage and body.damage.step(a,dt): _shock(a)
	if is_instance_valid(body.source) and body.elapsed>.65:
		body.remove_collision_exception_with(body.source)
		body.source = null
	if a.held_up and body.freeze: return
	# 回调中物理空间上锁，下一物理帧再把动量传给新撞到的街车。
	for hit in body.prop_hits:
		if not is_instance_valid(hit[0]) or not hit[0].is_inside_tree(): continue
		var travel: Vector3 = hit[2]
		travel.y = 0
		if travel.length_squared()>6.25:
			hit[0].strike_prop(hit[1],travel,hit[4],body.mass/1000.0,hit[3])
	body.prop_hits.clear()
	for shell in body.contacts:
		var b := shell.actor
		if not b.visible or b.held_up or b.wreck: continue
		var dir := (b.position-a.position).normalized()
		var impact := (body.incoming+b.basis.z*b.speed).dot(dir)
		if impact<4: continue
		var kick := minf(25,impact*body.mass/(body.mass+_mass(b)*1000))
		_throw(b,-b.basis.z*b.speed+dir*kick+Vector3.UP*kick*.23,Vector3.UP.cross(dir)*kick*.3,null,0)
		body.linear_velocity = body.incoming-dir*(impact-kick)
	body.contacts.clear()
	body.incoming = body.linear_velocity
	if body.sleeping or (body.linear_velocity.length_squared()<.16 and body.angular_velocity.length_squared()<.16):
		body.rest += dt
	else: body.rest = 0
	if body.rest>.35 and body.force>0:
		crashed.emit(a,body.force)
		body.force = 0
	if body.rest>.35 and a.held_up: body.freeze = true
	if body.rest>9 and not a.held_up:
		var cam := get_viewport().get_camera_3d()
		if a.position.distance_to(player)>45 or (cam and not cam.is_position_in_frustum(a.global_position)):
			_drop(a)

# 低速剐蹭、行人和骑手沿用原来的碰撞处理。
func _bumped(v: Vector3, normal: Vector3, a: Actor) -> float:
	if a.fall: return 1.0
	v.y = 0
	if not a.foot and a.kind!="rider":
		var ahead := -a.basis.z.normalized()
		var hit := maxf(0,-(v-ahead*a.speed).dot(normal))
		if hit<Fall.SOFT or a.jolt>0.6: return 0.0
		if a.held_up:
			a.jolt = 0.6
			return 0.0
		a.speed = clampf(v.dot(ahead)*0.5,0,5)
		a.stun = 3.0
		a.waited = 0
		a.jolt = 1.0
		a.jolt_way = Vector2(v.dot(ahead),v.dot(a.basis.x.normalized())).normalized()*minf(hit/8,1)
		world.notice.emit("撞上前面的车了！")
		crashed.emit(a,hit)
		return 0.0
	if v.length()<Fall.SOFT: return 0.0
	a.position.y += a.drop
	a.drop = 0
	a.stride = -1
	a.ground = a.position.y
	a.spot = a.position
	a.regain = 0
	a.regain_way = Vector3.ZERO
	a.speed = 0
	a.fall = Fall.new(v,a.rotation.y,get_world_3d().direct_space_state,a.global_position)
	if a.foot:
		a.neighbor.collision_layer = 0
		if a.lead: a.lead.stun = Fall.DOWN+a.fall.lying+Fall.RISE
		world.notice.emit("撞倒了%s！快慢下来，等人起来再走" % a.neighbor.title)
		return 0.8
	a.shell.collision_layer = 0
	world.notice.emit("撞倒了骑车的人！快慢下来")
	return 0.65

func _tumble(a: Actor, dt: float) -> void:
	var f := a.fall
	var out := escape(a.position,f)
	if not a.foot and out==Vector3.ZERO and f.risen()==0: out = _regain(a)
	a.position += f.step(dt,out)
	a.speed = 0
	if a.foot:
		a.rotation.y = lerp_angle(a.rotation.y,f.facing,1-exp(-dt*14))
		var offset := f.pose(a,a.limbs)
		a.position.y = a.ground
		a.view.position = Basis(Vector3.RIGHT,-a.rotation.x)*offset
	else:
		if not Riding.tumble(a,f): return
	if not f.done(): return
	a.stand()
	a.position.y = a.ground
	if not a.foot:
		a.along += a.regain
		return
	a.astray = true
	if a.lead or not a.trek.is_empty(): return
	var d := _direction(a.edge)
	var from := Vector2(a.position.x,a.position.z)-_start(a.edge)
	a.along = clampf(from.dot(d),0,_lengths[a.edge>>1])
	a.offset = from-d*a.along

# 骑手起身后从哪儿接着骑：滑到哪就在哪回到车道，但不越过停止线；转弯途中的回到原来的弯道上。
# 那儿停着车就返回往旁边挪的方向，先不起来。
func _regain(a: Actor) -> Vector3:
	if a.fall.t<Fall.DOWN+a.fall.lying-0.1: return Vector3.ZERO
	a.spot -= a.regain_way
	a.regain = 0
	if a.turn.is_empty():
		var q := cross.entry(a.edge,a.along)
		var end: float = q.along-a.half-0.4 if not q.is_empty() else _lengths[a.edge>>1]-1
		var d := _direction(a.edge)
		a.regain = clampf((a.position-a.spot).dot(Vector3(d.x,0,d.y)),0,maxf(0,end-a.along))
		a.regain_way = Vector3(d.x,0,d.y)*a.regain
	a.spot += a.regain_way
	return Vector3.UP*0.0001 if escape(a.spot,null)!=Vector3.ZERO else Vector3.ZERO

## 倒着的人是不是被停下的自驾车压着；压着就返回往车旁边挪的方向。f 为空只看脚下这一点
func escape(at: Vector3, f: Fall) -> Vector3:
	for i in parked:
		var h := hulls[i]
		if h.speed>4 or absf(h.position.y-at.y)>2: continue
		var x := h.basis.x
		var z := h.basis.z
		var middle := at-h.position
		if f: middle += f.along()*0.8
		var size := absf(f.along().dot(x))*0.9 if f else 0.4
		var length := absf(f.along().dot(z))*0.9 if f else 1.0
		if absf(middle.dot(x))<h.wide+size+0.2 and absf(middle.dot(z))<h.half+length+0.2:
			return x if middle.dot(x)>=0 else -x
	return Vector3.ZERO

# 同伴倒了，站住等一等。
func _halt(a: Actor, toward: Vector3) -> void:
	a.position.y += a.drop
	a.speed = 0
	a.walk(0)
	var v := toward-a.position
	a.rotation.y = lerp_angle(a.rotation.y,atan2(-v.x,-v.z),0.08)

func _shake(a: Actor, dt: float) -> void:
	a.jolt = maxf(0,a.jolt-dt*1.3)
	var k := 0.045*a.jolt*sin((1-a.jolt)*20)
	a.rotation.x = -k*a.jolt_way.x
	a.rotation.z = -k*a.jolt_way.y

# 停在路上或正开着的自驾车放进车流的格子里，街车照样跟车、让车、变道。
func _hulls(center: Vector3) -> void:
	# 九宫格里存的是替身引用，同格内移动只更新姿态和速度。
	if _cells.is_empty(): _hulls_indexed = false  # 事故撤场也会清空车流索引
	var changed := false
	parked = 0
	var origin := world.origin()
	for v: DriveVehicle in get_tree().get_nodes_in_group("自驾车"):
		if not v.collision_layer or not v.is_visible_in_tree(): continue
		var p := v.global_position+origin
		if p.distance_squared_to(center)>300*300: continue
		if parked==hulls.size():
			var fresh := Actor.new()
			fresh.edge = -1
			fresh.kind = "car"
			hulls.append(fresh)
		var h := hulls[parked]
		parked += 1
		h.loud = "siren" in v and v.siren
		var box: Vector3 = v._shape.shape.size
		h.half = box.x/2
		h.wide = box.z/2
		h.speed = maxf(0,v.speed)
		h.position = p
		h.rotation.y = v.global_rotation.y-PI/2
		if parked > _hull_cells.size() or _hull_cells[parked-1] != StreetIndex.cell(p): changed = true
	changed = changed or parked != _hull_cells.size()
	if not changed and _hulls_indexed: return
	if changed: _sidewalk_cars.clear()
	_near_cars.clear()
	for i in (_hull_cells.size() if _hulls_indexed else 0):
		var key := _hull_cells[i]
		_cells[key].erase(hulls[i])
		if _cells[key].is_empty(): _cells.erase(key)
	_hull_cells.clear()
	_hulls_indexed = true
	for i in parked:
		var key := StreetIndex.cell(hulls[i].position)
		_hull_cells.append(key)
		_cells.get_or_add(key,[]).append(hulls[i])
		if not changed: continue
		# _detour 只看 12 米内，一格 24 米，连同相邻八格就够了。
		for x in range(key.x-1,key.x+2):
			for z in range(key.y-1,key.y+2):
				_sidewalk_cars.get_or_add(Vector2i(x,z),[]).append(hulls[i])

# 人行道上停着车，从它旁边挤过去要偏开多少。
func _detour(a: Actor) -> float:
	var d := _direction(a.edge)
	var r := -d.orthogonal()
	var line := _start(a.edge)+d*a.along+r*_foot_shift(a.edge)
	var nearby = _sidewalk_cars.get(StreetIndex.cell(Vector3(line.x,0,line.y)))
	if not nearby: return 0.0
	for h: Actor in nearby:
		if absf(h.position.y-a.position.y)>2: continue
		var v := Vector2(h.position.x,h.position.z)-line
		if v.length_squared()>144: continue
		var f := Vector2(-h.basis.z.x,-h.basis.z.z)
		var along := absf(f.dot(d))
		var across := absf(f.dot(r))
		var reach := h.half*along+h.wide*across+0.4
		var ahead := v.dot(d)
		if ahead< -reach or ahead>reach+5: continue
		var need := h.half*across+h.wide*along+0.5
		var off := v.dot(r)
		if absf(off)>=need: continue
		# 选定一边就走到底，不然正对车尾时会左右摇摆
		var left := off>=0 if a.dodge==0 else a.dodge<0
		return off-need if left else off+need
	return 0.0

func nearby_taxi() -> Actor:
	for car in cars:
		if car.taxi and car.visible and not car.wreck and world.where().distance_to(car.position)<45: return car
	return null

func _start(e: int) -> Vector2:
	return net.points[net.edges[e]]

func _direction(e: int) -> Vector2:
	return _directions[e]

func _allowed(e: int, foot: bool) -> bool:
	var kind := kinds[e>>1]
	if foot: return (kind & 7) >= 2 and maxf(levels[e>>1].x,levels[e>>1].y) < 1.0
	return net.widths[e>>1] >= 5.5 and (e%2 == 0 or not (kind & 8))

func _lane(e: int, foot: bool) -> Vector2:
	if not foot: return right(e)*_lane_side(e,99)
	return right(e)*_foot_shift(e)

func _foot_shift(e: int) -> float:
	var w := net.widths[e>>1]
	var shift := w*0.5-0.45
	if streets.active.has(e): shift = w*0.5+STROLL
	elif streets.active.has(e^1): shift = -w*0.5-STROLL
	return shift

func right(e: int) -> Vector2:
	return -_direction(e).orthogonal()

var _lane_cache := {}
func _lanes(e: int) -> Array:
	if not _lane_cache.has(e): _lane_cache[e] = Junctions.lanes(net.widths[e>>1],kinds[e>>1]&8!=0,levels[e>>1][e%2])
	return _lane_cache[e]

var _verges := {}
## 巷子接到大路上时，网里的节点在大路中间；行人离它还有这么远就得拐上人行道
func _verge(e: int) -> float:
	if _verges.has(e): return _verges[e]
	var id := net.edges[e^1]
	var far := 0.0
	var k := first[id]
	while k>=0:
		if k!=(e^1) and net.widths[k>>1]>=5.5 and absf(_direction(k).dot(_direction(e)))<0.8: far = maxf(far,net.widths[k>>1]*0.5+1.35)
		k = following[k]
	var j := cross.at_node(id)
	if j and net.widths[e>>1]<5.5:
		for a in j.arms: far = maxf(far,a.start)
	_verges[e] = far
	return far

func _walkable(e: int, along: float) -> bool:
	return cross.usable(e,along,true) and along>=_verge(e^1) and along<=_lengths[e>>1]-_verge(e)

## 第 lane 条车道的中线离路中线多远，行驶方向右手为正
func _lane_side(e: int, lane: int) -> float:
	var q := _lanes(e)
	return q[2]+(clampi(lane,0,q[0]-1)+0.5)*q[1]

func _side(a: Actor, e: int) -> float:
	if a.kind != "rider": return _lane_side(e,a.lane)
	var w := net.widths[e>>1]
	if Junctions.bike_width(w,kinds[e>>1]&8!=0,levels[e>>1][e%2])>0: return w*0.5-1.25+a.slot
	return w*0.5-0.95+a.slot*0.4

# 骑手不上高架，大车不进窄路。
func _fits(a: Actor, e: int) -> bool:
	if not _allowed(e,a.foot): return false
	if a.kind == "rider": return maxf(levels[e>>1].x,levels[e>>1].y) < 1.0
	if a.kind == "bus": return net.widths[e>>1] >= 7
	return true

func _next(a: Actor) -> int:
	var node := net.edges[a.edge^1]
	var e := first[node]
	var best := -1
	var score := -0.65
	var forward := _direction(a.edge)
	while e >= 0:
		if e != (a.edge^1) and _fits(a,e) and absf(levels[e>>1][e%2]-levels[a.edge>>1][1-a.edge%2]) < 0.9:
			var value := forward.dot(_direction(e))+rng.randf_range(0,1.6 if not a.foot else 0.22)
			if value > score and not (a.foot and _jaywalk(a,e,node)):
				score = value
				best = e
		e = following[e]
	# 前面都得横穿车道，就掉头往回走。
	if best<0 and a.foot and a.offset.dot(_lane(a.edge^1,true))>0: return a.edge^1
	return best

# 从现在的位置走到 e 的人行道，会不会横穿车道。过马路只能走斑马线
func _jaywalk(a: Actor, e: int, node: int) -> bool:
	var p := Vector2(a.position.x,a.position.z)
	var q := _start(e)+_lane(e,true)+_direction(e)*2
	var k := first[node]
	while k>=0:
		if net.widths[k>>1]>=5.5 and Geometry2D.segment_intersects_segment(p,q,net.points[node],net.points[node]+_direction(k)*(net.widths[k>>1]+8))!=null: return true
		k = following[k]
	return false

func _place(a: Actor, distance: float) -> void:
	var e := a.edge
	var d := _direction(e)
	var r := -d.orthogonal()
	var lane := r*_foot_shift(e)+r*(a.dodge-(0.25 if a.paired else 0.0)) if a.foot else r*(_side(a,e)+0.8*a.shy)
	var drift := 0.16
	if a.foot: drift = 0.95 if a.bail else 0.9 if a.astray else (0.32 if a.dodge==0 else 0.6)
	if a.bail and a.clear<INF: drift = 0.0
	if a.skirt:
		if a.offset.distance_squared_to(lane)<0.04 or a.speed>7: a.skirt = false
		else: drift = 0.6
	a.offset = lane if distance==0 and a.offset==Vector2.ZERO else a.offset.move_toward(lane,distance*drift)
	if a.astray and a.offset.distance_squared_to(lane)<0.01: a.astray = false
	var cut := Vector2.ZERO
	if a.skirt: cut = (lane-a.offset).normalized()*0.4
	if a.bail: cut = -d*2.0 if a.clear<INF else (lane-a.offset).normalized()*3.0
	if a.bail and a.offset.distance_squared_to(lane)<0.04: a.bail = false
	var p := _start(e)+d*a.along+a.offset
	var y := levels[e>>1]
	var length := _lengths[e>>1]
	var at := Vector3(p.x,lerpf(y[e%2],y[1-e%2],a.along/length),p.y)
	if a.foot and (streets.active.has(e) or streets.active.has(e^1)): at.y += 0.055
	if a.position!=at: a.position = at
	_steer(a,d+cut,distance*(6.0 if a.bail else 1.0))
	_roll(a,distance)

func _steer(a: Actor, d: Vector2, distance: float) -> void:
	var yaw := atan2(-d.x,-d.y)
	var current := a.rotation.y
	if current != yaw: a.rotation.y = yaw if distance == 0 else rotate_toward(current,yaw,distance*0.6)

func _roll(a: Actor, distance: float) -> void:
	if a.foot: a.walk(distance)
	elif distance>0:
		a.phase = fposmod(a.phase+distance/a.radius,TAU)
		a.set_instance_shader_parameter("wheel_angle",a.phase)
		if a.kind=="rider" and not a.unseen(): Riding.pedal(a.limbs,distance)

func _cruise(a: Actor) -> float:
	if a.stun>0: return 0.0
	if a.foot: return 1.32*a.pace
	var road: float = (0.55 if rush() else 1.0)*a.pace*[20.0,16.0,12.0,10.0,8.0,6.0][kinds[a.edge>>1]&7]
	match a.kind:
		"rider": return minf(road,(6.6 if a.limbs[0].get_meta("motor") else 4.3)*a.pace)
		"bus": return road*0.78
		"van": return road*0.92
	return road

func _seed_pool(pool: Array[Actor], near: Array[int], center: Vector2, initial: bool, cap: int) -> void:
	for i in range(cap,pool.size()):
		if pool[i].held_up or pool[i].wreck or pool[i].lead and pool[i].lead.visible: continue
		if not pool[i].turn.is_empty(): continue
		var p := pool[i].position
		if center.distance_to(Vector2(p.x,p.z)) > 65: pool[i].hide()
	if near.is_empty(): return
	for i in cap:
		var a := pool[i]
		if a.visible: continue
		for attempt in 14:
			var e := near[rng.randi_range(0,near.size()-1)]*2
			if rng.randf() < 0.5 and _fits(a,e+1): e += 1
			if not _fits(a,e): continue
			var length := _lengths[e>>1]
			if length < 1: continue
			var along := rng.randf()*length
			if not cross.usable(e,along,a.foot): continue
			a.edge = e
			a.along = along
			a.lane = rng.randi_range(0,_lanes(e)[0]-1)
			a.cooldown = 0
			a.lead = null
			a.rest = 0
			a.waited = 0
			a.plan = {}
			a.offset = Vector2.ZERO
			a.stand()
			a.stun = 0
			_place(a,0)
			var dist := Vector2(a.position.x,a.position.z).distance_to(center)
			if dist < (10 if initial else 65) or dist > (145 if a.foot else 240): continue
			var clear := true
			for other in pool:
				if other.visible and a.position.distance_to(other.position) < (7.0 if a.foot or a.kind=="rider" else 9.0+a.half+other.half):
					clear = false
					break
			for k in parked:
				if a.position.distance_to(hulls[k].position)<a.half+hulls[k].half+2: clear = false
			for g in guests:
				if a.position.distance_to(g.position)<a.half+g.half+3: clear = false
			if clear:
				a.speed = _cruise(a)
				a.show()
				break

# 从名额外的空闲行人里找一个陪着走。
func _pair(a: Actor, pool: Array[Actor], cap: int) -> void:
	for i in range(cap,pool.size()):
		var b := pool[i]
		if b.visible: continue
		_dress(b,a.neighbor.identity+"伴",a.neighbor.person_seed+8420,a.neighbor.activity)
		b.lead = a
		a.paired = true
		b.rest = 0
		b.leave_crossing()
		b.edge = a.edge
		b.along = a.along
		b.speed = a.speed
		_follow(b,0)
		b.show()
		return

func _follow(a: Actor, step: float) -> void:
	var l := a.lead
	var side := Vector2(l.basis.x.x,l.basis.x.z).normalized()
	a.edge = l.edge
	a.along = l.along
	a.speed = l.speed
	# 绕路口转角时地方窄，跟到同伴身后去
	a.tuck = move_toward(a.tuck,0.0 if l.trek.is_empty() else 1.0,step*0.5)
	side *= 0.5*(1-a.tuck)
	a.offset = l.offset+side
	var from := a.position
	a.position = l.position+Vector3.UP*l.drop+Vector3(side.x,0,side.y)+l.basis.z.normalized()*(0.18+0.55*a.tuck)
	a.rotation.y = l.rotation.y
	if a.astray:
		# 刚爬起来，紧走几步跟上同伴
		var extra := get_physics_process_delta_time()*1.6
		a.astray = Vector2(from.x-a.position.x,from.z-a.position.z).length()>step+extra
		if a.astray:
			var y := a.position.y
			a.position = from.move_toward(a.position,step+extra)
			a.position.y = y
			step += extra
	a.walk(step)

# 按钟点估人车多少：早晚高峰最多，午饭和傍晚街上人多，深夜减半。
func _crowd(urban: bool) -> Vector2i:
	if not urban: return Vector2i(6,10)
	var hour := world.day_night.hour
	if rush(): return Vector2i(48,40)
	var people_cap := 38 if (hour >= 11.5 and hour < 14) or (hour >= 18 and hour < 21.5) else 32
	var car_cap := 30 if hour >= 6 and hour < 21 else 22
	return Vector2i(car_cap,people_cap)

func _populate(center: Vector2, initial: bool) -> void:
	var near: Array[int] = []
	for i: int in streets.road_candidates(center):
		if center.distance_squared_to(_start(2*i)) < 300*300: near.append(i)
	for i in near: cross.learn(i)
	var late := world.day_night.hour < 5 or world.day_night.hour >= 23
	var crowd := _crowd(world.in_city)
	_seed_pool(cars,near,center,initial,crowd.x >> int(late))
	# 骑车的单独算名额：下雨少一半，深夜更少。
	var wet := world.day_night.sky_state.y > 0
	_seed_pool(riders,near,center,initial,mini(riders.size(),int(crowd.x*(0.4 if wet else 0.8))) >> int(late))
	_locals(near,center,initial,crowd.y >> int(late))

func _gap(a: Actor, obstacle: Vector3, width: float) -> float:
	var v := obstacle-a.position
	var d := -a.basis.z.normalized()
	if absf(v.y) > 2.5 or v.dot(d) <= 0 or absf(v.dot(a.basis.x.normalized())) > width: return INF
	return v.dot(d)

var _crowds := {}  # 行人也分格

# 同格的人车共享九宫格查询结果，数组只读，里面的对象仍取实时位置。
var _near_cars := {}
var _near_walkers := {}

# 同格内移动不用重建九宫格。按原顺序核对对象和格子，换人、出入画面和跨格都会刷新。
class StreetIndex:
	static func cell(p: Vector3) -> Vector2i:
		return Vector2i(floori(p.x/24),floori(p.z/24))

	var members: Array[Actor] = []
	var keys: Array[Vector2i] = []

	func refresh(pools: Array, cells: Dictionary, cache: Dictionary, always: Array = []) -> bool:
		var count := 0
		var changed := cells.is_empty() and not members.is_empty()
		for pool: Array in pools:
			var include_all := is_same(pool,always)
			for a: Actor in pool:
				if not include_all and not a.visible: continue
				var key := cell(a.position)
				if count == members.size():
					members.append(a)
					keys.append(key)
					changed = true
				elif members[count] != a or keys[count] != key:
					members[count] = a
					keys[count] = key
					changed = true
				count += 1
		if count != members.size():
			members.resize(count)
			keys.resize(count)
			changed = true
		if not changed: return false
		cells.clear()
		cache.clear()
		for i in count: cells.get_or_add(keys[i],[]).append(members[i])
		return true

var _walk_index := StreetIndex.new()
var _vehicle_index := StreetIndex.new()

func _index() -> void:
	_walk_index.refresh([people,marshals],_crowds,_near_walkers,marshals)
	if _vehicle_index.refresh([cars,riders,guests,buses.actors],_cells,_near_cars):
		_hulls_indexed = false

func _around(p: Vector3, cells := _cells) -> Array:
	var k := StreetIndex.cell(p)
	var cache := _near_walkers if is_same(cells,_crowds) else _near_cars
	if cache.has(k): return cache[k]
	var r := []
	cache[k] = r
	for x in range(k.x-1,k.x+2):
		for z in range(k.y-1,k.y+2):
			var c = cells.get(Vector2i(x,z))
			if c: r.append_array(c)
	return r

# 离前车 room 米时最多开多快：前车在走就跟着，停着就稳稳刹住。
static func _brake(room: float, lead: float) -> float:
	return sqrt(maxf(0,lead*lead+8*(room-1.2)))

# 直行看正前方：[还能走多远, 最高速度]
func _look(a: Actor, others: Array, player: Vector3) -> Vector2:
	var at := a.position
	var d := -a.basis.z.normalized()
	var x := a.basis.x.normalized()
	var r := Vector2(INF,INF)
	for other: Actor in others:
		if other==a: continue
		var v := other.position-at
		if absf(v.y)>2.5: continue
		var front := v.dot(d)
		if front<=0 or front>42: continue
		var heading := d.dot(other.basis.z)
		var c := absf(heading)
		var s := sqrt(maxf(0,1-c*c))
		if absf(v.dot(x))>a.wide+other.wide*c+other.half*s+0.25: continue
		var room := front-a.half-other.half*c-other.wide*s
		# 事故车、三角牌后头多留几米，好拐得出去；已经在往旁边并的，照实际距离算
		if other.held_up and a.edge>=0 and not a.held_up:
			if absf(_side(a,a.edge)-a.offset.dot(right(a.edge)))<0.6: room -= 6.5
			elif room<14: a.skirt = true
		r.x = minf(r.x,room-0.8)
		r.y = minf(r.y,_brake(room,other.speed*maxf(0,-heading)))
	for walker: Actor in _around(at,_crowds):
		var v := walker.position-at
		if absf(v.y)>2.5 or absf(v.dot(x))>a.wide+0.5: continue
		var front := v.dot(d)
		if front<=0: continue
		var room := front-a.half-0.3
		r = Vector2(minf(r.x,room-0.8),minf(r.y,_brake(room,0)))
	var delta := player-at
	var front := delta.dot(d)
	if front<=0 or absf(delta.y)>2.5: return r
	var driving := world.player.riding != null
	if absf(delta.dot(x))>a.wide+(1.5 if driving else 0.6): return r
	var room := front-a.half-(2.4 if driving else 0.4)
	return Vector2(minf(r.x,room-0.8),minf(r.y,_brake(room,0)))

# 弯道上顺着行车线往前看，不看车头正前方。
func _look_turn(a: Actor, others: Array, player: Vector3) -> Vector2:
	var far := a.half+a.speed*1.3+4
	var close := []
	for o: Actor in others:
		var v := o.position-a.position
		if o==a or absf(v.y)>2.5 or v.length_squared()>pow(far+o.half+1.5,2): continue
		if v.dot(-a.basis.z)<-o.half: continue
		close.append(o)
	var walkers := []
	for w: Actor in _around(a.position,_crowds):
		if w.position.distance_squared_to(a.position)<pow(far+2,2): walkers.append(w)
	var s := a.half
	while s<far:
		var p: Vector2
		var ahead: Vector2
		var on := a.turn_at+s
		if on<=a.turn.length:
			p = Junctions.sample(a.turn,on)
			ahead = Junctions.sample(a.turn,on+1)-Junctions.sample(a.turn,on-1)
		else:
			ahead = _direction(a.turn.edge)
			p = a.turn.points[-1]+ahead*(on-a.turn.length)
		ahead = ahead.normalized()
		for o: Actor in close:
			var v := Vector2(o.position.x,o.position.z)-p
			var f := Vector2(-o.basis.z.x,-o.basis.z.z)
			# 已经在车尾后面、不挡道的不算。
			if absf(v.dot(f))>o.half+a.wide*absf(f.cross(ahead))+0.2 or absf(v.cross(f))>o.wide+a.wide+0.2: continue
			if (o.position-a.position).dot(-a.basis.z)<0 and s<=a.half+0.1: continue
			var room := s-a.half
			return Vector2(room-0.8,_brake(room,o.speed*maxf(0,f.dot(ahead))))
		for w: Actor in walkers:
			if Vector2(w.position.x,w.position.z).distance_to(p)<a.wide+0.7: return Vector2(s-a.half-1.2,_brake(s-a.half-0.5,0))
		if absf(player.y-a.position.y)<2.5 and Vector2(player.x,player.z).distance_to(p)<a.wide+(1.6 if world.player.riding else 0.7): return Vector2(s-a.half-1.2,_brake(s-a.half-0.5,0))
		s += 1.5
	return Vector2(INF,INF)

# 从现在这条车道能走的方向里挑一个出口。
func _decide(a: Actor, q: Dictionary) -> void:
	var j: Junctions.Junction = q.j
	var need := 7.0 if a.kind=="bus" else 5.5
	var all := cross.choices(j,q.arm,need)
	if a.kind=="rider":
		for kind in all.keys():
			all[kind] = all[kind].filter(func(o: Array) -> bool: return _fits(a,o[1].chain[0]))
			if all[kind].is_empty(): all.erase(kind)
	if all.is_empty(): return
	var ways: Array = all.keys() if a.kind=="rider" else cross.moves(j,q.arm,a.lane,_lanes(a.edge)[0]).filter(func(k: int) -> bool: return all.has(k))
	if ways.is_empty(): ways = all.keys()
	# 直行的最多。
	var pick: int = Junctions.AHEAD if Junctions.AHEAD in ways and rng.randf()<0.62 else ways[rng.randi_range(0,ways.size()-1)]
	var way: Array = all[pick][rng.randi_range(0,all[pick].size()-1)]
	var out: int = cross._locate(j,way[0],way[1],way[0].leave)[0]
	var old := a.lane
	var n: int = _lanes(out)[0]
	a.lane = 0 if pick==Junctions.LEFT else (n-1 if pick==Junctions.RIGHT else clampi(old-(0 if old==0 else _lanes(a.edge)[0]-n),0,n-1))
	var goal := _side(a,out)
	var lane := a.lane
	a.lane = old
	a.plan = cross.curve(j,q.arm,q.road,_side(a,a.edge),way[0],way[1],goal).duplicate()
	a.plan.j = j
	a.plan.from = q.arm
	a.plan.lane = lane

# 停止线前拿主意：看灯、看出口堵不堵、看路口里剩下的车和人会不会撞上。
func _may_enter(a: Actor, q: Dictionary, left: float) -> bool:
	var j: Junctions.Junction = q.j
	var state: Array = cross.light(j,q.arm.group,a.plan.kind==Junctions.LEFT)
	if a.plan.kind!=Junctions.RIGHT:
		if state[0]==2: return false
		if state[0]==1 and left>a.speed*a.speed/9: return false
	if left>a.speed*0.7+3: return true
	var side := cross._side(j,q.arm,q.road,q.arm.cross)-_side(a,a.edge)
	if cross.busy(q.arm,j,side,a.wide+1.2): return false
	var bound := 1
	for o: Actor in j.inside.keys():
		if not o.visible or o.turn.is_empty() or o.turn.j!=j:
			j.inside.erase(o)
			continue
		if o==a: continue
		if o.turn.edge==a.plan.edge and o.turn.lane==a.plan.lane and o.kind!="rider": bound += 1
		if o.turn.from==q.arm and (o.kind=="rider")==(a.kind=="rider"): continue
		if _clash(a,o): return false
	# 出口已经排到路口边上就不进，免得堵在路口中间。
	var p: Vector2 = a.plan.points[-1]
	var d := _direction(a.plan.edge)
	for o in _around(Vector3(p.x,0,p.y)):
		if o==a or not o.turn.is_empty() or o.speed>2.5: continue
		var v := Vector2(o.position.x,o.position.z)-p
		if absf(v.cross(d))<a.wide+o.wide and v.dot(d)>-3 and v.dot(d)-o.half<bound*(a.half*2+1.8): return false
	# 小路口没有左转相位：让对面直行的先走，等久了再插过去。灯坏了靠人指挥时，大路口也一样。
	if a.plan.kind==Junctions.LEFT and (not j.big or j.fault) and a.waited<9:
		for o in _around(Vector3(j.center.x,0,j.center.y)):
			if o==a or not o.turn.is_empty() or o.speed<1.5 or not cross.entries.has(o.edge): continue
			var other: Dictionary = cross.entries[o.edge]
			if other.j==j and other.arm!=q.arm and other.arm.axis.dot(-q.arm.axis)>0.7 and other.along-o.along<26 and other.along>o.along-3: return false
	return true

# 我要走的线和它剩下的线，会不会挨到一起。
func _clash(a: Actor, o: Actor) -> bool:
	var near := a.wide+o.wide+0.5
	var rest := []
	var s: float = o.turn_at-o.half
	while s<o.turn.length+o.half:
		rest.append(Junctions.sample(o.turn,s))
		s += 2.5
	s = 0
	while s<=a.plan.length:
		var p := Junctions.sample(a.plan,s)
		for q: Vector2 in rest:
			if p.distance_squared_to(q)<near*near: return true
		s += 2.5
	return false

func _stop_turn(a: Actor) -> void:
	if a.turn.is_empty(): return
	a.turn.j.inside.erase(a)
	a.turn = {}

func _drop(a: Actor) -> void:
	if a.wreck:
		if a.wreck.damage: a.wreck.damage.recycle(a)
		a.wreck.collision_layer = 0
		a.wreck.queue_free()
		a.wreck = null
		a.rotation = Vector3.ZERO
	a.hide()
	a.leave_crossing()
	_stop_turn(a)
	a.plan = {}

func _advance(a: Actor, dt: float, player: Vector3) -> void:
	if a.fall:
		_tumble(a,dt)
		return
	if a.foot:
		if a.stun>0: _halt(a,a.position-a.basis.z)  # 同伴倒了
		else: _stroll(a,dt,player)
		return
	if a.held_up:   # 出事的车归 路上急事.gd 管，不看灯、不挑路，免得在路口跟前让人收走
		a.speed = 0
		_shine(a)
		return
	if a.speed==0 and a.waited>0.5:
		a.nap -= dt
		if a.nap>0:
			a.waited += dt
			return
		a.nap = 0.15
	if _cells.is_empty(): _index()
	var others := _around(a.position)
	if not a.turn.is_empty():
		_turning(a,dt,player,others)
		_shine(a)
		return
	var target := _cruise(a)
	var look := _look(a,others,player)
	# 广场中段那条斑马线有自己的灯，返回的是按 2.1 米半车长算的距离。
	var line := neighborhood.stop_distance(a)-(a.half-2.1)-2.5
	look = Vector2(minf(look.x,line),minf(look.y,sqrt(maxf(0,8*line))))
	if a.hail>0: target = 0.0   # 有人招手，停下等着
	a.cooldown -= dt
	var held := false
	var q := cross.entry(a.edge,a.along)
	if not q.is_empty():
		var left: float = q.along-a.along-a.half-0.3
		if left<50 and left>-0.6:
			if a.plan.is_empty(): _decide(a,q)
			if a.plan.is_empty():
				_drop(a)
				return
			if not _may_enter(a,q,left):
				held = true
				look = Vector2(minf(look.x,maxf(0,left)),minf(look.y,sqrt(8*maxf(0,left))))
			elif a.plan.kind!=Junctions.AHEAD: look.y = minf(look.y,sqrt(30+8*maxf(0,left)))
			if q.j.fault and q.j.hand<0: look.y = minf(look.y,sqrt(16+6*maxf(0,left)))   # 灯坏了又没人指挥，慢慢蹭过去
	var give := _give_way(a,q,others) if louds else INF
	a.shy = move_toward(a.shy,1.0 if give<INF and give>0 else 0.0,dt*1.5)
	target = minf(target,absf(give))
	if give==INF and look.y<target*0.6 and not held and a.cooldown<=0 and a.hail<=0 and not a.held_up: _overtake(a,q,others)
	target = minf(target,look.y)
	a.speed = move_toward(a.speed,target,dt*((5 if a.hail>0 and look.y>a.speed else 12) if target < a.speed else 2.6))
	var step := minf(a.speed*dt,maxf(0,look.x))
	if step == 0: a.speed = 0
	a.waited = a.waited+dt if a.speed<0.3 else 0.0
	a.along += step
	if not a.plan.is_empty() and not q.is_empty() and a.along>=q.along:
		a.turn = a.plan
		a.plan = {}
		a.turn_at = a.along-q.along
		a.turn.j.inside[a] = true
		_on_curve(a,step)
		_shine(a)
		return
	while true:
		var length := _lengths[a.edge>>1]
		if a.along < length: break
		a.along -= length
		a.edge = _next(a)
		a.plan = {}
		if a.edge < 0:
			_drop(a)
			return
	var yaw := a.rotation.y
	_place(a,step)
	if step==0 and a.rotation.y!=yaw: a.rotation.y = yaw   # 0 当成刚摆上去，会一下摆正；刚拐过弯就停下的不能那样扭
	_shine(a)

func _shine(a: Actor) -> void:
	var glow := 1.0 if world.day_night.sun_height < 4 else 0.05
	if a.glow!=glow:
		a.glow = glow
		a.set_instance_shader_parameter("glow",glow)
	# 减速、停着亮刹车灯；要拐弯的提前打灯；被撞了开双闪
	var now := Time.get_ticks_msec()
	if a.speed<0.3 or a.speed<a.was-0.01: a.press = now+350
	a.was = a.speed
	var lit := 1 if now<a.press else 0
	var way := a.turn if not a.turn.is_empty() else a.plan
	if a.stun>0: lit |= 6
	elif not way.is_empty():
		if way.kind==Junctions.LEFT: lit |= 2
		elif way.kind==Junctions.RIGHT: lit |= 4
	if lit==a.lamps: return
	a.lamps = lit
	a.set_instance_shader_parameter("signal",float(lit))

# 后头来了拉警笛的车，它走最右边那条机动车道。返回最多开多快，负的是不往边上靠，INF 是不用让。
func _give_way(a: Actor, q: Dictionary, others: Array, fixed_lane := false) -> float:
	var ahead := -a.basis.z.normalized()
	for l in louds:
		var v := l.position-a.position
		var back := -v.dot(ahead)
		if absf(v.y)>2.5: continue
		var alignment := l.basis.z.dot(a.basis.z)
		var side := absf(v.dot(a.basis.x))
		if alignment < -.8 and back<0 and back> -52 and side<a.wide+l.wide+1.5:
			return 2.5
		# 横向车流在冲突点前减速，已经进入路口的先驶离。
		if absf(alignment)<.7 and back<0 and back> -30 and side<45:
			var across := l.basis.z.dot(a.basis.x)
			var reach := v.dot(a.basis.x)/across
			var stop := -back+alignment*reach-a.half-l.wide-2
			if reach> -l.half-2 and reach<maxf(15,l.speed*4) and stop> -1:
				return -sqrt(maxf(0,8*stop))
		if back< -a.half-l.half-2 or back>65 or side>7 or alignment<0.7: continue
		if fixed_lane: return -4.5
		if a.kind=="rider": return 2.5
		var n: int = _lanes(a.edge)[0]
		if n>1 and a.lane==n-1 and back>3 and side<a.wide+l.wide+.8:
			_overtake(a,q,others,true)
			return -6.0 if a.lane==n-1 else -4.5
		return 3.0 if n==1 else -4.5   # 旁边道上的压住车速，别挤进去
	return INF

func _overtake(a: Actor, q: Dictionary, others: Array, inward := false) -> void:
	if not q.is_empty() and q.along-a.along<28: return
	var here := _side(a,a.edge)
	var tries := []
	if a.kind=="rider":
		tries = [[a.lane,-a.slot if a.slot!=0 else 0.45]]
	else:
		var n: int = _lanes(a.edge)[0]
		for k in [a.lane-1] if inward else [a.lane-1,a.lane+1]:
			if k>=0 and k<n: tries.append([k,a.slot])
	for t: Array in tries:
		var old := [a.lane,a.slot]
		a.lane = t[0]
		a.slot = t[1]
		var side := a.basis.x*(_side(a,a.edge)-here)
		var safe := world.where().distance_to(a.position+side)>8
		for o: Actor in others:
			if o==a: continue
			var v := o.position-a.position-side
			var merging: bool = o.edge==a.edge and o.kind!="rider" and a.kind!="rider" and o.lane==a.lane
			if (merging or absf(v.dot(a.basis.x))<a.wide+o.wide+0.3) and absf(v.dot(a.basis.z))<a.half+o.half+(3.0 if a.kind=="rider" else 8.0): safe = false
		if safe:
			a.cooldown = 5
			a.plan = {}
			return
		a.lane = old[0]
		a.slot = old[1]

func _turning(a: Actor, dt: float, player: Vector3, others: Array) -> void:
	var c := a.turn
	var target := minf(_cruise(a),[7.5,12.0,5.5][c.kind])
	var look := _look_turn(a,others,player)
	# 出口的斑马线上有人，停在线外让人先走。
	var line: float = c.length-(c.to.leave-c.to.start-Junctions.CROSS_FROM)-a.half-0.8-a.turn_at
	if line>-0.5 and line<14 and c.to.painted and cross.busy(c.to,c.j,c.side,a.wide+1.8):
		look = Vector2(minf(look.x,maxf(0,line)),minf(look.y,sqrt(8*maxf(0,line))))
	target = minf(target,look.y)
	a.speed = move_toward(a.speed,target,dt*(12 if target<a.speed else 2.6))
	var step := minf(a.speed*dt,maxf(0,look.x))
	if step==0: a.speed = 0
	a.waited = a.waited+dt if a.speed<0.3 else 0.0
	a.turn_at += step
	if a.turn_at<c.length:
		_on_curve(a,step)
		return
	a.edge = c.edge
	a.along = c.along+a.turn_at-c.length
	a.lane = c.lane
	a.offset = right(a.edge)*_side(a,a.edge)
	a.cooldown = 3
	_stop_turn(a)
	_place(a,maxf(step,0.001))

func _on_curve(a: Actor, step: float) -> void:
	var p := Junctions.sample(a.turn,a.turn_at)
	var reach := a.half*0.55
	var d := Junctions.sample(a.turn,a.turn_at+reach)-Junctions.sample(a.turn,a.turn_at-reach)
	a.position = Vector3(p.x,move_toward(a.position.y,a.turn.j.y+0.02,step*0.05),p.y)
	_steer(a,d.normalized(),maxf(step,0.0001))
	_roll(a,step)

# ───────── 行人 ─────────
func _stroll(a: Actor, dt: float, player: Vector3) -> void:
	if not a.trek.is_empty():
		_trek(a,dt,player)
		return
	var target := _cruise(a)
	if a.rest > 0:
		a.rest -= dt
		target = 0
	var gap := _gap(a,player,2.4 if world.player.riding else 0.75)-1
	if a.bail: gap = INF   # 你就站在车门口，别僵在那儿对着
	target = clampf((gap-0.45)*1.3,0,target)
	a.speed = move_toward(a.speed,target,dt*(12 if target<a.speed else 3))
	var step := minf(a.speed*dt,maxf(0,gap-0.3))
	if step == 0: a.speed = 0
	a.dodge = _detour(a) if parked else 0.0
	var retreat := a.bail and a.along>a.clear and a.clear<INF
	a.along += step*(-1.0 if retreat else 0.3 if a.bail else 1.0)
	if a.bail and not retreat: a.clear = INF
	var q := cross.entry(a.edge,a.along,true)
	if not q.is_empty() and a.along>=q.along:
		if not _plan_walk(a,q): _drop(a)
		return
	while true:
		var length := _lengths[a.edge>>1]
		var verge := _verge(a.edge) if q.is_empty() else 0.0
		if a.along < length-verge: break
		var from := a.edge
		var next := _next(a)
		# 走不通的窄巷就掉头，大路上的才离场。
		if next>=0 and not cross.usable(next,maxf(1,_verge(next^1)),true) and not cross.foot_entries.has(next): next = -1
		if next<0 and net.widths[from>>1]<5.5 and length>verge+3: next = from^1
		if next<0:
			_drop(a)
			return
		a.edge = next
		if verge>0 or _verge(next^1)>0 or next==(from^1):
			var p := Vector2(a.position.x,a.position.z)
			a.along = maxf((p-_start(next)).dot(_direction(next)),_verge(next^1))
			a.offset = p-_start(next)-_direction(next)*a.along
			if next==(from^1): break
		else: a.along -= length
		if rng.randf() < 0.07: a.rest = rng.randf_range(2.5,7)
	_place(a,step)

# 到了路口：挑一个去处，沿转角和斑马线走过去。
func _plan_walk(a: Actor, q: Dictionary) -> bool:
	var j: Junctions.Junction = q.j
	var arm: Junctions.Arm = q.arm
	var p := Vector2(a.position.x,a.position.z)-j.center
	var side := 1 if p.dot(arm.right)>(arm.lo+arm.hi)/2 else -1
	var best := -INF
	a.trek = []
	for to in j.arms:
		for s: int in [-1,1]:
			if to==arm and s==side: continue
			var out := cross.walk_out(j,to,s)
			if out.is_empty(): continue
			var path := cross.stroll(j,arm,side,to,s,a.neighbor.person_seed%27*0.1-1.3)
			if path.is_empty(): continue
			var streets_over := path.filter(func(v: Array) -> bool: return v[1]!=null).size()
			if streets_over>2: continue
			var value := (0.0 if to==arm else -to.axis.dot(arm.axis))-0.22*streets_over+rng.randf()*1.5
			if value<=best: continue
			best = value
			a.trek = path
			a.trek_out = out
	a.trek_j = j
	return not a.trek.is_empty()

func _trek(a: Actor, dt: float, player: Vector3) -> void:
	var goal: Array = a.trek[0]
	var p := Vector2(a.position.x,a.position.z)
	var j := a.trek_j
	var target := _cruise(a)
	if goal[1]:
		if not a.over:
			var state := cross.walk_light(j,goal[1])
			if state[0]==0 and state[1]>p.distance_to(goal[0])/1.75:
				a.over = goal[1]
				a.over.walkers.append(a)
			else:
				target = 0
				if a.speed==0:
					a.nap -= dt
					if a.nap>0: return
					a.nap = 0.2
		# 过街走快些，绿灯快完时小跑。
		if a.over:
			var state := cross.walk_light(j,a.over)
			target = clampf(p.distance_to(goal[0])/maxf(state[1]-1,0.5) if state[0]==0 else 2.8,1.45,2.8)
	var gap := _gap(a,player,2.4 if world.player.riding else 0.75)-1
	target = clampf((gap-0.45)*1.3,0,target)
	a.speed = move_toward(a.speed,target,dt*(12 if target<a.speed else 3))
	var step := a.speed*dt
	var d := p.direction_to(goal[0])
	if d!=Vector2.ZERO: a.rotation.y = rotate_toward(a.rotation.y,atan2(-d.x,-d.y),dt*5)
	p = p.move_toward(goal[0],step)
	a.position = Vector3(p.x,j.y+(0.035 if a.over else 0.06),p.y)
	a.walk(step)
	if p.distance_to(goal[0])>0.05: return
	a.trek.pop_front()
	if a.over:
		a.over.walkers.erase(a)
		a.over = null
	if not a.trek.is_empty(): return
	a.edge = a.trek_out[0]
	a.along = a.trek_out[1]
	a.offset = p-_start(a.edge)-_direction(a.edge)*a.along

## 这一步替 a 走几步的路，0 是先歇着。身边的每步都走；街上看得见的一秒 60 次，九十米外 40 次；
## 身后的、远得不画了的一秒 20 次。隔几步算，一次就走几步的路
const Pace := preload("res://脚本/稳帧.gd")
var _facing := Vector3.ZERO
func beats(a: Actor, player: Vector3) -> int:
	if not Pace.thrifty: return 1
	var v := a.position-player
	var far := v.length_squared()
	if far<NEAR*NEAR: return 1
	var times := 60.0
	if v.dot(_facing)<0.35*sqrt(far) or a.foot and far>125*125: times = 20.0
	elif far>90*90: times = 40.0
	var every := maxi(1,ceili(Engine.physics_ticks_per_second/times))
	return every if (Engine.get_physics_frames()+a.get_index())%every==0 else 0

func _physics_process(dt: float) -> void:
	var at := -world.origin()
	if position!=at: position = at  # 值没变也写，底下几万个节点会每步全部重算位置，物理就跟不上了
	var player := world.where()
	var center := Vector2(player.x,player.z)
	var initial := last.distance_to(center) > 260
	visible = world.dream.state == Dream.AWAKE
	neighborhood.tick(dt,player,visible)
	if not visible: return
	streets.update(center,dt)
	var cam := get_viewport().get_camera_3d()
	_facing = -cam.global_basis.z if cam else Vector3.ZERO
	if not Pace.thrifty or Engine.get_physics_frames()%3==0: _index()
	_hulls(player)
	louds.clear()
	for g in guests: if g.loud and g.visible: louds.append(g)
	for i in parked: if hulls[i].loud: louds.append(hulls[i])
	buses.tick(dt,center)
	_reclaim(dt)
	var full := dt
	for pool in [cars,riders,people]:
		for a: Actor in pool:
			dt = full
			if a.wreck:
				_wreck_step(a,dt,player)
				continue
			if a.visible and not a.lead and not a.fall:
				var beat := beats(a,player)
				if beat==0: continue
				dt = full*beat
			if not a.visible:
				if a.over: a.leave_crossing()
				if not a.turn.is_empty(): _stop_turn(a)
				a.stand()
				if a.shell and a.shell.collision_layer: a.shell.collision_layer = 0
				continue
			a.stun = maxf(0,a.stun-dt)
			a.hail = maxf(0,a.hail-dt)
			if a.lead: continue
			if initial or center.distance_squared_to(Vector2(a.position.x,a.position.z)) > (175*175 if a.foot else 275*275):
				_drop(a)
			else: _advance(a,dt,player)
			if a.jolt>0: _shake(a,dt)
			if a.shell:
				var near := a.visible and not a.fall and a.position.distance_squared_to(player)<SOLID_RANGE*SOLID_RANGE
				var layer := DriveVehicle.CROWD_MASK if near else 0
				if near and a.style and not world.player.riding and a.position.distance_squared_to(player)<81: layer |= 2   # 走到跟前，准星才对得上
				if a.shell.collision_layer!=layer: a.shell.collision_layer = layer
				if near:
					a.shell.global_transform = a.global_transform
					a.shell.constant_linear_velocity = -a.basis.z*a.speed
	dt = full
	for a in people:
		if not a.visible or not a.lead: continue
		var beat := 1 if a.fall else beats(a.lead,player)
		if beat==0: continue
		dt = full*beat
		if a.fall: _tumble(a,dt)
		elif a.lead.visible and a.lead.fall: _halt(a,a.lead.position)
		elif a.lead.visible and a.neighbor.identity==a.lead.neighbor.identity+"伴": _follow(a,a.lead.speed*dt)
		else:
			a.hide()
			a.lead = null
	timer -= full
	if initial or timer <= 0:
		_populate(center,initial)
		timer = 1.0
		for pool in [people,riders]:
			for a: Actor in pool: a.shade(a.position.distance_squared_to(player)<SHADE_RANGE*SHADE_RANGE)
	var raining := world.day_night.sky_state.y > 0
	for person in people:
		if person.umbrella.visible != raining: person.umbrella.visible = raining
		if raining: person.limbs[0].rotation.x = .52
	last = center
