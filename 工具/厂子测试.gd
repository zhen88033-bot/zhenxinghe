extends SceneTree
## 九家厂子和月下老街手作坊：真按键、真走过去，从应聘到领钱，八样活各干一遍。
##   DREAM_TEST=1 APPDATA=.godot/test/… godot --headless --fixed-fps 60 --script res://工具/厂子测试.gd [-- 只跑哪几段]
## 段名见 ALL。每段自己摆好开头，可以分开同时跑（APPDATA 各用各的）。
const Life := preload("res://脚本/生存.gd")
const Hall := preload("res://脚本/厂房内景.gd")
const Work := preload("res://脚本/厂子活计.gd")
const F := Hall.F
const MilkSupply:=preload("res://脚本/供货链账.gd")
func milk_raw_fixture(kg:int)->void:
	if unit.info.id!="C1":return
	var now:int=ui.day_night.date*24+floori(ui.day_night.hour)
	MilkSupply.deposit(p.life,"c1","milk_raw",kg,"legacy-factory-fixture:%d:%d"%[now,MilkSupply.totals(p.life,"c1","milk_raw").made],now)
const ALL := ["选址","应聘","风淋门","上料","挑","跳闸","盯机","机台","刷","码","叉车","接罐","走开","抽检","合装","制造细节","花样","下班","发车","供货","挡车","各厂","班组","收搭","手作","存档","手机"]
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

func aim(v: Vector3) -> void:
	var d := (v-p.eye()).normalized()
	p.look_to(atan2(-d.x,-d.z),asin(d.y))

func face(spot: Node3D) -> bool:
	aim(spot.get_child(0).global_position)
	await frames(3)
	return p.target==spot

func use(spot: Node3D, title: String) -> bool:
	var ok := await face(spot)
	check(ok,"%s 对得准（%s）"%[title,p.target.prompt() if p.target else "空"])
	if ok: await tap(KEY_E)
	return ok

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

func press(on: bool) -> void:
	if on:
		p.touch_keys[KEY_E] = 1.0
		await tap(KEY_E)
	else:
		p.touch_keys.erase(KEY_E)
		await frames(3)

func plant(title: String) -> Node3D: return travel.city.units.filter(func(u): return u.name==title)[0]

func start(title := "水岸乳品厂") -> void:
	for u in travel.city.units: u.post.reset()
	unit = plant(title)
	post = unit.post
	p.life.data.trade = {}
	# 派活前同步新账，避免半秒轮询误把刚派的活当成旧档任务收走。
	unit._load_supply()
	p.life.data.cash = 100
	ui.day_night.date = DayNight.day_of(2026,10,14)
	ui.day_night.hour = 14
	p.global_position = at(Vector3(0,1.0,-8))
	await until(func(): return unit.ready_,30)
	await frames(20)

func give(kind: String) -> Node:
	post.row(true).on = true
	post.row(true).last = post.today()
	post.changed.emit()
	if not post.duty: post.locker()
	if post.piece: post._put_down()
	var job = unit._make(kind)
	post._start(job)
	await frames(4)
	return job

func done(job) -> bool: return not is_instance_valid(job) or post.piece!=job

# 等待时活计节点可能已释放，闭包只保留实例编号。
func wait_done(job, seconds: float, patch := []) -> bool:
	var id: int = job.get_instance_id() if is_instance_valid(job) else 0
	return await until(func(): return not is_instance_id_valid(id) or post.piece!=instance_from_id(id) or (patch.size()>0 and patch[2]>=1),seconds)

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
	Engine.max_fps = 0
	travel.arrange(true)
	await frames(60)
	var only := OS.get_cmdline_user_args()
	for title in ALL:
		if only.size() and not title in only: continue
		print("── ",title)
		await start()
		await call("_"+title)
		p.touch_keys.clear()
	print("没过 %d 项"%failed if failed else "全部通过")
	quit(1 if failed else 0)

func _选址() -> void:
	var titles: Array = unit.Table.PLANTS.keys()
	check(travel.city.units.filter(func(u): return u.trade=="工厂").size()==9,"九家厂都认到了地")
	var metro := preload("res://脚本/地铁线路.gd").new()
	for title in titles:
		var u := plant(title)
		var q: Dictionary = travel.city.places.filter(func(r): return r.n==title)[0]
		var inside := true
		for v in [Vector3(-26,0,-1.5),Vector3(40,0,-1.5),Vector3(40,0,-56),Vector3(-26,0,-56)]:
			var g: Vector3 = u.transform*v
			inside = inside and Geometry2D.is_point_in_polygon(Vector2(g.x,g.z),q.poly)
		var near := INF
		var stop := ""
		for s in metro.points:
			if metro.points[s].distance_to(Vector2(q.x,q.z))<near:
				near = metro.points[s].distance_to(Vector2(q.x,q.z))
				stop = s
		check(inside,"%s 院子在自己的地块里，离%s地铁口 %d 米"%[title,stop,near])
		var hit := 0
		for k in travel.city.boxes:
			var b: PackedFloat32Array = travel.city.boxes[k]
			for i in range(0,b.size(),7):
				if b[i+2]<=0 or b[i+5]>0.5 or Vector2(b[i]-q.x,b[i+1]-q.z).length()>220: continue
				var w: Vector3 = u.transform.affine_inverse()*Vector3(b[i],0,b[i+1])
				if w.x>-26 and w.x<40 and w.z<-6 and w.z>-56: hit += 1
		check(hit==0,"%s 院子里没压着旧厂房"%title)

func _应聘() -> void:
	check(await walk([Vector3(0,0,-10),Vector3(12.65,0,-17.5),Vector3(12.65,0,-21.5),Vector3(16.6,0,-21.6)]),"从大门走进办公室")
	check(post.hiring(),"门口贴着红纸")
	await use(unit.chief.actor.get_meta("spot"),"班长")
	check(await until(func(): return ui.asks.asking(),5),"班长抬头问话")
	await tap(KEY_2)
	await tap(KEY_1)
	check(post.trying and post.piece is Work.Feed,"答应了就试工，先上料")
	await _feed_all()
	check(post.row().on and post.row().owed>0,"试工干成，留下了，记了 ¥%d"%post.row().owed)
	check(await walk([Vector3(-20.5,0,-34),Vector3(-20.5,0,-28.4),Vector3(-2,0,-28.4),Vector3(-2,0,-23.4),Vector3(2.6,0,-23.4),Vector3(4.4,0,-24.4)] if me().x<-10 else [Vector3(4.4,0,-24.4)]),"从车间走去更衣室")
	await use(unit._inner.get_children().filter(func(n): return n is StaticBody3D and n.has_method("prompt") and n.prompt()=="换上工服，上岗")[0],"更衣柜")
	check(post.duty,"换上工服，上岗了")
	check(await until(func(): return post.piece!=null,8),"派下来一件活")
	await put(Vector3(16.6,F,-21.6))
	await use(unit.chief.actor.get_meta("spot"),"班长")
	await until(func(): return ui.asks.asking(),5)
	var had: int = p.life.data.cash
	var owed: int = post.row().owed
	await tap(KEY_2)
	check(not post.duty and p.life.data.cash>=had+owed and post.row().owed==0,"结账，¥%d 到手"%(p.life.data.cash-had))

func _风淋门() -> void:
	await put(Vector3(-2,F,-23))
	check(unit._gate_body.collision_layer==3,"没换工服，风淋门不开")
	p.touch_keys[KEY_W] = 1.0
	aim(at(Vector3(-2,1.5,-30)))
	await frames(90)
	p.touch_keys.erase(KEY_W)
	check(me().z>-26,"硬往里走也进不去")
	check(await walk([Vector3(-2,0,-23.4),Vector3(-7,0,-23.5),Vector3(-14,0,-24)]),"参观廊随便进")
	await give("码")
	post._put_down()
	await put(Vector3(-2,F,-23))
	check(await walk([Vector3(-2,0,-28.5)]),"换了工服就进得去")
	post.leave()
	await frames(5)
	check(await walk([Vector3(-2,0,-22.5)]),"在里头下了班，照样出得来")

func _feed_all() -> void:
	var job = post.piece
	await put(Vector3(-18.6,F,-35.4))
	for i in 3:
		var bags: Array = job.props.filter(func(n): return is_instance_valid(n) and n.has_method("prompt") and n.prompt().begins_with("抱起"))
		if not await walk([Vector3(-17.9,0,bags[0].position.z+0.2)]): break
		await use(bags[0],"第 %d 件料"%(i+1))
		check(job.carrying(),"抱在手里了")
		check(await walk([Vector3(-18.0,0,-32.9)]),"抱到线头")
		var h: Node3D = job.props.filter(func(n): return is_instance_valid(n) and n.has_method("prompt") and n.prompt().begins_with("倒进"))[0]
		await use(h,"料斗")
	check(await wait_done(job,3),"三趟倒完，这件活算完")

func _上料() -> void:
	await give("上料")
	await _feed_all()

func _挑() -> void:
	var job = await give("挑")
	job.dark = false
	await put(Vector3(-3.4,F,-29.7))
	var seen := []
	while not done(job):
		seen = [job.caught,job.missed,job.wrong]
		for q in job.items.duplicate():
			if q[1] and q[0].position.x>-4.6 and q[0].position.x<-2.2:
				aim(q[0].get_child(0).global_position)
				await frames(2)
				if p.target==q[0]: await tap(KEY_E)
				if done(job): break
		await physics_frame
	check(done(job) and seen==[4,0,0],"四个次品全挑出来，好的没错拿 %s"%[seen])
	check(post.row().done==1,"算一件活")
	job = await give("挑")
	job.dark = false
	await until(func(): return job.missed==4,80)
	check(is_equal_approx(job.loss,0.6) if is_instance_valid(job) else false,"一个不挑，漏四个，扣工钱")

func _跳闸() -> void:
	var job = await give("挑")
	job.dark = true
	check(await until(func(): return unit.outage,30),"半路跳闸")
	check(unit._inside.all(func(l): return not l.visible),"灯全灭了")
	var n: int = job.sent
	await frames(200)
	check(job.sent==n,"皮带停着，不往下走")
	await put(Vector3(6.4,F,-36.05))
	var box: Node3D = unit._inner.get_children().filter(func(c): return c.has_method("prompt") and c.prompt()=="把跳了的闸推上去")[0]
	await use(box,"电闸箱")
	check(not unit.outage and unit._inside[0].visible,"推上去就亮了")

func _盯机() -> void:
	var job = await give("盯机")
	await put(Vector3(-10,F,-28.7))
	var stop_: Node3D = unit._inner.get_children().filter(func(c): return c.has_method("prompt") and c.prompt()=="针在绿格里，先别按")[0]
	for r in 2:
		check(await until(func(): return job.state=="偏" and unit.level>0.8,14),"表针偏出绿格")
		await put(Vector3(-10,F,-28.7))
		await use(stop_,"红按钮")
		check(job.state=="停" and not unit.running,"按停了")
		var i: int = unit.stuck
		await put(Vector3(Hall.NOZZLES[(i+1)%4],F,-29.4))
		await use(unit.nozzle_spots[(i+1)%4],"旁边的嘴")
		check(job.state=="停","冲错了没用")
		await put(Vector3(Hall.NOZZLES[i],F,-29.4))
		check(await face(unit.nozzle_spots[i]),"对准滴着的那个")
		await press(true)
		check(await until(func(): return job.state=="好",5),"按住冲通了")
		await press(false)
		await put(Vector3(-10,F,-28.7))
		await use(stop_,"绿按钮")
	check(done(job) and post.row().done==1,"两回处理完，算一件")

func _stroke(m, ok := true) -> void:
	if not await until(func(): return m.live and m._rest<=0,4): return
	await press(true)
	await until(func(): return not m.live or ok and m.at>=m.mark-0.02,14)
	await press(false)

func _机台() -> void:
	await start("星月家具厂")
	var job = await give("机台")
	await put(Vector3(-12,F,-45.7))
	check(await face(unit.machine.spot),"对得准推台锯")
	for i in 2: await _stroke(unit.machine)
	check(job.done_==2 and job.spoiled==0,"到墨线松手，两件都好")
	await _stroke(unit.machine,false)
	check(await wait_done(job,4),"按过头废一件，三件做完")
	check(post.row().done==1 and post.row().owed>0,"废一件照样结，少一点（¥%d）"%post.row().owed)

func _刷() -> void:
	for title in ["白桦绒纺服装厂","东篱水泥制品厂"]:
		await start(title)
		var job = await give("刷")
		await put(Vector3(-13.2,F,-38.1))
		await frames(4)
		check(unit.tool.thing==job.wand,"家伙拿在手里")
		await put(Vector3(-2,F,-31.9))
		check(p.spare==null and unit.to_local(job.wand.global_position).distance_to(Vector3(-14.5,F+0.85,-38.9))<0.2,"走开就搁回台子边上")
		await put(Vector3(-13.2,F,-38.1))
		await frames(4)
		p.global_position = at(Vector3(0,1,160))
		await frames(4)
		check(p.spare==null and unit.tool.thing==null,"一下子去了别处，手里也不带着")
		await put(Vector3(-13.2,F,-38.1))
		await frames(4)
		await press(true)
		for again in 3:
			if done(job): break
			for q in job.patches.duplicate():
				if done(job): break
				if q[2]>=1: continue
				var x: float = q[0].position.x
				var back: bool = q[0].position.z<-39.7
				await put(Vector3(x,F,-41.3 if back else -38.1))
				aim(q[0].get_child(0).global_position)
				await wait_done(job,3,q)
		await press(false)
		check(done(job) and post.row().done==1,"%s：八件都弄匀，算一件"%title)
		check(p.spare==null,"家伙放回去了")

func _码() -> void:
	milk_raw_fixture(48)
	if unit.info.id=="C1":unit.crew.boxes=4;unit.crew.commercial.boxes=4
	unit.stack = 0
	unit._fill(unit.pallet,0)
	var job = await give("码")
	for i in 4:
		await put(Vector3(6.9,F,-31.9))
		await use(job._box,"线尾的箱子")
		check(await walk([Vector3(6.6,0,-35),Vector3(4.6,0,-40.9)]),"抱到栈板跟前")
		var s: Node3D = job.props.filter(func(n): return is_instance_valid(n) and n.has_method("prompt") and n.prompt().begins_with("码上去"))[0]
		await use(s,"栈板")
	check(await wait_done(job,3) and unit.stack==4,"四箱码上，算一件")
	check(unit.pallet.get_child(4).visible and not unit.pallet.get_child(5).visible,"栈板上看得见四箱")

## 开着叉车往 to 去（单位坐标），back 是倒着开
func steer(to: Vector3, back := false, near := 0.25) -> bool:
	var f = unit.fork
	for i in 60*40:
		var q: Vector3 = f.transform.affine_inverse()*to
		if (q.x<near if not back else q.x>-near): break
		var turn := clampf(atan2(q.z,absf(q.x))*3.0,-1,1)
		p.touch_keys[KEY_W] = 0.0 if back else (1.0 if f.speed<1.3 else 0.0)
		p.touch_keys[KEY_S] = 1.0 if back and f.speed>-1.2 else 0.0
		p.touch_keys[KEY_D] = maxf(0,turn)
		p.touch_keys[KEY_A] = maxf(0,-turn)
		await physics_frame
	for k in [KEY_W,KEY_S,KEY_A,KEY_D]: p.touch_keys.erase(k)
	p.touch_keys[KEY_SPACE] = 1.0
	await frames(40)
	p.touch_keys.erase(KEY_SPACE)
	return absf((f.transform.affine_inverse()*to).x)<1.0

func _叉车() -> void:
	milk_raw_fixture(96)
	if unit.info.id=="C1":unit.stack=8;unit.crew.commercial.stack=8
	unit.bays = [true,false,true]
	var job = await give("叉车")
	check(job.bay==1,"空着的是 2 号位")
	var f = unit.fork
	await put(Vector3(-3.4,F,-40.6))
	await use(f,"叉车") if await face(f) else f.use()
	check(p.riding==f,"坐上叉车了")
	await frames(90)
	await steer(Hall.PALLET-Vector3(f.FORK,0,0),false,0.1)
	print("    叉尖离栈板 ",unit.to_local(f.tip())-Hall.PALLET)
	p.touch_keys[KEY_Q] = 1.0
	await frames(50)
	p.touch_keys.erase(KEY_Q)
	check(f.load_==unit.pallet,"叉子插进栈板，举起来了")
	await steer(Hall.BAYS[1]-Vector3(f.FORK,0,0),false,0.1)
	p.touch_keys[KEY_C] = 1.0
	await frames(90)
	p.touch_keys.erase(KEY_C)
	check(f.load_==null,"落到底，放下了")
	print("    栈板离黄框 ",unit.pallet.position-Hall.BAYS[1])
	await steer(Vector3(12,F,-42.3),true)
	check(await wait_done(job,4),"退出来，算一件")
	check(unit.bays[1] and unit._bay_boards[1].visible,"2 号位上看得见那板货")
	check(p.riding==null,"人下了车")

func _接罐() -> void:
	const Supply := preload("res://脚本/供货链账.gd")
	var farm: Dictionary = preload("res://脚本/农场账.gd").book(p.life)
	var hour: float = travel.day_night.date*24.0+travel.day_night.hour
	var arrived: Array = [hour-1.0,376.0,1]
	if unit._farm_supply:
		var now := floori(hour)
		check(Supply.deposit(p.life,"farm_milk","milk_raw",376,"test-milk-source",now-2),"真实接奶测试牧场原料")
		var id := Supply.reserve(p.life,"milk_raw",376,"test-milk-truck",now-2)
		check(Supply.loaded(p.life,id) and Supply.depart(p.life,id,now-2,now-1) and Supply.arrive(p.life,id,"c1",now-1,true),"接罐测试车真实到厂未验收")
		arrived.append(id)
		check(Supply.available(p.life,"c1","milk_raw")==0,"挂管前未重复签收入仓")
	farm.milk.runs = [arrived,[hour+1.0,320.0,0]]
	var job = await give("接罐")
	check(job.brief.contains("星兜沟农场") and job.brief.contains("376 公斤") and job.brief.contains("你的名"),"来的是农场那车奶，单子上有我的名")
	await put(Vector3(23.8,F,-34.6))
	await use(job._end,"管头")
	check(await walk([Vector3(24.6,0,-32.8)]),"拖到车尾")
	var port: Node3D = job.props.filter(func(n): return n.has_method("prompt") and n.prompt()=="把管头接到车尾")[0]
	await use(port,"车尾")
	check(job.state=="开","接上了")
	await put(Vector3(23.7,F,-33.8))
	var valve: Node3D = job.props.filter(func(n): return n.has_method("prompt") and n.prompt()=="开阀")[0]
	await use(valve,"阀门")
	check(await until(func(): return job.full>0.9,20),"奶灌上来了")
	await use(valve,"阀门")
	check(job.state=="拔" and job.loss==0,"到线关上，没溢")
	await put(Vector3(24.6,F,-32.8))
	await use(port,"车尾")
	check(job.state=="挂" and job.carrying(),"管头拔下来")
	check(await walk([Vector3(23.7,0,-33.7)]),"拖回墙边")
	await use(valve,"墙上的挂钩")
	check(done(job) and post.row().done==1,"挂好，算一件")
	check(farm.milk.runs==[[hour+1.0,320.0,0]],"收过的车次销账，路上的车次保留")
	if unit._farm_supply:
		check(Supply.available(p.life,"c1","milk_raw")==376,"真实玩家挂管完成才唯一签收376公斤")
		var api: Variant = preload("res://脚本/农场账.gd")
		check(not api.milk_taken(p.life,arrived,hour) and Supply.available(p.life,"c1","milk_raw")==376,"旧运单重复挂管不能再入货")

func _走开() -> void:
	var job = await give("上料")
	await put(Vector3(-17.9,F,-37.4))
	await use(job.props[0],"料")
	await put(Vector3(-2,F,-15))
	check(p.spare==unit.tool,"抱着走出车间也行")
	p.global_position = at(Vector3(0,1,60))
	check(await until(func(): return post.piece==null,60),"走远了，活归同事")
	check(p.spare==null and post.duty,"手里空了，人还算在岗")
	check(unit._inner.get_children().filter(func(n): return n.has_method("prompt") and n.prompt().begins_with("抱起")).is_empty(),"地上没留下东西")
	unit._last = ""
	p.global_position = at(Vector3(-2,0.5,-15))
	check(await until(func(): return post.piece!=null,30),"回来接着派")

func _抽检() -> void:
	const Art := preload("res://脚本/制造业美术.gd")
	for title in unit.Table.PLANTS:
		await start(title)
		var job = await give("抽检")
		await put(Vector3(-5.3,F,-45.5))
		check(unit._rotors.size()==3 and unit._status_lamps.size()==2,"%s：运行装置已经搭好"%title)
		check(unit._drive_rotors.size()==3 and unit._inside.filter(func(l): return l is SpotLight3D).size()==4,"%s：实体驱动轮与四组定向灯已搭好"%title)
		var phase: float = unit._belt_surface.get_shader_parameter("offset")
		check(unit._ceiling_spots.size()==8 and unit._ceiling_fixture.multimesh.instance_count==15 and unit._ceiling_mat.emission_enabled,"%s：八组顶灯与十五块发光灯管已搭建"%title)
		check(unit._line_rollers.size()==7,"%s：实际运输横辊已搭建"%title)
		var roller: Basis = unit._line_rollers[0].basis
		var wheel: Basis = unit._drive_rotors[0].basis
		var before: float = unit._rotors[0].rotation.y
		await frames(15)
		check(not is_equal_approx(unit._rotors[0].rotation.y,before),"运转风扇有动态")
		check(not is_equal_approx(phase,unit._belt) and is_equal_approx(unit._belt_surface.get_shader_parameter("offset"),unit._belt),"带面随货物同步移动")
		phase = unit._belt
		check(not unit._drive_rotors[0].basis.is_equal_approx(wheel),"皮带驱动轮随设备转动")
		check(not unit._line_rollers[0].basis.is_equal_approx(roller),"生产线横辊真实转动")
		unit.power(false)
		before = unit._rotors[0].rotation.y
		wheel = unit._drive_rotors[0].basis
		roller = unit._line_rollers[0].basis
		await frames(15)
		check(not unit._tube_lights.visible and is_equal_approx(phase,unit._belt_surface.get_shader_parameter("offset")),"断电灭灯且带面停留原位")
		check(is_equal_approx(unit._rotors[0].rotation.y,before),"停电不再运转")
		check(unit._drive_rotors[0].basis.is_equal_approx(wheel) and unit._inside.all(func(l): return not l.visible),"停电驱动轮停且定向灯灭")
		check(unit._line_rollers[0].basis.is_equal_approx(roller) and not unit._ceiling_mat.emission_enabled and unit._ceiling_spots.all(func(l): return not l.visible),"停电时横辊静止、顶灯光斑及灯带全部熄灭")
		unit.power(true)
		check(unit._tube_lights.visible,"复电后灯管点亮")
		check(unit._ceiling_mat.emission_enabled and unit._ceiling_spots.all(func(l): return l.visible),"重新推闸顶灯全亮")
		for i in 3:
			await put(Vector3(Art.SAMPLE.x,F,-45.5))
			if not await use(job.sample,"待检样件"): break
			check(job.carrying(),"把实际样件抱起来")
			await put(Vector3(Art.CHECK.x,F,-45.5))
			if not await use(job.reader,"模拟量检仪"): break
			check(job.phase==1 and not job.carrying(),"放上仪表，实体和读数出现")
			if not await use(job.take_spot,"取回读完的样件"): break
			check(job.phase==2 and job.carrying(),"取回实际样件")
			var good: bool = job.reading>=job.spec[3] and job.reading<=job.spec[4]
			var right := good if title!="水岸乳品厂" or i!=0 else not good
			var tray: Node3D = job.trays[right]
			await put(Vector3(tray.position.x,F,-45.5))
			if not await use(tray,"合格或待复核实体托盘"): break
			if title=="水岸乳品厂" and i==0: check(is_equal_approx(job.loss,0.2),"错误分流实际产生工钱扣减")
			await frames(2)
		check(done(job) and post.row().done==1,"%s：完成三件抽检且有工钱"%title)
		check(unit.qc_passed+unit.qc_rejected+unit.qc_errors==3,"产线公布三件实际分流结果")
		check(unit.qc_errors==(1 if title=="水岸乳品厂" else 0),"错分可纠正并扣工钱")
		if post.piece: post._put_down()
		job = await give("抽检")
		await put(Vector3(Art.SAMPLE.x,F,-45.5))
		if await use(job.sample,"再拿一件样件"):
			check(job.carrying(),"可再次抽样")
			post._put_down()
			await frames(3)
			check(p.spare==null and unit.tool.thing==null,"半路离岗时手中道具收好")
		post.reset()

func _合装() -> void:
	const Cell := preload("res://脚本/制造合装.gd")
	for title in unit.Table.PLANTS:
		await start(title)
		var job = await give("合装")
		check(unit._cell_panel.text.contains(job.recipe.names[job.wanted]),"%s：实体订单显示正确型号"%title)
		# 首厂故意拿错，验证真实退料并扣薪，而非自动跳过。
		if title=="水岸乳品厂":
			var wrong: Node3D = job.inputs[1-job.wanted]
			await put(Vector3(wrong.position.x,F,-41.33))
			await use(wrong,"错型号备件")
			await put(Vector3(Cell.JIG.x,F,-41.33))
			await use(job.fixture,"尝试合装错型号")
			check(job.stage==0 and not job.carrying() and job.mistakes==1 and job.loss>0,"错型号原位退回，实际扣薪")
		for i in 3:
			var wanted: Node3D = job.inputs[job.wanted]
			await put(Vector3(wanted.position.x,F,-41.33))
			if not await use(wanted,"拿取订单对应备件"): break
			check(job.carrying(),"实际抱起配件")
			check(await walk([Vector3(Cell.JIG.x,0,-41.33)]),"抱着配件沿工位正面自由走动")
			if not await use(job.fixture,"放入合装台"): break
			check(job.stage==i+1 and job.fitted.size()==i+1,"实际部件模型逐件出现")
		check(job.phase==1,"三件到位后进入手动收尾")
		if job.phase!=1:
			post._put_down()
			continue
		check(await face(job.fixture),"对准收尾操作位")
		await press(true)
		await frames(24)
		await press(false)
		var partial: float = job.held_time
		check(partial>0 and partial<job.recipe.seconds,"按住才有操作进度")
		if title=="水岸乳品厂":
			unit.power(false)
			await press(true)
			await frames(30)
			await press(false)
			check(is_equal_approx(partial,job.held_time),"停电时手动设备不再推进")
			unit.power(true)
			await frames(3)
		await put(Vector3(-14.8,F,-39.4))
		await frames(30)
		check(is_equal_approx(partial,job.held_time),"中途离开不会自动完成")
		await put(Vector3(Cell.JIG.x,F,-41.33))
		check(await face(job.fixture),"返回继续操作")
		await press(true)
		check(await until(func(): return job.phase==2,6),"继续到完成，成品实体出现")
		await press(false)
		if job.phase!=2:
			post._put_down()
			continue
		if await use(job.final_piece,"抱起合装成品"):
			check(job.carrying(),"真实成品在手中")
			await put(Vector3(Cell.OUT.x,F,-41.33))
			await use(job.out_spot,"送到出件格")
		var expected: int = 1 if title=="水岸乳品厂" else 0
		check(done(job) and post.row().done==1,"%s：整件合装记工钱"%title)
		check(unit.cell_done==1 and unit.cell_mistakes==expected and unit._cell_product.visible,"出件实体与累计板相符")
		if post.piece: post._put_down()
		job = await give("合装")
		var item: Node3D = job.inputs[0]
		await put(Vector3(item.position.x,F,-41.33))
		if await use(item,"再拿配件后离岗"):
			post._put_down()
			await frames(3)
			check(p.spare==null and unit.tool.thing==null,"离岗不会残留手中部件")
		post.reset()

func _花样() -> void:
	const Book := preload("res://脚本/行业账.gd")
	unit = travel.city.crafts
	p.global_position = at(Vector3(0,1,4))
	await until(func(): return unit.masters.size()==3,20)
	for title in ["银镯子","皮画","奶豆腐"]:
		var sample_spot: Node3D = unit._sample_spots[title][1]
		await put(Vector3(3.05,F,sample_spot.position.z))
		if not await use(sample_spot,"实物花样 "+title): continue
		check(unit._style[title]==1,"花样选择通过实体陈列架")
		var m = unit.benches[title]
		await put(Vector3(m.position.x,F,-1.9))
		if not await use(m.spot,"按选中花样制作"): continue
		await tap(KEY_1)
		check(unit.making[title].style==1,"工序得到选中的样式")
		await _stroke(m)
		check(unit._progress[title].mesh==unit._ware(title,1) and unit._progress[title].visible,"半成品模型使用所选款式")
		await _stroke(m)
		await _stroke(m)
		check(ui.asks.asking(),"三道工序后可留或出售")
		if title=="奶豆腐": p.life.data.food=8
		await tap(KEY_1)
		check(unit.kept(title)==1 and unit._shelf[title][0].mesh==unit._ware(title,1),"保留款式真实显示在作品架")
		check(p.life.data.trade.craft_patterns[title]==[1],"保留款式写入存档")
	check(Book.valid(p.life.data.trade) and Book.valid({}),"新版与旧存档均通过校验")
	check(not Book.valid({"crafts":{"皮画":1},"craft_patterns":{"皮画":[7]}}),"拒绝非法样式值")
	var packed: Dictionary = bytes_to_var(var_to_bytes(p.life.data.duplicate(true)))
	check(Life.valid(packed),"完整人生存档二进制往返后能校验")
	p.life.restore({"life":packed})
	await frames(4)
	for title in ["银镯子","皮画","奶豆腐"]:
		check(unit.kept(title)==1 and unit._shelf[title][0].mesh==unit._ware(title,1),"读取存档后 %s 仍是所选款式"%title)

func _制造细节() -> void:
	await start("牧歌制药厂")
	await give("挑")
	post._put_down()
	await put(Vector3(4.2,F,-44.4))
	aim(at(Vector3(4.2,1.2,-49.0)))
	p.touch_keys[KEY_W] = 1.0
	await frames(110)
	p.touch_keys.erase(KEY_W)
	check(me().z>-46.9,"洁净区前玻璃有真实碰撞")
	await put(Vector3(-1.7,F,-48.8))
	aim(at(Vector3(2,1.2,-48.8)))
	p.touch_keys[KEY_W] = 1.0
	await frames(110)
	p.touch_keys.erase(KEY_W)
	check(me().x<-0.2,"无法从洁净区侧边绕入")
	post.reset()
	unit = travel.city.crafts
	p.global_position = at(Vector3(0,1,4))
	await until(func(): return unit.masters.size()==3,20)
	for title in ["皮画","奶豆腐"]:
		var m = unit.benches[title]
		await put(Vector3(m.position.x,F,-1.9))
		var had: int = p.life.data.cash
		if not await use(m.spot,title+"案子"): continue
		check(ui.asks.asking(),"师傅问是否制作")
		await tap(KEY_1)
		check(p.life.data.cash==had-unit.CRAFTS[title][0],"付各自的料钱")
		check(unit._stage_sign[title].text.contains(unit.STAGES[title][0]),"第一道工序牌显示")
		# 开始加工后可起身走开，回来继续。
		await _stroke(m)
		check(unit.making[title].n==1 and unit._progress[title].visible,"实际半成品可见")
		await put(Vector3(0,F,3))
		await frames(60)
		check(unit.making[title].n==1,"离开案子时不自动播放后续工序")
		await put(Vector3(m.position.x,F,-1.9))
		check(await face(m.spot),"回来仍能继续操作")
		await _stroke(m)
		await _stroke(m)
		check(ui.asks.asking(),"完成三道工序")
		had = p.life.data.cash
		await tap(KEY_2)
		check(p.life.data.cash>had and not unit._progress[title].visible,"出售成品并清理半成品")

func _下班() -> void:
	await give("码")
	ui.day_night.hour = 23.5
	await frames(60)
	check(not unit.workers[0][0].visible and not unit._inside[0].visible,"十一点后人走灯灭")
	ui.day_night.hour = 0.2
	check(await until(func(): return not post.duty,5),"太晚了自动收工")
	await put(Vector3(-2,F,-23))
	check(unit._gate_body.collision_layer==3,"夜里车间关着")

func _发车() -> void:
	var ways := {}
	for title in unit.Table.PLANTS:
		await start(title)
		# 叉车段已经把乳品厂的三个库位装满，先让上一趟车归位。
		if unit._on_road>0:
			unit._on_road = 241
			unit._trip = []
			await frames(3)
		await put(Vector3(-15,F,-9))   # 别站在车道上，车会等人
		unit.bays = [false,false,false]
		unit._bay_real = [0,0,0]
		unit.crew.commercial.stack = 0
		for i in 3:
			unit.stack = unit.FULL
			unit.store(i)
		check(unit._leaving>0,"%s 三板齐了，准备装车"%title)
		check(await until(func(): return unit._on_road>0,10),"　货车动了")
		check(unit.bays==[false,false,false],"　库位腾空")
		var own: bool = not unit._trip.is_empty()
		ways[title] = "门前小街" if own else "大路"
		var top := 0.0
		var was := Vector3.INF
		var body = func(): return unit._parked if own else unit.truck.ride
		var out := false
		for i in 60*45:
			await physics_frame
			var n = body.call()
			if not is_instance_valid(n): break
			var q: Vector3 = unit.to_local(n.global_position)
			if was!=Vector3.INF: top = maxf(top,was.distance_to(q))
			was = q
			if q.z>4:
				out = true
				break
		check(out,"　从大门开出去（走%s）"%ways[title])
		check(top<1.0,"　一路没有跳着走（一步最多 %.2f 米）"%top)
		check(await until(func(): return unit._shutter.visible and is_zero_approx(unit._shutter.position.y),2),"　卷帘完全放下")
		if own: check(await until(func(): return not unit._parked.visible,40),"　沿街开走了")
		unit._on_road = 241
		unit._trip = []
		await frames(3)
		check(unit._parked.visible and unit._parked.position.is_equal_approx(unit.TRUCK.origin),"　回头又停好一辆")
		check(unit._shutter.position.y>0 and unit._shutter.position.y<3.3,"　回车时卷帘正在上升")
		check(await until(func(): return not unit._shutter.visible,2),"　卷帘收回")

## 厂里发出的货：先到物流园，跟店里下一回补货上架；看得见、写着哪天产的，拿了付钱就少一件
func _供货() -> void:
	var E = load("res://脚本/店铺经营.gd")
	var log = ui.freight
	log.auto = false
	var was: bool = p.life.data.enabled
	p.life.data.enabled = true
	p.life.data.shops = E.create(DayNight.day_of(2026,10,14)*24+14)   # 开局抽到的日子可能比这天晚，账不会倒着走
	p.life.data.shops.stores.x01.stock = {"零食":20,"饮料":20,"洗漱包":20}
	for title in ["水岸乳品厂","光明食品厂","星月家具厂"]:
		await start(title)
		await put(Vector3(-15,F,-9))
		unit.bays = [false,false,false]
		unit._bay_real = [0,0,0]
		unit.crew.commercial.stack = 0
		for i in 3:
			unit.stack = unit.FULL
			unit.store(i)
		check(await until(func(): return unit._on_road>0,10),"%s发车"%title)
	var shop = log.street.shopping
	var street = shop.street
	var r: Dictionary = shop.record("x01")
	var item := "饮料"
	check(r.get("depot",{}).is_empty(),"练习栈板货车不虚构饮料或零食供货")
	# 老档历史到货仍能配送上架；新实际成品由制造供货测试及跨行业运输检查覆盖。
	E.ship(p.life.data.shops,"x01","饮料",24,ui.day_night.date*24+14)
	E.ship(p.life.data.shops,"x01","零食",24,ui.day_night.date*24+14)
	r = shop.record("x01")
	check(r.get("depot",{}).size()==2 and r.depot[item][0][0]==24,"老档奶和月饼仍在物流园等着，家具不进便利店 %s"%[r.get("depot")])
	check(E.count(E.made(r,item))==0 and not shop.cards[item].visible,"车刚走，架上还没有")
	# 当天已经下的单不带这批：几点能装车看钟点
	var cut: Dictionary = p.life.data.shops.duplicate(true)
	var c: Dictionary = cut.stores.x01
	c.erase("way")
	c.stock[item] = 0
	E.order_goods(cut,"x01",1.0,ui.day_night.date*24+15)
	E.receive(cut,"x01")
	check(c.stock[item]==35 and E.count(E.made(c,item))==0 and c.depot[item][0][0]==24,"还没拉到物流园的，赶不上这趟")
	# 第二天清早下单，货车真的送进门
	ui.day_night.date += 1
	ui.day_night.hour = 6.5
	street.sync()
	r = shop.record("x01")
	check(r.has("way") and r.has("asked"),"清早下了单")
	r.stock[item] = 5
	r.way[item] = 30
	var cash: int = r.cash
	var spent: int = r.way.keys().reduce(func(n,k): return n+r.way[k]*E.SHOPS.x01.goods[k][0],0)
	log.deliver("x01")
	check(r.stock[item]==35 and E.count(E.made(r,item))==24 and not r.get("depot",{}).has(item),"送到：架上 35 件，24 件是水岸鲜奶")
	check(cash-r.cash==spent,"货款照旧")
	var milk: Mesh = Hall.piece("奶")
	var seen = func(): return shop.slots[item].filter(func(n): return n.visible and n.mesh==milk).size()
	check(seen.call()==24 and shop.cards[item].visible and shop.cards[item].get_child(-1).text=="水岸乳品厂　10月14日产","看得见 24 只奶瓶，牌子：%s"%shop.cards[item].get_child(-1).text)
	check(E.valid(p.life.data.shops) and load("res://脚本/生存.gd").valid(p.life.data),"存得进档")
	var again = bytes_to_var(var_to_bytes(p.life.data.shops))
	check(again==p.life.data.shops and E.valid(again),"读回来一样")
	# 真走过去拿一瓶、放回、再拿、付钱
	var room: Node3D = street.rooms["便利店"]
	var rack: Node3D = shop.slots[item][0].get_parent()
	p.life.data.water = 0
	p.life.data.cash = 50
	var reach = func():
		p.velocity = Vector3.ZERO
		p.global_position = room.to_global(rack.position+Vector3(0,-0.95,1.5))
		await frames(20)
		aim(shop.slots[item][3].global_position+Vector3.UP*0.1)
		await frames(4)
	await reach.call()
	check(p.target==rack and p.target.prompt().contains("水岸鲜奶（10月14日产）"),"对准了：%s"%(p.target.prompt() if p.target else "空"))
	await tap(KEY_E)
	check(shop.picked.size()==1 and shop.picked[0][2]==ui.day_night.date-1 and seen.call()==23,"拿下一瓶，架上少一只")
	check(shop.bag.get_children().any(func(n): return n is MeshInstance3D and n.mesh==milk),"篮里是奶瓶")
	shop.put_back(item)
	check(seen.call()==24,"放回去又是 24 只")
	await reach.call()
	await tap(KEY_E)
	p.global_position = room.to_global(Vector3(0,0.06,-0.9))
	await frames(20)
	shop.checkout("x01")
	check(await until(func(): return shop.queue=="付款",8),"店员扫了码")
	shop.checkout("x01")
	check(p.life.data.water==1 and p.life.data.cash==47 and r.stock[item]==34 and E.count(E.made(r,item))==23 and seen.call()==23,"付了 3 块，账上架上都少一瓶")
	# 客人慢慢买走
	ui.day_night.hour = 20
	street.sync()
	var left: int = E.count(E.made(shop.record("x01"),item))
	check(left<23 and left<=shop.record("x01").stock[item] and seen.call()==left,"到晚上还剩 %d 瓶"%left)
	# 走开没人看见，到点也算送到；老存档没有这几项照样认
	ui.day_night.date += 6
	street.sync()
	r = shop.record("x01")
	check(E.count(E.made(r,item))==0 and not shop.cards[item].visible,"过几天卖光了，牌子也收了")
	E.ship(p.life.data.shops,"x01",item,24,ui.day_night.date*24+20)
	ui.day_night.date += 1
	ui.day_night.hour = 10
	street.sync()
	check(E.count(E.made(shop.record("x01"),item))>0,"没人看着，第二天九点也上了架")
	var bad: Dictionary = p.life.data.shops.duplicate(true)
	bad.stores.x01.made = {"饮料":[["多",1]]}
	check(not E.valid(bad) and E.valid(E.create(100)),"坏账不认，老账认")
	log.auto = true
	p.life.data.enabled = was

func _各厂() -> void:
	for title in unit.Table.PLANTS:
		await start(title)
		check(unit.ready_ and unit.workers.size()==4,"%s 里头搭起来了"%title)
		for kind in unit.info.work:
			var job = await give(kind)
			await frames(20)
			check(post.piece==job and job.title!="" and job.step()!="","　%s 派得出去：%s"%[kind,job.brief])
			post._put_down()
			await frames(2)
			check(p.spare==null and not unit.outage and unit.running,"　%s 撂下收拾得干净"%kind)
		post.reset()

func _挡车() -> void:
	await put(Vector3(10,F,-9))
	unit._parked.position = Vector3(20,F,-9)
	unit._parked.rotation.y = PI/2
	unit._trip = [Vector3(3,F,-9)]
	unit._on_road = 1
	await frames(240)
	var x: float = unit._parked.position.x
	check(x>12.5 and x<19.5,"人站在前头，车停下等（离人 %.1f 米）"%(x-10))
	await put(Vector3(10,F,-16))
	check(await until(func(): return unit._parked.position.x<8,8),"让开就接着走")

func _收搭() -> void:
	var first: int = unit._inner.get_child_count()
	for i in 2:
		p.global_position = at(Vector3(0,1,500))
		check(await until(func(): return not unit.ready_,5) and unit._inner==null,"走远了收掉")
		p.global_position = at(Vector3(0,1,-8))
		check(await until(func(): return unit.ready_,20),"走回来又搭好")
	check(unit._inner.get_child_count()==first,"跟头一回一样多东西")

func _手作() -> void:
	unit = travel.city.crafts
	p.global_position = at(Vector3(0,1,9))
	await until(func(): return unit.masters.size()==3,20)
	check(unit.masters.size()==3,"三位师傅都在")
	check(await walk([Vector3(0,0,3),Vector3(-3.4,0,-1.9)]),"从街上走进铺子，走到银器案子前")
	for turn in 2:
		var m = unit.benches["银镯子"]
		var had: int = p.life.data.cash
		await use(m.spot,"银器案子")
		check(ui.asks.asking(),"师傅问做不做")
		await tap(KEY_1)
		check(p.life.data.cash==had-20,"付了料钱")
		for i in 3: await _stroke(m)
		check(ui.asks.asking(),"三遍做完，问留不留")
		if turn==0:
			await tap(KEY_1)
			check(unit.kept("银镯子")==1 and unit._shelf["银镯子"][0].visible,"留下的摆在架子上")
		else:
			had = p.life.data.cash
			await tap(KEY_2)
			check(p.life.data.cash==had+48,"卖了 ¥48")

func _存档() -> void:
	post.row(true).on = true
	post.row(true).owed = 37
	p.life.data.trade.crafts = {"皮画":2}
	var saved = JSON.parse_string(JSON.stringify(p.life.data.trade))
	var Book := preload("res://脚本/行业账.gd")
	check(Book.valid(p.life.data.trade),"现在的账认得")
	check(Book.valid({}) and Book.valid({"work":{}}),"老存档没有手作这一项也认得")
	check(not Book.valid({"crafts":{"皮画":-1}}) and not Book.valid({"crafts":[]}),"坏账不认")
	check(saved.crafts["皮画"]==2,"存取一遍还在")
	p.life.restored.emit()
	await frames(3)
	check(not post.duty and post.piece==null and post.row().owed==37,"读档后手里清空，欠的钱还在")

func _手机() -> void:
	ui.phone.open()
	ui.phone.page = "求职"
	ui.phone.refresh()
	await frames(3)
	for title in unit.Table.PLANTS: check(ui.phone.rows.any(func(r): return r.get("code","")=="去"+title) and ui.atlas.places.has(title),"求职页列着%s，导航得到"%title)
	for title in ["农场大棚","奶牛牧场"]:
		check(ui.phone.rows.any(func(r): return r.get("code","")=="去"+title) and ui.atlas.places.has(title),"城里也能从求职页导航到%s"%title)
	ui.phone.close()

## NPC 实际走路、生产库存、停机恢复、玩家实体交接与放弃还箱。
func _班组() -> void:
	const Crew := preload("res://脚本/制造班组.gd")
	for title in unit.Table.PLANTS:
		await start(title)
		await put(Vector3(-2,F,-23.2))
		var c = unit.crew
		c.setup()
		c.raw = 3
		c.wip = 0
		c.passed = 0
		c.boxes = 0
		c.reserved = 0
		for key in c.commercial: c.commercial[key] = 0
		if unit.info.id=="C1":milk_raw_fixture(120)
		unit.stack = 0
		unit._fill(unit.pallet,0)
		for i in unit.workers.size():
			unit.workers[i][0].position = unit.workers[i][1]
			var from: Vector3 = unit.workers[i][1]
			for v: Vector3 in c.path(i,Crew.ROLES[i]):
				var query := PhysicsRayQueryParameters3D.create(unit.to_global(from+Vector3.UP*0.75),unit.to_global(v+Vector3.UP*0.75),1)
				var hit: Dictionary = unit.get_world_3d().direct_space_state.intersect_ray(query)
				check(hit.is_empty(),"%s %s实走路径不穿墙（%s）"%[title,Crew.ROLES[i],str(hit.get("collider","空"))])
				from = v
		var from: Vector3 = unit.workers[1][1]
		for v: Vector3 in c.path(1,"复核"):
			var query := PhysicsRayQueryParameters3D.create(unit.to_global(from+Vector3.UP*0.75),unit.to_global(v+Vector3.UP*0.75),1)
			var hit: Dictionary = unit.get_world_3d().direct_space_state.intersect_ray(query)
			check(hit.is_empty(),"%s 次品转运路线通畅（%s）"%[title,str(hit.get("collider","空"))])
			from = v
		from = unit.workers[3][1]
		for v: Vector3 in c.path(3,"入库"):
			var query := PhysicsRayQueryParameters3D.create(unit.to_global(from+Vector3.UP*0.75),unit.to_global(v+Vector3.UP*0.75),1)
			var hit: Dictionary = unit.get_world_3d().direct_space_state.intersect_ray(query)
			check(hit.is_empty(),"%s 码垛搬运路线通畅（%s）"%[title,str(hit.get("collider","空"))])
			from = v
		await frames(144)
		check(unit.workers[0][0].position.distance_to(unit.workers[0][1])>0.5,"%s 备料工真的离开原站位"%title)
		var before: Vector3 = unit.workers[0][0].position
		unit.power(false)
		await frames(100)
		check(unit.workers[0][0].position.is_equal_approx(before),"%s 停机后暂停带料动作"%title)
		check(c.words(0,unit).contains("跳闸"),"%s 工人反馈当前故障"%title)
		unit.power(true)
		await frames(90)
		check(unit.workers[0][0].position.distance_to(before)>0.4,"%s 来电后继续原来的动作"%title)
		check(unit.workers[0][3] is MeshInstance3D,"%s 有手中实际搬运实体"%title)
	await start("水岸乳品厂")
	milk_raw_fixture(300)
	await put(Vector3(-2,F,-23.2))
	var c = unit.crew
	c.setup()
	c.raw = 3
	c.wip = 0
	c.passed = 0
	c.boxes = 0
	c.reserved = 0
	c.delivered = 0
	unit.stack = 0
	unit._fill(unit.pallet,0)
	for i in unit.workers.size(): unit.workers[i][0].position = unit.workers[i][1]
	check(await until(func(): return c.delivered>0,110),"无人上班时，备料、加工、质检、装箱并实际送到栈板")
	check(unit.stack>0 and unit.pallet.get_child(1).visible and c.inspected>0,"NPC 的运货真正增加实体栈板库存")
	# 把真实 NPC 待交接库存补到两箱，验证玩家专属预留。
	c.boxes = 2
	if unit.info.id=="C1":c.commercial.boxes=2
	unit.stack = 0
	unit._fill(unit.pallet,0)
	var job = await give("交接")
	check(c.reserved==2 and c.boxes<=1,"两箱预留，NPC 不可重复领取")
	await put(Vector3(6.9,F,-31.9))
	await use(job.carton,"接班组成品箱")
	check(job.carrying(),"玩家拿到了实体纸箱")
	await put(Vector3(4.6,F,-40.9))
	await use(job.target,"未核对批号就送箱")
	check(job.delivered==0 and job.carrying(),"没核过批号不能提交")
	await put(Vector3(-3.8,F,-45.2))
	await use(job.checker,"核对批号台")
	check(job.checked,"实际核对成功")
	await put(Vector3(4.6,F,-40.9))
	await use(job.target,"确认后码上栈板")
	check(job.delivered==1 and c.reserved==1 and unit.stack==1,"一箱交接成功，预留和栈板同步")
	var remaining: int = c.boxes
	post._put_down()
	await frames(3)
	check(c.reserved==0 and c.boxes>=remaining+1,"中途走开未交的箱退回，已交的保留")
	check(p.spare==null and unit.stack==1,"交接放弃不丢道具和已交库存")
	c.boxes = 2
	if unit.info.id=="C1":c.commercial.boxes=2
	var paid: int = post.row().owed
	job = await give("交接")
	for i in 2:
		await put(Vector3(6.9,F,-31.9))
		await use(job.carton,"第二次接箱")
		await put(Vector3(-3.8,F,-45.2))
		await use(job.checker,"后排核对批号")
		await put(Vector3(4.6,F,-40.9))
		await use(job.target,"核对后码垛")
	check(await wait_done(job,4) and c.reserved==0 and unit.stack==3,"两箱交接完成，库存守恒")
	check(post.row().owed>paid and c.player_delivered>=3,"完成才结计件工资，且记录玩家贡献")
	post.reset()
	var stock: int = c.boxes+c.raw+c.wip+c.passed+c.npc_box+c.order_reserved
	ui.day_night.hour = 23.5
	await frames(60)
	check(not unit.workers[0][0].visible,"收工不在车间继续移动")
	check(c.boxes+c.raw+c.wip+c.passed+c.npc_box+c.order_reserved==stock,"夜间不凭空生成或消耗库存")
	ui.day_night.hour = 14.0
	await frames(180)
	check(unit.workers[0][0].visible,"下一班回来继续工作")
	c.setup()
	c.raw = 0
	for i in unit.workers.size(): unit.workers[i][0].position = unit.workers[i][1]
	# 玩家站在正前方时，工友让路；没有强制推动或穿过玩家。
	await put(Vector3(-16.4,F,-29.1))
	await frames(100)
	check(c.crew[0].wait and unit.workers[0][0].position.distance_to(unit.workers[0][1])<0.25,"玩家挡着搬运路径，工友停等")
	await put(Vector3(-2,F,-23.2))
	await frames(120)
	check(not c.crew[0].wait and unit.workers[0][0].position.distance_to(unit.workers[0][1])>0.5,"玩家让开，工友恢复搬运")
	c.setup()
	for i in unit.workers.size(): unit.workers[i][0].position = unit.workers[i][1]
	ui.day_night.hour = 12.06
	await frames(150)
	check(c.crew[0].mode=="休息" and c.crew[1].mode!="休息","午间按工位错峰休息，不是全员同时停产")
	ui.day_night.hour = 14.0
	await frames(180)
	check(c.crew[0].mode=="休息" or c.crew[0].mode=="备料" or c.crew[0].phase==0,"休息结束，回到原岗位再接活")
	# 先退回当前订单在途库存，再布置原班组满仓测试夹具。
	unit.orders.reset()
	await frames(2)
	unit.stack = unit.FULL
	unit._fill(unit.pallet,unit.stack)
	c.boxes = c.LIMIT
	c.passed = c.LIMIT
	c.wip = c.LIMIT
	c.raw = c.LIMIT
	c.setup()
	for i in unit.workers.size(): unit.workers[i][0].position = unit.workers[i][1]
	await frames(300)
	check(c.boxes==c.LIMIT and c.raw==c.LIMIT and c.passed==c.LIMIT and c.wip==c.LIMIT and unit.stack==unit.FULL,"满板和上游满仓时真实背压，NPC 停止凭空产货")
	c.setup()
	c.wip = 1
	c.passed = 0
	if unit.info.id=="C1":c.commercial.wip=1;c.commercial.passed=0
	c.inspected = 6
	var before_reject: int = c.rejected
	for i in unit.workers.size(): unit.workers[i][0].position = unit.workers[i][1]
	check(await until(func(): return c.crew[1].held and c.crew[1].mode=="复核",12),"不合格件由质检工亲自搬去复核筐")
	check(unit.workers[1][3].mesh==Hall.piece(unit.info.make,1),"同事手中实际是不合格件模型")
	check(await until(func(): return c.rejected>before_reject,25),"红筐交付后才计入复核库存")
