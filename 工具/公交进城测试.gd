extends SceneTree
## 从布袋沟站台坐班车进城，跟着引路一觉睡到，再在长椅上等车。原点会从村里换到城里，人不能掉出车厢。
## Godot --headless --fixed-fps 60 --path . --script res://工具/公交进城测试.gd
const Body := preload("res://脚本/公交造型.gd")
var failed := false

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool, words: String) -> void:
	print(words," ",ok)
	if not ok:
		failed = true
		push_error(words)

func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var hud = current_scene.get_node("界面")
	var world: Travel = hud.travel
	var t = hud.transport
	var f = t.fleet
	var p := world.player
	world.day_night.hour = 9
	p.life.data.enabled = true
	p.life.data.cash = 50
	var r: Dictionary = t.planner.plan(Vector2(0,20),world._flat(world._city_at))
	t.begin_guide(r.legs,world._flat(world._city_at),"新华广场")
	var leg: Dictionary = r.legs[0]
	var line: Dictionary = f.lines[leg.line]
	var from: int = line.stops[leg.on]
	p.global_position = f.stops.waiting_at(from)+Vector3.UP*0.6
	for i in 90: await physics_frame
	check(f.stops.live.has(from) and p.is_on_floor(),"站在 %s 的站台上"%f.names[from])
	# 坐在站台上眯到车来：村里的小站没有长椅，直接调时间
	var next: Array = f.arrival(leg.line,leg.on)
	check(next[0]<INF,"有班次 %.0f 秒后"%next[0])
	if next[0]>25:
		f.pass_time(next[0]-15,0.1)
		for b in f.live.duplicate(): f._retire(b,false)
		f._last = Vector2.INF
	var bus = null
	for i in 60*90:
		await physics_frame
		for b in f.live:
			if b.id==leg.line and b.dwell>0 and b.gate>0.9: bus = b
		if bus: break
	check(bus!=null,"班车来了 "+line.n)
	if bus==null:
		quit(1)
		return
	var x := bus.a.global_transform as Transform3D
	p.global_position = x*Vector3(0.6,Body.FLOOR+0.05,-4.7)
	for i in 4: await physics_frame
	check(f.aboard==bus and f.guide.line==leg.line and f.guide.off==leg.off,"上对了车")
	f.pay()
	check(p.life.data.cash==50-line.fare,"车票 %d 元"%line.fare)
	for i in Body.SEATS.size():
		if not bus.riders.has(i):
			f.sit(i)
			break
	var hour := world.day_night.hour
	var date := world.day_night.date
	check(not world.in_city,"还在村里")
	await f.nap()
	for i in 30: await physics_frame
	var passed: float = world.day_night.hour-hour+24*(world.day_night.date-date)
	check(world.in_city,"睡醒已经进城")
	check(passed>0.5 and passed<3,"路上过了 %.1f 小时"%passed)
	check(f.aboard==bus and f.seat>=0 and p.held,"还坐在车上")
	check(p.life.data.needs[0]>50,"没饿坏")
	var eye: Vector3 = bus.a.global_transform.affine_inverse()*p.cam.global_position
	check(absf(eye.x)<1.1 and eye.y>1 and eye.y<2,"眼睛在车厢里 %s"%eye)
	check(bus.next==leg.off or bus.next==leg.off-1,"快到 "+f.names[line.stops[leg.off]])
	for i in 60*90:
		await physics_frame
		if bus.dwell>0 and bus.gate>0.9 and bus.next==leg.off: break
	check(bus.next==leg.off and bus.gate>0.9,"到站开门")
	f.stand()
	p.global_position = bus.a.global_transform*Vector3(2.4,0.2,0.35)
	for i in 10: await physics_frame
	check(f.aboard==null,"下车")
	check(t.journey.is_empty() or t.journey.step==1,"引路接着指下一段")
	# 找个有长椅的站台，坐下眯到车来
	var here := world.where()
	var bench := -1
	for q in f.stops.around(Vector2(here.x,here.z),900):
		if f.served[q[1]].size()>3 and not f.stops.coming(q[1]).is_empty():
			bench = q[1]
			break
	p.global_position = f.stops.waiting_at(bench)-world.origin()+Vector3.UP*0.3
	for i in 90: await physics_frame
	var s = f.stops.live[bench]
	check(s.shelter,"有站棚 "+f.names[bench])
	f.stops.rest(s,Vector3(-1.4,s.floor+0.56,s.edge+3.4))
	for i in 5: await physics_frame
	check(p.held and f.seated(),"坐在长椅上")
	await f.nap()
	check(f.stops.sitting==s,"睡醒还在长椅上")
	var came := false
	for i in 60*45:
		await physics_frame
		for b in f.live:
			if b.dwell>=0 and not b.final and b.line.stops[b.next]==bench: came = true
		if came: break
	check(came,"车真的来了")
	f.stops.stand()
	for i in 20: await physics_frame
	check(not p.held and p.is_on_floor() and absf(p.global_position.y)<0.4,"起身站在人行道上")
	world.arrange(false)
	unload_current_scene()
	await create_timer(0.5).timeout
	quit(int(failed))
