extends "res://工具/教护轻测.gd"
## 复用真实小学课室家具、现有七位演员、实际教护岗位与工资系统；不加载全城。
const P:=preload("res://脚本/代表职业账.gd")
const B:=preload("res://脚本/教师教务账.gd")
var u
var player_:Player
var desk
var day0:int
var reached:Dictionary={}
func use_career(key:String,finish:=true)->void:
	var spot:StaticBody3D=desk.stations[key]
	player_.global_position=spot.global_position+Vector3(.75,-.60,0)
	player_.velocity=Vector3.ZERO
	desk.refresh()
	if spot.collision_layer==2 and not reached.has(key):
		reached[key]=can_reach(u,spot,player_)
		check(reached[key],"真实原课室可瞄准实体 "+key)
	var w=u.post.piece
	if w:
		player_.target=spot;player_.touch_keys[KEY_E]=1.0
		spot.use()
		w.tick(2.2 if finish else .4)
		player_.touch_keys.erase(KEY_E)
		if not finish:w.tick(.2)
	else:spot.use()
func do_original()->void:
	var w=u.post.piece
	for i in w.step_count():
		var code:int=w.expected()
		var spot:StaticBody3D=u.pieces[code]
		player_.global_position=spot.global_position+Vector3(.6,-.8,0)
		spot.use();player_.target=spot;player_.touch_keys[KEY_E]=1.0
		w.tick(2.3);player_.touch_keys.erase(KEY_E)
		if i==1:check(w.lecture_response and not u.facts[0].text.is_empty(),"实际板书后学生练习本作答")
func do_management()->void:
	var w=u.post.piece
	var kind:String=w.kind
	check(w.special and desk.current==kind,"正式岗位派发 "+kind)
	await use_career("领教务册",false)
	check(desk.stage==0 and not desk.held,"松手不领取或记录")
	await use_career("领教务册")
	check(desk.stage==1 and is_instance_valid(desk.held),"实际领取手持教务册")
	if kind=="班级管理":
		for i in 7:await use_career("点名%d"%i)
		check(desk.stage==2 and desk._checked.size()==7,"全部7位真实学生逐桌应答")
		await use_career("点名3")
		check(desk._helper==3 and desk.stage==3,"实际在场学生被指定值日")
	elif kind=="教研":
		await use_career("教研样例")
		var yes:="教研方案甲" if posmod(u.post.today(),2)==0 else "教研方案乙"
		await use_career("教研方案乙" if yes=="教研方案甲" else "教研方案甲")
		check(desk.stage==1,"不包含真实学生练习的教学方案被拒")
		await use_career(yes)
		check(desk.stage==3,"正确的现场引导方案")
	else:
		for k in ["课堂档案","点名档案","教研档案"]:await use_career(k)
		check(desk._reviewed.size()==3,"核对三份真实历史成果")
		if kind=="校务调度":
			for i in 3:
				var key:="调度%d"%i
				if not reached.has(key):
					reached[key]=can_reach(u,desk.stations[key],player_)
					check(reached[key],"真实原课室可瞄准实体 "+key)
			var correct:=B.PRIORITIES.find(B.priority(desk.row()))
			await use_career("调度%d"%((correct+1)%3))
			check(desk.stage==1,"错误调度不通过")
			await use_career("调度%d"%correct)
		check(desk.stage==3,"实际归档前待主管")
	var prior:int=u.post.row().count
	await use_career("主管归档")
	check(u.post.piece==null and u.post.row().count==prior+1 and desk.current=="","实际归档与原工资只结一件")
func new_day(day:int)->void:
	u.post.leave()
	u.world.day_night.date=day
	player_.global_position=u.locker_spot.global_position+Vector3(-.70,0,0)
	u.post.locker()

func promote()->void:
	var n:int=P.row(player_.life,"教师").rank
	await use_career("职业评定")
	check(P.row(player_.life,"教师").rank==n+1,"原现场主管确认"+P.rank_name(player_.life,"教师"))

func run()->void:
	if not OS.has_environment("DREAM_TEST"):quit(2);return
	var scene:=Node3D.new();root.add_child(scene)
	var life:=Life.new();scene.add_child(life)
	life.world=Travel.new()
	var travel_:Travel=life.world
	player_=preload("res://场景/玩家.tscn").instantiate();scene.add_child(player_)
	player_.set_physics_process(false)
	travel_.player=player_;travel_.in_city=true
	travel_.city=TinyCity.new();scene.add_child(travel_.city)
	travel_.city.station=Police.new();travel_.city.add_child(travel_.city.station)
	travel_.city.firehouse=Police.new();travel_.city.add_child(travel_.city.firehouse)
	travel_.day_night=DayNight.new();travel_.day_night.hour=10.2;travel_.day_night.running=false
	day0=DayNight.day_of(2026,10,14);travel_.day_night.date=day0
	life.hud=Hud.new();scene.add_child(life.hud);life.hud.add_child(life.hud.atlas);life.hud.add_child(life.hud.asks);life.hud.player=player_;life.hud.asks.setup(life.hud)
	life.hospital=Clinic.new();scene.add_child(life.hospital)
	u=Unit.new();u.name=Unit.SCHOOL
	var fixture:=room(false);travel_.city.add_child(fixture);fixture.add_child(u)
	for n in fixture.get_children():
		if n is Label3D and n.text.begins_with("静夜思"):u.board=n
	u._install(life)
	player_.global_position=u.to_global(Vector3(0,0,-3.5));u._physics_process(.01)
	await physics_frame;await physics_frame
	desk=u.teacher_desk
	check(is_instance_valid(desk) and desk.stations.size()==20,"实际职场教务点已布置")
	check(u.pupils.size()+u.classmates.size()==7,"继续复用原真实7个学生")
	var old_cash:int=player_.life.data.cash
	u.post._try()
	await do_original()
	check(u.post.row().on and P.row(player_.life,"教师").counts.get("授课",0)==1,"第一日真实课程三工序证据")
	u.post.locker()
	for d in [1,2]:
		new_day(day0+d)
		u.post._start(u._new_work(d))
		await do_original()
	check(P.eligible(player_.life,"教师") and B.data(u.post.row()).lesson_n==3,"三日实际教案授课批改")
	await promote()
	check(P.rank_name(player_.life,"教师")=="骨干教师","骨干教师")
	# 至第5天持续现场任务。一天中相同管理件不能被重复派给玩家。
	for d in [3,4,5]:
		new_day(day0+d)
		for k in 2:
			u.post._start(u.next_piece())
			await do_management()
	check(B.data(u.post.row()).attendance_n==3 and B.data(u.post.row()).research_n==3 and P.eligible(player_.life,"教师"),"点名册、教研方案实际累积，符合主任资历")
	await promote()
	check(P.rank_name(player_.life,"教师")=="主任","主任")
	for d in [6,7,8,9]:
		new_day(day0+d)
		for k in 3:
			u.post._start(u.next_piece())
			await do_management()
	check(P.eligible(player_.life,"教师") and B.data(u.post.row()).review_n>=3,"持续校务实际验收与教研达校长要求")
	await promote()
	check(P.rank_name(player_.life,"教师")=="校长","校长")
	# 同一天已完成三件，校长可安排真实薄弱方向。
	u.post._start(u.next_piece())
	await do_management()
	check(B.data(u.post.row()).principal_n==1,"校长实际校务调度已归档")
	var prior:int=u.post.row().count
	var priority:String=B.data(u.post.row()).priority
	new_day(travel_.day_night.date+1)
	var assignment=u.next_piece()
	check((not assignment.special) if priority=="课堂" else (assignment.special and assignment.kind==("教研" if priority=="教研" else "班级管理")),"校长实际调度改变次日首件正式业务")
	u.post._start(assignment)
	if assignment.special:await use_career("领教务册")
	u.post.leave()
	check(not desk.held and u.post.row().count==prior and player_.life.data.cash==old_cash,"离岗放下未完成实体，工资未重复支付")
	var owed:int=u.post.row().owed
	player_.global_position=u.to_global(u.chief.at+Vector3(0,0,1.2))
	u.post.meet()
	check(player_.life.data.cash==old_cash+owed and u.post.row().owed==0,"工资仍原系统一次结算")
	check(B.valid(bytes_to_var(var_to_bytes(u.post.row().teacher_school))) and P.valid(player_.life.data.career_development),"原工资及职业发展数据合法")
	for n in [travel_.city.estates,travel_.city.juniors,travel_.city.seniors,travel_.city.tenants]:n.free()
	travel_.day_night.free();travel_.free();scene.queue_free()
	print("教师职业轻测失败数 ",fails);quit(fails)
