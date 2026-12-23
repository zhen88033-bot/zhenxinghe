extends SceneTree
## 只摆几栋楼的小展台，几秒就能看清 楼房.gdshader、市区近景.gd、小区.gd、附属医院.gd 改成了什么样，不用加载整座城：
##   godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/楼房展台.gd -- [夜里] [机位名 …]
## 图存到 .godot/楼房展台/。摆法跟城里一样，都走同一套函数。
var near := preload("res://脚本/市区近景.gd").new()
var estates := preload("res://脚本/小区.gd").new()

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func house(at: Vector3,size: Vector3,data: Color,color: Color,hospital := false) -> void:
	var cell := Node3D.new()
	if hospital: cell.set_meta("医院",true)
	root.add_child(cell)
	var t := Transform3D(Basis(Vector3.UP,PI)*Basis.from_scale(size),at)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = near._mass()
	mm.instance_count = 1
	mm.set_instance_transform(0,t)
	mm.set_instance_color(0,color)
	mm.set_instance_custom_data(0,data)
	mm.custom_aabb = AABB(at-size,size*2).grow(30)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	cell.add_child(mi)
	var groups := {}
	cell.set_meta("source",["楼",t,data,mm,0,t,color])
	near._facade(groups,t,data,cell)
	near.hang(cell,groups)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var night := "夜里" in args
	var only := Array(args).filter(func(a: String) -> bool: return a!="夜里")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.godot/楼房展台"))
	for q in [["day_horizon",Vector3(.62,.74,.88) if not night else Vector3(.02,.025,.05)],["day_zenith",Vector3(.16,.33,.68) if not night else Vector3(.005,.008,.02)],["day_sun",Vector3(3,2.8,2.5) if not night else Vector3.ZERO],
			["lamp_night",1.0 if night else 0.0],["city_lights",1.0],["weather_sky",Vector4(0,0,0,19.5 if night else 10.5)]]: RenderingServer.global_shader_parameter_set(q[0],q[1])
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_SKY
	world.environment.sky = Sky.new()
	world.environment.sky.sky_material = ProceduralSkyMaterial.new()
	world.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	if night:
		world.environment.background_energy_multiplier = 0.03
		world.environment.glow_enabled = true
	root.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8,0.6,0)
	sun.light_energy = 0.04 if night else 1.3
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 200
	root.add_child(sun)
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(2000,600)
	floor_mesh.material = StandardMaterial3D.new()
	floor_mesh.material.albedo_color = Color("8d8a84")
	var ground := MeshInstance3D.new()
	ground.mesh = floor_mesh
	root.add_child(ground)
	root.add_child(estates)
	var began := Time.get_ticks_msec()
	house(Vector3(0,0,-33),Vector3(110,26,66),Color(7,5.2,.37,.6),Color("c9b9a0"))
	estates._mall(estates,{gx=0.0,gz=0.0,gyaw=0.0,n="白桦商城",h=26.0,w=110.0})
	print("商场 %d ms" % (Time.get_ticks_msec()-began)); began = Time.get_ticks_msec()
	house(Vector3(200,0,-30),Vector3(76,15.6,20),Color(6,3.9,.4,.45),Color("cfd6d6"),true)
	house(Vector3(200,0,-66),Vector3(54,48.1,17),Color(6,3.7,.6,.5),Color("cfd6d6"),true)
	house(Vector3(138,0,-40),Vector3(32,18.5,15),Color(6,3.7,.2,.4),Color("cfd6d6"),true)
	var h := Node3D.new()
	h.position = Vector3(200,0,0)
	root.add_child(h)
	estates._clinic(h,"鸿雁医院",76,15.6,-20)
	estates._model(h,"急诊门",estates._side_door.bind(estates.RED),Vector3(-62,0,-32.5))
	estates._letters(h,"急 诊",Vector3(-62,3.62,-28.88),0.62,Color.WHITE)
	estates._model(h,"救护车",estates._ambulance,Vector3(-54.5,0,-29.1),PI/2)
	estates._letters(h,"住 院 部",Vector3(0,51.8,-56.5),3.0,Color("e8f4f2"))
	estates._model(h,"字架",estates._sign_frame,Vector3(0,49.6,-56.9))
	print("医院 %d ms" % (Time.get_ticks_msec()-began)); began = Time.get_ticks_msec()
	house(Vector3(300,0,-6.5),Vector3(46,3.9,13),Color(2,3.9,.31,.35),Color("c9b79a"))
	house(Vector3(300,3.9,-6.5),Vector3(46,14.5,12),Color(0,2.9,.52,.48),Color("c9b79a"))
	print("店铺 %d ms" % (Time.get_ticks_msec()-began)); began = Time.get_ticks_msec()
	house(Vector3(370,0,-7),Vector3(40,17.4,12),Color(0,2.9,.23,.48),Color("bfa488"))
	house(Vector3(430,0,-7),Vector3(34,70.8,14.5),Color(0,2.95,.7,.42),Color("c7ad8c"))
	house(Vector3(500,0,-16),Vector3(44,13.5,32),Color(2,4.5,.66,.4),Color("a9785f"))
	house(Vector3(500,13.5,-16),Vector3(34,81.4,26),Color(1,3.7,.5,.3),Color("5c7484"))
	house(Vector3(1000,0,-16),Vector3(34,70.3,26),Color(1,3.7,.514,.3),Color("6c7f88"))   # 另外两种幕墙
	house(Vector3(1060,0,-16),Vector3(34,70.3,26),Color(1,3.7,.524,.3),Color("77736a"))
	var props := preload("res://脚本/街边造型.gd").new()
	var names := ["报刊亭","阅报栏","灯箱","邮筒","配电箱","监控杆","雨水箅","路牌"]
	for i in names.size():
		var mi := MeshInstance3D.new()
		mi.mesh = props.model(names[i])
		mi.position = Vector3(1200+i*3.2,0.02,0)
		root.add_child(mi)
	var lamp := {}
	near.meshes["灯座"] = near._lamp()
	for key in ["灯座","树池","道旗"]: near._part(lamp,Transform3D(Basis.IDENTITY,Vector3(1196 if key!="树池" else 1194,0,0)),key,Vector3.ZERO)
	var street := Node3D.new()
	root.add_child(street)
	near.hang(street,lamp)
	print("住宅写字楼 %d ms" % (Time.get_ticks_msec()-began)); began = Time.get_ticks_msec()
	var clinic = load("res://脚本/附属医院.gd").new()
	clinic.set_process(false)
	clinic.position = Vector3(600,0,-15)
	clinic._building()
	clinic.add_child(clinic.s.build("门诊住院楼"))
	root.add_child(clinic)
	print("附属医院 %d ms" % (Time.get_ticks_msec()-began)); began = Time.get_ticks_msec()
	var town := City.new()
	town.position = Vector3(800,0,-300)
	var blocks = load("res://脚本/街区.gd").new()
	blocks.city = town
	blocks._begin("望山商圈",0,0)
	blocks._block(971980269,0,31,Color("bc9a75"),"振远广场",6)
	blocks._block(971992229,0,35,blocks.GLASS)
	blocks._finish()
	root.add_child(town)
	print("振远广场 %d ms" % (Time.get_ticks_msec()-began))
	var cam := Camera3D.new()
	cam.fov = 65
	cam.far = 3000
	root.add_child(cam)
	cam.make_current()
	var views := {"商场":[Vector3(12,6,46),Vector3(0,11,0)],"商场门口":[Vector3(9,1.7,19),Vector3(0,3.2,0)],"商场橱窗":[Vector3(24,1.7,9),Vector3(17,3,0)],
		"医院":[Vector3(222,9,34),Vector3(196,12,-30)],"医院门诊":[Vector3(209,1.7,-3),Vector3(199,3.4,-20)],"急诊":[Vector3(150,1.8,-18),Vector3(139,3,-32)],
		"店铺":[Vector3(309,1.7,8),Vector3(300,2.3,0)],"店铺近看":[Vector3(302,1.6,4.6),Vector3(298.6,1.75,0)],"店铺二":[Vector3(288,1.6,5.5),Vector3(284,1.8,0)],
		"板楼":[Vector3(382,2.2,18),Vector3(367,7.5,0)],"板楼近看":[Vector3(376,4.5,8),Vector3(371,5.5,0)],"高层":[Vector3(445,2.2,28),Vector3(428,13,0)],"写字楼":[Vector3(525,2.2,32),Vector3(500,22,0)],"写字楼近看":[Vector3(506,20,9),Vector3(500,22,-3)],
		"高层近看":[Vector3(434,16,14),Vector3(427,17,0)],"楼顶":[Vector3(392,27,16),Vector3(370,18,-8)],"高层楼顶":[Vector3(470,88,30),Vector3(430,72,-8)],
		"横遮阳板":[Vector3(1022,2.2,30),Vector3(998,22,0)],"深框":[Vector3(1082,2.2,30),Vector3(1058,22,0)],"幕墙远看":[Vector3(1130,40,230),Vector3(1010,35,-16)],
		"街边物件":[Vector3(1203,1.7,-5.2),Vector3(1202,1.1,0)],"街边物件二":[Vector3(1215,1.7,-6.0),Vector3(1215,1.5,0)],"灯杆":[Vector3(1192.5,1.7,-6.5),Vector3(1195.5,3.6,0)],
		"附属医院":[Vector3(624,6,29),Vector3(600,13,-15)],"附属医院门口":[Vector3(609,1.7,12),Vector3(599,3.6,-5)]}
	var plot: Array = preload("res://脚本/街区数据.gd").PLOTS[971980269]
	var a: Vector2 = plot[6]
	var b: Vector2 = plot[7%plot.size()]
	var n := (b-a).orthogonal().normalized()
	if Geometry2D.is_point_in_polygon((a+b)/2+n,PackedVector2Array(plot)): n = -n
	var e := (a+b)/2+n*34+(b-a).normalized()*18
	views["振远广场"] = [town.position+Vector3(e.x,3,e.y),town.position+Vector3((a.x+b.x)/2,11,(a.y+b.y)/2)]
	for title: String in views:
		if only.size() and not title in only: continue
		cam.look_at_from_position(views[title][0],views[title][1])
		for i in 5: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/楼房展台/%s.png" % title)
	quit()
