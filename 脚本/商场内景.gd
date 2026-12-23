extends "res://脚本/沿街陈设.gd"
## 入口在原点，朝 -Z 进门。中庭与扶梯尺寸固定，随地块改变的是两翼、后厅和铺数。
const GOLD := Color("c39856")
const STONE := Color("e5dac8")
const JADE := Color("21484a")
const H := 5.2
const Names := preload("res://脚本/市区近景.gd")
var units := []
var islands_mesh := []
var stairs: Mesh
var lobby: Mesh
var gallery: Mesh
var jobs := []
var body: StaticBody3D
var root_node: Node3D
var width: float
var depth: float
var floors: int
var salt: int

func _init() -> void:
	super()
	paint.set_shader_parameter("room",2.0)   # 商场的灯和层高跟沿街小店不一样

func warm() -> void:
	if stairs: return
	for i in 6:
		s = Shaper.new(i+3)
		accent = [JADE,TINT[4],WOOD,TINT[4],INK,TINT[2]][i]
		unit(i)
		units.append(finish())
	s = Shaper.new()
	escalator()
	stairs = finish()
	for f in 2: islands_mesh.append(island(f))
	s = Shaper.new()
	foyer()
	lobby = finish()
	s = Shaper.new()
	for k: float in [-1,1]:
		s.at(8*k,0,-18,PI/2)
		balcony(14)
		s.pop()
	s.at(0,0,-11)
	balcony(16)
	s.pop()
	for k: float in [-1,1]:
		s.at(k*4.6,0,-25)
		balcony(6.8)
		s.pop()
	gallery = finish()

func unit(i: int) -> void:
	box(0,0,-5.8,7.6,4.92,0.16,STONE)
	box(0,0,-5.65,5.9,3.3,0.12,accent)
	box(0,3.32,-0.14,7.6,1.6,0.28,accent)
	lamp(0,3.28,-0.12,7.5,0.2)
	for k: float in [-1,1]:
		box(k*3.72,0,-2.93,0.15,4.91,5.86,STONE)
		box(k*3.58,0,-0.11,0.16,3.32,0.26,GOLD)
		box(k*2.38,0,-0.64,2.1,0.32,1.13,WOOD)
		lamp(k*2.38,0.29,-0.065,2,0.04)
		lamp(k*2,4.77,-3,0.15,4.6)
		if i>=3:
			dummy(k*2.36,-0.65)
		elif i==2:
			s.at(k*2.24,0,-3.06)
			table(false)
			s.pop()
		else:
			box(k*2.38,0.32,-0.64,2,0.61,1,accent)
			for j in 4:
				var x := k*2.38+(j-1.5)*0.43
				if i==0:
					s.ell(Vector3(x,1.11,-0.6),Vector3(0.16,0.19,0.1),12,4,Shaper.PLAIN,INK)
					s.path([Vector3(x-0.12,1.22,-0.5),Vector3(x,1.05,-0.49),Vector3(x+0.12,1.22,-0.5)],0.016,6,Shaper.PLAIN,GOLD)
				else: bottle(x,0.93,-0.63,j)
			s.glass(Vector3(k*2.38-1,0.93,-0.1),Vector3(k*2.38+1,0.93,-0.1),Vector3(k*2.38+1,1.58,-0.1),Vector3(k*2.38-1,1.58,-0.1),Vector3.BACK)
	if i>=3:
		s.at(0,0,-5.46)
		rack(0,4.6,0,0.27)
		s.pop()
		if i==5:
			for j in 5: s.ell(Vector3(j-2,2.3,-5.4),Vector3(0.21,0.21,0.21),12,5,Shaper.PLAIN,TINT[j])
	else:
		box(0,0,-4.52,4.5,1.05,0.88,WOOD)
		box(0,1.05,-4.52,4.65,0.08,0.99,CREAM)
		for j in 9: bottle((j-4)*0.45,1.13,-4.57,j)

func foyer() -> void:
	# 服务岛、两侧玻璃展台
	box(0,0,-6,4.8,1.02,1.4,JADE)
	box(0,1.02,-6,4.9,0.09,1.5,STONE)
	lamp(0,0.1,-5.29,4.68,0.04)
	for j in 20: box((j-9.5)*0.23,0.18,-5.29,0.032,0.82,0.04,GOLD)
	for k: float in [-1,1]:
		box(k,1.11,-6,0.12,0.26,0.15,INK)
		box(k,1.33,-6,0.61,0.38,0.06,INK)
		for j in 3:
			var z := -12-j*5
			box(k*6,0,z,1.7,0.78,3.3,JADE if k<0 else WOOD)
			box(k*6,0.78,z,1.76,0.07,3.36,GOLD)
			for i in 7:
				if k<0: bottle(k*6,0.85,z+(i-3)*0.43,i)
				else: tube(k*6,0.85,z+(i-3)*0.43,0.12,0.17,GOLD)
			for a: float in [-1,1]:
				var x := k*6+a*0.85
				s.glass(Vector3(x,0.85,z-1.66),Vector3(x,0.85,z+1.66),Vector3(x,1.28,z+1.66),Vector3(x,1.28,z-1.66),Vector3.RIGHT*a)
				box(x,1.27,z,0.033,0.04,3.32,GOLD)
			s.glass(Vector3(k*6-0.85,1.28,z-1.66),Vector3(k*6+0.85,1.28,z-1.66),Vector3(k*6+0.85,1.28,z+1.66),Vector3(k*6-0.85,1.28,z+1.66),Vector3.UP)

func escalator() -> void:
	for i in 32:
		var z := -14.6-(i+0.5)*0.325
		box(0,i*0.1625,z,2,0.1625,0.325,INK)
		box(0,(i+1)*0.1625-0.012,z,1.96,0.015,0.32,STEEL)
		box(0,(i+1)*0.1625-0.025,z+0.16,1.99,0.028,0.018,GOLD)
	for i in 2: box(0,H*i,-14+i*(-11.6),2.1,0.025,1.2,STEEL)
	s.push(Transform3D(Basis(Vector3.RIGHT,atan(0.5)),Vector3(0,2.6,-19.8)))
	box(0,-0.36,0,2.3,0.36,11.63,INK)
	for k: float in [-1,1]:
		box(k*1.09,-0.18,0,0.18,0.47,11.65,STEEL)
		box(k*1.09,0.26,0,0.19,0.03,11.65,LIGHT,Shaper.GLOW)
		box(k*1.09,0.29,0,0.08,0.64,11.65,Color("699599"))
		box(k*1.09,0.93,0,0.17,0.09,11.7,INK)
	s.pop()

func balcony(w: float) -> void:
	box(0,-0.32,0,w,0.39,0.16,WOOD)
	lamp(0,-0.13,0,w,0.2)
	box(0,1.11,0,w,0.062,0.094,GOLD)
	s.glass(Vector3(-w/2,0,0),Vector3(w/2,0,0),Vector3(w/2,1.12,0),Vector3(-w/2,1.12,0),Vector3.BACK)
	var n := ceili(w/1.8)
	for j in n+1: box(w*(float(j)/n-0.5),0,0,0.047,1.12,0.047,INK)

func start(node: Node3D,b: Dictionary) -> void:
	warm()
	root_node = node
	body = StaticBody3D.new()
	node.add_child(body)
	width = b.w
	depth = b.depth
	floors = roundi(b.height/H)
	salt = b.seed_id
	jobs.clear()
	jobs.append(level.bind(0))
	jobs.append(level.bind(1))
	jobs.append(center)
	for f in range(2,floors): jobs.append(level.bind(f))
	for f in 2:
		for k: float in [-1,1]: jobs.append(wing.bind(f,k))
	jobs.append(back)
	if width>=56:
		for f in 2: jobs.append(islands.bind(f))

func step() -> void:
	if jobs.size(): jobs.pop_front().call()

func slab(x,y,z,w,d,walkable: bool) -> void:
	# 内衬退离楼房外壳，避免外墙和楼板端面共面。
	var left := maxf(x-w/2,-width/2+0.07)
	var right := minf(x+w/2,width/2-0.07)
	var front := minf(z+d/2,-0.07)
	var rear := maxf(z-d/2,-depth+0.07)
	box((left+right)/2,y-0.31,(rear+front)/2,right-left,0.31,front-rear,STONE)
	if walkable: block(body,x,y-0.31,z,w,0.31,d)

func level(f: int) -> void:
	s = Shaper.new()
	var y := H*f+0.05
	var a := width/2
	if f==0:
		slab(0,y,-depth/2,width,depth,true)
		for k: float in [-1,1]:
			block(body,k*(a-0.1),0,-depth/2,0.2,H*2,depth)
			block(body,k*(a+5.38)/2,0,0,a-5.38,H*2,0.22)
		block(body,0,0,0,0.16,2.7,0.16)
		for k: float in [-1,1]: block(body,k*2.48,0,0,1.64,2.72,0.4)
		block(body,0,2.72,0,10.8,7.68,0.2)
		block(body,0,0,-depth, width,H*2,0.2)
		box(0,2.72,-0.11,17.2,2.16,0.2,JADE)
		box(0,2.47,-6,4.56,0.64,0.16,JADE)
		for k: float in [-1,1]: tube(k*1.97,2.99,-6,0.021,1.88,GOLD,6)
		for k: float in [-1,1]:
			box(k*2.62,y,-0.1,1.29,2.67,0.2,JADE)
			box(k*6.99,y,-0.1,3.2,2.67,0.2,JADE)
	else:
		slab(0,y,-5.5,width,11,f==1)
		slab(0,y,-(depth+25)/2,width,depth-25,f==1)
		for k: float in [-1,1]: slab(k*(a+8)/2,y,-18,a-8,14,f==1)
		put(root_node,gallery,Transform3D(Basis.IDENTITY,Vector3.UP*y))
		if f>1:
			box(0,y,-25,2.4,1.16,0.14,GOLD)
			for k: float in [-1,1]:
				box(k*10.9,y,-18,0.18,4.9,16,JADE)
				for j in 4:
					box(k*10.74,y+0.21,-12-j*4,0.14,3.16,3.61,Color("648284"))
					lamp(k*10.59,y+3.7,-12-j*4,0.18,2.8)
		else:
			block(body,0,y,-11,16,1.16,0.14)
			for k: float in [-1,1]:
				block(body,k*8,y,-18,0.14,1.16,14)
				block(body,k*4.6,y,-25,6.8,1.16,0.14)
	if f<2:
		for k: float in [-1,1]:
			box(k*9.18,y,-depth/2,0.28,0.008,depth-0.42,WOOD)
			box(k*9.5,y,-depth/2,0.06,0.008,depth-0.42,GOLD)
			for j in 2 if k>0 else 0:
				var z := -9.6-j*16.7
				box(0,y,z,18,0.008,0.22,WOOD)
				box(0,y,z+0.28,18,0.008,0.05,GOLD)
	for k: float in [-1,1]:
		box(k*(a-0.14),y,-depth/2,0.16,4.89,depth-0.12,STONE)
		lamp(k*9.6,y+4.79,-depth/2,0.12,depth-0.6)
		for j in 3: lamp(k*(a-9)/2+k*9,y+4.79,-5-j*11,a-10,0.16)
	box(0,y,-depth+0.14,width-0.44,4.89,0.16,WOOD)
	if f: box(0,y,-0.14,width-0.44,4.89,0.16,STONE)
	else:
		for k: float in [-1,1]: box(k*(a+8.38)/2,y,-0.14,a-8.82,4.89,0.16,STONE)
	if f==floors-1:
		for i in 5:
			var x := (i-2)*2.4
			var low := 8.6+absf(x)*0.75
			tube(x,low,-16,0.025,y+4.86-low,GOLD,6)
			s.tube(Vector3(x,low-0.38,-16),Vector3(x,low,-16),0.57,0.18,12,Shaper.PLAIN,GOLD,true)
			s.tube(Vector3(x,low-0.46,-16),Vector3(x,low-0.39,-16),0.54,0.54,12,Shaper.GLOW,LIGHT,true)
		box(0,y+4.86,-depth/2,width-0.44,0.24,depth-0.44,CREAM)
		for j in 8: lamp(0,y+4.8,-12-j*1.8,14,1.6)
	put(root_node,finish())

func center() -> void:
	put(root_node,lobby,Transform3D(Basis.IDENTITY,Vector3.UP*0.05))
	put(root_node,stairs,Transform3D(Basis.IDENTITY,Vector3.UP*0.05))
	block(body,0,0,-6,4.9,1.16,1.5)
	block(body,0,2.30,-19.8,2,0.33,11.66,atan(0.5))
	for k: float in [-1,1]:
		block(body,k*1.09,2.11,-19.8,0.2,1.49,11.65,atan(0.5))
		for j in 3: block(body,k*6,0,-12-j*5,1.76,1.33,3.36)
	signboard("服 务 台",Transform3D(Basis.IDENTITY,Vector3(0,2.8,-5.90)))

func signboard(words: String,t: Transform3D) -> void:
	var l := Label3D.new()
	l.text = words
	l.font = preload("res://资源/字体.tres")
	l.font_size = 64
	l.pixel_size = 0.0068
	l.transform = t
	l.double_sided = false
	l.modulate = LIGHT
	l.shaded = false
	l.visibility_range_end = 46
	root_node.add_child(l)

func wing(f: int,k: float) -> void:
	var n := mini(4,floori((depth-9)/7.6))
	for j in n:
		var i := (j+salt+int(k>0))%3+f*3
		var at := Transform3D(Basis(Vector3.UP,-k*PI/2),Vector3(k*(width/2-6.2),f*H+0.05,-6.2-j*7.6))
		store(i,at,j<3)

func store(i: int,at: Transform3D,label: bool) -> void:
	var mi := put(root_node,units[i],at)
	mi.visibility_range_end = 73 if at.origin.y<1 else 64
	mi.visibility_range_end_margin = 4
	var brands := [Names.BRANDS[0][3],Names.BRANDS[0][1],Names.BRANDS[1][0],Names.BRANDS[2][0],Names.BRANDS[2][2]+" 男装",Names.BRANDS[2][1]]
	if label: signboard(brands[i],at.translated_local(Vector3(0,4,0.04)))
	for k: float in [-1,1]:
		obstacle(at,Vector3(k*3.72,0,-2.93),0.15,5.86)
		obstacle(at,Vector3(k*2.38,0,-0.64),2.1,1.13)
		if i==2: obstacle(at,Vector3(k*2.24,0,-3.06),2.3,1.2)
	obstacle(at,Vector3(0,0,-5.8),7.6,0.16)
	obstacle(at,Vector3(0,0,-4.95),4.75,1.9 if i<3 else 0.81)

func obstacle(at: Transform3D,p: Vector3,w: float,d: float) -> void:
	var q := at*p
	var cs := block(body,q.x,q.y,q.z,w,2.1,d)
	cs.basis = at.basis

func back() -> void:
	for f in 2:
		for j in 3:
			store(j+f*3,Transform3D(Basis.IDENTITY,Vector3((j-1)*7.6,H*f+0.05,-depth+6.2)),true)

# 每个岛的立柱和灯箱随中岛重复，大厅两翼按整组的间距布置。
func island(f: int) -> Mesh:
	s = Shaper.new()
	accent = JADE if f==0 else TINT[4]
	tube(0,0,0,0.51,4.86,STONE,12)
	for y in [0.0,3.96,4.56]: tube(0,y,0,0.56,0.13,GOLD,12)
	for k: float in [-1,1]:
		if f==0:
			s.at(k*2.1,0,0)
			table(false)
			s.pop()
		else:
			box(k*1.6,0,0,1.68,0.19,1.6,INK)
			s.at(k*1.6,0.19,0)
			dummy(0,0)
			s.pop()
	box(0,2.92,0,1.24,0.87,1.24,accent)
	lamp(0,2.87,0,1.29,1.29)
	return finish()

func islands(f: int) -> void:
	var items := []
	var n := mini(3,floori((width/2-18)/10.0))
	for k: float in [-1,1]:
		for j in n:
			for r in floori((depth-9)/10):
				var at := Vector3(k*(15.5+j*10),H*f+0.05,-6-r*10)
				items.append(Transform3D(Basis.IDENTITY,at))
				block(body,at.x,at.y,at.z,6.48 if f==0 else 4.86,1.36,1.44)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = islands_mesh[f]
	mm.instance_count = items.size()
	for i in items.size(): mm.set_instance_transform(i,items[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.visibility_range_end = 80
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root_node.add_child(mi)
