extends SceneTree
## DREAM_TEST=1 XDG_DATA_HOME="$PWD/.godot/test/远郊行业" godot --headless --fixed-fps 60 --script res://工具/远郊行业测试.gd [-- 轻量]
## 实拍：改用 --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/远郊行业测试.gd -- 实拍
const Data := preload("res://脚本/远郊行业表.gd")
const Sites := preload("res://脚本/远郊行业站.gd")
const Book := preload("res://脚本/行业账.gd")
var ui
var p: Player
var travel: Travel
var lightweight := false
var photos := false
var fails := 0

class TestCity extends City:
	func _ready() -> void: pass
class TestTravel extends Travel:
	func _ready() -> void: set_physics_process(false)
class TestStation extends Node3D:
	var cases := {"duty":false}
	var duty := false
class TestHUD extends RefCounted:
	var atlas := {"places":{},"_city":Vector2.ZERO}
	var asks := {"visible":false,"who":""}
	func say(_message: String,_seconds := 4.0) -> void: pass

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool,title: String) -> void:
	print("通过 " if ok else "失败 ",title)
	if not ok: fails+=1
func frames(n: int) -> void:
	for i in n: await physics_frame
func aim(at: Vector3) -> void:
	var v := (at-p.eye()).normalized()
	p.look_to(atan2(-v.x,-v.z),asin(v.y))
func place(u: Node3D,at: Vector3,look: Vector3) -> void:
	p.velocity = Vector3.ZERO
	p.global_position = u.to_global(at)
	if not lightweight: travel._bound()
	await frames(8)
	aim(u.to_global(look))
	await frames(4)
	if lightweight: p._find_target()
func point(u: Node3D,spot: Node3D,extra := Vector3(0,0,1.22)) -> bool:
	var at: Vector3 = u.to_local(spot.get_child(0).global_position)
	await place(u,Vector3(at.x,0.24,at.z)+extra,at)
	var ok := p.target==spot
	check(ok,"实际射线 "+String(u.name)+" · "+spot.prompt()+" · "+str(p.target))
	if ok or lightweight: spot.use()
	return ok

func run() -> void:
	lightweight = "轻量" in OS.get_cmdline_user_args()
	photos = "实拍" in OS.get_cmdline_user_args()
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		quit(2); return
	if photos and DisplayServer.get_name()=="headless": quit(2); return
	if photos: DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	if lightweight: _standalone()
	else:
		change_scene_to_file("res://场景/主场景.tscn")
		await scene_changed
		await physics_frame
		ui = current_scene.get_node("界面")
		p = ui.player
		travel = ui.travel
		ui.day_night.running=false
		ui.day_night.date = DayNight.day_of(2026,6,12)
		ui.day_night.hour = 10.2
		travel.arrange(true)
	p.life.data.enabled=true
	p.life.data.cash=500
	await frames(14)
	var units = travel.city.units.filter(func(u): return u.has_meta("行业编号") and u.get_meta("行业编号") in Data.TASKS)
	check(units.size()==Data.SITES.size(),"新增八处实体单位")
	for u in units:
		print("验证 ",u.code," ",u.name," 坐标 ",u.position," 采样 ",u.terrain_samples," 坡道 ",u.ramp_end)
		if not lightweight:
			var site_anchor := Vector3(u.position.x,0,u.position.z)
			var prior: Vector3 = travel._base
			var anchor: Vector3 = travel._base_for(u.position)
			# 住宅优先；相邻服务点允许沿用已选原点的1500米滞回。
			# 只有实际存在的住宅/行业锚点且在门槛内才允许非本站原点。
			var valid_anchor := anchor==site_anchor
			var anchors: Array[Node3D] = [travel.birth_home,travel.house]
			for candidate in units:
				anchors.append(candidate)
			for candidate in anchors:
				if candidate==null or candidate==u: continue
				var at := Vector3(candidate.position.x,0,candidate.position.z)
				if anchor==at and site_anchor.distance_to(at)<(travel.OFF_HOUSE if prior==at else travel.TO_HOUSE):
					valid_anchor=true
			print("原点 ",u.code," 实选 ",anchor," 本站 ",site_anchor," 上一个 ",prior," 距离 ",anchor.distance_to(site_anchor))
			check(valid_anchor and anchor.distance_to(site_anchor)<travel.OFF_HOUSE,"真实注册工作区或住宅滞回原点")
			var before_city_position: Vector3 = p.global_position+prior
			travel._rebase(anchor)
			check((p.global_position+travel._base).distance_to(before_city_position)<0.02 and travel.city.position.distance_to(-anchor)<0.02,"换原点保持真实市区坐标连续")
		await place(u,Vector3(0,0.26,7),Vector3(-4.7,1.42,4.4))
		await frames(26)
		if lightweight:
			check(u.terrain_samples.min()>1.0 and u.position.y>u.terrain_samples[4],"斜坡夹具实际三角面取样并抬高平台")
		if not lightweight:
			check(p.global_position.distance_to(u.to_global(Vector3(0,0.02,7)))<1.2,"人物实际落在单位地面，不穿过地表")
			var gate: Vector3 = u.to_global(Vector3(0,0.05,8))
			check(p.bounded(gate).distance_to(gate)<0.01,"普通步行边界可达新单位")
			check(absf(u.ramp_end.y)<9.5,"坡道坡度在可步行范围")
			for z in [8.4,11.0,14.0,17.8]:
				var y := lerpf(0.005,u.ramp_end.y,(z-8.0)/11.0)
				var at: Vector3 = u.to_global(Vector3(0,y+0.6,z))
				var hit := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at,at-Vector3.UP*1.6,1|8))
				check(not hit.is_empty(),"真实坡道路面连续 "+str(z))
		check(ui.atlas.places.has(String(u.name)),"导航点已注册")
		check(u.boss_in() and u._paper.visible,"有实体领班和招工纸")
		check(u.points.size()==Data.TASKS[u.code].size() and u.source_items.size()==u.points.size(),"每件工单有唯一实物与工具")
		p.can_drive = false
		check(u.post._refuse()!="","未成年人受岗位限制")
		p.can_drive=true
		await place(u,Vector3(-4.95,0.22,6.06),Vector3(-4.95,1.05,4.05))
		check(p.target==u.chief.actor.get_meta("spot"),"能看到并对准真实领班")
		if not lightweight and not photos:
			u.chief.actor.get_meta("spot").use()
			await frames(70)
			check(ui.asks.asking(),"实际面对领班面谈")
			ui.asks.key(KEY_2)
			await frames(2)
			ui.asks.key(KEY_1)
			await frames(3)
		else: u.post._try()
		check(u.post.piece!=null and u.post.trying,"应聘试工")
		await work(u,0)
		check(u.post.row().on and u.post.row().owed>0,"试工录用并计件")
		if not u.post.row().on: continue
		await point(u,u.locker,Vector3(0,0,1.02))
		check(u.post.duty and travel.city.at_work()==u,"实体更衣上岗")
		for i in Data.TASKS[u.code].size():
			u.post._start(u.order(i))
			await work(u,i)
		check(u.completed.all(func(v): return v),"该行业所有工单实体成果可见")
		u.post._start(u.order(0))
		await work(u,0,false)
		var pieces: int = u.post.row().count
		check(u.provisional_index==0 and not u.completed[0],"未验收暂存结果")
		u.post.leave()
		check(u.provisional_index==-1 and u.active_parts[0].visible and not u.completed[0] and not u.carry.held and p.spare==null and u.post.row().count==pieces,"离岗撤回未验收工单，不多计件")
		var owed: int = u.post.row().owed
		var cash: int = p.life.data.cash
		u.post.meet()
		check(u.post.row().owed==0 and p.life.data.cash==cash+owed,"领真实现金")
		u.post.meet()
		check(p.life.data.cash==cash+owed and Book.valid(p.life.data.trade),"不能重领、行业账有效")
		u.post.locker()
		u.post._start(u.order(0))
		u._source()
		p.global_position += u.global_basis.x*86.0
		u.post._physics_process(46.0)
		check(not u.post.piece and not u.carry.held and p.spare==null,"自由走远归同事")
		u.post.reset()
		if photos: await photo(u)
	print("远郊行业测试失败数 ",fails)
	if lightweight:
		for u in units:
			u.set_physics_process(false)
			u.post.set_physics_process(false)
		travel.day_night.free()
		for node in [travel.city.estates,travel.city.juniors,travel.city.seniors,travel.city.tenants]: node.free()
	quit(1 if fails else 0)

func work(u,i: int,complete := true) -> void:
	if not u.post.piece: check(false,"没有工单"); return
	var task = u.post.piece
	var count: int = u.post.row().count
	check(u.source_items[i].visible,"真实待领样件 "+str(task.spec[1]))
	task.use(i)
	check(u._held==null,"无工具不能操作")
	u.delivery.use()
	check(u.post.row().count==count,"跳过现场不验收")
	await point(u,u.source)
	check(task.stage==1 and u.carry.held and not u.source_items[i].visible and p.spare!=null,"工具实体从架上进入手中")
	if not u.mine_checks.is_empty():
		u.points[i].use()
		check(u._held==null,"未核对现场记录不能操作设备")
		u.mine_checks[(i+1)%u.mine_checks.size()].use()
		check(not task.checked,"错查验点不推进工单")
		await point(u,u.mine_checks[i],Vector3(0,0,1.54))
		check(task.checked,"对应现场记录已核对")
		var selected: int = task.required_sample
		check(u._check_status[i].text==task.check_reading and u.sample_spots[i][selected].label==task.check_reading,"现场读数对应实体铭牌")
		u.points[i].use()
		check(u._held==null,"核对记录后仍要先取实物")
		u.sample_spots[i][(selected+1)%u.sample_spots[i].size()].use()
		check(not task.sample_taken and u._borrowed_sample.x==-1,"错件仍留在架上")
		await point(u,u.sample_spots[i][selected],Vector3(0,0,1.25))
		check(task.sample_taken and not u._sample_models[i][selected].visible and u.carry._node.mesh==u._sample_models[i][selected].mesh,"配对件从架上进入手中")
		if not complete:
			u.drop_item()
			check(not task.checked and not task.sample_taken and task.stage==0 and u._sample_models[i][selected].visible and not u.carry.held,"归还样件复原配对架")
			await point(u,u.source)
			await point(u,u.mine_checks[i],Vector3(0,0,1.54))
			await point(u,u.sample_spots[i][selected],Vector3(0,0,1.25))
	u.points[(i+1)%u.points.size()].use()
	check(u._held==null,"错误设备拒绝")
	var at: Vector3 = u.to_local(u.points[i].get_child(0).global_position)
	await place(u,Vector3(at.x,0.23,at.z+1.25),at)
	check(p.target==u.points[i],"实际射线可对准 "+str(task.spec[3]))
	# 断言错误仍记录，继续检查工资/清理，不把射线错误隐瞒。
	p.target = u.points[i]
	p.touch_keys[KEY_E]=1.0
	u.points[i].use()
	task.tick(1.1)
	check(u._working==i,"按住才发生设备状态反馈")
	p.touch_keys.erase(KEY_E)
	task.tick(0.2)
	check(task.progress==0.0 and u._working==-1 and u.active_parts[i].visible and u.post.row().count==count,"松手中断复位，无工资")
	p.touch_keys[KEY_E]=1.0
	u.points[i].use()
	task.tick(4.0)
	p.touch_keys.erase(KEY_E)
	check(task.stage==2 and u.ready_for_delivery(i) and not u.completed[i] and u.post.row().count==count,"现场实体变化，交接前不计件")
	if not complete: return
	await point(u,u.delivery)
	check(not u.post.piece and u.completed[i] and u.repaired_parts[i].visible and u.post.row().count==count+1 and not u.carry.held and p.spare==null,"验收、计件现金记录和工具清理")
	if not u.sample_spots.is_empty():
		check(u._borrowed_sample.x==-1 and u._sample_models[i].all(func(m): return m.visible),"交接后配对架补齐")
	if u.lights[i]: check(u.lights[i].visible,"已修公共灯真实发光")
	if u.code=="N5" and i==1:
		var from: Vector3 = u.visitor.at
		await frames(25)
		check(u._visitor_depart and u.visitor.at.z>from.z,"指路验收后游客真实沿开放步道行走")

func _standalone() -> void:
	var test := Node3D.new()
	root.add_child(test)
	current_scene = test
	var town := TestCity.new()
	test.add_child(town)
	town.station = TestStation.new()
	town.add_child(town.station)
	town.firehouse = TestStation.new()
	town.add_child(town.firehouse)
	travel = TestTravel.new()
	travel.day_night = DayNight.new()
	travel.day_night.running=false
	travel.day_night.hour=10.2
	travel.day_night.date=DayNight.day_of(2026,6,12)
	travel.city=town
	travel.in_city=true
	test.add_child(travel)
	p = load("res://场景/玩家.tscn").instantiate()
	test.add_child(p)
	p.set_physics_process(false)
	travel.player=p
	ui=TestHUD.new()
	town.units=Sites.settle()
	# 轻量测试也给每处真实倾斜三角面，覆盖采样机制，而非把八处当同一平地。
	var ground := Node3D.new()
	ground.name = "大地"
	town.add_child(ground)
	for i in Data.SITES.size():
		var m := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(54,54)
		m.mesh = plane
		m.position = Vector3(Data.SITES[i][4].x,4.0+i*1.6,Data.SITES[i][4].y)
		m.rotation = Vector3(0.035,0.0,0.045)
		ground.add_child(m)
	for u in town.units:
		town.add_child(u)
		u.build()
		u.link(travel,ui)

func photo(u: Node3D) -> void:
	# 新增场景只拍真实游戏现场，窗口可见才执行；不以 headless 图冒充。
	await place(u,Vector3(0,0.22,12),Vector3(0,1.3,-2.2))
	for i in 10: await RenderingServer.frame_post_draw
	var out := "res://.godot/远郊行业实拍"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	root.get_texture().get_image().save_png(out+"/"+u.code+"_"+String(u.name)+".png")
	print("实拍 ",u.code)
