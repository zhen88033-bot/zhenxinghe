extends SceneTree
const Book := preload("res://脚本/供货链账.gd")
const Saves := preload("res://脚本/存档.gd")
var hud
var world: Travel
var p: Player
var s
var passed := 0
var failed := false
func _initialize() -> void: run.call_deferred()
func check(ok: bool,words: String) -> void:
	print(words," ",ok)
	if ok: passed+=1
	else: failed=true;push_error(words)
func frames(n: int) -> void:
	for i in n: await physics_frame
func place(at: Vector3) -> void:
	p.global_position=at-world.origin()
	p.velocity=Vector3.ZERO
	world._surround(true)
	await frames(10)
func advance_job(j: Dictionary, until: String, steps: int, dt := .2) -> bool:
	# 在主场景真实组件中推进游戏模拟时间，仍逐步调用原车道驱动与装卸逻辑。
	s.set_physics_process(false)
	j.truck.set_physics_process(false)
	var old_phase: String=j.phase
	for i in steps:
		if j.phase==until: break
		if not s.active.has(j.id): break
		# 受控复现：手动加速货车时不冻结旁车成假路障；仍使用实际信号、玩家避让和原道路路径。
		j.truck.flow.cross.elapsed += dt
		if j.phase=="在途":
			j.truck.flow._cells.clear()
			j.truck.flow._crowds.clear()
			j.truck.flow._near_cars.clear()
			j.truck.flow._near_walkers.clear()
		j.truck._physics_process(dt)
		s.tick_job(j,dt)
		if j.phase!=old_phase:
			print("  #",j.id," phase ",old_phase," -> ",j.phase," at ",j.truck.at if is_instance_valid(j.truck) else -1)
			old_phase=j.phase
		if i%8==0: await physics_frame
	s.set_physics_process(true)
	if is_instance_valid(j.truck): j.truck.set_physics_process(true)
	if j.phase!=until and is_instance_valid(j.truck) and is_instance_valid(j.truck.ride):
		print("  实车未到 state ",j.truck.state," at ",j.truck.at," / ",j.plan.route.goal," speed ",j.truck.ride.speed," pos ",j.truck.ride.position," signal ",j.truck.flow.stop_distance(j.truck.ride.position,-j.truck.ride.basis.z,j.truck.ride.half))
	return j.phase==until
func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await frames(10)
	hud=current_scene.get_node("界面")
	world=hud.travel
	p=world.player
	s=hud.freight.supply
	s.auto=false
	hud.freight.auto=false
	world.arrange(true)
	world.day_night.running=false
	world.day_night.hour=11.0
	p.life.data.enabled=true
	await frames(12)
	check(s.stations.size()==22,"实际收货点数量 "+str(s.stations.size()))
	for id in s.stations: print("站点 ",id," gate ",s.stations[id].gate," rack ",s.stations[id].point)
	check(not s.start("milk_shop") and s.active.is_empty(),"无货不发车")
	check(not s.start("milk_raw") and s.active.is_empty(),"不抢外部实体车的单")
	var routes := []
	for leg in Book.LEGS:
		if Book.LEGS[leg][5]=="external": continue
		var r: Dictionary=s.route_for(leg)
		check(not r.is_empty(),"真实有向车路 "+leg+" 长度 "+str(r.get("meters",0)))
		if not r.is_empty(): routes.append(leg)
	if not "milk_shop" in routes: quit(1);return
	var now: int=s.now()
	Book.deposit(p.life,"hub","milk_box",3,"transport_fixture_hub",now)
	await place(s.stations.hub.point+Vector3(0,.15,1.2))
	check(s.start("milk_shop"),"已验证路线后真实建单")
	var j: Dictionary=s.active.values()[0]
	var id: int=j.id
	var identity: int=j.cargo.get_instance_id()
	check(Book.available(p.life,"hub","milk_box")==0 and Book.get_shipment(p.life,id).stage=="reserved","源货确实扣预留")
	check(not s.accept_job(j,"f3") and not s.accept_at("f3"),"未装运/错点拒收")
	check(await advance_job(j,"在途",1200),"工人实际搬到车后再发车")
	if j.phase!="在途": quit(1);return
	check(j.cargo.get_parent()==j.truck.ride and j.cargo.get_instance_id()==identity and Book.get_shipment(p.life,id).stage=="transit","同一 manifest实体在车上")
	var at: float=j.truck.at
	check(await advance_job(j,"搬入收发点",3500),"沿真实路网车辆实际抵达")
	if j.phase!="搬入收发点": quit(1);return
	check(j.truck.at>at+20 and Book.get_shipment(p.life,id).stage=="transit" and Book.available(p.life,"f3","milk_box")==0,"实际走了路，车到路边仍在途，不增加库存")
	await place(j.worker.position+Vector3(0,.1,1.1))
	check(s.take_from_worker(j) and p.spare==j.drop and j.cargo.get_instance_id()==identity and j.cargo.get_parent()==p.cam,"可亲自接同一实物货单")
	s.return_to_worker(j)
	check(j.cargo.get_parent()==j.worker and p.spare==null,"玩家自主归还继续NPC交接")
	await place(s.rack_front("f3")+Vector3(3.0,.12,1.0))
	check(await advance_job(j,"待验收",1200),"同一货物经真实货员步行卸到目的收发站")
	if j.phase!="待验收": quit(1);return
	check(Book.get_shipment(p.life,id).stage=="arrived","末段货物实际抵达收发台才确认到站")
	await place(s.stations.f3.point+Vector3(0,.12,1.0))
	check(j.cargo.get_instance_id()==identity and not s.accept_job(j,"hub"),"同一实体货单与错站拒收")
	check(s.accept_at("f3") and Book.available(p.life,"f3","milk_box")==3 and not s.accept_job(j,"f3"),"实际E签收一次，入真实终端数量")
	await frames(10)
	s.clear_job(j)
	if not "wool_raw" in routes: quit(1);return
	Book.deposit(p.life,"farm_wool","wool",4,"transport_fixture_wool",now)
	world.arrange(false)
	await place(s.stations.farm_wool.point+Vector3(0,.12,1.0))
	check(s.start("wool_raw"),"村城真实装运路线建单")
	var rural: Dictionary=s.active.values()[0]
	var rid: int=rural.id
	check(await advance_job(rural,"在途",1200),"场部实际装货")
	if rural.phase!="在途": quit(1);return
	var start_pos: Vector3=rural.truck.ride.position
	s.set_physics_process(false)
	rural.truck.set_physics_process(false)
	for i in 420:
		rural.truck.flow._cells.clear()
		rural.truck.flow._crowds.clear()
		rural.truck.flow._near_cars.clear()
		rural.truck.flow._near_walkers.clear()
		rural.truck.flow.cross.elapsed+=.2
		rural.truck._physics_process(.2)
		s.tick_job(rural,.2)
		if i%10==0: await physics_frame
	s.set_physics_process(true)
	rural.truck.set_physics_process(true)
	var gate_m: float=rural.plan.route.acc[3]
	print("  村车实际行驶 ",rural.truck.at,"m；农场门累计 ",gate_m,"m；当前坐标 ",rural.truck.ride.position)
	check(start_pos.distance_to(rural.truck.ride.position)>60 and rural.truck.at>gate_m+4.0,"村里实际开过农场门接入公路")
	check(Saves.save_game(current_scene,world.dream,world),"在途供货存档")
	check(Saves.restore(current_scene,world.dream,world)=="已读取存档","供货存档恢复")
	check(Book.get_shipment(p.life,rid).stage=="transit" and Book.available(p.life,"farm_wool","wool")==0,"在途恢复不重复扣/发货")
	world.arrange(true)
	await place(s.stations.c3.point+Vector3(0,.12,1.0))
	var restored: Dictionary=Book.get_shipment(p.life,rid).merged({id=rid})
	check(s.restore_job(restored,s.route_for("wool_raw")),"恢复原货单实体车与已确认路线")
	var rj: Dictionary=s.active[rid]
	world.day_night.advance_time(float(restored.due-s.now()+1))
	s.catch_up(rj,restored)
	check(rj.truck.at<rj.plan.route.goal and Book.available(p.life,"c3","wool")==0 and Book.get_shipment(p.life,rid).stage=="transit","离屏进度不瞬移入库，目的地仍需驾驶到达")
	check(await advance_job(rj,"搬入收发点",5000),"村货最后进城实体车到目标")
	if rj.phase!="搬入收发点": quit(1);return
	check(await advance_job(rj,"待验收",1200),"厂门口实际送达货架")
	if rj.phase!="待验收": quit(1);return
	await place(s.stations.c3.point+Vector3(0,.12,1.1))
	check(s.accept_at("c3") and Book.available(p.life,"c3","wool")==4,"真实农村供货终点签收")
	check(Book.valid(Book.data(p.life)),"统一账合法")
	print("供货运输专项通过 ",passed," 项，失败 ",failed)
	quit(1 if failed else 0)