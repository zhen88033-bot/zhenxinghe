extends RefCounted
## 人生里的真实职业账。单位的行业账仍负责实际工钱；这里只记录真实工作与明确的快进模拟，绝不重复发钱。
const LEVELS := {"无":0,"小学":1,"初中":2,"中专":3,"高中":3,"大专":4,"本科":5,"硕士":6}
const PROFESSIONAL := {"程序员":4,"机房技术员":4,"通信维护员":3,"审计助理":4,"律所助理":4,"测绘助理":3}
const LIMIT := 1000000000
static func fresh() -> Dictionary:
	return {"v":1,"unit":"","days":0,"last":-1,"sim_days":0,"sim_last":-1,"sim_earned":0,"jobs":{}}
static func _story(life) -> Dictionary:
	return life.data.get("story",{})
static func data(s:Dictionary,keep:=true)->Dictionary:
	if keep:return s.get_or_add("career",fresh())
	return s.get("career",{})
static func _age(s:Dictionary,day:int)->float:
	return float(day-int(s.get("born",day)))/365.25
static func _bound(n:Variant,low:=0,high:=LIMIT)->bool:
	return n is int and n>=low and n<=high
static func valid(v:Variant)->bool:
	if not v is Dictionary:return false
	if v.is_empty():return true
	for k in fresh():if not v.has(k):return false
	if v.v!=1 or not v.unit is String or v.unit.length()>100 or not v.jobs is Dictionary or v.jobs.size()>120:return false
	for k in ["days","sim_days","sim_earned"]:if not _bound(v[k]):return false
	for k in ["last","sim_last"]:if not _bound(v[k],-1):return false
	if not v.unit.is_empty() and not v.jobs.has(v.unit):return false
	for site in v.jobs:
		if not site is String or site.length()>100 or not v.jobs[site] is Dictionary:return false
		var j:Dictionary=v.jobs[site]
		if not j.get("job") is String or j.job.length()>100:return false
		for k in ["first","last","days","pieces","earned","received","sim_days"]:
			if not _bound(j.get(k),-1 if k in ["first","last"] else 0):return false
		if j.last<j.first:return false
	return true
static func qualification(s:Dictionary,title:String)->String:
	if s.is_empty() or not PROFESSIONAL.has(title):return ""
	var level:int=LEVELS.get(s.get("edu","无"),0)
	var needed:int=PROFESSIONAL[title]
	# 技能很强但没有对应学历的人也能以实际试工证明自己。
	var skills:Dictionary=s.get("skills",{})
	if level>=needed or (float(skills.get("手艺",0))>=80 and float(skills.get("数学",0))>=65):return ""
	# 游戏内校级实训证本身不等于学历；计算机专业实际项目与证书一起可作为试工资格。
	var study:Dictionary=s.get("study_path",{})
	if title in ["程序员","机房技术员","通信维护员"] and study.get("major","")=="计算机" and "校内计算机实训证" in study.get("certs",[]) and int(study.get("projects",{}).get("计算机",0))>=2 and float(skills.get("数学",0))>=55:return ""
	return "%s需要%s或较强专业实操能力；可先从其他实体岗位做起"%[title,"大专及以上" if needed==4 else "高中/中专及以上"]
static func _job(c:Dictionary,site:String,title:String,day:int)->Dictionary:
	return c.jobs.get_or_add(site,{"job":title,"first":day,"last":day,"days":0,"pieces":0,"earned":0,"received":0,"sim_days":0})
static func _remember(s:Dictionary,day:int,words:String)->void:
	if not s.get("memories") is Array:return
	s.memories.append([day,words])
	if s.memories.size()>120:s.memories.remove_at(1)
## 由现有真实工作实物交付事件调用；学生兼职与退休返聘不抢走人生学段。
static func task(life,site:String,title:String,day:int,pay:int,base:int,full:int)->void:
	var s:=_story(life)
	if s.is_empty() or not s.get("alive",false) or _age(s,day)<18 or pay<0:return
	var c:=data(s)
	if not c.jobs.has(site) and c.jobs.size()>=120:return
	var j:=_job(c,site,title,day)
	var first:bool=j.pieces==0
	j.job=title
	if first or day>j.last:j.days=mini(LIMIT,j.days+1)
	j.last=maxi(j.last,day)
	if day>c.last:c.days=mini(LIMIT,c.days+1);c.last=day
	j.pieces=mini(LIMIT,j.pieces+1);j.earned=mini(LIMIT,j.earned+pay)
	if s.has("skills"):s.skills["手艺"]=minf(100.0,float(s.skills.get("手艺",0.0))+.035)
	if s.track in ["待业","工作"]:
		if c.unit!=site or s.job!=title:
			c.unit=site
			s.track="工作";s.track_start=day;s.job=title
			_remember(s,day,"在%s完成实际试工，开始当%s"%[site,title])
		s.income=clampi(base+maxi(1,pay)*maxi(1,full),1,1000000)
	elif first:_remember(s,day,"在%s实际做了一次%s兼职"%[site,title])
## 现金由原岗位结算，不在这里再次发钱。基础工资也计入实际领薪。
static func paid(life,site:String,day:int,amount:int)->void:
	var s:=_story(life)
	if s.is_empty() or amount<=0:return
	var c:=data(s,false)
	if c.is_empty() or not c.jobs.has(site):return
	c.jobs[site].received=mini(LIMIT,c.jobs[site].received+amount)
## 只在玩家明确快进且已亲身做过工作、仍被单位录用时模拟上班。亲历日无自动工资。
static func simulated(life,day:int,lived:bool,stage:String)->int:
	var s:=_story(life)
	if s.is_empty() or lived or stage!="工作" or not s.get("alive",false):return 0
	var c:=data(s,false)
	if c.is_empty() or c.unit.is_empty() or day<=maxi(c.last,c.sim_last):return 0
	if Time.get_date_dict_from_unix_time(day*86400).weekday in [0,6] or not s.get("injury","").is_empty():return 0
	var row:Dictionary=life.data.get("trade",{}).get("work",{}).get(c.unit,{})
	if not row.get("on",false):return 0
	var j:Dictionary=c.jobs[c.unit]
	if j.pieces<=0:return 0
	var n:=maxi(0,int(s.income*.3)) # 延续游戏的压缩日薪比例；不新增任何实物及工件数量。
	if n==0:return 0
	c.sim_last=day;c.sim_days=mini(LIMIT,c.sim_days+1);c.sim_earned=mini(LIMIT,c.sim_earned+n)
	j.sim_days=mini(LIMIT,j.sim_days+1)
	row.last=day
	if s.has("skills"):s.skills["手艺"]=minf(100.0,float(s.skills.get("手艺",0.0))+.01)
	return n
static func pension(s:Dictionary)->int:
	var c:=data(s,false)
	if c.is_empty() or c.unit.is_empty():return maxi(0,int(s.income*.55))
	var years:=float(c.days+c.sim_days)/250.0
	return maxi(0,int(s.income*(.20+.35*clampf(years/20.0,0.0,1.0))))
static func line(s:Dictionary)->String:
	var c:=data(s,false)
	if c.is_empty() or c.unit.is_empty():return ""
	return "%s · 实际工作%d天 / 快进%d天"%( [c.unit,c.days,c.sim_days])
