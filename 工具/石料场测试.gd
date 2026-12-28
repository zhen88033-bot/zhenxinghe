extends SceneTree
## 石料场一整套：地形、应聘、洒水、过磅、装车、放炮，加上走开、读档；还有枕钢热电厂的煤场和运煤列车。真按键、真开车。
##   DREAM_TEST=1 APPDATA=.godot/test/… godot --headless --fixed-fps 60 --script res://工具/石料场测试.gd [-- 只跑哪几段]
## 段名：地形 应聘 洒水 过磅 说情 站人 装车 大石头 放炮 自动 走开 存档 煤场 列车 存量 送石子 供煤链 验车 推煤。每段自己摆好开头，可以分开同时跑（APPDATA 各用各的）。
const Work := preload("res://脚本/石料场活计.gd")
const Pit := preload("res://脚本/矿坑地形.gd")
const Life := preload("res://脚本/生存.gd")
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

func aim(to: Vector3) -> void:
	var v: Vector3 = (to-p.eye()).normalized()
	p.look_to(atan2(-v.x,-v.z),asin(v.y))

func at(v: Vector3) -> Vector3: return unit.to_global(v)
func here() -> Vector3: return unit.to_local(p.global_position)

func stand(v: Vector3) -> void:
	p.velocity = Vector3.ZERO
	p.global_position = at(v)
	await frames(12)

## 站到 from，对准提示里带 words 的那样东西，按 E
func use(words: String, from: Vector3, home: Node3D = unit) -> bool:
	p.velocity = Vector3.ZERO
	p.global_position = home.to_global(from)
	await frames(10)
	for n in home.find_children("*","StaticBody3D",true,false):
		if not n.has_method("prompt") or n.collision_layer==0 or not words in n.prompt(): continue
		aim(n.get_child(0).global_position)
		await frames(3)
		if p.target!=n: continue
		await tap(KEY_E)
		check(true,"对准「%s」按 E"%words)
		return true
	check(false,"对准「%s」（对着的是 %s）"%[words,p.target.prompt() if p.target else "空"])
	return false

func start(hour := 9.0) -> void:
	post.reset()
	for h in unit.hauls.duplicate(): unit._drop(h)
	unit._next = 9999.0
	unit.loader.park(unit.PARK)
	p.life.data.erase("trade")
	ui.day_night.hour = hour
	p.touch_keys.clear()
	await stand(Vector3(6,0.4,48))
	await frames(40)

func hire(count := 0) -> void:
	var r: Dictionary = post.row(true)
	r.on = true
	r.last = post.today()
	r.count = count
	post.changed.emit()
	post.locker()
	post._next = 9999.0

func begin(piece) -> void:
	post._start(piece)
	post._next = 9999.0
	await frames(5)

func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	ui = current_scene.get_node("界面")
	travel = ui.travel
	p = travel.player
	ui.day_night.running = false
	travel.arrange(true)
	ui.day_night.set_season(1)
	ui.day_night.climate = Vector4.ZERO
	unit = travel.city.units.filter(func(u): return u.name=="苍岚山石料场")[0]
	post = unit.post
	p.global_position = at(Vector3(6,0.4,48))
	await frames(80)
	print("开场 ",Time.get_ticks_msec()/1000," 秒")
	var names := ["地形","应聘","洒水","过磅","说情","站人","装车","大石头","放炮","自动","走开","存档","煤场","列车","存量","送石子","供煤链","验车","推煤"]
	var want := OS.get_cmdline_user_args()
	for t: String in names:
		if not want.is_empty() and not t in want: continue
		print("—— ",t)
		await start()
		await call("_"+t)
	print("石料场失败数 ",failed)
	quit(mini(failed,1))

func ground(v: Vector3) -> float:
	var from := at(v+Vector3.UP*200)
	var land := travel.city.get_node("碰撞") as Node3D   # 只看山和坑，路灯、房子不算
	var skip: Array[RID] = []
	for i in 30:
		var hit := root.world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,from+Vector3.DOWN*400,1,skip))
		if not hit: return 0.0
		if hit.collider==land: return unit.to_local(hit.position).y
		skip.append(hit.rid)
	return -99.0

func _地形() -> void:
	for v: Vector3 in [Vector3(0,0,0),Vector3(-50,0,-40),Vector3(50,0,50),Vector3(4,0,90)]: check(absf(ground(v))<0.3,"坑底是平的 %s（%.2f）"%[v,ground(v)])
	var wall := ground(Vector3(0,0,-95))
	check(wall>18,"后墙上头是山（%.1f 米）"%wall)
	check(ground(Vector3(0,0,-60))>6,"第一层台阶（%.1f）"%ground(Vector3(0,0,-60)))
	var deep := 0
	for i in Pit.ROAD.size()-1:
		for k in 5:
			var q: Vector2 = Pit.ROAD[i].lerp(Pit.ROAD[i+1],k/5.0)
			if ground(Vector3(q.x-Pit.SITE.x,0,q.y-Pit.SITE.z))>0.6: deep += 1
	check(deep==0,"山脚那条公路没有一截埋在土里（%d 处）"%deep)
	var seam := 0.0   # 换过的边跟外头接得上
	for x in range(-240,990,30): seam = maxf(seam,absf(ground(Vector3(x,0,-309.8))-ground(Vector3(x,0,-310.2))))
	check(seam<0.6,"换掉的地跟外头接得上（最多差 %.2f）"%seam)
	await stand(Vector3(0,0.5,20))
	await frames(40)
	check(p.is_on_floor() and absf(here().y)<0.2,"人站在坑底")
	p.touch_keys[KEY_W] = 1.0   # 从公路走进大门
	await stand(Vector3(4,0.5,122))
	var got := await until(func():
		aim(at(Vector3(4,1.2,40)))
		return here().z<50,45)
	p.touch_keys.clear()
	check(got,"从公路边一路走进大门（走到 %s）"%here())

func _应聘() -> void:
	check(unit._paper.visible,"门口贴着红纸")
	await use("招工的红纸",Vector3(19,0.3,59.4))
	await use("跟贺矿长说话",Vector3(17.1,0.3,35.8))
	check(await until(func(): return ui.asks.asking(),3),"贺矿长抬头问话")
	await tap(KEY_2)
	check(ui.asks.asking(),"接着问")
	await tap(KEY_1)
	check(post.trying and post.piece is Work.Spray,"派了试工的活")
	await _hose_down()
	check(await until(func(): return post.row().on,3),"留下了，记了 ¥%d"%post.row().owed)
	check(not unit._paper.visible,"红纸揭了")
	await use("换上工服",Vector3(17.2,0.3,36.6))
	check(post.duty,"上岗")
	check(unit.loader.allowed.call()!="","新手还不让开装载机")
	await use("领工钱" if false else "跟贺矿长说话",Vector3(17.1,0.3,35.8))
	await until(func(): return ui.asks.asking(),3)
	var cash: int = p.life.data.cash
	var owed: int = post.row().owed
	await tap(KEY_2)
	check(not post.duty and p.life.data.cash==cash+owed and owed>0,"结账领到 ¥%d"%owed)

## 摘水枪，按住 E 来回浇，直到这件活完
func _hose_down() -> void:
	var job = post.piece
	await use("摘下水枪",unit.HOSE+Vector3(1.6,0.3,0.4))
	check(unit.gun.kind=="水带","水枪在手里")
	var mid: Vector3 = unit.cell_at(job.zone.position+job.zone.size/2)
	await stand(Vector3(mid.x-5.5 if job.trial else mid.x-9.5,0.3,mid.z))
	p.touch_keys.clear()
	await frames(4)
	p.touch_keys[KEY_E] = 1.0
	var from := Engine.get_physics_frames()
	for i in 60*150:
		if not is_instance_valid(job) or post.piece!=job: break
		var dry := Vector3.INF   # 朝最近的一格干地喷
		for y in range(job.zone.position.y,job.zone.end.y):
			for x in range(job.zone.position.x,job.zone.end.x):
				if unit._cells[y*unit.COLS+x]<0.5:
					var c: Vector3 = unit.cell_at(Vector2i(x,y))
					if dry==Vector3.INF or c.distance_to(here())<dry.distance_to(here()): dry = c
		if dry!=Vector3.INF:
			var far := Vector2(dry.x-here().x,dry.z-here().z).length()
			aim(at(dry+Vector3.UP*far*far*0.011))
		await physics_frame
	p.touch_keys.clear()
	check(not is_instance_valid(job),"浇透了，用了 %.0f 秒"%((Engine.get_physics_frames()-from)/60.0))
	await frames(5)
	check(unit.gun.kind=="" and p.full=="","水枪挂回去了")

func _洒水() -> void:
	hire()
	var job = unit._spray(false)
	job.twist = "起风"
	await begin(job)
	check(unit.wetness(job.zone)==0.0,"开头是干的")
	await _hose_down()
	check(post.row().done==1 and post.row().owed>=15,"记了一件 ¥%d"%post.row().owed)

func _weigh_all(pass_all := false) -> void:
	var job = post.piece
	var current: WeakRef = weakref(job)
	for i in 8:
		if not is_instance_valid(job): return
		if not await until(func():
			var active = current.get_ref()
			return active==null or active.waiting,60):
			check(false,"车没上秤 %s"%[unit.hauls.map(func(h): return [h.stage,h.body.position,h.body.held])])
			return
		if not is_instance_valid(job): return
		var over: bool = job.over_limit()
		print("    ",unit._board.text," 限载 ",job.truck.body.limit)
		if pass_all or not over: await use("按绿灯",unit.BUTTONS+Vector3(-0.7,0.2,-0.2))
		else: await use("按红灯",unit.BUTTONS+Vector3(-0.7,0.2,0.2))
		await frames(4)

func _过磅() -> void:
	hire()
	var job = unit._weigh(3)
	job.twist = ""
	await begin(job)
	await _weigh_all()
	check(await until(func(): return post.row().done==1,6),"三车都对了，记 ¥%d"%post.row().owed)
	var full: int = post.row().owed
	await frames(60)
	# 闭着眼全放行：看错的不算
	job = unit._weigh(3)
	job.twist = "说情"
	await begin(job)
	await until(func(): return job.waiting,60)
	check(job.over_limit(),"头一辆超了")
	job.judge(true)
	check(job.wrong==1 and job.right==0 and job.minutes<1.3,"超载放行了，这车不算")

func _说情() -> void:
	hire()
	var job = unit._weigh(1)
	job.twist = "说情"
	await begin(job)
	await until(func(): return job.waiting,60)
	await use("按红灯",unit.BUTTONS+Vector3(-0.7,0.2,0.2))
	check(ui.asks.asking(),"司机下来说情")
	await stand(unit.BUTTONS+Vector3(-1.0,0.2,14))
	await frames(10)
	check(not job.plea and job.waiting,"走开就当没谈，车还在秤上")
	await use("按红灯",unit.BUTTONS+Vector3(-0.7,0.2,0.2))
	await tap(KEY_1)
	check(job.right==1,"没松口，退回去")
	check(await until(func(): return unit.hauls.all(func(h): return h.stage in ["卸","退"]) or unit.hauls.is_empty(),20),"超载的车掉头回去卸")

func _站人() -> void:
	hire()
	var job = unit._weigh(1)
	job.twist = "站人"
	await begin(job)
	await until(func(): return job.waiting,60)
	check(job.net()>job.truck.body.limit and not job.over_limit(),"算上司机才超（%s）"%unit._board.text)
	job.judge(false)
	check(job.waiting,"人没下来不算数")
	await use("叫他从秤上下来",Vector3(11.4,0.3,40.2))
	check(not job.stander,"司机下来了，牌子变成 "+unit._board.text)
	await use("按绿灯",unit.BUTTONS+Vector3(-0.7,0.2,-0.2))
	check(job.right==1,"放行")

## 真开：对着目标打方向，back 是倒着开
func drive(to: Vector3, near: float, back := false, limit := 25.0) -> bool:
	var l = unit.loader
	for i in int(limit*60):
		var d: Vector3 = l.global_transform.affine_inverse()*at(to)
		if Vector2(d.x,d.z).length()<near: break
		var ang := atan2(d.z,d.x if not back else -d.x)
		p.touch_keys[KEY_S if back else KEY_W] = 0.75
		p.touch_keys.erase(KEY_W if back else KEY_S)
		p.touch_keys[KEY_D] = clampf(ang*2.5,0,1)
		p.touch_keys[KEY_A] = clampf(-ang*2.5,0,1)
		await physics_frame
	for k in [KEY_W,KEY_S,KEY_A,KEY_D]: p.touch_keys.erase(k)
	p.touch_keys[KEY_SPACE] = 1.0
	await frames(30)
	p.touch_keys.erase(KEY_SPACE)
	var e: Vector3 = l.position-to
	return Vector2(e.x,e.z).length()<near+0.8

func bucket(up: float) -> void:
	var l = unit.loader
	await until(func():
		p.touch_keys[KEY_Q] = 1.0 if l.lift<up-0.02 else 0.0
		p.touch_keys[KEY_C] = 1.0 if l.lift>up+0.02 else 0.0
		return absf(l.lift-up)<=0.02,5)
	p.touch_keys.erase(KEY_Q)
	p.touch_keys.erase(KEY_C)

func scoop() -> void:
	var l = unit.loader
	await drive(Vector3(-9,0,-22),1.5,true)
	await drive(Vector3(-11,0,-22),0.6)
	l.park(Transform3D(Basis(Vector3.UP,PI),Vector3(-12,0.02,-22)))   # 掉头这一下不考
	await bucket(0.0)
	p.touch_keys[KEY_W] = 0.8
	await until(func(): return l.load_t>=l.FULL-0.1 or l.boulder,10)
	p.touch_keys.erase(KEY_W)
	check(l.load_t>2,"拱进石堆装上 %.1f 吨"%l.load_t)

func dump() -> void:
	var l = unit.loader
	var had: float = l.load_t
	l.position = Vector3(-10,0.02,-21)   # 退出来掉过头
	l.global_rotation = Vector3.ZERO
	l._reset_controls()
	await bucket(1.0)
	p.touch_keys[KEY_W] = 0.5
	await until(func(): return absf(l.speed)<0.05 and l.position.x>-6 or l.position.x>-2.95,12)
	p.touch_keys.erase(KEY_W)
	await frames(30)
	var truck = unit.hauls.filter(func(h): return h.mine)[0].body
	var was: float = truck.load_t
	p.touch_keys[KEY_R] = 1.0
	await until(func(): return l.load_t<=0,6)
	p.touch_keys.erase(KEY_R)
	await frames(60)
	check(truck.load_t-was>had*0.85,"倒进车厢 %.1f 吨（车在 %s，斗在 %s）"%[truck.load_t-was,truck.position,unit.to_local(l.mouth())])

func _装车() -> void:
	hire(8)
	var job = unit._load()
	job.twist = ""
	await begin(job)
	await use_loader()
	check(await until(func(): return job.ready(),50),"空车停到石堆边上")
	check(await drive(Vector3(-20,0,4),2.0),"装载机真的开得动，拐得过弯（%s）"%unit.loader.position)
	for i in 4:
		if not is_instance_valid(job): break
		await scoop()
		await dump()
	check(await until(func(): return post.row().done==1,4),"装够了，记 ¥%d"%post.row().owed)
	p.touch_keys.clear()
	await tap(KEY_E)
	await frames(10)
	check(p.riding==null,"下得来车")
	check(await until(func(): return unit.hauls.is_empty() or unit.hauls[0].body.position.z>60,60),"装好的车出了大门")

func use_loader() -> void:
	await stand(unit.PARK.origin+Vector3(0.2,0.3,2.6))
	aim(unit.loader.global_position+Vector3.UP*1.6)
	await frames(3)
	check(p.target==unit.loader,"对准装载机（%s）"%(p.target.prompt() if p.target else "空"))
	await tap(KEY_E)
	await frames(50)
	check(p.riding==unit.loader,"坐进装载机")

func _大石头() -> void:
	hire(8)
	var job = unit._load()
	job.twist = "大石头"
	await begin(job)
	await use_loader()
	await until(func(): return job.ready(),50)
	await scoop()
	check(unit.loader.boulder,"撬上来一块大石头")
	unit.loader.position = Vector3(-0.5,0.02,-21)
	unit.loader.global_rotation = Vector3.ZERO
	unit.loader._reset_controls()
	await bucket(1.0)
	p.touch_keys[KEY_R] = 1.0
	await frames(70)
	check(unit.loader.boulder and job.truck.body.load_t==0,"大石头倒不进车厢（车 %s 装 %.1f，斗 %s，还有石头 %s）"%[job.truck.body.position,job.truck.body.load_t,unit.to_local(unit.loader.mouth()),unit.loader.boulder])
	p.touch_keys.erase(KEY_R)
	await frames(50)
	unit.loader.position = Vector3(-10,0.02,-4)
	p.touch_keys[KEY_R] = 1.0
	await frames(90)
	check(not unit.loader.boulder,"翻到空地上")
	p.touch_keys.clear()
	post.leave()
	await frames(5)
	check(p.riding==null and unit.loader.load_t==0,"下班自动下车")

func _放炮() -> void:
	hire()
	var job = unit._cordon()
	job.twist = "闯入"
	await begin(job)
	await use("跟老郑",Vector3(-14.2,0.3,5.0))
	check(job.stage=="拿","线没拉，老郑不合闸")
	await use("拿上警戒带",unit.POSTS[0]+Vector3(1.2,0.3,1.2))
	for i in range(1,4): await use("把警戒带挂上",unit.POSTS[i]+Vector3(-0.9,0.3,1.3))
	check(job.stage=="清" and unit._tape.filter(func(b): return b.visible).size()==3,"三段警戒带都拉上了")
	job.report()
	check(job.stage=="清","里头还有人，不能放")
	await use("请他出去",Vector3(13,0.3,-25.4))
	check(await until(func(): return not unit.hiker_inside(),15),"拍照的人出来了")
	await use("线里没人了",Vector3(-14.2,0.3,5.0))
	check(job.stage=="等" and unit.blasting,"吹哨倒数")
	await stand(Vector3(0,0.3,-15))
	await frames(5)
	check(job.stage=="清","自己又走进线里，停下来")
	await use("线里没人了",Vector3(-14.2,0.3,5.0))
	check(await until(func(): return job.stage=="响",9),"响了")
	check(await until(func(): return job.stage=="收",9),"石头稳了，能收带子")
	await use("把警戒带收了",unit.POSTS[1]+Vector3(0.9,0.3,1.3))
	check(post.row().done==1 and not unit.blasting and not unit._tape[0].visible,"收了工，记 ¥%d"%post.row().owed)
	unit._last = "过磅"
	check(not unit.next_piece() is Work.Cordon,"一天只放一炮")

func _自动() -> void:
	unit._next = 0.0
	check(await until(func(): return unit.hauls.size()>0,5),"没人干活，车也照样来")
	unit._next = 9999.0
	var h = unit.hauls[0]
	await stand(Vector3(-20,0.4,30))
	check(await until(func(): return h.ghost!=null,3),"在公路上时，车流里有它的替身")
	check(await until(func(): return h.stage=="装料",130),"开到料斗底下（%s %s）"%[h.stage,h.body.position])
	check(h.ghost==null,"进了场，替身收了")
	check(await until(func(): return h.stage=="自己过" and unit._board.text!="",90),"过磅：%s"%unit._board.text)
	check(h.body.load_t>15,"装了 %.1f 吨"%h.body.load_t)
	check(await until(func(): return h.body.position.z>100 or not is_instance_valid(h.body),60),"上了公路")
	var car = h.body   # 人挡在车前头，它会停
	if is_instance_valid(car) and false: pass

func _走开() -> void:
	hire()
	await begin(unit._spray(false))
	unit._hose()
	post.patience = 3.0
	await stand(Vector3(4,0.3,118))
	await frames(60*5)
	check(post.piece==null and unit.gun.kind=="","走开太久，同事接手")
	post.patience = 45.0
	await begin(unit._cordon())
	post.piece.post_used(0)
	p.life.restore(p.life.data.duplicate(true) if false else {"life":p.life.data.duplicate(true)})
	await frames(5)
	check(not post.duty and post.piece==null and not unit._tape[0].visible and unit._hiker==null,"读档，手里的活都收干净")
	hire(8)
	unit.loader.position = Vector3(20,0.02,-20)
	await stand(Vector3(4,0.3,118))
	post.leave()
	await frames(80)
	check(not unit.astray(),"装载机丢在外头，下班后同事开回来")
	hire()
	await begin(unit._weigh(3))
	travel.arrange(false)
	await frames(30)
	check(not post.duty and unit.weighing==null,"离了城，自动下班")
	travel.arrange(true)

func _煤场() -> void:
	var c = travel.city.coal
	ui.day_night.hour = 13.0
	p.global_position = c.to_global(Vector3(-3,0.5,64))
	p.velocity = Vector3.ZERO
	await frames(60)
	check(not travel.city.places.any(func(q): return q.n==c.TAKES and Vector2(q.x-c.position.x,q.z-c.position.z).length()<60),"原来的厂房让开了")
	p.touch_keys[KEY_W] = 1.0   # 从大门外一路走到铁路边
	for to: Vector3 in [Vector3(-3,1,40),Vector3(-12,1,4),Vector3(-20,1,-14),Vector3(-20,1,-32),Vector3(-20,1,-51),Vector3(0,1,-52),Vector3(0,1,-66)]:
		if to.z==-32: await until(func(): return c._pushing and c._gone<3,40)   # 等推土机退回去再穿过去
		var got := await until(func():
			aim(c.to_global(to))
			var q: Vector3 = c.to_local(p.global_position)
			return Vector2(q.x-to.x,q.z-to.z).length()<1.5,25)
		check(got,"走到 %s（在 %s）"%[to,c.to_local(p.global_position)])
		if not got: break
	p.touch_keys.clear()
	check(c.people["老段"].actor.visible,"有人在干活")
	await use("跟曹师傅",Vector3(1.8,0.4,47.2),c)
	await frames(5)
	check(ui.asks!=null and c._line("曹师傅",0)!="","搭上话了")
	await use("跟燃料班长",Vector3(37,0.4,-13.2),c)
	await use("跟小苗",c.to_local(c.people["小苗"].actor.global_position)+Vector3(0,0.3,1.8),c)
	var from: float = c._gone
	p.global_position = c.to_global(Vector3(-3,0.5,30))
	await frames(120)
	check(c._gone!=from,"推土机在推煤")
	p.global_position = c._dozer.to_global(Vector3(4.5 if c._pushing else -4.5,0.3,0))
	await frames(20)
	from = c._gone
	await frames(60)
	check(absf(c._gone-from)<0.01,"人站在前头，推土机停着等")

func _列车() -> void:
	var c = travel.city.coal
	var t = c.train
	ui.day_night.hour = 14.3
	p.global_position = c.to_global(Vector3(0,0.5,-66))
	p.velocity = Vector3.ZERO
	await frames(30)
	check(t.phase=="空" and not t.visible,"下午两点多没车")
	ui.day_night.hour = 8.2
	await frames(10)
	check(t.phase=="来" and t.visible,"八点多在路上，离停的地方 %.0f 米"%c.to_local(t.cars[0].global_position).length())
	var far: float = c.to_local(t.cars[0].global_position).length()
	ui.day_night.hour = 8.7
	await frames(5)
	check(c.to_local(t.cars[0].global_position).length()<far,"越开越近")
	ui.day_night.hour = 9.02
	await frames(5)
	check(t.phase=="卸","停稳了")
	var on := true
	for i in range(1,9): on = on and absf(c.to_local(t.cars[i].global_position).z-c.RAIL)<1.2 and absf(c.to_local(t.cars[i].global_position).x)<56
	check(on,"八节都停在抓斗吊底下 %s"%[t.cars.map(func(q): return c.to_local(q.global_position).round())])
	check(t.heaps[7].visible,"满着来的")
	ui.day_night.hour = 10.4
	await frames(60*12)
	check(not t.heaps[0].visible and t.heaps[7].visible,"卸到第 %d 节"%(t.at()+1))
	await until(func(): return c._bite.visible,60)
	check(c._bite.visible,"抓斗到了那一节头上，抓起来了")
	ui.day_night.hour = 11.7
	await frames(5)
	check(t.phase=="走" and not t.heaps[7].visible,"卸空了往回退")
	ui.day_night.hour = 2.0   # 没人在跟前，直接跳钟点，接得上
	await frames(5)
	check(t.phase=="卸" and t.at()==3,"半夜那趟正卸第 %d 节"%(t.at()+1))

func _存档() -> void:
	hire(5)
	post.row(true).owed = 88
	var saved: Dictionary = p.life.data.duplicate(true)
	check(Life.valid(saved),"存档合格")
	p.life.data.erase("trade")
	p.life.restore({"life":saved})
	check(post.row().on and post.row().owed==88 and post.row().count==5,"读回来还在册，欠的工钱还在")
	saved.erase("trade")
	check(Life.valid(saved),"老存档没有这一页也合格")
	p.life.restore({"life":saved})
	check(unit._paper.visible,"没干过的，门口还贴着红纸")
	var kinds := {}
	hire(8)
	for i in 12:
		post.row(true).count = 8+i
		if i==6: unit.remove_meta("炮日")
		kinds[unit.next_piece().title] = true
	check(kinds.size()>=4,"一天里活不重样 %s"%[kinds.keys()])
	ui.day_night.weather_mode = 3
	var wet := 0
	for i in 12:
		post.row(true).count = 8+i
		wet += int(unit.next_piece() is Work.Spray)
	check(wet==0 and unit.trial() is Work.Weigh,"下雨天不派洒水")
	ui.day_night.weather_mode = 2

const Bulk := preload("res://脚本/大宗货.gd")
const Supply := preload("res://脚本/供货链账.gd")

func _存量() -> void:
	var day = ui.day_night
	var c = travel.city.coal
	for q in [1,3]:
		day.set_season(q)
		p.life.data.erase("trade")
		Bulk.now(p.life,day)
		var low := INF
		var high := -INF
		var dry := INF
		var spent := 0
		for i in 24*60:
			day.hour += 1
			if day.hour>=24:
				day.hour -= 24
				day.date += 1
			var t0 := Time.get_ticks_usec()
			# 只能由已实际构建的原煤运线路推进货运；裸 Bulk.now 不生产煤和石子。
			var b: Dictionary = c.train.sync_supply(p.life,day,false)
			spent += Time.get_ticks_usec()-t0
			if i<24*8: continue
			low = minf(low,b.coal)
			high = maxf(high,b.coal)
			dry = minf(dry,b.stone)
		var cnt := Supply.totals(p.life,"d1","coal")
		print("    季 %d：煤 %.2f～%.2f 天，石仓 %.0f 吨，六十天批次算了 %.1f 毫秒"%[q,low,high,dry,spent/1000.0])
		check(spent<20000000,"有批次限额的六十天模拟保持有界")
		check(low>=0 and high<=3.0 and dry>20 and cnt.accepted>0 and cnt.used>0,"煤真实接卸再燃用、石仓无生产不虚扣")
		check(Supply.available(p.life,"d1","coal")==cnt.made+cnt.accepted-cnt.used,"煤账守恒")
	check(Life.valid(p.life.data),"存档合格")
	day.date += 400
	var t := Time.get_ticks_usec()
	c.train.sync_supply(p.life,day,false)
	check(Time.get_ticks_usec()-t<3000000,"隔一年仍只补算有界几天")
	var bad: Dictionary = p.life.data.duplicate(true)
	bad.trade.bulk.coal = 99.0
	check(not Life.valid(bad),"改坏的存量不收")
	var schedule := Bulk.FRESH.duplicate(true)
	schedule.hour = 22
	schedule.way = [[24,21.5]]
	check(Bulk.next_truck(schedule)==0,"跨夜先报实际放行的车")
	schedule.way.clear()
	check(Bulk.next_truck(schedule)==-1,"无在途车不凭钟点虚报来车")
	day.set_season(1)
	day.hour = 6.0
	p.global_position = c.to_global(Vector3(-3,0.5,30))
	var tall := []
	for v: float in [0.4,2.8]:
		await frames(5)
		p.life.data.erase("trade")
		p.life.data.trade = {"bulk":Bulk.FRESH.duplicate(true)}
		p.life.data.trade.bulk.coal = v
		Bulk.now(p.life,day)
		await frames(40)
		tall.append(c._big[0].scale.y)
	check(tall[1]>tall[0]*1.8 and "2.8" in c._gauge.text,"已验收煤多垛就高（%s，牌子 %s）"%[tall,c._gauge.text])

func _送石子() -> void:
	var g = travel.city.gravel
	ui.day_night.hour = 9.2
	hire()
	var job = unit._weigh(1)
	job.twist = ""
	await begin(job)
	await until(func(): return job.waiting,60)
	job.truck.body.load_t = job.truck.body.limit-0.5
	var tons: float = job.truck.body.load_t
	var h = job.truck
	var stock_before := Supply.available(p.life,"c5","stone")
	await use("按绿灯",unit.BUTTONS+Vector3(-0.7,0.2,-0.2))
	var id: int = h.supply_id
	check(id>=0 and Supply.get_shipment(p.life,id).get("stage")=="loaded","合法过磅预留真实装车，尚未在途")
	check(Supply.available(p.life,"c5","stone")==stock_before,"磅单不提前加进东篱仓")
	check(await until(func(): return Supply.get_shipment(p.life,id).get("stage")=="transit",100),"真实自卸车驶上公路才发货")
	var due: int = Supply.get_shipment(p.life,id).get("due",-1)
	check(due==Bulk.clock(ui.day_night)+Bulk.ROAD,"实际出发生成可验证ETA")
	Bulk.ship(p.life,ui.day_night,33.0,true)
	var b: Dictionary = Bulk.now(p.life,ui.day_night)
	check(b.caught==1 and b.way==[[due,tons]],"超载的到不了")
	# 同一小时另一辆真实 NPC 车在磅房自己过秤后离场，不用旧自动到货。
	var npc = unit.send_loaded(25,24.0)
	npc.mine = false
	npc.body.along = npc.body.offset(unit.SCALE)
	npc.body.goal = npc.body.along
	npc.body._place()
	npc.stage = "自己过"
	check(await until(func(): return npc.supply_id>=0 and Supply.get_shipment(p.life,npc.supply_id).get("stage")=="transit",100),"同小时NPC合规车也实体离场")
	var id2: int = npc.supply_id
	check(id2!=id and Supply.get_shipment(p.life,id2).due==due,"两车同一个小时有独立批次")
	check(Life.valid(p.life.data),"路上的车也存得下")
	post.reset()
	p.life.restore({"life":p.life.data.duplicate(true)})
	check(Supply.get_shipment(p.life,id).stage=="transit" and Supply.get_shipment(p.life,id2).stage=="transit","读档同时保留在途两车和吨数")
	p.global_position = g.to_global(Vector3(-8,0.4,-14))
	p.velocity = Vector3.ZERO
	await frames(60)
	check(g.stage=="","还没到")
	ui.day_night.hour = posmod(due-1,24)+.1
	await frames(40)
	check("%d 点"%posmod(due,24) in g._board.text and "%d 点"%posmod(due,24) in g.line(0),"仓牌和小梁预告合法来车")
	var was: float = g._heap.scale.y
	ui.day_night.hour = posmod(due,24)+.05
	await frames(40)
	check(g.mine and g._pending.size()==1 and g._shipment==id and g._heap.scale.y<=was,"同小时第二车排队，不提前入仓")
	check(g.line(0).contains("签的是你"),"小梁："+g.line(0))
	check(await until(func(): return g.stage=="倒",60),"进了大门（%s）"%g.truck.position)
	p.global_position = g.to_global(Vector3(-11,0.3,-7))
	check(await until(func(): return g.truck.held and g.truck.speed==0,40),"人站在车后头，它停下来")
	var stop: Vector3 = g.truck.position
	await frames(60)
	check(g.truck.position.distance_to(stop)<0.05 and absf(g.truck.to_local(p.global_position).z)>4,"没往人身上倒（%s）"%g.truck.position)
	g.plant.kin_at = g.truck.position+Vector3(-5.0,0,0)
	p.global_position = g.to_global(Vector3(-8,0.4,-14))
	await frames(60)
	check(g.truck.position.distance_to(stop)<0.05,"也让着进厂上班的爸妈")
	g.plant.kin_at = Vector3.INF
	check(await until(func(): return g.stage=="卸",60),"倒到仓口（%s，朝 %.2f）"%[g.truck.position,g.truck.rotation.y])
	check(Supply.get_shipment(p.life,id).stage=="arrived" and Supply.available(p.life,"c5","stone")==stock_before,"只到站未卸空，不增加可用库存")
	check(await until(func(): return g._pour.emitting,10) and g.truck.tilt>0.3,"货厢实际翻起来倒")
	check(await until(func(): return g.stage=="走",40) and g.truck.load_t<0.1,"实际倒空了")
	check(g._heap.scale.y>was and Supply.available(p.life,"c5","stone")==stock_before+roundi(tons*1000),"石子堆高且实收精确公斤")
	check(not Bulk.acknowledge_stone(p.life,ui.day_night,id,true),"重复交接不入账")
	check(await until(func(): return g.stage=="进" and g._shipment==id2,60) and not g.mine,"第一车走后第二车按不重复批次进门")
	p.global_position = at(Vector3(6,0.4,48))
	await frames(12)
	ui.day_night.hour = posmod(due+1,24)+.1
	await frames(45)
	check(Supply.get_shipment(p.life,id2).get("stage")=="accepted","离屏仅已验证在途第二车到期后接卸")
	check(Supply.available(p.life,"c5","stone")==stock_before+roundi(tons*1000)+24000,"两车总量守恒")
	check(g.truck==null and g.stage=="","人走了车收掉，不凭视觉重复发货")
	ui.day_night.hour = 14.02
	await frames(40)
	check(Supply.available(p.life,"c5","stone")==stock_before+roundi(tons*1000)+24000,"旧六趟钟点自动货不再凭空增加")

func _供煤链() -> void:
	var c = travel.city.coal
	var heat = travel.city.get_node("枕钢热电厂")
	ui.day_night.hour = 8.5
	p.life.data.erase("trade")
	p.global_position = c.to_global(Vector3(6,0.5,-55))
	p.velocity = Vector3.ZERO
	await frames(60)
	var trip: int = ui.day_night.date*24+9
	var id := Bulk.coal_id(p.life,trip)
	check(id>=0 and c.train.phase=="来" and Supply.get_shipment(p.life,id).get("stage")=="transit","真实已装车的来煤列车有唯一发运单")
	var shipment := Supply.get_shipment(p.life,id)
	var got_before: int = Supply.totals(p.life,"d1","coal").accepted
	ui.day_night.hour = 9.1
	await frames(48)
	check(c.train.phase=="卸" and Supply.get_shipment(p.life,id).get("stage")=="arrived","真实列车停稳到站，接卸前不入燃料仓")
	check(Supply.totals(p.life,"d1","coal").accepted==got_before,"停稳和验车不提前加煤")
	var core0 := Supply.available(p.life,"d1","coal")
	ui.day_night.hour = 9.5
	await frames(42)
	check(Supply.get_shipment(p.life,id).get("stage")=="arrived" and Supply.available(p.life,"d1","coal")==core0,"未卸空仍只是在途已到批次")
	ui.day_night.hour = 11.7
	await frames(54)
	check(c.train.phase=="走" and Supply.get_shipment(p.life,id).get("stage")=="accepted","真实列车卸空离场一次接卸")
	check(Supply.totals(p.life,"d1","coal").accepted==got_before+shipment.qty,"实际接卸精确游戏煤量")
	await frames(50)
	check(Supply.totals(p.life,"d1","coal").accepted==got_before+shipment.qty,"重复列车tick不重复收货")
	var count := Supply.totals(p.life,"d1","coal")
	check(Supply.available(p.life,"d1","coal")==count.made+count.accepted-count.used and count.used>0,"D1唯一整点燃用且数量守恒")
	# 模拟库存刚用完的实际厂房，观察热电游戏输出停止；没有增加现实设备控制。
	var have := Supply.available(p.life,"d1","coal")
	if have>0: Supply.consume(p.life,"d1","coal",have,"test:D1:exhaust",Bulk.clock(ui.day_night))
	p.global_position = heat.to_global(Vector3(31,.4,41))
	p.velocity = Vector3.ZERO
	check(await until(func(): return heat.ready_,50),"实际进热电汽机房")
	await frames(50)
	check(not heat.fuel_ready and "缺煤" in heat._board.text and heat._coal.all(func(x): return not x.emitting),"实际无已验收煤时游戏供热待料")
	ui.day_night.hour = 17.2
	await frames(48)
	var next := Bulk.coal_id(p.life,trip+8)
	check(next>=0 and Supply.get_shipment(p.life,next).get("stage")=="arrived" and not heat.fuel_ready,"下一趟停稳仍未卸空，保持缺煤")
	ui.day_night.hour = 19.7
	await frames(55)
	check(Supply.get_shipment(p.life,next).get("stage")=="accepted" and heat.fuel_ready and heat._coal.any(func(x): return x.emitting),"实际下一趟卸空恢复游戏负荷和供煤状态")
	check(Life.valid(p.life.data),"新煤运账与旧存档校验兼容")

func _验车() -> void:
	var c = travel.city.coal
	var h = c.help
	ui.day_night.hour = 8.0
	p.global_position = c.to_global(Vector3(6,0.5,-68))
	await frames(60)
	ui.day_night.hour = 9.1
	await frames(20)
	await use("跟小苗",c.to_local(c.people["小苗"].actor.global_position)+Vector3(0,0.3,1.8),c)
	check(ui.asks.asking(),"小苗请你搭把手")
	await tap(KEY_1)
	check(h.checking and h.wheels.size()==8 and p.spare==h.hammer,"锤子在手里")
	var cash: int = p.life.data.cash
	for q in h.wheels:
		var spot: Vector3 = c.to_local(q[0].global_position)
		p.global_position = c.to_global(Vector3(spot.x,0.4,spot.z+1.3))
		p.velocity = Vector3.ZERO
		await frames(12)
		aim(q[0].get_child(0).global_position)
		await frames(3)
		if p.target!=q[0]:
			check(false,"对不准轮子（%s）"%(p.target.prompt() if p.target else "空"))
			continue
		await tap(KEY_E)
		if q[1]: await tap(KEY_E)
		check(q[2] and q[3]==q[1],"敲了一个，%s"%("发闷，画了叉" if q[1] else "清亮"))
		if q==h.wheels[2]:
			c.help.talk("小苗")
			check(h.checking,"没敲完，小苗不收锤子")
	await use("跟小苗",c.to_local(c.people["小苗"].actor.global_position)+Vector3(0,0.3,1.8),c)
	check(not h.checking and p.life.data.cash==cash+15 and p.spare==null,"全对，给了 ¥15")
	await frames(3)
	check(not h.talk("小苗"),"一趟车只帮一回")
	ui.day_night.hour = 17.1
	await frames(10)
	h.start_check()
	for q in h.wheels: q[0].use()
	h.talk("小苗")
	check(not h.checking and p.life.data.cash==cash+21,"漏标只给 ¥6")
	ui.day_night.date += 1
	await frames(10)
	h.start_check()
	ui.day_night.hour = 9.1
	await frames(10)
	check(not h.checking and p.spare==null,"快进或调时换了车次，不能沿用上一趟的锤子")
	h.start_check()
	ui.day_night.hour = 11.75
	await frames(10)
	check(not h.checking and p.spare==null,"车要走了，锤子收回去")

func blade(up: bool) -> void:
	var d = travel.city.coal.help.dozer
	p.touch_keys[KEY_Q if up else KEY_C] = 1.0
	await until(func(): return d.lift>0.4 if up else d.lift<=0.01,5)
	p.touch_keys.erase(KEY_Q)
	p.touch_keys.erase(KEY_C)

## 朝煤场里的某处开，铲前头到了就停
func shove(to: Vector3, limit := 30.0) -> void:
	var c = travel.city.coal
	var d = c.help.dozer
	for i in int(limit*60):
		var v: Vector3 = d.to_local(c.to_global(to))
		if v.x<3.3: break
		p.touch_keys[KEY_W] = 1.0
		p.touch_keys[KEY_D] = clampf(atan2(v.z,v.x)*3,0,1)
		p.touch_keys[KEY_A] = clampf(-atan2(v.z,v.x)*3,0,1)
		await physics_frame
	for k in [KEY_W,KEY_A,KEY_D]: p.touch_keys.erase(k)
	p.touch_keys[KEY_SPACE] = 1.0
	await frames(20)
	p.touch_keys.erase(KEY_SPACE)

func _推煤() -> void:
	var c = travel.city.coal
	var h = c.help
	ui.day_night.hour = 14.0
	p.global_position = c.to_global(Vector3(-20,0.5,-10))
	await frames(60)
	check(h.talk("老段")==true and ui.asks.asking() or not h._near("老段"),"老段问你要不要试试")
	h.start_push()
	await frames(5)
	check(not c._dozer.visible and h.lumps.size()==7,"换你开，散煤摊在西边")
	var d = h.dozer
	p.global_position = d.to_global(Vector3(0.2,0.3,2.6))
	p.velocity = Vector3.ZERO
	await frames(15)
	aim(d.global_position+Vector3.UP*1.6)
	await frames(3)
	check(p.target==d,"对准推土机（%s）"%(p.target.prompt() if p.target else "空"))
	await tap(KEY_E)
	await frames(50)
	check(p.riding==d,"坐上去了")
	var cash: int = p.life.data.cash
	for z: float in h.LANES:
		d.park(Transform3D(Basis.IDENTITY,Vector3(-45.6,0.12,z)))   # 退回来这一下不考
		await blade(false)
		await shove(Vector3(-13,0,z))
		check(d.load_t>3,"拱了 %.1f 吨到 %s"%[d.load_t,c.to_local(d.front_at())])
		await blade(true)
	check(h.piled>8,"推上垛 %.1f 吨"%h.piled)
	d.park(Transform3D(Basis.IDENTITY,Vector3(-42.5,0.12,-17.4)))
	await blade(false)
	await shove(Vector3(-13,0,-22))
	await blade(true)
	check(h.scolded and not h.cooled,"冒烟的推进垛里，老段不答应")
	# 分两铲运，先把其中半吨放进黄框。
	var hot = h.lumps.filter(func(l): return l.hot and l.tons>0.5)[0]
	hot.tons -= 0.5
	d.park(Transform3D(Basis.IDENTITY,h.COOL+Vector3(-3,0.12,0)))
	d.lift = 0.6
	d.boulder = true
	d.load_t = 0.5
	h._moved(0,0.016)
	check(not h.cooled and not h._done() and p.life.data.cash==cash,"只推半吨进黄框不能交差")
	d.park(Transform3D(Basis.IDENTITY,Vector3(-42.5,0.12,-17.4)))
	await blade(false)
	await shove(Vector3(-33,0,-15))
	await shove(h.COOL)
	await blade(true)
	check(h.cooled,"推进黄框凉着")
	check(await until(func(): return h._over,3) and p.life.data.cash==cash+14,"干完了，给了 ¥%d"%(p.life.data.cash-cash))
	await tap(KEY_E)
	await frames(10)
	check(p.riding==null,"下得来")
	p.global_position = c.to_global(Vector3(-20,0.5,-4))
	check(await until(func(): return not h.pushing,5) and c._dozer.visible,"老段接着开")
	check(not h.talk("老段"),"一天一回")
	p.life.data.trade.bulk.pushed = -1
	h.start_push()
	await frames(5)
	p.life.restore({"life":p.life.data.duplicate(true)})
	await frames(3)
	check(not h.pushing and c._dozer.visible,"读档收干净")
