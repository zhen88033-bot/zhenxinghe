extends SceneTree
const S:=preload("res://脚本/人生档案.gd")
const C:=preload("res://脚本/人生职业账.gd")
const H:=preload("res://脚本/高中课程.gd")
class Life:
	var data:Dictionary={}
var fail:=0
var passed:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	print("PASS " if ok else "FAIL ",msg)
	if ok:passed+=1
	else:fail+=1
func date(y:int,m:int,d:int)->int:
	return int(Time.get_unix_time_from_datetime_dict({"year":y,"month":m,"day":d,"hour":12,"minute":0,"second":0})/86400)
func run()->void:
	var rng:=RandomNumberGenerator.new();rng.seed=728
	var s:=S.born(52,date(2008,6,1))
	var begin:=date(2023,9,1)
	s.pending="中考";s.score=600
	S.choose(s,"高中",begin,rng)
	check(S.stage(s,begin)=="高中" and s.mates.size()==31 and s.teachers.size()==9,"actual high school roster")
	check(S.room_stage("高中") and S.exam_room("高三复读"),"high school real room and exam")
	var exam_day:=-1
	for d in range(date(2026,6,1),date(2026,6,15)):
		if S.exam_kind(s,d)=="高考":exam_day=d;break
	check(exam_day>0 and S.school_day(exam_day),"actual scheduled graduation exam")
	var res:=S.grade_exam(s,exam_day,"高考",{"语文":110,"数学":120,"英语":100,"理科":115,"文科":90})
	check(res.full==150 and res.total==535,"five real papers total 750")
	S.after_exam(s,res,exam_day,rng)
	check(s.pending=="高考" and not s.zk_seen and s.score==535 and S.score_day(exam_day,"高考")==date(2026,6,25),"college entrance exam waits for announced score date")
	s.zk_seen=true
	S.choose(s,"工作",date(2026,6,25),rng)
	check(s.track=="待业" and s.job.is_empty() and s.income==0,"graduation does not invent an employer")
	var life:=Life.new()
	life.data={"story":s,"cash":0,"trade":{"work":{}}}
	var d:=date(2026,6,29)
	check(C.qualification(s,"程序员")!="" and C.qualification(s,"学徒工")=="","education gates skilled jobs without barring apprentices")
	check(C.simulated(life,d,false,"工作")==0,"no real employer no fast-forward salary")
	C.task(life,"光明食品厂","食堂帮工",d,30,45,6)
	var c:=C.data(s)
	check(s.track=="工作" and c.unit=="光明食品厂" and s.job=="食堂帮工","physical task establishes actual career")
	check(c.days==1 and c.jobs[c.unit].pieces==1 and c.jobs[c.unit].earned==30 and life.data.cash==0,"physical work records but does not pay twice")
	C.task(life,"光明食品厂","食堂帮工",d,32,45,6)
	check(c.days==1 and c.jobs[c.unit].pieces==2,"same-day tasks not duplicate days")
	C.paid(life,c.unit,d,92)
	check(c.jobs[c.unit].received==92 and life.data.cash==0,"actual wages only tracked not added by adapter")
	life.data.trade.work[c.unit]={"on":true,"last":d}
	check(C.simulated(life,d,true,"工作")==0 and C.simulated(life,d,false,"工作")==0,"lived day and same-date work no simulated wages")
	var income:=C.simulated(life,d+1,false,"工作")
	check(income>0 and c.sim_days==1 and c.jobs[c.unit].pieces==2 and life.data.trade.work[c.unit].last==d+1,"explicit fast-forward works with an established employer, no fake pieces")
	check(C.simulated(life,d+1,false,"工作")==0,"same simulated date idempotent")
	life.data.trade.work[c.unit].on=false
	check(C.simulated(life,d+2,false,"工作")==0,"no longer employed no simulated wages")
	var retired:=s.duplicate(true);retired.income=1000
	var small_pension:=C.pension(retired);retired.career.sim_days=5200
	check(C.pension(retired)>small_pension,"years of actual/simulated employment affect game pension")
	check(C.valid(c) and S.valid(s),"combined career and school save valid")
	var save:Dictionary=bytes_to_var(var_to_bytes(s))
	check(S.valid(save) and save.career==s.career,"career state persists")
	save.career.jobs[c.unit].pieces=-5
	check(not S.valid(save),"corrupt career state rejected")
	var student:=S.born(108,date(2008,6,1))
	student.track="大学";student.edu="高中";student.track_start=date(2026,6,1)
	life.data.story=student
	C.task(life,"便利店","店员",d,15,45,6)
	check(student.track=="大学" and student.career.jobs.has("便利店"),"student real part time retains university stage")
	var q:=H.question("数学",rng)
	check(q.options.size()==3 and q.answer>=0 and q.answer<3 and q.text.contains("等差数列"),"distinct high-school question")
	print("LIFE CONTINUITY ",passed," passed, ",fail," failed")
	quit(0 if fail==0 else 1)
