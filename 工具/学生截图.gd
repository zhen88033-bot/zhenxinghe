extends SceneTree
## 初中生、高中生的固定机位截图，改前改后各拍一次方便对比。要开窗口渲染，不能加 --headless；不锁鼠标、不开全屏。
## 用法（APPDATA 指向 .godot/test/ 下的空目录，DREAM_TEST=1；四种机位可以各开一个同时跑）：
## Godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/学生截图.gd -- 改前 [影棚|校门|教室|自己]
## 图存到 .godot/学生截图/<第一个参数>/。
const Models := preload("res://脚本/街景造型.gd")
const Story := preload("res://脚本/人生档案.gd")
const Saves := preload("res://脚本/存档.gd")
var out := "res://.godot/学生截图/%s/"
var cam := Camera3D.new()

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func shot(title: String, wait := 10) -> void:
	for i in wait: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out+title+".png")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	out = out % (args[0] if args else "现在")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	match args[1] if args.size() > 1 else "影棚":
		"校门": await gates()
		"教室": await lesson(false)
		"自己": await lesson(true)
		_: await studio()
	quit()

## 街上的初中生、高中生各两三个：正、侧、背、近看、走路、坐着
func studio() -> void:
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
	var row := []
	for q in [["初中生",true,0,"长直发"],["初中生",true,1,"双马尾"],["初中生",false,2,""],["高中生",true,3,"长直发"],["高中生",false,5,""]]:
		var parts := Models.walker(Color("3163a3"),q[1],q[0],Models.DARK,q[2]).duplicate()
		if q[3]: parts.style = q[3]
		var body := MeshInstance3D.new()
		root.add_child(body)
		var limbs := Models.pedestrian(body,parts)
		row.append([body,limbs])
	for view in [["正面",0.0,0.0],["斜面",.6,0.0],["侧面",PI/2,0.0],["背面",PI-.4,0.0],["走路",1.0,1.0]]:
		for i in row.size():
			var body: Node3D = row[i][0]
			body.position = Vector3((2-i)*.72,-Models.walk_cycle(row[i][1],.7,view[2]),0)
			body.rotation.y = view[1]
		frame(2.15,.92)
		await shot(view[0])
	for i in row.size():
		row[i][0].position = Vector3((2-i)*.5,0,0)
		row[i][0].rotation.y = .25
		Models.walk_cycle(row[i][1],0,0)
	frame(.95,1.42)
	await shot("近看")
	# 坐姿：大腿放平，小腿垂下
	for i in row.size():
		row[i][0].position = Vector3((2-i)*.72,0,0)
		row[i][0].rotation.y = .75
		for k in 2:
			var leg: Node3D = row[i][1][k*2+1]
			leg.rotation.x = PI/2
			leg.get_child(0).rotation.x = -PI/2
			row[i][1][k*2].rotation.x = .5
	frame(2.15,.92)
	await shot("坐着")

func frame(size: float, y: float) -> void:
	cam.size = size
	cam.position = Vector3(0,y,-9)
	cam.look_at(Vector3(0,y,0))

## 上学时间两所中学门口走进来的学生
func gates() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui := current_scene.get_node("界面")
	var travel = ui.travel
	var flow = travel.get_node("街上")
	var local = flow.neighborhood
	travel.day_night.running = false
	travel.player.set_physics_process(false)
	travel.arrange(true)
	travel.day_night.date = travel.day_night.day_of(2026,9,7)
	ui.hide()
	current_scene.add_child(cam)
	cam.fov = 38
	cam.current = true
	for q in [["星河中学","初中"],["星河高级中学","高中"]]:
		var gate: Transform3D = local.sites[q[0]]
		travel.day_night.hour = 7.31
		travel.player.global_position = gate.origin-travel.origin()+Vector3.UP
		local.seconds = 1.0
		for i in 90: await physics_frame
		var who: Array = local.residents.filter(func(r): return r.visible and r.job == q[1]+"生")
		print(q[1]," 在场 ",who.size()," 人 ",who.map(func(r): return "%s %s" % [r.name,r.activity]))
		if who.is_empty(): continue
		var ahead: Vector3 = -who[0].global_basis.z
		var side := ahead.cross(Vector3.UP)
		var first: Vector3 = who[0].global_position
		cam.global_position = first+ahead*3.1+side*1.5+Vector3.UP*1.35
		cam.look_at(first-ahead*1.2+Vector3.UP*.8)
		await shot(q[1]+"上学",40)
		cam.global_position = who[0].global_position+ahead*2.0+side*.7+Vector3.UP*1.45
		cam.look_at(who[0].global_position+Vector3.UP*1.05)
		await shot(q[1]+"近看",20)

## 初一的教室：同班同学坐着上课，还有玩家自己的样子
func lesson(self_only: bool) -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		print("请把 APPDATA 指向 .godot/test/ 下的空目录再跑")
		return
	seed(7)
	Saves.fresh_life = true
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	var ui = current_scene.get_node("界面")
	var p: Player = ui.player
	var life = ui.life_story
	for i in 900:
		if life.active() and not p.locked: break
		await physics_frame
	var s: Dictionary = life.s
	var day: DayNight = ui.day_night
	day.running = false
	day.date = day.day_of(2026,9,7)
	s.seed = 43210
	s.born = day.date-int(12.6*365.25)
	s.last = day.date-1
	s.mates = []
	day.hour = 7.4
	life._restored()
	for i in 20: await physics_frame
	var room: Node3D = life.classroom
	print("学段 ",life.stage()," 教室 ",room.enabled)
	p.global_position = room.room.to_global(room.seats[room.my_seat]+Vector3(.6,.3,.95))
	for i in 900:
		if not room.mates.is_empty(): break
		await process_frame
	day.hour = 8.05
	for i in 200: await physics_frame
	print("同学 ",room.mates.size())
	ui.hide()
	room.ui.hide()
	room.room.add_child(cam)
	cam.fov = 52
	cam.current = true
	if self_only:
		await myself(p,life,day,room)
		return
	var mid := Vector3.ZERO
	for m in room.mates: mid += m[0].position/room.mates.size()
	cam.position = mid+Vector3(-3.6,1.75,1.0)
	cam.look_at(room.room.to_global(mid+Vector3(0,.85,0)))
	await shot("教室",40)
	cam.fov = 40
	for girl in [true,false]:
		var pick: Array = room.mates.filter(func(m): return (m[1].s == "女") == girl)
		pick.sort_custom(func(a,b): return a[0].position.x < b[0].position.x)
		var a: Node3D = pick[0][0]
		cam.position = a.position+Vector3(-1.5,1.35,.5)
		cam.look_at(room.room.to_global(a.position+Vector3(0,1.0,0)))
		await shot("女同学" if girl else "男同学",20)

## 玩家自己站在过道里
func myself(p: Player, life, day: DayNight, room: Node3D) -> void:
	var s: Dictionary = life.s
	cam.fov = 40
	p.set_physics_process(false)
	for woman in [true,false]:
		for grade in [12.6,16.5]:
			s.sex = "女" if woman else "男"
			s.born = day.date-int(grade*365.25)
			s.track = "高中" if grade > 15 else ""
			s.track_start = day.date-30
			life._apply_age()
			var body: Node3D = p._avatar
			body.show()
			body.top_level = true
			body.global_position = room.room.to_global(Vector3(-room.half+2.15,0,room.mid+.9))
			body.pose(room.room.global_rotation.y-PI/2,0,0,false,false)
			body.suit.follow()
			var front: Vector3 = -body.global_basis.z.normalized()
			cam.global_position = body.global_position+front*2.35+Vector3.UP*1.5
			cam.look_at(body.global_position+Vector3.UP*.78)
			await shot("自己%s%s" % ["高中" if grade > 15 else "初中","女" if woman else "男"],20)
