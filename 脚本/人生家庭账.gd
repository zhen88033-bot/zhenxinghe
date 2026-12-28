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
	if v.has("partner_npc_id") and (not v.partner_npc_id is String or not v.partner_npc_id.begins_with("life:") or v.partner_npc_id.length()>140):return false
	if v.has("adult") and not valid_adult(v.adult,v.children):return false
	if v.has("ceremony") and not load("res://脚本/家庭庆祝账.gd").valid(v.ceremony):return false
	if v.has("memorials") and not load("res://脚本/亲人纪念账.gd").valid(v.memorials):return false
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

## 成年后的实体生活账。和原家庭 v1 并存；旧档没有 adult 仍可读。
static func adult_fresh()->Dictionary:
	return {reserve=0,put=0,taken=0,care_day=[-1,-1],care_count=[0,0],child_day=[-1,-1,-1],child_count=[0,0,0],outing_day=-1,outing_count=0,households={},grandchildren=[]}
static func adult(s:Dictionary,day:int,keep:=true)->Dictionary:
	var f:=ensure(s,day) if keep else data(s,false)
	return f.get_or_add("adult",adult_fresh()) if keep else f.get("adult",{})
static func valid_adult(a:Variant,children:Array)->bool:
	if not a is Dictionary:return false
	if a.is_empty():return true
	for k in adult_fresh():if not a.has(k):return false
	for k in ["reserve","put","taken","outing_count"]:if not _int(a[k]):return false
	if a.put-a.taken!=a.reserve or not _int(a.outing_day,-1):return false
	for k in ["care_day","care_count","child_day","child_count"]:
		if not a[k] is Array or a[k].size()!=(2 if k.begins_with("care") else 3):return false
		for n in a[k]:if not _int(n,-1 if k.ends_with("day") else 0):return false
	if not a.households is Dictionary or a.households.size()>children.size():return false
	for i in a.households:
		if not i is String or i not in ["0","1","2"] or int(i)>=children.size():return false
		var q:Variant=a.households[i]
		if not q is Dictionary or not q.get("name") is String or q.name.length()>12 or q.name.is_empty() or q.get("sex") not in ["男","女"]:return false
		for k in ["seed","born","visits"]:if not _int(q.get(k)):return false
		for k in ["last","decision","due"]:if not _int(q.get(k),-1):return false
		if not q.get("married") is bool or not q.get("born_child") is bool:return false
		if (q.visits>=2)!=(q.decision>=0) or (q.married and (q.decision<0 or (q.due>=0 and q.due<q.decision+280) or (q.born_child and q.due<0))) or (not q.married and (q.due>=0 or q.born_child)):return false
	if not a.grandchildren is Array or a.grandchildren.size()>3:return false
	var seen:Dictionary={}
	for g in a.grandchildren:
		if not g is Dictionary or not _int(g.get("parent"),0,children.size()-1) or seen.has(g.parent):return false
		if not g.get("name") is String or g.name.length()>12 or g.get("sex") not in ["男","女"] or g.get("source")!="人生模拟":return false
		for k in ["seed","born","days"]:if not _int(g.get(k)):return false
		if not _int(g.get("last"),-1) or not _int(g.get("bond"),0,100):return false
		var q:Dictionary=a.households.get(str(g.parent),{})
		if q.is_empty() or not q.married or not q.born_child or g.born!=q.due:return false
		seen[g.parent]=true
	for i in a.households:
		if a.households[i].born_child!=seen.has(int(i)):return false
	return true

## 真实家庭备用金，实际从现金转入/转出。无限钱模式使用原真实 purse，不能复制无限额。
static func transfer(s:Dictionary,wallet:Dictionary,day:int,amount:int)->bool:
	if day-int(s.born)<18*365 or amount==0 or absi(amount)>1000:return false
	var a:=adult(s,day)
	var key:="purse" if wallet.has("purse") else "cash"
	if not wallet.get(key) is int:return false
	if amount>0:
		if wallet[key]<amount or a.put>1000000000-amount:return false
		wallet[key]-=amount;a.reserve+=amount;a.put+=amount
	else:
		var n:=-amount
		if a.reserve<n or wallet[key]>1000000000-n:return false
		wallet[key]+=n;a.reserve-=n;a.taken+=n
	return true
## 只供原继承流程读取；备用金不进玩家现金第二次。
static func estate(s:Dictionary)->int:return int(data(s,false).get("adult",{}).get("reserve",0))

static func provide_parent(s:Dictionary,wallet:Dictionary,i:int,day:int,item:String)->bool:
	if i<0 or i>1 or not s.kin_alive[i] or day-int(s.born)<18*365 or item not in ["food","water"]:return false
	var a:=adult(s,day)
	if a.care_day[i]>=day or int(wallet.get(item,0))<=0:return false
	wallet[item]-=1;a.care_day[i]=day;a.care_count[i]=mini(1000000000,a.care_count[i]+1)
	var f:=ensure(s,day);f.parents[i]=mini(100,f.parents[i]+5)
	if a.care_count[i]==1:_record(s,day,"亲手把"+("饭" if item=="food" else "水")+"送到"+["爸爸","妈妈"][i]+"手边")
	return true
static func child_activity(s:Dictionary,i:int,day:int)->bool:
	var f:=ensure(s,day)
	if i<0 or i>=f.children.size() or day-f.children[i].born>=18*365:return false
	var a:=adult(s,day)
	if day<=a.child_day[i]:return false
	a.child_day[i]=day;a.child_count[i]=mini(1000000000,a.child_count[i]+1)
	f.children[i].bond=mini(100,f.children[i].bond+5)
	if a.child_count[i]==1:_record(s,day,"和孩子"+f.children[i].name+"亲手读书或玩玩具")
	return true

static func outing(s:Dictionary,day:int,with_partner:=true)->bool:
	var a:=adult(s,day)
	if day<=a.outing_day or day-s.born<18*365:return false
	a.outing_day=day;a.outing_count=mini(1000000000,a.outing_count+1)
	if a.outing_count==1:_record(s,day,"和家人在广场散步，亲自走完了路线")
	if with_partner and not s.partner.is_empty():
		var f:=ensure(s,day);f.bond=mini(100,f.bond+4)
	return true

## 只在真正出现于世界的成年孩子朋友身份时建档；初始是朋友，不假称已有夫妻。
static func companion(s:Dictionary,i:int,day:int)->Dictionary:
	var f:=ensure(s,day)
	if i<0 or i>=f.children.size() or day-f.children[i].born<24*365:return {}
	var a:=adult(s,day);var key:=str(i)
	if a.households.has(key):return a.households[key]
	var child:Dictionary=f.children[i];var seed:=posmod(child.seed+739193,1000000000)
	var q:Dictionary={name=["林","周","陈","许","孟","赵"][seed%6]+NAMES[(seed/7)%NAMES.size()],sex="女" if child.sex=="男" else "男",seed=seed,born=maxi(0,int(child.born)+posmod(seed,730)-365),visits=0,last=-1,decision=-1,due=-1,married=false,born_child=false}
	a.households[key]=q;return q
## 同时在实体场景观察到孩子与朋友的实际见面后才累积，玩家并不替其决定关系。
static func companion_seen(s:Dictionary,i:int,day:int)->bool:
	var q:=companion(s,i,day)
	if q.is_empty() or q.last>=day or (q.last>=0 and day-q.last<7):return false
	q.last=day;q.visits=mini(1000000000,q.visits+1)
	if q.visits>=2 and q.decision<0:q.decision=day+180+posmod(q.seed,180)
	return true
## 只有NPC双方现有身份、均存活且没有其他伴侣时，独立日历决定。调用者必须先确认NPC账上的对应关系。
static func ready_union(s:Dictionary,i:int,day:int)->bool:
	var a:=adult(s,day,false);var q:Dictionary=a.get("households",{}).get(str(i),{})
	return not q.is_empty() and not q.married and q.decision>=0 and day>=q.decision
static func record_union(s:Dictionary,i:int,day:int)->bool:
	if not ready_union(s,i,day):return false
	var q:Dictionary=adult(s,day).households[str(i)]
	q.married=true
	# 晚年有人结伴并不意味着高龄生育；与原成家年龄规则保持一致。
	var child:Dictionary=ensure(s,day).children[i]
	q.due=day+300+posmod(q.seed,180) if day-child.born<42*365 and day-q.born<42*365 else -1
	return true
## 计划来自已确认的NPC伴侣；离屏出生明确标“人生模拟”，不写玩家亲历记忆。
static func grand_arrival(s:Dictionary,i:int,day:int,still_together:bool)->Dictionary:
	if not still_together:return {}
	var a:=adult(s,day);var q:Dictionary=a.households.get(str(i),{})
	if q.is_empty() or not q.married or q.born_child or q.due<0 or day<q.due:return {}
	var child:Dictionary=ensure(s,day).children[i]
	var seed:=posmod(int(child.seed)+1281937,1000000000)
	var g:Dictionary={parent=i,name=String(child.name).substr(0,1)+NAMES[seed%NAMES.size()],sex="男" if seed%2==0 else "女",seed=seed,born=q.due,bond=40,last=-1,days=0,source="人生模拟"}
	q.born_child=true;a.grandchildren.append(g);return g
static func grand_activity(s:Dictionary,i:int,day:int)->bool:
	var a:=adult(s,day)
	if i<0 or i>=a.grandchildren.size():return false
	var g:Dictionary=a.grandchildren[i]
	if day<=g.last or day<g.born:return false
	g.last=day;g.days=mini(1000000000,g.days+1);g.bond=mini(100,g.bond+8)
	if g.days==1:_record(s,day,"和孙辈"+g.name+"第一次亲手玩玩具或读书")
	return true

## 接续已成年子女的人生时，把真实存在的下一代身份带过去，不能重新抽一批孩子。
## 不复制旧人的备用金、亲密度、职业或亲历日。备用金由原继承现金池统一分割。
static func inherit_household(old:Dictionary,next:Dictionary,i:int,day:int)->bool:
	var a:=adult(old,day,false)
	var q:Dictionary=a.get("households",{}).get(str(i),{})
	if q.is_empty() or not q.married or next.is_empty():return false
	var stable_id:="life:%d:%d"%[q.seed,q.born]
	var existing:Dictionary=next.get("family_play",{})
	# Repeated restoration must not erase the already-inherited successor's own new family activity.
	if existing.get("partner_npc_id","")==stable_id:return true
	if not existing.is_empty() and next.get("married",false):return false
	var f:=fresh()
	next.partner=q.name;next.married=true
	f.candidate=q.name;f.bond=65;f.meetings=0
	# 已相识的独立NPC配偶身份由接入层读取此ID，不另造同名人。
	f.partner_npc_id=stable_id
	for g in a.get("grandchildren",[]):
		if g.parent!=i:continue
		f.children.append({name=g.name,sex=g.sex,born=g.born,seed=g.seed,bond=55,last=-1})
	next.kids=f.children.size();next.family_play=f
	return true
