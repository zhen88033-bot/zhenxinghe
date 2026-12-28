extends SceneTree
const Book:=preload("res://脚本/家庭日常账.gd")
const Body:=preload("res://脚本/生存.gd")
var failures:=0
var capture:=OS.has_environment("HOME_CAPTURE") and DisplayServer.get_name()!="headless"
func shot(label:String)->void:
	if not capture:return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://.godot/家庭日常实拍")
	root.get_texture().get_image().save_png("res://.godot/家庭日常实拍/"+label+".png")
func _initialize()->void:
	run.call_deferred()
func check(ok:bool,title:String)->void:
	print(("通过 " if ok else "失败 ")+title)
	if not ok:failures+=1
func frames(n:int)->void:
	for i in n:await physics_frame
func face(p:Player,s:StaticBody3D,at:Vector3)->void:
	p.global_position=at
	p.velocity=Vector3.ZERO
	await frames(8)
	var d:=s.global_position+Vector3.UP*.05-p.eye()
	p.look_to(atan2(-d.x,-d.z),atan2(d.y,Vector2(d.x,d.z).length()))
	await frames(3)
	p._find_target()
func run()->void:
	var b:=Body.new()
	b.data.pantry={"鸡蛋":{"liang":10,"fresh":.8}}
	check(Book.withdraw(b,"家"),"取一次食材")
	check(b.data.pantry["鸡蛋"].liang==5 and not Book.withdraw(b,"家"),"只扣一次")
	check(not Book.cook(b,"家") and not Book.eat(b,"家"),"不能跳过步骤")
	check(Book.prepare(b,"家") and Book.cook(b,"家"),"备菜烹饪")
	var snapshot:Dictionary=b.data.duplicate(true)
	check(Body.valid(snapshot),"保存成菜合法")
	b.restore({"life":snapshot})
	check(Book.row(b,"家").stage==3,"读档仍有成菜")
	var old:float=b.data.needs[1]
	check(Book.eat(b,"家") and b.data.needs[1]>old and not Book.eat(b,"家"),"取食一次恢复饱腹")
	check(Book.clean(b,"家") and Book.row(b,"家").dirt==2,"清扫减少一处")
	if "轻量" in OS.get_cmdline_user_args():
		quit(1 if failures else 0)
		return
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await frames(60)
	var ui=current_scene.get_node("界面")
	var p:Player=ui.player
	var a=ui.daily.actions.home_daily
	var home:Dictionary=a.homes["老家"]
	p.life.data.pantry={"鸡蛋":{"liang":10,"fresh":.8}}
	p.life.data.needs[1]=20.0
	await frames(40)
	var root_:Node3D=home.root
	var cases:Dictionary={"领菜":Vector3(6.18,.22,-12.6),"备菜":Vector3(5.56,.22,-12.6),"灶":Vector3(7.0,.22,-12.84),"餐":Vector3(7.0,.22,-9.7)}
	for t in cases:
		var s:StaticBody3D=home.spots[t]
		await face(p,s,root_.to_global(cases[t]))
		check(p.target==s,"真实准星 "+t)
		await shot(t+"-操作前")
		if p.target==s:
			s.use()
			check(not p.locked,"自由行动 "+t)
			if t=="备菜":
				p.global_position+=Vector3(.8,0,0)
				await frames(5)
				check(Book.row(p.life,"老家").stage==1,"走开不强行完成备菜")
				await face(p,s,root_.to_global(cases[t]))
				if p.target==s:s.use()
			await frames(240)
			await shot(t+"-操作后")
	check(Book.row(p.life,"老家").stage==0 and p.life.data.needs[1]>20.0,"真实世界完整烹饪到取食")
	print("家庭日常失败 ",failures)
	quit(1 if failures else 0)
