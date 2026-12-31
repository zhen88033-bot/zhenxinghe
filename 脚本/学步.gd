extends Node
## 学步期：会走以后到三岁。搭积木、蜡笔画墙、搬小凳子够饼干、给下班的人递拖鞋、捉迷藏、指着东西学说话。
## 都是屋里真的东西，想玩就玩，不想玩走开就是。挂在 抱娃.gd 下面；手在 小手.gd，大人的步子在 抱娃.gd。
const Story := preload("res://脚本/人生档案.gd")
const Toy := preload("res://脚本/小物件.gd")
const Spot := preload("res://脚本/人生互动.gd")
const Drape := preload("res://脚本/落地帘.gd")
const TALK := 1.3        ## 几岁见什么指什么
const CREEP := 7.0 / 12  ## 几岁会爬，窗帘后头就钻得进去了
const PAIR := 1.8        ## 几岁能把两个词连起来
const SCRIBBLE := 1.5    ## 几岁家里有蜡笔
const HIDE := 1.6        ## 几岁会捉迷藏
const BOWL := 2.0
const KICK := 2.2
const ALIGN := 2.5
const COLORS := 2.8
const COLOR_NAMES := ["蓝色", "红色", "绿色", "黄色", "紫色", "橙色"]
const BRICK := .07       ## 一块积木多大
const BRICKS := 6
const WAX := 500         ## 一支蜡笔画多少个点就磨秃了
const KEEP := 2000       ## 墙上最多留多少个点，再画就盖掉最早的
const RUN := 64          ## 一笔最多多少个点，再长就接着起一笔
const TINTS := [Color("cf3f33"), Color("2f6fb8"), Color("3c944c"), Color("e39a22")]
const PEEK := 1.75       ## 饼干罐多高：站在地上够不着，踩着凳子够得着
const STEP := .32        ## 小凳子多高
## 屋里的东西：嘴里怎么叫 -> 大人怎么叫
const THINGS := {"发发":"沙发", "视视":"电视", "床床":"大床", "桌桌":"饭桌", "锅锅":"炒菜锅", "水水":"水龙头", "凳凳":"小凳子", "罐罐":"饼干罐"}
const DEEDS := {"做饭":"饭饭", "吃饭":"吃吃", "洗碗":"洗洗", "扫地":"扫扫", "看电视":"看看", "看书":"书书", "看手机":"看看", "打电话":"喂喂", "浇花":"花花", "洗漱":"洗洗", "收拾东西":"忙忙", "陪你":"玩玩"}
const ROOMS := {"床0":"卧室", "灶台":"厨房", "洗手":"卫生间", "台子0":"门口", "台子1":"门口", "饭桌0":"饭桌"}

## 小凳子：按 E 搬着走，再按放下，能踩上去
class Stool extends AnimatableBody3D:
	var play
	func can_use() -> bool: return play.can_carry()
	func prompt() -> String: return "搬小凳子"
	func use() -> void: play.carry()

## 墙上搁板的饼干罐
class Jar extends StaticBody3D:
	var play
	var lid: Node3D
	func can_use() -> bool: return play.in_reach()
	func prompt() -> String: return "拿一块饼干" if play.left > 0 else "饼干罐空了"
	func use() -> void: play.take_cookie()

var nurse
var life
var house
var home: Node3D
var player: Player
var hands
var low := false             # 趴下来爬
var stool: Stool
var jar: Jar
var left := 0                # 罐里还剩几块
var carrying := false        # 正搬着凳子
var asking := 0.0            # 大人问你画的是什么，还等几秒

var _rack: MeshInstance3D
var _key := false
var _ink := WAX
var _art := []               # 每一笔的网格，跟 s.doodle 一一对应
var _pen := false            # 笔正落在墙上
var _drew := false           # 这一按画过东西
var _fresh := 0              # 大人还没看过的点数
var _dry := 0.0              # 停笔多久了
var _asker = null
var _plaque: Node3D
var _set := []               # 刚放上去的积木：[哪块, 过了多久]
var _tower := []             # 眼下这一摞，从下往上
var _wait_for = null         # 站在门口等拖鞋的人
var _given := false
var _rest := 60.0            # 多久以后再约你捉迷藏
var _places: Array[Vector3] = []
var _hold := 0.0
var _hint := 0.0
var _day := -1
var _hiding := ""
var drape: Drape = null      # 窗边拖到地的帘子，后头能藏人
var _hang := 0.0             # 还等多久去量帘子挂哪儿：刚摆好的家具，碰撞要等一等才查得到

func setup(owner_nurse) -> void:
	nurse = owner_nurse
	life = nurse.life
	house = nurse.house
	home = nurse.home
	player = nurse.player
	hands = nurse.hands
	name = "学步"

func walker() -> bool: return player.baby != null and (low or not player.crawling)

func _exit_tree() -> void:
	if low and is_instance_valid(player): player.crawling = false

# ───────── 摆出来（小手.gd 的 lay 调） ─────────
func lay() -> void:
	reset()
	for q in [stool, jar, _rack, _plaque, drape]:
		if is_instance_valid(q): q.queue_free()
	stool = null
	jar = null
	_rack = null
	_plaque = null
	drape = null
	_hang = .4 if life.active() and life.years() >= CREEP and life.years() < 3 else -1.0
	_tower.clear()
	_set.clear()
	_fresh = 0
	asking = 0.0
	_show_doodle()
	if life.years() < 1.2 or life.years() >= 3: return
	_day = life.day.date
	for i in BRICKS - 1: hands._add("积木", Vector3(-1.02 + .13 * (i % 3), .05, 2.2 + .13 * (i / 3)), i + 1)
	hands._add("拖鞋", home.floor_near(Vector3(-.45, 0, home.plan.d - 1.35)) + Vector3.UP * .05)
	if life.years() >= SCRIBBLE:
		_new_crayon()
	_make_stool()
	_make_jar()

func _new_crayon() -> void:
	_ink = WAX
	hands._add("蜡笔", Vector3(.55, .04, 2.1), int(life.day.date) % TINTS.size())

## 过了一夜：饼干罐添满，画秃了的蜡笔换一支
func _restock() -> void:
	if not is_instance_valid(jar) or _day == life.day.date: return
	_day = life.day.date
	left = 3
	if life.years() >= SCRIBBLE and not hands.toys.any(func(t): return t.title == "蜡笔"): _new_crayon()

func _solid(body: CollisionObject3D, size: Vector3, at: Vector3) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.position = at
	body.add_child(shape)

func _part(parent: Node3D, s: Shaper, at := Vector3.ZERO) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = s.mesh()
	part.position = at
	part.visibility_range_end = 30
	parent.add_child(part)
	home.light.indoors(part)
	return part

func _make_stool() -> void:
	stool = Stool.new()
	stool.play = self
	stool.name = "小凳子"
	stool.sync_to_physics = false
	stool.collision_layer = 3
	stool.collision_mask = 1
	_solid(stool, Vector3(.34, STEP, .26), Vector3(0, STEP / 2, 0))
	var s := Shaper.new()
	var wood: Color = home.wood.lightened(.22)
	s.box(-.17, STEP - .03, -.13, .17, STEP, .13, Shaper.WOOD, wood)
	for x: float in [-1, 1]:
		for z: float in [-1, 1]: s.tube(Vector3(.145 * x, 0, .105 * z), Vector3(.12 * x, STEP - .03, .085 * z), .016, .018, 10, Shaper.WOOD, wood.darkened(.12), true)
		s.box(.132 * x - .009, .09, -.09, .132 * x + .009, .115, .09, Shaper.WOOD, wood.darkened(.12))
	s.box(-.12, .09, -.009, .12, .115, .009, Shaper.WOOD, wood.darkened(.12))
	for i in 3: s.ell(Vector3(-.08 + .08 * i, STEP, 0), Vector3(.022, .0015, .022), 14, 4, Shaper.PAINT, TINTS[i])
	_part(stool, s)
	home.add_child(stool)
	stool.position = home.floor_near(Vector3(1.4, 0, 1.75))

## 卧室门和书桌当中那截空墙
func rack_at() -> Vector3: return Vector3(-home.block.h + .06, PEEK, (4.62 + home.plan.d - 1.14) / 2)

func _make_jar() -> void:
	left = 3
	var at := rack_at()
	var s := Shaper.new()
	# 两根木条搭的架子，从底下抬头看得见罐子
	for x: float in [.03, .145]: s.box(x, -.113, -.2, x + .025, -.095, .2, Shaper.WOOD, home.wood)
	for z: float in [-.16, .16]:
		s.box(0, -.131, z - .01, .185, -.113, z + .01, Shaper.WOOD, home.wood.darkened(.15))
		s.box(0, -.23, z - .01, .016, -.131, z + .01, Shaper.WOOD, home.wood.darkened(.15))
		s.tube(Vector3(.01, -.22, z), Vector3(.15, -.128, z), .006, .006, 8, Shaper.METAL, Color("303946"))
	_rack = _part(home, s, at)
	jar = Jar.new()
	jar.play = self
	jar.name = "饼干罐"
	jar.collision_layer = 2
	jar.collision_mask = 0
	_solid(jar, Vector3(.17, .22, .17), Vector3.ZERO)
	s = Shaper.new()
	s.lathe(Vector3(0, -.095, 0), [[0, 0], [.06, 0], [.074, .02], [.078, .08], [.07, .135], [.058, .15]], 26, Shaper.GLOSS, Color("e9dcc0"))
	s.lathe(Vector3(0, -.095, 0), [[.0787, .06], [.0793, .075], [.0787, .09]], 26, Shaper.GLOSS, Color("c8573f"))
	_part(jar, s)
	s = Shaper.new()
	s.lathe(Vector3.ZERO, [[.064, 0], [.064, .012], [.04, .028], [0, .033]], 26, Shaper.GLOSS, Color("c8573f"))
	s.ell(Vector3(0, .042, 0), Vector3(.014, .013, .014), 12, 8, Shaper.GLOSS, Color("e9dcc0"))
	jar.lid = _part(jar, s, Vector3(0, .055, 0))
	home.add_child(jar)
	jar.position = at + Vector3(.1, 0, 0)

## 撂下：被抱走、读档、换地方
func reset() -> void:
	put_down()
	_pen = false
	_wait_for = null
	_hiding = ""

# ───────── 每一帧（抱娃.gd 调） ─────────
func tick(dt: float) -> void:
	_stoop()
	_restock()
	var down: bool = hands._key_down()
	if carrying:
		if player.held or not walker() or down and not _key: put_down()
		else: _drag()
	_key = down
	_bricks(dt)
	_look_at_doodle(dt)
	_curtain(dt)
	if not walker(): return
	if life.years() >= KICK and player.running_input() and player._key(KEY_W) > 0:
		_kick_ball()
	_hint -= dt
	if is_instance_valid(jar) and _hint <= 0 and not player.held and not in_reach() and _facing(jar.global_position, .2, 1.7):
		_hint = 1.0
		nurse._say("饼干罐搁得老高，踮起脚也够不着。要是脚底下能垫点什么……", 150, 5)
	_invite(dt)

func _kick_ball() -> void:
	if low or carrying or player.held or player.locked or hands.grasp or not player.is_on_floor(): return
	var run := player.velocity.slide(Vector3.UP)
	if run.length() <= player.walk_speed: return
	for ball in hands.toys:
		if ball.title != "皮球" or ball.freeze or not ball.visible: continue
		var delta: Vector3 = ball.global_position - player.global_position
		if absf(delta.y) > .18 or delta.length() > .45 or delta.normalized().dot(run.normalized()) < .7: continue
		if ball.linear_velocity.dot(run.normalized()) >= run.length() or not hands._clear(player.eye(), ball.global_position): continue
		ball.linear_velocity = run * 1.8 + Vector3.UP * 1.05
		ball.angular_velocity = Vector3.UP.cross(run) * 12
		return

## 窗帘后头：能藏人的那幅
func _curtain(dt: float) -> void:
	if _hang > 0:
		_hang -= dt
		if _hang <= 0:
			var at := Drape.find(home, player)
			if at:
				drape = Drape.new()
				drape.setup(home, player, at[0], at[1])
				home.add_child(drape)
				for part in drape.get_children(): home.light.indoors(part)
	if not is_instance_valid(drape): return
	drape.tick(dt)
	if not drape.behind and not player.held and not player.lying and nurse._you().distance_to(drape.spot) < 1.3 and _facing(drape.to_global(Vector3(0, .5, .1)), .5, 1.5):
		nurse._say("窗帘一直拖到地，后头正好藏得下一个你", 400, 4)

## 你在窗帘后头，外头看不见
func veiled() -> bool: return is_instance_valid(drape) and drape.behind

## 藏着：床底、桌底、窗帘后头
func tucked() -> bool: return veiled() or hands.hidden_under()

## 手里没攥东西时，准星下面写什么（小手.gd 问）
func full() -> String: return "放下小凳子" if carrying else ("撒手" if nurse.trip.pram and nurse.trip.pram.pushing else "")

## 小娃娃够得着的：在怀里也够得到饼干罐
func aim() -> Node3D:
	return jar if is_instance_valid(jar) and hands.grasp == null and in_reach() and _facing(jar.global_position, .3, 1.2) else null

func _facing(at: Vector3, off: float, far: float) -> bool:
	var to: Vector3 = at - player.eye()
	return to.length() < far and to.angle_to(-player.cam.global_basis.z) < off

func _seen_by():
	for p in nurse._awake():
		if nurse.sees(p): return p
	return null

func _near_one(far := 6.0):
	var p = nurse._nearest_of(nurse._awake())
	return p if p != null and nurse._length(p.at, nurse._you()) < far else null

# ───────── 趴下 ─────────
## 按住 C 趴下来爬，钻得进桌底、床底；头顶矮就起不来
func _stoop() -> void:
	if player.baby == null or player.lying: return
	if not low and player.crawling: return
	var want: bool = player._key(KEY_C) > 0 and not player.held and not carrying
	if low and not want and not player.held and not _headroom(): want = true
	if want == low and (not low or player.crawling): return
	var before := player._cam_y
	var was := low
	low = want
	life._apply_age()
	if low:
		player.crawling = true
		player.set_body(.24)
		player.step_height = .18
		player.walk_speed = .6
		player.run_speed = .85
	else: player.tilt = 0.0
	if was != low:
		# 眼睛慢慢落下去、抬起来，不一下子跳过去
		if low: player._cam_y = before
		elif not player.held: player._drop = player._cam_y - before
		life.hud._help(5)

func _headroom() -> bool:
	var tall: float = Story.height(life.s, life.now())
	var body := CapsuleShape3D.new()
	body.height = tall - .04
	body.radius = .16
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = body
	q.collision_mask = 1
	q.exclude = [player.get_rid()]
	q.transform = Transform3D(Basis.IDENTITY, player.global_position + Vector3.UP * (tall * .5 + .04))
	return player.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

# ───────── 搭积木 ─────────
func _loose() -> Array: return hands.toys.filter(func(t): return t.title == "积木" and t != hands.grasp and (t.firm or not t.freeze) and t.visible)

## 从 brick 往上（dir 为 1）或往下摸，挨着的下一块
func _next_brick(brick, dir: float):
	for q in _loose():
		var v: Vector3 = q.global_position - brick.global_position
		if q != brick and absf(v.y - BRICK * dir) < .014 and Vector2(v.x, v.z).length() < .055: return q
	return null

func column(brick) -> Array:
	var list := [brick]
	while list.size() < 9 and _next_brick(list[-1], 1) != null: list.append(_next_brick(list[-1], 1))
	while list.size() < 9 and _next_brick(list[0], -1) != null: list.push_front(_next_brick(list[0], -1))
	return list

## 眼前这一摞最上头那块：手里攥着积木，看着它就能搭上去
func perch():
	if hands.grasp == null or hands.grasp.title != "积木": return null
	var best = null
	var least := .2
	for q in _loose():
		var to: Vector3 = q.global_position - player.eye()
		var off := to.angle_to(-player.cam.global_basis.z)
		if off < least and hands.within(q.global_position) and q.linear_velocity.length() < .08:
			least = off
			best = q
	return column(best)[-1] if best else null

## 松手时：瞄得正就摞得正，月龄越小手越抖。返回真就是搭上去了
func stack(toy, steady := false) -> bool:
	var top = perch()
	if top == null: return false
	var high: float = top.global_position.y + BRICK / 2
	var eye := player.eye()
	var look := -player.cam.global_basis.z
	var off := Vector3.ZERO
	if look.y < -.05:
		var at := eye + look * ((high - eye.y) / look.y)
		off = ((at - top.global_position) * Vector3(1, 0, 1)).limit_length(.022)
	var shake := lerpf(.019, .004, clampf((life.years() - 1.2) / 1.8, 0, 1))
	off += Vector3(life.rng.randf_range(-1, 1), 0, life.rng.randf_range(-1, 1)) * shake
	if steady and life.years() >= ALIGN: off = Vector3.ZERO
	var turn: float = top.global_basis.x.slide(Vector3.UP).signed_angle_to(Vector3.RIGHT, Vector3.DOWN) if absf(top.global_basis.x.y) < .7 else 0.0
	var under := column(top)
	hands.let_loose()
	toy.put(top.global_position + Vector3.UP * BRICK + off)
	toy.global_basis = Basis(Vector3.UP, turn + life.rng.randf_range(-.12, .12))
	_set = [toy, 0.0]
	var tip := tipping(under + [toy])
	for q in under + [toy]: q.settle(tip == Vector3.ZERO)
	if tip: for q in under + [toy]:
		if q.global_position.y > top.global_position.y - .01: q.linear_velocity = tip * .3
	return true

## 这一摞往哪边倒：哪一块上头的重心出了它的边，就从那儿塌。稳当就是零
static func tipping(pile: Array) -> Vector3:
	for i in pile.size() - 1:
		var mid := Vector3.ZERO
		for q in pile.slice(i + 1): mid += q.global_position / (pile.size() - 1 - i)
		var off: Vector3 = (mid - pile[i].global_position) * Vector3(1, 0, 1)
		if off.length() > BRICK * .47: return off.normalized()
	return Vector3.ZERO

## 碰着了：这一摞不再定住，该掉的掉
func loosen(brick) -> void:
	for q in column(brick): q.settle(false)

func _bricks(dt: float) -> void:
	# 走过去一脚踢散
	if walker() and not player.held and player.velocity.length() > .35:
		for q in _loose():
			var v: Vector3 = q.global_position - player.global_position
			if v.y < .45 and Vector2(v.x, v.z).length() < .27 and v.slide(Vector3.UP).dot(player.velocity) > 0:
				loosen(q)
				q.linear_velocity = player.velocity.slide(Vector3.UP).rotated(Vector3.UP, randf_range(-.7, .7)) * randf_range(.4, 1.5) + Vector3.UP * randf_range(.1, .6)
				q.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	# 扔过来的东西砸着了
	for toy in hands.toys:
		if toy.freeze or toy.linear_velocity.length() < .5: continue
		for q in _loose():
			if q != toy and q.firm and q.global_position.distance_to(toy.global_position) < .14:
				loosen(q)
				q.linear_velocity = toy.linear_velocity * .5
				# 贴地滚来的球撞在底块上沿，把它从塔下打出去。
				if toy.title == "皮球" and toy.global_position.y >= q.global_position.y and life.years() >= BOWL:
					var push: Vector3 = toy.linear_velocity.slide(Vector3.UP)
					q.linear_velocity += push * .55
					q.angular_velocity = Vector3.UP.cross(push) * 9
	if _set:
		_set[1] += dt
		if _set[1] > .9:
			var toy = _set[0]
			_set.clear()
			if is_instance_valid(toy) and toy in _loose(): _built(column(toy))
	if _tower.size() >= 3 and _set.is_empty():
		if _tower.any(func(q): return not is_instance_valid(q)): return _tower.clear()
		if hands.grasp in _tower: return _tower.clear()
		if column(_tower[0]).size() < _tower.size():
			var n := _tower.size()
			_tower.clear()
			player.life.change(5, 3)
			var p = _seen_by()
			nurse._say("哗啦——%d 块全散了，你咯咯直笑%s" % [n, "　%s：倒啦！再来一个？" % nurse.NAMES[p.who] if p != null else ""], 8, 3)

func _built(pile: Array) -> void:
	var n := pile.size()
	_tower = pile
	if n < 2: return
	var best: int = life.s.get("tower", 0)
	var p = _seen_by()
	var me: String = nurse.NAMES[p.who] if p != null else ""
	if n > best:
		life.s.tower = n
		player.life.change(5, 2 * n)
		if n == 3: Story.remember(life.s, life.day.date, "我把三块积木摞了起来，没倒。")
		if n == BRICKS:
			Story.remember(life.s, life.day.date, "六块积木全摞上去了，比我坐着还高。")
			nurse._say("六块！全摞上去了！%s" % ("　%s：别动别动，让我看看！" % me if me else "你屏住气，一动不敢动"), 0, 5)
			if p != null: nurse._warm(p.who, 3)
			return
	if n >= 3 and me: nurse._say("%s数着：%s！" % [me, "、".join(["一","二","三","四","五","六"].slice(0, n))], 6, 3)
	elif n >= 3: nurse._say("%d 块了，还没倒" % n, 6, 2)

# ───────── 画墙 ─────────
## 蜡笔尖正对着的墙：{at, n}，家里坐标。得是顶到天花板的真墙，柜子、门板不算
func wall() -> Dictionary:
	if hands.grasp == null or hands.grasp.title != "蜡笔" or player.held: return {}
	var eye := player.eye()
	var hit := _ray(eye, eye - player.cam.global_basis.z * .85)
	if hit.is_empty() or absf(hit.normal.y) > .1: return {}
	var at := home.to_local(hit.position)
	if at.y < .13 or at.y > 2 or not home.contains(hit.position + hit.normal * .1): return {}
	var up: Vector3 = hit.position + Vector3.UP * (2.35 - at.y)
	var above := _ray(up + hit.normal * .2, up - hit.normal * .1)
	if above.is_empty() or absf((above.position - hit.position).dot(hit.normal)) > .012: return {}
	var n: Vector3 = (home.global_basis.inverse() * hit.normal).normalized()
	return {"at":at + n * _panel(at, n), "n":n}

## 有的人家客厅下半截墙包着护墙板（住家陈设.gd 的 _wall_finish），比墙凸出来一点，得画在板上
func _panel(at: Vector3, n: Vector3) -> float:
	if home.styles["墙面"] != 1 or absf(absf(at.x) - home.block.h + .06) > .01 or absf(n.x) < .9 or at.x * n.x > 0: return 0.0
	if at.z > (3.49 if at.x < 0 else 2.36) or at.y > .9: return 0.0
	return .0155 if at.y > .851 else .0065

func _ray(a: Vector3, b: Vector3) -> Dictionary:
	return player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1, [player.get_rid()]))

## 按住 E 就落笔，跟着眼睛走
func scribble(press: bool) -> void:
	var spot := wall() if press else {}
	if spot.is_empty():
		_pen = false
		return
	var all: Array = life.s.get_or_add("doodle", [])
	var last: Array = all[-1] if all else []
	if _pen:
		var gap: float = last[2][-1].distance_to(spot.at)
		if gap < .009: return
		if gap > .3 or last[1].dot(spot.n) < .9: _pen = false   # 视线甩到别处去了
	if not _pen or last[2].size() >= RUN:
		var from := PackedVector3Array([last[2][-1]]) if _pen else PackedVector3Array()
		last = [hands.grasp.shade, spot.n, from]
		all.append(last)
		_art.append(_part_of())
	last[2].append(spot.at)
	_pen = true
	_drew = true
	_dry = 0.0
	_fresh += 1
	_ink -= 1
	_art[-1].mesh = ribbon(last)
	if not life.s.has("doodle_age"): nurse._say("蜡笔在墙上拖出一道印子！按住 E，头往哪儿转就画到哪儿", 0, 5)
	life.s.doodle_age = snappedf(life.years(), .01)
	_trim(all)
	if _ink <= 0:
		var toy = hands.grasp
		hands.let_loose()
		hands.toys.erase(toy)
		toy.queue_free()
		_pen = false
		_drew = false
		nurse._say("蜡笔磨秃了，只剩指甲盖那么一点", 0, 4)

## 这一按画过东西，松开时就不算撒手
func pen_up() -> bool:
	var was := _drew
	_drew = false
	_pen = false
	return was

func _trim(all: Array) -> void:
	var n := 0
	for q in all: n += q[2].size()
	while n > KEEP or all.size() > 160:
		n -= all[0][2].size()
		all.pop_front()
		_art.pop_front().queue_free()

func _part_of() -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = "涂鸦"
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.visibility_range_end = 30
	home.add_child(part)
	home.light.indoors(part)
	return part

static var _wax: StandardMaterial3D
## 一笔蜡：沿着点铺一条毛边的带子，浓一阵淡一阵
static func ribbon(stroke: Array) -> ArrayMesh:
	if _wax == null:
		_wax = StandardMaterial3D.new()
		_wax.vertex_color_use_as_albedo = true
		_wax.vertex_color_is_srgb = true
		_wax.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_wax.cull_mode = BaseMaterial3D.CULL_DISABLED
		_wax.roughness = .75
	var n: Vector3 = stroke[1]
	var pts: PackedVector3Array = stroke[2]
	var tint: Color = TINTS[stroke[0]]
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var colors := PackedColorArray()
	var index := PackedInt32Array()
	if pts.size() == 1: pts = PackedVector3Array([pts[0], pts[0] + n.cross(Vector3.UP) * .008])
	for i in pts.size():
		var way := pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]
		var side := n.cross(way).normalized() * (.0055 + .0018 * sin(i * 2.7 + pts[i].y * 90))
		var thick := .72 + .26 * sin(i * 1.9 + pts[i].x * 60 + pts[i].z * 70)
		for k: float in [-1, 0, 1]:
			verts.append(pts[i] + n * .0035 + side * k)
			norms.append(n)
			colors.append(Color(tint, thick * (.55 if k else 1.0)))
		if i == 0: continue
		var a := i * 3
		for k in 2: index.append_array([a - 3 + k, a - 2 + k, a + k, a - 2 + k, a + 1 + k, a + k])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _wax)
	return mesh

## 墙上的画一直在，长大了还能走过去看
func _show_doodle() -> void:
	for q in _art: if is_instance_valid(q): q.queue_free()
	_art.clear()
	if not life.active(): return
	var all: Array = life.s.get("doodle", [])
	for q in all:
		_art.append(_part_of())
		_art[-1].mesh = ribbon(q)
	if all.is_empty() or life.years() < 3: return
	var box := AABB(all[-1][2][0], Vector3.ZERO)
	for q in all:
		if q[1].dot(all[-1][1]) < .9 or absf((q[2][0] - all[-1][2][0]).dot(q[1])) > .1: continue
		for v in q[2]: box = box.expand(v)
	box = box.grow(.03)
	_plaque = Spot.make(home, Vector3(box.get_center().x, box.position.y, box.get_center().z), box.size, "看小时候的涂鸦", _recall)

func _recall() -> void:
	var name_: String = life.s.get("doodle_name", "")
	life.hud.say("%s岁那年拿蜡笔画的，%s。搬了多少回柜子，谁也没舍得刷掉" % ["一" if life.s.get("doodle_age", 2.0) < 2 else "两", "你非说是“%s”" % name_ if name_ else "谁也没看出来是什么"], 5)
	player.life.change(5, 2)

func _middle() -> Array:
	var last: Array = life.s.doodle[-1]
	return [last[2][last[2].size() / 2], last[1]]

## 画完一会儿，闲着的大人会走过来看，问你画的是什么
func _look_at_doodle(dt: float) -> void:
	if asking > 0:
		asking -= dt
		if asking <= 0: _titled("")
	if _fresh < 12 or _pen: return
	_dry += dt
	if _dry < 6 or nurse.who != null or player.held or nurse._rest > 0 or not life.at_home(): return
	var p = nurse._nearest_of(nurse._awake().filter(func(q): return q.act in nurse.PLAYFUL and q.steps.is_empty()))
	if p == null: return
	_fresh = 0
	nurse._start(p, "%s：咦，墙上那是什么？" % nurse.NAMES[p.who], [["起"], ["看画"]])

func _titled(word: String) -> void:
	asking = 0.0
	var me: String = nurse.NAMES[_asker] if _asker != null else first_carer()
	var fresh: bool = not life.s.has("doodle_name")
	if word:
		life.s.doodle_name = word
		player.life.change(5, 8)
		if _asker != null: nurse._warm(_asker, 3)
		life.hud.say("“%s！”　%s" % [word, "%s愣了一下，笑出了声：画的是我呀？" % me if word == me else "%s凑近了看：哦——%s呀，还真有点像" % [me, word]], 5)
		if fresh: Story.remember(life.s, life.day.date, "我拿蜡笔画了一墙，%s问是什么，我说是“%s”。" % [me, word])
	elif fresh and not life.s.get("scrawled", false):
		life.s.scrawled = true
		Story.remember(life.s, life.day.date, "我拿蜡笔在墙上画了一圈又一圈，谁也没看出来是什么。")

func first_carer() -> String: return nurse.First.closest(life.s)

# ───────── 小凳子、饼干罐 ─────────
func can_carry() -> bool:
	return walker() and not low and not player.held and hands.grasp == null and not on_stool() and player.global_position.distance_to(stool.global_position) < .95

func on_stool() -> bool:
	if not is_instance_valid(stool): return false
	var v: Vector3 = stool.to_local(player.global_position)
	return v.y > STEP - .08 and v.y < STEP + .3 and absf(v.x) < .34 and absf(v.z) < .3

func carry() -> void:
	if not can_carry(): return
	carrying = true
	_key = true
	stool.add_collision_exception_with(player)
	player.add_collision_exception_with(stool)
	nurse._say("你两手抱住小凳子，摇摇晃晃搬着走。再按一下放下", 300, 4)

func put_down() -> void:
	if not carrying: return
	carrying = false
	player.full = ""
	if not is_instance_valid(stool): return
	stool.position.y = 0
	stool.remove_collision_exception_with(player)
	player.remove_collision_exception_with(stool)

func _drag() -> void:
	var ahead := Vector3(-sin(player.facing()), 0, -cos(player.facing()))
	var want: Vector3 = player.global_position + ahead * .46
	want.y = home.global_position.y + .05
	stool.global_position.y = want.y
	stool.move_and_collide(want - stool.global_position)
	stool.global_rotation.y = lerp_angle(stool.global_rotation.y, player.facing(), .2)
	var lag: Vector3 = (stool.global_position - want).slide(Vector3.UP)
	if lag.length() > .6: return put_down()   # 卡在门框外头了，撒手
	if lag.length() > .02: player.move_and_collide(lag)   # 凳子顶着墙，人也过不去

func in_reach() -> bool:
	return is_instance_valid(jar) and hands.grasp == null and player.eye().distance_to(jar.global_position) < hands.REACH

func take_cookie() -> void:
	if not in_reach(): return
	if left <= 0: return nurse._say("你把手伸进去摸了一圈，只摸到点渣子", 5, 3)
	left -= 1
	var tween := create_tween()
	tween.tween_property(jar.lid, "position", Vector3(.05, .1, .04), .2)
	tween.tween_interval(.5)
	tween.tween_property(jar.lid, "position", Vector3(0, .055, 0), .25)
	hands.take(hands._add("饼干", jar.position))
	if player.held: return nurse._say("%s：就一块啊，一会儿还得吃饭呢" % nurse.NAMES[nurse.who.who], 0, 4)
	nurse._say("够着了！你捏出来一块饼干。点一下空格吃掉，也可以拿去给大人", 0, 5)
	if life.s.has("cookie"): return
	life.s.cookie = true
	player.life.change(5, 10)
	Story.remember(life.s, life.day.date, "我把小凳子搬到墙根，踩上去，自己够着了饼干罐。")

func eat(toy) -> void:
	hands.let_loose()
	hands.toys.erase(toy)
	toy.queue_free()
	player.life.change(1, 10)
	player.life.change(5, 5)
	var p = _seen_by()
	nurse._say("咔嚓咔嚓，又脆又甜，渣子掉了一身%s" % ("　%s：小馋猫，哪儿来的？" % nurse.NAMES[p.who] if p != null else ""), 0, 4)

## 会走了，管得就松些：只有站到高处、灶上开着火、门开着往外跑才拦
func danger() -> String:
	var you: Vector3 = nurse._you()
	if on_stool(): return "哎哟！站那么高，摔着怎么办！"
	var stove: Vector3 = home.spots["灶台"].look
	if home.flame.visible and Vector2(you.x - stove.x, you.z - stove.z).length() < 1.05: return "火开着呢，离远点！"
	var way_in: bool = house.people.any(func(p): return house.present(p) and p.actor.visible and absf(p.at.y) < .3 and absf(p.at.z - home.plan.d) < 2.2)
	if not way_in and nurse._door().is_open and you.z > home.plan.d - .9 and absf(you.x) < 1: return "哎！往哪儿跑！"
	return ""

# ───────── 递拖鞋 ─────────
func _slippers():
	for t in hands.toys: if t.title == "拖鞋": return t
	return null

## 家里人进了门，等你把拖鞋拿来。返回真就是不等了
func at_door(p, dt: float) -> bool:
	var shoes = _slippers()
	if shoes == null or not walker() or not life.at_home() or nurse.who != null or not shoes.visible: return _done_waiting()
	if _wait_for == null:
		if p.wait > 0: return true
		_wait_for = p
		_given = false
		life.hud.say("%s：我回来啦！%s" % [nurse.NAMES[p.who], "谁给我拿拖鞋呀？"], 5)
	elif _wait_for != p: return true
	p.wait += dt
	house._stand(p, dt)
	if _given:
		p.actor.bend(-.5 * sin(PI * minf(p.wait / 1.4, 1)))
		return p.wait > 1.4 and _done_waiting()
	if p.wait < 18: return false
	return _done_waiting()

func _done_waiting() -> bool:
	_wait_for = null
	return true

## 他正等着这样东西
func awaits(p, toy) -> bool: return toy.title == "拖鞋" and _wait_for == p and not _given

## 你把手里的东西递给他。返回真就是这里管了
func gift(p, toy) -> bool:
	var me: String = nurse.NAMES[p.who]
	if toy.title == "饼干":
		house.attend(p.who, 3.5)
		nurse._warm(p.who, 1)
		player.life.change(5, 3)
		nurse._say("%s弯下腰，假装咬了一大口：嗯！真香。你吃，你吃" % me, 0, 4)
		return true
	if not awaits(p, toy): return false
	_given = true
	p.wait = 0.0
	hands.let_loose()
	toy.hold_still(true)
	toy.hide()
	toy.away = 200.0
	nurse._warm(p.who, 4)
	player.life.change(5, 10)
	life.hud.say("%s：哎哟，谢谢宝贝！一天的累都没了" % me, 5)
	if not life.s.has("slippers"):
		life.s.slippers = true
		Story.remember(life.s, life.day.date, "%s一进门，我就抱着拖鞋跑了过去。" % me)
	return true

# ───────── 说话 ─────────
## 看着能叫出名字的：[嘴里怎么叫, 在哪, 看偏多少算, 多远]
func named() -> Array:
	var r := []
	if not walker() or life.years() < TALK: return r
	var spots: Dictionary = home.spots
	var at := func(p: Vector3) -> Vector3: return home.to_global(p)
	r.append(["发发", at.call(Vector3(0, .6, .7)), .4, 4.0])
	r.append(["视视", home.tv_glow.global_position, .2, 4.0])
	r.append(["床床", at.call(spots["床0"].look + Vector3.UP * .15), .35, 4.0])
	if spots.has("饭桌0"): r.append(["桌桌", at.call(spots["饭桌0"].look + Vector3.UP * .1), .22, 3.5])
	r.append(["锅锅", at.call(spots["灶台"].look + Vector3.UP * .1), .22, 3.5])
	r.append(["水水", at.call(spots["洗手"].look + Vector3.UP * .15), .22, 3.0])
	if is_instance_valid(stool): r.append(["凳凳", stool.global_position + Vector3.UP * (STEP + .03), .2, 3.0])
	if life.years() >= COLORS:
		for brick in _loose():
			r.append([COLOR_NAMES[brick.shade] + "积木", brick.global_position, .12, 2.5])
	if is_instance_valid(jar): r.append(["罐罐", jar.global_position, .16, 3.0])
	return r

static func proper(word: String) -> String:
	if THINGS.has(word): return THINGS[word]
	var calls: Dictionary = load("res://脚本/第一次.gd").CALLS
	for k in calls: if calls[k] == word: return k
	return {"灯灯":"灯", "门门":"门", "花花":"花"}.get(word, word)

## 空格连点两下，眼前是 it。返回真就是这里说了
func speak(it: Array) -> bool:
	if not walker(): return false
	var word: String = it[0]
	if asking > 0:
		_titled(word)
		return true
	if life.years() < TALK or not life.s.has("first_word"): return false
	nurse._coo.pitch_scale = 1.25
	nurse._coo.play()
	if it[1] >= 0: return _two_words(it[1])
	var known: Dictionary = life.s.get_or_add("words", {})
	var times: int = known.get(word, 0)
	known[word] = mini(times + 1, 99)
	var p = _near_one(5.0)
	var right := proper(word)
	var me: String = nurse.NAMES[p.who] if p != null else ""
	if times == 0:
		player.life.change(5, 3)
		if me: life.hud.say("你伸手指着：“啊？”　%s：这个呀？这是%s。跟我说，%s" % [me, right, "——".join(right.split(""))], 5)
		else: life.hud.say("你伸手指着，自己给它起了个名：“%s”" % word, 4)
	elif times < 3: life.hud.say("“%s！”%s" % [word, "　%s：对喽，%s！" % [me, right] if me else ""], 4)
	else: life.hud.say("“%s！”%s" % [right, "　%s：说得真清楚！" % me if me else ""], 4)
	if p != null: house.attend(p.who, 3.0)
	if times == 0 and known.size() == 8: Story.remember(life.s, life.day.date, "屋里的东西我差不多都叫得上名字了，见什么指什么。")
	return true

## 看着人说两个词：你看见他在干什么，就说什么
func _two_words(i: int) -> bool:
	var deed: String = DEEDS.get(house.doing(i), "") if life.years() >= PAIR else ""
	if deed == "" or nurse.who != null: return false
	house.attend(i, 4.0)
	var me: String = nurse.NAMES[i]
	life.hud.say("“%s，%s！”　%s：%s" % [me, deed, me, {"饭饭":"对，做饭呢，一会儿就能吃了", "扫扫":"你看见啦？抬抬小脚丫", "洗洗":"对，洗干净", "喂喂":"来，你也喂一声", "书书":"对，看书呢，这页没有画", "花花":"花花渴了，给它喝水"}.get(deed, "哎，看见啦？真会说")], 5)
	if not life.s.has("two_words"):
		life.s.two_words = true
		player.life.change(5, 10)
		Story.remember(life.s, life.day.date, "我头一回把两个词连起来说：“%s，%s。”" % [me, deed])
	return true

# ───────── 捉迷藏 ─────────
func concealed() -> bool:
	return life.at_home() and _seen_by() == null and (low or tucked())

func _playmate():
	return nurse._nearest_of(nurse._awake().filter(func(q): return q.act in nurse.PLAYFUL and q.steps.is_empty() and nurse._length(q.at, nurse._you()) < 9))

## 隔一阵，闲着的大人会约你玩；理不理他都行
func _invite(dt: float) -> void:
	_rest -= dt
	if _rest > 0 or nurse.who != null or nurse._rest > 0 or player.held or carrying or hands.grasp != null or asking > 0: return
	if life.years() < HIDE or not life.at_home() or life.day.hour < 8 or life.day.hour > 20: return
	_rest = 5.0
	var p = _playmate()
	if p == null or not nurse.sees(p): return
	_rest = 240.0
	nurse._start(p, "%s：咱们捉迷藏呀？你藏，我数到十　（按住 C 能趴下来钻）" % nurse.NAMES[p.who], [["起"], ["数"], ["寻"]])

## 自己先藏好，喊一声，闲着的人就来找
func call_out() -> bool:
	if life.years() < HIDE or nurse.who != null or not walker() or not concealed(): return false
	var p = _playmate()
	if p == null: return false
	_rest = 240.0
	nurse._cooed = false   # 他只听见喊，没听清在哪儿
	_plan_search()
	nurse._start(p, "%s：咦？谁在喊呀？我来找找" % nurse.NAMES[p.who], [["起"], ["寻"]])
	return true

func _plan_search() -> void:
	_places.clear()
	for k in ["沙发0", "床0", "灶台", "洗手", "台子0"]: if home.spots.has(k): _places.append(home.spots[k].at)
	if is_instance_valid(drape): _places.append(_by_drape())
	for i in range(_places.size() - 1, 0, -1):
		var j: int = life.rng.randi_range(0, i)
		var q := _places[i]
		_places[i] = _places[j]
		_places[j] = q
	_hold = 0.0

func _by_drape() -> Vector3: return home.floor_near(drape.spot + Vector3(0, 0, .6))

func _over() -> bool: return not life.at_home() or nurse.crying and nurse.loud > .3 or nurse._worst() < nurse.LOW or not walker()

## 大人这边的步子（抱娃.gd 的 _drive 转过来）。返回假就是不认识这一步
func step(p, what: Array, dt: float) -> bool:
	var me: String = nurse.NAMES[p.who]
	var t: float = nurse.t
	match what[0]:
		"看画":
			var spot := _middle()
			var to: Vector3 = home.floor_near(spot[0] * Vector3(1, 0, 1) + spot[1] * .75)
			if p.at.distance_to(to) > .35 and t < 20 and what.size() < 2:
				nurse._go(p, to, dt)
				return true
			if what.size() < 2:
				what.append(true)
				nurse.t = 0.0
				_asker = p.who
				asking = 26.0
				var mood: String = ["%s蹲下来看了半天：画得真热闹。这画的是什么呀？", "%s乐了：咱家出画家啦！快告诉我，画的是什么？", "%s：这是写的字还是画的画？跟我说说，是什么？", "%s捂住额头：我的墙哟……算了，画都画了。这是个什么呀？"][nurse.Plan._trait(life.s, p.who)] % me
				nurse._say(mood + "　（看着像什么，空格连点两下）", 0, 7)
			nurse._face(p, spot[0], dt)
			p.actor.bend(-.3)
			p.actor.head.rotation = Vector3(-.25, .18 * sin(t * 1.3), 0)
			if t > 5: house._stand(p, dt)
			if asking <= 0 or t > 27: nurse._next()
		"数":
			if _over(): nurse._free(); return true
			nurse._face(p, p.at * 2 - nurse._you(), dt)   # 背过身，捂上眼睛
			p.actor.bend(-.12)
			for i in 2: p.actor.reach(i, Vector3((i * 2 - 1) * .065, 1.53, -.17))
			var n := int(t / 1.1)
			if n != int((t - dt) / 1.1) and n in [1, 4, 7]: nurse._say("%s捂着眼睛：%s" % [me, {1:"一、二、三……", 4:"四、五、六……", 7:"七、八、九……"}[n]], 0, 3)
			if t > 11:
				_plan_search()
				nurse._cooed = false
				nurse._say("%s：十！藏好没有？我来找啦——" % me, 0, 3)
				nurse._next()
		"寻": _seek(p, dt)
		"藏": _hide_away(p, what, dt)
		_: return false
	return true

func _seek(p, dt: float) -> void:
	if _over(): return nurse._free()
	var me: String = nurse.NAMES[p.who]
	var you: Vector3 = nurse._you()
	var gap: float = Vector2(p.at.x - you.x, p.at.z - you.z).length()
	# 躲在窗帘后头：一动布就晃，他就看出来了
	var shaken: bool = veiled() and drape.stir > .1 and gap < 2.2
	if nurse.t > .8 and (nurse.sees(p) and gap < 4.5 or gap < (.3 if veiled() else .55) or shaken):
		player.life.change(5, 8)
		nurse._warm(p.who, 2)
		nurse._say("%s%s：找——到——你——啦！%s" % ["窗帘动了一下。" if shaken else "", me, "该我藏了，你来找我！"], 0, 4)
		return nurse._then([["藏"]])
	if nurse._cooed:   # 你自己憋不住出了声
		nurse._cooed = false
		if gap > .8:
			_places.push_front(you)
			nurse._goal = Vector3.INF
			nurse._say("%s竖起耳朵：嗯？谁在笑？" % me, 5, 2)
	if _places.is_empty():
		player.life.change(5, 12)
		nurse._warm(p.who, 3)
		nurse._say("%s转了一大圈：哎呀，找不着，我认输！快出来吧" % me, 0, 5)
		if not life.s.has("hid"):
			life.s.hid = true
			Story.remember(life.s, life.day.date, "捉迷藏，我缩成一团一声不吭，%s把屋里找了个遍也没找着。" % me)
		return nurse._free()
	if nurse._go(p, home.floor_near(_places[0]), dt):
		_hold += dt
		p.actor.head.rotation.y = 1.2 * sin(_hold * 3.6)
		if _hold < dt * 1.5 and veiled() and _places[0].distance_to(_by_drape()) < .1: nurse._say("%s站在窗帘跟前：这帘子怎么鼓了一块？……嗯，大概是风" % me, 0, 3)
		elif _hold < dt * 1.5: nurse._say("%s：%s" % [me, ["这儿没有……", "是不是在这儿？……也没有", "奇怪了，跑哪儿去了？", "床上没有，柜子里也没有……"].pick_random()], 0, 2.5)
		if _hold > 1.9:
			_hold = 0.0
			_places.pop_front()

## 换他藏：找个你这会儿看不见的地方蹲下，等你走过去找
func _hide_away(p, what: Array, dt: float) -> void:
	if _over(): return nurse._free()
	var me: String = nurse.NAMES[p.who]
	if what.size() < 2:
		var list := []
		for k in ROOMS:
			if home.spots.has(k) and not _in_view(home.spots[k].at) and home.spots[k].at.distance_to(nurse._you()) > 1.8: list.append(k)
		_hiding = list[life.rng.randi_range(0, list.size() - 1)] if list else "床0"
		what.append("走")
	var spot: Vector3 = home.spots[_hiding].at
	if what[1] == "走":
		if nurse._go(p, spot, dt * nurse.HURRY) or nurse.t > 25:
			what[1] = "蹲"
			nurse.t = 0.0
			nurse._say("脚步声没了。%s藏好了" % me, 0, 3)
		return
	house._turn(p, home.spots[_hiding].look, dt)
	nurse._idle_pose(p)
	p.actor.squat(1.3)
	p.actor.position.y += p.at.y + .018
	p.actor.bend(-.5)
	for i in 2: p.actor.reach(i, Vector3((i * 2 - 1) * .1, 1.45, -.2))
	var chest: Vector3 = home.to_global(p.at + Vector3.UP * .75)
	if player.eye().distance_to(chest) < 1.7 and _facing(chest, .6, 1.7) and hands._clear(player.eye(), chest):
		player.life.change(5, 10)
		nurse._warm(p.who, 2)
		life.hud.say("%s：哎呀，被你找着啦！" % me, 4)
		return nurse._free()
	if fmod(nurse.t, 18.0) < dt and nurse.t > 10: nurse._say("%s那边传来一声憋不住的笑" % ROOMS[_hiding], 0, 3)
	if nurse.t > 80:
		nurse._say("%s自己站了起来：不来找我呀？那我忙去了" % me, 0, 3)
		nurse._free()

func _in_view(at: Vector3) -> bool: return hands._clear(player.eye(), home.to_global(at + Vector3.UP * .8))
