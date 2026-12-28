extends RefCounted
## 九种批零业务：同一柜台有真实顾客，工作台和规则按行业变化。不是三次固定按键。
const Career:=preload("res://脚本/店员职业.gd")
const PublicShop:=preload("res://脚本/店铺经营.gd")
const Art := preload("res://脚本/批零陈设.gd")
const Spot := preload("res://脚本/人生互动.gd")
const Piece := preload("res://脚本/活计.gd")
const Ledger := preload("res://脚本/铺面账.gd")
const Carry := preload("res://脚本/搬货.gd")
const NAMES := ["","分批验货","按客称菜","篮单结算","搭配试穿","定制花束","带客找店","封样追溯","量裁试件","双串翻色"]
const POS := [-.93,-.31,.31,.93]
const WHITE := Color("fff3d7")
const INK := Color("24393d")
const RED := Color("bd5449")
const GREEN := Color("5b995f")
const GOLD := Color("dcac52")
const FLOWERS := [Color("d95a72"),Color("ffe6b0"),Color("7d9ce4")]
const CLOTH := [Color("b95167"),Color("528fae"),Color("a58c58")]
const COLORS := ["枣红","湖蓝","驼色"]
const CODES := ["Q17","M24","L36"]
static var prop_meshes := {}
var unit
var root: Node3D
var sign: StaticBody3D
var models: Array[Node3D] = []
var labels: Array[Label3D] = []
var spots: Array[StaticBody3D] = []
var guides: Array[StaticBody3D] = []
var guide_models: Array[Node3D] = []
var guide_labels: Array[Label3D] = []
var details: Label3D
var actor_note: Label3D
var npc_hand: MeshInstance3D
var job: Piece
var stage := "关闭"
var day := -1
var serial := 0
var passed := 0
var npc_passed := 0
var player_passed := 0
var clock := 0.0
var npc_wait := 0.0
var active := false
var seed := 0
var wrong := 0
var n := 0
var a := 0
var b := 0
var picked := -1
var scan := [false,false,false]
var bouquet: Array[int] = []
var history: Array[int] = []
var recipe: Array[int] = []
var grill := [0,0]
var heat := [0.0,0.0]
var changed := false
var guide_started := false
var guide_arrived := false
var measured := false
var helper_x := 0.0
var helper_phase := 0.0
var buyer_wait := false
var holding := false
var accepted := 0
var isolated := 0

class Job extends Piece:
	var station
	var owner_sale := false
	var loaded := false
	var index := 0
	var choice := 0
	func begin() -> void:
		title = NAMES[station.unit.id]
		minutes = 1.0 if station.unit.id!=6 else 1.65
		brief = station.instruction()
		station.begin_player(self)
	func step() -> String: return station.instruction()
	func tick(_dt: float) -> void:
		if not station.unit.boss_in() or station.day!=station.unit.post.today() or (owner_sale and station.unit._shop.get("stock",0)<=0):
			if post.piece==self: post._put_down()
	func clear() -> void: station.cancel_player(self)

func setup(u) -> void:
	unit = u
	root = Node3D.new()
	root.name = "现场业务实体台"
	unit.add_child(root)
	# 实际柜台面是 y .97，所有新交互均在柜台台面，旧活开工时让出原位置。
	for i in 4:
		var x: float = POS[i]
		var node := Node3D.new()
		root.add_child(node)
		node.position = Vector3(x,.97,.02)
		models.append(node)
		var spot := Spot.make(root,Vector3(x,.97,.13),Vector3(.55,.58,.54),"",operate.bind(i))
		spot.words = func(): return prompt(i)
		spots.append(spot)
		labels.append(unit._word("",Vector3(x,.88,.441),.075,WHITE,0.0,root))
	details = unit._word("",Vector3(0,1.64,.45),.085,WHITE,0.0,root)
	details.outline_size = 6
	actor_note = unit._word("",Vector3(0,1.95,0),.115,WHITE,0,unit.buyer.actor)
	actor_note.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	actor_note.outline_size = 8
	actor_note.hide()
	npc_hand = Carry.carton("样件")
	unit.helper.add_child(npc_hand)
	npc_hand.position = Vector3(0,.89,-.45)
	npc_hand.scale = Vector3.ONE*.73
	npc_hand.hide()
	# 可从柜台旁实体立牌接待正在排队的客人，也可由班长派出。
	var plaque := Shaper.quick()
	Art.box(plaque,1.72,.48,.39,.67,.28,.10,Color("355c5b"))
	unit.add_child(plaque.build("现场接客牌"))
	unit._word("接  客",Vector3(1.72,.63,.447),.12,WHITE)
	sign = Spot.make(unit,Vector3(1.72,.48,.42),Vector3(.68,.30,.14),"",request)
	sign.words = func(): return "接待现场顾客 · "+NAMES[unit.id] if stage=="等候" else "现场业务 · "+NAMES[unit.id]
	if unit.id==6:
		for i in 2:
			var at := Vector3(-7.3 if i==0 else 7.3,0,2.1)
			var gr := Node3D.new()
			root.add_child(gr)
			gr.position = at
			var body := Shaper.quick()
			Art.box(body,0,0,0,.36,.98,.36,Color("65747a"))
			Art.box(body,0,.97,0,.53,.19,.14,Color("385f6e"))
			gr.add_child(body.build("导览定位柱"))
			guide_labels.append(unit._word(["西侧服饰","东侧生活馆"][i],Vector3(0,1.25,.08),.11,WHITE,0,gr))
			guide_models.append(gr)
			var h := Spot.make(gr,Vector3(0,.5,0),Vector3(.56,.84,.36),"带顾客到达并确认",confirm_guide.bind(i))
			guides.append(h)
	deactivate()

func restore() -> void:
	if job and unit.post.piece==job: unit.post._put_down()
	job = null
	stage = "关闭"
	day = -1
	deactivate()

func deactivate() -> void:
	if not is_instance_valid(root): return
	root.hide()
	actor_note.hide()
	npc_hand.hide()
	for h in spots: h.collision_layer = 0
	for h in guides: h.collision_layer = 0
	if active:
		for m in unit.items: m.show()
		for l in unit.labels: l.show()
		for h in unit.spots: h.collision_layer = 2
		unit.helper.position = Vector3(0,0,-.86)
	active = false

func activate() -> void:
	root.show()
	active = true
	for m in unit.items: m.hide()
	for l in unit.labels: l.hide()
	for h in unit.spots: h.collision_layer = 0
	for h in spots: h.collision_layer = 2 if job!=null else 0
	for i in guides.size(): guides[i].collision_layer = 2 if job!=null and guide_started else 0
	actor_note.visible = unit.buyer.actor.visible

func clear_model(i: int) -> void:
	for child in models[i].get_children():
		models[i].remove_child(child)
		child.queue_free()
func prop(i: int,kind: String,scale_: float=.78,at:=Vector3.ZERO) -> MeshInstance3D:
	if not prop_meshes.has(kind):
		var template := Art.item(kind)
		prop_meshes[kind] = template.mesh
		template.free()
	var m := MeshInstance3D.new()
	m.mesh = prop_meshes[kind]
	models[i].add_child(m)
	m.scale = Vector3.ONE*scale_
	m.position = at
	return m
func mesh(i: int,s: Shaper,title: String) -> MeshInstance3D:
	var m := s.build(title)
	models[i].add_child(m)
	return m
func sticker(i: int,words: String,at:=Vector3(0,.41,.05),tint:=WHITE) -> Label3D:
	var l: Label3D = unit._word(words,at,.105,tint,0,models[i])
	l.outline_size = 5
	return l
func block(s: Shaper,x: float,y: float,z: float,w: float,h: float,d: float,c: Color) -> void:
	Art.box(s,x,y,z,w,h,d,c)
func badge(i: int,words: String,tint: Color) -> void:
	var s := Shaper.quick()
	block(s,0,0,0,.39,.055,.28,tint.darkened(.35))
	block(s,0,.05,-.055,.37,.20,.04,tint)
	mesh(i,s,"实物标识座")
	sticker(i,words,Vector3(0,.16,-.029))

func open_request() -> void:
	serial += 1
	seed = posmod(day+serial*5+unit.id,3)
	wrong = 0
	holding = false
	accepted = 0
	isolated = 0
	n = 0
	a = 0
	b = 0
	picked = -1
	scan = [false,false,false]
	bouquet.clear()
	history.clear()
	recipe.assign([seed,(seed+1)%3,seed] if seed!=1 else [1,0,2])
	grill = [0,0]
	heat = [0.0,0.0]
	changed = false
	guide_started = false
	guide_arrived = false
	measured = false
	stage = "等候"
	clock = 0.0
	npc_wait = .4
	unit.buyer.at = Vector3(2.5,0,2.3)
	unit.buyer.actor.position = unit.buyer.at
	rebuild()
	activate()

func request() -> void:
	if not unit.boss_in(): return unit.post.say("现在没营业，顾客明天来")
	if unit.post.piece: return unit.post.say("手上还有活，先做完或交回")
	if stage!="等候": return unit.post.say("等下一位顾客到柜台")
	if unit.owned():
		if unit._shop.stock<(3 if unit.id==3 else 1) or unit.post._refuse()!="": return unit.post.say("有空且有货才能接客")
		unit.post._start(new_job(true))
	elif unit.post.duty:
		unit.post._start(new_job(false))
	else: unit.post.say("顾客由同事接待；换工服上岗后你也能接客")
func new_job(own: bool) -> Job:
	var p := Job.new()
	p.station = self
	p.owner_sale = own
	return p
func ready_for_player() -> bool: return stage=="等候" and active and unit.boss_in()
func begin_player(j: Piece) -> void:
	job = j
	stage = "亲自服务"
	clock = 0.0
	activate()
	rebuild()
	refresh()
func cancel_player(j: Piece) -> void:
	if job!=j: return
	job = null
	stage = "交回"
	clock = 0.0
	# 未完成的商品和账目没有结算，交回柜台；顾客仍可由同事接待。
	unit.buyer.actor.hide()
	if unit.carry.held: unit.carry.clear()
	deactivate()

func target_a() -> int: return 2+seed
func target_b() -> int: return 1+seed%2
func prices() -> Array:
	if unit.id==3:
		if unit.owned():return [unit._shop.price,unit._shop.price,unit._shop.price]
		return [PublicShop.PRICE["饮料"],PublicShop.PRICE["零食"],PublicShop.PRICE["洗漱包"]]
	return [4+seed,5,3+seed%2]
func tender() -> int:return 50 if unit.id==3 and unit.owned() else 20
func change_due() -> int: return tender()-prices()[0]-prices()[1]-prices()[2]
func guide_side() -> int: return seed%2
func item_bad() -> bool: return (serial+n+seed)%3==1
func cut_target() -> int: return 2+seed
func prompt(i: int) -> String:
	if not job: return ""
	return labels[i].text+" · "+NAMES[unit.id]

func instruction() -> String:
	match unit.id:
		1: return "分级验货 %d/3 · 看左边样品，完好进绿筐，磕伤进隔离筐"%n
		2: return "客人要番茄%d份、土豆%d份 · 秤上%d+%d份"%[target_a(),target_b(),a,b]
		3: return "扫描篮中三件商品，再找零" if not changed else "顾客递 ¥%d · 应找 ¥%d · 钱槽 ¥%d"%[tender(),change_due(),a]
		4: return "顾客：%s / %d码 · 已试穿%s"%[COLORS[seed],37+(seed+1)%3," ✓" if measured else " 未确认"]
		5: return "顾客指定花束顺序：%s · 已插 %d/3"%[" → ".join(recipe.map(func(i):return ["红","奶白","蓝"][i])),bouquet.size()]
		6: return "顾客去%s；%s"%[["西侧服饰","东侧生活馆"][guide_side()],"请沿公共走廊同行、到定位柱确认" if guide_started else "在导览台接待再亲自带路"]
		7: return "虚构封样码 %s · 选择对应密封样盒并在读码器复核"%CODES[seed]
		8: return "客户要 %d 格展示木样 · 尺上 %d 格%s"%[cut_target(),a," · 已裁" if measured else " · 先丈量后交件"]
		9: return "模拟果串火候 · 两串均需翻面再摆盘，观察由浅到金黄"
	return "等待顾客"

func rebuild() -> void:
	for i in 4: clear_model(i)
	match unit.id:
		1:
			prop(0,"番茄")
			# 单个可见的验货样：压伤在模型表面呈褐色，完好则通红。
			var s := Shaper.quick()
			s.ell(Vector3(0,.35,0),Vector3(.095,.08,.095),12,8,Shaper.PLAIN,Color("ad825b") if item_bad() else RED)
			if item_bad(): s.ell(Vector3(.02,.374,.085),Vector3(.047,.033,.014),8,6,Shaper.PLAIN,Color("5e4834"))
			if not holding and n<3: mesh(0,s,"抽样番茄")
			sticker(0,"已取样" if holding else "全部分好" if n==3 else "磕伤" if item_bad() else "完好",Vector3(0,.5,.03))
			prop(1,"菜筐")
			badge(2,"隔离",RED)
			sticker(1,"通过%d"%accepted,Vector3(0,.35,.05),GREEN)
			sticker(2,"隔离%d"%isolated,Vector3(0,.36,.035),WHITE)
			prop(3,"秤")
			labels_text(["取样","完好筐","隔离筐","验收登记"])
		2:
			prop(0,"番茄");prop(1,"土豆");badge(2,"撤销",GOLD);prop(3,"秤")
			var s := Shaper.quick()
			for i in a: s.ell(Vector3(-.14+(i%3)*.075,.20+.04*(i/3),.04),Vector3.ONE*.038,10,7,Shaper.PLAIN,RED)
			for i in b: s.ell(Vector3(.04+(i%3)*.068,.21,.04),Vector3(.045,.034,.038),10,7,Shaper.PLAIN,Art.WOOD)
			mesh(3,s,"秤上实际蔬菜")
			sticker(3,str(a+b)+"份",Vector3(0,.45,.01))
			labels_text(["加番茄","加土豆","撤最后份","称重交货"])
		3:
			if not changed:
				for i in 3:
					prop(i,["牛奶","零食","洗漱包"][i])
					sticker(i,"已扫" if scan[i] else "¥%d"%prices()[i],Vector3(0,.46,.07),GREEN if scan[i] else WHITE)
				prop(3,"扫码器")
				labels_text(["扫饮料","扫零食","扫洗漱包","核销篮单"])
			else:
				for i in 3:
					var s := Shaper.quick()
					for k in (1 if i<2 else 2): s.tube(Vector3(.05*k,0,0),Vector3(.05*k,.036,0),.085,.085,18,Shaper.PLAIN,[Color("c49b64"),Color("9ca7a9"),Color("d0aa57")][i],true)
					mesh(i,s,"找零币")
					sticker(i,["¥1","¥2","¥5"][i],Vector3(0,.17,.04))
				prop(3,"收银")
				labels_text(["放1元","放2元","放5元","交找零"])
		4:
			prop(0,"衣服");prop(1,"鞋");badge(2,"试穿",GREEN);prop(3,"收银")
			var s := Shaper.quick()
			block(s,0,.02,0,.17,.05,.18,INK)
			block(s,0,.08,0,.045,.38,.045,INK)
			s.ell(Vector3(0,.45,0),Vector3(.105,.12,.08),12,8,Shaper.PLAIN,Color("cbbba4"))
			block(s,0,.19,0,.25,.22,.16,CLOTH[a])
			for side in [-1,1]: block(s,.15*side,.25,0,.095,.13,.15,CLOTH[a])
			mesh(2,s,"试衣人台与当前衣款")
			sticker(0,COLORS[a],Vector3(0,.41,.04))
			sticker(1,"%d码"%(37+b),Vector3(0,.41,.04))
			labels_text(["换颜色","换尺码","请试穿","交货"])
		5:
			for i in 3:
				var s := Shaper.quick()
				Art.jar(s,0,0,.09,.2,Color("70a2a8"))
				flower(s,Vector3(0,.28,0),FLOWERS[i])
				mesh(i,s,"鲜花色样")
			var s := Shaper.quick()
			Art.jar(s,0,0,.12,.27,Color("c3b497"))
			for i in bouquet.size(): flower(s,Vector3((i-1)*.078,.26,0),FLOWERS[bouquet[i]])
			mesh(3,s,"已插的实际花束")
			labels_text(["取红花","奶白花","蓝花","检查包扎"])
		6:
			prop(0,"广播");badge(1,"西侧",Color("466d80"));badge(2,"东侧",Color("466d80"));prop(3,"账本")
			labels_text(["开始带路","西侧服饰","东侧生活馆","等同行"])
		7:
			for i in 3:
				if picked==i: badge(i,"已移样",GOLD)
				else:
					var s := Shaper.quick()
					block(s,0,.02,0,.32,.25,.22,Color("e8dfc9"));block(s,0,.10,.114,.32,.07,.012,[Color("3f8297"),Color("9877b7"),Color("79a887")][i])
					mesh(i,s,"虚构封样盒")
					sticker(i,CODES[i],Vector3(0,.19,.125),INK)
			prop(3,"扫码器")
			if picked>=0:
				var s := Shaper.quick()
				block(s,-.07,.08,.13,.29,.18,.16,Color("e8dfc9"))
				mesh(3,s,"待核对封样")
				sticker(3,CODES[picked],Vector3(-.07,.20,.22),INK)
			labels_text(["选Q17盒","选M24盒","选L36盒","复核封样"])
		8:
			badge(0,"←",Color("516f7d"));badge(1,"→",Color("516f7d"));prop(2,"裁尺");prop(3,"收银")
			var s := Shaper.quick()
			block(s,0,.01,0,.49,.08,.27,INK)
			for i in 5: block(s,(i-2)*.09,.09,0,.014,.06,.23,Color("d6d7ca"))
			block(s,-.22+a*.09/2,.15,.025,.09*a,.055,.16,Art.WOOD)
			block(s,-.22+a*.09,.18,.025,.025,.12,.21,RED if not measured else GREEN)
			mesh(2,s,"刻度尺与实体木样长度")
			sticker(2,"%d格"%a,Vector3(0,.39,.05))
			labels_text(["减一格","加一格","确认长度","验件交付"])
		9:
			for i in 2:
				var s := Shaper.quick()
				block(s,0,0,0,.49,.08,.32,Color("4e5956"))
				for k in 4: block(s,(k-1.5)*.11,.08,0,.023,.035,.30,INK)
				block(s,0,.13,0,.43,.014,.014,Art.WOOD)
				var c := Color("d2a16c") if grill[i]==0 else Color("c54e39") if heat[i]<1.0 and grill[i]!=3 else GOLD if heat[i]<3.4 and grill[i]!=3 else GREEN if grill[i]==3 else Color("6b4033")
				for k in 4: s.ell(Vector3((k-1.5)*.092,.18,0),Vector3(.044,.043,.054),12,7,Shaper.PLAIN,c)
				mesh(i,s,"模拟双面果串")
				sticker(i,["待放","一面","二面","已摆盘"][grill[i]],Vector3(0,.32,.08))
			badge(2,"托盘",GREEN);prop(3,"收银")
			labels_text(["左串操作","右串操作","检查托盘","交货"])
	refresh()

func flower(s: Shaper,at: Vector3,c: Color) -> void:
	s.tube(at,at+Vector3.UP*.18,.009,.006,8,Shaper.PLAIN,GREEN,true)
	for k in 6: s.ell(at+Vector3(cos(k*TAU/6)*.033,.19,sin(k*TAU/6)*.033),Vector3(.027,.021,.027),9,6,Shaper.PLAIN,c)
	s.ell(at+Vector3.UP*.2,Vector3.ONE*.025,10,7,Shaper.PLAIN,GOLD)
func labels_text(values: Array) -> void:
	for i in 4: labels[i].text = values[i]
func refresh() -> void:
	if not active: return
	details.text = instruction()
	unit.board.text = "%s · %s · 今日 %d 位"%[NAMES[unit.id],stage,passed]
	actor_note.text = "等人让路" if buyer_wait else "等候" if stage=="等候" else "请同行" if unit.id==6 and guide_started else "服务中" if stage in ["亲自服务","同事处理"] else "谢谢"
	for i in guides.size():
		guide_models[i].visible = guide_started
		guides[i].collision_layer = 2 if job and guide_started else 0

func operate(i: int) -> void:
	if not job or stage!="亲自服务" or unit.post.piece!=job: return
	if unit.id==9 and unit.wet(): return unit.post.say("雨篷收着，请先遮住摊位")
	perform(i)
func pickup_sample(tag: String) -> bool:
	if not job: return true
	if unit.carry.held: unit.carry.clear()
	var why: String = unit.carry.take({"title":"业务样品","tag":tag,"down_words":"退回样品","down":drop_sample})
	if why!="":
		unit.post.say(why)
		return false
	return true
func drop_sample() -> void:
	unit.carry.clear()
	holding = false
	picked = -1
	if active: rebuild()
func reject(words: String) -> void:
	wrong += 1
	if job: unit.post.say(words,3)
func perform(i: int) -> void:
	var finished := false
	match unit.id:
		1:
			if n==3:
				if i==3: finished = true
				else: reject("三批分清了，到秤台核验")
			elif i==0:
				if not holding and pickup_sample("验货样"): holding=true
			elif i in [1,2] and holding:
				if (i==2)==item_bad():
					n += 1;holding = false
					if i==1: accepted+=1
					else: isolated+=1
					if job and unit.carry.held: unit.carry.clear()
				else: reject("样品分级不符，重新放对应筐")
			else: reject("先看样品并取样")
		2:
			if i==0 or i==1:
				if a+b<10:
					history.append(i)
					if i==0: a+=1
					else: b+=1
			elif i==2 and not history.is_empty():
				if history.pop_back()==0: a-=1
				else: b-=1
			elif i==3:
				if a==target_a() and b==target_b(): finished = true
				else: reject("份数不符，把多的撤掉再称")
		3:
			if not changed:
				if i<3:
					if scan[i]: reject("已扫码，不重复计价")
					else: scan[i] = true
				elif scan.count(true)==3: changed = true
				else: reject("还有商品没扫码")
			elif i<3:
				a += [1,2,5][i]
			else:
				if a==change_due(): finished = true
				else: reject("找零不符，退回钱槽重新配币");a=0
		4:
			if i==0: a=(a+1)%3;measured=false
			elif i==1: b=(b+1)%3;measured=false
			elif i==2:
				measured=a==seed and b==(seed+1)%3
				if not measured: reject("试穿不合客人要求，改颜色或尺码")
			elif measured: finished=true
			else: reject("客人还没试好衣服")
		5:
			if i<3 and bouquet.size()<3: bouquet.append(i)
			elif i==3:
				if bouquet==recipe: finished=true
				else: reject("花材顺序不符，拆花重新插");bouquet.clear()
		6:
			if i==0: guide_started=true
			else: reject("请和顾客同行，到目的地方向柱确认")
		7:
			if i<3:
				if pickup_sample(CODES[i]): picked=i
			elif picked==seed:
				if job and unit.carry.held: unit.carry.clear()
				finished=true
			else:
				reject("虚构码不一致，退回封样盒");picked=-1
				if job and unit.carry.held: unit.carry.clear()
		8:
			if i<2 and not measured: a=clampi(a+(-1 if i==0 else 1),0,4)
			elif i==2 and a>0: measured=true
			elif i==3 and measured:
				if a==cut_target(): finished=true
				else: reject("长度偏差，重做展示木样");measured=false;a=0
			else: reject("先丈量确定长度")
		9:
			if i<2:
				if grill[i]==0: grill[i]=1;heat[i]=0
				elif grill[i] in [1,2]:
					if heat[i]>=1.0 and heat[i]<=3.4: grill[i]+=1;heat[i]=0
					else: reject("颜色还没到金黄，继续等")
			elif i==3 and grill==[3,3]: finished=true
			else: reject("两串都要完成，金黄后再翻面或摆盘")
	if finished: complete()
	else: rebuild()

func confirm_guide(i: int) -> void:
	if not job or not guide_started: return
	var goal: Vector3 = guide_models[i].position
	if i!=guide_side(): return reject("不是顾客要的楼层商铺，请带她去另一边")
	if unit.buyer.at.distance_to(goal)>1.65: return reject("等顾客跟上再确认")
	complete()

func complete() -> void:
	if stage not in ["亲自服务","同事处理"]: return
	var j := job
	var human: bool = j!=null and unit.post.piece==j
	var quantity:=3 if unit.id==3 else 1
	if unit.owned():
		if unit._shop.stock<quantity:
			if j: cancel_player(j)
			else: restore()
			return
		if human:
			if not unit.sell(quantity):return
		else:
			if not unit.sell_npc(quantity):return
	else:
		if not unit.chain_service(NAMES[unit.id],a+b if unit.id==2 else 1):
			if j:unit.post._put_down()
			else:restore()
			return
	if human and unit.id==3:
		if unit.owned():
			Career.actual(unit,"收银","亲售%d"%unit._shop.personal_sales)
			Career.actual(unit,"接待","亲售%d"%unit._shop.personal_sales)
		else:
			Career.job(unit,"收银","篮单实际结算")
			Career.job(unit,"接待","本人交付篮单顾客")
	passed += 1
	if human: player_passed+=1
	else: npc_passed+=1
	stage = "送客"
	npc_hand.hide()
	clock = 0
	job = null
	holding = false
	for h in spots: h.collision_layer = 0
	for h in guides: h.collision_layer = 0
	if human:
		if j.owner_sale: unit.post._put_down()
		else:
			j.minutes *= maxf(.6,1.0-.07*wrong)
			j.finish()
	refresh()

func npc_action() -> int:
	match unit.id:
		1: return 3 if n==3 else (0 if not holding else (2 if item_bad() else 1))
		2: return 0 if a<target_a() else 1 if b<target_b() else 3
		3:
			if not changed:
				for i in 3:
					if not scan[i]: return i
				return 3
			var remain := change_due()-a
			return 2 if remain>=5 else 1 if remain>=2 else 0 if remain>0 else 3
		4: return 0 if a!=seed else 1 if b!=(seed+1)%3 else 2 if not measured else 3
		5: return recipe[bouquet.size()] if bouquet.size()<3 else 3
		6: return 0 if not guide_started else -1
		7: return seed if picked!=seed else 3
		8: return (0 if a>cut_target() else 1) if a!=cut_target() else 2 if not measured else 3
		9:
			for i in 2:
				if grill[i]==0 or (grill[i] in [1,2] and heat[i]>=1.3): return i
			return 3 if grill==[3,3] else -1
	return -1
func available_npc() -> bool:
	return not unit.owned() or (unit._shop.get("staff",false) and unit._shop.stock>=(3 if unit.id==3 else 1) and unit._shop.get("staff_live",0)+(3 if unit.id==3 else 1)<=14-unit._shop.price)
func buyer_go(to: Vector3,pace: float,dt: float) -> bool:
	var d: Vector3 = to-unit.buyer.at
	var next_at: Vector3 = unit.buyer.at.move_toward(to,pace*dt)
	var me: Vector3 = unit.to_local(unit.player.global_position)
	buyer_wait = absf(me.y-next_at.y)<1.5 and Vector2(me.x-next_at.x,me.z-next_at.z).length()<.57 and d.dot(me-unit.buyer.at)>0
	if buyer_wait and d.length()>.12:
		unit.buyer.speed=0
		return false
	return unit._go(unit.buyer,to,pace,dt)
func tick(dt: float,near: bool) -> void:
	if not is_instance_valid(root): return
	if not near or not unit.boss_in():
		if job and unit.post.piece==job and not unit.boss_in(): unit.post._put_down()
		if not job: stage="关闭"
		deactivate()
		return
	if unit.post.piece and unit.post.piece!=job:
		stage="关闭"
		deactivate()
		return
	if day!=unit.post.today():
		if job and unit.post.piece==job: unit.post._put_down()
		day=unit.post.today();passed=0;npc_passed=0;player_passed=0;serial=0;stage="关闭"
	if not job and unit.owned() and unit._shop.stock<=0:
		stage="关闭";deactivate();return
	if stage=="关闭":
		if passed<8: open_request()
		else: deactivate();return
	activate()
	clock += dt
	unit.buyer.actor.show()
	if stage=="送客":
		var left := buyer_go(Vector3(2.6,0,3.1),1.5,dt)
		unit._pose(unit.buyer)
		if left and clock>1.2: stage="关闭"
		refresh()
		return
	if stage=="交回":
		if clock>1.4: stage="关闭"
		return
	if unit.id==6 and guide_started:
		var to: Vector3 = guide_models[guide_side()].position
		if job:
			var me: Vector3 = unit.to_local(unit.player.global_position)
			# 只沿原商场公共走廊同行，玩家偏离则顾客等候，不跨商铺和墙。
			if absf(me.z-2.1)<2.1 and absf(me.x-unit.buyer.at.x)<4.8:
				var want := clampf(me.x,minf(0.0,to.x),maxf(0.0,to.x))
				buyer_go(Vector3(want,0,2.1),1.45,dt)
		else:
			buyer_go(to,1.3,dt)
			if unit.buyer.at.distance_to(to)<.15: complete()
		unit._pose(unit.buyer)
	else:
		buyer_go(Vector3(1.3,0,1.5),1.15,dt)
		unit._pose(unit.buyer)
	if stage=="等候" and clock>7.0 and available_npc():
		stage="同事处理";npc_wait=.3;clock=0
	if unit.id==9 and stage in ["亲自服务","同事处理"]:
		var draw := false
		for i in 2:
			if grill[i] in [1,2]:
				var old: int = floori(heat[i]*2)
				heat[i]+=dt
				if heat[i]>3.8:
					grill[i]=0;heat[i]=0;reject("模拟果串颜色过深，重新摆一串")
				if floori(heat[i]*2)!=old or grill[i]==0: draw=true
		if draw: rebuild()
	if stage=="同事处理":
		if unit.id==9 and unit.wet(): unit.shelter.show()
		if unit.id==6 and guide_started:
			unit.helper.position=unit.buyer.at+Vector3(.55,0,-.36)
			unit.helper.pose(unit.buyer.yaw,0,unit.buyer.phase,false,false,false,false,false,Vector3(0,0,-unit.buyer.speed))
		if not available_npc(): stage="关闭";return
		var i := npc_action()
		if i>=0:
			var aim_x: float = POS[i]
			helper_x=move_toward(helper_x,aim_x,dt*1.25)
			helper_phase+=dt*5.0
			unit.helper.position=Vector3(helper_x,0,-.86)
			npc_hand.visible=unit.id==1 and holding or unit.id==7 and picked>=0
			unit.helper.pose(PI,0,helper_phase,false,false,npc_hand.visible,false,false,Vector3(0,0,-.8) if absf(helper_x-aim_x)>.07 else Vector3.ZERO)
			unit.helper.head.rotation.x=-.3
			unit.helper.reach(1,Vector3(.2,.96,-.42))
			if npc_hand.visible: unit.helper.reach(0,Vector3(-.2,.96,-.42))
			if absf(helper_x-aim_x)<.07:
				npc_wait-=dt
				if npc_wait<=0:
					npc_wait=.45 if unit.id==9 else .68
					perform(i)
		else:
			unit.helper.pose(PI,0,0,false,false)
	refresh()
