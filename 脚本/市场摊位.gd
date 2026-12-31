extends Node3D
## 菜市场里的人和买卖。一格货台上摆着六件，大小、鲜嫩各不相同，准星对着哪件就挑哪件，进塑料袋；
## 袋子放上秤，摊主看秤报价；付了钱才归你，收进 life.data.pantry（菜名 -> {liang 几两, fresh 有多新鲜}），回家做饭用。
## 随时能转身走人，没付钱的摊主收回去。摊子当天卖掉的不补，收摊才重新上货。都是临时状态，只有买到手的菜进存档。
const Bazaar := preload("res://脚本/菜市场.gd")
const Person := preload("res://脚本/旅人.gd")
const Resident := preload("res://脚本/沿街居民.gd")
const PIECES := 6
const NEAR := 22.0         ## 离门口多近才请人
const PACE := 1.05
const FULL := 12           ## 一袋最多几件
const FRUIT := ["苹果","橙子","香蕉","葡萄"]
## 鲜的、一般的、蔫的，各种货说法不同
const LOOKS := {"蔬菜":["水灵","还行","有点蔫"],"叶菜":["带着露水","还行","叶子发蔫"],"水果":["熟得正好","还行","磕了一块"],"鲜肉":["刚切的，红亮","还行","颜色发暗"],
	"水产":["活蹦乱跳","还行","不太新鲜"],"豆制品":["今早现做的","还行","放了半天"],"蛋粮":["新到的","还行","陈了点"]}
const HELLO := {"蔬菜":"番茄随便挑，挑好了上秤。","水果":"苹果脆甜，不甜不要钱。挑个儿大的。","鲜肉":"今早刚宰的，炖着吃还是包饺子？","水产":"鱼都是活水里捞的，我给你收拾干净。",
	"豆制品":"豆腐还热着呢，凌晨四点就起来点卤。","蛋粮":"小米是后山旱地种的，熬粥一层油。","叶菜":"菠菜早上才拔的，根上还带着泥。"}
const LIFE := {"蔬菜":"我闺女今年高三，晚上收了摊还得回去给她做饭。","水果":"凌晨三点去批发市场抢的货，这会儿正犯困。","鲜肉":"我爸就在这儿卖肉，这把刀比我岁数都大。","水产":"手泡水里一冬天全是口子，抹点油接着干。",
	"豆制品":"想把这门手艺教给儿子，人家要去学编程。","蛋粮":"老家的房子刚翻新，过年就回去住几天。","叶菜":"下了雨菜价就涨，我比谁都爱看天气预报。"}
## 来买菜的人各有各的单子：[去哪几个摊, 为什么来]
const ERRANDS := [[["鲜肉","叶菜"],"今儿包饺子，割点五花肉，再来一棵大白菜。"],[["水产","豆制品"],"孙子放学回来，给他炖个鲤鱼豆腐。"],[["蔬菜","蛋粮"],"就会做番茄炒鸡蛋，天天吃也不腻。"],
	[["水果"],"去医院看个朋友，挑点像样的水果。"],[["鲜肉","蔬菜","叶菜"],"晚上来客人，牛腱子得早早炖上。"],[["叶菜","豆制品"],"大夫让我少吃肉，我来买点青菜豆腐。"],
	[["蛋粮","水果"],"家里小米见底了，孩子还念叨着要吃葡萄。"],[["蔬菜","水产"],"趁便宜多买两样，这个月房贷刚还完。"]]

class Spot extends StaticBody3D:
	var words: Callable
	var act: Callable
	func prompt() -> String: return words.call()
	func use() -> void: act.call()

var city: City
var stream               # 沿街内景.gd
var folk                 # 沿街店面.gd：衣裳、付钱、说话都借它的
var player: Player
var b := {}              # 搭着的这处市场
var root: Node3D
var stalls := []
var people := []         # 顾客
var bag := {}            # {stall, items:[{good, bin, j, liang, fresh}], on:在秤上, read:称出来了}
var pack := Node3D.new()
var todo := []
var staffed := false
var dedicated := false
var _refresh_wait := 0.0
var _sold := {}          # 市场 -> [哪天, {摊_格_件: true}]，收摊前走开再回来，卖掉的还是空着
var _mm := {}
var _lifted := []        # 被准星抬起来的格子

func setup(c: City,s) -> void:
	city = c
	stream = s
	folk = s.folk
	name = "菜市场的人"
	pack.name = "菜袋"

func _notification(what: int) -> void:
	if what==NOTIFICATION_PREDELETE and is_instance_valid(pack) and pack.get_parent()==null: pack.free()

func say(words: String) -> void: if player: player.notice.emit(words)

# ───────── 开张、收摊 ─────────
func open(site: Dictionary) -> void:
	close()
	b = site
	root = Node3D.new()
	root.name = "人·"+b.title
	root.transform = b.face
	add_child(root)
	var today: int = city.travel.day_night.date if city.travel else 0
	if _sold.get(b.key,[-1])[0]!=today: _sold[b.key] = [today,{}]
	for q in Bazaar.stalls(b.w):
		var n := stalls.size()
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([b.seed_id,n,today])
		var s := {kind=q[0],n=n,at=q[1],node=Node3D.new(),bins=[],clerk={},rng=rng,chat=0,busy=0.0}
		s.node.transform = q[1]
		root.add_child(s.node)
		stalls.append(s)
		for i in 4: _bin(s,i)
		s.screen = _label(s.node,"0.0 斤",Bazaar.SCALE+Vector3(0,0.465,-0.148),0.00085,Color("7ff0a4"))
		_spot(s.node,Bazaar.SCALE+Vector3(0,0.06,-0.04),Vector3(0.44,0.62,0.40),func(): return _scale_words(s),func(): _scale_use(s))

## 东篱实际收货场的常驻专摊。由 F2 唯一单位创建，不依赖沿街室内是否能生成。
func open_dedicated(face:Transform3D)->void:
	close()
	dedicated=true
	b={"face":face,"title":"东篱 · 星兜沟番茄专摊","key":"f2-tomato-dedicated","seed_id":76132910}
	root=Node3D.new()
	root.name="星兜沟番茄专摊"
	root.transform=face
	add_child(root)
	_sold[b.key]=[0,{}]
	var rng:=RandomNumberGenerator.new()
	rng.seed=b.seed_id
	var s:Dictionary={"kind":"蔬菜","n":0,"at":Transform3D.IDENTITY,"node":Node3D.new(),"bins":[],"clerk":{},"rng":rng,"chat":0,"busy":0.0}
	root.add_child(s.node)
	stalls.append(s)
	# 与原菜市场完全相同的物件槽、秤台和付款，不共享普通货格。
	var display:=MeshInstance3D.new()
	display.mesh=stream.market.stall_mesh("蔬菜")
	s.node.add_child(display)
	var body:=StaticBody3D.new()
	s.node.add_child(body)
	Bazaar.block(body,0,0,-.44,3.6,1.02,.88)
	var canopy:=Shaper.quick()
	var green:=Color("385e43")
	for x in [-1.78,1.78]:
		canopy.solid_box(x-.045,0,-1.60,x+.045,2.6,-1.51,Shaper.PLAIN,green)
	canopy.box(-1.9,2.55,-1.76,1.9,2.65,.58,Shaper.PLAIN,Color("d5c89d"))
	canopy.box(-1.9,2.36,.50,1.9,2.56,.57,Shaper.PLAIN,green)
	s.node.add_child(canopy.build("专摊遮阳棚"))
	var sign:=_label(s.node,"星兜沟番茄专摊",Vector3(0,2.46,.59),.0038,Color("fff3c8"))
	sign.visibility_range_end=30
	_bin(s,0)
	s.screen=_label(s.node,"0.0 斤",Bazaar.SCALE+Vector3(0,.465,-.148),.00085,Color("7ff0a4"))
	_spot(s.node,Bazaar.SCALE+Vector3(0,.06,-.04),Vector3(.44,.62,.40),func():return _scale_words(s),func():_scale_use(s))
	root.visible=false

func close() -> void:
	if bag: _refund("")
	todo.clear()
	stalls.clear()
	_lifted.clear()
	people.clear()
	staffed = false
	if is_instance_valid(root):
		root.hide()
		root.queue_free()
	root = null
	b = {}
	dedicated=false

func _label(parent: Node3D,words: String,pos: Vector3,px: float,ink: Color) -> Label3D:
	var l := Label3D.new()
	l.font = preload("res://资源/字体.tres")
	l.text = words
	l.font_size = 64
	l.pixel_size = px
	l.outline_size = 0
	l.modulate = ink
	l.double_sided = false
	l.visibility_range_end = 10
	parent.add_child(l)
	l.position = pos
	return l

func _spot(parent: Node3D,pos: Vector3,size: Vector3,words: Callable,act: Callable) -> Spot:
	var q := Spot.new()
	q.collision_layer = 2
	q.collision_mask = 0
	q.words = func() -> String: return "" if not player or player.baby or player.held or player.riding or player.flying else words.call()
	q.act = act
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	cs.shape.size = size
	cs.position.y = size.y/2
	q.add_child(cs)
	parent.add_child(q)
	q.position = pos
	return q

# ───────── 货台 ─────────
func _is_f2() -> bool:
	if b.is_empty():return false
	# 真实市场选址会为了门脸挪动，使用 F2 原路线附近实际已选址的一处，不依赖写死的门面高度。
	if b.has("place") and city and not city.estates.markets.is_empty():
		var target:=Vector2(7613,-2910)
		var closest:Dictionary=city.estates.markets.values().reduce(func(a,z):return a if Vector2(a.gx,a.gz).distance_to(target)<Vector2(z.gx,z.gz).distance_to(target) else z)
		return b.place==closest
	return b.face.origin.distance_to(Vector3(7613,0,-2910))<=14
func _local_tomato(s: Dictionary,i: int) -> bool:
	return s.kind=="蔬菜" and i==0 and dedicated
func _bin(s: Dictionary,i: int) -> void:
	var special:=_local_tomato(s,i)
	var good: Array = Bazaar.GOODS[s.kind][i].duplicate()
	if special:
		good[4]="份"
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = stream.market.bit(good[0])
	mm.instance_count = PIECES
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 30
	s.node.add_child(mi)
	var bin := {good=good,i=i,mm=mm,pieces=[],aim=-1,local_tomato=special}
	if special:
		var bundle:=MultiMesh.new()
		bundle.transform_format=MultiMesh.TRANSFORM_3D
		bundle.use_colors=true
		bundle.mesh=mm.mesh
		bundle.instance_count=PIECES*3
		var extra:=MultiMeshInstance3D.new()
		extra.multimesh=bundle
		extra.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		extra.visibility_range_end=30
		s.node.add_child(extra)
		bin.bundle=bundle
	var flat: bool = s.kind in ["鲜肉","水产","豆制品"]
	for j in PIECES:
		var k: float = s.rng.randf()
		var fresh: float = clampf(1.05-pow(s.rng.randf(),1.6),0.08,1.0)
		var at := Bazaar.seat(i,j)
		var up := 0.0
		if s.kind=="蛋粮" and good[0]!="鸡蛋": up = 0.05
		elif good[0]=="大白菜": up = -0.01
		elif not flat: up = 0.045
		var turn := Basis(Vector3.RIGHT,Bazaar.TILT)*Basis(Vector3.UP,s.rng.randf_range(-0.22,0.22) if flat or good[0] in ["黄瓜","大葱","茄子","菠菜","大白菜","香蕉"] else s.rng.randf()*TAU)
		var big := lerpf(0.86,1.16,k)
		if good[0]=="大葱": turn = turn.scaled_local(Vector3(0.72,1.3,1.3))
		elif good[0]=="粉条" or good[0]=="鲤鱼": big *= 0.92
		var liang := maxi(1,roundi(lerpf(good[2],good[3],k)))
		var left: bool = not special and not _sold[b.key][1].has("%d_%d_%d" % [s.n,i,j])
		bin.pieces.append({xf=Transform3D(turn.scaled_local(Vector3.ONE*big),at+Vector3.UP*up),liang=liang,fresh=fresh,big=k,left=left})
		mm.set_instance_color(j,Color.WHITE.lerp(Color(0.60,0.55,0.42),1-smoothstep(0.05,0.75,fresh)))
		_put(bin,j,0.0)
	if special:
		bin.tag=_label(s.node,"星兜沟番茄 · 待收货",Vector3(Bazaar.BINS[i],1.24,-0.80),0.00082,Color("e5ffb3"))
	s.bins.append(bin)
	_spot(s.node,Vector3(Bazaar.BINS[i],Bazaar.TIP-0.05,-0.42),Vector3(Bazaar.BIN-0.02,0.42,0.86),func(): return _bin_words(s,bin),func(): _bin_use(s,bin))

func _put(bin: Dictionary,j: int,lift: float) -> void:
	var q: Dictionary = bin.pieces[j]
	var t: Transform3D = q.xf
	t.origin.y += lift
	var hidden:=Transform3D(Basis.from_scale(Vector3.ONE*0.001),t.origin+Vector3.DOWN*0.3)
	bin.mm.set_instance_transform(j,t if q.left else hidden)
	if bin.get("local_tomato",false):
		for k in 3:
			var extra:=t
			extra.origin+=Vector3(-.045 if k==0 else .047 if k==1 else .005,.02 if k==2 else .0,.052 if k==2 else -.042)
			bin.bundle.set_instance_transform(j*3+k,extra if q.left and q.get("source","")=="私田" else hidden)

## 准星对着哪一件：离视线最近的
func _aimed(s: Dictionary,bin: Dictionary) -> int:
	var cam := player.cam.global_transform
	var o: Vector3 = s.node.to_local(cam.origin)
	var d: Vector3 = (s.node.global_basis.inverse()*(-cam.basis.z)).normalized()
	var best := -1
	var least := INF
	for j in PIECES:
		if not bin.pieces[j].left: continue
		var v: Vector3 = bin.pieces[j].xf.origin-o
		var off := (v-d*v.dot(d)).length()
		if off<least:
			least = off
			best = j
	return best

func _bin_words(s: Dictionary,bin: Dictionary) -> String:
	var j := _aimed(s,bin)
	if j!=bin.aim:   # 对着的那件微微抬起来
		if bin.aim>=0: _put(bin,bin.aim,0)
		bin.aim = j
		if j>=0:
			_put(bin,j,0.028)
			if not bin.get("up",false): _lifted.append(bin)
			bin.up = true
	bin.seen = Time.get_ticks_msec()
	var g: Array = bin.good
	if bin.local_tomato:_tomato_price(bin)
	if not staffed or s.clerk.is_empty(): return "%s · 摊主还没过来" % g[0]
	if j<0: return "星兜沟番茄暂缺 · 等实际来货" if bin.local_tomato else "%s卖完了，明天赶早" % g[0]
	var q: Dictionary = bin.pieces[j]
	if bin.local_tomato:
		return "星兜沟%s番茄 · %s · %s元/斤"%["自家地" if q.source=="私田" else "大棚",_heft(q.liang),String.num(g[1],2).trim_suffix("0").trim_suffix(".")]
	var size := "" if g[2]==g[3] else ("大" if q.big>0.66 else "中等" if q.big>0.33 else "小")+" · "
	return "挑这%s%s · %s%s · %s 元/斤" % [g[4],g[0],size,LOOKS[s.kind][0 if q.fresh>0.7 else 1 if q.fresh>0.38 else 2],_yuan(g[1])]

static func _yuan(n: float) -> String: return String.num(n,1).trim_suffix(".0")

func _bin_use(s: Dictionary,bin: Dictionary) -> void:
	if not staffed or s.clerk.is_empty(): return
	var j := _aimed(s,bin)
	if j<0:
		if bin.local_tomato and not bag and player.life.data.enabled:
			if SupplyStock.tomato_missed(player.life,_tomato_now()):say("这批刚卖完，缺货需求已记；等下一车送到。")
		return
	if bin.local_tomato:_tomato_price(bin)
	if bag and bag.stall!=s: return say("先把手里这袋%s的账结了，或者还给摊主" % bag.stall.kind)
	if bag and bag.items.size()>=FULL: return say("袋子装满了，先上秤")
	if not bag: bag = {stall=s,items=[],on=false,read=0.0}
	var q: Dictionary = bin.pieces[j]
	q.left = false
	_put(bin,j,0)
	bin.aim = -1
	bag.items.append({good=bin.good.duplicate(),bin=bin,j=j,liang=q.liang,fresh=q.fresh,tomato=q.get("tomato","")})
	bag.read = 0.0   # 又添了一件，秤上重新跳
	_fill()
	Foley.play(player, Foley.BAG, -12.0)

# ───────── 袋子和秤 ─────────
func _fill() -> void:
	for c in pack.get_children():
		c.hide()
		c.queue_free()
	if not bag: return
	var skin := MeshInstance3D.new()
	skin.mesh = _sack()
	pack.add_child(skin)
	var n: int = bag.items.size()
	for i in mini(n,5):   # 袋口露出来最后放的几件
		var mi := MeshInstance3D.new()
		mi.mesh = stream.market.bit(bag.items[n-1-i].good[0])
		mi.position = Vector3(cos(i*2.4),0,sin(i*2.4))*0.045*float(i>0)+Vector3.UP*(0.13-0.012*i)
		mi.rotation = Vector3(0.9,i*1.7,0.3)
		mi.scale = Vector3.ONE*0.72
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pack.add_child(mi)
	_hold()

func _sack() -> Mesh:
	if not _mm.has("袋"):
		var made: MeshInstance3D = folk._shaped("菜袋",func(q: Shaper):
			var art = stream.market
			art.s = q
			var c := Color("d9584e")
			art.loft([art.ring(Vector3(0,0,0),0.075,0.060,14),art.ring(Vector3(0,0.03,0),0.115,0.090,14,0.03),art.ring(Vector3(0,0.10,0),0.125,0.100,14,0.05),art.ring(Vector3(0,0.165,0),0.105,0.080,14,0.09)],c)
			for k: float in [-1,1]: q.path([Vector3(k*0.085,0.16,-0.04),Vector3(k*0.075,0.27,-0.02),Vector3(k*0.075,0.27,0.02),Vector3(k*0.085,0.16,0.04)],0.007,6,Shaper.PLAIN,c))
		_mm["袋"] = made.mesh
		made.free()
	return _mm["袋"]

func _hold() -> void:
	if not bag: return
	if bag.on:
		if pack.get_parent()!=bag.stall.node:
			if pack.get_parent(): pack.reparent(bag.stall.node,false)
			else: bag.stall.node.add_child(pack)
		pack.transform = Transform3D(Basis.IDENTITY,Bazaar.SCALE+Vector3(0,0.09,0))
		return
	var holder: Node3D = player._avatar if player.third_person else player.cam
	if pack.get_parent()!=holder:
		if pack.get_parent(): pack.reparent(holder,false)
		else: holder.add_child(pack)
	pack.position = Vector3(0.36,0.50,-0.16) if player.third_person else Vector3(0.27,-0.42,-0.55)
	pack.rotation = Vector3(0.05,-0.35,0)
	pack.scale = Vector3.ONE*(1.0 if player.third_person else 0.75)

func weight() -> int:
	return bag.items.reduce(func(n,q): return n+q.liang,0)

## 多少钱：各样按各样的价，零头抹掉，最少一块
func total() -> int:
	return maxi(1,floori(bag.items.reduce(func(n,q): return n+q.liang*q.good[1]/10.0,0.0)+0.001))

func mine(s: Dictionary) -> bool: return not bag.is_empty() and bag.stall==s

func _scale_words(s: Dictionary) -> String:
	if not mine(s): return "电子秤 · 挑好了放上来" if not bag else "这是%s摊的秤，手里这袋不是这儿的" % s.kind
	return "从秤上拿下来" if bag.on else "放上秤过秤 · %d 件" % bag.items.size()

func _scale_use(s: Dictionary) -> void:
	if not mine(s): return
	bag.on = not bag.on
	bag.read = 0.0
	_hold()
	Foley.play(s.node, Foley.BAG, -10.0, .88 if bag.on else 1.12, Bazaar.SCALE)

func _weigh(dt: float) -> void:
	for s in stalls:
		if not s.get("lit",false) and not bag: continue   # 没人用的秤一直是零
		var words := "0.0 斤"
		if mine(s) and bag.on:
			var was: float = bag.read
			bag.read += dt
			var k := 1+0.35*exp(-bag.read*4)*cos(bag.read*17)   # 数字跳几下才稳
			words = "%.1f 斤" % (weight()/10.0*k)
			if bag.read>=1.1:
				words += "\n¥ %d" % total()
				if was<1.1:
					Foley.play(s.node, Foley.SCAN, -11.0, .87, Bazaar.SCALE)
					say("%s：%s，一共 %d 块，零头给你抹了。" % [s.clerk.name,_heft(weight()),total()])
		if s.screen.text!=words: s.screen.text = words
		s.lit = words!="0.0 斤"

static func _heft(liang: int) -> String:
	if liang<10: return "%d 两" % liang
	return "%d 斤" % (liang/10)+(" %d 两" % (liang%10) if liang%10 else "整")

# ───────── 摊主 ─────────
func _hire(s: Dictionary) -> void:
	var p: Person = folk.person(Bazaar.OUTFIT[s.kind])
	s.node.add_child(p)
	folk._lit(p)
	_shade(p,false)
	p.position = Vector3(0.35,0,-1.25)
	var pick := absi(hash([b.seed_id,s.n]))
	s.clerk = {node=p,name=Resident.SURNAMES[pick%20]+Resident.LAST[pick/20%20],yaw=PI,phase=float(pick%7)}
	_spot(p,Vector3.ZERO,Vector3(0.75,1.85,0.62),func(): return _clerk_words(s),func(): _clerk_use(s))

## 屋里晒不着太阳，人在里头就不画影子，省下一半绘制；走到街上再打开
func _shade(person: Node3D,on: bool) -> void:
	for mi in person.find_children("*","GeometryInstance3D",true,false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## 这一拍要不要重摆手脚：眼前的每拍摆，远的隔几拍（骨架本来也是隔着跟的），画面外的更少。走动照样每拍算
func _moves(q: Dictionary) -> bool:
	var tick := Engine.get_physics_frames()
	if tick<q.get("due",0): return false
	var p: Person = q.node
	var far := p.global_position.distance_to(player.global_position)
	var gap := 1 if far<6 else 2 if far<12 else 4
	if far>=6 and not p.suit._seen.is_on_screen(): gap = 10
	q.due = tick+gap-posmod(tick+p.get_instance_id(),gap)   # 各人错开，别挤在同一拍
	return true

func _clerk_words(s: Dictionary) -> String:
	if mine(s):
		if bag.on: return "付钱 ¥%d · %s" % [total(),_heft(weight())] if bag.read>=1.1 else "正在过秤"
		return "这袋不要了，还给%s" % s.clerk.name
	return "和%s说话" % s.clerk.name

func _clerk_use(s: Dictionary) -> void:
	if not mine(s):
		s.chat += 1
		return say("%s：%s" % [s.clerk.name,HELLO[s.kind] if s.chat%2 else LIFE[s.kind]])
	if not bag.on:
		Foley.play(player, Foley.BAG, -13.0)
		return _refund("%s：行，不要就搁这儿。" % s.clerk.name)
	if bag.read<1.1: return
	var cost := total()
	var d: Dictionary = player.life.data
	var ids: Array=[]
	var additions := {}
	for q in bag.items:
		var title:String=q.good[0]
		additions[title]=additions.get(title,0)+q.liang
		if d.enabled and d.pantry.get(title,{}).get("liang",0)+additions[title]>999:
			return say("家里%s已经放不下，先还回去。"%title)
		if not q.tomato.is_empty():ids.append(q.tomato)
	var tick:=ChainStock.now(city.travel.day_night) if city.travel else 0
	var event:=ChainStock.event(player.life,"f2","veg",tick,"星兜沟番茄结账")
	if not ids.is_empty():
		if not d.enabled:return say("开启人生模式才能购买实际供货番茄")
		if not SupplyStock.can_buy_tomatoes(player.life,ids,event,tick):return _refund("这一批货已移走，先还袋重新挑。")
	if not folk.pay(cost): return
	if not ids.is_empty() and not SupplyStock.buy_tomatoes(player.life,ids,event,tick):
		d.cash+=cost
		return _refund("收货账变化，钱已退回。")
	if d.enabled:
		var shelf: Dictionary = d.get_or_add("pantry",{})
		for q in bag.items: _store(shelf,q.good[0],q.liang,q.fresh)
		folk.feel(5,3)
		d.city.ledger.push_front("菜市场买菜    -¥%d" % cost)
		if d.city.ledger.size()>5: d.city.ledger.pop_back()
	for q in bag.items:
		if q.tomato.is_empty(): _sold[b.key][1]["%d_%d_%d" % [s.n,q.bin.i,q.j]] = true
	var extra := ""
	if ids.is_empty() and s.kind in ["蔬菜","叶菜"] and cost>=8:
		extra = "　再搭你一根葱。"
		if d.enabled: _store(d.pantry,"大葱",2,1.0)
	var names := {}
	for q in bag.items: names[q.good[0]] = true
	_drop()
	refill()
	s.busy = 1.6
	say("%s：收您 %d 块，慢走。%s　%s收进包里了" % [s.clerk.name,cost,extra,"、".join(names.keys())])

static func _store(shelf: Dictionary,title: String,liang: int,fresh: float) -> void:
	var q: Dictionary = shelf.get(title,{liang=0,fresh=0.0})
	var sum: int = q.liang+liang
	shelf[title] = {liang=mini(sum,999),fresh=clampf((q.fresh*q.liang+fresh*liang)/sum,0.0,1.0)}

func _drop() -> void:
	bag = {}
	_fill()
	if is_instance_valid(pack) and pack.get_parent(): pack.get_parent().remove_child(pack)

## 没付钱的放回原处
func _refund(words: String) -> void:
	for q in bag.items:
		q.bin.pieces[q.j].left = true
		_put(q.bin,q.j,0)
	_drop()
	if staffed and not stalls.is_empty():
		for bin in stalls[0].bins:
			if bin.local_tomato:_refill_tomatoes(bin)
	if words: say(words)

# ───────── 顾客 ─────────
## 走道一圈多长、走到 u 处在哪儿
func _ring_at(u: float) -> Vector3:
	var c: Array = Bazaar.lane(b.w)
	for i in 4:
		var l: float = c[i].distance_to(c[(i+1)%4])
		if u<=l: return c[i].move_toward(c[(i+1)%4],u)
		u -= l
	return c[0]

func _around() -> float:
	var c: Array = Bazaar.lane(b.w)
	return 2*(c[0].distance_to(c[1])+c[1].distance_to(c[2]))

func _nearest(p: Vector3) -> float:
	var best := 0.0
	var least := INF
	var n := ceili(_around()/0.2)
	for i in n:
		var d := _ring_at(i*0.2).distance_squared_to(p)
		if d<least:
			least = d
			best = i*0.2
	return best

func _errand(g: Dictionary,start: Vector3) -> void:
	var pick: int = g.rng.randi()
	g.name = Resident.SURNAMES[pick%20]+Resident.LAST[pick/20%20]
	var job: Array = ERRANDS[pick/400%ERRANDS.size()]
	g.why = job[1]
	g.path = []
	var from := start
	for kind: String in job[0]:
		for s in stalls:
			if s.kind!=kind: continue
			var spot: Vector3 = s.at*Vector3(g.rng.randf_range(-1.2,1.0),0,0.42)
			_route(g,from,spot)
			g.path.append({shop=s,time=g.rng.randf_range(7,13)})
			from = spot
	_route(g,from,Vector3(g.rng.randf_range(-1,1),Bazaar.FLOOR,-0.6))
	var side := 1.0 if g.rng.randf()<0.5 else -1.0
	g.path.append(Vector3(side*0.8,0,2.0))
	g.path.append(Vector3(side*(b.w/2+13),0,2.0))
	g.bought = 0

## 先走上走道，顺着近的那头绕过去，再站到跟前
func _route(g: Dictionary,from: Vector3,to: Vector3) -> void:
	var a := _nearest(from)
	var z := _nearest(to)
	var whole := _around()
	var gap := fposmod(z-a,whole)
	if gap>whole/2: gap -= whole
	g.path.append(_ring_at(a))
	var corner := 0.0
	var c: Array = Bazaar.lane(b.w)
	var turns := []
	for i in 4:
		var t := fposmod(corner-a,whole) if gap>=0 else fposmod(a-corner,whole)
		if t>0.05 and t<absf(gap)-0.05: turns.append([t,c[i]])
		corner += c[i].distance_to(c[(i+1)%4])
	turns.sort_custom(func(p,q): return p[0]<q[0])
	for q in turns: g.path.append(q[1])
	g.path.append(_ring_at(z))
	g.path.append(to)

func _welcome(i: int) -> void:
	var g := {rng=RandomNumberGenerator.new(),phase=0.0,yaw=0.0,t=0.0,wait=0.0,look={}}
	g.rng.seed = hash([b.seed_id,i,floori(stream.hour*4)])
	g.node = folk.person([10,8,11,6][i%4])
	root.add_child(g.node)
	folk._lit(g.node)
	var tote := MeshInstance3D.new()
	tote.mesh = _sack()
	tote.position = Vector3(0.33,0.42,-0.05)
	tote.hide()
	g.node.add_child(tote)
	g.tote = tote
	# 头一拨人已经在里头逛着，后来的才从街上进来
	var begin := _ring_at(g.rng.randf()*_around())
	g.node.position = begin
	_errand(g,begin)
	_spot(g.node,Vector3.ZERO,Vector3(0.6,1.8,0.6),func(): return "和%s聊两句" % g.name,func(): say("%s：%s" % [g.name,g.why]))
	people.append(g)

func _shop(g: Dictionary,dt: float) -> void:
	var p: Person = g.node
	if g.get("sunny",true)!=(p.position.z>-0.3):
		g.sunny = p.position.z>-0.3
		_shade(p,g.sunny)
	if g.path.is_empty():   # 走远了，换一个人从街上过来
		var side: float = signf(p.position.x) if g.rng.randf()<0.5 else -signf(p.position.x)
		p.position = Vector3(side*(b.w/2+13),0,2.0)
		g.tote.hide()
		_errand(g,Vector3(0,Bazaar.FLOOR,-0.6))
		g.path.push_front(Vector3(0,Bazaar.FLOOR,-0.6))
		g.path.push_front(Vector3(side*0.8,0,2.0))
		if not Bazaar.is_open(stream.hour+0.3): g.path = [p.position+Vector3(0.01,0,0)]
		return
	var next = g.path[0]
	if next is Dictionary:
		g.t += dt
		var s: Dictionary = next.shop
		var face: Vector3 = s.at*Vector3(s.at.affine_inverse()*p.position*Vector3(1,0,0)+Vector3(0,0,-0.4))
		g.yaw = lerp_angle(g.yaw,folk._yaw(p.position,face),1-exp(-dt*7))
		var beat := fmod(g.t,3.4)
		var move := _moves(g)
		if move: p.pose(g.yaw,-0.3,0,false,false)
		if move and beat<2.2: p.reach(1,Vector3(0.27,0.75,-0.1).lerp(Vector3(0.12,1.05,-0.55),sin(beat/2.2*PI)))
		if g.t>=next.time:
			g.t = 0.0
			g.tote.show()
			if s.clerk: s.busy = 1.6
			g.path.pop_front()
		return
	var to: Vector3 = next
	var gap := to-p.position
	var dir := Vector3(gap.x,0,gap.z).normalized()
	# 前头有人就等一等，等久了侧身过去
	var you := root.to_local(player.global_position)
	var ahead := func(q: Vector3) -> bool: return (q-p.position).length()<0.85 and (q-p.position).dot(dir)>0.2
	if g.wait<2.5 and (ahead.call(you) or people.any(func(o): return not is_same(o,g) and ahead.call(o.node.position))):
		g.wait += dt
		if _moves(g): p.pose(g.yaw,0,0,false,false)
		return
	g.wait = maxf(0,g.wait-dt*0.7)
	if gap.length()>0.05: g.yaw = lerp_angle(g.yaw,atan2(-dir.x,-dir.z),1-exp(-dt*8))
	p.position = p.position.move_toward(to,PACE*dt)
	g.phase += PACE*dt*3.85
	if _moves(g): p.pose(g.yaw,0,g.phase,false,false,false,false,false,Vector3(0,0,-PACE))
	if p.position.distance_to(to)<0.03: g.path.pop_front()

# ───────── 每一拍 ─────────
func _physics_process(dt: float) -> void:
	if b.is_empty(): return
	if city.travel: player = city.travel.player
	elif folk.player: player = folk.player
	if not player or not is_visible_in_tree(): return
	if dedicated:
		_tick_dedicated(dt)
		return
	var p := city.to_local(player.global_position)
	var far: float = b.face.origin.distance_to(p)
	if not staffed and far<NEAR and Bazaar.is_open(stream.hour):
		refill()
		staffed = true
		for s in stalls: todo.append(_hire.bind(s))
		var h: float = stream.hour
		for i in (4 if h>=7 and h<10.5 or h>=16.5 and h<18.5 else 2): todo.append(_welcome.bind(i))
	elif staffed and far>NEAR+12 or staffed and not Bazaar.is_open(stream.hour):
		staffed = false
		todo.clear()
		if bag: _refund("收摊了，菜放回去了")
		for s in stalls:
			if s.clerk: s.clerk.node.queue_free()
			s.clerk = {}
		for g in people: g.node.queue_free()
		people.clear()
	if todo: todo.pop_front().call()
	if staffed:
		for s in stalls: if s.clerk: _mind(s,dt)
		for g in people: _shop(g,dt)
	var now := Time.get_ticks_msec()
	for bin in _lifted.duplicate():
		if now-bin.seen<=180: continue
		if bin.aim>=0: _put(bin,bin.aim,0)   # 视线移开了，放平
		bin.aim = -1
		bin.up = false
		_lifted.erase(bin)
	_weigh(dt)
	if bag:
		_hold()
		if not stream.inside(b,p) or stream.in_front(b,p) and (b.face.inverse()*p).z>0.35:
			_refund("%s：哎，菜还没付钱呢！　袋子留下了" % bag.stall.clerk.get("name","摊主"))

func _tick_dedicated(dt:float)->void:
	var p:=root.to_local(player.global_position)
	var distance:=p.length()
	var opened: bool=city.travel!=null and city.travel.in_city and Bazaar.is_open(city.travel.day_night.hour)
	root.visible=distance<45
	var s:Dictionary=stalls[0]
	if opened and distance<NEAR and not staffed:
		staffed=true
		_refill_tomatoes(s.bins[0])
		_hire(s)
	elif staffed and (not opened or distance>NEAR+8):
		staffed=false
		if bag:_refund("专摊收摊，没付的番茄已经放回。")
		if s.clerk:s.clerk.node.queue_free()
		s.clerk={}
	if not staffed:return
	_mind(s,dt)
	_weigh(dt)
	if bag:
		_hold()
		# 随时可以离开：柜台外的未付购物袋退回，现金不变。
		if absf(p.x)>3.8 or p.z>4.5 or p.z<-3.2:_refund("货还没付钱，番茄袋留下了。")
	_refresh_wait-=dt
	if _refresh_wait<=0 and not bag:
		_refresh_wait=.8
		_refill_tomatoes(s.bins[0])
	var now:=Time.get_ticks_msec()
	for bin in _lifted.duplicate():
		if now-bin.seen<=180:continue
		if bin.aim>=0:_put(bin,bin.aim,0)
		bin.aim=-1;bin.up=false;_lifted.erase(bin)

func _mind(s: Dictionary,dt: float) -> void:
	var c: Dictionary = s.clerk
	var p: Person = c.node
	c.phase += dt
	s.busy = maxf(0,s.busy-dt)
	c.lag = c.get("lag",0.0)+dt
	if not _moves(c): return
	dt = c.lag
	c.lag = 0.0
	var you: Vector3 = s.node.to_local(player.global_position)
	var look := PI
	if you.length()<3.6 and you.z>0: look = folk._yaw(p.position,you)
	var at: Vector3 = p.position
	if mine(s) and bag.on:   # 走到秤跟前看数
		at = Vector3(0.95,0,-1.25)
		look = folk._yaw(at,Bazaar.SCALE)
	else: at = Vector3(0.35,0,-1.25)
	var walk := p.position.distance_to(at)>0.03
	if walk: p.position = p.position.move_toward(at,0.8*dt)
	c.yaw = lerp_angle(c.yaw,look,1-exp(-dt*5))
	p.pose(c.yaw,0,c.phase*4 if walk else 0.0,false,false)
	if mine(s) and bag.on and bag.read<1.4: p.reach(0,Vector3(-0.10,1.12,-0.50))
	elif s.busy>0: for k in 2: p.reach(k,Vector3((k*2-1)*0.10,1.05+0.06*sin(s.busy*6),-0.45))
	elif fmod(c.phase,9.0)<2.6: p.reach(1,Vector3(0.16,1.0+0.03*sin(c.phase*8),-0.46))   # 归置归置货


## 卸到东篱的鲜菜先入收货棚。摊位开张和每笔交易后只补空位，未结账的不动。
const ChainStock := preload("res://脚本/供货零售.gd")
const SupplyStock := preload("res://脚本/供货链账.gd")
func refill() -> void:
	if not player or b.is_empty() or stalls.is_empty() or bag: return
	if dedicated:
		_refill_tomatoes(stalls[0].bins[0])
		return
	if not _is_f2():return
	var stock: Dictionary = player.life.data.get("trade",{})
	for bin in stalls[0].bins:
		if bin.local_tomato:_refill_tomatoes(bin)
	if stock.get("produce",0)<=0 and SupplyStock.ordinary_veg(player.life,"f2")<=ChainStock.VEG_RESERVE:return
	for bin in stalls[0].bins:
		if bin.local_tomato:continue
		for j in bin.pieces.size():
			if bin.pieces[j].left: continue
			if stock.get("produce",0)>0:stock.produce-=1
			elif not ChainStock.veg_retail(player.life,1,ChainStock.now(city.travel.day_night)):return
			_sold[b.key][1].erase("0_%d_%d"%[bin.i,j])
			bin.pieces[j].left = true
			bin.pieces[j].fresh = 1.0
			bin.mm.set_instance_color(j,Color.WHITE)
			_put(bin,j,0)
			if stock.get("produce",0)<=0 and SupplyStock.ordinary_veg(player.life,"f2")<=ChainStock.VEG_RESERVE:return


## 货架只是已签收批次的可见窗口；挑进袋仍归摊主，付款时才移出统一数量账。
func _tomato_now()->int:return ChainStock.now(city.travel.day_night) if city.travel else 0
func _tomato_price(bin:Dictionary)->void:
	var q:=SupplyStock.tomato_quote(player.life,_tomato_now())
	bin.good[1]=q.sell/100.0
	var count:=SupplyStock.tomatoes(player.life,"f2").size()
	var arrow: String=["↓","","↑"][q.direction+1]
	var words: String="星兜沟番茄 · %s"%("%d 份"%count if count>0 else "暂缺")
	words+="\n¥%s/斤 %s"%[String.num(bin.good[1],2).trim_suffix("0").trim_suffix("."),arrow]
	if bin.tag.text!=words:bin.tag.text=words
func _refill_tomatoes(bin: Dictionary) -> void:
	var rows:=SupplyStock.tomatoes(player.life,"f2")
	var now:=_tomato_now()
	_tomato_price(bin)
	for j in bin.pieces.size():
		var q: Dictionary=bin.pieces[j]
		q.left=j<rows.size()
		if q.left:
			var r: Dictionary=rows[j]
			q.tomato=r.id
			q.source=r.source
			q.liang=r.liang
			q.fresh=clampf(1.0-maxi(0,now-r.grown)/120.0,0.08,1.0)
			var size:=0.82 if q.liang==16 else 0.92 if q.liang<=3 else 1.12
			q.xf.basis=(Basis(Vector3.RIGHT,Bazaar.TILT)*Basis(Vector3.UP,j*1.1)).scaled_local(Vector3.ONE*size)
			var tint:=Color.WHITE.lerp(Color("a09571"),1.0-q.fresh)
			bin.mm.set_instance_color(j,tint)
			for k in 3:bin.bundle.set_instance_color(j*3+k,tint)
		else:
			q.erase("tomato")
		_put(bin,j,0.0)
