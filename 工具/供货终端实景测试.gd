extends "res://工具/批零测试.gd"
const Retail := preload("res://脚本/供货零售.gd")
const E := preload("res://脚本/店铺经营.gd")
func receipt(leg: String,n: int) -> void:
	var tick:=Retail.now(ui.day_night)
	var r:Array=Supply.LEGS[leg]
	check(Supply.deposit(p.life,r[0],r[2],n,"实际验收测试源"+leg,tick),"源库存 "+leg)
	var id:=Supply.reserve(p.life,leg,n,"实际验收测试运单"+leg,tick)
	check(id>0 and Supply.loaded(p.life,id) and Supply.depart(p.life,id,tick,tick+1) and Supply.arrive(p.life,id,r[1],tick,true) and Supply.accept(p.life,id,r[1],tick),"测试送到终端 "+leg)
func after_retail() -> void:
	ui.day_night.hour=12
	p.life.data.enabled=true
	p.life.sync_shops(ui.day_night)
	var f3=ui.travel.city.units.filter(func(u):return u.trade=="批零" and u.id==3)[0]
	var f4=ui.travel.city.units.filter(func(u):return u.trade=="批零" and u.id==4)[0]
	var r:Dictionary=p.life.data.shops.stores.x01
	r.stock["饮料"]=10;r.stock["零食"]=12
	receipt("milk_shop",4);receipt("food_shop",4)
	p.global_position=f3.to_global(Vector3(0,.3,4));p.velocity=Vector3.ZERO
	await frames(40)
	f3.chain_service("篮单结算")
	check(Supply.totals(p.life,"f3","milk_box").used>=1 and Supply.totals(p.life,"f3","food").used>=1,"F3现场篮单扣真实奶和食品")
	check(Retail.valid_store(r,"x01"),"F3签收库存守恒")
	receipt("clothes_shop",4)
	p.global_position=f4.to_global(Vector3(0,.3,4));p.velocity=Vector3.ZERO
	await frames(40)
	if f4.owned():
		var old:int=Supply.available(p.life,"f4","clothes")
		check(f4.sell() and Supply.available(p.life,"f4","clothes")==old-1,"F4自营真实服装交货")
	else:
		f4.chain_service("搭配试穿")
		check(Supply.totals(p.life,"f4","clothes").used>=1,"F4现场真实服装交货")
	receipt("veg_meal",3);receipt("fish_meal",3)
	var street=ui.travel.city.get_node("星华商业街")
	var shop=street.shopping
	r=shop.record("x03");r.stock["点菜"]=20
	p.global_position=street.rooms["饭店"].to_global(Vector3(0,.3,2));p.velocity=Vector3.ZERO
	await frames(40)
	var table: String=shop.tables.keys().filter(func(k):return k.begins_with("餐桌"))[0]
	shop.sit(table)
	shop.meal="点餐"
	shop.dine()
	check(shop.meal=="做菜" and r.get("chain_stock",{}).get("veg",0)>0,"饭店真实到货进厨房")
	shop.meal="上桌";shop.dine()
	check(Supply.totals(p.life,"h","veg").used+Supply.totals(p.life,"h","fish").used>=1,"饭店用餐消费真实食材")
	shop.dine();shop.stand()
	receipt("books_school",3)
	var school=ui.travel.city.schools.get_node("桃李图书分发台")
	p.global_position=school.to_global(school.PICK+Vector3(0,.3,1.5));p.velocity=Vector3.ZERO
	school.wait=999.0
	await frames(60)
	aim(school.take_spot.get_child(0).global_position)
	await frames(4)
	check(p.target==school.take_spot,"分书台实体准星")
	school.take_spot.use()
	check(not school.carry.held.is_empty() and Supply.available(p.life,"p","books")==3,"抱书不预扣")
	if photos:
		for j in 3:await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/供货-桃李收书.png")
	p.global_position=school.to_global(school.CLASS+Vector3(0,.3,1.5));p.velocity=Vector3.ZERO
	await frames(25)
	aim(school.give_spot.get_child(0).global_position)
	await frames(4)
	check(p.target==school.give_spot,"班级实体准星")
	school.give_spot.use()
	check(school.carry.held.is_empty() and Supply.available(p.life,"p","books")==2 and Supply.totals(p.life,"p","books").used==1,"玩家图书分发完成")
	if photos:
		for j in 3:await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/供货-班级领书.png")
	p.global_position=school.to_global(Vector3(1,.3,-14));p.velocity=Vector3.ZERO
	school.wait=0.0
	for j in 1900:
		if Supply.totals(p.life,"p","books").used>=2:break
		await physics_frame
	check(Supply.totals(p.life,"p","books").used>=2,"教师走动搬书实际分发")
	check(Supply.valid(Supply.data(p.life,false)),"全终端守恒存档")
	print("F/H/P SUPPLY REAL ",total," assertions, failures ",fails)