extends SceneTree
const WC := preload("res://脚本/城市公厕.gd")
var travel: Travel
var cam: Camera3D
var failed := false

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool, title: String) -> void:
	if not ok:
		push_error(title)
		failed = true

func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui := current_scene.get_node("界面")
	travel = ui.travel
	travel.arrange(true)
	var player := travel.player
	player.set_physics_process(false)
	travel.day_night.running = false
	travel.day_night.set_season(1)
	travel.day_night.preview = 2
	travel.day_night.hour = 10.5
	for l: CanvasLayer in root.find_children("*","CanvasLayer",true,false): l.hide()
	var parks := []
	for p: Dictionary in travel.city.places:
		if p.k=="公园" and not p.has("quiet"):
			parks.append(p)
	print("公园数 ",parks.size()," 固定点 ",WC.SITES.size())
	var labels = ui.atlas.places.keys().filter(func(n): return n.ends_with("公厕"))
	check(labels.size()==parks.size()+WC.SITES.size(),"地图入口数")
	print("地图入口 ",labels.size())
	var house: Node3D = travel.city.estates.get_node("公厕")
	var room := house.get_node("右间") as Node3D
	var door := room.get_node("移门") as Node3D
	var grip = door.get_node("门把手")
	player.global_position = room.to_global(Vector3(-.54,.1,.2))
	var data := player.life.data
	data.enabled = true
	data.needs[4] = 60
	data.bladder = 90
	room.get_node("洗手池").use()
	check(data.needs[4]==60,"远处误触")
	player.global_position = room.to_global(Vector3(.14,.1,.32))
	room.get_node("洗手池").use()
	check(data.needs[4]==64,"洗手恢复卫生")
	player.global_position = room.to_global(Vector3(-.54,.1,1.48))
	grip.use()
	check(not door.has_meta("移动"),"门口防夹")
	player.global_position = room.to_global(Vector3(-.54,.1,.2))
	grip.use()
	await create_timer(.45).timeout
	check(door.position.x<0,"关门")
	check(house.get_node("左间/移门").position.x<0,"隔间独立")
	grip.use()
	await create_timer(.45).timeout
	check(door.position.x>0,"开门")
	await physics_frame
	player.global_position = room.to_global(Vector3(-.51,.16,.18))
	player.velocity = Vector3.DOWN*10
	player.move_and_slide()
	player.velocity = Vector3.ZERO
	player.locked = false
	room.get_node("坐便器").use()
	check(ui.daily.showtime.action=="如厕","启动如厕")
	ui.daily.showtime.interrupt()
	check(data.bladder==90 and not player.locked,"离开中断")
	room.get_node("坐便器").use()
	ui.daily.showtime._physics_process(2.8)
	check(data.bladder==0 and data.needs[4]==60,"如厕冲水")
	ui.daily.showtime.interrupt()
	if DisplayServer.get_name()!="headless":
		cam = Camera3D.new()
		current_scene.add_child(cam)
		cam.current = true
		await shot(house,"公厕外观",Vector3(3.6,1.72,6.4),Vector3(0,1.48,.65))
		await shot(house,"公厕内景",Vector3(.25,1.57,1.18),Vector3(1.27,.88,-.55))
		var nearest: Dictionary = parks.reduce(func(a,b): return a if Vector2(a.x,a.z).length()<Vector2(b.x,b.z).length() else b)
		print("最近 ",nearest.n)
		var frame := Node3D.new()
		travel.city.add_child(frame)
		frame.transform = Transform3D(Basis(Vector3.UP,nearest.yaw),Vector3(nearest.x,0,nearest.z))*Transform3D(Basis(Vector3.UP,PI/2),WC.OFFSET)
		await shot(frame,"小区公厕",Vector3(-3,1.65,6.7),Vector3(0,1.45,1))
	print("公厕测试 ",not failed)
	unload_current_scene()
	await create_timer(.4).timeout
	quit(1 if failed else 0)

func shot(house: Node3D,title: String,eye: Vector3,target: Vector3) -> void:
	for i in 50:
		travel.player.global_position = house.to_global(eye)-Vector3.UP*1.55
		cam.global_position = house.to_global(eye)
		cam.look_at(house.to_global(target))
		if i==8: travel._surround(true)
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/"+title+".png")
	print(title)
