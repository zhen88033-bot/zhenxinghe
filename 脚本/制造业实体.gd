extends RefCounted
## 制造业第四轮：纯美术的小型实体部件。所有尺寸是游戏比例，不是工程生产规范。
const DARK := Color("33383b")
const STEEL := Color("acb8bc")
const WHITE := Color("ede9dc")
const INK := Color("343f47")
const GOLD := Color("c4a15e")

static func b(s: Shaper,p: Vector3,d: Vector3,mat: int,c: Color) -> void:
	var a := p-d*0.5
	var e := p+d*0.5
	s.box(a.x,a.y,a.z,e.x,e.y,e.z,mat,c)

## 八边倒角截面；实体近看有边缘高光，不再是零圆角的积木。
static func bevel(s: Shaper,p: Vector3,d: Vector3,r: float,mat: int,c: Color) -> void:
	var x := d.x*0.5
	var z := d.z*0.5
	var y := d.y*0.5
	var q := minf(r,minf(x,z)*0.45)
	var h := minf(r,y*0.45)
	var rings: Array = []
	for j in 4:
		var trim := h if j in [0,3] else 0.0
		var xx := x-trim
		var zz := z-trim
		var k := minf(q,minf(xx,zz)*0.44)
		var yy: float = [-y,-y+h,y-h,y][j]
		var ring: Array[Vector3] = []
		for a: Vector2 in [Vector2(-xx+k,-zz),Vector2(xx-k,-zz),Vector2(xx,-zz+k),Vector2(xx,zz-k),Vector2(xx-k,zz),Vector2(-xx+k,zz),Vector2(-xx,zz-k),Vector2(-xx,-zz+k)]:
			ring.append(p+Vector3(a.x,yy,a.y))
		rings.append(ring)
	for j in 3:
		for i in 8:
			var n := (i+1)%8
			var a: Vector3 = rings[j][i]
			var e: Vector3 = rings[j][n]
			var f: Vector3 = rings[j+1][n]
			var g: Vector3 = rings[j+1][i]
			s.quad(a,e,f,g,(g-a).cross(e-a).normalized(),mat,c)
	for j in [0,3]:
		var normal := Vector3.UP if j==3 else Vector3.DOWN
		for i in 8:
			s.v(p+normal*y,normal,c,mat)
			s.v(rings[j][i],normal,c,mat)
			s.v(rings[j][(i+1)%8],normal,c,mat)

static func disc_x(s: Shaper,x: float,y: float,z: float,r: float,w: float,mat: int,c: Color) -> void:
	s.tube(Vector3(x-w*0.5,y,z),Vector3(x+w*0.5,y,z),r,r,24,mat,c,true)

static func sleeve(s: Shaper,x: float,y: float,z: float,ri: float,ro: float,w: float,c: Color,mat := Shaper.INDUSTRIAL_STEEL) -> void:
	s.push(Transform3D(Basis(Vector3.BACK,-PI/2.0),Vector3(x-w*0.5,y,z)))
	s.lathe(Vector3.ZERO,[[ri,0],[ro-0.006,0],[ro,0.006],[ro,w-0.006],[ro-0.006,w],[ri,w],[ri,0]],28,mat,c)
	s.pop()

static func top_print(s: Shaper,p: Vector3,w: float,h: float,ink: Color) -> void:
	# 印刷图案和条码为架空产品的几何贴花，没有真实品牌。
	b(s,p,Vector3(w,0.0018,h),Shaper.PAPER_KRAFT,WHITE)
	for i in 4:
		b(s,p+Vector3(-w*0.17,0.0012,-h*0.30+i*h*0.17),Vector3(w*(0.45-0.04*i),0.001,h*0.06),Shaper.PLAIN,ink)
	for i in 8:
		b(s,p+Vector3(w*0.16+i*w*0.035,0.0012,h*0.11),Vector3(w*(0.012 if i%3 else 0.022),0.001,h*0.48),Shaper.PLAIN,INK)

static func front_print(s: Shaper,p: Vector3,w: float,h: float,ink: Color) -> void:
	b(s,p,Vector3(w,h,0.0018),Shaper.PAPER_KRAFT,WHITE)
	for i in 3:
		b(s,p+Vector3(-w*0.17,h*0.25-i*h*0.21,0.0012),Vector3(w*(0.40-0.04*i),h*0.08,0.001),Shaper.PLAIN,ink)
	for i in 8:
		b(s,p+Vector3(w*0.17+i*w*0.033,-h*0.08,0.0012),Vector3(w*(0.013 if i%3 else 0.022),h*0.55,0.001),Shaper.PLAIN,INK)

static func arc_print(s: Shaper,r: float,y0: float,y1: float,a0: float,a1: float,c: Color,mat := Shaper.PLAIN) -> void:
	for i in 12:
		var a := lerpf(a0,a1,i/12.0)
		var e := lerpf(a0,a1,(i+1)/12.0)
		var n := Vector3(sin(a),0,cos(a))
		var m := Vector3(sin(e),0,cos(e))
		s.patch(n*r+Vector3.UP*y0,m*r+Vector3.UP*y0,m*r+Vector3.UP*y1,n*r+Vector3.UP*y1,n,m,m,n,c,mat)

static func bottle_print(s: Shaper,r: float,y: float,h: float,ink: Color) -> void:
	arc_print(s,r,y-h/2,y+h/2,-0.78,0.78,WHITE,Shaper.PAPER_KRAFT)
	for i in 4:
		arc_print(s,r+0.0009,y+h*(0.27-i*0.17),y+h*(0.34-i*0.17),-0.65,-0.05-i*0.03,ink)
	for k in 10:
		var a := 0.10+k*0.053
		arc_print(s,r+0.0009,y-h*0.32,y+h*0.27,a,a+(0.025 if k%3 else 0.041),INK)

static func flower(s: Shaper,at: Vector3,r: float,col: Color,mat := Shaper.PLAIN) -> void:
	for k in 8:
		var a := k*TAU/8
		s.ell(at+Vector3(cos(a)*r*0.57,0,sin(a)*r*0.57),Vector3(r*0.24,r*0.05,r*0.24),8,4,mat,col)
	s.ell(at,Vector3(r*0.22,r*0.06,r*0.22),12,4,mat,col.lightened(0.15))

static func cake(s: Shaper,p: Vector3,r: float,h: float,c: Color,missing := false) -> void:
	var sides := 32
	var count := 24 if missing else sides
	for k in int(count):
		var a := k*TAU/sides
		var e := (k+1)*TAU/sides
		var r0 := r*(0.95+0.05*cos(k*TAU/4))
		var r1 := r*(0.95+0.05*cos((k+1)*TAU/4))
		var a0 := p+Vector3(cos(a)*r0,0.01,sin(a)*r0)
		var a1 := p+Vector3(cos(e)*r1,0.01,sin(e)*r1)
		var e0 := p+Vector3(cos(a)*r0,h-0.008,sin(a)*r0)
		var e1 := p+Vector3(cos(e)*r1,h-0.008,sin(e)*r1)
		s.quad(a0,a1,e1,e0,Vector3(cos((a+e)*0.5),0,sin((a+e)*0.5)),Shaper.PAPER_KRAFT,c.darkened(0.08))
		var up0 := p+Vector3(cos(a)*r0*0.90,h,sin(a)*r0*0.90)
		var up1 := p+Vector3(cos(e)*r1*0.90,h,sin(e)*r1*0.90)
		s.quad(e0,e1,up1,up0,Vector3(cos((a+e)*0.5),0.8,sin((a+e)*0.5)).normalized(),Shaper.PAPER_KRAFT,c)
		s.v(p+Vector3.UP*h,Vector3.UP,c,Shaper.PAPER_KRAFT)
		s.v(up0,Vector3.UP,c,Shaper.PAPER_KRAFT)
		s.v(up1,Vector3.UP,c,Shaper.PAPER_KRAFT)
		s.v(p,Vector3.DOWN,c.darkened(0.1),Shaper.PAPER_KRAFT)
		s.v(a0,Vector3.DOWN,c.darkened(0.1),Shaper.PAPER_KRAFT)
		s.v(a1,Vector3.DOWN,c.darkened(0.1),Shaper.PAPER_KRAFT)
	if not missing:
		s.lathe(p+Vector3.UP*h,[[r*0.76,0],[r*0.76,0.003],[r*0.71,0.003],[r*0.71,0]],32,Shaper.PLAIN,c.darkened(0.15))
		flower(s,p+Vector3.UP*(h+0.003),r*0.55,c.darkened(0.24))
	else:
		for a: float in [0.0,TAU*0.75]:
			s.quad(p,p+Vector3(cos(a)*r,0,sin(a)*r),p+Vector3(cos(a)*r,h,sin(a)*r),p+Vector3.UP*h,Vector3(-sin(a),0,cos(a)),Shaper.PAPER_KRAFT,c.lightened(0.20))

static func board_trace(s: Shaper,p: Vector3,w: float,d: float) -> void:
	# 只画通用电子板外观，装饰线非电路原理图。
	for i in 10:
		var z := -d*0.42+i*d*0.084
		s.box(p.x-w*0.43,p.y,p.z+z,p.x-w*0.18,p.y+0.0015,p.z+z+0.003,Shaper.PLAIN,GOLD)
		s.box(p.x+w*0.18,p.y,p.z+z,p.x+w*0.43,p.y+0.0015,p.z+z+0.003,Shaper.PLAIN,GOLD)
	for x: float in [-0.43,0.43]:
		for z: float in [-0.42,0.42]:
			s.lathe(p+Vector3(x*w,0,z*d),[[0.008,0],[0.008,0.002],[0.004,0.002],[0.004,0]],12,Shaper.INDUSTRIAL_STEEL,GOLD)
	for i in 8:
		var x := -w*0.27+i*w*0.073
		b(s,p+Vector3(x,0.005,d*0.26),Vector3(w*0.04,0.01,d*0.12),Shaper.INDUSTRIAL_POLYMER,Color("d5c9a2"))
		for z: float in [-0.085,0.085]:
			b(s,p+Vector3(x,0.003,d*(0.26+z)),Vector3(w*0.045,0.006,d*0.04),Shaper.INDUSTRIAL_STEEL,STEEL)

static func piece(s: Shaper,make: String,bad: int) -> void:
	match make:
		"奶":
			var c := Color("e9eff0")
			var profile := [[0.044,0],[0.051,0.008],[0.055,0.02],[0.055,0.16],[0.051,0.175],[0.029,0.203],[0.022,0.216],[0.022,0.23]]
			if bad==1: profile = [[0.044,0],[0.053,0.02],[0.05,0.05],[0.026,0.105],[0.05,0.15],[0.029,0.20],[0.022,0.23]]
			s.lathe(Vector3.ZERO,profile,28,Shaper.INDUSTRIAL_POLYMER,c)
			if bad!=1:
				s.lathe(Vector3(0,0.053,0),[[0.056,0],[0.056,0.103]],28,Shaper.PAPER_KRAFT,Color("427ea7"))
				s.lathe(Vector3(0,0.077,0),[[0.0565,0],[0.0565,0.047]],28,Shaper.PAPER_KRAFT,WHITE)
				bottle_print(s,0.058,0.102,0.036,Color("3374a0"))
			s.push(Transform3D(Basis(Vector3.BACK,0.65 if bad==2 else 0.0),Vector3(0.012 if bad==2 else 0,0.225,0)))
			s.lathe(Vector3.ZERO,[[0.023,0],[0.029,0.004],[0.029,0.021],[0.026,0.027],[0,0.027]],28,Shaper.INDUSTRIAL_POLYMER,Color("2f6f9c"))
			for i in 18:
				var a := i*TAU/18
				s.tube(Vector3(cos(a)*0.029,0.004,sin(a)*0.029),Vector3(cos(a)*0.029,0.021,sin(a)*0.029),0.0017,0.0017,5,Shaper.INDUSTRIAL_POLYMER,Color("1e5075"))
			s.pop()
		"月饼":
			cake(s,Vector3.ZERO,0.10,0.058,Color("654329") if bad==2 else Color("d39a51"),bad==1)
		"毛衣":
			var c := Color("a35b50")
			bevel(s,Vector3(0,0.024,0),Vector3(0.26,0.048,0.32),0.013,Shaper.WOOL,c)
			for x: float in ([-0.166,0.166] if bad!=1 else [-0.166]):
				bevel(s,Vector3(x,0.022,-0.03),Vector3(0.072,0.044,0.25),0.009,Shaper.WOOL,c.darkened(0.08))
				b(s,Vector3(x,0.023,0.09),Vector3(0.073,0.041,0.028),Shaper.WOOL,c.darkened(0.24))
			s.lathe(Vector3(0,0.049,-0.115),[[0.035,0],[0.055,0],[0.055,0.009],[0.035,0.009]],24,Shaper.WOOL,c.darkened(0.20))
			for i in 12:
				for z: float in [-0.03,0.065]:
					b(s,Vector3(-0.115+i*0.021,0.051,z),Vector3(0.011,0.005,0.019),Shaper.WOOL,Color("e9d9bd"))
			if bad==2: s.ell(Vector3(0.03,0.052,0.012),Vector3(0.059,0.004,0.041),18,5,Shaper.PLAIN,Color("30231e"))
		"木板":
			var c := Color("c79d68")
			if bad==1:
				bevel(s,Vector3(0,0.018,-0.075),Vector3(0.48,0.036,0.112),0.004,Shaper.VENEER,c)
				s.push(Transform3D(Basis(Vector3.UP,0.12),Vector3.ZERO))
				bevel(s,Vector3(0,0.018,0.075),Vector3(0.48,0.036,0.112),0.004,Shaper.VENEER,c)
				s.pop()
			elif bad==2:
				bevel(s,Vector3(-0.09,0.018,0),Vector3(0.30,0.036,0.26),0.004,Shaper.VENEER,c)
				bevel(s,Vector3(0.15,0.018,-0.075),Vector3(0.18,0.036,0.11),0.004,Shaper.VENEER,c)
			else:
				bevel(s,Vector3(0,0.018,0),Vector3(0.48,0.036,0.26),0.004,Shaper.VENEER,c)
				for i in 4:
					b(s,Vector3(0,0.0365,-0.095+i*0.063),Vector3(0.455,0.001,0.0015),Shaper.PLAIN,c.darkened(0.22))
				top_print(s,Vector3(0.18,0.037,0.085),0.07,0.045,Color("8e653d"))
		"砌块":
			# 三条实际的隔壁围成两个空孔，而非平面涂黑。
			var c := Color("999e99")
			for z: float in [-0.084,0.084]:
				if bad==1:
					bevel(s,Vector3(-0.066,0.095,z),Vector3(0.268,0.19,0.033),0.006,Shaper.CONCRETE,c)
					bevel(s,Vector3(0.134,0.045,z),Vector3(0.132,0.09,0.033),0.006,Shaper.CONCRETE,c)
				else: bevel(s,Vector3(0,0.095,z),Vector3(0.40,0.19,0.033),0.006,Shaper.CONCRETE,c)
			for x: float in [-0.182,0,0.182]:
				var h := 0.09 if bad==1 and x>0.0 else 0.19
				bevel(s,Vector3(x,h/2,0),Vector3(0.038,h,0.168),0.004,Shaper.CONCRETE,c.darkened(0.035))
			if bad==2:
				s.path([Vector3(-0.06,0.013,0.102),Vector3(-0.028,0.06,0.102),Vector3(-0.044,0.105,0.102),Vector3(0.02,0.19,0.102)],0.0035,5,Shaper.PLAIN,DARK)
		"轴":
			var l := 0.12 if bad==2 else 0.24
			disc_x(s,0,0.05,0,0.034,l*2,Shaper.INDUSTRIAL_STEEL,STEEL)
			disc_x(s,0,0.05,0,0.05,0.18,Shaper.INDUSTRIAL_STEEL,STEEL.lightened(0.08))
			for side: float in [-1,1]:
				disc_x(s,side*(l-0.015),0.05,0,0.035,0.009,Shaper.INDUSTRIAL_STEEL,STEEL.darkened(0.25))
				disc_x(s,side*0.095,0.05,0,0.039,0.009,Shaper.INDUSTRIAL_STEEL,STEEL.darkened(0.18))
			if bad==1:
				for k in 9:
					var a := k*TAU/9
					s.tube(Vector3(l-0.013,0.05+sin(a)*0.033,cos(a)*0.033),Vector3(l+0.034,0.05+sin(a)*0.043,cos(a)*0.043),0.003,0.0015,6,Shaper.INDUSTRIAL_STEEL,Color("b17d4e"))
		"书":
			var c := Color("3a6f91")
			for k in 3:
				s.push(Transform3D(Basis(Vector3.UP,(k-1)*0.35 if bad==1 else 0.0),Vector3(0,k*0.035,0)))
				var w := 0.14 if bad==2 and k==2 else 0.26
				bevel(s,Vector3(-0.132+w*0.5,0.017,-0.002),Vector3(w,0.028,0.197),0.003,Shaper.PAPER_KRAFT,WHITE)
				for yy: float in [0.006,0.011,0.016,0.021,0.026]:
					b(s,Vector3(-0.132+w*0.5,yy,0.098),Vector3(w-0.01,0.001,0.001),Shaper.PLAIN,Color("beb9aa"))
				for yy: float in [0.003,0.032]: bevel(s,Vector3(-0.134+w*0.5,yy,0),Vector3(w+0.006,0.006,0.202),0.002,Shaper.PAPER_KRAFT,c)
				b(s,Vector3(-0.134,0.018,0),Vector3(0.01,0.035,0.202),Shaper.PAPER_KRAFT,c.darkened(0.14))
				top_print(s,Vector3(-0.132+w*0.48,0.036,0.01),w*0.6,0.13,c)
				s.pop()
		"药板":
			bevel(s,Vector3(0,0.006,0),Vector3(0.26,0.012,0.14),0.003,Shaper.INDUSTRIAL_STEEL,Color("cdd3d3"))
			for i in 10:
				var x := -0.10+(i%5)*0.05
				var z := -0.033+floori(i/5.0)*0.066
				s.lathe(Vector3(x,0.012,z),[[0.024,0],[0.024,0.003],[0.020,0.003],[0.020,0]],18,Shaper.INDUSTRIAL_STEEL,STEEL)
				if bad and i in ([3,4] if bad==1 else [7]):
					s.lathe(Vector3(x,0.013,z),[[0.021,0],[0.018,0.002],[0,0.002]],18,Shaper.PLAIN,DARK)
				else:
					s.ell(Vector3(x,0.014,z),Vector3(0.019,0.015,0.019),18,9,Shaper.INDUSTRIAL_POLYMER,Color("db947a"))
		"电路板":
			bevel(s,Vector3(0,0.006,0),Vector3(0.32,0.012,0.22),0.002,Shaper.INDUSTRIAL_POLYMER,Color("316745"))
			board_trace(s,Vector3(0,0.012,0),0.32,0.22)
			for q in [[-0.1,-0.05,0.08],[0.02,0.03,0.05],[-0.06,0.05,0.04]]:
				bevel(s,Vector3(q[0]+q[2]*0.5,0.024,q[1]+0.02),Vector3(q[2],0.022,0.04),0.003,Shaper.INDUSTRIAL_POLYMER,DARK)
				for j in 5:
					for side: float in [-1,1]:
						b(s,Vector3(q[0]+j*q[2]/5.0+0.005,0.015,q[1]+0.02+side*0.024),Vector3(0.004,0.006,0.017),Shaper.INDUSTRIAL_STEEL,STEEL)
			for k in 3: s.lathe(Vector3(0.09,0.012,-0.07+k*0.045),[[0.014,0],[0.014,0.035],[0.011,0.040],[0,0.040]],18,Shaper.INDUSTRIAL_STEEL,STEEL)
			s.ell(Vector3(0.13,0.027,0.07),Vector3(0.016,0.015,0.016),16,8,Shaper.INDUSTRIAL_POLYMER if bad else Shaper.GLOW,Color("453028") if bad else Color("66de8a"))

static func carton(s: Shaper,tint: Color) -> void:
	bevel(s,Vector3(0,0.15,0),Vector3(0.50,0.30,0.36),0.008,Shaper.PAPER_KRAFT,Color("b89365"))
	for side: float in [-1,1]:
		b(s,Vector3(0,0.134,side*0.181),Vector3(0.484,0.093,0.002),Shaper.PAPER_KRAFT,tint)
	b(s,Vector3(0,0.301,0),Vector3(0.492,0.003,0.061),Shaper.INDUSTRIAL_POLYMER,Color("d4c29b"))
	b(s,Vector3(0.24,0.15,0),Vector3(0.012,0.296,0.061),Shaper.INDUSTRIAL_POLYMER,Color("cfb98d"))
	front_print(s,Vector3(-0.09,0.174,0.183),0.18,0.11,tint.darkened(0.2))
	top_print(s,Vector3(0.12,0.303,-0.10),0.17,0.104,tint)
	for i in 5:
		b(s,Vector3(-0.215+i*0.016,0.05,0.183),Vector3(0.005,0.025,0.0015),Shaper.PLAIN,INK)

static func pallet(s: Shaper) -> void:
	for k in 6:
		var z := -0.50+k*0.20
		bevel(s,Vector3(0,0.125,z),Vector3(1.10,0.03,0.10),0.004,Shaper.VENEER,Color("ae8d62").darkened(k%3*0.035))
		for x: float in [-0.45,0,0.45]:
			for off: float in [-0.021,0.021]:
				s.lathe(Vector3(x,0.140,z+off),[[0.008,0],[0.008,0.001],[0,0.001]],10,Shaper.INDUSTRIAL_STEEL,Color("636661"))
	for z: float in [-0.50,0,0.50]:
		for x: float in [-0.45,0,0.45]:
			bevel(s,Vector3(x,0.065,z),Vector3(0.15,0.09,0.10),0.004,Shaper.WOOD,Color("9d7b50"))
		bevel(s,Vector3(0,0.012,z),Vector3(1.10,0.024,0.10),0.003,Shaper.VENEER,Color("967348"))

static func assembly(s: Shaper,make: String,part: int,variant: int,built: bool,c: Color) -> void:
	# 补充现有三个部件的真实形体，沿用原变体颜色、组装局部坐标。
	match make:
		"奶":
			if part==0:
				for h: float in [0.03,0.275,0.295]:
					s.lathe(Vector3(0,h,0),[[0.110,0],[0.113,0.004],[0.110,0.008]],28,Shaper.INDUSTRIAL_POLYMER,WHITE)
			elif part==1:
				var y := 0.12 if built else 0.0
				s.lathe(Vector3(0,y+0.075,0),[[0.118,0],[0.118,0.025]],32,Shaper.PAPER_KRAFT,WHITE)
				bottle_print(s,0.121,y+0.052,0.056,c)
			else:
				var y := 0.40 if built else 0.0
				s.lathe(Vector3(0,y+0.055,0),[[0.041,0],[0.041,0.002],[0.035,0.002],[0.035,0]],24,Shaper.INDUSTRIAL_POLYMER,c.darkened(0.2))
		"月饼":
			if part==0:
				for x: float in [-0.13,0.13]:
					s.lathe(Vector3(x,0.122,0),[[0.110,0],[0.117,0],[0.117,0.006],[0.110,0.006]],24,Shaper.PAPER_KRAFT,Color("c7a777"))
			elif part==1:
				var y := 0.125 if built else 0.0
				for x: float in [-0.13,0.13]:
					cake(s,Vector3(x,y,0),0.111,0.086,Color("cf9851"))
			else:
				var y := 0.21 if built else 0.0
				var bottom := 0.112 if built else 0.0
				var skirt_h := y+0.052-bottom
				var mid := bottom+skirt_h*0.5
				for z: float in [-0.209,0.209]:
					bevel(s,Vector3(0,mid,z),Vector3(0.545,skirt_h,0.013),0.003,Shaper.PAPER_KRAFT,c.darkened(0.08))
				for x: float in [-0.268,0.268]:
					bevel(s,Vector3(x,mid,0),Vector3(0.013,skirt_h,0.405),0.003,Shaper.PAPER_KRAFT,c.darkened(0.10))
				for x: float in [-0.24,0.24]:
					b(s,Vector3(x,y+0.082,0),Vector3(0.007,0.003,0.38),Shaper.PAPER_KRAFT,GOLD)
				top_print(s,Vector3(0,y+0.087,0),0.286,0.18,c.darkened(0.25))
				flower(s,Vector3(0,y+0.091,-0.13),0.045,GOLD)
		"毛衣":
			if part==0:
				for z: float in [-0.12,-0.02,0.08,0.16]:
					for i in 14:
						var x := -0.182+i*0.028
						b(s,Vector3(x,0.072,z),Vector3(0.013,0.006,0.021),Shaper.WOOL,c.lightened(0.16))
				for x: float in [-0.235,0.235]: b(s,Vector3(x,0.07,0.09),Vector3(0.105,0.008,0.035),Shaper.WOOL,c.darkened(0.26))
			elif part==1:
				var y := 0.075 if built else 0.0
				for i in 10:
					b(s,Vector3(-0.127+i*0.028,y+0.048,-0.10 if built else 0.0),Vector3(0.013,0.006,0.095),Shaper.WOOL,c.darkened(0.12))
			else:
				var y := 0.10 if built else 0.0
				top_print(s,Vector3(0.125 if built else 0,y+0.03,0.08 if built else 0),0.12,0.06,c)
		"木板":
			if part==0:
				for x: float in [-0.19,0.19]:
					for z: float in [-0.16,0.16]:
						for y: float in [0.07,0.32]:
							b(s,Vector3(x,y,z+0.029),Vector3(0.022,0.024,0.003),Shaper.WOOD,c.darkened(0.3))
			elif part==1:
				var y := 0.40 if built else 0.0
				for z: float in [-0.21,0.21]:
					b(s,Vector3(0,y+0.071,z),Vector3(0.50,0.003,0.006),Shaper.VENEER,c.darkened(0.18))
				for z: float in [-0.13,0,0.13]:
					b(s,Vector3(0,y+0.071,z),Vector3(0.5,0.002,0.003),Shaper.VENEER,c.darkened(0.12))
			else:
				for z: float in [-0.16,0.16]:
					for x: float in [-0.16,0.16]:
						b(s,Vector3(x,0.212 if built else 0.052,z if built else z*0.25),Vector3(0.025,0.003,0.024),Shaper.WOOD,c.darkened(0.23))
		"砌块":
			if part==0:
				for x: float in [-0.25,0.25]:
					for z: float in [-0.16,0,0.16]:
						s.lathe(Vector3(x,0.07,z),[[0.012,0],[0.012,0.002],[0,0.002]],10,Shaper.INDUSTRIAL_STEEL,DARK)
			elif part==1:
				var y := 0.07 if built else 0.0
				for x: float in [-0.15,0.15]:
					for z: float in [-0.10,0.10]:
						b(s,Vector3(x,y+0.243,z),Vector3(0.24,0.003,0.025),Shaper.CONCRETE,Color("7d8681"))
			else:
				var y := 0.31 if built else 0.0
				top_print(s,Vector3(0.19,y+0.020,0),0.042,0.14,c)
		"轴":
			if part==0:
				for x: float in [-0.23,-0.10,0.10,0.23]:
					disc_x(s,x,0.08,0,0.058,0.011,Shaper.INDUSTRIAL_STEEL,STEEL.darkened(0.25))
			elif part==1:
				var x := -0.16 if built else 0.0
				for e: float in [-0.034,0.034]:
					sleeve(s,x+e,0.08,0,0.050,0.101,0.013,STEEL)
			else:
				var x := 0.18 if built else 0.0
				for i in 9:
					var a := i*TAU/9
					s.tube(Vector3(x-0.048,0.08+cos(a)*0.077,sin(a)*0.077),Vector3(x+0.048,0.08+cos(a)*0.077,sin(a)*0.077),0.004,0.004,6,Shaper.INDUSTRIAL_POLYMER,c.darkened(0.28))
		"书":
			if part==0:
				for i in 11:
					b(s,Vector3(0,0.008+i*0.008,0.151),Vector3(0.405,0.001,0.002),Shaper.PLAIN,Color("b6b2a3"))
			elif part==1:
				var y := 0.10 if built else 0.0
				top_print(s,Vector3(-0.035,y+0.029,0.015),0.205,0.17,c)
			else:
				var y := 0.126 if built else 0.0
				top_print(s,Vector3(0.10,y+0.020,0.005),0.055,0.17,c)
		"药板":
			if part==0:
				front_print(s,Vector3(0,0.047,0.157),0.24,0.041,c)
			elif part==1:
				var y := 0.09 if built else 0.0
				for i in 5:
					s.lathe(Vector3(-0.12+i*0.06,y+0.043,0.035),[[0.025,0],[0.025,0.002],[0.018,0.002],[0.018,0]],16,Shaper.INDUSTRIAL_STEEL,STEEL)
			else:
				var y := 0.133 if built else 0.0
				top_print(s,Vector3(0,y+0.04,0),0.31,0.19,c)
		"电路板":
			if part==0: board_trace(s,Vector3(0,0.046,0),0.44,0.30)
			elif part==1:
				var y := 0.05 if built else 0.0
				for i in 7:
					for side: float in [-1,1]:
						b(s,Vector3(-0.075+i*0.025,y+0.009,side*0.078),Vector3(0.009,0.012,0.025),Shaper.INDUSTRIAL_STEEL,STEEL)
			else:
				var y := 0.14 if built else 0.0
				for x: float in [-0.23,0.23]:
					for z: float in [-0.15,0.15]:
						s.lathe(Vector3(x,y+0.061,z),[[0.016,0],[0.016,0.005],[0,0.005]],12,Shaper.INDUSTRIAL_STEEL,STEEL)


static func edge_box(s: Shaper,p: Vector3,d: Vector3,mat: int,c: Color) -> void:
	if minf(d.x,minf(d.y,d.z))<0.018: b(s,p,d,mat,c)
	else: bevel(s,p,d,minf(0.009,minf(d.x,minf(d.y,d.z))*0.16),mat,c)

static func raw_detail(s: Shaper,make: String) -> void:
	match make:
		"奶":
			for side: float in [-1,1]:
				for x: float in [-0.285,-0.14,0,0.14,0.285]:
					b(s,Vector3(x,0.127,side*0.20),Vector3(0.023,0.212,0.023),Shaper.INDUSTRIAL_POLYMER,Color("275f8b"))
				b(s,Vector3(0,0.237,side*0.20),Vector3(0.60,0.030,0.033),Shaper.INDUSTRIAL_POLYMER,Color("285d83"))
				b(s,Vector3(0,0.073,side*0.20),Vector3(0.60,0.033,0.026),Shaper.INDUSTRIAL_POLYMER,Color("386e94"))
			for side: float in [-1,1]:
				for z: float in [-0.17,0,0.17]: b(s,Vector3(side*0.284,0.13,z),Vector3(0.033,0.218,0.027),Shaper.INDUSTRIAL_POLYMER,Color("275f8b"))
				for y: float in [0.06,0.24]: b(s,Vector3(side*0.284,y,0),Vector3(0.033,0.028,0.40),Shaper.INDUSTRIAL_POLYMER,Color("285d83"))
			bevel(s,Vector3(0,0.12,0.205),Vector3(0.24,0.10,0.023),0.006,Shaper.INDUSTRIAL_POLYMER,Color("2a5e87"))
			front_print(s,Vector3(0,0.12,0.219),0.22,0.08,Color("407da8"))
			for i in 8:
				var x := -0.21+(i%4)*0.14
				var z := -0.09+floori(i/4.0)*0.18
				s.lathe(Vector3(x,0.02+0.263,z),[[0.023,0],[0.025,0.006],[0.025,0.013],[0.018,0.013],[0.018,0]],22,Shaper.INDUSTRIAL_POLYMER,WHITE)
		"毛衣":
			for i in 6:
				var x := -0.2+(i%3)*0.2
				var z := -0.1+floori(i/3.0)*0.2
				var c := Color("a5503f") if i%2 else Color("efe6d4")
				for j in 7:
					var y := 0.02+j*0.039
					var r := lerpf(0.09,0.072,y/0.3)
					s.lathe(Vector3(x,y,z),[[r+0.001,0],[r+0.001,0.006]],16,Shaper.WOOL,c.darkened(0.12))
				s.lathe(Vector3(x,0.32,z),[[0.02,0],[0.026,0.007],[0.026,0.015],[0.012,0.015],[0.012,0]],16,Shaper.PAPER_KRAFT,Color("b2a185"))
		"木板":
			for x: float in [-0.34,0.34]:
				for z: float in [-0.141,0.141]:
					b(s,Vector3(x,0.067,z),Vector3(0.035,0.134,0.005),Shaper.INDUSTRIAL_POLYMER,Color("50665d"))
				b(s,Vector3(x,0.133,0),Vector3(0.035,0.004,0.28),Shaper.INDUSTRIAL_POLYMER,Color("50665d"))
			top_print(s,Vector3(0,0.134,0.07),0.14,0.08,Color("866244"))
		"轴":
			for j in 3:
				var y := 0.05+0.08*(j/2.0)
				var z := -0.05+0.1*(j%2)
				for x: float in [-0.405,0.405]: disc_x(s,x,y,z,0.047,0.035,Shaper.INDUSTRIAL_STEEL,STEEL.darkened(0.25))
				disc_x(s,0.22,y,z,0.047,0.025,Shaper.PAINT,Color("b88747"))
		"书":
			for j in 5:
				for i in 5:
					b(s,Vector3(0,j*0.05+0.01+i*0.008,0.231),Vector3(0.63,0.0015,0.002),Shaper.PLAIN,Color("bbb6a9"))
			for x: float in [-0.18,0.18]:
				b(s,Vector3(x,0.247,0),Vector3(0.031,0.003,0.46),Shaper.PAPER_KRAFT,Color("c7b28b"))
				b(s,Vector3(x,0.124,0.232),Vector3(0.031,0.248,0.003),Shaper.PAPER_KRAFT,Color("c7b28b"))
			top_print(s,Vector3(0,0.248,0.08),0.18,0.10,Color("727e8d"))
		_:
			var c := Color("b15c32") if make=="月饼" else Color("637f8a")
			for x: float in [-0.21,0.21]:
				s.path([Vector3(x,0.03,0),Vector3(x*1.45,0.14,0),Vector3(x,0.26,0)],0.004,6,Shaper.CLOTH,Color("bdb29b"))
			for x in 13:
				b(s,Vector3(-0.13+x*0.02,0.284,0),Vector3(0.005,0.004,0.054),Shaper.CLOTH,Color("e5d6bb"))
			front_print(s,Vector3(0,0.145,0.224),0.25,0.12,c)
			b(s,Vector3(0,0.105,0.225),Vector3(0.21,0.025,0.002),Shaper.PAPER_KRAFT,c)

static func moving_head(s: Shaper,make: String) -> void:
	match make:
		"奶":
			for z: float in [-0.085,0.085]: b(s,Vector3(0,0.16,z),Vector3(0.19,0.08,0.032),Shaper.INDUSTRIAL_STEEL,STEEL)
			s.lathe(Vector3(0,0.09,0),[[0.104,0],[0.104,0.013],[0.077,0.013],[0.077,0]],20,Shaper.INDUSTRIAL_STEEL,STEEL)
		"月饼":
			s.lathe(Vector3(0,0.05,0),[[0.112,0],[0.112,0.025],[0.093,0.026],[0.093,0]],28,Shaper.INDUSTRIAL_STEEL,Color("b4a48c"))
			for k in 8:
				var a := k*TAU/8
				s.ell(Vector3(0.052*cos(a),0.051,0.052*sin(a)),Vector3(0.014,0.004,0.014),8,4,Shaper.INDUSTRIAL_STEEL,DARK)
		"毛衣":
			for x: float in [-0.03,0.035]: b(s,Vector3(x,0.055,0.018),Vector3(0.017,0.013,0.095),Shaper.INDUSTRIAL_STEEL,STEEL)
			b(s,Vector3(0.025,0.35,-0.418),Vector3(0.12,0.07,0.036),Shaper.INDUSTRIAL_POLYMER,Color("446d8d"))
		"木板":
			# 锯片外缘护罩，视觉示意，无新增切割机制。
			s.lathe(Vector3(0,0.37,-0.055),[[0.035,0],[0.035,0.04],[0,0.04]],16,Shaper.INDUSTRIAL_POLYMER,Color("6b6e70"))
			for i in 18:
				var a := PI*i/17
				s.ell(Vector3(cos(a)*0.171,0.12+sin(a)*0.171,0),Vector3(0.007,0.008,0.011),6,4,Shaper.INDUSTRIAL_STEEL,STEEL.darkened(0.28))
		"砌块":
			bevel(s,Vector3(0,0.09,0),Vector3(0.29,0.065,0.24),0.01,Shaper.INDUSTRIAL_STEEL,DARK)
			for x: float in [-0.11,0.11]: s.lathe(Vector3(x,0.124,0),[[0.018,0],[0.018,0.055],[0,0.055]],12,Shaper.INDUSTRIAL_STEEL,STEEL)
		"轴":
			bevel(s,Vector3(0,0.11,0.22),Vector3(0.14,0.13,0.18),0.008,Shaper.INDUSTRIAL_STEEL,DARK)
			for x: float in [-0.041,0.041]:
				s.lathe(Vector3(x,0.178,0.24),[[0.022,0],[0.022,0.008],[0,0.008]],12,Shaper.INDUSTRIAL_STEEL,STEEL)
		"书":
			b(s,Vector3(0,0.12,0),Vector3(0.05,0.035,0.62),Shaper.INDUSTRIAL_POLYMER,Color("525d63"))
			for z: float in [-0.26,0.26]: b(s,Vector3(0,0.38,z),Vector3(0.08,0.10,0.04),Shaper.INDUSTRIAL_STEEL,STEEL)
		"药板","电路板":
			bevel(s,Vector3(0,0.075,0),Vector3(0.26,0.045,0.19),0.008,Shaper.INDUSTRIAL_STEEL,STEEL)
			for x: float in [-0.11,0.11]:
				for z: float in [-0.07,0.07]:
					s.lathe(Vector3(x,0.04,z),[[0.015,0],[0.015,0.05],[0,0.05]],12,Shaper.INDUSTRIAL_STEEL,STEEL.darkened(0.16))

static func blank_detail(s: Shaper,make: String) -> void:
	match make:
		"月饼":
			for k in 6: cake(s,Vector3(-0.5+k*0.2,0,0),0.09,0.035,Color("e1ca9a"))
		"毛衣":
			for x: float in [-0.6,0.6]:
				for i in 10: b(s,Vector3(x,0.032,-0.185+i*0.04),Vector3(0.025,0.004,0.016),Shaper.WOOL,Color("d4b899"))
		"木板":
			for z: float in [-0.15,-0.05,0.05,0.15]:
				b(s,Vector3(0,0.0325,z),Vector3(1.28,0.001,0.002),Shaper.VENEER,Color("9e744a"))
		"轴":
			for x: float in [-0.62,-0.40,0.40,0.62]:
				disc_x(s,x,-0.012,0,0.046,0.018,Shaper.INDUSTRIAL_STEEL,STEEL.darkened(0.22))
		"书":
			for i in 6: b(s,Vector3(0,0.005+i*0.005,0.201),Vector3(1.31,0.001,0.002),Shaper.PLAIN,Color("b7b4a5"))
		"电路板":
			for i in 4: board_trace(s,Vector3(-0.49+i*0.33,0.021,0),0.30,0.34)
		_:
			for i in 6: b(s,Vector3(-0.56+i*0.22,0.021,0),Vector3(0.17,0.004,0.32),Shaper.INDUSTRIAL_STEEL,STEEL)

## 工位近景。细节均在原有设备体量内或台面上，避免产生新障碍。
static func stations(s: Shaper,make: String,tint: Color) -> void:
	for x: float in [-17,-12,-7]:
		# 台下柜的薄钣金、门缝、把手、铰链和脚座。
		for i in 2:
			var xx := x-0.45+i*0.90
			bevel(s,Vector3(xx,0.50,-46.58),Vector3(0.79,0.65,0.035),0.008,Shaper.INDUSTRIAL_PAINT,tint.lightened(0.19))
			b(s,Vector3(xx,0.66,-46.55),Vector3(0.28,0.025,0.04),Shaper.INDUSTRIAL_STEEL,STEEL)
			for yy: float in [0.25,0.74]: b(s,Vector3(xx-0.36,yy,-46.545),Vector3(0.035,0.08,0.026),Shaper.INDUSTRIAL_STEEL,DARK)
		# 控制按键、铭牌和电缆接口只在立板后沿，不挡玩家原机头的移动空间。
		bevel(s,Vector3(x+0.68,1.52,-47.40),Vector3(0.35,0.37,0.09),0.01,Shaper.INDUSTRIAL_PAINT,DARK)
		b(s,Vector3(x+0.68,1.60,-47.35),Vector3(0.25,0.115,0.012),Shaper.SCREEN,Color("416b78"))
		for i in 3:
			s.tube(Vector3(x+0.57+i*0.11,1.43,-47.35),Vector3(x+0.57+i*0.11,1.43,-47.32),0.019,0.019,12,Shaper.INDUSTRIAL_POLYMER,[Color("af4540"),Color("d3a340"),Color("5d9270")][i],true)
		front_print(s,Vector3(x-0.68,1.83,-47.44),0.20,0.11,tint)
		match make:
			"奶","药板":
				for k in 3:
					var xx := x-0.42+k*0.41
					s.lathe(Vector3(xx,1.62,-47.23),[[0.044,0],[0.04,0.05],[0.06,0.07],[0.06,0.12],[0.04,0.14]],16,Shaper.INDUSTRIAL_STEEL,STEEL)
					s.path([Vector3(xx,1.76,-47.23),Vector3(xx,1.85,-47.23),Vector3(xx,1.85,-47.48)],0.025,8,Shaper.INDUSTRIAL_STEEL,STEEL)
			"月饼":
				for k in 3:
					var xx := x-0.56+k*0.45
					s.lathe(Vector3(xx,1.02,-47.37),[[0.10,0],[0.10,0.04],[0.09,0.045],[0.075,0.045],[0.075,0.005]],24,Shaper.INDUSTRIAL_STEEL,STEEL)
			"毛衣":
				for k in 3:
					var xx := x-0.45+k*0.36
					s.lathe(Vector3(xx,1.76,-47.40),[[0.09,0],[0.075,0.23],[0.035,0.25],[0,0.25]],20,Shaper.WOOL,[Color("d8c4a9"),tint,Color("8da5a9")][k])
					s.path([Vector3(xx,2.01,-47.40),Vector3(xx,2.11,-47.4),Vector3(x-0.29,2.11,-47.25)],0.004,5,Shaper.CLOTH,Color("ddd2bb"))
			"木板":
				for k in 5: b(s,Vector3(x-0.62+k*0.27,1.01,-47.36),Vector3(0.09,0.012,0.18),Shaper.INDUSTRIAL_STEEL,STEEL)
				s.path([Vector3(x+0.3,1.65,-47.32),Vector3(x+0.3,1.95,-47.32),Vector3(x+0.3,1.95,-47.60)],0.08,12,Shaper.INDUSTRIAL_PAINT,Color("c0a274"))
			"砌块":
				for xx: float in [x-0.57,x+0.38]:
					for yy: float in [1.16,1.48]:
						b(s,Vector3(xx,yy,-47.36),Vector3(0.14,0.10,0.15),Shaper.INDUSTRIAL_STEEL,STEEL)
			"轴":
				# 民用车床床身的视觉滑轨、护罩、手轮与排屑盘。
				for z: float in [-47.28,-47.12]:
					b(s,Vector3(x,1.008,z),Vector3(1.72,0.045,0.042),Shaper.INDUSTRIAL_STEEL,STEEL)
				s.tube(Vector3(x-0.63,1.26,-46.89),Vector3(x-0.63,1.26,-46.79),0.12,0.12,24,Shaper.INDUSTRIAL_STEEL,DARK,true)
				s.tube(Vector3(x-0.63,1.26,-46.78),Vector3(x-0.63,1.26,-46.75),0.07,0.07,24,Shaper.INDUSTRIAL_STEEL,STEEL,true)
				s.tube(Vector3(x-0.56,1.31,-46.76),Vector3(x-0.56,1.31,-46.69),0.016,0.016,10,Shaper.INDUSTRIAL_POLYMER,DARK,true)
			"书":
				for k in 6:
					b(s,Vector3(x-0.69+k*0.23,1.013,-47.33),Vector3(0.16,0.025,0.20),Shaper.PAPER_KRAFT,Color("dcdbce"))
				for yy: float in [1.20,1.50]:
					s.tube(Vector3(x-0.63,yy,-47.18),Vector3(x+0.63,yy,-47.18),0.067,0.067,20,Shaper.INDUSTRIAL_STEEL,STEEL,true)
			"电路板":
				for k in 3:
					var xx := x-0.52+k*0.33
					bevel(s,Vector3(xx,1.045,-47.36),Vector3(0.26,0.06,0.18),0.007,Shaper.INDUSTRIAL_POLYMER,Color("537c69"))
					front_print(s,Vector3(xx,1.05,-47.266),0.16,0.04,tint)
	# 检验台和合装区的实际垫板、外沿、工具挂架；没有重叠玩家取放点。
	for x: float in [-5.3,-3.8,-2.62,-1.38]:
		for zz: float in [-47.22,-46.82]:
			b(s,Vector3(x,1.015,zz),Vector3(0.66,0.012,0.022),Shaper.INDUSTRIAL_POLYMER,DARK.lightened(0.10))
	for x: float in [-20.45,-19.18,-17.72,-16.08]:
		# 物料托位两侧防滑条，中心仍为原摆放面。
		for side: float in [-1,1]:
			b(s,Vector3(x+side*0.415,1.119,-43),Vector3(0.022,0.008,0.65),Shaper.INDUSTRIAL_POLYMER,DARK)
		bevel(s,Vector3(x,0.76,-42.52),Vector3(0.60,0.10,0.022),0.003,Shaper.INDUSTRIAL_PAINT,DARK)
		front_print(s,Vector3(x,0.76,-42.505),0.34,0.06,tint)
	# 包装物流区：原仓库货架框架内的收纳梁、斜撑与角护。
	for z: float in [-49.12,-27.4]:
		for i in 7:
			var x := 9.88+i*1.52
			for yy: float in [0.60,1.90,3.22]:
				b(s,Vector3(x,yy,z+0.42),Vector3(1.42,0.065,0.075),Shaper.INDUSTRIAL_PAINT,Color("a67d44"))
			for xx: float in [x-0.7,x+0.7]:
				b(s,Vector3(xx,1.75,z+0.42),Vector3(0.07,3.46,0.07),Shaper.INDUSTRIAL_PAINT,Color("476174"))
				for yy: float in [0.18,1.42,2.72]:
					b(s,Vector3(xx,yy,z+0.462),Vector3(0.032,0.045,0.009),Shaper.PLAIN,DARK)
	# 贴原地坪的工位与物流边带，走道不增加碰撞和台阶。
	var lane := Color("d3ae51") if make in ["轴","木板","砌块"] else Color("607e8a")
	for z: float in [-39.0,-36.0]:
		for k in 13:
			var x := -17.5+k*1.7
			b(s,Vector3(x,0.082,z),Vector3(0.92,0.008,0.060),Shaper.INDUSTRIAL_PAINT,lane)
	for k in 9:
		var z := -46.4+k*1.97
		b(s,Vector3(10.15,0.084,z),Vector3(0.065,0.008,1.04),Shaper.INDUSTRIAL_PAINT,Color("d2a84d"))


## 固定设备接触遮蔽，轻量合批网格。没有碰撞，阴影随遮挡深度自然隐藏。
static var _contact_mesh: ArrayMesh
static func contact_layer() -> MeshInstance3D:
	if _contact_mesh==null:
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		for q in [
			Vector4(-17,-47,1.23,0.78),Vector4(-12,-47,1.23,0.78),Vector4(-7,-47,1.23,0.78),
			Vector4(-18.5,-43.15,3.15,0.88),Vector4(-3.35,-47.28,2.75,0.78),
			Vector4(-6.1,-39.1,1.55,1.17),Vector4(-20.26,-47.98,1.26,1.40),
			Vector4(-7,-31,13.4,1.08),Vector4(-3,-30.09,0.67,0.56),Vector4(-18,-31,1.4,1.1),Vector4(-12.4,-31,2.3,1.12),Vector4(-6,-31,1.85,0.7),Vector4(3.8,-31,1.4,0.70),
			Vector4(3.6,-48.4,4.4,1.3),Vector4(15,-49.15,6.4,0.86),Vector4(15,-27.4,6.4,0.86)]:
			for u: Vector2 in [Vector2(0,0),Vector2(1,1),Vector2(1,0),Vector2(0,0),Vector2(0,1),Vector2(1,1)]:
				s.set_normal(Vector3.UP)
				s.set_uv(u)
				s.add_vertex(Vector3(q.x+(u.x*2-1)*q.z,0.087,q.y+(u.y*2-1)*q.w))
		_contact_mesh = s.commit()
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://着色器/制造业接触阴影.gdshader")
		_contact_mesh.surface_set_material(0,mat)
	var mi := MeshInstance3D.new()
	mi.name = "固定设备接地遮蔽"
	mi.mesh = _contact_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 50.0
	return mi

static func main_machine(s: Shaper,make: String,tint: Color) -> void:
	for x: float in [-14.22,-10.68]:
		for z: float in [-31.68,-30.34]:
			bevel(s,Vector3(x,0.10,z),Vector3(0.33,0.08,0.32),0.013,Shaper.INDUSTRIAL_STEEL,DARK)
			for dx: float in [-0.12,0.12]:
				for dz: float in [-0.11,0.11]:
					s.lathe(Vector3(x+dx,0.143,z+dz),[[0.022,0],[0.022,0.012],[0,0.012]],10,Shaper.INDUSTRIAL_STEEL,STEEL)
	# 背部维修罩与通风栅；原交互面板不被遮住。
	for x: float in [-13.51,-12.40,-11.29]:
		bevel(s,Vector3(x,2.36,-31.855),Vector3(0.99,0.65,0.09),0.025,Shaper.INDUSTRIAL_PAINT,tint.darkened(0.12))
		for j in 7: b(s,Vector3(x-0.35+j*0.105,2.46,-31.91),Vector3(0.043,0.29,0.021),Shaper.INDUSTRIAL_POLYMER,DARK)
		b(s,Vector3(x,2.11,-31.92),Vector3(0.22,0.027,0.045),Shaper.INDUSTRIAL_STEEL,STEEL)
	for x: float in [-17.6,-15.1,-12.6,-10.1,-7.6,-5.1,-2.6,-0.1,2.4,4.4]:
		b(s,Vector3(x,0.78,-30.57),Vector3(0.44,0.105,0.09),Shaper.INDUSTRIAL_PAINT,tint.darkened(0.2))
		for xx: float in [x-0.15,x+0.15]: s.tube(Vector3(xx,0.78,-30.51),Vector3(xx,0.78,-30.49),0.019,0.019,12,Shaper.INDUSTRIAL_STEEL,STEEL,true)
	match make:
		"奶","药板":
			for x: float in [-13.62,-11.18]:
				s.lathe(Vector3(x,2.80,-31),[[0.24,0],[0.28,0.08],[0.28,0.43],[0.22,0.51],[0.07,0.55],[0,0.55]],28,Shaper.INDUSTRIAL_STEEL,STEEL)
				s.path([Vector3(x,3.35,-31),Vector3(x,3.50,-31),Vector3(-12.4,3.50,-31)],0.035,12,Shaper.INDUSTRIAL_STEEL,STEEL)
		"月饼","木板","轴","电路板":
			var count := 1 if make=="木板" else 3
			for i in count:
				var x := -12.4 if count==1 else -13.62+i*1.22
				var width := 2.6 if count==1 else 1.00
				var c := Color("a6afb2") if make in ["月饼","电路板"] else tint.darkened(0.25)
				bevel(s,Vector3(x,3.03,-31),Vector3(width,0.43,0.92),0.045,Shaper.INDUSTRIAL_PAINT,c)
				for k in 8: b(s,Vector3(x-width*0.39+k*width*0.11,3.25,-31),Vector3(width*0.045,0.025,0.74),Shaper.INDUSTRIAL_STEEL,DARK)
		"毛衣","书":
			for x: float in [-13.65,-12.4,-11.15]:
				s.tube(Vector3(x-0.46,2.97,-30.66),Vector3(x+0.46,2.97,-30.66),0.13,0.13,24,Shaper.INDUSTRIAL_STEEL,STEEL,true)
				for dx: float in [-0.45,0.45]: disc_x(s,x+dx,2.97,-30.66,0.17,0.055,Shaper.INDUSTRIAL_PAINT,tint)
				if make=="毛衣":
					for i in 9: disc_x(s,x-0.31+i*0.077,2.97,-30.66,0.135,0.014,Shaper.WOOL,Color("b49b82"))
		"砌块":
			for x: float in [-13.46,-11.34]:
				s.lathe(Vector3(x,2.8,-31),[[0.38,0],[0.38,0.12],[0.25,0.22],[0.25,0.42],[0,0.42]],24,Shaper.INDUSTRIAL_STEEL,STEEL.darkened(0.12))
				for i in 5: b(s,Vector3(x-0.2+i*0.1,3.1,-30.8),Vector3(0.048,0.25,0.13),Shaper.INDUSTRIAL_STEEL,DARK)

static func shelf_goods(s: Shaper,make: String,tint: Color) -> void:
	# 原货架上不再都是同种纸箱，行业实际物料形状、仓储标识与安全色。
	for z: float in [-49.12,-27.40]:
		for i: int in [0,2,4,6]:
			var x := 9.88+i*1.52
			for y: float in [0.57,1.87]:
				s.at(x,y,z)
				match make:
					"奶":
						for j in 3:
							s.lathe(Vector3(-0.24+j*0.24,0,0),[[0.072,0],[0.082,0.02],[0.082,0.20],[0.042,0.25],[0.033,0.29],[0.034,0.32],[0,0.32]],18,Shaper.INDUSTRIAL_POLYMER,WHITE)
							s.lathe(Vector3(-0.24+j*0.24,0.05,0),[[0.083,0],[0.083,0.10]],18,Shaper.PAPER_KRAFT,tint)
					"月饼","药板":
						for j in 2:
							var c := Color("b99555") if make=="月饼" else Color("e7e9dd")
							bevel(s,Vector3(0,0.07+j*0.12,0),Vector3(0.73,0.13,0.61),0.015,Shaper.PAPER_KRAFT,c)
							front_print(s,Vector3(0,0.07+j*0.12,0.308),0.28,0.085,tint)
					"毛衣":
						for j in 3:
							bevel(s,Vector3(0,0.07+j*0.11,0),Vector3(0.68,0.11,0.56),0.025,Shaper.WOOL,[Color("c5b29a"),tint,Color("718891")][j])
							for k in 5: b(s,Vector3(-0.22+k*0.11,0.075+j*0.11,0.284),Vector3(0.048,0.027,0.005),Shaper.WOOL,Color("dfd4bf"))
					"木板","书":
						for j in 4:
							bevel(s,Vector3(0,0.05+j*0.063,0),Vector3(0.81,0.055,0.58),0.007,Shaper.VENEER if make=="木板" else Shaper.PAPER_KRAFT,(Color("b58c5c") if make=="木板" else WHITE).darkened(j*0.045))
						for xx: float in [-0.24,0.24]: b(s,Vector3(xx,0.27,0),Vector3(0.037,0.008,0.59),Shaper.INDUSTRIAL_POLYMER,DARK)
					"砌块":
						for xx: float in [-0.22,0.22]:
							for zz: float in [-0.20,0.20]: bevel(s,Vector3(xx,0.12,zz),Vector3(0.36,0.24,0.045),0.006,Shaper.CONCRETE,Color("979b93"))
							for dx: float in [-0.16,0.16]: bevel(s,Vector3(xx+dx,0.12,0),Vector3(0.045,0.24,0.36),0.006,Shaper.CONCRETE,Color("979b93"))
					"轴":
						for j in 4: s.tube(Vector3(-0.39,0.07+j*0.058,-0.15+j*0.08),Vector3(0.39,0.07+j*0.058,-0.15+j*0.08),0.055,0.055,20,Shaper.INDUSTRIAL_STEEL,STEEL,true)
					"电路板":
						for j in 2:
							bevel(s,Vector3(-0.20+j*0.40,0.08,0),Vector3(0.35,0.16,0.61),0.016,Shaper.INDUSTRIAL_POLYMER,Color("454d52"))
							front_print(s,Vector3(-0.20+j*0.40,0.085,0.308),0.19,0.065,tint)
							board_trace(s,Vector3(-0.20+j*0.40,0.164,0),0.30,0.52)
				s.pop()
