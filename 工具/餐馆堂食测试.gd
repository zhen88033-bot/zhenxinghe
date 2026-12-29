extends SceneTree
## DREAM_TEST=1 XDG_DATA_HOME=$PWD/.godot/test/restaurant godot --windowed --fixed-fps 60 --script res://工具/餐馆堂食测试.gd
const OUT := "res://.godot/餐旅实拍/"
var w: Travel
var p: Player
var ui
var cam := Camera3D.new()
var stream
var folk

func _initialize() -> void:
	if OS.get_environment("DREAM_TEST")!="1" or not "/.godot/test/" in OS.get_user_data_dir():quit(2);return
	RenderingServer.render_loop_enabled=false
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	run.call_deferred()

func frames(n: int) -> void:
	for i in n: await physics_frame

func run() -> void:
	seed(7)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await frames(10)
	ui = current_scene.get_node("界面")
	w = ui.travel
	p = w.player
	ui.day_night.running = false
	w.arrange(true)
	w.day_night.set_season(1)
	w.day_night.preview = 2
	w.day_night.hour = 12
	p.life.data.enabled = true
	p.can_drive = true
	stream = w.city._details.interiors
	folk = stream.folk
	p.set_physics_process(false)
	current_scene.add_child(cam)
	cam.fov = 70
	cam.far = 6000
	cam.current = true
	ui.hide()
	var found := {}
	var spots := [Vector3(1200,0,-1300)]
	for kind in ["医院","小学","商场","菜市场"]:
		var list := w.city.places.filter(func(q): return q.k==kind)
		list.sort_custom(func(a,b): return Vector2(a.x-1200,a.z+1300).length()<Vector2(b.x-1200,b.z+1300).length())
		for q in list.slice(0,3): spots.append(Vector3(q.get("gx",q.x),0,q.get("gz",q.z)))
	for at in spots:
		await process_frame
		w.city.follow(w.city.to_global(at))
		for cell in w.city._details.live.values():
			if not cell or not cell.has_meta("bays"): continue
			for b in cell.get_meta("bays"):
				if b.layout in [5,6,7,14] and not found.has(b.layout) and stream.business(b.seed_id,b.index,12): found[b.layout]=b.face
		if found.size()==4: break
	print("实景门店=",found.keys())
	check(found.has(7),"主场景营业餐馆")
	if found.has(7):await visit(found[7])
	print("堂食 ",checks," failures ",failures)
	quit(1 if failures else 0)

func visit(face:Transform3D) -> void:
	p.global_position=w.city.global_transform*face*Vector3(0,.15,1.4)
	w._surround(true)
	await frames(45)
	p.global_position=w.city.global_transform*face*Vector3(0,.15,-2.1)
	var s := {}
	for i in 160:
		await physics_frame
		for q in folk.shops.values():
			if q.b.face.origin.distance_to(face.origin)<.5 and is_instance_valid(q.get("hospitality")): s=q
		if s: break
	check(not s.is_empty(),"进店")
	if s.is_empty():return
	var u=s.hospitality
	print("实际店 ",s.b.title," 岗位 ",u.post.job)
	await frames(4)
	await exercise(s)
	await kitchen(s)

func snap(_n:Node3D,_at:Vector3,_to:Vector3,_title:String) -> void:
	pass

var checks:=0
var failures:=0

func check(ok:bool,what:String) -> void:
	checks+=1
	print(what," ",ok)
	if not ok:failures+=1

func exercise(s:Dictionary) -> void:
	var service=s.hospitality.service
	var front:=s.seat_spots[1] as StaticBody3D
	var home:Vector3=s.root.to_global(Vector3(0,.12,-1.62))
	p.third_person=false
	var f:float=(s.b.w-.08)/4.2
	p.global_position=s.root.to_global(Vector3(-.4,.12,-4.2))
	for i in [1,2,3,4,0]:
		var aim:Vector3=s.root.to_global(Vector3(-1.32*f,1.94-i*.143,-5.04))
		p.cam.look_at(aim)
		p._find_target()
		if p.target and "选" in p.target.prompt():p.target.use()
		check(service.selected==i,"准星点菜 "+str(i))
	p.global_position=home
	p.life.data.cash=0
	p.life.data.needs[1]=10.0
	check(p.test_move(p.global_transform,s.root.global_basis*Vector3(-2.0,0,0)),"桌椅阻挡")
	check(not p.test_move(p.global_transform,s.root.global_basis*Vector3(0,0,-4.65)),"前厅通往后厨")
	p.global_position=s.root.to_global(Vector3(0,.12,-3.49))
	p.cam.look_at(front.global_position+Vector3.UP*.5)
	p._find_target()
	if p.target!=front:print("射线 ",p.cam.global_position," -> ",front.global_position," 碰撞 ",p.ray.get_collider()," ",p.ray.get_collision_point()," 预期 ",front)
	check(p.target==front,"准星选座")
	if p.target!=front:return
	p.target.use()
	check(p.shop_seated,"座椅入座")
	front.use()
	check(s.orders.is_empty(),"余额不足不下单")
	p.life.data.cash=120
	p._follow(.016)
	p._find_target()
	check(p.target==front,"入座后准星对准餐桌")
	if p.target!=front:return
	p.target.use()
	check(s.orders.has(1),"桌面点单")
	var made:=false
	var carried:=false
	var stages:={}
	var order:Dictionary=s.orders[1]
	var old_stock:=0
	var old_sales:=0
	for j in 1200:
		service.tick(.065)
		folk._tick(s,.065)
		if service.ticket.has("table"):
			if not made:
				old_stock=service.ledger.stock
				old_sales=service.ledger.sales
			made=true
			stages[service.ticket.stage]=true
			if service.ticket.stage==5 and service.work_time>2 and not stages.has("photo"):
				stages.photo=true
				await snap(s.root,Vector3(-.45,1.8,-5.44),Vector3(.44,1.19,-7.35),"炒菜")
			if is_instance_valid(s.clerk.dish):carried=true
		if order.step=="吃":break
	check(made and range(7).all(func(n):return stages.has(n)),"后厨工序")
	check(carried and order.step=="吃","传菜窗交接并送到桌面")
	if order.step!="吃":
		print(service.ticket,service.guest_mode,s.clerk)
		return
	check(service.ledger.stock==old_stock-order.row[8],"按份耗料")
	check(p.life.data.cash==120-order.row[1] and service.ledger.sales==old_sales+order.row[1],"钱账一致")
	for j in 60:folk._tick(s,.06)
	front.use()
	folk._sitting(.4)
	p.velocity=Vector3.RIGHT
	folk._sitting(.1)
	check(not p.shop_seated and order.left==4 and p.life.data.needs[1]==10,"移动打断无收益")
	p.velocity=Vector3.ZERO
	front.use()
	p.third_person=true
	p._boom=1.5
	for j in 4:
		front.use()
		front.use()
		folk._sitting(.38)
		if j==0:
			var eye:Vector3=s.root.to_local(p.global_position)
			await snap(s.root,Vector3(eye.x*.39,1.42,eye.z+.83),eye+Vector3(0,1.00,.22),"夹菜")
		folk._sitting(.48)
		if j==0:
			var pos:Vector3=s.root.to_local(p.global_position)
			await snap(s.root,Vector3(pos.x*.39,1.42,pos.z+.83),pos+Vector3(0,1.00,.22),"进食")
		folk._sitting(.8)
		check(order.left==3-j and not order.dish.get_child(3-j).visible,"逐口减少 "+str(j))
	check(s.orders.is_empty() and p.life.data.needs[1]==10+order.row[2],"吃完结算")
	folk.stand()
	var stock:int=service.ledger.stock
	service.restore()
	check(not p.shop_seated and service.ledger.stock==stock and service.Book.valid(service.Book.data(p.life,false)),"离座恢复营业账")
	p.global_position=s.root.to_global(Vector3(0,.12,.95))
	check(not p.shop_seated and not folk.seat,"离店")

func kitchen(s:Dictionary) -> void:
	var u=s.hospitality
	p.third_person=false
	p.global_position=s.root.to_global(Vector3(-.53,.12,-4.24))
	u.post._try()
	await physics_frame
	var piece=u.post.piece
	check(is_instance_valid(piece),"同店试工")
	if not is_instance_valid(piece):return
	var stock:int=u.service.ledger.stock
	check(piece.rows.size()==8,"取料洗菜切配烹调上菜清理")
	for i in piece.rows.size():
		var key:String=piece.rows[i][1]
		p.global_position=s.root.to_global(u.service.work_at(key))
		p._follow(.016)
		var target=piece.target
		p.cam.look_at(target.global_position+Vector3.UP*.14)
		p._find_target()
		if p.target!=target:print("工位射线 ",p.ray.get_collider()," ",p.ray.get_collision_point()," 目标 ",target.global_position)
		check(p.target==target,"工位准星 "+key)
		if piece.rows[i][4]>0:piece.tick(5.1)
		if p.target!=target:return
		p.target.use()
		check(piece.stage==i+1,"实际操作 "+key)
		await physics_frame
	check(u.service.ledger.stock==stock-1 and u.service.ledger.player_done==1 and p.spare==null,"员工一次耗料交付")
