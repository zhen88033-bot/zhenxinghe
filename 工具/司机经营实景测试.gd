extends "res://工具/供货运输测试.gd"
## 真实主场景、实际驾驶和货运路线。职级前置测试夹具只用于解锁经营端，不冒充玩家开完整趟。
const M:=preload("res://脚本/司机经营.gd")
const P:=preload("res://脚本/代表职业账.gd")
const D:=preload("res://脚本/司机经营账.gd")
const Depot:=preload("res://脚本/物流园.gd")
func scene_put(n:Node3D,v:Vector3)->void:
	p.global_position=n.to_global(v);p.velocity=Vector3.ZERO
	world._surround(true);await frames(8)
func registered_job(f,m,sku:String,qty:int,stamp:String)->bool:
	# 测试模拟来自已经交给真实物流园的生产货。货运全过程不直接改运输状态。
	if not Book.deposit(p.life,"hub",sku,qty,stamp,s.now()):return false
	await scene_put(m.desk,Vector3(0,.1,2))
	var before:int=p.life.data.cash
	var id:int=Book.data(p.life,false).next
	m.delegate()
	check(m.book.orders.has(id) and s.active.has(id),"实际经营台登记已有库存及货车")
	if not s.active.has(id):return false
	var j:Dictionary=s.active[id]
	var row:Dictionary=Book.get_shipment(p.life,id)
	var ident:int=j.cargo.get_instance_id()
	check(row.qty==qty and Book.available(p.life,"hub",sku)==0 and p.life.data.cash==before-8-qty,"准确预留原货与实际承运成本")
	check(not m.accepted(id) and not s.accept_job(j,"f3"),"未运输不能结算或入库")
	if not await advance_job(j,"在途",1800):return false
	check(j.cargo.get_parent()==j.truck.ride and j.cargo.get_instance_id()==ident,"同一实物货单被NPC搬上货车")
	check(j.labels.any(func(l):return l.text.contains("承运") or l.text.contains(D.NAME)),"真实货车显示独立承运身份")
	var travel_at:float=j.truck.at
	if not await advance_job(j,"搬入收发点",4500):return false
	check(j.truck.at>travel_at+20 and Book.get_shipment(p.life,id).stage=="transit","真实路网开到店外尚未入库")
	if not await advance_job(j,"待验收",1800):return false
	check(j.cargo.get_instance_id()==ident and Book.get_shipment(p.life,id).stage=="arrived","NPC实际步行卸货到货架")
	var old:int=Book.totals(p.life,"f3",sku).accepted
	await place(s.stations.f3.point+Vector3(0,.14,1.0))
	var cash:int=p.life.data.cash
	check(s.accept_at("f3") and Book.totals(p.life,"f3",sku).accepted==old+qty,"原供货站验收，数量一次入库")
	check(m.book.orders[id].stage=="已签收" and p.life.data.cash==cash+18+qty*2,"真实验收后合同支付一次")
	check(not m.accepted(id) and not s.accept_job(j,"f3"),"重复验收/重复收入被拒绝")
	if s.active.has(id):s.clear_job(j)
	return true
func run()->void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):quit(2);return
	change_scene_to_file("res://场景/主场景.tscn");await scene_changed;await frames(10)
	hud=current_scene.get_node("界面");world=hud.travel;p=world.player
	var f=hud.freight;s=f.supply;s.auto=false;f.auto=false
	world.arrange(true);world.day_night.running=false;world.day_night.date=10;world.day_night.hour=11.0
	p.life.data.enabled=true;p.life.data.cash=10000;p.can_drive=true
	await frames(12)
	var m=f.driver_business
	check(m!=null and m.truck!=f.depot.van and m.truck.get_node("车架/车身").mesh!=null,"主场景自营实车与原公车独立")
	await scene_put(m.desk,Vector3(0,.15,2))
	m.confirm();check(m.owns() and p.life.data.cash==10000-D.PRICE,"真实园区登记台购买独立车辆")
	for id in f.STREET:
		for i in f.shop(id).stock:f.shop(id).stock[i]=0
	await scene_put(f.depot,Vector3(21.7,Depot.TOP+.1,-28.4))
	f.ask_dispatcher();check(not f.job.is_empty() and f.delivery_van()==m.truck,"原G1调度指定已购实体车，仍保留老游戏流程")
	if f.job.is_empty():quit(1);return
	while not f.job.pallet.is_empty():
		await scene_put(f.depot,Depot.PALLET+Vector3(0,.1,1.5));f._from_pallet()
		check(f.carry.held.get("kind","")=="送货","真实箱子可搬取")
		await scene_put(m.truck.get_node("车架"),Vector3(-4.3,.1,0));f._van(f.depot.van)
		check(f.carry.held.get("kind","")=="送货","不能装到另一辆车")
		f._van(m.truck)
		if f.carry.held:quit(1);return
	check(f.job.aboard.size()>=2 and P.row(p.life,"司机").counts.get("装车",0)==f.job.left.size(),"每个实际装齐目的地只计一次装车")
	var a:int=P.row(p.life,"司机").counts.get("装车",0)
	f._van(m.truck);f._van(m.truck)
	check(P.row(p.life,"司机").counts.get("装车",0)==a,"反复卸装同箱不刷职业证据")
	m.truck.mount(p,false);await frames(12)
	var from:Vector3=m.truck.global_position
	p.touch_keys[KEY_W]=1.0;await frames(180);p.touch_keys.clear()
	check(m.truck.global_position.distance_to(from)>2 and f.job.journey>2,"本人实际驾驶里程传入职业证据")
	m.truck.speed=0;m.truck.release();await frames(10)
	var old_journey:float=f.job.journey
	var id:String=f.job.left.keys()[0]
	m.truck.global_position=f.street.to_global(f.door(id))+Vector3(0,4,0)
	await frames(10)
	check(absf(f.job.journey-old_journey)<.5,"直接放车到目标不伪造驾驶里程")
	f._drop_job();m.truck.park(m.truck.initial_transform)
	# 此处只为覆盖长期经营阶段使用明确的历史业绩夹具，实际运输见下三条合同。
	for i in 3:
		P.mark(p.life,"司机","装车",11+i,"fixture-load-%d"%i)
		P.mark(p.life,"司机","真实送达",11+i,"fixture-delivery-%d"%i)
	world.day_night.date=13
	await scene_put(m.desk,Vector3(0,.1,2));m.confirm();check(m.rank()==1,"真实负责人核验资格后升为独立车主")
	var before:int=p.life.data.cash
	m.delegate();check(p.life.data.cash==before and m.book.orders.is_empty(),"无源库存不可虚构委托或收费")
	for i in 3:
		world.day_night.date=14+i
		if not await registered_job(f,m,"milk_box",2,"fixture-existing-yard-%d"%i):check(false,"实际公司承运闭环%d"%i);quit(1);return
	check(m.book.done==3 and P.row(p.life,"司机").counts.get("团队交付",0)==3,"三个实际运输交付计一次各自职业证据")
	check(m.rank()==1 and not m.book.company,"公司不是自动赠送称号")
	await scene_put(m.desk,Vector3(0,.1,2));m.confirm()
	check(m.rank()==2 and m.book.company and m.brand.text==D.NAME,"负责人确认公司实体经营台与实际业务资格")
	check(D.valid(m.book) and P.valid(p.life.data.career_development),"实际长期账通过存档校验")
	check(Saves.save_game(current_scene,world.dream,world),"真实游戏保存已拥有车辆及经营业务")
	var keep:Dictionary=m.book.duplicate(true)
	p.life.data.logistics={};m.reset();check(not m.owns(),"换档撤回资产权限")
	var err:String=Saves.restore(current_scene,world.dream,world)
	await frames(10)
	check(err=="已读取存档" and m.owns() and m.book==keep and m.rank()==2,"真实读档恢复所有权、收入费用及公司里程碑")
	print("司机经营主场景通过 ",passed," 失败 ",failed)
	quit(1 if failed else 0)
