extends SceneTree
const Hall := preload("res://脚本/厂房内景.gd")
var p: Player
var ui
var unit
func _initialize() -> void: run.call_deferred()
func frames(n: int) -> void:
	for i in n: await physics_frame
func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	ui = current_scene.get_node("界面")
	p = ui.player
	ui.day_night.running = false
	ui.day_night.hour = 10.5
	ui.day_night.date = DayNight.day_of(2026,9,14)
	ui.day_night.climate = Vector4.ZERO
	ui.travel.arrange(true)
	p.life.data.enabled = false
	ui.hide()
	p.cam.fov = 95.0
	for factory in ["水岸乳品厂","枕钢机械厂","丁香电子厂"]:
		unit = ui.travel.city.units.filter(func(u): return u.name==factory)[0]
		p.global_position = unit.to_global(Vector3(-2,Hall.F,-23.3))
		await frames(45)
		unit.finish_now()
		await frames(12)
		var eye := Vector3(-10.1,1.92,-29.40)
		for i in 45:
			p.velocity = Vector3.ZERO
			p.global_position = unit.to_global(eye)-Vector3.UP*p._cam_y
			var d: Vector3 = (unit.to_global(Vector3(-10.1,1.34,-27.0))-p.eye()).normalized()
			p.look_to(atan2(-d.x,-d.z),asin(d.y))
			await RenderingServer.frame_post_draw
		var path: String = "C:/枕星河-Dot-C订单实拍/"+OS.get_cmdline_user_args()[0]+"/"+unit.info.id+".png"
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		root.get_texture().get_image().save_png(path)
		print("实拍 ",path)
	quit(0)
