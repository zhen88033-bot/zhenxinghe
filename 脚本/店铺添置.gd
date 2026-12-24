extends RefCounted
## 沿街店铺的灯光、天花、地面、中岛、橱窗和会动的物件。a 是 沿街陈设.gd，造型都用它的画笔。
## 中岛的位置只写在 ISLE 里：碰撞、着色器的落影、店员顾客让路都照它算；上头能坐、能拿、能敲的在 沿街店面.gd。

## 中岛：[半宽, 里头那端 z, 外头那端 z, 碰撞多高]。左右对称，两边各留一米上下的过道。
## 吃饭、理发、喝茶的店过道要走店员，宾馆、托管班要留空地，只铺地毯
const ISLE := {0:[0.30,-4.95,-2.45,1.30],1:[0.36,-4.75,-2.55,0.95],2:[0.30,-4.95,-2.45,1.30],3:[0.34,-4.75,-2.60,1.0],4:[0.42,-4.05,-3.21,0.62],
	8:[0.27,-4.45,-2.75,0.42],10:[0.36,-4.55,-2.75,0.92],11:[0.36,-5.00,-2.50,0.92],12:[0.28,-4.95,-2.55,1.15],13:[0.30,-4.75,-2.65,0.88],
	15:[0.33,-4.35,-3.05,0.60],16:[0.36,-5.05,-2.15,0.72],17:[0.62,-5.55,-4.35,0.56],20:[0.26,-4.40,-3.00,0.90],22:[0.34,-4.85,-2.55,0.95],23:[0.36,-4.75,-2.65,0.92],24:[0.32,-4.65,-2.75,0.95]}

## 灯：[装法, 灯色, 朝下的底光, 朝上的底光, 天花板的倒影色]。装法见 沿街室内.gdshaderinc 的 rig
const WHITE := [0,Vector3(1.30,1.29,1.25),Vector3(.26,.255,.25),Vector3(.32,.325,.335),Vector3(.52,.51,.48)]
const WARM := [1,Vector3(1.62,1.30,.92),Vector3(.24,.195,.15),Vector3(.26,.215,.165),Vector3(.42,.36,.28)]
const SPOT := [2,Vector3(1.55,1.34,1.04),Vector3(.205,.185,.165),Vector3(.235,.22,.20),Vector3(.10,.10,.10)]
const COOL := [2,Vector3(1.18,1.21,1.25),Vector3(.205,.213,.226),Vector3(.25,.258,.272),Vector3(.52,.53,.54)]
const MOOD := {0:WHITE,1:WHITE,2:WHITE,3:WHITE,4:COOL,5:WARM,6:WARM,7:[1,Vector3(1.85,1.12,.62),Vector3(.17,.115,.085),Vector3(.19,.13,.10),Vector3(.07,.05,.04)],8:SPOT,9:SPOT,10:SPOT,11:COOL,12:SPOT,
	13:WHITE,14:WARM,15:COOL,16:WARM,17:SPOT,18:WHITE,19:[0,Vector3(.98,1.0,1.04),Vector3(.23,.235,.245),Vector3(.27,.28,.29),Vector3(.42,.42,.42)],20:WHITE,21:WARM,22:SPOT,23:SPOT,24:WHITE}
## 霓虹灯：[什么图样, 颜色]，挂在柜台右后方的墙上
const NEON := {6:["杯",Color("ff9a4a")],7:["火",Color("ff4a2a")],9:["剪",Color("ff5aa8")],17:["音",Color("6a8cff")]}
const NEON_AT := Vector3(1.66,1.62,-7.86)
const FANS := {1:[-1.95,-5.75],5:[-1.95,-5.75],18:[-1.95,-5.75],20:[-1.95,-5.75]}

static func mood(m: ShaderMaterial,kind: int,v: int,widths: Array) -> void:
	var q: Array = MOOD[kind]
	m.set_shader_parameter("rig",q[0])
	m.set_shader_parameter("lamp",q[1])
	m.set_shader_parameter("fill_low",q[2])
	m.set_shader_parameter("fill_high",q[3])
	m.set_shader_parameter("roof",q[4])
	m.set_shader_parameter("street",1.0)
	m.set_shader_parameter("deep",Vector2(widths[1],widths[0]) if v else Vector2(widths[0],widths[1]))
	if ISLE.has(kind): m.set_shader_parameter("isle",Vector4(ISLE[kind][0],ISLE[kind][1],ISLE[kind][2],ISLE[kind][3]))
	if NEON.has(kind):
		m.set_shader_parameter("neon",Vector4(NEON_AT.x,NEON_AT.y,NEON_AT.z+0.25,0.42))
		m.set_shader_parameter("neon_tint",NEON[kind][1])

## 右边（side 1）或左边（side -1）那条过道的正中在哪个 x，没有中岛就走店中央。b 是开间
static func lane(b: Dictionary,side: float,widths: Array) -> float:
	if not ISLE.has(b.layout): return 0.0
	var right: bool = (side>0)!=(b.variant==1)
	return side*(ISLE[b.layout][0]+2-widths[b.layout][int(right)])/2*b.w/4.2

# ───────── 天花 ─────────
static func ceiling(a,kind: int) -> void:
	var s: Shaper = a.s
	var fine: bool = a.fine
	var rig: int = MOOD[kind][0]
	if rig==2:   # 不吊顶：刷一色的楼板、一根风管、两条轨道射灯
		var pale: bool = MOOD[kind]==COOL
		var metal := Color("eceeee") if pale else Color("3a3d40")
		for k: float in [-1,1]:
			a.box(k*0.62,2.80,-4,0.045,0.03,7.0,metal,Shaper.GLOSS)
			if not fine: a.lamp(k*0.68,2.64,-3.7,0.06,5.8)
			for i in 5 if fine else 0:
				var z := -0.9-i*1.4
				var from := Vector3(k*0.62,2.74,z)
				var to := from+Vector3(k*1.33,-1.57,0).normalized()*0.17
				a.rod(Vector3(k*0.62,2.80,z),from,0.012,metal,6,Shaper.GLOSS)
				s.tube(from-(to-from)*0.35,to,0.042,0.052,12,Shaper.GLOSS,metal,true)
				var tip := to+(to-from).normalized()*0.004
				s.tube(tip,tip+(to-from).normalized()*0.002,0.044,0.044,12,Shaper.GLOW,a.LIGHT,true)
		if fine:
			for i in 15: s.tube(Vector3(0,2.70,-0.55-i*0.48),Vector3(0,2.70,-1.03-i*0.48),0.150,0.150,14,Shaper.METAL,metal.lightened(0.12))
			for i in 16: s.tube(Vector3(0,2.70,-0.535-i*0.48),Vector3(0,2.70,-0.565-i*0.48),0.158,0.158,14,Shaper.METAL,metal,true)
			for i in 4: a.box(0,2.535,-1.75-i*1.6,0.12,0.02,0.40,metal.darkened(0.2),Shaper.METAL)
			for i in 6: for k: float in [-1,1]: a.rod(Vector3(k*0.13,2.76,-1.0-i*1.25),Vector3(k*0.13,2.90,-1.0-i*1.25),0.006,a.STEEL,4)
			a.rod(Vector3(1.35,2.80,-0.4),Vector3(1.35,2.80,-7.7),0.022,Color("b03a2c") if not pale else metal,8,Shaper.GLOSS)
		else: a.box(0,2.56,-4,0.26,0.26,7.2,metal)
	if FANS.has(kind) and fine:
		for z: float in FANS[kind]: a.alive(1,38.0 if z<-4 else 31.0,Vector3(0,2.5,z),fan.bind(a,z,kind))

static func fan(a,z: float,kind: int) -> void:
	var s: Shaper = a.s
	var c := Color("efece2") if kind!=5 else Color("5a3a26")
	a.rod(Vector3(0,2.56,z),Vector3(0,2.90,z),0.014,a.STEEL,8)
	s.lathe(Vector3(0,2.86,z),[[0.06,0.04],[0.055,0.01],[0.02,0]],14,Shaper.GLOSS,c)
	s.lathe(Vector3(0,2.45,z),[[0,0],[0.07,0.006],[0.10,0.04],[0.10,0.09],[0.03,0.12]],18,Shaper.GLOSS,c)
	for i in 5:
		s.push(Transform3D(Basis(Vector3.UP,i*TAU/5)*Basis(Vector3.RIGHT,0.20),Vector3(0,2.50,z)))
		a.box(0.13,-0.004,0,0.11,0.008,0.03,a.STEEL,Shaper.METAL)
		a.box(0.37,-0.004,0,0.42,0.009,0.115,c,Shaper.WOOD if kind==5 else Shaper.GLOSS)
		s.pop()

static func pendant(a,o: Vector3,c: Color) -> void:
	var s: Shaper = a.s
	var fine: bool = a.fine
	a.rod(o+Vector3.UP*0.20,o+Vector3.UP*0.48,0.006,a.INK,6,Shaper.PLAIN)
	s.lathe(o,[[0.21,0],[0.205,0.03],[0.15,0.13],[0.06,0.19],[0.035,0.215],[0.03,0.25],[0,0.252]],24 if fine else 8,Shaper.GLOSS,c)
	if fine:
		s.lathe(o,[[0.20,0.004],[0.145,0.12],[0.05,0.18]],24,Shaper.GLOW,Color("a8824e"))   # 罩子里面被灯泡照亮
		s.lathe(o+Vector3.UP*0.46,[[0.05,0],[0.05,0.02]],14,Shaper.PLAIN,a.INK)
	s.ell(o+Vector3.UP*0.055,Vector3(0.062,0.062,0.062),14 if fine else 7,8 if fine else 4,Shaper.GLOW,a.LIGHT)

## 钟走的是游戏里的时刻，空调口的布条吹着，霓虹亮着
static func wall(a,kind: int) -> void:
	var o := Vector3(-1.55,2.42,-7.845)
	a.alive(4,0,o,func():
		a.box(o.x,o.y-0.02,o.z+0.001,0.009,0.135,0.003,a.INK))
	a.alive(5,0,o,func(): a.box(o.x,o.y-0.015,o.z,0.013,0.095,0.003,a.INK))
	for i in 3:
		var p := Vector3(1.34+i*0.20,2.435,-7.675)
		a.alive(9,0,p,func():
			for j in 5: for k: float in [-1,1]: a.s.quad(p+Vector3(-0.007,-0.036*(j+1),0),p+Vector3(0.007,-0.036*(j+1),0),p+Vector3(0.007,-0.036*j,0),p+Vector3(-0.007,-0.036*j,0),Vector3(0,0,k),Shaper.WOOL,Color("c8382c")))
	if NEON.has(kind): _neon(a,NEON[kind][0],NEON[kind][1])

static func _neon(a,what: String,c: Color) -> void:
	var o := NEON_AT
	a.box(o.x,o.y-0.30,o.z-0.012,0.56,0.62,0.012,Color("1f2224"),Shaper.GLOSS)
	var lines := []
	match what:
		"杯":
			lines = [[[-0.14,0.06],[-0.10,-0.18],[0.08,-0.18],[0.12,0.06],[-0.14,0.06]],[[0.115,0.02],[0.19,0.0],[0.18,-0.09],[0.095,-0.10]],[[-0.07,0.12],[-0.04,0.17],[-0.07,0.21]],[[0.02,0.12],[0.05,0.17],[0.02,0.21]]]
		"火":
			lines = [[[0,-0.20],[-0.12,-0.15],[-0.15,-0.03],[-0.08,0.06],[-0.06,0.01],[0.0,0.22],[0.05,0.09],[0.09,0.05],[0.15,-0.05],[0.11,-0.16],[0,-0.20]],[[0,-0.15],[-0.05,-0.10],[0.0,0.0],[0.05,-0.10],[0,-0.15]]]
		"剪":
			lines = [[[-0.12,0.20],[0.07,-0.09]],[[0.12,0.20],[-0.07,-0.09]]]
			for k: float in [-1,1]:
				var loop := []
				for i in 11: loop.append([k*0.105+cos(i*TAU/10)*0.055,-0.14+sin(i*TAU/10)*0.055])
				lines.append(loop)
		_:
			lines = [[[-0.08,-0.13],[-0.08,0.17],[0.12,0.20],[0.12,-0.09]],[[-0.08,0.11],[0.12,0.14]]]
			for x: float in [-0.12,0.08]:
				var loop := []
				for i in 11: loop.append([x+cos(i*TAU/10)*0.045,(-0.14 if x<0 else -0.10)+sin(i*TAU/10)*0.034])
				lines.append(loop)
	for line: Array in lines: a.s.path(line.map(func(q): return o+Vector3(q[0],q[1],0.022)),0.0085,6,Shaper.GLOW,c.darkened(0.22))

# ───────── 中岛 ─────────
static func rug(a,x: float,z: float,w: float,d: float,c: Color) -> void: a.box(x,0.001,z,w,0.010,d,c,Shaper.RUG)

static func center(a,kind: int) -> void:
	var s: Shaper = a.s
	var fine: bool = a.fine
	var tint: Color = a.accent
	match kind:   # 只铺地毯的几家
		14: rug(a,-0.15,-3.9,1.5,3.6,Color("6a2f2c"))
		18:
			for i in 8: a.box(-0.35+(i%2)*0.6,0.001,-2.75-(i/2)*0.6,0.59,0.012,0.59,a.TINT[(i*2+i/2)%6].lerp(a.CREAM,0.35),Shaper.WOOL)
		21: rug(a,0.15,-3.6,1.1,3.0,Color("4a4438"))
	if not ISLE.has(kind): return
	var q: Array = ISLE[kind]
	var mid: float = (q[1]+q[2])/2
	var long: float = q[2]-q[1]
	s.at(0,0,mid,0.0)
	match kind:
		0,2: _gondola(a,kind,long)
		1: _fruits(a,long)
		3,24: _stationery(a,kind,long)
		4: _florist(a)
		8:
			rug(a,0,0,1.35,2.4,tint.lerp(Color("5a5048"),0.35))
			a.soft(0,0.30,0,0.52,0.13,long,tint.lightened(0.08),0.05,0.012)   # 试鞋的长凳
			a.box(0,0.25,0,0.44,0.05,long-0.10,a.WOOD,Shaper.WOOD)
			for k: float in [-1,1]: for m: float in [-1,1]: a.rod(Vector3(m*0.19,0,k*(long/2-0.14)),Vector3(m*0.16,0.26,k*(long/2-0.18)),0.017,a.WOOD.darkened(0.25),8,Shaper.WOOD)
			if fine:
				for i in 2: a.shoe(-0.42+i*0.84,0.012,0.34-i*0.7,3+i*4)
				a.box(0.40,0.012,0.35,0.34,0.115,0.24,a.WEAR[3])   # 打开的鞋盒，盖子靠着
				a.box(0.40,0.115,0.35,0.30,0.014,0.20,Color("f4f0e6"),Shaper.WOOL)
		10: _clothes(a,long)
		11: _phones(a,long)
		12: _pedestals(a,long)
		13:
			a.box(0,0,0,0.50,0.08,long-0.10,a.INK)
			a.box(0,0.08,0,0.56,0.70,long-0.04,Color("eef1f0"),Shaper.GLOSS)
			a.box(0,0.78,0,0.62,0.045,long+0.02,a.WOOD.lightened(0.12),Shaper.WOOD)
			if fine:
				for i in 3: for k: float in [-1,1]: a.box(k*0.284,0.12,(i-1)*0.66,0.012,0.60,0.62,Color("f8faf9"),Shaper.GLOSS)
				for i in 5: a.folded(-0.12+i%2*0.24,0.825,-0.80+i*0.33,2+i%3,a.WEAR[(i*3+2)%10].lerp(a.CREAM,0.3))
				for i in 3: a.goods(["瓶·沐浴","瓶·洗发","瓶·护发"][i],0.14-i*0.12,0.825,0.86,1.2)
				label_card(a,"价3",0,0.825,0.98)
			else: a.box(0,0.825,-0.2,0.4,0.12,1.3,a.CREAM,Shaper.WOOL)
		15: _cat_tree(a)
		16: _books(a,long-1.2)
		17: _drums(a)
		20:   # 冰台：碎冰上铺着羊排、鱼
			a.box(0,0,0,0.44,0.62,long-0.08,a.STEEL,Shaper.METAL)
			a.box(0,0.62,0,0.54,0.16,long,Color("d4dce0"),Shaper.METAL)
			if fine:
				for i in 64: s.ell(Vector3((i%5-2)*0.088+sin(i*7.1)*0.02,0.785,(i/5-6)*0.102+cos(i*3.3)*0.02),Vector3(0.062,0.030,0.062),5,3,Shaper.GLOSS,Color("e4eef2").darkened(i%3*0.035))
				for i in 7:
					s.push(Transform3D(Basis(Vector3.UP,0.25*sin(i*2.0)+(PI if i%2 else 0.0)),Vector3(0.02,0.835,-0.54+i*0.18)))
					_fish(a,Color("9fb0b8") if i%3 else Color("c98a78"))
					s.pop()
			else: a.box(0,0.78,0,0.46,0.06,long-0.1,Color("e4eef2"))
		22: _tools(a,long)
		23:   # 裁剪台：一匹布摊着，软尺、大剪刀、样布册
			a.box(0,0.80,0,0.70,0.045,long,a.WOOD.lightened(0.08),Shaper.WOOD)
			a.box(0,0.12,0,0.58,0.03,long-0.24,a.WOOD,Shaper.WOOD)
			for k: float in [-1,1]: for m: float in [-1,1]: a.box(m*0.29,0,k*(long/2-0.10),0.06,0.80,0.06,a.WOOD.darkened(0.15),Shaper.WOOD)
			for i in 5 if fine else 2:
				s.tube(Vector3(-0.27,0.24+i%2*0.03,-0.75+i*0.36),Vector3(0.27,0.24+i%2*0.03,-0.75+i*0.36),0.09,0.09,16 if fine else 7,Shaper.WOOL,a.WEAR[(i*3+1)%10].lightened(0.1),true)
			a.flat("布2",0.02,0.848,-0.35,0.56,1.15)
			if fine:
				for i in 5: s.quad(Vector3(0.30+i*0.012,0.847-i*0.055,-0.92),Vector3(0.30+i*0.012,0.847-i*0.055,0.22),Vector3(0.312+i*0.012,0.792-i*0.055,0.22),Vector3(0.312+i*0.012,0.792-i*0.055,-0.92),Vector3(1,0.2,0).normalized(),Shaper.WOOL,Color("b9ad90"))
				for i in 12: a.box(-0.33,0.847,-0.92+i*0.10,0.018,0.002,0.098,Color("f2cf4a") if i%2 else Color("e8e0c8"))
				for k: float in [-1,1]:
					a.rod(Vector3(-0.10+k*0.012,0.862,0.36),Vector3(-0.10-k*0.035,0.862,0.56),0.006,a.STEEL,5)
					var loop := []
					for i in 9: loop.append(Vector3(-0.10-k*0.055+cos(i*TAU/8)*0.026,0.862,0.60+sin(i*TAU/8)*0.036))
					s.path(loop,0.006,5,Shaper.GLOSS,Color("2f3438"))
				for i in 4: a.box(0.14,0.846+i*0.022,0.72,0.26,0.020,0.34,a.WEAR[(i*2+1)%10],Shaper.WOOL)
				s.lathe(Vector3(-0.22,0.846,0.88),[[0.05,0],[0.055,0.03],[0.03,0.055],[0,0.06]],14,Shaper.WOOL,Color("b8405a"))
				for i in 7: s.ell(Vector3(-0.22+cos(i*2.4)*0.03,0.903,0.88+sin(i*2.4)*0.03),Vector3.ONE*0.006,5,3,Shaper.GLOSS,a.PACK[i])
	s.pop()

static func label_card(a,name: String,x: float,y: float,z: float) -> void:
	a.box(x,y,z,0.11,0.075,0.004,Color("f4f6f6"))
	a.label(name,x,y+0.005,z+0.0025,0.10,0.045)

## 双面矮货架，两头各有一截端架。货朝着两边过道
static func _gondola(a,kind: int,long: float) -> void:
	var s: Shaper = a.s
	var frame := Color("3b4247")
	a.box(0,0,0,0.58,0.12,long,frame.darkened(0.2))
	a.box(0,0.12,0,0.05,1.10,long-0.02,a.CREAM.darkened(0.08))
	a.box(0,1.22,0,0.30,0.035,long,a.accent)
	var names := [["盒·方便面","盒·芝麻糊","盒·燕麦"],["罐·黄桃","罐·午餐肉","罐·八宝粥","罐·奶粉"],["袋·奶糖","袋·花生","袋·锅巴","袋·瓜子"]] if kind==0 else [["药·维C","药·钙片"],["药·润喉","药·创可贴","药·消食片"],["瓶·沐浴","瓶·洗发"]]
	for side: float in [-1,1]:
		s.push(Transform3D(Basis(Vector3.UP,side*PI/2),Vector3.ZERO))
		for i in 3:
			var y := 0.13+i*0.36
			var deep := 0.265-i*0.03
			if i: a.box(0,y-0.022,deep/2+0.02,long-0.04,0.022,deep,Color("eceae2"))
			a.box(0,y-0.03,deep+0.024,long-0.04,0.040,0.010,a.accent.lightened(0.3))
			if not a.fine:
				a.label("远·零食" if kind==0 else "远·药品",0,y+0.004,deep*0.7,long-0.1,0.22)
				continue
			a.row(names[(i+int(side>0))%3],-long/2+0.05,long/2-0.05,y,deep-0.045,i+int(side>0)*2)
			for j in 5: a.label("价%d" % ((i*2+j)%6),-long/2+0.3+j*0.47,y-0.027,deep+0.0298,0.075,0.036)
		s.pop()
	for k: float in [-1,1]:
		a.box(0,0.12,k*(long/2-0.012),0.56,1.12,0.024,a.accent.darkened(0.1),Shaper.GLOSS)
		if not a.fine: continue
		s.push(Transform3D(Basis(Vector3.UP,0.0 if k>0 else PI),Vector3(0,0,k*long/2)))
		a.label("价%d" % (2 if k>0 else 4),0,0.98,0.002,0.34,0.17)
		for i in 2:
			a.box(0,0.40+i*0.30,0.045,0.46,0.014,0.09,a.STEEL,Shaper.METAL)
			for j in 3: a.goods((["盒·威化","盒·蛋黄派"] if kind==0 else ["药·感冒灵","药·板蓝根"])[i],-0.14+j*0.14,0.414+i*0.30,0.048)
		s.pop()

## 水果岛：四只斜口木箱背靠背，中间高出一层竹篮
static func _fruits(a,long: float) -> void:
	var s: Shaper = a.s
	a.box(0,0,0,0.62,0.10,long-0.06,a.INK)
	a.box(0,0.10,0,0.66,0.40,long,a.WOOD.darkened(0.1),Shaper.WOOD)
	for i in 5 if a.fine else 0: for k: float in [-1,1]: a.box(k*0.336,0.14,(i-2)*0.43,0.012,0.32,0.38,a.WOOD.lightened(0.06),Shaper.WOOD)
	for i in 3:
		for k: float in [-1,1]:
			var z := (i-1)*long/3
			s.push(Transform3D(Basis(Vector3.BACK,-k*0.24),Vector3(k*0.19,0.52,z)))
			a.box(0,0,0,0.33,0.03,long/3-0.05,Color("2f4a34"))
			for m: float in [-1,1]:
				a.box(m*0.17,0,0,0.018,0.09,long/3-0.03,a.WOOD.lightened(0.12),Shaper.WOOD)
				a.box(0,0,m*(long/6-0.02),0.34,0.09,0.018,a.WOOD.lightened(0.12),Shaper.WOOD)
			var n := (i+int(k>0)*2)%4
			if a.fine:
				if n==2: n = 1
				for u in 3: for w in 6: a.fruit((u-1)*0.10,0.03,(w-2.5)*0.104,n,u*2.1+w)
			else: a.box(0,0.03,0,0.30,0.05,long/3-0.08,[Color("bf3a2c"),Color("e58a24"),Color("a9c455"),Color("c23a68")][n])
			s.pop()
	a.box(0,0.50,0,0.05,0.30,long-0.04,a.WOOD.darkened(0.2),Shaper.WOOD)
	a.box(0,0.80,0,0.24,0.025,long-0.02,a.WOOD,Shaper.WOOD)
	if not a.fine: return
	for i in 5:   # 岛脊上的篮子、果汁、价牌
		var z := (i-2)*0.42
		if i%2: for j in 3: a.goods("瓶·橙汁",(j-1)*0.07,0.825,z)
		else:
			s.lathe(Vector3(0,0.825,z),[[0.07,0],[0.105,0.085],[0.112,0.09],[0.095,0.085],[0.06,0.02],[0,0.02]],14,Shaper.STRAW,Color("c49a5e"))
			for j in 5: a.fruit(cos(j*1.256)*0.05,0.87,z+sin(j*1.256)*0.05,0 if i==2 else 1,j)

static func _stationery(a,kind: int,long: float) -> void:
	var s: Shaper = a.s
	var w := 0.62 if kind==3 else 0.58
	a.box(0,0,0,w-0.10,0.08,long-0.08,a.INK)
	a.box(0,0.08,0,w-0.04,0.68,long-0.04,a.accent,Shaper.GLOSS)
	if a.fine: for i in 3: for k: float in [-1,1]:
		a.box(k*(w/2-0.014),0.12,(i-1)*(long/3-0.01),0.014,0.60,long/3-0.05,a.accent.lightened(0.10),Shaper.GLOSS)
		a.box(k*(w/2-0.002),0.60,(i-1)*(long/3-0.01),0.014,0.016,0.16,a.STEEL,Shaper.METAL)
	a.box(0,0.76,0,w+0.04,0.045,long,a.WOOD.lightened(0.15),Shaper.WOOD)
	if not a.fine: return a.box(0,0.805,0,w-0.15,0.14,long-0.4,a.PACK[2])
	if kind==3:   # 地球仪、摞着的本子、插满笔的筒，中间一层小架
		_globe(a,Vector3(0,0.805,-0.62))
		for i in 4: for k: float in [-1,1]:
			for j in 3+(i+int(k>0))%3: a.box(k*0.17,0.805+j*0.021,-0.22+i*0.30,0.15,0.019,0.21,a.PACK[(i*2+j+int(k>0))%10])
			a.flat("本%d" % ((i+int(k>0)*3)%6),k*0.17,0.807+(3+(i+int(k>0))%3)*0.021,-0.22+i*0.30,0.145,0.20)
		for i in 3:
			a.tube(0,0.805,-0.05+i*0.32,0.045,0.11,a.PACK[i*3],14,Shaper.GLOSS)
			for j in 9: a.rod(Vector3(cos(j*2.4)*0.02,0.82,-0.05+i*0.32+sin(j*2.4)*0.02),Vector3(cos(j*2.4)*0.045,0.98+j%3*0.012,-0.05+i*0.32+sin(j*2.4)*0.045),0.0045,a.PACK[(j+i)%10],6,Shaper.PLAIN)
	else:   # 切纸刀、裁剩的纸、装订机、两摞样册
		a.box(0,0.805,-0.45,0.46,0.022,0.40,Color("4f7a68"))
		for i in 9: a.box(-0.21+i*0.05,0.8275,-0.45,0.002,0.001,0.38,Color("c4dcd0"))
		a.box(0,0.828,-0.40,0.30,0.012,0.21,Color("fbfaf4"))
		a.rod(Vector3(0.24,0.85,-0.64),Vector3(0.24,0.97,-0.27),0.012,a.STEEL,8)
		a.rod(Vector3(0.24,0.97,-0.27),Vector3(0.24,0.985,-0.20),0.018,a.INK,8,Shaper.PLAIN)
		a.soft(0,0.805,0.02,0.36,0.11,0.20,Color("d8dcdc"),0.02,0.0,Shaper.GLOSS)
		a.rod(Vector3(-0.12,0.92,0.02),Vector3(-0.12,1.02,0.10),0.010,a.STEEL,6)
		for k: float in [-1,1]: for j in 6: a.box(k*0.14,0.805+j*0.018,0.55,0.21,0.016,0.29,a.PACK[(j+int(k>0)*3)%10])
		for k: float in [-1,1]: a.flat("封%d" % (3 if k<0 else 8),k*0.14,0.914,0.55,0.20,0.28)
		label_card(a,"价1",0,0.805,0.80)

static func _globe(a,o: Vector3,k := 1.0) -> void:
	var s: Shaper = a.s
	s.lathe(o,[[0.085*k,0],[0.085*k,0.01*k],[0.02*k,0.025*k],[0.012*k,0.05*k]],18,Shaper.WOOD,a.WOOD.darkened(0.2))
	var arc := []
	for i in 9: arc.append(o+Vector3(sin(i*PI/8+0.4)*0.128,0.185-cos(i*PI/8+0.4)*0.128,0)*k)
	s.path(arc,0.006*k,6,Shaper.METAL,Color("c8a468"))
	s.ell(o+Vector3(0,0.185,0)*k,Vector3.ONE*0.115*k,24,14,Shaper.GLOSS,Color("3f7fb0"))
	for i in 11:   # 贴着球面的几块陆地
		var d := Vector3(cos(i*2.4),sin(i*1.7)*0.75,sin(i*2.4)).normalized()
		s.push(Transform3D(Basis(Quaternion(Vector3.UP,d)),o+(Vector3(0,0.185,0)+d*0.112)*k))
		s.ell(Vector3.ZERO,Vector3(0.036+i%3*0.012,0.006,0.026+i%2*0.018)*k,9,4,Shaper.PLAIN,[Color("7aa04a"),Color("c9a55c"),Color("8fb060")][i%3])
		s.pop()

## 花艺圆台：三层，水桶在下，花束在中，顶上一大瓶
static func _florist(a) -> void:
	var s: Shaper = a.s
	var n := 28 if a.fine else 9
	s.lathe(Vector3.ZERO,[[0.40,0],[0.42,0.03],[0.42,0.30],[0.44,0.31],[0.44,0.34],[0,0.34]],n,Shaper.WOOD,a.WOOD)
	s.lathe(Vector3(0,0.34,0),[[0.20,0],[0.20,0.26],[0.27,0.27],[0.27,0.30],[0,0.30]],n,Shaper.WOOD,a.WOOD.lightened(0.1))
	if not a.fine:
		s.ell(Vector3(0,0.55,0),Vector3(0.38,0.14,0.38),8,4,Shaper.PLAIN,Color("d8707a"))
		return s.ell(Vector3(0,0.95,0),Vector3(0.24,0.18,0.24),8,4,Shaper.PLAIN,Color("f0e8d2"))
	for i in 6: a.bouquet(cos(i*TAU/6)*0.315,0.34,sin(i*TAU/6)*0.315,i,false)
	s.lathe(Vector3(0,0.64,0),[[0.07,0],[0.10,0.05],[0.105,0.14],[0.06,0.22],[0.075,0.25],[0.055,0.25]],20,Shaper.GLOSS,Color("dfe6e2"))
	for i in 11:
		var d := Vector3(cos(i*2.4)*0.62,1,sin(i*2.4)*0.62).normalized()
		var tip := Vector3(0,0.86,0)+d*(0.24+i%3*0.05)
		a.rod(Vector3(0,0.84,0),tip,0.004,Color("5a8a4c"),4,Shaper.PLAIN)
		a.bloom(tip,[2,5,6,0,4][i%5],d-Vector3.UP*0.5)
		a.frond(Vector3(0,0.88,0)+d*0.06,d+Vector3(sin(i*3.0)*0.4,0,cos(i*3.0)*0.4),0.24,0.055,Color("5f9150").lightened(i%3*0.05))

static func _clothes(a,long: float) -> void:
	var s: Shaper = a.s
	rug(a,0,0,1.45,long+0.8,Color("7a6a5c"))
	a.box(0,0.78,0,0.70,0.045,long,a.WOOD.lightened(0.05),Shaper.WOOD)
	a.box(0,0.28,0,0.60,0.03,long-0.16,a.WOOD.lightened(0.05),Shaper.WOOD)
	for k: float in [-1,1]: for m: float in [-1,1]: a.box(m*0.31,0,k*(long/2-0.06),0.045,0.78,0.045,a.INK)
	if not a.fine:
		a.box(0,0.825,0,0.5,0.14,long-0.3,a.WEAR[1],Shaper.WOOL)
		return
	for i in 5: for k: float in [-1,1]:
		if i==2: continue
		a.folded(k*0.17,0.825,(i-2)*0.34,3+(i+int(k>0))%3,a.WEAR[(i*3+int(k>0))%10])
		a.folded(k*0.15,0.31,(i-2)*0.32,4,a.WEAR[(i*2+5)%10])
	# 台子正中立着一件：半身人台，围巾、帽子
	s.lathe(Vector3(0,0.825,0),[[0.10,0],[0.10,0.012],[0.014,0.02],[0.014,0.12]],18,Shaper.METAL,Color("c8a468"))
	a.loft([a.ring(Vector3(0,0.93,0),0.145,0.105,16),a.ring(Vector3(0,1.02,0),0.125,0.092,16),a.ring(Vector3(0,1.20,0),0.155,0.108,16),a.ring(Vector3(0,1.32,0),0.165,0.085,16),a.ring(Vector3(0,1.375,0),0.08,0.06,16),a.ring(Vector3(0,1.41,0),0.045,0.045,16),a.ring(Vector3(0,1.43,0),0.01,0.01,16)],a.accent.lightened(0.15),Shaper.WOOL)
	a.loft([a.ring(Vector3(0,1.345,0),0.105,0.088,14),a.ring(Vector3(0,1.375,0),0.118,0.10,14),a.ring(Vector3(0,1.415,0),0.090,0.078,14),a.ring(Vector3(0,1.42,0),0.055,0.052,14)],Color("c9a24a"),Shaper.WOOL)
	a.soft(0.06,1.12,0.100,0.065,0.25,0.024,Color("c9a24a"),0.010)
	label_card(a,"价4",0,0.825,0.26)

## 体验台：一整块木台面，平板和电脑摆两排，朝着两边的过道
static func _phones(a,long: float) -> void:
	var s: Shaper = a.s
	a.box(0,0.78,0,0.72,0.055,long,a.WOOD.lightened(0.18),Shaper.WOOD)
	for k: float in [-1,1]:
		a.box(0,0,k*(long/2-0.30),0.56,0.78,0.08,Color("e8ebeb"),Shaper.GLOSS)
		a.box(0,0,k*(long/2-0.30),0.62,0.02,0.34,Color("e8ebeb"),Shaper.GLOSS)
	if not a.fine: return a.box(0,0.835,0,0.4,0.10,long-0.5,a.INK)
	for side: float in [-1,1]:
		s.push(Transform3D(Basis(Vector3.UP,side*PI/2),Vector3.ZERO))
		for i in 4:
			var x := (i-1.5)*0.60
			if i%2:   # 笔记本：键盘面、掀开的屏
				a.soft(x,0.835,0.20,0.31,0.014,0.21,Color("c4ccd0"),0.006,0.0,Shaper.METAL)
				for u in 4: for w in 11: a.box(x+(w-5)*0.025,0.849,0.135+u*0.024,0.021,0.003,0.020,a.INK)
				a.box(x,0.849,0.262,0.09,0.001,0.055,Color("aab4b8"))
				s.push(Transform3D(Basis(Vector3.RIGHT,-0.32),Vector3(x,0.85,0.098)))
				a.soft(0,0,0,0.31,0.205,0.010,Color("c4ccd0"),0.004,0.0,Shaper.METAL)
				a.label("广告%d" % ((i+int(side>0)*2)%3),0,0.008,0.0062,0.295,0.185,a.SHINE)
				s.pop()
			else:   # 平板斜靠在支架上
				s.push(Transform3D(Basis(Vector3.RIGHT,-0.95),Vector3(x,0.845,0.22)))
				a.soft(0,0,0,0.18,0.25,0.009,a.INK,0.004,0.0,Shaper.GLOSS)
				a.label("屏%d" % ((i+int(side>0))%3),0,0.008,0.0055,0.165,0.234,a.SHINE)
				s.pop()
				a.box(x,0.835,0.13,0.08,0.10,0.012,a.STEEL,Shaper.METAL)
			label_card(a,"价%d" % ((i*2+int(side>0))%6),x+0.24,0.835,0.27)
		s.pop()

## 两座玻璃展柜，丝绒座上一件一件单独打着光
static func _pedestals(a,long: float) -> void:
	var s: Shaper = a.s
	rug(a,0,0,1.15,long+0.7,Color("3a3f55"))
	var gold := Color("d9b254")
	for k: float in [-1,1]:
		var z := k*(long/2-0.42)
		a.box(0,0.012,z,0.46,0.05,0.74,gold,Shaper.METAL)
		a.box(0,0.06,z,0.50,0.66,0.78,a.WOOD.lerp(a.accent,0.45),Shaper.WOOD)
		if a.fine: for m: float in [-1,1]:
			a.box(m*0.253,0.12,z,0.008,0.52,0.62,a.WOOD.lerp(a.accent,0.3),Shaper.WOOD)
			a.box(0,0.12,z+m*0.393,0.36,0.52,0.008,a.WOOD.lerp(a.accent,0.3),Shaper.WOOD)
		a.box(0,0.72,z,0.54,0.025,0.82,gold,Shaper.METAL)
		a.box(0,0.745,z,0.50,0.010,0.78,Color("2f2a3a"),Shaper.WOOL)
		for m: float in [-1,1]: for n: float in [-1,1]: a.box(m*0.255,0.745,z+n*0.395,0.014,0.38,0.014,gold,Shaper.METAL)
		a.box(0,1.125,z,0.54,0.02,0.82,gold,Shaper.METAL)
		a.lamp(0,1.105,z,0.40,0.03)
		for m: float in [-1,1]:
			s.glass(Vector3(m*0.258,0.75,z-0.39),Vector3(m*0.258,0.75,z+0.39),Vector3(m*0.258,1.12,z+0.39),Vector3(m*0.258,1.12,z-0.39),Vector3(m,0,0))
			s.glass(Vector3(-0.25,0.75,z+m*0.398),Vector3(0.25,0.75,z+m*0.398),Vector3(0.25,1.12,z+m*0.398),Vector3(-0.25,1.12,z+m*0.398),Vector3(0,0,m))
		if not a.fine: continue
		for i in 3:
			s.lathe(Vector3(0,0.755,z+(i-1)*0.24),[[0.075,0],[0.075,0.05-i%2*0.02],[0,0.05-i%2*0.02]],18,Shaper.WOOL,Color("e8e0d2") if k>0 else Color("4a3f58"))
			if i==1: a.necklace(0,0.785,z,0 if k>0 else 1)
			else: a._box_jewel(0,0.805,z+(i-1)*0.24,1+int(k>0)+i)

## 猫爬架：麻绳柱、三层台、一只窝、垂下来的毛球
static func _cat_tree(a) -> void:
	var s: Shaper = a.s
	var fur: Color = a.CREAM.darkened(0.06)
	var n := 16 if a.fine else 6
	a.soft(0,0,0,0.62,0.06,1.24,fur,0.02)
	for q in [[0.0,-0.38,1.30],[0.12,0.12,0.86],[-0.12,0.42,0.52]]: s.tube(Vector3(q[0],0.05,q[1]),Vector3(q[0],q[2],q[1]),0.05,0.05,n,Shaper.STRAW,Color("c9ab78"),true)
	a.soft(-0.02,0.50,0.40,0.46,0.05,0.42,a.accent.lerp(a.CREAM,0.35),0.02)
	a.soft(0.04,0.84,0.08,0.48,0.05,0.44,fur,0.02)
	a.soft(0,1.28,-0.38,0.44,0.05,0.44,a.accent.lerp(a.CREAM,0.35),0.02)
	if not a.fine: return a.box(0,0.06,-0.38,0.42,0.40,0.42,fur)
	# 带圆门的小屋
	for q in [[0,0.06,-0.60,0.44,0.40,0.03],[-0.205,0.06,-0.39,0.03,0.40,0.42],[0.205,0.06,-0.39,0.03,0.40,0.42],[0,0.46,-0.39,0.46,0.035,0.46]]: a.soft(q[0],q[1],q[2],q[3],q[4],q[5],fur,0.012)
	a.loft([a.ring(Vector3(0,1.33,-0.38),0.20,0.20,20),a.ring(Vector3(0,1.37,-0.38),0.225,0.225,20),a.ring(Vector3(0,1.41,-0.38),0.20,0.20,20),a.ring(Vector3(0,1.36,-0.38),0.16,0.16,20)],a.accent.lightened(0.25),Shaper.WOOL)
	for i in 3:
		var p := Vector3([0.20,-0.20,0.16][i],[0.84,0.84,0.50][i],[-0.08,0.16,0.54][i])
		a.alive(2,95.0,p,func():
			a.rod(p,p-Vector3.UP*0.20,0.0025,a.CREAM,4,Shaper.PLAIN)
			a.s.ell(p-Vector3.UP*0.22,Vector3.ONE*0.030,10,6,Shaper.WOOL,[Color("d8503a"),Color("3f8fa8"),Color("e0b040")][i]))

## 新书台：摊开的、立着的、码成一圈的，两头各一只能坐的矮凳
static func _books(a,long: float) -> void:
	var s: Shaper = a.s
	rug(a,0,0,1.5,long+1.0,Color("5a3f38"))
	a.box(0,0,0,0.60,0.08,long-0.10,a.INK)
	a.box(0,0.08,0,0.66,0.58,long-0.04,a.WOOD,Shaper.WOOD)
	if a.fine: for i in 3: for k: float in [-1,1]: a.box(k*0.334,0.13,(i-1)*0.54,0.012,0.48,0.48,a.WOOD.lightened(0.08),Shaper.WOOD)
	a.box(0,0.66,0,0.74,0.04,long,a.WOOD.lightened(0.08),Shaper.WOOD)
	for k: float in [-1,1]: a.stool(0,k*(long/2+0.36),0.46)
	if not a.fine: return a.box(0,0.70,0,0.55,0.12,long-0.3,a.PACK[0])
	for i in 5:
		for k: float in [-1,1]:
			var n := 2+(i*2+int(k>0))%4
			for j in n: a.box(k*0.21+j%2*0.006,0.70+j*0.028,(i-2)*0.32,0.17,0.026,0.24,a.Sheet.TONE["封%d" % ((i*2+int(k>0)*5)%12)])
			a.flat("封%d" % ((i*2+int(k>0)*5)%12),k*0.21,0.7015+n*0.028,(i-2)*0.32,0.168,0.238)
	for i in 3:   # 当中立着的几本，靠在小铁架上
		s.push(Transform3D(Basis(Vector3.RIGHT,-0.22),Vector3(0,0.71,-0.48+i*0.50)))
		a.goods("封%d" % (i*4+1),0,0,0.0,1.25)
		s.pop()
		a.box(0,0.70,-0.50+i*0.50,0.10,0.012,0.09,a.STEEL,Shaper.METAL)

## 架子鼓。鼓面、镲片在 沿街店面.gd 的 KIT 里对着位置，敲得响
static func _drums(a) -> void:
	var s: Shaper = a.s
	var n := 24 if a.fine else 6
	var shell: Color = [Color("8a2f34"),Color("2f4f7a")][a.variant]
	var chrome := Color("d0d6d8")
	rug(a,0,0,1.5,1.45,Color("3a3436"))
	if not a.fine:
		a.box(0,0.02,0.22,0.50,0.50,0.40,shell)
		for k: float in [-1,1]: a.box(k*0.35,0.45,-0.15,0.30,0.16,0.30,shell)
		return a.box(0,0.44,-0.48,0.36,0.07,0.36,a.INK)
	s.tube(Vector3(0,0.29,0.02),Vector3(0,0.29,0.42),0.27,0.27,n,Shaper.GLOSS,shell)   # 底鼓，朝着门
	s.tube(Vector3(0,0.29,0.421),Vector3(0,0.29,0.425),0.255,0.255,n,Shaper.PLAIN,Color("efe9dc"),true)
	if a.fine:
		for z: float in [0.02,0.42]: s.tube(Vector3(0,0.29,z-0.014),Vector3(0,0.29,z+0.014),0.280,0.280,n,Shaper.WOOD,a.WOOD.darkened(0.3))
		s.tube(Vector3(0,0.29,0.4255),Vector3(0,0.29,0.427),0.10,0.10,20,Shaper.PLAIN,shell,true)
		for i in 8: a.rod(Vector3(cos(i*TAU/8)*0.283,0.29+sin(i*TAU/8)*0.283,0.05),Vector3(cos(i*TAU/8)*0.283,0.29+sin(i*TAU/8)*0.283,0.39),0.005,chrome,5)
	for q in KIT:
		var o := Vector3(q[1],q[2],q[3])
		if q[0]=="鼓":
			s.lathe(o-Vector3.UP*q[5],[[q[4],0],[q[4],q[5]]],n,Shaper.GLOSS,shell)
			s.lathe(o,[[q[4]*1.03,-0.018],[q[4]*1.03,0.004],[q[4]*0.97,0.002],[0,0]],n,Shaper.PLAIN,Color("f2eee2"))
			if a.fine:
				s.lathe(o,[[q[4]*1.045,-0.020],[q[4]*1.05,-0.004],[q[4]*1.02,0.008]],n,Shaper.METAL,chrome)
				for i in 6: a.rod(o+Vector3(cos(i*TAU/6)*q[4]*1.04,-0.01,sin(i*TAU/6)*q[4]*1.04),o+Vector3(cos(i*TAU/6)*q[4]*1.04,-q[5]+0.01,sin(i*TAU/6)*q[4]*1.04),0.005,chrome,5)
		else:
			s.lathe(o,[[q[4],0],[q[4]*0.5,0.014],[0.045,0.020],[0.035,0.036],[0,0.040]],n,Shaper.METAL,Color("d9b254"))
			s.lathe(o,[[q[4],-0.001],[0,0.012]],n,Shaper.METAL,Color("b8923e"))
			if a.fine: a.rod(o+Vector3.UP*0.02,o+Vector3.UP*0.07,0.008,chrome,6)
		var foot := Vector3(o.x,0.012,o.z)
		if q[2]<0.7 or q[0]=="镲":
			a.rod(foot,o-Vector3.UP*(q[5]+0.0),0.011,chrome,6 if a.fine else 3)
			if a.fine: for i in 3: a.rod(foot+Vector3(cos(i*TAU/3)*0.16,0,sin(i*TAU/3)*0.16),foot+Vector3.UP*0.22,0.009,chrome,5)
		elif a.fine: a.rod(Vector3(o.x*0.4,0.54,0.12),o-Vector3.UP*q[5]*0.6,0.011,chrome,6)
	a.stool(0,-0.48,0.50)

## 架子鼓的各件：[鼓还是镲, x, 面高, z, 半径, 多深, 音高, 响多久]，坐标以中岛正中为原点
const KIT := [["鼓",-0.33,0.62,-0.14,0.155,0.13,190,0.22],["鼓",-0.16,0.78,0.10,0.125,0.17,150,0.38],["鼓",0.17,0.78,0.10,0.135,0.18,118,0.42],["鼓",0.38,0.56,-0.20,0.165,0.30,82,0.55],["镲",-0.46,0.90,0.18,0.16,0.0,4100,0.5],["镲",0.45,1.05,0.20,0.20,0.0,3300,1.3]]

static func _tools(a,long: float) -> void:
	var s: Shaper = a.s
	a.box(0,0,0,0.56,0.09,long-0.08,a.INK)
	a.box(0,0.09,0,0.62,0.66,long-0.02,Color("b8382c"),Shaper.GLOSS)
	a.box(0,0.75,0,0.68,0.05,long,a.WOOD.darkened(0.1),Shaper.WOOD)
	if not a.fine: return a.box(0,0.80,0,0.5,0.14,long-0.4,a.PACK[3])
	for k: float in [-1,1]: for i in 4: for j in 3:   # 工具柜的抽屉
		a.box(k*0.314,0.12+j*0.21,(i-1.5)*(long/4-0.01),0.012,0.19,long/4-0.05,Color("c84a3c"),Shaper.GLOSS)
		a.box(k*0.326,0.26+j*0.21,(i-1.5)*(long/4-0.01),0.014,0.016,long/4-0.16,a.STEEL,Shaper.METAL)
	for i in 4:   # 一卷卷电线、水管
		var c: Color = [Color("c8382c"),Color("2f5f9a"),Color("d9a92a"),Color("3a7a4a")][i]
		for j in 3:
			var loop := []
			for m in 17: loop.append(Vector3(cos(m*TAU/16)*(0.115-j%2*0.01),0.815+j*0.026,-0.88+i*0.29+sin(m*TAU/16)*(0.115-j%2*0.01)))
			s.path(loop,0.014,6,Shaper.GLOSS,c)
	# 台钳、工具箱、卷尺
	a.box(0.12,0.80,0.42,0.12,0.05,0.16,Color("3f6a8a"),Shaper.GLOSS)
	a.box(0.12,0.85,0.38,0.13,0.08,0.035,Color("3f6a8a"),Shaper.GLOSS)
	a.box(0.12,0.85,0.46,0.13,0.08,0.035,Color("3f6a8a"),Shaper.GLOSS)
	a.rod(Vector3(0.12,0.865,0.46),Vector3(0.12,0.865,0.60),0.012,a.STEEL,8)
	a.rod(Vector3(0.05,0.865,0.59),Vector3(0.19,0.865,0.59),0.006,a.STEEL,6)
	a.soft(-0.10,0.80,0.80,0.40,0.17,0.20,Color("d9a92a"),0.02,0.0,Shaper.GLOSS)
	a.box(-0.10,0.93,0.80,0.41,0.02,0.21,a.INK)
	s.path([Vector3(-0.20,0.97,0.80),Vector3(-0.19,1.03,0.80),Vector3(-0.01,1.03,0.80),Vector3(0.0,0.97,0.80)],0.011,8,Shaper.GLOSS,a.INK)
	for i in 3: s.lathe(Vector3(-0.22+i*0.10,0.80,0.52),[[0.038,0],[0.040,0.006],[0.040,0.030],[0.036,0.036],[0,0.036]],14,Shaper.GLOSS,Color("e0b52e"))

static func _fish(a,c: Color) -> void:
	a.mold("冰鱼"+c.to_html(),0,0,0,func():
		var rings := []
		for q in [[-0.20,0.004,0.004],[-0.17,0.026,0.018],[-0.10,0.045,0.026],[0.0,0.050,0.028],[0.10,0.030,0.018],[0.16,0.012,0.008]]:
			var line := []
			for i in 10: line.append(Vector3(q[0],sin(i*TAU/10)*q[2],cos(i*TAU/10)*q[1]))
			rings.append(line)
		a.loft(rings,c,Shaper.GLOSS)
		for k: float in [-1,1]: a.frond(Vector3(0.15,0,0),Vector3(1,0.02,k*0.8),0.085,0.045,c.darkened(0.25),0.0)
		a.frond(Vector3(-0.05,0.01,0.04),Vector3(0.6,0.1,1),0.05,0.03,c.darkened(0.2),0.0)
		a.s.ell(Vector3(-0.165,0.010,0.013),Vector3.ONE*0.006,6,4,Shaper.GLOSS,a.INK))

# ───────── 橱窗 ─────────
## 门旁边玻璃后头的一段陈列，宽一米，原点在台子正中，+Z 朝街。空着的那半边门脸用，位置在 沿街陈设.gd 的 room()
static func window(a,kind: int) -> void:
	var s: Shaper = a.s
	var top := 0.46
	var base: Color = a.WOOD if kind in [5,6,7,10,14,16,17,21] else Color("e9e6dd")
	a.box(0,0,0,0.92,0.06,0.36,a.INK)
	a.box(0,0.06,0,0.98,0.37,0.42,a.accent.lerp(base,0.55),Shaper.WOOD if base==a.WOOD else Shaper.GLOSS)
	a.box(0,0.43,0,1.02,0.03,0.46,base,Shaper.WOOD if base==a.WOOD else Shaper.GLOSS)
	var step := func(x: float,h: float,w := 0.26) -> void: a.box(x,top,-0.05,w,h,0.24,a.accent.lerp(a.CREAM,0.6),Shaper.GLOSS)
	match kind:
		0:
			step.call(0,0.16)
			for i in 6: a.goods(["酒·枕河春","酒·云上","酒·雪原"][i%3],-0.38+i*0.152,top+(0.16 if i in [2,3] else 0.0),-0.02,1.2)
			for i in 5: a.goods("罐·可乐",-0.32+i*0.16,top,0.15)
		1,20:
			for i in 3:
				var x := (i-1)*0.32
				s.lathe(Vector3(x,top,0),[[0.09,0],[0.14,0.10],[0.148,0.105],[0.125,0.10],[0.08,0.02],[0,0.02]],16,Shaper.STRAW,Color("c49a5e"))
				for j in 7: a.fruit(x+cos(j*2.4)*0.065*float(j>0),top+0.05+float(j==0)*0.05,sin(j*2.4)*0.065*float(j>0),[0,1,3][i],j)
		2:
			step.call(0,0.14,0.4)
			for i in 6: a.goods(a.STOCK["药品"][0][i],-0.36+i*0.145,top+(0.14 if i in [2,3] else 0.0),0,1.35)
		3,24,18:
			_globe(a,Vector3(-0.30,top,0),0.9)
			for i in 4: a.goods("本%d" % i,-0.05+i*0.145,top,-0.05+i%2*0.08,1.25)
			if kind==18: for i in 5: a.box(-0.05+i*0.09,top,0.16,0.072,0.072,0.072,a.TINT[i].lerp(a.CREAM,0.15),Shaper.WOOD)
		4,19:
			for i in 3: a.bouquet((i-1)*0.32,top,0,[0,3,1][i] if kind==4 else 3,false)
		5,7,21:
			for i in 2: s.lathe(Vector3(-0.26+i*0.30,top,0),[[0.10,0],[0.15,0.08],[0.14,0.20],[0.08,0.25],[0.085,0.28],[0,0.285]],20,Shaper.GLOSS,[Color("6a3f2c"),Color("3f5a58")][i])
			for i in 4: a.goods("茶%d" % i,0.24+i%2*0.13,top+i/2*0.135,0,1.0)
		6:
			for i in 3:
				s.lathe(Vector3((i-1)*0.32,top,0),[[0.07,0],[0.07,0.008],[0.012,0.02],[0.012,0.12-i%2*0.05],[0.13,0.13-i%2*0.05],[0.13,0.138-i%2*0.05],[0,0.138-i%2*0.05]],20,Shaper.GLOSS,Color("f4f1ea"))
				a.cake((i-1)*0.32,top+0.138-i%2*0.05,0,[0,5,3][i])
		8:
			for i in 3:
				step.call((i-1)*0.32,0.06+i%2*0.16)
				a.shoe((i-1)*0.32,top+0.06+i%2*0.16,-0.03,i*3+1)
		10,13:
			if kind==10:
				s.push(Transform3D(Basis.IDENTITY,Vector3(0,top,0)))
				a.dummy(-0.26,0,a.accent.lightened(0.18))
				s.pop()
			else: a.folded(-0.26,top,0,5,a.WEAR[1])
			a.soft(0.18,top,0.02,0.27,0.20,0.11,a.WEAR[4],0.03,0.0,Shaper.GLOSS)
			s.path([Vector3(0.11,top+0.19,0.02),Vector3(0.13,top+0.28,0.02),Vector3(0.23,top+0.28,0.02),Vector3(0.25,top+0.19,0.02)],0.008,6,Shaper.GLOSS,a.WEAR[4].darkened(0.3))
			a.folded(0.38,top,0,2,a.WEAR[2])
		11:
			for i in 3:
				step.call((i-1)*0.32,0.05+i%2*0.12)
				a.goods("壳%d" % (i*2),(i-1)*0.32,top+0.05+i%2*0.12,0,1.3)
		12:
			for i in 3:
				step.call((i-1)*0.32,0.04+i%2*0.14)
				a.necklace((i-1)*0.32,top+0.04+i%2*0.14,-0.02,i)
		15:
			for i in 4: a.goods(["袋·猫粮","袋·狗粮","袋·小鱼干","袋·冻干"][i],-0.30+i*0.20,top,-0.05,1.4)
			for i in 3: s.ell(Vector3(-0.2+i*0.2,top+0.03,0.15),Vector3.ONE*0.030,10,6,Shaper.WOOL,a.PACK[i*3])
		16:
			for i in 5:
				step.call((i-2)*0.19,0.02+absf(i-2)*0.05,0.17)
				a.goods("封%d" % (i*2),(i-2)*0.19,top+0.02+absf(i-2)*0.05,0.02,1.25)
		17:
			a.guitar(-0.18,top+0.02,Color("c98a4a"),0.95)
			a.rod(Vector3(-0.18,top,0.02),Vector3(-0.18,top+0.30,0.0),0.012,a.INK,6,Shaper.PLAIN)
			s.lathe(Vector3(0.28,top,0),[[0.10,0],[0.105,0.02],[0.07,0.12],[0.12,0.28],[0.122,0.32],[0,0.325]],18,Shaper.WOOD,Color("a9622f"))
		22:
			for i in 3: s.lathe(Vector3(-0.34+i*0.17,top,0),[[0.07,0],[0.075,0.01],[0.075,0.15],[0.07,0.16],[0,0.158]],16,Shaper.GLOSS,[Color("b8382c"),Color("2f5f9a"),Color("d9a92a")][i])
			a.soft(0.28,top,0,0.34,0.17,0.18,Color("d9a92a"),0.02,0.0,Shaper.GLOSS)
			a.box(0.28,top+0.13,0,0.35,0.02,0.19,a.INK)
		23:
			for i in 5: s.tube(Vector3(-0.38+i*0.19,top,-0.02),Vector3(-0.38+i*0.19,top+0.5+i%2*0.12,-0.06),0.055,0.055,14,Shaper.WOOL,a.WEAR[(i*3+1)%10].lightened(0.12),true)
		_:
			a.vase(-0.28,top,0)
			a.vase(0.28,top,0)
			_globe(a,Vector3(0,top,0),1.0)
