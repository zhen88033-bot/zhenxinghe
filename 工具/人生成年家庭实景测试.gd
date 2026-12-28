extends "res://工具/人生家庭学习实景测试.gd"
## DREAM_TEST=1 XDG_DATA_HOME=.godot/test/adult-scene godot --headless --fixed-fps 60 --script res://工具/人生成年家庭实景测试.gd
## 在有图形环境的本机改为 --windowed --resolution 1280x720，capture 只取真实游戏帧。
const N:=preload("res://脚本/NPC人生接入.gd")
const NB:=preload("res://脚本/NPC人生账.gd")
var ncheck:=0
func check(ok:bool,label:String)->void:
	ncheck+=1;super(ok,label)
func weekend(d:int)->int:
	while int(Time.get_date_dict_from_unix_time(d*86400).weekday)!=6:d+=1
	return d
func when(d:int,h:float)->void:
	ui.day_night.date=d;story.last=d-1;ui.day_night.hour=h
func route_home(at:Vector3)->bool:
	var home:Node3D=travel.birth_home
	var path:PackedVector3Array=home.route(home.to_local(p.global_position),home.to_local(at))
	if path.is_empty():return p.global_position.distance_to(at)<2.5
	for q in path:
		if not await move_city(travel.city.to_local(home.to_global(q)),.65,20):return false
	return p.global_position.distance_to(at)<2.9
func run()->void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed;await draw_frames(10)
	ui=current_scene.get_node("界面");p=ui.player;travel=ui.travel;life_story=ui.life_story
	travel.arrange(true);ui.day_night.running=false
	var day:=weekend(date(2026,10,14))
	story=S.born(327,day-40*365);story.track="待业";story.track_start=day;story.kin_alive=[true,true];story.kin=[29,27]
	when(day,19)
	p.life.data.story=story;p.life.data.enabled=true;p.life.data.cash=500;p.life.data.food=2;p.life.data.water=3
	life_story._restored();await draw_frames(15)
	var family=life_story.family_world
	var adult=family.adult_play
	await place_global(life_story.landing().global_position)
	check(await until(func():return is_instance_valid(adult.station) and adult.at_home(),10),"成年真实住宅照料台")
	if not is_instance_valid(adult.station):quit(1);return
	await place_global(adult.station.to_global(Vector3(0,.12,.8)))
	var base_cash:int=p.life.data.cash
	adult.fund(50)
	check(Fm.estate(story)==50 and p.life.data.cash==base_cash-50,"实体备用金台实际扣款")
	adult.fund(-50)
	check(Fm.estate(story)==0 and p.life.data.cash==base_cash,"实体取款守恒")
	var old_food:int=p.life.data.food
	adult.supplies.food.spot.use()
	await draw_frames(3)
	check(is_instance_valid(adult.held) and adult.tray.thing==adult.held and p.life.data.food==old_food,"实际拿起食物未提前消费")
	await capture("成年家庭拿起食物")
	var person:Node3D=life_story.family[0]
	if not person.visible:
		check(await until(func():return person.visible,10),"父亲实际在家")
	var target:Vector3=travel.birth_home.to_global(travel.birth_home.floor_near(travel.birth_home.to_local(person.global_position)+Vector3(.7,0,.5)))
	check(await route_home(target),"抱食物沿真实住宅通路走到父亲身边")
	if not adult.available("p0"):
		await place_global(person.global_position+Vector3(.45,.05,.65))
	check(adult.available("p0"),"现有父亲实体可交物")
	if adult.available("p0"):adult.receivers.p0.spot.use()
	await draw_frames(5)
	check(p.life.data.food==old_food-1 and Fm.adult(story,day).care_count[0]==1 and adult.held==null,"实际照料只扣一餐，归还双手")
	await capture("成年家庭父亲照料")
	# 晚年夹具：孩子早已成年，必须等他和实际朋友在世界共同出现，不能立即造孙辈。
	story.born=day-65*365;story.track="退休";story.married=true;story.partner="林清禾";story.kids=1
	var f:=Fm.ensure(story,day);f.children[0].born=day-33*365
	when(day,19);life_story._restored();await draw_frames(10)
	await place_global(life_story.landing().global_position)
	check(await until(func():return family.members.has("c0") and family.members.has("v0") and family.members.c0.actor.visible and family.members.v0.actor.visible,15),"成年孩子与朋友实际共同回家")
	if not family.members.has("v0"):quit(1);return
	for j in 22:
		if Fm.adult(story,day).households["0"].visits>0:break
		await place_global(family.members.c0.actor.global_position+Vector3(0,.05,.9))
		await draw_frames(12)
	var q:Dictionary=Fm.adult(story,day).households["0"]
	check(q.visits==1 and not q.married,"第一回实际相识不强制婚姻")
	when(day+7,19)
	for j in 22:
		if q.visits>=2:break
		await place_global(family.members.c0.actor.global_position+Vector3(0,.05,.9))
		await draw_frames(12)
	check(q.visits>=2 and q.decision>=day+180 and not q.married,"两次真实相识后独立未来决定")
	if q.decision<0:quit(1);return
	var union_day:=weekend(q.decision)
	when(union_day,19);await draw_frames(45)
	check(q.married and q.due>union_day,"NPC自主伴侣决定非玩家菜单")
	var born_day:=weekend(q.due)
	when(born_day,19);await draw_frames(45)
	var a:=Fm.adult(story,born_day)
	check(a.grandchildren.size()==1 and a.grandchildren[0].source=="人生模拟" and a.grandchildren[0].days==0,"离屏出生仅为模拟来源、无玩家虚假记录")
	check(await until(func():return family.members.has("g0") and family.members.g0.actor.visible,15),"孙辈真实住宅实体出现")
	if not family.members.has("g0"):quit(1);return
	await place_global(adult.station.to_global(Vector3(0,.12,.8)));adult.supplies.book.spot.use();await draw_frames(5)
	await capture("退休实际抱起绘本")
	var grand:Node3D=family.members.g0.actor
	await place_global(grand.global_position+Vector3(.5,.05,.7));await draw_frames(12)
	check(adult.available("g0"),"实际孙辈可交绘本")
	if adult.available("g0"):adult.receivers.g0.spot.use()
	check(a.grandchildren[0].days==0 and adult.reading_key=="g0","真实递绘本未提前计亲历")
	await draw_frames(325)
	check(a.grandchildren[0].days==1 and adult.held==null,"真实陪孙辈后一次记账")
	await capture("退休祖孙实体同处")
	var pp:Dictionary=family.grand_profile(0,born_day)
	check(not pp.is_empty() and "祖父母" in NB.impression(pp,N.player_id(p.life)).roles,"NPC身份账承认实际祖孙关系")
	# 同行：家人走自己的广场路线，玩家可中途离开。
	when(born_day,10.5)
	await place_global(family.to_global(family.plaza()+Vector3(4,.2,-3.4)))
	check(await until(func():return not adult.walker().is_empty(),20),"退休家人按作息去真实广场")
	adult.begin_walk();await draw_frames(10)
	check(not adult.walk_key.is_empty(),"实体同行牌发起步行而非菜单")
	await capture("退休广场同行起点")
	if not adult.walk_key.is_empty():
		var key:String=adult.walk_key
		for j in 4000:
			if adult.walk_key.is_empty():break
			var actor:Node3D=family.members[key].actor
			var delta:=Vector2(actor.global_position.x-p.global_position.x,actor.global_position.z-p.global_position.z)
			if delta.length()>2.0:
				p.look_to(atan2(-delta.x,-delta.y),-.08);p.touch_keys[KEY_W]=1.0
			else:p.touch_keys.erase(KEY_W)
			await physics_frame
		p.touch_keys.erase(KEY_W)
	check(a.outing_count>=1,"跟随实际家人步行路线才得到亲历同行日")
	await capture("退休真实同行")
	check(S.valid(story),"新旧家庭真实存档合法")
	print("ADULT FAMILY WORLD ",ncheck," assertions failures ",failed)
	quit(0 if failed==0 else 1)
