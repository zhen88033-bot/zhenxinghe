extends "res://工具/楼宇岗位测试.gd"
## 轻量真实订单工友、现有专线模型、实物交接及职业进阶验证，跳过全城构造。
const Progress:=preload("res://脚本/代表职业账.gd")
const Factory:=preload("res://脚本/厂子.gd")
const Actor:=preload("res://脚本/旅人.gd")
var u
var w
var o
var passed:=0
func v(ok:bool,title:String)->void:
	check(ok,title);passed+=int(ok)
func use_at(spot:StaticBody3D)->void:
	p.global_position=spot.global_position+Vector3(0,-.7,1.1);spot.use()
func count(e:String)->int:return Progress.row(p.life,"工人").counts.get(e,0)
func day(n:=1)->void:
	world.day_night.date+=n;w.tick(.5)
func seed_prior(event:String,n:int,tag:String)->void:
	for i in n:Progress.mark(p.life,"工人",event,world.day_night.date,"fixture:"+tag+":"+str(i))
func npc_run()->bool:
	o.chat=0;o.npc_timer=.01
	p.global_position=Vector3(-14,0,-33)
	for i in 600:
		o.tick(.10,float(i)*.1)
		if w.phase==3:return true
	return false
func order(i:int,plan:bool)->void:
	o.reset();o.chat=999.0;o.tick(.1,0)
	u.crew.passed=maxi(3,u.crew.passed);w.tick(.5)
	var boxes:int=u.crew.boxes;var count0:=count("班组协作")
	use_at(w.orders_spots[i])
	v(w.phase==1 and u.tool.thing==w.slip and w.plan==plan,"实体"+("生产计划" if plan else "协作卡")+"领到本人手中")
	use_at(w.dispatch_spot)
	v(w.phase==2 and w.preferred()==i,"真实派工改变原订单优先级，不直接改库存")
	var original:int=o.row().done[i]
	w.npc_completed(i,original+1,o.variant(i))
	v(w.phase==2 and count("班组协作")==count0,"未实际派给工友的旧完成回调不能冒充本次")
	v(npc_run(),"原NPC实际领货、专线操作、核对封签、走到验收架")
	v(w.expected_seq==original+1 and o.row().done[i]==original+1 and u.crew.boxes==boxes+1,"原库存增加一个已实际验收批次，不重复造货")
	v(count("班组协作")==count0,"NPC单独完工未给玩家职业证据")
	use_at(w.sign_spot)
	v(w.phase==4 and u.tool.thing==w.slip,"本人手持真实签收联")
	use_at(w.choice_spots[1-w.received_variant]);use_at(w.approve_spot)
	v(w.phase==4 and count("班组协作")==count0,"错分环色不计复核，不丢失原回执")
	use_at(w.choice_spots[w.received_variant]);use_at(w.approve_spot)
	v(w.phase==0 and count("班组协作")==count0+1 and count("批次复核")==count0+1,"正确核对实际回执后唯一登记")
	use_at(w.approve_spot)
	v(count("班组协作")==count0+1,"重复提交无新增证据")
func run()->void:
	if not OS.get_user_data_dir().contains("/.godot/test/"):quit(2);return
	light_setup();p.set_physics_process(false);p.can_drive=true
	p.life.data.enabled=false;p.life.data.erase("story");p.life.data.trade={};p.life.data.erase("career_development")
	world.day_night.date=DayNight.day_of(2026,10,14);world.day_night.hour=10
	u=Factory.new("枕钢机械厂");world.city.add_child(u);u.set_physics_process(false)
	u.link(world,ui);u.post.set_physics_process(false);u.post.duty=true
	u._inner=Node3D.new();u.add_child(u._inner)
	u.add_child(u.tool);u.tool.build()
	var staff:=Actor.new();staff.grown("车工",true,353);u._inner.add_child(staff)
	var boss_actor:=Actor.new();boss_actor.grown("车工",false,351);u._inner.add_child(boss_actor)
	boss_actor.position=Vector3(17,.06,-24.45);u._chief(boss_actor,boss_actor.position,PI)
	u.crew.setup();u.orders.setup(u._inner,staff);u.ready_=true
	w=u.worker_career;o=u.orders;w.setup()
	v(w.root!=null and w.cal_spots.size()==3 and w.orders_spots.size()==2,"真实职业操作台、办公室与模型搭建")
	use_at(w.orders_spots[0])
	v(w.phase==0,"一线工人未晋升技师不能管理")
	use_at(w.cal_spots[2]);v(count("设备调整")==0,"未调整仪表不能记")
	while w.pointer!=w.target:use_at(w.cal_spots[1 if w.pointer<w.target else 0])
	use_at(w.cal_spots[2]);use_at(w.cal_spots[2])
	v(count("设备调整")==1 and w.calibrated(),"实际操作并符合参考零位，唯一登记且真正作用于当天车床游戏进给")
	use_at(w.approve_spot);v(w.rank()==0,"不能越级晋升")
	seed_prior("加工",3,"m0");seed_prior("合格质检",2,"q0")
	day();seed_prior("加工",2,"m1");seed_prior("合格质检",1,"q1")
	day();seed_prior("加工",1,"m2")
	use_at(w.approve_spot);v(w.rank()==1,"已有足量证据，经实体主管晋升技师")
	o.chat=999.0;o.tick(.1,0)
	u.crew.passed=4
	use_at(w.orders_spots[0]);w.reset()
	v(w.phase==0 and p.spare==null and count("班组协作")==0,"领单后撤回不会占货或记证据")
	var cash:int=p.life.data.cash
	order(0,false)
	v(count("生产计划")==0 and p.life.data.cash==cash,"技师协作不记厂长计划、不增加工资")
	day();order(1,false);day();order(0,false)
	use_at(w.approve_spot);v(w.rank()==2,"真实3次班组协作与实际批次复核后晋升班长")
	for i in 5:
		day()
		if i<3:order(i%2,true)
		else:seed_prior("合格质检",1,"extra"+str(i))
	v(count("生产计划")==3 and count("批次复核")==6,"3项实际生产计划及6次实际验收复核")
	use_at(w.approve_spot);v(w.rank()==3,"满足真实生产计划、批次与工作天数，实体主管确认厂长")
	v(Progress.valid(p.life.data.career_development) and p.life.data.cash==cash,"职业进阶有效，不新增工资或产权")
	o.reset();u.ready_=false;u.worker_career.fold();u.orders.fold()
	print("机械厂职业实体：",passed,"项通过，",fails,"项失败")
	quit(0 if fails==0 else 1)
