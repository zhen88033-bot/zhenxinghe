extends Node
## 高频生活玩法直接在世界里做：1 吃便当、2 喝水；对准灶台、外卖柜、钓位和夜市摊按 E。
## 结算放在动作过半时（钓鱼在收竿时），按空格跳过也照常结算一次。
const Life := preload("res://脚本/生存.gd")
const FONT := preload("res://资源/字体.tres")
const FISH_PRICE := 25
const KEBAB := 15
# 外卖柜相对接单点往哪挪。接单点多半在路面上，柜子要立在路外：村里靠墙根、路口边，地铁站在进站口西侧。
const LOCKER_OFFSET := {
	"东院大门":Vector3(-3.2,0,.2), "十字路口":Vector3(3.2,0,7), "星华广场":Vector3(0,0,3),
	"万民会堂":Vector3(-3.6,0,-4), "望山路":Vector3(-3.6,0,-4), "附属医院":Vector3(-3.6,0,-4),
}

class Spot extends StaticBody3D:
	var kind := ""
	var title := ""
	var host: Node
	func prompt() -> String: return host.prompt(self)
	func use() -> void: host.use(self)

var panel: Control
var world: Travel
var life: Life
var showtime: Node
var city: Node  # 城市生活，手机初始化后才接上
var lockers := {}
var stoves: Array[Spot] = []
var fishing_spot: Spot
var stall_spots: Array[Spot] = []
var materials := {}
var home_daily:Node
const Trainer := preload("res://脚本/拳击陪练.gd")
var trainer: Trainer
var city_trainer: Trainer

func setup(daily: Control) -> void:
	panel = daily
	world = daily.world
	life = daily.life
	showtime = daily.showtime
	var root := world.get_parent()
	var yard := root.get_node("东院") as Node3D
	# 北房后厨的双锅灶、城里 13 层的电灶。盒子比原有碰撞稍大，准星先落在这里。
	_stove(yard,Vector3(7.91,.71,-12.84),Vector3(.95,1.1,1.86))
	_stove(world.house.get_node("家"),Vector3(11.275,.96,1.515),Vector3(.47,.3,.73))
	home_daily=preload("res://脚本/家庭日常.gd").new()
	add_child(home_daily)
	home_daily.setup(self)

## 地铁口建好以后才能摆外卖柜：在那之前查到的接单点是车站坐标，落在路口正中。
func place_lockers() -> void:
	var root := world.get_parent()
	var yard := root.get_node("东院") as Node3D
	for title in Life.STOPS:
		var pt: Vector2 = panel._point(title)
		var host: Node3D = world.city if title in Life.STOPS.slice(2) else yard if title == "东院大门" else root.get_node("村子")
		var at := Vector3(pt.x,0,pt.y)
		if host == world.city: at = Vector3(pt.x-panel.atlas._city.x,.08,pt.y-panel.atlas._city.y)
		else: at = host.to_local(at)
		lockers[title] = _locker(host,at+LOCKER_OFFSET[title],title)
		panel.atlas.places[title+"外卖柜"] = pt+Vector2(LOCKER_OFFSET[title].x,LOCKER_OFFSET[title].z)

	trainer = _trainer(yard,lockers["东院大门"].position + Vector3(-1.8,0,.16))

func _trainer(parent: Node3D, at: Vector3) -> Trainer:
	var partner := Trainer.new()
	partner.name = "拳击陪练"
	partner.position = at
	parent.add_child(partner)
	partner.setup(world.player)
	_label(partner,"拳击陪练",Vector3(0,2.03,0),.0026)
	return partner

## 手机里的城市生活建好以后，再把钓位和夜市摊放上去。
func attach_city(life_city: Node) -> void:
	city = life_city
	var camp: Vector3 = city.tent.position
	city_trainer = _trainer(world.city,camp+Vector3(-2.25,0,.3))
	panel.atlas.places["望山路夜市"] = panel.atlas._city+panel.atlas.flat(city.market.position)
	panel.atlas._minor["望山路夜市"] = true   # 先放站名，放大到能分辨两个点时再显示夜市
	var spot := _spot(world.city,"钓位","揽月河")
	spot.position = camp+Vector3(-4.2,0,0)
	spot.rotation.y = PI/2  # -Z 朝西，正对河面
	fishing_spot = spot
	_shape(spot,Vector3(0,.5,-.4),Vector3(1.4,1,1.6))
	_box(spot,Vector3(0,.06,-.6),Vector3(1.3,.12,2.2),"8a5a36")
	for x in [-.55,.55]:
		_box(spot,Vector3(x,.03,-1.55),Vector3(.12,.4,.12),"5b3b26")
	_box(spot,Vector3(.5,.55,.2),Vector3(.08,1,.08),"5b3b26")
	_box(spot,Vector3(.5,1.08,.2),Vector3(.5,.3,.04),"e8d6a8")
	_label(spot,"垂 钓",Vector3(.5,1.08,.23),.004)
	_box(spot,Vector3(-.4,.25,.25),Vector3(.45,.26,.32),"6f8c6a")
	# 营地边的河湾。市区的河面压在地面下，这里单独铺一片水，借用河面的材质。
	var pond := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(10,9)
	pond.mesh = plane
	var river := world.city.find_child("水",true,false)
	var surfaces: Array = river.find_children("*","MeshInstance3D",true,false) if river else []
	pond.material_override = surfaces[0].get_active_material(0) if surfaces else _material("3f7f9a")
	pond.position = Vector3(0,.025,-5.7)
	pond.visibility_range_end = 160
	spot.add_child(pond)
	var market: Node3D = city.market
	for i in 3:
		var stall := _spot(market,"夜市",["烤串","鲜鱼","奶茶"][i])
		stall.position = Vector3(-.9,0,i*3.4)
		stall.rotation.y = PI/2
		_shape(stall,Vector3(0,.6,0),Vector3(2.7,1.2,.5))
		if i == 1: _label(stall,"兼 收 鲜 鱼",Vector3(0,1.25,.3),.004)
		stall_spots.append(stall)
	_sync_market()

func _material(tint: String) -> StandardMaterial3D:
	if not materials.has(tint):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(tint)
		mat.roughness = .7
		materials[tint] = mat
	return materials[tint]

func _box(parent: Node3D, at: Vector3, extent: Vector3, tint: String) -> void:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = extent
	mesh.material = _material(tint)
	part.mesh = mesh
	part.position = at
	part.visibility_range_end = 120
	parent.add_child(part)

func _label(parent: Node3D, words: String, at: Vector3, px := .005) -> void:
	var label := Label3D.new()
	label.text = words
	label.font = FONT
	label.font_size = 64
	label.pixel_size = px
	label.outline_size = 6
	label.modulate = Color("2c2620")
	label.outline_modulate = Color("f8f0dc")
	label.visibility_range_end = 40
	parent.add_child(label)
	label.position = at

func _spot(parent: Node3D, kind: String, title: String) -> Spot:
	var spot := Spot.new()
	spot.name = kind+title
	spot.kind = kind
	spot.title = title
	spot.host = self
	parent.add_child(spot)
	return spot

func _shape(spot: Spot, at: Vector3, extent: Vector3) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = extent
	shape.position = at
	spot.add_child(shape)

func _stove(parent: Node3D, at: Vector3, extent: Vector3) -> void:
	var spot := _spot(parent,"灶台","灶台")
	_shape(spot,at,extent)
	stoves.append(spot)

# 外卖柜：青色柜体、橙色门格，正面朝 +Z。
func _locker(parent: Node3D, at: Vector3, title: String) -> Spot:
	var spot := _spot(parent,"外卖柜",title)
	spot.position = at
	_shape(spot,Vector3(0,.9,0),Vector3(1.3,1.8,.55))
	_box(spot,Vector3(0,.9,0),Vector3(1.3,1.8,.55),"1f6f73")
	for i in 6:
		_box(spot,Vector3(-.3+(i%2)*.6,.45+floori(i/2.0)*.45,.28),Vector3(.52,.38,.02),"f0a33c" if i%3 else "e9e2cf")
	_box(spot,Vector3(0,1.86,0),Vector3(1.42,.12,.65),"17393f")
	_label(spot,"星河外卖  ·  "+title,Vector3(0,1.74,.29),.0034)
	return spot

func _market_open()->bool:
	return city!=null and (world.day_night.hour>=18 or world.day_night.hour<4)

func _sync_market() -> void:
	if city:city.update_market()
	var layer:=1 if _market_open() else 0
	for stall in stall_spots:
		if stall.collision_layer != layer: stall.collision_layer = layer

func _physics_process(_dt: float) -> void:
	if city:_sync_market()

func _free() -> bool:
	var p := world.player
	return not p.locked and not p.riding and not p.flying and p.is_on_floor() and world.dream.state == Dream.AWAKE

# 地图上的订单编号决定下一单去哪儿，和原来面板接单一样。
func offer(stop: String) -> String:
	var index := Life.STOPS.find(stop)
	return Life.STOPS[1-index if index < 2 else 2+(index-2+1+life.data.orders%3)%4]

func prompt(spot: Spot) -> String:
	var d := life.data
	if not d.enabled: return "按 I 开启生存后使用"
	match spot.kind:
		"灶台":
			if d.needs[1] >= 100 and d.needs[2] >= 100: return "灶台  ·  吃饱喝足了"
			var dish := life.dish()
			if dish: return "做%s  ·  用买来的%s" % [dish[0],"、".join(dish[1])]
			return "做饭喝茶  ·  饱腹 +65  水分 +60"
		"外卖柜":
			if d.city.route: return "外卖柜  ·  出车中不能接单"
			if d.job == spot.title: return "送达外卖  +¥%d" % life.reward()
			if d.job: return "外卖柜  ·  订单送往%s" % d.job
			return "接外卖单  ·  送往%s" % offer(spot.title)
		"钓位":
			return "抛竿钓鱼  ·  鱼篓 %d 尾" % d.city.fish
		"夜市":
			match spot.title:
				"烤串": return "吃烤串  ¥%d  ·  饱腹 +48" % KEBAB
				"鲜鱼": return "卖鱼  ¥%d / 尾  ·  鱼篓 %d 尾" % [FISH_PRICE,d.city.fish] if d.city.fish else "鲜鱼摊  ·  钓到鱼再来卖"
				"奶茶": return "喝奶茶  ¥6  ·  水分 +40"
	return ""

func use(spot: Spot) -> void:
	var p := world.player
	var d := life.data
	if not _free(): return
	if spot.kind=="夜市" and not _market_open():
		p.notice.emit("夜市已收摊，请晚上再来。")
		return
	if not d.enabled:
		p.notice.emit("按 I 开启生存玩法后使用")
		return
	match spot.kind:
		"灶台":
			cook_here()
		"外卖柜":
			if d.city.route: p.notice.emit("正在出车，请先在手机结束本趟")
			elif d.job == spot.title: showtime.start("交付",_deliver.bind(spot.title))
			elif d.job:
				panel._route(d.job,true)
				p.notice.emit("这单送往%s，已重新导航　按 I 可放弃" % d.job)
			else: showtime.start("取件",_pick.bind(offer(spot.title)))
		"钓位":
			p.look_to(spot.global_rotation.y,p._pitch)
			showtime.start("钓鱼",_fish)
			p.notice.emit("抛竿了，等鱼漂下沉按 E 提竿")
		"夜市":
			match spot.title:
				"烤串":
					if d.cash < KEBAB: p.notice.emit("现金不足 ¥%d" % KEBAB)
					else: showtime.start("吃饭",_snack.bind(KEBAB,"烤串",1,48))
				"奶茶":
					if d.cash < 6: p.notice.emit("现金不足 ¥6")
					else: showtime.start("喝水",_snack.bind(6,"奶茶",2,40))
				"鲜鱼":
					if not d.city.fish:
						p.notice.emit("鱼篓是空的，去揽月河钓几尾再来")
						return
					var n: int = d.city.fish
					d.cash += FISH_PRICE*n
					d.city.fish = 0
					_ledger("夜市卖鱼    +¥%d" % (FISH_PRICE*n))
					p.notice.emit("卖出 %d 尾鱼，收入 ¥%d" % [n,FISH_PRICE*n])

## 站在灶台前开火。人生模式家里的灶台也走这里
func cook_here() -> void:
	if not _free(): return
	var n: Array = life.data.needs
	if n[1] >= 100 and n[2] >= 100: world.player.notice.emit("吃饱喝足了，过会儿再做饭")
	else: showtime.start("做饭",_cook)

func change_clothes() -> void:
	var p := world.player
	if showtime.action or p.locked or p.baby: return
	if p._avatar.duty:
		p.notice.emit("工作服要在下班后才能换下")
		return
	if not _free() or p.held or p.spare or p.full or p.shop_seated:
		p.notice.emit("先站稳，腾出双手再换衣服")
		return
	var inner := p.undress_more()
	var on: bool = not life.data.outerwear and not inner
	showtime.start("穿衣" if on else "脱衣",_dress.bind(on,inner))

func _dress(on: bool, inner: bool) -> String:
	world.player.set_outerwear(on,inner)
	if inner: return "已换成贴身衣物，再按 3 穿回日常服"
	return "穿好了外套" if on else "脱下外套，换成打底衫" + ("，可继续脱衣" if world.player.undress_more() else "")

## 快捷键：1 吃便当，2 喝水。
func quick(slot: int) -> void:
	var p := world.player
	var d := life.data
	if showtime.action != "" or p.locked: return
	if not d.enabled:
		p.notice.emit("按 I 开启生存玩法后才需要吃喝")
		return
	if not _free():
		p.notice.emit("请先下车、落地再吃喝")
		return
	if slot == 1:
		if d.food <= 0: p.notice.emit("没有便当了　去补给点、超市或手机钱包买")
		elif d.needs[1] >= 100: p.notice.emit("已经吃饱了")
		else: showtime.start("吃饭",_eat)
	else:
		if d.water <= 0: p.notice.emit("没有水了　去补给点、便利店或手机钱包买")
		elif d.needs[2] >= 100: p.notice.emit("现在不渴")
		else: showtime.start("喝水",_drink)

func _ledger(row: String) -> void:
	var rows: Array = life.data.city.ledger
	rows.push_front(row)
	if rows.size() > 5: rows.pop_back()

func _eat() -> String:
	life.data.food -= 1
	life.change(1,45)
	return "吃完一份便当　还剩 %d 份" % life.data.food

func _drink() -> String:
	life.data.water -= 1
	life.change(2,50)
	return "喝了一瓶水　还剩 %d 瓶" % life.data.water

func _cook() -> String:
	life.change(1,65)
	life.change(2,60)
	world.day_night.advance_time(.5)
	var dish := life.dish()
	if dish.is_empty(): return "热饭和茶水都备好了"
	# 菜市场买的菜：越新鲜越香，吃了心里舒坦，身子也好
	var fresh := life.take(dish[1])
	life.change(5,8+10*fresh)
	life.change(0,1+3*fresh)
	var words := "%s出锅了，%s" % [dish[0],"新鲜就是香" if fresh > .7 else "家常味道" if fresh > .4 else "菜有点蔫，凑合吃"]
	for k in Life.FRUIT:
		if not life.data.pantry.has(k): continue
		life.take([k])
		life.change(5,4)
		return words+"　饭后还切了一盘%s" % k
	return words

func _snack(price: int, what: String, need: int, amount: float) -> String:
	if life.data.cash < price: return "现金不足"
	life.data.cash -= price
	life.change(need,amount)
	life.change(5,18 if what == "烤串" else 10)
	_ledger("%s    -¥%d" % [what,price])
	return "%s  -¥%d" % [what,price]

func _pick(to: String) -> String:
	var d := life.data
	d.job = to
	d.bonus = 3.0
	panel._route(to,true)
	return "已接单，送往%s　到那里的外卖柜按 E 交付" % to

func _deliver(stop: String) -> String:
	var d := life.data
	if d.job != stop: return ""
	var pay := life.reward()
	var booked: bool = city and city.crews.has("外卖骑手") and city.crews["外卖骑手"].credit(pay)
	if not booked: d.cash += pay
	d.orders += 1
	life.change(5,10)
	d.job = ""
	d.bonus = 0.0
	if panel.atlas.destination.begins_with("配送 · "): panel.atlas.clear()
	if booked: return "送达%s，已记到班上，回去找领班结账" % stop
	return "送达%s，收入 ¥%d" % [stop,pay]

func _fish() -> String:
	var a: Dictionary = life.data.city
	world.day_night.advance_time(.3)
	match showtime.hooked:
		1:
			a.fish += 1
			life.change(5,12)
			return "钓到一尾鱼！鱼篓 %d 尾　夜市鲜鱼摊可以卖" % a.fish
		-1: return "鱼跑了，再试一次吧"
	return "收竿了"
