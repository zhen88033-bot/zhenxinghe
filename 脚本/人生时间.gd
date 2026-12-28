extends RefCounted
## 时间推进是用户主动选的体验设置，而不是给开放世界加一套任务锁。
## 老存档仍可使用以前的成长节奏，选模式后才写入新状态。
const FREE:="自由生活"
const DAILY:="日程"
const PROGRESS:="人生推进"
const MODES:=[FREE,DAILY,PROGRESS]

static func mode(s:Dictionary)->String:
	return String(s.get("time_flow",{}).get("mode",PROGRESS))
static func explicit(s:Dictionary)->bool:return s.has("time_flow")
static func valid(v:Variant)->bool:
	return v is Dictionary and v.get("mode") in MODES and v.get("span") is int and v.span in [7,30] and v.get("last_schedule") is int and v.last_schedule>=-1000001 and v.last_schedule<=1000000

static func choose(s:Dictionary,value:String,span:=7)->bool:
	if value not in MODES or span not in [7,30]:return false
	var previous:Dictionary=s.get("time_flow",{})
	s.time_flow={"mode":value,"span":span,"last_schedule":int(previous.get("last_schedule",-1000001))}
	return true

static func month_days(day:int)->int:
	var d:=Time.get_date_dict_from_unix_time(day*86400)
	var y:int=d.year;var m:int=d.month+1
	if m>12:y+=1;m=1
	var following_m:=m+1;var following_y:=y
	if following_m>12:following_m=1;following_y+=1
	var start:=int(Time.get_unix_time_from_datetime_dict({"year":y,"month":m,"day":1})/86400)
	var end:=int(Time.get_unix_time_from_datetime_dict({"year":following_y,"month":following_m,"day":1})/86400)
	return maxi(1,start+mini(int(d.day),end-start)-1-day)

static func gap(s:Dictionary,day:int,legacy:int)->int:
	if not explicit(s):return legacy
	return (month_days(day) if s.time_flow.span==30 else 7) if mode(s)==PROGRESS else 1

## 当日已实际参与课堂/实训，不再让模拟日程把同一天算一遍。职业模拟工资单另有真实录用与去重保护。
static func simulate_first(s:Dictionary,day:int,exam:bool)->bool:
	if not explicit(s) or mode(s)==FREE or exam or not String(s.get("pending","")).is_empty() or not String(s.get("injury","")).is_empty():return false
	if mode(s)==DAILY and day<=int(s.time_flow.last_schedule):return false
	if int(s.get("class_today",0))>0:return false
	# 一天里实际交付过岗位任务的记录由 Career.simulated 的 c.last 拒绝再次领薪。
	return true
static func free_sleep_available(hour:float)->bool:return hour<6.0 or hour>=18.0

static func record_schedule(s:Dictionary,day:int)->void:
	if explicit(s) and mode(s)==DAILY:s.time_flow.last_schedule=maxi(int(s.time_flow.last_schedule),day)

static func title(s:Dictionary,day:int,legacy:int)->String:
	match mode(s):
		FREE:return "今晚休息 · 自由生活"
		DAILY:return "执行今天日程 · 下个早晨"
		_:return "人生推进 · %s"%("原节奏约%d天"%legacy if not explicit(s) else "一个月（%d天）"%gap(s,day,legacy) if s.time_flow.span==30 else "一周")
