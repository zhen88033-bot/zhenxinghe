extends "res://脚本/农活.gd"
## 场部：老田过秤收货，院里有空筐、种子、农具，还停着一辆能开的三轮车。菜装上车，开到村口广场停下，乡亲就围过来买。
const Trike := preload("res://物件/三轮车.tscn")
const SCALE := Vector3(3.5,0,1.5)
const ROOM := 6
const MARKET := Vector2(60,228)       ## 村里广场，世界坐标
const STOPS := 26.0
const ASK := ["来%s，中午炖上","给我称点%s，看着就新鲜","你家地里的%s？那得买","%s咋卖？行，给我来些"]

var trike: DriveVehicle
var boss: Person
var _bed: StaticBody3D
var _shown := []           # 车上、秤上的筐：[账, 节点]
var _read: Label3D
var _scale_spot: StaticBody3D
var _buyers: Array[Person] = []
var _wait := 4.0
var _sold := 0
const BOARD:=Vector3(6.4,0,-.8)
var _career_note:Label3D
var _career_due:=0.0
var _review_spot:StaticBody3D
var _contract_spot:StaticBody3D
var _fert_bags:Array[MeshInstance3D]=[]
var _fert_label:Label3D
var _fert_mesh:Mesh

func build() -> void:
	reach = 22
	var s := Shaper.new(911)
	# 红砖房，前头带廊
	s.at(-6,0,-9)
	s.wall_x(-6,6,3,0.26,0,3.0,[[-4.6,-3.0,0.95,2.3],[-0.6,0.6,0,2.2],[2.4,4.4,0.95,2.3]],Shaper.BRICK,Shaper.C.brick)
	s.wall_x(-6,6,-3,0.26,0,3.0,[],Shaper.BRICK,Shaper.C.brick)
	for x: float in [-5.87,5.87]: s.wall_z(-2.87,2.87,x,0.26,0,3.0,[],Shaper.BRICK,Shaper.C.brick)
	s.box(-5.8,0,-2.9,5.8,0.04,2.9,Shaper.CONCRETE,Art.CONC)
	s.gable(-6.4,6.4,4.6,2.85,0,4.5,-3.6,3.0,Shaper.C.tile)
	for x: float in [-5.87,5.87]: s.gable_end(x,0.26,4.6,2.85,0,4.5,-3.6,3.0,3.0,-3.0,3.0,Shaper.C.brick)
	for q in [[-4.6,-3.0],[2.4,4.4]]: s.glass(Vector3(q[0],0.95,3),Vector3(q[1],0.95,3),Vector3(q[1],2.3,3),Vector3(q[0],2.3,3),Vector3.BACK)
	for x: float in [-6,-2,2,6]: s.solid_box(x-0.08,0,4.3,x+0.08,2.85,4.46,Shaper.WOOD,Art.WOOD)
	# 屋里：桌子、铁皮柜
	s.solid_box(-3.4,0,-2.0,-1.4,0.78,-1.2,Shaper.WOOD,Art.WOOD)
	s.solid_box(3.2,0,-2.8,4.6,1.9,-2.3,Shaper.PAINT,Color("6f8a86"))
	s.box(-2.8,0.78,-1.8,-2.2,0.8,-1.4,Shaper.PLAIN,Color("e6dfc8"))
	s.pop()
	# 卸筐区接场部前的硬地，称台与三轮车之间留出通行面。
	Dress.headland(s,Rect2(1.2,-0.64,6.7,3.95),0.045,Color("9b896e"))
	for z in [0.28,2.82]:
		s.box(2.35,0.046,z,4.72,0.05,z+0.047,Shaper.PAINT,Dress.CREAM,{ny=null})
	for x in [-9,-3]:
		Dress.lamp(self,Vector3(x,2.64,-4.67),6.8,1.45)
	s.solid_box(4.85,0,-1.52,5.03,3.34,-1.34,Shaper.GREY_WOOD,Color("675744"))
	s.tube(Vector3(4.94,3.19,-1.45),Vector3(4.94,3.23,-0.87),0.035,0.035,8,Shaper.METAL,Dress.STEEL)
	var yard_lamp := Dress.lamp(self,Vector3(4.94,3.14,-0.87),8.2,1.75)
	yard_lamp.shadow_enabled = not OS.has_feature("mobile")
	# 磅秤
	s.solid_box(SCALE.x-0.6,0,SCALE.z-0.5,SCALE.x+0.6,0.12,SCALE.z+0.5,Shaper.METAL,Color("3f6f8a"))
	s.solid_box(SCALE.x-0.05,0.12,SCALE.z-0.5,SCALE.x+0.05,1.25,SCALE.z-0.42,Shaper.METAL,Color("3f6f8a"))
	s.box(SCALE.x-0.22,1.2,SCALE.z-0.5,SCALE.x+0.22,1.5,SCALE.z-0.4,Shaper.PLAIN,Color("20262a"))
	# 收来的货码在棚下
	for i in 9:
		s.push(Transform3D(Basis.IDENTITY,Vector3(8.2+(i%3)*0.75,0.02+(i/3)*0.36,-5.2)))
		s.solid_box(-0.33,0,-0.24,0.33,0.32,0.24,Shaper.PLASTER,Color("b98a4e") if i%2 else Color("5d86a0"))
		s.pop()
	# 种子台
	s.solid_box(-10.4,0,-1.4,-5.2,0.62,-0.6,Shaper.WOOD,Art.WOOD)
	s.box(-10.5,0,-1.6,-5.1,1.9,-1.5,Shaper.PLANK,Color("8a6a48"))
	for i in Book.CROPS.size():
		s.at(-10.0+i*0.72,0.62,-1.0)
		Art._load(s,"种子")
		s.pop()
	Art.rack(s,-11.6,2.4,PI/2,["锄头","铁锹","锄头"])
	add_child(s.build("场部"))
	plaque("星兜沟农场场部",Vector3(-6,2.38,-2.98),0.42,3.6,Color("8e2a22"),Color("ffe29a"))
	sign_("今 日 收 购　现 过 秤 现 给 钱",Vector3(-7.8,1.68,-1.49),0.2,Color("fff2d0"))
	_read = sign_("0.0 斤",Vector3(SCALE.x,1.35,SCALE.z-0.395),0.15,Color("7ff0a4"),0,18)
	_read.shaded = false
	for i in Book.CROPS.size():
		var c: Array = Book.CROPS[i]
		sign_(c[0],Vector3(-10.0+i*0.72,1.35,-1.49),0.12,Color("f6ecd0"))
		sign_("¥%d"%c[1],Vector3(-10.0+i*0.72,1.18,-1.49),0.11,Color("f0c050"))
		spot(Vector3(-10.0+i*0.72,0.62,-1.0),Vector3(0.6,0.7,0.6),func() -> String: return "买一把%s种　¥%d"%[c[0],c[1]] if farm.empty() else "",_seed.bind(i))
	spot(Vector3(-11.4,0,2.4),Vector3(0.7,1.4,1.7),func() -> String: return "拿锄头" if farm.empty() else "把%s挂回去"%farm.hand.title if farm.hand.kind in ["锄头","铁锹"] else "",_tool)
	var pile := Shaper.new(912)
	for i in 4: pile.box(0,0,0,0.001,0.001,0.001,Shaper.PLAIN,Color.BLACK)
	for i in 6:
		var m := Art.show(Art.basket("",0))
		m.position = Vector3(0.2+(i%3)*0.62,0.02+(i/3)*0.12,-1.2)
		add_child(m)
	spot(Vector3(0.8,0,-1.2),Vector3(1.9,0.55,0.8),func() -> String: return "拿个空筐" if farm.empty() else "把空筐摞回去" if farm.hand.has("q") and farm.hand.q.n==0 else "",func() -> void:
		if farm.empty(): farm.new_basket()
		else: farm.lose(farm.hand.q))
	_scale_spot = spot(SCALE+Vector3(0,0.12,0.05),Vector3(1.1,0.7,0.8),_scale_words,_scale_use)
	spot(SCALE+Vector3(0,1.15,-0.45),Vector3(0.6,0.45,0.2),func() -> String:
		var q := on_scale()
		return "" if q.is_empty() or not Book.GOODS[q.what][4] else "从筐里拣两份带回家做饭",_keep)
	trike = Trike.instantiate()
	trike.name = "农用三轮车"
	trike.model = "农用三轮车"
	trike.position = position+Vector3(9.5,0.05,4.5)
	trike.rotation.y = PI/2
	# 车辆在 _ready 里记初始车位，先定位再入树，免得复位时堵住农场路。
	farm.add_child(trike)
	_bed = Carry.handle(trike,Vector3(-0.78,0.62,0),Vector3(1.25,0.75,1.2),_bed_words,_bed_use)
	# 收购站的真实经营板，避开称台、道路、三轮车装卸面。
	var panel:=Shaper.quick(927)
	for x in [-.66,.66]: panel.box(x-.035,0,-.06,x+.035,1.9,.04,Shaper.WOOD,Color("81664c"))
	panel.box(-.76,.68,-.065,.76,1.9,.04,Shaper.PLANK,Color("bda583"))
	panel.box(-.72,.72,.045,.72,1.82,.069,Shaper.PAINT,Color("435d4d"))
	panel.box(-.57,.84,.07,-.07,1.01,.13,Shaper.PAINT,Color("947641"))
	panel.box(.07,.84,.07,.57,1.01,.13,Shaper.PAINT,Color("6a9690"))
	var ob:=panel.build("家庭农场经营板")
	add_child(ob);ob.position=BOARD
	_career_note=Carry.text(ob,"家庭农场",Vector3(0,1.44,.084),.095,Color("ffefd0"),0,25)
	Carry.text(ob,"经营复核",Vector3(-.32,.92,.14),.10,Color("fff0d0"),0,18)
	Carry.text(ob,"签收购单",Vector3(.32,.92,.14),.10,Color("fff0d0"),0,18)
	_review_spot=spot(Vector3(-.32,.82,.12),Vector3(.51,.22,.14),func():return "核对租地契、货款和职业发展",_review,ob)
	_contract_spot=spot(Vector3(.32,.82,.12),Vector3(.51,.22,.14),_contract_words,_contract,ob)
	# 种子台旁独立实体肥料货架，每日实际可售袋数，拿到手才能施肥。
	var fm:=Shaper.quick(928)
	fm.box(-.17,-.19,-.08,.17,.19,.08,Shaper.CLOTH,Color("c5a979"))
	fm.ell(Vector3(0,.16,0),Vector3(.16,.05,.074),10,6,Shaper.CLOTH,Color("ba9862"))
	fm.box(-.15,-.045,.081,.15,.09,.088,Shaper.PAINT,Color("467c4d"))
	_fert_mesh=fm.mesh()
	var rack:=Shaper.quick(929)
	rack.solid_box(-.64,0,-.24,.64,.41,.24,Shaper.WOOD,Color("8f7b5c"))
	var stand:=rack.build("有限肥料库存")
	add_child(stand);stand.position=Vector3(-5.0,0,.45)
	for i in Book.Biz.FERT_STOCK:
		var m:=Art.show(_fert_mesh)
		stand.add_child(m)
		m.position=Vector3(-.45+(i%2)*.6,.6+(i/2)*.38,0)
		_fert_bags.append(m)
	_fert_label=Carry.text(stand,"肥料",Vector3(0,1.45,.10),.12,Color("f5e9cb"),0,18)
	spot(Vector3(0,.4,.12),Vector3(1.25,.85,.38),_fert_words,_fert_buy,stand)
	_fert_refresh()

func staff() -> void:
	boss = person("老田",false,"开五金店的",52,Vector3(1.8,0.03,0.6),PI,func() -> String:
		var q := on_scale()
		return "卖给老田　%.1f 斤　¥%d"%[Book.jin(q),Book.wholesale_price(player.life,q,floori(farm.now()))] if q else boss_words("老田"),_boss)
	boss.idle = func(q: Person, t: float) -> void: q.actor.reach(1,Vector3(0.2,1.12+0.02*sin(t*2),-0.34))
	for i in 3:
		var b := person("乡亲%d"%i,i!=1,["菜市场摊贩","搬家师傅","在外地做家政"][i],[58,44,35][i],Vector3.ZERO,0,_buyer_words.bind(i),_serve.bind(i))
		b.here = func() -> bool: return b.get_meta("on",false)
		people.erase(b)
		_buyers.append(b)
		b.set_meta("n",i)

func _boss() -> void:
	if on_scale():
		_sell()
		return
	if settle(boss): return
	var b := book()
	if b.baskets.any(func(q): return q.n>0): farm.say("老田：把筐搁磅秤上，看准斤数咱就结钱",4)
	elif b.plots["地"][0]<farm.day.date and b.plots["棚"][0]<farm.day.date:
		farm.say("老田：想自己种？东边菜地和后头二号棚都往外包，地头木桩上有张契，按个手印就成",6)
	elif farm.frozen(): farm.say("老田：露地冻得跟铁一样，这几个月就棚里能种。林带刷树、塘上凿冰也缺人",6)
	else: farm.say("老田：种子在台上，锄头在架上。渠里没水就去看看水泵",5)

func _seed(i: int) -> void:
	var c: Array = Book.CROPS[i]
	if player.life.data.cash<c[1]: return farm.say("钱不够，一把%s种 ¥%d"%[c[0],c[1]])
	if farm.take({kind="种子",title="%s种（%d 窝）"%[c[0],Book.HANDFUL],mesh=Art.load_mesh("种子"),two=true,crop=i,n=Book.HANDFUL}):
		player.life.data.cash -= c[1]
		Book.Biz.seed_paid(book(),c[1])

func _fert_words()->String:
	if not farm.empty():return ""
	if Book.Biz.fertilizer_stock(book(),farm.day.date)<=0:return "肥料售完，等次日补货"
	return "买肥料袋 ¥%d · %d次游戏用量"%[Book.Biz.FERT_COST,Book.Biz.FERT_USES]
func _fert_refresh()->void:
	var left:=Book.Biz.fertilizer_stock(book(),farm.day.date)
	for i in _fert_bags.size():_fert_bags[i].visible=i<left
	if is_instance_valid(_fert_label):_fert_label.text="肥料 ¥%d · 剩%d袋"%[Book.Biz.FERT_COST,left]
func _fert_buy()->void:
	if not farm.empty() or Book.Biz.fertilizer_stock(book(),farm.day.date)<=0:return
	if player.life.data.cash<Book.Biz.FERT_COST:return farm.say("钱不够买肥料。")
	if not farm.take({kind="肥料",title="肥料袋（%d次）"%Book.Biz.FERT_USES,mesh=_fert_mesh,two=true,n=Book.Biz.FERT_USES}):return
	if not Book.Biz.fertilizer_paid(book(),farm.day.date):
		farm.clear()
		return
	player.life.data.cash-=Book.Biz.FERT_COST
	_fert_refresh()

func _tool() -> void:
	if farm.empty(): farm.take_tool("锄头")
	else: farm.clear()

# ───────── 过秤 ─────────
func on_scale() -> Dictionary:
	for q in book().baskets: if q.at=="秤" and q.n>0: return q
	return {}

## 只有车停在场部秤旁、秤盘空着、老田在岗时才能整车交售。
func _truck_goods() -> Array:
	if not farm.empty() or on_scale() or not boss or not boss.present(): return []
	if trike.global_position.distance_to(to_global(SCALE))>7: return []
	return aboard().filter(func(q): return q.n>0)

func _scale_words() -> String:
	if on_scale(): return "把筐搬下来" if farm.empty() else ""
	var goods := _truck_goods()
	if goods:
		var amount := 0
		for q in goods: amount += Book.wholesale_price(player.life,q,floori(farm.now()))
		var words := "按住整车出售 · %d筐 · 基价¥%d"%[goods.size(),amount]
		return farm.bar(words) if farm.holding(_scale_spot) else words
	return "放上秤" if farm.hand.get("q",{}).get("n",0)>0 else ""

func _scale_use() -> void:
	var q := on_scale()
	if q:
		farm.lift(q)
		return
	if farm.empty():
		var goods := _truck_goods()
		if not goods: return
		var snapshot := goods.duplicate(true)
		farm.hold(_scale_spot,1.6,_sell_truck.bind(snapshot),Callable(),0.6,func() -> bool: return _truck_goods()==snapshot)
		return
	if not farm.hand.has("q") or farm.hand.q.n<=0: return
	q = farm.hand.q
	farm.clear()
	q.at = "秤"
	Foley.play(self,Foley.WOOD,-8.0,1.0,SCALE)
	farm.sync()
	farm.say("%.1f 斤"%Book.jin(q))

func _sell_truck(snapshot: Array) -> void:
	var goods := _truck_goods()
	if goods!=snapshot or not goods: return
	var total := 0
	var count := 0
	for q in goods:
		q.at = "秤"
		var paid := _sell()
		if paid<=0:
			q.at = "车"
			break
		count += 1
		total += paid
	farm.sync()
	farm.say("整车过秤 · 已收%d筐，实付¥%d%s"%[count,total," · 未收的货留在车上" if count<goods.size() else ""])

func _sell() -> int:
	var q := on_scale()
	if q.is_empty(): return 0
	var sku := ""
	if q.what=="羊绒": sku = "wool"
	elif q.what in ["鲤鱼","鲫鱼"]: sku = "fish"
	elif q.what in ["黄瓜","菠菜","香菇"] or Book.CROPS.any(func(c): return c[3]==q.what): sku = "veg"
	var site := {"wool":"farm_wool","fish":"farm_fish","veg":"farm_veg"}.get(sku,"") as String
	var weights: Array=[]
	if q.what=="番茄":weights.resize(q.n);weights.fill(Book.GOODS["番茄"][0])
	var posted: bool=Book.publish_tomatoes(player.life,weights,"私田","scale",floori(farm.now())) if q.what=="番茄" else (sku.is_empty() or Book.publish(player.life,site,sku,q.n,"scale",floori(farm.now())))
	if not posted:
		farm.say("收货账暂不能入库，筐先留在秤上。")
		return 0
	var what:String=q.what
	var jin:=Book.jin(q)
	var sum:=Book.wholesale_price(player.life,q,floori(farm.now()))
	var sold:=Book.Biz.sell(player.life,book(),q,q.n,sum,false,farm.day.date)
	farm.lose(q)
	farm.earn(sold.cash)
	boss.paying = 2.2
	farm.say("老田：%s %.1f 斤，¥%d，拿好%s"%[what,jin,sold.cash," · 合同溢价 ¥%d"%sold.bonus if sold.bonus>0 else ""],4)

	return sold.cash

func _keep() -> void:
	var q := on_scale()
	if q.is_empty(): return
	var n := mini(2,q.n)
	var shelf: Dictionary = player.life.data.pantry
	var old: Dictionary = shelf.get(q.what,{"liang":0,"fresh":1.0})
	var more: int = n*Book.GOODS[q.what][0]
	shelf[q.what] = {"liang":mini(999,old.liang+more),"fresh":(old.fresh*old.liang+more)/float(old.liang+more)}
	Book.Biz.discard(q,n)
	farm.say("拣了 %.1f 斤%s，回家灶台上能做饭"%[more/10.0,q.what])
	if q.n<=0: farm.lose(q)
	else: farm.sync()

# ───────── 三轮车 ─────────
func aboard() -> Array: return book().baskets.filter(func(q): return q.at=="车")

func _bed_words() -> String:
	if not farm.ready_hands(): return ""
	var n := aboard().size()
	if farm.hand.has("q"): return "装上车（%d/%d）"%[n,ROOM] if n<ROOM else "车斗满了"
	return "从车上搬下%s"%("一筐"+aboard()[-1].what if aboard()[-1].what else "空筐") if n and farm.empty() else ""

func _bed_use() -> void:
	if farm.hand.has("q"):
		if aboard().size()>=ROOM: return
		var q: Dictionary = farm.hand.q
		farm.clear()
		q.at = "车"
		Foley.play(trike,Foley.WOOD,-9.0)
		farm.sync()
	elif aboard(): farm.lift(aboard()[-1])

func sync() -> void:
	for c in _shown: c[1].queue_free()
	_shown.clear()
	var i := 0
	for q in book().baskets:
		if q.at=="车":
			var n := Art.show(Art.basket(q.what,q.n))
			trike.get_node("车架").add_child(n)
			n.position = Vector3(-0.5-0.46*(i/2),0.62,-0.27+0.54*(i%2))
			n.scale = Vector3.ONE*0.86
			_shown.append([q,n])
			i += 1
		elif q.at=="秤":
			var n := Art.show(Art.basket(q.what,q.n))
			add_child(n)
			n.position = SCALE+Vector3(0,0.12,0.05)
			_shown.append([q,n])
	var q := on_scale()
	if _read: _read.text = "%.1f 斤"%Book.jin(q) if q else "0.0 斤"

func refresh() -> void:
	sync()

# ───────── 村口摆摊 ─────────
func stall_open() -> bool:
	var at := trike.global_position
	return Vector2(at.x,at.z).distance_to(MARKET)<STOPS and not player.riding and aboard().any(func(q): return q.n>0) \
		and farm.day.hour>=7 and farm.day.hour<19 and player.global_position.distance_to(at)<18

## 人在不在农场都要管：车斗按得着按不着、村口有没有人来买
func _at_career_board()->bool:
	return is_instance_valid(player) and not player.flying and not player.riding and farm.empty() and boss!=null and boss.present() and to_global(BOARD+Vector3.UP).distance_to(player.global_position+Vector3.UP)<2.8

func _review()->void:
	if not _at_career_board():return
	farm.say(Book.Biz.review(player.life,book(),farm.day.date),6)

func _contract_words()->String:
	if Book.Biz.Progress.row(player.life,"农民").rank<2:return "承包经营者才能接收购协议"
	var r:=Book.Biz.view(book())
	if Book.Biz._contract_active(r.contract,farm.day.date):return "正在履行收购单，拿本人田里货给老田过秤"
	var o:=Book.Biz.offer(farm.day.date)
	return "签收购单：%s %d份 · 4天 · 实际交货价加25%%"%[o.crop,o.qty]

func _contract()->void:
	if not _at_career_board():return
	if not Book.Biz.accept(player.life,book(),farm.day.date):return farm.say("先核对承包资格和今日协议；一单未交齐不能再签。")
	Foley.play(self,Foley.PAPER,-8.0)
	farm.say("老田：按约把本人种的货过秤给我，只给实际交来的合格份数加价。",5)

func always(dt: float) -> void:
	_career_due-=dt
	if _career_due<=0 and is_instance_valid(_career_note) and global_position.distance_to(player.global_position)<28:
		_career_due=.6
		_career_note.text=Book.Biz.note(player.life,book(),farm.day.date)
		_fert_refresh()
	_bed.collision_layer = 2 if _bed_words()!="" else 0
	var open := stall_open()
	if open and _buyers[0].actor==null and _buyers[0].task<0 and _sold==0:
		farm.say("车往这儿一停，乡亲们瞅见就过来了。站在车边等着",5)
	for b in _buyers:
		if open or b.get_meta("on",false): _tick_buyer(b,open,dt)
	_wait -= dt
	if not open or _wait>0: return
	for b in _buyers:
		if not b.actor or b.get_meta("on",false): continue
		var stock := aboard().filter(func(q): return q.n>0)
		var q: Dictionary = stock[randi()%stock.size()]
		b.set_meta("what",q.what)
		b.set_meta("on",true)
		b.set_meta("state","来")
		b.set_meta("left",45.0)
		var a := randf()*TAU
		b.at = to_local(trike.global_position+Vector3(cos(a)*17,0,sin(a)*17))
		b.actor.visible = true
		b.handle.collision_layer = 2
		_wait = randf_range(5,10)
		break

func _side(b: Person) -> Vector3:
	return to_local(trike.global_transform*Vector3(-0.9+0.9*b.get_meta("n"),0.0,1.75 if to_local(player.global_position).distance_to(to_local(trike.global_transform*Vector3(0,0,-1.75)))<to_local(player.global_position).distance_to(to_local(trike.global_transform*Vector3(0,0,1.75))) else -1.75))

func _tick_buyer(b: Person, open: bool, dt: float) -> void:
	if not b.actor:
		_dress(b)
		if b.actor:
			b.actor.visible = false
			b.handle.collision_layer = 0
		return
	if not b.get_meta("on",false): return
	match b.get_meta("state"):
		"来":
			var to := _side(b)
			to.y = b.at.y
			if not open: _go_home(b)
			elif walk(b,to,1.35,dt):
				b.set_meta("state","等")
				farm.say("%s：%s"%["大婶" if b.look.woman else "大叔",ASK[randi()%ASK.size()]%b.get_meta("what")],4)
		"等":
			b.speed = 0
			var d := to_local(trike.global_position)-b.at
			b.yaw = lerp_angle(b.yaw,atan2(-d.x,-d.z),1-exp(-dt*5))
			pose(b)
			b.set_meta("left",b.get_meta("left")-dt)
			if not open or b.get_meta("left")<0: _go_home(b)
		"走":
			if walk(b,b.get_meta("to"),1.35,dt):
				b.set_meta("on",false)
				b.actor.visible = false
				b.handle.collision_layer = 0

func _go_home(b: Person) -> void:
	b.set_meta("state","走")
	var a := randf()*TAU
	b.set_meta("to",b.at+Vector3(cos(a)*16,0,sin(a)*16))

func _buyer_words(i: int) -> String:
	var b := _buyers[i]
	if b.get_meta("state","")!="等": return ""
	var q := _of(b.get_meta("what"))
	if q.is_empty(): return "说声卖完了"
	return "称给%s　%s　¥%d"%["大婶" if b.look.woman else "大叔",q.what,_part(q)]

func _of(what: String) -> Dictionary:
	for q in aboard(): if q.what==what and q.n>0: return q
	return {}
func _lot(q: Dictionary) -> int: return mini(q.n,maxi(1,Book.GOODS[q.what][2]/4))
func _part(q: Dictionary) -> int: return Book.price({"what":q.what,"n":_lot(q)},true)

func _serve(i: int) -> void:
	var b := _buyers[i]
	if b.get_meta("state","")!="等": return
	var q := _of(b.get_meta("what"))
	if q.is_empty(): farm.say("卖完啦，明儿再来")
	else:
		var sum := _part(q)
		var from: Vector3 = farm.to_local(trike.global_transform*Vector3(-0.7,0.9,0))
		farm.toss(q.what,from,farm.to_local(to_global(b.at+Vector3.UP)))
		var sold:=Book.Biz.sell(player.life,book(),q,_lot(q),sum,true,farm.day.date)
		farm.earn(sold.cash)
		_sold += 1
		farm.say("收了 ¥%d　%s"%[sum,["回头还上你这儿买","比集上的水灵","给你抹个零头？不用，正好"][randi()%3]])
		if q.n<=0:
			q.what = ""
		farm.sync()
	_go_home(b)
