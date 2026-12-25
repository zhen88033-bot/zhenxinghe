extends "res://脚本/校园.gd"
## 一所幼儿园。星河幼儿园（祥泰幼儿园.gd）摆在主场景里；别的六十多所开在 幼儿园选址.gd 写的地方，人走近了由 小区.gd 搭起来。
## 模样在 幼儿园造型.gd，能玩的在 幼儿园玩具.gd，平日里的小朋友和老师在 幼儿园日常.gd。
## 园子随便进：荡秋千、滑滑梯、浇菜、摸兔子，跟小朋友说话，想走就走。
const Art := preload("res://脚本/幼儿园造型.gd")
const Toys := preload("res://脚本/幼儿园玩具.gd")
const Daily := preload("res://脚本/幼儿园日常.gd")
const Sites := preload("res://脚本/幼儿园选址.gd")
const Trees := preload("res://脚本/树木.gd")
const Glow := preload("res://脚本/园灯.gd")
const Indoor := preload("res://脚本/室内光.gd")
const SEE := 330.0       # 多近开始搭
const LEAVE := 390.0
const PARTS := [["园舍","shell",0.0],["屋里","inside",75.0],["院子","yard",170.0],["花草","plants",80.0]]
const CELL := 0.4
const FROM := Vector2(-6,-16)

var city: City
var title := ""
var theme := 0
var toys: Toys
var daily: Daily
var done := false
var _task := -1
var _made := []
var _step := 0
var _flag: MeshInstance3D
var _lamps := []             # 活动室的灯
static var _kept := {}       # 配色 -> [[网格, 碰撞], …]
static var _grid: AStarGrid2D  # 每所的布局一样，走路的格子共用一份

# ───────── 全市 ─────────
## 把各处的幼儿园记进 city.places，要赶在 小区.gd 分格子之前
static func open(parent: City) -> void:
	parent.places = parent.places.filter(func(q: Dictionary) -> bool: return q.n!=Sites.OLD)
	for i in Sites.LIST.size():
		var q: Array = Sites.LIST[i]
		var at := site(q)
		var c := at*Vector3(18,0,5.5)
		var poly := PackedVector2Array()
		for v: Vector3 in [Vector3(0,0,-16),Vector3(36,0,-16),Vector3(36,0,Art.SOUTH),Vector3(0,0,Art.SOUTH)]: poly.append(Vector2((at*v).x,(at*v).z))
		parent.places.append({k = "幼儿园", n = q[0], x = c.x, z = c.z, yaw = q[3], poly = poly, gx = q[1], gz = q[2], gyaw = wrapf(q[3]-PI/2,-PI,PI), garden = i+1, near = SEE, far = LEAVE})

static func site(q: Array) -> Transform3D: return Transform3D(Basis(Vector3.UP,q[3]),Vector3(q[1],0,q[2]))

## 地上原来的树、路灯收走，青松幼儿园连旧楼、旧围墙一起换
static func clear(parent: City) -> void:
	for q: Array in Sites.LIST: parent.clear_site(site(q).translated_local(Vector3(18,0,5.5)),Vector2(18.6,22.0))

static func make(parent: City, p: Dictionary) -> Node3D:
	var g: Area3D = load("res://脚本/幼儿园.gd").new()
	g.transform = site(Sites.LIST[p.garden-1])
	g.begin(parent,p.n,p.garden)
	return g

func paint() -> Dictionary: return Art.THEMES[theme]

func begin(parent: City, words: String, kind: int) -> void:
	city = parent
	title = words
	name = words
	theme = kind%Art.THEMES.size()
	collision_layer = 0
	collision_mask = 0
	monitoring = false
	monitorable = false
	add_to_group("地名")
	var zone := get_node_or_null("范围") as CollisionShape3D
	if not zone:
		zone = CollisionShape3D.new()
		zone.name = "范围"
		add_child(zone)
	var box := BoxShape3D.new()
	box.size = Vector3(42,8,43)
	zone.shape = box
	zone.position = Vector3(15,3,5.5)
	if not has_node("园门口"):
		var gate := Marker3D.new()
		gate.name = "园门口"
		gate.position = Vector3(-4,0.25,0)
		gate.rotation.y = -PI/2
		add_child(gate)
	if not _kept.has(theme): _task = WorkerThreadPool.add_task(_sketch,false,"幼儿园")

# 在别的线程里画，不碰场景
func _sketch() -> void:
	var made := []
	for q in PARTS:
		var s := Shaper.quick(37+theme)
		(Art as GDScript).call(q[1],s,Art.THEMES[theme])
		made.append(s)
	_made = made

func _exit_tree() -> void:
	if _task>=0: WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1

## 不等，一口气搭完
func finish() -> void:
	while not done: _build_step(true)

func _build_step(now := false) -> void:
	if _task>=0:
		if not now and not WorkerThreadPool.is_task_completed(_task): return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		if _kept.size()>=3: _kept.erase(_kept.keys()[0])
		_kept[theme] = _made.map(func(s: Shaper) -> Array: return [s,s.solids])
		_made = []
		return
	if not _kept.has(theme):   # 等着的时候被别的配色挤掉了
		_task = WorkerThreadPool.add_task(_sketch,false,"幼儿园")
		return
	if _step<PARTS.size():
		var part: Array = PARTS[_step]
		var kept: Array = _kept[theme][_step]
		if kept[0] is Shaper: kept[0] = kept[0].mesh()   # 一帧做一份网格
		var mi := MeshInstance3D.new()
		mi.name = part[0]
		mi.mesh = kept[0]
		mi.visibility_range_end = part[2]
		if part[0]=="屋里": mi.layers = Indoor.INDOOR
		if part[0]=="花草": mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if kept[1]:
			var body := StaticBody3D.new()
			body.name = "碰撞"
			for q in kept[1]:
				var cs := CollisionShape3D.new()
				cs.shape = BoxShape3D.new()
				cs.shape.size = q[1].max(Vector3.ONE*0.01)
				cs.transform = q[0]
				body.add_child(cs)
			mi.add_child(body)
		add_child(mi)
	elif _step==PARTS.size():
		if not _grid: _grid = _walkable(_kept[theme])
		_words()
	elif _step==PARTS.size()+1: _shine()
	elif _step==PARTS.size()+2:
		for i in Art.TREES.size():
			var k: float = [0.62,0.7,0.66,0.58,0.6][i]
			Trees.plant(self,Transform3D(Basis(Vector3.UP,i*1.7).scaled(Vector3.ONE*k),Art.TREES[i]),SEE)
	else:
		toys = Toys.new()
		add_child(toys)
		toys.setup(self)
		daily = Daily.new()
		add_child(daily)
		daily.setup(self)
		done = true
	_step += 1

func _words() -> void:
	var spaced := " ".join(title.split("")) if title.length()<6 else title
	_text(Vector3(-0.455,3.1,0),spaced,0.66 if title.length()<7 else 0.6,-PI/2,WHITE,200)
	_text(Vector3(0.455,3.1,0),"高高兴兴上学来　平平安安回家去",0.27,PI/2,WHITE,40)
	for i in 3:
		_text(Vector3(Art.ROOMS[i],2.85,-3.822),["太阳小班","月亮中班","星星大班"][i],0.46,0,WHITE,60)
		_text(Vector3(Art.ROOMS[i],1.55,-13.685),["春眠不觉晓","床前明月光","一闪一闪亮晶晶"][i],0.32,0,WHITE,26)
		_text(Vector3(1.215,1.82,13.09-i*0.89),["今日食谱","一日作息","家长园地"][i],0.13,PI/2,Color("3c5d6a"),22)
		_text(Vector3(Art.BEDS[i].x,0.55,Art.BEDS[i].z-2.035),["小白菜","西红柿","小葱"][i],0.13,PI,Color("5a3b22"),18)
	_text(Vector3(1.5,2.03,-3.99),"门 卫",0.17,0,Color("3c5d6a"),30)
	for i in 10:
		var l := _text(Vector3(6.0+floorf(i/3.0)*2+minf(i%3,1),0.094,9.0 if i%3==0 else (8.53 if i%3==1 else 9.47)),str(i+1),0.5,0,WHITE,30)
		l.rotation = Vector3(-PI/2,-PI/2,0)

func _text(at: Vector3, words: String, h: float, yaw: float, ink: Color, far: float) -> Label3D:
	var l := Label3D.new()
	l.text = words
	l.font_size = 72
	l.pixel_size = h/72
	l.outline_size = 0
	l.modulate = ink
	l.double_sided = false
	l.position = at
	l.rotation.y = yaw
	l.visibility_range_end = far
	add_child(l)
	return l

func _shine() -> void:
	var light := Indoor.new()
	add_child(light)
	for i in 3:
		var x: float = Art.ROOMS[i]
		light.room(AABB(Vector3(x-4.9,0.1,-13.8),Vector3(9.8,3.65,9.8)),Vector3(x,1.7,-8.5),0.42,0.36,0.3,lit)
		for k: float in [-2.9,2.9]: light.window(Vector3(x+k,2.4,-4.35),Vector3(0,-0.55,-1),8.5,1.5)
		var l := OmniLight3D.new()
		l.position = Vector3(x,2.3,-8.6)
		l.omni_range = 8.5
		l.omni_attenuation = 0.8
		l.light_color = Color("ffeed2")
		l.light_energy = 1.25
		l.light_specular = 0.0
		l.distance_fade_enabled = true
		l.distance_fade_begin = 45
		l.distance_fade_length = 20
		l.add_to_group("自管灯")
		add_child(l)
		light.lamp(l,0.45)
		_lamps.append(l)
	var spots := PackedVector3Array()
	for q: Vector3 in Art.LAMPS: spots.append(q+Vector3(0,3.0,0))
	for k: float in [-2.2,2.2]: spots.append(Vector3(-0.6,3.7,k))
	for x: float in Art.ROOMS: spots.append(Vector3(x,3.3,-2.9))
	var glow := Glow.new()
	glow.setup(city,spots)
	add_child(glow)
	_flag = MeshInstance3D.new()
	_flag.name = "国旗"
	var cloth := PlaneMesh.new()
	cloth.orientation = PlaneMesh.FACE_Z
	cloth.size = Vector2(5.76,3.84)
	cloth.subdivide_width = 24
	cloth.subdivide_depth = 8
	var m := ShaderMaterial.new()
	m.shader = load("res://着色器/国旗.gdshader")
	cloth.material = m
	_flag.mesh = cloth
	_flag.scale = Vector3.ONE*0.36
	_flag.position = Art.FLAG+Vector3(1.08,6.8,0)
	_flag.extra_cull_margin = 2
	_flag.visibility_range_end = 300
	add_child(_flag)

## 屋里点着灯没有：早上六点半到傍晚七点
func lit() -> bool:
	var h := hour()
	return h>6.5 and h<19.0

func hour() -> float: return city.travel.day_night.hour if city.travel else 10.0
func wind() -> float: return city.travel.day_night.climate.x if city.travel else 0.0
func raining() -> bool: return city.travel and city.travel.day_night.sky_state.y>0
func fine_day() -> bool: return city.travel and not raining() and city.travel.day_night.sun_height>5.0 and city.travel.day_night.climate.w<=0

func _process(_dt: float) -> void:
	if not done:
		_build_step()
		return
	if not city.travel: return
	var far: float = to_local(city.travel.player.global_position).distance_to(Vector3(18,0,5.5))
	var near: bool = city.travel.in_city and far<90.0
	if near!=(toys.process_mode==PROCESS_MODE_INHERIT) and not toys.mine: toys.process_mode = PROCESS_MODE_INHERIT if near else PROCESS_MODE_DISABLED
	var on := lit()
	for l: Light3D in _lamps: l.visible = on
	# 人生里正上着幼儿园的那所，滑梯和小朋友归 人生幼儿园.gd 管
	toys._slide_spot.collision_layer = 0 if storied() else 2

func storied() -> bool:
	var kg := get_node_or_null("人生幼儿园")
	return kg!=null and kg.enabled

# ───────── 走路 ─────────
## 哪儿能走：半腰高有东西的格子不能走，留出身子的宽度
static func _walkable(parts: Array) -> AStarGrid2D:
	var g := AStarGrid2D.new()
	g.region = Rect2i(0,0,roundi(42/CELL),roundi((Art.SOUTH+16)/CELL))
	g.cell_size = Vector2.ONE*CELL
	g.offset = FROM+Vector2.ONE*CELL/2
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.update()
	var blocks := []
	for part in parts:
		for q in part[1]:
			var b: AABB = q[0]*AABB(-q[1]/2,q[1])
			if b.end.y>0.3 and b.position.y<1.2: blocks.append(Rect2(b.position.x,b.position.z,b.size.x,b.size.z).grow(0.27))
	for r in [Rect2(5.2,18.9,4.6,4.2),Rect2(12.6,18.7,3.6,0.6),Rect2(12.4,23.3,4.4,1.0),Rect2(19.0,19.4,2.8,2.8),Rect2(0.3,3.4,1.1,3.6),Rect2(0.3,16,1.1,7)]: blocks.append(r)
	for q: Vector3 in Art.TREES: blocks.append(Rect2(q.x-0.35,q.z-0.35,0.7,0.7))
	for r: Rect2 in blocks: g.fill_solid_region(Rect2i(Vector2i(((r.position-FROM)/CELL).round()),Vector2i((r.size/CELL).round()).max(Vector2i.ONE)).intersection(g.region))
	return g

static func _cell(p: Vector3) -> Vector2i:
	var c := Vector2i(((Vector2(p.x,p.z)-FROM)/CELL).floor()).clamp(Vector2i.ZERO,_grid.region.size-Vector2i.ONE)
	if not _grid.is_point_solid(c): return c
	var best := c
	var score := INF
	for x in range(-5,6):
		for y in range(-5,6):
			var q := c+Vector2i(x,y)
			if not _grid.is_in_boundsv(q) or _grid.is_point_solid(q): continue
			var d := Vector2(_grid.get_point_position(q)).distance_to(Vector2(p.x,p.z))
			if d<score:
				score = d
				best = q
	return best

## 从 a 走到 b 要经过的点，绕开桌子、滑梯，进出屋走门
static func way(a: Vector3, b: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if _grid:
		var line := _grid.get_point_path(_cell(a),_cell(b))
		for i in range(1,line.size()-1):   # 直着走的一段只留两头
			if not (line[i]-line[i-1]).is_equal_approx(line[i+1]-line[i]): out.append(Vector3(line[i].x,level(line[i].y,line[i].x),line[i].y))
		if line.size()>1: out.append(Vector3(line[-1].x,level(line[-1].y,line[-1].x),line[-1].y))
	if out.is_empty() or out[-1].distance_to(b)>0.05: out.append(b)
	return out

static func level(z: float, x: float) -> float: return 0.1 if z<-1.95 and x>3 and x<33 else 0.078
