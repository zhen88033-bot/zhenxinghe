extends "res://工具/厂车测试.gd"
## 跟爸爸去厂里的实拍。要开窗口渲染，不能加 --headless：
##   DREAM_TEST=1 APPDATA=.godot/test/… godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/厂车截图.gd -- [路上 厂里 收工]
## 图存到 .godot/厂车/
const OUT := "res://.godot/厂车/"

func look(at: Vector3) -> void:
	var v := (at-p.eye()).normalized()
	p.look_to(atan2(-v.x,-v.z),asin(v.y))

func shot(title: String, wait := 30) -> void:
	await frames(wait)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT+title+".png")
	print("截图 ",title)

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await frames(30)
	ui = current_scene.get_node("界面")
	life = ui.life_story
	world = ui.travel
	p = ui.player
	day = ui.day_night
	bus = life.shuttle
	await settle()
	day.climate = Vector4.ZERO
	var part: String = (Array(OS.get_cmdline_user_args())+["路上"])[0]
	if part=="路上":
		await out()
		await follow(func(): return bus._gap_to(bus._door_at())<11 and bus.leg=="去走",120)
		p.global_position = world.city.to_global(bus.place_at)+Vector3(0,.15,0)+Basis(Vector3.UP,bus._yaw)*Vector3(.6,0,3.2)
		await frames(3)
		look(world.city.to_global(bus.place_at)+Vector3(0,1.2,0))
		await shot("跟着走",10)
		if "跟着走" in OS.get_cmdline_user_args(): return quit()
		await follow(func(): return bus.leg=="上车",60)
		await get_on()
		await until(func(): return bus.leg=="乘" and bus.ride.speed>4,25)
		look(bus.dad.global_position+Vector3(0,1.15,-.9))
		await shot("车上",20)
	elif part=="厂里":
		var u: Node3D = bus.plant
		day.hour = 9.5
		p.global_position = u.to_global(Vector3(-2,.1,-17))
		await until(func(): return u.ready_ and is_instance_valid(bus.dad),40)
		p.global_position = u.to_global(Vector3(-13.6,u.F+.05,-27.6))
		await frames(200)
		look(bus.dad.global_position+Vector3(0,1.1,0))
		await shot("车间",40)
		p.global_position = u.to_global(Vector3(-13.2,u.F+.05,-24.4))
		await frames(60)
		look(bus.dad.global_position+Vector3(0,1.2,0))
		await shot("参观廊",40)
	else:
		var u: Node3D = bus.plant
		day.hour = life.household.Plan.shift(life.s,0,day.date).y-.85
		p.global_position = u.to_global(Vector3(-2,.1,-17))
		await until(func(): return u.ready_ and is_instance_valid(bus.dad),40)
		p.global_position = u.to_global(Vector3(-14.6,u.F+.05,-28.2))
		await until(func(): return bus.leg=="出厂",60)
		await follow(func(): return bus._gap_to(bus._door_at() if bus.ride else Vector3.INF)<11,200)
		look(bus.ride.global_position+Vector3(0,1.6,0))
		await shot("收工",8)
	quit()
