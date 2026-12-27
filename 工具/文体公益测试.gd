extends "res://工具/物流测试.gd"

func interact(u: Node3D, spot: StaticBody3D, title: String) -> void:
	var c := spot.get_child(0) as CollisionShape3D
	var at := spot.to_global(c.position)
	var local := u.to_local(at)
	p.global_position = u.to_global(Vector3(local.x,.04,local.z+1.25))
	p.velocity = Vector3.ZERO
	await frames(2)
	aim(at)
	await frames(3)
	check(p.target==spot,title+" · 准星命中")
	if p.target==spot: press()
	else: spot.use()
	await frames(2)

# -- fixture：低内存诊断模式，仍使用真正的 Player、海盗船、工作单位和射线交互。
class SmallCity extends City:
	func _enter_tree() -> void: pass
	func _ready() -> void: pass

class SmallStation extends Node3D:
	var cases := {"duty":false}
	var duty := false

class SmallAtlas:
	var places := {}
	var _city := Vector2.ZERO

class SmallAsks:
	var visible := false
	var who := ""

class SmallHUD:
	var atlas := SmallAtlas.new()
	var asks := SmallAsks.new()
	func say(words: String,_sec: float) -> void: print(words)

var fixture := false
var fixture_park: Node3D
var fixture_tick: Callable
func setup_fixture() -> void:
	var scene := Node3D.new()
	root.add_child(scene)
	current_scene = scene
	var c := SmallCity.new()
	current_scene.add_child(c)
	p = preload("res://场景/玩家.tscn").instantiate()
	current_scene.add_child(p)
	p.max_radius = 1000
	var s := Shaper.quick()
	s.solid_box(-100,-1,-180,180,0.16,100,Shaper.CONCRETE,Color.WHITE)
	current_scene.add_child(s.build("诊断地面"))
	travel = Travel.new()
	travel.city = c
	travel.player = p
	travel.day_night = DayNight.new()
	travel.day_night.running = false
	travel.day_night.hour = 10
	travel.in_city = true
	c.station = SmallStation.new()
	c.firehouse = SmallStation.new()
	c.add_child(c.station)
	c.add_child(c.firehouse)
	c.park = preload("res://脚本/游乐园.gd").new()
	fixture_park = c.park
	c.add_child(c.park)
	c.park.set_physics_process(false)
	c.park.travel = travel
	c.park.player = p
	c.park.open = true
	var ship = preload("res://脚本/游乐项目.gd").Ship.new()
	ship.park = c.park
	c.park.add_child(ship)
	ship.position = Vector3(18,0,-14)
	ship.build()
	c.park.rides.assign([ship,ship,ship])
	fixture_tick = func(): ship.tick(1.0/60,c.park.runs(ship))
	physics_frame.connect(fixture_tick)
	ui = SmallHUD.new()
	var kiosk = preload("res://脚本/文体公益.gd")
	c.units = kiosk.create(Transform3D.IDENTITY,Transform3D(Basis.IDENTITY,Vector3(100,0,0)))
	for u in c.units:
		c.add_child(u)
		u.link(travel,ui)
		u.build()

func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		quit(2)
		return
	seed(7)
	fixture = "fixture" in OS.get_cmdline_user_args()
	if fixture:
		setup_fixture()
	else:
		change_scene_to_file("res://场景/主场景.tscn")
		await scene_changed
		await frames(8)
		ui = current_scene.get_node("界面")
		travel = ui.travel
		p = travel.player
		ui.day_night.running = false
		ui.day_night.hour = 10
		travel.arrange(true)
		ui.freight.auto = false
	p.life.data.enabled = true
	p.life.data.cash = 500
	await frames(20)
	var park = travel.city.get_node("星河乐园场务站")
	var vol = travel.city.get_node("星华广场志愿服务站")
	check(park in travel.city.units and vol in travel.city.units,"实际开放世界单位注册")
	check(park.ship==travel.city.park.rides[2],"使用原游乐设备")
	check(ui.atlas.places.has(park.name) and ui.atlas.places.has(vol.name),"地图可导航")
	# 第一单试工：访客身高；故意选错；演练压杠、真实启动、捡纸；上岗中断清理。
	await put(park,Vector3(0,.12,1.8))
	await frames(20)
	if not fixture: travel.city.park._hours()
	check(park.boss_in(),"乐园班次")
	# 新檐灯按时段启用，不干扰白天环境光。队列只在尺侧，正面和横向出口可通过。
	travel.day_night.hour = 18.3
	await frames(30)
	check(park._lamps.all(func(l): return l.visible),"傍晚近处站台灯亮")
	travel.day_night.hour = 10
	await frames(30)
	check(park._lamps.all(func(l): return not l.visible),"白天关闭额外光照")
	await put(park,Vector3(35,.12,25))
	await frames(35)
	var near_clock: float = park._near_clock
	await frames(30)
	check(not park._detail_near and is_equal_approx(near_clock,park._near_clock),"远距离不反复做空闲视觉动画")
	await put(park,Vector3(0,.12,1.8))
	await frames(30)
	check(park._detail_near,"回到近处恢复细节")
	check(park.held_litter.mesh==park.litter.get_child(0).mesh and park.falling_litter.mesh==park.held_litter.mesh,"拾取、持有及投放复用同一模型")
	check(park.control_indicators[0].mesh==park.control_indicators[1].mesh and park.control_indicators[0].mesh==vol.guide_lenses[0].mesh,"两站指示灯复用同一网格")
	var art := preload("res://脚本/文体公益陈设.gd")
	check(art.lens(Color("d88d36"),true)==art.lens(Color("d88d36"),true),"同状态同色材质复用")
	var q := PhysicsRayQueryParameters3D.create(park.to_global(Vector3(0,.7,3.3)),park.to_global(Vector3(0,.7,.9)),1)
	check(p.get_world_3d().direct_space_state.intersect_ray(q).is_empty(),"正面通道无碰撞阻隔")
	q = PhysicsRayQueryParameters3D.create(park.to_global(Vector3(-3,.65,3.4)),park.to_global(Vector3(2,.65,3.4)),1)
	check(p.get_world_3d().direct_space_state.intersect_ray(q).is_empty(),"园路横向出口无阻挡")
	park.post._try()
	var task = park.post.piece
	check(task and task.variant==0 and park.ship.staff_hold,"派发检票，暂候停稳检查")
	await interact(park,park.post_spots[0],"量身高")
	check(task.stage==1 and park.measure_text.text=="测量中","身高尺开始测量动画")
	task.use(1)
	check(task.stage==1,"读尺未完成不能提前放行")
	check(await until(func(): return park.measure_text.text=="1.55 米",3),"游客走到身高尺并读出数值")
	check(absf(park.gauge_bar.position.y-1.55)<.03,"实体滑尺高度正确")
	await interact(park,park.post_spots[2],"误劝退")
	check(task.stage==1 and park.cap_down[2]>0.0,"错误判定拒绝且实体按钮下压")
	await interact(park,park.post_spots[1],"放行")
	check(task.stage==2,"放行高于身高线的游客")
	await interact(park,park.post_spots[3],"压杠")
	check(task.stage==3 and park.restraint_goal==0,"实体教学安全杠开始闭合")
	task.use(4)
	check(not task.launched,"教学压杠未闭合不得启动")
	check(await until(func(): return is_zero_approx(park.restraint.rotation.x),2),"实体教学安全杠平滑闭合")
	# 等候原海盗船实际一圈结束，无需强置 running。
	await until(func(): return not park.ship.running,65.0)
	await interact(park,park.post_spots[4],"启动")
	check(await until(func(): return task.stage==4,5),"原海盗船开始运行，不是演示假动画")
	check(park.litter.visible and park.control_text.text=="运行中","运行指示与站外清理物件出现")
	task.use(6)
	check(task.stage==4 and not park.trash_held,"未拾取不能投放")
	await interact(park,park.litter_spot,"捡废纸")
	check(task.stage==5 and park.trash_held and park.held_litter.visible and p.spare==park.drop_point,"废纸实际拿在手里，尚未结件")
	park.drop_point.use()
	check(task.stage==4 and not park.trash_held and p.spare==null and park.litter.visible,"自由暂放废纸，重新出现于清理点")
	await interact(park,park.litter_spot,"重新捡起")
	check(park.trash_held and not park.post.row().on,"只捡不投不会提前计件")
	await interact(park,park.bin_spot,"投入分类桶")
	check(task.stage==6 and park.bin_lid_goal<0 and p.spare==null and park.falling_litter.visible,"打开实际桶盖并将废纸投入，手离开")
	check(await until(func(): return park.post.row().on,3),"投入完成才记录试工工资")
	check(park.post.row().count==1 and not park.litter.visible and not park.held_litter.visible,"单件工资只记一次")
	check(await until(func(): return is_zero_approx(park.bin_lid.rotation.x),2),"桶盖回位")
	park.post.locker()
	check(park.post.duty and travel.city.at_work()==park,"正式上岗")
	var short = park._order(1)
	park.post._start(short)
	short.use(0)
	check(await until(func(): return park.measure_text.text=="1.05 米",3),"矮个游客完成实体测量")
	short.use(1)
	check(short.stage==1,"矮个游客不放行")
	short.use(2)
	check(short.stage==2,"正确劝退")
	park.post.leave()
	check(not park.ship.staff_hold and not park.visitor.visible and not park.post.duty and park.measure_text.text=="待测" and park.restraint_goal==-PI/2,"中断后原设备正常、清场、指示归位")
	var owed: int = park.post.row().owed
	var cash: int = p.life.data.cash
	park.post.meet()
	check(owed>0 and p.life.data.cash==cash+owed and park.post.row().owed==0,"领取工资一次")
	park.post._settle(park.post.row(true))
	check(p.life.data.cash==cash+owed,"不重复发钱")
	# 带路：通过真实实体地图、对话与路标，NPC自己走，不直接跳到目的地。
	await put(vol,Vector3(0,.12,1.8))
	await frames(28)
	travel.day_night.hour = 18.3
	await frames(30)
	check(vol._lamps.size()==3 and vol._lamps.all(func(l): return l.visible),"黄昏营业导览板任务灯与檐灯")
	travel.day_night.hour = 10
	await frames(30)
	check(vol._lamps.all(func(l): return not l.visible),"白天关闭牌面局部任务灯")
	vol.post._try()
	task = vol.post.piece
	check(task and task.stage==0,"志愿试工")
	await interact(vol,vol.post_spots[0],"拿导览图")
	check(task.stage==1 and not vol.map_routes[0].visible and vol.guide_text.text.contains("玻璃圆顶"),"领取导览地图，显示游客目的地")
	task.use(1)
	check(task.stage==1 and not task.mapped,"未确认地图不能带客")
	await interact(vol,vol.post_spots[3],"错按旗台路线")
	check(not task.mapped and vol.guide_routes.all(func(r): return not r.visible),"误选会拒绝且不高亮错误路线")
	await interact(vol,vol.post_spots[2],"正确选择圆顶路线")
	check(task.mapped and vol.guide_routes[0].visible and vol.map_routes[0].visible and vol.guide_text.text.contains("米"),"实体大图、小图及距离一致")
	task.use(4)
	check(not task.mapped and vol.guide_routes.all(func(r): return not r.visible),"已选对后误选可纠错，旧路线复位")
	await interact(vol,vol.post_spots[2],"重新核对圆顶")
	await frames(28)
	await interact(vol,vol.post_spots[1],"交图给游客")
	check(task.stage==2 and vol.visitor_leaflet.visible and not vol.tray_leaflet.visible,"游客拿到导览纸后亲身跟随")
	var walk := PhysicsRayQueryParameters3D.create(vol.to_global(Vector3(3.4,.70,1.5)),vol.to_global(Vector3(-7,.70,4)),1)
	check(p.get_world_3d().direct_space_state.intersect_ray(walk).is_empty(),"新增导览牌不阻断原游客步行方向")
	check(vol.marker.visible and vol.marker_back_text.text==vol.marker_text.text,"动态路标双面可读")
	var arrow_y: float = vol.marker_arrow.position.y
	await frames(15)
	check(not is_equal_approx(arrow_y,vol.marker_arrow.position.y),"引导牌标记轻微动效")
	task.use(2)
	check(task.waypoint==0,"游客未到不能提前确认")
	# 每米沿预设铺地伴走，测试不直接移动NPC。
	for target: Vector3 in task.route.duplicate():
		var from: Vector3 = vol.visitor.position
		for n in maxi(1,ceili(from.distance_to(target))):
			var v := from.lerp(target,float(n+1)/maxi(1,ceili(from.distance_to(target))))
			p.global_position = vol.to_global(v+Vector3(0,.1,0.8))
			p.velocity = Vector3.ZERO
			await frames(46)
		check(await until(func(): return vol.visitor.position.distance_to(target)<.5,6),"游客走到 "+str(target))
		await interact(vol,vol.marker_spot,"路标确认")
	check(task.stage==3,"已到玻璃圆顶")
	await interact(vol,vol.marker_spot,"道别")
	check(vol.post.row().on and vol.post.row().count==1 and not vol.marker.visible and not vol.visitor_leaflet.visible and vol.tray_leaflet.visible and vol.guide_routes.all(func(r): return not r.visible) and vol.map_routes.all(func(r): return not r.visible),"志愿服务完成，计件补贴，地图和导览纸归位")
	vol.post.locker()
	vol.post._start(vol._order(1))
	check(vol.post.piece.route.size()==3,"另一条路线到国旗台")
	task = vol.post.piece
	task.use(0)
	task.use(4)
	check(task.mapped and vol.guide_routes[1].visible and not vol.guide_routes[0].visible,"国旗台路线按真实目的地高亮")
	task.use(1)
	# 另一条路也必须由 NPC 实际走完，不是只检查路标数据。
	for target: Vector3 in task.route.duplicate():
		var from: Vector3 = vol.visitor.position
		var steps := maxi(1,ceili(from.distance_to(target)))
		for n in steps:
			var v := from.lerp(target,float(n+1)/steps)
			p.global_position = vol.to_global(v+Vector3(0,.1,0.8))
			p.velocity = Vector3.ZERO
			await frames(46)
		check(await until(func(): return vol.visitor.position.distance_to(target)<.5,6),"国旗台路线节点 "+str(target))
		await interact(vol,vol.marker_spot,"国旗台路标")
	check(task.stage==3,"国旗台真实抵达")
	await interact(vol,vol.marker_spot,"国旗台道别")
	check(vol.post.row().count==2 and vol.post.row().done==1,"正式班完成第二件")
	vol.post._start(vol._order(0))
	vol.post.leave()
	check(not vol.marker.visible and not vol.visitor.visible and not vol.post.duty and vol.map_routes.all(func(r): return not r.visible),"自由下班清场")
	check(preload("res://脚本/行业账.gd").valid(p.life.data.trade),"行业存档可读")
	if fixture:
		physics_frame.disconnect(fixture_tick)
		for node in [travel.city.estates,travel.city.juniors,travel.city.seniors,travel.city.tenants,fixture_park.toss,fixture_park.crowd]:
			node.free()
		travel.in_city = false
		travel.day_night.free()
		travel.free()
	print("文体公益失败数 ",failed)
	quit(failed)
