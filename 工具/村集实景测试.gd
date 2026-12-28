extends "res://工具/村集测试.gd"
## DREAM_TEST=1 godot --headless --fixed-fps 60 --script res://工具/村集实景测试.gd
## 实拍：DREAM_TEST=1 godot --windowed --resolution 1280x720 --script res://工具/村集实景测试.gd -- 实拍 /目录
var ui
func frames(count:int)->void:
	for i in count:await physics_frame
func photo(market,label:String)->void:
	if DisplayServer.get_name()=="headless" or "实拍" not in OS.get_cmdline_user_args():return
	var args:=OS.get_cmdline_user_args()
	var folder:=args[args.find("实拍")+1]
	DirAccess.make_dir_recursive_absolute(folder)
	root.set_flag(Window.FLAG_NO_FOCUS,true)
	p.global_position=market.to_global(Vector3(0,.12,7.5))
	p.velocity=Vector3.ZERO
	await frames(10)
	var v:Vector3=(market.to_global(Vector3(0,1.2,0))-p.eye()).normalized()
	p.look_to(atan2(-v.x,-v.z),asin(v.y))
	await frames(8)
	for i in 3:await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(label+".png"))
func run()->void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	ui=current_scene.get_node("界面")
	p=ui.player
	ui.day_night.running=false
	monday=ui.day_night.date
	while Market.weekday(monday)!=1:monday+=1
	ui.day_night.date=monday
	ui.day_night.preview=2
	ui.day_night.hour=9
	ui.day_night._forecast()
	if ui.travel.in_city:ui.travel.arrange(false)
	var farm=current_scene.get_node("农场")
	var market=farm.get_node("星兜沟周一集")
	p.life.data.enabled=true
	p.life.data.cash=100
	p.life.data.pantry={}
	p.global_position=market.to_global(Vector3(0,.2,4))
	p.velocity=Vector3.ZERO
	await frames(40)
	market.refresh()
	check(market.active and market.is_inside_tree(),"原村庄农场周一集实体可达")
	check(absf(p.global_position.y-market.global_position.y)<1.0,"地面高度可走")
	farm.new_basket()
	check(farm.hand.has("q"),"原农场空筐实际可抱")
	for i in 3:check(farm.stow("番茄",farm.to_local(p.global_position)),"原农场采收份入筐")
	var q:Dictionary=farm.hand.q
	var before:int=p.life.data.cash
	await photo(market,"周一集-抱菜赶集")
	check(await hit(market.scale_spot),"真实场景称台准星")
	check(await hit(market.confirm),"真实场景确认台准星")
	check(q.n==2 and p.life.data.cash==before+Market.offer("番茄"),"原筐扣份和现金成立")
	farm.put_down()
	await frames(4)
	await photo(market,"周一集-真货上架")
	check(await hit(market.spots[3]),"真实场景选购番茄")
	check(await hit(market.confirm),"真实场景确认付款")
	check(p.life.data.pantry.get("番茄",{}).get("liang",0)==16 and p.life.data.cash==before-1,"真实家庭菜篮与现金一致")
	check(Market.valid(farm.book()["村集"]) and FarmBook.valid(farm.book()),"实际农场存档校验")
	ui.day_night.preview=3;ui.day_night._forecast()
	market.refresh()
	check(not market.active and market.confirm.collision_layer==0,"实景雷雨收摊")
	print("村集实际主场景 ",n," 项，失败 ",fails)
	quit(1 if fails else 0)
