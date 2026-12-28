extends RefCounted
## C 制造业第二轮：实体合装单元。配方数值仅为游戏抽象，不是实际生产规范。
const Entity := preload("res://脚本/制造业实体.gd")
const Art := preload("res://脚本/制造业美术.gd")
const F := 0.06
const DARK := Color("303b40")
const STEEL := Color("bbc6c7")
const WHITE := Color("e7e9e2")
const WARN := Color("e5b643")
const LEFT := Vector3(-20.45,F+1.02,-43.0)
const RIGHT := Vector3(-19.18,F+1.02,-43.0)
const JIG := Vector3(-17.72,F+1.02,-43.0)
const OUT := Vector3(-16.08,F+1.02,-43.0)
const CENTER := Vector3(-18.2,F,-43.0)
const SPEC := {
	"奶": {"parts":["空瓶样件","瓶身标套","瓶盖"],"product":"封装奶瓶样件","finish":"压合封装","seconds":1.8,"names":["蓝标","橙标"],"colors":[Color("387fc0"),Color("ce783c")],"cell":"封装样件线","yard":"冷链周转"},
	"月饼": {"parts":["包装底托","月饼样品","彩盒上盖"],"product":"月饼礼盒","finish":"压盒封口","seconds":2.0,"names":["赭金","湖蓝"],"colors":[Color("ba8139"),Color("3b88a5")],"cell":"糕点装盒线","yard":"周转托盘"},
	"毛衣": {"parts":["折叠衣身","织物领片","款式吊牌"],"product":"绒纺样衣","finish":"整平验收","seconds":2.5,"names":["枣红","海青"],"colors":[Color("a75655"),Color("47778a")],"cell":"分款整衣线","yard":"成衣周转"},
	"木板": {"parts":["木凳支架","凳面","横撑"],"product":"木凳样品","finish":"合装检查","seconds":3.0,"names":["浅木","深木"],"colors":[Color("c49660"),Color("815630")],"cell":"家具试装区","yard":"木料堆场"},
	"砌块": {"parts":["运输栈板","模拟砌块组","包装束带"],"product":"砌块包装样件","finish":"打包确认","seconds":2.3,"names":["黄签","蓝签"],"colors":[Color("cfa939"),Color("486ca7")],"cell":"成品打包区","yard":"成品码垛"},
	"轴": {"parts":["民用样轴","隔环","端部护套"],"product":"轴套展示样件","finish":"装配复核","seconds":2.7,"names":["绿环","橙环"],"colors":[Color("3d8765"),Color("cb773e")],"cell":"民用零件合装区","yard":"通用零件周转"},
	"书": {"parts":["书芯","封面","打包纸带"],"product":"成册书样","finish":"装订验收","seconds":2.1,"names":["蓝封","红封"],"colors":[Color("396a9a"),Color("a64e55")],"cell":"装订包装线","yard":"纸张周转"},
	"药板": {"parts":["空外包装托","模拟空包装板","外箱识别套"],"product":"模拟外包装样件","finish":"核对包装标识","seconds":2.4,"names":["绿签","紫签"],"colors":[Color("438c79"),Color("9271ad")],"cell":"模拟外包装区","yard":"空包装周转"},
	"电路板": {"parts":["民用展示板","演示模块","透明保护框"],"product":"灯检展示样件","finish":"点亮演示灯","seconds":1.7,"names":["蓝框","黄框"],"colors":[Color("3c73b2"),Color("d0aa3e")],"cell":"民用展示板装配","yard":"防静电周转"}
}
static var _meshes := {}

static func data(make: String) -> Dictionary:
	return SPEC[make]

# 同一部件既可单独搬运，也可作为合装过程中的实际几何。
static func mesh(make: String, part: int, variant: int, installed := false) -> Mesh:
	var key := "%s/%d/%d/%s"%[make,part,variant,installed]
	if not _meshes.has(key):
		var s := Shaper.quick()
		if part<0:
			for i in 3: _part(s,make,i,variant,true)
		else: _part(s,make,part,variant,installed)
		_meshes[key] = s.mesh()
	return _meshes[key]

static func _part(s: Shaper, make: String, part: int, variant: int, built: bool) -> void:
	var c: Color = data(make).colors[variant]
	var y := 0.0
	match make:
		"奶":
			match part:
				0:
					s.lathe(Vector3.ZERO,[[0.093,0],[0.103,0.008],[0.11,0.026],[0.11,0.275],[0.107,0.296],[0.087,0.321],[0.060,0.344],[0.047,0.36],[0.047,0.40],[0,0.40]],32,Shaper.INDUSTRIAL_POLYMER,WHITE)
					s.lathe(Vector3(0,0.05,0),[[0.111,0],[0.111,0.035]],24,Shaper.INDUSTRIAL_PAINT,c)
				1:
					y = 0.12 if built else 0.0
					s.lathe(Vector3(0,y,0),[[0.116,0],[0.116,0.115],[0.107,0.115],[0.107,0]],32,Shaper.PLAIN,c)
				2:
					y = 0.40 if built else 0.0
					s.lathe(Vector3(0,y,0),[[0.052,0],[0.057,0.012],[0.057,0.055],[0,0.055]],24,Shaper.INDUSTRIAL_PAINT,c)
					for i in 12:
						var a := i*TAU/12
						Art.tube(s,Vector3(cos(a)*0.058,y+0.005,sin(a)*0.058),Vector3(cos(a)*0.058,y+0.048,sin(a)*0.058),0.004,c.darkened(0.2))
		"月饼":
			match part:
				0:
					Entity.edge_box(s,Vector3(0,0.055,0),Vector3(0.54,0.11,0.42),Shaper.PLAIN,c)
					Entity.edge_box(s,Vector3(0,0.115,0),Vector3(0.48,0.014,0.36),Shaper.PLAIN,Color("edddc1"))
				1: pass  # 统一由 Entity.assembly 绘制完整压花月饼。
				2:
					y = 0.21 if built else 0.0
					Entity.edge_box(s,Vector3(0,y+0.066,0),Vector3(0.545,0.028,0.425),Shaper.PAPER_KRAFT,c)
					Entity.edge_box(s,Vector3(0,y+0.082,0),Vector3(0.32,0.005,0.24),Shaper.PLAIN,Color("f3dca2"))
		"毛衣":
			match part:
				0:
					Entity.edge_box(s,Vector3(0,0.035,0),Vector3(0.40,0.07,0.38),Shaper.WOOL,c)
					for x: float in [-0.235,0.235]: Entity.edge_box(s,Vector3(x,0.035,-0.03),Vector3(0.11,0.07,0.28),Shaper.WOOL,c.darkened(0.12))
				1:
					y = 0.075 if built else 0.0
					Entity.edge_box(s,Vector3(0,y+0.022,-0.10 if built else 0),Vector3(0.29,0.045,0.12),Shaper.WOOL,c.lightened(0.32))
				2:
					y = 0.10 if built else 0.0
					Entity.edge_box(s,Vector3(0.125 if built else 0,y+0.012,0.08 if built else 0),Vector3(0.15,0.023,0.09),Shaper.PLAIN,Color("ebe3bb"))
					Entity.edge_box(s,Vector3(0.125 if built else 0,y+0.026,0.08 if built else 0),Vector3(0.12,0.004,0.035),Shaper.PLAIN,c)
		"木板":
			match part:
				0:
					for x: float in [-0.19,0.19]:
						for z: float in [-0.16,0.16]:
							Entity.edge_box(s,Vector3(x,0.20,z),Vector3(0.057,0.40,0.057),Shaper.WOOD,c)
					for z: float in [-0.16,0.16]: Entity.edge_box(s,Vector3(0,0.355,z),Vector3(0.42,0.065,0.055),Shaper.WOOD,c.darkened(0.15))
				1:
					y = 0.40 if built else 0.0
					Entity.edge_box(s,Vector3(0,y+0.035,0),Vector3(0.52,0.07,0.46),Shaper.PLANK,c.lightened(0.12))
				2:
					y = 0.16 if built else 0.0
					for z: float in [-0.16,0.16]: Entity.edge_box(s,Vector3(0,y+0.025,z if built else z*0.25),Vector3(0.38,0.05,0.05),Shaper.WOOD,c.darkened(0.12))
		"砌块":
			match part:
				0:
					for z: float in [-0.16,0,0.16]: Entity.edge_box(s,Vector3(0,0.035,z),Vector3(0.61,0.07,0.11),Shaper.WOOD,Color("ae8a57"))
				1:
					y = 0.07 if built else 0.0
					for x: float in [-0.15,0.15]:
						for z: float in [-0.13,0.13]:
							Entity.edge_box(s,Vector3(x,y+0.12,z),Vector3(0.28,0.24,0.06),Shaper.CONCRETE,Color("939a98"))
						for dx: float in [-0.11,0.0,0.11]:
							Entity.edge_box(s,Vector3(x+dx,y+0.12,0),Vector3(0.055,0.24,0.20),Shaper.CONCRETE,Color("939a98"))
				2:
					y = 0.31 if built else 0.0
					for x: float in [-0.19,0.19]:
						Entity.edge_box(s,Vector3(x,y+0.009,0),Vector3(0.046,0.018,0.34),Shaper.INDUSTRIAL_PAINT,c)
						if built: Entity.edge_box(s,Vector3(x,0.16,0.166),Vector3(0.046,0.31,0.013),Shaper.INDUSTRIAL_PAINT,c)
		"轴":
			match part:
				0:
					Entity.disc_x(s,0,0.08,0,0.055,0.56,Shaper.INDUSTRIAL_STEEL,STEEL)
					Entity.disc_x(s,0,0.08,0,0.08,0.11,Shaper.INDUSTRIAL_STEEL,STEEL)
				1:
					var x := -0.16 if built else 0.0
					Entity.sleeve(s,x,0.08,0,0.050,0.10,0.070,c,Shaper.INDUSTRIAL_PAINT)
				2:
					var x := 0.18 if built else 0.0
					Entity.sleeve(s,x,0.08,0,0.035,0.075,0.110,c,Shaper.INDUSTRIAL_POLYMER)
		"书":
			match part:
				0:
					for i in 8: Entity.edge_box(s,Vector3(0,0.008+i*0.012,0),Vector3(0.41,0.01,0.30),Shaper.PLAIN,WHITE.darkened(i*0.015))
				1:
					y = 0.10 if built else 0.0
					Entity.edge_box(s,Vector3(0,y+0.012,0),Vector3(0.43,0.024,0.32),Shaper.PLAIN,c)
					Entity.edge_box(s,Vector3(-0.035,y+0.025,0.015),Vector3(0.22,0.003,0.18),Shaper.PLAIN,Color("e3dbbc"))
				2:
					y = 0.126 if built else 0.0
					Entity.edge_box(s,Vector3(0.10,y+0.009,0),Vector3(0.065,0.018,0.33),Shaper.PLAIN,c.lightened(0.35))
		"药板":
			match part:
				0:
					Entity.edge_box(s,Vector3(0,0.045,0),Vector3(0.46,0.09,0.30),Shaper.PLAIN,WHITE)
					Entity.edge_box(s,Vector3(0,0.048,0.154),Vector3(0.40,0.035,0.006),Shaper.PLAIN,c)
				1:
					y = 0.09 if built else 0.0
					# 纯空包装模型，不表现药物或实际用量。
					Entity.edge_box(s,Vector3(0,y+0.02,0),Vector3(0.34,0.04,0.22),Shaper.INDUSTRIAL_STEEL,STEEL)
					for i in 5: Entity.edge_box(s,Vector3(-0.12+i*0.06,y+0.042,0),Vector3(0.04,0.004,0.16),Shaper.PLAIN,WHITE)
				2:
					y = 0.133 if built else 0.0
					Entity.edge_box(s,Vector3(0,y+0.018,0),Vector3(0.47,0.036,0.31),Shaper.PLAIN,c.lightened(0.32))
					for i in 7: Entity.edge_box(s,Vector3(-0.12+i*0.035,y+0.037,0),Vector3(0.014,0.003,0.15),Shaper.PLAIN,DARK)
		"电路板":
			match part:
				0:
					Entity.edge_box(s,Vector3(0,0.022,0),Vector3(0.45,0.044,0.31),Shaper.INDUSTRIAL_PAINT,Color("397054"))
					for x: float in [-0.16,0.16]: Entity.edge_box(s,Vector3(x,0.044,0.1),Vector3(0.055,0.065,0.06),Shaper.INDUSTRIAL_PAINT,c)
				1:
					y = 0.05 if built else 0.0
					Entity.edge_box(s,Vector3(0,y+0.04,0),Vector3(0.18,0.08,0.14),Shaper.INDUSTRIAL_PAINT,DARK)
					for x: float in [-0.06,0,0.06]:
						s.ell(Vector3(x,y+0.082,0.04),Vector3(0.023,0.029,0.023),10,5,Shaper.GLOW if built else Shaper.INDUSTRIAL_POLYMER,c.lightened(0.35))
				2:
					y = 0.14 if built else 0.0
					for x: float in [-0.23,0.23]: Entity.edge_box(s,Vector3(x,y+0.03,0),Vector3(0.04,0.06,0.35),Shaper.INDUSTRIAL_PAINT,c)
					for z: float in [-0.17,0.17]: Entity.edge_box(s,Vector3(0,y+0.03,z),Vector3(0.46,0.06,0.04),Shaper.INDUSTRIAL_PAINT,c)
	Entity.assembly(s,make,part,variant,built,c)
	# 独立备件上的型号色标和可辨识标识，不混入实际组装件的几何。
	if not built:
		Entity.edge_box(s,Vector3(0.16,0.012,0.22),Vector3(0.11,0.024,0.065),Shaper.INDUSTRIAL_PAINT,c)
		if variant==1: Entity.edge_box(s,Vector3(0.16,0.026,0.22),Vector3(0.075,0.005,0.018),Shaper.PLAIN,WHITE)

## 现场可步行到达的生产单元，沿西侧原空地，不挤现有叉车和涂刷路径。
static func room(s: Shaper, p: Dictionary) -> void:
	var tint: Color = p.tint
	var colors: Array = data(p.make).colors
	var lit := Color("f2f4dd") if p.make in ["木板","毛衣","月饼"] else Color("dbeefa")
	# 实体工作台和四个独立承载托位，后墙处有备料架。
	Art.b(s,Vector3(-18.47,F+0.46,-43.15),Vector3(5.75,0.91,1.13),Shaper.INDUSTRIAL_PAINT,tint.darkened(0.25),true)
	Art.b(s,Vector3(-18.47,F+0.95,-43.15),Vector3(5.85,0.10,1.27),Shaper.INDUSTRIAL_STEEL,STEEL)
	for x: float in [-20.8,-19.5,-18.25,-16.9,-15.75]:
		Art.b(s,Vector3(x,F+0.52,-42.563),Vector3(0.85,0.43,0.036),Shaper.INDUSTRIAL_PAINT,tint.lightened(0.18))
		Art.b(s,Vector3(x,F+0.63,-42.534),Vector3(0.22,0.04,0.023),Shaper.CHROME,STEEL)
	# 边界贴线、独立垫面和柜脚，保持正面有 1.8 米以上连续通道。
	for v: Vector3 in [LEFT,RIGHT,JIG,OUT]:
		var c: Color = colors[0] if v==LEFT else colors[1] if v==RIGHT else DARK if v==JIG else Color("6b9e7b")
		Art.b(s,v+Vector3(0,0.015,0),Vector3(1.04,0.05,0.80),Shaper.INDUSTRIAL_PAINT,c)
		for x in [-0.50,0.50]:
			Art.b(s,v+Vector3(x,0.085,0),Vector3(0.035,0.16,0.80),Shaper.INDUSTRIAL_PAINT,c)
		Art.b(s,v+Vector3(0,0.085,-0.39),Vector3(1.04,0.16,0.037),Shaper.INDUSTRIAL_PAINT,c)
		Art.b(s,Vector3(v.x,F+0.81,-42.51),Vector3(0.91,0.19,0.045),Shaper.INDUSTRIAL_PAINT,DARK)
	for xx in [-21.5,-15.33]:
		Art.b(s,Vector3(xx,F+0.02,-43.0),Vector3(0.065,0.018,2.5),Shaper.INDUSTRIAL_PAINT,WARN)
	for zz in [-44.25,-41.75]:
		Art.b(s,Vector3(-18.42,F+0.02,zz),Vector3(6.17,0.018,0.065),Shaper.INDUSTRIAL_PAINT,WARN)
	# 悬挑工具架/工作灯框及高位订单牌：不挡视线，不挡三件实际装配。
	for x: float in [-21.17,-15.72]:
		Art.tube(s,Vector3(x,F+1.0,-43.70),Vector3(x,2.91,-43.70),0.055)
	Art.b(s,Vector3(-18.46,2.94,-43.70),Vector3(5.54,0.18,0.54),Shaper.INDUSTRIAL_PAINT,DARK)
	Art.b(s,Vector3(-18.46,3.15,-43.41),Vector3(4.7,0.32,0.11),Shaper.INDUSTRIAL_PAINT,tint.darkened(0.32))
	preload("res://脚本/楼房细部.gd").lit(s,-21.04,2.82,-43.94,-15.91,2.86,-43.46,lit,2.5)
	Art.b(s,Vector3(-19.85,2.23,-43.64),Vector3(2.56,0.75,0.11),Shaper.INDUSTRIAL_PAINT,DARK)
	Art.b(s,Vector3(-19.85,2.23,-43.574),Vector3(2.43,0.62,0.013),Shaper.PLAIN,Color("213943"))
	# 模拟工艺岛的不同侧置设备外形（视觉层面，不提供设备实际技术控制）。
	match p.make:
		"奶","月饼","药板":
			for x: float in [-18.03,-17.41]:
				Art.tube(s,Vector3(x,1.22,-43.48),Vector3(x,1.96,-43.48),0.045)
			Art.b(s,Vector3(-17.72,1.99,-43.48),Vector3(0.89,0.24,0.40),Shaper.INDUSTRIAL_STEEL,STEEL)
		"毛衣","书":
			Art.b(s,Vector3(-17.72,1.62,-43.48),Vector3(0.95,0.64,0.24),Shaper.INDUSTRIAL_PAINT,tint)
			for x: float in [-18.12,-17.32]: Art.tube(s,Vector3(x,1.2,-43.32),Vector3(x,1.91,-43.32),0.025)
		"木板","砌块","轴":
			for x: float in [-18.15,-17.29]: Art.tube(s,Vector3(x,1.2,-43.52),Vector3(x,1.90,-43.52),0.075)
			Art.b(s,Vector3(-17.72,1.93,-43.52),Vector3(1.06,0.22,0.43),Shaper.INDUSTRIAL_PAINT,tint)
			for x: float in [-18.10,-17.34]: Art.b(s,Vector3(x,1.28,-43.48),Vector3(0.08,0.12,0.18),Shaper.INDUSTRIAL_PAINT,WARN)
		"电路板":
			Art.b(s,Vector3(-17.72,1.74,-43.52),Vector3(0.92,0.66,0.14),Shaper.INDUSTRIAL_PAINT,DARK)
			Art.b(s,Vector3(-17.72,1.76,-43.436),Vector3(0.78,0.51,0.012),Shaper.SCREEN,Color("537b8f"))
			for i in 4: Art.b(s,Vector3(-18.02+i*0.2,1.36,-43.45),Vector3(0.12,0.05,0.06),Shaper.INDUSTRIAL_PAINT,colors[i%2])
	# 成品端墙挂看板和安全色防撞柱。
	Art.b(s,Vector3(-16.08,1.88,-43.66),Vector3(1.25,0.46,0.08),Shaper.INDUSTRIAL_PAINT,tint.darkened(0.3))
	for x: float in [-21.36,-15.48]:
		Art.b(s,Vector3(x,0.40,-43.76),Vector3(0.14,0.7,0.14),Shaper.INDUSTRIAL_PAINT,WARN)
	# 原先宽阔车间上方的工位区域标与风管对比，仍是同一座开放车间。
	for x: float in [-19.8,-17.1]:
		Art.tube(s,Vector3(x,3.13,-43.70),Vector3(x,5.48,-43.70),0.025)
	Art.b(s,Vector3(-18.45,5.57,-43.70),Vector3(4.1,0.16,0.33),Shaper.METAL,STEEL)
	# 车间物流隔离条：仅标线、靠边安全柜，不占原有工位。
	for i in 7:
		Art.b(s,Vector3(-22.0+0.13,F+0.022,-39.7+i*0.4),Vector3(0.12,0.012,0.21),Shaper.INDUSTRIAL_PAINT,WARN)

## 厂区东侧的真实小型物料周转棚，避开原有货车、罐车和门卫车道。
static func yard(s: Shaper, p: Dictionary) -> void:
	var tint: Color = p.tint
	# 位于 x 26–30, z -25 到 -19，远离 x34 装卸行车路线。
	var x := 27.8
	var z := -22.1
	Art.b(s,Vector3(x,F+0.02,z),Vector3(4.7,0.04,4.9),Shaper.CONCRETE,Color("727e80"))
	for xx: float in [25.6,30.0]:
		for zz: float in [-24.4,-19.8]:
			Art.b(s,Vector3(xx,1.39,zz),Vector3(0.12,2.68,0.12),Shaper.METAL,DARK,true)
	Art.b(s,Vector3(x,2.76,z),Vector3(4.75,0.13,5.1),Shaper.CORRUGATED,tint.darkened(0.17))
	Art.b(s,Vector3(x,2.68,-19.48),Vector3(4.65,0.35,0.13),Shaper.INDUSTRIAL_PAINT,tint)
	# 实际堆放范围靠棚后沿，前侧可自由进出。
	Art.b(s,Vector3(x,F+0.11,-23.4),Vector3(3.75,0.21,1.55),Shaper.WOOD,Color("a78a65"),true)
	match p.make:
		"奶":
			for i in 3:
				Art.b(s,Vector3(26.52+i*1.24,0.70,-23.4),Vector3(1.03,1.13,1.13),Shaper.INDUSTRIAL_STEEL,STEEL,true)
				for yy: float in [0.4,0.71,1.02]: Art.b(s,Vector3(26.52+i*1.24,yy,-22.82),Vector3(0.83,0.08,0.035),Shaper.METAL,DARK)
		"毛衣":
			for i in 3:
				for j in 2: Art.b(s,Vector3(26.55+i*1.23,0.48+j*0.46,-23.4),Vector3(1.12,0.43,1.28),Shaper.WOOL,tint.lightened(j*0.23),true)
		"木板":
			for i in 10: Art.b(s,Vector3(x,0.25+0.09*i,-23.4),Vector3(3.45,0.075,1.18),Shaper.PLANK,Color("bd8c55").darkened(0.045*(i%3)),true)
		"砌块":
			for i in 6:
				for j in 3: Art.b(s,Vector3(26.25+0.60*i,0.35+j*0.28,-23.4),Vector3(0.54,0.26,1.10),Shaper.CONCRETE,Color("a1aaa7"),true)
		"轴","书":
			for i in 4:
				for j in 2: Art.tube(s,Vector3(26.3+i*0.92,0.46+j*0.49,-24),Vector3(26.3+i*0.92,0.46+j*0.49,-22.8),0.23,STEEL if p.make=="轴" else Color("e7d8b8"))
			s.col(25.96,F,-24.1,29.48,1.15,-22.65)
		_:
			for i in 4:
				for j in 3:
					Art.b(s,Vector3(26.36+0.94*i,0.39+j*0.31,-23.4),Vector3(0.88,0.29,1.07),Shaper.PLAIN,tint.lightened(j*0.15),true)
					Art.b(s,Vector3(26.36+0.94*i,0.42+j*0.31,-22.86),Vector3(0.33,0.12,0.015),Shaper.PLAIN,WHITE)
