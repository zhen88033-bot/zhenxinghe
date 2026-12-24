extends RefCounted
## 公园里的东西怎么造：六角亭、庭院灯、长椅、步道、木栈道、湖岸、花坛、垂柳、摩天轮。
## 月城公园、大墨河滨河公园（公园.gd）和小区里的公园、花园（小区.gd）共用。都往 Shaper 里画，原点在地面。
const STONE := Color("a39c8f")
const DARK := Color("33393d")
const RED := Color("93301f")
const GREEN := Color("2f6158")
const GOLD := Color("d9b25c")
const TILES := Color("4a6b60")
const TIMBER := Color("a06f45")
const IVORY := Color("dcd8cc")
const LAMP_Y := 3.25       # 庭院灯的灯有多高
const LAMP_GAP := 24.0     # 步道上隔多远一盏，和 着色器/实体.gdshader 里的 24 一致
const FLOWERS := ["c8385a","e0a92f","c9502c","d8d2e6","8a55a8"]

# ───────── 亭子 ─────────
## 六角亭。R 是柱子到中心多远，open 是哪几面不设坐凳（第 k 面朝 +Z 转 k×60°）
static func pavilion(s: Shaper, R: float, open: Array) -> void:
	var ap := R*cos(PI/6)
	var top := 2.85
	# 两级台基，外圈是缓坡一样的碰撞，走得上去
	for q in [[R+1.05,0.0,0.15],[R+0.65,0.15,0.30]]:
		for k in 6:
			s.at(0,0,0,k*PI/3)
			var h: float = q[0]/2
			var z: float = q[0]*cos(PI/6)
			s.quad(Vector3(-h,q[1],z),Vector3(h,q[1],z),Vector3(h,q[2],z),Vector3(-h,q[2],z),Vector3.BACK,Shaper.CONCRETE,STONE)
			for v: Vector3 in [Vector3(0,q[2],0),Vector3(-h,q[2],z),Vector3(h,q[2],z)]: s.v(v,Vector3.UP,Color("a39a89") if q[2]>0.2 else STONE,Shaper.SLAB if q[2]>0.2 else Shaper.CONCRETE)
			s.pop()
	for k in 6:
		s.at(0,0,0,k*PI/3)
		var half := R/2
		# 柱子在这一面的左端：石鼓、红柱、柱头
		var c := Vector3(-half,0.3,ap)
		s.lathe(c,[[0.17,0.0],[0.23,0.05],[0.24,0.12],[0.19,0.20],[0.13,0.21]],14,Shaper.CONCRETE,STONE)
		s.tube(c+Vector3.UP*0.2,c+Vector3.UP*(top-0.2),0.125,0.115,14,Shaper.PAINT,RED)
		s.col(c.x-0.13,0,c.z-0.13,c.x+0.13,top,c.z+0.13)
		# 上下两道枋，中间青绿垫板描金
		s.box(-half,top-0.30,ap-0.07,half,top-0.10,ap+0.07,Shaper.PAINT,GREEN)
		s.box(-half,top-0.10,ap-0.10,half,top+0.04,ap+0.10,Shaper.PAINT,RED)
		s.box(-half,top-0.40,ap-0.05,half,top-0.30,ap+0.05,Shaper.PAINT,RED)
		for z: float in [ap-0.078,ap+0.078]:
			s.box(-half*0.42,top-0.27,z-0.004,half*0.42,top-0.13,z+0.004,Shaper.PAINT,Color("25476b"))
			for y: float in [top-0.285,top-0.125]: s.box(-half+0.12,y,z-0.005,half-0.12,y+0.012,z+0.005,Shaper.GLOSS,GOLD)
			for x: float in [-half*0.44,half*0.44]: s.box(x-0.012,top-0.27,z-0.005,x+0.012,top-0.13,z+0.005,Shaper.GLOSS,GOLD)
		# 倒挂楣子：步步锦的细格
		var n := roundi((R-0.3)/0.16)
		for i in n+1:
			var x := lerpf(-half+0.15,half-0.15,float(i)/n)
			var drop := 0.30 if i%2==0 else 0.17
			s.box(x-0.011,top-0.4-drop,ap-0.014,x+0.011,top-0.4,ap+0.014,Shaper.PAINT,GREEN)
		for y: float in [top-0.57,top-0.70]: s.box(-half+0.12,y-0.011,ap-0.014,half-0.12,y+0.011,ap+0.014,Shaper.PAINT,GREEN)
		for side: float in [-1.0,1.0]:   # 花牙子
			for j in 3: s.box(side*(half-0.13-j*0.09)-0.045,top-0.80+j*0.03,ap-0.016,side*(half-0.13-j*0.09)+0.045,top-0.70,ap+0.016,Shaper.PAINT,GREEN)
		if not k in open:
			# 坐凳和靠背（美人靠），靠背往外斜
			s.solid_box(-half+0.14,0.66,ap-0.42,half-0.14,0.72,ap+0.04,Shaper.WOOD,TIMBER)
			for x: float in [-half*0.55,0.0,half*0.55]: s.box(x-0.04,0.3,ap-0.32,x+0.04,0.66,ap-0.04,Shaper.PAINT,RED)
			var bars := roundi((R-0.4)/0.17)
			for i in bars+1:
				var x := lerpf(-half+0.2,half-0.2,float(i)/bars)
				s.tube(Vector3(x,0.72,ap+0.01),Vector3(x,0.96,ap+0.13),0.014,0.014,5,Shaper.PAINT,RED)
				s.tube(Vector3(x,0.96,ap+0.13),Vector3(x,1.16,ap+0.15),0.014,0.014,5,Shaper.PAINT,RED)
			s.tube(Vector3(-half+0.14,1.17,ap+0.15),Vector3(half-0.14,1.17,ap+0.15),0.032,0.032,8,Shaper.PAINT,RED,true)
		s.pop()
	_roof(s,R,top)

## 六坡攒尖顶：檐口两头翘起来，坡面往上越来越陡，一垄一垄的瓦
static func _roof(s: Shaper, R: float, top: float) -> void:
	var E := R*1.34
	var H := R*0.62
	var y0 := top+0.02
	var spot := func(u: float, v: float, sink := 0.0) -> Vector3:
		var c := absf(u*2.0-1.0)
		var up := pow(c,3.0)*(1.0-v)*(1.0-v)
		var r: float = lerpf(E*(1.0+0.05*up),0.10,v)
		return Vector3((u-0.5)*r,y0+H*(0.45*v+0.55*v*v)+R*0.12*up-sink,r*cos(PI/6))
	var columns := roundi(E/0.2)
	var fine := columns*4
	var rows := 7
	var length := Vector2(E*cos(PI/6),H).length()
	for k in 6:
		s.at(0,0,0,k*PI/3)
		var points := []
		var normals := []
		for j in rows+1:
			var line := PackedVector3Array()
			var ns := PackedVector3Array()
			for i in fine+1:
				var u := float(i)/fine
				var v := float(j)/rows
				var p: Vector3 = spot.call(u,v)
				var du: Vector3 = spot.call(u+0.004,v)-spot.call(u-0.004,v)
				var dv: Vector3 = spot.call(u,v+0.01)-spot.call(u,v-0.01)
				var flat := du.cross(-dv).normalized()
				if flat.y<0: flat = -flat
				var wave := u*columns*TAU
				var fade := 1.0-v*v
				line.append(p+flat*0.024*cos(wave)*fade)
				ns.append((flat+du.normalized()*0.75*sin(wave)*fade).normalized())
			points.append(line)
			normals.append(ns)
		for j in rows:
			for i in fine:
				var a: Vector3 = s.xf*points[j][i]
				var b: Vector3 = s.xf*points[j][i+1]
				var c: Vector3 = s.xf*points[j+1][i+1]
				var d: Vector3 = s.xf*points[j+1][i]
				var u0 := float(i)/fine*columns*0.2
				var u1 := float(i+1)/fine*columns*0.2
				var v0 := float(j)/rows*length
				var v1 := float(j+1)/rows*length
				var t := s.xf.basis
				s._patch(a,b,c,d,t*normals[j][i],t*normals[j][i+1],t*normals[j+1][i+1],t*normals[j+1][i],TILES,Shaper.TILE,Vector2(u0,v0),Vector2(u1,v0),Vector2(u1,v1),Vector2(u0,v1),0.0)
		# 顶棚：木望板和椽子，看上去是暖的木色
		for i in 8:
			for j in 3:
				var a: Vector3 = spot.call(i/8.0,j/3.0,0.09)
				var b: Vector3 = spot.call((i+1)/8.0,j/3.0,0.09)
				var c: Vector3 = spot.call((i+1)/8.0,(j+1)/3.0,0.09)
				var d: Vector3 = spot.call(i/8.0,(j+1)/3.0,0.09)
				var n := (b-a).cross(d-a).normalized()
				s.quad(a,b,c,d,n if n.y<0 else -n,Shaper.PLANK,Color("d2a878"))
			var e0: Vector3 = spot.call(i/8.0,0.0,0.09)
			var e1: Vector3 = spot.call((i+1)/8.0,0.0,0.09)
			s.quad(e0,e1,e1+Vector3.UP*0.09,e0+Vector3.UP*0.09,Vector3.BACK,Shaper.PAINT,RED)
		for i in 9:
			var u := (i+0.5)/9.0
			for j in 3: s.tube(spot.call(u,j*0.2,0.125),spot.call(u,(j+1)*0.2,0.125),0.032,0.032,6,Shaper.PAINT,Color("a8482f"),j==0,-2,GREEN)
		for i in columns+1:   # 檐口一排瓦当
			var p: Vector3 = spot.call(float(i)/columns,0.0)
			s.tube(p+Vector3(0,0.012,-0.03),p+Vector3(0,0.0,0.035),0.044,0.044,8,Shaper.PLAIN,TILES.darkened(0.12),true)
		# 戗脊顺着两坡相交的地方走，末端起翘
		var last: Vector3 = spot.call(0.0,-0.0)+Vector3(-0.07,0.13,0.12)
		for j in 11:
			var p: Vector3 = spot.call(0.0,j/10.0)+Vector3.UP*0.045
			s.tube(last,p,0.052 if j==0 else 0.075,0.075,8,Shaper.PLAIN,TILES.darkened(0.25),j==0)
			last = p
		s.pop()
	s.lathe(Vector3.UP*(y0+H-0.03),[[0.24,0.0],[0.25,0.08],[0.13,0.14],[0.12,0.20],[0.20,0.30],[0.22,0.40],[0.15,0.52],[0.06,0.60],[0.05,0.68],[0.0,0.80]],16,Shaper.GLOSS,GOLD)

# ───────── 灯、椅子、垃圾桶 ─────────
static func lamp(s: Shaper) -> void:
	s.lathe(Vector3.ZERO,[[0.19,0.0],[0.19,0.10],[0.12,0.16],[0.10,0.42],[0.075,0.48],[0.055,0.56],[0.048,2.86],[0.085,2.92],[0.06,2.98]],12,Shaper.PAINT,DARK)
	for i in 6:   # 六面宫灯：乳白灯罩，深色边框
		s.at(0,LAMP_Y,0,i*PI/3)
		var a := Vector3(-0.09,-0.26,0.156)
		var b := Vector3(-0.125,0.22,0.217)
		var uv := PackedVector2Array([Vector2(1.15,0),Vector2(1.15,0),Vector2(0.8,0),Vector2(0.8,0)])
		s.quad(a,Vector3(-a.x,a.y,a.z),Vector3(-b.x,b.y,b.z),b,Vector3(0,-0.12,1),Shaper.GLOW,Color("ffe6bd"),uv)
		s.tube(a,b,0.012,0.012,5,Shaper.PAINT,DARK)
		s.tube(a,Vector3(-a.x,a.y,a.z),0.012,0.012,5,Shaper.PAINT,DARK)
		s.tube(b,Vector3(-b.x,b.y,b.z),0.014,0.014,5,Shaper.PAINT,DARK)
		var tip := Vector3(0,0.42,0)
		var e := Vector3(-0.17,0.21,0.294)
		var n := (Vector3(-e.x,e.y,e.z)-e).cross(tip-e).normalized()
		for v: Vector3 in [e,Vector3(-e.x,e.y,e.z),tip]: s.v(v,n if n.y>0 else -n,DARK,Shaper.PAINT)
		s.pop()
	s.lathe(Vector3.UP*(LAMP_Y+0.4),[[0.03,0.0],[0.045,0.05],[0.0,0.12]],8,Shaper.GLOSS,GOLD)

## 铸铁腿、弯背木条长椅，坐着朝 +Z
static func bench(s: Shaper) -> void:
	for x: float in [-0.78,0.78]:
		s.path([Vector3(x,0.0,0.25),Vector3(x,0.22,0.19),Vector3(x,0.41,0.23)],0.022,6,Shaper.PAINT,DARK)
		s.path([Vector3(x,0.0,-0.31),Vector3(x,0.22,-0.22),Vector3(x,0.40,-0.20),Vector3(x,0.66,-0.27),Vector3(x,0.90,-0.36)],0.022,6,Shaper.PAINT,DARK)
		s.path([Vector3(x,0.40,0.23),Vector3(x,0.385,0.0),Vector3(x,0.40,-0.20)],0.02,6,Shaper.PAINT,DARK)
		s.path([Vector3(x,0.41,0.23),Vector3(x,0.62,0.22),Vector3(x,0.655,0.12),Vector3(x,0.64,-0.26)],0.018,6,Shaper.PAINT,DARK)
	for q in [[0.425,0.225,0.0],[0.412,0.135,0.0],[0.408,0.045,0.0],[0.412,-0.045,0.0],[0.42,-0.135,0.0],[0.54,-0.215,1.27],[0.65,-0.245,1.27],[0.76,-0.285,1.22],[0.87,-0.33,1.19]]:
		s.push(Transform3D(Basis(Vector3.RIGHT,q[2]),Vector3(0,q[0],q[1])))
		s.box(-0.92,-0.014,-0.039,0.92,0.014,0.039,Shaper.WOOD,s.vary(Color("a9784a"),0.08))
		s.pop()

static func bin(s: Shaper) -> void:
	for i in 2:
		var x := i*0.52-0.5
		var tint: Color = [Color("2f6d4b"),Color("4b5358")][i]
		s.box(x,0.08,-0.2,x+0.48,0.86,0.2,Shaper.PAINT,tint)
		for k in 5: s.box(x+0.03+k*0.088,0.12,0.2,x+0.09+k*0.088,0.6,0.216,Shaper.WOOD,TIMBER)
		s.box(x+0.10,0.67,0.2,x+0.38,0.79,0.206,Shaper.PLAIN,Color("14171a"))
	s.box(-0.56,0.86,-0.24,0.54,0.92,0.24,Shaper.PAINT,DARK)
	for x: float in [-0.5,0.44]: s.box(x,0,-0.16,x+0.06,0.08,0.16,Shaper.PAINT,DARK)

# ───────── 植物 ─────────
## 一团矮灌木，flower 给了颜色就开花
static func shrub(s: Shaper, r: float, h: float, green: Color, leaves: int, flower := Color(0,0,0,0)) -> void:
	s.ell(Vector3(0,h*0.42,0),Vector3(r*0.70,h*0.46,r*0.70),9,6,Shaper.LEAF,green.darkened(0.45),0.12)
	for i in leaves:
		var a := s.rnd(0,TAU)
		var b := asin(s.rnd(-0.25,1.0))
		var d := Vector3(cos(a)*cos(b),sin(b),sin(a)*cos(b))
		var k := s.rnd(0.72,0.98)
		var p := Vector3(d.x*r*k,h*0.45+d.y*h*0.5*k,d.z*r*k)
		s.leaf(p,d+Vector3(s.rnd(-0.6,0.6),s.rnd(-0.1,0.6),s.rnd(-0.6,0.6)),s.rnd(0.075,0.12),s.rnd(0.045,0.07),s.vary(green,0.25),0.12,1)
	if flower.a==0: return
	for i in leaves/7:
		var a := s.rnd(0,TAU)
		var b := asin(s.rnd(0.05,1.0))
		var d := Vector3(cos(a)*cos(b),sin(b),sin(a)*cos(b))
		blossom(s,Vector3(d.x*r,h*0.46+d.y*h*0.54,d.z*r),d,s.rnd(0.032,0.045),s.vary(flower,0.14))

## 五瓣小花，朝 d 开
static func blossom(s: Shaper, o: Vector3, d: Vector3, r: float, c: Color) -> void:
	var u := d.cross(Vector3.RIGHT if absf(d.x)<0.8 else Vector3.UP).normalized()
	var w := d.cross(u)
	for i in 5:
		var a := i*TAU/5
		var x := u*cos(a)+w*sin(a)
		var y := (w*cos(a)-u*sin(a))*0.5
		s.quad(o,o+(x*0.7+y)*r+d*r*0.25,o+x*r*1.25+d*r*0.3,o+(x*0.7-y)*r+d*r*0.25,(d+Vector3.UP*0.3).normalized(),Shaper.CLOTH,c)
	s.quad(o+u*r*0.24+d*r*0.2,o+w*r*0.24+d*r*0.2,o-u*r*0.24+d*r*0.2,o-w*r*0.24+d*r*0.2,d,Shaper.CLOTH,Color("e8c04a"))

## 花坛：石沿，里头一行一行的花。half 是半长、半宽
static func bed(s: Shaper, half: Vector2, seed_id := 0) -> void:
	for z: float in [-1.0,1.0]:
		s.solid_box(-half.x,0,z*half.y-0.12,half.x,0.36,z*half.y+0.12,Shaper.CONCRETE,STONE)
		s.box(-half.x-0.05,0.36,z*half.y-0.17,half.x+0.05,0.43,z*half.y+0.17,Shaper.CONCRETE,STONE.lightened(0.15))
	for x: float in [-1.0,1.0]:
		s.solid_box(x*(half.x-0.12)-0.12,0,-half.y,x*(half.x-0.12)+0.12,0.36,half.y,Shaper.CONCRETE,STONE)
		s.box(x*(half.x-0.12)-0.17,0.361,-half.y,x*(half.x-0.12)+0.17,0.431,half.y,Shaper.CONCRETE,STONE.lightened(0.15))
	s.quad(Vector3(-half.x,0.31,-half.y),Vector3(half.x,0.31,-half.y),Vector3(half.x,0.31,half.y),Vector3(-half.x,0.31,half.y),Vector3.UP,Shaper.SOIL,Shaper.C.soil)
	s.col(-half.x,0,-half.y,half.x,0.36,half.y)
	var rows := roundi((half.y*2-0.5)/0.3)
	var cols := roundi((half.x*2-0.5)/0.29)
	for j in rows:
		var tint := Color(FLOWERS[(j*2/maxi(rows/2,1)+seed_id)%FLOWERS.size()])
		for i in cols:
			var o := Vector3(lerpf(-half.x+0.32,half.x-0.32,(i+0.25+0.5*s.rf())/cols),0.31,lerpf(-half.y+0.28,half.y-0.28,(j+0.25+0.5*s.rf())/rows))
			var h := s.rnd(0.17,0.29)
			for k in 7: s.leaf(o+Vector3.UP*h*0.25*(k%3),Vector3(cos(k*2.4),s.rnd(0.3,1.0),sin(k*2.4)),s.rnd(0.12,0.19),0.06,s.vary(Color("4d7d38"),0.22),0.1,1)
			for k in 3:
				var tip := o+Vector3(s.rnd(-0.08,0.08),h+s.rnd(-0.03,0.05),s.rnd(-0.08,0.08))
				blossom(s,tip,Vector3(s.rnd(-0.5,0.5),1,s.rnd(-0.5,0.5)).normalized(),s.rnd(0.042,0.06),s.vary(tint,0.12))

## 湖边的垂柳，枝条一根根挂到快着地。wide 是叶子放大几倍，远处用少而宽的
static func willow(s: Shaper, strands: int, wide := 1.0) -> void:
	var bark := Color("6f6350")
	s.tube(Vector3(0,-0.15,0),Vector3(0.10,0.5,0.03),0.34,0.23,10,Shaper.BARK,bark)
	s.tube(Vector3(0.10,0.5,0.03),Vector3(0.28,2.5,-0.10),0.23,0.17,10,Shaper.BARK,bark)
	var fork := Vector3(0.28,2.45,-0.10)
	var ends := []
	for i in 9:
		var a := i*2.4+s.rnd(-0.3,0.3)
		var l := s.rnd(1.0,2.3)
		var mid := fork+Vector3(cos(a)*l*0.45,s.rnd(1.0,1.6),sin(a)*l*0.45)
		var end := fork+Vector3(cos(a)*l,s.rnd(1.9,3.3),sin(a)*l)
		s.tube(fork,mid,0.095,0.06,7,Shaper.BARK,bark)
		s.tube(mid,end,0.06,0.02,6,Shaper.BARK,bark)
		ends.append([mid,end])
	for i in strands:
		var q: Array = ends[i%9]
		var p: Vector3 = (q[0] as Vector3).lerp(q[1],s.rnd(0.1,1.0))+Vector3(s.rnd(-0.3,0.3),s.rnd(-0.1,0.35),s.rnd(-0.3,0.3))
		var a := s.rnd(0,TAU)
		var out := s.rnd(0.35,1.35)
		var d := Vector3(cos(a),0,sin(a))
		var bottom := s.rnd(0.9,2.4)
		var tint := s.vary(Color("4f7230"),0.16)
		var steps := 9
		var last := p
		for j in range(1,steps+1):
			var t := float(j)/steps
			var e := p+d*out*(1.0-pow(1.0-t,2.6))+Vector3.UP*(0.45*sin(minf(t*4.5,PI))*0.6-(p.y-bottom)*pow(t,1.5))
			var sway := 0.15+t*1.0
			var side := (e-last).cross(d).normalized()*0.006
			s.quad(last-side,last+side,e+side,e-side,d,Shaper.LEAF,Color("77743a"),PackedVector2Array(),sway)
			for k in 3:
				var o := last.lerp(e,k/3.0)
				var b := s.rnd(0,TAU)
				var way := Vector3(cos(b)*0.55,-1.0,sin(b)*0.55).normalized()
				var w := Vector3(-sin(b),0,cos(b))*0.018*wide
				var l := s.rnd(0.15,0.24)
				var n := (d*0.6+Vector3(cos(b),0.7,sin(b))).normalized()
				s.quad(o,o+way*l*0.45+w,o+way*l,o+way*l*0.45-w,n,Shaper.LEAF,s.vary(tint,0.12),PackedVector2Array(),sway)
			last = e

# ───────── 石头 ─────────
## 一块石头。flat 给了就把 +Z 那面削平，好刻字
static func rock(s: Shaper, o: Vector3, r: Vector3, c: Color, seed_id: int, sides := 11, rings := 7, flat := INF) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = seed_id
	noise.frequency = 0.9
	noise.fractal_octaves = 3
	var grid := []
	for j in rings+1:
		var row := PackedVector3Array()
		var b := float(j)/rings*PI-PI/2
		for i in sides:
			var a := float(i)/sides*TAU
			var n := Vector3(cos(b)*cos(a),sin(b),cos(b)*sin(a))
			var p := n*r*(1.0+0.42*noise.get_noise_3dv(n*1.3))
			p.z = minf(p.z,flat)
			row.append(p)
		grid.append(row)
	var at := func(i: int, j: int) -> Vector3: return grid[clampi(j,0,rings)][posmod(i,sides)]
	var normal := func(i: int, j: int) -> Vector3:
		var p: Vector3 = at.call(i,j)
		var n: Vector3 = (at.call(i+1,j)-at.call(i-1,j)).cross(at.call(i,j+1)-at.call(i,j-1))
		if n.length()<1e-5: return p.normalized()
		n = n.normalized()
		return n if n.dot(p)>0 else -n
	for j in rings:
		for i in sides:
			s.patch(o+at.call(i,j),o+at.call(i+1,j),o+at.call(i+1,j+1),o+at.call(i,j+1),normal.call(i,j),normal.call(i+1,j),normal.call(i+1,j+1),normal.call(i,j+1),c,Shaper.CONCRETE)

# ───────── 路 ─────────
## 把折线的拐角磨圆，再按 step 米切开。keep 里的点不磨（那儿有亭子）
static func smooth(points: Array, closed: bool, step: float, keep := []) -> PackedVector2Array:
	var raw := PackedVector2Array(points)
	var n := raw.size()-1 if closed else raw.size()
	var line := PackedVector2Array()
	for i in n:
		var p := raw[i]
		if (not closed and (i==0 or i==n-1)) or p in keep:
			line.append(p)
			continue
		var a := raw[posmod(i-1,n)]
		var b := raw[(i+1)%n]
		var cut := minf(11.0,minf(p.distance_to(a),p.distance_to(b))*0.35)
		var u := p+(a-p).normalized()*cut
		var w := p+(b-p).normalized()*cut
		for k in 9:
			var t := k/8.0
			line.append(u.lerp(p,t).lerp(p.lerp(w,t),t))
	if closed: line.append(line[0])
	var out := PackedVector2Array()
	for i in line.size()-1:
		var parts := maxi(1,ceili(line[i].distance_to(line[i+1])/step))
		for k in parts: out.append(line[i].lerp(line[i+1],float(k)/parts))
	out.append(line[-1])
	return out

## 每个点往左的方向，转弯处按斜接放长
static func sides_of(line: PackedVector2Array, closed: bool) -> PackedVector2Array:
	var r := PackedVector2Array()
	var n := line.size()
	for i in n:
		var a := line[i]-line[i-1] if i>0 else (line[0]-line[n-2] if closed else line[1]-line[0])
		var b := line[i+1]-line[i] if i<n-1 else (line[1]-line[0] if closed else a)
		var m := (a.normalized().orthogonal()+b.normalized().orthogonal()).normalized()
		r.append(m/maxf(0.6,m.dot(b.normalized().orthogonal())))
	return r

## 沿着线铺一条带子，从左 a 米到左 b 米。UV.x 是走了多远（从 12 起），UV.y 是横着的位置，着色器按它铺砖、画远处的灯
static func ribbon(s: Shaper, line: PackedVector2Array, side: PackedVector2Array, a: float, b: float, y: float, mat: int, c: Color, skip := Callable()) -> void:
	var d := 12.0
	for i in line.size()-1:
		var e := d+line[i].distance_to(line[i+1])
		if not skip.is_valid() or not skip.call(i,(a+b)*0.5):
			var p := line[i]+side[i]*a
			var q := line[i]+side[i]*b
			var u := line[i+1]+side[i+1]*b
			var v := line[i+1]+side[i+1]*a
			s.quad(Vector3(p.x,y,p.y),Vector3(q.x,y,q.y),Vector3(u.x,y,u.y),Vector3(v.x,y,v.y),Vector3.UP,mat,c,PackedVector2Array([Vector2(d,a),Vector2(d,b),Vector2(e,b),Vector2(e,a)]))
		d = e

## 路缘石：露在外面的三个面
static func kerb(s: Shaper, line: PackedVector2Array, side: PackedVector2Array, at: float, w: float, y: float, c: Color, skip: Callable) -> void:
	ribbon(s,line,side,at-w/2,at+w/2,y,Shaper.KERB,c,skip)
	var d := 12.0
	for i in line.size()-1:
		var e := d+line[i].distance_to(line[i+1])
		if not skip.call(i,at):
			for k: float in [-1.0,1.0]:
				var p := line[i]+side[i]*(at+k*w/2)
				var q := line[i+1]+side[i+1]*(at+k*w/2)
				var n := side[i].normalized()*k
				s.quad(Vector3(p.x,0,p.y),Vector3(q.x,0,q.y),Vector3(q.x,y,q.y),Vector3(p.x,y,p.y),Vector3(n.x,0,n.y),Shaper.KERB,c,PackedVector2Array([Vector2(d,0),Vector2(e,0),Vector2(e,y),Vector2(d,y)]))
		d = e

## 一段护栏：两头是柱子，上下横杆，中间斜拉。a、b 是地面上的两点
static func rail(s: Shaper, a: Vector3, b: Vector3, h := 1.08, tint := TIMBER) -> void:
	var l := a.distance_to(b)
	var d := (b-a)/l
	s.push(Transform3D(Basis(d,Vector3.UP,d.cross(Vector3.UP)),a))
	s.box(-0.06,-0.5,-0.06,0.06,h+0.08,0.06,Shaper.WOOD,tint)
	s.box(-0.075,h+0.08,-0.075,0.075,h+0.11,0.075,Shaper.PAINT,DARK)
	s.box(0,h-0.05,-0.045,l,h,0.045,Shaper.WOOD,tint)
	s.box(0,0.13,-0.025,l,0.19,0.025,Shaper.WOOD,tint)
	for k in 3: s.tube(Vector3(0.05,0.36+k*0.2,0),Vector3(l,0.36+k*0.2,0),0.008,0.008,5,Shaper.CHROME,Color("b9bec2"))
	s.col(0,0,-0.06,l,h,0.06)
	s.pop()

# ───────── 摩天轮（不转，立着看的） ─────────
static func wheel(s: Shaper) -> void:
	var hub := 14.2
	var r := 11.6
	s.solid_box(-7.2,0,-4.0,7.2,0.22,4.0,Shaper.CONCRETE,STONE)
	s.box(-7.0,0.22,-3.8,7.0,0.235,3.8,Shaper.SLAB,Color("a89b86"))
	for z: float in [-1.0,1.0]:
		for x: float in [-1.0,1.0]:
			s.tube(Vector3(x*5.6,0.2,z*2.7),Vector3(x*0.25,hub,z*1.7),0.24,0.16,12,Shaper.PAINT,IVORY)
			s.lathe(Vector3(x*5.6,0.2,z*2.7),[[0.55,0.0],[0.55,0.18],[0.3,0.3]],12,Shaper.CONCRETE,STONE)
			s.col(x*5.3-0.5,0,z*2.7-0.4,x*5.3+0.5,2.4,z*2.7+0.4)
			for q in [[0.18,0.36],[0.42,0.60]]:
				s.tube(Vector3(x*lerpf(5.6,0.25,q[0]),lerpf(0.2,hub,q[0]),z*lerpf(2.7,1.7,q[0])),Vector3(-x*lerpf(5.6,0.25,q[1]),lerpf(0.2,hub,q[1]),z*lerpf(2.7,1.7,q[1])),0.07,0.07,8,Shaper.PAINT,IVORY)
		for t: float in [0.18,0.42,0.68]:
			var x := lerpf(5.6,0.25,t)
			s.tube(Vector3(-x,lerpf(0.2,hub,t),z*lerpf(2.7,1.7,t)),Vector3(x,lerpf(0.2,hub,t),z*lerpf(2.7,1.7,t)),0.09,0.09,8,Shaper.PAINT,IVORY)
	s.tube(Vector3(0,hub,-2.1),Vector3(0,hub,2.1),0.34,0.34,18,Shaper.CHROME,Color("b7bcc0"),true)
	for z: float in [-0.85,0.85]:
		s.tube(Vector3(0,hub,z-0.12),Vector3(0,hub,z+0.12),1.0,1.0,24,Shaper.PAINT,Color("a8382c"),true)
		s.tube(Vector3(0,hub,z*1.16-0.04),Vector3(0,hub,z*1.16+0.04),0.62,0.62,20,Shaper.GLOW,Color("ffd27a"),true)
	var n := 48
	for i in n:
		var a := TAU*i/n
		var b := TAU*(i+1)/n
		var p := Vector3(cos(a),sin(a),0)
		var q := Vector3(cos(b),sin(b),0)
		var o := Vector3.UP*hub
		for z: float in [-0.85,0.85]:
			var k := Vector3.BACK*z
			s.tube(o+p*r+k,o+q*r+k,0.075,0.075,7,Shaper.PAINT,Color("a8382c"))
			s.tube(o+p*(r-1.0)+k,o+q*(r-1.0)+k,0.05,0.05,6,Shaper.PAINT,IVORY)
			s.tube(o+p*(r if i%2 else r-1.0)+k,o+q*(r-1.0 if i%2 else r)+k,0.03,0.03,5,Shaper.PAINT,IVORY)
			# 轮圈外侧的灯带，天黑才亮
			var m := k+Vector3.BACK*signf(z)*0.085
			var uv := PackedVector2Array([Vector2(2.4,1),Vector2(2.4,1),Vector2(2.4,1),Vector2(2.4,1)])
			s.quad(o+p*(r-0.06)+m,o+q*(r-0.06)+m,o+q*(r+0.06)+m,o+p*(r+0.06)+m,Vector3.BACK*signf(z),Shaper.GLOW,[Color("ff5a3c"),Color("ffc04a"),Color("4ab8ff")][(i/4)%3],uv)
		if i%3==0:
			s.tube(o+p*r-Vector3.BACK*0.85,o+p*r+Vector3.BACK*0.85,0.05,0.05,6,Shaper.PAINT,IVORY)
			for z: float in [-0.85,0.85]:
				s.tube(o+p*0.95+Vector3.BACK*z,o+p*(r-1.0)+Vector3.BACK*z,0.035,0.035,5,Shaper.CHROME,Color("c5c9cc"))
				var w := Vector3(-p.y,p.x,0)*0.035
				var m := Vector3.BACK*(z+signf(z)*0.045)
				var uv := PackedVector2Array([Vector2(0.5,1),Vector2(0.5,1),Vector2(1.7,1),Vector2(1.7,1)])
				s.quad(o+p*1.2+m-w,o+p*1.2+m+w,o+p*(r-1.1)+m+w,o+p*(r-1.1)+m-w,Vector3.BACK*signf(z),Shaper.GLOW,Color("ffe2a8"),uv)
	for i in 16:
		var a := TAU*i/16
		s.at(cos(a)*r,hub+sin(a)*r,0)
		_cabin(s,[Color("b23a2c"),Color("d9a13a"),Color("2f6f8f"),Color("e6e1d3")][i%4])
		s.pop()
	# 围栏，朝步道那面留口
	for q in [[-7,-3.8,-1.6,-3.8],[1.6,-3.8,7,-3.8],[7,-3.8,7,3.8],[7,3.8,-7,3.8],[-7,3.8,-7,-3.8]]:
		var a := Vector3(q[0],0.22,q[1])
		var b := Vector3(q[2],0.22,q[3])
		var parts := roundi(a.distance_to(b)/1.8)
		for k in parts: rail(s,a.lerp(b,float(k)/parts),a.lerp(b,float(k+1)/parts),1.05,IVORY)

## 座舱吊在原点下面：圆角舱身、一圈窗、伞形顶
static func _cabin(s: Shaper, c: Color) -> void:
	s.tube(Vector3(0,0,-0.85),Vector3(0,0,0.85),0.06,0.06,8,Shaper.CHROME,Color("b7bcc0"))
	for x: float in [-0.5,0.5]: s.tube(Vector3.ZERO,Vector3(x,-0.42,0),0.035,0.035,6,Shaper.PAINT,DARK)
	s.push(Transform3D(Basis.IDENTITY,Vector3(0,-2.15,0)))
	s.lathe(Vector3.ZERO,[[0.0,0.0],[0.50,0.02],[0.72,0.16],[0.76,0.70]],16,Shaper.GLOSS,c)
	s.lathe(Vector3.ZERO,[[0.77,0.70],[0.79,0.74],[0.77,0.78]],16,Shaper.CHROME,Color("c9cdd0"))
	for i in 8:
		var a := (i+0.5)*TAU/8
		s.tube(Vector3(cos(a)*0.75,0.76,sin(a)*0.75),Vector3(cos(a)*0.73,1.46,sin(a)*0.73),0.03,0.03,6,Shaper.PAINT,c.darkened(0.2))
		var b := a+TAU/8
		s.glass(Vector3(cos(a)*0.75,0.76,sin(a)*0.75),Vector3(cos(b)*0.75,0.76,sin(b)*0.75),Vector3(cos(b)*0.73,1.46,sin(b)*0.73),Vector3(cos(a)*0.73,1.46,sin(a)*0.73),Vector3(cos(a+PI/8),0,sin(a+PI/8)))
	s.lathe(Vector3.ZERO,[[0.62,1.44],[0.86,1.46],[0.86,1.51],[0.52,1.68],[0.0,1.78]],16,Shaper.GLOSS,c.lightened(0.12))
	s.lathe(Vector3.ZERO,[[0.0,0.32],[0.66,0.32]],12,Shaper.WOOD,TIMBER)
	s.pop()

# ───────── 滑梯 ─────────
static func slide(s: Shaper) -> void:
	s.tube(Vector3.UP*0.03,Vector3.UP*0.075,4.1,4.1,32,Shaper.TRACK,Color("41706c"),true)
	s.tube(Vector3.UP*0.03,Vector3.UP*0.08,2.2,2.2,28,Shaper.TRACK,Color("b0743a"),true)
	var yellow := Color("d69a2e")
	for x: float in [-1.75,-0.25]:
		for z: float in [-0.75,0.75]:
			s.tube(Vector3(x,0,z),Vector3(x,3.0,z),0.055,0.055,10,Shaper.PAINT,yellow)
			s.col(x-0.06,0,z-0.06,x+0.06,2.6,z+0.06)
			s.ell(Vector3(x,3.02,z),Vector3.ONE*0.075,10,6,Shaper.GLOSS,Color("b23a2c"))
	s.solid_box(-1.8,1.40,-0.8,-0.2,1.50,0.8,Shaper.PAINT,Color("a83c2c"))
	for z: float in [-0.75,0.75]:   # 平台两边的栏杆
		for y: float in [1.72,2.25]: s.tube(Vector3(-1.75,y,z),Vector3(-0.25,y,z),0.03,0.03,8,Shaper.PAINT,yellow)
		for i in 7: s.tube(Vector3(-1.6+i*0.2,1.72,z),Vector3(-1.6+i*0.2,2.25,z),0.014,0.014,6,Shaper.PAINT,Color("2f6f8f"))
	for k in 4:   # 四坡小顶
		s.at(-1,2.75,0,k*PI/2)
		var a := Vector3(-1.05,0,1.05)
		var b := Vector3(1.05,0,1.05)
		var c := Vector3(0,0.85,0)
		for v: Vector3 in [a,b,c]: s.v(v,Vector3(0,1.05,0.85).normalized(),Color("2f6f8f"),Shaper.GLOSS)
		for v: Vector3 in [a,b,c]: s.v(v-Vector3.UP*0.03,Vector3(0,-1.05,-0.85).normalized(),Color("7fa6b5"),Shaper.PAINT)
		s.quad(a-Vector3.UP*0.07,b-Vector3.UP*0.07,b,a,Vector3.BACK,Shaper.PAINT,Color("e8e3d6"))
		s.pop()
	for i in 5: s.solid_box(-2.0-i*0.28,1.12-i*0.28,-0.42,-1.7-i*0.28,1.18-i*0.28,0.42,Shaper.PAINT,Color("b9b7ae"))
	for z: float in [-0.46,0.46]:
		s.tube(Vector3(-1.72,1.42,z),Vector3(-3.1,0.05,z),0.04,0.04,8,Shaper.PAINT,yellow,true)
		s.path([Vector3(-1.75,2.25,z),Vector3(-2.2,1.9,z),Vector3(-3.25,0.85,z),Vector3(-3.25,0.05,z)],0.024,8,Shaper.PAINT,Color("2f6f8f"))
	# 滑道：先平后陡，到底再放平，两边卷起来
	var old := []
	for i in 15:
		var t := i/14.0
		var x := lerpf(-0.22,3.0,t)
		var y := 0.32+1.16*(1.0-smoothstep(0.02,0.95,t))
		var row := []
		for q in [[-0.46,0.30],[-0.42,0.05],[-0.30,0.0],[0.30,0.0],[0.42,0.05],[0.46,0.30]]: row.append(Vector3(x,y+q[1],q[0]))
		if i:
			for k in 5:
				var n: Vector3 = ((row[k]-old[k]) as Vector3).cross(old[k+1]-old[k]).normalized()
				if n.dot(Vector3(0,1,-(row[k].z+row[k+1].z)))<0: n = -n
				s.quad(old[k],old[k+1],row[k+1],row[k],n,Shaper.CHROME if k in [1,2,3] else Shaper.GLOSS,Color("c3c8ca") if k in [1,2,3] else Color("c8452f"))
				s.quad(old[k]-n*0.02,old[k+1]-n*0.02,row[k+1]-n*0.02,row[k]-n*0.02,-n,Shaper.GLOSS,Color("c8452f"))
			for k: int in [0,5]: s.tube(old[k],row[k],0.028,0.028,6,Shaper.GLOSS,Color("d69a2e"))
		old = row
	s.push(Transform3D(Basis(Vector3.BACK,-atan2(1.16,2.7)),Vector3(1.4,0.88,0)))
	s.col(-1.6,-0.05,-0.42,1.6,0.03,0.42)
	s.pop()
	for z: float in [-0.35,0.35]: s.tube(Vector3(2.7,0,z),Vector3(2.7,0.33,z),0.035,0.035,8,Shaper.PAINT,yellow)
