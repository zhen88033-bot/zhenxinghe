extends SceneTree
const Service := preload("res://脚本/公用业务.gd")
const Book := preload("res://脚本/行业账.gd")
var p: Player
var ui
var city
var failed := 0
var service
func _initialize() -> void: run.call_deferred()
func check(ok: bool,msg: String) -> void:
	print("通过 " if ok else "没过 ",msg)
	if not ok: failed+=1
func frames(n: int) -> void:
	for i in n: await physics_frame
func put(at: Vector3) -> void:
	p.velocity=Vector3.ZERO
	p.global_position=at
	await frames(5)
func use(sp: StaticBody3D) -> bool:
	var pos:=sp.position
	await put(service.to_global(Vector3(pos.x,0,pos.z+1.05)))
	var aim: Vector3 = sp.get_child(0).global_position-p.eye()
	p.look_to(atan2(-aim.x,-aim.z),asin(aim.normalized().y))
	await frames(4)
	if p.target!=sp:
		print("未对准 ",sp.prompt()," 实际 ",p.target.prompt() if p.target else "空")
		return false
	var k:=InputEventKey.new()
	k.physical_keycode=KEY_E
	k.pressed=true
	root.push_input(k,true)
	await frames(3)
	return true
func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	ui=current_scene.get_node("界面")
	p=ui.player
	city=ui.travel.city
	ui.day_night.running=false
	ui.day_night.date=DayNight.day_of(2026,10,18)
	ui.day_night.hour=10.5
	ui.day_night.climate=Vector4.ZERO
	ui.travel.arrange(true)
	p.life.data.enabled=false
	var selected := OS.get_cmdline_user_args()
	for kind in Service.SITES:
		if not selected.is_empty() and kind not in selected: continue
		var host=city.works
		if kind in ["D1","D3","D4"]:
			var n: String = {"D1":"枕钢热电厂","D3":"城南供电所","D4":"城南自来水厂"}[kind]
			host=city.units.filter(func(u): return u.name==n)[0]
		await put(host.to_global(Service.SITES[kind].at+Vector3(0,.3,1.2)))
		host.finish_now()
		await frames(4)
		service=host._inner.get_node(kind+"实体营业工作台")
		print("—— ",kind," ",service.cfg.title)
		service.row().last=-1
		service.row().called=-1
		service.row().day=service.date
		service.row().done=0
		service.cancel()
		service.actor_targets.clear()
		service.actor_timer=2.0
		var cash: int=p.life.data.cash
		check(await use(service.start_spot),"对准实体领取牌按 E")
		check(service.active and service.carry.held.size()>0,"领取实体业务文件")
		check(await use(service.submit_spot),"可交验检查")
		check(service.active and p.life.data.cash==cash,"空单不付费")
		match kind:
			"D1":
				for i in 3:
					for j in service.req[i]: check(await use(service.handles[i]),"按实体配额钮")
				check(service.played==service.req,"三种服务积分与当日六分预算匹配")
			"D2":
				check(await use(service.field[service.sequence[1]]),"走到真实非首个天气观测牌")
				check(service.observations.is_empty(),"未按今日天气路线不记入")
				for i in service.sequence: check(await use(service.field[i]),"实走并记录风光观测点 %d"%i)
				check(service.observations==service.sequence,"实际天气巡察顺序完成")
			"D3":
				check(await use(service.handles[service.free_team]),"先尝试派可用队")
				check(service.chosen<0,"未核投诉不允许派队")
				check(await use(service.field[(service.report_site+1)%3]),"查另一客户片区")
				check(not service.confirmed,"错误片区不接受")
				check(await use(service.field[service.report_site]),"走到指定报障牌核实")
				check(service.confirmed,"待核报告确认")
				check(await use(service.handles[1-service.free_team]),"尝试分派忙碌外勤队")
				check(service.chosen<0,"忙碌队不重复派工")
				check(await use(service.handles[service.free_team]),"派空闲外勤队")
				check(service.chosen==service.free_team,"准确分派")
			"D4":
				var total := 0
				for i in 3:
					check(await use(service.field[i]),"走到水厂用量卡抄录 %d"%i)
					total+=service.readings[i][1]-service.readings[i][0]
				check(service.observations.size()==3,"三张不同用量卡抄齐")
				for j in total/10: check(await use(service.handles[0]),"实际计数器十位")
				for j in total%10: check(await use(service.handles[1]),"实际计数器个位")
				check(service.digits[0]*10+service.digits[1]==total,"正确累加模拟用量")
			"D5":
				check(await use(service.field[service.sequence[2]]),"到低优先级客户处")
				check(service.observations.is_empty(),"优先照顾舒适分最低户")
				for i in 2: check(await use(service.field[service.sequence[i]]),"实体走到客户门口回访")
				check(service.observations==service.sequence.slice(0,2),"两户优先回访单齐")
			"D6":
				for i in 3: check(await use(service.handles[i]),"尝试同一个预约时段")
				check(not service._appointment_ok(),"时段撞期不允许通过")
				for i in 3:
					var needed: int = (service.req[0]-1+i)%3
					for j in needed: check(await use(service.handles[i]),"轮换实体预约牌")
				check(service._appointment_ok(),"三位客户可用窗口匹配且不撞期")
		check(await use(service.submit_spot),"亲手交验业务文件")
		check(not service.active and service.carry.held.is_empty(),"交验后手里不留残物")
		check(p.life.data.cash==cash+service.cfg.pay and service.row().last==service.date,"只付一次真实计件收益")
		check(await use(service.start_spot),"完成后再领文件")
		check(not service.active and p.life.data.cash==cash+service.cfg.pay,"当天不可重复领奖")
		# 同事独立巡回办理，不给玩家额外工钱。真实站点运行物理帧。
		await put(service.to_global(Vector3(3.1,0,3.1)))
		var moved := false
		var from: Vector3 = service.actor.position
		for i in 60*90:
			await physics_frame
			if service.actor.position.distance_to(from)>.15: moved=true
			if service.row(false).called==service.date: break
		check(service.row(false).called==service.date,"同事独立完成该项业务")
		check(service.row().done==2 and p.life.data.cash==cash+service.cfg.pay,"同事业务计一次，不虚发玩家工资")
		check(moved or service.actor_phase=="今日已处理","工友真实执行路线")
		check(Book.valid(p.life.data.trade),"业务账沿用已验证的行业账结构")
		if kind=="D1":
			# 固定同事再次领业务的夹具，用真实的玩家位置阻挡其路线；不碰实际厂内设备。
			service.row().called=-1
			service.row().done=1
			service.actor.position=Vector3(-2.25,0,.75)
			service.actor_timer=.1
			service.actor_targets.clear()
			await put(service.to_global(Vector3(-1.65,0,.92)))
			for j in 120:
				await physics_frame
				if service.actor_wait: break
			check(service.actor_wait,"工友遇真实玩家阻挡主动等待")
			var stopped: Vector3=service.actor.position
			await frames(15)
			check(service.actor.position.distance_to(stopped)<.02,"不推开玩家也不穿过他")
			await put(service.to_global(Vector3(3.1,0,3.1)))
			for j in 1200:
				await physics_frame
				if service.row(false).called==service.date: break
			check(service.row(false).called==service.date,"让路后继续并正常结束业务")

		if kind in ["D3","D5","D6"]:
			await frames(4)
			check(service.dispatching or service.row(false).tried==service.date,"玩家分派后工友实际接回执外勤")
			check(service.actor_targets.size()>2 or service.row(false).tried==service.date,"工友有前往客户点的独立路线")
			# 交验日戳、NPC日戳和送达日戳互不覆盖。
			check(service.row().last==service.date and service.row().called==service.date,"业务与同事独立完成记录守恒")

		if kind=="D6":
			for j in 60*80:
				await physics_frame
				if service.row(false).tried==service.date: break
			check(service.row(false).tried==service.date,"玩家安排的预约回执经 NPC 实际送达")
			check(service.actor_targets.is_empty() and not service.actor_hand.visible,"送件工友返回并清空实物")
			check(service.row().done==2 and p.life.data.cash==cash+service.cfg.pay,"后续派送不再次支付或累加订单")
	# 跨日、退出归还、读档回收文件。
	ui.day_night.date+=1
	await frames(5)
	check(await use(service.start_spot),"新日可以重新接单")
	check(service.active,"新日领单")
	await put(service.to_global(Vector3(102,0,0)))
	await frames(8)
	check(not service.active and service.carry.held.is_empty(),"自由走远自动取消返回文件")
	check(await use(service.start_spot),"可回来重新领取")
	p.life.restore({"life":p.life.data.duplicate(true)})
	await frames(4)
	check(not service.active and service.carry.held.is_empty(),"读档丢弃未交验文件和预约")
	check(Book.valid(p.life.data.trade),"跨日恢复后旧行业账仍有效")
	print("公用营业业务失败数 ",failed)
	quit(0 if failed==0 else 1)
