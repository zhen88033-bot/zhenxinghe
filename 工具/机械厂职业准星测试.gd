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
func actual_ray_use(n:StaticBody3D,z:float)->bool:
	if not await ray_at(n,z):return false
	n.use();await frames(3);return true
func bench_and_quality()->void:
	# 复用真实机台脚本、原工序节点、准星和键位状态；只在空城夹具内显式步进工作帧。
	var machine:=preload("res://脚本/手上动作/机台.gd").new()
	u.machine=machine;machine.position=Vector3(-12,HallGeometry.F,HallGeometry.BENCH_Z+.05)
	u._inner.add_child(machine);machine.setup(u,u.info.bench,HallGeometry.tool(u.info.make))
	var job=u._make("机台");u.post._start(job)
	for i in 3:
		v(await ray_at(machine.spot,-45.7),"原车床实际准星")
		machine._rest=0;machine.spot.use();p.touch_keys[KEY_E]=1.0
		for j in 1200:
			machine.run(1.0/60)
			if not machine.live or (i<2 and machine.at>=machine.mark-.02):break
		p.touch_keys.erase(KEY_E);machine.run(1.0/60);job.tick(1.0)
	v(u.post.piece==null and count("加工")==2 and u.post.row().owed>0,"实际两件合格、一件废品，原计件工资和职业加工证据准确")
	await frames(3)
	job=u._make("抽检");u.post._start(job)
	var wrong:=false
	for i in 3:
		if not await actual_ray_use(job.sample,-45.5):break
		if not await actual_ray_use(job.reader,-45.5):break
		if not await actual_ray_use(job.take_spot,-45.5):break
		var good:bool=job.reading>=job.spec[3] and job.reading<=job.spec[4]
		var accept:=good
		if good and not wrong:wrong=true;accept=false
		if not await actual_ray_use(job.trays[accept],-45.5):break
	v(u.post.piece==null and count("合格质检")==1 and u.qc_errors==1,"实物读数、取回与正确分流才记合格质检，错分不记")
func run()->void:
	if not OS.get_user_data_dir().contains("/.godot/test/"):quit(2);return
	light_setup();p.set_physics_process(false);p.can_drive=true
	p.life.data.enabled=false;p.life.data.erase("story");p.life.data.trade={}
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
	w.reset()
	await bench_and_quality()
	u.ready_=false;u.worker_career.fold();u.orders.fold()
	print("机械厂职业实际几何准星：",passed,"项通过，",fails,"项失败")
	quit(0 if fails==0 else 1)
