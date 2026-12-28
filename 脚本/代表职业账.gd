extends RefCounted
## 五个代表职业共用仅证据与持久化，不共用玩法。只有各实体场景确认实际行为后才能 mark。
## 不造货、不发工资、不赋予资产。资产/经营资格的真实核验交给对应的实体场景。
const LIMIT:=1000000
const TRACKS:={
	"农民":{"ranks":["农场帮工","种植熟手","承包经营者","农场经营人"],"days":[0,3,5,10],
		"needs":[{},{"播种":3,"养护":3,"收割":2},{"售出":2,"租地":1},{"经营复核":3,"售出":5}]},
	"工人":{"ranks":["一线工人","技师","班长","厂长"],"days":[0,3,5,10],
		"needs":[{},{"加工":5,"合格质检":3,"设备调整":1},{"班组协作":3,"批次复核":2},{"生产计划":3,"批次复核":6}]},
	"司机":{"ranks":["货运司机","独立车主","物流公司经营者"],"days":[0,3,7],
		"needs":[{},{"装车":3,"真实送达":3,"购车":1},{"经营委托":2,"团队交付":3}]},
	"店员":{"ranks":["普通店员","店长","自营店主","连锁经营者"],"days":[0,3,5,10],
		"needs":[{},{"理货":3,"收银":3,"接待":3,"值班复核":1},{"开店":1,"值班复核":3},{"多店运营":2,"开店":2}]},
	"教师":{"ranks":["教学助理","骨干教师","主任","校长"],"days":[0,3,5,10],
		"needs":[{},{"备课":3,"授课":3,"批改":3},{"班级管理":3,"教研":2},{"教务验收":3,"教研":4}]}
}
const LIFETIME:=["购车","开店","租地"]
static func fresh()->Dictionary:return {"rank":0,"days":0,"last":-1,"promoted":-1,"counts":{},"today":[],"assets":[]}
static func row(life,role:String,keep:=false)->Dictionary:
	if role not in TRACKS:return {}
	var b:Dictionary=life.data.get_or_add("career_development",{}) if keep else life.data.get("career_development",{})
	return b.get_or_add(role,fresh()) if keep else b.get(role,fresh())
static func events(role:String)->Array:
	var result:Array=[]
	if role not in TRACKS:return result
	for spec in TRACKS[role].needs:
		for k in spec:
			if k not in result:result.append(k)
	return result
static func _adult(life,day:int)->bool:
	var s:Dictionary=life.data.get("story",{})
	return s.is_empty() or (s.get("alive",false) and float(day-int(s.born))/365.25>=18.0)
static func mark(life,role:String,event:String,day:int,token:String)->bool:
	if role not in TRACKS or event not in events(role) or day<0 or day>LIMIT or token.is_empty() or token.length()>100 or not _adult(life,day):return false
	var r:=row(life,role,true)
	var key:=event+"|"+token
	if day<r.last or r.counts.get(event,0)>=LIMIT:return false
	if event in LIFETIME and (key in r.assets or r.assets.size()>=64):return false
	if day>r.last:
		r.last=day;r.today.clear();r.days=mini(LIMIT,r.days+1)
	if key in r.today or r.today.size()>=128:return false
	r.today.append(key)
	if event in LIFETIME:r.assets.append(key)
	r.counts[event]=int(r.counts.get(event,0))+1
	return true
static func _requirements(role:String,r:Dictionary,rank:int)->bool:
	if role not in TRACKS or rank<0 or rank>=TRACKS[role].ranks.size():return false
	if int(r.get("days",0))<int(TRACKS[role].days[rank]):return false
	for i in range(1,rank+1):
		for k in TRACKS[role].needs[i]:
			if int(r.counts.get(k,0))<int(TRACKS[role].needs[i][k]):return false
	return true
static func eligible(life,role:String)->bool:
	if role not in TRACKS:return false
	var r:=row(life,role)
	return _requirements(role,r,int(r.rank)+1)
## 只有实体主管/实际业务交接调用并确认对应真实经营条件（本人在场、实际资产仍有效等）才晋升。
static func advance(life,role:String,day:int,physical_confirmation:bool)->bool:
	if not physical_confirmation or not _adult(life,day) or not eligible(life,role):return false
	var r:=row(life,role,true)
	if day<r.last or day<=r.promoted or day>LIMIT:return false
	r.rank+=1;r.promoted=day
	var s:Dictionary=life.data.get("story",{})
	if not s.is_empty():load("res://脚本/人生档案.gd").remember(s,day,"在真实单位确认职业发展："+role+" · "+rank_name(life,role))
	return true
static func rank_name(life,role:String)->String:
	if role not in TRACKS:return ""
	return TRACKS[role].ranks[int(row(life,role).rank)]
static func status(life,role:String)->String:
	if role not in TRACKS:return ""
	var r:=row(life,role);var rank:int=r.rank+1
	var title:=("尚未开始 · 起步："+rank_name(life,role)) if r.days==0 else rank_name(life,role)+" · 实际活动%d天"%r.days
	if rank>=TRACKS[role].ranks.size():return title+" · 已达最高阶段"
	var needs:Array=[]
	for spec in TRACKS[role].needs.slice(1,rank+1):
		for k in spec:
			var have:int=r.counts.get(k,0)
			if have<int(spec[k]):needs.append("%s%d/%d"%[k,have,spec[k]])
	if r.days<int(TRACKS[role].days[rank]):needs.append("活动天数%d/%d"%[r.days,TRACKS[role].days[rank]])
	return title+" · 下一步："+("、".join(needs) if not needs.is_empty() else "到真实经营/工作地点申请确认")
static func _n(v:Variant,low:int=0,high:int=LIMIT)->bool:return v is int and v>=low and v<=high
static func valid(b:Variant)->bool:
	if not b is Dictionary or b.size()>TRACKS.size():return false
	for role in b:
		if role not in TRACKS or not b[role] is Dictionary:return false
		var r:Dictionary=b[role]
		for k in fresh():if not r.has(k):return false
		if not _n(r.rank,0,TRACKS[role].ranks.size()-1) or not _n(r.days) or not _n(r.last,-1) or not _n(r.promoted,-1):return false
		if not r.counts is Dictionary or r.counts.size()>events(role).size():return false
		var total:=0
		for k in r.counts:
			if k not in events(role) or not _n(r.counts[k],1):return false
			total+=r.counts[k]
		if r.days>total or (r.days==0)!=(r.last==-1) or (r.rank==0)!=(r.promoted==-1):return false
		for spec in [["today",128],["assets",64]]:
			var a:Variant=r[spec[0]]
			if not a is Array or a.size()>spec[1]:return false
			for key in a:
				if not key is String or key.length()>128 or a.count(key)!=1:return false
				var event:=String(key).split("|",true,1)[0]
				if event not in events(role) or not r.counts.has(event) or (spec[0]=="assets" and event not in LIFETIME):return false
		for event in LIFETIME:
			var registered:int=r.assets.filter(func(key):return String(key).begins_with(event+"|")).size()
			if registered!=int(r.counts.get(event,0)):return false
		if not _requirements(role,r,r.rank):return false
	return true
