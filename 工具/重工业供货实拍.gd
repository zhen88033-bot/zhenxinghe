extends SceneTree
## 实际主场景固定机位：DREAM_TEST=1，--windowed --resolution 1280x720，参数 before 或 after。
const OUT := "C:/枕星河-Dot-Supply-E-实拍/"
var p: Player
var ui
func _initialize(): run.call_deferred()
func pose(u: Node3D, eye: Vector3, look: Vector3):
	p.global_position = u.to_global(eye)-Vector3.UP*p._cam_y
	p.velocity = Vector3.ZERO
	var d: Vector3 = (u.to_global(look)-p.eye()).normalized()
	p.look_to(atan2(-d.x,-d.z),asin(d.y))
func shot(u: Node3D, title: String, eye: Vector3, look: Vector3):
	for i in 80:
		pose(u,eye,look)
		await physics_frame
	for i in 8:
		pose(u,eye,look)
		await RenderingServer.frame_post_draw
	var path := OUT+title+".png"
	var err := root.get_texture().get_image().save_png(path)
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
	ui.day_night.climate = Vector4.ZERO
	p.life.data.enabled = false
	p.life.data.cash = 400
	p.life.data.erase("trade")
	p.cam.fov = 78
	ui.hide()
	var before := "before" in OS.get_cmdline_user_args()
	var side := "改前" if before else "改后"
	var g = travel.city.gravel
	var heat = travel.city.get_node("枕钢热电厂")
	var site = travel.city.get_node("春晖新居工地")
	var fit = travel.city.get_node("春晖装修队")
	pose(g,Vector3(-13,2.3,-5.2),Vector3(-17,1.3,-2.2))
	for i in 100: await physics_frame
	await shot(g,"C5石料仓-"+side,Vector3(-13,2.3,-5.2),Vector3(-17,1.3,-2.2))
	await shot(heat,"D1煤量板-"+side,Vector3(18.6,1.92,36.3),Vector3(18.6,1.35,34.27))
	if not before:
		await shot(site,"E1实体砌块收货区",Vector3(-16.6,2.25,-1.7),Vector3(-19,.95,-5.5))
		await shot(fit,"E3实体家具收货架",Vector3(26.5,2.15,-9.1),Vector3(24,.95,-13))
		fit.post.row(true).count = 4
		fit.purchase(1)
		fit.quote()
		for j in 4:
			fit.dispatch()
			if fit.post.piece:
				var task = fit.post.piece
				for k in task.steps.size(): task.advance()
		if fit.post.row().get("furniture_installed",false):
			await shot(fit,"E3完成实际家具安装",Vector3(26.5,1.9,-20.2),Vector3(23.2,.9,-21.2))
	quit(0)