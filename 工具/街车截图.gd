extends SceneTree
## 路上的汽车、公交、自行车、电动车的固定机位截图，改前改后各拍一次方便对比。要开窗口渲染，不能加 --headless：
##   godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/街车截图.gd -- 改前 [影棚|街上] [机位名 …]
## 图存到 .godot/街车截图/<第一个参数>/。影棚几秒就好；街上要进城，约半分钟。
const Props := preload("res://脚本/街边造型.gd")
const Riding := preload("res://脚本/骑行造型.gd")
var Cars: GDScript
var out := "res://.godot/街车截图/%s/"
var cam := Camera3D.new()
var only := []

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	out = out % (args[0] if args.size() else "现在")
	only = args.slice(2)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	Cars = load("res://脚本/街景造型.gd")
	if args.size()>1 and args[1]=="街上": await street()
	else: await studio()
	quit()

func shot(title: String, from: Vector3, to: Vector3, fov := 34.0, wait := 4) -> void:
	if only.size() and not title in only: return
	cam.fov = fov
	cam.global_position = from
	cam.look_at(to)
	for i in wait: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out+title+".png")

func set_all(node: Node, key: String, value: Variant) -> void:
	if node is GeometryInstance3D: node.set_instance_shader_parameter(key,value)
	for c in node.get_children(): set_all(c,key,value)

func studio() -> void:
	var scene := Node3D.new()
	root.add_child(scene)
	root.msaa_3d = Viewport.MSAA_4X
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("4f86c0")
	sky.sky_horizon_color = Color("cfdfe8")
	sky.ground_bottom_color = Color("5a5a58")
	sky.ground_horizon_color = Color("b4b6b4")
	env.sky.sky_material = sky
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.25
	cam.environment = env
	cam.near = 0.03
	scene.add_child(cam)
	cam.make_current()
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	ground.mesh.size = Vector2(400,400)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("5b5c5e")
	mat.roughness = 0.95
	ground.material_override = mat
	scene.add_child(ground)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46,-150,0)
	sun.light_energy = 1.35
	sun.light_color = Color("fff4e2")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60
	scene.add_child(sun)
	var places := {}
	var x := 0.0
	var paints := {"轿车":"9c2f33","越野":"2c4a78","两厢":"dfe2e4","面包":"c9ccce","货车":"2c4a78"}
	for style: String in paints:
		var car := MeshInstance3D.new()
		var model: Dictionary = Cars.Vehicle.model(style)
		car.mesh = model.mesh
		scene.add_child(car)
		car.position.x = x
		car.set_instance_shader_parameter("coat",Color(paints[style]))
		car.set_instance_shader_parameter("glow",0.05)
		car.set_instance_shader_parameter("crew",1.0)
		car.set_instance_shader_parameter("plate",float(places.size()*37+11))
		places[style] = [x,model.half,car]
		x += 30
	for style: String in paints:
		var o := Vector3(places[style][0],0,0)
		var h: float = places[style][1]
		var tall: float = {"面包":0.95,"货车":1.2,"越野":0.85}.get(style,0.72)
		await shot(style+"前",o+Vector3(-3.4,1.55,-h-2.9),o+Vector3(0.1,tall,-0.2),34 if h<2.6 else 40)
		await shot(style+"后",o+Vector3(3.5,1.75,h+2.9),o+Vector3(-0.1,tall,0.2),34 if h<2.6 else 40)
	var o := Vector3.ZERO
	await shot("轿车侧",o+Vector3(-8.5,1.0,0),o+Vector3(0,0.72,0),34)
	await shot("车灯近看",o+Vector3(-1.75,0.95,-3.6),o+Vector3(-0.45,0.62,-2.1),34)
	await shot("尾灯近看",o+Vector3(1.9,1.15,3.5),o+Vector3(0.55,0.72,2.0),34)
	await shot("车轮近看",o+Vector3(-2.25,0.62,-2.2),o+Vector3(-0.85,0.36,-1.4),34)
	await shot("车窗近看",o+Vector3(-2.6,1.45,-1.5),o+Vector3(0,1.0,0.1),40)
	for style: String in ["面包","货车"]:
		o = Vector3(places[style][0],0,0)
		await shot(style+"车窗",o+Vector3(-3.0,1.7,-places[style][1]-0.4),o+Vector3(-0.2,1.4,-places[style][1]+1.2),40)
	# 出租车、警车：改前没有对应机位，只看改后
	if Cars.Vehicle.has_method("taxi_sign"):
		var cab := MeshInstance3D.new()
		var model: Dictionary = Cars.Vehicle.model("出租")
		cab.mesh = model.mesh
		scene.add_child(cab)
		cab.position.x = -30
		for q: Array in [["coat",Color("f2b23c")],["trim",Color("2f8f86")],["crew",1.0],["glow",0.05],["plate",36.0],["signal",5.0]]: cab.set_instance_shader_parameter(q[0],q[1])
		var top := MeshInstance3D.new()
		top.mesh = Cars.Vehicle.taxi_sign()
		cab.add_child(top)
		top.position = Vector3(0,model.roof,0.12)
		await shot("出租后",cab.position+Vector3(3.2,2.1,4.6),cab.position+Vector3(0,0.75,0.3),34)
		var police: Node3D = load("res://脚本/派出所.gd").new()
		scene.add_child(police)
		if police.has_method("_cars"): police._cars()
		police.position = Vector3(-70,0,0)
		var patrol := police.find_child("警车1",true,false) as Node3D
		if patrol: await shot("警车",patrol.global_position+Vector3(-3.6,1.7,4.4),patrol.global_position+Vector3(0.2,0.7,0),36)
		police.queue_free()
	# 公交
	var bus := MeshInstance3D.new()
	var kit: Dictionary = load("res://脚本/公交造型.gd").kit()
	bus.mesh = kit.body
	var wheels := MeshInstance3D.new()
	wheels.mesh = kit.wheels
	bus.add_child(wheels)
	for d: float in [-4.72,0.35]:
		for k: float in [-0.31,0.31]:
			var leaf := MeshInstance3D.new()
			leaf.mesh = kit.door
			bus.add_child(leaf)
			leaf.position = Vector3(1.22,0.38,d+k)
	scene.add_child(bus)
	bus.position.x = x
	set_all(bus,"coat",Color("2f8f86"))
	set_all(bus,"glow",0.05)
	await shot("公交前",bus.position+Vector3(5.6,2.0,-10.5),bus.position+Vector3(0.2,1.45,-1.2),42)
	await shot("公交后",bus.position+Vector3(-5.6,2.3,10.5),bus.position+Vector3(-0.2,1.45,1.2),42)
	x += 30
	# 骑车的：一人一格，头盔、人都在
	var line := []
	for i in 5:
		var a := MeshInstance3D.new()
		scene.add_child(a)
		a.position = Vector3(x+i*8,0,0)
		Riding.assemble(a,[0,1,2,3,4][i])
		line.append(a)
	cam.global_position = Vector3(x+16,3,-14)
	cam.look_at(Vector3(x+16,0,0))
	if only.is_empty() or only.any(func(n: String) -> bool: return "车前" in n or "车后" in n and "公交" not in n):
		for i in 150: await process_frame
	var names := ["外卖踏板车","骑自行车","踏板车","骑自行车二","电动自行车"]
	for i in 5:
		o = line[i].position
		await shot(names[i]+"前",o+Vector3(-2.3,1.35,-2.2),o+Vector3(0,0.82,0),36,30)
		await shot(names[i]+"后",o+Vector3(2.3,1.45,2.2),o+Vector3(0,0.82,0),36,30)
	x += 48
	# 停在路边的、共享的
	var props := Props.new()
	var kinds := ["单车","电动车"]
	for i in 2:
		var m := MeshInstance3D.new()
		m.mesh = props.model(kinds[i])
		scene.add_child(m)
		m.position.x = x+i*8
		await shot("路边"+kinds[i],m.position+Vector3(1.5,1.1,-1.9),m.position+Vector3(0,0.52,0),36)
	x += 16
	var maker: Node = load("res://脚本/交通设施.gd").new()
	for electric in [false,true]:
		var v: Node3D = Node3D.new()
		var made: Node = maker.bike(electric)
		var frame := made.get_node("车架")
		made.remove_child(frame)
		made.free()
		v.add_child(frame)
		scene.add_child(v)
		v.position.x = x
		await shot("共享电动车" if electric else "共享单车",v.position+Vector3(1.5,1.1,-1.9),v.position+Vector3(0,0.56,0),36)
		x += 8
	maker.free()
	# 夜里
	sun.light_energy = 0.03
	sky.sky_top_color = Color("0a1020")
	sky.sky_horizon_color = Color("1d2636")
	sky.ground_bottom_color = Color("0a0a0c")
	sky.ground_horizon_color = Color("1a1f2a")
	RenderingServer.global_shader_parameter_set("lamp_night",1.0)
	for style: String in paints:
		places[style][2].set_instance_shader_parameter("glow",1.0)
		places[style][2].set_instance_shader_parameter("signal",1.0)
	set_all(bus,"glow",1.0)
	for style: String in ["轿车","两厢"]:
		o = Vector3(places[style][0],0,0)
		await shot(style+"夜前",o+Vector3(-3.4,1.55,-5.2),o+Vector3(0.1,0.72,-0.2),34,10)
		await shot(style+"夜后",o+Vector3(3.5,1.75,5.2),o+Vector3(-0.1,0.72,0.2),34,10)

## 真街上：市区大路边摆好几辆车和骑手，位置写死，改前改后同一个画面
func street() -> void:
	seed(120)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui := current_scene.get_node("界面")
	var travel: Travel = ui.travel
	var day: DayNight = ui.day_night
	day.running = false
	travel.arrange(true)
	travel.player.set_physics_process(false)
	day.date = DayNight.day_of(2026,7,15)
	day.set_season(1)
	day.preview = 2
	day.hour = 10.5
	ui.hide()
	current_scene.add_child(cam)
	cam.current = true
	var flow = travel.find_child("街上",true,false)
	for view in [["街景白天",10.5],["街景黄昏",18.6],["街景夜里",21.5]]:
		if only.size() and not view[0] in only: continue
		day.hour = view[1]
		for i in 50:
			travel.player.global_position = travel.city.to_global(Vector3(41,2.5,-6))
			if i==8: travel._surround(true)
			await process_frame
		await stage(flow,travel,view[0])
	if only.is_empty() or only.any(func(n: String) -> bool: return n.begins_with("公交侧") or n.begins_with("路沿")):
		day.hour = 10.5
		for i in 50:
			travel.player.global_position = travel.city.to_global(Vector3(41,2.5,-6))
			if i==8: travel._surround(true)
			await process_frame
		await bus_side(flow,travel)
		await kerbs(flow,travel)

## 路边停一辆公交，从人行道上看侧面。镜头每张只挪 0.2 毫米连拍，叠在一起的面会一张一个样
func bus_side(flow, travel: Travel) -> void:
	const best := 3196
	flow.process_mode = Node.PROCESS_MODE_DISABLED
	for a in flow.cars+flow.riders+flow.people: a.hide()
	var guide = flow.cars[0]
	guide.edge = best
	guide.lane = flow._lanes(best)[0]-1
	guide.along = flow._lengths[best>>1]*0.5
	guide.offset = Vector2.ZERO
	flow._place(guide,0)
	var b = flow.buses._build()
	b.a.global_transform = guide.global_transform
	flow.buses._hang(b)
	set_all(b.a,"coat",Color("0f8a4f"))
	set_all(b.a,"glow",0.05)
	b.a.show()
	travel.player.global_position = b.a.to_global(Vector3(9,0.3,3))
	for q in [["公交侧面",Vector3(4.9,1.7,2.6),Vector3(0,1.6,-0.4),66.0],["公交侧窗",Vector3(3.4,1.75,-0.9),Vector3(1.2,1.85,-1.9),44.0]]:
		await shot(q[0],b.a.to_global(q[1]),b.a.to_global(q[2]),q[3],90)
		await creep(q[0])
	b.a.hide()
	flow.process_mode = Node.PROCESS_MODE_INHERIT

## 镜头每张只挪 0.2 毫米，连拍八张
func creep(title: String) -> void:
	if only.size() and not title in only: return
	var from := cam.global_position
	for i in 8:
		cam.global_position = from+cam.global_basis.x*0.0002*i
		for k in 2: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out+title+"_%d.png"%i)

## 路沿石：隔着马路看对面、蹲在路边近看、斑马线口的坡道
func kerbs(flow, travel: Travel) -> void:
	const best := 3196
	flow.process_mode = Node.PROCESS_MODE_DISABLED
	for a in flow.cars+flow.riders+flow.people: a.hide()
	var d: Vector2 = flow._direction(best)
	var r: Vector2 = -d.orthogonal()   # 走的方向的右手边
	var w: float = flow.net.widths[best>>1]*0.5
	var y: float = flow.levels[best>>1].x
	var parent: Node3D = flow.cars[0].get_parent()
	var at := func(along: float, right: float, up: float) -> Vector3:
		var p: Vector2 = flow._start(best)+d*along+r*right
		return parent.to_global(Vector3(p.x,y+up,p.y))
	var middle: float = flow._lengths[best>>1]*0.5
	# 最近的一条斑马线，路沿在那儿放成坡
	var ramp := []
	var near := INF
	for j in flow.streets.crossings:
		for a in j.arms:
			var edge: Vector2 = flow.streets.cross.edges_at(j,a,a.cross)
			var spot: Vector2 = j.center+a.axis*(a.start+3.0)+a.right*edge.y
			var far := spot.distance_to(flow._start(best)+d*middle)
			if not a.painted or far>near: continue
			near = far
			var from: Vector2 = spot+a.axis*5.5-a.right*3.6
			ramp = [parent.to_global(Vector3(from.x,j.y+1.3,from.y)),parent.to_global(Vector3(spot.x,j.y+0.05,spot.y))]
	travel.player.global_position = at.call(middle,w+2,0.3)
	for q in [["路沿对面",at.call(middle,w+0.9,1.65),at.call(middle+5,-w,0.1),30.0],["路沿近看",at.call(middle,w-2.6,0.75),at.call(middle+3.5,w,0.05),45.0],
			["路沿坡道",ramp[0],ramp[1],45.0]]:
		await shot(q[0],q[1],q[2],q[3],90)
		await creep(q[0])
	flow.process_mode = Node.PROCESS_MODE_INHERIT

func stage(flow, travel: Travel, title: String) -> void:
	const best := 3196   # 星华大街上一段平直的路，三车道带自行车道
	flow.process_mode = Node.PROCESS_MODE_DISABLED
	var glow: float = 1.0 if travel.day_night.sun_height<4 else 0.05
	for a in flow.cars+flow.riders: a.hide()
	var middle: float = flow._lengths[best>>1]*0.5
	var n: int = flow._lanes(best)[0]
	var spots := [[0,n-1,0.0],[1,n-1,-8.5],[2,maxi(n-2,0),-3.5],[3,n-1,9.5],[4,maxi(n-2,0),6.0],[5,maxi(n-2,0),-13.5],[6,n-1,-18.0],[7,n-1,20.0],[8,maxi(n-2,0),17.0],[9,0,-1.0],[10,0,11.0]]
	for q in spots:
		var a = flow.cars[q[0]]
		a.edge = best
		a.lane = q[1]
		a.along = middle+q[2]
		a.offset = Vector2.ZERO
		flow._place(a,0)
		a.set_instance_shader_parameter("glow",glow)
		a.set_instance_shader_parameter("signal",[1.0,0.0,4.0,1.0,2.0][q[0]%5])
		a.shade(true)   # 冻住以后没人再管投不投影子
		a.show()
	for k in 5:
		var a = flow.riders[k]
		a.edge = best
		a.along = middle-7+k*4.5
		a.offset = Vector2.ZERO
		flow._place(a,0)
		a.set_instance_shader_parameter("glow",glow)
		a.shade(true)
		a.show()
		var person: Node = a.get_node_or_null("人群底模")
		if person: person.process_mode = Node.PROCESS_MODE_ALWAYS   # 街上冻住了，人还得装出来
	var d: Vector2 = flow._direction(best)
	var c: Vector2 = flow._start(best)+d*middle
	var r: Vector2 = -d.orthogonal()
	var w: float = flow.net.widths[best>>1]*0.5
	var p: Vector2 = c+r*(w+1.6)+d*5.5
	var t: Vector2 = c+r*(w-6.0)-d*2.0
	var y: float = flow.levels[best>>1].x
	var parent: Node3D = flow.cars[0].get_parent()
	var from := parent.to_global(Vector3(p.x,y+1.55,p.y))
	travel.player.global_position = from-Vector3.UP*1.5
	cam.global_position = from
	cam.look_at(parent.to_global(Vector3(t.x,y+0.85,t.y)))
	for i in 220: await process_frame   # 镜头对着，骑手的人才会装出来
	from = parent.to_global(Vector3(p.x,y+1.55,p.y))
	await shot(title,from,parent.to_global(Vector3(t.x,y+0.85,t.y)),58,40)
	p = c+r*(w+1.0)-d*11.0
	t = c+r*(w-5.0)+d*1.0
	await shot(title+"二",parent.to_global(Vector3(p.x,y+1.5,p.y)),parent.to_global(Vector3(t.x,y+0.85,t.y)),52,40)
	if title=="街景白天":
		for a in flow.cars.slice(0,11):
			if not a.taxi: continue
			await shot("出租顶灯",a.to_global(Vector3(1.0,2.0,3.4)),a.to_global(Vector3(0,1.45,0.1)),34)
			break
	flow.process_mode = Node.PROCESS_MODE_INHERIT
