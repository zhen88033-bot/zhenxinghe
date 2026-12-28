extends SceneTree
## 实际主场景站厅、站台、列车和车厢取景；不锁鼠标、不改用户存档。
const OUT := "C:/枕星河-Dot-Rail实拍/"
var hud
var world
var p: Player
var rail
var cam: Camera3D
func _initialize() -> void: run.call_deferred()
func frames(n: int) -> void:
	for i in n: await physics_frame
func shot(title: String, owner: Node3D, at: Vector3, look: Vector3, fixture := true) -> void:
	if fixture:
		p.global_position = owner.to_global(Vector3(at.x,maxf(.1,at.y-1.5),at.z))
		p.velocity = Vector3.ZERO
		world._surround(true)
		await frames(8)
	cam.current = true
	cam.look_at_from_position(owner.to_global(at),owner.to_global(look))
	for i in 8: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(OUT+title+".jpg",.94)
	print("铁路实拍 ",title)
func run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await frames(5)
	hud = current_scene.get_node("界面")
	world = hud.travel
	p = world.player
	rail = hud.transport.railway
	world.day_night.running = false
	world.day_night.hour = 10.2
	world.day_night.set_season(1)
	world.day_night.climate = Vector4.ZERO
	world.arrange(true)
	p.life.data.enabled = true
	p.life.data.cash = 100
	for train in rail.trains: train.dwell = 1000.0
	hud.hide()
	cam = Camera3D.new()
	cam.far = 9000
	current_scene.add_child(cam)
	# 与 铁路站对比.gd 的改前画面完全相同的站点相机、窗口尺寸与天候。
	for east in [false,true]:
		var at := Vector3(8237,0,-3178) if east else Vector3(-168,0,-1041)
		var basis := Basis(Vector3.UP,.26 if east else -.055)
		var depth := 38.0 if east else 22.0
		p.global_position = world.city.to_global(at+basis*Vector3(0,0,-depth-18))
		world._surround(true)
		await frames(12)
		cam.current = true
		cam.look_at_from_position(world.city.to_global(at+basis*Vector3(38,24,-depth-38)),world.city.to_global(at+basis*Vector3(0,2,-depth-23)))
		for i in 10: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(OUT+("东站" if east else "西站")+"改后.jpg",.94)
	cam.fov = 73
	var station = rail.stations[0]
	var train = rail.trains[0]
	await shot("01实体售票机候车屏",station,Vector3(0,1.94,station.depth-.3),Vector3(-3.1,1.65,station.depth-5.6))
	p.global_position = station.to_global(station.kiosks[0]+Vector3(0,.13,1.1))
	await frames(5)
	rail.buy(0,0)
	p.global_position = station.to_global(station.gate+Vector3(-1.3,.14,1.0))
	await frames(5)
	rail.check_ticket(0)
	await shot("02实际检票口天桥",station,station.gate+Vector3(0,2.05,3.2),station.gate+Vector3(0,1.45,-1.0))
	await shot("03高铁真实站台候车",station.platform,Vector3(-13.4,2.12,.1),Vector3(-5.4,1.4,3.3))
	await shot("04客厢真实走道座位",train.passenger_car,Vector3(-7.15,1.95,0),Vector3(7.4,1.5,0))
	p.global_position = train.passenger_car.to_global(Vector3(-5.4,.55,0))
	await frames(8)
	if rail.aboard==train:
		train.dwell = .01
		rail.set_physics_process(false)
		p.set_physics_process(false)
		for i in 160:
			rail._physics_process(.2)
			if i%10==0: await physics_frame
		rail.set_physics_process(true)
		p.set_physics_process(true)
		await frames(8)
		await shot("05沿实际铁路行驶窗景",train.passenger_car,Vector3(1.2,1.94,0),Vector3(1.4,1.82,-5),false)
	var east = rail.stations[1]
	await shot("06东站普速站台",east.platform,Vector3(-12.8,2.1,.03),Vector3(-5.4,1.4,-3.25))
	quit()