extends RefCounted
## 从市区烘焙实例读取位置。越近越细：
## 远处是方块；近处的片换成有封阳台、女儿墙、机房、水箱的楼体；身边两格再挂窗套、铺面这些零件。
## 树在身边两格换成有枝有叶的，原来的实例先藏起来，走远了再还回去。
const CELL := 60.0
const MASS := 340.0   # 多近的片换成有体块的楼
const PLAIN := 160.0  # 再远的楼体不带阳台、水箱、天线、门头这些小件，只留屋顶轮廓
const SEEN := 140.0   # 贴墙的零件画到多远，再远楼面自己画的窗格接得上
const HIDDEN := 0.001
const Parts := preload("res://脚本/楼房细部.gd")
const Lod := preload("res://脚本/减面.gd")
const Tiles := preload("res://脚本/分块.gd")
const Trees := preload("res://脚本/树木.gd")
const Props := preload("res://脚本/街边造型.gd")
const Signs := preload("res://脚本/招牌.gd")
const SMALL := {"空调":120.0,"防盗网":120.0,"管箍":80.0,"晾衣":130.0,"阳台花槽":82.0,"通风帽":150.0,"太阳能":170.0,"水管":130.0,
	"遮雨棚":130.0,"花架":90.0,"果摊":90.0,"米袋":90.0,"花桶":90.0,"餐桌":90.0,"蒸笼":90.0,"转灯":90.0,"药柜":90.0,"广告牌":90.0,"侧挂·竖牌":120.0,"侧挂·圆牌":120.0,"侧挂·幌子":120.0,"侧挂·灯笼串":120.0,
	"空调位":130.0,"燃气横管":110.0,"燃气立管":100.0,"燃气支管":60.0,"避雷带":110.0,"卫星锅":150.0,"机房门":150.0,"开启扇":150.0,"树池":70.0,"道旗":140.0}  # 小零件画到多远
const FACES := ["大窗","底层大窗","带窗","飘窗","腰线","压顶","檐口","壁柱","柱头","遮阳板","转角石左","转角石右","石柱脚","单元门","门扇","金属","金属亮","木片"]  # 和窗套一样贴着墙
const FLAT := ["窗简","阳台简","防盗网","管箍","水管","通风帽","灯带","遮雨棚","窗现简","燃气横管","燃气立管","燃气支管","避雷带","散水","树池","开启扇"]  # 太细或太高，影子看不出来，不投
const NAMES := ["清汤拉面","水果超市","烟酒茶行","五金建材","美发沙龙","手机维修","羊杂碎","文具图书","洗衣干洗","眼镜配镜","奶茶甜品","粮油副食",
	"五谷杂粮","鲜花礼品","牛肉面馆","茶叶专卖","童装童鞋","打印复印","莜面大王","家常炒菜","窗帘布艺","宠物用品","早餐包子","熟食凉菜"]
## 店铺跟着街对面、隔壁的配套走：学校边上卖文具，医院边上卖药和果篮，菜市场边上卖粮油
const THEMES := [[["医院"],260.0,["便民大药房","康复器械","鲜花果篮","平价药店","营养粥铺","陪护用品","眼镜配镜","便捷宾馆","水果超市","快餐盒饭","寿衣花圈"]],
	[["小学","中学","幼儿园"],230.0,["文具图书","小饭桌","校服定制","课后托管","奶茶甜品","炸串汉堡","打印复印","教育书店","琴行舞蹈","眼镜配镜","体育用品"]],
	[["商场"],240.0,["奶茶甜品","潮流服饰","美甲美睫","网红火锅","运动鞋店","手机专卖","黄金珠宝","咖啡烘焙","数码维修","精品女装","烤肉自助"]],
	[["菜市场"],110.0,["粮油副食","熟食凉菜","鲜肉铺子","豆腐主食","水产冻货","调料干货","水果超市","早餐包子","五谷杂粮","焙子铺"]]]
## 店名里带这些字的，门口摆什么
const DISPLAY := [["果摊",["水果","果篮"]],["花桶",["鲜花"]],["米袋",["粮油","五谷","干货","豆腐"]],["蒸笼",["包子","面馆","拉面","莜面","早餐","熟食","焙子","羊杂"]],
	["餐桌",["奶茶","咖啡","火锅","烤肉","汉堡","家常","快餐","粥铺","小饭桌"]],["转灯",["美发"]],["药柜",["药"]],["广告牌",["服饰","女装","美甲","鞋","眼镜","打印","书店","舞蹈","托管","宾馆","五金","手机","数码"]]]
var interiors := preload("res://脚本/沿街内景.gd").new()
var cells := {}
var indexed := {}
var live := {}
var meshes := {}
var parts := Parts.new()
var signs := Signs.new()
var _lit := -1        # 上次看店招该亮该灭是几点（一小时分二十份）
const LETTER_RANGE := 90.0  # 店名最远画到 62 米，提前留出镜头移动和招牌宽度
var _letter_eye := Vector3.INF
var center := Vector2i.MAX
var broken := {}  # 按市区坐标记录本次游戏撞坏的物件
var _hidden := {}     # 小格 -> [[批量, 第几个, 原来的位置], …]
var _queue: Array[Vector2i] = []
var _tree: Mesh       # 远处用的树
var _box: Mesh        # 远处用的方块
var _bodies := {}     # 片 -> 现在是不是有体块的楼
# 烘焙片的包围盒在市区坐标里固定，浮动原点不会改变它们。
const REGION := 500.0
var _regions := {}
var _nearby := {}
var _casters := {}    # 挂着零件的节点 -> 会投影子的那些零件
var _cutting: Array[MultiMeshInstance3D] = []  # 走近了等着拆成小块的片，一次拆一片
const Bazaar := preload("res://脚本/菜市场.gd")
const Folk := preload("res://脚本/户籍.gd")
const Street := preload("res://脚本/街边造型.gd")
var opened := {}      # 换成能进去的楼：楼的位置 -> {entries, hidden, col, mine}，门窗零件照旧由这里挂

## 加载时先把零件做好，免得第一次走到哪栋楼跟前卡一下
func warm() -> void:
	interiors.warm()
	interiors.arrays = _mass().surface_get_arrays(0)
	var keys := signs.names()+SMALL.keys()+["门扇","窗","窗窄","窗简","大窗","底层大窗","阳台","阳台简","檐口","腰线","压顶","金属","金属亮","木片","灯带","单元门","石柱脚","转角石左","转角石右","带窗","商场橱窗","商场柱","广告框","采光顶","冷却塔",
		"窗现代","窗现简","飘窗","阳台现代","散水","壁柱","柱头","遮阳板","擦窗机"]
	for i in Parts.SHOPFRONTS: keys.append_array(["铺面%d" % i,"开铺%d" % i])
	for i in Street.SHOPS.size(): keys.append("开铺%d" % (Parts.SHOPFRONTS+i))
	keys.append_array(["实墙","外摆"])
	for key: String in keys: meshes[key] = Lod.lighter(_model(key))
	for name: String in Signs.FONTS: Signs.font(name).get_string_size("店")  # 头一次用系统字体要现找现读

func _model(key: String) -> Mesh: return signs.model(key) if Signs.owns(key) else parts.model(key)

func reset() -> void:
	interiors.clear()
	for c in _hidden.keys(): _return_trees(c)
	for node in live.values():
		if node: node.queue_free()
	live.clear()
	cells.clear()
	indexed.clear()
	_queue.clear()
	_cutting.clear()
	_letter_eye = Vector3.INF
	center = Vector2i.MAX
	for q in opened.values(): _keep(q)

func _keep(q: Dictionary) -> void:
	for e in q.entries: cells.get_or_add(_cell_of(e[1].origin),[]).append(e)

static func _cell_of(p: Vector3) -> Vector2i: return Vector2i(floori(p.x/CELL),floori(p.z/CELL))

## 走近一栋能进的楼：藏起它的方块和门前挡路的树、路灯，零件留着，只重挂它那一格。
## how 记着开的是哪个单元、哪几个开间的窗后面真有屋子（居民楼），或者 lobby（写字楼）、ward（医院的楼）
func take(city: Node3D,b: Dictionary,front: Transform3D,clear: Vector2,how: Dictionary) -> bool:
	if city is City and city.demolition and city.demolition.damaged.has(b.at): return false
	var home := _cell_of(b.form.origin)
	if not cells.has(home): return false
	var q := {entries=[],hidden=[],home=home,form=b.form}
	q.merge(how)
	var touched := {home:true}
	for v in range(0,int(clear.y)+2,2): touched[_cell_of(front*Vector3(0,0,v))] = true
	for c in touched: _return_trees(c)
	var back := front.affine_inverse()
	for c in touched:
		var keep := []
		for e in cells.get(c,[]):
			var p: Vector3 = e[1].origin
			if e[0]=="楼" and Folk.flat(p).distance_to(b.at)<0.3 and (e[2].r<2.5 or how.has("ward") and roundi(e[2].r)==6):
				q.entries.append(e)
				keep.append(e)
				_vanish(q,e)
			elif e[0] in ["树","路灯"] and absf((back*p).x)<clear.x and (back*p).z>-1.0 and (back*p).z<clear.y: _vanish(q,e)
			else: keep.append(e)
		if cells.has(c): cells[c] = keep
	opened[b.at] = q
	q.touched = touched.keys()
	_again(city,q)
	return true

func _vanish(q: Dictionary,e: Array) -> void:
	var was: Transform3D = e[3].get_instance_transform(e[4])
	q.hidden.append([e,was])
	Tiles.put(e[3],e[4],Transform3D(Basis.from_scale(Vector3.ONE*HIDDEN),was.origin+Vector3.DOWN*50))

func give(city: Node3D,at: Vector2) -> void:
	var q: Dictionary = opened.get(at,{})
	if q.is_empty(): return
	opened.erase(at)
	for c in q.touched: _return_trees(c)
	var known := {}
	for mi in indexed: known[mi.multimesh] = true
	for h in q.hidden:
		Tiles.put(h[0][3],h[0][4],h[1])
		if h[0][0]!="楼" and known.has(h[0][3]): cells.get_or_add(_cell_of(h[0][1].origin),[]).append(h[0])
	if not q.entries.is_empty() and not known.has(q.entries[0][3]):
		for c in cells: cells[c] = cells[c].filter(func(e: Array) -> bool: return not e in q.entries)
	_again(city,q)

func _again(city: Node3D,q: Dictionary) -> void:
	for c in q.touched:
		_return_trees(c)
		if not live.has(c): continue
		if live[c]: live[c].queue_free()
		live[c] = _build(city,c)

# 店铺和门照常搭，远处看不见的字只保留排版参数。随所在格回收，折返不重复创建。
func _letters(eye: Vector3) -> void:
	if _letter_eye.distance_squared_to(eye)<8*8: return
	_letter_eye = eye
	for root in live.values():
		if not root or not root.has_meta("待写店名"): continue
		var pending: Array = root.get_meta("待写店名")
		var before := pending.size()
		for i in range(before-1,-1,-1):
			var q: Dictionary = pending[i]
			if eye.distance_squared_to(q.at)>LETTER_RANGE*LETTER_RANGE: continue
			var words: Array = signs.letter(root,q.board,q.title,q.look,q.w,q.tall)[2]
			if q.blade!=null: words.append_array(signs.blade_text(root,q.blade,q.title,q.look))
			root.get_meta("lettering").append([words,q.seed_id,q.index,false])
			pending.remove_at(i)
		if pending.size()!=before: _shade(root)
		if pending.is_empty(): root.remove_meta("待写店名")

## 天黑以后，打了烊的店招牌上的字也跟着灭；底板的灯由 招牌.gdshader 按同一个钟点关
func _switch() -> void:
	var now := floori(interiors.hour*20)
	if now==_lit: return
	_lit = now
	for node in live.values(): if node: _shade(node)

func _shade(root: Node3D) -> void:
	var dark: bool = interiors.hour<6.5 or interiors.hour>19.0
	for q in root.get_meta("lettering",[]):
		var off: bool = dark and not interiors.business(q[1],q[2],interiors.hour)
		if off==q[3]: continue
		q[3] = off
		for l: Label3D in q[0]:
			var ink: Color = l.modulate*(0.16 if off else 1/0.16)
			ink.a = 1
			l.modulate = ink
			l.outline_modulate = ink

# 每次跨格最多回收一个远处批次。多个批次会落在同一格，不能直接删整格。
func _trim(pos: Vector3) -> void:
	for mi: MultiMeshInstance3D in indexed:
		var mm := mi.multimesh
		if (mi.transform*mm.custom_aabb).grow(540).has_point(pos): continue
		var keys: Array = indexed[mi]
		if keys.any(func(c): return live.has(c)): continue
		if opened.values().any(func(q): return q.touched.any(func(c): return c in keys)): continue
		for c in keys:
			if not cells.has(c): continue
			cells[c] = cells[c].filter(func(e): return e[3]!=mm)
			if cells[c].is_empty(): cells.erase(c)
		indexed.erase(mi)
		return

func update(city: Node3D, pos: Vector3) -> void:
	var cam := city.get_viewport().get_camera_3d() if city.is_inside_tree() else null
	_letters(city.to_local(cam.global_position) if cam else pos)
	_switch()
	var k := Vector2i(floori(pos.x/CELL),floori(pos.z/CELL))
	if pos.y > 180: k = Vector2i.MAX
	if k == center and not _cutting.is_empty():
		var next: MultiMeshInstance3D = _cutting.pop_back()
		Tiles.split(next)
		_choose(next,pos)
	if k == center:
		# 外圈的格子一帧搭一格，免得走过一条街时卡一下
		if not _queue.is_empty():
			var next: Vector2i = _queue.pop_front()
			live[next] = _build(city,next)
			if live[next]: _cast_cell(live[next],false)
		return
	# 长途行驶时回收已远离的烘焙片索引。
	if cells.size()>4096: _trim(pos)
	var jump: bool = center==Vector2i.MAX or (k-center).length_squared()>2
	center = k
	_silhouettes(city,pos,jump)
	var wanted := {}
	if k != Vector2i.MAX:
		for x in range(k.x-2,k.x+3):
			for z in range(k.y-2,k.y+3):
				wanted[Vector2i(x,z)] = true
	for c in live.keys():
		if not wanted.has(c):
			_return_trees(c)
			if live[c]: live[c].queue_free()
			live.erase(c)
	_queue.clear()
	if wanted.is_empty(): return
	_index_near(pos)
	for c: Vector2i in wanted:
		if live.has(c): continue
		if jump or maxi(absi(c.x-k.x),absi(c.y-k.y))<2: live[c] = _build(city,c)
		else: _queue.append(c)
	for root in _casters.keys(): if not is_instance_valid(root): _casters.erase(root)
	_cast()

# 身边的片换成有体块的楼。实例数据不动，只换网格，远处的片仍是方块
static func _region(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x/REGION),floori(p.z/REGION))

func _index_near(pos: Vector3) -> void:
	for mi: MultiMeshInstance3D in _regions.get(_region(pos),[]):
		if indexed.has(mi): continue
		var bounds := (mi.transform * mi.multimesh.custom_aabb).grow(270)
		if not bounds.has_point(pos): continue
		var group := String(mi.get_parent().name)
		var touched := {}
		var mm := mi.multimesh
		for i in mm.instance_count:
			var local := mm.get_instance_transform(i)
			var t := mi.transform * local
			if t.basis.x.length() < 0.01: continue
			var c := Vector2i(floori(t.origin.x/CELL),floori(t.origin.z/CELL))
			var data := mm.get_instance_custom_data(i) if group=="楼" else Color.BLACK
			var item := [group,t,data,mm,i]
			if roundi(data.r) in [2,7]: item.append_array([local,mm.get_instance_color(i)])
			cells.get_or_add(c,[]).append(item)
			touched[c] = true
		indexed[mi] = touched.keys()

func _map_regions(city: Node3D) -> void:
	for group in ["楼","树","路灯","平房"]:
		var holder := city.get_node_or_null(group)
		if not holder: continue
		for mi: MultiMeshInstance3D in holder.get_children():
			var mm := mi.multimesh
			var body: bool = group=="楼" or group=="树"
			if body:
				if group=="楼" and not _box: _box = mm.mesh
				mm.custom_aabb = mm.custom_aabb.grow(3 if group=="树" else 20)
				if group=="树":
					if not _tree: _tree = Lod.lighter(mm.mesh)
					mm.mesh = _tree
				_bodies[mi] = mm.mesh
			var box := (mi.transform*mm.custom_aabb).grow(700 if body else 270)
			var lo := _region(box.position)
			var hi := _region(box.end)
			for x in range(lo.x,hi.x+1):
				for z in range(lo.y,hi.y+1):
					_regions.get_or_add(Vector2i(x,z),[]).append(mi)

func _silhouettes(city: Node3D,pos: Vector3,now: bool) -> void:
	if _regions.is_empty(): _map_regions(city)
	_cutting.clear()
	var p := Vector3(pos.x,maxf(1.0,pos.y),pos.z)
	var current := {}
	for mi: MultiMeshInstance3D in _regions.get(_region(p),[]):
		if not _bodies.has(mi): continue
		var mm := mi.multimesh
		var box: AABB = mi.transform*mm.custom_aabb
		if not box.grow(700).has_point(p): continue
		current[mi] = true
		if not mm.has_meta("分块") and box.grow(MASS).has_point(p):
			if now: Tiles.split(mi)
			else: _cutting.append(mi)
		_choose(mi,pos)
	# 一次跨过多个区域时也要还原上一处，不能只检查新位置的候选片。
	for mi: MultiMeshInstance3D in _nearby:
		if current.has(mi): continue
		Tiles.merge(mi)
		if mi.multimesh.mesh != _bodies[mi]: mi.multimesh.mesh = _bodies[mi]
	_nearby = current

## 窗套、空调这些零件只有身边一圈才投影子：再远影子贴图一格就有十几厘米，看不出来，楼体自己的影子还在
func _cast() -> void:
	for c: Vector2i in live:
		var root: Node3D = live[c]
		if root: _cast_cell(root,maxi(absi(c.x-center.x),absi(c.y-center.y))<=1)

func _cast_cell(root: Node3D,on: bool) -> void:
	for part: Node in [root,root.get_node_or_null("树灯")]:
		if not part or part.get_meta("近景投影",true)==on: continue
		part.set_meta("近景投影",on)
		for mi in _casters.get(part,[]):
			if is_instance_valid(mi): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _choose(mi: MultiMeshInstance3D,pos: Vector3) -> void:
	var mm := mi.multimesh
	var house: bool = mi.get_parent().name=="楼"
	var p := Vector3(pos.x,maxf(1.0,pos.y),pos.z)
	var reach := MASS if house else 260.0
	var close: Mesh = _mass() if house else Lod.load_mesh("res://资源/网格/枝叶远.res")
	if mm.has_meta("分块"):
		Tiles.dress(mi,p,[[PLAIN,close],[reach,_mass_far()]] if house else [[reach,close]],_bodies[mi])
		return
	var mesh: Mesh = close if (mi.transform*mm.custom_aabb).grow(reach).has_point(p) else _bodies[mi]
	if mm.mesh != mesh: mm.mesh = mesh

# 单位方块拼的楼体，每个部件的位置由 楼房.gdshader 的 massing() 按楼的大小算
func _mass() -> Mesh:
	if not meshes.has("楼体"): meshes["楼体"] = mass_mesh(func(_part_id: int,_n: int) -> bool: return true)
	return meshes["楼体"]

func _mass_far() -> Mesh:
	if not meshes.has("楼体远"): meshes["楼体远"] = mass_mesh(func(part_id: int,_n: int) -> bool: return part_id not in [2,4,5,7])
	return meshes["楼体远"]

## keep(部件编号, 第几个) 说哪些要画；能走进去的那栋楼自己有墙，只借用屋顶和别人家的阳台
func mass_mesh(keep: Callable) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := [[Vector3.BACK,Vector3.RIGHT],[Vector3.FORWARD,Vector3.LEFT],[Vector3.RIGHT,Vector3.FORWARD],[Vector3.LEFT,Vector3.BACK],[Vector3.UP,Vector3.RIGHT],[Vector3.DOWN,Vector3.RIGHT]]
	for q in [[0,1],[1,4],[2,12],[3,3],[4,4],[5,4],[6,2],[7,1],[8,12]]:
		for n in q[1]:
			if not keep.call(q[0],n): continue
			for f in faces.size():
				if q[0]==0 and f==5 or q[0] in [3,4,7] and f==5: continue
				if q[0] in [2,6] and f==(1 if n%2==0 else 0): continue
				var normal: Vector3 = faces[f][0]
				var right: Vector3 = faces[f][1]
				var up := normal.cross(right)
				if q[0]==4 and f<4: continue  # 水箱是圆的，侧面另画
				for c: Vector2 in [Vector2(-0.5,-0.5),Vector2(0.5,0.5),Vector2(0.5,-0.5),Vector2(-0.5,-0.5),Vector2(-0.5,0.5),Vector2(0.5,0.5)]:
					if q[0]==4: c = c*0.62
					_corner(st,normal*0.5+right*c.x+up*c.y,normal,c.x+0.5,q[0],n)
			if q[0]!=4: continue
			for i in 10:
				var a := Vector2.from_angle(i*TAU/10)*0.5
				var b := Vector2.from_angle((i+1)*TAU/10)*0.5
				for c in [[a,-0.5],[a,0.5],[b,0.5],[a,-0.5],[b,0.5],[b,-0.5]]:
					_corner(st,Vector3(c[0].x,c[1],c[0].y),Vector3(c[0].x,0,c[0].y)*2,0,4,n)
				for c: Vector2 in [Vector2.ZERO,b,a]: _corner(st,Vector3(c.x,0.5 if c!=Vector2.ZERO else 0.62,c.y),Vector3.UP,0,4,n)
	st.index()
	st.set_material(load("res://资源/楼房.tres"))
	return st.commit()

func _corner(st: SurfaceTool,p: Vector3,normal: Vector3,u: float,part: int,n: int) -> void:
	st.set_normal(normal)
	st.set_color(Color(1,1,1,40/255.0))
	st.set_uv(Vector2(u,0))
	st.set_uv2(Vector2(part,n))
	st.add_vertex(p+Vector3.UP*0.5 if part==0 else p)

func _return_trees(c: Vector2i) -> void:
	for q in _hidden.get(c,[]):
		if not broken.has(q[3]): Tiles.put(q[0],q[1],q[2])
	_hidden.erase(c)

func _build(city: Node3D,c: Vector2i) -> Node3D:
	if not cells.has(c): return null
	var root := Node3D.new()
	root.position = Vector3(c.x*CELL,0,c.y*CELL)
	city.add_child(root)
	var batches := {}
	for item in cells[c]:
		var t: Transform3D = item[1]
		t.origin -= root.position
		match item[0]:
			"楼":
				root.set_meta("source",item)
				if roundi(item[2].r)==7 and city is City:
					var size := t.basis.get_scale()
					var base := t.orthonormalized().rotated_local(Vector3.UP,PI)
					base.origin += root.position+base.basis.z*size.z/2
					for place in interiors.malls(city):
						if base.origin.distance_to(Vector3(place.gx,0,place.gz))>0.4: continue
						if not root.has_meta("malls"): root.set_meta("malls",[])
						root.get_meta("malls").append({key=base.origin,item=item,i=0,center=item[1].origin,face=base,
							seed_id=floori(item[2].b*65536),w=size.x,height=size.y,depth=size.z})
						break
				_facade(batches,t,item[2],root)
			"平房": _cottage(batches,t)
	_build_props(city,c,root)
	hang(root,batches)
	_shade(root)
	interiors.revision += 1
	return root

# 清理路口只换这一格的树灯和它们的碰撞，保留楼体、店铺和其他格子的近景。
func rebuild_props(city: Node3D,c: Vector2i) -> void:
	var root: Node3D = live.get(c)
	if not root: return
	var old := root.get_node_or_null("树灯")
	if old:
		root.remove_child(old)
		old.queue_free()
	_build_props(city,c,root)

func _build_props(city: Node3D,c: Vector2i,root: Node3D) -> void:
	var props := Node3D.new()
	props.name = "树灯"
	root.add_child(props)
	var batches := {}
	var solid := DisplayServer.get_name()!="headless"
	var tree_count := 0
	for item in cells[c]:
		var t: Transform3D = item[1]
		t.origin -= root.position
		match item[0]:
			"路灯":
				if broken.has(item[1].origin): continue
				var slot: int = batches.get("灯座",[]).size()
				var flag := -1
				if not meshes.has("灯座"): meshes["灯座"] = _lamp()
				batches.get_or_add("灯座",[]).append(t)
				if absi(hash(item[1].origin.snapped(Vector3.ONE*0.1)))%2:
					flag = batches.get("道旗",[]).size()
					_part(batches,t.orthonormalized(),"道旗",Vector3.ZERO)
				if solid: Props.block(props,"路灯",t,_break_lamp.bind(props,item,slot,flag))
			"树":
				# 每棵树有五个节点，直接给出序号，省去逐个试同名后缀。
				if broken.has(item[1].origin): continue
				if solid:
					tree_count += 1
					Trees.plant(props,t,0.0,str(tree_count) if tree_count>1 else "",_break_tree.bind(item[1].origin))
				var pit: Array = city.travel.curb(item[1].origin) if city is City and city.travel else []
				if pit: _part(batches,Transform3D(Basis(Vector3.UP,pit[1]),Vector3(t.origin.x,pit[0],t.origin.z)),"树池",Vector3.ZERO)
				var mm: MultiMesh = item[3]
				var was := mm.get_instance_transform(item[4])
				_hidden.get_or_add(c,[]).append([mm,item[4],was,item[1].origin])
				Tiles.put(mm,item[4],Transform3D(Basis.from_scale(Vector3.ONE*HIDDEN),was.origin+Vector3.DOWN*50))
	hang(props,batches)

func _break_tree(at: Vector3) -> void:
	broken[at] = true

func _remove_instance(root: Node3D,key: String,slot: int) -> Mesh:
	var mm: MultiMesh = root.get_node(key).multimesh
	mm.set_instance_transform(slot,Transform3D(Basis.from_scale(Vector3.ONE*HIDDEN),Vector3.DOWN*50))
	return mm.mesh

func _break_lamp(root: Node3D,item: Array,slot: int,flag: int) -> Mesh:
	broken[item[1].origin] = true
	var mm: MultiMesh = item[3]
	var t := mm.get_instance_transform(item[4])
	Tiles.put(mm,item[4],Transform3D(Basis.from_scale(Vector3.ONE*HIDDEN),t.origin+Vector3.DOWN*50))
	_remove_instance(root,"灯座",slot)
	if flag>=0: _remove_instance(root,"道旗",flag)
	return mm.mesh

func _break_display(root: Node3D,key: String,slot: int,spot: Vector3) -> Mesh:
	broken[spot] = true
	return _remove_instance(root,key,slot)

## 攒好的零件一种一批挂上去。招牌这类每家底色不同的，颜色记在 root 的 tints 里，顺序和位置对得上
func hang(root: Node3D,batches: Dictionary) -> void:
	var tints: Dictionary = root.get_meta("tints",{})
	for key in batches:
		var list: Array = batches[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = tints.has(key)
		mm.mesh = meshes[key]
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i,list[i])
			if tints.has(key): mm.set_instance_custom_data(i,tints[key][i])
		var mi := MultiMeshInstance3D.new()
		if SMALL.has(key):
			mi.visibility_range_end = SMALL[key]
			mi.visibility_range_end_margin = 8
		elif key.begins_with("窗") or key in FACES:
			mi.visibility_range_end = SEEN
			mi.visibility_range_end_margin = 8
		if key in FLAT or Signs.owns(key) and not key.begins_with("侧挂"): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.name = key
		mi.multimesh = mm
		root.add_child(mi)
		if mi.cast_shadow: _casters.get_or_add(root,[]).append(mi)

func _sign(groups: Dictionary,root: Node3D,t: Transform3D,key: String,tint: Color) -> void:
	if not root.has_meta("tints"): root.set_meta("tints",{})
	root.get_meta("tints").get_or_add(key,[]).append(tint)
	_part(groups,t,key,Vector3.ZERO)

func _lamp() -> Mesh:
	var s := Shaper.new()
	var dark := Color("334352")
	s.lathe(Vector3.ZERO,[[0.27,0],[0.27,0.15],[0.19,0.2],[0.16,0.86],[0.12,0.98]],12,Shaper.METAL,dark)
	for h in [0.21,0.82,1.03,8.62]:
		s.tube(Vector3.UP*h,Vector3.UP*(h+0.055),0.19 if h<1 else 0.125,0.19 if h<1 else 0.125,10,Shaper.METAL,Shaper.C.alu,true)
	s.tube(Vector3.UP*8.14,Vector3(0,9.46,-1.8),0.043,0.035,6,Shaper.METAL,dark)
	# 灯头：弧面壳、散热片、底下一块出光板；靠人行道一侧还有一盏矮的
	s.box(-0.2,9.5,-3.05,0.2,9.58,-1.97,Shaper.GLOSS,dark)
	s.box(-0.26,9.56,-3.13,0.26,9.62,-2.05,Shaper.GLOSS,dark)
	for i in 5: s.box(-0.2,9.62,-2.95+i*0.17,0.2,9.67,-2.91+i*0.17,Shaper.METAL,dark)
	s.box(-0.16,9.485,-2.98,0.16,9.5,-2.3,Shaper.GLOSS,Color("f4ecd2"))
	s.tube(Vector3(0,5.6,0),Vector3(0,5.95,0.95),0.03,0.025,6,Shaper.METAL,dark)
	s.box(-0.14,5.9,0.8,0.14,5.97,1.35,Shaper.GLOSS,dark)
	s.box(-0.1,5.888,0.86,0.1,5.9,1.3,Shaper.GLOSS,Color("f4ecd2"))
	s.box(-0.1,0.45,-0.18,0.1,0.8,-0.14,Shaper.METAL,Color("4a5b6b"))   # 检修门
	for h: float in [0.5,0.75]: s.tube(Vector3(0.07,h,-0.18),Vector3(0.07,h,-0.19),0.012,0.012,6,Shaper.CHROME,Shaper.C.alu,true)
	for i in 4:  # 底座螺栓
		var bolt := Vector3(0.23,0,0).rotated(Vector3.UP,PI/4+i*PI/2)
		s.tube(bolt+Vector3.UP*0.15,bolt+Vector3.UP*0.19,0.022,0.022,6,Shaper.METAL,Shaper.C.steel,true)
	return s.mesh()

func _part(groups: Dictionary,t: Transform3D,key: String,p: Vector3,size := Vector3.ONE) -> void:
	if not meshes.has(key): meshes[key] = _model(key)
	groups.get_or_add(key,[]).append(t*Transform3D(Basis.from_scale(size),p))

# 零件按标准尺寸画，这里拉伸到实际的宽高
func _fit(groups: Dictionary,t: Transform3D,key: String,p: Vector3,w: float,h: float) -> void:
	var nominal: Vector2 = Parts.SIZE["铺面" if key.begins_with("铺面") or key.begins_with("开铺") or key=="实墙" else key]
	_part(groups,t,key,p,Vector3(w/nominal.x,h/nominal.y,1))

func _dice(a: int,b: int) -> float:
	return (hash(Vector2i(a,b))&0xffff)/65536.0

## flush 里的开间（从 -X 那头数）不挑封阳台、不装防盗网和假单元门：真能住人的几间窗外不能挡着
func _facade(groups: Dictionary,t: Transform3D,data: Color,root: Node3D = null,flush: Array = []) -> void:
	# 与楼房.gdshader 的开间、层高及封阳台序号同步。局部 +Z 朝外。
	var kind := roundi(data.r)
	if kind==7:
		_mall(groups,t,data,root)
		return
	if kind not in [0,1,2,6] or data.g<1: return
	var clinic := kind==6 and root and _is_hospital(root,t)
	var size := t.basis.get_scale()
	var fh := data.g
	var floors := floori(size.y/fh+0.01)
	var pitch: float = [3.4,1.6,4.2,0,0,0,3.9][kind]
	var seed_id := floori(data.b*65536)
	# 单元门和大堂：没走近时挂一扇做样子的，走近换成真门，这里就空出来
	var spot := Vector2(root.position.x+t.origin.x,root.position.z+t.origin.z) if root else Vector2.INF
	var real: Dictionary = {}
	for at: Vector2 in opened: if at.distance_to(spot)<0.3: real = opened[at]
	var doors: Array[int] = []
	if kind==0 and t.origin.y<1 and Folk.home_kind(size): doors = Folk.units(size,data.b)
	var hall := []
	var crown := _crowned(spot) if kind==2 and t.origin.y<1 and root else Vector3.ZERO
	if crown: hall = Folk.lobby(size)
	var stall := {}   # 被菜市场占去的几间：不挂铺面和店招，由 小区.gd 的 _market() 搭门脸
	if kind==2 and t.origin.y<1 and root and hall.is_empty() and root.get_parent() is City:
		stall = (root.get_parent() as City).estates.markets.get(Bazaar.key(spot),{})
	var modern := kind==0 and size.y>25 and seed_id%3!=0   # 高层三分之二是细框、飘窗、空调机位，其余照旧是欧式窗套
	var turn := floori(data.b*7)
	for side in 4:
		var width := size.x if side%2==0 else size.z
		var depth := size.z if side%2==0 else size.x
		var basis := t.basis.orthonormalized().rotated(Vector3.UP,side*PI/2)
		var face := Transform3D(basis,t.origin+basis.z*depth*0.5)
		var cols := maxi(1,floori(width/pitch+0.001))
		var w := width/cols
		if kind==1:
			_part(groups,face,"金属",Vector3(0,size.y+1.5,-0.1),Vector3(width+0.1,0.12,0.36))
			# 三种幕墙：0 竖向明框 1 每层横遮阳板 2 三格两层一个深框。楼房.gdshader 里远处画的线照这个来
			var style := floori(data.b*97)%3
			for i in cols+1:
				var major := (cols-i if side in [1,2] else i)%3==0
				if major and style==0: _part(groups,face,"金属亮",Vector3(i*w-width/2,size.y/2,0.06),Vector3(0.16,size.y,0.46))
				elif major and style==2: _part(groups,face,"金属亮",Vector3(i*w-width/2,size.y/2,0.2),Vector3(0.42,size.y,0.56))
				else: _part(groups,face,"金属",Vector3(i*w-width/2,size.y/2,0.06),Vector3(0.07,size.y,0.12))
			if style==1: for i in range(1,floors): _part(groups,face,"遮阳板",Vector3(0,i*fh,0),Vector3(width+0.5,1,1))
			if style==2: for i in range(0,floors,2): _part(groups,face,"金属亮",Vector3(0,i*fh+0.2,0.19),Vector3(width,0.4,0.52))
			for i in cols: for f in mini(floors,16): if _dice(seed_id+side*53+i,f+700)<0.035: _fit(groups,face,"开启扇",Vector3((i+0.5)*w-width/2,f*fh,0),w,fh)
			if side%2==0 and root and root.get_parent() is City:   # 楼顶前后各一排楼名，立在压顶的框上，后头两道横杆、几根撑子
				for b in Folk.around(root.get_parent() as City,spot,2.0,"towers"):
					var words := Folk.tower_name(root.get_parent() as City,b)
					var tall := minf(4.6,width*0.6/words.length())
					var sign := Parts.letters(words,tall,Color("e0301f"))
					for l: Label3D in sign.get_children(): l.outline_size = 16   # 隔着一百来米看，笔画要粗
					sign.transform = face*Transform3D(Basis.IDENTITY,Vector3(0,size.y+3.0+tall*0.55,0.45))
					root.add_child(sign)
					var span := tall*words.length()*1.02
					_part(groups,face,"金属",Vector3(0,size.y+2.95,0.3),Vector3(span,0.14,0.2))
					for i in words.length(): _part(groups,face,"金属",Vector3(-span/2+(i+0.5)*span/words.length(),size.y+2.6+tall*0.3,-0.1),Vector3(0.12,tall*0.6,0.12))
			if side==0: _part(groups,face,"擦窗机",Vector3(width*0.2,size.y,-0.6))
			for i in floors:  # 层间板上下两道扣盖，中间让给着色器里的彩釉玻璃
				_part(groups,face,"金属",Vector3(0,(i+0.985)*fh,0.05),Vector3(width,0.09,0.12))
				_part(groups,face,"金属",Vector3(0,(i+0.24)*fh,0.04),Vector3(width,0.06,0.09))
			# 转角包铝板，顶上一圈高出屋面的框
			for x: float in [-width/2,width/2]: _part(groups,face,"金属亮",Vector3(x,size.y/2+1.2,0.0),Vector3(0.7,size.y+2.4,0.62))
			_part(groups,face,"金属亮",Vector3(0,size.y+2.3,0.12),Vector3(width+0.7,0.35,0.7))
			for i in range(3,cols,6): _part(groups,face,"金属亮",Vector3(i*w-width/2,size.y+1.1,0.1),Vector3(0.16,2.4,0.4))
			continue
		_part(groups,face,"檐口",Vector3(0,size.y,0),Vector3(width+0.5,1,1))
		if kind==0 and size.y<=25:  # 板楼：转角石一块长一块短地码到檐口，一层顶上一道厚线脚
			for x: float in [-width/2,width/2]:
				for i in floors: _part(groups,face,"转角石左" if x<0 else "转角石右",Vector3(x,i*fh,0),Vector3(1,fh/2.9,1))
			_part(groups,face,"檐口",Vector3(0,fh*0.99,0),Vector3(width+0.3,0.36,0.9))
		if kind==0 and size.y>25:  # 高层：石材裙房的壁柱、收头线脚，顶上两层再压一道
			for i in cols+1: if (i%3==0 or i==cols) and not (modern and side%2==0 and i>0 and i<cols): _part(groups,face,"石柱脚",Vector3(clampf(i*w-width/2,-width/2+0.28,width/2-0.28),0,0),Vector3(1,fh*3,1))
			_part(groups,face,"檐口",Vector3(0,fh*3+0.1,0),Vector3(width+0.5,0.62,1.2))
			_part(groups,face,"压顶",Vector3(0,(floors-2)*fh,0.06),Vector3(width+0.4,0.22,0.4))
		if kind==2:
			var made: bool = root and root.has_meta("source") and t.origin.y<1
			var uses := _uses(root,t,side,cols,w,hall,seed_id,stall) if made else []
			var dressed := _dress(seed_id,cols,turn,uses) if made and side==2 else []
			for i in cols:
				if side==2 and hall and i>=hall[0] and i<hall[0]+hall[1]: continue
				if side==2 and stall and i>=stall.first and i<stall.first+stall.span: continue
				var x := (i+0.5)*w-width/2
				if made and uses[i]==TIGHT: continue
				if made and uses[i]==WALL: _fit(groups,face,"实墙",Vector3(x,0,0),w,fh)
				else: _fit(groups,face,("开铺%d" if made else "铺面%d")%_front(seed_id,side,i,dressed),Vector3(x,0,0),w,fh)
			if made or side==2 and root and t.origin.y<1: _names(groups,root,face,side,cols,w,fh,seed_id,turn,hall if hall else ([stall.first,stall.span] if stall else []),uses,dressed)
			if side==2 and stall and root.has_meta("source"):
				if not root.has_meta("markets"): root.set_meta("markets",[])
				var item: Array = root.get_meta("source")
				var base := Transform3D(face.basis,face.origin+root.position)
				var middle: float = (stall.first+stall.span/2.0)*w-width/2
				root.get_meta("markets").append({key=base.origin+Vector3.UP,cell=root,item=item,center=item[1].origin,base=base,
					face=base.translated_local(Vector3(middle,0,0)),side=2,i=stall.first,id=2000+stall.first,from=stall.first*w,w=stall.span*w,fh=fh,
					plan=_plan(size,2,middle,stall.span*w,Bazaar.DEEP),lid=3.2,depth=Bazaar.DEEP,seed_id=seed_id,place=stall,near=true,title=stall.n,layout=-1})
			if side==2 and hall:
				if not meshes.has("大堂"): meshes["大堂"] = preload("res://脚本/写字楼.gd").portal()
				if real.is_empty(): _part(groups,face,"大堂",Vector3.ZERO,Vector3(hall[1]*w/10.0,1,1))
				var city := root.get_parent() as City
				if city:
					for b in Folk.around(city,spot,2.0,"towers"): _word(root,face,Folk.tower_name(city,b),Vector3(0,fh*0.825,0.33),0.0125,140,Color("ffe9b8"))
			for i in range(1,cols):  # 楼上开间之间的扁柱和柱头
				_part(groups,face,"壁柱",Vector3(i*w-width/2,fh+0.12,0),Vector3(1,size.y-fh-0.9,1))
				_part(groups,face,"柱头",Vector3(i*w-width/2,size.y-0.92,0))
		elif side%2==0:
			for x: float in [-width/2+0.18,width/2-0.18]:
				_part(groups,face,"水管",Vector3(x,0.1,0),Vector3(1,size.y-0.6,1))
				for i in mini(floors,9): _part(groups,face,"管箍",Vector3(x,(i+0.6)*fh,0))
		for i in floori(width/4.0): _part(groups,face,"避雷带",Vector3((i+0.5)*width/floori(width/4.0)-width/2,size.y,0),Vector3(width/floori(width/4.0)/4.0,1,1))
		if kind in [0,6] and t.origin.y<1:
			_part(groups,face,"散水",Vector3.ZERO,Vector3(width+(2.3 if side%2==0 else 0.0),1,1))
		if kind==0 and side==2 and size.y<=25 and t.origin.y<1:  # 老小区后加的燃气管：二楼窗台下一根横管，隔一个开间上一根立管
			_part(groups,face,"燃气横管",Vector3(0,fh+0.24,0),Vector3(width-0.8,1,1))
			for i in range(1,cols):
				if posmod(cols-1-i+turn,3)==0 or i%2==0: continue  # 让开封阳台
				var x := i*w-width/2+0.28
				_part(groups,face,"燃气立管",Vector3(x,fh+0.24,0),Vector3(1,(floors-1)*fh-0.9,1))
				for f in range(1,floors): _part(groups,face,"燃气支管",Vector3(x,(f+0.18)*fh+0.1,0))
		for i in floors:
			if kind==0 and i==1 or modern: continue
			if not clinic and (i==1 or i==floors-1): _part(groups,face,"腰线",Vector3(0,i*fh,0),Vector3(width+0.28,0.21,0.28))
		for i in cols:
			var x := (i+0.5)*w-width/2
			var index := cols-1-i if side==2 else i  # 背面从另一头数，和着色器对上
			var balcony := kind==0 and side%2==0 and (index+floori(data.b*7))%3==0
			var plain := index in flush and side%2==0
			if side==0 and real.has("mine") and index in real.mine: plain = true
			var middle := floori((cols-3)*0.5)
			var wing := kind==6 and side%2==0 and floors>=3 and cols>=8 and index>=middle and index<middle+3
			for f in floors:
				if kind==2 and f==0: continue
				var y := f*fh
				var luck := _dice(seed_id+side*97+i,f)
				if balcony:
					if plain: _fit(groups,face,"大窗",Vector3(x,y+fh*0.62,0),w*0.94,fh*0.56)
					elif f==0 or floors<3: _fit(groups,face,"底层大窗",Vector3(x,y+fh*0.62,0),w*0.94,fh*0.56)
					else:
						_fit(groups,face,"阳台现代" if modern else "阳台" if f<8 else "阳台简",Vector3(x,y,0),w,fh)
						if luck<0.16 and f<8: _part(groups,face,"晾衣",Vector3(x,y+0.86,Parts.BAY+0.05))
						elif luck<0.36 and f<8:
							# 花槽与晾衣架错开，托架固定在窗台下的实墙上。
							var shift := w*(luck-0.26)*1.9
							var span := 0.58+0.52*_dice(seed_id+side*97+i,f+930)
							_part(groups,face,"阳台花槽",Vector3(x+shift,y+fh*0.30,Parts.BAY),Vector3(span,1,1))
					continue
				if kind==0 and side==2 and f==0 and not plain and index in doors:
					if real.get("col",-1)!=index: _part(groups,face,"单元门",Vector3(x,0,0))
					continue
				var out := 1.4 if wing and f>0 else 0.0
				var at := Vector3(x,y+fh*0.54,out)
				if kind==0 and side%2==1:
					_fit(groups,face,"窗窄",Vector3((i+0.48)*w-width/2 if width==size.z else x,at.y,0),w*0.28,fh*0.52)
					continue
				if clinic:
					# 真门脸自带玻璃和门框，首层相交的整扇带窗要让开。
					if f==0 and side==2 and real.has("ward") and absf(x)-w*.5<real.facade_half-.001: continue
					_fit(groups,face,"带窗",at,w,fh)
					continue
				if modern:
					# 挨着阳台的一列做飘窗，机位跟着窗一层层对齐
					if f>0 and not plain and posmod(index+turn,3)==1: _fit(groups,face,"飘窗",at,w*0.6,fh*0.52)
					else: _fit(groups,face,"窗现代" if f<8 else "窗现简",at,w*0.6,fh*0.52)
					if f>0: _part(groups,face,"空调位",Vector3(x+w*0.44,y+fh*0.24,0))
					elif not plain and luck<0.6: _fit(groups,face,"防盗网",at,w*0.6,fh*0.52)
					continue
				_fit(groups,face,"窗" if f<8 else "窗简",at,w*0.6,fh*0.52)
				if kind==0 and f<9 and f<floors-1 and luck>0.3 and luck<0.42: _fit(groups,face,"遮雨棚",at,w*0.6,fh*0.52)
				if kind==0 and f in range(1,7) and luck>0.88: _part(groups,face,"花架",at)
				if kind==0 and f<4 and not plain and luck<(0.75 if f==0 else 0.3): _fit(groups,face,"防盗网",at,w*0.6,fh*0.52)
				if kind==0 and f<12 and luck>0.45: _part(groups,face,"空调",Vector3(x+w*0.44,y+fh*0.24,0))
	_roof(groups,t.orthonormalized(),size,kind,floors,seed_id,crown)

# 裙楼上头的写字楼多大，没有就是零
func _crowned(p: Vector2) -> Vector3:
	for e in cells.get(Vector2i((p/CELL).floor()),[]):
		if e[0]=="楼" and roundi(e[2].r)==1 and e[1].origin.y>1 and Folk.flat(e[1].origin).distance_to(p)<0.3: return e[1].basis.get_scale()
	return Vector3.ZERO

## 商铺裙楼屋顶上的机房（3）、水箱（4）占哪块地，俯视，和 楼房.gdshader 的 massing() 一样
static func roof_plot(part: int,n: int,size: Vector3) -> Rect2:
	var c := Vector2((n-1.5)*size.x*0.24+2.6,size.z*0.2)
	var e := Vector2(1.5,1.5)
	if part==3:
		c = [Vector2(-0.3,-0.15),Vector2(0.1,0.12),Vector2(0.32,0.12)][n]*Vector2(size.x,size.z)
		e = [Vector2(4,minf(5,size.z*0.5)),Vector2(2.6,1.8),Vector2(5,0.9)][n]
	return Rect2(c-e/2,e)

# 是不是医院里的楼：大门在 90 米内，而且这栋楼在医院那块地里
func _is_hospital(root: Node3D,t: Transform3D) -> bool:
	var city := root.get_parent() as City
	if not city: return root.has_meta("医院")  # 展台上看模型时用
	var p := Vector2(root.position.x+t.origin.x,root.position.z+t.origin.z)
	var q: Dictionary = city.estates.nearest(p,["医院"],160.0)[1]
	return not q.is_empty() and Geometry2D.is_point_in_polygon(p,q.poly)

# 每处配套只登记到可能受影响的格子。按 THEMES 的优先级排，仍按每面墙的实际位置判距离。
var _themes := {}
var _pools := {}
var _layouts := {}

func index_themes(city: City) -> void:
	_themes.clear()
	for i in THEMES.size():
		var radius: float = THEMES[i][1]
		for place: Dictionary in city.places:
			if place.k not in THEMES[i][0]: continue
			var p := city.estates.at(place)
			var lo := Vector2i(((p-Vector2.ONE*radius)/CELL).floor())
			var hi := Vector2i(((p+Vector2.ONE*radius)/CELL).floor())
			for x in range(lo.x,hi.x+1):
				for z in range(lo.y,hi.y+1):
					_themes.get_or_add(Vector2i(x,z),[]).append([i,p])

func _theme(here: Vector3) -> int:
	var p := Vector2(here.x,here.z)
	for q: Array in _themes.get(_cell_of(here),[]):
		if p.distance_to(q[1])<THEMES[q[0]][1]: return q[0]
	return -1

func _name_pools(theme: int) -> Array:
	if _pools.has(theme): return _pools[theme]
	var names: Array = NAMES if theme<0 else THEMES[theme][2]+NAMES.slice(0,8)
	var pools := [[],[],[]]
	for title: String in names: pools[_trade(title)].append(title)
	for i in pools.size():
		if pools[i].is_empty(): pools[i] = names
	_pools[theme] = pools
	return pools

func _shop_title(pools: Array,index: int,turn: int,seed_id: int,i: int,side: int,dressed: Array) -> String:
	if dressed and dressed[0]==i: return dressed[1]
	var pool: Array = pools[(index+turn)%3]
	return pool[(seed_id+i/3+[5,2,0,7][side])%pool.size()]

## 按楼的距离下界查找。只给可能命中的楼核对门口净空，不生成街景或移动玩家。
func find_shops(city: City,from: Vector2,word: String,limit := 5) -> Array:
	if _regions.is_empty(): _map_regions(city)
	var blocks := []
	for mi: MultiMeshInstance3D in city.get_node("楼").get_children():
		var box: AABB = mi.transform*mi.multimesh.custom_aabb
		var gap := (from-from.clamp(Folk.flat(box.position),Folk.flat(box.end))).length()
		blocks.append([gap,mi])
	blocks.sort_custom(func(a,b): return a[0]<b[0])
	var hits := []
	var probe := Node3D.new()
	city.add_child(probe)
	var eligible := {}
	for theme in range(-1,THEMES.size()):
		for pool in _name_pools(theme):
			if pool.any(func(title): return word in title): eligible[theme] = true
	# 老字号覆盖普通店招，所有街区都可能有。
	if Street.SHOPS.any(func(title): return word in title):
		eligible.clear()
	elif eligible.is_empty():
		probe.free()
		return hits
	for block in blocks:
		if hits.size()==limit and block[0]>hits[-1].distance+2: break
		var mi: MultiMeshInstance3D = block[1]
		var mm := mi.multimesh
		var buildings := []
		for i in mm.instance_count:
			var data := mm.get_instance_custom_data(i)
			if roundi(data.r)!=2 or data.g<1: continue
			var t := mi.transform*mm.get_instance_transform(i)
			if t.origin.y>=1 or t.basis.x.length()<0.01: continue
			buildings.append([t,data])
		# 进入写字楼后原来的楼体实例已隐藏。
		for q in opened.values():
			for e in q.entries:
				if e[3]==mm and roundi(e[2].r)==2: buildings.append([e[1],e[2]])
		buildings.sort_custom(func(a,b): return Folk.flat(a[0].origin).distance_squared_to(from)<Folk.flat(b[0].origin).distance_squared_to(from))
		for building in buildings:
			var t: Transform3D = building[0]
			var size := t.basis.get_scale()
			var at := Folk.flat(t.origin)
			if hits.size()==limit and at.distance_to(from)>hits[-1].distance+size.length()/2+2: continue
			var data: Color = building[1]
			var seed_id := floori(data.b*65536)
			var turn := floori(data.b*7)
			for side in 4:
				var width := size.x if side%2==0 else size.z
				var depth := size.z if side%2==0 else size.x
				var basis := t.basis.orthonormalized().rotated(Vector3.UP,side*PI/2)
				var face := Transform3D(basis,t.origin+basis.z*depth*0.5)
				var theme := _theme(face.origin)
				if eligible and not eligible.has(theme): continue
				var cols := maxi(1,floori(width/4.2+0.001))
				var w := width/cols
				var pools := _name_pools(theme)
				_index_near(t.origin)
				var hall := Folk.lobby(size) if _crowned(at) else []
				var stall: Dictionary = {} if hall else city.estates.markets.get(Bazaar.key(at),{})
				var uses := _uses(probe,t,side,cols,w,hall,seed_id,stall)
				var dressed := _dress(seed_id,cols,turn,uses) if side==2 else []
				for i in cols:
					if uses[i]!=OPEN or (side==2 and hall and i>=hall[0] and i<hall[0]+hall[1]): continue
					var index := cols-1-i if side in [1,2] else i
					var title := _shop_title(pools,index,turn,seed_id,i,side,dressed)
					if word not in title: continue
					var door: float = Parts.DOORS[_front(seed_id,side,i,dressed)]*w/4.2
					var point := Folk.flat(face*Vector3((i+0.5)*w-width/2+door,0,1.0))
					var distance := from.distance_to(point)
					if hits.size()==limit and distance>=hits[-1].distance: continue
					hits.append({title=title,point=point,distance=distance})
					hits.sort_custom(func(a,b): return a.distance<b.distance)
					if hits.size()>limit: hits.pop_back()
	_beside.clear()
	probe.free()
	return hits

# 店招（样式见 招牌.gd）、墙上侧挂的牌子、门口摆的东西。只有近处看得清，远了不画
## side 是哪一面，2 临街；四面的店一样能进，侧挂的牌子和门口的摊子只有临街那面有
func _names(groups: Dictionary,root: Node3D,face: Transform3D,side: int,cols: int,w: float,fh: float,seed_id: int,seed_turn: int,hall := [],uses := [],dressed := []) -> void:
	var pools := _name_pools(_theme(root.position+face.origin) if root.get_parent() is City else -1)
	var body := Props.Breakable.new()
	body.name = "门口摆设"
	for i in cols:
		if side==2 and hall and i>=hall[0] and i<hall[0]+hall[1]: continue
		if uses and uses[i]!=OPEN: continue
		# 着色器按 x、z 的正方向数开间，从面里看，有两面是反的
		var index := cols-1-i if side in [1,2] else i
		var special: bool = dressed and dressed[0]==i
		# 玻璃后面的陈设三种轮着来（着色器里同一个算法），店名从对得上的那一类里挑
		var title := _shop_title(pools,index,seed_turn,seed_id,i,side,dressed)
		var x := (i+0.5)*w-w*cols/2
		var look := Signs.design(title,seed_id)
		var tint := Color(look.board,((seed_id*73+index*397)%1009)/1009.0)  # 几点亮灯跟着这家店几点开门
		var tall := fh*0.27
		var board := face*Transform3D(Basis.IDENTITY,Vector3(x,fh*0.69,0.28))
		_sign(groups,root,board*Transform3D(Basis.from_scale(Vector3(w/Signs.W,tall/Signs.H,1)),Vector3.ZERO),Signs.key(look,title),tint)
		var here := root.position+board.origin
		var later := root.has_meta("source") and _letter_eye.is_finite() and _letter_eye.distance_squared_to(here)>LETTER_RANGE*LETTER_RANGE
		var spot := signs.letter(null if later else root,board,title,look,w,tall)
		var words: Array = spot[2]
		if spot[1]>0: _sign(groups,root,board*Transform3D(Basis.from_scale(Vector3.ONE*spot[1]),spot[0]),"图标·"+look.icon,tint)
		var blade = null
		if side==2 and i%2==seed_id%2:
			var hook := face*Transform3D(Basis.IDENTITY,Vector3(x+w*0.5,fh*1.32,0))
			var kind := Signs.blade(look)
			_sign(groups,root,hook,"侧挂·"+kind,tint)
			if later: blade = hook
			else: words.append_array(signs.blade_text(root,hook,title,look))
			if kind=="圆牌": for k: float in [-1,1]: _sign(groups,root,hook*Transform3D(Basis(Vector3.UP,k*PI/2),Vector3(k*0.055,0,0.54)),"图标·"+look.icon,tint)
		if not root.has_meta("lettering"): root.set_meta("lettering",[])
		if later:
			if not root.has_meta("待写店名"): root.set_meta("待写店名",[])
			root.get_meta("待写店名").append({at=here,board=board,title=title,look=look,w=w,tall=tall,blade=blade,seed_id=seed_id,index=index})
		else: root.get_meta("lettering").append([words,seed_id,index,false])
		var front := _front(seed_id,side,i,dressed)
		var door: float = Parts.DOORS[front]
		if root.has_meta("source"):
			var item: Array = root.get_meta("source")
			var base := Transform3D(face.basis,face.origin+root.position)
			var frame := base.translated_local(Vector3(x,0,0))
			var slot: int = groups.get("门扇",[]).size()
			_part(groups,face,"门扇",Vector3(x+door*w/4.2,0,0),Vector3(w/4.2,fh/3.6,1))
			if not root.has_meta("bays"): root.set_meta("bays",[])
			if not _layouts.has(title): _layouts[title] = interiors.layout(title)
			root.get_meta("bays").append({key=frame.origin,cell=root,slot=slot,frame=groups["门扇"][slot],item=item,center=item[1].origin,base=base,face=frame,
				title=title,w=w,fh=fh,i=i,side=side,id=side*1000+i,plan=_plan(item[1].basis.get_scale(),side,x,w),index=index,seed_id=seed_id,front=front,door=door*w/4.2,
				layout=_layouts[title],variant=(seed_id+i)%2,near=false})
		if special:
			_showcase(groups,face,body,x,w,title,seed_id,root)
			continue
		var kind := _display(title) if side==2 else ""
		if kind.is_empty(): continue
		# 摆在没有门的那一侧
		var at := Vector3(x+(1.45 if door<=0 else -1.45)*w/4.2,0,0.2)
		if kind=="转灯": at = Vector3(x-w*0.5+0.02,0,0.18)
		_display_prop(groups,root,body,face.translated_local(at),kind)
	if body.get_child_count() or not body.get_shape_owners().is_empty(): root.add_child(body)
	else: body.free()

const EATING := ["拉面","面馆","羊杂","火锅","烤肉","奶茶","咖啡","莜面","炒菜","包子","熟食","快餐","粥铺","汉堡","饭桌"]
const SERVICE := ["美发","美甲","洗衣","维修","打印","窗帘","装","服饰","鞋","托管","琴行","宾馆","校服","手机","眼镜","珠宝","康复","陪护","宠物"]
## 0 卖货 1 吃饭 2 服装和手艺
static func _trade(title: String) -> int:
	for word: String in EATING: if word in title: return 1
	for word: String in SERVICE: if word in title: return 2
	return 0

static func _display(title: String) -> String:
	for q in DISPLAY:
		for word: String in q[1]: if word in title: return q[0]
	return ""

const OPEN := 0    # 能开店
const WALL := 1    # 门前走不开人，或者进深撞上写字楼的大堂、菜市场：砌成实墙，不装样子
const TIGHT := 2   # 贴着隔壁那栋楼，看不见，不画
const ROOM := 8.0  # 店多深，和 沿街陈设.gd 一致

## 一间店在楼里占的地方，俯视，原点是楼的正中
static func _plan(size: Vector3,side: int,x: float,w: float,room := ROOM) -> Rect2:
	var turn := Basis(Vector3.UP,side*PI/2)
	var deep := (size.z if side%2==0 else size.x)/2
	var a := turn*Vector3(x-w/2,0,deep-room)
	var b := turn*Vector3(x+w/2,0,deep)
	return Rect2(Vector2(a.x,a.z),Vector2(b.x-a.x,b.z-a.z)).abs()

static func _bounds(q: PackedVector2Array) -> Rect2:
	var r := Rect2(q[0],Vector2.ZERO)
	for p in q: r = r.expand(p)
	return r

var _beside := []   # 上一栋问过的楼：[正中, 结果]。四面挨着问，只查一次

## 一栋楼边上挡路的东西，俯视的轮廓和外框：别的楼、围墙、门柱、树、路灯
func _around(root: Node3D,home: Transform3D,size: Vector3) -> Array:
	var city := root.get_parent() as City
	if not city: return []
	if _beside and _beside[0]==home.origin and _beside[2]==root: return _beside[1]
	var out := []
	for q: PackedFloat32Array in city.neighbours(home,size):
		var line := PackedVector2Array()
		for v: Vector2 in [Vector2(-q[2],-q[3]),Vector2(q[2],-q[3]),Vector2(q[2],q[3]),Vector2(-q[2],q[3])]: line.append(v.rotated(-q[4])+Vector2(q[0],q[1]))
		out.append([line,_bounds(line)])
	var c := _cell_of(home.origin)
	var far := Vector2(size.x,size.z).length()/2+3
	for u in range(-1,2):
		for v in range(-1,2):
			for e in cells.get(c+Vector2i(u,v),[]):
				if e[0]!="树" and e[0]!="路灯": continue
				var p := Vector2(e[1].origin.x,e[1].origin.z)
				if p.distance_to(Vector2(home.origin.x,home.origin.z))>far: continue
				out.append([PackedVector2Array([p+Vector2(-0.3,-0.3),p+Vector2(0.3,-0.3),p+Vector2(0.3,0.3),p+Vector2(-0.3,0.3)]),Rect2(p-Vector2(0.3,0.3),Vector2(0.6,0.6))])
	_beside = [home.origin,out,root]
	return out

## 一面墙上每个开间拿来做什么
func _uses(root: Node3D,t: Transform3D,side: int,cols: int,w: float,hall: Array,seed_id: int,stall := {}) -> Array:
	var size := t.basis.get_scale()
	var home := t.orthonormalized()
	home.origin += root.position
	var outlines: Array = _around(root,home,size) if side!=2 else []
	var core: Array = interiors.lobby(size,hall[1]*hall[2]) if hall else []
	if stall: core = [_plan(size,2,(stall.first+stall.span/2.0)*stall.unit-size.x/2,stall.wide,Bazaar.DEEP)]   # 菜市场一直通到后墙
	var turn := Basis(Vector3.UP,side*PI/2)
	var deep := (size.z if side%2==0 else size.x)/2
	# 先剔掉够不着这面墙的
	var wide := w*cols/2
	var strip := PackedVector2Array([Vector2(-wide,0.05),Vector2(wide,0.05),Vector2(wide,2.4),Vector2(-wide,2.4)].map(func(v: Vector2) -> Vector2:
		var p := home*(turn*Vector3(v.x,0,deep+v.y))
		return Vector2(p.x,p.z)))
	var bounds := _bounds(strip)
	outlines = outlines.filter(func(q: Array) -> bool: return bounds.intersects(q[1]) and not Geometry2D.intersect_polygons(strip,q[0]).is_empty())
	# 墙根外 a 到 b 米、左右 x0 到 x1 这一块地上有没有东西。围墙只有一拃厚，得拿整块地去比，不能只看几个点
	var taken := func(x0: float,x1: float,a: float,b: float) -> bool:
		var patch := PackedVector2Array([Vector2(x0,a),Vector2(x1,a),Vector2(x1,b),Vector2(x0,b)].map(func(v: Vector2) -> Vector2:
			var p := home*(turn*Vector3(v.x,0,deep+v.y))
			return Vector2(p.x,p.z)))
		return outlines.any(func(q: Array) -> bool: return not Geometry2D.intersect_polygons(patch,q[0]).is_empty())
	var out := []
	for i in cols:
		var x := (i+0.5)*w-w*cols/2
		var use := OPEN
		var door: float = x+Parts.DOORS[_front(seed_id,side,i,[])]*w/4.2
		if outlines and taken.call(x-0.2,x+0.2,0.3,0.6): use = TIGHT
		elif outlines and taken.call(door-0.7,door+0.7,0.05,2.4): use = WALL
		elif side!=2 and core.any(func(r: Rect2) -> bool: return r.intersects(_plan(size,side,x,w).grow(-0.05))): use = WALL
		if side==2 and stall and i>=stall.first and i<stall.first+stall.span: use = TIGHT   # 门脸由菜市场自己搭
		out.append(use)
	return out

## 临街那面隔几栋挑一间，做成橱窗挑出来的老字号：[第几个开间, 店名]。卖什么要跟玻璃后面远看的陈设对得上
func _dress(seed_id: int,cols: int,turn: int,uses: Array) -> Array:
	if cols<4 or _dice(seed_id+77,1)>0.6: return []
	var list := range(1,cols-1).filter(func(i: int) -> bool: return uses[i]==OPEN and (cols-1-i+turn)%3<2)
	if list.is_empty(): return []
	var i: int = list[floori(_dice(seed_id+77,2)*list.size())%list.size()]
	var pool: Array = ["草原奶食","星河便利","北疆书屋","青山药房"] if (cols-1-i+turn)%3==0 else ["月城烧麦","焙子铺"]
	return [i,pool[seed_id%pool.size()]]

func _front(seed_id: int,side: int,i: int,dressed: Array) -> int:
	if dressed and dressed[0]==i: return Parts.SHOPFRONTS+Street.SHOPS.find(dressed[1])
	return floori(_dice(seed_id+side,i)*Parts.SHOPFRONTS)%Parts.SHOPFRONTS

## 挑出来的橱窗要挡人，中间门口留空；吃食铺子门口有的撑一把伞、摆一张小桌
func _display_prop(groups: Dictionary,root: Node3D,body: StaticBody3D,at: Transform3D,key: String) -> void:
	var spot := at.origin+(root.position if root else Vector3.ZERO)
	if broken.has(spot): return
	var slot: int = groups.get(key,[]).size()
	_part(groups,at,key,Vector3.ZERO)
	Props.attach(body,key,at,_break_display.bind(root,key,slot,spot) if root else Callable())

func _showcase(groups: Dictionary,face: Transform3D,body: StaticBody3D,x: float,w: float,title: String,seed_id: int,root: Node3D = null) -> void:
	var k := w/4.2
	for side: float in [-1,1]:
		var cs := CollisionShape3D.new()
		cs.shape = BoxShape3D.new()
		cs.shape.size = Vector3(1.3*k,2.7,Street.WINDOW_DEPTH)
		cs.transform = face*Transform3D(Basis.IDENTITY,Vector3(x+side*1.45*k,1.35,Street.WINDOW_DEPTH/2))
		body.add_child(cs)
	if title not in ["月城烧麦","草原奶食","焙子铺"] or seed_id%2: return
	var at := Vector3(x+w/2,0,2.9)
	_display_prop(groups,root,body,face.translated_local(at),"外摆")

func _word(root: Node3D,face: Transform3D,words: String,at: Vector3,px: float,reach: float,color := Color("fff6e2")) -> Label3D:
	var label := Label3D.new()
	label.font = preload("res://资源/字体.tres")
	label.text = words
	label.font_size = 64
	label.pixel_size = px
	label.outline_size = 6
	label.modulate = color
	label.outline_modulate = color.darkened(0.15)
	label.double_sided = false
	label.transform = face*Transform3D(Basis.IDENTITY,at)
	label.visibility_range_end = reach
	root.add_child(label)
	return label

const BRANDS := [["青 禾 家 居","LUMI 美妆","蓝 鲸 数 码","草 原 皮 具"],["山 茶 咖 啡","炉 边 小 馆","麦 香 烘 焙","蒙 古 包 茶 餐"],["云 裳 女 装","NORTH 运动","木 与 棉","小 满 童 装","SOLE 鞋履"]]
const POSTERS := ["新 季 上 新","周 年 庆\n全场五折起","星 河 影 城\nIMAX","冬 日 暖 市","会 员 日\n双倍积分","草 原 美 食 节"]

## 商场：通高橱窗、石材柱、门头长雨棚、中庭幕墙的框、广告牌、木格栅。分格的算法和 楼房.gdshader 里种类 7 那段一样。
## fronts 是哪几面朝街（2 是正门那面，正中让给 小区.gd 做的大门）；贴在别的墙上只要一面时传 [2]
func _mall(groups: Dictionary,t: Transform3D,data: Color,root: Node3D = null,fronts := [0,1,2,3],door := 8.6,alone := true) -> void:
	var size := t.basis.get_scale()
	var fh := data.g
	var h := size.y
	var seed_id := floori(data.b*65536)
	for side: int in fronts:
		var width := size.x if side%2==0 else size.z
		var depth := size.z if side%2==0 else size.x
		var basis := t.basis.orthonormalized().rotated(Vector3.UP,side*PI/2)
		var face := Transform3D(basis,t.origin+basis.z*depth*0.5)
		var cols := maxi(1,floori(width/8.0))
		var w := width/cols
		for i in cols:
			var x := (i+0.5)*w-width/2
			if side==2 and absf(x)<door: continue
			_fit(groups,face,"商场橱窗",Vector3(x,0,0),w,fh)
			var shelf: Array = BRANDS[((cols-1-i if side in [1,2] else i)+floori(data.b*7))%3]
			var brand: String = shelf[(seed_id+side*5+i/3)%shelf.size()]
			if root: _word(root,face,brand,Vector3(x,fh*0.707,0.285),0.0072,90)
		for i in cols+1:
			var x := i*w-width/2
			if side==2 and absf(x)<door-1.5: continue
			_fit(groups,face,"商场柱",Vector3(clampf(x,-width/2+0.5,width/2-0.5),0,0),1.0,fh)
		# 一楼顶上的通长雨棚和灯带
		_part(groups,face,"金属",Vector3(0,fh*0.93,0.75),Vector3(width+1.0,0.34,1.5))
		_part(groups,face,"金属亮",Vector3(0,fh*0.93+0.2,0.78),Vector3(width+1.1,0.07,1.62))
		_part(groups,face,"灯带",Vector3(0,fh*0.93-0.19,1.2),Vector3(width+0.4,0.04,0.12))
		# 中庭幕墙：1.6 米一根竖梃，四周一圈凸出来的大框
		var mid := width*0.13
		var y0 := fh+0.1
		var tall := h-y0
		for i in range(ceili((width/2-mid)/1.6),floori((width/2+mid)/1.6)+1): _part(groups,face,"金属亮",Vector3(i*1.6-width/2,y0+tall/2,0.08),Vector3(0.08,tall,0.2))
		for i in range(ceili(y0/2.6),floori(h/2.6)+1): _part(groups,face,"金属亮",Vector3(0,i*2.6,0.05),Vector3(mid*2,0.07,0.12))
		for x: float in [-mid,mid]:
			_part(groups,face,"金属亮",Vector3(x,y0+tall/2+0.7,0.45),Vector3(0.9,tall+1.4,1.0))
			_part(groups,face,"灯带",Vector3(x+signf(x)*0.46,y0+tall/2,0.8),Vector3(0.05,tall,0.08))
		_part(groups,face,"金属亮",Vector3(0,h+0.95,0.45),Vector3(mid*2+0.9,0.9,1.0))
		# 两翼：广告和格栅轮着来
		var wing := width*0.37
		var n := maxi(1,floori(wing/14))
		var sw := wing/n
		var low := fh*1.45
		var high := h-fh*0.75
		if sw>8 and high-low>4:
			for k: float in [-1,1]:
				for j in n:
					var x := k*(width/2-(j+0.5)*sw)
					if j%2==0:
						_fit(groups,face,"广告框",Vector3(x,(low+high)/2,0),sw-3.6,high-low)
						if root:
							var words: String = POSTERS[(seed_id+side*3+j*2+int(k>0))%POSTERS.size()]
							_word(root,face,words,Vector3(x,lerpf(low,high,0.33),0.06),(sw-5.4)/64.0/7.6,260,Color("fff4dc"))
						continue
					var m := floori((sw-3.6)/0.6)
					for i in m+1: _part(groups,face,"木片",Vector3(x+(i-m/2.0)*0.6,(low+high)/2,0.17),Vector3(0.14,high-low,0.34))
					for y: float in [low,(low+high)/2,high]: _part(groups,face,"金属",Vector3(x,y,0.1),Vector3(sw-3.4,0.12,0.16))
		# 金属板墙上每层一道凹缝、顶上收边
		for i in range(1,floori(h/fh+0.01)): for k: float in [-1,1]: if i*fh+fh*0.2<low-0.2 or i*fh+fh*0.2>high+0.2: _part(groups,face,"金属",Vector3(k*(width/2+mid)/2,i*fh+fh*0.2,0.02),Vector3(width/2-mid-0.9,0.07,0.05))
		_part(groups,face,"金属亮",Vector3(0,h+0.1,0.1),Vector3(width+0.5,0.5,0.6))
		_part(groups,face,"金属",Vector3(0,h+1.75,-0.02),Vector3(width+0.2,0.18,0.5))
	if not alone: return
	var top := Transform3D(t.basis.orthonormalized(),t.origin+Vector3.UP*h)
	_part(groups,top,"采光顶",Vector3(0,0,-size.z*0.12),Vector3(clampf(size.x*0.02,0.6,1.6),1.2,1.4))
	for i in floori(size.x/14.0):
		if absf((i+0.5)*14-size.x/2)>11: _part(groups,top,"冷却塔",Vector3((i+0.5)*14-size.x/2,0,size.z*0.26))

func _roof(groups: Dictionary,t: Transform3D,size: Vector3,kind: int,floors: int,seed_id: int,crown := Vector3.ZERO) -> void:
	if kind==1: return
	# 屋顶上还盖着写字楼的，塔楼占的那块不摆东西，不然戳进它的头一层
	var tower := Rect2(-crown.x/2,-crown.z/2,crown.x,crown.z) if crown else Rect2()
	var free := func(x: float,z: float,half: float) -> bool: return not crown or not tower.grow(half).has_point(Vector2(x,z))
	var top := Transform3D(t.basis,t.origin+Vector3.UP*size.y)
	if kind==0 and floors<=8:  # 朝南一排排太阳能热水器
		for i in floori(size.x/3.2):
			if _dice(seed_id,i+300)<0.4: _part(groups,top,"太阳能",Vector3(i*3.2-size.x/2+2,0,size.z*0.32))
	if kind==0 and size.y<40:  # 楼梯间的位置和 楼房.gdshader 的 massing() 第 3 种部件一样
		for n in (1 if size.x<20 else 3):
			var x := 0.0 if size.x<20 else (n-1)*size.x*0.33
			_part(groups,top,"机房门",Vector3(x,0,-size.z*0.12+minf(5.0,size.z*0.6)/2))
			if _dice(seed_id,n+340)<0.6: _part(groups,top,"卫星锅",Vector3(x+2.6,0,size.z*0.1))
	for i in floori(size.x/6.8):
		if free.call(i*6.8-size.x/2+3.2,-size.z*0.42,0.3): _part(groups,top,"通风帽",Vector3(i*6.8-size.x/2+3.2,0,-size.z*0.42))
	if kind==2 and size.x>24:
		for i in 2: if free.call(size.x*0.3-i*3.4,-size.z*0.2,1.4): _part(groups,top,"冷却塔",Vector3(size.x*0.3-i*3.4,0,-size.z*0.2))

# 平房：屋脊、烟囱、屋檐、门窗。墙和屋面仍是烘焙的网格
func _cottage(groups: Dictionary,t: Transform3D) -> void:
	var size := t.basis.get_scale()
	var base := t.orthonormalized()
	_part(groups,base,"屋脊",Vector3(0,size.y+0.02,0),Vector3(size.x+0.1,1,1))
	_part(groups,base,"烟囱",Vector3(size.x*0.3,size.y*0.9,-size.z*0.14))
	var cols := maxi(1,floori(size.x/3.4+0.001))
	var w := size.x/cols
	for side in 2:
		var face := base*Transform3D(Basis(Vector3.UP,side*PI),Vector3.ZERO)
		face.origin += face.basis.z*size.z*0.42
		_part(groups,face,"压顶",Vector3(0,size.y*0.62,size.z*0.08),Vector3(size.x+0.06,0.12,0.12))
		for i in cols:
			var x := (i+0.5)*w-size.x/2
			if side==0 and i==cols/2: _part(groups,face,"院门",Vector3(x,0,0))
			elif size.y*0.62>2.5: _fit(groups,face,"窗",Vector3(x,1.62,0),w*0.6,1.56)
