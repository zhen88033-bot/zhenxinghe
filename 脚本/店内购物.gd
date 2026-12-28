extends Node
## 一个玩家只有一笔在办订单。held 预留库存，picked 另记货位，只有付款后才交付。
## 饭店例外，吃下去时出库，未结餐费随账本保存。店员和等待进度均为临时状态。
const E := preload("res://脚本/店铺经营.gd")
const Layout := preload("res://脚本/卖场造型.gd")
const Chain := preload("res://脚本/供货零售.gd")
const MilkShelf := preload("res://脚本/奶品货架.gd")
var milk_shelf:Node3D
const Plants := preload("res://脚本/厂子表.gd")
var layout := Layout.new()
var street: Node3D
var p: Player
var staff := {}
var slots := {}
var cards := {}            # 货架上写着哪家厂、哪天产的那张牌
var screens := {}
var tables := {}
var plates := {}
var pan: Node3D
var bag := Node3D.new()
var tray := Node3D.new()
var store_id := ""
var queue := ""
var timer := 0.0
var scanned := 0
var picked := []
var seat := ""
var meal := ""
var food_time := 0.0
var entered := ""
var warned := false
var elapsed := 0.0
var chats := {}
var waiting_for_return := false

func setup(s: Node3D) -> void:
	street = s
	p = s.player
	for id in Layout.STAFF:
		var title: String = E.SHOPS[id].title
		layout.build(self,s.rooms[title],id,s.STORES[title][0])
	milk_shelf = MilkShelf.new()
	room("x01").add_child(milk_shelf)
	milk_shelf.setup(self)
	p.cam.add_child(bag)
	bag.position = Vector3(.31,-.265,-.55)
	bag.scale = Vector3.ONE*.5
	for side in [-1,1]:
		layout.b.box(bag,Vector3(side*.26,.04,0),Vector3(.02,.18,.34),"176969")
		layout.b.box(bag,Vector3(0,.04,side*.16),Vector3(.52,.18,.025),"217979")
	layout.b.box(bag,Vector3(0,-.04,0),Vector3(.52,.025,.34),"174957")
	bag.hide()
	add_child(tray)

func room(id: String) -> Node3D:
	return street.rooms[E.SHOPS[id].title]

func record(id: String) -> Dictionary:
	return p.life.data.shops.stores[id]

func present(id: String) -> bool:
	return staff.has(id) and is_instance_valid(staff[id].node) and staff[id].node.is_visible_in_tree() and staff[id].node.is_inside_tree()

func shift(id: String,opened: bool,h: int) -> void:
	if not Layout.STAFF.has(id): return
	var hours: Array = E.SHOPS[id].shift
	var index := 0
	if h<hours[0]: h+=24
	for i in range(1,hours.size()-1):
		if h>=hours[i]: index=i
	if not opened or staff.has(id) and staff[id].index!=index:
		if staff.has(id):
			staff[id].node.hide()
			staff[id].node.collision_layer = 0
			staff[id].node.queue_free()
			staff.erase(id)
		if store_id==id:
			if opened and picked: stop_scan()
			else: clear_order()
		if not opened and id=="x02" and street.pushing: street.cancel_cart()
		if seat!="" and id==seat_id(): stand()
	if opened and not staff.has(id): staff[id] = layout.employee(self,room(id),id,index)
	for item in E.SHOPS[id].goods: stock(item,id)

func stock(item: String,id: String) -> void:
	if not slots.has(item): return
	var count: int = available(id,item)-p.life.held.get(item,0)
	var hidden := {}
	for pair in picked:
		if pair[0]==item: hidden[pair[1]]=true
	var real:int=0
	if id=="x01":
		var mark:Dictionary=record(id).get("chain_stock",{})
		real=mark.get("milk_box",0) if item=="饮料" else mark.get("food",0) if item=="零食" else 0
	if id=="x01" and item=="饮料" and Chain.market(p.life):
		real=0
	var ours := E.count(E.made(record(id),item))+real
	if id=="x01" and item=="饮料" and Chain.market(p.life): ours=0
	for i in slots[item].size():
		if cards.has(item): slots[item][i].mesh = layout.look(item,i<ours)   # 新来的摆在最上头
		var show_item := count>0 and not hidden.has(i)
		slots[item][i].visible = show_item
		if show_item: count-=1
	if cards.has(item):
		cards[item].visible = ours>0
		if real: cards[item].get_child(-1).text = "%s · 真实签收%d件"%[Plants.brand(item)[1],real]
		elif ours: cards[item].get_child(-1).text = "%s　%s产"%[Plants.brand(item)[1],day(E.made(record(id),item)[0][1])]

static func day(date: int) -> String:
	var d := Time.get_date_dict_from_unix_time(date*86400)
	return "%d月%d日"%[d.month,d.day]

## 架上第 i 件是哪天产的；不是厂里来的给 -1
func born(id: String,item: String,i: int) -> int:
	if id=="x01" and item=="饮料" and Chain.market(p.life): return -1
	if not cards.has(item): return -1
	for b in E.made(record(id),item):
		i -= b[0]
		if i<0: return b[1]
	return -1

func available(id:String,item:String)->int:
	return Chain.ordinary(record(id),p.life) if id=="x01" and item=="饮料" else int(record(id).stock[item])

func nearest(item: String,at: Vector3) -> int:
	var best := INF
	var index := -1
	for i in slots[item].size():
		var piece: Node3D = slots[item][i]
		if not piece.visible: continue
		var distance := at.distance_squared_to(piece.position+Vector3.UP*.1)
		if distance<best:
			best = distance
			index = i
	return index

func reset() -> void:
	if milk_shelf: milk_shelf.reset()
	stand()
	clear_order()
	entered = ""

func clear_order() -> void:
	var old := store_id
	store_id = ""
	p.life.held.clear()
	picked.clear()
	warned = false
	stop_scan()
	street.cancel_cart()
	if old!="" and not p.life.data.shops.is_empty():
		for item in E.SHOPS[old].goods: stock(item,old)

func stop_scan() -> void:
	queue = ""
	scanned = 0
	timer = 0
	for id in screens: screens[id].text = "欢迎光临"
	draw_order()

func draw_order() -> void:
	for node in [bag,street.goods,tray]:
		for child in node.get_children():
			if child is MeshInstance3D and child.has_meta("item"):
				child.hide()
				child.queue_free()
	var on_desk := queue in ["扫码","付款"]
	bag.visible = not picked.is_empty() and not on_desk and not street.pushing
	street.goods.visible = not picked.is_empty() and not on_desk and street.pushing
	if on_desk:
		if tray.get_parent()!=room(store_id): tray.reparent(room(store_id),false)
		tray.position = Vector3(0,1.08,-2.67)
	for i in picked.size():
		var piece := layout.pack(picked[i][0],picked[i][2]>=0)
		piece.set_meta("item",true)
		if on_desk:
			tray.add_child(piece)
			piece.position = counter_slot(i,false)
			piece.scale = Vector3.ONE*.68
		else:
			var parent: Node3D = street.goods if street.pushing else bag
			parent.add_child(piece)
			piece.scale = Vector3.ONE*.7
			piece.position = Vector3((i%3-1)*.157,(.75 if street.pushing else .02)+i/6*.14,(i/3%2-.5)*.15)

func counter_slot(i: int,passed: bool) -> Vector3:
	return Vector3((-1 if passed else 1)*(.34+.14*(i%2)),.18*(i/6),.15*(i/2%3)-.07)

func total() -> int:
	var cost := 0
	for pair in picked: cost += E.PRICE[pair[0]]
	return cost

func hint(node: Node) -> String:
	var a: String = node.action
	var id: String = node.id
	if not present(id): return "店员不在岗"
	if a=="推车": return "归还推车和商品" if street.pushing else "推购物车"
	if a=="店员" and id==store_id and picked: a="收银"
	if a=="店员":
		var name_tag: String = staff[id].title
		if id=="x04" and not p.life.held.has("买药"): return name_tag+" · 说说哪里不舒服"
		if id=="x03" and seat!="": return meal_hint()
		return name_tag+" · 聊天 / 问路"
	if slots.has(a):
		if a=="买药": return "药品 ¥8 · 请向药师说明症状"
		var made := born(id,a,nearest(a,node.to_local(p.ray.get_collision_point()))) if cards.has(a) else -1
		return "%s ¥%d · 拿一件　余 %d" % [a.trim_prefix("选") if made<0 else "%s（%s产）"%[Plants.brand(a)[0],day(made)],E.PRICE[a],available(id,a)-p.life.held.get(a,0)]
	if a.begins_with("退") and a!="退货": return "放回"+a.substr(1).trim_prefix("选")
	if a=="退货": return "退回"+picked.back()[0].trim_prefix("选") if picked else "退货盘"
	if a in ["收银","扫码台","收银屏"]:
		match queue:
			"排队": return "请在黄线旁稍候"
			"扫码": return "扫码 %d / %d"%[scanned,picked.size()]
			"付款": return "付款 ¥%d · 右侧红盘可退货"%total()
		return "放上柜台 · 共 %d 件"%picked.size()
	if tables.has(a):
		if a!=seat: return "坐下 · "+("用餐" if id=="x03" else "上网" if a.ends_with("-1") else "游戏")
		if id=="x03": return meal_hint()
		return street.prompt("上网" if a.ends_with("-1") else "游戏")
	if a in ["加油","修车","喷漆","改装"] and is_instance_valid(street.vehicle_service):return street.vehicle_service.hint(node)
	return street.prompt(a)

func act(node: Node) -> void:
	if p.locked or p.riding or not street.daily.world.in_city: return
	if p.global_position.distance_to(node.global_position)>4.5: return
	street.sync()
	var words := interact(node)
	if words!="": p.notice.emit(words)

func interact(node: Node) -> String:
	var a: String = node.action
	var id: String = node.id
	if not present(id): return "店员不在岗，暂时无法办理"
	if not p.life.data.enabled: return "按 I 开启生存玩法"
	if a=="店员" and id==store_id and picked: return checkout(id)
	if a=="店员":
		if id=="x03" and seat!="": return dine()
		if id=="x04" and not p.life.held.has("买药"): return pharmacy()
		var who: String = staff[id].title
		var n: int = chats.get(who,0)
		chats[who] = n+1
		if n%2==0: return who+"：上次忘记结账了，这回可要记得。" if record(id).get("incident",false) else who+"：今天过得怎么样？再问我可以帮你找东西。"
		var tips := {"x01":["零食在左后排。","饮料在右边蓝红瓶架。","洗漱包在左边第一排。"],"x02":["便当在左边，记得先推车。","矿泉水在右边。"],"x03":["两侧空桌都可以坐。"],"x04":["导航在左后方，饮水处在右边。"],"x06":["左边上网，右边打游戏。"],"g01":["加油机在门外顶棚下。"],"g02":["中间维修，两边喷漆和改装。"]}
		var lines: Array = tips.get(id,["往里走，柜台上有业务牌。"])
		return who+"："+lines[(n/2)%lines.size()]
	if slots.has(a):
		if a=="买药": return "请到收银台前向药师说明症状"
		if id=="x02" and not street.pushing: return "先到入口左侧推车"
		return take(id,a,node.to_local(p.ray.get_collision_point()))
	if a=="退货": return put_back(picked.back()[0] if picked else "")
	if a.begins_with("退"): return put_back(a.substr(1))
	if a in ["收银","收银屏","扫码台"]: return checkout(id)
	if a=="推车":
		if street.pushing:
			clear_order()
			return "未付款商品已放回，推车已归还"
		if store_id!="": return "请先归还手中商品"
		street.pushing = true
		street.set_physics_process(true)
		return "请到货架挑选便当和水"
	if tables.has(a):
		if seat!=a: return sit(a)
		if id=="x03": return dine()
		return street.transact("上网" if a.ends_with("-1") else "游戏")
	if a in ["加油","修车","喷漆","改装"] and is_instance_valid(street.vehicle_service):return street.vehicle_service.start(node)
	return street.transact(a)

func take(id: String,item: String,at: Vector3) -> String:
	if store_id!="" and store_id!=id: return "请先处理上家店的商品"
	if picked.size()>=12: return "篮子满了，先结账吧"
	var index := nearest(item,at)
	if index<0: return "已售罄"
	store_id = id
	var made := born(id,item,index)
	picked.append([item,index,made])
	Foley.play(p, Foley.BAG, -12.0)
	p.life.held[item] = p.life.held.get(item,0)+1
	stock(item,id)
	stop_scan()
	return "已取%s · 共%d件 ¥%d，货架上沿可放回"%[item.trim_prefix("选") if made<0 else Plants.brand(item)[0],picked.size(),total()]

func put_back(item: String) -> String:
	for i in range(picked.size()-1,-1,-1):
		if picked[i][0]!=item: continue
		picked.remove_at(i)
		Foley.play(p, Foley.BAG, -14.0, 1.18)
		p.life.held[item]-=1
		if p.life.held[item]==0: p.life.held.erase(item)
		stock(item,store_id)
		if picked.is_empty(): store_id=""
		stop_scan()
		return "已放回"+item.trim_prefix("选")
	return "没有可退的商品"

func checkout(id: String) -> String:
	if store_id!=id or picked.is_empty(): return "请先挑选商品"
	if not present(id) or staff[id].node.position.distance_to(staff[id].base)>.42: return "收银员不在台前"
	var local := room(id).to_local(p.global_position)
	if absf(local.x)>1.12 or local.z< -2 or local.z> -.15: return "请到收银台前的黄线排队"
	if queue=="":
		queue="排队"
		screens[id].text="请稍候"
		timer=.65
		return "请在黄线处排队，稍候扫码"
	if queue!="付款": return "请稍候"
	var d := p.life.data
	var order := p.life.held
	var food: int = order.get("零食",0)+order.get("选便当",0)
	var water: int = order.get("饮料",0)+order.get("选矿泉水",0)
	if d.food+food>9 or d.water+water>9 or d.medicine+order.get("买药",0)>9: return "背包容量不足，红盘可退货"
	var reason := E.purchase(d.shops,id,street.clock.date,floori(street.clock.hour),order,d)
	if reason!="": return reason+"，右边红盘可退货"
	for pair in picked: if pair[2]>=0: E.sell_made(record(id),pair[0],1,pair[2])
	d.food+=food
	d.water+=water
	d.medicine+=order.get("买药",0)
	if order.has("洗漱包"): p.life.change(4,35*order["洗漱包"])
	Foley.play(p, Foley.COIN)
	var paid := total()
	clear_order()
	return "已付款 ¥%d · 现金 ¥%s"%[paid,preload("res://脚本/生存.gd").yuan(d.cash)]

func pharmacy() -> String:
	if store_id!="" or queue!="": return "请先到收银台结账"
	if record("x04").stock["买药"]<=0: return "药品暂时缺货"
	if p.life.data.get("story",{}).get("injury","")!="" or not p.life.data.get("visit",{}).is_empty(): return "请到附属医院完成诊疗，左后方可以导航"
	store_id="x04"
	queue="取药"
	var symptom := "我想备一盒常用药"
	var needs: Array = p.life.data.needs
	if needs[0]<100: symptom="我觉得浑身不舒服"
	if needs[3]<25: symptom="我最近总是乏力"
	if needs[2]<25: symptom="我嘴里特别干"
	return symptom+"。  药师：稍等，我去药柜拿。"

func seat_id() -> String:
	return "x03" if seat.begins_with("餐桌") else "x06"

func sit(a: String) -> String:
	stand()
	seat=a
	var id := seat_id()
	var desk: Node3D = tables[a]
	var chair: Node3D = desk.get_meta("chair")
	p.add_collision_exception_with(chair)
	p.global_position = room(id).to_global(Vector3(desk.position.x,.04,1.26))
	p.velocity = Vector3.ZERO
	p.shop_seated = true
	p.look_to(room(id).global_rotation.y,-.39 if id=="x03" else -.08)
	p.reset_physics_interpolation()
	if id=="x06": return "对准屏幕开始，移动起身"
	if record(id).get("due",false): meal="待结账"
	elif p.life.data.meal:
		meal="已付"
		plates[seat].show()
	else: meal="迎客"
	return meal_hint()

var computer: Node2D

func start_pc(game: bool) -> void:
	computer = preload("res://脚本/电脑桌面.gd").new()
	p.locked = true
	if game: computer.app = "点灯"
	computer.mount(tables[seat].get_meta("display"), street.daily.get_parent(), _logout, null, 60 if game else 30)

func _logout() -> void:
	var elapsed_minutes: int = (60 if seat == "机位1" else 30) - maxi(0,computer.deadline - computer.minute)
	p.life.change(5,clampi(elapsed_minutes,0,60) * (45.0/60 if seat == "机位1" else 20.0/30))
	computer = null
	p.locked = false
	stand()

func stand() -> void:
	if is_instance_valid(computer):
		computer.close()
		return
	if seat!="":
		p.remove_collision_exception_with(tables[seat].get_meta("chair"))
		if plates.has(seat): plates[seat].hide()
		p.shop_seated=false
		if pan: pan.hide()
		p.life.held.erase("点菜")
	seat=""
	meal=""
	food_time=0

func meal_hint() -> String:
	match meal:
		"迎客": return "服务员正在过来 · 移动可起身"
		"点餐":
			var mark:Dictionary=record("x03").get("chain_stock",{})
			var fresh:=(" · 鲜菜%d份/鲜鱼%d条"%[mark.get("veg",0),mark.get("fish",0)]) if mark.get("veg",0)+mark.get("fish",0)>0 else ""
			return "点今日套餐 ¥16 · 餐后付款"+fresh
		"做菜","送菜": return "正在"+meal+"，可以随时起身"
		"已付","上桌": return "吃饭"
		"待结账": return "支付餐费 ¥16"
	return "坐下用餐"

const SupplyRetail := preload("res://脚本/供货零售.gd")
func dine() -> String:
	var r := record("x03")
	var d := p.life.data
	if meal=="点餐":
		SupplyRetail.bridge(p.life,d.shops,"x03",E.SHOPS.x03.goods,SupplyRetail.now(street.clock))
		if r.stock["点菜"]<=0: return "今天卖完了"
		p.life.held["点菜"]=1
		meal="做菜"
		food_time=2.5
	elif meal in ["上桌","已付"]:
		if meal=="已付": d.meal=false
		else:
			if not SupplyRetail.consume_sale(p.life,r,"x03",{"点菜":1},SupplyRetail.now(street.clock)):return "鲜货批次核对中，先等一下"
			r.stock["点菜"]-=1
			r.due=true
			p.life.held.erase("点菜")
		plates[seat].hide()
		Foley.play(p, Foley.PLATE)
		p.life.change(1,65)
		p.life.change(2,35)
		p.life.change(3,25)
		if not r.get("due",false):
			stand()
			return "用餐完毕"
		meal="待结账"
	elif meal=="待结账":
		var cost: int = E.PRICE["点菜"]
		if d.cash<cost: return "现金不足，餐费已记账"
		d.cash-=cost
		E.income(r,cost)
		Foley.play(p, Foley.COIN)
		r.due=false
		stand()
		return "已结清餐费 ¥%d"%cost
	return meal_hint()

func walk(worker: Dictionary,to: Vector3,dt: float) -> bool:
	var body: Node3D = worker.node
	var delta := to-body.position
	if delta.length()<.045: return true
	body.position=body.position.move_toward(to,dt*2.15)
	worker.person.pose(atan2(-delta.x,-delta.z),0,elapsed*9,false,false,false,false,false,Vector3(0,0,-2))
	return false

func serve(worker: Dictionary,dt: float) -> void:
	var actor = worker.person
	var table: Node3D = tables[seat]
	var side := signf(table.position.x)
	var near := Vector3(side*1.02,.9,.25)
	worker.dish.visible = meal=="送菜"
	if meal=="做菜":
		if not walk(worker,worker.base,dt): return
		actor.pose(0,-.4,0,false,false)
		actor.reach(0,Vector3(-.12,1.03,-.52))
		if not pan.visible:
			pan.show()
			Foley.play(pan, Foley.WOK, -7.0)
		food_time-=dt
		if food_time<=0:
			pan.hide()
			meal="送菜"
		return
	var reached := walk(worker,near,dt)
	if meal=="送菜":
		for i in 2: actor.reach(i,Vector3((i*2-1)*.16,1.1,-.42))
	if not reached: return
	actor.pose(-side*2.1,-.2,0,false,false)
	if meal=="迎客":
		meal="点餐"
		p.notice.emit(worker.title+"：今天吃份热菜吗？")
	elif meal=="送菜":
		worker.dish.hide()
		plates[seat].show()
		meal="上桌"
		Foley.play(plates[seat], Foley.PLATE)
		p.notice.emit("菜上齐啦，慢用")

func dispense(worker: Dictionary,dt: float) -> void:
	var at := Vector3(-1.65,.9,-3.23)
	var cabinet := Vector3(-1.56,.9,-1.31)
	worker.parcel.visible = queue in ["回柜台","交药"]
	match queue:
		"取药":
			if walk(worker,at,dt): queue="走近药柜"
		"走近药柜":
			if walk(worker,cabinet,dt):
				timer=.7
				queue="拿药"
		"拿药":
			worker.person.pose(PI/2,-.15,0,false,false)
			worker.person.reach(0,Vector3(-.12,1.23,-.48))
			timer-=dt
			if timer<=0: queue="回柜台"
		"回柜台":
			if walk(worker,at,dt): queue="交药"
		"交药":
			if walk(worker,worker.base,dt):
				var result := take("x04","买药",Vector3.ZERO)
				if not picked:
					clear_order()
					p.notice.emit(result)
				else: p.notice.emit("药师：药取好了，请在收银台扫码付款。")

	if worker.parcel.visible: worker.person.reach(0,worker.parcel.position+Vector3.UP*.1)

func scan(worker: Dictionary,dt: float) -> void:
	var actor = worker.person
	if queue=="付款":
		actor.pose(PI,0,0,false,false)
		return
	timer-=dt
	if queue=="排队":
		if timer>0: return
		queue="扫码"
		timer=.72
		screens[store_id].text="扫码 1 / %d"%picked.size()
		draw_order()
	var progress := clampf(1-timer/.72,0,1)
	var item_pos := counter_slot(scanned,false).lerp(counter_slot(scanned,true),progress)
	var x := item_pos.x
	var y := .14*sin(progress*PI)
	var piece: Node3D = tray.get_child(scanned)
	piece.position = item_pos+Vector3.UP*y
	actor.pose(PI,-.51,0,false,false)
	actor.reach(0,Vector3(-maxf(x,0),1.14+y,-.53))
	actor.reach(1,Vector3(-minf(x,0),1.14+y,-.53))
	if timer>0: return
	piece.position=counter_slot(scanned,true)
	Foley.play(piece, Foley.SCAN, -11.0)
	scanned+=1
	timer=.72
	screens[store_id].text = "%d / %d"%[scanned,picked.size()]
	if scanned==picked.size():
		queue="付款"
		screens[store_id].text="¥ %d"%total()
		p.notice.emit("%s：共 ¥%d，请确认付款"%[worker.title,total()])

func idle(id: String,worker: Dictionary,dt: float) -> void:
	if not walk(worker,worker.base,dt): return
	var actor = worker.person
	var mode := int(elapsed/4)%3
	var guest := entered==id and p.global_position.distance_to(worker.node.global_position)<2.45
	actor.pose(PI,0 if guest else -.38,0,false,false)
	if guest:
		var toward: Vector3 = worker.node.to_local(p.global_position)
		actor.head.rotation.y=clampf(atan2(toward.x,toward.z),-.8,.8)
		return
	if mode==0:
		worker.phone.show()
		actor.reach(1,Vector3(.14,1.16,-.36))
	elif mode==1:
		worker.cloth.show()
		worker.cloth.position.x=.21+sin(elapsed*5)*.2
		actor.reach(1,worker.cloth.position)
	else:
		if id in ["x01","x02","x04"]:
			worker.parcel.show()
			worker.parcel.position=Vector3(-.3+.17*sin(elapsed*2),1.05+.06*sin(elapsed*4),-.44)
			actor.reach(0,worker.parcel.position+Vector3.UP*.1)

func incident(id: String) -> void:
	var r := record(id)
	r.incident=true
	r.score=maxi(0,r.score-8)
	p.notice.emit("店员记住了这次未结账离店，口碑下降")

# 身体移动、离席和结账区域的安全检查属于物理步，不能因渲染帧掉帧而迟到。
func _physics_process(_dt:float)->void:
	if not p or p.life.data.shops.is_empty():return
	if seat!="":
		var at: Vector3 = tables[seat].get_meta("chair").global_position
		if not p.life.data.enabled or p.global_position.distance_to(at)>.52 or Vector2(p.velocity.x,p.velocity.z).length()>.4 or (p.locked and not is_instance_valid(computer)) or p.flying or p.riding or not present(seat_id()): stand()
	if store_id!="":
		var pos := room(store_id).to_local(p.global_position)
		if not present(store_id) or not p.life.data.enabled: clear_order()
		elif pos.z>7.8 or absf(pos.x)>5.7 or pos.z< -5.5 or absf(pos.y)>2 or not street.daily.world.in_city:
			if picked: incident(store_id)
			clear_order()
		elif pos.z>4.25 and not warned and picked:
			warned=true
			p.notice.emit("等等！还没付款，请回来结账或放回货架")
		elif queue!="" and pos.distance_to(Vector3(0,0,-2.55))>2.75:
			if not picked: clear_order()
			else: stop_scan()
	if entered=="x03" and record("x03").get("due",false) and room("x03").to_local(p.global_position).z>4.2 and not waiting_for_return:
		waiting_for_return=true
		p.notice.emit("餐费还没付，请回餐桌结账。")
	if entered!="" and not street.inside(entered):
		if entered=="x03" and record("x03").get("due",false): incident("x03")
		waiting_for_return=false
		entered=""

func _process(dt: float) -> void:
	if not p or p.life.data.shops.is_empty(): return
	elapsed+=dt
	if bag.visible:
		var holder: Node3D = p._avatar if p.third_person else p.cam
		if bag.get_parent()!=holder:
			bag.reparent(holder,false)
			bag.position = Vector3(.39,.79,-.24) if p.third_person else Vector3(.31,-.265,-.55)
			bag.scale = Vector3.ONE*(.86 if p.third_person else .5)
	if not street.daily.world.in_city: return
	for id in staff:
		var w: Dictionary = staff[id]
		if not present(id) or w.node.global_position.distance_squared_to(p.global_position)>324: continue
		if entered=="" and street.inside(id):
			entered=id
			p.notice.emit(w.title+("：上次没结账，今天别忘了。" if record(id).get("incident",false) else "：欢迎光临！"))
		for prop in [w.phone,w.cloth,w.dish,w.parcel]: prop.hide()
		if id=="x03" and meal!="": serve(w,dt)
		elif id==store_id and queue!="":
			if picked: scan(w,dt)
			else: dispense(w,dt)
		else: idle(id,w,dt)
