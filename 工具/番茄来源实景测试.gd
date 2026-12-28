extends "res://工具/供货菜车实景测试.gd"
const Farm:=preload("res://脚本/农场账.gd")
func aim(p: Player,at:Vector3):
	var d: Vector3=(at-p.eye()).normalized()
	p.look_to(atan2(-d.x,-d.z),asin(d.y))
func veg_snapshot(life)->Dictionary:
	var out:Dictionary={"ordinary_stock":0,"ordinary_pending":0,"known":0,"weight":0,"made":0,"used":0}
	for site in ["farm_veg","f1","f2","h"]:
		out.ordinary_stock+=S.ordinary_veg(life,site)
		var tagged:=S.tomatoes(life,site)
		out.known+=tagged.size()
		for row in tagged:out.weight+=row.liang
		var totals:=S.totals(life,site,"veg")
		out.made+=totals.made;out.used+=totals.used
	for row in S.shipments(life):
		if row.leg not in ["veg_farm","veg_market","veg_meal"] or row.stage not in ["reserved","loaded","transit","arrived"]:continue
		var tagged:Array=row.get("tomatoes",[])
		out.ordinary_pending+=row.qty-tagged.size()
		out.known+=tagged.size()
		for tag in tagged:out.weight+=tag.liang
	return out
func run():
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var hud=current_scene.get_node("界面")
	var p:Player=hud.player
	var w:Travel=hud.travel
	hud.day_night.running=false;hud.day_night.date=DayNight.day_of(2026,10,14);hud.day_night.hour=8
	w.arrange(true)
	await frames(30)
	var unit=w.city.units.filter(func(u):return u.trade=="批零" and u.id==1)[0]
	var ch=unit.chain_truck
	unit.set_physics_process(false)
	p.global_position=w.city.to_global(unit.destination+Vector3(10,.3,9));p.velocity=Vector3.ZERO
	w._surround(true)
	await frames(25)
	var tick:=C.now(hud.day_night)
	var pricing:bool="日价验收" in OS.get_cmdline_user_args()
	if pricing:
		# 夹具为前一日真实空货格购买意向；实体点击行为由日价实物轻测另验。
		check(S.tomato_missed(p.life,tick-24) and S.tomato_quote(p.life,tick).sell==440,"前日缺货意向产生次日4.40元/斤")
	var initial:=veg_snapshot(p.life)
	check(Farm.publish_tomatoes(p.life,[3,5,3],"棚","greenhouse_sort",tick) and Farm.publish_tomatoes(p.life,[16],"私田","scale",tick),"两类真实来源生产事件")
	var first:=S.reserve(p.life,"veg_farm",4,"first-to-F1",tick)
	check(S.loaded(p.life,first) and S.depart(p.life,first,tick,tick) and S.arrive(p.life,first,"f1",tick,true) and S.accept(p.life,first,"f1",tick),"第一腿账签收")
	check(S.deposit(p.life,"f1","veg",8,"未知菜源",tick),"混合普通菜源")
	ch._start()
	check(ch.npc_id>0 and is_instance_valid(ch.truck) and is_instance_valid(ch.truck.ride),"NPC实际菜车启动")
	if ch.npc_id<=0:
		quit(1);return
	var id:int=ch.npc_id
	var tr=ch.truck
	var start:float=tr.at
	tr.set_physics_process(false)
	check(S.get_shipment(p.life,id).tomatoes.size()==4 and S.tomatoes(p.life,"f2").is_empty(),"真实批次随在途车辆")
	for i in 1800:
		if ch.npc_id<0:break
		tr.flow.cross.elapsed+=.2
		tr.flow._cells.clear();tr.flow._crowds.clear();tr.flow._near_cars.clear();tr.flow._near_walkers.clear()
		tr._physics_process(.2);ch.tick(.2,false)
		if ch.step=="验收" and S.get_shipment(p.life,id).stage=="arrived":
			check(tr.at>start+200 and S.tomatoes(p.life,"f2").is_empty(),"车真实到站，未签收无货")
			break
		if i%10==0:await physics_frame
	for i in 800:
		if ch.npc_id<0:break
		ch.tick(.2,false)
		if i%10==0:await physics_frame
	check(S.get_shipment(p.life,id).stage=="accepted" and S.tomatoes(p.life,"f2").size()==4,"工作人员实卸完成")
	var f2=w.city.units.filter(func(u):return u.trade=="批零" and u.id==2)[0]
	var seller=f2.tomato_seller
	check(is_instance_valid(seller) and seller.dedicated,"真实F2唯一常驻番茄专摊")
	if not is_instance_valid(seller):
		quit(1);return
	print("东篱专摊实际坐标 ",seller.b.face.origin," F2收发点 ",unit.destination)
	p.global_position=seller.root.to_global(Vector3(-1.38,.06,2.3));p.velocity=Vector3.ZERO
	w._surround(true)
	w.city.follow(p.global_position)
	await frames(60)
	check(seller.staffed and not seller.stalls.is_empty(),"实际送货市场旁摊主开摊")
	if not seller.staffed:
		quit(1);return
	# 从真实通道走向货台，真正 CharacterBody3D 碰撞运动，而非传送到柜台。
	var start_walk:Vector3=p.global_position
	var walk_dir:Vector3=-seller.root.global_basis.z.normalized()
	p.set_physics_process(false)
	for i in 30:
		p.velocity=walk_dir*2.3
		p.move_and_slide()
		await physics_frame
	p.velocity=Vector3.ZERO
	p.set_physics_process(true)
	check(p.global_position.distance_to(start_walk)>.8 and seller.root.to_local(p.global_position).z<1.5,"玩家实际通过通道走到专摊")
	await frames(6)
	var stall:Dictionary=seller.stalls[0]
	var bin:Dictionary=stall.bins[0]
	check(bin.local_tomato and bin.pieces[0].left and bin.pieces[3].liang==16 and not bin.pieces[4].left,"实际货格四份，只摆真实已签收番茄")
	if pricing:check(is_equal_approx(bin.good[1],4.4) and bin.tag.text.contains("4.4"),"东篱真实专摊显示日价")
	if not bin.local_tomato:
		quit(1);return
	p.life.data.enabled=true
	p.life.data.cash=100
	p.life.data.pantry.erase("番茄")
	await frames(10)
	aim(p,stall.node.to_global(bin.pieces[3 if pricing else 0].xf.origin));await frames(5)
	var j:int=seller._aimed(stall,bin)
	if j<0:
		check(false,"实体货格无可选择番茄")
		quit(1);return
	var weight:int=bin.pieces[j].liang
	var picked:String=bin.pieces[j].tomato
	var target_ok:bool=p.target!=null and p.target.has_method("prompt") and p.target.prompt().contains("星兜沟")
	check(target_ok,"货台实体视线交互")
	if target_ok:p.target.use()
	else:seller._bin_use(stall,bin)
	if seller.bag.is_empty():
		check(false,"实体货格未拿到袋子")
		quit(1);return
	check(seller.bag.items.size()==1 and S.tomatoes(p.life,"f2").size()==4,"实物拿进袋保留账库存")
	seller._refund("")
	check(S.tomatoes(p.life,"f2").size()==4 and bin.pieces[j].left,"退放货物恢复货格")
	seller._bin_use(stall,bin)
	seller._scale_use(stall);seller._weigh(1.2)
	var cost:int=seller.total()
	if pricing:check(weight==16 and cost==7 and cost==maxi(1,floori(weight*4.4/10.0+0.001)),"16两私田番茄按4.40日价实际报价7元（原价6元）")
	p.life.data.cash=0
	seller._clerk_use(stall)
	check(S.tomatoes(p.life,"f2").size()==4 and not seller.bag.is_empty(),"不足钱没有扣真实批次")
	p.life.data.cash=100
	seller._clerk_use(stall)
	check(p.life.data.cash==100-cost and p.life.data.pantry["番茄"].liang==weight,"既有现金与家用菜篮收到准确重量")
	check(S.tomatoes(p.life,"f2").size()==3 and not S.tomatoes(p.life,"f2").any(func(q):return q.id==picked),"同一身份只售一次")
	var final:=veg_snapshot(p.life)
	var ordinary_new:int=final.made-initial.made-4
	var ordinary_used:int=final.used-initial.used-1
	var initial_ordinary:int=initial.ordinary_stock+initial.ordinary_pending
	print("普通菜守恒：原库存 ",initial.ordinary_stock," 原在途 ",initial.ordinary_pending," 新实际产量 ",ordinary_new," 当前库存 ",final.ordinary_stock," 当前在途 ",final.ordinary_pending," 当前消耗 ",ordinary_used," 东篱未标来源 ",S.ordinary_veg(p.life,"f2"))
	check(ordinary_new>=8 and ordinary_used>=0 and initial_ordinary+ordinary_new==final.ordinary_stock+final.ordinary_pending+ordinary_used,"普通菜在库+在途+消耗守恒，不变成番茄")
	print("来源番茄：实际原份数 ",initial.known+4," 现有份数 ",final.known," 原重量 ",initial.weight+27," 已支付重量 ",weight," 现有重量 ",final.weight)
	check(final.known==initial.known+3 and final.weight+weight==initial.weight+27,"番茄身份及全链两数守恒")
	check(S.valid(S.data(p.life,false)),"独立统一供货存档验证")
	if pricing:
		var market:=S.tomato_quote(p.life,tick)
		print("日价真实售出重量 ",market.today.sold," 真实实际到货 ",market.today.arrived," 现金支付 ",cost)
		check(market.today.sold==weight and market.today.arrived==27 and market.sell==440,"实际钱款售出一次，日内价与到货重量一致")
	if "实拍" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
		aim(p,stall.node.to_global(Vector3(-1.38,1.05,-.45)))
		for i in 3:await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/番茄试点实拍.png")
	print("VEG REAL ",total," assertions, failures ",failures)
	quit(1 if failures else 0)
