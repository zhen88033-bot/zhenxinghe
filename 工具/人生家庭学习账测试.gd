extends SceneTree
const Story:=preload("res://脚本/人生档案.gd")
const F:=preload("res://脚本/人生家庭账.gd")
const Study:=preload("res://脚本/人生大学实训.gd")
var fail:=0;var passed:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	print("PASS " if ok else "FAIL ",label)
	if ok:passed+=1
	else:fail+=1
func run()->void:
	var s:=Story.born(77,18000)
	var day:=18000+25*365
	check(not s.has("family_play"),"old family save still optional")
	var name_:String=F.candidate(s,day)
	check(not name_.is_empty() and s.partner.is_empty() and not s.married,"candidate is not an automatic relationship")
	check(F.talk(s,day) and s.partner==name_ and not F.talk(s,day),"real meeting identifies contact once per day")
	check(not F.marry(s,day),"first visit not automatic marriage")
	for i in range(1,4):F.talk(s,day+i)
	check(F.can_marry(s,day+3) and not s.married,"four real meetings create option but no forced marriage")
	check(F.marry(s,day+3) and s.married,"explicit choice sets married")
	check(F.plan_child(s,day+3) and not F.plan_child(s,day+3),"explicit family plan once")
	check(F.arrival(s,day+100).is_empty() and s.kids==0,"no instant child from request")
	check(F.cancel_plan(s,day+5) and F.arrival(s,day+300).is_empty(),"cancel plan before due")
	check(F.plan_child(s,day+10),"choose family plan again")
	var child:=F.arrival(s,day+290)
	check(not child.is_empty() and child.born==day+290 and s.kids==1,"actual child has persistent identity/birth date")
	check(F.arrival(s,day+291).is_empty() and s.kids==1,"birth not repeated")
	check(F.care_child(s,0,day+300) and not F.care_child(s,0,day+300),"one real family interaction per day")
	check(F.care_parent(s,0,day+300) and not F.care_parent(s,0,day+300),"parent care tracked")
	s.track="退休";var old:float=s.risks[0];s.risks[0]=50
	check(F.walk(s,day+301) and s.risks[0]<50 and not F.walk(s,day+301),"retirement actual walking benefit once")
	check(F.valid(s.family_play,s.kids) and Story.valid(s),"family state valid in actual save")
	var cp:Dictionary=bytes_to_var(var_to_bytes(s));cp.family_play.children[0].bond=999
	check(not Story.valid(cp),"reject invalid child bond")
	var legacy:=Story.born(88,18000);legacy.kids=2;legacy.married=true;legacy.partner="王同学"
	var migrated:=F.ensure(legacy,day)
	check(migrated.children.size()==2 and migrated.bond>=65 and Story.valid(legacy),"migrate old family count once")
	check(F.ensure(legacy,day+365).children==migrated.children,"legacy child ages do not reset")
	var student:=Story.born(89,18000);student.track="大学";student.track_start=day
	var before:float=student.skills["手艺"]
	check(Study.record(student,day,"实训") and student.skills["手艺"]>before and student.class_today==1,"physical practice credits skill and class")
	check(not Study.record(student,day,"实训") and Study.record(student,day,"阅读") and student.class_today==2,"distinct real course tasks once")
	check(Study.record(student,day+1,"阅读") and student.study_work.read==2 and Story.valid(student),"next day's real study and persistent record")
	s.alive=false
	check(Story.inherit_child(s,0,day+301).is_empty(),"minor child cannot be selected for adult inheritance")
	var next:=Story.inherit_child(s,0,child.born+20*365+5)
	check(not next.is_empty() and next.name==child.name and next.born==child.born and next.track=="待业" and Story.valid(next),"existing adult child continues as distinct life")
	check(not next.has("career") and next.kin_alive[0]!=(next.kin_alive[1]),"does not inherit parent career; deceased parent retained")
	print("FAMILY/STUDY ",passed," passed / ",fail," failed");quit(0 if fail==0 else 1)
