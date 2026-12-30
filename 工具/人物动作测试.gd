extends SceneTree
const Actor := preload("res://脚本/旅人.gd")
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, title: String) -> void:
	if ok: return
	if errors < 5: push_error(title)
	errors += 1

func run() -> void:
	var actor := Actor.new()
	root.add_child(actor)
	for motion in [Vector3.ZERO,Vector3.FORWARD*2.6,Vector3.FORWARD*5.4,Vector3.RIGHT*5.4,Vector3.BACK*2.6,Vector3(-2,0,-2)]:
		for frame in 64:
			var phase := TAU*frame/64
			actor.pose(0,.45,phase,false,false,false,false,false,motion)
			for i in 2:
				var shoe := actor.boots[i]
				var sole := shoe.to_global(Vector3.DOWN*.11)
				check(sole.is_finite() and sole.y >= -.001,"脚底穿地")
				if sin(phase+i*PI) <= .0001:
					check(absf(sole.y)<.001 and shoe.global_basis.y.y>.999,"支撑脚离地")
				check(actor.knees[i].rotation.x<=.001,"膝盖反折")
				check(actor.hands[i].transform.is_finite(),"手腕")
			check(actor.boots[0].global_position.x < actor.boots[1].global_position.x,"双脚交叉")
	actor.pose(0,0,0,true,true)
	actor.reset_pose(false)
	actor.squat(1.14)
	check(absf(actor.boots[0].to_global(Vector3.DOWN*.11).y)<.001,"下蹲")
	actor.position = Vector3.ZERO
	actor.pose(0,0,0,false,false,true,false,true)
	check(not actor.body.visible and not actor.legs[0].visible and actor.props.items["包裹"].visible,"第一人称")
	actor.pose(0,0,0,false,false)
	check(actor.body.visible and not actor.props.items["包裹"].visible and actor.boots[0].basis.is_equal_approx(Basis.IDENTITY),"复位")
	var explorer := Actor.new()
	root.add_child(explorer)
	for sex in ["男","女"]:
		explorer.explorer_look(sex)
		explorer.pose(0,0,0,false,false)
		for i in 2:
			var wrist := explorer.hands[i].position
			check(wrist.z < 0 and wrist.x*(i*2-1) > explorer.shoulder and wrist.y < .8,sex+"自由探索站立时双手垂在身侧")
	explorer.free()
	print("人物动作测试失败数 ",errors)
	if OS.has_environment("FIGURE_CAPTURE"):
		await preview(actor)
	quit(int(errors>0))

func preview(actor: Node3D) -> void:
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.18
	camera.position = Vector3(0,1.53,-5)
	camera.look_at(Vector3(0,.9,0))
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("cfdfeb")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = .66
	camera.environment = env
	var light := DirectionalLight3D.new()
	root.add_child(light)
	light.rotation = Vector3(-.7,-2.55,0)
	light.light_energy = 1.24
	actor.position.x = 1.2
	actor.expression(1)
	actor.head.rotation = Vector3.ZERO
	for i in 2:
		var other := Actor.new()
		root.add_child(other)
		other.position.x = -i*1.2
		other.pose(1.18 if i==0 else PI-.49,0,.52 if i==0 else 0.0,false,false,false,false,false,Vector3.FORWARD*5.4 if i==0 else Vector3.ZERO)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/旅人.png")
