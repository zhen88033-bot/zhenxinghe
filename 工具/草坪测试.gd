extends SceneTree
## 城里的立体草坪：草坪上要有草，楼里、马路上、清出来盖别的东西的地上不能有；铺一块要多久。要开窗口（无头读不到批量的位置）：
##   godot --path . --windowed --resolution 640x360 --audio-driver Dummy --script res://工具/草坪测试.gd
var failed := false

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	seed(120)
	run.call_deferred()

func check(ok: bool, title: String) -> void:
	if ok: return
	push_error(title)
	failed = true

func finish(turf: Node) -> int:
	var worst := 0
	for step in 300:
		if turf._jobs.is_empty() and turf.pending.is_empty(): return worst
		await process_frame
		var start := Time.get_ticks_usec()
		turf._process(0)
		worst = maxi(worst,Time.get_ticks_usec()-start)
		check(turf._jobs.size()<=turf.MAX_JOBS,"采样任务越界")
	check(false,"草坪采样超时")
	return worst

# 在正负坐标、片的接缝和格子边缘，对照原始碰撞数据检查有没有少收或重复收楼。
func check_boxes(city: City) -> void:
	for mid: Vector2 in [Vector2.ZERO, Vector2(60,-60), Vector2(city.chunk,-city.chunk), Vector2(-city.chunk,city.chunk)]:
		var expected := {}
		var tile := Vector2i((mid/city.chunk).floor())
		for x in range(tile.x-1,tile.x+2):
			for z in range(tile.y-1,tile.y+2):
				var b: PackedFloat32Array = city.boxes.get(Vector2i(x,z),PackedFloat32Array())
				for i in range(0,b.size(),7):
					if absf(b[i]-mid.x)<=90 and absf(b[i+1]-mid.y)<=90: expected[Vector3i(x,z,i)] = true
		for entry in city.nearby_boxes(mid,90):
			var b: PackedFloat32Array = city.boxes[entry[0]]
			var i: int = entry[1]
			if absf(b[i]-mid.x)>90 or absf(b[i+1]-mid.y)>90: continue
			check(expected.erase(Vector3i(entry[0].x,entry[0].y,i)),"楼索引重复 "+str(mid))
		check(expected.is_empty(),"楼索引遗漏 "+str(mid))

func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var t: Travel = current_scene.get_node("远行")
	t.day_night.running = false
	var turf = t.city.get_node("草坪")
	check(turf.live.is_empty(),"村里不该铺城里的草坪")
	# 等村里的室内反射拍完再挪走村庄。
	if DisplayServer.get_name()!="headless":
		for i in 80: await RenderingServer.frame_post_draw
	t.arrange(true)
	t.player.set_physics_process(false)
	turf.set_process(false)
	check_boxes(t.city)
	# 快速穿过格子，上一处的采样没收完就离开。
	for x in [0, 1251, -1251, 0]:
		t.player.global_position = t.city.to_global(Vector3(x,1,-87))
		turf._process(0)
		for k in turf.live: check(turf._ring(k)<=turf.RADIUS,"残留旧地块")
	turf.clear()
	check(turf._jobs.is_empty() and turf.live.is_empty() and turf.pending.is_empty(),"清地时回收采样任务")
	var spots := {"广场": Vector2(-71,170)}
	for p: Dictionary in t.city.places:
		if spots.size() >= 7: break
		if p.k in ["板楼","高层","小学","公园","医院","商场"] and not spots.has(p.k): spots[p.k] = Vector2(p.x,p.z)+Vector2(18,-26)
	var total := 0
	for title: String in spots:
		var q: Vector2 = spots[title]
		t.player.global_position = t.city.to_global(Vector3(q.x,1,q.y))
		for i in 4: await physics_frame
		t.player.global_position = t.city.to_global(Vector3(q.x,1,q.y))
		turf._process(0)
		var worst := await finish(turf)
		check(turf.live.size() == 49,"块数 "+title)
		var count := 0
		var bad := [0,0,0]
		for tile in turf.live.values():
			if not tile: continue
			var mm: MultiMesh = tile.multimesh
			count += mm.instance_count
			for i in range(0,mm.instance_count,7):
				var o: Vector3 = tile.position+mm.get_instance_transform(i).origin
				if t.city.outside(Vector3(o.x,1,o.z)).distance_to(Vector3(o.x,1,o.z)) > 0.55: bad[0] += 1
				if turf.lawn(Vector2(o.x,o.z)).is_empty(): bad[1] += 1
				if t.city.cleared.any(func(s): return City.in_site(s,o)): bad[2] += 1
		var initial: Vector2i = turf.center
		var saved := {}
		for key in turf.live:
			if turf.live[key]: saved[key] = turf.live[key].multimesh
		for k in [initial+Vector2i(8,0),initial]:
			t.player.global_position = t.city.to_global(Vector3(k.x*turf.SIZE+1,1,k.y*turf.SIZE+1))
			turf._process(0)
			await finish(turf)
		for key in saved: check(turf.live[key] and turf.live[key].multimesh==saved[key],"折返复用草坪 "+title)
		check(turf._recent.size()<=98 and turf._inputs.size()<=49,"缓存越界")
		total += count
		check(worst < 8000,"铺草卡顿 "+title)
		print(title," ",q," 丛数 ",count," 楼里 ",bad[0]," 不是草坪 ",bad[1]," 清出来的地 ",bad[2]," 最慢一帧 ",worst/1000.0," ms")
		check(bad == [0,0,0],"长错地方 "+title)
	check(total > 0,"一丛草也没有")
	t.set_physics_process(false)  # 人还站在城里，不停掉会马上又切回城里
	t.arrange(false)
	turf.set_process(true)
	for i in 3: await process_frame
	check(turf.live.is_empty() and turf._jobs.is_empty(),"回村以后草坪要收掉")
	print("通过" if not failed else "没通过")
	quit(int(failed))
