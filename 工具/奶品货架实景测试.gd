extends "res://工具/奶品货架测试.gd"
## DREAM_TEST=1 godot --headless --fixed-fps 60 --script res://工具/奶品货架实景测试.gd
## --windowed --resolution 1280x720 --script … -- 实拍 /目录
func run()->void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui=current_scene.get_node("界面")
	p=ui.player
	ui.day_night.running=false
	ui.day_night.date=DAY
	ui.day_night.hour=12
	ui.travel.arrange(true)
	for i in 25:await physics_frame
	var street=ui.travel.city.get_node("星华商业街")
	p.life.data.enabled=true
	p.life.data.cash=100
	p.life.data.water=0
	p.life.sync_shops(ui.day_night)
	street.sync()
	var shelf:Node3D=street.shopping.milk_shelf
	p.global_position=street.rooms["便利店"].to_global(Vector3(2.5,.10,2.7))
	p.velocity=Vector3.ZERO
	for i in 30:await physics_frame
	check(shelf.active and shelf.visible and street.shopping.present("x01"),"真实便利店开门与冷柜")
	var life=p.life
	var real=life.data.shops.stores.x01
	real.stock["饮料"]=2
	check(S.deposit(life,"hub","milk_box",1,"real-physical-test",T),"测试源真箱")
	var shipment:=S.reserve(life,"milk_shop",1,"real-physical-receipt",T)
	check(shipment>0 and S.loaded(life,shipment) and S.depart(life,shipment,T,T+1) and S.arrive(life,shipment,"f3",T,true) and S.accept(life,shipment,"f3",T),"游戏内签收")
	check(C.bridge(life,life.data.shops,"x01",E.SHOPS.x01.goods,T)==1,"实际冷柜上架")
	shelf.refresh()
	if "实拍" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
		var args:=OS.get_cmdline_user_args()
		var folder:=args[args.find("实拍")+1]
		DirAccess.make_dir_recursive_absolute(folder)
		root.set_flag(Window.FLAG_NO_FOCUS,true)
		p.global_position=shelf.to_global(Vector3(0,.05,3.5))
		var target:Vector3=shelf.to_global(Vector3(0,1.1,0))
		var direction:Vector3=(target-p.eye()).normalized()
		p.look_to(atan2(-direction.x,-direction.z),asin(direction.y))
		for i in 10:await physics_frame
		for i in 3:await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join("F3真实冷柜.png"))
	check(await ray(shelf.points[0]),"真实游戏冷柜准星")
	var money:int=life.data.cash
	var price:=M.quote(life,DAY,"milk")
	check(await ray(shelf.payment),"真实游戏收款点准星")
	check(life.data.cash==money-price and life.data.water==1 and M.milk_available(life)==0,"实际现金库存及物件核销")
	var at:Vector3=ui.travel.city.to_local(shelf.global_position)
	var person_id:="居民:住_%d_%d_1_1_0"%[roundi(at.x+50),roundi(at.z+50)]
	life.data.npc_lives=Npc.fresh()
	var profile:=Npc.person(life.data.npc_lives,person_id,{"name":"实景验收居民","age":65,"savings":100,"home":"验收居民近处住址","job":"退休"},DAY,true)
	shelf.reset()
	shelf.begin_customer(DAY)
	check(shelf.customer_id==person_id and is_instance_valid(shelf.customer),"实际门店具名居民出现")
	for i in 1200:
		if not is_instance_valid(shelf.customer):break
		await physics_frame
	check(profile.savings==97 and M.ordinary_available(life)==1 and life.data.cash==money-price,"居民真正走到柜台缺奶自费替代")
	check(S.valid(S.data(life,false)) and E.valid(life.data.shops) and M.valid(M.state(life)),"实际游戏存档账一致")
	print("奶品真实城市场景 ",n,"项，失败 ",fails)
	quit(1 if fails else 0)
