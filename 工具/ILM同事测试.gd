extends "res://工具/楼宇岗位测试.gd"
## 复用项目的实体楼宇轻量夹具；所有NPC真实构建、移动、触碰模型与验收。
const Crew := preload("res://脚本/ILM同事.gd")
const Ledger := preload("res://脚本/ILM服务账.gd")
const Field := preload("res://脚本/商务外勤.gd")
const LabSite := preload("res://脚本/科教公益.gd")
var n := 0
func verify(ok: bool,s: String) -> void:
	check(ok,s)
	n+=int(ok)
func run() -> void:
	if not OS.get_user_data_dir().contains("/.godot/test/"):
		quit(2);return
	light_setup()
	p.set_physics_process(false)
	p.can_drive=true
	p.life.data.enabled=true
	world.day_night.date=DayNight.day_of(2026,12,28)
	world.day_night.hour=10.0
	var tower := Tower.new()
	var layout:=fixture()
	tower.setup(layout,world.city)
	world.city.add_child(tower)
	var visited: Dictionary={}
	for floor in layout.storeys:
		var roles:=Order.roles(Folk.firm(layout,floor).n)
		if roles.is_empty() or roles.all(func(r):return visited.has(r)):continue
		tower.furnish(floor)
		while not tower._later.is_empty(): tower._process(0)
		await frames(2)
		for u in tower.office_jobs:
			if visited.has(u.role): continue
			visited[u.role]=true
			u.set_physics_process(false)
			p.global_position=u.to_global(Vector3(0,0,3))
			await frames(1)
			var c=u.ilm_crew
			var pay: int=u.post.row().owed
			c.cooldown=0
			c.tick(.1,true)
			verify(c.active() and c.order!=null and is_instance_valid(c.w.actor) and is_instance_valid(c.q.actor),u.role+" 同事真正领单及双角色实体")
			var home: Vector3=c.w.at
			for i in 20: c.tick(.1,true)
			verify(c.w.at.distance_to(home)>.2 and c.row().done==0,u.role+" 正在走到源单，未提前交付")
			if u.role=="程序员":
				for i in 500:
					c.tick(.1,true)
					if c.row().get("rejected",0)>0: break
				verify(c.row().get("rejected",0)==1 and c.row().done==0,"程序员错误函数真实单元测试退回，不计交付")
			c.cancel()
			verify(not c.active() and c.row().done==0 and u.post.row().owed==pay,u.role+" 玩家接班取消未完成业务不领工资")
			c.cooldown=0
			var proof:=false
			var held:=false
			for i in 900:
				c.tick(.1,true)
				if c.order and c.order.tested: proof=true
				if is_instance_valid(c.receipt) and c.receipt.visible: held=true
				if c.row().get("done",0)>0: break
			verify(proof and held and c.row().done==1,u.role+" 实际验证、手持回执归档、独立验收")
			verify(u.post.row().owed==pay and u.post.piece==null,u.role+" 不污染玩家原工资或任务")
		if visited.size()==Order.ROLES.size():break
	verify(visited.size()==8,"八个办公角色全年龄工位覆盖测试")
	tower.queue_free()
	await frames(2)
	# L外勤真实实体标准模型；以玩家站在场所边缘，NPC自行行动。
	var sites=Field.settle(Transform3D.IDENTITY,Transform3D.IDENTITY)
	for i in sites.size():
		var u=sites[i]
		if i<3:
			u.free()
			continue
		u.transform=Transform3D(Basis.IDENTITY,Vector3(10*(i-3),.08,150+120*(i-3)))
		root.add_child(u)
		world.city.units.append(u)
		u.link(world,ui)
		u.build()
		u.set_physics_process(false)
		p.global_position=u.to_global(Vector3(4,0,1))
		var c=u.ilm_field_crew
		c.cooldown=0
		c.tick(.1,true)
		verify(c.active(),String(u.name)+" 真实同事领单")
		for k in 1800:
			c.tick(.1,true)
			if c.row().get("done",0)>0: break
		verify(c.row().done==1 and u.post.row().owed==0,String(u.name)+" 原实体路线与物件最终验收")
		if i==5: verify(u.bike_mesh.position.distance_to(Vector3(-3.2,0,5.0))<.2 and not u.battery.visible,"共享车确已停架，电池完成更换")
		u.queue_free()
		await frames(1)
	# M2/M3使用真实样本、同一设备、当前天气。
	for id in 2:
		var u=LabSite.new()
		u.configure(id)
		u.inside=true
		u.position=Vector3(20*id,.1,550)
		root.add_child(u)
		u.build()
		u.link(world,ui)
		world.city.units.append(u)
		u.set_physics_process(false)
		p.global_position=u.to_global(Vector3(0,0,1.4))
		var c=u.ilm_lab_crew
		c.cooldown=0
		c.tick(.1,true)
		verify(c.active() and u.sample!=null,String(u.name)+" 同事实际领取样本记录")
		for k in 700:
			c.tick(.1,true)
			if c.row().get("done",0)>0: break
		verify(c.row().done==1 and u.post.row().owed==0,String(u.name)+" 双人复核后实物入正确记录格")
		verify(u.sample.position.distance_to(LabSite.D.STEPS[c.variant+2]+Vector3.UP*1.28)<.03,String(u.name)+" 实物确在正确分类位置")
		u.queue_free()
		await frames(1)
	verify(Ledger.valid(p.life.data.trade.ilm_service),"独立NPC业务账存档校验")
	var copy: Dictionary=p.life.data.trade.ilm_service.duplicate(true)
	var key: String=copy.keys()[0]
	verify(not Ledger.close(p.life,key,copy[key].closed,world.day_night.date,true),"重复验收拒绝")
	print("ILM同事专项：",n,"项通过，",fails,"项失败")
	quit(0 if fails==0 else 1)
