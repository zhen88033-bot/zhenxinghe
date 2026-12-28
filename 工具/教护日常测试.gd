extends "res://工具/教护轻测.gd"
const TeacherProgress:=preload("res://脚本/代表职业账.gd")
const TeacherBook:=preload("res://脚本/教师教务账.gd")
## 实体原教室/体检室夹具，原角色、实际碰撞网格和玩家持物；不加载全城。
func move_until(a,goal: String,n:=1200) -> bool:
	var before: String=a.phase
	for i in n:
		if a.phase==goal: return true
		a.update(.12,true)
		if before!=a.phase:
			print("  日常 ",before," → ",a.phase," staff ",a.worker.position," pat ",a.visitor.position if a.visitor else Vector3.ZERO)
			before=a.phase
		if i%6==0: await physics_frame
	print("  超时 ",a.phase," 寻路失败 ",a.route_stops," 路段 ",a.worker_path.size()," / ",a.visitor_path.size())
	return a.phase==goal

func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		quit(2);return
	var scene:=Node3D.new()
	root.add_child(scene)
	var life:=Life.new()
	scene.add_child(life)
	life.world=Travel.new()
	var w:=life.world
	w.player=preload("res://场景/玩家.tscn").instantiate()
	scene.add_child(w.player)
	w.player.set_physics_process(false)
	w.in_city=true
	w.city=TinyCity.new()
	scene.add_child(w.city)
	w.city.station=Police.new();w.city.add_child(w.city.station)
	w.city.firehouse=Police.new();w.city.add_child(w.city.firehouse)
	w.day_night=DayNight.new();w.day_night.hour=10.2
	life.hud=Hud.new();scene.add_child(life.hud)
	life.hud.add_child(life.hud.atlas);life.hud.add_child(life.hud.asks)
	life.hud.player=w.player;life.hud.asks.setup(life.hud)
	life.hospital=Clinic.new();scene.add_child(life.hospital)
	var p:=w.player
	for care in [false,true]:
		var u:=Unit.new();u.care=care;u.name=Unit.HOSPITAL if care else Unit.SCHOOL
		var fixture:=room(care);w.city.add_child(fixture);fixture.add_child(u)
		if care: u.position.y=.08
		else:
			for n in fixture.get_children():
				if n is Label3D and n.text.begins_with("静夜思"): u.board=n
		u._install(life)
		p.global_position=u.to_global(Vector3(0,.1,3.5))
		u._physics_process(.02)
		u.set_physics_process(false)
		await physics_frame;await physics_frame
		var a=u.daily_handoff
		check(a!=null and a.packet.mesh!=null,"新增实体交接册")
		a.reset()
		var id:int=a.packet.get_instance_id()
		var human:int=a.worker.get_instance_id()
		var visitor:int=a.visitor.get_instance_id() if care else 0
		var money:int=p.life.data.cash
		var row:int=u.post.row().count
		check(await move_until(a,"送册"),"无人操作人员自主步行领册并送交")
		check(a.worker.position.distance_to(a.door)>.5 and a.packet.get_instance_id()==id,"同一真实货单及人员从门口实际移动")
		if not care: check(a.should_raise(a.active_pupil) and "?" in u.facts[a.active_pupil].text,"学生举手等待真实错题纸")
		check(await move_until(a,"完成"),"无人玩家协助完成真实日常交接")
		check(a.total==1 and a.helped==0 and a.worker.get_instance_id()==human and a.packet.get_instance_id()==id,"同一人员同一册完成且仅计一次")
		if not care: check(a.exercise_checked and "✓" in u.facts[a.active_pupil].text and str(a.exercise[2]) in u.facts[a.active_pupil].text,"真实学生错题本得到正确订正")
		if care: check(a.visitor.get_instance_id()==visitor and a.visitor.position.distance_to(a.visitor_door)<.8,"来访者原对象实际步行退出室内")
		check(p.life.data.cash==money and u.post.row().count==row,"NPC工作不增加玩家工资或职业件数")
		if not care:check(TeacherProgress.row(p.life,"教师").counts.is_empty() and TeacherBook.data(u.post.row()).lesson_n==0,"独立NPC自主课堂不计玩家教师代表职业证据")
		check(await move_until(a,"待取册"),"下一份实际日常材料可选协作")
		p.global_position=u.to_global(a.worker.position)
		a.pickup.use()
		check(a.phase=="玩家送册" and p.spare==a.carry and a.carry.thing==a.packet,"玩家可按实体E接同一材料")
		a.carry.use()
		check(a.phase=="待取册" and p.spare==null,"随时归还不强制操作")
		a.pickup.use()
		var way:Array[Vector3]=a.plan(a.worker.position,a.recipient)
		check(not way.is_empty(),"玩家可沿实际碰撞通路到收件人")
		if not way.is_empty(): p.global_position=u.to_global(way[-1])
		a.delivery.use()
		p.global_position=u.to_global(Vector3(0,.1,3.5))
		check(await move_until(a,"完成") and a.total==2 and a.helped==1,"玩家实物交接后NPC收回登记，仅计一次协作")
		if not care:check(TeacherProgress.row(p.life,"教师").counts.is_empty(),"可选发练习册协作不冒充完整教师工序")
		check(await move_until(a,"待取册"),"正式职业任务前日常仍在工作")
		p.global_position=u.to_global(a.worker.position)
		a.pickup.use()
		u.post._start(u._new_work(0))
		check(a.suspended and p.spare==null and not a.packet.visible and a.pickup.collision_layer==0,"正式岗位开始优先，归还材料并隐藏互动点")
		u.post._put_down()
		p.global_position=u.to_global(Vector3(0,.1,3.5))
		a.update(.1,true)
		check(not a.suspended and a.worker.visible and a.packet.visible,"岗位结束同一日常工作继续")
		p.life.restored.emit()
		check(a.total==0 and not a.initialized and p.spare==null,"读档清理临时日常对象，不破坏旧账")
		w.city.units.erase(u);fixture.free()
	for n in [w.city.estates,w.city.juniors,w.city.seniors,w.city.tenants]: n.free()
	w.day_night.free();w.free();scene.queue_free()
	print("教护日常失败数 ",fails)
	quit(fails)
