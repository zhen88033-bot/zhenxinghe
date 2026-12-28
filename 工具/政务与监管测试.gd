extends "res://工具/批零测试.gd"
## 同一主场景回归 F1–F9 和 S4/S7，避免重复加载。
## DREAM_TEST=1 godot --headless --fixed-fps 60 --path . --script res://工具/政务与监管测试.gd
## 实拍：DREAM_TEST=1 godot --windowed --resolution 1280x720 --path . --script res://工具/政务与监管测试.gd -- 实拍
func face(u, spot: Node3D) -> void:
	p.global_position = spot.global_position+u.global_basis.z*1.75
	p.global_position.y = u.global_position.y+0.25
	p.velocity = Vector3.ZERO
	await frames(6)
	aim(spot.get_child(0).global_position)
	await frames(4)
func visit_chief(u) -> void:
	p.global_position=u.to_global(u.chief.at+Vector3(0,0.25,1.6))
	p.velocity=Vector3.ZERO
	await frames(10)
func after_retail() -> void:
	var before_total := total
	var before_fails := fails
	ui.day_night.hour = 11
	var units = ui.travel.city.units.filter(func(u):return u.name in ["星华政务服务大厅","东篱市场巡查台"])
	check(units.size()==2,"两处实景已接入")
	for u in units:
		print(u.name," ",u.position)
		p.global_position=u.to_global(u.gate)+Vector3.UP*0.2
		p.velocity=Vector3.ZERO
		await frames(36)
		check(u.visible and u.boss_in(),"可到达、开放 "+String(u.name))
		check(ui.atlas.places.has(String(u.name)),"地图导航")
		var post = u.post
		if "实拍" in OS.get_cmdline_user_args():
			aim(u.to_global(Vector3(0,1.4,-1.0 if not u.inspect else 0)))
			await frames(10)
			for j in 3: await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.godot/"+("S7" if u.inspect else "S4")+".png")
			continue
		await visit_chief(u)
		post.meet()
		ui.asks.key(KEY_1)
		ui.asks.key(KEY_1)
		check(post.trying and post.piece!=null,"试工")
		if not post.piece: continue
		await civic_work(u,0)
		check(post.row().on and not post.trying,"试工录用")
		post.locker()
		check(post.duty,"上岗")
		for i in range(1,3):
			post._start(u.order(i))
			await civic_work(u,i)
		post.leave()
		var cash: int = p.life.data.cash
		await visit_chief(u)
		post.meet()
		check(p.life.data.cash>cash and post.row().owed==0,"领取现钱")
		post.locker()
		post._start(u.order(2))
		post.piece.take_packet()
		check(not u.carry.held.is_empty() and p.spare!=null,"读档前抱袋")
		post.reset()
		check(not post.piece and not post.duty and not u.carry.held and p.spare==null,"读档清理")
	print("政务与监管：",total-before_total," assertions, failures ",fails-before_fails)
	print("F+S 合计 ",total," assertions, failures ",fails)
func civic_work(u, i: int) -> void:
	var a = u.post.piece
	a.use(1)
	check(a.stage==0,"不可跳领取")
	await face(u,u.points[0])
	check(p.target==u.points[0],"领取准星")
	u.points[0].use()
	check(a.stage==1 and not u.carry.held.is_empty(),"真实手持样本")
	a.drop_packet()
	check(u.carry.held.is_empty() and u.packet.visible,"可放下")
	u.packet_spot.use()
	check(not u.carry.held.is_empty() and not u.packet.visible,"可拾回")
	await face(u,u.points[1])
	check(p.target==u.points[1],"核验准星")
	p.touch_keys[KEY_E]=1.0
	u.points[1].use()
	a.tick(0.3)
	check(a.elapsed>0 and a.stage==1,"按住开始")
	p.touch_keys.erase(KEY_E)
	a.tick(0.1)
	check(a.elapsed==0,"松手暂停")
	p.touch_keys[KEY_E]=1.0
	u.points[1].use()
	a.tick(1.2)
	p.touch_keys.erase(KEY_E)
	check(a.stage==2 and a.checked,"核验完成")
	var expected := (0 if i==0 else 1) if u.inspect else i
	var bad: int = (expected+1)%u.route_points.size()
	await face(u,u.route_points[bad])
	u.route_points[bad].use()
	check(a.stage==2 and u.post.piece==a,"错格拒收")
	await face(u,u.route_points[expected])
	check(p.target==u.route_points[expected],"正确归档准星")
	u.route_points[expected].use()
	check(u.filed[expected].visible,"交接回执留在正确分格")
	check(u.post.piece==null and u.carry.held.is_empty(),"正确归档结算")
