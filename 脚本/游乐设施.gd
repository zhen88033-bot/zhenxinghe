extends Node3D
## 一台游乐设施的公共部分：座位、等客、开停。具体每台在 游乐项目.gd、过山车.gd、碰碰车.gd。
## 坐上去以后视线随便转，想下随时按 E：停稳的当场下，正转着的就提前收，见 游乐园.gd 的 leave。
const TOP := 0.16   # 园里铺地的高度，和新华广场一样
const STEEL := Color("c9ced0")
const DARK := Color("33393d")
const CREAM := Color("f3ead6")
const RED := Color("d8412f")
const GOLD := Color("f0b63c")
const BLUE := Color("2f7fc0")
const TEAL := Color("2f9c94")
const PINK := Color("ee7fa6")
const CANDY := ["f25b4b","ffb52e","ffe25a","56c271","41a8e0","b277e0","ff7fb0"]

class Seat:
	var holder: Node3D      # 带着座位动的节点
	var at: Transform3D     # 座面正中，-Z 是朝前
	var spot: StaticBody3D  # 准星对的地方
	var guest: Node3D       # 坐着的游客，有人就不能再坐
	func frame() -> Transform3D: return holder.global_transform*at

## 对准座位按 E。能不能坐、多少钱，当场问园里
class SeatSpot extends StaticBody3D:
	var ride: Node3D
	var index := 0
	func prompt() -> String: return ride.park.offer(ride,index)
	func use() -> void: ride.park.board(ride,index)

var park: Node3D
var title := ""
var price := 0
var least := 0.0        # 身高不到这么多米不让坐
var dry := false        # 下雨停开
var seats: Array[Seat] = []
var rider := -1         # 玩家坐在第几个座位
var running := false
var cut := false        # 玩家要下来，提前收
var wait := 8.0
var staff_hold := false   # 场务试岗等停稳检查，玩家乘坐仍按原规则启动

func build() -> void: pass
func tick(_dt: float, _open: bool) -> void: pass
func refuse(_i: int) -> String: return "正开着，停稳了再上" if running else ""
## 第 i 个座位现在下得来的话，脚落在哪（世界坐标）；下不来是 INF
func exit_at(_i: int) -> Vector3: return Vector3.INF
func help() -> Dictionary: return {"E":"下来", "鼠标":"看", "V":"视角"}
func hint() -> String: return ""

func add_seat(holder: Node3D, at: Transform3D, extent := Vector3(0.75,1.0,0.75)) -> int:
	var q := Seat.new()
	q.holder = holder
	q.at = at
	var spot := SeatSpot.new()
	spot.ride = self
	spot.index = seats.size()
	spot.collision_layer = 2
	spot.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = extent
	cs.shape = box
	cs.position.y = extent.y/2-0.35
	spot.add_child(cs)
	holder.add_child(spot)
	spot.transform = at
	q.spot = spot
	seats.append(q)
	return seats.size()-1

## 停着等客：数到零就开。玩家坐好了就不让久等
func due(dt: float, open: bool) -> bool:
	if staff_hold and rider<0: return false
	if rider>=0: wait = minf(wait,3.5)
	elif not open:
		wait = 8.0
		return false
	wait -= dt
	if wait>0: return false
	running = true
	cut = false
	park.started(self)
	return true

func finish(rest := 14.0) -> void:
	running = false
	cut = false
	wait = rest
	park.over(self)

# ───────── 造型小工具 ─────────
func done(s: Shaper, words: String, parent: Node3D = null, reach := 0.0) -> MeshInstance3D:
	var mi := s.build(words)
	mi.visibility_range_end = reach
	(parent if parent else self).add_child(mi)
	return mi

## 从 a 到 b 的方梁
static func beam(s: Shaper, a: Vector3, b: Vector3, w: float, h: float, mat: int, c: Color) -> void:
	var d := b-a
	var up := Vector3.UP if absf(d.normalized().y)<0.95 else Vector3.RIGHT
	s.push(Transform3D(Basis.looking_at(d,up),(a+b)/2))
	s.box(-w/2,-h/2,-d.length()/2,w/2,h/2,d.length()/2,mat,c)
	s.pop()

## 一跑台阶：画一级一级的，脚下走斜面。from 是最上沿一头，out 朝下走的方向，wide 是横着多宽
func stairs(s: Shaper, from: Vector3, out: Vector3, wide: Vector3, run: float, low := TOP) -> void:
	var n := ceili((from.y-low)/0.27)
	for k in n:
		var a := from+out*(run*k/n)
		var b := a+out*(run/n)+wide
		s.box(minf(a.x,b.x),0,minf(a.z,b.z),maxf(a.x,b.x),from.y-(from.y-low)/n*(k+0.5),maxf(a.z,b.z),Shaper.PLANK,Color("a87a4e"))
	var foot := from+out*run
	foot.y = low
	slab([from,from+wide,foot,foot+wide,Vector3(from.x,0,from.z),Vector3(from.x,0,from.z)+wide])

func slab(points: Array) -> void:
	var body := get_node_or_null("斜面") as StaticBody3D
	if not body:
		body = StaticBody3D.new()
		body.name = "斜面"
		add_child(body)
	var cs := CollisionShape3D.new()
	var shape := ConvexPolygonShape3D.new()
	shape.points = PackedVector3Array(points)
	cs.shape = shape
	body.add_child(cs)

## 圆台子：边上是一圈缓坡，从哪面都走得上去
func mound(r0: float, y0: float, r1: float, y1: float) -> void:
	var points := []
	for i in 32:
		var d := Vector3(cos(i*TAU/32),0,sin(i*TAU/32))
		points.append_array([d*r0,d*r0+Vector3.UP*y0,d*r1+Vector3.UP*y1])
	slab(points)

## 栏杆，带碰撞
static func rail(s: Shaper, a: Vector3, b: Vector3, c := STEEL) -> void:
	var d := b-a
	var n := maxi(1,roundi(d.length()/1.6))
	for i in n+1:
		var p := a.lerp(b,float(i)/n)
		s.tube(p,p+Vector3.UP*1.05,0.03,0.03,6,Shaper.METAL,c)
	for y: float in [0.38,0.72,1.05]: s.tube(a+Vector3.UP*y,b+Vector3.UP*y,0.03,0.03,6,Shaper.METAL,c)
	s.solids.append([s.xf*Transform3D(Basis.looking_at(d,Vector3.UP),(a+b)/2+Vector3.UP*0.55),Vector3(0.1,1.1,d.length())])

static var _bulb: SphereMesh
static func bulb_material() -> ShaderMaterial:
	if not _bulb:
		_bulb = SphereMesh.new()
		_bulb.radius = 0.5
		_bulb.height = 1.0
		_bulb.radial_segments = 6
		_bulb.rings = 3
		var m := ShaderMaterial.new()
		m.shader = load("res://着色器/彩灯.gdshader")
		_bulb.material = m
	return _bulb.material

## 霓虹灯带：segments 是一截一截的 [从哪, 到哪]
func neon(parent: Node3D, segments: Array, thick := 0.09, colors: Array = CANDY, step := 0.1, pace := 0.5, reach := 2600.0) -> void:
	var at := []
	for q in segments:
		var d: Vector3 = q[1]-q[0]
		var side := d.cross(Vector3.UP if absf(d.normalized().y)<0.95 else Vector3.RIGHT).normalized()
		at.append(Transform3D(Basis(side*thick,d*1.12,side.cross(d.normalized())*thick),(q[0]+q[1])/2))
	_batch(parent,at,colors,step,pace,reach)

## 一串灯泡：points 是位置，颜色轮着来
func bulbs(parent: Node3D, points: Array, size := 0.14, colors: Array = CANDY, step := 0.1, pace := 0.7, reach := 700.0) -> void:
	_batch(parent,points.map(func(p: Vector3) -> Transform3D: return Transform3D(Basis.from_scale(Vector3.ONE*size),p)),colors,step,pace,reach)

func _batch(parent: Node3D, at: Array, colors: Array, step: float, pace: float, reach: float) -> void:
	bulb_material()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _bulb
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i,at[i])
		mm.set_instance_color(i,Color(colors[i%colors.size()]))
		mm.set_instance_custom_data(i,Color(i*step,pace,0,0))
	var mi := MultiMeshInstance3D.new()
	mi.name = "彩灯"
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = reach
	parent.add_child(mi)

func word(words: String, at: Vector3, h: float, c := Color("fff3d8"), yaw := 0.0, parent: Node3D = null) -> Label3D:
	var l := Label3D.new()
	l.font = preload("res://资源/字体.tres")
	l.text = words
	l.font_size = 96
	l.pixel_size = h/96
	l.modulate = c
	l.outline_size = 14
	l.outline_modulate = Color("5a2432")
	l.position = at
	l.rotation.y = yaw
	l.visibility_range_end = maxf(60,h*160)
	(parent if parent else self).add_child(l)
	return l

## 门口的牌子：名字、票价、身高要求
func board_sign(s: Shaper, at: Vector3, yaw := 0.0) -> void:
	s.at(at.x,at.y,at.z,yaw)
	for x: float in [-0.95,0.95]: s.tube(Vector3(x,0,0),Vector3(x,2.5,0),0.05,0.05,8,Shaper.METAL,DARK)
	s.box(-1.15,1.15,-0.05,1.15,2.6,0.05,Shaper.PAINT,CREAM)
	s.box(-1.22,2.55,-0.07,1.22,2.72,0.07,Shaper.PAINT,RED)
	s.box(-1.22,1.05,-0.07,1.22,1.17,0.07,Shaper.PAINT,RED)
	s.col(-1.0,0,-0.06,1.0,2.6,0.06)
	s.pop()
	var face := Basis(Vector3.UP,yaw)
	var root := Vector3(at.x,at.y,at.z)
	word(title,root+face*Vector3(0,2.18,0.07),0.36,Color("c23a2c"),yaw).outline_size = 0
	word("¥%d%s"%[price,"　身高 %.1f 米以上"%least if least>0 else "　大人小孩都能坐"],root+face*Vector3(0,1.62,0.07),0.16,Color("3a4148"),yaw).outline_size = 0
	word("下雨停开" if dry else "上午 9 点到晚上 10 点",root+face*Vector3(0,1.36,0.07),0.13,Color("6b6259"),yaw).outline_size = 0
