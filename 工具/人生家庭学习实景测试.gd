extends "res://工具/厂子测试.gd"
const S:=preload("res://脚本/人生档案.gd")
const Fm:=preload("res://脚本/人生家庭账.gd")
var life_story
var story:Dictionary
func date(y:int,m:int,d:int)->int:return int(Time.get_unix_time_from_datetime_dict({"year":y,"month":m,"day":d,"hour":12,"minute":0,"second":0})/86400)
func draw_frames(n:int)->void:
	await frames(n)
	for i in 3:await process_frame
func place_global(at:Vector3)->void:
	p.global_position=at;p.velocity=Vector3.ZERO
	travel._surround(true)
	await draw_frames(12)
func move_city(target:Vector3,tolerance:=.8,seconds:=40.0)->bool:
	p.touch_keys[KEY_W]=1.0
	for i in int(seconds*60):
		var goal:=travel.city.to_global(target)
		var d:=Vector2(goal.x-p.global_position.x,goal.z-p.global_position.z)
		if d.length()<tolerance:
			p.touch_keys.erase(KEY_W);await draw_frames(5);return true
		p.look_to(atan2(-d.x,-d.y),-.08)
		await physics_frame
	p.touch_keys.erase(KEY_W)
	print("Blocked ",travel.city.to_local(p.global_position)," target ",target)
	return false
func capture(title:String)->void:
	if DisplayServer.get_name()=="headless":return
	for i in 12:await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://.godot/test/life-shots")
	root.get_texture().get_image().save_jpg("res://.godot/test/life-shots/"+title+".jpg",.94)
func run()->void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed;await draw_frames(10)
	ui=current_scene.get_node("界面");p=ui.player;travel=ui.travel;life_story=ui.life_story
	travel.arrange(true);ui.day_night.running=false
	var day:=date(2026,10,14)
	story=S.born(327,date(2005,5,1));story.track="大学";story.track_start=date(2024,9,1);story.edu="高中"
	story.last=day-1;ui.day_night.date=day;ui.day_night.hour=10
	p.life.data.story=story;p.life.data.enabled=true
	life_story._restored()
	await draw_frames(10)
	var hub=life_story.study_hub
	check(hub.active and hub.get_parent().name=="卓越楼内景","大学真实校内学习实训角")
	await place_global(hub.to_global(Vector3(-2.1,.10,1.2)))
	hub.pick_spot.use()
	await draw_frames(8)
	check(hub.carry.thing==hub.specimen and hub.job=="阅读" and story.get("study_work",{}).is_empty(),"实体教材已抱起，尚未虚计课时")
	await capture("大学领取实际教材")
	var destination:Vector3=travel.city.to_local(hub.to_global(Vector3(2.1,.1,1.2)))
	check(await move_city(destination),"抱教材实际从领取桌步行到学习桌")
	hub.desk_spot.use()
	await draw_frames(325)
	check(story.get("study_work",{}).get("read",0)==1 and story.class_today==1,"真实停留阅读才计课时")
	await capture("大学真实阅读桌")
	await place_global(hub.to_global(Vector3(-2.1,.1,1.2)))
	hub.pick_spot.use();await draw_frames(5)
	check(hub.job=="实训" and hub.carry.thing!=null,"第二种物资为实训盒")
	check(await move_city(destination),"实训盒实际走到桌边")
	hub.desk_spot.use();await draw_frames(10)
	await place_global(hub.to_global(Vector3(-2.1,.12,1.2)))
	check(story.study_work.practice==0 and hub.job=="","走开取消不虚报实践")
	hub.pick_spot.use()
	check(await move_city(destination),"重新实际完成实训")
	hub.desk_spot.use();await draw_frames(325)
	check(story.study_work.practice==1 and story.class_today==2 and S.valid(story),"实际实训增能力、保存")
	# 成年前接触真实世界；改用25岁剧情夹具后，必须在广场实际见到同一人。
	story.born=day-25*365;story.track="待业";story.track_start=day;story.last=day-1
	ui.day_night.hour=17
	life_story._restored()
	await draw_frames(10)
	var family=life_story.family_world
	await place_global(family.to_global(family.plaza()+Vector3(4,.3,-4.7)))
	check(await until(func():return family.members.has("partner") and family.members.partner.actor.visible,12),"广场可实际遇见候选NPC")
	if not family.members.has("partner"):quit(1);return
	for i in 4:
		ui.day_night.date=day+i;story.last=day+i-1;ui.day_night.hour=17
		await draw_frames(12)
		var actor:Node3D=family.members.partner.actor
		await place_global(actor.global_position+Vector3(0,.06,1.25))
		family.members.partner.spot.use()
		await draw_frames(8)
		check(story.family_play.meetings==i+1,"第%d次实际见面"%[i+1])
		if i==0:await capture("广场亲身认识")
	check(not story.married and ui.asks.asking(),"实际见面后出现自主成家选择")
	await tap(KEY_1);await draw_frames(8)
	check(story.married,"现场确认后才共同生活")
	ui.day_night.hour=19
	await place_global(life_story.landing().global_position)
	check(await until(func():return family.members.has("partner") and family.members.partner.zone=="home" and family.members.partner.actor.visible,14),"伴侣在真实住宅按作息出现")
	if not family.members.has("partner"):quit(1);return
	await place_global(family.members.partner.actor.global_position+Vector3(0,.06,1.1))
	family.members.partner.spot.use();await draw_frames(8)
	check(ui.asks.asking(),"在真实住宅商量家庭计划")
	await tap(KEY_1);await draw_frames(6)
	check(story.family_play.due>ui.day_night.date,"确认才安排未来家庭成员")
	var due:int=story.family_play.due
	ui.day_night.date=due;story.last=due-1
	var rng:=RandomNumberGenerator.new();rng.seed=432;S.live_day(story,due,rng,false)
	life_story._restored();ui.day_night.hour=19
	await place_global(life_story.landing().global_position)
	check(await until(func():return family.members.has("c0") and family.members.c0.actor.visible,12),"孩子出生后真的在住宅出现")
	if family.members.has("c0"):
		await place_global(family.members.c0.actor.global_position+Vector3(0,.1,1.0))
		family.members.c0.spot.use();await draw_frames(4)
		check(story.family_play.children[0].last==due,"与实际孩子交互留下亲子记录")
		await capture("成年家庭真实孩子")
	check(S.valid(story),"家庭与校园实际存档合法")
	# 老年在广场实体步行；路线沿现有宽敞地面，每段累计实际走路。
	story.track="退休";story.born=due-int(65*365.25);story.last=due-1
	ui.day_night.hour=17
	life_story._restored();await draw_frames(10)
	var origin:Vector3=family.plaza()
	await place_global(family.to_global(origin+Vector3(-18,.25,-15)))
	for offset in [Vector3(18,0,-15),Vector3(18,0,-9),Vector3(-18,0,-9),Vector3(-18,0,-15),Vector3(0,0,-15)]:
		if not await move_city(travel.city.to_local(family.to_global(origin+offset)),1.0,45):break
	check(story.family_play.walk_days>=1,"退休在实际广场走足90米，健康习惯才入账")
	await capture("退休广场散步")
	# 死后传承另在 人生传承实景测试.gd 独立验证，避免同一测试日期跨二十年。
	print("FAMILY AND STUDY WORLD failures ",failed)
	quit(0 if failed==0 else 1)
