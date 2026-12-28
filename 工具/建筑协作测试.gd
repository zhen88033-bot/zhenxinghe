extends SceneTree
const Book := preload("res://脚本/行业账.gd")
const Areas := preload("res://脚本/建筑协作样板.gd")
var failed := 0
var p
var ui
var travel
func _initialize(): run.call_deferred()
func check(ok: bool,title: String):
	print("通过 " if ok else "没过 ",title)
	if not ok: failed += 1
func frames(n: int):
	for i in n: await physics_frame
func wait_for(fn: Callable,secs: float) -> bool:
	for i in int(secs*60):
		if fn.call(): return true
		await physics_frame
	return fn.call()
func put(s,q: Vector3):
	p.global_position = s.to_global(q)
	p.velocity = Vector3.ZERO
	await frames(8)
func use(s,spot: StaticBody3D,at: Vector3) -> bool:
	await put(s,at)
	var center: Vector3 = spot.get_child(0).global_position
	var d: Vector3 = (center-p.eye()).normalized()
	p.look_to(atan2(-d.x,-d.z),asin(d.y))
	await frames(5)
	if p.target!=spot:
		print("瞄准未中 ",spot.prompt()," 实际 ",p.target.prompt() if p.target else "空"," local ",s.to_local(p.global_position))
		return false
	var k := InputEventKey.new()
	k.physical_keycode = KEY_E
	k.pressed = true
	root.push_input(k,true)
	await frames(3)
	var release := InputEventKey.new()
	release.physical_keycode = KEY_E
	release.pressed = false
	root.push_input(release,true)
	await frames(3)
	return true
func run():
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	ui = current_scene.get_node("界面")
	travel = ui.travel
	p = travel.player
	ui.day_night.running = false
	travel.arrange(true)
	ui.day_night.date = DayNight.day_of(2026,5,12)
	ui.day_night.hour = 10.5
	ui.day_night.preview = 2
	ui.day_night.weather_mode = 2
	p.life.data.enabled = false
	p.life.data.cash = 1000
	var site = travel.city.get_node("春晖新居工地")
	var road = travel.city.get_node("春晖市政养护班")
	var fit = travel.city.get_node("春晖装修队")
	p.global_position = site.to_global(Vector3(0,.3,-6))
	await frames(45)
	site.update_day()
	road.update_day()
	fit.update_day()
	var stations := []
	for i in 4:
		var root_: Node3D = [site,road,fit,fit][i]
		var s: Node3D = root_.find_child(Areas.TITLES[i],true,false)
		check(is_instance_valid(s),"实体开放世界样板 "+Areas.TITLES[i])
		if not s: continue
		stations.append(s)
		await put(s,Vector3(0,.10,1.65))
		s._daily()
		check(s.actor.visible and s.spots.size()>0,"真实师傅和物件已加载")
		var money: int = p.life.data.cash
		if i==0:
			check(not s.ready_for_work(),"房建无帽拒绝作业")
			site.borrow()
			check(site.helmet,"原借帽入口仍有效")
		if i==3:
			ui.day_night.weather_mode = 3
			check(not s.ready_for_work(),"雨天暂停屋面")
			ui.day_night.weather_mode = 2
		check(s.ready_for_work(),"成人自由协作无需报名、不锁行动")
		var which: int = 1-s.goal[0]
		if i==0:
			var k: int = which
			var spot: StaticBody3D = s.spots[k]
			check(await use(s,spot,spot.position+Vector3(0,.1,.94)),"真实瞄准及 E 选了错误桩位")
			check(s.state[0]==which and s.props[k].visible,"物理桩标升起")
			for j in [1,2]: s.spots[2*j+s.goal[j]].use()
		else:
			# 首个操作用真实准星和 E，其他样板同样走现场 Spot。
			var spot: StaticBody3D = s.spots[0]
			check(await use(s,spot,spot.position+Vector3(0,.1,1.10)),"真实瞄准与 E 操作首个样板")
			while s.state[0]!=which: s.spots[0].use()
			for j in [1,2]:
				while s.state[j]!=s.goal[j]: s.spots[j].use()
		await put(s,Vector3(0,.1,2.15))
		s.begin_check()
		check(s.testing,"师傅开始到现场检查")
		check(await wait_for(func(): return not s.testing,18),"实际走路复核结束")
		check(p.life.data.cash==money and not s._done,"错误复核没有报酬")
		if i==0: s.spots[s.goal[0]].use()
		else:
			while s.state[0]!=s.goal[0]: s.spots[0].use()
		await put(s,Vector3(0,.1,2.15))
		s.begin_check()
		check(await wait_for(func(): return not s.testing,20),"修正后师傅走完三处")
		check(s._done and p.life.data.cash==money+Areas.WAGES[i],"真实验收一次奖励")
		s.begin_check()
		check(not s.testing and p.life.data.cash==money+Areas.WAGES[i],"不能重复领奖")
		check(s.unit.post.row().get(Areas.KEYS[i],-1)==ui.day_night.date,"当天结算写入保存行")
		check(not p.held and not p.spare,"玩家始终自由移动")
		if i==0:
			await put(s,Vector3(0,.1,2.15))
			site.helmet = false
			site.door_state()
	check(Book.valid(p.life.data.trade),"原行业账接受协作记录")
	var save: Dictionary = bytes_to_var(var_to_bytes(p.life.data.trade))
	check(save.work["春晖新居工地"].e_survey_day==ui.day_night.date and save.work["春晖装修队"].e_roof_day==ui.day_night.date,"实际存档二进制往返")
	for s in stations:
		s._reset()
		s._daily()
		check(s._done,"同日读档仍不能重复领钱 "+Areas.TITLES[s.mode])
	ui.day_night.date += 1
	for s in stations:
		s._daily()
		check(not s._done,"下一天重新开放 "+Areas.TITLES[s.mode])
	# 走远中途取消，玩家没有被锁定、没有发工资。
	var roof = stations[-1]
	await put(roof,Vector3(0,.1,2.15))
	for j in 3: roof.state[j] = roof.goal[j]
	roof.begin_check()
	check(roof.testing,"可开始第二天任务")
	var last_cash: int = p.life.data.cash
	p.global_position = roof.to_global(Vector3(0,.3,40))
	await frames(5)
	check(not roof.testing and p.life.data.cash==last_cash and not p.held,"走远自由离开不会结错工钱")
	print("建筑协作专项失败数 ",failed)
	quit(1 if failed else 0)
