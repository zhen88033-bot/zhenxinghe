extends "res://工具/采矿班组测试.gd"
const Feed := preload("res://脚本/冶金原料账.gd")

func dock(u,idx:int) -> bool:
	var spot = u.bins.docks[idx]
	await put(u,spot.position+Vector3(0,0,-1.65))
	aim(spot.get_child(0).global_position)
	await frames(4)
	if p.target!=spot:
		print("实际准星 ",p.target)
		return false
	await tap()
	return true

func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	ui = current_scene.get_node("界面")
	travel = ui.travel
	p = travel.player
	ui.day_night.running = false
	ui.day_night.date = DayNight.day_of(2026,6,12)
	ui.day_night.hour = 10.2
	travel.arrange(true)
	p.life.data.enabled = false
	p.can_drive = true
	await frames(20)
	var mill = travel.city.get_node("枕钢冶金联合厂")
	var bins = mill.bins
	var h: int = ui.day_night.date*24+10
	check(Trade.valid({}) and Feed.left(p.life,0)==6,"旧档开局六炉")
	for n in 6: check(Feed.complete(p.life,"rebar","v2:"+str(n),h),"正常用料")
	var d := Feed.book(p.life)
	mill.post.row(true).on = true
	mill.post.row(true).last = mill.post.today()
	mill.post.locker()
	check(mill.post.duty and mill.next_piece()==null and not mill.post.duty,"缺料时结束班次并保留工资")
	mill.post.row(true).on = false
	check(not Feed.complete(p.life,"rebar","v2:empty",h) and mill.trial()==null,"缺料停炉")
	check(Supply.available(p.life,"c10","rebar")==6,"缺料不重复产出")
	check(Supply.deposit(p.life,"b4","iron_fines",1,"test:ore",h) and Supply.receive_ore(p.life,"iron_fines",h),"四仓签收路径")
	check(Feed.left(p.life,0)==1,"一箱北山矿仅计一炉")
	for i in [1,2]:
		var u = travel.city.get_node(Feed.SOURCES[i])
		var c = u.mine_crew
		travel._rebase(travel._base_for(u.position))
		await put(u,c.home()+Vector3(-.9,.25,1.1))
		await frames(30)
		check(await until(func():return c.safe_now(),45),"安全交接区")
		check(await use(u,c.goods_spots[Feed.PRODUCTS[i]],true),"领取"+Feed.GOODS[i])
		check(await use(u,c.check_spot,false) and Feed.waiting(d,i)==1,"实物交到复核台")
		ui.atlas.clear()
		var before: int = p.life.data.cash
		check(await use(u,c.out_spot,false) and bins.load_index==i,"黄架领运")
		check(ui.atlas.target.is_finite() and ui.atlas.destination==bins.destination,"空闲导航到配料站")
		if i==1: p.life.restored.emit()
		else: bins.reset()
		check(Feed.waiting(d,i)==1 and not p.spare and not ui.atlas.target.is_finite(),"取消退库")
		ui.atlas.navigate(Vector2(20,20),"保留目标")
		check(await use(u,c.out_spot,false) and bins.load_index==i,"重新领运")
		travel._rebase(travel._base_for(mill.position))
		await put(mill,Vector3(-28,.3,-30))
		await frames(30)
		check(bins.carrier.held.size()>0 and p.spare==bins.carrier._down,"跨坐标区保留原箱")
		check(await dock(mill,(i+1)%3) and bins.load_index==i and Feed.left(p.life,i)==0,"错仓拒收")
		check(await dock(mill,i) and bins.load_index<0 and Feed.left(p.life,i)==6,"对应料仓签收")
		bins.docks[i].use()
		check(ui.atlas.destination=="保留目标" and p.life.data.cash==before+68,"保留已有导航，运费不重复")
		check(Feed.waiting(d,i)==0 and d.received[i-1]==1,"不能重复入库")
		if i<2: check(mill.trial()==null,"部分补齐仍停炉")
	check(Trade.valid(p.life.data.trade) and Feed.valid(bytes_to_var(var_to_bytes(d))),"存档往返")
	var bad := d.duplicate(true)
	bad.received[0] += 1
	check(not Feed.valid(bad),"拒绝虚假签收")
	check(not Feed.complete(p.life,"rebar","v2:0",h) and d.heats==6,"重复炉号不扣料")
	mill.post._try()
	if mill.post.piece:
		await dock(mill,1)
		check(mill.post.piece.charge==0,"给料顺序错误")
		for i in 3: await dock(mill,i)
		check(mill.post.piece.charge==3,"三闸到位")
		mill.post._abandon()
		check(d.heats==6 and Feed.left(p.life,0)==1,"中途离岗不扣料")
	else: check(false,"补齐后复工")
	check(Feed.complete(p.life,"rebar","v2:7",h) and Feed.left(p.life,0)==0 and Feed.left(p.life,1)==5 and Feed.left(p.life,2)==5,"同炉扣三种料")
	check(not Feed.complete(p.life,"rebar","v2:8",h) and Feed.left(p.life,1)==5,"铁料耗尽，辅料不空扣")
	print("原料专项失败数 ",failed)
	quit(int(failed>0))
