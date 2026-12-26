extends SceneTree
## 爸妈是工厂工人的：真的坐厂车去厂里上班，跟着走、跟着坐车、在车间看、一起回家；跟丢、半路下车、自己找过去也都行。
##   DREAM_TEST=1 APPDATA=.godot/test/… godot --headless --fixed-fps 60 --script res://工具/厂车测试.gd [-- 只跑哪几段]
## 各段自己摆好开头，可以分开同时跑（APPDATA 各用各的）。
const Story := preload("res://脚本/人生档案.gd")
const Place := preload("res://脚本/落户.gd")
const ALL := ["跟去","收工","不跟","半路","找去","妈妈","小娃","别的行当","各家","上学日"]
var failed := 0
var ui
var life
var p: Player
var day
var bus
var world

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()
func check(ok: bool, title: String) -> void:
	print("通过 " if ok else "没过 ",title)
	if not ok: failed += 1
func frames(n: int) -> void: for i in n: await physics_frame
func until(ok: Callable, seconds: float) -> bool:
	for i in int(seconds*60):
		if ok.call(): return true
		await physics_frame
	return ok.call()
func tap(code: Key) -> void:
	var k := InputEventKey.new()
	k.physical_keycode = code
	k.pressed = true
	root.push_input(k,true)
	await frames(2)

func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		print("请把 APPDATA 指向 .godot/test/ 再跑")
		return quit(2)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await frames(30)
	ui = current_scene.get_node("界面")
	life = ui.life_story
	world = ui.travel
	p = ui.player
	day = ui.day_night
	bus = life.shuttle
	Engine.max_fps = 0
	if bus==null: return quit(1)   # 脚本没编过，别空转
	var only := OS.get_cmdline_user_args()
	for title in ALL:
		if only.size() and not title in only: continue
		print("── ",title)
		await call("_"+title)
		bus.cancel()
	print("没过 %d 项"%failed if failed else "全部通过")
	quit(1 if failed else 0)

## 14 岁，周六（不上学）；挑一户离厂近的人家
func settle(who := 0, age := 14.3, job := "工厂工人") -> void:
	if not life.active():
		life.start_life(77)
		await frames(20)
	var s: Dictionary = life.s
	day.date = DayNight.day_of(2026,10,17)
	day.hour = 6.6
	day.running = true
	s.family = "工薪双职工"
	s.wealth = 1
	s.fjob = job if who==0 else "公务员"
	s.mjob = job if who==1 else "会计"
	s.away = [false,false]
	s.kin_alive[0] = true
	s.kin_alive[1] = true
	s.kin = [28,27]
	s.born = day.date-int(age*365.25)
	s.last = day.date-1
	s.injury = ""
	s.pending = ""
	s.came_home = true
	var gates: Array = world.city.units.filter(func(u): return String(u.name) in bus.PLANTS).map(func(u): return Vector2(u.position.x,u.position.z))
	for i in 6000:
		s.seed = 3000+i
		var h := Place.pick(world.city,s)
		if h.is_empty(): continue
		var d: float = gates.map(func(g): return g.distance_to(Vector2(h.x,h.z))).min()
		if d>900 and d<2300:
			s.home = h
			break
	life._restored()
	await world.go(true,world.city.get_node("进城的地方"))
	p.global_position = world.birth_home.entry.global_position
	await frames(30)
	day.hour = 6.6
	if job=="工厂工人": check(await until(func(): return bus.plant!=null,5),"%s在%s上班，车程 %.1f 公里"%["爸爸妈妈".substr(who*2,2),bus.plant.name if bus.plant else "",bus._routes["去"].meters/1000 if bus._routes else 0.0])

func parent() -> Object:
	for q in life.household.people: if q.who==bus.worker: return q
	return null
func gate_at() -> Vector3: return life.household.home.outside.global_position
func to_dad() -> float: return bus._gap_to(bus.place_at)

func out() -> void:
	p.global_position = gate_at()+Vector3(0,.2,0)
	p.velocity = Vector3.ZERO
	await frames(20)
	day.hour = life.household.Plan.shift(life.s,bus.worker,day.date).x-.05   # 别拨过头，拨过头就算他早走了
	check(await until(func(): return bus.leg!="",120) and bus.leg=="去走","到点出门，走到单元门外就去坐车")

## 按着 W 跟在他后头
func follow(ok: Callable, seconds: float) -> bool:
	var stuck := 0.0
	var was := p.global_position
	for i in int(seconds*60):
		if ok.call():
			p.touch_keys.erase(KEY_W)
			return true
		if is_instance_valid(bus.dad) and not bus.aboard:
			var d: Vector3 = world.city.to_global(bus.place_at)-p.global_position
			if Vector2(d.x,d.z).length()>2.2:
				p.look_to(atan2(-d.x,-d.z),-.1)
				p.touch_keys[KEY_W] = 1.0
			else: p.touch_keys.erase(KEY_W)
			if i%60==0:
				stuck = stuck+1 if p.touch_keys.has(KEY_W) and was.distance_to(p.global_position)<.3 else 0.0
				was = p.global_position
				if stuck>4:   # 他绕开的柱子我撞上了：挪到他身后
					p.global_position = world.city.to_global(bus.place_at)+Vector3(0,.15,0)+Basis(Vector3.UP,bus._yaw)*Vector3(0,0,1.2)
					print("    绕了一下")
		await physics_frame
	p.touch_keys.erase(KEY_W)
	print("    停在 ",bus.leg," 离他 ",to_dad()," 他 ",bus.place_at," 车 ",bus.state)
	return false

func get_on() -> void:
	for i in 20:   # 半路停在车流里，旁边车道有车就等它过去
		p.global_position = world.city.to_global(bus._door_at())+Vector3(0,.1,0)
		p.velocity = Vector3.ZERO
		await frames(6)
		var v: Vector3 = (bus._spot.get_child(0).global_position-p.eye()).normalized()
		p.look_to(atan2(-v.x,-v.z),asin(v.y))
		await frames(4)
		if p.target==bus._spot: break
		await frames(20)
	check(p.target==bus._spot and p.target.prompt().begins_with("上厂车"),"对准车门：%s"%(p.target.prompt() if p.target else "空"))
	await tap(KEY_E)
	check(bus.aboard,"坐上厂车")

func _跟去() -> void:
	await settle()
	await out()
	var h: float = day.hour
	var road: Dictionary = bus._routes["去"]
	var e := -1
	for k: int in bus.flow.net.edges.size():   # 停的那条路上，这个位置准不准停车
		var a: Vector2 = bus.flow._start(k)
		var along: float = (bus._flat(bus._sample(road,road.stop))-a).dot(bus.flow._direction(k))
		if along>0 and along<bus._length(k) and (a+bus.flow._direction(k)*along+bus.flow._lane(k,false)).distance_to(bus._flat(bus._sample(road,road.stop)))<.2: 
			e = k
			check(bus.flow.cross.usable(k,along,false),"停车的地方不压斑马线、不堵路口")
			break
	check(e>=0,"找得到停在哪条路")
	check(bus.ride!=null and bus.state=="等" and is_instance_valid(bus.dad) and bus.dad.visible,"厂车停在路边，人看得见")
	check(await follow(func(): return bus.leg=="上车",200),"跟着他走到车跟前，他上了车")
	check((day.hour-h)*60<25,"跟着走时钟走得慢，过了 %d 分钟"%((day.hour-h)*60))
	check(bus.dad.get_parent()==bus.ride,"他坐在车里")
	await get_on()
	check(await until(func(): return bus.leg=="乘" and bus.ride.speed>3,20),"人齐了就开")
	var from: float = bus.at
	check(await until(func(): return bus.at-from>60,100) and p.global_position.distance_to(bus.ride.global_position)<5,"车真的在路上开，带着我走了 %d 米"%(bus.at-from))
	check(p._key(KEY_W)==0 and ui.life_story.bus==bus and bus.help().has("WASD"),"按键提示是坐车的")
	if bus._routes["去"].goal-bus.at>400:
		await tap(KEY_ENTER)
		check(await until(func(): return bus._routes["去"].goal-bus.at<200,6),"打个盹，睁眼快到了")
	bus._bold = 60   # 堵车、等灯前头看过了，进站这段不跟车
	check(await until(func(): return bus._arrived,60),"开到厂门口")
	await tap(KEY_E)
	check(not bus.aboard and not p.held,"下了车")
	check(await follow(func(): return bus.leg=="干活",200),"跟着他进大门、换工服、过风淋门，站到线上")
	var u: Node3D = bus.plant
	await frames(60)
	check(u.inside(u.to_local(p.global_position)),"我也站在车间里 %s"%u.to_local(p.global_position).round())
	check(bus.dad.visible and bus.dad.look.job==u.post.info().uniform and u.to_local(bus.dad.global_position).distance_to(u.POSTS[bus.POST][0])<.3,"他穿着%s在位子上"%bus.dad.look.job)
	check(not u.workers[bus.POST][0].visible and u.workers[1][0].visible,"原来那个位子的工友让出来了，别的照旧")
	check(not u.post.duty,"我没在上班，只是来看看")
	check(parent().act=="上班" and not parent().actor.visible,"家里没有第二个他")
	var c: Vector3 = bus.dad.global_position+Vector3.UP*1.2-p.eye()
	p.look_to(atan2(-c.x,-c.z),asin(c.normalized().y))
	await frames(4)
	if p.target==null or p.target.prompt().find("说话")<0:
		p.global_position = u.to_global(Vector3(-16.4,u.F,-28.2))
		await frames(4)
		c = bus.dad.global_position+Vector3.UP*1.0-p.eye()
		p.look_to(atan2(-c.x,-c.z),asin(c.normalized().y))
		await frames(4)
	check(p.target!=null and p.target.prompt()=="和爸爸说话","干活时能搭话：%s"%(p.target.prompt() if p.target else "空"))
	await tap(KEY_E)

## 收工，一起坐车回家，交回 家人.gd
func _收工() -> void:
	await settle()
	var u: Node3D = bus.plant
	day.hour = 14.0
	p.global_position = u.to_global(Vector3(-2,.1,-17))
	check(await until(func(): return u.ready_ and bus.leg=="干活" and is_instance_valid(bus.dad),30),"白天自己过来，他在线上")
	p.global_position = u.to_global(Vector3(-14.6,u.F+.05,-28.2))
	await frames(30)
	var t: Vector2 = life.household.Plan.shift(life.s,0,day.date)
	day.hour = t.y-.72
	check(await until(func(): return bus.leg=="出厂",3),"%.1f 点收工"%day.hour)
	check(await follow(func(): return bus.leg=="上车",220),"换回便服，出大门，走到厂车跟前")
	check(bus.dad.look.job=="工厂工人" and bus.trip=="回","穿的是自己的衣服，车往家开")
	check(u.kin==-1 and u.ready_ and u.workers[bus.POST][0].visible,"位子还给工友")
	await get_on()
	await until(func(): return bus.leg=="乘" and bus.ride.speed>3,20)
	if bus._routes["回"].goal-bus.at>400:
		await tap(KEY_ENTER)
		await until(func(): return bus._routes["回"].goal-bus.at<200,6)
	bus._bold = 60   # 堵车、等灯前头看过了，进站这段不跟车
	check(await until(func(): return bus._arrived,60),"开到家附近")
	await tap(KEY_E)
	check(await follow(func(): return bus.leg=="",260),"跟着他走到单元门口")
	var q = parent()
	check(await until(func(): return q.actor.visible and q.steps.size()>0,3),"接着自己开门上楼")
	check(q.actor.find_children("*","GeometryInstance3D",true,false).all(func(n): return n.transparency<.05),"没有忽隐忽现")
	check(await until(func(): return not q.out and q.steps.is_empty(),120),"进了家，去忙：%s"%q.act)
	check(await until(func(): return bus.leg=="" and bus.dad==null,2),"厂里没有他了")

## 不跟：他自己坐车走，车开远；走开去别处，时间到了他照样到家
func _不跟() -> void:
	await settle()
	await out()
	check(await until(func(): return bus.leg=="上车",240),"没人跟，他自己走到车上")
	p.global_position = world.city.to_global(bus._door_at())+bus.ride.global_basis.x*6
	check(await until(func(): return bus.leg=="自己走",60),"等了一阵，车开了")
	var from: Vector3 = bus.ride.position
	check(await until(func(): return bus.ride==null or bus.ride.position.distance_to(from)>20,100),"真的开走了")   # 前头可能正好红灯
	bus._bold = 90
	check(await until(func(): return bus.ride==null and bus.leg=="干活",90),"开远了，算他到了厂里")
	check(not p.held and not p.locked,"我一直能自己走动")
	# 走路时跟丢
	await settle()
	await out()
	p.global_position += Vector3(260,1,0)
	await frames(10)
	check(bus.leg=="干活" and bus.ride==null and bus.dad==null,"跑远了：人和车都不演，他照样去上班")
	p.global_position = gate_at()+Vector3(0,.2,0)
	await frames(20)
	day.hour = life.household.Plan.shift(life.s,0,day.date).y+.05
	await frames(20)
	check(bus.leg=="" and parent().act!="上班","到点人就回家了：%s"%parent().act)

## 坐到半路叫停下车，车等你一会儿；再上来接着走；不上就自己开走
func _半路() -> void:
	await settle()
	await out()
	await until(func(): return bus.leg=="上车",240)
	await get_on()
	await until(func(): return bus.leg=="乘" and bus.ride.speed>5,20)
	await tap(KEY_E)
	check(await until(func(): return not bus.aboard,25),"喊停，靠边下了车")
	check(bus.state=="停" and bus.dad.get_parent()==bus.ride,"他还在车上等")
	await frames(30)
	await get_on()
	check(await until(func(): return bus.state=="走" and bus.ride.speed>3,90),"又上来，接着开")
	await tap(KEY_E)
	await until(func(): return not bus.aboard,25)
	p.global_position += bus.ride.global_basis.x*3
	check(await until(func(): return bus.leg=="自己走",50),"不上来，车就开走了")
	check(not p.held and day.pace==1.0 or bus._with,"钟恢复平常")
	bus._bold = 90
	check(await until(func(): return bus.leg=="干活",90),"他自己去上班")

## 平常日子直接找到厂里；睡一觉、读档都对得上
func _找去() -> void:
	await settle()
	var u: Node3D = bus.plant
	day.hour = 10.0
	await frames(5)
	check(bus.leg=="干活" and bus.dad==null,"没人看见时不摆人")
	p.global_position = u.to_global(Vector3(-14,.15,-24))
	check(await until(func(): return u.ready_ and is_instance_valid(bus.dad),30),"走到参观廊，他在厂里")
	await frames(30)
	var head: Vector3 = bus.dad.global_position+Vector3.UP*1.4
	var ray := PhysicsRayQueryParameters3D.create(p.eye(),head,1,[p.get_rid()])
	var hit := p.get_world_3d().direct_space_state.intersect_ray(ray)
	var pane: Vector3 = u.to_local(p.eye().lerp(head,(u.to_local(p.eye()).z+26)/(u.to_local(p.eye()).z-u.to_local(head).z)))
	check(pane.x>-21 and pane.x<-6 and pane.y>.95 and pane.y<2.7 and (hit.is_empty() or absf(u.to_local(hit.position).z+26)<.3),"隔着玻璃看得见他，视线穿过窗的 %s"%pane.snapped(Vector3.ONE*.1))
	var bad := []   # 从大门到线上那段路，人不能从机器里穿过去
	var way: Array = bus.INWARD.filter(func(q): return q is Vector3)
	for i in way.size()-1: for k in 20:
		var q: Vector3 = way[i].lerp(way[i+1],k/20.0)
		if absf(q.z+26)>.7 and not bus._way.fits(u.transform*(q+Vector3.UP*u.F)): bad.append(q.snapped(Vector3.ONE*.1))
	check(bad.is_empty(),"厂里那段路不穿墙不穿机器 %s"%[bad])
	day.date += 1   # 周日歇班
	await frames(20)
	check(bus.leg=="" and bus.dad==null and u.kin==-1 and not u.guest,"周日歇班，不在厂里")
	await frames(40)
	check(u.workers[bus.POST][0].visible,"位子上是原来的工友")
	check(u._gate_body.collision_layer==3,"没人带，车间不让随便进")
	day.date += 1
	day.hour = 10
	await frames(30)
	check(is_instance_valid(bus.dad),"周一又在")
	day.advance_time(12)
	await frames(30)
	check(bus.leg=="" and bus.dad==null,"一觉睡到夜里，他早回家了")
	life._restored()
	await frames(20)
	check(await until(func(): return bus.plant==u,5),"读档以后还是那家厂")
	await world.go(false)
	await frames(10)
	check(bus.leg in ["","干活"] and bus.ride==null and bus.dad==null,"回村里，路上不留人和车")

func _妈妈() -> void:
	await settle(1)
	check(bus.worker==1 and bus.me()=="妈妈","妈妈是工人也一样")
	bus._found = {}
	day.hour = 10
	p.global_position = bus.plant.to_global(Vector3(-2,.1,-17))
	check(await until(func(): return is_instance_valid(bus.dad) and bus.leg=="干活",30) and bus.dad.look.woman,"她在线上，穿%s"%(bus.dad.look.job if bus.dad else ""))

func _小娃() -> void:
	await settle(0,2.2)
	var gone: bool = life.household.Plan.shift(life.s,0,day.date)!=Vector2.ZERO
	print("    今天爸爸%s"%("上班" if gone else "在家带娃"))
	bus._spawn("去",true)
	bus.board()
	check(not bus.aboard,"还不会走的娃坐不了厂车")

func _别的行当() -> void:
	await settle(0,14.3,"电工")
	await frames(30)
	check(bus.worker==-1 and bus.plant==null,"不是工厂工人的照旧")
	p.global_position = gate_at()+Vector3(0,.2,0)
	day.hour = 8.3
	await frames(60*50)
	check(bus.leg=="" and bus.ride==null,"没有厂车")

## 随便抽六十户，都得有厂可去、来回有路
func _各家() -> void:
	await settle()
	var s: Dictionary = life.s.duplicate(true)
	var units: Array = world.city.units.filter(func(u): return String(u.name) in bus.PLANTS)
	check(units.size()==4,"四家厂门口停得下厂车")
	var lost := []
	var count := {}
	var km := []
	var walks := []
	for i in 60:
		s.seed = 8000+i
		s.wealth = i%3
		var h := Place.pick(world.city,s)
		if h.is_empty(): continue
		var door: Vector2 = Vector2(h.x,h.z)+bus._flat(world._city_at)
		var best := {}
		var where := ""
		for u in units:
			var r: Dictionary = bus.plan_routes(door,bus._flat(u.transform*u.gate+world._city_at))
			if r and (best.is_empty() or r["去"].meters<best["去"].meters):
				best = r
				where = u.name
		if best.is_empty(): lost.append(i)
		else:
			count[where] = count.get(where,0)+1
			km.append(best["去"].meters/1000)
			walks.append(bus._flat(bus.place(best["去"],best["去"].stop)).distance_to(door))
	km.sort()
	walks.sort()
	check(lost.is_empty() and km.size()>40,"%d 户都有厂车坐：%s"%[km.size(),count])
	print("    车程一半在 %.1f 公里以内，最远 %.1f；走到车跟前一半 %d 米以内，最远 %d"%[km[km.size()/2],km[-1],walks[walks.size()/2],walks[-1]])

## 小学生上学日：通学公交和厂车各停各的
func _上学日() -> void:
	await settle(0,8.3)
	day.date += 2
	life.commute.reset()
	await frames(20)
	p.global_position = gate_at()+Vector3(0,.2,0)
	await frames(10)
	day.hour = life.household.Plan.shift(life.s,0,day.date).x-.05
	check(await until(func(): return bus.leg=="去走",120),"上学日他照样坐厂车")
	print("    上学走法：",life.commute.mode())
	if life.commute.mode()=="公交":
		life.commute._drop()
		life.commute._spawn("去",true)
		await frames(5)
		var d: float = life.commute.ride.position.distance_to(bus.ride.position)
		check(d>9,"两辆车没叠在一块儿，隔 %.1f 米"%d)
		check(life.bus==life.commute,"没上厂车，按键还是上学那趟的")
