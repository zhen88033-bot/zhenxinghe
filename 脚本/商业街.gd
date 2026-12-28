extends Node3D
## 广场局部坐标。每间店以地面中心为原点，入口朝 +Z，随市区一起换原点。
## 按市区地块布置临街底商和新华商场，新华里保留车站与住宅，和广场隔一条小街（楼体由 脚本/街区.gd 挪到路西）。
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
	"商场":["963f68","购物"],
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
		if id=="m01": mall.open(opened)
		front.status.text = "营业中" if opened else "已打烊"
		front.status.modulate = Color("acffd7" if opened else "ffad93")
		if not opened and inside(id): exiting = id
		close_door(id,not opened and exiting!=id)
		shopping.shift(id,opened,floori(clock.hour))
		update_stock(id)

func unavailable(action: String) -> String:
	if action in ["买票","候车","乘车","返程"]: return ""
	if not services.has(action) or action in ["用餐","淋浴","睡觉","服药","医院导航"]: return ""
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
var shopping := preload("res://脚本/店内购物.gd").new()
var vehicle_service:Node3D
var decor: Node3D
var mall: Node3D            # 星华商场.gd
var goods: Node3D
var builder := Rooms.new()
var sites := preload("res://脚本/店铺选址.gd").new()

func setup(panel,metro) -> void:
	name = "星华商业街"
	daily = panel
	player = panel.world.player
	clock = daily.world.day_night
	for id in Economy.SHOPS:
		var title: String = Economy.SHOPS[id].title
		ids[title] = id
		for action in STORES[title].slice(1): services[action] = id
	services["美食街"] = ids["商场"]
	var city := daily.world.city
	transform = city.get_node("地标/星华广场").transform.translated_local(Vector3.UP * 0.16)
	sites.place(city,self)
	for title in STORES:
		var room := StaticBody3D.new()
		room.name = title
		add_child(room)
		var solo: bool = title=="加油站"
		if sites.locations.has(title):
			room.transform=sites.locations[title]
		elif solo:
			room.position = Vector3(-110,0,-84)
			room.rotation.y = PI
		elif title in ["火车站","小区住宅"]:
			room.position = Vector3(-120,0,-58 if title=="火车站" else -47)
			room.rotation.y = PI/2
		else:
			push_error("未找到门店 "+title)
			return
		rooms[title] = room
		builder.build(room,title,STORES[title],self,solo)
		if ids.has(title): fronts[ids[title]] = builder.storefront(room,Economy.schedule(catalog(title)))
		var entrance: Vector3 = sites.entries.get(title,room.transform*Vector3(0,0,6))
		daily.atlas.places[title] = daily.atlas.flat(to_global(entrance))
	for u in city.units:
		if u.has_method("storefront"): u.storefront(self)
	preload("res://脚本/银行车辆观察.gd").install(self)
	builder.row(self,Vector3(-120,0,-14),101)
	builder.forecourt(rooms["加油站"])
	east = metro.gates["枕川东站"]
	city.get_node("星华广场实景").link(daily.world,metro,self)
	city.park.link(daily.world)
	city.station.link(daily.world,daily.atlas)
	city.firehouse.link(daily.world,daily.atlas)
	builder.counter(east,Vector3(2,0,3.5),"返程","385277",self)
	for car in daily.world.get_parent().find_children("*","DriveVehicle",true,false):
		if not car is SkyFalcon: cars.append(car)
	add_child(shopping)
	shopping.setup(self)
	vehicle_service=preload("res://脚本/车辆保养现场.gd").new()
	add_child(vehicle_service)
	vehicle_service.setup(self)
	preload("res://脚本/居民服务岗位.gd").new().install_garage(self)
	player.life.restored.connect(refresh)
	refresh()

func refresh() -> void:
	last_tick = -9999999
	shopping.reset()
	if is_instance_valid(vehicle_service):vehicle_service.cancel()
	mall.reset()
	var d := player.life.data
	decor.visible = d.decor
	for car in cars:
		car.apply_paint(d.fleet.get(car.model,{}).get("blue",false))

func cancel_cart() -> void:
	pushing = false
	goods.hide()
	cart.position = Vector3(-3.5,0,2.5)
	cart.rotation.y = 0
	set_physics_process(false)

func _physics_process(_dt: float) -> void:
	var room: Node3D = rooms["超市"]
	var pos := room.to_local(player.global_position)
	if absf(pos.x)>5.5 or pos.z>5.5 or pos.z< -5 or absf(pos.y)>1 or player.locked:
		cancel_cart()
		shopping.draw_order()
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
		if player.life.data.shops.stores[services[action]].stock[action]==0: return "已售罄 · "+("补货在路上" if player.life.data.shops.stores[services[action]].has("way") else "等物流园送货")
	var d := player.life.data
	match action:
		"上网": return "上机 30 分钟 · ¥3"
		"游戏": return "上机 60 分钟 · ¥6"
		"服药": return "服药 ×%d" % d.medicine
		"买票": return "导航到枕川站售票厅"
		"候车","乘车": return "导航到实际铁路车站"
		"返程": return "导航到枕川东站售票厅"
		"租房": return "短租一晚 ¥30"
		"取钱": return "取款 ¥%d" % mini(10,d.bank)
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

## take_away：餐端走自己找桌子吃，见 星华商场.gd；地下街的柜台没有座，站着吃完
func transact(action: String,take_away := false) -> String:
	sync()
	var reason := unavailable(action)
	if reason!="": return reason
	var life := player.life
	var d := life.data
	# 老街巷的铁路代办点只做实体站引路，不收费、不改位置。
	if action in ["买票","候车","乘车","返程"]:
		var destination := "枕川东站" if action=="返程" else "枕川站"
		var rail := daily.world.city.get_node_or_null("铁路系统")
		if rail: rail.navigate(destination)
		return "已导航到 "+destination+"，请在实际车站购票乘车"
	if action == "医院导航":
		daily.atlas.navigate(daily.atlas.places["附属医院"],"附属医院")
		return "已导航至附属医院门诊"
	if not d.enabled: return "按 I 开启生存玩法后使用服务"
	var id: String = services.get(action,"")
	if id!="" and id!="m01" and action not in ["睡觉","淋浴","服药"] and not shopping.present(id): return "店员不在岗"
	if action in ["零食","饮料","洗漱包","买药","选便当","选矿泉水","结账","推车","点菜","用餐"]: return "请在店内实物处操作"
	if action in ["上网","游戏"] and shopping.seat!=("机位-1" if action=="上网" else "机位1"): return "请在对应机位坐下"
	var cost: int = PRICE.get(action,0)
	if d.cash < cost: return "现金不足，还差 ¥%d" % (cost-d.cash)
	if action in ["购物","美食街"]:
		if action=="购物" and d.food>=9: return "背包已满"
		reason = Economy.purchase(d.shops,id,clock.date,floori(clock.hour),{action:1},d)
		if reason!="": return reason
		cost=0
		update_stock(id)
	var hours := 0.0
	var message := action+"完成"
	match action:
		"购物","补给":
			if action=="补给" and (d.food>=9 or d.water>=9): return "背包已满"
			d.food += 1
			if action=="补给": d.water += 1
			message = "已装入背包，按 I 食用"
		"淋浴":
			if not d.room: return "请先在前台开房"
			life.change(4,80)
			hours = 0.25
		"美食街":
			if take_away: message = "餐端好了，找张桌子坐下吃"
			else:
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
		"加油","修车","喷漆","改装":
			var actual:DriveVehicle=vehicle_service.take_permit(action) if is_instance_valid(vehicle_service) else null
			if actual==null:return "请把自驾车辆停到实际车位，再按住实体操作台办理"
			var car := life.vehicle(actual.model)
			car.fuel=actual.fuel;car.condition=actual.condition
			match action:
				"加油","修车":
					var field := "fuel" if action == "加油" else "condition"
					if car[field]>=100: return "车辆状态已满"
					car[field] = 100.0
				"喷漆":
					car.blue = not car.blue
					actual.apply_paint(car.blue)
				"改装":
					if car.tuned: return "已改装"
					car.tuned = true
					message = "加速性能提升 20%"
			vehicle_service.sync_vehicle(actual,car)
			message = actual.model+" · "+message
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
			if player.locked: return "已经在使用电脑"
			shopping.start_pc(action == "游戏")
			message = "上机 %d 分钟" % (30 if action == "上网" else 60)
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

		_: return "暂无服务"
	d.cash -= cost
	match action:
		"上网", "游戏": Foley.play(player, Foley.KEYS)
		"淋浴": Foley.play(player, Foley.WATER)
		"加油": Foley.play(player, Foley.PUMP)
		"喷漆": Foley.play(player, Foley.SPRAY)
		"修车", "改装": Foley.play(player, Foley.WRENCH)
		"补给", "购物": Foley.play(player, Foley.BAG)
		"存钱", "取钱":
			if cost != 0: Foley.play(player, Foley.COIN)
		"买票", "开房": Foley.play(player, Foley.PAPER)
		"服药": Foley.play(player, Foley.SIP)
		"美食街": Foley.play(player, Foley.PLATE)
	if cost>0 and id!="" and action!="存钱": Economy.income(d.shops.stores[id],cost)
	if hours > 0: daily.world.day_night.advance_time(hours)
	daily.sleeping = false
	return message+"　现金 ¥"+preload("res://脚本/生存.gd").yuan(d.cash)

func arrive(stop: Node3D) -> void:
	if player.flying: player.set_flying(false)
	player.velocity = Vector3.ZERO
	player.global_position = stop.to_global(Vector3(0,0.15,5 if stop == east else 6))
	player.look_to(stop.global_rotation.y,0)
	player.reset_physics_interpolation()
	daily.world.city.follow(player.global_position)
