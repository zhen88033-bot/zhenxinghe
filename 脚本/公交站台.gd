extends Node3D
## 走近了才搭的公交站台：站棚或站杆、写着真实线路的站牌、会报到站时间的电子屏、长椅，还有等车的人。
## 每个站台一个局部坐标：X 沿行车方向，Z 从路中线指向站台一侧，原点在路中线上。车停稳时车身中间正对 X=0。
const DATA := preload("res://资源/公交线网.res")
const Body := preload("res://脚本/公交造型.gd")
const Models := preload("res://脚本/街景造型.gd")
const Fall := preload("res://脚本/跌倒.gd")
const Spot := preload("res://脚本/人生互动.gd")
const Look := preload("res://脚本/街边造型.gd")
const FONT := preload("res://资源/字体.tres")
const CELL := 250.0
const NEAR := 165.0
const FAR := 190.0
const ROWS := 9       # 站牌一页写几条线
const CREAM := Color("f2f0de")
const AMBER := Color("ffb02e")

class Stand:
	var id := 0
	var root: Node3D
	var edge := 6.0           # 路沿离中线多远
	var floor := 0.06         # 站台地面比路面高多少
	var shelter := true
	var board: Label3D
	var title: Label3D
	var led: Label3D
	var page := 0
	var refill := 0.0

class WaitBody extends StaticBody3D:
	var struck: Callable
	func bumped(v: Vector3, _normal: Vector3) -> float:
		return struck.call(v)

class Waiter:
	var solid := WaitBody.new()
	var fall: Fall
	var feet := Vector3.ZERO
	var node: MeshInstance3D
	var limbs: Array[MeshInstance3D] = []
	var stand: Stand
	var home := Vector2.ZERO  # 站台坐标里站的地方
	var path: Array[Vector2] = []
	var bus = null
	var phase := 0.0

	func release() -> void:
		solid.collision_layer = 0
		node.hide()
		stand = null
		bus = null
		fall = null
		node.rotation = Vector3.ZERO
		path.clear()

var fleet: Node3D
var live := {}        # 站台 -> Stand
var sitting: Stand    # 人坐在哪个站台的长椅上
var _cells := {}
var _queue := []
var _near := Vector2.INF
var _second := 0.0
var _pool: Array[Waiter] = []
var _pole: Mesh
var _pad: Mesh
var _bench := Vector3.ZERO

func setup(owner_fleet: Node3D) -> void:
	fleet = owner_fleet
	name = "站台"
	for i in fleet.spots.size():
		var p: Vector3 = fleet.spots[i]
		_cells.get_or_add(Vector2i(floori(p.x/CELL),floori(p.z/CELL)),PackedInt32Array()).append(i)

## p 附近 reach 米内的站台，近的在前：[[米数, 站台], …]
func around(p: Vector2, reach: float) -> Array:
	var r := []
	var c := Vector2i((p/CELL).floor())
	var n := ceili(reach/CELL)
	for x in range(c.x-n,c.x+n+1):
		for z in range(c.y-n,c.y+n+1):
			for i in _cells.get(Vector2i(x,z),PackedInt32Array()):
				if fleet.served[i].is_empty(): continue
				var d := p.distance_to(Vector2(fleet.spots[i].x,fleet.spots[i].z))
				if d<reach: r.append([d,i])
	r.sort_custom(func(a,b): return a[0]<b[0])
	return r

## 站台上人站着等车的地方，村庄坐标
func waiting_at(i: int) -> Vector3:
	var d: Vector2 = fleet.dirs[i]
	var p: Vector3 = fleet.spots[i]
	var side: Vector2 = -d.orthogonal()*(fleet.info[i*4+2]/2+1.6)+d*4.2
	return p+Vector3(side.x,0.1,side.y)

## 从 a 沿 d 走 length 米的这条路边，哪几段是站台。街道设施靠它让开
func reserved(a: Vector2, d: Vector2, length: float) -> Array[Vector2]:
	var r: Array[Vector2] = []
	for q in around(a+d*length/2,length/2+20):
		var i: int = q[1]
		if fleet.dirs[i].dot(d)<0.9: continue
		var v := Vector2(fleet.spots[i].x,fleet.spots[i].z)-a
		if absf(v.cross(d))>3 or v.dot(d)<-9 or v.dot(d)>length+9: continue
		r.append(Vector2(v.dot(d)-7.5,v.dot(d)+7.5))
	return r

func tick(dt: float, at: Vector3, initial: bool) -> void:
	var c := Vector2(at.x,at.z)
	if initial or _near.distance_to(c)>15:
		_near = c
		_queue.clear()
		for q in around(c,NEAR):
			if not live.has(q[1]): _queue.append(q[1])
		for i: int in live.keys():
			if Vector2(fleet.spots[i].x,fleet.spots[i].z).distance_to(c)>FAR: _remove(i)
	if not _queue.is_empty():
		for n in (3 if initial else 1):
			if not _queue.is_empty(): _raise(_queue.pop_front())
	_second -= dt
	if _second<=0:
		_second = 1.0
		for s: Stand in live.values():
			_tell(s)
			_gather(s)
	for w in _pool:
		if w.node.visible: _step(w,dt)
	if sitting:
		var jumped: bool = fleet.player.locked and not fleet.napping
		if jumped or not live.has(sitting.id): stand(false)
		else: fleet.player.carried(sitting.root.global_transform*_bench,0.0,dt)

func _remove(i: int) -> void:
	var s: Stand = live[i]
	for w in _pool:
		if w.stand==s:
			w.release()
	if sitting==s: stand()
	s.root.queue_free()
	live.erase(i)

# ───────── 搭站台 ─────────
func _raise(i: int) -> void:
	var s := Stand.new()
	s.id = i
	var d: Vector2 = fleet.dirs[i]
	var pad: bool = DATA.get_meta("pads")[i]!=0 or not fleet.world.in_city
	s.edge = fleet.info[i*4+2]/2
	s.root = Node3D.new()
	s.root.position = fleet.spots[i]
	s.root.rotation = Vector3(0,-d.angle(),atan(fleet.info[i*4+3]))
	add_child(s.root)
	live[i] = s
	# 乡下只过一两条线的小站立一根站杆，其余都有站棚
	s.shelter = not pad or fleet.served[i].size()>2
	var back := s.edge+4.0
	if pad:
		s.floor = 0.16
		back = s.edge+2.25
		var slab := MeshInstance3D.new()
		slab.mesh = _slab()
		slab.position = Vector3(0,0,s.edge)
		s.root.add_child(slab)
		_solid(s,Vector3(0,-0.17,s.edge+1.5),Vector3(12.4,0.66,3.0))
	if s.shelter:
		var hut := MeshInstance3D.new()
		hut.mesh = fleet.flow.streets.models.model("站台")
		hut.position = Vector3(0,s.floor-0.03,back)
		s.root.add_child(hut)
		_solid(s,Vector3(0,s.floor+1.5,back+0.08),Vector3(6.1,2.6,0.12))
		_solid(s,Vector3(0,s.floor+0.26,back-0.58),Vector3(5.0,0.5,0.5))
		_plate(s,Vector3(1.5,s.floor+1.68,back-0.035),2.62,PI)
		s.led = _text(s,Vector3(0,s.floor+2.78,back-1.475),"",0.15,PI,AMBER)
		s.led.outline_size = 0
		var strip := MeshInstance3D.new()
		strip.mesh = _led_box()
		strip.position = Vector3(0,s.floor+2.78,back-1.4)
		s.root.add_child(strip)
		Spot.make(s.root,Vector3(1.5,s.floor+0.8,back-0.12),Vector3(2.7,1.75,0.24),"翻看站牌",_flip.bind(s))
		Spot.make(s.root,Vector3(-1.4,s.floor+0.1,back-0.6),Vector3(2.0,0.55,0.62),"坐下等车",rest.bind(s,Vector3(-1.4,s.floor+0.56,back-0.56)))
	else:
		var pole := MeshInstance3D.new()
		pole.mesh = _post()
		pole.position = Vector3(6.0,s.floor,s.edge+0.75)
		s.root.add_child(pole)
		_solid(s,Vector3(6.0,s.floor+1.3,s.edge+0.75),Vector3(0.12,2.6,0.12))
		_plate(s,Vector3(6.0,s.floor+1.62,s.edge+0.83),1.32,0.0)
		s.led = _text(s,Vector3(6.0,s.floor+0.83,s.edge+0.83),"",0.075,0.0,AMBER)
		Spot.make(s.root,Vector3(6.0,s.floor+0.7,s.edge+0.9),Vector3(1.4,1.8,0.2),"翻看站牌",_flip.bind(s))
	_show(s)
	_tell(s)
	# 行道树和路灯让开站台
	var a: Vector2 = Vector2(fleet.spots[i].x,fleet.spots[i].z)-fleet.flow.streets.base
	var n := -d.orthogonal()
	fleet.world.city.clear_props(PackedVector2Array([a-d*7+n*(s.edge-0.4),a+d*7+n*(s.edge-0.4),a+d*7+n*(back+0.7),a-d*7+n*(back+0.7)]))
	for k in _want(s): _bring(s,false)

func _solid(s: Stand, at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	s.root.add_child(body)
	body.position = at

func _text(s: Stand, at: Vector3, words: String, tall: float, yaw: float, ink: Color) -> Label3D:
	var label := Label3D.new()
	label.font = FONT
	label.font_size = 48
	label.pixel_size = tall/48.0
	label.text = words
	label.position = at
	label.rotation.y = yaw
	label.modulate = ink
	label.outline_size = 0
	label.double_sided = false
	label.visibility_range_end = 60
	s.root.add_child(label)
	return label

# 站名和一页线路。wide 是牌面多宽
func _plate(s: Stand, at: Vector3, wide: float, yaw: float) -> void:
	var tall := minf(0.24,wide*0.92/maxf(3,fleet.names[s.id].length()))
	s.title = _text(s,at+Vector3.UP*0.66,fleet.names[s.id],tall,yaw,Color.WHITE)
	s.board = _text(s,at+Vector3.UP*0.44,"",0.09 if wide>2 else 0.06,yaw,CREAM)
	s.board.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	s.board.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	s.board.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	s.board.width = wide*0.95/s.board.pixel_size
	s.board.line_spacing = 1
	s.board.visibility_range_end = 22

static func clock_text(h: float) -> String:
	var m := roundi(fposmod(h,24)*60)
	return "%02d:%02d"%[m/60,m%60]

func _pages(s: Stand) -> int: return ceili(fleet.served[s.id].size()/float(ROWS))+fleet.served[s.id].size()

func _flip(s: Stand) -> void:
	s.page = (s.page+1)%_pages(s)
	_show(s)

# 前几页是过这个站的全部线路，后面一条线一页，列出沿线每一站
func _show(s: Stand) -> void:
	var ids: PackedInt32Array = fleet.served[s.id]
	var over := ceili(ids.size()/float(ROWS))
	var words := ""
	if s.page<over:
		for id in ids.slice(s.page*ROWS,(s.page+1)*ROWS):
			var line: Dictionary = fleet.lines[id]
			words += "%s → %s　%s-%s　%d元\n"%[line.n,fleet.bound(line),clock_text(line.from),clock_text(line.to),line.fare]
		if over>1: words += "第 %d / %d 页"%[s.page+1,over]
	else:
		var id := ids[s.page-over]
		var line: Dictionary = fleet.lines[id]
		words = "%s　开往 %s　首班 %s 末班 %s\n"%[line.n,fleet.bound(line),clock_text(line.from),clock_text(line.to)]
		var past := true
		for i in line.stops.size():
			var here: bool = line.stops[i]==s.id
			if here: past = false
			words += ("【%s】" if here else "%s")%fleet.names[line.stops[i]]
			if i<line.stops.size()-1: words += " · " if past else " → "
	s.board.text = words
	s.board.font_size = 48
	# 站多的线字小一点，写得下整条线
	var small := s.page>=over and words.length()>150
	s.board.pixel_size = (0.09 if s.shelter else 0.06)/48.0*(sqrt(150.0/words.length()) if small else 1.0)
	s.board.width = (2.62 if s.shelter else 1.32)*0.95/s.board.pixel_size
	s.board.offset = Vector2(-s.board.width/2,0)   # 左对齐的字从牌面左边写起

## 几点钟的说法：游戏里一天二十来分钟，按真的秒数报
static func wait_text(seconds: float, hops: int) -> String:
	if seconds<12: return "即将进站"
	return "%d 秒　还有 %d 站"%[roundi(seconds/5)*5,hops] if hops>0 else "%d 秒　正驶向本站"%(roundi(seconds/5)*5)

## 这个站台接下来要来的车：[[秒, 线, 还有几站], …]
func coming(i: int) -> Array:
	var r := []
	for id in fleet.served[i]:
		var line: Dictionary = fleet.lines[id]
		var index: int = line.stops.find(i)
		if index<0 or index==line.stops.size()-1: continue
		var q: Array = fleet.arrival(id,index)
		if q[0]<INF: r.append([q[0],id,q[1]])
	r.sort_custom(func(a,b): return a[0]<b[0])
	return r

func _tell(s: Stand) -> void:
	if fleet.world.where().distance_to(s.root.position)>70: return
	var next := coming(s.id)
	var words := "末班车已过，明早见"
	if not next.is_empty():
		# 两条最快的轮着报
		var q: Array = next[(Time.get_ticks_msec()/4000)%mini(3,next.size())]
		words = "%s 往%s　%s"%[fleet.lines[q[1]].n,fleet.bound(fleet.lines[q[1]]),wait_text(q[0],q[2])]
	if s.led.text==words: return
	s.led.text = words
	var wide := FONT.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,48).x
	s.led.pixel_size = minf((0.15 if s.shelter else 0.075)/48.0,(5.6 if s.shelter else 1.36)/maxf(wide,1))

func _led_box() -> Mesh:
	var s := Shaper.new()
	s.box(-3.0,-0.12,-0.06,3.0,0.12,0.0,Shaper.PLAIN,Color("11161b"))
	return s.mesh()

func _slab() -> Mesh:
	if not _pad:
		var s := Shaper.new()
		s.box(-6.2,-0.5,0,6.2,0.16,3.0,Shaper.CONCRETE,Color("a8a49a"))
		s.box(-6.2,0.16,0,6.2,0.163,0.18,Shaper.PLAIN,Look.WHITE)
		s.box(-6.0,0.16,0.5,6.0,0.166,0.8,Shaper.PLAIN,Look.GOLD)
		_pad = s.mesh()
	return _pad

func _post() -> Mesh:
	if not _pole:
		var s := Shaper.new()
		s.tube(Vector3.ZERO,Vector3.UP*2.95,0.045,0.045,10,Shaper.METAL,Look.DARK,true)
		s.box(-0.7,0.72,-0.03,0.7,2.5,0.07,Shaper.METAL,Look.TEAL)
		s.box(-0.72,2.5,-0.04,0.72,2.56,0.08,Shaper.METAL,Look.WHITE)
		s.box(-0.68,0.75,0.07,0.68,0.91,0.076,Shaper.PLAIN,Color("11161b"))
		s.tube(Vector3(0,2.86,-0.03),Vector3(0,2.86,0.03),0.27,0.27,24,Shaper.METAL,Look.BLUE,true)
		s.box(-0.13,2.78,-0.04,0.13,2.98,0.04,Shaper.METAL,Look.WHITE)
		s.box(-0.1,2.86,-0.045,0.1,2.95,0.045,Shaper.METAL,Look.BLUE)
		for x: float in [-0.08,0.08]: s.box(x-0.025,2.74,-0.04,x+0.025,2.78,0.04,Shaper.METAL,Look.WHITE)
		_pole = s.mesh()
	return _pole

# ───────── 坐在长椅上等 ─────────
func rest(s: Stand, at: Vector3) -> void:
	var player: Player = fleet.player
	if player.locked or player.held: return
	sitting = s
	_bench = at+Vector3.UP*player._cam_y*0.47
	player.held = true
	player.sunk = player._cam_y*0.53-0.5
	player.look_to(s.root.rotation.y+0.35,0.0)   # 朝着马路，稍稍偏向来车
	player.hint.emit("起身　　回车眯到来车")
	fleet.sat.emit()

func stand(place := true) -> void:
	if not sitting: return
	var player: Player = fleet.player
	if place and is_instance_valid(sitting.root):
		player.global_position = sitting.root.global_transform*(Vector3(_bench.x,sitting.floor+0.05,_bench.z-0.85))
		player.cam.position = Vector3(0,player._cam_y,0)
	sitting = null
	player.held = false
	player.sunk = 0.0
	player.hint.emit("")
	fleet.sat.emit()

## 在长椅上打个盹，车快来时醒。跟着导航坐车的，等的是要坐的那条线
func doze() -> void:
	var s := sitting
	var next := coming(s.id)
	var wish: int = fleet.guide.get("line",-1)
	if wish>=0 and next.any(func(q: Array) -> bool: return q[1]==wish): next = next.filter(func(q: Array) -> bool: return q[1]==wish)
	if next.is_empty():
		fleet.world.notice.emit("这会儿没车了　首班 %s"%clock_text(fleet.lines[fleet.served[s.id][0]].from))
		return
	if next[0][0]<20:
		fleet.world.notice.emit("%s 马上进站"%fleet.lines[next[0][1]].n)
		return
	fleet.napping = true
	fleet.world.dozing = true
	await fleet.world._fade(1.0,0.5)
	fleet.pass_time(next[0][0]-14,next[0][0]*4/3600)
	for b in fleet.live.duplicate(): fleet._retire(b,false)
	fleet.late.clear()
	fleet._last = Vector2.INF
	await get_tree().create_timer(0.3,false).timeout
	await fleet.world._fade(0.0,0.6)
	fleet.napping = false
	fleet.world.dozing = false
	if sitting==s: fleet.world.notice.emit("眯了一会儿　%s 快到了，按 E 起身"%fleet.lines[next[0][1]].n)

# ───────── 等车的人 ─────────
func _want(s: Stand) -> int:
	var h: float = fleet.world.day_night.hour
	if h<6 or h>=22: return 0
	var n := 1+absi(hash(s.id*7+int(h)))%4
	if fleet.flow.rush(): n += 2
	return mini(n,2) if not s.shelter else mini(n,5)

func _gather(s: Stand) -> void:
	s.refill -= 1.0
	if s.refill>0: return
	var here := 0
	for w in _pool:
		if w.stand==s and w.bus==null: here += 1
	if here<_want(s): _bring(s,true)
	s.refill = fleet.flow.rng.randf_range(4,14)

# 叫一个人来等车：walk 时从人行道一头走过来，不然直接站好
func _bring(s: Stand, walk: bool) -> void:
	var w: Waiter
	for q in _pool:
		if not q.stand and not q.node.visible: w = q
	if not w:
		if _pool.size()>=22: return
		w = Waiter.new()
		w.node = MeshInstance3D.new()
		w.node.visibility_range_end = 110
		add_child(w.node)
		w.limbs = Models.pedestrian(w.node,fleet.flow.looks[0][0],110)
		preload("res://脚本/沿街居民.gd").pedestrian_body(w.node,w.solid)
		w.solid.struck = _struck.bind(w)
		w.solid.collision_layer = 0
		w.node.hide()
		_pool.append(w)
	var rng: RandomNumberGenerator = fleet.flow.rng
	var parts: Dictionary = fleet.flow.looks[fleet._look_for(rng.randi())][0]
	w.node.get_node("人群底模").change(parts)
	w.node.scale = Vector3.ONE*rng.randf_range(0.9,1.0)
	w.stand = s
	w.bus = null
	for again in 12:
		w.home = Vector2(rng.randf_range(0.6,5.6),s.edge+rng.randf_range(0.8,2.1))
		if _pool.all(func(q: Waiter) -> bool: return q==w or q.stand!=s or q.home.distance_to(w.home)>0.75): break
	w.path.clear()
	var from := w.home
	if walk:
		from = Vector2(-13 if rng.randf()<0.5 else 14,s.edge+(1.6 if s.shelter else 1.2))
		if fleet.world.where().distance_to(s.root.transform*Vector3(from.x,0,from.y))<9:
			w.stand = null
			return
		w.path = [w.home]
	w.node.position = s.root.transform*Vector3(from.x,s.floor,from.y)
	w.node.rotation.y = s.root.rotation.y
	w.node.show()
	w.solid.collision_layer = DriveVehicle.CROWD_MASK
	Models.walk_cycle(w.limbs,0,0)

func _struck(v: Vector3, w: Waiter) -> float:
	if w.fall or not w.stand: return 1.0
	v.y = 0
	if v.length()<Fall.SOFT: return 0.0
	w.bus = null
	w.path.clear()
	w.solid.collision_layer = 0
	w.feet = w.node.position
	var platform := w.stand.root.transform
	var local := platform.affine_inverse()*w.feet
	local.y = w.stand.floor
	w.feet = platform*local
	Models.walk_cycle(w.limbs,0,0)
	var space := get_world_3d().direct_space_state
	w.fall = Fall.new(v,w.node.rotation.y,space,w.node.global_position)
	# 通用的胸口射线会越过站台长椅，低处再测一次，给倒下的身体留出长度。
	var low := to_global(w.feet)+Vector3.UP*0.35
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(low,low+v.normalized()*18,1))
	if hit:
		w.fall.room = minf(w.fall.room,maxf(0,low.distance_to(hit.position)-1.8*w.node.scale.y))
	fleet.world.notice.emit("撞倒了等车的人！快慢下来，等人起来再走")
	return 0.8

func _tumble(w: Waiter, dt: float) -> void:
	var f := w.fall
	w.feet += f.step(dt,fleet.flow.escape(w.feet,f))
	w.node.rotation.y = lerp_angle(w.node.rotation.y,f.facing,1-exp(-dt*14))
	var offset := f.pose(w.node,w.limbs)
	w.node.position = w.feet+Basis(Vector3.UP,w.node.rotation.y)*offset*w.node.scale.y
	if not f.done(): return
	w.fall = null
	w.node.rotation.x = 0
	w.node.position = w.feet
	w.solid.collision_layer = DriveVehicle.CROWD_MASK
	w.path = [w.home]

## 车门开了：等这趟车的人走到前门上车
func board(b, i: int) -> void:
	if not live.has(i): return
	var s: Stand = live[i]
	var n := 0
	for w in _pool:
		if w.stand!=s or w.fall or w.bus!=null or not w.path.is_empty(): continue
		if fleet.flow.rng.randf()>0.6 or n>=3: continue
		n += 1
		w.bus = b
		w.path = [Vector2(4.72,s.edge+0.45),Vector2(4.72,s.edge-0.8)]   # 车身离路沿 0.35 米

func _step(w: Waiter, dt: float) -> void:
	var s := w.stand
	if not s: return
	if w.fall:
		_tumble(w,dt)
		return
	var moving := false
	if not w.path.is_empty():
		var xf := s.root.transform
		var p := xf.affine_inverse()*w.node.position
		var here := Vector2(p.x,p.z)
		var goal := w.path[0]
		var gone: bool = w.bus!=null and (not w.bus in fleet.live or w.bus.gate<0.5 or w.bus.a.position.distance_to(s.root.position)>12)
		if gone:       # 没赶上，回去接着等
			w.bus = null
			w.path = [w.home]
			return
		# 前面有人就排队
		var blocked := false
		if w.bus!=null:
			for q in _pool:
				if q!=w and q.bus==w.bus and q.node.visible and q.path.size()<=w.path.size():
					var v: Vector3 = xf.affine_inverse()*q.node.position
					if Vector2(v.x,v.z).distance_to(goal)<here.distance_to(goal) and Vector2(v.x,v.z).distance_to(here)<0.6: blocked = true
		if not blocked:
			moving = true
			var d := here.direction_to(goal)
			here = here.move_toward(goal,1.25*dt)
			var y := s.floor
			if w.bus!=null and w.path.size()==1: y = lerpf(Body.FLOOR,s.floor,clampf(here.distance_to(goal)/0.7,0,1))
			w.node.position = xf*Vector3(here.x,y,here.y)
			var yaw := s.root.rotation.y+atan2(-d.x,-d.y)
			w.node.rotation.y = rotate_toward(w.node.rotation.y,yaw,dt*6)
			if here.distance_to(goal)<0.05:
				w.path.pop_front()
				if w.path.is_empty() and w.bus!=null:
					fleet.welcome(w.bus)
					w.release()
					return
				if w.path.is_empty():
					w.node.position = xf*Vector3(goal.x,s.floor,goal.y)
					moving = false
	else:
		# 面朝马路，偶尔探头看来车
		var peek := 0.9 if fposmod(Time.get_ticks_msec()*0.001+w.home.x*7,11)<2.5 else 0.0
		w.node.rotation.y = rotate_toward(w.node.rotation.y,s.root.rotation.y+peek,dt*2)
	if moving: w.phase += dt*1.25*4.8
	elif w.limbs[0].rotation.x==0: return
	var drop := Models.walk_cycle(w.limbs,w.phase,1.0 if moving else 0.0)
	if moving:
		w.node.position.y -= drop
		for i in [1,3]: w.limbs[i].position.y += drop
