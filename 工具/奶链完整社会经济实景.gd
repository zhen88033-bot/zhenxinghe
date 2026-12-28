extends "res://工具/乳品承运端到端测试.gd"
## 单一真实主场景/同一档：农场原有班组挤奶→已知原奶车路线→C1原工序+叉车→实际两段卡车→便利店实体货架→居民/玩家消费、价格、资金。
## 不用 Supply.deposit 测试夹具造牛奶；只准备正常工牌、货架容量和测试居民身份。
const Farm:=preload("res://脚本/农场账.gd")
const Hall:=preload("res://脚本/厂房内景.gd")
const M:=preload("res://脚本/奶链市场.gd")
const Npc:=preload("res://脚本/NPC人生账.gd")
const Chain:=preload("res://脚本/供货零售.gd")
const Stores:=preload("res://脚本/店铺经营.gd")
func focus(node:Node3D,at:Vector3)->bool:
	p.global_position=at;p.velocity=Vector3.ZERO
	world._surround(true);await frames(3)
	var pos:Vector3=node.global_position+Vector3.UP*.45
	var d:Vector3=(pos-p.eye()).normalized()
	p.look_to(atan2(-d.x,-d.z),asin(d.y));await frames(3)
	p._find_target()
	if p.target!=node:print("实际命中 ",p.target," 目标 ",node);return false
	p.target.use();return true
func run()->void:
	if OS.get_environment("DREAM_TEST")!="1" or not OS.get_user_data_dir().contains("/.godot/test/"):quit(2);return
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed;await frames(10)
	hud=current_scene.get_node("界面");world=hud.travel;p=world.player;s=hud.freight.supply
	s.auto=false;hud.freight.auto=false;world.arrange(true)
	world.day_night.running=false;world.day_night.hour=10.0
	p.life.data.enabled=true;p.life.data.cash=10000;p.can_drive=true
	var day:int=world.day_night.date
	p.life.sync_shops(world.day_night)
	company=hud.freight.driver_business
	await frames(12);await desk_position();company.confirm()
	# 明示原司机晋升夹具；货源和收入不能由夹具生成。
	for i in 3:
		Progress.mark(p.life,"司机","装车",day+1+i,"market-fixture-load-%d"%i)
		Progress.mark(p.life,"司机","真实送达",day+1+i,"market-fixture-drop-%d"%i)
	day+=3;world.day_night.date=day
	await desk_position();company.confirm()
	check(company.rank()==1,"实体经营台确认资格")
	var life=p.life
	var street=world.city.get_node("星华商业街")
	var shelf=street.shopping.milk_shelf
	p.life.sync_shops(world.day_night);street.sync()
	var store:Dictionary=life.data.shops.stores.x01
	store.stock["饮料"]=2
	var idle_cash:int=life.data.cash
	check(M.milk_available(life)==0 and s.dispatch_state("milk_out").claimable==0 and s.dispatch_state("milk_shop").claimable==0,"缺奶且没有成品，没有虚假货运需求")
	var quote0:int=M.quote(life,day,"milk")
	p.global_position=shelf.to_global(Vector3(0,.05,1.4));p.velocity=Vector3.ZERO
	world._surround(true);await frames(25)
	check(await focus(shelf.points[0],shelf.points[0].global_position+shelf.global_basis.z*.75-Vector3.UP*.7),"缺货实体冷柜选择")
	check(await focus(shelf.payment,shelf.payment.global_position+shelf.global_basis.z*.75-Vector3.UP*.04),"缺货仍可真实询价后确认")
	check(life.data.cash==idle_cash and M.state(life).today.missed>=1,"缺货无销量无扣款")
	# 真正使用既有班组挤奶及罐车链。已知原奶车离屏路线到期后实际签收；未到时不入库。
	var got:int=Farm.crew_milk(life,day,"早奶",6)
	var milk:Dictionary=Farm.book(life).milk
	var kg:int=roundi(milk.tank)
	check(got==6 and kg>=48 and kg<=84,"真实六头奶牛本轮产奶")
	var tick:int=day*24+10
	var raw_id:int=Farm.milk_ship(life,day*2,tick,tick+2,milk.tank,false)
	check(raw_id>0 and milk.tank==0 and Book.available(life,"c1","milk_raw")==0,"原奶罐装发运，未到不入厂")
	Farm.milk_arrivals(life,tick+1,false)
	check(Book.available(life,"c1","milk_raw")==0,"实际路线未到拒绝入厂")
	Farm.milk_arrivals(life,tick+2,false)
	var at_gate:=Farm.milk_at_gate(life,tick+2)
	check(not at_gate.is_empty() and Farm.milk_taken(life,at_gate,tick+2) and Book.available(life,"c1","milk_raw")==kg,"原收奶流程实际验收同一批次")
	world.day_night.hour=12
	var factory=world.city.units.filter(func(u):return String(u.name)==Book.SITES.c1)[0]
	p.global_position=factory.to_global(Vector3(-2,Hall.F,-23));p.velocity=Vector3.ZERO
	factory.finish_now();await frames(8)
	factory.post.reset();factory.orders.reset();factory.orders.chat=999.0
	var crew=factory.crew
	crew.setup()
	for worker in crew.crew:worker.chat=999.0
	check(Book.available(life,"c1","milk_box")==0,"工厂尚无成品")
	# 调用真实既有岗位工序完成同一批，不手改统一货账；实物码板交给实际叉车。
	for i in 3:crew._commit("备料",factory)
	for i in floori(kg/12.0):
		crew._commit("加工",factory);crew._commit("质检",factory);crew._commit("装箱",factory)
	var count:int=crew.commercial.boxes
	check(count>0 and count<=floori(kg/12.0) and Book.available(life,"c1","milk_box")==0,"真原料加工质检装箱，未入仓不算成品")
	if count<=0:quit(1);return
	for i in count:
		if crew.reserve(1)!=1:check(false,"实际箱交接失败");quit(1);return
		crew.handed();factory.stack+=1
	var moved:=false
	for i in 60*40:
		await physics_frame
		if factory.pallet.position.distance_to(Hall.PALLET)>.5:moved=true
		if Book.available(life,"c1","milk_box")==count:break
	check(moved and Book.available(life,"c1","milk_box")==count,"真实叉车搬入实物尾板才入仓")
	if Book.available(life,"c1","milk_box")!=count:quit(1);return
	if not await haul("milk_out",count):quit(1);return
	if not await haul("milk_shop",count):quit(1);return
	p.life.sync_shops(world.day_night)
	Chain.bridge(life,life.data.shops,"x01",Stores.SHOPS.x01.goods,s.now())
	shelf.refresh()
	check(M.milk_available(life)==count,"实际两腿卸货后的同批次上架")
	var before:int=life.data.cash
	p.global_position=shelf.to_global(Vector3(0,.10,1.4));p.velocity=Vector3.ZERO;world._surround(true);await frames(25)
	check(await focus(shelf.points[0],shelf.points[0].global_position+shelf.global_basis.z*.75-Vector3.UP*.7),"准星真实选择已到货牛奶")
	check(await focus(shelf.payment,shelf.payment.global_position+shelf.global_basis.z*.75-Vector3.UP*.04),"实际柜台确认付款")
	check(life.data.cash==before-quote0 and M.milk_available(life)==count-1 and Book.totals(life,"f3","milk_box").used>=1,"玩家现钱、牛奶、卖家交易一次")
	var f:=M.finances(life,"factory");var hub:=M.finances(life,"hub");var farm:=M.finances(life,"farm")
	check(farm.received>0 and f.goods_in==farm.received and f.goods_out==hub.goods_in and hub.freight==company.book.revenue and hub.goods_out==count*3,"实际企业货款与运费和真实订单一致")
	day+=1;world.day_night.date=day;M.tick(life,day)
	check(M.quote(life,day,"milk")<=quote0,"恢复真实销量库存后，日度报价不继续上涨")
	check(Book.valid(Book.data(life,false)) and M.valid(M.state(life)) and Stores.valid(life.data.shops),"同一世界完整实际供应链和资金账可保存")
	print("完整奶链实际社会经济 ",passed," 通过，失败 ",failed)
	quit(1 if failed else 0)
