extends SceneTree
## 公交线网的头尾两步，中间一步是 工具/公交匹配.py。
##   导出：把 资源/地图.res 的路网和市区楼房的位置写成 .bin，放在 .godot/公交/
##   打包：把匹配好的线路变成车真正走的行车线（车道、转弯、进站靠边、限速），连同站台收进 资源/公交线网.res
const Network := preload("res://脚本/路网.gd")
const Junctions := preload("res://脚本/路口.gd")
const WORK := "res://.godot/公交/"
const OUT := "res://资源/公交线网.res"
const HALF := 5.6     # 半个车长
const WIDE := 1.25
const CELL := 250.0
const DWELL := 14.0
var flow: Node3D
var net: Network
var cross: Junctions
var village: Vector2     # 市区坐标 = 村庄坐标 + village
var city: Node3D
var platforms := []      # {n,e,s,at,y,dir,w,pad,lines}
var spots := {}          # 边 -> [站台, …]
var moved := 0
var tight := 0

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	var args := OS.get_cmdline_user_args()
	if "导出" in args: dump()
	elif "打包" in args: pack()
	else: print("用法：-- 导出 或 -- 打包")
	quit()

func dump() -> void:
	DirAccess.make_dir_recursive_absolute(WORK)
	for k in ["points","edges","widths","levels","kinds"]:
		var v = Network.DATA.get_meta(k)
		FileAccess.open(WORK+k+".bin",FileAccess.WRITE).store_buffer(v if v is PackedByteArray else v.to_byte_array())
	# 楼的位置，补路时要绕开
	var town: Node3D = load("res://场景/市区.scn").instantiate()
	var walls := PackedFloat32Array()
	for k in town.boxes: walls.append_array(town.boxes[k])
	FileAccess.open(WORK+"boxes.bin",FileAccess.WRITE).store_buffer(walls.to_byte_array())
	town.free()
	print("路网已导出，楼 ",walls.size()/7," 栋")

func pack() -> void:
	var began := Time.get_ticks_msec()
	var base: Array = JSON.parse_string(FileAccess.get_file_as_string("res://工具/数据/市区.json")).village
	village = Vector2(base[0],base[1])
	flow = preload("res://脚本/街上.gd").new()
	net = Network.new()
	flow.net = net
	flow.first.resize(net.points.size())
	flow.first.fill(-1)
	flow.following.resize(net.edges.size())
	for e in net.edges.size():
		flow.following[e] = flow.first[net.edges[e]]
		flow.first[net.edges[e]] = e
	flow.cross.setup(flow)
	cross = flow.cross
	city = load("res://场景/市区.scn").instantiate()
	city.estates.setup(city)
	# 路口的一臂能伸出好几段路，先全部建好，不然走到前一段时还不知道前面有灯
	for i in net.widths.size(): cross.learn(i)
	print("路口 ",cross.entries.size()," 个入口 ",Time.get_ticks_msec()-began," 毫秒")
	var jobs := []
	for r: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(WORK+"匹配.json")): jobs.append(_plan(r))
	print("行车线排好 ",Time.get_ticks_msec()-began," 毫秒")
	var task := WorkerThreadPool.add_group_task(func(i: int) -> void: _smooth(jobs[i]),jobs.size())
	WorkerThreadPool.wait_for_group_task_completion(task)
	print("行车线磨顺 ",Time.get_ticks_msec()-began," 毫秒")
	_save(jobs)
	print("共 ",Time.get_ticks_msec()-began," 毫秒；挪动的站 ",moved,"，路口之间放不下的站 ",tight)
	city.free()
	flow.neighborhood.free()
	flow.streets.free()
	flow.free()

# ───────── 一条线走哪些路 ─────────
func _pieces(r: Dictionary) -> Array:
	var out := []
	var s := 0.0
	for q in r.e:
		if q is Array:
			for i in q.size()-1:
				var a := Vector2(q[i][0],q[i][1])-village
				var b := Vector2(q[i+1][0],q[i+1][1])-village
				if a.distance_to(b)<0.05: continue
				out.append({a=a,b=b,e=-1,w=8.0,ya=NAN,yb=NAN,one=false,from=q})
		else:
			var e := int(q)
			out.append({left=flow._lane_side(e,0),right=flow._lane_side(e,99),a=flow._start(e),b=flow._start(e^1),e=e,w=net.widths[e>>1],ya=flow.levels[e>>1][e%2],yb=flow.levels[e>>1][1-e%2],one=(flow.kinds[e>>1]&8)!=0})
	# 补的路高低照两头接着的路
	var last := 0.0
	for i in out.size():
		var p: Dictionary = out[i]
		if p.e>=0:
			last = p.yb
			continue
		var k := i
		while k<out.size() and out[k].e<0: k += 1
		var next: float = out[k].ya if k<out.size() else last
		var total := 0.0
		for m in range(i,k): total += out[m].a.distance_to(out[m].b)
		p.ya = last
		p.yb = lerpf(last,next,p.a.distance_to(p.b)/maxf(total,0.1))
		last = p.yb
	for p: Dictionary in out:
		p.l = maxf(0.01,p.a.distance_to(p.b))
		p.d = p.a.direction_to(p.b)
		p.s = s
		s += p.l
	return out

func _plan(r: Dictionary) -> Dictionary:
	var ps := _pieces(r)
	var total: float = ps[-1].s+ps[-1].l
	# 过路口的弯道：从停止线到出口
	var turns := []
	var loose := []   # 从路口拐进旁边的小支路，支路不算路口的出口：弯照原路走，停止线和灯照样要守
	var i := 0
	while i<ps.size():
		var e: int = ps[i].e
		if e>=0:
			cross.learn(e>>1)
			if cross.entries.has(e):
				var q: Dictionary = cross.entries[e]
				var found := {}
				for k in range(i+1,mini(i+16,ps.size())):
					if ps[k].e<0: break
					for arm: Junctions.Arm in q.j.arms:
						for road: Junctions.Road in arm.roads:
							var out := cross._locate(q.j,arm,road,arm.leave)
							if out[0]==ps[k].e: found = {k=k,arm=arm,road=road,along=out[1]}
						if found: break
					if found: break
				if found:
					turns.append({from=ps[i].s+q.along,to=ps[found.k].s+found.along,q=q,arm=found.arm,road=found.road,
						kind=Junctions.turn_kind(q.arm,found.arm),i=i,k=found.k})
					i = found.k
					continue
				if i+1<ps.size(): loose.append({from=ps[i].s+q.along,to=minf(total-0.5,ps[i].s+ps[i].l+clampf(ps[i].l-q.along,6,20)),i=i,q=q})
		i += 1
	var lights := turns.duplicate()
	for v: Dictionary in loose:
		for o: Dictionary in turns:
			if o.from>v.from: v.to = minf(v.to,o.from-0.5)
		if v.to-v.from<1: continue
		var k := _find(ps,v.to)
		var angle := rad_to_deg(ps[v.i].d.angle_to(ps[k].d))
		v.kind = Junctions.AHEAD if absf(angle)<42 else Junctions.RIGHT if angle>0 else Junctions.LEFT
		v.k = k if ps[k].e>=0 else v.i
		lights.append(v)
	lights.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.from<b.from)
	# 拐弯处：两段路之间转了多少度、断开多远
	var bends := []
	for k in range(1,ps.size()):
		var angle := absf(ps[k-1].d.angle_to(ps[k].d))
		var gap: float = ps[k-1].b.distance_to(ps[k].a)
		if angle>0.1 or gap>0.5: bends.append([ps[k].s,angle,gap])
	var calls := _seat(r,ps,lights,bends,total)
	return {r=r,ps=ps,turns=turns,lamps=lights,bends=bends,calls=calls,total=total}

func _find(ps: Array, s: float) -> int:
	var lo := 0
	var hi := ps.size()-1
	while lo<hi:
		var m := (lo+hi+1)/2
		if ps[m].s<=s: lo = m
		else: hi = m-1
	return lo

# ───────── 站台 ─────────
# 站要整车停得下：让开路口、急弯、小区大门。同名同向的几条线共用一个站台
func _seat(r: Dictionary, ps: Array, turns: Array, bends: Array, total: float) -> Array:
	var no := []
	for t in turns: no.append(Vector2(t.from-HALF-4.0,t.to+HALF+2.0))
	for b in bends:
		if b[1]>0.35 or b[2]>1.0: no.append(Vector2(b[0]-HALF-5,b[0]+HALF+5))
	var first := {}   # 原始第几段 -> 现在第几段（补的路一段拆成了几段）
	var n := 0
	for k in r.e.size():
		first[k] = n
		if r.e[k] is Array:
			for j in r.e[k].size()-1:
				if Vector2(r.e[k][j][0],r.e[k][j][1]).distance_to(Vector2(r.e[k][j+1][0],r.e[k][j+1][1]))>=0.05: n += 1
		else: n += 1
	var calls := []
	var last := 0.0
	for c in r.s:
		var want: float = ps[mini(first[int(c[1])],ps.size()-1)].s+float(c[2])
		var hit := {}
		var at := 0.0
		var near := INF
		# 有没有现成的站台
		var k0 := _find(ps,maxf(0,want-140))
		var k1 := _find(ps,minf(total,want+140))
		for k in range(k0,k1+1):
			for p in spots.get(ps[k].e,[]):
				if ps[k].e<0 or p.n!=c[0]: continue
				var s: float = ps[k].s+p.along
				if absf(s-want)<near and s>last+30: 
					near = absf(s-want)
					hit = p
					at = s
		if hit.is_empty():
			at = NAN
			for step in 90:
				var s: float = want+(step+1)/2*4.0*(1 if step%2 else -1)
				if s<last+40 or s<20 or s>total-20: continue
				if no.any(func(v: Vector2) -> bool: return s>v.x and s<v.y): continue
				var k := _find(ps,s)
				if not _free(ps[k],s-ps[k].s,c[0]): continue
				at = s
				if step>3: moved += 1
				break
			if is_nan(at):
				tight += 1
				at = clampf(want,last+30,total-15)
			var k := _find(ps,at)
			hit = _platform(c[0],ps[k],at-ps[k].s)
		if at<=last: continue
		last = at
		calls.append([hit.id,at])
	return calls

func _free(p: Dictionary, along: float, title: String) -> bool:
	var at: Vector2 = p.a+p.d*along
	if absf(lerpf(p.ya,p.yb,along/p.l))>0.5 and p.e>=0 and (flow.kinds[p.e>>1]&7)<=1: return false
	for q in platforms:
		if q.n!=title and q.at.distance_squared_to(at)<17*17 and q.dir.dot(p.d)>0.5: return false
	var side: Vector2 = at-p.d.orthogonal()*(p.w/2+3)
	# 站台不能压在别的路上，也不能压着楼
	var tile := Vector2i((at/Network.TILE).floor())
	for x in range(-1,2):
		for z in range(-1,2):
			for i: int in net.tiles.get(tile+Vector2i(x,z),[]):
				if i==p.e>>1: continue
				for o: float in [-4.0,0.0,4.0]:
					if Geometry2D.get_closest_point_to_segment(side+p.d*o,flow._start(2*i),flow._start(2*i+1)).distance_to(side+p.d*o)<net.widths[i]/2+0.8: return false
	for o: float in [-3.5,0.0,3.5]:
		if _inside(at+p.d*o-p.d.orthogonal()*(p.w/2+3.6)+village): return false
	if p.e>=0:
		for v: Vector2 in city.estates.openings(p.a+village,p.d,p.l,p.w/2):
			if along>v.x-5 and along<v.y+5: return false
	return true

func _inside(p: Vector2) -> bool:
	var c := Vector2i((p/city.chunk).floor())
	for x in range(-1,2):
		for z in range(-1,2):
			var b: PackedFloat32Array = city.boxes.get(c+Vector2i(x,z),PackedFloat32Array())
			for i in range(0,b.size(),7):
				if b[i+2]<=0 or b[i+5]>3 or absf(p.x-b[i])>90 or absf(p.y-b[i+1])>90: continue
				var q := (p-Vector2(b[i],b[i+1])).rotated(b[i+4])
				if absf(q.x)<b[i+2] and absf(q.y)<b[i+3]: return true
	return false

func _platform(title: String, p: Dictionary, along: float) -> Dictionary:
	var e: int = p.e
	var paved: bool = e>=0 and (flow.kinds[e>>1]&7) in [2,3,4] and p.w>=5.5 and maxf(p.ya,p.yb)<=0.15 and p.l>=5
	var q := {id=platforms.size(),n=title,e=e,along=along,at=p.a+p.d*along,y=lerpf(p.ya,p.yb,along/p.l),dir=p.d,w=p.w,pad=not paved,
		slope=(p.yb-p.ya)/p.l}
	platforms.append(q)
	if e>=0: spots.get_or_add(e,[]).append(q)
	return q

# ───────── 行车线 ─────────
func _lane(p: Dictionary, left: bool) -> float:
	var most: float = p.w/2-WIDE-0.1
	if p.e<0: return minf(2.0,most)
	return minf(p.left if left else p.right,most)

## 路况限速，米/秒
func _limit(p: Dictionary) -> float:
	if p.e<0: return 7.0
	return [16.5,14.0,11.5,10.0,8.5,8.0,5.0,5.0][flow.kinds[p.e>>1]&7]

# 先按路中线排出每一点的横向位置，再换成真正的点，最后把棱角磨圆。只碰自己这条线的数据
func _smooth(job: Dictionary) -> void:
	var ps: Array = job.ps
	var turns: Array = job.turns
	# 采样：[路上的里程, 点, 高, 限速]
	var ss := PackedFloat32Array()
	var side := PackedFloat32Array()
	var which := PackedInt32Array()
	var t := 0
	var c := 0
	for k in ps.size():
		var p: Dictionary = ps[k]
		var n := maxi(1,ceili(p.l/3.0))
		for i in n:
			var s: float = p.s+p.l*(i+0.5)/n
			while t<turns.size() and turns[t].to<s: t += 1
			while c<job.calls.size() and job.calls[c][1]+7<s: c += 1
			var left: bool = t<turns.size() and turns[t].kind==Junctions.LEFT and turns[t].from-s<75
			var want := _lane(p,left)
			if c<job.calls.size() and job.calls[c][1]-s<30: want = p.w/2-WIDE-0.35
			elif c>0 and s-job.calls[c-1][1]<9: want = p.w/2-WIDE-0.35
			ss.append(s)
			side.append(want)
			which.append(k)
	# 换道不能太陡：往前、往后各限一遍，取两遍的中间
	var ahead := side.duplicate()
	for i in range(1,ss.size()): ahead[i] = move_toward(ahead[i-1],side[i],(ss[i]-ss[i-1])*0.15)
	# 要停的站必须真靠到边上：从站往回推
	for call in job.calls:
		var i := ss.bsearch(call[1])
		if i>=ss.size(): i = ss.size()-1
		var edge: float = ps[which[i]].w/2-WIDE-0.35
		for dir: int in [-1,1]:
			var j := i
			while j>=0 and j<ss.size():
				var room := maxf(0,absf(ss[j]-call[1])-7)*0.15
				if ahead[j]>=edge-room or ps[which[j]].w!=ps[which[i]].w: break
				ahead[j] = edge-room
				j += dir
	side = ahead
	var raw := PackedVector3Array()
	var tag := PackedFloat32Array()
	var cap := PackedFloat32Array()
	var bends: Array = job.bends
	var b := 0
	t = 0
	for i in ss.size():
		var s := ss[i]
		var p: Dictionary = ps[which[i]]
		while b<bends.size() and bends[b][0]+15<s: b += 1
		while t<turns.size() and turns[t].to<s:
			t += 1
		if t<turns.size() and s>=turns[t].from:
			var turn: Dictionary = turns[t]
			if not turn.has("done"):
				turn.done = true
				var go: float = side[maxi(0,i-1)]
				var j := i
				while j<ss.size()-1 and ss[j]<turn.to: j += 1
				var curve := _curve(turn,go,side[j])
				var y0: float = lerpf(ps[turn.i].ya,ps[turn.i].yb,clampf((turn.from-ps[turn.i].s)/ps[turn.i].l,0,1))
				var y1: float = lerpf(ps[turn.k].ya,ps[turn.k].yb,clampf((turn.to-ps[turn.k].s)/ps[turn.k].l,0,1))
				for v in 17:
					var u := v/16.0
					var at: Vector2 = Junctions.sample(curve,curve.length*u)
					raw.append(Vector3(at.x,lerpf(y0,y1,u),at.y))
					tag.append(lerpf(turn.from,turn.to,u))
					cap.append([6.5,10.5,5.0][turn.kind])
			continue
		var skip := false
		for k in range(b,bends.size()):
			if bends[k][0]-15>s: break
			var trim := minf(12,absf(side[i])*tan(minf(bends[k][1],2.4)/2)+(1.0 if bends[k][1]>0.4 else 0.0))
			if absf(bends[k][0]-s)<trim: skip = true
		if skip: continue
		var at: Vector2 = p.a+p.d*(s-p.s)-p.d.orthogonal()*side[i]
		raw.append(Vector3(at.x,lerpf(p.ya,p.yb,(s-p.s)/p.l),at.y))
		tag.append(s)
		cap.append(_limit(p))
	# 等距重排
	var pts := PackedVector3Array()
	var tags := PackedFloat32Array()
	var caps := PackedFloat32Array()
	const STEP := 2.0
	var carry := 0.0
	for i in raw.size()-1:
		var l := raw[i].distance_to(raw[i+1])
		while carry<l:
			var u := carry/l
			pts.append(raw[i].lerp(raw[i+1],u))
			tags.append(lerpf(tag[i],tag[i+1],u))
			caps.append(minf(cap[i],cap[i+1]))
			carry += STEP
		carry -= l
	pts.append(raw[-1])
	tags.append(tag[-1])
	caps.append(cap[-1])
	for again in 5:
		var prev := pts[0]
		for i in range(1,pts.size()-1):
			var here := pts[i]
			pts[i] = (prev+here*2+pts[i+1])/4
			prev = here
	# 拐弯越急越慢；停得下来、提得起来才算数
	for i in range(3,pts.size()-3):
		var a := Vector2(pts[i].x-pts[i-3].x,pts[i].z-pts[i-3].z)
		var z := Vector2(pts[i+3].x-pts[i].x,pts[i+3].z-pts[i].z)
		var turn := absf(a.angle_to(z))
		if turn>0.02: caps[i] = clampf(minf(caps[i],sqrt(1.5*(a.length()+z.length())/2/turn)),2.2,20)
	for i in range(1,pts.size()): caps[i] = minf(caps[i],sqrt(caps[i-1]*caps[i-1]+2*1.0*pts[i].distance_to(pts[i-1])))
	for i in range(pts.size()-2,-1,-1): caps[i] = minf(caps[i],sqrt(caps[i+1]*caps[i+1]+2*1.1*pts[i].distance_to(pts[i+1])))
	# 去掉直路上多余的点
	var keep := PackedInt32Array([0])
	var i := 0
	while i<pts.size()-1:
		var j := i+1
		while j+1<pts.size() and j-i<24:
			var ok := true
			for m in range(i+1,j+1,maxi(1,(j-i)/6)):
				var u := float(m-i)/(j+1-i)
				if pts[m].distance_squared_to(pts[i].lerp(pts[j+1],u))>0.0036 or absf(caps[m]-lerpf(caps[i],caps[j+1],u))>0.6:
					ok = false
					break
			if not ok: break
			j += 1
		keep.append(j)
		i = j
	var track := PackedVector3Array()
	var far := PackedFloat32Array()
	var speed := PackedByteArray()
	var mark := PackedFloat32Array()
	var total := 0.0
	for k in keep:
		if not track.is_empty(): total += track[-1].distance_to(pts[k])
		track.append(pts[k])
		far.append(total)
		speed.append(clampi(roundi(caps[k]*10),15,250))
		mark.append(tags[k])
	job.track = track
	job.far = far
	job.speed = speed
	var place := func(s: float) -> float:
		var k := clampi(mark.bsearch(s),1,mark.size()-1)
		return lerpf(far[k-1],far[k],clampf((s-mark[k-1])/maxf(mark[k]-mark[k-1],0.001),0,1))
	job.stops = PackedInt32Array()
	job.at = PackedFloat32Array()
	for call in job.calls:
		job.stops.append(call[0])
		job.at.append(place.call(call[1]))
	job.edges = PackedInt32Array()
	job.starts = PackedFloat32Array()
	for p in ps:
		job.edges.append(p.e)
		job.starts.append(place.call(p.s))
	job.lights = PackedInt32Array()
	job.spans = PackedVector2Array()
	for turn in job.lamps:
		job.lights.append_array([ps[turn.i].e,ps[turn.k].e,turn.kind])
		job.spans.append(Vector2(place.call(turn.from),place.call(turn.to)))
	# 时刻：平均只跑得出限速的七成多，每站停一会儿
	var time := PackedFloat32Array([0.0])
	var stop := 0
	for k in range(1,track.size()):
		var add := (far[k]-far[k-1])/maxf(1.5,(speed[k]+speed[k-1])*0.05*0.74)
		while stop<job.at.size() and job.at[stop]<=far[k]:
			add += DWELL+5
			stop += 1
		time.append(time[-1]+add)
	job.time = time

# cross.curve 带缓存，多线程里不能用，这里照它的算法现算
func _curve(turn: Dictionary, a_side: float, b_side: float) -> Dictionary:
	var j: Junctions.Junction = turn.q.j
	var from: Junctions.Arm = turn.q.arm
	var to: Junctions.Arm = turn.arm
	var a := from.at(j.center,from.stop,cross._side(j,from,turn.q.road,from.stop)-a_side)
	var b := to.at(j.center,to.leave,cross._side(j,to,turn.road,to.leave)+b_side)
	var h := -from.axis
	var l := a.distance_to(b)
	var ka := l/3
	var kb := l/3
	var det := h.cross(to.axis)
	if absf(det)>0.5:
		var t := (b-a).cross(to.axis)/det
		var u := (a-b).cross(h)/det
		if t>1 and u>1:
			ka = t*0.66
			kb = u*0.66
	var pts := PackedVector2Array()
	var far := PackedFloat32Array()
	var total := 0.0
	for i in 25:
		var p := a.bezier_interpolate(a+h*ka,b-to.axis*kb,b,i/24.0)
		if i>0: total += p.distance_to(pts[-1])
		pts.append(p)
		far.append(total)
	return {points=pts,far=far,length=total}

# ───────── 存 ─────────
func _save(jobs: Array) -> void:
	var lines := []
	var cells := {}
	var count := 0
	var sharp := 0
	var crowded := {}
	for job in jobs:
		if job.stops.size()<2: continue
		var id := lines.size()
		var r: Dictionary = job.r
		lines.append({n=r.n,v=r.v,from=float(r.from),to=float(r.to),fare=int(r.fare),ring=bool(r.ring),own=r.has("own"),
			track=job.track,far=job.far,time=job.time,speed=job.speed,stops=job.stops,at=job.at,
			edges=job.edges,starts=job.starts,lights=job.lights,spans=job.spans})
		count += job.track.size()
		for k in job.stops: platforms[k].get_or_add("lines",[]).append(id)
		var span := {}
		for i in job.track.size()-1:
			var a: Vector3 = job.track[i]
			var b: Vector3 = job.track[i+1]
			if a.distance_to(b)>70: sharp += 1
			for u: float in [0.0,0.5,1.0]:
				var p := a.lerp(b,u)
				var k := Vector2i(floori(p.x/CELL),floori(p.z/CELL))
				# 同一条线可能两次经过一格，隔远了就分开记
				var list: Array = span.get_or_add(k,[])
				if list.is_empty() or job.far[i]-list[-1].y>400: list.append(Vector2(job.far[i],job.far[i+1]))
				else: list[-1].y = job.far[i+1]
		for k in span:
			for v: Vector2 in span[k]: cells.get_or_add(k,PackedFloat32Array()).append_array([id,v.x,v.y])
	var roads := {}
	for job in jobs:
		var i := 0
		while i<job.ps.size():
			if job.ps[i].e>=0:
				i += 1
				continue
			var from = job.ps[i].from
			var pts := PackedVector3Array([Vector3(job.ps[i].a.x,job.ps[i].ya,job.ps[i].a.y)])
			while i<job.ps.size() and job.ps[i].e<0 and is_same(job.ps[i].from,from):
				var p: Dictionary = job.ps[i]
				pts.append(Vector3(p.b.x,p.yb,p.b.y))
				i += 1
			var key := [pts[0].snapped(Vector3.ONE*3),pts[-1].snapped(Vector3.ONE*3)]
			var back := [key[1],key[0]]
			if roads.has(key) or roads.has(back): continue
			roads[key] = pts
			for q in pts.size()-1:
				for m in ceili(pts[q].distance_to(pts[q+1])/3):
					var p := pts[q].move_toward(pts[q+1],m*3)
					if _inside(Vector2(p.x,p.z)+village): crowded[key] = crowded.get(key,0)+1
	var data := Resource.new()
	var names := PackedStringArray()
	var at := PackedVector3Array()
	var dir := PackedVector2Array()
	var info := PackedFloat32Array()   # 每站四个数：有向边（没有是 -1）、沿边多少米、路宽、坡度
	var pads := PackedByteArray()
	var served := []
	for p in platforms:
		names.append(p.n)
		at.append(Vector3(p.at.x,p.y,p.at.y))
		dir.append(p.dir)
		info.append_array([p.e,p.along,p.w,p.slope])
		pads.append(int(p.pad))
		served.append(PackedInt32Array(p.get("lines",[])))
	for k in [["lines",lines],["cells",cells],["names",names],["at",at],["dir",dir],["info",info],["pads",pads],["served",served],["roads",roads.values()]]:
		data.set_meta(k[0],k[1])
	print(ResourceSaver.save(data,OUT,ResourceSaver.FLAG_COMPRESS)," 线 ",lines.size()," 站台 ",names.size()," 点 ",count," 补路 ",roads.size()," 长跳 ",sharp)
	print("补路压到楼的 ",crowded.size()," 段：",crowded)
