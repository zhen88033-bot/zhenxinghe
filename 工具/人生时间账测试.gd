extends SceneTree
const Flow:=preload("res://脚本/人生时间.gd")
const Story:=preload("res://脚本/人生档案.gd")
const Career:=preload("res://脚本/人生职业账.gd")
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
	check(Flow.mode(s)==Flow.PROGRESS and not Flow.explicit(s) and Flow.gap(s,d,75)==75,"old save retains original growth cadence")
	check(Story.valid(s),"old save compatible")
	check(Flow.choose(s,Flow.FREE) and Flow.gap(s,d,75)==1,"free day duration")
	check(not Flow.simulate_first(s,d,false),"free mode does not simulate school or work")
	check(not Flow.free_sleep_available(10) and Flow.free_sleep_available(19) and Flow.free_sleep_available(3),"free play continues through daytime")
	check(Flow.choose(s,Flow.DAILY) and Flow.gap(s,d,75)==1 and Flow.simulate_first(s,d,false),"schedule automatically settles a whole routine day")
	Flow.record_schedule(s,d)
	check(not Flow.simulate_first(s,d,false) and Flow.simulate_first(s,d+1,false),"same schedule day cannot be counted twice")
	check(not Flow.simulate_first(s,d+1,true),"do not simulate important exam")
	s.class_today=2
	check(not Flow.simulate_first(s,d+1,false),"actual attendance cannot receive simulated attendance too")
	s.class_today=0;s.pending="高考"
	check(not Flow.simulate_first(s,d+1,false),"pending major personal decision pauses routine")
	s.pending="";s.injury="感冒"
	check(not Flow.simulate_first(s,d+1,false),"sick day does not pretend regular schedule")
	s.injury=""
	check(Flow.choose(s,Flow.PROGRESS,7) and Flow.gap(s,d,75)==7,"week mode")
	check(Flow.choose(s,Flow.PROGRESS,30) and Flow.gap(s,d,75)==29,"calendar month clamps Jan 31 to leap Feb 29")
	check(Flow.month_days(DayNight.day_of(2027,1,31))==28 and Flow.month_days(DayNight.day_of(2027,12,31))==31,"calendar handles short month and year crossing")
	check(Flow.month_days(DayNight.day_of(2027,4,15))==30,"regular calendar month")
	check(Story.valid(s) and Flow.valid(s.time_flow),"new flow is persisted in the real life save")
	var copy:Dictionary=bytes_to_var(var_to_bytes(s))
	check(copy.time_flow==s.time_flow and Story.valid(copy),"save roundtrip")
	check(not Flow.choose(s,"invalid"),"invalid mode rejected")
	var bad:=s.duplicate(true);bad.time_flow.mode="fake";check(not Story.valid(bad),"invalid save mode rejected")
	bad=s.duplicate(true);bad.time_flow.span=1000;check(not Story.valid(bad),"invalid save cadence rejected")
	bad=s.duplicate(true);bad.time_flow.last_schedule="today";check(not Story.valid(bad),"invalid date rejected")
	check(Flow.choose(s,Flow.DAILY) and s.time_flow.last_schedule==d,"switching mode retains schedule history")
	print("TIME FLOW ",passed," passed / ",failed," failed")
	quit(0 if failed==0 else 1)
