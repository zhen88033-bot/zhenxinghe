extends RefCounted
## O1—O4 的造型只负责视觉。沿用游戏已有实体、木纹、搪瓷、钢和布料着色器；
## 手工具、工位陈设按材质合批成单个网格，重复商铺复用缓存，不另加阻人的碰撞。
const Art := preload("res://脚本/沿街陈设.gd")
const INK := Color("263039")
const STEEL := Color("b8c1c6")
const ALU := Color("dde1df")
const WOOD := Color("a67d61")
const CREAM := Color("f4eee1")
const ROSE := Color("a96271")
const SAGE := Color("63887e")
const SKY := Color("648ea2")
const RED := Color("a93730")
const RUBBER := Color("303538")
const GOLD := Color("bfa16e")
static var meshes := {}
static var mats := {}

static func box(s: Shaper,at: Vector3,size: Vector3,mat: int,c: Color) -> void:
	var a := at-size/2
	var b := at+size/2
	s.box(a.x,a.y,a.z,b.x,b.y,b.z,mat,c)

static func part(parent: Node3D,at: Vector3,key: String,draw: Callable) -> MeshInstance3D:
	if not meshes.has(key):
		var s := Shaper.quick(817)
		draw.call(s)
		meshes[key] = s.mesh()
	var mi := MeshInstance3D.new()
	mi.name = key
	mi.mesh = meshes[key]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 55
	parent.add_child(mi)
	mi.position = at
	return mi

static func material(c: Color,rough := .6,metal := .0,emission := .0) -> StandardMaterial3D:
	var key := [c,rough,metal,emission]
	if mats.has(key): return mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if emission>0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emission
	mats[key] = m
	return m

static func bottle(s: Shaper,o: Vector3,c: Color) -> void:
	s.lathe(o,[[.037,0],[.044,.012],[.041,.11],[.023,.14],[.014,.155]],14,Shaper.GLOSS,c)
	s.tube(o+Vector3.UP*.145,o+Vector3.UP*.166,.018,.018,12,Shaper.PLAIN,INK,true)
	box(s,o+Vector3(0,.075,.043),Vector3(.047,.053,.002),Shaper.PLAIN,CREAM)
	box(s,o+Vector3(0,.081,.045),Vector3(.027,.005,.002),Shaper.PLAIN,c.darkened(.25))

static func dish(s: Shaper,c: Color) -> void:
	box(s,Vector3(0,.009,0),Vector3(.31,.018,.28),Shaper.SATIN_STEEL,c)
	for k in [-1,1]:
		box(s,Vector3(k*.145,.027,0),Vector3(.018,.032,.28),Shaper.SATIN_STEEL,c.lightened(.14))
		box(s,Vector3(0,.027,k*.131),Vector3(.30,.032,.018),Shaper.SATIN_STEEL,c.lightened(.14))

## 三把独立工具是实际拿起的东西，不把一整张桌子贴到玩家镜头前。
static func spray(parent: Node3D) -> MeshInstance3D:
	return part(parent,Vector3.ZERO,"润发喷壶",func(s):
		s.lathe(Vector3.ZERO,[[.032,0],[.046,.014],[.047,.086],[.037,.133],[.023,.148]],18,Shaper.GLOSS,SAGE)
		box(s,Vector3(0,.077,.047),Vector3(.049,.066,.002),Shaper.PLAIN,CREAM)
		box(s,Vector3(0,.093,.049),Vector3(.027,.008,.002),Shaper.PLAIN,SAGE.darkened(.2))
		s.tube(Vector3.UP*.146,Vector3.UP*.169,.022,.021,12,Shaper.PLAIN,INK,true)
		s.ell(Vector3(0,.18,.014),Vector3(.029,.025,.040),12,7,Shaper.GLOSS,INK)
		s.tube(Vector3(0,.181,.038),Vector3(0,.181,.078),.014,.010,12,Shaper.SATIN_STEEL,STEEL,true)
		s.path([Vector3(0,.17,.04),Vector3(0,.144,.056),Vector3(0,.122,.039)],.009,8,Shaper.GLOSS,ROSE)
	)
static func scissors(parent: Node3D) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	for k: float in [-1,1]:
		var blade := part(n,Vector3.ZERO,"理发剪刃"+str(k),func(s):
			# 剪刃对称刀口、弧形拇指圈、指托，开合围绕真实铰点。
			s.hexa([Vector3(.008,.032,-.009),Vector3(.105,.032,k*.017),Vector3(.096,.032,k*.025),Vector3(.004,.032,.009),
				Vector3(.008,.04,-.009),Vector3(.105,.038,k*.017),Vector3(.096,.038,k*.025),Vector3(.004,.04,.009)],Shaper.CHROME,STEEL)
			s.tube(Vector3(-.004,.036,0),Vector3(-.055,.036,k*.025),.009,.007,9,Shaper.SATIN_STEEL,STEEL,true)
			var ring := []
			for i in 21:
				var a := i*TAU/20
				ring.append(Vector3(-.079+.024*cos(a),.036,k*.031+.018*sin(a)))
			s.path(ring,.005,8,Shaper.CHROME,STEEL)
			s.path([Vector3(-.1,.036,k*.035),Vector3(-.116,.041,k*.041)],.003,7,Shaper.SATIN_STEEL,STEEL)
		)
		blade.rotation.y = k*.17
	part(n,Vector3.ZERO,"剪刀铰点",func(s): s.tube(Vector3(0,.029,0),Vector3(0,.046,0),.012,.012,12,Shaper.SATIN_STEEL,GOLD,true))
	return n
static func dryer(parent: Node3D) -> MeshInstance3D:
	return part(parent,Vector3.ZERO,"吹风机",func(s):
		s.ell(Vector3(.03,.09,0),Vector3(.068,.047,.043),18,9,Shaper.GLOSS,ROSE)
		s.tube(Vector3(-.012,.09,0),Vector3(-.119,.09,0),.041,.024,16,Shaper.GLOSS,ROSE,true)
		s.tube(Vector3(-.119,.09,0),Vector3(-.13,.09,0),.024,.023,16,Shaper.PLAIN,INK,true)
		for j in 6:
			var a := j*TAU/6
			s.tube(Vector3(-.131,.09+sin(a)*.014,cos(a)*.014),Vector3(-.137,.09+sin(a)*.014,cos(a)*.014),.0025,.0025,5,Shaper.SATIN_STEEL,STEEL,true)
		s.tube(Vector3(.045,.058,0),Vector3(.075,-.02,0),.024,.018,13,Shaper.GLOSS,ROSE,true)
		box(s,Vector3(.051,.035,.025),Vector3(.025,.02,.009),Shaper.PLAIN,INK)
		s.path([Vector3(.075,-.022,0),Vector3(.09,-.04,-.018),Vector3(.16,-.04,-.054)],.006,8,Shaper.PLAIN,INK)
	)
static func iron(parent: Node3D) -> MeshInstance3D:
	return part(parent,Vector3.ZERO,"蒸汽熨斗",func(s):
		s.hexa([Vector3(-.055,0,-.095),Vector3(.055,0,-.095),Vector3(.009,0,.106),Vector3(-.009,0,.106),
			Vector3(-.055,.014,-.095),Vector3(.055,.014,-.095),Vector3(.009,.014,.106),Vector3(-.009,.014,.106)],Shaper.CHROME,STEEL)
		s.hexa([Vector3(-.05,.014,-.088),Vector3(.05,.014,-.088),Vector3(.011,.014,.101),Vector3(-.011,.014,.101),
			Vector3(-.04,.063,-.07),Vector3(.04,.063,-.07),Vector3(.008,.041,.066),Vector3(-.008,.041,.066)],Shaper.GLOSS,SKY)
		s.path([Vector3(0,.055,-.063),Vector3(0,.124,-.061),Vector3(0,.13,.012),Vector3(0,.060,.048)],.014,12,Shaper.GLOSS,CREAM)
		s.tube(Vector3(0,.063,-.04),Vector3(0,.069,-.04),.018,.018,14,Shaper.SATIN_STEEL,STEEL,true)
		s.path([Vector3(0,.038,-.09),Vector3(.018,.02,-.125),Vector3(.08,.01,-.14)],.005,8,Shaper.PLAIN,INK)
		for i in 3: box(s,Vector3(-.03+.03*i,.007,-.044),Vector3(.006,.003,.009),Shaper.PLAIN,INK)
	)
static func garment(parent: Node3D,dirty: bool,variant := 0) -> MeshInstance3D:
	return part(parent,Vector3.ZERO,("待洗衣物" if dirty else "干净衣物")+str(variant),func(s):
		# 布料脊线、袖口、领口及缝边，同一工单的清洗前后保持款式和颜色。
		var cloth: Color=[Color("c5bbb2"),Color("8ca8a8"),Color("ac9aaa")][variant%3]
		for i in 7:
			var a := -.15+i*.044
			s.ell(Vector3(a,.027,.012),Vector3(.049,.027 if i%2 else .018,.14),12,5,Shaper.CLOTH,cloth.lightened(.04*sin(i*1.2)))
			if variant%3==1: s.path([Vector3(a,.051,-.1),Vector3(a,.057,.01),Vector3(a,.048,.12)],.0025,5,Shaper.CLOTH,cloth.lightened(.22))
		for k in [-1,1]:
			s.ell(Vector3(k*.13,.045,.085),Vector3(.065,.022,.09),12,6,Shaper.CLOTH,cloth.darkened(.06))
			box(s,Vector3(k*.15,.065,.12),Vector3(.098,.009,.018),Shaper.CLOTH,cloth.darkened(.16))
		s.path([Vector3(-.05,.056,-.1),Vector3(0,.067,-.075),Vector3(.05,.055,-.1)],.007,8,Shaper.CLOTH,CREAM)
		s.path([Vector3(-.13,.035,-.12),Vector3(-.12,.055,.02),Vector3(-.13,.045,.13)],.0026,5,Shaper.CLOTH,cloth.darkened(.12))
		for i in 3: s.tube(Vector3(0,.053,-.05+.06*i),Vector3(0,.061,-.05+.06*i),.006,.006,8,Shaper.GLOSS,INK,true)
		if dirty:
			for i in 8:
				var p := Vector3(-.05+s.rf()*.1,.052+s.rf()*.005,.01+s.rf()*.07)
				s.ell(p,Vector3(.013+s.rf()*.027,.003,.013+s.rf()*.028),12,4,Shaper.CLOTH,Color("92705a"))
	)
static func phone_body(parent: Node3D) -> MeshInstance3D:
	return part(parent,Vector3.ZERO,"手机机身及电路",func(s):
		box(s,Vector3(0,-.018,0),Vector3(.15,.017,.285),Shaper.SATIN_STEEL,Color("89969b"))
		box(s,Vector3(0,-.008,0),Vector3(.136,.008,.27),Shaper.PLAIN,Color("3d4b4e"))
		box(s,Vector3(0,.002,-.075),Vector3(.126,.012,.1),Shaper.SATIN_STEEL,STEEL)
		box(s,Vector3(0,.002,.043),Vector3(.118,.013,.132),Shaper.PLAIN,Color("305d4c"))
		for i in 4:
			box(s,Vector3((i%2-.5)*.052,.011,.015+(i/2)*.045),Vector3(.036,.008,.035),Shaper.PLAIN,INK)
		for i in 12:
			var x := (i-5.5)*.009
			box(s,Vector3(x,.011,.116),Vector3(.002,.002,.025),Shaper.SATIN_STEEL,GOLD)
		for i in 3: s.tube(Vector3(-.049+.049*i,.01,-.098),Vector3(-.049+.049*i,.017,-.098),.013,.013,14,Shaper.GLOSS,INK,true)
		for k in [-1,1]: box(s,Vector3(k*.073,.001,0),Vector3(.005,.03,.283),Shaper.CHROME,ALU)
		box(s,Vector3(.075,.008,-.049),Vector3(.009,.005,.025),Shaper.SATIN_STEEL,STEEL)
	)
static func screen(parent: Node3D,at: Vector3,broken := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = Vector3(.143,.010,.274)
	mi.mesh = m
	# 每个需动态通电的屏幕自己的材质，不能共用发光状态。
	mi.material_override = material(Color("263342"),.24,.12,.0).duplicate()
	mi.position = at
	parent.add_child(mi)
	if broken:
		part(mi,Vector3(0,.0056,0),"碎裂手机玻璃",func(s):
			var o := Vector3(-.035,0,-.07)
			for i in 9:
				var a := i*TAU/9
				var edge := Vector3(clampf(o.x+.16*cos(a),-.07,.07),0,clampf(o.z+.18*sin(a),-.134,.134))
				var p := o.lerp(edge,.42)+Vector3(s.rnd(-.01,.01),0,s.rnd(-.008,.008))
				s.path([o,p,edge],.0006,4,Shaper.PLAIN,Color("b7c1d0"))
				s.path([p,p.lerp(edge,.5)+Vector3(.01*cos(a+.7),0,.01*sin(a+.7))],.0004,4,Shaper.PLAIN,Color("95a2b1"))
		)
	return mi

static func jack_base(parent: Node3D) -> MeshInstance3D:
	return part(parent,Vector3.ZERO,"液压卧式千斤顶",func(s):
		box(s,Vector3(0,.065,0),Vector3(.58,.085,.29),Shaper.GLOSS,RED)
		for k in [-1,1]:
			box(s,Vector3(0,.132,k*.12),Vector3(.50,.08,.045),Shaper.GLOSS,RED)
			for x in [-.22,.22]: s.tube(Vector3(x,.05,k*.12),Vector3(x,.05,k*.195),.055,.055,16,Shaper.PLAIN,RUBBER,true,Shaper.SATIN_STEEL,STEEL)
		s.tube(Vector3(-.12,.13,0),Vector3(.14,.2,0),.049,.039,14,Shaper.SATIN_STEEL,STEEL,true)
	)
static func jack_arm(parent: Node3D) -> MeshInstance3D:
	return part(parent,Vector3.ZERO,"千斤顶摇杆",func(s):
		s.tube(Vector3.ZERO,Vector3(-.68,.10,0),.024,.022,12,Shaper.SATIN_STEEL,STEEL,true)
		s.tube(Vector3(-.45,.068,0),Vector3(-.68,.10,0),.033,.035,13,Shaper.PLAIN,INK,true)
	)
static func jack_lift(parent: Node3D) -> MeshInstance3D:
	return part(parent,Vector3.ZERO,"千斤顶举升臂",func(s):
		box(s,Vector3(.08,.06,0),Vector3(.34,.07,.11),Shaper.GLOSS,RED)
		s.tube(Vector3(.2,.08,0),Vector3(.2,.14,0),.075,.088,16,Shaper.SATIN_STEEL,STEEL,true)
	)
static func hub(parent: Node3D) -> MeshInstance3D:
	return part(parent,Vector3.ZERO,"拆胎轮毂",func(s):
		s.tube(Vector3(0,0,-.055),Vector3(0,0,.04),.142,.142,24,Shaper.SATIN_STEEL,STEEL,true)
		s.tube(Vector3(0,0,.04),Vector3(0,0,.065),.073,.073,18,Shaper.METAL,Color("6e6a60"),true)
		for i in 5:
			var a := i*TAU/5
			var p := Vector3(.052*cos(a),.052*sin(a),.065)
			s.tube(p,p+Vector3.BACK*.025,.013,.011,6,Shaper.SATIN_STEEL,ALU,true)
	)
static func torque(parent: Node3D) -> MeshInstance3D:
	return part(parent,Vector3.ZERO,"十字套筒扳手",func(s):
		for end in [Vector3(.24,0,0),Vector3(-.24,0,0),Vector3(0,.24,0),Vector3(0,-.24,0)]:
			s.tube(Vector3.ZERO,end,.014,.014,10,Shaper.SATIN_STEEL,STEEL,true)
			s.tube(end*.83,end,.022,.025,12,Shaper.CHROME,ALU,true)
	)
## 常设陈设：只贴现成的吧台、墙边和设备面，不占过道。每间至多两盏近距无阴影补光。
static func fixture(u) -> Node3D:
	var n := Node3D.new()
	n.name = "行业细节"
	u.add_child(n)
	var kind: int = u.kind
	var tint: Color = {9:ROSE,13:SAGE,11:SKY,3:Color("bf922e")}[kind]
	var desk: Vector3 = u.desk
	part(n,desk,"员工台面"+str(kind),func(s):
		box(s,Vector3(0,-.017,.02),Vector3(1.35,.025,.43),Shaper.WOOD if kind==9 else Shaper.SATIN_STEEL,WOOD if kind==9 else Color("737e80"))
		box(s,Vector3(0,.005,.218),Vector3(1.33,.009,.013),Shaper.CHROME,GOLD if kind==9 else STEEL)
		# 收银旁工牌底座与小票打印盒，柜台边缘不会挡站立点。
		box(s,Vector3(.66,.072,-.094),Vector3(.19,.145,.20),Shaper.GLOSS,Color("ece9df"))
		box(s,Vector3(.66,.119,.008),Vector3(.14,.012,.009),Shaper.PLAIN,INK)
		box(s,Vector3(.66,.093,.019),Vector3(.125,.07,.006),Shaper.PLAIN,CREAM)
		for i in 4: box(s,Vector3(.66,.073+.012*i,.023),Vector3(.086,.002,.003),Shaper.PLAIN,Color("9d9b92"))
	)
	if kind==3:
		part(n,Vector3(3.8,1.7,-4.78),"汽修墙板",func(s):
			box(s,Vector3.ZERO,Vector3(1.8,.92,.034),Shaper.METAL,Color("6e7677"))
			for ix in 12:
				for iy in 6: s.tube(Vector3((ix-5.5)*.123,(iy-2.5)*.13,.018),Vector3((ix-5.5)*.123,(iy-2.5)*.13,.021),.009,.009,7,Shaper.PLAIN,INK,true)
			for i in 5:
				var x := (i-2)*.29
				s.tube(Vector3(x,-.24,.045),Vector3(x,.16,.045),.016,.013,9,Shaper.SATIN_STEEL,STEEL,true)
				s.tube(Vector3(x,.16,.045),Vector3(x,.22,.045),.041,.038,14,Shaper.CHROME,STEEL,true)
			box(s,Vector3(0,.4,.04),Vector3(1.82,.07,.13),Shaper.GLOSS,Color("dcad49"))
		)
		part(n,Vector3(0,.013,1.3),"汽修工位黄线",func(s):
			for k in [-1,1]:
				box(s,Vector3(k*1.38,0,0),Vector3(.055,.009,4.87),Shaper.PLAIN,Color("d5aa4c"))
				for i in 4: box(s,Vector3(k*1.38,0,2.52+i*.18),Vector3(.12,.007,.065),Shaper.PLAIN,Color("d5aa4c"))
			box(s,Vector3(0,0,-2.45),Vector3(2.7,.007,.055),Shaper.PLAIN,Color("d5aa4c"))
		)
		part(n,desk+Vector3(0,-.42,.16),"汽修柜门和把手",func(s):
			for i in 3:
				box(s,Vector3(0,i*.18-.22,0),Vector3(1.25,.155,.035),Shaper.GLOSS,Color("48606d"))
				box(s,Vector3(0,i*.18-.19,.033),Vector3(.53,.025,.034),Shaper.CHROME,STEEL)
		)
	else:
		var b: Dictionary = u.shop.b
		var wall: Vector3 = Art.spot(b,true,2.10,1.57,.03)
		var inward := -signf(wall.x)
		part(n,wall,"服务行业说明"+str(kind)+str(inward),func(s):
			box(s,Vector3.ZERO,Vector3(.045,.53,.66),Shaper.WOOD if kind==9 else Shaper.SATIN_STEEL,WOOD if kind==9 else STEEL)
			box(s,Vector3(inward*.026,0,0),Vector3(.008,.47,.59),Shaper.PLAIN,CREAM)
			box(s,Vector3(inward*.034,.16,0),Vector3(.004,.096,.57),Shaper.PLAIN,tint)
			for i in 5: box(s,Vector3(inward*.035,.05-i*.067,0),Vector3(.002,.009,.44),Shaper.PLAIN,Color("c5c4b7"))
		)
		var sign: Label3D = u._text(n,{9:"工具消毒 · 洗剪吹",13:"分类洗涤 · 衣物登记",11:"静电防护 · 问题记录"}[kind],wall+Vector3(inward*.04,.15,0),.055,Color.WHITE,PI/2*inward)
		sign.visibility_range_end=12
		match kind:
			9:
				var p: Vector3 = Art.spot(b,true,-.85,.9,.31)
				part(n,p,"美发洗护用品",func(s):
					box(s,Vector3(0,.013,0),Vector3(.26,.025,.63),Shaper.WOOD,WOOD)
					for i in 5: bottle(s,Vector3(0,.027,(i-2)*.11),[CREAM,SAGE,ROSE,SKY,CREAM][i])
					for i in 3: box(s,Vector3(.05,.05,.19+i*.02),Vector3(.16,.07,.055),Shaper.CLOTH,CREAM.darkened(i*.06))
				)
			13:
				var p: Vector3 = Art.spot(b,true,0,.92,.38)
				part(n,p,"洗衣分拣篮",func(s):
					for j in [-1,1]:
						var o := Vector3(0,0,j*.33)
						box(s,o+Vector3.UP*.011,Vector3(.29,.02,.28),Shaper.SATIN_STEEL,STEEL)
						for k in [-1,1]:
							for i in 6:
								box(s,o+Vector3(k*.137,.075,(i-2.5)*.043),Vector3(.013,.13,.012),Shaper.PLAIN,CREAM)
							for i in 5: box(s,o+Vector3((i-2)*.055,.075,k*.136),Vector3(.013,.13,.012),Shaper.PLAIN,CREAM)
						box(s,o+Vector3.UP*.14,Vector3(.29,.018,.28),Shaper.PLAIN,SAGE if j>0 else SKY)
						for i in 3: box(s,o+Vector3.UP*(.02+i*.027),Vector3(.20,.026,.21),Shaper.CLOTH,Color("becece").darkened(i*.04))
				)
			11:
				# 后柜台真实维修区防静电垫，原来的展机、出入口仍能使用。
				part(n,desk+Vector3(0,.004,.03),"防静电维修站",func(s):
					box(s,Vector3(0,.012,0),Vector3(.48,.024,.45),Shaper.PLAIN,Color("41695e"))
					for i in 5: box(s,Vector3(-.19,.027,-.15+i*.052),Vector3(.07,.002,.025),Shaper.PLAIN,Color("6e9383"))
					box(s,Vector3(.20,.028,-.09),Vector3(.04,.006,.18),Shaper.SATIN_STEEL,STEEL)
					var p := Vector3(-.19,.03,.13)
					s.tube(p,p+Vector3.UP*.064,.037,.036,12,Shaper.GLOSS,INK,true)
					s.path([p+Vector3.UP*.06,p+Vector3(-.032,.32,-.05),p+Vector3(.11,.39,-.12)],.012,9,Shaper.SATIN_STEEL,STEEL)
					s.ell(p+Vector3(.11,.39,-.12),Vector3(.072,.025,.08),18,7,Shaper.GLOSS,CREAM)
					s.tube(p+Vector3(.11,.36,-.12),p+Vector3(.11,.365,-.12),.059,.059,18,Shaper.GLOW,CREAM,true)
				)
	var c: Color = {9:Color(1.0,.92,.81),13:Color(.88,.96,1.0),11:Color(.91,.97,1.0),3:Color(1.0,.94,.84)}[kind]
	var l := OmniLight3D.new()
	l.name = "岗位局部灯"
	l.light_color = c
	l.light_energy = .55 if kind!=3 else .95
	l.omni_range = 2.8 if kind!=3 else 4.2
	l.omni_attenuation=1.45
	l.shadow_enabled=false
	l.distance_fade_enabled=true
	l.distance_fade_begin=13.0
	l.distance_fade_length=5.0
	n.add_child(l)
	l.position = desk+Vector3(0,1.45,.3) if kind!=3 else Vector3(-.8,2.8,1.3)
	return n

# 第三轮：实体反馈的独立小部件。工作物件与静态陈设同一套缓存，不靠大量灯或粒子。
static func cape(parent: Node3D) -> MeshInstance3D:
	# 围布顺着坐着的顾客肩头、躯干和大腿垂下来。正前方为局部 -Z。
	return part(parent,Vector3.ZERO,"披肩理发围布",func(s):
		var rings := []
		for row in [[1.38,.09,.085,-.01],[1.27,.24,.16,-.05],[1.07,.29,.245,-.12],[.92,.32,.33,-.23],[.74,.29,.36,-.25]]:
			var ring := []
			for i in 25:
				var a := i*TAU/24
				ring.append(Vector3(cos(a)*row[1],row[0]+.024*sin(a*5),sin(a)*row[2]+row[3]))
			rings.append(ring)
		for j in rings.size()-1:
			for i in 24:
				var a: Vector3 = rings[j][i]
				var b: Vector3 = rings[j+1][i]
				var c: Vector3 = rings[j+1][i+1]
				var d: Vector3 = rings[j][i+1]
				var normal := (b-a).cross(d-a).normalized()
				s.quad(a,b,c,d,normal,Shaper.CLOTH,Color("d5d5d0").darkened(.10 if i%3==1 else 0.0))
		s.path(rings[0],.008,8,Shaper.CLOTH,Color("969a94"))
		s.path(rings[-1],.007,8,Shaper.CLOTH,Color("8f9391"))
	)
static func tufts(parent: Node3D,group: int) -> MeshInstance3D:
	return part(parent,Vector3.ZERO,"落发"+str(group),func(s):
		var rng := RandomNumberGenerator.new()
		rng.seed = 819+group
		for i in 10:
			var o := Vector3(rng.randf_range(-.27,.27),.008,rng.randf_range(-.22,.22))
			var l := rng.randf_range(.026,.066)
			var v := Vector3(cos(i*2.1),.18,sin(i*2.1))*l
			s.path([o,o+v*.55+Vector3.UP*.005,o+v],.0017,5,Shaper.CLOTH,Color("3e352e").lightened(i*.014))
	)
static func order_clip(parent: Node3D,at: Vector3,kind: int) -> MeshInstance3D:
	return part(parent,at,"工单夹"+str(kind),func(s):
		box(s,Vector3(0,.008,0),Vector3(.16,.016,.23),Shaper.WOOD,WOOD.darkened(.22))
		box(s,Vector3(0,.019,.003),Vector3(.144,.006,.205),Shaper.PLAIN,CREAM)
		box(s,Vector3(0,.025,-.085),Vector3(.08,.026,.032),Shaper.SATIN_STEEL,STEEL)
		for i in 5: box(s,Vector3(0,.023,-.045+i*.028),Vector3(.11,.002,.003),Shaper.PLAIN,Color("a9a9a2"))
		for i in 3:
			box(s,Vector3(-.054,.023,-.012+i*.027),Vector3(.014,.002,.014),Shaper.PLAIN,Color("e6e6dd"))
			box(s,Vector3(-.054,.025,-.012+i*.027),Vector3(.009,.003,.006),Shaper.PLAIN,Color("5a6e66"))
	)
static func garment_tag(parent: Node3D,i: int) -> MeshInstance3D:
	return part(parent,Vector3.ZERO,"衣物纸标"+str(i%4),func(s):
		box(s,Vector3.ZERO,Vector3(.048,.005,.073),Shaper.PLAIN,[CREAM,Color("a6c0b0"),Color("dfca95"),Color("c5b4a1")][i%4])
		for j in 8: box(s,Vector3((j-3.5)*.004,.004,.012),Vector3(.002 if j%3 else .003,.001,.022),Shaper.PLAIN,INK)
		s.path([Vector3(0,0,-.035),Vector3(0,.014,-.048),Vector3(.021,.012,-.052)],.0019,5,Shaper.CLOTH,Color("a0a49c"))
	)
static func folded_wrap(parent: Node3D) -> MeshInstance3D:
	return part(parent,Vector3.ZERO,"洗后封带和凭条",func(s):
		box(s,Vector3(0,.031,0),Vector3(.066,.014,.32),Shaper.PLAIN,CREAM)
		for z in [-.160,.160]: box(s,Vector3(0,.008,z),Vector3(.066,.04,.010),Shaper.PLAIN,CREAM)
		box(s,Vector3(.047,.032,.021),Vector3(.080,.007,.105),Shaper.PLAIN,Color("e1e9de"))
		for i in 5: box(s,Vector3(.047,.037,-.010+i*.015),Vector3(.052,.001,.003),Shaper.PLAIN,Color("95a49b"))
	)
static func bubbles(parent: Node3D) -> MeshInstance3D:
	var m := part(parent,Vector3.ZERO,"滚筒洗涤气泡",func(s):
		var rng := RandomNumberGenerator.new()
		rng.seed = 512
		for i in 23:
			var a := rng.randf()*TAU
			var r := sqrt(rng.randf())*.205
			var c := Vector3(cos(a)*r,sin(a)*r,.014)
			var radius := rng.randf_range(.006,.016)
			var ring := []
			for j in 11:
				var t := j*TAU/10
				ring.append(c+Vector3(radius*cos(t),radius*sin(t),0))
			s.path(ring,.0012,4,Shaper.PLAIN,Color("bcddeb"))
	)
	var mt := material(Color(.79,.92,.96,.58),.2,.0,.08).duplicate() as StandardMaterial3D
	mt.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.material_override=mt
	return m
static func wash_knob(parent: Node3D) -> MeshInstance3D:
	return part(parent,Vector3.ZERO,"洗涤程序旋钮",func(s):
		s.tube(Vector3.ZERO,Vector3(0,0,.024),.044,.041,24,Shaper.GLOSS,CREAM,true)
		s.tube(Vector3(0,0,.024),Vector3(0,0,.028),.026,.026,18,Shaper.SATIN_STEEL,STEEL,true)
		box(s,Vector3(0,.024,.030),Vector3(.007,.019,.004),Shaper.PLAIN,SAGE)
	)
static func screen_spare(parent: Node3D,i: int) -> MeshInstance3D:
	# 实际可以拿走的屏件，备件盒、标签保留原位。
	return part(parent,Vector3.ZERO,"独立屏件"+str(i),func(s):
		box(s,Vector3(0,.009,0),Vector3(.15,.018,.28),Shaper.GLOSS,Color("344353"))
		box(s,Vector3(0,.02,0),Vector3(.136,.004,.247),Shaper.GLOSS,[Color("31566f"),Color("644653"),Color("365d4d")][i])
		box(s,Vector3((i-1)*.04,.016,-.151),Vector3(.031,.008,.046),Shaper.SATIN_STEEL,GOLD)
		for j in 5: box(s,Vector3((i-1)*.04+(j-2)*.004,.022,-.168),Vector3(.002,.003,.015),Shaper.SATIN_STEEL,ALU)
	)
static func storage_tray(parent: Node3D) -> MeshInstance3D:
	return part(parent,Vector3.ZERO,"维修周转盒",func(s): dish(s,Color("68767e")))
static func suction(parent: Node3D) -> MeshInstance3D:
	return part(parent,Vector3.ZERO,"手机吸盘拆屏器",func(s):
		s.lathe(Vector3.ZERO,[[.032,0],[.031,.004],[.027,.01],[.018,.017],[.007,.021]],18,Shaper.PLAIN,RUBBER)
		s.tube(Vector3.UP*.018,Vector3.UP*.053,.006,.006,10,Shaper.CHROME,STEEL,true)
		var ring := []
		for i in 19:
			var a := i*TAU/18
			ring.append(Vector3(.02*cos(a),.062+.018*sin(a),0))
		s.path(ring,.0045,7,Shaper.GLOSS,SKY)
	)
static func screen_ui(parent: Node3D) -> MeshInstance3D:
	var m := part(parent,Vector3.ZERO,"手机测试彩屏图标",func(s):
		# 实际屏面上的像素化色块、信号格和底部电量，不浮在设备上方。
		for j in 3:
			for i in 3:
				var c: Color=[Color("72ada0"),Color("d4bd70"),Color("a5b6dd"),Color("e4b0a7"),Color("b5cee0"),Color("6d99b7"),Color("d2d4a1"),Color("b3afcb"),Color("8cc9cf")][j*3+i]
				box(s,Vector3((i-1)*.032,.001,-.061+j*.047),Vector3(.023,.002,.032),Shaper.PLAIN,c)
				box(s,Vector3((i-1)*.032,.003,-.061+j*.047),Vector3(.010,.001,.012),Shaper.PLAIN,c.lightened(.32))
		for i in 4: box(s,Vector3(-.047+i*.006,.001,-.122),Vector3(.004,.002,.003+i*.003),Shaper.PLAIN,CREAM)
		box(s,Vector3(.048,.001,-.122),Vector3(.023,.002,.009),Shaper.PLAIN,SAGE)
		box(s,Vector3(0,.001,.118),Vector3(.046,.002,.005),Shaper.PLAIN,CREAM)
		)
	# 图标自发光不受店内昏光影响，只有手机真的亮屏才显。
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material_override=mat
	return m
static func chock(parent: Node3D) -> MeshInstance3D:
	return part(parent,Vector3.ZERO,"车轮三角防滑楔",func(s):
		s.hexa([Vector3(-.15,0,-.12),Vector3(.15,0,-.12),Vector3(.15,0,.12),Vector3(-.15,0,.12),Vector3(-.15,.10,-.12),Vector3(.15,.10,-.12),Vector3(.15,.012,.12),Vector3(-.15,.012,.12)],Shaper.PLAIN,Color("a98942"))
		for i in 4: box(s,Vector3(0,.015+i*.021,.084-i*.05),Vector3(.27,.012,.02),Shaper.PLAIN,RUBBER)
	)
static func bolt(parent: Node3D) -> MeshInstance3D:
	return part(parent,Vector3.ZERO,"拆装轮螺帽",func(s):
		s.tube(Vector3(0,0,0),Vector3(0,.023,0),.011,.011,6,Shaper.CHROME,ALU,true)
		s.tube(Vector3(0,.024,0),Vector3(0,.025,0),.005,.005,10,Shaper.PLAIN,INK,true)
	)
static func old_tire_rack(parent: Node3D) -> MeshInstance3D:
	return part(parent,Vector3.ZERO,"旧轮胎周转架",func(s):
		for k in [-1,1]:
			box(s,Vector3(k*.27,.035,0),Vector3(.04,.07,.62),Shaper.SATIN_STEEL,STEEL)
			box(s,Vector3(k*.27,.26,.28),Vector3(.038,.5,.038),Shaper.GLOSS,RED)
			box(s,Vector3(k*.27,.16,-.20),Vector3(.038,.3,.038),Shaper.GLOSS,RED)
		box(s,Vector3(0,.09,-.20),Vector3(.56,.045,.045),Shaper.SATIN_STEEL,STEEL)
		box(s,Vector3(0,.34,.28),Vector3(.56,.045,.045),Shaper.SATIN_STEEL,STEEL)
	)
static func lamp_housing(parent: Node3D,at: Vector3,kind: int) -> MeshInstance3D:
	# 光源有实际灯罩和透光面，关闭营业灯时灯罩仍留在天花下。
	var l := 2.2 if kind==3 else .75
	part(parent,at,"员工灯具外壳"+str(kind),func(s):
		box(s,Vector3(0,.055,0),Vector3(l,.11,.135),Shaper.SATIN_STEEL,Color("b4b9b8"))
		for k in [-1,1]: box(s,Vector3(k*(l/2-.04),.14,0),Vector3(.065,.14,.065),Shaper.SATIN_STEEL,STEEL)
	)
	var lens := MeshInstance3D.new()
	lens.name="员工灯具透光面"
	var q := BoxMesh.new()
	q.size=Vector3(l-.05,.02,.108)
	lens.mesh=q
	lens.material_override=material(Color("ffffe5"),.36,.0,1.1).duplicate()
	lens.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(lens)
	lens.position=at+Vector3.DOWN*.006
	lens.visibility_range_end=28
	return lens
static func shelf_essentials(u) -> Node3D:
	var n := Node3D.new()
	n.name="工位前场耗材"
	u.add_child(n)
	if u.kind==3:
		var wall := Vector3(-3.9,1.3,-4.47)
		part(n,wall,"汽修油布工具搁架",func(s):
			box(s,Vector3(0,-.045,0),Vector3(1.22,.09,.42),Shaper.SATIN_STEEL,Color("809196"))
			for i in 3:
				var x := (i-1)*.34
				box(s,Vector3(x,.12,-.025),Vector3(.18,.235,.19),Shaper.GLOSS,[Color("53656d"),Color("9e7163"),Color("cead65")][i])
				s.tube(Vector3(x,.24,-.025),Vector3(x,.274,-.025),.039,.039,12,Shaper.PLAIN,INK,true)
				box(s,Vector3(x,.11,.075),Vector3(.122,.09,.003),Shaper.PLAIN,CREAM)
			box(s,Vector3(-.47,.04,.12),Vector3(.16,.08,.17),Shaper.CLOTH,Color("879c91"))
		)
	else:
		var b: Dictionary=u.shop.b
		var a:=Art.spot(b,true,-2.18,.91,.27)
		match u.kind:
			9:
				part(n,a,"毛巾与消毒抽屉",func(s):
					box(s,Vector3(0,.023,0),Vector3(.32,.046,.47),Shaper.WOOD,WOOD)
					for i in 4:
						var x := -.105+.07*i
						s.tube(Vector3(x,.066,-.15),Vector3(x,.066,.12),.034,.034,14,Shaper.CLOTH,CREAM.darkened(i*.045),true)
					box(s,Vector3(.07,.14,.14),Vector3(.13,.22,.18),Shaper.GLOSS,Color("86a79d"))
					s.tube(Vector3(.07,.245,.14),Vector3(.07,.275,.14),.023,.026,12,Shaper.GLOSS,CREAM,true)
					box(s,Vector3(.07,.14,.23),Vector3(.09,.075,.005),Shaper.PLAIN,CREAM)
				)
			13:
				part(n,a,"洗衣耗材与编号夹",func(s):
					bottle(s,Vector3(-.04,0,-.14),SAGE)
					for i in 3:
						box(s,Vector3(.023,.02+i*.026,.05),Vector3(.15,.026,.20),Shaper.PLAIN,CREAM.darkened(i*.035))
					for i in 5: box(s,Vector3(-.045+.008*i,.05,.18),Vector3(.008,.09,.037),Shaper.WOOD,WOOD)
				)
			11:
				part(n,a,"维修电子耗材盒",func(s):
					box(s,Vector3(0,.045,0),Vector3(.19,.09,.35),Shaper.SATIN_STEEL,SKY.darkened(.4))
					for i in 3:
						box(s,Vector3(0,.099,-.106+i*.106),Vector3(.17,.017,.092),Shaper.GLOSS,STEEL)
						for j in 6: s.tube(Vector3((j-2.5)*.021,.112,-.106+i*.106),Vector3((j-2.5)*.021,.118,-.106+i*.106),.006,.006,9,Shaper.CHROME,INK,true)
				)
	return n
