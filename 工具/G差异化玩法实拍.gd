extends SceneTree
const Review := preload("res://脚本/物流复核.gd")
const Bus := preload("res://脚本/公交.gd")
const OUT := "C:/枕星河-Dot-G实拍/新玩法/"
var ui
var w
var f
var p: Player
var cam: Camera3D
func _initialize() -> void: run.call_deferred()
func frames(n:int) -> void:
	for i in n: await physics_frame
func shot(title: String, owner: Node3D, at: Vector3, look: Vector3) -> void:
	ui.hide()
	cam.current = true
	cam.look_at_from_position(owner.to_global(at),owner.to_global(look))
	for i in 12: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(OUT+title+".jpg",.94)
	print("实际截图 ",title)
func run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	seed(7)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await frames(8)
	ui = current_scene.get_node("界面")
	w = ui.travel
	p = w.player
	f = ui.freight
	ui.day_night.running = false
	w.day_night.hour = 10.2
	w.day_night.set_season(1)
	w.day_night.climate = Vector4.ZERO
	w.arrange(true)
	p.life.data.enabled = true
	f.auto = false
	cam = Camera3D.new()
	cam.fov = 76
	cam.far = 9000
	current_scene.add_child(cam)
	var d = f.depot
	var r = d.review
	r.timer = 999.0
	p.global_position = d.to_global(Vector3(15,.2,-36.7))
	w._surround(true)
	await frames(12)
	await shot("G1-真实异常件扫码台",d,Vector3(17.6,2.2,-36.8),Vector3(20.3,1.12,-40))
	# 真正经过工作状态机，不摆拍 NPC。
	r.timer = 0
	for i in 60*14:
		await physics_frame
		if r.state=="核对面单": break
	if r.state=="核对面单": await shot("G1-工友自主扫码",d,Vector3(17.6,2.05,-37.4),Vector3(19.7,1.1,-39.7))
	var i_: int = -1
	for i in r.rack.size():
		if r.rack[i].state=="待核": i_ = i; break
	if i_>=0:
		p.global_position = d.to_global(Vector3(17.85,.2,-38.45))
		p.cam.current = true
		ui.show()
		r.pick(i_)
		r.scan()
		var to: Vector3 = d.to_global(Vector3(Review.SCAN.x,1.36,-40.0))-p.eye()
		p.look_to(atan2(-to.x,-to.z),asin(to.normalized().y))
		for n in 18: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(OUT+"G1-玩家抱件核对地址.jpg",.94)
		print("实际截图 G1-玩家抱件核对地址")
		r.cancel_player()
	var a = w.city.get_node("枕川站搭手")
	a.served = 1
	a.reset()
	p.global_position = a.to_global(Vector3(0,.25,2.8))
	w._surround(true)
	await frames(10)
	a.check_ticket()
	a.scan_ticket()
	await shot("G5-次日票拒绝与问询台",a,Vector3(1.6,2.35,3.6),Vector3(1.1,1.05,-1.0))
	a.redirect_ticket()
	await frames(80)
	await shot("G5-旅客主动走向问询",a,Vector3(1.4,2.0,2.3),Vector3(3.0,1.0,-1.65))
	var g = w.city.get_node("星华停车楼搭手")
	p.global_position = g.to_global(Vector3(-10,.3,24))
	w._surround(true)
	await frames(12)
	await shot("G6-救援接待员与交接区",g,Vector3(-13,2.4,25),Vector3(-10.3,1.0,20.2))
	# 实际线路车辆报站、开门，生成站台乘客后使用原车门和真实 NPC 队列。
	var crew = ui.phone.city.crews["公交司机"]
	p.global_position = crew.global_position
	w._surround(true)
	crew.post._try()
	var work = crew.post.piece
	if work:
		var car = work.car
		car.mount(p,false)
		car.position = work.target-w._city_at
		var at = work.line.at[work.index]
		var dir = Bus.point(work.line,at+1)-Bus.point(work.line,at-1)
		car.rotation.y = atan2(-dir.z,dir.x)
		car.speed = 0
		work.service()
		work.service()
		w._surround(true)
		for i in 20: await physics_frame
		await shot("G2-实车候车队列",car,Vector3(6.6,2.8,7.4),Vector3(2.4,1.32,1.4))
		for i in 45: await physics_frame
		await shot("G2-打开车门实际登车",car,Vector3(6.8,2.1,6.0),Vector3(4.7,1.05,1.7))
		crew.post.reset()
		car.release()
		car.park(car.initial_transform)
	var taxi = ui.phone.city.crews["出租车司机"]
	p.global_position = taxi.global_position
	taxi.post._try()
	work = taxi.post.piece
	if work:
		var car = work.car
		car.position = work.target-w._city_at
		car.speed = 0
		p.global_position = work.rider.global_position+Vector3(2,0,2)
		w._surround(true)
		await frames(10)
		await shot("G3-实景出租乘客挥手",work.rider,Vector3(-2.4,1.8,-3.2),Vector3(0,1,0))
		await shot("G3-出租乘客侧视",work.rider,Vector3(2.4,1.8,-2.6),Vector3(0,1,0))
		taxi.post.reset()
	var move = ui.phone.city.crews["搬家工"]
	p.global_position = move.global_position
	move.post._try()
	work = move.post.piece
	if work and work.homes.size()==2:
		var h: Dictionary = work.homes[0]
		p.global_position = w.city.to_global(Vector3(h.at.x,.2,h.at.y))
		w._surround(true)
		await frames(50)
		var t = w.city.tenants
		if t.house and t.house.b.at==h.b and t.house.col==h.col:
			t._fill_flat(h.floor)
			work.fragile = true
			work.tags = ["书","餐具"]
			work.arrange(t.house.room)
			await frames(10)
			await shot("G7-真实住宅易碎护垫与住户",t.house.room.entry,Vector3(-.05,1.76,-1.95),Vector3(-.1,.7,-.62))
		move.post.reset()
	# 邮政实际收件人出现，走到原签收点，玩家仍抱着包裹。
	f.book.parcels.clear()
	f.ask_keeper()
	if f.errand:
		var goal: Vector3 = f._errand_at(f.errand.to)
		p.global_position = f.street.to_global(goal+Vector3(0,.28,2.7))
		w._surround(true)
		await frames(100)
		if is_instance_valid(f.receiver):
			await shot("G1-邮政收件人走到签收处",f.receiver,Vector3(-2.2,1.85,-2.3),Vector3(0,1.0,0))
		f.ask_keeper()
	# 站务实景，不强制玩家跟随，老人步行中等待玩家。
	var metro_staff = ui.phone.city.crews["地铁站务员"]
	p.global_position = metro_staff.global_position
	metro_staff.post._try()
	if metro_staff.post.piece:
		var task = metro_staff.post.piece
		task.kind = 1
		ui.metro.enter("星华广场")
		if ui.metro.car:
			task.clear()
			task.place()
			ui.metro.car.camera.current = true
			ui.metro.car.camera.position = task.item.position+Vector3(0,1.55,1.4)
			ui.metro.car.camera.look_at(task.item.global_position+Vector3.UP)
			ui.hide()
			for i in 12: await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(OUT+"G4-站务搀扶老人.jpg",.94)
			print("实际截图 G4-站务搀扶老人")
			ui.metro.leave()
		metro_staff.post.reset()
	quit(0)
