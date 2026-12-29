extends "res://工具/住宅家具实测.gd"
func run()->void:
	if OS.get_environment("DREAM_TEST")!="1" or not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):quit(2);return
	if DisplayServer.get_name()!="headless":DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed;await frames(8)
	ui=current_scene.get_node("界面");phone=ui.phone;world=ui.travel;p=ui.player;home=world.house;ctrl=home.furniture
	ui.day_night.running=false;ui.day_night.hour=11
	world.arrange(true)
	var truck:Node3D=world.city.get_node("广场皮卡")
	var base:=truck.global_transform
	p.global_position=base*Vector3(-2,0,3.5)
	await frames(15)
	await photo("改后",base*Vector3(-6,2.1,5.5),base*Vector3(-.5,1,2))
	var k=phone.kite
	var a:Dictionary=phone.a
	var d:Dictionary=p.life.data
	check(not a.has("kite"),"旧档无需迁移")
	p.global_position=k.booth.to_global(Vector3(0,0,1.55))
	await frames(4)
	aim(k.counter.global_position+Vector3.UP)
	await frames(3)
	check(p.target==k.counter,"准星对准摊位")
	d.cash=17
	k.counter.use()
	check(d.cash==17 and not a.has("kite"),"余额不足")
	d.cash=300
	await bag_photo("背包前")
	k.counter.use();k.counter.use()
	check(d.cash==282 and a.get("kite")=="bag","重复购买只扣一次")
	await bag_photo("背包后")
	phone.execute("购纸鸢摆件")
	check(a.items.is_empty() and d.cash==282,"先放飞再买纪念品")
	p.global_position=truck.to_global(Vector3(-3.55,0,0))
	await frames(4)
	aim(k.tailgate.global_position+Vector3.UP*.31)
	await frames(3)
	check(p.target==k.tailgate,"准星对准皮卡尾门")
	k.tailgate.use()
	check(a.get("kite")=="truck" and k.cargo.visible and Profile.valid(a),"装车")
	await photo("装车",truck.to_global(Vector3(-3.85,3.28,1.7)),truck.to_global(Vector3(-1.26,1.11,0)))
	check(Saves.save_game(current_scene,ui.dream,world),"装车存档")
	var disk:=Saves.read_file(Saves.PATH)
	check(disk.get("life",{}).get("city",{}).get("kite")=="truck","读回车斗物权")
	k.tailgate.use()
	check(a.get("kite")=="bag" and not k.cargo.visible,"取回")
	var m=phone.city.meetups
	a.contacts[0]=5
	check(m.invite(0,"河畔营地"),"约朋友去营地")
	p.global_position=m.entry()
	await frames(5)
	m.meet(0)
	phone.city.friends[0].global_position=m.entry()
	p.global_position=k.reel.global_position+Vector3(0,0,-1.1)
	await frames(4)
	aim(k.reel.global_position+Vector3.UP)
	await frames(3)
	check(p.target==k.reel,"准星对准线轴")
	p.third_person=true
	p.look_to(PI,0)
	await frames(8)
	k.reel.use()
	check(k.wing.visible,"放线")
	k.tailgate.use()
	check(a.get("kite")=="bag","远程不能装车")
	var mood:float=d.needs[5]
	var energy:float=d.needs[3]
	for i in 40:
		p.global_position+=Vector3(0,0,.2)
		k._physics_process(.04)
	check(a.contacts[0]==5 and d.needs[5]==mood+8 and d.needs[3]==energy-2,"独自升空只结算需求")
	phone.city.friends[0].global_position=m.camp.to_global(Vector3(1,0,8))
	k._physics_process(.26)
	check(k.lift>4 and a.has("kite_day") and a.contacts[0]==7,"跑动升空并和朋友留下回忆")
	check(Profile.valid(a),"放飞后的档案有效")
	await photo("河畔",m.camp.to_global(Vector3(-3,1.8,14)),m.camp.to_global(Vector3(3,3.9,7)))
	k.lift=6.5
	k._physics_process(1)
	check(k.lift<6 and a.contacts[0]==7,"停步回落且不重复结算")
	p.global_position+=Vector3.RIGHT*30
	k._physics_process(.1)
	check(not k.wing.visible and not k.line.visible,"离开自动收线")
	p.global_position=m.trail_spot.global_position
	m.trail_spot.use()
	p.global_position=m.rest_spot.global_position
	phone.city.friends[0].global_position=m.camp.to_global(Vector3(5,0,12))
	m.rest_spot.use()
	var impression=preload("res://脚本/NPC人生账.gd").impression(phone.city.friend_profile(0),preload("res://脚本/NPC人生接入.gd").player_id(p.life))
	check(not m.active() and a.contacts[0]==17 and impression.memory.size()==2,"放纸鸢和散步分别记忆")
	var bad_save:=a.duplicate(true)
	bad_save.kite_friend_day+=1
	check(not Profile.valid(bad_save),"拒绝无效共同经历日期")
	p.third_person=false
	phone.execute("租")
	await walk_to(point(4,2.8))
	phone.execute("购纸鸢摆件")
	check(a.items.size()==1 and d.cash==168 and phone.city.decor.get_child_count()==1,"解锁后实际付费摆放")
	if a.items.size()==1:
		var at:Vector3=phone.city.decor.get_child(0).global_position
		await photo("摆件",p.eye(),at+Vector3.UP*.68)
		check(ctrl.begin(0),"摆件可拿起")
		ctrl.cancel()
	if DisplayServer.get_name()=="headless":
		# 沿真实步道跑第二次，检查输入、脚下碰撞、重复奖励和装车行驶。
		p.global_position=k.reel.global_position+Vector3(0,0,-1)
		p.velocity=Vector3.ZERO
		p.look_to(PI,0)
		await frames(8)
		k.reel.use()
		p.touch_keys[KEY_W]=1.0
		p.touch_keys[KEY_SHIFT]=1.0
		for i in 230:
			await physics_frame
			if k.lift>=4:break
		p.touch_keys.clear()
		check(k.wing.visible and k.lift>=4 and p.is_on_floor(),"真实按键跑动升空")
		p.global_position=truck.to_global(Vector3(-3.55,0,0))
		p.velocity=Vector3.ZERO
		await frames(5)
		k.tailgate.use()
		var start:=truck.position
		var cargo_at:Vector3=k.cargo.position
		truck.mount(p,false)
		p.touch_keys[KEY_W]=1.0
		await frames(55)
		p.touch_keys.clear()
		check(p.riding==truck and truck.position.distance_to(start)>.2 and k.cargo.visible and k.cargo.position==cargo_at,"皮卡实际行驶且纸鸢随车")
		print("皮卡移动距离 ",truck.position.distance_to(start))
	print("纸鸢专项 ",n," 项，失败 ",bad)
	quit(bad)
func bag_photo(title:String)->void:
	if DisplayServer.get_name()=="headless":return
	ui.show();ui.bag.toggle()
	for i in 4:await RenderingServer.frame_post_draw
	check(ui.bag.visible and root.get_texture().get_image().save_png("res://.godot/free/"+title+".png")==OK,title)
	ui.bag.close();ui.hide()

func photo(title:String,at:Vector3,to:Vector3)->void:
	if DisplayServer.get_name()=="headless":return
	var cam:=Camera3D.new()
	current_scene.add_child(cam)
	cam.look_at_from_position(at,to)
	cam.current=true;ui.hide()
	for i in 6:await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png("res://.godot/free/"+title+".png")==OK,title)
	cam.queue_free();p.cam.current=true
