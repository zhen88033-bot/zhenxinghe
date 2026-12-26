extends Node
## 三岁以后，小时候攥着不放的那样东西还在：平时躺在床头，能抱起来带着走，放在哪儿就在哪儿。
## 塞进书包或者抱在怀里就跟着去幼儿园，午睡时摆在自己的小床上搂着睡；忘在园里，晚上床头就是空的。
## 有的人家在你上小学前搬一回家：头一天屋里摆着敞口的纸箱，自己把要带的放进去；第二天在新家一箱一箱拆开，拿出来，压扁。
## 挂在 人生.gd 下面。s.toy_at 记它在哪（家、书包、园、箱），s.boxes 记搬家搬到哪一步。
const Story := preload("res://脚本/人生档案.gd")
const Toy := preload("res://脚本/小物件.gd")
const Spot := preload("res://脚本/人生互动.gd")
const CARD := Color("b98f5f")
const SIZE := Vector3(.52, .4, .4)
const RENTERS := ["进城务工", "单亲", "个体户"]   ## 租房住的，会搬家
## 每箱装的：[箱子上写什么, 里头那样东西, 拿出来时说什么]
const LOADS := [["你的", "", ""], ["书", "一摞书", "最上头那本，还夹着你撕坏的那页"], ["厨房", "铁锅", "锅底黑亮黑亮的，这个家又能开火了"], ["衣裳", "毛衣", "叠得方方正正，有股樟脑味"]]

## 抱得动的东西
class Thing extends StaticBody3D:
	var keep
	var title := ""
	func prompt() -> String: return "抱起%s" % title
	func use() -> void: keep.take(self)

## 手里抱着东西、眼前又没别的可按，按 E 就放下
class PutDown extends Node3D:
	var keep
	func prompt() -> String: return "放下%s" % keep.held.title if keep.held else ""
	func use() -> void: keep.put_down()

class Carton extends StaticBody3D:
	var keep
	var id := 0
	var open := false
	var lift := 0.0          # 盖子掀开几成
	var inside: Thing = null
	var flaps: Array[Node3D] = []
	func prompt() -> String: return keep.carton_words(self)
	func use() -> void: keep.use_carton(self)

var life
var player: Player
var held: Thing = null
var things: Array[Thing] = []
var toy: Thing = null
var cartons: Array[Carton] = []

var _down := PutDown.new()
var _room: Node3D = null     # 东西是摆在哪间屋里的
var _cot: StaticBody3D = null
var _key := ""

func setup(owner_life) -> void:
	life = owner_life
	player = life.player
	name = "随身"
	_down.keep = self
	add_child(_down)

# ───────── 搬家的日子 ─────────
## 哪天开始收拾；不搬的人家是 -1
static func pack_day(s: Dictionary) -> int:
	if Story.family_of(s) not in RENTERS or s.wealth > 1: return -1
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([s.seed, "搬家"])
	return s.born + int(rng.randf_range(3.4, 5.4) * 365.25)

## 日子快进到哪天得停一下：收拾那天、搬过去那天
static func halt(s: Dictionary, start: int, stop: int) -> int:
	var boxes: Dictionary = s.get("boxes", {})
	if boxes.get("st", "") == "装": return start + 1
	var day := pack_day(s)
	if day < 0 or not boxes.is_empty() or Story.age(s, start) >= 6: return stop
	return clampi(day, start + 1, stop) if day < stop else stop

## 到了这天早上。返回要说的话，空的就是没这回事
func morning(start: int) -> String:
	var s: Dictionary = life.s
	var boxes: Dictionary = s.get("boxes", {})
	if s.has("toy_at") and s.toy_at != "箱": s.toy_at = "家"
	if boxes.get("st", "") == "装" and life.day.date > start:
		s.boxes = {"st":"拆", "left":[0, 1, 2, 3]}
		s.toy_at = "箱" if s.get("toy_at", "家") == "箱" else "家"
		var old: Dictionary = s.home
		for i in 6:
			s.home = life.Place.pick(life.world.city, s, i + 1)
			if not s.home.is_empty() and Vector2(s.home.x - old.x, s.home.z - old.z).length() > 200: break
		if s.home.is_empty(): s.home = old
		s.erase("doodle")   # 画在从前那面墙上的，留在那儿了
		Story.remember(s, life.day.date, "我们搬了家。从前那间屋子空了，说话都有回音。")
		return "搬到新家了。纸箱堆在屋里，一箱一箱拆吧"
	var day := pack_day(s)
	if day >= 0 and boxes.is_empty() and life.day.date >= day and Story.age(s, start) < 6:
		s.boxes = {"st":"装", "in":[]}
		return "明天搬家。纸箱摆在屋里了，想带的自己放进去"
	return ""

# ───────── 摆出来 ─────────
func clear() -> void:
	if held: _let_go()
	for q in things: if is_instance_valid(q): q.queue_free()
	for q in cartons: if is_instance_valid(q): q.queue_free()
	things.clear()
	cartons.clear()
	toy = null
	_room = null

## 读档、长大、搬家以后重新摆
func lay() -> void:
	clear()
	if not life.active() or not life.s.alive or life.world.birth_home == null: return
	var s: Dictionary = life.s
	var a: float = life.years()
	if a < 3: return
	_room = life.world.birth_home
	if s.get("boxes", {}).get("st", "") in ["装", "拆"]: _stack()
	if a >= 18 or s.get("comfort", "") not in Toy.KINDS: return
	toy = _thing(s.comfort, Toy._model(s.comfort), Toy.KINDS[s.comfort][0])
	match s.get("toy_at", "家"):
		"箱":
			if cartons.is_empty(): _on_bed()
			else: _into(cartons[0], toy)
		"园", "书包": toy.hide()
		_: _on_bed()
	if not toy.visible: toy.collision_layer = 0

func _on_bed() -> void:
	life.s.toy_at = "家"
	_place(toy, _room, _room.bed.position + Vector3(.3, .13, .32))

func _thing(title: String, mesh: Mesh, size: Vector3) -> Thing:
	var q := Thing.new()
	q.keep = self
	q.title = title
	q.name = title
	q.collision_layer = 2
	q.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size.max(Vector3.ONE * .16)   # 东西小，准星别太难对
	q.add_child(shape)
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.visibility_range_end = 25
	q.add_child(part)
	q.set_meta("高", size.y / 2)
	add_child(q)
	things.append(q)
	return q

func _place(q: Thing, where: Node3D, at: Vector3) -> void:
	if q.get_parent() != where: q.reparent(where, false)
	q.show()
	q.collision_layer = 2
	q.transform = Transform3D(Basis.IDENTITY, at)
	if where == _room and _room: _room.light.indoors(q.get_child(1))

# ───────── 抱着、放下 ─────────
func take(q: Thing) -> void:
	if held: return
	for c in cartons: if c.inside == q: c.inside = null
	held = q
	q.collision_layer = 0
	if q.get_parent() != self: q.reparent(self)
	_out_of_box(q)
	player.spare = _down
	life.hud._help(5)

## 从箱子里拿出来
func _out_of_box(q: Thing) -> void:
	var s: Dictionary = life.s
	var boxes: Dictionary = s.get("boxes", {})
	if boxes.get("st", "") == "装": boxes["in"].erase(q.title)
	if q != toy:
		if boxes.get("st", "") == "拆" and not q.has_meta("说过"):
			q.set_meta("说过", true)
			for l in LOADS: if l[1] == q.title: life.hud.say("你把%s抱了出来。%s" % [q.title, l[2]], 4)
		return
	if s.get("toy_at", "") == "箱" and boxes.get("st", "") == "拆":
		player.life.change(5, 12)
		life.hud.say("箱底露出%s的一角。你一把搂住：它也搬过来了" % q.title, 5)
		Story.remember(s, life.day.date, "搬到新家头一天，我从箱底翻出了%s，心里一下子踏实了。" % q.title)
	s.toy_at = "怀"

func _let_go() -> Thing:
	var q := held
	held = null
	if is_instance_valid(player): player.spare = null
	life.hud._help(5)
	return q

## 往眼前的地上、桌上、床上放
func put_down() -> void:
	if held == null: return
	var space := player.get_world_3d().direct_space_state
	var eye := player.eye()
	var end := eye - player.cam.global_basis.z * 1.5
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, end, 1, [player.get_rid()]))
	var at: Vector3 = hit.position if hit else end
	if hit.is_empty() or hit.normal.y < .7:
		at = eye.lerp(at, .85)
		hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 3, 1, [player.get_rid()]))
		if hit.is_empty(): return
		at = hit.position
	at += Vector3.UP * (held.get_meta("高") + .004)
	var kinder: Node3D = life.kinder
	var where: Node3D = _room if life.at_home() else (kinder if kinder.inside() else null)
	if where == null: return life.hud.say("放这儿就丢了，还是抱着吧", 3)
	var q := _let_go()
	_place(q, where, where.to_local(at))
	q.rotation.y = player._yaw - where.global_rotation.y
	if q == toy: life.s.toy_at = "家" if where == _room else "园"

# ───────── 书包、小床 ─────────
## 书包上写什么（幼儿起居.gd 问），空的就是照旧
func bag_words() -> String:
	if held and held == toy: return "把%s塞进书包" % toy.title
	return ""

## 返回真就是塞进去了
func into_bag() -> bool:
	if held == null or held != toy: return false
	_let_go()
	toy.hide()
	life.s.toy_at = "书包"
	life.hud.say("你把%s塞进书包，拉链留了条缝，好让它透气" % toy.title, 4)
	return true

func in_kinder() -> bool: return toy != null and life.s.get("toy_at", "") == "园"

func _pillow() -> Vector3: return life.kinder._bed(0) + Vector3(.2, .1, -.5)

func _kinder_tick() -> void:
	var kinder: Node3D = life.kinder
	if not is_instance_valid(_cot):
		_cot = Spot.make(kinder, Vector3.ZERO, Vector3(.85, .5, 1.7), "", _to_cot)
		_cot.words = func() -> String: return "把%s放到小床上" % toy.title if toy else ""
	var ready: bool = kinder.enabled and toy != null
	_cot.position = kinder._bed(0) - Vector3.UP * .39
	_cot.collision_layer = 2 if ready and held == toy and kinder.inside() else 0
	if not ready: return
	var at: String = life.s.get("toy_at", "家")
	# 书包里带来的，老师替你摆到小床上；读档时忘在园里的也还在那儿
	if kinder.inside() and at == "书包" and kinder.teacher:
		life.s.toy_at = "园"
		_place(toy, kinder, _pillow())
		life.hud.say("%s替你把%s从书包里拿出来，摆在你的小床上" % [kinder.teacher_name(), toy.title], 4)
	elif at == "园" and not toy.visible: _place(toy, kinder, _pillow())

func _to_cot() -> void:
	if held == null or held != toy: return
	_let_go()
	_place(toy, life.kinder, _pillow())
	life.s.toy_at = "园"
	life.hud.say("%s躺在你的小枕头边上，等着跟你一块儿睡午觉" % toy.title, 4)

## 睡午觉时它在不在身边（人生幼儿园.gd 问）。返回要说的话
func nap() -> String:
	if toy == null or not (held == toy or in_kinder() and toy.position.distance_to(_pillow()) < 1.0): return ""
	if held == toy: _to_cot()
	player.life.change(5, 6)
	if not life.s.has("nap_toy"):
		life.s.nap_toy = true
		Story.remember(life.s, life.day.date, "在幼儿园睡午觉，搂着从家带来的%s，就不想家了。" % toy.title)
	return "你搂着%s，脸贴着它，一会儿就睡着了" % toy.title

# ───────── 纸箱 ─────────
func _stack() -> void:
	var boxes: Dictionary = life.s.boxes
	var left: Array = [0, 1, 2, 3] if boxes.st == "装" else boxes.left
	var spots := _corners()
	for id: int in left:
		var c := _carton(id)
		_room.add_child(c)
		c.position = spots[id]
		_room.light.indoors(c.get_child(1))
		c.open = boxes.st == "装"
		c.lift = float(c.open)
		cartons.append(c)
		var what: String = LOADS[id][1]
		if what == "": continue
		var q := _thing(what, _model(what), {"一摞书":Vector3(.24, .2, .3), "铁锅":Vector3(.36, .16, .36), "毛衣":Vector3(.34, .12, .28)}[what])
		if boxes.st == "拆" or what in boxes["in"]: _into(c, q)
		else: _place(q, _room, spots[id] + Vector3(0, q.get_meta("高"), 0) + (_room.floor_near(spots[id] + Vector3(0, 0, .5)) - spots[id]).limit_length(.5))
	# 大人收拾到一半，自己那箱总空着

## 四个箱子摆哪儿：靠边、不挡家里人走的路
func _corners() -> Array[Vector3]:
	var home := _room
	var busy: Array[Vector3] = []
	var keys: Array = home.spots.keys()
	var door := Vector3(0, 0, home.plan.d - .8)
	for k in keys:
		var a := door
		busy.append(home.spots[k].at)
		for q in home.route(door, home.spots[k].at):
			for i in 1 + int(a.distance_to(q) / .2): busy.append(a.move_toward(q, i * .2))
			a = q
	var found: Array[Vector3] = []
	var list := []
	var h: float = home.block.h
	for x in range(ceili((-h + .3) / .15), floori((h - .3) / .15) + 1):
		for z in range(8, floori((home.plan.d - .9) / .15)):
			var p := Vector3(x * .15, 0, z * .15)
			if home.floor_near(p).distance_to(p) > .09: continue
			var gap := INF
			for q in busy: gap = minf(gap, p.distance_to(q))
			list.append([gap, p])
	list.sort_custom(func(a, b): return a[0] > b[0])
	for apart: float in [.85, .7, .58]:
		found.clear()
		for q in list:
			if found.size() < 4 and found.all(func(f): return f.distance_to(q[1]) > apart): found.append(q[1])
		if found.size() == 4: break
	while found.size() < 4: found.append(home.floor_near(Vector3(-.9 + .6 * found.size(), 0, 3.2)))
	return found

func _carton(id: int) -> Carton:
	var c := Carton.new()
	c.keep = self
	c.id = id
	c.name = "纸箱%d" % id
	c.collision_layer = 2
	c.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = SIZE
	shape.position.y = SIZE.y / 2
	c.add_child(shape)
	var s := Shaper.quick(id + 3)
	var w := SIZE.x / 2
	var d := SIZE.z / 2
	var e := .008
	s.box(-w, 0, -d, w, e, d, Shaper.PLASTER, CARD.darkened(.15))
	for k: float in [-1, 1]:
		s.box(-w, 0, minf(d * k, (d - e) * k), w, SIZE.y, maxf(d * k, (d - e) * k), Shaper.PLASTER, CARD)
		s.box(minf(w * k, (w - e) * k), 0, -d, maxf(w * k, (w - e) * k), SIZE.y, d, Shaper.PLASTER, CARD.darkened(.05))
	s.box(-.03, .0, d, .03, SIZE.y, d + .0015, Shaper.GLOSS, Color("d9c48c"))
	var part := MeshInstance3D.new()
	part.mesh = s.mesh()
	part.visibility_range_end = 30
	c.add_child(part)
	for i in 4:   # 两片长盖、两片短盖
		var hinge := Node3D.new()
		var long := i < 2
		var side := -1.0 if i % 2 == 0 else 1.0
		var f := Shaper.quick(i)
		if long: f.box(-w + .004, -.004, 0, w - .004, .002, d - .003, Shaper.PLASTER, CARD.lightened(.06))
		else: f.box(-d + .006, -.012, 0, d - .006, -.006, .17, Shaper.PLASTER, CARD.lightened(.02))
		var leaf := MeshInstance3D.new()
		leaf.mesh = f.mesh()
		hinge.add_child(leaf)
		hinge.position = Vector3(0, SIZE.y, d * side) if long else Vector3(w * side, SIZE.y, 0)
		hinge.rotation.y = (PI if side > 0 else 0.0) if long else (-PI / 2 if side > 0 else PI / 2)
		c.add_child(hinge)
		c.flaps.append(hinge)
	var tag := Label3D.new()
	tag.font = life.FONT
	tag.text = "%s的" % life.s.name.substr(1) if id == 0 else LOADS[id][0]
	tag.font_size = 56
	tag.pixel_size = .0017
	tag.outline_size = 0
	tag.modulate = Color("2b2526")
	tag.position = Vector3(.13, .24, d + .004)
	tag.visibility_range_end = 12
	c.add_child(tag)
	return c

func _into(c: Carton, q: Thing) -> void:
	c.inside = q
	_place(q, c, Vector3(0, .02 + q.get_meta("高"), 0))
	q.collision_layer = 0   # 从箱子上按，不用伸进去对准

func carton_words(c: Carton) -> String:
	var boxes: Dictionary = life.s.get("boxes", {})
	if not c.open: return "撕开胶带"
	if held: return "把%s放进箱子" % held.title if c.inside == null and boxes.get("st", "") == "装" else "箱子里有东西了" if c.inside else "放进空箱子"
	if c.inside: return "拿出%s" % c.inside.title
	return "把空箱子压扁" if boxes.get("st", "") == "拆" else "空箱子，等着装东西"

func use_carton(c: Carton) -> void:
	var boxes: Dictionary = life.s.get("boxes", {})
	if not c.open:
		c.open = true
		life.hud.say("刺啦——胶带撕开了" + ("，里头空落落的" if c.inside == null else ""), 3)
		return
	if held:
		if c.inside: return
		var q := _let_go()
		_into(c, q)
		if boxes.get("st", "") == "装":
			if q.title not in boxes["in"]: boxes["in"].append(q.title)
			if q == toy:
				life.s.toy_at = "箱"
				life.hud.say("你把%s放进箱子，又扒着边看了一眼：别怕，明天就放你出来" % q.title, 5)
			else: life.hud.say("%s装好了" % q.title, 3)
			player.life.change(5, 2)
		elif q == toy: life.s.toy_at = "箱"
		return
	if c.inside: return take(c.inside)
	if boxes.get("st", "") != "拆": return
	boxes.left.erase(c.id)
	cartons.erase(c)
	c.collision_layer = 0
	var flat := c.create_tween()
	flat.tween_property(c, "scale", Vector3(1.25, .04, 1.25), .35)
	flat.tween_interval(1.5)
	flat.tween_callback(c.queue_free)
	player.life.change(5, 3)
	if boxes.left.is_empty():
		life.s.boxes = {"st":"完"}
		life.hud.say("最后一个箱子也踩扁了。屋里一下子宽敞起来，像个家了", 5)
	else: life.hud.say("你跳上去，几脚就把箱子踩扁了", 3)

# ───────── 每一帧 ─────────
func _process(dt: float) -> void:
	if life == null or not life.active() or get_tree().paused: return
	if _room != null and _room != life.world.birth_home:   # 换了房子
		return lay()
	for c in cartons:
		if not is_instance_valid(c): continue
		c.lift = move_toward(c.lift, float(c.open), dt * 2.2)
		for i in 4: c.flaps[i].rotation.x = -smoothstep(0, 1, c.lift) * (2.25 if i < 2 else 2.0)
	if toy != null: _kinder_tick()
	if held == null: return
	if not is_instance_valid(held):
		_let_go()
		return
	if player.locked and not life.kinder.busy: return
	var cam := player.cam
	var at := cam.global_transform * Vector3(.2, -.2, -.42)
	if player.third_person: at = player.global_position + Basis(Vector3.UP, player.facing()) * Vector3(0, player._cam_y * .68, -.24)
	held.global_transform = Transform3D(Basis(Vector3.UP, player.facing() + (.5 if not player.third_person else PI)), at)

static func _model(what: String) -> ArrayMesh:
	var s := Shaper.quick(9)
	match what:
		"一摞书":
			for i in 5:
				var y := -.1 + i * .04
				s.push(Transform3D(Basis(Vector3.UP, [.0, .12, -.08, .05, -.15][i]), Vector3.ZERO))
				s.box(-.1, y + .004, -.135, .1, y + .034, .135, Shaper.PLAIN, Color("f3efe2"))
				for k in [y, y + .034]: s.box(-.104, k, -.14, .104, k + .005, .14, Shaper.PLAIN, [Color("35608a"), Color("b8503c"), Color("4a7f5a"), Color("c99a3a"), Color("6a5a8a")][i])
				s.box(-.106, y, -.14, -.1, y + .039, .14, Shaper.PLAIN, [Color("35608a"), Color("b8503c"), Color("4a7f5a"), Color("c99a3a"), Color("6a5a8a")][i])
				s.pop()
		"铁锅":
			s.lathe(Vector3(0, -.07, 0), [[0, 0], [.08, .006], [.14, .05], [.17, .11], [.165, .112], [.13, .055], [.07, .014], [0, .01]], 32, Shaper.METAL, Color("2c2d30"))
			for k: float in [-1, 1]: s.path([Vector3(.165 * k, .03, -.035), Vector3(.2 * k, .045, -.02), Vector3(.2 * k, .045, .02), Vector3(.165 * k, .03, .035)], .007, 8, Shaper.METAL, Color("2c2d30"))
		"毛衣":
			for i in 3:
				var c: Color = [Color("b8564a"), Color("d8b46a"), Color("4f7486")][i]
				s.ell(Vector3(0, -.04 + i * .04, 0), Vector3(.165, .026, .135), 24, 8, Shaper.WOOL, c)
				s.ell(Vector3(0, -.028 + i * .04, .05), Vector3(.12, .018, .07), 18, 6, Shaper.WOOL, c.lightened(.08))
	return s.mesh()
