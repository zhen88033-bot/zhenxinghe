extends RefCounted
## R5/S8 站台模型。实体家具放在原来工作交互的尺寸内，导向标记只贴地/立小牌，不把路面截断。
const Fine := preload("res://工具/家居造型.gd")
const Parts := preload("res://脚本/楼房细部.gd")
const METAL := Color("c5c9cb")
const BLACK := Color("30383b")
const IVORY := Color("eee6d3")
const WOOD := Color("ac865e")
const GOLD := Color("e4c364")
const INK := Color("243a42")
const TEAL := Color("276f72")
const RED := Color("ac4741")
const CREAM := Color("f4eddf")

# 带边缘倒圆的柜板，侧面描出封边。普通模型仅用项目已有木、金属、漆材质。
static func _rounded(s: Shaper,a: Vector3,b: Vector3,r: float,mat: int,c: Color) -> void:
	Fine.soft_box(s,a.x,a.y,a.z,b.x,b.y,b.z,r,mat,c)

static func station(kind: int,tint: Color) -> Shaper:
	var s := Shaper.quick(702+kind)
	var dark := tint.darkened(.38)
	# 后立墙和悬挑檐口；左右保留通道、正面不加柱/门。
	s.solid_box(-3.02,0,-1.52,2.48,.15,-.88,Shaper.CONCRETE,Color("b8b1a4"))
	s.solid_box(-2.96,.15,-1.52,2.42,1.2,-1.36,Shaper.WAINSCOT,tint.darkened(.18))
	s.solid_box(-2.96,1.2,-1.52,2.42,2.46,-1.36,Shaper.PAINT,CREAM)
	for x: float in [-2.96,2.4]:
		s.solid_box(x-.065,0,-1.56,x+.065,2.65,-1.32,Shaper.PAINT,dark)
		s.box(x-.085,0,-1.58,x+.085,.16,-1.3,Shaper.SATIN_STEEL,METAL)
		# 斜撑是屋檐内部的受力构件，不伸进访客空间。
		s.path([Vector3(x,2.19,-1.31),Vector3(x,2.5,-.58),Vector3(x,2.63,.46)],.055,8,Shaper.PAINT,dark)
	s.box(-3.13,2.61,-1.72,2.61,2.76,1.02,Shaper.PAINT,tint)
	s.box(-3.18,2.76,-1.76,2.66,2.815,1.08,Shaper.SATIN_STEEL,METAL)
	# 屋顶板分件、滴水槽，暖白博物园/公共服务站风格。
	for i in 10:
		var x := -3.06+i*.57
		s.box(x,2.815,-1.71,x+.53,2.844,1.04,Shaper.CORRUGATED,IVORY)
		s.box(x+.54,2.62,-1.58,x+.565,2.65,1.01,Shaper.PAINT,dark)
	s.box(-3.17,2.42,.83,2.65,2.72,1.05,Shaper.PAINT,dark)
	s.box(-3.14,2.47,1.047,2.62,2.67,1.061,Shaper.PAINT,tint)
	for y: float in [2.435,2.703]: s.box(-3.16,y,1.054,2.64,y+.025,1.075,Shaper.SATIN_STEEL,GOLD if kind==0 else IVORY)
	for i in 8:
		var x := -2.96+i*.76
		s.box(x,2.585,-1.4,x+.035,2.62,.8,Shaper.VENEER,WOOD)
	# 灯具实体，照明本身由工作台按时段开关；玻璃罩小而不刺眼。
	for x: float in [-1.46,1.1]:
		s.box(x-.38,2.544,-.14,x+.38,2.605,.11,Shaper.SATIN_STEEL,METAL)
		Parts.lit(s,x-.32,2.53,-.08,x+.32,2.548,.05,Color("ffefcf"),.45)
	# 控台后墙的小储物搁板、文件本和便携对讲机。保持老板的坐姿空间。
	s.box(-1.72,1.56,-1.34,.63,1.61,-.94,Shaper.VENEER,WOOD)
	for x: float in [-1.5,.35]:
		s.box(x-.025,1.34,-1.34,x+.025,1.56,-1.01,Shaper.SATIN_STEEL,METAL)
	for i in 6:
		var x := -.1+i*.12
		s.box(x,1.61,-1.32,x+.095,1.89-(i%3)*.04,-1.08,Shaper.CLOTH,[Color("4c7686"),Color("d5bb8e"),tint,Color("52666a")][i%4])
		s.box(x+.013,1.68,-1.079,x+.08,1.76,-1.076,Shaper.PLAIN,IVORY)
	s.box(-1.48,1.61,-1.3,-1.28,1.82,-1.11,Shaper.PAINT,BLACK)
	s.tube(Vector3(-1.38,1.8,-1.22),Vector3(-1.38,2.04,-1.22),.012,.01,9,Shaper.PLAIN,BLACK)
	s.box(-1.456,1.73,-1.108,-1.304,1.78,-1.1,Shaper.SCREEN,Color("7b9f8d"))
	# 招工牌背板，文字位置在 station.gd 的原交互方向。
	s.box(.85,1.23,-1.345,2.0,2.32,-1.315,Shaper.VENEER,WOOD)
	s.box(.89,1.27,-1.314,1.96,2.28,-1.3,Shaper.PLAIN,Color("cebb9d"))
	# 工装储物柜仍沿用原碰撞范围；分扇、通风格栅、把手和锁眼。
	s.solid_box(-2.9,0,-.83,-1.9,1.75,-.05,Shaper.PAINT,dark)
	_rounded(s,Vector3(-2.88,.06,-.048),Vector3(-1.92,1.7,.012),.022,Shaper.PAINT,tint.lightened(.06))
	s.box(-2.43,.08,.014,-2.414,1.68,.02,Shaper.SATIN_STEEL,METAL)
	for x: float in [-2.86,-2.39]:
		for k in 4:
			var y := 1.53+k*.024
			s.box(x+.07,y,.016,x+.34,y+.01,.021,Shaper.PAINT,dark)
		s.path([Vector3(x+.35,.98,.025),Vector3(x+.35,.98,.077),Vector3(x+.35,1.15,.077),Vector3(x+.35,1.15,.025)],.011,7,Shaper.SATIN_STEEL,METAL)
		s.ell(Vector3(x+.35,.94,.026),Vector3(.023,.023,.009),10,6,Shaper.CHROME,METAL)
	s.box(-2.9,0,-.84,-1.9,.07,.015,Shaper.SATIN_STEEL,METAL)
	# 主台、手边矮柜：端面木纹、烤漆门、可见踢脚及台面倒角。
	s.solid_box(-1.45,0,-.35,.1,.72,.38,Shaper.PAINT,IVORY)
	_rounded(s,Vector3(-1.55,.72,-.42),Vector3(.2,.79,.45),.022,Shaper.VENEER,WOOD)
	s.box(-1.4,.1,.382,.05,.66,.427,Shaper.PAINT,tint)
	s.box(-1.43,.04,.384,.08,.1,.434,Shaper.METAL,dark)
	for i in 7:
		var x := -1.35+i*.19
		s.box(x,.13,.428,x+.025,.62,.435,Shaper.VENEER,WOOD)
	# 老板小坐椅，座面与原人物骨骼高度一致，别挡台前。
	_rounded(s,Vector3(-.99,.36,-1.02),Vector3(-.35,.44,-.37),.04,Shaper.CLOTH,Color("665e53"))
	for x: float in [-.93,-.41]:
		for z: float in [-.95,-.43]:
			s.tube(Vector3(x,0,z),Vector3(x,.37,z),.018,.02,8,Shaper.PAINT,BLACK)
	s.tube(Vector3(-.94,.4,-1.0),Vector3(-.94,.86,-1.0),.022,.02,10,Shaper.SATIN_STEEL,METAL)
	s.tube(Vector3(-.40,.4,-1.0),Vector3(-.40,.86,-1.0),.022,.02,10,Shaper.SATIN_STEEL,METAL)
	_rounded(s,Vector3(-.98,.66,-1.04),Vector3(-.36,.95,-.95),.025,Shaper.CLOTH,Color("665e53"))
	# 右边业务板面保持按钮与地图所在的台高。
	s.solid_box(.6,0,-.35,2.1,.82,.4,Shaper.PAINT,tint)
	_rounded(s,Vector3(.5,.82,-.45),Vector3(2.2,.88,.52),.016,Shaper.VENEER,WOOD)
	for x: float in [.69,1.4]:
		_rounded(s,Vector3(x,.12,.401),Vector3(x+.59,.74,.427),.015,Shaper.PAINT,tint.lightened(.04))
		s.box(x+.43,.56,.428,x+.53,.585,.453,Shaper.SATIN_STEEL,METAL)
	s.box(.6,.03,.41,2.1,.09,.455,Shaper.METAL,dark)
	# 台前任务牌用深底及银边。留 0.01 米给文字避免 z-fighting。
	_rounded(s,Vector3(.53,.94,.50),Vector3(2.16,1.30,.541),.022,Shaper.PAINT,dark)
	s.box(.56,.965,.542,2.13,1.275,.545,Shaper.PLAIN,INK)
	# 业务台左侧便签、笔、水杯，完全在原台面之上。
	s.at(-.73,.791,.01,-.07)
	s.box(-.23,0,-.16,.23,.022,.16,Shaper.PLAIN,IVORY)
	for j in 5: s.box(-.19,.023,-.11+j*.044,.16,.026,-.101+j*.044,Shaper.PLAIN,Color("9f9b90"))
	s.tube(Vector3(-.14,.04,.11),Vector3(.11,.04,.10),.008,.009,8,Shaper.PAINT,INK)
	s.pop()
	s.lathe(Vector3(-1.24,.79,.12),[[.038,0],[.046,.10],[.042,.105],[.039,.09]],14,Shaper.CERAMIC,CREAM)
	s.path([Vector3(-1.196,.84,.12),Vector3(-1.17,.86,.12),Vector3(-1.17,.88,.12),Vector3(-1.196,.89,.12)],.006,7,Shaper.CERAMIC,CREAM)
	# 台前防滑地面及排队脚印：不另加地台、不抬高地面，也不截断原园路。
	for i in 5:
		var x := -2.8+i*1.03
		s.box(x,.005,.58,x+.95,.011,1.35,Shaper.RUG,Color("585d56").lerp(dark,.35))
		s.box(x+.05,.012,1.28,x+.9,.017,1.31,Shaper.PLAIN,tint.lightened(.3))
	for i in 3:
		var z := 1.69+i*.48
		for x: float in [-.20,.02]:
			s.at(x,.013,z,(-.12 if x<0 else .12))
			s.ell(Vector3(0,0,0),Vector3(.065,.006,.15),9,5,Shaper.PAINT,Color("c1a566") if kind==0 else Color("c1a6a1"))
			s.pop()
	# 一块侧侧牌只占台后墙表面，不挡前台或寻路点。
	s.box(-2.84,1.92,-1.34,-1.87,2.28,-1.29,Shaper.PAINT,dark)
	return s

static func queue(s: Shaper,tint: Color) -> void:
	# 身高尺左侧两枚软隔离带立柱，只沿一侧，不在经过原园路的方向截断。
	for z: float in [1.7,2.55]:
		s.lathe(Vector3(2.70,0,z),[[.19,0],[.19,.035],[.12,.07],[.037,.11],[.037,.92]],12,Shaper.SATIN_STEEL,METAL)
		s.ell(Vector3(2.7,.96,z),Vector3(.05,.055,.05),10,6,Shaper.PAINT,TEAL)
		s.col(2.63,0,z-.07,2.77,.95,z+.07)
	s.box(2.67,.83,1.72,2.73,.9,2.53,Shaper.CLOTH,tint)
	s.col(2.65,.8,1.69,2.75,.92,2.56)
	# 候测方向用地面砖纹中的短箭头表示，不遮挡动作提示。
	for z: float in [1.45,2.13,2.78]:
		s.box(3.31,.012,z-.16,3.49,.017,z+.16,Shaper.PAINT,GOLD)
		s.quad(Vector3(3.17,.019,z-.11),Vector3(3.4,.019,z-.37),Vector3(3.63,.019,z-.11),Vector3(3.4,.019,z-.11),Vector3.UP,Shaper.PAINT,GOLD)

static func park(s: Shaper,tint: Color) -> void:
	# 身高尺底座和倒角支撑柱，刻度板与红线保留在原 1.20 m 的位置。
	_rounded(s,Vector3(2.95,0,-.3),Vector3(3.85,.055,.85),.018,Shaper.METAL,Color("6e8187"))
	s.col(2.95,0,-.3,3.85,.055,.85)
	for x: float in [3.06,3.78]:
		for z: float in [-.18,.74]:
			s.ell(Vector3(x,.058,z),Vector3(.022,.01,.022),8,4,Shaper.CHROME,METAL)
	_rounded(s,Vector3(3.14,.065,-.35),Vector3(3.86,1.91,-.235),.035,Shaper.PAINT,IVORY)
	s.col(3.17,0,-.35,3.84,1.9,-.235)
	s.box(3.16,.12,-.235,3.22,1.85,-.22,Shaper.SATIN_STEEL,METAL)
	s.box(3.80,.12,-.235,3.84,1.85,-.22,Shaper.SATIN_STEEL,METAL)
	for i in 35:
		var y := .10+i*.05
		var major := i%4==2
		s.box(3.58 if major else 3.67,y-.005,-.217,3.79,y+.005,-.209,Shaper.PAINT,BLACK)
	s.box(3.21,1.193,-.215,3.8,1.207,-.205,Shaper.PAINT,Color("d0443b"))
	# 导尺两侧不穿过游客动作空间。
	s.box(3.21,.11,-.219,3.25,1.78,-.211,Shaper.SATIN_STEEL,METAL)
	for i in 2:
		var x := .96+i*.73
		_rounded(s,Vector3(x-.235,.88,-.235),Vector3(x+.235,.922,.235),.025,Shaper.PAINT,BLACK)
		s.box(x-.20,.921,-.20,x+.20,.927,.20,Shaper.SATIN_STEEL,METAL)
	# 教学座从原方块改为具有支脚、软座背、铰链和铆钉的独立座舱。
	s.solid_box(4.55,0,-.74,5.65,.13,.40,Shaper.PAINT,Color("4e656a"))
	_rounded(s,Vector3(4.62,.125,-.69),Vector3(5.58,.25,.32),.04,Shaper.PAINT,tint.darkened(.25))
	for x: float in [4.72,5.48]:
		s.tube(Vector3(x,.18,-.45),Vector3(x,.52,.15),.055,.063,12,Shaper.SATIN_STEEL,METAL)
		s.tube(Vector3(x,.18,.20),Vector3(x,.5,-.37),.055,.063,12,Shaper.SATIN_STEEL,METAL)
		s.box(x-.07,.13,-.51,x+.07,.24,.29,Shaper.METAL,BLACK)
	_rounded(s,Vector3(4.65,.44,-.6),Vector3(5.55,.61,.3),.085,Shaper.CLOTH,Color("b2744b"))
	_rounded(s,Vector3(4.64,.60,-.67),Vector3(5.56,1.29,-.45),.09,Shaper.CLOTH,Color("9a553b"))
	s.box(4.74,.64,-.44,5.46,1.18,-.432,Shaper.CLOTH,Color("c18b61"))
	for i in 4:
		var x := 4.82+i*.18
		s.path([Vector3(x,.66,-.428),Vector3(x,.9,-.426),Vector3(x,1.13,-.428)],.006,6,Shaper.CLOTH,Color("c7a17f"))
	s.col(4.61,.2,-.67,5.59,1.29,-.40)
	s.col(4.65,.2,-.6,5.55,.61,.3)
	for x: float in [4.72,5.48]:
		s.tube(Vector3(x-.055,1.00,-.43),Vector3(x+.055,1.00,-.43),.115,.115,16,Shaper.SATIN_STEEL,METAL,true,Shaper.PAINT,BLACK)
		s.tube(Vector3(x,1.0,-.43),Vector3(x,1.0,.20),.037,.037,10,Shaper.METAL,METAL)
	# 座后警示牌与器材桶都远离演员/玩家进出边。
	s.box(4.62,1.35,-.68,5.58,1.58,-.63,Shaper.PAINT,BLACK)
	s.box(4.65,1.37,-.63,5.55,1.56,-.625,Shaper.PAINT,GOLD)
	s.lathe(Vector3(6.30,0,-.65),[[.26,0],[.29,.08],[.31,.84],[.30,.9],[.24,.9],[.24,.81]],20,Shaper.PAINT,tint.darkened(.17))
	s.lathe(Vector3(6.30,.87,-.65),[[.30,0],[.31,.035],[.24,.04],[.23,0]],24,Shaper.SATIN_STEEL,METAL)
	s.lathe(Vector3(6.30,.78,-.65),[[.23,0],[0,0]],20,Shaper.PAINT,BLACK)
	# 贴合桶身的分类标贴、铰链和脚踏边；桶身碰撞不封住投口上方。
	s.box(6.09,.52,-.339,6.51,.72,-.326,Shaper.PLAIN,IVORY)
	s.box(6.11,.55,-.325,6.49,.57,-.323,Shaper.PAINT,tint)
	s.box(6.20,.03,-.375,6.40,.07,-.19,Shaper.METAL,METAL)
	for x: float in [6.15,6.45]: s.box(x-.06,.87,-.95,x+.06,.96,-.89,Shaper.SATIN_STEEL,METAL)
	s.col(6.02,0,-.92,6.58,.94,-.36)
	queue(s,tint)

static func restraint() -> MeshInstance3D:
	var s := Shaper.quick()
	for x: float in [-.38,.38]:
		s.path([Vector3(x,0,0),Vector3(x,.015,.44),Vector3(x,.025,.69)],.045,12,Shaper.SATIN_STEEL,METAL)
		s.tube(Vector3(x,0,.32),Vector3(x,0,.54),.062,.064,12,Shaper.PAINT,BLACK)
	s.tube(Vector3(-.38,.025,.69),Vector3(.38,.025,.69),.065,.065,16,Shaper.SATIN_STEEL,METAL)
	s.tube(Vector3(-.31,.025,.69),Vector3(.31,.025,.69),.088,.088,16,Shaper.CLOTH,GOLD)
	for x: float in [-.32,.32]:
		s.tube(Vector3(x-.013,.025,.69),Vector3(x+.013,.025,.69),.089,.089,14,Shaper.CLOTH,BLACK)
	return s.build("软包教学安全杠")

static func control() -> Shaper:
	var s := Shaper.quick()
	_rounded(s,Vector3(-4.33,0,-.76),Vector3(-3.27,.10,.20),.035,Shaper.SATIN_STEEL,METAL)
	s.solid_box(-4.25,.09,-.65,-3.35,.90,.12,Shaper.PAINT,Color("495b60"))
	_rounded(s,Vector3(-4.30,.9,-.70),Vector3(-3.30,.99,.17),.022,Shaper.SATIN_STEEL,METAL)
	s.box(-4.20,.1,.122,-3.40,.75,.134,Shaper.PAINT,Color("37484c"))
	for j in 5: s.box(-4.10,.16+j*.055,.134,-3.50,.18+j*.055,.145,Shaper.METAL,BLACK)
	s.box(-4.23,.79,.125,-3.37,.87,.15,Shaper.PAINT,GOLD)
	# 标准启动按钮与其它装饰按钮在同一斜面，互动仍只有原启动确认动作。
	s.lathe(Vector3(-3.81,.992,-.06),[[.123,0],[.123,.018],[.102,.035],[.093,.035]],16,Shaper.SATIN_STEEL,METAL)
	# 仅绿色启动为可按；其余是状态灯孔位，不做假按钮。
	for x: float in [-4.09,-3.53]: s.lathe(Vector3(x,.992,-.06),[[.068,0],[.068,.014],[.052,.024]],16,Shaper.SATIN_STEEL,METAL)
	# 状态显示面与红/黄/绿信号灯单独更新；背板有固定镀铬边。
	_rounded(s,Vector3(-4.18,.99,-.68),Vector3(-3.42,1.38,-.43),.025,Shaper.PAINT,BLACK)
	s.box(-4.12,1.02,-.425,-3.48,1.31,-.417,Shaper.SCREEN,Color("234846"))
	s.tube(Vector3(-3.80,1.37,-.565),Vector3(-3.80,1.51,-.565),.028,.025,10,Shaper.SATIN_STEEL,METAL)
	s.lathe(Vector3(-3.80,1.51,-.565),[[.095,0],[.095,.025],[.078,.03]],15,Shaper.SATIN_STEEL,METAL)
	s.box(-4.17,.985,-.31,-3.43,.993,-.285,Shaper.PAINT,GOLD)
	return s

static var _litter_mesh: Mesh
static func litter() -> MeshInstance3D:
	if _litter_mesh:
		var mi := MeshInstance3D.new()
		mi.mesh = _litter_mesh
		return mi
	# 废纸包折成起伏的四面、红印刷条，旁边一个压扁的纸杯和小票；不追加碰撞。
	var s := Shaper.quick(219)
	var points := [Vector3(-.19,.011,-.08),Vector3(.12,.015,-.11),Vector3(.17,.028,.11),Vector3(-.16,.019,.10)]
	var mid := Vector3(.01,.06,-.02)
	for i in 4:
		var a: Vector3 = points[i]
		var b: Vector3 = points[(i+1)%4]
		s.quad(a,b,mid,mid,(b-a).cross(mid-a).normalized()*-1,Shaper.CLOTH,Color("e8d6b1").darkened(.03*i))
	s.box(-.11,.027,.036,.10,.031,.060,Shaper.PAINT,Color("a34c42"))
	s.at(.20,.08,-.055,1.08)
	s.push(Transform3D(Basis(Vector3.RIGHT,PI/2),Vector3.ZERO))
	s.lathe(Vector3.ZERO,[[.037,0],[.054,.10],[.045,.101],[.044,.088]],13,Shaper.PLAIN,CREAM)
	s.lathe(Vector3.ZERO,[[.049,.064],[.054,.082]],13,Shaper.PAINT,Color("8b4e50"))
	s.pop()
	s.pop()
	s.at(-.18,.012,.105,-.25)
	s.box(-.07,0,-.12,.07,.007,.12,Shaper.PLAIN,IVORY)
	for i in 4: s.box(-.052,.008,-.09+i*.032,.052,.012,-.083+i*.032,Shaper.PLAIN,Color("a2a29c"))
	s.pop()
	var mi := s.build("褶皱纸袋、纸杯和票据")
	_litter_mesh = mi.mesh
	return mi

# ───────── 志愿服务 ─────────
static func map_sheet() -> Shaper:
	var s := Shaper.quick()
	# 真实广场轮廓简图：中轴、蓝色采光顶、两侧绿地、北面的旗杆。
	_rounded(s,Vector3(.61,.883,-.28),Vector3(1.30,.899,.30),.012,Shaper.PLAIN,IVORY)
	s.box(.625,.9,-.263,1.285,.902,.285,Shaper.PLAIN,Color("dcd4c1"))
	for x: float in [.655,1.152]:
		s.box(x,.903,-.235,x+.098,.905,.247,Shaper.PLAIN,Color("8bac87"))
		for z: float in [-.18,-.03,.12,.20]:
			s.ell(Vector3(x+.048,.906,z),Vector3(.026,.004,.018),10,5,Shaper.PLAIN,Color("4d7653"))
	s.box(.9,.903,-.23,.982,.906,.245,Shaper.PLAIN,Color("b7b5a6"))
	for z: float in [-.17,.06,.17]:
		s.box(.925,.907,z-.035,.958,.909,z+.035,Shaper.PLAIN,Color("6aabb7"))
	s.ell(Vector3(.94,.91,-.063),Vector3(.062,.008,.048),13,6,Shaper.PLAIN,Color("528a99"))
	s.ell(Vector3(.94,.91,-.216),Vector3(.028,.008,.025),12,6,Shaper.PAINT,Color("a34c42"))
	for i in 3:
		var x := .81+i*.11
		s.box(x,.911,.25,x+.047,.913,.264,Shaper.PAINT,[Color("528a99"),Color("8bac87"),Color("a34c42")][i])
	# 文件夹收边、折线，不借用用户未提供的图像。
	for x: float in [.72,1.17]: s.box(x,.900,-.263,x+.003,.91,.285,Shaper.METAL,Color("d3ccbc"))
	return s

static func map_route(kind: int) -> MeshInstance3D:
	var s := Shaper.quick()
	var shade := Color("b54d3a") if kind==1 else Color("e6aa42")
	var points := [Vector3(1.14,.915,.02),Vector3(1.01,.915,-.04)]
	if kind==0: points.append(Vector3(.99,.915,-.065))
	else:
		points.append(Vector3(1.015,.915,-.213))
		points.append(Vector3(.967,.915,-.215))
	for i in points.size()-1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i+1]
		s.path([a,b],.007,7,Shaper.GLOSS,shade)
	s.ell(points[-1],Vector3(.015,.006,.015),12,6,Shaper.PAINT,shade)
	return s.build("高亮路线"+str(kind))

static func marker() -> MeshInstance3D:
	var s := Shaper.quick()
	# 小巧、加重的志愿移动牌，不添加地面碰撞；短支架和反光底边增加细节。
	_rounded(s,Vector3(-.29,0,-.24),Vector3(.29,.075,.24),.025,Shaper.PAINT,Color("465453"))
	for x: float in [-.18,.18]:
		s.tube(Vector3(x,.075,-.02),Vector3(x,1.24,-.02),.026,.023,10,Shaper.SATIN_STEEL,METAL)
		s.tube(Vector3(x,.055,.17),Vector3(x,.62,-.02),.021,.02,8,Shaper.PAINT,Color("4c6265"))
		s.box(x-.065,.024,-.29,x+.065,.085,-.24,Shaper.PLAIN,Color("272e2e"))
	_rounded(s,Vector3(-.64,1.08,-.095),Vector3(.64,1.57,.095),.032,Shaper.PAINT,RED)
	for z: float in [-.096,.096]:
		s.box(-.58,1.14,z-.007,.58,1.51,z+.007,Shaper.PAINT,CREAM)
		s.box(-.54,1.18,z-.008,.54,1.47,z+.008,Shaper.PAINT,RED)
		s.box(-.52,1.19,z-.009,-.48,1.46,z+.009,Shaper.PAINT,GOLD)
		s.box(.48,1.19,z-.009,.52,1.46,z+.009,Shaper.PAINT,GOLD)
	return s.build("双面反光导向牌")

# ───────── 第三轮：真正的按件反馈与实景导览 ─────────
static var _pads := {}
static var _lenses := {}
static var _leaflet: Mesh
static var _lens_mesh: SphereMesh

static func pad(c: Color,round_: bool) -> MeshInstance3D:
	var key := str(c)+str(round_)
	if not _pads.has(key):
		var s := Shaper.quick()
		if round_: s.ell(Vector3(0,.035,0),Vector3(.097,.045,.097),16,8,Shaper.GLOSS,c)
		else:
			_rounded(s,Vector3(-.197,0,-.194),Vector3(.197,.043,.194),.018,Shaper.PAINT,c)
			s.box(-.146,.043,-.017,.146,.050,.017,Shaper.GLOSS,c.lightened(.16))
		_pads[key] = s.mesh()
	var mi := MeshInstance3D.new()
	mi.mesh = _pads[key]
	return mi

static func lens_mesh() -> SphereMesh:
	if not _lens_mesh:
		_lens_mesh = SphereMesh.new()
		_lens_mesh.radius = .026
		_lens_mesh.height = .041
		_lens_mesh.radial_segments = 12
		_lens_mesh.rings = 6
	return _lens_mesh

static func lens(c: Color,lit: bool) -> StandardMaterial3D:
	var key := str(c)+str(lit)
	if not _lenses.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c if lit else c.darkened(.70)
		m.roughness = .26
		m.emission_enabled = lit
		m.emission = c
		m.emission_energy_multiplier = .85
		_lenses[key] = m
	return _lenses[key]

static func bin_lid() -> MeshInstance3D:
	# 原点为桶后侧铰链。圆盖随踏板开启，下面是投口，不用假盖体遮挡。
	var s := Shaper.quick()
	s.lathe(Vector3(0,0,.28),[[.30,0],[.315,.035],[.30,.052],[0,.063]],24,Shaper.SATIN_STEEL,METAL)
	s.path([Vector3(-.07,.042,.48),Vector3(-.07,.083,.48),Vector3(.07,.083,.48),Vector3(.07,.042,.48)],.012,8,Shaper.PAINT,BLACK)
	return s.build("分类桶活动盖")

static func leaflet() -> MeshInstance3D:
	if not _leaflet:
		var s := Shaper.quick()
		s.box(-.10,0,-.071,.10,.008,.071,Shaper.PLAIN,CREAM)
		s.box(-.093,.009,-.065,.093,.011,.065,Shaper.PLAIN,Color("e1d5b9"))
		for x: float in [-.07,.056]:
			s.box(x,.012,-.057,x+.023,.014,.056,Shaper.PLAIN,Color("82a885"))
		s.box(-.014,.012,-.052,.014,.014,.058,Shaper.PLAIN,Color("91b7bc"))
		s.ell(Vector3(0,.017,-.024),Vector3(.025,.004,.018),12,6,Shaper.PAINT,Color("528a99"))
		s.ell(Vector3(0,.018,-.052),Vector3(.012,.004,.012),10,5,Shaper.PAINT,RED)
		for z: float in [-.043,-.018,.02,.045]:
			s.box(.044,.016,z,.087,.018,z+.004,Shaper.PLAIN,Color("827d72"))
		_leaflet = s.mesh()
	var mi := MeshInstance3D.new()
	mi.mesh = _leaflet
	return mi

# 实际广场北段 x[-45,65], z[-115,-15]，地图宽 1.54 米、深 1.4 米。
const MAP_SCALE := .014
static func map_at(p: Vector2) -> Vector3:
	return Vector3((p.x-10)*MAP_SCALE,1.48+( -p.y-65)*MAP_SCALE,.077)

static func _map_rect(s: Shaper,a: Vector2,b: Vector2,depth: float,c: Color) -> void:
	var x := map_at(a)
	var y := map_at(b)
	s.box(minf(x.x,y.x),minf(x.y,y.y),depth,maxf(x.x,y.x),maxf(x.y,y.y),depth+.006,Shaper.PLAIN,c)

static func big_map() -> Shaper:
	var s := Shaper.quick()
	# 带粗底座和雨檐的独立公共信息牌，路面只占一小条，正面视线范围内的按钮单独做。
	for x: float in [-.80,.80]:
		_rounded(s,Vector3(x-.16,0,-.14),Vector3(x+.16,.055,.21),.025,Shaper.CONCRETE,Color("9b9a93"))
		s.solid_box(x-.035,.055,-.065,x+.035,2.55,.065,Shaper.SATIN_STEEL,METAL)
	_rounded(s,Vector3(-.94,.55,-.085),Vector3(.94,2.57,.064),.024,Shaper.PAINT,INK)
	s.col(-.94,.55,-.085,.94,2.57,.064)
	s.box(-.83,.735,.064,.725,2.22,.071,Shaper.PLAIN,Color("ded7c4"))
	s.box(-.90,2.285,.066,.90,2.54,.073,Shaper.PAINT,RED)
	s.box(-.90,.573,.067,.90,.695,.075,Shaper.PAINT,RED.darkened(.25))
	# 既有北侧铺地、绿地、玻璃采光带、圆顶、旗杆。
	_map_rect(s,Vector2(-45,-115),Vector2(65,-15),.073,Color("e1d8c3"))
	for q in [[Vector2(-45,-115),Vector2(-34,-92)],[Vector2(-45,-88),Vector2(-34,-69)],[Vector2(29,-113),Vector2(54,-68)],[Vector2(57,-60),Vector2(65,-49)],[Vector2(57,-44),Vector2(65,-15)]]:
		_map_rect(s,q[0],q[1],.081,Color("8caf83"))
	_map_rect(s,Vector2(-7,-113),Vector2(0,-16),.081,Color("b9b9ae"))
	_map_rect(s,Vector2(-8,-86),Vector2(0,-58),.088,Color("77a8b5"))
	_map_rect(s,Vector2(-8,-18),Vector2(0,-15),.088,Color("77a8b5"))
	var dome := map_at(Vector2(-4,-38))
	dome.z = .09
	s.ell(dome,Vector3(15*MAP_SCALE,15*MAP_SCALE,.014),28,7,Shaper.GLOSS,Color("528a99"))
	for r: float in [.10,.16]:
		for j in 20:
			var a := j*TAU/20
			var b := (j+1)*TAU/20
			s.path([dome+Vector3(cos(a)*r,sin(a)*r,.014),dome+Vector3(cos(b)*r,sin(b)*r,.014)],.003,5,Shaper.METAL,Color("cbd8d7"))
	var f := map_at(Vector2(-4,-101))
	s.ell(Vector3(f.x,f.y,.096),Vector3(.075,.075,.011),16,6,Shaper.PAINT,Color("aa9476"))
	s.box(f.x-.008,f.y-.044,.102,f.x+.008,f.y+.078,.108,Shaper.SATIN_STEEL,METAL)
	s.box(f.x+.008,f.y+.038,.109,f.x+.075,f.y+.073,.117,Shaper.PAINT,Color("a8423b"))
	var you := map_at(Vector2(25,-48))
	s.ell(Vector3(you.x,you.y,.112),Vector3(.047,.047,.012),16,6,Shaper.PAINT,RED)
	s.ell(Vector3(you.x,you.y,.125),Vector3(.02,.02,.004),10,5,Shaper.PLAIN,CREAM)
	# 两枚实际目的地键在板右缘，不和地图文字重合。
	for y: float in [1.25,1.63]:
		s.ell(Vector3(.80,y,.082),Vector3(.073,.073,.020),16,8,Shaper.SATIN_STEEL,METAL)
	s.box(-.99,2.57,-.18,.99,2.62,.22,Shaper.PAINT,RED)
	s.box(-1.0,2.62,-.19,1.0,2.648,.23,Shaper.SATIN_STEEL,METAL)
	s.box(-.69,2.54,.098,.69,2.57,.162,Shaper.SATIN_STEEL,METAL)
	Parts.lit(s,-.64,2.53,.106,.64,2.541,.15,Color("fff8e4"),.5)
	return s

static func route_line(points: Array[Vector3],variant: int) -> MeshInstance3D:
	var s := Shaper.quick()
	var c := Color("bb493c") if variant==1 else Color("d88d36")
	var last := map_at(Vector2(25,-48))
	last.z = .14
	for p in points:
		var next := map_at(Vector2(25+p.x,-48+p.z))
		next.z = .14
		s.path([last,next],.009,8,Shaper.PAINT,c)
		s.ell(next,Vector3(.014,.014,.01),12,6,Shaper.PAINT,c)
		last = next
	return s.build("实景路线"+str(variant))

static func direction() -> Shaper:
	var s := Shaper.quick()
	# 仅贴地的入口导向：向着已有海盗船南侧站台；不替换原园路或增设堵路构件。
	for q in [[Vector3(-5.25,.012,2.20),.59],[Vector3(-7.15,.012,-.65),.52],[Vector3(-8.7,.012,-3.4),.11]]:
		s.at(q[0].x,q[0].y,q[0].z,q[1])
		s.box(-.08,0,-.03,.08,.007,.39,Shaper.PAINT,GOLD)
		s.quad(Vector3(-.20,.008,.02),Vector3(0,.008,-.29),Vector3(.20,.008,.02),Vector3(0,.008,.02),Vector3.UP,Shaper.PAINT,GOLD)
		s.pop()
	# 站台旁独立牌只占地 0.37m 深，留出所有操作点前净宽。
	_rounded(s,Vector3(-5.38,0,-.68),Vector3(-4.57,.065,-.33),.025,Shaper.CONCRETE,Color("999990"))
	s.solid_box(-5.03,.065,-.57,-4.95,1.74,-.49,Shaper.SATIN_STEEL,METAL)
	_rounded(s,Vector3(-5.56,1.13,-.64),Vector3(-4.43,1.80,-.45),.035,Shaper.PAINT,TEAL)
	s.col(-5.56,1.13,-.64,-4.43,1.80,-.45)
	s.box(-5.50,1.19,-.448,-4.49,1.74,-.44,Shaper.PLAIN,CREAM)
	return s
