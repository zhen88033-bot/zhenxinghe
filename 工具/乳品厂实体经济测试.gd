extends "res://工具/楼宇岗位测试.gd"
## 真实玩家、原四个班组实体工友、实际 NPC 步进与岗位/工资，不加载整城。
const Factory:=preload("res://脚本/厂子.gd")
const Supply:=preload("res://脚本/供货链账.gd")
const Hall:=preload("res://脚本/厂房内景.gd")
const Actor:=preload("res://脚本/旅人.gd")
const Spot:=preload("res://脚本/人生互动.gd")
const Work:=preload("res://脚本/厂子活计.gd")
var num:=0
func v(ok:bool,s:String)->void:check(ok,s);num+=int(ok)
func run()->void:
	if not OS.get_user_data_dir().contains("/.godot/test/"):quit(2);return
	light_setup();p.set_physics_process(false);p.can_drive=true;p.life.data.enabled=false;p.life.data.erase("story")
	world.day_night.date=DayNight.day_of(2026,10,14);world.day_night.hour=10
	var u:=Factory.new("水岸乳品厂");world.city.add_child(u);u.set_physics_process(false);u.link(world,ui);u.post.set_physics_process(false)
	u._inner=Node3D.new();u.add_child(u._inner)
	for i in 4:
		var a:=Actor.new();a.grown("乳品工",i%2==0,301+i);u._inner.add_child(a);a.position=u.POSTS[i][0]
		var m:=MeshInstance3D.new();a.add_child(m);m.hide()
		Spot.make(a,Vector3.ZERO,Vector3(.6,1.8,.6),"实际班组工友",func():pass)
		u.workers.append([a,a.position,0.0,m])
	u.crew.setup();u.ready_=true
	var c=u.crew
	var now:int=world.day_night.date*24+10
	p.global_position=Vector3(-5,0,-20)
	for i in 240:c.tick(u,.1,i*.1)
	v(c.wip==0 and c.boxes==0 and u.workers[2][0].position==u.POSTS[2][0],"可见实体工友缺奶，未走虚假加工路线")
	u.post.duty=true;u.post.row(true).on=true;u.post.row(true).last=world.day_night.date
	v(u.next_piece()==null,"真实当班缺料没有新增虚构计件派活")
	u.post.row(true).day=world.day_night.date
	var base:int=u.post.row().base
	u.post._accrue(600)
	v(u.post.row().base>base and u.post.row().owed==u.post.row().base and u.post.row().count==0,"真实在岗底薪继续累积，没有虚构计件工资")
	u.post.duty=false
	v(Supply.deposit(p.life,"c1","milk_raw",36,"light-signed-off",now),"签收36kg恢复实际班组")
	var moving:=false
	for i in 1000:
		# 原班组搬运交接进入真实栈板，避免调用仅画面依赖的 _fill。
		c.tick(u,.1,i*.1)
		if u.workers[2][0].position.distance_to(u.POSTS[2][0])>.2:moving=true
		if c.commercial.boxes>0:break
	v(moving and c.commercial.boxes>0,"原可见工友亲自持件走路线、加工质检装箱")
	u.post.duty=true
	var next=u.next_piece()
	v(next is Work.Pack or next is Work.Handoff,"有真箱才派实际码箱/交接岗位")
	if next:next.free()
	v(u.post.row().count==0 and Supply.available(p.life,"c1","milk_box")==0,"NPC实际班组不冒充玩家计件，未入仓不算产出")
	var cash_before:int=p.life.data.cash
	var wages:int=u.post.row().owed
	u.post._settle(u.post.row(true))
	v(p.life.data.cash==cash_before+wages and u.post.row().owed==0,"原实际工资领取唯一一次入玩家账，旧未启用市场兼容")
	if u._milk_market:
		var m=u._milk_market
		p.life.data.get_or_add("shops",{}).get_or_add("stores",{})["x01"]={"stock":{"饮料":0},"chain_stock":{}}
		m.tick(p.life,world.day_night.date)
		var cash_now:int=p.life.data.cash
		u.post.row(true).owed=17 # test fixture: outstanding earned salary
		u.post._settle(u.post.row(true))
		var f:Dictionary=m.finances(p.life,"factory")
		v(f.wage==17 and f.paid==17 and f.balance==f.capital-17 and p.life.data.cash==cash_now+17,"市场启用后原实际领薪仅一份企业工资支出和一份玩家收入")
		u.post._settle(u.post.row(true))
		v(m.finances(p.life,"factory").wage==17 and p.life.data.cash==cash_now+17,"原薪金重复领取不重复扣企业资金")
	u.post.duty=false;u.ready_=false
	print("乳品厂实体经济：",num,"项通过，",fails,"项失败")
	quit(int(fails>0))
