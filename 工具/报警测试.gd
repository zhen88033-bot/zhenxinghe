extends SceneTree
## 手机打 110、119、120：真按键拨号、回答，车真开过来，人真下车办事；半路走开、挂断、谎报、读档都查。
##   DREAM_TEST=1 APPDATA=.godot/test/… godot --headless --fixed-fps 60 --script res://工具/报警测试.gd [-- 只跑哪几段]
## 带「火」的四段和 路人、冒事 要开窗口跑（无界面模式读不到批量楼房），把 --headless 换成 --windowed --resolution 320x180 --disable-vsync
## 段名：拨号 晕倒 店铺着火 居民楼着火 写字楼着火 火在屋里 打架 自己 谎报 丢了 撒手 路人 冒事 村里。每段互不相干，可以分开同时跑（APPDATA 各用各的）。
const STREET := Vector3(-130,1,-225)   # 从广场中间挪到街边
var failed := 0
var p: Player
var ui
var e
var travel: Travel
var sections := ["拨号","晕倒","店铺着火","居民楼着火","写字楼着火","火在屋里","打架","自己","谎报","丢了","撒手","路人","冒事","村里"]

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

## 站到村庄坐标 v 旁边，用准星对准再按 E
func use(spot: Node3D, title: String, from: Vector3) -> bool:
	p.velocity = Vector3.ZERO
	p.global_position = from
	await frames(6)
	var v: Vector3 = (spot.get_child(0).global_position-p.eye()).normalized()
	p.look_to(atan2(-v.x,-v.z),asin(v.y))
	await frames(3)
	check(p.target==spot,"%s 对得准（%s）"%[title,p.target.prompt() if p.target else "空"])
	if p.target!=spot: return false
	await tap(KEY_E)
	return true

func phone(num: String) -> void:
	for i in 60:
		if p.is_on_floor(): break
		await physics_frame
	await tap(KEY_Y)
	check(ui.phone.visible and not paused,"按 Y 掏出手机，世界不停")
	ui.phone.tap("页电话")
	check(ui.phone.page=="电话","点开电话")
	for ch in num: ui.phone.tap("键"+ch)
	ui.phone.tap("拨出")
	check(e.talk.num==num and not paused and not ui.phone.visible,"拨 %s，手机收起、不停钟"%num)
	check(await until(func(): return e.talk.asking(),6),"接线员接了："+e.talk.line)

func answer(k: Key) -> void:
	await tap(k)
	print("    ",e.talk.line)

func event(kind: String) -> bool:
	var ok: bool = e.happen(kind)
	check(ok,"附近出了事："+kind)
	if ok:
		var w: Vector3 = e.event.at-travel.origin()
		p.global_position = w+Basis(Vector3.UP,e.event.yaw)*Vector3(0,0.3,2.6)
		await frames(20)
	return ok

func arrive(num: String) -> bool:
	check(e.teams.has(num),"%s 派了车"%num)
	if not e.teams.has(num): return false
	var m = e.teams[num]
	print("    还有 %d 米"%m.car.left())
	var ok: bool = await until(func(): return not e.teams.has(num) or m.stage!="路上",120)
	check(ok and e.teams.has(num),"%s 车到了，离现场 %.0f 米"%[num,e.far(m.car.ride.position,m.at) if m.car.ride else -1.0])
	return ok and e.teams.has(num)

func run() -> void:
	RenderingServer.render_loop_enabled = false   # 开窗口跑也不用真画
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
	e = ui.emergency
	ui.day_night.running = false
	ui.day_night.hour = 11
	Engine.max_fps = 0
	travel.arrange(true)
	p.global_position = travel.city.get_node("进城的地方").global_position
	p.life.data.cash = 500
	await frames(60)
	await until(func(): return e._sewn(),60)
	var only := OS.get_cmdline_user_args()
	for title in sections:
		if only.size() and not title in only: continue
		print("── ",title)
		e.reset()
		p.held = false
		p.global_position = travel.city.get_node("进城的地方").global_position+STREET
		await frames(40)
		await call("_"+title)
	print("没过 %d 项"%failed if failed else "全部通过")
	quit(1 if failed else 0)

func _拨号() -> void:
	await phone("120")
	var from := p.global_position
	p.touch_keys[KEY_W] = 1.0
	await frames(60)
	p.touch_keys.clear()
	check(from.distance_to(p.global_position)>1.2,"打着电话能走动")
	var food: int = p.life.data.food
	await tap(KEY_3)
	check(p.life.data.food==food and e.talk.step=="交代","说打错了，数字键不会去吃东西")
	check(await until(func(): return e.talk.num=="",9) and e.teams.is_empty(),"自己挂断，没派车")
	await phone("110")
	await tap(KEY_Y)
	check(e.talk.num=="" and not ui.phone.visible,"按 Y 挂断")
	await phone("119")
	check(await until(func(): return e.talk.num=="",50),"半天不说话，那头挂了")

func _晕倒() -> void:
	if not await event("晕倒"): return
	var w = e.event.folk["病人"]
	var side: Vector3 = e._chest(w)-travel.origin()+Basis(Vector3.UP,w.yaw)*Vector3(1.1,0,0)
	await use(w.spot,"倒地的人",side)
	check(e.event.asked,"拍过、喊过了")
	await phone("120")
	await answer(KEY_1)
	await answer(KEY_1)
	await answer(KEY_1)
	check(e.talk.taught,"接线员教了按压")
	for i in 26:
		await tap(KEY_E)
		await frames(32)
	check(e.event.good>=20,"按压 %d 下，%d 下在点上"%[e.event.count,e.event.good])
	if not await arrive("120"): return
	var m = e.teams["120"]
	check(await until(func(): return m.stage=="推回",70),"医生看过，抬上担架")
	await use(m.bed.get_children().filter(func(n): return n is StaticBody3D)[0],"担架",m.bed_at-travel.origin()+Basis(Vector3.UP,m.bed_yaw)*Vector3(1.3,0.2,0))
	check(m.helping,"搭上了手")
	check(await until(func(): return m.stage=="等人",60) and m.loaded,"病人送上车")
	await frames(60)
	await use(m.spots[0],"车后门",m.car.ride.global_transform*Vector3(0,0.2,4.4))
	check(m.riding and p.held,"跟车")
	check(await until(func(): return m.stage=="收队" and m.car.state=="走",20),"开走了")
	await frames(300)
	check(m.car.ride.speed>3 and p.eye().distance_to(m.car.ride.global_position)<4,"人在车里跟着走，车速 %.0f"%m.car.ride.speed)
	await tap(KEY_E)
	check(await until(func(): return m.car.state=="停",15),"半路叫停")
	await tap(KEY_E)
	check(not p.held and not m.riding,"半路下了车")
	await frames(30)
	check(p.global_position.y>-1 and m.car.state=="走","人站在路边，车接着送医院")
	p.global_position += Vector3(260,0,0)
	check(await until(func(): return e.teams.is_empty() and e.event==null,60),"走远了都收拾干净")

const Folk := preload("res://脚本/户籍.gd")

## 走到一栋这种楼附近，让它着火
func burn(kind: String) -> bool:
	var city = travel.city
	var hub: Vector3 = city.to_local(city.get_node("进城的地方").global_position)
	var doors := []
	if kind=="店铺": for i in 12: doors.append(Vector2(hub.x,hub.z)+Vector2.from_angle(i*TAU/12)*240)
	elif kind=="写字楼": for t in Folk.around(city,Vector2(hub.x,hub.z),1500,"towers"): doors.append(t.form*Vector3(0,0,-t.low.size.z/2-26))
	else: for b in Folk.around(city,Vector2(hub.x,hub.z),900,"homes"): if b.units: doors.append(b.form*Vector3(0,0,-b.size.z/2-26))
	for i in mini(doors.size(),24):
		var q = doors[i]
		if q is Vector3: q = Vector2(q.x,q.z)
		p.velocity = Vector3.ZERO
		p.global_position = city.to_global(Vector3(q.x,1,q.y))
		await frames(30)
		if kind=="居民楼": await until(func(): return city.tenants._laying<0 and city.tenants._street!=null,6)   # 小区里的路要先铺好
		var place: Dictionary = e._find_fire(kind)
		if place.is_empty(): continue
		check(e.happen("着火",place),"%s着火：%s，试了 %d 处"%[kind,place.name,i+1])
		return true
	check(false,"附近找得到能着火的"+kind)
	return false

## 火在不在楼的墙里头。楼的占地从 市区.gd 的碰撞数据里另算，不信 _find_fire 自己说的
func indoors(village: Vector3) -> bool:
	var city = travel.city
	var at: Vector3 = village-travel._city_at
	if city.tenants._in_house(at) or city.tenants._in_tower(at) or city.in_shop(at): return true
	if not city.tenants.house.is_empty():     # 打开着的那栋整栋的碰撞都收走了，按占地算
		var b: Dictionary = city.tenants.house.b
		var q: Vector3 = b.form.affine_inverse()*at
		if absf(q.x)<b.size.x/2 and absf(q.z)<b.size.z/2: return true
	for list: PackedFloat32Array in city.boxes.values():
		for i in range(0,list.size(),7):
			if list[i+2]<=0 or list[i+5]>1 or absf(list[i]-at.x)>70 or absf(list[i+1]-at.z)>70: continue
			var v := Vector2(at.x-list[i],at.z-list[i+1]).rotated(list[i+4])
			if absf(v.x)<list[i+2] and absf(v.y)<list[i+3]: return true
	return false

func _blaze(kind: String) -> void:
	if not await burn(kind): return
	var v = e.event
	check(indoors(v.at),"火在楼里头")
	check(not indoors(v.place.door),"门口在外头")
	var side := Basis(Vector3.UP,v.yaw)
	p.global_position = v.place.door-travel.origin()+side*Vector3(-1.5,0.3,4)
	await frames(90)
	check(v.seen and v.folk.has("跑出来的") and not indoors(v.folk["跑出来的"].at),"里头的人跑到门外")
	var city = travel.city
	match kind:
		"店铺":
			var b: Dictionary = city._details.interiors.active.get(v.place.pin,{})
			check(b.get("near",false) and b.swing>0.9,"店开着整间，门敞着")
			check(not city._details.interiors.folk.shops.has(b.get("key")) or city._details.interiors.folk.shops[b.key].people.is_empty() and city._details.interiors.folk.shops[b.key].clerk.is_empty(),"店里没人了")
		"居民楼": check(not city.tenants.house.is_empty() and city.tenants.house.block.get_node("单元门").is_open,"单元打开了，单元门敞着")
		"写字楼": check(city.tenants.tower!=null and city.tenants.tower._open>0.9,"大堂打开了，自动门敞着")
	var w = v.folk["跑出来的"]
	await use(w.spot,"跑出来的人",w.at-travel.origin()+side*Vector3(0,0.2,1.3))
	if kind=="店铺":
		p.global_position = v.place.door-travel.origin()+Vector3.UP*0.2
		p.look_to(v.yaw,0)      # 脸朝店里
		await frames(5)
		p.touch_keys[KEY_W] = 1.0
		await until(func(): return city.in_shop(city.to_local(p.global_position)) and not city._details.interiors.in_front(city._details.interiors.active[v.place.pin],city.to_local(p.global_position)),3)
		p.touch_keys.clear()
		check(not city._details.interiors.in_front(city._details.interiors.active[v.place.pin],city.to_local(p.global_position)),"人能走进着火的店")
		p.global_position = v.place.door-travel.origin()+side*Vector3(-1.5,0.3,4)
		await frames(5)
	await phone("119")
	await answer(KEY_1)
	await answer(KEY_1)
	await answer(KEY_1)
	if e.teams.has("119"):
		var truck = e.teams["119"].car
		truck.at = maxf(truck.at,truck._routes["去"].goal-60)
		truck._pose(truck.ride.half)
		truck.ride.reset_physics_interpolation()
	if not await arrive("119"): return
	var m = e.teams["119"]
	check(await until(func(): return m.stage=="扑火",90),"消防员到位")
	for i in 2: check(e.far(m.crew[i].at,v.place.stands[i])<1.2,"消防员 %d 站到位，差 %.1f 米"%[i+1,e.far(m.crew[i].at,v.place.stands[i])])
	var before: float = m.event.fire.left()
	var ride: Node3D = m.car.ride
	if await use(m.handle,"车上的灭火器",ride.global_transform*Vector3(3.0,0.2,1.2)):
		check(city.firehouse.gun.kind=="灭火器","拿到灭火器")
	check(await until(func(): return m.event.fire.out,80),"火灭了，从 %.2f 开始扑，用了 %.0f 秒"%[before,m.t])
	check(await until(func(): return m.stage=="收队",90),"收队")
	check(city.firehouse.gun.kind=="" and city.firehouse._handles.all(func(h): return is_instance_valid(h)),"灭火器还回去了")
	p.global_position += Vector3(260,0,0)
	check(await until(func(): return e.teams.is_empty() and e.event==null,60) and city.firehouse.others.is_empty(),"都收拾干净")
	check(city._details.interiors.burning.is_empty() and city.tenants.burning.is_empty(),"楼不再当着火的算")

func _店铺着火() -> void: await _blaze("店铺")
func _居民楼着火() -> void: await _blaze("居民楼")
func _写字楼着火() -> void: await _blaze("写字楼")

## 换着地方多挑几回，没有一回落在街上
func _火在屋里() -> void:
	var seen := {}
	var out := 0
	var count := 0
	var city = travel.city
	for i in 8:
		e.reset()
		p.velocity = Vector3.ZERO
		p.global_position = city.get_node("进城的地方").global_position+Vector3(cos(i*TAU/8)*(200+i%3*60),1,sin(i*TAU/8)*(200+i%3*60))
		await frames(25)
		for only: String in ["","店铺","居民楼","写字楼"]:
			var q: Dictionary = e._find_fire(only)
			if q.is_empty(): continue
			count += 1
			seen[q.kind] = seen.get(q.kind,0)+1
			if not indoors(q.fire.origin) or indoors(q.door):
				out += 1
				print("    火在里头 ",indoors(q.fire.origin)," 门口在里头 ",indoors(q.door),"：",q.kind," ",q.name," ",q.fire.origin)
	print("    ",seen)
	check(count>=8 and out==0,"挑了 %d 回，%d 回不在楼里"%[count,out])

func _打架() -> void:
	if not await event("打架"): return
	await use(e.event.folk["甲"].spot,"打架的人",e.event.folk["甲"].at-travel.origin()+Basis(Vector3.UP,e.event.yaw)*Vector3(-0.6,0.2,1.3))
	check(e.event.tried==1,"劝了一句，不听")
	# 打错号码，接线员替你转
	await phone("120")
	await answer(KEY_1)
	check(e.talk.num=="110","转给了 110")
	await answer(KEY_1)
	await answer(KEY_1)
	if not await arrive("110"): return
	var m = e.teams["110"]
	check(await until(func(): return m.stage=="问",40),"民警把人分开")
	await frames(90)
	var lead = m.crew[0]
	await use(lead.spot,"民警",lead.at-travel.origin()+(lead.at-m.event.at).normalized()*1.4+Vector3.UP*0.2)
	check(m.told,"说了看见的")
	check(await until(func(): return m.stage=="上车",70) and m.spots.any(func(n): return n is Node3D and n.get_parent()==m.car.car._frame),"人带上警车后座")
	check(await until(func(): return m.stage=="收队",40),"收队")
	p.global_position += Vector3(260,0,0)
	check(await until(func(): return e.teams.is_empty() and e.event==null,60),"都收拾干净")

func _路边() -> void:
	var q: Array = e._find_place()
	check(not q.is_empty(),"找着路边一块空地")
	if q: p.global_position = q[0]-travel.origin()+Vector3.UP*0.3
	await frames(30)

func _找来(num: String) -> Variant:
	if not await arrive(num): return null
	var m = e.teams[num]
	check(await until(func(): return m.crew and m.crew[0].has_meta("问过"),50),"带头的走到跟前问话")
	if not m.crew: return null
	var lead = m.crew[0]
	var v: Vector3 = (lead.spot.get_child(0).global_position-p.eye()).normalized()
	p.look_to(atan2(-v.x,-v.z),asin(v.y))
	await frames(3)
	check(p.target==lead.spot,"对得准（%s）"%(p.target.prompt() if p.target else "空"))
	await tap(KEY_E)
	return m

func _自己() -> void:
	await _路边()
	p.life.data.needs[0] = 40.0
	await phone("120")
	await answer(KEY_2)
	await answer(KEY_1)
	var m = await _找来("120")
	if not m: return
	check(m.mine and m.stage=="等人","医生让上车")
	await until(func(): return e.far(m.crew[0].at,m.crew[0].at)==0,1)
	await use(m.spots[0],"车后门",m.car.ride.global_transform*Vector3(0,0.2,4.4))
	check(m.riding,"上了救护车")
	Engine.time_scale = 1
	check(await until(func(): return m.car.arrived and m.stage=="收队",330),"开到医院")
	print("    离医院 %.0f 米"%travel.hospital.global_position.distance_to(p.global_position))
	check(travel.hospital.global_position.distance_to(p.global_position)<140,"停在医院外头")
	await tap(KEY_E)
	await frames(30)
	check(not p.held and p.life.data.get("visit",{}).get("step","")=="就诊","挂好了号："+str(p.life.data.get("visit",{})))

func _谎报() -> void:
	await _路边()
	e.pranks = 2
	var cash: int = p.life.data.cash
	await phone("110")
	await answer(KEY_1)
	await answer(KEY_2)
	await answer(KEY_3)
	var m = await _找来("110")
	if not m: return
	check(e.pranks==3 and p.life.data.cash==cash-100,"第三回谎报罚了款")
	check(await until(func(): return m.stage=="收队",40),"收队")

func _丢了() -> void:
	await _路边()
	e.pranks = 0
	await phone("110")
	await answer(KEY_2)
	await answer(KEY_1)
	if await _找来("110"): check(e.pranks==0,"丢东西报警不算谎报")

func _撒手() -> void:
	if not await event("晕倒"): return
	await phone("120")
	await answer(KEY_1)
	await answer(KEY_1)
	await tap(KEY_Y)
	p.global_position += Vector3(420,0,0)
	check(await until(func(): return e.event==null and e.teams.is_empty(),240),"撒手走远，事情自己了结")

func _路人() -> void:
	if not await burn("店铺"): return
	e.event.age = 149
	check(await until(func(): return e.teams.has("119"),5),"没人打，路人打了")
	await arrive("119")
	p.life.restored.emit()
	await frames(5)
	check(e.event==null and e.teams.is_empty() and travel.city.firehouse.others.is_empty(),"读档都收走")

func _冒事() -> void:
	e.auto = true
	var spots := ["进城的地方"]
	var ok := 0
	for i in 12:
		e.reset()
		e.next = 0.01
		var turn := i*TAU/12
		p.global_position = travel.city.get_node("进城的地方").global_position+Vector3(cos(turn)*260,1,sin(turn)*260)
		p.look_to(turn,0)
		await frames(45)
		if e.event: ok += 1
	e.auto = false
	check(ok>=6,"换 12 个地方，%d 处冒得出事"%ok)

func _村里() -> void:
	travel.arrange(false)
	p.global_position = travel._home
	await frames(60)
	await phone("120")
	await answer(KEY_2)
	await answer(KEY_1)
	var m = e.teams.get("120")
	print("    ","派了，%d 米"%m.car.left() if m else "没派："+e.talk.line)
	check(m==null and e.talk.line.contains("城外"),"村里叫不来车，接线员说清楚")
	travel.arrange(true)
