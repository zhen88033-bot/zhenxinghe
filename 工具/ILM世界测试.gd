extends "res://工具/楼宇岗位测试.gd"
## 正式主场景中由 _physics_process 自主触发，无玩家点击或测试直接完成。
const Ledger := preload("res://脚本/ILM服务账.gd")
var passed:=0
func verify(ok: bool,s: String) -> void:
	check(ok,s)
	if ok: passed+=1
func watch(u,near: Vector3,member: String,seconds: float) -> void:
	var initial:int=Ledger.peek(p.life,String(u.name)).get("done",0)
	var active_seen:=false
	var real_walk:=false
	var home:=Vector3.ZERO
	for i in int(seconds*60):
		p.global_position=u.to_global(near)
		p.velocity=Vector3.ZERO
		await physics_frame
		var c=u.get(member)
		if c and c.active():
			if not active_seen:
				active_seen=true
				home=c.w.at
			if c.w.at.distance_to(home)>.2:real_walk=true
		if Ledger.peek(p.life,String(u.name)).get("done",0)>initial:break
	verify(active_seen and real_walk,String(u.name)+" 主场景世界帧自然领单并走路")
	verify(Ledger.peek(p.life,String(u.name)).get("done",0)==initial+1,String(u.name)+" 主场景实际完整工序只验收一次")
	verify(u.post.piece==null and u.post.row().owed==0,String(u.name)+" 玩家未被派单或加工资")
func run() -> void:
	if not OS.get_user_data_dir().contains("/.godot/test/"):
		quit(2);return
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await frames(6)
	ui=current_scene.get_node("界面")
	world=ui.travel
	p=world.player
	p.life.data.enabled=true
	world.day_night.running=false
	world.day_night.hour=11
	world.arrange(true)
	p.set_physics_process(false)
	await frames(30)
	var target_names:=["星华共享骑行维护站","星河大学检测实训台","近郊气象观测站"]
	for title in target_names:
		var matches=world.city.units.filter(func(u):return String(u.name)==title)
		verify(matches.size()==1,title+" 实际开放世界位置")
		if matches.is_empty():continue
		var u=matches[0]
		await watch(u,Vector3(4,0,1) if title==target_names[0] else Vector3(0,0,1.7),"ilm_field_crew" if title==target_names[0] else "ilm_lab_crew",50)
	var tower:=Tower.new()
	var layout:=fixture()
	tower.setup(layout,world.city)
	world.city.add_child(tower)
	for floor in layout.storeys:
		if "程序员" not in Order.roles(Folk.firm(layout,floor).n):continue
		tower.furnish(floor)
		while not tower._later.is_empty():tower._process(0)
		await frames(3)
		var matches=tower.office_jobs.filter(func(u):return u.role=="程序员")
		verify(matches.size()==1,"真实写字楼程序员工作台已加载")
		if not matches.is_empty():
			await watch(matches[0],Vector3(.1,0,2.5),"ilm_crew",60)
		break
	verify(Ledger.valid(p.life.data.trade.ilm_service),"主场景实际同事业务账有效")
	print("ILM主场景：",passed,"项通过，",fails,"项失败")
	quit(0 if fails==0 else 1)
