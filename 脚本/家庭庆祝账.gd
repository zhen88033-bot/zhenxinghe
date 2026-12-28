extends RefCounted
## 亲历庆祝只记录现有合法伴侣，不改变婚姻状态或现金；旧档无字段即未办。
const Family:=preload("res://脚本/人生家庭账.gd")
const NpcBook:=preload("res://脚本/NPC人生账.gd")

static func valid(r:Variant)->bool:
	if not r is Dictionary:return false
	if r.is_empty():return true
	return r.get("partner_id") is String and r.partner_id.begins_with("life:") and r.partner_id.length()<=140 and r.get("day") is int and r.day>=0 and r.day<=1000000

static func ready(s:Dictionary,day:int,p:Dictionary,id:String)->bool:
	if not s.get("alive",false) or not s.get("married",false) or s.get("partner","").is_empty():return false
	if day-int(s.born)<int(22*365.25):return false
	if id!=load("res://脚本/NPC人生接入.gd").partner_id(s):return false
	if p.is_empty() or not p.get("alive",false) or p.get("id","")!=id or p.get("name","")!=s.partner:return false
	var f:Dictionary=s.get("family_play",{})
	if f.get("ceremony",{}).get("partner_id","")==id:return false
	# 现有婚姻存档可办庆祝；不凭庆祝提高结婚资格或强求关系未成熟的玩家。
	return f.get("bond",75)>=65 and p.get("health",0)>=35 and p.get("mood",0)>=30

static func record(s:Dictionary,day:int,p:Dictionary,id:String,player_id:String)->bool:
	if not ready(s,day,p,id):return false
	var detail:="%s和%s一起摆花、在星华广场亲自庆祝共同生活"%[s.name,s.partner]
	if not NpcBook.interaction(p,player_id,day,"家庭庆祝","星华广场 · "+detail,"family-ceremony:%s:%d"%[id,day]):return false
	Family.ensure(s,day).ceremony={"partner_id":id,"day":day}
	Family._record(s,day,"和"+s.partner+"亲手布置花束，在星华广场庆祝共同生活")
	return true
