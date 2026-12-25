extends RefCounted
## 附属医院的院子：落客环岛、急诊坡台、停车场通道、康复花园。只管画，坐标是医院自己的：大门朝 +Z，院门在 z=46。
const Parts := preload("res://脚本/楼房细部.gd")
const Garden := preload("res://脚本/公园造型.gd")
const Trees := preload("res://脚本/树木.gd")
const ROAD := Color("45484b")
const LINE := Color("d8d8d0")
const STONE := Color("a39c8f")
const DARK := Color("3a4145")
const ALU := Color("c9ced0")
const RED := Color("b8323c")
const HEART := Vector2(0,26.2)   ## 环岛正中
const TREES := [[-23,19,.9],[-24,29.5,1.0],[24.5,31,1.05],[29.5,-5,1.0],[43,-4,.95],[42.5,14,1.1],[30,24.5,.95],[41.5,26,1.05],[-28,-14,1.0],[28.5,8.5,.85]]
const LAMPS := [Vector2(-12.6,31.5),Vector2(12.6,31.5),Vector2(-21.5,17),Vector2(24.3,17.5),Vector2(33,17),Vector2(39,1.5)]
const PATH := [Vector2(26,20),Vector2(31.5,19),Vector2(36,14.5),Vector2(36,5),Vector2(33,-1),Vector2(34.5,-7)]

static func _ring(r: Vector2) -> PackedVector2Array:
	var line := PackedVector2Array()
	for i in 73: line.append(HEART+Vector2(cos(i*TAU/72),sin(i*TAU/72))*r)
	return line

static func roads(s: Shaper) -> void:
	var ring := _ring(Vector2(15.0,7.9))
	var side := Garden.sides_of(ring,true)
	Garden.ribbon(s,ring,side,-2.9,2.9,.1,Shaper.CONCRETE,ROAD)
	for k: float in [-1.0,1.0]: Garden.ribbon(s,ring,side,k*2.68-.06,k*2.68+.06,.106,Shaper.PLAIN,LINE)
	s.box(-4,.07,36.2,4,.1,46,Shaper.CONCRETE,ROAD)
	for i in 5: s.box(-.07,.1,37.6+i*1.75,.07,.106,38.6+i*1.75,Shaper.PLAIN,Color("d3a94a"))
	for k: float in [-1.0,1.0]: s.box(k*3.8-.06,.1,36.8,k*3.8+.06,.106,46,Shaper.PLAIN,LINE)
	# 往西通停车场
	var lane := Garden.smooth([Vector2(-15,27),Vector2(-24,24),Vector2(-34.4,22),Vector2(-34.4,-32)],false,1.5)
	Garden.ribbon(s,lane,Garden.sides_of(lane,false),-2.6,2.6,.098,Shaper.CONCRETE,ROAD)
	for i in 14: s.box(-34.46,.1,-29+i*3.4,-34.34,.105,-27.4+i*3.4,Shaper.PLAIN,LINE)
	# 门前斑马线和落客区
	for i in 7: s.box(-2.45+i*.75,.1,15.65,-2.05+i*.75,.107,20.9,Shaper.PLAIN,LINE)
	for k: float in [-1.0,1.0]: _arrow(s,k*8.6,19.0+.55,PI/2)
	# 急诊坡台：地面刷红，只停救护车
	s.box(14,.07,15,23.4,.103,25.6,Shaper.CONCRETE,ROAD)
	s.box(16.9,.1,15.3,20.4,.106,22.2,Shaper.PLAIN,Color("9c3b3c"))
	for x: float in [16.84,20.34]: s.box(x,.1,15.3,x+.12,.108,22.2,Shaper.PLAIN,LINE)
	s.box(16.84,.1,22.1,20.46,.108,22.22,Shaper.PLAIN,LINE)

static func _arrow(s: Shaper,x: float,z: float,yaw: float) -> void:
	s.at(x,.1,z,yaw)
	s.box(-.07,0,-.8,.07,.007,.7,Shaper.PLAIN,LINE)
	s.hexa([Vector3(-.3,0,-.7),Vector3(.3,0,-.7),Vector3(.02,0,-1.5),Vector3(-.02,0,-1.5),Vector3(-.3,.007,-.7),Vector3(.3,.007,-.7),Vector3(.02,.007,-1.5),Vector3(-.02,.007,-1.5)],Shaper.PLAIN,LINE)
	s.pop()

## 环岛：草坪、路缘、花和灌木，朝院门立一块院名石
static func island(s: Shaper) -> void:
	var ring := _ring(Vector2(12.0,4.9))
	for i in 72:
		var a := ring[i]
		var b := ring[i+1]
		for p: Vector2 in [HEART,a,b]: s.v(Vector3(p.x,.1,p.y),Vector3.UP,Color("6f8f4c"),Shaper.LAWN)
	Garden.kerb(s,ring,Garden.sides_of(ring,true),0,.16,.2,Color("b7b2a7"),func(_i,_k): return false)
	s.solid_box(-3.7,.08,27.6,3.7,.3,28.7,Shaper.QUARTZ,Color("5a5f62"))
	s.solid_box(-3.5,.3,27.75,3.5,1.72,28.45,Shaper.CONCRETE,Color("b3aa9a"))
	s.box(-3.56,1.72,27.7,3.56,1.8,28.5,Shaper.QUARTZ,Color("6c6a64"))
	for q in [[-.07,-.24,.07,.24],[-.24,-.07,.24,.07]]: Parts.lit(s,-3.0+q[0],1.0+q[1],28.45,-3.0+q[2],1.0+q[3],28.49,RED,.7,Shaper.SCREEN)
	for q in [[0,30,2.4],[-6.4,27.4,1.7],[6.4,27.4,1.7]]:
		s.at(q[0],.1,q[1])
		_flowers(s,q[2],int(q[1])+int(q[0]))
		s.pop()
	for i in 9:
		var a := lerpf(PI*1.12,PI*1.88,i/8.0)
		s.at(cos(a)*10.2,.08,HEART.y+sin(a)*3.7)
		Garden.shrub(s,.52,.72,Color("4f7a45") if i%2 else Color("3f6a44"),190)
		s.pop()
	# 旗杆
	s.solid_box(-.7,.08,23.5,.7,.42,24.9,Shaper.QUARTZ,Color("8c8a84"))
	s.tube(Vector3(0,.42,24.2),Vector3(0,11.6,24.2),.07,.045,14,Shaper.CHROME,ALU)
	s.ell(Vector3(0,11.68,24.2),Vector3.ONE*.1,14,8,Shaper.GLOSS,Color("d9b25c"))
	s.col(-.08,.4,24.12,.08,9,24.28)

## 一片贴地的花，不带石沿
static func _flowers(s: Shaper,half: float,seed_id: int) -> void:
	s.box(-half,0,-.5,half,.04,.5,Shaper.SOIL,Color("5b4431"))
	for j in 4:
		var tint := Color(Garden.FLOWERS[(j+absi(seed_id))%Garden.FLOWERS.size()])
		for i in roundi(half*2/.2):
			var o := Vector3(-half+.1+i*.2+s.rnd(-.05,.05),.03,-.38+j*.25+s.rnd(-.05,.05))
			for k in 4: s.leaf(o,Vector3(cos(k*2.4),s.rnd(.4,1.0),sin(k*2.4)),s.rnd(.12,.18),.06,s.vary(Color("4d7d38"),.2),.1,1)
			for k in 2: Garden.blossom(s,o+Vector3(s.rnd(-.07,.07),s.rnd(.18,.27),s.rnd(-.07,.07)),Vector3(s.rnd(-.4,.4),1,s.rnd(-.4,.4)).normalized(),s.rnd(.06,.08),s.vary(tint,.12))

## 东边的康复花园：草坪、弯弯的步道、亭子、长椅
static func garden(s: Shaper) -> void:
	s.box(26.6,.07,-9,45.6,.1,29.5,Shaper.LAWN,Color("6f8f4c"))
	for q in [[26.5,-9.1,45.7,-8.95],[26.5,29.45,45.7,29.6],[26.5,-9,26.65,18.4],[26.5,21.6,26.65,29.5],[45.55,-9,45.7,29.5]]: s.box(q[0],.06,q[1],q[2],.19,q[3],Shaper.KERB,Color("b7b2a7"))
	var line := Garden.smooth(PATH,false,1.0)
	Garden.ribbon(s,line,Garden.sides_of(line,false),-.95,.95,.112,Shaper.SLAB,Color("b9b0a0"))
	s.at(39.6,.08,7.6,-PI/2)
	Garden.pavilion(s,2.3,[0])
	s.pop()
	for q in [[33.7,12.6,.9],[38.2,15.5,-1.9],[31.0,1.5,1.3]]:
		s.at(q[0],.1,q[1],q[2])
		Garden.bench(s)
		s.col(-.95,0,-.36,.95,.86,.26)
		s.pop()
	for q in [[33.8,17.0],[24.9,14.2]]:
		s.at(q[0],.09,q[1])
		Garden.bin(s)
		s.col(-.56,0,-.24,.54,.92,.24)
		s.pop()
	var n := 0
	for q in [[28,26],[29.2,27],[33,27.4],[37,27.8],[44,21],[44.2,9.5],[44,3],[28.2,14],[28,2.6],[38.6,-7],[30.8,-7.2],[36.5,24.6]]:
		n += 1
		s.at(q[0],.08,q[1])
		Garden.shrub(s,.62,.86,Color("4f7a45") if n%2 else Color("5d8547"),220,Color(Garden.FLOWERS[n%5]) if n%3==0 else Color(0,0,0,0))
		s.pop()

## 门前台面上的东西：挡车柱、花箱、自行车架、急诊灯箱、导向牌
static func front(s: Shaper) -> void:
	for x: float in [-8.0,-6.4,-4.8,-3.2,3.2,4.8,6.4,8.0]:
		s.tube(Vector3(x,.08,14.7),Vector3(x,.86,14.7),.075,.075,14,Shaper.CHROME,ALU,true)
		s.tube(Vector3(x,.68,14.7),Vector3(x,.76,14.7),.078,.078,14,Shaper.PLAIN,Color("e0a83c"))
		s.col(x-.08,.08,14.62,x+.08,.9,14.78)
	for q in [[-16.0,3.9]]:
		var x: float = q[0]
		var w: float = q[1]
		s.solid_box(x-w,.08,12.9,x+w,.55,14.3,Shaper.QUARTZ,Color("77766f"))
		s.box(x-w-.05,.55,12.85,x+w+.05,.63,14.35,Shaper.WOOD,Color("a9784a"))
		s.box(x-w+.15,.63,13.05,x+w-.15,.66,14.15,Shaper.SOIL,Color("5b4431"))
		for i in 8:
			s.at(x-w+.65+i*.93,.6,13.6)
			Garden.shrub(s,.5,.7,Color("4f7a45") if i%2 else Color("3f6a44"),190,Color("d8d2e6") if i%3==1 else Color(0,0,0,0))
			s.pop()
	# 自行车架
	for i in 7: s.path([Vector3(-24.2+i*.7,.08,16.9),Vector3(-24.2+i*.7,.82,16.9),Vector3(-24.2+i*.7,.82,17.6),Vector3(-24.2+i*.7,.08,17.6)],.022,8,Shaper.CHROME,ALU)
	s.col(-24.3,.08,16.85,-19.9,.85,17.65)
	# 急诊：红灯箱雨棚、两根细柱
	s.box(16.2,3.3,10.2,21.1,3.42,13.3,Shaper.GLOSS,Color("d3cfc5"))
	s.box(16.3,3.27,10.3,21.0,3.3,13.2,Shaper.VENEER,Color("d2ad7f"))
	Parts.lit(s,16.15,3.24,13.2,21.15,3.98,13.36,RED,.62,Shaper.SCREEN)
	for x: float in [16.15,21.01]: s.box(x,3.24,10.2,x+.14,3.98,13.2,Shaper.GLOSS,RED)
	for x: float in [16.6,20.7]:
		s.tube(Vector3(x,.08,12.9),Vector3(x,3.3,12.9),.09,.09,18,Shaper.CHROME,ALU)
		s.col(x-.1,.08,12.8,x+.1,3.3,13.0)
		Parts.lit(s,x-.35,3.25,11.4,x+.35,3.28,11.7,Color("fff3dc"),1.8)
	# 进门前的导向柱
	s.solid_box(9.9,.08,16.9,11.1,2.7,17.12,Shaper.GLOSS,DARK)
	s.box(9.9,2.3,17.12,11.1,2.7,17.14,Shaper.GLOSS,Color("12777a"))
	for i in 4: s.box(10.0,1.86-i*.4,17.12,10.26,2.12-i*.4,17.135,Shaper.PLAIN,[Color("12777a"),RED,Color("6b8f4a"),Color("d79545")][i])

static func lamp(s: Shaper) -> void:
	for q: Vector2 in LAMPS:
		s.at(q.x,.08,q.y)
		Garden.lamp(s)
		s.col(-.15,0,-.15,.15,3,.15)
		s.pop()
