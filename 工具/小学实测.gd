extends SceneTree
## 小学开放世界、七节课、考试和六个年级。
## 用法（APPDATA 指向 .godot/test/roaming，不碰真存档）：
## $env:APPDATA="$PWD\.godot\test\roaming"; Godot --headless --fixed-fps 60 --script res://工具/小学实测.gd
## 设置 DREAM_TEST=1 并用 --windowed 替代 --headless 会在 .godot/人生截图/ 存几张图。
const Story := preload("res://脚本/人生档案.gd")
const Saves := preload("res://脚本/存档.gd")
var fails := 0
var ui
var life
var p: Player
var shots := DisplayServer.get_name() != "headless"

func _initialize() -> void:
	OS.set_environment("DREAM_TEST", "1")
	run.call_deferred()

func check(value: bool, label: String) -> void:
	print(("通过  " if value else "失败  ") + label)
	if not value:
		push_error(label)
		fails += 1

# 课堂按画面帧更新。电脑忙时好几个物理帧才有一个画面帧，所以两样都要等够
func frames(n: int) -> void:
	var drawn := Engine.get_process_frames()+mini(n,4)
	for i in n: await physics_frame
	while Engine.get_process_frames()<drawn: await process_frame

# 同学和考题是按画面帧一点点做出来的，电脑忙的时候一个画面帧顶好几个物理帧，所以数真实时间，不数物理帧
func until(done: Callable, seconds := 10.0) -> bool:
	var end := Time.get_ticks_msec()+seconds*1000
	while not done.call():
		if Time.get_ticks_msec()>end: return false
		await process_frame
	return true

func shot(title: String) -> void:
	if not shots: return
	await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://.godot/人生截图")
	root.get_texture().get_image().save_png("res://.godot/人生截图/%s.png" % title)

func run() -> void:
	if not OS.get_user_data_dir().replace("\\", "/").contains("/.godot/test/"):
		print("请把 APPDATA 指向 .godot/test/roaming 再跑，免得碰到真存档")
		quit(2)
		return
	Saves.fresh_life = true
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	ui = current_scene.get_node("界面")
	p = ui.player
	life = ui.life_story
	await frames(30)
	var seen_ward := false
	for i in 400:
		var ward: Node3D = life.hospital.birth
		if ward and p.locked and p.global_position.distance_to(ward.global_position)<.1:
			if not seen_ward and ui.travel._curtain.modulate.a<.05:
				seen_ward = true
				await shot("产房")
		if life.active() and not p.locked: break
		await physics_frame
	await frames(60)
	check(seen_ward, "出生时在附属医院产房看到病床")
	var s: Dictionary = life.s
	var day: DayNight = ui.day_night
	day.date += 1
	while not Story.school_day(day.date) or not life.schoolday.monday(): day.date += 1
	s.seed = 43210
	s.born = day.date - int(7.3 * 365.25)
	s.last = day.date - 1
	day.hour = 6.5
	life._restored()
	await frames(12)
	check(life.stage() == "小学", "7 岁上小学")
	var routine = life.schoolday
	var daily: Dictionary = routine.today()
	for g in range(1,7):
		for name in routine.Course.BANK:
			var q:Dictionary=routine.Course.question(name,g,day.date,1)
			check(q.options.size()==3 and q.sub in s.skills and q.options.count(q.options[q.answer])==1,"%d年级题库 %s"%[g,name])
	for name in ["闹钟","洗漱","整理书包","穿衣","饭菜","阅读","电视"]:
		routine.sites.nodes[name].get_node("互动").use()
		await frames(3)
	check("早餐" in daily.done and "穿衣" in daily.done,"家中实物互动")
	if shots:
		var home:Node3D=life.world.birth_home
		var camera:=Camera3D.new()
		home.add_child(camera)
		camera.position=home.desk.position+Vector3(.08,1.19,1.25)
		camera.look_at(home.desk.global_position+Vector3.UP*.52)
		camera.current=true
		await frames(10)
		await shot("书桌")
		camera.queue_free()
		p.cam.current=true
	check("铃响" in daily.done, "在家听见上学闹钟")
	await life.go_school()
	await frames(10)
	var small: Node3D = life.classroom
	check(small.small and small.enabled, "小学教室挂出来了")
	check(small.class_title() == "二年级（1）班" and small._sign and small._sign.text == "二年级（1）班", "二年级（1）班的门牌")
	check(small._board != null and small.half > 4.5, "找到了星河小学教学楼二层的教室")
	var sites=routine.sites
	if shots:
		var lens:=Camera3D.new()
		var yard:Node3D=sites.yard
		yard.add_child(lens)
		lens.current=true
		for view in [["小卖铺",Vector3(-58,1.58,-.7),Vector3(-53.6,1.19,-1)],["社团",Vector3(-33,1.6,-4),Vector3(-30,1,-8)],["操场",Vector3(-24,1.55,9),Vector3(-22,.36,5)]]:
			lens.position=view[1]
			lens.look_at(yard.to_global(view[2]))
			await frames(6)
			await shot(view[0])
		lens.queue_free()
		p.cam.current=true
	var at: Vector3 = small.seats[small.my_seat]
	p.global_position = small.room.to_global(Vector3(at.x + 0.6, 0.3, at.z + 0.95))
	await frames(5)
	check(small.inside(), "走进了教室")
	day.hour = 7.4
	await until(func() -> bool: return not small.mates.is_empty())
	check(small.mates.size() == 49, "49 个同学坐在小学教室里")
	small.sit()
	small.key(KEY_7)
	check(small.question.has("reading"),"早读可以选择背诵")
	small.key(KEY_1+small.question.answer)
	check("背课文" in daily.done,"早读答题")
	day.hour = 8.02
	await frames(10)
	check(small.period == 0 and small.teacher != null, "小学第一节课，老师来了")
	await frames(60)
	if shots:
		var lens:=Camera3D.new()
		small.room.add_child(lens)
		lens.transform=small.room.global_transform.affine_inverse()*p.cam.global_transform
		lens.position.z=small.mid+2.65-.34
		lens.fov=p.cam.fov
		lens.current=true
		await shot("小学上课")
		lens.queue_free()
		p.cam.current=true
	await frames(35)
	small.key(KEY_5)
	await frames(5)
	await shot("笔记")
	small.key(KEY_2)
	await shot("答题")
	check(small.question.me,"举手回答")
	small.key(KEY_1+small.question.answer)
	for code in [KEY_7,KEY_8,KEY_9,KEY_0,KEY_1]:
		small.key(code)
		await frames(2)
	for i in 7:
		check(small.period==i,"第%d节课"%(i+1))
		check(small.period_at((routine.Course.START[i]+40)/60.0)==-1,"满40分钟下课")
		small.key(KEY_SPACE)
		await frames(3)
		if i==1:
			check(routine.recess()=="课间操","上午课间操")
			small.stand_up()
			p.global_position=sites.yard.to_global(Vector3(-16,.22,.4))
			await frames(10)
			sites.begin("广播体操")
			sites.press(0)
			await frames(14)
			if shots:
				var camera:=Camera3D.new()
				sites.yard.add_child(camera)
				camera.position=Vector3(-12,2.1,-2.4)
				camera.look_at(sites.yard.to_global(Vector3(-8,1,4)))
				camera.current=true
				await shot("课间操")
				camera.queue_free()
				p.cam.current=true
			for digit in "1223321": sites.press(int(digit)-1)
			check("广播体操" in daily.done,"亲手完成课间操")
			small.sit()
		if i==3: check(routine.recess()=="午休","午休")
		if i==4: check(routine.recess()=="户外","下午大课间")
		if i<6:
			small.key(KEY_SPACE)
			await frames(3)
	check(s.class_today==7 and s.hw.size()==2,"七节课出勤及作业")
	small.key(KEY_E)
	check(not p.locked,"起身离开")
	sites.social(s.mates[0],KEY_2)
	check(s.mates[0].loan,"借出铅笔")
	sites.social(s.mates[0],KEY_2)
	routine.family("爸爸")
	var money:int=s.pupil.money
	routine.family("妈妈")
	check(s.pupil.money==money,"本周零花钱不重复发放")
	sites.buy("贴纸",true)
	check(s.pupil.money==money-1,"家庭代购扣款")
	for title in routine.CLUBS:
		sites.begin(title)
		for digit in sites.sequence: sites.press(int(digit)-1)
	check(s.pupil.clubs.size()==6,"六社团参与")
	for title in sites.GAMES:
		sites.begin(title)
		sites.press(0)
		sites.cancel()
	check(Story.valid(bytes_to_var(var_to_bytes(s))),"存档往返")
	await life.go_home()
	await frames(10)
	var desk=life.home_scenes
	desk.desk_spot.use()
	check(desk.busy=="作业","放学回家书桌可用")
	desk.key(KEY_E)
	check(not p.locked and s.hw.size()==2,"中断作业保留进度")
	desk.desk_spot.use()
	var allowance:int=s.pupil.money
	for i in 2:
		desk.key(KEY_1+desk.question.answer)
		for j in 140:
			await physics_frame
			if s.hw.size()<2-i: break
	check(s.hw.is_empty() and not p.locked and s.pupil.money==allowance+2,"完成作业获得奖励")
	day.hour=18.5
	sites.refresh()
	sites.nodes["饭菜"].get_node("互动").use()
	sites.nodes["整理书包"].get_node("互动").use()
	check("晚餐" in daily.done and "晚间整理" in daily.done,"家中晚餐与次日准备")
	await life.go_school()
	await frames(8)
	var year:int=Time.get_date_dict_from_unix_time(day.date*86400).year
	day.date=Story._first_school(year,1,15)
	s.born=day.date-2660
	s.last=day.date-1
	day.hour=7.9
	await frames(5)
	small.sit()
	for i in 4:
		day.hour=small.starts[i]+.01
		await frames(5)
		for j in 3:
			if not await until(func() -> bool: return small.question.get("exam",false)):
				check(false,"第 %d 科第 %d 题发下来了"%[i+1,j+1])
				break
			small.key(KEY_1+small.question.answer)
		small.key(KEY_SPACE)
		await frames(5)
	check(s.result.n==50 and s.result.subs.size()==4 and s.pupil.records.size()==1,"低年级期末与排名")
	check(Story.valid(s),"成绩存档")
	small.stand_up()
	for g in range(1,7):
		s.born=day.date-int((5.25+g)*365.25)
		life._restored()
		await frames(3)
		check(small.seats.size()==50 and small._board!=null and routine.grade()==g,"年级教室 %d"%g)
		if g==6:
			sites.social(s.mates[0],KEY_6)
			check(s.mates[0].signed and "纪念品" in s.pupil.items,"毕业留言")
			check(routine.permitted("外出") and routine.permitted("购物"),"成长权限")
	day.date=Story._first_school(year,7,5)
	s.born=day.date-int(11.25*365.25)
	s.last=day.date-1
	day.hour=7.9
	await frames(6)
	small.sit()
	for i in 5:
		day.hour=small.starts[i]+.01
		await frames(5)
		for j in 3:
			if not await until(func() -> bool: return small.question.get("exam",false)):
				check(false,"第 %d 科第 %d 题发下来了"%[i+1,j+1])
				break
			small.key(KEY_1+small.question.answer)
		small.key(KEY_SPACE)
		await frames(5)
	check(s.result.subs.size()==5 and s.pupil.records.size()==2 and Story.valid(s),"六年级夏季五科考试")
	small.stand_up()
	print("小学实测结束，失败 ",fails)
	quit(fails)
