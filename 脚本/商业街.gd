extends Node3D
## 广场局部坐标。每间店以地面中心为原点，入口朝 +Z，随市区一起换原点。
## 广场西边隔一条小街：新华里（九间门脸，楼上住人，楼体由 工具/城区规划.gd 的 _square_side 烘焙，脚本/街区.gd 再挪到路西）、独栋的商场、临新华大街的加油站和汽修店。
const Rooms := preload("res://脚本/店铺内景.gd")
const STORES := {
	"便利店":["13756b","零食","饮料","洗漱包"],
	"超市":["b34937","选便当","选矿泉水","结账","推车"],
	"饭店":["a64329","点菜","用餐"],
	"便民药房":["247d94","医院导航","买药","服药"],
	"加油站":["23659c","加油","补给"],
	"汽修店":["80502c","修车","喷漆","改装"],
	"银行":["22566a","存钱","取钱","余额"],
	"网吧":["56468c","上网","游戏"],
	"酒店":["995839","开房","淋浴","睡觉"],
	"小区住宅":["557b51","租房","买房","装修","回家休息"],
	"商场":["963f68","购物","上楼"],
	"火车站":["385277","买票","候车","乘车"]
}
const Economy := preload("res://脚本/店铺经营.gd")
const PRICE := Economy.PRICE
var ids := {}
var services := {}
var fronts := {}
var packs := {}
var last_tick := -9999999
var exiting := ""
var clock: DayNight

func catalog(title: String) -> Dictionary:
	return Economy.SHOPS[ids[title]]

func display(pack: Node3D,item: String) -> void:
	if not packs.has(item): packs[item] = []
	packs[item].append(pack)

func update_stock(id: String) -> void:
	var spec: Dictionary = Economy.SHOPS[id]
	for item in spec.goods:
		var count: int = player.life.data.shops.stores[id].stock[item]
		var list: Array = packs.get(item,[])
		var visible_count := ceili(float(count)*list.size()/spec.goods[item][1])
		for i in list.size(): list[i].visible = i<visible_count

func inside(id: String) -> bool:
	var pos: Vector3 = rooms[Economy.SHOPS[id].title].to_local(player.global_position)
	return absf(pos.x)<5.5 and pos.z>=-5 and pos.z<5.55 and pos.y>=-1 and pos.y<7.2

func close_door(id: String,closed: bool) -> void:
	var door: StaticBody3D = fronts[id].door
	door.visible = closed
	door.collision_layer = 1 if closed else 0
	door.collision_mask = 1 if closed else 0

func _process(_dt: float) -> void:
	if not exiting.is_empty() and not inside(exiting):
		close_door(exiting,true)
		exiting = ""
	sync()

func sync() -> void:
	player.life.sync_shops(clock)
	var tick := clock.date*24+floori(clock.hour)
	if last_tick==tick: return
	last_tick = tick
	exiting = ""
	for id in fronts:
		var spec: Dictionary = Economy.SHOPS[id]
		var opened := Economy.opened(spec,clock.date,floori(clock.hour))
		var front: Dictionary = fronts[id]
		front.lights.visible = opened
		front.status.text = "营业中" if opened else "已打烊"
		front.status.modulate = Color("acffd7" if opened else "ffad93")
		if not opened and inside(id): exiting = id
		close_door(id,not opened and exiting!=id)
		if not opened and spec.title=="超市" and pushing: cancel_cart()
		update_stock(id)

func unavailable(action: String) -> String:
	if not services.has(action) or action in ["下楼","用餐","淋浴","睡觉","服药","医院导航"]: return ""
	var spec: Dictionary = Economy.SHOPS[services[action]]
	if not Economy.opened(spec,clock.date,floori(clock.hour)): return "已打烊 · "+Economy.schedule(spec)
	return ""

const PanelScript := preload("res://脚本/生活面板.gd")
var daily: PanelScript
var player: Player
var rooms := {}
var cars: Array[DriveVehicle] = []
var east: Node3D
var cart: Node3D
var pushing := false
var basket := Vector2i.ZERO
var decor: Node3D
var dinner: Node3D
var goods: Node3D
var builder := Rooms.new()

func setup(panel,metro) -> void:
	name = "新华商业街"
	daily = panel
	player = panel.world.player
	clock = daily.world.day_night
	for id in Economy.SHOPS:
		var title: String = Economy.SHOPS[id].title
		ids[title] = id
		for action in STORES[title].slice(1): services[action] = id
	services["美食街"] = ids["商场"]
	var city := daily.world.city
	transform = city.get_node("地标/新华广场").transform.translated_local(Vector3.UP * 0.16)
	var i := 0
	for title in STORES:
		var room := StaticBody3D.new()
		room.name = title
		add_child(room)
		var solo: bool = title in ["商场","加油站","汽修店"]
		if title=="商场": room.position = Vector3(-91,0,75)
		elif solo: room.position = Vector3(-93 if title=="汽修店" else -110,0,-84)
		else:
			room.position = Vector3(-120,0,30-i*11)
			i += 1
		room.rotation.y = PI if title in ["加油站","汽修店"] else PI/2
		rooms[title] = room
		builder.build(room,title,STORES[title],self,solo)
		if ids.has(title): fronts[ids[title]] = builder.storefront(room,Economy.schedule(catalog(title)))
		daily.atlas.places[title] = daily.atlas.flat(room.to_global(Vector3(0,0,6)))
	builder.row(self,Vector3(-120,0,-14),101)
	builder.forecourt(rooms["加油站"])
	east = metro.gates["呼和浩特东站"]
	city.get_node("新华广场实景").link(daily.world,metro,self)
	builder.counter(east,Vector3(2,0,3.5),"返程","385277",self)
	for car in daily.world.get_parent().find_children("*","DriveVehicle",true,false):
		if not car is SkyFalcon: cars.append(car)
	player.life.restored.connect(refresh)
	refresh()

func refresh() -> void:
	last_tick = -9999999
	cancel_cart()
	var d := player.life.data
	decor.visible = d.decor
	dinner.visible = d.meal
	for car in cars:
		car.apply_paint(d.fleet.get(car.model,{}).get("blue",false))

func cancel_cart() -> void:
	pushing = false
	basket = Vector2i.ZERO
	goods.hide()
	cart.position = Vector3(-3.5,0,2.5)
	cart.rotation.y = 0
	set_physics_process(false)

func _physics_process(_dt: float) -> void:
	var room: Node3D = rooms["超市"]
	var pos := room.to_local(player.global_position)
	if absf(pos.x)>5.5 or absf(pos.z)>5 or absf(pos.y)>1 or player.locked:
		var had := pushing
		cancel_cart()
		if had: player.notice.emit("购物车已归还，未结账商品已放回")
		return
	var facing := -player.cam.global_basis.z
	facing.y = 0
	var at := room.to_local(player.global_position + facing.normalized()*0.85)
	cart.position = Vector3(clampf(at.x,-4.6,4.6),0,clampf(at.z,-3.25,4.3))
	cart.rotation.y = player.cam.global_rotation.y-room.global_rotation.y

func prompt(action: String) -> String:
	sync()
	var reason := unavailable(action)
	if reason!="": return reason
	if services.has(action) and Economy.SHOPS[services[action]].goods.has(action):
		if player.life.data.shops.stores[services[action]].stock[action]==0: return "已售罄 · 清晨 5 点补货"
	var d := player.life.data
	match action:
		"选便当": return "放入便当 ¥10"
		"选矿泉水": return "放入矿泉水 ¥2"
		"结账": return "结账 ¥%d" % (basket.x*PRICE["选便当"]+basket.y*PRICE["选矿泉水"])
		"推车": return "归还购物车" if pushing else "推购物车"
		"服药": return "服药 ×%d" % d.medicine
		"买票": return "呼和浩特东站 · ¥8"
		"返程": return "乘车回新华广场 ¥8"
		"租房": return "短租一晚 ¥30"
		"取钱": return "取款 ¥%d" % mini(10,d.bank)
		"上楼","下楼": return "乘扶梯"+action
		"洗漱包": return "购买并使用洗漱包 ¥5"
		"喷漆": return "切换蓝漆 / 原漆 ¥10"
		"加油","修车","改装":
			if d.car:
				var car := player.life.vehicle(d.car)
				return "%s %s ¥%d · 油量 %d%% 车况 %d%%" % [d.car,action,PRICE[action],car.fuel,car.condition]
	return action + (" ¥%d" % PRICE[action] if PRICE.has(action) else "")

func use_service(action: String) -> void:
	if player.locked or player.riding or not daily.world.in_city: return
	player.notice.emit(transact(action))

func transact(action: String) -> String:
	sync()
	var reason := unavailable(action)
	if reason!="": return reason
	var life := player.life
	var d := life.data
	if action == "医院导航":
		daily.atlas.navigate(daily.atlas.places["附属医院"],"附属医院")
		return "已导航至附属医院门诊"
	if action in ["上楼","下楼"]:
		escalator(action == "上楼")
		return "商场 · "+action
	if not d.enabled: return "按 I 开启生存玩法后使用服务"
	var cost: int = PRICE.get(action,0)
	if action in ["选便当","选矿泉水","结账"]: cost = 0
	if action == "返程": cost = 8
	if d.cash < cost: return "现金不足，还差 ¥%d" % (cost-d.cash)
	var id: String = services.get(action,"")
	var order := {}
	if action=="结账":
		if basket==Vector2i.ZERO: return "购物车为空"
		if d.food+basket.x>9 or d.water+basket.y>9: return "背包容量不足"
		if basket.x: order["选便当"] = basket.x
		if basket.y: order["选矿泉水"] = basket.y
	elif id!="" and Economy.SHOPS[id].goods.has(action):
		match action:
			"选便当","选矿泉水":
				if not pushing: return "请先到入口推购物车"
				if d.shops.stores[id].stock[action]<=(basket.x if action=="选便当" else basket.y): return "库存不足"
			"零食","购物":
				if d.food>=9: return "背包已满"
			"饮料":
				if d.water>=9: return "背包已满"
			"买药":
				if d.medicine>=9: return "药盒已满"
			"点菜":
				if d.meal: return "已点菜，请到餐桌用餐"
		if action not in ["选便当","选矿泉水"]: order[action] = 1
	if not order.is_empty():
		reason = Economy.purchase(d.shops,id,clock.date,floori(clock.hour),order,d)
		if reason!="": return reason
		cost = 0
		update_stock(id)
	var hours := 0.0
	var message := action+"完成"
	match action:
		"零食","饮料","购物","补给":
			if action=="补给" and (d.food>=9 or d.water>=9): return "背包已满"
			if action != "饮料": d.food += 1
			if action in ["饮料","补给"]: d.water += 1
			message = "已装入背包，按 I 食用"
		"洗漱包","淋浴":
			if action == "淋浴" and not d.room: return "请先在前台开房"
			life.change(4,80 if action == "淋浴" else 35)
			hours = 0.25
		"推车":
			if pushing:
				cancel_cart()
				return "已退回商品和购物车"
			pushing = true
			set_physics_process(true)
			return "在货架选购，再到收银台结账"
		"选便当","选矿泉水":
			var food := action == "选便当"
			if (d.food+basket.x if food else d.water+basket.y) >= 9: return "背包容量不足"
			basket += Vector2i.RIGHT if food else Vector2i.DOWN
			goods.show()
			return "便当 ×%d　水 ×%d　合计 ¥%d" % [basket.x,basket.y,basket.x*PRICE["选便当"]+basket.y*PRICE["选矿泉水"]]
		"结账":
			d.food += basket.x
			d.water += basket.y
			cancel_cart()
		"点菜":
			d.meal = true
			dinner.show()
			message = "热菜已上桌，请到餐桌用餐"
		"用餐","美食街":
			if action == "用餐":
				if not d.meal: return "请先点菜"
				d.meal = false
				dinner.hide()
			life.change(1,65)
			life.change(2,35)
			life.change(3,25)
			hours = 0.5
		"服药":
			if d.get("story",{}).get("injury","") != "" or not d.get("visit",{}).is_empty(): return "请到附属医院完成诊疗"
			if d.needs[0] >= 100: return "身体健康，无需治疗"
			if not d.medicine: return "请先买药"
			d.medicine -= 1
			life.change(0,30)
			message = "健康恢复至 %d" % d.needs[0]
		"买药":
			d.medicine += 1
			message = "药品 ×%d　到旁边饮水处服药" % d.medicine
		"加油","修车","喷漆","改装":
			if not d.car: return "请先驾驶一辆地面载具，再来办理远程服务"
			var car := life.vehicle(d.car)
			match action:
				"加油","修车":
					var field := "fuel" if action == "加油" else "condition"
					if car[field]>=100: return "车辆状态已满"
					car[field] = 100.0
				"喷漆":
					car.blue = not car.blue
					for vehicle in cars:
						if vehicle.model == d.car: vehicle.apply_paint(car.blue)
				"改装":
					if car.tuned: return "已改装"
					car.tuned = true
					message = "加速性能提升 20%"
			message = d.car+" · "+message
		"开房":
			if d.room: return "已有房卡，可淋浴或睡觉"
			d.room = true
			message = "已领房卡，睡醒自动退房"
		"睡觉","回家休息":
			if action == "睡觉":
				if not d.room: return "请先开房"
				d.room = false
			else:
				if not d.housing: return "请先租房或买房"
				if d.housing == 1: d.housing = 0
			daily.sleeping = true
			hours = 8
			if action == "回家休息" and d.decor: life.change(5,20)
			message = "休息了 8 小时"
		"上网","游戏":
			hours = 0.5 if action == "上网" else 1.0
			life.change(5,20 if action == "上网" else 45)
		"存钱","取钱","余额":
			if action == "取钱": cost = -mini(10,d.bank)
			d.bank += cost
			message = "存款 ¥%d" % d.bank
		"租房","买房":
			if d.housing == 2 or action == "租房" and d.housing: return "已有住房"
			d.housing = 1 if action == "租房" else 2
		"装修":
			if d.housing != 2: return "买房后可以装修"
			if d.decor: return "已装修"
			d.decor = true
			decor.show()
			message = "已铺地毯、挂画，休息额外恢复心情"
		"买票","候车","乘车":
			if d.ticket != ["买票","候车","乘车"].find(action): return ["请先买票","请在座椅候车","请检票乘车"][d.ticket]
			d.ticket = (d.ticket+1)%3
			if action == "买票": message = "已购票，请到座椅候车"
			if action == "候车":
				hours = 0.25
				message = "列车到站，请检票"
			if action == "乘车":
				hours = 0.5
				arrive(east)
				message = "已到呼和浩特东站，旁边可购返程票"
		"返程":
			hours = 0.5
			arrive(rooms["火车站"])
		_: return "暂无服务"
	d.cash -= cost
	if cost>0 and id!="" and action!="存钱": Economy.income(d.shops.stores[id],cost)
	if hours > 0: daily.world.day_night.advance_time(hours)
	daily.sleeping = false
	return message+"　现金 ¥%d" % d.cash

func arrive(stop: Node3D) -> void:
	if player.flying: player.set_flying(false)
	player.velocity = Vector3.ZERO
	player.global_position = stop.to_global(Vector3(0,0.15,5 if stop == east else 6))
	player.look_to(stop.global_rotation.y,0)
	player.reset_physics_interpolation()
	daily.world.city.follow(player.global_position)

func escalator(up: bool) -> void:
	if player.flying: player.set_flying(false)
	player.locked = true
	var mall: Node3D = rooms["商场"]
	var low := mall.to_global(Vector3(3.4,0.08,3.1))
	var high := mall.to_global(Vector3(3.4,3.68,-2.7))
	player.global_position = low if up else high
	player.look_to(mall.global_rotation.y + (0.0 if up else PI),-0.15)
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(player,"global_position",high if up else low,3.5)
	await tween.finished
	player.locked = false
