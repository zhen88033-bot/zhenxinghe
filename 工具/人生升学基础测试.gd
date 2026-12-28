extends SceneTree
const B:=preload("res://脚本/人生升学账.gd")
const Q:=preload("res://脚本/人生升学题库.gd")
var failed:=0
var passed:=0
func check(ok:bool,label:String)->void:
	print("通过 " if ok else "失败 ",label)
	if ok:passed+=1
	else:failed+=1
func _initialize()->void:
	check(B.valid({}) and B.valid(B.fresh()),"旧档及新账结构合法")
	check(B.electives_ok(["物理","化学","地理"]),"3+1+2 正确组合")
	check(not B.electives_ok(["物理","历史","化学"]) and not B.electives_ok(["历史","地理","地理"]),"双首选和重复不合法")
	var d:=B.fresh();d.electives=["历史","政治","地理"]
	check(B.valid(d) and B.elective_course({"study_path":d},"文科",1)=="道德与法治","选科对应课程")
	d.mock_score=780;check(not B.valid(d),"非法模拟卷分数拒绝");d.mock_score=0
	d.placement={"kind":"实习","site":"真实站点","job":"车工","baseline":2,"day":100}
	check(B.valid(d),"真实岗位委托存档")
	d.placement.baseline=-1;check(not B.valid(d),"伪造计件基线拒绝")
	for kind in ["模考"]+B.CERTS+["考研模拟"]:
		var questions:=Q.make(kind,["物理","化学","生物"],"机械工程",2026)
		check(questions.size()==(6 if kind=="模考" else 4),kind+" 实际独立题组")
		check(questions.all(func(q):return q.options.size()==3 and q.answer>=0 and q.answer<3),kind+" 题目有唯一可核对选项")
	for major in B.MAJORS:
		check(B.project_check(major,1,1) and not B.project_check(major,0,1),major+" 独立实际核验逻辑")
	print("升学基础：",passed,"通过，",failed,"失败")
	quit(0 if failed==0 else 1)
