extends SceneTree
## 玩久了会不会越来越卡：读隔离目录里的存档接着玩，隔几秒打一行帧时间、节点数、内存。
## 用法（APPDATA 指向 .godot/test/ 下放了存档副本的目录，DREAM_TEST=1）：
## Godot --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/久玩性能.gd -- [秒数] [站着|走路|城里] [拆开]
## 「走路」按住 W 往前走，每段换个方向；「城里」先挪到星华广场再走。没有存档就从新开的自由探索测起。「拆开」最后把脚本一个个停掉，看各花多少。
const Saves := preload("res://脚本/存档.gd")
const EVERY := 5.0
var args := OS.get_cmdline_user_args()

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)

func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		print("请把 APPDATA 指向 .godot/test 下的目录再跑，免得碰到真存档")
		quit(2)
		return
	seed(120)
	var seconds := float(args[0]) if args else 50.0
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui = current_scene.get_node("界面")
	var travel := current_scene.get_node("远行") as Travel
	var player := travel.player
	if Saves.has_save(): print(Saves.restore(current_scene,current_scene.get_node("枕河"),travel))
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if "城里" in args:
		travel.arrange(true)
		player.global_position = travel.city.to_global(Vector3(94,1.2,-87))
	var life: Dictionary = player.life.data
	print("人生 %s 时间 %.2f 位置 %v 城里 %s 能走 %s 骑着 %s 抱着 %s" % [life.has("story"),travel.day_night.hour,travel.where(),travel.in_city,not player.locked,player.riding,player.held])
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	var walking := "站着" not in args
	if walking: key(KEY_W,true)
	var begin := Time.get_ticks_msec()
	var before := census()
	var turn := 0
	while Time.get_ticks_msec()-begin<seconds*1000:
		var times := PackedFloat64Array()
		var sum := [0.0,0.0,0.0,0.0]
		var steps := Engine.get_physics_frames()
		var from := Time.get_ticks_usec()
		var last := from
		while last-from<EVERY*1000000:
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			times.append((now-last)*.001)
			last = now
			var view := root.get_viewport_rid()
			sum[0] += Performance.get_monitor(Performance.TIME_PROCESS)*1000
			sum[1] += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000
			sum[2] += RenderingServer.viewport_get_measured_render_time_cpu(view)+RenderingServer.get_frame_setup_time_cpu()
			sum[3] += RenderingServer.viewport_get_measured_render_time_gpu(view)
		var n := times.size()
		times.sort()
		print("%3d 秒 %3.0f 帧 中位 %.1f P95 %.1f 最长 %.0f | 脚本 %.1f 物理 %.1f×%.1f 渲染CPU %.1f GPU %.1f | 节点 %d 孤儿 %d 对象 %d 资源 %d | 内存 %d 显存 %d MB | 绘制 %d | %v" % [
			(Time.get_ticks_msec()-begin)/1000,n/EVERY,times[n/2],times[int(n*.95)],times[-1],sum[0]/n,sum[1]/n,float(Engine.get_physics_frames()-steps)/n,sum[2]/n,sum[3]/n,
			Performance.get_monitor(Performance.OBJECT_NODE_COUNT),Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
			Performance.get_monitor(Performance.OBJECT_COUNT),Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
			OS.get_static_memory_usage()/1048576,Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),travel.where()])
		turn += 1
		if walking and turn%2==0: player.look_to(player.cam.global_rotation.y+1.9,0)
	if walking: key(KEY_W,false)
	if "拆开" in args: await split()
	var after := census()
	var grown := []
	for k in after: if after[k]!=before.get(k,0): grown.append([after[k]-before.get(k,0),k])
	grown.sort_custom(func(a,b): return absi(a[0])>absi(b[0]))
	print("节点变化最多的：")
	for q in grown.slice(0,15): print("  %+d  %s" % q)
	quit()

# 逐个停掉有 _process、_physics_process 的脚本，看一帧省下几毫秒
func split() -> void:
	var kinds := {}
	for n in root.find_children("*","",true,false):
		if n.get_script() and (n.is_processing() or n.is_physics_processing()):
			kinds.get_or_add(n.get_script().resource_path.get_file(),[]).append(n)
	print("原样 ",await cost())
	for k in kinds:
		var was := []
		for n in kinds[k]:
			if not is_instance_valid(n): continue
			was.append([n,n.is_processing(),n.is_physics_processing()])
			n.set_process(false)
			n.set_physics_process(false)
		var c: String = await cost()
		print("停掉 %s ×%d  %s" % [k,was.size(),c])
		for q in was:
			if not is_instance_valid(q[0]): continue
			q[0].set_process(q[1])
			q[0].set_physics_process(q[2])
	print("原样 ",await cost())

func cost() -> String:
	for i in 4: await process_frame
	var steps := Engine.get_physics_frames()
	var from := Time.get_ticks_usec()
	for i in 20: await process_frame
	return "%.1f ms/帧 每帧 %.1f 步" % [(Time.get_ticks_usec()-from)/20000.0,(Engine.get_physics_frames()-steps)/20.0]

# 按最上面三层节点归堆数个数
func census() -> Dictionary:
	var r := {}
	var stack := [[root,"",0]]
	while stack:
		var q: Array = stack.pop_back()
		r[q[1]] = r.get(q[1],0)+1
		for c in q[0].get_children(): stack.append([c,q[1]+"/"+str(c.name) if q[2]<5 else q[1],q[2]+1])
	return r
