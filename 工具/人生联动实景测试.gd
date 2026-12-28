extends "res://工具/厂子测试.gd"
## 实际一生主场景从高中课桌、答卷到真实工厂试工与收薪，所有测试状态隔离。
const Story:=preload("res://脚本/人生档案.gd")
const Career:=preload("res://脚本/人生职业账.gd")
const Saves:=preload("res://脚本/存档.gd")
var life_story:Control
func _date(y:int,m:int,d:int)->int:return int(Time.get_unix_time_from_datetime_dict({"year":y,"month":m,"day":d,"hour":12,"minute":0,"second":0})/86400)
func draw_frames(n:int)->void:
	for i in n:await physics_frame
	for i in 3:await process_frame
func shot(title:String)->void:
	if DisplayServer.get_name()=="headless":return
	for i in 8:await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://.godot/test/life-shots")
	root.get_texture().get_image().save_jpg("res://.godot/test/life-shots/"+title+".jpg",.94)
func run()->void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):quit(2);return
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await frames(10)
	ui=current_scene.get_node("界面")
	p=ui.player
	travel=ui.travel
	life_story=ui.life_story
	travel.arrange(true)
	ui.day_night.running=false
	var day:=_date(2026,5,18)
	ui.day_night.date=day;ui.day_night.hour=8.15
	var s:=Story.born(522,_date(2008,6,1))
	var rng:=RandomNumberGenerator.new();rng.seed=522
	s.track="高中";s.track_start=_date(2023,9,1);s.edu="初中";s.last=day-1
	Story.new_class(s,rng,true,31)
	p.life.data.story=s
	p.life.data.enabled=true
	life_story._restored()
	await draw_frames(15)
	var classroom=life_story.classroom
	check(classroom.high and classroom.enabled and classroom.get_parent().name=="星河高级中学","高中选择真实学校现有教室")
	check(classroom.seats.size()==48 and classroom.starts.size()==8,"真实48座座位与晚自习")
	p.global_position=classroom.room.to_global(classroom.seats[classroom.my_seat]+Vector3(0,.1,.9))
	p.velocity=Vector3.ZERO
	travel._surround(true)
	await draw_frames(40)
	check(await until(func():return classroom.mates.size()==31 and is_instance_valid(classroom.teacher),15),"31名同学和教师真的在教室出现")
	if classroom.mates.size()!=31:quit(1);return
	classroom.seat_spot.use()
	await draw_frames(6)
	check(classroom.seated and p.locked and classroom.inside(),"实体座位互动后坐进高中教室")
	await shot("高中真实上课")
	var pre:int=s.class_today
	classroom.key(KEY_SPACE)
	await draw_frames(10)
	check(s.class_today>pre,"认真上课才增加亲历课时")
	classroom.key(KEY_E)
	await draw_frames(8)
	check(not classroom.seated and not p.locked,"随时E起身离开，不强制上完")
	# 高考真实钟点，逐科坐在真实座位、答题、交卷。
	var exam_day:=-1
	for d in range(_date(2026,6,1),_date(2026,6,15)):
		if Story.exam_kind(s,d)=="高考":exam_day=d;break
	check(exam_day>0,"高考实际日程")
	if exam_day<0:quit(1);return
	ui.day_night.date=exam_day;s.last=exam_day-1
	ui.day_night.hour=7.9;classroom.period=-1;classroom._exam_date=-1
	await draw_frames(6)
	classroom.seat_spot.use()
	await draw_frames(6)
	check(classroom.exam=="高考" and classroom.seated,"实际高考考场启用")
	for i in 5:
		ui.day_night.hour=classroom.starts[i]+.03
		await draw_frames(8)
		check(await until(func():return not classroom.question.is_empty(),10),"真实卷面第%d科出现题目"%(i+1))
		if not classroom.question.is_empty():
			classroom.key(KEY_1+int(classroom.question.answer))
		if i==0:await shot("真实高考考场")
		classroom.key(KEY_SPACE)
		await draw_frames(8)
	check(s.get("paper",{}).get("subs",{}).size()==5 and s.get("result",{}).get("kind","")=="高考","五科真实交卷，卷面记录")
	classroom.key(KEY_E)
	await draw_frames(5)
	if classroom.seated:classroom.stand_up()
	var r:Dictionary=s.get("result",{})
	if not r.is_empty():Story.after_exam(s,r,exam_day,rng)
	check(s.pending=="高考" and not s.zk_seen,"真实成绩先等待出分")
	ui.day_night.date=Story.score_day(exam_day,"高考");s.last=ui.day_night.date-1;ui.day_night.hour=10
	life_story.home_scenes.refresh()
	check(life_story.home_scenes.score_ready(),"出分日家中电脑可查高考")
	p.global_position=life_story.landing().global_position
	travel._surround(true)
	await draw_frames(8)
	life_story.home_scenes.laptop_spot.use()
	await draw_frames(5)
	check(is_instance_valid(ui.computer) and ui.computer.app=="查分","高考使用新实体电脑桌面查分")
	if is_instance_valid(ui.computer):
		for i in 6:ui.computer._click("下一科")
	check(life_story.home_scenes.screen.text.contains("高考成绩"),"电脑屏幕显示高考成绩而非中考")
	check(s.zk_seen,"实际电脑逐科查分")
	await shot("高考回家查分")
	life_story.home_scenes.stand()
	check(not p.locked and ui.computer==null,"关机后恢复自由行动")
	Story.choose(s,"工作",ui.day_night.date,rng)
	check(s.track=="待业" and s.job.is_empty() and s.income==0,"毕业没有凭空分配工作")
	life_story._restored()
	await draw_frames(8)
	check(p.can_drive,"成年具备实际工作所需年龄条件")
	await start()
	# 该回归专测高考→试工→实际就业领薪，乳品短缺已另经完整奶链验收。
	# 使用已有测试夹具标明原料在岗，以免无奶时合理停派被误判人生流程失败。
	milk_raw_fixture(72)
	await _应聘()
	var c:=Career.data(s,false)
	check(s.track=="工作" and not c.is_empty() and c.unit==String(unit.name) and c.jobs[c.unit].pieces>=1,"现有实体应聘试工真正写入人生职业")
	check(c.jobs[c.unit].received>0 and c.days>=1,"现有真实领薪记录进入人生职业")
	check(Story.valid(s),"完整人生实际存档有效")
	await shot("真实工厂上班")
	print("LIFE WORLD failures ",failed)
	quit(0 if failed==0 else 1)
