extends RefCounted
const Bistro := preload("res://脚本/餐馆内装.gd")
## 店内坐标与铺面一致，+Z 朝街。家具以标准开间为单位，碰撞按实宽另算。
const CREAM := Color("ede4ce")
const INK := Color("263139")
const WOOD := Color("bb8353")
const STEEL := Color("9eafb4")
const TINT := [Color("197969"),Color("a74432"),Color("30588a"),Color("c58436"),Color("90465d"),Color("759449")]
const LIGHT := Color("fff2ce")
## 货架上的包装色，比 TINT 收敛，免得满墙糖果色
const PACK := [Color("b8473a"),Color("e6dcc4"),Color("3f6f8f"),Color("d9a441"),Color("5f8a5a"),Color("efe9dc"),Color("8a4a3a"),Color("7fa6b0"),Color("c9763f"),Color("44505c")]
## 编号见 沿街内景.gd 的 layout()。每行是左右两侧家具占多深，碰撞按它算
const widths := [[0.56,0.56],[0.78,0.7],[0.57,0.67],[0.56,0.54],[0.66,0.74],[1.32,0.54],[1.32,0.62],[1.38,1.38],[0.62,0.68],[1.32,0.57],
	[0.64,0.68],[0.72,0.56],[0.62,0.62],[0.72,0.66],[0.92,0.62],[0.7,0.56],[0.46,0.46],[0.74,0.4],[1.2,0.5],[0.5,0.5],
	[0.72,0.78],[1.32,0.5],[0.56,0.5],[0.5,0.62],[0.78,0.56]]
const KINDS := 25
## 店员要从柜台后走出来伺候的行当，左侧家具往门口缩，柜台边留出过道
const SERVE := [5,6,7,9,21]
## 每种店的 [地面材质, 地面色, 墙面材质, 墙面色, 两套主色]
const STYLE := [
	[CHIPS,"c9c1b2",Shaper.PLAIN,"ece6d8","2f7566","a5402f"],
	[Shaper.PLAIN,"b9b0a0",Shaper.WALL_TILE,"e6e8df","4d7f3c","c07a2c"],
	[Shaper.PLAIN,"d8dcd8",Shaper.PLAIN,"eef1ec","1f7d62","2b6f94"],
	[Shaper.PLAIN,"cdbfa6",Shaper.PLAIN,"f0e8d4","2f6285","c9853a"],
	[CHIPS,"b9beb2",Shaper.PLAIN,"e9ece2","587a4c","a9607a"],
	[CHECK,"e2d6bf",Shaper.WALL_TILE,"efe6d2","9b3a26","356a58"],
	[BONE,"a9794f",Shaper.PLAIN,"efe3d0","6d4a34","3f6256"],
	[Shaper.CONCRETE,"7a6a5e",Shaper.BRICK,"8a4a38","8f2c20","3a2a24"],
	[BONE,"b48a5e",Shaper.PLAIN,"e9e7e2","39434e","a8502f"],
	[CHIPS,"aaa6a4",Shaper.PLAIN,"ebe6e0","6b4a5c","34424c"],
	[BONE,"9c7350",Shaper.PLAIN,"efe8de","7a5a48","4a5a58"],
	[Shaper.CONCRETE,"c4c7c9",Shaper.PLAIN,"f1f3f4","2f5f94","c2632c"],
	[MARBLE,"e2dacb",Shaper.PLAIN,"f0e9da","2f4a5a","7d5a2c"],
	[Shaper.PLAIN,"c2ccd0",Shaper.WALL_TILE,"e4edf0","3c7f9c","4c8f86"],
	[MARBLE,"cbb498",Shaper.PLAIN,"e9ddc6","6e4a30","3a4f5c"],
	[Shaper.PLAIN,"cfc8b6",Shaper.PLAIN,"eef0e2","c98a3a","4f8f88"],
	[BONE,"8c6240",Shaper.PLAIN,"e8dcc4","4a5d4a","6a3f34"],
	[Shaper.PLANK,"b8875a",Shaper.PLAIN,"ece6e2","4a3a52","7a4a34"],
	[Shaper.PLANK,"c49a66",Shaper.PLAIN,"f4ecd2","4f8a78","d08a3c"],
	[CHIPS,"8f9290",Shaper.PLAIN,"d9d8d0","3a4044","4a4a42"],
	[Shaper.PLAIN,"aeb0ab",Shaper.WALL_TILE,"eceeea","a03a30","2f6f86"],
	[Shaper.PLANK,"7d5638",Shaper.PLAIN,"e6d8bc","5c3c28","3d5a44"],
	[Shaper.CONCRETE,"9d9a92",Shaper.PLAIN,"dcd8cc","c08a28","35608c"],
	[Shaper.PLANK,"ad8258",Shaper.PLAIN,"efe7da","8a5f6a","5a7284"],
	[Shaper.PLAIN,"c6c4bc",Shaper.PLAIN,"eceae2","3a6a8c","5a5f66"]]
## 挂着、叠着的衣服和鞋的颜色，街上真能看见的那种
const WEAR := [Color("8a3a34"),Color("d8cbb4"),Color("3f4f66"),Color("a98a5e"),Color("5f6f5c"),Color("ece6da"),Color("33373c"),Color("8fa3b0"),Color("b9785a"),Color("7a5f70")]
const Shapes := preload("res://工具/家居造型.gd")
const Sheet := preload("res://脚本/店贴画.gd")
const Extra := preload("res://脚本/店铺添置.gd")   ## 灯光、天花、中岛、橱窗、会动的物件
const CHIPS := Shaper.TERRAZZO   ## 地面：水磨石、人字拼、黑白格、大理石，也只有 沿街室内 认
const BONE := 63
const CHECK := 64
const MARBLE := 66
const PRINT := 60   ## 材质编号：贴画、亮着的贴画，只有 沿街室内.gdshader 认
const SHINE := 61
static var _cp := PackedVector3Array()   # 方块的样板：顶点、法线、面内位置，和镜像过的那份
static var _cn := PackedVector3Array()
static var _cu := PackedVector2Array()
static var _fp := PackedVector3Array()
static var _fn := PackedVector3Array()
static var _fu := PackedVector2Array()
var molds := {}
var cache := {}
var paint := ShaderMaterial.new()
var paints := {}   # 行当、镜像 -> [不动的材质, 会动的材质]，灯光各家不同
var lives := {}    # 和 cache 同一个键 -> {mesh, haze}，会动的和冒热气的
var windows := {}
var moving := {}   # 正在搭的那份会动的
var haze := []     # 哪儿冒热气：[底边正中, 半宽, 高]
var mist := ShaderMaterial.new()
var stuff := ShaderMaterial.new()   # 拿在手里、会动的东西用，明暗不按店里的位置算
var s: Shaper
var fine := true
var accent: Color
var variant := 0

func _init() -> void:
	for m: ShaderMaterial in [paint,stuff]:
		m.shader = preload("res://着色器/沿街室内.gdshader")
		m.set_shader_parameter("sheet",preload("res://资源/贴图/店贴画.png"))
	stuff.set_shader_parameter("room",0.0)
	mist.shader = preload("res://着色器/热气.gdshader")
	if _cp.is_empty():   # 头一个在主线程里做好，别的线程只读
		_cube()
		for n: int in [1,3]: Shapes._round(n)

func tone(kind: int,v: int) -> Array:
	var key := kind*2+v
	if not paints.has(key):
		var two := []
		for shader: Shader in [preload("res://着色器/沿街室内.gdshader"),preload("res://着色器/沿街室内动.gdshader")]:
			var m := ShaderMaterial.new()
			m.shader = shader
			m.set_shader_parameter("sheet",paint.get_shader_parameter("sheet"))
			Extra.mood(m,kind,v,widths[kind])
			two.append(m)
		paints[key] = two
	return paints[key]

func finish() -> Mesh:
	var mesh := s.mesh()
	for j in mesh.get_surface_count():
		if mesh.surface_get_name(j)=="实体": mesh.surface_set_material(j,paint)
	return mesh

func put(root: Node3D,m: Mesh,t := Transform3D.IDENTITY) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.transform = t
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi

static func block(body: StaticBody3D,x,y,z,w,h,d,tilt := 0.0) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(w,h,d)
	cs.shape = shape
	cs.position = Vector3(x,y+h/2.0,z)
	cs.rotation.x = tilt
	body.add_child(cs)
	return cs

func room(root: Node3D,b: Dictionary,near: bool) -> void:
	var w: float = b.w
	var h := 3.0
	var door: float = b.door
	# 内墙往里收 4 厘米：头尾两间的侧墙要是和楼体侧面贴齐，会跟着色器画的假橱窗抢着显示，一闪一闪
	var xf := Transform3D(Basis.from_scale(Vector3((w-0.08)/4.2,1,1)),Vector3.UP*0.11)
	put(root,model(b.layout,b.variant,near),xf)
	if not near: return
	if b.layout==7:Bistro.lights(root)
	var live: Dictionary = lives[Vector3i(b.layout,b.variant,1)]
	if live.mesh: put(root,live.mesh,xf).name = "会动的"
	if live.haze: put(root,live.haze,xf).name = "热气"
	var label := Label3D.new()
	label.font = preload("res://资源/标牌字体.tres")
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.font_size = 56
	label.pixel_size = 0.0052
	label.text = b.title
	label.position = Vector3(0,2.83,-5.05) if b.layout==7 else Vector3(0,2.55,-7.83)
	if b.layout==7:label.pixel_size=.0026
	if b.layout in [9,11,13]:
		label.outline_size = 0
		label.position.z = -7.851
		label.pixel_size = minf(.0035,1.80*xf.basis.x.x/maxf(1,label.font.get_string_size(b.title,HORIZONTAL_ALIGNMENT_CENTER,-1,label.font_size).x))
	label.modulate = LIGHT
	label.double_sided = false
	label.visibility_range_end = 16
	root.add_child(label)
	var body := StaticBody3D.new()
	root.add_child(body)
	# 家具单独一块：坐到椅子上时只对它免碰撞，地面照样托着人
	var goods := StaticBody3D.new()
	goods.name = "家具"
	root.add_child(goods)
	b.furniture = goods
	block(body,0,0,-4,w,0.11,8)
	block(body,0,0,-7.95,w,3.4,0.1)
	block(body,0,h,-4,w,0.12,8)
	for k: float in [-1,1]:
		block(body,k*(w/2-0.045),0,-4,0.09,3.4,8)
		var edge := door+k*w*0.71/4.2
		block(body,(edge+k*w/2)/2,0,0,w/2-k*edge,h,0.2)
		if b.layout==7: continue
		var right: bool = (k>0)!=(b.variant==1)
		var depth: float = widths[b.layout][int(right)]
		if b.layout==17 and not right:   # 琴键那一截只挡到键盘底下，伸手够得着键
			block(goods,k*(2-depth/2)*w/4.2,0,middle(b.layout,right),depth*w/4.2,0.7,5.12)
			depth = 0.46
		block(goods,k*(2-depth/2)*w/4.2,0,middle(b.layout,right),depth*w/4.2,1.1,4.52 if b.layout in SERVE and not right else 5.12)
	if b.layout==7: Bistro.blocks(self,goods,(w-.08)/4.2)
	else: block(goods,0,0,-6.95,2,1.12,0.6)
	if Extra.ISLE.has(b.layout):
		var q: Array = Extra.ISLE[b.layout]
		block(goods,0,0,(q[1]+q[2])/2,q[0]*2*w/4.2,q[3],q[2]-q[1]).name = "中岛"
	b.leaves = []
	for k: float in [-1,1]:   # 门板在 沿街内景.gd 里跟着人开合，不挡路
		var hinge := put(root,leaf(),Transform3D(Basis.IDENTITY,Vector3(door+k*0.72*w/4.2,0,0.06)))
		hinge.name = "门板"
		hinge.scale = Vector3(-k*w/4.2,b.get("fh",3.6)/3.6,1)
		b.leaves.append(hinge)
	b.swing = 0.0
	# 橱窗摆在没有门的那半边，门在正中就两边各一台
	for x: float in ([-1.42,1.42] if absf(door)<0.5 else [-signf(door)*0.95]):
		put(root,window(b.layout,b.variant),Transform3D(Basis.IDENTITY,Vector3(x*w/4.2,0.11,-0.36))).name = "橱窗"
		block(goods,x*w/4.2,0,-0.36,0.98,1.0,0.42)
	# 门槛前的短坡，水平投影覆盖原有台阶
	block(body,door,-0.024,0.47,w*1.55/4.2,0.08,1.02,0.115)

## 一侧家具的正中在多深的地方
static func middle(kind: int,right: bool) -> float: return Bistro.MID if kind==7 else -3.55 if kind in SERVE and not right else -3.88

## 一侧家具的局部坐标（x 顺着墙、z 离墙多远）换成店里的坐标，互动点和人都靠它对上陈设
static func spot(b: Dictionary,right: bool,x: float,y: float,z: float) -> Vector3:
	var k := 1.0 if right else -1.0
	return Vector3(k*(1.99-z)*(-1 if b.variant==1 else 1)*(b.w-0.08)/4.2,y+0.11,middle(b.layout,right)+k*x)

## 一百来份模型分给几个线程一起搭，各用各的画笔，只算顶点；提交显卡必须在主线程，线程里提交会和这里互相等死
func warm() -> void:
	var jobs := []
	for kind in KINDS:
		for v in 2:
			for near in [true,false]: if not cache.has(Vector3i(kind,v,int(near))): jobs.append([kind,v,near,null])
	if jobs.is_empty(): return
	var type: GDScript = load("res://脚本/沿街陈设.gd")
	var group := WorkerThreadPool.add_group_task(func(i: int) -> void:
		var hand = type.new()
		hand.draw(jobs[i][0],jobs[i][1],jobs[i][2])
		jobs[i][3] = [hand.surfaces(),hand.stirred(),hand.haze],jobs.size(),-1,true)
	while not WorkerThreadPool.is_group_task_completed(group):
		if Shaper.Cover.busy: Shaper.Cover.tick()
		OS.delay_msec(4)
	WorkerThreadPool.wait_for_group_task_completion(group)
	for q in jobs: _keep(q[0],q[1],q[2],q[3])
	for kind in KINDS: for v in 2: window(kind,v)

func _keep(kind: int,v: int,near: bool,made: Array) -> void:
	var key := Vector3i(kind,v,int(near))
	cache[key] = commit(made[0],tone(kind,v)[0])
	if near: lives[key] = {mesh=_stir_mesh(made[1],tone(kind,v)[1]),haze=_haze_mesh(made[2])}

## 对开玻璃门的一扇，轴在原点，门板朝 +X。和 楼房细部.gd 的门扇一样大，推得开
var _leaf: Mesh
func leaf() -> Mesh:
	if _leaf: return _leaf
	var q := Shaper.new()
	var dark := Color("33383c")
	for x: float in [0.0,0.65]: q.box(x,0.12,-0.025,x+0.05,2.14,0.025,Shaper.GLOSS,dark)
	for y in [[0.12,0.28],[2.09,2.14]]: q.box(0.05,y[0],-0.025,0.65,y[1],0.025,Shaper.GLOSS,dark)
	q.glass(Vector3(0.05,0.28,0),Vector3(0.65,0.28,0),Vector3(0.65,2.09,0),Vector3(0.05,2.09,0),Vector3.BACK)
	for k: float in [-1,1]:
		q.path([Vector3(0.59,0.85,k*0.025),Vector3(0.59,0.85,k*0.085),Vector3(0.59,1.45,k*0.085),Vector3(0.59,1.45,k*0.025)],0.014,8,Shaper.CHROME,STEEL)
		q.box(0.12,1.52,k*0.004-0.001,0.44,1.70,k*0.004+0.001,Shaper.PLAIN,Color("a8322a"))
		q.box(0.14,1.54,k*0.006-0.001,0.42,1.68,k*0.006+0.001,Shaper.PLAIN,CREAM)
	_leaf = q.mesh()
	return _leaf

## 橱窗里的一台陈列，一米宽
func window(kind: int,v: int) -> Mesh:
	var key := kind*2+v
	if not windows.has(key):
		s = Shaper.new(kind*41+v)
		fine = true
		molds = {}
		variant = v
		accent = Color(STYLE[kind][4+v])
		Extra.window(self,kind)
		windows[key] = commit(surfaces(),tone(kind,v)[0])
		molds = {}
	return windows[key]

func model(kind: int,v: int,near: bool) -> Mesh:
	var key := Vector3i(kind,v,int(near))
	if not cache.has(key):
		draw(kind,v,near)
		_keep(kind,v,near,[surfaces(),stirred(),haze])
	return cache[key]

func draw(kind: int,v: int,near: bool) -> void:
	s = Shaper.new(kind*41+v)
	fine = near
	molds = {}
	moving = {}
	haze = []
	variant = v
	var style: Array = STYLE[kind]
	var rig: int = Extra.MOOD[kind][0]
	accent = Color(style[4+v])
	var wall := Color(style[3])
	var dark := kind==7
	box(0,-0.08,-4,4.2,0.08,8,Color(style[1]),style[0])
	if rig==2: box(0,2.9,-4,4.2,0.08,8,Color("e6e8e8") if Extra.MOOD[kind]==Extra.COOL else Color("35383b"),Shaper.CONCRETE)
	else: box(0,2.9,-4,4.2,0.08,8,Color("e9e4d8") if not dark else Color("3a322e"))
	box(0,2.28,-0.055,4.2,0.62,0.09,INK)
	box(0,0,-7.95,4.2,2.9,0.1,accent.lerp(wall,0.12))
	for k: float in [-1,1]:
		box(k*2.05,0,-4,0.1,2.9,8,wall,style[2])
		box(k*1.985,2.80,-4,0.05,0.10,7.9,Color("f0ece2") if not dark else Color("2a2422"))   # 顶角线
		box(k*1.985,2.62,-4,0.03,0.05,7.9,accent)
		box(k*1.982,0,-4,0.036,0.12,7.9,accent.darkened(0.45),Shaper.GLOSS)
		box(k*1.978,0.12,-4,0.028,0.012,7.9,accent.darkened(0.25),Shaper.GLOSS)
	box(0,0,-7.885,4.0,0.12,0.03,accent.darkened(0.45),Shaper.GLOSS)
	if kind in [9,14,18,21]:   # 露着墙的几家做墙裙
		for k: float in [-1,1]:
			box(k*1.982,0.12,-4,0.030,0.84,7.9,wall.lerp(accent,0.55) if kind!=14 else WOOD.darkened(0.2),Shaper.WAINSCOT)
			box(k*1.972,0.96,-4,0.050,0.035,7.9,wall.lerp(accent,0.35) if kind!=14 else WOOD.darkened(0.05),Shaper.GLOSS)
	Extra.ceiling(self,kind)
	if rig==1:   # 吃饭、喝茶、看书的地方挂吊灯
		for j in (2 if kind==7 else 4):
			var o := Vector3(0,2.42,-1.0-j*1.9)
			var c := accent.lightened(0.06) if kind!=7 else Color("2b2624")
			if fine: alive(2,16,Vector3(0,2.9,o.z),Extra.pendant.bind(self,o,c))
			else: Extra.pendant(self,o,c)
		for k: float in [-1,1]: lamp(k*1.6,2.87,-4,0.05,7.4)
	elif rig==0:
		for j in 4:   # 嵌在顶上的平板灯，一圈铝边
			box(0,2.872,-1-j*1.9,1.30,0.03,0.44,Color("d8dcdc"),Shaper.METAL)
			lamp(0,2.860,-1-j*1.9,1.20,0.34)
	if fine:
		for j in 3 if rig!=2 else 0:   # 出风口、喷淋头、烟感
			box(1.25 if j%2 else -1.25,2.885,-1.95-j*1.9,0.46,0.02,0.46,Color("e4e4de"))
			for i in 6: box(1.25 if j%2 else -1.25,2.878,-1.95-j*1.9+(i-2.5)*0.065,0.40,0.012,0.022,Color("8d9292"))
			s.lathe(Vector3(0.55 if j%2 else -0.55,2.84,-1.95-j*1.9),[[0.0,0],[0.045,0.008],[0.055,0.03],[0.06,0.06]],14,Shaper.GLOSS,Color("f2f2ee"))
		box(0,0,-0.62,1.56,0.010,0.74,accent.darkened(0.5),Shaper.WOOL)   # 地垫
		flat("地垫",0,0.0115,-0.62,1.5,0.68)
	if kind==7:
		Bistro.draw(self)
		molds = {}
		return
	rear(kind)
	if fine: Extra.wall(self,kind)
	if v: s.push(Transform3D(Basis.from_scale(Vector3(-1,1,1)),Vector3.ZERO))
	for k: float in [-1,1]:
		s.at(k*1.99,0,middle(kind,k>0),-k*PI/2)
		side(kind,k>0)
		s.pop()
	counter(kind)
	Extra.center(self,kind)
	if v: s.pop()
	molds = {}

## 会动的一件：make 里画的东西记到另一份网格上，由着色器绕 pivot 转、摆。mode 见 沿街室内.gdshaderinc 的 stir()，k 在 0～99
func alive(mode: int,k: float,pivot: Vector3,make: Callable) -> void:
	var keep := s
	s = Shaper.new()
	s.xf = keep.xf
	make.call()
	var made := s
	s = keep
	var o := keep.xf*pivot
	for name: String in made.surf:
		var from: Dictionary = made.surf[name]
		if name!="solid":   # 玻璃、叶子不动，照旧放回去
			var to := s._surface(-1 if name=="glass" else Shaper.LEAF)
			for part in from: to[part].append_array(from[part])
			continue
		if moving.is_empty(): moving = {p=PackedVector3Array(),n=PackedVector3Array(),c=PackedColorArray(),u=PackedVector2Array(),s=PackedVector2Array(),how=PackedFloat32Array()}
		for part in from: moving[part].append_array(from[part])
		var one := PackedFloat32Array([o.x,o.y,o.z,mode*100+clampf(k,0,99)])
		var how := PackedFloat32Array()
		how.resize(from.p.size()*4)
		for i in from.p.size(): for j in 4: how[i*4+j] = one[j]
		moving.how.append_array(how)

## 这儿冒热气，坐标跟着当前的画笔走
func steam(x: float,y: float,z: float,half := 0.16,tall := 0.55) -> void: if fine: haze.append([s.xf*Vector3(x,y,z),half,tall])

func stirred() -> Array:
	if moving.is_empty(): return []
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = moving.p
	a[Mesh.ARRAY_NORMAL] = moving.n
	a[Mesh.ARRAY_COLOR] = moving.c
	a[Mesh.ARRAY_TEX_UV] = moving.u
	a[Mesh.ARRAY_TEX_UV2] = moving.s
	a[Mesh.ARRAY_CUSTOM0] = moving.how
	return a

func _stir_mesh(a: Array,m: Material) -> Mesh:
	if a.is_empty(): return null
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],{},Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	mesh.surface_set_material(0,m)
	mesh.custom_aabb = mesh.get_aabb().grow(0.35)   # 转起来、摆起来会出去一点
	return mesh

func _haze_mesh(list: Array) -> Mesh:
	if list.is_empty(): return null
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var p := PackedVector3Array()
	var u := PackedVector2Array()
	var size := PackedVector2Array()
	for q in list: for corner: Vector2 in [Vector2(0,1),Vector2(1,1),Vector2(1,0),Vector2(0,1),Vector2(1,0),Vector2(0,0)]:
		p.append(q[0])
		u.append(corner)
		size.append(Vector2(q[1],q[2]))
	a[Mesh.ARRAY_VERTEX] = p
	a[Mesh.ARRAY_TEX_UV] = u
	a[Mesh.ARRAY_TEX_UV2] = size
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	mesh.surface_set_material(0,mist)
	mesh.custom_aabb = mesh.get_aabb().grow(0.8)
	return mesh

func surfaces() -> Dictionary:
	var out := {}
	for k: String in s.surf:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = s.surf[k].p
		a[Mesh.ARRAY_NORMAL] = s.surf[k].n
		a[Mesh.ARRAY_COLOR] = s.surf[k].c
		a[Mesh.ARRAY_TEX_UV] = s.surf[k].u
		a[Mesh.ARRAY_TEX_UV2] = s.surf[k].s
		var st := SurfaceTool.new()
		st.create_from_arrays(a)
		st.index()
		st.optimize_indices_for_cache()
		out[k] = st.commit_to_arrays()
	return out

func commit(made: Dictionary,coat: Material) -> Mesh:
	var mesh := ArrayMesh.new()
	for k in made:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,made[k],[],{},Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		var name: String = Shaper.SURFACES[k]
		mesh.surface_set_name(mesh.get_surface_count()-1,name)
		mesh.surface_set_material(mesh.get_surface_count()-1,coat if name=="实体" else load("res://资源/%s.tres" % name))
	return mesh

# ───────── 造型工具 ─────────
## 方块。每个面记着离面心多远，着色器照着把棱画成倒过角的样子，不用真的多搭面
static func _cube() -> void:
	var m := Shaper.new()
	for f in [{py=null,ny=null,pz=null,nz=null},{px=null,nx=null,py=null,ny=null},{px=null,nx=null,pz=null,nz=null,ny=null},{px=null,nx=null,pz=null,nz=null,py=null}]:
		m.box(-1,-1,-1,1,1,1,Shaper.PLAIN,Color.WHITE,f)
	_cp = m.surf.solid.p
	_cn = m.surf.solid.n
	for i in _cp.size():
		var q := _cp[i]
		_cu.append(Vector2(q.z,q.y) if i<12 else (Vector2(q.x,q.y) if i<24 else Vector2(q.x,q.z)))
	for i in range(0,_cp.size(),3):   # 镜像的店里，三角形要反着数
		for j: int in [i,i+2,i+1]:
			_fp.append(_cp[j])
			_fn.append(_cn[j])
			_fu.append(_cu[j])

func box(x: float,y: float,z: float,w: float,h: float,d: float,c: Color,mat := Shaper.PLAIN) -> void:
	var half := Vector3(w,h,d)/2
	var flip := s.xf.basis.determinant()<0
	var n := 30 if y<=0.001 else 36
	var to := s._surface(Shaper.PLAIN)
	to.p.append_array((s.xf*Transform3D(Basis.from_scale(half),Vector3(x,y+half.y,z))*(_fp if flip else _cp)).slice(0,n))
	to.n.append_array((Transform3D(s.xf.basis,Vector3.ZERO)*(_fn if flip else _cn)).slice(0,n))
	var tint := PackedColorArray()
	tint.resize(n)
	tint.fill(Color(c,mat/255.0))
	to.c.append_array(tint)
	var u := _fu if flip else _cu
	for q in [[0,12,Vector2(half.z,half.y)],[12,24,Vector2(half.x,half.y)],[24,n,Vector2(half.x,half.z)]]:
		to.u.append_array(Transform2D(Vector2(q[2].x,0),Vector2(0,q[2].y),Vector2.ZERO)*u.slice(q[0],q[1]))
		var size := PackedVector2Array()
		size.resize(q[1]-q[0])
		size.fill(q[2])
		to.s.append_array(size)

func tube(x: float,y: float,z: float,r: float,h: float,c: Color,n := 12,mat := Shaper.PLAIN) -> void:
	s.tube(Vector3(x,y,z),Vector3(x,y+h,z),r,r,n,mat,c,true)

func rod(a: Vector3,b: Vector3,r: float,c: Color,n := 8,mat := Shaper.METAL) -> void: s.tube(a,b,r,r,n,mat,c,true)

func lamp(x: float,y: float,z: float,w: float,d: float) -> void: box(x,y,z,w,0.035,d,LIGHT,Shaper.GLOW)

## 贴一幅画，朝 +Z。画在 工具/店贴画.py 里。mat 给 SHINE 就是亮着的屏幕、灯箱
func label(name: String,x: float,y: float,z: float,w: float,h: float,mat := PRINT,c := Color.WHITE) -> void:
	var r: Rect2 = Sheet.AT[name]
	var a := r.position
	var b := r.end
	if s.xf.basis.determinant()<0:   # 镜像的店里字不能反
		a.x = r.end.x
		b.x = r.position.x
	s.quad(Vector3(x-w/2,y,z),Vector3(x+w/2,y,z),Vector3(x+w/2,y+h,z),Vector3(x-w/2,y+h,z),Vector3.BACK,mat,c,PackedVector2Array([Vector2(a.x,b.y),b,Vector2(b.x,a.y),a]))

## 平躺着的画：地垫、桌上的书
func flat(name: String,x: float,y: float,z: float,w: float,d: float,mat := PRINT) -> void:
	s.push(Transform3D(Basis(Vector3.RIGHT,-PI/2),Vector3(x,y,z)))
	label(name,0,-d/2,0,w,d,mat)
	s.pop()

## 绕罐子一圈的贴纸
func sticker(name: String,x: float,y: float,z: float,r: float,h: float,n: int) -> void:
	var q: Rect2 = Sheet.AT[name]
	var flip := s.xf.basis.determinant()<0
	for i in n:
		var a := (i/float(n)-0.25)*TAU
		var b := ((i+1)/float(n)-0.25)*TAU
		var ua := q.position.x+q.size.x*(1-i/float(n) if flip else i/float(n))
		var ub := q.position.x+q.size.x*(1-(i+1)/float(n) if flip else (i+1)/float(n))
		var na := Vector3(sin(a),0,cos(a))
		var nb := Vector3(sin(b),0,cos(b))
		var o := Vector3(x,y,z)
		var up := Vector3.UP*h
		var t := s.xf.basis
		s._patch(s.xf*(o+na*r),s.xf*(o+nb*r),s.xf*(o+nb*r+up),s.xf*(o+na*r+up),(t*na).normalized(),(t*nb).normalized(),(t*nb).normalized(),(t*na).normalized(),Color.WHITE,PRINT,
			Vector2(ua,q.end.y),Vector2(ub,q.end.y),Vector2(ub,q.position.y),Vector2(ua,q.position.y),0.0)

## 软包：四面圆角、面子微鼓。中档用方块代替
func soft(x: float,y: float,z: float,w: float,h: float,d: float,c: Color,r := 0.04,puff := 0.0,mat := Shaper.WOOL) -> void:
	if not fine: return box(x,y,z,w,h,d,c,mat)
	var k := 1.0
	if s.xf.basis.determinant()<0:
		s.push(Transform3D(Basis.from_scale(Vector3(-1,1,1)),Vector3.ZERO))
		k = -1.0
	Shapes.cushion(s,k*x-w/2,y,z-d/2,k*x+w/2,y+h,z+d/2,r,mat,c,puff)
	if k<0: s.pop()

## 同样的东西只搭一次，以后整块盖。key 要把颜色、尺寸都写进去
func mold(key: String,x: float,y: float,z: float,make: Callable) -> void: turned(key,x,y,z,Basis.IDENTITY,make)

func turned(key: String,x: float,y: float,z: float,turn: Basis,make: Callable) -> void:
	var flip := s.xf.basis.determinant()<0
	var mirror := Transform3D(Basis.from_scale(Vector3(-1 if flip else 1,1,1)),Vector3.ZERO)
	if flip: key += "镜"
	if not molds.has(key):
		var keep := s
		s = Shaper.new()
		s.xf = mirror
		make.call()
		molds[key] = s.surf
		s = keep
	var t := s.xf*Transform3D(turn,Vector3(x,y,z))*mirror
	var only := Transform3D(t.basis,Vector3.ZERO)
	for k: String in molds[key]:
		var from: Dictionary = molds[key][k]
		var to := s._surface(-1 if k=="glass" else (Shaper.LEAF if k=="two" else Shaper.PLAIN))
		to.p.append_array(t*(from.p as PackedVector3Array))
		to.n.append_array(only*(from.n as PackedVector3Array))
		to.c.append_array(from.c)
		to.u.append_array(from.u)
		to.s.append_array(from.s)

## 放样：一圈圈截面连成壳，法线按相邻的点算，看着是圆的。ring 每圈点数一样
func loft(rings: Array,c: Color,mat := Shaper.PLAIN,closed := true) -> void:
	var m: int = rings[0].size()
	var normals := []
	for j in rings.size():
		var mid := Vector3.ZERO
		for q: Vector3 in rings[j]: mid += q/m
		var row := []
		var facing := 0.0
		var below: Array = rings[maxi(j-1,0)]
		var above: Array = rings[mini(j+1,rings.size()-1)]
		for i in m:
			var a: Vector3 = rings[j][(i+1)%m if closed else mini(i+1,m-1)]-rings[j][(i-1+m)%m if closed else maxi(i-1,0)]
			var n := a.cross(above[i]-below[i]).normalized()
			facing += n.dot(rings[j][i]-mid)
			row.append(n)
		if facing<0: for i in m: row[i] = -row[i]   # 整圈一起定里外，褶子深的地方才不会翻面
		normals.append(row)
	for j in rings.size()-1:
		for i in (m if closed else m-1):
			var k := (i+1)%m
			var p := [rings[j][i],rings[j][k],rings[j+1][k],rings[j+1][i]]
			var n := [normals[j][i],normals[j][k],normals[j+1][k],normals[j+1][i]]
			# patch() 只看头一个点的法线定正反，扁截面的尖上会看反：换最拿得准的那个点打头
			var face: Vector3 = (p[2]-p[0]).cross(p[3]-p[1])
			if face.dot(n[0]+n[1]+n[2]+n[3])<0: face = -face
			var b := 0
			for q in 4: if face.dot(n[q])>face.dot(n[b]): b = q
			s.patch(p[b],p[(b+1)%4],p[(b+2)%4],p[(b+3)%4],n[b],n[(b+1)%4],n[(b+2)%4],n[(b+3)%4],c,mat)

static func ring(o: Vector3,rx: float,rz: float,n: int,wave := 0.0) -> Array:
	var out := []
	for i in n:
		var a := i*TAU/n
		var k := 1+wave*sin(a*4+o.y*3)
		out.append(o+Vector3(cos(a)*rx*k,0,sin(a)*rz*k))
	return out

## 一片叶子，对折一点、往下垂，两面都看得见
func frond(p: Vector3,d: Vector3,l: float,w: float,c: Color,droop := 0.25) -> void:
	d = d.normalized()
	var side := d.cross(Vector3.UP)
	side = Vector3.RIGHT if side.length()<0.1 else side.normalized()
	var up := side.cross(d).normalized()
	var mid := p+d*l*0.45
	var tip := p+d*l-Vector3.UP*l*droop
	for k: float in [1,-1]: s.patch(p,mid-side*w/2+up*w*0.18,tip,mid+side*w/2+up*w*0.18,up*k,(up*k-side*0.35).normalized(),up*k,(up*k+side*0.35).normalized(),c,Shaper.PLAIN)

# ───────── 货 ─────────
const SIZE := {"盒":Vector3(0.128,0.17,0.065),"袋":Vector3(0.13,0.18,0.07),"罐":Vector3(0.078,0.112,0.078),"瓶":Vector3(0.07,0.215,0.07),"酒":Vector3(0.092,0.208,0.092),"药":Vector3(0.125,0.075,0.055),
	"本":Vector3(0.125,0.17,0.022),"卡":Vector3(0.115,0.184,0.02),"茶":Vector3(0.10,0.13,0.10),"封":Vector3(0.12,0.172,0.024),"烟":Vector3(0.056,0.09,0.024),"壳":Vector3(0.088,0.168,0.014)}

## 一件货，底面正中在原点，正面朝 +Z。样子由名字头一个字定，画由整个名字定
func goods(name: String,x: float,y: float,z: float,k := 1.0) -> void:
	mold("货%s%.2f" % [name,k],x,y,z,_goods.bind(name,k))

func _goods(name: String,k: float) -> void:
	var q: Vector3 = SIZE[name[0]]*k
	var c: Color = Sheet.TONE[name]
	match name[0]:
		"袋":   # 枕头包：上下封口压扁，肚子鼓
			var r: Rect2 = Sheet.AT[name]
			var flip := s.xf.basis.determinant()<0
			var rows := []
			for j in 5:
				var v := [0.0,0.10,0.5,0.88,1.0][j] as float
				var deep := [0.10,0.62,1.0,0.62,0.06][j]*q.z*0.5 as float
				var line := []
				for i in 5:
					var u := i/4.0
					var bulge := [0.12,0.82,1.0,0.82,0.12][i] as float
					line.append([Vector3((u-0.5)*q.x*(1.0-0.05*float(j in [1,2,3])),v*q.y,deep*bulge),Vector3((u-0.5)*1.5,(v-0.5)*0.9,1).normalized(),
						Vector2(r.position.x+r.size.x*(1-u if flip else u),r.end.y-r.size.y*v)])
				rows.append(line)
			var t := s.xf.basis
			for j in 4:
				for i in 4:
					var e: Array = rows[j][i]
					var f: Array = rows[j][i+1]
					var g: Array = rows[j+1][i+1]
					var h: Array = rows[j+1][i]
					s._patch(s.xf*e[0],s.xf*f[0],s.xf*g[0],s.xf*h[0],t*e[1],t*f[1],t*g[1],t*h[1],Color.WHITE,PRINT,e[2],f[2],g[2],h[2],0.0)
			var b := q.x*0.48
			s.quad(Vector3(-b,0,0),Vector3(b,0,0),Vector3(b,q.y*0.5,-q.z*0.5),Vector3(-b,q.y*0.5,-q.z*0.5),Vector3(0,-0.5,-1).normalized(),Shaper.PLAIN,c)
			s.quad(Vector3(-b,q.y*0.5,-q.z*0.5),Vector3(b,q.y*0.5,-q.z*0.5),Vector3(b,q.y,0),Vector3(-b,q.y,0),Vector3(0,0.6,-0.8).normalized(),Shaper.PLAIN,c)
		"罐","茶":
			var r := q.x/2
			sticker(name,0,0.004*k,0,r,q.y-0.008*k,10)
			if name[0]=="罐": s.lathe(Vector3.ZERO,[[r,q.y-0.004*k],[r*0.88,q.y],[0,q.y-0.003*k]],10,Shaper.METAL,Color("c9d0d2"))
			else: s.lathe(Vector3.ZERO,[[r*1.04,q.y-0.03*k],[r*1.04,q.y-0.004*k],[r*0.9,q.y],[0,q.y]],10,Shaper.GLOSS,c.darkened(0.3))
		"瓶":
			var r := q.x/2
			var body := c.lerp(Color("dfeef2"),0.72) if name in ["瓶·矿泉水","瓶·苏打"] else c.darkened(0.12)
			if name in ["瓶·洗发","瓶·护发","瓶·沐浴","瓶·精油"]:   # 按压瓶
				s.lathe(Vector3.ZERO,[[r,0],[r,q.y*0.66],[r*0.8,q.y*0.73],[r*0.3,q.y*0.76],[r*0.3,q.y*0.86],[0,q.y*0.86]],8,Shaper.GLOSS,c.lightened(0.12))
				box(0,q.y*0.86,r*0.35,r*0.5,q.y*0.05,r*1.5,CREAM,Shaper.GLOSS)
				sticker(name,0,q.y*0.14,0,r*1.02,q.y*0.4,8)
			else:
				s.lathe(Vector3.ZERO,[[r*0.9,0],[r,q.y*0.05],[r*0.96,q.y*0.62],[r*0.42,q.y*0.86],[r*0.42,q.y*0.91]],7,Shaper.GLOSS,body)
				s.lathe(Vector3.ZERO,[[r*0.5,q.y*0.90],[r*0.5,q.y*0.99],[0,q.y]],6,Shaper.PLAIN,c if body.get_luminance()>0.6 else CREAM)
				sticker(name,0,q.y*0.24,0,r*1.02,q.y*0.32,8)
		"本","封":
			box(0,0,0,q.x,q.y,q.z,c.darkened(0.15))
			box(0.003,0.004,0,q.x,q.y-0.008,q.z*0.7,Color("efe8d6"))
			label(name,0,0,q.z/2+0.001,q.x,q.y)
		"卡","壳":
			box(0,0,0,q.x,q.y,q.z*0.3,c.darkened(0.2))
			label(name,0,0,q.z*0.15+0.001,q.x,q.y)
		_:
			box(0,0,0,q.x,q.y,q.z,c.darkened(0.08))
			label(name,0,0,q.z/2+0.001,q.x,q.y)

## 一层货：同一种摆三四个面，再换下一种。gap 处留空，给能拿走的那件
func row(names: Array,x0: float,x1: float,y: float,z: float,turn := 0,k := 1.0,gap := 99.0) -> void:
	var x := x0
	var n := turn
	while true:
		var name: String = names[posmod(n*3+turn,names.size())]
		var w: float = SIZE[name[0]].x*k+0.008
		for i in 3 if w>0.1 else 4:
			if x+w>x1: return
			if absf(x+w/2-gap)>0.13: goods(name,x+w/2,y,z,k)
			x += w
		n += 1

const STOCK := {
	"零食":[["袋·薯片","袋·瓜子","袋·虾条","袋·花生","袋·锅巴","袋·奶糖","袋·牛肉干"],["盒·麦香酥","盒·威化","盒·蛋黄派","盒·燕麦","盒·果冻"],["罐·八宝粥","罐·黄桃","罐·奶粉","罐·午餐肉","罐·核桃露"],["盒·方便面","盒·芝麻糊","盒·奶茶粉","袋·奶豆腐","袋·牛肉干"],["瓶·酱油","瓶·陈醋","瓶·胡麻油","罐·午餐肉"]],
	"饮料":[["瓶·矿泉水","瓶·绿茶","瓶·红茶","瓶·橙汁","瓶·苏打"],["瓶·橙汁","瓶·苏打","瓶·红茶","瓶·矿泉水"],["罐·可乐","罐·凉茶","罐·啤酒","罐·核桃露"],["罐·啤酒","罐·可乐","罐·八宝粥"],["瓶·绿茶","瓶·矿泉水","瓶·红茶"]],
	"药品":[["药·感冒灵","药·板蓝根","药·布洛芬","药·维C","药·消食片","药·创可贴","药·润喉","药·钙片"]],
	"文具":[["本0","本1","本2","本3","本4","本5"],["卡0","卡1","卡2","卡3"],["卡4","卡5","卡6","卡7"],["本3","本5","本0","本2"],["本4","本1","卡2","本5"]],
	"宠物":[["袋·猫粮","袋·狗粮","袋·猫砂","袋·冻干","袋·小鱼干"],["袋·小鱼干","袋·冻干"],["罐·午餐肉","袋·小鱼干"],["袋·狗粮","袋·猫粮"],["袋·猫砂","袋·猫粮"]],
	"洗护":[["瓶·洗发","瓶·护发","瓶·沐浴","瓶·精油"],["瓶·精油","瓶·护发"],["瓶·沐浴","瓶·洗发"],["瓶·护发","瓶·洗发","瓶·精油"],["瓶·洗发","瓶·沐浴"]]}
## 能拿走的那件单摆着，架上给它让出一截：[右侧?, 沿墙]，和 沿街店面.gd 的 GOODS 对上，都在第四层
const GAP := {0:[[false,0.7],[true,-0.6]],2:[[false,0.7]],3:[[true,0.5]],15:[[true,0.5]],24:[[true,0.5]]}

func shelf(width: float,cold: bool,kind: int,right: bool,theme: String) -> void:
	var frame := Color("d9dcdc") if cold else Color("3b4247")
	box(0,0,0.02,width,2.12,0.04,Color("b9c4c9") if cold else WOOD.lerp(CREAM,0.35),Shaper.METAL if cold else Shaper.WOOD)
	box(0,0,0.26,width,0.17,0.50,frame.darkened(0.25))
	box(0,1.92,0.28,width,0.20,0.54,accent)
	box(0,1.905,0.28,width+0.02,0.016,0.56,accent.darkened(0.35))
	var gap := 99.0
	for q in GAP.get(kind,[]): if q[0]==right: gap = q[1]
	for i in 5:
		var y := 0.19+i*0.345
		box(0,y,0.28,width-0.02,0.024,0.48,Color("eceae2"))
		box(0,y-0.012,0.527,width-0.02,0.042,0.012,accent.lightened(0.3))
		label("远·"+theme,-width/4,y+0.024,0.22,width/2-0.04,0.21)
		label("远·"+theme,width/4,y+0.024,0.22,width/2-0.04,0.21)
		if not fine: continue
		var names: Array = STOCK[theme][i%STOCK[theme].size()]
		if theme=="药品":
			row(names,-width/2+0.07,width/2-0.07,y+0.024,0.44,i*2+variant,1.0,gap if i==3 else 99.0)
			row(names,-width/2+0.07,width/2-0.07,y+0.1,0.43,i*2+variant,1.0,gap if i==3 else 99.0)
		else: row(names,-width/2+0.07,width/2-0.07,y+0.024,0.42,i+variant*2,1.12 if theme in ["文具","宠物"] else 1.0,gap if i==3 else 99.0)
		for j in floori(width/0.42): label("价%d" % ((j*5+i+variant)%6),-width/2+0.3+j*0.42,y-0.012,0.5345,0.075,0.036)
	for j in 5:
		var x := (j-2)*(width-0.045)/4
		box(x,0,0.05,0.045,2.1,0.07,frame,Shaper.METAL if cold else Shaper.PLAIN)
		if cold or absf(j-2)==2: box(x,0.16,0.3,0.03 if absf(j-2)==2 else 0.012,1.76,0.46,frame)
	lamp(0,1.885,0.47,width-0.1,0.05)
	if not cold: return
	for j in 4:   # 冷柜的玻璃门：细框、长拉手
		var x := (j-1.5)*(width-0.05)/4
		var w := (width-0.05)/4
		for k: float in [-1,1]: box(x+k*(w/2-0.02),0.19,0.555,0.034,1.72,0.026,Color("2f363b"))
		for k in 2: box(x,0.19+k*1.68,0.555,w-0.03,0.04,0.026,Color("2f363b"))
		s.glass(Vector3(x-w/2+0.03,0.23,0.556),Vector3(x+w/2-0.03,0.23,0.556),Vector3(x+w/2-0.03,1.87,0.556),Vector3(x-w/2+0.03,1.87,0.556),Vector3.BACK)
		if fine: rod(Vector3(x+w/2-0.07,0.75,0.592),Vector3(x+w/2-0.07,1.35,0.592),0.011,STEEL)

# ───────── 柜台和后墙 ─────────
func counter(kind: int) -> void:
	var top := Color("4a4644") if kind in [6,7,16,21] else (Color("c9d0d2") if kind in [5,20] else Color("efece4"))
	var glassy := kind in [0,2,11,12]
	box(0,0,-6.95,1.86,0.09,0.50,INK)
	if glassy:   # 半截玻璃柜，里头摆着小件
		box(0,0.09,-6.95,1.94,0.36,0.57,accent)
		box(0,0.45,-7.2,1.94,0.5,0.06,WOOD,Shaper.WOOD)
		for k: float in [-1,1]:
			box(k*0.955,0.45,-6.95,0.03,0.5,0.57,STEEL,Shaper.METAL)
		box(0,0.45,-6.93,1.9,0.012,0.5,CREAM)
		box(0,0.69,-6.98,1.9,0.012,0.36,Color("dfe9ee"))
		s.glass(Vector3(-0.94,0.45,-6.665),Vector3(0.94,0.45,-6.665),Vector3(0.94,0.95,-6.665),Vector3(-0.94,0.95,-6.665),Vector3.BACK)
		lamp(0,0.925,-6.7,1.86,0.02)
		if fine:
			for j in 2:
				var x := -0.86
				var i := 0
				while x<0.86:
					match kind:
						0: goods("烟%d" % ((i/3+j*3)%6),x+0.03,0.462+j*0.24,-6.80-j*0.05,1.5)
						2: goods(STOCK["药品"][0][(i/2+j*4)%8],x+0.06,0.462+j*0.24,-6.80-j*0.05)
						11: goods("壳%d" % ((i+j*3)%8),x+0.05,0.462+j*0.24,-6.80-j*0.05)
						12: _box_jewel(x+0.05,0.462+j*0.24,-6.80-j*0.05,i+j)
					x += [0.092,0,0.135,0,0,0,0,0,0,0,0,0.105,0.16][kind]
					i += 1
	else:
		box(0,0.09,-6.95,1.94,0.86,0.57,WOOD if not kind in [5,20] else STEEL,Shaper.WOOD if not kind in [5,20] else Shaper.METAL)
		match (0 if kind in [6,16,21,8,10,14,17] else (1 if kind in [5,20,1,13] else 2)):
			0:   # 竖木条
				box(0,0.1,-6.655,1.9,0.82,0.02,accent.darkened(0.25))
				for j in (31 if fine else 8): box((j-(15 if fine else 3.5))*(0.0605 if fine else 0.24),0.1,-6.635,0.034 if fine else 0.12,0.82,0.03,WOOD.lerp(accent,0.35),Shaper.WOOD)
			1:   # 小方砖贴面
				box(0,0.1,-6.655,1.92,0.82,0.03,accent.lerp(CREAM,0.15),Shaper.WALL_TILE)
			2:   # 四扇线条门板
				for j in 4:
					box((j-1.5)*0.48,0.12,-6.65,0.46,0.78,0.03,accent,Shaper.GLOSS)
					for k: float in [-1,1]:
						box((j-1.5)*0.48+k*0.185,0.15,-6.632,0.05,0.72,0.014,accent.lightened(0.1),Shaper.GLOSS)
						box((j-1.5)*0.48,0.505+k*0.335,-6.632,0.42,0.05,0.014,accent.lightened(0.1),Shaper.GLOSS)
	box(0,0.95,-6.95,2,0.055,0.68,top,Shaper.GLOSS)
	if not fine: return box(0.45,1.02,-6.94,0.42,0.42,0.04,INK)
	# 收银机：屏幕背对客人，屏亮的那面朝店员；客人这面是副屏
	box(0.47,1.005,-6.97,0.22,0.02,0.20,INK)
	rod(Vector3(0.47,1.02,-6.98),Vector3(0.47,1.17,-7.0),0.022,INK,8,Shaper.PLAIN)
	s.push(Transform3D(Basis(Vector3.RIGHT,-0.12),Vector3(0.47,1.15,-6.97)))
	soft(0,0,0,0.42,0.28,0.035,INK,0.012,0.0,Shaper.GLOSS)
	label("收银",0,0.02,0.0185,0.385,0.24,SHINE)
	s.pop()
	box(0.40,1.005,-7.17,0.36,0.018,0.12,Color("30383d"))
	for j in 3: for i in 10: box(0.40+(i-4.5)*0.033,1.023,-7.205+j*0.034,0.026,0.008,0.026,Color("dfe3e4"))
	label("收款码",-0.34,1.015,-6.70,0.105,0.142)   # 立牌
	box(-0.34,1.005,-6.71,0.112,0.155,0.012,Color("eef2f0"),Shaper.GLOSS)
	box(-0.34,1.005,-6.72,0.12,0.012,0.07,Color("eef2f0"),Shaper.GLOSS)
	soft(0.10,1.005,-6.98,0.15,0.115,0.19,Color("2f363b"),0.018,0.0,Shaper.GLOSS)   # 小票机，吐着半截小票
	s.quad(Vector3(0.055,1.115,-6.93),Vector3(0.145,1.115,-6.93),Vector3(0.145,1.19,-6.90),Vector3(0.055,1.19,-6.90),Vector3(0,0.3,1).normalized(),Shaper.PLAIN,Color("fbfaf4"))
	s.push(Transform3D(Basis(Vector3.RIGHT,-0.5),Vector3(-0.12,1.02,-6.82)))   # 刷卡机
	soft(0,0,0,0.085,0.026,0.17,Color("3a444b"),0.01,0.0,Shaper.GLOSS)
	box(0,0.027,-0.035,0.066,0.002,0.07,Color("8fc8d8"),Shaper.GLOW)
	for i in 9: box((i%3-1)*0.021,0.027,0.022+i/3*0.018,0.014,0.004,0.011,Color("e8ecec"))
	s.pop()
	match kind:
		0,3,15,18,24:   # 一罐棒棒糖
			s.lathe(Vector3(-0.72,1.005,-6.86),[[0.055,0],[0.065,0.02],[0.065,0.10],[0.05,0.13]],12,Shaper.GLOSS,Color("c4dce2"))
			for i in 9:
				var q := Vector3(cos(i*2.4),0,sin(i*2.4))*0.05
				rod(Vector3(-0.72,1.03,-6.86)+q*0.4,Vector3(-0.72,1.19+i%3*0.015,-6.86)+q,0.003,CREAM,4,Shaper.PLAIN)
				s.ell(Vector3(-0.72,1.20+i%3*0.015,-6.86)+q,Vector3.ONE*0.019,8,5,Shaper.GLOSS,[Color("d8405a"),Color("f0a83a"),Color("6ab04a")][i%3])
		4,10,14,16,21,9: vase(-0.72,1.005,-6.88)
		6:   # 咖啡机，摞着的杯
			soft(-0.62,1.005,-7.05,0.42,0.36,0.34,Color("c9d0d2"),0.03,0.0,Shaper.METAL)
			steam(-0.62,1.16,-6.78,0.09,0.32)
			box(-0.62,1.05,-6.90,0.36,0.17,0.08,INK)
			box(-0.62,1.03,-6.84,0.36,0.02,0.16,STEEL,Shaper.METAL)
			for k: float in [-1,1]:
				tube(-0.62+k*0.09,1.17,-6.86,0.03,0.05,INK,10)
				rod(Vector3(-0.62+k*0.09,1.19,-6.84),Vector3(-0.62+k*0.09,1.17,-6.70),0.013,INK,8,Shaper.PLAIN)
			for i in 3: cup(-0.75+i*0.13,1.37,-7.05)
		_:   # 招财猫
			mold("招财猫",-0.72,1.005,-6.86,func():
				var gold := Color("e8b83a")
				s.ell(Vector3(0,0.065,0),Vector3(0.06,0.07,0.05),14,8,Shaper.GLOSS,gold)
				s.ell(Vector3(0,0.155,0.005),Vector3(0.05,0.044,0.043),14,8,Shaper.GLOSS,gold)
				for k: float in [-1,1]:
					s.tube(Vector3(k*0.03,0.185,0),Vector3(k*0.036,0.222,0),0.018,0.002,8,Shaper.GLOSS,gold,true)
					s.ell(Vector3(k*0.018,0.16,0.044),Vector3(0.005,0.007,0.004),6,4,Shaper.PLAIN,INK)
				s.lathe(Vector3(0,0.112,0),[[0.045,0],[0.048,0.008],[0.045,0.014]],14,Shaper.PLAIN,Color("b8281e"))
				s.ell(Vector3(0,0.07,0.05),Vector3(0.022,0.032,0.008),10,6,Shaper.GLOSS,Color("f6e6b0")))
			alive(6,0,Vector3(-0.665,1.085,-6.85),func():   # 招手的那只胳膊
				rod(Vector3(-0.665,1.085,-6.85),Vector3(-0.652,1.185,-6.84),0.017,Color("e8b83a"),8,Shaper.GLOSS)
				s.ell(Vector3(-0.652,1.195,-6.84),Vector3(0.02,0.022,0.02),8,6,Shaper.GLOSS,Color("e8b83a")))

func _box_jewel(x: float,y: float,z: float,n: int) -> void:
	var gold := Color("e2b84a") if n%3 else Color("d8dde0")
	box(x,y,z,0.10,0.035,0.09,Color("3a2a36") if n%2 else CREAM,Shaper.WOOL)
	if n%2: mold("戒指%d" % (n%3),x,y+0.055,z,func():
		var pts := []
		for i in 11: pts.append(Vector3(cos(i*TAU/10)*0.018,sin(i*TAU/10)*0.018,0))
		s.path(pts,0.0034,3,Shaper.METAL,gold)
		s.ell(Vector3(0,0.022,0),Vector3(0.006,0.005,0.006),6,4,Shaper.GLOSS,Color("e8f4fa")))
	else: mold("镯%d" % (n%3),x,y+0.04,z,func():
		var pts := []
		for i in 13: pts.append(Vector3(cos(i*TAU/12)*0.034,0,sin(i*TAU/12)*0.034))
		s.path(pts,0.005,4,Shaper.METAL,gold))

## 后墙：各家的大牌子，旁边是空调、挂钟、灭火器，底下按行当摆些家什
func rear(kind: int) -> void:
	if kind in [9,11,13]:
		box(0,2.26,-7.88,1.98,.36,.04,WOOD.darkened(.4),Shaper.WOOD)
		box(0,2.275,-7.857,1.95,.33,.006,Color("253c4a"))
	box(0,1.545,-7.885,2.66,0.665,0.03,WOOD.darkened(0.45),Shaper.WOOD)
	label("牌%d" % kind,0,1.565,-7.868,2.6,0.623,SHINE if kind in [5,6,7] else PRINT)
	box(0,2.215,-7.86,2.7,0.03,0.07,accent.darkened(0.3))
	if fine: lamp(0,2.205,-7.84,2.6,0.02)
	if not fine: return
	# 空调
	soft(1.55,2.42,-7.79,0.82,0.28,0.2,Color("f1f1ec"),0.035,0.0,Shaper.GLOSS)
	box(1.55,2.435,-7.69,0.72,0.05,0.012,Color("c9cfd0"))
	for i in 3: box(1.55,2.442+i*0.014,-7.682,0.70,0.003,0.006,Color("8a9498"))
	box(1.80,2.55,-7.688,0.07,0.018,0.004,Color("7fe0b8"),Shaper.GLOW)
	# 挂钟
	s.tube(Vector3(-1.55,2.42,-7.9),Vector3(-1.55,2.42,-7.85),0.165,0.155,24,Shaper.GLOSS,INK,true)
	s.tube(Vector3(-1.55,2.42,-7.85),Vector3(-1.55,2.42,-7.849),0.147,0.147,24,Shaper.PLAIN,Color("fbf8ee"),true)
	label("钟面",-1.55,2.42-0.10,-7.848,0.2,0.2)
	# 灭火器
	s.lathe(Vector3(-1.80,0,-7.72),[[0.07,0],[0.075,0.02],[0.075,0.36],[0.05,0.42],[0.025,0.44],[0.025,0.48]],14,Shaper.GLOSS,Color("b5281c"))
	box(-1.80,0.48,-7.70,0.03,0.025,0.10,INK)
	s.path([Vector3(-1.80,0.47,-7.66),Vector3(-1.73,0.42,-7.63),Vector3(-1.72,0.2,-7.64)],0.011,6,Shaper.PLAIN,INK)
	label("价2",-1.80,0.2,-7.643,0.08,0.09,PRINT,Color("f4d8d0"))
	# 墙上一截矮柜：烟酒摆酒，药店摆药，茶叶店摆茶，别家放杂物
	box(0,0,-7.80,2.9,0.90,0.2,WOOD.lerp(accent,0.3),Shaper.WOOD)
	for i in 6: box((i-2.5)*0.48,0.07,-7.695,0.46,0.78,0.014,WOOD.lerp(accent,0.2),Shaper.WOOD)
	box(0,0.90,-7.79,2.94,0.03,0.24,CREAM,Shaper.GLOSS)
	if kind in [19]: return
	var line := []
	match kind:
		0: line = ["酒·枕河春","酒·云上","酒·雪原","酒·北疆"]
		2: line = STOCK["药品"][0]
		3,18,24: line = ["本0","本3","本2","本5","本1"]
		4,8,9,10,12,13,14,17,20,22,23: line = []
		15: line = STOCK["宠物"][0]
		16: line = ["封0","封3","封5","封8","封10"]
		21: line = ["茶0","茶1","茶2","茶3"]
		_: line = ["瓶·酱油","瓶·陈醋","罐·八宝粥","罐·凉茶"]
	if line: row(line,-1.4,1.4,0.93,-7.76)
	else:
		for i in 4: soft(-1.2+i*0.32,0.93,-7.79,0.26,0.17,0.17,[Color("d8cbb0"),accent.lightened(0.25),Color("b9a888"),CREAM][i],0.012)
		vase(1.2,0.93,-7.79)

func vase(x: float,y: float,z: float) -> void:
	mold("花瓶",x,y,z,func():
		s.lathe(Vector3.ZERO,[[0.035,0],[0.055,0.03],[0.06,0.07],[0.032,0.13],[0.038,0.15],[0.028,0.15]],14,Shaper.GLOSS,Color("dfe6e2"))
		for i in 7:
			var d := Vector3(cos(i*2.4)*0.45,1,sin(i*2.4)*0.45).normalized()
			var tip := Vector3(0,0.13,0)+d*(0.15+i%3*0.03)
			rod(Vector3(0,0.12,0),tip,0.003,Color("5a8a4c"),4,Shaper.PLAIN)
			frond(Vector3(0,0.13,0)+d*0.05,d+Vector3(0.3*sin(i),0,0.3*cos(i)),0.11,0.032,Color("5f9150"))
			if i%2==0: s.ell(tip,Vector3(0.024,0.019,0.024),8,5,Shaper.PLAIN,[Color("e8b0b8"),Color("f4ecd8"),Color("d8606a")][i/2%3])
		pass)

func plant(x: float,z: float,k := 1.0) -> void:
	mold("绿植%.1f%s" % [k,fine],x,0,z,func():
		s.lathe(Vector3.ZERO,[[0.12*k,0],[0.17*k,0.30*k],[0.18*k,0.31*k],[0.18*k,0.34*k],[0.155*k,0.34*k],[0.15*k,0.30*k]],16 if fine else 8,Shaper.GLOSS,CREAM)
		s.tube(Vector3(0,0.29*k,0),Vector3(0,0.30*k,0),0.15*k,0.15*k,12 if fine else 6,Shaper.PLAIN,Color("4a3626"),true)
		for i in (22 if fine else 6):
			var a := i*2.4
			var lean := 0.25+0.55*(i%5)/5.0
			var l := (0.95-lean*0.35+i%3*0.09)*k
			var d := Vector3(cos(a)*lean,1,sin(a)*lean).normalized()
			frond(Vector3(cos(a)*0.04*k,0.29*k,sin(a)*0.04*k),d,l,0.12*k,Color("4f8246").lightened((i*7%5)*0.045),0.12+lean*0.35)
		pass)

# ───────── 反复用到的家具 ─────────
func bottle(x: float,y: float,z: float,i: int) -> void:
	if fine: goods(["瓶·洗发","瓶·护发","瓶·精油","瓶·沐浴"][posmod(i,4)],x,y,z,1.05)

func cup(x: float,y: float,z: float) -> void:
	mold("杯",x,y,z,func():
		s.lathe(Vector3.ZERO,[[0.030,0],[0.040,0.012],[0.044,0.09],[0.040,0.09],[0.037,0.02],[0,0.018]],10,Shaper.GLOSS,CREAM)
		s.path([Vector3(0.041,0.07,0),Vector3(0.066,0.066,0),Vector3(0.068,0.036,0),Vector3(0.041,0.024,0)],0.006,4,Shaper.GLOSS,CREAM))

func stool(x: float,z: float,height: float) -> void:
	if not fine:
		tube(x,0,z,0.045,height-0.08,STEEL,6)
		return tube(x,height-0.075,z,0.21,0.075,accent,8)
	mold("凳%.2f%s" % [height,accent.to_html()],x,0,z,func():
		s.lathe(Vector3.ZERO,[[0.215,0],[0.21,0.018],[0.06,0.045],[0.032,0.09],[0.030,height-0.09],[0.07,height-0.07]],20,Shaper.METAL,Color("b4bcc0"))
		s.lathe(Vector3(0,height-0.08,0),[[0.17,0],[0.205,0.015],[0.212,0.045],[0.195,0.072],[0.12,0.082],[0,0.084]],22,Shaper.GLOSS,accent)
		if height>0.6:   # 高凳有一圈踏脚
			var pts := []
			for i in 17: pts.append(Vector3(cos(i*TAU/16)*0.17,0.26,sin(i*TAU/16)*0.17))
			s.path(pts,0.011,6,Shaper.METAL,STEEL)
			for i in 3: rod(Vector3(0,0.26,0),Vector3(cos(i*TAU/3)*0.17,0.26,sin(i*TAU/3)*0.17),0.009,STEEL,6)
		pass)

func table(hot: bool) -> void:
	if not fine:
		box(0,0,0,0.2,0.72,0.4,INK)
		box(0,0.72,0,1.24,0.08,1.14,WOOD,Shaper.WOOD)
	else:
		for k: float in [-1,1]:   # 铸铁桌脚
			box(0,0,k*0.33,0.62,0.035,0.07,INK)
			box(0,0.035,k*0.33,0.07,0.68,0.07,INK)
		box(0,0.68,0,1.0,0.045,0.8,INK)
		box(0,0.725,0,1.24,0.045,1.14,WOOD,Shaper.WOOD)
		box(0,0.77,0,1.20,0.03,1.10,WOOD.lightened(0.12) if not hot else Color("57504c"),Shaper.WOOD if not hot else Shaper.GLOSS)
	for k: float in [-1,1]:
		if hot:   # 卡座
			box(k*0.94,0,0,0.42,0.12,1.26,INK)
			soft(k*0.94,0.12,0,0.44,0.24,1.3,accent.darkened(0.12),0.03,0.0,Shaper.GLOSS)
			soft(k*0.93,0.34,0,0.44,0.14,1.28,accent,0.05,0.02,Shaper.GLOSS)
			for j in (4 if fine else 1): soft(k*1.105,0.46,(j-1.5)*0.32 if fine else 0.0,0.12,0.60,0.33 if fine else 1.28,accent,0.045,0.0,Shaper.GLOSS)
			if fine: box(k*1.13,1.05,0,0.10,0.03,1.3,WOOD,Shaper.WOOD)
		else:
			stool(k*0.91,0,0.48)
		if fine:
			cup(k*0.46,0.8,0.36)
			for j in 2: rod(Vector3(k*0.27,0.806,-0.32-j*0.018),Vector3(k*0.50,0.806,-0.33-j*0.012),0.004,Color("6a3a24"),5,Shaper.WOOD)
			mold("碟",k*0.16,0.8,0.40,func(): s.lathe(Vector3.ZERO,[[0.035,0],[0.062,0.014],[0.058,0.016],[0,0.006]],14,Shaper.GLOSS,CREAM))
	if fine and not hot:   # 醋壶、辣椒罐、筷筒、纸巾盒挤在靠墙那头
		goods("瓶·陈醋",-0.12,0.8,-0.45,0.72)
		mold("辣椒罐",0.02,0.8,-0.46,func():
			s.lathe(Vector3.ZERO,[[0.035,0],[0.045,0.02],[0.045,0.065],[0.036,0.08]],14,Shaper.GLOSS,Color("a8281a"))
			s.lathe(Vector3(0,0.08,0),[[0.04,0],[0.03,0.018],[0.008,0.022],[0.01,0.034],[0,0.036]],14,Shaper.METAL,STEEL))
		tube(0.14,0.8,-0.46,0.036,0.11,Color("8a5a34"),12,Shaper.WOOD)
		for i in 7: rod(Vector3(0.14,0.82,-0.46)+Vector3(cos(i*2.4),0,sin(i*2.4))*0.014,Vector3(0.14,1.0+i%3*0.008,-0.46)+Vector3(cos(i*2.4),0,sin(i*2.4))*0.027,0.0035,Color("c99a62"),4,Shaper.WOOD)
		soft(0.30,0.8,-0.46,0.13,0.07,0.09,accent,0.012,0.0,Shaper.GLOSS)
		box(0.30,0.869,-0.46,0.08,0.012,0.03,Color("fbfaf4"))
	if hot:
		if not fine:
			tube(0,0.8,0,0.25,0.05,STEEL,10)
			return tube(0,1.63,0,0.16,1.27,INK,8)
		mold("鸳鸯锅",0,0.8,0,func():
			s.lathe(Vector3.ZERO,[[0.235,0],[0.25,0.012],[0.225,0.02]],24,Shaper.METAL,INK)
			s.lathe(Vector3.ZERO,[[0.20,0.012],[0.212,0.10],[0.222,0.104],[0.204,0.10],[0.198,0.07]],24,Shaper.METAL,Color("c9d0d2"))
			for k: float in [-1,1]:   # 两半汤底
				var side := []
				for i in 13: side.append(Vector3(k*sin(i*PI/12)*0.2,0.078,cos(i*PI/12)*0.2))
				for i in 12: s.quad(Vector3(0,0.078,0),side[i],side[i+1],Vector3(0,0.078,0),Vector3.UP,Shaper.GLOSS,Color("b8321c") if k>0 else Color("e8d5a4"))
				rod(Vector3(k*0.21,0.085,-0.04),Vector3(k*0.255,0.09,-0.04),0.008,INK,6,Shaper.PLAIN)
				rod(Vector3(k*0.255,0.09,-0.04),Vector3(k*0.255,0.09,0.04),0.008,INK,6,Shaper.PLAIN)
				rod(Vector3(k*0.255,0.09,0.04),Vector3(k*0.21,0.085,0.04),0.008,INK,6,Shaper.PLAIN)
				for i in 9: s.ell(Vector3(k*(0.05+0.11*(i*5%9)/9.0),0.08,(i-4)*0.032),Vector3(0.016,0.006,0.010),6,4,Shaper.PLAIN,[Color("7a1a10"),Color("5f9a3c"),Color("e0a040")][i%3] if k>0 else [Color("c8402c"),Color("6fa84a"),Color("f6efdc")][i%3])
			box(0,0.02,0,0.006,0.075,0.39,STEEL,Shaper.METAL))
		steam(0,0.89,0,0.20,0.68)
		for k: float in [-1,1]:   # 两盘鲜切
			mold("肉盘%d" % k,k*0.34,0.8,-0.30*k,func():
				s.lathe(Vector3.ZERO,[[0.07,0],[0.125,0.016],[0.12,0.019],[0,0.008]],18,Shaper.GLOSS,CREAM)
				for i in 9:
					var a := i*TAU/9
					s.ell(Vector3(cos(a)*0.06,0.03,sin(a)*0.06),Vector3(0.036,0.014,0.022),8,4,Shaper.PLAIN,(Color("c25a50") if i%2 else Color("d88a7a")) if k>0 else Color("6fa84a").lightened(i%3*0.1))
				pass)
		# 可伸缩的吸烟罩
		s.lathe(Vector3(0,1.62,0),[[0.24,0],[0.245,0.03],[0.10,0.15],[0.075,0.20]],20,Shaper.METAL,Color("b4bcc0"))
		s.lathe(Vector3(0,1.62,0),[[0.23,0.004],[0.09,0.13]],20,Shaper.PLAIN,INK)
		for i in 11: s.lathe(Vector3(0,1.80+i*0.10,0),[[0.075,0],[0.088,0.05],[0.075,0.10]],14,Shaper.METAL,Color("8a9498"))

func mirror(x: float,w: float) -> void:
	box(x,0.10,0.075,w,1.98,0.05,WOOD,Shaper.WOOD)
	box(x,0.15,0.105,w-0.09,1.88,0.012,Color("dfe8ea"),Shaper.CHROME)

func sofa(x: float,w: float) -> void:
	var c := accent.lightened(0.10)
	box(x,0.05,0.46,w-0.06,0.08,0.74,INK)
	soft(x,0.11,0.46,w,0.20,0.82,c.darkened(0.12),0.04)
	soft(x,0.30,0.13,w-0.1,0.54,0.24,c,0.08)
	for k: float in [-1,1]:
		soft(x+k*(w/2-0.09),0.12,0.48,0.18,0.48,0.80,c,0.075)
		soft(x+k*w*0.195,0.29,0.52,w*0.385,0.16,0.62,c.lightened(0.10),0.055,0.02)
		if fine:
			s.push(Transform3D(Basis(Vector3.RIGHT,-0.22),Vector3(x+k*w*0.195,0.44,0.27)))
			soft(0,0,0,w*0.37,0.40,0.15,c.lightened(0.06),0.065)
			s.pop()
			for j: float in [-1,1]: tube(x+k*(w/2-0.1),0,0.46+j*0.32,0.02,0.06,WOOD.darkened(0.4),8,Shaper.WOOD)
	if fine:
		s.push(Transform3D(Basis(Vector3.BACK,0.35),Vector3(x-w*0.24,0.47,0.44)))
		soft(0,0,0,0.34,0.32,0.11,[Color("d8b25a"),Color("5a7f8a")][variant],0.05)
		s.pop()

## 挂着的衣服：肩窄摆宽，下摆起褶，两只袖子。h 是衣长，肩顺着 z
func garment(x: float,y: float,z: float,h: float,c: Color,sleeve := true) -> void:
	if not fine: return box(x,y,z,0.05,h,0.42,c,Shaper.WOOL)
	alive(8,13,Vector3(x,y+h,z),mold.bind("衣%.2f%s%s" % [h,c.to_html(),sleeve],x,y,z,func():
		var rings := []
		for q in [[0.0,0.036,0.205,0.16],[0.35,0.032,0.19,0.10],[0.72,0.034,0.195,0.03],[0.88,0.032,0.20,0.0],[0.955,0.024,0.125,0.0],[0.985,0.020,0.055,0.0]]:
			rings.append(ring(Vector3(0,q[0]*h,0),q[1],q[2],12,q[3]))
		loft(rings,c,Shaper.WOOL)
		if sleeve: for k: float in [-1,1]:
			s.tube(Vector3(0,h*0.90,k*0.175),Vector3(0.012,h*0.42,k*0.235),0.042,0.030,8,Shaper.WOOL,c.darkened(0.07),true)
		s.ell(Vector3(0,h*0.975,0),Vector3(0.022,0.012,0.056),8,4,Shaper.WOOL,c.darkened(0.3))))

func hanger(x: float,y: float,z: float) -> void:
	s.path([Vector3(x,y-0.10,z-0.19),Vector3(x,y-0.02,z),Vector3(x,y-0.10,z+0.19)],0.007,5,Shaper.WOOD,WOOD)
	s.path([Vector3(x,y-0.02,z),Vector3(x,y+0.05,z),Vector3(x,y+0.075,z+0.018),Vector3(x,y+0.055,z+0.036)],0.003,4,Shaper.METAL,STEEL)

## 衣架上一排：同一款挂几件再换下一款
func rack(x: float,w: float,seed_n := 0,step := 0.125) -> void:
	for k: float in [-1,1]:
		rod(Vector3(x+k*w/2,0.03,0.31),Vector3(x+k*w/2,1.74,0.31),0.017,INK,8,Shaper.PLAIN)
		box(x+k*w/2,0,0.31,0.05,0.03,0.46,INK)
	rod(Vector3(x-w/2,1.74,0.31),Vector3(x+w/2,1.74,0.31),0.015,STEEL)
	var n := floori(w/step) if fine else 4
	for j in n:
		var a: float = x+w*((j+0.5)/n-0.5)
		var style := j/4+seed_n
		var h: float = [0.72,0.98,0.62,0.86][style%4]
		if fine: hanger(a,1.68,0.31)
		garment(a,1.66-h,0.31,h,WEAR[(style*3+variant*2+j%4/3)%WEAR.size()],style%4!=3)

func folded(x: float,y: float,z: float,n: int,c: Color) -> void:
	for k in n: soft(x+(k%2)*0.004,y+k*0.045,z,0.27,0.048,0.24,c if k%2==0 else WEAR[(k*3+n)%WEAR.size()],0.02)

func dummy(x: float,z: float,c := Color.TRANSPARENT) -> void:
	if c.a==0: c = accent
	var skin := Color("e9e4da")
	if not fine:
		tube(x,0.5,z,0.17,0.95,c,6)
		return tube(x,1.55,z,0.09,0.25,skin,6)
	mold("模特"+c.to_html(),x,0,z,func():
		s.lathe(Vector3.ZERO,[[0.20,0],[0.20,0.012],[0.02,0.02]],20,Shaper.METAL,STEEL)
		for k: float in [-1,1]:   # 腿
			loft([ring(Vector3(k*0.075,0.03,0.03),0.04,0.085,10),ring(Vector3(k*0.075,0.08,0.0),0.036,0.045,10),ring(Vector3(k*0.08,0.30,-0.012),0.052,0.055,10),ring(Vector3(k*0.082,0.46,0),0.05,0.052,10),ring(Vector3(k*0.082,0.78,0),0.078,0.082,10)],Color("3f4a5c"),Shaper.WOOL)
			loft([ring(Vector3(k*0.205,1.40,0),0.045,0.05,8),ring(Vector3(k*0.235,1.14,0.0),0.045,0.047,8),ring(Vector3(k*0.245,0.92,0.045),0.036,0.038,8)],c.darkened(0.08),Shaper.WOOL)
			s.ell(Vector3(k*0.248,0.86,0.06),Vector3(0.026,0.055,0.03),8,6,Shaper.GLOSS,skin)
		loft([ring(Vector3(0,0.70,0),0.185,0.135,14,0.02),ring(Vector3(0,0.86,0),0.165,0.12,14),ring(Vector3(0,1.04,0),0.145,0.105,14),ring(Vector3(0,1.26,0.008),0.175,0.12,14),ring(Vector3(0,1.40,0),0.19,0.095,14),ring(Vector3(0,1.46,0),0.09,0.07,14),ring(Vector3(0,1.48,0),0.055,0.055,14)],c,Shaper.WOOL)
		tube(0,1.47,0,0.045,0.09,skin,12,Shaper.GLOSS)
		loft([ring(Vector3(0,1.54,0.012),0.035,0.045,12),ring(Vector3(0,1.60,0.012),0.066,0.078,12),ring(Vector3(0,1.69,0),0.076,0.092,12),ring(Vector3(0,1.76,-0.005),0.058,0.072,12),ring(Vector3(0,1.79,-0.006),0.012,0.015,12)],skin,Shaper.GLOSS))

## 一双运动鞋，鞋头朝外
func shoe(x: float,y: float,z: float,n: int) -> void:
	var c: Color = WEAR[posmod(n*3,WEAR.size())]
	for k: float in [-1,1]: mold("鞋"+c.to_html(),x+k*0.056,y,z,func():
		var upper := []
		var sole := []
		for q in [[-0.130,0.026,0.082],[-0.110,0.034,0.098],[-0.050,0.035,0.092],[0.005,0.037,0.082],[0.060,0.043,0.056],[0.108,0.040,0.042],[0.134,0.020,0.030]]:
			var line := []
			for i in 6:
				var a := i*PI/5
				line.append(Vector3(-cos(a)*q[1]*(1.0 if i in [0,5] else 0.93),0.018+(q[2]-0.018)*pow(sin(a),0.7),q[0]))
			upper.append(line)
			sole.append([Vector3(-q[1]-0.004,0,q[0]*1.02),Vector3(-q[1]-0.004,0.022,q[0]*1.02),Vector3(q[1]+0.004,0.022,q[0]*1.02),Vector3(q[1]+0.004,0,q[0]*1.02)])
		loft(upper,c,Shaper.PLAIN,false)
		for i in 6: for q in [[0,1,Vector3.LEFT],[2,3,Vector3.RIGHT]]: s.quad(sole[i][q[0]],sole[i][q[1]],sole[i+1][q[1]],sole[i+1][q[0]],q[2],Shaper.PLAIN,Color("f3f0e8"))
		s.quad(sole[6][0],sole[6][1],sole[6][2],sole[6][3],Vector3.BACK,Shaper.PLAIN,Color("f3f0e8"))
		s.quad(Vector3(-0.022,0.0995,-0.105),Vector3(0.022,0.0995,-0.105),Vector3(0.022,0.0945,-0.035),Vector3(-0.022,0.0945,-0.035),Vector3.UP,Shaper.PLAIN,c.darkened(0.7))
		for i in 3: s.quad(Vector3(-0.021,0.093-i*0.0075,-0.020+i*0.021),Vector3(0.021,0.093-i*0.0075,-0.020+i*0.021),Vector3(0.021,0.090-i*0.0085,-0.010+i*0.021),Vector3(-0.021,0.090-i*0.0085,-0.010+i*0.021),Vector3.UP,Shaper.PLAIN,Color("fbf8ee"))
		for q: float in [-1,1]: s.quad(Vector3(q*0.0375,0.034,-0.055),Vector3(q*0.0375,0.034,-0.030),Vector3(q*0.034,0.070,0.010),Vector3(q*0.034,0.070,-0.012),Vector3(q,0.15,0).normalized(),Shaper.PLAIN,Color("fbf8ee")))

func glasses(x: float,y: float,z: float,c: Color) -> void:
	mold("镜"+c.to_html(),x,y,z,func():
		for k: float in [-1,1]:
			var o := Vector3(k*0.034,0,0)
			var pts := []
			for i in 10: pts.append(o+Vector3(cos(i*TAU/9)*0.029,sin(i*TAU/9)*0.023,0))
			s.path(pts,0.0035,3,Shaper.GLOSS,c)
			s.quad(o+Vector3(-0.026,-0.018,0),o+Vector3(0.026,-0.018,0),o+Vector3(0.026,0.018,0),o+Vector3(-0.026,0.018,0),Vector3.BACK,Shaper.GLOSS,Color("a9c4cc") if c==INK else Color("3a4248"))
			rod(Vector3(k*0.063,0.008,0),Vector3(k*0.060,0.004,-0.10),0.003,c,4,Shaper.GLOSS)
		rod(Vector3(-0.008,0.006,0.002),Vector3(0.008,0.006,0.002),0.0035,c,4,Shaper.GLOSS))

# ───────── 两侧陈设 ─────────
## 果子一只，n 是种类：苹果、甜橙、青提、火龙果
func fruit(x: float,y: float,z: float,n: int,turn: float) -> void:
	turned("果%d" % n,x,y,z,Basis(Vector3.UP,turn),_fruit.bind(n))

func _fruit(n: int) -> void:
	match n:
		0:
			s.ell(Vector3(0,0.042,0),Vector3(0.046,0.040,0.046),8,5,Shaper.PLAIN,Color("bf3a2c"))
			rod(Vector3(0,0.080,0),Vector3(0.006,0.100,0),0.002,Color("5a3a20"),4,Shaper.PLAIN)
		1:
			s.ell(Vector3(0,0.042,0),Vector3(0.044,0.042,0.044),8,5,Shaper.PLAIN,Color("e58a24"))
			box(0,0.0825,0,0.009,0.003,0.009,Color("5f8a3a"))
		2:
			for i in 8:
				var a := i*2.4
				s.ell(Vector3(cos(a)*0.012*sqrt(i),0.022+i%3*0.014,sin(a)*0.018*sqrt(i)),Vector3(0.020,0.022,0.020),5,3,Shaper.GLOSS,Color("a9c455").darkened(i%3*0.06))
			rod(Vector3(0,0.05,0),Vector3(0.01,0.085,0),0.003,Color("6a5a34"),4,Shaper.PLAIN)
		3:
			s.ell(Vector3(0,0.048,0),Vector3(0.044,0.048,0.044),8,5,Shaper.PLAIN,Color("c23a68"))
			for i in 7: frond(Vector3(cos(i*2.4)*0.038,0.028+i*0.008,sin(i*2.4)*0.038),Vector3(cos(i*2.4),1.0,sin(i*2.4)),0.036,0.016,Color("a9b04a"),0.0)

## 一只敞口的麻袋，冒尖一袋粮
func sack(x: float,z: float,h: float,c: Color,name: String) -> void:
	mold("敞袋"+name,x,0,z,func():
		loft([ring(Vector3(0,0,0),0.19,0.17,14),ring(Vector3(0,h*0.4,0),0.225,0.205,14,0.02),ring(Vector3(0,h*0.86,0),0.20,0.185,14,0.03),ring(Vector3(0,h,0),0.215,0.20,14,0.03),ring(Vector3(0,h*0.96,0),0.235,0.22,14,0.03),ring(Vector3(0,h*0.88,0),0.228,0.21,14,0.03)],Color("cdb88e"),Shaper.WOOL)
		s.ell(Vector3(0,h*0.93,0),Vector3(0.20,0.10,0.185),14,8,Shaper.WOOL,c)
		if name=="大米": label("粮1",0,h*0.30,0.212,0.24,0.15))
	price("牌·"+name,x,h+0.05,z)

## 插在货上的小黑板价牌
func price(name: String,x: float,y: float,z: float) -> void:
	if not fine: return
	rod(Vector3(x,y-0.12,z-0.004),Vector3(x,y+0.02,z-0.004),0.004,STEEL,5)
	box(x,y,z-0.004,0.15,0.10,0.006,WOOD.darkened(0.3))
	label(name,x,y+0.003,z+0.0005,0.142,0.093)

func side(kind: int,right: bool) -> void:
	match kind:
		0: shelf(5.1,right,kind,right,"饮料" if right else "零食")
		1:
			if right:
				box(0,0.05,0.34,4.9,0.13,0.66,WOOD,Shaper.WOOD)   # 木托盘
				for i in 9: box((i-4)*0.58,0,0.34,0.09,0.05,0.64,WOOD.darkened(0.2),Shaper.WOOD)
				for i in 6:
					var x := (i-2.5)*0.8
					if i in [1,2,3]:
						for j in 3:
							soft(x,0.18+j*0.235,0.34,0.72,0.235,0.50,[CREAM,Color("e2d8bc"),Color("efe9da")][(i+j)%3],0.10,0.02)
							if fine: label("粮%d" % ((i+j)%3),x,0.215+j*0.235,0.594,0.27,0.165)
					elif fine: sack(x,0.36,0.62,[Color("e3c36a"),Color("f1ece0"),Color("d8c9a4"),Color("7f9a4a")][[0,0,0,0,1,3][i]],["小米","","","","大米","绿豆"][i])
					else: tube(x,0.18,0.36,0.21,0.5,Color("cdb88e"),7)
				for j in 2:   # 上头两层油和干货
					box(0,1.38+j*0.40,0.15,4.8,0.03,0.28,WOOD,Shaper.WOOD)
					for k in 5: box((k-2)*1.15,1.24+j*0.40,0.08,0.03,0.14,0.14,INK)
					label("远·零食",0,1.41+j*0.40,0.05,4.6,0.22)
					if fine: row(["瓶·胡麻油","瓶·陈醋","瓶·酱油","盒·燕麦","盒·芝麻糊","罐·奶粉"],-2.35,2.35,1.41+j*0.40,0.20,j*3+variant,1.05)
			else:
				for i in 4:
					var x := (i-1.5)*1.24
					box(x,0,0.36,1.20,0.10,0.66,INK)
					for j in 3: box(x,0.11+j*0.145,0.725,1.22,0.125,0.022,WOOD.lightened(j%2*0.06),Shaper.WOOD)   # 木板条箱
					box(x,0.1,0.36,1.2,0.42,0.68,WOOD.darkened(0.35),Shaper.WOOD)
					for k: float in [-1,1]: box(x+k*0.585,0.08,0.73,0.05,0.50,0.03,WOOD.darkened(0.15),Shaper.WOOD)
					s.push(Transform3D(Basis(Vector3.RIGHT,0.42),Vector3(x,0.72,0.39)))
					box(0,-0.10,0,1.2,0.10,0.76,Color("3a4a34"))
					for k: float in [-1,1]: box(k*0.595,-0.08,0,0.03,0.17,0.78,WOOD,Shaper.WOOD)
					box(0,-0.08,0.385,1.22,0.15,0.028,WOOD,Shaper.WOOD)
					var what := (i+variant)%4
					if fine:
						for j in 11:
							for r in 6:
								if j%2==1 and r==5: continue
								fruit((j-5)*0.103,0.0+0.012*float((j*7+r*3)%3),(r-2.5+(j%2)*0.5)*0.112,what,(j*5+r*3)*1.1)
					else: box(0,0,0,1.16,0.06,0.72,[Color("c23a2a"),Color("e58a24"),Color("a9c455"),Color("c23a68")][what])
					s.pop()
					price("牌·"+["苹果","甜橙","青提","火龙果"][what],x,1.02,0.42)
				# 墙上一层礼盒和果篮
				box(0,1.62,0.17,4.8,0.03,0.32,WOOD,Shaper.WOOD)
				for k in 5: box((k-2)*1.15,1.48,0.08,0.03,0.14,0.14,INK)
				for i in 8 if fine else 0:
					var x := (i-3.5)*0.58
					if i%2: for k in 2: goods("盒·果冻",x+(k-0.5)*0.20,1.65,0.18,1.35)
					else: mold("果篮",x,1.65,0.17,func():
						loft([ring(Vector3(0,0,0),0.10,0.08,12),ring(Vector3(0,0.10,0),0.145,0.115,12),ring(Vector3(0,0.115,0),0.155,0.122,12),ring(Vector3(0,0.10,0),0.135,0.105,12)],Color("a9793f"),Shaper.STRAW)
						for k in 6: fruit(cos(k*2.4)*0.07*sqrt(k/3.0),0.075+0.02*(k%2),sin(k*2.4)*0.05*sqrt(k/3.0),k%3,k)
						var arc := []
						for k in 9: arc.append(Vector3(cos(k*PI/8)*0.145,0.10+sin(k*PI/8)*0.20,0))
						s.path(arc,0.007,5,Shaper.STRAW,Color("a9793f")))
				if fine: scale(1.86,0.95,0.22)
		2:
			if right:
				box(0,0,0.33,5.0,0.08,0.58,INK)
				box(0,0.08,0.33,5.08,0.40,0.65,Color("eef0ec"),Shaper.GLOSS)
				box(0,0.20,0.66,5.06,0.10,0.012,accent)
				for i in 6: box((i-2.5)*0.846,0.08,0.659,0.008,0.40,0.006,Color("b9c4c4"))
				box(0,0.48,0.33,5.04,0.02,0.60,Color("f6f8f6"))
				box(0,0.73,0.24,5.0,0.012,0.36,Color("cfe0e6"),Shaper.GLOSS)
				box(0,1.0,0.33,5.1,0.03,0.66,Color("dfe9ec"),Shaper.GLOSS)
				for i in 7: box((i-3)*0.84,0.48,0.635,0.022,0.52,0.03,STEEL,Shaper.METAL)
				lamp(0,0.985,0.58,5.0,0.02)
				s.glass(Vector3(-2.53,0.5,0.652),Vector3(2.53,0.5,0.652),Vector3(2.53,1,0.652),Vector3(-2.53,1,0.652),Vector3.BACK)
				if fine:
					row(STOCK["药品"][0],-2.45,2.45,0.50,0.47,variant)
					row(STOCK["药品"][0],-2.45,2.45,0.742,0.32,3+variant)
					row(["瓶·精油","药·钙片","药·维C","瓶·沐浴"],1.2,2.4,1.03,0.25,1)
				else: for j in 2: label("远·药品",0,0.50+j*0.24,0.4,4.9,0.18)
				# 靠墙开架，灯箱十字
				for j in 3: box(0,1.36+j*0.33,0.13,4.9,0.022,0.24,Color("f1f3f0"))
				for k in 6: box((k-2.5)*0.97,1.28,0.12,0.025,0.86,0.22,Color("dfe4e2"))
				for j in 2:
					for k: float in [-1,1]: label("远·药品",k*1.22,1.385+j*0.33,0.03,2.4,0.16)
					if fine: row(STOCK["药品"][0],-2.4,2.4,1.385+j*0.33,0.17,j*3+2)
				box(0,2.18,0.05,0.62,0.62,0.07,Color("f4f8f4"),Shaper.GLOSS)
				box(0,2.27,0.075,0.14,0.44,0.05,Color("2fae72"),Shaper.GLOW)
				box(0,2.42,0.075,0.44,0.14,0.05,Color("2fae72"),Shaper.GLOW)
			else: shelf(5.05,false,kind,right,"药品")
		3:
			if right: shelf(5.05,false,kind,right,"文具")
			else:
				box(0,0,0.23,5.0,0.07,0.42,INK)
				box(0,0.07,0.24,5.04,0.62,0.46,WOOD,Shaper.WOOD)
				for i in 12 if fine else 0:
					for j in 2:
						box((i-5.5)*0.415,0.09+j*0.30,0.475,0.40,0.285,0.014,WOOD.lightened(0.10),Shaper.WOOD)
						box((i-5.5)*0.415,0.30+j*0.30,0.488,0.11,0.014,0.016,STEEL,Shaper.METAL)
				box(0,0.69,0.25,5.06,0.03,0.50,CREAM,Shaper.GLOSS)
				box(0,0.74,0.03,5.02,1.36,0.05,Color("e6e1d4"))
				box(0,2.10,0.05,5.06,0.05,0.09,accent)
				if fine:
					for j in 3:
						for i in 33:
							var x := (i-16)*0.151
							rod(Vector3(x,0.985+j*0.42,0.05),Vector3(x,0.985+j*0.42,0.17),0.003,STEEL,4)
							for k in 2: goods("卡%d" % ((i/3+j*3+variant)%8),x,0.81+j*0.42,0.10+k*0.05)
					for i in 9:   # 台面上一筒筒的笔
						var x := (i-4)*0.55
						tube(x,0.72,0.36,0.045,0.11,PACK[i],10,Shaper.GLOSS)
						for k in 7: rod(Vector3(x+cos(k*2.4)*0.018,0.74,0.36+sin(k*2.4)*0.018),Vector3(x+cos(k*2.4)*0.036,0.89+k%3*0.012,0.36+sin(k*2.4)*0.036),0.0045,PACK[(k*3+i)%10],5,Shaper.GLOSS)
						if i<8: for k in 3: goods("本%d" % ((i+k)%6),x+0.27+k*0.004,0.72,0.31+k*0.026,0.9)
				else: for j in 3: label("远·文具",0,0.81+j*0.42,0.12,4.9,0.21)
		4:
			if right:
				for k: float in [-1,1]: box(k*2.36,0,0.34,0.07,0.90,0.62,WOOD.darkened(0.1),Shaper.WOOD)
				box(0,0,0.34,0.07,0.90,0.62,WOOD.darkened(0.1),Shaper.WOOD)
				box(0,0.16,0.34,4.75,0.03,0.60,WOOD,Shaper.WOOD)
				box(0,0.55,0.05,4.75,0.35,0.04,WOOD.darkened(0.2),Shaper.WOOD)
				box(0,0.90,0.36,4.9,0.055,0.72,WOOD.lightened(0.12),Shaper.WOOD)
				for i in 8 if fine else 0:   # 台下的陶盆和提篮
					var x := (i-3.5)*0.58
					if absf(x)<0.2: continue
					if i%2: s.lathe(Vector3(x,0.19,0.36),[[0.09,0],[0.14,0.20],[0.155,0.20],[0.155,0.24],[0.135,0.24],[0.12,0.18]],14,Shaper.PLAIN,Color("b0684a"))
					else: loft([ring(Vector3(x,0.19,0.36),0.14,0.12,12),ring(Vector3(x,0.36,0.36),0.19,0.16,12),ring(Vector3(x,0.38,0.36),0.20,0.17,12),ring(Vector3(x,0.35,0.36),0.17,0.14,12)],Color("b98a52"),Shaper.STRAW)
				if fine:
					for j in 7:   # 包装纸横着插在架上
						var c: Color = [Color("e6c8c4"),Color("d8cbb0"),Color("a9b8a0"),Color("c98f8a"),Color("f0e8da"),Color("8a9ab0"),Color("d8b86a")][j]
						s.tube(Vector3(-2.2,1.03+j%4*0.085,0.12+j/4*0.10),Vector3(-1.35,1.03+j%4*0.085,0.12+j/4*0.10),0.04,0.04,12,Shaper.WOOL,c,true)
					for i in 6:   # 丝带轴
						var c: Color = [Color("b8405a"),Color("d8b25a"),Color("5a7f8a"),Color("e8dcd0"),Color("7a9a6a"),Color("a9606a")][i]
						s.tube(Vector3(-1.12+i*0.075,1.01,0.22),Vector3(-1.07+i*0.075,1.01,0.22),0.052,0.052,14,Shaper.GLOSS,c,true)
					box(-0.35,0.955,0.40,0.62,0.006,0.44,Color("5a7a64"))   # 裁垫、剪刀、半成的花束
					for k: float in [-1,1]: rod(Vector3(-0.10,0.968,0.44),Vector3(-0.10+k*0.03,0.968,0.29),0.005,STEEL)
					bouquet(-0.42,0.975,0.38,1,true)
					for i in 5: bouquet(0.45+i*0.40,0.955,0.30,i+variant,false)
				for i in 2:
					box(0,1.62+i*0.46,0.15,4.5,0.03,0.28,WOOD,Shaper.WOOD)
					for k in 4: box((k-1.5)*1.4,1.50+i*0.46,0.07,0.025,0.12,0.13,INK)
					for j in 12 if fine else 0:
						var x := (j-5.5)*0.37
						mold("小盆%d" % ((i*5+j)%6),x,1.65+i*0.46,0.15,_pot.bind((i*5+j)%6))
			else:
				box(0,0,0.20,5.0,0.16,0.36,WOOD,Shaper.WOOD)   # 后排垫高一阶
				for j in 16 if fine else 8:
					var back_row := j>=8
					var x := (j%8-3.5)*0.61+(0.15 if back_row else 0.0)
					var z := 0.17 if back_row else 0.42
					var y := 0.16 if back_row else 0.0
					if x>2.42: continue
					turned("花桶%d%s" % [(j*3+variant)%7,fine],x,y,z,Basis(Vector3.UP,0.0 if s.xf.basis.determinant()<0 else j*0.9),flowers.bind((j*3+variant)%7,j))
		_: side2(kind,right)

func _pot(n: int) -> void:
	s.lathe(Vector3.ZERO,[[0.05,0],[0.068,0.10],[0.074,0.10],[0.074,0.12],[0.062,0.12],[0.058,0.09]],14,Shaper.GLOSS if n%2 else Shaper.PLAIN,[CREAM,Color("b8674a"),Color("7f9a94"),Color("d8c9a8"),Color("a9a49a"),Color("c98a5a")][n])
	s.tube(Vector3(0,0.09,0),Vector3(0,0.095,0),0.058,0.058,8,Shaper.PLAIN,Color("4a3626"),true)
	match n%3:
		0: for q in 10: frond(Vector3(0,0.09,0),Vector3(cos(q*2.4)*0.6,1,sin(q*2.4)*0.6),0.20+q%3*0.03,0.03,Color("5a8f4a").lightened(q%3*0.08),0.2)
		1:   # 多肉
			for q in 16: frond(Vector3(0,0.095+q*0.0015,0),Vector3(cos(q*2.4),0.35+q*0.09,sin(q*2.4)),0.075-q*0.0025,0.03,Color("8fb09a").lerp(Color("c98a8a"),q%4*0.12),-0.12)
		2:   # 垂吊
			for q in 9:
				var a := q*0.7
				for m in 3: frond(Vector3(cos(a)*(0.05+m*0.03),0.12-m*0.035,sin(a)*(0.05+m*0.02)),Vector3(cos(a),0.3-m*0.5,sin(a)),0.065,0.045,Color("6a9a50").lightened(m*0.06),0.15)

## 一枝花的花头，n 是花种
func bloom(p: Vector3,n: int,lean: Vector3) -> void:
	var c: Color = [Color("c2284a"),Color("f2c230"),Color("f3dfe4"),Color("e8764a"),Color("8f62b0"),Color("f0e8d2"),Color("e59ab0")][n]
	var up := (Vector3.UP+lean*0.8).normalized()
	s.push(Transform3D(Basis(Quaternion(Vector3.UP,up)),p))
	match n:
		1:   # 向日葵
			for i in 12: frond(Vector3(cos(i*TAU/12)*0.022,0.004,sin(i*TAU/12)*0.022),Vector3(cos(i*TAU/12),0.25,sin(i*TAU/12)),0.055,0.026,c.darkened(i%2*0.08),0.1)
			s.ell(Vector3(0,0.006,0),Vector3(0.03,0.013,0.03),9,4,Shaper.PLAIN,Color("4a2c18"))
		2,5:   # 百合
			for i in 6: frond(Vector3(cos(i*TAU/6)*0.008,0,sin(i*TAU/6)*0.008),Vector3(cos(i*TAU/6),0.9,sin(i*TAU/6)),0.085,0.036,c,0.18)
			for i in 3: rod(Vector3.ZERO,Vector3(cos(i*2.1)*0.012,0.05,sin(i*2.1)*0.012),0.0022,Color("c98a2a"),3,Shaper.PLAIN)
		4:   # 绣球样的一团
			for i in 9:
				var a := i*2.4
				var y := 1-i/9.0
				var r := sqrt(1-y*y)
				s.ell(Vector3(cos(a)*r*0.036,y*0.030,sin(a)*r*0.036),Vector3(0.017,0.012,0.017),5,2,Shaper.PLAIN,c.lightened(i%3*0.09))
		_:   # 玫瑰、康乃馨：一层层往里收
			s.lathe(Vector3.ZERO,[[0.006,-0.012],[0.028,0.004],[0.036,0.026],[0.024,0.016]],7,Shaper.PLAIN,c)
			s.lathe(Vector3.ZERO,[[0.023,0.012],[0.026,0.034],[0.020,0.038],[0.014,0.022]],7,Shaper.PLAIN,c.lightened(0.10))
			s.ell(Vector3(0,0.026,0),Vector3(0.014,0.016,0.014),5,3,Shaper.PLAIN,c.darkened(0.12))
	s.pop()

func flowers(n: int,_turn: int) -> void:
	s.lathe(Vector3.ZERO,[[0.115,0],[0.15,0.34],[0.158,0.345],[0.158,0.36],[0.142,0.36],[0.135,0.30]],16 if fine else 7,Shaper.METAL,STEEL.lightened(0.1))
	if not fine: return s.ell(Vector3(0,0.55,0),Vector3(0.17,0.12,0.17),7,4,Shaper.PLAIN,[Color("c2284a"),Color("f2c230"),Color("f3dfe4"),Color("e8764a"),Color("8f62b0"),Color("f0e8d2"),Color("e59ab0")][n])
	label("价%d" % (n%6),0,0.14,0.142,0.13,0.055)
	for i in 9:
		var a := i*2.4
		var r := sqrt(i/9.0)
		var lean := Vector3(cos(a),0,sin(a))*r
		var tip := Vector3(0,0.60-r*0.07+i%3*0.02,0)+lean*0.17
		rod(Vector3(0,0.30,0)+lean*0.07,tip,0.004,Color("5f8f45"),4,Shaper.PLAIN)
		frond(Vector3(0,0.40,0)+lean*0.10,lean+Vector3(0.2*sin(a*3),0.8,0.2*cos(a*3)),0.13,0.042,Color("4f8240").lightened(i%3*0.06))
		bloom(tip,n,lean)
	for i in 5: frond(Vector3(cos(i*1.26)*0.10,0.33,sin(i*1.26)*0.10),Vector3(cos(i*1.26),1.0,sin(i*1.26)),0.20,0.05,Color("5f9150"),0.35)

## 包好的花束：纸筒、丝带、花头。lay 平放在台上
func bouquet(x: float,y: float,z: float,n: int,lay: bool) -> void:
	turned("花束%d" % (n%5),x,y+(0.09 if lay else 0.0),z,Basis(Vector3.FORWARD,1.45) if lay else Basis(Vector3.UP,n*0.8),func():
		var paper: Color = [Color("e6c8c4"),Color("d8cbb0"),Color("c4d0c0"),Color("f0e8da"),Color("b9c4d4")][n%5]
		loft([ring(Vector3(0,0,0),0.045,0.04,14),ring(Vector3(0,0.13,0),0.030,0.028,14),ring(Vector3(0,0.24,0),0.09,0.08,14,0.05),ring(Vector3(0,0.36,0),0.145,0.125,14,0.10)],paper,Shaper.WOOL)
		loft([ring(Vector3(0,0.34,0),0.125,0.105,14,0.10),ring(Vector3(0,0.20,0),0.06,0.05,14)],paper.darkened(0.1),Shaper.WOOL)
		s.lathe(Vector3(0,0.118,0),[[0.034,0],[0.037,0.012],[0.034,0.024]],12,Shaper.GLOSS,Color("b8405a"))
		for i in 9:
			var a := i*2.4
			var lean := Vector3(cos(a),0,sin(a))*sqrt(i/9.0)
			bloom(Vector3(0,0.36,0)+lean*0.10,[0,1,6,5,4][n%5] if i%4 else 5,lean)
			if i%2: frond(Vector3(0,0.31,0)+lean*0.10,lean+Vector3.UP,0.11,0.035,Color("5f9150"))
		pass)

## 电子秤
func scale(x: float,y: float,z: float) -> void:
	soft(x,y,z,0.34,0.07,0.28,Color("e4e8e8"),0.015,0.0,Shaper.GLOSS)
	box(x,y+0.075,z,0.33,0.012,0.27,STEEL,Shaper.METAL)
	rod(Vector3(x,y+0.05,z-0.13),Vector3(x,y+0.24,z-0.13),0.014,STEEL)
	soft(x,y+0.20,z-0.13,0.28,0.13,0.05,INK,0.012,0.0,Shaper.GLOSS)
	box(x,y+0.235,z-0.103,0.21,0.055,0.004,Color("7fd89a"),Shaper.GLOW)

## 相框、装框的菜照
func framed(name: String,x: float,y: float,w: float,h: float,c := INK) -> void:
	box(x,y,0.02,w,h,0.035,c,Shaper.WOOD)
	box(x,y+0.02,0.036,w-0.04,h-0.04,0.008,CREAM)
	label(name,x,y+0.035,0.0415,w-0.07,h-0.07)

func side2(kind: int,right: bool) -> void:
	match kind:
		5,7:
			if kind==5 and right:   # 明档：灶、蒸笼、汤桶、碗架、烟罩
				box(0,0,0.24,4.86,0.10,0.42,INK)
				box(0,0.10,0.24,4.9,0.70,0.48,STEEL,Shaper.METAL)
				for i in 6 if fine else 0:
					box((i-2.5)*0.81,0.13,0.485,0.78,0.62,0.014,Color("aab8bd"),Shaper.METAL)
					rod(Vector3((i-2.5)*0.81-0.2,0.69,0.505),Vector3((i-2.5)*0.81+0.2,0.69,0.505),0.009,STEEL)
				box(0,0.80,0.255,4.94,0.04,0.51,Color("c4ced2"),Shaper.METAL)
				box(0,0.84,0.02,4.94,0.12,0.03,STEEL,Shaper.METAL)
				for i in 4:
					var x := (i-1.5)*1.16
					steam(x,1.24 if i%2 else 1.20,0.27,0.17,0.60)
					if i%2: mold("蒸笼%s" % fine,x,0.84,0.27,func():
						for q in 4:
							var c := Color("cfa566").darkened(q%2*0.07)
							s.lathe(Vector3(0,q*0.098,0),[[0.205,0],[0.21,0.004],[0.21,0.088],[0.205,0.096]],20 if fine else 8,Shaper.WOOD,c)
							if fine: for k in 2: s.lathe(Vector3(0,q*0.098+0.012+k*0.052,0),[[0.211,0],[0.215,0.006],[0.211,0.012]],20,Shaper.WOOD,c.darkened(0.25))
						s.lathe(Vector3(0,0.392,0),[[0.212,0],[0.20,0.035],[0.12,0.058],[0,0.062]],20 if fine else 8,Shaper.WOOD,Color("bf9252"))
						if fine: s.path([Vector3(-0.04,0.45,0),Vector3(-0.025,0.485,0),Vector3(0.025,0.485,0),Vector3(0.04,0.45,0)],0.008,6,Shaper.WOOD,Color("9a7038")))
					else: mold("汤桶%s" % fine,x,0.84,0.27,func():
						s.lathe(Vector3.ZERO,[[0.195,0],[0.20,0.012],[0.20,0.33],[0.212,0.335],[0.212,0.35],[0.19,0.362],[0.05,0.385],[0,0.386]],22 if fine else 8,Shaper.METAL,Color("c9d2d5"))
						if fine:
							s.lathe(Vector3(0,0.386,0),[[0.012,0],[0.012,0.012],[0.026,0.02],[0.022,0.036],[0,0.038]],12,Shaper.GLOSS,INK)
							for k: float in [-1,1]: s.path([Vector3(k*0.20,0.27,-0.045),Vector3(k*0.245,0.275,-0.035),Vector3(k*0.245,0.275,0.035),Vector3(k*0.20,0.27,0.045)],0.008,6,Shaper.METAL,STEEL)
						pass)
				if fine:
					for i in 3:   # 灶上的炒锅、案板和刀
						var x := (i-1)*1.16
						if i==1: 
							box(x,0.84,0.27,0.44,0.03,0.30,Color("c99a5e"),Shaper.WOOD)
							box(x+0.05,0.871,0.25,0.18,0.004,0.075,Color("c9d2d5"),Shaper.METAL)
							box(x-0.09,0.871,0.25,0.11,0.018,0.028,INK)
							for q in 5: s.ell(Vector3(x-0.12+q*0.035,0.882,0.35),Vector3(0.014,0.012,0.014),7,4,Shaper.PLAIN,Color("6fa84a"))
						else: mold("炒锅",x,0.84,0.27,func():
							s.lathe(Vector3.ZERO,[[0.16,0],[0.16,0.03],[0.13,0.03]],16,Shaper.PLAIN,INK)
							s.lathe(Vector3(0,0.015,0),[[0.05,0],[0.13,0.04],[0.175,0.095],[0.180,0.095],[0.168,0.088],[0.12,0.036],[0,0.012]],20,Shaper.METAL,Color("4a5054"))
							rod(Vector3(0,0.10,0.17),Vector3(0,0.13,0.33),0.013,WOOD,8,Shaper.WOOD))
				box(0,1.50,0.14,4.8,0.022,0.26,STEEL,Shaper.METAL)
				for k in 6: box((k-2.5)*0.94,1.40,0.05,0.02,0.10,0.08,STEEL,Shaper.METAL)
				for i in 15 if fine else 0:   # 摞着的碗
					var x := (i-7)*0.305
					mold("碗摞%d" % (i%3),x,1.522,0.14,func():
						for q in 4: s.lathe(Vector3(0,q*0.028,0),[[0.045,0],[0.055,0.006],[0.10,0.05],[0.112,0.074],[0.106,0.074],[0.09,0.05]],14,Shaper.GLOSS,CREAM if i%3 else Color("8fb0bc")))
				for i in 8 if fine else 0:   # 挂着的勺、漏勺
					var x := (i-3.5)*0.30
					rod(Vector3(x,1.42,0.06),Vector3(x,1.16,0.06),0.006,STEEL,6)
					s.lathe(Vector3(x,1.075,0.075),[[0.012,0],[0.04,0.02],[0.05,0.05],[0.045,0.05],[0,0.012]],10,Shaper.METAL,STEEL)
				rod(Vector3(-1.2,1.43,0.06),Vector3(1.2,1.43,0.06),0.007,STEEL)
				s.hexa([Vector3(-2.5,1.92,0),Vector3(2.5,1.92,0),Vector3(2.5,1.92,0.50),Vector3(-2.5,1.92,0.50),Vector3(-2.5,2.24,0),Vector3(2.5,2.24,0),Vector3(2.5,2.24,0.28),Vector3(-2.5,2.24,0.28)],Shaper.METAL,STEEL)
				box(0,1.88,0.25,5.02,0.045,0.52,Color("c4ced2"),Shaper.METAL)
				lamp(0,1.855,0.36,4.7,0.08)
			else:
				for i in 2:
					s.at((i-0.5)*2.3,0,0.72)
					table(kind==7)
					s.pop()
				for i in 3: framed("菜%d" % ([0,1,2] if kind==5 else ([3,2,3] if right else [2,3,0]))[i],(i-1)*1.35,1.34 if kind==5 else 1.36,1.0,0.70,WOOD.darkened(0.4))
				if kind==5: box(0,1.02,0.025,5.0,0.05,0.04,accent)
				elif fine: for k: float in [-1,1]: tube(k*2.45,1.75,0.09,0.05,0.18,LIGHT,10,Shaper.GLOW)
		6:
			if right:
				box(0,0,0.31,4.82,0.08,0.54,INK)
				box(0,0.08,0.31,4.9,0.34,0.60,WOOD,Shaper.WOOD)
				for i in 40 if fine else 0: box((i-19.5)*0.122,0.10,0.618,0.07,0.31,0.02,WOOD.darkened(0.12),Shaper.WOOD)
				box(0,0.42,0.03,4.9,0.88,0.05,Color("d8d2c6"))
				for i in 2:
					box(0,0.43+i*0.40,0.31 if i==0 else 0.26,4.84,0.018,0.52 if i==0 else 0.40,Color("f1ece2"),Shaper.GLOSS)
					var x := -2.22
					var j := 0
					while fine and x<2.25:
						cake(x,0.448+i*0.40,0.36 if i==0 else 0.29,(j+i*2+variant)%6)
						if j%2==0: label("价%d" % ((i+j)%6),x,0.449+i*0.40,0.545 if i==0 else 0.448,0.07,0.032)
						x += 0.315
						j += 1
				box(0,1.27,0.30,4.94,0.035,0.62,WOOD,Shaper.WOOD)
				for i in 5: box((i-2)*1.22,0.42,0.595,0.016,0.85,0.03,Color("c8a468"),Shaper.METAL)
				lamp(0,1.25,0.52,4.8,0.03)
				lamp(0,0.812,0.44,4.8,0.015)
				s.glass(Vector3(-2.45,0.43,0.61),Vector3(2.45,0.43,0.61),Vector3(2.45,1.27,0.61),Vector3(-2.45,1.27,0.61),Vector3.BACK)
				for i in 2:
					box(0,1.68+i*0.40,0.14,4.4,0.03,0.26,WOOD,Shaper.WOOD)
					for k in 4: box((k-1.5)*1.35,1.56+i*0.40,0.06,0.02,0.12,0.12,INK)
					for j in 19 if fine else 0:
						var x := (j-9)*0.228
						if j%5==4: mold("豆罐%d" % i,x,1.71+i*0.40,0.14,func():
							s.lathe(Vector3.ZERO,[[0.07,0],[0.075,0.01],[0.075,0.19],[0.06,0.20]],14,Shaper.GLOSS,Color("c9b79a") if i else Color("d8e0e0"))
							s.lathe(Vector3.ZERO,[[0.0765,0.02],[0.0765,0.14]],14,Shaper.PLAIN,Color("4a2c1c"))
							s.lathe(Vector3(0,0.20,0),[[0.066,0],[0.066,0.022],[0.02,0.026],[0.018,0.045],[0,0.046]],14,Shaper.WOOD,WOOD))
						elif j%5==2: goods("盒·奶茶粉",x,1.71+i*0.40,0.14)
						else: for k in 2: cup(x,1.71+i*0.40+k*0.068,0.14)
			else:
				box(0,0,0.30,4.3,0.10,0.40,INK)
				box(0,0.10,0.32,4.4,0.93,0.46,WOOD,Shaper.WOOD)
				for i in 36 if fine else 0: box((i-17.5)*0.122,0.12,0.558,0.07,0.90,0.022,WOOD.darkened(0.12),Shaper.WOOD)
				box(0,1.03,0.38,4.48,0.055,0.76,WOOD.darkened(0.35),Shaper.WOOD)
				rod(Vector3(-2.1,0.22,0.64),Vector3(2.1,0.22,0.64),0.018,Color("c8a468"))
				for i in 5: stool((i-2)*0.85,1.09,0.74)
				if fine:
					for i in 4:
						s.lathe(Vector3((i-1.5)*0.85,1.085,0.22),[[0.03,0],[0.034,0.05],[0.028,0.05],[0.026,0.01]],12,Shaper.GLOSS,CREAM)
						soft((i-1.5)*0.85+0.12,1.085,0.20,0.11,0.07,0.08,accent,0.012,0.0,Shaper.GLOSS)
						for q in 3: rod(Vector3((i-1.5)*0.85,1.10,0.22),Vector3((i-1.5)*0.85+(q-1)*0.012,1.17,0.215),0.0025,CREAM,4,Shaper.PLAIN)
				box(0,1.42,0.018,4.2,0.92,0.03,Color("b98d60"),Shaper.WOOL)
				for k in 2: box(0,1.40+k*0.93,0.03,4.26,0.035,0.05,WOOD.darkened(0.3),Shaper.WOOD)
				for i in 7 if fine else 0: framed(["菜4","画0","封0","菜5","画2","封5","画1"][i],(i-3)*0.57,1.56+i%3*0.07,[0.5,0.52,0.30,0.5,0.52,0.30,0.52][i],[0.36,0.35,0.42,0.36,0.35,0.42,0.35][i],[WOOD.darkened(0.4),INK,CREAM][i%3])
		8:
			if right:
				box(0,0.12,0.015,4.95,2.0,0.03,Color("e2ddd2"),Shaper.WOOD)
				for j in 5:
					box(0,j*0.37+0.15,0.23,4.95,0.026,0.44,WOOD,Shaper.WOOD)
					lamp(0,j*0.37+0.138,0.40,4.8,0.014)
					for i in 11 if fine else 0:
						var x := (i-5)*0.43
						if j==3 and absf(x-0.4)<0.2: continue
						shoe(x,j*0.37+0.176,0.27,i/2+j*2)
						if i%2: label("价%d" % ((i+j)%6),x+0.215,j*0.37+0.176,0.44,0.075,0.034)
					if not fine: box(0,j*0.37+0.176,0.27,4.7,0.08,0.24,WEAR[j].lerp(CREAM,0.4))
				for k in 4: box((k-1.5)*1.63,0,0.22,0.03,2.14,0.42,WOOD.darkened(0.25),Shaper.WOOD)
			else:
				soft(0,0.32,0.42,2.5,0.12,0.40,accent,0.045,0.01)
				box(0,0.27,0.42,2.36,0.05,0.32,WOOD,Shaper.WOOD)
				for k: float in [-1,1]: for q: float in [-1,1]: rod(Vector3(k*1.08,0,0.42+q*0.13),Vector3(k*1.02,0.28,0.42+q*0.10),0.016,WOOD.darkened(0.2),8,Shaper.WOOD)
				mirror(-1.95,0.8)
				for j in 3:
					box(0.3,1.1+j*0.42,0.16,3.4,0.03,0.30,WOOD,Shaper.WOOD)
					lamp(0.3,1.088+j*0.42,0.26,3.3,0.012)
					for i in 8 if fine else 0: shoe((i-3.5)*0.41+0.3,1.13+j*0.42,0.17,i/2+j*3+4)
					if not fine: box(0.3,1.13+j*0.42,0.17,3.2,0.08,0.24,WEAR[j+4].lerp(CREAM,0.4))
				if fine:   # 摞着的鞋盒，量脚尺
					for i in 5:
						box(2.05,0.005+i*0.125,0.22,0.34,0.115,0.24,WEAR[(i*2+3)%10])
						box(2.05,0.085+i*0.125,0.22,0.35,0.036,0.25,WEAR[(i*2+3)%10].lightened(0.15))
						label("价%d" % i,2.05,0.03+i*0.125,0.3412,0.10,0.045)
					box(1.55,0,0.5,0.13,0.012,0.34,STEEL,Shaper.METAL)
					box(1.55,0.012,0.35,0.13,0.05,0.02,accent)
		9:
			if right: shelf(4.9,false,kind,right,"洗护")
			else:
				for i in 3:
					var x := (i-1)*1.45
					box(x,0.88,0.03,1.10,1.38,0.05,INK,Shaper.GLOSS)
					box(x,0.92,0.06,1.02,1.30,0.012,Color("dfe8ea"),Shaper.CHROME)
					for k: float in [-1,1]: box(x+k*0.565,0.88,0.06,0.030,1.38,0.03,LIGHT,Shaper.GLOW)
					box(x,0.83,0.23,1.24,0.045,0.42,Color("efece4"),Shaper.GLOSS)
					box(x,0.38,0.20,1.1,0.45,0.34,accent,Shaper.GLOSS)
					if fine:
						for k in 2:
							box(x+(k-0.5)*0.545,0.40,0.373,0.53,0.41,0.012,accent.lightened(0.08),Shaper.GLOSS)
							rod(Vector3(x+(k-0.5)*0.545-0.08,0.73,0.392),Vector3(x+(k-0.5)*0.545+0.08,0.73,0.392),0.007,STEEL)
						for k in 4: bottle(x-0.50+k*0.095,0.875,0.18,k+i)
						# 吹风机搁在架上，梳子插在筒里
						mold("吹风机",x+0.36,0.93,0.24,func():
							s.tube(Vector3(-0.10,0.02,0),Vector3(0.05,0.02,0),0.032,0.042,14,Shaper.GLOSS,PACK[0],true)
							s.tube(Vector3(-0.14,0.02,0),Vector3(-0.10,0.02,0),0.022,0.030,12,Shaper.PLAIN,INK,true)
							s.tube(Vector3(0.02,-0.01,0),Vector3(0.045,-0.055,0.09),0.016,0.014,8,Shaper.GLOSS,PACK[0],true)
							s.path([Vector3(0.045,-0.055,0.09),Vector3(0.08,-0.05,0.05),Vector3(0.10,-0.052,-0.06)],0.005,5,Shaper.PLAIN,INK))
						tube(x+0.12,0.875,0.17,0.04,0.09,INK,12,Shaper.GLOSS)
						for k in 4: box(x+0.105+k*0.01,0.93,0.15+k*0.012,0.022,0.12,0.004,[CREAM,PACK[2],WOOD,PACK[8]][k])
					# 油压椅：圆盘、立柱、踏脚、软座
					if not fine:
						box(x,0.41,0.95,0.56,0.13,0.54,INK)
						box(x,0.54,1.2,0.54,0.62,0.09,INK)
						continue
					mold("理发椅",x,0,0.95,func():
						var hide := Color("34302f")
						s.lathe(Vector3.ZERO,[[0.27,0],[0.268,0.02],[0.10,0.045],[0.055,0.07],[0.05,0.24],[0.036,0.245],[0.036,0.38]],24,Shaper.METAL,Color("c4ccd0"))
						box(0,0.36,0,0.40,0.03,0.38,INK)
						soft(0,0.39,0,0.54,0.15,0.54,hide,0.055,0.015,Shaper.GLOSS)
						soft(0,0.56,0.255,0.50,0.52,0.12,hide,0.055,0.0,Shaper.GLOSS)
						for q in 2: box(0,0.70+q*0.17,0.192,0.44,0.006,0.006,hide.lightened(0.12))
						soft(0,1.10,0.265,0.28,0.17,0.10,hide,0.045,0.0,Shaper.GLOSS)
						for k: float in [-1,1]:
							rod(Vector3(k*0.05,1.0,0.27),Vector3(k*0.05,1.14,0.27),0.009,STEEL)
							soft(k*0.305,0.68,-0.02,0.075,0.055,0.44,hide,0.025,0.0,Shaper.GLOSS)
							s.path([Vector3(k*0.27,0.44,0.10),Vector3(k*0.305,0.50,0.12),Vector3(k*0.305,0.69,0.12)],0.014,8,Shaper.METAL,STEEL)
							s.path([Vector3(k*0.27,0.44,-0.14),Vector3(k*0.305,0.50,-0.16),Vector3(k*0.305,0.69,-0.16)],0.014,8,Shaper.METAL,STEEL)
							rod(Vector3(k*0.12,0.36,-0.20),Vector3(k*0.12,0.17,-0.38),0.012,STEEL)
						box(0,0.155,-0.39,0.38,0.022,0.13,Color("b4bcc0"),Shaper.METAL)
						for q in 4: box((q-1.5)*0.09,0.177,-0.39,0.02,0.006,0.11,INK))
		10:
			if right:
				for j in 2: rack((j-0.5)*2.35-0.1,2.05,j*3)
				box(0,2.02,0.19,5.0,0.035,0.36,WOOD,Shaper.WOOD)
				for k in 5: box((k-2)*1.2,1.90,0.07,0.025,0.12,0.13,INK)
				for i in 12 if fine else 0:
					var x := (i-5.5)*0.4
					if i%4==3: mold("帽%d" % i,x,2.055,0.2,func(): s.lathe(Vector3.ZERO,[[0.165,0],[0.17,0.006],[0.10,0.016],[0.092,0.03],[0.088,0.09],[0.07,0.115],[0.03,0.108],[0,0.112]],20,Shaper.WOOL,WEAR[i%10]))
					elif i%4==1:   # 手提包
						soft(x,2.055,0.2,0.27,0.20,0.11,WEAR[(i*3)%10],0.03,0.0,Shaper.GLOSS)
						s.path([Vector3(x-0.07,2.24,0.2),Vector3(x-0.05,2.33,0.2),Vector3(x+0.05,2.33,0.2),Vector3(x+0.07,2.24,0.2)],0.008,6,Shaper.GLOSS,WEAR[(i*3)%10].darkened(0.3))
					else: folded(x,2.055,0.2,3+i%2,WEAR[(i+2)%10])
			else:
				rack(0.35,1.5,5)
				# 试衣间：隔板、帘杆，帘子半开，里头有凳有镜
				for k: float in [-1,1]: box(-1.93+k*0.56,0,0.32,0.035,2.14,0.60,WOOD.lightened(0.1),Shaper.WOOD)
				box(-1.93,0,0.03,1.10,2.14,0.03,Color("d8cdb8"))
				box(-1.75,0.35,0.16,0.62,0.04,0.24,WOOD,Shaper.WOOD)
				rod(Vector3(-2.5,2.08,0.60),Vector3(-1.36,2.08,0.60),0.014,Color("c8a468"))
				if fine: alive(8,16,Vector3(-2.2,2.07,0.60),func(): curtain(-2.46,-1.98,0.08,2.07,0.60,6,0.030,accent,""))
				else: curtain(-2.46,-1.98,0.08,2.07,0.60,2,0.030,accent,"")
				if fine: for i in 3: rod(Vector3(-1.75+i*0.12,1.62,0.045),Vector3(-1.75+i*0.12,1.63,0.10),0.007,STEEL,6)
				mirror(-0.95,0.62)
				dummy(1.5,0.33,accent.lightened(0.12))
				dummy(2.12,0.33,Color("c8a06a"))
				for i in 2 if fine else 0: framed("画%d" % (i*2),0.05+i*0.62,1.92,0.5,0.34,CREAM)
		11:
			if right:
				box(0,0,0.25,4.9,0.08,0.46,INK)
				box(0,0.08,0.27,5,0.72,0.52,Color("eef0f0"),Shaper.GLOSS)
				for i in 6 if fine else 0:
					box((i-2.5)*0.825,0.10,0.535,0.80,0.68,0.014,Color("f6f7f6"),Shaper.GLOSS)
					box((i-2.5)*0.825+0.32,0.62,0.548,0.02,0.10,0.012,STEEL,Shaper.METAL)
				box(0,0.8,0.27,5.04,0.035,0.56,INK,Shaper.GLOSS)
				box(0,0.95,0.025,4.9,1.25,0.04,Color("dfe3e6"))
				for j in 8 if fine else 0: box(0,1.0+j*0.155,0.047,4.88,0.012,0.006,Color("b4bcc2"))
				lamp(0,2.20,0.12,4.9,0.05)
				for i in 31 if fine else 0:
					for j in 3:
						var x := (i-15)*0.152
						if j==0 and absf(x-0.5)<0.12: continue
						rod(Vector3(x,1.205+j*0.39,0.045),Vector3(x,1.205+j*0.39,0.15),0.0025,STEEL,4)
						for k in 2: goods("壳%d" % ((i/2+j*3+variant)%8),x,1.03+j*0.39,0.085+k*0.045,1.02)
				if fine: for i in 7: goods("壳%d" % i,(i-3)*0.62,0.835,0.32,1.1)
			else:
				box(0,0.80,0.4,5.0,0.045,0.68,WOOD.lightened(0.1),Shaper.WOOD)
				box(0,0.74,0.4,4.8,0.06,0.56,Color("dfe3e4"))
				for k in 4:
					for q: float in [-1,1]: box((k-1.5)*1.6,0,0.4+q*0.24,0.05,0.74,0.05,Color("e8ebeb"),Shaper.GLOSS)
					box((k-1.5)*1.6,0,0.4,0.05,0.04,0.50,Color("e8ebeb"),Shaper.GLOSS)
				for i in 9:
					var x := (i-4)*0.52
					if not fine: 
						box(x,0.845,0.45,0.08,0.12,0.03,INK)
						continue
					s.lathe(Vector3(x,0.845,0.43),[[0.045,0],[0.045,0.008],[0.012,0.014],[0.012,0.07],[0,0.07]],14,Shaper.METAL,Color("c4ccd0"))
					s.path([Vector3(x,0.86,0.40),Vector3(x+0.03,0.85,0.30),Vector3(x+0.01,0.85,0.16)],0.004,5,Shaper.PLAIN,Color("e8ebeb"))
					s.push(Transform3D(Basis(Vector3.RIGHT,-0.75),Vector3(x,0.96,0.45)))
					soft(0,-0.095,0,0.098,0.19,0.0125,INK,0.006,0.0,Shaper.GLOSS)
					label("屏%d" % (i%3),0,-0.088,0.0075,0.088,0.176,SHINE)
					s.pop()
					if i<8:
						box(x+0.26,0.845,0.42,0.11,0.075,0.004,Color("f4f6f6"))
						label("价%d" % (i%6),x+0.26,0.850,0.4225,0.10,0.045)
				for i in 3:
					soft((i-1)*1.6,1.25,0.045,1.45,0.86,0.06,INK,0.012,0.0,Shaper.GLOSS)
					label("广告%d" % ((i+variant)%3),(i-1)*1.6,1.275,0.0765,1.40,0.80,SHINE)
		_: side3(kind,right)

## 一件点心：n 是样式
func cake(x: float,y: float,z: float,n: int) -> void:
	mold("点心%d" % n,x,y,z,_cake.bind(n))

func _cake(n: int) -> void:
	match n:
		0,3:   # 整只的蛋糕，缺一角，裱花、草莓
			var c := Color("7a4a30") if n==0 else Color("f6eadb")
			s.lathe(Vector3.ZERO,[[0.12,0],[0.12,0.006],[0.02,0.008]],20,Shaper.GLOSS,Color("f4f4f0"))
			s.lathe(Vector3(0,0.008,0),[[0.10,0],[0.10,0.075],[0.094,0.084],[0,0.086]],18,Shaper.PLAIN,c)
			s.lathe(Vector3(0,0.034,0),[[0.1012,0],[0.1012,0.012]],18,Shaper.PLAIN,Color("c0485a") if n else Color("f0dcc0"))
			for i in 8:
				var o := Vector3(cos(i*TAU/8)*0.078,0.094,sin(i*TAU/8)*0.078)
				s.lathe(o,[[0.016,0],[0.012,0.010],[0,0.020]],7,Shaper.PLAIN,Color("fff8ec"))
				if i%2: s.ell(o+Vector3.UP*0.022,Vector3(0.011,0.013,0.011),7,4,Shaper.GLOSS,Color("c8282c"))
		1:   # 三块切件
			for i in 3:
				var o := Vector3((i-1)*0.085,0,0.0)
				var c: Color = [Color("f0dcb4"),Color("6a3c28"),Color("d8a0a8")][i]
				for q in 3: s.hexa([o+Vector3(-0.036,q*0.027,-0.06),o+Vector3(0.036,q*0.027,-0.06),o+Vector3(0.004,q*0.027,0.06),o+Vector3(-0.004,q*0.027,0.06),
					o+Vector3(-0.036,q*0.027+0.022,-0.06),o+Vector3(0.036,q*0.027+0.022,-0.06),o+Vector3(0.004,q*0.027+0.022,0.06),o+Vector3(-0.004,q*0.027+0.022,0.06)],Shaper.PLAIN,c if q!=1 else Color("fff4e0"))
				s.ell(o+Vector3(0,0.084,-0.035),Vector3(0.011,0.011,0.011),7,4,Shaper.GLOSS,Color("c8282c"))
		2:   # 可颂一盘
			box(0,0,0,0.27,0.008,0.20,Color("8a5a34"),Shaper.WOOD)
			for i in 4:
				var o := Vector3((i%2-0.5)*0.125,0.032,(i/2-0.5)*0.095)
				for q in 5:
					var a := (q-2)*0.5
					s.ell(o+Vector3(sin(a)*0.052,0,(1-cos(a))*0.045),Vector3(0.017,0.026-absf(q-2)*0.006,0.030-absf(q-2)*0.006),7,5,Shaper.GLOSS,Color("c98a3e").darkened(q%2*0.10))
		4:   # 曲奇罐
			s.lathe(Vector3.ZERO,[[0.06,0],[0.066,0.01],[0.066,0.12],[0.05,0.14]],16,Shaper.GLOSS,Color("d8e2e2"))
			s.lathe(Vector3(0,0.14,0),[[0.055,0],[0.055,0.022],[0.012,0.026],[0.014,0.042],[0,0.044]],16,Shaper.WOOD,WOOD)
			for i in 3: s.lathe(Vector3.ZERO,[[0.0672,0.018+i*0.034],[0.0672,0.040+i*0.034]],16,Shaper.PLAIN,Color("c08a4a").darkened(i%2*0.12))
		5:   # 杯子蛋糕
			for i in 6:
				var o := Vector3((i%3-1)*0.085,0,(i/3-0.5)*0.09)
				s.lathe(o,[[0.022,0],[0.032,0.036]],10,Shaper.WOOL,Color("a9606a") if i%2 else Color("5a7f8a"))
				s.lathe(o+Vector3.UP*0.036,[[0.036,0],[0.034,0.012],[0.024,0.018],[0.026,0.026],[0.014,0.034],[0,0.046]],10,Shaper.PLAIN,[Color("fff4e2"),Color("e8b0b8"),Color("7a4a30")][i%3])

## 垂到底的帘子，一道道圆褶。name 给花色就贴花布
func curtain(x0: float,x1: float,y0: float,y1: float,z: float,folds: int,deep: float,c: Color,name: String) -> void:
	var steps := folds*(6 if fine else 3)
	var flip := s.xf.basis.determinant()<0
	var r: Rect2 = Sheet.AT[name] if name else Rect2()
	var last := []
	for i in steps+1:
		var t := i/float(steps)
		var a := t*folds*TAU
		var x := lerpf(x0,x1,t)
		var k := deep*(0.8+0.2*sin(t*23.0))
		var n := Vector3(-k*cos(a)*folds*TAU/(x1-x0),0,1).normalized()
		var u := r.position.x+r.size.x*(1-t if flip else t)
		var now := [Vector3(x,y0,z+sin(a)*k),Vector3(x,y1,z+sin(a)*k*0.6),n,u]
		if i:
			var turn := s.xf.basis
			s._patch(s.xf*last[0],s.xf*now[0],s.xf*now[1],s.xf*last[1],turn*last[2],turn*n,turn*n,turn*last[2],c,PRINT if name else Shaper.WOOL,
				Vector2(last[3],r.end.y),Vector2(u,r.end.y),Vector2(u,r.position.y),Vector2(last[3],r.position.y),0.0)
		last = now

func side3(kind: int,right: bool) -> void:
	match kind:
		12:
			box(0,0,0.34,4.92,0.07,0.44,INK)
			box(0,0.07,0.36,5,0.53,0.5,WOOD.lerp(accent,0.35),Shaper.WOOD)
			for i in 6 if fine else 0:
				box((i-2.5)*0.825,0.10,0.614,0.79,0.46,0.014,WOOD.lerp(accent,0.25),Shaper.WOOD)
				s.ell(Vector3((i-2.5)*0.825,0.45,0.628),Vector3(0.014,0.014,0.010),8,5,Shaper.METAL,Color("d9b254"))
			box(0,0.60,0.36,4.98,0.022,0.50,Color("d9b254"),Shaper.METAL)
			box(0,0.622,0.36,4.94,0.012,0.46,Color("3a2f3a") if not right else Color("dcd8d0"),Shaper.WOOL)
			box(0,0.955,0.36,5.02,0.022,0.52,Color("d9b254"),Shaper.METAL)
			for i in 7: box((i-3)*0.825,0.622,0.60,0.014,0.335,0.018,Color("d9b254"),Shaper.METAL)
			s.glass(Vector3(-2.5,0.62,0.612),Vector3(2.5,0.62,0.612),Vector3(2.5,0.955,0.612),Vector3(-2.5,0.955,0.612),Vector3.BACK)
			lamp(0,0.942,0.56,4.9,0.022)
			box(0,1.08,0.02,4.92,1.12,0.03,accent.lerp(CREAM,0.72))
			box(0,2.20,0.10,4.96,0.05,0.20,WOOD.lerp(accent,0.35),Shaper.WOOD)
			for j in 3:
				box(0,1.2+j*0.33,0.11,4.8,0.014,0.19,Color("dfeaee"),Shaper.GLOSS)
				lamp(0,1.193+j*0.33,0.195,4.8,0.012)
				for i in 16 if fine else 0:
					var x := (i-7.5)*0.29
					if right and j==0 and absf(x-0.4)<0.13: continue
					if not right and absf(x-1.6)<0.42: continue   # 给照人的镜子让出位置
					if right:   # 眼镜搁在小托上
						rod(Vector3(x,1.214+j*0.33,0.11),Vector3(x,1.262+j*0.33,0.11),0.005,STEEL,6)
						glasses(x,1.285+j*0.33,0.16,[INK,Color("7a4a2c"),Color("b8973a"),Color("8a2f3a")][(i/2+j)%4])
					else: necklace(x,1.214+j*0.33,0.10,(i+j)%3)
			if not right: 
				box(1.6,1.16,0.08,0.66,1.0,0.03,Color("d9b254"),Shaper.METAL)
				box(1.6,1.19,0.098,0.60,0.94,0.01,Color("dfe8ea"),Shaper.CHROME)
			for i in 22 if fine else 0:
				var x := (i-10.5)*0.215
				if right:
					glasses(x,0.665,0.46,[INK,Color("7a4a2c"),Color("b8973a")][i%3])
					if i%2: soft(x+0.1,0.634,0.28,0.16,0.045,0.07,[INK,Color("6a3f34"),Color("34506a")][i%3],0.018)
				else:
					_box_jewel(x,0.634,0.44,i)
					if i%3==0: necklace(x,0.634,0.26,i%2)
		13:
			if right:
				box(0,0,0.31,4.8,0.08,0.54,INK)
				box(0,0.08,0.33,4.9,0.78,0.62,Color("eef1f0"),Shaper.GLOSS)
				for i in 6 if fine else 0:
					box((i-2.5)*0.81,0.10,0.645,0.78,0.73,0.014,Color("f6f8f7"),Shaper.GLOSS)
					rod(Vector3((i-2.5)*0.81-0.10,0.76,0.665),Vector3((i-2.5)*0.81+0.10,0.76,0.665),0.008,STEEL)
				box(0,0.86,0.33,4.96,0.045,0.66,WOOD.lightened(0.1),Shaper.WOOD)
				for i in 8 if fine else 0:
					var x := (i-3.5)*0.58
					match i%4:
						3:   # 熨斗
							mold("熨斗",x,0.905,0.36,func():
								s.hexa([Vector3(-0.055,0,-0.09),Vector3(0.055,0,-0.09),Vector3(0.012,0,0.12),Vector3(-0.012,0,0.12),Vector3(-0.045,0.055,-0.08),Vector3(0.045,0.055,-0.08),Vector3(0.008,0.04,0.09),Vector3(-0.008,0.04,0.09)],Shaper.GLOSS,Color("3f7f9f"))
								s.path([Vector3(0,0.05,-0.07),Vector3(0,0.115,-0.06),Vector3(0,0.115,0.03),Vector3(0,0.045,0.05)],0.013,8,Shaper.GLOSS,CREAM))
						1: mold("衣篮",x,0.905,0.34,func():
							loft([ring(Vector3.ZERO,0.15,0.12,14),ring(Vector3(0,0.19,0),0.19,0.155,14),ring(Vector3(0,0.205,0),0.20,0.165,14),ring(Vector3(0,0.17,0),0.175,0.14,14)],Color("f0ece0"),Shaper.STRAW)
							for q in 5: soft((q%3-1)*0.08,0.15+q*0.012,(q/2-1)*0.05,0.17,0.07,0.14,WEAR[(q*3+1)%10].lerp(CREAM,0.35),0.03))
						_: folded(x,0.905,0.34,3+i%3,WEAR[(i*2+1)%10].lerp(CREAM,0.35))
				rod(Vector3(-2.44,2.34,0.3),Vector3(2.44,2.34,0.3),0.016,STEEL)
				for k: float in [-1,0,1]: rod(Vector3(k*2.3,2.34,0.3),Vector3(k*2.3,2.34,0.0),0.012,STEEL)
				for i in 27 if fine else 8:
					var x := -2.28+i*(0.175 if fine else 0.62)
					var h: float = [0.98,0.74,0.90][i%3]
					if fine: hanger(x,2.27,0.3)
					garment(x,2.25-h,0.3,h,WEAR[(i*3+variant)%10].lerp(CREAM,0.30),i%3!=1)
					if fine: label("价%d" % (i%6),x,2.05,0.525,0.05,0.03)
			else:
				for i in 4:
					var x := (i-1.5)*1.0
					for j in 2:
						var y := 0.06+j*1.02
						soft(x,y,0.36,0.95,0.99,0.68,Color("eceff0"),0.022,0.0,Shaper.GLOSS)
						if j==0: for k: float in [-1,1]: tube(x+k*0.38,0,0.60,0.03,0.07,INK,8)
						box(x,y+0.80,0.700,0.90,0.145,0.012,Color("2a3238"),Shaper.GLOSS)
						label("洗衣面板",x,y+0.806,0.7075,0.88,0.13)
						if not fine:
							s.tube(Vector3(x,y+0.41,0.70),Vector3(x,y+0.41,0.72),0.30,0.29,10,Shaper.METAL,STEEL,true)
							s.tube(Vector3(x,y+0.41,0.72),Vector3(x,y+0.41,0.722),0.23,0.23,10,Shaper.PLAIN,Color("33424c"),true)
							continue
						s.push(Transform3D(Basis(Vector3.RIGHT,PI/2),Vector3(x,y+0.41,0.70)))
						s.lathe(Vector3.ZERO,[[0.315,-0.002],[0.312,0.018],[0.285,0.040],[0.262,0.050],[0.248,0.048],[0.238,0.034]],32,Shaper.METAL,Color("c9d0d3"))
						s.lathe(Vector3.ZERO,[[0.240,0.034],[0.20,0.037],[0,0.038]],28,Shaper.GLOSS,Color("26333b"))
						s.pop()
						if j==1 and i==1: alive(3,32,Vector3(x,y+0.41,0.742),func():   # 别人家的衣服正洗着
							for k in 6: s.ell(Vector3(x+cos(k*1.05)*0.11,y+0.41+sin(k*1.05)*0.11,0.742),Vector3(0.09,0.06,0.012),10,4,Shaper.WOOL,WEAR[k]))
						box(x+0.285,y+0.36,0.742,0.045,0.10,0.022,Color("dfe4e6"),Shaper.GLOSS)
						for k: float in [-1,1]: box(x-0.300,y+0.41+k*0.09-0.02,0.725,0.035,0.04,0.025,STEEL,Shaper.METAL)
						box(x,y+0.02,0.703,0.88,0.05,0.008,Color("d2d8da"))
				# 投币兑换机、洗衣液
				soft(2.24,0,0.3,0.40,1.42,0.40,Color("4a7a98"),0.02,0.0,Shaper.GLOSS)
				if fine:
					label("收款码",2.24,1.05,0.5025,0.20,0.27)
					box(2.24,0.78,0.502,0.24,0.14,0.012,INK)
					box(2.24,0.86,0.510,0.10,0.012,0.006,LIGHT,Shaper.GLOW)
					for i in 3: bottle(2.13+i*0.11,1.42,0.30,i)
		14:
			if right:
				box(-0.9,0.95,0.08,2.6,1.2,0.14,WOOD.darkened(0.15),Shaper.WOOD)
				for i in 8 if fine else 0:
					for j in 4:
						var x := -0.9+(i-3.5)*0.31
						var y := 1.0+j*0.285
						box(x,y,0.152,0.275,0.245,0.008,Color("2e211a"))
						box(x,y-0.006,0.165,0.285,0.012,0.03,WOOD,Shaper.WOOD)
						if (i*3+j)%4:   # 钥匙串着黄铜牌
							s.lathe(Vector3(x,y+0.185,0.163),[[0.006,0],[0.006,0.006],[0,0.007]],6,Shaper.METAL,STEEL)
							rod(Vector3(x,y+0.185,0.166),Vector3(x,y+0.13,0.166),0.0025,STEEL,4)
							box(x,y+0.055,0.166,0.042,0.075,0.006,Color("d9b254"),Shaper.METAL)
						elif i%2: box(x,y+0.02,0.163,0.15,0.10,0.004,CREAM)
				box(-0.9,0,0.28,2.6,0.08,0.44,INK)
				box(-0.9,0.08,0.3,2.7,0.70,0.5,WOOD,Shaper.WOOD)
				for i in 4 if fine else 0:
					box(-0.9+(i-1.5)*0.67,0.11,0.555,0.64,0.64,0.014,WOOD.lightened(0.08),Shaper.WOOD)
					box(-0.9+(i-1.5)*0.67,0.17,0.565,0.50,0.52,0.008,WOOD.darkened(0.05),Shaper.WOOD)
				box(-0.9,0.78,0.3,2.78,0.04,0.56,Color("4a4644"),Shaper.GLOSS)
				if fine:
					vase(-2.05,0.82,0.3)
					# 前台铃、宣传架、台灯
					s.lathe(Vector3(-0.35,0.82,0.42),[[0.045,0],[0.045,0.008],[0.036,0.012],[0.030,0.030],[0.008,0.040],[0.006,0.048],[0,0.049]],16,Shaper.METAL,Color("d9b254"))
					for i in 3: goods("封%d" % (i*4),-1.35+i*0.15,0.82,0.36)
					s.lathe(Vector3(0.20,0.82,0.28),[[0.07,0],[0.07,0.012],[0.014,0.02],[0.014,0.22]],14,Shaper.METAL,Color("b8935a"))
					s.lathe(Vector3(0.20,1.02,0.28),[[0.12,0],[0.075,0.15]],18,Shaper.GLOW,Color("e8c890"))
				# 行李架和两只拉杆箱
				for k: float in [-1,1]:
					for q: float in [-1,1]: rod(Vector3(1.35+k*0.38,0,0.33+q*0.17),Vector3(1.35+k*0.38,0.42,0.33+q*0.17),0.014,Color("c8a468"))
				for q in 5: box(1.35,0.415,0.16+q*0.085,0.80,0.016,0.035,WOOD,Shaper.WOOD)
				for k in 2:
					var c: Color = [Color("7a3f34"),Color("34506a")][k]
					var x := 1.16+k*0.38
					var h := 0.50-k*0.10
					soft(x,0.445,0.33,0.33,h,0.22,c,0.035,0.0,Shaper.GLOSS)
					if fine:
						for q in 4: box(x+(q-1.5)*0.07,0.48,0.441,0.018,h-0.07,0.006,c.lightened(0.08),Shaper.GLOSS)
						for q: float in [-1,1]: rod(Vector3(x+q*0.07,0.44+h,0.26),Vector3(x+q*0.07,0.60+h,0.26),0.007,STEEL)
						rod(Vector3(x-0.08,0.60+h,0.26),Vector3(x+0.08,0.60+h,0.26),0.012,INK,8,Shaper.PLAIN)
				plant(2.3,0.32)
				if fine: framed("画1",1.55,1.45,0.95,0.62,WOOD.darkened(0.3))
			else:
				sofa(-1.35,1.5)
				# 宾馆真实可步入的单人客房区：前面接待、靠里面是床和矮隔断。
				box(1.35,0,0.55,1.84,0.28,0.88,WOOD.darkened(0.1),Shaper.WOOD)
				s.col(0.43,0,0.11,2.27,0.52,0.99)
				soft(1.35,0.28,0.55,1.84,0.19,0.86,Color("eee9df"),0.035,0.0,Shaper.WOOL)
				soft(1.04,0.47,0.55,1.18,0.055,0.86,Color("7294ae"),0.018,0.0,Shaper.WOOL)
				soft(2.00,0.47,0.55,0.43,0.10,0.68,Color("f8f4eb"),0.03,0.0,Shaper.WOOL)
				box(2.30,0,0.55,0.065,0.81,0.90,WOOD.darkened(0.18),Shaper.WOOD)
				box(0.32,0,0.42,0.075,1.65,0.83,WOOD,Shaper.WOOD)
				s.col(0.28,0,0.005,0.36,1.65,0.84)
				for j in 8: box(0.27,1.22,j*0.097+0.035,0.015,0.37,0.055,Color("c6bcab"),Shaper.WOOD)
				box(0,0.36,0.46,0.70,0.035,0.62,WOOD,Shaper.WOOD)
				for k: float in [-1,1]: for q: float in [-1,1]: rod(Vector3(k*0.30,0,0.46+q*0.25),Vector3(k*0.28,0.37,0.46+q*0.23),0.016,WOOD.darkened(0.3),8,Shaper.WOOD)
				if fine:
					cup(0.18,0.395,0.36)
					flat("封5",-0.10,0.397,0.52,0.16,0.23)
					flat("封0",-0.13,0.3985,0.50,0.16,0.23)
				for i in 3:
					var x := (i-1)*0.62
					s.tube(Vector3(x,2.24,0.0),Vector3(x,2.24,0.05),0.195,0.18,24 if fine else 10,Shaper.WOOD,WOOD.darkened(0.2),true)
					s.tube(Vector3(x,2.24,0.05),Vector3(x,2.24,0.051),0.170,0.170,24 if fine else 10,Shaper.PLAIN,Color("fbf8ee"),true)
					label("钟面",x,2.24-0.115,0.052,0.23,0.23)
					if fine:
						for q in 2:
							s.push(Transform3D(Basis(Vector3.BACK,[1.1,-0.6,2.4][i]+q*2.0),Vector3(x,2.24,0.055+q*0.002)))
							box(0,0,0,0.010-q*0.003,0.065+q*0.03,0.002,INK)
							s.pop()
				for k: float in [-1,1]: framed("画0" if k<0 else "画1",k*1.62,1.26,1.05,0.68,WOOD.darkened(0.3))
		15:
			if right: shelf(4.95,false,kind,right,"宠物")
			else:
				for i in 4:
					var x: float = [-1.95,-0.98,0.98,1.95][i]
					box(x,0,0.36,0.95,0.16,0.64,WOOD,Shaper.WOOD)
					for j in 2:
						var y := 0.16+j*0.92
						box(x,y,0.03,0.94,0.90,0.04,accent.lerp(CREAM,0.75))
						box(x,y,0.36,0.95,0.035,0.66,WOOD.lightened(0.12),Shaper.WOOD)
						box(x,y+0.86,0.36,0.95,0.04,0.66,WOOD.lightened(0.12),Shaper.WOOD)
						for k: float in [-1,1]: box(x+k*0.465,y,0.36,0.024,0.88,0.66,Color("f4f0e6"),Shaper.GLOSS)
						lamp(x,y+0.845,0.4,0.5,0.05)
						if fine:   # 圆窝、食盆、猫抓柱
							mold("窝%d" % ((i+j*2)%4),x,y+0.035,0.36,func():
								var c: Color = [Color("b98a7a"),Color("8a9aa0"),Color("c9b48a"),Color("9a8aa0")][(i+j*2)%4]
								loft([ring(Vector3(0,0,0),0.31,0.215,18),ring(Vector3(0,0.05,0),0.335,0.235,18),ring(Vector3(0,0.105,0),0.305,0.212,18),ring(Vector3(0,0.095,0),0.25,0.17,18),ring(Vector3(0,0.05,0),0.225,0.15,18)],c,Shaper.WOOL)
								s.ell(Vector3(0,0.04,0),Vector3(0.24,0.030,0.16),16,6,Shaper.WOOL,c.lightened(0.35)))
							s.lathe(Vector3(x+0.36,y+0.035,0.58),[[0.055,0],[0.045,0.035],[0.052,0.038],[0.040,0.014],[0,0.012]],14,Shaper.METAL,STEEL)
							if (i+j)%2:
								tube(x-0.38,y+0.035,0.14,0.035,0.52,Color("c9ab78"),12,Shaper.STRAW)
								soft(x-0.36,y+0.555,0.17,0.20,0.03,0.20,accent.lerp(CREAM,0.4),0.012)
							s.ell(Vector3(x-0.30,y+0.062,0.60),Vector3.ONE*0.026,10,6,Shaper.WOOL,[Color("d8503a"),Color("3f8fa8")][j])
						for k in 2: box(x,y+0.035+k*0.40,0.690,0.90,0.014,0.016,STEEL,Shaper.METAL)
						s.glass(Vector3(x-0.45,y+0.04,0.69),Vector3(x+0.45,y+0.04,0.69),Vector3(x+0.45,y+0.44,0.69),Vector3(x-0.45,y+0.44,0.69),Vector3.BACK)
				# 鱼缸：柜、砂、石、水草、鱼
				box(0,0,0.36,0.94,0.84,0.62,WOOD,Shaper.WOOD)
				for k: float in [-1,1]:
					box(k*0.235,0.04,0.675,0.45,0.76,0.014,WOOD.lightened(0.08),Shaper.WOOD)
					box(k*0.04,0.42,0.688,0.014,0.12,0.012,STEEL,Shaper.METAL)
				box(0,0.84,0.36,0.96,0.02,0.64,INK)
				box(0,0.86,0.08,0.94,0.62,0.04,Color("1f6a88"),Shaper.GLOW)
				box(0,0.86,0.36,0.92,0.045,0.56,Color("cdb27a"),Shaper.WOOL)
				box(0,1.47,0.36,0.97,0.05,0.64,INK,Shaper.GLOSS)
				lamp(0,1.455,0.36,0.84,0.12)
				if fine:
					for i in 5: s.ell(Vector3((i-2)*0.19,0.92,0.22+i%2*0.16),Vector3(0.05+i%3*0.018,0.04+i%2*0.03,0.05),9,6,Shaper.PLAIN,Color("6a6e6c").lightened(i%3*0.12),0.15)
					for i in 9:
						var o := Vector3((i-4)*0.105,0.90,0.17+i%3*0.05)
						for q in 5: frond(o+Vector3(0.012*sin(q*2),q*0.05,0),Vector3(sin(q*2.4+i)*0.6,1,cos(q*2.4)*0.3),0.13,0.022,Color("3f8f4a").lightened(i%3*0.10),0.05)
					for i in 9: swim(Vector3(0,1.08+i*37%11*0.031,0.36),i)
				s.glass(Vector3(-0.46,0.86,0.66),Vector3(0.46,0.86,0.66),Vector3(0.46,1.47,0.66),Vector3(-0.46,1.47,0.66),Vector3.BACK)
		16:
			for k in 6: box((k-2.5)*1.0,0,0.18,0.035,2.42,0.34,WOOD,Shaper.WOOD)
			box(0,0,0.02,5,2.42,0.03,WOOD.darkened(0.35),Shaper.WOOD)
			box(0,2.42,0.19,5.06,0.05,0.38,WOOD.lightened(0.06),Shaper.WOOD)
			box(0,0,0.20,5,0.09,0.33,WOOD.darkened(0.15),Shaper.WOOD)
			for j in 6:
				box(0,0.09+j*0.4,0.18,5,0.028,0.33,WOOD,Shaper.WOOD)
				if fine and j<5: box(0,0.063+j*0.4,0.34,5,0.028,0.014,WOOD.lightened(0.06),Shaper.WOOD)
				if j==5: break
				var y := 0.118+j*0.4
				if not fine:
					for k: float in [-1,1]: label("远·书",k*1.23,y,0.27,2.4,0.25)
					continue
				for i in 5:
					var x := (i-2.5)*1.0+0.03
					var end := (i-1.5)*1.0-0.03
					var hole := right and j==3 and i==3   # 单摆的那本小说放这儿
					if (i+j*2)%5==0 or hole:   # 封面朝外
						var n := 0
						while x+0.15<end:
							if not hole or absf(x+0.075-0.5)>0.1: goods("封%d" % ((n*5+i+j*3)%12),x+0.075,y,0.24,1.15)
							x += 0.157
							n += 1
						continue
					var n := i*7+j*11+int(right)*5
					var lean := 5+(i+j)%4
					while x+0.05<end:
						n += 1
						lean -= 1
						var wide := 0.026+(n*7%5)*0.005
						var tall := 0.205+(n*5%7)*0.012
						if lean==0 and x+0.24<end:   # 平躺着的一摞
							for q in 3+n%3:
								box(x+0.115,y+q*0.032,0.20,0.215-q%2*0.01,0.030,0.155,Sheet.TONE["脊%d" % ((n+q*5)%24)])
							x += 0.235
							continue
						var name := "脊%d" % (n*5%24)
						mold("%s%.3f%.3f" % [name,wide,tall],x+wide/2,y,0.20,func():
							box(0,0,0,wide-0.002,tall,0.155,Sheet.TONE[name])
							label(name,0,0,0.0785,wide-0.003,tall))
						x += wide
				if j==4: continue
			if fine: for i in 5: label("价%d" % i,(i-2)*1.0,2.425,0.3805,0.08,0.036)
		17:
			if right:
				box(0,0.22,0.02,4.94,2.06,0.03,WOOD.lightened(0.1),Shaper.WOOD)
				for i in 4: box((i-1.5)*1.22,0.25,0.04,1.212,2.0,0.014,Color("dfe8ea"),Shaper.CHROME)
				for y: float in [0.8,1.06]:
					rod(Vector3(-2.42,y,0.3),Vector3(2.42,y,0.3),0.021,WOOD.lightened(0.1),12,Shaper.WOOD)
					if fine: for k: float in [-1,1]: s.ell(Vector3(k*2.42,y,0.3),Vector3(0.012,0.026,0.026),8,6,Shaper.METAL,STEEL)
				for i in 5:
					rod(Vector3((i-2)*1.15,0.02,0.22),Vector3((i-2)*1.15,1.06,0.22),0.016,STEEL)
					s.lathe(Vector3((i-2)*1.15,0,0.22),[[0.075,0],[0.075,0.012],[0.02,0.024]],14 if fine else 6,Shaper.METAL,STEEL)
					for y: float in [0.8,1.06]: rod(Vector3((i-2)*1.15,y-0.03,0.22),Vector3((i-2)*1.15,y-0.012,0.3),0.010,STEEL,6)
			else:
				# 立式钢琴。琴键在 沿街店面.gd 里，按得下去
				var black := Color("1a1719")
				box(0,0.04,0.22,1.46,1.14,0.36,black,Shaper.GLOSS)
				box(0,1.18,0.24,1.54,0.035,0.46,black,Shaper.GLOSS)
				box(0,0,0.24,1.50,0.09,0.42,black,Shaper.GLOSS)
				box(0,0.62,0.56,1.5,0.09,0.32,black,Shaper.GLOSS)
				box(0,0.71,0.42,1.38,0.10,0.03,black,Shaper.GLOSS)
				box(0,0.81,0.43,1.38,0.02,0.07,Color("6a1f24"),Shaper.WOOL)
				for k: float in [-1,1]:
					box(k*0.745,0.04,0.24,0.05,1.14,0.40,black,Shaper.GLOSS)
					s.lathe(Vector3(k*0.70,0,0.67),[[0.026,0],[0.030,0.02],[0.022,0.06],[0.036,0.40],[0.028,0.54],[0.042,0.62]],12 if fine else 6,Shaper.GLOSS,black)
					box(k*0.725,0.71,0.555,0.05,0.085,0.31,black,Shaper.GLOSS)
				if fine:
					for k: float in [-1,1]:
						box(k*0.36,0.14,0.402,0.66,0.42,0.012,Color("2a2528"),Shaper.GLOSS)
						box(k*0.36,0.87,0.402,0.66,0.26,0.012,Color("2a2528"),Shaper.GLOSS)
					for i in 3:
						box((i-1)*0.085,0.055,0.50,0.035,0.012,0.12,Color("d9b254"),Shaper.METAL)
					box(0,0.95,0.44,0.62,0.016,0.05,black,Shaper.GLOSS)
					s.push(Transform3D(Basis(Vector3.RIGHT,-0.16),Vector3(0,0.966,0.45)))
					label("乐谱",0,0,0.006,0.44,0.26)
					box(0,0,0,0.45,0.262,0.008,CREAM)
					s.pop()
					vase(0.55,1.215,0.24)
					for k in 3: flat("封%d" % (k*3+1),-0.50+k*0.012,1.216+k*0.012,0.24,0.17,0.24)
				for i in 6:
					var x: float = [-2.2,-1.72,-1.24,1.24,1.72,2.2][i]
					guitar(x,1.02,[Color("c98a4a"),Color("8a4a2c"),Color("2f3a4a")][i%3],0.82 if i%3==1 else 1.0)
				for k: float in [-1,1]:
					for q in 2: mold("手鼓%d%s" % [q+int(k>0)*2,fine],k*(1.4+q*0.55),0,0.36,func():
						var c: Color = [Color("8a4a2c"),Color("a9622f"),Color("5a3a24"),Color("b5823f")][q+int(k>0)*2]
						s.lathe(Vector3.ZERO,[[0.135,0],[0.14,0.02],[0.10,0.18],[0.10,0.26],[0.165,0.42],[0.19,0.54],[0.192,0.60]],20 if fine else 8,Shaper.WOOD,c)
						s.lathe(Vector3(0,0.60,0),[[0.198,-0.03],[0.200,0.0],[0.188,0.012],[0,0.016]],20 if fine else 8,Shaper.PLAIN,Color("e8dcc0"))
						if fine: for i in 12:
							var a := i*TAU/12
							var b := (i+0.5)*TAU/12
							rod(Vector3(cos(a)*0.199,0.58,sin(a)*0.199),Vector3(cos(b)*0.152,0.36,sin(b)*0.152),0.0035,CREAM,4,Shaper.PLAIN)
							rod(Vector3(cos(b)*0.152,0.36,sin(b)*0.152),Vector3(cos(a+TAU/12)*0.199,0.58,sin(a+TAU/12)*0.199),0.0035,CREAM,4,Shaper.PLAIN)
						pass)
		_: side4(kind,right)

## 一条活鱼，头朝 -Z 搭，绕着 o 游。o 是当前画笔的坐标
func swim(o: Vector3,i: int) -> void:
	alive(7,i*7,o,func():
		s.xf = Transform3D(Basis.IDENTITY,s.xf*o)
		var c: Color = [Color("e8642c"),Color("f0d050"),Color("e6e6e6")][i%3]
		s.ell(Vector3.ZERO,Vector3(0.013,0.021,0.042),8,10,Shaper.GLOSS,c)
		for k: float in [-1,1]: frond(Vector3(0,0,0.034),Vector3(0,k*0.7,1),0.042,0.02,c.lightened(0.25),0.0)
		frond(Vector3(0,0.016,-0.012),Vector3(0,1,0.7),0.026,0.016,c.lightened(0.2),0.0)
		for k: float in [-1,1]: s.ell(Vector3(k*0.0105,0.004,-0.027),Vector3.ONE*0.0035,5,3,Shaper.PLAIN,INK))

## 颈托上的项链
func necklace(x: float,y: float,z: float,n: int) -> void:
	mold("项链%d" % n,x,y,z,func():
		var velvet := Color("3a2f3a") if n%2 else Color("e8e0d2")
		loft([ring(Vector3.ZERO,0.062,0.045,10),ring(Vector3(0,0.05,0),0.075,0.048,10),ring(Vector3(0,0.12,-0.005),0.062,0.036,10),ring(Vector3(0,0.16,-0.012),0.028,0.022,10),ring(Vector3(0,0.21,-0.012),0.024,0.020,10),ring(Vector3(0,0.215,-0.012),0.004,0.004,10)],velvet,Shaper.WOOL)
		var pts := []
		for i in 11:
			var a := PI*(i/10.0)
			pts.append(Vector3(-cos(a)*0.043,0.150-sin(a)*0.078,0.014+sin(a)*0.034))
		var gold := Color("dfe4e6") if n==2 else Color("e2b84a")
		s.path(pts,0.0034,3,Shaper.METAL,gold)
		s.ell(Vector3(0,0.062,0.050),Vector3(0.010,0.013,0.006),7,4,Shaper.GLOSS,[Color("b8283a"),Color("3f7fb0"),Color("eef6fa")][n]))

## 墙上挂的吉他：葫芦形琴身、音孔、指板、弦钮
func guitar(x: float,y: float,c: Color,k: float) -> void:
	mold("吉他%s%.2f%s" % [c.to_html(),k,fine],x,y,0.03,func():
		var line := []
		var half := [[0,0],[0.09,0.006],[0.155,0.045],[0.184,0.11],[0.178,0.18],[0.146,0.235],[0.126,0.275],[0.129,0.32],[0.139,0.36],[0.124,0.405],[0.070,0.432],[0,0.436]]
		if not fine: half = [[0,0],[0.155,0.045],[0.18,0.15],[0.126,0.275],[0.139,0.36],[0,0.436]]
		for q in half: line.append(Vector3(q[0],q[1],0)*k)
		for i in range(half.size()-2,0,-1): line.append(Vector3(-half[i][0],half[i][1],0)*k)
		var n := line.size()
		var front := []
		for q: Vector3 in line: front.append(q+Vector3(0,0,0.085*k))
		for i in n:
			var j := (i+1)%n
			var out: Vector3 = (line[i]+line[j])/2-Vector3(0,0.22*k,0)
			s.quad(line[i],line[j],front[j],front[i],Vector3(out.x,out.y,0).normalized(),Shaper.GLOSS,c.darkened(0.25))
			var o := Vector3(0,0.22*k,0.085*k)
			s.quad(o,front[i],front[j],o,Vector3.BACK,Shaper.WOOD,c)
		box(0,0.36*k,0.092*k,0.046*k,0.52*k,0.018*k,Color("2e1f18"),Shaper.WOOD)
		box(0,0.88*k,0.085*k,0.070*k,0.135*k,0.018*k,c.darkened(0.45),Shaper.WOOD)
		if not fine: return
		s.tube(Vector3(0,0.31,0.0855)*k,Vector3(0,0.31,0.0862)*k,0.048*k,0.048*k,18,Shaper.PLAIN,Color("d8b878"),true)
		s.tube(Vector3(0,0.31,0.0862)*k,Vector3(0,0.31,0.0868)*k,0.040*k,0.040*k,18,Shaper.PLAIN,Color("17120f"),true)
		box(0,0.125*k,0.090*k,0.10*k,0.022*k,0.012*k,Color("2e1f18"),Shaper.WOOD)
		for i in 9: box(0,(0.44+i*0.048)*k,0.1015*k,0.044*k,0.003*k,0.002,STEEL,Shaper.METAL)
		for i in 6:
			var a := (i-2.5)*0.0065*k
			s.quad(Vector3(a-0.0007,0.135*k,0.104*k),Vector3(a+0.0007,0.135*k,0.104*k),Vector3(a+0.0007,0.90*k,0.104*k),Vector3(a-0.0007,0.90*k,0.104*k),Vector3.BACK,Shaper.PLAIN,Color("f0ead8"))
			var e := -1.0 if i<3 else 1.0
			rod(Vector3(e*0.034,0.905+i%3*0.036,0.085)*k,Vector3(e*0.056,0.905+i%3*0.036,0.085)*k,0.006*k,STEEL,6)
		box(0,1.0*k,0.02,0.05,0.03,0.05,INK))

func side4(kind: int,right: bool) -> void:
	match kind:
		18:
			if right:
				box(0,0,0.22,4.9,0.05,0.40,INK)
				for i in 6:
					for j in 3:
						var x := (i-2.5)*0.82
						var y := 0.05+j*0.41
						box(x,y,0.24,0.81,0.40,0.46,Color("f1ece0"))
						box(x,y+0.02,0.475,0.76,0.36,0.016,TINT[(i+j*2)%6].lerp(CREAM,0.38),Shaper.GLOSS)
						if fine:
							s.ell(Vector3(x+0.30,y+0.20,0.492),Vector3(0.018,0.018,0.012),10,6,Shaper.WOOD,WOOD)
							box(x-0.16,y+0.24,0.4845,0.20,0.07,0.003,CREAM)
							for q in 3: box(x+(q-1)*0.07-0.16,y+0.095,0.4835,0.045,0.008,0.002,INK)
				box(0,1.28,0.24,4.96,0.03,0.50,WOOD.lightened(0.15),Shaper.WOOD)
				if fine:
					for i in 6:   # 柜顶的小书包和积木
						var x := (i-2.5)*0.80
						if i%2: mold("书包%d" % i,x,1.31,0.22,func():
							var c := TINT[i%6].lerp(CREAM,0.15) as Color
							soft(0,0,0,0.26,0.31,0.15,c,0.06)
							soft(0,0.03,0.085,0.20,0.14,0.06,c.lightened(0.12),0.03)
							s.path([Vector3(-0.03,0.30,0),Vector3(-0.02,0.345,0),Vector3(0.02,0.345,0),Vector3(0.03,0.30,0)],0.007,6,Shaper.WOOL,c.darkened(0.25)))
						else: for q in 6: box(x+(q%3-1)*0.085+(0.04 if q>4 else 0.0),1.31+(0.075 if q>2 else 0.0),0.24,0.072,0.072,0.072,TINT[q].lerp(CREAM,0.15),Shaper.WOOD)
					for i in 6:
						box((i-2.5)*0.80,1.74+i%2*0.08,0.012,0.56,0.45,0.012,WOOD.lightened(0.25),Shaper.WOOD)
						label("童画%d" % i,(i-2.5)*0.80,1.76+i%2*0.08,0.0195,0.52,0.40)
			else:
				for i in 3:
					var x := (i-1)*1.6
					var c: Color = TINT[i].lerp(CREAM,0.12)
					box(x,0.625,0.42,1.12,0.03,0.58,WOOD.lightened(0.15),Shaper.WOOD)
					box(x,0.655,0.42,1.10,0.012,0.56,Color("f0e6d0"),Shaper.GLOSS)
					box(x,0.50,0.40,0.96,0.12,0.42,WOOD,Shaper.WOOD)
					for k: float in [-1,1]:
						for q: float in [-1,1]: rod(Vector3(x+k*0.50,0,0.42+q*0.24),Vector3(x+k*0.48,0.63,0.42+q*0.22),0.016,STEEL)
						rod(Vector3(x+k*0.49,0.12,0.20),Vector3(x+k*0.49,0.12,0.64),0.010,STEEL,6)
					# 小椅子：弯木座、弯木背、钢管腿
					soft(x,0.405,0.95,0.40,0.035,0.38,c,0.016,0.0,Shaper.GLOSS)
					soft(x,0.62,1.135,0.38,0.22,0.03,c,0.014,0.0,Shaper.GLOSS)
					for k: float in [-1,1]:
						rod(Vector3(x+k*0.17,0.40,1.12),Vector3(x+k*0.16,0.80,1.14),0.011,STEEL,6)
						for q: float in [-1,1]: rod(Vector3(x+k*0.19,0,0.95+q*0.18),Vector3(x+k*0.16,0.41,0.95+q*0.14),0.011,STEEL,6)
					if fine:
						tube(x+0.42,0.667,0.30,0.036,0.10,PACK[i*3],12,Shaper.GLOSS)
						for k in 6: rod(Vector3(x+0.42+cos(k*2.4)*0.012,0.68,0.30+sin(k*2.4)*0.012),Vector3(x+0.42+cos(k*2.4)*0.03,0.83+k%3*0.012,0.30+sin(k*2.4)*0.03),0.0045,PACK[k],6,Shaper.PLAIN)
						for k in 2: flat("本%d" % ((i+k*2)%6),x-0.36+k*0.02,0.669+k*0.004,0.32,0.18,0.24)
				box(0,1.15,0.02,3.5,1.09,0.035,WOOD,Shaper.WOOD)
				label("黑板",0,1.20,0.0385,3.38,0.99)
				box(0,1.13,0.08,3.4,0.022,0.09,WOOD,Shaper.WOOD)
				for i in 5 if fine else 0: rod(Vector3(-0.8+i*0.16,1.158,0.09),Vector3(-0.73+i*0.16,1.158,0.09),0.006,[CREAM,Color("e8b0a8"),Color("f0dc8a"),CREAM,Color("a8cfe0")][i],6,Shaper.PLAIN)
				if fine: soft(0.6,1.152,0.085,0.15,0.045,0.06,Color("5a6a74"),0.012)
		19:
			# 素色的花圈支在架上，下头一排叠好的白布
			box(0,0,0.24,5,0.46,0.46,Color("5a5c5a"),Shaper.WOOD)
			for i in 6 if fine else 0: box((i-2.5)*0.82,0.04,0.475,0.78,0.38,0.012,Color("666866"),Shaper.WOOD)
			box(0,0.46,0.24,5.04,0.03,0.50,Color("d8d6ce"),Shaper.GLOSS)
			for i in 5:
				var x := (i-2)*1.0
				var c := Vector3(x,1.30,0.22)
				if not fine:
					s.tube(c-Vector3(0,0,0.04),c+Vector3(0,0,0.04),0.42,0.42,12,Shaper.PLAIN,Color("e4e2d6"),true)
					continue
				mold("花圈%d" % (i%2),x,1.30,0.22,func():
					for k: float in [-1,1]: rod(Vector3(k*0.12,0.3,-0.06),Vector3(k*0.30,-0.81,-0.02),0.012,Color("8a7a60"),6,Shaper.WOOD)
					rod(Vector3(0,0.3,-0.06),Vector3(0,-0.81,-0.18),0.012,Color("8a7a60"),6,Shaper.WOOD)
					for q in 30:   # 松枝打底
						var a := q*TAU/30
						frond(Vector3(cos(a)*0.32,sin(a)*0.32,-0.02),Vector3(cos(a+0.35),sin(a+0.35),0.35),0.19,0.055,Color("3f5a44").lightened(q%3*0.06),0.0)
						frond(Vector3(cos(a)*0.24,sin(a)*0.24,-0.02),Vector3(-cos(a-0.4),-sin(a-0.4),0.4),0.12,0.045,Color("3f5a44").lightened(q%2*0.08),0.0)
					for q in 24:   # 两圈菊花
						var out := q<14
						var a := q*TAU/14 if out else (q-14)*TAU/10
						var r := 0.365 if out else 0.245
						s.push(Transform3D(Basis(Vector3.RIGHT,PI/2),Vector3(cos(a)*r,sin(a)*r,0.015)))
						var tone: Color = [Color("f2efe6"),Color("ead98a") if i%2 else Color("f2efe6"),Color("e4e2da")][q%3]
						s.lathe(Vector3.ZERO,[[0.030,0],[0.068,0.018],[0.058,0.034],[0.050,0.028]],10,Shaper.PLAIN,tone)
						s.lathe(Vector3(0,0.012,0),[[0.030,0],[0.044,0.026],[0.026,0.040],[0,0.036]],9,Shaper.PLAIN,tone.lightened(0.15))
						s.pop()
					s.tube(Vector3(0,0,-0.02),Vector3(0,0,0.045),0.17,0.165,24,Shaper.PLAIN,Color("f4f2ea"),true)
					label("奠",0,-0.15,0.047,0.30,0.30))
				for k in 2:
					var a := (k*2-1)*1.0
					s.push(Transform3D(Basis(Vector3.BACK,a*0.06),Vector3(x+a*0.27,0.50,0.32)))
					label("挽联%d" % k,0,0,0,0.105,0.66)
					s.pop()
			if fine: for i in 4: folded(-1.5+i*1.0,0.49,0.36,2,Color("e6e4dc"))
		20:
			if right:
				box(0,0,0.36,4.9,0.08,0.66,INK)
				box(0,0.08,0.38,5,0.54,0.74,Color("eceff0"),Shaper.GLOSS)
				box(0,0.16,0.755,4.96,0.26,0.014,accent,Shaper.GLOSS)
				if fine:
					for i in 26: box((i-12.5)*0.185,0.095,0.753,0.12,0.03,0.006,INK)
				box(0,0.60,0.38,4.96,0.035,0.72,STEEL,Shaper.METAL)
				box(0,0.62,0.06,5,0.62,0.06,Color("d8e0e2"),Shaper.METAL)
				box(0,1.22,0.26,5.02,0.04,0.50,STEEL,Shaper.METAL)
				for i in 6: box((i-2.5)*0.995,0.63,0.08,0.02,0.60,0.03,STEEL,Shaper.METAL)
				lamp(0,1.2,0.42,4.8,0.05)
				s.glass(Vector3(-2.5,0.65,0.745),Vector3(2.5,0.65,0.745),Vector3(2.5,1.22,0.505),Vector3(-2.5,1.22,0.505),Vector3(0,0.35,0.94))
				for i in 10:
					var x := (i-4.5)*0.48
					if not fine:
						box(x,0.65,0.42,0.43,0.06,0.44,[Color("a8362e"),Color("9a4a34"),Color("a9b6bc"),Color("f0e6cc"),Color("c2524a")][(i+variant*2)%5])
						continue
					mold("肉盘%d" % ((i+variant*2)%5),x,0.635,0.42,tray.bind((i+variant*2)%5))
					label("价%d" % (i%6),x,0.672,0.652,0.12,0.052)
				for i in 9 if fine else 0:   # 柜顶摆的熟食罐和袋
					goods(["袋·牛肉干","罐·午餐肉","袋·奶豆腐"][i%3],(i-4)*0.5,1.26,0.28,1.05)
				if fine: for i in 3: framed("菜%d" % [2,1,3][i],(i-1)*1.45,1.62,0.86,0.58,INK)
			else:
				box(0,0.08,0.36,4.86,0.03,0.60,STEEL,Shaper.METAL)
				for i in 6: for k: float in [-1,1]: box((i-2.5)*0.95,0,0.36+k*0.28,0.05,0.74,0.05,STEEL,Shaper.METAL)
				box(0,0.30,0.36,4.86,0.03,0.60,STEEL,Shaper.METAL)
				box(0,0.66,0.36,4.9,0.08,0.66,STEEL,Shaper.METAL)
				box(0,0.74,0.36,4.96,0.09,0.7,Color("c69a68"),Shaper.WOOD)
				for i in 7 if fine else 0:   # 台下的周转筐
					var x := (i-3)*0.66
					box(x,0.33,0.36,0.52,0.20,0.42,[Color("3f7fa8"),Color("c8503a"),Color("4a8a5a")][i%3])
					for q in 5: box(x+(q-2)*0.095,0.36,0.572,0.06,0.12,0.004,[Color("2f5f80"),Color("94382a"),Color("346444")][i%3])
				rod(Vector3(-2.45,2.24,0.3),Vector3(2.45,2.24,0.3),0.022,STEEL,10)
				for k: float in [-1,0,1]: rod(Vector3(k*2.3,2.24,0.3),Vector3(k*2.3,2.24,0),0.014,STEEL)
				for i in 9: hung((i-4)*0.54,i)
				if fine:
					scale(1.2,0.83,0.34)
					s.lathe(Vector3(-0.9,0.83,0.36),[[0.23,0],[0.24,0.01],[0.24,0.085],[0.23,0.095],[0,0.095]],24,Shaper.WOOD,Color("b9854c"))
					box(-0.95,0.927,0.36,0.20,0.004,0.095,Color("c9d2d5"),Shaper.METAL)
					box(-0.785,0.925,0.36,0.13,0.022,0.028,Color("3a2a20"),Shaper.WOOD)
					mold("肉块",-0.9,0.93,0.47,func(): soft(0,0,0,0.20,0.055,0.09,Color("a83a32"),0.022,0.0,Shaper.GLOSS))
					for i in 4: box(0.1+i*0.10,0.83,0.12,0.035,0.20,0.012,STEEL,Shaper.METAL)
					box(0.25,0.83,0.10,0.46,0.12,0.05,WOOD,Shaper.WOOD)
					for i in 2: goods("瓶·酱油",1.75+i*0.12,0.83,0.25)
					tube(2.05,0.83,0.28,0.08,0.16,CREAM,14,Shaper.GLOSS)
		21:
			if right:
				box(0,0,0.02,5,2.36,0.03,WOOD.darkened(0.45),Shaper.WOOD)
				box(0,0,0.22,4.9,0.06,0.38,INK)
				box(0,0.06,0.24,5,0.56,0.44,WOOD.darkened(0.12),Shaper.WOOD)
				for i in 6 if fine else 0:
					for j in 2:
						box((i-2.5)*0.82,0.09+j*0.265,0.465,0.78,0.245,0.014,WOOD.darkened(0.02),Shaper.WOOD)
						s.path([Vector3((i-2.5)*0.82-0.035,0.225+j*0.265,0.476),Vector3((i-2.5)*0.82-0.03,0.195+j*0.265,0.486),Vector3((i-2.5)*0.82+0.03,0.195+j*0.265,0.486),Vector3((i-2.5)*0.82+0.035,0.225+j*0.265,0.476)],0.005,5,Shaper.METAL,Color("d9b254"))
				for k in 5: box((k-2)*1.23,0.62,0.17,0.03,1.74,0.30,WOOD.darkened(0.12),Shaper.WOOD)
				box(0,2.36,0.19,5.06,0.05,0.38,WOOD.darkened(0.12),Shaper.WOOD)
				for j in 4:
					box(0,0.63+j*0.42,0.18,5,0.03,0.32,WOOD.darkened(0.12),Shaper.WOOD)
					lamp(0,1.03+j*0.42-0.012,0.05,4.9,0.012)
					for i in 24 if fine else 0:
						var x := (i-11.5)*0.203
						var y := 0.66+j*0.42
						if absf(fposmod(x+0.615,1.23)-0.615)>0.53 or (j==1 and absf(x-0.5)<0.12): continue
						match (i/2+j)%4:
							0: goods("茶%d" % ((i/2+j*2)%4),x,y,0.2,1.35)
							1:   # 立着的茶饼
								if i%2==0: mold("茶饼",x+0.10,y,0.17,func():
									s.push(Transform3D(Basis(Vector3.RIGHT,PI/2-0.16),Vector3(0,0.15,0)))
									s.lathe(Vector3.ZERO,[[0.12,-0.02],[0.145,-0.006],[0.138,0.012],[0.05,0.020],[0,0.020]],24,Shaper.WOOL,Color("e4d8b8"))
									s.pop()
									s.push(Transform3D(Basis(Vector3.RIGHT,-0.16),Vector3(0,0.15,0)))
									label("茶饼",0,-0.095,0.0225,0.19,0.19)
									s.pop()
									box(0,0,0.02,0.16,0.02,0.09,WOOD.darkened(0.3),Shaper.WOOD))
							2: mold("陶罐%d" % (i%3),x,y,0.19,func():
								s.lathe(Vector3.ZERO,[[0.055,0],[0.075,0.03],[0.080,0.09],[0.066,0.15],[0.045,0.17],[0.048,0.18]],16,Shaper.GLOSS,[Color("6a3f2c"),Color("4a6a5e"),Color("c9b892")][i%3])
								s.lathe(Vector3(0,0.178,0),[[0.054,0],[0.052,0.014],[0.014,0.024],[0.018,0.036],[0,0.040]],16,Shaper.GLOSS,[Color("5a3324"),Color("3f5a50"),Color("b9a680")][i%3]))
							3: goods("茶%d" % ((i/2+j)%4),x,y,0.2,1.15)
			else:
				# 长茶台，对着墙上的字画坐
				var dark := WOOD.darkened(0.35)
				box(0,0.685,0.45,2.9,0.065,0.72,dark,Shaper.WOOD)
				box(0,0.60,0.45,2.6,0.085,0.56,dark.darkened(0.15),Shaper.WOOD)
				for k: float in [-1,1]:
					for q: float in [-1,1]: box(k*1.30,0,0.45+q*0.26,0.075,0.69,0.075,dark,Shaper.WOOD)
					box(k*1.30,0.14,0.45,0.05,0.05,0.50,dark,Shaper.WOOD)
				for x: float in [-0.8,0.8]: mold("鼓凳%s" % fine,x,0,1.08,func():
					s.lathe(Vector3.ZERO,[[0.15,0],[0.165,0.02],[0.195,0.16],[0.195,0.26],[0.165,0.39],[0.16,0.40]],20 if fine else 8,Shaper.WOOD,WOOD.darkened(0.25))
					s.lathe(Vector3(0,0.395,0),[[0.172,0],[0.180,0.02],[0.165,0.05],[0,0.058]],20 if fine else 8,Shaper.WOOL,accent.lightened(0.15))
					if fine: for y: float in [0.055,0.345]: for i in 14: s.ell(Vector3(cos(i*TAU/14)*0.182,y,sin(i*TAU/14)*0.182),Vector3.ONE*0.008,6,4,Shaper.METAL,Color("c8a468")))
				if fine:
					box(0,0.75,0.42,0.92,0.035,0.42,Color("4a3626"),Shaper.WOOD)
					box(0,0.782,0.42,0.86,0.005,0.36,Color("2f231a"))
					for i in 17: box((i-8)*0.05,0.785,0.42,0.030,0.006,0.35,Color("6a4a32"),Shaper.WOOD)
					mold("茶壶",0,0.79,0.38,func():
						var clay := Color("7a3f2c")
						s.lathe(Vector3.ZERO,[[0.040,0],[0.066,0.018],[0.076,0.045],[0.066,0.075],[0.038,0.090],[0.034,0.094]],20,Shaper.GLOSS,clay)
						s.lathe(Vector3(0,0.092,0),[[0.040,0],[0.030,0.012],[0.008,0.016],[0.012,0.026],[0,0.032]],18,Shaper.GLOSS,clay.lightened(0.05))
						s.path([Vector3(0.065,0.035,0),Vector3(0.095,0.052,0),Vector3(0.115,0.088,0)],0.011,8,Shaper.GLOSS,clay)
						s.path([Vector3(-0.062,0.072,0),Vector3(-0.098,0.075,0),Vector3(-0.106,0.045,0),Vector3(-0.070,0.028,0)],0.007,8,Shaper.GLOSS,clay))
					for i in 5: s.lathe(Vector3(-0.32+i*0.16,0.792,0.54),[[0.016,0],[0.030,0.030],[0.032,0.036],[0.028,0.034],[0,0.008]],14,Shaper.GLOSS,Color("eef0e8"))
					s.lathe(Vector3(0.28,0.792,0.36),[[0.026,0],[0.040,0.03],[0.034,0.08],[0.040,0.09],[0.036,0.088],[0.03,0.03]],14,Shaper.GLOSS,Color("d8e2e0"))
					steam(-0.80,0.93,0.40,0.09,0.42)
					s.lathe(Vector3(-0.95,0.75,0.40),[[0.085,0],[0.095,0.012],[0.07,0.03],[0.085,0.10],[0.092,0.16],[0.06,0.20],[0,0.215]],18,Shaper.METAL,Color("4a4e50"))   # 铁壶
					var arc := []
					for k in 9: arc.append(Vector3(-0.95+cos(k*PI/8)*0.075,0.92+sin(k*PI/8)*0.11,0.40))
					s.path(arc,0.006,6,Shaper.METAL,Color("4a4e50"))
					s.path([Vector3(-0.87,0.84,0.40),Vector3(-0.82,0.88,0.40),Vector3(-0.80,0.93,0.40)],0.011,8,Shaper.METAL,Color("4a4e50"))
					vase(0.95,0.75,0.34)
					goods("茶1",0.70,0.75,0.30,0.9)
				for i in 3:
					var x := (i-1)*0.8
					box(x,1.02,0.018,0.52,1.24,0.008,Color("cbbd9c"),Shaper.WOOL)
					label("轴%d" % i,x,1.16,0.0235,0.42,0.97)
					for y: float in [1.02,2.26]: rod(Vector3(x-0.29,y,0.028),Vector3(x+0.29,y,0.028),0.015,WOOD.darkened(0.45),10,Shaper.WOOD)
				for k: float in [-1,1]: plant(k*1.95,0.40)
		22:
			if right:
				box(0,0,0.22,4.92,0.05,0.40,INK)
				box(0,0.05,0.24,5,0.90,0.46,Color("4f6470"))
				for i in 14 if fine else 0:
					for j in 5:
						var x := (i-6.5)*0.352
						var y := 0.065+j*0.175
						box(x,y,0.476,0.335,0.162,0.016,accent if (i+j)%5==0 else Color("8a9ca6"),Shaper.GLOSS)
						box(x,y+0.095,0.490,0.10,0.012,0.022,STEEL,Shaper.METAL)
						box(x,y+0.035,0.4855,0.12,0.042,0.003,CREAM)
						box(x-0.02,y+0.052,0.4875,0.06,0.006,0.002,INK)
				box(0,0.95,0.25,5.04,0.035,0.50,WOOD,Shaper.WOOD)
				box(0,1.0,0.02,5,1.32,0.025,Color("d9d4c6"))
				if not fine: for i in 9: box((i-4)*0.54,1.2,0.05,0.10,0.34,0.03,[STEEL,Color("c8402c"),WOOD][i%3])
				if fine: for i in 40: for j in 11: s.quad(Vector3((i-19.5)*0.122-0.006,1.05+j*0.118,0.0332),Vector3((i-19.5)*0.122+0.006,1.05+j*0.118,0.0332),Vector3((i-19.5)*0.122+0.006,1.062+j*0.118,0.0332),Vector3((i-19.5)*0.122-0.006,1.062+j*0.118,0.0332),Vector3.BACK,Shaper.PLAIN,Color("8a8474"))
				for i in 17 if fine else 0:
					tool((i-8)*0.285,1.12,i)
					if fine and i%3!=1: tool((i-8)*0.285,1.74,i+3)
				if fine:
					for i in 4: mold("电钻",(i-1.5)*1.1,0.985,0.28,func():
						s.tube(Vector3(0,0.16,-0.10),Vector3(0,0.16,0.06),0.036,0.032,14,Shaper.GLOSS,Color("2f7a8a"),true)
						s.tube(Vector3(0,0.16,0.06),Vector3(0,0.16,0.12),0.026,0.014,12,Shaper.METAL,INK,true)
						rod(Vector3(0,0.16,0.12),Vector3(0,0.16,0.19),0.004,STEEL,6)
						s.hexa([Vector3(-0.02,0.03,-0.10),Vector3(0.02,0.03,-0.10),Vector3(0.02,0.03,-0.05),Vector3(-0.02,0.03,-0.05),Vector3(-0.022,0.14,-0.06),Vector3(0.022,0.14,-0.06),Vector3(0.022,0.14,-0.005),Vector3(-0.022,0.14,-0.005)],Shaper.PLAIN,INK)
						soft(0,0,-0.07,0.075,0.05,0.12,Color("2f7a8a"),0.012,0.0,Shaper.GLOSS))
			else:
				# 管材靠架，漆桶码成垛，灯具水暖上架
				for y: float in [0.45,1.55]: 
					rod(Vector3(-2.48,y,0.40),Vector3(-1.10,y,0.40),0.016,INK,8,Shaper.PLAIN)
					for k: float in [-2.48,-1.10]: rod(Vector3(k,y,0.0),Vector3(k,y,0.40),0.016,INK,8,Shaper.PLAIN)
				for i in 15 if fine else 5:
					var x := -2.40+i*(0.088 if fine else 0.27)
					var r := 0.022+i%3*0.009
					var c: Color = [CREAM,Color("b4bcc0"),Color("c0703f")][i%3]
					var mat: int = [Shaper.GLOSS,Shaper.METAL,Shaper.METAL][i%3]
					s.tube(Vector3(x,0,0.34),Vector3(x,2.2-i%4*0.12,0.13),r,r,12 if fine else 6,mat,c,true)
					if fine: s.tube(Vector3(x,2.2-i%4*0.12,0.13),Vector3(x,2.2005-i%4*0.12,0.13),r*0.7,r*0.7,10,Shaper.PLAIN,INK,true)
				for i in 6:
					for j in 3-i/3:
						var x := -0.75+i*0.36
						if not fine: 
							tube(x,j*0.36,0.32,0.165,0.32,PACK[i],8)
							continue
						mold("漆桶%d" % ((i+j*2)%4),x,j*0.352,0.32,func():
							s.lathe(Vector3.ZERO,[[0.150,0],[0.155,0.008],[0.165,0.31],[0.172,0.315],[0.172,0.335],[0.158,0.340],[0.150,0.332],[0,0.332]],22,Shaper.GLOSS,CREAM)
							sticker("桶%d" % ((i+j*2)%4),0,0.05,0,0.1655,0.20,22)
							s.path([Vector3(-0.166,0.26,0.02),Vector3(-0.13,0.17,0.125),Vector3(0,0.13,0.178),Vector3(0.13,0.17,0.125),Vector3(0.166,0.26,0.02)],0.004,5,Shaper.METAL,STEEL))
				if fine:
					mold("梯子",0.85,0,0.10,func():
						for k: float in [-1,1]: s.tube(Vector3(k*0.24,0,0.26),Vector3(k*0.18,2.1,0.0),0.024,0.022,8,Shaper.METAL,Color("d8a03a"),true)
						for q in 7: box(0,0.24+q*0.28,0.23-q*0.035,0.44-q*0.014,0.022,0.07,STEEL,Shaper.METAL))
				for j in 5:
					box(1.95,0.1+j*0.45,0.26,1.0,0.03,0.44,STEEL,Shaper.METAL)
					for i in 3 if fine else 0:
						var x := 1.63+i*0.32
						var y := 0.13+j*0.45
						if j==2 and i==1: continue
						match j%3:
							0: mold("水管卷%d" % (i%3),x,y,0.28,func():
								for q in 4: s.lathe(Vector3(0,0.004+q*0.032,0),[[0.075,0.016],[0.09,0.002],[0.125,0.002],[0.138,0.016],[0.125,0.030],[0.09,0.030],[0.075,0.016]],18,Shaper.GLOSS,[Color("4a8a5a"),Color("c8783a"),Color("3f6f9a")][i%3].darkened(q%2*0.08)))
							1: mold("灯泡",x,y,0.28,func():
								for q in 4:
									var o := Vector3((q%2-0.5)*0.13,0,(q/2-0.5)*0.14)
									box(o.x,0,o.z,0.11,0.12,0.11,[Color("e8b83a"),Color("3f6f9a")][q%2])
									s.ell(o+Vector3.UP*0.165,Vector3(0.036,0.042,0.036),12,8,Shaper.GLOSS,Color("fbf4dc"))
									s.lathe(o+Vector3.UP*0.12,[[0.016,0],[0.018,0.014]],8,Shaper.METAL,STEEL)
								pass)
							2: mold("龙头",x,y,0.28,func():
								box(0,0,0,0.22,0.015,0.18,CREAM)
								s.lathe(Vector3(0,0.015,-0.03),[[0.028,0],[0.028,0.01],[0.017,0.016],[0.017,0.13],[0.026,0.14],[0.026,0.155],[0,0.16]],14,Shaper.METAL,Color("d4dcdf"))
								s.path([Vector3(0,0.12,-0.03),Vector3(0,0.155,0.02),Vector3(0,0.15,0.075),Vector3(0,0.115,0.09)],0.012,8,Shaper.METAL,Color("d4dcdf"))
								rod(Vector3(0,0.172,-0.03),Vector3(0.07,0.20,-0.03),0.008,Color("d4dcdf"),6))
				for k: float in [-1,1]: for q: float in [-1,1]: box(1.95+k*0.49,0,0.26+q*0.20,0.03,2.2,0.03,STEEL,Shaper.METAL)
		23:
			if right:
				for j in 5:
					box(0,0.10+j*0.42,0.3,5,0.035,0.56,WOOD,Shaper.WOOD)
					for i in 17 if fine else 6:
						var step := 0.288 if fine else 0.8
						var x := (i-(8.0 if fine else 2.5))*step
						if j==2 and absf(x-0.5)<0.2: continue
						var c: Color = [Color("a9606a"),Color("cdbf9c"),Color("5a7f8a"),Color("8a9a6a"),Color("c98f5a"),Color("6a5a7a"),Color("e6dcc8"),Color("7a4a3a"),Color("9ab0b8"),Color("3f4a5a")][(i*3+j*2)%10]
						if not fine:
							s.tube(Vector3(x,0.25+j*0.42,0.05),Vector3(x,0.25+j*0.42,0.58),0.115,0.115,7,Shaper.WOOL,c,true)
							continue
						mold("布卷%s" % c.to_html(),x,0.135+j*0.42,0,func():
							var y := 0.112
							s.tube(Vector3(0,y,0.05),Vector3(0,y,0.565),0.110,0.110,16,Shaper.WOOL,c)
							for q in 4: s.tube(Vector3(0,y,0.565+q%2*0.004),Vector3(0,y,0.566+q%2*0.004),0.110-q*0.021,0.110-q*0.021,16,Shaper.WOOL,c.darkened(0.10+q%2*0.16),true)
							s.tube(Vector3(0,y,0.55),Vector3(0,y,0.588),0.026,0.026,10,Shaper.WOOL,Color("b99a6c"),true)
							s.tube(Vector3(0,y,0.588),Vector3(0,y,0.5885),0.019,0.019,8,Shaper.PLAIN,Color("3a2c20"),true)
							s.quad(Vector3(-0.02,y-0.109,0.10),Vector3(-0.02,y-0.109,0.56),Vector3(0.09,y-0.105,0.56),Vector3(0.09,y-0.105,0.10),Vector3.UP,Shaper.WOOL,c.darkened(0.1)))
				for k in 4: for q: float in [-1,1]: box((k-1.5)*1.65,0,0.3+q*0.25,0.045,2.24,0.05,WOOD.darkened(0.12),Shaper.WOOD)
				if fine: for i in 7: soft((i-3)*0.66,2.0+0.04,0.3,0.40,0.24,0.18,[Color("a9606a"),Color("cdbf9c"),Color("5a7f8a"),Color("c98f5a")][i%4].lightened(0.1),0.08)
			else:
				rod(Vector3(-2.52,2.46,0.2),Vector3(2.52,2.46,0.2),0.024,Color("b8935a"),12)
				for k: float in [-1,1]: s.ell(Vector3(k*2.54,2.46,0.2),Vector3(0.045,0.04,0.04),12,8,Shaper.METAL,Color("b8935a"))
				for i in 6:
					var n := (i+variant*2)%6
					var x := (i-2.5)*0.83
					var c: Color = Sheet.TONE["布%d" % n]
					if not fine:
						curtain(x-0.40,x+0.40,0.05,2.40,0.20,3,0.050,Color.WHITE,"布%d" % n)
						continue
					alive(8,20,Vector3(x,2.40,0.20),func():   # 帘子轻轻晃，束带跟着
						curtain(x-0.40,x+0.40,0.05,2.40,0.20,6,0.050,Color.WHITE,"布%d" % n)
						curtain(x-0.41,x+0.41,1.02,1.09,0.255,6,0.022,c.lightened(0.25),""))
					for q in 7:   # 挂环、帘头、束带
						s.path([Vector3(x-0.36+q*0.12,2.40,0.22),Vector3(x-0.36+q*0.12,2.485,0.235),Vector3(x-0.36+q*0.12,2.485,0.165)],0.005,5,Shaper.METAL,Color("b8935a"))
					curtain(x-0.405,x+0.405,2.20,2.42,0.235,6,0.045,c.darkened(0.15),"")
		24:
			if right: shelf(4.9,false,kind,right,"文具")
			else:
				for i in 3:
					var x := (i-1)*1.55
					var body := Color("e4e6e4")
					box(x,0,0.42,0.90,0.04,0.60,INK)
					soft(x,0.04,0.42,0.98,0.93,0.68,body,0.025,0.0,Shaper.GLOSS)
					box(x,0.70,0.755,0.72,0.115,0.02,Color("2f373c"))   # 出纸口
					box(x,0.70,0.80,0.60,0.012,0.10,Color("4c555c"))
					for q in 3 if fine else 1:
						box(x,0.075+q*0.205,0.764,0.88,0.19,0.018,Color("ced3d3"),Shaper.GLOSS)
						box(x,0.215+q*0.205,0.776,0.24,0.028,0.008,Color("5a646a"))
						if fine: box(x+0.34,0.11+q*0.205,0.7745,0.09,0.05,0.002,CREAM)
					box(x,0.97,0.41,0.96,0.02,0.64,INK)
					soft(x,0.985,0.37,0.92,0.12,0.56,Color("4c555c"),0.03,0.0,Shaper.GLOSS)
					if fine:   # 自动进稿器、面板、出纸盘
						soft(x-0.22,1.10,0.36,0.44,0.05,0.36,Color("59636a"),0.018,0.0,Shaper.GLOSS)
						for q in 3: s.quad(Vector3(x-0.10,1.152+q*0.002,0.24),Vector3(x+0.20,1.175+q*0.002,0.24),Vector3(x+0.20,1.175+q*0.002,0.46),Vector3(x-0.10,1.152+q*0.002,0.46),Vector3.UP,Shaper.PLAIN,Color("fbfaf4"))
						s.push(Transform3D(Basis(Vector3.RIGHT,-0.95),Vector3(x+0.28,1.03,0.70)))
						soft(0,-0.01,-0.012,0.36,0.20,0.03,INK,0.010,0.0,Shaper.GLOSS)
						label("复印面板",0,0.004,0.0045,0.33,0.165,SHINE)
						s.pop()
					box(x-0.62,0.755,0.42,0.27,0.018,0.46,Color("c4cac8"),Shaper.GLOSS)
					rod(Vector3(x-0.50,0.755,0.42),Vector3(x-0.48,0.62,0.42),0.014,STEEL)
					for k: float in [-1,1]: box(x-0.62,0.773,0.42+k*0.22,0.27,0.03,0.014,Color("c4cac8"),Shaper.GLOSS)
					box(x-0.62,0.773,0.42,0.22,0.012,0.31,Color("fbfaf4"))
				if fine:
					for i in 3: framed(["画0","菜4","画2"][i],(i-1)*1.55,1.50,0.88,0.60,INK)
					for i in 2:   # 地上成箱的纸
						for q in 3:
							box(0.79+(i-0.5)*0.0,q*0.115,0.24,0.32,0.11,0.24,Color("d8c4a0") if q%2 else Color("e8ecec"))
							label("价%d" % q,0.79,0.03+q*0.115,0.3612,0.12,0.05)

## 冷柜里一盘
func tray(n: int) -> void:
	box(0,0,0,0.43,0.012,0.44,Color("d8e0e2"),Shaper.METAL)
	for k: float in [-1,1]:
		box(k*0.211,0.012,0,0.008,0.026,0.44,STEEL,Shaper.METAL)
		box(0,0.012,k*0.216,0.43,0.026,0.008,STEEL,Shaper.METAL)
	for q in 10:   # 垫的生菜
		var a := q*TAU/10
		frond(Vector3(cos(a)*0.13,0.018,sin(a)*0.13),Vector3(cos(a),0.35,sin(a)),0.08,0.07,Color("6fa04a").lightened(q%3*0.07),0.1)
	for q in 6:
		var o := Vector3((q%3-1)*0.125,0.018,(q/3-0.5)*0.19)
		match n:
			0:   # 牛羊肉块，带一条白油
				soft(o.x,o.y,o.z,0.115,0.065,0.15,Color("9a2c28"),0.028,0.01,Shaper.GLOSS)
				soft(o.x,o.y+0.045,o.z-0.055,0.108,0.028,0.038,Color("ecd6c4"),0.012,0.0,Shaper.GLOSS)
			1:   # 香肠
				for m in 2: s.path([o+Vector3((m-0.5)*0.05,0.024+m*0.01,-0.08),o+Vector3((m-0.5)*0.05+0.01,0.028+m*0.01,0),o+Vector3((m-0.5)*0.05,0.024+m*0.01,0.08)],0.021,9,Shaper.GLOSS,Color("8f3f2a").lightened(m*0.08))
				for m in 2: for k: float in [-1,1]: s.ell(o+Vector3((m-0.5)*0.05,0.024+m*0.01,k*0.08),Vector3(0.021,0.021,0.014),8,5,Shaper.GLOSS,Color("7a3322"))
			2:   # 鱼
				if q%3==2 and q>2: continue
				s.ell(o+Vector3(0,0.026,0),Vector3(0.030,0.024,0.085),12,7,Shaper.METAL,Color("a9b8c0"))
				s.ell(o+Vector3(0,0.018,0.0),Vector3(0.027,0.018,0.078),10,5,Shaper.GLOSS,Color("e4e8e6"))
				for k: float in [-1,1]:
					frond(o+Vector3(0,0.026,-0.078),Vector3(k*0.7,0.15,-1),0.055,0.026,Color("7f9098"),0.0)
					s.ell(o+Vector3(k*0.021,0.034,0.062),Vector3.ONE*0.006,6,4,Shaper.GLOSS,INK)
			3:   # 豆腐、豆干
				soft(o.x,o.y,o.z,0.112,0.07 if q%2 else 0.045,0.165,Color("f2ead2") if q%2 else Color("b98a52"),0.008)
			4:   # 切片的肉，层层叠着
				for m in 6: s.ell(o+Vector3(0,0.020+m*0.004,(m-2.5)*0.026),Vector3(0.056,0.010,0.028),9,4,Shaper.GLOSS,Color("c2524a") if m%2 else Color("eccabc"))

## 挂杆上的一件：羊腿、排骨、腊肠
func hung(x: float,n: int) -> void:
	if not fine: return box(x,1.45,0.3,0.16,0.55,0.12,Color("a8443a"))
	mold("挂肉%d" % (n%3),x,2.24,0.3,_hung.bind(n))

func _hung(n: int) -> void:
	s.path([Vector3(0,0.0,0.028),Vector3(0,0.030,0),Vector3(0,0,-0.026),Vector3(0,-0.16,-0.01),Vector3(0,-0.20,0.012),Vector3(0,-0.17,0.03)],0.006,6,Shaper.METAL,STEEL)
	match n%3:
		0:   # 羊腿
			loft([ring(Vector3(0,-0.88,0),0.045,0.04,12),ring(Vector3(0.01,-0.82,0),0.098,0.078,12,0.04),ring(Vector3(0.012,-0.68,0),0.118,0.092,12,0.05),ring(Vector3(0.0,-0.50,0),0.092,0.075,12,0.04),ring(Vector3(-0.01,-0.36,0),0.048,0.044,12),ring(Vector3(-0.01,-0.24,0),0.026,0.026,12),ring(Vector3(-0.01,-0.17,0),0.030,0.028,12)],Color("a8443a"),Shaper.GLOSS)
			loft([ring(Vector3(0.035,-0.80,0.02),0.070,0.066,10),ring(Vector3(0.045,-0.66,0.02),0.080,0.074,10),ring(Vector3(0.028,-0.50,0.015),0.060,0.056,10),ring(Vector3(0.004,-0.38,0.01),0.028,0.030,10)],Color("e6c8b0"),Shaper.GLOSS)
			rod(Vector3(-0.01,-0.24,0),Vector3(-0.01,-0.12,0),0.013,Color("f0e6d4"),8,Shaper.PLAIN)
		1:   # 一扇排骨
			for q in 8:
				var w := 0.10+0.03*sin(q*0.5)
				s.path([Vector3(-w,-0.24-q*0.066,-0.01),Vector3(0,-0.25-q*0.066,0.03),Vector3(w,-0.26-q*0.066,-0.005)],0.014,7,Shaper.PLAIN,Color("ecdcc4"))
			loft([ring(Vector3(0,-0.78,0),0.11,0.018,12),ring(Vector3(0,-0.5,0),0.135,0.024,12),ring(Vector3(0,-0.2,0),0.09,0.02,12)],Color("a63c34"),Shaper.GLOSS)
		2:   # 几串腊肠
			for q in 4:
				for m in 3: s.ell(Vector3((q-1.5)*0.052,-0.29-m*0.155,(q%2)*0.02),Vector3(0.022,0.075,0.022),9,7,Shaper.GLOSS,Color("8a2f24").lightened((q+m)%3*0.05))
				rod(Vector3((q-1.5)*0.012,-0.17,0),Vector3((q-1.5)*0.052,-0.23,(q%2)*0.02),0.003,CREAM,4,Shaper.PLAIN)

## 洞洞板上挂的家什
func tool(x: float,y: float,n: int) -> void:
	mold("工具%d%s" % [posmod(n,6),fine],x,y,0.05,_tool.bind(n))

func _tool(n: int) -> void:
	var grip: Color = [Color("c8402c"),Color("e0a02c"),Color("2f6f9a")][posmod(n,3)]
	match posmod(n,6):
		0:   # 羊角锤
			s.lathe(Vector3.ZERO,[[0.012,0],[0.017,0.02],[0.014,0.14],[0.010,0.16],[0.011,0.36]],8,Shaper.WOOD,WOOD)
			s.tube(Vector3(-0.07,0.375,0),Vector3(0.02,0.375,0),0.020,0.016,10,Shaper.METAL,STEEL,true)
			for k: float in [-1,1]: s.path([Vector3(0.02,0.38,k*0.006),Vector3(0.06,0.375,k*0.010),Vector3(0.088,0.35,k*0.012)],0.007,6,Shaper.METAL,STEEL)
		1:   # 手锯
			s.hexa([Vector3(-0.012,0,0),Vector3(0.030,0,0),Vector3(0.030,0,0.003),Vector3(-0.012,0,0.003),Vector3(-0.055,0.36,0),Vector3(0.045,0.36,0),Vector3(0.045,0.36,0.003),Vector3(-0.055,0.36,0.003)],Shaper.METAL,Color("c4ccd0"))
			s.path([Vector3(-0.045,0.36,0),Vector3(-0.055,0.47,0),Vector3(0.0,0.485,0),Vector3(0.045,0.45,0),Vector3(0.04,0.36,0)],0.013,8,Shaper.GLOSS,grip)
		2:   # 扳手一套
			for q in 4:
				var h := 0.36-q*0.055
				box((q-1.5)*0.055,0.45-h,0,0.016,h-0.05,0.007,STEEL,Shaper.METAL)
				s.tube(Vector3((q-1.5)*0.055,0.43,-0.004),Vector3((q-1.5)*0.055,0.43,0.006),0.022,0.022,10,Shaper.METAL,STEEL,true)
				for k: float in [-1,1]: box((q-1.5)*0.055+k*0.012,0.43-h,0,0.010,0.034,0.007,STEEL,Shaper.METAL)
		3:   # 钳子
			for k: float in [-1,1]:
				s.path([Vector3(k*0.040,0.10,0),Vector3(k*0.034,0.22,0),Vector3(k*0.008,0.30,0)],0.012,8,Shaper.GLOSS,grip)
				s.hexa([Vector3(k*0.002,0.30,-0.006),Vector3(k*0.024,0.30,-0.006),Vector3(k*0.024,0.30,0.008),Vector3(k*0.002,0.30,0.008),Vector3(k*0.001,0.39,-0.004),Vector3(k*0.009,0.39,-0.004),Vector3(k*0.009,0.39,0.005),Vector3(k*0.001,0.39,0.005)],Shaper.METAL,STEEL)
		4:   # 螺丝刀三把
			for q in 3:
				s.lathe(Vector3((q-1)*0.058,0.27,0),[[0.008,0],[0.017,0.02],[0.017,0.10],[0.010,0.115],[0,0.116]],8,Shaper.GLOSS,[Color("c8402c"),Color("e0a02c"),Color("2f6f9a")][q])
				rod(Vector3((q-1)*0.058,0.08+q*0.03,0),Vector3((q-1)*0.058,0.27,0),0.005,STEEL,6)
		5:   # 电线盘
			s.push(Transform3D(Basis(Vector3.RIGHT,PI/2),Vector3(0,0.28,0)))
			s.lathe(Vector3.ZERO,[[0.115,0],[0.115,0.008],[0.070,0.012],[0.105,0.016],[0.108,0.034],[0.105,0.052],[0.070,0.056],[0.115,0.060],[0.115,0.068],[0.03,0.070],[0.028,0.060]],18,Shaper.GLOSS,grip)
			s.pop()
