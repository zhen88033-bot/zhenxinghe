extends SceneTree
const Q:=preload("res://脚本/岗位资历.gd")
const B:=preload("res://脚本/行业账.gd")
var fail:=0
var passed:=0
func _initialize()->void:run.call_deferred()
func check(ok: bool, msg: String)->void:
	print("PASS " if ok else "FAIL ",msg)
	if ok: passed+=1
	else: fail+=1
func run()->void:
	check(Q.supports("H1") and Q.supports("S8") and not Q.supports("G2") and not Q.supports(""),"targets service industries only")
	var r:=B.FRESH.duplicate()
	check(not r.has("qualification") and Q.name_for(r)=="新入职" and Q.multiplier(r)==1.0,"old record read does not allocate")
	check(not Q.request(r) and not Q.certify(r),"no hiring or work cannot promote")
	r.on=true
	for i in 8: Q.completed(r,100)
	check(Q.data(r).pieces==8 and Q.data(r).days==1,"eight pieces on one actual day count one day")
	check(not Q.eligible(r),"cannot earn rank by grinding one day")
	Q.completed(r,101);Q.completed(r,102)
	check(Q.eligible(r) and Q.request(r),"real work on three days allows request")
	check(not Q.request(r) and Q.next_assessment(r)==1,"one assessment request")
	Q.completed(r,102,0)
	check(not Q.ready(r) and Q.data(r).proof==0,"already dispatched ordinary order not credited as assessment")
	Q.completed(r,102,2)
	check(Q.data(r).proof==0,"wrong target never credits")
	Q.completed(r,102,1)
	check(Q.ready(r) and not Q.eligible(r) and Q.next_assessment(r)==0,"actual completed assessment requires in-person review")
	check(Q.name_for(r)=="新入职" and Q.multiplier(r)==1.0,"completed assessment not automatic promotion")
	check(Q.certify(r) and Q.name_for(r)=="熟练岗" and is_equal_approx(Q.multiplier(r),1.1),"certifies first actual rank")
	check(not Q.certify(r) and Q.valid(Q.data(r)),"cannot certify twice")
	for d in range(103,110):
		for i in 3: Q.completed(r,d)
	check(Q.data(r).days==10 and Q.eligible(r) and Q.request(r) and Q.next_assessment(r)==2,"senior requires tenure and real orders")
	Q.completed(r,110,2)
	check(not Q.ready(r) and Q.data(r).proof==1,"senior requires two completed assessment orders")
	Q.completed(r,110,2)
	check(Q.ready(r) and Q.certify(r) and Q.name_for(r)=="资深岗" and is_equal_approx(Q.multiplier(r),1.2),"senior rank only after both work and review")
	check(not Q.eligible(r) and not Q.request(r),"no infinite promotions")
	var stored: Dictionary=bytes_to_var(var_to_bytes({"work":{"actual workplace":r}}))
	check(B.valid(stored) and stored.work["actual workplace"].qualification==r.qualification,"actual rank and assessment saved")
	stored.work["actual workplace"].qualification.rank=99
	check(not B.valid(stored),"corrupt rank invalid")
	stored.work["actual workplace"].qualification=r.qualification.duplicate()
	stored.work["actual workplace"].qualification.days=999999
	check(not B.valid(stored),"impossible work history invalid")
	var old: Dictionary=B.FRESH.duplicate()
	check(B.valid({"work":{"old":old}}),"legacy save accepted")
	Q.completed(old,-2500);Q.completed(old,-2500);Q.completed(old,-2499)
	check(Q.data(old).days==2 and Q.valid(Q.data(old)),"historical dates supported")
	check(not Q.eligible(old),"unhired record cannot request")
	print("QUALIFICATION ",passed," passed, ",fail," failed")
	quit(0 if fail==0 else 1)
