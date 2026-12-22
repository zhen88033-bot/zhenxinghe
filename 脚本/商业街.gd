extends Node3D
## 广场局部坐标。每间店以地面中心为原点，入口朝 +Z，随市区一起换原点。
## 广场西边一排：新华里（九间门脸，楼上住人，楼体由 工具/城区规划.gd 的 _square_side 烘焙）、独栋的商场、临新华大街的加油站和汽修店。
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
const PRICE := {"零食":6,"饮料":3,"洗漱包":5,"点菜":16,"买药":8,
	"加油":12,"补给":14,"修车":15,"喷漆":10,"改装":45,"开房":20,"购物":12,
	"美食街":18,"上网":3,"游戏":6,"存钱":10,"租房":30,"买房":300,"装修":40,"买票":8}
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
			room.position = Vector3(-91,0,30-i*11)
			i += 1
		room.rotation.y = PI if title in ["加油站","汽修店"] else PI/2
		rooms[title] = room
		builder.build(room,title,STORES[title],self,solo)
		daily.atlas.places[title] = daily.atlas.flat(room.to_global(Vector3(0,0,6)))
	builder.row(self,Vector3(-91,0,-14),101)
	builder.forecourt(rooms["加油站"])
	east = metro.gates["呼和浩特东站"]
	builder.counter(east,Vector3(2,0,3.5),"返程","385277",self)
	for car in daily.world.get_parent().find_children("*","DriveVehicle",true,false):
		if not car is SkyFalcon: cars.append(car)
	player.life.restored.connect(refresh)
	refresh()

func refresh() -> void:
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
	var d := player.life.data
	match action:
		"选便当": return "放入便当 ¥10"
		"选矿泉水": return "放入矿泉水 ¥2"
		"结账": return "结账 ¥%d" % (basket.x*10+basket.y*2)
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
	if action == "结账": cost = basket.x*10+basket.y*2
	if action == "返程": cost = 8
	if d.cash < cost: return "现金不足，还差 ¥%d" % (cost-d.cash)
	var hours := 0.0
	var message := action+"完成"
	match action:
		"零食","饮料","购物","补给":
			if action != "饮料" and d.food >= 9 or action in ["饮料","补给"] and d.water >= 9: return "背包已满"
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
			if not pushing: return "请先到入口推购物车"
			var food := action == "选便当"
			if (d.food+basket.x if food else d.water+basket.y) >= 9: return "背包容量不足"
			basket += Vector2i.RIGHT if food else Vector2i.DOWN
			goods.show()
			return "便当 ×%d　水 ×%d　合计 ¥%d" % [basket.x,basket.y,basket.x*10+basket.y*2]
		"结账":
			if basket == Vector2i.ZERO: return "购物车为空"
			if d.food+basket.x>9 or d.water+basket.y>9: return "背包容量不足"
			d.food += basket.x
			d.water += basket.y
			cancel_cart()
		"点菜":
			if d.meal: return "已点菜，请到餐桌用餐"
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
			if d.medicine >= 9: return "药盒已满"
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
