extends SceneTree
const S:=preload("res://脚本/人生档案.gd")
const B:=preload("res://脚本/人生升学账.gd")
const C:=preload("res://脚本/人生职业账.gd")
class Life:
	var data:Dictionary={}
var passed:=0
var failed:=0
func check(ok:bool,s:String)->void:
	print("通过 " if ok else "失败 ",s)
	if ok:passed+=1
	else:failed+=1
func _initialize()->void:
	var day:=DayNight.day_of(2026,10,14)
	var s:=S.born(413,day-17*366);s.track="高中";s.track_start=day-366;s.edu="初中"
	check(B.select_electives(s,day,["物理","化学","地理"]),"高中实际选科提交结构")
	check(not B.select_electives(s,day,["历史","生物","地理"]),"当天重复改变选科拒绝")
	check(B.exam(s,day,"模考",5,6) and s.study_path.mock_score==625 and s.score==0,"模考只记录分数且不替代正式高考")
	check(not B.exam(s,day,"模考",6,6),"当日重复模考不加课时")
	check(B.dorm_checkin(s,day) and B.rest(s,day) and not B.rest(s,day),"床位登记、实际休息当日一次")
	check(B.wish(s,day,"大学") and not B.can_admit(s,day,"大学"),"志愿登记不虚构录取")
	s.pending="高考";s.score=460;s.zk_seen=false
	check(not B.can_admit(s,day,"大学"),"未查分禁止录取")
	s.zk_seen=true
	check(B.can_admit(s,day,"大学"),"正式高考出分及条件满足")
	var rng:=RandomNumberGenerator.new();rng.seed=17;S.choose(s,"大学",day,rng)
	s.born=day-20*366
	check(B.major(s,day,"机械工程") and s.track=="大学","大学专业实际提交不改变学段")
	var before:float=s.skills["手艺"]
	check(B.project(s,day,"机械工程") and s.skills["手艺"]>before and not B.project(s,day,"机械工程"),"专业项目一次实际学分,不重复")
	check(not B.project(s,day+1,"计算机") and not B.major(s,day+1,"计算机"),"不能跨专业冒领或随意改专业")
	check(B.exam(s,day,"校内英语水平证",2,4) and s.study_path.certs.is_empty(),"证书考试不合格不给证")
	check(B.exam(s,day+1,"校内英语水平证",3,4) and s.study_path.certs==["校内英语水平证"],"模拟证书达标才记证")
	check(B.exam(s,day,"考研模拟",3,4) and B.grad_ready(s),"真实考研准备达标")
	check(B.placement(s,day,"实习","枕钢机械厂","车工"),"项目达标可登记实际实习岗位")
	check(not B.verify_placement(s,day),"未完成真实职业工序拒绝验收")
	var life:=Life.new();life.data={"story":s,"cash":100}
	C.task(life,"不相干单位","车工",day,10,45,6)
	C.task(life,"枕钢机械厂","车工",day,10,45,6)
	check(not B.verify_placement(s,day),"其他岗位与一件实习均不够")
	C.task(life,"枕钢机械厂","车工",day,10,45,6)
	check(B.verify_placement(s,day) and s.study_path.intern_count==1 and life.data.cash==100,"使用原职业实际计件验收，不额外发钱")
	check(s.track=="大学" and not B.verify_placement(s,day),"不抢人生学段、不重复实习")
	check(B.placement(s,day,"兼职","枕钢机械厂","车工") and not B.verify_placement(s,day),"兼职必须比登记时有新计件")
	C.task(life,"枕钢机械厂","车工",day+1,10,45,6)
	check(B.verify_placement(s,day+1) and s.study_path.part_count==1,"真实兼职回来登记")
	check(B.together(s,day,"mate") and not B.together(s,day,"mate"),"成人校园陪伴每天一次")
	check(not B.together(s,day+1,"other") and B.together(s,day+1,"mate"),"稳定同学身份，不更换冒领")
	check(B.valid(s.study_path) and S.valid(s),"升学账与现有故事格式兼容")
	print("升学账：",passed,"通过，",failed,"失败")
	quit(0 if failed==0 else 1)
