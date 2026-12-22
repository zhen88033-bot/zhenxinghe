extends RefCounted
## 店内坐标与铺面一致，+Z 朝街。家具以标准开间为单位，碰撞按实宽另算。
const CREAM := Color("ede4ce")
const INK := Color("263139")
const WOOD := Color("bb8353")
const STEEL := Color("9eafb4")
const TINT := [Color("197969"),Color("a74432"),Color("30588a"),Color("c58436"),Color("90465d"),Color("759449")]
const LIGHT := Color("fff2ce")
const widths := [[0.56,0.56],[0.78,0.7],[0.57,0.67],[0.56,0.54],[0.66,0.74],[1.32,0.54],[1.32,0.55],[1.38,1.38],[0.64,0.68],[1.32,0.57]]
var cache := {}
var paint := ShaderMaterial.new()
var s: Shaper
var fine := true
var accent: Color
var variant := 0

func _init() -> void:
	paint.shader = preload("res://着色器/沿街室内.gdshader")

func box(x,y,z,w,h,d,c,mat := Shaper.PLAIN) -> void:
	s.box(x-w/2.0,y,z-d/2.0,x+w/2.0,y+h,z+d/2.0,mat,c,{ny=null} if y<=0.001 else {})

func tube(x,y,z,r,h,c,n := 12) -> void:
	s.tube(Vector3(x,y,z),Vector3(x,y+h,z),r,r,n,Shaper.PLAIN,c,true)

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
	block(body,0,0,-4,w,0.11,8)
	block(body,0,0,-7.95,w,3.4,0.1)
	block(body,0,h,-4,w,0.12,8)
	for k: float in [-1,1]:
		block(body,k*(w/2-0.045),0,-4,0.09,3.4,8)
		var edge := door+k*w*0.71/4.2
		block(body,(edge+k*w/2)/2,0,0,w/2-k*edge,h,0.2)
		var depth: float = widths[b.layout][int((k>0)!=(b.variant==1))]
		if depth>0: block(body,k*(2-depth/2)*w/4.2,0,-3.88,depth*w/4.2,1.1,5.12)
	block(body,0,0,-6.95,2,1.12,0.6)
	# 门槛前的短坡，水平投影覆盖原有台阶
	block(body,door,-0.024,0.47,w*1.55/4.2,0.08,1.02,0.115)

func model(kind: int,v: int,near: bool) -> Mesh:
	var key := Vector3i(kind,v,int(near))
	if cache.has(key): return cache[key]
	s = Shaper.new(kind*41+v)
	fine = near
	variant = v
	accent = TINT[(kind+v)%6]
	box(0,-0.08,-4,4.2,0.08,8,Color("cdbda7"))
	box(0,2.9,-4,4.2,0.08,8,CREAM)
	box(0,2.28,-0.055,4.2,0.62,0.09,INK)
	box(0,0,-7.95,4.2,2.9,0.1,accent)
	for k: float in [-1,1]:
		box(k*2.05,0,-4,0.1,2.9,8,CREAM)
		box(k*1.99,2.25,-4,0.04,0.36,7.9,accent)
		box(k*1.98,0,-4,0.04,0.13,7.9,INK)
		lamp(k*1.45,2.85,-4,0.08,7.7)
	for j in 4:
		box(0,2.83,-1-j*1.9,1.3,0.07,0.42,INK)
		lamp(0,2.81,-1-j*1.9,1.22,0.36)
	if fine:
		for j in 9: box(0,0,-0.8-j*0.8,4,0.002,0.009,STEEL)
		for j in 5: box((j-2)*0.8,0,-4,0.008,0.002,7.9,STEEL)
		for j in 3:
			box((j-1)*0.85,1.58,-7.875,0.77,0.62,0.04,INK)
			for i in 4: box((j-1)*0.85-0.06,1.7+i*0.11,-7.85,0.46-i%2*0.12,0.025,0.012,CREAM)
	if v: s.push(Transform3D(Basis.from_scale(Vector3(-1,1,1)),Vector3.ZERO))
	for k: float in [-1,1]:
		s.at(k*1.99,0,-3.88,-k*PI/2)
		side(kind,k>0)
		s.pop()
	counter()
	if v: s.pop()
	cache[key] = finish()
	return cache[key]

func shelf(width: float,cold: bool) -> void:
	box(0,0,0.04,width,2.12,0.08,STEEL if cold else WOOD)
	box(0,0,0.27,width,0.19,0.54,INK)
	box(0,1.91,0.27,width,0.2,0.54,accent)
	for i in 5:
		var y := 0.19+i*0.345
		box(0,y,0.3,width,0.04,0.46,CREAM)
		if not fine: continue
		for j in floori(width/0.23)-1:
			var x := -width/2+0.2+j*0.23
			var c: Color = TINT[(j/3+i+variant)%6]
			var h := 0.16+0.04*((j/3+i)%3)
			if cold and i==1 and j%2==0:
				bottle(x,y+0.04,0.39,j)
				continue
			box(x,y+0.04,0.395,0.192,h,0.19,c)
			box(x,y+0.075,0.493,0.138,0.06,0.008,CREAM)
			if j%3==0: box(x,y-0.018,0.54,0.1,0.052,0.01,LIGHT)
	for j in 7:
		var x := (j-3)*(width-0.055)/6
		box(x,0,0.3,0.055,2.1,0.5,INK)
		if cold and fine and j<6: box(x+0.08,0.8,0.57,0.028,0.5,0.04,STEEL)
	if cold:
		lamp(0,1.94,0.55,width-0.08,0.1)
		s.glass(Vector3(-width/2,0.19,0.551),Vector3(width/2,0.19,0.551),Vector3(width/2,1.91,0.551),Vector3(-width/2,1.91,0.551),Vector3.BACK)

func counter() -> void:
	box(0,0,-6.95,1.94,0.95,0.57,WOOD)
	box(0,0.1,-6.65,1.85,0.74,0.04,accent)
	box(0,0.95,-6.95,2,0.06,0.68,CREAM)
	if fine:
		box(0.4,1.01,-6.94,0.34,0.05,0.3,INK)
		box(0.4,1.06,-6.94,0.08,0.18,0.08,STEEL)
		box(0.4,1.23,-6.94,0.434,0.28,0.06,INK)
		box(0.4,1.238,-6.94,0.45,0.264,0.057,INK)
		box(0.4,1.25,-6.906,0.41,0.24,0.01,Color("6699ae"))
		for i in 3: box(0.36,1.31+i*0.05,-6.898,0.23,0.012,0.008,LIGHT)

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
							box(x,y,0.21,0.17,0.31,0.029,TINT[(i/3+j)%6])
							box(x,y+0.21,0.23,0.16,0.06,0.02,CREAM)
							tube(x,y+0.02,0.26,0.025,0.17,STEEL)
			else: shelf(5.05,false)
		4:
			if right:
				box(0,0,0.34,4.8,0.91,0.67,WOOD)
				box(0,0.91,0.36,4.9,0.065,0.72,CREAM)
				for j in 8: tube((j-3.5)*0.26,0.975,0.2,0.106,0.58+j%3*0.1,TINT[j%6])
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
					tube((i-1.5)*1.16,0.84,0.25,0.21,0.33,INK)
					tube((i-1.5)*1.16,1.17,0.25,0.22,0.035,STEEL)
			else:
				for i in 2:
					s.at((i-0.5)*2.5,0,0.72)
					table(kind==7)
					s.pop()
		6:
			if right: shelf(4.94,false)
			else:
				box(0,0,0.33,5,1.03,0.62,WOOD)
				box(0,1.03,0.38,5.08,0.07,0.76,INK)
				for i in 5:
					stool(i-2,1.09,0.74)
					if fine: cup(i-2,1.1,0.58)
				box(1.55,1.1,0.23,0.9,0.55,0.28,STEEL)
				box(1.55,1.39,0.39,0.96,0.19,0.18,INK)
				for i in 3: tube(1.29+i*0.26,1.31,0.42,0.047,0.08,STEEL)
		8:
			if right:
				for j in 5:
					box(0,j*0.37+0.15,0.24,4.95,0.046,0.47,WOOD)
					for i in 9 if fine else 0:
						var x := (i-4)*0.53
						s.ell(Vector3(x,j*0.37+0.27,0.31),Vector3(0.18,0.072,0.09),12,4,Shaper.PLAIN,TINT[(j+i)%6])
						box(x,j*0.37+0.196,0.31,0.36,0.038,0.18,CREAM)
						box(x-0.087,j*0.37+0.28,0.31,0.143,0.11,0.154,TINT[(j+i)%6])
						for m in 3: box(x-0.06+m*0.032,j*0.37+0.279,0.394,0.013,0.052,0.012,CREAM)
			else:
				rack(-0.18,2.1)
				box(-1.93,0,0.32,1.14,2.16,0.61,INK)
				for j in 11: box(-2.42+j*0.1,0.08,0.64,0.1,1.98,0.06+0.045*(j%2),accent)
				box(-1.93,2.08,0.65,1.17,0.073,0.1,STEEL)
				dummy(1.58,0.33)
		9:
			if right: shelf(4.9,false)
			else:
				for i in 3:
					var x := (i-1)*1.66
					box(x,0.72,0.04,1.28,1.45,0.08,INK)
					box(x,0.78,0.09,1.19,1.33,0.04,Color("9cbabb"))
					box(x,0.85,0.23,1.36,0.06,0.44,WOOD)
					for k in 3 if fine else 0: bottle(x-0.47+k*0.16,0.91,0.24,k)
					stool(x,0.95,0.53)
					box(x,0.55,1.18,0.57,0.56,0.085,INK)
					for k: float in [-1,1]: box(x+k*0.27,0.53,0.95,0.065,0.27,0.45,INK)

func bottle(x,y,z,i) -> void:
	s.lathe(Vector3(x,y,z),[[0.06,0],[0.06,0.18],[0.032,0.22],[0.032,0.26]],12,Shaper.PLAIN,TINT[(i+variant)%6])
	tube(x,y+0.26,z,0.035,0.04,INK)
	tube(x,y+0.045,z,0.061,0.08,CREAM)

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
			s.lathe(Vector3(k*0.41,0.8,-0.1),[[0.066,0],[0.14,0.092],[0.134,0.095],[0.069,0.018],[0,0.017]],16,Shaper.PLAIN,CREAM)
			for j in 2: box(k*0.38,0.8,-0.32-j*0.024,0.24,0.012,0.012,INK)
	if hot:
		tube(0,0.8,0,0.26,0.04,INK,16)
		tube(0,0.84,0,0.207,0.15,STEEL,16)
		tube(0,1.81,0,0.119,1.09,INK,8)
		s.tube(Vector3(0,1.63,0),Vector3(0,1.81,0),0.27,0.12,12,Shaper.PLAIN,STEEL,true)

func rack(x,w) -> void:
	for k: float in [-1,1]: tube(x+k*w/2,0,0.31,0.03,1.72,INK,8)
	s.tube(Vector3(x-w/2,1.72,0.31),Vector3(x+w/2,1.72,0.31),0.035,0.035,8,Shaper.PLAIN,INK)
	for j in (14 if fine else 6):
		var a: float = x+w*((j+0.5)/(14 if fine else 6)-0.5)
		s.path([Vector3(a,1.5,0.09),Vector3(a,1.7,0.31),Vector3(a,1.5,0.54)],0.015,6,Shaper.PLAIN,WOOD)
		box(a,0.64,0.31,0.114,0.94,0.46,TINT[(j/3+variant)%6])

func dummy(x,z) -> void:
	tube(x,0,z,0.29,0.05,INK)
	for k: float in [-1,1]:
		tube(x+k*0.1,0.05,z,0.071,0.79,CREAM)
		s.tube(Vector3(x+k*0.19,1.42,z),Vector3(x+k*0.25,0.82,z+0.08),0.065,0.042,12,Shaper.PLAIN,CREAM,true)
	s.lathe(Vector3(x,0,z),[[0.23,0.55],[0.145,1.02],[0.2,1.35],[0.18,1.44],[0.07,1.5]],16,Shaper.PLAIN,accent)
	tube(x,1.5,z,0.06,0.1,CREAM)
	s.ell(Vector3(x,1.69,z),Vector3(0.107,0.15,0.11),16,7,Shaper.PLAIN,CREAM)
