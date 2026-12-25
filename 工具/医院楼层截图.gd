extends SceneTree
## 医院楼上各层的实拍：每层拍走廊、护士站和每种屋子一张，顺带量搭建和绘制的开销。要开窗口：
##   godot --path . --windowed --resolution 960x540 --audio-driver Dummy --script res://工具/医院楼层截图.gd -- 鸿雁医院 住院 5,6 [只拍哪几种，逗号隔开] [几点]
## 附属医院写「附属医院 附属 2,3」。图存到 .godot/医院楼层/。要先把 APPDATA 指到 .godot/test/ 下的空目录。
const Folk := preload("res://脚本/户籍.gd")
const OUT := "res://.godot/医院楼层/"
var world: Travel
var p: Player
var cam := Camera3D.new()

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	run.call_deferred()

func snap(title: String,at: Vector3,to: Vector3) -> void:
	cam.look_at_from_position(at,to)
	cam.current = true
	for i in 14: await process_frame
	var gpu := 0.0
	for i in 8:
		await RenderingServer.frame_post_draw
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())/8
	root.get_texture().get_image().save_jpg(OUT+title+".jpg",.9)
	print("%s　GPU %.2f ms　绘制 %d　三角 %d 万" % [title,gpu,Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)/10000])

func run() -> void:
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	change_scene_to_file("res://场景/主场景.tscn")
	for i in 30: await physics_frame
	var ui = current_scene.get_node("界面")
	world = ui.travel
	p = ui.player
	current_scene.add_child(cam)
	cam.fov = 72
	cam.far = 6000
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var day: DayNight = world.day_night
	day.running = false
	day.preview = 2
	day.date = 20804
	day.hour = float(args[4]) if args.size()>4 else 10.0
	var city: City = world.city
	var o: Node3D
	if args[1]=="附属":
		o = ui.life_story.hospital
		await world.go(true,o.entry)
	else:
		await world.go(true,city.get_node("进城的地方"))
		var place := {}
		for q: Dictionary in city.places: if q.n==args[0] and q.k=="医院": place = q
		p.global_position = city.to_global(Vector3(place.gx,.3,place.gz))
		for i in 30: await physics_frame
		for t in Folk.around(city,Vector2(place.gx,place.gz),130,"wards"):
			var w: Dictionary = city.tenants.ward_info(t)
			if w and w.kind==args[1]:
				p.global_position = city.to_global(city.tenants._ward_step(w)+Vector3.UP*.3)
				var began := Time.get_ticks_msec()
				for i in 40: await physics_frame
				print("打开%s：40 帧 %d ms" % [args[1],Time.get_ticks_msec()-began])
		o = city.tenants.ward
	ui.hide()
	p.set_physics_process(false)
	var tag: String = args[0].left(2)+args[1]
	if "外" in args[2]:
		for i in 30: await physics_frame
		print("门口 %s" % [[p.get_parent().get_path(),o.to_global(Vector3(5,1.7,o.hz+11.5)),o.to_global(Vector3(0,2.4,o.hz)),o.to_global(Vector3(26,9,o.hz+44)),o.to_global(Vector3(0,o.info.size.y*.42,0))]])
		await snap(tag+"_门口",o.to_global(Vector3(5,1.7,o.hz+11.5)),o.to_global(Vector3(0,2.4,o.hz)))
		await snap(tag+"_外观",o.to_global(Vector3(26,9,o.hz+44)),o.to_global(Vector3(0,o.info.size.y*.42,0)))
	for word in args[2].split(","):
		if not word.is_valid_int(): continue
		var n := int(word)
		var core = o.core
		p.global_position = core.to_global(Vector3(2.4,core.levels[n-1]+.03,1.1))
		for i in 3: await physics_frame
		while not o.floors.has(n): await process_frame
		var f = o.floors[n]
		var worst := 0
		var began := Time.get_ticks_msec()
		var last := Time.get_ticks_usec()
		while f._tasks:
			await process_frame
			worst = maxi(worst,Time.get_ticks_usec()-last)
			last = Time.get_ticks_usec()
		print("%d 层：%d 间，摆好 %d ms，最久一帧 %.1f ms" % [n,f.rooms.size(),Time.get_ticks_msec()-began,worst/1000.0])
		for i in 90: await process_frame
		var y := 1.65
		var q: Dictionary = f.q
		var x: float = q.get("core",0.0)
		var only: Array = args[3].split(",") if args.size()>3 and args[3]!="" else []
		if only.is_empty() or "走廊" in only:
			await snap("%s_%d_走廊" % [tag,n],f.to_global(Vector3(x-1.5 if n>2 or args[1]!="附属" else 9,y,q.zc+.2)),f.to_global(Vector3(x+14 if n>2 or args[1]!="附属" else 24,1.35,q.zc-.1)))
			await snap("%s_%d_电梯厅" % [tag,n],core.to_global(Vector3(6.6,core.levels[n-1]+1.6,2.2)),core.to_global(Vector3(2.4,core.levels[n-1]+1.35,0)))
		var seen := {}
		for r in f.rooms:
			if seen.has(r.kind) or only and not r.kind in only: continue
			seen[r.kind] = true
			p.global_position = f.to_global(r.xf*Vector3(r.door,F,-.7))
			for i in 60: await process_frame
			var a := Vector3(r.w/2-.45,1.75,-.35)
			if r.style=="敞": a = Vector3(r.w/2-.6,1.75,.9)
			if r.kind in ["病房","单间"]: a = Vector3(r.w/2-.35,1.75,-.5)
			await snap("%s_%d_%s" % [tag,n,r.kind],f.to_global(r.xf*a),f.to_global(r.xf*Vector3(-r.w*.18,.95,-r.d*.62)))
	quit()
const F := .08
