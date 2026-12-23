extends "res://工具/住宅测试.gd"
## 居民楼内景搭起来要多久、陈设分帧时最慢的一帧多久：DREAM_TEST=1 godot --headless --path . --script res://工具/楼内耗时.gd
func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await frames(20)
	ui = current_scene.get_node("界面")
	world = ui.travel
	await world.go(true, world.city.get_node("进城的地方"))
	for kind in ["板楼", "高层"]:
		var st := {}
		for i in 600:
			st = born(i)
			if st.home.kind == kind and st.home.bays >= 3 and st.home.floor in [2, 3, 4, 5] and st.wealth == 1: break
		var all := []
		var core := []
		var peak := []
		for n in 5:
			var r = Home.new()
			var t := Time.get_ticks_usec()
			r.build(Home.describe(st, world.city), world.city)
			all.append((Time.get_ticks_usec() - t) / 1000.0)
			t = Time.get_ticks_usec()
			var b = Home.Block.new()
			b.every = true
			b.measure(r.plan, [r.block.width / 2, (r.block.deep + .4) / 2, r.block.tall], r._opened.data)
			b._stair_x = -b.h + .1
			b._core()
			core.append((Time.get_ticks_usec() - t) / 1000.0)
			b.gate.free()
			b.free()
			world.city.add_child(r)
			r.decor.set_process(false)
			var worst := 0.0
			var frames_used := 0
			while not r.decor.finished:
				t = Time.get_ticks_usec()
				r.decor._process(0.0)
				frames_used += 1
				worst = maxf(worst, (Time.get_ticks_usec() - t) / 1000.0)
			peak.append([snappedf(worst, .1), frames_used])
			r.close()
			r.free()
			await process_frame
		all.sort()
		core.sort()
		print("耗时 ", kind, " 整户 ", all[2], " 毫秒，楼道 ", core[2], " 毫秒，陈设 [最慢一帧毫秒, 共几帧] ", peak)
	quit()
