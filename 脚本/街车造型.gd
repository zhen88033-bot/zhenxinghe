extends Shaper
## 街车共用的车轮、灯组与钣金。车头朝 -Z，米制尺寸沿用街上的停车距离。
const RUBBER := Color("20232b")
const BLACK := Color("141b24")
const SILVER := Color("bfc9d1")
const WINDOW := 31
const GLASS := Color("314657")
const RED := Color("b5202c")
const WHITE := Color("eff2ec")
const BODY := 40  # 车漆。UV.x 是到车窗边的距离（窗里为正），UV.y 是到最近一道缝的距离，UV2.x 负数是黑色下护板的高度

static var finish: ShaderMaterial

func _body_mesh() -> Mesh:
	if not finish:
		finish = ShaderMaterial.new()
		finish.shader = preload("res://着色器/街车.gdshader")
	var body := preload("res://脚本/减面.gd").lighter(mesh())  # 一辆两万多个面
	body.surface_set_material(0,finish)
	return body


# ───────── 车身 ─────────
## 每种车一张表。top 是车顶中线的侧影，belt 是腰线，都写成 [z, y]；glass 是前后风挡在 z 上的起止；
## doors 是车门缝，pillars 是侧窗之间的立柱。
const STYLES := {
	"轿车": {half=2.35, wide=0.91, r=0.325, axles=[-1.42,1.38], round=5.5, lean=0.17,
		top=[[-2.35,0.66],[-2.22,0.74],[-1.9,0.84],[-1.4,0.93],[-1.02,1.0],[-0.62,1.21],[-0.2,1.39],[0.2,1.46],[0.65,1.445],[1.1,1.35],[1.6,1.13],[1.86,1.06],[2.2,1.03],[2.35,0.93]],
		belt=[[-2.35,0.6],[-1.9,0.76],[-1.0,0.885],[0.5,0.93],[1.7,0.965],[2.2,0.93],[2.35,0.84]],
		front=[-1.02,-0.2], back=[1.0,1.8], doors=[-0.88,0.16,1.12], pillars=[0.16], side=[-0.86,1.42], clad=0.27, face="轿"},
	"越野": {half=2.32, wide=0.945, r=0.37, axles=[-1.4,1.38], round=6.5, lean=0.13,
		top=[[-2.32,0.86],[-2.2,0.95],[-1.8,1.03],[-1.25,1.09],[-0.98,1.16],[-0.55,1.45],[-0.25,1.61],[0.2,1.69],[1.2,1.69],[1.75,1.62],[2.05,1.36],[2.2,1.12],[2.32,1.0]],
		belt=[[-2.32,0.79],[-1.8,0.93],[-1.0,1.03],[0.6,1.07],[2.0,1.11],[2.32,0.94]],
		front=[-0.98,-0.25], back=[1.72,2.16], doors=[-0.84,0.16,1.12], pillars=[0.16,1.16], side=[-0.82,1.8], clad=0.42, face="越", rack=1.71},
	"两厢": {half=1.95, wide=0.86, r=0.3, axles=[-1.24,1.26], round=5.0, lean=0.14,
		top=[[-1.95,0.72],[-1.83,0.82],[-1.55,0.92],[-1.2,1.02],[-0.75,1.28],[-0.35,1.48],[0.1,1.55],[0.9,1.53],[1.35,1.43],[1.65,1.2],[1.83,1.03],[1.95,0.92]],
		belt=[[-1.95,0.65],[-1.55,0.81],[-0.9,0.93],[0.6,0.98],[1.6,1.02],[1.95,0.86]],
		front=[-1.2,-0.34], back=[1.33,1.78], doors=[-0.8,0.2,1.0], pillars=[0.2], side=[-0.86,1.36], clad=0.27, face="电"},
	"面包": {half=2.45, wide=0.9, r=0.33, axles=[-1.56,1.52], round=8.0, lean=0.1,
		top=[[-2.45,0.86],[-2.34,0.96],[-2.05,1.06],[-1.85,1.13],[-1.4,1.56],[-1.05,1.84],[-0.6,1.94],[1.6,1.95],[2.2,1.87],[2.38,1.5],[2.45,1.12]],
		belt=[[-2.45,0.78],[-2.0,0.97],[-1.4,1.05],[2.2,1.1],[2.45,1.0]],
		front=[-1.85,-1.0], back=[2.16,2.42], doors=[-1.08,0.02,1.2], pillars=[0.02,1.2], side=[-1.5,2.05], clad=0.3, face="轿"},
	"货车": {half=2.95, wide=0.98, r=0.38, axles=[-2.0,1.75], round=8.0, lean=0.07, range=[-2.95,-0.95],
		top=[[-2.95,1.12],[-2.84,1.22],[-2.62,1.62],[-2.42,1.98],[-2.15,2.1],[-1.1,2.12],[-0.95,2.05]],
		belt=[[-2.95,1.02],[-2.6,1.16],[-0.95,1.18]],
		front=[-2.87,-2.36], back=[9.0,9.0], doors=[-2.62,-1.2], pillars=[], side=[-2.7,-1.25], clad=0.42, face="货"},
	"公交": {half=5.6, wide=1.25, r=0.48, axles=[-3.55,3.3], round=16.0, lean=0.025,
		top=[[-5.6,1.02],[-5.56,1.2],[-5.42,2.2],[-5.3,2.78],[-5.0,3.0],[5.2,3.0],[5.5,2.85],[5.6,2.6]],
		belt=[[-5.6,0.92],[-5.4,1.06],[5.4,1.06],[5.6,1.02]],
		front=[-5.575,-5.3], back=[9.0,9.0], doors=[], pillars=[-4.1,-2.75,-1.4,-0.05,1.3,2.65,4.0], side=[-5.2,5.3], clad=0.36, face="公"},
}
static var _made := {}

## {mesh, half, wide, r, glass=[雨刷根部, 顺着风挡往上]}。没给颜色的，靠实例参数 coat 上色，同款共用一份网格
static func model(style: String, paint := Color(0,0,0,0)) -> Dictionary:
	if style=="出租": style = "轿车"
	var key := style+paint.to_html()
	if _made.has(key): return _made[key]
	var t: Dictionary = STYLES[style]
	var s := new()
	s._car(t,paint if paint.a>0 else Color("c9ccce"))
	var z: float = t.front[0]+0.06
	var up := Vector3(0,_curve(t.top,z+0.3)-_curve(t.top,z),0.3)
	_made[key] = {mesh=s._body_mesh(),half=t.half,wide=t.wide,r=t.r,glass=[Vector3(0,_curve(t.top,z)+0.02,z),up]}
	return _made[key]

# 过每个控制点的圆滑曲线
static func _curve(p: Array, z: float) -> float:
	if z<=p[0][0]: return p[0][1]
	for i in p.size()-1:
		if z>p[i+1][0]: continue
		var a: Array = p[maxi(i-1,0)]
		var b: Array = p[i]
		var c: Array = p[i+1]
		var d: Array = p[mini(i+2,p.size()-1)]
		var h: float = c[0]-b[0]
		var u: float = (z-b[0])/h
		var before: float = (b[1]-a[1])/maxf(b[0]-a[0],0.001) if i>0 else (c[1]-b[1])/h
		var after: float = (d[1]-c[1])/maxf(d[0]-c[0],0.001) if i+2<p.size() else (c[1]-b[1])/h
		var mid: float = (c[1]-b[1])/h
		# 斜率取小的那个，免得在平直的地方鼓包。
		var m0 := (before+mid)/2 if before*mid>0 else 0.0
		var m1 := (after+mid)/2 if after*mid>0 else 0.0
		m0 = signf(m0)*minf(absf(m0),2.5*minf(absf(before),absf(mid)))
		m1 = signf(m1)*minf(absf(m1),2.5*minf(absf(after),absf(mid)))
		return hermite(b[1],c[1],m0*h,m1*h,u)
	return p[-1][1]

static func hermite(a: float, b: float, ma: float, mb: float, u: float) -> float:
	var v := u*u
	var w := v*u
	return a*(2*w-3*v+1)+ma*(w-2*v+u)+b*(3*v-2*w)+mb*(w-v)

var _t := {}
var _zf := 0.0
var _zr := 0.0

func _plan(z: float) -> float:
	var u: float = absf((z-(_zf+_zr)/2)/((_zr-_zf)/2))
	return _t.wide*pow(maxf(0,1-pow(minf(u,0.9985),_t.round)),1.0/_t.round)

func _bulge(y: float, belt: float) -> float:
	var mid: float = _t.clad+0.27
	if y<mid: return 1-0.05*pow((mid-y)/0.32,2)
	return 1-0.045*pow((y-mid)/maxf(belt-mid,0.1),2)

## 车头（end=-1）或车尾（1）表面上横向 x、高 y 处的点，车灯、格栅都照这个弧面贴
func _nose(x: float, y: float, end: int, lift := 0.008) -> Vector3:
	var u: float = absf(x)/(_t.wide*_bulge(y,_curve(_t.belt,_zf+0.3 if end<0 else _zr-0.3)))
	var z := pow(maxf(0.0,1-pow(minf(u,0.999),_t.round)),1.0/_t.round)
	return Vector3(x+signf(x)*u*u*lift,y,(_zf+_zr)/2+end*((_zr-_zf)/2*z+lift))

func _car(t: Dictionary, paint: Color) -> void:
	_t = t
	_zf = t.get("range",[-t.half,t.half])[0]
	_zr = t.get("range",[-t.half,t.half])[1]
	var gap: float = t.r+0.055
	var axles: Array = t.axles.filter(func(z: float) -> bool: return z>_zf and z<_zr)
	var stations := []
	var pitch: float = 0.075 if t.half<3 else 0.15
	for i in ceili((_zr-_zf)/pitch)+1: stations.append(minf(_zf+i*pitch,_zr))
	for i in 9:
		var u := 0.24*pow(i/8.0,2)
		stations.append_array([_zf+u,_zr-u])
	for z: float in axles:
		for i in 17: stations.append(z-gap*cos(PI*i/16))
	stations.sort()
	var keep := []
	for z: float in stations:
		if keep.is_empty() or z-keep[-1]>0.006: keep.append(z)
	var rows := []
	for z: float in keep: rows.append(_row(z,axles,gap))
	var sway: float = -t.clad
	for side: float in [-1,1]:
		var flip := Vector3(side,1,1)
		for i in rows.size()-1:
			for k in rows[i].p.size()-1:
				var a: Dictionary = rows[i]
				var b: Dictionary = rows[i+1]
				if maxf(absf(a.p[k].y-a.p[k+1].y)+absf(a.p[k].x-a.p[k+1].x),absf(b.p[k].y-b.p[k+1].y)+absf(b.p[k].x-b.p[k+1].x))<0.0005: continue
				var n := [_normal(rows,i,k),_normal(rows,i,k+1),_normal(rows,i+1,k+1),_normal(rows,i+1,k)]
				_patch(a.p[k]*flip,a.p[k+1]*flip,b.p[k+1]*flip,b.p[k]*flip,n[0]*flip,n[1]*flip,n[2]*flip,n[3]*flip,paint,BODY,a.u[k],a.u[k+1],b.u[k+1],b.u[k],sway)
		# 头尾收口
		for end in [0,rows.size()-1]:
			var row: Dictionary = rows[end]
			var face := Vector3.FORWARD if end==0 else Vector3.BACK
			var none := Vector2(-1,1)
			for k in row.p.size()-1:
				var p: Vector3 = row.p[k]*flip
				var q: Vector3 = row.p[k+1]*flip
				_patch(p,q,Vector3(0,q.y,q.z),Vector3(0,p.y,p.z),face,face,face,face,paint,BODY,none,none,none,none,sway)
	# 底盘和轮舱里面
	box(-t.wide+0.27,0.2 if t.half<3 else 0.34,_zf+0.12,t.wide-0.27,t.r*2-0.08,_zr-0.12,PLAIN,BLACK)
	for z: float in t.axles:
		for side: float in [-1,1]:
			wheel(t.wide-0.015,z,t.r,side,t.half>2.8)
			if not axles.has(z): continue
			var lip := []
			for i in 17:
				var y: float = t.r+gap*sin(PI*i/16)
				lip.append(Vector3(side*(_plan(z)*_bulge(y,_curve(t.belt,z))-0.006),y,z-gap*cos(PI*i/16)))
			path(lip,0.017 if t.face!="越" else 0.034,6,PLAIN,RUBBER)
			# 轮舱内壁
			for i in 16:
				var p: Vector3 = lip[i]
				var q: Vector3 = lip[i+1]
				quad(p,q,Vector3(side*0.6,q.y,q.z),Vector3(side*0.6,p.y,p.z),Vector3.ZERO,PLAIN,BLACK)
	_lights(t)
	_trim(t,paint)
	if t.face=="货": _cargo(t,paint)
	if t.face=="公": _coach(t)

# 车身的一圈截面（右半边），从门槛到车顶中线
func _row(z: float, axles: Array, gap: float) -> Dictionary:
	var t := _t
	var top := _curve(t.top,z)
	var belt := minf(_curve(t.belt,z),top-0.03)
	var w := _plan(z)
	var base: float = (0.21 if t.half<3 else 0.33)+0.05*pow(absf(z-(_zf+_zr)/2)/((_zr-_zf)/2),6)
	for c: float in axles:
		var dz := absf(z-c)
		if dz<gap+0.001: base = maxf(base,t.r+sqrt(maxf(0,gap*gap-dz*dz)))
	base = minf(base,belt-0.03)
	var pts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var add := func(p: Vector3) -> void:
		pts.append(p)
		uvs.append(Vector2(_pane(p,top,belt,w),_seam(p,belt,w)))
	for k in 9:
		var y := lerpf(base,belt,k/8.0)
		add.call(Vector3(w*_bulge(y,belt),y,z))
	var tall := top-belt
	var n := lerpf(2.3,3.6 if t.half<5 else 7.0,smoothstep(0.08,0.4,tall))
	var edge := w*_bulge(belt,belt)
	for k in range(1,17):
		var a := k/16.0*PI/2
		var h := pow(sin(a),2/n)
		var x: float = edge*pow(maxf(cos(a),0),2/n)*(1-t.lean*h*smoothstep(0.1,0.45,tall)) if k<16 else 0.0
		add.call(Vector3(x,belt+tall*h,z))
	return {p=pts,u=uvs}

func _normal(rows: Array, i: int, k: int) -> Vector3:
	var row: PackedVector3Array = rows[i].p
	var lo: PackedVector3Array = rows[maxi(i-1,0)].p
	var hi: PackedVector3Array = rows[mini(i+1,rows.size()-1)].p
	var across := row[mini(k+1,row.size()-1)]-row[maxi(k-1,0)]
	if k==row.size()-1: across = Vector3(-1,0,0)
	var n := across.cross(hi[k]-lo[k])
	if n.length_squared()<1e-12: return Vector3.RIGHT
	n = n.normalized()
	var out := Vector3(row[k].x,row[k].y-0.6,0)
	return -n if n.dot(out)<0 else n

# 到车窗边的距离，窗里为正。前后风挡在两根斜柱之间，侧窗在腰线和车顶边梁之间
func _pane(p: Vector3, top: float, belt: float, w: float) -> float:
	var t := _t
	var d := -1.0
	var tall := top-belt
	var inner: float = w*(0.93-t.lean*0.9*smoothstep(0.05,0.55,tall))
	for g: Array in [t.front,t.back]:
		d = maxf(d,minf(minf(p.z-g[0]-0.03,g[1]-0.03-p.z),inner-0.045-p.x))
	var rail: float = 0.115 if t.half<3 else 0.5
	var side := minf(minf(p.y-belt-0.035,top-rail-p.y),minf(p.z-t.side[0],t.side[1]-p.z))
	side = minf(side,p.x-w*0.55)
	if p.z<t.front[1] and t.half<5: side = minf(side,p.x-inner-0.035)
	for z: float in t.pillars: side = minf(side,absf(p.z-z)-0.045)
	return maxf(d,side)

# 到最近一道门缝、机盖缝的距离，每过一道缝换一次正负号，着色器找过零的地方画线
func _seam(p: Vector3, belt: float, w: float) -> float:
	var t := _t
	var s := 1.0
	var near := 1.0
	for z: float in t.doors:
		if p.z>z: s = -s
		near = minf(near,absf(p.z-z))
	if t.half<3 and p.y>belt-0.001:
		if p.z<t.front[0]-0.03: return p.x-w*0.84
		if t.face=="轿" and p.z>t.back[1]+0.02: return s*(p.x-w*0.84)
	return s*maxf(near,maxf(t.clad+0.02-p.y,p.y-_curve(t.top,p.z)+0.07))

# ───────── 灯、格栅、保险杠 ─────────
## 贴在车头车尾弧面上的一块，边上可以收窄：横向 x0→x1，内侧高 a（下、上），外侧高 b
func skin(x0: float, x1: float, a: Vector2, b: Vector2, end: int, mat: int, c: Color, lift := 0.008, cuts := 8, light := 0.0) -> void:
	for i in cuts:
		var u0 := float(i)/cuts
		var u1 := float(i+1)/cuts
		var l0 := a.lerp(b,u0)
		var l1 := a.lerp(b,u1)
		for k in 2:
			var p := _nose(lerpf(x0,x1,u0),lerpf(l0.x,l0.y,k/2.0),end,lift)
			var q := _nose(lerpf(x0,x1,u1),lerpf(l1.x,l1.y,k/2.0),end,lift)
			var r := _nose(lerpf(x0,x1,u1),lerpf(l1.x,l1.y,(k+1)/2.0),end,lift)
			var v0 := _nose(lerpf(x0,x1,u0),lerpf(l0.x,l0.y,(k+1)/2.0),end,lift)
			var n := (r-p).cross(v0-q).normalized()
			if n.z*end<0: n = -n
			quad(p,q,r,v0,n,mat,c,PackedVector2Array([Vector2(light,0),Vector2(light,0),Vector2(light,0),Vector2(light,0)]))

func _lights(t: Dictionary) -> void:
	var w: float = t.wide
	var front := {"轿":0.585,"越":0.77,"电":0.64,"货":0.78,"公":0.72}[t.face] as float
	if t.half==2.45: front = 0.74
	var rear := {"轿":0.76,"越":0.95,"电":0.84,"货":0.62,"公":0.95}[t.face] as float
	if t.half==2.45: rear = 0.98
	for side: float in [-1,1]:
		var inner := 0.5*w*side
		var outer := 0.965*w*side
		# 大灯：黑底灯腔、两颗透镜、一条日行灯，外沿往后上方挑
		skin(inner,outer,Vector2(front-0.055,front+0.035),Vector2(front-0.03,front+0.085),-1,GLOSS,Color("20262d"),0.007)
		skin(inner,outer,Vector2(front+0.026,front+0.042),Vector2(front+0.07,front+0.092),-1,GLOW,Color("fff3dc"),0.012,8,2.4)
		for k: float in [0.6,0.72,0.83]:
			var p := _nose(k*w*side,front+(k-0.6)*0.12,-1,0.0)
			var f := Vector3(side*0.25,0,-1).normalized()
			tube(p,p+f*0.012,0.036,0.036,16,CHROME,SILVER,true,GLOW,Color("ffefd2"))
			for i in 1: tube(p+f*0.012,p+f*0.015,0.022,0.018,12,GLOW,Color("fff6e4"),true)
		# 雾灯和下进气口两角
		skin(0.6*w*side,0.86*w*side,Vector2(t.clad+0.05,t.clad+0.15),Vector2(t.clad+0.07,t.clad+0.17),-1,PLAIN,BLACK,0.006)
		var fog := _nose(0.71*w*side,t.clad+0.11,-1,0.006)
		tube(fog,fog+Vector3.FORWARD*0.012,0.033,0.03,14,GLOSS,WHITE,true)
		if t.face!="货":
			# 尾灯：外壳、发光条、倒车灯
			var tall := 0.07 if t.face in ["轿","电"] and t.half<2.4 else 0.15
			skin(0.48*w*side,0.965*w*side,Vector2(rear-tall*0.8,rear+0.03),Vector2(rear-tall,rear+0.05),1,GLOSS,RED,0.008)
			skin(0.5*w*side,0.955*w*side,Vector2(rear+0.004,rear+0.02),Vector2(rear+0.014,rear+0.036),1,GLOW,Color("ff3020"),0.013,8,2.6)
			skin(0.52*w*side,0.66*w*side,Vector2(rear-tall*0.7,rear-tall*0.7+0.03),Vector2(rear-tall*0.72,rear-tall*0.72+0.03),1,GLOSS,WHITE,0.013,3)
			skin(0.66*w*side,0.88*w*side,Vector2(t.clad+0.06,t.clad+0.09),Vector2(t.clad+0.06,t.clad+0.09),1,GLOSS,RED,0.008,4)
	if t.face in ["越","电"]: skin(-0.48*w,0.48*w,Vector2(rear+0.006,rear+0.022),Vector2(rear+0.006,rear+0.022),1,GLOW,Color("ff3020"),0.012,12,2.0)
	# 格栅：新能源车封住，其他是一排横条
	var g0: float = t.clad+0.2
	var g1 := front-0.0
	if t.face=="电":
		skin(-0.48*w,0.48*w,Vector2(front+0.02,front+0.034),Vector2(front+0.02,front+0.034),-1,GLOW,Color("fff3dc"),0.012,14,1.4)
	elif t.face!="公":
		skin(-0.42*w,0.42*w,Vector2(g0,g1),Vector2(g0,g1),-1,PLAIN,BLACK,0.008,14)
		for i in 5:
			var y := lerpf(g0+0.02,g1-0.02,i/4.0)
			skin(-0.41*w,0.41*w,Vector2(y-0.006,y+0.006),Vector2(y-0.006,y+0.006),-1,GLOSS,SILVER,0.02,14)
		skin(-0.44*w,0.44*w,Vector2(g1,g1+0.014),Vector2(g1,g1+0.014),-1,GLOSS,SILVER,0.018,14)
		var badge := _nose(0,(g0+g1)/2+0.01,-1,0.02)
		tube(badge,badge+Vector3.FORWARD*0.012,0.055,0.052,20,GLOSS,SILVER,true)
	skin(-0.52*w,0.52*w,Vector2(t.clad-0.02,t.clad+0.1),Vector2(t.clad-0.02,t.clad+0.1),-1,PLAIN,BLACK,0.008,14)
	for i in 3:
		var y: float = t.clad+0.01+i*0.03
		skin(-0.5*w,0.5*w,Vector2(y,y+0.008),Vector2(y,y+0.008),-1,PLAIN,Color("39414a"),0.016,12)
	if t.face!="货": skin(-0.6*w,0.6*w,Vector2(t.clad-0.02,t.clad+0.04),Vector2(t.clad-0.02,t.clad+0.04),1,PLAIN,BLACK,0.008,14)
	_plates(-_nose(0,0.4,-1).z,t.half,t.clad+0.13,(t.clad+0.2 if t.face=="轿" else t.clad+0.26) if t.face!="货" else 0.5)

func _plates(front: float, back: float, y0: float, y1: float) -> void:
	for d: float in [-1,1]:
		at(0,y0-0.485 if d<0 else y1-0.485,-front if d<0 else back,PI if d>0 else 0.0)
		box(-0.235,0.41,-0.031,0.235,0.56,0.02,PLAIN,BLACK)
		box(-0.22,0.422,-0.034,0.22,0.548,-0.031,GLOSS,Color("155398"))
		# 七段笔画，仅为虚构的装饰号牌。
		for j in 7:
			var x := 0.18-j*0.06
			var mask: int = [119,124,91,102,7,111,63][j]
			for segment in 7:
				if not (mask & (1<<segment)): continue
				var offset: Vector2 = [Vector2(0,1),Vector2(1,0.5),Vector2(1,-0.5),Vector2(0,-1),Vector2(-1,-0.5),Vector2(-1,0.5),Vector2.ZERO][segment]
				var h := 0.485+offset.y*0.034
				var cx := x-offset.x*0.016
				var dx := 0.018 if offset.x==0 else 0.004
				var dy := 0.004 if offset.x==0 else 0.017
				quad(Vector3(cx-dx,h-dy,-0.037),Vector3(cx+dx,h-dy,-0.037),Vector3(cx+dx,h+dy,-0.037),Vector3(cx-dx,h+dy,-0.037),Vector3.FORWARD,PLAIN,WHITE)
		pop()

# 后视镜、门把手、腰线亮条、天线、行李架、排气管
func _trim(t: Dictionary, paint: Color) -> void:
	var small: bool = t.half<2.8
	for side: float in [-1,1]:
		var z: float = t.side[0]+0.1
		var belt := _curve(t.belt,z)
		if t.face!="公":
			var x: float = side*_plan(z)*0.95
			var m := Vector3(x+side*0.16,belt+(0.1 if small else 0.32),z-0.02)
			tube(Vector3(x-side*0.02,belt+0.02,z),m-Vector3(side*0.06,0.03,0),0.024,0.02,8,PLAIN,BLACK)
			var big := Vector3(0.11,0.075,0.07) if small else Vector3(0.08,0.17,0.06)
			_shell(m,big,paint)
			_shell(m+Vector3(0,0,0.03),big*Vector3(0.88,0.84,0.62),Color(-1,0,0))
		for i in t.doors.size()-1:
			var h: float = t.doors[i+1]-0.16
			var y := _curve(t.belt,h)-0.105
			var x: float = side*_plan(h)*_bulge(y,_curve(t.belt,h))
			ell(Vector3(x-side*0.004,y,h),Vector3(0.012,0.026,0.1),12,5,PLAIN,BLACK)
			tube(Vector3(x+side*0.018,y+0.006,h-0.085),Vector3(x+side*0.018,y+0.006,h+0.085),0.011,0.011,8,GLOSS,SILVER,true)
		if small:
			var line := []
			for i in 17:
				var q := lerpf(t.side[0]+0.02,t.side[1],i/16.0)
				var y := _curve(t.belt,q)
				line.append(Vector3(side*(_plan(q)*_bulge(y,y)+0.001),y+0.028,q))
			path(line,0.008,5,GLOSS,SILVER)
		if t.has("rack"):
			path([Vector3(side*0.6,t.rack-0.05,-0.15),Vector3(side*0.6,t.rack+0.03,-0.02),Vector3(side*0.6,t.rack+0.03,1.45),Vector3(side*0.6,t.rack-0.06,1.6)],0.017,8,GLOSS,SILVER)
		if t.face in ["轿","越"]:
			var e := Vector3(side*0.55,t.clad-0.02,t.half-0.03)
			tube(e-Vector3(0,0,0.12),e+Vector3(0,0,0.03),0.036,0.036,14,GLOSS,SILVER,false)
	if small:
		var z: float = t.back[0]-0.1 if t.back[0]<3 else 1.7
		var y := _curve(t.top,z)
		box(-0.02,y-0.02,z-0.07,0.02,y+0.05,z+0.05,PLAIN,BLACK)

# 光滑的小壳子；c.r<0 画成镜片
func _shell(o: Vector3, r: Vector3, c: Color) -> void:
	ell(o,r,14,8,GLOSS if c.r<0 else BODY_PLAIN,SILVER if c.r<0 else c)
const BODY_PLAIN := 41

func _cargo(t: Dictionary, paint: Color) -> void:
	var w := 1.03
	var top := 2.55
	for x: float in [-0.42,0.42]: box(x-0.05,0.5,-0.95,x+0.05,0.68,t.half-0.05,PLAIN,BLACK)
	box(-w,0.78,-0.82,w,top,t.half,GLOSS,Color("e9e6dc"))
	for side: float in [-1,1]:
		box(side*w-0.012,1.45,-0.75,side*w+0.012,1.72,t.half-0.07,BODY_PLAIN,paint)
		for i in 14: box(side*w-0.014,0.9,-0.7+i*0.27,side*w+0.014,2.45,-0.685+i*0.27,GLOSS,Color("d4d1c6"))
		for y: float in [0.78,top]:
			box(side*w-0.03,y-0.04,-0.84,side*w+0.03,y+0.04,t.half+0.01,GLOSS,SILVER)
		for z: float in [-0.82,t.half]: box(side*w-0.03,0.78,z-0.03,side*w+0.03,top,z+0.02,GLOSS,SILVER)
		# 侧防护栏、挡泥板、油箱
		for y: float in [0.42,0.6]: box(side*0.95-0.015,y,-0.7,side*0.95+0.015,y+0.05,1.2,GLOSS,SILVER)
		box(side*0.72-0.16,0.16,2.2,side*0.72+0.16,0.6,2.215,PLAIN,RUBBER)
		quad(Vector3(side*0.8-0.14,0.55,t.half+0.02),Vector3(side*0.8+0.14,0.55,t.half+0.02),Vector3(side*0.8+0.14,0.68,t.half+0.02),Vector3(side*0.8-0.14,0.68,t.half+0.02),Vector3.BACK,GLOSS,RED)
		quad(Vector3(side*0.8-0.12,0.6,t.half+0.024),Vector3(side*0.8+0.12,0.6,t.half+0.024),Vector3(side*0.8+0.12,0.63,t.half+0.024),Vector3(side*0.8-0.12,0.63,t.half+0.024),Vector3.BACK,GLOW,Color("ff3020"),PackedVector2Array([Vector2(3,0),Vector2(3,0),Vector2(3,0),Vector2(3,0)]))
		# 后门铰链和锁杆
		tube(Vector3(side*0.26,0.86,t.half+0.03),Vector3(side*0.26,2.48,t.half+0.03),0.016,0.016,10,GLOSS,SILVER)
		for y: float in [0.95,1.65,2.35]:
			box(side*0.26-0.045,y,t.half,side*0.26+0.045,y+0.05,t.half+0.05,GLOSS,Color("5a6670"))
			box(side*0.9-0.07,y,t.half,side*0.9+0.07,y+0.05,t.half+0.03,GLOSS,SILVER)
	box(-0.008,0.8,t.half,0.008,top,t.half+0.008,PLAIN,BLACK)
	box(-0.9,0.42,t.half-0.03,0.9,0.5,t.half+0.03,GLOSS,SILVER)

func _coach(t: Dictionary) -> void:
	var w: float = t.wide
	# 车顶空调、线路屏、车门、散热格栅
	box(-0.95,2.96,-3.0,0.95,3.16,-0.2,GLOSS,WHITE)
	box(-0.8,2.96,1.0,0.8,3.12,3.0,GLOSS,WHITE)
	for i in 14: box(-0.8,3.16,-2.85+i*0.19,0.8,3.17,-2.78+i*0.19,PLAIN,RUBBER)
	at(0,2.6,-5.41)
	box(-0.98,-0.14,-0.02,0.98,0.15,0.2,PLAIN,BLACK)
	var display := ["011111000000100","100000100000010","111111101111111","100000100000010","010001000000100"]
	for row in display.size():
		for col in display[row].length():
			if display[row][col]=="0": continue
			var o := Vector3((7-col)*0.049,0.095-row*0.047,-0.026)
			quad(o+Vector3(-0.019,-0.019,0),o+Vector3(0.019,-0.019,0),o+Vector3(0.019,0.019,0),o+Vector3(-0.019,0.019,0),Vector3.FORWARD,GLOW,Color("ffad32"),PackedVector2Array([Vector2(2,0),Vector2(2,0),Vector2(2,0),Vector2(2,0)]))
	pop()
	for side: float in [-1,1]:
		box(side*w-0.004,0.9,-5.25,side*w+0.004,0.98,5.25,GLOSS,WHITE)
		path([Vector3(side*1.12,2.72,-5.3),Vector3(side*1.3,2.75,-5.62),Vector3(side*1.34,2.55,-5.68)],0.022,8,PLAIN,BLACK)
		ell(Vector3(side*1.34,2.34,-5.66),Vector3(0.1,0.21,0.055),14,8,PLAIN,RUBBER)
		quad(Vector3(side*1.34-0.08,2.17,-5.6),Vector3(side*1.34+0.08,2.17,-5.6),Vector3(side*1.34+0.08,2.5,-5.6),Vector3(side*1.34-0.08,2.5,-5.6),Vector3.BACK,GLOSS,SILVER)
		for i in 7: box(side*w-0.008,0.5+i*0.055,4.3,side*w+0.008,0.525+i*0.055,5.2,PLAIN,RUBBER)
		for q: float in [-1.0,1.2,2.2]: box(side*w-0.006,0.42,q,side*w+0.006,0.86,q+0.012,PLAIN,BLACK)
	for z: float in [-4.72,0.35]:
		box(w-0.02,0.36,z-0.62,w+0.006,2.62,z+0.62,PLAIN,BLACK)
		for d: float in [-1,1]:
			box(w+0.006,0.52,z+d*0.3-0.26,w+0.012,2.5,z+d*0.3+0.26,WINDOW,GLASS)
			tube(Vector3(w+0.03,1.0,z+d*0.07),Vector3(w+0.03,1.7,z+d*0.07),0.012,0.012,8,GLOSS,SILVER)
		box(w,0.37,z-0.6,w+0.012,0.42,z+0.6,PLAIN,Color("ecb444"))
	box(-1.0,1.35,5.585,1.0,2.45,5.62,WINDOW,GLASS)
	for i in 8: box(-0.8,0.62+i*0.045,5.6,0.8,0.64+i*0.045,5.625,PLAIN,BLACK)

# ───────── 车轮 ─────────
## 胎面带花纹沟，铝圈双辐条，里面看得见刹车盘和卡钳
func wheel(x: float, z: float, r: float, side: float, heavy := false) -> void:
	var first := (_surface(PLAIN).s as PackedVector2Array).size()
	var n := Vector3.RIGHT*side
	var c := Vector3(x*side,r,z)
	var depth := 0.28 if heavy else 0.215
	var sides := 36
	var rim := r*(0.66 if heavy else 0.72)
	# 从内到外：[轴向, 半径, 材质, 颜色]
	var ring := func(q: Array, mat: int, color: Color) -> void:
		for i in q.size()-1: tube(c+n*q[i][0],c+n*q[i+1][0],q[i][1],q[i+1][1],sides,mat,color)
	ring.call([[-depth,rim],[-depth+0.012,r*0.95],[-depth+0.035,r],[-0.036,r],[-0.01,r*0.955],[0.002,r*0.86],[-0.004,rim]],PLAIN,RUBBER)
	for k in 3:
		var o := -depth+0.06+k*(depth-0.1)/2.5
		tube(c+n*o,c+n*(o+0.008),r+0.0012,r+0.0012,sides,PLAIN,BLACK)
	for i in 30:
		var a := TAU*i/30
		var u := Vector3(0,sin(a),cos(a))
		tube(c+n*-0.03+u*r*0.992,c+n*-0.006+u*r*0.94,0.004,0.003,4,PLAIN,BLACK)
	ring.call([[-0.002,rim],[0.004,rim*0.985],[-0.014,rim*0.93],[-0.1,rim*0.9]],GLOSS,SILVER)
	tube(c-n*0.105,c-n*0.1,rim*0.9,rim*0.9,sides,PLAIN,BLACK,true)
	tube(c-n*0.09,c-n*0.075,rim*0.66,rim*0.66,28,GLOSS,Color("7c848b"),true)
	var count := 8 if heavy else 5
	for i in count:
		for twin: float in ([0.0] if heavy else [-0.17,0.17]):
			var a := TAU*i/count+twin
			var u := Vector3(0,sin(a),cos(a))
			var b := TAU*i/count+twin*0.45
			var o := Vector3(0,sin(b),cos(b))
			var v := n.cross(u)*(0.032 if heavy else 0.017)
			var p := c+o*rim*0.2-n*0.012
			var q := c+u*rim*0.95-n*0.006
			quad(p-v*1.25,p+v*1.25,q+v,q-v,n,GLOSS,SILVER)
			for d: float in [-1,1]:
				quad(p+v*1.25*d,q+v*d,q+v*d-n*0.035,p+v*1.25*d-n*0.035,v*d,GLOSS,Color("8d959b"))
	tube(c-n*0.03,c+n*0.002,rim*0.27,rim*0.22,18,GLOSS,SILVER,true)
	for i in 5:
		var a := TAU*(i+0.5)/5
		var p := c+Vector3(0,sin(a),cos(a))*rim*0.17
		tube(p,p+n*0.008,0.011,0.009,6,GLOSS,Color("596472"),true)
	# 只标记轮胎与轮毂，轮拱和侧裙不随轮子转动。
	var marks: PackedVector2Array = surf.solid.s
	for i in range(first,marks.size()): marks[i] = Vector2(r,z)
	surf.solid.s = marks
