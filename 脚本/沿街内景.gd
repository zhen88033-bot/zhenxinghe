extends RefCounted
## 只保存近景格中已有店名的开间。所有位置都是市区局部坐标。
const Furnishing := preload("res://脚本/沿街陈设.gd")
const Tiles := preload("res://脚本/分块.gd")   # 楼走近了会拆成小块，藏楼、还楼都得走 put()，不然旧外墙还画着，真店看着像假的
var mall := preload("res://脚本/商场内景.gd").new()
var current := {}
var _malls := []
var blocks := []   # 商圈里按地块盖的那几座商场，街区.gd 登记：{…, panel=堵着门洞的墙}
var life: Node3D   # 商场大厅里的人和玩法，见 商场活动.gd

func malls(city: City) -> Array:
	if _malls.is_empty():
		_malls = city.places.filter(func(p): return p.k=="商场" and not p.has("quiet") and not p.has("plot"))
	return _malls

var art := Furnishing.new()
var market := preload("res://脚本/菜市场.gd").new()
var bazaar := {}   # 搭好了的那处菜市场
var sellers: Node3D   # 菜市场里的摊主、顾客和买卖，见 市场摊位.gd
var folk: Node3D   # 店里的人和事，见 沿街店面.gd。跟着市区走
var active := {}
var shells := {}
var dirty := {}
var arrays := []
var hour := 12.0
var fast := false
var peak := 0
var last := Vector3.INF
var gaze := Vector3.ZERO
var pending := []
var stamp := -1
var revision := 0
var selected := {}
var burning := {}   # 着火的店：谁报的（急事、值班）-> 店的 key。一直开着整间，门敞着，见 街头急事.gd、消防站.gd

## 哪家店着火了，INF 是没有
func ignite(who: String, key: Vector3) -> void:
	if key==Vector3.INF: burning.erase(who)
	else: burning[who] = key
	last = Vector3.INF

## 商场里的铺子 key 是数组，不会着火
func alight(b: Dictionary) -> bool: return b.key is Vector3 and burning.values().any(func(k: Vector3) -> bool: return k.distance_to(b.key)<0.5)

## 店里着火时，火、门口在哪，市区坐标，+Z 朝街。有中岛的店烧在进门的空地上，没有的往里一点
static func blaze(face: Transform3D,door: float,kind: int) -> Dictionary:
	var deep := -1.75 if preload("res://脚本/店铺添置.gd").ISLE.has(kind) else -2.8
	return {fire=face*Transform3D(Basis.IDENTITY,Vector3(0,0.11,deep)),top=face*Vector3(door,2.2,0.35),door=face*Vector3(door,0,1.6),
		stands=[face*Vector3(door-0.5,0,1.3),face*Vector3(door+0.5,0,1.7)]}

func warm() -> void:
	mall.stock = art
	mall.warm()
	market.warm()
	art.warm()

static func layout(title: String) -> int:
	for pair in [[19,["寿衣","花圈"]],[20,["鲜肉","水产","熟食","羊肉"]],[4,["鲜花","礼品"]],[1,["水果","五谷","粮油","干货","豆腐"]],[2,["药","康复","陪护"]],
		[3,["文具","体育用品"]],[16,["书"]],[22,["五金"]],[24,["打印"]],[6,["奶茶","咖啡","烘焙"]],[7,["火锅","烤肉"]],[23,["窗帘"]],[10,["服饰","装","校服"]],[8,["鞋"]],
		[12,["珠宝","眼镜"]],[11,["手机","数码","电脑"]],[13,["洗衣"]],[17,["琴行"]],[18,["托管","小饭桌"]],[14,["宾馆"]],[15,["宠物"]],[9,["美发","美甲"]],[21,["茶叶"]],[5,["焙子","烧麦"]]]:
		for word: String in pair[1]:
			if word in title: return pair[0]
	return [0,5,9][preload("res://脚本/市区近景.gd")._trade(title)]

static func business(seed_id: int,index: int,time: float) -> bool:
	# 同楼房.gdshader，用整数保证不同显卡和 CPU 的卷帘门时刻一致。
	var c := ((seed_id*73+index*397)%1009)/1009.0
	return time>=6.1+c*3 and time<20.1+c*3.6

## 市区进了场景才雇人
func staff(city: City) -> void:
	if is_instance_valid(folk): return
	folk = preload("res://脚本/沿街店面.gd").new()
	folk.setup(city,self)
	city.add_child(folk)
	folk.warm()
	sellers = preload("res://脚本/市场摊位.gd").new()
	sellers.setup(city,self)
	city.add_child(sellers)
	life = preload("res://脚本/商场活动.gd").new()
	life.setup(city,self)
	city.add_child(life)

func clear() -> void:
	if is_instance_valid(folk): folk.drop_all()
	close_mall()
	close_market()
	for b in active.values(): release(b)
	last = Vector3.INF
	pending.clear()
	selected.clear()

func release(b: Dictionary) -> void:
	if is_instance_valid(b.root):
		b.root.hide()
		b.root.queue_free()
	if b.has("leaf"):
		b.leaf.set_instance_transform(b.slot,b.was)
		b.erase("leaf")
	active.erase(b.key)
	var shell: Dictionary = shells[b.center]
	shell.bays.erase(b.get("id",0))
	if shell.bays.is_empty():
		# 楼上的写字楼开着时，裙楼由它自己画，见 写字楼.gd 的 shopfront()
		if is_instance_valid(shell.host): shell.host.shopfront(false,false)
		else: Tiles.put(shell.source,shell.id,shell.original)
		if is_instance_valid(shell.cs): shell.cs.disabled = false
		shell.node.hide()
		shell.node.queue_free()
		dirty.erase(b.center)
		shells.erase(b.center)
	else: dirty[b.center] = shell

## 这栋楼要换成能进的写字楼，或者要换回去：先把它底下的店都收起来，下一帧再按新的样子开
func leave(at: Vector2) -> void:
	for b in active.values(): if Vector2(b.center.x,b.center.z).distance_to(at)<0.3: release(b)
	last = Vector3.INF

## 市区把哪一格的碰撞重做了，开着店的楼要重新让出门洞
func refit(city: City) -> void:
	for center in shells:
		var shell: Dictionary = shells[center]
		if shell.host or is_instance_valid(shell.cs) and not shell.cs.is_queued_for_deletion(): continue
		shell.cs = city.solid_at(center)
		if not shell.cs: continue
		if shell.bays.is_empty(): shell.cs.disabled = true   # 商场
		else: dirty[center] = shell

func replace_shell(city: City,b: Dictionary) -> Dictionary:
	var shell: Dictionary = shells.get(b.center,{})
	if shell.is_empty():
		var node := MultiMeshInstance3D.new()
		var source: MultiMesh = b.item[3]
		var id: int = b.item[4]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.instance_count = 1
		mm.set_instance_transform(0,b.item[1])
		mm.set_instance_color(0,b.item[6])
		mm.set_instance_custom_data(0,b.item[2])
		node.multimesh = mm
		city.add_child(node)
		var cs = city.solid_at(b.center)
		var host = city.tenants.tower
		if host and host.info.at.distance_to(Vector2(b.center.x,b.center.z))>0.3: host = null
		shell = {host=host,source=source,id=id,original=b.item[5],node=node,cs=cs,bays={},body=null,base=city._details._mass()}
		shells[b.center] = shell
		Tiles.put(source,id,Transform3D(Basis.from_scale(Vector3.ONE*0.001),Vector3.DOWN*60))
	return shell

# 读档落点可能就在三楼。选择近景之前先按原楼体高度确定可用层数。
static func hotel_levels(b:Dictionary)->int:
	if b.get("layout",-1)!=14 or b.w<4.18 or not b.has("item") or b.has("mall"):return 0
	var levels:=floori((b.item[1].basis.get_scale().y-.11)/2.95)
	return mini(3,levels) if levels>=2 else 0

func open(city: City,b: Dictionary,near: bool) -> void:
	var shell := replace_shell(city,b)
	b.near = near
	b.root = Node3D.new()
	b.root.name = b.title
	b.root.transform = b.face
	city.add_child(b.root)
	if near and hotel_levels(b)>0 and city.travel:
		b.hotel_floors=hotel_levels(b)
		b.lid=.11+b.hotel_floors*2.95
		preload("res://脚本/便捷宾馆.gd").new().setup(b,folk)
		b.leaves=[]
		for k in [-1,1]:
			var hinge:=art.put(b.root,art.leaf(),Transform3D(Basis.IDENTITY,Vector3(b.door+k*.72*b.w/4.2,0,.06)))
			hinge.scale=Vector3(-k*b.w/4.2,b.fh/3.6,1)
			b.leaves.append(hinge)
		b.swing=0.0
		var ramp:=StaticBody3D.new()
		b.root.add_child(ramp)
		art.block(ramp,b.door,-.024,.47,b.w*1.55/4.2,.08,1.02,.115)
	else:
		art.room(b.root,b,near)
	if near:
		b.leaf = b.cell.get_node("门扇").multimesh
		b.was = b.frame
		b.leaf.set_instance_transform(b.slot,Transform3D(Basis.from_scale(Vector3.ONE*0.001),Vector3.DOWN*60))
	active[b.key] = b
	shell.bays[b.id] = b
	dirty[b.center] = shell

const FACES := [0,2,1,3]   # 近景的四面（0 是 +Z、1 是 +X、2 是临街的 -Z、3 是 -X）在楼体网格里排第几

## 只重排开了店的那几面的索引，屋顶、楼上和全部实例数据照旧。cuts 是 面 -> 留下来的墙，坐标从面里看，左负右正
func facade(base: Mesh,cuts: Dictionary) -> Mesh:
	if arrays.is_empty(): arrays = base.surface_get_arrays(0)
	var a := arrays.duplicate()
	var source: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var idx := PackedInt32Array()
	for side in 4: if not cuts.has(side): idx.append_array(source.slice(FACES[side]*6,FACES[side]*6+6))
	idx.append_array(source.slice(24))
	var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for side: int in cuts:
		var template := source[FACES[side]*6]
		var turn := Basis(Vector3.UP,side*PI/2)
		for r: Rect2 in cuts[side]:
			if r.size.x<0.00001 or r.size.y<0.00001: continue
			var n := points.size()
			for p in [r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)]:
				points.append(turn*Vector3(p.x,p.y,0.5))
				for j in [Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2]:
					a[j].append(a[j][template])
			idx.append_array(PackedInt32Array([n,n+2,n+1,n,n+3,n+2]))
	a[Mesh.ARRAY_TANGENT] = null
	a[Mesh.ARRAY_VERTEX] = points
	a[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	mesh.surface_set_material(0,base.surface_get_material(0))
	return mesh

func rebuild(shell: Dictionary) -> void:
	var b: Dictionary = shell.bays.values()[0]
	var size: Vector3 = b.item[1].basis.get_scale()
	var top: float = b.fh*0.67/size.y
	var rows := {}   # 面 -> [从哪儿起, 多宽]，占着的开间
	var holes: Array[Rect2] = []   # 楼里挖空的地方，俯视
	var lids := []
	for bay: Dictionary in shell.bays.values():
		var wide := size.x if bay.side%2==0 else size.z
		rows.get_or_add(bay.side,[]).append([bay.get("from",bay.i*bay.w)/wide-0.5,bay.w/wide])
		if bay.near:
			holes.append(bay.plan)
			lids.append(bay)
	var cut := not lids.is_empty()
	if shell.host:   # 写字楼的大堂和楼芯那里空着，屋里由 写字楼.gd 搭
		rows.get_or_add(2,[]).append([-shell.host.wide/2/size.x,shell.host.wide/size.x])
		holes.append_array(lobby(size,shell.host.wide))
	var cuts := {}
	for side: int in rows:
		rows[side].sort_custom(func(p,q): return p[0]<q[0])
		var windows:Array[Rect2]=[]
		for bay in lids:
			if bay.side==side and bay.has("hotel_floors"):
				var span:=size.x if side%2==0 else size.z
				windows.append(Rect2(bay.i*bay.w/span-.5,top,bay.w/span,bay.lid/size.y-top))
		var rects:=fill(Rect2(-.5,top,1,1-top),windows)
		var left := -0.5
		for q in rows[side]:
			rects.append(Rect2(left,0,q[0]-left,top))
			left = q[0]+q[1]
		rects.append(Rect2(left,0,0.5-left,top))
		cuts[side] = rects
	shell.node.multimesh.mesh = facade(shell.base,cuts)
	if shell.body:
		shell.body.free()
		shell.body = null
	if shell.host: shell.host.shopfront(true,cut)
	elif is_instance_valid(shell.cs): shell.cs.disabled = cut
	if not cut: return
	var body := StaticBody3D.new()
	body.transform = b.item[1].orthonormalized()
	for r: Rect2 in fill(Rect2(-size.x/2,-size.z/2,size.x,size.z),holes):
		var o := r.get_center()
		art.block(body,o.x,0,o.y,r.size.x,size.y,r.size.y)
	for bay: Dictionary in lids:
		var o: Vector2 = bay.plan.get_center()
		var lid: float = bay.get("lid",bay.fh*0.68)   # 菜市场比小店高
		art.block(body,o.x,lid,o.y,bay.plan.size.x,size.y-lid,bay.plan.size.y)
	shell.node.add_child(body)
	shell.body = body

## 写字楼大堂和楼芯占的地方，俯视，原点是楼的正中，-Z 临街。底商进深不能伸进去
static func lobby(size: Vector3,wide: float) -> Array[Rect2]:
	return [Rect2(-wide/2,-size.z/2,wide,size.z/2+0.3),Rect2(-3.3,0,6.6,4.8)]

## 整块地去掉几个方洞，剩下的切成几块方的。一条条竖着切，左右一样的并成一条
static func fill(area: Rect2,holes: Array[Rect2]) -> Array[Rect2]:
	var xs := [area.position.x,area.end.x]
	for h in holes:
		for x: float in [h.position.x,h.end.x]: if x>area.position.x and x<area.end.x: xs.append(x)
	xs.sort()
	var out: Array[Rect2] = []
	var last_runs := []
	for i in xs.size()-1:
		if xs[i+1]-xs[i]<0.01: continue
		var mid: float = (xs[i]+xs[i+1])/2
		var here := holes.filter(func(h: Rect2) -> bool: return h.position.x<mid and h.end.x>mid)
		here.sort_custom(func(p: Rect2,q: Rect2) -> bool: return p.position.y<q.position.y)
		var runs := []
		var z := area.position.y
		for h: Rect2 in here:
			if h.position.y-z>0.01: runs.append(Vector2(z,h.position.y))
			z = maxf(z,h.end.y)
		if area.end.y-z>0.01: runs.append(Vector2(z,area.end.y))
		if runs==last_runs and not runs.is_empty():
			for j in runs.size(): out[out.size()-1-j].size.x = xs[i+1]-out[out.size()-1-j].position.x
		else: for r: Vector2 in runs: out.append(Rect2(xs[i],r.x,xs[i+1]-xs[i],r.y-r.x))
		last_runs = runs
	return out

func inside(b: Dictionary,p: Vector3) -> bool:
	var q: Vector3 = b.face.inverse()*p
	if b.has("depth"): return absf(q.x)<b.w/2 and q.z>=-b.depth and q.z<0.4 and q.y<21.0
	var height:float=b.fh*.68
	if b.get("layout",-1)==14:height=maxf(height,.11+hotel_levels(b)*2.95)
	return absf(q.x)<b.w/2 and q.z>=-8 and q.z<0.42 and q.y<height and q.y>=-0.3

func in_front(b: Dictionary,p: Vector3) -> bool:
	return (b.face.inverse()*p).z>=0

func update(city: City,p: Vector3) -> void:
	var t := Time.get_ticks_usec()
	var cam := city.get_viewport().get_camera_3d()
	var look := -cam.global_basis.z if cam else Vector3.ZERO
	var tick := floori(hour*3600)+int(fast)*90000
	if last.distance_squared_to(p)>0.09 or (look!=Vector3.ZERO and gaze.dot(look)<0.98) or stamp!=tick+revision*200000:
		last = p
		gaze = look
		stamp = tick+revision*200000
		choose(city,p,look)
		select_mall(city,p)
		select_market(city,p)
	# 近档先退下来，保证队列排空前也不超过上限。同一帧换成中档，不让着色器画的旧橱窗露一下脸。
	for b in pending.duplicate():
		if active.has(b.key) and active[b.key].near and not selected[b.key]:
			release(active[b.key])
			open(city,b,false)
			pending.erase(b)
	if mall.jobs.size(): mall.step()
	if not current.is_empty(): tend(p,city.get_physics_process_delta_time())
	if pending.size() and (mall.jobs.is_empty() or inside(pending[0],p)):
		var b: Dictionary = pending.pop_front()
		if active.has(b.key): release(active[b.key])
		open(city,b,selected[b.key])
	for shell in dirty.values(): rebuild(shell)
	dirty.clear()
	for b in active.values(): if b.near and b.get("leaves"): swing(b,p,city.get_physics_process_delta_time())
	peak = maxi(peak,Time.get_ticks_usec()-t)

func choose(city: City,p: Vector3,look: Vector3) -> void:
	# 行车时只会保留已经进入的店。离开最后一家后不用逐帧遍历整条街的橱窗。
	if fast and active.is_empty():
		selected.clear()
		pending.clear()
		return
	var list := []
	# 前后两排店的进深叠着一截，人已经在哪家里就认哪家，走到店深处不会被当成进了后头那家
	var home := active.values().any(func(b: Dictionary) -> bool: return b.near and inside(b,p))
	for cell in city._details.live.values():
		if not cell or not cell.has_meta("bays"): continue
		for b in cell.get_meta("bays"):
			var delta: Vector3 = b.face.origin-p
			if delta.length_squared()>2500: continue
			var d := delta.length()
			var occupied: bool = inside(b,p) and (active.has(b.key) and b.near or not home and not in_front(b,p))
			if fast and not active.has(b.key): continue
			if not occupied and (fast or p.y>5 or b.layout!=14 and not alight(b) and not business(b.seed_id,b.index,hour)): continue
			if not occupied and delta.dot(b.face.basis.z)>0.5: continue
			if d>45 and not active.has(b.key): continue
			b.close = occupied or d<25 or (d<29 and active.has(b.key) and b.near)
			# 已经开着的往前排，近档再往前，免得转头走动时来回换
			var held := 0.0
			if active.has(b.key): held = 6.0 if active[b.key].near else 4.0
			b.rank = -100.0 if occupied else d-6*look.dot(delta.normalized())-held
			b.span = d-held
			if alight(b) and not occupied:   # 着火的那家先开，远看也是整间
				b.close = true
				b.rank = -90.0
			b.turn = -100.0 if occupied or alight(b) else d-(1.5 if active.has(b.key) else 0.0)
			list.append(b)
	# 同一栋楼两面的店进深会叠在一起（楼角、前后两排），同时只开离人近的那家。看朝哪边不算数，免得转个头就换
	list.sort_custom(func(a,b): return a.turn<b.turn)
	var taken := {}
	list = list.filter(func(b: Dictionary) -> bool:
		var plans: Array = taken.get_or_add(b.center,[])
		var small: Rect2 = b.plan.grow(-0.05)
		if plans.any(func(r: Rect2) -> bool: return r.intersects(small)): return false
		plans.append(b.plan)
		return true)
	list.sort_custom(func(a,b): return a.rank<b.rank)
	selected.clear()
	pending.clear()
	var chosen := []
	for b in list:
		if not b.close or chosen.size()>=8: continue
		chosen.append(b)
		selected[b.key] = true
	# 中档只看远近，不看朝哪边：转个头，街对面的店不能变回旧橱窗
	list.sort_custom(func(a,b): return a.span<b.span)
	var mid := 0
	for b in list:
		if selected.has(b.key) or mid>=24: continue
		mid += 1
		chosen.append(b)
		selected[b.key] = false
	for b in chosen:
		var near: bool = selected[b.key]
		if not active.has(b.key) or active[b.key].cell!=b.cell or b.near!=near: pending.append(b)
	for b in active.values():
		if not selected.has(b.key) or not is_instance_valid(b.cell) or b.cell.is_queued_for_deletion(): release(b)


## 走到门跟前，两扇玻璃门顺着人走的方向推开，走远了自己合上
func swing(b: Dictionary,p: Vector3,dt: float) -> void:
	var q: Vector3 = b.face.affine_inverse()*p-Vector3(b.door,0,0)
	var want := 0.0
	if absf(q.x)<1.3 and absf(q.z)<1.7 and absf(q.y)<1.5:
		if b.swing==0.0: b.push = 1.0 if q.z>0 else -1.0   # 在外头就往里推，在里头就往外推
		want = b.push
	if alight(b):   # 里头着火，门一直敞着
		b.push = 1.0
		want = 1.0
	if b.swing==want: return
	b.swing = move_toward(lerpf(b.swing,want,1-exp(-dt*7)),want,dt*0.12)
	for i in 2:
		var k := i*2-1
		var m: MeshInstance3D = b.leaves[i]
		var size: Vector3 = m.scale
		m.basis = Basis(Vector3.UP,-k*b.swing*1.45)*Basis.from_scale(Vector3(-k*absf(size.x),absf(size.y),1))

func close_market() -> void:
	if bazaar.is_empty(): return
	if is_instance_valid(sellers): sellers.close()
	release(bazaar)
	bazaar = {}

## 最近的一处菜市场：六十米内搭好，走出八十米收掉。收了摊就不再搭，人还在里头的等人出来
func select_market(city: City,p: Vector3) -> void:
	var trading: bool = market.is_open(hour)
	if not bazaar.is_empty():
		if inside(bazaar,p) and not in_front(bazaar,p): return
		if bazaar.face.origin.distance_to(p)<80 and trading: return
		close_market()
	if fast or p.y>11: return
	var best := 60.0
	for cell in city._details.live.values():
		if not cell or not cell.has_meta("markets"): continue
		for b in cell.get_meta("markets"):
			var d: float = b.face.origin.distance_to(p)
			var within: bool = inside(b,p) and not in_front(b,p)
			if not within and (d>=best or not trading): continue
			best = -1.0 if within else d
			bazaar = b
	if bazaar.is_empty(): return
	var shell := replace_shell(city,bazaar)
	bazaar.root = Node3D.new()
	bazaar.root.name = bazaar.title
	bazaar.root.transform = bazaar.face
	city.add_child(bazaar.root)
	market.build(bazaar)
	shell.bays[bazaar.id] = bazaar
	dirty[bazaar.center] = shell
	if is_instance_valid(sellers): sellers.open(bazaar)
	for u in city.units:
		if u.has_method("branch"): u.branch(2,bazaar)

func close_mall() -> void:
	if current.is_empty(): return
	if is_instance_valid(life): life.close()
	mall.jobs.clear()
	mall.shops.clear()
	if current.has("panel"):
		current.root.hide()
		current.root.queue_free()
		_plug(current,true)
	else: release(current)
	current = {}

## 商圈那几座的门洞本来就留着，没搭内景时用一块墙堵上
func _plug(b: Dictionary,shut: bool) -> void:
	b.panel.visible = shut
	for cs in b.panel.find_children("*","CollisionShape3D",true,false): cs.disabled = not shut

## 商场里离得近的铺子换成整间，走开了换回轮廓。一帧最多换一家；同一层、十三米内最多四家
func tend(p: Vector3,dt: float) -> void:
	mall.follow()
	var q: Vector3 = current.face.affine_inverse()*p
	var f := clampi(floori((q.y+0.6)/mall.H),0,mall.LEVELS-1)
	for i in mall.insides.size(): mall.insides[i].visible = absi(i-f)<2
	var want := []
	for b in mall.shops:
		if not b.has("root"): continue
		if b.near and b.get("leaves"): swing(b,p,dt)
		if b.f!=f: continue
		var o: Vector3 = b.local.affine_inverse()*q
		var d := Vector2(maxf(0,absf(o.x)-b.w/2),maxf(0,maxf(o.z,-8-o.z))).length()
		if d<(16.0 if b.near else 13.0): want.append([d-(2.0 if b.near else 0.0),b])
	want.sort_custom(func(a,c): return a[0]<c[0])
	want.resize(mini(want.size(),4))
	var keep := want.map(func(e): return e[1])
	for b in mall.shops:
		if b.near and not keep.any(func(c): return is_same(c,b)):
			mall.swap(b,false)
			return
	for b in keep:
		if not b.near:
			mall.swap(b,true)
			return

## 街上的、商场里的，正开着整间的铺子
func near_shops() -> Array:
	return active.values()+mall.shops.filter(func(b): return b.near) if not current.is_empty() else active.values()

func _sites(city: City) -> Array:
	var sites := blocks.filter(func(b): return b.panel.get_parent().visible)
	for cell in city._details.live.values():
		if cell and cell.has_meta("malls"): sites.append_array(cell.get_meta("malls"))
	return sites

func select_mall(city: City,p: Vector3) -> void:
	if not current.is_empty():
		if inside(current,p): return
		var gap: float = current.face.origin.distance_to(p)
		if gap<90 and hour>=10 and hour<22:   # 两座挨着的，走到另一座门口就换过去
			if fast or Engine.get_physics_frames()%8 or not _sites(city).any(func(b): return b.face.origin!=current.face.origin and b.face.origin.distance_to(p)<minf(40,gap*0.6)): return
		close_mall()
	if fast or p.y>22: return
	var best := 60.0
	var sites := _sites(city)
	for b in sites:
		var d: float = b.face.origin.distance_to(p)
		var in_hall: bool = inside(b,p) and not in_front(b,p)
		if not in_hall and (d>=best or p.y>11 or hour<10 or hour>=22): continue
		best = -1 if in_hall else d
		current = b
	if current.is_empty(): return
	if current.has("panel"): _plug(current,false)
	else: _open_front(city)
	current.root = Node3D.new()
	current.root.name = "商场内景"
	current.root.transform = current.face
	city.add_child(current.root)
	mall.start(current.root,current)
	if is_instance_valid(life): life.open(current)
	for u in city.units:
		if u.has_method("branch"): u.branch(6,current)

func _open_front(city: City) -> void:
	var shell := replace_shell(city,current)
	var t: float = 3.67/current.height
	var a: float = 8.6/current.w
	shell.node.multimesh.mesh = facade(shell.base,{2:[Rect2(-0.5,t,1,1-t),Rect2(-0.5,0,0.5-a,t),Rect2(a,0,0.5-a,t)]})
	if is_instance_valid(shell.cs): shell.cs.disabled = true
