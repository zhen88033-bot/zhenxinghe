extends "res://脚本/街车造型.gd"
## 自行车、国标小电驴、踏板电动车和外卖箱、头盔。路上骑的和路边停的用同一套，材质走 着色器/街车.gdshader。
## 自行车、小电驴车头朝 +X（路边摆车一直是这么放的），骑的时候整个转到 -Z；踏板车直接朝 -Z。单位米。
## 车座、把手、脚踏的位置和 骑行造型.gd 里人的坐姿对着，挪了要一起改。
const DARK := Color("1c1f25")
const STEEL := Color("b4bbc1")
const PALE := Color("8b9298")
const BIKE_R := 0.33
const MOPED_R := 0.235
static var _built := {}

## kind：自行、电动、踏板。rolling 是路上骑着的：轮子能转，没有脚撑，自行车的曲柄另算。
static func machine(kind: String, rolling := true, paint := PALE) -> Mesh:
	var key := "%s%s%s" % [kind,rolling,paint.to_html()]
	if _built.has(key): return _built[key]
	var s := new()
	if kind=="踏板": s._scooter(paint,rolling)
	else:
		if rolling: s.push(Transform3D(Basis(Vector3.UP,PI/2),Vector3.ZERO))
		if kind=="电动": s._moped(paint,rolling)
		else: s._bicycle(paint,rolling)
		if rolling: s.pop()
	_built[key] = s._body_mesh()
	return _built[key]

# ───────── 通用的形 ─────────
## 一片曲面：rows[i][k] 是格点，法线按邻近的点算，朝 out 那边
func _web(rows: Array, mat: int, c: Color, out: Callable) -> void:
	var normals := []
	for i in rows.size():
		var line := []
		for k in rows[i].size():
			var a: Vector3 = rows[mini(i+1,rows.size()-1)][k]-rows[maxi(i-1,0)][k]
			var b: Vector3 = rows[i][mini(k+1,rows[i].size()-1)]-rows[i][maxi(k-1,0)]
			var n := a.cross(b).normalized()
			var want: Vector3 = out.call(rows[i][k])
			if n==Vector3.ZERO: n = want
			line.append(-n if n.dot(want)<0 else n)
		normals.append(line)
	for i in rows.size()-1:
		for k in rows[i].size()-1:
			patch(rows[i][k],rows[i][k+1],rows[i+1][k+1],rows[i+1][k],normals[i][k],normals[i][k+1],normals[i+1][k+1],normals[i+1][k],c,mat)

## 沿 Z 放样的圆润壳体。每层 [z, 中心高, 半宽, 半高]
func _hull(rows: Array, c: Color, mat := BODY_PLAIN, sides := 18, hard := 0.72) -> void:
	var web := []
	var mids := []
	for r: Array in rows:
		var line := []
		for k in sides+1:
			var a := k*TAU/sides
			line.append(Vector3(signf(cos(a))*pow(absf(cos(a)),hard)*r[2],r[1]+signf(sin(a))*pow(absf(sin(a)),hard)*r[3],r[0]))
		web.append(line)
		mids.append(Vector3(0,r[1],r[0]))
	var first: Vector3 = mids[0]
	var last: Vector3 = mids[-1]
	_web(web,mat,c,func(p: Vector3) -> Vector3:
		var u := clampf((p.z-first.z)/(last.z-first.z),0,1)
		var i := mini(int(u*(mids.size()-1)),mids.size()-1)
		return Vector3(p.x,p.y-(mids[i] as Vector3).y,0))

## 弯管：转角处先抹圆，接头不露缝
func _bend(pts: Array, r: float, sides: int, mat: int, c: Color, cuts := 4) -> void:
	var line := [pts[0]]
	for i in range(1,pts.size()-1):
		var a: Vector3 = pts[i-1]
		var b: Vector3 = pts[i]
		var d: Vector3 = pts[i+1]
		var p := b.lerp(a,0.4)
		var q := b.lerp(d,0.4)
		for k in cuts+1:
			var u := float(k)/cuts
			line.append(p.lerp(b,u).lerp(b.lerp(q,u),u))
	line.append(pts[-1])
	# 每个折点只留一圈截面，朝向取前后两段的中间，管子是连着的
	var u := Vector3.ZERO
	var rings := []
	var outs := []
	for i in line.size():
		var d: Vector3 = (line[mini(i+1,line.size()-1)]-line[maxi(i-1,0)]).normalized()
		if u==Vector3.ZERO: u = (Vector3.RIGHT if absf(d.y)>0.9 else Vector3.UP).cross(d).normalized()
		u = (u-d*u.dot(d)).normalized()
		var w := d.cross(u)
		var ring := []
		var out := []
		for k in sides+1:
			var n := u*cos(k*TAU/sides)+w*sin(k*TAU/sides)
			ring.append(line[i]+n*r)
			out.append(n)
		rings.append(ring)
		outs.append(out)
	for i in rings.size()-1:
		for k in sides: patch(rings[i][k],rings[i][k+1],rings[i+1][k+1],rings[i+1][k],outs[i][k],outs[i][k+1],outs[i+1][k+1],outs[i+1][k],c,mat)

# 圆环，轴朝 Z
func _hoop(c: Vector3, r: float, t: float, seg: int, sides: int, mat: int, color: Color, flat := 1.0) -> void:
	var web := []
	for i in seg+1:
		var a := i*TAU/seg
		var d := Vector3(cos(a),sin(a),0)
		var line := []
		for k in sides+1:
			var b := k*TAU/sides
			line.append(c+d*(r+cos(b)*t)+Vector3.BACK*sin(b)*t*flat)
		web.append(line)
	for i in seg:
		for k in sides:
			var n := []
			for q: Array in [[i,k],[i,k+1],[i+1,k+1],[i+1,k]]:
				var a: float = q[0]*TAU/seg
				var b: float = q[1]*TAU/sides
				n.append(Vector3(cos(a)*cos(b),sin(a)*cos(b),sin(b)))
			patch(web[i][k],web[i][k+1],web[i+1][k+1],web[i+1][k],n[0],n[1],n[2],n[3],color,mat)

# 挡泥板：一段弧，中间拱起；从角度 a 到 b（度，0 朝 +X，90 朝上）
func _fender(c: Vector3, r: float, a: float, b: float, half: float, mat: int, color: Color) -> void:
	var web := []
	for i in 19:
		var t := deg_to_rad(lerpf(a,b,i/18.0))
		var d := Vector3(cos(t),sin(t),0)
		var line := []
		for k in 7:
			var u := k/3.0-1
			var w := half*(1-0.25*pow(absf(i/9.0-1),6))
			line.append(c+d*(r-0.016*u*u)+Vector3.BACK*u*w)
		web.append(line)
	_web(web,mat,color,func(p: Vector3) -> Vector3: return p-c)

# 从这儿起画的都算在轮子上，跟着轴心 (r, z) 转
func _mark(first: int, r: float, x: float) -> void:
	var marks: PackedVector2Array = surf.solid.s
	for i in range(first,marks.size()): marks[i] = Vector2(r,-x)
	surf.solid.s = marks

func _count() -> int: return (_surface(PLAIN).s as PackedVector2Array).size()

# ───────── 自行车 ─────────
func _spoked(x: float, rolling: bool, rear: bool) -> void:
	var c := Vector3(x,BIKE_R,0)
	var first := _count()
	var tire := 0.021
	_hoop(c,BIKE_R-tire,tire,36,8,PLAIN,Color("1b1c1f"))
	_hoop(c,BIKE_R-tire,tire*0.84,36,5,PLAIN,Color("d5aa72"),1.32)   # 胎侧一圈棕
	_hoop(c,BIKE_R-0.047,0.011,32,6,CHROME,Color("c6ccd1"),0.95)
	var rim := BIKE_R-0.056
	tube(c-Vector3.BACK*0.045,c+Vector3.BACK*0.045,0.014,0.014,12,CHROME,STEEL,true)
	for z: float in [-0.028,0.028]: tube(c+Vector3.BACK*(z-0.003),c+Vector3.BACK*(z+0.003),0.03,0.03,16,CHROME,STEEL,true)
	for i in 28:   # 交叉编的细辐条
		var a := i*TAU/28
		var z := 0.028 if i%2 else -0.028
		var b := a+(0.75 if i%4<2 else -0.75)
		tube(c+Vector3(cos(b)*0.028,sin(b)*0.028,z),c+Vector3(cos(a)*rim,sin(a)*rim,0),0.0021,0.0021,3,CHROME,Color("cfd5da"))
	pod(c+Vector3(0,rim-0.012,0.0),Vector3(0.006,0.018,0.006),PLAIN,DARK,0.8,6,4)   # 气门嘴
	pod(c+Vector3(cos(0.5),sin(0.5),0)*0.19,Vector3(0.040,0.016,0.005),GLOSS,Color("e07b22"),0.6,8,4)   # 辐条反光片
	if rear: tube(c+Vector3.BACK*0.036,c+Vector3.BACK*0.052,0.036,0.032,16,CHROME,Color("7c848b"),true)   # 飞轮
	if rolling: _mark(first,BIKE_R,x)

func _saddle(o: Vector3, long := 0.135, wide := 0.088) -> void:
	push(Transform3D(Basis(Vector3.UP,-PI/2),o))
	_hull([[-long-0.03,0.002,0.004,0.003],[-long-0.02,0.004,0.018,0.014],[-long*0.5,0.006,0.026,0.020],[0.0,0.004,0.045,0.024],[long*0.45,0.004,wide*0.95,0.028],[long*0.8,0.006,wide,0.030],[long,0.008,wide*0.86,0.026],[long+0.012,0.008,wide*0.4,0.010]],DARK,SOFT,16,0.85)
	for x: float in [-0.022,0.022]: _bend([Vector3(x,-0.012,-0.1),Vector3(x,-0.042,-0.03),Vector3(x,-0.042,0.05),Vector3(x*2.2,-0.012,0.10)],0.004,5,CHROME,STEEL)
	for x: float in [-0.045,0.045]:   # 座簧
		for i in 5: tube(Vector3(x,-0.05+i*0.008,0.085),Vector3(x,-0.046+i*0.008,0.085),0.013,0.013,8,CHROME,STEEL)
	pop()

# 车把两端：把套、刹把、线管
func _controls(grip: Vector3, root: Vector3, down: Vector3) -> void:
	for k: float in [-1,1]:
		var s := Vector3(1,1,k)
		var inner := grip.lerp(root,0.42)
		tube(inner*s,(grip+(grip-inner).normalized()*0.01)*s,0.0185,0.0175,12,SOFT,Color("26282d"),true)
		for i in 5: tube(inner.lerp(grip,0.15+i*0.17)*s,inner.lerp(grip,0.19+i*0.17)*s,0.0205,0.0205,10,SOFT,Color("1a1b1f"))
		var perch := inner.lerp(root,0.10)
		pod(perch*s,Vector3(0.018,0.014,0.016),PLAIN,DARK,0.6,8,5)
		_bend([(perch+Vector3(0.012,-0.004,0))*s,(perch+Vector3(0.05,-0.012,0.035))*s,(grip+Vector3(0.045,-0.018,-0.005))*s],0.0055,6,CHROME,STEEL)
		_bend([(perch+Vector3(0.012,0,-0.01))*s,(perch.lerp(down,0.4)+Vector3(0.11,0.05,-0.02))*s,down+Vector3(0.02,0,k*0.012)],0.0035,5,PLAIN,Color("15171b"),6)

func _bicycle(paint: Color, rolling: bool) -> void:
	var rear := Vector3(-0.55,BIKE_R,0)
	var front := Vector3(0.55,BIKE_R,0)
	_spoked(rear.x,rolling,true)
	_spoked(front.x,rolling,false)
	var crank := Vector3(0,0.31,0)
	var head := Vector3(0.362,0.86,0)
	var foot := Vector3(0.405,0.70,0)
	var post := Vector3(-0.20,0.80,0)
	# 车首识别牌
	pod(Vector3(0.67,0.89,0),Vector3(0.009,0.045,0.102),BODY_PLAIN,paint,0.45,12,6)
	pod(Vector3(0.68,0.89,0),Vector3(0.006,0.014,0.073),GLOSS,Color("ffeaca"),0.4,10,5)
	# 车架：头管、上管、下管、立管、后上叉、后下叉，接头包一圈
	tube(foot,head,0.024,0.023,14,BODY_PLAIN,paint,true)
	for p: Vector3 in [foot,head]: tube(p-Vector3(-0.002,0.006,0),p+Vector3(-0.002,0.006,0),0.027,0.027,14,CHROME,STEEL,true)
	tube(head+Vector3(0.008,-0.04,0),post+Vector3(0.006,-0.05,0),0.0155,0.0155,12,BODY_PLAIN,paint)
	tube(foot+Vector3(-0.006,0.02,0),crank,0.019,0.019,12,BODY_PLAIN,paint)
	tube(crank,post,0.0165,0.0165,12,BODY_PLAIN,paint,true)
	tube(crank-Vector3.BACK*0.042,crank+Vector3.BACK*0.042,0.024,0.024,14,BODY_PLAIN,paint,true,CHROME,STEEL)
	for k: float in [-1,1]:
		_bend([crank+Vector3(-0.02,0,k*0.018),Vector3(-0.2,0.318,k*0.045),rear+Vector3(0,0,k*0.052)],0.010,8,BODY_PLAIN,paint)
		_bend([post+Vector3(0.0,-0.045,k*0.012),post+Vector3(-0.08,-0.15,k*0.045),rear+Vector3(0,0,k*0.052)],0.0085,8,BODY_PLAIN,paint)
		# 前叉：叉肩往下，末端往前弯
		_bend([foot+Vector3(0.006,-0.03,k*0.018),foot+Vector3(0.022,-0.06,k*0.05),Vector3(0.49,0.45,k*0.05),front+Vector3(0,0,k*0.050)],0.0115,8,BODY_PLAIN,paint)
		for x: Vector3 in [rear,front]: tube(x+Vector3(0,0,k*0.052),x+Vector3(0,0,k*0.066),0.010,0.009,6,CHROME,STEEL,true)
	pod(foot+Vector3(0.010,-0.030,0),Vector3(0.022,0.018,0.052),BODY_PLAIN,paint,0.7,10,6)
	# 座管、坐垫
	tube(post,Vector3(-0.222,0.885,0),0.0125,0.0125,10,CHROME,STEEL)
	tube(post-Vector3(-0.002,0.012,0),post+Vector3(-0.002,0.008,0),0.021,0.021,12,CHROME,STEEL,true)
	_saddle(Vector3(-0.215,0.912,0))
	# 把立、弯把
	_bend([head,Vector3(0.338,0.99,0),Vector3(0.352,1.032,0)],0.0125,10,CHROME,STEEL)
	_bend([Vector3(0.305,1.04,-0.275),Vector3(0.335,1.045,-0.16),Vector3(0.36,1.03,-0.05),Vector3(0.36,1.03,0.05),Vector3(0.335,1.045,0.16),Vector3(0.305,1.04,0.275)],0.0105,10,CHROME,STEEL)
	_controls(Vector3(0.305,1.04,0.275),Vector3(0.335,1.045,0.12),Vector3(0.40,0.80,0))
	pod(Vector3(0.35,1.062,-0.085),Vector3(0.024,0.018,0.024),CHROME,STEEL,1.0,12,6)   # 车铃
	# 挡泥板带撑条
	_fender(front,0.362,28,168,0.030,BODY_PLAIN,paint)
	_fender(rear,0.362,38,196,0.031,BODY_PLAIN,paint)
	for k: float in [-1,1]:
		tube(front+Vector3(0,0,k*0.055),front+Vector3(cos(2.6),sin(2.6),0)*0.355+Vector3(0,0,k*0.026),0.0028,0.0028,4,CHROME,STEEL)
		tube(rear+Vector3(0,0,k*0.055),rear+Vector3(cos(3.0),sin(3.0),0)*0.355+Vector3(0,0,k*0.027),0.0028,0.0028,4,CHROME,STEEL)
	# 半包链罩、牙盘
	push(Transform3D(Basis.IDENTITY,Vector3(0,0,0.052)))
	var ring := []
	for i in 13: ring.append(crank+Vector3(cos(-PI/2+i*PI/12),sin(-PI/2+i*PI/12),0)*0.105)
	for i in 9: ring.append(rear+Vector3(cos(PI/2+i*PI/8),sin(PI/2+i*PI/8),0)*0.052)
	var mid := Vector3(-0.2,0.318,0.008)
	for i in ring.size():
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i+1)%ring.size()]
		quad(a+Vector3.BACK*0.008,b+Vector3.BACK*0.008,mid,mid,Vector3.BACK,BODY_PLAIN,paint)
		quad(a-Vector3.BACK*0.010,b-Vector3.BACK*0.010,b+Vector3.BACK*0.008,a+Vector3.BACK*0.008,((a+b)/2-mid).normalized(),BODY_PLAIN,paint)
	tube(crank+Vector3.BACK*0.008,crank+Vector3.BACK*0.013,0.072,0.070,28,CHROME,STEEL,true)
	for i in 5:
		var a := i*TAU/5
		tube(crank+Vector3(cos(a),sin(a),0)*0.045+Vector3.BACK*0.013,crank+Vector3(cos(a),sin(a),0)*0.045+Vector3.BACK*0.0145,0.012,0.012,10,PLAIN,DARK,true)
	pop()
	tube(crank-Vector3.BACK*0.074,crank+Vector3.BACK*0.074,0.012,0.012,10,CHROME,STEEL,true)
	# 车筐
	_basket(Vector3(0.545,0.86,0),Vector3(0.115,0.11,0.155))
	_bend([Vector3(0.40,0.80,0),Vector3(0.44,0.775,0),Vector3(0.62,0.755,0)],0.006,6,CHROME,STEEL)
	# 后货架、尾部反光片、锁
	for k: float in [-1,1]:
		_bend([Vector3(-0.27,0.70,k*0.03),Vector3(-0.34,0.725,k*0.055),Vector3(-0.72,0.725,k*0.055),Vector3(-0.75,0.725,0)],0.006,6,PLAIN,DARK)
		tube(Vector3(-0.66,0.725,k*0.055),rear+Vector3(0,0,k*0.060),0.0045,0.0045,5,PLAIN,DARK)
	for x: float in [-0.42,-0.54,-0.66]: tube(Vector3(x,0.725,-0.055),Vector3(x,0.725,0.055),0.0045,0.0045,5,PLAIN,DARK)
	_bend([Vector3(-0.40,0.742,-0.03),Vector3(-0.66,0.742,-0.03),Vector3(-0.70,0.742,0),Vector3(-0.66,0.742,0.03),Vector3(-0.40,0.742,0.03)],0.0035,5,CHROME,STEEL)
	pod(Vector3(-0.765,0.70,0),Vector3(0.010,0.022,0.032),BRAKE,RED,0.6,10,5,0.25)
	_bend([Vector3(-0.37,0.55,-0.05),Vector3(-0.36,0.62,-0.045),Vector3(-0.36,0.62,0.045),Vector3(-0.37,0.55,0.05)],0.011,8,PLAIN,Color("2f4a63"))
	if not rolling:
		for k: float in [-1,1]:
			var end := crank+Vector3(cos(0.6),sin(0.6),0)*0.165*k+Vector3(0,0,k*0.082)
			tube(crank+Vector3(0,0,k*0.072),end,0.011,0.009,8,CHROME,STEEL,true)
			_pedal(end+Vector3(0,0,k*0.048))
		_bend([Vector3(-0.45,0.31,-0.06),Vector3(-0.49,0.22,-0.085),Vector3(-0.53,0.012,-0.20)],0.008,6,CHROME,STEEL)
		pod(Vector3(-0.532,0.010,-0.205),Vector3(0.022,0.008,0.014),PLAIN,DARK,0.7,8,4)

func _pedal(o: Vector3) -> void:
	for x: float in [-0.034,0.034]: box(o.x+x-0.007,o.y-0.010,o.z-0.045,o.x+x+0.007,o.y+0.010,o.z+0.045,PLAIN,DARK)
	for z: float in [-0.045,0.045]: box(o.x-0.040,o.y-0.008,o.z+z-0.005,o.x+0.040,o.y+0.008,o.z+z+0.005,PLAIN,DARK)
	tube(o-Vector3.BACK*0.045,o+Vector3.BACK*0.045,0.008,0.008,6,CHROME,STEEL)
	for x: float in [-0.0415,0.0415]: box(o.x+x-0.001,o.y-0.005,o.z-0.018,o.x+x+0.001,o.y+0.005,o.z+0.018,GLOSS,Color("e07b22"))

# 铁丝编的车筐，口大底小
func _basket(o: Vector3, r: Vector3) -> void:
	var wire := Color("2b2f36")
	var ring := func(y: float, thick: float) -> void:
		var w := lerpf(0.82,1.04,(y+r.y)/(2*r.y))
		var pts := []
		for i in 21:
			var a := i*TAU/20
			pts.append(o+Vector3(signf(cos(a))*pow(absf(cos(a)),0.45)*r.x*w,y,signf(sin(a))*pow(absf(sin(a)),0.45)*r.z*w))
		path(pts,thick,5,PLAIN,wire)
	ring.call(r.y,0.0055)
	ring.call(-r.y,0.004)
	for y: float in [-0.5,0.0,0.5]: ring.call(y*r.y,0.0026)
	for i in 30:
		var a := i*TAU/30
		var d := Vector3(signf(cos(a))*pow(absf(cos(a)),0.45)*r.x,0,signf(sin(a))*pow(absf(sin(a)),0.45)*r.z)
		tube(o+d*0.82-Vector3(0,r.y,0),o+d*1.04+Vector3(0,r.y,0),0.0024,0.0024,3,PLAIN,wire)
	for i in 6: tube(o+Vector3(-r.x*0.8,-r.y,lerpf(-1,1,(i+0.5)/6)*r.z*0.8),o+Vector3(r.x*0.8,-r.y,lerpf(-1,1,(i+0.5)/6)*r.z*0.8),0.0026,0.0026,3,PLAIN,wire)
	for i in 4: tube(o+Vector3(lerpf(-1,1,(i+0.5)/4)*r.x*0.8,-r.y,-r.z*0.8),o+Vector3(lerpf(-1,1,(i+0.5)/4)*r.x*0.8,-r.y,r.z*0.8),0.0026,0.0026,3,PLAIN,wire)

# ───────── 电动车的轮子 ─────────
## 铸铝轮配宽胎。axis 是车轴方向，c 是轴心；motor 是轮毂电机
func _cast(c: Vector3, axis: Vector3, r: float, wide: float, motor: bool) -> void:
	var rim := r*0.70
	for side: float in [-1,1]:
		var n := axis*side
		spin2(c,n,[[wide*0.42,rim],[wide*0.52,lerpf(rim,r,0.45)],[wide*0.46,r*0.90],[wide*0.24,r*0.985],[0.0,r]],34,TYRE if surf_rolls else PLAIN,Color("1d1e21"))
		spin2(c,n,[[0.0,rim*0.90],[wide*0.30,rim*0.91],[wide*0.44,rim*0.97],[wide*0.44,rim*1.01]],30,ALLOY,Color("b9c0c6"),1.0)
		spin2(c,n,[[wide*0.505,r*0.75],[wide*0.555,r*0.78],[wide*0.535,r*0.81]],30,ALLOY,Color("e6bf79"),1.0)
		var hub := r*(0.44 if motor else 0.24)
		spin2(c,n,[[wide*0.28,hub],[wide*0.50,hub*0.90],[wide*0.56,hub*0.55],[wide*0.62,hub*0.3],[wide*0.62,0.0]],22,ALLOY,Color("878f97"),0.9)
		var u := axis.cross(Vector3.UP).normalized()
		for i in 5:
			for twin: float in [-0.13,0.13]:
				var a := i*TAU/5+twin
				var d := Vector3.UP*sin(a)+u*cos(a)
				var t := n.cross(d)*0.011
				var p := c+d*hub*0.86+n*wide*0.40
				var q := c+d*rim*0.94+n*wide*0.30
				var lit := PackedVector2Array([Vector2(1,0),Vector2(1,0),Vector2(1,0),Vector2(1,0)])
				quad(p-t*1.3,p+t*1.3,q+t,q-t,n,ALLOY,Color("c4cacf"),lit)
				for k: float in [-1,1]: quad(p+t*1.3*k,q+t*k,q+t*k*1.4-n*wide*0.28,p+t*1.7*k-n*wide*0.36,(t*k).normalized(),ALLOY,Color("8d959c"),PackedVector2Array([Vector2(0.7,0),Vector2(0.7,0),Vector2(0.2,0),Vector2(0.2,0)]))
	# 刹车碟
	tube(c-axis*wide*0.74,c-axis*wide*0.70,r*0.40,r*0.40,24,CHROME,Color("a2a9af"),true)
var surf_rolls := true

func spin2(c: Vector3, n: Vector3, profile: Array, sides: int, mat: int, color: Color, u := 0.0) -> void:
	# spin() 只认沿 X 的车轴，这里先把轴转过去
	var x := n
	var z := x.cross(Vector3.UP).normalized()
	push(Transform3D(Basis(x,Vector3.UP,z),c))
	for i in profile.size()-1:
		var a := Vector2(profile[i][0],profile[i][1])
		var b := Vector2(profile[i+1][0],profile[i+1][1])
		var m := Vector2(absf(b.y-a.y),absf(b.x-a.x)).normalized()
		if m==Vector2.ZERO: m = Vector2.RIGHT
		for k in sides:
			var p := Vector3(0,sin(k*TAU/sides),cos(k*TAU/sides))
			var q := Vector3(0,sin((k+1)*TAU/sides),cos((k+1)*TAU/sides))
			var np := (Vector3.RIGHT*m.x+p*m.y).normalized()
			var nq := (Vector3.RIGHT*m.x+q*m.y).normalized()
			var uv := Vector2(u,0)
			_patch(xf*(Vector3.RIGHT*a.x+p*a.y),xf*(Vector3.RIGHT*a.x+q*a.y),xf*(Vector3.RIGHT*b.x+q*b.y),xf*(Vector3.RIGHT*b.x+p*b.y),xf.basis*np,xf.basis*nq,xf.basis*nq,xf.basis*np,color,mat,uv,uv,uv,uv,0.0)
	pop()

# 后视镜：细杆挑着椭圆镜子。back 是朝骑车人的方向
func _bar_mirror(root: Vector3, top: Vector3, back: Vector3) -> void:
	_bend([root,root.lerp(top,0.6)+back*-0.02,top],0.005,6,PLAIN,DARK)
	var side := back.cross(Vector3.UP).normalized()
	push(Transform3D(Basis(side,Vector3.UP,side.cross(Vector3.UP)),top+Vector3.UP*0.035))
	pod(Vector3.ZERO,Vector3(0.058,0.040,0.015),PLAIN,DARK,0.8,14,6)
	pop()
	for i in 16:
		var o := top+Vector3.UP*0.035+back*0.0165
		var a := i*TAU/16
		var b := (i+1)*TAU/16
		for p: Vector3 in [o,o+side*cos(a)*0.051+Vector3.UP*sin(a)*0.034,o+side*cos(b)*0.051+Vector3.UP*sin(b)*0.034]: v(p,back,Color("cfd8de"),CHROME)

# ───────── 国标小电驴 ─────────
func _moped(paint: Color, rolling: bool) -> void:
	surf_rolls = rolling
	var rear := Vector3(-0.58,MOPED_R,0)
	var front := Vector3(0.58,MOPED_R,0)
	for c: Vector3 in [rear,front]:
		var first := _count()
		_cast(c,Vector3.BACK,MOPED_R,0.075,c==rear)
		if rolling: _mark(first,MOPED_R,c.x)
	var head := Vector3(0.385,0.90,0)
	var foot := Vector3(0.45,0.56,0)
	# 转向柱、前叉（套筒减震）、前挡泥板
	tube(foot,head,0.026,0.024,14,BODY_PLAIN,paint,true)
	pod(foot+Vector3(0.012,-0.02,0),Vector3(0.035,0.022,0.075),PLAIN,DARK,0.6,10,6)
	for k: float in [-1,1]:
		var top := foot+Vector3(0.012,-0.02,k*0.062)
		tube(top,top.lerp(front+Vector3(0,0,k*0.062),0.55),0.015,0.015,12,CHROME,STEEL)
		tube(top.lerp(front+Vector3(0,0,k*0.062),0.45),front+Vector3(0,-0.01,k*0.062),0.020,0.019,12,PLAIN,Color("343942"),true)
		tube(front+Vector3(0,0,k*0.06),front+Vector3(0,0,k*0.08),0.012,0.011,6,CHROME,STEEL,true)
	_fender(front,0.268,30,158,0.052,BODY_PLAIN,paint)
	_fender(rear,0.270,40,190,0.055,PLAIN,Color("2a2e35"))
	push(Transform3D(Basis(Vector3.UP,-PI/2),Vector3.ZERO))   # 这一段用踏板车的朝向：前 -Z
	# 前围：窄窄一片护板，连着脚踏板
	for d: float in [-1,1]:
		path([Vector3(d*0.115,0.43,0.13),Vector3(d*0.135,0.5,0.28),Vector3(d*0.124,0.56,0.42),Vector3(d*0.095,0.60,0.60)],0.016,6,GLOSS,Color("f7e3b5"))
	_shield([[0.80,-0.445,0.075],[0.72,-0.450,0.115],[0.60,-0.435,0.135],[0.46,-0.385,0.130],[0.36,-0.310,0.120],[0.30,-0.235,0.115]],paint)
	box(-0.125,0.255,-0.27,0.125,0.300,0.16,BODY_PLAIN,paint)
	pod(Vector3(0,0.262,-0.05),Vector3(0.138,0.030,0.235),PLAIN,Color("2a2e35"),0.4,14,6)
	box(-0.112,0.300,-0.255,0.112,0.316,0.14,SOFT,Color("23262c"))
	for i in 7: box(-0.10,0.316,-0.235+i*0.053,0.10,0.321,-0.215+i*0.053,SOFT,Color("33373f"))
	# 座桶：电池仓，上小下大，两侧一道亮条
	_hull([[0.10,0.46,0.030,0.12],[0.115,0.47,0.090,0.17],[0.16,0.48,0.120,0.195],[0.28,0.505,0.128,0.185],[0.42,0.555,0.118,0.135],[0.60,0.60,0.092,0.085],[0.74,0.635,0.060,0.050],[0.79,0.64,0.02,0.02]],paint)
	for x: float in [-1,1]:
		_bend([Vector3(x*0.122,0.60,0.15),Vector3(x*0.131,0.585,0.30),Vector3(x*0.112,0.62,0.50),Vector3(x*0.075,0.655,0.70)],0.006,6,CHROME,STEEL)
		pod(Vector3(x*0.125,0.42,0.25),Vector3(0.006,0.035,0.055),PLAIN,DARK,0.5,10,5)
		# 平叉和减震
		_bend([Vector3(x*0.085,0.30,0.16),Vector3(x*0.085,0.26,0.36),Vector3(x*0.078,MOPED_R,0.60)],0.017,10,PLAIN,Color("343942"))
		tube(Vector3(x*0.088,MOPED_R+0.02,0.57),Vector3(x*0.098,0.53,0.47),0.009,0.009,8,CHROME,STEEL)
		for i in 9: _coil(Vector3(x*0.0885+x*i*0.0008,0.31+i*0.021,0.545-i*0.0075),0.022,Color("a8402f"))
	# 座管上的坐垫、后座、靠背、货架
	tube(Vector3(0,0.66,0.19),Vector3(0,0.87,0.215),0.016,0.014,12,CHROME,STEEL)
	tube(Vector3(0,0.665,0.19),Vector3(0,0.69,0.193),0.026,0.024,12,PLAIN,DARK,true)
	pod(Vector3(0,0.742,0.555),Vector3(0.105,0.032,0.135),SOFT,DARK,0.55,16,7)
	for x: float in [-1,1]: _bend([Vector3(x*0.09,0.70,0.42),Vector3(x*0.10,0.71,0.66),Vector3(x*0.10,0.93,0.735),Vector3(0,0.94,0.735)],0.008,8,CHROME,STEEL)
	pod(Vector3(0,0.885,0.728),Vector3(0.082,0.050,0.018),SOFT,DARK,0.55,12,6)
	# 大灯、仪表、尾灯、转向灯、号牌
	pod(Vector3(0,0.845,-0.465),Vector3(0.062,0.050,0.045),BODY_PLAIN,paint,0.8,16,8)
	tube(Vector3(0,0.845,-0.502),Vector3(0,0.845,-0.513),0.041,0.039,20,CHROME,STEEL,true)
	tube(Vector3(0,0.845,-0.513),Vector3(0,0.845,-0.516),0.034,0.032,20,GLOW,Color("fff1d6"),true)
	_lamp_uv(2.2,20*4)
	pod(Vector3(0,1.055,-0.372),Vector3(0.050,0.016,0.034),PLAIN,DARK,0.5,12,5)
	quad(Vector3(-0.036,1.0725,-0.395),Vector3(0.036,1.0725,-0.395),Vector3(0.036,1.0725,-0.350),Vector3(-0.036,1.0725,-0.350),Vector3.UP,GLOW,Color("7ee0f0"),PackedVector2Array([Vector2(0.8,0),Vector2(0.8,0),Vector2(0.8,0),Vector2(0.8,0)]))
	_tail(Vector3(0,0.635,0.80),Vector3(0.070,0.55,0.845))
	pop()
	_saddle(Vector3(-0.215,0.900,0),0.14,0.105)
	# 车把
	_bend([head,Vector3(0.355,1.00,0),Vector3(0.36,1.035,0)],0.014,10,CHROME,STEEL)
	_bend([Vector3(0.300,1.04,-0.285),Vector3(0.335,1.045,-0.17),Vector3(0.362,1.035,-0.05),Vector3(0.362,1.035,0.05),Vector3(0.335,1.045,0.17),Vector3(0.300,1.04,0.285)],0.011,10,CHROME,STEEL)
	_controls(Vector3(0.300,1.04,0.285),Vector3(0.335,1.045,0.12),Vector3(0.42,0.82,0))
	for k: float in [-1,1]: _bar_mirror(Vector3(0.338,1.05,k*0.165),Vector3(0.345,1.20,k*0.225),Vector3.LEFT)
	_basket(Vector3(0.605,0.905,0),Vector3(0.105,0.095,0.150))
	_bend([Vector3(0.425,0.79,0),Vector3(0.48,0.795,0),Vector3(0.66,0.805,0)],0.008,6,PLAIN,DARK)
	if not rolling: _bend([Vector3(-0.06,0.28,-0.08),Vector3(-0.10,0.16,-0.12),Vector3(-0.15,0.012,-0.21)],0.010,8,PLAIN,DARK)

func _coil(o: Vector3, r: float, c: Color) -> void:
	tube(o,o+Vector3(0,0.010,-0.003),r,r,10,GLOSS,c)

# 刚画的 n 个面片是灯，给它们亮度（GLOW 的亮度在 UV.x）
func _lamp_uv(light: float, tris: int) -> void:
	var u: PackedVector2Array = surf.solid.u
	for i in range(maxi(0,u.size()-tris*3),u.size()): u[i] = Vector2(light,0)
	surf.solid.u = u

# 尾巴：刹车灯、两边转向灯、底下的小号牌
func _tail(o: Vector3, tag: Vector3) -> void:
	pod(o,Vector3(tag.x,0.022,0.016),BRAKE,RED,0.55,14,6,1.0)
	for x: float in [-1,1]:
		tube(o+Vector3(x*tag.x*0.8,-0.012,-0.01),o+Vector3(x*(tag.x+0.045),-0.016,-0.012),0.006,0.006,6,PLAIN,DARK)
		pod(o+Vector3(x*(tag.x+0.058),-0.016,-0.010),Vector3(0.024,0.014,0.013),GLOSS,Color("e58a2a"),0.8,10,6)
	quad(o+Vector3(-0.05,-0.02,0.004),o+Vector3(0.05,-0.02,0.004),Vector3(0.075,tag.y-0.05,tag.z),Vector3(-0.075,tag.y-0.05,tag.z),Vector3.BACK,PLAIN,DARK)
	number(Vector3(0,tag.y,tag.z+0.006),false,true,Vector2(0.19,0.085),0.12)

# 前围护板：每层 [y, z, 半宽]，外面是漆、里面是黑塑料
func _shield(rows: Array, paint: Color) -> void:
	var outer := []
	var inner := []
	var fine := []
	for i in rows.size(): fine.append([rows[i][0],rows[i][1]])
	fine.reverse()
	var wide := []
	for i in rows.size(): wide.append([rows[i][0],rows[i][2]])
	wide.reverse()
	for i in 15:
		var y := lerpf(rows[0][0],rows[-1][0],i/14.0)
		var z := _curve(fine,y)
		var w := _curve(wide,y)
		var a := []
		var b := []
		for k in 13:
			var u := k/6.0-1
			var p := Vector3(u*w,y,z+0.085*pow(absf(u),2.4))
			a.append(p)
			b.append(p+Vector3(0,0,0.018+0.012*(1-u*u)))
		outer.append(a)
		inner.append(b)
	_web(outer,BODY_PLAIN,paint,func(_p: Vector3) -> Vector3: return Vector3(0,0.2,-1))
	_web(inner,PLAIN,Color("23272e"),func(_p: Vector3) -> Vector3: return Vector3(0,0.2,1))
	for k: int in [0,12]:   # 两边包住
		for i in outer.size()-1: quad(outer[i][k],inner[i][k],inner[i+1][k],outer[i+1][k],Vector3(-1 if k==0 else 1,0,0),BODY_PLAIN,paint)
	for k in 12: quad(outer[0][k],outer[0][k+1],inner[0][k+1],inner[0][k],Vector3.UP,BODY_PLAIN,paint)

# ───────── 踏板电动车 ─────────
func _scooter(paint: Color, rolling: bool) -> void:
	surf_rolls = rolling
	const R := 0.24
	var steel := STEEL
	for z: float in [-0.64,0.62]:
		var first := _count()
		_cast(Vector3(0,R,z),Vector3.RIGHT,R,0.095,z>0)
		if rolling:
			var marks: PackedVector2Array = surf.solid.s
			for i in range(first,marks.size()): marks[i] = Vector2(R,z)
			surf.solid.s = marks
	push(Transform3D(Basis(Vector3.UP,PI/2),Vector3.ZERO))
	_fender(Vector3(0.64,R,0),0.278,18,150,0.064,BODY_PLAIN,paint)
	_fender(Vector3(-0.62,R,0),0.282,52,176,0.066,PLAIN,Color("23272e"))
	pop()
	for x: float in [-1,1]:
		# 前减震、后平叉和红弹簧
		tube(Vector3(x*0.078,0.25,-0.64),Vector3(x*0.074,0.46,-0.575),0.021,0.020,12,PLAIN,Color("343942"),true)
		tube(Vector3(x*0.075,0.42,-0.587),Vector3(x*0.066,0.68,-0.505),0.014,0.014,12,CHROME,steel)
		_bend([Vector3(x*0.10,0.30,0.18),Vector3(x*0.105,0.25,0.38),Vector3(x*0.09,R,0.63)],0.022,10,PLAIN,Color("343942"))
		tube(Vector3(x*0.105,0.27,0.60),Vector3(x*0.115,0.55,0.47),0.010,0.010,8,CHROME,steel)
		for i in 10: _coil(Vector3(x*0.107,0.31+i*0.021,0.580-i*0.0100),0.025,Color("b5402f"))
	# 前围、龙头罩、脚踏板
	for d: float in [-1,1]:
		path([Vector3(d*0.14,0.44,0.14),Vector3(d*0.165,0.5,0.28),Vector3(d*0.163,0.545,0.44),Vector3(d*0.14,0.59,0.60)],0.021,6,PLAIN,DARK)
	_shield([[0.90,-0.560,0.105],[0.80,-0.585,0.170],[0.66,-0.565,0.198],[0.50,-0.490,0.195],[0.37,-0.400,0.175],[0.285,-0.310,0.165]],paint)
	pod(Vector3(0,0.262,-0.10),Vector3(0.178,0.036,0.290),BODY_PLAIN,paint,0.4,16,6)
	box(-0.150,0.285,-0.350,0.150,0.302,0.13,SOFT,Color("23262c"))
	for i in 8: box(-0.135,0.302,-0.325+i*0.057,0.135,0.308,-0.300+i*0.057,SOFT,Color("353a43"))
	# 前兜和挂钩
	box(-0.11,0.62,-0.455,0.11,0.80,-0.440,PLAIN,Color("1b1e24"))
	_bend([Vector3(0,0.62,-0.42),Vector3(0,0.60,-0.375),Vector3(0,0.635,-0.365)],0.006,6,CHROME,steel)
	# 座桶、坐垫、扶手
	_hull([[0.075,0.45,0.040,0.10],[0.09,0.46,0.115,0.17],[0.14,0.47,0.145,0.200],[0.28,0.50,0.158,0.185],[0.44,0.545,0.156,0.140],[0.60,0.59,0.135,0.100],[0.75,0.635,0.100,0.066],[0.85,0.665,0.060,0.036],[0.875,0.67,0.02,0.012]],paint)
	_hull([[-0.03,0.715,0.030,0.010],[0.0,0.72,0.085,0.034],[0.08,0.727,0.128,0.050],[0.24,0.732,0.148,0.056],[0.42,0.745,0.146,0.058],[0.60,0.765,0.128,0.054],[0.74,0.780,0.098,0.040],[0.79,0.782,0.040,0.014]],DARK,SOFT,20,0.7)
	for x: float in [-1,1]:
		_bend([Vector3(x*0.150,0.60,0.12),Vector3(x*0.164,0.575,0.30),Vector3(x*0.150,0.615,0.52),Vector3(x*0.095,0.675,0.80)],0.008,6,CHROME,steel)   # 腰线亮条
		_bend([Vector3(x*0.12,0.70,0.58),Vector3(x*0.128,0.80,0.76),Vector3(x*0.115,0.83,0.875),Vector3(0,0.835,0.89)],0.012,8,PLAIN,Color("343942"))
		tube(Vector3(x*0.15,0.30,0.05),Vector3(x*0.215,0.295,0.05),0.011,0.011,8,PLAIN,DARK,true)   # 后座脚蹬
	# 车头：大灯总成、仪表、挡风
	_hull([[-0.695,0.915,0.030,0.018],[-0.685,0.918,0.078,0.048],[-0.650,0.930,0.112,0.074],[-0.580,0.955,0.128,0.082],[-0.490,0.990,0.110,0.060],[-0.430,1.005,0.070,0.032],[-0.41,1.005,0.02,0.01]],paint)
	pod(Vector3(0,0.915,-0.680),Vector3(0.076,0.038,0.026),GLOSS,Color("14171c"),0.7,16,7)
	pod(Vector3(0,0.915,-0.693),Vector3(0.050,0.024,0.016),GLOW,Color("fff1d6"),0.8,14,6,2.4)
	pod(Vector3(0,0.957,-0.668),Vector3(0.088,0.006,0.018),GLOW,Color("f4f8ff"),0.7,12,4,1.8)
	for x: float in [-1,1]: pod(Vector3(x*0.128,0.850,-0.572),Vector3(0.036,0.017,0.020),GLOSS,Color("ef9a35"),0.7,12,6)
	pod(Vector3(0,1.050,-0.475),Vector3(0.075,0.014,0.050),PLAIN,DARK,0.5,14,5)
	quad(Vector3(-0.055,1.0650,-0.505),Vector3(0.055,1.0650,-0.505),Vector3(0.055,1.0650,-0.440),Vector3(-0.055,1.0650,-0.440),Vector3.UP,GLOW,Color("7ee0f0"),PackedVector2Array([Vector2(0.8,0),Vector2(0.8,0),Vector2(0.8,0),Vector2(0.8,0)]))
	tube(Vector3(0,0.55,-0.53),Vector3(0,1.0,-0.46),0.034,0.030,12,PLAIN,DARK)
	_bend([Vector3(-0.32,1.05,-0.335),Vector3(-0.19,1.045,-0.435),Vector3(-0.08,1.035,-0.455),Vector3(0.08,1.035,-0.455),Vector3(0.19,1.045,-0.435),Vector3(0.32,1.05,-0.335)],0.012,10,CHROME,steel)
	push(Transform3D(Basis(Vector3.UP,PI/2),Vector3.ZERO))
	_controls(Vector3(0.332,1.051,0.325),Vector3(0.43,1.045,0.185),Vector3(0.50,0.93,0))
	for k: float in [-1,1]: _bar_mirror(Vector3(0.437,1.055,k*0.18),Vector3(0.44,1.225,k*0.265),Vector3.LEFT)
	pop()
	_tail(Vector3(0,0.668,0.873),Vector3(0.062,0.530,0.915))
	if not rolling: _bend([Vector3(-0.08,0.26,0.12),Vector3(-0.13,0.14,0.10),Vector3(-0.22,0.012,0.06)],0.011,8,PLAIN,DARK)

# ───────── 外卖箱、头盔 ─────────
static func crate() -> Mesh:
	if _built.has("外卖箱"): return _built["外卖箱"]
	var s := new()
	var paint := Color("f2b51d")
	var dark := Color("23262d")
	s.pod(Vector3(0,1.045,0.65),Vector3(0.235,0.225,0.235),BODY_PLAIN,paint,0.16,28,14)
	s.pod(Vector3(0,1.278,0.65),Vector3(0.246,0.030,0.246),PLAIN,dark,0.18,28,6)
	s.pod(Vector3(0,0.822,0.65),Vector3(0.240,0.016,0.240),PLAIN,dark,0.18,28,4)
	for x: float in [-1,1]:
		s._tape(Vector3(x*0.2375,0.90,0.47),Vector3(x*0.2375,0.90,0.83),Vector3.RIGHT*x,3)
		s.box(x*0.2375-0.002,0.99,0.53,x*0.2375+0.002,1.16,0.77,GLOSS,Color("f4f5f1"))
		# 一只碗、一双筷子
		for i in 9:
			var a := PI*i/9
			var b := PI*(i+1)/9
			s.quad(Vector3(x*0.2405,1.085,0.65),Vector3(x*0.2405,1.085-sin(a)*0.058,0.65-cos(a)*0.072),Vector3(x*0.2405,1.085-sin(b)*0.058,0.65-cos(b)*0.072),Vector3(x*0.2405,1.085,0.65),Vector3.RIGHT*x,PLAIN,Color("d8552b"))
		for q: float in [0.0,0.022]: s.tube(Vector3(x*0.2405,1.094,0.62+q),Vector3(x*0.2405,1.146,0.69+q),0.003,0.003,4,PLAIN,Color("d8552b"))
	s._tape(Vector3(-0.18,0.90,0.8875),Vector3(0.18,0.90,0.8875),Vector3.BACK,3)
	s.box(-0.03,1.215,0.880,0.03,1.275,0.900,CHROME,SILVER)
	s.pod(Vector3(0,0.79,0.65),Vector3(0.14,0.018,0.17),PLAIN,dark,0.4,12,4)
	_built["外卖箱"] = s._body_mesh()
	return _built["外卖箱"]

## 坐标按成年男底模站直时的头来（旅人坐标），戴的时候挂在头骨上，见 底模人.gd 的 crown()
static func helmet() -> Mesh:
	if _built.has("头盔"): return _built["头盔"]
	var s := new()
	var c := Color("d8dbd8")
	var dark := Color("23262d")
	var o := Vector3(0,1.608,0.030)
	var size := Vector3(0.140,0.154,0.164)
	var web := []
	for j in 10:
		var b := lerpf(-0.14,PI/2-0.001,j/9.0)
		var line := []
		for i in 33:
			var a := i*TAU/32
			line.append(o+Vector3(cos(b)*cos(a),sin(b),cos(b)*sin(a))*size)
		web.append(line)
	s._web(web,BODY_PLAIN,c,func(p: Vector3) -> Vector3: return p-o)
	# 下沿一圈黑胶边、两道亮槽、帽檐、耳边的卡扣和带子
	var brim := []
	for i in 33: brim.append(o+Vector3(cos(i*TAU/32)*cos(-0.14),sin(-0.14),sin(i*TAU/32)*cos(-0.14))*size)
	s.path(brim,0.006,6,PLAIN,dark)
	for x: float in [-0.036,0.036]:
		var line := []
		for i in 13:
			var a := lerpf(0.5,PI-0.35,i/12.0)
			line.append(o+Vector3(x/size.x,sin(a)*sqrt(1-pow(x/size.x,2)),-cos(a)*sqrt(1-pow(x/size.x,2)))*size*1.003)
		s.path(line,0.004,5,PLAIN,dark)
	var peak := []
	for i in 4:
		var line := []
		for k in 13:
			var a := lerpf(-PI/2-0.72,-PI/2+0.72,k/12.0)
			var far := 1.0+0.22*(i/3.0)*(1-0.55*pow(k/6.0-1,2))
			line.append(o+Vector3(cos(a)*size.x*far,-0.003-0.006*i,sin(a)*size.z*far))
		peak.append(line)
	s._web(peak,PLAIN,dark,func(_p: Vector3) -> Vector3: return Vector3.UP)
	for x: float in [-1,1]:
		s.tube(o+Vector3(x*0.137,-0.005,-0.012),o+Vector3(x*0.144,-0.005,-0.012),0.011,0.010,12,PLAIN,dark,true)
		s.path([o+Vector3(x*0.129,-0.022,-0.012),o+Vector3(x*0.098,-0.090,-0.042),o+Vector3(x*0.046,-0.136,-0.082),o+Vector3(0,-0.147,-0.090)],0.0038,5,PLAIN,dark)
	_built["头盔"] = s._body_mesh()
	return _built["头盔"]

static func crank() -> Mesh:
	if not _built.has("曲柄"):
		var s := new()
		s.tube(Vector3.ZERO,Vector3(0,-0.165,0),0.012,0.0095,8,CHROME,STEEL,true)
		_built["曲柄"] = s._body_mesh()
	return _built["曲柄"]

## 脚踏板单独一块，曲柄转的时候它保持水平
static func pedal() -> Mesh:
	if not _built.has("脚踏"):
		var s := new()
		s.push(Transform3D(Basis(Vector3.UP,PI/2),Vector3.ZERO))
		s._pedal(Vector3.ZERO)
		s.pop()
		_built["脚踏"] = s._body_mesh()
	return _built["脚踏"]
