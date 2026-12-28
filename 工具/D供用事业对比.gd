extends SceneTree
## Actual before/after capture. DREAM_TEST=1, --windowed --resolution 1280x720.
const PARK := Transform3D(Basis(Vector3.UP,-0.53206288726748),Vector3(-2390.0087890625,0,3395.37841796875))
const VIEWS := {
	"D1-热电汽机房":[Vector3(20.8,3.3,46.55),Vector3(35,2.2,41)],
	"D1-集控室":[Vector3(16.0,1.72,38.20),Vector3(18.5,1.55,34.8)],
	"D2-风电光伏":[Vector3(4,10,-65),Vector3(36,9,-91)],
	"D3-供电所":[Vector3(-17,6.8,-26.5),Vector3(-43,2.6,-40)],
	"D4-水厂":[Vector3(69,22,-27),Vector3(38,1,-39)],
	"D5-换热站":[Vector3(-106.5,1.85,-11.8),Vector3(-105.2,1.25,-16.7)],
	"D6-燃气服务场地":[Vector3(-68,4.2,-5.2),Vector3(-81.5,1.9,-14.8)],
	"D6-家属院厨房":[Vector3(-94.8,1.65,-31.5),Vector3(-95.5,1.23,-33.4)],
	"D总览":[Vector3(-18,72,18),Vector3(0,2,-45)]
}
func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()
func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()<2: quit(2); return
	var out := args[1].path_join(args[0])
	DirAccess.make_dir_recursive_absolute(out)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui = current_scene.get_node("界面")
	var p: Player = ui.player
	var city = ui.travel.city
	ui.day_night.running = false
	ui.travel.arrange(true)
	ui.day_night.date = DayNight.day_of(2026,10,18)
	ui.day_night.hour = 10.5
	ui.day_night.climate = Vector4.ZERO
	p.life.data.enabled = false
	ui.hide()
	p.cam.fov = 80.0
	var first := true
	for title in VIEWS:
		var site: Transform3D = city.coal.transform if title.begins_with("D1") else PARK
		var v: Array = VIEWS[title]
		var eye: Vector3 = site*v[0]
		var d: Vector3 = (site*v[1]-eye).normalized()
		for i in (90 if first else 28):
			p.velocity = Vector3.ZERO
			p.global_position = city.to_global(eye)-Vector3.UP*p._cam_y
			p.look_to(atan2(-d.x,-d.z),asin(d.y))
			await physics_frame
		first = false
		for u in city.units:
			if u.name in ["城南供电所","城南自来水厂","枕钢热电厂"]: u.finish_now()
		city.works.finish_now()
		for i in 20:
			p.velocity = Vector3.ZERO
			p.global_position = city.to_global(eye)-Vector3.UP*p._cam_y
			p.look_to(atan2(-d.x,-d.z),asin(d.y))
			await RenderingServer.frame_post_draw
		var err := root.get_texture().get_image().save_png(out.path_join(title+".png"))
		if err!=OK: quit(1); return
		print("实拍 ",title)
	quit(0)
