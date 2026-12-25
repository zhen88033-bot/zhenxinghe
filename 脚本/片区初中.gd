extends Node3D
## 全市各片补的初中。原来的中学离得远的小区，就近把一处厂房地块改成学校；加上这十二所，城里的小区到最近的中学都在 1.5 公里左右以内。
## 覆盖得全不全由 工具/初中测试.gd 数。settle() 在进场时把地块改成学校（地图、门卫指路、文具店都按它来），
## 清掉旧厂房；校舍等人走近了才在后台搭，走远了拆掉。
const School := preload("res://脚本/片区校舍.gd")
const NEAR := 800.0
const FAR := 1000.0
## [原来那块厂房地的大门, 校名]。大门的位置和朝向照旧
const SITES := [
	[Vector2(3490.68,-6754.81),"北辰初级中学"], [Vector2(-6014.27,5372.16),"远帆初级中学"], [Vector2(-8347.39,1628.16),"西郊初级中学"],
	[Vector2(349.39,7152.09),"南辰初级中学"], [Vector2(-3352.18,-4228.10),"启明初级中学"], [Vector2(-6772.65,9565.10),"朝霞初级中学"],
	[Vector2(-11044.06,4115.68),"长风初级中学"], [Vector2(6884.60,-5894.44),"东岭初级中学"], [Vector2(6376.54,-2261.79),"明德初级中学"],
	[Vector2(-4306.97,5468.85),"思源初级中学"], [Vector2(2283.95,8718.58),"新苗初级中学"], [Vector2(10421.46,4484.25),"东湖初级中学"]]
var level := "初中"     ## 地块上记的 campus，片区高中.gd 换成「高中」
var campus_script: GDScript = School
var middle := 90.0     ## 清地时从校门往里多远算正中
var city: City
var list := []      ## {name, at 校门的变换, lot 校园坐标的轮廓, node, job}

## 赶在地图、小区记下这些地方之前改好
static func settle(places: Array) -> void: convert_lots(places,SITES,"初中",School.WIDE,School.DEEP)

static func convert_lots(places: Array, sites: Array, stage: String, wide: float, deep: float) -> void:
	for q in sites:
		for p: Dictionary in places:
			if p.k!="厂房" or not p.has("gx") or Vector2(p.gx,p.gz).distance_squared_to(q[0])>4: continue
			p.k = "中学"
			p.n = q[1]
			p.campus = stage   # 校门、操场自己搭，不要 小区.gd 那一套
			# 校园有一百多米宽，原来的大门有时偏在一头，顺着街挪到放得下的地方
			var at := Transform3D(Basis(Vector3.UP,p.gyaw),Vector3(p.gx,0,p.gz))
			at = at.translated_local(Vector3(_slide(_outline(at,p.poly),wide,deep),0,-0.5))
			p.gx = at.origin.x
			p.gz = at.origin.z
			break

static func campuses(places: Array) -> Array: return places.filter(func(p): return p.has("campus"))

func setup(parent: City) -> void:
	city = parent
	name = "片区"+level
	city.add_child(self)
	for p: Dictionary in campuses(city.places):
		if p.campus!=level: continue
		var at := Transform3D(Basis(Vector3.UP,p.gyaw),Vector3(p.gx,0,p.gz))
		var lot := _outline(at,p.poly)
		city.clear_site(at.translated_local(Vector3(0,0,-middle)),Vector2(150,150),[_shift(lot,Vector2(0,middle))])
		# 正对校门的行道树、灯杆挪开，门前好走
		var mouth := PackedVector2Array()
		for v in [Vector3(-8,0,-1),Vector3(8,0,-1),Vector3(8,0,8),Vector3(-8,0,8)]: mouth.append(Vector2((at*v).x,(at*v).z))
		city.clear_props(mouth)
		var zone := Area3D.new()
		zone.set_script(preload("res://脚本/片区地名.gd"))
		zone.name = p.n
		zone.lot = lot
		zone.collision_layer = 0
		zone.collision_mask = 0
		zone.monitoring = false
		zone.monitorable = false
		zone.transform = at
		zone.add_to_group("地名")
		add_child(zone)
		var gate := Marker3D.new()
		gate.name = "校门口"
		gate.position = Vector3(0,0.25,6)
		zone.add_child(gate)
		list.append({name = p.n, at = at, lot = lot, node = null, job = -1})

static func _outline(at: Transform3D, poly: PackedVector2Array) -> PackedVector2Array:
	var back := at.affine_inverse()
	var r := PackedVector2Array()
	for v in poly:
		var q := back*Vector3(v.x,0,v.y)
		r.append(Vector2(q.x,q.z))
	return r

static func _shift(poly: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	var r := PackedVector2Array()
	for v in poly: r.append(v+by)
	return r

static func _slide(lot: PackedVector2Array, wide: float, deep: float) -> float:
	for i in 71:
		var x := (i+1)/2*(1.0 if i%2 else -1.0)
		if fits(lot,x,wide,deep): return x
	return 0.0

## 校园那一方块往旁边挪 x 米，放不放得进地块
static func fits(lot: PackedVector2Array, x: float, wide := School.WIDE, deep := School.DEEP) -> bool:
	for i in 17:
		var u := i/8.0-1.0
		for q in [Vector2(x+u*wide,-0.6),Vector2(x+u*wide,-deep-0.5),Vector2(x+signf(u+0.001)*wide,-(absf(u))*deep-0.6)]:
			if not Geometry2D.is_point_in_polygon(q,lot): return false
	return true

func follow(p: Vector3) -> void:
	for i in list.size():
		var q: Dictionary = list[i]
		var d := Vector2(q.at.origin.x-p.x,q.at.origin.z-p.z).length()
		if q.job>=0:
			if not WorkerThreadPool.is_task_completed(q.job): continue
			_arrive(q)
		if q.node==null and d<NEAR:
			_begin(q,i)
			return   # 一回只开一处工
		if q.node and q.job<0 and d>FAR:
			q.node.queue_free()
			q.node = null

func _begin(q: Dictionary, i: int) -> void:
	var s: Node3D = campus_script.new()
	s.name = q.name+"校舍"
	s.title = q.name
	s.look = i
	s.lot = q.lot
	s.transform = q.at
	s.collision_layer = 0
	s.monitoring = false
	s.monitorable = false
	q.node = s
	q.job = WorkerThreadPool.add_task(s.draw,false,"搭"+q.name)

func _arrive(q: Dictionary) -> void:
	WorkerThreadPool.wait_for_task_completion(q.job)
	q.job = -1
	add_child(q.node)
	q.node.open(city)

## 等手头这处搭完，测试、截图用
func finish() -> void:
	for q in list: if q.job>=0: _arrive(q)

func _exit_tree() -> void:
	for q in list:
		if q.job<0: continue
		WorkerThreadPool.wait_for_task_completion(q.job)
		q.node.free()
		q.job = -1
