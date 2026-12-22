extends RefCounted
## 从这儿到那儿坐哪几路车：按真实线路和站序一轮一轮往外推，最多换两次车。坐标都是村庄坐标。
const WALK := 1.35        # 走路，米/秒，含等红灯
const ROUNDS := 4
const CHANGE := 280.0     # 换乘最多走多远
var fleet: Node3D
var _near := {}           # 站台 -> [[米数, 站台], …]
var _times := {}          # 线 -> 到每站的秒数

func _init(owner_fleet: Node3D) -> void:
	fleet = owner_fleet

func _reach(p: Vector2) -> Array:
	for r: float in [700.0,1500.0,3500.0,9000.0]:
		var q: Array = fleet.stops.around(p,r)
		if q.size()>=2: return q.slice(0,16)
	return []

func _clock(id: int) -> PackedFloat32Array:
	if not _times.has(id):
		var t := PackedFloat32Array()
		var line: Dictionary = fleet.lines[id]
		for s in line.at: t.append(fleet.time_at(line,s))
		_times[id] = t
	return _times[id]

## 返回 {legs=[{line, on, off}…], seconds, walk}；on、off 是 line.stops 里的第几个。走路更快时 legs 是空的；到不了返回空字典。
func plan(from: Vector2, to: Vector2) -> Dictionary:
	var direct := from.distance_to(to)*1.25/WALK
	var ends := _reach(to)
	var best := PackedFloat32Array()
	best.resize(fleet.names.size())
	best.fill(INF)
	var came := {}       # [轮, 站台] -> [线, 上, 下, 上车站台]
	var marked := {}
	for q in _reach(from):
		best[q[1]] = q[0]*1.25/WALK
		marked[q[1]] = q[1]
	var finish := direct
	var goal := []
	var before := best.duplicate()
	for step in range(1,ROUNDS):
		var queue := {}      # 线 -> 最早从第几站能上
		for stop in marked:
			for id in fleet.served[stop]:
				if not fleet.running(fleet.lines[id]): continue
				var at: int = fleet.lines[id].stops.find(stop)
				if not queue.has(id) or at<queue[id]: queue[id] = at
		var fresh := {}
		var after := best.duplicate()
		for id in queue:
			var line: Dictionary = fleet.lines[id]
			var clock := _clock(id)
			var wait: float = fleet.pitch(id)+25     # 平均等半个间隔，上下车再算上一点
			var on := -1
			var leave := INF
			for i in range(queue[id],line.stops.size()):
				var stop: int = line.stops[i]
				if on>=0 and leave+clock[i]<after[stop]-1:
					after[stop] = leave+clock[i]
					came[Vector2i(step,stop)] = [id,on,i,line.stops[on]]
					fresh[stop] = stop
				if before[stop]+wait-clock[i]<leave:
					leave = before[stop]+wait-clock[i]
					on = i
		# 下了车走到旁边的站台换乘
		for stop: int in fresh.keys():
			for q in _beside(stop):
				var t: float = after[stop]+q[0]*1.25/WALK+10
				if t<after[q[1]]-1:
					after[q[1]] = t
					came[Vector2i(step,q[1])] = came[Vector2i(step,stop)]
					fresh[q[1]] = q[1]
		for q in ends:
			if not came.has(Vector2i(step,q[1])) or not fresh.has(q[1]): continue
			var t: float = after[q[1]]+q[0]*1.25/WALK
			if t<finish-(90 if step>1 else 0):    # 少换一次车值一分半钟
				finish = t
				goal = [step,q[1]]
		best = after
		before = after
		marked = fresh
		if fresh.is_empty(): break
	var r := {legs=[],seconds=finish,walk=direct}
	if goal.is_empty(): return r if direct<3600 else {}
	var step: int = goal[0]
	var stop: int = goal[1]
	while step>0:
		var q: Array = came.get(Vector2i(step,stop),[])
		if q.is_empty():
			step -= 1
			continue
		r.legs.push_front({line=q[0],on=q[1],off=q[2]})
		stop = q[3]
		step -= 1
		# 上车的站台可能是走过去的：回到那一轮里记着的来路
	return r

func _beside(stop: int) -> Array:
	if not _near.has(stop):
		var p: Vector3 = fleet.spots[stop]
		_near[stop] = fleet.stops.around(Vector2(p.x,p.z),CHANGE).filter(func(q: Array) -> bool: return q[1]!=stop)
	return _near[stop]

## 按字找线路和站：{lines=[…], stops=[站台…]}
func search(words: String, limit := 14) -> Dictionary:
	var r := {lines=[],stops=[]}
	words = words.strip_edges()
	if words.is_empty(): return r
	var exact := []
	for id in fleet.lines.size():
		var n: String = fleet.lines[id].n
		if n==words or n==words+"路": exact.append(id)
		elif n.contains(words): r.lines.append(id)
	r.lines = (exact+r.lines).slice(0,limit)
	var seen := {}
	for i in fleet.names.size():
		var n: String = fleet.names[i]
		if seen.has(n) or not n.contains(words) or fleet.served[i].is_empty(): continue
		seen[n] = true
		r.stops.append(i)
	r.stops.sort_custom(func(a,b): return fleet.names[a].length()<fleet.names[b].length())
	r.stops = r.stops.slice(0,limit)
	return r
