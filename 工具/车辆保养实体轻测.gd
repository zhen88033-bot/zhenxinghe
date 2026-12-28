extends SceneTree
const Street:=preload("res://脚本/商业街.gd")
const Care:=preload("res://脚本/车辆保养现场.gd")
const E:=preload("res://脚本/店铺经营.gd")
const Art:=preload("res://脚本/卖场造型.gd")
var n:=0
var fail:=0
var p:Player
var s:Node3D
var v:DriveVehicle
var gas:Node3D
var repair:Node3D
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	n+=1
	print("通过 " if ok else "失败 ",msg)
	if not ok:fail+=1
func aim(node:Node3D,at:Vector3)->bool:
	p.global_position=at
	for i in 2:await physics_frame
	var d:Vector3=(node.global_position-p.eye()).normalized()
	p.look_to(atan2(-d.x,-d.z),asin(d.y))
	for i in 2:await physics_frame
	p._find_target()
	if p.target!=node:
		print("命中",p.target," 目标",node)
		return false
	node.use()
	return true
func complete(node:Node3D)->void:
	p.touch_keys[KEY_E]=1.0
	s.vehicle_service._process(float(Care.DURATIONS[node.action])+.1)
	p.touch_keys.clear()
func run()->void:
	p=preload("res://场景/玩家.tscn").instantiate()
	root.add_child(p);p.set_physics_process(false)
	p.life.data.cash=150;p.life.data.enabled=true
	s=Street.new()
	s.player=p;s.clock=DayNight.new();s.clock.date=20000;s.clock.hour=12
	s.daily=preload("res://脚本/生活面板.gd").new()
	s.daily.world=Travel.new();s.daily.world.in_city=true
	s.services={"加油":"g01","修车":"g02","改装":"g02","喷漆":"g02"}
	root.add_child(s);s.set_process(false);s.set_physics_process(false)
	gas=Node3D.new();repair=Node3D.new();repair.position=Vector3(25,0,0)
	s.add_child(gas);s.add_child(repair)
	s.rooms={"加油站":gas,"汽修店":repair}
	s.shopping.street=s;s.shopping.p=p
	for id in ["g01","g02"]:
		var staff:=Node3D.new();s.add_child(staff);s.shopping.staff[id]={"node":staff,"title":"员工"}
	var pump:=Art.new().point(s.shopping,gas,"g01","加油",Vector3(6,1.46,11.39),Vector3(.66,.52,.12))
	var bench:=Art.new().point(s.shopping,repair,"g02","修车",Vector3(0,.54,-1.93),Vector3(1.68,1.08,.75))
	s.vehicle_service=Care.new();s.add_child(s.vehicle_service);s.vehicle_service.setup(s);s.vehicle_service.set_process(false)
	v=preload("res://物件/跑车.tscn").instantiate()
	root.add_child(v);v.set_physics_process(false)
	v.model="验收私家车";p.life.data.car=v.model;s.cars.append(v)
	v.fuel=23;v.condition=57;p.life.vehicle(v.model).fuel=23.0;p.life.vehicle(v.model).condition=57.0
	s.sync()
	var cash:int=p.life.data.cash
	check(not s.transact("加油").contains("完成") and v.fuel==23 and p.life.data.cash==cash,"直接调用不再远程加油")
	v.global_position=Vector3(90,0,90)
	check(await aim(pump,Vector3(6,.08,12.86)) and s.vehicle_service.work==null,"实际车不在场不能开始")
	v.global_position=gas.to_global(Vector3(6,0,16.7))
	check(await aim(pump,Vector3(6,.08,12.86)) and s.vehicle_service.work==pump,"实际准星启动已停好车辆的加油")
	p.touch_keys[KEY_E]=1.0;s.vehicle_service._process(.8);p.touch_keys.clear();s.vehicle_service._process(.1)
	check(s.vehicle_service.work==null and v.fuel==23 and p.life.data.cash==cash,"松开取消不收费不加油")
	await aim(pump,Vector3(6,.08,12.86))
	v.global_position=Vector3(90,0,90)
	complete(pump)
	check(v.fuel==23 and p.life.data.cash==cash,"中途车辆离开取消")
	v.global_position=gas.to_global(Vector3(6,0,16.7))
	await aim(pump,Vector3(6,.08,12.86))
	var sale:int=p.life.data.shops.stores.g01.sales
	complete(pump)
	check(v.fuel==100 and p.life.vehicle(v.model).fuel==100 and p.life.data.cash==cash-12 and p.life.data.shops.stores.g01.sales==sale+12,"完成实物保养，车体车队现金营业额一次真实更新")
	await aim(pump,Vector3(6,.08,12.86));complete(pump)
	check(p.life.data.cash==cash-12,"重复加已满车辆不扣费")
	check(not s.transact("修车").contains("完成") and v.condition==57,"远程维修拒绝")
	v.global_position=repair.to_global(Vector3(0,0,8.7))
	check(await aim(bench,repair.to_global(Vector3(0,.08,-.31))) and s.vehicle_service.work==bench,"实际修车台识别停入门前车位")
	p.touch_keys[KEY_W]=1.0;complete(bench);p.touch_keys.clear()
	check(v.condition==57,"走动退出维修")
	await aim(bench,repair.to_global(Vector3(0,.08,-.31)));complete(bench)
	check(v.condition==100 and p.life.vehicle(v.model).condition==100 and p.life.data.cash==cash-27,"实车修复、记录和收费一致")
	check(not p.locked and p.life.valid(p.life.data),"保养过程不锁定玩家，旧车队存档合法")
	print("车辆养护实体测试 ",n," 项，失败 ",fail)
	quit(0 if fail==0 else 1)
