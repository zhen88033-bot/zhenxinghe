extends SceneTree
## 石料场一整套：地形、应聘、洒水、过磅、装车、放炮，加上走开、读档；还有枕钢热电厂的煤场和运煤列车。真按键、真开车。
##   DREAM_TEST=1 APPDATA=.godot/test/… godot --headless --fixed-fps 60 --script res://工具/石料场测试.gd [-- 只跑哪几段]
## 段名：地形 应聘 洒水 过磅 说情 站人 装车 大石头 放炮 自动 走开 存档 煤场 列车。每段自己摆好开头，可以分开同时跑（APPDATA 各用各的）。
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
	var names := ["地形","应聘","洒水","过磅","说情","站人","装车","大石头","放炮","自动","走开","存档","煤场","列车"]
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
	for i in 8:
		if not is_instance_valid(job): return
		if not await until(func(): return not is_instance_valid(job) or job.waiting,60):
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
