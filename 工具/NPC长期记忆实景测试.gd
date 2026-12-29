extends "res://工具/校园成长实地测试.gd"
## NPC-01: 真正在原初中活动角交换练习本；32条后续问候/跨年作为测试夹具。
const Npc:=preload("res://脚本/NPC人生接入.gd")
const Ledger:=preload("res://脚本/NPC人生账.gd")
const Save:=preload("res://脚本/生存.gd")
var baseline:bool="改前" in OS.get_cmdline_user_args()
func picture(n:String)->void:
	if DisplayServer.get_name()=="headless":return
	for i in 5:await RenderingServer.frame_post_draw
	var f: String="res://.godot/test/npc-01/"+("改前" if baseline else "改后")+n+".png"
	var err:=root.get_texture().get_image().save_png(f)
	check(err==OK,"实际窗口照片 "+f)
func run():
	if OS.get_environment("DREAM_TEST")!="1" or not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):quit(2);return
	seed(739);change_scene_to_file("res://场景/主场景.tscn");await scene_changed;await frames(8)
	ui=current_scene.get_node("界面");p=ui.player;travel=ui.travel;life=ui.life_story
	travel.arrange(true);ui.day_night.running=false
	var day:=DayNight.day_of(2026,10,14)
	await select_age(14,day)
	var s:Dictionary=life.s
	await put(c.room.to_global(c.seats[c.my_seat]+Vector3(0,.1,.75)))
	for i in 500:
		if not c.mates.is_empty():break
		await physics_frame
	check(not c.mates.is_empty(),"真实同学存在")
	if c.mates.is_empty():quit(1);return
	var m:Array=c.mates[0]
	await put(m[0].global_position+Vector3(0,.12,1));m[3].use()
	await put(e.nodes["同学互助"].global_position+Vector3(0,.12,1.0));await frames(240)
	check(is_instance_valid(e.peer_actor),"同一名真实同学来到活动角")
	await use("同学互助");await card("同学互助",0);await frames(110);await card("同学互助",1);await card("同学互助",2)
	check(B.count(s,"初中好友互助")==1,"本人实际完成互助")
	var person:=Npc.mate(p.life,s,m[1],String(c.get_parent().name),day)
	var who:=Npc.player_id(p.life);var id:String=person.id
	var found:Dictionary={}
	for row in Ledger.impression(person,who).memory:
		if String(row.detail).contains("真实同学互助"):found=row
	check(not found.is_empty(),"实际校园互助写入NPC记忆")
	if found.is_empty():quit(1);return
	await picture("校园互助")
	for i in range(1,33):Ledger.interaction(person,who,day+i,"问候","校园 · 日常问候","fixture-wave-%d"%i)
	check(Ledger.impression(person,who).memory.size()==32 and not Ledger.impression(person,who).memory.any(func(row):return row.id==found.id),"近期记忆已淘汰")
	var data:Dictionary=bytes_to_var(var_to_bytes(p.life.data))
	check(Save.valid(data),"完整游戏存档有效")
	p.life.restore({"life":data});person=Npc.get_(p.life,id);s=p.life.data.story
	var future:=day+8*365;s.last=future-1;s.track="工作";ui.day_night.date=future;ui.day_night.hour=17.5
	life._restored();p.life.sync_npcs(future)
	var rw=life.reunion_world
	await put(rw.to_global(rw.stay())+Vector3(0,.12,1))
	for i in 360:
		if is_instance_valid(rw.visitor) and rw.visitor_id==id and rw.visitor.position.distance_to(rw.stay())<.1:break
		await physics_frame
	check(is_instance_valid(rw.visitor) and rw.visitor_id==id,"跨八年相同身份真实广场相见")
	if not is_instance_valid(rw.visitor):quit(1);return
	p.global_position=rw.visitor.global_position+Vector3(0,.12,1.8);p.velocity=Vector3.ZERO
	await aim(rw.spot.global_position+Vector3.UP*1.2);p._find_target()
	check(p.target==rw.spot,"实体可瞄准旧同学")
	if p.target!=rw.spot:quit(1);return
	p.target.use()
	var line:String=ui.get_node("地名").text
	print("REUNION ",id," | ",line)
	await picture("广场重逢")
	if baseline:
		check(not line.contains("交换练习本"),"改前重逢未能引用已经被淘汰的互助")
	else:
		check(line.contains("交换练习本"),"重逢从关键往事引用真实互助")
	if not baseline:
		check(Ledger.key_memories(Npc.get_(p.life,id),who).any(func(row):return String(row.detail).contains("真实同学互助")),"跨年重逢保留校内原任务记录")
		ui.phone.open();ui.phone.go("人物名录");ui.phone.tap("档"+id)
		check(ui.phone.page=="人物档案" and ui.phone.rows.any(func(row):return String(row.get("text","")).contains("关键往事")) and ui.phone.rows.any(func(row):return String(row.get("text","")).contains("真实同学互助")),"手机本人档案能查到该关键往事")
		if DisplayServer.get_name()!="headless":
			var screen=ui.phone.screen
			screen.settle()
			var y:=8.0
			for i in ui.phone.rows.size():
				var row:Dictionary=ui.phone.rows[i]
				if String(row.get("text","")).contains("关键往事"):break
				y+=screen._row(null,row,y,i)
			screen.scroll=maxf(0,y-12);screen.list.queue_redraw()
			await picture("人物档案关键往事")
		ui.phone.close()
	check(Save.valid(p.life.data),"重逢后完整存档有效")
	print("NPC-01 WORLD failures ",fail_n)
	quit(1 if fail_n else 0)
