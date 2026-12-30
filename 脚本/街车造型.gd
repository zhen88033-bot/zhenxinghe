extends Shaper
## 街车共用的车身、车轮、灯组与车厢。车头朝 -Z，左舵，米制尺寸沿用街上的停车距离。
## 车身网格只管弧面；车窗、门缝、车灯、格栅由 着色器/街车.gdshader 按坐标画，尺寸从 STYLES 填进材质。
const RUBBER := Color("20232b")
const BLACK := Color("141b24")
const SILVER := Color("bfc9d1")
const WINDOW := 31
const GLASS := Color("314657")
const RED := Color("b5202c")
const WHITE := Color("eff2ec")
# 街车.gdshader 里的材质编号
const BODY := 40        # 车身弧面。UV 是离腰线、离车顶多远，UV2.y 是离前柱多远
const BODY_PLAIN := 41  # 别处的同色漆面
const DRIVER := 42      # 司机、副驾；UV.x 为 1 的是上衣。crew 参数为 0 时不画
const MATE := 43
const BRAKE := 44       # 刹车灯，UV.x 是夜里当尾灯亮几成
const PLATE := 45       # 号牌，UV 铺满；x 从 2 起的是绿牌
const TYRE := 46
const ALLOY := 47       # 轮毂，UV.x 是受光几成
const TAPE := 48        # 红白反光贴
const TRIM := 49        # 车厢里的硬塑料和布
const SOFT := 50        # 皮座垫、把套

static var finish: ShaderMaterial
static var _paints := {}   # 车型 -> [车漆, 玻璃]

## 车漆材质。不带车型的给两轮车、公交用
static func paint_for(style := "") -> Array:
	if _paints.has(style): return _paints[style]
	var body := ShaderMaterial.new()
	body.shader = preload("res://着色器/街车.gdshader")
	body.set_shader_parameter("marks",preload("res://资源/贴图/车牌字.png"))
	var pane: ShaderMaterial
	if style:
		var t: Dictionary = STYLES[style]
		pane = ShaderMaterial.new()
		pane.shader = preload("res://着色器/街车玻璃.gdshader")
		var span: Array = t.get("range",[-t.half,t.half])
		var posts: Array = t.pillars+[99.0,99.0,99.0,99.0]
		for m: ShaderMaterial in [body,pane]:
			if t.has("pillar"): m.set_shader_parameter("pillar_plane",t.pillar)
			m.set_shader_parameter("cowl",Vector4(t.front[0],t.front[1],t.back[0],t.back[1]))
			m.set_shader_parameter("flank",Vector4(t.side[0],t.side[1],t.side[2],t.rail))
			m.set_shader_parameter("posts",Vector4(posts[0],posts[1],posts[2],posts[3]))
		pane.set_shader_parameter("film",t.film)
		body.set_shader_parameter("ends",Vector4(span[0],span[1],t.clad,t.wide))
		body.set_shader_parameter("arches",Vector4(t.axles[0],t.axles[1],t.r,t.r+ARCH))
		for m: ShaderMaterial in [body,pane]: m.set_shader_parameter("doors",Vector4(t.doors[0],t.doors[1],t.doors[2],t.rail-0.045))
		for key: String in ["lamp","tail","sweep","mouth","chin","boot"]: body.set_shader_parameter(key,t.get(key,Vector4.ZERO))
		body.set_shader_parameter("face",["轿","越","电","货"].find(t.face))
	_paints[style] = [body,pane]
	return _paints[style]

## 两轮车、公交这些不分车型的
func _body_mesh() -> Mesh:
	return _finished("")

func _finished(style: String) -> Mesh:
	var mats := paint_for(style)
	if not finish: finish = paint_for("")[0]
	var body := preload("res://脚本/减面.gd").lighter(mesh())  # 一辆两万来个面
	for i in body.get_surface_count():
		if body.surface_get_name(i)=="玻璃":
			if mats[1]: body.surface_set_material(i,mats[1])
		else: body.surface_set_material(i,mats[0])
	return body


# ───────── 车身 ─────────
const ARCH := 0.05   # 轮胎到轮拱
## 每种车一张表。top 是车顶中线的侧影，belt 是腰线，都写成 [z, y]；front、back 是前后风挡在 z 上的起止；
## doors 是前门前缝、中缝、后门后缝，pillars 是侧窗之间的立柱；side 是侧窗前后端和后端前倾的斜率，rail 是侧窗上沿离车顶多高。
## film 是前风挡、前门、后门、后风挡的贴膜深浅。lamp、tail、sweep、mouth、chin、boot 见 着色器/街车.gdshader。
## seats 是一排排座位的 z，sit 是坐垫多高；nose、rump 是车头、车尾的侧面轮廓 [y, 往里缩多少]。
const STYLES := {
	"轿车": {half=2.35, wide=0.91, r=0.335, axles=[-1.42,1.38], round=5.0, lean=0.19, rail=0.105, spokes="双辐",
		pillar=Vector4(0.82,0.959,0.21,0.448),
		top=[[-2.35,0.65],[-2.335,0.70],[-2.28,0.749],[-2.1,0.80],[-1.7,0.867],[-1.3,0.92],[-1.02,0.964],[-0.62,1.188],[-0.2,1.386],[0.18,1.458],[0.54,1.462],[0.94,1.405],[1.36,1.23],[1.78,1.072],[2.05,1.064],[2.26,1.081],[2.33,1.043],[2.35,0.96]],
		belt=[[-2.35,0.57],[-2.2,0.66],[-1.8,0.775],[-1.0,0.875],[0.5,0.915],[1.7,0.965],[2.2,0.955],[2.35,0.88]],
		front=[-1.03,-0.2], back=[0.98,1.76], doors=[-0.9,0.16,1.13], pillars=[0.16], side=[-0.86,1.56,0.62], clad=0.27, face="轿",
		film=Vector4(0.22,0.38,0.62,0.7), seats=[0.0,0.92], sit=0.5,
		nose=[[0.2,0.10],[0.3,0.035],[0.42,0.0],[0.52,0.004],[0.63,0.04],[0.72,0.085]], rump=[[0.2,0.12],[0.32,0.03],[0.46,0.0],[0.62,0.02],[0.82,0.055],[0.98,0.03],[1.05,0.02]],
		lamp=Vector4(0.50,1.17,0.585,0.655), tail=Vector4(0.44,1.12,0.80,0.90), sweep=Vector4(0.10,0.05,0.035,0.0),
		mouth=Vector4(0.44,0.36,0.455,0.665), chin=Vector4(0.50,0.29,0.385,0.80), boot=Vector4(0.66,1.80,0.60,0.44), tag=[0.425,0.725]},
	"越野": {half=2.32, wide=0.945, r=0.375, axles=[-1.4,1.38], round=5.5, lean=0.14, rail=0.15, spokes="五辐",
		pillar=Vector4(0.864,1.105,0.20,0.565),
		top=[[-2.32,0.80],[-2.305,0.86],[-2.25,0.915],[-2.05,0.975],[-1.6,1.035],[-1.2,1.075],[-0.98,1.115],[-0.6,1.37],[-0.28,1.57],[0.15,1.68],[0.8,1.70],[1.4,1.68],[1.75,1.62],[2.02,1.36],[2.18,1.14],[2.27,1.10],[2.32,1.02]],
		belt=[[-2.32,0.74],[-2.1,0.85],[-1.6,0.94],[-1.0,1.015],[0.6,1.055],[1.7,1.10],[2.1,1.06],[2.32,0.94]],
		front=[-1.0,-0.26], back=[1.72,2.14], doors=[-0.86,0.16,1.13], pillars=[0.16,1.14], side=[-0.82,1.86,0.42], clad=0.36, face="越", rack=1.71,
		film=Vector4(0.24,0.42,0.80,0.84), seats=[0.0,0.92], sit=0.68,
		nose=[[0.25,0.12],[0.36,0.035],[0.5,0.0],[0.7,0.004],[0.82,0.03],[0.9,0.07]], rump=[[0.25,0.12],[0.38,0.02],[0.52,0.0],[0.7,0.03],[0.95,0.045],[1.1,0.03]],
		lamp=Vector4(0.54,1.16,0.745,0.835), tail=Vector4(0.50,1.13,0.90,1.02), sweep=Vector4(0.07,0.045,0.03,0.016),
		mouth=Vector4(0.50,0.42,0.52,0.83), chin=Vector4(0.52,0.38,0.46,0.83), boot=Vector4(0.74,1.66,0.68,0.58), tag=[0.49,0.80]},
	"两厢": {half=1.95, wide=0.86, r=0.315, axles=[-1.24,1.26], round=4.4, lean=0.15, rail=0.115, spokes="风轮",
		pillar=Vector4(0.763,1.015,0.17,0.48),
		top=[[-1.95,0.68],[-1.93,0.74],[-1.86,0.79],[-1.65,0.87],[-1.4,0.945],[-1.2,1.005],[-0.75,1.27],[-0.35,1.46],[0.1,1.545],[0.7,1.54],[1.2,1.47],[1.5,1.32],[1.75,1.09],[1.87,1.03],[1.95,0.94]],
		belt=[[-1.95,0.62],[-1.6,0.78],[-0.9,0.92],[0.6,0.97],[1.5,1.02],[1.95,0.87]],
		front=[-1.2,-0.36], back=[1.22,1.72], doors=[-0.8,0.2,1.02], pillars=[0.2], side=[-0.86,1.36,0.5], clad=0.27, face="电",
		film=Vector4(0.20,0.36,0.66,0.74), seats=[0.05,0.86], sit=0.56,
		nose=[[0.2,0.11],[0.3,0.03],[0.42,0.0],[0.56,0.004],[0.7,0.04],[0.8,0.08]], rump=[[0.2,0.11],[0.32,0.02],[0.46,0.0],[0.62,0.02],[0.85,0.04],[1.05,0.02]],
		lamp=Vector4(0.47,1.08,0.615,0.695), tail=Vector4(0.42,1.05,0.80,0.90), sweep=Vector4(0.075,0.04,0.03,0.014),
		mouth=Vector4.ZERO, chin=Vector4(0.44,0.29,0.41,0.74), boot=Vector4(0.64,1.20,0.60,0.47), tag=[0.49,0.70]},
	"面包": {half=2.45, wide=0.9, r=0.335, axles=[-1.56,1.52], round=7.0, lean=0.1, rail=0.21, spokes="钢圈",
		pillar=Vector4(0.81,1.135,0.105,0.81),
		top=[[-2.45,0.82],[-2.43,0.89],[-2.36,0.94],[-2.1,1.02],[-1.85,1.10],[-1.42,1.53],[-1.08,1.82],[-0.65,1.93],[0.4,1.955],[1.7,1.945],[2.15,1.88],[2.34,1.62],[2.42,1.25],[2.45,1.08]],
		belt=[[-2.45,0.75],[-2.0,0.95],[-1.4,1.03],[0.5,1.06],[2.2,1.08],[2.45,0.98]],
		front=[-1.86,-1.02], back=[2.16,2.40], doors=[-1.12,0.02,1.18], pillars=[0.02,1.18], side=[-1.5,2.08,0.1], clad=0.3, face="轿",
		film=Vector4(0.22,0.36,0.74,0.78), seats=[-0.62,0.45,1.4], sit=0.76,
		nose=[[0.22,0.10],[0.32,0.03],[0.46,0.0],[0.62,0.004],[0.8,0.03],[0.92,0.07]], rump=[[0.22,0.09],[0.34,0.01],[0.5,0.0],[0.9,0.02],[1.1,0.03]],
		lamp=Vector4(0.50,1.13,0.71,0.80), tail=Vector4(0.70,1.06,0.84,1.10), sweep=Vector4(0.09,0.05,0.02,0.0),
		mouth=Vector4(0.42,0.36,0.53,0.77), chin=Vector4(0.52,0.33,0.44,0.79), boot=Vector4(0.74,2.05,0.58,0.45), tag=[0.485,0.76]},
	"货车": {half=2.95, wide=0.98, r=0.38, axles=[-2.0,1.75], round=7.0, lean=0.07, rail=0.30, spokes="钢圈", range=[-2.95,-0.95],
		top=[[-2.95,1.08],[-2.93,1.15],[-2.86,1.21],[-2.62,1.62],[-2.42,1.96],[-2.15,2.09],[-1.1,2.12],[-0.98,2.08],[-0.95,2.02]],
		belt=[[-2.95,1.0],[-2.6,1.14],[-0.95,1.16]],
		front=[-2.87,-2.38], back=[9.0,9.0], doors=[-2.62,99.0,-1.14], pillars=[], side=[-2.7,-1.26,0.0], clad=0.42, face="货",
		film=Vector4(0.2,0.32,0.6,0.7), seats=[-1.62], sit=1.06,
		nose=[[0.3,0.06],[0.42,0.0],[0.7,0.0],[0.95,0.02],[1.15,0.05]], rump=[[0.3,0.0],[2.1,0.0]],
		lamp=Vector4(0.56,1.10,0.60,0.75), tail=Vector4.ZERO, sweep=Vector4(0.02,0.0,0.0,0.0),
		mouth=Vector4(0.52,0.52,0.70,0.95), chin=Vector4(0.52,0.45,0.55,9.0), boot=Vector4(99,99,99,-9), tag=[0.50,0.5]},
}
static var _made := {}

## {mesh, half, wide, r, roof=车顶多高, glass=[雨刷根部, 顺着风挡往上]}。没给颜色的，靠实例参数 coat 上色，同款共用一份网格
static func model(style: String, paint := Color(0,0,0,0)) -> Dictionary:
	if style=="出租": style = "轿车"
	var key := style+paint.to_html()
	if _made.has(key): return _made[key]
	var t: Dictionary = STYLES[style]
	var s := new()
	s._car(t,paint if paint.a>0 else Color("c9ccce"))
	var z: float = t.front[0]+0.06
	var up := Vector3(0,_curve(t.top,z+0.3)-_curve(t.top,z),0.3)
	_made[key] = {mesh=s._finished(style),mirror_at=s._mirror_at,mirror_size=s._mirror_size,half=t.half,wide=t.wide,r=t.r,roof=_curve(t.top,0.12),glass=[Vector3(0,_curve(t.top,z)+0.02,z),up]}
	return _made[key]

## 出租车顶灯，字另贴。夜里亮
static func taxi_sign() -> Mesh:
	if not _made.has("顶灯"):
		var s := new()
		s.pod(Vector3(0,0.012,0),Vector3(0.20,0.014,0.085),PLAIN,BLACK,0.5,14,4)
		s.pod(Vector3(0,0.075,0),Vector3(0.18,0.055,0.078),GLOW,Color("f6efd2"),0.4,18,8,0.9)
		_made["顶灯"] = s._finished("")
	return _made["顶灯"]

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

var _mirror_at := Vector3.ZERO
var _mirror_size := Vector2.ZERO
var _t := {}
var _zf := 0.0
var _zr := 0.0

func _plan(z: float) -> float:
	var u: float = absf((z-(_zf+_zr)/2)/((_zr-_zf)/2))
	return _t.wide*pow(maxf(0,1-pow(minf(u,0.9985),_t.round)),1.0/_t.round)

# 侧面的起伏：门槛内收，门板微凹，腰线下面一道棱，再往上收进去
func _bulge(y: float, belt: float) -> float:
	var c: float = _t.clad
	var crease := belt-0.125
	var low := minf(c+0.15,crease-0.12)
	return _curve([[c-0.12,0.925],[c-0.01,0.952],[low,0.978],[lerpf(low,crease,0.45),0.975],[crease-0.038,0.99],[crease,0.997],[crease+0.028,0.995],[belt-0.036,0.983],[belt,0.964]],y)

# 车头、车尾从侧面看不是一刀切的：保险杠最突出，往上往下都收
func _set_back(y: float, z: float) -> float:
	var a := 1-smoothstep(0.0,0.55,z-_zf)
	var b := 1-smoothstep(0.0,0.55,_zr-z)
	return (_curve(_t.nose,y)*a if a>0 else 0.0)-(_curve(_t.rump,y)*b if b>0 else 0.0)

## 车头（end=-1）或车尾（1）表面上横向 x、高 y 处的点，车标、号牌照这个弧面贴
func _nose(x: float, y: float, end: int, lift := 0.008) -> Vector3:
	var u: float = absf(x)/(_t.wide*_bulge(y,_curve(_t.belt,_zf+0.3 if end<0 else _zr-0.3)))
	var z := (_zf+_zr)/2+end*(_zr-_zf)/2*pow(maxf(0.0,1-pow(minf(u,0.999),_t.round)),1.0/_t.round)
	return Vector3(x,y,z+_set_back(y,z)+end*lift)

func _car(t: Dictionary, paint: Color) -> void:
	_t = t
	_zf = t.get("range",[-t.half,t.half])[0]
	_zr = t.get("range",[-t.half,t.half])[1]
	var gap: float = t.r+ARCH
	var axles: Array = t.axles.filter(func(z: float) -> bool: return z>_zf and z<_zr)
	var stations := []
	for i in ceili((_zr-_zf)/0.085)+1: stations.append(minf(_zf+i*0.085,_zr))
	for i in 9:
		var u := 0.24*pow(i/8.0,2)
		stations.append_array([_zf+u,_zr-u])
	for z: float in axles:
		for i in 19: stations.append(z-gap*cos(PI*i/18))
		for d: float in [-1,1]:
			stations.append_array([z+d*(gap+0.026),z+d*(gap+0.062)])
	stations.sort()
	var keep := []
	for z: float in stations:
		if keep.is_empty() or z-keep[-1]>0.006: keep.append(z)
	var rows := []
	for z: float in keep: rows.append(_row(z,axles,gap))
	var normals := []
	for i in rows.size():
		var line := PackedVector3Array()
		for k in rows[i].p.size(): line.append(_normal(rows,i,k) if k>9 else _flank_normal(rows[i].p[k],keep[i],axles,gap))
		normals.append(line)
	for side: float in [-1,1]:
		for i in rows.size()-1:
			var a: Dictionary = rows[i]
			var b: Dictionary = rows[i+1]
			for k in a.p.size()-1:
				if maxf(absf(a.p[k].y-a.p[k+1].y)+absf(a.p[k].x-a.p[k+1].x),absf(b.p[k].y-b.p[k+1].y)+absf(b.p[k].x-b.p[k+1].x))<0.0005: continue
				var at := [a.p[k],a.p[k+1],b.p[k+1],b.p[k]]
				var n := [normals[i][k],normals[i][k+1],normals[i+1][k+1],normals[i+1][k]]
				var u := [a.u[k],a.u[k+1],b.u[k+1],b.u[k]]
				var w := [a.w[k],a.w[k+1],b.w[k+1],b.w[k]]
				_sheet("solid",at,n,u,w,side,paint)
				# 可能露出玻璃的地方再铺一层玻璃，窗外的由着色器丢掉
				if maxf(u[0].x,u[1].x)>0 and _near_pane((a.p[k]+b.p[k+1])/2,(u[0]+u[2])/2,(w[0]+w[2])/2)>-0.12:
					_sheet("glass",at,n,u,w,side,paint)
		# 头尾收口
		for end in [0,rows.size()-1]:
			var row: Dictionary = rows[end]
			var facing := func(k: int) -> Vector3:   # 中线上的朝向，上下匀一匀
				var p: Vector3 = row.p[maxi(k-1,0)]
				var q: Vector3 = row.p[mini(k+1,row.p.size()-1)]
				var d := (p.z-q.z)/(p.y-q.y) if absf(p.y-q.y)>0.002 else 0.0
				return Vector3(0,d,-1).normalized() if end==0 else Vector3(0,-d,1).normalized()
			for k in row.p.size()-1:
				var p: Vector3 = row.p[k]
				var q: Vector3 = row.p[k+1]
				if absf(p.y-q.y)<0.0005: continue
				# 边上接着车身的朝向，往中线慢慢转正，不然收口处有一道接缝
				_sheet("solid",[p,q,Vector3(0,q.y,q.z),Vector3(0,p.y,p.z)],[normals[end][k],normals[end][k+1],facing.call(k+1),facing.call(k)],
					[row.u[k],row.u[k+1],row.u[k+1],row.u[k]],[row.w[k],row.w[k+1],_t.wide,_t.wide],side,paint)
	_underneath(t,axles,gap)
	_fittings(t,paint)
	if t.face=="货": _cargo(t,paint)
	_cabin(t)
	for z: float in t.axles:
		for side: float in [-1,1]: wheel(t.wide-0.012,z,t.r,side,t.half>2.8,t.spokes)

# 粗略估一下离车窗多远，只用来挑哪些面要铺玻璃
func _near_pane(p: Vector3, u: Vector2, inner: float) -> float:
	var t := _t
	var d := -9.0
	for g: Array in [t.front,t.back]: d = maxf(d,minf(minf(p.z-g[0],g[1]-p.z),inner))
	return maxf(d,minf(minf(u.x,u.y-t.rail),minf(p.z-t.side[0],t.side[1]-p.z)))

# 四个角一块面，side=-1 时左右镜像。u 进 UV，w 进 UV2.y，UV2.x 留给轮子
func _sheet(key: String, at: Array, n: Array, u: Array, w: Array, side: float, c: Color) -> void:
	var s := _surface(-1 if key=="glass" else BODY)
	var flip := Vector3(side,1,1)
	var tint := Color(c,BODY/255.0)
	for tri: Array in [[0,1,2],[0,2,3]]:
		var a: Vector3 = at[tri[0]]*flip
		var b: Vector3 = at[tri[1]]*flip
		var d: Vector3 = at[tri[2]]*flip
		var cross := (b-a).cross(d-a)
		if cross.length_squared()<1e-14: continue
		if cross.dot((n[tri[0]]+n[tri[1]]+n[tri[2]])*flip)>0: tri = [tri[0],tri[2],tri[1]]
		for i: int in tri:
			s.p.append(at[i]*flip)
			s.n.append(n[i]*flip)
			s.c.append(tint)
			s.u.append(u[i])
			s.s.append(Vector2(0,w[i]))

# 车身的一圈截面（右半边），从门槛到车顶中线。u 是离腰线、离车顶多远，w 是离前柱那条线多远
func _row(z: float, axles: Array, gap: float) -> Dictionary:
	var t := _t
	var top := _curve(t.top,z)
	var belt := minf(_curve(t.belt,z),top-0.03)
	var w := _plan(z)
	var base: float = (0.2 if t.half<2.8 else 0.33)+0.05*pow(absf(z-(_zf+_zr)/2)/((_zr-_zf)/2),6)
	for c: float in axles:
		var dz := absf(z-c)
		if dz<gap+0.001: base = maxf(base,t.r+sqrt(maxf(0,gap*gap-dz*dz)))
	base = minf(base,belt-0.03)
	var tall := top-belt
	var inner: float = w*(0.93-t.lean*0.9*smoothstep(0.05,0.55,tall))
	var pts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var ins := PackedFloat32Array()
	var add := func(x: float, y: float) -> void:
		pts.append(Vector3(x,y,z+_set_back(y,z)))
		uvs.append(Vector2(y-belt,top-y))
		ins.append(inner-x)
	var crease := belt-0.125
	var low := minf(t.clad+0.15,crease-0.12)
	var ys := [base,base+0.034,t.clad,low,lerpf(low,crease,0.45),lerpf(low,crease,0.72),crease-0.038,crease,crease+0.028,belt-0.036,belt]
	var last := -1.0
	for k in ys.size():
		var y: float = maxf(ys[k],maxf(base,last))
		if k==ys.size()-1: y = belt
		y = minf(y,belt)
		last = y
		add.call(_flank(y,z,axles,gap),y)
	var cabin := smoothstep(0.085,0.44,tall)
	var n := lerpf(2.65,4.6,cabin)
	var edge: float = w*_bulge(belt,belt)-0.034*cabin
	var shoulder := minf(0.017,tall*0.2)
	add.call(edge,belt+shoulder)
	# 机盖两条向前收束的筋线，靠翼子板处下凹，接近风挡时平滑消失。
	var run := inverse_lerp(_zf,t.front[0],z)
	var relief := smoothstep(0.02,0.31,run)*(1.0-smoothstep(0.72,1.0,run))
	var ridge := lerpf(0.43,0.69,clampf(run,0,1))
	for k in range(1,19):
		# 两端加密，避免超椭圆在车顶中线和侧窗下沿留下大块平面。
		var a := lerpf(k/18.0,smoothstep(0,1,k/18.0),cabin)*PI/2
		var h := pow(sin(a),2/n)
		var x: float = edge*pow(maxf(cos(a),0),2/n)*(1-t.lean*h*cabin) if k<18 else 0.0
		var y := belt+shoulder+(tall-shoulder)*h
		if relief>0 and t.face!="货":
			var u: float = x/t.wide-ridge
			y += relief*h*(0.021*exp(-pow(u/0.085,2))-0.014*exp(-pow((u-0.14)/0.09,2)))
		add.call(x,y)
	return {p=pts,u=uvs,w=ins}

# 腰线以下，高 y、长 z 处车身离中线多远；轮拱边上往外翻一点
func _flank(y: float, z: float, axles: Array, gap: float) -> float:
	var w := _plan(z)
	var flare := 0.0
	for c: float in axles:
		var d: float = Vector2(z-c,y-_t.r).length()-gap
		if d<0.36:
			# 宽弧面托起轮肩，开口处再压出一圈窄翻边。
			var crown := (0.034 if _t.face=="越" else 0.025)*(1.0-smoothstep(0.0,0.30,d))
			flare = maxf(flare,crown+0.008*(1.0-smoothstep(0.0,0.105,d)))
	var belt := minf(_curve(_t.belt,z),_curve(_t.top,z)-0.03)
	flare *= smoothstep(0,0.12,belt-y)
	return w*(_bulge(y,belt)+flare/_t.wide)

# 轮拱上头好几圈点挤在一起，拿网格算法线会皱，直接按曲面求
func _flank_normal(p: Vector3, z: float, axles: Array, gap: float) -> Vector3:
	var e := 0.008
	var z0 := maxf(z-e,_zf)
	var z1 := minf(z+e,_zr)
	var up := Vector3(_flank(p.y+e,z,axles,gap)-_flank(p.y-e,z,axles,gap),2*e,_set_back(p.y+e,z)-_set_back(p.y-e,z))
	var on := Vector3(_flank(p.y,z1,axles,gap)-_flank(p.y,z0,axles,gap),0,z1-z0+_set_back(p.y,z1)-_set_back(p.y,z0))
	return up.cross(on).normalized()

func _normal(rows: Array, i: int, k: int) -> Vector3:
	var row: PackedVector3Array = rows[i].p
	var lo: PackedVector3Array = rows[maxi(i-1,0)].p
	var hi: PackedVector3Array = rows[mini(i+1,rows.size()-1)].p
	# 截面方向：往两边找到真有距离的点，轮拱上头挤在一起的点才有正常的法线
	var a := k
	var b := k
	while a>0 and row[a].distance_squared_to(row[k])<1e-5: a -= 1
	while b<row.size()-1 and row[b].distance_squared_to(row[k])<1e-5: b += 1
	var across := row[b]-row[a]
	if k==row.size()-1: across = Vector3(-1,0,0)
	var n := across.cross(hi[k]-lo[k])
	if n.length_squared()<1e-12: return Vector3.RIGHT
	n = n.normalized()
	var out := Vector3(row[k].x,row[k].y-0.6,0.4*(row[k].z-(_zf+_zr)/2))   # 车头车尾那几圈几乎正对前后
	return -n if n.dot(out)<0 else n

# 底盘、轮舱里面、排气管
func _underneath(t: Dictionary, axles: Array, gap: float) -> void:
	var y: float = 0.17 if t.half<2.8 else 0.34
	box(-t.wide+0.24,y,t.axles[0]-0.1,t.wide-0.24,y+0.16,minf(_zr-0.1,t.axles[1]+0.1),PLAIN,BLACK)
	for q: Array in [[_zf+0.16,t.axles[0]-0.1],[minf(_zr-0.1,t.axles[1]+0.1),_zr-0.16]]:
		if q[1]>q[0]: box(-0.5,y+0.07,q[0],0.5,y+0.2,q[1],PLAIN,BLACK)
	if t.half>2.8: box(-0.5,0.44,_zr,0.5,0.6,t.half-0.2,PLAIN,BLACK)
	for z: float in axles:
		for side: float in [-1,1]:
			var lip := []
			for i in 19:
				var h: float = t.r+gap*sin(PI*i/18)
				var at := z-gap*cos(PI*i/18)
				lip.append(Vector3(side*_flank(h,at,axles,gap),h,at+_set_back(h,at)))
			for i in 18:
				var p: Vector3 = lip[i]
				var q: Vector3 = lip[i+1]
				var c := Vector3(side*0.56,t.r-0.12,z)
				var a := Vector3(side*0.56,p.y,p.z)
				var b := Vector3(side*0.56,q.y,q.z)
				quad(p,q,b,a,(c-(a+b)/2).normalized(),PLAIN,BLACK)
				quad(a,b,c,c,Vector3.RIGHT*side,PLAIN,BLACK)
	if t.face in ["轿","越"]:
		for side: float in [-1,1]:
			var e := Vector3(side*0.52,t.clad-0.02,t.half-0.155)
			tube(e-Vector3(0,0,0.12),e+Vector3(0,0,0.05),0.034,0.034,14,CHROME,SILVER)
			tube(e-Vector3(0,0,0.02),e-Vector3(0,0,0.01),0.032,0.032,14,PLAIN,BLACK,true)

## 圆角的块：超椭球。hard 越小越方
func pod(o: Vector3, r: Vector3, mat: int, c: Color, hard := 0.5, sides := 12, rings := 7, u := 0.0) -> void:
	var p := PackedVector3Array()
	var q := PackedVector3Array()
	var bend := func(v: float) -> float: return signf(v)*pow(absf(v),hard)
	for j in rings+1:
		var b := float(j)/rings*PI-PI/2
		for i in sides+1:
			var a := float(i)/sides*TAU
			var d := Vector3(bend.call(cos(b))*bend.call(cos(a)),bend.call(sin(b)),bend.call(cos(b))*bend.call(sin(a)))
			p.append(o+d*r)
			var n := Vector3(signf(d.x)*pow(absf(d.x),2/hard-1),signf(d.y)*pow(absf(d.y),2/hard-1),signf(d.z)*pow(absf(d.z),2/hard-1))/r
			q.append(n.normalized() if n.length_squared()>0 else Vector3.UP)
	var uv := Vector2(u,0)
	for j in rings:
		for i in sides:
			var e := j*(sides+1)+i
			var f := e+sides+1
			_patch(xf*p[e],xf*p[e+1],xf*p[f+1],xf*p[f],xf.basis*q[e],xf.basis*q[e+1],xf.basis*q[f+1],xf.basis*q[f],c,mat,uv,uv,uv,uv,0.0)

## 号牌：front 是朝车头还是车尾，green 是新能源牌；small 是电动车的小牌
func number(at_: Vector3, front: bool, green := false, size := Vector2(0.44,0.14), tilt := 0.0) -> void:
	push(Transform3D(Basis(Vector3.UP,PI if front else 0.0)*Basis(Vector3.RIGHT,tilt),at_))
	var w := size.x/2
	var h := size.y/2
	box(-w-0.012,-h-0.012,-0.014,w+0.012,h+0.012,0.0,PLAIN,BLACK)
	var u := 2.0 if green else 0.0
	quad(Vector3(-w,-h,0.003),Vector3(w,-h,0.003),Vector3(w,h,0.003),Vector3(-w,h,0.003),Vector3.BACK,PLATE,WHITE,
		PackedVector2Array([Vector2(u,0),Vector2(u+1,0),Vector2(u+1,1),Vector2(u,1)]))
	for x: float in [-w*0.72,w*0.72]: tube(Vector3(x,h-0.012,0.002),Vector3(x,h-0.012,0.006),0.006,0.005,6,CHROME,SILVER,true)
	pop()

# 号牌、车标、后视镜、门把手、高位刹车灯、鲨鱼鳍、行李架
func _fittings(t: Dictionary, paint: Color) -> void:
	# 沿真实前围放样，饰框靠近拐角也贴着车漆。避开中间车牌。
	var utility: bool = t.face in ["货","越"] or t.half>2.4
	var lip: float = t.chin.y-0.035
	for d: float in [-1,1]:
		var edge := []
		for i in 13:
			var u := i/12.0
			edge.append(_nose(d*t.wide*0.87*u,lip+0.055*pow(u,5),-1,0.025))
		path(edge,0.034 if utility else 0.024,6,PLAIN,BLACK)
		var blade := []
		for pt: Vector3 in edge:
			blade.append(pt+Vector3(0,0.018,-0.024))
		path(blade,0.009,5,CHROME,SILVER)
		if t.mouth.x>0:
			var surround := []
			for i in 9:
				var u := i/8.0
				surround.append(_nose(d*t.mouth.x*u,t.mouth.w-0.01,-1,0.016))
			surround.append(_nose(d*t.mouth.y,t.mouth.z+0.012,-1,0.018))
			path(surround,0.016,6,CHROME,SILVER)
		if t.face=="货": continue
		var rail := []
		for i in 13:
			var z: float = lerpf(t.axles[0]+t.r+0.09,t.axles[1]-t.r-0.09,i/12.0)
			var y: float = t.clad-0.035
			rail.append(Vector3(d*(_flank(y,z,t.axles,t.r+ARCH)+0.008),y,z))
		path(rail,0.055 if utility else 0.028,6,PLAIN,BLACK)
		for i in rail.size(): rail[i]+=Vector3(d*(0.05 if utility else 0.024),0.009,0)
		path(rail,0.012,5,CHROME,SILVER)
		if utility:
			for axle: float in t.axles:
				var arch := []
				for j in 21:
					var y: float = t.r+(t.r+ARCH+0.012)*sin(PI*j/20)
					var z: float = axle+(t.r+ARCH+0.012)*cos(PI*j/20)
					arch.append(Vector3(d*_flank(y,z,t.axles,t.r+ARCH),y,z))
				path(arch,0.026,6,PLAIN,RUBBER)
	var small: bool = t.half<2.8
	number(_nose(0,t.tag[0],-1,0.022),true,t.face=="电")
	if t.face!="货": number(_nose(0,t.tag[1],1,0.016),false,t.face=="电")
	var K := preload("res://脚本/车饰.gd")
	var mark: float = lerpf(t.mouth.z,t.mouth.w,0.62) if t.mouth.x>0 else lerpf(t.lamp.z,t.lamp.w,0.72)
	K.badge(self,_nose(0,mark,-1,0.024),Vector3.FORWARD,0.052,Color("dfe4e8"))
	if t.face!="货": K.badge(self,_nose(0,t.tag[1]+0.135,1,0.006),Vector3.BACK,0.036,Color("dfe4e8"))
	for side: float in [-1,1]:
		var z: float = t.side[0]+0.13
		var belt := _curve(t.belt,z)
		var x: float = side*_plan(z)*0.945
		if small:
			# 镜臂从门上伸出来，镜壳前圆后平，下半截黑
			var m := Vector3(x+side*0.155,belt+0.105,z)
			pod(Vector3(x+side*0.05,belt+0.045,z+0.01),Vector3(0.085,0.018,0.036),PLAIN,BLACK,0.7,8,5)
			pod(m,Vector3(0.112,0.066,0.062),BODY_PLAIN,paint,0.62,14,8)
			pod(m-Vector3(side*0.01,0.060,0),Vector3(0.080,0.014,0.046),PLAIN,BLACK,0.7,12,5)
			pod(m+Vector3(side*0.03,-0.002,-0.045),Vector3(0.075,0.007,0.022),GLOSS,Color("e58a2a"),0.7,8,4)
			_mirror(m+Vector3(0,0,0.0635),Vector2(0.092,0.050))
		else:
			var m := Vector3(x+side*0.2,belt+0.42,z-0.02)
			path([Vector3(x,belt+0.68,z),Vector3(m.x,belt+0.66,m.z),m],0.013,6,PLAIN,BLACK)
			path([Vector3(x,belt+0.06,z),Vector3(m.x,belt+0.1,m.z),m],0.013,6,PLAIN,BLACK)
			pod(m,Vector3(0.085,0.175,0.05),PLAIN,BLACK,0.55,12,8)
			pod(m-Vector3(0,0.27,0),Vector3(0.075,0.06,0.045),PLAIN,BLACK,0.55,12,6)
			_mirror(m+Vector3(0,0,0.052),Vector2(0.07,0.155))
		# 门把手：后面一道凹槽，外面一根同色把手压着亮条
		for i in 2:
			var d: float = t.doors[i+1]
			if d>9 or (i==1 and t.doors[1]>9 and small): continue
			var h := d-0.15
			var y := _curve(t.belt,h)-0.075
			var o := Vector3(side*_flank(y,h,t.axles,t.r+ARCH),y,h)
			pod(o-Vector3(side*0.004,0.004,0),Vector3(0.007,0.025,0.075),PLAIN,BLACK,0.7,10,5)
			pod(o+Vector3(side*0.022,0.003,0),Vector3(0.009,0.013,0.095),BODY_PLAIN,paint,0.6,10,5)
			pod(o+Vector3(side*0.029,-0.003,0),Vector3(0.004,0.004,0.088),CHROME,SILVER,0.6,8,4)
			for e: float in [-0.08,0.08]: pod(o+Vector3(side*0.01,0.002,e),Vector3(0.014,0.010,0.012),BODY_PLAIN,paint,0.7,8,4)
		if t.has("rack"):
			path([Vector3(side*0.6,t.rack-0.05,-0.18),Vector3(side*0.61,t.rack+0.01,-0.10),Vector3(side*0.62,t.rack+0.035,0.05),Vector3(side*0.62,t.rack+0.035,1.35),Vector3(side*0.61,t.rack+0.01,1.52),Vector3(side*0.6,t.rack-0.06,1.62)],0.015,8,CHROME,SILVER)
			for z0: float in [0.05,0.7,1.35]: box(side*0.62-0.012,t.rack-0.04,z0-0.04,side*0.62+0.012,t.rack+0.03,z0+0.04,PLAIN,BLACK)
	if small:
		var z: float = t.back[0]-0.22
		var y := _curve(t.top,z)
		# 鲨鱼鳍
		for side: float in [-1,1]:
			var a := Vector3(0,y+0.055,z+0.07)
			patch(Vector3(0,y-0.004,z-0.11),Vector3(side*0.028,y-0.006,z+0.05),a,a,Vector3(side*0.8,0.5,-0.2),Vector3(side,0.3,0),Vector3(side*0.6,0.8,0),Vector3(side*0.6,0.8,0),BLACK,GLOSS)
			patch(Vector3(side*0.028,y-0.006,z+0.05),Vector3(0,y-0.006,z+0.085),a,a,Vector3(side,0.2,0.6),Vector3(0,0.2,1),Vector3(side*0.3,0.8,0.4),Vector3(side*0.3,0.8,0.4),BLACK,GLOSS)
		# 高位刹车灯：三厢车在后窗里，两厢、越野、面包在尾翼底下
		if t.face=="轿" and t.half<2.4: pod(Vector3(0,_curve(t.top,t.back[1]-0.12)-0.03,t.back[1]-0.14),Vector3(0.13,0.012,0.012),BRAKE,RED,0.5,8,4)
		else:
			var e: float = t.back[0]+0.02
			var h := _curve(t.top,e)
			if t.half>2.4: pod(Vector3(0,h-0.02,e+0.03),Vector3(0.14,0.010,0.03),BRAKE,RED,0.5,8,4)
			else:
				pod(Vector3(0,h-0.016,e+0.05),Vector3(t.wide*0.58,0.020,0.10),BODY_PLAIN,paint,0.6,16,5)
				pod(Vector3(0,h-0.022,e+0.143),Vector3(0.13,0.008,0.010),BRAKE,RED,0.5,8,4)
		# 后窗雨刷
		if t.face!="轿" or t.half>2.4:
			var foot := Vector3(0,_curve(t.top,t.back[1]-0.02)+0.03,t.back[1]+0.01)
			tube(foot-Vector3(0,0.02,0.01),foot+Vector3(0,0.01,0.015),0.018,0.014,8,PLAIN,BLACK,true)
			tube(foot,foot+Vector3(0.28,0.05,-0.005),0.007,0.005,5,PLAIN,BLACK)

func _mirror(o: Vector3, r: Vector2) -> void:
	if o.x > 0:
		_mirror_at = o
		_mirror_size = r * 2.0
	for i in 14:
		var pts := [o]
		for a: float in [i*TAU/14,(i+1)*TAU/14]:
			pts.append(o+Vector3(signf(cos(a))*pow(absf(cos(a)),0.55)*r.x,signf(sin(a))*pow(absf(sin(a)),0.55)*r.y,0))
		for p: Vector3 in pts: v(p,Vector3.BACK,Color("cfd8de"),CHROME)

# ───────── 车厢 ─────────
## 座椅、仪表台、方向盘，还有司机和副驾（crew 参数管着画不画）
func _cabin(t: Dictionary) -> void:
	var dark := Color("24262b")
	var seat := Color("4a4540") if t.face!="越" else Color("6b5442")
	var y: float = t.sit
	var cowl: float = t.front[0]
	var low := _curve(t.belt,cowl)
	var w: float = t.wide-0.12
	# 防火墙、仪表台、中控屏
	box(-w,y-0.3,cowl+0.16,w,low-0.06,cowl+0.2,TRIM,dark)
	pod(Vector3(0,low-0.085,cowl+0.36),Vector3(w,0.085,0.24),TRIM,dark,0.45,16,6)
	box(-0.13,low-0.05,cowl+0.55,0.13,low+0.055,cowl+0.565,TRIM,Color("11151b"))
	for i in t.seats.size():
		var z: float = t.seats[i]
		var spots := [-0.37,0.37] if i==0 else [-0.36,0.36]
		for x: float in spots:
			pod(Vector3(x,y-0.07,z),Vector3(0.235 if i==0 else 0.35,0.075,0.25),SOFT,seat,0.5,10,5)
			push(Transform3D(Basis(Vector3.RIGHT,0.2),Vector3(x,y,z+0.24)))
			pod(Vector3(0,0.27,0),Vector3(0.225 if i==0 else 0.35,0.30,0.065),SOFT,seat,0.5,10,6)
			pod(Vector3(0,0.65,0.0),Vector3(0.115,0.075,0.045),SOFT,seat,0.55,10,5)
			pop()
	# 后窗台
	if t.back[0]<9:
		var deep := minf(w,_plan(_zr-0.35)*0.9)
		box(-deep,y+0.2,t.seats[-1]+0.42,deep,y+0.23,_zr-0.35,TRIM,dark)
	else: box(-w,y-0.3,_zr-0.06,w,low+0.1,_zr-0.04,TRIM,dark)
	# 方向盘
	var first: float = t.seats[0]
	var hub_ := Vector3(-0.37,y+0.36,first-0.40)
	push(Transform3D(Basis(Vector3.RIGHT,-0.42),hub_))
	var last := Vector3(0.175,0,0)
	for i in 16:
		var a := (i+1)*TAU/16
		var p := Vector3(cos(a),sin(a),0)*0.175
		tube(last,p,0.014,0.014,6,SOFT,dark)
		last = p
	pod(Vector3.ZERO,Vector3(0.055,0.045,0.025),TRIM,dark,0.7,8,5)
	for x: float in [-1,1]: box(minf(0,x*0.17),-0.012,-0.008,maxf(0,x*0.17),0.012,0.008,TRIM,dark)
	tube(Vector3.ZERO,Vector3(0,-0.02,-0.28),0.03,0.035,8,TRIM,dark)
	pop()
	_person(Vector3(-0.37,y,first),DRIVER,Color("2a211d"),hub_)
	_person(Vector3(0.37,y,first),MATE,Color("3b2a22"),Vector3.ZERO)

func _person(o: Vector3, who: int, hair: Color, wheel_at: Vector3) -> void:
	var skin := Color("e6b896")
	pod(o+Vector3(0,0.24,0.10),Vector3(0.185,0.27,0.115),who,skin,0.75,12,7,1.0)
	for side: float in [-1,1]:
		var shoulder := o+Vector3(side*0.185,0.44,0.09)
		pod(shoulder,Vector3(0.065,0.07,0.065),who,skin,1.0,8,5,1.0)
		var hand := wheel_at+Vector3(side*0.15,0.05,0.03) if wheel_at!=Vector3.ZERO else o+Vector3(side*0.10,0.08,-0.24)
		var elbow := (shoulder+hand)/2+Vector3(side*0.07,-0.10,0.02)
		for q: Array in [[shoulder,elbow,0.052,0.043,1.0],[elbow,hand,0.041,0.032,1.0]]:
			var first := (_surface(PLAIN).u as PackedVector2Array).size()
			tube(q[0],q[1],q[2],q[3],8,who,skin)
			var uv: PackedVector2Array = surf.solid.u
			for i in range(first,uv.size()): uv[i] = Vector2(q[4],0)
			surf.solid.u = uv
		pod(hand,Vector3(0.036,0.036,0.036),who,skin,1.0,8,5)
	tube(o+Vector3(0,0.46,0.09),o+Vector3(0,0.58,0.07),0.05,0.045,8,who,skin)
	pod(o+Vector3(0,0.66,0.045),Vector3(0.082,0.112,0.098),who,skin,0.95,12,8)
	# 头发：盖住头顶和后脑，刘海压到眉上
	pod(o+Vector3(0,0.705,0.068),Vector3(0.096,0.094,0.108),who,hair,0.9,12,8)
	if who==MATE: pod(o+Vector3(0,0.60,0.115),Vector3(0.094,0.13,0.055),who,hair,0.8,10,6)

# ───────── 货厢 ─────────
func _cargo(t: Dictionary, paint: Color) -> void:
	var w := 1.03
	var top := 2.55
	var end: float = t.half
	var shell := Color("e4e3dd")
	for x: float in [-0.42,0.42]: box(x-0.05,0.5,-0.95,x+0.05,0.68,end-0.05,PLAIN,BLACK)
	box(-w,0.78,-0.82,w,top,end,GLOSS,shell)
	hexa([Vector3(-0.81,2.06,-1.99),Vector3(0.81,2.06,-1.99),Vector3(0.89,2.06,-0.84),Vector3(-0.89,2.06,-0.84),
		Vector3(-0.74,2.14,-1.98),Vector3(0.74,2.14,-1.98),Vector3(0.85,2.53,-0.84),Vector3(-0.85,2.53,-0.84)],BODY_PLAIN,paint)   # 驾驶室顶上的导流包
	for side: float in [-1,1]:
		# 瓦楞侧板：一道道压筋，中间一条同色腰带
		for i in 20:
			var z := -0.74+i*0.186
			hexa([Vector3(side*w,0.86,z),Vector3(side*w,0.86,z+0.11),Vector3(side*(w+0.012),0.87,z+0.085),Vector3(side*(w+0.012),0.87,z+0.025),
				Vector3(side*w,2.48,z),Vector3(side*w,2.48,z+0.11),Vector3(side*(w+0.012),2.47,z+0.085),Vector3(side*(w+0.012),2.47,z+0.025)],GLOSS,shell)
		box(side*(w+0.014)-0.003,1.50,-0.78,side*(w+0.014)+0.003,1.78,end-0.05,BODY_PLAIN,paint)
		for y: float in [0.78,top]: box(side*w-0.03,y-0.04,-0.84,side*w+0.03,y+0.04,end+0.01,CHROME,SILVER)
		for z: float in [-0.82,end]: box(side*w-0.03,0.78,z-0.03,side*w+0.03,top,z+0.02,CHROME,SILVER)
		# 车身反光标识和侧标志灯
		_tape(Vector3(side*(w+0.032),0.78,-0.7),Vector3(side*(w+0.032),0.78,end-0.1),Vector3.RIGHT*side,12)
		_tape(Vector3(side*0.12,0.86,end+0.012),Vector3(side*0.92,0.86,end+0.012),Vector3.BACK,3)
		for z: float in [-0.5,0.9,2.4]: pod(Vector3(side*0.97,0.70,z),Vector3(0.02,0.02,0.05),GLOW,Color("ff9a2e"),0.6,8,4,1.5)
		for z: float in [-0.80,end]: pod(Vector3(side*(w-0.08),top+0.03,z),Vector3(0.05,0.02,0.02),GLOW if z<0 else BRAKE,Color("ffd27a") if z<0 else RED,0.6,8,4,1.0)
		# 侧防护栏、挡泥板
		for y: float in [0.40,0.56]: box(side*0.95-0.012,y,-0.2,side*0.95+0.012,y+0.06,1.2,CHROME,SILVER)
		for z: float in [-0.1,0.5,1.1]: box(side*0.93-0.015,0.38,z-0.02,side*0.93+0.015,0.76,z+0.02,PLAIN,BLACK)
		box(side*0.72-0.17,0.14,2.24,side*0.72+0.17,0.62,2.255,PLAIN,RUBBER)
		# 后轮上的弧形挡泥罩
		for i in 10:
			var a := PI*(0.06+0.088*i)
			var b := PI*(0.06+0.088*(i+1))
			var r: float = t.r+0.09
			quad(Vector3(side*0.62,t.r+sin(a)*r,1.75-cos(a)*r),Vector3(side*0.96,t.r+sin(a)*r,1.75-cos(a)*r),Vector3(side*0.96,t.r+sin(b)*r,1.75-cos(b)*r),Vector3(side*0.62,t.r+sin(b)*r,1.75-cos(b)*r),Vector3(0,sin(a),-cos(a)),PLAIN,RUBBER)
		# 尾灯组：刹车、转向、倒车
		box(side*0.8-0.17,0.52,end-0.04,side*0.8+0.17,0.68,end+0.015,PLAIN,BLACK)
		pod(Vector3(side*0.89,0.60,end+0.018),Vector3(0.065,0.055,0.012),BRAKE,RED,0.5,10,5,1.0)
		pod(Vector3(side*0.77,0.60,end+0.018),Vector3(0.042,0.055,0.012),GLOSS,Color("d97a1e"),0.5,10,5)
		pod(Vector3(side*0.69,0.60,end+0.018),Vector3(0.03,0.055,0.012),GLOSS,WHITE,0.5,10,5)
		# 后门：门缝压条、铰链、锁杆和把手
		box(side*0.50-0.46,0.90,end,side*0.50+0.46,2.46,end+0.006,GLOSS,shell)
		tube(Vector3(side*0.26,0.86,end+0.035),Vector3(side*0.26,2.48,end+0.035),0.015,0.015,10,CHROME,SILVER)
		box(side*0.26-0.02,1.42,end+0.035,side*0.26+side*0.20+0.02,1.46,end+0.055,CHROME,SILVER) if side>0 else box(-0.48,1.42,end+0.035,-0.24,1.46,end+0.055,CHROME,SILVER)
		for y: float in [0.98,1.66,2.34]:
			box(side*0.26-0.04,y,end,side*0.26+0.04,y+0.05,end+0.045,GLOSS,Color("5a6670"))
			box(side*0.92-0.08,y,end,side*0.92+0.08,y+0.05,end+0.025,CHROME,SILVER)
	box(-0.012,0.84,end,0.012,2.5,end+0.012,PLAIN,BLACK)
	box(-0.95,0.40,end-0.06,0.95,0.50,end+0.0,PLAIN,Color("3a4048"))
	_tape(Vector3(-0.9,0.45,end+0.004),Vector3(0.9,0.45,end+0.004),Vector3.BACK,6)
	number(Vector3(0,0.61,end+0.02),false)
	# 油箱、电瓶箱、备胎
	tube(Vector3(-0.74,0.52,-0.62),Vector3(-0.74,0.52,0.02),0.18,0.18,18,CHROME,SILVER,true)
	for z: float in [-0.5,-0.1]: tube(Vector3(-0.74,0.52,z-0.02),Vector3(-0.74,0.52,z+0.02),0.184,0.184,18,PLAIN,BLACK)
	box(0.6,0.36,-0.6,0.9,0.7,-0.05,PLAIN,Color("2a2f36"))
	tube(Vector3(0,0.4,2.38),Vector3(0,0.56,2.38),0.3,0.3,20,PLAIN,RUBBER,true)

# 从 a 到 b 贴一条红白反光贴，n 是朝外的方向
func _tape(a: Vector3, b: Vector3, n: Vector3, pairs: int) -> void:
	var h := Vector3.UP*0.022
	quad(a-h,b-h,b+h,a+h,n,TAPE,RED,PackedVector2Array([Vector2.ZERO,Vector2(pairs,0),Vector2(pairs,0),Vector2.ZERO]))

# ───────── 车轮 ─────────
## 绕车轴转一圈的面。profile 是 [轴向, 半径]，折得缓的地方法线连成一片
func spin(c: Vector3, n: Vector3, profile: Array, sides: int, mat: int, color: Color, u0 := 0.0, u1 := 0.0) -> void:
	var slope := []
	for i in profile.size()-1:
		var d := Vector2(profile[i+1][0]-profile[i][0],profile[i+1][1]-profile[i][1])
		slope.append(Vector2(-d.y,d.x).normalized())   # x 是轴向，y 是径向
	var total := maxi(1,profile.size()-1)
	for i in profile.size()-1:
		var m: Vector2 = slope[i]
		var a: Vector2 = m
		var b: Vector2 = m
		if i>0 and m.dot(slope[i-1])>0.55: a = (m+slope[i-1]).normalized()
		if i<slope.size()-1 and m.dot(slope[i+1])>0.55: b = (m+slope[i+1]).normalized()
		var ua := Vector2(lerpf(u0,u1,float(i)/total),0)
		var ub := Vector2(lerpf(u0,u1,float(i+1)/total),0)
		for k in sides:
			var p := Vector3(0,sin(k*TAU/sides),cos(k*TAU/sides))
			var q := Vector3(0,sin((k+1)*TAU/sides),cos((k+1)*TAU/sides))
			var o: Vector3 = c+n*profile[i][0]
			var e: Vector3 = c+n*profile[i+1][0]
			_patch(o+p*profile[i][1],o+q*profile[i][1],e+q*profile[i+1][1],e+p*profile[i+1][1],n*a.x+p*a.y,n*a.x+q*a.y,n*b.x+q*b.y,n*b.x+p*b.y,color,mat,ua,ua,ub,ub,0.0)

## 车轮：胎侧鼓、胎面有沟，轮圈往里凹，辐条后头看得见刹车盘和卡钳
func wheel(x: float, z: float, r: float, side: float, heavy := false, spokes := "") -> void:
	if spokes=="": spokes = "钢圈" if heavy else "双辐"
	var first := (_surface(PLAIN).s as PackedVector2Array).size()
	var n := Vector3.RIGHT*side
	var c := Vector3(x*side,r,z)
	var depth := 0.28 if heavy else 0.215
	var rim := r*(0.64 if spokes=="钢圈" else 0.70)
	var mid := lerpf(rim,r,0.55)
	var sides := 38
	spin(c,n,[[0.004,mid],[-0.004,lerpf(mid,r,0.6)],[-0.018,r*0.985],[-0.036,r]],sides,TYRE,RUBBER,0.0,0.06)
	spin(c,n,[[-0.036,r],[-depth+0.036,r]],sides,TYRE,RUBBER,0.06,0.94)
	spin(c,n,[[-depth+0.036,r],[-depth+0.01,r*0.97],[-depth-0.002,mid],[-depth+0.012,rim]],sides,TYRE,RUBBER,0.94,1.0)
	spin(c,n,[[-0.012,rim*0.985],[-0.001,rim+0.006],[0.004,mid]],sides,TYRE,RUBBER)
	var metal := Color("c4cacf")
	spin(c,n,[[-0.15,rim*0.90],[-0.05,rim*0.90],[-0.026,rim*0.94]],sides,ALLOY,metal,0.1,0.7)
	spin(c,n,[[-0.026,rim*0.94],[-0.010,rim*0.965],[-0.006,rim],[-0.012,rim*1.01]],sides,ALLOY,metal,1.0,1.0)
	tube(c-n*0.152,c-n*0.15,rim*0.92,rim*0.92,24,PLAIN,BLACK,true)
	match spokes:
		"钢圈":
			# 冲压钢圈：一圈圆孔，中间鼓出来
			spin(c,n,[[-0.03,rim*0.92],[-0.052,rim*0.80],[-0.060,rim*0.62],[-0.046,rim*0.46],[-0.018,rim*0.36],[-0.014,rim*0.12],[-0.012,0.0]],28,ALLOY,metal,1.0,0.8)
			for i in 10:
				var a := TAU*i/10
				var p := c+Vector3(0,sin(a),cos(a))*rim*0.72-n*0.050
				tube(p-n*0.01,p+n*0.0025,rim*0.095,rim*0.095,10,PLAIN,BLACK,true)
		"风轮":
			# 新能源车的低风阻盖：五片宽叶，中间窄缝
			for i in 5:
				_spoke(c,n,rim,TAU*i/5,0.36,rim*0.20,rim*0.40,0.012,metal)
				_spoke(c,n,rim,TAU*(i+0.5)/5,0.0,rim*0.05,rim*0.05,-0.004,Color("3a4048"))
		"五辐":
			for i in 5:
				_spoke(c,n,rim,TAU*i/5,0.0,rim*0.13,rim*0.115,0.0,metal)
				_spoke(c,n,rim,TAU*(i+0.5)/5,0.0,rim*0.04,rim*0.10,-0.022,Color("2c3138"))
		_:
			for i in 5:
				for twin: float in [-1,1]: _spoke(c,n,rim,TAU*i/5+twin*0.10,twin*0.10,rim*0.055,rim*0.05,0.0,metal)
	if spokes!="钢圈":
		spin(c,n,[[-0.05,rim*0.30],[-0.030,rim*0.29],[-0.022,rim*0.24],[-0.022,0.0]],18,ALLOY,metal,0.6,1.0)
		tube(c-n*0.022,c-n*0.012,rim*0.13,rim*0.12,14,GLOSS,Color("30363e"),true)
	else: tube(c-n*0.014,c+n*0.012,rim*0.17,rim*0.14,14,GLOSS,Color("59626c"),true)
	for i in 5:
		var a := TAU*(i+0.5)/5
		var p := c+Vector3(0,sin(a),cos(a))*rim*(0.205 if spokes!="钢圈" else 0.27)-n*(0.022 if spokes!="钢圈" else 0.018)
		tube(p-n*0.004,p+n*0.008,0.010,0.009,6,CHROME,Color("8a929a"),true)
	spin(c,n,[[-0.112,rim*0.74],[-0.095,rim*0.74],[-0.095,rim*0.34]],24,ALLOY,Color("8d9398"),0.7,0.7)
	# 只标记轮胎与轮毂，轮拱、侧裙和卡钳不随轮子转动。
	var marks: PackedVector2Array = surf.solid.s
	for i in range(first,marks.size()): marks[i] = Vector2(r,z)
	surf.solid.s = marks
	if spokes!="钢圈": pod(c+Vector3(0,rim*0.18,-rim*0.60 if z>0 else rim*0.60)-n*0.086,Vector3(0.026,rim*0.24,rim*0.13),GLOSS,Color("7a1f22") if spokes=="五辐" else Color("4a525b"),0.6,8,5)

# 一根辐条：从轮心到轮圈，正面平、两边斜下去。twist 让它往一边扫，lift 是比轮圈凸多少
func _spoke(c: Vector3, n: Vector3, rim: float, a: float, twist: float, w0: float, w1: float, lift: float, color: Color) -> void:
	const CUTS := 4
	var rows := []
	for i in CUTS+1:
		var u := i/float(CUTS)
		var b := a+twist*u
		var d := Vector3(0,sin(b),cos(b))
		var t := n.cross(d)
		var o: Vector3 = c+d*lerpf(rim*0.22,rim*0.945,u)+n*(-0.022+0.012*u*u+lift*sin(PI*minf(u*1.2,1.0)))
		var w := lerpf(w0,w1,u)
		rows.append([o-t*w*1.25-n*0.034,o-t*w,o+t*w,o+t*w*1.25-n*0.034])
	var lit := Vector2(1,0)
	var deep := Vector2(0.15,0)
	for i in CUTS:
		for k in 3:
			var p: Vector3 = rows[i][k]
			var q: Vector3 = rows[i][k+1]
			var r: Vector3 = rows[i+1][k+1]
			var e: Vector3 = rows[i+1][k]
			var m := (q-p).cross(e-p).normalized()
			if m.dot(n)<0: m = -m
			_patch(p,q,r,e,m,m,m,m,color,ALLOY,deep if k==0 else lit,deep if k==2 else lit,deep if k==2 else lit,deep if k==0 else lit,0.0)
