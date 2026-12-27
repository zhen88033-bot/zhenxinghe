extends RefCounted
## 银行柜台与大厅的细部。沿用游戏实体材质；柜台操作物的位置不改，灯光和钞票由 银行柜台.gd 管。
const Shapes := preload("res://工具/家居造型.gd")
const Office := preload("res://脚本/写字楼陈设.gd")
const TEAL := Color("24596a")
const INK := Color("293d46")
const IVORY := Color("e5e2d9")
const OAK := Color("98744f")
const BRASS := Color("bfa278")
const STEEL := Color("adb8ba")
const RED := Color("b8674d")
const GREEN := Color("529879")
const PAPER := Color("d3aaa0")

static func box(s: Shaper,p: Vector3,size: Vector3,mat: int,c: Color) -> void:
	s.box(p.x-size.x*.5,p.y,p.z-size.z*.5,p.x+size.x*.5,p.y+size.y,p.z+size.z*.5,mat,c)

static func rounded(s: Shaper,p: Vector3,size: Vector3,r: float,mat: int,c: Color) -> void:
	Shapes.soft_box(s,p.x-size.x*.5,p.y,p.z-size.z*.5,p.x+size.x*.5,p.y+size.y,p.z+size.z*.5,r,mat,c)

static func desk(s: Shaper) -> void:
	# 胡桃木台身配浅石材台面，踢脚、木饰面板缝、磨边与拉丝铝收口。
	s.col(-1.4,0,-.43,1.4,1.02,.43)
	box(s,Vector3(0,.0,0),Vector3(2.78,.095,.77),Shaper.SATIN_STEEL,INK)
	rounded(s,Vector3(0,.10,0),Vector3(2.79,.82,.80),.032,Shaper.VENEER,OAK)
	for i in 3:
		var x := -0.91+float(i)*.91
		box(s,Vector3(x,.19,.414),Vector3(.88,.62,.027),Shaper.PAINT,TEAL.lightened(.05))
		box(s,Vector3(x,.30,.431),Vector3(.84,.022,.01),Shaper.SATIN_STEEL,BRASS)
		for j in 9:
			box(s,Vector3(x-.37+float(j)*.087,.365,.430),Vector3(.012,.41,.019),Shaper.VENEER,OAK.darkened(.18))
	box(s,Vector3(0,.87,.42),Vector3(2.82,.043,.052),Shaper.SATIN_STEEL,BRASS)
	rounded(s,Vector3(0,.917,0),Vector3(2.97,.105,1.00),.018,Shaper.QUARTZ,IVORY)
	# 台面背后透明侧屏分隔相邻柜台，正面的操作和通行开口保持原尺寸。
	for k: float in [-1.0,1.0]:
		var x := k*1.405
		for z: float in [-.38,.19]:
			s.tube(Vector3(x,1.019,z),Vector3(x,1.85,z),.018,.018,8,Shaper.SATIN_STEEL,STEEL)
		s.glass(Vector3(x,1.08,-.38),Vector3(x,1.08,.19),Vector3(x,1.83,.19),Vector3(x,1.83,-.38),Vector3.RIGHT)
		box(s,Vector3(x,1.079,-.095),Vector3(.04,.045,.59),Shaper.SATIN_STEEL,STEEL)
		box(s,Vector3(x,1.82,-.095),Vector3(.04,.045,.59),Shaper.SATIN_STEEL,STEEL)
		box(s,Vector3(x,1.45,-.39),Vector3(.035,.45,.035),Shaper.SATIN_STEEL,STEEL)
	# 独立的 LED 叫号屏与业务状态屏，黑色面板不会与文字叠层。
	for k: float in [-1.0,1.0]:
		box(s,Vector3(k*1.395,1.85,-.43),Vector3(.055,.40,.065),Shaper.SATIN_STEEL,STEEL)
	rounded(s,Vector3(0,1.965,-.46),Vector3(2.83,.26,.13),.028,Shaper.PAINT,TEAL)
	box(s,Vector3(0,1.98,-.386),Vector3(2.69,.042,.019),Shaper.SATIN_STEEL,BRASS)
	rounded(s,Vector3(0,1.655,-.46),Vector3(1.55,.24,.11),.023,Shaper.GLOSS,INK)
	box(s,Vector3(0,1.67,-.398),Vector3(1.43,.21,.01),Shaper.SCREEN,Color("142b2d"))
	rounded(s,Vector3(0,1.435,-.46),Vector3(2.73,.18,.11),.018,Shaper.SCREEN,INK)

static func terminal(s: Shaper) -> void:
	# 叫号器：底壳、圆角面盖、软键、侧孔与铭牌。
	rounded(s,Vector3(-1.14,1.022,.16),Vector3(.36,.09,.30),.016,Shaper.PAINT,INK)
	rounded(s,Vector3(-1.14,1.105,.16),Vector3(.32,.055,.26),.012,Shaper.GLOSS,TEAL)
	rounded(s,Vector3(-1.14,1.156,.19),Vector3(.16,.021,.12),.006,Shaper.GLOSS,GOLD_COLOR())
	for j in 5: box(s,Vector3(-1.27+float(j)*.055,1.055,.313),Vector3(.023,.009,.006),Shaper.PLAIN,INK.darkened(.35))
	# 三组防滑收钞槽和已清点区；唇缘高度低，不遮挡操作判定。
	for x: float in [-.69,-.19,.31]:
		rounded(s,Vector3(x,1.02,.15),Vector3(.44,.026,.32),.006,Shaper.GLOSS,TEAL.darkened(.22))
		rounded(s,Vector3(x,1.02,-.21),Vector3(.44,.026,.31),.006,Shaper.PAINT,Color("b59b78"))
		for k: float in [-1.0,1.0]:
			box(s,Vector3(x+k*.204,1.04,.15),Vector3(.018,.035,.32),Shaper.SATIN_STEEL,STEEL)
			box(s,Vector3(x+k*.204,1.04,-.21),Vector3(.018,.026,.31),Shaper.SATIN_STEEL,BRASS)
		for j in 7: box(s,Vector3(x-.15+float(j)*.05,1.045,.15),Vector3(.012,.002,.23),Shaper.PLAIN,TEAL.darkened(.4))
		box(s,Vector3(x,1.045,.304),Vector3(.27,.007,.016),Shaper.SATIN_STEEL,BRASS)
	# 核验机：奶白外壳、嵌屏、进纸槽、散热鳍片、标示灯。
	rounded(s,Vector3(.91,1.02,-.155),Vector3(.65,.23,.48),.025,Shaper.PAINT,IVORY)
	rounded(s,Vector3(.91,1.24,-.155),Vector3(.61,.066,.43),.020,Shaper.PAINT,TEAL)
	box(s,Vector3(.91,1.07,.086),Vector3(.46,.097,.014),Shaper.GLOSS,INK)
	box(s,Vector3(.91,1.088,.096),Vector3(.38,.019,.012),Shaper.PLAIN,INK.darkened(.4))
	box(s,Vector3(.91,1.266,.060),Vector3(.48,.083,.045),Shaper.GLOSS,INK)
	for j in 7:
		box(s,Vector3(.65+float(j)*.072,1.047,-.405),Vector3(.034,.06,.006),Shaper.PLAIN,INK)
	for i in 2:
		var x := .68+float(i)*.53
		rounded(s,Vector3(x,1.022,.29),Vector3(.36,.085,.20),.017,Shaper.SATIN_STEEL,INK)
		rounded(s,Vector3(x,1.106,.29),Vector3(.29,.033,.15),.01,Shaper.GLOSS,GREEN if i==0 else RED)
	# 票据打印机在叫号器后，不挡进钞盘。
	rounded(s,Vector3(-1.13,1.023,-.245),Vector3(.30,.14,.25),.015,Shaper.PAINT,IVORY)
	box(s,Vector3(-1.13,1.163,-.22),Vector3(.218,.012,.035),Shaper.PLAIN,INK)
	box(s,Vector3(-1.13,1.055,-.116),Vector3(.12,.018,.012),Shaper.SCREEN,Color("122d29"))

static func GOLD_COLOR() -> Color: return Color("d6b97f")

static func locker(s: Shaper) -> void:
	s.col(-2.05,0,-1.18,-1.48,1.82,-.64)
	rounded(s,Vector3(-1.765,.02,-.91),Vector3(.57,1.80,.54),.014,Shaper.VENEER,OAK)
	box(s,Vector3(-1.765,.05,-.635),Vector3(.54,1.73,.027),Shaper.PAINT,TEAL.darkened(.08))
	for j in 2:
		var y := .08+float(j)*.85
		box(s,Vector3(-1.765,y,-.616),Vector3(.5,.815,.015),Shaper.PAINT,TEAL.lightened(.12))
		for k in 4: box(s,Vector3(-1.765,y+.70-float(k)*.032,-.602),Vector3(.28,.011,.008),Shaper.PLAIN,INK)
		box(s,Vector3(-1.58,y+.34,-.595),Vector3(.024,.13,.036),Shaper.SATIN_STEEL,STEEL)
	box(s,Vector3(-1.765,1.78,-.61),Vector3(.54,.04,.025),Shaper.SATIN_STEEL,BRASS)

static func hall(s: Shaper) -> void:
	# 新增薄层水磨石铺地、分缝和导向线；原房间的碰撞地面与门口毯子不改。
	box(s,Vector3(1.65,.006,.60),Vector3(10.45,.012,9.65),Shaper.TERRAZZO,Color("bcb8ab"))
	for x: float in [-3.25,-2.25,-1.25,-.25,.75,1.75,2.75,3.75,4.75,5.75,6.75]:
		box(s,Vector3(x,.019,.60),Vector3(.008,.002,9.45),Shaper.PLAIN,Color("aaa598"))
	for z: float in [-4.05,-3.05,-2.05,-1.05,-.05,.95,1.95,2.95,3.95,4.95]:
		box(s,Vector3(1.65,.02,z),Vector3(10.25,.002,.008),Shaper.PLAIN,Color("aaa598"))
	for x: float in [.80,2.5]:
		box(s,Vector3(x,.023,3.0),Vector3(.045,.004,2.9),Shaper.METAL,BRASS)
	# 直接给原有两排座椅加软包坐面与靠背。中间大厅和旧柜台保持通行。
	for x: float in [-3.05,6.35]:
		for z: float in [.52,1.52,2.52]:
			Shapes.cushion(s,x-.45,.592,z-.46,x+.45,.67,z+.46,.035,Shaper.CLOTH,TEAL.lightened(.22),.012)
			var back_x := x+(.42 if x>0 else -.42)
			Shapes.cushion(s,back_x-.065,.68,z-.46,back_x+.065,1.15,z+.46,.032,Shaper.CLOTH,TEAL.lightened(.15),.008)
			box(s,Vector3(x,.672,z-.47),Vector3(.86,.008,.008),Shaper.PLAIN,TEAL.darkened(.15))
	# 靠右的一列排队柱，不侵入门口、窗口和 NPC 走动的中心通道。
	for z: float in [1.70,3.25]:
		s.tube(Vector3(4.12,0,z),Vector3(4.12,.045,z),.18,.18,18,Shaper.SATIN_STEEL,STEEL,true)
		s.tube(Vector3(4.12,.045,z),Vector3(4.12,.93,z),.026,.026,12,Shaper.SATIN_STEEL,STEEL)
		s.ell(Vector3(4.12,.96,z),Vector3(.065,.045,.065),10,6,Shaper.GLOSS,TEAL)
		s.col(3.94,0,z-.18,4.30,1.0,z+.18)
	box(s,Vector3(4.12,.83,2.475),Vector3(.025,.085,1.55),Shaper.CLOTH,TEAL)
	# 候客区实物：两盆绿植、墙上框画、资料架。
	Office.plant(s,Vector3(6.25,0,4.60),1.3,1)
	Office.plant(s,Vector3(-3.05,0,4.62),.95,2)
	for x: float in [-2.60,5.90]:
		box(s,Vector3(x,1.68,-4.22),Vector3(1.42,.80,.065),Shaper.VENEER,OAK.darkened(.2))
		box(s,Vector3(x,1.735,-4.18),Vector3(1.31,.69,.016),Shaper.PAINT,IVORY)
		for j in 5:
			box(s,Vector3(x,1.82+float(j)*.083,-4.165),Vector3(1.0-.06*float(j%3),.012,.006),Shaper.PLAIN,TEAL.lightened(.2))
	# 吊顶灯槽、发光带，光源由银行开闭状态控制；四个位置都避开已有顶灯。
	for z: float in [.26,3.50]:
		rounded(s,Vector3(1.65,3.32,z),Vector3(7.2,.08,.34),.018,Shaper.PAINT,IVORY)
		box(s,Vector3(1.65,3.306,z),Vector3(7.05,.018,.23),Shaper.PAINT,IVORY)
		for x: float in [-1.7,1.65,5.0]:
			s.tube(Vector3(x,3.31,z),Vector3(x,3.28,z),.09,.10,14,Shaper.SATIN_STEEL,BRASS,true)
	box(s,Vector3(1.65,2.58,-4.24),Vector3(5.4,.28,.07),Shaper.PAINT,TEAL)
	# 旧个人金融三个窗口同色系翻新，装饰覆面不改变原服务碰撞。
	for x: float in [-1.75,1.65,5.05]:
		box(s,Vector3(x,.12,-2.888),Vector3(2.18,.74,.017),Shaper.VENEER,OAK)
		box(s,Vector3(x,.23,-2.873),Vector3(2.02,.49,.016),Shaper.PAINT,TEAL)
		box(s,Vector3(x,.76,-2.873),Vector3(2.12,.035,.016),Shaper.SATIN_STEEL,BRASS)
		for j in 12:
			box(s,Vector3(x-.91+.166*float(j),.28,-2.861),Vector3(.013,.31,.011),Shaper.VENEER,OAK.darkened(.2))

static func ceiling_glow(s: Shaper) -> void:
	for z: float in [.26,3.50]:
		box(s,Vector3(1.65,3.301,z),Vector3(7.04,.005,.225),Shaper.GLOW,Color("fff0cf"))


## 游戏虚构钞票，不画真实钞面。每一张有纸边、抽象底纹和束带色。
static func note(s: Shaper,variant: int) -> void:
	var paper := PAPER.lerp(Color("d9c5b5"),float(variant%3)*.16)
	rounded(s,Vector3(0,0,0),Vector3(.285,.011,.128),.002,Shaper.PLAIN,paper)
	box(s,Vector3(0,.011,0),Vector3(.268,.001,.112),Shaper.PLAIN,paper.lightened(.10))
	for k: float in [-1.0,1.0]:
		box(s,Vector3(k*.117,.012,0),Vector3(.014,.001,.101),Shaper.PLAIN,TEAL.lightened(.35))
		for z: float in [-.042,.042]: box(s,Vector3(k*.064,.013,z),Vector3(.085,.001,.009),Shaper.PLAIN,paper.darkened(.17))
	box(s,Vector3(0,.013,0),Vector3(.038,.001,.126),Shaper.PLAIN,Color("dfccab"))

## 第三轮补齐墙面、入口导览与办公细节。装饰沿边布置，中央动线不改。
static func details(s: Shaper) -> void:
	# 两侧墙的木色腰线与消声格栅，避开靠背和玻璃门。
	for x: float in [-3.70,7.00]:
		var sign_ := 1 if x<0 else -1
		box(s,Vector3(x,.04,.65),Vector3(.055,.105,9.35),Shaper.SATIN_STEEL,INK)
		box(s,Vector3(x,.13,-.60),Vector3(.05,1.04,3.90),Shaper.VENEER,OAK.lightened(.10))
		box(s,Vector3(x+sign_*.037,1.16,-.60),Vector3(.035,.045,3.90),Shaper.SATIN_STEEL,BRASS)
		for j in 12:
			box(s,Vector3(x+sign_*.033,1.35,1.25+float(j)*.16),Vector3(.036,1.42,.055),Shaper.VENEER,OAK)
	# 背墙低反差装饰板和窗口号码，别覆盖原来可操作的柜台。
	for x: float in [-1.75,1.65,5.05]:
		rounded(s,Vector3(x,2.17,-4.20),Vector3(1.30,.28,.11),.022,Shaper.PAINT,TEAL)
		box(s,Vector3(x,2.18,-4.133),Vector3(1.07,.018,.019),Shaper.SATIN_STEEL,BRASS)
		# 原柜台侧面的业务夹、签字板与刷卡器，薄件不抢原碰撞空间。
		rounded(s,Vector3(x-.65,1.05,-3.25),Vector3(.32,.028,.24),.008,Shaper.GLOSS,INK)
		box(s,Vector3(x-.65,1.079,-3.25),Vector3(.28,.003,.205),Shaper.PLAIN,Color("efe8d8"))
		for j in 4: box(s,Vector3(x-.65,1.083,-3.32+float(j)*.044),Vector3(.19,.002,.006),Shaper.PLAIN,INK.lightened(.4))
		rounded(s,Vector3(x+.68,1.05,-3.21),Vector3(.16,.09,.19),.013,Shaper.GLOSS,INK)
		box(s,Vector3(x+.68,1.143,-3.25),Vector3(.11,.005,.075),Shaper.SCREEN,Color("375d5d"))
		for j in 3: box(s,Vector3(x+.68-.038+float(j)*.038,1.143,-3.16),Vector3(.024,.006,.029),Shaper.PAINT,IVORY)
	# 等号区落地导向牌，挨右侧排队柱，不占中央通道与客人的移动轨迹。
	rounded(s,Vector3(4.55,.05,4.26),Vector3(.62,.08,.37),.017,Shaper.SATIN_STEEL,INK)
	s.tube(Vector3(4.55,.12,4.26),Vector3(4.55,1.37,4.26),.035,.035,12,Shaper.SATIN_STEEL,STEEL)
	rounded(s,Vector3(4.55,1.23,4.26),Vector3(.88,.55,.08),.023,Shaper.PAINT,TEAL)
	box(s,Vector3(4.55,1.25,4.311),Vector3(.80,.50,.018),Shaper.SCREEN,INK)
	s.col(4.24,0,4.08,4.86,1.78,4.44)
	# 入口方向的地面箭头；用低于原门毯的线条清楚显示进门路线。
	for z: float in [2.05,3.07]:
		s.at(1.65,.026,z)
		s.push(Transform3D(Basis(Vector3.UP,-.72),Vector3(-.12,0,.06)))
		box(s,Vector3.ZERO,Vector3(.04,.003,.30),Shaper.SATIN_STEEL,BRASS)
		s.pop()
		s.push(Transform3D(Basis(Vector3.UP,.72),Vector3(.12,0,.06)))
		box(s,Vector3.ZERO,Vector3(.04,.003,.30),Shaper.SATIN_STEEL,BRASS)
		s.pop()
		s.pop()
	# 水牌钟与公示框，正对入户门上方。
	rounded(s,Vector3(1.65,2.94,-4.19),Vector3(2.2,.32,.10),.022,Shaper.GLOSS,INK)
	box(s,Vector3(1.65,2.97,-4.128),Vector3(2.06,.26,.016),Shaper.SCREEN,Color("1b353a"))
	# 顶部设备罩与短槽式射灯，实际局部光由岗位脚本管。
	s.tube(Vector3(0,3.32,.69),Vector3(0,3.23,.69),.11,.11,16,Shaper.PAINT,IVORY)
	s.tube(Vector3(0,3.23,.69),Vector3(0,3.20,.69),.093,.093,16,Shaper.SATIN_STEEL,BRASS,true)

static var _note_meshes := {}
static func note_mesh(variant: int) -> Mesh:
	var key := posmod(variant,3)
	if not _note_meshes.has(key):
		var shape := Shaper.quick()
		note(shape,key)
		_note_meshes[key] = shape.mesh()
	return _note_meshes[key]
