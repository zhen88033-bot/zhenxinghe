extends "res://工具/司机经营实拍.gd"
## Copy this harness to the 9aede26 before worktree and use the same actual viewpoint.
## DREAM_TEST=1 ... --windowed --resolution 1280x720 --script res://工具/乳品承运对比截图.gd -- 前|后 <absolute-folder>
## The headless 拼图 option combines ONLY existing actual screenshots.
func run()->void:
	if not OS.has_environment("DREAM_TEST"):quit(2);return
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2:quit(2);return
	var folder:String=args[1]
	if args[0]=="拼图":
		var a:=Image.load_from_file(folder.path_join("前.jpg"))
		var b:=Image.load_from_file(folder.path_join("后.jpg"))
		if a==null or b==null or a.get_size()!=Vector2i(1280,720) or b.get_size()!=a.get_size():quit(2);return
		a.convert(Image.FORMAT_RGB8);b.convert(Image.FORMAT_RGB8)
		var image:=Image.create_empty(2560,720,false,Image.FORMAT_RGB8)
		image.blit_rect(a,Rect2i(Vector2i.ZERO,a.get_size()),Vector2i.ZERO)
		image.blit_rect(b,Rect2i(Vector2i.ZERO,b.get_size()),Vector2i(1280,0))
		quit(0 if image.save_png(folder.path_join("乳品真实承运对比.png"))==OK else 1);return
	if DisplayServer.get_name()=="headless" or not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):quit(2);return
	if args[0] not in ["前","后"]:quit(2);return
	DirAccess.make_dir_recursive_absolute(folder)
	out=folder+"/"
	change_scene_to_file("res://场景/主场景.tscn");await scene_changed;await frames(10)
	hud=current_scene.get_node("界面");w=hud.travel;p=w.player
	var f=hud.freight;f.auto=false;f.supply.auto=false
	w.arrange(true);w.day_night.running=false;w.day_night.hour=11.0;w.day_night.date=10
	w.day_night.set_season(1);w.day_night.climate=Vector4.ZERO
	p.can_drive=true;p.life.data.enabled=true;p.life.data.cash=10000
	camera=Camera3D.new();camera.far=5000;camera.fov=67;current_scene.add_child(camera)
	var m=f.driver_business
	p.global_position=m.desk.to_global(Vector3(0,.15,2));m.confirm()
	for i in 3:
		P.mark(p.life,"司机","装车",11+i,"milk-shot-load%d"%i)
		P.mark(p.life,"司机","真实送达",11+i,"milk-shot-deliver%d"%i)
	w.day_night.date=13;p.global_position=m.desk.to_global(Vector3(0,.15,2));m.confirm()
	# Same explicitly seeded initial inventory on both revisions, not fake commerce.
	B.deposit(p.life,"c1","milk_box",4,"截图初始成品",f.supply.now())
	var layer:=CanvasLayer.new();layer.layer=100;current_scene.add_child(layer)
	var label:=Label.new();label.add_theme_font_override("font",preload("res://资源/字体.tres"))
	label.add_theme_font_size_override("font_size",28);label.position=Vector2(24,20)
	label.text="改"+args[0]+" · 同一物流园经营台";layer.add_child(label)
	m.refresh()
	await shot(args[0],m.desk,Vector3(0,1.48,2.2),Vector3(0,1.15,.1))
	quit()
