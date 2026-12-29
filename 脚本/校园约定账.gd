extends RefCounted
## 一个实际高中手册约定：状态、物件、截止时间和任务原编号一起保存。
## 不创造NPC、不结算钱、不模拟交付。由真实现场或世界时钟调用。
const FIELD:="campus_promise"
const REFUSED:="campus_promise_refused"
const SCHOOL:="星河高级中学"
const LIMIT:=1440000000
const ACCEPTED:="约定中"
const HONORED:="守约"
const MISSED:="失约"
static func at(day:int,hour:float)->int:return day*1440+floori(hour*60.0+0.0001)
static func task_id(s:Dictionary)->String:return "高中手册:%d:%d"%[s.seed,s.born]
static func owner(s:Dictionary)->String:return "life:%d:%d"%[s.seed,s.born]
static func data(s:Dictionary)->Dictionary:return s.get(FIELD,{})
static func _time(v:Variant)->bool:return v is int and v>=0 and v<=LIMIT
static func _text(v:Variant,n:int)->bool:return v is String and not v.is_empty() and v.length()<=n
static func valid(s:Dictionary)->bool:
	if s.has(REFUSED) and not s[REFUSED] is bool:return false
	if not s.has(FIELD):return true
	var r:Variant=s[FIELD]
	if s.get(REFUSED,false) or not r is Dictionary:return false
	if not _text(r.get("id"),140) or not s.get("seed") is int or not s.get("born") is int or r.id!=task_id(s):return false
	if not _text(r.get("npc"),140) or not _text(r.get("name"),60) or not r.get("mate") is int:return false
	if not _time(r.get("created")) or not _time(r.get("due")) or r.due<r.created:return false
	for k in ["rescheduled","memory_done","apologized"]:
		if not r.get(k) is bool:return false
	if not r.get("rescheduled"):
		if r.due!=int(r.created/1440)*1440+17*60:return false
	elif r.due%1440!=7*60+55 or int(r.due/1440)<=int(r.created/1440) or r.due-r.created>90*1440:return false
	if not r.get("state") in [ACCEPTED,HONORED,MISSED] or r.get("item") not in ["登记处","手中","已归还"]:return false
	if r.state==ACCEPTED:
		return r.get("result_at")==-1 and r.item!="已归还" and not r.memory_done and not r.apologized
	if not _time(r.get("result_at")) or r.result_at<r.created:return false
	if r.state==HONORED:return r.result_at<=r.due and r.item=="已归还" and not r.apologized
	return r.result_at==r.due+1 and (not r.apologized or r.item=="已归还")
static func accept(s:Dictionary,profile:Dictionary,info:Dictionary,now:int)->bool:
	if s.has(FIELD) or s.get(REFUSED,false) or not _time(now) or not _text(profile.get("id"),140) or not _text(profile.get("name"),60) or not info.get("k") is int:return false
	var due:=int(now/1440)*1440+17*60
	if now>=due:return false
	s[FIELD]={"id":task_id(s),"npc":profile.id,"name":profile.name,"mate":info.k,"created":now,"due":due,"state":ACCEPTED,"item":"登记处","rescheduled":false,"result_at":-1,"memory_done":false,"apologized":false}
	return true
static func decline(s:Dictionary)->bool:
	if s.has(FIELD) or s.get(REFUSED,false):return false
	s[REFUSED]=true
	return true
static func expire(s:Dictionary,now:int)->bool:
	var r:=data(s)
	if r.is_empty() or r.state!=ACCEPTED or not _time(now) or now<=r.due:return false
	r.state=MISSED;r.result_at=r.due+1
	return true
static func reschedule(s:Dictionary,now:int,next_school_day:int)->bool:
	var r:=data(s)
	if r.is_empty() or r.state!=ACCEPTED or r.rescheduled or now<r.created or now>r.due:return false
	var due:=next_school_day*1440+7*60+55
	if not _time(due) or due<=r.due or next_school_day<=int(now/1440) or due-r.created>90*1440:return false
	r.due=due;r.rescheduled=true;return true
static func pickup(s:Dictionary)->bool:
	var r:=data(s)
	if r.is_empty() or r.item!="登记处" or r.state not in [ACCEPTED,MISSED]:return false
	r.item="手中";return true
static func put_back(s:Dictionary)->bool:
	var r:=data(s)
	if r.is_empty() or r.item!="手中":return false
	r.item="登记处";return true
static func hand_over(s:Dictionary,npc:String,now:int)->bool:
	var r:=data(s)
	if r.is_empty() or r.npc!=npc or r.item!="手中" or now<r.created or not _time(now):return false
	expire(s,now)
	if r.state==ACCEPTED:r.state=HONORED;r.result_at=now
	elif r.state!=MISSED:return false
	r.item="已归还";return true
static func apologize(s:Dictionary,npc:String)->bool:
	var r:=data(s)
	if r.is_empty() or r.npc!=npc or r.state!=MISSED or r.item!="已归还" or r.apologized:return false
	r.apologized=true;return true
static func event(r:Dictionary)->String:return "帮助" if r.state==HONORED else "失约"
static func detail(r:Dictionary)->String:
	return SCHOOL+" · 按"+("改约后" if r.rescheduled else "原定")+"期限归还实训手册" if r.state==HONORED else SCHOOL+" · 接下实训手册约定却未按期归还"
static func deadline(r:Dictionary)->String:
	if r.is_empty():return ""
	var d:=Time.get_date_dict_from_unix_time(int(r.due/1440)*86400)
	return "%d月%d日 %02d:%02d"%[d.month,d.day,int(r.due%1440/60),r.due%60]
## 守约与失约终态互斥；允许存档在记忆尚未补写时恢复，已写错的终态拒绝读取。
static func cross_valid(raw:Dictionary)->bool:
	var s:Dictionary=raw.get("story",{})
	var r:=data(s)
	if r.is_empty():return true
	var profile:Dictionary=raw.get("npc_lives",{}).get("people",{}).get(r.npc,{})
	if profile.is_empty() or profile.get("id","")!=r.npc:return false
	var impression:Dictionary=profile.get("players",{}).get(owner(s),{})
	if impression.is_empty() or "同学" not in impression.get("roles",[]):return false
	var archived:Dictionary=impression.get("outcomes",{}).get(r.id,{})
	if r.state==ACCEPTED:return archived.is_empty()
	if archived.is_empty():return not r.memory_done
	return archived.get("task","")==r.id and archived.get("event","")==event(r) and archived.get("detail","")==detail(r) and archived.get("day",-1)==int(r.result_at/1440)
