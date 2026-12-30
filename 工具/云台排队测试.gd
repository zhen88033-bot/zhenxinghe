extends "res://工具/游乐园测试.gd"
func run():
	var scene = Node3D.new()
	root.add_child(scene)
	var plaza = Node3D.new()
	plaza.name = "星华广场实景"
	scene.add_child(plaza)
	park = Park.new()
	scene.add_child(park)
	park.build()
	p = load("res://场景/玩家.tscn").instantiate()
	scene.add_child(p)
	travel = Travel.new()
	var shell := Node.new()
	shell.add_child(travel)
	travel.player = p
	travel.day_night = DayNight.new()
	travel.day_night.date = DayNight.day_of(2026,6,16)
	travel.day_night.hour = 11
	travel.in_city = true
	travel.day_night.climate = Vector4.ZERO
	ui = {"day_night":travel.day_night}
	park.link(travel)
	p.life.data.cash = 500
	await put(Vector3(-44,0.4,14))
	for q in [Vector2(-44,8),Vector2(-44,-16),Vector2(-44,-24)]:
		check(await walk(q,9) and p.is_on_floor(),"第二条坡道 %s"%at())
	check(absf(at().y-4.16)<0.2,"东坡道可通行")
	var r = park.deck.games[1]
	var flow = park.deck.visitors
	var family = flow.groups[0]
	for i in 1800:
		flow.tick(0.1,at())
		if family.state=="排队": break
	check(family in r.line,"亲子到达转杯")
	await walk(Vector2(-38,-24))
	await walk(Vector2(-38,-31.5),6,0.2)
	aim(r.gate,1.3)
	await frames(4)
	check(p.target==r.gate and r.running,"上批游客在玩，能对准售票台")
	press()
	await frames(4)
	check(p in r.line and not p.held and p.life.data.cash==500,"等候不扣款，玩家能走动")
	await walk(Vector2(-38,-25))
	await frames(5)
	check(p not in r.line and p.life.data.cash==500,"走出队道自动取消")
	check(await until(func(): return not r.running and r.line.is_empty() and not r.seats[0].guest,80),"前面各批下车")
	await walk(Vector2(-38,-31.4),6,0.2)
	aim(r.gate,1.2)
	await frames(3)
	press()
	await frames(25)
	check(p.held and p.life.data.cash==492,"购票只扣一次")
	press()
	await frames(130)
	check(not p.held and p.life.data.cash==500,"发车前可退票")
	park.set_physics_process(false)
	travel.day_night.free()
	shell.free()
	print("排队测试失败 ",failed)
	quit(int(failed>0))
