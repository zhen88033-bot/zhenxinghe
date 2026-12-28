extends SceneTree
## 两腿奶链轻测：使用真实路网和运输组件、简化场地无全城楼。初始厂库存明示测试夹具。
const Carry:=preload("res://脚本/搬货.gd")
const Supply:=preload("res://脚本/供货调度.gd")
const B:=preload("res://脚本/供货链账.gd")
const P:=preload("res://脚本/代表职业账.gd")
const D:=preload("res://脚本/司机经营账.gd")
const M:=preload("res://脚本/司机经营.gd")
const Truck:=preload("res://脚本/货运车.gd")
const Street:=preload("res://脚本/街上.gd")
const Network:=preload("res://脚本/路网.gd")
const Depot:=preload("res://脚本/物流园.gd")
class Town extends City:
	func _ready()->void:pass
class World extends Travel:
	func _ready()->void:pass
	func _physics_process(_dt:float)->void:pass
class Hud extends Node3D:
	var atlas=null
	func say(_words:String,_time:=4.5)->void:pass
class Yard extends Node3D:
	var world:Travel
	var player:Player
	var depot:Node3D
	var supply
	func say(_words:String,_time:=4.5)->void:pass
	func _van_words(_t)->String:return ""
	func _van(_t)->void:pass
var failed:=0
func ck(ok:bool,title:String)->void:
	print("通过 " if ok else "失败 ",title)
	if not ok:failed+=1
func _initialize()->void:run.call_deferred()
func step_to(s,j:Dictionary,want:String,n:int)->bool:
	for i in n:
		if j.phase==want:return true
		if not s.active.has(j.id):return false
		if j.phase=="在途":
			j.truck.flow.cross.elapsed+=.2
			j.truck._drive(.2)
		s.tick_job(j,.2)
		if i%8==0:await physics_frame
	print("未达到 ",want," 目前 ",j.phase," 车辆 ",j.truck.at," / ",j.plan.route.goal)
	return false
func run()->void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):quit(2);return
	var c:=Vector3(7497.4,0,-53545.1)
	var w:=World.new();root.add_child(w);w.in_city=true;w._city_at=c;w.city=Town.new();w.add_child(w.city)
	w.day_night=DayNight.new();w.day_night.date=10;w.day_night.hour=11.0
	var p:Player=preload("res://场景/玩家.tscn").instantiate();w.city.add_child(p);w.player=p;p.set_physics_process(false)
	p.life.data.enabled=true;p.life.data.cash=10000;p.can_drive=true
	var ground:=StaticBody3D.new();ground.collision_layer=1;w.city.add_child(ground)
	var cs:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(1600,1,1600);cs.shape=box;ground.add_child(cs);ground.position=Vector3(0,-.5,0)
	var flow:=Street.new();flow.name="街上";w.add_child(flow);flow.set_physics_process(false);flow.world=w;flow.position=-c;flow.setup_network(Network.new())
	var h:=Hud.new();w.add_child(h)
	var f:=Yard.new();w.add_child(f);f.player=p;f.world=w;f.depot=Node3D.new();w.city.add_child(f.depot);f.depot.transform=Depot.SITE
	var s:=Supply.new();w.add_child(s);s.world=w;s.hud=h;s.player=p;s.yard=f.depot;s.position=-c;s.city_origin=c;s.auto=false;s.set_physics_process(false);f.supply=s
	s.planner=Truck.new();s.add_child(s.planner);s.planner.prepare(w,h);s.planner.set_physics_process(false)
	var hub:=Depot.SITE
	var outs:Array=[Vector3(-23,.14,-13.3),Vector3(-15,.14,-8),Vector3(-4,.14,-5),Vector3(-3,.14,1.5)].map(func(x):return c+hub*x)
	var ins:Array=[Vector3(3,.14,1.5),Vector3(2,.14,-6),Vector3(-12,.14,-8),Vector3(-23,.14,-13.3)].map(func(x):return c+hub*x)
	s.make_site("hub",c+hub*Vector3(-27.3,.14,-13.3),c+hub*Vector3(0,.14,3),hub.basis.get_euler().y,outs,ins)
	var gate:=c+Vector3(7261.92,.14,-2524.645)
	s.make_site("c1",gate+Vector3(-5,.0,-3),gate,0,[],[])
	var dest:=Vector3(7640.646,.14,-53534.07)
	s.make_site("f3",dest,dest,0,[],[])
	var m:=M.new();m.setup(f);m.set_physics_process(false);s.driver_business=m
	await physics_frame
	p.global_position=m.desk.to_global(Vector3(0,.1,2));m.confirm()
	for i in 3:
		P.mark(p.life,"司机","装车",11+i,"fixture-load-%d"%i);P.mark(p.life,"司机","真实送达",11+i,"fixture-delivery-%d"%i)
	w.day_night.date=13;m.confirm();ck(m.rank()==1,"真实购车及负责人资格核验")
	var market=null
	var old_freight:=0
	if ResourceLoader.exists("res://脚本/奶链市场.gd"):
		market=load("res://脚本/奶链市场.gd")
		p.life.sync_shops(w.day_night)
		ck(market.active(p.life),"合并版奶链市场已启用")
		old_freight=int(market.finances(p.life,"hub").freight)
	var cash:int=p.life.data.cash;m.delegate("milk_shop");ck(p.life.data.cash==cash and s.active.is_empty(),"无真实货不发单不收费")
	ck(s.dispatch_state("milk_out").claimable==0 and s.dispatch_state("milk_shop").claimable==0,"双腿缺货均拒绝新单")
	# 测试明示初始产成品，不把它冒充实景生产。
	B.deposit(p.life,"c1","milk_box",3,"测试初始厂成品",s.now())
	ck(s.dispatch_state("milk_out").claimable==3 and s.dispatch_state("milk_shop").claimable==0,"仅实际源库三箱可领")
	for leg in ["milk_out","milk_shop"]:
		var spec:Array=B.LEGS[leg]
		p.global_position=m.desk.to_global(Vector3(0,.1,2));await physics_frame
		var id:int=B.data(p.life,false).next
		var cash0:int=p.life.data.cash;m.delegate(leg)
		ck(s.active.has(id) and m.book.orders.has(id) and p.life.data.cash==cash0-11,leg+" 实际合同预留三箱与成本")
		if not s.active.has(id):quit(1);return
		var j:Dictionary=s.active[id];j.truck.set_physics_process(false)
		var identity:int=j.cargo.get_instance_id()
		ck(s.dispatch_state(leg).pending==3 and s.dispatch_state(leg).claimable==0 and not s.start(leg),leg+" 真运单积压拒绝重复领单")
		ck(not m.accepted(id) and not s.accept_job(j,spec[1]),"未送达不能造库存/收入")
		if not await step_to(s,j,"在途",1800):quit(1);return
		ck(j.cargo.get_parent()==j.truck.ride and j.cargo.get_instance_id()==identity,"真实工作人员步行把同一货单装上车")
		p.global_position=s.stations[spec[1]].point-c+Vector3(8,0,9)
		var from:float=j.truck.at
		if not await step_to(s,j,"搬入收发点",14000):quit(1);return
		ck(j.truck.at>from+20 and B.get_shipment(p.life,id).stage=="transit","实际有向路网行驶，尚未入库")
		if not await step_to(s,j,"待验收",1800):quit(1);return
		ck(j.cargo.get_instance_id()==identity,"NPC将同一货物实际搬至终端货架")
		p.global_position=s.stations[spec[1]].point-c+Vector3(0,.1,1.4)
		var before:int=p.life.data.cash
		ck(s.accept_at(spec[1]) and B.available(p.life,spec[1],"milk_box")==3 and p.life.data.cash==before+24,"实体签收才实际库存和运费入账")
		ck(not m.accepted(id) and not s.accept_job(j,spec[1]),"重复签收不能重发工资或库存")
		s.clear_job(j);await physics_frame
	ck(m.completed_contracts()==2 and m.book.revenue==48,"两腿共48实际收入")
	ck(B.available(p.life,"c1","milk_box")==0 and B.available(p.life,"hub","milk_box")==0 and B.available(p.life,"f3","milk_box")==3,"两腿数量守恒")
	m.reset();ck(m.book.revenue==48,"重置不重复支付")
	# Separate manual loading acceptance fixture: existing stock only; no unshipped income.
	p.global_position=m.desk.to_global(Vector3(0,.1,2));await physics_frame
	B.deposit(p.life,"c1","milk_box",1,"人工装货测试初始厂库存",s.now())
	var id:int=B.data(p.life,false).next
	m.delegate("milk_out")
	if not s.active.has(id):quit(1);return
	var manual:Dictionary=s.active[id];manual.truck.set_physics_process(false)
	s.tick_job(manual,2.1)
	p.global_position=manual.worker.position-c+Vector3(0,.1,1.0)
	var same:int=manual.cargo.get_instance_id()
	ck(s.take_from_worker(manual) and not s.load_at_truck(manual),"人工接驳真实持货，远处拒装")
	p.global_position=s.truck_rear(manual)-c+Vector3(0,.1,1.0)
	ck(s.load_at_truck(manual) and manual.cargo.get_instance_id()==same and manual.cargo.get_parent()==manual.truck.ride,"实际货车尾装同一货单")
	ck(B.get_shipment(p.life,id).stage=="transit" and m.book.revenue==48,"人工装车后在途仍无额外收入")
	s.clear_job(manual)
	if market:
		ck(market.finances(p.life,"hub").freight==old_freight+48,"合并版企业对两笔真实运费共支出48，重复或重置均无重复入账")
	ck(D.valid(m.book) and B.valid(B.data(p.life,false)) and P.valid(p.life.data.career_development),"承运/库存/个人职业账合法")
	# 夹具跳过真实整城 ready，因此主动释放这些未挂树的管理对象。
	for n in [w.city.estates,w.city.juniors,w.city.seniors,w.city.tenants,flow.neighborhood,flow.buses,w.day_night]:
		if is_instance_valid(n) and not n.get_parent():n.free()
	w.queue_free();await process_frame
	print("司机承运夹具失败 ",failed)
	quit(1 if failed else 0)
