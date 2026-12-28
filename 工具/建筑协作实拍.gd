extends SceneTree
const S := preload("res://脚本/建筑协作样板.gd")
const OUT := "C:/枕星河-Dot-E实拍-最终/"
var p
var ui
func _initialize(): run.call_deferred()
func frames(n: int):
	for i in n: await physics_frame
func aim(s,q: Vector3):
	var d: Vector3 = (s.to_global(q)-p.eye()).normalized()
	p.look_to(atan2(-d.x,-d.z),asin(d.y))
func shot(s,title: String,eye: Vector3,look: Vector3):
	for i in 30:
		p.global_position = s.to_global(eye)-Vector3.UP*p._cam_y
		p.velocity = Vector3.ZERO
		aim(s,look)
		await RenderingServer.frame_post_draw
	var path := OUT+title+".jpg"
	var err := root.get_texture().get_image().save_jpg(path,.94)
	print("实拍 ",path," ",err)
func run():
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	ui = current_scene.get_node("界面")
	var travel = ui.travel
	p = travel.player
	travel.arrange(true)
	ui.day_night.running = false
	ui.day_night.date = DayNight.day_of(2026,5,12)
	ui.day_night.hour = 10.5
	ui.day_night.preview = 2
	ui.day_night.weather_mode = 2
	p.life.data.enabled = false
	var site = travel.city.get_node("春晖新居工地")
	var road = travel.city.get_node("春晖市政养护班")
	var fit = travel.city.get_node("春晖装修队")
	p.global_position = site.to_global(Vector3(0,.4,-6))
	await frames(120)
	site.update_day()
	road.update_day()
	fit.update_day()
	p.cam.fov = 86
	for i in 4:
		if not OS.get_cmdline_user_args().is_empty() and str(i+1)!=OS.get_cmdline_user_args()[0]: continue
		var u: Node3D = [site,road,fit,fit][i]
		var s: Node3D = u.find_child(S.TITLES[i],true,false)
		if not s:
			push_error("没有样板")
			quit(1)
			return
		p.set_flying(false)
		p.global_position = s.to_global(Vector3(0,.1,1.75))
		p.velocity = Vector3.ZERO
		await frames(10)
		s._daily()
		if i==0 and not site.helmet: site.borrow()
		for j in 3:
			if i==0: s.spots[2*j+s.goal[j]].use()
			else:
				for k in 3:
					if s.state[j]!=s.goal[j]: s.spots[j].use()
		if s.state!=s.goal:
			push_error("没有完成现场布置")
			quit(2)
			return
		ui.hide()
		await shot(s,["E1-放线样板","E2-便道导向","E3-软装样板","E4-屋面湿痕"][i],Vector3(2.60,1.85,1.65) if i==2 else Vector3(0,2.25,3.35),Vector3(-.20,.8,-.4) if i==2 else Vector3(0,.82,-.12))
		p.global_position = s.to_global(Vector3(0,.09,2.15))
		p.velocity = Vector3.ZERO
		await frames(8)
		s.begin_check()
		if not s.testing:
			push_error("师傅未开始现场复核")
			quit(3)
			return
		for j in 60*8:
			await physics_frame
			if s._arrived: break
		var a: Vector3 = s.actor.position
		await shot(s,["E1-师傅放线复核","E2-NPC走便道","E3-设计师复核软装","E4-师傅查湿痕"][i],Vector3(2.55,1.75,1.75) if i==2 else a+Vector3(1.35,1.6,1.95),a+Vector3(0,.83,0))
		s.testing = false
		if i==0: site.helmet = false
	quit(0)
