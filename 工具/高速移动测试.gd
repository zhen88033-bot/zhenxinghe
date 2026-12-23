extends SceneTree
## DREAM_TEST=1，--windowed --fixed-fps 60 --disable-render-loop。
## 固定高速轨迹，排除驾驶输入与碰撞偏航。无头模式读不到真实的树和楼。
func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	seed(120)
	run.call_deferred()

func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	await physics_frame
	var travel := current_scene.get_node("远行") as Travel
	travel.arrange(true)
	var city := travel.city
	var player := travel.player
	player.set_physics_process(false)
	player.riding = city.get_node("广场跑车")
	player.riding.speed = 60
	player.riding.set_physics_process(false)
	travel.set_physics_process(false)
	var frames := PackedFloat64Array()
	var updates := PackedFloat64Array()
	var resets := 0
	for i in range(-60,3000):
		player.global_position = city.to_global(Vector3(maxi(i,0),1.5,-87))
		player.riding.global_position = player.global_position
		var start := Time.get_ticks_usec()
		city.follow(player.global_position)
		var update := (Time.get_ticks_usec()-start)*0.001
		await physics_frame
		if i<0: continue
		var frame := (Time.get_ticks_usec()-start)*0.001
		if city._details.live.is_empty(): resets += 1
		if frame>33 or update>10: print(i,"m frame=",frame," follow=",update," cells=",city._details.cells.size())
		frames.append(frame)
		updates.append(update)
	report("frame",frames)
	report("follow",updates)
	player.riding = null
	print("沿途近景清空次数 ",resets)
	unload_current_scene()
	await process_frame
	quit(int(resets>0))

func report(label: String, times: PackedFloat64Array) -> void:
	times.sort()
	var total := 0.0
	var slow := 0
	for t in times:
		total += t
		if t>33.33: slow+=1
	print(label," avg=%.2f P95=%.2f P99=%.2f max=%.2f >33ms=%d" % [total/times.size(),times[ceili(times.size()*0.95)-1],times[ceili(times.size()*0.99)-1],times[-1],slow])
