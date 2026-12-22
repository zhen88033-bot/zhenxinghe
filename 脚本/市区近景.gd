extends RefCounted
## 从市区烘焙实例读取位置。越近越细：
## 一公里外是方块；近处的片换成有封阳台、女儿墙、机房、水箱的楼体；身边两格再挂窗套、铺面这些零件。
## 树在身边两格换成有枝有叶的，原来的实例先藏起来，走远了再还回去。
const CELL := 60.0
const MASS := 900.0   # 多近的片换成有体块的楼
const HIDDEN := 0.001
const Parts := preload("res://脚本/楼房细部.gd")
const Trees := preload("res://脚本/树木.gd")
const SMALL := {"空调":120.0,"防盗网":120.0,"管箍":80.0,"晾衣":130.0,"通风帽":150.0,"太阳能":170.0,"水管":130.0}  # 小零件画到多远
const FLAT := ["窗简","阳台简","防盗网","管箍","水管","通风帽"]  # 太细或太高，影子看不出来，不投
const NAMES := ["兰州拉面","水果超市","烟酒茶行","五金建材","美发沙龙","手机维修","羊杂碎","文具图书","洗衣干洗","眼镜配镜","奶茶甜品","粮油副食",
	"五谷杂粮","鲜花礼品","牛肉面馆","茶叶专卖","童装童鞋","打印复印","莜面大王","家常炒菜","窗帘布艺","宠物用品","早餐包子","熟食凉菜"]
## 店铺跟着街对面、隔壁的配套走：学校边上卖文具，医院边上卖药和果篮，菜市场边上卖粮油
const THEMES := [[["医院"],260.0,["便民大药房","康复器械","鲜花果篮","平价药店","营养粥铺","陪护用品","眼镜配镜","便捷宾馆","水果超市","快餐盒饭","寿衣花圈"]],
	[["小学","中学","幼儿园"],230.0,["文具图书","小饭桌","校服定制","课后托管","奶茶甜品","炸串汉堡","打印复印","教育书店","琴行舞蹈","眼镜配镜","体育用品"]],
	[["商场"],240.0,["奶茶甜品","潮流服饰","美甲美睫","网红火锅","运动鞋店","手机专卖","黄金珠宝","咖啡烘焙","数码维修","精品女装","烤肉自助"]],
	[["菜市场"],110.0,["粮油副食","熟食凉菜","鲜肉铺子","豆腐主食","水产冻货","调料干货","水果超市","早餐包子","五谷杂粮","焙子铺"]]]
var cells := {}
var indexed := {}
var live := {}
var meshes := {}
var parts := Parts.new()
var center := Vector2i.MAX
var _hidden := {}     # 小格 -> [[批量, 第几个, 原来的位置], …]
var _queue: Array[Vector2i] = []
var _box: Mesh        # 远处用的方块
var _bodies := {}     # 片 -> 现在是不是有体块的楼

func reset() -> void:
	for c in _hidden.keys(): _return_trees(c)
	for node in live.values():
		if node: node.queue_free()
	live.clear()
	cells.clear()
	indexed.clear()
	_queue.clear()
	center = Vector2i.MAX

func update(city: Node3D, pos: Vector3) -> void:
	var k := Vector2i(floori(pos.x/CELL),floori(pos.z/CELL))
	if pos.y > 180: k = Vector2i.MAX
	if k == center:
		# 外圈的格子一帧搭一格，免得走过一条街时卡一下
		if not _queue.is_empty():
			var next: Vector2i = _queue.pop_front()
			live[next] = _build(city,next)
		return
	# 长途行驶时回收已远离的烘焙片索引。
	if cells.size()>4096: reset()
	var jump: bool = center==Vector2i.MAX or (k-center).length_squared()>2
	center = k
	_silhouettes(city,pos)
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
	for group in ["楼","树","路灯","平房"]:
		var holder := city.get_node_or_null(group)
		if not holder: continue
		for mi: MultiMeshInstance3D in holder.get_children():
			if indexed.has(mi): continue
			var bounds := (mi.transform * mi.multimesh.custom_aabb).grow(270)
			if not bounds.has_point(pos): continue
			indexed[mi] = true
			var mm := mi.multimesh
			for i in mm.instance_count:
				var t := mi.transform * mm.get_instance_transform(i)
				if t.basis.x.length() < 0.01: continue
				var c := Vector2i(floori(t.origin.x/CELL),floori(t.origin.z/CELL))
				cells.get_or_add(c,[]).append([group,t,mm.get_instance_custom_data(i) if group=="楼" else Color.BLACK,mm,i])
	for c: Vector2i in wanted:
		if live.has(c): continue
		if jump or maxi(absi(c.x-k.x),absi(c.y-k.y))<2: live[c] = _build(city,c)
		else: _queue.append(c)

# 一公里以内的片换成有体块的楼。实例数据不动，只换网格，远处的片仍是方块
func _silhouettes(city: Node3D,pos: Vector3) -> void:
	for group in ["楼","树"]:
		var holder := city.get_node_or_null(group)
		if not holder: continue
		for mi: MultiMeshInstance3D in holder.get_children():
			var mm := mi.multimesh
			if not _bodies.has(mi):
				if group=="楼" and not _box: _box = mm.mesh
				mm.custom_aabb = mm.custom_aabb.grow(3 if group=="树" else 20)
				_bodies[mi] = mm.mesh
			var p := Vector3(pos.x,1,pos.z)
			var near: bool = (mi.transform*mm.custom_aabb).grow(MASS if group=="楼" else 260.0).has_point(p)
			var mesh: Mesh = _bodies[mi]
			if near: mesh = _mass() if group=="楼" else load("res://资源/网格/枝叶远.res")
			if mm.mesh != mesh: mm.mesh = mesh

# 单位方块拼的楼体，每个部件的位置由 楼房.gdshader 的 massing() 按楼的大小算
func _mass() -> Mesh:
	if not meshes.has("楼体"): meshes["楼体"] = mass_mesh(func(_part_id: int,_n: int) -> bool: return true)
	return meshes["楼体"]

## keep(部件编号, 第几个) 说哪些要画；能走进去的那栋楼自己有墙，只借用屋顶和别人家的阳台
func mass_mesh(keep: Callable) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := [[Vector3.BACK,Vector3.RIGHT],[Vector3.FORWARD,Vector3.LEFT],[Vector3.RIGHT,Vector3.FORWARD],[Vector3.LEFT,Vector3.BACK],[Vector3.UP,Vector3.RIGHT],[Vector3.DOWN,Vector3.RIGHT]]
	for q in [[0,1],[1,4],[2,12],[3,3],[4,4],[5,4],[6,2],[7,1]]:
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
	for q in _hidden.get(c,[]): q[0].set_instance_transform(q[1],q[2])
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
			"楼": _facade(batches,t,item[2],root)
			"平房": _cottage(batches,t)
			"路灯":
				if not meshes.has("灯座"): meshes["灯座"] = _lamp()
				batches.get_or_add("灯座",[]).append(t)
			"树":
				Trees.plant(root,t)
				var mm: MultiMesh = item[3]
				var was := mm.get_instance_transform(item[4])
				_hidden.get_or_add(c,[]).append([mm,item[4],was])
				mm.set_instance_transform(item[4],Transform3D(Basis.from_scale(Vector3.ONE*HIDDEN),was.origin+Vector3.DOWN*50))
	for key in batches:
		var list: Array = batches[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[key]
		mm.instance_count = list.size()
		for i in list.size(): mm.set_instance_transform(i,list[i])
		var mi := MultiMeshInstance3D.new()
		if SMALL.has(key):
			mi.visibility_range_end = SMALL[key]
			mi.visibility_range_end_margin = 8
		if key in FLAT: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.name = key
		mi.multimesh = mm
		root.add_child(mi)
	return root

func _lamp() -> Mesh:
	var s := Shaper.new()
	var dark := Color("334352")
	s.lathe(Vector3.ZERO,[[0.27,0],[0.27,0.15],[0.19,0.2],[0.16,0.86],[0.12,0.98]],12,Shaper.METAL,dark)
	for h in [0.21,0.82,1.03,8.62]:
		s.tube(Vector3.UP*h,Vector3.UP*(h+0.055),0.19 if h<1 else 0.125,0.19 if h<1 else 0.125,10,Shaper.METAL,Shaper.C.alu,true)
	s.tube(Vector3.UP*8.14,Vector3(0,9.46,-1.8),0.043,0.035,6,Shaper.METAL,dark)
	s.box(-0.26,9.51,-3.13,0.26,9.61,-1.97,Shaper.METAL,dark)
	return s.mesh()

func _part(groups: Dictionary,t: Transform3D,key: String,p: Vector3,size := Vector3.ONE) -> void:
	if not meshes.has(key): meshes[key] = parts.model(key)
	groups.get_or_add(key,[]).append(t*Transform3D(Basis.from_scale(size),p))

# 零件按标准尺寸画，这里拉伸到实际的宽高
func _fit(groups: Dictionary,t: Transform3D,key: String,p: Vector3,w: float,h: float) -> void:
	var nominal: Vector2 = Parts.SIZE["铺面" if key.begins_with("铺面") else key]
	_part(groups,t,key,p,Vector3(w/nominal.x,h/nominal.y,1))

func _dice(a: int,b: int) -> float:
	return (hash(Vector2i(a,b))&0xffff)/65536.0

## flush 里的开间（从 -X 那头数）不挑封阳台、不装防盗网和假单元门：真能住人的几间窗外不能挡着
func _facade(groups: Dictionary,t: Transform3D,data: Color,root: Node3D = null,flush: Array = []) -> void:
	# 与楼房.gdshader 的开间、层高及封阳台序号同步。局部 +Z 朝外。
	var kind := roundi(data.r)
	if kind not in [0,1,2,6] or data.g<1: return
	var size := t.basis.get_scale()
	var fh := data.g
	var floors := floori(size.y/fh+0.01)
	var pitch: float = [3.4,1.6,4.2,0,0,0,3.9][kind]
	var seed_id := floori(data.b*65536)
	for side in 4:
		var width := size.x if side%2==0 else size.z
		var depth := size.z if side%2==0 else size.x
		var basis := t.basis.orthonormalized().rotated(Vector3.UP,side*PI/2)
		var face := Transform3D(basis,t.origin+basis.z*depth*0.5)
		var cols := maxi(1,floori(width/pitch))
		var w := width/cols
		if kind==1:
			_part(groups,face,"金属",Vector3(0,size.y+1.5,-0.1),Vector3(width+0.1,0.12,0.36))
			for i in cols+1:
				_part(groups,face,"金属",Vector3(i*w-width/2,size.y/2,0.06),Vector3(0.09 if i%3 else 0.2,size.y,0.12 if i%3 else 0.34))
			for i in floors: _part(groups,face,"金属",Vector3(0,(i+0.985)*fh,0.05),Vector3(width,0.16,0.1))
			continue
		_part(groups,face,"檐口",Vector3(0,size.y,0),Vector3(width+0.5,1,1))
		if kind==2:
			for i in cols:
				_fit(groups,face,"铺面%d"%(floori(_dice(seed_id+side,i)*Parts.SHOPFRONTS)%Parts.SHOPFRONTS),Vector3((i+0.5)*w-width/2,0,0),w,fh)
			if side==2 and root and t.origin.y<1: _names(root,face,cols,w,fh,seed_id)
		elif side%2==0:
			for x: float in [-width/2+0.18,width/2-0.18]:
				_part(groups,face,"水管",Vector3(x,0.1,0),Vector3(1,size.y-0.6,1))
				for i in mini(floors,9): _part(groups,face,"管箍",Vector3(x,(i+0.6)*fh,0))
		for i in floors:
			if i==1 or i==floors-1: _part(groups,face,"腰线",Vector3(0,i*fh,0),Vector3(width+0.28,0.21,0.28))
		for i in cols:
			var x := (i+0.5)*w-width/2
			var index := cols-1-i if side==2 else i  # 背面从另一头数，和着色器对上
			var balcony := kind==0 and side%2==0 and (index+floori(data.b*7))%3==0
			var plain := index in flush and side%2==0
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
						_fit(groups,face,"阳台" if f<8 else "阳台简",Vector3(x,y,0),w,fh)
						if luck<0.16 and f<8: _part(groups,face,"晾衣",Vector3(x,y+0.86,Parts.BAY+0.05))
					continue
				if kind==0 and side==2 and f==0 and t.origin.y<1 and not plain and (index+floori(data.b*7))%6==1:
					_part(groups,face,"单元门",Vector3(x,0,0))
					continue
				var out := 1.4 if wing and f>0 else 0.0
				var at := Vector3(x,y+fh*0.54,out)
				if kind==0 and side%2==1:
					_fit(groups,face,"窗窄",Vector3((i+0.48)*w-width/2 if width==size.z else x,at.y,0),w*0.28,fh*0.52)
					continue
				_fit(groups,face,"窗" if f<8 else "窗简",at,w*0.6,fh*0.52)
				if kind==0 and f<4 and not plain and luck<(0.75 if f==0 else 0.3): _fit(groups,face,"防盗网",at,w*0.6,fh*0.52)
				if kind==0 and f<12 and luck>0.45: _part(groups,face,"空调",Vector3(x+w*0.44,y+fh*0.24,0))
	_roof(groups,t.orthonormalized(),size,kind,floors,seed_id)

# 店招上的字。只有近处看得清，远了不画
func _names(root: Node3D,face: Transform3D,cols: int,w: float,fh: float,seed_id: int) -> void:
	var names: Array = NAMES
	var city := root.get_parent() as City
	if city:
		var here := root.position+face.origin
		for q in THEMES:
			if city.estates.nearest(Vector2(here.x,here.z),q[0],q[1])[1].is_empty(): continue
			names = q[2]+NAMES.slice(0,8)
			break
	var step := 7 if names.size()%7 else 5
	for i in cols:
		var label := Label3D.new()
		label.font = preload("res://资源/字体.tres")
		label.text = names[(seed_id+i*step)%names.size()]  # 步长和个数互质，一栋楼里不重名
		label.font_size = 64
		label.pixel_size = 0.0098
		label.outline_size = 6
		label.double_sided = false
		label.transform = face*Transform3D(Basis.IDENTITY,Vector3((i+0.5)*w-w*cols/2,fh*0.825,0.31))
		label.visibility_range_end = 62
		root.add_child(label)

func _roof(groups: Dictionary,t: Transform3D,size: Vector3,kind: int,floors: int,seed_id: int) -> void:
	if kind==1: return
	var top := Transform3D(t.basis,t.origin+Vector3.UP*size.y)
	if kind==0 and floors<=8:  # 朝南一排排太阳能热水器
		for i in floori(size.x/3.2):
			if _dice(seed_id,i+300)<0.4: _part(groups,top,"太阳能",Vector3(i*3.2-size.x/2+2,0,size.z*0.32))
	for i in floori(size.x/6.8):
		_part(groups,top,"通风帽",Vector3(i*6.8-size.x/2+3.2,0,-size.z*0.42))
	if kind==2 and size.x>24:
		for i in 2: _part(groups,top,"冷却塔",Vector3(size.x*0.3-i*3.4,0,-size.z*0.2))

# 平房：屋脊、烟囱、屋檐、门窗。墙和屋面仍是烘焙的网格
func _cottage(groups: Dictionary,t: Transform3D) -> void:
	var size := t.basis.get_scale()
	var base := t.orthonormalized()
	_part(groups,base,"屋脊",Vector3(0,size.y+0.02,0),Vector3(size.x+0.1,1,1))
	_part(groups,base,"烟囱",Vector3(size.x*0.3,size.y*0.9,-size.z*0.14))
	var cols := maxi(1,floori(size.x/3.4))
	var w := size.x/cols
	for side in 2:
		var face := base*Transform3D(Basis(Vector3.UP,side*PI),Vector3.ZERO)
		face.origin += face.basis.z*size.z*0.42
		_part(groups,face,"压顶",Vector3(0,size.y*0.62,size.z*0.08),Vector3(size.x+0.06,0.12,0.12))
		for i in cols:
			var x := (i+0.5)*w-size.x/2
			if side==0 and i==cols/2: _part(groups,face,"院门",Vector3(x,0,0))
			elif size.y*0.62>2.5: _fit(groups,face,"窗",Vector3(x,1.62,0),w*0.6,1.56)
