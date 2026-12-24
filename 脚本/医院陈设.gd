extends RefCounted
## 附属医院里头的模型：大厅、诊室和各科的家什。只管画，人和流程在 附属医院.gd。
## 坐标都是医院自己的：诊室第 i 间中线 x = i*6-21，门在 z=-1，后墙 z=-10；大厅 z 从 -1 到 10。
const Parts := preload("res://脚本/楼房细部.gd")
const WHITE := Color("f3f2e9")
const GREEN := Color("12777a")
const BLUE := Color("324e62")
const RED := Color("bb3946")
const MINT := Color("a7d7ce")
const ALU := Color("c9ced0")
const DARK := Color("3a4145")
const OAK := Color("c9a57c")
const LAMP := Color("f6f9ff")
const TOP := 3.62   ## 吊顶多高

## 候诊椅：[椅排中点 x, z]，一排五座，一座 0.62 米宽。坐的位置由 chair() 算，改这里两边一起变
## 第三个数是所在楼面多高，不写就是一楼；最后两排在二楼回廊上，看得见整个大厅
const BENCHES := [[-13.7,4.0],[-17.9,4.0],[-13.7,7.0],[-17.9,7.0],[13.7,4.0],[17.9,4.0],[13.7,7.0],[17.9,7.0],[-3.0,-.35,4.0],[3.0,-.35,4.0]]
const PITCH := .66
static func floor_of(bench: int) -> float: return BENCHES[bench][2] if BENCHES[bench].size()>2 else .08
static func chair(bench: int,i: int) -> Vector3: return Vector3(BENCHES[bench][0]+(i-2)*PITCH,floor_of(bench),BENCHES[bench][1]-.02)

# ───────── 屋子 ─────────
## 吊顶：矿棉板带龙骨，格栅灯嵌在里头。板子自己带一点亮，不然背着天光是黑的
static func ceiling(s: Shaper,x0: float,z0: float,x1: float,z1: float,lamps: Array) -> void:
	Parts.lit(s,x0,TOP,z0,x1,TOP+.03,z1,Color("f1f0ea"),.5)
	var n := roundi((x1-x0)/1.2)
	for i in range(1,n): s.box(lerpf(x0,x1,float(i)/n)-.012,TOP-.008,z0,lerpf(x0,x1,float(i)/n)+.012,TOP,z1,Shaper.PLAIN,Color("b9bdba"))
	n = roundi((z1-z0)/1.2)
	for i in range(1,n): s.box(x0,TOP-.008,lerpf(z0,z1,float(i)/n)-.012,x1,TOP,lerpf(z0,z1,float(i)/n)+.012,Shaper.PLAIN,Color("b9bdba"))
	for q: Vector2 in lamps:
		s.box(q.x-.64,TOP-.03,q.y-.34,q.x+.64,TOP-.005,q.y+.34,Shaper.GLOSS,ALU)
		Parts.lit(s,q.x-.58,TOP-.036,q.y-.28,q.x+.58,TOP-.01,q.y+.28,LAMP,1.7)

## 朝里的一面墙，贴墙裙和踢脚。面朝 n：1 朝 +，-1 朝 -；along 是墙沿着哪根轴
static func skirt(s: Shaper,along_x: bool,at: float,a: float,b: float,n: float,tint: Color,rail := true) -> void:
	var put := func(y0: float,y1: float,d: float,mat: int,c: Color) -> void:
		var lo := minf(at,at+n*d)
		var hi := maxf(at,at+n*d)
		if along_x: s.box(a,y0,lo,b,y1,hi,mat,c)
		else: s.box(lo,y0,a,hi,y1,b,mat,c)
	put.call(.08,1.32,.012,Shaper.PAINT,tint.lerp(Color("f4f3ec"),.72))
	put.call(1.32,1.36,.018,Shaper.GLOSS,tint.lerp(Color.WHITE,.25))
	put.call(.08,.2,.022,Shaper.GLOSS,Color("7c878a"))
	if not rail: return
	put.call(.86,.98,.075,Shaper.GLOSS,tint.lerp(OAK,.45))   # 扶手，也防推床蹭墙
	put.call(.885,.955,.02,Shaper.METAL,ALU)

## 诊室的门：门套、吊轨、门上的科室牌。门扇会动，见 leaf()
static func door(s: Shaper,x: float,tint: Color) -> void:
	for k: float in [-1.0,1.0]: s.box(x+k*1.0-.06,.08,-1.1,x+k*1.0+.06,2.6,-.9,Shaper.GLOSS,WHITE)
	s.box(x-1.06,2.5,-1.1,x+1.06,2.6,-.9,Shaper.GLOSS,WHITE)
	s.box(x-2.08,2.58,-.92,x+2.08,2.68,-.74,Shaper.GLOSS,ALU)   # 吊轨
	Parts.lit(s,x-1.5,2.74,-.9,x+1.5,3.28,-.82,tint,.62,Shaper.SCREEN)
	s.box(x-1.53,2.71,-.92,x+1.53,2.74,-.8,Shaper.CHROME,ALU)
	s.box(x-1.53,3.28,-.92,x+1.53,3.31,-.8,Shaper.CHROME,ALU)
	s.box(x+1.09,1.18,-.92,x+1.17,1.32,-.905,Shaper.GLOSS,DARK)   # 门边的刷卡器

## 一扇诊室门，宽一米，门板左边在原点。k 是把手在哪边：1 右 -1 左
static func leaf(s: Shaper,k: float) -> void:
	s.box(0,.1,0,1.0,2.58,.045,Shaper.VENEER,OAK.lightened(.06))
	for z in [[-.004,0.0],[.045,.051]]: s.box(0,.1,z[0],1.0,.4,z[1],Shaper.METAL,ALU)
	s.box(.3,1.2,-.006,.7,2.15,.051,Shaper.GLOSS,Color("8fb3ba"))
	for q in [[.27,.3],[.7,.73]]: s.box(q[0],1.17,-.01,q[1],2.18,.055,Shaper.GLOSS,ALU)
	for y: float in [1.17,2.15]: s.box(.27,y,-.01,.73,y+.03,.055,Shaper.GLOSS,ALU)
	var x := .88 if k>0 else .12
	s.tube(Vector3(x,.92,.1),Vector3(x,1.42,.1),.016,.016,10,Shaper.CHROME,ALU,true)
	for y: float in [.98,1.36]: s.tube(Vector3(x,y,.045),Vector3(x,y,.1),.01,.01,8,Shaper.CHROME,ALU)

## 玻璃自动门的一扇，宽 w
static func glass_leaf(s: Shaper,w: float,h: float) -> void:
	s.glass(Vector3(0,.12,0),Vector3(w,.12,0),Vector3(w,h,0),Vector3(0,h,0),Vector3.BACK)
	for x: float in [0,w-.05]: s.box(x,.1,-.025,x+.05,h,.025,Shaper.CHROME,ALU)
	for y: float in [.1,h-.08]: s.box(0,y,-.03,w,y+.08,.03,Shaper.CHROME,ALU)
	s.box(.05,1.05,-.004,w-.05,1.15,.004,Shaper.GLOSS,MINT)
	s.tube(Vector3(w/2,1.4,-.005),Vector3(w/2,1.4,.005),.12,.12,20,Shaper.GLOSS,GREEN,true)

## 透光的磨砂窗，外头天黑它也暗下来
static func window(s: Shaper,x0: float,x1: float,y0: float,y1: float,z: float,n: float) -> void:
	var q := func(a: float,b: float,c: float,d: float,k: float,mat: int,col: Color) -> void: s.box(a,c,minf(z,z+n*k),b,d,maxf(z,z+n*k),mat,col)
	q.call(x0,x1,y0,y1,.02,Shaper.FROST,Color("eef4f6"))
	for x: float in [x0,(x0+x1)/2,x1]: q.call(x-.03,x+.03,y0,y1,.06,Shaper.GLOSS,WHITE)
	for y: float in [y0,y1]: q.call(x0-.03,x1+.03,y-.03,y+.03,.07,Shaper.GLOSS,WHITE)
	q.call(x0-.08,x1+.08,y0-.08,y0-.03,.16,Shaper.QUARTZ,WHITE)

# ───────── 家什 ─────────
static func monitor(s: Shaper,x: float,y: float,z: float,front: float) -> void:
	s.box(x-.11,y,z-.08,x+.11,y+.012,z+.08,Shaper.GLOSS,DARK)
	s.box(x-.02,y,z-.015,x+.02,y+.16,z+.015,Shaper.GLOSS,DARK)
	s.box(x-.27,y+.12,z-.016,x+.27,y+.46,z+.016,Shaper.GLOSS,DARK)
	Parts.lit(s,x-.255,y+.137,minf(z+front*.016,z+front*.018),x+.255,y+.445,maxf(z+front*.016,z+front*.018),Color("a9d4dc"),.8,Shaper.SCREEN)

static func keyboard(s: Shaper,x: float,y: float,z: float) -> void:
	s.box(x-.2,y,z-.065,x+.2,y+.016,z+.065,Shaper.GLOSS,DARK)
	for r in 4: s.box(x-.185,y+.016,z-.054+r*.028,x+.185,y+.021,z-.033+r*.028,Shaper.PLAIN,Color("dfe2e0"))
	s.ell(Vector3(x+.3,y+.012,z),Vector3(.03,.016,.05),10,5,Shaper.GLOSS,DARK)

## 医生的办公桌：木台面、抽屉柜，屏幕朝着医生，桌上摊着病历
static func desk(s: Shaper,x: float,z: float,tint: Color) -> void:
	s.col(x-1.1,.08,z-.4,x+1.1,.84,z+.4)
	s.box(x-1.12,.79,z-.42,x+1.12,.83,z+.42,Shaper.VENEER,OAK)
	s.box(x-1.12,.78,z+.42,x+1.12,.835,z+.43,Shaper.GLOSS,tint)
	s.box(x-1.08,.2,z+.3,x+1.08,.79,z+.33,Shaper.GLOSS,WHITE)
	s.box(x-1.08,.2,z+.33,x+1.08,.28,z+.336,Shaper.GLOSS,tint)
	for k: float in [-1.0,1.0]: s.box(x+k*1.06-.03,.08,z-.38,x+k*1.06+.03,.79,z+.38,Shaper.GLOSS,WHITE)
	s.box(x-1.03,.12,z-.36,x-.6,.78,z+.28,Shaper.GLOSS,Color("e4e6e2"))
	for i in 3: s.box(x-.9,.62-i*.22,z-.375,x-.73,.64-i*.22,z-.36,Shaper.CHROME,ALU)
	monitor(s,x-.68,.83,z-.02,-1)
	keyboard(s,x-.62,.83,z-.24)
	s.at(x+.34,.83,z+.12,.12)   # 病历夹和笔
	s.box(-.16,0,-.22,.16,.012,.22,Shaper.GLOSS,BLUE)
	s.box(-.145,.012,-.2,.145,.016,.18,Shaper.PLAIN,Color("fbfaf4"))
	for i in 7: s.box(-.12,.016,-.15+i*.045,.12-.05*(i%3),.0165,-.142+i*.045,Shaper.PLAIN,Color("8b9499"))
	s.box(-.05,.012,-.22,.05,.028,-.19,Shaper.CHROME,ALU)
	s.tube(Vector3(.2,.01,-.1),Vector3(.23,.01,.05),.005,.005,6,Shaper.GLOSS,RED,true)
	s.pop()
	s.tube(Vector3(x+.86,.83,z-.12),Vector3(x+.86,.94,z-.12),.038,.042,14,Shaper.GLOSS,tint,false)
	for i in 4: s.tube(Vector3(x+.85+i*.008,.84,z-.13+i*.006),Vector3(x+.83+i*.022,1.0,z-.15+i*.02),.004,.004,6,Shaper.GLOSS,[RED,BLUE,DARK,GREEN][i],true)
	s.tube(Vector3(x+.86,.83,z+.2),Vector3(x+.86,1.0,z+.2),.035,.03,14,Shaper.GLOSS,Color("e8eef0"),true)   # 洗手液
	s.path([Vector3(x+.86,1.0,z+.2),Vector3(x+.86,1.05,z+.2),Vector3(x+.86,1.05,z+.26)],.007,6,Shaper.GLOSS,WHITE)

static func stool(s: Shaper,x: float,z: float,c: Color) -> void:
	s.tube(Vector3(x,.46,z),Vector3(x,.53,z),.19,.18,24,Shaper.CLOTH,c,true)
	s.tube(Vector3(x,.43,z),Vector3(x,.46,z),.17,.19,24,Shaper.CHROME,ALU,true)
	s.tube(Vector3(x,.14,z),Vector3(x,.43,z),.022,.022,10,Shaper.CHROME,ALU)
	for i in 5:
		var d := Vector3(cos(i*TAU/5),0,sin(i*TAU/5))
		s.tube(Vector3(x,.17,z),Vector3(x,.13,z)+d*.21,.016,.012,8,Shaper.CHROME,ALU)
		s.ell(Vector3(x,.105,z)+d*.21,Vector3.ONE*.025,8,5,Shaper.GLOSS,DARK)
	s.col(x-.17,.08,z-.17,x+.17,.53,z+.17)

## 病床：床架、脚轮、摇把、分段床垫、枕头、叠好的被子、护栏和床头床尾板。头朝 -z，床面 0.84 高（产床上的娃娃躺在这个高度）
static func bed(s: Shaper,x: float,z: float,tint: Color,quilt := true) -> void:
	s.at(x,0,z)
	s.col(-.58,.08,-1.12,.58,.84,1.12)
	for a: float in [-.46,.46]:
		for b: float in [-.92,.92]:
			s.tube(Vector3(a,.1,b),Vector3(a,.44,b),.022,.022,8,Shaper.GLOSS,Color("dfe3e1"))
			s.tube(Vector3(a-.018,.14,b),Vector3(a+.018,.14,b),.06,.06,16,Shaper.GLOSS,DARK,true)
		s.box(a-.03,.42,-1.08,a+.03,.5,1.08,Shaper.GLOSS,Color("dfe3e1"))
	s.box(-.4,.24,-.8,.4,.27,.8,Shaper.GLOSS,Color("cfd5d3"))
	s.box(-.56,.5,-1.1,.56,.6,1.1,Shaper.GLOSS,WHITE)
	for q in [[-1.1,-.36],[-.34,.3],[.32,1.1]]: s.box(-.55,.6,q[0],.55,.82,q[1],Shaper.CLOTH,Color("eef1ee"))
	s.box(-.565,.72,-1.105,.565,.84,1.105,Shaper.CLOTH,Color("f6f6f1"))   # 床单
	s.ell(Vector3(0,.88,-.82),Vector3(.36,.075,.2),20,10,Shaper.CLOTH,Color("ffffff"))
	if quilt:
		s.box(-.585,.7,.12,.585,.885,1.09,Shaper.CLOTH,tint.lerp(Color.WHITE,.5))
		s.box(-.59,.72,.12,.59,.895,.36,Shaper.CLOTH,Color("fbfbf7"))
	for e in [[-1.17,1.12],[1.12,.98]]:
		s.box(-.52,.42,e[0],.52,e[1],e[0]+.05,Shaper.GLOSS,Color("f2f2ec"))
		s.box(-.4,e[1]-.22,e[0]-.004,.4,e[1]-.08,e[0]+.054,Shaper.GLOSS,tint.lerp(Color.WHITE,.2))
	s.box(-.12,.62,1.17,.12,.9,1.178,Shaper.PLAIN,Color("fbfaf4"))   # 床尾卡
	for k: float in [-1.0,1.0]:
		for y: float in [.92,1.06]: s.tube(Vector3(k*.6,y,-.72),Vector3(k*.6,y,.12),.014,.014,8,Shaper.CHROME,ALU,true)
		for i in 5: s.tube(Vector3(k*.6,.6,-.7+i*.2),Vector3(k*.6,1.06,-.7+i*.2),.01,.01,6,Shaper.CHROME,ALU)
	s.pop()

## 床头设备带：氧气、负压、插座、呼叫铃，和一盏床头灯
static func bedhead(s: Shaper,x: float) -> void:
	s.box(x-.8,1.5,-9.86,x+.8,1.72,-9.79,Shaper.GLOSS,Color("e6e9e6"))
	s.box(x-.8,1.49,-9.86,x+.8,1.505,-9.785,Shaper.CHROME,ALU)
	for i in 3: s.tube(Vector3(x-.6+i*.2,1.61,-9.79),Vector3(x-.6+i*.2,1.61,-9.755),.035,.03,14,Shaper.GLOSS,[Color("3f8f5a"),Color("d8b13c"),BLUE][i],true)
	for i in 2: s.box(x+.1+i*.2,1.55,-9.79,x+.24+i*.2,1.67,-9.784,Shaper.PLAIN,WHITE)
	Parts.lit(s,x+.58,1.57,-9.79,x+.64,1.63,-9.775,RED,1.2)
	Parts.lit(s,x-.7,1.78,-9.86,x+.7,1.84,-9.77,Color("fff3dc"),1.0)

## 监护仪：立在带轮的架子上
static func vitals(s: Shaper,x: float,z: float) -> void:
	for i in 4:
		var d := Vector3(cos(i*PI/2+.7),0,sin(i*PI/2+.7))*.24
		s.tube(Vector3(x,.16,z),Vector3(x,.13,z)+d,.016,.013,8,Shaper.GLOSS,ALU)
		s.ell(Vector3(x,.11,z)+d,Vector3.ONE*.03,8,5,Shaper.GLOSS,DARK)
	s.tube(Vector3(x,.14,z),Vector3(x,1.3,z),.02,.02,10,Shaper.CHROME,ALU)
	s.box(x-.2,.86,z-.1,x+.2,1.0,z+.12,Shaper.GLOSS,Color("e2e5e2"))
	s.box(x-.25,1.3,z-.07,x+.25,1.7,z+.07,Shaper.GLOSS,Color("e8eae6"))
	s.box(x-.232,1.343,z+.07,x+.232,1.677,z+.073,Shaper.GLOSS,DARK)   # 屏幕是活的，见 着色器/监护仪.gdshader
	s.path([Vector3(x-.2,1.4,z+.02),Vector3(x-.34,1.15,z+.05),Vector3(x-.3,.95,z+.3)],.007,6,Shaper.GLOSS,DARK)

static func _uv(k: float) -> PackedVector2Array:
	var u := Vector2(k,0)
	return PackedVector2Array([u,u,u,u])

static func drip(s: Shaper,x: float,z: float) -> void:
	for i in 5:
		var d := Vector3(cos(i*TAU/5),0,sin(i*TAU/5))*.26
		s.tube(Vector3(x,.17,z),Vector3(x,.12,z)+d,.013,.011,8,Shaper.CHROME,ALU)
		s.ell(Vector3(x,.105,z)+d,Vector3.ONE*.026,8,5,Shaper.GLOSS,DARK)
	s.tube(Vector3(x,.14,z),Vector3(x,2.12,z),.013,.011,10,Shaper.CHROME,ALU)
	for k: float in [-1.0,1.0]: s.path([Vector3(x,2.1,z),Vector3(x+k*.14,2.12,z),Vector3(x+k*.16,2.07,z)],.006,6,Shaper.CHROME,ALU)
	s.ell(Vector3(x+.16,1.9,z),Vector3(.065,.12,.025),14,8,Shaper.GLOSS,Color("dceef2"))
	s.box(x+.12,1.87,z+.024,x+.2,1.94,z+.027,Shaper.PLAIN,WHITE)
	s.tube(Vector3(x+.16,1.7,z),Vector3(x+.16,1.78,z),.014,.014,10,Shaper.GLOSS,Color("eaf6f8"),true)
	s.path([Vector3(x+.16,1.7,z),Vector3(x+.15,1.3,z+.04),Vector3(x-.05,1.0,z+.08),Vector3(x-.3,.93,z+.1)],.004,6,Shaper.GLOSS,Color("e6f0f2"))

## 隔帘：吊轨上一褶一褶收着
static func curtain(s: Shaper,x: float,z0: float,z1: float,c: Color,gather := 1.0) -> void:
	s.box(x-.018,3.05,z0,x+.018,3.09,z1,Shaper.GLOSS,ALU)
	for z: float in [z0+.1,(z0+z1)/2,z1-.1]: s.tube(Vector3(x,3.09,z),Vector3(x,TOP,z),.008,.008,6,Shaper.CHROME,ALU)
	var n := 34
	var last := Vector3(x,0,z0)
	for i in range(1,n+1):
		var p := Vector3(x+sin(i*1.35)*.055,0,z0+gather*i/n)
		var w := Vector3((p.z-last.z),0,-(p.x-last.x)).normalized()
		for q in [[.35,2.62,c],[2.62,3.04,Color("f4f6f2")]]:
			s.quad(last+Vector3.UP*q[0],p+Vector3.UP*q[0],p+Vector3.UP*q[1],last+Vector3.UP*q[1],w,Shaper.CLOTH,q[2])
			s.quad(last+Vector3.UP*q[0],p+Vector3.UP*q[0],p+Vector3.UP*q[1],last+Vector3.UP*q[1],-w,Shaper.CLOTH,q[2])
		last = p

## 器械车：抽屉、台面上的托盘瓶罐、推把
static func cart(s: Shaper,x: float,z: float,c: Color) -> void:
	s.col(x-.42,.08,z-.28,x+.42,1.0,z+.28)
	for a: float in [-.36,.36]:
		for b: float in [-.22,.22]: s.ell(Vector3(x+a,.12,z+b),Vector3(.02,.045,.045),8,6,Shaper.GLOSS,DARK)
	s.box(x-.42,.17,z-.27,x+.42,.93,z+.25,Shaper.GLOSS,Color("eceee9"))
	for j in 4:
		s.box(x-.39,.2+j*.18,z+.25,x+.39,.36+j*.18,z+.268,Shaper.GLOSS,c)
		s.box(x-.14,.3+j*.18,z+.268,x+.14,.318+j*.18,z+.29,Shaper.CHROME,ALU)
	s.box(x-.44,.93,z-.29,x+.44,.96,z+.29,Shaper.GLOSS,WHITE)
	s.path([Vector3(x+.44,.8,z-.2),Vector3(x+.52,.86,z-.2),Vector3(x+.52,.86,z+.2),Vector3(x+.44,.8,z+.2)],.012,8,Shaper.CHROME,ALU)
	s.box(x-.36,.96,z-.12,x-.02,.985,z+.16,Shaper.CHROME,ALU)
	for i in 4: s.tube(Vector3(x-.31+i*.07,.99,z-.06),Vector3(x-.31+i*.07,.99,z+.1),.006,.004,6,Shaper.CHROME,ALU,true)
	for i in 3:
		s.tube(Vector3(x+.1+i*.1,.96,z-.12),Vector3(x+.1+i*.1,1.1,z-.12),.036,.036,14,Shaper.GLOSS,[Color("8a5a2e"),Color("dfe9ea"),Color("3f7f96")][i],true)
		s.tube(Vector3(x+.1+i*.1,1.1,z-.12),Vector3(x+.1+i*.1,1.13,z-.12),.022,.022,12,Shaper.GLOSS,WHITE,true)
	s.box(x+.08,.96,z+.04,x+.3,1.03,z+.18,Shaper.GLOSS,Color("9ec9dd"))   # 手套盒

## 靠墙的柜子：下半抽屉柜，上半玻璃门里码着东西
static func cabinet(s: Shaper,x0: float,x1: float,z: float,c: Color) -> void:
	s.col(x0,.08,z,x1,2.1,z+.42)
	s.box(x0,.08,z,x1,.16,z+.38,Shaper.GLOSS,DARK)
	s.box(x0,.16,z,x1,.95,z+.42,Shaper.GLOSS,WHITE)
	s.box(x0,.95,z,x1,.98,z+.44,Shaper.QUARTZ,Color("dfe2de"))
	s.box(x0,.98,z,x1,2.1,z+.03,Shaper.GLOSS,Color("dfe3e0"))
	for x: float in [x0,x1-.03]: s.box(x,.98,z,x+.03,2.1,z+.34,Shaper.GLOSS,WHITE)
	s.box(x0,2.07,z,x1,2.12,z+.36,Shaper.GLOSS,WHITE)
	var n := maxi(2,roundi((x1-x0)/.45))
	for i in n:
		var a := lerpf(x0,x1,float(i)/n)
		var b := lerpf(x0,x1,(i+1.0)/n)
		s.box(a+.01,.18,z+.42,b-.01,.93,z+.432,Shaper.GLOSS,c.lerp(Color.WHITE,.55))
		s.box((b-.06) if i%2==0 else (a+.04),.5,z+.432,(b-.04) if i%2==0 else (a+.06),.66,z+.45,Shaper.CHROME,ALU)
	for r in 3:
		var y := 1.0+r*.36
		s.box(x0+.03,y-.015,z+.03,x1-.03,y,z+.32,Shaper.GLOSS,Color("e9ece9"))
		_boxes(s,x0+.06,x1-.06,y,z+.1,.26,r)

## 一排高矮不一的药盒药瓶
static func _boxes(s: Shaper,x0: float,x1: float,y: float,z: float,most: float,seed_id: int) -> void:
	var x := x0
	var i := seed_id*7
	while x<x1-.1:
		var k := absi(hash([seed_id,i]))
		var w := .06+.012*(k%6)
		var h := most*(.45+.07*(k/7%7))
		var c: Color = [Color("f4f3ee"),Color("f4f3ee"),Color("7fb7c4"),Color("d9776f"),Color("e6c67a"),Color("8fbf9a"),Color("6f8fb8")][k/50%7]
		if k%5==0:
			s.tube(Vector3(x+.035,y,z+.06),Vector3(x+.035,y+h*.75,z+.06),.032,.032,12,Shaper.GLOSS,Color("9a6233") if k%2 else WHITE,true)
			s.tube(Vector3(x+.035,y+h*.75,z+.06),Vector3(x+.035,y+h*.9,z+.06),.026,.026,12,Shaper.GLOSS,WHITE,true)
			w = .07
		else:
			s.box(x,y,z,x+w,y+h,z+.14,Shaper.PAINT,c)
			s.box(x+.008,y+h*.35,z+.14,x+w-.008,y+h*.6,z+.1415,Shaper.PLAIN,c.darkened(.4) if c.v>.9 else WHITE)
		x += w+.012
		i += 1

static func plant(s: Shaper,x: float,z: float,h := 1.3) -> void:
	s.col(x-.2,.08,z-.2,x+.2,.5,z+.2)
	s.tube(Vector3(x,.08,z),Vector3(x,.5,z),.17,.23,20,Shaper.CERAMIC,Color("e9e7de"),false)
	s.tube(Vector3(x,.45,z),Vector3(x,.46,z),.21,.21,20,Shaper.SOIL,Color("4a382a"),true)
	for i in 15:
		var a := i*2.4
		s.blade(Vector3(x+cos(a)*.06,.46,z+sin(a)*.06),a,h*(.55+.03*(i%6)),.12,1.35+.05*(i%5),.4,Color("47793f") if i%3 else Color("5f9150"),0.0,5)

# ───────── 大厅 ─────────
static func benches(s: Shaper) -> void:
	for b in BENCHES.size():
		var x: float = BENCHES[b][0]
		var z: float = BENCHES[b][1]
		s.at(0,floor_of(b)-.08,0)
		s.box(x-1.66,.34,z-.06,x+1.66,.4,z+.02,Shaper.CHROME,ALU)
		for k: float in [-1.3,0.0,1.3]:
			s.box(x+k-.025,.12,z-.04,x+k+.025,.36,z+.0,Shaper.CHROME,ALU)
			s.box(x+k-.03,.08,z-.3,x+k+.03,.12,z+.27,Shaper.CHROME,ALU)
		for i in 5:
			var c := chair(b,i).x
			# 座面和靠背是一整片弯过来的冲孔钢板
			var pts := [Vector2(.24,.485),Vector2(.2,.5),Vector2(-.12,.47),Vector2(-.2,.5),Vector2(-.25,.62),Vector2(-.33,.96)]
			for j in pts.size()-1:
				var p: Vector2 = pts[j]
				var q: Vector2 = pts[j+1]
				var d := (q-p).normalized()
				var n := Vector3(0,-d.x,d.y)
				for side in 2:
					var o := n*(.018 if side==0 else 0.0)
					s.quad(Vector3(c-.28,p.y,z+p.x)+o,Vector3(c+.28,p.y,z+p.x)+o,Vector3(c+.28,q.y,z+q.x)+o,Vector3(c-.28,q.y,z+q.x)+o,n if side==0 else -n,Shaper.GLOSS,Color("b9c6cb") if side==0 else ALU)
			s.box(c-.23,.515,z-.13,c+.23,.53,z+.18,Shaper.CLOTH,GREEN)
			s.quad(Vector3(c-.23,.64,z-.232),Vector3(c+.23,.64,z-.232),Vector3(c+.23,.9,z-.293),Vector3(c-.23,.9,z-.293),Vector3(0,.23,.97),Shaper.CLOTH,GREEN)
		for i in 6:
			var a := x+(i-2.5)*PITCH
			s.path([Vector3(a,.4,z+.0),Vector3(a,.7,z-.12),Vector3(a,.7,z+.16)],.014,8,Shaper.CHROME,ALU)
		s.col(x-1.66,.08,z-.3,x+1.66,.5,z+.24)
		s.col(x-1.66,.5,z-.34,x+1.66,.95,z-.24)
		s.pop()

## 服务台：石材台面、发光的腰线、里外两层，台上电脑和叫号器
static func counter(s: Shaper,x: float,z: float,c: Color) -> void:
	s.col(x-1.1,.08,z-.4,x+1.1,1.05,z+.4)
	s.box(x-1.05,.08,z-.34,x+1.05,.18,z+.34,Shaper.GLOSS,DARK)
	s.box(x-1.1,.18,z+.1,x+1.1,1.0,z+.4,Shaper.GLOSS,Color("eef0eb"))
	for k: float in [-1.0,1.0]: s.box(x+k*1.07-.03,.18,z-.38,x+k*1.07+.03,1.0,z+.38,Shaper.GLOSS,Color("eef0eb"))
	s.box(x-1.09,.42,z+.4,x+1.09,.88,z+.412,Shaper.VENEER,OAK)
	s.box(x-1.09,.42,z+.412,x+1.09,.46,z+.42,Shaper.GLOSS,c)
	Parts.lit(s,x-1.09,.2,z+.4,x+1.09,.225,z+.41,c.lerp(Color.WHITE,.4),1.3)
	s.box(x-1.16,1.0,z+.06,x+1.16,1.05,z+.46,Shaper.QUARTZ,WHITE)
	s.box(x-1.05,.74,z-.4,x+1.05,.77,z+.1,Shaper.VENEER,OAK)
	monitor(s,x-.62,.77,z-.1,-1)
	keyboard(s,x-.55,.77,z-.28)
	s.box(x+.62,1.05,z+.16,x+.86,1.09,z+.36,Shaper.GLOSS,DARK)   # 扫码的小台子
	Parts.lit(s,x+.65,1.09,z+.19,x+.83,1.094,z+.33,Color("9fe0c0"),.7,Shaper.SCREEN)

## 挂号台背后的形象墙
static func backdrop(s: Shaper) -> void:
	s.solid_box(-6.4,.08,2.62,-1.9,2.24,2.8,Shaper.VENEER,OAK)
	for i in 34: s.box(-6.36+i*.132,.1,2.8,-6.29+i*.132,1.6,2.83,Shaper.VENEER,OAK.darkened(.12) if i%2 else OAK)
	s.box(-6.4,1.62,2.8,-1.9,1.65,2.835,Shaper.GLOSS,GREEN)
	Parts.lit(s,-6.42,2.24,2.6,-1.88,2.28,2.82,Color("fff0d2"),1.3)
	for q in [[-.06,-.2,.06,.2],[-.2,-.06,.2,.06]]: Parts.lit(s,-5.85+q[0],1.95+q[1],2.8,-5.85+q[2],1.95+q[3],2.84,RED,.9,Shaper.SCREEN)

## 药房背后的药柜，五层码满
static func pharmacy(s: Shaper) -> void:
	s.col(2.2,.08,2.45,6.2,2.24,2.9)
	s.box(2.2,.08,2.45,6.2,2.24,2.5,Shaper.GLOSS,Color("e6ebe8"))
	for i in 5: s.box(2.2+i*.985,.08,2.45,2.24+i*.985,2.24,2.9,Shaper.GLOSS,WHITE)
	for r in 5:
		var y := .16+r*.4
		s.box(2.2,y-.025,2.5,6.18,y,2.9,Shaper.GLOSS,WHITE)
		s.box(2.2,y-.03,2.9,6.18,y,2.908,Shaper.GLOSS,GREEN.lerp(Color.WHITE,.3))
		for i in 4: _boxes(s,2.28+i*.985,3.17+i*.985,y,2.68,.3,r*9+i)
	s.box(2.18,2.18,2.43,6.22,2.26,2.93,Shaper.GLOSS,GREEN)
	Parts.lit(s,2.2,2.16,2.86,6.2,2.18,2.92,Color("fff6e6"),1.4)

## 饮水服药处：矮台、饮水机、纸杯
static func water(s: Shaper,x: float,z: float) -> void:
	s.col(x-1.1,.08,z-.4,x+1.1,.92,z+.4)
	s.box(x-1.05,.08,z-.35,x+1.05,.16,z+.35,Shaper.GLOSS,DARK)
	s.box(x-1.1,.16,z-.4,x+1.1,.88,z+.4,Shaper.GLOSS,Color("eef0eb"))
	for i in 4: s.box(x-1.08+i*.545,.19,z+.4,x-.555+i*.545,.85,z+.412,Shaper.VENEER,OAK)
	s.box(x-1.14,.88,z-.42,x+1.14,.92,z+.44,Shaper.QUARTZ,WHITE)
	for k: float in [-.62,.0]:
		s.box(x+k-.2,.92,z-.3,x+k+.2,1.4,z+.12,Shaper.GLOSS,Color("dfe5e6"))
		s.box(x+k-.17,1.0,z+.12,x+k+.17,1.24,z+.122,Shaper.GLOSS,DARK)
		s.box(x+k-.16,.93,z+.12,x+k+.16,.96,z+.27,Shaper.METAL,ALU)
		for i in 2:
			s.tube(Vector3(x+k-.07+i*.14,1.2,z+.12),Vector3(x+k-.07+i*.14,1.2,z+.19),.014,.014,8,Shaper.CHROME,ALU,true)
			Parts.lit(s,x+k-.09+i*.14,1.3,z+.12,x+k-.05+i*.14,1.34,z+.125,[RED,Color("4c8fd8")][i],1.4)
		s.tube(Vector3(x+k,1.4,z-.09),Vector3(x+k,1.76,z-.09),.14,.14,24,Shaper.GLOSS,Color("a9d3e2"),true)
	for i in 3: s.tube(Vector3(x+.5+i*.13,.92,z+.05),Vector3(x+.5+i*.13,1.16+.05*(i%2),z+.05),.035,.045,14,Shaper.PAINT,WHITE,true)
	s.tube(Vector3(x+.9,.08,z+.62),Vector3(x+.9,.62,z+.62),.15,.17,20,Shaper.GLOSS,Color("7b868a"),false)

## 自助机，贴着前墙，屏幕朝里
static func kiosk(s: Shaper,x: float,c: Color) -> void:
	s.col(x-.36,.08,9.3,x+.36,1.8,9.88)
	s.box(x-.36,.08,9.4,x+.36,1.86,9.88,Shaper.GLOSS,Color("eef0ec"))
	s.box(x-.36,.08,9.385,x+.36,.3,9.4,Shaper.GLOSS,c)
	s.box(x-.32,.92,9.22,x+.32,.98,9.4,Shaper.GLOSS,c)
	Parts.lit(s,x-.28,1.1,9.385,x+.28,1.62,9.4,Color("bfe3ea"),.85,Shaper.SCREEN)
	for i in 6: Parts.lit(s,x-.23+(i%3)*.16,1.18+(i/3)*.17,9.38,x-.1+(i%3)*.16,1.31+(i/3)*.17,9.386,[c,Color("4c8fd8"),Color("e0a040")][i%3],.8,Shaper.SCREEN)
	s.box(x-.15,.72,9.385,x+.15,.76,9.4,Shaper.PLAIN,DARK)
	Parts.lit(s,x-.36,1.86,9.4,x+.36,2.1,9.88,c,.8,Shaper.SCREEN)

static func wheelchair(s: Shaper,x: float,z: float,yaw: float) -> void:
	s.at(x,.08,z,yaw)
	for k: float in [-1.0,1.0]:
		var last := Vector3.INF
		for i in 25:
			var a := i*TAU/24
			var p := Vector3(k*.29,.3+sin(a)*.29,.08+cos(a)*.29)
			if last.is_finite(): s.tube(last,p,.016,.016,6,Shaper.GLOSS,DARK)
			if i%3==0: s.tube(Vector3(k*.29,.3,.08),p,.003,.003,4,Shaper.CHROME,ALU)
			last = p
		s.path([Vector3(k*.24,.92,.3),Vector3(k*.24,.88,.18),Vector3(k*.24,.45,.16),Vector3(k*.24,.45,-.28),Vector3(k*.2,.12,-.42)],.013,8,Shaper.CHROME,ALU)
		s.path([Vector3(k*.24,.66,.17),Vector3(k*.24,.66,-.2),Vector3(k*.24,.45,-.24)],.012,8,Shaper.CHROME,ALU)
		s.box(k*.24-.03,.66,-.2,k*.24+.03,.69,.12,Shaper.GLOSS,DARK)
		s.tube(Vector3(k*.24-.012,.08,-.26),Vector3(k*.24+.012,.08,-.26),.075,.075,14,Shaper.GLOSS,DARK,true)
		s.box(minf(k*.05,k*.2),.1,-.52,maxf(k*.05,k*.2),.115,-.36,Shaper.GLOSS,DARK)
	s.box(-.23,.44,-.28,.23,.48,.15,Shaper.CLOTH,Color("2f5f86"))
	s.box(-.23,.48,.14,.23,.88,.17,Shaper.CLOTH,Color("2f5f86"))
	s.col(-.32,0,-.4,.32,.85,.36)
	s.pop()

## 地上的引导线：主线连八间诊室，到每间门口拐进去一小段，跟科室牌一个颜色
static func guides(s: Shaper,tints: Array) -> void:
	s.box(-22.6,.081,.72,22.6,.084,.86,Shaper.PLAIN,GREEN)
	s.box(-.07,.081,.86,.07,.084,9.6,Shaper.PLAIN,GREEN)
	for i in tints.size():
		var x := i*6-21.0
		s.box(x-.07,.0815,-.5,x+.07,.0845,.72,Shaper.PLAIN,tints[i])
		s.hexa([Vector3(x-.2,.081,-.5),Vector3(x+.2,.081,-.5),Vector3(x+.01,.081,-.78),Vector3(x-.01,.081,-.78),Vector3(x-.2,.0845,-.5),Vector3(x+.2,.0845,-.5),Vector3(x+.01,.0845,-.78),Vector3(x-.01,.0845,-.78)],Shaper.PLAIN,tints[i])

# ───────── 各科 ─────────
static func room(s: Shaper,i: int,x: float,tint: Color) -> void:
	match i:
		0:
			_bassinet(s,x+2.42,-8.9)
			_art(s,x,tint)
		1: _kids(s,x)
		2:
			cabinet(s,x+1.75,x+2.85,-9.88,tint)
			_scale(s,x+2.35,-4.5)
			_art(s,x,tint)
		3:
			_chart(s,x+2.3)
			_scale(s,x+2.35,-4.5)
			_heart(s,x+2.3,-2.9)
		4:
			cabinet(s,x+1.75,x+2.85,-9.88,tint)
			_xray(s,x)
			for j in 2: _crutch(s,x+2.62,-3.3-j*.32)
		5:
			cart(s,x+2.3,-4.6,RED)
			_shock(s,x+2.3,-4.6)
			_oxygen(s,x+2.6,-3.2)
			cabinet(s,x+1.75,x+2.85,-9.88,tint)
		6:
			cart(s,x+2.3,-3.0,MINT)
			_lamps(s,x)
			_gas(s,x-1.9,-3.4)
			_tray(s,x+1.15,-4.4)
		7:
			bed(s,x+2.25,-4.4,tint)
			drip(s,x+1.42,-5.2)
			_art(s,x,tint)

static func _bassinet(s: Shaper,x: float,z: float) -> void:
	s.col(x-.3,.08,z-.45,x+.3,1.0,z+.45)
	for a: float in [-.24,.24]:
		for b: float in [-.36,.36]: s.tube(Vector3(x+a,.1,z+b),Vector3(x+a,.78,z+b),.014,.014,8,Shaper.CHROME,ALU)
	s.box(x-.27,.42,z-.4,x+.27,.6,z+.4,Shaper.GLOSS,Color("f4d9d6"))
	s.box(x-.29,.76,z-.43,x+.29,.8,z+.43,Shaper.GLOSS,WHITE)
	for q in [[-.29,-.28,-.43,.43],[.28,.29,-.43,.43],[-.29,.29,-.43,-.42],[-.29,.29,.42,.43]]: s.box(x+q[0],.8,z+q[2],x+q[1],1.02,z+q[3],Shaper.GLOSS,Color("dcebef"))
	s.box(x-.26,.8,z-.4,x+.26,.88,z+.4,Shaper.CLOTH,Color("fbf6f2"))
	s.box(x-.265,.88,z-.05,x+.265,.93,z+.4,Shaper.CLOTH,Color("f3c4c2"))
	s.ell(Vector3(x,.9,z-.26),Vector3(.14,.035,.09),12,6,Shaper.CLOTH,WHITE)

## 墙上一幅画：两座山一个太阳，颜色跟着科室
static func _art(s: Shaper,x: float,tint: Color) -> void:
	var w := x+2.9
	s.box(w-.03,1.55,-7.0,w,2.35,-5.8,Shaper.VENEER,OAK)
	s.box(w-.034,1.59,-6.96,w-.03,2.31,-5.84,Shaper.PLAIN,Color("f2ead8"))
	for q in [[-6.9,-6.1,2.05,.45],[-6.45,-5.88,1.92,.2]]:
		s.quad(Vector3(w-.036-q[3]*.004,1.62,q[0]),Vector3(w-.036-q[3]*.004,1.62,q[1]),Vector3(w-.036-q[3]*.004,q[2],(q[0]+q[1])/2+.02),Vector3(w-.036-q[3]*.004,q[2],(q[0]+q[1])/2-.02),Vector3.LEFT,Shaper.PLAIN,tint.lerp(Color.WHITE,q[3]))
	s.tube(Vector3(w-.034,2.12,-6.16),Vector3(w-.037,2.12,-6.16),.08,.08,20,Shaper.PLAIN,Color("e8a35c"),true)

static func _scale(s: Shaper,x: float,z: float) -> void:
	s.solid_box(x-.24,.08,z-.3,x+.24,.15,z+.3,Shaper.GLOSS,Color("e6e8e4"))
	s.box(x-.2,.15,z-.24,x+.2,.156,z+.24,Shaper.CORRUGATED,DARK)
	s.box(x-.035,.15,z-.34,x+.035,2.2,z-.29,Shaper.GLOSS,WHITE)
	for j in 34: s.box(x-.03,.5+j*.05,z-.29,x-.005 if j%2 else x+.015,.504+j*.05,z-.288,Shaper.PLAIN,DARK)
	s.box(x-.09,1.86,z-.3,x+.09,1.885,z-.02,Shaper.GLOSS,BLUE)
	s.box(x-.14,1.16,z-.32,x+.14,1.36,z-.27,Shaper.GLOSS,DARK)
	Parts.lit(s,x-.11,1.2,z-.27,x+.11,1.32,z-.266,Color("a8ecc0"),.8,Shaper.SCREEN)

## 视力表：灯箱上一行比一行小的 E，用小方块拼
static func _chart(s: Shaper,x: float) -> void:
	s.box(x-.36,1.05,-9.88,x+.36,2.3,-9.8,Shaper.GLOSS,ALU)
	Parts.lit(s,x-.32,1.09,-9.8,x+.32,2.26,-9.796,Color("fbfbf5"),.85,Shaper.SCREEN)
	var y := 2.2
	for r in 8:
		var h := .13*pow(.8,r)
		var n := mini(r+1,6)
		for i in n:
			var c := Vector2(x+(i-(n-1)/2.0)*(h*1.2+.035),y-h/2)
			var turn := (r*3+i*5)%4
			for q in [[-.5,-.5,-.3,.5],[-.3,-.5,.5,-.3],[-.3,-.1,.5,.1],[-.3,.3,.5,.5]]:
				var a := Vector2(q[0],q[1]).rotated(turn*PI/2)*h
				var b := Vector2(q[2],q[3]).rotated(turn*PI/2)*h
				s.box(c.x+minf(a.x,b.x),c.y+minf(a.y,b.y),-9.796,c.x+maxf(a.x,b.x),c.y+maxf(a.y,b.y),-9.793,Shaper.PLAIN,Color("1c1f22"))
		y -= h+.05

## 心电图机
static func _heart(s: Shaper,x: float,z: float) -> void:
	s.col(x-.25,.08,z-.22,x+.25,1.05,z+.22)
	for a: float in [-.2,.2]:
		for b: float in [-.17,.17]:
			s.tube(Vector3(x+a,.12,z+b),Vector3(x+a,.86,z+b),.013,.013,8,Shaper.CHROME,ALU)
			s.ell(Vector3(x+a,.11,z+b),Vector3.ONE*.03,8,5,Shaper.GLOSS,DARK)
	for y: float in [.3,.84]: s.box(x-.24,y,z-.21,x+.24,y+.025,z+.21,Shaper.GLOSS,WHITE)
	s.box(x-.2,.865,z-.16,x+.2,.97,z+.17,Shaper.GLOSS,Color("dfe4e4"))
	s.box(x-.2,.97,z-.16,x+.2,1.22,z-.13,Shaper.GLOSS,Color("dfe4e4"))
	Parts.lit(s,x-.17,1.0,z-.13,x+.17,1.19,z-.127,Color("8fe3c8"),.7,Shaper.SCREEN)
	s.box(x-.12,.97,z+.02,x+.12,.973,z+.17,Shaper.PLAIN,Color("f7d9d4"))
	s.box(x-.12,.7,z+.17,x+.12,.973,z+.173,Shaper.PLAIN,Color("f7d9d4"))

## 看片灯：亮着的灯箱上夹两张骨头片子
static func _xray(s: Shaper,x: float) -> void:
	var w := x+2.9
	s.box(w-.07,1.35,-7.6,w,2.2,-6.1,Shaper.GLOSS,ALU)
	Parts.lit(s,w-.074,1.4,-7.55,w-.07,2.15,-6.15,Color("eaf4ff"),1.1)
	for k in 2:
		var z := -7.2+k*.7
		s.box(w-.08,1.45,z-.27,w-.075,2.1,z+.27,Shaper.PLAIN,Color("0e1a24"))
		var bone := Color("a9c4d6")
		for b in ([[.0,1.5,1.95,.035]] if k==0 else [[-.06,1.5,1.98,.022],[.06,1.5,1.98,.028]]):
			s.box(w-.083,b[1],z+b[0]-b[3],w-.08,b[2],z+b[0]+b[3],Shaper.PLAIN,bone)
			for y: float in [b[1],b[2]]: s.ell(Vector3(w-.081,y,z+b[0]),Vector3(.003,.04,b[3]*1.9),12,6,Shaper.PLAIN,bone)
		if k==0: s.box(w-.0835,1.71,z-.05,w-.083,1.722,z+.05,Shaper.PLAIN,Color("0e1a24"))

static func _crutch(s: Shaper,x: float,z: float) -> void:
	var foot := Vector3(x-.18,.09,z)
	var top := Vector3(x+.2,1.4,z)
	for k: float in [-1.0,1.0]: s.path([foot,foot.lerp(top,.35)+Vector3(0,0,k*.05),top+Vector3(0,0,k*.06)],.012,8,Shaper.GLOSS,ALU)
	s.tube(top+Vector3(0,.01,-.1),top+Vector3(0,.01,.1),.03,.03,10,Shaper.GLOSS,DARK,true)
	s.tube(foot.lerp(top,.62)+Vector3(0,0,-.06),foot.lerp(top,.62)+Vector3(0,0,.06),.018,.018,8,Shaper.GLOSS,DARK,true)
	s.tube(Vector3(foot.x,.08,z),foot+Vector3(0,.05,0),.022,.018,8,Shaper.GLOSS,DARK,true)

## 除颤仪，搁在抢救车上
static func _shock(s: Shaper,x: float,z: float) -> void:
	s.box(x-.2,1.14,z-.26,x+.3,1.46,z-.02,Shaper.GLOSS,Color("e8b84a"))
	s.box(x-.2,.96,z-.26,x+.3,1.14,z-.2,Shaper.GLOSS,DARK)
	Parts.lit(s,x-.16,1.22,z-.02,x+.08,1.42,z-.016,Color("7fe0a0"),.8,Shaper.SCREEN)
	for i in 3: s.tube(Vector3(x+.14+i*.055,1.3,z-.02),Vector3(x+.14+i*.055,1.3,z),.018,.018,10,Shaper.GLOSS,[RED,GREEN,DARK][i],true)

static func _oxygen(s: Shaper,x: float,z: float) -> void:
	s.col(x-.14,.08,z-.14,x+.14,1.4,z+.14)
	s.tube(Vector3(x,.1,z),Vector3(x,1.25,z),.11,.11,24,Shaper.GLOSS,Color("3f7fb0"),true)
	s.ell(Vector3(x,1.25,z),Vector3(.11,.1,.11),24,10,Shaper.GLOSS,Color("3f7fb0"))
	s.tube(Vector3(x,1.33,z),Vector3(x,1.45,z),.025,.025,10,Shaper.CHROME,ALU,true)
	s.tube(Vector3(x-.06,1.4,z),Vector3(x-.14,1.4,z),.035,.035,14,Shaper.CHROME,ALU,true)

## 无影灯：两个灯头挂在吊臂上，灯珠真亮
static func _lamps(s: Shaper,x: float) -> void:
	s.tube(Vector3(x,3.3,-4.2),Vector3(x,TOP,-4.2),.09,.14,20,Shaper.GLOSS,WHITE)
	for q in [[Vector3(x-.42,2.42,-4.5),.4],[Vector3(x+.6,2.55,-3.75),.29]]:
		var o: Vector3 = q[0]
		var r: float = q[1]
		s.path([Vector3(x,3.36,-4.2),Vector3(o.x*1.0,3.3,o.z),o+Vector3(0,.1,0)],.03,10,Shaper.GLOSS,WHITE)
		s.lathe(o,[Vector2(0,.13),Vector2(r*.5,.12),Vector2(r*.92,.05),Vector2(r,0),Vector2(r*.94,-.03),Vector2(0,-.03)],36,Shaper.GLOSS,Color("eef1ef"))
		for i in 13:
			var a := i*TAU/12
			var c := o+(Vector3(cos(a),0,sin(a))*r*.66 if i<12 else Vector3.ZERO)
			var d := r*.13
			s.quad(c+Vector3(-d,-.034,-d),c+Vector3(d,-.034,-d),c+Vector3(d,-.034,d),c+Vector3(-d,-.034,d),Vector3.DOWN,Shaper.GLOW,Color("fffaf0"),_uv(3.0))
		s.tube(o+Vector3(0,-.12,0),o+Vector3(0,-.03,0),.022,.028,12,Shaper.GLOSS,BLUE,true)

## 麻醉机
static func _gas(s: Shaper,x: float,z: float) -> void:
	s.col(x-.36,.08,z-.3,x+.36,1.5,z+.3)
	s.box(x-.36,.14,z-.3,x+.36,.86,z+.26,Shaper.GLOSS,Color("dfe4e6"))
	for i in 3: s.box(x-.3,.2+i*.21,z+.26,x+.3,.38+i*.21,z+.275,Shaper.GLOSS,Color("c3ced3"))
	s.box(x-.4,.86,z-.32,x+.4,.9,z+.32,Shaper.GLOSS,WHITE)
	s.box(x-.34,.9,z-.3,x+.34,1.62,z-.06,Shaper.GLOSS,Color("dfe4e6"))
	Parts.lit(s,x-.28,1.28,z-.06,x+.1,1.56,z-.055,Color("7fd0e8"),.7,Shaper.SCREEN)
	for i in 2: s.tube(Vector3(x+.16+i*.11,1.0,z-.03),Vector3(x+.16+i*.11,1.2,z-.03),.04,.04,14,Shaper.GLOSS,[Color("d8b13c"),Color("7a4aa0")][i],true)
	s.tube(Vector3(x-.16,.9,z+.1),Vector3(x-.16,1.16,z+.1),.09,.09,20,Shaper.GLOSS,Color("cfe6ec"),true)
	for k: float in [-1.0,1.0]: s.path([Vector3(x+.2,.95,z+.1+k*.05),Vector3(x+.6,1.15,z+k*.06),Vector3(x+1.2,1.0,z-.4+k*.05)],.02,8,Shaper.CORRUGATED,Color("a9d6e6"))
	for a: float in [-.3,.3]: s.ell(Vector3(x+a,.11,z+.22),Vector3(.03,.04,.04),8,6,Shaper.GLOSS,DARK)

## 铺着绿单的器械台
static func _tray(s: Shaper,x: float,z: float) -> void:
	s.col(x-.26,.08,z-.4,x+.26,1.0,z+.4)
	for a: float in [-.2,.2]:
		for b: float in [-.34,.34]: s.tube(Vector3(x+a,.1,z+b),Vector3(x+a,.92,z+b),.013,.013,8,Shaper.CHROME,ALU)
	s.box(x-.26,.62,z-.41,x+.26,.955,z+.41,Shaper.CLOTH,Color("3f8f86"))
	s.box(x-.2,.955,z-.34,x+.2,.97,z+.34,Shaper.CHROME,ALU)
	for i in 9: s.tube(Vector3(x-.13,.976,z-.28+i*.07),Vector3(x+.1+.02*(i%3),.976,z-.28+i*.07),.005,.003,6,Shaper.CHROME,Color("eef2f3"),true)

## 儿科：软垫、积木、矮桌、长颈鹿身高尺、墙上的气球
static func _kids(s: Shaper,x: float) -> void:
	for i in 6: s.box(x+1.2+(i%2)*.8,.082,-5.4+(i/2)*.8,x+2.0+(i%2)*.8,.1,-4.6+(i/2)*.8,Shaper.CLOTH,[Color("f0c36a"),Color("8cc7b8"),Color("e89a8a")][(i%2+i/2)%3])
	for q in [[1.6,-4.9,0],[1.78,-4.86,1],[1.68,-4.88,2],[2.45,-3.5,1]]:
		var y := .1+(.16 if q[2]==2 else 0.0)
		s.box(x+q[0]-.08,y,q[1]-.08,x+q[0]+.08,y+.16,q[1]+.08,Shaper.GLOSS,[RED,Color("4c8fd8"),Color("e8b84a")][q[2]])
	s.ell(Vector3(x+2.2,.25,-3.9),Vector3.ONE*.15,24,14,Shaper.GLOSS,Color("e8705a"))
	s.at(x+2.35,.1,-4.85,-.5)   # 小熊
	var fur := Color("b98a5a")
	s.ell(Vector3(0,.15,0),Vector3(.13,.15,.11),18,10,Shaper.WOOL,fur)
	s.ell(Vector3(0,.36,.01),Vector3(.11,.1,.1),18,10,Shaper.WOOL,fur)
	s.ell(Vector3(0,.33,.1),Vector3(.05,.04,.03),12,6,Shaper.CLOTH,Color("ecd9b8"))
	s.ell(Vector3(0,.345,.128),Vector3(.015,.012,.01),8,5,Shaper.GLOSS,DARK)
	for k: float in [-1.0,1.0]:
		s.ell(Vector3(k*.08,.45,0),Vector3(.04,.04,.025),12,6,Shaper.WOOL,fur)
		s.ell(Vector3(k*.04,.385,.098),Vector3.ONE*.011,8,5,Shaper.GLOSS,DARK)
		s.ell(Vector3(k*.14,.2,.05),Vector3(.045,.045,.09),12,6,Shaper.WOOL,fur)
		s.ell(Vector3(k*.08,.05,.13),Vector3(.05,.05,.1),12,6,Shaper.WOOL,fur)
	s.pop()
	var w := x+2.905   # 长颈鹿：脖子就是尺子
	var skin := Color("f0c36a")
	s.box(w-.02,.4,-7.0,w,.95,-6.3,Shaper.PAINT,skin)
	for z: float in [-6.95,-6.75,-6.5,-6.38]: s.box(w-.02,.12,z,w,.42,z+.08,Shaper.PAINT,skin)
	s.box(w-.02,.9,-6.5,w,1.95,-6.32,Shaper.PAINT,skin)
	s.box(w-.024,1.9,-6.5,w,2.1,-6.08,Shaper.PAINT,skin)
	for z: float in [-6.45,-6.37]: s.box(w-.02,2.1,z,w,2.22,z+.03,Shaper.PAINT,Color("9a6233"))
	s.ell(Vector3(w-.025,2.02,-6.3),Vector3(.004,.02,.02),10,6,Shaper.GLOSS,DARK)
	for i in 9: s.ell(Vector3(w-.02,[.55,.75,.6,.85,1.05,1.25,1.45,1.65,1.82][i],[-6.85,-6.7,-6.5,-6.42,-6.45,-6.38,-6.45,-6.38,-6.44][i]),Vector3(.004,.05,.045),10,6,Shaper.PAINT,Color("b9793a"))
	for i in 13: s.box(w-.024,.6+i*.1,-6.32,w-.004,.606+i*.1,-6.22 if i%5 else -6.12,Shaper.PLAIN,DARK)
	for i in 5:   # 气球
		var p := Vector3(x-2.905,1.9+.22*((i*3)%4)*.8,-3.9+i*.42)
		s.ell(p,Vector3(.015,.17,.14),18,10,Shaper.PAINT,[Color("e8705a"),Color("4c9fd8"),Color("f0c36a"),Color("6fbf8a"),Color("b98ad0")][i])
		s.box(p.x-.002,1.4,p.z-.003,p.x+.006,p.y-.16,p.z+.003,Shaper.PLAIN,Color("9aa3a6"))

# ───────── 中庭 ─────────
const VOID := 8.2      ## 中庭半宽，两层通高
const DECK := 4.0      ## 二楼回廊多高
const EDGE := 2.0      ## 回廊的边在哪儿（z）
const SKY := 7.6       ## 中庭顶多高
const RUN := 6.4       ## 扶梯水平多长：十六级，一级深 .4 高 .245
const FOOT := EDGE+RUN

## 自动扶梯不动的部分：桁架、玻璃栏板、扶手带、上下梳齿板。x 是正中
static func escalator(s: Shaper,x: float) -> void:
	var up := Vector3(0,DECK-.08,-RUN)
	for k: float in [-1.0,1.0]:
		var c := x+k*.6
		var a := Vector3(c,.08,FOOT)
		var b := a+up
		# 桁架侧板，底下斜着收上去
		s.hexa([a+Vector3(-.07,-.02,0),a+Vector3(.07,-.02,0),b+Vector3(.07,-.62,0),b+Vector3(-.07,-.62,0),a+Vector3(-.07,.2,0),a+Vector3(.07,.2,0),b+Vector3(.07,.2,0),b+Vector3(-.07,.2,0)],Shaper.GLOSS,Color("dfe1dc"))
		var o := Vector3.UP*.2
		var h := Vector3.UP*.86
		s.glass(a+o,b+o,b+h,a+h,Vector3.RIGHT)
		s.glass(a+o,a+h,a+Vector3(0,.86,.55),a+Vector3(0,.2,.55),Vector3.RIGHT)
		s.glass(b+o,b+h,b+Vector3(0,.86,-.55),b+Vector3(0,.2,-.55),Vector3.RIGHT)
		s.box(c-.07,.06,FOOT,c+.07,.28,FOOT+.75,Shaper.GLOSS,Color("dfe1dc"))
		s.box(c-.07,DECK,EDGE-.75,c+.07,DECK+.2,EDGE,Shaper.GLOSS,Color("dfe1dc"))
		var rail := [a+Vector3(0,.3,.78),a+Vector3(0,.62,.92),a+Vector3(0,.88,.72),a+Vector3(0,.9,.1),b+Vector3(0,.9,-.1),b+Vector3(0,.88,-.72),b+Vector3(0,.62,-.92),b+Vector3(0,.3,-.78)]
		s.path(rail,.042,10,Shaper.GLOSS,Color("22282b"))
		for p: Vector3 in rail.slice(1,7): s.ell(p,Vector3.ONE*.042,10,6,Shaper.GLOSS,Color("22282b"))
		s.box(c-.02,.27,FOOT,c+.02,.29,FOOT+.7,Shaper.CHROME,ALU)
	# 底板，走到下头抬头看得见
	s.quad(Vector3(x-.6,.02,FOOT),Vector3(x+.6,.02,FOOT),Vector3(x+.6,DECK-.68,EDGE),Vector3(x-.6,DECK-.68,EDGE),Vector3(0,-.85,.5),Shaper.GLOSS,Color("cfd3ce"))
	s.box(x-.53,.075,FOOT-.02,x+.53,.088,FOOT+.95,Shaper.METAL,Color("8d9396"))
	s.box(x-.53,DECK-.01,EDGE-.95,x+.53,DECK+.008,EDGE+.02,Shaper.METAL,Color("8d9396"))
	for y in [[.0885,FOOT-.02,FOOT+.05],[DECK+.0085,EDGE-.05,EDGE+.02]]: s.box(x-.53,y[0]-.002,y[1],x+.53,y[0],y[2],Shaper.PLAIN,Color("e0b23c"))
	# 栏板挡人，沿着坡摆
	var tilt := Transform3D(Basis(Vector3.RIGHT,atan2(DECK-.08,RUN)),Vector3(x,(DECK+.08)/2,(FOOT+EDGE)/2))
	s.push(tilt)
	for k: float in [-1.0,1.0]: s.col(k*.6-.06,-.3,-RUN*.585,k*.6+.06,.9,RUN*.585)
	s.pop()
	for k: float in [-1.0,1.0]:
		s.col(x+k*.6-.06,.08,FOOT-.1,x+k*.6+.06,.98,FOOT+.75)
		s.col(x+k*.6-.06,DECK,EDGE-.75,x+k*.6+.06,DECK+.95,EDGE+.1)

## 扶梯的梯级，整排一起挪：phase 走一级就回到原处
static func steps(s: Shaper) -> void:
	for k in 16:
		var z := FOOT-k*.4
		var y := .068+k*.245
		s.box(-.5,y-.03,z-.4,.5,y,z,Shaper.METAL,Color("7f878a"))
		for i in 9: s.box(-.47+i*.108,y,z-.39,-.41+i*.108,y+.004,z-.01,Shaper.METAL,Color("a9b0b2"))
		s.box(-.5,y-.245,z-.01,.5,y-.03,z,Shaper.METAL,Color("5d6467"))
		s.box(-.5,y+.001,z-.035,.5,y+.005,z,Shaper.PLAIN,Color("e0b23c"))

## 两层通高的大厅：回廊、玻璃栏杆、木格墙、天窗、大玻璃
static func atrium(s: Shaper) -> void:
	var v := VOID
	# 回廊楼板和底下的吊顶边
	s.solid_box(-v,TOP+.06,-.92,v,DECK,EDGE,Shaper.TERRAZZO,Color("d9d2c4"))
	s.box(-v,TOP-.02,EDGE-.02,v,DECK+.06,EDGE+.04,Shaper.GLOSS,WHITE)
	Parts.lit(s,-v,TOP-.06,EDGE-.05,v,TOP-.03,EDGE+.03,Color("ffe9c4"),1.4)
	for q in [[-6.0,6.0]]:
		s.glass(Vector3(q[0],DECK+.1,EDGE),Vector3(q[1],DECK+.1,EDGE),Vector3(q[1],DECK+1.05,EDGE),Vector3(q[0],DECK+1.05,EDGE),Vector3.BACK)
		s.col(q[0],DECK,EDGE-.05,q[1],DECK+1.1,EDGE+.05)
		s.box(q[0],DECK+1.05,EDGE-.04,q[1],DECK+1.1,EDGE+.04,Shaper.VENEER,OAK)
		for i in 9: s.box(lerpf(q[0],q[1],i/8.0)-.015,DECK,EDGE-.02,lerpf(q[0],q[1],i/8.0)+.015,DECK+1.05,EDGE+.02,Shaper.CHROME,ALU)
	# 回廊后墙：木皮打底，两扇门，亮着灯的办公室窗
	s.box(-v,DECK,-.92,v,SKY,-.88,Shaper.PAINT,Color("efe9dc"))
	s.box(-v,DECK,-.88,v,DECK+.12,-.86,Shaper.GLOSS,Color("7c878a"))
	for k: float in [-1.0,1.0]:
		s.box(k*7.2-.5,DECK,-.88,k*7.2+.5,DECK+2.15,-.84,Shaper.VENEER,OAK)
		s.box(k*7.2-.56,DECK+2.15,-.88,k*7.2+.56,DECK+2.21,-.82,Shaper.GLOSS,WHITE)
		s.tube(Vector3(k*6.82,DECK+.95,-.8),Vector3(k*6.82,DECK+1.2,-.8),.014,.014,8,Shaper.CHROME,ALU,true)
		Parts.lit(s,k*3.4-2.2,DECK+1.05,-.88,k*3.4+2.2,DECK+2.25,-.86,Color("dbe9ea"),.55)
		for i in 5: s.box(k*3.4-2.2+i*1.1-.03,DECK+1.0,-.88,k*3.4-2.2+i*1.1+.03,DECK+2.3,-.83,Shaper.GLOSS,WHITE)
		for y: float in [1.0,2.25]: s.box(k*3.4-2.23,DECK+y,-.88,k*3.4+2.23,DECK+y+.05,-.83,Shaper.GLOSS,WHITE)
	for i in 75: s.box(-v+i*.22,DECK+2.45,-.88,-v+.1+i*.22,SKY,-.8,Shaper.VENEER,OAK if i%3 else OAK.darkened(.14))
	s.box(-4.0,6.78,-.8,4.0,7.38,-.76,Shaper.VENEER,Color("5f4630"))   # 标语牌
	# 两侧高墙：下沿一条绿，往上是竖木条
	for k: float in [-1.0,1.0]:
		s.box(minf(k*v,k*(v+.05)),TOP,-.9,maxf(k*v,k*(v+.05)),SKY,9.95,Shaper.PAINT,Color("efe9dc"))
		s.box(minf(k*v,k*(v-.03)),TOP-.03,EDGE,maxf(k*v,k*(v-.03)),TOP+.16,9.95,Shaper.GLOSS,GREEN)
		for i in 36: s.box(minf(k*v,k*(v-.07)),DECK+.1,EDGE+.1+i*.216,maxf(k*v,k*(v-.07)),SKY,EDGE+.2+i*.216,Shaper.VENEER,OAK if i%3 else OAK.darkened(.14))
		# 柱子
		for z: float in [EDGE+.1,9.62]:
			s.solid_box(k*(v+.02)-.2,.08,z-.2,k*(v+.02)+.2,TOP+.1,z+.2,Shaper.QUARTZ,Color("e6e1d5"))
			s.box(k*(v+.02)-.21,.08,z-.21,k*(v+.02)+.21,.3,z+.21,Shaper.GLOSS,Color("7c878a"))
	# 顶：灯槽围着天窗
	Parts.lit(s,-v,SKY,-.92,v,SKY+.03,6.6,Color("f1f0ea"),.5)
	for q in [[-v,6.6,-5.0,9.98],[5.0,6.6,v,9.98],[-5.0,9.4,5.0,9.98]]: Parts.lit(s,q[0],SKY,q[1],q[2],SKY+.03,q[3],Color("f1f0ea"),.5)
	for q in [[-5.0,6.55,5.0,6.62],[-5.0,9.38,5.0,9.45],[-5.05,6.55,-4.98,9.45],[4.98,6.55,5.05,9.45]]: s.box(q[0],SKY-.02,q[1],q[2],8.06,q[3],Shaper.GLOSS,WHITE)
	for i in range(1,5): s.box(-5.0+i*2-.035,7.86,6.6,-5.0+i*2+.035,8.06,9.4,Shaper.GLOSS,WHITE)
	s.box(-5.0,7.9,7.97,5.0,8.04,8.03,Shaper.GLOSS,WHITE)
	# 挂着的环形灯
	for q in [[-3.2,6.2,4.4,1.25],[2.9,5.7,5.2,.95],[.3,6.7,3.2,.7]]:
		var last := Vector3.INF
		for i in 37:
			var p := Vector3(q[0]+cos(i*TAU/36)*q[3],q[1],q[2]+sin(i*TAU/36)*q[3])
			if last.is_finite():
				s.tube(last,p,.035,.035,8,Shaper.GLOSS,Color("caa46a"))
				var n := (p+last)/2-Vector3(q[0],q[1],q[2])
				var w := n.normalized()*.05
				s.quad(last-w+Vector3(0,-.037,0),p-w+Vector3(0,-.037,0),p+w+Vector3(0,-.037,0),last+w+Vector3(0,-.037,0),Vector3.DOWN,Shaper.GLOW,Color("fff1d6"),_uv(2.6))
			last = p
			if i%12==0: s.tube(p,Vector3(q[0],SKY,q[2]),.005,.005,5,Shaper.CHROME,ALU)

## 挂在中庭的纸鹤，一圈一圈，慢慢转。原点在顶上
static func cranes(s: Shaper) -> void:
	for i in 26:
		var a := i*2.4
		var r := .35+.055*i
		var p := Vector3(cos(a)*r,-.9-.085*i-.25*(i%3),sin(a)*r)
		var c: Color = [Color("f4efe2"),Color("f4efe2"),Color("8fc4bd"),Color("e6a48f"),Color("e8c777")][i%5]
		s.tube(p,Vector3(p.x,0,p.z),.0025,.0025,4,Shaper.PLAIN,Color("b9bdba"))
		s.at(p.x,p.y,p.z,-a)
		for k: float in [-1.0,1.0]:
			for n: float in [1.0,-1.0]:
				s.quad(Vector3(0,0,-.07),Vector3(0,0,.07),Vector3(k*.24,.12,.015),Vector3(k*.24,.12,-.015),Vector3(-k*.4*n,n,0),Shaper.CLOTH,c)
				s.quad(Vector3(0,-.05,0),Vector3(0,.03,k*.05),Vector3(0,.11,k*.24),Vector3(0,.08,k*.22),Vector3(n,0,0),Shaper.CLOTH,c.darkened(.06))
		s.pop()

## 大树箱，圆的，边上能搁东西
static func planter(s: Shaper,x: float,z: float) -> void:
	s.lathe(Vector3(x,.08,z),[Vector2(.5,0),Vector2(.6,.06),Vector2(.6,.46),Vector2(.66,.48),Vector2(.66,.54),Vector2(.52,.54),Vector2(.5,.46),Vector2(0,.46)].map(func(q): return [q.x,q.y]),28,Shaper.TERRAZZO,Color("cfc7b7"))
	s.col(x-.55,.08,z-.55,x+.55,.62,z+.55)
	s.tube(Vector3(x,.5,z),Vector3(x+.05,1.6,z),.045,.03,8,Shaper.BARK,Color("6d5540"))
	for i in 3: s.tube(Vector3(x+.03,1.1+i*.2,z),Vector3(x+cos(i*2.1)*.4,1.9+i*.12,z+sin(i*2.1)*.4),.02,.01,6,Shaper.BARK,Color("6d5540"))
	for i in 520:
		var b := asin(s.rnd(-.8,1.0))
		var a := s.rnd(0,TAU)
		var d := Vector3(cos(a)*cos(b),sin(b),sin(a)*cos(b))
		s.leaf(Vector3(x,2.05,z)+d*Vector3(.68,.62,.68)*s.rnd(.45,1.0),d+Vector3(s.rnd(-.5,.5),s.rnd(-.6,.3),s.rnd(-.5,.5)),s.rnd(.1,.16),s.rnd(.05,.075),s.vary(Color("4a7a3c"),.25),0.0,1)
	for i in 14: s.blade(Vector3(x+cos(i*2.4)*.35,.54,z+sin(i*2.4)*.35),i*2.4,.36,.05,1.1,.5,Color("6a9a50"),0.0,3)

## 候诊区吊下来的木格栅，缝里藏着灯
static func raft(s: Shaper,x: float,z: float) -> void:
	for i in 29: s.box(x-3.95+i*.282,3.3,z-2.35,x-3.9+i*.282,3.46,z+2.35,Shaper.VENEER,OAK)
	for k: float in [-1.6,1.6]:
		s.box(x-4.0,3.46,z+k-.03,x+4.0,3.5,z+k+.03,Shaper.GLOSS,DARK)
		Parts.lit(s,x-3.9,3.27,z+k-.05,x+3.9,3.3,z+k+.05,Color("fff1d8"),1.9)
	for a: float in [-3.6,3.6]:
		for b: float in [-1.6,1.6]: s.tube(Vector3(x+a,3.5,z+b),Vector3(x+a,TOP,z+b),.008,.008,5,Shaper.CHROME,ALU)

## 靠墙的自动售货机，朝 k 那边（1 朝东 -1 朝西）
static func vending(s: Shaper,x: float,z: float,k: float,c: Color) -> void:
	s.at(x,.08,z,k*PI/2)
	s.col(-.5,0,-.4,.5,1.95,.4)
	s.box(-.5,.06,-.4,.5,1.95,.36,Shaper.GLOSS,c)
	Parts.lit(s,-.45,.62,.36,.24,1.88,.365,Color("e9f1ee"),.6,Shaper.SCREEN)
	for r in 5:
		s.box(-.44,.66+r*.245,.36,.23,.675+r*.245,.385,Shaper.GLOSS,WHITE)
		for i in 7: s.tube(Vector3(-.39+i*.094,.675+r*.245,.382),Vector3(-.39+i*.094,.84+r*.245,.382),.03,.028,8,Shaper.GLOSS,[Color("c94a3c"),Color("3f7fb0"),Color("e6b84a"),Color("5f9a5a"),Color("eae6da")][(i/2+r*2)%5],true)
	s.box(-.4,.24,.36,.2,.5,.375,Shaper.GLOSS,DARK)
	Parts.lit(s,.3,1.3,.36,.44,1.5,.37,Color("9fe0c0"),.8,Shaper.SCREEN)
	for i in 6: s.box(.31+(i%2)*.07,1.0+(i/2)*.07,.36,.36+(i%2)*.07,1.05+(i/2)*.07,.37,Shaper.PLAIN,WHITE)
	s.pop()

## 墙上的健康宣传灯箱：一张大图几行字，朝 k 那边
static func poster(s: Shaper,x: float,z: float,k: float,kind: int,y := 1.55,w := 1.1,h := 1.5) -> void:
	s.at(x,y,z,k*PI/2)
	s.box(-w/2-.04,-.04,0,w/2+.04,h+.04,.03,Shaper.GLOSS,ALU)
	var c: Color = [GREEN,Color("d79545"),Color("5b7fae"),RED,Color("4f7d4a")][kind%5]
	Parts.lit(s,-w/2,0,.03,w/2,h,.034,Color("f6f2e8"),.62,Shaper.SCREEN)
	Parts.lit(s,-w/2,h*.8,.034,w/2,h,.037,c,.6,Shaper.SCREEN)
	var u := w/1.1
	var o := Vector3(0,h*.53,.038)
	match kind%5:
		0:   # 牙齿和泡泡
			s.ell(o,Vector3(.17,.13,.004)*u,18,8,Shaper.PAINT,Color("dfe9ea"))
			for q: float in [-.09,.09]: s.ell(o+Vector3(q,-.13,0)*u,Vector3(.07,.13,.004)*u,14,8,Shaper.PAINT,Color("dfe9ea"))
			for i in 5: s.ell(o+Vector3(-.3+i*.15,.16-.05*(i%2),0)*u,Vector3(.03,.03,.003)*u,10,5,Shaper.PAINT,Color("8fc4d6"))
		1:   # 一日三餐的盘子
			s.ell(o,Vector3(.27,.27,.003)*u,26,6,Shaper.PAINT,Color("e3ddcf"))
			for i in 3: s.ell(o+Vector3(cos(i*2.1+.5)*.12,sin(i*2.1+.5)*.12,.003)*u,Vector3(.1,.08,.004)*u,14,6,Shaper.PAINT,[Color("6f9a4d"),Color("d9674a"),Color("e3b04c")][i])
		2:   # 洗手的水滴
			s.ell(o+Vector3(0,-.05,0)*u,Vector3(.17,.17,.004)*u,20,8,Shaper.PAINT,Color("6aa3cf"))
			s.quad(o+Vector3(-.15,.03,0)*u,o+Vector3(.15,.03,0)*u,o+Vector3(.01,.3,0)*u,o+Vector3(-.01,.3,0)*u,Vector3.BACK,Shaper.PAINT,Color("6aa3cf"))
			s.ell(o+Vector3(-.06,-.02,.004)*u,Vector3(.03,.05,.002)*u,10,5,Shaper.PAINT,WHITE)
		3:   # 心
			for q: float in [-.085,.085]: s.ell(o+Vector3(q,.07,0)*u,Vector3(.115,.115,.004)*u,18,8,Shaper.PAINT,Color("cf4a50"))
			s.quad(o+Vector3(-.185,.02,.001)*u,o+Vector3(.185,.02,.001)*u,o+Vector3(.01,-.24,.001)*u,o+Vector3(-.01,-.24,.001)*u,Vector3.BACK,Shaper.PAINT,Color("cf4a50"))
			var last := Vector3.INF
			for q in [[-.3,0],[-.1,0],[-.05,.12],[.02,-.1],[.07,0],[.3,0]]:
				var p := o+Vector3(q[0],q[1],.007)*u
				if last.is_finite(): s.tube(last,p,.008*u,.008*u,5,Shaper.PLAIN,WHITE)
				last = p
		4:   # 跑步的路和太阳
			s.ell(o+Vector3(.16,.14,0)*u,Vector3(.08,.08,.004)*u,16,6,Shaper.PAINT,Color("e8a35c"))
			s.quad(o+Vector3(-.4,-.24,0)*u,o+Vector3(.4,-.24,0)*u,o+Vector3(.3,.0,0)*u,o+Vector3(-.4,.1,0)*u,Vector3.BACK,Shaper.PAINT,Color("8fb573"))
			s.quad(o+Vector3(-.12,-.24,.002)*u,o+Vector3(.12,-.24,.002)*u,o+Vector3(-.03,.04,.002)*u,o+Vector3(-.07,.045,.002)*u,Vector3.BACK,Shaper.PAINT,Color("e6dcc6"))
	for i in 4: s.box(-w*.38,h*(.24-i*.055),.034,w*(.38-.14*((i+kind)%3)),h*(.262-i*.055),.036,Shaper.PLAIN,Color("6d777a"))
	s.pop()

# ───────── 诊室添置 ─────────
## 门口一角：洗手池、镜子、垃圾桶、陪诊椅、宣传画、挂衣钩，窗上的百叶，医生的转椅
static func dress(s: Shaper,i: int,x: float,tint: Color) -> void:
	var w := x-2.9
	s.col(w,.08,-2.35,w+.5,.9,-1.65)
	s.box(w,.55,-2.32,w+.46,.82,-1.68,Shaper.CERAMIC,Color("f4f4ef"))
	s.box(w+.05,.822,-2.25,w+.4,.825,-1.75,Shaper.GLOSS,Color("cfd8d9"))
	s.box(w+.1,.08,-2.1,w+.3,.55,-1.9,Shaper.CERAMIC,Color("ecece6"))
	s.path([Vector3(w+.05,.82,-2.0),Vector3(w+.05,1.05,-2.0),Vector3(w+.2,1.07,-2.0),Vector3(w+.22,1.0,-2.0)],.013,8,Shaper.CHROME,ALU)
	s.box(w,1.32,-2.3,w+.02,2.05,-1.7,Shaper.CHROME,Color("d9e4e6"))
	s.box(w,1.29,-2.33,w+.03,1.32,-1.67,Shaper.CHROME,ALU)
	s.box(w,1.12,-2.62,w+.12,1.42,-2.44,Shaper.GLOSS,WHITE)   # 擦手纸
	s.box(w+.02,1.04,-2.58,w+.1,1.13,-2.48,Shaper.PAINT,WHITE)
	s.tube(Vector3(w+.2,.08,-2.68),Vector3(w+.2,.5,-2.68),.13,.15,16,Shaper.GLOSS,Color("7b868a"),false)
	s.tube(Vector3(w+.2,.5,-2.68),Vector3(w+.2,.54,-2.68),.155,.14,16,Shaper.GLOSS,Color("e0b23c") if i in [5,6] else Color("555f63"),true)
	# 百叶放下一半
	for k in 9: s.hexa([Vector3(x-.33,2.42-k*.05,-9.84),Vector3(x+1.38,2.42-k*.05,-9.84),Vector3(x+1.38,2.40-k*.05,-9.8),Vector3(x-.33,2.40-k*.05,-9.8),Vector3(x-.33,2.425-k*.05,-9.84),Vector3(x+1.38,2.425-k*.05,-9.84),Vector3(x+1.38,2.405-k*.05,-9.8),Vector3(x-.33,2.405-k*.05,-9.8)],Shaper.GLOSS,Color("e9e6dc"))
	s.box(x-.36,2.45,-9.86,x+1.41,2.52,-9.78,Shaper.GLOSS,WHITE)
	# 空调出风口
	s.box(x-1.5,TOP-.02,-5.3,x-.6,TOP-.004,-4.7,Shaper.GLOSS,WHITE)
	for k in 7: s.box(x-1.45,TOP-.026,-5.24+k*.08,x-.65,TOP-.02,-5.2+k*.08,Shaper.GLOSS,Color("8d9396"))
	if i==6: return
	for k in 2:   # 陪诊椅，靠左墙
		s.at(w+.32,.08,-3.5-k*.62,PI/2)
		s.col(-.24,0,-.24,.24,.45,.24)
		s.box(-.23,.4,-.22,.23,.46,.24,Shaper.CLOTH,tint.lerp(Color("8a9a9c"),.35))
		s.box(-.23,.55,-.27,.23,.88,-.22,Shaper.CLOTH,tint.lerp(Color("8a9a9c"),.35))
		for a: float in [-.2,.2]:
			s.tube(Vector3(a,0,.2),Vector3(a,.4,.2),.013,.013,8,Shaper.CHROME,ALU)
			s.path([Vector3(a,0,-.24),Vector3(a,.4,-.23),Vector3(a,.86,-.28)],.013,8,Shaper.CHROME,ALU)
		s.pop()
	poster(s,w,-3.8,1,i,1.45,.85,1.1)
	if i in [1,4,5]: poster(s,x+2.9,-2.0 if i!=1 else -2.3,-1,i+2,1.45,.7,.95)
	for k in 3: s.path([Vector3(w,1.75,-5.05-k*.14),Vector3(w+.06,1.72,-5.05-k*.14),Vector3(w+.075,1.78,-5.05-k*.14)],.008,6,Shaper.CHROME,ALU)
	# 医生的转椅
	s.at(x+.75,0,-8.45)
	s.tube(Vector3(0,.42,0),Vector3(0,.5,0),.23,.22,20,Shaper.CLOTH,Color("394a55"),true)
	s.tube(Vector3(0,.16,0),Vector3(0,.42,0),.025,.025,8,Shaper.CHROME,ALU)
	for k in 5: s.tube(Vector3(0,.18,0),Vector3(cos(k*TAU/5)*.25,.12,sin(k*TAU/5)*.25),.016,.012,6,Shaper.GLOSS,DARK)
	s.box(-.2,.62,-.26,.2,1.08,-.2,Shaper.CLOTH,Color("394a55"))
	s.box(-.03,.44,-.27,.03,.7,-.25,Shaper.GLOSS,DARK)
	s.pop()

## 护士推着走的小药车，人在 +Z 那头
static func trolley(s: Shaper) -> void:
	for a: float in [-.27,.27]:
		for b: float in [-.2,.2]:
			s.tube(Vector3(a,.08,b),Vector3(a,.9,b),.012,.012,6,Shaper.CHROME,ALU)
			s.ell(Vector3(a,.04,b),Vector3(.018,.04,.04),8,5,Shaper.GLOSS,DARK)
	for y: float in [.3,.86]: s.box(-.3,y,-.23,.3,y+.025,.23,Shaper.GLOSS,WHITE)
	s.path([Vector3(-.27,.88,.2),Vector3(-.27,.98,.3),Vector3(.27,.98,.3),Vector3(.27,.88,.2)],.013,8,Shaper.CHROME,ALU)
	s.box(-.24,.885,-.16,.02,.91,.14,Shaper.CHROME,ALU)
	for i in 4: s.tube(Vector3(.08+(i%2)*.1,.885,-.12+(i/2)*.13),Vector3(.08+(i%2)*.1,1.0,-.12+(i/2)*.13),.03,.03,10,Shaper.GLOSS,[Color("8a5a2e"),WHITE,Color("3f7f96"),Color("dfe9ea")][i],true)
	for i in 3: s.box(-.24+i*.16,.325,-.16,-.11+i*.16,.45,.12,Shaper.PAINT,[MINT,Color("e6c67a"),Color("d9e4e6")][i])

static func clock(s: Shaper,r: float) -> void:
	s.tube(Vector3.ZERO,Vector3(0,0,.05),r,r,40,Shaper.GLOSS,DARK,true)
	s.tube(Vector3(0,0,.05),Vector3(0,0,.055),r*.92,r*.92,40,Shaper.PAINT,Color("f7f4ea"),true)
	for i in 12:
		s.push(Transform3D(Basis(Vector3.BACK,i*TAU/12),Vector3(0,0,.055)))
		s.box(-r*.02,r*.72,0,r*.02,r*(.86 if i%3 else .88),.004,Shaper.PLAIN,DARK if i%3 else GREEN)
		s.pop()
