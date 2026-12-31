extends SceneTree
const Flow:=preload("res://脚本/人生时间.gd")
const Story:=preload("res://脚本/人生档案.gd")
var passed:=0
var failed:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,title:String)->void:
	print("PASS " if ok else "FAIL ",title)
	if ok:passed+=1
	else:failed+=1
func run()->void:
	var d:=DayNight.day_of(2028,1,31)
	var s:=Story.born(901,d)
	check(Flow.mode(s)==Flow.FREE and Story.valid(s),"无设置的旧档默认自由行动")
	for old in ["日程","自由生活","人生推进"]:
		s.time_flow={"mode":old,"span":30,"last_schedule":d-1}
		check(Story.valid(s) and Flow.mode(s)==(Flow.FREE if old=="自由生活" else Flow.FAST),"旧档兼容 "+old)
	check(Flow.choose(s,Flow.FREE) and not s.time_flow.has("span"),"新设置不再保留跨度")
	check(not Flow.simulate_first(s,d,false),"free mode does not simulate school or work")
	check(not Flow.free_sleep_available(10) and Flow.free_sleep_available(19) and Flow.free_sleep_available(3),"free play continues through daytime")
	check(Flow.choose(s,Flow.FAST) and Flow.simulate_first(s,d,false),"schedule automatically settles a whole routine day")
	s.time_flow.last_schedule=d
	check(not Flow.simulate_first(s,d,false) and Flow.simulate_first(s,d+1,false),"same schedule day cannot be counted twice")
	check(not Flow.simulate_first(s,d+1,true),"do not simulate important exam")
	s.class_today=2
	check(not Flow.simulate_first(s,d+1,false),"actual attendance cannot receive simulated attendance too")
	s.class_today=0;s.pending="高考"
	check(not Flow.simulate_first(s,d+1,false),"pending major personal decision pauses routine")
	s.pending="";s.injury="感冒"
	check(not Flow.simulate_first(s,d+1,false),"sick day does not pretend regular schedule")
	s.injury=""
	var baby:=Story.born(902,d-365)
	check(Flow.next_event(baby,d,-1,-1).day==Story.birthday(baby),"周岁抓周")
	# 从出生连续快进至入园，夹在中间的节日也不能吞掉成长。
	var infant:=Story.born(905,d)
	var cursor:=d
	var stops:Dictionary={}
	while cursor < d+1096:
		var event:=Flow.next_event(infant,cursor,-1,-1)
		if event.is_empty() or event.day<=cursor: break
		cursor=event.day
		stops[cursor-d]=event.title
	for milestone in Flow.GROWTH:
		var days:=ceili(milestone[0]*365.25-7.0/24)
		if milestone[0] in [1.0, 2.0]: days = ceili(milestone[0]*365.25)
		check(milestone[2] in Flow.tip((days+Flow.MORNING/24)/365.25),"操作提示 · "+milestone[1])
		if days == 0: continue # 出生当天已在场，不是未来的停靠点
		check(milestone[1] in stops.get(days,""),"入园前连续快进 · "+milestone[1])
	check(Flow.tip(3.0).is_empty(),"入园后不显示婴幼儿操作")
	check(stops.has(366) and stops.has(731) and stops.has(1096),"周岁、两岁和入园仍独立停靠")
	check(stops.has(373) and stops.has(402),"未完成的早期成长补记不会被跳过")
	infant.zhua="书本";infant.first_word="妈妈";infant.comfort="布老虎"
	check(Flow.growth(infant,d+373)=="" and Flow.growth(infant,d+402)=="","已亲身完成的不重复补记")
	check(Flow.growth(infant,d+1096)=="","入园后退出婴幼儿成长日历")
	var collision:=Story.born(906,DayNight.day_of(2027,2,6)-92)
	var both:=Flow.next_event(collision,collision.born+91,-1,-1)
	check("抓玩具" in both.title and "春节" in both.title,"同一天的成长与春节一并提示")
	var start:=DayNight.day_of(2027,3,1)
	var adult:=Story.born(903,start-9000)
	check(Flow.next_event(adult,start,-1,-1).day>start+31,"可跨过完整月份")
	check(Flow.next_event(adult,start,start+4,start+2).day==start+2,"搬家比约定早")
	check(Flow.next_event(adult,start,start+1,start+3).day==start+1,"实训约定比搬家早")
	check(Flow.next_event(adult,DayNight.day_of(2027,2,5),-1,-1).title=="春节","春节首日")
	check(Flow.next_event(adult,DayNight.day_of(2027,2,6),-1,-1).day>DayNight.day_of(2027,2,8),"春节不连续停三次")
	var child_day:=DayNight.day_of(2027,6,1)
	var toddler:=Story.born(904,child_day-1500)
	check(Flow.next_event(toddler,child_day-1,-1,-1).title=="六一演出","幼儿园六一演出")
	var student:=Story.born(905,start-5500)
	student.track="初中"
	var middle:=DayNight.day_of(2027,6,25)
	check(Flow.next_event(student,middle-2,-1,-1).title=="中考","中考当天保留给玩家")
	student.track="高中";student.track_start=start-1100
	var high:=DayNight.day_of(2027,6,7)
	check(Flow.next_event(student,high-2,-1,-1).title=="高考","高考当天保留给玩家")
	adult.family_play={"due":start+5}
	check(Flow.next_event(adult,start,-1,-1).day==start+5,"家庭预产期")
	check(Story.valid(s) and Flow.valid(s.time_flow),"new flow is persisted in the real life save")
	var copy:Dictionary=bytes_to_var(var_to_bytes(s))
	check(copy.time_flow==s.time_flow and Story.valid(copy),"save roundtrip")
	check(not Flow.choose(s,"invalid"),"invalid mode rejected")
	var bad:=s.duplicate(true);bad.time_flow.mode="fake";check(not Story.valid(bad),"invalid save mode rejected")
	bad=s.duplicate(true);bad.time_flow.span=1000;check(not Story.valid(bad),"invalid save cadence rejected")
	bad=s.duplicate(true);bad.time_flow.last_schedule="today";check(not Story.valid(bad),"invalid date rejected")
	check(Flow.choose(s,Flow.FAST) and s.time_flow.last_schedule==d,"switching mode retains schedule history")
	print("TIME FLOW ",passed," passed / ",failed," failed")
	quit(0 if failed==0 else 1)
