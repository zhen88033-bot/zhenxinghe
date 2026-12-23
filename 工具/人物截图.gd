extends SceneTree
## 人物的固定机位截图，改前改后各拍一次方便对比。要开窗口渲染，不能加 --headless；不锁鼠标、不开全屏。
## 用法（APPDATA 指向 .godot/test/ 下的空目录，DREAM_TEST=1）：
## Godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/人物截图.gd -- 改前 [影棚|五官|院子|街上]
## 图存到 .godot/人物截图/<第一个参数>/。影棚很快，只调脸就用「五官」；院子、街上要进主场景，可以分开同时跑。
const Actor := preload("res://脚本/旅人.gd")
const Models := preload("res://脚本/街景造型.gd")
const Looks := preload("res://脚本/父母造型.gd")
const Baby := preload("res://脚本/小宝宝.gd")
var out := "res://.godot/人物截图/%s/"
const NewBody := preload("res://脚本/底模人.gd")
var cam := Camera3D.new()
var swap := false  # 第三个参数写「新人」：男女同学换成底模做的人
var boys := false  # 影棚「新人」后面再写「男生」就拍男生

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func shot(title: String) -> void:
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out+title+".png")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	out = out % (args[0] if args else "现在")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var what: String = args[1] if args.size() > 1 else "影棚"
	swap = args.size() > 2 and args[2] == "新人"
	boys = "男生" in args
	if what in ["院子","街上"]: await world(what)
	else: await studio(what)
	quit()

func traveller(parent: Node3D, at: Vector3, yaw: float, setup := {}) -> Node3D:
	var a := Actor.new()
	for k in setup: a.set(k,setup[k])
	parent.add_child(a)
	a.position = at
	a.pose(yaw,0,0,false,false)
	a.expression(1)
	a.head.rotation = Vector3.ZERO
	return a

func passer(parent: Node3D, at: Vector3, yaw: float, coat: String, long_hair: bool, role: String, style: int, stride := 0.0) -> Node3D:
	var body := MeshInstance3D.new()
	var parts := Models.walker(Color(coat),long_hair,role,Models.DARK,style)
	parent.add_child(body)
	var limbs := Models.pedestrian(body,parts)
	body.position = at-Vector3.UP*Models.walk_cycle(limbs,.7,stride)
	body.rotation.y = yaw
	return body

## 一排人：旅人、男同学、女同学、爸爸、妈妈、奶奶、三个路人
func line_up(parent: Node3D, place: Callable, yaw: float) -> Array:
	var kids := [{"gear":false,"coat":Color("2d5b9a"),"hair":Color("2f2224")},{"gear":false,"coat":Color("2d5b9a"),"hair":Color("4a3029"),"long_hair":true,"male":false,"skin_tone":Color("f0c09b")}]
	var made := [traveller(parent,place.call(0),yaw),traveller(parent,place.call(1),yaw,kids[0]),traveller(parent,place.call(2),yaw,kids[1])]
	for q in [[0,"公务员",1,2],[1,"护士",1,0],[1,"银行职员",2,1]]:
		made.append(traveller(parent,place.call(made.size()),yaw,{"look":Looks.look(q[0],q[1],q[2],q[3],32,11)}))
	for q in [["963936",true,"上班族",3],["5c736d",false,"大学生",1],["d8d8ce",true,"退休居民",2]]:
		made.append(passer(parent,place.call(made.size()),yaw,q[0],q[1],q[2],q[3]))
	if swap:
		made[1].male = true
		put_on(made[1])
		put_on(made[2])
	return made

## 把一个旅人换成底模做的人
func put_on(a: Node3D, hair := Color.TRANSPARENT) -> Node3D:
	a.suit.free()
	var b := NewBody.new()
	a.suit = b
	b.wear(a,hair)
	return b

## 新旧两个同一个人并排，再来各种姿势、表情和发色
func compare(stage: Node3D) -> void:
	var kid := {"gear":false,"coat":Color("2d5b9a"),"hair":Color("4a3029"),"long_hair":not boys,"male":boys,"skin_tone":Color("f0c09b")}
	var pair := [traveller(stage,Vector3(.4,0,0),0,kid),traveller(stage,Vector3(-.4,0,0),0,kid)]
	put_on(pair[1])
	for view in [["正",0.0],["斜",.55],["侧",PI/2],["背",PI-.4]]:
		for a in pair: a.rotation.y = view[1]
		cam.size = 1.95
		cam.position = Vector3(0,.92,-9)
		cam.look_at(Vector3(0,.92,0))
		await shot("新旧全身"+view[0])
		cam.size = .72
		cam.position = Vector3(0,1.5,-9)
		cam.look_at(Vector3(0,1.5,0))
		for i in 2: pair[i].position.x = .3-.6*i
		await shot("新旧"+view[0])
		for i in 2: pair[i].position.x = .4-.8*i
	for a in pair: a.free()
	# 姿势：走、跑、坐着写字、举手、蹲、抱东西
	var acts := [
		func(a): a.pose(.9,0,.9,false,false,false,false,false,Vector3(0,0,-1.5)),
		func(a): a.pose(.9,0,.5,false,false,false,false,false,Vector3(0,0,-5.4)),
		func(a): a.sit(.7),
		func(a): a.sit(.7,0,1),
		func(a):
			a.pose(.7,0,0,false,false)
			a.squat(1.0),
		func(a): a.pose(.7,0,0,false,false,true)]
	for old in [true,false]:
		var row := []
		for i in 6:
			var a := traveller(stage,Vector3((2.5-i)*.62,0,0),0,kid)
			if not old: put_on(a)
			acts[i].call(a)
			a.expression(1)
			row.append(a)
		cam.size = 2.15
		cam.position = Vector3(0,.95,-9)
		cam.look_at(Vector3(0,.95,0))
		await shot("姿势"+("旧" if old else "新"))
		for a in row: a.free()
	var moods := [{},{"Fcl_MTH_A":.5},{"Fcl_EYE_Joy":1.0,"Fcl_MTH_Joy":1.0},{}]
	for i in 4:
		var a := traveller(stage,Vector3((1.5-i)*.42,0,0),.15,kid)
		put_on(a,[Color.TRANSPARENT,Color("2b2326"),Color("9a6a48"),Color("3a3f5c")][i]).mood(moods[i])
		if i == 3: a.expression(0)
	cam.size = .92
	cam.position = Vector3(0,1.42,-9)
	cam.look_at(Vector3(0,1.42,0))
	await shot("新人表情")

func studio(what: String) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("cfdfeb")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = .62
	cam.environment = env
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	root.add_child(cam)
	var light := DirectionalLight3D.new()
	root.add_child(light)
	light.rotation = Vector3(-.7,-2.55,0)
	light.light_energy = 1.2
	light.shadow_enabled = true
	var stage := Node3D.new()
	root.add_child(stage)
	if what == "新人":
		await compare(stage)
		return
	if what == "五官":
		var show := Node3D.new()
		stage.add_child(show)
		await faces(show)
		await nursery(stage)
		return
	var began := Time.get_ticks_msec()
	var people := line_up(stage,func(i): return Vector3((4-i)*.78,0,0),0)
	print("九个人 ",Time.get_ticks_msec()-began," 毫秒")
	var one := 0
	for m: MeshInstance3D in people[6].find_children("*","MeshInstance3D",true,false)+[people[6]]:
		if not m.mesh: continue
		for s in m.mesh.get_surface_count(): one += m.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX].size()/3
	print("一个路人 ",one," 个三角面")
	for view in [["正面",0.0],["侧面",PI/2],["背面",PI-.4],["斜面",.5]]:
		for p in people: p.rotation.y = view[1]
		cam.size = 4.1
		cam.position = Vector3(0,.9,-9)
		cam.look_at(Vector3(0,.9,0))
		await shot("全身"+view[0])
	for part in 3:
		for i in 9: people[i].visible = i/3 == part
		for turn in 2:
			for i in 3:
				people[part*3+i].rotation.y = [.0,.55][turn]
				people[part*3+i].position.x = (1-i)*.46
			cam.size = .8
			cam.position = Vector3(0,1.5,-9)
			cam.look_at(Vector3(0,1.5,0))
			await shot("近看%d%s" % [part,["正","斜"][turn]])
	for part in 3:
		for i in 9: people[i].visible = i/3 == part
		for view in [["上身",1.12,.86,[0.0,.6,PI-.45]],["腿脚",.42,.94,[.5]]]:
			for t in view[3].size():
				for i in 3:
					people[part*3+i].rotation.y = view[3][t]
					people[part*3+i].position.x = (1-i)*.56
				cam.size = view[2]
				cam.position = Vector3(0,view[1],-9)
				cam.look_at(Vector3(0,view[1],0))
				await shot("%s%d%s" % [view[0],part,["正","斜","背"][t] if view[3].size() > 1 else ""])
	for p in people: p.hide()
	await wardrobe(stage)
	await nursery(stage)

func nursery(stage: Node3D) -> void:
	for i in 3:
		var b := Baby.new()
		stage.add_child(b)
		b.position = Vector3((1-i)*.5,0,0)
		b.rotation.y = [0.0,.6,PI][i]
		b.pose(.5)
		if i == 1: b.sit(1)
	cam.size = .95
	cam.position = Vector3(0,.4,-9)
	cam.look_at(Vector3(0,.4,0))
	await shot("宝宝")

## 每种发型一颗头，每种上衣一个人，再来几个走着跑着的
func wardrobe(stage: Node3D) -> void:
	var show := Node3D.new()
	stage.add_child(show)
	var cuts := ["平头","短碎发","偏分","背头","碎发","秃顶","短发","波波头","长直发","双马尾","卷发","大波浪","马尾","丸子头","低髻","麻花辫"]
	for i in 16:
		var f := Actor.Figure.new()
		f.person(Color("f0c09b"),Color(["2f2224","4a3029","6b4a34","333246"][i%4]),i > 5,{"style":cuts[i],"seed":i*37})
		f.skull(true)
		f.hairdo()
		var m := MeshInstance3D.new()
		m.mesh = f.mesh()
		show.add_child(m)
		m.position = Vector3((3.5-i%8)*.37,.16-(i/8)*.62,0)
	cam.size = 1.72
	cam.position = Vector3(0,1.38,-9)
	cam.look_at(Vector3(0,1.38,0))
	for view in [["正",.35],["背",PI-.5]]:
		for m in show.get_children(): m.rotation.y = view[1]
		await shot("发型"+view[0])
	for c in show.get_children(): c.free()
	await faces(show)
	var tops := ["衬衫","制服","夹克","工装","西装","圆领","毛衣","开衫","翻领衫","卫衣","大褂","棉马甲","棉袄","连衣裙"]
	for i in 14:
		var l: Dictionary = Looks.look(i/7,"公务员",1,i%4,32,11).duplicate()
		l.merge({"top":tops[i],"gear":[],"sleeves":"长"},true)
		traveller(show,Vector3((3-i%7)*.62,-(i/7)*4,0),.45,{"look":l})
	cam.size = 2.4
	for row in 2:
		cam.position = Vector3(0,.95-row*4,-9)
		cam.look_at(Vector3(0,.95-row*4,0))
		await shot("上衣%d" % row)
	for c in show.get_children(): c.free()
	for i in 6:
		if i < 3:
			var a := traveller(show,Vector3((2.5-i)*.8,0,0),0,[{},{"gear":false,"coat":Color("2d5b9a"),"long_hair":true},{"look":Looks.look(1,"银行职员",2,1,32,11)}][i])
			a.pose(1.2,0,.9,false,false,false,false,false,Vector3(0,0,-[1.5,5.4,1.5][i]))
			a.expression(1)
		else: passer(show,Vector3((2.5-i)*.8,0,0),1.2,["963936","5c736d","2d5b9a"][i-3],i != 4,["上班族","大学生","小学生"][i-3],i,1.0)
	cam.size = 2.7
	cam.position = Vector3(0,.85,-9)
	cam.look_at(Vector3(0,.85,0))
	await shot("走动")
	show.free()

## 大头特写：男女老少各一张脸，三个角度，外加眼睛半闭和闭上
func faces(show: Node3D) -> void:
	var who := [["碎发",false,16,0,"2f2224"],["长直发",true,16,0,"4a3029"],["双马尾",true,16,1,"6b4a34"],["波波头",true,17,2,"333246"],["偏分",false,30,3,"2f2224"],["大波浪",true,30,1,"4a3029"],["低髻",true,68,0,"b9b3aa"],["平头",false,68,2,"a8a29a"]]
	var made := []
	for i in 8:
		var q: Array = who[i]
		var more := {"style":q[0],"seed":i*37,"age":q[2],"temper":q[3]}
		var f := Actor.Figure.new()
		f.person(Color("f0c09b"),Color(q[4]),q[1],more)
		f.push(Transform3D(Basis.IDENTITY,-Actor.NECK))
		f.skull()
		f.hairdo()
		f.pop()
		var m := MeshInstance3D.new()
		m.mesh = f.mesh()
		show.add_child(m)
		m.position = Vector3((1.5-i%4)*.38,-(i/4)*.46,0)
		var lids := []
		for side in [-1,1]:
			var e := Actor.Figure.new()
			e.person(Color("f0c09b"),Color(q[4]),q[1],more)
			e.push(Transform3D(Basis.IDENTITY,-Actor.NECK))
			var at: Vector3 = Actor.Figure.EYE_AT*Vector3(side,1,1)-Actor.NECK
			e.eye(side,at,Actor.Figure.SHUT)
			var n := MeshInstance3D.new()
			n.mesh = e.mesh()
			m.add_child(n)
			n.position = at
			n.scale.y = Actor.Figure.SHUT
			lids.append(n)
		made.append([m,lids])
	cam.size = .88
	cam.position = Vector3(0,-.055,-9)
	cam.look_at(Vector3(0,-.055,0))
	for view in [["正",0.0,1.0],["斜",.55,1.0],["侧",PI/2,1.0],["半闭",.25,.45],["闭",.25,.13]]:
		for q in made:
			q[0].rotation.y = view[1]
			for n in q[1]: n.scale.y = Actor.Figure.SHUT*view[2]
		await shot("五官"+view[0])
	for c in show.get_children(): c.free()

func world(what: String) -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui := current_scene.get_node("界面")
	var travel = ui.travel
	ui.day_night.running = false
	travel.player.set_physics_process(false)
	travel.day_night.set_season(1)
	ui.hide()
	current_scene.add_child(cam)
	cam.fov = 42
	cam.current = true
	var stage := Node3D.new()
	current_scene.add_child(stage)
	for i in 20: await physics_frame
	if what == "院子":
		await scene(stage,travel.player.global_position,what)
		unload_current_scene()
		await create_timer(.3).timeout
		return
	await travel.go(true,travel.city.get_node("进城的地方"))
	for i in 20: await physics_frame
	await scene(stage,(travel.city.get_node("星华商业街/便利店") as Node3D).to_global(Vector3(3,.15,9)),what)
	unload_current_scene()
	await create_timer(.3).timeout

## 四周哪个方向最空，就朝哪边站
func clear_way(spot: Vector3) -> float:
	var best := 0.0
	var most := -1.0
	for i in 24:
		var yaw := i*TAU/24
		var room := 9.0
		for q in [[0.0,6.5,0.0],[PI/2,3.0,0.0],[-PI/2,3.0,0.0],[.35,6.5,0.0],[-.35,6.5,0.0]]:
			var from := spot+Vector3.UP*1.3
			var to := from+Vector3.FORWARD.rotated(Vector3.UP,yaw+q[0])*float(q[1])
			var hit := root.world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,to,1))
			if hit: room = minf(room,from.distance_to(hit.position)/float(q[1]))
		if room > most:
			most = room
			best = yaw
	return best

func scene(stage: Node3D, spot: Vector3, title: String) -> void:
	var toward := clear_way(spot)
	print(title,"　",spot,"　朝向 ",toward)
	stage.global_position = spot
	for c in stage.get_children(): c.free()
	var ahead := Vector3(-sin(toward),0,-cos(toward))
	var side := ahead.cross(Vector3.UP)
	line_up(stage,func(i): return side*((i-4)*.62)-ahead*(.25*(i%2)),toward)
	var clock = current_scene.get_node("界面").day_night
	for hour in [10.5,17.6,21.0]:
		clock.hour = hour
		cam.global_position = spot+ahead*5.6+Vector3.UP*1.45
		cam.look_at(spot+Vector3.UP*.95)
		for i in 20: await process_frame
		await shot("%s%d点" % [title,int(hour)])
	clock.hour = 10.5
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	var gpu := []
	for i in 160:
		await process_frame
		if i >= 60: gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	gpu.sort()
	print("显卡每帧 %.2f 毫秒，图元 %d，绘制 %d" % [gpu[gpu.size()/2],RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	cam.global_position = spot+ahead*1.75+Vector3.UP*1.5-side*1.55
	cam.look_at(spot+Vector3.UP*1.4-side*1.7)
	await shot(title+"近看")
