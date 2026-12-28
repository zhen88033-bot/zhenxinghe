extends SceneTree
const Story:=preload("res://脚本/人生档案.gd")
const Flow:=preload("res://脚本/人生时间.gd")
const Survival:=preload("res://脚本/生存.gd")
var passed:=0
var failed:=0
var life
var ui
var p:Player
func _initialize()->void:run.call_deferred()
func check(ok:bool,title:String)->void:
	print("通过 " if ok else "失败 ",title)
	if ok:passed+=1
	else:failed+=1
func frames(count:int)->void:
	for i in count:await physics_frame
	for i in 3:await process_frame
func shot(title:String)->void:
	if DisplayServer.get_name()=="headless":return
	for i in 8:await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://.godot/test/time-mode/shots")
	root.get_texture().get_image().save_jpg("res://.godot/test/time-mode/shots/"+title+".jpg",.94)
func run()->void:
	if OS.get_environment("DREAM_TEST")!="1" or not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):quit(2);return
	seed(597);change_scene_to_file("res://场景/主场景.tscn");await scene_changed;await frames(10)
	ui=current_scene.get_node("界面");life=ui.life_story;p=ui.player
	ui.travel.arrange(true);ui.day_night.running=false
	var day:int=DayNight.day_of(2027,9,6)
	ui.day_night.date=day;ui.day_night.hour=10.0
	var s:=Story.born(158,day-int(13.5*365.25));s.track="初中";s.track_start=day-365;s.last=day-1
	s.family="工薪双职工";s.away=[false,false];s.kin_alive=[true,true]
	var rng:=RandomNumberGenerator.new();rng.seed=444;Story.new_class(s,rng,true,12)
	p.life.data.story=s;p.life.data.enabled=true
	life._restored();await frames(8)
	p.global_position=life.landing().global_position
	life.open();life.run("时间模式")
	check(life.actions.has("时间自由") and life.actions.has("时间日程") and life.actions.has("时间周") and life.actions.has("时间月"),"游戏实际人生面板提供三种切换模式和周/月选项")
	await shot("时间模式实际菜单")
	life.run("时间自由");life.run("")
	check(Flow.mode(s)==Flow.FREE and life._gap()==1,"选择自由生活真实保存")
	await life.pass_days()
	check(ui.day_night.date==day and not life.opened,"自由生活白天不代替玩家生活，也没有锁住玩家")
	# Explicit routine mode: same world, ordinary school day. No actual exam or item creation.
	life.open();life.run("时间模式");life.run("时间日程");life.run("");var old_absent:int=s.absent
	var old_cash:int=p.life.data.cash
	# Controlled nonpersistent hand-slot fixture: an existing real object can't be silently swallowed by a fast-forward.
	var hand_fixture:=Node3D.new();p.add_child(hand_fixture)
	var previous_spare:Node3D=p.spare;p.spare=hand_fixture
	await life.pass_days()
	check(ui.day_night.date==day and p.spare==hand_fixture,"手中物件未交接，日程暂停不丢物")
	p.spare=previous_spare;hand_fixture.queue_free()
	await life.pass_days()
	check(ui.day_night.date==day+1 and s.last==day and s.time_flow.last_schedule==day,"日程模式真实推进一日且保存去重日期")
	check(s.absent==old_absent and not s.has("paper"),"普通日程模拟学习不制造考卷，也不记为旷课")
	check(p.life.data.cash>=old_cash and Survival.valid(p.life.data),"真实整游戏存档校验成功")
	await shot("日程模式实际结算")
	life.close()
	# Real final exam is exactly a future important event.
	var exam:int=DayNight.day_of(2028,1,15)
	while Story.exam_kind(s,exam)=="" and exam<DayNight.day_of(2028,1,23):exam+=1
	check(Story.exam_kind(s,exam)!="","找到实际校历考试日")
	ui.day_night.date=exam-2;ui.day_night.hour=10;s.last=exam-3;s.pending="";s.injury="";s.heal=0.0
	life.open();life.run("时间模式");life.run("时间月");life.run("")
	check(life._gap()>=28 and life._gap()<=31,"实际人生推进以日历月为跨度")
	await life.pass_days()
	check(ui.day_night.date<=exam and ui.day_night.date>=exam-1,"人生推进自动停在重大事件或考试前")
	life.close()
	ui.day_night.date=exam;ui.day_night.hour=9;s.last=exam-1;s.pending="";s.injury=""
	await life.pass_days()
	check(ui.day_night.date==exam and s.last==exam-1 and not p.locked,"考试上午即使推进模式也暂停，不代考、不锁玩家")
	check(Survival.valid(p.life.data),"最终时间模式持久化校验")
	print("TIME WORLD ",passed," passed / ",failed," failed")
	quit(0 if failed==0 else 1)
