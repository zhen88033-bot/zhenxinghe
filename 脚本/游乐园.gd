extends Node3D
## 星河乐园：新华大街北面、和新华广场隔街相望的一整块地，彩电大楼后面。
## 坐标是园子自己的：x 往东顺着新华大街，z 往南，原点在地块当中。大门在东南角，西南角还有一个小门。
## 园子不关门，设施上午九点开、晚上十点停；坐上哪台都能随时按 E 下来，转视角、看风景由玩家自己来。
const Spot := preload("res://脚本/人生互动.gd")
const Ride := preload("res://脚本/游乐设施.gd")
const Rides := preload("res://脚本/游乐项目.gd")
const Trees := preload("res://脚本/树木.gd")
const Parts := preload("res://脚本/楼房细部.gd")
const Models := preload("res://脚本/街景造型.gd")
const Sound := preload("res://脚本/东院生气.gd")
const Plaza := preload("res://脚本/新华广场.gd")
const NAME := "星河乐园"
const TOP := 0.16
const OPEN := 9.0
const CLOSE := 22.0
const NEAR := 420.0      # 玩家离这么远以内，设施才动
## 广场自己的坐标 -> 园子坐标的原点摆在哪；彩电大楼也是这个斜度
const SITE := Transform3D(Basis(Vector3(0.996640,0,0.081908),Vector3.UP,Vector3(-0.081908,0,0.996640)),Vector3(17,0,-236.3))
## 地块的四角。原先这儿的写字楼和车场不再摆
const LOT := [Vector2(90.2,76),Vector2(-97.5,76),Vector2(-77,-88.6),Vector2(93,-67.4)]
const FENCE := [Vector2(89.2,74),Vector2(91.9,-66.6),Vector2(-76.2,-87.6),Vector2(-96.4,74)]
const GATES := [Vector2(64,74),Vector2(-84,74)]
const HALF := [11.0,6.0]
## 草坪；没铺草的地方都是石板路
const LAWNS := [
	[Vector2(-89,27),Vector2(3,27),Vector2(3,-74),Vector2(-73.5,-83.5)],
	[Vector2(-76,34.5),Vector2(-54,34.5),Vector2(-54,46.5),Vector2(-76,46.5)],
	[Vector2(-9,36.5),Vector2(38,36.5),Vector2(38,46.5),Vector2(-9,46.5)],
	[Vector2(7,-73.5),Vector2(88,-63.5),Vector2(88,-54),Vector2(7,-54)],
	[Vector2(7,-50),Vector2(30,-50),Vector2(26,-26),Vector2(7,-26)],
	[Vector2(41,24),Vector2(50.5,24),Vector2(50.5,68),Vector2(41,68)],
	[Vector2(80,24),Vector2(88,24),Vector2(87.4,69),Vector2(80,69)],
	[Vector2(85.6,-50),Vector2(89.6,-50),Vector2(88.4,20),Vector2(85.6,20)]]
## 游客走的路口，和路口之间怎么通
const WALKS := [Vector2(64,78),Vector2(64,62),Vector2(64,40),Vector2(64,25),Vector2(49,12),Vector2(62,-5),Vector2(76,8),Vector2(50,-28),Vector2(67,-27),
	Vector2(40,4),Vector2(20,3.5),Vector2(6,5),Vector2(6,27),Vector2(-8,31.5),Vector2(-30,31.5),Vector2(-52,31),Vector2(-83,31),Vector2(-84,56),Vector2(-84,78),
	Vector2(-29,14),Vector2(-37,-12),Vector2(-31,-32),Vector2(-16,-42),Vector2(-13,-22),Vector2(-19,-2)]
const LINKS := [[1],[0,2],[1,3],[2,4,6],[3,5,9],[4,6,7,8],[3,5,8],[5,8],[5,6,7],[4,10],[9,11],[10,12],[11,13],[12,14],[13,15,19],[14,16],[15,17],[16,18],[17],
	[14,20,24],[19,21],[20,22],[21,23],[22,24],[23,19]]
## 轻快的圆舞曲，自己编的。[半音, 几拍]，半音从中央 C 数
const TUNE := [[7,1],[12,1],[16,1],[19,2],[16,1],[17,1],[14,1],[17,1],[21,2],[17,1],[19,1],[16,1],[12,1],[16,2],[12,1],[14,1],[12,1],[11,1],[7,3],
	[7,1],[12,1],[16,1],[19,2],[24,1],[21,1],[17,1],[21,1],[24,2],[21,1],[19,1],[16,1],[14,1],[11,1],[14,1],[17,1],[12,3],[12,3]]
const BASS := [0,0,5,5,0,0,7,7,0,0,5,5,7,7,0,0]

var travel: Travel
var player: Player
var rides: Array[Node3D] = []
var ride: Node3D          # 玩家坐着的那台
var coaster: Node3D
var toss := preload("res://脚本/套圈摊.gd").new()
const Deck := preload("res://脚本/星河云台.gd")
var deck := Deck.new()
var crowd := preload("res://脚本/游园人.gd").new()
var open := false
var fare := 0             # 这一趟付了多少，没开就下来的退
var _seat := -1
var _rel := Vector2.ZERO  # 相对座位朝哪边看：左右、俯仰
var _sent := Vector2.ZERO
var _asked := false
var _settle := 0.0
var _since := 0.0
var _where := Vector3.INF
var _slide := []          # 顺着检修梯下来：[从哪, 到哪, 走了几成]
var _lamps: Array[Light3D] = []
var _clock := 0.0
var _awake := false
var _notes: AudioStreamPlayer3D
var _roar: AudioStreamPlayer3D
var _bump: AudioStreamPlayer3D
var _yell: AudioStreamPlayer3D
var _loud := {}
var _beat := 0.0
var _step := 0
var _ends := 0.0

func _init() -> void:
	name = NAME

## 园门在市区坐标的哪儿，步道上的长椅、花箱让开它
func doors() -> Array:
	return GATES.map(func(g: Vector2) -> Vector2:
		var p := transform*Vector3(g.x,0,g.y)
		return Vector2(p.x,p.z))

func build() -> void:
	add_child(toss)
	add_child(crowd)
	for q in [[Rides.Wheel,Vector3(50,0,-42),0.0],[Rides.Carousel,Vector3(62,0,10),0.0],[Rides.Ship,Vector3(18,0,-14),0.0],[Rides.Tower,Vector3(77,0,-14),0.0],
			[preload("res://脚本/碰碰车.gd"),Vector3(22,0,23.6),0.0],[preload("res://脚本/过山车.gd"),Vector3.ZERO,0.0]]:
		var r: Node3D = q[0].new()
		r.park = self
		r.name = r.title
		add_child(r)
		r.position = q[1]
		r.rotation.y = q[2]
		rides.append(r)
		r.build()
	coaster = rides[-1]
	toss.park = self
	toss.position = Vector3(53.6,0,48)
	toss.rotation.y = PI/2
	toss.build()
	crowd.park = self
	crowd.build()
	for i in rides.size(): crowd.fill(rides[i],[0.3,0.35,0.55,0.45,0.0,0.6][i],i in [2,3,5])
	for i in [1,2,4,5,7,8]: _drive(rides[4],i)
	_ground()
	_fence()
	_gate()
	_green()
	_stalls()
	_lights()
	add_child(deck)
	deck.park = self
	deck.build()
	_zone()
	_audio()
	crowd.appear(false)

func _drive(r: Node3D, i: int) -> void:
	var mi := MeshInstance3D.new()
	crowd.seated(mi,i,false)
	mi.visibility_range_end = 110
	r.seats[i].holder.add_child(mi)
	mi.transform = r.seats[i].at
	r.seats[i].guest = mi
	r.seats[i].spot.collision_layer = 0

func link(world: Travel) -> void:
	travel = world
	player = world.player
	player.life.restored.connect(_drop)
	player.life.restored.connect(deck.visitors.clear_visit)

# ───────── 地面、围栏、大门 ─────────
## p 在不在路上（柱子、树不能挡）。grow 往外多算几米
func on_path(p: Vector2, grow := 0.0) -> bool:
	if Deck.approach(p,grow): return true
	for i in LINKS.size():
		for j: int in LINKS[i]:
			if j>i and Geometry2D.get_closest_point_to_segment(p,WALKS[i],WALKS[j]).distance_to(p)<1.9+grow: return true
	return false

func _ground() -> void:
	var s := Shaper.quick()
	var body := StaticBody3D.new()
	body.name = "铺地"
	add_child(body)
	# 彩电大楼占着南边正中，铺地绕开它
	for poly in [[Vector2(90,76.4),Vector2(38.6,76.4),Vector2(38.6,47.4),Vector2(90.6,47.4)],[Vector2(-70.8,76.4),Vector2(-97.2,76.4),Vector2(-93.6,47.4),Vector2(-70.8,47.4)],
			[Vector2(90.6,47.4),Vector2(-93.6,47.4),Vector2(-76.8,-88.3),Vector2(92.8,-67.2)]]:
		var part := PackedVector2Array(poly)
		for i in Geometry2D.triangulate_polygon(part): s.v(Vector3(part[i].x,TOP,part[i].y),Vector3.UP,Color("b9a58c"),Shaper.SLAB)
		for i in part.size():
			var a := part[i]
			var b := part[(i+1)%part.size()]
			s.quad(Vector3(a.x,0,a.y),Vector3(b.x,0,b.y),Vector3(b.x,TOP,b.y),Vector3(a.x,TOP,a.y),Vector3(b.y-a.y,0,a.x-b.x).normalized(),Shaper.KERB,Ride.CREAM)
		var points := PackedVector3Array()
		for p in part:
			points.append(Vector3(p.x,TOP,p.y))
			points.append(Vector3(p.x,-0.3,p.y))
		var cs := CollisionShape3D.new()
		var shape := ConvexPolygonShape3D.new()
		shape.points = points
		cs.shape = shape
		body.add_child(cs)
	for q in LAWNS:
		var poly := PackedVector2Array(q)
		for i in Geometry2D.triangulate_polygon(poly): s.v(Vector3(poly[i].x,TOP+0.04,poly[i].y),Vector3.UP,Color("5f7f42"),Shaper.LAWN)
		for i in poly.size():
			var a := poly[i]
			var b := poly[(i+1)%poly.size()]
			s.at((a.x+b.x)/2,TOP,(a.y+b.y)/2,-(b-a).angle())
			s.box(-a.distance_to(b)/2,0,-0.09,a.distance_to(b)/2,0.09,0.09,Shaper.KERB,Ride.CREAM)
			s.pop()
	# 大门进来的主路：红白两色的扇面砖，一直铺到木马跟前
	for i in 24:
		var z := 72.0-i*2
		s.box(61.0,TOP,z-1.9,67.0,TOP+0.006,z,Shaper.SLAB,Color("b9563f") if i%2 else Color("dfb56a"))
	for i in 40:
		var a := i*TAU/40
		var b := (i+1)*TAU/40
		var o := Vector3(62,TOP+0.008,10)
		var u := Vector3(cos(a),0,sin(a))
		var w := Vector3(cos(b),0,sin(b))
		s.quad(o+u*7.6,o+w*7.6,o+w*11.0,o+u*11.0,Vector3.UP,Shaper.SLAB,Color("b9563f") if i%2 else Color("dfb56a"))
	# 花园里的小路，从过山车底下绕一圈
	for i in LINKS.size():
		for j: int in LINKS[i]:
			if j<i or i<14 or j<19: continue
			var a: Vector2 = WALKS[i]
			var b: Vector2 = WALKS[j]
			if i==14: a = Vector2(-29.7,27)
			var n := (b-a).orthogonal().normalized()*1.25
			s.quad(Vector3(a.x-n.x,TOP+0.055,a.y-n.y),Vector3(a.x+n.x,TOP+0.055,a.y+n.y),Vector3(b.x+n.x,TOP+0.055,b.y+n.y),Vector3(b.x-n.x,TOP+0.055,b.y-n.y),Vector3.UP,Shaper.SLAB,Color("d8c8ab"))
			s.lathe(Vector3(b.x,TOP+0.005,b.y),[[1.25,0.045],[0,0.052]],16,Shaper.SLAB,Color("d8c8ab"))
	var mi := s.build("地面")
	add_child(mi)

func _fence() -> void:
	var s := Shaper.quick()
	var runs := []
	for i in 3: runs.append([FENCE[i],FENCE[i+1]])
	for q in [[89.2,GATES[0].x+HALF[0]],[GATES[0].x-HALF[0],38.6],[-70.8,GATES[1].x+HALF[1]],[GATES[1].x-HALF[1],-96.4]]: runs.append([Vector2(q[0],74),Vector2(q[1],74)])
	# 大楼后墙两头
	runs.append([Vector2(38.4,74),Vector2(38.4,48)])
	runs.append([Vector2(-70.6,48),Vector2(-70.6,74)])
	for q in runs:
		var a: Vector2 = q[0]
		var b: Vector2 = q[1]
		var long := a.distance_to(b)
		s.at((a.x+b.x)/2,TOP,(a.y+b.y)/2,-(b-a).angle())
		s.solid_box(-long/2,-TOP,-0.16,long/2,0.42,0.16,Shaper.CONCRETE,Ride.CREAM)
		s.col(-long/2,0.4,-0.05,long/2,2.3,0.05)
		for y: float in [0.62,1.95]: s.box(-long/2,y,-0.03,long/2,y+0.05,0.03,Shaper.PAINT,Ride.TEAL)
		var n := maxi(1,roundi(long/3.2))
		for k in n+1:
			var x := -long/2+long*k/n
			s.box(x-0.09,0.4,-0.09,x+0.09,2.25,0.09,Shaper.PAINT,Ride.TEAL)
			s.ell(Vector3(x,2.36,0),Vector3.ONE*0.13,8,6,Shaper.PAINT,Ride.GOLD)
			if k==n: break
			for m in range(1,8): s.box(x+long/n*m/8-0.015,0.42,-0.015,x+long/n*m/8+0.015,2.1,0.015,Shaper.PAINT,Ride.TEAL)
		s.pop()
	add_child(s.build("围栏"))

func _gate() -> void:
	var s := Shaper.quick()
	var g: Vector2 = GATES[0]
	s.at(g.x,TOP,g.y)
	for side: float in [-1.0,1.0]:
		# 两座尖顶塔，中间一道拱
		var x := side*9.2
		s.lathe(Vector3(x,0,0),[[1.75,0],[1.75,0.6],[1.55,0.7],[1.55,7.2],[1.85,7.4],[1.85,7.9]],20,Shaper.PAINT,Ride.CREAM)
		for k in 5: s.lathe(Vector3(x,1.3+k*1.25,0),[[1.565,0],[1.565,0.42]],20,Shaper.PAINT,Ride.PINK if k%2 else Ride.TEAL)
		s.lathe(Vector3(x,7.9,0),[[2.15,0],[1.2,2.2],[0.05,5.2]],20,Shaper.PAINT,Ride.RED if side<0 else Ride.BLUE)
		s.tube(Vector3(x,13,0),Vector3(x,14.6,0),0.05,0.03,6,Shaper.METAL,Ride.GOLD)
		s.quad(Vector3(x,14.5,0),Vector3(x,13.7,0),Vector3(x+1.3,14.1,0),Vector3(x+1.3,14.1,0),Vector3.BACK,Shaper.CLOTH,Ride.GOLD)
		s.col(x-1.5,0,-1.5,x+1.5,8,1.5)
		# 售票亭
		s.solid_box(side*6.3-0.95,0,-1.0,side*6.3+0.95,1.0,1.0,Shaper.PAINT,Ride.TEAL)
		s.box(side*6.3-0.95,1.0,-1.0,side*6.3+0.95,2.5,-0.9,Shaper.PAINT,Ride.CREAM)
		s.glass(Vector3(side*6.3-0.95,1.0,0.95),Vector3(side*6.3+0.95,1.0,0.95),Vector3(side*6.3+0.95,2.4,0.95),Vector3(side*6.3-0.95,2.4,0.95),Vector3.BACK)
		for q in [-0.95,0.95]: s.box(side*6.3+q-0.05,1.0,-1.0,side*6.3+q+0.05,2.5,1.0,Shaper.PAINT,Ride.CREAM)
		s.lathe(Vector3(side*6.3,2.5,0),[[1.6,0],[1.45,0.14],[0.1,1.0]],4,Shaper.PAINT,Ride.RED)
	var lamps := []
	for i in 24:
		var a := PI*i/24
		var b := PI*(i+1)/24
		var p := Vector3(-cos(a)*7.9,5.4+sin(a)*3.4,0)
		var q := Vector3(-cos(b)*7.9,5.4+sin(b)*3.4,0)
		Ride.beam(s,p,q,0.7,0.8,Shaper.PAINT,Ride.CREAM if i%2 else Ride.PINK)
		for z: float in [-0.42,0.42]:
			lamps.append(p+Vector3(0,0.3,z))
			lamps.append(p.lerp(q,0.5)+Vector3(0,-0.3,z))
	s.box(-6.2,6.7,-0.3,6.2,8.4,0.3,Shaper.PAINT,Color("b8324a"))
	s.box(-6.35,6.6,-0.34,6.35,6.75,0.34,Shaper.PAINT,Ride.GOLD)
	s.box(-6.35,8.35,-0.34,6.35,8.5,0.34,Shaper.PAINT,Ride.GOLD)
	s.pop()
	# 西南角的小门
	var w: Vector2 = GATES[1]
	s.at(w.x,TOP,w.y)
	for x: float in [-6.0,6.0]:
		s.solid_box(x-0.35,0,-0.35,x+0.35,4.6,0.35,Shaper.PAINT,Ride.CREAM)
		s.lathe(Vector3(x,4.6,0),[[0.6,0],[0.05,1.3]],12,Shaper.PAINT,Ride.RED)
	s.box(-6.0,4.0,-0.16,6.0,5.0,0.16,Shaper.PAINT,Ride.TEAL)
	s.pop()
	add_child(s.build("园门"))
	var root := Node3D.new()
	add_child(root)
	root.position = Vector3(g.x,TOP,g.y)
	rides[0].bulbs(root,lamps,0.2,["ffd76a","ff7fb0","ffffff"],0.083,1.0,1500)
	for back in 2:
		var title := Parts.letters("星 河 乐 园",1.5,Color("fff0b0"),900)
		add_child(title)
		title.position = Vector3(g.x,TOP+7.55,g.y+(0.42 if back==0 else -0.42))
		title.rotation.y = PI*back
		var small := Parts.letters("星 河 乐 园",0.72,Color("fff0b0"),300)
		add_child(small)
		small.position = Vector3(w.x,TOP+4.5,w.y+(0.26 if back==0 else -0.26))
		small.rotation.y = PI*back

# ───────── 树、花坛、长椅 ─────────
func _green() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 61
	var placed: Array[Vector2] = []
	for k in LAWNS.size():
		var poly := PackedVector2Array(LAWNS[k])
		var box := Rect2(poly[0],Vector2.ZERO)
		for p in poly: box = box.expand(p)
		for i in int(box.get_area()/(105 if k==0 else 75)):
			var p := box.position+Vector2(rng.randf(),rng.randf())*box.size
			if not Geometry2D.is_point_in_polygon(p,poly) or on_path(p,1.2) or placed.any(func(o: Vector2) -> bool: return o.distance_to(p)<5.5): continue
			if Rect2(-69,-57,62,50).has_point(p): continue
			if coaster.clear_of(p)<3.8 or p.distance_to(Vector2(50,-42))<13 or p.distance_to(Vector2(50,48))<6.5: continue
			placed.append(p)
			Trees.plant(self,Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*rng.randf_range(0.5,0.75)),Vector3(p.x,TOP,p.y)),900)
	var colors := ["d8323c","f2c53a","e07fb8","f28a3c","8a5fc0"]
	var beds := [Vector2(-44,-20),Vector2(-22,-26),Vector2(-46,8),Vector2(-9,-30),Vector2(-24,-52),Vector2(-52,-44),Vector2(-60,-20),Vector2(16,-38),Vector2(45.5,32),Vector2(45.5,42),Vector2(84,34),Vector2(84,52),Vector2(-64,38),Vector2(22,41)]
	for i in beds.size():
		var o: Vector2 = beds[i]
		if on_path(o,2.6): continue
		var f := Shaper.quick(300+i)
		f.ell(Vector3(o.x,TOP,o.y),Vector3(2.7,0.26,1.9),18,6,Shaper.SOIL,Color("5d4634"))
		for k in 90:
			var a := f.rf()*TAU
			var r := sqrt(f.rf())
			var p := Vector3(o.x+cos(a)*r*2.5,TOP+0.14+0.2*sqrt(1-r*r),o.y+sin(a)*r*1.7)
			f.ell(p,Vector3.ONE*f.rnd(0.1,0.16),5,3,Shaper.LEAF,Color("4f7434"))
			f.ell(p+Vector3.UP*0.11,Vector3(0.1,0.055,0.1),6,3,Shaper.CLOTH,f.vary(Color(colors[(i+int(r*2.99))%5]),0.12))
		var mi := f.build("花坛")
		mi.visibility_range_end = 150
		add_child(mi)
	_dress(rng)
	var s := Shaper.quick()
	for q in [[56.4,36,PI/2],[56.4,60,PI/2],[71.6,30,-PI/2],[71.6,60,-PI/2],[45,1,0],[33,-3.4,0],[-20,33.8,PI],[-40,33.8,PI],[69,-33,PI],[-33,-21,-1.2],[-11,-32,1.5],[-41,-2,1.7]]:
		_bench(s,Vector3(q[0],TOP,q[1]),q[2])
	add_child(s.build("长椅"))

# 石板路上的圆树池、主路上头拉着的彩旗、一捆气球
func _dress(rng: RandomNumberGenerator) -> void:
	var s := Shaper.quick()
	for p in [Vector2(39,12),Vector2(39,-8),Vector2(52,-13),Vector2(68,-37),Vector2(83,3),Vector2(80,-32),Vector2(46,26),Vector2(76,17),Vector2(35,-20),Vector2(-62,31.5),Vector2(-10,33.2),Vector2(43,71),Vector2(84,71.5)]:
		if on_path(p,0.4): continue
		s.lathe(Vector3(p.x,TOP,p.y),[[1.35,0],[1.35,0.46],[1.12,0.46],[1.12,0.36],[0,0.4]],24,Shaper.CONCRETE,Ride.CREAM)
		s.lathe(Vector3(p.x,TOP,p.y),[[1.1,0.41],[0,0.44]],20,Shaper.SOIL,Color("5d4634"))
		s.lathe(Vector3(p.x,TOP,p.y),[[1.365,0.16],[1.365,0.3]],24,Shaper.PAINT,Ride.PINK)
		s.col(p.x-1.15,0,p.y-1.15,p.x+1.15,TOP+0.46,p.y+1.15)
		for k in 34:
			var a := s.rf()*TAU
			var r := s.rnd(0.5,1.0)
			var o := Vector3(p.x+cos(a)*r,TOP+0.5,p.y+sin(a)*r)
			s.ell(o,Vector3.ONE*0.12,5,3,Shaper.LEAF,Color("4f7434"))
			s.ell(o+Vector3.UP*0.12,Vector3(0.09,0.055,0.09),6,3,Shaper.CLOTH,Color(Ride.CANDY[k%7]))
		Trees.plant(self,Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*rng.randf_range(0.5,0.62)),Vector3(p.x,TOP+0.4,p.y)),900)
	for z: float in [66,57,48,39,30]:
		for k in 26:
			var a := Vector3(lerpf(57.5,70.5,k/26.0),0,z)
			var b := Vector3(lerpf(57.5,70.5,(k+1)/26.0),0,z)
			a.y = TOP+6.2-1.1*sin(PI*k/26.0)
			b.y = TOP+6.2-1.1*sin(PI*(k+1)/26.0)
			s.tube(a,b,0.012,0.012,4,Shaper.PLAIN,Ride.DARK)
			var tip := (a+b)/2+Vector3.DOWN*0.42
			s.quad(a,b,tip,tip,Vector3.BACK,Shaper.CLOTH,Color(Ride.CANDY[k%7]))
		for x: float in [57.5,70.5]:
			s.tube(Vector3(x,TOP,z),Vector3(x,TOP+6.3,z),0.06,0.045,8,Shaper.PAINT,Ride.CREAM)
			s.col(x-0.08,0,z-0.08,x+0.08,6,z+0.08)
	var o := Vector3(71.6,TOP,33)
	for k in 16:
		var a := k*2.4
		var r := 0.2+0.13*sqrt(float(k))
		var top := o+Vector3(cos(a)*r*1.4,2.7+0.32*(k%4)+0.06*k,sin(a)*r*1.4)
		s.ell(top,Vector3(0.2,0.25,0.2),10,7,Shaper.GLOSS,Color(Ride.CANDY[k%7]))
		s.tube(o+Vector3.UP*1.0,top-Vector3.UP*0.25,0.004,0.004,3,Shaper.PLAIN,Color.WHITE)
	s.lathe(o,[[0.3,0],[0.3,0.12],[0.06,0.2],[0.05,1.05]],12,Shaper.PAINT,Ride.RED)
	s.col(o.x-0.3,0,o.z-0.3,o.x+0.3,1.1,o.z+0.3)
	add_child(s.build("树池彩旗"))

# yaw 是坐下时脸朝 +Z 转过多少
func _bench(s: Shaper, o: Vector3, yaw: float) -> void:
	s.at(o.x,o.y,o.z,yaw)
	for x: float in [-0.85,0.85]: s.box(x-0.06,0,-0.22,x+0.06,0.42,0.22,Shaper.PAINT,Ride.RED)
	for k in 4: s.box(-1.05,0.42,-0.24+k*0.125,1.05,0.46,-0.14+k*0.125,Shaper.PLANK,Color("c98f56"))
	for k in 3: s.box(-1.05,0.56+k*0.13,-0.31,1.05,0.65+k*0.13,-0.27,Shaper.PLANK,Color("c98f56"))
	for x: float in [-0.85,0.85]: s.box(x-0.04,0.42,-0.31,x+0.04,0.92,-0.26,Shaper.PAINT,Ride.RED)
	s.col(-1.05,0,-0.31,1.05,0.46,0.25)
	s.pop()
	var plaza: Node3D = get_parent().get_node("星华广场实景")
	var spot := Spot.make(self,o,Vector3(2.0,0.95,0.7),"坐下歇会儿",func() -> void:
		if o.y==Deck.Y and deck.visitors.benches.has(Deck.BENCHES.find(o.x)):
			travel.notice.emit("这张长椅有人了")
			return
		var at := transform*(o+Vector3.UP*0.46)
		plaza.sit(plaza.transform.affine_inverse()*at,rotation.y-plaza.rotation.y+yaw+PI))
	spot.rotation.y = yaw

# ───────── 小吃摊 ─────────
func _stalls() -> void:
	for q in [["棉花糖",6,Color("d86a94"),Vector3(75.4,TOP,40),-PI/2,[10,0,10]],["烤肠奶茶",9,Color("b8582c"),Vector3(75.4,TOP,50),-PI/2,[24,22,5]],["冰糖葫芦",5,Color("a62f33"),Vector3(-6.4,TOP,34.4),PI,[8,0,8]]]:
		var stall := Models.stall(q[0],q[2])
		add_child(stall)
		stall.position = q[3]
		stall.rotation.y = q[4]
		Spot.make(stall,Vector3(0,0.75,0.55),Vector3(2.6,0.8,0.9),"%s ¥%d"%[q[0],q[1]],_eat.bind(q[0],q[1],q[5]))

func _eat(title: String, price: int, gain: Array) -> void:
	if not open:
		travel.notice.emit("摊主收摊了，明天上午九点再来")
		return
	var why := pay(price,title)
	if why=="":
		if player.life.data.enabled:
			for i in 3: player.life.change([1,2,5][i],gain[i])
		why = "%s到手，边走边吃"%title
	travel.notice.emit(why)

# ───────── 灯、地名、声音 ─────────
func _lights() -> void:
	var s := Shaper.quick()
	var globes := []
	for p in [Vector2(56.4,63),Vector2(71.6,63),Vector2(56.4,54),Vector2(71.6,45),Vector2(56.4,33),Vector2(71.6,26),Vector2(47,19),Vector2(76.5,19),Vector2(47,-6),Vector2(35,8),Vector2(14,7.6),
			Vector2(3.8,14),Vector2(9,30),Vector2(-14,28),Vector2(-34,28),Vector2(-52,34),Vector2(-70,28.6),Vector2(-80,44),Vector2(-88,60),Vector2(62,-24),Vector2(38,-30),Vector2(-25,2),Vector2(-41,-14),Vector2(-27,-38),Vector2(-10,-26)]:
		var o := Vector3(p.x,TOP,p.y)
		s.lathe(o,[[0.26,0],[0.24,0.35],[0.1,0.5],[0.06,3.6]],10,Shaper.PAINT,Ride.TEAL)
		s.col(p.x-0.15,0,p.y-0.15,p.x+0.15,3.6,p.y+0.15)
		for x: float in [-0.42,0.42]:
			s.path([o+Vector3(0,3.3,0),o+Vector3(x*0.7,3.55,0),o+Vector3(x,3.42,0)],0.03,6,Shaper.PAINT,Ride.TEAL)
			globes.append(o+Vector3(x,3.22,0))
		globes.append(o+Vector3(0,3.82,0))
		var l := OmniLight3D.new()
		l.position = o+Vector3.UP*3.7
		l.omni_range = 13
		l.light_energy = 2.0
		l.light_color = Color("ffd9a0")
		l.distance_fade_enabled = true
		l.distance_fade_begin = 90
		l.distance_fade_length = 25
		add_child(l)
		l.hide()
		_lamps.append(l)
	add_child(s.build("园灯"))
	rides[0].bulbs(self,globes,0.36,["ffe9b8"],0.0,0.0,500)
	for q in [[rides[1],Vector3(0,5.0,0),17.0,3.0,"ffd58a"],[rides[4],Vector3(0,4.0,0),16.0,2.6,"cfe4ff"],[rides[5],Vector3(-30,5.6,40),17.0,2.2,"ffe0ac"],[rides[0],Vector3(0,5.0,6),15.0,2.0,"ffc8dc"],[rides[2],Vector3(0,3.6,7),15.0,2.0,"ffd0a0"],[rides[3],Vector3(0,4,5),14.0,2.0,"ffb0a0"]]:
		var l := OmniLight3D.new()
		l.position = q[1]
		l.omni_range = q[2]
		l.light_energy = q[3]
		l.light_color = Color(q[4])
		l.distance_fade_enabled = true
		l.distance_fade_begin = 150
		l.distance_fade_length = 40
		q[0].add_child(l)
		l.hide()
		_lamps.append(l)

func _zone() -> void:
	var a := Area3D.new()
	a.name = NAME
	a.add_to_group("地名",true)
	a.collision_layer = 0
	a.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(168,60,136)
	cs.shape = box
	a.add_child(cs)
	add_child(a)
	a.position = Vector3(4,28,2)

func _speaker(stream: AudioStream, unit: float, reach: float, db: float, voices := 1) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.unit_size = unit
	p.max_distance = reach
	p.volume_db = db
	p.max_polyphony = voices
	add_child(p)
	return p

func _audio() -> void:
	var rate := 16000
	var out := PackedFloat32Array()
	for i in int(0.9*rate):   # 八音盒的一个音
		var t := float(i)/rate
		var f := TAU*523.25*t
		out.append((sin(f)+0.45*sin(f*2.0)*exp(-t*6)+0.22*sin(f*4.02)*exp(-t*14))*exp(-t*4.2)*minf(1,t*300))
	_notes = _speaker(Sound._pack(out,rate),9,120,-9,8)
	_notes.position = Vector3(62,5,10)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	out = PackedFloat32Array()
	var low := 0.0
	for i in 2*rate:   # 轮子碾轨：低沉的一片，夹着接缝的咔嗒
		low = lerpf(low,rng.randf_range(-1,1),0.09)
		out.append(low*2.4+(rng.randf_range(-0.5,0.5) if i%2000<90 else 0.0))
	_roar = _speaker(Sound._pack(out,rate,true),8,160,-60)
	out = PackedFloat32Array()
	for i in int(0.22*rate):
		var t := float(i)/rate
		out.append((sin(TAU*(120-190*t)*t)+rng.randf_range(-0.35,0.35)*exp(-t*50))*exp(-t*19))
	_bump = _speaker(Sound._pack(out,rate),5,60,-4,4)
	out = PackedFloat32Array()
	var ph := [0.0,0.0,0.0,0.0]
	for i in int(1.7*rate):   # 一车人一起喊
		var t := float(i)/rate
		var v := 0.0
		for k in 4:
			ph[k] += TAU*(620.0+k*137+190*sin(PI*minf(1,t/1.5))+14*sin(t*(31+k*5)))/rate
			v += sin(ph[k])+0.4*sin(ph[k]*2)+0.2*sin(ph[k]*3)
		out.append((v+rng.randf_range(-0.6,0.6))*sin(PI*t/1.7)**2)
	_yell = _speaker(Sound._pack(out,rate),7,140,-13,2)

func _music(dt: float) -> void:
	var c: Node3D = rides[1]
	if not c.running: return
	_beat += dt*2.9*clampf(c.power,0.4,1)
	if _beat<_ends: return
	var note: Array = TUNE[_step%TUNE.size()]
	_play(note[0])
	var bar := floori(_ends/3)
	if fposmod(_ends,3)<0.01: _play(BASS[bar%BASS.size()]-12)
	_ends += note[1]
	_step += 1

func _play(half: int) -> void:
	_notes.pitch_scale = pow(2,half/12.0)*0.75
	_notes.play()

## 哪台在响：离玩家最响的那台出声
func roar(r: Node3D, k: float) -> void: _loud[r] = k

func scream(r: Node3D) -> void:
	if not open or not _awake: return
	_yell.global_position = r.cars[1].global_position if r==coaster else r.ring.global_position
	_yell.pitch_scale = randf_range(0.92,1.1)
	_yell.play()

func thump(at: Vector3, hard: float) -> void:
	_bump.global_position = at
	_bump.pitch_scale = randf_range(0.85,1.15)
	_bump.volume_db = -14+minf(hard,4)*3
	_bump.play()

func ding(at: Vector3) -> void:
	_notes.global_position = at
	_play(19)
	_notes.position = Vector3(62,5,10)

func _rumble() -> void:
	var best := 0.0
	for r in _loud:
		var at: Vector3 = r.cars[1].global_position if r==coaster else r.global_position+Vector3.UP*4
		var k: float = _loud[r]*(3.0 if r==ride else 20.0/maxf(20.0,at.distance_to(player.global_position)))
		if k>best:
			best = k
			_roar.global_position = at
			_roar.pitch_scale = 0.55+_loud[r]*0.75
			_roar.volume_db = lerpf(-34,-3,clampf(_loud[r],0,1))
	_loud.clear()
	if best>0.02 and not _roar.playing: _roar.play()
	elif best<=0.02 and _roar.playing: _roar.stop()

# ───────── 买票、上去、下来 ─────────
## 付钱；付不了就说为什么。没开生存玩法的不收钱
func pay(cost: int, _what: String) -> String:
	var d := player.life.data
	if not d.enabled: return ""
	if d.cash<cost: return "现金不够，还差 ¥%d"%(cost-d.cash)
	d.cash -= cost
	return ""

func _tall() -> float: return player._cam_y+0.1

func runs(r: Node3D) -> bool: return open and not (r.dry and travel.day_night.climate.y>0.45)

func _why(r: Node3D, i: int) -> String:
	if not open: return "上午 9 点开始，晚上 10 点停"
	if not runs(r): return "下雨停开，雨住了再来"
	if player.baby or player.life.data.has("story") and _tall()<0.9: return "还太小，等长大些再来"
	if _tall()<r.least: return "身高不到 %.1f 米，不能坐"%r.least
	return r.refuse(i)

## 准星对着座位时的提示
func offer(r: Node3D, i: int) -> String:
	var why := _why(r,i)
	return "%s　%s"%[r.title,why] if why!="" else "坐%s"%r.title+(" ¥%d"%r.price if player.life.data.enabled else "")

func board(r: Node3D, i: int) -> void:
	if player.locked or player.held or player.riding or player.flying or ride: return
	if r.seats[i].guest and open: return
	var why := _why(r,i)
	if why=="": why = pay(r.price,r.title)
	if why!="":
		travel.notice.emit(why)
		return
	fare = r.price if player.life.data.enabled else 0
	ride = r
	_seat = i
	r.rider = i
	r.cut = false
	if r==rides[0] or r.running: fare = 0   # 正转着跨上去的不退
	# 先保持原来看的方向，再慢慢转向座位正前方
	var turn: Vector3 = (r.seats[i].frame().basis.orthonormalized().inverse()*Basis.from_euler(Vector3(player._pitch,player._yaw,0))).get_euler()
	_rel = Vector2(turn.y,clampf(turn.x,-1.2,1.2))
	_settle = 1.0
	_asked = false
	_since = 0.0
	_slide = []
	player.held = true
	player.velocity = Vector3.ZERO
	player.sunk = 0.0
	player.glide = player.eye()-_eye()
	_sent = Vector2(player._yaw,player._pitch)
	_carry(0.0)
	travel.notice.emit("%s　坐稳了，想下来按 E"%r.title)
	_help()

func _help() -> void:
	var ui := travel.get_parent().get_node_or_null("界面")
	if ui: ui._help(8)

func help() -> Dictionary: return ride.help() if ride else {}

func started(r: Node3D) -> void:
	if r!=ride: return
	fare = 0
	travel.notice.emit("%s开了"%r.title)

func over(r: Node3D) -> void:
	if r!=ride: return
	if player.life.data.enabled and (r not in deck.games or not _asked): player.life.change(5,12)   # 玩完一趟，心里舒坦
	if r not in deck.games and r!=rides[4]: travel.notice.emit("停稳了，按 E 下来；坐着不动就再来一趟" if not _asked else "停稳了")

func _eye() -> Vector3:
	var g: Transform3D = ride.seats[_seat].frame()
	return g.origin+g.basis.orthonormalized()*Vector3(0,player._cam_y*0.47,0)

## 视线钉在座位上：座位怎么歪、怎么翻，人就跟着歪、跟着翻；鼠标转的是相对座位的方向
func _carry(dt: float) -> void:
	_rel.x = wrapf(_rel.x+angle_difference(_sent.x,player._yaw),-PI,PI)
	_rel.y = clampf(_rel.y+player._pitch-_sent.y,-1.35,1.35)
	if _settle>0:
		_settle = 0.0 if _sent.distance_to(Vector2(player._yaw,player._pitch))>0.01 else _settle-dt
		_rel *= exp(-dt*5)
	var base: Basis = ride.seats[_seat].frame().basis.orthonormalized()
	var look := base*Basis(Vector3.UP,_rel.x)*Basis(Vector3.RIGHT,_rel.y)
	var e := look.get_euler()
	player._yaw = e.y
	player.body_yaw = e.y   # 身子由座位摆，镜头不用回正
	player._pitch = e.x
	player.tilt = e.z
	var at := _eye()
	if ride==rides[4]:
		player.tilt += ride.kick.x
		at += look*Vector3(ride.kick.x,0,ride.kick.y)
	_sent = Vector2(player._yaw,player._pitch)
	player.carried(at,0.0,dt)
	var body: Node3D = player._avatar
	if player.third_person and not player.baby and player._boom>0.65:
		body.show()
		body.sit(0)
		body.global_transform = Transform3D(base,ride.seats[_seat].frame().origin)*Transform3D(Basis.IDENTITY,Vector3(0,-0.74,0.04))
	else: body.hide()
	player.hint.emit(ride.hint())
	_where = travel.where()

## 玩家要下来：停着的当场下，正转着的让它提前收，收好了自动下
func leave() -> void:
	if not ride or _slide: return
	var to: Vector3 = ride.exit_at(_seat)
	if not to.is_finite():
		_asked = true
		ride.cut = true
		return
	if fare>0:   # 还没开就不坐了，退票
		player.life.data.cash += fare
		travel.notice.emit("票退了，¥%d"%fare)
	if to.distance_to(player.eye())>3.6: _slide = [player.eye(),to,0.0]
	else: _step_off(to)

func _step_off(to: Vector3) -> void:
	var from := player.eye()
	_drop()
	player.global_position = to
	player._slip = from-player.eye()
	player.velocity = Vector3.ZERO

# 放手，人留在原处
func _drop() -> void:
	if not ride: return
	ride.rider = -1
	ride.cut = false
	ride = null
	_seat = -1
	_slide = []
	player.held = false
	player.tilt = 0.0
	player.sunk = 0.0
	player.glide = Vector3.ZERO
	player.look_to(player._yaw,clampf(player._pitch,-1.2,1.2))
	player.hint.emit("")
	_help()

## 坐在半空时存档，读回来站在园门里头。市区坐标
func safe_spot() -> Vector3: return transform*Vector3(64,TOP+0.05,62)

func _unhandled_key_input(e: InputEvent) -> void:
	if not travel or not e.pressed or e.echo or get_tree().paused or player.locked: return
	var key: Key = player.secondary_keys.get(e.physical_keycode,e.physical_keycode)
	if key!=KEY_E: return
	if ride:
		if _since>0.3: leave()
	elif toss.holding(): toss.throw()
	else: return
	get_viewport().set_input_as_handled()

func _unhandled_input(e: InputEvent) -> void:
	if travel and toss.holding() and not player.locked and e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT and e.device!=InputEvent.DEVICE_ID_EMULATION: toss.throw()

var _late := 0.0
func _physics_process(dt: float) -> void:
	if not travel: return
	var here := to_local(player.global_position)
	if ride and (player.locked or player.flying or not travel.in_city or not player.held or travel.where().distance_to(_where)>3.0): _drop()   # 入梦、起飞、读档、换了地方
	var near := travel.in_city and Vector2(here.x,here.z).length()<NEAR
	if near!=_awake:
		_awake = near
		_clock = 0
		_late = 0
		deck.visitors.visible = near
		if not near:
			deck.visitors.clear_visit()
			_roar.stop()
			for l in _lamps: l.hide()
			crowd.appear(false)
	if not near: return
	_clock -= dt
	if _clock<=0:
		_clock = 0.5
		_hours()
	_late += dt
	if ride or _late>=0.012:   # 物理一秒 120 步时隔一步走一次；自己坐在上面就每步都走
		for r in rides: r.tick(_late,runs(r))
		toss.tick(_late)
		deck.visitors.tick(_late,here)
		if open and Vector2(here.x,here.z).length()<230: crowd.tick(_late,here)
		_late = 0.0
	_music(dt)
	_rumble()
	if not ride: return
	_since += dt
	if _slide:
		_slide[2] += dt*4.5/_slide[0].distance_to(_slide[1])
		if _slide[2]>=1:
			_step_off(_slide[1])
			return
		player.tilt = lerpf(player.tilt,0,1-exp(-dt*4))
		player.carried(_slide[0].lerp(_slide[1]+Vector3.UP*player._cam_y,smoothstep(0,1,_slide[2])),0.0,dt)
		player.hint.emit("顺着检修梯下来")
		_where = travel.where()
		return
	_carry(dt)
	if _asked and ride.exit_at(_seat).is_finite(): leave()

func _hours() -> void:
	var hour := travel.day_night.hour
	var was := open
	open = hour>=OPEN and hour<CLOSE
	var night := hour<6.6 or hour>18.4
	for l in _lamps: l.visible = night and (open or l.get_parent()==self)
	Ride.bulb_material().set_shader_parameter("live",1.0 if open else 0.12)
	if was!=open or crowd.visible!=open:
		crowd.appear(open)
		for r in rides:
			if r in deck.games: continue
			for q in r.seats:
				if q.guest:
					q.guest.visible = open
					q.spot.collision_layer = 0 if open else 2
