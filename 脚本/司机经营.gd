extends Node3D
## 实体购车、付费维护、物流公司承运登记。账只记录真实货单的实际签收。
const Book:=preload("res://脚本/司机经营账.gd")
const Progress:=preload("res://脚本/代表职业账.gd")
const Supply:=preload("res://脚本/供货链账.gd")
const Carry:=preload("res://脚本/搬货.gd")
const Road:=preload("res://脚本/街车驾驶.gd")
const VAN:=Vector3(17.5,.14,-20.5)
## 东围墙安全步行区；避开原叉车 x=20 的往返通道及十链观察牌。
const DESK:=Vector3(29.2,.14,-5.3)
var logistics
var world:Travel
var player:Player
var truck:DriveVehicle
var manager:Node3D
var panel:Label3D
var brand:Label3D
var desk:Node3D
var manifests:Array[Label3D]=[]
var _tick:=0.0
var book:Dictionary:
	get:return Book.row(player.life)
func owns()->bool:return Book.row(player.life,false).owned
func day()->int:return world.day_night.date
func setup(f)->void:
	logistics=f;world=f.world;player=f.player
	name="自营货运经营区"
	f.depot.add_child(self)
	truck=preload("res://脚本/自营货车.gd").new()
	truck.company=self
	truck.fit("货车","货车",Road.dressed("货车",Color("326e71"),Color("326e71"),90.0))
	truck.model="自营货车"
	truck.name="自营货车001"
	truck.transform=Transform3D(Basis(Vector3.UP,-PI/2),VAN)
	f.depot.add_child(truck)
	Carry.handle(truck.get_node("车架"),Vector3(-3.05,.6,0),Vector3(.7,1.9,2),func():return f._van_words(truck),func():f._van(truck))
	for side in [-1,1]:Carry.text(truck.get_node("车架"),"枕川 · 自营001",Vector3(-1,2.12,side*1.07),.30,Color("e4e9df"),0.0 if side>0 else PI,90)
	var s:=Shaper.quick()
	for x in [-1.5,1.5]:s.solid_box(x-.04,0,-.36,x+.04,2.6,-.28,Shaper.METAL,Color("315e62"))
	s.solid_box(-1.65,2.55,-.6,1.65,2.65,.82,Shaper.METAL,Color("315e62"))
	s.solid_box(-1.55,0,-.35,1.55,.96,.72,Shaper.PAINT,Color("e5e4da"))
	s.box(-1.62,.96,-.40,1.62,1.05,.77,Shaper.WOOD,Color("917c61"))
	s.box(-1.45,1.09,-.36,1.45,2.21,-.30,Shaper.PLAIN,Color("dae3dd"))
	desk=s.build("实体经营登记台")
	add_child(desk);desk.position=DESK
	brand=Carry.text(desk,"货运经营登记",Vector3(0,2.34,.78),.23,Color("e6f0e4"),0,65)
	panel=Carry.text(desk,"",Vector3(0,1.68,-.27),.12,Color("254749"),0,30)
	manager=preload("res://脚本/旅人.gd").new()
	manager.grown("物流员",true,8469,42,false)
	add_child(manager);manager.position=DESK+Vector3(0,0,-.92)
	Carry.handle(desk,Vector3(-1.05,1.05,.58),Vector3(.85,.4,.7),func():return "经营确认 · "+Progress.rank_name(player.life,"司机") if owns() else "购买实车 ¥%d"%Book.PRICE,confirm)
	Carry.handle(desk,Vector3(0,1.05,.58),Vector3(.85,.4,.7),func():return "登记现有货物承运委托" if owns() and rank()>=1 else "",delegate)
	Carry.handle(desk,Vector3(1.05,1.05,.58),Vector3(.85,.4,.7),func():return "自营货车补给保养" if owns() else "",service)
	Carry.text(desk,"购车 / 晋升",Vector3(-1.05,1.075,.78),.115,Color("305057"))
	Carry.text(desk,"经营派单",Vector3(0,1.075,.78),.115,Color("305057"))
	Carry.text(desk,"车辆结算",Vector3(1.05,1.075,.78),.115,Color("305057"))
	# 实际货源/客户委托单，只能调度眼前有库存、可达线路，玩家可主动选择。
	for i in Book.LEGS.size():
		var leg:String=Book.LEGS[i]
		var x:float=(i-(Book.LEGS.size()-1)/2.0)*.60
		manifests.append(Carry.text(desk,"",Vector3(x,.68,.735),.102,Color("2d5856")))
		Carry.handle(desk,Vector3(x,.35,.76),Vector3(.56,.55,.18),func():return manifest_words(leg),func():delegate(leg))
	player.life.restored.connect(reset)
	# City can be constructed detached during the main UI's _ready. DriveVehicle's onready
	# frame, wheels and initial_transform only exist after the actual vehicle enters the tree.
	if truck.is_node_ready():_vehicle_ready()
	else:truck.ready.connect(_vehicle_ready,CONNECT_ONE_SHOT)
func _vehicle_ready()->void:
	if not is_instance_valid(truck):return
	if world.terrain.size()==3:truck.set_terrain(world.terrain[0],world.terrain[1],world.terrain[2])
	reset()
func rank()->int:return Progress.row(player.life,"司机").rank
func present()->bool:
	return world.in_city and not player.riding and not player.flying and not player.locked and world.day_night.hour>=7 and world.day_night.hour<20 and desk.global_position.distance_to(player.global_position)<3.7 and player.can_drive and player.life.data.enabled and Progress._adult(player.life,day())
func confirm()->void:
	if not present():logistics.say("请成年持照并在营业时间亲临货运登记台。") ;return
	if not owns():
		if player.life.data.cash<Book.PRICE:logistics.say("购车需 ¥%d。先完成送货积攒车款。"%Book.PRICE);return
		player.life.data.cash-=Book.PRICE
		book.owned=true;book.spent+=Book.PRICE
		player.life.vehicle(truck.model)
		Progress.mark(player.life,"司机","购车",day(),Book.CAR_ID)
		logistics.say("实车001已登记到你的名下。可以驾驶、维护并在车尾装卸。")
	else:
		# 真实已购/继承车辆仍在场。新一代的个人资历重新核验实车产权，绝不重复付车款。
		var verified:bool=is_instance_valid(truck) and owns() and truck.get_parent()==logistics.depot
		if verified and Progress.mark(player.life,"司机","购车",day(),Book.CAR_ID):
			logistics.say("负责人已核验现有自营货车001的产权，不重复购车或扣款。")
		if Progress.advance(player.life,"司机",day(),verified and (rank()!=1 or completed_contracts()>=3)):
			if rank()==2:book.company=true
			logistics.say("负责人确认："+Progress.rank_name(player.life,"司机"))
		else:logistics.say(Progress.status(player.life,"司机"),7)
	refresh()
func carrier_name(id:int)->String:
	if not Book.row(player.life,false).orders.has(id):return ""
	return Book.NAME if Book.row(player.life,false).company else "自营001 · 协作承运"
func completed_contracts()->int:
	return book.done
func service()->void:
	if not present() or not owns():return
	if truck.rider or truck.position.distance_to(VAN)>16 or absf(truck.speed)>.5:logistics.say("先将自营货车实际开回登记台旁。") ;return
	var fee:=ceili((100-truck.fuel)*.50+(100-truck.condition)*1.20)
	if fee<=0:logistics.say("车辆当前油量与车况良好。") ;return
	if player.life.data.cash<fee:logistics.say("维护需要 ¥%d。"%fee);return
	player.life.data.cash-=fee;book.spent+=fee
	truck.service()
	var state:Dictionary=player.life.vehicle(truck.model)
	state.fuel=truck.fuel;state.condition=truck.condition
	logistics.say("已在车场实际补给保养 · -¥%d"%fee)
	refresh()
func career_owner()->String:
	var story:Dictionary=player.life.data.get("story",{})
	return "自由人生" if story.is_empty() else "%d:%d"%[story.seed,story.born]
func manifest_words(leg:String)->String:
	if not owns() or rank()<1:return ""
	var l:Array=Supply.LEGS[leg]
	var state:Dictionary=route_feedback(leg)
	return "%s → %s · %s · %d箱"%[Supply.GOODS[l[2]][0],Supply.SITES[l[1]],state.reason,state.qty] if leg in ["milk_out","milk_shop"] else "承运 %s → %s"%[Supply.GOODS[l[2]][0],Supply.SITES[l[1]]]
func delegate(only_leg:="")->void:
	if not present() or not owns() or rank()<1:return
	var f=logistics.supply
	if book.orders.size()>=160:
		for id in book.orders.keys():
			if book.orders[id].stage!="承运中":book.orders.erase(id);break
	if book.orders.size()>=160:return
	for leg in Book.LEGS:
		if not only_leg.is_empty() and leg!=only_leg:continue
		var l:Array=Supply.LEGS[leg]
		var qty:=mini(Supply.available(player.life,l[0],l[2]),l[4])
		if leg in ["milk_out","milk_shop"]:qty=int(f.dispatch_state(leg).claimable)
		if qty<l[3]:continue
		var fee:=8+qty
		if player.life.data.cash<fee:logistics.say("承运成本 ¥%d，资金不足。"%fee);return
		var id:int=Supply.data(player.life,false).get("next",1)
		if not f.start(leg):continue
		# 真正保留的原货单、现有路线和装车NPC才成为合同，不重复生成货或车。
		var row:=Supply.get_shipment(player.life,id)
		if row.is_empty() or not f.active.has(id) or row.leg!=leg:return
		fee=8+int(row.qty)
		player.life.data.cash-=fee;book.spent+=fee
		book.orders[id]={"leg":leg,"qty":row.qty,"fee":fee,"stage":"承运中","earned":0,"owner":career_owner()}
		Progress.mark(player.life,"司机","经营委托",day(),"供货#%d"%id)
		logistics.say("合同 #%d · %s→%s · 成本 ¥%d，实际签收后结算。"%[id,Supply.SITES[l[0]],Supply.SITES[l[1]],fee],6)
		refresh();return
	if only_leg in ["milk_out","milk_shop"]:
		var state:Dictionary=f.dispatch_state(only_leg)
		logistics.say("乳品承运：%s · 源库%d箱，已有运单%d箱。"%[state.reason,state.stock,state.pending])
	else:logistics.say("没有可承运的现货或路线/车辆目前忙。先等真实到货。")
func accepted(id:int)->bool:
	if not owns() or not book.orders.has(id):return false
	var o:Dictionary=book.orders[id]
	var row:=Supply.get_shipment(player.life,id)
	if o.stage!="承运中" or row.get("stage","")!="accepted" or row.leg!=o.leg or row.qty!=o.qty:return false
	var fee:int=18+o.qty*2
	o.stage="已签收";o.earned=fee
	book.done+=1;book.revenue+=fee
	player.life.data.cash+=fee
	# Optional shared economy records the company's outgoing payment, not a second player credit.
	if o.leg in ["milk_out","milk_shop"] and ResourceLoader.exists("res://脚本/奶链市场.gd"):
		var market=load("res://脚本/奶链市场.gd")
		if market.active(player.life):market.external_pay(player.life,"hub",fee,"freight")
	if rank()>=1 and o.get("owner","")==career_owner():Progress.mark(player.life,"司机","团队交付",day(),"供货#%d"%id)
	refresh();return true
func cancelled(id:int)->void:
	if not book.orders.has(id):return
	var o:Dictionary=book.orders[id]
	if o.stage!="承运中":return
	o.stage="已撤销"
	# 原库存由供货调度取消事件返回；费用是已派车成本，不重复退款。
	refresh()
func route_feedback(leg:String)->Dictionary:
	if is_instance_valid(logistics.supply):return logistics.supply.dispatch_state(leg)
	return {"stock":0,"qty":0,"pending":0,"claimable":0,"reason":"尚未开调度"}

func refresh()->void:
	brand.text=Book.NAME if book.company else "货运经营登记"
	panel.text="%s\n实车001：%s | 收入¥%d 成本¥%d\n承运完单 %d"%[Progress.rank_name(player.life,"司机"),"已拥有" if owns() else "待售 ¥%d"%Book.PRICE,book.revenue,book.spent,book.done]
	for i in manifests.size():
		var l:Array=Supply.LEGS[Book.LEGS[i]]
		var qty:=mini(Supply.available(player.life,l[0],l[2]),l[4])
		var leg:String=Book.LEGS[i]
		if leg in ["milk_out","milk_shop"]:
			var st:Dictionary=route_feedback(leg)
			manifests[i].text="%s\n%d / 待%d\n%s"%["厂→园" if leg=="milk_out" else "园→店",st.qty,st.pending,"费%d"% (18+2*st.claimable) if st.claimable>0 else st.reason]
		else:manifests[i].text="%s\n现货%d"%[Supply.GOODS[l[2]][0],qty]
func reset()->void:
	if not is_instance_valid(truck) or not truck.is_node_ready():return
	# A saved accepted/cancelled manifest is authoritative; replay incomplete callback only once.
	for id in book.orders:
		if book.orders[id].stage!="承运中":continue
		var row:=Supply.get_shipment(player.life,id)
		if row.get("stage")=="accepted":accepted(id)
		elif row.get("stage")=="cancelled":cancelled(id)
	if not owns():
		if truck.rider:truck.release()
		truck.park(truck.initial_transform)
		truck.fuel=100;truck.condition=100
	elif truck.rider:
		player.life.data.car=truck.model
		var state:Dictionary=player.life.vehicle(truck.model)
		state.fuel=truck.fuel;state.condition=truck.condition
	refresh()
func _physics_process(dt:float)->void:
	if not is_instance_valid(world) or not is_instance_valid(player):return
	_tick-=dt
	if _tick<=0:
		_tick=.4
		manager.visible=world.in_city and world.day_night.hour>=7 and world.day_night.hour<20 and desk.global_position.distance_to(player.global_position)<70
		if manager.visible:
			manager.pose(PI,0,0,false,false)
			refresh()
