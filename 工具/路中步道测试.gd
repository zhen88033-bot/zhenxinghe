extends "res://工具/街上测试.gd"
## 全城的路口挨个过一遍：转角的步道不许铺到别的行车路面上。用 --headless 运行。
const Junctions := preload("res://脚本/路口.gd")

func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var flow = current_scene.get_node("界面").travel.get_node("街上")
	var cross = flow.cross
	var seen := {}
	for id in flow.net.points.size():
		var j = cross.at_node(id)
		if j: seen[j] = true
	var bad := []
	var straight := 0
	var open := 0
	for j in seen:
		for k in j.corners.size():
			var q = j.corners[k]
			var a = j.arms[k]
			var b = j.arms[(k+1)%j.arms.size()]
			var hit := 0
			open += int(q.open)
			var road := -1
			for i in 13:
				if q.holes[i]: continue
				var p: Vector2 = q.inner[i].lerp(q.outer[i],0.5)
				var e := on_road(flow,j,p)
				if e>=0:
					hit += 1
					road = e
			if hit<1: continue
			var flat: bool = a.axis.dot(b.axis)<-0.85
			straight += int(flat)
			bad.append([hit,flat,(j.center-flow.streets.base).snapped(Vector2.ONE),j.arms.size(),road,flow.net.widths[road],flow.kinds[road],a.painted,b.painted])
	var wide := 0
	var clash := 0
	for j in seen: wide += int(j.wide)
	var owner := {}
	for j in seen:
		for a in j.arms:
			for r in a.roads:
				if not r.coming_in: continue
				var e: int = cross._locate(j,a,r,a.stop)[0]^1
				if owner.has(e):
					clash += 1
					print("抢 ",(j.center-flow.streets.base).round(),(owner[e].center-flow.streets.base).round(),r.through," 长 ",flow._lengths[e>>1])
				owner[e] = j
	print("并进对面那幅的路口 ",wide," 两个路口抢同一条边的停止线 ",clash)
	print("路口 ",seen.size()," 压路的转角 ",bad.size()," 其中直边 ",straight," 没有步道的边 ",open)
	bad.sort_custom(func(x,y) -> bool: return x[2].length()<y[2].length())
	for q in bad: print(q)
	check(bad.is_empty(),"步道铺到车道上")
	unload_current_scene()
	await create_timer(0.3).timeout
	quit(int(failed))

func on_road(flow, j, p: Vector2) -> int:
	var t := Vector2i((p/500).floor())
	for x in range(-1,2):
		for z in range(-1,2):
			for i: int in flow.net.tiles.get(t+Vector2i(x,z),[]):
				if flow.net.widths[i]<5.5 or absf(flow.levels[i].x-j.y)>0.5: continue
				if j.stubs.has(2*i) or j.stubs.has(2*i+1): continue
				var c := Geometry2D.get_closest_point_to_segment(p,flow._start(2*i),flow._start(2*i+1))
				if c.distance_to(p)<flow.net.widths[i]/2-0.5: return i
	return -1
