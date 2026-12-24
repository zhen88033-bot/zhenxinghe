extends SceneTree
## 星华派出所：从人行道走进院子、各间屋，捡东西交柜台、送妞妞、跟巡逻、拍证件照，半路走开和存档都查。
##   DREAM_TEST=1 APPDATA=.godot/test/… godot --headless --fixed-fps 60 --script res://工具/派出所测试.gd [-- 只跑哪几段]
const Station := preload("res://脚本/派出所.gd")
const Errands := preload("res://脚本/派出所差事.gd")
const Life := preload("res://脚本/生存.gd")
var failed := 0
var p: Player
var st
var e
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

func walk(to: Vector2, seconds := 30.0, near := 0.5, run_on := true) -> bool:
	for i in int(seconds*60):
		var d := to-Vector2(at().x,at().z)
		if d.length()<near:
			p.touch_keys.clear()
			return true
		p.look_to(st.global_rotation.y+atan2(-d.x,-d.y),0)
		p.touch_keys[KEY_W] = 1.0
		if run_on: p.touch_keys[KEY_SHIFT] = 1.0
		await physics_frame
	p.touch_keys.clear()
	print("  卡在 ",at()," 要去 ",to)
	return false

## 从 from 站着，真用准星对准再按 E
func use(spot: Node3D, title: String, lift := 0.0) -> void:
	var goal: Vector3 = spot.get_child(0).global_position+Vector3.UP*lift
	var v := (goal-p.eye()).normalized()
	p.look_to(atan2(-v.x,-v.z),asin(v.y))
	await frames(3)
	check(p.target==spot,"%s 对得准（%s）"%[title,p.target.prompt() if p.target else "空"])
	if p.target!=spot: return
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	key.pressed = true
	root.push_input(key,true)
	await frames(2)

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
	ui.day_night.date = DayNight.day_of(2026,6,16)
	ui.day_night.preview = 0
	ui.day_night.hour = 11
	travel.arrange(true)
	st = travel.city.station
	if not st or not st.travel:
		print("没过 派出所没搭起来")
		quit(1)
		return
	e = st.errands
	p.life.data.cash = 100
	# 走路和办事不靠街上的车流，停掉它、放开帧率，一步从 19 毫秒降到 1 毫秒
	Engine.max_fps = 0
	travel.get_node("街上").process_mode = Node.PROCESS_MODE_DISABLED
	ui.transport.fleet.process_mode = Node.PROCESS_MODE_DISABLED
	await put(Vector3(0,0.4,16))
	await frames(20)
	var parts := OS.get_cmdline_user_args()
	for part in ["走路","失物","证件","巡逻","妞妞","走散","存档"]:
		if parts.is_empty() or part in parts:
			print("── ",part)
			await call(part)
	print("派出所测试 ","全过" if failed==0 else "没过 %d 项"%failed)
	quit(int(failed>0))

func 走路() -> void:
	check(ui.atlas.places.has(Station.NAME),"地图上有")
	var gate: Vector2 = ui.atlas.places[Station.NAME]-ui.atlas._city
	check(gate.distance_to(st.door())<4,"地图标的是院门")
	await put(Vector3(-40,0.4,Errands.KERB))
	# 从人行道进院门，绕过车位到楼门，再把各间屋走一遍
	for q in [Vector2(10,23.6),Vector2(10,10),Vector2(0,9),Vector2(0,1),Vector2(0,-3.5),Vector2(-6.4,-4),Vector2(-9,-4),Vector2(-6.4,-4),Vector2(6.4,-4),Vector2(9,-4),Vector2(6.4,-4),Vector2(6.4,-5.5),Vector2(6.4,-10),Vector2(6.4,-12.2),Vector2(9.5,-12.2),Vector2(6.4,-12.2),Vector2(6.4,-10),Vector2(-6.8,-10),Vector2(-6.8,-12.2),Vector2(-9.5,-12)]:
		check(await walk(q,25),"走得到 %s"%q)
	check(absf(at().y-Station.F)<0.08 and p.is_on_floor(),"屋里站在地上 %s"%at())
	check(travel.indoors(p.global_position),"算在屋里")
	await put(Vector3(0,0.4,8))
	check(not travel.indoors(p.global_position),"院子不算屋里")
	await frames(90)
	check(st._open<0.05,"人走开门就合上")
	check(p.test_move(p.global_transform.translated(st.global_basis*Vector3(0,0.3,-8.0)),st.global_basis*Vector3(0,0,-2.0)),"合上的门挡人")
	await put(Vector3(6.6,0.5,-3.2))
	var seat = st.get_children().filter(func(n) -> bool: return n is StaticBody3D and n.get("label")=="坐下歇会儿" and n.position.distance_to(Vector3(6,Station.F,-1.75))<0.1)[0]
	await use(seat,"长椅")
	await frames(10)
	check(p.held,"坐下了")
	p.touch_keys[KEY_W] = 1.0
	await frames(20)
	p.touch_keys.clear()
	check(not p.held,"迈步就起身")

func 失物() -> void:
	e.reset()
	await frames(4)
	var b: Dictionary = st.book()
	check(e._drop.visible,"路上有东西")
	var q: Vector3 = e._drop.position
	await put(q+Vector3(0.9,0.2,0.1))
	await use(e._drop_spot,"失物")
	check(b.get("carry","")!="","拿在手里 %s"%b.get("carry",""))
	await frames(4)
	await process_frame
	check(e._hand.visible and not e._drop.visible,"手里看得见，地上没了")
	check(await walk(Vector2(10,23.4),40) and await walk(Vector2(10,10)) and await walk(Vector2(0,9)) and await walk(Vector2(0,1)) and await walk(Vector2(-2.5,-5.6)),"拿着走到柜台")
	var mood: float = p.life.data.needs[5]
	await use(st.desk,"报案台")
	check(b.carry=="" and b.found==1 and p.life.data.needs[5]>mood,"交了，登记了，心情好些")
	await frames(40)
	check(st._shelf[0].mesh!=null,"失物架上多了一件")
	check(not e._drop.visible,"今天不再掉第二件")
	ui.day_night.date += 1
	await frames(6)
	check(e._drop.visible,"明天又有")

func 证件() -> void:
	st.book().erase("card")
	var press = st.get_children().filter(func(n) -> bool: return n is StaticBody3D and n.get("label")=="按快门拍证件照")[0]
	await put(Vector3(12.2,0.5,-4.7))
	await use(press,"快门")
	check(st._shot<0,"没站在脚印上不拍")
	await put(Vector3(11,0.5,-6.2))
	await use(press,"快门")
	check(await walk(Vector2(11,-4.9),5,0.2),"走开")
	await frames(120)
	check(st.book().get("card",0)==0,"按了快门走开就没拍上")
	await put(Vector3(11,0.5,-6.2))
	await use(press,"快门")
	await frames(120)
	check(st.book().get("card",0)==1,"拍好了")
	await put(Vector3(2.5,0.5,-5.6))
	var cash: int = p.life.data.cash
	await frames(30)
	await use(st.window,"户籍窗口")
	check(st.book().card==2 and p.life.data.cash==cash-Station.CARD_PRICE,"领了证，扣了工本费")

func 巡逻() -> void:
	e.reset()
	st.book().erase("day")
	st.book().erase("mask")
	await put(Vector3(4.4,0.4,3.0))
	await use(e._cop_spot,"韩警官")
	check(e.beat==0,"出发")
	var marks := [Errands.BIKE,Errands.BOX,Errands.CONE]
	var spots := [e._bike_spot,e._ads_spot,e._cone_spot]
	for i in 3:
		for k in 60*70:
			if Errands.STOPS.get(e.beat,-1)==i and e._hold>0: break
			var v: Vector3 = e.cop.at
			if Vector2(at().x-v.x,at().z-v.z).length()>3:
				var d := Vector2(v.x-at().x,v.z-at().z)
				p.look_to(st.global_rotation.y+atan2(-d.x,-d.y),0)
				p.touch_keys[KEY_W] = 1.0
			else: p.touch_keys.clear()
			await physics_frame
		p.touch_keys.clear()
		check(e._hold>0,"韩警官停在第 %d 处"%(i+1))
		await walk(Vector2(marks[i].x-1.5,23.75),12,0.3,false)   # 从灯杆和行道树当中过
		await walk(Vector2(marks[i].x+0.2,23.2),12,0.3,false)
		for n in 3 if i==1 else 1: await use(spots[i],"第 %d 处"%(i+1),0.2 if i==1 else 0.0)
		check(e.done(i),"第 %d 处自己动手弄好了"%(i+1))
	await frames(90)
	check(e._tilt[0]==0 and e._tilt[1]==0 and not e._ads[2].visible,"看着也都收拾好了")
	for k in 60*70:
		if e.beat<0: break
		if k%40==0: p.global_position = st.to_global(e.cop.at+Vector3(1.8,0.3,0.6))
		await physics_frame
	check(e.beat<0 and e.cop.at.distance_to(Errands.POST)<0.6,"走完一圈回到门口 %s"%e.cop.at)

func 妞妞() -> void:
	e.reset()
	st.book().erase("kid")
	e.reset()
	await put(Vector3(-4.2,0.5,-3.4))
	await use(e._kid_spot,"妞妞",-0.3)
	check(e.kid_state=="跟","跟上了")
	check(ui.atlas.destination=="便民药房门口的奶奶" and ui.atlas.target.distance_to(ui.atlas.places["便民药房"])<8,"地图指着药房")
	for q in [Vector2(0,-3),Vector2(0,3),Vector2(0,9),Vector2(10,10),Vector2(10,22),Vector2(7,Errands.KERB)]: check(await walk(q,20,0.6,false),"领着走 %s"%q)
	await frames(60)
	check(e.kid_state=="跟" and e.kid.at.distance_to(at())<4,"妞妞也出了门 %s"%e.kid.at)
	await use(e._kid_spot,"妞妞",-0.3)
	check(e.kid_state=="等","让她等就站住")
	await use(e._kid_spot,"妞妞",-0.3)
	check(await walk(Vector2(-244,Errands.KERB),170,1.5,false),"沿人行道走到药房")
	await frames(120)
	check(e.kid_state=="团圆","见着奶奶了 %s"%e.kid.at)
	check(st.book().get("kid",-1)==ui.day_night.date,"记下了")
	check(ui.atlas.destination=="","导航收了")
	await frames(60*20)
	await put(Vector3(-190,0.4,Errands.KERB))
	await frames(60*16)
	check(e.kid_state=="走了" and not e.kid.actor.visible,"祖孙走远了")
	ui.day_night.date += 1
	await frames(6)
	check(e.kid_state=="坐","换了一天又能帮忙")

func 走散() -> void:
	e.reset()
	st.book().erase("kid")
	e.reset()
	await put(Vector3(-4.2,0.5,-3.4))
	await use(e._kid_spot,"妞妞",-0.3)
	await walk(Vector2(0,3),20,0.6,false)
	await put(Vector3(0,0.4,40))
	await frames(10)
	check(e.kid_state=="等","跑远了她就站住等")
	await frames(60*61)
	check(e.kid_state=="坐" and e.kid.at.distance_to(Errands.BENCH)<0.1,"民警接回去了")
	st.book().erase("day")
	await put(Vector3(4.4,0.4,3.0))
	await use(e._cop_spot,"韩警官")
	await frames(60*5)
	p.global_position = st.to_global(Vector3(120,0.4,Errands.KERB))
	await frames(60*5)
	check(e._alone,"撇下韩警官，他自己巡")
	await frames(60*110)
	check(e.beat<0 and e.done(0) and e.done(2),"他自己也巡完了")
	ui.day_night.hour = 23
	await frames(30)
	check(not e.gran.actor.visible and not e.kid.actor.visible,"夜里没有妞妞")
	check(st._yard_lamps[0].visible,"院灯亮着")
	ui.day_night.hour = 11

func 存档() -> void:
	var b: Dictionary = st.book()
	b.carry = "手机"
	b.found = 3
	var d: Dictionary = p.life.data.duplicate(true)
	check(Life.valid(d),"存得下")
	d.station.card = 9
	check(not Life.valid(d),"坏数不认")
	d.erase("station")
	check(Life.valid(d),"旧档没有这一页也行")
	p.life.restore({"life":p.life.data.duplicate(true)})
	await frames(10)
	check(st.book().carry=="手机" and st.book().found==3,"读回来还在手里")
	p.life.restore({"life":d})
	await frames(10)
	check(st.book().get("found",0)==0,"读旧档从头记")
