extends "res://工具/碰撞测试.gd"
## 路边物件挡不挡人和车，行人会不会从树、灯杆里穿过去。
## 树和路灯的位置无头模式读不到，要测它们就去掉 --headless、改用 --windowed（照样设 DREAM_TEST=1）。
const Props := preload("res://脚本/街边造型.gd")
var windowed := DisplayServer.get_name()!="headless"

func hits(at: Vector3, reach := 0.0) -> Array:
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := CylinderShape3D.new()
	ball.radius = 0.28+reach
	ball.height = 1.5
	q.shape = ball
	q.transform.origin = at+Vector3.UP*1.0
	q.collision_mask = 1|DriveVehicle.CROWD_MASK
	return p.get_world_3d().direct_space_state.intersect_shape(q,8)

# 从 from 走向 to，返回停下时离 to 多远（水平）
func walk(from: Vector3, to: Vector3) -> float:
	p.global_position = from+Vector3.UP*0.15
	p.velocity = Vector3.ZERO
	var d := to-from
	p.look_to(atan2(-d.x,-d.z),0)
	for i in 75:
		p.step_move(1,0,0,false,1.0/60)
		await physics_frame
	return Vector2(p.global_position.x-to.x,p.global_position.z-to.z).length()

func nodes(key: String) -> Array:
	var r := []
	for n in flow.streets.find_children("*","MeshInstance3D",true,false):
		if String(n.name).rstrip("0123456789")==key or n.mesh==flow.streets.models.cache.get(key): r.append(n)
	return r

func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	travel = current_scene.get_node("界面").travel
	flow = travel.get_node("街上")
	p = travel.player
	car = current_scene.get_node("市区/广场皮卡")
	travel.day_night.running = false
	travel.day_night.hour = 12
	travel.arrange(true)
	p.set_physics_process(false)
	var tested := {}
	var keys: Array = Props.SOLID.keys().filter(func(k: String) -> bool: return k not in ["路灯","摊子","站杆"])
	for stop in [Vector3(0,30,0),Vector3(320,30,-90),Vector3(-320,30,90),Vector3(60,30,420),Vector3(150,30,750)]:
		if tested.size()==keys.size(): break
		p.global_position = stop
		flow.last = Vector2.INF
		await frames(20)
		flow.set_physics_process(false)   # 街区搭好以后不跟着玩家换
		clear()
		for a in flow.cars+flow.riders: a.shell.collision_layer = 0
		await frames(2)
		for key: String in keys:
			if tested.has(key): continue
			for n: Node3D in nodes(key).slice(0,12):
				var at := n.global_position
				var way := -n.global_basis.z.normalized()
				var from := at+way*1.9
				if not hits(from).is_empty(): continue
				# 单杆的东西对准杆子走，长的对准中间
				var away: float = await walk(from,at)
				tested[key] = away
				check(away>0.25 and away<1.3 and not hits(at,-0.2).is_empty(),"%s挡人，停在 %.2f 米外" % [key,away])
				break
		flow.set_physics_process(true)
	# 附近街上没有的、挤在一堆里走不到跟前的，单独摆一件到空地上测
	for key: String in keys:
		if tested.has(key): continue
		p.global_position = Vector3(-60,1,150)
		await frames(2)
		var n: Node3D = flow.streets._put(flow.streets,key,Vector3(-60,0.15,150)+travel.origin())
		await frames(2)
		var way := -n.global_basis.z.normalized()
		var away: float = await walk(n.global_position+way*1.9,n.global_position)
		check(away>0.25 and away<1.3,"单独摆的%s挡人 %.2f 米" % [key,away])
		flow.streets.get_node("路边碰撞").free()
		n.free()
	# 车撞护栏：停住并掉车况
	p.global_position = Vector3(0,30,0)
	flow.last = Vector2.INF
	await frames(20)
	flow.set_physics_process(false)
	clear()
	for a in flow.cars+flow.riders: a.shell.collision_layer = 0
	await frames(2)
	var rails := nodes("护栏")
	check(not rails.is_empty(),"有护栏")
	if not rails.is_empty():
		var n: Node3D = rails[0]
		var way := -n.global_basis.z.normalized()
		car.global_transform = Transform3D(Basis(Vector3.UP,atan2(way.z,-way.x)),n.global_position+way*7+Vector3.UP*0.1)
		car.mount(p,false)
		p.set_physics_process(false)
		car.speed = 10
		for i in 60:
			p._ride_move(1,0,false,1.0/60)
			await physics_frame
		var gap: float = (car.global_position-n.global_position).dot(way)
		check(gap>2.2 and gap<2.8 and car.condition<100,"开车撞护栏停住 %.2f 米，车况 %.1f" % [gap,car.condition])
		car.release()
		car.global_position += Vector3.UP*200
	# 摊子：开张挡人，收摊不挡
	var life = flow.neighborhood
	var stall: Node3D = life.stalls[1]
	p.global_position = stall.global_position+Vector3.UP*20
	travel.day_night.hour = 20
	life.tick(0.1,travel.where(),true)
	await frames(2)
	check(stall.get_node("路边碰撞").collision_layer==DriveVehicle.CROWD_MASK,"夜市摊开张挡人")
	travel.day_night.hour = 12
	life.tick(0.1,travel.where(),true)
	check(stall.get_node("路边碰撞").collision_layer==0,"收摊不挡")
	flow.set_physics_process(true)
	if windowed: await trunks()
	unload_current_scene()
	await create_timer(0.3).timeout
	quit(int(failed))

func trunks() -> void:
	p.global_position = Vector3(41,0,-6)+Vector3.UP*25
	flow.last = Vector2.INF
	await frames(60)
	var details = travel.city._details
	var posts := []   # [名字, 位置, 半径]，都是市区坐标
	for c in details.live:
		for item in details.cells.get(c,[]):
			if item[0]=="树": posts.append(["树",item[1].origin,0.24*item[1].basis.x.length()])
			elif item[0]=="路灯": posts.append(["路灯",item[1].origin,0.17])
	check(posts.size()>20,"附近的树和灯 %d" % posts.size())
	flow.set_physics_process(false)
	clear()
	for a in flow.cars+flow.riders: a.shell.collision_layer = 0
	for key in ["树","路灯"]:
		var done := 0
		for q in posts:
			if q[0]!=key or done==3: continue
			var at: Vector3 = travel.city.to_global(q[1])
			if at.length()>110: continue
			for k in 8:
				var from := at+Vector3.RIGHT.rotated(Vector3.UP,k*PI/4)*1.9
				if not hits(from).is_empty(): continue
				var away: float = await walk(from,at)
				check(away>q[2]+0.15 and away<1.0,"%s挡人 %.2f 米" % [key,away])
				done += 1
				break
		check(done==3,"测了三棵"+key)
	flow.set_physics_process(true)
	# 连跑四十秒，看行人有没有从树干、灯杆里穿过去
	p.global_position = Vector3(41,25,-6)
	flow.timer = 0
	flow.last = Vector2.INF
	var inside := {}
	var walked := {}
	for i in 800:
		flow._physics_process(0.05)
		if i%4: continue
		if i%100==0: await process_frame
		for a in flow.people:
			if not a.visible: continue
			walked[a] = true
			var at: Vector2 = Vector2(a.position.x,a.position.z)-flow.streets.base
			for q in posts:
				if at.distance_to(Vector2(q[1].x,q[1].z))<q[2]+0.12: inside[[a.get_index(),q[0],q[1].snapped(Vector3.ONE)]] = [a.trek.size(),a.lead!=null,a.paired,a.dodge]
	check(walked.size()>10 and inside.size()<=1,"行人不穿树和灯杆 %d 人里 %d 次 %s" % [walked.size(),inside.size(),inside])
