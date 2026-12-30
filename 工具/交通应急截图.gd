extends "res://工具/报警截图.gd"
## 122 和路口交警的实拍。要开窗口，不能加 --headless：
##   DREAM_TEST=1 APPDATA=.godot/test/… godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/交通应急截图.gd -- [电话 剐蹭 抛锚 灯坏 站岗]
## 图存到 .godot/报警/。
func _initialize() -> void:
	sections = ["电话","剐蹭","抛锚","灯坏","站岗"]
	super()

## 车不用从四百米外开过来
func crew(what: String) -> Variant:
	e.report("122",what)
	var m = e.teams["122"]
	m.car.at = maxf(m.car.at,m.car._routes["去"].goal-60)
	m.car._pose(m.car.ride.half)
	m.car.ride.reset_physics_interpolation()
	return m

func side(v, along: float, out: float, up := 0.1) -> Vector3:
	return e.road._kerb(v,v.lane.along+along,out)+Vector3.UP*up

func start(kind: String, at := Vector3(-130,1,-225)) -> Variant:
	e.reset()
	e.post.on = false
	e.post.reset()
	p.global_position = travel.city.get_node("进城的地方").global_position+at
	for i in 60: await physics_frame
	if kind: print(kind," ",e.happen(kind))
	return e.event

func _电话() -> void:
	ui.phone.open()
	ui.phone.tap("页电话")
	await shot("122_手机",8)
	ui.phone.close()

func _剐蹭() -> void:
	var v = await start("剐蹭")
	await look(side(v,-11,1.2),side(v,-2,-3.0,0.8))
	await shot("122_剐蹭",20)
	await call_for("122",[0])
	await look(side(v,-7,1.4),side(v,-2.2,0.2,1.2))
	await shot("122_通话",6)
	e.talk.hang()
	v.board = "手里"
	var ring: Vector3 = v.lane.ring.position
	var back := Basis(Vector3.UP,v.yaw)
	await look(ring+back*Vector3(0.6,0.1,2.6),ring+back*Vector3(-0.2,0.6,-6))
	await shot("122_拿三角牌",6)
	e.road._plant()
	await look(ring+back*Vector3(1.5,0.1,3.4),ring+back*Vector3(0,0.5,-7))
	await shot("122_摆三角牌",6)
	var m = await crew("剐蹭")
	await until(func(): return m.stage=="勘查",60)
	for i in 60: await physics_frame
	await look(side(v,-14.5,0.9),side(v,-3,-2.2,0.9))
	await shot("122_交警勘查",8)
	await look(side(v,5.5,-0.2),m.crew[0].at+Vector3.UP*1.2)
	await shot("122_交警近看",8)

func _抛锚() -> void:
	var v = await start("抛锚")
	await look(side(v,7,0.8),v.cars[0].position+Vector3.UP*0.8)
	await shot("122_抛锚",40)
	v.board = "收了"
	var m = await crew("抛锚")
	await until(func(): return v.aside>0.4,90)
	await look(side(v,-4,-11),v.cars[0].position+Vector3.UP*0.8)
	await shot("122_推车",4)
	await look(side(v,8,0.3),v.cars[0].position+Vector3.UP*0.8)
	await shot("122_推车前面",4)

func _灯坏() -> void:
	var v = await start("灯坏",Vector3(-300,1,0))
	var ring: Vector3 = v.lane.ring.position
	var away: Vector3 = (v.at-ring).normalized()
	await look(v.at-away*1.5,ring+Vector3.UP*2.5)
	await shot("122_灯坏",30)
	await look(ring,ring+Vector3(1,1.4,0)*4)
	e.road._step_up()
	var arm = v.j.arms[0]
	p.look_to(atan2(-arm.axis.x,-arm.axis.y),-0.02)
	for i in 6: await physics_frame
	await shot("122_自己指挥",6)
	e.road._wave_on()
	p.third_person = true
	p.look_to(p._yaw+0.6,-0.12)
	for i in 240: await physics_frame
	await shot("122_自己指挥第三人称",4)
	p.third_person = false
	var m = await crew("灯坏")
	await look(v.at-away*3,ring+Vector3.UP)
	await until(func(): return m.stage=="指挥",60)
	for i in 330: await physics_frame
	await look(ring+away*6.5,ring+Vector3.UP*1.2)
	await shot("122_交警指挥",4)
	await look(v.at+away.rotated(Vector3.UP,PI/2)*2.6-away*2.2,v.at+Vector3.UP*0.8)
	await shot("122_修信号机",4)

func _站岗() -> void:
	await start("",Vector3(-300,1,0))
	e.post.on = true
	ui.day_night.hour = 8
	await until(func(): return e.post.w!=null and e.post._middle(),10)
	await until(func(): return e.far(e.post.w.at,e.post.home())<0.4,60)
	var w = e.post.w
	var out: Vector3 = Vector3(e.post.j.corners[0].walk[6].x,w.at.y,e.post.j.corners[0].walk[6].y)
	await look(w.at.lerp(out,0.8),w.at+Vector3.UP*1.2)
	await shot("交警_高峰指挥",10)
	await look(w.at.lerp(out,0.3),w.at+Vector3.UP*1.2)
	await shot("交警_近看",10)
	ui.day_night.hour = 11
	for i in 200: await physics_frame
	await until(func(): return e.far(w.at,e.post.home())<0.4,60)
	var q: Vector3 = w.at
	await look(q+(q-Vector3(e.post.j.center.x,q.y,e.post.j.center.y)).normalized().rotated(Vector3.UP,1.9)*2.8,q+Vector3.UP*1.2)
	await shot("交警_转角",10)
