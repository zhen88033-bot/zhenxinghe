extends "res://工具/路口测试.gd"
## 侧路接到双幅大路上的丁字路口：路口要横跨整条大路，再连跑两分半车流，按真实的物理帧跑，公交才会看路。
##   godot --headless --fixed-fps 60 --path . --script res://工具/丁字路口测试.gd -- 医院旁
## 最后那个参数换成 城西、对着的两个、带弯的，可以分开同时跑。
const SPOTS := {"医院旁":Vector2(967,380),"城西":Vector2(-1564,438),"对着的两个":Vector2(-178,2289),"带弯的":Vector2(-728,3708)}

func run() -> void:
	var title: String = (OS.get_cmdline_user_args()+PackedStringArray(["医院旁"]))[0]
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var travel: Travel = current_scene.get_node("界面").travel
	var flow = travel.get_node("街上")
	var cross = flow.cross
	travel.arrange(true)
	travel.player.set_physics_process(false)
	travel.day_night.running = false
	travel.day_night.hour = 12
	flow.set_physics_process(false)
	flow.rng.seed = 31
	var spot: Vector2 = SPOTS[title]
	travel.player.global_position = travel.city.to_global(Vector3(spot.x,1,spot.y))
	flow._physics_process(0.01)
	var j = null
	for q in flow.streets.crossings:
		if j==null or q.center.distance_to(flow.streets.base+spot)<j.center.distance_to(flow.streets.base+spot): j = q
	check(j.wide,"对面那幅并进了路口")
	var both := 0
	for a in j.arms:
		if a.roads.size()==2: both += 1
		check(a.zebra,"每臂都有斑马线")
		check(a.roads.any(func(r) -> bool: return r.coming_in) and a.roads.any(func(r) -> bool: return r.going_out),"每臂有进有出")
	check(both==2,"大路两头都是双幅")
	check(j.corners.all(func(q) -> bool: return not 1 in q.holes),"四周都是真的路边")
	travel.player.global_position = travel.city.to_global(Vector3(spot.x,40,spot.y))
	travel.player.set_flying(true)
	flow.set_physics_process(true)
	var red := {}
	var hits := {}
	var jay := {}
	var walked := {}
	var kinds := {}
	var turned := {}
	var front := {}
	var stuck := 0.0
	var who := []
	var touch := {}
	var buses := 0
	for n in 9000:
		await physics_frame
		var traffic: Array = (flow.cars+flow.riders).filter(func(a) -> bool: return a.visible)
		for b in flow.buses.live:
			if b.a.visible: traffic.append(b.a)
		for a in traffic:
			# 只算等着过这个路口的，出去以后排的是下一个路口的队
			var here: Dictionary = cross.entry(a.edge,a.along)
			if a.waited>stuck and (a.turn.get("j")==j or here.get("j")==j):
				stuck = a.waited
				who = [a.kind,(Vector2(a.position.x,a.position.z)-j.center).round(),"道",a.lane,"往",a.plan.get("kind",-1),"路口里" if not a.turn.is_empty() else "",n]
				if a.kind!="bus" and not a.plan.is_empty():
					var e: Dictionary = cross.entry(a.edge,a.along)
					if not e.is_empty(): who.append_array(["离线",snappedf(e.along-a.along-a.half,0.1),"灯",cross.light(j,e.arm.group,a.plan.kind==0)[0],"臂",e.arm.axis.snapped(Vector2.ONE*0.1)])
			var inside: bool = not a.turn.is_empty()
			if inside and not turned.get(a,false) and a.turn.j==j: kinds[a.kind+str(a.turn.kind)] = kinds.get(a.kind+str(a.turn.kind),0)+1
			turned[a] = inside
			var q: Dictionary = cross.entry(a.edge,a.along)
			var over: bool = not inside and not q.is_empty() and a.along+a.half>q.along+0.05
			if over and not front.get(a,true) and q.j==j:
				if a.kind=="bus": buses += 1
				var plan: int = a.plan.get("kind",Junctions.AHEAD)
				if plan!=Junctions.RIGHT and cross.light(j,q.arm.group,plan==Junctions.LEFT)[0]==2: red[[a.kind,n]] = q.road.through
			front[a] = over
		if n%15: continue
		for i in traffic.size():
			for k in i:
				var a = traffic[i]
				var b = traffic[k]
				if absf(a.position.y-b.position.y)>2 or a.position.distance_to(b.position)>a.half+b.half+0.5: continue
				if Geometry2D.intersect_polygons(corners_of(a),corners_of(b)).is_empty(): continue
				var key := [a.get_instance_id(),b.get_instance_id()]
				touch[key] = touch.get(key,0)+1
				if touch[key]>4 and at_j(a,j): hits.get_or_add(key,[a.kind,b.kind,a.turn.is_empty(),b.turn.is_empty(),n,(Vector2(a.position.x,a.position.z)-j.center).round()])
		for p in flow.people:
			if not p.visible: continue
			var guide = p.lead if p.lead else p
			if guide.over:
				if guide.trek_j==j: walked[p] = true
				continue
			var at := Vector2(p.position.x,p.position.z)
			if at.distance_to(j.center)>60: continue
			for i: int in near_roads(flow,at):
				var c := Geometry2D.get_closest_point_to_segment(at,flow._start(2*i),flow._start(2*i+1))
				if c.distance_to(at)<flow.net.widths[i]/2-0.5: jay[p.get_index()] = [n,(at-j.center).round(),p.edge,p.trek.size(),i]
	print(title," 全程擦碰 ",touch.size()," 过路口 ",kinds," 直着过线的公交 ",buses)
	var total := 0
	for k in kinds: total += kinds[k]
	check(total>25,"两分半里一直有车通过 %d" % total)
	check(red.is_empty(),"没有车闯红灯 %s" % red)
	check(hits.size()<=2,"车不压着车超过一秒 %d %s" % [hits.size(),hits.values().slice(0,8)])
	check(stuck<170,"没有堵死，最久等了 %d 秒 %s" % [stuck,who])
	check(walked.size()>=3,"有人走斑马线过街 %d" % walked.size())
	check(jay.is_empty(),"行人只走斑马线 %d %s" % [jay.size(),jay.values().slice(0,6)])
	unload_current_scene()
	await create_timer(0.3).timeout
	quit(int(failed))

func at_j(a, j) -> bool: return Vector2(a.position.x,a.position.z).distance_to(j.center)<60
