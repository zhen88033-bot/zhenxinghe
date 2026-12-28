extends SceneTree
## DREAM_TEST=1 --headless --fixed-fps 60 --script res://工具/批零测试.gd
## 实拍用 --windowed --resolution 1280x720 --script res://工具/批零测试.gd -- 实拍
const Supply := preload("res://脚本/供货链账.gd")
const Book := preload("res://脚本/行业账.gd")
var ui
var p: Player
var fails := 0
var total := 0
var photos := false

func _initialize():
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func frames(n: int):
	for i in n: await physics_frame

func check(ok: bool,label: String):
	total += 1
	if not ok:
		fails += 1
		print("失败 ",label)

func aim(at: Vector3):
	var v := (at-p.eye()).normalized()
	p.look_to(atan2(-v.x,-v.z),asin(v.y))

func run():
	photos = "实拍" in OS.get_cmdline_user_args()
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	ui = current_scene.get_node("界面")
	p = ui.player
	ui.day_night.running = false
	ui.day_night.date = DayNight.day_of(2026,10,14)
	ui.day_night.hour = 11
	ui.travel.arrange(true)
	await frames(25)
	var units = ui.travel.city.units.filter(func(u): return u.trade=="批零")
	check(units.size()==9,"九处")
	check(Book.valid({}),"老档")
	p.life.data.cash = 1200
	for u in units:
		print("F",u.id," ",u.name," ",u.position)

		ui.day_night.hour = 19 if u.id==9 else 8 if u.id==1 else 12
		p.velocity = Vector3.ZERO
		p.global_position = u.to_global(Vector3(0,0.35,4))
		await frames(35)
		if photos:
			if u.id==1: p.global_position = u.to_global(Vector3(-4,0.32,11))
			else: p.global_position = u.to_global(Vector3(0,0.32,3.7))
			await frames(12)
			aim(u.to_global(Vector3(-3.5,2,0) if u.id==1 else Vector3(0,1.29,0)))
			await frames(5)
			for j in 3: await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("res://.godot/F%d.jpg"%u.id,0.95)
			continue
		if u.id==1:
			check(not u.chain_truck.player_load(),"无农场货物不可装空车")
			var tick:int=ui.day_night.date*24+8
			check(Supply.deposit(p.life,"f1","veg",4,"取消装货测试",tick) and u.chain_truck.player_load(),"真实库存预留")
			u.chain_truck.cancel_player()
			check(Supply.available(p.life,"f1","veg")==4 and Supply.available(p.life,"f2","veg")==0,"取消装车只退回源库存")
			check(Supply.consume(p.life,"f1","veg",4,"清理取消测试批次",tick),"清理预留测试物资")
		var post = u.post
		check(u._paper.visible and u.boss_in(),"招工")
		post.meet()
		ui.asks.key(KEY_1)
		ui.asks.key(KEY_1)
		check(post.trying,"试工")
		if not post.piece: continue
		await work(u)
		check(post.row().on,"录用")
		post.locker()
		check(post.duty,"上岗")
		for n in u.Order.ORDERS[u.id].size():
			post._start(u.order(n))
			if u.id==1 and n==1: check(Supply.deposit(p.life,"f1","veg",24,"测试真实农场到货",ui.day_night.date*24+8),"真实菜源")
			await work(u)
			if post.piece and post.piece.loaded:
				u.deliver()
				check(post.piece!=null,"不许原地卸货")
				u.trike.mount(p,false)
				await frames(3)
				check(post.piece.driven,"上车接货")
				u.trike.release()
				u.trike.position = u.destination+Vector3(0,0.1,4)
				p.global_position = u.trike.global_position+Vector3.UP
				await frames(50)
				u.deliver()
				check(post.piece==null and Supply.totals(p.life,"f2","veg").accepted==24 and p.life.data.trade.get("produce",0)==0,"实际卸到东篱且不重复旧账")
				print("收货点 ",u.destination," 库存 ",Supply.available(p.life,"f2","veg"))
				p.global_position = u.to_global(Vector3(0,0.35,3))
				await frames(32)
				check(u.trike.position.distance_to(u.trike.initial_transform.origin)<1,"空车回场")
		post.leave()
		var cash: int = p.life.data.cash
		post.meet()
		check(p.life.data.cash>cash and post.row().owed==0,"领钱")
		post.locker()
		post._start(u.order(0))
		post.reset()
		check(not post.piece and not post.duty and not u.carry.held,"读档清理")
		if u.id in [2,4,9]:
			u._buy(0)
			u._manage(0)
			u._manage(1)
			u._account(0)
			await work(u)
			check(u._shop.stock==5 and u._shop.balance==10,"自营销售")
			u._sign_use()
			u.Ledger.advance(u._shop,post.today()+1)
			check(u._shop.stock==1 and u._shop.balance==34,"代卖扣租")
			u._restore()
			check(u.owned() and Book.valid(p.life.data.trade),"经营存档")
		print("完成 ",u.name," 失败累计 ",fails)
	print("批零测试结束 ",total," assertions, failures ",fails)
	await after_retail()
	quit(1 if fails else 0)

## 可在同一主场景完成附加回归，避免重复加载整座城市。
func after_retail() -> void: pass

func work(u):
	var a = u.post.piece
	if not a:
		check(false,"没有派活")
		return
	for j in 3:
		if a.choice:
			a.use((a.variant+1)%3)
			check(a.choice>0,"错单拦截")
			a.use(a.variant)
		var spot = a.handle()
		p.global_position = spot.global_position+u.global_basis.z*1.55
		p.global_position.y = u.global_position.y+0.25
		p.velocity = Vector3.ZERO
		await frames(5)
		aim(spot.get_child(0).global_position)
		await frames(3)
		check(p.target==spot,"%s %s %d 准星 %s"%[u.name,a.title,j,p.target])
		if u.wet(): u.shelter.show()
		p.touch_keys[KEY_E] = 1.0
		spot.use()
		a.tick(2.0)
		p.touch_keys.erase(KEY_E)
		if u.post.piece==a and a.index==j and not a.loaded:
			check(false,"操作未生效 "+a.title+str(j))
			return
