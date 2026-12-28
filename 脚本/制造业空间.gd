extends RefCounted
## C 第五轮空间美术：工艺区和物流区有实体层次。主机、皮带、原料/取放点与通行位置不迁移。
const E := preload("res://脚本/制造业实体.gd")
const F := 0.06
const DARK := Color("3a4245")
const STEEL := Color("b7c0c2")
const GOLD := Color("c59b4f")
const WHITE := Color("e3e4dc")
const TITLES := {
	"奶":["灌装封装","样品检验","冷链周转"],"月饼":["糕点成型","抽样检验","包装周转"],
	"毛衣":["绒纺缝制","样衣整烫","成衣入库"],"木板":["家具备料","板件试装","木料周转"],
	"砌块":["成型振捣","样块养护","成品码垛"],"轴":["民用加工","零件量检","零件周转"],
	"书":["印刷装订","裁切检验","纸品周转"],"药板":["外包装区","样件检查","空包装周转"],"电路板":["民用装配","板卡灯检","防静电周转"]
}

static func b(s: Shaper,p: Vector3,d: Vector3,m: int,c: Color) -> void:
	E.b(s,p,d,m,c)

static func tube(s: Shaper,a: Vector3,z: Vector3,r: float,c: Color=STEEL,m := Shaper.INDUSTRIAL_STEEL) -> void:
	s.tube(a,z,r,r,16,m,c,true)

static func titles(make: String) -> Array:
	return TITLES[make]

static func heavy(make: String) -> bool:
	return make in ["木板","砌块","轴"]

static func steel_color(make: String) -> Color:
	return Color("678075") if make=="轴" else Color("6f7778") if heavy(make) else Color("b8c3c7")

## OH钢架：替代原来的细短杆，使用双弦杆、实腹檩条、横向腹杆和柱间螺栓连接。
## 下弦高于吊装和行走区域，不改变原屋面或碰撞。
static func trusses(s: Shaper,make: String,tint: Color) -> void:
	var beam := steel_color(make)
	for z: float in [-48,-44,-40,-36,-32,-28]:
		for y: float in [6.88,7.30]:
			b(s,Vector3(0,y,z),Vector3(43.7,0.105,0.24),Shaper.INDUSTRIAL_PAINT,beam)
			b(s,Vector3(0,y+0.061,z),Vector3(43.7,0.025,0.31),Shaper.INDUSTRIAL_STEEL,beam.lightened(0.12))
			b(s,Vector3(0,y-0.061,z),Vector3(43.7,0.025,0.31),Shaper.INDUSTRIAL_STEEL,beam.darkened(0.12))
		for i in 16:
			var x := -20.6+i*2.66
			for side: float in [-1,1]:
				tube(s,Vector3(x,6.91,z+side*0.10),Vector3(x+1.33,7.27,z+side*0.10),0.029,beam)
				tube(s,Vector3(x+1.33,7.27,z+side*0.10),Vector3(x+2.65,6.91,z+side*0.10),0.029,beam)
			if i%2==0: b(s,Vector3(x,7.09,z),Vector3(0.065,0.40,0.17),Shaper.INDUSTRIAL_STEEL,beam)
		for x: float in [-21.72,7.88,21.73]:
			b(s,Vector3(x,6.79,z),Vector3(0.29,0.20,0.39),Shaper.INDUSTRIAL_STEEL,beam.darkened(0.18))
			for zz: float in [z-0.135,z+0.135]:
				b(s,Vector3(x,6.67,zz),Vector3(0.10,0.045,0.10),Shaper.INDUSTRIAL_STEEL,STEEL)
	# 贴顶纵向檩条联结横向桁架；重工业深色钢，洁净车间浅灰。
	for x: float in [-19,-10,0,10,19]:
		b(s,Vector3(x,7.35,-38),Vector3(0.16,0.076,23.9),Shaper.INDUSTRIAL_PAINT,beam)
	# 加工区主机正上方的悬吊式桥架，桥架连接旧机头顶部，不触及玩家。
	for x: float in [-14.55,-10.2]:
		tube(s,Vector3(x,3.05,-31.60),Vector3(x,6.79,-31.60),0.041,STEEL)
		b(s,Vector3(x,5.12,-31.6),Vector3(0.26,0.13,0.28),Shaper.INDUSTRIAL_STEEL,beam)
	for z: float in [-31.83,-31.34]:
		b(s,Vector3(-12.38,5.17,z),Vector3(4.46,0.13,0.095),Shaper.INDUSTRIAL_PAINT,beam)
	for k in 17:
		b(s,Vector3(-14.49+k*0.265,5.10,-31.59),Vector3(0.045,0.07,0.60),Shaper.INDUSTRIAL_STEEL,beam.lightened(0.1))

## 色带由工厂自身局部坐标投射，保留原有黄色走道边线和地面高度。
static func zones(s: Shaper,make: String,d: Dictionary) -> void:
	var old: Color = d.ground.darkened(.15 if heavy(make) else .10)
	var quiet := old.lerp(Color("54726e") if not heavy(make) else Color("7d7a70"),0.47)
	if make=="月饼": quiet=old.lerp(Color("87947f"),0.25)
	var work := old.lerp(Color("aabcb2") if not heavy(make) else Color("7b817c"),0.32)
	# 行人通道为较暗的环氧分色，而生产区域与物流区域材质区分。
	s.box(-15.75,F+0.0083,-37.08,6.97,F+0.0100,-34.63,Shaper.INDUSTRIAL_EPOXY,quiet)
	s.box(-21.5,F+0.0083,-33.75,7.55,F+0.0100,-31.52,Shaper.INDUSTRIAL_EPOXY,work)
	s.box(-20.75,F+0.0084,-29.47,7.55,F+0.0102,-26.37,Shaper.INDUSTRIAL_EPOXY,work)
	for q in [[-21.35,-44.55,-15.34,-41.40],[-5.72,-49.65,-0.66,-45.47]]:
		s.box(q[0],F+0.010,q[1],q[2],F+0.012,q[3],Shaper.INDUSTRIAL_EPOXY,quiet.lightened(0.07))
	# 物流通道与出货格，保留原标线在其上方；仓储区别于食品洁净区。
	s.box(10.45,F+0.0083,-47.0,16.7,F+0.0105,-29.0,Shaper.INDUSTRIAL_EPOXY,Color("8a9796"))
	for x: float in [-14.0,1.9]:
		for i in 5:
			b(s,Vector3(x+(i-2)*0.34,F+0.023,-35.86),Vector3(0.20,0.007,2.04),Shaper.INDUSTRIAL_PAINT,WHITE)
	# 通道方向箭头和转角的窄反光条，不加台阶。
	for x: float in [-10.0,-4.0,5.8]:
		for sign_: float in [-1,1]:
			s.push(Transform3D(Basis(Vector3.UP,sign_*PI/4),Vector3(x,F+0.023,-36.25+sign_*0.15)))
			b(s,Vector3.ZERO,Vector3(0.48,0.006,0.068),Shaper.INDUSTRIAL_PAINT,WHITE)
			s.pop()
	# 物料装卸区内侧地面防滑金属踏板（不凸起）。
	for x: float in [-18.2,-12.6,-6.5,1.0]:
		b(s,Vector3(x,F+0.023,-32.18),Vector3(1.15,0.008,0.64),Shaper.INDUSTRIAL_EPOXY,quiet.darkened(0.18))
		for i in 8:
			b(s,Vector3(x-0.49+i*0.14,F+0.028,-32.18),Vector3(0.032,0.008,0.56),Shaper.INDUSTRIAL_PAINT,quiet.lightened(0.08))
	# 悬挂的真实区域标牌，连接屋架，两面文字在厂子._marks。
	for x: float in [-15.0,-4.0,5.2]:
		for dx: float in [-0.85,0.85]:
			tube(s,Vector3(x+dx,4.00,-35.0),Vector3(x+dx,6.77,-35.0),0.019,DARK)
		E.bevel(s,Vector3(x,3.82,-35.0),Vector3(2.35,0.38,0.12),0.022,Shaper.INDUSTRIAL_PAINT,Color("294b53"))
		b(s,Vector3(x,3.66,-35.0),Vector3(2.25,0.04,0.14),Shaper.INDUSTRIAL_PAINT,GOLD)

## 九种设备各自的下一段生产线，不止替换颜色。支撑在既有皮带内侧，操作侧完全开放。
## z=-31.35 是原皮带碰撞范围内，所有低处部件都在其顶面以上或同一投影。
static func processing(s: Shaper,make: String,tint: Color) -> void:
	var z := -31.32
	var a := -9.15
	var e := -6.00
	var mid := (a+e)*0.5
	var beam := steel_color(make)
	# 后侧支腿位于原皮带碰撞投影中；不改变交互或人员通道。
	for x: float in [a,e]:
		b(s,Vector3(x,1.62,z),Vector3(0.125,1.38,0.16),Shaper.INDUSTRIAL_STEEL,beam)
		b(s,Vector3(x,2.30,z),Vector3(0.26,0.10,0.25),Shaper.INDUSTRIAL_PAINT,tint.darkened(0.25))
		b(s,Vector3(x,1.03,z),Vector3(0.25,0.065,0.28),Shaper.INDUSTRIAL_STEEL,STEEL)
	match make:
		"奶","药板":
			# 灌装后检查罩 / 洁净外包装观察罩。操作侧保留全开。
			E.bevel(s,Vector3(mid,2.46,-31.05),Vector3(3.41,0.34,1.12),0.07,Shaper.INDUSTRIAL_STEEL,STEEL)
			for i in 4:
				var x := a+i*1.05
				b(s,Vector3(x,1.74,-31.40),Vector3(0.065,1.36,0.075),Shaper.INDUSTRIAL_STEEL,STEEL)
				if i<3:
					s.glass(Vector3(x+0.04,1.15,-31.40),Vector3(x+1.01,1.15,-31.40),Vector3(x+1.01,2.28,-31.40),Vector3(x+0.04,2.28,-31.40),Vector3.BACK)
					b(s,Vector3(x+0.52,1.15,-31.39),Vector3(0.98,0.06,0.085),Shaper.INDUSTRIAL_STEEL,STEEL)
					b(s,Vector3(x+0.52,2.28,-31.39),Vector3(0.98,0.06,0.085),Shaper.INDUSTRIAL_STEEL,STEEL)
			if make=="奶":
				for x: float in [-8.35,-7.15]:
					s.lathe(Vector3(x,2.66,-31.20),[[0.25,0],[0.27,0.06],[0.27,0.41],[0.20,0.52],[0.07,0.56],[0.07,0.63],[0,0.63]],28,Shaper.INDUSTRIAL_STEEL,STEEL)
					tube(s,Vector3(x,3.29,-31.20),Vector3(x,4.12,-31.20),0.055)
				tube(s,Vector3(-8.35,4.12,-31.20),Vector3(-7.15,4.12,-31.20),0.055)
			else:
				for x: float in [-8.55,-7.58,-6.60]:
					E.bevel(s,Vector3(x,2.77,-31.04),Vector3(0.83,0.25,0.86),0.028,Shaper.INDUSTRIAL_PAINT,Color("cbd8d7"))
					for k in 5: b(s,Vector3(x-0.28+k*0.14,2.91,-31.04),Vector3(0.065,0.012,0.71),Shaper.INDUSTRIAL_STEEL,Color("6c8288"))
		"月饼":
			# 烘焙冷却段的拱型罩、不锈钢防护板与排热风管，开放式产品观察窗。
			for i in 3:
				var x := a+0.52+i*1.05
				E.bevel(s,Vector3(x,2.40,-31.03),Vector3(1.00,0.45,1.03),0.085,Shaper.INDUSTRIAL_STEEL,STEEL)
				E.bevel(s,Vector3(x,2.41,-30.495),Vector3(0.76,0.29,0.035),0.045,Shaper.INDUSTRIAL_POLYMER,Color("4b4540"))
				for k in 5:
					b(s,Vector3(x-0.29+k*0.145,2.41,-30.47),Vector3(0.07,0.17,0.018),Shaper.INDUSTRIAL_STEEL,Color("9f9483"))
				b(s,Vector3(x,1.60,-31.41),Vector3(0.99,1.05,0.11),Shaper.INDUSTRIAL_STEEL,STEEL)
				for k in 5: b(s,Vector3(x,1.21+k*0.16,-31.34),Vector3(0.77,0.04,0.045),Shaper.INDUSTRIAL_STEEL,Color("938d82"))
				tube(s,Vector3(x,2.67,-31.15),Vector3(x,3.48,-31.15),0.18,STEEL)
			b(s,Vector3(mid,3.60,-31.15),Vector3(3.50,0.35,0.42),Shaper.INDUSTRIAL_STEEL,STEEL)
		"毛衣":
			# 卷布、导纱架与成衣整理带：纺织厂特有柔软的物料形态。
			for x: float in [a,e]:
				tube(s,Vector3(x,2.29,z),Vector3(x,2.83,z),0.052,STEEL)
			tube(s,Vector3(a,2.83,z),Vector3(e,2.83,z),0.058,STEEL)
			for i in 8:
				var x := a+0.22+i*0.38
				var c: Color = [Color("a77677"),Color("d7c7b2"),Color("73949a"),Color("b7a078")][i%4]
				s.lathe(Vector3(x,2.32,z),[[0.13,0],[0.145,0.07],[0.12,0.35],[0.045,0.40],[0.045,0.44],[0,0.44]],22,Shaper.WOOL,c)
				tube(s,Vector3(x,2.76,z),Vector3(x,2.83,z),0.009,WHITE,Shaper.CLOTH)
			for i in 4:
				var x := a+0.42+i*0.78
				var c: Color = [Color("aa7776"),Color("c2b39e"),Color("789298"),tint][i]
				s.push(Transform3D(Basis(Vector3.RIGHT,PI/2.0),Vector3(x,1.93,-31.37)))
				s.lathe(Vector3.ZERO,[[0.22,0],[0.22,0.08],[0.18,0.085],[0.18,0.0]],20,Shaper.WOOL,c)
				s.pop()
				b(s,Vector3(x,1.60,-31.35),Vector3(0.55,0.65,0.055),Shaper.WOOL,c)
		"木板":
			# 封闭的集尘罩，独立矩形金属管路走向旧上排风。
			for x: float in [-8.40,-6.80]:
				E.bevel(s,Vector3(x,2.42,-31.07),Vector3(1.42,0.26,1.05),0.055,Shaper.INDUSTRIAL_PAINT,Color("a89a80"))
				s.hexa([Vector3(x-.61,2.52,-31.55),Vector3(x+.61,2.52,-31.55),Vector3(x+.61,2.52,-30.57),Vector3(x-.61,2.52,-30.57),Vector3(x-.19,3.03,-31.32),Vector3(x+.19,3.03,-31.32),Vector3(x+.19,3.03,-30.82),Vector3(x-.19,3.03,-30.82)],Shaper.INDUSTRIAL_STEEL,STEEL)
				tube(s,Vector3(x,3.03,-31.07),Vector3(x,4.22,-31.07),0.14,STEEL)
				for k in 4: b(s,Vector3(x-.45+k*.30,1.85,-31.38),Vector3(.19,.85,.08),Shaper.VENEER,Color("ae8a5b").darkened(k*.055))
			tube(s,Vector3(-8.40,4.22,-31.07),Vector3(-6.80,4.22,-31.07),0.16,STEEL)
		"砌块":
			# 重型压坯段：厚实有筋的机架、模具护罩及上部传动箱。
			for x: float in [a+0.18,e-0.18]:
				E.bevel(s,Vector3(x,2.29,-31.27),Vector3(0.38,1.38,0.41),0.04,Shaper.INDUSTRIAL_PAINT,Color("7b8585"))
				for y: float in [1.55,1.95,2.38,2.78]: b(s,Vector3(x,y,-31.04),Vector3(0.31,0.085,0.065),Shaper.INDUSTRIAL_STEEL,DARK)
			E.bevel(s,Vector3(mid,2.90,-31.20),Vector3(2.70,0.45,0.83),0.055,Shaper.INDUSTRIAL_STEEL,beam)
			for i in 6:
				var x := a+0.55+i*0.42
				b(s,Vector3(x,2.90,-30.76),Vector3(0.18,0.31,0.055),Shaper.INDUSTRIAL_PAINT,GOLD if i%2 else DARK)
			for x: float in [-8.48,-6.68]:
				s.lathe(Vector3(x,3.14,-31.20),[[0.19,0],[0.24,0.07],[0.24,0.31],[0.17,0.39],[0,0.39]],24,Shaper.INDUSTRIAL_STEEL,STEEL)
		"轴":
			# 民用零件生产线的带视窗安全护罩，背侧机柜与泛用传动件。
			E.bevel(s,Vector3(mid,2.57,-31.08),Vector3(3.43,0.52,0.96),0.055,Shaper.INDUSTRIAL_PAINT,Color("597466"))
			for i in 3:
				var x := a+0.52+i*1.05
				E.bevel(s,Vector3(x,1.69,-31.42),Vector3(0.98,1.18,0.15),0.025,Shaper.INDUSTRIAL_STEEL,Color("6f8282"))
				E.bevel(s,Vector3(x,1.84,-31.325),Vector3(0.73,0.57,0.045),0.03,Shaper.INDUSTRIAL_POLYMER,DARK)
				s.glass(Vector3(x-.33,1.58,-31.29),Vector3(x+.33,1.58,-31.29),Vector3(x+.33,2.10,-31.29),Vector3(x-.33,2.10,-31.29),Vector3.BACK)
				for y: float in [1.22,2.19]: b(s,Vector3(x,y,-31.31),Vector3(0.75,0.065,0.055),Shaper.INDUSTRIAL_STEEL,STEEL)
			for x: float in [-8.40,-6.82]:
				E.bevel(s,Vector3(x,2.97,-31.12),Vector3(1.00,0.30,0.82),0.035,Shaper.INDUSTRIAL_PAINT,Color("6d8277"))
				for i in 7: b(s,Vector3(x-.36+i*.12,3.13,-31.12),Vector3(.06,.025,.63),Shaper.INDUSTRIAL_STEEL,DARK)
		"书":
			# 印刷品引导辊与四色料盒。保持带面上的书样可见。
			for i in 4:
				var x := a+0.42+i*0.77
				var c: Color = [Color("4b9cad"),Color("b65c83"),Color("c9ac54"),Color("42474b")][i]
				E.bevel(s,Vector3(x,2.46,-31.17),Vector3(.68,.38,.78),0.034,Shaper.INDUSTRIAL_PAINT,c)
				tube(s,Vector3(x,2.16,-31.42),Vector3(x,2.16,-30.77),.10,STEEL)
				for z0: float in [-31.44,-30.75]:
					tube(s,Vector3(x,2.16,z0-.025),Vector3(x,2.16,z0+.025),.15,c,Shaper.INDUSTRIAL_PAINT)
				E.bevel(s,Vector3(x,1.60,-31.40),Vector3(.67,.92,.13),.025,Shaper.INDUSTRIAL_PAINT,c.darkened(.16))
			b(s,Vector3(mid,2.79,-31.10),Vector3(3.37,0.18,.95),Shaper.INDUSTRIAL_STEEL,STEEL)
		"电路板":
			# 民用板卡的防静电观察/检测段，显示、观察窗和灯检台都为视觉模型。
			E.bevel(s,Vector3(mid,2.45,-31.08),Vector3(3.45,.39,.96),.055,Shaper.INDUSTRIAL_PAINT,Color("aebac5"))
			for i in 3:
				var x := a+.52+i*1.05
				for dx: float in [-.49,.49]: b(s,Vector3(x+dx,1.74,-31.40),Vector3(.07,1.26,.08),Shaper.INDUSTRIAL_STEEL,STEEL)
				s.glass(Vector3(x-.43,1.17,-31.40),Vector3(x+.43,1.17,-31.40),Vector3(x+.43,2.22,-31.40),Vector3(x-.43,2.22,-31.40),Vector3.BACK)
				E.bevel(s,Vector3(x,2.50,-30.58),Vector3(.77,.26,.05),.025,Shaper.INDUSTRIAL_POLYMER,DARK)
				b(s,Vector3(x,2.51,-30.548),Vector3(.68,.17,.012),Shaper.SCREEN,Color("476c85"))
				for k in 5: b(s,Vector3(x-.25+k*.12,2.49,-30.54),Vector3(.045,.05,.003),Shaper.INDUSTRIAL_PAINT,Color("86b5b3"))
	# 背面电缆、支撑角码与外观标牌，整体结构和取放范围相符。
	for x: float in [a,e]:
		tube(s,Vector3(x,2.64,z),Vector3(x,3.46,z),0.030,STEEL)
		for y: float in [1.14,2.18]:
			b(s,Vector3(x,y,z-.095),Vector3(0.20,.10,.055),Shaper.INDUSTRIAL_STEEL,STEEL)
	tube(s,Vector3(a,3.46,z),Vector3(e,3.46,z),0.035,DARK,Shaper.INDUSTRIAL_POLYMER)

## 西墙的原料小型缓冲架与库房后角的真实栈板留存。固定贴墙且不压现有工作点。
static func storage(s: Shaper,make: String,tint: Color) -> void:
	var x := -21.40
	var z := -32.45
	var c := Color("68818b") if not heavy(make) else Color("69716c")
	# 只占墙边 .62m，离西侧皮带端 2m，不侵入原料抱取和工人脚下。
	s.col(-21.78,F,-33.65,-21.08,2.40,-31.25)
	for zz: float in [-33.58,-31.32]:
		for xx: float in [-21.73,-21.11]:
			b(s,Vector3(xx,1.24,zz),Vector3(.065,2.36,.065),Shaper.INDUSTRIAL_PAINT,c)
	for yy: float in [.25,.97,1.69,2.37]:
		b(s,Vector3(x,yy,z),Vector3(.64,.075,2.22),Shaper.INDUSTRIAL_PAINT,c.darkened(.18))
		b(s,Vector3(x+.326,yy+.012,z),Vector3(.04,.045,2.15),Shaper.INDUSTRIAL_PAINT,GOLD)
	for yy: float in [.30,1.02,1.74]:
		for i in 4:
			var zz := -33.24+i*.52
			s.at(x,yy,zz,PI/2.0)
			match make:
				"奶":
					for q: float in [-.12,.12]:
						s.lathe(Vector3(q,0,0),[[.078,0],[.086,.02],[.086,.30],[.04,.36],[.04,.39],[0,.39]],18,Shaper.INDUSTRIAL_POLYMER,WHITE)
						s.lathe(Vector3(q,.07,0),[[.087,0],[.087,.13]],18,Shaper.PAPER_KRAFT,tint)
				"毛衣":
					for q: float in [-.12,.12]:
						s.lathe(Vector3(q,0,0),[[.12,0],[.12,.06],[.093,.32],[.04,.37],[0,.37]],18,Shaper.WOOL,[tint,Color("bba790"),Color("7f9aa0")][i%3])
				"木板","书":
					for k in 5:
						E.bevel(s,Vector3(0,.03+k*.054,0),Vector3(.46,.046,.51),.005,Shaper.VENEER if make=="木板" else Shaper.PAPER_KRAFT,(Color("b18a63") if make=="木板" else WHITE).darkened(k*.04))
				"砌块":
					for q: float in [-.145,.145]:
						for zz0: float in [-.15,.15]:
							E.bevel(s,Vector3(q,.12,zz0),Vector3(.19,.24,.05),.005,Shaper.CONCRETE,Color("9b9f98"))
						for xx0: float in [-.08,.08]:
							b(s,Vector3(q+xx0,.12,0),Vector3(.046,.24,.27),Shaper.CONCRETE,Color("9b9f98"))
				"轴":
					for k in 4:
						tube(s,Vector3(-.22,.048+k*.057,-.14+k*.09),Vector3(.22,.048+k*.057,-.14+k*.09),.045,STEEL)
				_:
					E.bevel(s,Vector3(0,.19,0),Vector3(.43,.37,.51),.014,Shaper.PAPER_KRAFT if make in ["月饼","药板"] else Shaper.INDUSTRIAL_POLYMER,Color("c0aa86") if make=="月饼" else tint.lightened(.23))
					E.front_print(s,Vector3(0,.20,.259),.25,.14,tint)
			s.pop()
	# 装卸用备用栈板在东墙后角，大门与三块可用库位均保持原有空间。
	s.col(20.86,F,-49.38,21.69,.80,-47.82)
	for k in 5:
		s.at(21.26,F+k*.133,-48.62,PI/2)
		for zz in 5:
			b(s,Vector3(0,.106,-.35+zz*.17),Vector3(1.44,.039,.125),Shaper.VENEER,Color("9c815b").lightened(.02*k))
		for q: float in [-.32,.0,.32]: b(s,Vector3(0,.042,q),Vector3(1.43,.078,.085),Shaper.WOOD,Color("987b55"))
		s.pop()
	# 原库房货架与固定设备下方的视觉防撞条，未增加原车辆路径上的碰撞。
	for z0: float in [-49.1,-27.5]:
		for i in 4:
			var xx := 9.24+i*2.84
			for yy: float in [.16,.36]: b(s,Vector3(xx,yy,z0+.54),Vector3(.13,.12,.12),Shaper.INDUSTRIAL_PAINT,GOLD)

## 前室不再是空白盒子：原办公桌、柜子、门窗、洗手台及长凳的附属细部。
static func staff(s: Shaper,tint: Color) -> void:
	for i in 9:
		var x := 1.4+i*.66+.315
		for k in 5: b(s,Vector3(x,1.44+k*.061,-25.325),Vector3(.39,.028,.014),Shaper.INDUSTRIAL_POLYMER,DARK.lightened(.18))
		E.front_print(s,Vector3(x,1.32,-25.323),.31,.095,tint)
		b(s,Vector3(x,.23,-25.325),Vector3(.40,.07,.013),Shaper.INDUSTRIAL_PAINT,tint.darkened(.2))
	# 干净与换装区的实际墙面镜框、洗手池边缘及用品。
	for y: float in [1.33,2.13]:
		b(s,Vector3(8.8,y,-20.105),Vector3(1.73,.06,.045),Shaper.INDUSTRIAL_STEEL,STEEL)
	for x: float in [7.94,9.66]:
		b(s,Vector3(x,1.73,-20.105),Vector3(.065,.84,.045),Shaper.INDUSTRIAL_STEEL,STEEL)
	for x: float in [8.51,9.14]:
		b(s,Vector3(x,.965,-20.30),Vector3(.22,.08,.23),Shaper.INDUSTRIAL_POLYMER,Color("d5d8d4"))
		s.lathe(Vector3(x,.995,-20.30),[[.058,0],[.061,.02],[.061,.15],[.038,.19],[.033,.23],[0,.23]],20,Shaper.INDUSTRIAL_POLYMER,Color("94b5bd"))
	# 长凳一端收纳工服布包，坐位与通行净空未动。
	for i in 2:
		E.bevel(s,Vector3(7.10+i*.28,.59,-22.00),Vector3(.26,.17,.31),.027,Shaper.CLOTH,Color("788585").lightened(i*.10))
	b(s,Vector3(7.34,.685,-22.00),Vector3(.16,.02,.16),Shaper.CLOTH,Color("c9caca"))
	# 办公桌上的独立显示器、键盘、文件夹与手写记录，全部依附桌面。
	E.bevel(s,Vector3(18.08,1.09,-23.28),Vector3(.66,.43,.095),.021,Shaper.INDUSTRIAL_POLYMER,DARK)
	b(s,Vector3(18.08,1.10,-23.336),Vector3(.59,.35,.011),Shaper.SCREEN,Color("406070"))
	for i in 5: b(s,Vector3(18.0,1.22-i*.054,-23.344),Vector3(.27,.018,.005),Shaper.INDUSTRIAL_PAINT,Color("91acb0"))
	tube(s,Vector3(18.08,.82,-23.28),Vector3(18.08,.95,-23.28),.045,DARK,Shaper.INDUSTRIAL_POLYMER)
	E.bevel(s,Vector3(18.08,.82,-23.28),Vector3(.34,.045,.22),.011,Shaper.INDUSTRIAL_POLYMER,DARK)
	E.bevel(s,Vector3(18.05,.831,-23.48),Vector3(.51,.041,.20),.013,Shaper.INDUSTRIAL_POLYMER,Color("535c60"))
	for i in 13:
		for j in 4: b(s,Vector3(17.83+i*.036,.855,-23.55+j*.043),Vector3(.025,.008,.030),Shaper.INDUSTRIAL_POLYMER,DARK)
	for i in 3:
		E.bevel(s,Vector3(16.60,.82+i*.036,-23.36),Vector3(.32,.03,.22),.004,Shaper.PAPER_KRAFT,[Color("9daaa2"),Color("bcb28c"),Color("8b9eae")][i])
	# 参观廊沿墙的图示展板和三段护栏，窗洞不遮挡。
	for x: float in [-19,-14,-9]:
		E.bevel(s,Vector3(x,3.01,-25.85),Vector3(3.1,.35,.08),.015,Shaper.INDUSTRIAL_PAINT,tint.darkened(.18))
	for x: float in [11.6,14.1]:
		for yy: float in [1.44,2.51]:
			b(s,Vector3(x,yy,-25.835),Vector3(.085,.07,.053),Shaper.INDUSTRIAL_STEEL,STEEL)
	# 文件柜可见独立门板、编号和把手；保留既有体量。
	for i in 3:
		var z := -25.6+i*.95+.45
		for y: float in [.55,1.39]:
			b(s,Vector3(20.59,y,z),Vector3(.035,.70,.78),Shaper.INDUSTRIAL_PAINT,Color("adb8b6"))
			b(s,Vector3(20.555,y,z+.22),Vector3(.045,.26,.045),Shaper.INDUSTRIAL_STEEL,DARK)

## 外部功能性立面层次：墙垛、深窗框、雨棚支承、设备通风管。
static func facade(s: Shaper,p: Dictionary,d: Dictionary) -> void:
	road(s)
	var make: String = p.make
	var tint: Color = p.tint
	var mat: int = Shaper.INDUSTRIAL_PANEL if make in ["奶","药板","电路板"] else d.wall
	var c: Color = d.low.darkened(.10)
	for i in 9:
		var x := -20.6+i*4.7
		# 高窗深窗框、泛水帽与窗间大型墙垛。均贴外墙且不切现有窗孔。
		for dx: float in [-.085,3.085]:
			b(s,Vector3(x+dx,5.35,-19.66),Vector3(.12,1.92,.22),Shaper.INDUSTRIAL_STEEL,STEEL.darkened(.18))
		for yy: float in [4.42,6.27]:
			b(s,Vector3(x+1.5,yy,-19.62),Vector3(3.26,.12,.24),Shaper.INDUSTRIAL_STEEL,STEEL)
		if i<8:
			E.bevel(s,Vector3(x+3.82,5.38,-19.64),Vector3(.64,2.02,.27),.027,mat,c)
			b(s,Vector3(x+3.82,6.44,-19.59),Vector3(.78,.12,.28),Shaper.INDUSTRIAL_STEEL,STEEL.darkened(.23))
	# 办公室和访客玻璃窗下方的实体墙板，错开所有入口。
	for q in [[-20.0,-7.0],[14.6,18.8]]:
		b(s,Vector3((q[0]+q[1])*.5,.60,-19.64),Vector3(q[1]-q[0],.56,.16),mat,c)
		b(s,Vector3((q[0]+q[1])*.5,.94,-19.57),Vector3(q[1]-q[0]+.18,.09,.23),Shaper.INDUSTRIAL_STEEL,STEEL)
	# 工厂门罩的真实梁与斜撑在原雨棚轮廓内，门的净高保留。
	for x: float in [-4.18,.12]:
		b(s,Vector3(x,2.90,-18.86),Vector3(.13,.17,2.03),Shaper.INDUSTRIAL_STEEL,steel_color(make))
		tube(s,Vector3(x,2.88,-17.83),Vector3(x,3.51,-19.65),.045,steel_color(make))
	for x: float in [-3.8,-2.0,-.2]:
		b(s,Vector3(x,3.04,-18.78),Vector3(.12,.12,2.11),Shaper.INDUSTRIAL_STEEL,steel_color(make))
	# 装卸端工厂雨棚钢框、卷帘轨道的固定连接，高于原货车开口。
	for z: float in [-44.50,-39.50]:
		tube(s,Vector3(24.76,3.78,z),Vector3(22.2,4.61,z),.075,steel_color(make))
	for z: float in [-44.15,-39.85]:
		b(s,Vector3(22.18,1.70,z),Vector3(.14,3.33,.16),Shaper.INDUSTRIAL_STEEL,STEEL.darkened(.28))
	b(s,Vector3(24.96,3.77,-42.0),Vector3(.14,.24,5.09),Shaper.INDUSTRIAL_PAINT,tint.darkened(.23))
	for i in 7:
		b(s,Vector3(25.04,3.69,-44.10+i*.70),Vector3(.018,.065,.35),Shaper.INDUSTRIAL_PAINT,GOLD)
	# 东墙高处行业设备外观：物流门不占道，抬高在员工和车辆净空之外。
	for z: float in [-47.4,-27.1]:
		var pos := Vector3(22.27,3.85,z)
		if make in ["奶","药板","电路板"]:
			E.bevel(s,pos,Vector3(.45,1.06,1.55),.045,Shaper.INDUSTRIAL_PAINT,Color("aebabc"))
			for i in 10: b(s,pos+Vector3(.24,-.41+i*.09,0),Vector3(.035,.034,1.23),Shaper.INDUSTRIAL_STEEL,DARK)
			tube(s,pos+Vector3(.19,.55,0),Vector3(22.46,6.90,z),.06)
		elif make in ["月饼","木板","砌块"]:
			s.path([pos,Vector3(22.58,4.20,z),Vector3(22.58,7.78,z)],.18,20,Shaper.INDUSTRIAL_STEEL,STEEL)
			for y: float in [4.65,5.96,7.27]:
				s.lathe(Vector3(22.58,y,z),[[.185,0],[.205,.04],[.205,.07],[.185,.10]],20,Shaper.INDUSTRIAL_STEEL,STEEL)
		else:
			E.bevel(s,pos,Vector3(.36,1.01,1.26),.035,Shaper.INDUSTRIAL_PAINT,c.lightened(.20))
			for i in 8: b(s,pos+Vector3(.19,-.35+i*.10,0),Vector3(.036,.038,1.03),Shaper.INDUSTRIAL_STEEL,STEEL.darkened(.30))

static func craft(s: Shaper) -> void:
	# 各案子背后墙面的工艺挂板与架上真实物件，木、布、皮质反差。
	var wood := Color("856040")
	var dark := Color("4f3928")
	for x: float in [-3.4,0,3.4]:
		for q: float in [-1.03,1.03]:
			tube(s,Vector3(x+q,2.54,-5.60),Vector3(x+q,2.86,-5.72),.025,dark,Shaper.WOOD)
		b(s,Vector3(x,2.84,-5.65),Vector3(2.24,.07,.43),Shaper.VENEER,wood)
		for i in 4:
			var xx := x-.77+i*.51
			if x<0:
				s.lathe(Vector3(xx,2.88,-5.64),[[.12,0],[.15,.03],[.13,.06],[.09,.13],[.05,.15],[0,.15]],22,Shaper.INDUSTRIAL_STEEL,STEEL)
			elif x==0:
				E.bevel(s,Vector3(xx,2.99,-5.64),Vector3(.34,.21,.30),.02,Shaper.CLOTH,Color("a16f42").darkened(.065*i))
			else:
				s.lathe(Vector3(xx,2.88,-5.64),[[.14,0],[.16,.08],[.13,.20],[.10,.22],[.09,.22],[.09,.19]],20,Shaper.CERAMIC,Color("e1d5b9"))
	# 前沿木窗格下与墙裙边缘加实木雕花嵌件，在既有墙面投影内。
	for x: float in [-4.6,-3.8,-3.0,3.0,3.8,4.6]:
		E.bevel(s,Vector3(x,.63,4.91),Vector3(.62,.40,.065),.017,Shaper.VENEER,wood.lightened(.13))
		b(s,Vector3(x,.63,4.87),Vector3(.44,.24,.025),Shaper.WOOD,dark)
		for i in 4:
			b(s,Vector3(x-.165+i*.11,.63,4.85),Vector3(.045,.15,.012),Shaper.WOOD,Color("bd924f"))

## 真实道路面和步行廊沿已有货车路径铺装；车道不再和院内通铺混成一整块。
static func road(s: Shaper) -> void:
	var pts: Array[Vector2] = [Vector2(-0.8,-1.25),Vector2(-0.8,-6),Vector2(3,-9),Vector2(28,-9),Vector2(34,-14),Vector2(34,-34),Vector2(32,-40),Vector2(26.5,-42),Vector2(23.0,-42)]
	var edges: Array[Array] = []
	var half := 2.52
	for i in pts.size():
		var a: Vector2 = (pts[i]-pts[maxi(0,i-1)]).normalized() if i>0 else (pts[1]-pts[0]).normalized()
		var z: Vector2 = (pts[mini(pts.size()-1,i+1)]-pts[i]).normalized() if i<pts.size()-1 else a
		var n := (Vector2(-a.y,a.x)+Vector2(-z.y,z.x)).normalized()
		var amount := half/maxf(.6,n.dot(Vector2(-a.y,a.x)))
		edges.append([pts[i]+n*amount,pts[i]-n*amount])
	for i in pts.size()-1:
		var a: Vector2 = edges[i][0]
		var b0: Vector2 = edges[i][1]
		var c: Vector2 = edges[i+1][1]
		var d: Vector2 = edges[i+1][0]
		s.quad(Vector3(a.x,F+.016,a.y),Vector3(b0.x,F+.016,b0.y),Vector3(c.x,F+.016,c.y),Vector3(d.x,F+.016,d.y),Vector3.UP,Shaper.INDUSTRIAL_ASPHALT,Color("626c70"))
		# 两侧车道反光线沿真实路径，中心有虚线而非随机堆放。
		for side: int in [0,1]:
			var u: Vector2 = edges[i][side].lerp(pts[i],.08)
			var v: Vector2 = edges[i+1][side].lerp(pts[i+1],.08)
			ground_line(s,u,v,.10,Color("e0dcca"))
		var delta := pts[i+1]-pts[i]
		var length_ := delta.length()
		for k in int(length_/2.3):
			var u := pts[i]+delta.normalized()*(k*2.3+.35)
			var v := u+delta.normalized()*minf(1.15,length_-k*2.3-.35)
			ground_line(s,u,v,.095,Color("d7b457"))
	# 物流场内的步行通道在主车路之外，以铺装块/条纹连接原门口。
	s.box(-5.96,F+.013,-17.12,-4.00,F+.021,-1.3,Shaper.PAVE,Color("a5a49a"))
	s.box(-4.03,F+.013,-16.8,13.5,F+.021,-14.89,Shaper.PAVE,Color("a5a49a"))
	for x: float in [-1.9,12.65]:
		s.box(x-.80,F+.013,-19.0,x+.80,F+.021,-16.73,Shaper.PAVE,Color("b3b1a3"))
		for i in 5: b(s,Vector3(x-.63+i*.315,F+.026,-16.35),Vector3(.18,.008,1.37),Shaper.INDUSTRIAL_PAINT,WHITE)
	# 增设外侧绿化隔离带，处在 x>=37.1 的边缘，远离原有 x34 行车线。
	for z: float in [-30,-19,-5.4]:
		if z==-5.4:
			planter(s,Vector3(38.0,F,z),Vector2(1.65,4.10))
		else: planter(s,Vector3(38.0,F,z),Vector2(1.65,6.65))
	# 正面既有门洞两侧独立小花池（不是门、也不压道路与环形转弯）。
	for x: float in [5.3,18.2]:
		planter(s,Vector3(x,F,-17.95),Vector2(2.45,.78))
	# 门廊下方靠墙的人行区物件收纳，不缩小通道。
	for x: float in [5.3,18.2]:
		b(s,Vector3(x,F+.49,-18.34),Vector3(1.65,.065,.29),Shaper.VENEER,Color("917a5a"))
		for dx: float in [-.67,.67]: b(s,Vector3(x+dx,F+.24,-18.34),Vector3(.075,.46,.075),Shaper.INDUSTRIAL_STEEL,DARK)

static func ground_line(s: Shaper,a: Vector2,z: Vector2,width: float,c: Color) -> void:
	var d := z-a
	if d.length()<0.05: return
	var n := Vector2(-d.y,d.x).normalized()*width*.5
	s.quad(Vector3(a.x+n.x,F+.028,a.y+n.y),Vector3(a.x-n.x,F+.028,a.y-n.y),Vector3(z.x-n.x,F+.028,z.y-n.y),Vector3(z.x+n.x,F+.028,z.y+n.y),Vector3.UP,Shaper.INDUSTRIAL_PAINT,c)

static func planter(s: Shaper,p: Vector3,dim: Vector2) -> void:
	b(s,p+Vector3(0,.12,0),Vector3(dim.x,.24,dim.y),Shaper.INDUSTRIAL_FLOOR,Color("999d94"))
	s.col(p.x-dim.x*.5,p.y,p.z-dim.y*.5,p.x+dim.x*.5,p.y+.24,p.z+dim.y*.5)
	b(s,p+Vector3(0,.244,0),Vector3(dim.x-.18,.025,dim.y-.16),Shaper.EARTH,Color("77755f"))
	if dim.y>2.0:
		for j in 3:
			var z := p.z-dim.y*.32+j*dim.y*.32
			s.tube(Vector3(p.x,p.y+.24,z),Vector3(p.x,p.y+1.10,z),.045,.027,12,Shaper.BARK,Color("846449"),true)
			for i in 5:
				var a := i*TAU/5
				s.ell(Vector3(p.x+.21*cos(a),p.y+.85+i*.07,z+.21*sin(a)),Vector3(.27,.36,.27),14,8,Shaper.LEAF,[Color("7f8a61"),Color("a69c5a"),Color("b1a86a")][j],.08)
	else:
		for j in 5:
			s.ell(p+Vector3(-dim.x*.35+j*dim.x*.175,.42,0),Vector3(.25,.25,.27),12,7,Shaper.LEAF,Color("889263").darkened(j%3*.06),.08)
