extends SceneTree
## 医院一层层走：外头几层里头就几层，坐电梯、爬楼梯，进屋子，动手用东西，走远了还原。
## 要开窗口跑（无界面模式读不到批量楼房），画面关着、不抢焦点，几项可以同时跑：
##   $env:DREAM_TEST=1; Godot --path . --windowed --resolution 320x180 --disable-vsync --fixed-fps 60 --audio-driver Dummy --script res://工具/医院楼层测试.gd -- 门诊
## 后面写 名册、门诊、住院低层、住院中层、住院高层、急诊、医技、发热、体检、楼梯、看病、存档、附属2和3、附属4和5、附属6和7、附属8和9、附属楼梯、附属看病、附属存档 只测一项；不写全测。
const Folk := preload("res://脚本/户籍.gd")
const Saves := preload("res://脚本/存档.gd")
const Plan := preload("res://脚本/医院分科.gd")
var fails := 0
var ui
var p: Player
var world: Travel
var city: City
var T
var day: DayNight
var said := ""

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	run.call_deferred()

func check(value: bool,label: String) -> bool:
	print(("通过  " if value else "失败  ")+label)
	if not value: fails += 1
	return value

func frames(n: int) -> void: for i in n: await physics_frame

func run() -> void:
	if DisplayServer.get_name()=="headless":
		print("失败  这个测试要开窗口跑，去掉 --headless")
		quit(1)
		return
	change_scene_to_file("res://场景/主场景.tscn")
	await frames(30)
	root.disable_3d = true
	ui = current_scene.get_node("界面")
	world = ui.travel
	city = world.city
	T = city.tenants
	p = ui.player
	day = world.day_night
	day.running = false
	day.date = 20804
	day.hour = 10.5
	await world.go(true,city.get_node("进城的地方"))
	world.notice.connect(func(words): said = words)
	var want := OS.get_cmdline_user_args()
	if want.is_empty(): want = ["名册","门诊","住院低层","住院中层","住院高层","急诊","医技","发热","体检","楼梯","看病","存档","附属2和3","附属4和5","附属6和7","附属8和9","附属楼梯","附属看病","附属存档"]
	for k in want:
		match k:
			"名册": roster()
			"门诊": await rounds("鸿雁医院","门诊")
			"住院低层": await rounds("鸿雁医院","住院",[2,3,4])
			"住院中层": await rounds("鸿雁医院","住院",[5,6,-5])
			"住院高层": await rounds("鸿雁医院","住院",[-1,0])
			"急诊","发热": await rounds("苍穹医院",k)
			"医技","体检": await rounds("鸿雁医院",k)
			"楼梯": await stairs()
			"看病": await cure()
			"存档": await saves()
			"附属楼梯": await main_stairs()
			"附属看病": await main_cure()
			"附属存档": await main_saves()
			_: await main_rounds(Array(k.trim_prefix("附属").split("和")).map(func(n): return int(n)))
	print("医院楼层测试完成，失败 %d 项，%d 秒" % [fails,Time.get_ticks_msec()/1000])
	quit(1 if fails else 0)

func put(at: Vector3) -> void:
	p.global_position = city.to_global(at)
	p.velocity = Vector3.ZERO
	await frames(45)

func here() -> Vector3: return city.to_local(p.global_position)

## 往 site 坐标里的 to 走；走不动就算失败
func walk(site: Node3D,to: Vector2,label: String) -> bool:
	var stuck := 0
	for i in 60*40:
		var o := site.to_local(p.global_position)
		var d := to-Vector2(o.x,o.z)
		if d.length()<.12: return true
		var dir := site.global_basis.orthonormalized()*Vector3(d.x,0,d.y).normalized()
		p.look_to(atan2(-dir.x,-dir.z),0)
		var was := p.global_position
		p.step_move(1,0,0,false,1/60.0)
		await physics_frame
		stuck = stuck+1 if p.global_position.distance_to(was)<.004 else 0
		if stuck>90: break
	check(false,"%s：卡在 %s，要去 %s" % [label,site.to_local(p.global_position),to])
	return false

func find(hospital: String,kind: String) -> Dictionary:
	for q: Dictionary in city.places:
		if q.n!=hospital or q.k!="医院": continue
		for t in Folk.around(city,Vector2(q.gx,q.gz),130,"wards"):
			var w: Dictionary = T.ward_info(t)
			if w and w.kind==kind and w.hospital==hospital: return w
	return {}

func enter(hospital: String,kind: String) -> Node3D:
	var place: Dictionary = {}
	for q: Dictionary in city.places: if q.n==hospital and q.k=="医院": place = q
	await put(Vector3(place.gx,.3,place.gz))
	var w := find(hospital,kind)
	if not check(not w.is_empty(),"%s有%s" % [hospital,kind]): return null
	var at: Vector3 = T._ward_step(w)
	await put(Vector3(at.x,.3,at.z)+(w.form as Transform3D).basis*Vector3(0,0,-3))
	if not check(T.ward!=null and T.ward.info.at==w.at,"走到%s门前，楼就开着" % kind): return null
	return T.ward

## 走进大厅、坐电梯到每一层，进一间屋子
## which 只走这几层，0 和负数从顶层往下数；不写就挑着走
func rounds(hospital: String,kind: String,which := []) -> void:
	var o := await enter(hospital,kind)
	if o==null: return
	var n: int = o.info.storeys
	check(o.core.levels.size()==n and n==roundi(o.info.size.y/o.fh),"%s%s外头 %d 层，里头也 %d 层" % [hospital,kind,roundi(o.info.size.y/o.fh),o.core.levels.size()])
	if not await walk(o,Vector2(0,o.hz-1.2),"%s进大门" % kind): return
	o.floors[1].finish(true)
	await walk(o,Vector2(2.0,o.hz-1.6),"绕过导诊台")
	await walk(o,Vector2(2.0,0),"%s穿过大厅" % kind)
	var lift: Lift = o.core.lift
	var seen := {}
	var names := {}
	var plan: Array = which.map(func(k): return k if k>0 else n+k) if which else range(2,n+1)
	for to in plan:
		if to==o.storey: continue
		await walk(o,Vector2(.65,.1),"电梯口")
		if not await ride(o,to-1): return
		var f = o.floors.get(to)
		if not check(o.storey==to and f!=null and f.ready_ and f.visible,"电梯到 %d 层，%s摆好了" % [to,o.core.names[to-1]]): return
		f.finish(true)
		names[f.plan.name] = true
		for r in f.rooms: seen[r.kind] = true
		await frames(20)
		check(absf(o.to_local(p.global_position).y-o.core.levels[to-1])<.12 and p.is_on_floor(),"站在 %d 层地面上" % to)
		await visit_rooms(o,f,2 if n<8 else 1)
	check(seen.size()>=(5 if which else 8 if kind in ["门诊","住院"] else 6),"%s里有 %d 种屋子" % [kind,seen.size()])
	check(names.size()>=mini(plan.size(),5),"各层科室不一样：%s" % "、".join(names.keys()))
	await walk(o,Vector2(.65,.1),"电梯口")
	if not await ride(o,0): return
	await walk(o,Vector2(2.0,0),"出电梯")
	await walk(o,Vector2(2.0,o.hz-1.6),"往外走")
	await walk(o,Vector2(0,o.hz-1.2),"往外走")
	await walk(o,Vector2(0,o.hz+4),"出大门")
	await put(o.info.form*Vector3(0,.3,-170))
	await frames(40)
	check((T.ward==null or T.ward!=o) and not city.box_at(o.info.at if is_instance_valid(o) else Vector2.ZERO).is_empty() if is_instance_valid(o) else true,"走远了外墙还原")

func ride(o,to: int) -> bool:
	var lift: Lift = o.core.lift
	(lift.get_node("层门%d/叫梯" % (o.storey)) as LiftButton).use()
	for i in 60*60:
		if lift.stop==o.storey-1 and not lift.moving and lift._door==1.0: break
		await physics_frame
	if not await walk(o.core,Vector2(o.core.LX,-1.1),"进电梯"): return false
	check(lift.inside(),"站进轿厢")
	(lift.get_node("轿厢/按钮%d" % (to+1)) as LiftButton).use()
	for i in 60*90:
		if lift.stop==to and not lift.moving and lift._door==1.0: break
		await physics_frame
	if not check(lift.stop==to and lift.inside(),"电梯坐到 %d 层" % (to+1)): return false
	return await walk(o.core,Vector2(o.core.LX,1.0),"出电梯")

## 挑几间关着门的屋子走进去，门得自己开，屋里得有家什
func visit_rooms(o: Node3D,f,many: int) -> void:
	var list: Array = f.rooms.filter(func(r): return r.style!="敞")
	for i in many:
		var r: Dictionary = list[(i*3+f.q.storey)%list.size()]
		var at: Vector3 = r.xf*Vector3(r.door,0,.12+f.q.c*.9)
		if not await walk(f,Vector2(at.x,f.q.zc),"走廊里走到 %d %s" % [r.no,r.name]): return
		await frames(35)
		at = r.xf*Vector3(r.door,0,-.62)
		if not await walk(f,Vector2(at.x,at.z),"进 %d %s" % [r.no,r.name]): return
		check(r.open>.9 and r.node.visible and r.node.get_child_count()>0,"%d %s门自己开了，里头摆着东西" % [r.no,r.name])
		at = r.xf*Vector3(r.door,0,.12+f.q.c*.9)
		await walk(f,Vector2(at.x,f.q.zc),"出 %d %s" % [r.no,r.name])

func roster() -> void:
	var hospitals := 0
	var buildings := 0
	for q: Dictionary in city.places:
		if q.k!="医院" or not q.has("gyaw") or q.n=="附属医院": continue
		hospitals += 1
		var kinds := {}
		for t in Folk.around(city,Vector2(q.gx,q.gz),130,"wards"):
			var w: Dictionary = T.ward_info(t)
			if w.is_empty() or w.hospital!=q.n: continue
			kinds[w.kind] = true
			buildings += 1
			for n in range(1,w.storeys+1):
				var plan := Plan.plan(w.kind,n,w.storeys,w.seed)
				if plan.items.is_empty() or plan.name=="": check(false,"%s%s %d 层没分科" % [q.n,w.kind,n])
		if not kinds.has("门诊") or not kinds.has("住院"): check(false,"%s缺楼：%s" % [q.n,kinds.keys()])
	check(hospitals>=43,"%d 家只有外壳的医院，%d 栋楼都认得出来" % [hospitals,buildings])

func stairs() -> void:
	var o := await enter("鸿雁医院","门诊")
	if o==null: return
	await walk(o,Vector2(0,o.hz-1.2),"进大门")
	await walk(o,Vector2(-2.0,o.hz-1.6),"绕过导诊台")
	await walk(o,Vector2(-2.0,0),"穿过大厅")
	var c = o.core
	await climb(c,o.info.storeys)
	check(o.storey==o.info.storeys and p.is_on_floor(),"一层层爬到 %d 层" % o.info.storeys)
	await walk(c,Vector2(.97,1.2),"出楼梯间")
	check(o.floors[o.storey].ready_,"顶层摆好了")
	await descend(c,o.info.storeys)
	check(o.storey==1 and p.is_on_floor(),"又走回一楼")

func climb(c: Node3D,to: int) -> void:
	await walk(c,Vector2(.97,.7),"楼梯口")
	for n in to-1:
		for q in [Vector2(.97,-.85),Vector2(2.2,-.95),Vector2(2.2,-4.95),Vector2(.8,-4.95),Vector2(.8,-.95)]:
			if not await walk(c,q,"上 %d 楼" % (n+2)): return

func descend(c: Node3D,from: int) -> void:
	await walk(c,Vector2(.97,.7),"楼梯口")
	for n in from-1:
		for q in [Vector2(.97,-.85),Vector2(.8,-.95),Vector2(.8,-4.95),Vector2(2.2,-4.95),Vector2(2.2,-.95)]:
			if not await walk(c,q,"下到 %d 楼" % (from-n-1)): return
	await walk(c,Vector2(.97,-.85),"出楼梯间")
	await walk(c,Vector2(.97,1.2),"出楼梯间")

func room_of(f,action: String) -> Dictionary:
	for r in f.rooms: if r.act==action: return r
	return {}

## 骨折了，在别的医院从挂号看到吃完药
func cure() -> void:
	var o := await enter("鸿雁医院","门诊")
	if o==null: return
	var d: Dictionary = p.life.data
	d.enabled = true
	d.cash = 500
	d.needs[0] = 60.0
	await walk(o,Vector2(0,o.hz-1.2),"进大门")
	var f = o.floors[1]
	f.finish(true)
	var hall: Dictionary = f.rooms.filter(func(r): return r.kind=="大厅")[0]
	f._use("自助",hall,Vector3.ZERO)
	check(d.get("visit",{}).get("dept","")=="内科","自助机挂上号：%s" % said)
	d.visit = {ill="骨折",acute="",dept="骨科",step="就诊"}   # 当成骨折，手术、复苏都走一遍
	f._use("问询",hall,Vector3.ZERO)
	check("3 层" in said,"导诊台指路：%s" % said)
	for q in [["骨科","就诊"],["手术室","手术室"],["复苏室","复苏室"],["药房","药房"]]:
		var n := 0
		for k in range(1,o.info.storeys+1): for item: String in Plan.plan("门诊",k,o.info.storeys,o.info.seed).items: if n==0 and item.ends_with("|"+q[0]): n = k
		p.global_position = o.to_global(Vector3(0,o.core.levels[n-1]+.05,0))
		await frames(5)
		f = o.floors[n]
		f.finish(true)
		await frames(20)
		var r := room_of(f,q[0])
		if not check(not r.is_empty() and f._pointer.visible,"%d 层的%s挂着「请到这里」" % [n,q[0]]): return
		var spots: Array = r.node.get_children().filter(func(c): return c.has_method("prompt") and ("就诊" in c.prompt() or "手术" in c.prompt() or "观察" in c.prompt() or "取药" in c.prompt()))
		if not check(spots.size()==1,"%s里有一处能动手：%s" % [q[0],spots.map(func(c): return c.prompt())]): return
		var before: String = d.visit.step
		spots[0].use()
		check(d.visit.step!=before,"%s：%s" % [q[0],said])
	f._use("喝水",hall,Vector3.ZERO)
	check(not d.has("visit") and d.needs[0]==100.0,"接水服了药，好了：%s" % said)

func saves() -> void:
	var o := await enter("鸿雁医院","住院")
	if o==null: return
	p.global_position = o.to_global(Vector3(0,o.core.levels[5]+.05,.2))
	await frames(40)
	check(o.storey==6 and p.is_on_floor(),"站在住院楼 6 层")
	var was := here()
	check(Saves.save_game(current_scene,ui.dream,world),"在病区里存档")
	await put(o.info.form*Vector3(0,.5,-300))
	check(T.ward==null or T.ward.info.kind!="住院","走远")
	Saves.restore(current_scene,ui.dream,world)
	await frames(60)
	check(here().distance_to(was)<.4 and p.is_on_floor() and T.ward!=null and T.ward.storey==6,"读档还在 6 层 %s" % (here()-was))
	# 躺一躺、坐一坐：都能随时起身
	var f = T.ward.floors[6]
	f.finish(true)
	var got := false
	for r in f.rooms:
		if r.m.sit.is_empty() or got: continue
		got = true
		p.global_position = r.node.to_global(r.m.sit[0][0]+Vector3(0,.05,-.7))
		await frames(10)
		f._sit(0,r)
		await frames(20)
		check(p.shop_seated and not f.seat.is_empty(),"在%s坐下" % r.name)
		for i in 20:
			p.step_move(1,0,0,false,1/60.0)
			await physics_frame
		check(not p.shop_seated,"迈一步就起身")
	f = null

## 附属医院：从大门走到西头，坐电梯把这几层走一遍
func main_rounds(which: Array) -> void:
	var h: Node3D = ui.life_story.hospital
	await world.go(true,h.entry)
	await frames(60)
	check(h.core.levels.size()==9 and h._bands.size()==8,"附属医院外头 9 层，里头 9 层")
	if not await walk(h,Vector2(-.6,9),"进大门"): return
	if not await walk(h,Vector2(-.6,1.5),"穿过大厅"): return
	if not await walk(h,Vector2(-22.6,1.5),"走到西头电梯厅"): return
	var kinds := {}
	var names := {}
	for n in which:
		await walk(h.core,Vector2(h.core.LX,1.1),"电梯口")
		if not await ride(h,n-1): return
		var f = h.floors.get(n)
		if not check(h.storey==n and f!=null and f.ready_ and f.visible,"到 %d 层，%s" % [n,h.core.names[n-1]]): return
		f.finish(true)
		for r in f.rooms: kinds[r.kind] = true
		names[f.plan.name] = true
		await frames(15)
		check(absf(h.to_local(p.global_position).y-h._level(n))<.12 and p.is_on_floor(),"站在 %d 层地面上" % n)
		check(h._bands[n-2].open!=null and h._bands[n-2].open.visible and not h._bands[n-2].shut.visible,"这层的窗透亮了")
		check(h.hall.visible==(n<3),"大厅%s" % ("隔着中庭看得见" if n<3 else "看不见，不画"))
		var to: float = f.q.zc
		await walk(h,Vector2(-21.8,to),"走进走廊")
		await visit_rooms(h,f,1)
		await walk(h,Vector2(-21.8,to),"走回电梯厅")
	check(kinds.size()>=7,"一共 %d 种屋子" % kinds.size())
	check(names.size()==which.size(),"每层科室都不一样")

## 从 3 层走楼梯下到大厅，再爬上二层，穿过中庭回廊走到东翼
func main_stairs() -> void:
	var h: Node3D = ui.life_story.hospital
	await world.go(true,h.entry)
	await frames(40)
	p.global_position = h.to_global(Vector3(-22,h._level(3)+.05,3))
	await frames(20)
	check(h.storey==3 and p.is_on_floor(),"站在 3 层电梯厅")
	await descend(h.core,3)
	await frames(10)
	check(h.storey==1 and h.hall.visible and p.is_on_floor(),"从 3 层走楼梯下到大厅")
	await climb(h.core,2)
	await walk(h.core,Vector2(.97,1.2),"出楼梯间")
	await walk(h,Vector2(-21.8,.5),"二层走廊")
	await walk(h,Vector2(0,.8),"走到中庭回廊")
	await walk(h,Vector2(21,.5),"走到东翼")
	check(h.storey==2 and absf(h.to_local(p.global_position).y-4.0)<.12,"二层从西走到东，穿过回廊")
	await put(city.to_local(h.to_global(Vector3(0,.3,120))))
	await frames(40)
	check(h.floors.is_empty() and range(8).all(func(f): return h._bands[f].shut.visible),"走远了楼上都收起来，窗还原")

## 在附属医院 7 层存档，走远再读回来；在 2 层也试一次
func main_saves() -> void:
	var h: Node3D = ui.life_story.hospital
	for n in [7,2]:
		await world.go(true,h.entry)
		await frames(40)
		p.global_position = h.to_global(Vector3(-12,h._level(n)+.05,h._second().zc if n==2 else -2.0))
		await frames(30)
		if not check(h.storey==n and p.is_on_floor(),"站在 %d 层走廊" % n): return
		var was := here()
		check(Saves.save_game(current_scene,ui.dream,world),"在 %d 层存档" % n)
		await put(city.to_local(h.to_global(Vector3(0,.3,160))))
		await frames(40)
		check(h.floors.is_empty(),"走远，楼层收起来")
		Saves.restore(current_scene,ui.dream,world)
		await frames(60)
		check(here().distance_to(was)<.3 and p.is_on_floor() and h.storey==n,"读档还在 %d 层 %s" % [n,here()-was])

## 楼上也能看病：4 层复苏室、躺下做 CT、按铃叫护士
func main_cure() -> void:
	var h: Node3D = ui.life_story.hospital
	var d: Dictionary = p.life.data
	d.enabled = true
	d.cash = 300
	await world.go(true,h.entry)
	await frames(30)
	p.global_position = h.to_global(Vector3(-18,h._level(3)+.05,-2))
	await frames(8)
	var f = h.floors[3]
	f.finish(true)
	check(p.is_on_floor() and h.storey==3,"站在 3 层")
	var ct: Dictionary = f.rooms.filter(func(r): return r.kind=="CT")[0]
	var use: Array = ct.m.use.filter(func(u): return u[3]=="扫描")[0]
	var from := p.global_position
	f._use("扫描",ct,use[0])
	await frames(30)
	check(p.held and not f.bed.is_empty(),"躺上扫描床")
	var y0 := p.global_position
	await frames(60*6)
	check(p.global_position.distance_to(y0)>.9,"床把人送进机架 %.2f 米" % p.global_position.distance_to(y0))
	p.touch_keys = {KEY_W:1.0}
	await frames(4)
	p.touch_keys = {}
	check(not p.held and f.bed.is_empty() and p.global_position.distance_to(from)<.3,"随时能起来")
	p.global_position = h.to_global(Vector3(-18,h._level(6)+.05,-2))
	await frames(8)
	f = h.floors[6]
	f.finish(true)
	await frames(260)
	check(f.walkers.size()==2,"走廊里有护士和病人在走")
	check(f.people.size()>=2,"屋里有 %d 个人" % f.people.size())
	var ward: Dictionary = f.rooms.filter(func(r): return r.kind=="病房")[0]
	p.global_position = f.to_global(ward.xf*Vector3(ward.door,.1,-1.6))
	await frames(10)
	f._use("呼叫",ward,Vector3.ZERO)
	for i in 60*50:
		await physics_frame
		if "来了来了" in said: break
	check("来了来了" in said,"按铃，护士走过来了：%s" % said)
