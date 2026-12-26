extends SceneTree
## 环卫工一整套：看红纸、谈、试工、换工服、扫街、倒桶、倒车、结账，加上半路走开、骑车走远、读档、老存档。真按键、真走过去。
##   DREAM_TEST=1 APPDATA=.godot/test/… godot --headless --fixed-fps 60 --script res://工具/环卫测试.gd [-- 只跑哪几段]
## 段名：看 同事 应聘 扫街 倒桶 放桶 倒车 走开 换岗 钱包 乱扔 起风 雪天 撒盐 存档 导航。每段自己摆好开头，可以分开同时跑（APPDATA 各用各的）。
const Book := preload("res://脚本/行业账.gd")
const Work := preload("res://脚本/环卫活计.gd")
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

func at(v: Vector3) -> Vector3: return unit.to_global(v)

## 站到院子坐标 from，对准 spot 再按 E
func use(spot: Node3D, title: String, from: Vector3) -> bool:
	p.velocity = Vector3.ZERO
	p.global_position = at(from)
	await frames(10)
	var v: Vector3 = (spot.get_child(0).global_position-p.eye()).normalized()
	p.look_to(atan2(-v.x,-v.z),asin(v.y))
	await frames(3)
	check(p.target==spot,"%s 对得准（%s）"%[title,p.target.prompt() if p.target else "空"])
	if p.target!=spot: return false
	await tap(KEY_E)
	return true

func face(to: Vector3) -> void:
	var v := to-p.eye()
	p.look_to(atan2(-v.x,-v.z),-0.45)

## 走到世界坐标 to（按住 W），hold 时一直扫着
func walk(to: Vector3, hold := false, near := 0.35, limit := 12.0) -> bool:
	p.touch_keys[KEY_W] = 1.0
	var got := false
	for i in int(limit*60):
		var d := Vector2(to.x-p.global_position.x,to.z-p.global_position.z)
		if d.length()<near:
			got = true
			break
		face(to)
		if hold and p.target==unit.tool and not unit.tool._on: await tap(KEY_E)
		if hold: p.touch_keys[KEY_E] = 1.0
		await physics_frame
	p.touch_keys.erase(KEY_W)
	p.touch_keys.erase(KEY_E)
	await frames(8)
	return got

func rack() -> Node3D:
	for n in unit.trike.get_children():
		if n is StaticBody3D and n.get("words") is Callable and n.words.is_valid() and n.words.get_method()=="_rack_words": return n
	return null

## 走到车尾，按 E 直到手里是 want
func gear(want: String) -> void:
	for i in 5:
		if unit.tool.kind==want: return
		await _tail()
	check(unit.tool.kind==want,"手里拿的是「%s」"%want)

func _tail() -> bool:
	p.velocity = Vector3.ZERO
	var t: Vector3 = unit.trike.to_global(Vector3(-2.75,0.1,0))
	p.global_position = Vector3(t.x,t.y+0.05,t.z)
	await frames(8)
	var v: Vector3 = (rack().get_child(0).global_position-p.eye()).normalized()
	p.look_to(atan2(-v.x,-v.z),asin(v.y))
	await frames(3)
	if p.target!=rack():
		check(false,"车尾对得准（%s）"%(p.target.prompt() if p.target else "空"))
		print("    人 ",unit.to_local(p.global_position)," 车 ",unit.trike.position," 射线碰到 ",p.ray.get_collider()," 层 ",rack().collision_layer," 够 ",p.ray.target_position)
		return false
	await tap(KEY_E)
	return true

func start(hour := 9.0) -> void:
	unit.post.reset()
	unit.twist_off()
	if unit._passer:
		unit._passer.actor.queue_free()
		unit._passer = null
	unit.trike.park(unit.BAY)
	unit.trike.cargo_count = 0
	unit.trike.show_cargo()
	unit._last = ""
	p.life.data.erase("trade")
	unit.litter.patches.clear()
	for n in unit.litter.streets().active.values():
		for c in n.get_children(): if c is MultiMeshInstance3D: c.free()
	ui.day_night.hour = hour
	p.global_position = at(Vector3(0,1.0,8))
	for b in unit.bins:
		b.send_home()
		b.full = true
	await frames(60)

func hire() -> void:
	post.row(true).on = true
	post.row(true).last = post.today()
	post.changed.emit()

func clock_in() -> void:
	hire()
	post.locker()

## 照人的干法扫完一段：来回推两三趟，铲到车上
func on(job) -> bool: return is_instance_valid(job) and post.piece==job

func sweep_piece() -> float:
	var job = post.piece
	var from := Engine.get_physics_frames()
	var e: int = job.e
	var span: Vector2 = job.span
	# 把车挪到旁边（人会自己骑过去，见「倒车」里骑车那步）
	var mid: Vector3 = unit.spot(e,(span.x+span.y)/2,3.9)
	if unit.trike.global_position.distance_to(mid)>12:
		unit.trike.park(unit.global_transform.affine_inverse()*Transform3D(unit.global_basis,unit.spot(e,span.y+1.8,1.2)))
	var centre := (span.x+span.y)/2
	for again in 5:
		if not on(job) or job.clean(): break
		await gear("扫帚")
		for z in [0.4,1.7,3.1]:
			for q in [[span.x-0.6,centre-0.7],[span.y+0.6,centre+0.7]]:
				p.global_position = unit.spot(e,q[0],z)+Vector3.UP*0.1
				await frames(4)
				await walk(unit.spot(e,q[1],lerpf(z,1.9,0.8)),true,0.4,9)
		print("    第 %d 遍扫完，地上还有 %d 样，%.0f 秒"%[again+1,unit.litter.count(e,span.x,span.y),(Engine.get_physics_frames()-from)/60.0])
		await gear("铁锹")
		for k in 18:
			if not on(job) or job.clean(): break
			var h: Array = unit.litter.heap(unit.spot(e,centre,1.9),6.0)
			if h[1]<1: break
			p.global_position = h[0]+unit.global_basis*Vector3(0,0.1,-0.95)
			face(h[0])
			await frames(6)
			if p.target==unit.tool: await tap(KEY_E)
			await frames(20)
			if unit.tool.carried: await _tail()
		await frames(20)
		if on(job): print("    铲过以后还有 %d 样，车斗里 %d 样，%.0f 秒"%[job.left(),unit.trike.cargo_count,(Engine.get_physics_frames()-from)/60.0])
	return (Engine.get_physics_frames()-from)/60.0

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
	unit = travel.city.sanitation
	post = unit.post
	ui.day_night.running = false
	ui.day_night.date = DayNight.day_of(2026,10,14)
	ui.day_night.hour = 9
	Engine.max_fps = 0
	travel.arrange(true)
	p.life.data.cash = 100
	p.global_position = at(Vector3(0,1.0,8))
	await frames(90)
	var only := OS.get_cmdline_user_args()
	for title in ["看","同事","应聘","扫街","倒桶","放桶","倒车","走开","换岗","钱包","乱扔","起风","雪天","撒盐","存档","导航"]:
		if only.size() and not title in only: continue
		print("── ",title)
		await start()
		await call("_"+title)
	print("没过 %d 项"%failed if failed else "全部通过")
	quit(1 if failed else 0)

func _看() -> void:
	check(p.life.data.get("trade",{}).is_empty(),"没应聘过，存档里什么也不写")
	check(unit._paper.visible,"没人应聘，红纸贴着")
	var n := 0
	for e in unit.litter.patches: if unit.mine(e): n += unit.litter.count(e,0,INF)
	var edges: Array = unit.litter.patches.keys().filter(func(e): return unit.mine(e))
	check(edges.size()>=1 and n>120,"院门前归玩家的 %d 段，地上有 %d 样"%[edges.size(),n])
	check(unit.chief.actor.visible,"白天班长在院里")
	for b in unit.bins:   # 街上的东西别跟绿桶叠在一起
		for root_ in unit.litter.streets().active.values():
			for q in root_.get_children():
				if q is MultiMeshInstance3D or q.name in ["步道","门前"] or not (q is Node3D): continue
				var v: Vector3 = unit.to_local(q.global_position)
				if Vector2(v.x-b.spot.x,v.z-b.spot.z).length()<1.8: check(false,"%s 离绿桶太近 %s"%[q.name,v])
	ui.day_night.hour = 23
	await frames(60)
	check(not unit.chief.actor.visible and unit.mates.all(func(m): return not m.w.actor.visible or m.state=="走"),"夜里人都走了")

func _同事() -> void:
	for m in unit.mates:
		m.state = "不在"
		m.goal = ""
	ui.day_night.hour = 9
	await frames(60)
	var m = unit.mates[1]
	check(m.state=="扫","上午%s在扫街（%s）"%[m.title,m.state])
	# 同事真的把地扫干净
	p.global_position = at(Vector3(-70,1,LANE_OFF))
	await frames(120)
	var before := _in_lane(m)
	await frames(60*25)
	check(_in_lane(m)<before,"老薛那段从 %d 样扫到 %d 样"%[before,_in_lane(m)])

const LANE_OFF := 12.0
func _in_lane(m) -> int:
	var n := 0
	for q in unit.litter.patches.values():
		for i in q.pos.size():
			if not q.on[i]: continue
			var v: Vector3 = unit.frame(q.e)*Vector3(q.pos[i].x,0,q.edge+q.pos[i].y)
			if v.x>m.lane.x and v.x<m.lane.y and v.z>10 and v.z<18: n += 1
	return n

func _应聘() -> void:
	post.locker()
	check(not post.duty,"没谈过，领不到工服")
	await use(unit.chief.actor.get_meta("spot"),"班长",Vector3(-1.9,0.3,2.8))
	check(not ui.asks.visible,"班长手上有活，要等他抬头")
	check(await until(func(): return ui.asks.asking(),2),"抬头问话了："+ui.asks.line)
	await tap(KEY_2)
	check(ui.asks.asking(),"接着问："+ui.asks.line)
	var from := p.global_position
	p.look_to(unit.global_rotation.y+PI*0.9,0)
	p.touch_keys[KEY_W] = 1.0
	await frames(170)
	p.touch_keys.clear()
	check(from.distance_to(p.global_position)>2 and not ui.asks.visible,"谈到一半能走开，走远了就算没谈")
	await use(unit.chief.actor.get_meta("spot"),"班长",Vector3(-1.9,0.3,2.8))
	await until(func(): return ui.asks.asking(),2)
	await tap(KEY_1)
	await tap(KEY_1)
	check(post.trying and post.piece!=null and unit._boards[0].visible,"开始试工，黄牌子立好了")
	if post.piece==null: return
	print("    试工那段 %d 样，长 %.0f 米"%[post.piece.total,post.piece.span.y-post.piece.span.x])
	var t: float = await sweep_piece()
	check(post.row().on and post.row().owed>0,"试工过了，记下 ¥%d，扫了 %.0f 秒"%[post.row().owed,t])
	check(not unit._paper.visible,"招到人，红纸揭了")
	# 试工完还没换工服，手里的家伙也得放得回去
	check(not post.duty and not post.trying and unit.tool.kind=="铁锹","试工完，铁锹还在手里（%s）"%unit.tool.kind)
	for what in ["铁锹","扫帚","盐桶"]:
		unit.tool.take(what)
		await _tail()
		check(unit.tool.kind=="" and p.spare==null,"没换工服也能把%s放回车上"%what)
	await frames(60)   # 车上插着的隔一会儿才刷新
	check(unit.trike.hung["铁锹"].visible and unit.trike.hung["扫帚"].visible,"扫帚和铁锹都插回车后头了")
	await _tail()
	check(unit.tool.kind=="","没换工服拿不走家伙")

func _扫街() -> void:
	hire()
	var lock: Node3D = null
	for n in unit.get_children(): if n is StaticBody3D and n.get("words") is Callable and n.words.is_valid() and n.words.get_method()=="locker_words": lock = n
	await use(lock,"更衣柜",Vector3(-6.4,0.3,-7.4))
	check(post.duty and p._avatar.duty=="环卫工","换上工服")
	unit._last = "桶"
	check(await until(func(): return post.piece!=null,6) and post.piece is Work.Sweep,"派了活："+(post.piece.title if post.piece else "没有"))
	if post.piece==null: return
	var job = post.piece
	job.twist = ""
	var n: int = job.total
	var t: float = await sweep_piece()
	check(not on(job) and post.row().done==1,"扫完一段 %d 样，用了 %.0f 秒，账上 ¥%d"%[n,t,post.row().owed])
	check(unit.trike.cargo_count>n*0.5,"车斗里 %d 样"%unit.trike.cargo_count)

func _倒桶() -> void:
	clock_in()
	await until(func(): return post.piece!=null,6)
	check(post.piece is Work.Bins,"桶都满着，先派倒桶")
	if not post.piece is Work.Bins: return
	await _bins(post.piece)
	check(post.row().done==1 and post.row().owed>0,"三只桶都倒了，账上 ¥%d"%post.row().owed)

func _放桶() -> void:
	clock_in()
	await until(func(): return post.piece!=null,6)
	var job = post.piece
	if not job is Work.Bins:
		check(false,"没派倒桶")
		return
	var signs := func() -> Array: return unit.slots.map(func(q): return q.get_child(0).is_visible_in_tree())
	check(signs.call()==[false,false,false],"桶都在格子里，不立牌子")
	for q in unit.slots:
		var top := -INF   # 看得见的砖面，不是碰撞面
		for root_ in unit.litter.streets().active.values():
			for m in root_.get_children():
				if not m.name in ["步道","门前"]: continue
				var into: Transform3D = m.global_transform.affine_inverse()
				var hit: Dictionary = m.mesh.generate_triangle_mesh().intersect_segment(into*(q.global_position+Vector3.UP),into*(q.global_position+Vector3.DOWN))
				if hit: top = maxf(top,unit.to_local(m.global_transform*hit.position).y)
		check(q.position.y>top and q.position.y<top+0.03,"黄格子画在砖面上（线 %.3f 砖面 %.3f）"%[q.position.y,top])
	var a = unit.bins[0]
	var b = unit.bins[1]
	for q in [a,b]:   # 两只都推出去搁在路边
		p.global_position = at(q.spot+Vector3(0,0.2,1.2))
		await frames(4)
		unit.grab(q)
		p.global_position = at(Vector3(2.0 if q==a else 5.0,0.2,14))
		await frames(6)
		unit.release()
	for q in unit.bins: q.full = false
	await frames(4)
	check(signs.call()==[true,true,false],"空着的两格立起牌子")
	check(job.step().contains("还有只空桶"),"班长："+job.step())
	# 头一只放进第二只的格子也算数
	var spots := [a.spot,b.spot]
	unit.grab(a)
	p.global_position = at(Vector3(2,0.2,14))
	await frames(4)
	check(a.prompt().contains("米"),"推着空桶："+a.prompt())
	check(job.step().contains("绿桶放这儿"),"班长："+job.step())
	for q in [[a,spots[1]],[b,spots[0]]]:
		if unit.pushing!=q[0]: unit.grab(q[0])
		p.global_position = at(q[1]+Vector3(0,0.2,1.2))
		p.look_to(unit.global_rotation.y,0)
		await frames(6)
		check(q[0].prompt()=="把桶放回格子里","到格子跟前："+q[0].prompt())
		unit.release()
		check(q[0].home() and q[0].position.distance_to(q[1])<0.05,"哪个空格都能放")
	await frames(10)
	check(not on(job) and post.row().done==1 and signs.call()==[false,false,false],"都放好了，活算完，牌子收了")

func _倒车() -> void:
	clock_in()
	unit.trike.cargo_count = 125
	await until(func(): return post.piece!=null,6)
	check(post.piece is Work.Unload,"车斗满了，派倒车")
	await _unload()
	check(post.row().done==1,"倒车干完，账上 ¥%d"%post.row().owed)
	# 骑车
	p.global_position = at(Vector3(2.6,0.3,5.2))
	unit.trike.park(unit.BAY)
	unit.trike.use()
	check(p.riding==unit.trike,"上着班能骑三轮车")
	if p.riding:
		p.touch_keys[KEY_W] = 1.0
		var from: Vector3 = unit.trike.global_position
		await frames(120)
		p.touch_keys.clear()
		check(from.distance_to(unit.trike.global_position)>2,"三轮车开得动")
		await until(func(): return absf(unit.trike.speed)<0.2,6)
		if p.riding: unit.trike.leave()
	# 结账
	var cash: int = p.life.data.cash
	var owed: int = post.row().owed
	await use(unit.chief.actor.get_meta("spot"),"班长",Vector3(-1.9,0.3,2.8))
	await until(func(): return ui.asks.asking(),2)
	await tap(KEY_2)
	check(not post.duty and p.life.data.cash>=cash+owed and post.row().owed==0,"结账领了 ¥%d，工服脱了"%(p.life.data.cash-cash))
	check(p._avatar.duty=="","身上换回自己的衣服")
	unit.trike.use()
	check(p.riding==null,"下了班骑不走三轮车")

func _bins(job) -> void:
	for b in job.todo:
		p.velocity = Vector3.ZERO
		# 车停在桶旁边的路沿外，车尾朝桶
		unit.trike.park(Transform3D(unit.BAY.basis.rotated(Vector3.UP,0),b.spot+Vector3(2.6,0.0,3.2)))
		p.global_position = at(b.spot+Vector3(0,0.2,1.3))   # 站在人行道上，桶后头可能是派出所的围栏
		await frames(8)
		face(b.global_position+Vector3.UP*0.6)
		await frames(3)
		check(p.target==b,"对准绿桶（%s，人 %s 桶 %s）"%[p.target.prompt() if p.target else p.ray.get_collider(),unit.to_local(p.global_position),b.position])
		await tap(KEY_E)
		if unit.pushing!=b: return
		var tail: Vector3 = unit.trike.to_global(Vector3(-2.75,0,0))
		check(await walk(tail,false,0.7,10),"推着桶走到车尾")
		var v: Vector3 = (rack().get_child(0).global_position-p.eye()).normalized()
		p.look_to(atan2(-v.x,-v.z),asin(v.y))
		await frames(3)
		check(p.target==rack(),"车尾的提示："+(p.target.prompt() if p.target else "空"))
		await tap(KEY_E)
		check(await until(func(): return not b.busy() and not b.full,4),"桶倒空了，车斗里 %d 样"%unit.trike.cargo_count)
		var back: Vector3 = b.global_position-p.global_position
		p.global_position = b.global_position-Vector3(back.x,0,back.z).normalized()*1.2+Vector3.UP*0.1
		await frames(6)
		face(b.global_position+Vector3.UP*0.6)
		await frames(3)
		if p.target!=b: check(false,"倒完再对准桶（%s）"%(p.target.prompt() if p.target else "空"))
		await tap(KEY_E)
		await walk(at(b.spot)-(at(b.spot)-p.global_position).normalized()*0.8,false,0.6,10)
		face(at(b.spot))
		await frames(4)
		if p.target==b or unit.pushing==b: unit.release()
		check(b.home(),"桶放回格子里")
	await frames(20)

func _unload() -> void:
	check(unit.trike.cargo_count>0,"车斗里 %d 样"%unit.trike.cargo_count)
	unit.trike.park(Transform3D(unit.BAY.basis,Vector3(5.3,unit.G,-3.4)))
	await frames(10)
	check(unit.docked(),"车停进黄框")
	var lever: Node3D = null
	for n in unit.get_children(): if n is StaticBody3D and n.get("words") is Callable and n.words.is_valid() and n.words.get_method()=="_lever_words": lever = n
	await use(lever,"压缩箱把手",Vector3(1.9,0.3,-4.6))
	check(await until(func(): return unit.trike.cargo_count==0 and not unit.pressing(),6),"车斗倒空了")
	await frames(10)

func _走开() -> void:
	clock_in()
	await until(func(): return post.piece!=null,6)
	var job = post.piece
	check(job!=null,"有活在手")
	await gear("扫帚")
	p.global_position = at(Vector3(0,1,-150))
	post.patience = 6.0
	await frames(60*4)
	check(post.piece==job,"走开一会儿，活还给你留着")
	await frames(60*4)
	post.patience = 45.0
	check(not on(job) and not unit._boards[0].visible,"走开太久，同事接手，牌子收了")
	check(post.duty,"人还在班上，随时能回来")
	var owed: int = post.row().owed
	check(owed<=45,"站着不动只攒底薪（¥%d）"%owed)
	travel.arrange(false)
	await frames(30)
	check(not post.duty and unit.tool.kind=="" and p.spare==null,"离了城，自动下班，手里空了")
	travel.arrange(true)
	p.global_position = at(Vector3(0,1,8))
	await frames(60)

func _换岗() -> void:
	# 当差时不能换别处的制服
	clock_in()
	travel.city.station.cases.change()
	check(not travel.city.station.cases.duty,"穿着环卫工服，领不了警服")
	post.leave()
	travel.city.station.cases.change()
	post.locker()
	check(not post.duty,"穿着警服，领不了环卫工服")
	travel.city.station.cases.change()
	# 几天没来
	post.row(true).last = post.today()-5
	post.locker()
	check(not post.duty,"五天没来，柜子空了")
	await use(unit.chief.actor.get_meta("spot"),"班长",Vector3(-1.9,0.3,2.8))
	await until(func(): return ui.asks.asking(),2)
	await tap(KEY_1)
	post.locker()
	check(post.duty,"跟班长说一声又能上班")
	post.leave()
	# 车丢在远处
	unit.trike.park(Transform3D(unit.BAY.basis,Vector3(60,0.1,14)))
	p.global_position = at(Vector3(-60,1,14))
	await frames(80)
	check(not unit.astray(),"车扔在外头，人走远后同事骑回来")

func _钱包() -> void: await _twist("钱包")
func _乱扔() -> void: await _twist("乱扔")
func _起风() -> void: await _twist("起风")

func _twist(kind: String) -> void:
	clock_in()
	travel.city.station.book().erase("carry")
	var job = unit._sweep(false)
	check(job!=null,"有一段可扫")
	if job==null: return
	job.twist = kind
	post._start(job)
	await frames(20)
	match kind:
		"钱包":
			_vacuum(job,0.5)
			check(await until(func(): return unit._twist.has("包"),2),"扫到一半露出钱包")
			var bag: Node3D = unit._twist.get("包")
			if bag:
				await use(bag.get_child(0),"钱包",unit.to_local(bag.global_position)+Vector3(0,0.1,-1.1))
				check(travel.city.station.book().get("carry","")=="钱包","钱包拿在手里，能交到派出所")
		"乱扔":
			_vacuum(job,0.5)
			check(await until(func(): return unit._passer!=null,2),"有人走过来")
			check(await until(func(): return unit._twist.get("步","")=="扔了",40),"随手扔了纸杯")
			if unit._passer:
				p.global_position = at(unit._passer.at+Vector3(0,0.1,-1.6))
				await frames(3)
				unit._call_back()
				check(await until(func(): return unit._twist.get("步","")=="走",20),"叫住他，他回头捡了")
		"起风":
			await gear("扫帚")
			var c: Vector3 = unit.spot(job.e,(job.span.x+job.span.y)/2,2.0)
			p.global_position = c+unit.global_basis*Vector3(0,0.1,-1.0)
			face(c)
			unit.litter.spill(c,range(30).map(func(_i): return 0))
			await frames(10)
			var n: int = unit.litter.heap(c,0.6)[1]
			check(await until(func(): return unit._twist.has("风"),9),"堆放久了，一阵风吹散")
			await frames(80)
			check(unit.litter.heap(c,0.6)[1]<n*0.7,"堆从 %d 片散到 %d 片"%[n,unit.litter.heap(c,0.6)[1]])

func _vacuum(job, part: float) -> void:
	var q = unit.litter.patches[job.e]
	var n := 0
	for i in q.pos.size():
		if q.on[i] and q.pos[i].x>=job.span.x and q.pos[i].x<job.span.y and n<job.total*part:
			q.on[i] = 0
			n += 1

func _snow():
	ui.day_night.date = DayNight.day_of(2027,1,15)
	ui.day_night.preview = 6
	ui.day_night.hour = 8.5
	unit.litter.patches.clear()
	await frames(60)
	clock_in()
	var job = unit._sweep(false)
	post._start(job)
	job.twist = ""
	return job

func _雪天() -> void:
	var job = await _snow()
	var snow := 0
	for q in unit.litter.patches.values(): snow += q.kind.count(3)
	check(snow>60,"地上有 %d 坨雪"%snow)
	check(job.salty,"雪天这段还要撒盐")
	await sweep_piece()
	check(on(job) and job.clean(),"雪扫完了，还等着撒盐")

func _撒盐() -> void:
	var job = await _snow()
	_vacuum(job,1.0)
	unit.trike.fill(job.total,true)
	await gear("盐桶")
	check(on(job) and job.clean(),"雪已经装车，等着撒盐")
	p.global_position = unit.spot(job.e,job.span.x-0.8,1.9)
	await frames(4)
	await walk(unit.spot(job.e,job.span.y+0.5,1.9),true,0.5,20)
	await frames(30)
	if on(job): print("    撒了 %d 格，要 %d 格；人 %s，段 %s 到 %s"%[job.cells.size(),job._needed(),unit.to_local(p.global_position),unit.to_local(unit.spot(job.e,job.span.x,1.9)),unit.to_local(unit.spot(job.e,job.span.y,1.9))])
	check(not on(job),"盐撒匀了，这件算完")

func _存档() -> void:
	check(Life.valid(Life.INITIAL),"新档合法")
	var old: Dictionary = Life.INITIAL.duplicate(true)
	old.erase("trade")
	check(Life.valid(old),"没有 trade 的老存档也能读")
	for bad in [{"work":3},{"work":{"a":{"on":1}}},{"work":{"a":{"owed":-5}}},{"work":{"a":{"owed":2.5}}},7]:
		old.trade = bad
		check(not Life.valid(old),"坏数据挡得住 %s"%str(bad))
	clock_in()
	post.row(true).owed = 88
	post.row(true).count = 7
	await gear("扫帚")
	var keep: Dictionary = p.life.data.duplicate(true)
	p.life.data.erase("trade")
	p.life.restore({"life":keep})
	await frames(4)
	check(not post.duty and unit.tool.kind=="" and p._avatar.duty=="","读档：下班、放下家伙、换回衣服")
	check(post.row().owed==88 and post.row().count==7 and post.row().on,"欠的工钱和干过的件数都在")
	check(not unit._paper.visible,"已经录用，红纸没贴")

func _导航() -> void:
	ui.phone.open()
	ui.phone.go("求职")
	var listed: bool = ui.phone.codes.has("去"+unit.NAME)
	check(listed,"手机「求职」页有环卫班这一条")
	if listed: ui.phone.tap("去"+unit.NAME)
	var door: Vector2 = ui.atlas._city+unit.door()
	check(ui.atlas.destination==unit.NAME and ui.atlas.target.distance_to(door)<6,"导航指到院门口")
	check(not post.row().on and not post.duty,"手机上不能应聘，得去当面谈")
