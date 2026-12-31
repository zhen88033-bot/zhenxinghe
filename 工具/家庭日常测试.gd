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
	if "院落实景" in OS.get_cmdline_user_args() or "公寓实景" in OS.get_cmdline_user_args():
		await yard_fixture("公寓实景" in OS.get_cmdline_user_args())
		quit(1 if failures else 0)
		return
	var b:=Body.new()
	check(Body.valid(b.data) and not Book.withdraw(b,"家"),"旧档无家庭字段，缺菜不能开饭")
	b.data.pantry={"鸡蛋":{"liang":0,"fresh":.8},"番茄":{"liang":5,"fresh":.9}}
	check(not Book.withdraw(b,"家") and b.data.pantry.番茄.liang==5,"零份原料不扣其余原料")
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
	b.data.pantry={"鸡蛋":{"liang":5,"fresh":.8},"番茄":{"liang":5,"fresh":.9},"菠菜":{"liang":5,"fresh":.95}}
	check(Book.withdraw(b,"家","菠菜") and Book.row(b,"家").dish=="菠菜炒鸡蛋" and b.data.pantry.has("番茄"),"指定食材选择配方")
	check(Book.prepare(b,"家") and Book.cook(b,"家") and not Book.cook(b,"家"),"不能重复出锅")
	b.data.needs[1]=10.0
	check(Book.eat(b,"家",1) and Body.valid(b.data),"吃一口可存档")
	var broken:Dictionary=b.data.duplicate(true)
	broken.home_daily["家"].eaten=Book.BITES
	check(not Body.valid(broken),"拒绝已吃完的整盘坏档")
	b.restore({"life":b.data})
	check(Book.eat(b,"家") and is_equal_approx(b.data.needs[1],75.0) and not Book.eat(b,"家"),"读档续吃总量不变")
	if "轻量" in OS.get_cmdline_user_args():
		await fixture()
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

func fixture()->void:
	var host:=Node3D.new()
	root.add_child(host)
	var p:Player=preload("res://场景/玩家.tscn").instantiate()
	host.add_child(p)
	p.set_physics_process(false)
	var h=preload("res://脚本/家庭日常.gd").new()
	host.add_child(h)
	h.set_physics_process(false)
	h.p=p
	h.body=p.life
	h.world=Travel.new()
	h.world.day_night=DayNight.new()
	h.carry.player=p
	h.add_child(h.carry)
	h.carry.build()
	h.add_home("夹具",host,{"领菜":Vector3(1,.8,0),"备菜":Vector3(3,.8,0),"灶":Vector3(5,.8,0),"餐":Vector3(7,.8,0),"扫帚":Vector3(9,.2,0),"污":Vector3(11,.02,0),"洗":Vector3(13,.8,0)})
	p.life.data.pantry={"鸡蛋":{"liang":10,"fresh":.8}}
	p.life.data.needs[1]=20.0
	p.life.data.needs[4]=10.0
	h.refresh("夹具")
	var home:Dictionary=h.homes["夹具"]
	for t in ["领菜","备菜","灶","餐","扫帚","污","洗"]:
		var s:StaticBody3D=home.spots[t]
		await face(p,s,Vector3(s.global_position.x,0,1.1))
		check(p.target==s,"轻量真实准星 "+t)
		if p.target!=s:continue
		s.use()
		check(not p.locked,"不锁玩家 "+t)
		if t=="领菜":check(h.held==home.models[t] and p.spare==h.carry,"真正拿起原实体")
		elif t=="备菜":
			p.position+=Vector3(.9,0,0)
			h.tick_active(.1)
			check(Book.row(p.life,"夹具").stage==1,"打断备菜不结算")
			await face(p,s,Vector3(s.global_position.x,0,1.1))
			s.use()
		for i in 45:h.tick_active(.1)
	check(Book.row(p.life,"夹具").stage==0 and p.life.data.needs[1]>20,"实物链完成取食")
	check(Book.row(p.life,"夹具").dirt==2,"手拿扫帚清除一个污迹")
	check(p.life.data.needs[4]>=75,"近身洗漱恢复卫生")
	h.drop()
	h.world.day_night.free()
	h.world.free()
	host.queue_free()
	await frames(2)

func yard_fixture(apartment:=false)->void:
	var host:=Node3D.new()
	root.add_child(host)
	var building:Node3D=load("res://场景/城市的家.tscn" if apartment else "res://场景/东院.tscn").instantiate()
	host.add_child(building)
	var yard:Node3D=building.get_node("家") if apartment else building
	var p:Player=preload("res://场景/玩家.tscn").instantiate()
	host.add_child(p)
	p.set_physics_process(false)
	var h=preload("res://脚本/家庭日常.gd").new()
	host.add_child(h)
	h.set_physics_process(false)
	h.p=p
	h.body=p.life
	h.world=Travel.new()
	h.world.day_night=DayNight.new()
	h.carry.player=p
	h.add_child(h.carry)
	h.carry.build()
	h.add_home("老家",yard,h.APARTMENT_POINTS if apartment else h.VILLAGE_POINTS)
	p.life.data.pantry={"鸡蛋":{"liang":10,"fresh":.8}}
	p.life.data.needs[1]=20.0
	h.refresh("老家")
	var home:Dictionary=h.homes["老家"]
	for t in ["领菜","备菜","灶","餐","洗","床","扫帚","污"]:
		var s:StaticBody3D=home.spots[t]
		var at:Vector3=({"领菜":Vector3(10.55,.02,1.05),"备菜":Vector3(10.95,.02,1.02),"灶":Vector3(10.45,.02,1.4),"餐":Vector3(9.60,.02,1.90),"洗":Vector3(7.20,.02,1.46),"床":Vector3(2.4,.02,.65),"扫帚":Vector3(10.5,.02,1.55),"污":Vector3(9.3,.02,1.35)} if apartment else {"领菜":Vector3(6.18,.22,-12.6),"备菜":Vector3(5.56,.22,-12.6),"灶":Vector3(7.0,.22,-12.84),"餐":Vector3(7.0,.22,-9.7),"洗":Vector3(6.20,.22,-11.1),"床":Vector3(3.4,.22,-9.1),"扫帚":Vector3(6.1,.22,-10.1),"污":Vector3(6.5,.22,-10.0)})[t]
		await face(p,s,yard.to_global(at))
		check(p.target==s,"原真实院落射线 "+t)
		if p.target!=s:
			print("实际遮挡 ",p.ray.get_collider())
			continue
		s.use()
		if t=="床":
			check(h.active==s and not p.locked,"实际床边启动且自由行动")
			s.use()
			check(h.active==null,"床边随时退出")
		else:
			for i in 45:h.tick_active(.1)
	check(Book.row(p.life,"老家").stage==0 and p.life.data.needs[1]>20,"原真实院落实物烹饪链")
	check(Book.row(p.life,"老家").dirt==2,"实景清扫消除一处污迹")
	h.drop()
	h.world.day_night.free()
	h.world.free()
	host.queue_free()
	await frames(2)
