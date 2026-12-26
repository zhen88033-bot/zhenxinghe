extends SceneTree
## 星华消防救援站：走进站里、上楼滑杆、换衣服、练油盆、开车出警、接水带灭火、半道走开、存档、未成年，都用真的按键走一遍。
##   DREAM_TEST=1 APPDATA=.godot/test/… godot --headless --fixed-fps 60 --script res://工具/消防站测试.gd [-- 只跑哪几段]
## 楼里 这一段要开窗口跑（无界面模式读不到批量楼房），把 --headless 换成 --windowed --resolution 320x180 --disable-vsync
const Saves := preload("res://脚本/存档.gd")
const Station := preload("res://脚本/消防站.gd")
const TOP := Station.TOP
var failed := 0
var p: Player
var st
var travel: Travel
var ui

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool, title: String) -> void:
	print("通过 " if ok else "没过 ",title)
	if not ok:
		failed += 1
		push_error(title)

func at() -> Vector3: return st.to_local(p.global_position)

func frames(n: int) -> void:
	for i in n: await physics_frame

func put(v: Vector3) -> void:
	p.velocity = Vector3.ZERO
	p.global_position = st.to_global(v)
	await frames(8)

func walk(to: Vector2, seconds := 14.0, near := 0.35) -> bool:
	for i in int(seconds*60):
		var d := to-Vector2(at().x,at().z)
		if d.length()<near:
			p.touch_keys.clear()
			return true
		p.look_to(st.global_rotation.y+atan2(-d.x,-d.y),0)
		p.touch_keys[KEY_W] = 1.0
		await physics_frame
	p.touch_keys.clear()
	print("  卡在 ",at()," 要去 ",to)
	return false

func press(code := KEY_E) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = code
	key.pressed = true
	root.push_input(key,true)

func aim(to: Vector3) -> void:
	var v := (to-p.eye()).normalized()
	p.look_to(atan2(-v.x,-v.z),asin(v.y))

func until(done: Callable, seconds: float) -> bool:
	for i in int(seconds*60):
		if done.call(): return true
		await physics_frame
	return false

## 对准提示里带这几个字的东西按 E
func use(words: String) -> bool:
	for h in st._handles:
		var mid: Vector3 = h.global_transform*(h.get_meta("mid") as Vector3)
		if mid.distance_to(p.eye())>3.4: continue
		aim(mid)
		await frames(3)
		if p.target and p.target.prompt().contains(words):
			press()
			await frames(3)
			return true
	print("  够不着「",words,"」 人在 ",at()," 准星 ",p.target)
	return false

## 从眼睛看过去，这团火前头有没有东西挡着
func sees(f, c) -> bool:
	var to: Vector3 = f.to_global(c.at+Vector3.UP*0.35*c.size)
	var hit := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p.eye(),to,1,[p.get_rid()]))
	return hit.is_empty() or hit.position.distance_to(to)<0.5*c.size

## 真的按住 E，挨个对着还烧着的火头喷
func fight(f, seconds: float, around := []) -> bool:
	for i in int(seconds*60):
		if f.out: break
		if around and i%420==0:   # 火头躲在后面就绕过去打
			p.global_position = f.to_global(around[i/420%around.size()])
			await frames(8)
		var best = null
		var open_ := false   # 先打看得见的，都被挡着才对着最旺的喷
		for c in f.cells:
			if c.heat<=0: continue
			var seen := sees(f,c)
			if best==null or seen and not open_ or seen==open_ and c.heat>best.heat:
				best = c
				open_ = seen
		var to: Vector3 = f.to_global(best.at+Vector3.UP*0.35*best.size)
		var far := to.distance_to(p.eye())
		aim(to+Vector3.UP*(far*far*4.9/pow(st.gun._speed(),2) if st.gun.kind=="水带" else 0.15))
		p.touch_keys[KEY_E] = 1.0
		await physics_frame
	p.touch_keys.clear()
	await frames(3)
	return f.out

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
	ui.day_night.hour = 11
	travel.arrange(true)
	st = travel.city.firehouse
	p.life.data.cash = 100
	await put(Vector3(11.2,TOP+0.1,8))
	var parts := OS.get_cmdline_user_args()
	for part in ["走动","油盆","训练","出警","队友","楼里","救人","救猫","走开","存档","年纪"]:
		if parts.is_empty() or part in parts:
			print("── ",part)
			await call(part)
	print("消防站测试 ","全过" if failed==0 else "没过 %d 项"%failed)
	quit(int(failed>0))

func 走动() -> void:
	check(ui.atlas.places.has(Station.NAME),"地图上有")
	check(st.has_node(Station.NAME) and st.get_node(Station.NAME).is_in_group("地名"),"走进来弹的是站名")
	check(await walk(Vector2(11.2,-1.5)),"从马路走进值班室")
	check(await walk(Vector2(8.7,-5.6)) and await walk(Vector2(8.7,-8.0)),"走到器材间")
	check(await walk(Vector2(11.0,-7.8)) and await walk(Vector2(12.85,-7.8)),"到楼梯口")
	check(await walk(Vector2(12.85,-14.35)) and at().y>TOP+3.5,"爬上二楼 %.2f"%at().y)
	check(await walk(Vector2(11.0,-14.3)) and await walk(Vector2(6.4,-14.0)) and await walk(Vector2(6.4,-9.0)) and await walk(Vector2(4.2,-8.9)),"走到滑杆跟前")
	check(await use("滑杆") and p.held,"抱住滑杆")
	check(await until(func(): return not p.held,4),"滑到底松开")
	await frames(20)
	check(at().y<TOP+0.2 and p.is_on_floor(),"落在一楼 %s"%at())
	await put(Vector3(4.2,TOP+3.65,-8.9))
	await use("滑杆")
	await frames(15)
	p.touch_keys[KEY_E] = 1.0
	await frames(3)
	p.touch_keys.clear()
	check(not p.held and at().y>TOP+0.8,"半道能松手 %.2f"%at().y)
	await frames(60)
	check(await walk(Vector2(0,-11)) and await walk(Vector2(-1.75,-13)) and await walk(Vector2(-1.75,-18)),"穿过车库到后院")

func 油盆() -> void:
	await put(Vector3(2.8,TOP+0.1,-26.4))
	check(await use("点着油盆") and not st.drill.out,"拧阀门点着油盆")
	await put(Vector3(-1,TOP+0.1,-25.6))
	check(await use("接上水带") and st.gun.kind=="水带","接上消火栓的水带")
	await put(Vector3(7,TOP+0.1,-25.2))
	await frames(30)
	check(p.full!="" and p.target==null,"端着水枪有提示 %s"%p.full)
	check(await fight(st.drill,40),"水枪扑灭油盆")
	await put(Vector3(-1,TOP+0.1,-25.6))
	check(await use("收回去") and st.gun.kind=="" and p.full=="","水带收回去")
	st._light_pan()
	await put(Vector3(4,TOP+0.1,-16.8))
	check(await use("灭火器") and st.gun.kind=="灭火器","拿到灭火器")
	await put(Vector3(8,TOP+0.1,-28.2))
	check(await fight(st.drill,16),"灭火器扑灭油盆，干粉剩 %.1f 秒"%st.gun.powder)
	st.gun.powder = 0.0
	p.touch_keys[KEY_E] = 1.0
	await frames(20)
	check(not st.gun.spraying,"干粉用完喷不出来")
	p.touch_keys.clear()
	await put(Vector3(4,TOP+0.1,-16.8))
	check(await use("放回去") and st.gun.kind=="","灭火器放回架子")

func 训练() -> void:
	p.life.data.firehouse = {}
	await put(Vector3(-15,TOP+0.1,-27.6))
	check(await walk(Vector2(-15,-28.4)) and await use("爬训练塔") and st.climb.on,"对准直梯开始爬")
	await frames(60)
	check(at().y<TOP+0.5,"不按键就停在原处 %.2f"%at().y)
	p.touch_keys[KEY_W] = 1.0
	await until(func(): return not st.climb.on,14)
	p.touch_keys.clear()
	await frames(20)
	check(at().y>TOP+11.9 and p.is_on_floor(),"爬上塔顶站住了 %s"%at())
	await walk(Vector2(-15,-32))
	check(await use("敲钟") and p.life.data.firehouse.get("tower",0.0)>5,"敲钟记下成绩 %s"%p.life.data.firehouse)
	check(st.course._board.text.contains("登塔敲钟　%.1f 秒"%p.life.data.firehouse.get("tower",0.0)),"写到白板上")
	check(not await walk(Vector2(-19,-32),3),"护栏拦得住")
	await put(Vector3(-15,TOP+12.1,-31))
	check(await walk(Vector2(-13.0,-32)) and await use("抱住绳子") and p.held,"抱住滑绳")
	check(await until(func(): return not p.held,8) and at().y<TOP+0.2,"滑到地面 %s"%at())
	await put(Vector3(-15,TOP+0.1,-28.4))
	await use("爬训练塔")
	p.touch_keys[KEY_W] = 1.0
	await frames(120)
	p.touch_keys = {KEY_E:1.0}
	await frames(3)
	p.touch_keys.clear()
	check(not st.climb.on and not p.held and at().y>TOP+2,"爬到半道能松手")
	await frames(90)
	check(st.course.climbing<0,"掉下来不算数")
	await put(Vector3(-21.4,TOP+0.1,14.6))
	check(await use("折返跑") and st.course.running>=0,"起跑")
	p.touch_keys[KEY_SHIFT] = 1.0
	for z: float in [-35.4,15.0]:
		for i in 60*20:
			var d := Vector2(-22.5,z)-Vector2(at().x,at().z)
			if d.length()<0.4 or st.course.running<0: break
			p.look_to(st.global_rotation.y+atan2(-d.x,-d.y),0)
			p.touch_keys[KEY_W] = 1.0
			await physics_frame
	p.touch_keys.clear()
	check(p.life.data.firehouse.get("run",0.0)>10,"摸了红杆跑回来，成绩 %s"%p.life.data.firehouse)
	await frames(30)
	await use("折返跑")
	await put(Vector3(-10,TOP+0.1,10))
	check(st.course.running<0,"走开就不算这趟")
	check(preload("res://脚本/生存.gd").valid(p.life.data),"带成绩的存档过得了检查")

## 把车停到离 at（站里坐标）back 这么远的地方，人下车站在旁边
func arrive(spot: Vector3, back: Vector3) -> void:
	st.truck.park(st.truck.initial_transform)
	st.mate.home()
	await put(Vector3(-4.9,TOP+0.1,-4.3))
	st.truck.mount(p,false)
	await frames(5)
	check(st.mate.where=="车上" and not st._crew[1][0].visible,"驾驶员坐上副驾，站里那个不在了")
	st.truck.park(Transform3D(Basis(Vector3.UP,0.4),spot+back))
	await frames(5)
	st.truck.release()
	await frames(5)

func 队友() -> void:
	if not st.duty: st._change()
	st.next = 0
	st.alarm(0)
	var f = st.fire
	await arrive(f.position,Vector3(10,0.05,5))
	check(st.mate.where=="走位","到了火场自己下车 %s"%st.mate.where)
	check(await until(func(): return st.mate.spraying(),30),"走到跟前端起第二支水枪")
	check(st.mate.position.distance_to(f.position)<8,"离火 %.1f 米"%st.mate.position.distance_to(f.position))
	var from: float = f.left()
	await frames(60*12)
	check(not f.out,"光靠他扑不灭，%.2f 变 %.2f"%[from,f.left()])
	check(f.left()<0.95,"可他压得住火")
	p.global_position = f.to_global(Vector3(3,0.1,4))
	st._hose(st.truck)
	check(await fight(f,50,[Vector3(3,0.1,4.5),Vector3(-3,0.1,-4)]),"和他一块扑灭")
	await frames(30)
	check(st.mate.gun.kind=="" and st.mate.where=="等着","火灭了他收枪往回走")
	st.gun.drop()
	st.truck.mount(p,false)
	await frames(5)
	check(st.mate.where=="车上","你上车他也上车")
	st.truck.park(st.truck.initial_transform)
	await frames(5)
	st.truck.release()
	await frames(5)
	check(st.mate.where=="站里" and st._crew[1][0].visible,"回站归位")

func 救人() -> void:
	if not st.duty: st._change()
	st.next = 0
	for i in [0,2]:
		st.alarm(i)
		var f = st.fire
		var v = st.rescue.victim
		check(v!=null,"%s边上有人"%st.label)
		p.global_position = st.to_global(v.position+(v.position-f.position).normalized()*1.6+Vector3.UP*0.2)
		await frames(20)
		var cash: int = p.life.data.cash
		check(await use("扶起来") and st.rescue.follow,"扶起来")
		var way: Vector3 = (v.position-f.position).normalized()
		var from: Vector3 = v.position
		for k in 60*16:
			if st.rescue.safe: break
			p.look_to(st.global_rotation.y+atan2(-way.x,-way.z),0)
			# 跟得上就走，落下了就等等
			p.touch_keys[KEY_W] = 1.0 if v.position.distance_to(at())<2.6 else 0.0
			await physics_frame
		p.touch_keys.clear()
		check(st.rescue.safe and v.position.distance_to(from)>4,"跟着你走到安全的地方 %.1f 米"%v.position.distance_to(f.position))
		check(p.life.data.cash==cash+30,"领到救人补助")
	st.alarm(0)
	var v = st.rescue.victim
	p.global_position = st.to_global(v.position+Vector3(1.4,0.2,0))
	await frames(20)
	await use("扶起来")
	p.global_position = st.to_global(v.position+Vector3(9,0.2,0))
	await frames(5)
	check(not st.rescue.follow and not st.rescue.safe,"自己跑远了他就又蹲下")
	st._clear_fire()
	check(st.rescue.victim==null,"警情撤了人也不留")

func 救猫() -> void:
	if not st.duty: st._change()
	st.next = 0
	var R = st.rescue
	for i in R.TREES.size():
		st.alarm(Station.SITES.size()+i)
		var tree: Vector3 = R._tree
		check(ui.atlas.target.is_finite(),"%s：地图指路"%st.label)
		await arrive(tree,Vector3(13,0.05,3))
		if i==0: check(await until(func(): return st.mate.where in ["走位","干活"],3),"队友下车帮忙")
		p.global_position = st.truck.to_global(Vector3(-5.6,0.1,1.0))
		await frames(8)
		check(await use("取下拉梯") and R.ladder=="扛着","从车尾取下梯子")
		p.look_to(p._yaw+PI,0)
		await frames(8)
		check(p.full.contains("扛着梯子"),"手里扛着")
		p.global_position = st.to_global(tree+Vector3(1.2,0.2,2.0))
		await frames(8)
		p.touch_keys[KEY_E] = 1.0
		await frames(4)
		p.touch_keys.clear()
		check(R.leaning(),"靠到树上")
		var near := INF
		for t: Node3D in travel.city.get_node("星华广场实景").find_children("树*","MeshInstance3D",true,false): near = minf(near,st.to_local(t.global_position).distance_to(tree))
		check(near<0.05,"那儿真有棵树")
		await frames(20)
		p.global_position = st.to_global(R.foot()+R._dir*0.9+Vector3.UP*0.2)
		await frames(20)
		check(await use("爬梯子") and st.climb.on,"爬梯子")
		p.touch_keys[KEY_W] = 1.0
		await frames(110)
		p.touch_keys = {KEY_E:1.0}
		await frames(4)
		p.touch_keys.clear()
		check(R.arms and st.climb.on,"在梯子上把猫抱住，高 %.2f"%st.climb.h)
		p.touch_keys[KEY_S] = 1.0
		await until(func(): return not st.climb.on,4)
		p.touch_keys.clear()
		await frames(10)
		check(at().distance_to(tree)<2.5 and at().y<tree.y+0.4,"下到地面")
		check(p.full.contains("小猫"),"怀里抱着：%s"%p.full)
		var cash: int = p.life.data.cash
		await walk(Vector2(R.owner_.position.x,R.owner_.position.z),8,1.8)
		await frames(3)
		p.touch_keys[KEY_E] = 1.0
		await frames(4)
		p.touch_keys.clear()
		check(not R.arms and R.scene()==null and p.life.data.cash>cash and p.full=="","还给主人，领到补助 ¥%d"%(p.life.data.cash-cash))
		check(not ui.atlas.target.is_finite() and st.next>0,"导航收了，等下一趟")
	st.truck.mount(p,false)
	await frames(5)
	check(R.ladder=="车上" and st.truck.has_node("车架/梯子"),"上车时梯子自己收好")
	st.truck.release()
	st.alarm(Station.SITES.size())
	await put(Vector3(5,TOP+0.1,6))
	R.since = R.QUIT-0.1
	await frames(20)
	check(R.cat==null and R.owner_==null,"没去救，猫自己下来了")
	st.truck.park(st.truck.initial_transform)

func 出警() -> void:
	await put(Vector3(8.2,TOP+0.1,-12.8))
	check(await use("换上战斗服") and st.duty and p._avatar.duty=="消防员","换上战斗服")
	st.next = 0.1
	await frames(20)
	check((st.fire!=null or st.rescue.scene()!=null) and ui.atlas.target.is_finite(),"警情来了，地图指路：%s"%st.label)
	st.alarm(0)
	await frames(90)
	check(st._shutters[1][2]>0.9,"警铃一响卷帘门卷起来")
	await put(Vector3(-4.9,TOP+0.1,-4.3))
	aim(st.truck.to_global(Vector3(2.3,1.4,0)))
	await frames(3)
	check(p.target==st.truck,"对准消防车 %s"%p.target)
	press()
	await frames(5)
	check(p.riding==st.truck,"坐上驾驶位")
	var car: DriveVehicle = st.truck
	check(car.siren,"出警时警笛响着")
	p.touch_keys[KEY_W] = 1.0
	await until(func(): return car.position.z>8,12)
	check(car.position.z>8 and absf(car.position.x+7)<1,"自己开出车库 %s"%car.position)
	p.touch_keys[KEY_A] = 1.0
	await until(func(): return absf(angle_difference(car.rotation.y,0))<0.15,8)
	check(absf(angle_difference(car.rotation.y,0))<0.2,"拐上门前的小路 %s"%car.position)
	p.touch_keys.clear()
	p.touch_keys[KEY_SPACE] = 1.0
	await until(func(): return absf(car.speed)<0.1,5)
	p.touch_keys.clear()
	press()
	await frames(10)
	check(p.riding==null and at().y<1,"停下能下车")
	check(p.life.data.car!="消防车","站里的车不算自家的")
	# 车开到现场，接车尾的水带
	var fire = st.fire
	car.global_transform = fire.global_transform*Transform3D(Basis(Vector3.UP,PI/2),Vector3(7,0.1,-2))
	await frames(5)
	p.global_position = car.global_transform*Vector3(-5.4,0.1,0)
	await frames(8)
	check(await use("接上水带") and st.gun.truck==car,"接上车尾水带")
	p.global_position = fire.to_global(Vector3(4,0.1,5))
	await frames(8)
	var hot: float = fire.left()
	var cash: int = p.life.data.cash
	check(await fight(fire,50,[Vector3(4,0.1,5),Vector3(-4,0.1,-4),Vector3(4,0.1,-5)]),"灭掉小汽车的火，起先 %.2f，车里水剩 %d%%"%[hot,car.water])
	await frames(5)
	check(car.water<100 and p.life.data.cash>cash,"用了车里的水，领到补助 ¥%d"%(p.life.data.cash-cash))
	check(not ui.atlas.target.is_finite(),"导航收了")
	p.global_position = fire.to_global(Vector3(60,0.1,20))
	await frames(5)
	check(st.gun.kind=="","走太远水带自己收回去")
	await put(Vector3(-7,TOP+0.1,-0.9))
	check(await use("开回来") and st.truck.position.distance_to(Station.HOME)<0.5,"把车叫回车位")
	await until(func(): return st.truck.water>=100,12)
	check(st.truck.water>=100,"回站加满水")

## 三处在楼里的警情：楼是真的、门开着，站在门口浇得灭，队友也站得进去
func 楼里() -> void:
	if DisplayServer.get_name()=="headless":
		print("    楼里：无界面模式读不到楼，跳过")
		return
	var city = travel.city
	if not st.duty: st._change()
	for i in Station.SITES.size():
		if Station.SITES[i].size()<5: continue
		st.alarm(i)
		var f = st.fire
		var q: Dictionary = st.place
		check(not q.is_empty() and st.label==Station.SITES[i][0],"%s：楼找得着"%st.label)
		if q.is_empty(): continue
		check(ui.atlas.target.is_finite(),"地图指到门口")
		var out: Vector3 = (q.door-q.top)*Vector3(1,0,1)
		p.velocity = Vector3.ZERO
		p.global_position = st.to_global(q.door+out.normalized()*3+Vector3.UP*0.3)
		await frames(150)
		var kind: String = Station.SITES[i][4]
		match kind:
			"店铺":
				var hit: Array = city._details.interiors.active.values().filter(func(b): return city._details.interiors.alight(b))
				check(hit.size()==1 and hit[0].title==st.label and hit[0].near and absf(hit[0].door)<0.01 and hit[0].swing>0.9,"店名对得上，门在正中、敞着")
				check(hit.size()==1 and hit[0].face.origin.distance_to(Station.SITES[i][1])<0.05,"门面坐标对得上")
			"居民楼": check(not city.tenants.house.is_empty() and city.tenants.house.block.get_node("单元门").is_open,"单元打开了，门敞着")
			"写字楼": check(city.tenants.tower!=null and city.tenants.tower._open>0.9 and city.tenants.tower.title==st.label,"大堂打开了，楼名对得上")
		await arrive(q.door,out.normalized()*(20 if kind=="居民楼" else 8)+Vector3(0,0.1,0))
		check(await until(func(): return st.mate.spraying(),50),"队友端起第二支水枪")
		check(st.mate.position.distance_to(q.stands[1])<0.8,"队友站到位，差 %.1f 米"%st.mate.position.distance_to(q.stands[1]))
		p.global_position = st.to_global(q.stands[0]+Vector3.UP*0.2)
		await frames(20)
		st._hose(st.truck)
		check(await fight(f,50),"站在门口浇灭了")
		await frames(30)
		check(st.mate.where=="等着","队友收枪")
		st.gun.drop()
		st.truck.park(st.truck.initial_transform)
		st.mate.home()
	st._clear_fire()
	check(city._details.interiors.burning.is_empty() and city.tenants.burning.is_empty(),"收了警，楼不再当着火的算")

func 走开() -> void:
	if not st.duty: st._change()
	for i in Station.SITES.size():
		if Station.SITES[i].size()>4: continue
		st.alarm(i)
		p.global_position = st.fire.to_global(Vector3(5,0.2,5))
		await frames(40)
		var o: Vector3 = st.fire.global_position
		var hit := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o+Vector3(2.5,1,2.2),o+Vector3(2.5,-2,2.2),1))
		check(hit and absf(hit.position.y-o.y)<0.05 and p.is_on_floor(),"%s：火场贴着地，人站得住 %.2f"%[st.label,hit.position.y-o.y if hit else INF])
	# 不管它，走回站里，过一阵别的队扑掉
	await put(Vector3(8.2,TOP+0.1,-12.8))
	st.since = Station.QUIT-0.2
	await frames(30)
	check(st.fire==null,"没去的火由邻近的队扑了")
	check(await use("脱下战斗服") and not st.duty and p._avatar.duty=="","随时能脱衣服下班")
	st.next = 0.1
	await frames(30)
	check(st.fire==null,"下了班不再派警")

func 存档() -> void:
	st._change()
	st.alarm(0)
	st.gun.take("灭火器")
	st.truck.park(Transform3D(Basis(Vector3.UP,-PI/2),Vector3(-7,TOP,6)))
	await put(Vector3(5,TOP+0.1,6))
	check(Saves.save_game(current_scene,ui.dream,travel),"值班时能存")
	st.truck.park(st.truck.initial_transform)
	await put(Vector3(20,TOP+0.1,-20))
	print("  ",Saves.restore(current_scene,ui.dream,travel))
	await frames(10)
	check(at().distance_to(Vector3(5,TOP,6))<0.6,"人回到原处 %s"%at())
	check(absf(st.truck.position.z-6)<0.3,"车停在存的地方 %s"%st.truck.position)
	check(not st.duty and st.fire==null and st.gun.kind=="" and p.full=="","读档后手里空着，警情作罢")

func 年纪() -> void:
	p.can_drive = false
	await put(Vector3(8.2,TOP+0.1,-12.8))
	await use("换上战斗服")
	check(not st.duty,"未成年不能上班")
	await put(Vector3(-1,TOP+0.1,-25.6))
	check(await use("接上水带"),"未成年能在训练场练水枪")
	st._put_away()
	p.can_drive = true
