extends SceneTree
## DREAM_TEST=1 XDG_DATA_HOME="$PWD/.godot/test/维护" godot --headless --fixed-fps 60 --script res://工具/场地维护测试.gd
## 实拍：同样设 DREAM_TEST，--windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/场地维护测试.gd -- 实拍
const Book := preload("res://脚本/行业账.gd")
var fails := 0
var ui
var p: Player
var travel: Travel
var photos := false
var lightweight := false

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
func place(unit: Node3D,at: Vector3,look: Vector3) -> void:
	p.velocity = Vector3.ZERO
	p.global_position = unit.to_global(at)
	await frames(8)
	aim(unit.to_global(look))
	await frames(4)
	if lightweight: p._find_target()

func shot(unit: Node3D,tag: String) -> void:
	for i in 5: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/"+String(unit.name)+tag+".png")
	print("截图 ",unit.name,tag)

func run() -> void:
	photos = "实拍" in OS.get_cmdline_user_args()
	lightweight = "轻量" in OS.get_cmdline_user_args()
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"): quit(2); return
	if lightweight:
		_standalone()
	else:
		change_scene_to_file("res://场景/主场景.tscn")
		await scene_changed
		await physics_frame
		ui = current_scene.get_node("界面")
		p = ui.player
		travel = ui.travel
		ui.day_night.running = false
		ui.day_night.hour = 10.2
		ui.day_night.date = DayNight.day_of(2026,6,12)
		travel.arrange(true)
	p.life.data.enabled = true
	p.life.data.cash = 500
	await frames(15)
	var units = travel.city.units.filter(func(u): return u.trade in ["房地产","园林环境"])
	check(units.size()==2,"物业、园林两处实地岗位")
	for u in units:
		print(u.name," ",u.position,"  ",u.transform)
		await place(u,Vector3(0,0.35,2.6),Vector3(0,1.25,-0.7))
		await frames(30)
		var post = u.post
		check(u.boss_in() and u._paper.visible,"白天可应聘")
		check(u.points.size()==3 and u.sites.all(func(n): return n.is_inside_tree()),"三处真实物件")
		check(u.check_points.size()==3 and u.check_points.all(func(n): return n.is_inside_tree()),"每件设备有独立实体检验件")
		check(u.tool_display[0].mesh!=u.tool_display[1].mesh and u.tool_display[1].mesh!=u.tool_display[2].mesh,"三种岗位器材各有模型")
		check(u.status_tags.size()==3,"实际设备铭牌记录状态")
		if u.kind==u.PARK:
			for month in [4,6,9,12]:
				travel.day_night.date = DayNight.day_of(2026,month,12)
				await frames(26)
				var expected: int = {"4":0,"6":1,"9":2,"12":3}[str(month)]
				check(u._quarter==expected and u.season_meshes.filter(func(n): return n.visible).size()==1,"边缘植被随实际日历季节切换 "+str(month))
			travel.day_night.date = DayNight.day_of(2026,6,12)
			await frames(26)
		check(not u.canopy.visible and not u.canopy_lens.visible,"白天班房灯带不耗灯光")
		travel.day_night.hour = 18.2
		await frames(3)
		check(u.canopy.visible and u.canopy_lens.visible,"傍晚真实暖光与灯带自动亮")
		travel.day_night.hour = 10.2
		await frames(3)
		p.can_drive = false
		check(post._refuse()!="","未成年不能上岗")
		p.can_drive = true
		check(ui.atlas.places.has(String(u.name)),"可地图导航")
		if photos:
			await shot(u,"总览")
		await place(u,Vector3(0,0.35,0.8),Vector3(-0.13,1.1,-1.29))
		if not photos:
			check(p.target==u.chief.actor.get_meta("spot"),"可对准领班")
		if not lightweight and not photos:
			u.chief.actor.get_meta("spot").use()
			await frames(70)
			check(ui.asks.asking(),"与领班面谈")
			ui.asks.key(KEY_2)
			await frames(2)
			ui.asks.key(KEY_1)
			await frames(3)
		else: post._try()
		check(post.piece!=null and post.trying,"试工")
		await work(u,post.piece.index)
		check(post.row().on and post.row().owed>0,"试工录用并记工资")
		post.locker()
		check(post.duty and travel.city.at_work()==u,"换工作服")
		for i in 3:
			post._start(u.order(i))
			await work(u,i)
		check(post.row().done==3,"三类工单完成")
		check(u.completed.all(func(v): return v),"维修成果可见")
		post._start(u.order(1))
		await work(u,1,false)
		var before: int = post.row().owed
		check(u.held and p.spare!=null and u._provisional==1,"拿着工具，尚未验收")
		post.leave()
		check(not post.duty and not u.held and p.spare==null and post.row().owed==before,"自由下班清理未完的工单")
		check(u._provisional==-1 and not u.completed[1] and u.active_parts[1].visible and not u.repaired_parts[1].visible,"离岗撤销未验收实体结果")
		var cash: int = p.life.data.cash
		post.meet()
		check(post.row().owed==0 and p.life.data.cash==cash+before,"领工资且不重复")
		post.meet()
		check(p.life.data.cash==cash+before,"不能重领")
		check(Book.valid(p.life.data.trade),"行业账有效")
		post.locker()
		post._start(u.order(2))
		u._take()
		var count: int = post.row().count
		p.global_position += u.global_basis.x*86.0
		post._physics_process(46.0)
		check(not post.piece and not u.held and p.spare==null and post.row().count==count,"自由走远后同事接手，不算完成")
		post.reset()
		if not photos:
			var r: Dictionary=post.row(true)
			r.erase("jkn_service")
			var owed0: int=r.owed
			await place(u,Vector3(0,.35,2.6),Vector3(0,1.25,0))
			await frames(35)
			var request: Dictionary=u.Service.peek(r)
			check(not request.is_empty() and u._service_worker.actor.visible,"居民设施/园林报修触发NPC在单位内走动")
			for j in 160:
				u._service_tick(.5)
				if r.jkn_service.npc>0: break
			var i: int=request.get("kind",0)
			check(r.jkn_service.npc==1 and u.completed[i] and u.repaired_parts[i].visible and not u.active_parts[i].visible,"同事实际走到受理设备并复核恢复实体")
			check(r.owed==owed0 and not r.jkn_faults[i] and u.Service.valid(bytes_to_var(var_to_bytes(r))),"维修状态与账存档，NPC不领玩家工资")
			check(not u.Service.finish(r,request.id,"npc"),"旧报修不重复验收")
			travel.day_night.hour=13.2
			await place(u,Vector3(0,.35,130),Vector3(0,1.25,0))
			await frames(35)
			var req2: Dictionary=u.Service.peek(r)
			check(not u._awake and not req2.is_empty(),"离屏时真实维护请求仍在排队")
			for j in 160:
				u._service_tick(.5)
				if r.jkn_service.npc>=2: break
			check(r.jkn_service.npc==2 and not r.jkn_faults[req2.kind],"同事离屏仍循实际点位路线维修并验收，状态不重置")
			travel.day_night.hour=10.2
		if photos:
			await place(u,Vector3(0,0.35,2.6),Vector3(0,1.25,-0.7))
			await shot(u,"维护后")
	print("维护测试失败数 ",fails)
	if lightweight:
		for u in units:
			u.set_physics_process(false)
			u.post.set_physics_process(false)
		travel.day_night.free()
		for node in [travel.city.estates,travel.city.juniors,travel.city.seniors,travel.city.tenants]: node.free()
	quit(1 if fails else 0)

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
	travel.day_night.running = false
	travel.day_night.hour = 10.2
	travel.day_night.date = DayNight.day_of(2026,6,12)
	travel.city = town
	travel.in_city = true
	test.add_child(travel)
	p = preload("res://场景/玩家.tscn").instantiate()
	test.add_child(p)
	p.set_physics_process(false)
	travel.player = p
	ui = TestHUD.new()
	town.units = preload("res://脚本/场地维护.gd").settle([{k="高层",n="测试住宅",x=0.0,z=0.0,yaw=0.0,gx=0.0,gz=0.0,gyaw=0.0,hx=20.0}])
	for u in town.units:
		town.add_child(u)
		u.build()
		u.link(travel,ui)

func check_at(u,i: int) -> void:
	var spot = u.check_points[i]
	var at: Vector3 = u.to_local(spot.get_child(0).global_position)
	var from := Vector3(at.x,0.25,at.z+1.15)
	if u.kind==u.PROPERTY and i==2: from = Vector3(at.x-0.65,0.25,at.z+0.85)
	await place(u,from,at)
	if not photos: check(p.target==spot,"实际射线可对准独立检验件 "+String(u.name)+str(i)+" · "+str(p.target))
	spot.use()

func work(u,i: int,verify := true) -> void:
	var task = u.post.piece
	if not task: check(false,"工单存在"); return
	var owed: int = u.post.row().owed
	check(u.tool_display[i].visible,"领取前实体专用工具陈列")
	task.use(i)
	check(u._held==null,"无工具不能操作")
	await place(u,Vector3(-0.55,0.24,1.1),u.kit_spot.position+u.kit.position+Vector3.UP*0.28)
	if not photos: check(p.target==u.kit_spot,"可对准取工具 "+String(u.name))
	u.kit_spot.use()
	check(u.held and p.spare!=null and not u.tool_display[i].visible,"实体工具从架上移到手里")
	task.use((i+1)%3)
	check(u._held==null,"错误设备拒绝")
	task.use(i)
	check(u._held==null and not task.inspected,"未检查不能直接维修")
	u.check_points[(i+1)%3].use()
	check(not task.inspected,"错误检验件不能替代")
	var old_reading: String = u.check_readings[i].text
	if task.needs_water():
		u.tap.use()
		check(not u.filled,"未测土壤不盲目接水")
	await check_at(u,i)
	check(task.inspected and u.check_labels2[i].text=="已检","现场检查完成")
	if task.needs_water():
		task.use(i)
		check(u._held==null,"空壶不能浇水")
		await place(u,Vector3(-3.7,0.25,-1.7),Vector3(-3.7,0.94,-3.3))
		if not photos: check(p.target==u.tap,"可对准灌溉龙头")
		u.tap.use()
		check(u.filled and u.tap_flow.visible and u.basin_ripples.all(func(n): return n.visible),"接水时水流和涟漪反馈")
	var at: Vector3 = u.sites[i].position
	var target = u.points[i].get_child(0)
	await place(u,at+Vector3(0,0.25,1.15),at+target.position)
	if not photos: check(p.target==u.points[i],"可对准维护设备 "+String(u.name)+str(i)+" · "+str(p.target))
	p.target = u.points[i]
	p.touch_keys[KEY_E] = 1.0
	u.points[i].use()
	task.tick(1.9)
	check(u._effect_index==i,"按住时产生实际维护反馈")
	if u.kind==u.PARK:
		check(u.fx[i].visible,"只有当前园艺工序有运动粒子")
		match i:
			0: check(u.wet_patch.visible and u.wet_patch.scale.x>0.3,"水逐渐浸润土壤")
			1: check(u.trim_shoots.any(func(n): return not n.visible) and u.trim_shoots.any(func(n): return n.visible),"枝叶逐一修剪")
			2: check(u.seedlings.any(func(n): return n.visible),"花苗逐一补栽")
	elif i==0: check(u.lights[0].visible,"灯泡测试通电闪光")
	elif i==2: check(u.notice_sheet.visible,"巡查新纸真实移动")
	p.touch_keys.erase(KEY_E)
	task.tick(0.2)
	check(task.progress==0.0 and u.post.row().owed==owed,"松手中断，不发钱")
	check(u._effect_index==-1 and not u.completed[i],"中断时结束动态反馈并恢复未完成")
	if u.kind==u.PARK:
		check(not u.fx[i].visible and not u.wet_patch.visible,"中断后无残留水滴和土面")
		if i==1: check(u.trim_shoots.all(func(n): return n.visible),"中断恢复徒长枝")
		if i==2: check(u.seedlings.all(func(n): return not n.visible),"中断移除临时花苗")
	elif i==0: check(not u.lights[0].visible,"中断不把灯提前修好")
	elif i==2: check(not u.notice_sheet.visible,"松手还原旧告示")
	p.touch_keys[KEY_E] = 1.0
	u.points[i].use()
	task.tick(4)
	p.touch_keys.erase(KEY_E)
	check(task.pending and u._provisional==i and not u.completed[i] and u.repaired_parts[i].visible,"维修可见但待真实验收")
	check(u.check_readings[i].text!=old_reading and u.valid_repair(i),"检验读数与实体修复一致")
	u.repaired_parts[i].hide()
	check(not u.valid_repair(i),"验收实际检查实体状态")
	if i==2 and verify:
		await check_at(u,i)
		check(not task.pending and u._provisional==-1 and u.post.row().owed==owed and u.active_parts[i].visible,"验收不合格必须返工，不发钱")
		await place(u,at+Vector3(0,0.25,1.15),at+target.position)
		if not photos: check(p.target==u.points[i],"返工仍能走到实际设备")
		p.target = u.points[i]
		p.touch_keys[KEY_E] = 1.0
		u.points[i].use()
		task.tick(4)
		p.touch_keys.erase(KEY_E)
		check(task.pending and u.valid_repair(i),"返工完成可重新验收")
	else: u.repaired_parts[i].show()
	check(u.post.row().owed==owed,"未验收不结计件工资")
	u.check_points[(i+1)%3].use()
	check(task.pending and not u.completed[i],"错检验件不能验收")
	if not verify: return
	await check_at(u,i)
	check(u.post.piece==null and u.completed[i] and u.repaired_parts[i].visible and not u.active_parts[i].visible,"实物维护完 "+String(u.name)+str(i))
	if u.kind==u.PROPERTY and i==0: check(u.lights[0].visible,"灯具确实亮了")
	check(u.post.row().owed>owed and not u.held and p.spare==null and u._effect_index==-1 and u.check_labels2[i].text=="通过","计件工资、工具与反馈清理")
	if photos: await shot(u,"设备%d"%i)
