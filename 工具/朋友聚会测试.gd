extends SceneTree
## DREAM_TEST=1 godot --headless --fixed-fps 60 --script res://工具/朋友聚会测试.gd
## DREAM_TEST=1 godot --windowed --resolution 1280x720 --script res://工具/朋友聚会测试.gd -- 实拍
const Book:=preload("res://脚本/手机账.gd")
const Npc:=preload("res://脚本/NPC人生接入.gd")
var ui
var phone
var city
var meetup
var p: Player
var failures:=0
func _initialize() -> void:
	if not OS.has_environment("DREAM_TEST"):quit(2);return
	run.call_deferred()
func check(ok:bool,words:String) -> void:
	print("通过 " if ok else "失败 ",words)
	if not ok:failures+=1
func frames(n:int) -> void:
	for i in n:await physics_frame
func aim(at:Vector3) -> void:
	var d:=(at-p.eye()).normalized()
	p.look_to(atan2(-d.x,-d.z),asin(d.y))
func put(at:Vector3) -> void:
	p.velocity=Vector3.ZERO;p.global_position=at;p.reset_physics_interpolation()
	await frames(12)
func target(spot:StaticBody3D,offset:Vector3) -> void:
	await put(spot.global_position+offset)
	aim(spot.get_child(0).global_position)
	await frames(6)
	check(p.target==spot,"实体准星 "+spot.prompt())
	if p.target==spot:spot.use()
	await frames(3)
func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await frames(3)
	ui=current_scene.get_node("界面")
	phone=ui.phone;city=phone.city;meetup=city.meetups;p=ui.player
	ui.day_night.running=false
	ui.day_night.hour=18
	ui.travel.arrange(true)
	await frames(20)
	p.life.data.cash=100
	p.life.data.enabled=true
	city.a.contacts[0]=5
	phone.person=0
	var d:Dictionary=p.life.data
	var old:=Book.fresh()
	check(Book.valid(old),"旧手机账兼容")
	phone.execute("约望山路")
	check(meetup.active() and meetup.state().stage==0 and d.cash==100,"手机只确认约定不收费")
	phone.execute("赴约")
	check(meetup.state().stage==0 and d.cash==100,"旧快捷键不能直接结算")
	check(Book.valid(Book.of(d)),"预约保存结构合法")
	await put(meetup.entry()+Vector3(0,0,-2))
	await frames(16)
	var f:Node3D=city.friends[0]
	var s:StaticBody3D
	for ch in f.get_children():
		if ch is StaticBody3D:s=ch
	check(s!=null,"实际到场朋友本人")
	if s:await target(s,Vector3(0,0,-2))
	check(meetup.state().stage==1,"当面见面")
	meetup.eat()
	check(d.cash==100 and meetup.state().stage==1,"未下单不能结算")
	await frames(250)
	await target(meetup.order_spot,Vector3(-1.3,-.45,0))
	check(d.cash==72 and meetup.state().stage==2 and meetup.plates.visible,"实体柜台扣款一次，两份菜出现")
	if "实拍" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.godot/朋友聚会实拍"))
		await put(meetup.dinner.to_global(Vector3(-6,.1,-3)))
		aim(meetup.dinner.to_global(Vector3(-2,1,0)))
		await frames(80)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/朋友聚会实拍/双份餐.png")
	meetup.order()
	check(d.cash==72,"重复点餐不扣款")
	var prev:=p.global_position
	aim(prev+Vector3(-4,1.6,0))
	p.touch_keys[KEY_W]=1.0
	await frames(32)
	p.touch_keys.erase(KEY_W)
	check(p.global_position.distance_to(prev)>.65,"聚会中可自由实际步行")
	# 离开实际场所，不能提前获得共同活动收益。
	await put(meetup.entry()+Vector3(-18,.2,0))
	var before:int=city.a.contacts[0]
	meetup.eat()
	check(city.a.contacts[0]==before and meetup.active(),"自由离开，不远程完成")
	var save:=Book.of(d).duplicate(true)
	d.phone=save
	check(Book.valid(save) and meetup.state().stage==2 and d.cash==72,"保存恢复已付款阶段")
	await frames(350)
	await target(meetup.eat_spot,Vector3(-1.5,-.81,0))
	check(meetup.state().get("bites",0)==1 and city.a.contacts[0]==before,"第一口实际吃饭，不提前结算")
	await frames(3)
	meetup.eat_spot.use()
	await frames(3)
	meetup.eat_spot.use()
	check(not meetup.active() and city.a.contacts[0]==before+10 and d.cash==72,"到桌边真实吃饭完成")
	var r:=Npc.Book.impression(city.friend_profile(0),Npc.player_id(p.life))
	check(r.memory.any(func(m):return m.event=="合作" and "夜市吃饭" in m.detail),"共同记忆写入稳定身份")
	meetup.eat()
	check(city.a.contacts[0]==before+10,"完成后不能重复奖励")
	# 次日营地，另一朋友，完成实际共同步行路线。
	ui.day_night.date+=1;ui.day_night.hour=10
	city.a.contacts[1]=5
	phone.person=1;phone.execute("约河畔营地")
	await put(meetup.entry()+Vector3(0,0,-2))
	await frames(16)
	f=city.friends[1];s=null
	for ch in f.get_children():
		if ch is StaticBody3D:s=ch
	if s:await target(s,Vector3(0,0,-2))
	check(meetup.state().get("stage",-1)==1,"营地实地见面")
	await frames(360)
	await target(meetup.trail_spot,Vector3(0,-.82,-1.5))
	check(meetup.state().get("stage",-1)==2,"共同走到观景标")
	await frames(250)
	await target(meetup.rest_spot,Vector3(-1.5,-.81,0))
	check(not meetup.active() and d.cash==72 and city.a.contacts[1]==15,"共同休憩完成，无虚构扣款")
	r=Npc.Book.impression(city.friend_profile(1),Npc.player_id(p.life))
	check(r.memory.any(func(m):return m.event=="合作" and "结伴河边" in m.detail),"营地共同记忆")
	ui.day_night.hour=11
	check(meetup.invite(1,"河畔营地"),"再次安排约定")
	ui.day_night.hour=19
	await frames(5)
	check(not meetup.active() and not Book.of(d).has("meetup"),"到期清理约定，玩家不锁定")
	if "实拍" in OS.get_cmdline_user_args():
		if DisplayServer.get_name()=="headless":quit(2);return
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.godot/朋友聚会实拍"))
		ui.day_night.hour=10
		await put(meetup.camp.to_global(Vector3(-2,.1,9)))
		aim(meetup.rest_spot.global_position)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/朋友聚会实拍/营地.png")
		ui.day_night.hour=18
		await put(meetup.dinner.to_global(Vector3(-7,.1,-3)))
		aim(meetup.dinner.to_global(Vector3(-2,1,0)))
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/朋友聚会实拍/夜市.png")
	print("聚会测试失败数 ",failures)
	quit(failures)
