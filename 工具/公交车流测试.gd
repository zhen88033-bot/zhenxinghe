extends SceneTree
## 让真实线路的公交在市区跑几分钟：不闯红灯、不压别的车、不堵死，进站停得准。
## Godot --headless --fixed-fps 60 --path . --script res://工具/公交车流测试.gd
var failed := false

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool, words: String) -> void:
	print(words," ",ok)
	if not ok:
		failed = true
		push_error(words)

func corners(a: Node3D) -> PackedVector2Array:
	var r := PackedVector2Array()
	for q: Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
		var p: Vector3 = a.transform*Vector3(q.x*(a.wide-0.12),0,q.y*(a.half-0.15))
		r.append(Vector2(p.x,p.z))
	return r

func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var hud = current_scene.get_node("界面")
	var world: Travel = hud.travel
	var flow = hud.transport.flow
	var f = flow.buses
	var p := world.player
	world.day_night.running = false
	world.arrange(true)
	for place in [["星华广场",Vector2(0,0),10.0],["早高峰",Vector2(700,-250),8.0],["学林东街",Vector2(5200,-1500),14.0]]:
		world.day_night.hour = place[2]
		p.global_position = Vector3(place[1].x,45,place[1].y)-world._base
		p.set_flying(true)
		p.set_physics_process(false)
		f.pass_time(37,0)
		for i in 5: await physics_frame
		var red := 0
		var blind := {}
		var crash := {}
		var calls := 0
		var short := 0
		var stuck := {}
		var seen := {}
		var before := {}
		var rode := 0.0
		for i in 60*75:
			await physics_frame
			for b in f.live:
				seen[Vector2i(b.id,b.k)] = true
				var was: Array = before.get(b,[b.s,b.dwell,b.k])
				if was[2]==b.k:
					rode += maxf(0,b.s-was[0])
					# 车头越过停止线的那一刻必须不是红灯，右转除外
					if b.light<b.line.spans.size():
						var line: float = b.line.spans[b.light].x-5.6
						var e: int = b.line.lights[b.light*3]
						if was[0]<line and b.s>=line and b.line.lights[b.light*3+2]!=2 and flow.cross.entries.has(e):
							var q: Dictionary = flow.cross.entries[e]
							if flow.cross.light(q.j,q.arm.group,b.line.lights[b.light*3+2]==0)[0]==2: red += 1
					if was[1]<0 and b.dwell>=0 and not b.ask and not b.final:
						calls += 1
						if absf(b.s-b.line.at[b.next])>0.2: short += 1
				# 路口有灯，线路里却没记，就会闷头闯过去
				var here: int = b.a.edge
				if here>=0 and flow.cross.entries.has(here) and b.piece+1<b.line.edges.size():
					var known := false
					for j in b.line.spans.size(): known = known or b.line.lights[j*3]==here
					# 并进了对面那幅路的路口，公交照停止线停，见 公交.gd 的 _bare_light
					if not known and not flow.cross.entries[here].j.wide: blind[here] = b.line.n
				before[b] = [b.s,b.dwell,b.k]
				if b.stuck>50: stuck[Vector2i(b.id,b.k)] = [b.line.n,roundi(b.s),b.a.position.snapped(Vector3.ONE)]
			if i%10==0:
				var all: Array = f.actors.duplicate()
				for a in flow.cars: if a.visible: all.append(a)
				for b in f.live:
					for o in all:
						if o==b.a or o.position.distance_squared_to(b.a.position)>150: continue
						if absf(o.position.y-b.a.position.y)>2: continue
						if not Geometry2D.intersect_polygons(corners(b.a),corners(o)).is_empty():
							var key := [b.line.n,b.k,o.get_instance_id()]
							crash[key] = crash.get(key,0)+1
		var long := crash.keys().filter(func(k: Array) -> bool: return crash[k]>6)
		print(place[0]," 车次 ",seen.size()," 停站 ",calls," 开了 ",roundi(rode)," 米　擦碰 ",crash.size()," 压着超过一秒 ",long.size()," ",long.slice(0,6))
		check(seen.size()>=5 and rode>600,place[0]+" 有公交在跑")
		check(red==0,place[0]+" 不闯红灯 %d"%red)
		check(blind.is_empty(),place[0]+" 有灯的路口都知道 %s"%[blind])
		check(short==0,place[0]+" 停站停得准")
		check(long.size()<=seen.size()*0.12,place[0]+" 不压别的车")
		check(stuck.is_empty(),place[0]+" 不堵死 %s"%[stuck.values()])
	# 前面趴着一辆坏车，等够了得能走
	var held = null
	for b in f.live:
		if b.dwell<0 and not b.final and b.a.speed>5 and b.a.turn.is_empty() and b.line.at[b.next]-b.s>60 and (b.light>=b.line.spans.size() or b.line.spans[b.light].x-b.s>60): held = b
	check(held!=null,"找到一辆正在开的公交")
	if held:
		var wreck = flow.cars[0]
		var from: float = held.s
		var spot: Vector3 = f.point(held.line,held.s+32)
		var waits := 0.0
		var close := INF
		var gone := false
		for i in 60*45:
			# 每帧按回原处，车流自己开不走它；让它离场以后就不再管
			if waits>20 and held.stuck<1: gone = true   # 计时清零，就是让坏车离场了
			if not gone:
				wreck.position = spot
				wreck.rotation = held.a.rotation
				wreck.speed = 0
				wreck.show()
				close = minf(close,spot.distance_to(held.a.position)-held.a.half-wreck.half)
			await physics_frame
			waits = maxf(waits,held.stuck)
			if held not in f.live or held.s>from+45: break
		check(gone and waits>15 and close>0,"停在坏车后面 %.1f 米"%close)
		check(held.s>from+45,"坏车离场后接着开 等了 %.0f 秒"%waits)
	# 一趟车的开销
	var cost := 0
	for i in 200:
		var t := Time.get_ticks_usec()
		f.tick(1.0/60,Vector2(world.where().x,world.where().z))
		cost += Time.get_ticks_usec()-t
	print("公交每帧 %.2f 毫秒，%d 辆车 %d 个站台"%[cost/200000.0,f.live.size(),f.stops.live.size()])
	check(cost/200000.0<4,"公交开销")
	p.set_physics_process(true)
	unload_current_scene()
	await create_timer(0.5).timeout
	quit(int(failed))
