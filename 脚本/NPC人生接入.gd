extends RefCounted
## 角色身份接入：只从已有实体角色、实际户籍/班级/家庭数据取稳定ID；不为匿名路人批量制造完整存档。
const Book:=preload("res://脚本/NPC人生账.gd")
const Story:=preload("res://脚本/人生档案.gd")
static func player_id(life)->String:
	var s:Dictionary=life.data.get("story",{})
	return person_id(s.seed,s.born) if not s.is_empty() else "free-exploration"
static func person_id(seed:int,born:int)->String:return "life:%d:%d"%[seed,born]
static func book(life,keep:=true)->Dictionary:
	return life.data.get_or_add("npc_lives",Book.fresh()) if keep else life.data.get("npc_lives",Book.fresh())
static func ensure(life,id:String,meta:Dictionary,day:int)->Dictionary:
	if id.is_empty() or id==player_id(life):return {}
	return Book.person(book(life),id,meta,day,true)
static func get_(life,id:String)->Dictionary:
	return book(life,false).people.get(id,{})
static func tick(life,day:int)->void:
	if life.data.has("npc_lives"):Book.advance(book(life),day,player_id(life))
static func link(life,a:String,b:String,role:String,day:int)->bool:
	return Book.link(book(life),a,b,role,day)
static func encounter(life,p:Dictionary,day:int,place:String,action:String,role:="",event:="聊天",task:="")->bool:
	if p.is_empty() or not p.alive:return false
	var who:=player_id(life)
	if not role.is_empty() and task.is_empty():Book.relation_player(p,who,role,day)
	var seen:=Book.impression(p,who)
	if seen.familiarity==0 and event=="聊天":event="初次见面"
	var callback:=task if not task.is_empty() else "%d:%s:%s"%[day,event,place]
	var accepted:=Book.interaction(p,who,day,event,place+" · "+action,callback,task)
	if accepted and not role.is_empty():Book.relation_player(p,who,role,day)
	var r:=Book.impression(p,who)
	if accepted and r.familiarity>=25 and r.trust>=55 and not r.roles.any(func(v):return v in ["父母","子女","伴侣","孙辈","祖父母","雇员","雇主"]):Book.relation_player(p,who,"朋友",day)
	return accepted
static func social(life,a:String,b:String,day:int,good:=true)->bool:
	return Book.social(book(life),a,b,day,good)
## 玩家当面聊天的自然反馈。初见介绍；熟悉后回忆实际发生过的事，或说近况及当前人生目标。
static func personal_line(life,p:Dictionary,day:int)->String:
	if p.is_empty():return ""
	var r:=Book.impression(p,player_id(life))
	var age:=Book.age_at(p,day)
	if r.familiarity<=8:return "我叫%s，%d岁，%s人。"%[p.name,age,p.hometown]
	for i in range(r.memory.size()-1,-1,-1):
		var m:Dictionary=r.memory[i]
		if m.day<day and m.day>=day-60 and not m.detail.is_empty():
			if m.event=="冲突" or m.event=="失约":return "我还记得上回在%s的事，咱们慢慢来。"%String(m.detail).split(" · ")[0]
			return "还记得上次我们在%s碰见吗？"%String(m.detail).split(" · ")[0]
	if p.health<45:return "最近身体有点不舒服，我想先歇几天。"
	if p.mood<35:return "这两天心情一般，想自己安静会儿。"
	if r.familiarity>=20:return "最近想%s，闲时喜欢%s。"%[p.goal,p.interests[0]]
	return "最近在忙%s，闲下来爱%s。"%[p.job,p.interests[0]]
static func bio_line(p:Dictionary,day:int)->String:
	if p.is_empty():return ""
	return "%s · %d岁 · %s · %s%s"%[p.name,Book.age_at(p,day),p.job,p.hometown,"（人生推演）" if "hometown" not in p.confirmed else ""]
static func profile_home(s:Dictionary)->String:
	var h:Dictionary=s.get("home",{})
	if h.is_empty():return ""
	return "城中住宅 %s/%s · %s单元%s层"%[h.get("x",""),h.get("z",""),h.get("col",""),h.get("floor","")]
static func parent_id(s:Dictionary,i:int)->String:
	var ids:Array=s.get("npc_parent_ids",[])
	if ids.size()==2 and i<2 and ids[i] is String and not ids[i].is_empty():return ids[i]
	return "%s:家人:%d"%[person_id(s.seed,s.born),i]
static func partner_id(s:Dictionary)->String:
	var previous:String=s.get("family_play",{}).get("partner_npc_id","")
	if not previous.is_empty():return previous
	var label:String=s.get("partner","")
	if label.is_empty():label=s.get("family_play",{}).get("candidate","")
	return "%s:伴侣:%s"%[person_id(s.seed,s.born),label]
static func _ancestor_name(s:Dictionary,i:int)->String:
	var rng:=RandomNumberGenerator.new();rng.seed=hash([s.seed,"祖辈",i])
	var name_:String=Story.person_name(rng,i==3)
	return String(s.father).substr(0,1)+name_.substr(1) if i==2 else name_
static func family(life,s:Dictionary,day:int,present:Array)->Dictionary:
	if s.is_empty():return {}
	var out:Dictionary={};var home:=profile_home(s);var key:=player_id(life)
	for i in 4:
		if i>=2 and i not in present:continue
		var id:=parent_id(s,i)
		if id==key:continue
		var job:String=(String(s.fjob) if i==0 else String(s.mjob)) if i<2 else "退休"
		var born:int=int(s.born)-ceili((int(s.kin[min(i,1)])+(28 if i>=2 else 0))*365.2425)
		if i<2 and (day-born)/365.25>=[60,55][i]:job="退休"
		var meta:Dictionary={"name":String(s.father) if i==0 else (String(s.mother) if i==1 else _ancestor_name(s,i)),"born":born,"job":job,"background":String(s.get("family","普通家庭")),"home":home,"housing":"家庭同住","inferred":["born"]}
		if i<2:
			meta.alive=bool(s.kin_alive[i])
			if meta.name=="家人" and not meta.alive and get_(life,id).is_empty():continue
		var p:=ensure(life,id,meta,day)
		if not p.is_empty():
			Book.relation_player(p,key,"子女" if i<2 else "孙辈",day)
			out[i]=p
	if out.has(0) and out.has(1) and s.get("family","")!="单亲":link(life,out[0].id,out[1].id,"伴侣",day)
	if out.has(0):
		for i in [2,3]:
			if out.has(i):link(life,out[0].id,out[i].id,"父母",day)
	if out.has(2) and out.has(3):link(life,out[2].id,out[3].id,"伴侣",day)
	return out
static func family_member(life,s:Dictionary,day:int,key:String)->Dictionary:
	if s.is_empty():return {}
	var f:Dictionary=s.get("family_play",{})
	if key=="partner":
		var label:String=s.partner if not s.partner.is_empty() else f.get("candidate","")
		if label.is_empty():return {}
		var id:=partner_id(s)
		var prior:=get_(life,id)
		var ages:=maxi(22,int(Story.age(s,day))-1)
		var meta:Dictionary={"name":label,"age":ages,"job":"未确认","inferred":["age"]}
		if not prior.is_empty():meta.erase("job")
		if s.married:meta.home=profile_home(s);meta.housing="家庭同住"
		var p:=ensure(life,id,meta,day)
		if not p.is_empty() and s.married:Book.relation_player(p,player_id(life),"伴侣",day)
		return p
	var index:=int(key.substr(1))
	if index<0 or index>=f.get("children",[]).size():return {}
	var child:Dictionary=f.children[index]
	var md:Dictionary={"name":child.name,"sex":child.sex,"appearance_seed":child.seed,"born":child.born,"home":profile_home(s),"housing":"家庭同住","autonomy":true}
	if day-child.born<18*365:md.job="学生";md.school_active=true
	var p:=ensure(life,person_id(child.seed,child.born),md,day)
	if p.is_empty():return p
	Book.relation_player(p,player_id(life),"父母",day)
	var mate:=family_member(life,s,day,"partner") if s.married else {}
	if not mate.is_empty():link(life,p.id,mate.id,"父母",day)
	# 同一真实家庭中已登记子女的兄弟姐妹关系。
	for data in f.children:
		var other:=person_id(data.seed,data.born)
		if other!=p.id and not get_(life,other).is_empty():link(life,p.id,other,"兄弟姐妹",day)
	return p
static func class_key(s:Dictionary,school:String)->String:
	return "%s:班:%s:%s"%[person_id(s.seed,s.born),school,str(s.mates[0].get("k",0)) if not s.mates.is_empty() else "0"]
static func mate(life,s:Dictionary,info:Dictionary,school:String,day:int)->Dictionary:
	if info.is_empty():return {}
	var stage:=Story.stage(s,day)
	var edu:="学龄前" if stage=="幼儿园" else "小学" if stage=="小学" else "高中" if stage in ["高中","高三复读"] else "初中"
	var p:=ensure(life,"%s:学生:%s"%[class_key(s,school),str(info.get("k",info.n))],{"name":info.n,"sex":info.get("s","未知"),"appearance_seed":int(info.get("k",hash(info.n))),"born":s.born+posmod(hash(info.get("k",info.n)),240)-120,"education":edu,"job":"学生","group":school,"autonomy":true,"school_active":true},day)
	if not p.is_empty():Book.relation_player(p,player_id(life),"同学",day)
	return p
static func teacher(life,s:Dictionary,info:Dictionary,school:String,day:int)->Dictionary:
	if info.is_empty():return {}
	var p:=ensure(life,"%s:教师:%s:%s"%[class_key(s,school),info.n,str(info.get("k",info.get("sub","")))],{"name":info.n,"age":28+posmod(hash([info.n,info.get("k","")]),29),"job":"教师","group":school,"inferred":["age"]},day)
	if not p.is_empty():Book.relation_player(p,player_id(life),"学生",day)
	return p
static func class_roster(life,s:Dictionary,school:String,day:int,include_teachers:=true,limit:=-1)->void:
	var ps:Array=[]
	for m in s.mates.slice(0,s.mates.size() if limit<0 else limit):
		var p:=mate(life,s,m,school,day)
		if not p.is_empty():ps.append(p)
	# 实际同班名册的临近座位关系，避免49人完全相连的海量边。
	for i in ps.size():
		for j in range(i+1,mini(ps.size(),i+4)):link(life,ps[i].id,ps[j].id,"同学",day)
	if not include_teachers:return
	for t in s.teachers:
		var teach:=teacher(life,s,t,school,day)
		if teach.is_empty():continue
		for p in ps.slice(0,mini(12,ps.size())):link(life,teach.id,p.id,"学生",day)
static func resident(life,id:String,meta:Dictionary,day:int)->Dictionary:
	return {} if id.is_empty() else ensure(life,"居民:"+id,meta,day)
static func office_person(life,d:Dictionary,address:String,day:int)->Dictionary:
	var meta:Dictionary={"name":d.get("name",""),"age":d.get("age",30),"job":d.get("job","未确认"),"home":address,"sex":"女" if d.get("woman",false) else "男","appearance_seed":int(d.get("seed",hash(d.get("id",""))))}
	if d.has("firm"):meta.group=d.firm
	return resident(life,String(d.get("id","")),meta,day)
static func boss(life,unit:String,label:String,job:String,day:int)->Dictionary:
	var id:="单位:"+unit.left(95)+":"+label.left(24)
	var rng:=RandomNumberGenerator.new();rng.seed=hash(id)
	var actual:=label
	if label in ["店长","主管","领班","班长","经理","负责人","师傅","食堂领班","修车领班"]:actual=Story.person_name(rng,rng.randf()<.5)+"（"+label+"）"
	return ensure(life,id,{"name":actual,"job":"主管 · "+job,"group":unit,"age":rng.randi_range(28,58),"inferred":["age","name"] if actual!=label else ["age"]},day)
