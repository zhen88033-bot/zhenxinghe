extends SceneTree
## 路上的车：招手停下、司机开门下车、走过去坐进去开、丢下走远后收回；上下车时车门和人的动作。
## APPDATA 隔离到 .godot/test/ 后，用 --headless --fixed-fps 60 运行。
var failures := 0
var p: Player

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func ticks(n: int) -> void: for i in n: await physics_frame

func aim(at: Vector3) -> void:
	p._slip = Vector3.ZERO
	p._look(0.016)
	var v := (at-p.cam.global_position).normalized()
	p.look_to(atan2(-v.x,-v.z),asin(v.y))
	p._look(0.016)
	p._find_target()

func press(k: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.pressed = true
	p._unhandled_input(e)

func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var travel := current_scene.get_node("远行") as Travel
	var flow = travel.get_node("街上")
	p = travel.player
	p.third_person = false
	travel.day_night.running = false
	travel.day_night.hour = 11
	travel._shift(true)
	travel._floor(true)
	var words := []
	travel.notice.connect(func(t): words.append(t))
	p.global_position = travel.city.to_global((travel.city.get_node("进城的地方") as Node3D).position)
	await ticks(120)
	var done := {}
	for title: String in ["轿车","出租","越野","两厢","面包","货车"]:
		# 找一辆正开着的，站到它前头路边
		var car = null
		for again in 40:
			for a in flow.cars:
				if a.style==title and a.visible and a.turn.is_empty() and a.speed>2 and flow._lengths[a.edge>>1]-a.along>45: car = a
			if car: break
			# 街上眼下没有这种车，就借一辆别的换个样子没意思，挪一个地方再等
			await ticks(30)
		if not car:
			print("街上没碰到 ",title,"，直接放一辆")
			for a in flow.cars:
				if a.style!=title: continue
				for b in flow.cars:
					if b.visible and b.turn.is_empty() and flow._lengths[b.edge>>1]-b.along>45:
						a.edge = b.edge
						a.lane = b.lane
						a.along = b.along
						a.plan = {}
						flow._drop(b)
						flow._place(a,0.01)
						a.show()
						a.speed = 5
						car = a
						break
				if car: break
		check(car!=null,"找得到"+title)
		if not car: continue
		p.set_physics_process(false)
		var beside := func() -> Vector3: return car.global_transform*Vector3(-car.wide-1.1,0.1,-0.4)
		p.global_position = beside.call()
		for i in 30:   # 刚瞬移过来，远处的车隔几步才轮到一回
			p.global_position = beside.call()
			await physics_frame
			if car.shell.collision_layer&2: break
		var aside := func() -> void:   # 隔壁车道并排停着的，会挡在准星前头
			for q in flow.cars+flow.riders:
				if q!=car and q.visible and q.position.distance_to(car.position)<q.half+car.half+3 and absf((car.global_transform.affine_inverse()*q.global_position).x)>car.wide:
					flow._drop(q)
					q.shell.collision_layer = 0
		aside.call()
		p.global_position = beside.call()
		await physics_frame
		p.global_position = beside.call()
		for i in 5:   # 公交并排停在旁边也会挡着
			aim(car.global_transform*Vector3(-car.wide*0.9,0.7,-0.3))
			var hit = p.ray.get_collider()
			if hit==car.shell or not hit or not hit.is_in_group(DriveVehicle.MOVING): break
			hit.collision_layer = 0
		check(p.target==car.shell,"%s开过来对得准 %s"%[title,p.target])
		check(car.shell.prompt().begins_with("招手") or car.speed<0.4,title+"提示招手")
		car.speed = maxf(car.speed,2.0)   # 正排队停着的，招手就当场借出来了；这里要看的是停车
		flow.ask(car)
		var last := 0
		for i in 800:   # 正在过路口的，过完才停
			last = i
			aside.call()
			p.global_position = beside.call()
			await physics_frame
			if car.speed==0 and car.turn.is_empty(): break
		check(car.speed==0,"%s停下来了，用了 %d 步"%[title,last])
		if car.speed>0: continue
		var where: Transform3D = car.global_transform
		var coat: Color = car.coat
		aside.call()
		await physics_frame
		for i in 5:   # 公交并排停在旁边也会挡着
			aim(car.global_transform*Vector3(-car.wide*0.9,0.7,-0.3))
			var hit = p.ray.get_collider()
			if hit==car.shell or not hit or not hit.is_in_group(DriveVehicle.MOVING): break
			hit.collision_layer = 0
		check(p.target==car.shell and p.target.prompt().contains("借"),title+"停稳了提示借车")
		press(KEY_E)
		check(not car.visible and flow.lent.size()>0,title+"换成了能开的车")
		var v: DriveVehicle = flow.lent[-1]
		check(v.global_position.distance_to(where.origin)<0.05 and (v.global_basis.x+where.basis.z).length()<0.05,title+"原地不动、车头没变")
		check(v.get_node("车架/车身").get_instance_shader_parameter("coat")==coat,title+"颜色没变")
		check(v.doors[-1.0].goal==1,title+"司机开门")
		var men: Array = flow.people.filter(func(a): return a.visible and a.bail)
		check(men.size()>0,title+"司机往人行道走")
		for a in men: check(a.neighbor.job in ["上班族","店员","街坊"],title+"开车的是大人 "+a.neighbor.job)
		await ticks(90)
		check(v.doors[-1.0].at>0.9 and v._skins[0].visible,title+"门开着")
		p.global_position = v.global_transform*Vector3(0.3,0.05,-(v._shape.shape.size.z/2+0.8))
		await ticks(2)
		aim(v.global_transform*Vector3(-0.9,0.8,-v._shape.shape.size.z/2))
		if p.target is DriveVehicle: press(KEY_E)
		else:   # 旁边正好停着别的街车，挡在准星前头
			check(p.target==null or p.target.has_method("bumped"),"%s对准车 %s"%[title,p.target])
			v.use()
		check(men.any(func(a): return a.visible),title+"司机没有凭空不见")
		check(p.riding==v,title+"坐进去了")
		check(p.climbing() and p._slip.length()>0.5,title+"有上车的过程")
		p.set_physics_process(true)
		await ticks(260)
		check(not p.climbing() and p._slip.length()<0.03,title+"坐好了")
		check(v.doors[-1.0].at==0 and not v._skins[0].visible,title+"门关上了")
		p.set_physics_process(false)
		for q in flow.cars+flow.riders:   # 前后左右堵着的车挪开，只看这辆自己走不走
			if q.visible and q.global_position.distance_to(v.global_position)<16:
				flow._drop(q)
				q.shell.collision_layer = 0
		for b in flow.buses.live: if b.a.global_position.distance_to(v.global_position)<22: b.solid.collision_layer = 0
		for q in flow.lent: if q!=v and q.global_position.distance_to(v.global_position)<16: q.collision_layer = 0
		for q in men: check(not q.visible or absf(v.to_local(q.global_position).z)>0.9 or absf(v.to_local(q.global_position).x)>v._shape.shape.size.x/2,title+"司机没从车里穿过去")
		var from := v.global_position
		var way := 1
		if v.test_move(v.global_transform,v.global_basis.x*1.5):   # 正对着路边的墩子，那就倒出来
			way = -1
			print("  往后倒 ",title)
		for i in 60: p._ride_move(way,0,false,1.0/60)
		check(absf(v.speed)>1.5 or v.global_position.distance_to(from)>0.5,"%s开得动 %.1f"%[title,v.speed])
		for i in 300:
			p._ride_move(0,0,true,1.0/60)
			if v.speed==0: break
		check(p.life.data.car!=title and not p.life.data.fleet.has(title),title+"不算玩家自家的车")
		v.leave()
		check(p.riding==null,title+"下得来")
		var out := p.global_position
		for i in 120:
			p.step_move(0,0,0,false,1.0/60)
			await physics_frame
		check(not p.climbing() and v.doors[-1.0].at<=1,title+"下车站稳")
		done[title] = v
		print(title," 查完")
	for i in 900:
		if not flow.people.any(func(a): return a.visible and a.bail): break
		await physics_frame
	check(not flow.people.any(func(a): return a.visible and a.bail),"司机都走到人行道上了")
	check(flow.lent.size()<=flow.LEND,"借出去的车有数")
	# 副驾那侧上车也走得进去；边走边上不会卡住
	if done.size():
		var v: DriveVehicle = flow.lent[-1]
		p.global_position = v.global_transform*Vector3(0.3,0.05,v._shape.shape.size.z/2+0.8)
		v.use()
		check(v.doors[1.0].goal==1 and v.doors[-1.0].goal==0,"从右边上开的是右门")
		for i in 200: p._ride_move(0,0,false,1.0/60)
		check(not p.climbing() and p._slip.length()<0.05 and v.to_local(p.cam.global_position).z<0,"从右边挪到驾驶位")
		v.release()
		# 年纪不够
		p.can_drive = false
		for a in flow.cars:
			if a.visible:
				var n: int = flow.lent.size()
				flow.ask(a)
				check(a.hail==0 and flow.lent.size()==n,"没到年纪借不了")
				break
		p.can_drive = true
		# 走远了收回
		p.global_position += Vector3(700,0,0)   # 借来的几辆散在几百米里
		for q in flow.lent: q.set_meta("空着",24.5)
		await ticks(200)
		check(flow.lent.is_empty(),"走远了司机把车开走 %d"%flow.lent.size())
	print("借车测试失败数 ",failures)
	quit(failures)
