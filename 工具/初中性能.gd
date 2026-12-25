extends SceneTree
## 星河中学几处的帧时间，和走近一所新初中时最长卡多久。一次只跑一份，不然数不准。
## 用法（APPDATA 指向 .godot/test/ 下的空目录，DREAM_TEST=1）：
## Godot --windowed --resolution 1280x720 --disable-vsync --audio-driver Dummy --script res://工具/初中性能.gd -- 标签 [走近]。带「走近」只量走近新学校（再加「不搭」是同一段路不搭学校的对照），不带只量星河中学
const SPOTS := [["前院",Vector3(24,1.7,-20),Vector3(-12,6,-58),10.0],["教室",Vector3(18.2,3.1,-73.6),Vector3(12,2.7,-68),10.0],
	["操场",Vector3(-12,1.7,-140),Vector3(20,1,-240),16.0],["夜前院",Vector3(24,1.7,-20),Vector3(-12,6,-58),20.0]]

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	var tag: String = args[0] if args else "现在"
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var travel: Travel = current_scene.get_node("远行")
	var p := travel.player
	travel.day_night.running = false
	travel.arrange(true)
	travel.day_night.date = travel.day_night.day_of(2026,9,8)
	p.set_physics_process(false)
	var school: Node3D = travel.city.find_child("十九中",true,false)
	if school==null: school = travel.city.find_child("星河中学",true,false)
	var cam := Camera3D.new()
	cam.fov = 70
	root.add_child(cam)
	var view := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view,true)
	for q in SPOTS if not "走近" in args else []:
		travel.day_night.hour = q[3]
		p.global_position = school.to_global(q[1])-Vector3.UP*1.6
		cam.look_at_from_position(school.to_global(q[1]),school.to_global(q[2]))
		cam.make_current()
		for i in 150: await process_frame
		var all := []
		var gpu := []
		for i in 150:
			var t := Time.get_ticks_usec()
			await process_frame
			all.append((Time.get_ticks_usec()-t)/1000.0)
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(view))
		all.sort()
		gpu.sort()
		print("%s %s 每帧中位 %.1f ms，九成 %.1f ms，显卡 %.1f ms" % [tag,q[0],all[75],all[135],gpu[75]])
	if "走近" in args:
		if "不搭" in args: travel.city.juniors.city = null   # 对照：同一段路，学校不搭
		travel.day_night.hour = 10.0
		for n in 2:   # 远处先停稳，再放到 700 米外，分出是城区加载还是学校接进来
			var q: Dictionary = travel.city.juniors.list[n*3]
			# 走远了城区会换原点，所以每帧现算
			var out: Vector3 = q.at*Vector3(0,2,1100)
			var near: Vector3 = q.at*Vector3(0,2,700)
			for i in 260:
				p.global_position = travel.city.to_global(out)
				cam.look_at_from_position(p.global_position,travel.city.to_global(near))
				cam.make_current()
				await process_frame
			var worst := 0.0
			for i in 400:
				p.global_position = travel.city.to_global(out.lerp(near,minf(1,i/200.0)))
				cam.global_position = p.global_position
				var had: bool = q.node!=null and q.job<0 and q.node.ready_now
				var t := Time.get_ticks_usec()
				await process_frame
				var ms := (Time.get_ticks_usec()-t)/1000.0
				if q.node and q.job<0 and not had: print("%s %s 接进来的一帧 %.0f ms" % [tag,q.name,ms])
				worst = maxf(worst,ms)
			print("%s 走近 %s 最长一帧 %.0f ms" % [tag,q.name,worst])
	unload_current_scene()
	for i in 30: await process_frame
	quit()
