extends "res://工具/物流测试.gd"
func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		quit(2)
		return
	seed(7)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await frames(8)
	ui = current_scene.get_node("界面")
	travel = ui.travel
	p = travel.player
	ui.day_night.running = false
	travel.day_night.hour = 10.2
	travel.arrange(true)
	f = ui.freight
	f.auto = false
	p.life.data.enabled = true
	p.life.data.cash = 500
	await frames(10)
	var crews = ui.phone.city.crews
	check(crews.size()==8,"八个岗位")
	for job in crews:
		var u = crews[job]
		var post = u.post
		p.global_position = u.to_global(Vector3(0,.25,1.65))
		await frames(32)
		print(job," ",u.position," 玩家 ",u.to_local(p.global_position)," ",post._refuse())
		if job=="搬家工" and DisplayServer.get_name()=="headless":
			# Dummy 渲染器无楼房实例。两个门址取自同种子窗口测试，房间用入户落点替代。
			var move = u.next_piece()
			move.homes = [{at=Vector2(-448,434),floor=2},{at=Vector2(-311,335),floor=3}]
			post.trying = true
			post._start(move)
		elif job=="分拣员":
			aim(u.to_global(Vector3(.13,1.1,0)))
			await frames(4)
			check(p.target==u.chief.actor.get_meta("spot"),"能对准领班")
			press()
			check(await until(func(): return ui.asks.asking(),2),"面谈")
			press(KEY_2)
			await frames(2)
			press(KEY_1)
			await frames(3)
			check(post.trying,"应聘后试工")
		else: post._try()
		var piece = post.piece
		check(piece!=null,"试工"+job)
		if not piece: continue
		if post.info().trade=="G1":
			var old = p.life.data.cash
			if job=="外卖骑手":
				p.life.data.job = "万民会堂"
				ui.daily.actions._deliver("万民会堂")
			else: f.earn(20,{"分拣员":"分拣","快递员":"派件","货车司机":"送货到便利店"}[job])
			check(post.row().on and p.life.data.cash==old,"只记一份工钱")
			if job=="分拣员":
				aim(u.to_global(Vector3(1.17,1.12,.33)))
				await frames(4)
				check(p.target and p.target.prompt()=="换上工服，上岗","能对准工服柜")
				press()
				await frames(4)
			else: post.locker()
			check(post.duty and travel.city.at_work()==u,"上岗")
			u.credit(20)
			if job=="分拣员":
				check(await until(func(): return post.piece!=null,6),"等到下一件")
				p.global_position += Vector3(100,0,0)
				post._physics_process(46)
				check(not post.duty and post.row().owed>0,"走远自动交班，保留工钱")
				p.global_position = u.to_global(Vector3(0,.25,1.65))
			post.leave()
			post.meet()
			check(p.life.data.cash>old and post.row().owed==0,"领钱")
		elif job=="地铁站务员":
			var m = ui.metro
			m.enter("星华广场")
			piece.place()
			check(is_instance_valid(piece.item),"站务物件")
			for i in 2:
				if piece.kind==1 and i==1: piece.item.position = piece.poses[1][1]
				m.car.camera.position = piece.item.position+Vector3.UP*1.6
				m.interact()
			check(post.row().on,"站务完成")
			post.locker()
			for kind in [0,1,2]:
				travel.day_night.hour = 22.2 if kind==2 else 10.2
				post._start(u.next_piece())
				var task = post.piece
				task.kind = kind
				task.clear()
				task.place()
				m.onboard = kind==2
				for i in 2:
					if kind==1 and i==1: task.item.position = task.poses[1][1]
					m.car.camera.position = task.item.position+Vector3.UP*1.6
					m.interact()
				check(task.over,"站内操作 %d"%kind)
			m.onboard = false
			travel.day_night.hour = 10.2
			m.leave()
		elif job=="搬家工":
			print(piece.homes)
			check(piece.homes.size()==2,"两户")
			if piece.homes.size()==2: await moving(piece)
		else:
			print(piece.line.n," ",piece.label," ",piece.target," 站数 ",piece.line.stops.size())
			check(piece.line.stops.size()>=2,"线路")
			var car = piece.car
			var bus: bool = job=="公交司机"
			if bus:
				var shared := preload("res://脚本/公交造型.gd").kit()
				check(car._body.mesh==shared.body and car._visual.wheels.mesh==shared.wheels,"实习车使用道路公交车身和车轮")
				check(car._visual.signs.front.text.begins_with(piece.line.n),"实习车显示实际线路")
				car.use()
				check(p.riding==car and car.front-car.rear>6,"能上车驾驶，使用公交轴距")
			else: car.mount(p,false)
			for i in 100:
				if piece.over: break
				car.position = piece.target-travel._city_at
				var at = piece.line.at[piece.index]
				var dir = piece.Bus.point(piece.line,at+1)-piece.Bus.point(piece.line,at-1)
				car.rotation.y = atan2(-dir.z,dir.x)
				car.speed = 2
				piece.service()
				check(piece.stage==0 or job=="出租车司机" and i==1,"未停稳拒绝")
				car.speed = 0
				piece.service()
				if bus:
					piece.service()
					piece.tick(.8)
					check(car._visual.doors[0].position.x>1.28,"停站后打开道路公交滑门")
					if not piece.boarding_ready():
						piece.service()
						check(piece.stage==2,"候车人尚未完成上下车时不关门")
					for j in 1200:
						if piece.boarding_ready(): break
						piece.tick(1.0/60.0)
					check(piece.boarding_ready(),"实际上下车完成")
					piece.service()
			check(piece.over and post.row().on,"完成"+job)
			car.release()
			car.park(car.initial_transform)
			if bus:
				post.locker()
				post._physics_process(3)
				check(post.duty and post.piece and post.piece.car==car,"正式上班仍使用同一辆公交")
				post.leave()
				check(car._visual.signs.front.text=="星华公交场站" and car._visual.doors[0].position.x<1.23,"交班清牌关门")
		post.reset()
		await frames(2)
	help_out()
	check(preload("res://脚本/行业账.gd").valid({}),"空旧账兼容")
	check(preload("res://脚本/行业账.gd").valid(p.life.data.trade),"行业账")
	print("运输失败数 ",failed)
	quit(failed)
class Flat extends Node3D:
	var entry := Node3D.new()
	func _init() -> void: add_child(entry)

func moving(piece) -> void:
	var van = piece.van
	for k in 2:
		var h = piece.homes[k]
		van.position = Vector3(h.at.x,.14,h.at.y)
		var home
		if DisplayServer.get_name()=="headless":
			home = Flat.new()
			travel.city.add_child(home)
		else:
			p.global_position = travel.city.to_global(van.position+Vector3.UP*.2)
			van.position.x += 8
			travel._surround(true)
			await frames(30)
			var t = travel.city.tenants
			check(t.house and t.house.b.at==h.b and t.house.col==h.col,"真实单元门")
			if not t.house: return
			t._fill_flat(h.floor)
			home = t.house.room
		piece.arrange(home)
		check(piece.boxes.size()==2,"住户两处取放位")
		for i in 2:
			if not k:
				if i==1 and piece.fragile:
					piece.touch(i)
					check(not i in piece.packed,"易碎箱缺护垫不能封箱")
					piece.protect()
					check(piece.cushioned,"实物护垫确认")
				piece.touch(i)
				piece.arrange(home)
				piece.touch(i)
				p.global_position = van.to_global(Vector3(-4,0,-.6))
				piece.transfer()
				if i==1:
					check(piece.held()==1,"不能超高")
					p.global_position = van.to_global(Vector3(-4,0,.6))
					piece.transfer()
				piece.arrange(home)
			else:
				piece.transfer()
				piece.touch(i)
				check(piece.held()==1-i,"摆错了不交货")
				piece.touch(1-i)
		if DisplayServer.get_name()=="headless": home.queue_free()
	check(piece.over and not f.carry.held,"搬完两箱")
	van.park(van.initial_transform)

func help_out() -> void:
	var before = p.life.data.cash
	for title in ["枕川站","枕川东站","素塔机场","星华停车楼"]:
		var a = travel.city.get_node(title+"搭手")
		p.global_position = a.global_position
		if title.ends_with("站"):
			a.check_ticket()
			a.scan_ticket()
			a.pick()
			a.handoff()
		elif title=="素塔机场":
			for i in 3:
				a.signal_plane(i)
				a._physics_process(8)
			check(a.plane.position.z==-20,"飞机停准")
		else:
			a.advance("倒车")
			a._physics_process(9.5)
			a.stop_car()
			a.spare()
			a.fit_wheel()
			a.truck.position = a.position+Vector3(8,0,5)
			a.hook()
			a.truck.position = a.position+Vector3(-7,0,26)
			a.release_car()
		check(a.state==99,title+"完成")
		a.reset()
	check(p.life.data.cash==before+96,"四处搭手各结一次")
	var garage = travel.city.get_node("星华停车楼搭手")
	var spot = garage.position+Vector3(28,0,0)
	var car = {global_position=spot,global_transform=Transform3D(Basis.IDENTITY,spot),style="越野",coat=Color.WHITE,trim=Color.BLACK,plate=23.0,half=2.2}
	garage.truck.transform = Transform3D(Basis(Vector3.UP,PI/2),spot+Vector3(0,0,-5.7))
	check(garage.roadside(car),"接手路边故障车")
	garage.hitch_road()
	check(garage.state==5,"路边挂杆")
	garage.truck.position = garage.position+Vector3(-7,0,14)
	garage.release_car()
	check(p.life.data.cash==before+154,"路边救援交车")
	garage.reset()
