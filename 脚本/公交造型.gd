extends "res://脚本/街车造型.gd"
## 能走进去的低地板公交车。车头朝 -Z，车门在右手 +X 一侧，车厢地板离地 0.36 米，人能直接迈上来。
## 车身、车门、车轮分开做，全车队共用一份网格，车漆颜色靠实例参数 coat。
const K := preload("res://脚本/车饰.gd")
const FONT := preload("res://资源/字体.tres")
const HALF := 5.6
const WIDE := 1.25
const FLOOR := 0.36
const CEIL := 2.5
const IN := 1.17        # 车厢内壁
const AXLES := [-3.55,3.3]
const R := 0.48
const DOORS := [-4.72,0.35]   # 前门、后门的中线
const GAP := 0.62             # 半个门洞
const SILL := 1.02            # 窗台
const HEAD := 2.42            # 窗顶
const PANEL := Color("e6e8e4")
const GREY := Color("8b9399")
const SEAT := Color("2f7fae")
const CARE := Color("e08a2c")  # 老弱病残孕专座
const YELLOW := Color("f0c02e")
const STEEL := Color("c9ced2")
## 乘客座：[x, z, 是不是专座]。都朝车头
const SEATS := [[-0.92,-2.35,true],[-0.47,-2.35,true],[-0.92,-1.5,false],[-0.47,-1.5,false],[0.9,-2.35,true],[0.9,-1.5,false],
	[-0.92,1.62,false],[-0.47,1.62,false],[-0.92,2.4,false],[-0.47,2.4,false],[0.92,1.62,false],[0.47,1.62,false],[0.92,2.4,false],[0.47,2.4,false],
	[-0.92,4.2,false],[-0.47,4.2,false],[0.92,4.2,false],[0.47,4.2,false],[-0.92,5.05,false],[-0.46,5.05,false],[0.0,5.05,false],[0.46,5.05,false],[0.92,5.05,false]]
## 站着的人抓着扶手站哪儿
const STANDS := [[-0.75,0.3],[-0.8,-0.35],[-0.1,0.95],[0.55,-0.75],[0.1,-2.9],[-0.05,3.3],[0.35,-3.3],[-0.2,-0.9]]
const SIT := 0.46              # 座面离车厢地板多高
static var _kit := {}

## {body, door, wheels}
static func kit() -> Dictionary:
	if _kit.is_empty():
		var s := new()
		s._coachwork()
		s._inside()
		var door := new()
		door._leaf()
		var wheels := new()
		for z: float in AXLES:
			for side: float in [-1,1]: wheels.wheel(WIDE-0.015,z,R,side,true)
		_kit = {body=s._skin(),door=door._skin(),wheels=wheels._skin()}
	return _kit

## 道路公交和玩家开的公交共用车身、车轮、滑门和线路屏。
static func assemble(body: MeshInstance3D) -> Dictionary:
	var parts := kit()
	body.mesh = parts.body
	var wheels := MeshInstance3D.new()
	wheels.mesh = parts.wheels
	body.add_child(wheels)
	var doors: Array[MeshInstance3D] = []
	for i in 4:
		var leaf := MeshInstance3D.new()
		leaf.mesh = parts.door
		body.add_child(leaf)
		doors.append(leaf)
	open_doors(doors,0)
	var signs := {}
	for q: Array in [["front",Vector3(0,2.69,-5.485),PI,90.0],["side",Vector3(1.262,2.55,-3.3),PI/2,60.0],["back",Vector3(0,2.66,5.565),0.0,60.0],["next",Vector3(0,2.35,-3.91),0.0,16.0]]:
		var label := Label3D.new()
		label.font = FONT
		label.font_size = 64
		label.position = q[1]
		label.rotation.y = q[2]
		label.modulate = Color("ffb02e")
		label.outline_size = 0
		label.double_sided = false
		label.visibility_range_end = q[3]
		body.add_child(label)
		signs[q[0]] = label
	return {wheels=wheels,doors=doors,signs=signs}

static func open_doors(doors: Array[MeshInstance3D], amount: float) -> void:
	var x := 1.225+0.07*smoothstep(0,0.25,amount)
	var slide := 0.31+0.6*smoothstep(0.15,1,amount)
	for i in doors.size():
		var side := -1.0 if i%2==0 else 1.0
		doors[i].position = Vector3(x,FLOOR,DOORS[i>>1]+side*slide)

static func destination(signs: Dictionary, route: String, goal: String) -> void:
	_write(signs.front,"%s  %s"%[route,goal] if route else goal,1.95,0.3)
	_write(signs.side,"%s  开往 %s"%[route,goal] if route else goal,2.2,0.2)
	_write(signs.back,route,1.2,0.26)

static func next_stop(signs: Dictionary, words: String) -> void:
	_write(signs.next,words,1.42,0.17)

static func _write(label: Label3D, words: String, wide: float, tall: float) -> void:
	if label.text==words: return
	label.text = words
	var w := FONT.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,64).x
	label.pixel_size = minf(tall/64.0,wide/maxf(w,1))

func _skin() -> ArrayMesh:
	var m: ArrayMesh = mesh()
	for i in m.get_surface_count():
		if m.surface_get_name(i)=="实体": m.surface_set_material(i,paint_for()[0])
	return m

# 沿车长拉一条带子：profile 是 [x, y] 一串，右边画好左边镜像
func _strip(profile: Array, z0: float, z1: float, mat: int, c: Color, inward := false) -> void:
	for side: float in [-1,1]:
		for i in profile.size()-1:
			var a := Vector3(profile[i][0]*side,profile[i][1],0)
			var b := Vector3(profile[i+1][0]*side,profile[i+1][1],0)
			var n := (b-a).cross(Vector3.BACK).normalized()
			if n.dot(Vector3(a.x+b.x,maxf(0,a.y+b.y-5.2),0))<0: n = -n
			if inward: n = -n
			var z := Vector3.BACK
			quad(a+z*z0,b+z*z0,b+z*z1,a+z*z1,n,mat,c)

func _coachwork() -> void:
	const F := -5.38   # 车头圆角从这儿开始
	const B := 5.5
	const GLOW_UV := Vector2(1.6,0)
	var lit := PackedVector2Array([GLOW_UV,GLOW_UV,GLOW_UV,GLOW_UV])
	# 车顶：外面一层，里面一层天花板
	var dome := [[WIDE,HEAD],[1.235,2.68],[1.17,2.87],[1.02,2.98],[0.75,3.02],[0.0,3.03]]
	_strip(dome,F,B-0.02,BODY_PLAIN,WHITE)
	_round_off(dome,F,-5.485,1.06,2.86)
	_round_off(dome,B-0.02,5.56,1.13,HEAD)
	_strip([[IN,HEAD],[1.1,CEIL],[0.0,CEIL+0.06]],-5.3,5.42,PLAIN,PANEL,true)
	# 侧墙：左边一整条，右边让开两个门
	for side: float in [-1,1]:
		var runs := [[F,B]]
		if side>0: runs = [[F,DOORS[0]-GAP],[DOORS[0]+GAP,DOORS[1]-GAP],[DOORS[1]+GAP,B]]
		for run: Array in runs:
			# 下半截绕开轮舱
			var cuts := [run[0]]
			for z: float in AXLES:
				if z>run[0] and z<run[1]: cuts.append_array([z-0.58,z+0.58])
			cuts.append(run[1])
			for i in range(0,cuts.size(),2):
				box(minf(side*IN,side*WIDE),0.27,cuts[i],maxf(side*IN,side*WIDE),0.62,cuts[i+1],BODY_PLAIN,WHITE)
			for i in range(1,cuts.size()-1,2): _arch(side,(cuts[i]+cuts[i+1])/2)
			box(minf(side*IN,side*WIDE),0.62,run[0],maxf(side*IN,side*WIDE),SILL,run[1],BODY_PLAIN,WHITE) if cuts.size()==2 else _over(side,cuts)
			_belt(side,run)
			# 窗：立柱、玻璃、推拉窗的横框
			var posts := [run[0]]
			var count := maxi(1,roundi((run[1]-run[0])/1.45))
			for i in range(1,count+1): posts.append(lerpf(run[0],run[1],float(i)/count))
			for z: float in posts:
				var w := 0.05
				var z0 := clampf(z-w,run[0],run[1]-2*w)
				box(minf(side*IN,side*(WIDE-0.004)),SILL,z0,maxf(side*IN,side*(WIDE-0.004)),HEAD,z0+2*w,PLAIN,Color("242c33"))
			for i in posts.size()-1:
				if posts[i+1]-posts[i]<0.25: continue
				var x := side*(WIDE-0.03)
				glass(Vector3(x,SILL,posts[i]),Vector3(x,SILL,posts[i+1]),Vector3(x,HEAD,posts[i+1]),Vector3(x,HEAD,posts[i]),Vector3.RIGHT*side)
				# 横框把玻璃夹在中间，里外都不能和玻璃同一个面，不然会闪
				box(minf(x-side*0.025,x+side*0.015),1.98,posts[i]+0.02,maxf(x-side*0.025,x+side*0.015),2.02,posts[i+1]-0.02,GLOSS,Color("30383f"))
		# 门楣
	for d: float in DOORS:
		box(IN,2.36,d-GAP,WIDE-0.02,HEAD,d+GAP,PLAIN,Color("242c33"))
		box(IN-0.02,FLOOR-0.03,d-GAP,WIDE+0.003,FLOOR+0.004,d+GAP,GLOSS,YELLOW)
		for z: float in [d-GAP,d+GAP]: box(IN-0.01,FLOOR,z-0.02,WIDE-0.02,2.36,z+0.02,PLAIN,Color("242c33"))
	# 车头：两侧圆角、风挡、线路屏的黑框、保险杠
	for side: float in [-1,1]:
		var ring := _corner(Vector2(WIDE,F),Vector2(1.06,-5.58),6)
		for i in ring.size()-1:
			var a: Vector2 = ring[i][0]
			var b: Vector2 = ring[i+1][0]
			var na := Vector3(side*ring[i][1].x,0,ring[i][1].y)
			var nb := Vector3(side*ring[i+1][1].x,0,ring[i+1][1].y)
			patch(Vector3(side*a.x,0.27,a.y),Vector3(side*b.x,0.27,b.y),Vector3(side*b.x,SILL+0.02,b.y),Vector3(side*a.x,SILL+0.02,a.y),na,nb,nb,na,WHITE,BODY_PLAIN)
			glass(Vector3(side*a.x,SILL,a.y),Vector3(side*b.x,SILL,b.y),Vector3(side*b.x,2.54,b.y+0.1),Vector3(side*a.x,2.54,a.y+0.1),(na+nb).normalized())
		tube(Vector3(side*1.21,SILL,-5.47),Vector3(side*1.21,2.56,-5.38),0.03,0.03,8,PLAIN,Color("242c33"))
		# 大灯：黑底灯罩，两颗透镜，上沿日行灯条，外侧转向灯
		push(Transform3D(Basis(Vector3.UP,-side*0.10),Vector3(side*0.86,0.72,-5.575)))
		pod(Vector3.ZERO,Vector3(0.265,0.115,0.055),GLOSS,Color("14181d"),0.45,20,8)
		for x: float in [-0.10,0.05]:
			tube(Vector3(x*side,-0.012,-0.045),Vector3(x*side,-0.012,-0.060),0.066,0.062,22,CHROME,SILVER,true)
			var before := (_surface(PLAIN).u as PackedVector2Array).size()
			tube(Vector3(x*side,-0.012,-0.060),Vector3(x*side,-0.012,-0.064),0.048,0.044,20,GLOW,Color("fff3dc"),true)
			var uv: PackedVector2Array = surf.solid.u
			for i in range(before,uv.size()): uv[i] = Vector2(2.6,0)
			surf.solid.u = uv
		pod(Vector3(-0.01*side,0.078,-0.040),Vector3(0.205,0.010,0.020),GLOW,Color("f4f8ff"),0.6,16,4,2.0)
		pod(Vector3(0.175*side,-0.012,-0.036),Vector3(0.040,0.058,0.020),GLOSS,Color("e08a2c"),0.6,12,6)
		pop()
		pod(Vector3(side*0.93,0.42,-5.600),Vector3(0.060,0.034,0.030),GLOSS,WHITE,0.7,12,6)
		# 尾灯：一竖排刹车、转向、倒车，底下反光片
		pod(Vector3(side*1.09,1.02,5.565),Vector3(0.085,0.285,0.040),GLOSS,Color("1a1d22"),0.4,16,8)
		for q: Array in [[1.20,BRAKE,RED,1.0],[1.075,BRAKE,RED,0.7],[0.945,GLOSS,Color("e08a2c"),0.0],[0.825,GLOSS,Color("e6e9ea"),0.0]]:
			pod(Vector3(side*1.09,q[0],5.600),Vector3(0.060,0.052,0.014),q[1],q[2],0.75,16,6,q[3])
		pod(Vector3(side*0.86,0.50,5.566),Vector3(0.10,0.020,0.008),GLOSS,RED,0.6,10,4)
		# 兔耳后视镜
		path([Vector3(side*1.12,2.74,-5.40),Vector3(side*1.20,2.79,-5.56),Vector3(side*1.31,2.78,-5.70),Vector3(side*1.36,2.68,-5.76),Vector3(side*1.36,2.50,-5.76)],0.021,10,PLAIN,BLACK)
		pod(Vector3(side*1.36,2.30,-5.74),Vector3(0.105,0.215,0.055),PLAIN,RUBBER,0.55,16,8)
		_mirror(Vector3(side*1.36,2.33,-5.683),Vector2(0.086,0.155))
		_mirror(Vector3(side*1.36,2.135,-5.690),Vector2(0.078,0.030))
		# 车尾圆角
		var tail := _corner(Vector2(WIDE,B-0.02),Vector2(1.13,5.56),5)
		for i in tail.size()-1:
			var a: Vector2 = tail[i][0]
			var b: Vector2 = tail[i+1][0]
			var na := Vector3(side*tail[i][1].x,0,tail[i][1].y)
			var nb := Vector3(side*tail[i+1][1].x,0,tail[i+1][1].y)
			patch(Vector3(side*a.x,0.27,a.y),Vector3(side*b.x,0.27,b.y),Vector3(side*b.x,HEAD,b.y),Vector3(side*a.x,HEAD,a.y),na,nb,nb,na,WHITE,BODY_PLAIN)
		# 侧标志灯、裙板缝、轮眉边上的反光贴
		for z: float in [-4.98,-2.2,-0.6,1.7,4.6]:
			if side>0 and DOORS.any(func(d: float) -> bool: return absf(d-z)<GAP+0.05): continue
			pod(Vector3(side*(WIDE+0.004),0.76,z),Vector3(0.012,0.016,0.045),GLOW,Color("ff9a2e"),0.6,8,4,1.2)
		for z: float in [-2.75,-1.55,-0.55,1.25,2.45,4.15,5.0]:
			if side>0 and DOORS.any(func(d: float) -> bool: return absf(d-z)<GAP+0.05): continue
			box(side*(WIDE+0.001)-0.002,0.29,z,side*(WIDE+0.001)+0.002,0.84,z+0.008,PLAIN,BLACK)
	quad(Vector3(-1.06,0.27,-5.58),Vector3(1.06,0.27,-5.58),Vector3(1.06,SILL+0.02,-5.58),Vector3(-1.06,SILL+0.02,-5.58),Vector3.FORWARD,BODY_PLAIN,WHITE)
	pod(Vector3(0,0.355,-5.52),Vector3(1.19,0.115,0.13),PLAIN,Color("2a2f36"),0.3,24,8)
	for i in 4: box(-0.52,0.335+i*0.030,-5.656,0.52,0.347+i*0.030,-5.640,PLAIN,BLACK)
	glass(Vector3(-1.06,SILL,-5.58),Vector3(1.06,SILL,-5.58),Vector3(1.06,2.54,-5.48),Vector3(-1.06,2.54,-5.48),Vector3.FORWARD)
	box(-1.1,2.5,-5.47,1.1,2.86,-5.3,PLAIN,BLACK)
	box(-1.08,SILL-0.015,-5.592,1.08,SILL+0.035,-5.575,PLAIN,BLACK)
	for side: float in [-1,1]:   # 雨刷：转轴、摇臂、胶条
		var root := Vector3(side*0.56,SILL+0.01,-5.60)
		var tip := Vector3(side*0.22,1.62,-5.555)
		tube(root+Vector3(0,0,0.02),root-Vector3(0,0,0.015),0.022,0.018,10,PLAIN,BLACK,true)
		tube(root,tip,0.010,0.007,6,PLAIN,BLACK)
		tube(tip-Vector3(side*-0.08,0.40,0.022),tip+Vector3(side*-0.07,0.36,0.022),0.007,0.006,6,PLAIN,BLACK)
	K.badge(self,Vector3(0,0.80,-5.592),Vector3.FORWARD,0.085,STEEL)
	box(-0.52,0.795,-5.588,-0.11,0.805,-5.578,CHROME,SILVER)
	box(0.11,0.795,-5.588,0.52,0.805,-5.578,CHROME,SILVER)
	# 车尾
	box(-1.14,0.27,B,1.14,1.5,5.56,BODY_PLAIN,WHITE)
	for side: float in [-1,1]: box(minf(side*0.98,side*1.14),1.5,B,maxf(side*0.98,side*1.14),HEAD,5.56,BODY_PLAIN,WHITE)
	for q: Array in [[-1.0,1.48,1.0,1.52],[-1.0,HEAD-0.02,1.0,HEAD+0.02],[-1.0,1.48,-0.96,HEAD],[0.96,1.48,1.0,HEAD]]: box(q[0],q[1],5.555,q[2],q[3],5.566,PLAIN,BLACK)
	glass(Vector3(-0.98,1.5,5.53),Vector3(0.98,1.5,5.53),Vector3(0.98,HEAD,5.53),Vector3(-0.98,HEAD,5.53),Vector3.BACK)
	pod(Vector3(0,2.50,5.556),Vector3(0.24,0.018,0.012),BRAKE,RED,0.5,12,4)
	pod(Vector3(0,0.33,5.52),Vector3(1.19,0.095,0.13),PLAIN,Color("2a2f36"),0.3,24,8)
	# 电机舱盖：一圈缝，里面百叶
	box(-0.90,0.58,5.560,0.90,1.30,5.566,BODY_PLAIN,WHITE)
	for q: Array in [[-0.91,0.57,0.91,0.578],[-0.91,1.302,0.91,1.31],[-0.91,0.57,-0.902,1.31],[0.902,0.57,0.91,1.31]]: box(q[0],q[1],5.558,q[2],q[3],5.5645,PLAIN,BLACK)
	for i in 11:
		var y := 0.72+i*0.042
		hexa([Vector3(-0.72,y,5.566),Vector3(0.72,y,5.566),Vector3(0.72,y,5.582),Vector3(-0.72,y,5.582),Vector3(-0.72,y+0.028,5.566),Vector3(0.72,y+0.028,5.566),Vector3(0.72,y+0.020,5.569),Vector3(-0.72,y+0.020,5.569)],PLAIN,BLACK)
	number(Vector3(0,0.355,-5.672),true,true)
	number(Vector3(0,0.355,5.668),false,true)
	# 车底、车顶的电池舱和空调
	box(-1.0,0.2,-5.3,1.0,FLOOR-0.03,5.3,PLAIN,BLACK)
	pod(Vector3(0,3.08,-2.0),Vector3(0.96,0.13,1.45),GLOSS,WHITE,0.22,28,8)
	pod(Vector3(0,3.07,2.15),Vector3(0.86,0.12,1.30),GLOSS,WHITE,0.22,28,8)
	for i in 14: box(-0.72,3.195,-3.25+i*0.19,0.72,3.216,-3.18+i*0.19,PLAIN,RUBBER)

# 车顶两头收口：截面一边往里缩一边往下沉，最后封到 low 那么高
func _round_off(dome: Array, z0: float, z1: float, narrow: float, low: float) -> void:
	const CUTS := 6
	var rows := []
	for i in CUTS+1:
		var t := i*PI/2/CUTS
		var row := []
		for q: Array in dome: row.append(Vector3(q[0]*lerpf(narrow/WIDE,1.0,cos(t)),q[1]-0.13*(1-cos(t))*(q[1]-HEAD)/0.6,lerpf(z0,z1,sin(t))))
		rows.append(row)
	var out := signf(z1-z0)
	for side: float in [-1,1]:
		var flip := Vector3(side,1,1)
		for i in CUTS:
			for k in dome.size()-1:
				var n := []
				for q: Array in [[i,k],[i,k+1],[i+1,k+1],[i+1,k]]:
					var along: Vector3 = rows[mini(q[0]+1,CUTS)][q[1]]-rows[maxi(q[0]-1,0)][q[1]]
					var across: Vector3 = rows[q[0]][mini(q[1]+1,dome.size()-1)]-rows[q[0]][maxi(q[1]-1,0)]
					var m := along.cross(across).normalized()
					if m.dot(Vector3(0.5,0.6,out*0.5))<0: m = -m
					n.append(m*flip)
				patch(rows[i][k]*flip,rows[i][k+1]*flip,rows[i+1][k+1]*flip,rows[i+1][k]*flip,n[0],n[1],n[2],n[3],WHITE,BODY_PLAIN)
		for k in dome.size()-1:
			var a: Vector3 = rows[CUTS][k]
			var b: Vector3 = rows[CUTS][k+1]
			if b.y<=low: continue
			a = a.lerp(b,clampf((low-a.y)/maxf(b.y-a.y,0.001),0,1))
			quad(a*flip,b*flip,Vector3(b.x,low,b.z)*flip,Vector3(a.x,low,a.z)*flip,Vector3(0,0,out),BODY_PLAIN,WHITE)

# 从侧面到端面的圆角，返回 [[点, 法线], …]，都在 xz 平面上
func _corner(a: Vector2, b: Vector2, cuts: int) -> Array:
	var r := []
	for i in cuts+1:
		var t := i*PI/2/cuts
		r.append([Vector2(lerpf(b.x,a.x,cos(t)),lerpf(a.y,b.y,sin(t))),Vector2(cos(t)*absf(b.y-a.y),sin(t)*signf(b.y-a.y)*absf(a.x-b.x)).normalized()])
	return r

# 轮舱以上、窗台以下那一段侧墙
func _over(side: float, cuts: Array) -> void:
	for i in cuts.size()-1:
		var y := 0.62 if i%2==0 else SILL-0.02
		box(minf(side*IN,side*WIDE),y,cuts[i],maxf(side*IN,side*WIDE),SILL,cuts[i+1],BODY_PLAIN,WHITE)

# 腰线：一条白带，遇到轮拱断开，断口顺着拱的弧度斜切
func _belt(side: float, run: Array) -> void:
	const LOW := 0.86
	const TOP := 0.93
	var r := R+0.075
	var low := sqrt(r*r-pow(LOW-R,2))
	var top := sqrt(r*r-pow(TOP-R,2))
	var ends := [[run[0]+0.005,run[0]+0.005]]   # 每个断口 [下沿的 z, 上沿的 z]
	for z: float in AXLES:
		if z>run[0] and z<run[1]: ends.append_array([[z-low,z-top],[z+low,z+top]])
	ends.append([run[1]-0.005,run[1]-0.005])
	var a := minf(side*(WIDE-0.01),side*(WIDE+0.006))
	var b := maxf(side*(WIDE-0.01),side*(WIDE+0.006))
	for i in range(0,ends.size(),2):
		var p: Array = ends[i]
		var q: Array = ends[i+1]
		hexa([Vector3(a,LOW,p[0]),Vector3(b,LOW,p[0]),Vector3(b,LOW,q[0]),Vector3(a,LOW,q[0]),
			Vector3(a,TOP,p[1]),Vector3(b,TOP,p[1]),Vector3(b,TOP,q[1]),Vector3(a,TOP,q[1])],GLOSS,WHITE)

# 轮眉：把方缺口补成圆的，车厢里是一个轮包
func _arch(side: float, z: float) -> void:
	const GAPS := 14
	var r := R+0.075
	for i in GAPS:
		var a0 := PI*i/GAPS
		var a1 := PI*(i+1)/GAPS
		var p := Vector3(side*WIDE,R+sin(a0)*r,z-cos(a0)*r)
		var q := Vector3(side*WIDE,R+sin(a1)*r,z-cos(a1)*r)
		quad(p,q,Vector3(q.x,SILL,q.z),Vector3(p.x,SILL,p.z),Vector3.RIGHT*side,BODY_PLAIN,WHITE)
		quad(p,q,q-Vector3(side*0.5,0,0),p-Vector3(side*0.5,0,0),Vector3(0,-sin(a0),cos(a0)),PLAIN,BLACK)
		tube(p,q,0.018,0.018,6,PLAIN,RUBBER)
	for d: float in [-1,1]: box(minf(side*IN,side*WIDE),0.27,minf(z+d*r,z+d*0.58),maxf(side*IN,side*WIDE),0.62,maxf(z+d*r,z+d*0.58),BODY_PLAIN,WHITE)
	# 车厢里盖着轮子的台子
	box(minf(side*0.72,side*IN),FLOOR,z-0.6,maxf(side*0.72,side*IN),1.1,z+0.6,PLAIN,GREY,{"px" if side>0 else "nx":[PLAIN,BLACK]})   # 朝外那面在轮舱里，是黑的
	box(minf(side*0.7,side*IN),1.1,z-0.62,maxf(side*0.7,side*IN),1.13,z+0.62,GLOSS,Color("c8cdd0"))

func _inside() -> void:
	# 地板：防滑灰胶、过道两条黄线、门口黄底
	quad(Vector3(-IN,FLOOR,-5.5),Vector3(IN,FLOOR,-5.5),Vector3(IN,FLOOR,5.5),Vector3(-IN,FLOOR,5.5),Vector3.UP,PLAIN,Color("6d757b"))
	for i in 36: box(-0.2,FLOOR,-3.7+i*0.25,0.2,FLOOR+0.003,-3.69+i*0.25,PLAIN,Color("565e64"))
	for d: float in DOORS: box(0.72,FLOOR,d-0.55,IN-0.02,FLOOR+0.004,d+0.55,PLAIN,YELLOW)
	# 内墙下半截和顶灯
	for run: Array in [[-1,-5.3,5.42],[1,DOORS[0]+GAP,DOORS[1]-GAP],[1,DOORS[1]+GAP,5.42]]:
		var x: float = run[0]*(IN-0.004)
		quad(Vector3(x,FLOOR,run[1]),Vector3(x,FLOOR,run[2]),Vector3(x,SILL,run[2]),Vector3(x,SILL,run[1]),Vector3.LEFT*run[0],PLAIN,PANEL)
	box(-IN,FLOOR,5.4,IN,1.5,5.49,PLAIN,PANEL)
	box(-IN,HEAD,5.4,IN,CEIL+0.05,5.49,PLAIN,PANEL)
	box(-0.1,FLOOR,-5.54,IN,1.0,-5.5,PLAIN,PANEL)
	for x: float in [-0.62,0.62]:
		var u := Vector2(1.5,0)
		quad(Vector3(x-0.07,CEIL+0.005,-3.8),Vector3(x+0.07,CEIL+0.005,-3.8),Vector3(x+0.07,CEIL+0.005,5.2),Vector3(x-0.07,CEIL+0.005,5.2),Vector3.DOWN,GLOW,Color("f4f7ff"),PackedVector2Array([u,u,u,u]))
	for q: Array in SEATS: _chair(q[0],q[1],CARE if q[2] else SEAT)
	# 立柱、扶手杆、吊环、下车按铃
	for p: Array in [[-0.24,-2.68],[-0.24,-1.22],[0.66,-2.68],[0.66,-1.22],[-0.24,1.28],[0.24,1.28],[-0.24,2.7],[0.24,2.7],[0.62,-0.42],[0.62,1.12],[-0.24,3.95],[0.24,3.95],[0.6,-4.0]]:
		tube(Vector3(p[0],FLOOR,p[1]),Vector3(p[0],CEIL+0.03,p[1]),0.018,0.018,8,GLOSS,YELLOW)
		box(p[0]-0.03,1.5,p[1]-0.03,p[0]+0.03,1.6,p[1]+0.03,PLAIN,Color("c43a2a"))
	for x: float in [-0.42,0.42]:
		tube(Vector3(x,2.24,-3.8),Vector3(x,2.24,4.6),0.016,0.016,8,GLOSS,YELLOW)
		for i in 7: tube(Vector3(x,2.24,-3.8+i*1.4),Vector3(x,CEIL+0.03,-3.8+i*1.4),0.01,0.01,6,GLOSS,STEEL)
		for i in 14:
			var z := -3.4+i*0.56
			tube(Vector3(x,2.24,z),Vector3(x,2.02,z),0.012,0.012,5,PLAIN,Color("e9ecee"))
			path([Vector3(x,2.02,z-0.05),Vector3(x,1.93,z-0.06),Vector3(x,1.91,z),Vector3(x,1.93,z+0.06),Vector3(x,2.02,z+0.05),Vector3(x,2.02,z-0.05)],0.01,5,PLAIN,Color("e9ecee"))
	# 后门对面的轮椅位：靠背板
	box(-IN,0.9,-0.5,-1.08,1.6,0.1,PLAIN,SEAT)
	# 司机：隔断、座椅、仪表台、方向盘
	box(-IN+0.005,FLOOR,-4.06,-0.2,1.25,-4.02,PLAIN,GREY)
	glass(Vector3(-IN,1.25,-4.04),Vector3(-0.2,1.25,-4.04),Vector3(-0.2,2.2,-4.04),Vector3(-IN,2.2,-4.04),Vector3.BACK)
	box(-0.22,FLOOR,-5.0,-0.18,1.2,-4.02,PLAIN,GREY)
	tube(Vector3(-0.2,1.2,-4.04),Vector3(-0.2,CEIL,-4.04),0.02,0.02,8,GLOSS,YELLOW)
	box(-IN,FLOOR,-5.5,-0.12,1.0,-5.08,PLAIN,Color("2b3036"))
	box(-IN,1.0,-5.5,IN,1.05,-5.3,PLAIN,Color("33393f"))
	box(-1.05,1.0,-5.3,-0.3,1.22,-5.12,PLAIN,Color("22272c"))
	push(Transform3D(Basis(Vector3.UP,PI/2),Vector3(-0.68,0,-4.5)))
	K.seat(self,Vector3(0,0.86,0),0.5,Color("2f3e52"),K.STITCH,false,0.18,0.46,0.55)
	for z: float in [-0.13,0.13]: K.gauge(self,Vector3(0.61,1.13,z),Vector3.LEFT,0.055,0.25)
	K.column(self,Vector3(0.42,1.05,0))
	pop()
	box(-0.9,FLOOR,-4.72,-0.46,0.72,-4.28,PLAIN,Color("22272c"))
	# 投币刷卡机
	box(-0.13,FLOOR,-5.02,0.13,1.22,-4.78,PLAIN,Color("2f6fb0"))
	box(-0.1,1.22,-5.0,0.1,1.42,-4.8,GLOSS,Color("d8dde0"))
	box(-0.05,1.425,-4.93,0.05,1.43,-4.9,PLAIN,BLACK)
	box(0.13,1.05,-4.98,0.16,1.32,-4.82,PLAIN,Color("1c2126"))
	var glow := Vector2(1.4,0)
	quad(Vector3(0.162,1.16,-4.96),Vector3(0.162,1.16,-4.84),Vector3(0.162,1.29,-4.84),Vector3(0.162,1.29,-4.96),Vector3.RIGHT,GLOW,Color("5ad0ff"),PackedVector2Array([glow,glow,glow,glow]))
	# 车头报站屏的黑框、后门上方的屏、灭火器、安全锤
	box(-0.75,2.24,-3.98,0.75,2.46,-3.92,PLAIN,BLACK)
	tube(Vector3(1.05,FLOOR,1.12),Vector3(1.05,0.78,1.12),0.06,0.06,12,GLOSS,RED,true)
	for z: float in [-1.9,2.0]: box(-IN,1.7,z,-1.13,1.86,z+0.05,PLAIN,RED)

func _chair(x: float, z: float, c: Color) -> void:
	var y := FLOOR+SIT
	var dark := dim(c,0.7)
	box(x-0.2,y-0.05,z-0.24,x+0.2,y,z+0.18,PLAIN,c)
	tube(Vector3(x-0.2,y-0.025,z-0.24),Vector3(x+0.2,y-0.025,z-0.24),0.027,0.027,8,PLAIN,c)
	for i in 3:
		var y0 := y+0.02+i*0.18
		var z0 := z+0.18+i*0.025
		hexa([Vector3(x-0.2,y0,z0),Vector3(x+0.2,y0,z0),Vector3(x+0.2,y0,z0+0.05),Vector3(x-0.2,y0,z0+0.05),
			Vector3(x-0.2,y0+0.18,z0+0.025),Vector3(x+0.2,y0+0.18,z0+0.025),Vector3(x+0.2,y0+0.18,z0+0.075),Vector3(x-0.2,y0+0.18,z0+0.075)],PLAIN,c if i%2==0 else dark)
	path([Vector3(x-0.18,y+0.5,z+0.27),Vector3(x-0.15,y+0.64,z+0.29),Vector3(x+0.15,y+0.64,z+0.29),Vector3(x+0.18,y+0.5,z+0.27)],0.014,6,GLOSS,YELLOW)
	box(x-0.03,FLOOR,z-0.05,x+0.03,y-0.05,z+0.05,GLOSS,GREY)
	box(x-0.17,FLOOR,z-0.14,x+0.17,FLOOR+0.02,z+0.16,GLOSS,GREY)

## 一扇门：原点在门扇中间的地板线上，外面朝 +X
func _leaf() -> void:
	const H := 1.97
	box(-0.03,0,-0.3,0.01,0.12,0.3,PLAIN,Color("242c33"))
	box(-0.03,H-0.07,-0.3,0.01,H,0.3,PLAIN,Color("242c33"))
	for z: float in [-0.3,0.25]: box(-0.03,0,z,0.01,H,z+0.05,PLAIN,Color("242c33"))
	glass(Vector3(-0.01,0.12,-0.25),Vector3(-0.01,0.12,0.25),Vector3(-0.01,H-0.07,0.25),Vector3(-0.01,H-0.07,-0.25),Vector3.RIGHT)
	tube(Vector3(-0.06,0.7,0.2),Vector3(-0.06,1.4,0.2),0.014,0.014,8,GLOSS,YELLOW)
	tube(Vector3(-0.06,0.7,-0.2),Vector3(-0.06,1.4,-0.2),0.014,0.014,8,GLOSS,YELLOW)

# ───────── 碰撞 ─────────
## 车厢的碰撞盒 [中心, 尺寸]，两扇门另算
static func walls() -> Array:
	var r := []
	var add := func(x0: float, y0: float, z0: float, x1: float, y1: float, z1: float) -> void:
		r.append([Vector3(x0+x1,y0+y1,z0+z1)/2,Vector3(x1-x0,y1-y0,z1-z0)])
	add.call(-WIDE,0.05,-HALF,WIDE,FLOOR,HALF)
	add.call(-WIDE,2.55,-HALF,WIDE,3.1,HALF)
	add.call(-WIDE,FLOOR,-HALF,-IN,2.55,HALF)
	add.call(-WIDE,FLOOR,-HALF,WIDE,2.55,-5.3)
	add.call(-WIDE,FLOOR,5.4,WIDE,2.55,HALF)
	add.call(IN,FLOOR,-HALF,WIDE,2.55,DOORS[0]-GAP)
	add.call(IN,FLOOR,DOORS[0]+GAP,WIDE,2.55,DOORS[1]-GAP)
	add.call(IN,FLOOR,DOORS[1]+GAP,WIDE,2.55,HALF)
	add.call(-IN,FLOOR,-5.3,-0.18,2.4,-4.02)       # 驾驶区
	add.call(-0.18,FLOOR,-5.05,0.15,1.42,-4.76)    # 投币机
	for z: float in AXLES:
		add.call(-IN,FLOOR,z-0.6,-0.72,1.1,z+0.6)
		add.call(0.72,FLOOR,z-0.6,IN,1.1,z+0.6)
	for q: Array in [[-IN,-0.27,-2.35],[-IN,-0.27,-1.5],[0.7,IN,-2.35],[0.7,IN,-1.5],[-IN,-0.27,1.62],[0.27,IN,1.62],[-IN,-0.27,2.4],[0.27,IN,2.4],[-IN,-0.27,4.2],[0.27,IN,4.2],[-IN,IN,5.05]]:
		add.call(q[0],FLOOR,q[2]-0.24,q[1],FLOOR+0.95,q[2]+0.28)
	return r
