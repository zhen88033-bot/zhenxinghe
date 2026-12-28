extends "res://工具/供货菜车实景测试.gd"
const Farm:=preload("res://脚本/农场账.gd")
func aim(p: Player,at:Vector3):
	var d: Vector3=(at-p.eye()).normalized()
	p.look_to(atan2(-d.x,-d.z),asin(d.y))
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
	var candidates: Array=w.city.estates.markets.values()
	if candidates.is_empty():
		check(false,"实景没有完成市场选址");quit(1);return
	var place: Dictionary=candidates.reduce(func(a,b):return a if Vector2(a.gx,a.gz).distance_to(Vector2(7613,-2910))<Vector2(b.gx,b.gz).distance_to(Vector2(7613,-2910)) else b)
	var face:=Transform3D(Basis(Vector3.UP,place.gyaw),Vector3(place.gx,0,place.gz))
	print("东篱目标选址 ",place.n," ",face.origin," 送货点 ",unit.destination)
	p.global_position=w.city.to_global(face*Vector3(0,.25,3.5));p.velocity=Vector3.ZERO
	w._surround(true)
	w.city.follow(p.global_position)
	await frames(60)
	var interiors=w.city._details.interiors
	var seller=interiors.sellers
	# 真实门外触发流式市场生成；若先前选中邻街市场，走远的正常清理再对当前门脸进行选择。
	if not interiors.bazaar.is_empty() and interiors.bazaar.place!=place:interiors.close_market()
	var real_face:=face
	for cell in w.city._details.live.values():
		if not cell or not cell.has_meta("markets"):continue
		for candidate in cell.get_meta("markets"):
			if candidate.place==place:
				real_face=candidate.face
	print("实际市场门脸 ",real_face.origin," 玩家 ",w.city.to_local(p.global_position)," 市场 ",interiors.bazaar.get("title","无"))
	p.global_position=w.city.to_global(real_face*Vector3(0,.25,2.5));p.velocity=Vector3.ZERO
	interiors.fast=false
	interiors.select_market(w.city,w.city.to_local(p.global_position))
	await frames(60)
	if not seller.b.is_empty():
		p.global_position=w.city.to_global(seller.b.face*Vector3(0,.22,-2.5));p.velocity=Vector3.ZERO
		await frames(60)
	check(not seller.b.is_empty() and seller.staffed and not seller.stalls.is_empty(),"玩家步入实际东篱菜市，摊主在场")
	if seller.stalls.is_empty():
		quit(1);return
	var stall:Dictionary=seller.stalls[0]
	var bin:Dictionary=stall.bins[0]
	check(bin.local_tomato and bin.pieces[0].left and bin.pieces[3].liang==16 and not bin.pieces[4].left,"实际货格四份，只摆真实已签收番茄")
	if not bin.local_tomato:
		quit(1);return
	p.life.data.enabled=true
	p.life.data.cash=100
	p.life.data.pantry.erase("番茄")
	p.global_position=stall.node.to_global(Vector3(-1.38,.05,.85));p.velocity=Vector3.ZERO
	await frames(10)
	aim(p,stall.node.to_global(bin.pieces[0].xf.origin));await frames(5)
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
	p.life.data.cash=0
	seller._clerk_use(stall)
	check(S.tomatoes(p.life,"f2").size()==4 and not seller.bag.is_empty(),"不足钱没有扣真实批次")
	p.life.data.cash=100
	seller._clerk_use(stall)
	check(p.life.data.cash==100-cost and p.life.data.pantry["番茄"].liang==weight,"既有现金与家用菜篮收到准确重量")
	check(S.tomatoes(p.life,"f2").size()==3 and not S.tomatoes(p.life,"f2").any(func(q):return q.id==picked),"同一身份只售一次")
	check(S.ordinary_veg(p.life,"f2")==8 and S.valid(S.data(p.life,false)),"普通菜未变成番茄，完整保存可验证")
	if "实拍" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
		aim(p,stall.node.to_global(Vector3(-1.38,1.05,-.45)))
		for i in 3:await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/番茄试点实拍.png")
	print("VEG REAL ",total," assertions, failures ",failures)
	quit(1 if failures else 0)
