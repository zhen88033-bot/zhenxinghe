extends "res://工具/碰撞测试.gd"

func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	travel = current_scene.get_node("界面").travel
	flow = travel.get_node("街上")
	p = travel.player
	travel.day_night.running = false
	travel.day_night.hour = 11
	travel.day_night.date = travel.day_night.day_of(2026,9,7)
	travel.arrange(true)
	p.set_physics_process(false)
	p.global_position = Vector3.ZERO
	await frames(3)
	var a = flow.cars[0]
	line_up(flow,a,38)
	p.global_position = to_world(a.position)+Vector3.UP*30
	await frames(3)
	clear()
	var original: Mesh = a.mesh
	for pair in [[2.5,1],[5.0,2],[8.0,3],[12.0,4]]:
		line_up(flow,a,38)
		a.stun = 99
		a.speed = 0
		await frames(2)
		a.position.y += .35
		flow._throw(a,Vector3.DOWN*pair[0],Vector3.ZERO,null,0)
		await frames(25)
		var fx = a.wreck.damage
		var stage: int = fx.stage if fx else 0
		check(stage==pair[1],"下落 %s m/s，实际阶段 %d"%[pair[0],stage])
		if stage==3:
			a.held_up = true
			a.wreck.freeze = true
			await frames(370)
			check(fx.stage==4 and fx.burst!=null,"事故处理期间正常引爆")
			a.held_up = false
		flow._drop(a)
		check(a.mesh==original and not a.wreck,"复用恢复原网格")
		await frames(2)
	line_up(flow,a,38)
	a.stun = 99
	a.speed = 0
	var b = flow.cars[3]
	b.edge = a.edge
	b.show()
	b.lane = a.lane
	b.offset = a.offset
	b.along = a.along+5.1
	flow._place(b,0)
	b.stun = 99
	b.speed = 0
	await frames(2)
	a.position.y += .4
	flow._throw(a,Vector3.DOWN*12,Vector3.ZERO,null,0)
	await frames(18)
	check(b.wreck!=null and b.wreck.linear_velocity.length()>0.1,"邻车受到冲击")
	await frames(110)
	check(b.wreck!=null and b.wreck.damage and b.wreck.damage.stage==4,"邻车延迟连爆")
	clear()
	print("街车落地失败 ",failed)
	quit(int(failed))
