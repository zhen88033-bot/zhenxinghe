extends RefCounted
## 把挨着的路网节点并成一个完整的路口。双幅路十字口在路网里是四个节点，斑马线、停止线、红绿灯、
## 转弯和过街都得按整个路口来算，不能一个节点算一套。坐标和街上.gd 一致，单位米。
##
## 每条进出路口的路叫一臂：axis 指向路口外，横向坐标朝外看时右手为正，lo、hi 是两侧路沿。
## 沿 axis 从中心往外依次是：start 路沿转角收尾、斑马线、stop 停止线。
const Network := preload("res://脚本/路网.gd")
const LINK := 34.0     # 两个节点隔多近算同一个路口。辅路离主路路口有三十米出头
const WALK := 4.4      # 人行道宽，和 街边造型.gd 的步道一致
const CROSS_FROM := 1.0
const CROSS_TO := 5.0
const STOP := 6.6      # 停止线离转角收尾多远
const END := 7.2       # 路口铺面到哪里为止
const FILLET := 14.0   # 转角的弧线最多从离拐角多远处开始
const STUB := 25.0     # 比这还短的死胡同整条埋在横向大路底下，不算一臂
enum {LEFT, AHEAD, RIGHT}

class Road:
	## 朝外走的有向边，从路口往外排；at 是每条边起点的朝外坐标
	var chain := PackedInt32Array()
	var points := PackedVector2Array()
	var half := 6.0
	var going_out := false
	var coming_in := false
	var through := false  # 对面那幅直着穿过路口的路，在路口里没有节点，points[0] 在路口另一头
	var reach := 0.0

class Arm:
	var axis := Vector2.RIGHT
	var right := Vector2.DOWN
	var roads: Array[Road] = []
	var lo := 0.0
	var hi := 0.0
	var start := 0.0
	var cross := 0.0
	var stop := 0.0
	var leave := 0.0
	var group := 0
	var painted := true   # 两个路口挨得太近时，放不下斑马线
	var zebra := true     # 有没有斑马线：painted，而且两头都有步道可落脚
	var walkers := []     # 正走在这条斑马线上的人
	func at(c: Vector2, out: float, side: float) -> Vector2: return c+axis*out+right*side

class Junction:
	var center := Vector2.ZERO
	var y := 0.0
	var arms: Array[Arm] = []
	var nodes := PackedInt32Array()
	var corners := []     # 第 k 个在 arms[k] 的 hi 侧和 arms[k+1] 的 lo 侧之间
	var wide := false     # 并进了对面那幅路，公交线网.res 里没记它的灯
	var big := false      # 有左转专用相位
	var shift := 0.0
	var inside := {}      # 正在路口里走的车
	var fault := false    # 红绿灯坏了，只闪黄灯
	var hand := -1        # 灯坏时有人站在当中指挥，正放行哪一组；没人是 -1
	var hand_was := -1
	var hand_at := 0.0    # 什么时候换的
	var hand_for := 22.0  # 打算放多久
	var post := Vector2.INF   # 站在哪儿指挥，算过就记着
	var stubs := PackedInt32Array()  # 短死胡同的边，上面不铺步道也不走人车

var flow: Node3D
var net: Network
var elapsed := 0.0
var of_node := {}      # 节点 -> Junction，不是路口的记 null
var entries := {}      # 驶入的有向边 -> {j, arm, road, along}
var foot_entries := {} # 走向路口的有向边 -> {j, arm, road, along}
var limits := {}       # 有向边 -> 能走车的一段 Vector2(起, 止)，整条在路口里的是空段
var foot_limits := {}
var holes := {}        # 整条穿过路口的有向边 -> [[哪张表, 中间空出来的一段 Vector2(从, 到)], …]
var curb_limits := {}  # 有向边 -> 直的人行道从哪儿到哪儿，再往里就是转角
var _curves := {}

func setup(owner_flow: Node3D) -> void:
	flow = owner_flow
	net = flow.net

# ───────── 车道 ─────────
## 靠右画自行车道的宽度，和 着色器/街道.gdshader 里的算法一样。桥上、坡上不画
static func bike_width(w: float, one: bool, y: float) -> float:
	return 2.4 if y<0.6 and w>=(8.5 if one else 11.2) else 0.0

## 一个方向的机动车道：[几条, 每条多宽, 最左边那条的左沿]
static func lanes(w: float, one: bool, y: float) -> Array:
	var room := (w if one else w*0.5)-bike_width(w,one,y)
	var n := maxi(1,floori(room/3.1))
	return [n,room/n,-w*0.5 if one else 0.0]

# ───────── 找路口 ─────────
func _drivable(i: int) -> bool:
	return net.widths[i]>=5.5

func _exits(id: int) -> PackedInt32Array:
	var r := PackedInt32Array()
	var e: int = flow.first[id]
	while e>=0:
		if _drivable(e>>1) and flow.levels[e>>1][e%2]<0.2: r.append(e)
		e = flow.following[e]
	return r

## 从 e 出发穿过只有两条路的节点，直到分岔、断头，或者走够 far 米
func _follow(e: int, far: float) -> PackedInt32Array:
	var chain := PackedInt32Array([e])
	var length: float = flow._start(e).distance_to(flow._start(e^1))
	while length<far:
		var id := net.edges[e^1]
		var ways := _exits(id)
		if ways.size()!=2: break
		e = ways[0] if ways[1]==(e^1) else ways[1]
		if chain.has(e): break
		chain.append(e)
		length += flow._start(e).distance_to(flow._start(e^1))
	return chain

func _length(chain: PackedInt32Array) -> float:
	var l := 0.0
	for e in chain: l += flow._start(e).distance_to(flow._start(e^1))
	return l

func at_node(id: int) -> Junction:
	if of_node.has(id): return of_node[id]
	if _exits(id).size()<3:
		of_node[id] = null
		return null
	var nodes := PackedInt32Array([id])
	var inner := {}
	var merged := false
	var k := 0
	while k<nodes.size():
		for e in _exits(nodes[k]):
			var chain := _follow(e,LINK)
			var end := net.edges[chain[-1]^1]
			if _length(chain)>LINK or _exits(end).size()<3: continue
			if not nodes.has(end):
				if of_node.has(end) or net.points[end].distance_to(net.points[id])>75: continue
				nodes.append(end)
			for q in chain: inner[q>>1] = true
		k += 1
		if k<nodes.size(): continue
		# 对面那幅路上斜对着的丁字口也算同一个路口，不然两边的斑马线、转角互相压着
		for twin in _twins(nodes):
			if not nodes.has(twin) and not of_node.has(twin) and net.points[twin].distance_to(net.points[id])<=75:
				nodes.append(twin)
				merged = true
	var j := _shape(nodes,inner,merged)
	for n in nodes: of_node[n] = j
	return j

## 侧路常常只接到双幅路靠近的那一幅，对面那幅直着过去，和路口没有节点相连。
## 找出这样贴着路口过去的路，返回顺着行车方向的有向边。隔离带宽得站得下人的不算
func _passing(nodes: PackedInt32Array) -> PackedInt32Array:
	var r := PackedInt32Array()
	for id in nodes:
		var p := net.points[id]
		if not Array(_exits(id)).any(func(e: int) -> bool: return _one_way(e>>1)): continue
		var around := _near(p,70)
		for out in _exits(id):
			if not _one_way(out>>1) or not flow._allowed(out,false): continue
			var d := _heading(out)
			# 这一幅自己要直着穿过节点
			if not Array(_exits(id)).any(func(e: int) -> bool: return e!=out and _one_way(e>>1) and flow._allowed(e^1,false) and _heading(e).dot(d)<-0.85): continue
			# 得是真有侧路从右手边接进来；左手边也有路的是十字，分岔的匝道两样都不是
			var sides := Array(_exits(id)).filter(func(e: int) -> bool: return absf(_heading(e).dot(d))<0.8 and not _dead(_follow(e,STUB)))
			if sides.is_empty() or sides.any(func(e: int) -> bool: return _heading(e).dot(d.orthogonal())>0): continue
			var best := INF
			var pick := -1
			for i in around:
				var e := 2*i
				if maxf(flow.levels[i].x,flow.levels[i].y)>=0.2 or not _one_way(i) or flow._direction(e).dot(d)>-0.9: continue
				if net.edges[e] in nodes or net.edges[e^1] in nodes: continue
				var c := Geometry2D.get_closest_point_to_segment(p,flow._start(e),flow._start(e^1))-p
				# 靠右行车，对向的在左手边
				var side := c.dot(d.orthogonal())
				# 大路在这儿拐弯时，最近的点落在两段的接头上，不正对着
				if absf(c.dot(d))>5 or side<=0 or c.length()>=best: continue
				if side-(net.widths[i]+net.widths[out>>1])*0.5>WALK+0.6: continue
				best = c.length()
				pick = e
			if pick>=0 and not r.has(pick): r.append(pick)
	return r

## p 周围 far 米内的地面车行道
func _near(p: Vector2, far: float, y := 0.0) -> PackedInt32Array:
	var r := PackedInt32Array()
	# 一条边最长 60 米，记在起点那一格里
	var lo := Vector2i(((p-Vector2.ONE*(far+60))/Network.TILE).floor())
	var hi := Vector2i(((p+Vector2.ONE*(far+60))/Network.TILE).floor())
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			for i: int in net.tiles.get(Vector2i(x,z),[]):
				if not _drivable(i) or net.points[net.edges[2*i]].distance_squared_to(p)>(far+60)*(far+60): continue
				if minf(flow.levels[i].x,flow.levels[i].y)>=y+0.6: continue
				r.append(i)
	return r

## 从 e 出发大体往哪儿去。开头常有一两米的碎段，方向不作数
func _heading(e: int) -> Vector2:
	var chain := _follow(e,24)
	var points := PackedVector2Array([flow._start(e)])
	for q in chain: points.append(flow._start(q^1))
	return points[0].direction_to(_along(points,24))

## 走到头没有下文的短路
func _dead(chain: PackedInt32Array) -> bool:
	return _length(chain)<STUB and _exits(net.edges[chain[-1]^1]).size()<=1

func _one_way(i: int) -> bool: return flow.kinds[i]&8!=0

func _twins(nodes: PackedInt32Array) -> PackedInt32Array:
	var r := PackedInt32Array()
	for pass_by in _passing(nodes):
		for e: int in [pass_by,pass_by^1]:
			var chain := _follow(e,LINK+60)
			var d: Vector2 = flow._direction(e)
			var far := INF
			for id in nodes: far = minf(far,_length(chain)-(net.points[id]-flow._start(e)).dot(d))
			var end := net.edges[chain[-1]^1]
			if far<=LINK and _exits(end).size()>=3 and not r.has(end): r.append(end)
	return r

## 把对面直着过去的那幅路接到两头的臂上，路口就有整条大路那么宽
func _join_passing(j: Junction) -> PackedInt32Array:
	var joined := PackedInt32Array()
	for pass_by in _passing(j.nodes):
		var ends := []
		for e: int in [pass_by,pass_by^1]:
			var d: Vector2 = flow._direction(e)
			var fit: Arm = null
			for a in j.arms:
				if a.roads.size()==1 and _one_way(a.roads[0].chain[0]>>1) and a.axis.dot(d)>0.9 and (not fit or a.axis.dot(d)>fit.axis.dot(d)): fit = a
			if fit and fit.roads[0].going_out!=flow._allowed(e,false): ends.append(fit)
		if ends.size()<2: continue
		for k in 2:
			var e: int = [pass_by,pass_by^1][k]
			var r := Road.new()
			r.through = true
			r.chain = _follow(e,75+maxf(0,(j.center-flow._start(e)).dot(flow._direction(e))))
			r.points.append(flow._start(e))
			for q in r.chain: r.points.append(flow._start(q^1))
			r.half = net.widths[e>>1]*0.5
			r.going_out = flow._allowed(e,false)
			r.coming_in = flow._allowed(e^1,false)
			var a: Arm = ends[k]
			a.roads.append(r)
			a.axis = (a.axis+flow._direction(e)).normalized()
			a.right = -a.axis.orthogonal()
		joined.append(pass_by)
	return joined

func _shape(nodes: PackedInt32Array, inner: Dictionary, merged := false) -> Junction:
	var j := Junction.new()
	j.nodes = nodes
	for n in nodes: j.center += net.points[n]/nodes.size()
	var roads: Array[Road] = []
	for n in nodes:
		for e in _exits(n):
			if inner.has(e>>1): continue
			# 斜对着的两条侧路各有一小截伸到对面那幅底下，留着会和对面的侧路并成一臂
			if merged and _dead(_follow(e,STUB)):
				j.stubs.append_array(_follow(e,STUB))
				continue
			j.y = maxf(j.y,flow.levels[e>>1][e%2])
			var r := Road.new()
			r.chain = _follow(e,75)
			r.points.append(flow._start(e))
			for q in r.chain: r.points.append(flow._start(q^1))
			r.half = net.widths[e>>1]*0.5
			r.going_out = flow._allowed(e,false)
			r.coming_in = flow._allowed(e^1,false)
			roads.append(r)
	# 同一条路的两幅并成一臂：都是单行、方向相近、中间隔得不远。
	var heading := func(r: Road) -> Vector2: return r.points[0].direction_to(_along(r.points,24.0))
	while not roads.is_empty():
		var a := Arm.new()
		var r: Road = roads.pop_back()
		var d: Vector2 = heading.call(r)
		a.roads.append(r)
		a.axis = d
		for other: Road in roads.duplicate():
			if r.going_out==r.coming_in or other.going_out==other.coming_in or other.going_out==r.going_out: continue
			var u: Vector2 = heading.call(other)
			var gap := absf((other.points[0]-r.points[0]).dot(d.orthogonal()))-r.half-other.half
			if u.dot(d)<0.88 or gap>16: continue
			a.roads.append(other)
			a.axis = (d+u).normalized()
			roads.erase(other)
			break
		a.right = -a.axis.orthogonal()
		j.arms.append(a)
	_merge_side_roads(j)
	_drop_stubs(j)
	if j.arms.size()<3: return null
	var joined := _join_passing(j)
	j.wide = merged or not joined.is_empty()
	j.arms.sort_custom(func(a,b): return a.axis.angle()<b.axis.angle())
	for a in j.arms:
		a.lo = INF
		a.hi = -INF
		for r in a.roads:
			var side := _side(j,a,r,25)
			a.lo = minf(a.lo,side-r.half)
			a.hi = maxf(a.hi,side+r.half)
	_corners(j)
	var main: Arm = j.arms[0]
	for a in j.arms:
		if a.hi-a.lo>main.hi-main.lo: main = a
	j.big = main.hi-main.lo>=16
	for a in j.arms: a.group = 0 if absf(a.axis.dot(main.axis))>0.707 else 1
	j.shift = float(nodes[0]%40)
	for a in j.arms: _register(j,a)
	for e in joined: _pierce(j,e)
	for e in j.stubs:
		for map in [limits,foot_limits,curb_limits]:
			_cut(map,e,INF,-1)
			_cut(map,e^1,INF,-1)
	return j

## 大路旁边平行的辅路也算同一臂。分成两臂的话，两条路中间会生成一个转角，
## 人行道砖面就横到路口中间去了。合并后不足三臂的（主辅路之间的出入口）保持原样。
func _merge_side_roads(j: Junction) -> void:
	var arms := j.arms.duplicate()
	var k := 0
	while k<arms.size():
		var a: Arm = arms[k]
		var span := edges_at(j,a,25)
		var joined := false
		for i in range(arms.size()-1,k,-1):
			var b: Arm = arms[i]
			if a.axis.dot(b.axis)<0.95: continue
			var other := edges_at(j,b,25)
			# b 的横向位置是按它自己的朝向量的，两臂几乎平行，换到 a 上直接用
			var side := (b.at(j.center,25,(other.x+other.y)/2)-j.center).dot(a.right)
			var half := (other.y-other.x)/2
			if maxf(side-half-span.y,span.x-side-half)>24: continue
			var roads: Array[Road] = a.roads.duplicate()
			roads.append_array(b.roads)
			var merged := Arm.new()
			merged.axis = (a.axis*a.roads.size()+b.axis*b.roads.size()).normalized()
			merged.right = -merged.axis.orthogonal()
			merged.roads = roads
			arms[k] = merged
			arms.remove_at(i)
			joined = true
			break
		if not joined: k += 1
	if arms.size()>=3: j.arms.assign(arms)

## 地图里有些路只剩路口里的一小截（走到头没有下文）。当成一臂会在它两侧各生成一个转角，
## 两块梯形砖面就摆到了大路中间。
func _drop_stubs(j: Junction) -> void:
	for i in range(j.arms.size()-1,-1,-1):
		if j.arms.size()<=3: return
		var a := j.arms[i]
		var buried := func(r: Road) -> bool:
			var end := net.edges[r.chain[-1]^1]
			if _exits(end).size()>1 or _length(r.chain)>=STUB: return false
			# 末端露到大路外面的是看得见的真路，留着
			var p := net.points[end]-j.center
			return j.arms.any(func(b: Arm) -> bool:
				if b==a: return false
				var span := edges_at(j,b,25)
				return p.dot(b.right)>span.x-WALK and p.dot(b.right)<span.y+WALK)
		if not a.roads.all(buried): continue
		for r in a.roads: j.stubs.append_array(r.chain)
		j.arms.remove_at(i)

static func _along(points: PackedVector2Array, far: float) -> Vector2:
	for i in points.size()-1:
		var l := points[i].distance_to(points[i+1])
		if l>=far: return points[i].lerp(points[i+1],far/l)
		far -= l
	return points[-1]

## 路在朝外 out 米处的横向位置；路没那么长就按最后一段的方向接着算
func _side(j: Junction, a: Arm, r: Road, out: float) -> float:
	for i in r.points.size()-1:
		var p := (r.points[i]-j.center).dot(a.axis)
		var q := (r.points[i+1]-j.center).dot(a.axis)
		if q>=out and q-p>0.5 or i==r.points.size()-2:
			var t := (out-p)/maxf(q-p,0.5)
			return (r.points[i].lerp(r.points[i+1],t)-j.center).dot(a.right)
	return 0.0

## 两条路沿（各往外让 off 米）的交点，返回两臂各自的朝外坐标；快平行时没有交点
func _meet(a: Arm, b: Arm, off: float) -> Vector2:
	var p := a.right*(a.hi+off)
	var q := b.right*(b.lo-off)
	var det := a.axis.cross(b.axis)
	if absf(det)<0.3 or a.axis.angle_to(b.axis)<0: return Vector2.INF
	return Vector2((q-p).cross(b.axis)/det,(q-p).cross(a.axis)/det)

func _corners(j: Junction) -> void:
	var n := j.arms.size()
	for a in j.arms: a.start = 7.0
	for k in n:
		var a := j.arms[k]
		var b := j.arms[(k+1)%n]
		var m := _meet(a,b,WALK)
		if m==Vector2.INF: continue
		a.start = maxf(a.start,m.x+0.8)
		b.start = maxf(b.start,m.y+0.8)
	for a in j.arms:
		a.start = minf(a.start,42)
		var reach := INF
		for r in a.roads:
			r.reach = (r.points[-1]-j.center).dot(a.axis)
			reach = minf(reach,r.reach)
		# 隔壁路口太近时一人一半，画不下斑马线就只留停车位置。
		a.painted = reach*0.5>a.start+END+1
		if not a.painted: a.start = minf(a.start,reach*0.4)
		a.cross = a.start+(CROSS_FROM+CROSS_TO)/2
		a.stop = a.start+STOP if a.painted else reach*0.42
		a.leave = a.start+CROSS_TO+0.4 if a.painted else reach*0.42
		if not a.painted: a.cross = a.start
	for k in n:
		j.corners.append({inner=_bend(j,k,0),outer=_bend(j,k,WALK),walk=_bend(j,k,2.1),holes=PackedByteArray(),open=false})
	_clip_corners(j)

## 匝道分岔、辅路贴着的地方，转角的步道会伸到别的车行道上。记下哪几段不能铺；大半都不能铺的，
## 就不是路边，斑马线也不往那儿画
func _clip_corners(j: Junction) -> void:
	var around := _near(j.center,90,j.y)
	for k in j.corners.size():
		var q: Dictionary = j.corners[k]
		var count := 0
		for i in 13:
			var p: Vector2 = q.inner[i].lerp(q.outer[i],0.5)
			var hit := false
			for r in around:
				if j.stubs.has(2*r) or j.stubs.has(2*r+1): continue
				var c := Geometry2D.get_closest_point_to_segment(p,flow._start(2*r),flow._start(2*r+1))
				if c.distance_to(p)<net.widths[r]*0.5-0.5:
					hit = true
					break
			q.holes.append(int(hit))
			count += int(hit)
		q.open = count>=8
	for k in j.arms.size(): j.arms[k].zebra = j.arms[k].painted and not j.corners[k].open and not j.corners[k-1].open

## 转角的一条弧线，off 是离路沿多远
func _bend(j: Junction, k: int, off: float) -> PackedVector2Array:
	var a := j.arms[k]
	var b := j.arms[(k+1)%j.arms.size()]
	var from := a.at(j.center,a.start,a.hi+off)
	var to := b.at(j.center,b.start,b.lo-off)
	var m := _meet(a,b,off)
	var mid := (from+to)/2
	if m!=Vector2.INF and m.x<=a.start+0.1 and m.y<=b.start+0.1: mid = a.at(j.center,m.x,a.hi+off)
	# 离真正的拐角很远时（斜对着的两条侧路），先顺着路沿直走，到跟前再拐
	var enter := mid+mid.direction_to(from)*minf(mid.distance_to(from),FILLET) if j.wide else from
	var leave := mid+mid.direction_to(to)*minf(mid.distance_to(to),FILLET) if j.wide else to
	var pts := PackedVector2Array()
	for i in 13:
		var t := i/12.0
		pts.append(enter.lerp(mid,t).lerp(mid.lerp(leave,t),t))
	pts[0] = from
	pts[12] = to
	return pts

## 朝外 out 米落在哪条边上：[朝外的有向边, 从里往外数多少米]
func _locate(j: Junction, a: Arm, r: Road, out: float) -> Array:
	for i in r.chain.size():
		var p := (r.points[i]-j.center).dot(a.axis)
		var q := (r.points[i+1]-j.center).dot(a.axis)
		if q>=out or i==r.chain.size()-1:
			var l := r.points[i].distance_to(r.points[i+1])
			return [r.chain[i],clampf((out-p)/maxf(q-p,0.01),0,1)*l,l,i]
	return []

func _register(j: Junction, a: Arm) -> void:
	for r in a.roads:
		for q in [[a.stop,entries,limits,r.coming_in,a.leave],[a.cross,foot_entries,foot_limits,true,a.cross],
				[a.start,{},curb_limits,false,a.start]]:
			var line := _locate(j,a,r,q[0])
			var exit := _locate(j,a,r,q[4])
			if q[3]: q[1][line[0]^1] = {j=j,arm=a,road=r,along=line[2]-line[1]}
			for i in r.chain.size():
				if i==0 and r.through: continue   # 两头的臂共用这条边，见 _pierce
				var e := r.chain[i]
				if i<=line[3]: _cut(q[2],e^1,0.0,line[2]-line[1] if i==line[3] else -1.0)
				if i<=exit[3]: _cut(q[2],e,exit[1] if i==exit[3] else INF,INF)
		# 同一臂里两条路之间的步道（隔离带）让到斑马线外面，不压住斑马线。
		for side: int in [-1,1]:
			var mine := _side(j,a,r,a.leave)
			if not a.roads.any(func(o: Road) -> bool: return (_side(j,a,o,a.leave)-mine)*side>0.5): continue
			var exit := _locate(j,a,r,a.leave)
			for i in r.chain.size():
				if i==0 and r.through: continue
				var e := r.chain[i]
				# 朝外那条边的步道在右手边（side 为正的一侧），朝里那条在另一侧
				if side>0 and i<=exit[3]: _cut(curb_limits,e,exit[1] if i==exit[3] else INF,INF)
				if side<0 and i<=exit[3]: _cut(curb_limits,e^1,0.0,exit[2]-exit[1] if i==exit[3] else -1.0)
	for id in j.nodes:
		for e in _exits(id):
			if a.roads.any(func(r: Road) -> bool: return r.chain.has(e)): continue
			var far := _follow(e,LINK)
			if j.nodes.has(net.edges[far[-1]^1]) and _length(far)<=LINK:
				for q in far:
					for map in [limits,foot_limits,curb_limits]:
						_cut(map,q,INF,-1)
						_cut(map,q^1,INF,-1)

## 穿过路口的那条边两头都在路口外面时，中间空出一段；只有一头在外面的照常截短
func _pierce(j: Junction, e: int) -> void:
	var length := _length([e])
	for q in [[limits,"stop","leave"],[foot_limits,"cross","cross"],[curb_limits,"start","start"]]:
		var from := -1.0
		var to := INF
		for a in j.arms:
			for r in a.roads:
				if not r.through or (r.chain[0]>>1)!=(e>>1): continue
				var at := _locate(j,a,r,a.get(q[2] if r.chain[0]==e else q[1]))
				if at[3]>0: continue
				if r.chain[0]==e: to = at[1]
				else: from = length-at[1]
		if from<0 or to==INF:
			_cut(q[0],e,to if from<0 else 0.0,INF if from<0 and to<INF else from)
			_cut(q[0],e^1,length-from if to==INF and from>=0 else 0.0,length-to if from<0 and to<INF else INF if from>=0 else -1.0)
		else:
			holes.get_or_add(e,[]).append([q[0],Vector2(from,to)])
			holes.get_or_add(e^1,[]).append([q[0],Vector2(length-to,length-from)])

## 这条边上直的人行道，一段一段的
func curbs(e: int, length: float) -> Array[Vector2]:
	var v: Vector2 = curb_limits.get(e,Vector2(0,INF))
	var r: Array[Vector2] = [Vector2(maxf(0,v.x),minf(length,v.y))]
	for h in holes.get(e,[]):
		if not is_same(h[0],curb_limits): continue
		var next: Array[Vector2] = []
		for s in r:
			if h[1].y<=s.x or h[1].x>=s.y: next.append(s)
			else: next.append_array([Vector2(s.x,h[1].x),Vector2(h[1].y,s.y)])
		r = next
	return r.filter(func(s: Vector2) -> bool: return s.y>s.x)

## 里头最长的一段，一段都没有就是空的
func curb(e: int, length: float) -> Vector2:
	var best := Vector2(0,-1)
	for s in curbs(e,length): if s.y-s.x>best.y-best.x: best = s
	return best

func _cut(map: Dictionary, e: int, from: float, to: float) -> void:
	var v: Vector2 = map.get(e,Vector2(0,INF))
	map[e] = Vector2(maxf(v.x,from),minf(v.y,to))

## 提前算好这条路两头的路口，之后才能查 entries 和 limits
func learn(i: int) -> void:
	var a := net.edges[2*i]
	var b := net.edges[2*i+1]
	if not of_node.has(a): at_node(a)
	if not of_node.has(b): at_node(b)

## e 走到头会进哪个路口。中间隔着没有分岔的节点也算
func ahead(e: int) -> Junction:
	var chain := _follow(e,75)
	return at_node(net.edges[chain[-1]^1])

func usable(e: int, along: float, foot: bool) -> bool:
	learn(e>>1)
	var v: Vector2 = (foot_limits if foot else limits).get(e,Vector2(0,INF))
	for h in holes.get(e,[]):
		if is_same(h[0],foot_limits if foot else limits) and along>h[1].x-(0.5 if foot else 3.0) and along<h[1].y: return false
	return along>=v.x and along<=v.y-(0.5 if foot else 3.0)

## 沿 e 走到 along，前面要停的那个口。穿过路口的边上，过了口就不算了
func entry(e: int, along: float, foot := false) -> Dictionary:
	var q: Dictionary = (foot_entries if foot else entries).get(e,{})
	return {} if not q.is_empty() and q.road.through and along>q.along+3 else q

# ───────── 相位 ─────────
## 大路口一圈 80 秒：直行 24 绿 3 黄，再左转 8 绿 2 黄，然后换另一条路。小路口一圈 48 秒。
func cycle(j: Junction) -> float: return 80.0 if j.big else 48.0

func _clock(j: Junction, group: int) -> float:
	return fposmod(elapsed+j.shift-group*cycle(j)/2,cycle(j))

## [0 绿 1 黄 2 红, 还剩几秒]
func light(j: Junction, group: int, left := false) -> Array:
	if j.fault: return _by_hand(j,group)
	if j.has_meta("玩家协勤"):
		# 协勤只控制直行组；大路口独立左转相位不同时开放。
		if left and j.big: return [2,maxf(1,j.hand_for-(elapsed-j.hand_at))]
		return _by_hand(j,group)
	if j.has_meta("协勤清空至"):
		var wait: float = j.get_meta("协勤清空至")-elapsed
		if wait>0: return [2,wait]
		j.remove_meta("协勤清空至")
	var t := _clock(j,group)
	var from := 28.0 if left and j.big else 0.0
	var green := (8.0 if left else 24.0) if j.big else 21.0
	var amber := 2.0 if left and j.big else 3.0
	if t>=from and t<from+green: return [0,from+green-t]
	if t>=from+green and t<from+green+amber: return [1,from+green+amber-t]
	return [2,fposmod(from-t,cycle(j))]

# 灯坏了：没人管时各方向轮着蹭过去几辆，走得很慢；有人指挥就听他的，换边时先收住前一拨
func _by_hand(j: Junction, group: int) -> Array:
	if j.hand<0:
		var t := fposmod(elapsed+j.shift-group*14.0,28.0)
		return [0,6.0-t] if t<6 else [2,28.0-t]
	var since := maxf(0,elapsed-j.hand_at)
	if group!=j.hand: return [1,2.5-since] if group==j.hand_was and since<2.5 else [2,maxf(1,j.hand_for-since)]
	return [0,maxf(1,j.hand_for-since)] if since>=4 or j.hand_was<0 else [2,4-since]

## 站在路口当中的人放行 group 那一组
func conduct(j: Junction, group: int, seconds := 22.0) -> void:
	if j.hand==group: return
	j.hand_was = j.hand
	j.hand = group
	j.hand_at = elapsed
	j.hand_for = seconds

## 路口当中哪儿能站人：离每条行车线都有两米的地方里，挑最靠中间的。站不下是 INF
func stand(j: Junction) -> Vector2:
	if j.post!=Vector2.INF or j.has_meta("站不下"): return j.post
	var lines := []
	for a in j.arms:
		for r in a.roads:
			if not r.coming_in: continue
			var e: int = _locate(j,a,r,a.stop)[0]^1
			var n: int = flow._lanes(e)[0]
			for lane in n:
				var all := choices(j,a,5.5)
				for kind in moves(j,a,lane,n):
					for way: Array in all.get(kind,[]):
						var out: int = _locate(j,way[0],way[1],way[0].leave)[0]
						var m: int = flow._lanes(out)[0]
						for to in ([0] if kind==LEFT else [m-1] if kind==RIGHT else range(m)):
							lines.append(curve(j,a,r,flow._lane_side(e,lane),way[0],way[1],flow._lane_side(out,to)).points)
	var best := INF
	for x in range(-8,9):
		for z in range(-8,9):
			var p := j.center+Vector2(x,z)
			if p.distance_to(j.center)>=best: continue
			var free := true
			for pts: PackedVector2Array in lines:
				for i in pts.size()-1:
					if Geometry2D.get_closest_point_to_segment(p,pts[i],pts[i+1]).distance_to(p)<2.0:
						free = false
						break
				if not free: break
			if free:
				best = p.distance_to(j.center)
				j.post = p
	if best==INF: j.set_meta("站不下",true)
	return j.post

## 行人灯：和横穿这条斑马线的车相反，跟着另一条路的直行绿灯。返回 [0 走 2 停, 还剩几秒]
func walk_light(j: Junction, a: Arm) -> Array:
	var other := light(j,1-a.group)
	if other[0]==0: return [0,other[1]+3]
	if other[0]==1: return [0,other[1]]
	return [2,other[1]]

func set_green(j: Junction, group: int) -> void:
	elapsed = fposmod(group*cycle(j)/2-j.shift,cycle(j))

# ───────── 过路口 ─────────
static func turn_kind(from: Arm, to: Arm) -> int:
	var angle := rad_to_deg((-from.axis).angle_to(to.axis))
	return AHEAD if absf(angle)<42 else (RIGHT if angle>0 else LEFT)

## 这一臂的车能往哪几条路走：{转向: [[臂, 路], …]}
func choices(j: Junction, from: Arm, w := 0.0) -> Dictionary:
	var r := {}
	for a in j.arms:
		if a==from: continue
		for road in a.roads:
			if road.going_out and road.half*2>=w: r.get_or_add(turn_kind(from,a),[]).append([a,road])
	return r

## 第 lane 条车道（从左数）准走哪几个方向，地上的箭头也照这个画
func moves(j: Junction, from: Arm, lane: int, n: int) -> Array:
	var all := choices(j,from).keys()
	all.sort()
	if n==1 or all.size()<=1: return all
	if lane==0:
		if LEFT in all: return [LEFT] if j.big or not AHEAD in all else [LEFT,AHEAD]
		return [AHEAD] if AHEAD in all else all
	if lane==n-1:
		if RIGHT in all: return [AHEAD,RIGHT] if AHEAD in all else [RIGHT]
		return [AHEAD] if AHEAD in all else all
	return [AHEAD] if AHEAD in all else ([LEFT] if lane<n/2.0 else [RIGHT])

## 从停止线到对面出口的行车线，side 都是相对各自路中线、按行驶方向右手为正
func curve(j: Junction, from: Arm, road: Road, side: float, to: Arm, exit: Road, exit_side: float) -> Dictionary:
	var key := [j.nodes[0],road.chain[0],roundi(side*20),exit.chain[0],roundi(exit_side*20)]
	if _curves.has(key): return _curves[key]
	var a := from.at(j.center,from.stop,_side(j,from,road,from.stop)-side)
	var b := to.at(j.center,to.leave,_side(j,to,exit,to.leave)+exit_side)
	var h := -from.axis
	var l := a.distance_to(b)
	var ka := l/3
	var kb := l/3
	var det := h.cross(to.axis)
	if absf(det)>0.5:
		# 朝两条车道线的交点走，过了斑马线才开始拐。
		var t := (b-a).cross(to.axis)/det
		var u := (a-b).cross(h)/det
		if t>1 and u>1:
			ka = t*0.66
			kb = u*0.66
	var pts := PackedVector2Array()
	var far := PackedFloat32Array()
	var total := 0.0
	var n := maxi(8,ceili(l/1.2))
	for i in n+1:
		var p := a.bezier_interpolate(a+h*ka,b-to.axis*kb,b,float(i)/n)
		if i>0: total += p.distance_to(pts[-1])
		pts.append(p)
		far.append(total)
	var out := _locate(j,to,exit,to.leave)
	var r := {points=pts,far=far,length=total,edge=out[0],along=out[1],kind=turn_kind(from,to),to=to,side=exit_side+_side(j,to,exit,to.leave)}
	_curves[key] = r
	return r

static func sample(c: Dictionary, s: float) -> Vector2:
	var far: PackedFloat32Array = c.far
	var i := clampi(far.bsearch(s),1,far.size()-1)
	return c.points[i-1].lerp(c.points[i],clampf((s-far[i-1])/maxf(far[i]-far[i-1],0.001),0,1))

## 一臂在朝外 out 米处两侧路沿的横向位置
func edges_at(j: Junction, a: Arm, out: float) -> Vector2:
	var v := Vector2(INF,-INF)
	for r in a.roads:
		var side := _side(j,a,r,out)
		v = Vector2(minf(v.x,side-r.half),maxf(v.y,side+r.half))
	return v

## 斑马线上，横向 side 附近有没有人
func busy(a: Arm, j: Junction, side: float, room: float) -> bool:
	for p: Node3D in a.walkers:
		if absf((Vector2(p.position.x,p.position.z)-j.center).dot(a.right)-side)<room: return true
	return false

# ───────── 行人绕路口 ─────────
## 从 arm 的一侧（1 是 hi，-1 是 lo）走到 to 的一侧，只沿转角和斑马线走。
## 返回一串 [点, 正在过哪一臂]；过街的那一步前要等灯
func stroll(j: Junction, from: Arm, side: int, to: Arm, to_side: int, jitter: float) -> Array:
	var n := j.arms.size()
	var a := j.arms.find(from) if side>0 else posmod(j.arms.find(from)-1,n)
	var b := j.arms.find(to) if to_side>0 else posmod(j.arms.find(to)-1,n)
	var steps := posmod(b-a,n)
	var dir := 1
	if steps>n-steps:
		dir = -1
		steps = n-steps
	var path := []
	var corner := a
	if j.corners[a].open or j.corners[b].open: return []
	# 站在哪一臂的斑马线口；同一个转角上从一臂的口绕到另一臂的口。
	var here := from
	for i in steps:
		var over := j.arms[(corner+1)%n] if dir>0 else j.arms[corner]
		_round(j,corner,here,over,path)
		var s := 1 if dir<0 else -1
		path.append([_landing(j,over,s,jitter),null])
		path.append([_landing(j,over,-s,jitter),over])
		here = over
		corner = posmod(corner+dir,n)
		if j.corners[corner].open: return []
	_round(j,corner,here,to,path)
	path.append([_landing(j,to,to_side,0.0),null])
	return path

func _landing(j: Junction, a: Arm, side: int, jitter: float) -> Vector2:
	return a.at(j.center,a.cross+jitter,a.hi+1.35 if side>0 else a.lo-1.35)

func _round(j: Junction, corner: int, from: Arm, to: Arm, path: Array) -> void:
	if from==to: return
	var pts: PackedVector2Array = j.corners[corner].walk
	if j.arms[corner]==from:
		for i in range(0,13,2): path.append([pts[i],null])
	else:
		for i in range(12,-1,-2): path.append([pts[i],null])

## 走出路口后接着走哪条边：[有向边, 位置]。双向路的人行道只往右手边走，走不了就是空
func walk_out(j: Junction, a: Arm, side: int) -> Array:
	var road: Road = a.roads[0]
	for r in a.roads:
		if (_side(j,a,r,a.cross)-_side(j,a,road,a.cross))*side>0: road = r
	if side<0 and road.going_out and road.coming_in: return []
	var q := _locate(j,a,road,a.cross)
	return [q[0],q[1]] if flow._allowed(q[0],true) else []

## 驶入边 e 前面那条斑马线：{j, arm, center, across, half}
func crosswalk(e: int) -> Dictionary:
	learn(e>>1)
	if not entries.has(e): return {}
	var q: Dictionary = entries[e]
	var a: Arm = q.arm
	if not a.zebra: return {}
	return {j=q.j,arm=a,center=a.at(q.j.center,a.cross,(a.lo+a.hi)/2),across=a.right,half=(a.hi-a.lo)/2}

## p 离最近的路口铺面还有多远，够 far 就不细算
func clear_of(p: Vector2, far: float) -> bool:
	var k := Vector2i((p/Network.TILE).floor())
	for x in range(-1,2):
		for z in range(-1,2):
			for i: int in net.tiles.get(k+Vector2i(x,z),[]):
				for e in [2*i,2*i+1]:
					if flow._start(e).distance_to(p)>far: continue
					if at_node(net.edges[e]): return false
	return true
