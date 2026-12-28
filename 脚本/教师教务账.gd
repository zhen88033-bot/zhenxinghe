extends RefCounted
## 现场业务结果记录，独立于工资、通用成长证据。每种管理工作每天只登记一次。
const FRESH:={"lesson_day":-1,"lesson_n":0,"lesson_topic":"","attendance_day":-1,"attendance_n":0,"attendance":[],"helper":-1,"research_day":-1,"research_n":0,"topic":"","review_day":-1,"review_n":0,"principal_day":-1,"principal_n":0,"priority":""}
const PRIORITIES:=["课堂","班务","教研"]
static func valid(raw:Variant)->bool:
	if not raw is Dictionary:return false
	for k in ["lesson","attendance","research","review","principal"]:
		var d=raw.get(k+"_day");var n=raw.get(k+"_n")
		if not d is int or not n is int or d< -1 or d>1000000 or n<0 or n>1000000 or (d==-1)!=(n==0):return false
	var p=raw.get("attendance")
	if not p is Array or p.size() not in [0,7]:return false
	for x in p:
		if not x is int or x<0 or x>6 or p.count(x)!=1:return false
	if (raw.attendance_n==0)!=p.is_empty():return false
	if not raw.get("helper") is int or (raw.helper!=-1 if p.is_empty() else raw.helper not in p):return false
	for k in ["lesson_topic","topic"]:
		if not raw.get(k) is String or raw[k].length()>80:return false
	if (raw.lesson_n==0)!=(raw.lesson_topic==""):return false
	if raw.research_n>0 and raw.lesson_n==0:return false
	if raw.review_n>0 and not ready(raw):return false
	if raw.principal_n>0 and raw.review_n==0:return false
	return raw.get("priority") in [""]+PRIORITIES and (raw.research_n==0)==(raw.topic=="") and (raw.principal_n==0)==(raw.priority=="")
static func data(row:Dictionary,keep:=false)->Dictionary:
	var r=row.get("teacher_school",{})
	if valid(r):return r
	if keep:row.teacher_school=FRESH.duplicate(true);return row.teacher_school
	return FRESH.duplicate(true)
static func record(row:Dictionary,kind:String,day:int,detail:Variant=null)->bool:
	if kind not in ["lesson","attendance","research","review","principal"] or day<0 or day>1000000:return false
	var r:=data(row,true)
	if day<=int(r[kind+"_day"]):return false
	for k in ["lesson","attendance","research","review","principal"]:
		if day<int(r[k+"_day"]):return false
	if kind=="lesson":
		if not detail is String or detail.is_empty() or detail.length()>80:return false
		r.lesson_topic=detail
	elif kind=="attendance":
		if not detail is Dictionary or not detail.get("present") is Array or detail.present.size()!=7 or not detail.get("helper") is int:return false
		for n in detail.present:
			if not n is int or n<0 or n>6 or detail.present.count(n)!=1:return false
		if detail.helper not in detail.present:return false
		r.attendance=detail.present.duplicate()
		r.helper=detail.helper
	elif kind=="research":
		if not detail is String or detail.is_empty() or detail!=r.lesson_topic:return false
		r.topic=detail
	elif kind in ["review","principal"]:
		if not ready(r):return false
		if kind=="principal":
			if r.review_n<1 or detail!=priority(r):return false
			r.priority=detail
	r[kind+"_day"]=day
	r[kind+"_n"]=mini(1000000,int(r[kind+"_n"])+1)
	return true
static func ready(r:Dictionary)->bool:return r.lesson_n>0 and r.attendance_n>0 and r.research_n>0
static func priority(r:Dictionary)->String:
	var vals:Array=[r.lesson_n,r.attendance_n,r.research_n]
	return PRIORITIES[vals.find(vals.min())]
