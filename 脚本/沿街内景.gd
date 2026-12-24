extends RefCounted
## 只保存近景格中已有店名的开间。所有位置都是市区局部坐标。
const Tiles := preload("res://脚本/分块.gd")
const Furnishing := preload("res://脚本/沿街陈设.gd")
var mall := preload("res://脚本/商场内景.gd").new()
var current := {}
var _malls := []

func malls(city: City) -> Array:
	if _malls.is_empty():
		_malls = city.places.filter(func(p): return p.k=="商场" and not p.has("quiet"))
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

func warm() -> void:
	mall.warm()
	market.warm()
	art.warm()

static func layout(title: String) -> int:
	for pair in [[19,["寿衣","花圈"]],[20,["鲜肉","水产","熟食","羊肉"]],[4,["鲜花","礼品"]],[1,["水果","五谷","粮油","干货","豆腐"]],[2,["药","康复","陪护"]],
		[3,["文具","体育用品"]],[16,["书"]],[22,["五金"]],[24,["打印"]],[6,["奶茶","咖啡","烘焙"]],[7,["火锅","烤肉"]],[23,["窗帘"]],[10,["服饰","装","校服"]],[8,["鞋"]],
		[12,["珠宝","眼镜"]],[11,["手机","数码"]],[13,["洗衣"]],[17,["琴行"]],[18,["托管","小饭桌"]],[14,["宾馆"]],[15,["宠物"]],[9,["美发","美甲"]],[21,["茶叶"]],[5,["焙子"]]]:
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
	shell.bays.erase(b.i)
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

func open(city: City,b: Dictionary,near: bool) -> void:
	var shell := replace_shell(city,b)
	b.near = near
	b.root = Node3D.new()
	b.root.name = b.title
	b.root.transform = b.face
	city.add_child(b.root)
	art.room(b.root,b,near)
	if near:
		b.leaf = b.cell.get_node("门扇").multimesh
		b.was = b.frame
		b.leaf.set_instance_transform(b.slot,Transform3D(Basis.from_scale(Vector3.ONE*0.001),Vector3.DOWN*60))
	active[b.key] = b
	shell.bays[b.i] = b
	dirty[b.center] = shell

# 楼体.res 的第 2 个面为 -Z。只重排这个面的索引，屋顶、楼上、其他三面和全部实例数据照旧。
func facade(base: Mesh,rects: Array) -> Mesh:
	if arrays.is_empty(): arrays = base.surface_get_arrays(0)
	var a := arrays.duplicate()
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var template := idx[6]
	idx = idx.slice(0,6)+idx.slice(12)
	var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for r: Rect2 in rects:
		if r.size.x<0.00001 or r.size.y<0.00001: continue
		var n := points.size()
		for p in [r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)]:
			points.append(Vector3(-p.x,p.y,-0.5))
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
	var ids: Array = shell.bays.keys()
	ids.sort()
	var b: Dictionary = shell.bays[ids[0]]
	var size: Vector3 = b.item[1].basis.get_scale()
	var top: float = b.fh*0.67/size.y
	var rects := [Rect2(-0.5,top,1,1-top)]
	var left := -0.5
	var solid := -size.x/2
	var body := StaticBody3D.new()
	body.transform = b.base
	var cut := false
	var rooms := ids.map(func(i): return [shell.bays[i].get("from",i*shell.bays[i].w)-size.x/2,shell.bays[i]])
	# 写字楼的大堂也占着正中一截，那里空着，屋里由 写字楼.gd 搭
	if shell.host: rooms.append([-shell.host.wide/2,{w=shell.host.wide,near=false,hall=true}])
	rooms.sort_custom(func(a,c): return a[0]<c[0])
	for q in rooms:
		var bay: Dictionary = q[1]
		var start: float = q[0]
		rects.append(Rect2(left,0,start/size.x-left,top))
		left = (start+bay.w)/size.x
		if bay.has("hall"):
			if start-solid>0.01: art.block(body,(solid+start)/2,0,-size.z/2,start-solid,size.y,size.z)
			solid = start+bay.w
			continue
		if not bay.near: continue
		cut = true
		if start-solid>0.01: art.block(body,(solid+start)/2,0,-size.z/2,start-solid,size.y,size.z)
		solid = start+bay.w
		var deep: float = bay.get("deep",8.0)   # 菜市场比小店深、比小店高
		var lid: float = bay.get("lid",bay.fh*0.68)
		art.block(body,start+bay.w/2,0,-(deep+size.z)/2,bay.w,size.y,size.z-deep)
		art.block(body,start+bay.w/2,lid,-deep/2,bay.w,size.y-lid,deep)
	rects.append(Rect2(left,0,0.5-left,top))
	shell.node.multimesh.mesh = facade(shell.base,rects)
	if shell.body:
		shell.body.free()
		shell.body = null
	if shell.host: shell.host.shopfront(true,cut)
	elif is_instance_valid(shell.cs): shell.cs.disabled = cut
	if cut:
		if size.x/2-solid>0.01: art.block(body,(solid+size.x/2)/2,0,-size.z/2,size.x/2-solid,size.y,size.z)
		shell.node.add_child(body)
		shell.body = body
	else: body.free()

func inside(b: Dictionary,p: Vector3) -> bool:
	var q: Vector3 = b.face.inverse()*p
	if b.has("depth"): return absf(q.x)<b.w/2 and q.z>=-b.depth and q.z<0.4 and q.y<10.4
	return absf(q.x)<b.w/2 and q.z>=-8 and q.z<0.42 and q.y<b.fh*0.68 and q.y>=-0.3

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
	if pending.size() and (mall.jobs.is_empty() or inside(pending[0],p)):
		var b: Dictionary = pending.pop_front()
		if active.has(b.key): release(active[b.key])
		open(city,b,selected[b.key])
	for shell in dirty.values(): rebuild(shell)
	dirty.clear()
	peak = maxi(peak,Time.get_ticks_usec()-t)

func choose(city: City,p: Vector3,look: Vector3) -> void:
	# 行车时只会保留已经进入的店。离开最后一家后不用逐帧遍历整条街的橱窗。
	if fast and active.is_empty():
		selected.clear()
		pending.clear()
		return
	var list := []
	for cell in city._details.live.values():
		if not cell or not cell.has_meta("bays"): continue
		for b in cell.get_meta("bays"):
			var delta: Vector3 = b.face.origin-p
			var d := delta.length()
			if d>50: continue
			var occupied: bool = inside(b,p) and (active.has(b.key) and b.near or not in_front(b,p))
			if fast and not active.has(b.key): continue
			if not occupied and (fast or p.y>5 or not business(b.seed_id,b.index,hour)): continue
			if not occupied and delta.dot(b.face.basis.z)>0.5: continue
			if d>45 and not active.has(b.key): continue
			b.close = occupied or d<25 or (d<29 and active.has(b.key) and b.near)
			# 已经开着的往前排，近档再往前，免得转头走动时来回换
			var held := 0.0
			if active.has(b.key): held = 6.0 if active[b.key].near else 4.0
			b.rank = -100.0 if occupied else d-6*look.dot(delta.normalized())-held
			b.span = d-held
			list.append(b)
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
	shell.bays[bazaar.i] = bazaar
	dirty[bazaar.center] = shell
	if is_instance_valid(sellers): sellers.open(bazaar)

func close_mall() -> void:
	if current.is_empty(): return
	mall.jobs.clear()
	release(current)
	current = {}

func select_mall(city: City,p: Vector3) -> void:
	if not current.is_empty():
		if inside(current,p): return
		if current.face.origin.distance_to(p)<90 and hour>=10 and hour<22: return
		close_mall()
	if fast or p.y>11: return
	var best := 60.0
	for cell in city._details.live.values():
		if not cell or not cell.has_meta("malls"): continue
		for b in cell.get_meta("malls"):
			var d: float = b.face.origin.distance_to(p)
			var in_hall: bool = inside(b,p) and not in_front(b,p)
			if not in_hall and (d>=best or hour<10 or hour>=22): continue
			best = -1 if in_hall else d
			current = b
	if current.is_empty(): return
	var shell := replace_shell(city,current)
	var t: float = 3.67/current.height
	var a: float = 8.6/current.w
	shell.node.multimesh.mesh = facade(shell.base,[Rect2(-0.5,t,1,1-t),Rect2(-0.5,0,0.5-a,t),Rect2(a,0,0.5-a,t)])
	if is_instance_valid(shell.cs): shell.cs.disabled = true
	current.root = Node3D.new()
	current.root.name = "商场内景"
	current.root.transform = current.face
	city.add_child(current.root)
	mall.start(current.root,current)
	if inside(current,p):
		# 读档当帧先落好一、二层地板，余下装饰继续分帧。
		mall.step()
		mall.step()
		mall.step()
