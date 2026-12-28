extends SceneTree
## 用于有可视窗口的本机，真实主场景，不生成替代渲染；DREAM_TEST=1 --windowed --resolution 1280x720。
const RU:=preload("res://脚本/文体公服补位.gd")
const SU:=preload("res://脚本/政务与监管.gd")
var ui
var p:Player
var travel:Travel
func _initialize()->void:run.call_deferred()
func frames(n:int)->void:
	for i in n:await physics_frame
func shot(u:Node3D,path:String,look:Vector3,eye:Vector3)->void:
	for i in 25:
		p.velocity=Vector3.ZERO;p.global_position=u.to_global(eye)-Vector3.UP*p._cam_y
		var d:Vector3=(u.to_global(look)-p.eye()).normalized()
		p.look_to(atan2(-d.x,-d.z),asin(d.y))
		await RenderingServer.frame_post_draw
	print(path," ",root.get_texture().get_image().save_png(path))
func run()->void:
	if DisplayServer.get_name()=="headless":quit(2);return
	var args:=OS.get_cmdline_user_args()
	if args.is_empty():quit(2);return
	var out:String=args[0];DirAccess.make_dir_recursive_absolute(out)
	change_scene_to_file("res://场景/主场景.tscn");await scene_changed;await physics_frame
	ui=current_scene.get_node("界面");p=ui.player;travel=ui.travel
	ui.day_night.running=false;ui.day_night.hour=11;ui.day_night.climate=Vector4.ZERO;travel.arrange(true)
	p.life.data.enabled=false;p.cam.fov=82
	await frames(30)
	ui.hide()
	for u in travel.city.units:
		if not (u is RU and u.id in [1,2,4,6] or u is SU and not u.inspect):continue
		p.global_position=u.to_global(Vector3(0,.5,6.2))
		await frames(50)
		var a=u.public_flow
		for i in 60*45:
			await physics_frame
			if a.hand.visible:
				await shot(u,out.path_join(String(u.name).replace("·","-")+"-实体服务.png"),a.staff.at+Vector3.UP,Vector3(0,2.0,6.0))
				break
		for i in 60*45:
			await physics_frame
			if a.handled>0:
				await shot(u,out.path_join(String(u.name).replace("·","-")+"-真实成果.png"),a.result_at+Vector3.UP*.9,Vector3(2.5,2.0,5.0))
				break
	quit(0)
