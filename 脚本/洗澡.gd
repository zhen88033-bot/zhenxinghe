extends "res://脚本/坐处.gd"
## 洗澡：地上真有一只澡盆。大人舀水、把你放进去，蹲在边上给你搓；你拍水、蹬腿，把鸭子按到水底看它蹦出来，溅得一地都是。
## 会爬了还能自己翻出盆沿，湿漉漉地满屋跑，大人拿着毛巾在后头追。不想洗，打挺、哭一声都算数。
const Water := preload("res://着色器/盆水.gdshader")
const SPAN := Vector2(.205, .315)  ## 水面的半宽、半长
const FLOOR := .045
const DEEP := .115                 ## 放满了水多深
const LONG := 80.0                 ## 洗多久水就凉了
const CLIMB := 7.0 / 12            ## 几岁翻得出盆沿
const FLOATS := {"小鸭子":.03, "皮球":.035, "木勺":.006, "积木":.012, "蜡笔":.003, "布老虎":.0, "拖鞋":.01, "摇铃":.004}   ## 浮得起来的，露出水面多少
const DROP := Color(.72, .90, .95, .7)

var full := 0.0              # 水放了几成
var energy := 0.0            # 拍得多起劲
var wet := 0.0               # 身上还湿多久
var soaked := 0              # 溅着大人几回
var flinch := 0.0            # 大人正抹脸
var ducked := 0.0            # 鸭子按在水下多深

var _sheet: MeshInstance3D
var _mat: ShaderMaterial
var _rings := []             # 每圈 [x, z, 过了多久, 多大劲]
var _bursts: Array[CPUParticles3D] = []
var _turn := 0
var _slap := Mark.new()
var _day := -1
var _over := 0.0             # 往盆沿上爬了多久
var _paddle := 0.0
var _suds := 0.0
var _print := Vector3.INF
var _foot := 1.0
var _under := {}
var _line := -1

func _init() -> void:
	title = "澡盆"
	young = .16
	half = Vector2(.27, .38)
	back = .15
	_slap.words = func() -> String: return "拍水"
	_slap.act = slap
	add_child(_slap)

func rank(at: Vector3) -> float:   # 客厅里最好，离地毯近的先挑；进门直着走的那一溜空出来
	return Vector2(at.x, at.z - 2.4).length() + (3.0 if absf(at.x) > home.block.h else 0.0) + 1.5 * (1 - smoothstep(.55, 1.0, absf(at.x)))

func build() -> void:
	full = 0.0
	wet = 0.0
	_rings.clear()
	_bursts.clear()
	var shade: Color = [Color("e58f9d"), Color("7fb8cf"), Color("e9b95a")][int(life.s.seed) % 3]
	var s := Shaper.quick()
	s.push(Transform3D(Basis.from_scale(Vector3(.70, 1, 1)), Vector3.ZERO))
	s.lathe(Vector3.ZERO, [[0, .0], [.27, .0], [.295, .02], [.345, .215], [.375, .226], [.378, .238], [.37, .246], [.345, .244], [.333, .23], [.283, .055], [.262, FLOOR], [0, FLOOR]], 40, Shaper.GLOSS, shade)
	s.lathe(Vector3.ZERO, [[.3255, .13], [.330, .138], [.3305, .15]], 40, Shaper.GLOSS, Color("fff6e6"))
	s.pop()
	for x in [-1, 1]:   # 盆底两个防滑的小垫
		s.ell(Vector3(.06 * x, FLOOR, .1), Vector3(.045, .003, .07), 14, 5, Shaper.PLAIN, shade.lightened(.45))
	part(s)
	solid(Vector3(.40, FLOOR, .56), Vector3(0, FLOOR / 2, 0))
	for d in [-1, 1]:
		solid(Vector3(.04, .24, .60), Vector3(.235 * d, .12, 0))
		solid(Vector3(.46, .24, .04), Vector3(0, .12, .34 * d))
	_sheet = MeshInstance3D.new()
	_sheet.mesh = _surface()
	_mat = ShaderMaterial.new()
	_mat.shader = Water
	_sheet.material_override = _mat
	_sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sheet.hide()
	prop.add_child(_sheet)
	for i in 3: _bursts.append(burst(DROP, .0075))
	hands._add("小鸭子", prop.position + Vector3.UP * .1)

# 椭圆的一片水，网眼要密，圈才荡得起来
func _surface() -> ArrayMesh:
	var verts := PackedVector3Array([Vector3.ZERO])
	var uv := PackedVector2Array([Vector2.ZERO])
	var norms := PackedVector3Array([Vector3.UP])
	var index := PackedInt32Array()
	for r in range(1, 17):
		for i in 48:
			var way := Vector2(cos(TAU * i / 48), sin(TAU * i / 48)) * r / 16.0
			verts.append(Vector3(way.x * SPAN.x, 0, way.y * SPAN.y))
			uv.append(way)
			norms.append(Vector3.UP)
			var a := 1 + (r - 1) * 48 + i
			var b := 1 + (r - 1) * 48 + (i + 1) % 48
			if r == 1: index.append_array([0, a, b])
			else: index.append_array([a - 48, a, b, a - 48, b, b - 48])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func duck():
	for t in hands.toys: if t.title == "小鸭子": return t
	return null

func surf() -> float: return FLOOR + DEEP * full

# ───────── 叫大人来洗 ─────────
func offer() -> String: return "拍拍澡盆" if patted() else ""

func pat() -> void:
	if not patted(): return
	play("咚", randf_range(.9, 1.15))
	var p = helper()
	if p == null: return nurse._say("澡盆咚咚地响，这会儿没人腾得出手", 5, 3)
	invite(p, "%s：想洗澡澡啦？好，给你放水" % nurse.NAMES[p.who])

func invite(p, words: String) -> void:
	_day = life.day.date
	var rest: Array = [["到", side], ["放", "澡盆"], ["洗"]]
	if nurse.held:
		nurse._say(words, 0, 3)
		nurse._then((([["站"]] if p.ease > 0 else []) as Array) + [["到", side], ["放水"], ["放", "澡盆"], ["洗"]])
	else: nurse._start(p, words, [["起"], ["到", side], ["放水"], ["来"], ["抱"]] + rest)

## 晚饭后，闲着的大人自己会张罗；一天一回，不想洗打挺就算了
func around(dt: float) -> void:
	_waves(dt)
	_float(dt)
	_drip(dt)
	energy = maxf(0, energy - dt * .5)
	flinch = maxf(0, flinch - dt)
	_suds = move_toward(_suds, 0, dt * .012)
	if on or nurse.who != null or nurse._rest > 0 or player.held or _day == life.day.date or life.years() > 1.5: return
	if life.day.hour < 18.8 or life.day.hour > 20.2 or not life.at_home() or hands.grasp != null or nurse.first.mode: return
	if full > .05: return
	var p = helper()
	if p != null: invite(p, "%s挽起袖子：水兑好了，洗澡澡喽" % nurse.NAMES[p.who])

# ───────── 水 ─────────
func _waves(dt: float) -> void:
	_sheet.visible = full > .02
	if not _sheet.visible: return
	_sheet.position.y = surf()
	# 盆往下收口，水浅了面也小
	_sheet.scale = Vector3(lerpf(.86, 1, full), 1, lerpf(.86, 1, full))
	for i in range(_rings.size() - 1, -1, -1):
		_rings[i][2] += dt
		if _rings[i][2] > 2.2: _rings.remove_at(i)
	var list := PackedVector4Array()
	list.resize(8)
	for i in mini(8, _rings.size()): list[i] = Vector4(_rings[i][0], _rings[i][1], _rings[i][2], _rings[i][3])
	_mat.set_shader_parameter("rings", list)
	_mat.set_shader_parameter("suds", _suds)

func ripple(at: Vector3, force: float) -> void:
	if _rings.size() >= 8: _rings.pop_front()
	_rings.append([at.x, at.z, 0.0, force])

## 溅起来：at、way 都用盆的坐标
func splash(at: Vector3, way: Vector3, force: float) -> void:
	ripple(at, force)
	var b := _bursts[_turn % _bursts.size()]
	_turn += 1
	b.position = Vector3(at.x, surf(), at.z)
	b.amount = 10 + int(46 * force)
	b.direction = (way * .8 + Vector3.UP).normalized()
	b.initial_velocity_min = .5 + force * .6
	b.initial_velocity_max = 1.1 + force * 1.9
	b.restart()

## 水面上你看着的那一点（盆的坐标）；没看着水就是空的
func watched() -> Vector3:
	var eye := prop.to_local(player.cam.global_position)
	var look := (prop.global_basis.inverse() * -player.cam.global_basis.z).normalized()
	if look.y > -.08: return Vector3.INF
	var at := eye + look * ((surf() - eye.y) / look.y)
	var v := Vector2(at.x / SPAN.x, at.z / SPAN.y)
	if v.length() > 1.45: return Vector3.INF
	v = v.limit_length(.82)
	return Vector3(v.x * SPAN.x, surf(), v.y * SPAN.y)

func aim() -> Node3D:
	if on: return _slap if hands.grasp == null and full > .2 and watched().is_finite() else null
	return reach_out(.2)

## 拍一下：连着拍越溅越高，朝着谁拍就溅谁一脸
func slap() -> void:
	var at := watched()
	if not on or not at.is_finite(): return
	energy = minf(1, energy + .3)
	var force := .3 + .7 * energy
	var way := (prop.global_basis.inverse() * -player.cam.global_basis.z).slide(Vector3.UP).normalized()
	splash(at, way, force)
	play("水", randf_range(.85, 1.2) + .2 * (1 - force), lerpf(-10, 0, force))
	player.life.change(5, 1.0)
	for toy in hands.toys:
		var v := prop.to_local(toy.global_position) - at
		if inside(toy) and not toy.freeze: toy.linear_velocity += prop.global_basis * (v.slide(Vector3.UP).normalized() * .5 + Vector3.UP * .5) * force
	if force < .55: return
	full = maxf(.55, full - .012)
	var out := prop.to_global(at + way * randf_range(.45, .8))
	blot(home.to_local(out), randf_range(.05, .11), Color(.62, .74, .78, .34), 45)
	var p = nurse.who
	if p == null: return
	var to: Vector3 = (home.to_global(p.at) - player.eye()).slide(Vector3.UP)
	if absf(to.signed_angle_to((-player.cam.global_basis.z).slide(Vector3.UP), Vector3.UP)) > .7 or flinch > 0: return
	flinch = 1.6
	soaked += 1
	var me: String = nurse.NAMES[p.who]
	var words: Array = [["%s抹了一把脸：哎哟，给我也洗上了", "%s眯着一只眼笑：好哇，你拍我是不是", "%s的袖子全湿了：这到底是谁洗澡呀"], ["%s：哈哈哈，再来！再来一下！", "%s撩起一点水弹回来：看招", "%s扭头喊：快来看，家里下雨啦"], ["%s：哎，水都到地板上去了", "%s擦擦眼镜片上的水：劲儿不小", "%s：牛顿也没你会做实验"], ["%s：祖宗哎，刚拖的地！", "%s一边抹脸一边找抹布", "%s：轻点轻点，楼下该漏水了"]][nurse.Plan._trait(life.s, p.who)]
	nurse._say(words[(soaked - 1) % words.size()] % me, 0, 3)
	if soaked <= 3: nurse._warm(p.who, 1)
	if life.s.has("splash"): return
	life.s.splash = true
	player.life.change(5, 8)
	Story.remember(life.s, life.day.date, "我在澡盆里一巴掌拍下去，溅了%s一脸，我们俩都笑了。" % me)

func inside(toy) -> bool:
	var v := prop.to_local(toy.global_position)
	return absf(v.x) < SPAN.x + .04 and absf(v.z) < SPAN.y + .04 and v.y > -.02 and v.y < .4

## 浮起来、沉下去。按到水底再松手，浮得起来的会蹦一下
func _float(dt: float) -> void:
	if full < .05: return
	dt = minf(dt, .03)
	for toy in hands.toys:
		if not is_instance_valid(toy) or not inside(toy): continue
		var y := prop.to_local(toy.global_position).y
		if toy.freeze:
			if toy == hands.grasp and FLOATS.has(toy.title) and y < surf() - .02: _under[toy] = surf() - y
			continue
		var r: float = Toy.KINDS[toy.title][0].y * .5
		var deep: float = surf() + r - y          # 底下泡着多深
		if deep <= 0: continue
		var v: Vector3 = toy.linear_velocity
		if v.y < -.7: splash(prop.to_local(toy.global_position), Vector3.ZERO, clampf(-v.y * .25, .15, .6))
		if FLOATS.has(toy.title):
			var line: float = surf() + FLOATS[toy.title]
			v.y += (9.8 + clampf((line - y) * 130, -9.8, 14)) * dt
			v *= exp(-dt * 9)
			v += Vector3(sin(life.now() * 9000 + y), 0, cos(life.now() * 7000)) * .02 * dt
			toy.angular_velocity = toy.angular_velocity * exp(-dt * 5) + toy.global_basis.y.cross(Vector3.UP) * 14 * dt
			if _under.has(toy) and y > surf() - .015:
				var from: float = _under[toy]
				_under.erase(toy)
				if from > .035:
					v.y = 1.0 + 5 * from
					splash(prop.to_local(toy.global_position), Vector3.ZERO, .5)
					play("水", 1.35, -6)
					nurse._say("%s“啵”地一下从水里蹦了出来！" % toy.title, 8, 2.5)
					player.life.change(5, 3)
		else: v *= exp(-dt * 7)
		toy.sleeping = false
		toy.linear_velocity = v

# ───────── 坐在盆里 ─────────
func seat_y() -> float: return FLOOR

func got_in() -> void:
	soaked = 0
	_over = 0.0
	_line = -1
	splash(Vector3(0, 0, back), Vector3.ZERO, .45)
	play("水", .8, -4)
	var it = duck()
	if it != null and it != hands.grasp and not inside(it):
		it.away = 0.0
		it.show()
		it.put(prop.to_global(Vector3(.06, .3, -.16)))
	nurse._say("水暖乎乎的，漫到了肚子上。看着水面按 E 就拍一下" + ("；按住 W 能翻出去" if life.years() >= CLIMB else ""), 300, 6)

func got_out() -> void:
	wet = 22.0
	_print = Vector3.INF
	energy = 0.0

func help() -> Dictionary:
	var r := {"E":"拍水、抓东西", "A D":"蹬腿"}
	if life.years() >= CLIMB: r["按住 W"] = "翻出盆去"
	return r.merged({"按住 S":"不洗了", "按住空格":"哭"})

func seated(dt: float) -> void:
	_paddle -= dt
	var kick: float = player._key(KEY_A) + player._key(KEY_D) + player._key(KEY_LEFT) + player._key(KEY_RIGHT)
	var push: bool = player._key(KEY_W) + player._key(KEY_UP) > 0
	if life.years() < CLIMB and push: kick = 1.0
	if kick > 0 and _paddle <= 0 and full > .2:
		_paddle = .34
		_foot = -_foot
		splash(Vector3(.06 * _foot, 0, -.13), Vector3.FORWARD * .3, .3)
		play("水", randf_range(1.1, 1.4), -13)
	_over = _over + dt if push and life.years() >= CLIMB else maxf(0, _over - dt * 2)
	if _over > .15: nurse._say("你扒住盆沿，一条腿往外够……", 25, 2)
	if _over > 1.1: climb_out()

## 自己翻出去，湿漉漉地爬走
func climb_out() -> void:
	_over = 0.0
	var way := (-player.cam.global_basis.z).slide(Vector3.UP).normalized()
	var best := Vector3.INF
	for k: float in [0.0, .6, -.6, 1.2, -1.2, 1.9, -1.9, PI]:   # 看着哪边就从哪边翻，那边是墙就换一边
		var at: Vector3 = home.to_local(prop.global_position + way.rotated(Vector3.UP, k) * .62)
		var q: Vector3 = home.floor_near(at)
		if Vector2(q.x - at.x, q.z - at.z).length() < .26 and (nurse.who == null or q.distance_to(nurse.who.at) > .35):
			best = q
			break
	if best == Vector3.INF: return nurse._say("这边翻不出去", 6, 2)
	splash(Vector3(0, 0, 0), Vector3.ZERO, .6)
	play("水", .75)
	leave_to(best)
	player.life.change(5, 5)
	var p = nurse.who
	if p == null: return
	nurse._say("扑通，你翻出来了，拖着一溜水往外跑。%s抓起毛巾：哎！身上还湿着呢！" % nurse.NAMES[p.who], 0, 4)
	nurse._then([["应", 1.6], ["追"], ["抱"], ["擦"]] + _after(p))
	if life.s.has("fled"): return
	life.s.fled = true
	Story.remember(life.s, life.day.date, "澡洗到一半，我翻出澡盆就跑，%s举着毛巾追了我一屋子。" % nurse.NAMES[p.who])

## 身上还滴着水：爬过、走过的地方留一溜印子
func _drip(dt: float) -> void:
	if wet <= 0 or on: return
	wet -= dt
	if player.held or player.lying or not life.at_home(): return
	var you: Vector3 = nurse._you()
	if you.y > .3 or _print.is_finite() and _print.distance_to(you) < .17: return
	if _print.is_finite():
		_foot = -_foot
		var way := (you - _print).slide(Vector3.UP).normalized()
		blot(you + way.cross(Vector3.UP) * .06 * _foot, .035 * clampf(wet / 12, .4, 1), Color(.58, .68, .72, .32), 30)
	_print = you

func _after(p) -> Array:
	var bed: bool = player.crawling and life.years() < CLIMB or life.day.hour > 20.4 or life.day.hour < 6
	return [["到", home.spots["摇篮"].at if bed else home.floor_near(nurse.RUG)], ["放", "摇篮" if bed else ""], ["到", side], ["倒水"]]

# ───────── 大人这边 ─────────
func _kneel(p, dt: float, down := 1.0) -> void:
	house._turn(p, prop.position, dt)
	nurse._idle_pose(p)
	p.actor.squat(1.3 * down)
	p.actor.position.y += p.at.y + .018 * down
	p.actor.bend(-.42 * down)
	p.actor.head.rotation.x = -.18

func step(p, what: Array, dt: float) -> bool:
	var t: float = nurse.t
	var a: Node3D = p.actor
	match what[0]:
		"放水":
			if not is_instance_valid(prop):
				nurse._next()
				return true
			_kneel(p, dt, smoothstep(0, .6, t) * (1 - smoothstep(6.2, 6.8, t)))
			if t > .6 and t < 6.2:
				full = minf(1, full + dt / 5.4)
				var lip: Vector3 = a.to_local(prop.to_global(Vector3(.05, .47, -.14)))
				a.reach(1, lip + Vector3(.02, .03, .1))
				if not nurse.held: a.reach(0, lip + Vector3(-.13, .02, .1))
				a.props.put("水盆", lip + Vector3(-.03, .03, .06), Vector3(-1.0 - .3 * smoothstep(1, 6, t), 0, 0))
				a.props.stretch("水线", lip, a.to_local(prop.to_global(Vector3(.05, surf(), -.12))))
				if fmod(t, .3) < dt: ripple(Vector3(.05, 0, -.12), .35)
				if t - dt <= .62: play("倒", 1.0, -9)
			elif t >= 6.2: _noise.stop()
			if t > 7: nurse._next()
		"洗": _wash(p, dt)
		"擦":
			nurse._idle_pose(p)
			a.position += Vector3(.02 * sin(t * 5), 0, 0)
			var rub := Vector3(.07 * sin(t * 7), .05 * sin(t * 4.3), 0)
			var at: Vector3 = nurse.ARMS + Vector3(.02, -.12, -.16) + rub
			if t > .9 and t < 1.7: at = nurse.ARMS + Vector3(0, 0, -.13)   # 毛巾从头上罩下来
			a.reach(1, at + Vector3(.06, .02, 0))
			a.props.put("毛巾", at, Vector3(.2 * sin(t * 6), .3, 0))
			if t - dt <= .9 and t > .9: nurse._say("毛巾兜头罩下来，眼前一黑。%s：宝宝呢？……在这儿呢！" % nurse.NAMES[p.who], 0, 3)
			if t < 4: return true
			wet = 0.0
			player.life.change(4, 100)
			player.life.change(5, 8)
			nurse._warm(p.who, 3)
			nurse._say("浑身香喷喷、软乎乎的，身子轻了一截", 0, 3)
			if not life.s.has("bathed"):
				life.s.bathed = true
				Story.remember(life.s, life.day.date, "%s给我洗澡，水暖暖的，小鸭子围着我转。" % nurse.NAMES[p.who])
			nurse._next()
		"倒水":
			if not is_instance_valid(prop):
				nurse._next()
				return true
			_kneel(p, dt, smoothstep(0, .6, t) * (1 - smoothstep(4.0, 4.6, t)))
			var scoop := .5 + .5 * sin(t * 4)
			var at: Vector3 = a.to_local(prop.to_global(Vector3(.1, lerpf(.1, .34, scoop), -.2)))
			a.reach(1, at + Vector3(0, .04, .06))
			a.props.put("水瓢", at, Vector3(.4 * (1 - scoop), 0, 0))
			full = maxf(0, full - dt / 3.6)
			_suds = 0.0
			if t > 4.8:
				full = 0.0
				for q in _spots: q[1] = minf(q[1], 6.0)   # 顺手把地也擦了
				nurse._next()
		_: return false
	return true

func _wash(p, dt: float) -> void:
	var t: float = nurse.t
	if not on: return nurse._next()
	var a: Node3D = p.actor
	var me: String = nurse.NAMES[p.who]
	_kneel(p, dt, smoothstep(0, .5, t))
	if fussing() or nurse.crying and nurse._cried > 1.2:
		nurse._say("%s：好好好，不洗了，出来出来" % me, 0, 3)
		return nurse._then([["抱"], ["擦"]] + _after(p))
	if t > LONG:
		nurse._say("%s：水该凉了，出来吧，下回再玩" % me, 0, 3)
		return nurse._then([["抱"], ["擦"]] + _after(p))
	var belly: Vector3 = a.to_local(prop.to_global(Vector3(0, surf() + .035, back - .19)))
	if flinch > 0:   # 溅了一脸，抬胳膊挡着、抹一把
		for i in 2: a.reach(i, Vector3((i * 2 - 1) * .09, 1.5 + .03 * sin(flinch * 12), -.24))
		a.head.rotation = Vector3(.12, .25, 0)
		return
	var c := fmod(t, 15.0)
	var turn := int(t / 5.0)
	if turn != _line:
		_line = turn
		var lines := ["%s舀起一瓢水：来，冲一冲", "%s：搓搓小胳膊，搓搓小脚丫", "%s冲你眨眨眼：小鸭子游哪儿去啦？"]
		if turn < 6 or turn % 3 == 2: nurse._say(lines[turn % 3] % me, 0, 3)
	player.life.change(4, dt * 2.5)
	player.life.change(5, dt * .15)
	if c < 5:   # 舀水，从肩膀往下冲
		var k := fmod(c, 2.5) / 2.5
		var up := smoothstep(.15, .45, k) * (1 - smoothstep(.85, 1.0, k))
		var low: Vector3 = a.to_local(prop.to_global(Vector3(.12, surf(), -.18)))
		var high: Vector3 = a.to_local(prop.to_global(Vector3(.13, .36, back - .27)))
		var at := low.lerp(high, up)
		a.reach(1, at + Vector3(.03, .02, .08))
		a.reach(0, belly + Vector3(-.16, 0, .06))
		var tip := smoothstep(.5, .7, k) * (1 - smoothstep(.85, .95, k))
		a.props.put("水瓢", at, Vector3(-1.1 * tip, 0, 0))
		if tip > .3:
			a.props.stretch("水线", at + Vector3(0, 0, -.05), belly)
			if fmod(c, .28) < dt: ripple(Vector3(.05, 0, back - .14), .4)
			_suds = maxf(0, _suds - dt * .1)
		if k > .5 and k - dt / 2.5 <= .5: play("水", .9, -9)
	elif c < 10:   # 打上胰子搓
		var rub := Vector3(.09 * sin(t * 5), .05 * sin(t * 3.1), 0)
		a.reach(1, belly + rub)
		a.reach(0, belly + Vector3(-.13, .01, .05))
		a.props.put("澡巾", belly + rub + Vector3(0, .0, -.02), Vector3(.35, 0, .2 * sin(t * 4)))
		_suds = minf(1, _suds + dt * .16)
		if fmod(c, .7) < dt: ripple(Vector3(.05 * sin(t * 5), 0, back - .12), .18)
	else:   # 逗你玩，拿手指头拨水
		var tap := maxf(0, sin(t * 4))
		a.reach(1, a.to_local(prop.to_global(Vector3(.08, surf() + .02 + .06 * tap, -.2))))
		a.reach(0, a.to_local(prop.to_global(Vector3(-.2, .26, -.3))))
		a.head.rotation = Vector3(.02, 0, .1 * sin(t * 2))
		if fmod(t, TAU / 4) < dt: ripple(Vector3(.08, 0, -.2), .3)
