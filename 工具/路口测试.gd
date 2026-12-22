extends "res://工具/街上测试.gd"
## 新华广场路口：先查斑马线、停止线、灯的数量和位置，再连跑几分钟车流，
## 数闯红灯、车压车、堵死、行人不走斑马线。用 --headless 运行。
const Junctions := preload("res://脚本/路口.gd")

func corners_of(a) -> PackedVector2Array:
	var p := Vector2(a.position.x,a.position.z)
	var f := Vector2(-a.basis.z.x,-a.basis.z.z).normalized()
	var r := -f.orthogonal()
	var h: float = a.half-0.1
	var w: float = a.wide-0.08
	return PackedVector2Array([p+f*h+r*w,p+f*h-r*w,p-f*h-r*w,p-f*h+r*w])

func run() -> void:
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
	travel.player.global_position = Vector3(-4,1,3)
	flow._physics_process(0.01)
	var j = null
	for q in flow.streets.crossings:
		if j==null or q.center.distance_to(flow.streets.base)<j.center.distance_to(flow.streets.base): j = q
	check(j.arms.size()==4 and j.nodes.size()==4,"十字路口四臂")
	var cars_up := 0
	var walk := 0
	for h in flow.streets.heads:
		if h.j!=j: continue
		if h.walk: walk += 1
		elif not h.left: cars_up += 1
	check(cars_up==4 and walk==8,"每臂一根机动车灯、斑马线两头各一盏行人灯 %d %d" % [cars_up,walk])
	for a in j.arms:
		check(a.painted and a.stop>a.start+Junctions.CROSS_TO+0.8,"停止线在斑马线外侧")
		for b in j.arms:
			if a==b: continue
			# 斑马线整条都在别的路外面。
			for side in [a.lo,a.hi]:
				var p: Vector2 = a.axis*(a.start+1)+a.right*side
				var s: float = p.dot(b.right)
				check(p.dot(b.axis)<=0 or s<b.lo or s>b.hi,"斑马线不伸进横向车道")
	for group in 2:
		cross.set_green(j,group)
		for a in j.arms: check((cross.walk_light(j,a)[0]==0)==(a.group!=group),"行人灯和车灯相反")
	travel.player.global_position = Vector3(-4,40,3)
	var step := 1.0/20
	var red := 0
	var hits := {}
	var jay := {}
	var moved := 0
	var kinds := {}
	var walked := {}
	var stuck := 0.0
	var turned := {}
	var front := {}
	var cost := 0
	for n in 4800:
		var start := Time.get_ticks_usec()
		flow._physics_process(step)
		cost += Time.get_ticks_usec()-start
		var traffic: Array = (flow.cars+flow.riders).filter(func(a) -> bool: return a.visible)
		for a in traffic:
			stuck = maxf(stuck,a.waited)
			var inside: bool = not a.turn.is_empty()
			if inside and not turned.get(a,false):
				moved += 1
				kinds[a.kind+str(a.turn.kind)] = kinds.get(a.kind+str(a.turn.kind),0)+1
			turned[a] = inside
			var q: Dictionary = cross.entries.get(a.edge,{})
			var over: bool = not inside and not q.is_empty() and a.along+a.half>q.along+0.05
			if over and not front.get(a,true) and a.plan.kind!=Junctions.RIGHT:
				if cross.light(q.j,q.arm.group,a.plan.kind==Junctions.LEFT)[0]==2: red += 1
			front[a] = over
		if n%10==0:
			for i in traffic.size():
				for k in i:
					var a = traffic[i]
					var b = traffic[k]
					if absf(a.position.y-b.position.y)>2 or a.position.distance_to(b.position)>a.half+b.half+0.5: continue
					if Geometry2D.intersect_polygons(corners_of(a),corners_of(b)).is_empty(): continue
					var key := [a.get_index(),b.get_index()]
					if not hits.has(key): hits[key] = [a.kind,b.kind,a.turn.is_empty(),b.turn.is_empty(),n,a.edge==b.edge]
			for p in flow.people:
				if not p.visible: continue
				var guide = p.lead if p.lead else p  # 结伴的跟着同伴过街
				if guide.over:
					walked[p] = true
					continue
				var at := Vector2(p.position.x,p.position.z)
				for i: int in near_roads(flow,at):
					var c := Geometry2D.get_closest_point_to_segment(at,flow._start(2*i),flow._start(2*i+1))
					if c.distance_to(at)<flow.net.widths[i]/2-0.5: jay[p.get_index()] = [n,at.snapped(Vector2.ONE*0.1),p.edge,p.trek.size(),i,flow.net.widths[p.edge>>1]]
	print("过路口 ",moved," ",kinds," 平均每步 ",cost/4800," us")
	check(moved>90,"四分钟里路口一直有车通过")
	check(red==0,"没有车闯红灯 %d" % red)
	check(hits.size()<=2,"车不压车 %d %s" % [hits.size(),hits.values().slice(0,8)])
	check(stuck<130,"没有堵死，最久等了 %d 秒" % stuck)
	check(walked.size()>=6,"有人走斑马线过街 %d" % walked.size())
	check(jay.is_empty(),"行人只走斑马线 %d %s" % [jay.size(),jay.values().slice(0,6)])
	unload_current_scene()
	await create_timer(0.3).timeout
	quit(int(failed))

func near_roads(flow, p: Vector2) -> Array:
	var r := []
	for i in flow.net.tiles.get(Vector2i((p/500).floor()),[]):
		if flow.net.widths[i]>=5.5 and flow.levels[i].x<0.3 and flow._start(2*i).distance_to(p)<70: r.append(i)
	return r
