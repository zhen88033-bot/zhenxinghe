extends RefCounted
## 可持久的学生真实活动记录。每个绝对日期+业务键只完成一次；回调重复/倒拨不刷成长。
const FRESH:={"day":-1,"done":[],"counts":{},"savings_goal":0}
const TYPES:=["小学班务","小学游戏","小学社团·编程","小学社团·绘画","小学社团·合唱","小学社团·科技制作","小学社团·书法","小学社团·棋类","初中好友互助","初中社团·科学","初中社团·球类","初中备考·数学","初中备考·英语","初中备考·理科","初中家庭协商"]
static func valid(raw:Variant)->bool:
	if not raw is Dictionary: return false
	if not raw.get("day") is int or raw.day< -1 or raw.day>1000000:return false
	if not raw.get("done") is Array or raw.done.size()>160:return false
	var seen:={}
	for x in raw.done:
		if not x is String or x.length()>180 or seen.has(x):return false
		seen[x]=true
	if not raw.get("counts") is Dictionary or raw.counts.size()>TYPES.size():return false
	for k in raw.counts:
		if k not in TYPES or not raw.counts[k] is int or raw.counts[k]<0 or raw.counts[k]>100000:return false
	var plan=raw.get("plan",{})
	if not plan is Dictionary:return false
	if not plan.is_empty():
		for k in ["date","study","club"]:
			if not plan.get(k) is int or plan[k]<0 or plan[k]>1000000:return false
	return raw.get("savings_goal") is int and raw.savings_goal>=0 and raw.savings_goal<=3
static func data(s:Dictionary,keep:=false)->Dictionary:
	var d:Variant=s.get("school_growth",{})
	if valid(d):return d
	if not keep:return FRESH.duplicate(true)
	s.school_growth=FRESH.duplicate(true)
	return s.school_growth
static func once(s:Dictionary,date:int,key:String)->bool:
	if date<0 or key.is_empty() or key.length()>180:return false
	var d:=data(s,true)
	if date<d.day:return false
	if date>d.day:d.day=date;d.done.clear()
	if d.done.size()>=160 or key in d.done:return false
	d.done.append(key)
	return true
static func count(s:Dictionary,key:String)->int:
	return int(data(s).counts.get(key,0))
static func record(s:Dictionary,date:int,key:String,token:="")->bool:
	if key not in TYPES or not once(s,date,"成长:"+key+token):return false
	var d:=data(s,true)
	d.counts[key]=mini(100000,count(s,key)+1)
	return true
static func role(s:Dictionary)->String:
	var n:=count(s,"小学班务")
	return "值日组长" if n>=6 else "图书管理员" if n>=3 else "班级小志愿者"
static func saves(s:Dictionary)->int:
	var d:=data(s,true)
	var amount:int=s.get("pupil",{}).get("savings",0)
	var tier:=3 if amount>=30 else 2 if amount>=15 else 1 if amount>=5 else 0
	d.savings_goal=maxi(d.savings_goal,tier)
	return d.savings_goal
