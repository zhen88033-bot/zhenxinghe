extends Node3D
## 星兜沟农场：村子东北、大路东边，沿一条东西向的农场路排开。农、林、牧、渔都在这儿，全在走得到的地方亲手干。
## 坐标是农场自己的：x 向东，z 向南，农场路在 z=0。路北是场部、菜地、大棚、牧场，路南是林带苗圃、羊圈、鱼塘。
## 这里管共用的：手里拿着什么、一下一下按住干活、一筐筐的货、工钱、换工装、过了几个钟头。各片地的活在自己的脚本里。
const Book := preload("res://脚本/农场账.gd")
const Art := preload("res://脚本/农场造型.gd")
const Carry := preload("res://脚本/搬货.gd")
const NAME := "星兜沟农场"
const AT := Vector3(300,0,-185.6)     ## 路口正好从大路边两棵杨树中间穿出去
const GATE := Vector3(-198,0,0)       ## 农场路接大路的口
const AREAS := [["场部","res://脚本/农场场部.gd",Vector3(-112,0,-17)],["菜地","res://脚本/菜地.gd",Vector3(-74,0,-20)],["大棚","res://脚本/大棚.gd",Vector3(-22,0,-19)],
	["牧场","res://脚本/奶牛牧场.gd",Vector3(62,0,-12)],["苗圃","res://脚本/苗圃.gd",Vector3(-110,0,20)],["羊圈","res://脚本/羊圈.gd",Vector3(-34,0,22)],["鱼塘","res://脚本/鱼塘.gd",Vector3(74,0,34)]]
const NEAR := 230.0
## 这几块地上的野草要拔掉，农场坐标
const CLEAR := [Rect2(-206,-5,360,10),Rect2(-126,-34,32,34),Rect2(-92,-46,34,46),Rect2(-54,-52,64,52),Rect2(36,-62,54,62),Rect2(-136,3,54,40),Rect2(-48,3,30,28),Rect2(46,14,56,42)]

class Down extends Node3D:
	var farm
	func prompt() -> String: return farm.down_words()
	func use() -> void: farm.put_down()

var world: Travel
var player: Player
var hud
var day: DayNight
var areas := {}            # 名字 -> 那片地
var hand := {}             # {kind, title, node, two, q（筐里的货）, n, crop}
var drops := []            # 搁在地上的农具：[info, 节点, 按得着的地方]
var crates := []           # 摆着的筐：[账上那条, 节点, 按得着的地方]
var duty := ""             # 换了工装在哪片上岗
var clock := 0.0
var awake := false
var _down := Down.new()
var _press := {}           # 正按住干的活：{spot, t, need, beat, k, each, done, still}
var _swing := 0.0
var _stale := false        # 刚读了档，还没照账摆
var _shift := 0.0
var _pay_who := ""
var _step := 0.0

func setup(travel: Travel, owner_hud) -> void:
	world = travel
	player = travel.player
	hud = owner_hud
	day = travel.day_night
	position = AT
	_down.farm = self
	add_child(_down)
	process_physics_priority = 26
	_ground()
	for q in AREAS:
		var a = load(q[1]).new()
		a.name = q[0]
		a.farm = self
		a.player = player
		a.position = q[2]
		add_child(a)
		areas[q[0]] = a
		a.build()
		a.staff()
	_scenery()
	_weed()
	_zone(NAME,Vector3(-20,0,-2),Vector3(260,10,110))
	hud.atlas.network.lay(Vector2(AT.x+GATE.x,AT.z),Vector2(AT.x+138,AT.z),5.2)
	hud.atlas.places[NAME] = Vector2(AT.x+GATE.x+12,AT.z)
	for q in [["农场场部","场部"],["农场大棚","大棚"],["奶牛牧场","牧场"],["农场鱼塘","鱼塘"],["农场菜地","菜地"],["农场苗圃","苗圃"],["农场羊圈","羊圈"]]:
		var p: Vector3 = AT+areas[q[1]].position
		hud.atlas.places[q[0]] = Vector2(p.x,p.z)
	player.life.restored.connect(reset)

func _zone(title: String, at: Vector3, size: Vector3) -> void:
	var a := Area3D.new()
	a.name = title
	a.add_to_group("地名",true)
	a.collision_layer = 0
	a.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	cs.shape.size = size
	a.add_child(cs)
	add_child(a)
	a.position = at+Vector3.UP*4

# ───────── 地面和景 ─────────
func _ground() -> void:
	var s := Shaper.new(901)
	s.box(GATE.x-6,0.0,-2.6,140,0.035,2.6,Shaper.CONCRETE,Color("a09c92"),{ny=null})
	for e: float in [-1,1]: s.box(GATE.x-4,0.0,e*3.1-0.5,140,0.02,e*3.1+0.5,Shaper.SOIL,Color("8a7454"),{ny=null})
	# 场部和各片门前的硬地
	for q in [[-126,-32,-97,-3.4],[-46,-9.5,4,-3.4],[40,-13,86,-3.4],[-44,3.4,-24,12],[48,3.4,66,16]]:
		s.box(q[0],0.0,q[1],q[2],0.022,q[3],Shaper.SOIL,Color("9c8763"),{ny=null})
	# 路口的门架和牌子
	for z: float in [-4.6,4.6]:
		s.solid_box(-190.4,0,z-0.35,-189.7,4.6,z+0.35,Shaper.BRICK,Shaper.C.brick)
		s.box(-190.5,4.6,z-0.45,-189.6,4.75,z+0.45,Shaper.CONCRETE,Shaper.C.conc)
	s.box(-190.25,4.75,-5.2,-189.85,5.9,5.2,Shaper.PAINT,Color("b3352a"))
	add_child(s.build("农场路"))
	for side: float in [-1,1]: Carry.text(self,"星 兜 沟 农 场",Vector3(-190.05+side*0.22,5.32,0),0.78,Color("ffe9b0"),side*PI/2,160)
	# 每片地一块指路的木牌，朝着来的方向
	for q in [[-121,-3.9,"场部　过秤收菜"],[-79,-3.9,"菜地　可包"],[-41,-3.9,"大棚"],[44,-3.9,"奶牛牧场"],[-128,3.9,"林带苗圃"],[-42,3.9,"羊圈鸡舍"],[50,3.9,"鱼塘"]]:
		var b := Shaper.new(902)
		Art.board(b,0,0,1.5,0.5,1.25,Color("3f6a4a"))
		var m := b.build("路牌")
		m.visibility_range_end = 120
		add_child(m)
		m.position = Vector3(q[0],0,q[1])
		m.rotation.y = -PI/2
		for f in 2: Carry.text(m,q[2],Vector3(0,1.5,0.06 if f==0 else -0.02),0.2,Color("f4ecd8"),f*PI,45)

## 远处看的大田：路北玉米、油葵，跟着季节高矮不同
var _tall: MultiMeshInstance3D
var _heads: MultiMeshInstance3D
var _season := -1
func _scenery() -> void:
	_tall = _rows("玉米",Rect2(-92,-76,34,24),0.85,0.5)
	_heads = _rows("向日葵",Rect2(-54,-80,70,20),1.05,0.7)
	var s := Shaper.new(903)
	for q in [Rect2(-93,-77,36,26),Rect2(-55,-81,72,22)]: s.box(q.position.x,0,q.position.y,q.end.x,0.03,q.end.y,Shaper.SOIL,Color("7a6246"),{ny=null})
	add_child(s.build("大田"))

func _rows(kind: String, area: Rect2, dx: float, dz: float) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = load("res://资源/网格/物件_%s%d.res"%[kind,1])
	var nx := int(area.size.x/dx)
	var nz := int(area.size.y/dz)
	mm.instance_count = nx*nz
	for i in nx*nz:
		var at := Vector3(area.position.x+(i%nx+0.5)*dx+rng.randf_range(-0.08,0.08),0,area.position.y+(i/nx+0.5)*dz+rng.randf_range(-0.06,0.06))
		mm.set_instance_transform(i,Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*rng.randf_range(0.88,1.1)),at))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.visibility_range_end = 210
	add_child(n)
	return n

func _dress_season() -> void:
	var q := day.quarter()
	if day.preview>=0: q = [0,0,1,1,1,2,3,3][day.preview]
	if q==_season: return
	_season = q
	var tall: float = [0.22,0.75,1.0,0.0][q]
	for n in [_tall,_heads]:
		n.visible = tall>0
		n.scale.y = maxf(tall,0.05)
	for a in areas.values(): a.refresh()

## 冬天地冻着
func frozen() -> bool: return _season==3
func season() -> int: return _season

## 场地上原来的野草拔掉：全村的草是一格一格的批量实例，落在场地里的缩没
func _weed() -> void:
	var grass := world.get_node_or_null("../点缀/野草野花")
	if not grass: return
	var rects := CLEAR.map(func(r: Rect2) -> Rect2: return Rect2(r.position+Vector2(AT.x,AT.z),r.size))
	for n in grass.get_children():
		if not n is MultiMeshInstance3D: continue
		var cell := Rect2(n.position.x-15,n.position.z-15,30,30)
		var hit := rects.filter(func(r: Rect2) -> bool: return r.intersects(cell))
		if hit.is_empty(): continue
		var mm: MultiMesh = n.multimesh.duplicate()
		var kept: Array[Transform3D] = []
		for i in mm.instance_count:
			var t := mm.get_instance_transform(i)
			var p := Vector2(t.origin.x+n.position.x,t.origin.z+n.position.z)
			if not hit.any(func(r: Rect2) -> bool: return r.has_point(p)): kept.append(t)
		mm.instance_count = kept.size()
		for i in kept.size(): mm.set_instance_transform(i,kept[i])
		n.multimesh = mm

# ───────── 账 ─────────
func book() -> Dictionary: return Book.book(player.life)
func today() -> Dictionary: return Book.today(book(),day.date)
func now() -> float: return day.date*24.0+(day._awake_hour if day.dream>0 else day.hour)
func say(words: String, sec := 3.5) -> void: hud.say(words,sec)
func earn(sum: int) -> void:
	player.life.data.cash += sum
	Foley.play(player,Foley.COIN,-9.0)

## 干完一件，工钱记在谁账上
func owe(who: String, title: String, minutes: float, grade := 1.0) -> int:
	var b := book()
	var n: int = b.done.get(who,0)
	var sum := Book.pay(minutes*(1.0 if player.can_drive else 0.5),grade,n)
	b.done[who] = mini(n+1,1000000)
	b.owed[who] = mini(b.owed.get(who,0)+sum,1000000)
	if player.life.data.enabled:
		player.life.change(3,-2)
		player.life.change(4,-3)
	say("%s　¥%d 记上了，找%s领"%[title,sum,who])
	return sum

## 换上工装：段姨的大棚、乌兰的牧场
func wear(who: String) -> void:
	if duty==who:
		take_off("工装挂回去了")
		return
	if not player.can_drive: return say("你还小，搭把手行，上班等满十八岁")
	var h := day.hour
	if h<5 or h>=20: return say("五点开工，晚上八点收工，这会儿没活")
	if duty: take_off("")
	duty = who
	player._avatar.uniform("农工")
	Foley.play(player,Foley.CLOTH)
	say("工装穿好了，上岗了　活自己看着干，干完一件记一件的钱")

func take_off(words: String) -> void:
	if duty=="": return
	duty = ""
	player._avatar.uniform("")
	if words: say(words)

func _accrue(hours: float) -> void:
	var t := today()
	if not t.has("base"): t.base = 0
	_shift += hours
	var due := mini(Book.BASE,t.base+floori(_shift*Book.BASE/Book.BASE_HOURS))
	if due>t.base:
		var who: String = {"大棚":"段姨","牧场":"乌兰"}[duty]
		var b := book()
		b.owed[who] = b.owed.get(who,0)+due-t.base
		_shift -= (due-t.base)*Book.BASE_HOURS/Book.BASE
		t.base = due

# ───────── 手 ─────────
## 手上没别处的东西，能在农场干活
func ready_hands() -> bool:
	return not player.baby and not player.held and not player.riding and (player.spare==null or player.spare==_down)

func holds(kind: String) -> bool: return hand.get("kind","")==kind
func empty() -> bool: return hand.is_empty()

func take(info: Dictionary) -> bool:
	if hand:
		say("手里还拿着%s"%hand.title)
		return false
	if not ready_hands():
		say("腾不出手")
		return false
	hand = info
	info.node = Art.show(info.mesh)
	add_child(info.node)
	player.spare = _down
	_swing = 0
	Foley.play(player,Foley.CLOTH if info.two else Foley.WOOD,-14.0)
	_pose()
	return true

func take_tool(kind: String) -> bool: return take({kind=kind,title=kind,mesh=Art.tool_mesh(kind),two=false})
func take_load(kind: String, title := "") -> bool: return take({kind=kind,title=title if title else kind,mesh=Art.load_mesh(kind),two=true})

## 手里的东西没了：用掉了、交出去了
func clear() -> Dictionary:
	var was := hand
	hand = {}
	if was and is_instance_valid(was.node): was.node.queue_free()
	if player.spare==_down: player.spare = null
	return was

func down_words() -> String: return "放下%s"%hand.title if hand else ""

func front(far := 0.75) -> Vector3:
	var p := to_local(player.global_position)+Basis(Vector3.UP,player.facing())*Vector3(0,0,-far)
	return Vector3(p.x,maxf(0.03,to_local(player.global_position).y),p.z)

func put_down() -> void:
	if hand.is_empty(): return
	var at := front()
	var was := clear()
	if was.has("q"):
		was.q.at = "地"
		was.q.pos = at
		sync()
		return
	var n: Node3D = Art.show(was.mesh)
	add_child(n)
	n.position = at
	n.rotation.y = player.facing()
	if not was.two:
		n.rotation = Vector3(-PI/2+0.02,player.facing()+0.5,0)
		n.position.y = at.y+0.05
	var item := [was,n]
	item.append(Carry.handle(self,at,Vector3(0.7,0.45,0.7),func() -> String: return "拿起%s"%was.title if empty() and ready_hands() else "",func() -> void: _pick(item)))
	drops.append(item)
	if drops.size()>12: _drop_gone(drops[0])

func _pick(item: Array) -> void:
	var info: Dictionary = item[0]
	_drop_gone(item)
	take(info)

func _drop_gone(item: Array) -> void:
	drops.erase(item)
	item[1].queue_free()
	item[2].queue_free()

func _pose() -> void:
	if hand.is_empty() or not is_instance_valid(hand.node): return
	var n: Node3D = hand.node
	n.visible = not player.riding and not player.locked
	var away := player.third_person
	var a: Node3D = player._avatar
	var turn := Basis(Vector3.UP,player.facing())
	if hand.two:
		var at := player.cam.global_transform*Vector3(0,-0.62,-0.72)
		if away: at = player.global_position+turn*Vector3(0,0.82,-0.42)
		n.global_transform = Transform3D(turn,at)
		if away and a.visible: for i in 2: a.reach(i,a.to_local(n.global_transform*Vector3((i*2-1)*0.24,0.16,0.03)))
		return
	# 农具：头朝前下方，一下一下抡
	var lift := sin(clampf(_swing,0,1)*PI)
	var tip := Basis(Vector3.RIGHT,0.95+lift*0.95)
	if away:
		n.global_transform = Transform3D(turn*tip,player.global_position+turn*Vector3(0.16,1.0+0.12*lift,-0.32))
		if a.visible:
			a.reach(1,a.to_local(n.global_transform*Vector3(0,0.02,0)))
			a.reach(0,a.to_local(n.global_transform*Vector3(0,-0.32,0)))
	else:
		n.global_transform = Transform3D(player.cam.global_basis*Basis(Vector3.UP,0.12)*tip,player.cam.global_transform*Vector3(0.24,-0.34+0.1*lift,-0.42))

# ───────── 按住干活 ─────────
func pressing() -> bool:
	if player._key(KEY_E)>0: return true
	return player.preferences.get("mouse_use",true) and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)

## 对准 spot 按住 need 秒才干完，每 beat 秒一下，叫 each(第几下)。still 返回假就断了
func hold(spot: Node3D, need: float, done: Callable, each := Callable(), beat := 0.6, still := Callable()) -> void:
	_press = {spot=spot,t=0.0,need=need,beat=beat,k=0,done=done,each=each,still=still}

func holding(spot: Node3D) -> bool: return _press.get("spot")==spot and not _press.is_empty()
## 按住时提示里画的进度
func bar(words: String) -> String:
	if _press.is_empty(): return words
	var n := clampi(ceili(_press.t/_press.need*5),0,5)
	return words+"　"+"●".repeat(n)+"○".repeat(5-n)

func _tick_press(dt: float) -> void:
	_swing = maxf(0,_swing-dt*2.1)
	if _press.is_empty(): return
	var q := _press
	if not is_instance_valid(q.spot) or not pressing() or q.still.is_valid() and not q.still.call():
		_press = {}
		return
	# 牲口会挣会动，准星晃开一小会儿不算松手，只是这会儿不往下走
	if player.target!=q.spot:
		q.off = q.get("off",0.0)+dt
		if q.off>0.6: _press = {}
		return
	q.off = 0.0
	if q.t>=q.k*q.beat:
		q.k += 1
		_swing = 1.0
		if q.each.is_valid(): q.each.call(q.k)
	q.t += dt
	if q.t>=q.need:
		_press = {}
		q.done.call()

# ───────── 筐 ─────────
func basket(what := "", n := 0, at := "地", pos := Vector3.ZERO) -> Dictionary:
	return {"what":what,"n":n,"at":at,"pos":pos}

## 抱起账上的一筐
func lift(q: Dictionary) -> bool:
	if not take({kind="筐",title="一筐"+q.what if q.what else "空筐",mesh=Art.basket(q.what,q.n),two=true,q=q}): return false
	q.at = "手"
	sync()
	return true

func new_basket() -> void:
	var b := book()
	if b.baskets.size()>=Book.BASKETS: return say("筐都用完了，先把地上那些收一收")
	var q := basket()
	b.baskets.append(q)
	if not lift(q): b.baskets.erase(q)

## 筐里的货变了，换个样子
func reload(q: Dictionary) -> void:
	if hand.get("q")!=null and is_same(hand.q,q):
		hand.mesh = Art.basket(q.what,q.n)
		hand.node.mesh = hand.mesh
		hand.title = "一筐"+q.what if q.what else "空筐"
	else:
		for c in crates: if is_same(c[0],q): c[1].mesh = Art.basket(q.what,q.n)

func lose(q: Dictionary) -> void:
	if hand.has("q") and is_same(hand.q,q): clear()
	var b := book()
	for i in b.baskets.size():
		if is_same(b.baskets[i],q):
			b.baskets.remove_at(i)
			break
	sync()

## 能装 what 的筐：先看手里，再找 at（农场坐标）跟前地上的
func room(what: String, at: Vector3, far := 14.0) -> Dictionary:
	var fits := func(q: Dictionary) -> bool: return q.n==0 or q.what==what and q.n<Book.GOODS[what][2]
	if hand.has("q"): return hand.q if fits.call(hand.q) else {}
	var best := {}
	for q in book().baskets:
		if q.at!="地" or not fits.call(q) or q.pos.distance_to(at)>far: continue
		if best.is_empty() or (q.n>0 and best.n==0) or (q.n>0)==(best.n>0) and q.pos.distance_to(at)<best.pos.distance_to(at): best = q
	return best

## 往筐里放一份；没筐返回假
func stow(what: String, from: Vector3, far := 14.0) -> bool:
	var q := room(what,from,far)
	if q.is_empty(): return false
	q.what = what
	q.n += 1
	var to: Vector3 = to_local(hand.node.global_position) if hand.get("q")!=null and is_same(hand.get("q"),q) else q.pos
	toss(what,from,to+Vector3.UP*0.25)
	reload(q)
	return true

## 一样东西从这儿抛到那儿
func toss(what: String, from: Vector3, to: Vector3) -> void:
	var m := Art.show(Art.one(what))
	add_child(m)
	m.position = from
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void: m.position = from.lerp(to,k)+Vector3.UP*sin(k*PI)*0.5,0.0,1.0,0.4)
	tw.tween_callback(m.queue_free)

## 照账重摆地上的筐。车上、秤上的归 场部 摆
func sync() -> void:
	for c in crates.duplicate():
		if not book().baskets.any(func(q): return is_same(q,c[0])) or c[0].at!="地" or c[1].position!=c[0].pos:
			c[1].queue_free()
			c[2].queue_free()
			crates.erase(c)
	for q in book().baskets:
		if q.at!="地" or crates.any(func(c): return is_same(c[0],q)): continue
		var n := Art.show(Art.basket(q.what,q.n))
		add_child(n)
		n.position = q.pos
		crates.append([q,n,Carry.handle(self,q.pos,Vector3(0.6,0.45,0.6),_crate_words.bind(q),_crate_use.bind(q))])
	if areas.has("场部"): areas["场部"].sync()

func _crate_words(q: Dictionary) -> String:
	if not ready_hands(): return ""
	if empty(): return "抱起%s%s"%["一筐"+q.what if q.what else "空筐","（%.1f 斤）"%Book.jin(q) if q.what else ""]
	return ""
func _crate_use(q: Dictionary) -> void: lift(q)

# ───────── 过日子 ─────────
func reset() -> void:
	_press = {}
	clear()
	for d in drops.duplicate(): _drop_gone(d)
	take_off("")
	_shift = 0
	_stale = true

## 读档后下一步才照账摆，读档那一下不往存档里添东西
func _relay() -> void:
	_stale = false
	var b := book()
	for q in b.baskets:   # 存档时抱在手里的，搁在人脚边；人不在农场就搁回场部
		if q.at!="手": continue
		q.at = "地"
		if q.pos==Vector3.ZERO: q.pos = areas["场部"].position+Vector3(2,0.03,6)
	for a in areas.values():
		a.leave()
		a.refresh()
	sync()

func _pass() -> void:
	var b := book()
	var t := now()
	if b.last<0 or t<b.last:      # 头一回来，或者往回拨了钟
		b.last = t
		return
	var hours: float = t-b.last
	if hours<0.05: return
	b.last = t
	if duty: _accrue(hours)
	hours = minf(hours,24.0*12)
	while hours>0:
		var h := minf(hours,6.0)
		hours -= h
		for a in areas.values(): a.pass_time(h)
	var date := day.date
	if b.today.get("date",-1)!=date:
		today()
		for a in areas.values(): a.refresh()

func _physics_process(dt: float) -> void:
	if not world or world.in_city: return
	if _stale: _relay()
	clock += dt
	_dress_season()
	_pass()
	var at := to_local(player.global_position)
	var far := Vector2(at.x+20,at.z).length()
	var on := far<NEAR and at.y<60 and world.dream.state==Dream.AWAKE
	if on!=awake:
		awake = on
		for a in areas.values(): if not on:
			a.leave()
			a.near = false
	if hand:
		if hand.has("q"): hand.q.pos = front()
		if far>NEAR+260 and not hand.has("q") or player.flying:
			var was: String = hand.title
			if hand.has("q"): put_down()
			else: clear()
			say("%s放回去了"%was)
	if duty and (far>NEAR or day.hour>=20.5 or player.flying): take_off("走远了，工装托人捎回去了" if far>NEAR else "收工了，工装挂回去了　工钱找管事的领")
	areas["场部"].always(dt)
	if not on: return
	_tick_press(dt)
	for a in areas.values():
		var near: bool = (at-a.position).length()<a.reach+45
		if a.near and not near: a.leave()
		a.near = near
		if near:
			a.tick_people(dt)
			a.tick(dt)
	_pose()

func _exit_tree() -> void:
	if hand and player and player.spare==_down and not hand.has("q"): clear()
