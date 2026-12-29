extends SceneTree
const Story:=preload("res://脚本/人生档案.gd")
const L:=preload("res://脚本/校园约定账.gd")
const Npc:=preload("res://脚本/NPC人生接入.gd")
const Save:=preload("res://脚本/生存.gd")
const Flow:=preload("res://脚本/人生时间.gd")
var ui
var p:Player
var world:Travel
var life
var c
var promise
var base:Dictionary
var day:int
var pass_n:=0
var fail_n:=0
var photo_only:bool="实拍" in OS.get_cmdline_user_args() or "手册实拍" in OS.get_cmdline_user_args() or "交付快验" in OS.get_cmdline_user_args()
func _initialize():
	run.call_deferred()
	create_timer(480.0).timeout.connect(func():print("TEST TIMEOUT");quit(99))
func check(ok:bool,msg:String)->bool:
	print("PASS " if ok else "FAIL ",msg)
	if ok:pass_n+=1
	else:fail_n+=1
	return ok
func frames(n:int)->void:
	for i in n:await physics_frame
	for i in 3:await process_frame
func put(at:Vector3)->void:
	p.global_position=at;p.velocity=Vector3.ZERO;world._surround(true);await frames(5)
func hit(spot_:StaticBody3D,floor_y:float,title:String)->bool:
	if not is_instance_valid(spot_):return check(false,title+"不存在")
	var shape:CollisionShape3D=spot_.get_child(0)
	var height:float=shape.shape.size.y*spot_.global_basis.y.length()
	for radius in [1.35,1.85,2.25]:
		for i in 8:
			var a:=float(i)*TAU/8
			var at:=spot_.global_position+Vector3(cos(a)*radius,0,sin(a)*radius)
			at.y=floor_y+.12
			await put(at)
			for high in [.28,.0]:
				var vec:Vector3=(shape.global_position+Vector3.UP*height*high-p.eye()).normalized()
				p.look_to(atan2(-vec.x,-vec.z),asin(vec.y));await frames(3);p._find_target()
				if p.target==spot_:
					check(true,title+"可准星操作");p.target.use();await frames(3);return true
	print("MISS ",title," at ",spot_.global_position," layer ",spot_.collision_layer," hit ",p.target," ray ",p.ray.get_collider()," pos ",p.global_position)
	return check(false,title+"可准星操作")
func photograph(title:String)->void:
	if DisplayServer.get_name()=="headless":return
	for i in 5:await RenderingServer.frame_post_draw
	var path:="res://.godot/test/campus-promise/"+title+".png"
	check(root.get_texture().get_image().save_png(path)==OK,"实际画面 "+title)
func mate()->Array:
	var chosen:Array=c.deskmate()
	if chosen.is_empty() and not c.mates.is_empty():chosen=c.mates[0]
	return chosen
func meet()->bool:
	var m:=mate()
	if m.is_empty():return check(false,"实际同桌不存在")
	return await hit(m[3],c.room.global_position.y,"实际同学")
func go_lab()->bool:
	return await hit(promise.pickup_point,promise.lab.global_position.y,"原106通用技术教室手册")
func answer(i:int)->bool:
	if not ui.asks.asking():return check(false,"实体面谈出现选项")
	check(true,"有现场可选择的回复")
	ui.asks.key(KEY_1+i);await frames(4);return true
func set_scene(hour:float=16.0):
	ui.day_night.date=day;ui.day_night.hour=hour
	p.life.restore({"life":base.duplicate(true)});life._restored()
	c=life.classroom;promise=life.promise
	c._dismiss();c._built_for="";c.refresh()
	await put(c.room.to_global(Vector3(4.75,.1,-10.5)))
	for i in 650:
		if c.mates.size()==31 and c.period<0:break
		await physics_frame
	check(c.enabled and c.high and c.mates.size()==31,"真实高中31名同学")
func npc_profile()->Dictionary:
	var r:=L.data(life.s)
	return Npc.get_(p.life,r.npc)
func memory()->Dictionary:
	var r:=L.data(life.s)
	if r.is_empty():return {}
	return Npc.Book.impression(npc_profile(),Npc.player_id(p.life)).outcomes.get(r.id,{})
func accept_now()->bool:
	if not await meet():return false
	if not await answer(0):return false
	return check(L.data(life.s).get("state","")==L.ACCEPTED,"实际接受创建唯一约定")
func return_now()->bool:
	if not await meet():return false
	return await answer(0)
func reunion(expected:String,title:String)->void:
	var r:Dictionary=L.data(life.s).duplicate(true)
	var future:=day+8*365
	life.s.last=future-1;life.s.track="待业";life.s.track_start=future;life.s.job="";life.s.income=0
	ui.day_night.date=future;ui.day_night.hour=17.6;life._restored();p.life.sync_npcs(future)
	var rw=life.reunion_world
	await put(rw.to_global(rw.stay())+Vector3(0,.12,1.7))
	for i in 420:
		if is_instance_valid(rw.visitor) and rw.visitor.position.distance_to(rw.stay())<.12:break
		await physics_frame
	if not check(is_instance_valid(rw.visitor) and rw.visitor_id==r.npc,"八年后同一人实体重逢 "+title):return
	if not await hit(rw.spot,rw.visitor.global_position.y-.12,"广场旧同学"):return
	var line:String=ui.get_node("地名").text
	print("REUNION ",title," | ",line)
	check(line.contains(expected),"重逢引用真实结果 "+title)
	await photograph(title)
	var clue:Node3D=promise.nearby_vacancy(rw.visitor,Npc.get_(p.life,r.npc))
	if r.state==L.HONORED:
		check(is_instance_valid(clue) and ui.asks.asking(),"守约路线发现实际公开招工线索")
		var cash:int=p.life.data.cash
		if ui.asks.asking():
			await photograph("守约同学引见真实招聘")
			await answer(0)
			check(p.life.data.cash==cash and life.s.job.is_empty(),"只有标记招工点，不直接发钱录用")
	else:
		check(clue==null and not ui.asks.asking(),"失约路线不出现私人介绍，公共求职仍在")
	check(Save.valid(p.life.data),"成年实际存档有效 "+title)
func run()->void:
	if OS.get_environment("DREAM_TEST")!="1" or not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):quit(2);return
	seed(522);change_scene_to_file("res://场景/主场景.tscn");await scene_changed;await frames(8)
	ui=current_scene.get_node("界面");p=ui.player;world=ui.travel;life=ui.life_story;world.arrange(true);ui.day_night.running=false
	day=DayNight.day_of(2026,10,14);ui.day_night.date=day;ui.day_night.hour=16.0
	var s:=Story.born(522,day-16*365-31);s.track="高中";s.track_start=day-365;s.edu="初中";s.last=day-1
	var rng:=RandomNumberGenerator.new();rng.seed=522;Story.new_class(s,rng,true,31)
	p.life.data.story=s;p.life.data.enabled=true;Flow.choose(s,Flow.PROGRESS,30)
	life._restored();await frames(8)
	promise=life.promise
	if not check(is_instance_valid(promise.lab) and is_instance_valid(promise.lab_label) and promise.lab_label.text.contains("通用技术教室") and promise.lab.get_parent().name=="南教学楼","实际南教学楼106通用技术教室存在"):quit(1);return
	base=bytes_to_var(var_to_bytes(p.life.data))
	check(Save.valid(base),"无任务旧档仍有效")
	if not photo_only:
		await set_scene()
		if not await meet():quit(1);return
		check(ui.asks.asking() and L.data(life.s).is_empty() and not p.locked,"未答应前没有任务，自由行动")
		await put(c.room.to_global(Vector3(4.4,.1,6)));await frames(15)
		check(not ui.asks.asking() and L.data(life.s).is_empty(),"直接走开不算失约")
		if not await meet():quit(1);return
		var mp:=Npc.mate(p.life,life.s,mate()[1],String(c.get_parent().name),day)
		var bef:=Npc.Book.impression(mp,Npc.player_id(p.life))
		await answer(1)
		check(L.data(life.s).is_empty() and life.s.get(L.REFUSED,false) and Npc.Book.impression(mp,Npc.player_id(p.life))==bef,"婉拒不创建任务，也不扣印象")
	await set_scene()
	if not await accept_now():quit(1);return
	await photograph("接下约定")
	var identity:String=L.data(life.s).npc
	check(Save.valid(p.life.data),"接受后完整存档结构有效")
	var appointment_day:int=ui.day_night.date
	await life.pass_days()
	check(ui.day_night.date==appointment_day and L.data(life.s).state==L.ACCEPTED,"同日重要约定暂停月推进，不自动失约")
	if not await go_lab():quit(1);return
	check(promise.carry.thing==promise.handbook and p.spare==promise.carry and L.data(life.s).item=="手中","真正拿到唯一实物")
	await photograph("实训室拿到手册")
	if "手册实拍" in OS.get_cmdline_user_args():quit(1 if fail_n else 0);return
	var date_before:int=ui.day_night.date
	await life.pass_days()
	check(ui.day_night.date==date_before and p.spare==promise.carry,"手持手册时月推进不吞物件")
	var held:Dictionary=bytes_to_var(var_to_bytes(p.life.data))
	check(Save.valid(held),"手持存档可检查")
	p.life.restore({"life":held});life._restored();await frames(7)
	check(p.spare==promise.carry and promise.carry.thing==promise.handbook and L.data(life.s).item=="手中","读档复用同一实体手册")
	# 同一高中的同学仍是同一人；从南楼步行到教室的测试定位只用于缩短跑图。
	if not await return_now():quit(1);return
	check(L.data(life.s).state==L.HONORED and L.data(life.s).npc==identity and L.data(life.s).item=="已归还" and p.spare!=promise.carry,"原同学当面交付且双手释放")
	check(memory().get("event","")=="帮助" and L.data(life.s).memory_done,"守约任务终态和真实记忆一致")
	check(ui.atlas.destination not in ["高中教室 · 归还手册","南教学楼106 · 实训手册"],"交付后只清理本任务导航")
	var snapshot:=npc_profile().duplicate(true);promise._sync_clock();promise._sync_memory()
	check(snapshot==npc_profile(),"重复恢复不加分")
	await photograph("守约归还")
	check(Save.valid(p.life.data),"守约完整存档有效")
	var bad:Dictionary=p.life.data.duplicate(true)
	var r:Dictionary=L.data(life.s);bad.npc_lives.people[r.npc].players[Npc.player_id(p.life)].outcomes.erase(r.id)
	check(not Save.valid(bad),"丢失已写好的原任务记录被校验拒绝")
	# 两种恢复窗口：物品/终态已写、记忆未写；以及记忆已写、完成标记未写。
	var completed:Dictionary=p.life.data.duplicate(true)
	var pending:Dictionary=held.duplicate(true)
	pending.story.campus_promise=r.duplicate(true);pending.story.campus_promise.memory_done=false
	check(Save.valid(pending),"物件归还后记忆待写的可恢复档有效")
	p.life.restore({"life":pending});life._restored();await frames(5)
	check(memory().get("event","")=="帮助" and L.data(life.s).memory_done and Save.valid(p.life.data),"恢复原任务编号补记一次")
	var marked:Dictionary=completed.duplicate(true);marked.story.campus_promise.memory_done=false
	var score_before:Dictionary=marked.npc_lives.people[r.npc].duplicate(true)
	p.life.restore({"life":marked});life._restored();await frames(5)
	check(L.data(life.s).memory_done and score_before==npc_profile(),"记忆已写标记未写时恢复不重新加分")
	ui.atlas.navigate(ui.atlas.here+Vector2(50,0),"自选路标测试")
	promise._refresh_view()
	check(ui.atlas.destination=="自选路标测试","任务完成不擦掉玩家另选的目的地")
	ui.atlas.clear()
	if "交付快验" in OS.get_cmdline_user_args():
		print("CAMPUS HANDOVER ",pass_n," passed / ",fail_n," failed");quit(1 if fail_n else 0);return
	await reunion("按时把它送回来了","守约成年重逢")
	if not photo_only:
		await set_scene()
		if not await accept_now():quit(1);return
		if not await meet():quit(1);return
		await answer(0)
		var new_due:int=L.data(life.s).due
		check(L.data(life.s).rescheduled and new_due>L.at(day,17),"真实同学提前接受改约")
		ui.day_night.hour=17.2;await frames(8)
		check(L.data(life.s).state==L.ACCEPTED and memory().is_empty(),"已改约的原截止不产生失约")
		var tomorrow:=int(new_due/1440)
		life.s.last=tomorrow-1;ui.day_night.date=tomorrow;ui.day_night.hour=7.7;await frames(10)
		if not await go_lab():quit(1);return
		if not await return_now():quit(1);return
		check(L.data(life.s).state==L.HONORED and L.data(life.s).rescheduled and memory().get("event","")=="帮助","实际新约定守约且只记录一个终态")
		await photograph("改约次日归还")
	await set_scene()
	if not await accept_now():quit(1);return
	ui.day_night.hour=17.2;await frames(10)
	check(L.data(life.s).state==L.MISSED and memory().get("event","")=="失约" and L.data(life.s).memory_done,"真实世界时钟到期自动记录失约")
	var missed:Dictionary=bytes_to_var(var_to_bytes(p.life.data));var original_mem:=memory().duplicate(true)
	p.life.restore({"life":missed});life._restored();await frames(10)
	check(memory()==original_mem and Save.valid(p.life.data),"失约读档不重复结算")
	if not await go_lab():quit(1);return
	if not await return_now():quit(1);return
	check(L.data(life.s).state==L.MISSED and L.data(life.s).item=="已归还" and memory()==original_mem,"逾期补交不抹掉失约记忆")
	if not await meet():quit(1);return
	await answer(0)
	check(L.data(life.s).apologized and memory()==original_mem,"同学当面道歉一次且不重复结算")
	await photograph("失约后补交道歉")
	await reunion("没按时来，我还记得","失约成年重逢")
	print("CAMPUS PROMISE WORLD ",pass_n," passed / ",fail_n," failed")
	quit(1 if fail_n else 0)
