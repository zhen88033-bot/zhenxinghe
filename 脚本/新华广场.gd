extends Node3D
## 照着 2022 年改造后的新华广场搭：布局按卫星图量，模样照实景照片。
## 坐标是广场自己的米：x 往东，z 往南，原点和“地标/新华广场”一样，转角 0.36。铺装面高 TOP。
## 由北到南一条中轴：国旗、玻璃采光带、玻璃圆顶、采光带、下沉广场；两边是绿地、华灯和疏散楼梯。
## 地下一层能走：下沉广场 → 桥下过道 → 新华 MALL 的街 → 地铁网红街口。
const Spot := preload("res://脚本/人生互动.gd")
const Trees := preload("res://脚本/树木.gd")
const FONT := preload("res://资源/字体.tres")
const TOP := 0.16
const LOW := -5.2          # 地下一层的地面
const CEIL := -0.75
const AX := -4.0           # 中轴
## 地面真的挖开的地方。改了要同步 着色器/地面.gdshaderinc 的 dug()，不然洞口还盖着城里的地面
const COURTS := [Rect2(-76,102,56,23),Rect2(12,102,54,23)]
const SKY := [Rect2(-8,40,8,24),Rect2(-8,68,8,21),Rect2(-11,106,14,10)]
const WELLS := [Rect2(-46,-26,8,10),Rect2(30,-24,8,10),Rect2(-42,60,8,10),Rect2(27,53,8,10),Rect2(-84,-82,8,10)]
const RAMPS := [Rect2(-88,-42,6,36),Rect2(-80,43,6,24)]
## 地下没挖开、上面有铺装盖着的地方：街、中轴大厅、桥下过道
const HALLS := [Rect2(-76,90,142,12),Rect2(-13,36,18,54),Rect2(-20,102,32,15)]
const STONE := Color("cdbd9f")
const CREAM := Color("e9e4d8")
const TEAL := Color("3b918d")
const STEEL := Color("c9ced0")
const DARK := Color("33393d")
const WARM := Color("ffd98c")
const GREEN := Color("5a7640")
const BEDS := ["c9252b","e8b923","c04fa6","d9482b"]
const Post := preload("res://脚本/快递站.gd")
const SHOPS := ["月城奶茶","草原酸奶","莜面小馆","潮玩手办","云朵书店","焙子工坊","银饰铺","甜品站","文创小店","花间集","球鞋仓","唱片铺"]

var travel: Travel
var player: Player
var below := false
var flag: MeshInstance3D
var lights: Array[Light3D] = []
var _seat := Vector3.INF
var _seat_yaw := 0.0
var _clock := 0.0

static func holes() -> Array: return COURTS+SKY+WELLS+RAMPS

func _init() -> void:
	name = "星华广场实景"
	process_physics_priority = -10   # 抢在人物前面，存档读在地下时不会先被地面顶上来

func build() -> void:
	_ground()
	_glass()
	_dome()
	_flagpole()
	for r in WELLS: _well(r)
	for i in RAMPS.size(): _ramp(RAMPS[i],i)
	_courts()
	_halls()
	_green()
	_lamps()
	_pergola()
	_television()

## 接上玩家、地铁和商铺。脚本/商业街.gd 摆好店以后调用
func link(world: Travel, metro: Control, street: Node3D) -> void:
	travel = world
	player = world.player
	var gate := Spot.make(self,Vector3(AX,LOW,36.5),Vector3(5,3,0.8),"地铁网红街 → 星华广场站　进入站厅",func() -> void: metro.enter("星华广场"))
	gate.name = "地下地铁口"
	var kiosk := Node3D.new()
	kiosk.name = "网红街小铺"
	add_child(kiosk)
	kiosk.position = Vector3(0,LOW,0)
	street.builder.counter(kiosk,Vector3(-40,0,92.2),"美食街","2d6872",street)
	street.builder.counter(kiosk,Vector3(32,0,92.2),"购物","a03129",street)

# ───────── 小工具 ─────────
func _done(s: Shaper, title: String, reach := 0.0) -> MeshInstance3D:
	var mi := s.build(title)
	mi.visibility_range_end = reach
	add_child(mi)
	return mi

func _glow(s: Shaper, a: Vector3, b: Vector3, c: Color, power := 1.6, night := true) -> void:
	var uv := PackedVector2Array()
	for i in 4: uv.append(Vector2(power,1 if night else 0))
	s.quad(Vector3(b.x,a.y,a.z),Vector3(b.x,b.y,a.z),b,Vector3(b.x,a.y,b.z),Vector3.RIGHT,Shaper.GLOW,c,uv)
	s.quad(a,Vector3(a.x,a.y,b.z),Vector3(a.x,b.y,b.z),Vector3(a.x,b.y,a.z),Vector3.LEFT,Shaper.GLOW,c,uv)
	s.quad(Vector3(a.x,b.y,a.z),Vector3(a.x,b.y,b.z),b,Vector3(b.x,b.y,a.z),Vector3.UP,Shaper.GLOW,c,uv)
	s.quad(a,Vector3(b.x,a.y,a.z),Vector3(b.x,a.y,b.z),Vector3(a.x,a.y,b.z),Vector3.DOWN,Shaper.GLOW,c,uv)
	s.quad(Vector3(a.x,a.y,b.z),Vector3(b.x,a.y,b.z),b,Vector3(a.x,b.y,b.z),Vector3.BACK,Shaper.GLOW,c,uv)
	s.quad(a,Vector3(a.x,b.y,a.z),Vector3(b.x,b.y,a.z),Vector3(b.x,a.y,a.z),Vector3.FORWARD,Shaper.GLOW,c,uv)

func _word(words: String, at: Vector3, h: float, c := Color("fff3d8"), yaw := 0.0) -> void:
	var l := Label3D.new()
	l.font = FONT
	l.text = words
	l.font_size = 96
	l.pixel_size = h/96
	l.modulate = c
	l.outline_size = 8
	l.position = at
	l.rotation.y = yaw
	l.visibility_range_end = h*260
	add_child(l)

func _lamp(at: Vector3, reach: float, power: float, night := true, c := Color("ffe2b0")) -> void:
	var l := OmniLight3D.new()
	l.position = at
	l.omni_range = reach
	l.light_energy = power
	l.light_color = c
	l.distance_fade_enabled = true
	l.distance_fade_begin = 130
	l.distance_fade_length = 40
	add_child(l)
	if night: lights.append(l)

func _prism(body: StaticBody3D, points: PackedVector3Array) -> void:
	var cs := CollisionShape3D.new()
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	cs.shape = shape
	body.add_child(cs)

func _body(title: String) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = title
	add_child(b)
	return b

## 凸多边形挖掉一串矩形，剩下的切成凸块
static func cut(poly: PackedVector2Array, gaps: Array) -> Array:
	var box := Rect2(poly[0],Vector2.ZERO)
	for p in poly: box = box.expand(p)
	var rows := [box.position.y,box.end.y]
	for g: Rect2 in gaps:
		for y in [g.position.y,g.end.y]:
			if y>box.position.y and y<box.end.y and not y in rows: rows.append(y)
	rows.sort()
	var out := []
	for i in rows.size()-1:
		var mid: float = (rows[i]+rows[i+1])/2
		var row := gaps.filter(func(g: Rect2) -> bool: return g.position.y<mid and g.end.y>mid)
		row.sort_custom(func(a: Rect2,b: Rect2) -> bool: return a.position.x<b.position.x)
		var x := box.position.x
		for g: Rect2 in row+[Rect2(box.end.x,0,0,0)]:
			if g.position.x>x:
				var strip := PackedVector2Array([Vector2(x,rows[i]),Vector2(g.position.x,rows[i]),Vector2(g.position.x,rows[i+1]),Vector2(x,rows[i+1])])
				out.append_array(Geometry2D.intersect_polygons(strip,poly))
			x = maxf(x,g.end.x)
	return out

# ───────── 铺装 ─────────
func _ground() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var body := _body("铺装")
	for poly in [[Vector2(-86,-131.5),Vector2(86,-117.8),Vector2(101,-104),Vector2(101,132),Vector2(84,150),Vector2(-78,150),Vector2(-86,143)],
			[Vector2(-106,-60),Vector2(-86,-60),Vector2(-86,42),Vector2(-106,42)],
			[Vector2(-95,42),Vector2(-86,42),Vector2(-86,143),Vector2(-95,137)]]:
		for part: PackedVector2Array in cut(PackedVector2Array(poly),holes()):
			var points := PackedVector3Array()
			for p in part:
				points.append(Vector3(p.x,TOP,p.y))
				points.append(Vector3(p.x,-0.34,p.y))
			_prism(body,points)
			_sheet(st,part,TOP,STONE)
	# 中轴两边深一道的石材回字纹
	for q in [[-19,-14,11,-13],[-19,33,11,34],[-19,-13,-18,33],[10,-13,11,33],[-12,14,4,14.6],[-12,30,4,30.6],[-12,14.6,-11.4,30],[3.4,14.6,4,30]]:
		_sheet(st,PackedVector2Array([Vector2(q[0],q[1]),Vector2(q[2],q[1]),Vector2(q[2],q[3]),Vector2(q[0],q[3])]),TOP+0.006,Color("9d8c78"))
	var mi := MeshInstance3D.new()
	mi.name = "石材"
	mi.mesh = st.commit()
	mi.mesh.surface_set_material(0,load("res://资源/地标.tres"))
	add_child(mi)
	var s := Shaper.new()
	# 新华里门前的小街
	s.solid_box(-127,-0.05,-113,-106,0.14,113,Shaper.SLAB,Color("9a948b"))
	s.solid_box(-106,-0.05,-113,-86,0.14,-60,Shaper.SLAB,Color("9a948b"))
	s.solid_box(-106,-0.05,42,-95,0.14,113,Shaper.SLAB,Color("9a948b"))
	_done(s,"西侧小街")

func _sheet(st: SurfaceTool, part: PackedVector2Array, y: float, c: Color) -> void:
	st.set_color(Color(c,0.36))
	var ids := Geometry2D.triangulate_polygon(part)
	for i in range(0,ids.size(),3):
		var a := part[ids[i]]
		var b := part[ids[i+1]]
		var d := part[ids[i+2]]
		if (b-a).cross(d-a)<0:
			var t := b
			b = d
			d = t
		for p in [a,b,d]: st.add_vertex(Vector3(p.x,y,p.y))

# ───────── 采光带、圆顶、国旗 ─────────
func _glass() -> void:
	var s := Shaper.new()
	var body := _body("采光玻璃")
	var pane := StandardMaterial3D.new()
	pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pane.albedo_color = Color(TEAL,0.5)
	pane.roughness = 0.08
	pane.metallic_specular = 0.7
	pane.cull_mode = BaseMaterial3D.CULL_DISABLED
	for r: Rect2 in [Rect2(-8,-86,8,28),Rect2(-8,-18,8,27)]+SKY:
		var open: bool = r in SKY
		var a := r.position
		var b := r.end
		if open:
			var mi := MeshInstance3D.new()
			var plane := PlaneMesh.new()
			plane.size = r.size
			plane.material = pane
			mi.mesh = plane
			mi.position = Vector3(r.get_center().x,TOP-0.02,r.get_center().y)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			_prism(body,PackedVector3Array([Vector3(a.x,TOP,a.y),Vector3(b.x,TOP,a.y),Vector3(b.x,TOP,b.y),Vector3(a.x,TOP,b.y),
				Vector3(a.x,TOP-0.2,a.y),Vector3(b.x,TOP-0.2,a.y),Vector3(b.x,TOP-0.2,b.y),Vector3(a.x,TOP-0.2,b.y)]))
			for q in [[a.x-0.2,a.y-0.2,b.x+0.2,a.y],[a.x-0.2,b.y,b.x+0.2,b.y+0.2],[a.x-0.2,a.y,a.x,b.y],[b.x,a.y,b.x+0.2,b.y]]:
				s.box(q[0],CEIL,q[1],q[2],TOP-0.01,q[3],Shaper.PAINT,CREAM)
		else: s.box(a.x,TOP,a.y,b.x,TOP+0.012,b.y,Shaper.GLOSS,TEAL)
		var rows := roundi(r.size.y/1.5)
		for i in rows+1:
			var z := lerpf(a.y,b.y,float(i)/rows)
			s.box(a.x,TOP-(0.16 if open else 0.0),z-0.035,b.x,TOP+0.018,z+0.035,Shaper.METAL,STEEL)
		for i in 5:
			var x := lerpf(a.x,b.x,i/4.0)
			s.box(x-0.03,TOP-(0.1 if open else 0.0),a.y,x+0.03,TOP+0.018,b.y,Shaper.METAL,STEEL)
		for q in [[a.x-0.35,a.y-0.35,b.x+0.35,a.y],[a.x-0.35,b.y,b.x+0.35,b.y+0.35],[a.x-0.35,a.y,a.x,b.y],[b.x,a.y,b.x+0.35,b.y]]:
			s.box(q[0],TOP,q[1],q[2],TOP+0.02,q[3],Shaper.PLAIN,DARK)
			_glow(s,Vector3(q[0]+0.1,TOP+0.02,q[1]+0.1),Vector3(q[2]-0.1,TOP+0.035,q[3]-0.1),WARM,2.2)
	_done(s,"采光带")

func _dome() -> void:
	var s := Shaper.new()
	var o := Vector3(AX,TOP,-38)
	s.lathe(o,[[15,0],[15,0.42],[14.4,0.46],[14.4,0.4]],64,Shaper.CONCRETE,CREAM)
	var profile := []
	for i in 9:
		var a := i*PI/16
		profile.append([14.4*cos(a),0.42+1.5*sin(a)])
	s.lathe(o,profile,48,Shaper.GLOSS,TEAL)
	var hull := PackedVector3Array()
	for q in [[15.0,0.0],[15.0,0.45],[11.0,1.4],[5.0,1.9]]:
		for i in 24: hull.append(o+Vector3(cos(i*TAU/24)*q[0],q[1],sin(i*TAU/24)*q[0]))
	_prism(_body("圆顶"),hull)
	for i in 24:
		var d := Vector3(cos(i*TAU/24),0,sin(i*TAU/24))
		var line := []
		for q in profile: line.append(o+d*q[0]+Vector3.UP*(q[1]+0.02))
		s.path(line,0.045,5,Shaper.METAL,STEEL)
	for j in range(1,7):
		var ring := []
		for i in 49: ring.append(o+Vector3(cos(i*TAU/48)*profile[j][0],profile[j][1]+0.02,sin(i*TAU/48)*profile[j][0]))
		s.path(ring,0.035,4,Shaper.METAL,STEEL)
	for i in 64:
		s.at(o.x,o.y,o.z,i*TAU/64)
		_glow(s,Vector3(-0.72,0.12,15.0),Vector3(0.72,0.26,15.04),WARM,2.6)
		s.pop()
	_done(s,"玻璃圆顶")

func _flagpole() -> void:
	var s := Shaper.new()
	var o := Vector3(AX,TOP,-101)
	var body := _body("旗台")
	for i in 3:
		var r := 5.4-i*0.75
		s.lathe(o,[[r,i*0.17],[r,(i+1)*0.17],[0,(i+1)*0.17]],8,Shaper.CONCRETE,Color("ddd8cc"))
		var hull := PackedVector3Array()
		for k in 8:
			for y in [0.0,(i+1)*0.17]: hull.append(o+Vector3(cos(k*TAU/8)*r,y,sin(k*TAU/8)*r))
		_prism(body,hull)
	for k in 8:  # 汉白玉栏杆，南面留口
		if k in [1,2]: continue
		var a := o+Vector3(cos(k*TAU/8),0,sin(k*TAU/8))*3.5+Vector3.UP*0.51
		var b := o+Vector3(cos((k+1)*TAU/8),0,sin((k+1)*TAU/8))*3.5+Vector3.UP*0.51
		for q in [a,b]:
			s.tube(q,q+Vector3.UP*0.95,0.11,0.11,8,Shaper.CONCRETE,Color("f0ede4"))
			s.ell(q+Vector3.UP*1.05,Vector3.ONE*0.14,8,6,Shaper.CONCRETE,Color("f0ede4"))
		for y in [0.3,0.8]: s.tube(a+Vector3.UP*y,b+Vector3.UP*y,0.06,0.06,6,Shaper.CONCRETE,Color("f0ede4"))
		_prism(body,PackedVector3Array([a,b,a+Vector3.UP,b+Vector3.UP,a*0.98+o*0.02,b*0.98+o*0.02]))
	s.tube(o+Vector3.UP*0.5,o+Vector3.UP*29,0.15,0.07,12,Shaper.CHROME,Color("e0e3e4"))
	s.ell(o+Vector3.UP*29.15,Vector3.ONE*0.2,10,8,Shaper.CHROME,Color("e2b74c"))
	s.col(o.x-0.16,0,o.z-0.16,o.x+0.16,29,o.z+0.16)
	_done(s,"国旗杆")
	flag = MeshInstance3D.new()
	flag.name = "国旗"
	var cloth := PlaneMesh.new()
	cloth.orientation = PlaneMesh.FACE_Z
	cloth.size = Vector2(5.76,3.84)
	cloth.subdivide_width = 24
	cloth.subdivide_depth = 8
	var m := ShaderMaterial.new()
	m.shader = load("res://着色器/国旗.gdshader")
	cloth.material = m
	flag.mesh = cloth
	flag.extra_cull_margin = 2
	add_child(flag)
	raise(12)

## 国旗日出升、日落降：早上六点到六点一刻慢慢升到顶，傍晚七点降下
func raise(hour: float) -> void:
	var up := smoothstep(6.0,6.25,hour)*(1.0-smoothstep(19.0,19.25,hour))
	flag.visible = up>0.01
	flag.position = Vector3(AX+0.1+2.88,TOP+lerpf(3.2,26.9,up),-101)

# ───────── 疏散楼梯、车库坡道 ─────────
func _rail(s: Shaper, a: Vector3, b: Vector3) -> void:
	var d := b-a
	var n := maxi(1,roundi(d.length()/2.0))
	for i in n+1:
		var p := a.lerp(b,float(i)/n)
		s.box(p.x-0.03,p.y,p.z-0.03,p.x+0.03,p.y+1.1,p.z+0.03,Shaper.CHROME,STEEL)
	s.tube(a+Vector3.UP*1.1,b+Vector3.UP*1.1,0.035,0.035,8,Shaper.CHROME,STEEL)
	var side := Vector3(d.z,0,-d.x).normalized()
	s.glass(a+Vector3.UP*0.08,b+Vector3.UP*0.08,b+Vector3.UP*1.04,a+Vector3.UP*1.04,side)
	s.solids.append([Transform3D(Basis.looking_at(d,Vector3.UP),(a+b)/2+Vector3.UP*0.6),Vector3(0.08,1.2,d.length())])

# 洞口三面的矮墙和栏杆，open 是留口的那面
func _curb(s: Shaper, r: Rect2, open: String) -> void:
	var a := r.position
	var b := r.end
	for q in [["n",a.x-0.25,a.y-0.25,b.x+0.25,a.y],["s",a.x-0.25,b.y,b.x+0.25,b.y+0.25],["w",a.x-0.25,a.y,a.x,b.y],["e",b.x,a.y,b.x+0.25,b.y]]:
		if q[0]==open: continue
		s.solid_box(q[1],TOP,q[2],q[3],TOP+0.35,q[4],Shaper.CONCRETE,CREAM)
		_glow(s,Vector3(q[1]+0.06,TOP+0.35,q[2]+0.06),Vector3(q[3]-0.06,TOP+0.37,q[4]-0.06),WARM,1.8)
		var m := Vector3((q[1]+q[3])/2,TOP+0.35,(q[2]+q[4])/2)
		var half := Vector3((q[3]-q[1])/2-0.12,0,0) if q[0] in ["n","s"] else Vector3(0,0,(q[4]-q[2])/2-0.12)
		_rail(s,m-half,m+half)

# 洞里四面墙，画在洞外沿，露出来的就是墙面
func _pit(s: Shaper, r: Rect2, skip := "") -> void:
	var a := r.position
	var b := r.end
	for q in [["n",a.x-0.3,a.y-0.3,b.x+0.3,a.y],["s",a.x-0.3,b.y,b.x+0.3,b.y+0.3],["w",a.x-0.3,a.y,a.x,b.y],["e",b.x,a.y,b.x+0.3,b.y]]:
		if not q[0] in skip: s.solid_box(q[1],LOW-0.1,q[2],q[3],TOP-0.01,q[4],Shaper.WALL_TILE,Color("d8cfbd"))
	s.solid_box(a.x,LOW-0.3,a.y,b.x,LOW,b.y,Shaper.SLAB,Color("b7ab98"))

# 一跑台阶，从 (x, TOP, z) 沿 d 方向下到 LOW。画一级一级的，脚下走斜面
func _flight(s: Shaper, body: StaticBody3D, from: Vector3, d: Vector3, wide: Vector3, run: float, tone: Color, mat := Shaper.CONCRETE) -> void:
	var n := 32
	var rise := (from.y-LOW)/n
	for i in n-1:
		var a := from+d*(run*i/n)
		var b := a+d*(run/n)+wide
		var y := from.y-rise*(i+1)
		s.box(minf(a.x,b.x),LOW,minf(a.z,b.z),maxf(a.x,b.x),y,maxf(a.z,b.z),mat,tone)
		var nose := a+d*0.03+wide
		s.box(minf(a.x,nose.x),y,minf(a.z,nose.z),maxf(a.x,nose.x),y+0.006,maxf(a.z,nose.z),Shaper.PLAIN,DARK)
	var foot := from+d*run
	foot.y = LOW
	_prism(body,PackedVector3Array([from,from+wide,foot,foot+wide,Vector3(from.x,LOW-0.1,from.z),Vector3(from.x,LOW-0.1,from.z)+wide]))

func _well(r: Rect2) -> void:
	var s := Shaper.new()
	var a := r.position
	var b := r.end
	_pit(s,r)
	_curb(s,r,"n")
	var body := _body("疏散楼梯")
	for x: float in [a.x,a.x+r.size.x/2+0.12]:
		_flight(s,body,Vector3(x,TOP,a.y),Vector3.BACK,Vector3(r.size.x/2-0.12,0,0),8.6,Color("b9b0a0"))
	s.solid_box(a.x+r.size.x/2-0.12,LOW,a.y,a.x+r.size.x/2+0.12,TOP+0.35,b.y-1.4,Shaper.CONCRETE,CREAM)
	for x: float in [a.x+r.size.x*0.25,a.x+r.size.x*0.75]:
		s.box(x-0.9,LOW,b.y-0.06,x+0.9,LOW+2.2,b.y,Shaper.PAINT,Color("7d3b33"))
		s.box(x-0.7,LOW+1.0,b.y-0.1,x+0.7,LOW+1.06,b.y-0.05,Shaper.CHROME,STEEL)
		_glow(s,Vector3(x-0.45,LOW+2.35,b.y-0.08),Vector3(x+0.45,LOW+2.6,b.y-0.02),Color("3fd07a"),1.4,false)
	_word("安全出口",Vector3(r.get_center().x,LOW+3.0,b.y-0.05),0.26,Color("d9ffe4"),PI)
	_done(s,"疏散楼梯口",420)

func _ramp(r: Rect2, i: int) -> void:
	var s := Shaper.new()
	var a := r.position
	var b := r.end
	_pit(s,r)
	_curb(s,r,"n")
	var y := LOW+0.05
	s.quad(Vector3(a.x,TOP,a.y),Vector3(b.x,TOP,a.y),Vector3(b.x,y,b.y),Vector3(a.x,y,b.y),Vector3(0,1,0.15).normalized(),Shaper.CONCRETE,Color("6d6f70"))
	_prism(_body("车库坡道"),PackedVector3Array([Vector3(a.x,TOP,a.y),Vector3(b.x,TOP,a.y),Vector3(a.x,y,b.y),Vector3(b.x,y,b.y),Vector3(a.x,LOW-0.1,a.y),Vector3(b.x,LOW-0.1,a.y)]))
	for k in 18: s.box(a.x,LOW+0.1+k*0.17,b.y-0.05,b.x,LOW+0.24+k*0.17,b.y,Shaper.METAL,Color("9aa1a4"))
	for x in [a.x+0.3,b.x-0.3]: _glow(s,Vector3(x-0.04,TOP+0.3,a.y+0.5),Vector3(x+0.04,TOP+0.36,b.y-0.5),Color("dff0ff"),1.2)
	# 道闸：挡车，人从旁边过
	s.solid_box(a.x+0.1,TOP,a.y-1.2,a.x+0.5,TOP+1.1,a.y-0.8,Shaper.PAINT,Color("e8a72c"))
	s.solid_box(a.x+0.5,TOP+0.85,a.y-1.05,b.x-1.1,TOP+0.95,a.y-0.95,Shaper.PAINT,Color("e6e6e0"))
	for k in 4: s.box(a.x+0.9+k*0.9,TOP+0.84,a.y-1.06,a.x+1.3+k*0.9,TOP+0.96,a.y-0.94,Shaper.PAINT,Color("c22f20"))
	s.solid_box(b.x+0.5,TOP,a.y-0.5,b.x+0.62,TOP+3.2,a.y-0.38,Shaper.METAL,STEEL)
	s.box(b.x-0.1,TOP+2.4,a.y-0.52,b.x+1.2,TOP+3.4,a.y-0.44,Shaper.PAINT,Color("1f5fae"))
	_word("P  %s入口"%["西","西南"][i],Vector3(b.x+0.55,TOP+2.9,a.y-0.54),0.3,Color.WHITE,PI)
	_done(s,"车库入口",420)

# ───────── 下沉广场、地下街 ─────────
func _courts() -> void:
	for i in 2:
		var r: Rect2 = COURTS[i]
		var s := Shaper.new()
		var a := r.position
		var b := r.end
		var inner := "e" if i==0 else "w"   # 靠桥的那面
		_pit(s,r,"n"+inner)
		# 桥下过道以外，靠桥一面补一截墙
		var ix := b.x if i==0 else a.x-0.3
		s.solid_box(ix,LOW-0.1,117,ix+0.3,TOP-0.01,b.y,Shaper.WALL_TILE,Color("d8cfbd"))
		_curb(s,r,inner)
		# 靠桥一面只在台阶口留门，别处接上栏杆
		var ex := b.x+0.12 if i==0 else a.x-0.12
		s.solid_box(ex-0.12,TOP,a.y,ex+0.12,TOP+0.35,117.4,Shaper.CONCRETE,CREAM)
		_rail(s,Vector3(ex,TOP+0.35,a.y+0.1),Vector3(ex,TOP+0.35,117.3))
		var d := Vector3.LEFT if i==0 else Vector3.RIGHT
		var x := b.x if i==0 else a.x
		var body := _body("下沉广场台阶")
		_flight(s,body,Vector3(x,TOP,120.6),d,Vector3(0,0,4.4),10.4,Color("c8bda9"))
		_flight(s,body,Vector3(x,TOP,117.7),d,Vector3(0,0,1.1),10.4,Color("5b6064"),Shaper.METAL)
		_flight(s,body,Vector3(x,TOP,119.2),d,Vector3(0,0,1.1),10.4,Color("5b6064"),Shaper.METAL)
		for z: float in [117.55,119.0,120.45]:
			var p := Vector3(x,TOP,z)
			var q := p+d*10.4+Vector3.DOWN*(TOP-LOW)
			s.tube(p+Vector3.UP*0.95,q+Vector3.UP*0.95,0.05,0.05,8,Shaper.GLOSS,Color("22262a"))
			s.glass(p,q,q+Vector3.UP*0.9,p+Vector3.UP*0.9,Vector3.BACK)
			_prism(body,PackedVector3Array([p,q,p+Vector3.UP,q+Vector3.UP,p+Vector3.BACK*0.08,q+Vector3.BACK*0.08,p+Vector3(0,1,0.08),q+Vector3(0,1,0.08)]))
		# 另一头是一层层能坐的草阶
		var far := a.x if i==0 else b.x
		for k in 5:
			var x0 := far-d.x*(k*1.5) if false else far+(1.5*k if i==0 else -1.5*k)
			var x1 := far+(1.5*(k+1) if i==0 else -1.5*(k+1))
			var top := LOW+0.45*(5-k)
			s.solid_box(minf(x0,x1),LOW,a.y+4,maxf(x0,x1),top,b.y,Shaper.CONCRETE,CREAM)
			s.box(minf(x0,x1)+0.1,top,a.y+4.2,maxf(x0,x1)-0.45,top+0.05,b.y-0.2,Shaper.LAWN,GREEN)
		Spot.make(self,Vector3(far+(6.6 if i==0 else -6.6),LOW+0.4,114),Vector3(1.6,0.7,8),"坐在草阶上歇会儿",sit.bind(Vector3(far+(6.9 if i==0 else -6.9),LOW+0.45,114),(-PI/2 if i==0 else PI/2)))
		_front(s,a.x,b.x,i)
		_done(s,"下沉广场"+("西" if i==0 else "东"))
		_lamp(Vector3(r.get_center().x,LOW+3.6,108),17,1.6)

# 朝南的玻璃门脸：上沿白带子一头翘成橙黄的弧，和实景一样
func _front(s: Shaper, x0: float, x1: float, i: int) -> void:
	var z := 102.0
	s.solid_box(x0,LOW+3.9,z-0.35,x1,TOP-0.01,z+0.1,Shaper.PAINT,Color("eceef4"))
	for k in 24:
		var t0 := k/24.0
		var t1 := (k+1)/24.0
		var bridge := x1 if i==0 else x0
		var dir := -1.0 if i==0 else 1.0
		var xa := bridge+dir*24*t0
		var xb := bridge+dir*24*t1
		var h := lerpf(0.85,0.06,smoothstep(0.35,1.0,t0))
		s.box(minf(xa,xb),LOW+3.92,z+0.1,maxf(xa,xb),LOW+3.92+h,z+0.16,Shaper.PAINT,Color("d98a2b"))
	_glow(s,Vector3(x0,LOW+3.84,z-0.1),Vector3(x1,LOW+3.9,z+0.12),Color("fff0cf"),1.8,false)
	var n := roundi((x1-x0)/4)
	for k in n+1:
		var x := lerpf(x0,x1,float(k)/n)
		s.solid_box(x-0.07,LOW,z-0.12,x+0.07,LOW+3.9,z+0.06,Shaper.METAL,DARK)
		if k==n: break
		var w := (x1-x0)/n
		if k%4==1: continue   # 敞开的门洞
		s.glass(Vector3(x,LOW,z),Vector3(x+w,LOW,z),Vector3(x+w,LOW+3.9,z),Vector3(x,LOW+3.9,z),Vector3.BACK)
		s.col(x,LOW,z-0.05,x+w,LOW+3.9,z+0.05)
		s.box(x,LOW+2.7,z-0.05,x+w,LOW+2.78,z+0.05,Shaper.METAL,DARK)
	_word("新 华 MALL",Vector3((x0+x1)/2,LOW+4.55,z+0.2),0.8,Color("e8842a"))

func _halls() -> void:
	var s := Shaper.new()
	for r: Rect2 in HALLS:
		s.solid_box(r.position.x,LOW-0.3,r.position.y,r.end.x,LOW,r.end.y,Shaper.FLOOR_TILE,Color("a89c88"))
		for part: PackedVector2Array in cut(PackedVector2Array([r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)]),SKY):
			var b := Rect2(part[0],Vector2.ZERO)
			for p in part: b = b.expand(p)
			s.solid_box(b.position.x,CEIL,b.position.y,b.end.x,CEIL+0.12,b.end.y,Shaper.PAINT,Color("eceae4"))
	var wall := Color("efe9dc")
	for q in [[-76,89.7,-13,90],[5,89.7,66,90],[-76.3,89.7,-76,102],[66,89.7,66.3,102],[-13.3,36,-13,90],[5,36,5.3,90],[-13.3,35.7,5.3,36],[-20,117,12,117.3]]:
		s.solid_box(q[0],LOW,q[1],q[2],TOP-0.4,q[3],Shaper.WALL_TILE,wall)
	# 桥下过道和大厅的圆柱
	for p in [Vector2(-19,104),Vector2(11,104),Vector2(-19,115),Vector2(11,115),Vector2(-15,99),Vector2(7,99)]:
		s.tube(Vector3(p.x,LOW,p.y),Vector3(p.x,CEIL,p.y),0.42,0.42,20,Shaper.GLOSS,CREAM)
		s.col(p.x-0.4,LOW,p.y-0.4,p.x+0.4,CEIL,p.y+0.4)
	# 墙上的木格栅和踢脚，免得一片白
	for q in [[-76.0,-13.0],[5.0,66.0]]:
		s.box(q[0],LOW,90,q[1],LOW+0.16,90.03,Shaper.PAINT,DARK)
		for k in int((q[1]-q[0])/0.4): s.box(q[0]+k*0.4,LOW+0.16,90,q[0]+k*0.4+0.2,LOW+3.75,90.07,Shaper.PLANK,Color("a27a4e"))
	for x: float in [-13.0,4.93]:
		for k in 135: s.box(x,LOW+0.16,36+k*0.4,x+0.07,LOW+3.75,36.2+k*0.4,Shaper.PLANK,Color("a27a4e"))
	# 大厅当中的花池，边沿能坐
	for z: float in [50,62,74]:
		s.solid_box(AX-2.2,LOW,z-1,AX+2.2,LOW+0.45,z+1,Shaper.CONCRETE,CREAM)
		s.box(AX-1.8,LOW+0.45,z-0.6,AX+1.8,LOW+0.47,z+0.6,Shaper.SOIL,Color("5d4634"))
		for k in 160:
			var o := Vector3(AX+s.rnd(-1.7,1.7),LOW+0.47,z+s.rnd(-0.5,0.5))
			s.leaf(o,Vector3(s.rnd(-0.5,0.5),1,s.rnd(-0.5,0.5)),s.rnd(0.5,1.0),0.1,s.vary(Color("4f7a3a"),0.25),0.0,2)
	# 灯带
	for k in 17: _glow(s,Vector3(-74+k*8.6,CEIL-0.05,95.8),Vector3(-69+k*8.6,CEIL,96.2),Color("fff4e0"),2.0,false)
	for x: float in [-11.2,3.2]: _glow(s,Vector3(x-0.1,CEIL-0.05,37),Vector3(x+0.1,CEIL,89),Color("fff4e0"),2.0,false)
	# 一间间铺子：北墙一排，中轴大厅两边各三间
	var spots := []
	for k in 6: spots.append([Transform3D(Basis.IDENTITY,Vector3(-70+k*10.0,LOW,90)),k])
	for k in 5: spots.append([Transform3D(Basis.IDENTITY,Vector3(12+k*11.0,LOW,90)),k+6])
	for k in 3:
		spots.append([Transform3D(Basis(Vector3.UP,PI/2),Vector3(-13,LOW,48+k*15)),k+2])
		spots.append([Transform3D(Basis(Vector3.UP,-PI/2),Vector3(5,LOW,48+k*15)),k+8])
	for q in spots:
		var t: Transform3D = q[0]
		var tone := Color.from_hsv(fposmod(q[1]*0.137+0.05,1.0),0.45,0.62)
		s.push(t)
		s.box(-3.9,0,0,-3.7,3.6,0.35,Shaper.PAINT,DARK)
		s.box(3.7,0,0,3.9,3.6,0.35,Shaper.PAINT,DARK)
		s.box(-3.9,2.9,0,3.9,3.6,0.4,Shaper.PAINT,tone)
		_glow(s,Vector3(-3.6,0.55,0.02),Vector3(3.6,2.85,0.05),Color("ffe9c4"),0.55,false)
		s.box(-3.7,0,0,3.7,0.55,0.3,Shaper.PLANK,Color("a98762"))
		for m in 3:
			s.box(-3.5,0.75+m*0.7,0.05,3.5,0.79+m*0.7,0.3,Shaper.WOOD,Color("8a6a48"))
			for u in 14: s.box(-3.4+u*0.5,0.79+m*0.7,0.1,-3.1+u*0.5,1.02+m*0.7+0.1*((u*7+m)%3),0.27,Shaper.GLOSS,Color.from_hsv(fposmod(u*0.31+m*0.17+q[1]*0.1,1.0),0.5,0.8))
		s.pop()
		var o: Vector3 = t*Vector3(0,3.25,0.44)
		_word(SHOPS[q[1]%SHOPS.size()],o,0.42,Color("fff6e4"),t.basis.get_euler().y)
	# 通地铁的大门
	s.box(AX-2.6,LOW,36,AX+2.6,LOW+3.0,36.08,Shaper.PLAIN,Color("1a2530"))
	s.box(AX-3.2,LOW+3.0,36,AX+3.2,LOW+3.8,36.25,Shaper.PAINT,Color("1f4f8f"))
	for x: float in [-2.8,2.8]: s.box(AX+x-0.2,LOW,36,AX+x+0.2,LOW+3.0,36.3,Shaper.CHROME,STEEL)
	_word("星华广场站　1、2 号线",Vector3(AX,LOW+3.4,36.3),0.4,Color.WHITE)
	_done(s,"地下街")
	for p in [Vector3(-60,-1.7,96),Vector3(-32,-1.7,96),Vector3(AX,-1.7,97),Vector3(24,-1.7,96),Vector3(52,-1.7,96),Vector3(AX,-1.7,76),Vector3(AX,-1.7,48),Vector3(AX,-1.7,111)]:
		_lamp(p,16,1.3,false,Color("fff0dc"))

# ───────── 绿地、花、长椅 ─────────
func _green() -> void:
	var s := Shaper.new()
	var gaps := holes().map(func(r: Rect2) -> Rect2: return r.grow(0.9))
	var post := PackedVector2Array()   # 西北角让给快递驿站：草坪、镶边和树都绕开
	for q in [Vector3(-1,0,-1),Vector3(1,0,-1),Vector3(1,0,1),Vector3(-1,0,1)]:
		var v: Vector3 = transform.affine_inverse()*(Post.SITE*(q*Vector3(Post.W+0.35,0,6.0)+Vector3(0,0,-2.4)))
		post.append(Vector2(v.x,v.z))
	var lawns := [[Vector2(-104,-50),Vector2(-62,-46),Vector2(-62,38),Vector2(-104,38)],[Vector2(-83,44),Vector2(-62,44),Vector2(-62,69),Vector2(-83,69)],
		[Vector2(57,-44),Vector2(97,-42),Vector2(97,14),Vector2(55,14)],[Vector2(55,20),Vector2(97,20),Vector2(96,73),Vector2(55,73)],
		[Vector2(-84,-124),Vector2(-40,-121),Vector2(-40,-92),Vector2(-84,-92)],[Vector2(-56,-88),Vector2(-34,-88),Vector2(-34,-69),Vector2(-56,-69)],
		[Vector2(29,-113),Vector2(54,-111),Vector2(50,-68),Vector2(29,-68)],[Vector2(57,-60),Vector2(97,-60),Vector2(97,-49),Vector2(57,-49)],
		[Vector2(60,-108),Vector2(68,-108),Vector2(68,-100),Vector2(60,-100)],[Vector2(73,-108),Vector2(81,-108),Vector2(81,-100),Vector2(73,-100)],[Vector2(88,-98),Vector2(96,-98),Vector2(96,-90),Vector2(88,-90)]]
	for q in lawns:
		var poly := PackedVector2Array(q)
		var parts := []
		for part: PackedVector2Array in cut(poly,gaps): parts.append_array(Geometry2D.clip_polygons(part,post))
		for part: PackedVector2Array in parts:
			for i in Geometry2D.triangulate_polygon(part): s.v(Vector3(part[i].x,TOP+0.05,part[i].y),Vector3.UP,GREEN,Shaper.LAWN)
		for i in 4:  # 石头镶边，遇到坡道口断开
			var a := poly[i]
			var b := poly[(i+1)%4]
			var n := ceili(a.distance_to(b)/2)
			for k in n:
				var p := a.lerp(b,float(k)/n)
				var r := a.lerp(b,float(k+1)/n)
				if gaps.any(func(g: Rect2) -> bool: return g.has_point((p+r)/2)) or Geometry2D.is_point_in_polygon((p+r)/2,post): continue
				s.at((p.x+r.x)/2,TOP,(p.y+r.y)/2,-(r-p).angle())
				s.box(-p.distance_to(r)/2,0,-0.1,p.distance_to(r)/2,0.12,0.1,Shaper.KERB,CREAM)
				s.pop()
	# 弯弯的石板小路
	var walks := []
	for q in [[-72,-47,37,3.5],[-68,45,68,2.0],[76,-43,13,8.0],[77,21,72,8.0]]:
		var line := PackedVector2Array()
		for i in 33:
			var t := i/32.0
			line.append(Vector2(q[0]+sin(t*TAU)*q[3],lerpf(q[1],q[2],t)))
		walks.append(line)
		for i in 32:
			var n := (line[i+1]-line[i]).orthogonal().normalized()*1.0
			s.quad(Vector3(line[i].x-n.x,TOP+0.065,line[i].y-n.y),Vector3(line[i].x+n.x,TOP+0.065,line[i].y+n.y),Vector3(line[i+1].x+n.x,TOP+0.065,line[i+1].y+n.y),Vector3(line[i+1].x-n.x,TOP+0.065,line[i+1].y-n.y),Vector3.UP,Shaper.SLAB,Color("d5cbb8"))
	_done(s,"绿地")
	# 花坛：菊花一片片，红的黄的紫的
	var beds := []
	for q in [[-66,-34],[-79,-12],[-66,10],[-78,30],[-66,53],[-65,64],[64,-32],[88,-22],[66,2],[90,8],[64,34],[89,44],[66,62],[-62,-108],[42,-92]]: beds.append(Vector2(q[0],q[1]))
	for i in beds.size():
		var f := Shaper.new(77+i)
		var o: Vector2 = beds[i]
		f.ell(Vector3(o.x,TOP,o.y),Vector3(3.4,0.22,2.0),20,6,Shaper.SOIL,Color("5d4634"))
		for k in 200:
			var a := f.rf()*TAU
			var r := sqrt(f.rf())
			var p := Vector3(o.x+cos(a)*r*3.2,TOP+0.12+0.2*sqrt(1-r*r),o.y+sin(a)*r*1.8)
			f.ell(p,Vector3.ONE*f.rnd(0.09,0.15),5,3,Shaper.LEAF,Color("4f7434"))
			f.ell(p+Vector3.UP*0.1,Vector3(0.09,0.05,0.09),6,3,Shaper.CLOTH,f.vary(Color(BEDS[(i+(0 if p.x<o.x else 1))%4]),0.15))
		_done(f,"花坛",140)
	# 树：绿地里散着，北边临街一排
	var rng := RandomNumberGenerator.new()
	rng.seed = 2022
	var placed: Array[Vector2] = []
	var grow := func(p: Vector2) -> void:
		placed.append(p)
		var place := Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*rng.randf_range(0.6,0.9)),Vector3(p.x,TOP,p.y))
		if Geometry2D.offset_polygon(post,2.2).any(func(q: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(p,q)): return
		Trees.plant(self,place,1200)
	for i in 16: if absf(-80+i*8.6-AX)>9: grow.call(Vector2(-80+i*8.6,-126.5+(i*8.6)*0.079))
	for q in lawns:
		var poly := PackedVector2Array(q)
		var box := Rect2(poly[0],Vector2.ZERO)
		for p in poly: box = box.expand(p)
		for i in int(box.get_area()/130):
			var p := box.position+Vector2(rng.randf(),rng.randf())*box.size
			if not Geometry2D.is_point_in_polygon(p,poly) or gaps.any(func(g: Rect2) -> bool: return g.grow(1.5).has_point(p)): continue
			if placed.any(func(o: Vector2) -> bool: return o.distance_to(p)<6) or beds.any(func(o: Vector2) -> bool: return o.distance_to(p)<4.5): continue
			var off := true
			for line: PackedVector2Array in walks:
				for o in line: if o.distance_to(p)<2.4: off = false
			if off and absf(p.x+60)>3.5 and absf(p.x-53)>3.5: grow.call(p)

func _lamps() -> void:
	var s := Shaper.new()
	var globes := Shaper.new()
	for x: float in [-60.0,53.0]:
		for i in 8:
			var o := Vector3(x,TOP,-50+i*19)
			s.lathe(o,[[0.42,0],[0.42,0.3],[0.26,0.4],[0.2,1.1],[0.1,1.3]],12,Shaper.CONCRETE,CREAM)
			s.tube(o+Vector3.UP*1.3,o+Vector3.UP*7.6,0.09,0.07,10,Shaper.METAL,Color("eceae2"))
			s.col(o.x-0.3,TOP,o.z-0.3,o.x+0.3,TOP+7,o.z+0.3)
			for tier in 2:
				var n := 6-tier*2
				var r := 0.95-tier*0.35
				var y := 6.4+tier*0.85
				for k in n:
					var d := Vector3(cos(k*TAU/n),0,sin(k*TAU/n))*r
					s.path([o+Vector3.UP*(y-0.5),o+d*0.7+Vector3.UP*(y-0.45),o+d+Vector3.UP*(y-0.12)],0.03,6,Shaper.METAL,Color("eceae2"))
					_globe(globes,o+d+Vector3.UP*(y+0.08),0.21)
			_globe(globes,o+Vector3.UP*8.0,0.26)
			_lamp(o+Vector3.UP*6.2,26,4.0)
			if i<7:  # 两盏灯之间一条长椅，背对绿地
				var side := 1.0 if x<0 else -1.0
				_bench(s,Vector3(x+side*0.4,TOP,-40.5+i*19),side)
	# 西北角的高杆灯
	var m := Vector3(-80,TOP,-96+8)
	s.tube(m,m+Vector3.UP*25,0.24,0.12,12,Shaper.METAL,STEEL)
	s.col(m.x-0.24,0,m.z-0.24,m.x+0.24,25,m.z+0.24)
	for k in 6:
		s.at(m.x,TOP+24.6,m.z,k*TAU/6)
		s.box(-0.35,-0.2,0.5,0.35,0.2,0.9,Shaper.METAL,DARK)
		_glow(globes,Vector3(-0.3,-0.26,0.55),Vector3(0.3,-0.2,0.88),Color("eaf4ff"),3.0)
		s.pop()
	_done(s,"华灯")
	_done(globes,"灯球")

func _globe(s: Shaper, o: Vector3, r: float) -> void:
	for j in 5:
		for i in 10:
			var p := []
			for q in [[i,j],[i+1,j],[i+1,j+1],[i,j+1]]:
				var a: float = q[0]*TAU/10
				var b: float = q[1]*PI/5-PI/2
				p.append(o+Vector3(cos(a)*cos(b),sin(b),sin(a)*cos(b))*r)
			var uv := PackedVector2Array([Vector2(1.1,0),Vector2(1.1,0),Vector2(1.1,0),Vector2(1.1,0)])  # 乳白灯罩，白天也是白的
			s.quad(p[0],p[1],p[2],p[3],((p[0]+p[2])/2-o).normalized(),Shaper.GLOW,Color("fff0d0"),uv)

func _bench(s: Shaper, o: Vector3, side: float) -> void:
	s.at(o.x,o.y,o.z,side*PI/2)   # 坐着朝中轴，+Z 是朝向
	for x: float in [-0.95,0.95]: s.box(x-0.12,0,-0.24,x+0.12,0.4,0.24,Shaper.CONCRETE,CREAM)
	for k in 5: s.box(-1.2,0.4,-0.26+k*0.106,1.2,0.45,-0.17+k*0.106,Shaper.PLANK,Color("9b6f45"))
	for k in 3: s.box(-1.2,0.56+k*0.13,-0.33,1.2,0.66+k*0.13,-0.29,Shaper.PLANK,Color("9b6f45"))
	for x: float in [-0.95,0.95]: s.box(x-0.03,0.4,-0.3,x+0.03,0.94,-0.26,Shaper.METAL,DARK)
	s.col(-1.2,0,-0.33,1.2,0.45,0.27)
	s.pop()
	Spot.make(self,o,Vector3(0.9,0.95,2.4),"在长椅上坐会儿",sit.bind(o+Vector3.UP*0.45,-side*PI/2-0.0))

## 东南角的钢格花架
func _pergola() -> void:
	var s := Shaper.new()
	for x: float in [76,82,88]:
		for z: float in [86,92,98,104]:
			s.solid_box(x-0.12,TOP,z-0.12,x+0.12,TOP+4,z+0.12,Shaper.METAL,Color("8d7355"))
	for k in 9: s.box(75+k*1.75-0.06,TOP+4,84.8,75+k*1.75+0.06,TOP+4.2,105.2,Shaper.METAL,Color("8d7355"))
	for k in 14: s.box(74.8,TOP+4.2,85+k*1.54-0.05,89.2,TOP+4.36,85+k*1.54+0.05,Shaper.METAL,Color("a88a66"))
	_done(s,"花架")

# ───────── 广场北面：彩电大楼（内蒙古电视台旧址） ─────────
func _television() -> void:
	var s := Shaper.new()
	var white := Color("e9e4da")
	var rust := Color("b8653a")
	var glass := Color("2d3b45")
	s.at(AX,0,-178,-0.082)
	# 裙楼：白墙，顶上一圈砖红竖条，底层深色玻璃
	# 东侧底层新闻采编室：留出实体入口和可走的首层室内。
	s.solid_box(-54,0,-11,26,15.5,11,Shaper.PAINT,white)
	s.solid_box(36,0,-11,54,15.5,11,Shaper.PAINT,white)
	s.solid_box(26,0,-11,36,15.5,4.5,Shaper.PAINT,white)
	s.solid_box(26,3.4,4.5,36,15.5,11,Shaper.PAINT,white)
	for z: float in [11.0,-11.0]:
		var o := 0.0 if z>0 else -0.12
		if z>0:
			s.box(-52,0.4,z+o,26,3.9,z+o+0.12,Shaper.GLOSS,glass)
			s.box(36,0.4,z+o,52,3.9,z+o+0.12,Shaper.GLOSS,glass)
		else: s.box(-52,0.4,z+o,52,3.9,z+o+0.12,Shaper.GLOSS,glass)
		for y: float in [6.0,8.8]: s.box(-52,y,z+o,52,y+1.7,z+o+0.1,Shaper.GLOSS,glass)
		for i in 53:
			var x := -52+i*2
			s.box(x-0.18,3.4 if z>0 and x>=26 and x<=36 else .4,z+o*3.2,x+0.18,10.6,z+o*3.2+0.32,Shaper.PAINT,white)
		for i in 60: s.box(-53.2+i*1.8,11.6,z+o*1.6,-52.3+i*1.8,15.0,z+o*1.6+0.18,Shaper.PAINT,rust)
	s.box(-54.4,15.5,-11.4,54.4,16.0,11.4,Shaper.PAINT,white)
	s.solid_box(-13,3.9,11,13,4.5,15,Shaper.PAINT,white)
	for x: float in [-12,-4,4,12]: s.solid_box(x-0.3,0,14.2,x+0.3,3.9,14.8,Shaper.CONCRETE,white)
	# 塔楼：密密的白竖肋夹着深色窗
	s.solid_box(-12.5,16,-9,12.5,64,8,Shaper.GLOSS,glass)
	for f in 17: s.box(-12.6,16+f*2.82,-9.1,12.6,16.95+f*2.82,8.1,Shaper.PAINT,white)
	for i in 12:
		var x := -12.6+i*25.2/11
		for z: float in [-9.0,8.0]: s.box(x-0.42,16,z-0.55,x+0.42,65,z+0.55,Shaper.PAINT,white)
	for i in 8:
		var z := -9.0+i*17.0/7
		for x: float in [-12.5,12.5]: s.box(x-0.5,16,z-0.42,x+0.5,65,z+0.42,Shaper.PAINT,white)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1987
	for f in 17:   # 夜里亮着的窗
		for i in 11:
			if rng.randf()<0.45: continue
			var x := -12.6+(i+0.5)*25.2/11
			_glow(s,Vector3(x-0.68,17.05+f*2.82,8.02),Vector3(x+0.68,18.7+f*2.82,8.06),Color("ffe6b4"),1.1)
	s.solid_box(-13.6,65,-10,13.6,66.2,9,Shaper.PAINT,white)
	s.solid_box(-9,66.2,-7,9,70,6,Shaper.GLOSS,glass)
	s.solid_box(-11.5,70,-9,11.5,75.5,8,Shaper.PAINT,rust)
	for i in 24: s.box(-11.5+i,70.1,8,-11.2+i,75.4,8.2,Shaper.PAINT,Shaper.dim(rust,0.7))
	_glow(s,Vector3(-11.5,69.85,-9),Vector3(11.5,70,8.1),WARM,1.6)
	s.tube(Vector3(0,75.5,0),Vector3(0,81,0),1.7,1.2,14,Shaper.PAINT,rust,true)
	s.tube(Vector3(0,81,0),Vector3(0,104,0),0.4,0.08,8,Shaper.METAL,Color("b8bcc0"))
	for k in 6: s.tube(Vector3(-1.2+k*0.12,84+k*2.4,0),Vector3(1.2-k*0.12,84+k*2.4,0),0.06,0.06,6,Shaper.METAL,STEEL)
	s.pop()
	_done(s,"彩电大楼")

# ───────── 坐下、下到地下、昼夜 ─────────
func sit(at: Vector3, yaw: float) -> void:
	if not player or player.locked or player.held or player.riding: return
	_seat = at
	_seat_yaw = yaw
	player.held = true
	player.velocity = Vector3.ZERO
	player.sunk = player._cam_y*0.53-0.45
	player.look_to(global_rotation.y+yaw,0)

func stand() -> void:
	if not _seat.is_finite(): return
	player.global_position = to_global(_seat-Vector3.UP*0.4+Vector3(-sin(_seat_yaw),0,-cos(_seat_yaw))*0.8)
	player.held = false
	player.sunk = 0.0
	_seat = Vector3.INF
	player.hint.emit("")

func underground(p: Vector3) -> bool:
	var q := Vector2(p.x,p.z)
	if p.y>1.5 or p.y<LOW-3: return false
	for r: Rect2 in COURTS+WELLS+RAMPS: if r.has_point(q): return true
	return p.y<-0.6 and (HALLS+SKY).any(func(r: Rect2) -> bool: return r.grow(0.3).has_point(q))

func _physics_process(dt: float) -> void:
	if not player: return
	if _seat.is_finite():
		if player.locked or not travel.in_city: stand()
		elif player._key(KEY_W)+player._key(KEY_S)+player._key(KEY_A)+player._key(KEY_D)+player._key(KEY_SPACE)>0: stand()
		else:
			player.carried(to_global(_seat+Vector3.UP*player._cam_y*0.47),0.0,dt)
			player.hint.emit("迈一步就起身")
	var inside := travel.in_city and underground(to_local(player.global_position))
	if inside!=below:
		below = inside
		var ground: StaticBody3D = travel.wild.get_node("碰撞")
		if inside: player.add_collision_exception_with(ground)
		else: player.remove_collision_exception_with(ground)

func _process(dt: float) -> void:
	_clock -= dt
	if _clock>0 or not travel: return
	_clock = 0.4
	var hour := travel.day_night.hour
	raise(hour)
	var night := travel.in_city and (hour<6.6 or hour>18.4)
	for l in lights: l.visible = night
