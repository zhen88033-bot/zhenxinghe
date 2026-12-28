extends SceneTree
const Book := preload("res://脚本/供货链账.gd")
const OUT := "C:/枕星河-Dot-Supply-G实拍/"
var hud
var w: Travel
var p: Player
var s
var cam: Camera3D
func _initialize() -> void: run.call_deferred()
func frames(n: int) -> void:
	for i in n: await physics_frame
func place(at: Vector3) -> void:
	p.global_position=at-w.origin()
	p.velocity=Vector3.ZERO
	w._surround(true)
	await frames(7)
func shot(title: String, at: Vector3, look: Vector3) -> void:
	hud.hide()
	cam.current=true
	cam.look_at_from_position(s.to_global(at),s.to_global(look))
	for i in 8: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(OUT+title+".jpg",.94)
	print("供货实拍 ",title)
func step_to(j: Dictionary,want: String,n: int) -> bool:
	s.set_physics_process(false)
	j.truck.set_physics_process(false)
	for i in n:
		if j.phase==want: break
		if not s.active.has(j.id): break
		var f=j.truck.flow
		f.cross.elapsed+=.2
		if j.phase=="在途":
			f._cells.clear();f._crowds.clear();f._near_cars.clear();f._near_walkers.clear()
		j.truck._physics_process(.2)
		s.tick_job(j,.2)
		if i%8==0: await physics_frame
	return j.phase==want
func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await frames(6)
	hud=current_scene.get_node("界面")
	w=hud.travel
	p=w.player
	s=hud.freight.supply
	s.auto=false
	hud.freight.auto=false
	w.day_night.running=false
	w.day_night.hour=10.2
	w.day_night.set_season(1)
	w.day_night.climate=Vector4.ZERO
	w.arrange(true)
	p.life.data.enabled=true
	Book.deposit(p.life,"hub","milk_box",8,"实拍测试货物",s.now())
	var hub: Vector3=s.stations.hub.point
	await place(hub+Vector3(0,.1,2.8))
	cam=Camera3D.new()
	cam.far=5000
	cam.fov=70
	current_scene.add_child(cam)
	if not s.start("milk_shop"): quit(1);return
	var j: Dictionary=s.active.values()[0]
	s.set_physics_process(false)
	j.truck.set_physics_process(false)
	var stand: Transform3D=s.stations.hub.node.transform
	await shot("01物流园实体货单待装",stand*Vector3(1.5,2.2,3.2),stand*Vector3(0,.95,0))
	if not await step_to(j,"实际装货",100): quit(1);return
	for i in 6: s.tick_job(j,.2);await physics_frame
	await shot("02货员实际搬货装车",j.worker.transform*Vector3(2.3,2.0,-3.0),j.worker.position+Vector3(0,1.0,0))
	if not await step_to(j,"在途",1800): quit(1);return
	for i in 25:
		j.truck._physics_process(.2)
		await physics_frame
	var t=j.truck.ride
	await shot("03实体车辆携带供货面单",t.transform*Vector3(5.8,3.0,5.0),t.transform*Vector3(0,1.3,0))
	if not await step_to(j,"搬入收发点",6000): quit(1); return
	await place(s.rack_front("f3")+Vector3(2.0,.1,2.5))
	await frames(6)
	await shot("04目的地货员实际卸货",j.worker.transform*Vector3(2.3,2.0,-3.0),j.worker.position+Vector3(0,1.0,0))
	if not await step_to(j,"待验收",1600): quit(1);return
	var rack: Transform3D=s.stations.f3.node.transform
	await shot("05到货等待真实验收",rack*Vector3(1.5,2.1,3.1),rack*Vector3(0,.95,0))
	await place(s.rack_front("f3"))
	s.accept_at("f3")
	s.update_labels()
	await shot("06核验后终端实际库存",rack*Vector3(1.5,2.1,3.1),rack*Vector3(0,.95,0))
	quit()