class_name Travel
extends Node
## 远行：布袋沟和呼和浩特市区之间。可以自己飞过去（真有 54 公里），也可以按 G 一下进城、回村。
## 离原点几十公里以后，数的精度不够，手边的东西会抖。所以人进城时把整个世界挪一下，让新华广场变成原点，
## 村子暂时从场景里拿掉；回村时再换回来。人在天上经过半路时换，看不出来。
## 城市的家离新华广场也有六公里多，屋里离东西近，抖得更显眼，所以走近家（人生里出生的家也一样）时原点再挪到家楼下。

signal notice(text: String)
signal moved(in_city: bool)

@export var player: Player
@export var day_night: DayNight
@export var dream: Dream
@export var city: City
@export var house: CityHome  ## 城市的家，按 J 回到楼下
@export var wild: Node3D
@export var village: Array[Node3D]  ## 人在城里时从场景里拿掉的东西
@export var crickets: AudioStreamPlayer
@export_group("眺望")
@export var open_fog := 0.00012     ## 出了村子，雾有多浓：越小看得越远
@export var open_far := 60000.0     ## 出了村子，最远画到多少米
@export var city_shadow := 420.0    ## 城里影子画到多远

const Cover := preload("res://脚本/加载幕.gd")
const TO_CITY := 24000.0    # 离新华广场这么近，就换成城里的原点
const TO_VILLAGE := 29000.0 # 离新华广场这么远，就换回村里的原点
const TO_HOUSE := 900.0     # 离家这么近，原点挪到家楼下
const OFF_HOUSE := 1500.0   # 离家这么远，挪回新华广场
const Home := preload("res://脚本/人生住宅.gd")
var birth_home: Home
var hospital: Node3D  # 附属医院，见 附属医院.gd
var in_city := false
var outside: Array[Node3D] = []   ## 城外招人的几处（农场），见 农场招工.gd；手机求职页跟城里的单位一起列
var _city_at: Vector3       # 新华广场在村子坐标里的位置，就是主场景里“市区”摆的地方
var _base := Vector3.ZERO   # 人在城里时，原点在市区坐标里的哪儿：新华广场或家楼下
var _home: Vector3          # 按 G 回村落在哪
var _home_yaw := 0.0
var _busy := false
var dozing := false          # 在公交上打盹，幕布正黑着
var _env: Environment
var _fog := 0.0
var _far := 0.0
var _near := -1.0
var _toward := Vector2.ZERO
var _place := ""
var _mark := -1
var _look_t := 0.0
var _curtain: ColorRect
var _village_circle: Array  # 玩家原来的活动范围，梦里还用它

func _notification(what: int) -> void:
	# 在城里卸载主场景时，已移出场景树的村庄不会随根节点释放。
	if what == NOTIFICATION_PREDELETE and in_city:
		for node in village:
			if is_instance_valid(node) and not node.get_parent(): node.free()

# 村外杨树按树种和 256 米方格合批。单独一棵也要有树干碰撞。
const Trees := preload("res://脚本/树木.gd")
# 村道旁的树有三套远近模型，沿用原场景的树干形状，一次收起同一位置的三套。
func _village_trees() -> void:
	var grove := get_node_or_null("../村子/树")
	if not grove: return
	var body := grove.get_node("树干碰撞") as StaticBody3D
	body.set_script(Trees.Props.Breakable)
	var by_position := {}
	for id in body.get_shape_owners():
		var p := body.shape_owner_get_transform(id).origin
		by_position[Vector2i((Vector2(p.x,p.z)*100).round())] = [id,[]]
	for mi in grove.get_children():
		if not mi is MultiMeshInstance3D: continue
		var mm: MultiMesh = mi.multimesh
		for i in mm.instance_count:
			var t: Transform3D = mi.transform*mm.get_instance_transform(i)
			var key := Vector2i((Vector2(t.origin.x,t.origin.z)*100).round())
			if not by_position.has(key): continue
			var entry: Array = by_position[key]
			entry[1].append([mi,i])
			if mi.visibility_range_begin==0:
				body.register([entry[0]],"树",t,_fell_village.bind(entry[1],mm.mesh))

func _fell_village(models: Array,mesh: Mesh) -> Mesh:
	for q in models:
		var mi: MultiMeshInstance3D = q[0]
		if not mi.has_meta("已折树"):
			mi.multimesh = mi.multimesh.duplicate()
			mi.set_meta("已折树",true)
		_fell_poplar(mi.multimesh,q[1],mi.multimesh.get_instance_transform(q[1]).origin)
	return mesh

func _batch_distant_trees() -> void:
	var forest := get_node_or_null("../村子/远树")
	# 无渲染服务器时 MultiMesh 读回的变换全是单位矩阵。
	if not forest or DisplayServer.get_name()=="headless": return
	_village_trees()
	var groups := {}
	for node in forest.get_children():
		if not node is MultiMeshInstance3D: continue
		var mm: MultiMesh = node.multimesh
		if not mm or mm.use_colors or mm.use_custom_data: continue
		var cell := Vector2i(floori(node.position.x / 256.0), floori(node.position.z / 256.0))
		var key := [cell, mm.mesh]
		if not groups.has(key): groups[key] = []
		groups[key].append(node)
	for group: Array in groups.values():
		var first: MultiMeshInstance3D = group[0]
		if group.size()<2:
			first.multimesh = first.multimesh.duplicate()
			_forest_collision(forest,first)
			continue
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = first.multimesh.mesh
		var count := 0
		for tree in group: count += tree.multimesh.instance_count
		batch.instance_count = count
		var local := first.transform.affine_inverse()
		var index := 0
		for tree: MultiMeshInstance3D in group:
			var offset := local * tree.transform
			for i in tree.multimesh.instance_count:
				batch.set_instance_transform(index, offset * tree.multimesh.get_instance_transform(i))
				index += 1
			if tree != first: tree.queue_free()
		first.multimesh = batch
		_forest_collision(forest,first)

func _forest_collision(forest: Node3D,mi: MultiMeshInstance3D) -> void:
	var mm := mi.multimesh
	for i in mm.instance_count:
		var t := mm.get_instance_transform(i)
		Trees.trunk(forest,mi.transform*t,0.2,_fell_poplar.bind(mm,i,t.origin))

func _fell_poplar(mm: MultiMesh,i: int,at: Vector3) -> Mesh:
	mm.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ONE*0.001),at+Vector3.DOWN*50))
	return mm.mesh

# 市区平路的铺装高低不同。只提取普通路面，桥面和护栏已有单独碰撞。
static func street_faces(mesh: Mesh) -> PackedVector3Array:
	var arrays := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var faces := PackedVector3Array()
	for i in range(0, indices.size(), 3):
		var a := indices[i]
		if colors[a].g > 0.5: continue
		var b := indices[i+1]
		var c := indices[i+2]
		var top := maxf(vertices[a].y, maxf(vertices[b].y, vertices[c].y))
		if top <= 0.08 or top >= 0.3: continue
		faces.append(vertices[a])
		faces.append(vertices[b])
		faces.append(vertices[c])
	return faces

func _street_ground(roads: StaticBody3D) -> void:
	var relative := roads.global_transform.affine_inverse() * city.global_transform
	for part: MeshInstance3D in city.get_node("路").get_children():
		if not part.name.begins_with("路"): continue
		if Cover.busy: Cover.pulse()
		var faces := street_faces(part.mesh)
		if faces.is_empty(): continue
		var surface := ConcavePolygonShape3D.new()
		surface.set_faces(faces)
		surface.backface_collision = true
		var shape := CollisionShape3D.new()
		shape.name = part.name
		shape.shape = surface
		shape.transform = relative * part.get_parent().transform * part.transform
		roads.add_child(shape)

func _ready() -> void:
	_batch_distant_trees()
	city.travel = self
	_city_at = city.position
	city.tenants.bind(self)
	RenderingServer.global_shader_parameter_set("detail_origin", city.position)
	_home = player.position
	_home_yaw = player.cam.rotation.y
	_env = day_night.world.environment  # 昼夜 已经换成了副本，改它不动资源文件
	_fog = _env.fog_density
	var air := preload("res://脚本/气象.gd").new()
	air.name = "气象"
	add_child(air)
	var meadow := preload("res://脚本/草甸.gd").new()
	meadow.name = "草甸"
	wild.add_child(meadow)
	meadow.setup(self)
	if not OS.has_feature("mobile"):
		var turf := preload("res://脚本/草坪.gd").new()
		turf.name = "草坪"
		city.add_child(turf)
		var mirror := preload("res://脚本/街上反射.gd").new()
		mirror.name = "街上反射"
		city.add_child(mirror)
		mirror.setup(self)
		turf.setup(self, meadow.layers.filter(func(q): return q.kind == meadow.BLOCK))
	_far = player.cam.far
	_village_circle = [player.center, player.max_radius, player.max_height]
	_bound()
	# 这两个静态体只含地形。市区的碰撞还含桥面，不能整个忽略。
	var village_ground := get_node("../村子/地面/碰撞") as StaticBody3D
	var wild_ground := wild.get_node("碰撞") as StaticBody3D
	village_ground.set_collision_layer_value(4, true)
	wild_ground.set_collision_layer_value(4, true)
	# 公路含高架，单独做碰撞，不能和从高处探测的山地共用第 4 层。
	var roads := StaticBody3D.new()
	roads.name = "公路碰撞"
	roads.collision_layer = 1 | DriveVehicle.ROAD_MASK
	wild.add_child(roads)
	_street_ground(roads)
	terrain = [village_ground, wild_ground, roads]
	var ramp := preload("res://脚本/楔形铲车.gd").new()
	ramp.transform = city.get_node("广场破晓").transform.translated_local(Vector3(0,0,-3.8))
	city.add_child(ramp)
	for part: MeshInstance3D in wild.get_node("公路").get_children():
		var shape := CollisionShape3D.new()
		shape.shape = part.mesh.create_trimesh_shape()
		shape.transform = part.get_parent().transform * part.transform
		roads.add_child(shape)
	for car in get_parent().find_children("*", "DriveVehicle", true, false):
		car.set_terrain(village_ground, wild_ground, roads)
	_floor(false)
	_curtain = ColorRect.new()
	_curtain.color = Color.BLACK
	_curtain.modulate.a = 0.0
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	var layer := CanvasLayer.new()
	layer.layer = 0
	layer.add_child(_curtain)
	add_child(layer)

var terrain := []  ## 只有地形的几个静态体：村子、旷野、公路。新添的车照它们设碰撞例外
var quick := true  ## 人生模式里关掉一键直达，出门要自己走或坐车

func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo: return
	if not quick and e.physical_keycode in [KEY_G, KEY_J, KEY_K, KEY_B, KEY_U]:
		notice.emit("人生里没有瞬移　按 Tab 出门上学或回家，按 O 坐车")
		return
	if e.physical_keycode == KEY_G: go(not in_city)
	elif e.physical_keycode == KEY_J and house: go(true, house.get_node("家楼下"), "城市的家　枕川东北　乘电梯上 13 层")
	elif e.physical_keycode == KEY_K: go(true, city.get_node("星河中学/校门口"), "星河中学")
	elif e.physical_keycode == KEY_B: go(true, city.get_node("星河高级中学/校门口"), "星河高级中学　书院西街 10 号")
	elif e.physical_keycode == KEY_U: go(true, city.get_node("星河大学南校区/北门"), "星河大学南校区　北门")

## 一下子进城（true）或回村（false）。spot 是进城落在哪，不给就是新华广场
func go(to_city: bool, spot: Node3D = null, words := "", stop: Node3D = null, caption := "") -> void:
	if _busy or dozing or player.locked: return
	if dream.state != Dream.AWAKE:
		notice.emit("梦里走不到城里")
		return
	_busy = true
	if player.flying: player.set_flying(false)
	player.locked = true
	if not Cover.up(): await _fade(1.0, 0.7)  # 加载幕还盖着就在幕后直接挪过去，不先露一眼村子
	if to_city:
		if _in_village():
			_home = player.global_position
			_home_yaw = player.cam.rotation.y
		_shift(true)
		if stop:
			_rebase(_base_for(city.to_local(stop.global_position)))
			player.global_position = stop.global_position
			player.cam.position = Vector3.ZERO
			player.look_to(stop.global_rotation.y,0.04)
			_bound()
			_surround(true)
			city.follow(player.global_position)
			notice.emit(caption)
			if Cover.up():
				Cover.holding = false
				while Cover.up(): await get_tree().process_frame
			else: await _fade(0.0,.45)
			await get_tree().create_timer(1.65,false).timeout
			await _fade(1.0,.35)
		if spot == null: spot = city.get_node("进城的地方") as Node3D
		_rebase(_base_for(city.to_local(spot.global_position)))
		player.global_position = spot.global_position
		player.look_to(spot.global_rotation.y, 0.06 + spot.global_rotation.x)
	else:
		_shift(false)
		player.global_position = _home
		player.look_to(_home_yaw, 0.0)
	_bound()  # 淡入期间仍在更新人物物理，先切到目的地的活动范围
	_surround(true)
	city.follow(player.global_position)
	await get_tree().create_timer(0.4, false).timeout
	if Cover.up():   # 幕后已经摆好了，掀开就是
		Cover.holding = false
		while Cover.up(): await get_tree().process_frame
	player.locked = false
	_place = ""
	if words: notice.emit(words)
	else: notice.emit("星华广场　身后台阶下是地下街，走到底进地铁　超市和饭店在西南角星华商场　按 N 导航" if to_city else "星兜沟")
	await _fade(0.0, 1.2)
	_busy = false

func _fade(a: float, sec: float) -> void:
	var tw := create_tween()
	tw.tween_property(_curtain, "modulate:a", a, sec)
	await tw.finished

func _flat(p: Vector3) -> Vector2: return Vector2(p.x, p.z)

## 人在村子坐标里的位置，不管现在原点在哪
func where() -> Vector3:
	return player.global_position + origin()

## 现在的原点在村子坐标里的哪儿
func origin() -> Vector3:
	return _city_at + _base if in_city else Vector3.ZERO

func _in_village() -> bool:
	return not in_city and _flat(player.global_position).length() < 1500 and player.global_position.y < 60

func _physics_process(dt: float) -> void:
	if in_city: city.follow(player.global_position)
	if _busy: return
	if dream.state != Dream.AWAKE:  # 梦里只有村子
		_bound()
		return
	var d := _flat(where() - _city_at).length()
	if player.riding == null or wild.is_ancestor_of(player.riding) or city.is_ancestor_of(player.riding):
		if not in_city and d < TO_CITY: _shift(true)
		elif in_city and d > TO_VILLAGE: _shift(false)
		elif in_city: _rebase(_base_for(player.global_position + _base))
	_bound()
	_surround(false)
	_look_t -= dt
	if _look_t < 0:
		_look_t = 0.5
		_tell()

# 北山进入后才放宽移动半径，规划路线时则按终点所在区域判断。
func _awake_radius(town: Vector2) -> float:
	if town.y < -8700 and town.x > -6000 and town.x < 20000:
		return 46000.0
	return 40000.0

func can_navigate_to(p: Vector2) -> bool:
	if dream.state != Dream.AWAKE:
		return p.distance_to(player.center + _flat(origin())) <= player.max_radius
	var town := _flat(_city_at)
	return p.distance_to(town * 0.5) <= _awake_radius(p - town)

# 人能走到多远
func _bound() -> void:
	var asleep := dream.state != Dream.AWAKE
	player.center = _village_circle[0] if asleep else (_flat(_city_at) * -0.5 - _flat(_base) if in_city else _flat(_city_at) * 0.5)
	var town_pos := player.global_position+_base if in_city else Vector3.ZERO
	player.max_radius = _village_circle[1] if asleep else _awake_radius(_flat(town_pos))
	player.max_height = _village_circle[2] if asleep else 4000.0

## 存档用：人在城里还是村里，回村落在哪
func snapshot() -> Dictionary:
	return {"in_city": in_city, "town_home": _home, "town_home_yaw": _home_yaw}

## 读档先 arrange(false) 把村子摆回来，恢复完村里的东西，再按存档里的地方摆好
## 市区坐标 p 的树是不是种在人行道上，见 街道设施.gd
func curb(p: Vector3) -> Array:
	var flow := get_node_or_null("街上")
	return flow.streets.tree_pit(p) if flow and flow.streets.net else []

func arrange(v: bool) -> void:
	_shift(v)

func settle(d: Dictionary) -> void:
	if in_city:
		_rebase(_base_for(player.global_position + _base))
		city.follow(player.global_position)
		var at := city.to_local(player.global_position)
		if player.riding == null and not city.in_shop(at) and not city.tenants.arrive(at): player.global_position = city.to_global(city.outside(at))
	_home = d.town_home
	_home_yaw = d.town_home_yaw
	_place = ""
	_mark = -1
	_bound()
	_surround(true)
	if in_city: city.follow(player.global_position)

# 市区坐标里的 p 处该用哪个原点。两个距离不一样，免得在边上来回换
func _base_for(p: Vector3) -> Vector3:
	for place: Node3D in [birth_home, house]:
		if place == null: continue
		var at := Vector3(place.position.x, 0, place.position.z)
		if _flat(p - at).length() < (OFF_HOUSE if _base == at else TO_HOUSE): return at
	# 远郊工作区沿用住宅同样的原点滞回，近处交互避免大坐标抖动。
	for unit in city.units:
		if not unit.has_meta("远郊行业原点"): continue
		var at := Vector3(unit.position.x,0,unit.position.z)
		if _flat(p-at).length() < (OFF_HOUSE if _base==at else TO_HOUSE): return at
	# 走进哪栋离得远的楼，也把原点挪过去
	var far: Vector3 = city.tenants.anchor
	if far.is_finite() and _flat(p - far).length() < (OFF_HOUSE if _base == far else TO_HOUSE): return far
	return Vector3.ZERO

# 人在城里时，把原点挪到市区坐标的 to 处
func _rebase(to: Vector3) -> void:
	if to == _base: return
	player.global_position += _base - to
	_base = to
	city.position = -to
	wild.position = -_city_at - to
	RenderingServer.global_shader_parameter_set("detail_origin", city.position)

## 存档记市区坐标，跟原点挪没挪过无关
func saved_position() -> Vector3:
	if in_city and city.park and city.park.ride: return city.park.safe_spot()
	# 实际轨道列车/飞机自己负责返回最近或目的站的安全市区局部坐标。
	# 普通步行、乘公交、驾车仍走旧保存坐标；为空或非有限坐标时绝不覆盖它。
	if in_city:
		for transit in get_tree().get_nodes_in_group("passenger_transit"):
			if not is_instance_valid(transit) or not city.is_ancestor_of(transit) or not transit.has_method("safe_saved_position"): continue
			var spot: Variant = transit.safe_saved_position()
			if spot is Vector3 and spot.is_finite(): return spot
	return player.global_position + _base + Vector3.UP * player.sunk

# 换原点。只挪位置，速度和视线不变
func _shift(v: bool) -> void:
	if v == in_city: return
	_rebase(Vector3.ZERO)
	in_city = v
	if not v: city.unload_details()
	player.global_position += -_city_at if v else _city_at
	city.position = Vector3.ZERO if v else _city_at
	RenderingServer.global_shader_parameter_set("detail_origin", city.position)
	wild.position = -_city_at if v else Vector3.ZERO
	for n in village:
		if v: get_parent().remove_child(n)
		else: get_parent().add_child(n)
	_floor(v)
	moved.emit(v)

# 平地有多高：城里踩在路面上，村里略低一点，不和村子自己的地面打架
func _floor(v: bool) -> void:
	(wild.get_node("碰撞/平地") as CollisionShape3D).shape.plane = Plane(Vector3.UP, 0.08 if v else -0.05)

# 雾、能看多远、影子、天边的灯火，都跟着人离村子和城多远慢慢变
## p（当前原点下的坐标）在不在城里哪间屋子里
func indoors(p: Vector3) -> bool:
	if not in_city: return false
	return house != null and house.indoors(p) or birth_home != null and birth_home.indoors(p) or hospital != null and hospital.indoors(p) or city.tenants.indoors(city.to_local(p)) or city.station != null and city.station.indoors(city.to_local(p))

func _surround(now: bool) -> void:
	var p := _flat(where())
	var away := smoothstep(700, 4500, p.length())
	var up := clampf(player.global_position.y / 2500.0, 0, 1)  # 飞得高，空气清
	_env.fog_density = lerpf(_fog, open_fog * (1.0 - 0.55 * up), away)
	var haze := 0.013*day_night.sky_state.x + 0.0035*day_night.sky_state.y + 0.004*day_night.snowfall
	_env.fog_density += (haze + 0.00024*day_night.climate.w) * (1.0 - 0.85*up)
	_env.fog_density *= day_night.fog_scale
	player.cam.far = lerpf(_far, open_far, away)
	var to := _flat(_city_at) - p
	var town := 1.0 - smoothstep(9000, 16000, to.length())
	var reach := 45.0 if indoors(player.global_position) else day_night.shadow_distance * lerpf(1.0, (city_shadow + 3200.0 * up) / 72.0, town)
	day_night.set_shadow_reach(reach)
	day_night.set_town(town)
	crickets.stream_paused = town > 0.5
	# 天空一改就要重算照到地上的光，变够多了才改
	var near := 1.0 - smoothstep(5000, 22000, to.length())
	var dir := to.normalized()
	if now or absf(near - _near) > 0.03 or (near < 1 and dir.dot(_toward) < 0.9995):
		_near = near
		_toward = dir
		_env.sky.sky_material.set_shader_parameter("city_near", near)
		_env.sky.sky_material.set_shader_parameter("city_dir", dir)

# 路过哪个村子就说哪个村子；远了报一声还有多少公里
func _tell() -> void:
	var p := _flat(where())
	var d := p.distance_to(_flat(_city_at))
	if p.length() < 1700 or d < 9000:
		_mark = -1
		_place = ""
		return
	var best := ""
	if player.global_position.y < 500:
		var spots: PackedVector2Array = wild.get_meta("spots")
		var near := 420.0
		for i in spots.size():
			if spots[i].distance_to(p) < near:
				near = spots[i].distance_to(p)
				best = wild.get_meta("names")[i]
	var mark := int(d / 5000)
	if best and best != _place: notice.emit(best)
	elif mark != _mark: notice.emit("离星华广场 %d 公里　离星兜沟 %d 公里" % [roundi(d / 1000), roundi(p.length() / 1000)])
	_mark = mark
	_place = best
