extends RefCounted
## 只有实体校园工序完成才更新；不替高考计分，不代发兼职工资。
## 通过运行时 load 访问人生档案，允许原档案 valid 引用本独立验证器而无循环 preload。
const FIRST := ["物理","历史"]
const SECOND := ["化学","生物","政治","地理"]
const MAJORS := ["机械工程","计算机","工商管理"]
const CERTS := ["校内英语水平证","校内计算机实训证"]
const PATHS := ["大学","大专","高三复读"]
const MAX := 1000000
static func fresh()->Dictionary:
	return {"v":1,"electives":[],"elective_day":-1,"mock_day":-1,"mock_score":0,"mock_count":0,"dorm":false,"dorm_day":-1,"dorm_count":0,"wish":"","major":"","major_day":-1,"projects":{},"project_day":-1,"certs":[],"cert_day":-1,"cert_score":0,"grad_day":-1,"grad_score":0,"grad_count":0,"placement":{},"intern_count":0,"part_count":0,"mate_key":"","date_day":-1,"dates":0,"confess_day":-1}
static func data(s:Dictionary,keep:=true)->Dictionary:
	return s.get_or_add("study_path",fresh()) if keep else s.get("study_path",{})
static func _int(v:Variant,low:=0,high:=MAX)->bool:return v is int and v>=low and v<=high
static func electives_ok(a:Variant)->bool:
	if not a is Array or a.size()!=3:return false
	var n:=0
	for item in a:
		if item not in FIRST and item not in SECOND:return false
		if a.count(item)!=1:return false
		if item in FIRST:n+=1
	return n==1
static func valid(v:Variant)->bool:
	if not v is Dictionary:return false
	if v.is_empty():return true
	for k in fresh():if not v.has(k):return false
	if v.v!=1 or not v.electives is Array or (not v.electives.is_empty() and not electives_ok(v.electives)):return false
	if not v.dorm is bool or v.wish not in [""]+PATHS or v.major not in [""]+MAJORS:return false
	for k in ["elective_day","mock_day","dorm_day","major_day","project_day","cert_day","grad_day","date_day","confess_day"]:
		if not _int(v[k],-1):return false
	for k in ["mock_count","dorm_count","grad_count","intern_count","part_count","dates"]:if not _int(v[k]):return false
	if not _int(v.mock_score,0,750) or not _int(v.cert_score,0,100) or not _int(v.grad_score,0,100):return false
	if not v.projects is Dictionary or v.projects.size()>3:return false
	for k in v.projects:
		if k not in MAJORS or not _int(v.projects[k]):return false
	if not v.certs is Array or v.certs.size()>2:return false
	for c in v.certs:if c not in CERTS or v.certs.count(c)!=1:return false
	if not v.mate_key is String or v.mate_key.length()>120 or not v.placement is Dictionary:return false
	if not v.placement.is_empty():
		var p:Dictionary=v.placement
		if p.get("kind") not in ["兼职","实习"] or not p.get("site") is String or not p.get("job") is String or p.site.is_empty() or p.site.length()>100 or p.job.length()>100:return false
		if not _int(p.get("baseline")) or not _int(p.get("day")):return false
	return true
static func high(s:Dictionary,day:int)->bool:return not s.is_empty() and load("res://脚本/人生档案.gd").stage(s,day) in ["高中","高三复读"]
static func university(s:Dictionary,day:int)->bool:return not s.is_empty() and load("res://脚本/人生档案.gd").stage(s,day) in ["大学","大专","研究生"]
static func select_electives(s:Dictionary,day:int,a:Array)->bool:
	if not high(s,day) or not electives_ok(a):return false
	var d:=data(s)
	if d.elective_day>=day or (load("res://脚本/人生档案.gd").grade(s,day)=="高三" and not d.electives.is_empty()):return false
	d.electives=a.duplicate();d.elective_day=day
	load("res://脚本/人生档案.gd").remember(s,day,"在高中生涯站确认选科："+"、".join(a))
	return true
static func elective_course(s:Dictionary,sub:String,n:int)->String:
	var chosen:Array=data(s,false).get("electives",[])
	var list:Array=chosen.filter(func(k):return k in ["物理","化学","生物"] if sub=="理科" else k in ["历史","政治","地理"])
	if list.is_empty() or sub not in ["理科","文科"]:return ""
	return String(list[posmod(n,list.size())]).replace("政治","道德与法治")
static func wish(s:Dictionary,day:int,code:String)->bool:
	if not high(s,day) or code not in PATHS:return false
	data(s).wish=code
	return true
static func can_admit(s:Dictionary,day:int,code:String)->bool:
	if not high(s,day) or s.pending!="高考" or not s.get("zk_seen",true):return false
	for row in load("res://脚本/人生档案.gd").choices(s,day):
		if row[1]==code:return bool(row[2])
	return false
static func dorm_checkin(s:Dictionary,day:int)->bool:
	if not high(s,day):return false
	var d:=data(s)
	if d.dorm:return false
	d.dorm=true;load("res://脚本/人生档案.gd").remember(s,day,"在校内生涯站领取宿舍床位")
	return true
static func rest(s:Dictionary,day:int)->bool:
	if not high(s,day):return false
	var d:=data(s)
	if not d.dorm or d.dorm_day>=day:return false
	d.dorm_day=day;d.dorm_count=mini(MAX,d.dorm_count+1)
	return true
static func major(s:Dictionary,day:int,name_:String)->bool:
	if not university(s,day) or name_ not in MAJORS:return false
	var d:=data(s)
	if d.major_day>=day or not d.projects.is_empty():return false
	d.major=name_;d.major_day=day;load("res://脚本/人生档案.gd").remember(s,day,"选定大学专业："+name_)
	return true
## 各专业实物验证用相应游戏检查，而不是共用一个“选择正确按钮”。
static func project_check(name_:String,picked:int,target:int)->bool:
	if picked<0 or picked>=3 or target<0 or target>=3:return false
	match name_:
		"机械工程":
			var diameters:=[20,24,28]
			return diameters[picked]==diameters[target]
		"计算机":
			for pair in [Vector2i(2,3),Vector2i(4,2),Vector2i(6,3)]:
				var values:=[pair.x+pair.y,pair.x-pair.y,pair.x*pair.y]
				if values[picked]!=values[target]:return false
			return true
		"工商管理":
			var ledger:=[Vector2i(80,80),Vector2i(80,60),Vector2i(60,60)]
			return ledger[picked].x!=ledger[picked].y
	return false
static func project(s:Dictionary,day:int,name_:String)->bool:
	if not university(s,day) or name_ not in MAJORS:return false
	var d:=data(s)
	if d.major!=name_ or d.project_day>=day:return false
	d.project_day=day;d.projects[name_]=mini(MAX,int(d.projects.get(name_,0))+1)
	var key:String={"机械工程":"手艺","计算机":"数学","工商管理":"社交"}[name_]
	s.skills[key]=minf(100.0,float(s.skills[key])+.55)
	s.class_today+=1
	if d.projects[name_]==1:load("res://脚本/人生档案.gd").remember(s,day,"亲手完成"+name_+"专业项目验收")
	return true
static func exam(s:Dictionary,day:int,kind:String,right:int,total:int)->bool:
	if total<1 or total>12 or right<0 or right>total:return false
	var d:=data(s)
	if kind=="模考" and high(s,day) and day>d.mock_day:
		d.mock_day=day;d.mock_score=roundi(750.0*right/total);d.mock_count=mini(MAX,d.mock_count+1)
		load("res://脚本/人生档案.gd").remember(s,day,"完成模拟卷 %d/750（游戏训练卷）"%d.mock_score)
		s.class_today+=1
		return true
	if not university(s,day):return false
	if kind in CERTS and day>d.cert_day:
		d.cert_day=day;d.cert_score=roundi(100.0*right/total)
		if d.cert_score>=70 and kind not in d.certs:
			d.certs.append(kind);load("res://脚本/人生档案.gd").remember(s,day,"实际通过"+kind+"（游戏内校级）")
		s.class_today+=1
		return true
	if kind=="考研模拟" and day>d.grad_day:
		d.grad_day=day;d.grad_score=roundi(100.0*right/total);d.grad_count=mini(MAX,d.grad_count+1)
		load("res://脚本/人生档案.gd").remember(s,day,"完成考研模拟题 %d 分"%d.grad_score)
		s.class_today+=1
		return true
	return false
static func grad_ready(s:Dictionary)->bool:
	var d:=data(s,false)
	return d.get("grad_count",0)>0 and d.get("grad_score",0)>=60
static func placement(s:Dictionary,day:int,kind:String,site:String,job:String)->bool:
	if not university(s,day) or load("res://脚本/人生档案.gd").age(s,day)<18 or kind not in ["兼职","实习"] or site.is_empty() or site.length()>100 or job.length()>100:return false
	var d:=data(s)
	if not d.placement.is_empty() or (kind=="实习" and (d.major.is_empty() or d.projects.get(d.major,0)<1)):return false
	var actual:Dictionary=s.get("career",{}).get("jobs",{}).get(site,{})
	d.placement={"kind":kind,"site":site,"job":job,"baseline":int(actual.get("pieces",0)),"day":day}
	return true
static func verify_placement(s:Dictionary,day:int)->bool:
	if not university(s,day):return false
	var d:=data(s)
	if d.placement.is_empty():return false
	var p:Dictionary=d.placement
	var actual:Dictionary=s.get("career",{}).get("jobs",{}).get(p.site,{})
	if actual.get("job","")!=p.job or int(actual.get("pieces",0))-p.baseline<(2 if p.kind=="实习" else 1):return false
	var key:="intern_count" if p.kind=="实习" else "part_count"
	d[key]=mini(MAX,d[key]+1)
	load("res://脚本/人生档案.gd").remember(s,day,"回校提交"+p.site+"实际"+p.kind+"记录；工资仍由单位发放")
	d.placement={}
	return true
static func together(s:Dictionary,day:int,key:String)->bool:
	if not university(s,day) or load("res://脚本/人生档案.gd").age(s,day)<18 or key.is_empty() or key.length()>120:return false
	var d:=data(s)
	if d.date_day>=day or (not d.mate_key.is_empty() and d.mate_key!=key):return false
	d.mate_key=key;d.date_day=day;d.dates=mini(MAX,d.dates+1)
	return true
