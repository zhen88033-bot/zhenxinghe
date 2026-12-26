extends Node3D
## 真实公交线网。线路、站台和行车线烘焙在 资源/公交线网.res（工具/公交线网.gd），坐标和 街上.gd 一样是村庄坐标。
##
## 每条线按发车间隔排好时刻，远处的车只是时刻表上的一个数；开到人附近才变成真车，看灯、跟车、靠边进站、开门上下客，
## 开远了又变回时刻表。人自己走到站台等车，从前门迈上去投币，在车厢里照样能走、能坐，到站从后门走下去。
const DATA := preload("res://资源/公交线网.res")
const Models := preload("res://脚本/街景造型.gd")
const Body := preload("res://脚本/公交造型.gd")
const Stops := preload("res://脚本/公交站台.gd")
const Junctions := preload("res://脚本/路口.gd")
const Spot := preload("res://脚本/人生互动.gd")
const FONT := preload("res://资源/字体.tres")
const Still := preload("res://脚本/定格.gd")
const HALF := 5.6
const CELL := 250.0
const NEAR := 250.0     # 这么近变成真车
const FAR := 285.0
const CROWD := 80.0     # 乘客七十五米外就不画了，再远整车人都从场景里摘下来，免得白跟着车动
const ALIVE := 10.0     # 这么近的车里坐着会动的真人，再远用定格的，见 定格.gd
const MOST := 18
const DWELL := 14.0
const PITCH := {false:75.0, true:110.0}   # 发车间隔，秒。单数班次只在早晚高峰开。true 是乡下的补线
const COATS := ["1d8a5a","2a6fb0","1d8a5a","c6452f","2f8f9c"]
const AMBER := Color("ffb02e")

signal boarded(line: Dictionary)
signal called(platform: int)      ## 坐着的车停稳了，在哪个站台
signal left_bus
signal sat                        ## 坐下、起身

class Bus:
	var a: Node3D            # 街上.gd 的 Actor，别的车照着它跟车、让行
	var id := 0              # 第几条线
	var k := 0               # 第几班
	var line: Dictionary
	var s := 0.0
	var next := 0            # 下一站是 line.stops 里的第几个
	var light := 0           # 下一个路口
	var piece := 0
	var dwell := -1.0        # 停站停了多久，没停是 -1
	var final := false       # 收车，不再载客
	var ask := false         # 有人请师傅靠边停
	var ask_at := NAN        # 停在哪儿
	var gate := 0.0          # 门开了多少
	var stuck := 0.0
	var room := INF          # 前面还能走多远、最多多快，隔几帧看一次
	var pace := INF
	var paid := false
	var doors: Array[MeshInstance3D] = []
	var wheels: MeshInstance3D
	var signs := {}
	var crowd: Node3D
	var todo := []           # 还没换成真人或定格的乘客
	var close := false       # 近得要用真人
	var riders := {}         # 第几个座（站着的是 100 起）-> 模型
	var solid: StaticBody3D
	var blocks: Array[CollisionShape3D] = []
	var steps: Array[CollisionShape3D] = []   # 开门后搭到路沿的坡板，地板离路面太高，一步迈不上
	var roll := 0.0
	var traded := false
	var dropped := false     # 人刚从这辆车下去，还站在门边也不用等他

var flow: Node3D
var world: Travel
var player: Player
var lines: Array = DATA.get_meta("lines")
var cells: Dictionary = DATA.get_meta("cells")
var names: PackedStringArray = DATA.get_meta("names")
var spots: PackedVector3Array = DATA.get_meta("at")
var dirs: PackedVector2Array = DATA.get_meta("dir")
var info: PackedFloat32Array = DATA.get_meta("info")
var served: Array = DATA.get_meta("served")
var clock := 0.0
var live: Array[Bus] = []
var actors: Array = []       # 正在路上的公交 Actor，街上.gd 把它们和别的车一起分格
var gone := {}               # 已经收车的 [线, 班] -> 到什么时候为止不再冒出来
var late := {}               # [线, 班] -> 晚了多少秒。真车会等灯、让人，变回时刻表时把误差记下来
var stops := Stops.new()
var still := Still.new()
var aboard: Bus
var seat := -1
var napping := false
var rel := Vector3.ZERO
var _spare: Array[Bus] = []
var _timer := 0.0
var _turn := 0
var _last := Vector2.INF
var _roads := {}
var _hum := AudioStreamPlayer3D.new()
var _bell := AudioStreamPlayer3D.new()
var _spots: Array[Node] = []
var _lamps: Array[OmniLight3D] = []
var _moved := Vector3.ZERO
var _unpaid := 0.0

func setup(owner_flow: Node3D) -> void:
	flow = owner_flow
	world = flow.world
	player = world.player
	name = "公交"
	flow.add_child(self)
	add_child(stops)
	add_child(still)
	stops.setup(self)
	clock = float(world.day_night.date%97)*61.0+world.day_night.hour*60
	_hum.stream = _motor()
	_hum.unit_size = 5
	_hum.max_distance = 60
	_hum.volume_db = -14
	add_child(_hum)
	_bell.stream = _chime()
	_bell.unit_size = 5
	_bell.max_distance = 45
	_bell.volume_db = -9
	add_child(_bell)
	for z: float in [-2.6,1.8]:
		var lamp := OmniLight3D.new()
		lamp.omni_range = 5
		lamp.light_energy = 0.7
		lamp.light_color = Color("f1f4ff")
		lamp.position = Vector3(0,2.3,z)
		_lamps.append(lamp)
	for pts: PackedVector3Array in DATA.get_meta("roads"):
		var box := AABB(pts[0],Vector3.ZERO)
		for p in pts: box = box.expand(p)
		_roads[pts] = [box,null]

func _notification(what: int) -> void:
	if what!=NOTIFICATION_PREDELETE: return
	for lamp in _lamps:   # 没人坐车时车厢灯不在场景里，不会跟着释放
		if is_instance_valid(lamp) and not lamp.get_parent(): lamp.free()
	for b: Bus in live+_spare:
		if is_instance_valid(b.crowd) and not b.crowd.get_parent(): b.crowd.free()

# ───────── 时刻表 ─────────
## 这条线现在跑不跑
func running(line: Dictionary) -> bool:
	var h := world.day_night.hour
	var to := fposmod(line.to,24.0)
	return h>=line.from and h<to if to>line.from else h>=line.from or h<to

func pitch(id: int) -> float: return PITCH[lines[id].own]

func _phase(id: int) -> float: return fposmod(id*37.7,pitch(id)*2)

## 第 k 班开不开：平峰只开双数班
func _in_service(k: int) -> bool: return k%2==0 or flow.rush()

func _age(id: int, k: int) -> float:
	return clock-_phase(id)-k*pitch(id)-late.get(Vector2i(id,k),0.0)

static func _lookup(from: PackedFloat32Array, to: PackedFloat32Array, v: float) -> float:
	var i := clampi(from.bsearch(v),1,from.size()-1)
	return lerpf(to[i-1],to[i],clampf((v-from[i-1])/maxf(from[i]-from[i-1],0.0001),0,1))

static func time_at(line: Dictionary, s: float) -> float: return _lookup(line.far,line.time,s)
static func far_at(line: Dictionary, t: float) -> float: return _lookup(line.time,line.far,t)

static func point(line: Dictionary, s: float) -> Vector3:
	var far: PackedFloat32Array = line.far
	var i := clampi(far.bsearch(s),1,far.size()-1)
	return line.track[i-1].lerp(line.track[i],clampf((s-far[i-1])/maxf(far[i]-far[i-1],0.0001),0,1))

static func _limit(line: Dictionary, s: float) -> float:
	var far: PackedFloat32Array = line.far
	var i := clampi(far.bsearch(s),1,far.size()-1)
	return lerpf(line.speed[i-1],line.speed[i],clampf((s-far[i-1])/maxf(far[i]-far[i-1],0.0001),0,1))*0.1

## 下一班还要几秒到第 index 站：[秒, 还隔几站, 班次]。今天没车了是 [INF, 0, -1]
func arrival(id: int, index: int) -> Array:
	var line: Dictionary = lines[id]
	var best := [INF,0,-1]
	var at: float = line.at[index]
	for b in live:
		if b.id!=id or b.final or b.next>index or b.next==index and b.dwell>DWELL-3: continue
		var wait := time_at(line,at)-time_at(line,b.s) if b.next<index or b.dwell<0 else 0.0
		if wait<best[0]: best = [maxf(0,wait),index-b.next,b.k]
	if not running(line): return best
	var t := time_at(line,at)
	var h := pitch(id)
	var k := floori((clock-_phase(id)-t)/h)-2
	var last := k+6
	while k<last:
		k += 1
		if not _in_service(k) or _find(id,k): continue
		var wait := t-_age(id,k)
		if wait<0 or wait>=best[0]: continue
		var s := far_at(line,maxf(0,_age(id,k)))
		var hop := 0
		for i in range(index-1,-1,-1):
			if line.at[i]<=s: break
			hop += 1
		best = [wait,hop,k]
	return best

func _find(id: int, k: int) -> Bus:
	for b in live:
		if b.id==id and b.k==k: return b
	return null

# ───────── 真车 ─────────
func _spawn(center: Vector2, initial: bool) -> void:
	var c := Vector2i((center/CELL).floor())
	var found := []
	var seen := {}
	var add := func(id: int, k: int, s: float) -> void:
		var key := Vector2i(id,k)
		if seen.has(key) or gone.has(key) or _find(id,k): return
		var p := point(lines[id],s)
		var d := Vector2(p.x,p.z).distance_to(center)
		if d>NEAR: return
		if d<(16.0 if initial else 85.0):
			# 头站就在跟前的线，车只能在这儿发：趁人没往那边看时开出来，实在一直盯着也得发车
			if s>45 or d<8: return
			var v: Vector3 = p-world.where()
			if v.normalized().dot(-player.cam.global_basis.z)>0.5 and s<20: return
		seen[key] = true
		found.append([d,id,k,s])
	for x in range(c.x-1,c.x+2):
		for z in range(c.y-1,c.y+2):
			var q: PackedFloat32Array = cells.get(Vector2i(x,z),PackedFloat32Array())
			for i in range(0,q.size(),3):
				var id := int(q[i])
				var line: Dictionary = lines[id]
				if not running(line): continue
				var h := pitch(id)
				var now := clock-_phase(id)
				for k in range(ceili((now-time_at(line,q[i+2]))/h),floori((now-time_at(line,q[i+1]))/h)+1):
					if _in_service(k) and not late.has(Vector2i(id,k)): add.call(id,k,far_at(line,_age(id,k)))
	for key: Vector2i in late.keys():
		var line: Dictionary = lines[key.x]
		var age := _age(key.x,key.y)
		if age>line.time[-1] or late.size()>400: late.erase(key)
		elif running(line): add.call(key.x,key.y,far_at(line,age))
	for key in gone.keys():
		if gone[key]<clock: gone.erase(key)
	found.sort_custom(func(a,b): return a[0]<b[0])
	for q in found:
		if live.size()>=MOST: break
		var line: Dictionary = lines[q[1]]
		var p := point(line,q[3])
		var ok := true
		for b in live:
			if b.a.position.distance_squared_to(p)<196: ok = false
		for i in flow.parked:   # 玩家的车停在这儿，别凭空压上去
			if flow.hulls[i].position.distance_to(p)<flow.hulls[i].half+HALF+2: ok = false
		if not ok: continue
		var b := _launch(q[1],q[2],q[3])
		for car in flow.cars+flow.riders:
			if car.visible and not car.held_up and car.position.distance_to(b.a.position)<car.half+HALF+2: flow._drop(car)

func _launch(id: int, k: int, s: float) -> Bus:
	var b: Bus = _spare.pop_back() if not _spare.is_empty() else _build()
	b.id = id
	b.k = k
	b.line = lines[id]
	b.final = false
	b.ask = false
	b.ask_at = NAN
	b.dwell = -1.0
	b.gate = 0.0
	b.stuck = 0.0
	b.paid = false
	b.traded = false
	_put_at(b,s)
	b.a.speed = _limit(b.line,s)*0.8
	b.a.set_instance_shader_parameter("coat",_coat(b.line))
	b.a.set_instance_shader_parameter("plate",float(400+id*17+k))
	_letters(b)
	_fill(b)
	b.a.show()
	live.append(b)
	actors.append(b.a)
	return b

func _coat(line: Dictionary) -> Color:
	if line.n.begins_with("村村通"): return Color("d98a2b")
	if line.n.ends_with("客运") or line.n.begins_with("观景台"): return Color("e4e6e2")
	return Color(COATS[absi(hash(line.n))%COATS.size()])

# 直接摆到线路的 s 米处
func _put_at(b: Bus, s: float) -> void:
	_leave_junction(b)
	b.s = s
	b.next = 0
	while b.next<b.line.at.size() and b.line.at[b.next]<s-0.2: b.next += 1
	b.final = b.next>=b.line.at.size()
	b.light = 0
	while b.light<b.line.spans.size() and b.line.spans[b.light].y<s: b.light += 1
	b.piece = maxi(0,b.line.starts.bsearch(s)-1)
	b.room = INF
	b.pace = INF
	_pose(b,0)

func _show_crowd(b: Bus, on: bool) -> void:
	if on == (b.crowd.get_parent()!=null): return
	if on: b.a.add_child(b.crowd)
	else: b.a.remove_child(b.crowd)

func _retire(b: Bus, remember := true) -> void:
	_show_crowd(b,false)
	if remember and not b.final: late[Vector2i(b.id,b.k)] = clock-_phase(b.id)-b.k*pitch(b.id)-time_at(b.line,b.s)
	elif remember: gone[Vector2i(b.id,b.k)] = clock+900
	_leave_junction(b)
	b.a.hide()
	if b.solid:
		b.solid.queue_free()
		b.solid = null
		b.blocks.clear()
		b.steps.clear()
	live.erase(b)
	actors.erase(b.a)
	_spare.append(b)

func _build() -> Bus:
	var b := Bus.new()
	var kit := Body.kit()
	b.a = flow.new_actor()
	b.a.mesh = kit.body
	b.a.kind = "bus"
	b.a.half = HALF
	b.a.wide = Body.WIDE
	b.a.radius = Body.R
	add_child(b.a)
	b.a.hide()
	b.wheels = MeshInstance3D.new()
	b.wheels.mesh = kit.wheels
	b.a.add_child(b.wheels)
	for i in 4:
		var leaf := MeshInstance3D.new()
		leaf.mesh = kit.door
		b.a.add_child(leaf)
		b.doors.append(leaf)
	for q: Array in [["front",Vector3(0,2.69,-5.485),PI,90.0],["side",Vector3(1.262,2.55,-3.3),PI/2,60.0],["back",Vector3(0,2.66,5.565),0.0,60.0],["next",Vector3(0,2.35,-3.91),0.0,16.0]]:
		var label := Label3D.new()
		label.font = FONT
		label.font_size = 64
		label.position = q[1]
		label.rotation.y = q[2]
		label.modulate = AMBER
		label.outline_size = 0
		label.double_sided = false
		label.visibility_range_end = q[3]
		b.a.add_child(label)
		b.signs[q[0]] = label
	b.crowd = Node3D.new()   # 开到跟前才挂上，见 _show_crowd
	return b

func _write(label: Label3D, words: String, wide: float, tall: float) -> void:
	if label.text==words: return
	label.text = words
	var w := FONT.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,64).x
	label.pixel_size = minf(tall/64.0,wide/maxf(w,1))

## 线路开往哪儿
func bound(line: Dictionary) -> String: return names[line.stops[-1]]

func _letters(b: Bus) -> void:
	var goal := "回场" if b.final else bound(b.line)
	_write(b.signs.front,"%s  %s"%[b.line.n,goal],1.95,0.3)
	_write(b.signs.side,"%s  开往 %s"%[b.line.n,goal],2.2,0.2)
	_write(b.signs.back,b.line.n,1.2,0.26)
	var words := "谢谢乘坐"
	if b.next<b.line.stops.size(): words = ("%s 到了" if b.dwell>=0 else "下一站  %s")%names[b.line.stops[b.next]]
	_write(b.signs.next,words,1.42,0.17)

func _leave_junction(b: Bus) -> void:
	if not b.a.turn.is_empty(): b.a.turn.j.inside.erase(b.a)
	b.a.turn = {}
	b.a.plan = {}

func _pose(b: Bus, step: float) -> void:
	var front := point(b.line,b.s+3.4)
	var back := point(b.line,b.s-3.4)
	if front.distance_squared_to(back)<0.01: front = back+Vector3.FORWARD*0.1
	b.a.transform = Transform3D(Basis.looking_at(front-back,Vector3.UP),(front+back)/2)
	b.roll = fposmod(b.roll+step/Body.R,TAU)
	b.wheels.set_instance_shader_parameter("wheel_angle",b.roll)
	while b.piece+1<b.line.starts.size() and b.line.starts[b.piece+1]<=b.s: b.piece += 1
	b.a.edge = b.line.edges[b.piece]
	b.a.along = b.s-b.line.starts[b.piece]
	b.a.lane = flow._lanes(b.a.edge)[0]-1 if b.a.edge>=0 else 0
	if b.solid: b.solid.force_update_transform()

func _swing(b: Bus, dt: float, open: bool) -> void:
	var was := b.gate
	b.gate = move_toward(b.gate,1.0 if open else 0.0,dt/0.9)
	if was==0 and b.gate>0 or was==1 and b.gate<1: _ring(b)
	if was!=b.gate or b.doors[0].position==Vector3.ZERO: _hang(b)

func _hang(b: Bus) -> void:
	for i in 4:
		var side := -1.0 if i%2==0 else 1.0
		b.doors[i].position = Vector3(1.225+0.07*smoothstep(0,0.25,b.gate),Body.FLOOR,Body.DOORS[i/2]+side*(0.31+0.6*smoothstep(0.15,1,b.gate)))
	for shape in b.blocks: shape.disabled = b.gate>0.4
	for shape in b.steps: shape.disabled = b.gate<=0.4

func _ring(b: Bus) -> void:
	_bell.position = b.a.position+Vector3.UP*2
	if b.a.position.distance_to(world.where())<45: _bell.play()

# 车厢的墙、地板和座位：人走近了才需要
func _solidify(b: Bus) -> void:
	b.solid = StaticBody3D.new()
	b.solid.collision_layer = 1
	b.solid.collision_mask = 0
	b.solid.add_to_group(DriveVehicle.MOVING)
	var add := func(at: Vector3, size: Vector3) -> CollisionShape3D:
		var node := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		node.shape = box
		node.position = at
		b.solid.add_child(node)
		return node
	for q: Array in Body.walls(): add.call(q[0],q[1])
	for z: float in Body.DOORS: b.blocks.append(add.call(Vector3(1.21,1.45,z),Vector3(0.08,2.2,1.24)))
	for z: float in Body.DOORS:
		var ramp: CollisionShape3D = add.call(Vector3(1.6,0.155,z),Vector3(0.95,0.05,1.2))
		ramp.rotation.z = -0.43
		b.steps.append(ramp)
	b.a.add_child(b.solid)
	_hang(b)

# ───────── 开车 ─────────
## 线路里记的停车位置，和路口现在的停止线是不是同一处。并进了对面那幅路的路口，停止线会往外挪
func _agrees(line, k: int, q: Dictionary) -> bool:
	if not q.j.wide: return true
	var at: float = line.spans[k].x
	var piece: int = line.starts.bsearch(at)
	for i in range(maxi(0,piece-2),mini(line.edges.size(),piece+2)):
		if line.edges[i]==line.lights[k*3] and absf(line.starts[i]+q.along-at)<4: return true
	return false

func _plan(b: Bus) -> Dictionary:
	var e: int = b.line.lights[b.light*3]
	var out: int = b.line.lights[b.light*3+1]
	flow.cross.learn(e>>1)
	var q: Dictionary = flow.cross.entries.get(e,{})
	if q.is_empty() or not _agrees(b.line,b.light,q): return {}
	var span: Vector2 = b.line.spans[b.light]
	var pts := PackedVector2Array()
	var far := PackedFloat32Array()
	var length := maxf(0.5,span.y-span.x)
	for i in 21:
		var p := point(b.line,span.x+length*i/20)
		pts.append(Vector2(p.x,p.z))
		far.append(length*i/20)
	var to: Junctions.Arm = q.arm
	for arm: Junctions.Arm in q.j.arms:
		for road: Junctions.Road in arm.roads:
			if road.chain.has(out): to = arm
	return {points=pts,far=far,length=length,edge=out,along=0.0,kind=b.line.lights[b.light*3+2],to=to,side=0.0,j=q.j,from=q.arm,lane=flow._lanes(out)[0]-1,q=q}

func _drive(b: Bus, dt: float, at: Vector3) -> void:
	var a := b.a
	if b.dwell>=0:
		_wait(b,dt,at)
		return
	_swing(b,dt,false)
	if b.gate>0:
		a.speed = 0
		return
	var line := b.line
	var end: float = line.far[-1]-HALF
	var target := _limit(line,b.s)*(0.8 if flow.rush() else 1.0)
	var room := end-b.s
	if not b.final: room = minf(room,maxf(0,line.at[b.next]-b.s))
	if b.ask and a.turn.is_empty() and (b.light>=line.spans.size() or line.spans[b.light].x-b.s>HALF+2 or line.spans[b.light].x-b.s<-HALF):
		if is_nan(b.ask_at): b.ask_at = b.s+a.speed*a.speed/2.2+0.5
		room = minf(room,maxf(0,b.ask_at-b.s))
		if b.ask_at-b.s<0.1:
			_open_up(b)
			return
	target = minf(target,sqrt(2*1.15*room)+0.25)
	# 路口
	var held := false
	if b.light<line.spans.size():
		var span: Vector2 = line.spans[b.light]
		if a.turn.is_empty():
			var left := span.x-b.s-HALF-0.3
			if left<55 and left>-0.6:
				if a.plan.is_empty(): a.plan = _plan(b)
				if not a.plan.is_empty() and b.stuck<40 and not flow._may_enter(a,a.plan.q,left):
					held = true
					target = minf(target,sqrt(6*maxf(0,left)))
					room = minf(room,maxf(0,left))
			if b.s>=span.x:
				if a.plan.is_empty(): a.plan = _plan(b)
				if a.plan.is_empty(): b.light += 1
				else:
					a.turn = a.plan
					a.plan = {}
					a.turn.j.inside[a] = true
		if not a.turn.is_empty():
			a.turn_at = b.s-span.x
			if b.s>=span.y:
				_leave_junction(b)
				b.light += 1
	var line_left := _bare_light(b)
	if line_left<room and b.stuck<40:
		held = true
		room = maxf(0,line_left)
		target = minf(target,sqrt(6*room))
	# 广场中段那条斑马线有自己的灯，返回的是按 2.1 米半车长算的距离
	var zebra: float = flow.neighborhood.stop_distance(a)-(HALF-2.1)-2.5
	if zebra<room:
		held = true
		room = maxf(0,zebra)
		target = minf(target,sqrt(6*room))
	# 前车和行人：隔三帧看一眼，中间按开过的路扣掉
	if (Engine.get_physics_frames()+a.get_instance_id())%3==0: _look(b,at)
	target = minf(target,b.pace)
	room = minf(room,b.room)
	a.speed = move_toward(a.speed,target,dt*(7.0 if target<a.speed-1.5 else 2.2 if target<a.speed else 1.25))
	var step := minf(a.speed*dt,maxf(0,room))
	if step<=0: a.speed = 0
	a.waited = a.waited+dt if a.speed<0.3 else 0.0
	if a.speed<0.3 and not held: held = zebra<90 or _red_ahead(b)   # 跟在等灯的车后面，不算堵
	b.stuck = b.stuck+dt if a.speed<0.3 and not held else maxf(0,b.stuck-dt) if a.speed>1 else b.stuck
	b.room -= step
	b.s += step
	if step>0: _pose(b,step)
	if not b.final and line.at[b.next]-b.s<0.06:
		b.ask = false
		b.ask_at = NAN
		_open_up(b)
	elif b.s>=end-0.1:
		if b==aboard: _open_up(b)
		else: _retire(b)

# 对面那幅路并进来的路口，线路里没记它的灯，照路口自己的停止线停。返回离停止线多远，不用停是 INF
func _bare_light(b: Bus) -> float:
	var a := b.a
	if not a.turn.is_empty() or a.edge<0: return INF
	flow.cross.learn(a.edge>>1)
	var q: Dictionary = flow.cross.entry(a.edge,a.along)
	if q.is_empty() or not q.j.wide: return INF
	if b.light<b.line.spans.size() and b.line.lights[b.light*3]==a.edge and _agrees(b.line,b.light,q): return INF
	var left: float = q.along-a.along-HALF-0.3
	if left>55 or left<-0.6: return INF
	var state: Array = flow.cross.light(q.j,q.arm.group)
	if state[0]==2 or state[0]==1 and left>a.speed*a.speed/9: return left
	var side: float = (Vector2(a.position.x,a.position.z)-q.j.center).dot(q.arm.right)
	if left<a.speed*0.7+3 and flow.cross.busy(q.arm,q.j,side,a.wide+1.8): return left
	return INF

# 前面九十米内的灯不让走
func _red_ahead(b: Bus) -> bool:
	if b.a.edge>=0:
		var bare: Dictionary = flow.cross.entry(b.a.edge,b.a.along)
		if not bare.is_empty() and bare.j.wide and flow.cross.light(bare.j,bare.arm.group)[0]!=0: return true
	if b.light>=b.line.spans.size() or b.line.spans[b.light].x-b.s>90: return false
	var q: Dictionary = flow.cross.entries.get(b.line.lights[b.light*3],{})
	return not q.is_empty() and flow.cross.light(q.j,q.arm.group,b.line.lights[b.light*3+2]==Junctions.LEFT)[0]!=0

func _open_up(b: Bus) -> void:
	b.dwell = 0.0
	b.dropped = false
	b.a.speed = 0
	b.traded = false
	_letters(b)
	if b==aboard and not b.ask and not b.final:
		called.emit(b.line.stops[b.next])
		world.notice.emit(("终点站 %s 到了，请从后门下车" if b.next==b.line.stops.size()-1 else "%s 到了，请从后门下车")%names[b.line.stops[b.next]])

# 停在站上：开门，上下客，关门。门口有人、有人正赶过来，就再等等
func _wait(b: Bus, dt: float, at: Vector3) -> void:
	b.dwell += dt
	var here := b.a.transform.affine_inverse()*at
	var doorway := here.x>0.75 and here.x<1.75 and absf(here.y)<2.5 and (absf(here.z-Body.DOORS[0])<0.95 or absf(here.z-Body.DOORS[1])<0.95)
	var station := not b.ask and not b.final
	var stay := (DWELL if station else 7.0)-1.0
	var last: bool = station and b.next==b.line.stops.size()-1
	if doorway: stay = maxf(stay,b.dwell+1.5)
	elif b!=aboard and not b.dropped and here.x>1.2 and here.x<7 and absf(here.z)<13: stay = maxf(stay,minf(26,b.dwell+1.5))
	if last and b==aboard: stay = maxf(stay,25)
	if b.s>=b.line.far[-1]-HALF-0.2 and b==aboard: stay = INF
	if station and not b.traded and b.gate==1 and b.dwell>1.8:
		b.traded = true
		_trade(b,last)
	_swing(b,dt,b.dwell<stay)
	if b.dwell<stay or b.gate>0: return
	b.dwell = -1.0
	if b.s>=b.line.far[-1]-HALF-0.2:
		_retire(b)
		return
	if b.ask:
		b.ask = false
		b.ask_at = NAN
	elif station:
		b.next += 1
		b.final = b.next>=b.line.stops.size()
	_letters(b)
	b.stuck = 0
	if b==aboard and b.next<b.line.stops.size(): world.notice.emit("%s　下一站 %s"%[b.line.n,names[b.line.stops[b.next]]])

func _look(b: Bus, at: Vector3) -> void:
	var a := b.a
	b.room = INF
	b.pace = INF
	var far: float = HALF+a.speed*1.7+7
	var nose := point(b.line,b.s+HALF+6)
	var ahead := -a.basis.z
	var straight := (point(b.line,b.s+far)-a.position).normalized().dot(ahead)>0.9985
	var others: Array = flow._around(nose)
	var walkers: Array = flow._around(nose,flow._crowds)
	var who_stops := [null]   # 匿名函数里改不了外面的局部变量，装在数组里带出来
	var note := func(gap: float, lead: float, who: Node3D) -> void:
		var v := sqrt(maxf(0,lead*lead+6*(gap-1.4)))
		if v<b.pace:
			b.pace = v
			who_stops[0] = who
		b.room = minf(b.room,gap-0.9)
	var path := PackedVector2Array()
	var heading := PackedVector2Array()
	if not straight:
		var s := HALF
		while s<far:
			var p := point(b.line,b.s+s)
			var q := point(b.line,b.s+s+1)
			path.append(Vector2(p.x,p.z))
			heading.append(Vector2(q.x-p.x,q.z-p.z).normalized())
			s += 1.6
	# 返回车头前面多远碰上，没碰上是 INF
	var meet := func(p: Vector3, wide: float, half: float, f: Vector2) -> float:
		if straight:
			var v := p-a.position
			var front := v.dot(ahead)
			var c := absf(f.dot(Vector2(ahead.x,ahead.z))) if half>0 else 1.0
			var n := sqrt(maxf(0,1-c*c))
			if front<=0 or front>far+half or absf(v.dot(a.basis.x))>Body.WIDE+wide*c+half*n+0.25: return INF
			return front-HALF-half*c-wide*n
		for i in path.size():
			var v := Vector2(p.x,p.z)-path[i]
			if half>0:
				if absf(v.dot(f))<half+Body.WIDE*absf(f.cross(heading[i]))+0.2 and absf(v.cross(f))<wide+Body.WIDE+0.2: return i*1.6
			elif v.length()<Body.WIDE+wide: return i*1.6-0.5
		return INF
	for o in others:
		if o==a or absf(o.position.y-a.position.y)>2.5: continue
		if (o.position-a.position).dot(ahead)<-1: continue
		var f := Vector2(-o.basis.z.x,-o.basis.z.z)
		var lead := f.dot(Vector2(ahead.x,ahead.z))
		# 乡下窄路会车，各让一半，不顶牛
		if o.kind=="bus" and lead<-0.5: continue
		if o.kind=="bus" and lead<0.5 and b.stuck>12 and o.get_instance_id()>a.get_instance_id(): continue
		var gap: float = meet.call(o.position,o.wide,o.half,f)
		if gap<INF: note.call(gap,o.speed*maxf(0,lead),o)
	for w in walkers:
		if absf(w.position.y-a.position.y)>2.5: continue
		var gap: float = meet.call(w.position,0.45,0.0,Vector2.ZERO)
		if gap<INF: note.call(gap,0.0,null)
	if b!=aboard and absf(at.y-a.position.y)<2.5:
		var gap: float = meet.call(at,1.6 if player.riding else 0.55,0.0,Vector2.ZERO)
		if gap<INF: note.call(gap-(1.5 if player.riding else 0.0),0.0,null)
	# 被一辆不动的车堵久了，让它离场，免得整条线堵死
	var blocker = who_stops[0]
	# 只清街上的车流，玩家停的车、爸妈接送的车不能动
	if b.stuck>22 and blocker and not blocker.held_up and blocker.speed<0.2 and (blocker in flow.cars or blocker in flow.riders):
		# 人正看着就再等等，别在眼前凭空消失
		var v: Vector3 = blocker.position-at
		if b.stuck<60 and v.length()<70 and v.normalized().dot(-player.cam.global_basis.z)>0.5: return
		flow._drop(blocker)
		b.stuck = 0

# ───────── 乘客 ─────────
## 原点在座面或地板上，座位跟车走。
static func figure(parent: Node3D, outfit: Dictionary, pose: String) -> void:
	var body := MeshInstance3D.new()
	parent.add_child(body)
	var limbs: Array[MeshInstance3D] = Models.pedestrian(body,outfit,75)
	Models.walk_cycle(limbs,0.6,0.0)
	if pose=="坐":
		body.position.y = -0.846+0.09
		for i in [1,3]:
			limbs[i].rotation.x = PI/2
			limbs[i].get_child(0).rotation.x = -PI/2
		for i in [0,2]:
			limbs[i].rotation.x = 0.62
			limbs[i].get_child(0).rotation.x = 0.95
	elif pose=="开":
		body.position.y = -0.846+0.09
		for i in [1,3]:
			limbs[i].rotation.x = PI/2-0.15
			limbs[i].get_child(0).rotation.x = -PI/2+0.35
		for i in [0,2]:
			limbs[i].rotation = Vector3(0.95,0,0.0)
			limbs[i].get_child(0).rotation.x = 0.55
	else:
		limbs[2].rotation = Vector3(2.75,0,0.12)
		limbs[2].get_child(0).rotation.x = 0.35

func _look_for(seed_id: int) -> int:
	return [0,3,4,5,1,6,9,12,14,15,19,24][absi(seed_id)%12]%flow.looks.size()

# 先记下是谁、什么姿势，模样由 _dress 看远近再给
func _cast(b: Bus, node: MeshInstance3D, look: int, pose: String) -> void:
	node.set_meta("role",[look,pose])
	b.todo.append(node)

# 车近了把定格的乘客换成真人，远了换回来。真人一帧最多做两个，免得车一靠近就顿一下
func _dress(b: Bus, d: float) -> void:
	var close := b==aboard or d<ALIVE+(4.0 if b.close else 0.0)
	if close!=b.close:
		b.close = close
		b.todo = b.crowd.get_children()
	var made := 0
	for i in range(b.todo.size()-1,-1,-1):
		var node = b.todo[i]
		if is_instance_valid(node) and not node.is_queued_for_deletion():
			var role: Array = node.get_meta("role")
			var outfit: Dictionary = flow.looks[role[0]][0]
			var real: Node3D = node.get_node_or_null("真人")
			if close:
				if made==2: return
				if not real:
					made += 1
					real = Node3D.new()
					real.name = "真人"
					node.add_child(real)
					_alive(real,outfit,role[1])
				node.mesh = null
			else:
				var shape := still.mesh(role,_alive.bind(outfit,role[1]))
				if not shape: continue
				node.mesh = shape
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if real: real.queue_free()
		b.todo.remove_at(i)

# 当场把骨架摆好，不等下一帧
static func _alive(parent: Node3D, outfit: Dictionary, pose: String) -> void:
	figure(parent,outfit,pose)
	var view := parent.get_child(0).get_node("人群底模")
	view.build()
	view.act()
	view.actor.suit.follow()

func _place_rider(b: Bus, place: int, seed_id: int) -> void:
	var node := MeshInstance3D.new()
	node.visibility_range_end = 75
	if place<100:
		var q: Array = Body.SEATS[place]
		_cast(b,node,_look_for(seed_id),"坐")
		node.position = Vector3(q[0],Body.FLOOR+Body.SIT,q[1]+0.02)
	else:
		var q: Array = Body.STANDS[place-100]
		_cast(b,node,_look_for(seed_id),"站")
		node.position = Vector3(q[0],Body.FLOOR,q[1])
		node.rotation.y = PI/2 if q[0]<0 else -PI/2
	node.scale = Vector3.ONE*(0.93+0.01*(absi(seed_id/7)%8))
	b.crowd.add_child(node)
	b.riders[place] = node

func _crowding() -> float:
	var h := world.day_night.hour
	if flow.rush(): return 0.85
	if h<6 or h>=22: return 0.12
	return 0.5 if h>=9 and h<20 else 0.32

func _fill(b: Bus) -> void:
	for node in b.crowd.get_children(): node.queue_free()
	b.riders.clear()
	b.todo.clear()
	if not b.final:
		var share := _crowding()*(0.5 if b.line.own else 1.0)
		for i in Body.SEATS.size():
			var h := absi(hash(Vector3i(b.id,b.k,i)))
			if h%100<share*100: _place_rider(b,i,h/100)
		if share>0.7:
			for i in Body.STANDS.size():
				var h := absi(hash(Vector3i(b.id,b.k,i+50)))
				if h%100<55: _place_rider(b,100+i,h/100)
	var driver := MeshInstance3D.new()
	_cast(b,driver,3,"开")
	driver.position = Vector3(-0.68,0.86,-4.46)
	driver.visibility_range_end = 75
	b.crowd.add_child(driver)

# 到站：车里下几个人，站台上等的人上来
func _trade(b: Bus, last: bool) -> void:
	var out := b.riders.keys()
	out.shuffle()
	var count := out.size() if last else mini(out.size(),flow.rng.randi_range(0,3))
	for i in count:
		b.riders[out[i]].queue_free()
		b.riders.erase(out[i])
		if i<4: flow.alight(b.a.transform*Vector3(1.7+0.35*(i%2),0,Body.DOORS[1]+0.5*(i-1)),b.a.edge)
	if not last: stops.board(b,b.line.stops[b.next])
	if b==aboard: _refresh_spots()

## 站台上的人走到门口上了车
func welcome(b: Bus) -> void:
	for i in Body.SEATS.size():
		if b.riders.has(i) or b==aboard and i==seat: continue
		_place_rider(b,i,flow.rng.randi())
		if b==aboard: _refresh_spots()
		return

# ───────── 人在车上 ─────────
static func inside(p: Vector3) -> bool:
	return absf(p.x)<1.16 and p.z>-5.45 and p.z<5.5 and p.y>-0.9 and p.y<2.2

func _enter(b: Bus) -> void:
	aboard = b
	b.paid = false
	_unpaid = 0
	for lamp in _lamps: b.a.add_child(lamp)
	_refresh_spots()
	boarded.emit(b.line)
	var fare := _fare(b)
	world.notice.emit("%s　开往 %s　%s"%[b.line.n,bound(b.line),"对准投币机按 E 投币 %d 元"%fare if fare>0 else "请坐稳扶好"])

func _leave() -> void:
	aboard.dropped = true
	stand(false)
	for lamp in _lamps:
		if lamp.get_parent(): lamp.get_parent().remove_child(lamp)
	for node in _spots: node.queue_free()
	_spots.clear()
	aboard = null
	left_bus.emit()

## 学龄前的孩子跟着大人免费，没开生存玩法不收钱
func _fare(b: Bus) -> int:
	return 0 if not player.life.data.enabled or player.baby or player._cam_y<1.0 else b.line.fare

func pay() -> void:
	if not aboard or aboard.paid: return
	var fare := _fare(aboard)
	if player.life.data.cash<fare:
		world.notice.emit("钱不够　师傅摆摆手：下回补上，先上来吧")
	else:
		player.life.data.cash -= fare
		world.notice.emit("嘀——　已投 %d 元"%fare if fare>0 else "不用投币，请往里走")
	aboard.paid = true
	_bell.play()
	_refresh_spots()

func _refresh_spots() -> void:
	for node in _spots: node.queue_free()
	_spots.clear()
	if not aboard: return
	if not aboard.paid: _spots.append(Spot.make(aboard.a,Vector3(0,Body.FLOOR,-4.9),Vector3(0.38,1.15,0.36),"投币 %d 元"%_fare(aboard) if _fare(aboard)>0 else "免费乘车",pay))
	_spots.append(Spot.make(aboard.a,Vector3(0.62,Body.FLOOR+0.95,1.12),Vector3(0.16,0.5,0.16),"请师傅靠边停一下",_ask))
	for i in Body.SEATS.size():
		if aboard.riders.has(i): continue
		var q: Array = Body.SEATS[i]
		_spots.append(Spot.make(aboard.a,Vector3(q[0],Body.FLOOR+0.02,q[1]+0.02),Vector3(0.44,1.0,0.6),"坐下",sit.bind(i)))

func _ask() -> void:
	if not aboard or aboard.dwell>=0: return
	aboard.ask = true
	world.notice.emit("师傅：好嘞，前头能停就停")

func sit(i: int) -> void:
	if not aboard or aboard.riders.has(i) or player.locked: return
	seat = i
	player.held = true
	var q: Array = Body.SEATS[i]
	rel = Vector3(q[0],Body.FLOOR+Body.SIT+player._cam_y*0.47,q[1]+0.02)
	player.sunk = player._cam_y*0.53-Body.SIT
	player.hint.emit("起身　　回车眯到下一站")
	sat.emit()

func stand(place := true) -> void:
	if seat<0: return
	if place and aboard:
		var q: Array = Body.SEATS[seat]
		rel = Vector3(0.02 if q[0]<0.6 or q[1]>0 else 0.3,Body.FLOOR+0.03,clampf(q[1],-3,4.45))
		player.global_position = aboard.a.global_transform*rel
		player.cam.position = Vector3(0,player._cam_y,0)
	seat = -1
	player.held = false
	player.sunk = 0.0
	player.hint.emit("")
	sat.emit()

## 坐着打个盹，睁眼就快到站了。跟着导航坐车的，睡到该下车的那站
func nap() -> void:
	if napping or player.locked: return
	if stops.sitting:
		stops.doze()
		return
	if seat<0 or not aboard or aboard.final: return
	var b := aboard
	var goal := b.next+(1 if b.dwell>=0 else 0)
	var wish: int = guide.get("off",-1)
	if wish>=0 and guide.get("line",-1)==b.id and wish>=goal: goal = wish
	if goal>=b.line.at.size(): return
	var to: float = b.line.at[goal]-70.0
	if to<=b.s+5:
		world.notice.emit("%s 马上就到"%names[b.line.stops[goal]])
		return
	napping = true
	world.dozing = true
	await world._fade(1.0,0.5)
	if aboard==b and seat>=0:
		pass_time(time_at(b.line,to)-time_at(b.line,b.s),(to-b.s)/1000/(45.0 if b.line.own else 25.0))
		b.dwell = -1.0
		b.gate = 0.0
		_hang(b)
		_put_at(b,to)
		b.a.speed = 0
		_letters(b)
		for other: Bus in live.duplicate():
			if other!=b: _retire(other,false)
		_carry(0.0)
		_last = Vector2.INF
		for i in 3: await get_tree().physics_frame
		world.city.follow(player.global_position)
		await get_tree().create_timer(0.35,false).timeout
		if aboard==b: world.notice.emit("眯了一觉　前方到站 %s"%names[b.line.stops[b.next]])
	await world._fade(0.0,0.6)
	napping = false
	world.dozing = false

## 睡过去了：车都往前开 seconds 秒，天色走 hours 小时。
## 游戏里一天只有二十来分钟，照真的秒数拨天色，进趟城要过两天，所以按现实里坐这段路要多久算
func pass_time(seconds: float, hours: float) -> void:
	clock += seconds
	if world.day_night.running: world.day_night.advance_time(hours)

## 坐在车上或站台长椅上
func seated() -> bool: return seat>=0 or stops.sitting!=null

func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo or get_tree().paused or napping: return
	if seat<0 and not stops.sitting: return
	var key: Key = player.secondary_keys.get(e.physical_keycode,e.physical_keycode)
	if key in [KEY_ENTER,KEY_KP_ENTER]: nap()
	elif key in [KEY_E,KEY_W,KEY_A,KEY_S,KEY_D,KEY_SPACE,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]:
		if seat>=0: stand()
		else: stops.stand()
	else: return
	get_viewport().set_input_as_handled()

# 车动完以后把人带上：站着的按自己在车厢里的位置，坐着的眼睛钉在座位上
func _carry(dt: float, turn := 0.0) -> void:
	var g := aboard.a.global_transform
	if seat>=0: player.carried(g*rel,turn,dt)
	else:
		player.global_position = g*rel
		if turn!=0:
			player._yaw += turn
			player.body_yaw += turn
			player._look()
	if seat>=0 and not player.baby: player._avatar.hide()
	_moved = world.where()

## 跟着走的行程，由 出行.gd 填：line 是要坐的线，off 是第几站下
var guide := {}

func tick(dt: float, center: Vector2) -> void:
	clock += dt
	var at := world.where()
	var initial := _last.distance_to(center)>260
	_last = center
	if aboard:
		# 传送、读档、入梦：人已经不在车上了
		if player.locked and not napping or at.distance_to(_moved)>2.5 or player.riding: _leave()
		elif seat<0:
			rel = aboard.a.global_transform.affine_inverse()*player.global_position
			if not inside(rel): _leave()
	if initial:
		for b: Bus in live.duplicate():
			if b!=aboard: _retire(b,false)
	for b: Bus in live.duplicate():
		var beat: int = 1 if b==aboard else flow.beats(b.a,at)
		if beat==0: continue
		var before := b.a.rotation.y
		_drive(b,dt*beat,at)
		if b==aboard:
			if b in live: _carry(dt,angle_difference(before,b.a.rotation.y))
			else: _leave()
		if not b in live: continue
		var d := b.a.position.distance_to(at)
		if b!=aboard and Vector2(b.a.position.x,b.a.position.z).distance_to(center)>FAR:
			_retire(b)
			continue
		if d<CROWD or d>CROWD+8: _show_crowd(b,d<CROWD)
		if b.crowd.get_parent(): _dress(b,d)
		if d<30 and not b.solid: _solidify(b)
		elif d>45 and b.solid:
			b.solid.queue_free()
			b.solid = null
			b.blocks.clear()
			b.steps.clear()
		flow._shine(b.a)
		if not aboard and b.solid and b.gate>0.4 and not player.locked and not player.riding and not player.flying:
			rel = b.a.global_transform.affine_inverse()*player.global_position
			if inside(rel) and rel.x<1.0 and rel.y>0.1:
				_enter(b)
				_moved = at
	_timer -= dt
	if initial or _timer<=0:
		_timer = 0.5
		_spawn(center,initial)
		_pave(center)
	stops.tick(dt,at,initial)
	_sound(at)
	if aboard:
		var dark := world.day_night.sun_height<4
		for lamp in _lamps: lamp.visible = dark
		if not aboard.paid and aboard.dwell<0:
			_unpaid += dt
			if _unpaid>12 and _fare(aboard)>0:
				_unpaid = -40
				world.notice.emit("师傅：后头那位，上车投币 %d 元啊"%_fare(aboard))

func _sound(at: Vector3) -> void:
	var near: Bus = aboard
	var best := 55.0
	if not near:
		for b in live:
			var d := b.a.position.distance_to(at)
			if d<best:
				best = d
				near = b
	if not near:
		_hum.stop()
		return
	_hum.position = near.a.position+Vector3.UP
	if not _hum.playing: _hum.play()
	_hum.pitch_scale = 0.6+near.a.speed*0.06
	_hum.volume_db = (-24 if near==aboard else -17)+minf(near.a.speed,10)*0.5

static func _wave(length: float, make: Callable, loop: bool) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.mix_rate = 22050
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	var n := int(length*22050)
	var data := PackedByteArray()
	data.resize(n*2)
	for i in n: data.encode_s16(i*2,clampi(roundi(make.call(i/22050.0)*32000),-32767,32767))
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = n
	return wav

static func _motor() -> AudioStreamWAV:
	return _wave(1.0,func(t: float) -> float: return 0.16*sin(TAU*70*t)+0.09*sin(TAU*140*t+sin(TAU*3*t))+0.05*sin(TAU*427*t)+0.03*sin(TAU*611*t),true)

static func _chime() -> AudioStreamWAV:
	return _wave(0.9,func(t: float) -> float:
		var v := sin(TAU*988*t)*exp(-7*t)
		if t>0.28: v += sin(TAU*784*(t-0.28))*exp(-6*(t-0.28))
		return v*0.3,false)

# ───────── 路网里缺的几段路 ─────────
func _pave(center: Vector2) -> void:
	for pts: PackedVector3Array in _roads:
		var q: Array = _roads[pts]
		var box: AABB = q[0]
		var near := Rect2(box.position.x,box.position.z,box.size.x,box.size.z).grow(260).has_point(center)
		if near and not q[1]:
			q[1] = _strip(pts)
			add_child(q[1])
		elif not near and q[1]:
			q[1].queue_free()
			q[1] = null

static func _strip(pts: PackedVector3Array) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var rows := []
	for i in pts.size():
		var a := pts[maxi(i-1,0)]
		var b := pts[mini(i+1,pts.size()-1)]
		var d := Vector2(b.x-a.x,b.z-a.z).normalized()
		var side := Vector3(-d.y,0,d.x)*4.0
		rows.append([pts[i]-side-pts[0]+Vector3.UP*0.035,pts[i]+side-pts[0]+Vector3.UP*0.035])
	for i in rows.size()-1:
		for p: Vector3 in [rows[i][0],rows[i+1][0],rows[i+1][1],rows[i][0],rows[i+1][1],rows[i][1]]: st.add_vertex(p)
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("4a4d50")
	mat.roughness = 0.95
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = mat
	node.position = pts[0]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node
