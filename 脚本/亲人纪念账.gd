extends RefCounted
## 只读取已存在的人生/稳定NPC档案，绝不制造人物或死亡。
const Npc:=preload("res://脚本/NPC人生接入.gd")
const NpcBook:=preload("res://脚本/NPC人生账.gd")
const Family:=preload("res://脚本/人生家庭账.gd")
const ROLES:=["父亲","母亲","伴侣","子女"]

static func valid(rows:Variant)->bool:
	if not rows is Dictionary or rows.size()>24:return false
	for id in rows:
		var r:Variant=rows[id]
		if not id is String or not id.begins_with("life:") or id.length()>140 or not r is Dictionary:return false
		if not r.get("day") is int or r.day<0 or r.day>1000000:return false
		if not r.get("name") is String or r.name.is_empty() or r.name.length()>32 or r.get("role") not in ROLES:return false
	return true

static func rows(s:Dictionary)->Dictionary:
	return s.get("family_play",{}).get("memorials",{})

static func confirmed(life,s:Dictionary)->Array[Dictionary]:
	var out:Array[Dictionary]=[]
	if s.is_empty() or not s.get("alive",false):return out
	# 父母须同时有故事中明确离世状态、已存在且标为离世的稳定个人档案。
	var alive:Array=s.get("kin_alive",[true,true])
	if alive.size()==2:
		for i in 2:
			if alive[i]!=false:continue
			var name_:String=s.get("father" if i==0 else "mother","")
			append_known(out,life,Npc.parent_id(s,i),name_,["父亲","母亲"][i],"子女")
	# 伴侣/子女的离世由其原有稳定NPC人生档案确认；不推算寿命，不凭空写死亡。
	if s.get("married",false) and not s.get("partner","").is_empty():
		append_known(out,life,Npc.partner_id(s),s.partner,"伴侣","伴侣")
	var f:Dictionary=s.get("family_play",{})
	for child in f.get("children",[]):
		append_known(out,life,Npc.person_id(child.seed,child.born),child.name,"子女","父母")
	return out

static func append_known(out:Array[Dictionary],life,id:String,name_:String,role:String,relation:String)->void:
	if name_.is_empty() or name_=="家人" or id==Npc.player_id(life):return
	var p:=Npc.get_(life,id)
	if p.is_empty() or p.get("id","")!=id or p.get("name","")!=name_ or p.get("alive",true)!=false or p.get("phase","")!="离世":return
	var impression:=NpcBook.impression(p,Npc.player_id(life))
	if relation not in impression.roles:return
	if out.any(func(r):return r.id==id):return
	out.append({"id":id,"name":name_,"role":role})

static func record(life,s:Dictionary,day:int,id:String)->bool:
	if day<0 or day>1000000 or rows(s).has(id) or rows(s).size()>=24:return false
	var match_:Dictionary={}
	for r in confirmed(life,s):
		if r.id==id:match_=r;break
	if match_.is_empty():return false
	var f:=Family.ensure(s,day)
	var saved:Dictionary=f.get_or_add("memorials",{})
	saved[id]={"name":match_.name,"role":match_.role,"day":day}
	# 仅玩家自己的追忆。无互动账写入、无死者回应、无现金/好感/需求变化。
	Family._record(s,day,"在星华广场花园给"+match_.role+match_.name+"放了一束白花，安静地想起你")
	return true
