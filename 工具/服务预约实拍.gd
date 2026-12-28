extends SceneTree
## J1/J2/K1/K3/K2/N2 同一主场景、天气、时刻、固定相机取实景。
## DREAM_TEST=1 XDG_DATA_HOME="$PWD/.godot/test/预约实拍" godot --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/服务预约实拍.gd -- 改前/改后
## 云端 headless 不伪造截图；在有渲染窗口的环境运行改前/改后各一遍。
var p: Player
var ui
var tag := "改后"
const OUT := "res://.godot/服务预约实拍/"
func _initialize():
	if not OS.has_environment("DREAM_TEST") or DisplayServer.get_name()=="headless": quit(2); return
	run.call_deferred()
func pose(u: Node3D,eye:Vector3,look:Vector3):
	p.global_position=u.to_global(eye)-Vector3.UP*p._cam_y
	p.velocity=Vector3.ZERO
	var dir: Vector3=(u.to_global(look)-p.eye()).normalized()
	p.look_to(atan2(-dir.x,-dir.z),asin(dir.y))
func shot(u: Node3D,name_:String,eye:Vector3,look:Vector3,frames_:int):
	for i in frames_:
		pose(u,eye,look)
		await physics_frame
	for i in 8:
		pose(u,eye,look)
		await RenderingServer.frame_post_draw
	var path:=OUT+name_+"-"+tag+".png"
	print(path," ",root.get_texture().get_image().save_png(path))
func run():
	tag="改前" if "改前" in OS.get_cmdline_user_args() else "改后"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	ui=current_scene.get_node("界面")
	p=ui.player
	ui.travel.arrange(true)
	ui.day_night.running=false
	ui.day_night.date=DayNight.day_of(2026,10,14)
	ui.day_night.hour=11
	ui.day_night.preview=2
	ui.day_night.weather_mode=2
	p.life.data.erase("trade")
	p.life.data.enabled=false
	p.cam.fov=78
	ui.hide()
	var units=ui.travel.city.units
	var bank=units.filter(func(u):return u.name=="星华里银行柜台")[0]
	await shot(bank,"J1营业厅",Vector3(2.8,2.15,4.3),Vector3(.05,1.1,.3),300)
	for u in units.filter(func(v):return v.trade=="商务外勤" and v.kind<=2):
		await shot(u,["J2同事处理车主报案","K1租客带看","K3售楼来访"][u.kind],Vector3(3.8,2.15,5.0),Vector3(0,1.0,7.1),300)
	for u in units.filter(func(v):return v.trade in ["园林环境","房地产"]):
		var at:Vector3=u.sites[0].position
		await shot(u,"N2园林巡养" if u.trade=="园林环境" else "K2物业报修",at+Vector3(2.5,2.15,3),at+Vector3(0,.8,0),450)
	quit()
