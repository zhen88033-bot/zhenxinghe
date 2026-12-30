extends RefCounted
## 医院楼上各种屋子里的家什：诊室、病房、重症、手术室、CT、检验、输液、药房、康复、餐厅……只管画。
## 一间屋子的坐标：门在 z=0 那面墙上，屋子往 -Z 伸 d 米，左右各半个 w，地面 y=.08（跟 医院陈设.gd 一样）。
## 画的时候顺手把能坐、能躺、有人站着、能动手的地方记进 m（都是这间屋子的坐标），由 医院楼层.gd 摆人、接互动。
const Art := preload("res://脚本/医院陈设.gd")
const Parts := preload("res://脚本/楼房细部.gd")
const F := .08
const WHITE := Art.WHITE
const GREEN := Art.GREEN
const BLUE := Art.BLUE
const RED := Art.RED
const MINT := Art.MINT
const ALU := Art.ALU
const DARK := Art.DARK
const OAK := Art.OAK
const STEEL := Color("aeb6b9")
const SHEET := Color("f6f6f1")

## 这间屋子朝走廊的一面怎么开：门（自动滑门）、敞（整面敞开）、窗（一排窗口柜台，下头不能走）
const FRONT := {"护士站":"敞","候诊":"敞","大厅":"敞","采血":"敞","药房":"敞","小卖部":"敞","餐厅":"敞","新生儿":"窗","输液":"敞","测量":"敞"}
## 晚上没人的屋子
const DAYTIME := ["诊室","口腔","眼科","中医","超声","测量","采血","康复","示教","办公","内镜","餐厅","小卖部"]

static func blank() -> Dictionary: return {lie=[],sit=[],staff=[],use=[],screen=[],move=[],lamp=[]}

static func draw(kind: String,s: Shaper,w: float,d: float,h: float,c: Color,k: int,m: Dictionary) -> void:
	match kind:
		"诊室": clinic(s,w,d,h,c,k,m)
		"病房": ward(s,w,d,h,c,k,m)
		"单间": suite(s,w,d,h,c,k,m)
		"重症": intensive(s,w,d,h,c,k,m)
		"手术": theatre(s,w,d,h,c,k,m)
		"CT": scanner(s,w,d,h,c,k,m)
		"DR": xray(s,w,d,h,c,k,m)
		"检验": lab(s,w,d,h,c,k,m)
		"采血": blood(s,w,d,h,c,k,m)
		"超声": echo(s,w,d,h,c,k,m)
		"口腔": dental(s,w,d,h,c,k,m)
		"眼科": eyes(s,w,d,h,c,k,m)
		"中医": herbal(s,w,d,h,c,k,m)
		"输液": infusion(s,w,d,h,c,k,m)
		"药房": pharmacy(s,w,d,h,c,k,m)
		"办公": office(s,w,d,h,c,k,m)
		"示教": seminar(s,w,d,h,c,k,m)
		"新生儿": nursery(s,w,d,h,c,k,m)
		"康复": rehab(s,w,d,h,c,k,m)
		"餐厅": canteen(s,w,d,h,c,k,m)
		"小卖部": kiosk(s,w,d,h,c,k,m)
		"测量": measure(s,w,d,h,c,k,m)
		"内镜": scope(s,w,d,h,c,k,m)
		"护士站": station(s,w,d,h,c,k,m)
		"候诊": waiting(s,w,d,h,c,k,m)
		"大厅": hall(s,w,d,h,c,k,m)
		"卫生间": toilet(s,w,d,h,c,k,m)
		"值班": bunk(s,w,d,h,c,k,m)
		_: store(s,w,d,h,c,k,m)

# ───────── 公用的小件 ─────────
## 床：头朝 yaw 那边（0 朝 -Z）。x、z 是床的正中
static func bed(s: Shaper,x: float,z: float,yaw: float,c: Color,m: Dictionary,quilt := true) -> void:
	s.at(x,0,z,yaw)
	Art.bed(s,0,0,c,quilt)
	s.pop()
	m.lie.append([Vector3(x,.9,z),yaw])

## 贴在墙上的设备带。屋子的坐标里墙在 at 处、床头朝 yaw
static func headwall(s: Shaper,at: Vector2,yaw: float) -> void:
	s.at(at.x,0,at.y,yaw)
	s.at(0,0,9.87)
	Art.bedhead(s,0)
	s.pop()
	s.pop()

## 隔帘：从 a 到 b 一条吊轨，帘子收在 a 那头 gather 米
static func curtain(s: Shaper,a: Vector2,b: Vector2,h: float,c: Color,gather := .9) -> void:
	var l := a.distance_to(b)
	var u := (b-a)/l
	s.push(Transform3D(Basis(Vector3(u.x,0,u.y),Vector3.UP,Vector3(-u.y,0,u.x)),Vector3(a.x,0,a.y)))
	var top := h-.32
	s.box(0,top,-.015,l,top+.035,.015,Shaper.GLOSS,ALU)
	for x: float in [.05,l/2,l-.05]: s.tube(Vector3(x,top+.03,0),Vector3(x,h+F,0),.007,.007,5,Shaper.CHROME,ALU)
	var n := 22
	var last := Vector3.ZERO
	for i in range(1,n+1):
		var p := Vector3(gather*i/n,0,sin(i*1.35)*.055)
		var w := Vector3(-(p.z-last.z),0,p.x-last.x).normalized()
		for q in [[.35,top-.42,c],[top-.42,top,Color("f4f6f2")]]:
			for side: float in [1.0,-1.0]: s.quad(last+Vector3.UP*q[0],p+Vector3.UP*q[0],p+Vector3.UP*q[1],last+Vector3.UP*q[1],w*side,Shaper.CLOTH,q[2])
		last = p
	s.pop()

static func pale(c: Color) -> Color: return c.lerp(Color("eef4f1"),.62)

## 床头柜：抽屉、水杯、保温壶或者一束花
static func locker(s: Shaper,x: float,z: float,k: int) -> void:
	s.solid_box(x-.22,F+.06,z-.22,x+.22,.78,z+.22,Shaper.GLOSS,Color("e9e8e0"))
	s.box(x-.24,.78,z-.24,x+.24,.81,z+.24,Shaper.VENEER,OAK)
	for i in 2: s.box(x+.22,.3+i*.24,z-.08,x+.235,.32+i*.24,z+.08,Shaper.CHROME,ALU)
	if k%3==0:
		s.lathe(Vector3(x,.81,z),[[.05,0],[.06,.1],[.035,.17],[.045,.2]],12,Shaper.GLOSS,Color("8fb9c0"))
		for i in 7: s.ell(Vector3(x+cos(i*.9)*.07,1.12+.04*(i%3),z+sin(i*.9)*.07),Vector3.ONE*.035,8,5,Shaper.CLOTH,[Color("e88aa0"),Color("f0c96a"),Color("f3efe6")][i%3])
		for i in 7: s.tube(Vector3(x,.98,z),Vector3(x+cos(i*.9)*.06,1.1,z+sin(i*.9)*.06),.004,.004,4,Shaper.PLAIN,Color("4f7d42"))
	elif k%3==1:
		s.tube(Vector3(x-.05,.81,z),Vector3(x-.05,1.09,z),.06,.055,16,Shaper.GLOSS,Color("b5533c"),true)
		s.tube(Vector3(x-.05,1.09,z),Vector3(x-.05,1.14,z),.04,.035,12,Shaper.GLOSS,DARK,true)
		s.tube(Vector3(x+.11,.81,z+.06),Vector3(x+.11,.9,z+.06),.033,.038,12,Shaper.GLOSS,WHITE,true)
	else:
		for i in 3: s.ell(Vector3(x-.08+i*.08,.86,z+.02*(i%2)),Vector3.ONE*.045,12,8,Shaper.GLOSS,[Color("e08a3a"),Color("c8433a"),Color("e08a3a")][i])
		s.box(x-.15,.81,z-.17,x+.05,.835,z-.05,Shaper.PAINT,Color("35608a"))

static func chair(s: Shaper,x: float,z: float,yaw: float,c: Color,m: Dictionary = {}) -> void:   # 人朝 yaw 看，0 是 -Z
	s.at(x,F,z,yaw)
	s.col(-.24,0,-.24,.24,.45,.24)
	s.box(-.23,.4,-.24,.23,.46,.22,Shaper.CLOTH,c)
	s.box(-.23,.55,.22,.23,.88,.27,Shaper.CLOTH,c)
	for a: float in [-.2,.2]:
		s.tube(Vector3(a,0,-.2),Vector3(a,.4,-.2),.013,.013,6,Shaper.CHROME,ALU)
		s.path([Vector3(a,0,.24),Vector3(a,.4,.23),Vector3(a,.86,.28)],.013,6,Shaper.CHROME,ALU)
	s.pop()
	if m: m.sit.append([Vector3(x,F,z),yaw])

static func swivel(s: Shaper,x: float,z: float,yaw: float) -> void:
	s.at(x,0,z,yaw)
	s.tube(Vector3(0,.42,0),Vector3(0,.5,0),.23,.22,16,Shaper.CLOTH,Color("394a55"),true)
	s.tube(Vector3(0,.16,0),Vector3(0,.42,0),.025,.025,8,Shaper.CHROME,ALU)
	for k in 5: s.tube(Vector3(0,.18,0),Vector3(cos(k*TAU/5)*.25,.12,sin(k*TAU/5)*.25),.016,.012,5,Shaper.GLOSS,DARK)
	s.box(-.2,.62,.2,.2,1.08,.26,Shaper.CLOTH,Color("394a55"))
	s.box(-.03,.44,.25,.03,.7,.27,Shaper.GLOSS,DARK)
	s.pop()

## 一排连椅，n 座，人朝 yaw 看
static func bench(s: Shaper,x: float,z: float,yaw: float,n: int,c: Color,m: Dictionary) -> void:
	s.at(x,0,z,yaw)
	var half := n*.31
	s.box(-half,.34,-.02,half,.4,.06,Shaper.CHROME,ALU)
	for k: float in [-half+.3,half-.3]:
		s.box(k-.025,.12,0,k+.025,.36,.04,Shaper.CHROME,ALU)
		s.box(k-.03,F,-.27,k+.03,.12,.3,Shaper.CHROME,ALU)
	for i in n:
		var a := (i-(n-1)/2.0)*.62
		s.box(a-.28,.46,-.24,a+.28,.485,.2,Shaper.GLOSS,Color("b9c6cb"))
		s.box(a-.24,.485,-.2,a+.24,.51,.16,Shaper.CLOTH,c)
		s.hexa([Vector3(a-.28,.5,.2),Vector3(a+.28,.5,.2),Vector3(a+.28,.5,.225),Vector3(a-.28,.5,.225),Vector3(a-.28,.95,.31),Vector3(a+.28,.95,.31),Vector3(a+.28,.95,.335),Vector3(a-.28,.95,.335)],Shaper.GLOSS,Color("b9c6cb"))
		s.hexa([Vector3(a-.23,.6,.205),Vector3(a+.23,.6,.205),Vector3(a+.23,.6,.23),Vector3(a-.23,.6,.23),Vector3(a-.23,.9,.275),Vector3(a+.23,.9,.275),Vector3(a+.23,.9,.3),Vector3(a-.23,.9,.3)],Shaper.CLOTH,c)
		m.sit.append([Vector3(x,F,z)+Basis(Vector3.UP,yaw)*Vector3(a,0,0),yaw])
	for i in n+1: s.path([Vector3((i-n/2.0)*.62,.4,.03),Vector3((i-n/2.0)*.62,.7,.12),Vector3((i-n/2.0)*.62,.7,-.16)],.013,6,Shaper.CHROME,ALU)
	s.col(-half,F,-.24,half,.5,.3)
	s.col(-half,.5,.22,half,.95,.34)
	s.pop()

static func basin(s: Shaper,x: float,z: float,yaw: float,m: Dictionary) -> void:   # 贴墙的洗手池，人朝 yaw 站着洗
	yaw += PI
	s.at(x,0,z,yaw)
	s.col(-.3,F,-.42,.3,.9,0)
	s.box(-.3,.62,-.42,.3,.84,0,Shaper.GLOSS,Color("f4f4ef"))
	s.box(-.24,.842,-.36,.24,.846,-.08,Shaper.GLOSS,Color("cfd8d9"))
	s.box(-.1,F,-.3,.1,.62,-.08,Shaper.GLOSS,Color("ecece6"))
	s.path([Vector3(0,.84,-.03),Vector3(0,1.06,-.03),Vector3(0,1.08,-.18),Vector3(0,1.0,-.2)],.013,8,Shaper.CHROME,ALU)
	s.box(-.33,1.22,-.015,.33,1.98,0,Shaper.GLOSS,Color("8d989b"))
	s.box(-.3,1.25,-.022,.3,1.95,-.015,Shaper.CHROME,Color("e6f0f2"))
	s.box(.36,1.12,-.12,.54,1.42,0,Shaper.GLOSS,WHITE)
	s.tube(Vector3(.45,F,-.2),Vector3(.45,.5,-.2),.13,.15,14,Shaper.GLOSS,Color("7b868a"),false)
	s.pop()
	m.use.append([Vector3(x,.75,z)+Basis(Vector3.UP,yaw)*Vector3(0,0,-.2),Vector3(.6,.5,.5),"洗手","洗手"])

static func screen(s: Shaper,x: float,y: float,z: float,w: float,h: float,k: float,c := Color("a9d4dc")) -> void:
	s.box(x-w/2,y,z-.02,x+w/2,y+h,z+.02,Shaper.GLOSS,DARK)
	Parts.lit(s,x-w/2+.012,y+.012,minf(z+k*.02,z+k*.022),x+w/2-.012,y+h-.012,maxf(z+k*.02,z+k*.022),c,.8,Shaper.SCREEN)

static func counter(s: Shaper,x0: float,x1: float,z: float,c: Color,m: Dictionary,staff := "",n := 1,glass := 0.0) -> void:   # 正面朝 +Z 的长台
	s.solid_box(x0,.18,z-.05,x1,1.0,z+.3,Shaper.GLOSS,Color("eef0eb"))
	s.col(x0,F,z-.35,x1,1.05,z+.36)
	s.box(x0+.04,F,z-.02,x1-.04,.18,z+.24,Shaper.GLOSS,DARK)
	s.box(x0+.02,.42,z+.3,x1-.02,.88,z+.312,Shaper.VENEER,OAK)
	s.box(x0+.02,.42,z+.312,x1-.02,.46,z+.32,Shaper.GLOSS,c)
	Parts.lit(s,x0+.02,.2,z+.3,x1-.02,.225,z+.31,c.lerp(Color.WHITE,.4),1.3)
	s.box(x0-.04,1.0,z-.04,x1+.04,1.05,z+.36,Shaper.QUARTZ,WHITE)
	s.box(x0,.74,z-.5,x1,.77,z-.04,Shaper.VENEER,OAK)
	for i in n:
		var x := lerpf(x0,x1,(i+.5)/n)
		Art.monitor(s,x-.4,.77,z-.18,-1)
		Art.keyboard(s,x-.4,.77,z-.36)
		if staff: m.staff.append([Vector3(x+.12,F,z-.8),PI,staff])
		if glass>0:   # 隔着玻璃的窗口
			var a := lerpf(x0,x1,float(i)/n)+.03
			var b := lerpf(x0,x1,(i+1.0)/n)-.03
			for q in [[a,x-.2,1.05],[x+.2,b,1.05],[x-.2,x+.2,1.35]]:
				for side: float in [1.0,-1.0]: s.glass(Vector3(q[0],q[2],z+.14),Vector3(q[1],q[2],z+.14),Vector3(q[1],glass,z+.14),Vector3(q[0],glass,z+.14),Vector3(0,0,side))
			s.box(a-.03,1.05,z+.11,a,glass,z+.17,Shaper.CHROME,ALU)
			Parts.lit(s,x-.32,glass+.04,z+.12,x+.32,glass+.26,z+.17,Color("d9562e"),.7,Shaper.SCREEN)
			s.box(a,glass,z+.1,b,glass+.04,z+.18,Shaper.CHROME,ALU)

static func plant(s: Shaper,x: float,z: float,h := 1.3) -> void: Art.plant(s,x,z,h)

static func shelf(s: Shaper,x0: float,x1: float,z: float,h: float,k: int) -> void:   # 靠 -Z 墙的货架，朝 +Z
	s.col(x0,F,z,x1,h,z+.42)
	s.box(x0,F,z,x1,h,z+.03,Shaper.GLOSS,Color("e6ebe8"))
	var n := maxi(1,roundi((x1-x0)/.95))
	for i in n+1:
		var x := lerpf(x0+.015,x1-.015,float(i)/n)
		s.box(x-.015,F,z,x+.015,h,z+.42,Shaper.GLOSS,WHITE)
	var rows := floori((h-.2)/.42)
	for r in rows:
		var y := .16+r*.42
		s.box(x0,y-.025,z+.03,x1,y,z+.42,Shaper.GLOSS,WHITE)
		for i in n: Art._boxes(s,lerpf(x0,x1,float(i)/n)+.06,lerpf(x0,x1,(i+1.0)/n)-.04,y,z+.2,.32,r*9+i+k)
	s.box(x0,h,z,x1,h+.05,z+.44,Shaper.GLOSS,GREEN)

# ───────── 看门诊 ─────────
static func clinic(s: Shaper,w: float,d: float,h: float,c: Color,k: int,m: Dictionary) -> void:
	var l := -w/2
	var x := w/2-1.35
	var z := -maxf(d-2.0,1.9)
	Art.desk(s,x,z,c)
	swivel(s,x+.3,z-.95,PI)
	m.staff.append([Vector3(x+.3,F,z-.88),PI,"医生"])
	Art.stool(s,x-.35,z+.95,c)
	m.sit.append([Vector3(x-.35,F,z+.95),0.0])
	m.use.append([Vector3(x,F,z),Vector3(2.3,1.6,1.0),"","就诊"])
	bed(s,l+.72,-d+1.28,0,c,m,false)
	s.box(l+.14,.842,-d+1.2,l+1.3,.848,-d+2.3,Shaper.PLAIN,Color("cfe3ea"))   # 一次性床单
	if d>4.5: curtain(s,Vector2(l+1.55,-d+.1),Vector2(l+1.55,-d+2.9),h,pale(c),.9)
	basin(s,l+.02,-1.0 if d<4.5 else -1.4,PI/2,m)
	if d>5:
		chair(s,l+.35,-2.6,-PI/2,c.lerp(Color("8a9a9c"),.35),m)
		chair(s,l+.35,-3.2,-PI/2,c.lerp(Color("8a9a9c"),.35),m)
		Art.cabinet(s,w/2-1.2,w/2-.05,-d+.03,c)
		Art._scale(s,w/2-.4,-1.9)
	Art.poster(s,l,-min_z(d),1,k,1.4,.8,1.05)
	if k%3==1: Art.plant(s,l+.35,-d+3.0 if d>5 else -2.0,1.1)

static func min_z(d: float) -> float: return minf(d*.52,4.3)

static func dental(s: Shaper,w: float,d: float,h: float,c: Color,k: int,m: Dictionary) -> void:
	var n := maxi(1,floori((d-1.2)/3.2))
	for i in n:
		var z := -d+1.7+i*3.1
		var x := -.2
		s.at(x,0,z)   # 牙椅，头朝 -Z
		s.col(-.36,F,-.95,.36,.75,.95)
		s.tube(Vector3(0,F,.1),Vector3(0,.42,.1),.3,.2,20,Shaper.GLOSS,WHITE,true)
		s.box(-.27,.42,-.1,.27,.56,.95,Shaper.CLOTH,c)
		s.hexa([Vector3(-.27,.44,-.1),Vector3(.27,.44,-.1),Vector3(.24,.7,-.85),Vector3(-.24,.7,-.85),Vector3(-.27,.58,-.06),Vector3(.27,.58,-.06),Vector3(.24,.84,-.83),Vector3(-.24,.84,-.83)],Shaper.CLOTH,c)
		s.ell(Vector3(0,.88,-.98),Vector3(.13,.06,.1),12,6,Shaper.CLOTH,c.darkened(.1))
		s.path([Vector3(-.5,F,-.5),Vector3(-.5,1.9,-.5),Vector3(-.1,2.05,-.45),Vector3(.05,1.85,-.45)],.025,8,Shaper.GLOSS,WHITE)
		s.box(-.1,1.74,-.56,.2,1.84,-.36,Shaper.GLOSS,WHITE)
		Parts.lit(s,-.06,1.73,-.52,.16,1.74,-.4,Color("fff6e0"),2.6)
		s.box(.45,.95,-.5,.85,1.0,.0,Shaper.CHROME,ALU)   # 器械盘
		s.path([Vector3(.65,.97,-.25),Vector3(.75,.6,.1),Vector3(.3,.3,.3)],.02,6,Shaper.GLOSS,WHITE)
		for j in 4: s.tube(Vector3(.5+j*.09,1.0,-.1),Vector3(.5+j*.09,1.02,-.4),.008,.005,6,Shaper.CHROME,ALU,true)
		s.tube(Vector3(-.62,F,-.1),Vector3(-.62,.85,-.1),.09,.09,14,Shaper.GLOSS,WHITE)
		s.lathe(Vector3(-.62,.85,-.1),[[.08,0],[.14,.05],[.13,.05],[.05,.01]],16,Shaper.GLOSS,WHITE)
		s.pop()
		m.lie.append([Vector3(x,.7,z),0.0])
		screen(s,x+.75,1.3,z-.75,.42,.28,1)
		Art.stool(s,x-.75,z-1.0,c)
		if i==0: m.staff.append([Vector3(x-.8,F,z-.55),-PI/2,"医生"])
	Art.cabinet(s,w/2-1.4,w/2-.05,-d+.03,c)
	basin(s,-w/2+.02,-1.2,PI/2,m)
	Art.poster(s,w/2,-2.2,-1,0,1.4,.9,1.2)

static func eyes(s: Shaper,w: float,d: float,h: float,c: Color,k: int,m: Dictionary) -> void:
	s.push(Transform3D(Basis.IDENTITY,Vector3(0,0,-d+9.88)))
	Art._chart(s,.3)
	s.pop()
	s.box(-.2,F,-d+3.9,.8,F+.004,-d+3.98,Shaper.PLAIN,Color("e0b23c"))   # 站这条线后头看
	m.use.append([Vector3(.3,1.1,-d+.1),Vector3(1.0,1.2,.5),"看视力表","视力"])
	var x := -w/2+1.0
	s.col(x-.4,F,-d+1.4,x+.4,.8,-d+2.0)   # 裂隙灯
	s.box(x-.4,.74,-d+1.4,x+.4,.78,-d+2.0,Shaper.GLOSS,WHITE)
	s.tube(Vector3(x,F,-d+1.7),Vector3(x,.74,-d+1.7),.05,.05,12,Shaper.CHROME,ALU)
	s.box(x-.09,.78,-d+1.55,x+.09,1.12,-d+1.75,Shaper.GLOSS,Color("dfe3e1"))
	for q: float in [-.05,.05]: s.tube(Vector3(x+q,1.14,-d+1.5),Vector3(x+q,1.18,-d+1.36),.022,.02,10,Shaper.GLOSS,DARK,true)
	for q: float in [-.14,.14]: s.tube(Vector3(x+q,.78,-d+1.9),Vector3(x+q,1.35,-d+1.9),.012,.012,8,Shaper.CHROME,ALU)
	s.box(x-.14,1.02,-d+1.88,x+.14,1.06,-d+1.95,Shaper.CLOTH,c)
	Art.stool(s,x,-d+1.0,c)
	Art.stool(s,x,-d+2.4,c)
	m.sit.append([Vector3(x,F,-d+2.4),0.0])
	m.staff.append([Vector3(x+.65,F,-d+1.1),PI*.75,"医生"])
	Art.cabinet(s,w/2-1.2,w/2-.05,-d+.03,c)
	if d>5: Art.desk(s,w/2-1.35,-d+3.2,c)
	basin(s,-w/2+.02,-1.2,PI/2,m)
	Art.poster(s,w/2,-1.9,-1,2,1.4,.8,1.05)

static func herbal(s: Shaper,w: float,d: float,h: float,c: Color,k: int,m: Dictionary) -> void:
	# 一墙百子柜，中间几张理疗床，艾灸架冒着烟
	var brown := Color("7a4f30")
	s.solid_box(-w/2+.1,F,-d+.05,w/2-.1,2.1,-d+.45,Shaper.VENEER,brown)
	var n := floori((w-.3)/.3)
	for r in 6:
		for i in n:
			var x := -w/2+.18+i*(w-.36)/n
			s.box(x,.3+r*.29,-d+.45,x+(w-.36)/n-.03,.55+r*.29,-d+.462,Shaper.VENEER,brown.lightened(.12 if (r+i)%2 else .06))
			s.ell(Vector3(x+(w-.36)/n/2-.015,.4+r*.29,-d+.47),Vector3.ONE*.014,6,4,Shaper.CHROME,Color("c9a24a"))
	for i in 4: s.lathe(Vector3(-w/2+.5+i*(w-1.0)/3,2.1,-d+.25),[[.09,0],[.13,.1],[.1,.22],[.07,.25]],14,Shaper.GLOSS,[Color("35608a"),Color("e8e4d8"),Color("7d8f5a"),Color("e8e4d8")][i])
	var rows := maxi(1,floori((d-2.6)/2.7))
	for i in rows:
		var z := -d+2.5+i*2.6
		bed(s,-w/2+1.3,z,PI/2,Color("c9a06a"),m,false)
		s.path([Vector3(-w/2+.5,F,z-.75),Vector3(-w/2+.5,1.5,z-.75),Vector3(-w/2+1.4,1.55,z-.1)],.016,8,Shaper.METAL,DARK)
		s.tube(Vector3(-w/2+1.4,1.55,z-.1),Vector3(-w/2+1.4,1.42,z-.1),.09,.11,14,Shaper.METAL,Color("c9a24a"),true)
		m.move.append(["烟",Vector3(-w/2+1.4,1.5,z-.1)])
		if i+1<rows: curtain(s,Vector2(-w/2+.05,z+1.25),Vector2(-w/2+2.6,z+1.25),h,Color("e8dcc0"),1.2)
	if d>5: Art.desk(s,w/2-1.3,-d+2.0,Color("8a5a34"))
	m.staff.append([Vector3(w/2-1.0,F,-d+1.1),PI,"医生"])
	m.use.append([Vector3(w/2-1.3,F,-d+2.0),Vector3(2.2,1.6,1.0),"请大夫把把脉","把脉"])

static func echo(s: Shaper,w: float,d: float,h: float,c: Color,k: int,m: Dictionary) -> void:
	bed(s,-w/2+1.0,-d+1.5,0,c,m,false)
	var x := -w/2+2.05
	s.at(x,0,-d+1.2)   # 彩超机
	s.col(-.26,F,-.35,.26,1.0,.35)
	s.box(-.24,.16,-.33,.24,.72,.2,Shaper.GLOSS,Color("e6e8e5"))
	s.hexa([Vector3(-.26,.78,-.2),Vector3(.26,.78,-.2),Vector3(.26,.72,.36),Vector3(-.26,.72,.36),Vector3(-.26,.86,-.2),Vector3(.26,.86,-.2),Vector3(.26,.78,.36),Vector3(-.26,.78,.36)],Shaper.GLOSS,Color("cfd5d3"))
	s.tube(Vector3(0,.8,-.2),Vector3(0,1.15,-.24),.03,.03,8,Shaper.GLOSS,DARK)
	s.pop()
	screen(s,x,1.12,-d+.96,.52,.4,1,Color("8fa6b0"))
	for i in 3: s.path([Vector3(x+.28,.95,-d+1.1+i*.1),Vector3(x+.36,.5,-d+1.2+i*.1),Vector3(x+.2,.3,-d+1.3)],.01,6,Shaper.GLOSS,DARK)
	Art.stool(s,x-.1,-d+2.0,c)
	m.staff.append([Vector3(x+.55,F,-d+1.9),PI*.3,"医生"])
	curtain(s,Vector2(-w/2+.05,-d+3.0),Vector2(w/2-1.2,-d+3.0),h,Color("5f8f9a"),1.4)
	Art._heart(s,w/2-.45,-1.9)
	m.use.append([Vector3(w/2-.45,F,-1.9),Vector3(.7,1.3,.7),"做个心电图","心电"])
	if d>5:
		chair(s,-w/2+.35,-1.6,-PI/2,c,m)
		Art.cabinet(s,w/2-1.2,w/2-.05,-d+.03,c)

static func measure(s: Shaper,w: float,d: float,h: float,c: Color,k: int,m: Dictionary) -> void:   # 敞着的自助测量角
	Art._scale(s,-w/2+.7,-d+.75)
	m.use.append([Vector3(-w/2+.7,F,-d+.65),Vector3(.6,2.1,.7),"站上去量身高体重","身高"])
	var x := .1
	s.col(x-.45,F,-d+.3,x+.45,1.2,-d+1.0)
	s.box(x-.45,F,-d+.3,x+.45,.74,-d+1.0,Shaper.GLOSS,WHITE)   # 臂筒血压计
	s.tube(Vector3(x-.1,.92,-d+.5),Vector3(x-.1,.92,-d+.98),.15,.15,20,Shaper.GLOSS,Color("dfe4e6"))
	s.tube(Vector3(x-.1,.92,-d+.5),Vector3(x-.1,.92,-d+.97),.09,.09,16,Shaper.CLOTH,c)
	screen(s,x+.27,.86,-d+.8,.28,.26,1,Color("8fe3c8"))
	Art.stool(s,x,-d+1.5,c)
	m.use.append([Vector3(x,.74,-d+.7),Vector3(.9,.6,.7),"量血压","血压"])
	m.sit.append([Vector3(x,F,-d+1.5),0.0])
	if w>3.6:
		s.solid_box(w/2-1.1,F,-d+.3,w/2-.2,1.0,-d+.8,Shaper.GLOSS,Color("e6e8e5"))
		screen(s,w/2-.65,1.05,-d+.5,.4,.3,1)
		s.path([Vector3(w/2-.9,1.0,-d+.6),Vector3(w/2-.9,1.25,-d+.62),Vector3(w/2-.8,1.28,-d+.72)],.02,8,Shaper.GLOSS,Color("9ec9dd"))
		m.use.append([Vector3(w/2-.65,.9,-d+.55),Vector3(.9,.6,.6),"吹一口气，测肺活量","肺活量"])
	Art.poster(s,-w/2,-d+2.2,1,3,1.4,.9,1.2)
	Art.poster(s,w/2,-d+2.2,-1,4,1.4,.9,1.2)
	if d<5: return
	bench(s,-w/2+.4,-d+4.0,-PI/2,3,c,m)
	s.box(w/2-.02,F,-d+3.4,w/2,1.9,-d+3.95,Shaper.PAINT,Color("f3dfa6"))   # 墙上的长颈鹿身高尺
	for i in 18: s.box(w/2-.024,.3+i*.09,-d+3.4,w/2-.02,.306+i*.09,-d+(3.62 if i%5==0 else 3.52),Shaper.PLAIN,DARK)
	for i in 9: s.ell(Vector3(w/2-.025,.35+i*.17,-d+3.72+.07*sin(i*2.1)),Vector3(.006,.05,.04),8,5,Shaper.PAINT,Color("b5713a"))
	s.ell(Vector3(w/2-.03,1.98,-d+3.66),Vector3(.02,.11,.17),14,8,Shaper.PAINT,Color("f3dfa6"))
	plant(s,w/2-.4,-1.3,1.3)
	if d>7: Art.wheelchair(s,-w/2+.55,-1.5,-PI/2)

# ───────── 病房 ─────────
static func ward(s: Shaper,w: float,d: float,h: float,c: Color,k: int,m: Dictionary) -> void:
	var l := -w/2
	var bath := d>7.6   # 屋子够深就带卫生间
	var z0 := -2.7 if bath else -.9
	if bath:
		s.wall_z(-2.35,-.02,l+1.75,.1,F,h+F,[[-1.6,-.8,F,2.1]],Shaper.PAINT,Color("eef0ea"))
		s.wall_x(l,l+1.8,-2.35,.1,F,h+F,[],Shaper.PAINT,Color("eef0ea"))
		s.box(l,F,-2.3,l+1.7,F+.004,-.02,Shaper.FLOOR_TILE,Color("b9c4c4"))
		basin(s,l+.55,-.02,PI,m)
		_closet(s,l+.42,-1.85,PI/2)
		for z: float in [-1.6,-.8]: s.box(l+1.68,F,z-.04,l+1.82,2.14,z+.04,Shaper.GLOSS,WHITE)
	var n := clampi(floori((d+z0-.1)/2.0),1,3)
	var step := (d+z0-.15)/n
	for i in n:
		var z := z0-step*(i+.5)
		bed(s,l+1.28,z,PI/2,c,m)
		headwall(s,Vector2(l,z),PI/2)
		locker(s,l+.32,z-.9,k+i)
		if (i+k)%2==0: Art.drip(s,l+.55,z+.78)
		if i<n-1: curtain(s,Vector2(l+.05,z-step/2),Vector2(l+2.6,z-step/2),h,pale(c),1.0)
		chair(s,l+2.85,z-.55,PI/2,c.lerp(Color("8a9a9c"),.35),m)
		m.use.append([Vector3(l+.08,1.25,z+.55),Vector3(.3,.3,.3),"按呼叫铃","呼叫"])
		s.box(l+.01,1.3,z+.5,l+.04,1.44,z+.6,Shaper.GLOSS,WHITE)
		Parts.lit(s,l+.04,1.35,z+.53,l+.046,1.4,z+.57,RED,1.0)
	# 对面墙：一排衣柜、电视、陪护椅
	var r := w/2
	for i in n:
		s.solid_box(r-.5,F,-1.9-i*.62,r-.03,2.0,-1.32-i*.62,Shaper.VENEER,OAK.lightened(.08))
		s.box(r-.515,1.0,-1.5-i*.62,r-.5,1.14,-1.47-i*.62,Shaper.CHROME,ALU)
	screen_side(s,r-.04,1.7,-1.9-n*.62-.95,1.05,.6)
	Art.poster(s,r,-d+.8,-1,k+1,1.35,.65,.9)
	if k%2: plant(s,r-.35,-d+.4,1.0)
	else: Art.wheelchair(s,r-.5,-d+.75,PI*.9)

static func screen_side(s: Shaper,x: float,y: float,z: float,w: float,h: float) -> void:   # 右墙上的电视
	s.box(x-.05,y,z-w/2,x,y+h,z+w/2,Shaper.GLOSS,Color("15181b"))
	Parts.lit(s,x-.053,y+.02,z-w/2+.02,x-.05,y+h-.02,z+w/2-.02,Color("6f9fc4"),.55,Shaper.SCREEN)
	s.box(x-.056,y+.02,z-w/2+.02,x-.053,y+h*.38,z+w/2-.02,Shaper.PLAIN,Color("6f9a5a"))

static func _closet(s: Shaper,x: float,z: float,yaw: float) -> void:   # 马桶，靠背朝 yaw 的反面
	s.at(x,F,z,yaw)
	s.col(-.2,0,-.35,.2,.8,.35)
	s.box(-.2,.35,.12,.2,.78,.32,Shaper.GLOSS,WHITE)
	s.lathe(Vector3(0,0,-.08),[[.13,0],[.15,.2],[.2,.4],[.17,.41]],18,Shaper.GLOSS,WHITE)
	s.tube(Vector3(0,.41,-.08),Vector3(0,.44,-.08),.21,.21,20,Shaper.GLOSS,Color("e9e9e2"),true)
	s.pop()

static func suite(s: Shaper,w: float,d: float,h: float,c: Color,k: int,m: Dictionary) -> void:   # 单人间；产科的带婴儿床
	var z := -d+1.55
	bed(s,-w/2+1.28,z,PI/2,c,m)
	headwall(s,Vector2(-w/2,z),PI/2)
	locker(s,-w/2+.32,z-.95,k)
	m.use.append([Vector3(-w/2+.08,1.25,z+.6),Vector3(.3,.3,.3),"按呼叫铃","呼叫"])
	Art.bassinet(s,-w/2+2.6,z+.2) if k%2==0 else Art.drip(s,-w/2+2.3,z-.8)
	s.at(w/2-.5,0,z+.1,PI/2)   # 陪护沙发
	s.box(-.75,.12,-.38,.75,.46,.38,Shaper.CLOTH,c.lerp(Color("8a9a9c"),.4))
	s.box(-.75,.42,.2,.75,.86,.4,Shaper.CLOTH,c.lerp(Color("8a9a9c"),.3))
	for q: float in [-.78,.78]: s.box(q-.07,F,-.38,q+.07,.62,.4,Shaper.CLOTH,c.lerp(Color("8a9a9c"),.5))
	s.col(-.85,F,-.38,.85,.5,.4)
	s.pop()
	m.sit.append([Vector3(w/2-.5,F,z+.1),PI/2])
	s.solid_box(-w/2+.03,F,-1.5,-w/2+.5,2.0,-.55,Shaper.VENEER,OAK)
	screen_side(s,w/2-.04,1.75,-1.35,.95,.55)
	Art.poster(s,-w/2,-2.1 if d>4.5 else -1.9,1,1,1.4,.6,.8)

static func intensive(s: Shaper,w: float,d: float,h: float,c: Color,k: int,m: Dictionary) -> void:
	var n := maxi(2,floori(w/2.7))
	for i in n:
		var x := -w/2+(i+.5)*w/n
		bed(s,x,-d+1.55,0,c,m)
		headwall(s,Vector2(x,-d),0)
		# 吊塔：监护、呼吸机、输液泵
		s.tube(Vector3(x+.95,h+F-.25,-d+.8),Vector3(x+.95,h+F,-d+.8),.12,.14,16,Shaper.GLOSS,WHITE)
		s.box(x+.8,1.0,-d+.62,x+1.1,h-.2,-d+.92,Shaper.GLOSS,Color("e2e6e4"))
		s.box(x+.74,1.28,-d+.92,x+1.16,1.3,-d+1.15,Shaper.CHROME,ALU)
		for j in 3:
			s.box(x+.84,1.34+j*.17,-d+.92,x+1.08,1.48+j*.17,-d+1.02,Shaper.GLOSS,Color("cfd8d9"))
			Parts.lit(s,x+.86,1.4+j*.17,-d+1.02,x+.98,1.46+j*.17,-d+1.025,Color("8fe3a8"),.9,Shaper.SCREEN)
		Art.vitals(s,x-.85,-d+.7)
		m.screen.append([Vector3(x-.85,1.51,-d+.776),0.0])
		s.solid_box(x+.75,F,-d+1.4,x+1.15,1.0,-d+1.85,Shaper.GLOSS,Color("dfe6e8"))   # 呼吸机
		screen(s,x+.95,1.02,-d+1.6,.36,.28,1,Color("8fc4e8"))
		for q: float in [-.05,.05]: s.path([Vector3(x+.8,.8,-d+1.6+q),Vector3(x+.5,1.2,-d+1.3+q),Vector3(x+.12,1.0,-d+.85+q)],.018,6,Shaper.CORRUGATED,Color("a9d6e6"))
		m.move.append(["风箱",Vector3(x+.95,.62,-d+1.86)])
		if i<n-1: curtain(s,Vector2(x+w/n/2,-d+.05),Vector2(x+w/n/2,-d+3.0),h,pale(c),1.0)
	if d>5.5:
		s.at(0,0,-1.75,PI)   # 中间的小站台，护士面朝病床
		counter(s,-1.3,1.3,0,c,m)
		s.pop()
		m.staff.append([Vector3(.2,F,-.95),0.0,"护士"])
	m.staff.append([Vector3(w/2-w/n+.02,F,-d+3.1),.4,"医生"])
	Art.cart(s,-w/2+.55,-1.2,RED)
	Art._shock(s,-w/2+.55,-1.2)
	basin(s,w/2-.02,-1.6,-PI/2,m)

static func nursery(s: Shaper,w: float,d: float,h: float,c: Color,k: int,m: Dictionary) -> void:
	var cols := floori((w-1.0)/1.15)
	var rows := clampi(floori((d-2.2)/1.7),1,3)
	for r in rows:
		for i in cols:
			var x := -w/2+.95+i*(w-1.9)/maxi(1,cols-1)
			var z := -d+1.1+r*1.7
			if (r+i)%4==3: _warmer(s,x,z)
			else: Art.bassinet(s,x,z)
			if (r*3+i)%5!=4: m.move.append(["娃娃",Vector3(x,.93,z-.1)])
	m.staff.append([Vector3(w/2-.8,F,-1.0),PI*.9,"护士"])
	for i in 7:   # 墙上的云和星星
		var x := -w/2+.6+i*(w-1.2)/6
		s.ell(Vector3(x,2.0+.18*(i%3),-d+.04),Vector3(.2,.1,.01),14,6,Shaper.PAINT,[Color("f4d9d6"),Color("d6e6f0"),Color("f6eacb")][i%3])
	Art.cabinet(s,-w/2+.05,-w/2+.9,-d+.03,c) if rows<2 else plant(s,-w/2+.35,-.6,.9)

static func _warmer(s: Shaper,x: float,z: float) -> void:   # 保温箱
	s.col(x-.32,F,z-.5,x+.32,1.35,z+.5)
	s.box(x-.3,.2,z-.45,x+.3,.86,z+.45,Shaper.GLOSS,WHITE)
	s.box(x-.32,.86,z-.5,x+.32,.92,z+.5,Shaper.GLOSS,Color("cfe0e4"))
	for q in [[Vector3(-.3,0,.48),Vector3(.3,0,.48),Vector3.BACK],[Vector3(-.3,0,-.48),Vector3(.3,0,-.48),Vector3.FORWARD],[Vector3(-.3,0,-.48),Vector3(-.3,0,.48),Vector3.LEFT],[Vector3(.3,0,-.48),Vector3(.3,0,.48),Vector3.RIGHT]]:
		var o := Vector3(x,.92,z)
		s.glass(o+q[0],o+q[1],o+q[1]+Vector3.UP*.4,o+q[0]+Vector3.UP*.4,q[2])
	s.box(x-.32,1.32,z-.5,x+.32,1.35,z+.5,Shaper.GLOSS,Color("e6f0f2"))
	s.box(x-.25,.92,z-.4,x+.25,.95,z+.4,Shaper.CLOTH,Color("fbf6f2"))
	Parts.lit(s,x-.2,.6,z+.45,x+.1,.74,z+.455,Color("ffb46a"),.9,Shaper.SCREEN)

# ───────── 手术、影像、检验 ─────────
static func theatre(s: Shaper,w: float,d: float,h: float,c: Color,k: int,m: Dictionary) -> void:
	var z := -d*.52
	Parts.lit(s,-1.5,h+F-.03,z-1.2,1.5,h+F-.01,z+1.2,Color("eef6f8"),1.1)   # 层流天花
	s.box(-1.6,h+F-.05,z-1.3,1.6,h+F-.03,z+1.3,Shaper.GLOSS,ALU,{ny=null})
	s.col(-.36,F,z-1.0,.36,.92,z+1.0)
	s.box(-.25,F,z-.35,.25,.2,z+.35,Shaper.GLOSS,DARK)
	s.box(-.16,.2,z-.2,.16,.74,z+.2,Shaper.CHROME,ALU)
	for q in [[-1.0,-.62],[-.6,.2],[.22,1.0]]: s.box(-.28,.76,z+q[0],.28,.88,z+q[1],Shaper.CLOTH,Color("2f3a40"))
	s.box(-.34,.74,z-.95,.34,.77,z+.95,Shaper.CHROME,ALU)
	s.box(-.36,.6,z-.05,.36,.9,z+1.02,Shaper.CLOTH,Color("3f8f86"))
	m.lie.append([Vector3(0,.9,z),0.0])
	s.tube(Vector3(0,h-.25,z),Vector3(0,h+F,z),.09,.14,18,Shaper.GLOSS,WHITE)   # 无影灯
	for q in [[Vector3(-.42,2.05,z-.3),.36],[Vector3(.6,2.15,z+.45),.27]]:
		var o: Vector3 = q[0]
		var r: float = q[1]
		s.path([Vector3(0,h-.2,z),Vector3(o.x,h-.25,o.z),o+Vector3(0,.1,0)],.03,8,Shaper.GLOSS,WHITE)
		s.lathe(o,[Vector2(0,.13),Vector2(r*.5,.12),Vector2(r*.92,.05),Vector2(r,0),Vector2(r*.94,-.03),Vector2(0,-.03)].map(func(v): return [v.x,v.y]),28,Shaper.GLOSS,Color("eef1ef"))
		for i in 9:
			var a := i*TAU/8
			var p := o+(Vector3(cos(a),0,sin(a))*r*.62 if i<8 else Vector3.ZERO)
			Parts.lit(s,p.x-.05,p.y-.036,p.z-.05,p.x+.05,p.y-.032,p.z+.05,Color("fffaf0"),3.0)
	Art._gas(s,-1.5,z-.9)
	Art._tray(s,1.15,z+.2)
	Art.vitals(s,1.2,z-1.1)
	m.screen.append([Vector3(1.2,1.51,z-1.1+.076),0.0])
	Art.cart(s,w/2-.6,-1.3,MINT)
	Art.cabinet(s,-w/2+.1,-w/2+1.7,-d+.03,GREEN)
	screen(s,w/2-1.0,1.4,-d+.1,.9,.55,1,Color("9fb6c4"))
	m.staff.append([Vector3(-.72,F,z+.15),-PI/2,"手术"])
	m.staff.append([Vector3(.72,F,z-.25),PI/2,"手术"])
	m.use.append([Vector3(.0,.9,z+.5),Vector3(.8,.5,1.0),"","手术室"])

static func scanner(s: Shaper,w: float,d: float,h: float,c: Color,k: int,m: Dictionary) -> void:
	# 左边扫描间，右边隔着铅玻璃的操作间
	var side := w/2-2.2
	s.wall_z(-d+.02,-.02,side,.14,F,h+F,[[-d*.72,-d*.34,1.0,2.1],[-1.55,-.55,F,2.15]],Shaper.PAINT,Color("e6ebea"))
	for q: float in [1.0,-1.0]: s.glass(Vector3(side,1.0,-d*.72),Vector3(side,1.0,-d*.34),Vector3(side,2.1,-d*.34),Vector3(side,2.1,-d*.72),Vector3(q,0,0))
	s.box(side-.1,.96,-d*.72-.05,side+.1,1.0,-d*.34+.05,Shaper.GLOSS,ALU)
	s.box(side-.1,2.1,-d*.72-.05,side+.1,2.15,-d*.34+.05,Shaper.GLOSS,ALU)
	Parts.lit(s,side-.09,2.3,-1.4,side-.07,2.5,-.7,RED,1.1,Shaper.SCREEN)
	var x := (-w/2+side)/2
	var z := -d+1.5
	# 机架：一个大圆环
	var ring := 28
	for i in ring:
		var a := i*TAU/ring
		var b := (i+1)*TAU/ring
		for q in [[.98,1],[.4,-1]]:
			var r: float = q[0]
			var o := Vector3(x,1.08,z)
			var u := Vector3(cos(a),sin(a),0)*r
			var v := Vector3(cos(b),sin(b),0)*r
			s.quad(o+u+Vector3(0,0,-.42),o+v+Vector3(0,0,-.42),o+v+Vector3(0,0,.42),o+u+Vector3(0,0,.42),(u+v).normalized()*q[1],Shaper.GLOSS,Color("f0f2ef"))
		for f: float in [-.42,.42]:
			var o := Vector3(x,1.08,z+f)
			s.quad(o+Vector3(cos(a),sin(a),0)*.4,o+Vector3(cos(b),sin(b),0)*.4,o+Vector3(cos(b),sin(b),0)*.98,o+Vector3(cos(a),sin(a),0)*.98,Vector3(0,0,signf(f)),Shaper.GLOSS,Color("f4f5f1"))
			if f>0: s.quad(o+Vector3(cos(a)*.42,sin(a)*.42,.004),o+Vector3(cos(b)*.42,sin(b)*.42,.004),o+Vector3(cos(b)*.47,sin(b)*.47,.004),o+Vector3(cos(a)*.47,sin(a)*.47,.004),Vector3.BACK,Shaper.GLOW,c.lerp(Color.WHITE,.3),PackedVector2Array([Vector2(1.6,0),Vector2(1.6,0),Vector2(1.6,0),Vector2(1.6,0)]))
	s.box(x-.7,F,z-.4,x+.7,.4,z+.4,Shaper.GLOSS,Color("dfe3e1"))
	for q in [[-1.0,-.42],[.42,1.0]]: s.col(x+q[0],F,z-.42,x+q[1],2.06,z+.42)
	s.col(x-.42,1.5,z-.42,x+.42,2.06,z+.42)
	s.col(x-.42,F,z-.42,x+.42,.72,z+.42)
	s.box(x-.3,1.72,z+.43,x+.3,1.9,z+.44,Shaper.GLOSS,DARK)
	s.solid_box(x-.24,F,z+.7,x+.24,.68,z+2.5,Shaper.GLOSS,Color("e6e9e6"))   # 床座，床板会动
	m.move.append(["扫描床",Vector3(x,.7,z+1.6)])
	m.move.append(["扫描环",Vector3(x,1.08,z+.43)])
	m.use.append([Vector3(x,.6,z+1.7),Vector3(.7,.5,1.7),"躺上去做扫描","扫描"])
	s.box(side+.5,.72,-d*.72,side+1.15,.76,-d*.3,Shaper.VENEER,OAK)
	s.col(side+.5,F,-d*.72,side+1.15,.76,-d*.3)
	for y: float in [-d*.72+.02,-d*.51,-d*.3-.06]: s.box(side+.52,F,y,side+1.1,.72,y+.04,Shaper.GLOSS,WHITE)
	s.box(side+.52,.3,-d*.72+.04,side+.55,.72,-d*.3-.04,Shaper.GLOSS,Color("e4e8e6"))
	for i in 3:
		s.at(side+.62,.76,-d*.64+i*d*.13,PI/2)
		screen(s,0,.08,0,.5,.34,1,Color("7f96a4"))
		s.pop()
	swivel(s,side+1.5,-d*.5,PI/2)
	m.staff.append([Vector3(side+1.55,F,-d*.5+.7),PI/2,"医生"])
	Art.poster(s,-w/2,-1.8,1,2,1.4,.9,1.2)
	chair(s,-w/2+.4,-.9,-PI/2,c,m)

static func xray(s: Shaper,w: float,d: float,h: float,c: Color,k: int,m: Dictionary) -> void:
	var x := -w/2+.35
	s.solid_box(x-.3,F,-d+1.0,x-.05,2.2,-d+1.9,Shaper.GLOSS,Color("dfe4e6"))   # 立式胸片架
	s.box(x-.05,1.0,-d+1.08,x,1.55,-d+1.82,Shaper.GLOSS,DARK)
	s.box(x,1.02,-d+1.43,x+.004,1.53,-d+1.47,Shaper.PLAIN,Color("d8e2e6"))
	m.use.append([Vector3(x+.05,F,-d+1.45),Vector3(.7,2.0,1.0),"贴上去拍张胸片","胸片"])
	for z: float in [-d+.9,-d+2.6]: s.box(-w/2+.05,h+F-.12,z-.04,w/2-.05,h+F-.04,z+.04,Shaper.METAL,ALU)   # 吊球管
	s.box(.2,h+F-.2,-d+.86,.7,h+F-.1,-d+2.64,Shaper.GLOSS,WHITE)
	s.tube(Vector3(.45,1.7,-d+1.5),Vector3(.45,h-.1,-d+1.5),.09,.12,16,Shaper.CHROME,ALU)
	s.box(.2,1.35,-d+1.3,.7,1.72,-d+1.7,Shaper.GLOSS,Color("eef0ec"))
	Parts.lit(s,.19,1.44,-d+1.42,.2,1.6,-d+1.58,Color("fff0c8"),2.0)
	bed(s,w/2-.85,-d+1.5,0,c,m,false)
	Art._xray(s,w/2-2.9) if d>7.7 else Art.poster(s,w/2,-2.0,-1,3,1.4,.8,1.1)
	Art.desk(s,-w/2+1.4,-1.3,c) if d>4.6 else plant(s,-w/2+.4,-.6)
	m.staff.append([Vector3(-w/2+2.85,F,-1.6),PI*.8,"医生"])

static func lab(s: Shaper,w: float,d: float,h: float,c: Color,k: int,m: Dictionary) -> void:
	# 靠窗一溜化验台，中间一条岛，生化仪、离心机、显微镜
	s.solid_box(-w/2+.05,F,-d+.05,w/2-.05,.86,-d+.7,Shaper.GLOSS,Color("e4e8e6"))
	s.box(-w/2+.05,.86,-d+.04,w/2-.05,.9,-d+.73,Shaper.QUARTZ,Color("4a5357"))
	var n := maxi(1,floori(w/1.6))
	for i in n:
		var x := -w/2+(i+.5)*w/n
		match (i+k)%4:
			0:
				Art.monitor(s,x,.9,-d+.35,1)
				Art.keyboard(s,x,.9,-d+.58)
			1: _microscope(s,x,.9,-d+.42)
			2:
				s.tube(Vector3(x,.9,-d+.38),Vector3(x,1.16,-d+.38),.24,.24,24,Shaper.GLOSS,Color("e6e9ea"),true)
				m.move.append(["离心机",Vector3(x,1.17,-d+.38)])
			3:
				for j in 8: s.tube(Vector3(x-.24+(j%4)*.08,.92,-d+.35+(j/4)*.08),Vector3(x-.24+(j%4)*.08,1.05,-d+.35+(j/4)*.08),.014,.014,8,Shaper.GLOSS,[RED,Color("e0b23c"),Color("7a4aa0"),Color("8fc4d6")][j%4],true)
				s.box(x-.3,.9,-d+.3,x+.06,.98,-d+.5,Shaper.PAINT,Color("9ec9dd"))
				s.lathe(Vector3(x+.25,.9,-d+.4),[[.07,0],[.08,.02],[.03,.14],[.03,.2]],14,Shaper.GLOSS,Color("cfe6ec"))
	if d>5:
		var a := w/2-1.1
		s.solid_box(-a,F,-d+2.3,a,.86,-d+3.4,Shaper.GLOSS,Color("e4e8e6"))
		s.box(-a-.03,.86,-d+2.27,a+.03,.9,-d+3.43,Shaper.QUARTZ,Color("4a5357"))
		s.box(-a+.1,.9,-d+2.4,-a+minf(1.6,a),1.45,-d+3.3,Shaper.GLOSS,Color("eef0ec"))   # 全自动生化仪
		s.box(-a+.1,1.2,-d+3.3,-a+minf(1.6,a),1.24,-d+3.31,Shaper.GLOSS,c)
		Parts.lit(s,-a+.2,1.0,-d+3.3,-a+.6,1.16,-d+3.305,Color("8fe3c8"),.8,Shaper.SCREEN)
		m.move.append(["样品盘",Vector3(-a+minf(1.05,a*.7),1.46,-d+2.85)])
		if a>1.7: _microscope(s,a-.5,.9,-d+2.9)
		Art.stool(s,a-.4,-d+3.9,c)
		m.staff.append([Vector3(-.3,F,-d+1.4),0.0,"医生"])
	else: m.staff.append([Vector3(.4,F,-d+1.3),0.0,"医生"])
	Art.stool(s,-.6,-d+1.25,c)
	s.solid_box(w/2-.75,F,-1.9,w/2-.05,1.95,-1.15,Shaper.GLOSS,Color("eceeea"))   # 冷藏柜
	Parts.lit(s,w/2-.76,1.0,-1.8,w/2-.75,1.85,-1.25,Color("dff0f6"),.7,Shaper.SCREEN)
	basin(s,-w/2+.02,-1.2,PI/2,m)

static func _microscope(s: Shaper,x: float,y: float,z: float) -> void:
	s.box(x-.08,y,z-.12,x+.08,y+.03,z+.12,Shaper.GLOSS,DARK)
	s.box(x-.025,y+.03,z-.12,x+.025,y+.3,z-.06,Shaper.GLOSS,WHITE)
	s.box(x-.07,y+.12,z-.06,x+.07,y+.135,z+.08,Shaper.GLOSS,DARK)
	s.tube(Vector3(x,y+.15,z+.02),Vector3(x,y+.28,z+.02),.018,.028,10,Shaper.CHROME,ALU,true)
	s.box(x-.04,y+.27,z-.1,x+.04,y+.32,z+.06,Shaper.GLOSS,WHITE)
	for q: float in [-.03,.03]: s.tube(Vector3(x+q,y+.31,z+.04),Vector3(x+q,y+.4,z+.12),.013,.015,8,Shaper.GLOSS,DARK,true)

static func blood(s: Shaper,w: float,d: float,h: float,c: Color,k: int,m: Dictionary) -> void:   # 采血窗口
	var n := maxi(1,floori(w/1.7))
	var z := -minf(2.6,d-1.8)
	counter(s,-w/2+.15,w/2-.15,z,c,m,"护士",n,1.75)
	for i in n:
		var x := -w/2+.15+(i+.5)*(w-.3)/n
		Art.stool(s,x,z+.95,c)
		m.sit.append([Vector3(x,F,z+.95),0.0])
		s.box(x-.16,1.05,z+.05,x+.16,1.11,z+.3,Shaper.CLOTH,Color("35608a"))   # 垫手的小枕头
		m.use.append([Vector3(x,1.0,z+.2),Vector3(.6,.5,.4),"伸胳膊抽血","抽血"])
		for j in 5: s.tube(Vector3(x+.4+j*.035,1.05,z+.2),Vector3(x+.4+j*.035,1.15,z+.2),.012,.012,6,Shaper.GLOSS,[RED,Color("e0b23c"),Color("7a4aa0")][j%3],true)
	shelf(s,-w/2+.2,w/2-.2,-d+.03,2.0,k)
	Art.poster(s,-w/2,z+1.4,1,3,1.4,.8,1.1)

static func scope(s: Shaper,w: float,d: float,h: float,c: Color,k: int,m: Dictionary) -> void:   # 内镜
	bed(s,-.3,-d+1.7,0,c,m,false)
	s.solid_box(.65,F,-d+.4,1.2,1.35,-d+.95,Shaper.GLOSS,Color("dfe4e6"))
	for i in 4: Parts.lit(s,.7,.4+i*.24,-d+.95,1.0,.46+i*.24,-d+.955,Color("8fe3c8"),.9,Shaper.SCREEN)
	screen(s,.92,1.42,-d+.7,.62,.4,1,Color("c98a78"))
	s.path([Vector3(1.1,1.1,-d+.96),Vector3(1.35,.7,-d+1.3),Vector3(.6,1.05,-d+1.5)],.014,8,Shaper.GLOSS,DARK)
	Art.vitals(s,-1.3,-d+.7)
	m.screen.append([Vector3(-1.3,1.51,-d+.776),0.0])
	m.staff.append([Vector3(.95,F,-d+1.9),PI/2,"医生"])
	Art.cart(s,w/2-.6,-1.5,MINT)
	Art.cabinet(s,-w/2+.05,-w/2+.95,-d+.03,c)
	basin(s,-w/2+.02,-1.3,PI/2,m)

# ───────── 输液、药、康复 ─────────
static func infusion(s: Shaper,w: float,d: float,h: float,c: Color,k: int,m: Dictionary) -> void:
	var cols := maxi(2,floori((w-.6)/1.05))
	var rows := maxi(1,floori((d-2.0)/1.9))
	for r in rows:
		for i in cols:
			if cols>4 and i==cols/2: continue   # 当中留条过道
			var x := -w/2+.75+i*(w-1.5)/(cols-1)
			var z := -d+.75+r*1.85
			_recliner(s,x,z,c)
			m.sit.append([Vector3(x,F,z),PI])
			s.tube(Vector3(x+.42,F,z-.3),Vector3(x+.42,1.9,z-.3),.012,.012,8,Shaper.CHROME,ALU)
			s.path([Vector3(x+.32,1.86,z-.3),Vector3(x+.42,1.92,z-.3),Vector3(x+.52,1.86,z-.3)],.006,6,Shaper.CHROME,ALU)
			if (i+r)%2==0:
				s.ell(Vector3(x+.32,1.7,z-.3),Vector3(.06,.12,.025),12,7,Shaper.GLOSS,Color("dceef2"))
				s.path([Vector3(x+.32,1.58,z-.3),Vector3(x+.33,1.1,z-.15),Vector3(x+.24,.76,z+.15)],.004,5,Shaper.GLOSS,Color("e6f0f2"))
	screen_side(s,w/2-.04,1.6,-d*.5,1.2,.7)
	m.staff.append([Vector3(-w/2+1.2,F,-1.0),PI*.2,"护士"])
	Art.cart(s,-w/2+.6,-.75,c)
	plant(s,w/2-.35,-.5,1.1)

static func _recliner(s: Shaper,x: float,z: float,c: Color) -> void:   # 输液椅，人朝 +Z
	var skin := c.lerp(Color("d9e0dc"),.35)
	s.col(x-.34,F,z-.3,x+.34,.5,z+.3)
	s.box(x-.26,.38,z-.24,x+.26,.5,z+.32,Shaper.CLOTH,skin)
	s.hexa([Vector3(x-.26,.46,z-.3),Vector3(x+.26,.46,z-.3),Vector3(x+.26,.46,z-.18),Vector3(x-.26,.46,z-.18),Vector3(x-.25,1.2,z-.52),Vector3(x+.25,1.2,z-.52),Vector3(x+.25,1.2,z-.42),Vector3(x-.25,1.2,z-.42)],Shaper.CLOTH,skin)
	s.box(x-.18,1.1,z-.44,x+.18,1.26,z-.38,Shaper.CLOTH,Color("f4f4ef"))
	for k: float in [-1.0,1.0]: s.box(x+k*.31-.045,F,z-.26,x+k*.31+.045,.68,z+.28,Shaper.GLOSS,Color("e6e4da"))
	s.box(x-.26,F,z-.22,x+.26,.38,z+.26,Shaper.GLOSS,Color("cfd3ce"))

static func pharmacy(s: Shaper,w: float,d: float,h: float,c: Color,k: int,m: Dictionary) -> void:
	var z := -1.1
	var n := maxi(1,floori(w/2.4))
	counter(s,-w/2+.15,w/2-.15,z,c,m,"护士",n,1.8)
	var rows := clampi(floori((d-2.6)/1.4),1,4)
	for r in rows: shelf(s,-w/2+.5,w/2-.5,-d+.03+r*1.45,2.1,k+r*5)
	m.use.append([Vector3(-w/2+.15+(w-.3)*.5/n,.95,z+.1),Vector3(1.6,.9,.7),"","药房"])
	Art.poster(s,w/2,z+.75,-1,1,1.4,.6,.8)

static func rehab(s: Shaper,w: float,d: float,h: float,c: Color,k: int,m: Dictionary) -> void:
	for i in 24: s.box(-w/2+.1+(i%8)*(w-.2)/8,F,-d+.1+(i/8)*(d-.3)/3,-w/2+.08+(i%8+1)*(w-.2)/8,F+.012,-d+.08+(i/8+1)*(d-.3)/3,Shaper.CLOTH,[Color("9cc4b8"),Color("c9dcd2")][(i+i/8)%2])
	for x: float in [-w/2+1.0,-w/2+1.75]:   # 平行杠，能从当中走过去
		s.tube(Vector3(x,.96,-d+.8),Vector3(x,.96,-d+4.0),.024,.024,10,Shaper.VENEER,OAK,true)
		for z: float in [-d+1.0,-d+2.4,-d+3.8]: s.tube(Vector3(x,F,z),Vector3(x,.96,z),.02,.02,8,Shaper.CHROME,ALU)
		s.col(x-.03,F,-d+.8,x+.03,1.0,-d+4.0)
	var t := 0
	for x: float in [-w/2+3.2,-w/2+4.3]:
		if x>w/2-1.0: break
		s.box(x-.42,F,-d+.7,x+.42,.2,-d+2.5,Shaper.GLOSS,DARK)
		for q: float in [-.42,.42]:
			s.path([Vector3(x+q,.2,-d+.85),Vector3(x+q,1.2,-d+.7),Vector3(x+q,1.05,-d+1.2)],.022,8,Shaper.GLOSS,ALU)
			s.col(x+q-.03,F,-d+.7,x+q+.03,1.1,-d+1.3)
		s.box(x-.42,1.1,-d+.66,x+.42,1.18,-d+.8,Shaper.GLOSS,DARK)
		screen(s,x,1.18,-d+.72,.42,.28,1,Color("8fe3a8"))
		m.move.append(["跑步带",Vector3(x,.2,-d+1.65)])
		t += 1
	for q in [[w/2-.7,-d+.8,.34,Color("4c8fd8")],[w/2-1.3,-d+1.6,.28,Color("e8705a")]]: s.ell(Vector3(q[0],F+q[2],q[1]),Vector3.ONE*q[2],24,14,Shaper.GLOSS,q[3])
	for i in 4: s.solid_box(w/2-1.5,F,-d+3.2+i*.3,w/2-.5,F+.15*(1+mini(i,3)),-d+3.5+i*.3 if i<3 else -d+4.6,Shaper.VENEER,OAK)   # 练台阶
	bed(s,w/2-1.3,-1.1,PI/2,c,m,false)
	s.box(-w/2+.02,.4,-2.0,-w/2+.04,2.1,-.8,Shaper.CHROME,Color("d9e4e6"))
	m.staff.append([Vector3(-w/2+2.45,F,-d+2.6),PI/2,"医生"])

# ───────── 办公、生活 ─────────
static func office(s: Shaper,w: float,d: float,h: float,c: Color,k: int,m: Dictionary) -> void:
	var n := maxi(1,floori((d-1.6)/2.3))
	for i in n:
		var z := -d+1.7+i*2.2
		for x: float in ([-w/4,w/4] if w>5.2 else [.35]):
			Art.desk(s,x,z,c)
			swivel(s,x,z-.8,PI)
			if i==0: m.staff.append([Vector3(x+.3,F,z-.88),PI,"医生"])
	s.solid_box(-w/2+.03,F,-2.2,-w/2+.42,2.0,-.6,Shaper.VENEER,OAK)
	for r in 4:
		for j in 7: s.box(-w/2+.42,.25+r*.45,-2.12+j*.21,-w/2+.44,.25+r*.45+.24+.03*((j*3+r)%4),-1.97+j*.21,Shaper.PLAIN,[c,Color("8a3b30"),Color("d9c6a8"),Color("35506e")][(j+r*2)%4])
	s.box(w/2-.03,1.0,-2.4,w/2,1.95,-1.0,Shaper.PAINT,Color("f6f6f2"))
	for i in 6: s.box(w/2-.034,1.15+i*.12,-2.3,w/2-.03,1.16+i*.12,-1.2-.15*(i%3),Shaper.PLAIN,[DARK,c,RED][i%3])
	plant(s,w/2-.35,-d+.4,1.2)

static func seminar(s: Shaper,w: float,d: float,h: float,c: Color,k: int,m: Dictionary) -> void:
	s.solid_box(-w/2+1.5,.7,-d+1.4,w/2-1.5,.76,-1.7,Shaper.VENEER,OAK)
	s.col(-w/2+1.5,F,-d+1.4,w/2-1.5,.76,-1.7)
	for x: float in [-w/2+1.8,w/2-1.8]: s.box(x-.05,F,-d+1.8,x+.05,.7,-2.1,Shaper.GLOSS,WHITE)
	var n := maxi(1,floori((d-3.4)/.8))
	for i in n:
		for q: float in [-1.0,1.0]: chair(s,q*(w/2-1.1),-d+1.9+i*.8,q*PI/2,Color("4f6f7a"),m)
	s.box(-1.3,1.2,-d+.04,1.3,2.5,-d+.07,Shaper.PAINT,Color("f4f4ee"))
	Parts.lit(s,-1.24,1.26,-d+.07,1.24,2.44,-d+.075,Color("cfe0ea"),.6,Shaper.SCREEN)
	for i in 4: s.box(-1.0,2.2-i*.2,-d+.076,.9-.35*(i%3),2.24-i*.2,-d+.078,Shaper.PLAIN,[c,DARK,DARK,DARK][i])
	s.at(w/2-.55,0,-d+.7)   # 骨架模型
	s.tube(Vector3(0,F,0),Vector3(0,1.75,0),.012,.012,8,Shaper.CHROME,ALU)
	var bone := Color("ece4cf")
	s.ell(Vector3(0,1.68,.02),Vector3(.09,.11,.1),14,9,Shaper.PAINT,bone)
	for i in 6: for q: float in [-1.0,1.0]: s.path([Vector3(0,1.42-i*.05,0),Vector3(q*.14,1.4-i*.05,.05),Vector3(q*.05,1.36-i*.05,.12)],.009,5,Shaper.PAINT,bone)
	for i in 9: s.ell(Vector3(0,1.5-i*.06,0),Vector3(.022,.02,.025),7,5,Shaper.PAINT,bone)
	s.ell(Vector3(0,.96,0),Vector3(.13,.07,.07),12,7,Shaper.PAINT,bone)
	for q: float in [-1.0,1.0]:
		s.path([Vector3(q*.08,.94,0),Vector3(q*.1,.55,.01),Vector3(q*.1,.17,0)],.018,6,Shaper.PAINT,bone)
		s.path([Vector3(q*.18,1.42,0),Vector3(q*.22,1.12,0),Vector3(q*.23,.84,.04)],.014,6,Shaper.PAINT,bone)
	s.pop()

static func canteen(s: Shaper,w: float,d: float,h: float,c: Color,k: int,m: Dictionary) -> void:
	counter(s,-w/2+.3,w/2-.3,-d+1.6,Color("c9783a"),m,"厨师",maxi(1,floori(w/3.4)))
	var n := floori((w-1.0)/.55)
	for i in n:
		var x := -w/2+.6+i*(w-1.2)/maxi(1,n-1)
		s.box(x-.2,1.05,-d+1.62,x+.2,1.1,-d+1.9,Shaper.CHROME,ALU)
		s.ell(Vector3(x,1.1,-d+1.76),Vector3(.16,.05,.11),10,5,Shaper.PAINT,[Color("c8553a"),Color("7fa24a"),Color("e6c06a"),Color("8a4f2e"),Color("f0e6cf")][i%5])
	for i in 3: m.move.append(["热气",Vector3(-w/2+1.0+i*(w-2.0)/2,1.12,-d+1.76)])
	Parts.lit(s,-w/2+.4,2.0,-d+1.72,w/2-.4,2.08,-d+1.84,Color("ffdca6"),1.8)
	m.use.append([Vector3(0,.9,-d+1.7),Vector3(w-1.0,.8,.8),"打一份饭  ¥10","打饭"])
	var rows := maxi(1,floori((d-3.6)/1.7))
	var cols := maxi(1,floori((w-.6)/2.1))
	for r in rows:
		for i in cols:
			var x := -w/2+(i+.5)*w/cols
			var z := -1.0-r*1.7
			s.box(x-.55,.7,z-.35,x+.55,.74,z+.35,Shaper.VENEER,OAK)
			s.col(x-.55,F,z-.35,x+.55,.74,z+.35)
			s.box(x-.04,F,z-.25,x+.04,.7,z+.25,Shaper.GLOSS,DARK)
			for q: float in [-1.0,1.0]: chair(s,x+q*.8,z,q*PI/2,[Color("d98a4a"),Color("5f9a8a")][(i+r)%2],m)
			if (i+r)%2==0:
				s.box(x-.45,.74,z-.14,x-.1,.76,z+.14,Shaper.GLOSS,Color("cfd8d9"))
				s.lathe(Vector3(x-.2,.76,z),[[.04,0],[.075,.05]],12,Shaper.GLOSS,WHITE)

static func kiosk(s: Shaper,w: float,d: float,h: float,c: Color,k: int,m: Dictionary) -> void:   # 小卖部
	counter(s,-w/2+.2,w/2-1.3,-1.2,Color("c9783a"),m,"护士")
	shelf(s,-w/2+.2,w/2-.2,-d+.03,2.1,k)
	if d>4.4: shelf(s,-w/2+.5,w/2-1.4,-d+1.9,1.6,k+3)
	Art.vending(s,w/2-.5,-.5,-1,Color("2f6f8f")) if d>4 else null
	for i in 5: s.lathe(Vector3(-w/2+.5+i*.3,1.05,-1.05),[[.05,0],[.08,.1],[.05,.12]],12,Shaper.GLOSS,[RED,Color("e6b84a"),GREEN,Color("4c8fd8"),WHITE][i])
	m.use.append([Vector3(-.5,.9,-1.1),Vector3(w-1.8,.9,.7),"买果篮探病  ¥15","果篮"])

static func bunk(s: Shaper,w: float,d: float,h: float,c: Color,k: int,m: Dictionary) -> void:   # 值班室：上下铺、衣柜、小桌
	for i in 2:
		var y := .42+i*1.15
		s.box(-w/2+.05,y,-d+.1,-w/2+1.0,y+.1,-d+2.1,Shaper.METAL,Color("6f8fa0"))
		s.box(-w/2+.08,y+.1,-d+.12,-w/2+.97,y+.24,-d+2.08,Shaper.CLOTH,SHEET)
		s.box(-w/2+.06,y+.2,-d+.9,-w/2+1.0,y+.3,-d+2.08,Shaper.CLOTH,[Color("8fb0c4"),Color("c4b08f")][(i+k)%2])
		s.ell(Vector3(-w/2+.52,y+.28,-d+.42),Vector3(.32,.07,.18),14,7,Shaper.CLOTH,WHITE)
	for z: float in [-d+.12,-d+2.08]: for x: float in [-w/2+.07,-w/2+.98]: s.tube(Vector3(x,F,z),Vector3(x,1.95,z),.022,.022,8,Shaper.METAL,Color("6f8fa0"))
	s.col(-w/2+.05,F,-d+.1,-w/2+1.0,.62,-d+2.1)
	m.lie.append([Vector3(-w/2+.52,.68,-d+1.1),0.0])
	for i in 3:
		s.solid_box(w/2-.5,F,-d+.3+i*.55,w/2-.04,1.95,-d+.82+i*.55,Shaper.METAL,Color("b9c4c8"))
		s.box(w/2-.51,1.1,-d+.4+i*.55,w/2-.5,1.25,-d+.44+i*.55,Shaper.CHROME,ALU)
	s.solid_box(-w/2+.1,.7,-1.3,-w/2+1.15,.75,-.6,Shaper.VENEER,OAK)
	for z: float in [-1.27,-.67]: s.box(-w/2+.14,F,z,-w/2+1.1,.7,z+.04,Shaper.GLOSS,WHITE)
	s.box(-w/2+.12,.4,-1.23,-w/2+.16,.7,-.67,Shaper.GLOSS,WHITE)
	s.box(-w/2+.3,.75,-1.1,-w/2+.55,.79,-.8,Shaper.PAINT,Color("c8553d"))
	s.col(-w/2+.1,F,-1.3,-w/2+1.15,.75,-.6)
	Art.stool(s,-w/2+.6,-1.7,c)
	s.tube(Vector3(w/2-.12,1.75,-2.4),Vector3(w/2-.12,1.75,-1.0),.012,.012,8,Shaper.CHROME,ALU,true)   # 挂着的白大褂
	for i in 4: s.box(w/2-.24,.75+.06*(i%2),-2.3+i*.33,w/2-.03,1.72,-2.24+i*.33,Shaper.CLOTH,WHITE if i%3 else Color("8fb9c0"))
	if d>5:
		s.box(-w/2+.02,F+.3,-d+2.7,-w/2+.75,.46,-d+4.2,Shaper.CLOTH,Color("6f8894"))
		s.box(-w/2+.02,.4,-d+2.7,-w/2+.25,.88,-d+4.2,Shaper.CLOTH,Color("657d88"))
		s.box(-w/2+.02,F,-d+2.7,-w/2+.75,F+.3,-d+4.2,Shaper.GLOSS,DARK)
		s.col(-w/2+.02,F,-d+2.7,-w/2+.75,.5,-d+4.2)
		m.sit.append([Vector3(-w/2+.45,F,-d+3.45),-PI/2])
		screen_side(s,w/2-.04,1.5,-d+3.45,.9,.52)

static func store(s: Shaper,w: float,d: float,h: float,c: Color,k: int,m: Dictionary) -> void:   # 库房、被服间
	shelf(s,-w/2+.1,w/2-.1,-d+.03,2.1,k)
	for i in 2:   # 布草车
		var z := -1.0-i*1.1
		if z< -d+1.2: break
		s.solid_box(-w/2+.1,.2,z-.4,-w/2+.75,.95,z+.4,Shaper.CLOTH,[Color("3f8f86"),Color("8fa9b4")][i])
		s.box(-w/2+.08,.93,z-.42,-w/2+.77,.98,z+.42,Shaper.CHROME,ALU)
		for j in 4: s.ell(Vector3(-w/2+.25+(j%2)*.3,1.0,z-.2+(j/2)*.4),Vector3(.18,.1,.2),10,6,Shaper.CLOTH,SHEET)
	if d>3.4:
		Art._oxygen(s,w/2-.25,-1.5)
		Art._oxygen(s,w/2-.25,-1.85)

static func toilet(s: Shaper,w: float,d: float,h: float,c: Color,k: int,m: Dictionary) -> void:
	s.box(-w/2,F,-d,w/2,F+.004,0,Shaper.FLOOR_TILE,Color("aebbbc"))
	var n := clampi(floori((d-1.7)/1.05),1,4)
	for i in n:
		var z := -d+.03+i*1.05
		s.solid_box(w/2-1.5,F+.12,z+1.0,w/2,2.0,z+1.04,Shaper.GLOSS,Color("9fc0bd"))
		s.box(w/2-1.52,F+.12,z+.04,w/2-1.48,2.0,z+.2,Shaper.GLOSS,Color("9fc0bd"))
		s.box(w/2-1.52,F+.12,z+.88,w/2-1.48,2.0,z+1.04,Shaper.GLOSS,Color("9fc0bd"))
		s.at(w/2-1.5,0,z+.2,.12 if i%2 else -1.25)   # 门扇，有的掩着有的开着
		s.box(-.02,F+.14,0,.02,1.98,.67,Shaper.GLOSS,Color("c9dcd9"))
		s.box(-.035,1.0,.55,.035,1.05,.63,Shaper.CHROME,ALU)
		s.pop()
		_closet(s,w/2-.45,z+.5,PI/2)
		m.use.append([Vector3(w/2-.58,F+.43,z+.5),Vector3(.65,.62,.5),"上厕所","如厕"])
	basin(s,-w/2+.02,-1.1,PI/2,m)
	if d>3.2: basin(s,-w/2+.02,-2.2,PI/2,m)

# ───────── 敞开的地方 ─────────
static func station(s: Shaper,w: float,d: float,h: float,c: Color,k: int,m: Dictionary) -> void:
	var half := minf(w/2-1.0,2.6)
	counter(s,-half,half,-1.5,c,m,"护士",2 if half>1.7 else 1)
	for q: float in [-1.0,1.0]:
		s.solid_box(q*half-.04,F,-2.9,q*half+.04,1.02,-1.5,Shaper.GLOSS,Color("eef0eb"))
	var z := -minf(d,4.6)
	s.wall_x(-half-.2,half+.2,z,.14,F,2.3,[],Shaper.VENEER,OAK)
	Parts.lit(s,-half-.2,2.3,z-.08,half+.2,2.34,z+.09,Color("fff0d2"),1.3)
	s.box(-half,1.05,z+.07,-.2,2.0,z+.09,Shaper.PAINT,Color("f6f6f2"))   # 白板：几床谁管
	for r in 4: for i in 6: s.box(-half+.08+i*(half-.3)/6,1.15+r*.2,z+.09,-half+.02+(i+1)*(half-.3)/6,1.3+r*.2,z+.093,Shaper.PLAIN,[c.lerp(Color.WHITE,.5),Color("f3d9a0"),Color("e8b0a8"),Color("dfe6e4")][(i*3+r*2)%4])
	for r in 3: for i in 5: s.box(.2+i*.3,1.1+r*.3,z+.07,.45+i*.3,1.34+r*.3,z+.16,Shaper.GLOSS,[c,BLUE,Color("d79545")][(i+r)%3])   # 病历夹
	m.use.append([Vector3(0,.95,-1.4),Vector3(half*2,.8,.8),"问护士站","问询"])
	if d>6.2:
		for x: float in [-1.6,1.6]: bench(s,x,z-1.0,PI,4,c,m)
		plant(s,-w/2+.5,-d+.5,1.4)
		plant(s,w/2-.5,-d+.5,1.4)
	Art.water(s,w/2-1.2,-d+.5) if w>8 and d>6.2 else null
	if w>8 and d>6.2: m.use.append([Vector3(w/2-1.2,F,-d+.5),Vector3(2.2,1.9,.9),"接杯温水","喝水"])

static func waiting(s: Shaper,w: float,d: float,h: float,c: Color,k: int,m: Dictionary) -> void:
	var rows := clampi(floori((d-1.0)/1.7),1,4)
	var n := clampi(floori((w-1.2)/.62),2,5)
	var sets := maxi(1,floori(w/(n*.62+1.0)))
	for r in rows:
		for i in sets: bench(s,-w/2+(i+.5)*w/sets,-d+.8+r*1.55,PI,n,c,m)
	plant(s,-w/2+.35,-d+.4,1.3)
	plant(s,w/2-.35,-d+.4,1.1)
	Art.poster(s,-w/2,-d+2.0,1,k,1.35,1.0,1.35)
	Art.poster(s,w/2,-d+2.0,-1,k+2,1.35,1.0,1.35)

static func hall(s: Shaper,w: float,d: float,h: float,c: Color,k: int,m: Dictionary) -> void:   # 一楼大厅，外头的大门在 z=-d
	s.box(-1.4,F,-d+.1,1.4,F+.012,-d+1.8,Shaper.CORRUGATED,Color("3f4749"))
	s.box(-.06,F,-d+1.8,.06,F+.003,0,Shaper.PLAIN,c)
	# 导诊台，圆的
	var o := Vector3(0,F,-d*.46)
	s.lathe(o,[[1.0,0],[1.05,.1],[1.05,.98],[1.16,1.0],[1.16,1.05],[.8,1.05],[.8,.98]],40,Shaper.GLOSS,Color("eef0eb"))
	s.lathe(o,[[1.06,.36],[1.07,.38],[1.07,.8],[1.06,.82]],40,Shaper.VENEER,OAK)
	s.col(-1.05,F,o.z-.75,1.05,1.1,o.z+.75)
	s.col(-.75,F,o.z-1.05,.75,1.1,o.z+1.05)
	Art.monitor(s,-.5,1.1,o.z-.85,1)
	s.tube(Vector3(.9,1.1,o.z-.2),Vector3(.9,1.55,o.z-.2),.015,.015,8,Shaper.CHROME,ALU)
	Parts.lit(s,.72,1.5,o.z-.24,1.08,1.72,o.z-.22,c,.8,Shaper.SCREEN)
	m.staff.append([Vector3(.0,F,o.z),0.0,"护士"])
	m.use.append([o,Vector3(2.3,1.4,2.3),"问导诊台","问询"])
	for q: float in [-1.0,1.0]:
		if w>9:
			for i in 2: bench(s,q*(w/2-1.7),-d+1.7+i*1.7,PI if d<6 else (PI/2 if q>0 else -PI/2) if i>5 else PI,4,c,m)
		Art.planter(s,q*(2.4 if w<9 else 3.2),-d+1.1)
	if w>9:
		Art.water(s,w/2-2.4,-.75)
		m.use.append([Vector3(w/2-2.4,F,-.75),Vector3(2.2,1.9,.9),"接杯温水","喝水"])
		for i in 3:
			s.at(-w/2+.95+i*.9,0,-1.2,PI)   # 自助机，背靠背站在走廊边上
			s.at(0,0,-9.6)
			Art.kiosk(s,0,c)
			s.pop()
			s.pop()
			m.use.append([Vector3(-w/2+.95+i*.9,F,-1.2),Vector3(.7,1.8,.7),"用自助机","自助"])
