extends SceneTree
var failed := 0
func _initialize():
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool, label_: String):
	print("通过 " if ok else "没过 ",label_)
	if not ok: failed += 1

func do_piece(u):
	var task = u.post.piece
	for i in task.steps.size(): task.advance()

func run():
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui = current_scene.get_node("界面")
	var travel = ui.travel
	var p = travel.player
	var day = ui.day_night
	day.running = false
	travel.arrange(true)
	day.date = DayNight.day_of(2026,5,12)
	day.hour = 10.5
	day.preview = 2
	day.weather_mode = 2
	p.life.data.enabled = false
	p.life.data.erase("trade")
	p.life.data.cash = 400
	var site = travel.city.get_node("春晖新居工地")
	var road = travel.city.get_node("春晖市政养护班")
	var fit = travel.city.get_node("春晖装修队")
	p.global_position = site.to_global(Vector3(0,0.3,-6))
	for i in 40: await physics_frame
	for u in [site,road,fit]:
		u.update_day()
		var post = u.post
		post._try()
		check(post.trying and post.piece!=null,u.job+" 开始试工 "+u.stopped())
		if not post.piece: continue
		if u==site:
			check(not site.allowed(),"未戴帽不得施工")
			site.borrow()
			check(site.allowed(),"领安全帽")
			p.global_position = site.to_global(site.yard.position+Vector3(4,0.2,12))
			p.velocity = Vector3.ZERO
			for i in 10: await physics_frame
			var v: Vector3 = (post.piece.marker.global_position-p.eye()).normalized()
			p.look_to(atan2(-v.x,-v.z),asin(v.y))
			for i in 4: await physics_frame
			check(p.target==post.piece.point,"准星瞄到砖垛")
			if p.target==post.piece.point:
				p.touch_keys[KEY_E] = 1.0
				p.target.use()
				for i in 52: await physics_frame
				p.touch_keys.clear()
				check(p.spare==site.carry and post.piece.index==1,"按住 E 装砖")
		do_piece(u)
		check(post.row().on and post.row().owed>0,u.job+" 录用")
		post.locker()
		check(post.duty,u.job+" 换装")
		for i in (6 if u==site else 3):
			u.update_day()
			post._start(u.next_piece())
			var piece = post.piece
			if piece.title=="塔吊实考":
				u.mount()
				u.angle = PI/2
				u.radius = 6
				u.down = 22.5
				piece.tick(0.016)
				check(u.loaded,"吊钩取箱")
				u.down = 17
				piece.tick(0.016)
				check(u.lifted,"吊箱起升")
				u.down = 22.5
				u.angle = -PI/2
				u.radius = 9
				piece.tick(0.016)
				check(post.row().get("license",false) and not p.held,"实考发证并松手")
			elif piece.title=="压实路面":
				u.mount()
				p.touch_keys[KEY_W] = 1.0
				for j in 400:
					if not post.piece: break
					piece.tick(0.016)
				p.touch_keys.clear()
				check(not p.held and not post.piece,"压路机到头下车")
			else: do_piece(u)
		post.leave()
		var before: int = p.life.data.cash
		var due: int = post.row().owed
		post.meet()
		check(p.life.data.cash==before+due and post.row().owed==0,u.job+" 结算")
	road.update_day()
	check(road.section==18,"施工换段")
	site.post._start(site.bricks())
	site.post.piece.advance()
	site.post._abandon()
	check(not p.spare and not site.post.piece,"放下砖")
	day.weather_mode = 3
	site.update_day()
	check(site.trial()==null,"雷雨停工")
	day.weather_mode = 2
	var r = p.life.data.trade.site
	r.days = 59
	day.date += 1
	site.update_day()
	check(r.days==60 and site.buildings.get_child(-1).get_node("碰撞").get_child_count()>=54,"封顶")
	r.days = 89
	day.date += 1
	site.update_day()
	check(site.current==1,"交房迁场")
	r.days = 270
	site.update_day()
	check(not site.yard.is_inside_tree(),"末期撤场")
	r.days = 0
	site.update_day()
	check(site.yard.is_inside_tree() and site.current==0,"读旧进度恢复围挡")
	var cash: int = p.life.data.cash
	fit.purchase(1)
	fit.quote()
	for i in 4:
		fit.dispatch()
		if fit.post.piece: do_piece(fit)
	check(p.life.data.cash==cash+28 and fit.post.row().owed==0,"承包自做无重复计件")
	cash = p.life.data.cash
	fit.purchase(0)
	fit.quote()
	for i in 4:
		fit.hire()
		for j in 160: fit.work(0.1)
	check(p.life.data.cash==cash-20 and not fit.post.row().contract,"雇工包活自负盈亏")
	cash = p.life.data.cash
	for i in 4: fit.roof_work(i)
	fit.roof_work(3)
	check(p.life.data.cash==cash+24,"防水安装不重复领钱")
	p.life.data.city.owned = true
	for i in 4: fit.home_work(i)
	check(fit.own[3].visible,"自购房装灯")
	check(preload("res://脚本/行业账.gd").valid(p.life.data.trade),"行业账可读")
	var saved: Dictionary = bytes_to_var(var_to_bytes(p.life.data.trade))
	check(saved.work["春晖装修队"].home==4 and saved.work["春晖新居工地"].license,"存档往返")
	saved.work["春晖装修队"].stage = 999
	check(not preload("res://脚本/行业账.gd").valid(saved),"越界工序拒绝读入")
	print("建筑测试失败数 ",failed)
	quit(1 if failed else 0)
