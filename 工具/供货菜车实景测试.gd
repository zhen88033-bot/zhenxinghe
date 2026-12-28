extends SceneTree
const S:=preload("res://脚本/供货链账.gd")
const C:=preload("res://脚本/供货零售.gd")
var failures:=0
var total:=0
func _initialize():run.call_deferred()
func check(ok:bool,label:String):
	total+=1
	print(label," ",ok)
	if not ok:failures+=1
func frames(n:int):
	for i in n:await physics_frame
func run():
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var hud=current_scene.get_node("界面")
	var p:Player=hud.player
	var w:Travel=hud.travel
	hud.day_night.running=false;hud.day_night.date=DayNight.day_of(2026,10,14);hud.day_night.hour=8
	w.arrange(true)
	await frames(30)
	var unit=w.city.units.filter(func(u):return u.trade=="批零" and u.id==1)[0]
	var ch=unit.chain_truck
	unit.set_physics_process(false)
	p.global_position=w.city.to_global(unit.destination+Vector3(10,.3,9));p.velocity=Vector3.ZERO
	w._surround(true)
	await frames(25)
	var tick:=C.now(hud.day_night)
	check(S.deposit(p.life,"f1","veg",12,"NPC真实菜源",tick),"农场实际到货")
	ch._start()
	check(ch.npc_id>0 and is_instance_valid(ch.truck) and is_instance_valid(ch.truck.ride),"NPC实体货车出发")
	if ch.npc_id<=0 or not is_instance_valid(ch.truck.ride):
		quit(1);return
	var id:int=ch.npc_id
	var tr=ch.truck
	var start:float=tr.at
	tr.set_physics_process(false)
	check(S.get_shipment(p.life,id).stage=="transit" and S.available(p.life,"f2","veg")==0,"未到车不得加库存")
	var unloaded:=false
	for i in 1800:
		if ch.npc_id<0:break
		# 加速真实车辆的测试不冻结环境车索引成为假路障；原信号及实体路线仍完整。
		tr.flow.cross.elapsed+=.2
		tr.flow._cells.clear()
		tr.flow._crowds.clear()
		tr.flow._near_cars.clear()
		tr.flow._near_walkers.clear()
		tr._physics_process(.2)
		ch.tick(.2,false)
		if ch.step=="验收" and not unloaded:
			unloaded=true
			check(tr.at>start+200 and ch.worker.global_position.distance_to(ch._destination())<80 and S.available(p.life,"f2","veg")==0,"实车走到市场，卸货前仍无货")
		if i%10==0:await physics_frame
	if not unloaded and is_instance_valid(tr.ride):
		print("未到站 ",tr.state," at ",tr.at," goal ",tr._routes["去"].goal," speed ",tr.ride.speed," signal ",tr.flow.stop_distance(tr.ride.position,-tr.ride.basis.z,tr.ride.half))
	check(unloaded,"有实体卸货同事")
	check(S.get_shipment(p.life,id).stage=="accepted" and S.totals(p.life,"f2","veg").accepted==12,"搬到市场实际签收")
	check(S.available(p.life,"f1","veg")==0 and S.available(p.life,"f2","veg")+S.totals(p.life,"f2","veg").used==12,"唯一菜账守恒")
	print("NPC F1 REAL ",total," assertions, failures ",failures)
	quit(1 if failures else 0)