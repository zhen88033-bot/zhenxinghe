extends SceneTree
## 真实图形窗口的同机位断供/已签收入厂复产看板，不允许 headless 伪造截图。
const Supply:=preload("res://脚本/供货链账.gd")
func _initialize()->void:run.call_deferred()
func run()->void:
	if DisplayServer.get_name()=="headless" or OS.get_environment("DREAM_TEST")!="1" or not OS.get_user_data_dir().contains("/.godot/test/"):quit(2);return
	var args:=OS.get_cmdline_user_args()
	if args.is_empty():quit(2);return
	var out:String=args[0];DirAccess.make_dir_recursive_absolute(out)
	change_scene_to_file("res://场景/主场景.tscn");await scene_changed;await physics_frame
	var ui=current_scene.get_node("界面");var p:Player=ui.player;var travel:Travel=ui.travel
	ui.day_night.running=false;ui.day_night.date=DayNight.day_of(2026,10,14);ui.day_night.hour=10
	travel.arrange(true);p.life.data.enabled=false;p.life.data.erase("story");p.life.data.trade={}
	var u=travel.city.units.filter(func(x):return x.name=="水岸乳品厂")[0]
	var at:=Vector3(16.1,1.97,-22.95);var aim:=Vector3(16.1,1.70,-25.83)
	p.global_position=u.to_global(at)-Vector3.UP*p._cam_y;u.finish_now();u._load_supply();u.post.reset();u.orders.reset();u.orders.chat=999.0
	for w in u.crew.crew:w.chat=999.0
	var now:int=ui.day_night.date*24+10
	for stage in 2:
		if stage==1:Supply.deposit(p.life,"c1","milk_raw",120,"actual-screenshot-signed",now)
		u._refresh()
		var d:Vector3=(u.to_global(aim)-p.eye()).normalized();p.look_to(atan2(-d.x,-d.z),asin(d.y))
		for i in 12:
			p.global_position=u.to_global(at)-Vector3.UP*p._cam_y;p.velocity=Vector3.ZERO
			await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(["真实断供.png","签收恢复.png"][stage]))
	quit()
