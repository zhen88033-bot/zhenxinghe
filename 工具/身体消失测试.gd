extends SceneTree
## 没力气或抱着包裹时在第一人称待一会儿，再切回第三人称，身体要跟着回来，不能只剩帽子和围巾。
## 出不出现在画面里要真的渲染才知道，所以得开窗口，不能加 --headless：
## Godot --path . --windowed --resolution 960x720 --audio-driver Dummy --script res://工具/身体消失测试.gd -- [截图存到哪]
var errors := 0

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok: errors += 1
	print("通过 " if ok else "失败 ",what)

func frames(n: int) -> void:
	for i in n: await physics_frame
	for i in 3: await process_frame

func run() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-.8,.5,0)
	root.add_child(sun)
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_COLOR
	air.environment.background_color = Color("9fb4c4")
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color.WHITE
	air.environment.ambient_light_energy = .5
	root.add_child(air)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	root.add_child(ground)
	var p: Player = load("res://场景/玩家.tscn").instantiate()
	root.add_child(p)
	p.look_to(0,-.15)
	p.third_person = true
	await frames(60)
	var a := p._avatar
	check(a.visible and a.suit.visible,"第三人称看得见身体")
	p.third_person = false
	await frames(20)
	check(not a.visible,"第一人称平时不显示角色")
	var parcel := {"enabled":p.life.data.enabled,"job":p.life.data.job}
	p.life.data.enabled = true
	p.life.data.job = "送货"
	await frames(20)
	check(a.visible and not a.body.visible and not a.suit.visible,"第一人称抱着包裹只看得见手")
	p.third_person = true
	await frames(60)
	check(a.body.visible and a.suit.visible,"抱着包裹切回第三人称，身体回来了")
	p.life.data.merge(parcel,true)
	await frames(30)
	check(a.suit.visible,"放下包裹，身体还在")
	var args := OS.get_cmdline_user_args()
	if args:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(args[0])
	print("身体消失测试失败数 ",errors)
	quit(int(errors > 0))
