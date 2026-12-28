extends Node3D
## 每天两趟的奶罐车：上午十点、下午六点顺农场路开进牧场，倒到奶罐边上。接管、开阀、看着满了关阀、收管，车再开走，
## 过两个钟头到水岸乳品厂；厂里「接奶罐车」那件活接的就是这一车。你不在跟前，乌兰自己装。
## 坐标是牧场自己的。车头朝 +Z，原点在车底当中。
const Hall := preload("res://脚本/厂房内景.gd")
const Book := preload("res://脚本/农场账.gd")
const Carry := preload("res://脚本/搬货.gd")
const Art := preload("res://脚本/农场造型.gd")
const IN := [Vector3(-60,0,12),Vector3(24,0,12.2),Vector3(31,0,12)]
const BACK := [Vector3(25,0,10.5),Vector3(20.5,0,6.5),Vector3(18.0,0,1.5),Vector3(17.6,0,-4)]
const OUT := [Vector3(17.2,0,3),Vector3(13.5,0,8.6),Vector3(6,0,12),Vector3(-60,0,12),Vector3(-245,0,12)]
const START := Vector3(-245,0,12)
const PARK := Vector3(17.6,0,-4)
const OUTLET := Vector3(13.6,0.55,-5.95)      ## 奶罐南头的出奶口
const HOOK := Vector3(14.75,0.62,-5.7)        ## 管头平时挂这儿
const SPEED := 8.0
const FILL := 14.0           ## 装满一车多少秒
const PATIENCE := 45.0       ## 等你多久，没人动手乌兰就自己接

var area                     # 奶牛牧场.gd
var farm
var player: Player
var state := ""              # 空的没来；来、倒、停、走
var step := "接"             # 停着时：接、开、灌、拔、挂、完
var full := 0.0
var kg := 0.0
var mine := false            # 这一车是不是你动手装的
var spilt := false
var _car: Node3D
var _way := []
var _speed := 0.0
var _wait := 0.0
var _stuck := 0.0
var _trip_id := -1   # 发车才写入存档，装车中读档可重新接车
var _end: MeshInstance3D
var _pipe := MeshInstance3D.new()
var _drawn := Vector3.INF
var _gauge: Label3D
var _spots := []

func setup(owner_area) -> void:
	area = owner_area
	farm = area.farm
	player = area.player
	name = "运奶车"
	area.add_child(self)
	_car = Hall.tanker()
	add_child(_car)
	for e: float in [-1,1]: Carry.text(_car,"水岸乳品　鲜奶",Vector3(e*1.09,1.95,-1.2),0.42,Color("2f6fae"),e*PI/2,70)
	# 奶罐南头：阀、挂管头的钩子
	var s := Shaper.quick()
	s.tube(OUTLET+Vector3(0,0,-0.3),OUTLET+Vector3(0,0,0.1),0.06,0.06,12,Shaper.CHROME,Color("c8d0d4"),true)
	s.tube(OUTLET+Vector3(0,0.07,-0.02),OUTLET+Vector3(0,0.34,-0.02),0.014,0.014,8,Shaper.METAL,Art.IRON,true)
	s.tube(OUTLET+Vector3(-0.13,0.34,-0.02),OUTLET+Vector3(0.13,0.34,-0.02),0.02,0.02,8,Shaper.PAINT,Color("d2261c"),true)
	s.box(HOOK.x-0.05,0,HOOK.z-0.05,HOOK.x+0.05,1.1,HOOK.z+0.05,Shaper.METAL,Art.IRON)
	add_child(s.build("出奶口"))
	_end = Art.show(head_mesh(),60)
	add_child(_end)
	add_child(_pipe)
	_pipe.visibility_range_end = 70
	_gauge = Carry.text(self,"",OUTLET+Vector3(0,0.75,0.03),0.13,Color("ffffff"),0,16)
	_spots = [
		area.spot(HOOK-Vector3(0,0.2,-0.1),Vector3(0.6,0.7,0.6),_hook_words,_hook,self),
		area.spot(OUTLET-Vector3(0,0.15,0),Vector3(0.6,0.7,0.5),_valve_words,_valve,self),
		area.spot(Vector3(0,0.55,-3.8),Vector3(1.3,1.0,0.8),_port_words,_port,_car)]
	_put_car(false)
	_end.position = HOOK
	_draw_pipe()

static func head_mesh() -> Mesh:
	return Art.kept("奶管头",func(s: Shaper) -> void: s.tube(Vector3(0,0,-0.14),Vector3(0,0,0.14),0.075,0.075,14,Shaper.CHROME,Color("cfd5d7"),true))

func milk() -> Dictionary: return farm.book().milk
## 眼下是哪一趟：日子×2，下午那趟加一；不到点是 -1
func trip() -> int:
	var h: float = farm.day.hour
	for i in Book.TRUCK.size(): if h>=Book.TRUCK[i] and h<Book.TRUCK[i]+3: return farm.day.date*2+i
	return -1

func _put_car(on: bool) -> void:
	_car.visible = on
	for b in _car.find_children("*","CollisionShape3D",true,false): b.set_deferred("disabled",not on)

## 奶装走了，记一趟
func _ship(amount: float, own: bool, trip_id := -1, queued := false) -> void:
	var id := _trip_id if trip_id<0 else trip_id
	var life = player.life
	var now := floori(farm.now())
	Book.milk_arrivals(life,farm.now(),true)
	if queued: Book.milk_load(life,id,now,floori(farm.now()+Book.HAUL),amount,own)
	else: Book.milk_ship(life,id,now,floori(farm.now()+Book.HAUL),amount,own)

func depart_pending() -> void:
	var id := Book.pending_milk(player.life)
	if id>=0: Book.milk_depart(player.life,id,floori(farm.now()),floori(farm.now()+Book.HAUL))

func _crew_fill(id: int) -> void:
	if id<0 or id<=milk().last or id/2!=farm.day.date: return
	var excluded := []
	for i in area.cows.size():
		if area.cows[i].stall>=0: excluded.append(i)
	Book.crew_milk(player.life,farm.day.date,"早奶" if id%2==0 else "晚奶",area.HERD,excluded)

## 不管人在不在都要管：到点没人看着，乌兰和老胡自己就装走了
func pass_time() -> void:
	if state!="" : return
	if Book.pending_milk(player.life)>=0:
		if not area.near: depart_pending()
		return
	var m := milk()
	var h: float = farm.day.hour
	var due: int = farm.day.date*2-1
	for i in Book.TRUCK.size(): if h>=Book.TRUCK[i]+(0.5 if not area.near else 3.0): due = farm.day.date*2+i
	if m.last>=due: return
	if m.last<0:
		m.last = due       # 头一回来，不补以前的
		return
	_crew_fill(due)
	_ship(m.tank,false,due)

func tick(dt: float) -> void:
	var m := milk()
	if state=="" and Book.pending_milk(player.life)>=0:
		state = "走"
		step = "完"
		_way = OUT.duplicate()
		_car.position = PARK
		_car.rotation.y = 0
		_speed = 0
		_stuck = 0
		_put_car(true)
	if state=="" and trip()>m.last and farm.day.hour<Book.TRUCK[trip()%2]+2.0:
		_trip_id = trip()
		state = "来"
		step = "接"
		full = 0
		mine = false
		spilt = false
		_way = IN.duplicate()
		_car.position = START
		_car.rotation.y = PI/2
		_speed = 0
		_stuck = 0
		_put_car(true)
		farm.say("奶罐车来了，顺着农场路往牧场开呢",4)
	match state:
		"来":
			if _drive(dt,1.0):
				state = "倒"
				_way = BACK.duplicate()
		"倒":
			if _drive(dt,-1.0):
				state = "停"
				_wait = 0
				_crew_fill(_trip_id)
				kg = m.tank
				_car.rotation.y = 0
				Foley.play(self,Foley.WOOD,-8.0,0.7,PARK)
				if farm.on("牧场"): farm.say("乌兰：老胡的车倒好了，去把奶管接上！",5)
		"停": _load(dt)
		"走":
			if _drive(dt,1.0): gone()
	_draw_pipe()
	_gauge.text = "阀开着　%d%%"%roundi(minf(full,1)*100) if step=="灌" else ""

## 顺着 _way 开，way 是 1 往前、-1 往后；前头有人有车就等着
func _drive(dt: float, way: float) -> bool:
	if _way.is_empty(): return true
	var to: Vector3 = _way[0]
	var d := to-_car.position
	d.y = 0
	var ahead := d.normalized()
	var block := false
	for p in [area.mine(),area.to_local(farm.areas["场部"].trike.global_position)]:
		var gap: Vector3 = p-_car.position
		var along := gap.dot(ahead)
		if along>0 and along<(10.0 if way>0 else 5.8) and (gap-ahead*along).length()<(2.1 if way>0 else 1.7) and absf(gap.y)<2.5: block = true
	_stuck = _stuck+dt if block else 0.0
	if _stuck>3 and _stuck-dt<=3: farm.say("老胡从车窗探出头：劳驾，让一让！",3)
	if _stuck>60:            # 实在过不去，这趟就停在路口装
		gone()
		return false
	var near_end: bool = _way.size()==1 and d.length()<8
	var top := SPEED if way>0 else 2.2
	if state=="来" and _way.size()<3: top = 4.5
	if state=="走" and _way.size()>3: top = 3.0
	if near_end and state!="走": top = maxf(0.8,d.length()*0.6)
	_speed = move_toward(_speed,0.0 if block else top,dt*(9.0 if block else 2.5))
	_car.position = _car.position.move_toward(Vector3(to.x,0,to.z),_speed*dt)
	if d.length()>0.4: _car.rotation.y = lerp_angle(_car.rotation.y,atan2(ahead.x*way,ahead.z*way),1-exp(-dt*_speed*0.45))
	if d.length()<0.35:
		_way.pop_front()
		if _way.is_empty(): _speed = 0
	return _way.is_empty()

func gone() -> void:
	if step!="完":
		_crew_fill(_trip_id)
		_ship(milk().tank,false)
	depart_pending()
	reset()

## 读档时只撤走原场景的车，不动刚读进来的账
func reset() -> void:
	_trip_id = -1
	_reset_pipe()
	_put_car(false)
	state = ""
	step = "接"
	_gauge.text = ""
	_draw_pipe()

func _reset_pipe() -> void:
	if farm.holds("奶管"): farm.clear()
	_end.show()
	_end.position = HOOK
	_end.rotation = Vector3.ZERO

func _load(dt: float) -> void:
	_wait += dt
	if step=="接" and _wait>PATIENCE and not farm.holds("奶管"):       # 没人动手，乌兰自己来
		step = "灌"
		_wait = 0
		_end.position = _port_at()
		farm.say("乌兰：没人搭手，我自己接上了",3)
	if step!="灌" and step!="接" and _wait>PATIENCE*2: # 半路撂下了
		_wait = 0
		if step=="开": step = "灌"
		else: _leave()
		mine = false
	if step=="灌":
		full += dt/FILL
		if full>=1.45 and not spilt:
			spilt = true
			farm.say("罐顶冒白沫了，奶都淌到地上了，快关阀！",3)
		if full>=1.0 and not mine or full>=2.2:
			if mine: farm.say("乌兰跑过来把阀关了：看着点呀，白淌了一地",4)
			mine = false
			_leave()

func _leave() -> void:
	step = "完"
	_crew_fill(_trip_id)
	kg = milk().tank
	_ship(kg*(0.95 if spilt else 1.0),mine,-1,true)
	_reset_pipe()
	state = "走"
	_way = OUT.duplicate()
	_speed = 0

func _port_at() -> Vector3: return _car.transform*Vector3(0,1.0,-3.98)

# ───────── 动手 ─────────
func _may() -> bool: return state=="停" and farm.on("牧场")

func _hook_words() -> String:
	if state!="停": return ""
	if not farm.on("牧场"): return "接奶是牧场的活　先换工装" if step=="接" else ""
	return "拿起奶管" if step=="接" and farm.empty() else "把管头挂回去" if step=="挂" and farm.holds("奶管") else ""

func _hook() -> void:
	if not _may(): return
	if step=="接" and farm.empty(): _grab()
	elif step=="挂" and farm.holds("奶管"):
		farm.clear()
		step = "完"
		farm.owe("乌兰","装好一车奶，%d 公斤"%roundi(kg) if not spilt else "奶淌了一地，这车算一半",1.2*(0.5 if spilt else 1.0),1.0)
		farm.say("老胡：得嘞，两个钟头就到水岸乳品厂",4)
		_leave()

func _grab() -> void:
	if farm.take({kind="奶管",title="奶管",mesh=head_mesh(),two=true,back=_back}): _end.hide()

## 手一松，管头自己甩回原处
func _back() -> void:
	_end.show()
	_end.position = HOOK
	if step=="挂": step = "拔完"
	farm.say("奶管搭回钩子上了")
	if step=="拔完":
		step = "完"
		farm.owe("乌兰","装好一车奶，%d 公斤"%roundi(kg),1.2*(0.5 if spilt else 1.0),1.0)
		_leave()

func _port_words() -> String:
	if not _may(): return ""
	return "把奶管接上" if step=="接" and farm.holds("奶管") else "拔下奶管" if step=="拔" and farm.empty() else ""

func _port() -> void:
	if not _may(): return
	if step=="接" and farm.holds("奶管"):
		farm.clear()
		_end.show()
		_end.position = _port_at()
		step = "开"
		mine = true
		_wait = 0
		Foley.play(self,Foley.WRENCH,-8.0,1.1,_end.position)
		farm.say("咔哒，扣上了　去奶罐那头开阀",3)
	elif step=="拔" and farm.empty():
		step = "挂"
		_wait = 0
		_grab()

func _valve_words() -> String:
	if not _may(): return ""
	return "开阀放奶" if step=="开" else "关阀（%d%%）"%roundi(full*100) if step=="灌" and mine else ""

func _valve() -> void:
	if not _may(): return
	if step=="开":
		step = "灌"
		_wait = 0
		Foley.play(self,Foley.PUMP,-8.0,0.9,OUTLET)
	elif step=="灌" and mine:
		if full<0.95: return farm.say("还没满呢，等到一百再关",2)
		step = "拔"
		_wait = 0
		Foley.play(self,Foley.WRENCH,-8.0,0.9,OUTLET)
		farm.say("关严了" if spilt else "关得正好　把管子拔下来挂回去",3)

func leave() -> void:
	if state=="": return
	if state=="停":
		mine = false
		_leave()
	gone()

func _draw_pipe() -> void:
	var b: Vector3 = _end.position
	if farm.holds("奶管"): b = to_local(farm.hand.node.global_position)
	if b.distance_to(_drawn)<0.02: return
	_drawn = b
	var a := OUTLET+Vector3(0,-0.02,0.1)
	var pts := []
	for i in 11:
		var k := i/10.0
		var p := a.lerp(b,k)
		p.y = maxf(0.06,p.y-sin(k*PI)*minf(1.0,1.6-a.distance_to(b)*0.1))
		if a.distance_to(b)<2.2: p += Vector3(0.0,0,0.7*sin(k*PI))
		pts.append(p)
	var s := Shaper.quick()
	s.path(pts,0.05,8,Shaper.GLOSS,Color("e9ecea"))
	_pipe.mesh = s.mesh()
