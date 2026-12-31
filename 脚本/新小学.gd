extends Node3D
## 全市的实验小学：二十七所，跟星河小学一起摊开，每处住宅三公里内都有一所。
## 校址是城区规划里现成的小学地块（原来只有进不去的空楼），名字、大门、围墙还由 小区.gd 管。
## 校园只搭一座（小学分校.gd），人走近哪所就摆到哪所；别的学校远远看着是一栋省面数的楼和操场。
const Books := preload("res://脚本/供货分书.gd")
const Campus := preload("res://脚本/小学分校.gd")
const SITES := [
	["静安实验小学",Vector2(-5326.1,2921.6)],["北苑实验小学",Vector2(4846.6,5938.4)],["桃李实验小学",Vector2(8722.8,-2244.5)],["锦绣实验小学",Vector2(-3197.6,-2129.5)],
	["富康实验小学",Vector2(-9889.1,7080.6)],["银河实验小学",Vector2(-595.2,4859.6)],["鸿雁实验小学",Vector2(7962.2,2895.6)],["丁香实验小学",Vector2(3235.3,-5209.4)],
	["和悦实验小学",Vector2(-7628.1,317.0)],["文华实验小学",Vector2(454.6,1659.8)],["建设实验小学",Vector2(4895.3,8792.8)],["长乐实验小学",Vector2(-3378.8,7411.7)],
	["祥和实验小学",Vector2(-9220.2,4016.5)],["落雁实验小学",Vector2(6320.8,-5207.9)],["碧泉实验小学",Vector2(-1022.7,-3882.7)],["鹿鸣实验小学",Vector2(4627.9,1240.1)],
	["阳光实验小学",Vector2(10674.9,4471.1)],["瑞景实验小学",Vector2(-7309.3,9932.7)],["和风实验小学",Vector2(9377.2,-4524.5)],["滨河实验小学",Vector2(8225.8,11106.8)],
	["永泰实验小学",Vector2(2619.9,7603.4)],["海棠实验小学",Vector2(7869.7,7910.4)],["百灵实验小学",Vector2(-7353.3,6064.1)],["沙枣实验小学",Vector2(-5172.6,-1590.7)],
	["胡杨实验小学",Vector2(-2005.6,873.1)],["芳草实验小学",Vector2(8203.1,-279.0)],["育才实验小学",Vector2(2738.0,3403.2)]]
const NEAR := 420.0
const FAR := 500.0
var city: City
var sites := []          # {name, at 大门的变换, poly, far 远景}
var campus: Node3D
var here := -1
var _wait := 0.0

func _init() -> void: name = "实验小学们"

## 改掉规划里的校名，原来画的操场小件不要了。要赶在 小区.gd 记下这些地方之前
func carve(places: Array) -> void:
	for q in SITES:
		for p: Dictionary in places:
			if p.k!="小学" or not p.has("gyaw") or Vector2(p.x,p.z).distance_to(q[1])>3: continue
			p.n = q[0]
			p.erase("fx")
			p.erase("fz")
			sites.append({name=q[0],at=Transform3D(Basis(Vector3.UP,p.gyaw),Vector3(p.gx,0,p.gz)),poly=PackedVector2Array(p.poly)})
			break

func build(parent: City) -> void:
	city = parent
	var back := []
	for i in Campus.PAINTS.size(): back.append(_far_mesh(Campus.PAINTS[i]))
	for i in sites.size():
		var q: Dictionary = sites[i]
		var plots := []
		for polygon in Geometry2D.offset_polygon(q.poly,-1.6):   # 围墙留着
			var local := PackedVector2Array()
			for v: Vector2 in polygon:
				var p: Vector3 = q.at.affine_inverse()*Vector3(v.x,0,v.y)
				local.append(Vector2(p.x,p.z))
			plots.append(local)
		var half := Vector2.ZERO
		for v: Vector2 in plots[0]: half = half.max(v.abs())
		city.clear_site(q.at,half,plots)
		_ground(q,plots[0])
		q.far = MeshInstance3D.new()
		q.far.name = q.name+"远景"
		q.far.mesh = back[i%back.size()]
		q.far.transform = q.at
		q.far.visibility_range_end = 3000
		add_child(q.far)
		_zone(q)
		if q.name=="桃李实验小学":
			var books:=Books.new()
			add_child(books);books.transform=q.at;books.setup(city)
	campus = Campus.new()
	add_child(campus)
	campus.build(city)
	campus.hide()
	campus.process_mode = PROCESS_MODE_DISABLED
	campus.position.y = -900

func door(i: int) -> Vector2:
	var p: Vector3 = sites[i].at*Vector3(0,0,3)
	return Vector2(p.x,p.z)

func _zone(q: Dictionary) -> void:
	var a := Area3D.new()
	a.collision_layer = 0
	a.collision_mask = 0
	a.monitoring = false
	a.monitorable = false
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	cs.shape.size = Vector3(92,24,114)
	cs.position = Vector3(0,8,-55)
	a.add_child(cs)
	add_child(a)
	a.name = q.name
	a.transform = q.at
	a.add_to_group("地名")

# 整块地重新铺草，盖住原来画的操场
func _ground(q: Dictionary, area: PackedVector2Array) -> void:
	var s := Shaper.new()
	var faces := PackedVector3Array()
	for i in Geometry2D.triangulate_polygon(area):
		var v := Vector3(area[i].x,0.058,area[i].y)
		s.v(v,Vector3.UP,Color("5f7d4f"),Shaper.LAWN)
		faces.append(v)
	var mi: MeshInstance3D = s.build("草地")
	mi.transform = q.at
	mi.visibility_range_end = 3000
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = ConcavePolygonShape3D.new()
	cs.shape.backface_collision = true
	cs.shape.set_faces(faces)
	body.add_child(cs)
	mi.add_child(body)
	add_child(mi)

func _far_mesh(paint: Color) -> Mesh:
	var s := Shaper.new()
	var top := 14.5
	s.box(-33,0,-44,33,top,-30,Shaper.PAINT,paint)
	s.box(-33.2,top,-44.2,33.2,top+0.65,-29.8,Shaper.PAINT,Campus.CHALK)
	s.box(-HALF_W,0,-60,HALF_W,0.07,-0.6,Shaper.SLAB,Color("9d958a"))
	for level in 4:
		var y := 0.1+level*3.6
		s.box(-33.05,y+3.36,-44.1,33.05,y+3.5,-29.9,Shaper.PAINT,Campus.CHALK)
		for i in 16:
			var x := -29.1+i*3.875
			for side in 2:
				s.at(0,0,-44 if side else -30,PI if side else 0.0)
				s.box(x-1.2,y+0.95,0,x+1.2,y+2.96,0.04,Shaper.GLOSS,Color("55707f"))
				if level==0: s.box(x-1.94-0.16,0,0,x-1.94+0.16,top,0.24,Shaper.PAINT,Campus.CHALK)
				s.pop()
	s.at(0,0.07,-84)
	campus_oval(s)
	s.pop()
	return s.mesh()

const HALF_W := 46.0
static func campus_oval(s: Shaper) -> void:
	for layer in 2:
		var r := 22.0-layer*5
		var tint := Color("a85f4e") if layer==0 else Color("597956")
		var h := 0.02+layer*0.03
		s.quad(Vector3(-18,h,-r),Vector3(18,h,-r),Vector3(18,h,r),Vector3(-18,h,r),Vector3.UP,Shaper.PLAIN,tint)
		for side: float in [-1.0,1.0]:
			for j in 12:
				var a := PI*j/12-PI/2
				var b := PI*(j+1)/12-PI/2
				for v: Vector3 in [Vector3(side*18,h,0),Vector3(side*(18+r*cos(a)),h,r*sin(a)),Vector3(side*(18+r*cos(b)),h,r*sin(b))]: s.v(v,Vector3.UP,tint,Shaper.PLAIN)

func _physics_process(dt: float) -> void:
	_wait -= dt
	if _wait>0 or not campus or not city.travel: return
	_wait = 0.25
	var p := to_local(city.travel.player.global_position)
	settle(p if city.travel.in_city else Vector3.INF)

## p（市区坐标）旁边有学校就把校园摆过去
func restore_silhouettes(hits: Dictionary) -> void:
	var block := campus.get_node("教学楼")
	var path := str(city.get_path_to(block))
	for i in sites.size():
		var p: Vector3 = sites[i].at*block.position
		var key := path+"|%d,%d"%[roundi(p.x),roundi(p.z)]
		sites[i].far.visible = i!=here and hits.get(key,0)<8

func settle(p: Vector3) -> void:
	var best := -1
	var least := NEAR
	if p.is_finite():
		for i in sites.size():
			var d: float = p.distance_to(sites[i].at*Vector3(0,0,-50))
			if d<(FAR if i==here else least):
				best = i
				least = minf(least,d)
	if best==here: return
	if here>=0:
		var block := campus.get_node("教学楼")
		sites[here].far.visible = block.visible
		if city.demolition: city.demolition.release_building(block)
		campus.hide()
		campus.live._sleep()
		campus.process_mode = PROCESS_MODE_DISABLED
	here = best
	if here<0: return
	sites[here].far.hide()
	campus.move_to(sites[here],here%Campus.PAINTS.size())
	campus.process_mode = PROCESS_MODE_INHERIT
	campus.show()
	if city.demolition: city.demolition.resume_building(campus.get_node("教学楼"))
