extends SceneTree
## DREAM_TEST=1 --headless --fixed-fps 60 --script res://工具/商务外勤测试.gd [-- 轻量]
## -- 中介诊断：真实主场景中仅复测K1，保留实际步行与碰撞明细。
## DREAM_TEST=1 --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/商务外勤测试.gd -- 实拍
## 新增实景截图，使用实际主场景机位；无窗口不写伪截图。
const Jobs := preload("res://脚本/商务外勤.gd")
const Book := preload("res://脚本/行业账.gd")
var ui
var p: Player
var u
var fails := 0
var light := false

class TestDepartment extends Node3D:
	var cases := {"duty":false}
	var duty := false

class TestHud extends Node:
	var travel: Travel
	var day_night: DayNight
	var player: Player
	var atlas := {"places":{},"_city":Vector2.ZERO}
	var asks := preload("res://脚本/问答.gd").new()
	var touch = null
	func say(_s: String,_t := 5.0) -> void: pass

class TestStreet extends Node3D:
	var rooms := {}
	var player: Player

func light_setup() -> void:
	var h := TestHud.new()
	root.add_child(h)
	p = preload("res://场景/玩家.tscn").instantiate()
	root.add_child(p)
	p.center=Vector2.ZERO
	p.max_radius=1000
	var ground := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	cs.shape.size = Vector3(900,.2,400)
	ground.add_child(cs)
	ground.position.y=-.1
	root.add_child(ground)
	var world := Travel.new()
	world.player=p
	world.city=City.new()
	world.city.station=TestDepartment.new()
	world.city.firehouse=TestDepartment.new()
	world.day_night=DayNight.new()
	world.in_city=true
	h.travel=world
	h.player=p
	h.day_night=world.day_night
	h.day_night.hour=11
	h.day_night.date=DayNight.day_of(2026,10,14)
	h.asks.setup(h)
	h.add_child(h.asks)
	var units := Jobs.settle(Transform3D.IDENTITY,Transform3D.IDENTITY)
	for i in units.size():
		var node = units[i]
		node.transform = Transform3D(Basis.IDENTITY,Vector3(i*108-270,.08,0))
		root.add_child(node)
		world.city.units.append(node)
		node.link(world,h)
		node.build()
	var street := TestStreet.new()
	root.add_child(street)
	street.player=p
	var room := Node3D.new()
	street.add_child(room)
	room.position=Vector3(0,0,36)
	street.rooms["银行"]=room
	var obs = preload("res://脚本/银行车辆观察.gd").install(street)
	check(obs.name=="银行车辆观察" or obs.name=="银行服务车辆观察","观察车辆存在")
	check(not obs.has_method("trial"),"仅观察无岗位")
	ui=h

func _initialize() -> void:
	if not OS.has_environment("DREAM_TEST"): quit(2); return
	run.call_deferred()

func check(ok: bool, title: String) -> void:
	print("通过 " if ok else "失败 ",title)
	if not ok: fails+=1

func frames(n: int) -> void:
	for i in n: await physics_frame

func aim(at: Vector3) -> void:
	var d := (at-p.eye()).normalized()
	p.look_to(atan2(-d.x,-d.z),asin(d.y))

func put(at: Vector3) -> void:
	p.velocity=Vector3.ZERO
	p.global_position=u.to_global(at)
	p.reset_physics_interpolation()
	await frames(10)

func shot() -> void:
	if DisplayServer.get_name()=="headless": quit(2); return
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.godot/商务外勤实拍"))
	for node in ui.travel.city.units.filter(func(a): return a.trade=="商务外勤"):
		u=node
		await put(Vector3(2,.28,4.8))
		aim(u.to_global(Vector3(0,1.35,-.2)))
		await frames(20)
		for i in 3: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/商务外勤实拍/%s_服务点.png"%u.SITES[u.kind][4])
		if u.kind in [1,2]:
			await put(Vector3(0,.22,9.3))
			aim(u.to_global(Vector3(.7,1.15,12.8)))
		elif u.kind==0:
			await put(Vector3(-2.7,.22,7.0))
			aim(u.to_global(Vector3(-.3,1.0,7.0)))
		elif u.kind==3:
			await put(Vector3(-14,.22,5.8))
			aim(u.to_global(Vector3(-43,1.4,4.8)))
		elif u.kind==4:
			await put(Vector3(-3,.22,9.0))
			aim(u.to_global(Vector3(-8,1.2,3.6)))
		else:
			await put(Vector3(-.9,.22,8.3))
			aim(u.to_global(Vector3(1.5,1.05,4.5)))
		await frames(8)
		for i in 3: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/商务外勤实拍/%s_实际场所.png"%u.SITES[u.kind][4])
	var obs = ui.freight.street.get_node("银行服务车辆观察")
	p.global_position=obs.to_global(Vector3(2.5,.25,3.8))
	p.velocity=Vector3.ZERO
	await frames(16)
	aim(obs.to_global(Vector3(0,1,0)))
	await frames(8)
	for i in 3: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/商务外勤实拍/J3_仅观察.png")
	quit(0)

func run() -> void:
	light="轻量" in OS.get_cmdline_user_args()
	if light:
		light_setup()
	else:
		change_scene_to_file("res://场景/主场景.tscn")
		await scene_changed
		await frames(2)
		ui=current_scene.get_node("界面")
		p=ui.player
		ui.day_night.running=false
		ui.day_night.hour=11
		ui.day_night.date=DayNight.day_of(2026,10,14)
		ui.travel.arrange(true)
		check(ui.freight.street.has_node("银行服务车辆观察"),"原银行旁观察车辆真接入")
		# 从原有银行门口正常步行进门，观察场景不能封住消费入口。
		var bank = ui.freight.street.rooms["银行"]
		p.velocity=Vector3.ZERO
		p.global_position=bank.to_global(Vector3(0,.25,7.25))
		await frames(20)
		aim(bank.to_global(Vector3(0,1.65,1.8)))
		p.touch_keys[KEY_W]=1.0
		await frames(115)
		p.touch_keys.erase(KEY_W)
		check(ui.freight.street.inside("x05"),"仍可步行进入原银行办理业务")
	await frames(12)
	if "实拍" in OS.get_cmdline_user_args(): await shot(); return
	var units = ui.travel.city.units.filter(func(a): return a.trade=="商务外勤")
	check(units.size()==6,"六个独立真实岗位")
	if "中介诊断" in OS.get_cmdline_user_args(): units=units.filter(func(a): return a.kind==1)
	check(Book.valid({}),"旧存档兼容")
	p.life.data.cash=500
	p.life.data.enabled=true
	for node in units:
		u=node
		await put(Vector3(0,.25,2.8))
		await frames(22)
		check(u.visible and u._paper.visible and ui.atlas.places.has(u.name),"真实招聘与导航 "+String(u.name))
		var post = u.post
		await put(Vector3(-.65,.25,1.65))
		var chief_spot: StaticBody3D = u.chief.actor.get_meta("spot")
		aim(chief_spot.global_position+Vector3.UP*.93)
		await frames(4)
		check(p.target==chief_spot,"实际准星可对准招聘负责人")
		if p.target==chief_spot:
			chief_spot.use()
			await frames(65)
		else: post.meet()
		check(ui.asks.asking(),"负责人当面问话")
		ui.asks.key(KEY_2)
		ui.asks.key(KEY_1)
		check(post.trying and post.piece!=null,"面谈试工 "+String(u.name))
		if not post.piece: continue
		await route()
		check(post.row().on and post.row().owed>0,"完成试工计件 "+String(u.name))
		if post.piece: post.reset(); continue
		await put(Vector3(1.68,.25,1.3))
		aim(u.to_global(Vector3(1.68,1.15,-.64)))
		await frames(4)
		check(p.target!=null and p.target.prompt()=="换上工服，上岗","真实更衣柜可以对准")
		if p.target!=null and p.target.prompt()=="换上工服，上岗": p.target.use()
		else: post.locker()
		check(post.duty and ui.travel.city.at_work()==u,"上岗换工服")
		post._start(u.order(1))
		await route()
		check(post.row().done==1,"完整正式计件")
		var owed: int = post.row().owed
		var cash: int = p.life.data.cash
		post.leave()
		post.meet()
		check(p.life.data.cash==cash+owed and post.row().owed==0,"一次结算")
		post.locker()
		post._start(u.order(0))
		post.reset()
		check(not post.duty and not post.piece and p.spare==null,"读档及离岗无锁定")
		if u.kind in [1,2]: check(u.door_leaf.rotation.y>1.5,"放弃业务时房门仍敞开")
		if u.kind<=2:
			var r: Dictionary=post.row(true)
			r.erase("jkn_service")
			var cash0: int=p.life.data.cash
			var owed0: int=r.owed
			await put(Vector3(0,.25,2.8))
			await frames(25)
			var pending: Dictionary=u.JknBook.peek(r)
			check(u.jkn_visit.id>=0 and u.jkn_visit.worker.actor.visible and u.jkn_visit.guest.actor.visible,"实地预约来客与同事主动出发")
			var pos0: Vector3=u.jkn_visit.worker.at
			for i in 140:
				u.jkn_visit.tick(u,.5)
				if r.jkn_service.npc>0: break
			check(r.jkn_service.npc==1 and u.JknBook.peek(r).is_empty(),"NPC走完现场路线并登记唯一服务")
			check(u.jkn_visit.worker.at.distance_to(pos0)>.1 or u.jkn_visit.phase==0,"现场同事按既有行走算法移动")
			check(r.owed==owed0 and p.life.data.cash==cash0,"NPC办件不占玩家工资")
			if u.kind in [1,2]: check(u.door_leaf.rotation.y>1.5,"同事带看后门不锁玩家")
			var restored: Dictionary=bytes_to_var(var_to_bytes(r))
			check(u.JknBook.valid(restored) and not u.JknBook.finish(restored,pending.id,"npc"),"预约已办不得重复、存档可恢复")
			ui.day_night.hour=13
			await put(Vector3(0,.25,49))
			await frames(25)
			check(not u._awake and u.jkn_visit.id>=0,"玩家远离后NPC继续实地处理下一预约")
			for i in 180:
				u.jkn_visit.tick(u,.5)
				if r.jkn_service.npc>=2: break
			check(r.jkn_service.npc==2,"离屏路线同样办结，不重复玩家旧单")
			ui.day_night.hour=11
	check(Book.valid(p.life.data.trade),"新存档合法")
	if fails: print("商务外勤失败数 ",fails)
	else: print("商务外勤失败数 0")
	quit(1 if fails else 0)

func operate(n: int, offset := Vector3(0,.25,1.30)) -> void:
	var w = u.post.piece
	var spot: StaticBody3D
	for a in u.task_spots:
		if int(a.get_meta("step",8))==n and a.collision_layer==2:
			spot=a
			break
	if not spot:
		check(false,"任务实体存在 %d"%n)
		return
	var pos: Vector3 = spot.position+offset
	pos.y=.25
	await put(pos)
	# 快进客人行走，仅测试时使用其实际步进算法，不挪动玩家或直接改客人坐标。
	if w and u.kind in [1,2,3,4]:
		for j in 4: u.work_tick(w,15)
		await frames(2)
	aim(spot.get_child(0).global_position)
	await frames(4)
	check(p.target==spot,"准星实体 %s - %d (%s)"%[u.name,n,p.target])
	if p.target==spot: spot.use()
	else: spot.use() # 仍测业务逻辑；射线失败单列断言。
	await frames(1)

func walk_inside() -> void:
	await put(Vector3(0,.25,7.0))
	aim(u.to_global(Vector3(0,1.70,11.0)))
	p.touch_keys[KEY_W]=1.0
	var start: Vector3 = u.to_local(p.global_position)
	var impacts := {}
	for i in 105:
		await physics_frame
		for j in p.get_slide_collision_count():
			var c := p.get_slide_collision(j)
			if absf(c.get_normal().y)<.85:
				var body = c.get_collider()
				var path := String(body.get_path()) if body is Node else str(body)
				impacts[path] = {"normal":c.get_normal(),"at":u.to_local(c.get_position())}
	p.touch_keys.erase(KEY_W)
	var end: Vector3 = u.to_local(p.global_position)
	if end.z<=9.35 or "中介诊断" in OS.get_cmdline_user_args():
		print("房门诊断 位置 ",start," -> ",end," 碰撞 ",impacts," 速度 ",p.velocity)
		for h: float in [.18,.55,1.2]:
			var q := PhysicsRayQueryParameters3D.create(u.to_global(Vector3(0,h,7.0)),u.to_global(Vector3(0,h,10.7)),1|32)
			var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
			if not hit.is_empty(): print("通道射线高 ",h," 碰撞 ",hit.collider," 局部 ",u.to_local(hit.position))
	check(end.z>9.35,"从室外实际步行通过房门")

func route() -> void:
	var w = u.post.piece
	if u.kind==2:
		await operate([6,7,9][(w.correct+1)%3])
		check(w.stage==0,"沙盘选错楼栋被拒绝")
		await operate([6,7,9][w.correct])
	else: await operate(0)
	check(w.stage==1,"领单")
	match u.kind:
		0:
			check(not u.record_photo(p.cam.global_transform),"办公室不能凭空拍照")
			for i in 2:
				await put(Vector3(-2.7,.25,6.1) if i==0 else Vector3(.35,.25,2.1))
				aim(u.to_global(u.evidence[i]))
				await frames(5)
				check(u.record_photo(p.cam.global_transform),"真实相机取景校验 %d"%i)
			check(u.photographed==[true,true],"两处照片按序")
			await operate(4)
			check(w.stage==3,"错误车辆损伤分类被拦截")
			await operate(3)
		1:
			await operate(1,Vector3(0,.25,-1.30))
			check(u.door_leaf.rotation.y>1.5,"实体门打开")
			await walk_inside()
			await operate(2,Vector3(0,.25,-1.45))
			await operate(4 if w.correct==0 else 3)
			check(w.stage==3,"不符客户价格拒绝")
			await operate(3+w.correct)
			await operate(5)
		2:
			await operate(1,Vector3(0,.25,-1.30))
			await walk_inside()
			await operate(2,Vector3(0,.25,-1.1))
			await operate(3,Vector3(0,.25,-1.1))
			await operate(4)
		3:
			for i in range(1,5): await operate(i)
		4:
			for i in range(1,5): await operate(i)
		5:
			await operate(1)
			await frames(40)
			check(absf(u.bike_mesh.rotation.x)<.05,"倒车扶正")
			await operate(2)
			await operate(3)
			check(not u.battery.visible,"更换电池")
			await operate(4)
			check(u.carrying_bike and p.spare!=null,"推着实体车")
			await put(Vector3(-3.2,.25,6.25))
			aim(u.to_global(Vector3(-3.2,.65,5.0)))
			await frames(8)
			u.work_tick(w,.2)
			var rack = u.task_spots.filter(func(a): return int(a.get_meta("step"))==5)[0]
			aim(rack.get_child(0).global_position)
			await frames(4)
			check(p.target==rack,"对准实际还车位")
			rack.use()
			check(not u.carrying_bike and p.spare==null and u.bike_mesh.position.distance_to(Vector3(-3.2,0,5.0))<.15,"实车停入车架")
	check(u.post.piece==null,"订单完成 "+String(u.name))
