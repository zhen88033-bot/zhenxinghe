extends RefCounted
const Shape := preload("res://工具/家居造型.gd")
const Office := preload("res://脚本/写字楼陈设.gd")
const TEAL := Color("2c6570")
const INK := Color("30414a")
const IVORY := Color("e9e5dc")
const OAK := Color("a77c52")
const STEEL := Color("899a9e")
const GOLD := Color("d8b769")
const RED := Color("bd5949")

static func box(s: Shaper, at: Vector3, size: Vector3, mat: int, c: Color, solid := false) -> void:
	var a := at-size*.5
	var b := at+size*.5
	if solid: s.solid_box(a.x,a.y,a.z,b.x,b.y,b.z,mat,c)
	else: s.box(a.x,a.y,a.z,b.x,b.y,b.z,mat,c)

static func booth(s: Shaper,tint: Color) -> void:
	s.solid_box(-2.2,0,-1.9,2.2,2.65,-1.75,Shaper.PAINT,IVORY)
	for x: float in [-2.15,2.15]:
		box(s,Vector3(x,1.32,-1.25),Vector3(.12,2.65,1.1),Shaper.VENEER,OAK,true)
		box(s,Vector3(x,1.32,.45),Vector3(.10,2.65,.12),Shaper.SATIN_STEEL,STEEL,true)
		s.glass(Vector3(x,.85,-.69),Vector3(x,.85,.39),Vector3(x,2.45,.39),Vector3(x,2.45,-.69),Vector3.RIGHT)
	box(s,Vector3(0,2.72,-.57),Vector3(4.6,.18,2.77),Shaper.PAINT,tint,true)
	box(s,Vector3(0,2.37,.82),Vector3(4.55,.48,.12),Shaper.PAINT,tint)
	box(s,Vector3(0,2.15,.88),Vector3(4.48,.03,.06),Shaper.GLOW,IVORY)
	box(s,Vector3(-.65,.4,-.15),Vector3(1.52,.8,.72),Shaper.VENEER,OAK,true)
	box(s,Vector3(-.65,.825,-.15),Vector3(1.61,.07,.78),Shaper.QUARTZ,IVORY)
	box(s,Vector3(-.65,.55,.225),Vector3(1.4,.30,.029),Shaper.PAINT,tint)
	box(s,Vector3(-.65,.885,-.47),Vector3(.47,.15,.1),Shaper.SCREEN,INK)
	s.box(1.35,0,-1.62,2.02,1.93,-.79,Shaper.PAINT,tint)
	s.col(1.35,0,-1.62,2.02,1.93,-.79)
	box(s,Vector3(1.88,1.10,-.765),Vector3(.035,.21,.045),Shaper.SATIN_STEEL,GOLD)
	for j in 5: box(s,Vector3(1.69,1.60+float(j)*.045,-.765),Vector3(.41,.015,.016),Shaper.PLAIN,INK)
	box(s,Vector3(0,2.53,-.45),Vector3(2.8,.045,.18),Shaper.GLOW,IVORY)

## 真实可步入小套间，开口朝 -Z，靠窗桌椅、床、厨台与玄关，中央通行。
static func suite(s: Shaper,o: Vector3,tint: Color,furnished: bool) -> void:
	s.at(o.x,o.y,o.z)
	box(s,Vector3(0,.02,0),Vector3(6.4,.12,6.2),Shaper.BOARD,OAK,true)
	box(s,Vector3(0,2.82,0),Vector3(6.6,.20,6.4),Shaper.PAINT,tint,true)
	for x: float in [-3.12,3.12]: box(s,Vector3(x,1.43,0),Vector3(.16,2.76,6.2),Shaper.PAINT,IVORY,true)
	s.wall_x(-3.2,3.2,3.03,.15,.08,2.75,[[-1.35,1.35,.85,2.33]],Shaper.PAINT,IVORY)
	s.glass(Vector3(-1.35,.85,2.98),Vector3(1.35,.85,2.98),Vector3(1.35,2.33,2.98),Vector3(-1.35,2.33,2.98),Vector3.FORWARD)
	s.col(-1.35,.85,2.95,1.35,2.33,3.07)
	for x: float in [-1.35,0,1.35]: box(s,Vector3(x,1.58,2.98),Vector3(.06,1.48,.10),Shaper.SATIN_STEEL,STEEL)
	s.wall_x(-3.2,3.2,-3.03,.15,.08,2.75,[[-.78,.78,.08,2.22]],Shaper.PAINT,IVORY)
	box(s,Vector3(0,2.52,-3.14),Vector3(2.9,.34,.09),Shaper.PAINT,tint)
	# 两边家具离中轴1.1m；不把看房路线做成屏幕。
	box(s,Vector3(-2.18,.30,1.25),Vector3(1.48,.44,2.4),Shaper.VENEER,OAK,true)
	Shape.cushion(s,-2.90,.51,.13,-1.46,.68,2.36,.06,Shaper.CLOTH,Color("e0ddd4"),.025)
	box(s,Vector3(-2.18,.86,2.44),Vector3(1.49,.58,.12),Shaper.BOARD,OAK)
	Shape.cushion(s,-2.78,.68,1.81,-1.58,.83,2.30,.055,Shaper.CLOTH,Color("b0bcb6"),.03)
	box(s,Vector3(2.30,.43,1.54),Vector3(1.22,.75,2.03),Shaper.VENEER,OAK,true)
	box(s,Vector3(2.30,.83,1.54),Vector3(1.30,.07,2.10),Shaper.QUARTZ,IVORY)
	box(s,Vector3(2.30,.884,1.45),Vector3(.74,.045,.63),Shaper.SATIN_STEEL,STEEL)
	s.path([Vector3(2.5,.88,1.90),Vector3(2.5,1.18,1.90),Vector3(2.28,1.18,1.90),Vector3(2.28,1.1,1.90)],.022,8,Shaper.CHROME,STEEL)
	box(s,Vector3(-2.14,.38,-1.50),Vector3(1.42,.75,.66),Shaper.VENEER,OAK,true)
	box(s,Vector3(-2.14,.78,-1.50),Vector3(1.5,.07,.70),Shaper.QUARTZ,IVORY)
	if furnished:
		Office.chair(s,-.95,-1.5,-PI/2,TEAL)
		Office.plant(s,Vector3(2.6,.11,-2.4),1.05,1)
		box(s,Vector3(1.75,.09,-1.12),Vector3(2.3,.025,1.9),Shaper.RUG,Color("a6afaa"))
	box(s,Vector3(0,2.68,0),Vector3(1.25,.08,.24),Shaper.GLOW,IVORY)
	s.pop()

static func sand(s: Shaper) -> void:
	box(s,Vector3(0,.40,3.7),Vector3(2.2,.8,1.55),Shaper.VENEER,OAK,true)
	box(s,Vector3(0,.84,3.7),Vector3(2.30,.08,1.67),Shaper.QUARTZ,IVORY)
	box(s,Vector3(0,.897,3.70),Vector3(2.18,.035,1.53),Shaper.LAWN,Color("72945a"))
	for x: float in [-.68,0,.68]:
		box(s,Vector3(x,1.08,3.51),Vector3(.47,.33,.74),Shaper.PAINT,IVORY)
		for i in 4: box(s,Vector3(x,1.04+float(i)*.065,3.89),Vector3(.32,.025,.016),Shaper.GLOSS,TEAL)
	box(s,Vector3(0,.929,4.18),Vector3(2.13,.018,.17),Shaper.SLAB,STEEL)

static func signpost(s: Shaper,p: Vector3,tint: Color) -> void:
	s.tube(p,p+Vector3.UP*.09,.23,.23,12,Shaper.METAL,STEEL,true)
	s.tube(p+Vector3.UP*.09,p+Vector3.UP*1.57,.036,.036,10,Shaper.METAL,STEEL)
	box(s,p+Vector3(0,1.55,0),Vector3(.82,.39,.09),Shaper.PAINT,tint)
	s.col(p.x-.19,p.y,p.z-.19,p.x+.19,p.y+1.68,p.z+.19)

## 车辆只作一般民用停放外观。不给出押运方式、流程或防护细节。
static func van(s: Shaper,p: Vector3,tint: Color, cargo: bool) -> void:
	s.at(p.x,p.y,p.z)
	Shape.soft_box(s,-.88,.35,-1.95,.88,1.1,1.94,.07,Shaper.CAR_PAINT,tint)
	Shape.soft_box(s,-.83,1.0,-1.78,.83,1.88,1.28 if cargo else .82,.06,Shaper.CAR_PAINT,tint)
	box(s,Vector3(0,1.435,1.28 if cargo else .82),Vector3(1.43,.49,.045),Shaper.GLOSS,Color("365764"))
	for side: float in [-1.0,1.0]:
		box(s,Vector3(side*.846,1.46,.58),Vector3(.035,.48,.71),Shaper.GLOSS,Color("365764"))
		box(s,Vector3(side*.897,1.0,.15),Vector3(.04,.06,.17),Shaper.SATIN_STEEL,STEEL)
		for z: float in [-1.21,1.15]:
			s.tube(Vector3(side*.86,.36,z),Vector3(side*.96,.36,z),.34,.34,20,Shaper.GLOSS,INK,true)
			s.tube(Vector3(side*.969,.36,z),Vector3(side*.982,.36,z),.19,.19,16,Shaper.SATIN_STEEL,STEEL,true)
		box(s,Vector3(side*.62,.82,1.95),Vector3(.34,.16,.04),Shaper.GLOSS,IVORY)
		box(s,Vector3(side*.72,.84,-1.97),Vector3(.16,.18,.04),Shaper.GLOSS,RED)
	box(s,Vector3(0,.47,1.95),Vector3(1.73,.15,.12),Shaper.PAINT,INK)
	box(s,Vector3(0,.80,1.95),Vector3(.80,.29,.05),Shaper.PLAIN,INK)
	for i in 3: box(s,Vector3(0,.71+i*.088,1.98),Vector3(.73,.016,.02),Shaper.SATIN_STEEL,STEEL)
	for d: float in [-1,1]:
		box(s,Vector3(d*.905,1.28,.85),Vector3(.20,.14,.09),Shaper.GLOSS,INK)
		box(s,Vector3(d*.844,1.46,-.72),Vector3(.036,.48,1.39),Shaper.GLOSS,STEEL if cargo else Color("365764"))
		box(s,Vector3(d*.884,.9,-.65),Vector3(.02,.055,2.47),Shaper.SATIN_STEEL,STEEL)
		for z: float in [-1.21,1.15]:
			var hub := Vector3(d*.96,.36,z)
			s.tube(hub,hub+Vector3.RIGHT*d*.035,.106,.087,12,Shaper.METAL,INK,true)
	s.col(-.89,0,-1.96,.89,1.89,1.96)
	s.pop()

static func rack(s: Shaper,p: Vector3) -> void:
	box(s,p+Vector3(0,.04,0),Vector3(1.7,.06,.81),Shaper.SATIN_STEEL,STEEL)
	for x: float in [-.62,.62]:
		s.path([p+Vector3(x,.07,-.32),p+Vector3(x,.58,-.21),p+Vector3(x,.58,.21),p+Vector3(x,.07,.32)],.035,8,Shaper.SATIN_STEEL,STEEL)
