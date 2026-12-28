extends "res://工具/农民职业实体轻测.gd"
const Dairy:=preload("res://脚本/奶牛牧场.gd")
const Care:=preload("res://脚本/奶牛经营账.gd")
func run()->void:
	if OS.get_environment("DREAM_TEST")!="1" or not OS.get_user_data_dir().contains("/.godot/test/"):quit(2);return
	setup()
	var a:=Dairy.new()
	a.name="牧场";a.farm=f;a.player=p;f.add_child(a)
	f.areas["牧场"]=a;a.build();a.staff()
	var b:Dictionary=f.book()
	var date:=day.date
	ck(Care.yield_kg(b,date)==14 and B.valid(b),"初始老规则14公斤、旧存档兼容")
	ck(B.crew_milk(p.life,date,"早奶",6)==6 and b.milk.tank==84.0,"工友实际一轮六头，84kg")
	ck(B.crew_milk(p.life,date,"早奶",6)==0 and b.milk.tank==84.0,"同轮重复不产奶")
	day.date+=4
	ck(Care.yield_kg(b,day.date)==8 and b.milk.tank==84.0,"无人养护衰减、原库存不变")
	var cash:int=p.life.data.cash
	p.global_position=a.to_global(Vector3(14.6,.1,-15.3))
	a._buy_feed()
	ck(f.holds("牧场饲草") and p.life.data.cash==cash-Care.FEED_COST and Care.status(b,day.date).spent==Care.FEED_COST,"真实道具、扣款、经营投入")
	p.global_position=a.to_global(Vector3(-10.5,.1,-28.1));a._feed_use()
	ck(f.empty() and Care.status(b,day.date).feed==1 and Care.yield_kg(b,day.date)==9,"实体草包入槽消费、未挤奶的产量恢复")
	a._buy_feed();ck(f.empty() and p.life.data.cash==cash-Care.FEED_COST,"今日第二次购草无扣款")
	ck(a.coop_perform(true) and Care.status(b,day.date).feed==2 and not a.coop_perform(true),"NPC真实饲喂有限次数")
	p.target=a._water_spot;a._water_spot.use();p.touch_keys[KEY_E]=1.0
	f._tick_press(.5);p.touch_keys.clear();f._tick_press(.5)
	ck(not Care.status(b,day.date).water,"松手中断实际水槽，不计恢复")
	for h in [a._water_spot,a._clean_spot]:
		p.global_position=h.global_position+Vector3(0,.1,.7);p.target=h;h.use()
		p.touch_keys[KEY_E]=1.0;f._tick_press(3.0);p.touch_keys.clear()
	var kg:=Care.yield_kg(b,day.date)
	ck(kg>9 and kg<=14 and Care.status(b,day.date).water and Care.status(b,day.date).clean,"真实清水清洁完成、产量上限")
	var health:int=Care.status(b,day.date).health
	a._care_done("water");a._care_done("clean")
	ck(Care.status(b,day.date).health==health,"重复水槽排水沟动作不刷恢复")
	var q:Dictionary=a.stalls[0];q.cow=a.cows[0];q.step=3;q.t=a.FLOW
	day.hour=9
	a._unhook(0);a._unhook(0)
	ck(b.milk.tank==84+kg and Care.status(b,day.date).produced==84+kg,"玩家挤牛同轮只入账一次")
	ck(B.crew_milk(p.life,day.date,"早奶",6)==5 and b.milk.tank==84+6*kg,"工友只补剩余五头、共享产量公式")
	var now:=day.date*24+10
	var id:=B.milk_ship(p.life,day.date*2,now,now+2,b.milk.tank,false)
	ck(id>0 and B.Supply.get_shipment(p.life,id).qty==84+6*kg and b.milk.tank==0.0,"按真实原奶质量进原有供货路线")
	var copy:Dictionary=b.duplicate(true)
	ck(B.valid(copy) and Care.status(copy,day.date).spent==Care.FEED_COST,"读档持久")
	copy.milk.care.health=101;ck(not B.valid(copy),"篡改产量状态拒绝")
	print("牧场经济 ",n," 项，失败 ",bad)
	quit(1 if bad else 0)
