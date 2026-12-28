extends SceneTree
const Service := preload("res://脚本/公用业务.gd")
const OUT := "C:/枕星河-Dot-D实拍/新玩法/"
var p: Player
var ui
var city
var service
func _initialize() -> void: run.call_deferred()
func frames(n: int) -> void:
	for i in n: await physics_frame
func put(at: Vector3) -> void:
	p.velocity=Vector3.ZERO
	p.global_position=at
	await frames(5)
func aim(to: Vector3) -> void:
	var d := (to-p.eye()).normalized()
	p.look_to(atan2(-d.x,-d.z),asin(d.y))
func use(sp: StaticBody3D) -> bool:
	var pos:=sp.position
	await put(service.to_global(Vector3(pos.x,0,pos.z+1.1)))
	aim(sp.get_child(0).global_position)
	await frames(4)
	if p.target!=sp: print("未命中 ",sp.prompt()); return false
	var k:=InputEventKey.new()
	k.physical_keycode=KEY_E
	k.pressed=true
	root.push_input(k,true)
	await frames(3)
	return true
func shot(title: String,eye: Vector3,look: Vector3) -> void:
	for i in 20:
		p.velocity=Vector3.ZERO
		p.global_position=service.to_global(eye)-Vector3.UP*p._cam_y
		aim(service.to_global(look))
		await RenderingServer.frame_post_draw
	var err := root.get_texture().get_image().save_jpg(OUT+title+".jpg",.94)
	print("实拍 ",title," ",err)
func run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	ui=current_scene.get_node("界面")
	p=ui.player
	city=ui.travel.city
	ui.day_night.running=false
	ui.day_night.date=DayNight.day_of(2026,10,18)
	ui.day_night.hour=10.5
	ui.day_night.climate=Vector4.ZERO
	ui.travel.arrange(true)
	p.life.data.enabled=false
	p.cam.fov=83.0
	for kind in Service.SITES:
		var host=city.works
		if kind in ["D1","D3","D4"]:
			var n: String={"D1":"枕钢热电厂","D3":"城南供电所","D4":"城南自来水厂"}[kind]
			host=city.units.filter(func(u): return u.name==n)[0]
		await put(host.to_global(Service.SITES[kind].at+Vector3(0,.3,1.2)))
		host.finish_now()
		await frames(8)
		service=host._inner.get_node(kind+"实体营业工作台")
		if not await use(service.start_spot): quit(2); return
		match kind:
			"D1":
				for i in 3:
					for j in service.req[i]:
						if not await use(service.handles[i]): quit(2); return
			"D2":
				for i in service.sequence:
					if not await use(service.field[i]): quit(2); return
				var at: Vector3=service.field[service.sequence[-1]].position
				await shot("D2-风光实地记录",at+Vector3(1.25,1.62,2.4),at+Vector3(0,1.15,0))
			"D3":
				if not await use(service.field[service.report_site]): quit(2); return
				if not await use(service.handles[service.free_team]): quit(2); return
			"D4":
				var total :=0
				for i in 3:
					if not await use(service.field[i]): quit(2); return
					total+=service.readings[i][1]-service.readings[i][0]
				for i in total/10:
					if not await use(service.handles[0]): quit(2); return
				for i in total%10:
					if not await use(service.handles[1]): quit(2); return
			"D5":
				for i in 2:
					if not await use(service.field[service.sequence[i]]): quit(2); return
				var at: Vector3=service.field[service.sequence[1]].position
				await shot("D5-住户门口回访",at+Vector3(.9,1.65,2.30),at+Vector3(0,.9,0))
			"D6":
				for i in 3:
					var v:int=(service.req[0]-1+i)%3
					for j in v+1:
						if not await use(service.handles[i]): quit(2); return
		if not await use(service.submit_spot): quit(2); return
		ui.hide()
		await shot(kind+"-"+service.cfg.title,Vector3(0,1.7,2.45),Vector3(0,1.36,0))
		ui.show()
	quit(0)
