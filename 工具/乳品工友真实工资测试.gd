extends "res://工具/乳品厂实体经济测试.gd"
const Market:=preload("res://脚本/奶链市场.gd")
const Payroll:=preload("res://脚本/乳品工友工资.gd")
const Npc:=preload("res://脚本/NPC人生账.gd")
const Lives:=preload("res://脚本/NPC人生接入.gd")
const Shop:=preload("res://脚本/店铺经营.gd")
func run()->void:
	if not OS.get_user_data_dir().contains("/.godot/test/"):quit(2);return
	light_setup();p.set_physics_process(false);p.can_drive=true;p.life.data.enabled=true;p.life.data.erase("story")
	world.day_night.date=DayNight.day_of(2026,10,14);world.day_night.hour=10
	p.life.data.shops=Shop.create(world.day_night.date*24+10)
	Market.tick(p.life,world.day_night.date)
	var u:=Factory.new("水岸乳品厂");world.city.add_child(u);u.set_physics_process(false);u.link(world,ui);u.post.set_physics_process(false)
	u._inner=Node3D.new();u.add_child(u._inner)
	for i in 4:
		var a:=Actor.new();a.grown("乳品工",i%2==0,301+i);u._inner.add_child(a);a.position=u.POSTS[i][0]
		var m:=MeshInstance3D.new();a.add_child(m);m.hide()
		Spot.make(a,Vector3.ZERO,Vector3(.6,1.8,.6),"实际班组工友",func():pass)
		u.workers.append([a,a.position,0.0,m])
	u.crew.setup();u.ready_=true
	var c=u.crew
	var day:int=world.day_night.date
	var cash:int=p.life.data.cash
	Payroll.roster(u)
	var profiles:Dictionary=Lives.book(p.life,false).people
	v(profiles.size()==4 and profiles["厂工:c1:0"].links.size()==3,"在场四位真实工友稳定身份和同事关系")
	var prior:Dictionary={}
	for id in profiles:prior[id]=profiles[id].savings
	# 缺料实际班组无工作，不可自动发工资。
	for i in 250:c.tick(u,.1,i*.1)
	v(Market.finances(p.life,"factory").wage==0 and profiles.values().all(func(q):return q.earned==0),"真实缺料无工序，无虚假工友计件工资")
	var now:=day*24+10
	v(Supply.deposit(p.life,"c1","milk_raw",36,"test-raw-fixture",now),"实际工序验收初始原料夹具")
	var did_move:=false
	p.global_position=Vector3(-5,0,-20)
	for i in 1600:
		c.tick(u,.1,i*.1)
		if u.workers[2][0].position.distance_to(u.POSTS[2][0])>.2:did_move=true
		if c.commercial.boxes>0:break
	var total:=0
	var changed:=0
	for id in profiles:
		var q:Dictionary=profiles[id]
		total+=q.earned
		if q.earned>0:
			if q.savings==prior[id]+q.earned and q.actual_employment.paid==q.earned and q.worked==1:changed+=1
	v(did_move and c.commercial.boxes>0 and changed>=2 and total>0,"原四工友物理步行操作，真实工序才到账")
	v(Market.finances(p.life,"factory").wage==total and p.life.data.cash==cash,"企业工资支出与四个独立NPC真实所得完全一致，不给玩家重复钱")
	var earned:int=profiles["厂工:c1:2"].earned
	Payroll.roster(u)
	v(profiles.size()==4 and profiles["厂工:c1:2"].earned==earned,"重建同一实体班组不重发工资")
	var actor:Dictionary=profiles["厂工:c1:2"]
	Npc.advance_person(actor,day+1)
	v(actor.earned==earned,"离屏名义日结不再重复发实际企业工资")
	v(Npc.validate(Lives.book(p.life,false)) and Market.valid(Market.state(p.life)),"就业及市场存档校验")
	u.ready_=false
	print("乳品工友实际工资 ",num," 通过 ",fails," 失败")
	quit(int(fails>0))
