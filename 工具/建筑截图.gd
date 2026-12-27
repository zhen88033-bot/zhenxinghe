extends SceneTree
const SITE := Transform3D(Basis(Vector3.UP,0.3550599673),Vector3(-2469.17,0,-3615.086))
func _initialize():
	run.call_deferred()

func run():
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui = current_scene.get_node("界面")
	var travel = ui.travel
	var p = travel.player
	ui.day_night.running = false
	travel.arrange(true)
	ui.day_night.date = DayNight.day_of(2026,5,12)
	ui.day_night.hour = 10.5
	ui.day_night.preview = 2
	p.life.data.enabled = false
	p.set_flying(true)
	var at: Transform3D = travel.city.global_transform*SITE
	var site = travel.city.get_node_or_null("春晖新居工地")
	for q in [["街景",Vector3(24,23,35),Vector3(-3,5,-22)],["路面",Vector3(-25,2.3,6.5),Vector3(-32,1.3,3.45)],["占道",Vector3(-18,9,4.8),Vector3(-30,0.1,3.45)],["楼顶",Vector3(31,11,-14),Vector3(30,9,-21)],["工地",Vector3(-17,3,-11),Vector3(-16,3,-26)],["装修",Vector3(28,1.7,-21),Vector3(27,1,-27)],["封顶",Vector3(20,24,24),Vector3(-15,8,-26)],["交房",Vector3(15,22,29),Vector3(-25,8,-24)]]:
		if not site and q[0]!="街景": continue
		if q[0]=="路面":
			var road = travel.city.get_node("春晖市政养护班")
			road.post.row(true).count = 1
			road.section = -1
			road.update_day()
		if q[0] in ["封顶","交房"]:
			p.life.data.trade.site.days = 60 if q[0]=="封顶" else 90
			site.update_day()
		for i in (500 if q[0]=="街景" else 24):
			at = travel.city.global_transform*SITE
			p.global_position = at*q[1]-Vector3.UP*p._cam_y
			p.velocity = Vector3.ZERO
			await physics_frame
		var v: Vector3 = (at*q[2]-p.eye()).normalized()
		p.look_to(atan2(-v.x,-v.z),asin(v.y))
		for i in 12: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("res://.godot/"+("改后" if site else "改前")+q[0]+".jpg",0.94)
	quit()
