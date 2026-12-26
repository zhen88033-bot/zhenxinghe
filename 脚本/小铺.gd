extends Node3D
## 自家开店的人家，楼下路边那间小铺：柜台、货架、招牌，柜台后头给你搁一只提篮。开着门时有街坊来买东西。
## 正面朝 +Z。摆在哪儿由 出门.gd 挑。
const Actor := preload("res://脚本/旅人.gd")
const FLOOR := .1
const OWNER := Vector3(.55, FLOOR, .42)       ## 看店的站这儿
const HELPER := Vector3(-.5, FLOOR, .2)       ## 抱着你来的站这儿
const DOORWAY := Vector3(1.86, 0, 2.0)        ## 从柜台右边的口子进去
const ENTER := [Vector3(1.86, FLOOR, .25), HELPER]
const BASKET := Vector3(-1.4, .56, .42)
const COUNTER := Vector3(.25, 0, 1.95)
const KINDS := {
	"开小饭馆的":["家常饭馆","来碗刀削面，多搁辣子","好嘞，坐那儿等一会儿"],
	"开小卖部的":["便民小卖部","来瓶汽水，再拿包盐","三块五，盐在这儿"],
	"卖羊肉的":["草原羊肉铺","割二斤羊腿肉，包饺子","这块好，肥瘦正合适"],
	"开修车铺的":["修车铺","师傅，这链子老掉","搁这儿吧，一会儿就得"],
	"开五金店的":["五金日杂","有没有这么粗的螺丝？","有，要几个？"],
	"开早点摊的":["早点铺","焙子夹个鸡蛋，再来碗豆浆","焙子刚出炉，烫手啊"],
	"开服装店的":["新时尚服装","这件有没有大一号的？","有，我给你找"],
	"开理发店的":["小时候理发店","剪短点儿，夏天凉快","坐这儿，围布给你系上"]}

var life
var job := ""
var trade: Array
var open := false
var customer: Actor            # 站在柜台前的那位
var served := 0
var _shoppers: Array[Actor] = []
var _who: Actor
var _t := 0.0
var _from := Vector3.ZERO
var _phase := 0.0
var _stage := ""
var _wait := 3.0
var _lamp := OmniLight3D.new()

## 家里是不是有间铺子，是谁那一行：[干哪行, 该谁看着]
static func of(s: Dictionary) -> Array:
	for i in 2:
		var j: String = [s.fjob, s.mjob][i]
		if KINDS.has(j): return [j, i]
	return []

func setup(owner_life, what: String) -> void:
	life = owner_life
	job = what
	trade = KINDS[what]
	name = "自家小铺"
	var s := Shaper.new(hash(what))
	var wall: Color = {"卖羊肉的":Color("a8483c"), "开小卖部的":Color("4f8f7a"), "开服装店的":Color("8a6a96"), "开理发店的":Color("4c7398")}.get(what, Color("b98a52"))
	var wood := Color("94623e")
	s.solid_box(-2.2, -.05, -1.35, 2.2, FLOOR, 1.35, Shaper.CONCRETE, Color("b9b3a6"))
	s.solid_box(-2.2, FLOOR, -1.35, 2.2, 2.7, -1.25, Shaper.PLASTER, Color("efe6d2"))
	for x: float in [-2.2, 2.1]: s.solid_box(x, FLOOR, -1.25, x + .1, 2.7, 1.3, Shaper.PLASTER, Color("efe6d2"))
	s.box(-2.4, 2.7, -1.5, 2.4, 2.8, 1.95, Shaper.METAL, wall)
	for i in 12: s.box(-2.4 + i * .4, 2.5, 1.93, -2.2 + i * .4, 2.72, 1.97, Shaper.CLOTH, wall if i % 2 else Color("f4ecd8"))
	s.box(-2.1, 2.82, 1.5, 2.1, 3.42, 1.6, Shaper.PAINT, wall)
	s.box(-2.15, 2.78, 1.48, 2.15, 2.83, 1.62, Shaper.WOOD, wood)
	# 柜台只到左边三分之一处，提篮前头是一截矮栅栏，躺着也看得见街上
	s.solid_box(-.8, FLOOR, .95, 1.4, .92, 1.35, Shaper.WOOD, wood)
	s.box(-.86, .92, .9, 1.46, .97, 1.4, Shaper.WOOD, wood.lightened(.15))
	s.solid_box(-2.1, FLOOR, 1.25, -.8, .46, 1.31, Shaper.WOOD, wood.darkened(.1))
	for k in 3:   # 靠墙的货架
		s.box(-2.0, .75 + k * .6, -1.25, 1.9, .79 + k * .6, -.9, Shaper.WOOD, wood)
	for x: float in [-2.0, -.05, 1.86]: s.box(x, FLOOR, -1.25, x + .05, 2.2, -.9, Shaper.WOOD, wood)
	# 提篮搁在一只木箱上
	s.solid_box(-1.75, FLOOR, .0, -1.05, .46, .95, Shaper.WOOD, wood.lightened(.08))
	s.box(-1.72, .46, .03, -1.08, .54, .92, Shaper.QUILT, Color("f0c9a8"))
	for q in [[-1.76, -1.71, -.01, .96], [-1.09, -1.04, -.01, .96]]: s.box(q[0], .46, q[2], q[1], .66, q[3], Shaper.WOOD, Color("c79a5d"))
	for z: float in [-.01, .91]: s.box(-1.76, .46, z, -1.04, .62, z + .05, Shaper.WOOD, Color("c79a5d"))
	_goods(s)
	s.tube(Vector3(0, 2.7, .2), Vector3(0, 2.36, .2), .008, .008, 6, Shaper.PLAIN, Color("2c2c2c"))
	s.ell(Vector3(0, 2.3, .2), Vector3(.05, .07, .05), 12, 8, Shaper.GLOW, Color("fff0cf"))
	add_child(s.build("铺面"))
	_lamp.position = Vector3(0, 2.2, .3)
	_lamp.omni_range = 4.5
	_lamp.light_energy = .8
	_lamp.light_color = Color("ffe3b5")
	_lamp.distance_fade_enabled = true
	_lamp.distance_fade_begin = 40
	add_child(_lamp)
	preload("res://脚本/招牌.gd").new().mount(self, Transform3D(Basis.IDENTITY, Vector3(0, 2.83, 1.6)), trade[0], 4.2, .64)

func _goods(s: Shaper) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(job)
	var tones := [Color("c94f3d"), Color("e0b04a"), Color("3f7d8c"), Color("f1ead9"), Color("6d8f4e")]
	match job:
		"卖羊肉的":
			s.tube(Vector3(-.7, 2.1, .1), Vector3(1.3, 2.1, .1), .018, .018, 8, Shaper.CHROME, Color("c9ced0"))
			for i in 4:
				s.ell(Vector3(-.5 + i * .55, 1.72, .1), Vector3(.12, .3, .08), 14, 10, Shaper.PLAIN, Color("b9554a").lerp(Color("e8cdb6"), .15 * i))
				s.tube(Vector3(-.5 + i * .55, 2.1, .1), Vector3(-.5 + i * .55, 1.98, .1), .008, .008, 6, Shaper.CHROME, Color("c9ced0"))
			s.box(-.4, .97, 1.0, .3, 1.02, 1.3, Shaper.WOOD, Color("d3b083"))
		"开服装店的":
			s.tube(Vector3(-.7, 2.05, -.3), Vector3(1.7, 2.05, -.3), .018, .018, 8, Shaper.CHROME, Color("c9ced0"))
			for i in 9: s.box(-.6 + i * .25, 1.2, -.42, -.56 + i * .25, 2.0, -.16, Shaper.CLOTH, tones[i % 5].lerp(Color("8a6a96"), .3))
		"开理发店的":
			s.box(-.5, 1.1, -1.24, .7, 2.1, -1.2, Shaper.CHROME, Color("dfe7ea"))
			for i in 5: s.tube(Vector3(1.6, 1.3 + i * .16, 1.42), Vector3(1.6, 1.46 + i * .16, 1.42), .07, .07, 14, Shaper.PLAIN, [Color("c0392b"), Color("f5f5f0"), Color("2f5f9e")][i % 3], true)
		"开修车铺的":
			for i in 4: s.path(range(17).map(func(k): return Vector3(-.5 + i * .62 + cos(TAU * k / 16) * .27, 1.85 + sin(TAU * k / 16) * .27, -1.15)), .03, 8, Shaper.PLAIN, Color("26282b"))
		"开早点摊的", "开小饭馆的":
			for i in 4: s.tube(Vector3(.0, .97 + i * .1, 1.14), Vector3(.0, 1.06 + i * .1, 1.14), .24, .24, 20, Shaper.WOOD, Color("c79a5d"), true)
			s.ell(Vector3(.95, 1.02, 1.14), Vector3(.2, .1, .2), 18, 8, Shaper.METAL, Color("5a5f63"))
	for k in 3:
		for i in 12:
			var x := -1.86 + i * .31
			if absf(x - .0) < .1: continue
			var h := rng.randf_range(.16, .36)
			var y := .79 + k * .6
			var c: Color = tones[rng.randi_range(0, 4)]
			if rng.randf() < .5: s.box(x - .1, y, -1.2, x + .1, y + h, -.98, Shaper.PAINT, c)
			else: s.tube(Vector3(x, y, -1.08), Vector3(x, y + h, -1.08), .075, .06, 12, Shaper.GLOSS, c, true)

func basket() -> Vector3: return to_global(BASKET)

# ───────── 来买东西的 ─────────
func _make() -> void:
	var a := Actor.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([job, _shoppers.size()])
	a.gear = false
	a.long_hair = _shoppers.size() % 2 == 1
	a.coat = Color.from_hsv(rng.randf(), .35, .62)
	a.pants = Color.from_hsv(.6, .2, rng.randf_range(.2, .4))
	a.hair = Color("2b2326")
	a.grown(["会计","社区网格员","家政阿姨"][rng.randi()%3] if a.long_hair else ["公务员","开出租的","工厂工人"][rng.randi()%3],a.long_hair,rng.randi(),rng.randi_range(24,60))
	add_child(a)
	a.hide()
	_shoppers.append(a)

func _alpha(a: Actor, v: float) -> void:
	for part: GeometryInstance3D in a.find_children("*", "GeometryInstance3D", true, false): part.transparency = v

## clear：从铺子前头这个地方走过来，路上有没有东西挡着
func tick(dt: float, trading: bool, clear: Callable) -> void:
	open = trading
	_lamp.visible = trading and life.day.hour > 16.5
	if _stage == "":
		customer = null
		if not trading: return
		_wait -= dt
		if _wait > 0: return
		if _shoppers.size() < 3: _make()
		_who = _shoppers[served % _shoppers.size()]
		_from = Vector3.ZERO
		for i in 6:
			var q := COUNTER + Vector3(0, 0, 7.5).rotated(Vector3.UP, [-.9, .9, -.4, .4, 0.0, -1.2][(i + served) % 6])
			if range(1, 9).all(func(k): return clear.call(to_global(COUNTER.lerp(q, k / 8.0)))):
				_from = q
				break
		if _from == Vector3.ZERO:
			_wait = 6.0
			return
		_stage = "来"
		_who.position = _from
		_who.show()
	_t += dt
	match _stage:
		"来", "走":
			var to := COUNTER if _stage == "来" else _from
			var way := to - _who.position
			_who.rotation.y = lerp_angle(_who.rotation.y, atan2(-way.x, -way.z), minf(1, dt * 8))
			_who.position = _who.position.move_toward(to, 1.2 * dt)
			_phase += dt * 8.6
			_who.pose(_who.rotation.y, 0, _phase, false, false, false, false, false, Vector3(0, 0, -1.2))
			var far := _who.position.distance_to(_from)
			_alpha(_who, 1 - smoothstep(0, 1.4, far) if far < 1.5 else 0.0)
			if way.length() > .02: return
			_t = 0.0
			if _stage == "来":
				_stage = "买"
				customer = _who
			else:
				_who.hide()
				_stage = ""
				_wait = 7.0 + served % 3 * 4.0
		"买":
			_who.pose(lerp_angle(_who.rotation.y, 0.0, minf(1, dt * 6)), 0, 0, false, false)
			_who.reach(1, Vector3(.16, 1.12 + .03 * sin(_t * 3), -.42))
			_who.head.rotation = Vector3(-.12, .5 if _t > 4 else 0.0, 0)
			var near: bool = life.player.eye().distance_to(global_position) < 9
			if near and _t > .8 and _t - dt <= .8: life.hud.say("街坊：%s" % trade[1], 3)
			if near and _t > 4 and _t - dt <= 4: life.hud.say("柜台后头：%s" % trade[2], 3)
			if near and _t > 5 and _t - dt <= 5:
				match job:
					"开小饭馆的", "开早点摊的": Foley.play(_who, Foley.PLATE, -12.0)
					"开修车铺的": Foley.play(_who, Foley.WRENCH, -12.0)
					"开服装店的": Foley.play(_who, Foley.CLOTH, -13.0)
					"开理发店的": Foley.play(_who, Foley.SNIP, -12.0)
					_: Foley.play(_who, Foley.BAG, -13.0)
			if _t < 9: return
			_t = 0.0
			customer = null
			served += 1
			_stage = "走"

## 你在柜台后头冲人咿呀：站在跟前的那位会逗你
func babble() -> bool:
	if customer == null or life.player.eye().distance_to(global_position) > 6: return false
	_t = minf(_t, 6.0)
	life.hud.say("街坊探过头来：哟，还有个小掌柜呢！%s" % ["多少钱呀，小掌柜？", "笑一个，笑一个", "这眼睛，跟你爸一模一样"][served % 3], 4)
	life.player.life.change(5, 4)
	return true
