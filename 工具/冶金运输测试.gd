extends "res://工具/供货运输测试.gd"
## 按真实路线逐步推进两台货车，沿用运输专项的交通模拟与验收方法。
func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await frames(8)
	hud = current_scene.get_node("界面")
	world = hud.travel
	p = world.player
	s = hud.freight.supply
	s.auto = false
	hud.freight.auto = false
	world.arrange(true)
	world.day_night.running = false
	world.day_night.hour = 11
	await frames(12)
	for leg in ["steel_machine","steel_build"]:
		var dest: String = Book.LEGS[leg][1]
		var sku: String = Book.LEGS[leg][2]
		await place(s.stations.c10.point+Vector3(0,.15,1.2))
		check(Book.deposit(p.life,"c10",sku,1,"fixture:"+leg,s.now()) and s.start(leg),leg+" 建单")
		if failed: break
		var j: Dictionary = s.active.values()[0]
		check(await advance_job(j,"在途",1200),leg+" 实货装车")
		if failed: break
		await place(s.rack_front(dest)+Vector3(3,.12,1))
		check(await advance_job(j,"搬入收发点",11000),leg+" 货车抵达")
		if failed: break
		check(await advance_job(j,"待验收",1200),leg+" 搬到收发台")
		if failed: break
		check(s.accept_job(j,dest) and Book.available(p.life,dest,sku)==1,leg+" 验收入库")
		s.clear_job(j)
		await frames(4)
	print("C10 运输 ",passed," 项，失败 ",failed)
	quit(int(failed))
