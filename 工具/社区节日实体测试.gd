extends "res://工具/楼宇岗位测试.gd"
const Cal:=preload("res://脚本/社区节日历.gd")
const Event:=preload("res://脚本/社区节日活动.gd")
const Resident:=preload("res://脚本/居民.gd")
const Story:=preload("res://脚本/人生档案.gd")
const Street:=preload("res://脚本/街坊.gd")
var street
var n:=0
var hub
var host
func v(ok:bool,s:String)->void:check(ok,s);n+=int(ok)
func touch(spot:StaticBody3D)->void:
	p.global_position=spot.global_position+Vector3(0,-.65,1.0);spot.use()
func aimed(spot:StaticBody3D)->bool:
	var loc:Vector3=hub.to_local(spot.global_position)
	p.global_position=hub.to_global(Vector3(loc.x,.02,loc.z+1.12))
	var d:Vector3=(spot.get_child(0).global_position-p.eye()).normalized()
	p.look_to(atan2(-d.x,-d.z),asin(d.y));await frames(3)
	p._find_target()
	if p.target!=spot:print("实际准星未命中：",spot.prompt()," → ",p.target.prompt() if p.target else "空")
	return p.target==spot
func walk_local(at:Vector3)->bool:
	var goal:Vector3=hub.to_global(at)
	p.touch_keys[KEY_W]=1.0
	for i in 900:
		var d:=Vector2(goal.x-p.global_position.x,goal.z-p.global_position.z)
		if d.length()<.35:
			p.touch_keys.erase(KEY_W);await frames(4);return true
		p.look_to(atan2(-d.x,-d.y),-.05);await physics_frame
	p.touch_keys.erase(KEY_W);return false
func date(y:int,m:int,d:int,h:float,w:int)->void:
	world.day_night.date=DayNight.day_of(y,m,d);world.day_night.hour=h;world.day_night.weather_mode=w;street.tick(.1,p.global_position,true)
func run()->void:
	if not OS.get_user_data_dir().contains("/.godot/test/"):quit(2);return
	light_setup();p.set_physics_process(false);p.can_drive=true
	world.day_night.date=DayNight.day_of(2026,2,17)
	p.life.data.story=Story.born(321,world.day_night.date-22*366)
	host=Resident.new();host.setup(world,"韩姨","退休居民",1101,Color("b8424c"),.9);world.city.add_child(host)
	host.register_npc(world.day_night.date)
	hub=Event.new();world.city.add_child(hub);hub.setup(world,Transform3D.IDENTITY,host)
	# 实际街坊 tick 与原居民调度，不让测试凭手动摆主持位置通过。
	street=Street.new();world.city.add_child(street);street.world=world
	street.sites["星华广场"]=Transform3D.IDENTITY;street.residents.append(host);street.festival=hub
	host.reparent(street);hub.reparent(street)
	host.plan(18,23,"星华广场","广场舞",Vector2(-15,15))
	var dance:=Node3D.new();dance.name="舞灯";street.add_child(dance)
	p.global_position=Vector3(-25,0,9)
	v(Cal.event(DayNight.day_of(2026,2,17))=="春节" and Cal.event(DayNight.day_of(2027,2,6))=="春节","实际2026、2027春节日期")
	v(Cal.event(DayNight.day_of(2026,9,25))=="中秋" and Cal.event(DayNight.day_of(2026,9,24))=="","中秋真实农历缓存日期")
	date(2026,2,16,12,7);v(not hub.visible and not hub.opened and hub.reader.collision_layer==0,"普通日不出现可交互节庆")
	date(2026,2,17,12,7);v(hub.visible and hub.opened and hub.host_active(host) and host.activity=="节日主持","春节实体棚和同一位真实主持居民")
	v(await aimed(hub.reader),"春节活动牌实际准星")
	for card in hub.cards:v(await aimed(card),"春节实体下联实际准星")
	touch(hub.cards[hub._correct()]);v(hub.carry.thing==null,"未读上联不能直接领取")
	touch(hub.reader);touch(hub.cards[(hub._correct()+1)%3]);v(hub.carry.thing==hub.paper,"手持实际下联道具")
	touch(hub.stick);v(not hub.done and hub.carry.thing==null,"错误下联不完成，可以重新选")
	touch(hub.cards[hub._correct()]);world.day_night.weather_mode=6;street.tick(.1,p.global_position,true)
	v(not hub.opened and hub.carry.thing==null and not hub.done,"真实降雪暂停活动并退回未完成纸条")
	world.day_night.weather_mode=7;street.tick(.1,p.global_position,true)
	touch(hub.reader);touch(hub.cards[hub._correct()]);v(await aimed(hub.stick),"持下联时实际准星可命中门框");touch(hub.stick)
	v(hub.done and hub.lower.text==hub._vertical(hub._pair()[1]) and hub.lower_strip.visible,"本人携带正确下联到真实门框张贴")
	var mem:int=p.life.data.story.memories.size()
	v(await aimed(hub.submit),"真实主持验收台准星");touch(hub.submit);v(p.life.data.story.memories.size()==mem+1 and "拜年" in p.life.data.story.memories[-1][1],"拜年只在实际主持人验收后持久人生回忆")
	touch(hub.submit);v(p.life.data.story.memories.size()==mem+1,"同日重复验收不伪造回忆")
	date(2026,9,25,18,5)
	host.register_npc(world.day_night.date)
	v(hub.opened and hub.kind=="中秋" and hub.lantern_group.visible and not hub.spring_group.visible,"中秋同一场景对应实物灯谜")
	for lamp in hub.lanterns:v(await aimed(lamp),"相隔数米的真实灯笼准星")
	touch(hub.reader);var order:Array=hub._lantern_order()
	touch(hub.lanterns[order[1]]);v(hub.lantern_step==0 and not hub.done,"错灯序重置，不自动亮灯")
	touch(hub.lanterns[order[0]]);v(hub.lantern_step==1 and hub.lamps[order[0]].visible,"实际第一盏灯可见发光")
	touch(hub.lanterns[order[1]]);touch(hub.lanterns[order[2]])
	v(hub.done and hub.lamps.all(func(l):return l.visible),"本人逐个操作三盏实际灯，不靠计时自动完成")
	mem=p.life.data.story.memories.size();touch(hub.submit)
	v(p.life.data.story.memories.size()==mem+1 and "中秋" in p.life.data.story.memories[-1][1],"第二节日同一实际主持人合作记忆")
	date(2026,9,25,22,5);v(not hub.opened and not hub.host_active(host) and hub.submit.collision_layer==0 and host.activity=="广场舞" and host.schedule.size()==1,"收摊后原居民日程恢复，无幽灵交互")
	if "步行" in OS.get_cmdline_user_args():
		var floor:=StaticBody3D.new();var sh:=BoxShape3D.new();sh.size=Vector3(100,.2,100);var col:=CollisionShape3D.new();col.shape=sh;floor.add_child(col);floor.position.y=-.1;world.city.add_child(floor)
		date(2026,2,18,15,7);touch(hub.reader)
		var q:Vector3=hub.to_local(hub.cards[hub._correct()].global_position)
		p.global_position=hub.to_global(Vector3(q.x,.03,q.z+1.12));p.velocity=Vector3.ZERO;p.set_physics_process(true)
		await frames(5);touch(hub.cards[hub._correct()])
		v(hub.carry.thing==hub.paper,"步行夹具已实际手持原纸")
		v(await walk_local(Vector3(2.72,.03,1.12)) and await walk_local(Vector3(2.72,.03,-.62)) and hub.carry.thing==hub.paper,"W键真实携纸沿实体桌旁避开碰撞到门框")
		p.set_physics_process(false)
	print("节日实体：",n,"项通过，",fails,"项失败");quit(int(fails>0))
