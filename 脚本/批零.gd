extends "res://脚本/单位.gd"
const ShopCareer:=preload("res://脚本/店员职业.gd")
const Supply := preload("res://脚本/供货链账.gd")
const Chain := preload("res://脚本/供货零售.gd")
const Shop := preload("res://脚本/店铺经营.gd")
const VegTruck := preload("res://脚本/供货菜车.gd")
const Art := preload("res://脚本/批零陈设.gd")
const Order := preload("res://脚本/批零活计.gd")
const LiveBusiness := preload("res://脚本/批零业务.gd")
const Ledger := preload("res://脚本/铺面账.gd")
const Carry := preload("res://脚本/搬货.gd")
const SITES := [
	[],["光明农产品批发市场","批发搬运工","葛师傅","256955"],
	["东篱菜摊","菜摊摊员","宋姨","377347"],["星华便利夜柜","夜班店员","小徐","156d76"],
	["云裳专柜","专柜导购","罗姐","8c465c"],["花间生活馆","生活馆店员","林姐","547348"],
	["商场服务台","商场值班员","姚经理","314d70"],["便民药房发药窗","药房核对员","刘师傅","167478"],
	["星华五金油站","五金站店员","周师傅","355996"],["望山路果串摊","夜市摊员","老许","ad4229"]]
const OWNABLE := [2,3,4,5,8,9]
const NO_TRIAL := "等开市了再来试工"
const PITCH := "按件算钱，干完当面结。更衣柜在左手边。"
var ASK := []
var id: int
var items := []
var spots := []
var labels := []
var board: Label3D
var buyer := Errands.Walker.new()
var helper: Node3D
var carry := Carry.new()
var return_due := false
var trike: Trike
var cargo: Node3D
var destination := Vector3.ZERO
var home: Transform3D
var shelter: Node3D
var _slow := 0.0
var _was_open := false
var _shop := {}
var _sign: Label3D
var _stock := []
var truck_spot: StaticBody3D
var field := {}
var field_nodes := []
var business := LiveBusiness.new()
var chain_truck: VegTruck
var career_counter: Node3D
var tomato_seller: Node3D

class Shift extends "res://脚本/岗位.gd":
	func locker() -> void:
		if not duty and not unit.boss_in(): return say("还没到班，看看红纸上的钟点")
		if unit.owned(): return say("这是你的柜台，直接翻开账本接单")
		if trying: return say("先干完试工这一单")
		super()

	func _refuse() -> String:
		for other in world.city.units:
			if other!=unit and other.post.trying: return "先完成手头的试工"
		return super()

static func settle(places: Array,mall: Transform3D) -> Array[Node3D]:
	var list: Array[Node3D] = []
	for i in range(1,10):
		var u = load("res://脚本/批零.gd").new()
		u.id = i
		u.name = SITES[i][0]
		u.boss = SITES[i][2]
		u.post.free()
		u.post = Shift.new()
		u.trade = "批零"
		u.gate = Vector3(0,0,1.8)
		var job: Dictionary = Post.Table.JOBS[SITES[i][1]]
		u.shift = Vector2(job.from,job.to)
		u.ASK = ["来试%s？以前做过吗？"%SITES[i][1],"那好。","跟着台上的牌子做就成。","底薪最多四十五，另算件钱。先试一单？"]
		if i==1:
			for p in places:
				if p.n=="光明物流园":
					u.transform = Transform3D(Basis(Vector3.UP,p.gyaw),Vector3(p.gx,0.12,p.gz)).translated_local(Vector3(5,0,-16))
					break
		if i==2:
			var d := INF
			for p in places:
				if p.k!="菜市场" or not p.has("gx"): continue
				var dist := Vector2(p.gx,p.gz).distance_to(Vector2(7613,-2910))
				if dist<d:
					d = dist
					u.transform = Transform3D(Basis(Vector3.UP,p.gyaw),Vector3(p.gx,0.1,p.gz)).translated_local(Vector3(3.75,0,1.1))
		if i in [4,5,6]: u.transform = mall_frame(mall,i)
		list.append(u)
	return list

static func mall_frame(face: Transform3D,i: int) -> Transform3D:
	return face.translated_local(Vector3({4:-13,5:13,6:0}[i],0.06,-10.4)).rotated_local(Vector3.UP,PI)

func storefront(street) -> void:
	var shops := {3:"便利店",7:"便民药房",8:"加油站"}
	if shops.has(id):
		transform = street.transform*street.rooms[shops[id]].transform.translated_local(Vector3(0,0,7.5) if id==8 else Vector3(3.55,0,6.45))

func night_site(market: Node3D) -> void:
	if id!=9: return
	transform = market.transform.translated_local(Vector3(0,0,11)).rotated_local(Vector3.UP,PI/2)
	home = transform
	hud.atlas.places[String(name)] = hud.atlas._city+door()

func branch(kind: int,b: Dictionary) -> void:
	if not world or post.duty or post.piece or owned(): return
	if kind==2 and id==2:
		transform = b.face.translated_local(Vector3(minf(3.75,b.w/2-1.5),0.1,1.1))
	elif kind==6 and id in [4,5,6]:
		transform = mall_frame(b.face,id)
	else: return
	hud.atlas.places[String(name)] = hud.atlas._city+door()

func align_market() -> void:
	if id!=2: return
	var dist := INF
	for site in get_parent().estates.markets.values():
		var gap := Vector2(site.gx,site.gz).distance_to(Vector2(7613,-2910))
		if gap<dist:
			dist = gap
			home = Transform3D(Basis(Vector3.UP,site.gyaw),Vector3(site.gx,0.1,site.gz)).translated_local(Vector3(minf(3.75,site.wide/2-1.5),0,1.1))
	transform = home
	if world: _restore()

func build() -> void:
	if id==1:
		get_parent().clear_site(transform.translated_local(Vector3(-4,0,-1)),Vector2(14,11))
		_depot()
		chain_truck=VegTruck.new()
		chain_truck.setup(self)
	var tint := Color(SITES[id][3])
	add_child(Art.booth(tint))
	_word(name,Vector3(0,2.245,0.72),0.20)
	_word("工服",Vector3(-2.24,1.31,-0.19),0.1)
	var locker := Spot.make(self,Vector3(-2.24,0,-0.2),Vector3(0.57,1.85,0.12),"",post.locker)
	locker.words = post.locker_words
	var hours := "%s — %s"%[Post.clock(shift.x),Post.clock(shift.y)]
	if id==9: hours = "18:00 — 次日 04:00"
	if id==3: hours = "全天轮班 · 含夜班"
	_red_paper(Transform3D(Basis.from_scale(Vector3.ONE*0.86),Vector3(1.7,1.5,-0.36)),"招 "+SITES[id][1],"%s\n满十八 · 底薪45另计件\n试工找%s · 当面结"%[hours,boss])
	_word(boss,Vector3(-1.66,1.67,0),0.1)
	_chief(_person(id in [2,3,4,5,7],"超市收银员",43,601+id),Vector3(-1.66,0,0),PI)
	buyer.actor = _person(false,"会计",32,730+id)
	buyer.at = Vector3(2.5,0,0.65)
	helper = _person(true,"超市理货员",29,811+id)
	helper.position = Vector3(0,0,-0.86)
	helper.pose(PI,0,0,false,false)
	board = _word("",Vector3(0,1.86,0.41),0.09)
	board.outline_size = 7
	for j in 3:
		var x := (j-1)*0.83
		var spot := Spot.make(self,Vector3(x,0.91,0),Vector3(0.78,0.67,0.82),"",_use.bind(j))
		spot.words = _prompt.bind(j)
		spots.append(spot)
		labels.append(_word("",Vector3(x,0.78,0.405),0.095))
	add_child(carry)
	if id in OWNABLE:
		_contract()
		career_counter=ShopCareer.new()
		career_counter.setup(self)
	if id==9:
		var s := Shaper.quick()
		Art.box(s,0,2.5,1.44,3.3,0.08,1.4,tint)
		shelter = s.build("防雨篷")
		add_child(shelter)
		shelter.hide()
		Spot.make(self,Vector3(0,2.05,0.68),Vector3(3.3,0.43,0.2),"拉开或收起雨篷",func(): shelter.visible = not shelter.visible)
	_lamp(Vector3(0,2.06,1.58),5,2.1)
	display(Order.ORDERS[id][0][1].split(" "))
	business.setup(self)
	_changed_if_ready()

func link(travel: Travel,owner_hud) -> void:
	home = transform
	link_post(SITES[id][1],travel,owner_hud)
	carry.setup(player)
	player.life.restored.connect(_restore)
	player.life.restored.connect(business.restore)
	if chain_truck: player.life.restored.connect(chain_truck.reset)
	_restore()
	if id==2:_tomato_stand()

func _tomato_stand() -> void:
	if is_instance_valid(tomato_seller):return
	var city: City=world.city
	# 在已实际存在的东篱公开收发点靠市场门脸一侧配专摊。
	# 对照实际碰撞盒检查柜台和客人操作范围，不切除任何旧楼、也不放到机动车道中央。
	var chosen:=Transform3D.IDENTITY
	var found:=false
	for offset in [Vector3(-7,0,1.4),Vector3(-6.4,0,2.0),Vector3(-8.0,0,2.0),Vector3(-6.5,0,3.0)]:
		var candidate:=home.translated_local(offset)
		var clear:=true
		for x in [-1.9,0.0,1.9]:
			for z in [-1.55,-.4,.8,2.0]:
				var p:=candidate*Vector3(x,.2,z)
				if city.outside(p).distance_to(p)>.1:clear=false
		if clear:
			chosen=candidate;found=true;break
	if not found:
		push_warning("东篱番茄专摊没有无阻挡的现有场地，保留真实库存待后续安置")
		return
	var stream=city._details.interiors
	if not is_instance_valid(stream.folk):stream.staff(city)
	tomato_seller=load("res://脚本/市场摊位.gd").new()
	tomato_seller.setup(city,stream)
	city.add_child(tomato_seller)
	tomato_seller.player=player
	tomato_seller.open_dedicated(chosen)
	var footprint:=PackedVector2Array()
	for p in [Vector3(-2.05,0,-1.7),Vector3(2.05,0,-1.7),Vector3(2.05,0,2.2),Vector3(-2.05,0,2.2)]:
		var q:Vector3=chosen*p
		footprint.append(Vector2(q.x,q.z))
	city.clear_props(footprint)
	hud.atlas.places["东篱 · 星兜沟番茄专摊"]=hud.atlas._city+Vector2(chosen.origin.x,chosen.origin.z)

func _restore() -> void:
	transform = home
	if career_counter:career_counter.reset()
	_shop = player.life.data.get("trade",{}).get("retail",{}).get(String(name),{})
	if owned() and _shop.has("site"):
		var a: Array = _shop.site
		transform = Transform3D(Basis(Vector3.UP,a[3]),Vector3(a[0],a[1],a[2]))
	hud.atlas.places[String(name)] = hud.atlas._city+door()
	_changed_if_ready()

func _changed_if_ready() -> void:
	if world and board: _changed()

func _changed() -> void:
	if not board: return
	_paper.visible = post.hiring() and not owned()
	if not post.piece: board.text = "找%s试工 · 左侧更衣"%boss if not owned() else "自己的柜台 · 翻账本接单"
	if _sign: _refresh_shop()

func boss_in() -> bool:
	var h := world.day_night.hour
	if id==9: return h>=18 or h<4
	return super()

func wet() -> bool: return id==9 and world.day_night.weather_mode in [3,4] and not shelter.visible
func geared(_on: bool) -> void: pass
func trial(): return order(0) if boss_in() else null
func next_piece():
	if not boss_in(): return null
	if business.ready_for_player() and post.row().done%2==1: return business.new_job(false)
	var n: int = post.row().done+post.today()
	if id==1: n = 1 if post.row().done%2==0 and chain_truck.available()>0 else 0
	if id==6 and world.day_night.hour>=20: n = 1
	return order(n)

func order(n: int,own := false) -> Node:
	var p := Order.new()
	p.setup(id,n,post.today(),own)
	return p

func display(kinds: PackedStringArray) -> void:
	for m in items: m.queue_free()
	items.clear()
	for i in 3:
		var m := Art.item(kinds[i])
		add_child(m)
		m.position = Vector3((i-1)*0.83,0.97,0)
		items.append(m)
		labels[i].text = kinds[i]

func choices(options: Array) -> void:
	for i in 3:
		labels[i].text = options[i]
		items[i].show()

func set_field(title: String) -> void:
	match title:
		"闭店巡场":
			_station(2,Vector3(-7.3,0,2.1),"西侧展柜 · 落锁","钥匙")
			_station(1,Vector3(7.3,0,2.1),"东侧巡查 · 签字","账本")
		"收摊":
			_station(1,Vector3(2.65,0,0.84),"扫掉右侧菜叶","扫帚")
		"加油":
			_station(1,Vector3(-4.9,0,4.1),"左泵 · 核对余量","扫码器")
			_station(0,Vector3(4.9,0,4.1),"右泵 · 提枪加油","油枪")

func _station(i: int,at: Vector3,text: String,kind: String) -> void:
	var node := Node3D.new()
	add_child(node)
	node.position = at
	field_nodes.append(node)
	if kind=="扫帚":
		for leaf in [true,false]:
			var part := MeshInstance3D.new()
			var tool := preload("res://脚本/手上动作/扫铲.gd")
			part.mesh = tool.heap_mesh(false,0.6) if leaf else tool.model("扫帚")
			node.add_child(part)
	else:
		var m := Art.item(kind)
		node.add_child(m)
		m.position.y = 0.95
		if id==6:
			var s := Shaper.quick()
			Art.box(s,0,0,0,0.48,0.95,0.38,Art.INK)
			node.add_child(s.build("巡场桩"))
	_word(text,Vector3(0,1.65,0),0.1,WHITE,0,node).outline_size = 6
	var spot := Spot.make(node,Vector3(0,0.12,0),Vector3(0.68,1.42,0.54),"按住 E "+text,_use.bind(i))
	field[i] = spot

func _prompt(i: int) -> String:
	if post.piece is LiveBusiness.Job: return post.piece.step()
	if id==1 and i==0 and post.piece and post.piece.index==0: return "去左边货车车尾卸货"
	if not post.piece: return labels[i].text+" · "+board.text
	if field.has(i): return post.piece.step()
	if post.piece.choice: return "选 "+labels[i].text+" · "+post.piece.request()
	return "按住 E "+post.piece.verb(i) if i==post.piece.target() else post.piece.step()

func _use(i: int) -> void:
	if post.piece is LiveBusiness.Job: return post.say(post.piece.step())
	if post.piece: post.piece.use(i)
	else: post.say(board.text)

func pick_up() -> void:
	if not carry.why_not(): carry.take({title="货箱",tag="鲜货",down_words="放回货台",down=put_down})

func put_down() -> void:
	if carry.held: carry.clear()

func clear_order() -> void:
	if chain_truck:chain_truck.cancel_player()
	for node in field_nodes: node.queue_free()
	field_nodes.clear()
	field.clear()
	_held = null
	put_down()
	if cargo: cargo.hide()
	display(Order.ORDERS[id][0][1].split(" "))
	_changed()

func _physics_process(dt: float) -> void:
	if not world or not board: return
	if chain_truck:chain_truck.tick(dt,_awake)
	_slow -= dt
	if _slow<=0:
		_slow = 0.4
		# 卸货后仍能骑回去。人离开收货区后，空车由同事送回，不占着菜摊。
		if return_due and not trike.rider and trike.global_position.distance_to(player.global_position)>70:
			trike.park(trike.initial_transform)
			return_due = false
		var near := world.in_city and global_position.distance_to(player.global_position)<120
		_awake = near
		visible = near
		if not near and not post.piece and post.duty: post.leave()
		if career_counter:career_counter.tick()
		if not near:
			business.tick(dt,false)
			return
		var opened := boss_in()
		if not opened and _was_open:
			if post.duty: post.leave()
			elif post.piece: post._abandon()
		_was_open = opened
		if id==2 and not owned() and not post.piece and position.distance_to(home.origin)<14:
			board.text = "东篱 · 真实收货仓 %d 份 · 找宋姨试工"%Supply.available(player.life,"f2","veg")
		if id==3:
			player.life.sync_shops(world.day_night)
			Chain.bridge(player.life,player.life.data.shops,"x01",Shop.SHOPS.x01.goods,Chain.now(world.day_night))
		if id==4:Chain.clothes_bridge(player.life,_shop)
		if owned():
			Ledger.advance(_shop,post.today(),player.life,Chain.now(world.day_night))
			_refresh_shop()
		helper.visible = opened and (not owned() or _shop.staff)
		buyer.actor.visible = opened and post.piece!=null and not post.piece is LiveBusiness.Job
		post.remind()
	if not _awake: return
	_tick_chief(dt)
	if post.piece and not post.piece is LiveBusiness.Job and buyer.actor.visible:
		_go(buyer,Vector3(1.64,0,0.86),1.2,dt)
		_pose(buyer)
	elif not business.active: buyer.at = Vector3(2.6,0,0.86)
	business.tick(dt,true)

# 货车、装车点和可骑的三轮
func _depot() -> void:
	var s := Shaper.quick()
	s.solid_box(-13,-0.13,-7,6,0,6,Shaper.PLAIN,Color("8b9090"))
	for x in [-12,5]:
		for z in [-6,4]: s.solid_box(x,0,z,x+0.2,5,z+0.2,Shaper.PLAIN,DARK)
	Art.box(s,-3.5,5,-1,18.5,0.22,11.5,Color("2a625a"))
	Art.box(s,-3.5,4.12,4.55,18.5,1,0.18,Color("225744"))
	_word("光 明 农 产 品 批 发 市 场",Vector3(-3.5,4.62,4.66),0.65)
	for i in 6:
		var x := -11.0+i*1.05
		for j in 3:
			var m := Art.item(["菜筐","土豆","黄瓜"][i%3])
			add_child(m)
			m.scale = Vector3.ONE*1.7
			m.position = Vector3(x,j*0.37,-4)
		s.solid_box(x-0.45,0,-4.3,x+0.45,0.96,-3.7,Shaper.PLAIN,Art.WOOD)
	_done(s,"分货棚")
	var truck := MeshInstance3D.new()
	preload("res://脚本/货运车.gd").paint(truck)
	add_child(truck)
	truck.position = Vector3(-4,0,-2)
	var block := Spot.make(self,Vector3(-4,0,-2),Vector3(2.1,2.5,5.9),"",func(): pass)
	block.collision_layer = 1
	var crate := Art.item("菜筐")
	add_child(crate)
	crate.position = Vector3(-4,1.03,1.22)
	crate.scale = Vector3.ONE*1.65
	var unload := Spot.make(self,Vector3(-4,0.65,1.35),Vector3(1.3,0.95,0.88),"按住 E 卸下菜筐",_use.bind(0))
	truck_spot = unload
	_lamp(Vector3(-4,4,2),14,2)
	trike = preload("res://物件/三轮车.tscn").instantiate()
	trike.model = "共享运菜三轮"
	trike.transform = transform.translated_local(Vector3(-7.7,0.08,1)).rotated_local(Vector3.UP,-PI/2)
	get_parent().add_child(trike)
	cargo = Art.item("菜筐")
	trike.get_node("车架").add_child(cargo)
	cargo.position = Vector3(-0.75,0.8,0)
	cargo.scale = Vector3.ONE*1.9
	cargo.hide()
	var tail := Spot.make(trike,Vector3(-1.55,0.48,0),Vector3(0.39,0.85,1.15),"",deliver)
	tail.words = func(): return "卸给东篱菜摊" if cargo.visible else "空三轮 · 到柜台领货"
	for u in get_parent().units:
		if u.name=="东篱菜摊": destination = u.home.origin

func dispatch() -> bool:
	if not chain_truck.player_load():
		post.say("农场真货没到或东篱仓已满，不能空车发货。")
		return false
	return_due = false
	if trike.global_position.distance_to(global_position)>18 and not trike.rider: trike.park(trike.initial_transform)
	chain_truck.source_pos=trike.global_position
	cargo.show()
	hud.atlas.navigate(hud.atlas._city+Vector2(destination.x,destination.z),"东篱便民菜市场")
	return true

func deliver() -> void:
	if not post.piece or not post.piece.loaded or not cargo.visible: return
	if not post.piece.driven or trike.rider or absf(trike.speed)>0.4: return post.say("骑车到菜市场，停稳下车再卸")
	if trike.position.distance_to(destination)>26: return post.say("还没到东篱便民菜市场")
	var qty:=chain_truck.player_deliver()
	if qty<=0:return post.say("实际运输批次未到或已签收，不能重复卸货")
	var sellers = world.city._details.interiors.sellers
	if sellers: sellers.refill()
	return_due = true
	post.piece.finish()
	post.say("东篱实收这一车鲜菜 %d 份，回光明找葛师傅结钱"%qty)

# 经营：红纸下签约，进货箱、价签、用工牌、账本分别在实物上
func owned() -> bool: return not _shop.is_empty()

func _contract() -> void:
	_sign = _word("",Vector3(1.7,1.04,-0.36),0.082,WHITE)
	Spot.make(self,Vector3(1.7,0.86,-0.34),Vector3(1,0.4,0.08),"查看转让或雇工告示",_sign_use)
	for j in 3:
		var x := (j-1)*0.83
		Spot.make(self,Vector3(x,0.18,0.4),Vector3(0.72,0.43,0.09),["进货 · 六件 ¥24","调整售价","翻账本 · 接单与结算"][j],_manage.bind(j))
		_word(["进 货","定 价","账 本"][j],Vector3(x,0.4,0.417),0.1)
		for k in 2:
			var m := Carry.carton()
			add_child(m)
			m.position = Vector3(x,k*0.33,-1.45)
			_stock.append(m)
			m.hide()

func _refresh_shop() -> void:
	_sign.text = "转让 ¥120" if not owned() else ("辞工" if _shop.staff else "雇工 ¥10/日")
	if owned() and not post.piece: board.text = "余 %d 件  ·  ¥%d/件  ·  翻账本接单"%[_shop.stock,_shop.price]
	for i in _stock.size(): _stock[i].visible = owned() and i*4<_shop.stock

func _sign_use() -> void:
	if post.duty or post.piece or world.city.at_work(): return post.say("先交班")
	if not boss_in() or not player.can_drive: return post.say("满十八，营业时找管事的签约")
	if owned():
		_shop.staff = not _shop.staff
		_refresh_shop()
		post.say("小叶明天起代卖，日薪十元" if _shop.staff else "小叶离岗，停业期间仍付租金")
		return
	hud.asks.ask(boss,"转让费120，日租6，最多三间。货自己进，卖不完风险自己担。",["签约","再看看"],_buy,func(): return global_position.distance_to(player.global_position)<5)

func _buy(i: int) -> void:
	if i!=0 or owned(): return
	var d: Dictionary = player.life.data
	var shops: Dictionary = d.get_or_add("trade",{}).get_or_add("retail",{})
	if shops.size()>=3 or d.cash<Ledger.COST: return post.say("最多三间，签约还需 ¥120")
	d.cash -= Ledger.COST
	_shop = Ledger.START.duplicate(true)
	_shop.day = post.today()
	_shop.site = [position.x,position.y,position.z,rotation.y]
	shops[String(name)] = _shop
	ShopCareer.ownership(player.life,String(name),_shop,post.today())
	_changed()
	post.say("签约了。柜台下左边进货，中间定价，右边翻账本")

func _manage(i: int) -> void:
	if not owned(): return post.say("先看右边的转让牌")
	if post.piece: return post.say(post.piece.step())
	var d: Dictionary = player.life.data
	Ledger.advance(_shop,post.today(),player.life,Chain.now(world.day_night))
	match i:
		0:
			if id==2 and position.distance_to(home.origin)<14 and _shop.stock<=18 and d.cash>=18:
				var actual:=Chain.veg_retail(player.life,6,Chain.now(world.day_night))
				var ordinary:bool=not actual and d.trade.get("produce",0)>=6
				if ordinary:d.trade.produce-=6
				if actual or ordinary:
					d.cash -= 18
					_shop.stock += 6
					Ledger.record(_shop,"东篱批发六件",-18)
					_shop.balance += 18
					_refresh_shop()
					return post.say("从光明送来的菜里进了六件，批发价 ¥18")
			if not Ledger.purchase(_shop,d): return post.say("仓库最多24件，进货需要 ¥24")
			post.say("六件入库，付了 ¥24")
		1:
			_shop.price = 6+(_shop.price-5)%7
			post.say("每件 ¥%d，标得越高，店员一天卖得越少"%_shop.price)
		2:
			var words := "收入%d 支出%d 待结%d\n"%[_shop.sales,_shop.spent,_shop.balance]+"\n".join(_shop.log.slice(0,3))
			hud.asks.ask(boss,words,["自己接单","结清柜台款","转让退租"],_account,func(): return global_position.distance_to(player.global_position)<4)
	_refresh_shop()

func _account(i: int) -> void:
	if not owned() or post.piece: return
	var d: Dictionary = player.life.data
	if i==0:
		if not boss_in() or _shop.stock<=0 or post._refuse()!="": return post.say("营业时间、有货且空闲才能接单")
		if id==3:
			if _shop.stock<3 or not business.ready_for_player():return post.say("等篮单顾客到柜台，备足三件才能接单")
			post._start(business.new_job(true))
		else:post._start(order(_shop.stock+post.today(),true))
		return
	if d.cash+_shop.balance<0: return post.say("钱不够结清欠款")
	if i==2:
		hud.asks.ask(boss,"结清后退租，余货不退，确定吗？",["退租","留下"],_release,func(): return global_position.distance_to(player.global_position)<4)
		return
	d.cash += _shop.balance
	_shop.balance = 0
	post.say("柜台款已结清")

func _release(i: int) -> void:
	if i!=0 or not owned(): return
	_account(1)
	if _shop.balance!=0: return
	player.life.data.trade.retail.erase(String(name))
	_shop = {}
	_changed()

func sell(qty:=1,career_sale:=true) -> bool:
	if qty<=0 or _shop.stock<qty:return false
	if id==4 and not Chain.clothes_sale(player.life,_shop,Chain.now(world.day_night),qty):return false
	_shop.stock-=qty
	Ledger.record(_shop,"亲售",_shop.price*qty)
	if career_sale:
		_shop.personal_sales=mini(1000000,_shop.get("personal_sales",0)+qty)
		_shop.last_personal_day=post.today()
	post.say("卖出%d件，¥%d 进了钱箱"%[qty,_shop.price*qty])
	return true

func chain_service(title: String,qty:=1) -> bool:
	if owned():return false # 自营铺面与 x01 公共货架不可双加双卖
	var life=player.life
	var tick:=Chain.now(world.day_night)
	match id:
		2:
			if title in ["称菜","按客称菜"] and position.distance_to(home.origin)<14:Chain.veg_retail(life,qty,tick)
		3:
			if title not in ["收银","篮单结算"]:return true
			life.sync_shops(world.day_night)
			# 使用同一实际便利店库存/营业账，不再只扣canonical后另记旧货款。
			var order:Dictionary={"饮料":1,"零食":1,"洗漱包":1} if title=="篮单结算" else {"饮料":1}
			var price:int=0
			for item in order:price+=Shop.PRICE[item]*order[item]
			var err:=Shop.purchase(life.data.shops,"x01",post.today(),floori(world.day_night.hour),order,{"cash":price},life,boss_in())
			if not err.is_empty():post.say(err);return false
		4:
			if title in ["试衣","搭配试穿"]:
				Chain.clothes_bridge(life,{})
				Chain.clothes_sale(life,{},tick)
	return true
func sell_npc(qty:=1) -> bool:
	if not owned() or qty<=0 or _shop.stock<qty or _shop.get("staff_live",0)+qty>8:return false
	if id==4 and not Chain.clothes_sale(player.life,_shop,Chain.now(world.day_night),qty):return false
	_shop.stock-=qty
	_shop.staff_live=_shop.get("staff_live",0)+qty
	Ledger.record(_shop,"工友实售",_shop.price*qty)
	_refresh_shop()
	return true

func career_restock()->bool:
	if id!=3 or not player or owned():return false
	player.life.sync_shops(world.day_night)
	var r:Dictionary=player.life.data.shops.stores.x01
	var stock:=Chain.ordinary(r,player.life)
	var ordered:=Shop.order_goods(player.life.data.shops,"x01",1.0,Chain.now(world.day_night))
	if not ordered:
		post.say("已有补货单在途。" if r.has("way") else "货架已够，不需要重复下单。")
		return false
	post.say("普通饮料 %d 件，已按真实空缺下单，等待送货。"%stock)
	return true
