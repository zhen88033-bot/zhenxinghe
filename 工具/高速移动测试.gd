extends SceneTree
## DREAM_TEST=1，--windowed --fixed-fps 60 --disable-render-loop。
## 固定高速轨迹，排除驾驶输入与碰撞偏航。无头模式读不到真实的树和楼。
## 实际渲染复测：去掉 --disable-render-loop，加 --resolution 1280x720 --disable-vsync，末尾加 -- 晚高峰。
var failed := false

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	seed(120)
	run.call_deferred()

func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var travel := current_scene.get_node("远行") as Travel
	travel.get_node("街上").rng.seed = 728
	var rush := "晚高峰" in OS.get_cmdline_user_args()
	if rush:
		current_scene.get_node("界面").hide()
		Engine.max_fps = 0
		var day := travel.day_night
		day.running = false
		day.date = DayNight.day_of(2026,7,15)
		day.preview = 2
		day.hour = 17.5
		day.set_moon(135)
	# 让初始房间的反射探针完成，再把村庄从场景树摘掉。
	var render := RenderingServer.is_render_loop_enabled()
	if not render: RenderingServer.set_render_loop_enabled(true)
	for i in 100: await physics_frame
	if not render: RenderingServer.set_render_loop_enabled(false)
	print("窗口 ",root.size," 渲染 ",RenderingServer.is_render_loop_enabled()," 比例 ",root.scaling_3d_scale," 物理 ",Engine.physics_ticks_per_second)
	travel.arrange(true)
	var city := travel.city
	var player := travel.player
	player.set_physics_process(false)
	if rush:
		player.global_position = city.to_global(Vector3(94,0.28,-87))
		player.look_to(-PI/2,-.075)
		for i in 170: await physics_frame
		var walk := PackedFloat64Array()
		for i in 240:
			var start := Time.get_ticks_usec()
			player.global_position = city.to_global(Vector3(94+i*.07,0.28,-87))
			await physics_frame
			walk.append((Time.get_ticks_usec()-start)*.001)
		report("沿街",walk)
		player.global_position = city.to_global(Vector3(-71,1,170))
		player.look_to(PI*.5,-.32)
		for i in 110: await physics_frame
	player.riding = city.get_node("广场跑车")
	player.riding.speed = 60
	player.riding.set_physics_process(false)
	if rush: player.look_to(-PI/2,-.06)
	else: travel.set_physics_process(false)
	var frames := PackedFloat64Array()
	var updates := PackedFloat64Array()
	var turf := city.get_node_or_null("草坪")
	var ready_frames := 0
	var coverage := 0
	var resets := 0
	for i in range(-130 if rush else -60,3000):
		var start := Time.get_ticks_usec()
		player.global_position = city.to_global(Vector3(maxi(i,0),1.5,-87))
		player.riding.global_position = player.global_position
		var update := 0.0
		if not rush:  # 实景模式让远行正常驱动全城，不能重复更新。
			var from := Time.get_ticks_usec()
			city.follow(player.global_position)
			update = (Time.get_ticks_usec()-from)*0.001
		await physics_frame
		if i<0: continue
		var frame := (Time.get_ticks_usec()-start)*0.001
		if turf:
			coverage += turf.live.size()
			if turf.live.has(turf.center): ready_frames += 1
		if city._details.live.is_empty(): resets += 1
		if frame>50 or update>10:
			print(i,"m frame=",frame,"" if rush else " follow=%.3f"%update," cells=",city._details.cells.size())
		frames.append(frame)
		updates.append(update)
	report("frame",frames)
	if not rush: report("follow",updates)
	if turf: print("脚下草坪已就绪 ",ready_frames,"/",frames.size()," 帧，平均已铺 ",float(coverage)/frames.size()," 格")
	travel.set_physics_process(false)
	check_tiles(city)
	player.riding = null
	print("沿途近景清空次数 ",resets)
	unload_current_scene()
	await process_frame
	quit(int(resets>0 or failed))

# 连续跨格、折返、跳到另一片，再检查各块实际显示的网格。不能有旧队列覆盖新位置。
func check_tiles(city: City) -> void:
	var details := city._details
	var count := 0
	var edits := 0
	var letters := 0
	for x: int in [3000,3060,3000,0,60,0,3000]:
		var p := Vector3(x,1.5,-87)
		details.update(city,p)
		if x!=0 and x!=3000: continue
		for i in 60:
			if details._cutting.is_empty(): break
			details.update(city,p)
		if x==0 and letters==0: letters = check_letters(city)
		for mi: MultiMeshInstance3D in details._nearby:
			if not mi.multimesh.has_meta("分块"): continue
			var parts = mi.multimesh.get_meta("分块")
			var house := mi.get_parent().name=="楼"
			var near: Mesh = details._mass() if house else details.Lod.load_mesh("res://资源/网格/枝叶远.res")
			for i in parts.tiles.size():
				count += 1
				var box: AABB = parts._boxes[i]
				var expected: Mesh = details._bodies[mi]
				if box.grow(details.PLAIN if house else 260.0).has_point(p): expected = near
				elif house and box.grow(details.MASS).has_point(p): expected = details._mass_far()
				var mm: MultiMesh = parts.tiles[i].multimesh
				if parts._shown[i]!=expected or RenderingServer.multimesh_get_mesh(mm.get_rid())!=expected.get_rid(): failed = true
				# 已经移开的树和楼不能换一档就又长出来；每个小块最多只有原有的两档树、三档楼。
				if parts._variants[i].size()>(3 if house else 2): failed = true
				if not parts._moves.has(i): continue
				for other: MultiMesh in parts._variants[i].values():
					if other.custom_aabb!=mm.custom_aabb: failed = true
					for slot: int in parts._moves[i]:
						edits += 1
						if not other.get_instance_transform(slot).is_equal_approx(parts._moves[i][slot]): failed = true
		if not details._cutting.is_empty(): failed = true
	if DisplayServer.get_name()!="headless" and (count==0 or edits==0): failed = true
	if DisplayServer.get_name()!="headless" and letters==0: failed = true
	print("靠近后补齐店名并核对昼夜亮度 ",letters," 家")
	print("跨格和折返核对 ",count," 块、",edits," 处实例变更，", "失败" if failed else "通过")

func check_letters(city: City) -> int:
	var details := city._details
	for cell in details.live.values():
		if not cell or not cell.has_meta("待写店名"): continue
		var pending: Array = cell.get_meta("待写店名")
		var target: Vector3 = pending.back().at
		var labels: Array = cell.get_meta("lettering")
		var start := labels.size()
		var hour := details.interiors.hour
		details.interiors.hour = 2
		details._letters(target)
		var added := labels.slice(start)
		if added.is_empty() or added.any(func(q): return q[0].is_empty() or not q[3]): failed = true
		if pending.any(func(q): return target.distance_to(q.at)<=62): failed = true
		details.interiors.hour = 12
		details._shade(cell)
		if added.any(func(q): return q[3]): failed = true
		details.interiors.hour = hour
		details._shade(cell)
		return added.size()
	return 0

func report(label: String, times: PackedFloat64Array) -> void:
	times.sort()
	var total := 0.0
	var slow := 0
	for t in times:
		total += t
		if t>33.33: slow+=1
	print(label," avg=%.2f P95=%.2f P99=%.2f max=%.2f >33ms=%d" % [total/times.size(),times[ceili(times.size()*0.95)-1],times[ceili(times.size()*0.99)-1],times[-1],slow])
