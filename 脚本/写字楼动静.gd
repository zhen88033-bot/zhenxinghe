extends Node3D
## 写字楼里会动的：屏幕跟着人亮灭、灯按钟点和有没有人开关、卷帘、闸机的玻璃翅、挂钟、打印机、咖啡的热气，还有坐下起身。
## 挂在 写字楼.gd 底下，坐标一样。换了楼层，clear() 掉楼上那些，大堂的留着。
const Art := preload("res://脚本/写字楼陈设.gd")
const Spot := preload("res://脚本/人生互动.gd")
const STEP := .25          # 隔多久看一回谁坐在哪，秒
const OPEN := 7.2          # 楼里几点开灯
const SHUT := 21.5         # 几点以后哪边有人才亮哪边
const LINGER := 20.0       # 人走开多久灯才灭，秒
var tower: Node3D
var gates := []            # [玻璃翅, 往哪边收]
var _pass := [0.0, 0.0, 0.0, 0.0]   # 四道闸机各开了几成
var hands := []            # [时针, 分针, 差几个钟头, 哪层]
var zones := []            # 楼上四片灯：{lamps, mesh, k, last}
var manual := -1           # 墙上的开关：-1 没动过，0 关，1 开
var shows: MultiMesh
var sheets := []           # shows 里每块屏的样子
var _lit := PackedFloat32Array()
var blinds := []           # 四面的卷帘：{mm, base, w, k, to}
var paper: MeshInstance3D  # 打印机正在吐的那张
var steam: Node3D
var brew := 0.0            # 咖啡还要冒几秒
var seat := {}             # 玩家坐在哪：{eye, at, yaw}
var _wait := 0.0
var _clock := 0.0

func clear() -> void:
	stand()
	zones.clear()
	blinds.clear()
	sheets.clear()
	hands = hands.filter(func(h): return h[3] < 0)
	shows = null
	paper = null
	steam = null
	brew = 0.0
	manual = -1

func hour() -> float:
	var t = tower.city.travel
	return t.day_night.hour if t and t.day_night else 12.0

func _player() -> Player: return tower.city.travel.player if tower.city.travel else null

# ───────── 登记 ─────────
func show_screens(parent: Node3D, list: Array) -> void:
	shows = Art.screens(parent, list)
	sheets = list
	_lit.resize(list.size())
	_lit.fill(0.0)

## 卷帘：每面一排，drop 是放下多长
func hang(parent: Node3D, side: int, face: Transform3D, xs: Array, w: float, drops: Array, full: float) -> void:
	var s := Shaper.new()
	s.box(-.5, -1, -.004, .5, 0, .004, Shaper.CLOTH, Color("dcd8cc"))
	s.box(-.5, -1.0, -.012, .5, -.985, .012, Shaper.PLAIN, Color("a9adb0"))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Art.dress(s.mesh())
	mm.instance_count = xs.size()
	var mi := MultiMeshInstance3D.new()
	mi.name = "卷帘%d" % side
	mi.multimesh = mm
	parent.add_child(mi)
	blinds.append({mm = mm, face = face, xs = xs, w = w, base = drops, full = full, k = 0.0, to = 0.0})
	_roll(blinds[-1])

func _roll(b: Dictionary) -> void:   # k：0 各放各的，1 全放下，-1 全收起
	for i in b.xs.size():
		var drop: float = lerpf(b.base[i], b.full if b.k > 0 else 0.0, absf(b.k))
		b.mm.set_instance_transform(i, b.face * Transform3D(Basis.from_scale(Vector3(b.w, maxf(drop, .02), 1)), Vector3(b.xs[i], 0, 0)))

func pull(side: int) -> void:
	Foley.play(_player(), Foley.CLOTH)
	blinds[side].to = -1.0 if blinds[side].to > 0 else 1.0
func pull_words(side: int) -> String: return "收起卷帘" if blinds.size() > side and blinds[side].to > 0 else "放下卷帘"

## 挂钟的两根针，朝 -Z
func add_clock(parent: Node3D, at: Vector3, r: float, shift: float, storey: int) -> void:
	var pair := []
	for q in [[r * .5, .012], [r * .74, .008]]:
		var s := Shaper.new()
		s.box(-q[1], -r * .1, -.003, q[1], q[0], .003, Shaper.PLAIN, Art.INK)
		var mi := s.build("针")
		mi.position = at + Vector3(0, 0, -.038 - .006 * pair.size())
		parent.add_child(mi)
		pair.append(mi)
	hands.append([pair[0], pair[1], shift, storey])

func switch() -> void:
	Foley.play(_player(), Foley.CLICK)
	manual = 0 if _any_on() else 1
	for z in zones: z.last = -99.0

func _any_on() -> bool: return zones.is_empty() or zones.any(func(z): return z.k > .5)
func switch_words() -> String: return "关灯" if _any_on() else "开灯"

# ───────── 每一帧 ─────────
func _process(dt: float) -> void:
	if tower == null: return
	_clock += dt
	var here: Array[Vector3] = []
	for p: Vector3 in tower.callers: here.append(tower.to_local(p))
	# 闸机：人到跟前翅膀才收进机箱
	for i in 4:
		var x := (i - 1.5) * 1.12
		var near := here.any(func(q): return absf(q.x - x) < .5 and absf(q.z - tower.gate_z) < 1.35 and q.y > -.8 and q.y < 2.0)
		var to := 1.0 if near else 0.0
		if _pass[i] == to: continue
		if near and _pass[i] == 0: Foley.play(self, Foley.SCAN, -14.0, 1.1, Vector3(x, 1, tower.gate_z))
		_pass[i] = move_toward(_pass[i], to, dt * 3.4)
		for k in 2:
			var g: Array = gates[i * 2 + k]
			g[0].position.x = g[1] + g[2] * .42 * smoothstep(0, 1, _pass[i])
	for b in blinds:
		if b.k == b.to: continue
		b.k = move_toward(b.k, b.to, dt * .45)
		_roll(b)
	_wait -= dt
	if _wait <= 0:
		_wait = STEP
		_look(here)
	for z in zones:
		var to: float = 1.0 if z.on else 0.0
		if z.k == to: continue
		z.k = move_toward(z.k, to, dt * 2.5)
		z.mesh.set_instance_shader_parameter("glow", lerpf(.03, 1.0, z.k))
		for l in z.lamps:
			l[0].light_energy = l[1] * z.k
			l[0].visible = z.k > 0
	if shows:
		for i in sheets.size():
			var q: Dictionary = sheets[i]
			var to: float = q.get("to", 0.0)
			if _lit[i] == to: continue
			_lit[i] = move_toward(_lit[i], to, dt * 1.8)
			shows.set_instance_custom_data(i, Color(q.kind, q.seed, _lit[i], q.size.x / q.size.y))
	brew = maxf(0, brew - dt)
	if steam: steam.visible = brew > 0
	if paper and paper.visible:
		if fposmod(_clock, 3.2) < dt: Foley.play(paper, Foley.PRINTER, -13.0)
		paper.position.x = paper.get_meta("x") + .3 * smoothstep(0, .75, fposmod(_clock / 3.2, 1.0))
	if seat: _sitting(dt)

func _look(here: Array) -> void:
	var h := hour()
	for q in hands:
		q[0].rotation.z = fposmod(h + q[2], 12.0) / 12.0 * TAU
		q[1].rotation.z = fposmod(h, 1.0) * TAU
	if tower.storey < 0: return
	var y: float = tower.level(tower.storey)
	var up := here.filter(func(q): return absf(q.y - y) < 1.6)
	var work := h > OPEN and h < SHUT
	for i in zones.size():
		if up.any(func(q): return tower.zone_of(Vector2(q.x, q.z)) == i): zones[i].last = _clock
		zones[i].on = manual == 1 or manual != 0 and (work or _clock - zones[i].last < LINGER)
	for i in sheets.size():   # 有人坐着就亮；人刚走开停在锁屏上，过一阵才黑
		var q: Dictionary = sheets[i]
		if q.kind == 11:
			q.to = 1.0 if up.any(func(p): return absf(p.x) < 3.2 and p.z < tower.HALL) else 0.0
			continue
		if up.any(func(p): return Vector2(p.x - q.seat.x, p.z - q.seat.z).length() < .62):
			q.to = 1.0
			q.left = _clock
		elif q.has("left") and _clock - q.left < 45 or h > 8.6 and h < 18.6 and q.seed < .3: q.to = .5
		else: q.to = 0.0
	if paper: paper.visible = up.any(func(p): return Vector2(p.x - tower.printer.x, p.z - tower.printer.z).length() < 1.0)
	if steam and up.any(func(p): return Vector2(p.x - steam.position.x, p.z - steam.position.z).length() < .95): brew = 3.0

# ───────── 坐下 ─────────
## 坐哪儿都一样：迈一步就起身。at 是椅子的地方（y 是那层地面加坐垫比办公椅高多少），look 是朝哪看，out 是起身站到哪
func seat_at(parent: Node3D, at: Vector3, look: Vector3, out: Vector3, words := "坐一会儿") -> void:
	Spot.make(parent, at + Vector3(0, .3, 0), Vector3(.5, .7, .5), words, sit.bind(at, look, out))

func sit(at: Vector3, look: Vector3, out: Vector3) -> void:
	var p := _player()
	if p == null or p.baby or p.locked or p.held or p.riding or p.flying: return
	for q: Vector3 in tower.callers.slice(1): if tower.to_local(q).distance_to(at) < .6: return tower.city.travel.notice.emit("这儿有人")
	var up: float = .47 + p._cam_y * .47
	seat = {eye = at + Vector3.UP * up, out = out, t = 0.0}
	p.held = true
	p.velocity = Vector3.ZERO
	p.sunk = p._cam_y - up
	p.look_to(tower.global_rotation.y + atan2(-(look.x - at.x), -(look.z - at.z)), -.08)
	tower.city.travel.notice.emit("坐下了 · 迈一步就起身")

func stand() -> void:
	if not seat: return
	var p := _player()
	var out: Vector3 = seat.out
	seat = {}
	if p == null: return
	p.held = false
	p.sunk = 0.0
	p.global_position = tower.to_global(out + Vector3.UP * .03)
	p.reset_physics_interpolation()

func _sitting(dt: float) -> void:
	var p := _player()
	seat.t += dt
	if p.locked or not tower.city.travel.in_city: return stand()
	if seat.t > .3 and p._key(KEY_W) + p._key(KEY_S) + p._key(KEY_A) + p._key(KEY_D) + p._key(KEY_SPACE) > 0: return stand()
	p.carried(tower.to_global(seat.eye), 0.0, dt)

func _exit_tree() -> void: stand()
