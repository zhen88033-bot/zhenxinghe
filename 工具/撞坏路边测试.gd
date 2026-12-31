extends SceneTree
const Trees := preload("res://脚本/树木.gd")
const Street := preload("res://脚本/街道设施.gd")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	print(label," ",ok)
	if not ok: failed = true

func run() -> void:
	var street := Street.new()
	root.add_child(street)
	var car: DriveVehicle = load("res://物件/皮卡.tscn").instantiate()
	car.position = Vector3(-6,0,0)
	street.add_child(car)
	Trees.plant(street,Transform3D(Basis.IDENTITY,Vector3(0,0,-0.42)))
	var bin := street._put(street,"垃圾桶",Vector3(-0.1,0,0.66),PI/2)
	var bench := street._put(street,"长椅",Vector3(2,0,-3.5))
	street._put(street,"花箱",Vector3(-3,0,-3.5))
	for i in 5: Trees.plant(street,Transform3D(Basis.IDENTITY,Vector3(-12+i*6,0,-6)))
	var render := DisplayServer.get_name()!="headless"
	if render: setup_view(street)
	await physics_frame
	await physics_frame
	car.speed = 2.5
	for i in 105:
		car._roll(1.0/60,1)
		await physics_frame
	check(car.position.x < -2 and bin.visible,"慢速碰撞不破坏")
	car.position = Vector3(-6,0,0)
	car.speed = 19
	car.condition = 100
	for i in 64:
		car._roll(1.0/60,1)
		await physics_frame
		if render and i==49:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.godot/"+OS.get_environment("ROAD_SHOT")+".png")
	check(not bin.visible and bench.visible,"只撞坏命中的物件")
	check(car.speed>0 and car.speed<19 and car.condition<100,"撞击减速并损伤车辆")
	check(car.position.x>0,"车辆可以通过")
	print(car.position,car.speed,car.condition)
	var replacement := street._put(street,"垃圾桶",Vector3(-0.1,0,0.66),PI/2)
	check(not replacement.visible,"重新走近不恢复垃圾桶")
	street.free()
	if render: await city_test()
	quit(int(failed))

func setup_view(street: Node3D) -> void:
	var cam := Camera3D.new()
	street.add_child(cam)
	cam.position = Vector3(8.3,3.6,12.5)
	cam.look_at(Vector3(0.9,1.7,0))
	cam.fov = 32
	cam.environment = Environment.new()
	cam.environment.background_mode = Environment.BG_SKY
	cam.environment.sky = Sky.new()
	cam.environment.sky.sky_material = ProceduralSkyMaterial.new()
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-48,32,0)
	light.shadow_enabled = true
	light.light_energy = 1.25
	street.add_child(light)
	for i in 3:
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(120,0.2,[100,5,36][i])
		mi.mesh = box
		mi.position = Vector3(0,-0.11+i*0.005,[0,0,-20.5][i])
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(["45464b","a6a197","718157"][i])
		mi.material_override = m
		street.add_child(mi)

func probe(p: Vector3) -> Dictionary:
	var query := PhysicsPointQueryParameters3D.new()
	query.position = p
	var hits := root.world_3d.direct_space_state.intersect_point(query,1)
	return hits[0] if hits else {}

func smash(p: Vector3) -> void:
	var hit := probe(p)
	check(not hit.is_empty(),"撞前有碰撞 "+str(p))
	if hit.is_empty(): return
	var body = hit.collider
	check(body.strike_prop(hit.shape,Vector3(19,0,0),Vector3.BACK,2.0,p)==0,"擦边不破坏")
	check(body.strike_prop(hit.shape,Vector3(19,0,0),Vector3.LEFT,2.0,p)>0,"正撞破坏")

class LampDistrict extends Node3D:
	var outage := Vector4.ZERO

func city_test() -> void:
	var details := preload("res://脚本/市区近景.gd").new()
	var city := LampDistrict.new()
	root.add_child(city)
	var c := Vector2i(1,2)
	details.cells[c] = []
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = CylinderMesh.new()
	mm.instance_count = 3
	for i in 3:
		var at := Transform3D(Basis.IDENTITY,Vector3(61+i*5,0,121))
		mm.set_instance_transform(i,at)
		details.cells[c].append(["树" if i==0 else "路灯",at,Color.BLACK,mm,i])
	var cell: Node3D = details._build(city,c)
	details.live[c] = cell
	var shop := Street.Models.Breakable.new()
	cell.add_child(shop)
	var groups := {}
	for i in 2:
		details._display_prop(groups,cell,shop,Transform3D(Basis.IDENTITY,Vector3(1+i*4,0,6)),"餐桌")
	details.hang(cell,groups)
	await physics_frame
	await physics_frame
	var tree := Vector3(61,1,121)
	var lamp := Vector3(66,1,121)
	var table := Vector3(61,0.3,126.62)
	var lights := preload("res://脚本/街灯.gd").new()
	var night := DayNight.new()
	night.sun_height = -20
	city.add_child(lights)
	lights.setup(night)
	details.center = c
	lights.follow(details,lamp,0.2)
	check(lights._lights[1].visible,"两盏灯亮起")
	for p in [tree,lamp,table]: smash(p)
	lights.follow(details,lamp,0.2)
	check(lights._lights[0].visible and not lights._lights[1].visible,"只熄灭被撞断的路灯")
	night.free()
	await physics_frame
	check(probe(tree).is_empty() and probe(lamp).is_empty(),"树灯破坏后不再挡路")
	check(probe(table+Vector3.RIGHT*0.56).is_empty() and not probe(table+Vector3.RIGHT*4).is_empty(),"一套餐椅一起移除，相邻餐桌正常")
	check(cell.get_node("餐桌").multimesh.get_instance_transform(0).origin.y<0,"仅隐藏被撞的外摆实例")
	details._return_trees(c)
	details.rebuild_props(city,c)
	await physics_frame
	check(probe(tree).is_empty() and probe(lamp).is_empty() and not probe(lamp+Vector3.RIGHT*5).is_empty(),"重建后没有隐形碰撞")
	check(mm.get_instance_transform(0).origin.y<0 and mm.get_instance_transform(1).origin.y<0,"原批次不会重新显示树和灯")
	details.reset()
	city.free()
