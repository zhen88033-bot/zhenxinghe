extends RefCounted
## 成家与代际的保存账：关系由玩家实际见面发展，亲子陪伴按实际一天一次记录，孩子年龄随世界日历变化。
const NAMES := ["安安","晨晨","小星","雨桐","晓阳","乐乐","小满","思远","清禾","宁宁"]
static func fresh()->Dictionary:
	return {"v":1,"candidate":"","bond":20,"meetings":0,"last":-1,"due":-1,"children":[],"parents":[50,50],"parent_last":[-1,-1],"walk_day":-1,"walk_days":0}
static func data(s:Dictionary,keep:=true)->Dictionary:
	if keep:return s.get_or_add("family_play",fresh())
	return s.get("family_play",{})
static func _int(x:Variant,low:=0,high:=1000000000)->bool:
	return x is int and x>=low and x<=high
static func valid(v:Variant,kids:int)->bool:
	if not v is Dictionary:return false
	if v.is_empty():return true
	for k in fresh():if not v.has(k):return false
	if v.v!=1 or not v.candidate is String or v.candidate.length()>12 or not _int(v.bond,0,100) or not _int(v.meetings) or not _int(v.last,-1) or not _int(v.due,-1):return false
	if not _int(v.walk_day,-1) or not _int(v.walk_days) or not v.parents is Array or not v.parent_last is Array or v.parents.size()!=2 or v.parent_last.size()!=2:return false
	for i in 2:
		if not _int(v.parents[i],0,100) or not _int(v.parent_last[i],-1):return false
	if not v.children is Array or v.children.size()>3 or v.children.size()!=kids:return false
	for x in v.children:
		if not x is Dictionary or not x.get("name") is String or x.name.length()>12 or x.get("sex") not in ["男","女"]:return false
		if not _int(x.get("born"),0) or not _int(x.get("seed")) or not _int(x.get("bond"),0,100) or not _int(x.get("last"),-1):return false
	return true
static func _record(s:Dictionary,day:int,words:String)->void:
	s.memories.append([day,words])
	if s.memories.size()>120:s.memories.remove_at(1)
static func _child(s:Dictionary,born:int,i:int)->Dictionary:
	var seed:=posmod(int(s.seed)+81713*(i+1),1000000000)
	return {"name":String(s.name).substr(0,1)+NAMES[posmod(seed,NAMES.size())],"sex":"男" if seed%2==0 else "女","born":born,"seed":seed,"bond":55,"last":-1}
## 老存档只有孩子人数：只补足记录一次，已保存的真实年龄不再改变。
static func ensure(s:Dictionary,day:int)->Dictionary:
	var existed:bool=s.has("family_play")
	var f:=data(s)
	if not existed and s.get("married",false):f.bond=75;f.meetings=4
	if not s.get("partner","").is_empty():f.candidate=s.partner
	while f.children.size()<clampi(int(s.get("kids",0)),0,3):
		var years:=maxi(0,int((day-int(s.born))/365.25)-26-f.children.size()*4)
		f.children.append(_child(s,maxi(int(s.born),day-years*365),f.children.size()))
	return f
static func candidate(s:Dictionary,day:int,preferred:String="")->String:
	var f:=ensure(s,day)
	if not f.candidate.is_empty():return f.candidate
	var seed:=posmod(int(s.seed)+991173,1000000000)
	f.candidate=preferred if not preferred.is_empty() else ["林","许","周","孟","赵","陈"][seed%6]+NAMES[posmod(seed/7,NAMES.size())]
	return f.candidate
static func talk(s:Dictionary,day:int)->bool:
	var f:=ensure(s,day)
	if f.candidate.is_empty() or day<=f.last:return false
	if s.get("partner","").is_empty():s.partner=f.candidate
	f.last=day;f.meetings=mini(1000000000,f.meetings+1);f.bond=mini(100,int(f.bond)+12)
	if f.meetings==1:_record(s,day,"在枕川亲自和"+s.partner+"见面")
	return true
static func can_marry(s:Dictionary,day:int)->bool:
	var f:=ensure(s,day)
	return not s.get("married",false) and not s.get("partner","").is_empty() and day-int(s.born)>=int(22*365.25) and f.meetings>=4 and f.bond>=65
static func marry(s:Dictionary,day:int)->bool:
	if not can_marry(s,day):return false
	s.married=true;_record(s,day,"与"+s.partner+"商量后决定共同生活")
	return true
static func plan_child(s:Dictionary,day:int)->bool:
	var f:=ensure(s,day)
	if not s.married or f.bond<65 or f.due>=0 or f.children.size()>=3 or day-int(s.born)>=42*365:return false
	f.due=day+280;_record(s,day,"和伴侣商量后计划迎接一个新家庭成员")
	return true
static func cancel_plan(s:Dictionary,day:int)->bool:
	var f:=ensure(s,day)
	if f.due<0:return false
	f.due=-1;_record(s,day,"暂时取消了新家庭成员计划")
	return true
static func arrival(s:Dictionary,day:int)->Dictionary:
	if not s.has("family_play"):return {}
	var f:=ensure(s,day)
	if not s.married or f.due<0 or day<f.due or f.children.size()>=3:return {}
	var x:=_child(s,day,f.children.size());f.children.append(x)
	f.due=-1;s.kids=f.children.size()
	_record(s,day,"孩子"+x.name+"出生了")
	return x
static func care_child(s:Dictionary,index:int,day:int)->bool:
	var f:=ensure(s,day)
	if index<0 or index>=f.children.size():return false
	var x:Dictionary=f.children[index]
	if day<=x.last:return false
	x.last=day;x.bond=mini(100,int(x.bond)+8)
	if x.bond>=95 and x.bond-8<95:_record(s,day,"和孩子"+x.name+"一起度过了很多亲历日")
	return true
static func care_parent(s:Dictionary,index:int,day:int)->bool:
	if index<0 or index>1 or not s.kin_alive[index]:return false
	var f:=ensure(s,day)
	if day<=f.parent_last[index]:return false
	f.parent_last[index]=day
	f.parents[index]=mini(100,int(f.parents[index])+3)
	return true
static func walk(s:Dictionary,day:int)->bool:
	var f:=ensure(s,day)
	if s.get("track","")!="退休" or day<=f.walk_day:return false
	f.walk_day=day;f.walk_days=mini(1000000000,f.walk_days+1)
	if s.get("risks") is Array and s.risks.size()==7:
		s.risks[0]=maxf(0,s.risks[0]-.12);s.risks[4]=maxf(0,s.risks[4]-.10)
	if s.has("skills"):s.skills["运动"]=minf(100,s.skills["运动"]+.05)
	return true
