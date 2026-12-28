extends SceneTree
## 公交线网和乘车的全过程：不用传送，靠走路上下车。
## Godot --headless --fixed-fps 60 --path . --script res://工具/公交测试.gd
const Body := preload("res://脚本/公交造型.gd")
var failed := false
var world: Travel
var p: Player
var flow
var f

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool, words: String) -> void:
	print(words," ",ok)
	if not ok:
		failed = true
		push_error(words)

func frames(n: int) -> void:
	for i in n: await physics_frame

## 朝车厢坐标或站台坐标里的一点走，走到或者走了 limit 秒为止
func walk(at: Callable, limit := 8.0) -> bool:
	for i in int(limit*60):
		var v: Vector3 = at.call()-p.global_position
		v.y = 0
		if v.length()<0.12: return true
		p.look_to(atan2(-v.x,-v.z),0)
		p.touch_keys[KEY_W] = minf(1,v.length()*3+0.25)
		await physics_frame
	p.touch_keys.clear()
	return false

func halt() -> void:
	p.touch_keys.clear()
	await frames(6)

func in_bus(b, v: Vector3) -> Callable:
	return func() -> Vector3: return b.a.global_transform*v

func network() -> void:
	check(f.lines.size()>400,"线路 %d 条单向"%f.lines.size())
	check(f.names.size()>2500,"站台 %d 个"%f.names.size())
	var bad := 0
	var far_stop := 0
	var steep := 0
	for id in f.lines.size():
		var line: Dictionary = f.lines[id]
		if line.stops.size()<2 or line.track.size()!=line.far.size() or line.time.size()!=line.far.size(): bad += 1
		for i in line.stops.size():
			var s: Vector3 = f.point(line,line.at[i])
			if i>0 and line.at[i]<=line.at[i-1]: bad += 1
			if not id in f.served[line.stops[i]]: bad += 1
			# 车停下来时离站台中线不远，车身正好靠着路沿
			var spot: Vector3 = f.spots[line.stops[i]]
			var side: Vector2 = -f.dirs[line.stops[i]].orthogonal()
			var v := Vector2(s.x-spot.x,s.z-spot.z)
			if absf(v.dot(f.dirs[line.stops[i]]))>3 or absf(v.dot(side)-(f.info[line.stops[i]*4+2]/2-1.6))>0.6: far_stop += 1
		for i in range(1,line.track.size()):
			if line.track[i].distance_to(line.track[i-1])>60: steep += 1
	check(bad==0,"线路数据完整 %d"%bad)
	check(far_stop<f.names.size()*0.03,"进站靠边 %d 处不贴边"%far_stop)
	check(steep==0,"行车线不断开")
	# 游戏里叫得上名字的地方，五百米内要有站
	var city := world.city.position
	var missing := []
	for q in ["星河中学/校门口","星河高级中学/校门口","星河大学南校区/北门","星河小学/校门口","星河幼儿园/园门口","进城的地方"]:
		var g: Vector3 = world.city.get_node(q).global_position-world.city.global_position+world._city_at
		if f.stops.around(Vector2(g.x,g.z),500).is_empty(): missing.append(q)
	check(missing.is_empty(),"学校和广场附近有站 %s"%[missing])
	check(not f.stops.around(Vector2.ZERO,700).is_empty(),"星兜沟有站")

## 查怎么坐、引路
func ask(t) -> void:
	var c: Vector2 = t.base
	var began := Time.get_ticks_msec()
	var r: Dictionary = t.planner.plan(c+Vector2(60,60),c+t.flat(t.EAST))
	print("算一次 ",Time.get_ticks_msec()-began," 毫秒")
	check(not r.is_empty() and not r.legs.is_empty(),"星华广场到东站有车坐")
	for leg in r.legs: print("  ",t.leg_text(leg))
	var line_up := true
	var last := c+Vector2(60,60)
	for leg in r.legs:
		var line: Dictionary = f.lines[leg.line]
		if leg.off<=leg.on or last.distance_to(t.flat(f.spots[line.stops[leg.on]]))>1600: line_up = false
		last = t.flat(f.spots[line.stops[leg.off]])
	check(line_up and last.distance_to(c+t.flat(t.EAST))<1600,"一段接一段走得通")
	r = t.planner.plan(Vector2(0,20),c)
	check(not r.is_empty() and not r.legs.is_empty(),"星兜沟坐公交能进城")
	if not r.is_empty():
		for leg in r.legs: print("  ",t.leg_text(leg))
	check(t.planner.plan(c,c+Vector2(200,0)).legs.is_empty(),"两百米不用坐车")
	var got: Dictionary = t.planner.search("博物院")
	check(not got.stops.is_empty(),"搜得到博物院")
	check(not t.planner.search("4路").lines.is_empty() and f.lines[t.planner.search("4路").lines[0]].n=="4路","搜得到 4 路")
	# 面板每一页都打得开
	t.open()
	check(paused and t.visible,"出行面板")
	t.ways()
	t.advise(c+t.flat(t.EAST),"枕川东站")
	check(t.list.get_child_count()>4,"给出坐法")
	t.finder()
	for node in t.list.get_children():
		if node is LineEdit:
			node.text = "星华广场"
			node.text_changed.emit(node.text)
	check(t.list.get_child(3).get_child_count()>0,"边打字边出结果")
	t.route_page(0)
	r = t.planner.plan(c+Vector2(60,60),c+t.flat(t.EAST))
	t.begin_guide(r.legs,c+t.flat(t.EAST),"枕川东站")
	check(not paused and not t.visible and f.guide.line==r.legs[0].line and hud.atlas.target.is_finite(),"引路到站台")
	t.stop_guide()
	check(f.guide.is_empty() and not hud.atlas.target.is_finite(),"取消引路")

var hud

func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	hud = current_scene.get_node("界面")
	world = hud.travel
	flow = hud.transport.flow
	f = flow.buses
	p = world.player
	network()
	world.day_night.running = false
	world.day_night.hour = 10
	p.life.data.enabled = true
	p.life.data.cash = 50
	world.arrange(true)
	p.global_position = world.city.get_node("进城的地方").position
	await frames(20)
	ask(hud.transport)
	# 找广场边的站，走到前门那儿等
	var here := world.where()
	var stop: int = -1
	for q in f.stops.around(Vector2(here.x,here.z),500):
		if f.stops.live.has(q[1]) or q[0]<400:
			stop = q[1]
			break
	check(stop>=0,"附近的站 "+f.names[stop])
	p.global_position = f.stops.waiting_at(stop)-world.origin()+Vector3.UP*0.2
	await frames(75)
	check(f.stops.live.has(stop),"站台搭好了")
	var stand = f.stops.live[stop]
	check(stand.board.text.contains("→") and stand.title.text==f.names[stop],"站牌写着线路")
	var first: String = stand.board.text
	f.stops._flip(stand)
	check(stand.board.text!=first,"站牌能翻页")
	check(stand.led.text.contains("站") or stand.led.text.contains("进"),"电子屏报站 "+stand.led.text)
	check(p.is_on_floor() and absf(p.global_position.y-0.06)<0.12,"站在站台上")
	# 等车。后面带个秒数就错开这么久再等，好碰上不同的车和红灯：-- 40
	if not OS.get_cmdline_user_args().is_empty(): f.pass_time(float(OS.get_cmdline_user_args()[0]),0)
	var bus = null
	var waited := 0
	while waited<60*200 and bus==null:
		await physics_frame
		waited += 1
		for b in f.live:
			if b.dwell>=0 and b.gate>0.9 and not b.ask and not b.final and b.line.stops[b.next]==stop and b.next<b.line.stops.size()-3: bus = b
	check(bus!=null,"等了 %d 秒来车 %s"%[waited/60,bus.line.n if bus else "没有"])
	if bus==null:
		quit(1)
		return
	# 从前门走上去
	await walk(in_bus(bus,Vector3(2.1,0,-4.72)),4)
	print("门口 ",bus.a.global_transform.affine_inverse()*p.global_position)
	await walk(in_bus(bus,Vector3(0.6,0,-4.72)),4)
	check(f.aboard==bus,"迈上了 "+bus.line.n)
	if f.aboard!=bus:
		print("人在车厢坐标 ",bus.a.global_transform.affine_inverse()*p.global_position," 开门 ",bus.gate," 停了 ",bus.dwell)
		quit(1)
		return
	await walk(in_bus(bus,Vector3(0.45,0,-4.55)),3)
	await halt()
	check(absf(p.global_position.y-bus.a.global_position.y-Body.FLOOR)<0.1,"站在车厢地板上")
	# 准星对着投币机按 E
	var v: Vector3 = bus.a.global_transform*Vector3(0.0,1.3,-4.9)-p.cam.global_position
	p.look_to(atan2(-v.x,-v.z),atan2(v.y,Vector2(v.x,v.z).length()))
	await frames(3)
	check(p.target!=null and p.target.prompt().contains("投币"),"准星对着投币机")
	if p.target: p.target.use()
	check(p.life.data.cash==50-bus.line.fare and bus.paid,"投币 %d 元"%bus.line.fare)
	# 车开起来，人跟着走，还能在过道里走动
	await walk(in_bus(bus,Vector3(0.2,0,-3.6)),4)
	await walk(in_bus(bus,Vector3(0.1,0,-1.0)),4)
	await halt()
	var guard := 0
	while bus.a.speed<4 and guard<60*60:
		await physics_frame
		guard += 1
	check(bus.a.speed>=4 and f.aboard==bus,"开车了 %.1f 米/秒"%bus.a.speed)
	var spot: Vector3 = bus.a.global_transform.affine_inverse()*p.global_position
	var start := world.where()
	var drift := 0.0
	for i in 240:
		await physics_frame
		drift = maxf(drift,(bus.a.global_transform.affine_inverse()*p.global_position).distance_to(spot))
	check(drift<0.08,"站着不动不会在车里滑 %.3f 米"%drift)
	check(world.where().distance_to(start)>8,"跟着车走了 %.0f 米"%world.where().distance_to(start))
	await walk(in_bus(bus,Vector3(0.0,0,1.2)),5)
	await halt()
	var aisle: Vector3 = bus.a.global_transform.affine_inverse()*p.global_position
	check(f.aboard==bus and aisle.z>0.6,"车开着也能往后走 %.1f"%aisle.z)
	# 准星对着后门按钮，登记下一站下车。
	var look: Vector3 = bus.a.to_global(Body.STOP_BUTTONS[1])-p.cam.global_position
	p.look_to(atan2(-look.x,-look.z),atan2(look.y,Vector2(look.x,look.z).length()))
	await frames(3)
	check(p.target!=null and p.target.prompt().contains("按铃"),"准星对着下车按钮")
	if p.target: p.target.use()
	check(bus.stop_request and not bus.ask and bus.signs.rear.text.contains("已登记"),"登记下一站下车并点亮车门提示")
	# 坐下、起身
	var free := -1
	for i in Body.SEATS.size():
		if not bus.riders.has(i): free = i
	check(free>=0,"有空座")
	f.sit(free)
	await frames(30)
	check(p.held and f.seat==free,"坐下")
	check(absf((bus.a.global_transform.affine_inverse()*p.cam.global_position).x-Body.SEATS[free][0])<0.05,"眼睛在座位上")
	check(absf(world.saved_position().y-bus.a.position.y-Body.FLOOR)<0.3,"坐着存档不会掉到地下")
	# 打盹到下一站
	var next: int = bus.next
	var before: float = bus.s
	if bus.line.at[next]-bus.s>120:
		f.guide = {line=bus.id,off=next+1}
		await f.nap()
		f.guide.clear()
		check(f.aboard==bus and bus.next==next and bus.s>before and absf(bus.line.at[next]-bus.s)<90,"眯到 "+f.names[bus.line.stops[next]])
	else: print("离站太近，不打盹")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	key.pressed = true
	f._unhandled_key_input(key)
	await frames(5)
	check(not p.held and f.aboard==bus and f.seat<0,"按 E 起身")
	check(absf(p.global_position.y-bus.a.global_position.y-Body.FLOOR)<0.15,"起身站在过道")
	# 到站从后门下
	guard = 0
	while not (bus.dwell>=0 and bus.gate>0.9) and guard<60*90:
		await physics_frame
		guard += 1
	check(bus.dwell>=0,"到站开门")
	check(bus.visual.ramps[1].visible and not bus.steps[1].disabled,"后门坡板展开并可踩踏")
	var line: Dictionary = bus.line
	var at: int = line.stops[bus.next]
	await walk(in_bus(bus,Vector3(0.05,0,0.35)),6)
	await walk(in_bus(bus,Vector3(0.9,0,0.35)),4)
	await walk(in_bus(bus,Vector3(2.6,0,0.35)),4)
	await halt()
	check(f.aboard==null and not p.held and not p.locked,"从后门下了车")
	check(not bus.stop_request and not bus.signs.rear.text.contains("已登记"),"下车后清除请求")
	var s: Vector3 = f.spots[at]
	check(world.where().distance_to(s)<14,"下在 %s 站台边"%f.names[at])
	check(p.is_on_floor(),"踩在地上")
	guard = 0
	var patience := 0
	while bus in f.live and bus.a.position.distance_to(world.where())<40 and guard<60*120:
		await physics_frame
		guard += 1
		if bus.dwell>=0: patience += 1
		if guard%600==0: print("  下车后 %d 秒：离站 %.1f 米 停站 %.1f 车速 %.1f 堵了 %.1f 门 %.1f 人在车旁 %s"%[guard/60,bus.s-line.at[line.stops.find(at)],bus.dwell,bus.a.speed,bus.stuck,bus.gate,bus.a.global_transform.affine_inverse()*p.global_position])
	check(patience<60*14,"下了车就关门走，不白等 %d 秒"%[patience/60])
	if guard>=60*120:
		print("  坡道 灯 ",bus.line.spans[bus.light].x-bus.s if bus.light<bus.line.spans.size() else INF," 人 ",bus.a.transform.affine_inverse()*(p.global_position-flow.global_position))
		for o in flow.cars+flow.riders+flow.people+f.actors:
			if o==bus.a or not o.visible: continue
			var q: Vector3 = bus.a.transform.affine_inverse()*o.position
			if absf(q.x)<5 and q.z<0 and q.z>-60: print("  前面 ",o.kind," ",q.snapped(Vector3.ONE*0.1)," 朝向差 ",roundi(rad_to_deg(angle_difference(bus.a.rotation.y,o.rotation.y)))," 车速 ",o.speed," 等了 ",o.get("waited")," 沿边 ",o.edge," ",o.along," 转弯 ",not o.turn.is_empty())
	check(guard<60*120,"车接着开走了")
	# 请师傅半路停车
	bus = null
	for b in f.live:
		if b.dwell<0 and not b.final and b.a.speed>4 and b.a.turn.is_empty(): bus = b
	if bus:
		p.global_position = bus.a.global_transform*Vector3(0,Body.FLOOR+0.05,3.3)
		f._enter(bus)
		f._moved = world.where()
		await frames(5)
		check(f.aboard==bus,"在车上")
		f._ask()
		guard = 0
		while bus.gate<0.9 and guard<60*60:
			await physics_frame
			guard += 1
		check(bus.gate>=0.9,"师傅靠边开了门")
		# 传送走，车上状态要收拾干净
		p.global_position += Vector3(0,0,60)
		await frames(3)
		check(f.aboard==null and f._spots.is_empty(),"人不在车上就松手")
	# 深夜没有车
	world.day_night.hour = 3
	await frames(2)
	var day_lines: int = f.lines.filter(func(q: Dictionary) -> bool: return f.running(q)).size()
	check(day_lines<f.lines.size()*0.1,"凌晨只剩 %d 条夜班线"%day_lines)
	world.day_night.hour = 10
	unload_current_scene()
	await create_timer(0.5).timeout
	quit(int(failed))
