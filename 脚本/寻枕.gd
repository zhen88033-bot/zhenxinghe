extends Control
## 只管东院这一小段。点位用院子本地坐标，路网和小地图仍用村庄坐标。
## 地图和立体视角共用同一组拐点，来回走、关门或从西院过来时也能重算。

const GATE := Vector2(12.96, 14.0) # 从三轮车旁边的右扇进入
const ENTRY := Vector2(12.96, 15.6)
const FRONT := Vector2(6.5, -8.05)
const INNER := Vector2(4.45, -11.0) # 西间、炕屋两扇内门都在这条横线上
const EAST := Vector2(13.35, -8.05)
const GOLD := Color("ffdb83")
const INK := Color("071529df")
const FONT := preload("res://资源/字体.tres")
var yard: Transform2D
var pillow: Pillow
var entry: Vector2
var point := Vector3.INF
var title := ""
var player: Player
var _bed: Vector2
var _steps := PackedVector2Array()
var _caption := StyleBoxFlat.new()

func setup(world: Travel) -> void:
	player = world.player
	var house := world.get_node("../东院") as Node3D
	pillow = world.get_node("../星河枕")
	yard = Transform2D(-house.rotation.y, Vector2(house.position.x, house.position.z))
	var bed := house.to_local(pillow.global_position)
	_bed = Vector2(bed.x, bed.z)
	entry = yard * ENTRY
	_caption.bg_color = INK
	_caption.set_corner_radius_all(6)
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()

func reset() -> void:
	point = Vector3.INF
	title = ""
	hide()

func _via(local: Vector2, words: String, height := 1.48) -> void:
	var p := yard * local
	if _steps.is_empty():
		title = words
		point = Vector3(p.x, height, p.y)
	_steps.append(p)

# 进入院子后逐段引路。还在院外时，从市区和村庄道路导航到大门外。
func route(here: Vector2) -> PackedVector2Array:
	_steps.clear()
	title = ""
	point = Vector3.INF
	var q := yard.affine_inverse() * here
	if player.riding or player.flying or player.global_position.y > 2.6:
		if q.distance_to(FRONT) < 35:
			var tip := "请先下车步行" if player.riding else "先落地，再步行进屋"
			if player.riding is SkyFalcon: tip = "请先降落离机"
			_via(ENTRY, tip)
		return []
	var in_front := Rect2(0, -14, 18, 24).has_point(q)
	var porch := q.y >= 10 and q.y <= 14.05 and q.x > 10.9 and q.x < 13.7
	var west := Rect2(-19, -7.9, 19, 17.9).has_point(q)
	if not (in_front or porch or west or q.distance_to(ENTRY) < 3.4 and q.y >= 14):
		if q.distance_to(ENTRY) < 36: _via(ENTRY, "绕到东院大门")
		return []
	var rooms := in_front and q.y < FRONT.y
	var kitchen := rooms and q.x >= INNER.x and q.x < 12.45 # 中间屋、后厨和东边的炕屋
	var pantry := rooms and q.x < INNER.x and q.y < -12.1
	if pantry:
		_via(Vector2(4.45,-12.88), "从后洞洞回厨房")
		kitchen = true
	var bedroom := rooms and q.x < INNER.x and not pantry
	if not bedroom:
		if not kitchen:
			if west:
				_via(Vector2(0, 8.34), "两院之间的铁栅门")
				_via(Vector2(1.6, 8.34), "走进东院")
			elif not in_front:
				if not porch: _via(GATE, "东院大门")
				_via(Vector2(GATE.x, 8.8), "沿三轮车右侧进院")
			elif rooms:
				# 洗浴间和两间小卧室先退回客厅，再绕开茶几沙发。
				if q.y < -11.2: _via(Vector2(12.99 if q.x < 14.25 else 14.69 if q.x < 15.99 else 16.43, -10.79), "先从隔间出来")
				if q.x > 13.8: _via(Vector2(EAST.x, -10.79), "沿客厅里侧走")
				_via(EAST, "先从东间出来")
			# 东间门口右手边有板凳，东墙小棚前有长梯，先退到开阔处再拐。
			if q.x > 14.05 and q.y > -7.8 and q.y < -3.9:
				if q.y < -4.9: _via(Vector2(clampf(q.x, 15.3, 17.3), -4.4), "先从小棚出来")
				_via(Vector2(13.4, -4.4), "绕过长梯")
			elif q.x > 12 and q.y < -6.75: _via(Vector2(EAST.x, -6.6), "出门右转")
			# 从窗前、侧屋出来时先退到门外，防止斜穿窗框。
			if rooms or absf(q.x - FRONT.x) > 0.36 and q.y < -3.5:
				_via(Vector2(FRONT.x, -6.55), "北房门前")
			_via(FRONT, "北房中间屋门")
		# 进门直走到玻璃隔断前再左转。后厨先从隔断中间的口子出来，炕屋先走到内门那条横线。
		var turn := FRONT.x
		if kitchen:
			if q.x > 8.45: turn = clampf(q.x, 9.0, 11.3)
			elif q.y < -11.6:
				if absf(q.x - FRONT.x) > 0.15: _via(Vector2(FRONT.x, -12.88), "先从后厨出来")
			else: turn = clampf(q.x, 5.6, 7.1)
		if not kitchen or absf(q.y - INNER.y) > 0.15:
			_via(Vector2(turn, INNER.y), "走到隔断前往左转" if turn < 8 else "从炕屋内门出去")
		_via(INNER, "西间内门")
	if not bedroom or q.distance_to(_bed) > 2.2:
		_via(_bed + Vector2(0.65, -1.42), "西间炕边", 1.14)
	_via(_bed, "星河枕", 0.9)
	var line := PackedVector2Array([here])
	line.append_array(_steps)
	return line

func _process(_dt: float) -> void:
	if visible and not get_tree().paused: queue_redraw()

func _draw() -> void:
	if not point.is_finite() or player.locked: return
	var camera := player.cam
	var local := camera.to_local(point)
	var center := size * 0.5
	var edge := Vector2(center.x - 165, center.y - 165)
	var delta: Vector2
	if local.z < -0.1:
		delta = camera.unproject_position(point) - center
	else:
		delta = Vector2(size.x if local.x >= 0 else -size.x, 0)
	var scale_down := maxf(absf(delta.x / edge.x), absf(delta.y / edge.y))
	var at := center + delta / maxf(1.0, scale_down)
	# 不盖住小地图和下方操作提示。
	if at.x > size.x - 380 and at.y < 370: at.x = size.x - 380
	var offscreen := scale_down > 1.0
	var distance := player.eye().distance_to(point)
	var text := title + ("   %.0f 米" % distance if distance >= 2.5 else "")
	var width := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	var pos := (at - Vector2(width / 2, 24)).round()
	draw_style_box(_caption, Rect2(pos - Vector2(10, 21), Vector2(width + 20, 30)))
	draw_string(FONT, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, GOLD)
	draw_circle(at, 13, INK, true, -1, true)
	draw_arc(at, 12, 0, TAU, 36, GOLD, 1.4, true)
	var points := PackedVector2Array()
	if offscreen:
		for v in [Vector2(8, 0), Vector2(-5, 7), Vector2(-2, 0), Vector2(-5, -7)]:
			points.append(at + v.rotated(delta.angle()))
	else:
		for i in 8: points.append(at + Vector2.UP.rotated(i * PI / 4) * (9 if i % 2 == 0 else 3))
	draw_colored_polygon(points, GOLD)
