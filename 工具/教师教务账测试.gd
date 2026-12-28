extends SceneTree
const B:=preload("res://脚本/教师教务账.gd")
const P:=preload("res://脚本/代表职业账.gd")
var failed:=0
class TestLife:
	var data:Dictionary={}
func check(ok:bool,title:String):
	print("通过 " if ok else "失败 ",title)
	if not ok:failed+=1
func _initialize():
	if not OS.has_environment("DREAM_TEST"):quit(2);return
	var row:Dictionary={}
	check(B.valid(B.data(row)) and not row.has("teacher_school"),"旧工作行只读兼容")
	check(not B.record(row,"review",20000),"缺实际成果不能验收")
	check(B.record(row,"lesson",20000,"图形认识") and not B.record(row,"lesson",20000,"重复"),"实际教案与每日唯一")
	check(not B.record(row,"attendance",20000,{"present":[0,1,2,3,4,5,5],"helper":2}),"重复座位拒绝")
	check(not B.record(row,"attendance",20000,{"present":[0,1,2,3,4,5,6],"helper":8}),"值日生须实际到场")
	check(B.record(row,"attendance",20000,{"present":[0,1,2,3,4,5,6],"helper":5}),"七人点名及实际值日")
	check(not B.record(row,"research",20000,"非实际主题") and B.record(row,"research",20000,"图形认识"),"教研仅同课真实样例")
	check(B.record(row,"review",20000),"实际三类档案齐才验收")
	check(not B.record(row,"principal",20000,"班务"),"校务调度须优先实际较少项目")
	check(B.record(row,"principal",20000,"课堂"),"真实调度目标")
	check(not B.record(row,"lesson",19999,"回拨"),"日期倒拨不刷")
	var saved:Dictionary=bytes_to_var(var_to_bytes(row));check(B.valid(saved.teacher_school),"教务账存档")
	saved.teacher_school.attendance[0]=6
	check(not B.valid(saved.teacher_school),"损坏点名拒绝")
	var l:=TestLife.new()
	for d in range(20000,20003):
		for event in ["备课","授课","批改"]:P.mark(l,"教师",event,d,"actual")
	check(P.eligible(l,"教师") and not P.advance(l,"教师",20002,false),"满足证据仍需现场主管")
	check(P.advance(l,"教师",20002,true) and P.rank_name(l,"教师")=="骨干教师","真实资历晋升")
	print("教师教务账失败数 ",failed)
	quit(1 if failed else 0)
