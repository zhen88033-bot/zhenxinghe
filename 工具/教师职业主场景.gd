extends "res://工具/教师职业轻测.gd"
## 完整原地图教师职业真实工位复测，DREAM_TEST=1 XDG_DATA_HOME=.godot/test/教师主场景 --headless --fixed-fps 60。
func frames(n:int)->void:
	for i in n:await physics_frame
	for i in 3:await process_frame
func run()->void:
	if not OS.has_environment("DREAM_TEST") or not OS.get_user_data_dir().contains("/.godot/test/"):quit(2);return
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed;await frames(10)
	var ui=current_scene.get_node("界面")
	var t:Travel=ui.travel
	player_=ui.player
	t.arrange(true);ui.day_night.running=false;ui.day_night.hour=10.2
	day0=DayNight.day_of(2026,10,14);ui.day_night.date=day0
	var units=t.city.units.filter(func(n):return n.name==Unit.SCHOOL)
	check(units.size()==1,"原真实星河小学教师岗位唯一")
	if units.is_empty():quit(1);return
	u=units[0]
	player_.global_position=u.to_global(Vector3(0,.2,-3.5));player_.velocity=Vector3.ZERO
	t._surround(true);await frames(35)
	desk=u.teacher_desk
	check(is_instance_valid(desk) and u._active_room and u.pupils.size()+u.classmates.size()==7,"原校舍中20实体教务站与七个实际学生")
	if not desk:quit(1);return
	var cash:int=player_.life.data.cash
	u.post._try();await do_original();u.post.locker()
	for d in [1,2]:
		new_day(day0+d);u.post._start(u._new_work(d));await do_original()
	check(P.eligible(player_.life,"教师"),"实际三日授课备课批改")
	await promote()
	for d in [3,4,5]:
		new_day(day0+d)
		for i in 2:
			u.post._start(u.next_piece());await do_management()
	await promote()
	for d in [6,7,8,9]:
		new_day(day0+d)
		for i in 3:
			u.post._start(u.next_piece());await do_management()
	await promote()
	u.post._start(u.next_piece());await do_management()
	check(P.rank_name(player_.life,"教师")=="校长" and B.data(u.post.row()).principal_n==1,"真实同一校舍的完整四级职业")
	u.post.leave()
	var due:int=u.post.row().owed
	player_.global_position=u.to_global(u.chief.at+Vector3(0,0,1.2))
	u.post.meet()
	check(player_.life.data.cash==cash+due and u.post.row().owed==0,"工资仍同一岗位仅领取一次")
	check(B.valid(u.post.row().teacher_school) and P.valid(player_.life.data.career_development),"真实完整职业档案可保存")
	print("教师职业主场景失败数 ",fails);quit(fails)
