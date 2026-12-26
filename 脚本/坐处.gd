extends Node
## 大人把你放进去坐着的地方：澡盆、餐椅。这里管摆在屋里哪儿、怎么坐进去、怎么出来；坐着时做什么在 洗澡.gd、辅食.gd。
## 摆的地方是量出来的：不压地毯，不挡门，家里人哪儿都还走得到；挤不下的人家就不摆。挂在 抱娃.gd 下面，坐标用家里的。
const Story := preload("res://脚本/人生档案.gd")
const Toy := preload("res://脚本/小物件.gd")
const Sound := preload("res://脚本/东院生气.gd")
const CELL := .1

## 盆、椅子本身：你在地上或者怀里拍一拍，大人就明白了
class Prop extends StaticBody3D:
	var seat
	func can_use() -> bool: return seat.offer() != ""
	func prompt() -> String: return seat.offer()
	func use() -> void: seat.pat()

## 坐着时眼前按得到的：水面、勺子、碗
class Mark extends Node3D:
	var words := Callable()
	var act := Callable()
	func prompt() -> String: return words.call()
	func use() -> void: act.call()

var nurse
var life
var house
var home: Node3D
var player: Player
var hands
var title := ""              # 澡盆、餐椅
var young := 0.0             # 几岁起用得着
var half := Vector2.ONE * .25   # 占地的一半：横着、竖着
var gap := .25               # 大人离盆沿、椅子多远
var back := 0.0              # 坐得离正中往后多少
var prop: Prop = null
var on := false              # 你正坐在里头
var side := Vector3.ZERO     # 大人在哪儿伺候

var _cells: Array[Vector2i] = []
var _alone := 0.0
var _kick := 0.0
var _turn_in := 0.0           # 刚放进来，身子还在转正
var _noise := AudioStreamPlayer3D.new()
static var _sounds := {}
static var _spill: StandardMaterial3D
var _spots := []             # 地上的水、洒出来的饭：[网格, 还留几秒, 一共几秒, 颜色]

func setup(owner_nurse) -> void:
	nurse = owner_nurse
	life = nurse.life
	house = nurse.house
	home = nurse.home
	player = nurse.player
	hands = nurse.hands
	name = title
	_noise.unit_size = 3
	_noise.max_distance = 25

func _exit_tree() -> void:
	if on and is_instance_valid(player):
		player.held = false
		on = false
	if is_instance_valid(_noise) and not _noise.is_inside_tree(): _noise.free()

# ───────── 各家自己填的 ─────────
func build() -> void: pass
func offer() -> String: return ""
func pat() -> void: pass
func aim() -> Node3D: return null
func seated(_dt: float) -> void: pass
func around(_dt: float) -> void: pass
func step(_p, _what: Array, _dt: float) -> bool: return false
func help() -> Dictionary: return {}
func babble() -> bool: return false
func got_in() -> void: pass
func got_out() -> void: pass
func seat_y() -> float: return .05
func rank(_at: Vector3) -> float: return 0.0

# ───────── 摆在哪儿 ─────────
func lay() -> void:
	leave()
	_clear()
	if not life.active() or not life.s.alive or life.years() < young or life.years() >= 3: return
	var found := _find()
	if found.is_empty(): return
	prop = Prop.new()
	prop.seat = self
	prop.name = title
	prop.collision_layer = 3
	prop.collision_mask = 0
	prop.position = found[0]
	prop.rotation.y = found[1]
	side = found[2]
	home.add_child(prop)
	_occupy()
	build()
	prop.add_child(_noise)
	home.light.indoors(prop)

func _clear() -> void:
	for c in _cells: home.grid.set_point_solid(c, false)
	_cells.clear()
	for q in _spots: if is_instance_valid(q[0]): q[0].queue_free()
	_spots.clear()
	if _noise.get_parent(): _noise.get_parent().remove_child(_noise)
	if is_instance_valid(prop): prop.queue_free()
	prop = null

func _region(at: Vector3, box: Vector2, grow: float) -> Rect2i:
	var a := Vector2i(ceili((at.x - box.x - grow) / CELL), ceili((at.z - box.y - grow) / CELL))
	var b := Vector2i(floori((at.x + box.x + grow) / CELL), floori((at.z + box.y + grow) / CELL))
	return Rect2i(a, b - a + Vector2i.ONE).intersection(home.grid.region)

func _box(yaw: float) -> Vector2: return half if absf(cos(yaw)) > .5 else Vector2(half.y, half.x)

func _occupy() -> void:
	var r := _region(prop.position, _box(prop.rotation.y), .17)
	for x in range(r.position.x, r.end.x):
		for z in range(r.position.y, r.end.y):
			var c := Vector2i(x, z)
			if not home.grid.is_point_solid(c):
				home.grid.set_point_solid(c)
				_cells.append(c)

## 返回 [放哪儿, 朝哪边, 大人站哪儿]，挤不下是空的
func _find() -> Array:
	var d: float = home.plan.d
	var list := []
	var x: float = home.plan.x0 + .3
	while x < home.plan.x1 - .3:
		var z := .3
		while z < d - .3:
			for k in 4:
				var yaw := k * PI / 2
				var at := Vector3(snappedf(x, .05), 0, snappedf(z, .05))
				if _fits(at, yaw): list.append([rank(at) + .02 * k, at, yaw])
			z += .1
		x += .1
	list.sort_custom(func(a, b): return a[0] < b[0])
	for q in list.slice(0, 400):
		var ahead := Vector3(-sin(q[2]), 0, -cos(q[2]))
		var stand: Vector3 = q[1] + ahead * (half.y + gap)
		var region := _region(q[1], _box(q[2]), .17)
		var c: Vector2i = home._cell(stand)
		if region.has_point(c) or home.grid.is_point_solid(c): continue
		if _open_still(region, c): return [q[1], q[2], Vector3(c.x * CELL, 0, c.y * CELL)]
	return []

func _fits(at: Vector3, yaw: float) -> bool:
	var box := _box(yaw)
	# 地毯留着玩，家门口、灶台边、摇篮跟前留着走
	if absf(at.x) < 1.3 + box.x and at.z + box.y > 1.3 and at.z - box.y < 3.4: return false
	if absf(at.x) < .75 + box.x and at.z + box.y > home.plan.d - 1.5: return false
	var stove: Vector3 = home.spots["灶台"].look
	if Vector2(at.x - stove.x, at.z - stove.z).length() < 1.25: return false
	if absf(at.x - home.crib.position.x) < .5 + box.x and absf(at.z - home.crib.position.z) < .8 + box.y: return false
	var r := _region(at, box, -.12)
	for x in range(r.position.x, r.end.x):
		for z in range(r.position.y, r.end.y):
			if home.grid.is_point_solid(Vector2i(x, z)): return false
	return r.size.x > 0 and r.size.y > 0

## 占了这一块以后，从家门口照样走得到每个地方
func _open_still(region: Rect2i, stand: Vector2i) -> bool:
	var from: Vector2i = home._cell(home.floor_near(Vector3(0, 0, home.plan.d - .8)))
	var need := {stand:true}
	for k in home.spots:
		if home.spots[k].at.y < 1: need[home._cell(home.spots[k].at)] = true
	for c in need: if region.has_point(c): return false
	var seen := {from:true}
	var todo: Array[Vector2i] = [from]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		need.erase(c)
		if need.is_empty(): return true
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + way
			if seen.has(n) or region.has_point(n) or not home.grid.is_in_boundsv(n) or home.grid.is_point_solid(n): continue
			seen[n] = true
			todo.append(n)
	return false

func solid(size: Vector3, at: Vector3) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.position = at
	prop.add_child(shape)

func part(s: Shaper, parent: Node3D = null) -> MeshInstance3D:
	var q := MeshInstance3D.new()
	q.mesh = s.mesh()
	q.visibility_range_end = 30
	(parent if parent else prop).add_child(q)
	home.light.indoors(q)
	return q

# ───────── 坐进去、出来 ─────────
func ahead() -> Vector3: return -prop.global_basis.z.normalized()   # 你脸朝着的方向（世界坐标）

## 坐直了眼睛在哪儿（世界坐标）
func eye_at() -> Vector3:
	return prop.to_global(Vector3(0, seat_y() + .54 * Story.height(life.s, life.now()), back))

func sit() -> void:
	on = true
	_alone = 0.0
	_kick = 0.0
	_turn_in = .9
	player.held = true
	player._cam_y = eye_at().y - prop.to_global(Vector3(0, seat_y(), 0)).y
	prop.collision_layer = Toy.PILE   # 你坐在里头，镜头和手别给盆沿挡住；东西照样掉不出去
	got_in()
	life.hud._help(10)

## 出来：眼睛先留在原处，接着谁管归谁
func leave() -> void:
	if not on: return
	on = false
	var eye := player.eye()
	player.held = false
	if is_instance_valid(prop): prop.collision_layer = 3
	life._apply_age()
	player.global_position = eye - Vector3.UP * player._cam_y
	got_out()
	life.hud._help(6)

## 没人抱，自己到了 at（家里坐标）：读档、换地方、翻出来
func leave_to(at: Vector3) -> void:
	if not on: return
	var eye := player.eye()
	leave()
	player.global_position = home.to_global(home.floor_near(at) + Vector3.UP * .03)
	player._slip = eye - player.eye()

func tick(dt: float) -> void:
	for i in range(_spots.size() - 1, -1, -1):
		var q: Array = _spots[i]
		q[1] -= dt
		if q[1] <= 0:
			q[0].queue_free()
			_spots.remove_at(i)
		else: q[0].transparency = 1.0 - minf(1, q[1] / 6.0)
	if not is_instance_valid(prop): return
	around(dt)
	if not on: return
	if nurse.who == null:   # 跟前没人了，总得有人来抱你出去
		_alone += dt
		if _alone > 4:
			_alone = 0.0
			var p = nurse._nearest(INF)
			if p != null: nurse._come(p)
	_turn_in = maxf(0, _turn_in - dt)
	player.carried(eye_at(), angle_difference(player._yaw, prop.global_rotation.y) * (1 - exp(-dt * 6)) if _turn_in > 0 else 0.0, dt)
	player.body_yaw = prop.global_rotation.y   # 坐在里头身子朝前，头随便转
	_kick = _kick + dt if player._key(KEY_S) + player._key(KEY_DOWN) > 0 else 0.0
	seated(dt)

## 正闹着要出去
func fussing() -> bool: return _kick > .45

func facing(at: Vector3, off: float, far: float) -> bool:
	var to := at - player.cam.global_position
	return to.length() < far and to.angle_to(-player.cam.global_basis.z) < off

## 闲着能来伺候你的；抱着你的那位优先
func helper():
	if nurse.held: return nurse.who if nurse.steps and nurse.steps[0][0] == "歇" else null
	if nurse.who != null: return null
	return nurse._nearest_of(nurse._awake().filter(func(q): return q.act in nurse.PLAYFUL + ["吃饭", "洗碗"]))

func patted() -> bool:
	return is_instance_valid(prop) and not on and hands.grasp == null and (nurse.held and nurse.steps and nurse.steps[0][0] == "歇" or not player.held and not player.lying and not player.locked and nurse.who == null and prop.global_position.distance_to(player.global_position) < 1.0)

## 怀里的你也够得着拍
func reach_out(high: float) -> Node3D:
	return prop if nurse.held and patted() and offer() and facing(prop.to_global(Vector3(0, high, 0)), .4, 1.7) else null

# ───────── 声音、洒在地上的 ─────────
func play(kind: String, pitch := 1.0, loud := 0.0) -> void:
	if not _noise.is_inside_tree(): return
	_noise.stream = _sound(kind)
	_noise.pitch_scale = pitch
	_noise.volume_db = loud
	_noise.play()

static func _sound(kind: String) -> AudioStreamWAV:
	if _sounds.has(kind): return _sounds[kind]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var out := PackedFloat32Array()
	var low := 0.0
	var n: int = {"水":9000, "咚":5000, "倒":16000, "碗":6000}[kind]
	for i in n:
		var u := float(i) / n
		var s := i / 16000.0
		match kind:
			"水":
				low = lerpf(low, rng.randf_range(-1, 1), lerpf(.6, .12, u))
				out.append(low * exp(-u * 5) + .25 * sin(TAU * (340 + 500 * u) * s) * exp(-pow((u - .45) * 9, 2)))
			"倒":
				low = lerpf(low, rng.randf_range(-1, 1), .22)
				out.append(low * (.7 + .3 * sin(s * 60)) + .12 * sin(TAU * (420 + 130 * sin(s * 37)) * s))
			"咚": out.append(sin(TAU * 150 * s) * exp(-u * 9) + .4 * sin(TAU * 327 * s) * exp(-u * 16))
			"碗": out.append((sin(TAU * 1450 * s) + .6 * sin(TAU * 2310 * s)) * exp(-u * 11))
	_sounds[kind] = Sound._pack(out, 16000, kind == "倒")
	return _sounds[kind]

## 一摊：at 是家里坐标，贴着地；host 给了就贴在它上头（用它的坐标）
func blot(at: Vector3, size: float, tint: Color, sec: float, host: Node3D = null) -> void:
	if _spots.size() > 46:
		_spots[0][0].queue_free()
		_spots.pop_front()
	if _spill == null:
		_spill = StandardMaterial3D.new()
		_spill.vertex_color_use_as_albedo = true
		_spill.vertex_color_is_srgb = true
		_spill.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_spill.roughness = .12
	var verts := PackedVector3Array([Vector3.ZERO])
	var colors := PackedColorArray([tint])
	var norms := PackedVector3Array([Vector3.UP])
	var index := PackedInt32Array()
	var turn := randf() * TAU
	for i in 18:
		var a := TAU * i / 18
		var r := size * (.78 + .16 * sin(a * 3 + turn) + .1 * sin(a * 5 - turn * 2))
		verts.append(Vector3(cos(a) * r, -.0008, sin(a) * r))
		colors.append(Color(tint, tint.a * .75))
		norms.append(Vector3.UP)
		index.append_array([0, 1 + i, 1 + (i + 1) % 18])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _spill)
	var q := MeshInstance3D.new()
	q.mesh = mesh
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(host if host else home).add_child(q)
	q.position = at if host else Vector3(at.x, .02, at.z)
	home.light.indoors(q)
	_spots.append([q, sec])

## 溅起来的一蓬：水珠、饭点子
func burst(tint: Color, size: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var ball := SphereMesh.new()
	ball.radius = size
	ball.height = size * 2
	ball.radial_segments = 8
	ball.rings = 4
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = .1
	if tint.a < 1: m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ball.material = m
	p.mesh = ball
	p.one_shot = true
	p.emitting = false
	p.explosiveness = .92
	p.lifetime = .75
	p.spread = 38
	p.gravity = Vector3.DOWN * 7
	p.scale_amount_min = .4
	p.scale_amount_max = 1.2
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = .03
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	prop.add_child(p)
	home.light.indoors(p)
	return p
