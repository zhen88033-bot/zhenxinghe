extends RefCounted
## 幼儿园怎么造：三间连着的小房子、廊子、园门、操场、游戏场、菜园。全市的幼儿园都用它，换配色和墙上画的东西。
## 坐标是园子自己的：原点在西边的园门，+x 往里，占 x 0..36、z -16..27，地面在 0.06，屋里 0.1。
## 三间活动室中心 x = 8 / 18 / 28，门在 z = -4；人生幼儿园.gd、幼儿活动室.gd、幼儿操场.gd 里的座位、小床、沙坑、滑梯位置都跟这里对得上，
## 挪桌椅、滑梯要两边一起改。只往 Shaper 里画，不碰场景，能放到别的线程里跑。
const Make := preload("res://脚本/公园造型.gd")
const Parts := preload("res://脚本/楼房细部.gd")
const SOUTH := 27.0
const WHITE := Color("dcd8cd")
const OAK := Color("d2a46c")
const PINE := Color("e2c08e")
const STEEL := Color("c4c9cb")
const DARK := Color("3f474d")
const SAND := Color("bfa56c")
const LEAFY := Color("5d8f45")
## p 四样主色，wall 外墙，roof 三间房的瓦，floor 操场底色，sign 园门招牌（不写就用第三样主色）
const THEMES := [
	{p = [Color("d8604a"),Color("e8aa3c"),Color("4f9f8d"),Color("4f82b4")], wall = Color("dbcaa9"), roof = [Color("b9543f"),Color("c98a35"),Color("3f8577")], floor = Color("5f9c8c")},
	{p = [Color("df7f63"),Color("e9b94c"),Color("5aa682"),Color("649dca")], wall = Color("d3d3c2"), roof = [Color("4f8f74"),Color("5a8fb8"),Color("c9705a")], floor = Color("6d9fb4")},
	{p = [Color("c56f97"),Color("e6a953"),Color("7787c8"),Color("5aaa9e")], sign = Color("48569a"), wall = Color("d9cabe"), roof = [Color("6a78b5"),Color("b5668a"),Color("4d958a")], floor = Color("8b93bd")},
	{p = [Color("5b9556"),Color("dc9a3a"),Color("c06447"),Color("4b8199")], wall = Color("d5caab"), roof = [Color("8a5a3c"),Color("5b8a50"),Color("a9563d")], floor = Color("7fa06a")},
	{p = [Color("3d8ab2"),Color("eab148"),Color("db7359"),Color("52a99f")], wall = Color("cbd2d1"), roof = [Color("3a7a9c"),Color("47988f"),Color("3a7a9c")], floor = Color("5f9fae")}]
const ROOMS := [8.0,18.0,28.0]
const TREES := [Vector3(34.3,0,1.6),Vector3(34.4,0,12.6),Vector3(24.6,0,25.4),Vector3(2.0,0,25.0),Vector3(33.9,0,15.6)]
const LAMPS := [Vector3(3.0,0,14.9),Vector3(22.6,0,15.0),Vector3(34.8,0,20.6),Vector3(11.4,0,26.3),Vector3(3.0,0,-14.9)]
const POLES := [Vector3(8,0,15.2),Vector3(18,0,15.2),Vector3(28,0,15.2)]
const FLAG := Vector3(2.3,0,8.4)
## 菜畦：正中，半长沿 z
const BEDS := [Vector3(26.9,0,23.2),Vector3(29.6,0,23.2),Vector3(32.3,0,23.2)]
const HUTCH := Vector3(32.6,0,18.6)
const PINWHEELS := [Vector3(25.8,0,20.9),Vector3(27.0,0,20.7),Vector3(28.2,0,20.9),Vector3(29.4,0,20.7),Vector3(30.6,0,20.9)]

# ───────── 小工具 ─────────
static func disc(s: Shaper, c: Vector3, n: Vector3, r: float, color: Color, mat := Shaper.PAINT, sides := 22) -> void:
	ring(s,c,n,0.0,r,0.0,TAU,color,mat,sides)

## 圆环、扇面。角度从横着往上转
static func ring(s: Shaper, c: Vector3, n: Vector3, r0: float, r1: float, a0: float, a1: float, color: Color, mat := Shaper.PAINT, sides := 22) -> void:
	var u := Vector3.UP.cross(n).normalized() if absf(n.y)<0.9 else Vector3.RIGHT
	var w := n.cross(u).normalized()
	for i in sides:
		var a := lerpf(a0,a1,float(i)/sides)
		var b := lerpf(a0,a1,float(i+1)/sides)
		var p := u*cos(a)+w*sin(a)
		var q := u*cos(b)+w*sin(b)
		if r0>0.0: s.quad(c+p*r0,c+q*r0,c+q*r1,c+p*r1,n,mat,color)
		else: for v: Vector3 in [c,c+p*r1,c+q*r1]: s.v(v,n,color,mat)

static func star(s: Shaper, c: Vector3, n: Vector3, r: float, color: Color) -> void:
	var u := Vector3.UP.cross(n).normalized()
	var w := n.cross(u).normalized()
	for i in 10:
		var a := PI/2+i*TAU/10
		var b := a+TAU/10
		for v: Vector3 in [c,c+(u*cos(a)+w*sin(a))*(r if i%2==0 else r*0.45),c+(u*cos(b)+w*sin(b))*(r*0.45 if i%2==0 else r)]: s.v(v,n,color,Shaper.PAINT)

static func cloud(s: Shaper, c: Vector3, n: Vector3, k: float, color := WHITE) -> void:
	var u := Vector3.UP.cross(n).normalized()
	for q in [[-0.5,0.0,0.32],[0.0,0.14,0.44],[0.48,0.02,0.34],[0.2,-0.08,0.3],[-0.2,-0.1,0.28]]: disc(s,c+(u*q[0]+Vector3.UP*q[1])*k+n*0.001*q[2],n,q[2]*k,color,Shaper.PAINT,14)

static func post(s: Shaper, x: float, y0: float, z: float, y1: float, r: float, c: Color, mat := Shaper.PAINT) -> void:
	s.tube(Vector3(x,y0,z),Vector3(x,y1,z),r,r,10,mat,c)
	s.col(x-r,y0,z-r,x+r,y1,z+r)

# ───────── 远处就看得见的：地面、围墙、园门、房子 ─────────
static func shell(s: Shaper, t: Dictionary) -> void:
	_ground(s,t)
	_walls(s,t)
	_fence(s,t)
	_gate(s,t)
	_house(s,t)

static func _ground(s: Shaper, t: Dictionary) -> void:
	var p: Array = t.p
	s.col(0,-0.12,-16,36,0.06,SOUTH)
	s.box(0,-0.12,-16,36,0.06,SOUTH,Shaper.SLAB,Color("a59b8a"),{ny = null})
	s.solid_box(-6,-0.1,-2,0,0.055,2,Shaper.SLAB,Color("cdb795"))
	s.box(0,0.06,-2,35,0.072,2,Shaper.SLAB,Color("bfa680"),{ny = null})
	for z: float in [-1.99,1.89]: s.box(0,0.07,z,35,0.082,z+0.1,Shaper.PAINT,p[1],{ny = null})
	# 塑胶操场：底色上几块大圆，外圈三条跑道线
	var base: Color = (t.floor as Color).darkened(0.24)
	s.box(4,0.06,4,32,0.075,14,Shaper.PAINT,base,{ny = null})
	for q in [[9.5,9.0,3.6,p[1]],[21.5,6.2,2.0,p[2]],[29.2,12.0,1.7,p[0]],[15.8,5.6,1.3,p[3]]]:
		disc(s,Vector3(q[0],0.078,q[1]),Vector3.UP,q[2],(q[3] as Color).darkened(0.2).lerp(base,0.3),Shaper.PAINT,36)
	for k in 2:
		var e := 0.25+k*0.75
		for z: float in [4.0+e,14.0-e]: s.box(4+e,0.075,z-0.03,32-e,0.084,z+0.03,Shaper.PAINT,WHITE,{ny = null})
		for x: float in [4.0+e,32.0-e]: s.box(x-0.03,0.075,4+e,x+0.03,0.083,14-e,Shaper.PAINT,WHITE,{ny = null})
	# 南边的游戏场和小草地
	s.box(3.4,0.06,16.4,24,0.074,25.2,Shaper.PAINT,base.lerp((p[1] as Color).darkened(0.25),0.45),{ny = null})
	for q in [[7.5,21.0,2.7,p[3]],[14.4,19.0,2.1,p[2]],[20.4,20.8,2.5,p[0]],[14.6,23.7,2.6,p[1]]]:
		if q[1]>23.0: s.box(11.6,0.074,22.9,17.8,0.0775,24.7,Shaper.PAINT,(q[3] as Color).darkened(0.15),{ny = null})
		else: disc(s,Vector3(q[0],0.077,q[1]),Vector3.UP,q[2],(q[3] as Color).darkened(0.18).lerp(base,0.2),Shaper.PAINT,36)
	s.box(24.6,0.06,16.4,35.6,0.1,26.6,Shaper.LAWN,Color("5c8240"),{ny = null})
	for i in 7: disc(s,Vector3(25.4+i*1.25,0.108,20.0+0.25*sin(i*1.9)),Vector3.UP,0.36,Color("b5a68d"),Shaper.CONCRETE,12)

## 院墙：矮墙上画小山、云和太阳，上半截是白栏杆，透光
static func _walls(s: Shaper, t: Dictionary) -> void:
	var p: Array = t.p
	var n := 0
	for q in [[0.0,-16.0,36.0,-16.0],[36.0,-16.0,36.0,SOUTH],[36.0,SOUTH,0.0,SOUTH]]:
		var l := Vector2(q[2]-q[0],q[3]-q[1]).length()
		s.at(q[0],0,q[1],atan2(q[1]-q[3],q[2]-q[0]))   # 院里在 -Z 还是 +Z：顺着走，右手边是院里
		s.box(0,0,-0.12,l,1.15,0.12,Shaper.PLASTER,t.wall)
		s.box(-0.1,1.15,-0.17,l+0.1,1.24+0.003*n,0.17,Shaper.CONCRETE,p[(n+2)%4])
		s.box(0,0.06,0.12,l,0.2,0.15,Shaper.CONCRETE,Color("a99c89"),{nz = null})
		s.col(0,0,-0.14,l,2.2,0.14)
		var x := 0.9
		var i := 0
		while x<l-1.0:   # 墙上的画
			var r := 0.55+0.3*absf(sin(i*2.3+n))
			ring(s,Vector3(x,0.2,0.127+0.003*(i%3)),Vector3.BACK,0.0,r,0.0,PI,(p[(i*2+n)%4] as Color).lerp(LEAFY,0.55),Shaper.PAINT,14)
			if i%4==2: cloud(s,Vector3(x+0.9,0.9,0.137),Vector3.BACK,0.34)
			elif i%7==3: disc(s,Vector3(x+0.8,0.92,0.137),Vector3.BACK,0.15,p[1],Shaper.PAINT,14)
			x += r*1.55
			i += 1
		var m := roundi(l/0.24)
		for k in m+1:
			var a := l*k/m
			if k%10==0: s.box(a-0.04,1.24,-0.04,a+0.04,2.22,0.04,Shaper.METAL,WHITE,{ny = null})
			else: s.box(a-0.014,1.24,-0.014,a+0.014,2.1,0.014,Shaper.METAL,WHITE,{ny = null})
		for y: float in [1.36,2.02]: s.box(0,y,-0.022,l,y+0.045,0.022,Shaper.METAL,WHITE)
		s.pop()
		n += 1

## 临街一排彩色铅笔
static func _fence(s: Shaper, t: Dictionary) -> void:
	var p: Array = t.p
	for q in [[-16.0,-2.5],[2.5,SOUTH]]:
		var a: float = q[0]
		var b: float = q[1]
		s.solid_box(-0.16,0,a,0.16,0.41,b,Shaper.PLASTER,t.wall)
		s.box(-0.2,0.41,a,0.2,0.47,b,Shaper.CONCRETE,Color("cbbfa9"))
		s.col(-0.08,0.4,a,0.08,1.7,b)
		var m := roundi((b-a)/0.3)
		for i in m:
			var z := a+(i+0.5)*(b-a)/m
			var h := 1.38+0.13*sin(i*0.7)
			var c: Color = p[i%4]
			s.tube(Vector3(0,0.47,z),Vector3(0,h,z),0.095,0.095,6,Shaper.GLOSS,c)
			s.tube(Vector3(0,h,z),Vector3(0,h+0.17,z),0.095,0.03,6,Shaper.WOOD,PINE)
			s.tube(Vector3(0,h+0.17,z),Vector3(0,h+0.225,z),0.03,0.002,6,Shaper.PAINT,c)
		for y: float in [0.68,1.16]: s.box(0.095,y,a,0.13,y+0.07,b,Shaper.METAL,WHITE)

static func _gate(s: Shaper, t: Dictionary) -> void:
	var p: Array = t.p
	for k: float in [-1.0,1.0]:
		s.solid_box(-0.35,0,2.2*k-0.3,0.35,3.5,2.2*k+0.3,Shaper.PLASTER,t.wall)
		s.box(-0.41,0,2.2*k-0.36,0.41,0.5,2.2*k+0.36,Shaper.WALL_TILE,p[3])
		for i in 3: s.box(-0.37,1.0+i*0.55,2.2*k-0.32,0.37,1.12+i*0.55,2.2*k+0.32,Shaper.PAINT,p[i])
		s.tube(Vector3(0,3.5,2.55*k),Vector3(0,3.62,2.55*k),0.2,0.16,14,Shaper.CHROME,STEEL)
		_ball(s,Vector3(0,3.88,2.55*k),0.29,Color("ffe3a6"),1.5)   # 靠牌子两头摆，让开云朵
		# 收在两边的伸缩门
		for i in 5: for e in 2: s.tube(Vector3(0.55+e*0.28,0.1,k*(1.86-i*0.05)),Vector3(0.83-e*0.28,1.15,k*(1.86-i*0.05)),0.018,0.018,5,Shaper.CHROME,STEEL)
	s.box(-0.44,2.65,-2.9,0.44,3.53,2.9,Shaper.GLOSS,t.get("sign",p[2]))
	for y: float in [2.6,3.5]: s.box(-0.49,y,-2.95,0.49,y+0.07,2.95,Shaper.GLOSS,p[1])
	s.col(-0.44,2.65,-2.9,0.44,3.53,2.9)
	Parts.lit(s,-0.3,2.57,-1.7,0.3,2.6,1.7,Color("ffe9c4"),-2.2)   # 贴在包边下面，不能同一个面，否则闪
	for i in 4:   # 彩虹
		var r := 1.2+i*0.2
		for j in 28:
			var a := Vector2.from_angle(PI*j/28)*r
			var b := Vector2.from_angle(PI*(j+1)/28)*r
			s.tube(Vector3(0,3.55+a.y,a.x),Vector3(0,3.55+b.y,b.x),0.108,0.108,8,Shaper.GLOSS,p[3-i])
	for k: float in [-1.0,1.0]:   # 两头各一朵云
		for q in [[0.0,0.12,0.36],[0.36,0.03,0.27],[-0.36,0.02,0.26],[0.14,0.3,0.24]]: s.ell(Vector3(0,3.62+q[1],k*1.62+q[0]),Vector3(0.24,q[2]*0.85,q[2]),14,8,Shaper.GLOSS,Color("f4f3ee"))
	# 门卫小屋，在门里北侧
	s.at(1.5,0.06,-5.0)
	s.solid_box(-0.95,0,-1.0,0.95,0.95,1.0,Shaper.PLASTER,t.wall)
	s.box(-0.98,0.5,-1.03,0.98,0.62,1.03,Shaper.PAINT,p[0])
	for x: float in [-0.95,0.87]: for z: float in [-1.0,0.92]: s.box(x,0.95,z,x+0.08,2.2,z+0.08,Shaper.PAINT,WHITE)
	s.glass(Vector3(-0.92,0.95,0.96),Vector3(0.92,0.95,0.96),Vector3(0.92,2.2,0.96),Vector3(-0.92,2.2,0.96),Vector3.BACK)
	for x: float in [-0.92,0.92]: s.glass(Vector3(x,0.95,-0.96),Vector3(x,0.95,0.96),Vector3(x,2.2,0.96),Vector3(x,2.2,-0.96),Vector3(signf(x),0,0))
	s.box(-0.95,0.95,-1.0,0.95,2.2,-0.94,Shaper.PLASTER,WHITE)
	s.box(-0.8,0.85,0.45,0.8,0.94,0.92,Shaper.VENEER,OAK)
	s.col(-0.95,0.95,-1.0,0.95,2.3,1.0)
	s.box(-1.2,2.2,-1.25,1.2,2.32,1.25,Shaper.PAINT,WHITE)
	for q: Array in [[Vector3.BACK,Vector3.RIGHT],[Vector3.FORWARD,Vector3.RIGHT],[Vector3.RIGHT,Vector3.BACK],[Vector3.LEFT,Vector3.BACK]]:
		for v: Vector3 in [q[0]*1.25-q[1]*1.25,q[0]*1.25+q[1]*1.25,Vector3.UP*0.75]: s.v(v+Vector3.UP*2.32,(q[0]+Vector3.UP*1.6).normalized(),t.roof[0],Shaper.FLAT_TILE)
	s.pop()

## 夜里亮的圆灯
static func _ball(s: Shaper, o: Vector3, r: float, c: Color, k: float) -> void:
	var uv := Vector2(k*0.6,0)   # 白天是乳白的灯罩，夜里自己亮
	for j in 8:
		for i in 14:
			var q := []
			for e in [[i,j],[i+1,j],[i+1,j+1],[i,j+1]]:
				var a: float = e[0]*TAU/14
				var b: float = e[1]*PI/8-PI/2
				q.append(Vector3(cos(b)*cos(a),sin(b),cos(b)*sin(a)))
			for f: int in [0,1,2,0,2,3]: s.v(o+q[f]*r,q[f],c,Shaper.GLOW,uv.x,uv.y)

static func _house(s: Shaper, t: Dictionary) -> void:
	var p: Array = t.p
	var wall: Color = t.wall
	# 地面、顶板
	s.col(3,0.06,-14,33,0.1,-1.95)
	s.box(3,0.06,-4.1,33,0.1,-1.95,Shaper.FLOOR_TILE,Color("d8c6a4"),{ny = null})
	s.box(3,0.06,-14,33,0.1,-4.1,Shaper.BOARD,Color("cf9f68"),{ny = null})
	s.box(3,3.75,-14,33,4.0,-1.95,Shaper.PAINT,WHITE)
	s.col(3,3.75,-14,33,4.0,-1.95)
	for i in 4:
		var x := 3.0+i*10
		s.solid_box(x-0.1,0.1,-14,x+0.1,3.75,-4,Shaper.PLASTER,WHITE)
	for x: float in [2.86,33.1]:   # 山墙外皮
		s.box(x,0.06,-14,x+0.04,3.75,-3.88,Shaper.PLASTER,wall)
		s.box(x-0.02,0.06,-14.01,x+0.06,0.75,-3.87,Shaper.WALL_TILE,p[3])
	s.box(2.86,0.06,-14.14,33.14,3.75,-14,Shaper.PLASTER,wall)
	s.box(2.8,3.72,-14.3,33.2,4.02,-14.02,Shaper.PAINT,WHITE)
	_mural(s,t)
	for i in 3:
		s.at(ROOMS[i],0,0)
		_front(s,t,i)
		_roof(s,t,i)
		s.pop()
	# 廊子：圆柱、横梁、坐凳
	for i in 4:
		var x: float = [3.25,13.0,23.0,32.75][i]
		post(s,x,0.1,-2.3,3.45,0.13,WHITE,Shaper.GLOSS)
		s.tube(Vector3(x,0.1,-2.3),Vector3(x,0.95,-2.3),0.165,0.165,14,Shaper.GLOSS,p[i])
		s.tube(Vector3(x,3.3,-2.3),Vector3(x,3.46,-2.3),0.15,0.24,14,Shaper.GLOSS,p[i])
	s.box(3,3.45,-2.42,33,3.75,-2.18,Shaper.PAINT,WHITE)
	for i in 3:
		var x: float = ROOMS[i]
		for k: float in [-1.0,1.0]:
			s.box(x+k*2.9-0.85,0.42,-3.0,x+k*2.9+0.85,0.47,-2.66,Shaper.WOOD,OAK)
			for e: float in [-0.7,0.7]: s.box(x+k*2.9+e-0.05,0.1,-2.96,x+k*2.9+e+0.05,0.42,-2.7,Shaper.PAINT,p[(i+1)%4])
			s.col(x+k*2.9-0.85,0.1,-3.0,x+k*2.9+0.85,0.47,-2.66)
		for k: float in [-2.6,0.0,2.6]:   # 廊子里的吸顶灯，天黑才亮
			s.tube(Vector3(x+k,3.7,-3.1),Vector3(x+k,3.75,-3.1),0.2,0.2,16,Shaper.CHROME,STEEL)
			ring(s,Vector3(x+k,3.695,-3.1),Vector3.DOWN,0.0,0.18,0,TAU,Color("fff0cf"),Shaper.PAINT,16)

## 朝园门那面墙上的大画：彩虹、太阳、云、小山和一排手印
static func _mural(s: Shaper, t: Dictionary) -> void:
	var p: Array = t.p
	var n := Vector3.LEFT
	for q in [[-5.4,1.5,0],[-7.6,1.9,2],[-9.9,1.4,0],[-11.9,1.75,2]]: ring(s,Vector3(2.836-0.002*q[2],0.75,q[0]),n,0.0,q[1]*0.75,0.0,PI,(p[2] as Color).lerp(LEAFY,0.35+0.2*q[2]),Shaper.PAINT,24)
	for i in 4: ring(s,Vector3(2.85,1.3,-9.0),n,1.25+i*0.17,1.42+i*0.17,0.0,PI,p[3-i],Shaper.PAINT,30)
	disc(s,Vector3(2.848,3.0,-5.4),n,0.36,p[1])
	for i in 12:
		var a := i*TAU/12
		var d := Vector3(0,sin(a),cos(a))
		var e := Vector3(0,cos(a),-sin(a))*0.05
		s.quad(Vector3(2.848,3.0,-5.4)+d*0.42-e,Vector3(2.848,3.0,-5.4)+d*0.42+e,Vector3(2.848,3.0,-5.4)+d*0.62+e*0.3,Vector3(2.848,3.0,-5.4)+d*0.62-e*0.3,n,Shaper.PAINT,p[1])
	for q in [[-7.1,3.2,0.7],[-11.0,3.25,0.8],[-12.8,2.6,0.6]]: cloud(s,Vector3(2.845,q[1],q[0]),n,q[2])
	for i in 14: disc(s,Vector3(2.827,0.42,-4.4-i*0.68),n,0.11,p[(i+1)%4].lightened(0.35),Shaper.PAINT,12)

static func _front(s: Shaper, t: Dictionary, i: int) -> void:
	var p: Array = t.p
	var tint: Color = p[i]
	s.at(0,0,-4)
	s.solid_box(-4.9,0.1,-10,4.9,3.75,-9.8,Shaper.PLASTER,WHITE)
	s.wall_x(-4.9,4.9,0,0.2,0.1,3.75,[[-4.4,-1.4,0.75,2.65],[-1,1,0.1,2.5],[1.4,4.4,0.75,2.65]],Shaper.PLASTER,t.wall)
	for k: float in [-1.0,1.0]:
		var a := minf(k*1.4,k*4.4)
		s.window_s(a,a+3,0.757,2.65,0,WHITE,3,tint.lerp(WHITE,0.35))
		# 窗套、窗下的彩板和花箱
		for x: float in [a-0.1,a+3.0]: s.box(x,0.7,0.1,x+0.1,2.75,0.17,Shaper.PAINT,WHITE)
		s.box(a-0.1,2.65,0.1,a+3.1,2.77,0.19,Shaper.PAINT,WHITE)
		s.box(a-0.1,0.12,0.1,a+3.1,0.62,0.13,Shaper.PAINT,tint)
		for e in 6: disc(s,Vector3(a+0.25+e*0.5,0.37,0.133),Vector3.BACK,0.12,(p[(e+i+1)%4] as Color).lightened(0.25),Shaper.PAINT,14)
		s.box(a+0.1,0.5,0.24,a+2.9,0.72,0.5,Shaper.WOOD,PINE)
		s.box(a+0.14,0.7,0.27,a+2.86,0.725,0.47,Shaper.SOIL,Shaper.C.soil)
		# 门扇敞着，靠在门两边
		s.at(k*1.06,0.1,0.1,-PI/2)
		s.box(0,0,-0.025,0.92,0.85,0.025,Shaper.GLOSS,tint)
		for q in [[0.0,0.85,0.08,2.36],[0.84,0.85,0.92,2.36],[0.0,2.28,0.92,2.36]]: s.box(q[0],q[1],-0.025,q[2],q[3],0.025,Shaper.GLOSS,tint)
		s.glass(Vector3(0.08,0.85,0),Vector3(0.84,0.85,0),Vector3(0.84,2.28,0),Vector3(0.08,2.28,0),Vector3.BACK)
		s.col(0,0,-0.03,0.92,2.36,0.03)
		s.pop()
	for x: float in [-1.07,0.99]: s.box(x,0.1,-0.12,x+0.08,2.5,0.14,Shaper.PAINT,WHITE)
	s.box(-1.3,2.52,0.1,1.3,3.18,0.17,Shaper.GLOSS,tint)
	for y: float in [2.5,3.16]: s.box(-1.34,y,0.1,1.34,y+0.05,0.2,Shaper.PAINT,WHITE)
	s.box(-0.95,0.1,0.2,0.95,0.115,1.3,Shaper.RUG,(p[(i+2)%4] as Color).darkened(0.25))   # 蹭脚垫
	s.pop()

## 一间一个尖顶，山花上嵌着太阳、月亮、星星
static func _roof(s: Shaper, t: Dictionary, i: int) -> void:
	var tile: Color = t.roof[i]
	var tint: Color = t.p[i]
	var top: float = [6.5,6.9,6.5][i]
	var front := -1.75
	var back := -14.35
	for k: float in [-1.0,1.0]:
		s.slope(Vector3(k*5.0,4.02,back),Vector3(0,0,front-back),Vector3(-k*5.0,top-4.02,0),tile,0.12)
		# 博风板
		var a := Vector3(k*5.0,4.0,front)
		var b := Vector3(0,top,front)
		for z: float in [front-0.02,back-0.04]:
			s.hexa([Vector3(a.x,a.y-0.2,z),Vector3(b.x,b.y-0.24,z),Vector3(b.x,b.y+0.06,z),Vector3(a.x,a.y+0.08,z),Vector3(a.x,a.y-0.2,z+0.07),Vector3(b.x,b.y-0.24,z+0.07),Vector3(b.x,b.y+0.06,z+0.07),Vector3(a.x,a.y+0.08,z+0.07)],Shaper.PAINT,WHITE)
	s.tube(Vector3(0,top+0.04,back),Vector3(0,top+0.04,front+0.07),0.1,0.1,10,Shaper.GLOSS,tile.darkened(0.2),true)
	for q in [[-2.2,1.0],[-14.1,-1.0]]:
		var n := Vector3(0,0,q[1])
		for v: Vector3 in [Vector3(-4.85,4.0,q[0]),Vector3(4.85,4.0,q[0]),Vector3(0,top-0.1,q[0])]: s.v(v,n,tint.lerp(t.wall,0.55),Shaper.PLASTER)
	var c := Vector3(0,5.0,-2.18)
	s.tube(c-Vector3.BACK*0.02,c+Vector3.BACK*0.07,0.86,0.86,32,Shaper.GLOSS,WHITE,true)
	disc(s,c+Vector3.BACK*0.075,Vector3.BACK,0.74,Color("35568a") if i else Color("8cc4dd"),Shaper.GLOSS,32)
	var gold := Color("f3c24e")
	match i:
		0:
			disc(s,c+Vector3.BACK*0.082,Vector3.BACK,0.34,gold)
			for k in 10:
				var a := k*TAU/10
				var d := Vector3(cos(a),sin(a),0)
				var e := Vector3(-sin(a),cos(a),0)*0.07
				for v: Vector3 in [d*0.4-e,d*0.4+e,d*0.62]: s.v(c+v+Vector3.BACK*0.082,Vector3.BACK,gold,Shaper.PAINT)
		1:
			disc(s,c+Vector3(0,0,0.082),Vector3.BACK,0.5,gold,Shaper.PAINT,28)
			disc(s,c+Vector3(0.2,0.12,0.086),Vector3.BACK,0.42,Color("35568a"),Shaper.PAINT,28)
			star(s,c+Vector3(0.28,0.14,0.09),Vector3.BACK,0.16,gold)
		2:
			star(s,c+Vector3.BACK*0.082,Vector3.BACK,0.54,gold)
			for q in [[-0.5,0.36],[0.52,0.3],[0.42,-0.42]]: star(s,c+Vector3(q[0],q[1],0.082),Vector3.BACK,0.1,WHITE)

# ───────── 屋里 ─────────
static func inside(s: Shaper, t: Dictionary) -> void:
	for i in 3:
		s.at(ROOMS[i],0,-4)
		_room(s,t,i)
		s.pop()

static func _room(s: Shaper, t: Dictionary, i: int) -> void:
	var p: Array = t.p
	var tint: Color = p[i]
	for k: float in [-1.0,1.0]:   # 墙裙
		s.box(minf(k*4.9,k*4.87),0.1,-9.8,maxf(k*4.9,k*4.87),1.0,-0.1,Shaper.PAINT,tint.lerp(WHITE,0.45))
		s.box(minf(k*4.9,k*4.85),1.0,-9.8,maxf(k*4.9,k*4.85),1.06,-0.1,Shaper.WOOD,PINE)
	s.box(-4.87,0.1,-9.8,4.87,1.0,-9.77,Shaper.PAINT,tint.lerp(WHITE,0.45))
	s.box(-2.32,0.62,-9.79,2.32,2.4,-9.73,Shaper.WOOD,OAK)
	s.box(-2.2,0.72,-9.73,2.2,2.3,-9.7,Shaper.PLAIN,Color("33695c"))
	# 圆地毯
	for q in [[1.75,p[(i+3)%4]],[1.35,p[1]],[0.95,p[(i+2)%4]],[0.5,WHITE]]: disc(s,Vector3(0,0.104+(1.75-q[0])*0.004,-3.8),Vector3.UP,q[0],(q[1] as Color).lerp(WHITE,0.25),Shaper.RUG,34)
	for k: float in [-1.0,1.0]:
		# 吸顶的灯盘
		s.box(k*2.3-0.75,3.66,-5.2,k*2.3+0.75,3.75,-4.8,Shaper.PAINT,WHITE)
		Parts.lit(s,k*2.3-0.7,3.645,-5.15,k*2.3+0.7,3.665,-4.85,Color("fff4df"),1.5)
		var cx := k*2.6
		for z: float in [-2.4,-5.2]: _table(s,p,cx,z,i)
		for j in 3: _cot(s,k*(1.6+j*1.15),(p[(i+j)%4] as Color),tint)
		# 窗下一排书包柜
		var a := minf(k*1.45,k*4.35)
		s.box(a,0.1,-0.44,a+2.9,0.14,-0.11,Shaper.VENEER,PINE)
		s.box(a-0.02,0.68,-0.46,a+2.92,0.72,-0.11,Shaper.VENEER,PINE)
		for e in 6: s.box(a+e*0.574,0.14,-0.44,a+0.03+e*0.574,0.68,-0.11,Shaper.VENEER,PINE)
		for e in 5:
			s.box(a+0.03+e*0.574,0.14,-0.14,a+0.574+e*0.574,0.68,-0.12,Shaper.PAINT,tint.lerp(WHITE,0.3))
			if (e*3+i+int(k))%5==0: continue
			var b := Vector3(a+0.31+e*0.574,0.34,-0.28)
			var bag: Color = p[(e+i)%4]
			s.ell(b,Vector3(0.17,0.19,0.1),10,7,Shaper.CLOTH,bag)
			s.box(b.x-0.11,0.2,-0.4,b.x+0.11,0.34,-0.36,Shaper.CLOTH,bag.darkened(0.2))
		s.col(a,0.1,-0.46,a+2.92,0.72,-0.1)
		# 墙上贴的画
		for j in 4: _picture(s,k,Vector3(k*4.86,2.3,-2.0-j*1.7),p,i+j)
	# 角上的书架、挂钟、空调
	s.at(4.87,2.95,-0.9)
	s.tube(Vector3(0,0,0),Vector3(-0.05,0,0),0.19,0.19,22,Shaper.GLOSS,tint,true)
	s.tube(Vector3(-0.05,0,0),Vector3(-0.055,0,0),0.16,0.16,22,Shaper.PAINT,WHITE,true)
	s.box(-0.062,0,-0.012,-0.056,0.12,0.012,Shaper.PLAIN,DARK)
	s.box(-0.062,-0.01,0,-0.056,0.01,0.09,Shaper.PLAIN,DARK)
	s.pop()
	s.box(-4.87,2.95,-1.7,-4.62,3.25,-0.75,Shaper.GLOSS,Color("eef0ee"))
	s.box(-4.72,2.95,-1.62,-4.6,2.99,-0.83,Shaper.PLAIN,DARK)
	# 顶上拉的小彩旗，风一吹就动
	for e in 2:
		var z := -2.2-e*4.6
		_bunting(s,Vector3(-4.85,3.55,z),Vector3(4.85,3.55,z-1.0),0.35,16,p,0.17,0.12)

static func _table(s: Shaper, p: Array, x: float, z: float, i: int) -> void:
	s.box(x-0.7,0.575,z-0.42,x+0.7,0.63,z+0.42,Shaper.VENEER,PINE)
	s.box(x-0.715,0.565,z-0.435,x+0.715,0.612,z+0.435,Shaper.GLOSS,p[i])
	for a: float in [-0.6,0.6]: for b: float in [-0.33,0.33]: s.tube(Vector3(x+a,0.1,z+b),Vector3(x+a,0.57,z+b),0.028,0.028,8,Shaper.PAINT,WHITE)
	s.col(x-0.7,0.1,z-0.42,x+0.7,0.63,z+0.42)
	for a: float in [-0.39,0.39]:
		for b: float in [-1.0,1.0]:
			var c: Color = p[(i+(1 if a>0 else 0)+(2 if b>0 else 0))%4]
			var q := z+b*0.7
			s.box(x+a-0.16,0.355,q-0.16,x+a+0.16,0.39,q+0.16,Shaper.GLOSS,c)
			for u: float in [-0.13,0.13]:
				for v: float in [-0.13,0.13]: s.tube(Vector3(x+a+u*1.12,0.1,q+v*1.12),Vector3(x+a+u,0.355,q+v),0.014,0.014,6,Shaper.PAINT,WHITE)
				s.tube(Vector3(x+a+u,0.39,q+b*0.15),Vector3(x+a+u,0.72,q+b*0.2),0.013,0.013,6,Shaper.PAINT,WHITE)
			s.box(x+a-0.16,0.58,q+b*0.19-0.014,x+a+0.16,0.73,q+b*0.19+0.014,Shaper.GLOSS,c)
			s.col(x+a-0.16,0.1,q-0.16,x+a+0.16,0.39,q+0.16)
	# 桌上的玩具：积木、笔筒、皮球
	for j in 3: s.box(x-0.32+j*0.21,0.63,z-0.05,x-0.17+j*0.21,0.75,z+0.1,Shaper.WOOD,p[(i+j+1)%4])
	s.box(x-0.215,0.75,z-0.04,x-0.065,0.85,z+0.09,Shaper.WOOD,p[(i+3)%4])
	s.lathe(Vector3(x+0.42,0.63,z),[[0.045,0.0],[0.055,0.12]],10,Shaper.GLOSS,p[3])
	for j in 4: s.tube(Vector3(x+0.42,0.65,z),Vector3(x+0.42+0.05*cos(j*1.7),0.84,z+0.05*sin(j*1.7)),0.008,0.008,5,Shaper.PAINT,p[j])

static func _cot(s: Shaper, x: float, quilt: Color, _tint: Color) -> void:
	s.box(x-0.4,0.26,-9.4,x+0.4,0.36,-7.6,Shaper.VENEER,PINE)
	for q in [[-9.44,0.72],[-7.62,0.52]]:
		s.box(x-0.42,0.1,q[0],x+0.42,q[1],q[0]+0.06,Shaper.VENEER,OAK)
	s.box(x-0.37,0.36,-9.36,x+0.37,0.43,-7.64,Shaper.CLOTH,WHITE)
	s.ell(Vector3(x,0.46,-9.1),Vector3(0.27,0.06,0.17),12,7,Shaper.CLOTH,Color("fbf6e8"))
	s.box(x-0.39,0.42,-8.75,x+0.39,0.475,-7.66,Shaper.QUILT,quilt.lerp(WHITE,0.35))
	s.box(x-0.395,0.43,-8.85,x+0.395,0.485,-8.68,Shaper.CLOTH,WHITE)
	s.col(x-0.41,0.1,-9.4,x+0.41,0.42,-7.6)

static func _picture(s: Shaper, k: float, c: Vector3, p: Array, n: int) -> void:
	var out := Vector3(-k,0,0)
	s.box(minf(c.x,c.x-k*0.02),c.y-0.36,c.z-0.46,maxf(c.x,c.x-k*0.02),c.y+0.36,c.z+0.46,Shaper.WOOD,OAK)
	var f := c+out*0.024
	s.quad(f+Vector3(0,-0.31,-0.41),f+Vector3(0,-0.31,0.41),f+Vector3(0,0.31,0.41),f+Vector3(0,0.31,-0.41),out,Shaper.PAINT,Color("f7f1de"))
	f += out*0.003
	ring(s,f+Vector3(0,-0.3,0),out,0.0,0.36,0.25,PI-0.25,(p[2] as Color).lerp(LEAFY,0.5),Shaper.PAINT,12)
	match n%4:
		0:
			disc(s,f+Vector3(0,0.12,0.2)+out*0.002,out,0.1,p[1],Shaper.PAINT,12)
			s.quad(f+Vector3(0,-0.06,-0.16)+out*0.002,f+Vector3(0,-0.06,0.06)+out*0.002,f+Vector3(0,0.12,0.06)+out*0.002,f+Vector3(0,0.12,-0.16)+out*0.002,out,Shaper.PAINT,p[0])
		1: for i in 3: ring(s,f+Vector3(0,-0.12,0)+out*0.002,out,0.17+i*0.05,0.22+i*0.05,0.0,PI,p[i],Shaper.PAINT,14)
		2:
			for i in 5: disc(s,f+Vector3(0,0.06+0.085*sin(i*TAU/5),0.085*cos(i*TAU/5))+out*0.002,out,0.055,p[0],Shaper.PAINT,10)
			disc(s,f+Vector3(0,0.06,0)+out*0.004,out,0.05,p[1],Shaper.PAINT,10)
		3:
			cloud(s,f+Vector3(0,0.12,0.12)+out*0.002,out,0.24,(p[3] as Color).lightened(0.35))
			star(s,f+Vector3(0,0.05,-0.2)+out*0.002,out,0.1,p[1])

## 一根绳上挂三角旗，中间垂下去
static func _bunting(s: Shaper, a: Vector3, b: Vector3, sag: float, n: int, p: Array, size: float, sway: float) -> void:
	var d := (b-a).normalized()
	var out := d.cross(Vector3.UP).normalized()
	var last := a
	for i in n:
		var u := float(i+1)/n
		var q := a.lerp(b,u)-Vector3.UP*sag*4*u*(1-u)
		s.tube(last,q,0.006,0.006,4,Shaper.PLAIN,WHITE)
		var m := (last+q)/2
		for v: Vector3 in [m-d*size*0.55,m+d*size*0.55,m-Vector3.UP*size*1.25]: s.v(v,out,p[i%4],Shaper.CLOTH,0,0,sway if v.y<m.y-0.01 else 0.0)
		last = q

# ───────── 院子里站着不动的东西 ─────────
static func yard(s: Shaper, t: Dictionary) -> void:
	var p: Array = t.p
	for i in 10:   # 跳房子
		var x := 6.0+floorf(i/3.0)*2+minf(i%3,1)
		var z := 9.0 if i%3==0 else (8.53 if i%3==1 else 9.47)
		s.box(x-0.45,0.08,z-0.45,x+0.45,0.086,z+0.45,Shaper.PAINT,WHITE,{ny = null})
		s.box(x-0.41,0.086,z-0.41,x+0.41,0.09,z+0.41,Shaper.PAINT,(p[i%4] as Color).darkened(0.14),{ny = null})
	_sandbox(s,p)
	s.at(25,0,9)
	_castle(s,t)
	s.pop()
	# 旗杆
	s.solid_box(FLAG.x-0.7,0.06,FLAG.z-0.7,FLAG.x+0.7,0.3,FLAG.z+0.7,Shaper.QUARTZ,Color("b8aea0"))
	s.box(FLAG.x-0.45,0.3,FLAG.z-0.45,FLAG.x+0.45,0.42,FLAG.z+0.45,Shaper.QUARTZ,Color("a4584a"))
	s.tube(Vector3(FLAG.x,0.42,FLAG.z),Vector3(FLAG.x,7.6,FLAG.z),0.055,0.035,12,Shaper.CHROME,STEEL)
	s.ell(Vector3(FLAG.x,7.66,FLAG.z),Vector3.ONE*0.08,10,7,Shaper.GLOSS,Color("e6b84c"))
	s.col(FLAG.x-0.06,0.4,FLAG.z-0.06,FLAG.x+0.06,3,FLAG.z+0.06)
	# 宣传栏：食谱、作息
	s.at(1.15,0.06,12.2,PI/2)
	for x: float in [-1.35,1.35]: post(s,x,0,0,2.15,0.045,p[3])
	s.box(-1.4,0.75,-0.05,1.4,1.95,0.05,Shaper.PAINT,WHITE)
	s.box(-1.55,2.1,-0.3,1.55,2.18,0.35,Shaper.GLOSS,p[2])
	for i in 3:
		s.box(-1.3+i*0.89,0.84,0.05,-0.48+i*0.89,1.62,0.058,Shaper.PAINT,(p[i] as Color).lerp(WHITE,0.65))
		for j in 5: s.box(-1.2+i*0.89,1.46-j*0.12,0.058,-0.68+i*0.89+0.08*sin(j*2.0+i),1.49-j*0.12,0.06,Shaper.PLAIN,DARK.lightened(0.3))
	s.pop()
	# 彩旗：廊子梁上拉到南边的杆子
	for i in 3:
		var q: Vector3 = POLES[i]
		post(s,q.x,0.06,q.z,3.9,0.05,p[(i+1)%4])
		s.ell(q+Vector3.UP*3.95,Vector3.ONE*0.09,10,6,Shaper.GLOSS,p[i])
		_bunting(s,Vector3(q.x,3.6,-2.15),q+Vector3.UP*3.8,0.75,34,p,0.26,0.5)
	_playfield(s,p)
	_garden(s,p)
	for q: Vector3 in LAMPS: _lamp(s,q,p)
	for q in [[2.0,-0.4,0.0],[35.2,8.0,-PI/2],[18.0,15.2,PI]]:   # 长椅
		if q[0]<3.0: continue
		s.at(q[0] if q[0]>30.0 else 14.0,0.06,q[1] if q[0]>30.0 else 15.3,q[2])
		Make.bench(s)
		s.col(-0.92,0,-0.3,0.92,0.42,0.26)
		s.pop()

static func _lamp(s: Shaper, q: Vector3, p: Array) -> void:
	s.at(q.x,0.06,q.z)
	s.lathe(Vector3.ZERO,[[0.16,0.0],[0.16,0.08],[0.07,0.14],[0.05,0.2],[0.045,2.75]],12,Shaper.PAINT,WHITE)
	s.tube(Vector3(0,2.75,0),Vector3(0,2.85,0),0.12,0.16,14,Shaper.GLOSS,p[3])
	_ball(s,Vector3(0,3.05,0),0.23,Color("ffe6b4"),1.7)
	s.col(-0.08,0,-0.08,0.08,2.8,0.08)
	s.pop()

static func _sandbox(s: Shaper, p: Array) -> void:
	# 沙面高低起伏，边上一圈短木桩，迈得进去
	var h := func(x: float, z: float) -> float:
		var edge := minf(minf(x-13.95,19.45-x),minf(z-9.95,13.45-z))
		return 0.1+0.05*smoothstep(0.0,0.5,edge)*(1.0+sin(x*2.1+z)*0.6+sin(z*2.7-x*1.3)*0.5)
	for i in 22:
		for j in 14:
			var x0 := 13.95+i*0.25
			var z0 := 9.95+j*0.25
			var c := []
			for q in [[0,0],[1,0],[1,1],[0,1]]:
				var x: float = x0+q[0]*0.25
				var z: float = z0+q[1]*0.25
				var n := Vector3(h.call(x-0.05,z)-h.call(x+0.05,z),0.1,h.call(x,z-0.05)-h.call(x,z+0.05)).normalized()
				c.append([Vector3(x,h.call(x,z),z),n])
			s.patch(c[0][0],c[1][0],c[2][0],c[3][0],c[0][1],c[1][1],c[2][1],c[3][1],SAND,Shaper.SOIL)
	var k := 0
	for q in [[13.9,9.9,19.5,9.9],[19.5,9.9,19.5,13.5],[19.5,13.5,13.9,13.5],[13.9,13.5,13.9,9.9]]:
		var a := Vector3(q[0],0.07,q[1])
		var b := Vector3(q[2],0.07,q[3])
		var n := roundi(a.distance_to(b)/0.2)
		for i in n:
			var o := a.lerp(b,float(i)/n)
			s.tube(o,o+Vector3.UP*(0.17+0.03*sin(k*1.7)),0.095,0.09,9,Shaper.PAINT,p[(k/4)%4],true)
			k += 1
	for i in 3:   # 小桶、铲子、沙模
		var o := Vector3(14.6+i*1.7,0.17,12.6-i*0.35)
		s.lathe(o,[[0.07,0.0],[0.1,0.16],[0.108,0.17]],14,Shaper.GLOSS,p[(i+2)%4])
		s.lathe(o,[[0.09,0.12],[0.0,0.13]],14,Shaper.SOIL,SAND.darkened(0.1))
		s.tube(o+Vector3(0.25,0.02,0.1),o+Vector3(0.42,0.05,0.18),0.012,0.012,6,Shaper.WOOD,OAK)
		s.box(o.x+0.4,o.y+0.02,o.z+0.13,o.x+0.52,o.y+0.05,o.z+0.23,Shaper.GLOSS,p[i])
	for q in [[15.1,10.8,0.2],[17.9,11.3,0.26]]: s.tube(Vector3(q[0],0.12,q[1]),Vector3(q[0],0.12+q[2],q[1]),q[2]*1.3,0.04,12,Shaper.SOIL,SAND,true)

## 城堡滑梯。台面高 1.5，梯子朝 +x、滑道朝 -x，碰撞和从前一样
static func _castle(s: Shaper, t: Dictionary) -> void:
	var p: Array = t.p
	for x: float in [-0.8,0.8]:
		for z: float in [-0.8,0.8]:
			s.tube(Vector3(x,0.07,z),Vector3(x,3.3,z),0.075,0.07,14,Shaper.GLOSS,p[3])
			s.ell(Vector3(x,1.48,z),Vector3.ONE*0.11,12,7,Shaper.GLOSS,p[1])
			s.col(x-0.07,0.07,z-0.07,x+0.07,3.6,z+0.07)
	s.solid_box(-0.9,1.36,-0.9,0.9,1.5,0.9,Shaper.GLOSS,p[1])
	for k: float in [-1.0,1.0]:
		s.col(-0.8,1.5,k*0.8-0.05,0.8,2.2,k*0.8+0.05)
		s.box(-0.74,1.56,k*0.8-0.03,0.74,2.18,k*0.8+0.03,Shaper.GLOSS,p[2])
		for i in 4: s.box(-0.74+i*0.4,2.18,k*0.8-0.03,-0.5+i*0.4,2.36,k*0.8+0.03,Shaper.GLOSS,p[2])   # 城垛
		disc(s,Vector3(0,1.87,k*0.835),Vector3(0,0,k),0.2,Color("cfe6ee"),Shaper.GLOSS,18)
		ring(s,Vector3(0,1.87,k*0.838),Vector3(0,0,k),0.2,0.25,0,TAU,p[1],Shaper.GLOSS,18)
		# 台子底下的攀爬网
		for i in 5: s.tube(Vector3(-0.72+i*0.36,0.1,k*0.8),Vector3(-0.72+i*0.36,1.36,k*0.8),0.014,0.014,6,Shaper.CLOTH,p[0])
		for i in 4: s.tube(Vector3(-0.75,0.32+i*0.3,k*0.8),Vector3(0.75,0.32+i*0.3,k*0.8),0.014,0.014,6,Shaper.CLOTH,p[0])
	# 八角尖顶，檐口一圈白边
	s.tube(Vector3(0,3.28,0),Vector3(0,3.4,0),1.42,1.46,24,Shaper.GLOSS,WHITE,true)
	s.lathe(Vector3.ZERO,[[1.42,3.4],[0.9,3.92],[0.42,4.6],[0.04,5.35]],24,Shaper.PAINT,(p[0] as Color).darkened(0.12))
	s.tube(Vector3(0,5.3,0),Vector3(0,5.85,0),0.018,0.018,6,Shaper.CHROME,STEEL)
	for v: Vector3 in [Vector3(0,5.84,0),Vector3(0,5.52,0),Vector3(0.55,5.68,0)]: s.v(v,Vector3.BACK,p[1],Shaper.CLOTH,0,0,0.8 if v.x>0 else 0.0)
	# 踏步和扶手
	for j in 8:
		s.col(0.9+j*0.3,0.07,-0.6,1.2+j*0.3,1.5-(j+1)*0.16,0.6)
		s.box(0.9+j*0.3,1.5-(j+1)*0.16-0.07,-0.6,1.22+j*0.3,1.5-(j+1)*0.16,0.6,Shaper.GLOSS,p[j%4])
	for k: float in [-1.0,1.0]:
		s.hexa([Vector3(0.9,1.14,k*0.62),Vector3(3.3,0.07,k*0.62),Vector3(3.3,0.3,k*0.62),Vector3(0.9,1.5,k*0.62),Vector3(0.9,1.14,k*0.67),Vector3(3.3,0.07,k*0.67),Vector3(3.3,0.3,k*0.67),Vector3(0.9,1.5,k*0.67)],Shaper.GLOSS,p[3])
		s.path([Vector3(0.82,2.2,k*0.68),Vector3(1.1,2.12,k*0.68),Vector3(3.2,0.98,k*0.68),Vector3(3.32,0.8,k*0.68),Vector3(3.32,0.07,k*0.68)],0.028,8,Shaper.GLOSS,p[1])
		for i in 3: s.tube(Vector3(1.3+i*0.65,1.2-i*0.34,k*0.68),Vector3(1.3+i*0.65,2.0-i*0.35,k*0.68),0.018,0.018,6,Shaper.GLOSS,p[1])
	# 滑道：两边卷起来，到底放平
	s.push(Transform3D(Basis(Vector3.BACK,0.4),Vector3(-0.9,1.5,0)))
	s.col(-3.56,-0.09,-0.6,0,0,0.6)
	for k: float in [-1.0,1.0]: s.col(-3.56,0,k*0.56-0.04,0,0.21,k*0.56+0.04)
	s.pop()
	var old := []
	for i in 17:
		var u := i/16.0
		var x := lerpf(-0.86,-4.42,u)
		var y := 1.505-tan(0.4)*(-0.9-x) if x<-0.9 else 1.505
		y = maxf(y,0.13+0.03*(1-u))
		var row := []
		for q in [[-0.6,0.24],[-0.56,0.06],[-0.44,0.0],[0.44,0.0],[0.56,0.06],[0.6,0.24]]: row.append(Vector3(x,y+q[1],q[0]))
		if i:
			for k in 5:
				var n: Vector3 = ((row[k]-old[k]) as Vector3).cross(old[k+1]-old[k]).normalized()
				if n.dot(Vector3(0,1,-(row[k].z+row[k+1].z)))<0: n = -n
				s.quad(old[k],old[k+1],row[k+1],row[k],n,Shaper.CHROME if k==2 else Shaper.GLOSS,STEEL if k==2 else p[1])
				s.quad(old[k]-n*0.03,old[k+1]-n*0.03,row[k+1]-n*0.03,row[k]-n*0.03,-n,Shaper.GLOSS,p[1])
			for k: int in [0,5]: s.tube(old[k],row[k],0.035,0.035,8,Shaper.GLOSS,p[0])
		old = row

## 南边的游戏场：秋千架、跷跷板座、弹簧座、转椅轴、过木桩。会动的部分在 幼儿园玩具.gd
static func _playfield(s: Shaper, p: Array) -> void:
	s.at(7.5,0.06,21)
	for x: float in [-2.3,2.3]:
		for k: float in [-1.0,1.0]:
			s.tube(Vector3(x*1.04,0,k*1.05),Vector3(x,2.45,0),0.05,0.05,12,Shaper.GLOSS,p[0] if x<0 else p[3])
			s.col(x-0.08,0,k*0.95-0.12,x+0.08,1.0,k*0.95+0.12)
		s.tube(Vector3(x*1.02,1.1,-0.58),Vector3(x*1.02,1.1,0.58),0.03,0.03,8,Shaper.GLOSS,p[1])
	s.tube(Vector3(-2.45,2.45,0),Vector3(2.45,2.45,0),0.06,0.06,14,Shaper.GLOSS,p[1],true)
	s.pop()
	s.at(14.4,0.06,19)
	s.box(-0.24,0,-0.3,0.24,0.05,0.3,Shaper.METAL,DARK)
	for k: float in [-1.0,1.0]: s.hexa([Vector3(-0.2,0.05,k*0.2),Vector3(0.2,0.05,k*0.2),Vector3(0.2,0.05,k*0.25),Vector3(-0.2,0.05,k*0.25),Vector3(-0.05,0.5,k*0.2),Vector3(0.05,0.5,k*0.2),Vector3(0.05,0.5,k*0.25),Vector3(-0.05,0.5,k*0.25)],Shaper.GLOSS,p[3])
	s.tube(Vector3(0,0.46,-0.28),Vector3(0,0.46,0.28),0.035,0.035,10,Shaper.CHROME,STEEL,true)
	s.col(-0.2,0,-0.25,0.2,0.5,0.25)
	for x: float in [-1.5,1.5]: s.tube(Vector3(x,0.05,-0.14),Vector3(x,0.05,0.14),0.1,0.1,12,Shaper.PLAIN,Color("2a2c2e"),true)   # 垫脚的旧轮胎
	s.pop()
	for i in 3:
		var c := Vector3(12.8+i*1.8,0.06,23.8)
		s.tube(c,c+Vector3.UP*0.03,0.2,0.2,16,Shaper.METAL,DARK,true)
	for i in 9:   # 高低错落的木桩
		var c := Vector3(4.0+i*0.78,0.06,25.75+0.24*sin(i*1.9))
		var h := 0.16+0.1*absf(sin(i*1.3))
		s.tube(c,c+Vector3.UP*h,0.2,0.2,14,Shaper.BARK,Color("7a5a3e"),true,Shaper.END_GRAIN,Color("caa06c"))
		s.col(c.x-0.17,0.06,c.z-0.17,c.x+0.17,0.06+h,c.z+0.17)

## 菜园、兔子窝、遮阳的花架
static func _garden(s: Shaper, p: Array) -> void:
	for i in 3:
		var c: Vector3 = BEDS[i]
		for k: float in [-1.0,1.0]:
			s.box(c.x+k*0.7-0.05,0.1,c.z-1.9,c.x+k*0.7+0.05,0.42,c.z+1.9,Shaper.PLANK,OAK)
			s.box(c.x-0.75,0.1,c.z+k*1.9-0.05,c.x+0.75,0.42,c.z+k*1.9+0.05,Shaper.PLANK,OAK)
			for e: float in [-1.0,1.0]: s.box(c.x+k*0.7-0.07,0.1,c.z+e*1.9-0.07,c.x+k*0.7+0.07,0.5,c.z+e*1.9+0.07,Shaper.PAINT,p[i])
		s.box(c.x-0.65,0.1,c.z-1.85,c.x+0.65,0.36,c.z+1.85,Shaper.SOIL,Shaper.C.soil,{ny = null})
		s.col(c.x-0.75,0.06,c.z-1.95,c.x+0.75,0.42,c.z+1.95)
		s.box(c.x-0.24,0.42,c.z-2.03,c.x+0.24,0.68,c.z-2.0,Shaper.PLANK,PINE)
		s.box(c.x-0.02,0.1,c.z-2.0,c.x+0.02,0.42,c.z-1.98,Shaper.WOOD,OAK)
	# 兔子窝和小围栏
	s.at(HUTCH.x+1.3,0.1,HUTCH.z)
	s.solid_box(-0.5,0.25,-0.8,0.5,0.95,0.8,Shaper.PLANK,PINE)
	for x: float in [-0.45,0.45]: for z: float in [-0.75,0.75]: s.box(x-0.04,0,z-0.04,x+0.04,0.25,z+0.04,Shaper.WOOD,OAK)
	disc(s,Vector3(-0.505,0.55,0.3),Vector3.LEFT,0.22,Color("2b2320"),Shaper.PLAIN,18)
	ring(s,Vector3(-0.508,0.55,0.3),Vector3.LEFT,0.22,0.28,0,TAU,p[0],Shaper.PAINT,18)
	s.hexa([Vector3(-0.75,0.92,-0.95),Vector3(0.7,0.92,-0.95),Vector3(0.7,0.92,0.95),Vector3(-0.75,0.92,0.95),Vector3(-0.75,1.0,-0.95),Vector3(0.7,1.28,-0.95),Vector3(0.7,1.28,0.95),Vector3(-0.75,1.0,0.95)],Shaper.GLOSS,p[0])
	s.pop()
	for q in [[-1.6,-1.3,0.9,-1.3],[-1.6,1.3,0.9,1.3],[-1.6,-1.3,-1.6,1.3]]:
		var a := HUTCH+Vector3(q[0],0.1,q[1])
		var b := HUTCH+Vector3(q[2],0.1,q[3])
		var n := roundi(a.distance_to(b)/0.17)
		for i in n+1:
			var o := a.lerp(b,float(i)/n)
			s.box(o.x-0.03,0.1,o.z-0.03,o.x+0.03,0.62+0.04*(i%2),o.z+0.03,Shaper.PAINT,WHITE,{ny = null})
		for y: float in [0.25,0.48]: s.box(minf(a.x,b.x)-0.015,y,minf(a.z,b.z)-0.015,maxf(a.x,b.x)+0.015,y+0.04,maxf(a.z,b.z)+0.015,Shaper.PAINT,WHITE)
		s.col(minf(a.x,b.x)-0.04,0.06,minf(a.z,b.z)-0.04,maxf(a.x,b.x)+0.04,0.66,maxf(a.z,b.z)+0.04)
	# 花架下的读书角：四根柱、一排木条、两张小长凳
	s.at(27.6,0.1,17.7)
	for x: float in [-2.0,2.0]:
		for z: float in [-0.95,0.95]: 
			s.solid_box(x-0.07,0,z-0.07,x+0.07,2.4,z+0.07,Shaper.WOOD,OAK)
	for z: float in [-0.95,0.95]: s.box(-2.4,2.4,z-0.06,2.4,2.55,z+0.06,Shaper.WOOD,OAK)
	for i in 13: s.box(-2.3+i*0.375,2.55,-1.35,-2.24+i*0.375,2.67,1.35,Shaper.WOOD,PINE)
	for i in 4:   # 顶上搭的彩布
		var x := -2.2+i*1.1
		s.quad(Vector3(x,2.7,-1.25),Vector3(x+1.05,2.7,-1.25),Vector3(x+1.05,2.7,1.25),Vector3(x,2.7,1.25),Vector3.UP,Shaper.CLOTH,(p[i] as Color).lerp(WHITE,0.3),PackedVector2Array(),0.1)
	for x: float in [-1.0,1.0]:
		s.solid_box(x-0.75,0.3,0.45,x+0.75,0.36,0.75,Shaper.WOOD,OAK)
		for e: float in [-0.6,0.6]: s.box(x+e-0.04,0,0.48,x+e+0.04,0.3,0.72,Shaper.PAINT,p[0])
	s.solid_box(-0.8,0,-0.85,0.8,0.85,-0.55,Shaper.VENEER,PINE)
	for j in 2: for i in 13: s.box(-0.72+i*0.11,0.1+j*0.38,-0.56,-0.63+i*0.11,0.36+j*0.38+0.04*sin(i*2.0),-0.535,Shaper.PAINT,p[(i+j)%4])
	s.pop()

# ───────── 花草 ─────────
static func plants(s: Shaper, t: Dictionary) -> void:
	var p: Array = t.p
	for i in 3:   # 窗台花箱
		for k: float in [-1.0,1.0]:
			for e in 7:
				s.at(ROOMS[i]+k*2.9-1.2+e*0.4,0.7,-3.63)
				Make.shrub(s,0.17,0.3,LEAFY,26,Color(Make.FLOWERS[(e+i)%5]))
				s.pop()
	# 铅笔墙里头一排矮灌木，东墙、南墙的绿篱
	for z: float in [4.0,5.2,6.4,16.5,17.7,18.9,20.1,21.3,22.5,-8.2,-9.4,-10.6,-11.8]:
		s.at(0.85,0.06,z)
		Make.shrub(s,0.52,0.7,Color("5a8a42"),105,Color(Make.FLOWERS[absi(int(z*3))%5]) if int(absf(z*2))%3 else Color(0,0,0,0))
		s.pop()
	for z: float in [-12.6,-10.4,-8.2,-6.0,-3.8]:
		s.at(34.6,0.06,z)
		Make.shrub(s,0.66,0.95,Color("4f7f3c"),130)
		s.pop()
	# 菜畦
	for i in 3:
		var c: Vector3 = BEDS[i]
		for j in 6:
			for k: float in [-0.32,0.32]:
				var z := c.z-1.5+j*0.6
				match i:
					0: s.at(c.x+k,0.32,z); s.cabbage(0,0); s.pop()
					1: s.at(c.x+k,0.34,z); s.tomato(0,0) if j%2==0 else s.scallion(0,0); s.pop()
					2: s.at(c.x+k,0.34,z); s.scallion(0,0) if j%2 else s.bush(0,0,0.2,0.35,18,LEAFY,3,Color("d8432f"),0.03); s.pop()
	for i in 4: s.sunflower(24.9+i*0.55,16.8 if i%2 else 17.1,-PI/2+0.4*i)
