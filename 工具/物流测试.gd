extends SceneTree
## 物流：分拣、领单开车送货、货车整趟、无人配送车、网购取件扫码拆箱、点外卖、派件、存档、未成年。手里的活都用真的按键走一遍。
##   DREAM_TEST=1 APPDATA=.godot/test/… godot --headless --fixed-fps 60 --script res://工具/物流测试.gd [-- 分拣 送货 货车 快递 外卖 派件 存档]
const Depot := preload("res://脚本/物流园.gd")
const Post := preload("res://脚本/快递站.gd")
const Book := preload("res://脚本/物流账.gd")
var failed := 0
var p: Player
var f                  # 物流.gd
var travel: Travel
var ui

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool, title: String) -> void:
	print("通过 " if ok else "没过 ",title)
	if not ok:
		failed += 1
		push_error(title)

func frames(n: int) -> void:
	for i in n: await physics_frame

func until(done: Callable, seconds: float) -> bool:
	for i in int(seconds*60):
		if done.call(): return true
		await physics_frame
	return false

func put(n: Node3D, v: Vector3) -> void:
	p.velocity = Vector3.ZERO
	p.global_position = n.to_global(v)
	await frames(8)

func press(code := KEY_E) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = code
	key.pressed = true
	root.push_input(key,true)

func aim(to: Vector3) -> void:
	var v := (to-p.eye()).normalized()
	p.look_to(atan2(-v.x,-v.z),asin(v.y))

## 身边哪样东西的提示带着这几个字，就转过去对准了按 E
func use(words: String) -> bool:
	var best = null
	for h in current_scene.find_children("*","StaticBody3D",true,false):
		if not h.has_meta("mid") or not h.has_method("can_use") or h.collision_layer!=2 or not h.can_use() or not h.prompt().contains(words): continue
		var mid: Vector3 = h.global_transform*(h.get_meta("mid") as Vector3)
		if mid.distance_to(p.eye())<3.4 and (best==null or mid.distance_to(p.eye())<best.distance_to(p.eye())): best = mid
	if best!=null:
		aim(best)
		await frames(3)
		if p.target and p.target.has_method("prompt") and p.target.prompt().contains(words):
			press()
			await frames(3)
			return true
	print("  够不着「",words,"」 准星 ",p.target," ",p.target.prompt() if p.target and p.target.has_method("prompt") else "")
	return false

func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		print("请把 APPDATA 指向 .godot/test/ 再跑")
		quit(2)
		return
	seed(7)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await frames(2)
	ui = current_scene.get_node("界面")
	travel = ui.travel
	p = travel.player
	ui.day_night.running = false
	travel.day_night.hour = 10.2
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or "无人车" in args:
		f = ui.freight
		await frames(3)
		check(not travel.in_city and not f.robot.is_visible_in_tree(),"村里看不到市区配送车")
		check(f.robot.position.is_equal_approx(f.at_(f.post,Post.ROBOT)),"配送车初始化就停在驿站")
		check(not f.robot.can_process(),"村里禁用配送车及其交互碰撞")
		var field := PhysicsShapeQueryParameters3D.new()
		field.shape = SphereShape3D.new()
		field.shape.radius = 1.2
		field.transform.origin = Vector3.UP
		field.collision_mask = 2
		var hits := p.get_world_3d().direct_space_state.intersect_shape(field,100)
		check(not hits.any(func(hit): return not hit.collider.is_visible_in_tree()),"西院田地没有隐藏的交互体")
	travel.arrange(true)
	f = ui.freight
	f.auto = false
	p.life.data.enabled = true
	p.life.data.cash = 500
	await frames(30)
	if args.is_empty() or "无人车" in args:
		await put(f.post,Post.ROBOT+Vector3(0,0.1,1.9))
		check(f.robot.is_visible_in_tree() and await use("看看它要去哪儿"),"进城后可按 E 查看驿站配送车")
	for part in [["分拣",sorting],["送货",hauling],["货车",trucking],["快递",parcels],["外卖",takeaway],["派件",errands],["存档",saves]]:
		if args.size() and not part[0] in args: continue
		print("── ",part[0])
		f.street.sync()   # 前一段会拨钟：先把店里的账补到现在，免得刚下的单被当成早到了
		await part[1].call()
	print("物流测试失败数 ",failed)
	quit(1 if failed else 0)

func sorting() -> void:
	var d = f.depot
	check(d.crew.size()==7,"园里有七个人")
	await put(d,Vector3(0,Depot.TOP+0.1,8))
	check(ui.travel.city.places.all(func(q): return not (absf((Depot.SITE.affine_inverse()*Vector3(q.x,0,q.z)).x)<30 and (Depot.SITE.affine_inverse()*Vector3(q.x,0,q.z)).z<-4 and (Depot.SITE.affine_inverse()*Vector3(q.x,0,q.z)).z>-55)),"园区地上没有小区的楼")
	# 从大门走到人员通道、进棚
	for to in [Vector2(4,-8),Vector2(14.5,-22),Vector2(14.5,-31),Vector2(14.5,-38)]: check(await walk(d,to),"走得到 %s" % to)
	await put(d,Vector3(-12,Depot.TOP+0.05,-40.6))
	check(await until(func(): return d.parcels.any(func(q): return q.state=="线上" and absf(q.x+12)<1.0),60),"皮带上有件过来")
	var cash: int = p.life.data.cash
	check(await use("拿起"),"从皮带上拿起一件")
	check(f.carry.held.get("kind","")=="分拣","抱在手里")
	var to: int = f.carry.held.get("to",0)
	await put(d,Depot.bin_at((to+1)%4)+Vector3(0,0.05,1.7))
	check(await use("笼车"),"放错的笼车")
	check(not p.has_meta("foley_carton"),"放错笼车没有落箱声")
	check(f.carry.held.get("kind","")=="分拣" and p.life.data.cash==cash,"放错了不给钱，件还在手里")
	await put(d,Depot.bin_at(to)+Vector3(0,0.05,1.7))
	check(await use("笼车"),"放进对的笼车")
	check(p.has_meta("foley_carton"),"放对笼车才有落箱声")
	check(f.carry.held.is_empty() and p.life.data.cash==cash+Depot.PAY,"放对了给钱")
	var n: int = d.bins.reduce(func(a,b): return a+b[0],0)
	await frames(60*30)
	check(d.bins.reduce(func(a,b): return a+b[0],0)!=n,"没人管的时候分拣员自己在干")
	await put(d,Vector3(-12,Depot.TOP+0.05,-40.6))
	await until(func(): return d.parcels.any(func(q): return q.state=="线上" and absf(q.x+12)<1.0),60)
	await use("拿起")
	check(not f.carry.held.is_empty(),"又拿起一件")
	await put(d,Vector3(0,0.3,60))
	check(f.carry.held.is_empty(),"带出园区就被收回")

func walk(n: Node3D, to: Vector2, seconds := 16.0) -> bool:
	for i in int(seconds*60):
		var q := n.to_local(p.global_position)
		var v := n.to_global(Vector3(to.x,q.y,to.y))-p.global_position
		if Vector2(v.x,v.z).length()<0.5:
			p.touch_keys.clear()
			return true
		p.look_to(atan2(-v.x,-v.z),0)
		p.touch_keys[KEY_W] = 1.0
		await physics_frame
	p.touch_keys.clear()
	print("  卡在 ",n.to_local(p.global_position)," 要去 ",to)
	return false

func hauling() -> void:
	var d = f.depot
	p.can_drive = true
	for id in f.STREET: for i in f.shop(id).stock: f.shop(id).stock[i] = 0
	await put(d,Vector3(21.7,Depot.TOP+0.05,-28.4))
	check(await use("送货单"),"找调度员领送货单")
	check(f.job.get("pallet",[]).size()>=2,"货码在栈板上")
	if f.job.is_empty(): return
	var ids: Array = f.job.left.keys()
	check(ids.all(func(id): return f.shop(id).get("mine",false)),"店里记着是我送")
	while f.job.pallet:
		await put(d,Depot.PALLET+Vector3(-0.1,0.05,1.7))
		var had: int = f.job.aboard.size()
		check(await use("搬起"),"搬起一箱")
		var van: Node3D = d.van.get_node("车架")
		p.global_position = van.to_global(Vector3(-4.7,0.2,0))
		await frames(8)
		check(await use("装上车"),"装上车厢")
		if f.job.aboard.size()==had: return
	check(ui.atlas.destination in ids.map(f.title),"装齐了就导航去第一家")
	d.van.mount(p,false)
	await frames(20)
	var from: Vector3 = d.van.global_position
	p.touch_keys[KEY_W] = 1.0
	await frames(60*3)
	p.touch_keys.clear()
	check(p.riding==d.van and d.van.global_position.distance_to(from)>4,"货车开得动")
	p.riding.release()
	await frames(10)
	var cash: int = p.life.data.cash
	for id in ids:
		var stock: Dictionary = f.shop(id).stock.duplicate()
		var way: Dictionary = f.shop(id).way.duplicate()
		var door: Vector3 = f.street.to_global(f.door(id))
		d.van.global_position = door+Vector3(0,40,0)   # 车停到店门外头；这里只看卸货
		d.van.set_physics_process(false)
		for k in f.PER:
			p.global_position = d.van.get_node("车架").to_global(Vector3(-4.7,0.0,0))
			p.velocity = Vector3.ZERO
			await frames(2)
			p.set_physics_process(false)
			f._van()
			p.set_physics_process(true)
			check(f.carry.held.get("id","")==id,"卸下%s的一箱" % f.title(id))
			p.global_position = door+(f.street.to_global(f.door(id)+_out(id))-door)
			p.velocity = Vector3.ZERO
			await frames(30)
			check(await use("把货交给"),"交到%s门口" % f.title(id))
		check(not f.shop(id).has("way") and way.keys().all(func(i): return f.shop(id).stock[i]==stock[i]+way[i]),"%s上架了" % f.title(id))
	d.van.set_physics_process(true)
	d.van.park(d.van.initial_transform)
	check(f.job.is_empty() and p.life.data.cash==cash+f.HAUL*ids.size(),"送完结钱 %d" % (p.life.data.cash-cash))
	# 隔天 5 点还没送的作罢
	await put(d,Vector3(21.7,Depot.TOP+0.05,-28.4))
	for id in f.STREET: for i in f.shop(id).stock: f.shop(id).stock[i] = 0
	await use("送货单")
	check(not f.job.is_empty(),"还能再领一单")
	travel.day_night.date += 1
	travel.day_night.hour = 6.0
	await frames(5)
	f.street.sync()
	await frames(5)
	f._hour(f.tick())
	check(f.job.is_empty() and f.STREET.all(func(id): return not f.shop(id).has("mine")),"放到第二天就作罢，店里照样有货")
	travel.day_night.hour = 10.2

# 店门口往外一步
func _out(id: String) -> Vector3:
	var space := p.get_world_3d().direct_space_state
	for r: float in [1.6,2.2]:
		for i in 16:
			var v := Vector3(cos(TAU*i/16),0,sin(TAU*i/16))*r
			var a: Vector3 = f.street.to_global(f.door(id)+Vector3.UP*1.0)
			var b: Vector3 = f.street.to_global(f.door(id)+v+Vector3.UP*1.0)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(a,b+(b-a).normalized()*0.5,1))
			if hit.is_empty(): return v+Vector3.UP*0.3
	return Vector3(0,0.3,1.6)

## 整趟货车。平时在路中间快进，带「整趟」参数就一米不落地开完
func trucking() -> void:
	var whole := "整趟" in OS.get_cmdline_user_args()
	travel.day_night.running = false
	for id in f.STREET+f.PLAZA:
		for i in f.shop(id).stock: f.shop(id).stock[i] = 1
		f.shop(id).erase("way")
		f.E.order_goods(p.life.data.shops,id)
	f.buy("毛绒小羊")
	p.global_position = f.depot.to_global(Vector3(6,0.4,2.6))
	await frames(30)
	check(f.depart(),"货车发得出去")
	check(not f.depot.parked.visible,"装卸口那辆开走了")
	var last := ""
	var t := 0
	var bot_seen := false
	Engine.time_scale = 1
	while f.run and t<60*900:
		if f.run.stage!=last:
			last = f.run.stage
			print("  %4d 秒 %s 车离驿站 %d 米" % [t/60,last,f.truck.ride.position.distance_to(f.at_(f.post))])
		if t%30==0 and f.truck.ride:   # 跟着车走，街上的东西才在跟前
			p.global_position = travel.city.to_global(f.truck.ride.position-travel._city_at)+f.truck.ride.basis*Vector3(4.2,0.4,0)
			p.velocity = Vector3.ZERO
		if f.bot: bot_seen = true
		if not whole and f.run and f.run.stage in ["去驿站","去店里","回园区"] and f.run.t>12:
			var r: Dictionary = f.truck._routes["去"]
			if r.goal-f.truck.at>150: f.truck.at = r.goal-120
		t += 1
		await physics_frame
	check(f.run.is_empty(),"一趟跑完 %d 秒" % (t/60))
	check(bot_seen,"无人配送车出动了")
	check(f.STREET.all(func(id): return not f.shop(id).has("way")),"便利店、药房都到货")
	check(p.life.data.logistics.parcels[0].state=="到站","快递到站")
	check(f.depot.parked.visible,"车回了装卸口")
	t = 0
	while f.bot and t<60*300:
		if t%30==0: p.global_position = travel.city.to_global(f.bot.at-travel._city_at)+Vector3(3,0.4,0)
		t += 1
		await physics_frame
	check(f.PLAZA.all(func(id): return not f.shop(id).has("way")),"超市、饭店、商场也到货（又过了 %d 秒）" % (t/60))
	check(f.bot.is_empty(),"无人车回驿站")

func parcels() -> void:
	f.book.parcels.clear()   # 前一段买的、老家寄来的先清掉
	f.refresh()
	var cash: int = p.life.data.cash
	ui.phone.open()
	await process_frame
	for app in ui.phone.GRID: check(ui.phone.can_open(app),"桌面上的「%s」能点开" % app)
	ui.phone.tap("页网购")
	check(ui.phone.page=="网购","打开网购")
	ui.phone.tap("订牛肉干")
	check(p.life.data.cash==cash-22,"付了钱")
	check(f.book.parcels.size()==1,"下了单")
	ui.phone.tap("返回")
	check(ui.phone.page=="","返回桌面")
	ui.phone.close()
	await frames(3)
	f.arrive()
	var q: Dictionary = f.book.parcels[0]
	check(ui.phone.news(1).size()==1 and q.code in ui.phone.news(1)[0].text,"手机收到取件码短信")
	var post = f.post
	await put(post,Vector3(0,Post.TOP+0.05,2.0))
	check(await walk(post,Vector2(0,-3)),"从门口走进驿站")
	var at: Vector3 = post.slots[q.code][0].position
	await put(post,Vector3(at.x,Post.TOP+0.05,-5.6))
	check(await use("你的快递"),"照取件码从架上拿")
	check(f.carry.held.get("kind","")=="快递","抱在手里")
	await put(post,Vector3(0,Post.TOP+0.05,3.4))
	check(f.carry.held.is_empty() and q.state=="到站","没扫码出门被叫住，件回架上")
	await put(post,Vector3(at.x,Post.TOP+0.05,-5.6))
	await use("你的快递")
	await put(post,Post.GATE+Vector3(-1.2,0.05,0.2))
	check(await use("扫码出库"),"扫码")
	check(await walk(post,Vector2(1.2,-1.8)) and await walk(post,Vector2(0,3.0)),"抱着走出门")
	check(f.carry.held.get("scanned",false),"出了门还在手里")
	var food: int = p.life.data.food
	p.look_to(post.global_rotation.y+PI,0.5)
	await frames(5)
	press()
	await frames(3)
	check(f.carry.held.is_empty() and p.life.data.food==food+1 and f.book.parcels.is_empty(),"按 E 拆开")
	check(p.has_meta("foley_tape"),"拆开时撕胶带")

func takeaway() -> void:
	await put(f.post,Vector3(-9,0.4,3.2))
	await frames(20)
	travel.day_night.hour = 12.2
	await frames(3)
	var cash: int = p.life.data.cash
	var food: int = p.life.data.food
	var words: String = f.order("热菜套餐")
	print("  ",words)
	check(not f.meal.is_empty() and p.life.data.cash==cash-16-Book.FEE,"点上了，扣餐费和配送费")
	if f.meal.is_empty(): return
	var body: Vector3 = p.global_position
	check(await until(func(): return f.meal.is_empty() or f.meal.stage=="送来",200),"骑手到了路边")
	check(await until(func(): return f.meal.is_empty() or f.meal.w and f.crew.far(f.meal.w.at,f.here())<2.0,60),"走到跟前")
	aim(f.crew.to_global(f.meal.w.at+Vector3.UP*1.1))
	await frames(2)
	check(p.target and p.target.prompt().contains("接过"),"对准骑手有提示")
	press()
	await frames(3)
	check(p.life.data.food==food+1,"便当进了背包")
	check(await until(func(): return f.meal.is_empty(),150),"骑手骑车走了")

func errands() -> void:
	f.book.parcels.clear()   # 有快递没取，站长只告诉你在哪，不派活
	f.refresh()
	await put(f.post,Post.KEEPER+Vector3(-0.2,0.05,3.0))
	check(await use("派件"),"跟站长领派件")
	if f.errand.is_empty(): return
	var to: String = f.errand.to
	var cash: int = p.life.data.cash
	var pay: int = f.errand.pay
	check(ui.atlas.destination==to,"导航到%s" % to)
	for t in f.ERRANDS:   # 每个门口都试一遍，够不够得着
		f.errand.to = t
		var at: Vector3 = f._errand_at(t)
		p.global_position = f.street.to_global(at+Vector3(0,0.3,0))
		p.velocity = Vector3.ZERO
		await frames(20)
		var seen := false
		for i in 12:
			p.global_position = f.street.to_global(at+Vector3(cos(TAU*i/12),0.15,sin(TAU*i/12))*1.7)
			p.velocity = Vector3.ZERO
			await frames(3)
			aim(f.street.to_global(at+Vector3.UP*0.9))
			await frames(2)
			if p.target and p.target.prompt().contains("把快递交给"):
				seen = true
				break
		check(seen,"%s门口交得了件" % t)
	if p.target:
		if not f.receiver_ready:
			press()
			await frames(3)
			check(not f.errand.is_empty() and p.life.data.cash==cash,"收件人未走到时不结算")
		check(await until(func(): return f.receiver_ready,6),"实际收件人走到签收点")
		press()
		await frames(3)
	check(f.errand.is_empty() and p.life.data.cash==cash+pay,"交了件拿到派件费")

func saves() -> void:
	f.book.parcels.clear()   # 前一段买的、老家寄来的先清掉
	f.refresh()
	f.buy("家庭药箱")
	f.arrive()
	f.book.parcels[0].state = "取走"
	f.shop("x01").stock["零食"] = 0
	f.E.order_goods(p.life.data.shops,"x01")
	var shot: Dictionary = bytes_to_var(var_to_bytes(p.life.data))
	check(Book.valid(shot.logistics),"存档合规")
	f.book.parcels.clear()
	p.life.restore({life=shot.duplicate(true)})
	await frames(5)
	check(f.book.parcels.size()==1 and f.book.parcels[0].state=="到站","读档：抱着没拆的回到架上")
	check(f.shop("x01").has("way"),"读档：在路上的货还在路上")
	# 账停在清早、钟已经过了 9 点的存档：补算时货到了，要在架上，不能没了
	var late: Dictionary = shot.duplicate(true)
	late.shops.last = travel.day_night.date*24+6
	p.life.restore({life=late})
	f.street.sync()
	check(not f.shop("x01").has("way") and f.shop("x01").stock["零食"]>0 and f.shop("x01").supply>shot.shops.stores["x01"].supply,"读档：补算过了到货的点，货在架上")
	var bad := shot.duplicate(true)
	bad.logistics.parcels[0].state = "飞了"
	check(not Book.valid(bad.logistics),"乱写的账不认")
	p.life.restore({life=shot.duplicate(true)})
	f.reset()
	p.can_drive = false
	await put(f.depot,Vector3(21.7,Depot.TOP+0.05,-28.4))
	await use("送货单")
	check(f.job.is_empty(),"没驾照领不了送货单")
	p.can_drive = true
	# 离城时到点算送到
	f.buy("洗护套装")
	travel.day_night.hour = 20.0
	await frames(5)
	check(f.book.parcels.all(func(q): return q.state!="路上"),"没人看见货车，到点也到站")
