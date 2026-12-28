extends "res://工具/供货运输测试.gd"
## 实际主场景：以明示夹具初始厂库存测试运输，生产工序由独立 C1 专项验收。
const Driver:=preload("res://脚本/司机经营账.gd")
const Progress:=preload("res://脚本/代表职业账.gd")
var company
func desk_position()->void:
	p.global_position=company.desk.to_global(Vector3(0,.15,2))
	p.velocity=Vector3.ZERO
	world._surround(true)
	await frames(10)
func load_actual(j:Dictionary)->bool:
	if j.leg!="milk_out":return await advance_job(j,"在途",1800)
	# On a blocked industrial footpath, the player can take the real load explicitly.
	# Preserve the genuine cargo, vehicle, source reservation and actual physical proximity.
	s.set_physics_process(false);j.truck.set_physics_process(false)
	for i in 1800:
		if not s.active.has(j.id) or j.phase in ["在途","装货受阻"]:break
		s.tick_job(j,.2)
		if i%8==0:await physics_frame
	if not s.active.has(j.id):return false
	if j.phase=="装货受阻":
		print("C1实际步行动线受阻，使用实体人工接驳，不伪造NPC运输")
		await place(j.worker.position+Vector3(0,.12,1.1))
		if not s.take_from_worker(j):return false
		check(not s.load_at_truck(j),"远处不能把手中货单装车")
		await place(s.truck_rear(j)+Vector3(0,.1,1.0))
		if not s.load_at_truck(j):return false
		check(j.cargo.get_parent()==j.truck.ride,"实际车尾人工接驳同一实体")
	else:check(j.phase=="在途","C1 NPC已完成实际装车")
	s.set_physics_process(true);j.truck.set_physics_process(true)
	return j.phase=="在途"
func haul(leg:String,qty:int)->bool:
	var spec:Array=Book.LEGS[leg]
	await desk_position()
	var before:int=p.life.data.cash
	var id:int=Book.data(p.life,false).get("next",1)
	company.delegate(leg)
	if not s.active.has(id):
		check(false,leg+" 实体经营台领单 "+str(s.dispatch_state(leg)))
		return false
	var j:Dictionary=s.active[id]
	var identity:int=j.cargo.get_instance_id()
	check(Book.get_shipment(p.life,id).qty==qty and p.life.data.cash==before-8-qty and company.book.orders[id].qty==qty,leg+" 实货数量与承运成本")
	check(s.dispatch_state(leg).pending==qty and s.dispatch_state(leg).claimable==0 and not s.start(leg),leg+" 积压不可重复接单")
	check(not company.accepted(id) and not s.accept_job(j,spec[1]),leg+" 未到站拒绝结算")
	await place(s.stations[spec[0]].point+Vector3(8,.12,9.0))
	if not await load_actual(j):check(false,leg+" 装车失败");return false
	check(j.cargo.get_parent()==j.truck.ride and identity==j.cargo.get_instance_id(),leg+" 同一实物货单装车")
	var at:float=j.truck.at
	if not await advance_job(j,"搬入收发点",10000):check(false,leg+" 实际线路未到");return false
	check(j.truck.at>at+10 and Book.get_shipment(p.life,id).stage=="transit" and Book.available(p.life,spec[1],spec[2])==0,leg+" 真实行驶且路边到车不入库")
	await place(s.rack_front(spec[1])+Vector3(8,.12,9.0))
	if not await advance_job(j,"待验收",1800):check(false,leg+" 实物卸载失败");return false
	check(Book.get_shipment(p.life,id).stage=="arrived" and not company.accepted(id),leg+" 入收发台仍未付款")
	await place(s.stations[spec[1]].point+Vector3(0,.12,1.0))
	var cash:int=p.life.data.cash
	check(identity==j.cargo.get_instance_id() and s.accept_at(spec[1]),leg+" 同一货单现场签收")
	check(Book.available(p.life,spec[1],spec[2])==qty and p.life.data.cash==cash+18+2*qty and company.book.orders[id].earned==18+2*qty,leg+" 真实数量及运费一次入账")
	check(not company.accepted(id) and not s.accept_job(j,spec[1]),leg+" 重复拒收")
	s.clear_job(j)
	await frames(10)
	return true
func run()->void:
	if not OS.has_environment("DREAM_TEST"):quit(2);return
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await frames(10)
	hud=current_scene.get_node("界面");world=hud.travel;p=world.player;s=hud.freight.supply
	s.auto=false;hud.freight.auto=false;world.arrange(true)
	world.day_night.running=false;world.day_night.date=10;world.day_night.hour=11
	p.life.data.enabled=true;p.life.data.cash=10000;p.can_drive=true
	company=hud.freight.driver_business
	await frames(12)
	await desk_position()
	company.confirm()
	for i in 3:
		Progress.mark(p.life,"司机","装车",11+i,"milk-fixture-load-%d"%i)
		Progress.mark(p.life,"司机","真实送达",11+i,"milk-fixture-delivery-%d"%i)
	world.day_night.date=13
	await desk_position()
	company.confirm()
	check(company.rank()==1,"经营者现场确认")
	var cash:int=p.life.data.cash
	company.delegate("milk_out");company.delegate("milk_shop")
	check(s.active.is_empty() and p.life.data.cash==cash and s.dispatch_state("milk_out").reason=="缺货" and s.dispatch_state("milk_shop").claimable==0,"零库存双腿均无新单、无费")
	# 明示测试初始成品库存。不是生产事件的验收；由 C1 生产专项覆盖实物工序。
	check(Book.deposit(p.life,"c1","milk_box",3,"运输测试初始厂库存",s.now()),"初始夹具三箱上限")
	check(s.dispatch_state("milk_out").claimable==3 and s.dispatch_state("milk_shop").claimable==0,"少产三箱只可接厂腿三箱")
	if not await haul("milk_out",3):quit(1);return
	check(s.dispatch_state("milk_shop").claimable==3 and s.dispatch_state("milk_out").claimable==0,"厂腿卸货才有下游运单")
	if not await haul("milk_shop",3):quit(1);return
	check(Book.available(p.life,"c1","milk_box")==0 and Book.available(p.life,"hub","milk_box")==0 and Book.available(p.life,"f3","milk_box")==3,"两腿数量守恒")
	check(company.book.done==2 and company.book.revenue==48,"两条实际承运单合计48元收入")
	check(Driver.valid(company.book) and Book.valid(Book.data(p.life,false)),"司机及统一账兼容")
	company.reset();check(company.book.revenue==48,"恢复不重复运费")
	print("乳品双腿实景运输 ",passed," 通过，失败 ",failed)
	quit(1 if failed else 0)
