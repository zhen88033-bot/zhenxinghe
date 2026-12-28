extends RefCounted
## 实际相识身份与仅来自实景的朋友圈。遥远的联系不推进NPC位置或关系数值。
const Npc := preload("res://脚本/NPC人生接入.gd")
const CONTACTS:=80
const MESSAGES:=100
const SOURCES:=40
const POSTS:=32
const LOW:=-1440000000
const HIGH:=1440000000
static func fresh(owner:String) -> Dictionary:
	return {"owner":owner,"contacts":{},"msgs":[],"pending":{},"photos":[],"memories":[],"posts":[]}
static func of(life,keep:=false) -> Dictionary:
	var who:=Npc.player_id(life)
	var phone:Dictionary=life.data.get("phone",{})
	var s:Dictionary=phone.get("social",{})
	if s.get("owner","")!=who:
		s=fresh(who)
		if keep:
			if phone.is_empty():life.data.phone={"msgs":[],"wall":0,"quiet":false};phone=life.data.phone
			phone.social=s
	return s
static func _txt(v:Variant,n:int,empty:=false)->bool:
	return v is String and v.length()<=n and (empty or not v.is_empty())
static func _time(v:Variant)->bool:return v is int and v>=LOW and v<=HIGH
static func _path(path:Variant)->bool:
	if not path is String or not path.begins_with("user://星河_") or not path.ends_with(".jpg"):return false
	var stem:String=path.trim_prefix("user://星河_").trim_suffix(".jpg")
	return stem.length()<=18 and stem.is_valid_int() and int(stem)>0
static func valid(s:Variant)->bool:
	if not s is Dictionary or not _txt(s.get("owner"),120):return false
	if not s.get("contacts") is Dictionary or s.contacts.size()>CONTACTS:return false
	for id in s.contacts:
		var c=s.contacts[id]
		if not _txt(id,140) or not c is Dictionary or not _txt(c.get("name"),60) or not _time(c.get("last")):return false
	if not s.get("pending") is Dictionary or s.pending.size()>CONTACTS:return false
	for id in s.pending:
		var q=s.pending[id]
		if not s.contacts.has(id) or not q is Dictionary or not _time(q.get("due")) or not _time(q.get("at")) or q.due<=q.at:return false
	if not s.get("msgs") is Array or s.msgs.size()>MESSAGES:return false
	for q in s.msgs:
		if not q is Dictionary or not s.contacts.has(q.get("id")) or not _txt(q.get("text"),200) or not _time(q.get("at")) or not q.get("me") is bool or not q.get("read") is bool:return false
	for key in ["photos","memories","posts"]:
		if not s.get(key) is Array or s[key].size()>(POSTS if key=="posts" else SOURCES):return false
		var ids:={}
		for q in s[key]:
			if not q is Dictionary or not _txt(q.get("uid"),180) or ids.has(q.uid) or not _time(q.get("at")):return false
			ids[q.uid]=true
			if q.has("published") and not q.published is bool:return false
			if key=="photos" or q.get("kind")=="照片":
				if not _path(q.get("path")) or q.uid!=q.path:return false
			elif key=="memories" or q.get("kind")=="聚会":
				if not _txt(q.get("person"),140) or not _txt(q.get("name"),60) or not _txt(q.get("text"),140):return false
			else:return false
			if key=="posts" and q.get("kind") not in ["照片","聚会"]:return false
			if q.has("source_at") and (key!="posts" or not _time(q.source_at) or q.source_at>q.at):return false
			if q.has("comment_due"):
				if key!="posts" or q.kind!="聚会" or not _time(q.comment_due) or q.comment_due<=q.at or q.has("comment"):return false
			if q.has("comment"):
				if key!="posts" or q.kind!="聚会" or not _txt(q.comment,140):return false
	return true
static func known(life,id:String,day:int)->bool:
	var p:=Npc.get_(life,id)
	if p.is_empty() or not p.alive or Npc.Book.age_at(p,day)<10:return false
	var r:Dictionary=p.players.get(Npc.player_id(life),{})
	if r.get("familiarity",0)<=0:return false
	# 名录里的推演身份和仅有手机通讯的记忆不等于现实相识。
	return r.memory.any(func(m):return not m.detail.is_empty() and not String(m.detail).begins_with("手机通讯") and m.day<=day and m.event not in ["失约","冲突","礼物"])
static func register(life,id:String,day:int)->bool:
	if not known(life,id,day):return false
	var s:=of(life,true)
	if s.contacts.has(id):return true
	if s.contacts.size()>=CONTACTS:return false
	s.contacts[id]={"name":Npc.get_(life,id).name,"last":LOW}
	return true
static func _message(s:Dictionary,id:String,text:String,at:int,me:bool)->void:
	s.msgs.append({"id":id,"text":text.left(200),"at":at,"me":me,"read":me})
	while s.msgs.size()>MESSAGES:s.msgs.pop_front()
static func _awake(p:Dictionary,at:int)->bool:
	var hour:=float(posmod(at,1440))/60.0
	return hour>=int(p.habits.rise) and hour<int(p.habits.sleep)
static func _next_awake(p:Dictionary,at:int)->int:
	var day:=floori(at/1440.0)
	var h:=posmod(at,1440)
	var rise:int=p.habits.rise*60
	var sleep:int=p.habits.sleep*60
	if h<rise:return day*1440+rise+15
	if h>=sleep:return (day+1)*1440+rise+15
	return at
static func can_send(life,id:String,at:int)->bool:
	var s:=of(life)
	return s.contacts.has(id) and not s.pending.has(id) and known(life,id,floori(at/1440.0)) and floori(s.contacts[id].last/1440.0)<floori(at/1440.0)
static func send(life,id:String,at:int)->bool:
	if not can_send(life,id,at):return false
	var s:=of(life,true)
	var p:=Npc.get_(life,id)
	var later:=at+20+posmod(hash([id,at]),40)
	var r:=Npc.Book.impression(p,Npc.player_id(life))
	if p.health<45 or p.mood<35 or r.trust<40:later+=240
	s.pending[id]={"at":at,"due":_next_awake(p,later)}
	s.contacts[id].last=at
	_message(s,id,"最近怎么样？有空再聊。",at,true)
	return true
static func advance(life,at:int)->Array:
	var s:=of(life)
	var arrived:Array=[]
	for id in s.pending.keys():
		var q:Dictionary=s.pending[id]
		if q.due>at:continue
		var p:=Npc.get_(life,id)
		if p.is_empty() or not p.alive:s.pending.erase(id);continue
		if not _awake(p,at):
			q.due=_next_awake(p,at);continue
		var r:=Npc.Book.impression(p,Npc.player_id(life))
		var reply:="收到啦，近来还不错，有空再聊。"
		if p.health<45:reply="最近想多休息一下，改天再聊吧。"
		elif p.mood<35 or r.trust<40:reply="谢谢问候，今天想安静一点。"
		elif r.familiarity>=25:reply="谢谢你还惦记着我。最近想"+String(p.goal)+"。"
		_message(s,id,reply,at,false)
		s.pending.erase(id);arrived.append({"id":id,"name":p.name,"text":reply})
	for item in s.posts:
		if not item.has("comment_due") or item.comment_due>at:continue
		var p:=Npc.get_(life,item.person)
		if p.is_empty() or not p.alive:item.erase("comment_due");continue
		if not _awake(p,at):item.comment_due=_next_awake(p,at);continue
		var r:=Npc.Book.impression(p,Npc.player_id(life))
		item.comment="看到啦，确实是我们一起经历的事。" if r.trust<55 or p.mood<35 else "这次一起度过的时间很开心，谢谢你记得。"
		item.erase("comment_due")
		arrived.append({"id":item.person,"name":p.name,"text":item.comment,"feed":true})
	return arrived
static func read(life,id:String)->void:
	for q in of(life).msgs:
		if q.id==id:q.read=true
static func unread(life,id:String)->int:
	return of(life).msgs.filter(func(q):return q.id==id and not q.read).size()
static func _append(rows:Array,q:Dictionary,n:int)->void:
	rows.append(q)
	while rows.size()>n:rows.pop_front()
## 只由真实相机成功保存图像后的回调进入。相册旧文件/修图副本不会伪称本次真实拍摄。
static func capture(life,path:String,at:int)->bool:
	if not _path(path) or not FileAccess.file_exists(path):return false
	var s:=of(life,true)
	if s.photos.any(func(q):return q.uid==path):return false
	_append(s.photos,{"uid":path,"path":path,"at":at},SOURCES)
	return true
static func memory(life,id:String,action:String,at:int)->bool:
	# 仅由实际共同行为完成后的控制器调用；再验稳定NPC账当天真实共同记忆。
	var p:=Npc.get_(life,id)
	var day:=floori(at/1440.0)
	if p.is_empty() or not known(life,id,day):return false
	var r:=Npc.Book.impression(p,Npc.player_id(life))
	if not r.memory.any(func(m):return m.day==day and m.event=="合作" and String(m.detail).ends_with(" · "+action)):return false
	var s:=of(life,true)
	var uid:="%d:%s:聚会"%[day,id]
	if s.memories.any(func(q):return q.uid==uid):return false
	_append(s.memories,{"uid":uid,"person":id,"name":p.name,"text":action.left(140),"at":at},SOURCES)
	return true
static func can_publish(life,uid:String,kind:String)->bool:
	if kind not in ["照片","聚会"]:return false
	var s:=of(life)
	if s.posts.any(func(q):return q.uid==uid):return false
	if kind=="照片" and not FileAccess.file_exists(uid):return false
	return s["photos" if kind=="照片" else "memories"].any(func(q):return q.uid==uid and not q.get("published",false))
static func publish(life,uid:String,kind:String,at:int)->bool:
	if not can_publish(life,uid,kind):return false
	var s:=of(life,true)
	for q in s["photos" if kind=="照片" else "memories"]:
		if q.uid!=uid:continue
		if q.at>at:return false
		q.published=true
		var item:Dictionary=q.duplicate(true)
		item.source_at=q.at
		item.kind=kind
		item.at=at
		if kind=="聚会" and s.contacts.has(item.person):
			var p:=Npc.get_(life,item.person)
			if not p.is_empty() and p.alive:
				var later:=at+30+posmod(hash([item.uid,at]),60)
				if p.health<45 or p.mood<35:later+=240
				item.comment_due=_next_awake(p,later)
		_append(s.posts,item,POSTS)
		return true
	return false
