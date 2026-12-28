extends SceneTree
## DREAM_TEST=1 godot --headless --fixed-fps 60 --script res://工具/真实朋友圈测试.gd
## DREAM_TEST=1 godot --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/真实朋友圈测试.gd -- 实拍
const S:=preload("res://脚本/社交账.gd")
const Book:=preload("res://脚本/手机账.gd")
const Npc:=preload("res://脚本/NPC人生接入.gd")
var ui
var phone
var p:Player
var fails:=0
func _initialize()->void:
	if not OS.has_environment("DREAM_TEST"):quit(2);return
	run.call_deferred()
func check(ok:bool,words:String)->void:
	print("通过 " if ok else "失败 ",words)
	if not ok:fails+=1
func frames(n:int)->void:
	for i in n:await physics_frame
func aim(at:Vector3)->void:
	var d:=(at-p.eye()).normalized();p.look_to(atan2(-d.x,-d.z),asin(d.y))
func put(at:Vector3)->void:
	p.velocity=Vector3.ZERO;p.global_position=at;p.reset_physics_interpolation()
	await frames(12)
func mouse(at:Vector2,down:bool)->void:
	var e:=InputEventMouseButton.new();e.position=at;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
	root.push_input(e,true)
func click(code:String)->bool:
	phone.screen.settle()
	for i in 3:await process_frame
	for q in phone.screen.hits:
		if q[1]!=code or not q[3].is_visible_in_tree():continue
		var at:Vector2=q[0].get_center()
		if q[3]==phone.screen.list:
			# 可滚动区域定位到真实当下按钮，把它滚入屏幕。
			phone.screen.scroll=clampf(at.y-160,0,maxf(0,phone.screen.tall-phone.screen.list.size.y))
			at+=phone.screen.list.position-Vector2(0,phone.screen.scroll)
		var screen_at:Vector2=phone._at(at/phone.screen.size)
		mouse(screen_at,true);await process_frame;mouse(screen_at,false);await frames(4)
		return true
	check(false,"屏幕存在 "+code);return false
func target(spot:StaticBody3D,offset:Vector3)->void:
	await put(spot.global_position+offset)
	aim(spot.get_child(0).global_position)
	await frames(6)
	check(p.target==spot,"实际准星 "+spot.prompt())
	if p.target==spot:spot.use()
	await frames(3)
func capture(title:String)->void:
	if DisplayServer.get_name()=="headless":return
	await frames(24);await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.godot/真实朋友圈实拍"))
	root.get_texture().get_image().save_png("res://.godot/真实朋友圈实拍/"+title+".png")
func run()->void:
	change_scene_to_file("res://场景/主场景.tscn");await scene_changed;await frames(3)
	ui=current_scene.get_node("界面");phone=ui.phone;p=ui.player
	ui.day_night.running=false;ui.day_night.hour=11
	ui.travel.arrange(true);await frames(20)
	var city=phone.city
	var id:="城市熟人:0"
	check(not S.register(p.life,id,ui.day_night.date),"陌生人不可通过名录直接私聊")
	var friend:Node3D=city.friends[0]
	var spot:StaticBody3D
	for c in friend.get_children():
		if c is StaticBody3D:spot=c
	if spot:await target(spot,Vector3(0,0,-1.7))
	check(S.known(p.life,id,ui.day_night.date),"真实当面相识")
	phone.open();await frames(90)
	await click("页朋友")
	await click("页现实联系人")
	await click("联"+id)
	check(phone.page=="现实聊天" and phone.social_id==id and S.of(p.life).contacts.has(id),"实际手机点击稳定联系人")
	await click("社问候")
	var s:=S.of(p.life)
	check(s.pending.has(id) and s.msgs.size()==1 and s.msgs[0].me,"问候不是即刻自动回复")
	check(not S.send(p.life,id,phone.minutes()),"同日重复问候被拦截")
	var before:=Npc.Book.impression(city.friend_profile(0),Npc.player_id(p.life))
	var prev:=p.global_position
	p.touch_keys[KEY_W]=1.0;await frames(25);p.touch_keys.erase(KEY_W)
	check(p.global_position.distance_to(prev)>.45,"发消息过程中可实际走动")
	var due:int=s.pending[id].due
	ui.day_night.date=floori(due/1440.0);ui.day_night.hour=float(posmod(due,1440))/60.0+.02
	await frames(12)
	check(s.msgs.size()==2 and not s.msgs[-1].me and s.msgs[-1].id==id,"真实游戏时间到达后才回复")
	check(Npc.Book.impression(city.friend_profile(0),Npc.player_id(p.life))==before,"远程问候不刷关系")
	await capture("现实聊天")
	phone.close()
	# 已有亲友关系实测夹具：约定仅能从现实开放地点完成。
	city.a.contacts[0]=5
	ui.day_night.hour=18
	check(city.meetups.invite(0,"望山路"),"真实聚会预约")
	var m=city.meetups
	await put(m.entry()+Vector3(0,0,-1.8));await frames(16)
	await target(spot,Vector3(0,0,-1.7))
	await frames(250)
	await target(m.order_spot,Vector3(-1.3,-.45,0))
	await frames(320)
	await target(m.eat_spot,Vector3(-1.5,-.81,0))
	m.eat_spot.use();await frames(4);m.eat_spot.use();await frames(4)
	check(not m.active() and s.memories.size()==1,"实际三口聚餐完成，才产生分享候选")
	var uid:String=s.memories[0].uid if not s.memories.is_empty() else ""
	phone.open();await frames(90)
	await click("页朋友");await click("页朋友圈")
	await click("忆"+uid)
	check(s.posts.size()==1 and s.posts[0].kind=="聚会","真实共同活动可发布")
	check(not S.publish(p.life,uid,"聚会",phone.minutes()),"重复分享被拦截")
	await capture("朋友圈_共同经历")
	phone.close()
	await put(m.dinner.to_global(Vector3(-6,.1,-3)))
	aim(m.dinner.to_global(Vector3(-2,1,0)))
	phone.open();await frames(90);await click("页相机")
	var count:int=s.photos.size()
	# 真相机函数捕获实际游戏画面，只在成功真实写盘后登记来源。
	phone.photo()
	await frames(100)
	if DisplayServer.get_name()=="headless":
		check(s.photos.size()==count,"无图形环境不会假造或登记照片")
	else:
		check(s.photos.size()==count+1 and FileAccess.file_exists(s.photos[-1].path),"实际相机保存真实图像原件")
		phone.main_page();await click("页相册")
		await click("图0");await click("社分享照片")
		check(s.posts.size()==2 and s.posts[-1].kind=="照片","从真实相册照片点击发布")
		phone.main_page();await click("页朋友");await click("页朋友圈")
		await capture("朋友圈_照片")
	check(not S.publish(p.life,"user://星河_123456789123456789.jpg","照片",phone.minutes()),"不能凭空发布照片")
	if not s.posts.is_empty():
		var post:Dictionary=s.posts[0]
		check(post.has("comment_due") and not post.has("comment"),"共同聚会参与者尚未即时评论")
		if post.has("comment_due"):
			var comment_due:int=post.comment_due
			ui.day_night.date=floori(comment_due/1440.0)
			ui.day_night.hour=float(posmod(comment_due,1440))/60.0+.02
			await frames(12)
			check(post.has("comment"),"实际游戏时间到达后共同参与者评论")
	check(Book.valid(p.life.data.phone),"完整社交手机账可存档")
	var copy:Dictionary=p.life.data.phone.duplicate(true);p.life.data.phone=copy
	check(S.of(p.life).posts.size()>=1 and S.of(p.life).contacts.has(id),"读档恢复真实身份与发布")
	phone.close()
	print("真实朋友圈失败数 ",fails);quit(fails)
