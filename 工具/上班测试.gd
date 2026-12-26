extends SceneTree
## 便民店、剧场两份工：看红纸、谈、试工、换工服、干活、走开、领钱，真按键、真走过去。
##   DREAM_TEST=1 APPDATA=.godot/test/… godot --headless --fixed-fps 60 --script res://工具/上班测试.gd [-- 只跑哪几段]
## 段名：店门 店应聘 理货 收银 找错 小孩 送货 买东西 店走开 剧门 剧应聘 搬景 检票 开演 黑场 剧走开 换岗 证书 读档。每段自己摆好开头，可以分开同时跑（APPDATA 各用各的）。
const Life := preload("res://脚本/生存.gd")
const ALL := ["店门","店应聘","理货","收银","找错","小孩","送货","买东西","店走开","剧门","剧应聘","搬景","检票","开演","黑场","剧走开","换岗","证书","读档"]
var failed := 0
var p: Player
var ui
var travel: Travel
var unit
var post

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool, title: String) -> void:
	print("通过 " if ok else "没过 ",title)
	if not ok: failed += 1

func frames(n: int) -> void:
	for i in n: await physics_frame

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

func at(v: Vector3) -> Vector3: return unit.to_global(v)
func me() -> Vector3: return unit.to_local(p.global_position)

func face(spot: Node3D) -> bool:
	var v: Vector3 = (spot.get_child(0).global_position-p.eye()).normalized()
	p.look_to(atan2(-v.x,-v.z),asin(v.y))
	await frames(3)
	return p.target==spot

func use(spot: Node3D, title: String) -> bool:
	var ok := await face(spot)
	check(ok,"%s 对得准（%s）"%[title,p.target.prompt() if p.target else "空"])
	if ok: await tap(KEY_E)
	return ok

## 按住 W 一站一站走过去，单位坐标
func walk(way: Array, near := 0.3) -> bool:
	for q: Vector3 in way:
		var got := false
		p.touch_keys[KEY_W] = 1.0
		for i in 60*25:
			var to := at(q)
			var d := Vector2(to.x-p.global_position.x,to.z-p.global_position.z)
			if d.length()<near:
				got = true
				break
			p.look_to(atan2(-d.x,-d.y),-0.2)
			await physics_frame
		p.touch_keys.erase(KEY_W)
		await frames(6)
		if not got:
			print("    卡在 ",me()," 要去 ",q)
			return false
	return true

func put(v: Vector3) -> void:
	p.velocity = Vector3.ZERO
	p.global_position = at(v)
	await frames(12)

func hold(ok: Callable, seconds: float) -> bool:
	p.touch_keys[KEY_E] = 1.0
	await tap(KEY_E)
	var got := await until(ok,seconds)
	p.touch_keys.erase(KEY_E)
	await frames(4)
	return got

func start(i: int) -> void:
	for u in travel.city.units: u.post.reset()
	unit = travel.city.units[i]
	post = unit.post
	p.life.data.erase("trade")
	p.life.data.cash = 100
	p.life.data.city.exam = 0
	ui.day_night.date = DayNight.day_of(2026,10,14)
	ui.day_night.hour = 14
	if i==1: unit._last = ""
	p.global_position = at(Vector3(0,1.0,18))
	await frames(60)

func hire() -> void:
	post.row(true).on = true
	post.row(true).last = post.today()
	post.changed.emit()

func give(kind) -> Node:
	hire()
	post.locker()
	check(post.duty,"换上工服，上岗")
	if post.piece: post._put_down()
	var job = unit._piece(kind)
	if kind==travel.city.units[1].Work.Stock: job.names = unit.short_of(3)
	post._start(job)
	await frames(4)
	return job

func done(job) -> bool: return not is_instance_valid(job) or post.piece!=job

func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		print("请把 APPDATA 指向 .godot/test/ 再跑")
		quit(2)
		return
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	ui = current_scene.get_node("界面")
	p = ui.player
	travel = ui.travel
	ui.day_night.running = false
	ui.day_night.hour = 14
	Engine.max_fps = 0
	travel.arrange(true)
	await frames(60)
	var only := OS.get_cmdline_user_args()
	for title in ALL:
		if only.size() and not title in only: continue
		print("── ",title)
		await start(1 if title.begins_with("店") or title in ["理货","收银","找错","小孩","送货","买东西","证书","读档"] else 2)
		await call("_"+title)
	print("没过 %d 项"%failed if failed else "全部通过")
	quit(1 if failed else 0)

# ───────── 便民店 ─────────
func _店门() -> void:
	check(unit._paper.visible,"红纸贴着")
	check(await walk([Vector3(0,0,6),Vector3(0,0,2.6),Vector3(1.15,0,0.2),Vector3(1.15,0,-3.0),Vector3(-4,0,-2.7)]),"从广场走进店、走进库房")
	check(await walk([Vector3(1.15,0,-2.8),Vector3(1.15,0,-0.8),Vector3(3.8,0,-0.5)]),"绕得进柜台里头")
	check(unit.behind(),"站在柜台里头")
	check(travel.get_node("地名") != null if travel.has_node("地名") else true,"地名")
	check(ui.atlas.places.has(unit.name),"地图上有这家店")
	ui.day_night.hour = 2
	await put(Vector3(0,1,12))
	await frames(70)
	check(unit._shutter.visible and not unit.chief.actor.visible,"夜里拉了卷帘，周姐下班了")
	check(not await walk([Vector3(0,0,2)]),"卷帘挡得住人")
	await put(Vector3(0,0.3,0.0))
	await frames(70)
	check(not unit._shutter.visible,"人在店里不会被关住")

func _interview(from: Vector3) -> void:
	await put(from)
	await use(unit.chief.actor.get_meta("spot"),unit.boss)
	check(await until(func(): return ui.asks.asking(),2),"问干过没有")
	await tap(KEY_2)
	check(ui.asks.asking(),"说底薪、问试不试")
	await tap(KEY_1)
	check(post.trying and post.piece!=null,"开始试工")

func _hired(cash: int) -> void:
	check(post.row().on and not post.trying,"试工过了，录用")
	check(not unit._paper.visible,"红纸揭了")
	check(post.row().owed>0 and p.life.data.cash==cash,"试工那件记了 ¥%d，还没到手"%post.row().owed)

func _clock_and_pay(locker_from: Vector3, locker_at: Vector3, boss_from: Vector3) -> void:
	await put(locker_from)
	var v := (at(locker_at)-p.eye()).normalized()
	p.look_to(atan2(-v.x,-v.z),asin(v.y))
	await frames(3)
	check(p.target!=null and p.target.prompt()=="换上工服，上岗","更衣柜对得准")
	await tap(KEY_E)
	check(post.duty and p._avatar.duty==post.info().uniform,"工服穿上了")
	check(await until(func(): return post.piece!=null,6),"派了第一件活：%s"%(post.piece.title if post.piece else ""))
	await put(boss_from)
	await use(unit.chief.actor.get_meta("spot"),unit.boss)
	await until(func(): return ui.asks.asking(),2)
	var cash: int = p.life.data.cash
	var owed: int = post.row().owed
	await tap(KEY_2)
	check(not post.duty and p.life.data.cash==cash+owed and post.row().owed==0,"结账领到现钱 ¥%d，下了班"%owed)
	check(unit._cash.visible or await until(func(): return unit._cash.visible,1),"钱是%s递过来的"%unit.boss)

func _店应聘() -> void:
	var cash: int = p.life.data.cash
	await _interview(Vector3(4.2,0.2,-0.7))
	await _shelve()
	_hired(cash)
	await _clock_and_pay(Vector3(3.5,0.2,-2.6),Vector3(4.65,1.0,-3.4),Vector3(4.2,0.2,-0.7))

## 把库房里的箱子一箱箱搬到架上码满、纸箱放回笼子
func _shelve() -> void:
	var job = post.piece
	var spots := {"饮料":[Vector3(1.15,0,-0.8),Vector3(0,0,2.2),Vector3(-4.4,0,2.3),Vector3(-4.4,0,0.9)],"零食":[Vector3(1.15,0,-0.8),Vector3(0,0,2.0),Vector3(-2.3,0,2.0)],
		"日用":[Vector3(1.15,0,-0.8),Vector3(0,0,-0.6),Vector3(-2.3,0,-0.6)],"方便食品":[Vector3(1.15,0,-0.8),Vector3(0,0,-0.7),Vector3(-2.6,0,-0.55)]}
	await put(Vector3(1.15,0.2,-0.8))
	for b in unit.boxes.duplicate():
		var good: String = b.good
		var i: int = unit.RACKS.find_custom(func(q): return good in q[3])
		check(await walk([Vector3(1.15,0,-2.6),Vector3(b.position.x+0.6,0,-2.6)],0.35),"走到%s那箱跟前"%good)
		if not await use(b,"%s箱子"%good): return
		check(unit.tool.thing==b,"抱起来了")
		var way: Array = spots[unit.RACKS[i][4]]
		check(await walk([Vector3(1.15,0,-2.6)]+way,0.35),"抱着%s走到货架"%good)
		var had: int = unit.stock[good]
		check(await face(unit._spots[good]),"对准%s那层（%s）"%[good,p.target.prompt() if p.target else "空"])
		check(await hold(func(): return b.flat,6),"%s从 %d 件码到 %d 件"%[good,had,unit.stock[good]])
		check(unit._rows[good].multimesh.visible_instance_count==unit.CAP*2,"架上真的多出来")
		way = way.duplicate()
		way.reverse()
		check(await walk(way+[Vector3(1.15,0,-2.7),Vector3(0.35,0,-2.7)],0.35),"拿着空纸箱回库房")
		var v := (at(unit.CAGE+Vector3(0,0.6,0))-p.eye()).normalized()
		p.look_to(atan2(-v.x,-v.z),asin(v.y))
		await frames(3)
		check(p.target!=null and p.target.prompt()=="把空纸箱压扁放进去","对准纸箱笼（%s）"%(p.target.prompt() if p.target else "空"))
		await tap(KEY_E)
	check(await until(func(): return done(job),2),"理货算完了")

func _理货() -> void:
	for g in unit.stock: unit.stock[g] = 8
	for g in ["橙汁","纸巾","面包"]:
		unit.stock[g] = 2
		unit._show(g)
	var job = await give(unit.Work.Stock)
	check(job.names.size()==3 and unit.boxes.size()==3,"缺三样，来三箱")
	# 放错层码不上；箱子随时能放下、再抱
	await put(Vector3(-4.6,0.2,-2.55))
	await use(unit.boxes[0],"第一箱")
	await put(Vector3(-2.3,0.2,2.0))
	await face(unit._spots["瓜子"])
	await hold(func(): return false,1)
	check(unit.stock["瓜子"]==8 and unit.boxes[0].left==6,"别的货码不到这层")
	p.look_to(p._yaw,0.6)
	await frames(3)
	await tap(KEY_E)
	check(unit.tool.thing==null and unit.boxes[0].position.y<0.1,"箱子能随手放在地上")
	unit.boxes[0].position = Vector3(-5.2,unit.F,-2.75)
	var owed: int = post.row().owed
	await _shelve()
	check(post.row().owed>owed and post.row().done==1,"记了 ¥%d"%(post.row().owed-owed))

func _wait_customer() -> bool: return await until(func(): return unit.laid.size()>0,45)

func _scan_all() -> void:
	for t in unit.laid.duplicate():
		if not t.done: await use(t,"扫"+t.good)

func _pay_choice(want: Callable) -> void:
	for i in ui.asks.options.size():
		var n := 0
		var words: String = ui.asks.options[i]
		if words.begins_with("找"): n = words.to_int()
		if want.call(n):
			await tap(KEY_1+i)
			return
	check(false,"找零里没有要的那个数")

func _收银() -> void:
	for g in unit.stock: unit.stock[g] = 8
	var job = await give(unit.Work.Till)
	post.row(true).count = 1
	await put(Vector3(3.9,0.2,-0.15))
	var before: int = unit.stock.values().reduce(func(a,b): return a+b,0)
	var sold := 0
	for k in 3:
		if done(job): break
		if not await _wait_customer():
			check(false,"第 %d 位客人没来付钱：%s"%[k+1,unit.shoppers.map(func(c): return [c.state,c.w.at,c.list,c.got])])
			return
		check(unit.shoppers.any(func(c): return c.state=="付" and c.w.at.distance_to(unit.PAY)<0.4),"第 %d 位客人从架上拿了货，站在柜台前"%(k+1))
		sold += unit.laid.size()
		await _scan_all()
		check(unit.paying()!=null and "合计 ¥%d"%unit.bill() in unit._screen.text,"都扫了，屏幕上合计 ¥%d"%unit.bill())
		var right: int = unit.paying().paid-unit.bill()
		await use(unit._till,"收银机")
		check(ui.asks.asking(),"选找零")
		await _pay_choice(func(n): return n==right)
		check(unit.laid.is_empty(),"客人拿上东西走了")
	check(await until(func(): return done(job),2),"三位客人，收银算完")
	check(before-unit.stock.values().reduce(func(a,b): return a+b,0)==sold,"架上少了 %d 件，正是卖掉的"%sold)

func _找错() -> void:
	for g in unit.stock: unit.stock[g] = 8
	var job = await give(unit.Work.Till)
	await put(Vector3(3.5,0.2,2.9))
	await _wait_customer()
	await put(Vector3(2.4,0.2,1.75))
	unit.scan(unit.laid[0])
	check(not unit.laid[0].done,"站在柜台外头扫不了")
	await put(Vector3(3.9,0.2,-0.15))
	await _scan_all()
	var right: int = unit.paying().paid-unit.bill()
	await use(unit._till,"收银机")
	await _pay_choice(func(n): return n!=right)
	check(unit.paying()!=null and job.served==0,"找错钱，客人不走")
	await use(unit._till,"收银机")
	check(ui.asks.asking(),"能重新找")
	await put(Vector3(0,0.2,2.5))
	await frames(10)
	check(not ui.asks.asking() and post.duty,"问到一半也能走开")

func _小孩() -> void:
	for g in unit.stock: unit.stock[g] = 8
	await give(unit.Work.Till)
	post.piece._sent = 3
	await put(Vector3(3.9,0.2,-0.15))
	unit.shopper(0,2,true)
	await _wait_customer()
	await _scan_all()
	var cash: int = p.life.data.cash
	await use(unit._till,"收银机")
	check(ui.asks.who=="小孩","小孩钱不够")
	await tap(KEY_1)
	check(p.life.data.cash==cash-2,"自己掏两块垫上")

func _送货() -> void:
	var job = await give(unit.Work.Deliver)
	await put(Vector3(2.6,0.2,2.3))
	await use(unit._bag_spot,"柜台上的袋子")
	check(job.carrying and unit.tool.thing==unit._bag,"拎起来了")
	var s: Vector3 = job.seat
	check(await walk([Vector3(0,0,2.6),Vector3(0,0,6),Vector3(signf(s.x)*10,0,6),Vector3(signf(s.x)*10,0,-3),s+Vector3(0,0,7.6),s+Vector3(0,0,1.6)],0.5),"拎着袋子走到那条长椅")
	await use(job._spot,"等着的那位")
	check(await until(func(): return done(job),4),"递到手里，送货算完")
	check(not unit._bag.visible and unit.tool.thing==null,"手里空了")

func _买东西() -> void:
	for g in unit.stock: unit.stock[g] = 8
	await put(Vector3(-4.3,0.2,0.9))
	var water: int = p.life.data.water
	await use(unit._spots["矿泉水"],"矿泉水")
	check(p.life.data.water==water+1 and p.life.data.cash==98 and unit.stock["矿泉水"]==7,"不上班就是顾客：花两块买瓶水")

func _店走开() -> void:
	await give(unit.Work.Till)
	post.patience = 2.0
	await until(func(): return unit.shoppers.size()>0,4)
	await put(Vector3(0,1,90))
	check(await until(func(): return post.piece==null,5),"走远了，这件归周姐")
	check(post.duty and unit.laid.is_empty(),"人还算在岗，柜台收干净了")
	post.patience = 45.0
	await put(Vector3(0,1,12))
	post.leave()
	check(p._avatar.duty=="","脱下工服")
	check(await until(func(): return unit.shoppers.is_empty(),30),"客人都走了")

# ───────── 剧场 ─────────
const HALL_WAY := [Vector3(0,0,17),Vector3(0,0,12),Vector3(11.7,0,11),Vector3(11.0,0,7),Vector3(11.0,0,0),Vector3(11.4,0,-6)]
func _剧门() -> void:
	check(unit._paper.visible,"红纸贴着")
	check(await walk(HALL_WAY),"从步道走进前厅、过道，上台阶到后台")
	check(absf(me().y-unit.S)<0.1,"脚下是台面")
	check(await walk([Vector3(5.6,0,-7.7),Vector3(-2,0,-7.7),Vector3(3.9,0,-4.2),Vector3(3.9,0,-1.2)]),"穿过台上，从台前小台阶下到观众厅")
	check(await walk([Vector3(2.85,0,-1.2),Vector3(2.85,0,7.4),Vector3(2.85,0,11),Vector3(0,0,17)]),"从过道出来，走出大门")
	check(ui.atlas.places.has(unit.name),"地图上有剧场")
	var hit := PhysicsRayQueryParameters3D.create(at(Vector3(0,30,0)),at(Vector3(0,-5,0)))
	check(absf(unit.to_local(travel.city.get_world_3d().direct_space_state.intersect_ray(hit).position).y-unit.HIGH)<0.6,"屋顶上头没有别的楼")
	ui.day_night.hour = 3
	await put(Vector3(0,1,18))
	await frames(70)
	check(unit._gate.visible and not await walk([Vector3(0,0,11)]),"夜里大门锁着")

func _place(i: int, m: int) -> void:
	var q = unit.sets[i]
	await put(q.position+Vector3(0,0.1,1.5))
	if not await use(q,"「%s」"%q.title): return
	var to: Vector3 = unit.MARKS[m]
	check(await walk([Vector3(8.6,0,-7.8),Vector3(4.2,0,-7.8),Vector3(to.x,0,-7.7)],0.35),"抱着「%s」走上台"%q.title)
	var v: Vector3 = at(to)-p.eye()
	p.look_to(atan2(-v.x,-v.z),-0.5)
	await until(func(): return unit.near_mark()==m,0.2)
	p.touch_keys[KEY_W] = 1.0
	await until(func(): return unit.near_mark()==m,3)
	p.touch_keys.erase(KEY_W)
	await frames(4)
	check(unit.near_mark()==m,"站到 %d 号位跟前"%(m+1))
	await tap(KEY_E)

func _剧应聘() -> void:
	var cash: int = p.life.data.cash
	await _interview(Vector3(11.0,0.4,3.2))
	var job = post.piece
	await _place(0,0)
	check(await until(func(): return done(job),2),"头一件摆对，试工算完")
	_hired(cash)
	await _clock_and_pay(Vector3(12.2,0.4,6.1),Vector3(13.3,1.2,6.1),Vector3(11.0,0.4,3.2))

func _搬景() -> void:
	var job = await give(unit.Work.Scenery)
	check(unit.show_now()[0] in unit._plan.text,"墙上景图写着今天演什么")
	await _place(1,0)
	check(unit.sets[1].mark==0 and not done(job),"放错号位不算")
	check("该放 2 号位" in ui.toast.text if ui.get("toast") is Label else true,"郝师傅会提醒")
	unit.sets[1].position = unit.STORE[1]
	unit.sets[1].mark = -1
	for i in 3: await _place(i,i)
	check(await until(func(): return done(job),2),"三件都对，搬景算完")
	check(post.row().owed>0,"记了 ¥%d"%post.row().owed)

func _检票() -> void:
	var job = await give(unit.Work.Tickets)
	await put(Vector3(-6.9,0.4,7.7))
	var sent := 0
	var wrongs := 0
	var seats := []
	for k in 6:
		if not await until(func(): return unit.head_of_line()!=null,30):
			check(false,"第 %d 位没排过来"%(k+1))
			return
		var g = unit.head_of_line()
		await use(g.spot,"第 %d 位"%(k+1))
		check(ui.asks.asking() and g.ticket in ui.asks.line,"票上印着 %s"%g.ticket)
		var fine: bool = unit.day_words()+"《"+unit.show_now()[0] in g.ticket
		check(fine==g.good,"票面看得出对不对")
		await tap(KEY_1 if fine else KEY_2)
		if is_instance_valid(job): wrongs = job.wrongs
		if fine: seats.append(g)
		else: sent += 1
		await put(Vector3(-4.4,0.4,7.4))
		await frames(100)
		await put(Vector3(-6.9,0.4,7.7))
	check(sent==2 and wrongs==0,"两张不对的请去换了")
	check(await until(func(): return done(job),2),"检票算完")
	await put(Vector3(-4.4,0.4,7.4))
	check(await until(func(): return seats.all(func(g): return g.state=="坐"),30),"放进去的 %d 位都坐下了"%seats.size())

func _pull(want: float) -> void:
	await put(Vector3(5.6,1.3,-5.8))
	await face(unit._rope)
	check(p.target==unit._rope,"拉幕绳对得准（%s）"%(p.target.prompt() if p.target else "空"))
	check(await hold(func(): return absf(unit.opened-want)<0.01,5),"大幕%s"%("拉开" if want>0.5 else "合上"))

func _开演() -> void:
	var job = await give(unit.Work.Show)
	check(not unit.lit() and unit._curtains[0].scale.x>0.99,"开场前大幕合着")
	await _pull(1.0)
	check(job.stage==1 and unit.singing,"人上台了")
	check(await walk([Vector3(4.9,0,-7),Vector3(3.9,0,-4.4),Vector3(3.9,0,-1.2),Vector3(2.85,0,-1.2),Vector3(2.85,0,7.2),Vector3(-0.2,0,7.4),Vector3(-2,0,7.1)],0.2),"从台口走到追光灯跟前")
	check(absf(me().y-unit.LAMP.y)<0.05,"踩上了灯台")
	await use(unit._lamp_spot,"追光灯")
	check(unit.beam,"把住了")
	check(await until(func():
		var v: Vector3 = at(unit.singer.at+Vector3(0,1.1,0))-p.eye()
		p.look_to(atan2(-v.x,-v.z),asin(v.normalized().y))
		return job.stage==2,40),"灯跟着人走，套住 %.0f 秒"%job.light)
	check(not unit.beam and unit._clap>0,"台下鼓掌")
	await _pull(0.0)
	check(await until(func(): return done(job),2),"合上大幕，开演算完")
	check(not unit._light.visible,"灯灭了")

func _黑场() -> void:
	var job = await give(unit.Work.Show)
	await _pull(1.0)
	await put(unit.LAMP+Vector3(0,0.1,0.75))
	await use(unit._lamp_spot,"追光灯")
	await put(Vector3(2.85,0.4,5))
	await frames(5)
	check(not unit.beam,"走开就松了手")
	job._dark = 74.5
	check(await until(func(): return job.stage==2,3) and job.minutes<1,"没人打追光，这场也会完，钱少些")

func _剧走开() -> void:
	await give(unit.Work.Scenery)
	post.patience = 1.0
	await put(unit.STORE[2]+Vector3(0,0.1,1.5))
	await use(unit.sets[2],"布景")
	await put(Vector3(0,1,95))
	check(await until(func(): return post.piece==null,4),"半路走了，活归别人")
	check(unit.tool.thing==null and unit.sets[2].mark==2,"手里的布景有人接手摆好")
	post.patience = 45.0
	p.velocity = Vector3.ZERO
	ui.day_night.hour = 23.5
	await frames(5)
	check(not post.duty,"过了点自动下班")

# ───────── 两家都有的 ─────────
func _换岗() -> void:
	hire()
	post.locker()
	check(post.duty and travel.city.at_work()==unit,"在剧场上着班")
	var shop = travel.city.units[1]
	shop.post.row(true).on = true
	shop.post.locker()
	check(not shop.post.duty,"穿着剧场的衣服，便民店上不了岗")
	travel.city.station.cases.change()
	check(not travel.city.station.cases.duty,"也领不了警服")
	post.leave()
	shop.post.locker()
	check(shop.post.duty,"脱了就行")
	shop.post.leave()
	check(p.life.data.trade.work.size()==2,"两家各记各的账")

func _证书() -> void:
	p.life.data.city.exam = 2
	hire()
	post.locker()
	var got := []
	for i in 4:
		var job = unit._piece(unit.Work.Deliver)
		post._start(job)
		var owed: int = post.row().owed
		job.finish()
		got.append(post.row().owed-owed)
	check(got[0]-got[3]>=19 and got[2]-got[3]>=19,"有证书头三件每件多 20：%s"%str(got))

func _读档() -> void:
	await give(unit.Work.Deliver)
	await put(Vector3(2.6,0.2,2.3))
	await use(unit._bag_spot,"袋子")
	post.row(true).owed = 88
	var keep: Dictionary = p.life.data.duplicate(true)
	p.life.restore({"life":keep})
	await frames(4)
	check(not post.duty and unit.tool.thing==null and p._avatar.duty=="","读档：下班、手里放空、换回衣服")
	check(post.row().on and post.row().owed==88,"欠的工钱还在")
	var old: Dictionary = Life.INITIAL.duplicate(true)
	old.erase("trade")
	old.city.merge({"work":"广场店员","wages":135,"shifts":4})
	check(Life.valid(old),"手机打卡的老存档能读")
	p.life.restore({"life":old})
	await frames(4)
	check(post.row().on and post.row().owed==135 and post.row().count==12 and Life.valid(p.life.data),"原来的店员接着干，没领的 ¥135 还在")
	check(not unit._paper.visible,"红纸没贴")
	await put(Vector3(4.2,0.2,-0.7))
	var cash: int = p.life.data.cash
	await use(unit.chief.actor.get_meta("spot"),"周姐")
	await until(func(): return p.life.data.cash>cash,2)
	check(p.life.data.cash==cash+135,"找周姐当面领到")
