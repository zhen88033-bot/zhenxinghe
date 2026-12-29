extends RefCounted
## 只存重要、已明确身份的NPC。稳定身份由实际场景提供，不拿位置、Node的运行时id作为身份。
## 接入层必须把原有名字、年龄、家与岗位等事实传入；未知的住址/亲属不编造。
const VERSION:=1
const MAX_PROFILES:=800
const MAX_LINKS:=40
const MAX_PLAYERS:=6
const MAX_MEMORIES:=32
# 关键任务终态不滚动删除；达到保护上限时不再接受新关键结算，避免旧编号复活。
const MAX_OUTCOMES:=512
const MAX_BALANCE:=1000000000
const TRAITS:=["外向","随和","谨慎","勤勉","敏感"]
const SKILLS:=["学习","手艺","沟通","体能","艺术"]
const HOBBIES:=["散步","种花","读书","音乐","运动","烹饪","摄影","棋类","手工","旅行","看电影","养宠物","绘画","篮球","漫画","口琴"]
const BACKGROUNDS:=["普通家庭","务农家庭","工薪家庭","个体经营家庭","多代同住家庭"]
const HOMETOWNS:=["枕川城区","星兜沟","枕川近郊","朔原其他县城","朔原乡村"]
const EDUCATION:=["学龄前","小学","初中","高中","中专","大专","本科","硕士","博士","未知"]
const HOUSE:=["家庭同住","租住","自有","宿舍","未知"]
const ROLES:=["父母","子女","伴侣","兄弟姐妹","朋友","同学","同事","邻居","教师","学生","同住家人"]
const PLAYER_ROLES:=["父母","子女","伴侣","兄弟姐妹","朋友","同学","同事","邻居","教师","学生","同住家人","雇员","雇主","祖父母","孙辈"]
const RECIPROCAL:={"父母":"子女","子女":"父母","伴侣":"伴侣","兄弟姐妹":"兄弟姐妹","朋友":"朋友","同学":"同学","同事":"同事","邻居":"邻居","教师":"学生","学生":"教师","同住家人":"同住家人"}
const PHASES:=["学龄前","在学","进修","就业","退休","求职","未确认","离世"]
const SOURCES:=["实际身份","人生模拟","未确认"]
const EVENTS:={"初次见面":[8,0,0],"聊天":[3,1,1],"帮助":[5,6,4],"合作":[5,4,3],"放纸鸢":[3,1,2],"礼物":[3,2,5],"失约":[1,-5,-4],"冲突":[2,-7,-6],"问候":[2,1,1],"家庭庆祝":[3,3,5]}
static func fresh()->Dictionary:
	return {"v":VERSION,"people":{}}
static func _number(v:Variant,lo:int,hi:int)->bool:
	return v is int and v>=lo and v<=hi
static func _text(v:Variant,limit:int,empty:=true)->bool:
	return v is String and v.length()<=limit and (empty or not v.is_empty())
static func _phase(age:int,job:String,alive:bool)->String:
	if not alive:return "离世"
	if age<6:return "学龄前"
	if job in ["退休","退休居民"]:return "退休"
	if job in ["学生","小学生","初中生","高中生","大学生","幼儿园学生"]:return "在学"
	if job=="未确认":return "在学" if age<18 else "未确认"
	if job=="无业":return "求职"
	return "就业" if age>=18 else "在学"
static func _goal(age:int,job:String,interests:Array)->String:
	if age<7:return "和家人一起认识世界"
	if age<18:return "完成学业，发展"+String(interests[0])
	if age>=65:return "保持健康，与亲友常见面"
	if job in ["学生","无业","未确认"]:return "改善生活，找到适合自己的方向"
	var personal:Dictionary={"种花":"把家里收拾成喜欢的样子","摄影":"攒一点钱，周末记录家乡","读书":"学更多东西，争取自己喜欢的工作","烹饪":"照顾家人，研究拿手菜","运动":"照顾身体，养成长期运动习惯","旅行":"存下旅费，去想去的地方","手工":"磨练自己的手艺，认真工作","音乐":"工作之余学喜欢的乐器","养宠物":"安顿好住处，照顾身边的小动物"}
	return personal.get(interests[0],"认真工作，逐步改善家庭生活")
static func _education(age:int,job:String,rng:RandomNumberGenerator)->String:
	if age<6:return "学龄前"
	if age<12:return "小学"
	if age<15:return "初中"
	if age<18:return "高中"
	if job in ["学生","大学生"]:return "大专" if age<21 else "本科"
	return ["初中","高中","中专","大专","本科"][rng.randi_range(0,4)]
static func _income(job:String,age:int,provided:Variant)->int:
	if provided is int:return clampi(provided,0,1000000)
	if age<18 or job in ["学生","无业","未确认","小学生","初中生","高中生","大学生","顾客","乘客","情侣","一家三口","街坊","幼儿园学生","家人","在家照顾你"]:return 0
	if job in ["退休","退休居民"]:return 25
	# 按本游戏压缩后的名义日收入；未确认职业不自动产生收入。
	if "医生" in job or "工程" in job or "教师" in job or "程序" in job:return 90
	return 50
static func create(id:String,meta:Dictionary,day:int)->Dictionary:
	var rng:=RandomNumberGenerator.new();rng.seed=hash(id)
	var age:=clampi(int(meta.get("age",rng.randi_range(18,62))),0,105)
	var born:=clampi(int(meta.get("born",day-ceili(age*365.2425)-rng.randi_range(0,363))),-1000000,day)
	var actual_age:=maxi(0,floori(float(day-born)/365.2425))
	var job:=String(meta.get("job","学生" if age>=6 and age<18 else "未确认")).left(80)
	var income:=_income(job,actual_age,meta.get("income"))
	var traits:Dictionary={};var skills:Dictionary={}
	for k in TRAITS:traits[k]=rng.randi_range(25,85)
	for k in SKILLS:skills[k]=rng.randi_range(20,75)
	var choices:=HOBBIES.duplicate();var interests:Array=[]
	for i in 2:
		var idx:=rng.randi_range(0,choices.size()-1);interests.append(choices.pop_at(idx))
	if meta.get("interest","") in HOBBIES:
		interests[0]=meta.interest
		if interests[1]==interests[0]:interests[1]=HOBBIES[(HOBBIES.find(interests[0])+1)%HOBBIES.size()]
	var education:=String(meta.get("education",_education(actual_age,job,rng)))
	if education not in EDUCATION:education="未知"
	var housing:=String(meta.get("housing","未知"));if housing not in HOUSE:housing="未知"
	var home:=String(meta.get("home","")).left(120)
	var properties:Array=[home] if housing=="自有" and not home.is_empty() else []
	var background:=String(meta.get("background",BACKGROUNDS[rng.randi_range(0,BACKGROUNDS.size()-1)])).left(80)
	var name:=String(meta.get("name","")).left(60)
	var confirmed:Array=[]
	for field in ["name","age","born","hometown","background","education","job","income","savings","housing","home"]:
		if meta.has(field) and field not in meta.get("inferred",[]):confirmed.append(field)
	var hometown:=String(meta.get("hometown",HOMETOWNS[posmod(hash([id,"籍贯"]),HOMETOWNS.size())])).left(80)
	return {"id":id,"name":name,"born":born,"hometown":hometown,"background":background,
		"traits":traits,"interests":interests,"skills":skills,"goal":_goal(actual_age,job,interests),"education":education,"job":job,
		"income":income,"savings":clampi(int(meta.get("savings",rng.randi_range(0,maxi(100,income*80)))),0,MAX_BALANCE),"housing":housing,"home":home,"properties":properties,
		"health":rng.randi_range(75,100),"mood":rng.randi_range(55,85),"habits":{"rise":rng.randi_range(5,8),"sleep":rng.randi_range(21,24),"exercise":rng.randi_range(1,5)},
		"sex":String(meta.get("sex","未知")) if meta.get("sex","未知") in ["男","女","未知"] else "未知","appearance_seed":int(meta.get("appearance_seed",hash(id))),"links":{},"players":{},"groups":[String(meta.group).left(120)] if meta.has("group") and not String(meta.group).is_empty() else [],"confirmed":confirmed,"last_day":day,"worked":0,"spent":0,"earned":0,"alive":bool(meta.get("alive",true)),"autonomy":bool(meta.get("autonomy",false)),"school_seen":day if meta.get("school_active",false) else -1000001,"study_until":-1000001,"phase":_phase(actual_age,job,bool(meta.get("alive",true))),"work_source":"未确认" if job=="未确认" else "实际身份"}
static func age_at(p:Dictionary,day:int)->int:return maxi(0,floori(float(day-int(p.born))/365.2425))
static func person(book:Dictionary,id:String,meta:Dictionary,day:int,keep:=true)->Dictionary:
	if not _text(id,140,false) or not _number(day,-1000000,1000000):return {}
	if book.people.has(id):
		var old:Dictionary=book.people[id]
		if keep:observe(old,meta,day)
		return old
	if not keep:return create(id,meta,day)
	if book.people.size()>=MAX_PROFILES:return {}
	if not _text(meta.get("name",""),60,false):return {}
	var p:=create(id,meta,day);book.people[id]=p;return p
static func observe(p:Dictionary,meta:Dictionary,day:int)->void:
	# 已有实体角色的明确改变可以覆盖职业/现住处，身份与性格不会因卸载重建。
	advance_person(p,day)
	if meta.get("sex","") in ["男","女"]:p.sex=meta.sex
	if meta.get("appearance_seed") is int:p.appearance_seed=meta.appearance_seed
	for k in ["job","hometown","background","home"]:
		if k in meta.get("inferred",[]) and k in p.confirmed:continue
		if meta.has(k) and _text(meta[k],120,false):
			p[k]=meta[k]
			if k not in p.confirmed and k not in meta.get("inferred",[]):p.confirmed.append(k)
	if meta.get("education") in EDUCATION:p.education=meta.education;if "education" not in p.confirmed:p.confirmed.append("education")
	if meta.get("housing") in HOUSE:
		p.housing=meta.housing
		if p.housing=="自有" and not p.home.is_empty() and p.home not in p.properties and p.properties.size()<6:p.properties.append(p.home)
		if "housing" not in p.confirmed:p.confirmed.append("housing")
	if meta.has("alive") and meta.alive is bool:p.alive=meta.alive
	if meta.get("autonomy",false):p.autonomy=true
	if meta.get("school_active",false):p.school_seen=maxi(p.school_seen,day)
	if _text(meta.get("job",""),80,false):
		p.work_source="未确认" if p.job=="未确认" else "实际身份"
		p.phase=_phase(age_at(p,day),p.job,p.alive)
	if not p.alive:p.phase="离世"
	if _text(meta.get("group",""),120,false) and meta.group not in p.groups and p.groups.size()<12:p.groups.append(meta.group)
	if meta.has("income") and _number(meta.income,0,1000000):
		p.income=meta.income
		if "income" not in p.confirmed:p.confirmed.append("income")
	elif meta.has("job") and "income" not in p.confirmed:p.income=_income(p.job,age_at(p,day),null)

static func _score(v:int)->int:return clampi(v,0,100)
## 曾经的同学、子女即使玩家不再盯着，也会按自身能力作出模拟人生选择。
## 当前正在实体学校观察到的学生保留原学籍；未绑定实体岗位的职业明确区分于已知真实职位。
static func _career_tick(p:Dictionary,day:int)->void:
	if not p.alive:p.phase="离世";return
	var age:=age_at(p,day)
	if not p.autonomy:
		p.phase=_phase(age,p.job,p.alive)
		return
	if age<6:p.phase="学龄前";return
	if age<18:
		p.phase="在学"
		if "education" not in p.confirmed:p.education="小学" if age<12 else "初中" if age<15 else "高中"
		return
	var student:bool=p.job in ["学生","大学生","小学生","初中生","高中生","幼儿园学生"]
	if day-p.school_seen<=30 and p.work_source=="实际身份" and student:return
	if age>=60 and p.work_source!="实际身份":
		p.job="退休";p.phase="退休";p.work_source="人生模拟";p.income=25
		return
	if p.work_source=="实际身份" and not student and p.job not in ["未确认","无业"]:return
	if p.phase=="进修" and day<p.study_until:return
	if p.phase=="就业" and p.work_source=="人生模拟":return
	if (p.phase=="进修" and day>=p.study_until) or (p.job=="大学生" and age>=22):p.education="本科"
	elif age<22 and (p.job=="大学生" or int(p.skills["学习"])+(7 if "读书" in p.interests else 0)>=62):
		p.phase="进修";p.job="学生";p.income=0;p.work_source="人生模拟";p.study_until=int(p.born)+ceili(22*365.2425);p.goal="完成进修，找到喜欢的专业方向";p.education="高中"
		return
	var best:="手艺"
	for skill in SKILLS:
		if p.skills[skill]>p.skills[best]:best=skill
	p.job={"学习":"技术助理","手艺":"工艺学徒","沟通":"服务助理","体能":"场务助理","艺术":"设计学徒"}[best]
	p.phase="就业";p.work_source="人生模拟";p.income=55+int(p.skills[best])/5;p.goal="提升"+best+"能力，积攒自己的生活费用"

static func _daily(p:Dictionary,day:int)->void:
	_career_tick(p,day)
	var age:=age_at(p,day)
	var week:=posmod(day+3,7)
	var rng:=RandomNumberGenerator.new();rng.seed=hash([p.id,day])
	var pay:int=p.income if age>=18 and p.job not in ["退休","退休居民"] and week<5 else p.income if p.job in ["退休","退休居民"] else 0
	if p.has("actual_employment") and p.job not in ["退休","退休居民"]:pay=0 # 企业实际工资由已完成真实工序结算，禁止额外名义薪水
	# 名义收入仅为 NPC 模拟人生账，不触碰玩家工资/库存/店铺营业额。
	var expense:=4+(6 if p.housing=="租住" else 1)+rng.randi_range(0,3)
	if p.health<45:expense+=3
	var paid:=mini(p.savings+pay,expense)
	p.savings=clampi(p.savings+pay-paid,0,MAX_BALANCE)
	p.earned=mini(MAX_BALANCE,p.earned+pay);p.spent=mini(MAX_BALANCE,p.spent+paid)
	if pay>0 and p.job not in ["退休","退休居民"]:p.worked=mini(MAX_BALANCE,p.worked+1)
	var sleep_hours:=24-int(p.habits.sleep)+int(p.habits.rise)
	var exercise:=rng.randi_range(1,7)<=int(p.habits.exercise)
	p.health=_score(p.health+(1 if sleep_hours>=7 else -1)+(1 if exercise else 0)-(1 if age>=65 and rng.randf()<.22 else 0))
	if p.phase in ["在学","进修"] and day%7==0:p.skills["学习"]=_score(p.skills["学习"]+1)
	elif p.phase=="就业" and day%14==0:p.skills["手艺"]=_score(p.skills["手艺"]+1)
	p.mood=_score(p.mood+rng.randi_range(-3,3)+(1 if exercise else 0)-(2 if paid<expense else 0)+(1 if week>=5 else 0))
	if p.health<45:p.goal="照顾健康、规律休息"
	elif age>=65:p.goal="保持健康，与亲友常见面"
	elif p.savings>1500 and p.housing=="租住":p.goal="存下一笔改善居住的资金"
	elif p.goal=="照顾健康、规律休息" and p.health>=65:p.goal=_goal(age,p.job,p.interests)
static func advance_person(p:Dictionary,day:int)->void:
	if not p.alive or day<=p.last_day:return
	# 只有离开原角色约束的自主NPC采用确定性寿命；真实家人/岗位的生死仍由实际世界记录决定。
	var death_day:=int(p.born)+ceili((79+posmod(hash([p.id,"寿命"]),22))*365.2425)
	var dies:bool=p.autonomy and p.work_source!="实际身份" and day>=death_day
	if dies:day=maxi(int(p.last_day),death_day)
	# 长距离人生快进不可无限循环。近期120天有日变化，早期用保守平均结算并留明确抽象语义。
	var elapsed:int=day-p.last_day
	if elapsed>120:
		var limit:=day-120
		var bounds: Array[int]=[limit+1]
		for years in [6,12,15,18,22,60]:
			var point:int=p.born+ceili(years*365.2425)
			if point>p.last_day and point<=limit:bounds.append(point)
		for point in [p.school_seen+31,p.study_until]:
			if point>p.last_day and point<=limit and point not in bounds:bounds.append(point)
		bounds.sort()
		var start:int=p.last_day+1
		for end in bounds:
			var skipped:=end-start
			if skipped<=0:continue
			_career_tick(p,start)
			var avg:=int(p.income)*5/7 if p.job not in ["退休","退休居民"] else int(p.income)
			if p.has("actual_employment") and p.job not in ["退休","退休居民"]:avg=0
			var earn:=maxi(0,avg*skipped)
			var spend:=mini(p.savings+earn,skipped*(10 if p.housing=="租住" else 5))
			p.savings=clampi(p.savings+earn-spend,0,MAX_BALANCE)
			p.earned=mini(MAX_BALANCE,p.earned+earn);p.spent=mini(MAX_BALANCE,p.spent+spend)
			p.worked=mini(MAX_BALANCE,p.worked+(skipped*5/7 if avg>0 and p.job not in ["退休","退休居民"] else 0))
			start=end
		p.last_day=limit
	for d in range(int(p.last_day)+1,day+1):_daily(p,d)
	p.last_day=day
	if dies:p.alive=false;p.phase="离世";p.income=0;p.goal="人生已结束"
static func _has_partner(p:Dictionary)->bool:
	for edge in p.links.values():
		if "伴侣" in edge.roles:return true
	for impression_ in p.players.values():
		if "伴侣" in impression_.roles:return true
	return false
static func advance(book:Dictionary,day:int,exclude:String="")->void:
	if not _number(day,-1000000,1000000):return
	for p in book.people.values():
		if p.id!=exclude:advance_person(p,day)
	# 相识的NPC在离屏日历中有独立的社会关系演变；这不写玩家记忆，也不伪称现场发生过交谈。
	for key in book.people:
		var a:Dictionary=book.people[key]
		if not a.alive or key==exclude:continue
		for other in a.links:
			if String(key)>=String(other) or other==exclude or not book.people.has(other):continue
			var b:Dictionary=book.people[other]
			if not b.alive:continue
			var r:Dictionary=a.links[other];var back:Dictionary=b.links[key]
			var span:int=mini(12,maxi(0,(day-int(r.sim_last))/7))
			if span==0:continue
			var close:bool=r.roles.any(func(v):return v in ["父母","子女","伴侣","兄弟姐妹","同住家人","朋友","同事","同学"])
			var delta:int=1 if close and (a.traits["随和"]+b.traits["随和"]>=100) else (-1 if close and a.mood+b.mood<70 else 0)
			for edge in [r,back]:
				edge.bond=_score(edge.bond+delta*span)
				edge.sim_last=day
			# 原本就真实相识的自主NPC拥有自己的社交人生；标记为离屏模拟，
			# 不写玩家记忆、不伪称玩家在场，不建立虚构的陌生人或单位。
			if a.autonomy and b.autonomy and "同学" in r.roles and age_at(a,day)>=18 and age_at(b,day)>=18:
				if r.bond>=65 and "朋友" not in r.roles:
					link(book,key,other,"朋友",day,"人生模拟")
				if r.bond>=92 and a.get("sex","未知") in ["男","女"] and b.get("sex","未知") in ["男","女"] and a.get("sex","未知")!=b.get("sex","未知") and age_at(a,day)>=22 and age_at(b,day)>=22 and abs(age_at(a,day)-age_at(b,day))<=5 and posmod(hash([key,other,"婚姻"]),7)==0 and not _has_partner(a) and not _has_partner(b) and not r.roles.any(func(v):return v in ["父母","子女","兄弟姐妹","同住家人"]):
					link(book,key,other,"伴侣",day,"人生模拟")
static func _link(p:Dictionary,to:String,role:String,day:int)->bool:
	if not p.links.has(to) and p.links.size()>=MAX_LINKS:return false
	var family:=role in ["父母","子女","伴侣","兄弟姐妹","同住家人"]
	var r:Dictionary=p.links.get_or_add(to,{"roles":[],"bond":65 if family else 35,"trust":65 if family else 45,"last":day,"sim_last":day})
	if role not in r.roles:r.roles.append(role)
	return true
static func link(book:Dictionary,a:String,b:String,role:String,day:int,source:="实际身份")->bool:
	if a==b or not RECIPROCAL.has(role) or not book.people.has(a) or not book.people.has(b):return false
	var pa:Dictionary=book.people[a];var pb:Dictionary=book.people[b]
	if (not pa.links.has(b) and pa.links.size()>=MAX_LINKS) or (not pb.links.has(a) and pb.links.size()>=MAX_LINKS):return false
	_link(pa,b,role,day);_link(pb,a,RECIPROCAL[role],day)
	if source=="人生模拟":
		for entry in [[pa.links[b],role],[pb.links[a],RECIPROCAL[role]]]:
			var simulated:Array=entry[0].get_or_add("simulated",[])
			if entry[1] not in simulated:simulated.append(entry[1])
	else:
		pa.links[b].get("simulated",[]).erase(role);pb.links[a].get("simulated",[]).erase(RECIPROCAL[role])
	return true
## 只有实际的NPC协作/交谈/冲突接入才调用，不能后台凭空制造熟人。
static func social(book:Dictionary,a:String,b:String,day:int,positive:bool)->bool:
	if not book.people.has(a) or not book.people.has(b) or a==b:return false
	var pa:Dictionary=book.people[a];var pb:Dictionary=book.people[b]
	if not pa.links.has(b) or not pb.links.has(a):return false
	var ra:Dictionary=pa.links[b];var rb:Dictionary=pb.links[a]
	if day<=ra.last or day<=rb.last:return false
	for r in [ra,rb]:
		r.bond=_score(r.bond+(2 if positive else -3));r.trust=_score(r.trust+(1 if positive else -4));r.last=day
	if ra.bond>=65 and rb.bond>=65 and ra.trust>=60 and rb.trust>=60:
		_link(pa,b,"朋友",day);_link(pb,a,"朋友",day)
	return true
static func _empty_impression(day:int)->Dictionary:
	return {"roles":[],"familiarity":0,"trust":50,"affection":50,"last":day,"memory":[],"outcomes":{},"day_events":[]}
static func _important(m:Dictionary)->bool:
	return m.has("task") or m.event in ["帮助","失约","冲突","家庭庆祝"] or (m.event=="合作" and String(m.detail).contains("真实同学互助"))
static func _outcome_key(m:Dictionary)->String:return String(m.get("task",m.id))
## 旧档只保留仍然存在的真实记录；已被淘汰的旧事保持未知。
static func _migrate_impression(r:Dictionary)->void:
	if not r.has("outcomes"):
		r.outcomes={}
		for m in r.memory:
			if _important(m):r.outcomes[_outcome_key(m)]=m.duplicate(true)
	if not r.has("day_events"):
		r.day_events=[]
		for m in r.memory:r.last=maxi(r.last,m.day)
		for m in r.memory:
			if m.day==r.last and not m.has("task") and m.event not in r.day_events:r.day_events.append(m.event)
static func migrate(book:Dictionary)->void:
	for p in book.people.values():
		for r in p.players.values():_migrate_impression(r)
static func relation_player(p:Dictionary,player_id:String,role:String,day:int)->bool:
	if role not in PLAYER_ROLES or not _text(player_id,120,false):return false
	if not p.players.has(player_id) and p.players.size()>=MAX_PLAYERS:return false
	var r:Dictionary=p.players.get_or_add(player_id,_empty_impression(day));_migrate_impression(r)
	if role not in r.roles:r.roles.append(role)
	return true

## unique 是一次现场回调编号；task 是原任务的稳定编号，跨回调、读档、日期不变。
## 常规互动只按当日类型记录，历史普通互动不倒拨结算；显式任务可按原日期补记一次。
static func interaction(p:Dictionary,player_id:String,day:int,event:String,detail:String,unique:String,task:="")->bool:
	if not _number(day,-1000000,1000000) or not EVENTS.has(event) or not _text(player_id,120,false) or not _text(unique,140,false) or not _text(task,140) or not p.get("alive",false):return false
	if not p.players.has(player_id) and p.players.size()>=MAX_PLAYERS:return false
	var r:Dictionary=p.players.get_or_add(player_id,_empty_impression(day));_migrate_impression(r)
	var m:Dictionary={"id":unique,"day":day,"event":event,"detail":detail.left(120)}
	if not task.is_empty():m.task=task
	var key:=_outcome_key(m)
	# 原结果永不因滚动日志而失效。旧回调名也保留，防止改任务名重放旧记录。
	if r.outcomes.has(key) or r.outcomes.has(unique):return false
	for previous in r.outcomes.values():
		if previous.id==unique:return false
	for previous in r.memory:
		if previous.id==unique or (not task.is_empty() and previous.get("task","")==task):return false
	if task.is_empty():
		if day<r.last or (day==r.last and event in r.day_events):return false
	# 容量耗尽时宁可拒绝新关键结算，也不遗忘已经结算的编号。
	if _important(m) and r.outcomes.size()>=MAX_OUTCOMES:return false
	if day>r.last:r.last=day;r.day_events.clear()
	if task.is_empty():r.day_events.append(event)
	var delta:Array=EVENTS[event]
	r.familiarity=_score(r.familiarity+delta[0]);r.trust=_score(r.trust+delta[1]);r.affection=_score(r.affection+delta[2])
	r.memory.append(m)
	if r.memory.size()>MAX_MEMORIES:r.memory.pop_front()
	if _important(m):r.outcomes[key]=m.duplicate(true)
	p.mood=_score(p.mood+delta[2]);return true
static func impression(p:Dictionary,player_id:String)->Dictionary:
	var result:Dictionary=p.players.get(player_id,_empty_impression(-1)).duplicate(true)
	_migrate_impression(result)
	return result
static func key_memories(p:Dictionary,player_id:String)->Array:
	var r:=impression(p,player_id);var rows:Array=r.outcomes.values()
	rows.sort_custom(func(a,b):return a.day<b.day if a.day!=b.day else _outcome_key(a)<_outcome_key(b))
	return rows
static func reunion_memory(p:Dictionary,player_id:String,day:int)->Dictionary:
	var rows:=key_memories(p,player_id)
	for i in range(rows.size()-1,-1,-1):
		if rows[i].day<day and not rows[i].detail.is_empty():return rows[i]
	var r:=impression(p,player_id)
	for m in r.memory:
		if m.day<day and not m.detail.is_empty():return m
	return {}
static func reunion_candidates(book:Dictionary,player:String,day:int)->Array:
	var ids:Array=[]
	for p in book.people.values():
		if not p.alive or not p.autonomy or age_at(p,day)<18 or day-int(p.school_seen)<180:continue
		if not p.players.has(player):continue
		var r:Dictionary=p.players[player]
		if "同学" in r.roles and "伴侣" not in r.roles and not reunion_memory(p,player,day).is_empty():ids.append(p.id)
	ids.sort()
	return ids

static func _valid_memory(m:Variant)->bool:
	return m is Dictionary and _text(m.get("id"),140,false) and _number(m.get("day"),-1000000,1000000) and m.get("event") in EVENTS and _text(m.get("detail"),120) and (not m.has("task") or _text(m.task,140,false))
static func validate(book:Variant)->bool:
	if not book is Dictionary or book.get("v")!=VERSION or not book.get("people") is Dictionary or book.people.size()>MAX_PROFILES:return false
	for id in book.people:
		var p:Variant=book.people[id]
		if not _text(id,140,false) or not p is Dictionary or p.get("id")!=id:return false
		for k in ["name","hometown","background","goal","job","home"]:
			if not _text(p.get(k),120,k!="name"):return false
		if not _number(p.get("born"),-1000000,1000000) or not _number(p.get("last_day"),-1000000,1000000) or p.last_day<p.born:return false
		if not p.get("autonomy") is bool or not _number(p.get("school_seen"),-1000001,1000000) or not _number(p.get("study_until"),-1000001,1000000) or p.get("phase") not in PHASES or p.get("work_source") not in SOURCES:return false
		if p.get("sex","未知") not in ["男","女","未知"] or not p.get("appearance_seed",hash(id)) is int:return false
		if not _number(p.get("income"),0,1000000) or not p.get("alive") is bool or p.get("education") not in EDUCATION or p.get("housing") not in HOUSE:return false
		for k in ["savings","earned","spent","worked"]:
			if not _number(p.get(k),0,MAX_BALANCE):return false
		for k in ["health","mood"]:
			if not _number(p.get(k),0,100):return false
		if p.has("actual_employment"):
			var employment:Variant=p.actual_employment
			if not employment is Dictionary or not _number(employment.get("day"),-1000000,1000000) or not _number(employment.get("paid"),0,1000000) or not _number(employment.get("worked_day"),-1000001,employment.day):return false
		for spec in [["traits",TRAITS],["skills",SKILLS]]:
			if not p.get(spec[0]) is Dictionary or p[spec[0]].size()!=spec[1].size():return false
			for k in spec[1]:
				if not _number(p[spec[0]].get(k),0,100):return false
		if not p.get("interests") is Array or p.interests.size()!=2 or not p.interests.all(func(v):return v in HOBBIES):return false
		if not p.get("properties") is Array or p.properties.size()>6 or not p.properties.all(func(v):return _text(v,120,false)):return false
		if not p.get("habits") is Dictionary:return false
		if not _number(p.habits.get("rise"),0,23) or not _number(p.habits.get("sleep"),0,24) or not _number(p.habits.get("exercise"),0,7):return false
		if not p.get("groups") is Array or p.groups.size()>12 or not p.groups.all(func(v):return _text(v,120,false)):return false
		if not p.get("confirmed") is Array or p.confirmed.size()>11 or not p.confirmed.all(func(v):return v in ["name","age","born","hometown","background","education","job","income","savings","housing","home"]):return false
		if not p.get("links") is Dictionary or p.links.size()>MAX_LINKS or not p.get("players") is Dictionary or p.players.size()>MAX_PLAYERS:return false
		for other in p.links:
			var l:Variant=p.links[other]
			if other==id or not book.people.has(other) or not l is Dictionary or not l.get("roles") is Array or l.roles.is_empty() or l.roles.size()>ROLES.size():return false
			if not l.get("simulated",[]) is Array or not l.get("simulated",[]).all(func(v):return v in l.roles):return false
			if not l.roles.all(func(v):return v in ROLES) or not _number(l.get("bond"),0,100) or not _number(l.get("trust"),0,100) or not _number(l.get("last"),-1000000,1000000) or not _number(l.get("sim_last"),-1000000,1000000):return false
			var peer:Variant=book.people[other]
			if not peer is Dictionary or not peer.get("links") is Dictionary:return false
			var back:Variant=peer.links.get(id,{})
			if not back is Dictionary or not back.get("roles") is Array:return false
			for role in l.roles:
				if RECIPROCAL[role] not in back.roles:return false
		for who in p.players:
			var r:Variant=p.players[who]
			if not _text(who,120,false) or not r is Dictionary or not r.get("memory") is Array or r.memory.size()>MAX_MEMORIES or not _number(r.get("last"),-1000000,1000000):return false
			if not r.get("roles") is Array or r.roles.size()>PLAYER_ROLES.size() or not r.roles.all(func(v):return v in PLAYER_ROLES):return false
			for k in ["familiarity","trust","affection"]:
				if not _number(r.get(k),0,100):return false
			var ids:Dictionary={}
			for m in r.memory:
				if not _valid_memory(m) or ids.has(m.id):return false
				ids[m.id]=true
			# 旧存档允许字段缺失，不允许伪造或损坏的关键结果通过校验。
			if r.has("day_events"):
				if not r.day_events is Array or r.day_events.size()>EVENTS.size():return false
				var days:Dictionary={}
				for event in r.day_events:
					if event not in EVENTS or days.has(event):return false
					days[event]=true
			if r.has("outcomes"):
				if not r.outcomes is Dictionary or r.outcomes.size()>MAX_OUTCOMES:return false
				var callbacks:Dictionary={}
				for key in r.outcomes:
					var m:Variant=r.outcomes[key]
					if not _text(key,140,false) or not _valid_memory(m) or not _important(m) or _outcome_key(m)!=key or callbacks.has(m.id):return false
					callbacks[m.id]=true
				for m in r.memory:
					if _important(m) and (not r.outcomes.has(_outcome_key(m)) or r.outcomes[_outcome_key(m)]!=m):return false
	return true
