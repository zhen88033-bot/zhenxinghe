extends "res://工具/店员职业实景测试.gd"
## 有显示设备的电脑使用 DREAM_TEST=1 --windowed --resolution 1280x720。
var out:String
func shot(title:String,eye:Vector3,look:Vector3)->void:
	for i in 24:
		p.velocity=Vector3.ZERO;p.global_position=u.to_global(eye)-Vector3.UP*p._cam_y
		aim(u.to_global(look));await RenderingServer.frame_post_draw
	print("实拍 ",title," ",root.get_texture().get_image().save_png(out.path_join(title+".png")))
func run()->void:
	if DisplayServer.get_name()=="headless" or OS.get_cmdline_user_args().is_empty():quit(2);return
	out=OS.get_cmdline_user_args()[0];DirAccess.make_dir_recursive_absolute(out)
	change_scene_to_file("res://场景/主场景.tscn");await scene_changed;await physics_frame
	ui=current_scene.get_node("界面");p=ui.player;ui.day_night.running=false;ui.day_night.hour=12;ui.day_night.climate=Vector4.ZERO
	ui.travel.arrange(true);p.life.data.enabled=false;p.life.data.cash=1000
	await frames(30)
	u=ui.travel.city.units.filter(func(a):return a.trade=="批零" and a.id==3)[0]
	p.global_position=u.to_global(Vector3(0,.3,2.5));await frames(30)
	u.post.reset();u.post.row(true).on=true;u.post.row(true).last=u.post.today();u.post.locker();u.post._next=0
	var b=u.business;b.day=u.post.today();b.passed=0;b.open_request()
	if not await hit(b.sign):quit(2);return
	await shot("01-实际商品篮单",Vector3(0,1.70,2.4),Vector3(0,1.20,.1))
	for i in [0,1,2,3]:
		if not await hit(b.spots[i]):quit(3);return
	await shot("02-真实配币核销",Vector3(0,1.72,2.4),Vector3(0,1.15,.1))
	var remain:int=b.change_due()
	while remain>0:
		var i:=2 if remain>=5 else 1 if remain>=2 else 0
		if not await hit(b.spots[i]):quit(3);return
		remain-=[1,2,5][i]
	if not await hit(b.spots[3]):quit(3);return
	u.post.leave();await frames(30)
	for i in 3:
		if not await hit(u.career_counter.steps[i]):quit(4);return
	await shot("03-实体盘点与流水交班册",Vector3(0,1.72,2.3),Vector3(0,1.05,.2))
	u._buy(0);u._manage(0)
	await shot("04-原产权与实际库存",Vector3(0,1.72,2.5),Vector3(0,1.20,.0))
	quit(0)
