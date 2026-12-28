extends "res://工具/人生家庭学习实景测试.gd"
## 真实开放广场路线专项；headless不伪造实拍。
func run()->void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed;await draw_frames(10)
	ui=current_scene.get_node("界面");p=ui.player;travel=ui.travel;life_story=ui.life_story
	travel.arrange(true);ui.day_night.running=false
	var day:=date(2026,10,17)
	story=S.born(327,day-65*365);story.track="退休";story.track_start=day;story.married=true;story.partner="林清禾";story.last=day-1
	ui.day_night.date=day;ui.day_night.hour=10
	p.life.data.story=story;p.life.data.enabled=true
	life_story._restored();await draw_frames(12)
	var family=life_story.family_world;var adult=family.adult_play
	await place_global(family.to_global(family.plaza()+Vector3(4,.2,-3.4)))
	check(await until(func():return not adult.walker().is_empty(),20),"伴侣真实到访广场")
	adult.begin_walk();await draw_frames(5)
	check(not adult.walk_key.is_empty(),"实体同行牌开始")
	var key:String=adult.walk_key
	if key.is_empty():quit(1);return
	var was:=0
	for i in 4800:
		if adult.walk_key.is_empty():break
		var actor:Node3D=family.members[key].actor
		var delta:=Vector2(actor.global_position.x-p.global_position.x,actor.global_position.z-p.global_position.z)
		if delta.length()>1.65:
			p.look_to(atan2(-delta.x,-delta.y),-.08);p.touch_keys[KEY_W]=1.0
		else:p.touch_keys.erase(KEY_W)
		if i%240==0 or was!=adult.walk_i:
			print("FOLLOW ",i," waypoint ",adult.walk_i," count ",adult.walk_count," distance ",delta.length()," player ",family.to_local(p.global_position)," actor ",actor.position," velocity ",p.velocity)
			was=adult.walk_i
		await physics_frame
	p.touch_keys.erase(KEY_W)
	check(Fm.adult(story,day).outing_count==1,"连续实际跟随路线完成一次亲历日")
	await capture("退休真实同行完成")
	print("RETIREMENT WALK failures ",failed)
	quit(0 if failed==0 else 1)
