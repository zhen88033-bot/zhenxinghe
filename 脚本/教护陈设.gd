extends RefCounted
## 只做教学与体检工作角的实体陈设。沿用全城材质、原课堂/医院家具，不重建房间。
const Shapes := preload("res://工具/家居造型.gd")
const Parts := preload("res://脚本/楼房细部.gd")
const PAPER := Color("f7f3e9")
const METAL := Color("abb7b8")
const BLACK := Color("27373b")

static func locker(s: Shaper,at: Vector3,care: bool) -> void:
	s.at(at.x,at.y,at.z)
	var tint := Color("8baaa2") if care else Color("b39b76")
	var mat := Shaper.PAINT if care else Shaper.VENEER
	Shapes.soft_box(s,-.19,.055,-.32,.19,1.58,.32,.018,mat,tint.darkened(.08))
	s.col(-.19,0,-.32,.19,1.58,.32)
	s.box(-.174,.06,-.306,-.167,1.568,.306,Shaper.METAL,BLACK)
	for y: float in [.075,.818]:
		Shapes.soft_box(s,-.196,y,-.302,-.173,y+.718,.302,.009,mat,tint.lightened(.1))
		s.box(-.200,y+.645,-.23,-.196,y+.683,.23,Shaper.SATIN_STEEL,METAL)
		for i in 5: s.box(-.203,y+.651,-.21+i*.086,-.200,y+.674,-.16+i*.086,Shaper.PLAIN,BLACK)
		s.box(-.205,y+.49,-.06,-.199,y+.55,.11,Shaper.METAL,Color("d5dbd7"))
		s.box(-.209,y+.498,-.052,-.205,y+.54,.102,Shaper.PLAIN,PAPER)
		s.path([Vector3(-.202,y+.31,-.052),Vector3(-.226,y+.31,-.052),Vector3(-.226,y+.40,-.052),Vector3(-.202,y+.40,-.052)],.011,8,Shaper.CHROME,METAL)
		s.tube(Vector3(-.202,y+.275,.05),Vector3(-.208,y+.275,.05),.018,.018,12,Shaper.SATIN_STEEL,METAL,true)
		s.box(-.211,y+.271,.043,-.208,y+.279,.057,Shaper.PLAIN,BLACK)
	for x: float in [-.145,.145]:
		for z: float in [-.245,.245]: s.box(x-.035,0,z-.035,x+.035,.063,z+.035,Shaper.METAL,BLACK)
	s.pop()

static func stool(s: Shaper,at: Vector3,care: bool) -> void:
	s.at(at.x,at.y,at.z)
	Shapes.soft_box(s,-.24,.40,-.24,.24,.45,.24,.022,Shaper.CLOTH if care else Shaper.VENEER,Color("557e82") if care else Color("c49f70"))
	s.box(-.225,.375,-.225,.225,.406,.225,Shaper.PAINT,BLACK)
	s.col(-.24,.39,-.24,.24,.45,.24)
	for x: float in [-.18,.18]:
		for z: float in [-.18,.18]:
			var foot := Vector3(x*1.22,.03,z*1.22)
			s.tube(foot,Vector3(x,.39,z),.017,.017,10,Shaper.SATIN_STEEL,METAL)
			s.tube(foot-Vector3.UP*.022,foot+Vector3.UP*.012,.026,.026,10,Shaper.PLAIN,BLACK,true)
	for z: float in [-.18,.18]: s.tube(Vector3(-.205,.16,z),Vector3(.205,.16,z),.012,.012,8,Shaper.SATIN_STEEL,METAL)
	s.pop()

## 文具压在原讲台/课桌上，记录夹也可旋转悬挂；实体不扩大原互动占地。
static func notebook(s: Shaper,tint: Color,kind: String) -> void:
	var board := kind=="体检记录"
	var open := kind.begins_with("作业")
	Shapes.soft_box(s,-.118,0,-.151,.118,.017,.151,.005,Shaper.CLOTH if open else Shaper.PAINT,tint)
	if open:
		for page in [-1.0,1.0]:
			var left := -.106 if page<0 else .008
			var right := -.008 if page<0 else .106
			for y in 3: s.box(left,.017+y*.003,-.14,right,.019+y*.003,.14,Shaper.PLAIN,PAPER.darkened(.025*(2-y)))
			for i in 9: s.box(left+.009,.027,-.115+i*.026,right-.009,.0275,-.114+i*.026,Shaper.PLAIN,Color("b4c7d1"))
			s.box(left+.018,.027,-.13,left+.019,.028,.13,Shaper.PLAIN,Color("d6a19a"))
		s.box(-.006,.018,-.14,.006,.024,.14,Shaper.CLOTH,tint.darkened(.25))
		s.box(-.102,.028,-.137,-.025,.029,-.124,Shaper.PLAIN,Color("b9cab5"))
	else:
		s.box(-.104,.017,-.14,.104,.035,.141,Shaper.PLAIN,PAPER)
		for i in 6:
			s.box(-.106,.018+i*.002,-.139,-.104,.019+i*.002,.139,Shaper.PLAIN,Color("c5bfb1"))
			s.box(-.087,.035,-.085+i*.034,.087,.0356,-.083+i*.034,Shaper.PLAIN,Color("aebfbe"))
		s.box(-.085,.036,-.126,.085,.037,-.104,Shaper.PLAIN,tint.lightened(.2))
		if board:
			Shapes.soft_box(s,-.052,.036,-.146,.052,.051,-.112,.004,Shaper.SATIN_STEEL,METAL)
			s.tube(Vector3(-.028,.052,-.133),Vector3(.028,.052,-.133),.006,.006,8,Shaper.CHROME,METAL)
		else:
			for i in 5: s.path([Vector3(-.108,.003,-.119+i*.056),Vector3(-.125,.018,-.119+i*.056),Vector3(-.108,.038,-.119+i*.056)],.003,6,Shaper.SATIN_STEEL,METAL)

static func pen(s: Shaper,c: Color) -> void:
	s.tube(Vector3(0,0,-.057),Vector3(0,0,.045),.007,.007,10,Shaper.GLOSS,c,true)
	s.tube(Vector3(0,0,.045),Vector3(0,0,.065),.007,.0015,8,Shaper.SATIN_STEEL,METAL,true)
	s.box(-.005,.004,-.051,.005,.010,-.010,Shaper.CHROME,METAL)

static func chalk(s: Shaper) -> void:
	s.tube(Vector3(0,0,-.033),Vector3(0,0,.033),.007,.007,10,Shaper.PLAIN,PAPER,true)

static func panel(s: Shaper,at: Vector3,yaw: float,w: float,h: float,tint: Color) -> void:
	s.at(at.x,at.y,at.z,yaw)
	Shapes.soft_box(s,-w/2,-h/2,0,w/2,h/2,.035,.010,Shaper.SATIN_STEEL,METAL)
	s.box(-w/2+.025,-h/2+.025,.035,w/2-.025,h/2-.025,.039,Shaper.PLAIN,tint)
	for x: float in [-w/2+.015,w/2-.015]:
		for y: float in [-h/2+.015,h/2-.015]: s.tube(Vector3(x,y,.035),Vector3(x,y,.040),.006,.006,8,Shaper.CHROME,METAL,true)
	s.pop()

static func classroom(s: Shaper) -> void:
	# 讲台现有桌面靠后放笔筒、备课本、铝底台灯；不会挡住备课互动。
	s.box(-3.89,1.051,-6.19,-3.58,1.058,-5.95,Shaper.CLOTH,Color("63858b"))
	s.box(-3.87,1.058,-6.17,-3.60,1.091,-5.97,Shaper.PLAIN,PAPER)
	s.box(-3.87,1.090,-6.17,-3.60,1.096,-5.97,Shaper.CLOTH,Color("729298"))
	s.tube(Vector3(-3.46,1.051,-6.01),Vector3(-3.46,1.18,-6.01),.058,.064,16,Shaper.METAL,Color("81928d"),false)
	for i in 5:
		var theta:=i*TAU/5
		var p:=Vector3(-3.46+cos(theta)*.031,1.07,-6.01+sin(theta)*.031)
		s.tube(p,p+Vector3(cos(theta)*.021,.145+float(i%2)*.025,sin(theta)*.015),.004,.004,8,Shaper.GLOSS,[Color("a94d45"),BLACK,Color("b48a4f")][i%3],true)
	s.tube(Vector3(-3.82,1.055,-6.31),Vector3(-3.82,1.071,-6.31),.085,.08,16,Shaper.GLOSS,BLACK,true)
	s.path([Vector3(-3.82,1.071,-6.31),Vector3(-3.82,1.39,-6.31),Vector3(-3.63,1.48,-6.31)],.013,8,Shaper.SATIN_STEEL,METAL)
	Shapes.soft_box(s,-3.77,1.44,-6.39,-3.47,1.50,-6.24,.018,Shaper.GLOSS,Color("b0c4bb"))
	Parts.lit(s,-3.75,1.438,-6.37,-3.49,1.444,-6.26,Color("fff0cc"),.8)
	s.box(-4.76,.925,-4.25,-4.68,.963,-4.07,Shaper.CLOTH,Color("644e3c")) # 黑板擦
	for i in 4: s.tube(Vector3(-4.74+i*.015,.929,-4.07),Vector3(-4.74+i*.015,.929,-4.00),.007,.007,8,Shaper.PLAIN,[PAPER,Color("e3bd65"),PAPER,Color("a5c8d5")][i],true)
	# 课室后门墙面的小课程表，纸面本身有行列与彩色页签。
	panel(s,Vector3(1.55,1.72,-.118),PI,.84,.92,Color("f4ead4"))
	s.at(1.55,1.72,-.16,PI)
	for i in 5:
		s.box(-.36,-.30+i*.13,.0,.36,-.297+i*.13,.001,Shaper.PLAIN,Color("9dbaad"))
		s.box(-.36+i*.144,-.30,0,-.357+i*.144,.35,.001,Shaper.PLAIN,Color("9dbaad"))
		s.box(-.36+i*.144,.29,.002,-.232+i*.144,.35,.003,Shaper.PLAIN,[Color("e3b977"),Color("99b5c1"),Color("a6c6a2"),Color("ddbe93"),Color("aac3cf")][i])
	s.pop()

static func trolley(s: Shaper,at: Vector3) -> void:
	s.at(at.x,at.y,at.z)
	Shapes.soft_box(s,-.24,.772,-.24,.24,.825,.24,.018,Shaper.GLOSS,Color("eef1ec"))
	s.col(-.24,.78,-.24,.24,.82,.24)
	Shapes.soft_box(s,-.22,.28,-.21,.22,.315,.21,.014,Shaper.GLOSS,Color("dde7e3"))
	for x: float in [-.18,.18]:
		for z: float in [-.18,.18]:
			s.tube(Vector3(x,.095,z),Vector3(x,.78,z),.013,.013,10,Shaper.CHROME,METAL)
			s.tube(Vector3(x,.034,z),Vector3(x,.093,z),.025,.022,10,Shaper.SATIN_STEEL,METAL,true)
			s.ell(Vector3(x,.038,z),Vector3(.030,.040,.022),10,6,Shaper.GLOSS,BLACK)
	for z: float in [-.224,.224]: s.box(-.21,.822,z-.011,.21,.849,z+.011,Shaper.GLOSS,Color("e8eeea"))
	for x: float in [-.224,.224]: s.box(x-.011,.822,-.21,x+.011,.849,.21,Shaper.GLOSS,Color("e8eeea"))
	for i in 3: Shapes.soft_box(s,-.185+i*.115,.315,-.16,-.08+i*.115,.395,.06,.009,Shaper.PAINT,[Color("dae6e1"),Color("d4bca1"),Color("abc7c0")][i])
	for i in 2: s.box(-.185+i*.12,.338,.061,-.092+i*.12,.374,.062,Shaper.PLAIN,PAPER)
	s.pop()

static func thermometer(s: Shaper) -> void:
	Shapes.soft_box(s,-.033,0,-.12,.033,.041,.115,.012,Shaper.GLOSS,Color("e7eff0"))
	Shapes.soft_box(s,-.028,.015,-.117,.028,.036,-.084,.007,Shaper.GLOSS,Color("90b6bb"))
	s.box(-.027,.032,-.063,.027,.044,.044,Shaper.GLOSS,Color("5d7370"))
	s.box(-.023,.043,-.057,.023,.045,.036,Shaper.SCREEN,Color("aac9b0"))
	s.tube(Vector3(0,.037,.072),Vector3(0,.044,.072),.012,.012,14,Shaper.GLOSS,Color("73a8b2"),true)
	s.box(-.027,.017,-.121,.027,.026,-.119,Shaper.PLAIN,BLACK)

static func pressure(s: Shaper) -> void:
	Shapes.soft_box(s,-.115,0,-.09,.115,.126,.09,.022,Shaper.GLOSS,Color("e0e7e6"))
	s.box(-.099,.111,-.065,.099,.129,.036,Shaper.GLOSS,Color("4d6561"))
	s.box(-.09,.127,-.058,.09,.130,.030,Shaper.SCREEN,Color("b4cdbb"))
	for p in [-.053,.0,.053]: s.tube(Vector3(p,.118,.063),Vector3(p,.129,.063),.016,.016,14,Shaper.GLOSS,Color("789eaa") if p==0.0 else Color("c5d4d4"),true)
	s.tube(Vector3(.113,.045,.060),Vector3(.138,.045,.060),.014,.014,10,Shaper.GLOSS,BLACK,true)
# 收纳的袖带独立成模型，测量中切换到患者身旁的实体，不重复出现。
static func rolled_cuff(s: Shaper) -> void:
	s.path([Vector3(.138,.045,.060),Vector3(.152,.022,.103),Vector3(.053,.026,.139),Vector3(-.035,.05,.151)],.006,8,Shaper.GLOSS,BLACK)
	for radius in [.049,.055]:
		s.tube(Vector3(-.047,.062,.149),Vector3(.052,.062,.149),radius,radius,20,Shaper.CLOTH,Color("526e8c").lightened(.06 if radius>.05 else -.1),false)
	s.box(-.036,.107,.12,.038,.114,.172,Shaper.CLOTH,Color("40576b"))
	s.box(-.029,.114,.129,.03,.115,.159,Shaper.PLAIN,Color("a8bbc5"))

# 只是游戏角色的外观附件，沿角色上臂模型变换，不代表真实操作指导。
static func arm_cuff(s: Shaper) -> void:
	for radius in [.077,.083]: s.tube(Vector3(0,-.067,0),Vector3(0,.067,0),radius,radius,24,Shaper.CLOTH,Color("526d8b"),false)
	s.tube(Vector3(0,-.067,0),Vector3(0,-.057,0),.084,.084,24,Shaper.CLOTH,Color("3e536a"),false)
	s.tube(Vector3(0,.057,0),Vector3(0,.067,0),.084,.084,24,Shaper.CLOTH,Color("3e536a"),false)
	s.box(-.033,-.037,.081,.033,.042,.086,Shaper.CLOTH,Color("7295a5"))
	s.box(-.026,-.030,.085,.026,.034,.087,Shaper.PLAIN,Color("d8e3e4"))
	s.tube(Vector3(.078,.028,0),Vector3(.094,.028,0),.010,.010,12,Shaper.GLOSS,BLACK,true)

static func hose(s: Shaper) -> void:
	s.tube(Vector3(0,-.5,0),Vector3(0,.5,0),.005,.005,10,Shaper.GLOSS,BLACK,false)

static func signal_dot(s: Shaper,c: Color) -> void:
	Parts.lit(s,-.006,-.002,-.006,.006,.004,.006,c,1.2)


static func clinic(s: Shaper) -> void:
	# 墙面收纳板和备用记录卡；挂墙而非落地挤占狭窄过道。
	panel(s,Vector3(2.78,1.95,-6.15),-PI/2,2.02,.44,Color("e2efea"))
	s.at(-2.80,1.53,-4.72,PI/2)
	s.box(-.20,-.38,0,.20,.30,.035,Shaper.SATIN_STEEL,METAL)
	s.box(-.175,-.355,.035,.175,.276,.042,Shaper.PLAIN,Color("8eb0ad"))
	s.box(-.20,-.38,.0,.20,-.33,.072,Shaper.SATIN_STEEL,METAL)
	s.box(-.15,.175,.042,.15,.255,.046,Shaper.PLAIN,Color("e4ece5"))
	s.pop()
	# 水盆边已有镜子，增补小瓶和架。暖白壁灯只照工作角。
	s.box(-2.82,1.11,-1.95,-2.72,1.14,-1.69,Shaper.SATIN_STEEL,METAL)
	Shapes.bottle(s,-2.76,1.14,-1.78,.034,.125,Color("dce9e1"),Color("7aa7a4"),Color("81b6b5"))
	s.box(-2.91,2.39,-3.78,-2.80,2.48,-3.17,Shaper.SATIN_STEEL,METAL)
	Shapes.soft_box(s,-2.82,2.39,-3.80,-2.65,2.48,-3.15,.025,Shaper.GLOSS,Color("d1ddda"))
	Parts.lit(s,-2.80,2.385,-3.78,-2.66,2.391,-3.17,Color("f3fff7"),1.2)

static func stream(s: Shaper) -> void:
	for i in 3:
		var a:=Vector3((i-1)*.009,0,.004*i)
		s.tube(a,a-Vector3.UP*.16,.0025,.003,6,Shaper.GLOSS,Color("a9d5e0"),false)

## 真实教学用具只摆墙面和现成家具内，不向教室活动过道增加碰撞。
static func school_life(s: Shaper,desks: Array[Vector3]) -> void:
	for i in desks.size():
		var p:=desks[i]
		var tint:Color=[Color("526f9b"),Color("87966f"),Color("9a5968"),Color("5b8792")][i%4]
		# 约 28×37cm 的小学生书包，放在原课桌斗下、椅背前的占地内。
		s.at(p.x-.10,.065,p.z)
		Shapes.soft_box(s,-.13,0,-.14,.13,.38,.14,.024,Shaper.CLOTH,tint)
		Shapes.soft_box(s,-.143,.04,-.123,-.128,.26,.123,.007,Shaper.CLOTH,tint.darkened(.11))
		s.tube(Vector3(-.132,.263,-.109),Vector3(-.132,.263,.109),.004,.004,7,Shaper.SATIN_STEEL,METAL)
		for z: float in [-.060,.060]:
			s.path([Vector3(.125,.06,z),Vector3(.137,.17,z),Vector3(.128,.34,z)],.012,6,Shaper.CLOTH,tint.darkened(.18))
		s.path([Vector3(-.035,.38,-.035),Vector3(-.035,.425,-.035),Vector3(.035,.425,.035),Vector3(.035,.38,.035)],.009,6,Shaper.CLOTH,tint.darkened(.2))
		s.box(-.144,.13,-.065,-.141,.18,.065,Shaper.CLOTH,tint.lightened(.14))
		s.pop()
	# 认识几何图形的小挂板与真正立体木制教具；贴墙不占讲台和门洞。
	panel(s,Vector3(-4.83,2.05,-9.37),PI/2,1.04,.72,Color("e6eddf"))
	s.at(-4.782,2.05,-9.37,PI/2)
	s.box(-.43,-.22,.002,-.10,.08,.013,Shaper.WOOD,Color("c0aa67"))
	s.path([Vector3(.02,-.22,.012),Vector3(.36,-.22,.012),Vector3(.36,.06,.012),Vector3(.02,-.22,.012)],.012,8,Shaper.PAINT,Color("8faa89"))
	s.tube(Vector3(-.22,.175,.005),Vector3(-.22,.175,.019),.092,.092,24,Shaper.PAINT,Color("94becb"),true)
	s.box(-.42,-.30,.010,.42,-.26,.033,Shaper.VENEER,Color("c6a776"))
	for i in 16: s.box(-.40+i*.051,-.282,.033,-.398+i*.051,-.265,.035,Shaper.PLAIN,Color("805d44"))
	s.pop()

static func answer_card(s: Shaper,medical: bool) -> void:
	var w:=.16 if medical else .10
	var h:=.12 if medical else .085
	Shapes.soft_box(s,-w,0,-h,w,.012,h,.004,Shaper.CLOTH if not medical else Shaper.PAINT,Color("7798a4") if medical else Color("bca579"))
	s.box(-w+.008,.012,-h+.008,w-.008,.016,h-.008,Shaper.PLAIN,PAPER)
	s.box(-w+.01,.016,-h+.01,w-.01,.017,-h+.03,Shaper.PLAIN,Color("8db1ad") if medical else Color("e4c98f"))
	for y in 3: s.box(-w+.012,.016,-h+.045+y*.023,w-.012,.017,-h+.046+y*.023,Shaper.PLAIN,Color("d6ddcf"))

static func page(s: Shaper) -> void:
	# 纸页铰链在书脊，纸面真实围绕铰链旋转。
	s.box(0,0,-.137,.105,.002,.137,Shaper.PLAIN,PAPER)
	for i in 8: s.box(.011,.002,-.115+i*.028,.095,.003,-.114+i*.028,Shaper.PLAIN,Color("b6c7cd"))

static func correction_stroke(s: Shaper) -> void:
	s.path([Vector3(0,0,0),Vector3(.029,0,.019),Vector3(.098,0,-.044)],.0022,6,Shaper.PLAIN,Color("a9433f"))

static func hygiene_corner(s: Shaper) -> void:
	# 洗手盆旁现有挂镜下方的用品收纳带，留开原陪诊椅。
	s.box(-2.87,1.59,-3.38,-2.67,1.625,-2.86,Shaper.SATIN_STEEL,METAL)
	for z: float in [-3.32,-2.92]:
		s.box(-2.90,1.53,z-.025,-2.87,1.65,z+.025,Shaper.SATIN_STEEL,METAL)
	Shapes.soft_box(s,-2.835,1.625,-3.33,-2.68,1.775,-3.09,.012,Shaper.PAINT,Color("d7e6de"))
	s.box(-2.68,1.65,-3.31,-2.675,1.715,-3.11,Shaper.PLAIN,Color("84a9a2"))
	s.box(-2.675,1.663,-3.29,-2.672,1.702,-3.13,Shaper.PLAIN,PAPER)
	Shapes.soft_box(s,-2.835,1.625,-3.06,-2.69,1.78,-2.89,.009,Shaper.PAINT,Color("ded6b8"))
	for k in 3: s.box(-2.82,1.765+k*.004,-3.04,-2.70,1.767+k*.004,-2.91,Shaper.PLAIN,PAPER)
	# 记录审核架在右墙竖向利用空间，原体检桌、过道、门洞不变。
	panel(s,Vector3(2.80,1.28,-6.07),-PI/2,1.64,.37,Color("dce5e1"))
	s.at(2.753,1.28,-6.07,-PI/2)
	for x: float in [-.49,0,.49]:
		Shapes.soft_box(s,x-.19,-.14,0,x+.19,.14,.025,.009,Shaper.GLOSS,Color("b3c6c3"))
		s.box(x-.18,-.14,.025,x+.18,-.10,.045,Shaper.SATIN_STEEL,METAL)
	s.pop()
	panel(s,Vector3(2.80,2.11,-2.04),-PI/2,.92,.42,Color("dfeae3"))

# 本地程序生成原始纸面贴图：细纤维、纸色和淡印刷线；两套纹理全场共享、有 Mipmap。
# 不为每张小卡片重复分配图片，也不使用外部素材。
static var _paper_textures := {}
static var _paper_mats := {}
static func paper_surface(parent: Node3D,at: Vector3,extent: Vector2,tilt: Vector3,ruled: bool) -> MeshInstance3D:
	if not _paper_textures.has(ruled):
		var image:=Image.create_empty(128,128,false,Image.FORMAT_RGBA8)
		var rng:=RandomNumberGenerator.new()
		rng.seed=52017
		for y in 128:
			for x in 128:
				var fiber:=rng.randf_range(-.025,.022)+.008*sin((x+y*.14)*1.5)
				var c:=Color(.96+fiber,.94+fiber,.89+fiber)
				if ruled and y>25 and (y%20==0 or y%20==1): c=c.lerp(Color("afc6c9"),.38 if y%20==0 else .15)
				image.set_pixel(x,y,c)
		image.generate_mipmaps()
		_paper_textures[ruled]=ImageTexture.create_from_image(image)
		var mat:=StandardMaterial3D.new()
		mat.albedo_texture=_paper_textures[ruled]
		mat.roughness=.88
		mat.metallic=0.0
		mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_paper_mats[ruled]=mat
	var mesh:=PlaneMesh.new()
	mesh.size=extent
	mesh.material=_paper_mats[ruled]
	var part:=MeshInstance3D.new()
	part.name="共享纸面贴图"
	part.mesh=mesh
	part.position=at
	part.rotation=tilt
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part
