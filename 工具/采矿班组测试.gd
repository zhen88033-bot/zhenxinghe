extends SceneTree
## 七矿区真实开放世界样件协作验收；不涉及采掘设备控制。
const Book := preload("res://脚本/矿区班组账.gd")
const Trade := preload("res://脚本/行业账.gd")
var p: Player
var travel: Travel
var ui
var failed := 0

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool,title: String) -> void:
	print("通过 " if ok else "没过 ",title)
	if not ok: failed += 1

func frames(n: int) -> void:
	for i in n: await physics_frame

func until(ok: Callable,seconds: float) -> bool:
	for i in int(seconds*60):
		if ok.call(): return true
		await physics_frame
	return ok.call()

func aim(at: Vector3) -> void:
	var v := (at-p.eye()).normalized()
	p.look_to(atan2(-v.x,-v.z),asin(v.y))

func put(u: Node3D,at: Vector3) -> void:
	p.velocity = Vector3.ZERO
	p.global_position = u.to_global(at)
	travel._bound()
	await frames(10)

func tap() -> void:
	var k := InputEventKey.new()
	k.physical_keycode = KEY_E
	k.pressed = true
	root.push_input(k,true)
	await frames(2)

func use(u: Node3D,spot: StaticBody3D,raw: bool) -> bool:
	var at := u.to_local(spot.get_child(0).global_position)
	var goods: bool = spot in u.mine_crew.goods_spots or spot in u.mine_crew.lines.spots
	var z := 1.35 if goods else (0.99 if raw else -0.99)
	for dx in [0.0,0.42,-0.42]:
		await put(u,Vector3(at.x+dx,(spot.position.y-0.8 if goods else u.mine_crew.anchor.y)+0.25,at.z+z))
		aim(spot.get_child(0).global_position)
		await frames(4)
		if p.target==spot:
			await tap()
			return true
	print("没对准 ",spot.prompt()," 实际=",p.target," 在 ",u.to_local(p.global_position))
	return false

const Supply := preload("res://脚本/供货链账.gd")

func use_dock(dock,i: int) -> bool:
	var spot = dock.spots[i]
	var u = dock.unit
	await put(u,spot.position+Vector3(0,-.4,-1.62 if dock.origin else 1.62))
	await frames(26)
	aim(spot.get_child(0).global_position)
	await frames(5)
	if p.target!=spot:
		print("未命中 ",spot.prompt()," ",p.target," ",u.to_local(p.global_position))
		return false
	await tap()
	return true

func freight(mine) -> void:
	var mill = travel.city.get_node("枕钢冶金联合厂")
	var dock = mine.mine_crew.ore_dock
	var dest = mill.ore_dock
	ui.atlas.clear()
	for i in 4:
		var sku: String = Supply.ORES[i]
		var before: int = p.life.data.cash
		travel._rebase(travel._base_for(mine.position))
		check(Supply.available(p.life,"b4",sku)==2,"复核台交货生成两箱待运矿")
		check(await use_dock(dock,i) and dock.cargo.index==i,"北山实体提货 "+sku)
		check(ui.atlas.target.is_finite() and ui.atlas.destination==dock.cargo.destination,"提货导航指向签收棚")
		dock.cargo.release()
		check(not ui.atlas.target.is_finite(),"取消运送清理本单导航")
		check(Supply.available(p.life,"b4",sku)==2 and p.spare==null,"取消运送无损")
		check(await use_dock(dock,i) and dock.cargo.index==i,"重新领取 "+sku)
		travel._rebase(travel._base_for(mill.position))
		await put(mill,Vector3(0,.3,-13))
		await frames(50)
		check(not mine.mine_crew.awake and dock.cargo.index==i,"离矿换原点保留矿箱")
		check(await use_dock(dest,(i+1)%4) and dock.cargo.index==i and p.life.data.cash==before,"错仓不签收")
		check(await use_dock(dest,i) and p.spare==null,"枕钢签收 "+sku)
		dest.act(i)
		check(p.life.data.cash==before+68 and Supply.available(p.life,"b4",sku)==1 and Supply.available(p.life,"c10",sku)==1,"转账一次 "+sku)
		check(dest.stacks[i][0].visible and Supply.valid(Supply.data(p.life)),"到货入架与存档校验")
		dock.cargo.release()

func production(u,key: String,c,r: Dictionary) -> void:
	var old := r.duplicate(true)
	old.erase("line")
	check(Book.valid({key:old}),key+" 旧档可继续领生产线整组货")
	old.line = [1,0,0,0]
	check(not Book.valid({key:old}),key+" 拒绝半组账")
	if key not in ["B1","B2"]:
		var side := -1 if key=="B4" else 1
		var a := Vector3(side*64,c.yard_height,0)
		var b := Vector3(side*80,c.lines.center.y,0)
		var clear := true
		for j in 17:
			var pos: Vector3 = u.to_global(a.lerp(b,j/16.0))
			var hit := root.world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(pos+Vector3.UP*.6,pos-Vector3.UP*.6,1))
			if hit.is_empty() or absf(hit.position.y-pos.y)>.08: clear = false
		check(clear and absf(b.y-a.y)<8,key+" 新旧工区连桥全程有连续路面")
		var query := PhysicsRayQueryParameters3D.create(u.to_global(a+Vector3.UP),u.to_global(b+Vector3.UP),1)
		check(root.world_3d.direct_space_state.intersect_ray(query).is_empty(),key+" 侧门通畅")
	for i in 4:
		var before: int = p.life.data.cash
		var spot = c.lines.spots[i]
		check(await use(u,spot,true) and c.bulk and c.product==i,key+" 生产线提货 "+str(i))
		c.reset_held()
		check(r.line[i]==0 and c.lines.racks[i][-1].visible and p.life.data.cash==before,key+" 取消还原整组")
		for k in 2:
			await use(u,spot,true)
			await use(u,c.check_spot,false)
			c._check()
			check(r.line[i]==(k+1)*3 and r.shipped[i]==2 and p.life.data.cash==before+36*(k+1),key+" 整组交接仅结一次")
		check(c.goods_words(i,true)=="" and not c.lines.racks[i][0].visible,key+" 领完不超发")
		if key=="B4": check(Supply.available(p.life,"b4",Supply.ORES[i])==7,"北山成组入发运棚")
	check(Trade.valid(p.life.data.trade),key+" 整组出货后行业存档合法")

func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		quit(2)
		return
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
	p.life.data.cash = 200
	await frames(20)
	var sites := {"B2":travel.city.coal}
	for u in travel.city.units:
		if u.name=="苍岚山石料场": sites["B1"] = u
		var key: String = u.get_meta("行业编号","")
		if key in Book.SITES: sites[key] = u
	check(sites.size()==7,"七个B采矿地点均在同一开放世界")
	for key in Book.SITES:
		var u: Node3D = sites[key]
		var c = u.mine_crew
		print("── ",key," ",u.name)
		ui.day_night.hour = 10.2
		travel._rebase(travel._base_for(u.position))
		await put(u,c.home()+Vector3(-0.9,0.25,1.1))
		await frames(55)
		check(c.worker.actor.visible and c.linked,"%s 班组有实际出勤工友"%key)
		check(await until(func(): return c.safe_now(),45),"%s 安全工作区可以作业"%key)
		c.reset()
		await frames(2)
		var r: Dictionary = c.row()
		r.clear()
		r.merge(Book.fresh(ui.day_night.date))
		c.time = 0.1
		# 沿真正桌间过道检查静态碰撞。
		var pts: Array = [c.home(),c._approach(c.raw_at(),true),c._approach(c.check_at(),false),c._approach(c.ready_at(0),true),c._approach(c.tray_at(false),false),c.home()]
		for i in range(1,pts.size()):
			var query := PhysicsRayQueryParameters3D.create(u.to_global(pts[i-1]+Vector3.UP*0.66),u.to_global(pts[i]+Vector3.UP*0.66),1)
			var hit := root.world_3d.direct_space_state.intersect_ray(query)
			check(hit.is_empty(),"%s 桌间搬运路线通畅 (%s)"%[key,str(hit.get("collider","空"))])
		var start: Vector3 = c.worker.at
		check(await until(func(): return c.carrying,25),"%s 工友亲自取实际样件"%key)
		check(c.cargo.visible and c.worker.at.distance_to(start)>0.15,"%s 人物动作与手中模型同步"%key)
		check(await until(func(): return r.ready.size()>0,35),"%s 检验、送架后才进入可领库存"%key)
		check(r.made>=1 and Book.valid(p.life.data.trade.mine_crew),"%s 日账守恒"%key)
		if r.ready.is_empty(): continue
		var id: int = r.ready[0]
		var cash: int = p.life.data.cash
		check(await use(u,c.slot_spots[0],true),"%s 玩家射线领到实体样件"%key)
		check(c.carry.held and c.held_id==id and id in r.ready,"%s 未核样件只预留，无重复扣库存"%key)
		var review := Book.needs_review(key,ui.day_night.date,id)
		await use(u,c.good_spot,false)
		check(c.carry.held and r.player==0 and p.life.data.cash==cash,"%s 未核对拒绝直接提交"%key)
		check(await use(u,c.check_spot,false),"%s 玩家复核台实际交互"%key)
		check(c.checked,"%s 显示该批真实模拟档案结果"%key)
		await use(u,c.good_spot if review else c.review_spot,false)
		check(c.carry.held and id in r.ready and r.player==0,"%s 分类错误仍可改正，无工资"%key)
		check(await use(u,c.review_spot if review else c.good_spot,false),"%s 正确档案盒射线交付"%key)
		check(not c.carry.held and r.player==1 and id in r["review" if review else "archive"] and p.life.data.cash==cash+8,"%s 正确归档只付一次工资"%key)
		check(Book.valid(p.life.data.trade.mine_crew),"%s 完成记录可通过存档校验"%key)
		await put(u,c.home()+Vector3(-1.2,0.25,1.2))
		check(await until(func(): return r.ready.size()>0,35),"%s 下一份可继续自由接力"%key)
		if r.ready.size()>0:
			var next_id: int = r.ready[0]
			await use(u,c.slot_spots[0],true)
			c.reset_held()
			check(not c.carry.held and next_id in r.ready and r.player==1,"%s 中途放回，库存及工资没有重复"%key)
		if key not in ["B1","B2"]:
			var side := -1 if key=="B4" else 1
			var a := u.to_global(Vector3(side*6.1,0.7,0))
			var b := u.to_global(Vector3(side*21,0.7+c.yard_height,0))
			var hit := root.world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,1))
			check(hit.is_empty(),"%s 原平台侧门和成品库连桥畅通 %s"%[key,hit.get("collider","")])
		for i in Book.BAYS:
			var before: int = p.life.data.cash
			check(await use(u,c.goods_spots[i],true) and c.product==i,"%s 第%d仓实物领取"%[key,i+1])
			c.reset_held()
			check(r.shipped[i]==0 and c.racks[i][1].visible,"%s 放回恢复实物"%key)
			for j in Book.LOTS:
				await use(u,c.goods_spots[i],true)
				await use(u,c.check_spot,false)
				c._check()
				check(r.shipped[i]==j+1 and p.life.data.cash==before+12*(j+1),"%s 仓%d第%d箱仅付一次"%[key,i+1,j+1])
			check(c.goods_words(i)=="" and not c.racks[i][0].visible,"%s 售罄不再领取"%key)
		if key=="B4":
			await freight(u)
			travel._rebase(travel._base_for(u.position))
			await put(u,c.home()+Vector3(-.9,.25,1.1))
			await frames(48)
		await production(u,key,c,r)
		check(Book.valid(p.life.data.trade.mine_crew),"%s 成品出库可存档"%key)
		var old := r.duplicate(true)
		old.erase("shipped")
		check(Book.valid({key:old}),"旧档兼容")
		old.shipped = [3,0,0,0]
		check(not Book.valid({key:old}),"拒绝超额出库")
		c.reset()
	# 实际露天矿区的安全停工状态（只测试游戏旗标，不触碰危险作业）。
	var s: Node3D = sites["B1"]
	var c = s.mine_crew
	travel._rebase(travel._base_for(s.position))
	await put(s,c.home()+Vector3(-0.95,0.25,1.1))
	await frames(40)
	c.reset()
	await frames(10)
	var r: Dictionary = c.row()
	r.clear()
	r.merge(Book.fresh(ui.day_night.date))
	c.time = 0.1
	check(await until(func(): return c.carrying,30),"现场工友开始第二次搬运")
	var before: Vector3 = c.worker.at
	s.blasting = true
	await frames(90)
	check(c.worker.at.is_equal_approx(before) and r.made==0,"警戒状态立即暂停样件周转")
	s.blasting = false
	check(await until(func(): return r.made>0,40),"解除警戒后继续原来的任务")
	# 在役工友让行。
	c.time = 0.1
	check(await until(func(): return c.phase in ["去取待检样件","去取已检样件","送复核台"],18),"工友准备下一次搬运")
	if not c.routes.is_empty():
		var old: Vector3 = c.worker.at
		var d: Vector3 = (c.routes[0]-old).normalized()
		await put(s,old+d*0.5)
		await frames(25)
		check(c.waiting and c.worker.at.distance_to(old)<0.32,"玩家挡住搬运路线工友停等")
		await put(s,c.home()+Vector3(-1.0,0.25,1.1))
		await frames(90)
		check(not c.waiting and c.worker.at.distance_to(old)>0.24,"玩家让路后恢复实际搬运")
	# 无人帮忙时，傍晚工友也会亲自归档，不给玩家发工资。
	ui.day_night.hour = 17.1
	var cash: int = p.life.data.cash
	var done: int = r.archive.size()+r.review.size()
	check(await until(func(): return r.archive.size()+r.review.size()>done,50),"傍晚自主完成一批归档")
	check(p.life.data.cash==cash,"NPC 归档不冒领玩家工资")
	c.reset()
	await frames(2)
	r.clear()
	r.merge(Book.fresh(ui.day_night.date))
	# 原有过磅等工单验收回调采用同一入档接口，空位收录本单而不发第二笔工资。
	c.record_player(1)
	check(r.made==1 and r.ready==[0] and r.tasks==[1],"原作业验收记录进入实体班组待归档库存")
	check(p.life.data.cash==cash,"入档来源不额外计件")
	s.post.duty = true
	check(c._slot_words(0)=="","玩家正式岗位当班时不抢手中独立协作活")
	s.post.duty = false
	var old: Dictionary = p.life.data.trade.duplicate(true)
	old.erase("mine_crew")
	check(Trade.valid(old),"旧行业存档没有班组账仍兼容")
	var bad: Dictionary = p.life.data.trade.duplicate(true)
	bad.mine_crew["B1"].made = 99
	check(not Trade.valid(bad),"拒绝越界的样件账")
	check(Trade.valid(p.life.data.trade),"所有日账有界且守恒")
	print("矿区班组失败数 ",failed)
	quit(1 if failed else 0)
