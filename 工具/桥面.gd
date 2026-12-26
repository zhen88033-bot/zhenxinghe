extends RefCounted
## 高架和匝道怎么接：工具/市区.gd 造桥、工具/生成地图.gd 做路网都用这一份，桥面和车流的高度才对得上。
##   level()  两条路的铺面还叠着的时候，把次要那条的高度接平到主要那条上，离开以后再缓缓回到原来的高度
##            接不平又只叠着一条边的，把次要那条往外挪开
##   opens()  桥边这一点是不是落在别的路的车道里。是的话护栏要断开，不然就横在路中间
##   foot()   桥墩落在这儿会不会戳进底下的路
const CELL := 40.0
const NEAR := 6.0     # 多远取一点
const JOIN := 2.6     # 高差在这以内算接在一起；再高就是上下两层
const WHOLE := 4.8    # 同一段重叠里最多差这么多，还能整段接平
const APART := 3.5    # 上下两层至少隔这么高，底下才过得去人和车
const CROSS := 0.9    # 两座桥交叉、互不相连，数据里高差过了这个数就是一座跨一座，不能压到一个平面上
const OVER := 4.6     # 桥跨桥至少隔这么高：扣掉桥板厚度，底下还得过得去公交车
const CLIMB := 0.045  # 上头那座抬起来以后，按这个坡度往两边缓下去
const DEEP := 0.25    # 叠进来的宽度占到自己路宽的几成，才算真的叠着
const ROUND := 7.0    # 坡度转折处前后抹多长
const STEEP := 0.18    # 最陡，约十度
const BESIDE := 4.6   # 并排的两座桥高差在这以内，低的那条会蹭到高的那条的桥板
const SHIFT := 4.5    # 最多往外挪这么远，叠得再多就不是并排了
const GRADE := 0.035  # 接平以后按这个坡度回到原来的高度
const SEAM := 0.9     # 首尾相接的两条路，接头高差在这以内才算连着
const RAMP := 0.07    # 对齐接头时按这个坡度缓回去

# 底图里缺的几截匝道。at 是要接着画下去的那条路的最后一个点，对不上就说明底图换过了，不补
# bare 是只铺沥青不画线、垫在别的路底下，免得出口的边线斜压在主桥的车道上
# 星华广场北边那座环形立交：右环下来的车并进主桥右侧的联络道，主桥上的车也从联络道拐进左环，底图里这一段是断的
const TAIL := {road=1305,at=Vector2(499.2,-5084.3),p=[[470.0,-5082.0,6.5],[417.1,-5075.5,6.5]]}
const HEAD := {road=1223,y=6.5}
const EXIT := {c=1,w=8.0,o=1,bare=true,p=[[544.4,-5075.5,6.5],[508.0,-5077.6,6.5],[470.0,-5082.0,6.5]]}
const LOOP := 200.0   # 一路净拐过这么多度的匝道算环道
const BEND := 5.0     # 环道每隔这么远一个点，看着才是圆的

var roads: Array      # 和数据里的 roads 一样，p 是 [[x, z, 离地], …]
var nodes := {}       # 路口点 -> {经过它的路: true}
var under := {}       # 路 -> {头顶那座桥: {路口点: true}}，整条辅路都从桥下过，不许接上去
var spans := {}       # 路 -> {另一条路: [[交叉的地方, 1 是它在上头 -1 是我在上头, 原来差多高], …]}，桥跨桥的地方
var rounds := {}      # 描圆了的路，桥墩要按整条路匀着立
var cells := {}       # 小格 -> [[路, 起点, 终点, 起点高, 终点高, 半宽], …]

func _init(list: Array) -> void:
	roads = list.duplicate()
	_mend()
	_round()
	for i in roads.size():
		_index(i)
		for q in roads[i].p: nodes.get_or_add(_node(Vector2(q[0],q[1])),{})[i] = true

func _spot(q: Array) -> Vector2: return Vector2(q[0],q[1])

func _mend() -> void:
	if roads.size()<=TAIL.road or _spot(roads[TAIL.road].p[-1]).distance_to(TAIL.at)>0.5: return
	var ring: Dictionary = roads[TAIL.road].duplicate(true)
	ring.p[-1][2] = TAIL.p[0][2]
	ring.p.append_array(TAIL.p.duplicate(true))
	roads[TAIL.road] = ring
	var lane: Dictionary = roads[HEAD.road].duplicate(true)
	lane.p[0][2] = HEAD.y
	roads[HEAD.road] = lane
	roads.append(EXIT.duplicate(true))

# 环道在底图里只有十几个折点，看着是多边形：沿原来的点描成圆弧。首尾接着环道的那几条匝道一起描，接头才不打折
func _round() -> void:
	var tips := {}  # 路头 -> [[路, 是不是末尾], …]
	var rings := []
	for i in roads.size():
		var p: Array = roads[i].p
		if not _high(i) or not roads[i].o or roads[i].c!=1: continue
		for end in 2: tips.get_or_add(_node(_spot(p[-1 if end else 0])),[]).append([i,end])
		var turn := 0.0
		for j in range(1,p.size()-1): turn += (_spot(p[j])-_spot(p[j-1])).angle_to(_spot(p[j+1])-_spot(p[j]))
		if absf(turn)>=deg_to_rad(LOOP) and _long(i)<600.0: rings.append(i)
	for i: int in rings:
		rounds[i] = true
		for end in 2:
			for q: Array in tips[_node(_spot(roads[i].p[-1 if end else 0]))]:
				if q[1]!=end: rounds[q[0]] = true
	var done := {}
	for i: int in rounds:
		var p: Array = roads[i].p
		# 首尾往外借一个点，两条路在接头处朝同一个方向
		var ends := []
		for end in 2:
			var tip := _spot(p[-1 if end else 0])
			var lead := tip*2.0-_spot(p[-2 if end else 1])
			for q: Array in tips[_node(tip)]:
				if q[1]!=end: lead = _spot(roads[q[0]].p[1 if end else -2])
			ends.append(lead)
		var out := [p[0]]
		for j in p.size()-1:
			var a := _spot(p[j])
			var b := _spot(p[j+1])
			var before: Vector2 = _spot(p[j-1]) if j>0 else ends[0]
			var after: Vector2 = _spot(p[j+2]) if j<p.size()-2 else ends[1]
			var l := a.distance_to(b)
			var u := _heading(before,a,b)*l
			var v := _heading(a,b,after)*l
			var n := maxi(1,ceili(l/BEND))
			for k in range(1,n):
				var t := float(k)/n
				var c := a.bezier_interpolate(a+u/3.0,b-v/3.0,b,t)
				out.append([c.x,c.y,lerpf(p[j][2],p[j+1][2],t)])
			out.append(p[j+1])
		done[i] = out
	for i: int in done:
		var r: Dictionary = roads[i].duplicate()
		r.p = done[i]
		roads[i] = r

# 过 a、b、c 三点的圆在 b 处朝哪边走：离得近的那一段说了算
func _heading(a: Vector2, b: Vector2, c: Vector2) -> Vector2:
	var u := b-a
	var v := c-b
	return (u.normalized()*v.length()+v.normalized()*u.length()).normalized()

func _long(i: int) -> float:
	var l := 0.0
	for j in roads[i].p.size()-1: l += _spot(roads[i].p[j]).distance_to(_spot(roads[i].p[j+1]))
	return l

func _node(p: Vector2) -> Vector2i: return Vector2i((p*5.0).round())

func _index(i: int) -> void:
	var r: Dictionary = roads[i]
	for j in r.p.size()-1:
		var a := Vector2(r.p[j][0],r.p[j][1])
		var b := Vector2(r.p[j+1][0],r.p[j+1][1])
		if a.distance_to(b)<0.05: continue
		var s := [i,a,b,float(r.p[j][2]),float(r.p[j+1][2]),r.w/2.0]
		var seen := {}
		var n := ceili(a.distance_to(b)/15.0)
		var reach: float = r.w/2.0+13.0
		for k in n+1:
			var p := a.lerp(b,float(k)/n)
			for x in range(floori((p.x-reach)/CELL),floori((p.x+reach)/CELL)+1):
				for y in range(floori((p.y-reach)/CELL),floori((p.y+reach)/CELL)+1):
					var c := Vector2i(x,y)
					if seen.has(c): continue
					seen[c] = true
					cells.get_or_add(c,[]).append(s)

func _forget(i: int) -> void:
	var r: Dictionary = roads[i]
	var seen := {}
	for j in r.p.size()-1:
		var a := Vector2(r.p[j][0],r.p[j][1])
		var b := Vector2(r.p[j+1][0],r.p[j+1][1])
		var n := ceili(a.distance_to(b)/15.0)+1
		var reach: float = r.w/2.0+13.0
		for k in n+1:
			var p := a.lerp(b,float(k)/n)
			for x in range(floori((p.x-reach)/CELL),floori((p.x+reach)/CELL)+1):
				for y in range(floori((p.y-reach)/CELL),floori((p.y+reach)/CELL)+1): seen[Vector2i(x,y)] = true
	for c in seen:
		if cells.has(c): cells[c] = cells[c].filter(func(s: Array) -> bool: return s[0]!=i)

## p 落在哪些别的路上：路 -> [离中线多远, 那儿多高, 路的走向, 中线上最近的点]。grow 是把路放宽多少
func over(p: Vector2, me: int, grow := 0.0) -> Dictionary:
	var r := {}
	for s: Array in cells.get(Vector2i((p/CELL).floor()),[]):
		if s[0]==me: continue
		var ab: Vector2 = s[2]-s[1]
		var t := clampf((p-s[1]).dot(ab)/ab.length_squared(),0.0,1.0)
		var d := p.distance_to(s[1]+ab*t)
		if d>s[5]+grow or (r.has(s[0]) and r[s[0]][0]<=d): continue
		r[s[0]] = [d,lerpf(s[3],s[4],t),ab.normalized(),s[1]+ab*t]
	return r

func _high(i: int) -> bool:
	for q in roads[i].p:
		if q[2]>=0.3: return true
	return false

## 接平高度。roads 换成新的，原来的数据不动。返回动了几条路
func level() -> int:
	var order := []
	for i in roads.size():
		if _high(i): order.append(i)
	# 等级高的、长的是主桥，匝道迁就主桥
	var worth := {}
	for i: int in order:
		worth[i] = _long(i)-roads[i].c*100000.0
	order.sort_custom(func(a: int,b: int) -> bool: return a<b if worth[a]==worth[b] else worth[a]>worth[b])
	# 桥跨桥时抬上头那座，不把底下那座往坑里压：上头的排到底下的后面去
	_across(order)
	for again in 3:
		for i: int in spans:
			var last := -1
			for o: int in spans[i]:
				if spans[i][o].any(func(q: Array) -> bool: return q[1]<0.0): last = maxi(last,order.find(o))
			var now := order.find(i)
			if last<now: continue
			order.insert(last+1,i)
			order.remove_at(now)
	var rank := {}  # 地面上的路不动，排在最前
	for k in order.size(): rank[order[k]] = k+1
	var changed := {}
	var was := _seams()
	roads = roads.duplicate()
	_beneath(order,rank)
	for i: int in _hoist(): changed[i] = true
	for again in 5:
		for i: int in order:
			if _fit(i,rank): changed[i] = true
	for i: int in order:
		if _part(i,rank): changed[i] = true
	for i: int in order:
		if _meet(i,rank): changed[i] = true
	# 对齐一处可能带动旁边的接头，多走几遍
	for again in 4:
		var moved := _level_seams(was,rank)
		if moved.is_empty(): break
		changed.merge(moved)
	return changed.size()

# 原来就连着的接头：[路口点, 路甲, 路乙]
func _seams() -> Array:
	var r := []
	for n: Vector2i in nodes:
		var ids: Array = nodes[n].keys()
		for x in ids.size():
			for y in range(x+1,ids.size()):
				if absf(_at(ids[x],n)-_at(ids[y],n))<=SEAM: r.append([n,ids[x],ids[y]])
	return r

func _at(i: int, n: Vector2i) -> float:
	for q in roads[i].p:
		if _node(Vector2(q[0],q[1]))==n: return q[2]
	return NAN

## 原来连着、现在错开了的接头：[路口点, 路甲, 路乙, 高差]。before 是改之前的 _seams()
func cliffs(before: Array) -> Array:
	var r := []
	for q: Array in before:
		var gap := absf(_at(q[1],q[0])-_at(q[2],q[0]))
		if not gap<=SEAM: r.append([q[0],q[1],q[2],gap])
	return r

# 接头两边各接各的，会错开一截：挪一条过去对齐
func _level_seams(before: Array, rank: Dictionary) -> Dictionary:
	var moved := {}
	for q: Array in cliffs(before):
		var gap := _at(q[2],q[0])-_at(q[1],q[0])
		if absf(gap)<=SEAM: continue  # 前面挪别的路时顺带对齐了
		var a: int = q[1]
		var b: int = q[2]
		# 让 a 是该挪的那条：上下有别的桥顶着的不动，其余次要的让主要的
		var held_a := _held(a,q[0],rank)
		var held_b := _held(b,q[0],rank)
		if (held_a and not held_b) or (held_a==held_b and rank.get(a,0)<rank.get(b,0)):
			a = q[2]
			gap = -gap
		if not rank.has(a): continue
		_shift(a,q[0],gap)
		# 抬上来以后和旁边的高桥挨近了，跟着它走一段，不然半边车道会钻到桥板底下
		if gap>0.0:
			for again in 4:
				if not _fit(a,rank,true): break
		var lip := _lip(a,q[2] if a==q[1] else q[1],q[0])
		if lip>0.1: _shift(a,q[0],-lip)
		moved[a] = true
	return moved

# 路头横着顶在一条有坡的路上，下坡那边的桥角会翘出对方的路面：翘多少，压下去一半，两边都迈得过去
func _lip(i: int, o: int, n: Vector2i) -> float:
	var p: Array = roads[i].p
	var tip := Vector2(n)/5.0
	var next: Array = p[1] if _node(Vector2(p[0][0],p[0][1]))==n else p[-2]
	var side: Vector2 = (Vector2(next[0],next[1])-tip).normalized().orthogonal()*roads[i].w/2.0
	var low := _at(o,n)
	for end: Vector2 in [tip+side,tip-side]:
		var found := over(end,i)
		if found.has(o): low = minf(low,found[o][1])
	return minf((_at(o,n)-low)/2.0,SEAM/2.0)

# 这个接头是不是刚好从别的桥底下（或上头）隔开着过去，挪了就会撞上
func _held(i: int, n: Vector2i, rank: Dictionary) -> bool:
	var y := _at(i,n)
	var found := over(Vector2(n)/5.0,i,roads[i].w/2.0-0.2)
	for o: int in found:
		if nodes[n].has(o) or rank.get(o,0)>=rank.get(i,0): continue
		if roads[o].w/2.0+roads[i].w/2.0-found[o][0]<roads[i].w*DEEP: continue
		var gap := absf(found[o][1]-y)
		if gap>2.9 and gap<(OVER+0.8 if _span(i,o,Vector2(n)/5.0)!=0.0 else 4.3): return true
	return false

# 把第 i 条路在接头 n 处抬高 up，往两边缓回原来的高度。两头不是这个接头的不动
func _shift(i: int, n: Vector2i, up: float) -> void:
	var r: Dictionary = roads[i]
	var at := _walk(r)
	var s := 0.0
	for q: Array in at:
		if q[3] and _node(q[0])==n:
			s = q[2]
			break
	var whole: float = at[-1][2]
	var run := maxf(30.0,absf(up)/RAMP)
	var p := []
	for q: Array in at:
		var far: float = minf(run,s if q[2]<s else whole-s)
		var part := 1.0 if q[2]==s else maxf(0.0,1.0-absf(q[2]-s)/maxf(0.01,far))
		p.append([q[0].x,q[0].y,maxf(0.0,q[1]+up*part),q[3],q[2]])
	_forget(i)
	var copy := r.duplicate()
	copy.p = _thin(p)
	roads[i] = copy
	_index(i)

# 桥下的辅路常切成首尾相接的几条：中间一小条单看和桥面一样高，像是接在桥上，前后两条却从桥下过。
# 顺着接头传过去，整条都算在桥下。真和那座桥有路口相连的不算
func _beneath(order: Array, rank: Dictionary) -> void:
	var laps := []  # 每段重叠：[路, 桥, 路口点, 是不是在桥下, 能不能算到桥下]
	var by := {}    # [路口点, 桥] -> [第几段重叠, …]
	for i: int in order:
		var at := _walk(roads[i])
		for q: Dictionary in _laps(i,at,rank):
			var tips := []
			for k: int in q.ks:
				if at[k][3] and nodes[_node(at[k][0])].size()>1: tips.append(_node(at[k][0]))
			for n: Vector2i in tips: by.get_or_add([n,q.o],[]).append(laps.size())
			laps.append([i,q.o,tips,_apart(q) and q.widest>0.0,not q.joined and _high(q.o)])
	var todo := range(laps.size()).filter(func(x: int) -> bool: return laps[x][3])
	while not todo.is_empty():
		var q: Array = laps[todo.pop_back()]
		for n: Vector2i in q[2]:
			for x: int in by[[n,q[1]]]:
				var u: Array = laps[x]
				if u[3] or not u[4] or absf(_at(u[0],n)-_at(q[0],n))>SEAM: continue
				u[3] = true
				var here: Dictionary = under.get_or_add(u[0],{}).get_or_add(u[1],{})
				for m: Vector2i in u[2]: here[m] = true
				todo.append(x)

# 桥跨桥：中线真的交叉、交叉的地方没有路口、数据里又分得出高低的，记下谁在上头。
# 只看铺面重叠分不出来：高差一两米的会被当成并线接平，两层桥就焊成了一个十字路口
func _across(order: Array) -> void:
	for i: int in order:
		for j in roads[i].p.size()-1:
			var a := _spot(roads[i].p[j])
			var b := _spot(roads[i].p[j+1])
			var seen := {}
			for k in ceili(a.distance_to(b)/15.0)+1:
				for s: Array in cells.get(Vector2i((a.lerp(b,minf(1.0,k*15.0/maxf(0.01,a.distance_to(b))))/CELL).floor()),[]):
					if s[0]==i or seen.has(s): continue
					seen[s] = true
					var hit = Geometry2D.segment_intersects_segment(a,b,s[1],s[2])
					if hit==null: continue
					var mine := lerpf(roads[i].p[j][2],roads[i].p[j+1][2],a.distance_to(hit)/a.distance_to(b))
					var its := lerpf(s[3],s[4],s[1].distance_to(hit)/s[1].distance_to(s[2]))
					if absf(its-mine)<CROSS or minf(mine,its)<APART: continue
					if nodes.get(_node(hit),{}).has(i) and nodes[_node(hit)].has(s[0]): continue
					spans.get_or_add(i,{}).get_or_add(s[0],[]).append([hit,signf(its-mine),absf(its-mine)])

# 把上头那座抬到够高。一条路常常只有百来米，光在自己身上起落会陡成滑梯，所以坡顺着接头传给前后连着的匝道
func _hoist() -> Array:
	var walks := {}   # 路 -> _walk()
	var here := {}    # 路口点 -> [[路, 第几点], …]
	var lift := {}    # 路 -> [每点抬多高, …]
	for i in roads.size():
		if not _high(i): continue
		walks[i] = _walk(roads[i])
		for k in walks[i].size():
			if walks[i][k][3]: here.get_or_add(_node(walks[i][k][0]),[]).append([i,k])
	for i: int in spans:
		for o: int in spans[i]:
			for q: Array in spans[i][o]:
				if q[1]>0.0: continue
				var up: float = OVER-q[2]
				if up<=0.0: continue
				var flat: float = roads[o].w/2.0+4.0
				var far := flat+up/CLIMB
				var start := 0
				for k in walks[i].size():
					if walks[i][k][0].distance_to(q[0])<walks[i][start][0].distance_to(q[0]): start = k
				# 从交叉的地方沿着路往外走，走到 far 为止
				var best := {}
				var todo := [[i,start,walks[i][start][0].distance_to(q[0])]]
				while not todo.is_empty():
					var now: Array = todo.pop_back()
					var id := Vector2i(now[0],now[1])
					if now[2]>=far or best.get(id,INF)<=now[2]: continue
					best[id] = now[2]
					var at: Array = walks[now[0]]
					for k: int in [now[1]-1,now[1]+1]:
						if k>=0 and k<at.size(): todo.append([now[0],k,now[2]+absf(at[k][2]-at[now[1]][2])])
					if not at[now[1]][3]: continue
					for n: Array in here[_node(at[now[1]][0])]:
						if n[0]!=o and absf(walks[n[0]][n[1]][1]-at[now[1]][1])<=SEAM: todo.append([n[0],n[1],now[2]])
				for id: Vector2i in best:
					if not lift.has(id.x):
						lift[id.x] = []
						lift[id.x].resize(walks[id.x].size())
						lift[id.x].fill(0.0)
					# 快落到地面的地方不抬，匝道脚才还在地上
					var more := up*(1.0-smoothstep(flat,far,best[id]))*clampf(walks[id.x][id.y][1]/4.0,0.0,1.0)
					lift[id.x][id.y] = maxf(lift[id.x][id.y],more)
	for i: int in lift:
		var p := []
		for k in walks[i].size():
			var q: Array = walks[i][k]
			p.append([q[0].x,q[0].y,q[1]+lift[i][k],q[3],q[2]])
		_forget(i)
		var copy: Dictionary = roads[i].duplicate()
		copy.p = _thin(p)
		roads[i] = copy
		_index(i)
	return lift.keys()

# 第 i 条路在 p 这儿是不是和 o 一上一下：1 是 o 在上头，-1 是 i 在上头，0 不是
func _span(i: int, o: int, p: Vector2) -> float:
	for q: Array in spans.get(i,{}).get(o,[]):
		if p.distance_to(q[0])<(roads[i].w+roads[o].w)/2.0+NEAR: return q[1]
	return 0.0

# 沿路每隔 NEAR 取一点：[位置, 高, 走了多远, 是不是原来的点]
func _walk(r: Dictionary) -> Array:
	var at := []
	var along := 0.0
	for j in r.p.size():
		var b := Vector2(r.p[j][0],r.p[j][1])
		if j>0:
			var a := Vector2(r.p[j-1][0],r.p[j-1][1])
			var l := a.distance_to(b)
			var n := ceili(l/NEAR)
			for k in range(1,n): at.append([a.lerp(b,float(k)/n),lerpf(r.p[j-1][2],r.p[j][2],float(k)/n),along+l*k/n,false])
			along += l
		at.append([b,float(r.p[j][2]),along,true])
	return at

# 两座桥并排走、高度接不平，铺面却叠着一条边：靠边的车道会撞上高的那座的桥板。
# 把次要的这条往外挪开叠着的宽度。两头和路口不动，路网才不会断
func _part(i: int, rank: Dictionary) -> bool:
	var r: Dictionary = roads[i]
	var at := _walk(r)
	var push := [[],[]]  # 往左、往右各要挪多远
	var room := []       # 离两头和路口多远，近了就挪不了那么多
	var ways := []
	for k in at.size():
		var way: Vector2 = (at[mini(k+1,at.size()-1)][0]-at[maxi(k-1,0)][0]).normalized()
		ways.append(way)
		var fixed: bool = k==0 or k==at.size()-1 or (at[k][3] and nodes.get(_node(at[k][0]),{}).size()>1)
		room.append(0.0 if fixed else INF)
		for side in 2: push[side].append(0.0)
		var found := over(at[k][0],i,r.w/2.0+0.5)
		for o: int in found:
			if rank.get(o,INF)>=rank[i] or absf(way.dot(found[o][2]))<0.9: continue
			var gap := absf(found[o][1]-at[k][1])
			var need: float = roads[o].w/2.0+r.w/2.0+0.5-found[o][0]
			if gap<0.35 or gap>BESIDE or need>SHIFT: continue
			var side := 0 if Vector2(way.y,-way.x).dot(at[k][0]-found[o][3])>0.0 else 1  # 0 往左，1 往右
			push[side][k] = maxf(push[side][k],need)
	if push[0].max()<=0.0 and push[1].max()<=0.0: return false
	for q: Array in [range(1,at.size()),range(at.size()-2,-1,-1)]:
		var back := -1 if q[0]==1 else 1
		for k: int in q:
			var l := absf(at[k][2]-at[k+back][2])
			room[k] = minf(room[k],room[k+back]+l*0.35)
			for side in 2: push[side][k] = maxf(push[side][k],push[side][k+back]-l*0.2)
	var p := []
	for k in at.size():
		var off := clampf(push[0][k]-push[1][k],-room[k],room[k])
		var q: Vector2 = at[k][0]+Vector2(ways[k].y,-ways[k].x)*off
		p.append([q.x,q.y,at[k][1],at[k][3],at[k][2]])
	_forget(i)
	var copy := r.duplicate()
	copy.p = _thin(p)
	roads[i] = copy
	_index(i)
	return true

# 桥头接在别的桥上，抹圆坡度时可能差出一截台阶：把桥头对齐过去，十几米里缓回来
func _meet(i: int, rank: Dictionary) -> bool:
	var r: Dictionary = roads[i]
	var at := _walk(r)
	var whole: float = at[-1][2]
	var lift := [0.0,0.0]
	for tip in 2:
		var q: Array = at[0 if tip==0 else -1]
		var found := over(q[0],i)
		for o: int in nodes.get(_node(q[0]),{}):
			if rank.get(o,INF)>=rank[i] or not found.has(o): continue
			var gap: float = found[o][1]-q[1]
			if absf(gap)<=1.0 and absf(gap)>absf(lift[tip]): lift[tip] = gap
	if maxf(absf(lift[0]),absf(lift[1]))<0.08: return false
	var p := []
	for q: Array in at:
		var up: float = lift[0]*maxf(0.0,1.0-q[2]/minf(18.0,whole))+lift[1]*maxf(0.0,1.0-(whole-q[2])/minf(18.0,whole))
		p.append([q[0].x,q[0].y,maxf(0.0,q[1]+up),q[3],q[2]])
	_forget(i)
	var copy := r.duplicate()
	copy.p = _thin(p)
	roads[i] = copy
	_index(i)
	return true

# 第 i 条路和更要紧的路一段段的重叠：o 是那条路，ks 是哪几点，lap 是每点的高差，least、most 是最小最大的高差，
# widest 是最大那处带正负号的高差，joined 是有没有路口相连
func _laps(i: int, at: Array, rank: Dictionary, deep := DEEP) -> Array:
	var r: Dictionary = roads[i]
	var laps := {}   # 重叠着的路 -> {第几点: 高差}
	for k in at.size():
		var found := over(at[k][0],i,r.w/2.0-0.2)
		for o: int in found:
			if rank.get(o,0)>=rank[i]: continue
			var gap: float = found[o][1]-at[k][1]
			# 只是边上蹭着（匝道贴着辅路走）的不强拉，差得不多才顺手抹平
			if roads[o].w/2.0+r.w/2.0-found[o][0]<r.w*deep and absf(gap)>1.0: continue
			laps.get_or_add(o,{})[k] = gap
	var list := []
	for o: int in laps:
		var lap: Dictionary = laps[o]
		var ks := lap.keys()
		var from := 0
		for x in ks.size():
			if x<ks.size()-1 and ks[x+1]-ks[x]<=2: continue
			var q := {o=o,ks=ks.slice(from,x+1),lap=lap,least=INF,most=0.0,widest=0.0,joined=false}
			for k: int in q.ks:
				var gap := absf(lap[k])
				q.least = minf(q.least,gap)
				if gap>=q.most:
					q.most = gap
					q.widest = lap[k]
				if at[k][3] and gap<=JOIN and nodes.get(_node(at[k][0]),{}).has(o): q.joined = true
			list.append(q)
			from = x+1
	return list

# 不相连、也从没挨近过的才是上下两层：隔开，别接平。同一平面上的左右两幅路不算
func _apart(q: Dictionary) -> bool: return q.most>2.9 and not q.joined and q.least>0.6

# rise 是只往上接，不往低处的路上压
func _fit(i: int, rank: Dictionary, rise := false) -> bool:
	var r: Dictionary = roads[i]
	var at := _walk(r)
	var picked := {} # 第几点 -> [那条路排第几, 高差]
	for q: Dictionary in _laps(i,at,rank,0.06 if rise else DEEP):
		# 一段连着的重叠要么整段接平，要么是上下两层；高差太大接不平的，只接挨得近的那截
		var o: int = q.o
		var below: bool = under.get(i,{}).has(o) and q.ks.any(func(k: int) -> bool: return at[k][3] and under[i][o].has(_node(at[k][0])))
		var apart := below or _apart(q)
		var side := 1.0 if below else signf(q.widest)
		var room := APART
		var span := 0.0
		for k: int in q.ks:
			if span==0.0: span = _span(i,o,at[k][0])
		if span!=0.0:
			apart = true
			side = span
			room = OVER
		if q.least>JOIN and not apart: continue
		if rise and (apart or q.widest<=0.0): continue
		for k: int in q.ks:
			var up: float = q.lap[k]
			if apart:
				if up*side>=room: continue
				up -= room*side
			elif q.most>WHOLE and absf(up)>JOIN: continue
			var o_rank: int = rank.get(o,0)
			if not picked.has(k) or o_rank<picked[k][0] or (o_rank==picked[k][0] and absf(up)<absf(picked[k][1])): picked[k] = [o_rank,up]
	var pins := []   # [第几点, 要抬高多少]
	var order := picked.keys()
	order.sort()
	for k in order: pins.append([k,picked[k][1]])
	var most := 0.0
	for q in pins: most = maxf(most,absf(q[1]))
	if most<0.08: return false
	var next := 0
	var p := []
	for k in at.size():
		while next<pins.size() and pins[next][0]<k: next += 1
		var up := 0.0
		if next<pins.size() and pins[next][0]==k: up = pins[next][1]
		else:
			var s: float = at[k][2]
			var u := _fade(pins[next-1][1],s-at[pins[next-1][0]][2]) if next>0 else 0.0
			var v := _fade(pins[next][1],at[pins[next][0]][2]-s) if next<pins.size() else 0.0
			up = u+v
			if next>0 and next<pins.size():
				# 两头离得近，来不及缓回去，就从这头直接连到那头
				var from: float = at[pins[next-1][0]][2]
				var gap: float = at[pins[next][0]][2]-from
				if gap<_run(pins[next-1][1])+_run(pins[next][1]): up = lerpf(pins[next-1][1],pins[next][1],(s-from)/gap)
		p.append([at[k][0].x,at[k][0].y,maxf(0.0,at[k][1]+up),at[k][3],at[k][2]])
	_ease(p)
	_forget(i)
	var copy := r.duplicate()
	copy.p = _thin(p)
	roads[i] = copy
	_index(i)
	return true

# 坡再陡也不超过 STEEP：往上、往下各包一层最陡的坡，取正中间，陡坎就摊成了坡
func _ease(p: Array) -> void:
	var lo := []
	var hi := []
	for q in p:
		lo.append(q[2])
		hi.append(q[2])
	for k in range(1,p.size()):
		var most: float = (p[k][4]-p[k-1][4])*STEEP
		lo[k] = minf(lo[k],lo[k-1]+most)
		hi[k] = maxf(hi[k],hi[k-1]-most)
	for k in range(p.size()-2,-1,-1):
		var most: float = (p[k+1][4]-p[k][4])*STEEP
		lo[k] = minf(lo[k],lo[k+1]+most)
		hi[k] = maxf(hi[k],hi[k+1]-most)
	for k in p.size(): p[k][2] = (lo[k]+hi[k])/2.0
	# 坡顶坡底抹圆，不然车会托底。两头和别的路接着，不动
	for again in 2:
		var soft := []
		for k in p.size():
			var room := minf(ROUND,minf(p[k][4]-p[0][4],p[-1][4]-p[k][4]))
			var sum := 0.0
			var n := 0
			for m in 9:
				sum += _height_at(p,k,p[k][4]+room*(m-4)/4.0)
				n += 1
			soft.append(sum/n)
		for k in p.size(): p[k][2] = soft[k]

func _height_at(p: Array, k: int, s: float) -> float:
	while k>0 and p[k][4]>s: k -= 1
	while k<p.size()-2 and p[k+1][4]<s: k += 1
	var next: int = mini(k+1,p.size()-1)
	if next==k: return p[k][2]
	return lerpf(p[k][2],p[next][2],clampf((s-p[k][4])/maxf(0.01,p[next][4]-p[k][4]),0.0,1.0))

func _run(up: float) -> float: return maxf(12.0,absf(up)/GRADE)
func _fade(up: float, s: float) -> float: return up*maxf(0.0,1.0-s/_run(up))

# 只留原来的点和坡度变了的点，路网不会碎成一截截
func _thin(p: Array) -> Array:
	var keep := {0:true,p.size()-1:true}
	for k in p.size():
		if p[k][3]: keep[k] = true
	var ks := keep.keys()
	ks.sort()
	var todo := []
	for k in ks.size()-1: todo.append([ks[k],ks[k+1]])
	while not todo.is_empty():
		var q: Array = todo.pop_back()
		var worst := 0.04
		var cut := -1
		for k in range(q[0]+1,q[1]):
			var f: float = (p[k][4]-p[q[0]][4])/(p[q[1]][4]-p[q[0]][4])
			var off := absf(p[k][2]-lerpf(p[q[0]][2],p[q[1]][2],f))
			off = maxf(off,Vector2(p[k][0]-lerpf(p[q[0]][0],p[q[1]][0],f),p[k][1]-lerpf(p[q[0]][1],p[q[1]][1],f)).length()*0.5)
			if off>worst:
				worst = off
				cut = k
		if cut<0: continue
		keep[cut] = true
		todo.append([q[0],cut])
		todo.append([cut,q[1]])
	ks = keep.keys()
	ks.sort()
	return ks.map(func(k: int) -> Array: return [p[k][0],p[k][1],snappedf(p[k][2],0.01)])

## 第 me 条路的桥边 p，朝外是 out，桥面高 y：护栏会不会拦在别的路上
func opens(p: Vector2, out: Vector2, y: float, me: int) -> bool:
	var found := over(p,me,0.4)
	for o: int in found:
		var gap: float = found[o][1]-y
		if gap>-_reach(out,found[o][2]) and gap<1.0: return true
	return false

# 桥边比邻路高多少以内还能收成坡：邻路横着穿过桥边时，坡顺着它的走向铺，可以高些
func _reach(out: Vector2, way: Vector2) -> float: return 1.7 if absf(out.dot(way))>0.35 else 0.9

## 桥边 a-b 比邻路高出一点时，往外（out）收一条缓坡，人和车才上得去。返回几个落在邻路上的坡脚：
## [a 外侧, b 外侧, a 沿桥边往回, b 沿桥边往前, a 侧面再往外, b 侧面再往外]，后四个可能是空的。每个是 [平面位置, 比桥面低多少]；不用收就是空的
func brim(a: Vector2, b: Vector2, out: Vector2, y: float, me: int) -> Array:
	var p := (a+b)/2.0
	var onto := []  # 坡只接到这几条路上，别越过它们铺到更低的路上去
	var found := over(p,me,0.4)
	for o: int in found:
		var gap: float = y-found[o][1]
		if gap>=0.02 and gap<=_reach(out,found[o][2])+0.05: onto.append(o)
	if onto.is_empty(): return []
	var foot_at := _fall(p,out,y,me,onto)
	if foot_at.is_empty(): return []
	var r := [[a+out*foot_at[0],foot_at[1]],[b+out*foot_at[0],foot_at[1]]]
	# 坡是横着斜下去的，顺着路开过来先碰到的是它的侧面，所以两头也要各斜下去一块
	var way := (b-a).normalized()
	var rims := []
	for q: Array in [[a,-way],[b,way]]:
		# 坡铺得长了会伸到旁边的路上，露出一道陡直的侧面：坡脚那儿齐平的路，侧面也能落上去
		var beside := onto.duplicate()
		var near := over(q[0]+out*foot_at[0],me,0.4)
		for o: int in near:
			if o not in beside and absf(y-foot_at[1]-near[o][1])<0.25: beside.append(o)
		var side := []
		var least := INF
		for off: float in [0.4,foot_at[0]*0.35,foot_at[0]*0.7]:  # 桥角外头不一定正对着邻路，往坡脚那边挪着找，挑最缓的
			var f := _fall(q[0]+out*off,q[1],y,me,beside,maxf(3.0,foot_at[0]))
			if f.is_empty() or f[1]/f[0]>=least: continue
			least = f[1]/f[0]
			side = [q[0]+out*(off if off>0.4 else 0.0)+q[1]*f[0],f[1]]
			if least<=0.25: break
		r.append(side)
		rims.append(_rim(q[0],q[1],out,side,y,me,beside) if side and beside.size()>onto.size() else [])
	return r+rims

# 侧面落到旁边的路上以后，它自己的外沿 p-坡脚 还是一道坎，再往外收一块。尽量往外撇，把坎留在路外头
func _rim(p: Vector2, way: Vector2, out: Vector2, side: Array, y: float, me: int, onto: Array) -> Array:
	var edge: Vector2 = (side[0]-p).normalized()
	var turn := -signf(way.cross(out))
	for f: float in [0.5,0.7,0.85]:
		for deg in range(90,0,-10):
			var to := _fall(p.lerp(side[0],f),edge.rotated(deg_to_rad(deg)*turn),y-side[1]*f,me,onto)
			if to and to[1]>0.05 and to[1]/to[0]<=0.25:
				return [p.lerp(side[0],f)+edge.rotated(deg_to_rad(deg)*turn)*to[0],side[1]*f+to[1]]
	return []

# 从 p 朝 way 走，在哪儿能用最缓的坡落到邻路上：[多远, 降多少]。邻路自己也有坡，按落脚那一点的路面算，坡脚才不会悬空
func _fall(p: Vector2, way: Vector2, y: float, me: int, onto: Array, far := 14.0) -> Array:
	var best := []
	var least := INF
	var r := 0.5
	while r<=far:
		var drop := INF
		var below := over(p+way*r,me)
		for o: int in below:
			if o not in onto: continue
			var d: float = y-below[o][1]
			if d>-0.3 and d<2.6: drop = minf(drop,d)
		if drop==INF: break
		var slope := (drop+0.03)/r
		if slope<least-0.005:
			least = slope
			best = [r,drop+0.03]
		if slope<=0.12: break
		r += 0.5
	return best if least>0.0 else []

## 桥墩顶到 top，中心 p，横着伸出去 side：底下要是有路就不能立
func foot(p: Vector2, side: Vector2, top: float, me: int) -> bool:
	for k: float in [-1.0,-0.5,0.0,0.5,1.0]:
		var found := over(p+side*k,me,1.4)
		for o: int in found:
			if found[o][1]<top: return false
	return true
