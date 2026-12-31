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
	check(life.actions == ["时间自由","时间快进",""],"面板只提供两种时间方式和返回")
	await shot("时间模式实际菜单")
	life.run("时间自由")
	check(Flow.mode(s)==Flow.FREE and not paused and not life.opened,"自由行动直接回到世界")
	await life.pass_days()
	check(ui.day_night.date==day,"白天自由行动不模拟日程")
	var hand_fixture:=Node3D.new();p.add_child(hand_fixture)
	var previous_spare:Node3D=p.spare;p.spare=hand_fixture
	life.open();life.run("时间模式");await life.run("时间快进")
	check(ui.day_night.date==day and p.spare==hand_fixture,"手中物件未交接，暂停不丢物")
	p.spare=previous_spare;hand_fixture.queue_free()
	var exam:=DayNight.day_of(2028,1,15)
	while Story.exam_kind(s,exam)=="" and exam<DayNight.day_of(2028,1,23):exam+=1
	ui.day_night.date=exam-2;ui.day_night.hour=10;s.last=exam-3;s.pending="";s.injury="";s.heal=0.0
	var old_absent:int=s.absent
	life.rng.seed=444
	life.open();life.run("时间模式")
	check(life._preview.day==exam and life._preview.title=="期末","预告实际校历考试日")
	await life.run("时间快进")
	print("到达 ", ui.day_night.date, " 目标 ",exam," 时刻 ",ui.day_night.hour," 进度 ",s.last," ",s.time_flow," ",life._last_fast)
	check(ui.day_night.date==exam and 7<=ui.day_night.hour and ui.day_night.hour<7.5 and s.last==exam-1,"快进准确停在考试当天早晨")
	check(s.absent==old_absent,"没有额外记旷课 %d → %d"%[old_absent,s.absent])
	check(s.get("paper",{}).get("subs",{}).is_empty() and s.get("result",{}).get("day",-1)!=exam,"未替玩家答题或生成成绩")
	check(s.time_flow.last_schedule==exam-1,"日程逐日去重")
	check(not paused and not life.opened and not p.locked and not life._last_fast.is_empty(),"到达后直接行动，回顾可选")
	await life.pass_days()
	check(ui.day_night.date==exam and s.last==exam-1 and not p.locked,"考试上午不能越过考试")
	life.open();life.run("时间模式");life.run("时间自由")
	ui.day_night.hour=22
	await life.pass_days()
	check(ui.day_night.date==exam+1 and s.last==exam,"自由行动晚上只过一夜")
	check(Survival.valid(p.life.data),"最终时间模式持久化校验")
	# 两天相邻的成长停点：前一天开始认生，次日才能爬。
	var baby:=Story.born(158,ui.day_night.date-211)
	baby.last=ui.day_night.date-1
	p.life.data.story=baby
	life._restored();await frames(8)
	life.rng.seed=444
	life.open();life.run("时间模式")
	check(life._preview.title=="开始认生","先预告认生")
	await life.run("时间快进")
	check(ui.day_night.date-baby.born==212 and p.lying,"认生当天还不能爬")
	life.open();life.run("时间模式")
	check("学爬" in life._preview.title and life._preview.day==ui.day_night.date+1,"次日学爬单独预告")
	await life.run("时间快进")
	check(ui.day_night.date-baby.born==213 and p.crawling and not p.lying,"学爬当天动作已切换")
	check(is_instance_valid(life.household.nurse.explore.root) and not p.locked and not paused,"爬行发现角已经摆好，可以直接探索")
	check(not baby.has("first_word") and not baby.has("first_steps"),"提前停靠不代替玩家说话或走路")
	print("TIME WORLD ",passed," passed / ",failed," failed")
	quit(0 if failed==0 else 1)
