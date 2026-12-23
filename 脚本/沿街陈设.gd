extends RefCounted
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
	[Shaper.PLAIN,"cdc4b4",Shaper.PLAIN,"ece6d8","2f7566","a5402f"],
	[Shaper.PLAIN,"b9b0a0",Shaper.WALL_TILE,"e6e8df","4d7f3c","c07a2c"],
	[Shaper.PLAIN,"d8dcd8",Shaper.PLAIN,"eef1ec","1f7d62","2b6f94"],
	[Shaper.PLAIN,"cdbfa6",Shaper.PLAIN,"f0e8d4","2f6285","c9853a"],
	[Shaper.PLAIN,"b5b8ad",Shaper.PLAIN,"e9ece2","587a4c","a9607a"],
	[Shaper.PLAIN,"b79d84",Shaper.WALL_TILE,"efe6d2","9b3a26","356a58"],
	[Shaper.PLANK,"a9794f",Shaper.PLAIN,"efe3d0","6d4a34","3f6256"],
	[Shaper.PLAIN,"6d5d55",Shaper.BRICK,"8a4a38","8f2c20","3a2a24"],
	[Shaper.PLANK,"b48a5e",Shaper.PLAIN,"e9e7e2","39434e","a8502f"],
	[Shaper.PLAIN,"b8b6b2",Shaper.PLAIN,"ebe6e0","6b4a5c","34424c"],
	[Shaper.PLANK,"9c7350",Shaper.PLAIN,"efe8de","7a5a48","4a5a58"],
	[Shaper.PLAIN,"d5d8da",Shaper.PLAIN,"f1f3f4","2f5f94","c2632c"],
	[Shaper.PLAIN,"d9d2c4",Shaper.PLAIN,"f0e9da","2f4a5a","7d5a2c"],
	[Shaper.PLAIN,"c2ccd0",Shaper.WALL_TILE,"e4edf0","3c7f9c","4c8f86"],
	[Shaper.PLAIN,"a58c74",Shaper.PLAIN,"e9ddc6","6e4a30","3a4f5c"],
	[Shaper.PLAIN,"cfc8b6",Shaper.PLAIN,"eef0e2","c98a3a","4f8f88"],
	[Shaper.PLANK,"8c6240",Shaper.PLAIN,"e8dcc4","4a5d4a","6a3f34"],
	[Shaper.PLANK,"b8875a",Shaper.PLAIN,"ece6e2","4a3a52","7a4a34"],
	[Shaper.PLANK,"c49a66",Shaper.PLAIN,"f4ecd2","4f8a78","d08a3c"],
	[Shaper.PLAIN,"8f9290",Shaper.PLAIN,"d9d8d0","3a4044","4a4a42"],
	[Shaper.PLAIN,"aeb0ab",Shaper.WALL_TILE,"eceeea","a03a30","2f6f86"],
	[Shaper.PLANK,"7d5638",Shaper.PLAIN,"e6d8bc","5c3c28","3d5a44"],
	[Shaper.PLAIN,"9d9a92",Shaper.PLAIN,"dcd8cc","c08a28","35608c"],
	[Shaper.PLANK,"ad8258",Shaper.PLAIN,"efe7da","8a5f6a","5a7284"],
	[Shaper.PLAIN,"c6c4bc",Shaper.PLAIN,"eceae2","3a6a8c","5a5f66"]]
var cache := {}
var paint := ShaderMaterial.new()
var s: Shaper
var fine := true
var accent: Color
var variant := 0
var laid := true   # 桌上先摆好碗。能点菜的店空着，等店员端

func _init() -> void:
	paint.shader = preload("res://着色器/沿街室内.gdshader")

func box(x,y,z,w,h,d,c,mat := Shaper.PLAIN) -> void:
	s.box(x-w/2.0,y,z-d/2.0,x+w/2.0,y+h,z+d/2.0,mat,c,{ny=null} if y<=0.001 else {})

func tube(x,y,z,r,h,c,n := 12,mat := Shaper.PLAIN) -> void:
	s.tube(Vector3(x,y,z),Vector3(x,y+h,z),r,r,n,mat,c,true)

func lamp(x,y,z,w,d) -> void:
	box(x,y,z,w,0.035,d,LIGHT,Shaper.GLOW)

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
	var label := Label3D.new()
	label.font = preload("res://资源/字体.tres")
	label.font_size = 56
	label.pixel_size = 0.0052
	label.text = b.title
	label.position = Vector3(0,2.55,-7.83)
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
		var right: bool = (k>0)!=(b.variant==1)
		var depth: float = widths[b.layout][int(right)]
		if b.layout==17 and not right:   # 琴键那一截只挡到键盘底下，伸手够得着键
			block(goods,k*(2-depth/2)*w/4.2,0,middle(b.layout,right),depth*w/4.2,0.7,5.12)
			depth = 0.46
		block(goods,k*(2-depth/2)*w/4.2,0,middle(b.layout,right),depth*w/4.2,1.1,4.52 if b.layout in SERVE and not right else 5.12)
	block(goods,0,0,-6.95,2,1.12,0.6)
	# 门槛前的短坡，水平投影覆盖原有台阶
	block(body,door,-0.024,0.47,w*1.55/4.2,0.08,1.02,0.115)

## 一侧家具的正中在多深的地方
static func middle(kind: int,right: bool) -> float: return -3.55 if kind in SERVE and not right else -3.88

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
		jobs[i][3] = hand.surfaces(),jobs.size(),-1,true)
	while not WorkerThreadPool.is_group_task_completed(group):
		if Shaper.Cover.busy: Shaper.Cover.tick()
		OS.delay_msec(4)
	WorkerThreadPool.wait_for_group_task_completion(group)
	for q in jobs: cache[Vector3i(q[0],q[1],int(q[2]))] = commit(q[3])

func model(kind: int,v: int,near: bool) -> Mesh:
	var key := Vector3i(kind,v,int(near))
	if not cache.has(key):
		draw(kind,v,near)
		cache[key] = commit(surfaces())
	return cache[key]

func draw(kind: int,v: int,near: bool) -> void:
	s = Shaper.new(kind*41+v)
	fine = near
	variant = v
	var style: Array = STYLE[kind]
	accent = Color(style[4+v])
	var wall := Color(style[3])
	box(0,-0.08,-4,4.2,0.08,8,Color(style[1]),style[0])
	box(0,2.9,-4,4.2,0.08,8,Color("e9e4d8") if kind!=7 else Color("3a322e"))
	box(0,2.28,-0.055,4.2,0.62,0.09,INK)
	box(0,0,-7.95,4.2,2.9,0.1,accent)
	for k: float in [-1,1]:
		box(k*2.05,0,-4,0.1,2.9,8,wall,style[2])
		box(k*1.985,2.62,-4,0.05,0.07,7.9,accent)
		box(k*1.98,0,-4,0.04,0.13,7.9,accent.darkened(0.35))
	if kind in [6,7,16,21]:   # 吃饭、喝茶、看书的地方挂吊灯
		for j in 4:
			tube(0,2.45,-1.1-j*1.75,0.012,0.45,INK,6)
			s.lathe(Vector3(0,2.42,-1.1-j*1.75),[[0.2,0],[0.17,0.1],[0.05,0.22]],14 if fine else 8,Shaper.PLAIN,accent.lightened(0.1))
			tube(0,2.415,-1.1-j*1.75,0.17,0.02,LIGHT,10,Shaper.GLOW)
		for k: float in [-1,1]: lamp(k*1.6,2.86,-4,0.05,7.4)
	else:
		for j in 4:
			box(0,2.83,-1-j*1.9,1.3,0.07,0.42,STEEL,Shaper.METAL)
			lamp(0,2.81,-1-j*1.9,1.22,0.36)
	if fine:
		# 空调内机、出风口、消防栓、挂钟
		box(1.52,2.42,-7.8,0.8,0.29,0.21,Color("f1f1ec"))
		box(1.52,2.45,-7.69,0.72,0.045,0.02,STEEL,Shaper.METAL)
		s.tube(Vector3(-1.45,2.1,-7.89),Vector3(-1.45,2.1,-7.86),0.17,0.17,18,Shaper.PLAIN,INK,true)
		s.tube(Vector3(-1.45,2.1,-7.86),Vector3(-1.45,2.1,-7.85),0.15,0.15,18,Shaper.PLAIN,CREAM,true)
		box(-1.45,2.1,-7.84,0.012,0.11,0.008,INK)
		box(-1.41,2.1,-7.84,0.08,0.012,0.008,INK)
		tube(-1.78,0,-7.72,0.075,0.44,Color("b5392c"),10)
		tube(-1.78,0.44,-7.72,0.03,0.08,INK,8)
		if not kind in [19]:
			for j in 3:
				box((j-1)*0.85,1.58,-7.875,0.77,0.62,0.04,INK if kind in [5,6,7,21] else CREAM)
				var ink := CREAM if kind in [5,6,7,21] else INK
				for i in 4: box((j-1)*0.85-0.06,1.7+i*0.11,-7.85,0.46-i%2*0.12,0.025,0.012,ink)
				box((j-1)*0.85+0.27,1.7,-7.85,0.1,0.35,0.012,accent.lightened(0.25))
		box(0,0,-0.55,1.5,0.012,0.7,accent.darkened(0.45),Shaper.WOOL)
	if v: s.push(Transform3D(Basis.from_scale(Vector3(-1,1,1)),Vector3.ZERO))
	for k: float in [-1,1]:
		s.at(k*1.99,0,middle(kind,k>0),-k*PI/2)
		side(kind,k>0)
		s.pop()
	counter()
	if v: s.pop()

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

func commit(made: Dictionary) -> Mesh:
	var mesh := ArrayMesh.new()
	for k in made:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,made[k])
		var name: String = Shaper.SURFACES[k]
		mesh.surface_set_name(mesh.get_surface_count()-1,name)
		mesh.surface_set_material(mesh.get_surface_count()-1,paint if name=="实体" else load("res://资源/%s.tres" % name))
	return mesh

func shelf(width: float,cold: bool) -> void:
	box(0,0,0.04,width,2.12,0.08,STEEL if cold else WOOD,Shaper.METAL if cold else Shaper.WOOD)
	box(0,0,0.27,width,0.19,0.54,INK)
	box(0,1.91,0.27,width,0.2,0.54,accent)
	for i in 5:
		var y := 0.19+i*0.345
		box(0,y,0.3,width,0.03,0.46,CREAM)
		box(0,y-0.012,0.532,width,0.045,0.012,accent.lightened(0.35))
		if not fine:
			box(0,y+0.03,0.36,width-0.2,0.19,0.22,PACK[(i*3+variant)%10].lerp(CREAM,0.3))
			continue
		for j in floori(width/0.23)-1:
			var x := -width/2+0.2+j*0.23
			var run := j/3+i*2+variant*5   # 三个一排是同一种货
			if cold and i<2: bottle(x,y+0.03,0.42,run)
			else: goods(x,y+0.03,0.4,run)
			if j%3==1: box(x,y-0.02,0.54,0.12,0.05,0.008,LIGHT)
	for j in 5:
		var x := (j-2)*(width-0.05)/4
		box(x,0,0.3,0.05,2.1,0.5,INK)
	if cold:
		lamp(0,1.9,0.52,width-0.08,0.04)
		for j in 4:
			var x := (j-1.5)*(width-0.05)/4
			s.glass(Vector3(x-0.55,0.21,0.555),Vector3(x+0.55,0.21,0.555),Vector3(x+0.55,1.9,0.555),Vector3(x-0.55,1.9,0.555),Vector3.BACK)
			box(x+0.48,0.8,0.57,0.028,0.5,0.04,STEEL,Shaper.METAL)

## 一件货：纸盒、袋子、罐头、矮盒四种外形轮着来
func goods(x,y,z,n: int) -> void:
	var c: Color = PACK[posmod(n*7,10)]
	var mark: Color = PACK[posmod(n*7+5,10)]
	match posmod(n,4):
		0:
			box(x,y,z,0.17,0.22,0.15,c)
			box(x,y+0.07,z+0.077,0.13,0.08,0.006,mark)
		1:
			s.hexa([Vector3(x-0.09,y,z-0.05),Vector3(x+0.09,y,z-0.05),Vector3(x+0.09,y,z+0.07),Vector3(x-0.09,y,z+0.07),
				Vector3(x-0.085,y+0.25,z),Vector3(x+0.085,y+0.25,z),Vector3(x+0.085,y+0.25,z+0.012),Vector3(x-0.085,y+0.25,z+0.012)],Shaper.PLAIN,c)
			box(x,y+0.08,z+0.055,0.1,0.07,0.02,mark)
		2:
			for k: float in [-1,1]:
				tube(x+k*0.05,y,z+0.02,0.045,0.13,c,6)
				tube(x+k*0.05,y+0.13,z+0.02,0.042,0.008,STEEL,6,Shaper.METAL)
		3:
			for k in 2:
				box(x,y+k*0.085,z,0.19,0.08,0.17,c if k==0 else c.lightened(0.12))
				box(x-0.03,y+k*0.085+0.025,z+0.087,0.09,0.03,0.006,mark)

func counter() -> void:
	box(0,0,-6.95,1.94,0.95,0.57,WOOD,Shaper.WOOD)
	box(0,0.1,-6.65,1.85,0.74,0.04,accent)
	for j in 9 if fine else 0: box((j-4)*0.21,0.12,-6.625,0.02,0.7,0.02,accent.lightened(0.18))
	box(0,0.95,-6.95,2,0.06,0.68,CREAM)
	if fine:
		box(0.45,1.01,-6.94,0.34,0.05,0.3,INK)
		box(0.45,1.06,-6.94,0.08,0.18,0.08,STEEL,Shaper.METAL)
		box(0.45,1.23,-6.94,0.45,0.28,0.05,INK)
		box(0.45,1.25,-6.97,0.41,0.24,0.012,Color("7fb0c4"),Shaper.GLOW)
		# 收款码立牌、糖罐、小票机
		box(-0.32,1.01,-6.76,0.13,0.17,0.02,Color("2f8f5a"))
		box(-0.32,1.05,-6.748,0.09,0.09,0.006,CREAM)
		box(0.05,1.01,-6.98,0.16,0.12,0.19,INK)
		box(0.05,1.13,-6.93,0.09,0.05,0.004,CREAM)
		s.lathe(Vector3(-0.68,1.01,-6.86),[[0.075,0],[0.085,0.1],[0.06,0.16],[0.064,0.18]],12,Shaper.PLAIN,PACK[3])

func side(kind: int,right: bool) -> void:
	match kind:
		0: shelf(5.1,right)
		1:
			if right:
				box(0,0,0.34,4.9,0.21,0.67,WOOD)
				for i in 6:
					var x := (i-2.5)*0.8
					for j in (3 if fine else 1):
						s.ell(Vector3(x,0.33+j*0.24,0.35),Vector3(0.38,0.13,0.31),12,5,Shaper.PLAIN,CREAM)
						box(x,0.3+j*0.24,0.656,0.25,0.073,0.012,accent)
			else:
				for i in 4:
					var x := (i-1.5)*1.24
					box(x,0,0.38,1.22,0.53,0.74,WOOD)
					s.push(Transform3D(Basis(Vector3.RIGHT,0.45),Vector3(x,0.72,0.39)))
					box(0,-0.09,0,1.2,0.1,0.79,INK)
					box(0,0,0.38,1.22,0.13,0.04,WOOD)
					box(0,0.02,0.41,0.3,0.1,0.02,LIGHT)
					if fine:
						for j in 6:
							for r in 3:
								s.ell(Vector3((j-2.5)*0.19,0.1,(r-1)*0.21),Vector3(0.092,0.09,0.092),12,4,Shaper.PLAIN,[Color("aacc41"),Color("e89b30"),Color("d03829"),Color("852e4a")][(i+variant)%4])
					s.pop()
				box(1.86,0.89,0.2,0.64,0.1,0.36,STEEL)
				box(1.86,0.99,0.15,0.55,0.04,0.28,CREAM)
				box(1.86,0.91,0.39,0.24,0.053,0.02,INK)
		2,3:
			if right and kind==2:
				box(0,0,0.33,5.08,0.51,0.65,CREAM)
				box(0,0.16,0.66,5.06,0.13,0.03,accent)
				box(0,1,0.33,5.1,0.06,0.66,STEEL)
				for i in 7: box((i-3)*0.84,0.51,0.62,0.04,0.49,0.04,STEEL)
				s.glass(Vector3(-2.53,0.51,0.65),Vector3(2.53,0.51,0.65),Vector3(2.53,1,0.65),Vector3(-2.53,1,0.65),Vector3.BACK)
				for i in 20 if fine else 0: bottle((i-9.5)*0.24,0.51,0.45,i)
				box(0,1.27,0.05,0.21,0.86,0.08,Color("299b67"))
				box(0,1.59,0.055,0.85,0.21,0.08,Color("299b67"))
			elif kind==3 and not right:
				box(0,0,0.24,5.04,0.71,0.48,WOOD)
				box(0,0.71,0.05,5.02,1.37,0.1,INK)
				if fine:
					for i in 22:
						for j in 3:
							var x := (i-10.5)*0.22
							var y := 0.86+j*0.4
							box(x,y+0.31,0.18,0.025,0.025,0.16,STEEL)
							box(x,y,0.21,0.17,0.31,0.029,PACK[(i/3*3+j)%10])
							box(x,y+0.21,0.23,0.16,0.06,0.02,CREAM)
							tube(x,y+0.02,0.26,0.025,0.17,STEEL)
			else: shelf(5.05,false)
		4:
			if right:
				box(0,0,0.34,4.8,0.91,0.67,WOOD)
				box(0,0.91,0.36,4.9,0.065,0.72,CREAM)
				# 包花台：竖着的包装纸，墙架上一溜小盆栽
				for j in 8: tube(-1.4+j*0.16,0.975,0.2,0.07,0.42+j%3*0.07,PACK[j],10,Shaper.WOOL)
				for i in 2:
					box(0,1.62+i*0.45,0.15,4.4,0.035,0.28,WOOD,Shaper.WOOD)
					for j in 11 if fine else 0:
						var x := (j-5)*0.38
						s.lathe(Vector3(x,1.655+i*0.45,0.15),[[0.055,0],[0.08,0.11],[0.07,0.11],[0,0.1]],10,Shaper.PLAIN,[CREAM,Color("b8674a"),PACK[2]][(i+j)%3])
						for q in 5: s.leaf(Vector3(x,1.75+i*0.45,0.15),Vector3(cos(q*2.4),0.9,sin(q*2.4)),0.17+j%3*0.03,0.06,TINT[5].darkened(q*0.05),0,1)
			else:
				for j in 8:
					var x := (j-3.5)*0.61
					s.tube(Vector3(x,0,0.33),Vector3(x,0.55,0.33),0.18,0.245,12,Shaper.PLAIN,STEEL,true)
					if fine:
						for i in 10:
							var p := Vector3(x+cos(i*2.4)*0.22,0.88+0.1*(i%3),0.33+sin(i*2.4)*0.22)
							s.tube(Vector3(x,0.52,0.33),p,0.012,0.008,6,Shaper.PLAIN,TINT[5])
							s.ell(p,Vector3(0.098,0.08,0.098),12,3,Shaper.PLAIN,[Color("cb325e"),Color("f2cc56"),Color("d93f27"),Color("f1c0ce"),Color("91559d")][(j+variant)%5])
							s.tube(p+Vector3.UP*0.064,p+Vector3.UP*0.094,0.049,0.036,12,Shaper.PLAIN,LIGHT,true)
							s.leaf(p-Vector3.UP*0.18,Vector3(cos(i),0.5,sin(i)),0.19,0.07,TINT[5],0,1)
		5,7:
			if kind==5 and right:
				box(0,0,0.24,4.9,0.84,0.48,STEEL)
				box(0,1.9,0.24,5,0.24,0.48,STEEL)
				lamp(0,1.86,0.39,4.8,0.11)
				for i in 4:
					var x := (i-1.5)*1.16
					if i%2:   # 蒸笼
						for q in 4: s.tube(Vector3(x,0.84+q*0.105,0.26),Vector3(x,0.94+q*0.105,0.26),0.22,0.22,16 if fine else 8,Shaper.WOOD,Color("d3ab6e").darkened(q%2*0.08),true)
						s.ell(Vector3(x,1.26,0.26),Vector3(0.21,0.05,0.21),14 if fine else 8,4,Shaper.WOOD,Color("c99c5c"))
					else:
						tube(x,0.84,0.25,0.21,0.33,STEEL,16 if fine else 8,Shaper.METAL)
						tube(x,1.17,0.25,0.22,0.03,STEEL.lightened(0.2),16 if fine else 8,Shaper.METAL)
						tube(x,1.2,0.25,0.03,0.03,INK,8)
				box(0,1.5,0.13,4.8,0.03,0.24,STEEL,Shaper.METAL)
				for i in 13 if fine else 0:   # 摞着的碗
					for q in 3: s.lathe(Vector3((i-6)*0.35,1.53+q*0.03,0.13),[[0.05,0],[0.11,0.07],[0.1,0.07],[0,0.02]],10,Shaper.PLAIN,CREAM if i%3 else Color("8fb0bc"))
			else:
				for i in 2:
					s.at((i-0.5)*2.3,0,0.72)
					laid = false
					table(kind==7)
					laid = true
					s.pop()
				if kind==5:
					for i in 3:   # 墙上的菜品照片
						box((i-1)*1.3,1.35,0.025,1.05,0.7,0.03,accent)
						box((i-1)*1.3,1.4,0.043,0.96,0.6,0.008,CREAM)
						if fine:
							s.tube(Vector3((i-1)*1.3-0.18,1.72,0.045),Vector3((i-1)*1.3-0.18,1.72,0.06),0.2,0.2,18,Shaper.PLAIN,PACK[[2,6,5][i]],true)
							s.tube(Vector3((i-1)*1.3-0.18,1.72,0.06),Vector3((i-1)*1.3-0.18,1.72,0.066),0.16,0.16,18,Shaper.PLAIN,[Color("c9713a"),Color("e0b45a"),Color("a8442c")][i],true)
							for q in 3: box((i-1)*1.3+0.24,1.55+q*0.13,0.05,0.3,0.04,0.006,INK)
		6:
			if right:
				# 蛋糕柜，上头墙架摆杯子和豆罐
				box(0,0,0.31,4.9,0.42,0.6,WOOD,Shaper.WOOD)
				box(0,0.42,0.05,4.9,0.9,0.08,STEEL,Shaper.METAL)
				for i in 2:
					box(0,0.43+i*0.4,0.3,4.86,0.025,0.5,CREAM)
					for j in 14 if fine else 0:
						var x := (j-6.5)*0.34
						if (j+i)%3==0: tube(x,0.455+i*0.4,0.34,0.11,0.1,[Color("7a4a34"),Color("f0d9c0"),Color("c98a9a")][(j+i)/3%3],14)
						elif (j+i)%3==1: cup(x,0.455+i*0.4,0.36)
						else: s.hexa([Vector3(x-0.09,0.455+i*0.4,0.24),Vector3(x+0.09,0.455+i*0.4,0.24),Vector3(x+0.02,0.455+i*0.4,0.46),Vector3(x-0.02,0.455+i*0.4,0.46),
							Vector3(x-0.09,0.555+i*0.4,0.24),Vector3(x+0.09,0.555+i*0.4,0.24),Vector3(x+0.02,0.555+i*0.4,0.46),Vector3(x-0.02,0.555+i*0.4,0.46)],Shaper.PLAIN,Color("e6b566"))
				box(0,1.26,0.31,4.94,0.05,0.62,WOOD,Shaper.WOOD)
				lamp(0,1.235,0.5,4.8,0.05)
				s.glass(Vector3(-2.45,0.42,0.61),Vector3(2.45,0.42,0.61),Vector3(2.45,1.26,0.61),Vector3(-2.45,1.26,0.61),Vector3.BACK)
				for i in 2:
					box(0,1.68+i*0.42,0.14,4.4,0.035,0.26,WOOD,Shaper.WOOD)
					for j in 15 if fine else 0:
						if j%5==4: s.lathe(Vector3((j-7)*0.29,1.715+i*0.42,0.14),[[0.08,0],[0.08,0.2],[0.05,0.23],[0.05,0.26]],10,Shaper.PLAIN,accent)
						else: cup((j-7)*0.29,1.715+i*0.42,0.14)
			else:
				# 靠墙吧台，一排高凳对着软木板和小画
				box(0,0,0.33,4.4,1.03,0.5,WOOD,Shaper.WOOD)
				box(0,1.03,0.38,4.48,0.06,0.76,INK)
				for i in 5: stool((i-2)*0.85,1.09,0.74)
				box(0,1.42,0.03,4.2,0.92,0.05,Color("b98d60"))
				for i in 9 if fine else 0:
					box((i-4)*0.45,1.52+i%3*0.13,0.065,0.3,0.36,0.015,CREAM)
					box((i-4)*0.45,1.57+i%3*0.13,0.075,0.23,0.22,0.008,PACK[i])
		8:
			if right: shoes()
			else:
				# 试鞋长凳、落地斜镜，背后也是鞋墙
				box(0,0.36,0.42,2.5,0.1,0.38,accent)
				for k: float in [-1,1]: box(k*1.1,0,0.42,0.08,0.36,0.34,WOOD,Shaper.WOOD)
				mirror(-1.95,0.8)
				for j in 3:
					box(0.3,1.1+j*0.42,0.16,3.4,0.035,0.3,WOOD,Shaper.WOOD)
					for i in 10 if fine else 0: shoe((i-4.5)*0.33+0.3,1.135+j*0.42,0.17,i/2+j*3)
				for j in 4 if fine else 0:
					for i in 3: box(2.05,0.02+i*0.13,0.2+j*0.0,0.36,0.12,0.26,PACK[(i+4)%10])
		9:
			if right: shelf(4.9,false)
			else:
				for i in 3:
					var x := (i-1)*1.45
					box(x,0.72,0.04,1.18,1.45,0.08,INK)
					box(x,0.78,0.09,1.09,1.33,0.02,Color("a9c2c6"),Shaper.CHROME)
					box(x,2.2,0.12,1.0,0.03,0.06,LIGHT,Shaper.GLOW)
					box(x,0.85,0.23,1.26,0.06,0.44,WOOD,Shaper.WOOD)
					box(x,0.1,0.2,1.1,0.55,0.34,accent)
					for k in 4 if fine else 0: bottle(x-0.47+k*0.15,0.91,0.24,k+i)
					if fine:
						box(x+0.35,0.91,0.25,0.22,0.03,0.12,INK)   # 吹风机
						s.tube(Vector3(x+0.3,0.97,0.25),Vector3(x+0.48,0.97,0.25),0.045,0.05,10,Shaper.PLAIN,PACK[0],true)
					tube(x,0,0.95,0.27,0.05,STEEL,14,Shaper.METAL)
					tube(x,0.05,0.95,0.06,0.36,STEEL,8,Shaper.METAL)
					box(x,0.41,0.95,0.56,0.13,0.54,INK)
					box(x,0.54,1.2,0.54,0.62,0.09,INK)
					box(x,1.17,1.21,0.28,0.17,0.08,INK)
					box(x,0.16,0.6,0.4,0.04,0.16,STEEL,Shaper.METAL)
					for k: float in [-1,1]:
						box(x+k*0.3,0.68,0.95,0.07,0.06,0.44,INK)
						box(x+k*0.3,0.5,0.8,0.04,0.18,0.04,STEEL,Shaper.METAL)
		10:
			if right:
				for j in 2: rack((j-0.5)*2.35-0.1,2.05)
				box(0,2.0,0.2,5.0,0.04,0.36,WOOD,Shaper.WOOD)
				for i in 12 if fine else 0:
					if i%4==3: s.lathe(Vector3((i-5.5)*0.4,2.04,0.2),[[0.17,0],[0.17,0.02],[0.09,0.03],[0.085,0.12],[0,0.14]],14,Shaper.PLAIN,PACK[i%10])
					else: for k in 3: box((i-5.5)*0.4,2.04+k*0.055,0.2,0.3,0.05,0.26,PACK[(i+k*2)%10])
			else:
				rack(0.35,1.5)
				# 试衣间：帘子半开
				box(-1.93,0,0.32,1.14,2.16,0.6,INK)
				box(-1.93,0.08,0.6,1.0,1.98,0.05,Color("d8cdb8"))
				for j in 7: tube(-2.38+j*0.075,0.1,0.63,0.042,1.95,accent,8)
				box(-1.93,2.08,0.62,1.17,0.05,0.05,STEEL,Shaper.METAL)
				mirror(-0.95,0.62)
				dummy(1.5,0.33)
				dummy(2.12,0.33)
		11:
			if right:
				box(0,0,0.27,5,0.8,0.52,CREAM)
				box(0,0.8,0.27,5.04,0.04,0.56,INK)
				box(0,0.95,0.04,4.9,1.25,0.07,Color("dfe3e6"))
				for i in 17 if fine else 0:
					for j in 3:
						var x := (i-8)*0.28
						box(x,1.02+j*0.39,0.13,0.15,0.27,0.03,PACK[(i/3+j*2)%10])
						box(x,1.1+j*0.39,0.148,0.09,0.13,0.008,INK if (i+j)%2 else CREAM)
						tube(x,1.3+j*0.39,0.1,0.01,0.03,STEEL,6)
			else:
				# 木面体验台，一溜真机；墙上是大屏
				box(0,0.78,0.4,5.0,0.07,0.68,WOOD,Shaper.WOOD)
				for k in 4: box((k-1.5)*1.6,0,0.4,0.09,0.78,0.6,CREAM)
				for i in 9:
					var x := (i-4)*0.52
					box(x,0.85,0.45,0.08,0.05,0.08,STEEL,Shaper.METAL)
					if not fine: continue
					s.push(Transform3D(Basis(Vector3.RIGHT,-0.75),Vector3(x,0.96,0.45)))
					box(0,-0.09,0,0.1,0.19,0.012,INK)
					box(0,-0.082,0.008,0.088,0.174,0.003,[Color("5a8fc0"),Color("c98a5a"),Color("6aa88a")][i%3],Shaper.GLOW)
					s.pop()
				for i in 3:
					box((i-1)*1.6,1.25,0.05,1.45,0.86,0.07,INK)
					box((i-1)*1.6,1.29,0.09,1.37,0.78,0.008,[Color("3f6f9c"),Color("b0714a"),Color("4f8f86")][(i+variant)%3],Shaper.GLOW)
					box((i-1)*1.6-0.35,1.42,0.097,0.22,0.46,0.006,CREAM,Shaper.GLOW)
					for k in 3 if fine else 0: box((i-1)*1.6+0.2,1.5+k*0.14,0.097,0.5-k*0.1,0.045,0.006,CREAM,Shaper.GLOW)
		12:
			box(0,0,0.36,5,0.62,0.5,WOOD,Shaper.WOOD)
			box(0,0.62,0.36,4.96,0.02,0.48,Color("3a2f3a"),Shaper.WOOL)
			box(0,0.95,0.36,5.02,0.03,0.52,STEEL,Shaper.METAL)
			s.glass(Vector3(-2.5,0.62,0.61),Vector3(2.5,0.62,0.61),Vector3(2.5,0.95,0.61),Vector3(-2.5,0.95,0.61),Vector3.BACK)
			lamp(0,0.935,0.55,4.9,0.03)
			for j in 3:
				box(0,1.2+j*0.33,0.1,4.8,0.03,0.18,CREAM)
				lamp(0,1.19+j*0.33,0.17,4.7,0.02)
				for i in 16 if fine else 0:
					var x := (i-7.5)*0.29
					if right: glasses(x,1.27+j*0.33,0.13,PACK[(i+j*3)%10] if i%3==0 else INK)
					else:   # 颈托上的项链
						s.lathe(Vector3(x,1.23+j*0.33,0.1),[[0.06,0],[0.07,0.03],[0.035,0.16],[0,0.17]],10,Shaper.PLAIN,Color("3a2f3a"))
						s.path([Vector3(x-0.045,1.35+j*0.33,0.14),Vector3(x,1.28+j*0.33,0.175),Vector3(x+0.045,1.35+j*0.33,0.14)],0.007,5,Shaper.METAL,Color("d9b254"))
			for i in 14 if fine else 0:
				var x := (i-6.5)*0.34
				if right: glasses(x,0.68,0.42,INK)
				else:
					box(x,0.64,0.42,0.09,0.05,0.09,CREAM)
					s.path([Vector3(x-0.025,0.71,0.42),Vector3(x,0.735,0.42),Vector3(x+0.025,0.71,0.42),Vector3(x,0.685,0.42),Vector3(x-0.025,0.71,0.42)],0.006,5,Shaper.METAL,Color("d9b254"))
		13:
			if right:
				# 洗好的衣服套着袋挂一排，底下是叠衣台
				box(0,0,0.33,4.9,0.86,0.62,CREAM)
				box(0,0.86,0.33,4.96,0.05,0.66,WOOD,Shaper.WOOD)
				for i in 9 if fine else 0:
					for k in 1+i%3: box((i-4)*0.52,0.91+k*0.06,0.36,0.32,0.055,0.28,PACK[(i*3+k)%10])
				s.tube(Vector3(-2.4,2.32,0.3),Vector3(2.4,2.32,0.3),0.02,0.02,8,Shaper.METAL,STEEL)
				for i in 26 if fine else 8: garment(-2.3+i*(0.184 if fine else 0.65),1.28,0.3,0.98,PACK[(i*3+variant)%10].lerp(CREAM,0.35))
			else:
				for i in 4:
					var x := (i-1.5)*1.0
					for j in 2:
						var y := 0.06+j*1.02
						box(x,y,0.36,0.94,0.98,0.68,Color("e8ebec"))
						box(x,y+0.8,0.705,0.9,0.14,0.012,accent if j else INK)
						s.tube(Vector3(x,y+0.41,0.7),Vector3(x,y+0.41,0.735),0.31,0.29,20 if fine else 10,Shaper.METAL,STEEL,true)
						s.tube(Vector3(x,y+0.41,0.735),Vector3(x,y+0.41,0.738),0.235,0.235,20 if fine else 10,Shaper.PLAIN,Color("33424c"),true)
						if fine:
							tube(x+0.33,y+0.85,0.72,0.035,0.03,CREAM,8)
							box(x-0.2,y+0.84,0.713,0.26,0.06,0.008,Color("7fd0b0"),Shaper.GLOW)
				box(2.22,0,0.3,0.4,0.9,0.4,Color("5a86a0"))
				tube(2.22,0.9,0.3,0.07,0.2,CREAM,10)
		14:
			if right:
				# 钥匙格、行李架、盆栽
				box(-0.9,0.95,0.08,2.6,1.2,0.14,WOOD,Shaper.WOOD)
				for i in 8 if fine else 0:
					for j in 4:
						box(-0.9+(i-3.5)*0.31,1.0+j*0.285,0.155,0.27,0.24,0.012,Color("3a2a20"))
						if (i*3+j)%4: box(-0.9+(i-3.5)*0.31,1.06+j*0.285,0.17,0.035,0.11,0.012,Color("d9b254"),Shaper.METAL)
				box(-0.9,0,0.3,2.7,0.78,0.5,WOOD,Shaper.WOOD)
				box(-0.9,0.78,0.3,2.76,0.04,0.54,CREAM)
				for k: float in [-1,1]:
					box(1.35+k*0.38,0,0.33,0.04,0.42,0.42,STEEL,Shaper.METAL)
				box(1.35,0.42,0.33,0.82,0.03,0.44,STEEL,Shaper.METAL)
				for k in 2:
					box(1.18+k*0.36,0.45,0.33,0.3,0.46-k*0.1,0.36,[Color("7a3f34"),Color("34506a")][k])
					box(1.18+k*0.36,0.92-k*0.1,0.33,0.12,0.03,0.03,INK)
				plant(2.3,0.32)
			else:
				# 两张沙发夹一张茶几，墙上三个时区的钟和画
				for k: float in [-1,1]: sofa(k*1.35,1.5)
				box(0,0.36,0.46,0.7,0.05,0.62,WOOD,Shaper.WOOD)
				for k: float in [-1,1]: box(k*0.28,0,0.46,0.05,0.36,0.5,INK)
				if fine:
					cup(0.15,0.41,0.4)
					box(-0.12,0.41,0.5,0.22,0.02,0.3,PACK[2])
				for i in 3:
					var x := (i-1)*0.62
					s.tube(Vector3(x,2.18,0.02),Vector3(x,2.18,0.06),0.2,0.2,18,Shaper.PLAIN,WOOD,true)
					s.tube(Vector3(x,2.18,0.06),Vector3(x,2.18,0.066),0.17,0.17,18,Shaper.PLAIN,CREAM,true)
					box(x+0.03*(i-1),2.18,0.07,0.012,0.13,0.006,INK)
					box(x+0.04,2.18,0.07,0.09,0.012,0.006,INK)
				for k: float in [-1,1]:
					box(k*1.55,1.28,0.03,1.0,0.66,0.05,WOOD,Shaper.WOOD)
					box(k*1.55,1.33,0.058,0.9,0.56,0.01,Color("a9c3cc"))
					box(k*1.55,1.33,0.065,0.9,0.22,0.008,Color("7d9a5c"))
					s.ell(Vector3(k*1.55+0.2,1.74,0.065),Vector3(0.06,0.06,0.008),10,4,Shaper.PLAIN,Color("e8c46a"))
		15:
			if right: shelf(4.95,false)
			else:
				# 上下两排玻璃舱，中间一只鱼缸
				for i in 4:
					var x: float = [-1.95,-0.98,0.98,1.95][i]
					for j in 2:
						var y := 0.16+j*0.92
						box(x,y,0.06,0.94,0.86,0.08,accent.lightened(0.45))
						box(x,y,0.36,0.94,0.04,0.66,CREAM)
						box(x,y+0.84,0.36,0.94,0.04,0.66,CREAM)
						for k: float in [-1,1]: box(x+k*0.46,y,0.36,0.03,0.86,0.66,CREAM)
						lamp(x,y+0.825,0.4,0.5,0.06)
						if fine:
							s.ell(Vector3(x,y+0.08,0.36),Vector3(0.32,0.06,0.22),14,4,Shaper.WOOL,PACK[(i+j*2)%10])
							tube(x+0.3,y+0.04,0.54,0.06,0.045,STEEL,10,Shaper.METAL)
						s.glass(Vector3(x-0.45,y+0.04,0.69),Vector3(x+0.45,y+0.04,0.69),Vector3(x+0.45,y+0.42,0.69),Vector3(x-0.45,y+0.42,0.69),Vector3.BACK)
				box(0,0,0.36,0.94,0.86,0.62,WOOD,Shaper.WOOD)
				box(0,0.86,0.08,0.94,0.62,0.04,Color("3f86a0"),Shaper.GLOW)
				box(0,0.86,0.36,0.9,0.05,0.56,Color("d9c08a"))
				box(0,1.47,0.36,0.96,0.05,0.62,INK)
				for i in 7 if fine else 0:
					var q := Vector3((i-3)*0.115,1.0+i*37%11*0.034,0.2+i%3*0.13)
					s.ell(q,Vector3(0.045,0.022,0.014),8,4,Shaper.PLAIN,[Color("e8742c"),Color("f0d050"),Color("e6e6e6")][i%3])
					s.hexa([q+Vector3(0.035,-0.004,-0.003),q+Vector3(0.075,-0.022,-0.003),q+Vector3(0.075,-0.022,0.003),q+Vector3(0.035,-0.004,0.003),q+Vector3(0.035,0.004,-0.003),q+Vector3(0.075,0.022,-0.003),q+Vector3(0.075,0.022,0.003),q+Vector3(0.035,0.004,0.003)],Shaper.PLAIN,Color("e8942c"))
				for i in 5 if fine else 0: s.tube(Vector3((i-2)*0.18,0.9,0.16),Vector3((i-2)*0.18+0.04,1.18+i%2*0.12,0.18),0.018,0.006,6,Shaper.PLAIN,Color("4f8f4a"))
				s.glass(Vector3(-0.46,0.86,0.66),Vector3(0.46,0.86,0.66),Vector3(0.46,1.47,0.66),Vector3(-0.46,1.47,0.66),Vector3.BACK)
		16:
			for k in 6: box((k-2.5)*1.0,0,0.18,0.04,2.4,0.34,WOOD,Shaper.WOOD)
			box(0,0,0.03,5,2.4,0.05,WOOD.darkened(0.25),Shaper.WOOD)
			for j in 6:
				box(0,0.1+j*0.4,0.18,5,0.035,0.34,WOOD,Shaper.WOOD)
				if j==5: break
				if not fine:
					box(0,0.135+j*0.4,0.19,4.8,0.26,0.2,PACK[(j*3+variant)%10])
					continue
				for i in 5:
					var x := (i-2.5)*1.0+0.04
					var n := 0
					var face := (i+j*2)%5==0   # 有几格封面朝外
					while x<(i-1.5)*1.0-0.06:
						n += 1
						if face:
							box(x+0.09,0.135+j*0.4,0.27,0.17,0.25,0.03,PACK[(n+j)%10])
							box(x+0.09,0.26+j*0.4,0.287,0.11,0.05,0.005,CREAM)
							x += 0.22
						else:
							var wide := 0.05+(n*7+i*3+j)%4*0.013
							box(x+wide/2,0.135+j*0.4,0.2,wide-0.004,0.22+(n*5+j)%4*0.025,0.22,PACK[(n*3+i+j*2)%10])
							x += wide
		17:
			if right:
				# 练功的整面镜子和把杆
				box(0,0.25,0.03,4.9,2.0,0.05,Color("a9c2c6"),Shaper.CHROME)
				for i in 4: box((i-1.5)*1.22,0.25,0.06,0.02,2.0,0.012,STEEL,Shaper.METAL)
				for y: float in [0.8,1.06]: s.tube(Vector3(-2.4,y,0.3),Vector3(2.4,y,0.3),0.022,0.022,8,Shaper.WOOD,WOOD)
				for i in 5: box((i-2)*1.15,0.0,0.2,0.04,1.06,0.05,STEEL,Shaper.METAL)
			else:
				# 立式钢琴。琴键在 沿街店面.gd 里，按得下去
				box(0,0,0.24,1.5,1.2,0.4,Color("1f1c20"))
				box(0,1.2,0.26,1.56,0.04,0.46,Color("2b272c"))
				box(0,0.62,0.56,1.5,0.09,0.32,Color("1f1c20"))
				for k: float in [-1,1]:
					box(k*0.71,0,0.66,0.07,0.62,0.07,Color("1f1c20"))
					box(k*0.72,0.71,0.55,0.06,0.09,0.3,Color("1f1c20"))
				box(0,0.95,0.45,0.6,0.02,0.05,Color("d9b254"),Shaper.METAL)
				if fine: for k: float in [-1,1]: box(k*0.14,0.97,0.455,0.25,0.2,0.012,CREAM)
				for i in 6:   # 墙上的吉他和尤克里里
					var x: float = [-2.2,-1.72,-1.24,1.24,1.72,2.2][i]
					var c: Color = [Color("c98a4a"),Color("8a4a2c"),Color("2f3a4a")][i%3]
					s.ell(Vector3(x,1.18,0.1),Vector3(0.19,0.17,0.05),14 if fine else 8,5,Shaper.WOOD,c)
					s.ell(Vector3(x,1.4,0.1),Vector3(0.14,0.13,0.05),14 if fine else 8,5,Shaper.WOOD,c)
					box(x,1.45,0.12,0.045,0.6,0.03,WOOD.darkened(0.4),Shaper.WOOD)
					box(x,2.05,0.12,0.075,0.14,0.03,WOOD.darkened(0.5),Shaper.WOOD)
					if fine:
						s.tube(Vector3(x,1.28,0.145),Vector3(x,1.28,0.153),0.045,0.045,12,Shaper.PLAIN,INK,true)
						box(x,1.1,0.155,0.08,0.02,0.01,INK)
						for q in 3: box(x+(q-1)*0.012,1.11,0.158,0.002,0.95,0.002,CREAM)
				for k: float in [-1,1]:   # 两组手鼓
					for q in 2: s.lathe(Vector3(k*(1.4+q*0.55),0,0.36),[[0.15,0],[0.1,0.24],[0.2,0.55],[0.2,0.62],[0,0.62]],14 if fine else 8,Shaper.PLAIN,PACK[(q*3+(4 if k>0 else 0))%10])
		18:
			if right:
				for i in 6:
					for j in 3:
						box((i-2.5)*0.82,j*0.42,0.24,0.8,0.4,0.46,CREAM)
						box((i-2.5)*0.82,j*0.42+0.04,0.475,0.72,0.32,0.012,TINT[(i+j*2)%6].lerp(CREAM,0.25))
						if fine: tube((i-2.5)*0.82+0.26,j*0.42+0.18,0.49,0.02,0.04,INK,6)
				for i in 7 if fine else 0:   # 墙上贴的画
					box((i-3)*0.68,1.55+i%2*0.12,0.03,0.5,0.4,0.02,CREAM)
					s.ell(Vector3((i-3)*0.68-0.1,1.79+i%2*0.12,0.045),Vector3(0.07,0.07,0.006),10,4,Shaper.PLAIN,PACK[(i*3)%10])
					box((i-3)*0.68+0.04,1.6+i%2*0.12,0.045,0.3,0.08,0.008,TINT[i%6])
			else:
				for i in 3:
					var x := (i-1)*1.6
					box(x,0.62,0.42,1.1,0.05,0.56,WOOD,Shaper.WOOD)
					for k: float in [-1,1]: box(x+k*0.5,0,0.42,0.045,0.62,0.48,STEEL,Shaper.METAL)
					box(x,0.4,0.95,0.42,0.04,0.38,TINT[i],Shaper.PLAIN)
					box(x,0.5,1.13,0.42,0.36,0.04,TINT[i])
					for k: float in [-1,1]: box(x+k*0.18,0,0.95,0.035,0.42,0.34,INK)
					if fine:
						box(x+0.4,0.67,0.34,0.08,0.11,0.08,PACK[i*3])
						for k in 3: box(x+0.38+k*0.02,0.78,0.34,0.01,0.09,0.01,PACK[k])
				box(0,1.15,0.03,3.4,1.05,0.05,WOOD,Shaper.WOOD)
				box(0,1.2,0.058,3.3,0.95,0.012,Color("2f5746"))
				box(0,1.13,0.1,3.3,0.03,0.1,WOOD,Shaper.WOOD)
				for i in 5 if fine else 0: box(-0.8+(i%3)*0.75,1.9-i/3*0.32,0.068,0.55,0.03,0.005,CREAM)
		19:
			# 素色的花圈靠墙立着，下头是叠好的白布
			box(0,0,0.24,5,0.5,0.46,Color("6d6f6c"))
			box(0,0.5,0.24,5.02,0.03,0.48,CREAM)
			for i in 5:
				var c := Vector3((i-2)*1.0,1.28,0.2)
				if not fine: s.tube(c-Vector3(0,0,0.04),c+Vector3(0,0,0.04),0.42,0.42,12,Shaper.PLAIN,CREAM,true)
				for q in 14 if fine else 0:
					var a := q*TAU/14
					s.ell(c+Vector3(cos(a)*0.36,sin(a)*0.36,0),Vector3(0.09,0.09,0.05),8,3,Shaper.PLAIN,[CREAM,Color("e8dfa8"),Color("dcdcd4")][q%3])
				if fine:
					for q in 10:
						var a := q*TAU/10
						s.leaf(c+Vector3(cos(a)*0.4,sin(a)*0.4,-0.02),Vector3(cos(a),sin(a),0.1),0.16,0.06,Color("4a5f45"),0,1)
				s.ell(c,Vector3(0.15,0.15,0.05),12,4,Shaper.PLAIN,CREAM)
				for k: float in [-1,1]:
					s.push(Transform3D(Basis(Vector3.BACK,k*0.12),c+Vector3(k*0.1,-0.75,0.06)))
					box(0,0,0,0.1,0.68,0.008,CREAM)
					s.pop()
		20:
			if right:
				# 冷柜：斜玻璃，里头一盘盘
				box(0,0,0.38,5,0.62,0.74,Color("e4e8e8"))
				box(0,0.12,0.755,4.96,0.3,0.012,accent)
				box(0,0.62,0.38,4.9,0.03,0.66,Color("dfe9ee"))
				box(0,0.62,0.06,5,0.62,0.08,STEEL,Shaper.METAL)
				box(0,1.22,0.26,5,0.05,0.48,STEEL,Shaper.METAL)
				lamp(0,1.2,0.4,4.8,0.05)
				s.glass(Vector3(-2.5,0.65,0.74),Vector3(2.5,0.65,0.74),Vector3(2.5,1.22,0.5),Vector3(-2.5,1.22,0.5),Vector3(0,0.35,0.94))
				for i in 10:
					var x := (i-4.5)*0.48
					box(x,0.65,0.42,0.43,0.035,0.44,STEEL,Shaper.METAL)
					if not fine: continue
					for q in 4:
						var o := Vector3(x+(q%2-0.5)*0.2,0.72,0.32+q/2*0.18)
						match (i+variant*2)%5:
							0: s.ell(o,Vector3(0.095,0.05,0.07),10,4,Shaper.PLAIN,Color("a8362e"))
							1: for m in 3: s.tube(o+Vector3(-0.08,-0.01,(m-1)*0.045),o+Vector3(0.08,-0.01,(m-1)*0.045),0.02,0.02,8,Shaper.PLAIN,Color("9a4a34"),true)
							2:
								s.ell(o,Vector3(0.1,0.03,0.045),10,4,Shaper.METAL,Color("a9b6bc"))
								box(o.x+0.11,o.y-0.03,o.z,0.03,0.06,0.02,Color("8a989f"))
							3: box(o.x,o.y-0.03,o.z,0.17,0.07,0.14,Color("f0e6cc"))
							4:
								box(o.x,o.y-0.03,o.z,0.17,0.05,0.14,Color("c2524a"))
								box(o.x,o.y+0.02,o.z,0.17,0.02,0.14,Color("f0d8cc"))
					box(x,0.7,0.655,0.12,0.07,0.01,LIGHT)
			else:
				# 挂杆、肉案、电子秤
				box(0,0,0.36,4.9,0.74,0.66,STEEL,Shaper.METAL)
				box(0,0.74,0.36,4.96,0.09,0.7,Color("c69a68"),Shaper.WOOD)
				s.tube(Vector3(-2.4,2.2,0.3),Vector3(2.4,2.2,0.3),0.025,0.025,8,Shaper.METAL,STEEL)
				for i in 9:
					var x := (i-4)*0.54
					s.tube(Vector3(x,2.2,0.3),Vector3(x,1.98,0.3),0.01,0.01,6,Shaper.METAL,STEEL)
					if i%3==2: for q in 4 if fine else 1: s.tube(Vector3(x+(q-1.5)*0.05,1.98,0.3),Vector3(x+(q-1.5)*0.06,1.48,0.31),0.024,0.024,8,Shaper.PLAIN,Color("8f3a2a"),true)
					else: s.lathe(Vector3(x,1.36,0.3),[[0.03,0],[0.115,0.12],[0.13,0.3],[0.07,0.55],[0.03,0.64]],12 if fine else 6,Shaper.PLAIN,Color("b0483e") if i%2 else Color("d8a08c"))
				if fine:
					box(1.2,0.83,0.34,0.34,0.07,0.3,CREAM)
					box(1.2,0.9,0.34,0.36,0.015,0.3,STEEL,Shaper.METAL)
					box(1.2,0.98,0.14,0.3,0.17,0.04,INK)
					box(1.2,1.03,0.162,0.2,0.06,0.006,Color("8fe0a0"),Shaper.GLOW)
					tube(-0.9,0.83,0.36,0.24,0.09,WOOD,18,Shaper.WOOD)
					box(-0.9,0.93,0.36,0.28,0.012,0.1,STEEL,Shaper.METAL)
					box(-0.7,0.925,0.36,0.14,0.025,0.03,INK)
		21:
			if right:
				box(0,0,0.03,5,2.3,0.05,WOOD.darkened(0.3),Shaper.WOOD)
				box(0,0,0.24,5,0.62,0.44,WOOD,Shaper.WOOD)
				for i in 6 if fine else 0:
					box((i-2.5)*0.82,0.08,0.465,0.76,0.46,0.012,WOOD.lightened(0.12),Shaper.WOOD)
					box((i-2.5)*0.82,0.3,0.48,0.12,0.025,0.02,Color("d9b254"),Shaper.METAL)
				for j in 4:
					box(0,0.66+j*0.42,0.18,5,0.035,0.32,WOOD,Shaper.WOOD)
					for i in 15 if fine else 0:
						var x := (i-7)*0.32
						if (i+j)%4==3: tube(x,0.695+j*0.42,0.2,0.13,0.06,Color("d8cba8"),14)   # 茶饼
						else: s.lathe(Vector3(x,0.695+j*0.42,0.2),[[0.07,0],[0.095,0.06],[0.09,0.17],[0.055,0.21],[0.065,0.23],[0,0.26]],10,Shaper.PLAIN,[Color("6a3f2c"),Color("3f6a5a"),Color("c9b892"),Color("34506a")][(i/2+j)%4])
			else:
				# 长茶台，对着墙上的字画坐
				box(0,0.66,0.45,2.9,0.09,0.72,WOOD.darkened(0.25),Shaper.WOOD)
				for k: float in [-1,1]: box(k*1.25,0,0.45,0.12,0.66,0.56,WOOD.darkened(0.3),Shaper.WOOD)
				box(0,0.75,0.42,0.9,0.03,0.42,Color("4a3626"),Shaper.WOOD)
				for x: float in [-0.8,0.8]:
					tube(x,0,1.08,0.19,0.4,WOOD.darkened(0.2),14,Shaper.WOOD)
					tube(x,0.4,1.08,0.2,0.05,accent,14)
				if fine:
					s.lathe(Vector3(0,0.78,0.4),[[0.05,0],[0.09,0.04],[0.08,0.1],[0.04,0.13],[0.012,0.14],[0.018,0.17],[0,0.18]],16,Shaper.PLAIN,Color("7a3f2c"))
					s.tube(Vector3(0.08,0.84,0.4),Vector3(0.16,0.89,0.4),0.018,0.01,8,Shaper.PLAIN,Color("7a3f2c"),true)
					for i in 4: tube(-0.3+i*0.2 if i!=2 else 0.32,0.78,0.55,0.03,0.035,CREAM,10)
				for i in 3:
					box((i-1)*0.8,1.05,0.03,0.52,1.25,0.02,Color("cfc0a0"))
					box((i-1)*0.8,1.18,0.045,0.42,0.98,0.008,CREAM)
					if i==1: for q in 4 if fine else 0: box(0,1.3+q*0.2,0.052,0.14-q%2*0.03,0.13,0.004,INK)
					else: for q in 3 if fine else 0: s.ell(Vector3((i-1)*0.8+(q-1)*0.09,1.35+q*0.12,0.05),Vector3(0.16-q*0.03,0.08,0.005),12,4,Shaper.PLAIN,Color("6a7a74").lightened(q*0.18))
				for k: float in [-1,1]: plant(k*1.9,0.4)
		22:
			if right:
				# 洞洞板挂工具，下面一墙小抽屉
				box(0,0,0.24,5,0.96,0.46,Color("4f6470"))
				for i in 14 if fine else 0:
					for j in 5: box((i-6.5)*0.35,0.05+j*0.18,0.475,0.31,0.155,0.012,accent.lightened(0.1) if (i+j)%5==0 else Color("7f929c"))
				box(0,1.0,0.03,5,1.3,0.04,Color("d9d4c6"))
				for i in 13:
					var x := (i-6)*0.37
					var c: Color = PACK[(i*3)%10]
					match i%4:
						0:   # 锤子
							box(x,1.15,0.08,0.035,0.42,0.03,WOOD,Shaper.WOOD)
							box(x,1.55,0.08,0.2,0.07,0.05,STEEL,Shaper.METAL)
						1:   # 手锯
							s.hexa([Vector3(x-0.03,1.15,0.07),Vector3(x+0.03,1.15,0.07),Vector3(x+0.03,1.15,0.08),Vector3(x-0.03,1.15,0.08),Vector3(x-0.09,1.7,0.07),Vector3(x+0.07,1.7,0.07),Vector3(x+0.07,1.7,0.08),Vector3(x-0.09,1.7,0.08)],Shaper.METAL,STEEL)
							box(x,1.7,0.08,0.15,0.14,0.035,c)
						2:   # 扳手几把
							for q in 3:
								box(x+(q-1)*0.09,1.2+q*0.07,0.07,0.028,0.45-q*0.07,0.015,STEEL,Shaper.METAL)
								s.tube(Vector3(x+(q-1)*0.09,1.67,0.06),Vector3(x+(q-1)*0.09,1.67,0.08),0.035,0.035,8,Shaper.METAL,STEEL,true)
						3:   # 电线盘
							for q in 2: s.tube(Vector3(x,1.35+q*0.38,0.05),Vector3(x,1.35+q*0.38,0.13),0.14,0.14,14 if fine else 8,Shaper.PLAIN,c if q else c.darkened(0.2),true)
			else:
				# 管材竖着靠，漆桶码成垛
				for i in 9 if fine else 4: s.tube(Vector3(-2.35+i*0.13,0,0.42),Vector3(-2.35+i*0.13,2.25,0.1),0.035+i%3*0.012,0.035+i%3*0.012,10,Shaper.PLAIN,[CREAM,STEEL,Color("c96f3a")][i%3],true)
				for i in 6:
					for j in 3-i/3:
						var x := -0.75+i*0.36
						tube(x,j*0.36,0.32,0.165,0.32,CREAM if fine else PACK[i],14 if fine else 8)
						if fine:
							tube(x,j*0.36+0.08,0.32,0.168,0.17,PACK[(i+j*2)%10],14)
							tube(x,j*0.36+0.32,0.32,0.16,0.015,STEEL,14,Shaper.METAL)
				for j in 5:   # 成卷的水管和灯具
					box(1.95,0.1+j*0.45,0.26,1.0,0.035,0.44,STEEL,Shaper.METAL)
					for i in 3 if fine else 0:
						if j%2: s.ell(Vector3(1.63+i*0.32,0.29+j*0.45,0.28),Vector3(0.1,0.14,0.1),12,5,Shaper.PLAIN,LIGHT)
						else: s.lathe(Vector3(1.63+i*0.32,0.135+j*0.45,0.28),[[0.14,0],[0.15,0.06],[0.14,0.12],[0.07,0.12],[0.07,0]],12,Shaper.PLAIN,PACK[(i*3+j)%10])
				for k: float in [-1,1]: box(1.95+k*0.49,0,0.26,0.035,2.2,0.44,STEEL,Shaper.METAL)
		23:
			if right:
				# 布卷一层层码着
				for j in 5:
					box(0,0.12+j*0.42,0.3,5,0.04,0.56,WOOD,Shaper.WOOD)
					for i in 16 if fine else 6:
						var step := 0.305 if fine else 0.8
						var x := (i-(7.5 if fine else 2.5))*step
						s.tube(Vector3(x,0.29+j*0.42,0.05),Vector3(x,0.29+j*0.42,0.58),0.115,0.115,12 if fine else 7,Shaper.WOOL,PACK[(i*3+j*2)%10],true)
						if fine: s.tube(Vector3(x,0.29+j*0.42,0.58),Vector3(x,0.29+j*0.42,0.585),0.035,0.035,8,Shaper.PLAIN,CREAM,true)
				for k in 4: box((k-1.5)*1.65,0,0.3,0.05,2.2,0.56,WOOD,Shaper.WOOD)
			else:
				# 样帘挂到地，一幅一个花色
				s.tube(Vector3(-2.5,2.42,0.2),Vector3(2.5,2.42,0.2),0.028,0.028,8,Shaper.METAL,Color("b8935a"))
				for i in 6:
					var c: Color = [Color("a9606a"),Color("cdbf9c"),Color("5a7f8a"),Color("8a9a6a"),Color("c98f5a"),Color("6a5a7a")][(i+variant*2)%6]
					for q in 8 if fine else 3:
						var gap := 0.098 if fine else 0.26
						tube((i-2.5)*0.83+(q-(3.5 if fine else 1.0))*gap,0.05,0.2+0.035*(q%2),gap*0.56,2.34,c.darkened(0.06*(q%2)),8,Shaper.WOOL)
					box((i-2.5)*0.83,1.05,0.29,0.7,0.07,0.03,c.lightened(0.35))
		24:
			if right: shelf(4.9,false)
			else:
				for i in 3:
					var x := (i-1)*1.55
					box(x,0,0.42,0.98,0.98,0.68,Color("d9dcda"))
					box(x,0.98,0.4,0.94,0.13,0.6,Color("4c555c"))
					box(x,0.7,0.77,0.7,0.12,0.03,Color("3a4248"))
					for q in 2: box(x,0.12+q*0.27,0.765,0.86,0.23,0.012,Color("bfc4c4"))
					box(x+0.3,1.11,0.6,0.3,0.03,0.16,INK)
					box(x+0.3,1.14,0.6,0.24,0.005,0.11,Color("6fb0d0"),Shaper.GLOW)
					box(x-0.62,0.7,0.42,0.26,0.03,0.46,STEEL,Shaper.METAL)
					box(x-0.62,0.73,0.42,0.21,0.05,0.3,CREAM)
				for i in 3 if fine else 0:
					box((i-1)*1.55,1.45,0.03,0.9,0.65,0.03,PACK[(i*3+1)%10])
					box((i-1)*1.55,1.55,0.05,0.6,0.09,0.008,INK)
					box((i-1)*1.55,1.75,0.05,0.7,0.2,0.008,PACK[(i*3+2)%10])

func shoes() -> void:
	for j in 5:
		box(0,j*0.37+0.15,0.24,4.95,0.035,0.47,WOOD,Shaper.WOOD)
		lamp(0,j*0.37+0.145,0.45,4.8,0.02)
		for i in 12 if fine else 0: shoe((i-5.5)*0.4,j*0.37+0.185,0.28,i/2+j*2)

## 一双运动鞋，鞋头朝外
func shoe(x,y,z,n: int) -> void:
	var c: Color = PACK[posmod(n*3,10)]
	for k: float in [-1,1]:
		var q: float = x+k*0.058
		box(q,y,z,0.09,0.03,0.27,CREAM)
		s.hexa([Vector3(q-0.042,y+0.03,z-0.13),Vector3(q+0.042,y+0.03,z-0.13),Vector3(q+0.036,y+0.03,z+0.13),Vector3(q-0.036,y+0.03,z+0.13),
			Vector3(q-0.03,y+0.135,z-0.125),Vector3(q+0.03,y+0.135,z-0.125),Vector3(q+0.028,y+0.055,z+0.12),Vector3(q-0.028,y+0.055,z+0.12)],Shaper.PLAIN,c)

func glasses(x,y,z,c) -> void:
	for k: float in [-1,1]:
		s.tube(Vector3(x+k*0.036,y,z),Vector3(x+k*0.036,y,z+0.008),0.031,0.031,8,Shaper.PLAIN,c)
		s.tube(Vector3(x+k*0.036,y,z+0.008),Vector3(x+k*0.036,y,z+0.01),0.031,0.028,8,Shaper.PLAIN,Color("a9c2c6"),true)
	box(x,y,z,0.02,0.008,0.008,c)

func mirror(x,w) -> void:
	box(x,0.12,0.1,w,1.95,0.05,WOOD,Shaper.WOOD)
	box(x,0.17,0.13,w-0.09,1.85,0.012,Color("a9c2c6"),Shaper.CHROME)

func plant(x,z) -> void:
	s.lathe(Vector3(x,0,z),[[0.13,0],[0.18,0.32],[0.16,0.33],[0,0.3]],12,Shaper.PLAIN,CREAM)
	for i in 9 if fine else 4:
		var a := i*2.4
		s.leaf(Vector3(x,0.32,z),Vector3(cos(a)*0.5,1,sin(a)*0.5).normalized(),0.75+i%3*0.16,0.17,Color("5a8a4c").darkened(i%3*0.08),0,2)

func sofa(x,w) -> void:
	box(x,0.06,0.46,w,0.32,0.82,accent.lightened(0.12),Shaper.WOOL)
	box(x,0.38,0.14,w,0.46,0.22,accent.lightened(0.12),Shaper.WOOL)
	for k: float in [-1,1]:
		box(x+k*(w/2-0.07),0.38,0.5,0.14,0.2,0.72,accent.lightened(0.05),Shaper.WOOL)
		box(x+k*w*0.2,0.38,0.52,w*0.38,0.09,0.62,accent.lightened(0.24),Shaper.WOOL)

## 挂着的衣服，肩窄摆宽。h 是衣长
func garment(x,y,z,h,c) -> void:
	s.hexa([Vector3(x-0.045,y,z-0.22),Vector3(x+0.045,y,z-0.22),Vector3(x+0.045,y,z+0.22),Vector3(x-0.045,y,z+0.22),
		Vector3(x-0.025,y+h*0.9,z-0.2),Vector3(x+0.025,y+h*0.9,z-0.2),Vector3(x+0.025,y+h*0.9,z+0.2),Vector3(x-0.025,y+h*0.9,z+0.2)],Shaper.WOOL,c)
	s.hexa([Vector3(x-0.025,y+h*0.9,z-0.2),Vector3(x+0.025,y+h*0.9,z-0.2),Vector3(x+0.025,y+h*0.9,z+0.2),Vector3(x-0.025,y+h*0.9,z+0.2),
		Vector3(x-0.015,y+h,z-0.06),Vector3(x+0.015,y+h,z-0.06),Vector3(x+0.015,y+h,z+0.06),Vector3(x-0.015,y+h,z+0.06)],Shaper.WOOL,c)

func bottle(x,y,z,i) -> void:
	s.lathe(Vector3(x,y,z),[[0.06,0],[0.06,0.18],[0.032,0.22],[0.032,0.26]],8 if fine else 6,Shaper.PLAIN,PACK[(i*3+variant)%10])
	tube(x,y+0.26,z,0.035,0.04,INK,6)
	s.tube(Vector3(x,y+0.05,z),Vector3(x,y+0.13,z),0.062,0.062,8,Shaper.PLAIN,CREAM)

func cup(x,y,z) -> void:
	s.lathe(Vector3(x,y,z),[[0.045,0],[0.063,0.13],[0.066,0.14],[0.059,0.14],[0.057,0.12]],14,Shaper.PLAIN,CREAM)
	tube(x,y+0.11,z,0.056,0.011,WOOD)

func stool(x,z,height) -> void:
	tube(x,0,z,0.22,0.045,INK,10)
	tube(x,0.045,z,0.046,height-0.12,STEEL,8)
	tube(x,height-0.075,z,0.226,0.075,accent)

func table(hot: bool) -> void:
	box(0,0,0,0.21,0.72,0.41,INK)
	box(0,0.72,0,1.24,0.08,1.14,WOOD)
	for k: float in [-1,1]:
		if hot:
			box(k*0.94,0,0,0.44,0.48,1.3,accent)
			box(k*1.106,0.48,0,0.11,0.58,1.3,accent)
		else:
			stool(k*0.91,0,0.48)
			box(k*1.111,0.47,0,0.04,0.42,0.4,WOOD)
		if fine:
			cup(k*0.46,0.8,0.36)
			if laid: s.lathe(Vector3(k*0.41,0.8,-0.1),[[0.066,0],[0.14,0.092],[0.134,0.095],[0.069,0.018],[0,0.017]],16,Shaper.PLAIN,CREAM)
			for j in 2: box(k*0.38,0.8,-0.32-j*0.024,0.24,0.012,0.012,INK)
	if hot:
		tube(0,0.8,0,0.26,0.04,INK,16)
		tube(0,0.84,0,0.207,0.15,STEEL,16)
		tube(0,1.81,0,0.119,1.09,INK,8)
		s.tube(Vector3(0,1.63,0),Vector3(0,1.81,0),0.27,0.12,12,Shaper.PLAIN,STEEL,true)

func rack(x,w) -> void:
	for k: float in [-1,1]: tube(x+k*w/2,0,0.31,0.03,1.72,INK,8)
	s.tube(Vector3(x-w/2,1.72,0.31),Vector3(x+w/2,1.72,0.31),0.035,0.035,8,Shaper.PLAIN,INK)
	for j in (14 if fine else 4):
		var a: float = x+w*((j+0.5)/(14 if fine else 4)-0.5)
		s.path([Vector3(a,1.5,0.09),Vector3(a,1.7,0.31),Vector3(a,1.5,0.54)],0.015,6,Shaper.PLAIN,WOOD)
		garment(a,0.66+0.12*(j/3%3),0.31,0.98-0.12*(j/3%3),PACK[(j/3*3+variant)%10])

func dummy(x,z) -> void:
	var n := 12 if fine else 6
	tube(x,0,z,0.24,0.03,INK,n)
	for k: float in [-1,1]:
		tube(x+k*0.1,0.05,z,0.071,0.79,CREAM,n)
		s.tube(Vector3(x+k*0.19,1.42,z),Vector3(x+k*0.25,0.82,z+0.08),0.065,0.042,n,Shaper.PLAIN,CREAM,true)
	s.lathe(Vector3(x,0,z),[[0.23,0.55],[0.145,1.02],[0.2,1.35],[0.18,1.44],[0.07,1.5]],n,Shaper.PLAIN,accent)
	tube(x,1.5,z,0.06,0.1,CREAM,n)
	s.ell(Vector3(x,1.69,z),Vector3(0.107,0.15,0.11),n,5,Shaper.PLAIN,CREAM)
