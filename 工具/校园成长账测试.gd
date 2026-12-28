extends SceneTree
const B:=preload("res://脚本/校园成长账.gd")
var fail_n:=0
func check(ok:bool,t:String):
	print("通过 " if ok else "失败 ",t)
	if not ok:fail_n+=1
func _initialize():
	if not OS.has_environment("DREAM_TEST"):quit(2);return
	var s:Dictionary={}
	check(B.data(s).is_empty()==false and not s.has("school_growth"),"旧档只读不污染")
	check(B.record(s,20000,"小学班务"),"第一天班务")
	check(not B.record(s,20000,"小学班务") and B.count(s,"小学班务")==1,"当天重复不增长")
	check(B.record(s,20001,"小学班务") and not B.record(s,20000,"小学班务"),"日期倒拨不刷计数")
	check(B.record(s,20002,"小学班务") and B.role(s)=="图书管理员","实际三日成为管理员")
	for d in range(20003,20006):B.record(s,d,"小学班务")
	check(B.role(s)=="值日组长","六日形成值日组长")
	check(B.record(s,20006,"小学社团·绘画") and B.record(s,20006,"小学社团·棋类"),"社团分别累积")
	s.pupil={"savings":15}
	check(B.saves(s)==2,"存钱目标第二级")
	s.pupil.savings=0
	check(B.saves(s)==2,"取钱不抹掉已达成里程碑")
	B.data(s,true).plan={"date":20006,"study":3,"club":2}
	var saved:Dictionary=bytes_to_var(var_to_bytes(s))
	check(B.valid(saved.school_growth) and saved.school_growth.plan.study==3,"家庭计划与成长统计往返")
	saved.school_growth.done.append(saved.school_growth.done[0])
	check(not B.valid(saved.school_growth),"重复活动编号拒绝")
	saved=bytes_to_var(var_to_bytes(s));saved.school_growth.counts["未知项"]=1
	check(not B.valid(saved.school_growth),"未知增长类型拒绝")
	print("校园成长账失败数 ",fail_n);quit(1 if fail_n else 0)
