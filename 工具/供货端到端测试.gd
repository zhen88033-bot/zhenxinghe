extends "res://工具/供货运输测试.gd"
## 端到端实景：不 deposit 任何货物，实际 C2工序/栈板→真实两次货运→F3收银员实际售出。
const Hall:=preload("res://脚本/厂房内景.gd")
const Crew:=preload("res://脚本/制造班组.gd")
const Retail:=preload("res://脚本/供货零售.gd")
func route_actual(leg_id:String,qty:int)->bool:
	var leg:Array=Book.LEGS[leg_id]
	await place(s.stations[leg[0]].point+Vector3(0,.18,1.1))
	if not s.start(leg_id):
		check(false,leg_id+" actual dispatch")
		return false
	var j:Dictionary={}
	for candidate in s.active.values():
		if Book.get_shipment(p.life,candidate.id).leg==leg_id: j=candidate;break
	if j.is_empty(): check(false,leg_id+" manifest exists");return false
	var id:int=j.id
	var identity:int=j.cargo.get_instance_id()
	check(Book.get_shipment(p.life,id).qty==qty and Book.available(p.life,leg[0],leg[2])==0,leg_id+" source deducted exactly")
	if not await advance_job(j,"在途",1800):
		check(false,leg_id+" worker loads real truck");return false
	check(j.cargo.get_parent()==j.truck.ride and j.cargo.get_instance_id()==identity,leg_id+" one physical cargo in truck")
	var at:float=j.truck.at
	if not await advance_job(j,"搬入收发点",7000):
		check(false,leg_id+" truck reaches destination");return false
	check(j.truck.at>at+10 and Book.available(p.life,leg[1],leg[2])==0,leg_id+" actual road movement, arrival not yet inventory")
	if not await advance_job(j,"待验收",1800):
		check(false,leg_id+" real unloading");return false
	await place(s.stations[leg[1]].point+Vector3(0,.17,1.0))
	var accepted:bool=s.accept_at(leg[1])
	check(accepted and Book.available(p.life,leg[1],leg[2])==qty and j.cargo.get_instance_id()==identity,leg_id+" one accepted cargo, real receipt")
	if s.active.has(id):s.clear_job(j)
	return accepted
func run()->void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await frames(10)
	hud=current_scene.get_node("界面")
	world=hud.travel
	p=world.player
	s=hud.freight.supply
	s.auto=false
	hud.freight.auto=false
	world.arrange(true)
	world.day_night.running=false
	world.day_night.hour=11.0
	p.life.data.enabled=true
	await frames(12)
	var factory=world.city.units.filter(func(u):return String(u.name)==Book.SITES.c2)[0]
	p.global_position=factory.to_global(Vector3(-2,Hall.F,-23))
	p.velocity=Vector3.ZERO
	factory.finish_now()
	await frames(6)
	factory.post.reset()
	factory.orders.reset()
	factory.orders.chat=999.0
	var c:Crew=factory.crew
	c.setup()
	for worker in c.crew:worker.chat=999.0
	check(Book.available(p.life,"c2","food")==0,"new factory has no commercial food inventory")
	for i in 3:c._commit("备料",factory)
	for i in 8:
		c._commit("加工",factory)
		c._commit("质检",factory)
		c._commit("装箱",factory)
	check(c.commercial.boxes==8 and Book.available(p.life,"c2","food")==0,"actual processed/inspected/packed batches not yet in warehouse")
	for i in 8:
		if c.reserve(1)!=1: check(false,"physical handoff failed");quit(1);return
		c.handed()
		factory.stack+=1
	check(factory.stack==8 and c.commercial.stack==8,"physical pallet contains eight packages")
	# 同一实体码板由真实叉车移到仓位，而不直接写账。
	var moved:=false
	for i in 60*30:
		await physics_frame
		if factory.pallet.position.distance_to(Hall.PALLET)>.5:moved=true
		if Book.available(p.life,"c2","food")==8:break
	check(moved and Book.available(p.life,"c2","food")==8 and int(Book.totals(p.life,"c2","food").made)==8,"actual forklift stocked eight food packs")
	if Book.available(p.life,"c2","food")!=8:quit(1);return
	p.life.sync_shops(world.day_night)
	# 仅测试准备旧架剩余空间，不直接制造任何canonical货物。
	var store:Dictionary=p.life.data.shops.stores.x01
	store.stock["零食"]=0
	if not await route_actual("food_out",8):quit(1);return
	if not await route_actual("food_shop",8):quit(1);return
	var shop=world.city.units.filter(func(u):return u.trade=="批零" and u.id==3)[0]
	p.global_position=shop.to_global(Vector3(0,.3,4))
	p.velocity=Vector3.ZERO
	await frames(35)
	var prior:=int(Book.totals(p.life,"f3","food").used)
	shop.chain_service("篮单结算")
	var used:=int(Book.totals(p.life,"f3","food").used)
	check(used>prior and Book.available(p.life,"f3","food")+used==8,"real checkout consumes only arrived factory goods")
	check(Book.available(p.life,"c2","food")==0 and Book.available(p.life,"hub","food")==0 and Retail.valid_store(store,"x01"),"all three industries agree, no duplicate stock")
	check(Book.valid(Book.data(p.life,false)),"end-to-end save ledger valid")
	var board=hud.freight.depot.get_node_or_null("十链供货观察牌")
	check(board!=null,"physical ten-chain observation board installed")
	if board:
		board._refresh()
		check(board.rows[6].text.contains("已用 %d"%used),"board displays real terminal use")
	check(Saves.save_game(current_scene,world.dream,world),"actual cross-industry game save")
	print("C2→物流园→F3真实供货端到端 ",passed," passed / failure ",failed)
	quit(1 if failed else 0)
