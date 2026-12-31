extends Node3D
## 全城的物流：谁下了单、哪辆车在路上、货卸到哪儿。节点每步跟着原点平移，里头用村庄坐标（Travel.where() 那套）。
##   店铺补货：5 点、14 点店里下单（店铺经营.gd 的 way），货车从物流园开出来，先到驿站，再到便利店和药房，司机推着小车送进门才上架。
##   商场、超市、饭店门口没有车道，货在驿站换无人配送车，穿过广场送过去。
##   快递：手机「网购」下单，随下一趟车到驿站，凭取件码自己去架上找，扫码出库，抱回家或者当场拆。
##   外卖：手机「点外卖」，骑手从那家店骑过来，停在路边走到你跟前，对准他按 E 接过来。
##   打工：物流园分拣、领送货单自己开车给店铺送货，驿站领派件送到附近的店。
## 没人看见（离城、睡觉、快进）时不真的开车，到点算送到，账在 店铺经营.gd 和 物流账.gd。
const Book := preload("res://脚本/物流账.gd")
const E := preload("res://脚本/店铺经营.gd")
const Plants := preload("res://脚本/厂子表.gd")
const Carry := preload("res://脚本/搬货.gd")
const Truck := preload("res://脚本/货运车.gd")
const Finder := preload("res://脚本/探路.gd")
const Depot := preload("res://脚本/物流园.gd")
const Post := preload("res://脚本/快递站.gd")
const STREET := ["x01","x04"]          ## 货车直接送的
const PLAZA := ["x02","x03","m01"]     ## 无人配送车送的
const PER := 2                         ## 自己送货时一家店几箱
const HAUL := 32                       ## 送完一家店多少钱
const WAIT := 90.0                     ## 骑手等你多久

var world: Travel
var player: Player
var hud
var street: Node3D
var supply: Node3D
var driver_business: Node3D
const DriverBook := preload("res://脚本/司机经营账.gd")
const DriverProgress := preload("res://脚本/代表职业账.gd")
var depot: Node3D
var post: Node3D
var crew                       ## 街头急事.gd，借它的人和走路
var carry := Carry.new()
var truck := Truck.new()
var scooter := Truck.new()
var run := {}                  ## 货车这一趟：{stage, t, ids, driver, cart, stops}
var bot := {}                  ## 无人配送车：{stage, t, ids, path, at}
var robot: Node3D
var meal := {}                 ## 点的外卖：{title, stage, t, w}
var crews := {}
var job := {}                  ## 领的送货单：{left: {店: 几箱没送到}, pallet, aboard: []}
var errand := {}               ## 领的派件：{to, pay}
var receiver: Node3D
var receiver_for := ""
var receiver_ready := false
var receiver_walk := 0.0
var _wait := 3.0
var _told := -1
var _cartons: Array[Node3D] = []
var _doors := {}               ## 店 -> 门口的卸货点
var _last := -1
var auto := true               ## 测试里可以关掉，免得车自己开出来
var book: Dictionary:
	get: return Book.of(player.life.data)

## 只看不记：还没有账就是空的，不往存档里写
var parcels: Array:
	get: return player.life.data.logistics.get("parcels",[])

func setup(travel: Travel, ui, shops: Node3D) -> void:
	world = travel
	player = travel.player
	hud = ui
	street = shops
	crew = ui.emergency
	name = "物流"
	process_physics_priority = 21
	world.add_child(self)
	carry.setup(player)
	add_child(carry)
	for t in [truck,scooter]:
		add_child(t)
		t.prepare(world,hud)
	depot = world.city.depot
	post = world.city.post
	for n in [depot,post]:
		n.player = player
		n.system = self
	_robot()
	for id in STREET+PLAZA:
		_doors[id] = Carry.handle(street,door(id)-Vector3.UP*0.1,Vector3(2.0,1.6,1.4),_door_words.bind(id),_unload.bind(id))
	Carry.handle(depot,Depot.PALLET,Vector3(1.5,1.5,1.5),_pallet_words,_from_pallet)
	for q in ERRANDS: Carry.handle(street,_errand_at(q),Vector3(1.8,1.8,1.2),_errand_words.bind(q),_errand_done.bind(q))
	player.life.restored.connect(reset)
	supply = preload("res://脚本/供货调度.gd").new()
	supply.setup(self)
	driver_business=preload("res://脚本/司机经营.gd").new()
	driver_business.setup(self)
	supply.driver_business=driver_business
	# 独立总览牌合入后出现；货物的装卸及签收不依赖它。
	if ResourceLoader.exists("res://脚本/供货链看板.gd"):
		var board = load("res://脚本/供货链看板.gd").new()
		board.setup(depot,world,Vector3(24.5,0.14,-4.8),0.0)
	refresh()

func say(words: String, sec := 4.5) -> void: hud.say(words,sec)
func tick() -> int: return world.day_night.date*24+floori(world.day_night.hour)
func here() -> Vector3: return world.where()
func flat(p: Vector3) -> Vector2: return Vector2(p.x,p.z)
## 场景里的位置 -> 村庄坐标
func at_(n: Node3D, p := Vector3.ZERO) -> Vector3: return world.city.to_local(n.to_global(p))+world._city_at
func door(id: String) -> Vector3: return street.sites.entries[E.SHOPS[id].title]
func shop(id: String) -> Dictionary: return player.life.data.shops.stores[id]
func title(id: String) -> String: return E.SHOPS[id].title

## 读档、换一生：路上的车和手里的东西都收走，账上的货照旧在路上
func reset() -> void:
	_clear_receiver()
	if depot: depot.review.cancel_player()
	carry.clear()
	_end_run()
	_end_bot()
	_end_meal()
	job = {}
	errand = {}
	_clear_pallet()
	_told = -1
	for q in parcels: if q.state=="取走": q.state = "到站"   # 抱着没拆就存了档的，替你收回架上
	if player.life.data.shops:
		for id in player.life.data.shops.stores: player.life.data.shops.stores[id].erase("mine")
	refresh()

func refresh() -> void: post.refresh()

## 能不能在这儿干活
func may_work() -> String:
	if player.baby or hud.life_story and hud.life_story.active() and hud.life_story.years()<16: return "年满 16 岁才能在这儿干活"
	if not player.life.data.enabled: return "按 I 开启生存玩法"
	return ""

func earn(amount: int, words: String) -> bool:
	var job_name := "分拣员" if words=="分拣" else "快递员" if words=="派件" else "货车司机"
	if crews.has(job_name) and crews[job_name].credit(amount): return true
	player.life.data.cash += amount
	player.life.change(5,2)
	var rows: Array = player.life.data.city.ledger
	rows.push_front("%s    +¥%d" % [words,amount])
	if rows.size()>5: rows.pop_back()
	return false

func sorted(n: int) -> void:
	book.sorted += 1
	var booked := earn(Depot.PAY,"分拣")
	player.life.change(3,-0.6)
	if not booked and n%5==1: say("放对了 +¥%d　今天分了 %d 件" % [Depot.PAY,n],2.5)

# ───────── 货车 ─────────
func _wanted() -> Array:
	var r := []
	if player.life.data.shops.is_empty(): return r
	for id in STREET+PLAZA:
		var s := shop(id)
		if s.has("way") and not s.has("mine"): r.append(id)
	return r

func _waiting() -> bool: return parcels.any(func(q): return q.state=="路上")

func _yard(points: Array) -> Array: return points.map(func(p): return at_(depot,p))

## 发一趟车。发不出去返回假
func depart() -> bool:
	if run: return false
	var ids := _wanted()
	var gate := flat(at_(depot,Vector3(0,0,3)))
	if not truck.dispatch("货车",gate,flat(at_(post,Vector3(0,0,4))),_yard(Depot.OUT)): return false
	run = {stage="去驿站",t=0.0,ids=ids,driver=null,cart=null,left=[]}
	depot.parked.hide()
	depot.parked.get_child(1).disabled = true
	return true

func _end_run() -> void:
	if run:
		if run.driver: run.driver.actor.queue_free()
		if run.cart: run.cart.queue_free()
	run = {}
	truck._drop()
	if depot and depot.parked:
		depot.parked.show()
		depot.parked.get_child(1).disabled = false

## 这段路最多开多久：绕路、等红灯都算进去
func _patience() -> float: return 150+truck._routes["去"].total/3.0

func _stage(s: String) -> void:
	run.stage = s
	run.t = 0.0
	if run.driver: run.driver.stuck = 0.0

## 司机下车，从车尾推出一车货
func _get_out() -> void:
	truck.crewed(false)
	if run.driver==null:
		run.driver = crew._person("货员",truck.ride.transform*Vector3(1.6,0.1,1.2),func() -> String: return "和送货的司机聊聊",func() -> void:
			say("司机：%s的货，赶早不赶晚。你要是想跑车，去物流园调度室问问" % ("、".join(run.ids.map(title)) if run.get("ids",[]) else "驿站"),5))
		run.cart = _cart()
		add_child(run.cart)
	run.driver.at = truck.ride.transform*Vector3(1.6,0.1,1.2)
	run.driver.yaw = truck.ride.rotation.y
	run.driver.actor.show()
	run.driver.spot.collision_layer = 2
	run.cart.show()

func _cart() -> Node3D:
	var s := Shaper.quick(81)
	s.box(-0.32,0.12,-0.95,0.32,0.17,0.0,Shaper.METAL,Color("2d5c96"))
	for x: float in [-0.28,0.28]:
		s.tube(Vector3(x,0.15,0.0),Vector3(x,1.02,0.12),0.017,0.017,6,Shaper.METAL,Color("a3a9ad"))
		for z: float in [-0.8,-0.12]: s.tube(Vector3(x-0.03,0.07,z),Vector3(x+0.03,0.07,z),0.07,0.07,10,Shaper.PLAIN,Color("1b1c1f"),true)
	s.tube(Vector3(-0.28,1.02,0.12),Vector3(0.28,1.02,0.12),0.018,0.018,6,Shaper.PLAIN,Color("1b1c1f"))
	var m := s.build("手推车")
	for k in 4:
		var c := Carry.carton()
		m.add_child(c)
		c.position = Vector3(0,0.17+0.32*(k/2),-0.72+0.38*(k%2))
		c.rotation.y = PI/2
	return m

func _push_to(to: Vector3, dt: float) -> bool:
	var w = run.driver
	var done: bool = crew._walk(w,to,1.9 if run.cart.visible else 2.4,dt,0.6)
	crew._show(w)
	for i in 2: if run.cart.visible: w.actor.reach(i,Vector3((i*2-1)*0.26,1.0,-0.42))
	run.cart.transform = Transform3D(Basis(Vector3.UP,w.yaw),w.at+Basis(Vector3.UP,w.yaw)*Vector3(0,0,-0.56))
	return done or run.t>75

func _tick_run(dt: float) -> void:
	run.t += dt
	match run.stage:
		"去驿站","去店里":
			if truck.arrived:
				_get_out()
				run.left = ["驿站"] if run.stage=="去驿站" else run.ids.filter(func(id): return id in STREET)
				_stage("送进门")
			elif run.t>_patience():   # 堵死在路上了，不叫店里白等
				if run.stage=="去驿站": arrive()
				for id in run.ids: deliver(id)
				_end_run()
		"送进门":
			var to: Vector3 = at_(post,Vector3(0,0.2,1.0)) if run.left[0]=="驿站" else at_(street,door(run.left[0]))
			if not _push_to(to,dt): return
			var id: String = run.left.pop_front()
			if id=="驿站":
				arrive()
				_start_bot(run.ids.filter(func(i): return i in PLAZA))
			else: deliver(id)
			_stage("送进门" if run.left else "回车上")
		"回车上":
			run.cart.visible = run.t<0.2
			if not _push_to(truck.ride.transform*Vector3(-1.6,0,-1.4),dt): return
			run.driver.actor.hide()
			run.driver.spot.collision_layer = 0
			run.cart.hide()
			truck.crewed(true)
			var next: Array = run.ids.filter(func(id): return id in STREET and shop(id).has("way"))
			if next and truck.onward(flat(at_(street,door(next[0]))),false): _stage("去店里")
			else:
				for id in next: deliver(id)
				if truck.home(flat(at_(depot,Vector3(0,0,3))),_yard(Depot.IN)): _stage("回园区")
				else: _end_run()
		"回园区":
			if truck.arrived and run.t>1 or run.t>_patience(): _end_run()

## 一家店的货送到了
func deliver(id: String) -> void:
	if player.life.data.shops.is_empty() or not shop(id).has("way"): return
	var had := {}
	for item in E.SHOPS[id].goods: had[item] = E.count(E.made(shop(id),item))
	var n := E.receive(player.life.data.shops,id)
	var from: Array = E.SHOPS[id].goods.keys().filter(func(i): return E.count(E.made(shop(id),i))>had[i]).map(func(i): return "%s %d 件"%[Plants.brand(i)[0],E.count(E.made(shop(id),i))-had[i]])
	street.update_stock(id)
	if street.shopping.staff.has(id): for item in E.SHOPS[id].goods: street.shopping.stock(item,id)
	if crew.far(at_(street,door(id)),here())<45: say("%s到货了，%d 件上架%s" % [title(id),n,"，里头有"+"、".join(from) if from else ""],5 if from else 3)

## 货车到了驿站：路上的快递都算到站
func arrive() -> void:
	var fresh := []
	for q in book.parcels:
		if q.state!="路上": continue
		q.state = "到站"
		fresh.append(q.code)
	refresh()
	if fresh:
		say("短信：你的快递到枕星驿站了，取件码 %s" % "、".join(fresh),7)
		hud.phone.receive("枕星驿站","您的快递到站了，取件码 %s。请凭码到架上自取，出门记得扫码。" % "、".join(fresh))

# ───────── 无人配送车 ─────────
func _robot() -> void:
	var s := Shaper.quick(82)
	s.box(-0.42,0.22,-0.75,0.42,0.42,0.75,Shaper.GLOSS,Color("2b3346"))
	s.box(-0.44,0.42,-0.72,0.44,1.18,0.72,Shaper.GLOSS,Color("f0efe8"))
	s.box(-0.445,0.62,-0.725,0.445,0.72,0.725,Shaper.GLOSS,Color("e07b2a"))
	s.box(-0.3,0.8,-0.735,0.3,1.08,-0.72,Shaper.PLAIN,Color("14181d"))
	for x: float in [-0.15,0.15]: s.ell(Vector3(x,0.95,-0.74),Vector3(0.05,0.07,0.01),12,8,Shaper.GLOW,Color("8fe6ff"))
	for x: float in [-0.43,0.43]:
		s.box(x-0.018,0.76,-0.6,x+0.018,1.12,0.6,Shaper.PAINT,Color("d3d6d6"))
		for z: float in [-0.48,0.48]: s.tube(Vector3(x*0.86,0.19,z),Vector3(x*1.1,0.19,z),0.19,0.19,16,Shaper.PLAIN,Color("1b1c1f"),true)
	s.lathe(Vector3(0,1.18,-0.4),[[0.09,0],[0.09,0.09],[0.0,0.12]],14,Shaper.PLAIN,Color("22262c"))
	s.tube(Vector3(0.34,1.18,0.6),Vector3(0.34,1.85,0.6),0.012,0.012,5,Shaper.PLAIN,Color("22262c"))
	s.box(0.1,1.68,0.595,0.33,1.84,0.605,Shaper.CLOTH,Color("e07b2a"))
	# 分舱门、电子锁、环形雷达和前后防撞胶条
	var rubber := Color("253244")
	var alloy := Color("aabccb")
	for d: float in [-1,1]:
		var x := d*0.452
		for i in 3:
			var z := (i-1)*0.397
			s.box(x-0.009,0.775,z-0.187,x+0.009,1.112,z+0.187,Shaper.GLOSS,Color("f2f4ef"))
			s.box(x-0.014,1.004,z+0.045,x+0.014,1.061,z+0.154,Shaper.PLAIN,rubber)
			s.box(x-0.016,1.018,z+0.069,x+0.016,1.045,z+0.13,Shaper.GLOSS,Color("3cd7bd"))
		for z: float in [-0.48,0.48]:
			var p := Vector3(d*0.473,0.19,z)
			s.tube(p,p+Vector3.RIGHT*d*0.018,0.125,0.114,18,Shaper.METAL,alloy,true)
			s.tube(p,p+Vector3.RIGHT*d*0.03,0.07,0.063,12,Shaper.PAINT,rubber,true)
		s.path([Vector3(-.426,.37,d*.63),Vector3(-.416,.37,d*.745),Vector3(-.32,.37,d*.769),Vector3(.32,.37,d*.769),Vector3(.416,.37,d*.745),Vector3(.426,.37,d*.63)],.043,8,Shaper.PLAIN,rubber)
		var light := Vector3(d*.34,.512,-.734)
		s.ell(light,Vector3(.065,.024,.021),10,5,Shaper.GLOSS,Color("bdf7ff"))
	s.lathe(Vector3(0,1.18,-.4),[[.092,.046],[.092,.067],[.09,.07]],16,Shaper.GLOSS,Color("59d8fb"))
	robot = StaticBody3D.new()
	robot.name = "无人配送车"
	# 此时远行可能还没初始化市区原点，直接按驿站在场景里的位置停放。
	robot.transform = Transform3D(Basis(Vector3.UP,post.rotation.y),post.to_global(Post.ROBOT)+world.origin())
	# 隐藏模型不会停用物理体。让车身和继承处理模式的 E 键交互体一同退出物理世界。
	robot.visibility_changed.connect(_sync_robot_physics)
	robot.collision_layer = DriveVehicle.CROWD_MASK
	robot.add_child(s.build("车身"))
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.9,1.1,1.5)
	cs.shape = box
	cs.position.y = 0.72
	robot.add_child(cs)
	add_child(robot)
	_sync_robot_physics()
	Carry.handle(robot,Vector3(0,0.2,0),Vector3(1.0,1.2,1.6),func() -> String: return "看看它要去哪儿",func() -> void:
		say("屏幕：正在送往%s，请勿遮挡" % "、".join(bot.ids.map(title)) if bot.get("ids",[]) else "屏幕：待命中 ^_^",3.5))

func _sync_robot_physics() -> void:
	robot.process_mode = Node.PROCESS_MODE_INHERIT if robot.is_visible_in_tree() else Node.PROCESS_MODE_DISABLED

func _start_bot(ids: Array) -> void:
	if ids.is_empty() or bot: return
	var from := at_(post,Post.ROBOT)
	bot = {ids=ids,stage="找路",t=0.0,at=from,yaw=robot.rotation.y,path=[],finder=Finder.new(world.city,player),wait=0.0}
	_plan(at_(street,door(ids[0])))

func _plan(to: Vector3) -> void:
	bot.to = to
	bot.finder.start(bot.at-world._city_at,to-world._city_at)
	bot.stage = "找路"
	bot.t = 0.0

func _end_bot() -> void:
	bot = {}

func _tick_bot(dt: float) -> void:
	if bot.is_empty():
		robot.transform = Transform3D(Basis(Vector3.UP,post.rotation.y),at_(post,Post.ROBOT))
		return
	bot.t += dt
	if bot.stage=="找路":
		if bot.finder.work(3.0):
			bot.path = Array(bot.finder.path).map(func(p): return p+world._city_at)
			bot.stage = "走"
		return
	var ahead: Vector3 = Basis(Vector3.UP,bot.yaw).inverse()*(here()-bot.at)
	if absf(ahead.x)<0.9 and ahead.z<0.2 and ahead.z>-2.0 and absf(ahead.y)<2.5:   # 有人挡着就停下
		if bot.wait<=0: say("无人配送车：您好，请让一让",2)
		bot.wait = 3.0
		return
	bot.wait = maxf(0,bot.wait-dt)
	if bot.path:
		var d := Vector3(bot.path[0].x-bot.at.x,0,bot.path[0].z-bot.at.z)
		if d.length()<0.3: bot.path.pop_front()
		else:
			var want := atan2(-d.x,-d.z)
			bot.yaw = rotate_toward(bot.yaw,want,dt*2.4)
			if absf(angle_difference(bot.yaw,want))<0.5: bot.at += d.normalized()*minf(d.length(),2.3*dt)
			var y: float = crew._floor(bot.at)
			if not is_nan(y): bot.at.y = lerpf(bot.at.y,y,1-exp(-dt*12))
		robot.transform = Transform3D(Basis(Vector3.UP,bot.yaw),bot.at)
		if bot.t<200: return
	if bot.ids:
		deliver(bot.ids.pop_front())
		_plan(at_(street,door(bot.ids[0])) if bot.ids else at_(post,Post.ROBOT))
	else: _end_bot()

# ───────── 外卖 ─────────
## 点外卖。返回要说的话；下成了 meal 就不是空的
func order(name_: String) -> String:
	if meal: return "上一单还没送到"
	if player.baby or not world.in_city: return "只送城里"
	var row: Array = Book.MEALS[name_]
	var d := player.life.data
	if d.food>=9: return "背包里吃的满了"
	if d.cash<row[2]+Book.FEE: return "余额不足，还差 ¥%d" % (row[2]+Book.FEE-d.cash)
	street.sync()
	var why := E.purchase(d.shops,row[1],world.day_night.date,floori(world.day_night.hour),{row[0]:1},d)
	if why: return why
	street.update_stock(row[1])
	if not scooter.dispatch("骑手",flat(at_(street,door(row[1]))),flat(here())):
		d.cash += row[2]
		shop(row[1]).stock[row[0]] += 1
		E.income(shop(row[1]),-row[2])
		return "你这儿骑手到不了，走到大马路边再点"
	d.cash -= Book.FEE
	d.city.ledger.push_front("外卖%s    -¥%d" % [name_,row[2]+Book.FEE])
	if d.city.ledger.size()>5: d.city.ledger.pop_back()
	meal = {title=name_,stage="路上",t=0.0,w=null,gain=row[3]}
	return "%s接单了，骑手离你 %d 米" % [title(row[1]),scooter.left()]

func _end_meal() -> void:
	if meal and meal.w: meal.w.actor.queue_free()
	meal = {}
	scooter._drop()

func _hand_over() -> void:
	if not meal or meal.stage!="送来": return
	var d := player.life.data
	for k in meal.gain: d[k] = mini(9,d[k]+meal.gain[k])
	player.life.change(5,6)
	say("骑手：您的%s，趁热吃！　便当 +1，按 1 就能吃" % meal.title,5)
	Foley.play(player,Foley.BAG,-11.0)
	meal.stage = "回去"
	meal.t = 0.0
	meal.w.stuck = 0.0

func _tick_meal(dt: float) -> void:
	meal.t += dt
	match meal.stage:
		"路上":
			if scooter.arrived:
				scooter.crewed(false)
				var ride: Node3D = scooter.ride
				meal.w = crew._person("骑手",ride.transform*Vector3(0.8,0.1,0),func() -> String: return "接过%s" % meal.title if meal.get("stage","")=="送来" else "",_hand_over)
				meal.w.yaw = ride.rotation.y
				meal.bag = Carry.carton("外卖",Color("c8641e"))
				meal.w.actor.add_child(meal.bag)
				meal.bag.scale = Vector3.ONE*0.75
				meal.stage = "送来"
				meal.t = 0.0
				say("骑手到了，正往你这边走",3)
			elif meal.t>240: _lost()
		"送来":
			var w = meal.w
			var me := here()
			# 人在楼上、屋里、车里，就在车边等
			var reach: bool = not player.riding and not player.flying and absf(me.y-w.at.y)<1.6 and not world.indoors(player.global_position)
			var to: Vector3 = me if reach else scooter.ride.transform*Vector3(1.2,0,0)
			if crew.far(w.at,to)>(1.5 if reach else 0.4): crew._walk(w,to,2.9,dt)
			else: crew._face(w,me,dt)
			crew._show(w)
			meal.bag.position = Vector3(0,1.0,-0.4)
			for i in 2: w.actor.reach(i,Vector3((i*2-1)*0.18,1.08,-0.38))
			w.spot.collision_layer = 2
			if not reach and not meal.has("rang") and meal.t>4:
				meal.rang = true
				say("骑手来电：我到楼下路边了，您下来拿一下",5)
				hud.phone.receive("外卖骑手","您好，%s到了，我在楼下路边，您下来拿一下。" % meal.title)
			if meal.t>WAIT: _lost()
		"回去":
			var w = meal.w
			meal.bag.hide()
			w.spot.collision_layer = 0
			var there: bool = crew._walk(w,scooter.ride.transform*Vector3(0.7,0,0),2.9,dt,0.5)
			crew._show(w)
			if not there and meal.t<40: return
			w.actor.hide()
			scooter.crewed(true)
			meal.stage = "走了"
			meal.t = 0.0
			if not scooter.onward(flat(at_(post,Vector3(0,0,4))),false): _end_meal()
		"走了":
			if scooter.arrived or meal.t>90 or crew.far(scooter.ride.position,here())>180: _end_meal()

# 等不到人，或者半路上堵死了：东西退回背包，不让人白花钱
func _lost() -> void:
	var d := player.life.data
	for k in meal.gain: d[k] = mini(9,d[k]+meal.gain[k])
	say("骑手：没找着您，外卖托同事捎给您了。下回点了别走远",5)
	hud.phone.receive("外卖骑手","没找着您，%s托同事捎给您了。下回点了别走远。" % meal.title)
	_end_meal()

# ───────── 快递 ─────────
func buy(item: String) -> String:
	var d := player.life.data
	if book.parcels.size()>=Book.MOST: return "快递太多了，先去驿站取几件"
	var price: int = Book.GOODS[item][0]
	if d.cash<price: return "余额不足，还差 ¥%d" % (price-d.cash)
	d.cash -= price
	d.city.ledger.push_front("网购%s    -¥%d" % [item,price])
	if d.city.ledger.size()>5: d.city.ledger.pop_back()
	Book.post(d,item,tick())
	_wait = minf(_wait,12.0)
	return "下单了：%s。随下一趟车到枕星驿站" % item

func codes() -> String:
	return "、".join(parcels.filter(func(q): return q.state=="到站").map(func(q): return q.code))

func unbox() -> void:
	var h := carry.held
	if h.get("kind","")!="快递" or not h.scanned: return
	var words := Book.open(player.life.data,h.q.item,player.life.change)
	if words=="": return say("背包装不下了，吃掉一些再拆",3)
	Foley.play(player,Foley.TAPE,-10.0)
	book.parcels.erase(h.q)
	carry.clear()
	refresh()
	say(words,5)

# ───────── 自己开车送货 ─────────
func delivery_van() -> Node3D:
	return job.get("van",depot.van)

func _dispatch_van() -> Node3D:
	# 自营车必须本人开回；否则继续原公司车服务，不瞬移自有资产。
	if is_instance_valid(driver_business) and driver_business.owns():
		var owned: Node3D=driver_business.truck
		if owned.position.distance_to(Depot.VAN)<24 and owned.speed<.5 and not owned.rider:return owned
	return depot.van

func dispatcher_words() -> String:
	if job: return "交还送货单"
	return "领送货单，开车给店铺送货"

func ask_dispatcher() -> void:
	if job:
		_drop_job()
		say("调度员：行，剩下的我叫别人送",3)
		return
	var why := may_work()
	if why=="" and not player.can_drive: why = "满十八岁有驾照才能开货车。分拣线那边缺人手"
	if why=="" and carry.held: why = "先把手里的%s放下" % carry.held.title
	var van:=_dispatch_van()
	if why=="" and van==depot.van and depot.van.position.distance_to(Depot.VAN)>14:
		if player.riding!=depot.van: depot.van.park(depot.van.initial_transform)
	if why:
		say("调度员："+why,4)
		return
	street.sync()
	var ids := []
	for id in STREET+PLAZA:
		if ids.size()>=2 or run and id in run.ids or bot and id in bot.ids: continue
		if not shop(id).has("way"): E.order_goods(player.life.data.shops,id,0.95)
		if shop(id).has("way"): ids.append(id)
	if ids.is_empty():
		say("调度员：眼下各家店货都是满的，过会儿再来。分拣线随时缺人",5)
		return
	var b:=DriverBook.row(player.life)
	b.serial+=1
	job = {left={},pallet=[],aboard=[],paid=0,van=van,serial=b.serial,loaded={},journey=0.0,previous=at_(van),source=at_(van)}
	for id in ids:
		shop(id).mine = true
		job.left[id] = PER
		for k in PER: job.pallet.append(id)
	_show_pallet()
	say("调度员：送%s，一共 %d 箱。货码在 4 号口外头，那辆空车旁边，搬上车厢就走，一家 ¥%d" % ["、".join(ids.map(title)),job.pallet.size(),HAUL],7)

func _drop_job() -> void:
	if job.is_empty(): return
	if carry.held.get("kind","")=="送货": carry.clear()
	for id in job.left: if player.life.data.shops: shop(id).erase("mine")
	job = {}
	_clear_pallet()

func _clear_pallet() -> void:
	for n in _cartons: n.queue_free()
	_cartons.clear()

func _show_pallet() -> void:
	_clear_pallet()
	for i in job.pallet.size():
		var c := Carry.carton(title(job.pallet[i]))
		depot.add_child(c)
		c.position = Depot.PALLET+Vector3(-0.25+0.5*(i%2),0.01+0.325*(i/2),0)
		_cartons.append(c)
	for i in job.aboard.size():
		var c := Carry.carton(title(job.aboard[i]))
		delivery_van().get_node("车架").add_child(c)
		c.position = Vector3(-3.18,0.52+0.325*(i/2),-0.25+0.5*(i%2))
		c.rotation.y = PI/2
		_cartons.append(c)

func _load_up(id: String) -> void:
	var why := carry.take({kind="送货",id=id,title="%s的货" % title(id),tag=title(id),down_words="",down=func() -> void: pass})
	if why: say(why,3)

func _pallet_words() -> String:
	if job.is_empty(): return ""
	if carry.held.get("kind","")=="送货": return "放回货堆"
	return "搬起一箱  ·  送往"+title(job.pallet[-1]) if job.pallet else ""

func _from_pallet() -> void:
	if job.is_empty(): return
	if carry.held.get("kind","")=="送货": job.pallet.append(carry.clear().id)
	elif job.pallet:
		_load_up(job.pallet[-1])
		if carry.held.get("kind","")=="送货": job.pallet.pop_back()
	_show_pallet()

func _van_words(van:Node3D=null) -> String:
	if job.is_empty() or player.riding or (van!=null and van!=delivery_van()): return ""
	if carry.held.get("kind","")=="送货": return "装上车"
	return "卸下一箱  ·  送往"+title(_nearest_load()) if job.aboard else ""

## 离哪家店近就先卸哪家的
func _nearest_load() -> String:
	var best: String = job.aboard[-1]
	for id in job.aboard: if crew.far(at_(street,door(id)),here())<crew.far(at_(street,door(best)),here()): best = id
	return best

func _van(van:Node3D=null) -> void:
	if job.is_empty() or (van!=null and van!=delivery_van()): return
	if carry.held.get("kind","")=="送货":
		var id_loaded:String=carry.clear().id
		job.aboard.append(id_loaded)
		if job.has("loaded") and not job.loaded.has(id_loaded) and job.aboard.count(id_loaded)==PER and at_(depot,Depot.PALLET).distance_to(at_(delivery_van()))<20:
			job.loaded[id_loaded]=job.journey
			DriverProgress.mark(player.life,"司机","装车",world.day_night.date,"送货%d:%s"%[job.serial,id_loaded])
		Foley.play(player,Foley.CARTON,-8.0,0.85)
		if job.pallet.is_empty():
			var id := _nearest_load()
			hud.atlas.navigate(flat(at_(street,door(id))),title(id))
			say("装齐了。上车去%s，停好以后从车尾卸货，搬到店门口" % title(id),5)
	elif job.aboard:
		var id := _nearest_load()
		_load_up(id)
		if carry.held.get("kind","")=="送货": job.aboard.erase(id)
	_show_pallet()

func _door_words(id: String) -> String:
	return "把货交给%s" % title(id) if carry.held.get("kind","")=="送货" and carry.held.id==id else ""

func _unload(id: String) -> void:
	if job.is_empty() or carry.held.get("kind","")!="送货" or carry.held.id!=id: return
	carry.clear()
	Foley.play(player,Foley.CARTON,-10.0)
	job.left[id] -= 1
	if job.left[id]>0:
		say("%s：还差 %d 箱" % [title(id),job.left[id]],3)
		return
	job.left.erase(id)
	# 原任务照常运行；职业证据只承认真正装车、驾驶路程及店门实物送达。
	if job.get("loaded",{}).has(id) and shop(id).has("way"):
		var dest:=at_(street,door(id))
		var direct:=flat(job.source).distance_to(flat(dest))
		if player.global_position.distance_to(street.to_global(door(id)))<4.0 and flat(at_(delivery_van())).distance_to(flat(dest))<45 and job.journey-float(job.loaded[id])>=maxf(12,direct*.7):
			DriverProgress.mark(player.life,"司机","真实送达",world.day_night.date,"送货%d:%s"%[job.serial,id])
	deliver(id)
	book.sent += 1
	job.paid += HAUL
	var booked := earn(HAUL,"送货到"+title(id))
	if hud.atlas.destination==title(id): hud.atlas.clear()
	if job.left:
		var next: String = job.left.keys()[0]
		hud.atlas.navigate(flat(at_(street,door(next))),title(next))
		if not booked: say("%s签收了 +¥%d。下一家：%s" % [title(id),HAUL,title(next)],5)
	else:
		if not booked: say("都送完了，这趟挣了 ¥%d。车开回物流园，还能再领一单" % job.paid,6)
		job = {}
		_clear_pallet()

# ───────── 驿站派件 ─────────
const ERRANDS := ["银行","酒店","网吧","汽修店"]
func _errand_at(t: String) -> Vector3: return street.sites.entries[t]-Vector3.UP*0.1

func keeper_words() -> String:
	if errand: return "把派件交还给站长"
	return "帮站长送一件派件" if codes()=="" else "问站长快递在哪"

func ask_keeper() -> void:
	if errand:
		_clear_receiver()
		if carry.held.get("kind","")=="派件": carry.clear()
		errand = {}
		say("站长：好，搁这儿吧",3)
		return
	if codes():
		say("站长：你的取件码是 %s。头一个数是几号架，中间是从下往上第几层，后头是从左数第几个" % codes(),7)
		return
	var why := may_work()
	if why=="":
		var to: String = ERRANDS[randi()%ERRANDS.size()]
		var gap: float = crew.far(at_(street,_errand_at(to)),at_(post))
		why = carry.take({kind="派件",title="送%s的快递" % to,tag=to,down_words="",down=func() -> void: pass})
		if why=="":
			errand = {to=to,pay=8+int(gap/20)}
			hud.atlas.navigate(flat(at_(street,_errand_at(to))),to)
			say("站长：%s的快递，送到门口交给他们，¥%d" % [to,errand.pay],5)
			return
	say("站长："+why,4)

func _errand_words(t: String) -> String:
	return "把快递交给%s" % t if carry.held.get("kind","")=="派件" and errand.get("to","")==t else ""

func _errand_done(t: String) -> void:
	if errand.get("to","")!=t or carry.held.get("kind","")!="派件": return
	if not receiver_ready or receiver_for!=t:
		say("收件人正从门口过来，等人到了再签收。",3)
		return
	_clear_receiver()
	carry.clear()
	var booked := earn(errand.pay,"派件")
	book.sent += 1
	if hud.atlas.destination==t: hud.atlas.clear()
	if not booked: say("%s签收了，派件费 ¥%d。回驿站还能再领" % [t,errand.pay],4)
	errand = {}

func _clear_receiver() -> void:
	if is_instance_valid(receiver): receiver.queue_free()
	receiver = null
	receiver_for = ""
	receiver_ready = false

func _tick_errand(dt: float) -> void:
	if errand.is_empty() or carry.held.get("kind","")!="派件":
		if receiver: _clear_receiver()
		return
	var to: String = errand.to
	var goal: Vector3 = street.to_global(_errand_at(to))
	var here: Vector3 = player.global_position
	if here.distance_to(goal)>20:
		if receiver: _clear_receiver()
		return
	if receiver_for!=to or not is_instance_valid(receiver):
		_clear_receiver()
		receiver = preload("res://脚本/旅人.gd").new()
		var seed_: int = absi(hash(to))%100
		receiver.grown("会计",seed_%2==0,30+seed_%21,seed_,false)
		world.city.add_child(receiver)
		# 从门口一侧走到签收点；不占原门的碰撞和互动。
		var side := (here-goal)
		side.y = 0
		if side.length()<.1: side = Vector3.BACK
		side = side.normalized().cross(Vector3.UP)
		receiver.global_position = goal+side*2.0
		receiver_for = to
		receiver_walk = 0
	var target_: Vector3 = goal
	target_.y = receiver.global_position.y
	var d := target_-receiver.global_position
	if d.length()>.35:
		var next := receiver.global_position.move_toward(target_,dt*1.15)
		# 留出玩家通道；靠近后收件人站在原签收点旁。
		if next.distance_to(here)>.7: receiver.global_position = next
		else: target_ = receiver.global_position
		receiver_walk += dt*6
		receiver.pose(atan2(-d.x,-d.z),0,receiver_walk,false,false,false,false,false,Vector3(0,0,-1))
	else:
		receiver_ready = true
		var toward := here-receiver.global_position
		receiver.pose(atan2(-toward.x,-toward.z),0,0,false,false)
		receiver.reach(1,Vector3(.29,1,-.4))
	if receiver.global_position.distance_to(here)<1.0 and receiver.global_position.distance_to(goal)<2.0:
		receiver_ready = true

# ───────── 每一步 ─────────
## 每个整点：到时候的快递算到站，老家隔几天寄一回
func _hour(now: int) -> void:
	var late := false
	for q in book.parcels: if q.state=="路上" and now>=q.due and run.is_empty(): late = true
	if late: arrive()
	var day := floori(now/24.0)
	if book.home<0 or book.home>day+Book.HOME_EVERY: book.home = day+1
	elif day>=book.home and book.parcels.size()<Book.MOST and not (hud.life_story and hud.life_story.active()):
		book.home = day+Book.HOME_EVERY
		Book.post(player.life.data,Book.HOME.keys()[book.serial%Book.HOME.size()],now)
	# 送到一半，店里的货已经算到了、单子没了
	if job: for id in job.left: if not shop(id).has("mine"):
		say("调度员：时间太久，%s的货先由同事送了，这单作罢" % title(id),5)
		_drop_job()
		break
	refresh()

func _track_delivery(dt: float) -> void:
	if not job.has("journey"):return
	var van=delivery_van()
	var pos:=at_(van)
	var meters:=flat(pos).distance_to(flat(job.previous))
	if player.riding==van and absf(van.speed)>.4 and meters<=maxf(.7,van.max_speed*dt*1.8):job.journey+=meters
	job.previous=pos

func _physics_process(dt: float) -> void:
	if not world: return
	_track_delivery(dt)
	if position!=-world.origin(): position = -world.origin()
	var awake := world.dream.state==Dream.AWAKE
	visible = awake and world.in_city
	if not awake or player.life.data.shops.is_empty(): return
	var now := tick()
	if now!=_last:
		_last = now
		_hour(now)
	if not world.in_city:
		_clear_receiver()
		depot.review.cancel_player()
		if run: _end_run()
		if meal: _lost()
		_end_bot()
		return
	if run: _tick_run(dt)
	elif auto and crew._sewn():
		_wait -= dt
		if _wait<=0:
			_wait = 25.0
			if _wanted() or _waiting(): depart()
	if carry.held.get("kind","")=="分拣" and (depot.to_local(player.global_position)+Vector3(0,0,28)).length()>70:
		depot.review.cancel_player()
		carry.clear()
		say("分拣组长：包裹不能带出园区，我拿回来了",3)
	_tick_errand(dt)
	_tick_bot(dt)
	if meal: _tick_meal(dt)
