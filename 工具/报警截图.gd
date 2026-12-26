extends SceneTree
## 打 110、119、120 的实拍。要开窗口，不能加 --headless：
##   DREAM_TEST=1 APPDATA=.godot/test/… godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/报警截图.gd -- [手机 晕倒 着火 打架]
## 图存到 .godot/报警/。
const OUT := "res://.godot/报警/"
var ui
var p: Player
var e
var travel: Travel
var sections := ["手机","晕倒","着火","打架"]

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func shot(title: String, wait := 4) -> void:
	for i in wait: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(OUT+title+".jpg",0.9)
	print("截图 ",title)

## 等到 ok 为止。中间不画面，走得快些
func until(ok: Callable, seconds: float) -> bool:
	Engine.time_scale = 4
	Engine.physics_ticks_per_second = 240
	for i in int(seconds*60):
		if ok.call(): break
		await physics_frame
	Engine.time_scale = 1
	Engine.physics_ticks_per_second = 60
	return ok.call()

func look(from: Vector3, at: Vector3) -> void:   # 村庄坐标
	p.velocity = Vector3.ZERO
	p.global_position = from-travel.origin()
	for i in 12: await physics_frame
	var v := (at-travel.origin()-p.eye()).normalized()
	p.look_to(atan2(-v.x,-v.z),asin(v.y))
	for i in 6: await physics_frame

func call_for(num: String, keys: Array) -> void:
	e.talk.dial(num)
	await until(func(): return e.talk.asking(),6)
	for k in keys: e.talk._answer(k)

func out(yaw: float, v: Vector3) -> Vector3: return e.event.at+Basis(Vector3.UP,yaw)*v

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	ui = current_scene.get_node("界面")
	p = ui.player
	travel = ui.travel
	e = ui.emergency
	ui.day_night.running = false
	ui.day_night.hour = 11
	for i in 60: await physics_frame
	travel.arrange(true)
	var spot: Node3D = travel.city.get_node("进城的地方")
	p.global_position = spot.global_position
	p.look_to(spot.global_rotation.y,0)
	for i in 90: await physics_frame
	await until(func(): return e._sewn(),60)
	var only := OS.get_cmdline_user_args()
	for title in sections:
		if only.size() and not title in only: continue
		await call("_"+title)
	quit()

func _手机() -> void:
	ui.phone.open()
	await shot("手机首页",12)
	ui.phone.tap("页电话")
	await shot("紧急电话",6)
	ui.phone.close()

func _event(kind: String) -> float:
	p.global_position = travel.city.get_node("进城的地方").global_position+Vector3(-130,1,-225)
	for i in 40: await physics_frame
	print(kind," ",e.happen(kind))
	return e.event.yaw

func _晕倒() -> void:
	var yaw: float = await _event("晕倒")
	var w = e.event.folk["病人"]
	var side := Basis(Vector3.UP,w.yaw)
	await look(e._chest(w)+side*Vector3(1.9,0,0.9),e._chest(w))
	await shot("晕倒_发现")
	e._patient_use()
	await call_for("120",[0,0])
	await shot("晕倒_通话")
	e.talk._answer(0)
	await look(e._chest(w)+side*Vector3(0.95,0,0),e._chest(w))
	for i in 5:
		e._patient_use()
		for k in 30: await physics_frame
	e._patient_use()
	await shot("晕倒_按压",2)
	p.third_person = true
	for i in 40: await physics_frame
	p.look_to(p._yaw+0.7,-0.35)
	for i in 30: await physics_frame
	e._patient_use()
	await shot("晕倒_按压第三人称",3)
	p.third_person = false
	var m = e.teams["120"]
	await until(func(): return m.stage=="看病",120)
	for i in 60: await physics_frame
	await look(e.event.at+(m.car.ride.position-e.event.at)*0.2+side*Vector3(3.6,0,0.5),e.event.at.lerp(m.car.ride.position,0.3)+Vector3.UP*0.8)
	await shot("晕倒_医生")
	await until(func(): return m.stage=="推回",30)
	for i in 40: await physics_frame
	await look(m.bed_at+Basis(Vector3.UP,m.bed_yaw)*Vector3(3.2,0.1,-0.6),m.bed_at+Vector3.UP*0.8)
	await shot("晕倒_担架")
	await until(func(): return m.stage=="等人",40)
	await look(m.car.ride.transform*Vector3(1.0,0.1,5.6),m.car.ride.transform*Vector3(0,1.4,1))
	await shot("晕倒_上车")
	e._board(m)
	await until(func(): return m.stage=="收队",20)
	for i in 240: await physics_frame
	p.look_to(m.car.ride.rotation.y+0.35,-0.12)
	await shot("晕倒_跟车")
	p.look_to(m.car.ride.rotation.y+2.0,-0.45)
	await shot("晕倒_车里")

func _着火() -> void:
	var yaw: float = await _event("着火")
	await look(out(yaw,Vector3(1,0,7)),e.event.at+Vector3.UP)
	await call_for("119",[0,0])
	await shot("着火_通话",20)
	e.talk._answer(0)
	var m = e.teams["119"]
	await until(func(): return m.car.left()<16,120)
	await look(m.car.ride.transform*Vector3(5.5,0.1,-11),m.car.ride.position+Vector3.UP*1.4)
	await shot("着火_来车")
	await until(func(): return m.stage=="扑火",60)
	for i in 30: await physics_frame
	var a: Vector3 = (m.crew[0].at+m.crew[1].at)/2
	var back: Vector3 = (a-e.event.at).normalized()
	await look(e.event.at.lerp(a,0.45)+back.rotated(Vector3.UP,-PI/2 if back.rotated(Vector3.UP,-PI/2).dot(m.car.ride.basis.z)<0 else PI/2)*6.5,e.event.at.lerp(a,0.4)+Vector3.UP*0.9)
	await shot("着火_扑火",10)

func _打架() -> void:
	var yaw: float = await _event("打架")
	await look(out(yaw,Vector3(0.4,0,3)),e.event.at+Vector3.UP*1.2)
	await shot("打架_发现")
	await call_for("110",[0,0,0])
	p.third_person = true
	for i in 40: await physics_frame
	await shot("打架_第三人称通话")
	p.third_person = false
	var m = e.teams["110"]
	await until(func(): return m.stage=="问",120)
	for i in 120: await physics_frame
	await look(out(yaw,(Basis(Vector3.UP,-yaw)*(m.crew[0].at-e.event.at)).normalized()*4.2+Vector3(1.6,0,0)),e.event.at+Vector3.UP)
	await shot("打架_民警")
	await until(func(): return m.stage=="上车",80)
	await look(m.car.ride.transform*Vector3(4.6,0.1,-3.6),m.car.ride.position+Vector3.UP*0.8)
	await shot("打架_带走")
