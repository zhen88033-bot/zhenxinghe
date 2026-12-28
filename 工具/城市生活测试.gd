extends SceneTree
const Saves := preload("res://脚本/存档.gd")
var ui
var phone
var world: Travel
var p: Player
var fails := 0

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(value: bool, label: String) -> void:
	if not value:
		push_error(label)
		fails += 1

func tap(code: String) -> void:
	if not phone.codes.has(code) or not phone.can(code):
		check(false,"不可点击 "+code+" "+str(phone.codes))
		return
	phone.tap(code)

func app(title: String) -> void:
	if not phone.visible: phone.open()
	phone.main_page()
	check(phone.can_open(title),"能打开"+title)
	phone.tap("页"+title)

func arrive(title: String) -> void:
	var pt: Vector2 = phone.city.point(title)-ui.atlas._city
	p.global_position = world.city.to_global(Vector3(pt.x,.1,pt.y))
	if phone.visible: phone.refresh()

func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		quit(2)
		return
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	ui = current_scene.get_node("界面")
	world = ui.travel
	p = ui.player
	phone = ui.phone
	ui.day_night.running = false
	for i in 48: await physics_frame
	var key := InputEventKey.new()
	key.physical_keycode = KEY_Y
	key.pressed = true
	ui._input(key)
	check(phone.visible and not paused,"手机入口，世界不停")
	await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/手机.png")
		app("相机")
		phone.tap("快门")
		for i in 20: await process_frame
		check(FileAccess.file_exists("user://最近.jpg"),"拍照写入")
		app("相册")
		phone.tap("图0")
		check(phone.big!=null,"相册")
	var a: Dictionary = phone.a
	app("住房与车辆")
	tap("租")
	check(a.lease==0 and phone.d.cash==60,"余额不足")
	phone.close()
	world.arrange(true)
	arrive("星华广场")
	app("求职")
	var listed: Array = phone.codes.keys()
	check(["星华广场便民店","万民会堂剧场","望山路环卫班"].all(func(n): return listed.has("去"+n)) and not listed.any(func(n): return n.begins_with("聘") or n in ["上班","工资"]),"求职只指路，不打卡")
	phone.d.cash += 135   # 上班挣钱在 便民店测试、剧场测试 里测
	# 相识后真实见面五天，而不是用手机刷好感。
	p.global_position=phone.city.friends[0].global_position+Vector3(0,.1,-1)
	for i in 5:
		ui.day_night.date+=1
		phone.city.friend_meet(0)
	check(a.contacts[0]==5,"实际反复相处建立好感")
	app("朋友")
	tap("友0")
	ui.day_night.hour = 18
	tap("约望山路")
	var meet = phone.city.meetups
	var dining_cash: int=phone.d.cash
	check(a.guest==0 and phone.d.cash==dining_cash,"电话约饭只确认")
	phone.close()
	p.global_position=meet.entry()+Vector3(0,.1,-1.5)
	for i in 15:await physics_frame
	phone.city.friend_meet(0)
	for i in 240:await physics_frame
	p.global_position=meet.order_spot.global_position+Vector3(-1,-.45,0)
	meet.order_spot.use()
	check(phone.d.cash==dining_cash-28 and meet.state().stage==2,"实体餐费只收一次")
	for i in 300:await physics_frame
	p.global_position=meet.eat_spot.global_position+Vector3(-1.3,-.81,0)
	for i in 3:meet.eat_spot.use()
	check(a.contacts[0]==15 and a.guest==-1,"实际约饭")
	ui.day_night.date+=1
	ui.day_night.hour=10
	app("朋友")
	tap("友0")
	tap("约河畔营地")
	phone.close()
	p.global_position=meet.entry()+Vector3(0,.1,-1.5)
	for i in 15:await physics_frame
	phone.city.friend_meet(0)
	var friend: Node3D = phone.city.friends[0]
	var before := friend.global_position.distance_to(meet.trail_spot.global_position)
	for i in 60: await physics_frame
	check(friend.global_position.distance_to(meet.trail_spot.global_position)<before,"朋友同行")
	for i in 300:await physics_frame
	p.global_position=meet.trail_spot.global_position+Vector3(-1,-.82,0)
	meet.trail_spot.use()
	for i in 300:await physics_frame
	p.global_position=meet.rest_spot.global_position+Vector3(-1.3,-.81,0)
	meet.rest_spot.use()
	check(a.contacts[0]==25,"实际郊游")
	ui.day_night.hour = 20
	if phone.visible: phone.close()
	var acts = ui.daily.actions
	var show = ui.daily.showtime
	var cash: int = phone.d.cash
	arrive("望山路")
	for i in 6: await physics_frame
	check(acts.stall_spots[0].collision_layer == 1,"夜市摊开张")
	acts.use(acts.stall_spots[0])
	check(show.action == "吃饭","夜市烤串动作")
	show.finish()
	check(phone.d.cash == cash-15,"夜市烤串")
	arrive("河畔营地")
	for i in 6: await physics_frame
	acts.use(acts.fishing_spot)
	check(show.action == "钓鱼","河边抛竿")
	show.seconds = show.bite
	show.reel()
	show.finish()
	check(a.fish==1,"钓到鱼")
	arrive("望山路")
	for i in 6: await physics_frame
	acts.use(acts.stall_spots[1])
	check(a.fish==0 and phone.d.cash == cash-15+25,"夜市卖鱼")
	arrive("河畔营地")
	app("休闲")
	tap("营")
	check(phone.city.tent.visible,"营地")
	phone.d.needs.fill(100.0)
	arrive("星河大学北门")
	app("学业")
	tap("入学")
	for i in 3: tap("上课")
	tap("考望山路")
	check(a.exam==0,"错题")
	tap("考星华广场")
	tap("毕业")
	check(a.exam==2,"毕业")
	app("住房与车辆")
	tap("租")
	tap("回家")
	for i in 150: await physics_frame
	check(world.house.at_home(p.global_position),"直达城市的家")
	p.global_position = world.house.get_node("家").to_global(Vector3(4.0,.1,2.8))
	for i in 5: await physics_frame
	app("装修")
	tap("购矮凳")
	tap("色")
	check(phone.city.decor.get_child_count()==1 and a.items[0][2]==0 and a.items[0][3]==1,"购家具真实可放地面与改色")
	var old_item: Array = a.items[0].duplicate(true)
	phone.execute("转")
	check(a.items[0]==old_item,"手机不得绕过实体摆放")
	phone.close()
	a.lease = .01
	ui.day_night.advance_time(.02)
	await process_frame
	check(not phone.city.leased and phone.city.decor.get_child_count()==0,"到期寄存")
	phone.d.cash = 3000
	await process_frame
	app("住房与车辆")
	tap("租")
	check(phone.city.leased and phone.city.decor.get_child_count()==1,"续租")
	tap("买")
	tap("车")
	check(phone.city.cars["私家车"].visible and a.owned and phone.city.decor.get_child_count()==1,"买房买车")
	phone.close()
	check(Saves.save_game(current_scene,ui.dream,world),"保存")
	var saved: Dictionary = a.duplicate(true)
	p.life.restore({})
	ui._load_game()
	check(phone.a==saved,"读档")
	a = phone.a
	world._rebase(Vector3.ZERO)
	arrive("星华广场")
	for i in 3: await physics_frame
	for car in phone.city.cars.values():
		var start: Transform3D = car.transform
		for i in 45: car.drive(1,0,false,1.0/60)
		check(car.position.distance_to(start.origin)>.45,"车位可驶出"+car.model)
		car.park(start)
	for kind in ["出租","公交"]:
		var car: DriveVehicle = phone.city.cars[kind]
		car.mount(p,false)
		app("出车")
		tap("接"+kind)
		for station in phone.Profile.RIDES[kind]:
			var pt: Vector2 = phone.city.point(station)-ui.atlas._city
			car.position = Vector3(pt.x,.1,pt.y)
			arrive(station)
			app("出车")
			tap("停靠")
		phone.close()
		car.release()
	check(a.fares==2 and a.route=="","出租和公交")
	var calendar:=preload("res://脚本/社区节日历.gd")
	ui.day_night.date=calendar.day_of(2027,calendar.SPRING[2027-1901])
	app("过年")
	var meal_cash:int=p.life.data.cash
	tap("年货")
	check(a.spring_home.stage==1 and p.life.data.cash==meal_cash-50,"真实春节年货预付一次")
	app("过年")
	tap("返乡")
	check(world.in_city,"只导航实际返乡车站，不手机传送")
	phone.close()
	# 测试夹具直接摆回对应村庄；正常玩家经实际交通前往。
	world.arrange(false)
	var feast:Node3D=phone.city.spring_home
	feast.refresh()
	p.global_position=feast.global_position+Vector3(0,.1,1.15)
	for i in 8:await physics_frame
	p.target=feast.box_spot;feast.box_spot.use()
	for i in 3:
		p.target=feast.food_spot;feast.food_spot.use()
	check(a.festival==2 and a.spring_home.bites==3 and not world.in_city and p.life.data.cash==meal_cash-50,"实际东院春节餐，不刷红包")
	var legacy: Dictionary = p.life.data.duplicate(true)
	legacy.erase("city")
	p.life.restore({"life":legacy})
	check(p.life.valid(p.life.data) and not phone.a.has("work"),"旧档迁移")
	legacy.city = phone.Profile.START.merged({"work":"剧场助理","wages":330,"shifts":2})
	p.life.restore({"life":legacy})
	var moved: Dictionary = p.life.data.trade.work["万民会堂剧场"]
	check(p.life.valid(p.life.data) and moved.on and moved.owed==330 and moved.count==6 and not phone.a.has("wages"),"手机打卡的旧工作搬到剧场，欠的工钱还在")
	phone.a.items.append(["茶几",Vector3.INF,0,0])
	check(not p.life.valid(p.life.data),"异常家具坐标")
	print("城市生活失败数 ",fails)
	quit(int(fails>0))
