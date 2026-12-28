extends "res://工具/机械厂职业实体测试.gd"
## 实体车间和办公室原几何，加新工位，真实玩家准星碰撞快速检查（不生成全城）。
const HallGeometry:=preload("res://脚本/厂房内景.gd")
const FactoryArt:=preload("res://脚本/制造业美术.gd")
func ray_at(n:StaticBody3D,z:float)->bool:
	var q:Vector3=n.global_position
	p.global_position=Vector3(q.x,HallGeometry.F,z)
	p.velocity=Vector3.ZERO
	var aimpoint:Vector3=n.get_child(0).global_position
	var delta:Vector3=(aimpoint-p.eye()).normalized()
	p.look_to(atan2(-delta.x,-delta.z),asin(delta.y));await frames(3)
	p._find_target()
	if p.target!=n:print("射线未命中 ",n.prompt()," -> ",p.target.prompt() if p.target else "空")
	return p.target==n
func run()->void:
	if not OS.get_user_data_dir().contains("/.godot/test/"):quit(2);return
	light_setup();p.set_physics_process(false);p.can_drive=true
	p.life.data.enabled=false;p.life.data.story={};p.life.data.trade={}
	world.day_night.date=DayNight.day_of(2026,10,14);world.day_night.hour=10
	u=Factory.new("枕钢机械厂");world.city.add_child(u);u.set_physics_process(false)
	u.link(world,ui);u.post.set_physics_process(false);u.post.duty=true
	u._inner=Node3D.new();u.add_child(u._inner)
	u.add_child(u.tool);u.tool.build()
	var s:=Shaper.quick();var lamps:=Shaper.quick()
	HallGeometry.rooms(s,lamps,u.info.tint,u.info.make)
	HallGeometry.line(s,lamps,u.info)
	FactoryArt.hall(s,lamps,u.info)
	u._inner.add_child(s.build("原厂房真实几何"));u._inner.add_child(lamps.build("原灯"))
	var staff:=Actor.new();staff.grown("车工",true,353);u._inner.add_child(staff)
	var boss_actor:=Actor.new();boss_actor.grown("车工",false,351);u._inner.add_child(boss_actor)
	boss_actor.position=Vector3(17,.06,-24.45);u._chief(boss_actor,boss_actor.position,PI)
	u.crew.setup();u.orders.setup(u._inner,staff);u.ready_=true
	w=u.worker_career;o=u.orders;w.setup()
	await frames(5)
	for n in w.cal_spots:v(await ray_at(n,w.CAL.z+1.1),"设备真实准星 "+n.prompt())
	for n in w.orders_spots:v(await ray_at(n,-24.0),"真实文件台准星 "+n.prompt())
	v(await ray_at(w.approve_spot,-21.8),"原主管办公桌实际准星")
	w.phase=1;w.chosen=0;w._update()
	v(await ray_at(w.dispatch_spot,-28.45),"原订单岛实际协作卡交接准星")
	w.phase=3;w._update()
	v(await ray_at(w.sign_spot,-28.55),"原订单岛实际签收回执准星")
	w.phase=4;w._update()
	for n in w.choice_spots:v(await ray_at(n,-21.8),"实际环色复核准星 "+n.prompt())
	w.reset();u.ready_=false;u.worker_career.fold();u.orders.fold()
	print("机械厂职业实际几何准星：",passed,"项通过，",fails,"项失败")
	quit(0 if fails==0 else 1)
