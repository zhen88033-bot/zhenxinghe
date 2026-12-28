extends SceneTree
## DREAM_TEST=1 godot --headless --script res://工具/社交账测试.gd
const S:=preload("res://脚本/社交账.gd")
const Npc:=preload("res://脚本/NPC人生接入.gd")
const Book:=preload("res://脚本/手机账.gd")
class Life:
	var data:Dictionary={}
var fails:=0
func check(ok:bool,word:String)->void:
	print("通过 " if ok else "失败 ",word)
	if not ok:fails+=1
func _initialize()->void:
	if not OS.has_environment("DREAM_TEST"):quit(2);return
	var life:=Life.new()
	var day:=20000
	var at:=day*1440+23*60
	var a:=Npc.ensure(life,"npc:01",{"name":"同名","age":25},day)
	var b:=Npc.ensure(life,"npc:02",{"name":"同名","age":27},day)
	check(not S.register(life,a.id,day) and not S.send(life,a.id,at),"仅名录知道，不可陌生人私聊")
	Npc.encounter(life,b,day,"手机通讯","虚拟问候")
	check(not S.register(life,b.id,day),"纯手机记忆不算真实见面")
	Npc.encounter(life,a,day,"广场","当面聊天")
	Npc.encounter(life,b,day,"学校","当面见面","同学","问候")
	check(S.register(life,a.id,day) and S.register(life,b.id,day),"真实相识后可建立联系")
	check(S.of(life).contacts.size()==2,"同名不同ID隔离")
	var before:=Npc.Book.impression(a,Npc.player_id(life))
	a.habits.rise=7;a.habits.sleep=22
	check(S.send(life,a.id,at),"睡眠时可留言")
	var due:int=S.of(life).pending[a.id].due
	check(due>at and due>=(day+1)*1440+7*60,"休息时间延迟至清醒")
	check(not S.send(life,a.id,at) and S.of(life).msgs.size()==1,"重复发消息不能刷屏")
	check(S.advance(life,at+3).is_empty(),"不会立即回复")
	check(S.advance(life,due).size()==1 and S.unread(life,a.id)==1 and S.unread(life,b.id)==0,"仅原稳定身份回复")
	check(S.advance(life,due+3).is_empty(),"读档/重复时间推进不会重复回复")
	check(Npc.Book.impression(a,Npc.player_id(life))==before,"手机问候不增加印象")
	b.health=30
	var midday:=day*1440+12*60
	check(S.send(life,b.id,midday) and S.of(life).pending[b.id].due>=midday+260,"身体不好时更晚回复")
	b.alive=false
	var b_due:int=S.of(life).pending[b.id].due
	check(S.advance(life,b_due).is_empty() and not S.of(life).pending.has(b.id),"离世角色不伪造远程回复")
	S.read(life,a.id)
	check(S.unread(life,a.id)==0,"阅读状态归属稳定ID")
	check(not S.memory(life,a.id,"虚构野餐",at),"拒绝凭空共同经历")
	Npc.encounter(life,a,day,"河畔营地","真实共同野餐","朋友","合作")
	check(S.memory(life,a.id,"真实共同野餐",at),"真实共同活动结果进入分享候选")
	var uid:String=S.of(life).memories[0].uid
	check(S.publish(life,uid,"聚会",at) and not S.publish(life,uid,"聚会",at),"主动发布实际经历且不可重复")
	var post:Dictionary=S.of(life).posts[0]
	check(post.has("comment_due") and not post.has("comment"),"共同参与者评论需等待清醒时间")
	var comment_due:int=post.comment_due
	check(S.advance(life,comment_due).any(func(q):return q.get("feed",false) and q.id==a.id) and post.has("comment"),"真实共同参与者的延迟评论")
	check(S.advance(life,comment_due+1).is_empty(),"评论不重复且无虚构角色")
	var remembered:Array=S.of(life).posts.duplicate(true)
	S.of(life).posts.clear()
	check(not S.publish(life,uid,"聚会",at),"有界时间线滚出旧发布也不能反复刷同一经历")
	S.of(life).posts=remembered
	check(not S.capture(life,"user://星河_123456789123456789.jpg",at) and not S.publish(life,"user://星河_123456789123456789.jpg","照片",at),"缺失照片不能发布")
	check(not S.capture(life,"user://../星河_1.jpg",at),"拒绝路径伪装")
	check(Book.valid(life.data.phone),"手机账可持久化")
	var saved:Dictionary=life.data.duplicate(true)
	var reloaded:=Life.new();reloaded.data=saved
	check(Book.valid(reloaded.data.phone) and S.of(reloaded).posts.size()==1,"读档恢复朋友圈")
	var bad:Dictionary=saved.phone.duplicate(true);bad.social.pending[a.id]={"at":1,"due":0}
	check(not Book.valid(bad),"拒绝无效回复计划")
	bad=saved.phone.duplicate(true);bad.social.posts.append({"uid":"user://伪图.jpg","path":"user://伪图.jpg","kind":"照片","at":at})
	check(not Book.valid(bad),"拒绝不合法图片路径")
	check(Book.valid(Book.fresh()),"旧档兼容")
	print("社交账失败数 ",fails);quit(fails)
