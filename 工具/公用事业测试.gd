extends SceneTree
## 电、热、气、水一整套：热电厂、供电所、自来水厂从应聘到九样活，公用事业园的四样搭手，加上真停电、走开、读档。真按键。
##   DREAM_TEST=1 APPDATA=.godot/test/… godot --headless --fixed-fps 60 --script res://工具/公用事业测试.gd [-- 只跑哪几段]
## 段名：地方 应聘 巡检 汽压 通煤 跳闸 保险 瓷瓶 抢修 反冲 投药 光伏 风机 测温 查气 走开 存档。可以分开同时跑（APPDATA 各用各的）。
const Life := preload("res://脚本/生存.gd")
const NAMES := ["地方","应聘","巡检","汽压","通煤","跳闸","保险","瓷瓶","抢修","反冲","投药","光伏","风机","测温","查气","走开","存档"]
var failed := 0
var loss := 0.0
var green_seconds := 0.0
var p: Player
var ui
var travel: Travel
var plant
var grid
var water
var works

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

func aim(to: Vector3) -> void:
	var v: Vector3 = (to-p.eye()).normalized()
	p.look_to(atan2(-v.x,-v.z),asin(v.y))

func stand(u: Node3D, v: Vector3) -> void:
	p.velocity = Vector3.ZERO
	p.global_position = u.to_global(v)
	await frames(10)

func mid(n: Node3D) -> Vector3:
	for c in n.get_children(): if c is CollisionShape3D: return c.global_position
	return n.global_position

## 站到 from，对准 n。站位高一点，让人自己落到地上
func face(u: Node3D, n: Node3D, from: Vector3, title: String) -> bool:
	await stand(u,from)
	aim(mid(n))
	await frames(4)
	if p.target==n: return true
	check(false,"%s够得着（对着的是 %s，人在 %s）"%[title,p.target.prompt() if p.target else "空",u.to_local(p.global_position).snappedf(0.1)])
	return false

func press(u: Node3D, n: Node3D, from: Vector3, title: String) -> bool:
	if not await face(u,n,from,title): return false
	await tap(KEY_E)
	return true

## 一直按着 E，到 ok 为止
func hold(u: Node3D, n: Node3D, from: Vector3, title: String, ok: Callable, sec := 12.0) -> bool:
	if not await face(u,n,from,title): return false
	p.touch_keys[KEY_E] = true
	await tap(KEY_E)
	var good := await until(ok,sec)
	p.touch_keys.erase(KEY_E)
	await frames(3)
	if not good: check(false,title+"（按到头了没成，对着 %s）"%(p.target.prompt() if p.target else "空"))
	return good

func clean(u, hour := 10.0) -> void:
	for q in [plant,grid,water]: q.post.reset()
	works.help.drop()
	p.touch_keys.clear()
	p.life.data.trade = {}  # 清空业务记录，同时保留铁路等系统共用的账本入口
	ui.day_night.hour = hour
	p.velocity = Vector3.ZERO
	p.global_position = u.to_global(u.gate+Vector3(0,0.4,0) if u!=works else Vector3(0,0.4,-12))
	await frames(20)
	u.finish_now()
	await frames(20)

func hire(u, count := 0) -> void:
	var r: Dictionary = u.post.row(true)
	r.on = true
	r.last = u.post.today()
	r.count = count
	u.post.changed.emit()
	u.post.locker()
	u.post._next = 9999.0

func begin(u, kind: String, count := 0):
	await clean(u)
	hire(u,count)
	check(u.post.duty,"%s换上工服"%u.name)
	var job = u._make(kind)
	u.post._start(job)
	job.tree_exiting.connect(func():
		loss = job.loss
		if kind=="汽压": green_seconds = job.good_
	)
	u.post._next = 9999.0
	await frames(5)
	return job

func ended(u, title: String, best := true) -> void:
	await until(func() -> bool: return u.post.piece==null,4)
	check(u.post.piece==null and u.post.row().done==1 and u.post.row().owed>8,"%s干完，记上工钱 ¥%d"%[title,u.post.row().owed])

func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	ui = current_scene.get_node("界面")
	travel = ui.travel
	p = travel.player
	ui.day_night.running = false
	travel.arrange(true)
	ui.day_night.date = DayNight.day_of(2026,11,20)
	ui.day_night.climate = Vector4.ZERO
	var find := func(t: String): return travel.city.units.filter(func(u): return u.name==t)[0]
	plant = find.call("枕钢热电厂")
	grid = find.call("城南供电所")
	water = find.call("城南自来水厂")
	works = travel.city.works
	print("开场 ",Time.get_ticks_msec()/1000," 秒")
	var want := OS.get_cmdline_user_args()
	for t in want: if not t in NAMES: check(false,"没有「%s」这一段"%t)
	for t: String in NAMES:
		if not want.is_empty() and not t in want: continue
		print("—— ",t)
		await call("_"+t)
	print("公用事业失败数 ",failed)
	quit(mini(failed,1))

func _地方() -> void:
	for t in ["枕钢热电厂","城南供电所","城南自来水厂","枕川公用事业园"]: check(ui.atlas.places.has(t),"地图上有%s"%t)
	check(travel.city.places.any(func(q): return q.n==works.NAME and q.has("gx") and Vector2(q.gx,q.gz).distance_to(Vector2(works.position.x,works.position.z))<3),"园区门口换了名字")
	await clean(grid)
	# 门口、院子、屋里都站得住，屋里的顶不压头
	for q in [[grid,Vector3(-24,1,-5)],[grid,Vector3(-24,1,-14)],[grid,Vector3(-30,1,-13)],[grid,Vector3(-45,1,-27.5)],[water,Vector3(22,1,-14)],[water,Vector3(48,1,-16.5)],[water,Vector3(65,1,-15)],[works,Vector3(-106.5,1,-11.5)],[works,Vector3(-90,1,-29)],[works,Vector3(52,1,-95)],[works,Vector3(24,1,-77)]]:
		await stand(q[0],q[1])
		await frames(30)
		var y: float = q[0].to_local(p.global_position).y
		check(y>0.0 and y<0.3,"%s %s 站得住（%.2f）"%[q[0].name,q[1],y])
	await stand(works,Vector3(30,1,4.3))
	await frames(30)
	print("人行道高 ",works.to_local(p.global_position).y)
	await clean(plant)
	for v: Vector3 in [Vector3(11,1,41),Vector3(16,1,45),Vector3(17.6,1,38.3),Vector3(33,1,45),Vector3(31,1,36.5)]:
		await stand(plant,v)
		await frames(30)
		var y: float = plant.to_local(p.global_position).y
		check(y>0.0 and y<0.3,"汽机房 %s 站得住（%.2f）"%[v,y])
	# 从大门一路走进去
	for q in [[works,Vector3(0,0.5,8),Vector3(0,0,-12)],[grid,Vector3(-24,0.5,-6),Vector3(-24,0,-13)],[water,Vector3(22,0.5,-6),Vector3(22,0,-13)],[plant,Vector3(8,0.5,41),Vector3(17,0,41)]]:
		var u: Node3D = q[0]
		await stand(u,q[1])
		aim(u.to_global(q[2]+Vector3(0,1.5,0)))
		p.touch_keys[KEY_W] = true
		var ok := await until(func() -> bool: return Vector2(u.to_local(p.global_position).x-q[2].x,u.to_local(p.global_position).z-q[2].z).length()<1.2,12)
		p.touch_keys.erase(KEY_W)
		check(ok,"%s走得进去（到了 %s）"%[u.name,u.to_local(p.global_position).snappedf(0.1)])

func _应聘() -> void:
	for q in [[plant,Vector3(18,0.4,38.6)],[grid,grid.HOUSE+Vector3(4,0.4,-4.3)],[water,water.HOUSE+Vector3(4,0.4,-4.3)]]:
		var u = q[0]
		await clean(u)
		check(u.post.hiring() and u._paper.visible,"%s门口贴着红纸"%u.name)
		if not await press(u,u.chief.actor.get_meta("spot"),q[1],"管事的"): continue
		check(await until(func() -> bool: return ui.asks.visible,4),"%s抬头问话"%u.boss)
		await tap(KEY_1)
		await frames(20)
		await tap(KEY_1)
		await frames(20)
		check(u.post.trying and u.post.piece!=null,"%s当场试一件：%s"%[u.name,u.post.piece.title if u.post.piece else "没派"])
		if u.post.piece: u.post.piece.finish()
		check(u.post.row().on and u.post.row().owed>0,"%s录用了"%u.name)
		var lockers := (u as Node).find_children("*","StaticBody3D",true,false).filter(func(n): return n.has_method("prompt") and n.prompt()=="换上工服，上岗")
		check(lockers.size()==1,"%s有更衣柜"%u.name)
		if lockers.size()==1:
			var at: Vector3 = u.to_local(lockers[0].global_position)
			await press(u,lockers[0],at+Vector3(0,0.4,1.3 if u!=plant else -1.6),"更衣柜")
		check(u.post.duty,"%s换上工服上岗"%u.name)
		check(await until(func() -> bool: return u.post.piece!=null,5),"接着派活：%s"%(u.post.piece.title if u.post.piece else "没派"))
		u.post.leave()
		check(not u.post.duty and p._avatar!=null,"%s下班"%u.name)

func _巡检() -> void:
	var job = await begin(plant,"巡检",1)
	var from := [Vector3(23.4,0.4,35.8),Vector3(24.6,0.4,44.7),Vector3(33,0.4,44.7),Vector3(41,0.4,44.7),Vector3(45.3,0.4,39.5)]
	var spots: Array = plant._inner.get_children().filter(func(n): return n is StaticBody3D and n.has_method("prompt"))
	for i in 5:
		if not is_instance_valid(job) or plant.post.piece!=job: break
		var words: String = job.tag_words(i) if job.bad.has(i) else job.dial_words(i)
		var found := spots.filter(func(n): return n.prompt()==words and n.position.distance_to(plant.POINTS[i][1])<1.2)
		check(found.size()==1,"%s有%s"%[plant.POINTS[i][0],words])
		if job.bad.has(i): check(not plant.dials[i].good(),"%s的针真出了绿格"%plant.POINTS[i][0])
		await press(plant,found[0],from[i],plant.POINTS[i][0])
	await ended(plant,"巡检")
	job = await begin(plant,"巡检",0)
	job.tag(range(5).filter(func(i): return not job.bad.has(i))[0])
	check(job.loss>0,"好表挂红牌要扣钱")

func _汽压() -> void:
	var job = await begin(plant,"汽压")
	await stand(plant,plant.DESK+Vector3(0,0.4,1.4))
	for i in 60*100:   # 看着针按，跟人一样
		if not is_instance_valid(job) or plant.post.piece!=job: break
		var v: float = plant.press.value
		var to: Node3D = plant.feed if job.fire<job.demand+(0.5-v)*0.8 else plant.cut
		aim(mid(to))
		if absf(job.fire-job.demand-(0.5-v)*0.8)>0.05:
			if plant._held!=to:
				p.touch_keys.erase(KEY_E)
				await frames(2)
				aim(mid(to))
				await frames(2)
				p.touch_keys[KEY_E] = true
				await tap(KEY_E)
		else: p.touch_keys.erase(KEY_E)
		await physics_frame
	p.touch_keys.clear()
	check(loss<0.05,"看着针按，压力稳得住（扣了 %.2f，留在绿格 %.0f 秒）"%[loss,green_seconds])
	await ended(plant,"盯汽压")
	job = await begin(plant,"汽压")   # 不管它会顶开安全门
	job.demand = 0.1
	job.fire = 1.0
	job._push = -0.4
	job._wave = 99
	check(await until(func() -> bool: return job.loss>0,30),"没人管，安全门顶开了")

func _通煤() -> void:
	var job = await begin(plant,"通煤")
	for k in 3:
		if not await until(func() -> bool: return plant.blocked>=0,8): break
		var i: int = plant.blocked
		check(not plant._coal[i].emitting or await until(func() -> bool: return not plant._coal[i].emitting,1),"%d 号不掉煤了"%(i+1))
		await hold(plant,plant.tubes[i],plant.TUBES[i]+Vector3(0,0.4,1.9),"敲落煤管",func() -> bool: return plant.blocked<0)
	await ended(plant,"通落煤管")
	check(loss<0.01,"手脚快就不扣钱")

func cabinet_spot(c, k: int) -> Node3D: return c.levers[k].get_meta("spot")

func _跳闸() -> void:
	for n in 3:
		var job = await begin(grid,"跳闸",n)
		var c = job.box
		var out: Vector4 = travel.city.outage
		await until(func() -> bool: return travel.city.outage.w>0.9,2)
		var here: Vector3 = grid.transform*c.at
		check(travel.city.outage.w>0.9 and Vector2(travel.city.outage.x-here.x,travel.city.outage.y-here.z).length()<1,"%d 号箱这一圈真黑了"%n)
		var from: Vector3 = c.at+Vector3(0,0.3,1.35)
		await press(grid,c.root.get_meta("latch"),from,"箱门")
		check(c.open,"打开配电箱")
		for k in 4: await press(grid,cabinet_spot(c,k+1),from,"第 %d 路"%(k+1))
		check(c.on.count(true)==0,"四路都拉下来了")
		await press(grid,cabinet_spot(c,0),from,"总闸")
		check(c.main,"总闸合上不跳")
		for k in 4:
			await press(grid,cabinet_spot(c,k+1),from,"第 %d 路"%(k+1))
			if is_instance_valid(job) and job.known and c.on[c.bad]:   # 跳了：拉下来，挂牌，再合总闸
				check(k==c.bad and not c.main,"一合「%s」就跳"%grid.FEEDS[k])
				await press(grid,cabinet_spot(c,k+1),from,"拉下坏的")
				await press(grid,c.levers[k+1].get_meta("hook"),from,"挂检修牌")
				check(c.tag==k and c.card.visible,"检修牌挂上了")
				await press(grid,cabinet_spot(c,0),from,"再合总闸")
		await ended(grid,"查跳闸")
		check(loss<0.01,"按规矩来不扣钱")
		check(await until(func() -> bool: return travel.city.outage.w<0.05,3),"灯又亮了")
		check(out!=null and not c.open,"箱门关好")

func _保险() -> void:
	for n in 2:
		var job = await begin(grid,"保险",n)
		var o = job.pole
		check(o.nest.visible==(n==1),"鸟窝%s"%("在杆顶" if n==1 else "没有"))
		var spots: Array = o.root.get_children().filter(func(q): return q is StaticBody3D and q.has_method("prompt"))
		var sw: Node3D = spots.filter(func(q): return "刀闸" in q.prompt())[0]
		var foot: Node3D = spots.filter(func(q): return "爬" in q.prompt())[0]
		var from: Vector3 = o.at+Vector3(0.15,0.3,1.4)
		await press(grid,foot,from,"脚钉")
		check(not grid.climb.on,"没拉闸不让爬")
		await press(grid,sw,from,"刀闸")
		check(o.off,"刀闸拉开")
		await press(grid,job._pack,job._pack.position+Vector3(0.2,0.3,1.3),"工具包")
		check(job.have,"带上新保险管")
		await press(grid,foot,from,"脚钉")
		check(grid.climb.on,"爬上去了")
		p.touch_keys[KEY_W] = true
		await until(func() -> bool: return grid.climb.h>=grid.RISE-0.05,8)
		p.touch_keys.erase(KEY_W)
		check(p.eye().y>grid.to_global(Vector3(0,6,0)).y,"眼睛跟保险一样高")
		for k in (3 if n==1 else 2):
			await key_e()
		check(job.stage=="合" and not o.burnt,"旧的拔了，新的装上")
		p.touch_keys[KEY_S] = true
		await until(func() -> bool: return not grid.climb.on,8)
		p.touch_keys.erase(KEY_S)
		await press(grid,sw,from,"合刀闸")
		await ended(grid,"换保险")
		check(await until(func() -> bool: return travel.city.outage.w<0.05,3),"灯又亮了")

## 爬着的时候按 E 是看键有没有按下，不走准星
func key_e() -> void:
	p.touch_keys[KEY_E] = true
	await frames(3)
	p.touch_keys.erase(KEY_E)
	await frames(6)

func _瓷瓶() -> void:
	var job = await begin(grid,"瓷瓶")
	await face(grid,grid.balls[0][0],grid.BALL+Vector3(0,0.4,1.7),"瓷瓶")
	p.touch_keys[KEY_E] = true
	await tap(KEY_E)
	await frames(20)
	p.touch_keys.erase(KEY_E)
	check(job.loss>0 and grid.balls[0][2]<0.1,"没挂地线就动手，挨说")
	var hook: Node3D = grid._inner.get_children().filter(func(n): return n is StaticBody3D and n.has_method("prompt") and "接地线" in n.prompt())[0]
	await press(grid,hook,grid.BALL+Vector3(-1.5,0.4,1.8),"接地线")
	check(grid.earthed and grid.earth.visible,"地线挂上了")
	for i in 6: await hold(grid,grid.balls[i][0],grid.BALL+Vector3(i*1.6,0.4,1.7),"擦瓷瓶",func() -> bool: return grid.balls[i][2]>=1)
	await press(grid,hook,grid.BALL+Vector3(-1.5,0.4,1.8),"取地线")
	await ended(grid,"擦瓷瓶")

func _抢修() -> void:
	for n in 3:
		var job = await begin(water,"抢修",n)
		var at: Vector3 = job.at
		check(job.jet.emitting or await until(func() -> bool: return job.jet.emitting,1),"水往上蹿（%s）"%job.twist)
		await hold(water,job.valve.spot,at+Vector3(water.REACH,0.3,1.5),"关阀",func() -> bool: return job.stage=="挖")
		check(await until(func() -> bool: return not job.jet.emitting,1),"水停了")
		for i in 4: await hold(water,job.dirt[i][0],at+Vector3(-0.9+i*0.6,0.3,1.35),"挖第 %d 段"%(i+1),func() -> bool: return job.dirt[i][2]>=1)
		check(await until(func() -> bool: return job.stage=="卸",1),"挖开了")
		for i in 2: await hold(water,job.ends[i][0],at+Vector3((i*2-1)*job.LONG,0.3,1.3),"松螺栓",func() -> bool: return job.ends[i][2]<=0)
		await press(water,job.old_,at+Vector3(0,0.3,1.35),"旧管")
		check(job.stage=="换","旧管拽出来")
		await press(water,job.fresh,at+Vector3(-1.2,0.3,-0.45),"新管")
		check(job.carrying(),"抱起新管")
		await press(water,job.bed,at+Vector3(0,0.3,1.35),"放进沟里")
		check(job.stage=="拧","新管进沟")
		await hold(water,job.ends[0][0],at+Vector3(-job.LONG,0.3,1.3),"拧一头",func() -> bool: return job.ends[0][2]>=0.95)
		if n==0:   # 只拧一头就开阀，另一头会滋水
			await hold(water,job.valve.spot,at+Vector3(water.REACH,0.3,1.5),"试压",func() -> bool: return job.valve.open>0.5)
			check(job.seep[1].emitting and not job.seep[0].emitting and job.loss>0,"没拧的那头滋水")
		await hold(water,job.ends[1][0],at+Vector3(job.LONG,0.3,1.3),"拧另一头",func() -> bool: return job.ends[1][2]>=0.95)
		await hold(water,job.valve.spot,at+Vector3(water.REACH,0.3,1.5),"开阀",func() -> bool: return job.valve.open>=1)
		check(await until(func() -> bool: return job.stage=="填",4),"试压不漏")
		var dirt: Array = job.dirt
		for i in 4: await hold(water,dirt[i][0],at+Vector3(-0.9+i*0.6,0.3,1.35),"填第 %d 段"%(i+1),func() -> bool: return dirt[i][2]<=0)
		await ended(water,"抢修")
		check(water._inner.get_node_or_null("沟")==null or water._inner.get_node("沟").is_queued_for_deletion(),"场面收干净了")

func _反冲() -> void:
	for n in 2:
		var job = await begin(water,"反冲",n)
		var o = job.pool()
		var a: Node3D = o.valves["进水阀"]
		var b: Node3D = o.valves["反冲阀"]
		var by := func(v: Node3D) -> Vector3: return v.position+Vector3(0,-0.7,1.3)
		await hold(water,a.spot,by.call(a),"关进水",func() -> bool: return a.open<=0)
		await hold(water,b.spot,by.call(b),"开反冲",func() -> bool: return b.open>=1)
		check(o.mud>0.7 and o.bubbles.emitting,"黄汤翻上来")
		check(await until(func() -> bool: return o.mud<0.1,25),"冲清了")
		await hold(water,b.spot,by.call(b),"关反冲",func() -> bool: return b.open<=0)
		await hold(water,a.spot,by.call(a),"开进水",func() -> bool: return a.open>=1)
		await ended(water,"冲滤池")
		check(loss<0.01,"顺序对、时候对不扣钱")

func _投药() -> void:
	for n in 2:
		var job = await begin(water,"投药",n)
		var lab: Vector3 = water.LAB
		var spots: Array = water._inner.get_children().filter(func(q): return q is StaticBody3D and q.has_method("prompt"))
		var key: Node3D = spots.filter(func(q): return q.prompt()=="打开搅拌器")[0]
		var ok_: Node3D = spots.filter(func(q): return q.prompt()=="加药泵的按钮")[0]
		await press(water,key,lab+Vector3(1.2,0.4,1.5),"搅拌器")
		check(await until(func() -> bool: return job.state=="挑",12),"矾花沉下去了")
		var clear: Array = range(4).filter(func(i): return water.beakers[i][0].albedo_color.a<0.4)
		check(clear.size()>0 and clear[0]==job.best,"头一杯清的是 %d 毫克"%water.DOSES[job.best])
		var cup: Node3D = spots.filter(func(q): return q.prompt()=="就照这杯，每升 %d 毫克"%water.DOSES[job.best])[0]
		await press(water,cup,lab+Vector3(-1.05+job.best*0.55,0.4,1.4),"烧杯")
		check(job.state=="调","挑对了")
		var goal: float = water.DOSES[job.best]/50.0
		await hold(water,water.pump.spot,lab+Vector3(-0.4,0.4,-1.9),"加药阀",func() -> bool: return water.pump.open>=goal-0.005)
		await press(water,ok_,lab+Vector3(0.25,0.4,-1.9),"按绿钮")
		await ended(water,"投药")

func helper(kind: String, title: String, count := 0, hour := 10.0):
	await clean(works,hour)
	works.help.done.clear()
	works.help.count = count
	var a: Node3D = works.workers[title][0]
	var v: Vector3 = works.workers[title][1]
	var yaw: float = works.workers[title][2]
	await press(works,a.get_meta("spot"),v+Vector3(-sin(yaw),0.3,-cos(yaw))*1.6,title)
	check(await until(func() -> bool: return ui.asks.visible,2),"%s开口请帮忙"%title)
	await tap(KEY_1 if kind!="光伏" else KEY_2)
	await frames(10)
	var job = works.help.piece
	check(job!=null and works.help.kind==kind,"接下「%s」"%kind)
	return job

func paid(title: String, cash: int) -> void:
	await until(func() -> bool: return works.help.piece==null,4)
	check(works.help.piece==null and p.life.data.cash>cash,"%s干完，当面给 ¥%d"%[title,p.life.data.cash-cash])

func _光伏() -> void:
	var cash: int = p.life.data.cash
	var job = await helper("光伏","郝工")
	if job==null: return
	var before: String = works.watts.text
	for i in works.PANELS: await hold(works,works.panels[i][0],works._panel_at(i)*Vector3(1,0,1)+Vector3(0,0.4,1.9),"擦第 %d 块"%(i+1),func() -> bool: return works.panels[i][2]>=1)
	await paid("擦光伏板",cash)
	check(works.watts.text!=before,"电表涨了：%s → %s"%[before.get_slice("\n",0),works.watts.text.get_slice("\n",0)])

func _风机() -> void:
	var cash: int = p.life.data.cash
	var foot: Node3D
	await clean(works)
	for n in works._inner.get_children(): if n is StaticBody3D and n.has_method("prompt") and "爬上风机" in n.prompt(): foot = n
	await press(works,foot,works.MILL+Vector3(0,0.4,3.0),"梯子")
	check(not works.climb.on,"叶片转着不让上")
	var job = await helper("风机","郝工")
	if job==null: return
	check(await until(func() -> bool: return works.spin<=0.01,6),"叶子刹住了")
	await press(works,foot,works.MILL+Vector3(0,0.4,3.0),"梯子")
	check(works.climb.on,"抓住梯子")
	p.touch_keys[KEY_W] = true
	check(await until(func() -> bool: return not works.climb.on,30),"爬到顶")
	p.touch_keys.erase(KEY_W)
	await frames(30)
	check(absf(works.to_local(p.global_position).y-works.TOP)<0.3,"站在平台上（%.1f 米高）"%works.to_local(p.global_position).y)
	for i in 4:
		var sp: Node3D = works.bolts[i][0]
		var out: Vector3 = (sp.global_position-works.to_global(works.MILL))*Vector3(1,0,1)
		var from: Vector3 = works.to_local(works.to_global(works.MILL)+out.normalized()*2.55)
		from.y = works.TOP+0.1
		await hold(works,sp,from,"第 %d 颗螺栓"%(i+1),func() -> bool: return job.tight[i]>=1)
	await stand(works,works.MILL+Vector3(0,works.TOP+0.1,2.6))
	var top: Node3D
	for n in works._inner.get_children(): if n is StaticBody3D and n.has_method("prompt") and n.prompt()=="顺梯子下去": top = n
	await press(works,top,works.MILL+Vector3(0.0,works.TOP+0.1,2.6),"顶上的梯子")
	check(works.climb.on,"倒着下来")
	p.touch_keys[KEY_S] = true
	check(await until(func() -> bool: return not works.climb.on,30),"下到地上")
	p.touch_keys.erase(KEY_S)
	await paid("紧螺栓",cash)
	check(await until(func() -> bool: return works.spin>0.3,6),"叶子又转了")

func _测温() -> void:
	var cash: int = p.life.data.cash
	var job = await helper("测温","田师傅")
	if job==null: return
	var spots: Array = works._inner.get_children().filter(func(q): return q is StaticBody3D and q.has_method("prompt"))
	for i in 4:
		var h = works.homes[i]
		var read: Node3D = spots.filter(func(q): return "量量" in q.prompt() and absf(q.position.x-h.o.x-2.75)<0.1)[0]
		var from: Vector3 = h.o+Vector3(2.75,0.4,-1.8)
		await press(works,read,from,"温度计")
		if i==job.cold:
			check(not job.seen[i],"%s家片子有气，先不记"%works.help.TITLES[i])
			await hold(works,h.tap.spot,h.o+Vector3(3.84,0.4,-1.6),"开放气阀",func() -> bool: return h.tap.open>=1)
			check(await until(func() -> bool: return not h.air,12),"气放完了")
			await hold(works,h.tap.spot,h.o+Vector3(3.84,0.4,-1.6),"关放气阀",func() -> bool: return h.tap.open<=0)
			await press(works,read,from,"温度计")
		elif i==job.open_:
			check(not job.seen[i],"窗户敞着，先不记")
			var win: Node3D = spots.filter(func(q): return q.prompt()=="关上窗户")[0]
			await press(works,win,h.o+Vector3(4.9,0.4,-1.5),"窗户")
			check(not h.window,"关上窗")
			await press(works,read,from,"温度计")
		check(job.seen[i],"%s家记上了"%works.help.TITLES[i])
	check(job.stage=="调","回换热站")
	await hold(works,works.main_.spot,works.main_.position+Vector3(0,-1,1.4),"供水总阀",func() -> bool: return works.supply.good())
	await paid("挨家测温",cash)
	ui.day_night.date = DayNight.day_of(2026,7,1)
	works.help.talk("田师傅")
	await frames(5)
	check(not ui.asks.visible and works.help.piece==null,"夏天不派测温")
	ui.day_night.date = DayNight.day_of(2026,11,20)

func _查气() -> void:
	for n in 2:
		var cash: int = p.life.data.cash
		var job = await helper("查气","祝姐",n)
		if job==null: return
		var stages: Dictionary = job.stage
		for i: int in job.homes.duplicate():
			var h = works.homes[i]
			var by := func(q: Node3D) -> Vector3: return Vector3(q.position.x,0.4,h.o.z-works.DEEP+1.35)
			var leak: int = h.leak
			for k in 3:
				if stages[i]=="好": break
				var sp: Node3D = h.bubbles[k][0]
				await hold(works,sp,by.call(sp),"接头 %d 抹肥皂水"%k,func() -> bool: return h.foam[k]>=1 or stages[i]=="好")
				await frames(3)
				if k==leak:
					check(h.bubbles[k][1].all(func(b): return b.visible) and stages[i]=="关","漏的那处鼓泡")
					break
			if leak>=0:
				check(stages[i]=="关","查出漏点")
				await hold(works,h.gas.spot,by.call(h.gas),"关灶前阀",func() -> bool: return h.gas.open<=0)
				await frames(3)
				var sp: Node3D = h.bubbles[leak][0]
				await hold(works,sp,by.call(sp),"换垫圈",func() -> bool: return stages[i]=="复")
				await hold(works,h.gas.spot,by.call(h.gas),"开灶前阀",func() -> bool: return h.gas.open>=1)
				for k in 3:
					sp = h.bubbles[k][0]
					await hold(works,sp,by.call(sp),"再抹 %d"%k,func() -> bool: return h.foam[k]>=1 or stages[i]=="好")
			await frames(3)
			check(stages[i]=="好","%s家查好了"%works.help.TITLES[i])
		await paid("查灶",cash)

func _走开() -> void:
	var job = await begin(water,"抢修",0)
	check(job!=null,"正抢修着")
	await stand(water,Vector3(-60,0.4,-70))
	check(await until(func() -> bool: return water.post.piece==null,60),"走远了，活归同事")
	check(water._inner.get_node_or_null("沟")==null,"沟填平了")
	job = await begin(grid,"跳闸",0)
	grid.post.leave()
	check(await until(func() -> bool: return travel.city.outage.w<0.05,4),"撂下跳闸，灯照样由同事送上")
	job = await begin(grid,"保险",0)
	job.switch()
	job.have = true
	grid._up(job.pole)
	await frames(10)
	check(grid.climb.on,"在杆子上")
	grid.post.leave()
	await frames(5)
	check(not grid.climb.on and not p.held,"下班就松手，人没卡住")
	job = await helper("风机","郝工")
	await stand(works,Vector3(350,0.4,0))
	check(works.help.piece==null and not works.braked,"撂下风机的活，闸也松了")

func _存档() -> void:
	var job = await begin(water,"抢修",0)
	water.post.row(true).owed = 65
	var saved: Dictionary = p.life.data.duplicate(true)
	water.post.row(true).owed = 0
	p.life.restore({"life":saved})
	await frames(5)
	check(not water.post.duty and water.post.piece==null and not is_instance_valid(job),"读档时工服脱下、活作罢")
	check(water.post.row().on and water.post.row().owed==65,"读档恢复录用和欠薪")
	await clean(grid)
	hire(grid)
	grid.post.row(true).owed = 40
	var book = load("res://脚本/行业账.gd")
	check(book.valid(p.life.data.trade),"账是合规的")
	grid.post.leave()
	await press(grid,grid.chief.actor.get_meta("spot"),grid.HOUSE+Vector3(4,0.4,-4.3),"佟所长")
	var cash: int = p.life.data.cash
	check(await until(func() -> bool: return p.life.data.cash==cash+40 and grid.post.row().owed==0,4),"当面领到现钱")
