extends RefCounted
## C1–C9：按真实车间的功能区分材质、设备形态与操作位。
## 保留厂子原有互动坐标、交通、窗门、装卸位。细部并入原有合批网格，不逐个生成实体。
const F := 0.06
const TOP := 0.96
const Z := -31.0
const STEEL := Color("bbc5c8")
const DARK := Color("313b42")
const YELLOW := Color("e2b33f")
const WHITE := Color("e7eae5")
const PARTS := preload("res://脚本/楼房细部.gd")
const QC := Vector3(-3.8,F,-47.1)
const SAMPLE := Vector3(-5.3,F+0.93,-47.0)
const CHECK := Vector3(-3.8,F+0.93,-47.0)
const PASS := Vector3(-2.62,F+0.93,-47.0)
const REJECT := Vector3(-1.38,F+0.93,-47.0)
# 只用于游戏的示意检验数值，不是实际行业标准。
const DATA := {
	"奶":["封盖样件","盖口偏差","mm",0.0,0.8,Color("94b8bd"),Color("b5d6d9"),"灌装 · 冷链"],
	"月饼":["包装样品","重量", "g",95.0,105.0,Color("c6a885"),Color("ece2be"),"成型 · 烘焙"],
	"毛衣":["缝制样片","袖口宽度","cm",18.0,20.0,Color("b1a69c"),Color("fde1b0"),"纺纱 · 缝制"],
	"木板":["板件样品","厚度","mm",17.0,19.0,Color("ac9c84"),Color("ffe1aa"),"备料 · 木作"],
	"砌块":["成型样块","长度","cm",38.5,39.5,Color("969b97"),Color("dbdfec"),"成型 · 养护"],
	"轴":["车制样轴","直径","mm",19.8,20.2,Color("82948e"),Color("d8e7ec"),"车削 · 量检"],
	"书":["印刷样张","装订偏差","mm",0.0,1.0,Color("9ba3ae"),Color("f9e9c7"),"印刷 · 装订"],
	"药板":["模拟外包装","封边偏差","mm",0.0,0.6,Color("b1cac6"),Color("d1edff"),"洁净观察 · 外包装"],
	"电路板":["民用板卡样件","灯检得分","分",90.0,100.0,Color("7fa5b0"),Color("d4edff"),"装配 · 灯检"]
}

static func palette(make: String) -> Array:
	return DATA[make]

static func b(s: Shaper, p: Vector3, size: Vector3, mat: int, c: Color, solid := false) -> void:
	var a := p-size*0.5
	var e := p+size*0.5
	if solid: s.solid_box(a.x,a.y,a.z,e.x,e.y,e.z,mat,c)
	else: s.box(a.x,a.y,a.z,e.x,e.y,e.z,mat,c)

static func tube(s: Shaper, a: Vector3, e: Vector3, r: float, c := STEEL) -> void:
	s.tube(a,e,r,r,12,Shaper.INDUSTRIAL_STEEL,c,true)

static func outer(s: Shaper, p: Dictionary) -> void:
	var tint: Color = p.tint
	# 踢脚基座、竖肋、上檐和门楣有阴影层次；不改窗洞。
	for x: float in [-21.8,-5.4,1.6,10.1,21.8]:
		b(s,Vector3(x,3.8,-19.79),Vector3(0.24,7.45,0.19),Shaper.INDUSTRIAL_PAINT,tint.darkened(0.25))
	for k in 9:
		var x := -20.6+k*4.7
		b(s,Vector3(x+1.5,6.33,-19.76),Vector3(3.3,0.14,0.28),Shaper.METAL,DARK)
		b(s,Vector3(x+1.5,4.38,-19.76),Vector3(3.3,0.13,0.27),Shaper.INDUSTRIAL_STEEL,STEEL)
	b(s,Vector3(8,8.02,-19.57),Vector3(17.0,1.18,0.13),Shaper.INDUSTRIAL_PAINT,tint.darkened(0.18))
	for x: float in [-3.9,0.34,12.0,13.3]:
		for y: float in [0.35,0.75]:
			b(s,Vector3(x,y,-19.69),Vector3(0.19,0.25,0.15),Shaper.INDUSTRIAL_PAINT,YELLOW)
	# 道面接缝、装卸警示、路边排水沟，纹理避免纯色大平面。
	for z: float in [-6,-12,-18,-24,-30,-36,-48,-54]:
		b(s,Vector3(32,F+0.013,z),Vector3(11.8,0.012,0.055),Shaper.PLAIN,Color("555c5b"))
	for k in 12:
		b(s,Vector3(-23.9,F+0.013,-4.0-k*4.0),Vector3(0.28,0.015,0.54),Shaper.METAL,DARK)
	for k in 9:
		b(s,Vector3(-3.3+k*0.78,F+0.013,-16.4),Vector3(0.48,0.012,1.9),Shaper.INDUSTRIAL_PAINT,WHITE)
	for z: float in [-45.7,-38.3]:
		for k in 9:
			b(s,Vector3(23.0+k*1.18,F+0.016,z),Vector3(0.6,0.015,0.18),Shaper.INDUSTRIAL_PAINT,YELLOW)

static func hall(s: Shaper, p: Dictionary) -> void:
	var make: String = p.make
	var tint: Color = p.tint
	var colors := palette(make)
	# 独立工作区地面、车间检修带、不同颜色的墙裙。
	for q in [[-21.65,-34.5,-15.95,-27.1],[-19.0,-49.65,-5.9,-45.5],[-5.7,-49.65,-0.6,-45.5]]:
		s.box(q[0],F+0.016,q[1],q[2],F+0.02,q[3],Shaper.FLOOR_TILE,colors[5])
	for x: float in [-21.6,-15.9,-5.8,-0.6]:
		b(s,Vector3(x,F+0.029,-47.63),Vector3(0.065,0.012,4.05),Shaper.INDUSTRIAL_PAINT,YELLOW)
	for x: float in [-19,-15,-11,-7,-3,1,5]:
		b(s,Vector3(x,0.076,-35.95),Vector3(0.42,0.014,0.08),Shaper.INDUSTRIAL_PAINT,WHITE)
	# 设备走线悬空；灯罩和吊杆，柱脚不占通道。
	for z: float in [-47.8,-40,-31.4]:
		for x: float in [-17,-9,-1,12,18]:
			b(s,Vector3(x,6.65,z),Vector3(2.6,0.14,0.52),Shaper.INDUSTRIAL_PAINT,DARK)
			b(s,Vector3(x,6.59,z),Vector3(2.43,0.045,0.43),Shaper.INDUSTRIAL_STEEL,STEEL)
			for dx: float in [-0.9,0.9]: tube(s,Vector3(x+dx,6.72,z),Vector3(x+dx,7.34,z),0.025)
	for x: float in [-21.62,7.58]:
		for z: float in [-48.0,-42.4,-36.4,-28.4]:
			b(s,Vector3(x,3.7,z),Vector3(0.25,7.1,0.18),Shaper.INDUSTRIAL_PAINT,tint.darkened(0.38))
			b(s,Vector3(x,0.47,z),Vector3(0.31,0.8,0.25),Shaper.INDUSTRIAL_PAINT,YELLOW)
	tube(s,Vector3(-21.4,5.9,-49.5),Vector3(-21.4,5.9,-27.0),0.1,tint.lightened(0.25))
	tube(s,Vector3(7.5,5.9,-49.5),Vector3(7.5,5.9,-27.0),0.1,tint.lightened(0.25))
	# 输送机的横辊、支撑、护沿和电机箱。
	for i in 49:
		var x := -18.8+i*0.485
		if not i in range(20,27): tube(s,Vector3(x,TOP+0.014,Z-0.32),Vector3(x,TOP+0.014,Z+0.32),0.027,DARK.lightened(0.22))
	for x: float in [-18.5,-15,-10,-6,-2,3.8]:
		b(s,Vector3(x,0.44,Z),Vector3(0.36,0.12,0.75),Shaper.METAL,DARK)
		b(s,Vector3(x,0.58,Z-0.47),Vector3(0.42,0.3,0.2),Shaper.INDUSTRIAL_PAINT,tint)
		for j in 5: b(s,Vector3(x-0.16+j*0.075,0.58,Z-0.584),Vector3(0.022,0.18,0.012),Shaper.PLAIN,DARK)
	# 主机面板、观察窗、铭板固定在原设备外面，不遮控制器和检验物。
	for x: float in [-14.36,-10.42]:
		b(s,Vector3(x,2.34,Z+0.85),Vector3(0.12,0.82,0.1),Shaper.INDUSTRIAL_STEEL,STEEL)
		for y: float in [2.04,2.65]: b(s,Vector3(x,y,Z+0.916),Vector3(0.055,0.055,0.018),Shaper.CHROME,DARK)
	b(s,Vector3(-12.4,2.57,Z+0.84),Vector3(3.35,0.17,0.08),Shaper.INDUSTRIAL_PAINT,tint.darkened(0.32))
	b(s,Vector3(-12.4,2.11,Z+0.84),Vector3(3.35,0.1,0.07),Shaper.INDUSTRIAL_STEEL,STEEL)
	# 货架上的周转箱、纸箱、标带，通道及叉车格保留。
	for z: float in [-49.12,-27.4]:
		for k in 7:
			var x := 9.88+k*1.52
			for yy: float in [0.32,1.62,2.93]:
				var c := Color("ae8960") if int(yy*10+k)%3==0 else tint.darkened(0.12)
				b(s,Vector3(x,F+yy,z),Vector3(0.95,0.42,0.78),Shaper.PLAIN,c)
				b(s,Vector3(x,F+yy+0.1,z+0.4),Vector3(0.42,0.16,0.012),Shaper.PLAIN,WHITE)
				for j in 4: b(s,Vector3(x-0.13+j*0.07,F+yy+0.1,z+0.413),Vector3(0.015,0.12,0.008),Shaper.PLAIN,DARK)
	# 检验台：三个可碰见的样品区和独立的读数仪。台前空地不封闭。
	b(s,Vector3(-3.35,0.46,-47.28),Vector3(4.8,0.87,0.83),Shaper.INDUSTRIAL_PAINT,tint.darkened(0.22),true)
	b(s,Vector3(-3.35,0.93,-47.28),Vector3(4.87,0.09,0.91),Shaper.INDUSTRIAL_STEEL,STEEL)
	for p0: Vector3 in [SAMPLE,PASS,REJECT]:
		var c := Color("c5cacf") if p0==SAMPLE else Color("77a58a") if p0==PASS else Color("b45a50")
		b(s,p0+Vector3(0,0.09,0),Vector3(0.83,0.055,0.56),Shaper.INDUSTRIAL_PAINT,c)
		for xx: float in [-0.4,0.4]: b(s,p0+Vector3(xx,0.17,0),Vector3(0.04,0.19,0.56),Shaper.INDUSTRIAL_PAINT,c)
		b(s,p0+Vector3(0,0.17,-0.26),Vector3(0.84,0.19,0.04),Shaper.INDUSTRIAL_PAINT,c)
	b(s,CHECK+Vector3(0,0.12,0),Vector3(0.78,0.06,0.55),Shaper.INDUSTRIAL_STEEL,DARK)
	b(s,CHECK+Vector3(0,0.49,-0.34),Vector3(0.8,0.37,0.21),Shaper.INDUSTRIAL_PAINT,DARK)
	b(s,CHECK+Vector3(0,0.49,-0.22),Vector3(0.71,0.28,0.021),Shaper.PLAIN,Color("182e34"))
	for x: float in [-5.6,-1.1]:
		tube(s,Vector3(x,0.98,-47.68),Vector3(x,2.18,-47.68),0.045)
	b(s,Vector3(-3.35,2.18,-47.68),Vector3(4.5,0.12,0.43),Shaper.INDUSTRIAL_PAINT,DARK)
	PARTS.lit(s,-5.4,2.09,-47.85,-1.3,2.12,-47.51,colors[6],2.3)
	_machines(s,make,tint)
	annex(s,make,tint)

static func _machines(s: Shaper, make: String, tint: Color) -> void:
	# 后排机台各有真实的轮廓和表面材料，玩家的一号互动机台前侧保持开敞。
	for x: float in [-17,-12,-7]:
		s.at(x,F,-47)
		match make:
			"奶","药板":
				for q in [-0.59,0.59]:
					tube(s,Vector3(q,1.0,-0.37),Vector3(q,1.73,-0.37),0.055)
				b(s,Vector3(0,1.76,-0.37),Vector3(1.28,0.22,0.42),Shaper.INDUSTRIAL_STEEL,STEEL)
				for q in [-0.4,0.0,0.4]: tube(s,Vector3(q,1.12,-0.25),Vector3(q,1.62,-0.25),0.035)
				if make=="药板":
					s.glass(Vector3(-0.8,1,-0.31),Vector3(0.8,1,-0.31),Vector3(0.8,1.74,-0.31),Vector3(-0.8,1.74,-0.31),Vector3.BACK)
			"月饼":
				b(s,Vector3(-0.54,1.25,-0.22),Vector3(0.42,0.6,0.46),Shaper.INDUSTRIAL_PAINT,tint)
				b(s,Vector3(0,1.56,-0.22),Vector3(1.36,0.25,0.46),Shaper.INDUSTRIAL_STEEL,STEEL)
				tube(s,Vector3(0,1.15,-0.2),Vector3(0,1.49,-0.2),0.065)
			"毛衣":
				b(s,Vector3(-0.32,1.12,-0.12),Vector3(0.95,0.23,0.36),Shaper.INDUSTRIAL_PAINT,WHITE)
				b(s,Vector3(0.32,1.35,-0.18),Vector3(0.28,0.55,0.31),Shaper.INDUSTRIAL_PAINT,WHITE)
				b(s,Vector3(-0.04,1.58,-0.18),Vector3(0.99,0.19,0.31),Shaper.INDUSTRIAL_PAINT,WHITE)
				tube(s,Vector3(-0.52,1.14,-0.18),Vector3(-0.52,1.49,-0.18),0.017)
				tube(s,Vector3(0.5,1.4,-0.18),Vector3(0.65,1.4,-0.18),0.13,DARK)
				for q in [-0.31,0.04]: s.lathe(Vector3(q,1.67,-0.18),[[0.08,0],[0.065,0.21],[0.035,0.24],[0,0.24]],12,Shaper.WOOL,tint.lightened(0.25))
			"木板":
				b(s,Vector3(0,1.03,-0.2),Vector3(1.51,0.08,0.35),Shaper.INDUSTRIAL_STEEL,STEEL)
				b(s,Vector3(0.41,1.3,-0.35),Vector3(0.48,0.5,0.34),Shaper.INDUSTRIAL_PAINT,YELLOW)
				tube(s,Vector3(0.41,1.52,-0.38),Vector3(0.41,1.94,-0.38),0.1,DARK)
			"砌块":
				b(s,Vector3(0,1.08,-0.14),Vector3(1.34,0.25,0.56),Shaper.METAL,DARK)
				for q in [-0.45,0,0.45]:
					b(s,Vector3(q,1.25,-0.14),Vector3(0.32,0.11,0.42),Shaper.CONCRETE,STEEL)
				for q in [-0.68,0.68]: tube(s,Vector3(q,1.1,-0.38),Vector3(q,1.78,-0.38),0.095,tint)
			"轴":
				b(s,Vector3(-0.64,1.27,-0.18),Vector3(0.48,0.65,0.55),Shaper.INDUSTRIAL_PAINT,tint)
				tube(s,Vector3(-0.4,1.28,-0.16),Vector3(-0.25,1.28,-0.16),0.17)
				b(s,Vector3(0.55,1.25,-0.16),Vector3(0.42,0.47,0.5),Shaper.INDUSTRIAL_PAINT,tint)
				tube(s,Vector3(-0.25,1.28,-0.16),Vector3(0.35,1.28,-0.16),0.055)
				for q in [-0.34,0.03]: b(s,Vector3(q,1.02,-0.15),Vector3(0.07,0.065,0.47),Shaper.INDUSTRIAL_STEEL,STEEL)
			"书":
				for yy: float in [1.2,1.48]:
					tube(s,Vector3(-0.7,yy,-0.22),Vector3(0.7,yy,-0.22),0.11)
				for q in [-0.62,0.62]: b(s,Vector3(q,1.38,-0.22),Vector3(0.22,0.6,0.54),Shaper.INDUSTRIAL_PAINT,tint)
				b(s,Vector3(0,1.62,-0.22),Vector3(1.23,0.07,0.47),Shaper.PLAIN,WHITE)
			"电路板":
				b(s,Vector3(0,1.33,-0.28),Vector3(1.32,0.62,0.12),Shaper.INDUSTRIAL_PAINT,tint.darkened(0.4))
				b(s,Vector3(0,1.36,-0.209),Vector3(1.1,0.45,0.012),Shaper.SCREEN,Color("31536a"))
				for j in 8: b(s,Vector3(-0.49+j*0.14,1.12,-0.07),Vector3(0.095,0.04,0.1),Shaper.INDUSTRIAL_PAINT,STEEL)
		s.pop()
	# 主机旁的类型专属细节，留出停机、喷涂和取件空间。
	match make:
		"奶","药板":
			for k in 3:
				var x := 0.8+k*2.6
				for y: float in [0.88,2.22,3.6]:
					s.lathe(Vector3(x,F+y,-48.4),[[0.97,0],[0.97,0.055]],24,Shaper.INDUSTRIAL_STEEL,STEEL)
				tube(s,Vector3(x,1.15,-47.48),Vector3(x,1.15,-46.9),0.055)
				b(s,Vector3(x,1.4,-47.42),Vector3(0.72,0.28,0.05),Shaper.INDUSTRIAL_PAINT,tint)
			if make=="药板":
				for xx in 4:
					var x := -0.25+xx*2.0
					s.glass(Vector3(x,0.75,-46.72),Vector3(x+1.96,0.75,-46.72),Vector3(x+1.96,3.0,-46.72),Vector3(x,3.0,-46.72),Vector3.BACK)
					b(s,Vector3(x,1.85,-46.72),Vector3(0.06,3.7,0.09),Shaper.INDUSTRIAL_STEEL,STEEL)
				# 洁净观察廊的侧边、下裙和上框闭合，不能绕过玻璃进内区。
				b(s,Vector3(3.75,0.43,-46.72),Vector3(8.0,0.76,0.14),Shaper.INDUSTRIAL_PAINT,tint.lightened(0.55))
				for y: float in [0.78,2.98,3.66]:
					b(s,Vector3(3.75,y,-46.72),Vector3(8.05,0.11,0.15),Shaper.INDUSTRIAL_STEEL,STEEL)
				s.glass(Vector3(-0.25,0.75,-49.8),Vector3(-0.25,0.75,-46.72),Vector3(-0.25,3.0,-46.72),Vector3(-0.25,3.0,-49.8),Vector3.LEFT)
				b(s,Vector3(-0.25,0.43,-48.26),Vector3(0.14,0.76,3.08),Shaper.INDUSTRIAL_PAINT,tint.lightened(0.55))
				for y: float in [0.78,2.98]:
					b(s,Vector3(-0.25,y,-48.26),Vector3(0.15,0.11,3.08),Shaper.INDUSTRIAL_STEEL,STEEL)
				s.col(-0.32,F,-49.8,-0.18,3.2,-46.67)
				s.col(-0.25,F,-46.77,7.98,3.2,-46.67)
		"月饼":
			for k in 4:
				var x := 1.02+k*1.65
				b(s,Vector3(x,1.25,-47.35),Vector3(1.45,0.81,0.12),Shaper.INDUSTRIAL_STEEL,DARK)
				PARTS.lit(s,x-0.51,0.98,-47.275,x+0.51,1.36,-47.26,Color("ff994c"),1.4)
				tube(s,Vector3(x-0.42,1.55,-47.24),Vector3(x+0.42,1.55,-47.24),0.035)
		"毛衣":
			for k in 5:
				var x := 0.55+k*1.27
				var c: Color = [Color("b96757"),Color("eee2c5"),Color("5b8199"),Color("b99a64"),Color("98768e")][k]
				b(s,Vector3(x,2.16,-47.83),Vector3(0.63,1.02,0.08),Shaper.WOOL,c)
				for sign_: float in [-1,1]:
					b(s,Vector3(x+sign_*0.39,2.24,-47.83),Vector3(0.17,0.81,0.08),Shaper.WOOL,c)
			tube(s,Vector3(0.1,2.76,-47.83),Vector3(6.8,2.76,-47.83),0.04)
		"木板":
			for k in 5:
				b(s,Vector3(0.7+k*1.4,1.46,-49.47),Vector3(0.92,1.55,0.12),Shaper.PLANK,Color("c69b67").darkened(k*0.05))
		"砌块":
			for x: float in [1.5,5]:
				for y: float in [2.4,3.5,4.8]:
					s.lathe(Vector3(x,F+y,-48.3),[[1.14,0],[1.14,0.07]],20,Shaper.METAL,tint.darkened(0.25))
		"轴":
			for k in 9:
				var x := -21.2+k*3.2
				b(s,Vector3(x,6.06,-49.15),Vector3(0.15,0.6,0.18),Shaper.METAL,DARK)
			for x in 5:
				tube(s,Vector3(0.8+x*1.35,1.1,-49.1),Vector3(0.8+x*1.35,1.1,-47.9),0.21)
				tube(s,Vector3(0.8+x*1.35,1.1,-49.12),Vector3(0.8+x*1.35,1.1,-47.88),0.10,DARK)
		"书":
			for k in 4:
				var x := 0.9+k*1.7
				for i in 7: b(s,Vector3(x,0.2+i*0.054,-47.5),Vector3(1.1,0.046,0.62),Shaper.PLAIN,Color("f1e9d5").darkened(i*0.02))
			for i in 4: b(s,Vector3(0.7+i*1.65,2.35,-49.66),Vector3(1.15,0.84,0.06),Shaper.PLAIN,[Color("36a1bb"),Color("bf557c"),Color("d6bc48"),DARK][i])
		"电路板":
			for k in 6:
				var x := 0.5+k*1.06
				b(s,Vector3(x,2.51,-49.45),Vector3(0.75,0.52,0.07),Shaper.INDUSTRIAL_PAINT,DARK)
				for j in 4: b(s,Vector3(x-0.24+j*0.16,2.51,-49.40),Vector3(0.07,0.25,0.02),Shaper.PLAIN,Color("8bc5b8"))

## 辅助工位集中在西侧边缘与中部设备岛。与原有上料、喷涂、叉车和出入口不交叉。
static func annex(s: Shaper, make: String, tint: Color) -> void:
	# 中部独立设备岛：以底座为碰撞范围，其余都是在底座上方的设备。
	s.at(-6.1,F,-39.1)
	b(s,Vector3(0,0.42,0),Vector3(2.4,0.84,1.7),Shaper.INDUSTRIAL_PAINT,tint.darkened(0.26),true)
	b(s,Vector3(0,0.87,0),Vector3(2.52,0.10,1.8),Shaper.INDUSTRIAL_STEEL,STEEL)
	for a in [-1.15,1.15]:
		b(s,Vector3(a,0.25,0.78),Vector3(0.12,0.28,0.16),Shaper.INDUSTRIAL_PAINT,YELLOW)
	match make:
		"奶":
			for x in [-0.73,0.73]:
				s.lathe(Vector3(x,0.93,0),[[0.52,0],[0.55,0.15],[0.55,1.18],[0.42,1.42],[0.13,1.52],[0,1.52]],24,Shaper.INDUSTRIAL_STEEL,STEEL)
				tube(s,Vector3(x,1.15,0.54),Vector3(x,1.15,0.83),0.055)
			s.path([Vector3(-0.73,2.45,0),Vector3(-0.73,2.66,0),Vector3(0.73,2.66,0),Vector3(0.73,2.45,0)],0.065,10,Shaper.CHROME,STEEL)
		"月饼":
			b(s,Vector3(0,1.43,0),Vector3(2.3,1.04,1.53),Shaper.INDUSTRIAL_STEEL,STEEL)
			for x in [-0.58,0.58]:
				b(s,Vector3(x,1.48,0.775),Vector3(0.91,0.61,0.045),Shaper.INDUSTRIAL_PAINT,DARK)
				PARTS.lit(s,x-0.32,1.26,0.81,x+0.32,1.66,0.83,Color("efac65"),1.1)
				tube(s,Vector3(x-0.31,1.83,0.86),Vector3(x+0.31,1.83,0.86),0.03)
			tube(s,Vector3(0,1.96,0),Vector3(0,3.5,0),0.16)
		"毛衣":
			for x in [-0.95,0.95]: tube(s,Vector3(x,0.95,0),Vector3(x,2.63,0),0.055)
			tube(s,Vector3(-0.95,2.63,0),Vector3(0.95,2.63,0),0.055)
			for i in 6:
				var x := -0.92+i*0.35
				var c: Color = [Color("b66d61"),Color("d4c4a5"),Color("668798")][i%3]
				b(s,Vector3(x,1.87,0),Vector3(0.045,1.34,0.93),Shaper.WOOL,c)
				s.lathe(Vector3(x,0.95,-0.51),[[0.13,0],[0.1,0.32],[0,0.35]],14,Shaper.WOOL,c)
		"木板":
			b(s,Vector3(-0.6,1.53,0),Vector3(0.68,1.21,1.43),Shaper.INDUSTRIAL_PAINT,YELLOW)
			b(s,Vector3(0.15,2.08,0),Vector3(1.9,0.31,1.37),Shaper.INDUSTRIAL_PAINT,tint)
			for i in 5: b(s,Vector3(0.41,1.02+i*0.095,0.0),Vector3(1.5,0.08,1.0),Shaper.WOOD,Color("ca9b64").darkened(i*0.055))
			s.path([Vector3(-0.55,2.24,0),Vector3(-0.55,2.83,0),Vector3(-1.3,2.83,0)],0.14,12,Shaper.METAL,STEEL)
		"砌块":
			for x in [-0.64,0.64]:
				b(s,Vector3(x,1.15,0),Vector3(1.08,0.47,1.3),Shaper.CONCRETE,Color("929c9d"))
				b(s,Vector3(x,1.40,0),Vector3(1.08,0.06,1.3),Shaper.METAL,DARK)
			for x in [-1.05,1.05]:
				tube(s,Vector3(x,0.93,-0.59),Vector3(x,2.25,-0.59),0.08)
			tube(s,Vector3(-1.05,2.25,-0.59),Vector3(1.05,2.25,-0.59),0.08)
			for k in 4: tube(s,Vector3(-0.8+k*0.53,2.21,-0.59),Vector3(-0.8+k*0.53,1.95,0),0.026)
		"轴":
			b(s,Vector3(0,1.48,0),Vector3(2.24,1.12,1.52),Shaper.INDUSTRIAL_PAINT,tint)
			b(s,Vector3(0,1.52,0.77),Vector3(1.67,0.8,0.06),Shaper.INDUSTRIAL_PAINT,DARK)
			s.glass(Vector3(-0.72,1.2,0.82),Vector3(0.72,1.2,0.82),Vector3(0.72,1.86,0.82),Vector3(-0.72,1.86,0.82),Vector3.BACK)
			tube(s,Vector3(-0.58,1.52,0.53),Vector3(0.58,1.52,0.53),0.10)
			tube(s,Vector3(-0.64,1.52,0.52),Vector3(-0.38,1.52,0.52),0.23)
			b(s,Vector3(0.92,1.83,0.86),Vector3(0.38,0.47,0.13),Shaper.PLAIN,DARK)
			b(s,Vector3(0.92,1.93,0.941),Vector3(0.29,0.15,0.012),Shaper.SCREEN,Color("7596b0"))
		"书":
			for x in [-1.0,1.0]:
				b(s,Vector3(x,1.55,0),Vector3(0.28,1.27,1.47),Shaper.INDUSTRIAL_PAINT,tint)
			for k in 4:
				tube(s,Vector3(-0.85,1.16+k*0.31,0.1),Vector3(0.85,1.16+k*0.31,0.1),0.13)
			b(s,Vector3(0,1.28,0.54),Vector3(1.69,0.034,0.62),Shaper.PLAIN,WHITE)
			b(s,Vector3(0,2.25,0),Vector3(2.27,0.19,1.46),Shaper.INDUSTRIAL_PAINT,tint)
		"药板","电路板":
			for x in [-1.04,1.04]:
				tube(s,Vector3(x,0.93,-0.73),Vector3(x,2.36,-0.73),0.06)
				tube(s,Vector3(x,0.93,0.73),Vector3(x,2.36,0.73),0.06)
			b(s,Vector3(0,2.36,0),Vector3(2.23,0.16,1.6),Shaper.INDUSTRIAL_STEEL,STEEL)
			s.glass(Vector3(-1.04,1.02,-0.73),Vector3(1.04,1.02,-0.73),Vector3(1.04,2.24,-0.73),Vector3(-1.04,2.24,-0.73),Vector3.BACK)
			for k in 5: b(s,Vector3(-0.8+k*0.4,0.99,0),Vector3(0.30,0.065,0.59),Shaper.PLAIN,tint)
			PARTS.lit(s,-0.94,2.24,-0.26,0.94,2.27,0.26,Color("d9f1ff"),1.6)
	s.pop()
	# 地面框仅是标示，不是挡路的栏杆。
	for x: float in [-7.6,-4.6]:
		b(s,Vector3(x,F+0.025,-39.1),Vector3(0.08,0.016,2.26),Shaper.INDUSTRIAL_PAINT,YELLOW)
	for z: float in [-40.2,-38.0]:
		b(s,Vector3(-6.1,F+0.025,z),Vector3(3.0,0.016,0.08),Shaper.INDUSTRIAL_PAINT,YELLOW)
