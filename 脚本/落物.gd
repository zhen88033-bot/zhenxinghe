extends Node3D
## 街上的落叶、纸屑、积雪：人身边每条人行道都有，多少看季节、天气和钟点，拿扫帚真能推着走、扫成堆、铲起来。
## 一条有向边一片（见 街道设施.gd 的 active），坐标跟着那条边：x 顺着路，y 是离路沿多远，往店铺那边为正。
## 只记在内存里：扫过的地方走远了、换了一天才会重新脏。
const NEAR := 85.0         # 多近才摆出来
const KEEP := 40           # 最多记住几片
const LOW := -0.42         # 往马路一侧最远到排水沟
const HIGH := 4.25
enum {LEAF, SCRAP, CUP, SNOW, SALT}
const NAMES := ["叶","纸屑","纸杯","雪","盐"]
const AUTUMN := ["c98a2b","b5651d","d9a93a","8f4a22","a8752c"]
const GREEN := ["7d8b3c","96803a","6d7a38"]
const PAPER := ["e9e6dc","d8dde0","c9d6b8","e3c9b0"]
const PETAL := ["efece2","e8e4d6"]

class Patch:
	var e := 0
	var length := 0.0
	var edge := 0.0                  # 路沿离路中线多远
	var span := Vector2.ZERO         # 人行道从哪到哪
	var day := 0
	var kind := PackedByteArray()
	var pos := PackedVector2Array()
	var vel := PackedVector2Array()
	var on := PackedByteArray()      # 还在地上没有
	var rise := PackedFloat32Array() # 摞在堆上多高
	var size := PackedFloat32Array()
	var yaw := PackedFloat32Array()
	var tint := PackedColorArray()
	var slot := PackedInt32Array()   # 在自己那种的批量里排第几
	var used := [0,0,0,0,0]
	var many := []                   # 五种各一个批量，没摆出来时是空的
	var root: Node3D                 # 那条边的节点
	var stir := 0.0                  # 还有东西在滚，秒

var world: Travel
var flow: Node3D
var beat := Callable()     # beat.call(e) 是真的，那段归玩家扫，没人替他先扫
var patches := {}          # 有向边 -> Patch
var _t := 0.0
var _step := 0.0
var _meshes := []
var _rng := RandomNumberGenerator.new()

func setup(travel: Travel) -> void:
	world = travel
	flow = travel.get_node("街上")
	name = "落物"
	for k in 5: _meshes.append(_mesh(k))

func streets() -> Node3D: return flow.streets

static func _paint() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.92
	return m

static func _mesh(kind: int) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color.WHITE)
	var tri := func(a: Vector3, b: Vector3, c: Vector3) -> void:
		st.set_normal((c-a).cross(b-a).normalized() if (c-a).cross(b-a).y>0 else (b-a).cross(c-a).normalized())
		for v: Vector3 in [a,b,c]: st.add_vertex(v)
	match kind:
		LEAF:   # 中脉低、两边翘起来的一片叶，带个柄
			var rim := [Vector3(0.5,0.04,0),Vector3(0.22,0.17,0.26),Vector3(-0.2,0.13,0.3),Vector3(-0.44,0.03,0.05),Vector3(-0.44,0.03,-0.05),Vector3(-0.2,0.18,-0.28),Vector3(0.22,0.11,-0.25)]
			for i in 7: tri.call(Vector3(0,0.02,0),rim[i],rim[(i+1)%7])
			tri.call(Vector3(-0.42,0.03,0.02),Vector3(-0.72,0.1,0),Vector3(-0.42,0.03,-0.02))
		SCRAP:   # 揉过的纸片
			var p := [Vector3(-0.5,0.02,-0.36),Vector3(0.04,0.2,-0.4),Vector3(0.5,0.03,-0.28),Vector3(-0.46,0.16,0.02),Vector3(0.02,0.03,0.04),Vector3(0.46,0.21,0.06),Vector3(-0.4,0.02,0.4),Vector3(0.08,0.17,0.36),Vector3(0.44,0.02,0.42)]
			for q in [[0,1,4],[0,4,3],[1,2,5],[1,5,4],[3,4,7],[3,7,6],[4,5,8],[4,8,7]]: tri.call(p[q[0]],p[q[1]],p[q[2]])
		CUP:   # 躺着的纸杯
			for i in 10:
				var a := i*TAU/10
				var b := (i+1)*TAU/10
				var at := func(x: float, r: float, w: float) -> Vector3: return Vector3(x,0.4+cos(w)*r,sin(w)*r)
				tri.call(at.call(-0.55,0.28,a),at.call(0.55,0.4,a),at.call(0.55,0.4,b))
				tri.call(at.call(-0.55,0.28,a),at.call(0.55,0.4,b),at.call(-0.55,0.28,b))
				tri.call(Vector3(-0.55,0.4,0),at.call(-0.55,0.28,a),at.call(-0.55,0.28,b))
		SNOW,SALT:   # 一坨
			var ball := SphereMesh.new()
			ball.radius = 0.5
			ball.height = 0.4 if kind==SNOW else 1.0
			ball.radial_segments = 9 if kind==SNOW else 4
			ball.rings = 4 if kind==SNOW else 2
			var a := ball.get_mesh_arrays()
			var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			for i in points.size():
				var v := points[i]
				points[i] = v*(1.0+(0.3 if kind==SNOW else 0.16)*sin(v.x*11+1)*cos(v.z*9))+Vector3.UP*(0.07 if kind==SNOW else 0.16)
			a[Mesh.ARRAY_VERTEX] = points
			var tones := PackedColorArray()
			tones.resize(points.size())
			tones.fill(Color.WHITE)
			a[Mesh.ARRAY_COLOR] = tones
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
			m.surface_set_material(0,_paint())
			return m
	st.set_material(_paint())
	return st.commit()

# ───────── 脏成什么样 ─────────
## 一米人行道上有几样：[叶、纸屑、纸杯、雪]
func _rates(mine: bool) -> Array:
	var day := world.day_night
	var h: float = day.hour
	var r := [[0.25,0.10,0.02,0.0],[0.12,0.16,0.04,0.0],[1.2,0.10,0.02,0.0],[0.10,0.12,0.02,0.0]][day.quarter()] as Array
	if day.weather_mode==6: r[3] = 1.3
	elif day.weather_mode==7: r[3] = 0.45
	elif day.weather_mode in [1,3,4]: r[0] += 0.35   # 刮风下雨打下来的
	# 天亮前最脏，扫过一遍就少，到晚上又攒起来
	var k := 1.3 if h<7.5 else 0.45 if h<17 else 0.8
	if mine: k = 1.0
	r = r.map(func(v): return v*k)
	if mine:   # 归玩家的那段没人动过，够扫一阵
		var sum: float = r[0]+r[1]+r[2]+r[3]
		var want := 3.6 if day.quarter()==2 else 3.0
		var top := 3 if r[3]>=r[0] else 0
		r[1] += 0.35
		r[top] += maxf(0,want-sum-0.35)
	return r

func _make(e: int) -> Patch:
	var q := Patch.new()
	q.e = e
	q.length = flow._start(e).distance_to(flow._start(e^1))
	q.edge = flow.net.widths[e>>1]*0.5
	var span: Vector2 = flow.cross.curb_limits.get(e,Vector2(0,INF))
	q.span = Vector2(maxf(0,span.x)+0.4,minf(span.y,q.length)-0.4)
	q.day = world.day_night.date
	_rng.seed = hash([e,q.day,floori(world.day_night.hour/6)])
	if q.span.y-q.span.x<2: return q
	var rates := _rates(beat.is_valid() and beat.call(e))
	for k in 4:
		for i in roundi(rates[k]*(q.span.y-q.span.x)): _seed_one(q,k)
	return q

func _seed_one(q: Patch, k: int, x := -1.0) -> void:
	# 叶子爱往路沿和墙根跑
	var z := _rng.randf_range(0.3,HIGH)
	if k!=SNOW and _rng.randf()<0.35: z = _rng.randf_range(LOW,0.5)
	add(q,k,Vector2(_rng.randf_range(q.span.x,q.span.y) if x<0 else x,z))

func add(q: Patch, k: int, p: Vector2) -> int:
	var i := q.pos.size()
	for j in i:   # 有收走的空位就接着用
		if not q.on[j] and q.kind[j]==k:
			i = j
			break
	if i==q.pos.size():
		q.kind.append(k)
		q.pos.append(p)
		q.vel.append(Vector2.ZERO)
		q.on.append(1)
		q.rise.append(0)
		q.size.append(1)
		q.yaw.append(0)
		q.tint.append(Color.WHITE)
		q.slot.append(q.used[k])
		q.used[k] += 1
	q.pos[i] = p
	q.vel[i] = Vector2.ZERO
	q.on[i] = 1
	q.rise[i] = 0
	q.yaw[i] = _rng.randf()*TAU
	var season := world.day_night.quarter()
	match k:
		LEAF:
			q.size[i] = _rng.randf_range(0.1,0.17)
			var tones: Array = [PETAL,GREEN,AUTUMN,AUTUMN][season]
			if season==0: q.size[i] *= 0.55
			q.tint[i] = Color(tones[_rng.randi()%tones.size()]).darkened(_rng.randf()*0.15)
		SCRAP:
			q.size[i] = _rng.randf_range(0.1,0.2)
			q.tint[i] = Color(PAPER[_rng.randi()%PAPER.size()])
		CUP:
			q.size[i] = 0.1
			q.tint[i] = Color(["e8e6de","c9503c","8fb8a0"][_rng.randi()%3])
		SNOW:
			q.size[i] = _rng.randf_range(0.2,0.42)
			q.tint[i] = Color("dfe5ec").darkened(_rng.randf()*0.14)
		SALT:
			q.size[i] = _rng.randf_range(0.022,0.034)
			q.tint[i] = Color("ffffff")
	if q.many:
		if q.slot[i]>=q.many[k].multimesh.instance_count: _bulk(q,k)
		else: _put(q,i)
	return i

func _height(z: float) -> float:
	if z<0: return 0.014
	return 0.084 if z<0.4 or z>1.6 and z<2.1 else 0.066   # 路沿石和盲道高一点

func _put(q: Patch, i: int) -> void:
	var mm: MultiMesh = q.many[q.kind[i]].multimesh
	if not q.on[i]:
		mm.set_instance_transform(q.slot[i],Transform3D(Basis.from_scale(Vector3.ONE*0.0001),Vector3(0,-5,0)))
		return
	var p := q.pos[i]
	var up := q.rise[i]   # 扫成堆的往上摞，歪着躺
	mm.set_instance_transform(q.slot[i],Transform3D(Basis.from_euler(Vector3(sin(q.yaw[i]*7)*minf(1,up*9),q.yaw[i],sin(q.yaw[i]*5)*minf(1,up*9))).scaled_local(Vector3.ONE*q.size[i]),Vector3(p.x,_height(p.y)+up,q.edge+p.y)))

func _bulk(q: Patch, k: int) -> void:
	var mi: MultiMeshInstance3D = q.many[k]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _meshes[k]
	mm.instance_count = q.used[k]+(12 if k!=SALT else 160)
	mi.multimesh = mm
	mi.custom_aabb = AABB(Vector3(-1,-0.5,q.edge-1),Vector3(q.length+2,2,7))
	for i in mm.instance_count: mm.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ONE*0.0001),Vector3(0,-5,0)))
	for i in q.pos.size():
		if q.kind[i]!=k: continue
		mm.set_instance_color(q.slot[i],q.tint[i])
		_put(q,i)

func _show(q: Patch, root: Node3D) -> void:
	q.root = root
	q.many = []
	for k in 5:
		var mi := MultiMeshInstance3D.new()
		mi.name = NAMES[k]
		mi.visibility_range_end = NEAR if k!=SALT else 30.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if k==SNOW else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		q.many.append(mi)
	for k in 5: _bulk(q,k)

# ───────── 每一步 ─────────
func tick(dt: float) -> void:
	if not world.in_city:
		if not patches.is_empty(): patches.clear()
		return
	_t -= dt
	if _t<=0:
		_t = 0.2
		_refresh()
	_step += dt
	if _step<0.016: return
	for q: Patch in patches.values():
		if q.stir>0 and is_instance_valid(q.root) and not q.many.is_empty(): _roll(q,_step)
	_step = 0

func _refresh() -> void:
	var active: Dictionary = streets().active
	var here := world.player.global_position
	var made := 0
	for e: int in patches.keys():
		var q: Patch = patches[e]
		if not is_instance_valid(q.root):
			q.root = null
			q.many = []
		if q.root==null and (q.day!=world.day_night.date or patches.size()>KEEP): patches.erase(e)
	for e: int in active:
		var root: Node3D = active[e]
		var q: Patch = patches.get(e)
		if q and q.root==root or made>=2: continue
		var long: float = flow._lengths[e>>1]
		var p := root.to_local(here)
		if absf(p.x-clampf(p.x,0,long))>NEAR or absf(p.z)>NEAR: continue
		made += 1
		if q==null:
			q = _make(e)
			patches[e] = q
		_show(q,root)

func _roll(q: Patch, dt: float) -> void:
	q.stir -= dt
	var drag := exp(-dt*7.0)
	for i in q.pos.size():
		var v := q.vel[i]
		if not q.on[i] or v==Vector2.ZERO: continue
		var p := q.pos[i]+v*dt
		p.x = clampf(p.x,q.span.x,q.span.y)
		p.y = clampf(p.y,LOW,HIGH)
		q.pos[i] = p
		v *= drag
		q.yaw[i] += v.length()*dt*6
		q.vel[i] = v if v.length_squared()>0.0025 else Vector2.ZERO
		_put(q,i)

# ───────── 给扫帚、铁锹用 ─────────
## at 附近的那几片
func around(at: Vector3, reach := 3.0) -> Array[Patch]:
	var r: Array[Patch] = []
	for q: Patch in patches.values():
		if not is_instance_valid(q.root) or q.many.is_empty(): continue
		var p := q.root.to_local(at)
		if p.x>q.span.x-reach and p.x<q.span.y+reach and p.z>q.edge+LOW-reach and p.z<q.edge+HIGH+reach: r.append(q)
	return r

func _flat(q: Patch, at: Vector3) -> Vector2:
	var p := q.root.to_local(at)
	return Vector2(p.x,p.z-q.edge)

## 站在 at、脸朝 ahead 往前推一下：够得着的往前滚，顺带往中间收。湿叶子贴着地，推不远。返回推动了几片
func sweep(at: Vector3, ahead: Vector3, dt: float, wide := 0.85) -> int:
	var moved := 0
	var grip := 1.0-0.45*world.day_night.climate.y
	for q in around(at):
		var me := _flat(q,at)
		var d := _flat(q,at+ahead)-me
		d = d.normalized()
		var side := d.orthogonal()
		for i in q.pos.size():
			if not q.on[i] or q.kind[i]==SALT: continue
			var p := q.pos[i]-me
			var f := p.dot(d)
			if f<0.25 or f>1.45: continue
			var s := p.dot(side)
			if absf(s)>wide: continue
			q.vel[i] = (d*(1.55-f)*5.0-side*s*1.7)*grip
			q.rise[i] = 0
			q.stir = 0.8
			moved += 1
	return moved

## 起了一阵风，at 旁边的往 way 那边吹散
func gust(at: Vector3, way: Vector3, reach := 7.0) -> void:
	for q in around(at,reach):
		var me := _flat(q,at)
		var d := (_flat(q,at+way)-me).normalized()
		for i in q.pos.size():
			if not q.on[i] or q.kind[i] in [SNOW,SALT] or q.pos[i].distance_to(me)>reach: continue
			q.rise[i] = 0
			q.vel[i] = d.rotated(_rng.randf_range(-0.7,0.7))*_rng.randf_range(3.0,11.0)
		q.stir = 1.2

## 收住扫帚：at 跟前那一堆摞起来
func pile(at: Vector3) -> void:
	var h := heap(at)
	if h[1]<8: return
	for q in around(h[0]):
		var me := _flat(q,h[0])
		for i in q.pos.size():
			var d := q.pos[i].distance_to(me)
			if not q.on[i] or q.kind[i]==SALT or d>0.6: continue
			q.vel[i] = Vector2.ZERO
			q.rise[i] = _rng.randf()*minf(0.2,h[1]*0.006)*(1.0-d/0.65)
			_put(q,i)

## at 附近 reach 米里最密的一处：[世界坐标, 那儿有几样]
func heap(at: Vector3, reach := 1.1, r := 0.62) -> Array:
	var best := [Vector3.INF,0]
	for q in around(at):
		var me := _flat(q,at)
		var near := PackedVector2Array()
		for i in q.pos.size():
			if q.on[i] and q.kind[i]!=SALT and q.pos[i].distance_to(me)<reach+r: near.append(q.pos[i])
		for p in near:
			if p.distance_to(me)>reach: continue
			var n := 0
			for o in near: if o.distance_squared_to(p)<r*r: n += 1
			if n>best[1]: best = [q.root.to_global(Vector3(p.x,_height(p.y),q.edge+p.y)),n]
	return best

## 从 at 铲走 most 样，返回每样是哪种
func scoop(at: Vector3, most: int, r := 0.75) -> Array:
	var got := []
	for q in around(at):
		var me := _flat(q,at)
		for i in q.pos.size():
			if got.size()>=most: return got
			if not q.on[i] or q.kind[i]==SALT or q.pos[i].distance_to(me)>r: continue
			got.append(q.kind[i])
			q.on[i] = 0
			_put(q,i)
	return got

## 把铲着的倒回 at 的地上
func spill(at: Vector3, kinds: Array) -> void:
	var list := around(at)
	if list.is_empty(): return
	var q := list[0]
	var me := _flat(q,at)
	for k: int in kinds:
		var p := me+Vector2.from_angle(_rng.randf()*TAU)*sqrt(_rng.randf())*0.4
		add(q,k,Vector2(clampf(p.x,q.span.x,q.span.y),clampf(p.y,LOW,HIGH)))

func salt(at: Vector3) -> void:
	for q in around(at,0.0):
		var me := _flat(q,at)
		for i in 5: add(q,SALT,Vector2(clampf(me.x+_rng.randfn(0,0.32),q.span.x,q.span.y),clampf(me.y+_rng.randfn(0,0.32),0.2,HIGH)))

## 这片从 lo 到 hi 还有几样在地上
func count(e: int, lo: float, hi: float) -> int:
	var q: Patch = patches.get(e)
	if q==null: return 0
	var n := 0
	for i in q.pos.size():
		if q.on[i] and q.kind[i]!=SALT and q.pos[i].x>=lo and q.pos[i].x<hi: n += 1
	return n

## 掉一样在 at，返回 [片, 第几个]
func drop(at: Vector3, k: int) -> Array:
	var list := around(at,0.5)
	if list.is_empty(): return []
	return [list[0],add(list[0],k,_flat(list[0],at).clamp(Vector2(list[0].span.x,LOW),Vector2(list[0].span.y,HIGH)))]

## 玩家那段慢慢又落下新的：挑背后或者远处，不在眼前冒出来
func settle(e: int, want: int) -> void:
	var q: Patch = patches.get(e)
	if q==null or q.many.is_empty() or q.span.y-q.span.x<4 or count(e,0,INF)>=want: return
	var x := _rng.randf_range(q.span.x,q.span.y)
	var at := q.root.to_global(Vector3(x,0.1,q.edge+2))
	var cam := world.player.cam
	if at.distance_to(cam.global_position)<30 and (at-cam.global_position).normalized().dot(-cam.global_basis.z)>0.1: return
	var rates := _rates(true)
	_seed_one(q,SCRAP if _rng.randf()<0.15 else SNOW if rates[3]>rates[0] else LEAF,x)
