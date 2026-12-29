extends RefCounted
## 一个场地几何合批，任务物件独立，使用项目已有城市材质和光照。
const INK := Color("3c4548")
const STEEL := Color("adb7b7")
const SOIL := Color("887a62")
const ROCK := Color("9b9184")
const WOOD := Color("a28a67")
const AQUA := Color("558694")
const GOLD := Color("d0a24c")
const WHITE := Color("e5e0d6")
const GREEN := Color("63885a")
const RED := Color("c55b49")
const Parts := preload("res://脚本/楼房细部.gd")

static func pad(s: Shaper,down: float,tint: Color,exit_side := 0) -> void:
	if down<-1.0:
		# 山地平台用当地石色的分段挡墙，顶部只留薄铺装；不把一整块高混凝土当悬空地板。
		s.solid_box(-7.4,down,-8.0,7.4,0.0,8.0,Shaper.PLAIN,ROCK)
		for k in ceili(-down/0.82):
			var yy := maxf(down,-0.36-k*0.82)
			for side: float in [-1,1]:
				s.box(-7.4,yy,side*8.0-0.015,7.4,yy+0.018,side*8.0+0.015,Shaper.PLAIN,ROCK.darkened(0.20))
				s.box(side*7.4-0.015,yy,-8.0,side*7.4+0.015,yy+0.018,8.0,Shaper.PLAIN,ROCK.darkened(0.20))
				for j in 7:
					var x := -6.7+j*2.0+(0.35 if k%2==0 else 0.0)
					s.box(x-0.01,yy,side*8.0-0.016,x+0.01,minf(yy+0.80,-0.17),side*8.0+0.016,Shaper.PLAIN,ROCK.darkened(0.15))
		s.box(-7.44,-0.14,-8.04,7.44,0.001,8.04,Shaper.SLAB,Color("9a9690"))
	else:
		s.solid_box(-7.4,minf(down,-0.13),-8.0,7.4,0.0,8.0,Shaper.SLAB,Color("9a9690"))
	for x: float in [-6,-4,-2,0,2,4,6]:
		s.box(x-0.014,0.001,-7.95,x+0.014,0.008,7.95,Shaper.PLAIN,Color("777971"))
	for z: float in [-6,-4,-2,0,2,4,6]:
		s.box(-7.3,0.002,z-0.014,7.3,0.009,z+0.014,Shaper.PLAIN,Color("777971"))
	for x: float in [-1.7,1.7]:
		s.box(x-0.025,0.011,3.3,x+0.025,0.014,7.94,Shaper.PAINT,Color("ded1a0"))
	# 两侧端部有矮防护栏，正前留宽开口，不封闭玩家。
	for side: float in [-1,1]:
		for z: float in [-7.5,-4.5,-1.5,1.5,4.5,7.5]:
			s.tube(Vector3(side*7.14,0,z),Vector3(side*7.14,0.92,z),0.032,0.032,8,Shaper.PAINT,tint)
		for span: Vector2 in ([Vector2(-7.5,-1.5),Vector2(1.5,7.5)] if side==exit_side else [Vector2(-7.5,7.5)]):
			for y: float in [0.4,0.89]: s.tube(Vector3(side*7.14,y,span.x),Vector3(side*7.14,y,span.y),0.027,0.027,8,Shaper.METAL,STEEL)
			s.col(side*7.14-0.05,0,span.x,side*7.14+0.05,0.92,span.y)

static func hut(s: Shaper,tint: Color,public: bool) -> void:
	# 班房在前侧左边，桌柜有碰撞，其他小物件保持脚下净空。
	s.solid_box(-6.72,0.02,3.10,-2.68,2.45,3.23,Shaper.PLASTER,WHITE)
	s.solid_box(-6.86,2.47,2.94,-2.56,2.65,5.78,Shaper.METAL,tint)
	for x: float in [-6.69,-2.70]:
		s.solid_box(x-0.055,0,5.54,x+0.055,2.48,5.65,Shaper.PAINT,tint.darkened(0.25))
		s.box(x-0.085,0.015,5.51,x+0.085,0.12,5.69,Shaper.METAL,INK)
	for j in 13:
		var x := -6.81+j*0.35
		s.tube(Vector3(x,2.66,2.98),Vector3(x,2.67,5.77),0.02,0.02,6,Shaper.METAL,tint.lightened(0.16))
	s.box(-6.86,2.42,5.70,-2.56,2.65,5.82,Shaper.PAINT,tint.darkened(0.3))
	s.box(-6.6,2.10,5.63,-2.80,2.31,5.71,Shaper.PAINT,Color("ece7d9"))
	s.solid_box(-5.87,0.04,4.64,-4.05,0.78,5.16,Shaper.VENEER,WOOD)
	s.box(-5.93,0.78,4.58,-3.99,0.84,5.22,Shaper.BOARD,Color("c9b58e"))
	s.box(-5.70,0.842,4.70,-5.37,0.863,4.98,Shaper.PLAIN,Color("d3d2c5"))
	for i in 7: s.box(-5.68,0.864,4.72+i*0.03,-5.40,0.865,4.725+i*0.03,Shaper.PLAIN,Color("80948e"))
	s.lathe(Vector3(-4.35,0.843,4.76),[[0.035,0],[0.047,0.08],[0.041,0.09],[0.036,0.09],[0.0,0.01]],12,Shaper.CERAMIC,Color("d6e1df"))
	# 实体座椅。
	s.box(-5.17,0.41,3.85,-4.73,0.46,4.27,Shaper.CLOTH,Color("5e7774"))
	for x: float in [-5.12,-4.78]:
		for z: float in [3.90,4.22]: s.tube(Vector3(x,0.02,z),Vector3(x,0.41,z),0.018,0.018,8,Shaper.SATIN_STEEL,STEEL)
	s.box(-5.17,0.66,3.86,-4.73,0.96,3.91,Shaper.CLOTH,Color("4c6665"))
	# 工服柜
	s.solid_box(-3.64,0.04,3.28,-2.92,1.88,3.88,Shaper.PAINT,tint.lightened(0.2))
	for j in 2:
		var x := -3.61+j*0.34
		s.box(x,0.09,3.88,x+0.315,1.83,3.90,Shaper.METAL,tint)
		s.path([Vector3(x+0.25,0.9,3.90),Vector3(x+0.25,0.9,3.94),Vector3(x+0.25,1.04,3.94),Vector3(x+0.25,1.04,3.90)],0.01,6,Shaper.CHROME,STEEL)
		for n in 6: s.box(x+0.05,1.51+n*0.035,3.902,x+0.24,1.52+n*0.035,3.908,Shaper.PLAIN,INK)
	# 墙面值班板。
	s.box(-5.55,1.24,3.231,-4.0,2.04,3.27,Shaper.VENEER,WOOD)
	s.box(-5.50,1.28,3.271,-4.05,1.99,3.279,Shaper.PLAIN,Color("d9ddce"))
	for j in 4:
		s.box(-5.42,1.32+j*0.15,3.280,-4.12,1.33+j*0.15,3.281,Shaper.PLAIN,Color("93a293"))
	var row := GREEN if public else GOLD
	for j in 3: s.box(-5.38+j*0.43,1.41,3.281,-5.35+j*0.43,1.92,3.284,Shaper.PAINT,row)

static func table(s: Shaper,tint: Color,half := 0.78) -> void:
	for x: float in [-half+0.06,half-0.06]:
		for z: float in [-0.43,0.43]: s.box(x-0.045,0.02,z-0.035,x+0.045,0.80,z+0.035,Shaper.SATIN_STEEL,STEEL)
	s.solid_box(-half,0.75,-0.50,half,0.83,0.50,Shaper.BOARD,Color("af9c7d"))
	s.box(-half,0.72,-0.505,half,0.76,-0.495,Shaper.PAINT,tint)
	s.box(-half,0.72,0.495,half,0.76,0.505,Shaper.PAINT,tint)
	s.box(-half+0.11,0.38,-0.45,half-0.11,0.42,0.45,Shaper.METAL,Color("969e99"))

static func canister(s: Shaper,p: Vector3,tint: Color,full := false) -> void:
	s.lathe(p,[[0.09,0],[0.115,0.03],[0.115,0.27],[0.082,0.295],[0.044,0.335],[0.052,0.348],[0.052,0.37],[0,0.37]],14,Shaper.GLOSS,tint if full else Color("dadfd7"))
	s.box(p.x-0.065,p.y+0.12,p.z+0.101,p.x+0.065,p.y+0.22,p.z+0.118,Shaper.PLAIN,WHITE)
	for j in 3: s.box(p.x-0.046,p.y+0.14+j*0.021,p.z+0.119,p.x+0.046,p.y+0.143+j*0.021,p.z+0.122,Shaper.PLAIN,tint)

static func stone(s: Shaper,p: Vector3,tint: Color,r: float,seed: int) -> void:
	s.at(p.x,p.y,p.z,seed*1.9)
	s.ell(Vector3.ZERO,Vector3(r,r*0.72,r*0.85),7,4,Shaper.PLAIN,tint)
	for j in 4:
		var a := seed*0.33+j*2.4
		s.ell(Vector3(cos(a)*r*0.69,sin(j*1.1)*r*0.28+0.10,sin(a)*r*0.63),Vector3(r*0.18,r*0.095,r*0.11),6,4,Shaper.SATIN_STEEL,tint.lightened(0.3))
	s.pop()

static func _ore_fragment(s: Shaper,p: Vector3,matrix: Color,ore: Color,r: float,seed_: int) -> void:
	s.at(p.x,p.y,p.z,seed_*1.63)
	s.hexa([
		Vector3(-r*0.73,0,-r*0.56),Vector3(r*0.89,0,-r*0.78),Vector3(r*0.64,0,r*0.57),Vector3(-r*0.52,0,r*0.79),
		Vector3(-r*0.57,r*1.05,-r*0.39),Vector3(r*0.39,r*0.83,-r*0.66),
		Vector3(r*0.56,r*0.65,r*0.45),Vector3(-r*0.71,r*0.50,r*0.45),
	],Shaper.EARTH,matrix)
	for j in 4:
		var x := r*(-0.29+0.19*j)
		s.ell(Vector3(x,r*(0.91-j*0.05),r*(-0.23+0.08*j)),Vector3(r*0.18,r*0.11,r*0.22),6,4,Shaper.SATIN_STEEL,ore,0.34)
	s.pop()

static func _adit_plaque(s: Shaper) -> void:
	s.box(-0.56,0.49,0.493,0.56,0.78,0.562,Shaper.WOOD,WOOD.darkened(0.31))
	s.box(-0.54,0.51,0.56,0.54,0.762,0.574,Shaper.PAINT,INK)
	for x: float in [-0.51,0.51]:
		s.tube(Vector3(x,0.726,0.572),Vector3(x,0.726,0.582),0.013,0.013,7,Shaper.SATIN_STEEL,STEEL,true)

static func sample(s: Shaper,kind: String,tint: Color) -> void:
	if kind.contains("桶"):
		var full := kind.contains("满")
		s.lathe(Vector3.ZERO,[[0.115,0],[0.155,0.255],[0.149,0.274],[0.135,0.274],[0.12,0.015]],18,Shaper.PAINT,AQUA)
		if full: s.tube(Vector3(0,0.229,0),Vector3(0,0.24,0),0.138,0.138,18,Shaper.GLOSS,Color("70b6c7"),true)
		var pts: Array[Vector3] = []
		for j in 13:
			var a := j*PI/12
			pts.append(Vector3(cos(a)*0.153,0.25+sin(a)*0.14,0))
		s.path(pts,0.008,8,Shaper.SATIN_STEEL,STEEL)
	elif kind.contains("瓶") or kind.contains("封装") or kind.contains("封样"):
		canister(s,Vector3.ZERO,tint,kind.contains("封装"))
	elif kind.contains("岩心"):
		s.tube(Vector3(-0.18,0.055,0),Vector3(0.18,0.055,0),0.052,0.052,12,Shaper.PLAIN,ROCK,true)
		for i in 3: s.tube(Vector3(-0.13+i*0.12,0.055,0),Vector3(-0.08+i*0.12,0.055,0),0.053,0.053,12,Shaper.PLAIN,[Color("bcaa8f"),Color("69706e"),tint][i])
	elif kind.contains("矿") or kind.contains("样块"):
		s.box(-0.18,0,-0.12,0.18,0.04,0.12,Shaper.WOOD,WOOD)
		for i in 3: stone(s,Vector3(-0.10+i*0.10,0.09,0.0),tint.lightened(0.12),0.072,i)
	elif kind.contains("杂物"):
		s.ell(Vector3(0,0.11,0),Vector3(0.15,0.13,0.14),11,7,Shaper.CLOTH,Color("6e7774"))
		s.path([Vector3(-0.05,0.21,0),Vector3(0,0.26,0),Vector3(0.05,0.21,0)],0.016,6,Shaper.CLOTH,INK)
	elif kind.contains("捞网") or kind.contains("夹持"):
		s.tube(Vector3(-0.25,0.03,0),Vector3(0.17,0.05,0),0.025,0.018,9,Shaper.WOOD,WOOD)
		var pts: Array[Vector3] = []
		for j in 17:
			var a := j*TAU/16
			pts.append(Vector3(0.20+cos(a)*0.10,0.05,sin(a)*0.10))
		s.path(pts,0.007,6,Shaper.SATIN_STEEL,STEEL)
		for k in 5: s.tube(Vector3(0.12+k*0.04,0.052,-0.06),Vector3(0.12+k*0.04,0.052,0.06),0.002,0.002,5,Shaper.METAL,STEEL)
	elif kind.contains("灯罩"):
		s.lathe(Vector3.ZERO,[[0.06,0],[0.085,0.03],[0.095,0.14],[0.07,0.20],[0.0,0.22]],14,Shaper.FROST,WHITE)
	else:
		# 纸质记录、方向卡、标牌：有厚度、有夹子和真实表线。
		s.box(-0.14,0,-0.19,0.14,0.028,0.19,Shaper.VENEER,WOOD)
		s.box(-0.128,0.03,-0.17,0.128,0.037,0.17,Shaper.PLAIN,WHITE)
		s.box(-0.07,0.037,-0.184,0.07,0.056,-0.145,Shaper.SATIN_STEEL,STEEL)
		for i in 6: s.box(-0.107,0.038,-0.113+i*0.04,0.107,0.04,-0.109+i*0.04,Shaper.PLAIN,tint)

static func scenic(s: Shaper,code: String,tint: Color) -> void:
	match code:
		"B3":
			# 围栏后的停用抽油机静态外形，前方只做安全观察。
			for x: float in [-5.85,5.6]:
				s.box(x-1.05,0,-7.65,x+1.05,0.14,-6.62,Shaper.CONCRETE,ROCK)
				s.path([Vector3(x-0.56,0.14,-7.22),Vector3(x,2.75,-7.22),Vector3(x+0.56,0.14,-7.22)],0.095,7,Shaper.METAL,tint)
				s.path([Vector3(x-1.12,2.39,-7.22),Vector3(x+0.85,2.78,-7.22)],0.14,7,Shaper.PAINT,GOLD)
				s.ell(Vector3(x+1.03,2.55,-7.22),Vector3(0.32,0.41,0.20),12,7,Shaper.METAL,tint)
				s.tube(Vector3(x+1.03,0.5,-7.22),Vector3(x+1.03,2.31,-7.22),0.045,0.045,8,Shaper.SATIN_STEEL,STEEL)
				s.lathe(Vector3(x,0,-5.82),[[0.58,0],[0.58,1.4],[0.5,1.63],[0,1.65]],16,Shaper.METAL,Color("a0a6a4"))
		"B5":
			# 可从前后走进走出的短展巷，不对真实山体做开挖。
			for side: float in [-1,1]:
				s.col(-3.8+side*1.30-0.17,0,-7.95,-3.8+side*1.30+0.17,2.55,-2.95)
			s.solid_box(-5.08,2.55,-7.95,-2.52,2.82,-2.95,Shaper.EARTH,ROCK.darkened(0.33))
			for z: float in [-3.10,-4.60,-6.15,-7.75]:
				for x: float in [-4.93,-2.67]: s.box(x-0.07,0,z-0.07,x+0.07,2.53,z+0.07,Shaper.WOOD,WOOD)
				s.box(-5.0,2.39,z-0.08,-2.6,2.52,z+0.08,Shaper.WOOD,WOOD)
				Parts.lit(s,-3.99,2.32,z-0.06,-3.61,2.38,z+0.06,Color("f3ddb2"),1.4)
			for x: float in [-4.18,-3.42]: s.box(x-0.016,0.012,-7.86,x+0.016,0.035,-2.80,Shaper.METAL,STEEL)
		"B6":
			# 退役钻探展示塔，不含现实机器控制。
			for k in 4:
				var x := 4.6+(-0.56 if k%2==0 else 0.56)
				var z := -7.0+(-0.59 if k<2 else 0.59)
				s.path([Vector3(x,0,z),Vector3(4.6+(x-4.6)*0.18,5.1,-7+(z+7)*0.18)],0.05,6,Shaper.METAL,GOLD)
			for j in 5:
				var w := lerpf(0.56,0.12,j/5.0)
				s.box(4.6-w,j,-7.03,4.6+w,j+0.035,-6.97,Shaper.METAL,tint)
			s.box(4.05,0,-7.55,5.15,0.15,-6.45,Shaper.CONCRETE,ROCK)
		"B7":
			for x: float in [-5.0,5.0]:
				s.lathe(Vector3(x,0,-7.0),[[0.95,0],[0.95,0.32],[0.89,0.38],[0.78,0.38],[0.78,0.20],[0,0.20]],20,Shaper.BRICK,ROCK)
				s.tube(Vector3(x,0.21,-7),Vector3(x,0.25,-7),0.75,0.75,24,Shaper.GLOSS,AQUA,true)
				for k in 5: stone(s,Vector3(x+cos(k*TAU/5)*0.82,0.39,-7+sin(k*TAU/5)*0.82),ROCK,0.16,k)
		"N3":
			for x: float in [-5,0,5]:
				s.solid_box(x-0.9,0,-7.6,x+0.9,0.44,-6.6,Shaper.CONCRETE,ROCK)
				s.box(x-0.72,0.44,-7.42,x+0.72,0.46,-6.78,Shaper.GLOSS,AQUA)
				for side: float in [-1,1]: s.box(x+side*0.83-0.08,0.43,-7.6,x+side*0.83+0.08,0.65,-6.6,Shaper.CONCRETE,ROCK)
		"N4":
			for x: float in [-5.9,0,5.9]:
				s.box(x-0.46,0,-7.72,x+0.46,0.12,-6.78,Shaper.KERB,ROCK)
				s.box(x-0.36,0.14,-7.62,x+0.36,0.45,-6.88,Shaper.PAINT,tint)
				for j in 5: s.box(x-0.31+j*0.13,0.18,-6.875,x-0.23+j*0.13,0.40,-6.87,Shaper.PAINT,GOLD if j%2==0 else INK)
		"N5":
			for x: float in [-5.7,5.7]:
				s.box(x-0.25,0,-7.55,x+0.25,2.6,-7.05,Shaper.WOOD,Color("865e48"))
				s.ell(Vector3(x,2.13,-6.97),Vector3(0.24,0.30,0.22),13,8,Shaper.CLOTH,RED)
			s.box(-6.1,2.55,-7.6,6.1,2.76,-7.0,Shaper.PAINT,Color("664a37"))
			for x: float in [-5.0,5.0]:
				s.box(x-0.7,0,-6.62,x+0.7,0.43,-6.19,Shaper.WOOD,WOOD)
				s.box(x-0.7,0.79,-6.66,x+0.7,0.92,-6.60,Shaper.VENEER,WOOD)

static func target(s: Shaper,code: String,i: int,ok: bool,tint: Color) -> void:
	# 每台设备状态可见（全部实体，无填表），不同工单有对应工作对象。
	if code=="N4" and i==0:
		s.lathe(Vector3.ZERO,[[0.18,0],[0.18,0.11],[0.10,0.20],[0.055,0.32],[0.055,2.22],[0.10,2.29]],12,Shaper.SATIN_STEEL,STEEL)
		s.box(-0.24,2.23,-0.16,0.24,2.50,0.16,Shaper.METAL,INK)
		if ok: Parts.lit(s,-0.18,2.22,-0.125,0.18,2.36,0.125,Color("ffe9b5"),2.1)
		else: s.box(-0.18,2.22,-0.125,0.18,2.28,0.125,Shaper.FROST,Color("757a77"))
		return
	if code=="N4" and i==1:
		s.tube(Vector3(0.0,0,0),Vector3(0.0,0.035,0),0.61,0.61,18,Shaper.CONCRETE,ROCK,true)
		s.tube(Vector3(0,0.036,0),Vector3(0,0.065,0),0.43,0.43,18,Shaper.METAL,INK,true)
		s.at(0.0 if ok else 0.24,0.065 if ok else 0.12,0.0,0.0 if ok else 0.45)
		s.tube(Vector3.ZERO,Vector3(0,0.037,0),0.42,0.42,20,Shaper.METAL,STEEL,true)
		for j in 7: s.box(-0.24,0.039,-0.27+j*0.078,0.24,0.049,-0.255+j*0.078,Shaper.PLAIN,INK)
		s.pop()
		return
	if (code=="N4" and i==2) or (code=="N5" and i>0) or (code=="N3" and i==2):
		s.tube(Vector3.ZERO,Vector3(0,1.62,0),0.055,0.055,10,Shaper.SATIN_STEEL,STEEL)
		s.at(0,0,0,0.0 if ok else 0.30)
		s.box(-0.55,1.08,-0.03,0.55,1.60,0.04,Shaper.PAINT,tint)
		s.box(-0.50,1.13,0.042,0.50,1.55,0.045,Shaper.PLAIN,WHITE)
		var c := GREEN if ok else RED
		for x: float in [-0.40,-0.10,0.20]: s.box(x,1.22,0.046,x+0.20,1.41,0.05,Shaper.PAINT,c)
		s.pop()
		return
	if (code=="N3" and i==0) or (code=="B6" and i==1):
		s.solid_box(-0.89,0,-0.57,0.89,0.20,0.57,Shaper.CONCRETE,ROCK)
		var water := 0.30 if code=="B6" and ok else 0.37
		s.box(-0.78,water,-0.46,0.78,water+0.016,0.46,Shaper.GLOSS,AQUA if ok else Color("798e84"))
		for x: float in [-0.89,0.73]: s.box(x,0.20,-0.57,x+0.16,0.56,0.57,Shaper.CONCRETE,ROCK)
		if not ok:
			for j in 5: s.box(-0.61+j*0.27,0.393,-0.20+sin(j*2.4)*0.1,-0.45+j*0.27,0.424,-0.10+sin(j*2.4)*0.1,Shaper.PLAIN,[Color("e0d5bc"),Color("ad815e")][j%2])
		return
	if code=="B7" and i==0 or code=="N3" and i==1:
		table(s,tint)
		s.lathe(Vector3(0,0.83,0),[[0.23,0],[0.26,0.03],[0.23,0.13],[0.21,0.13],[0.0,0.04]],16,Shaper.SATIN_STEEL,STEEL)
		s.path([Vector3(-0.18,0.86,-0.19),Vector3(-0.18,1.34,-0.19),Vector3(0.0,1.34,0),Vector3(0,1.20,0)],0.028,8,Shaper.CHROME,STEEL)
		if ok:
			s.tube(Vector3(0,0.93,0),Vector3(0,0.96,0),0.17,0.17,16,Shaper.GLOSS,Color("73b5c1"),true)
		return
	if code=="B5" and i==0:
		table(s,tint,0.57)
		_adit_plaque(s)
		for j in 4:
			_ore_fragment(s,Vector3(-0.42+j*0.27,0.835,-0.05),Color("565a4f"),Color("6c9575") if not ok or j<3 else Color("a8895f"),0.145,j)
		if ok: s.box(-0.49,0.84,0.15,0.5,0.91,0.42,Shaper.WOOD,WOOD)
		return
	if code=="B4" and i==1:
		# 停放矿斗的车身、轮组及真实方向/状态铭牌，不可开动的安全样本。
		for x: float in [-0.38,0.38]:
			s.box(x-0.022,0.014,-0.80,x+0.022,0.035,0.80,Shaper.METAL,STEEL)
			for z in [-0.37,0.37]:
				s.tube(Vector3(x-0.06,0.17,z),Vector3(x+0.06,0.17,z),0.14,0.14,12,Shaper.METAL,INK,true)
				s.tube(Vector3(x-0.07,0.17,z),Vector3(x+0.07,0.17,z),0.07,0.07,10,Shaper.SATIN_STEEL,STEEL,true)
		for z: float in [-0.72,-0.36,0.0,0.36,0.72]: s.box(-0.65,0,z-0.06,0.65,0.015,z+0.06,Shaper.WOOD,WOOD)
		s.box(-0.57,0.28,-0.54,0.57,0.34,0.54,Shaper.METAL,INK)
		for x: float in [-0.56,0.47]: s.box(x,0.34,-0.54,x+0.09,0.83,0.54,Shaper.METAL,tint)
		for z: float in [-0.54,0.45]: s.box(-0.56,0.34,z,0.56,0.83,z+0.09,Shaper.METAL,tint)
		for j in 5: stone(s,Vector3(-0.36+j*0.18,0.49,sin(j*2.2)*0.21),ROCK,0.17,j)
		s.box(-0.47,0.67,0.55,0.47,0.99,0.60,Shaper.PAINT,GREEN if ok else RED)
		return
	if code=="B7" and i==1:
		# 观察示意池与非操作性温度状态牌。
		s.lathe(Vector3.ZERO,[[0.52,0],[0.67,0.22],[0.66,0.39],[0.57,0.43],[0.46,0.43],[0.44,0.13],[0,0.13]],22,Shaper.BRICK,ROCK)
		s.tube(Vector3(0,0.30,0),Vector3(0,0.316,0),0.51,0.51,20,Shaper.GLOSS,AQUA,true)
		s.tube(Vector3(0,0.35,-0.38),Vector3(0,1.35,-0.38),0.04,0.04,8,Shaper.SATIN_STEEL,STEEL)
		s.box(-0.26,0.88,-0.39,0.26,1.49,-0.31,Shaper.SATIN_STEEL,STEEL)
		s.box(-0.21,0.96,-0.30,0.21,1.43,-0.285,Shaper.PLAIN,WHITE)
		for j in 6: s.box(-0.15,1.0+j*0.058,-0.283,-0.06,1.008+j*0.058,-0.280,Shaper.PLAIN,INK)
		s.box(0.00,1.02,-0.283,0.08,1.32 if ok else 1.17,-0.280,Shaper.PAINT,GREEN if ok else GOLD)
		return
	if code=="B4" or code=="B5" or code=="B6" and i==0:
		table(s,tint)
		if code=="B5": _adit_plaque(s)
		for j in 3:
			var v := Vector3(-0.54+j*0.54,0.88,0)
			s.box(v.x-0.24,0.84,-0.28,v.x+0.24,0.88,0.28,Shaper.WOOD,WOOD)
			if code=="B6": s.tube(v+Vector3(-0.20,0.04,0),v+Vector3(0.20,0.04,0),0.063,0.063,12,Shaper.PLAIN,[ROCK,Color("63716b"),Color("b09b7b")][j],true)
			elif code=="B5": _ore_fragment(s,v,Color("5a5350"),Color("bb9a51"),0.17,j)
			else: stone(s,v+Vector3.UP*0.14,[ROCK,Color("a18b55"),Color("6b776c")][j],0.19,j)
			if ok: s.box(v.x-0.20,0.89,0.24,v.x+0.20,0.95,0.27,Shaper.PAINT,GREEN)
		return
	if code=="N5" and i==0:
		s.box(-0.75,0.0,-0.42,0.75,0.05,0.42,Shaper.SLAB,ROCK)
		for j in (0 if ok else 6):
			var x := -0.58+j*0.22
			s.box(x,0.055,0.12*sin(j),x+0.13,0.073,0.12*sin(j)+0.08,Shaper.PLAIN,Color("bda881") if j%2 else WHITE)
		if ok: s.lathe(Vector3(0,0.054,0),[[0.12,0],[0.15,0.48],[0.13,0.50]],14,Shaper.PAINT,GREEN)
		return
	# 隔离巡检仪表台/样品架：指示状态和封装瓶数真正变化。
	table(s,tint)
	s.box(-0.55,0.83,-0.38,0.55,1.46,-0.22,Shaper.SATIN_STEEL,STEEL)
	s.box(-0.48,0.92,-0.22,0.48,1.38,-0.207,Shaper.GLOSS,INK)
	for x: float in [-0.32,0,0.32]:
		s.tube(Vector3(x,1.26,-0.21),Vector3(x,1.26,-0.19),0.078,0.078,14,Shaper.PAINT,WHITE,true)
		Parts.lit(s,x-0.036,1.07,-0.205,x+0.036,1.115,-0.19,GREEN if ok else RED,1.6)
	for j in (3 if ok else 1): canister(s,Vector3(-0.34+j*0.34,0.83,0.20),tint,ok)
