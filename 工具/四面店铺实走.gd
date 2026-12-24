extends SceneTree
## 在真的城里抽查底商楼四面的店：站到门外两米，沿着进门的路扫一遍，数一数哪些门口被围墙、车、树挡住。
## 要开窗口跑（无界面模式读不到批量楼房），画面关着、不抢焦点，几段可以同时跑：
##   DREAM_TEST=1，APPDATA 隔离后 --path . --windowed --resolution 320x180 --disable-vsync --fixed-fps 60 --audio-driver Dummy --script res://工具/四面店铺实走.gd -- 每面走几家 第几段 共几段 [地名 …]
var travel: Travel
var city: City
var actor := CharacterBody3D.new()
var tally := {}   # 面 -> [走过, 进得去]
var facing: Transform3D
var walls := {}   # 挡路的东西 -> 次数

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	run.call_deferred()

func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	root.disable_3d = true
	var ui := current_scene.get_node("界面")
	travel = ui.travel
	ui.day_night.running = false
	travel.arrange(true)
	travel.player.set_physics_process(false)
	travel.day_night.hour = 12.0
	city = travel.city
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.shape.radius = 0.25
	shape.shape.height = 1.7
	shape.position.y = 0.87
	actor.add_child(shape)
	actor.collision_mask = travel.player.collision_mask
	actor.floor_snap_length = 0.3
	city.add_child(actor)   # 挂在市区下面，世界原点平移时跟着走
	actor.add_collision_exception_with(travel.player)
	var args := OS.get_cmdline_user_args()
	var each := int(args[0]) if args else 2
	var part := [int(args[1]),int(args[2])] if args.size()>2 else [0,1]
	var spots := []
	for kind in ["医院","商场","菜市场","小学","中学","公园","写字楼","板楼","高层"]:
		var list := city.places.filter(func(p): return p.k==kind and not p.has("quiet"))
		for k in 2: if list.size()>k: spots.append([kind,list[(k*37+5)%list.size()]])
	for j in spots.size():
		var q: Array = spots[j]
		if args.size()>3 and not q[1].n in args: continue
		if j%part[1]!=part[0]: continue
		var p: Dictionary = q[1]
		var at := Vector3(p.get("gx",p.x),0,p.get("gz",p.z))
		var t := Time.get_ticks_msec()
		await stand(at,12)
		var moved := Time.get_ticks_msec()-t
		t += moved
		var bays := []
		for node in city._details.live.values(): if node and node.has_meta("bays"): bays.append_array(node.get_meta("bays"))
		var picks := {}
		for side in 4:
			var mine := bays.filter(func(b): return b.side==side and b.face.origin.distance_to(at)<150)   # 挑近处的，免得来回重搭街区
			mine.sort_custom(func(a,b): return hash(a.key)<hash(b.key))
			picks[side] = mine.slice(0,each).map(func(b): return [b.face,b.door,b.title,b.key])
		print(q[0]," ",p.n,"　开间 ",range(4).map(func(s): return bays.filter(func(b): return b.side==s).size()))
		for side in 4: for b in picks[side]: await visit(side,b)
		print("  到这儿 %.1f 秒，走店 %.1f 秒，开机到现在 %.1f 秒" % [moved/1000.0,(Time.get_ticks_msec()-t)/1000.0,Time.get_ticks_msec()/1000.0])
	print("各面 [走过, 进得去] ",tally)
	print("挡路的 ",walls)
	unload_current_scene()
	await create_timer(0.2).timeout
	quit()

func stand(p: Vector3,n: int) -> void:
	for i in n:
		actor.global_position = city.to_global(p)
		travel.player.global_position = actor.global_position
		city.follow(actor.global_position)
		await physics_frame

func visit(side: int,b: Array) -> void:
	var f: Transform3D = b[0]
	facing = f
	tally.get_or_add(side,[0,0])[0] += 1
	var shops: Dictionary = city._details.interiors.active
	var open := func() -> bool: return shops.has(b[3]) and shops[b[3]].near
	# 刚到的时候，边上的写字楼会换成能进的，同楼的店全收起来再一帧开一家。连着开稳了才算数
	var steady := 0
	for i in 60:
		await stand(f*Vector3(b[1],0.25,2.0),1)
		steady = steady+1 if open.call() and city._details.interiors.pending.is_empty() else 0
		if steady>=10: break
	if not open.call():
		walls["没开 "+str(side)] = walls.get("没开 "+str(side),0)+1
		return
	var from := f*Vector3(b[1],0,1.9)
	var aisle := maxf(0.23,preload("res://脚本/店铺添置.gd").lane(shops[b[3]],1.0,city._details.interiors.art.widths))   # 有中岛的走右边过道
	for to: Vector3 in [Vector3(b[1],0,-0.87),Vector3(0.23,0,-1.2),Vector3(aisle,0,-1.9),Vector3(aisle,0,-5.7)]:
		if not sweep(from,f*to,b[2],side):
			for i in 4:   # 等一会儿再扫，分清是店还在换还是真挡着
				await stand(f*Vector3(b[1],0.25,2.0),4)
				var bay: Dictionary = shops.get(b[3],{})
				var shell: Dictionary = city._details.interiors.shells.get(bay.get("center",Vector3.ZERO),{})
				print("    再过 %d 帧：开着 %s，近档 %s，这栋楼开着 %s" % [i*4+4,not bay.is_empty(),bay.get("near"),shell.get("bays",{}).values().map(func(q): return [q.side,q.i,q.near])])
				if sweep(from,f*to,b[2],side): break
			return
		from = f*to
	tally[side][1] += 1

## 不一帧帧走，拿人的胶囊沿路扫过去，碰没碰到东西一次就知道（脚离地 16 厘米，过得了门槛）。真走的手感由 沿街内景测试.gd 管
func sweep(from: Vector3,to: Vector3,title: String,side: int) -> bool:
	var hit := KinematicCollision3D.new()
	var start := city.global_transform*Transform3D(Basis.IDENTITY,from+Vector3.UP*0.16)
	if not actor.test_move(start,city.global_basis*(to-from),hit): return true
	var node := hit.get_collider() as Node3D
	var what := "/".join(Array(str(current_scene.get_path_to(node)).split("/")).slice(-3))
	var form := hit.get_collider_shape() as Node3D
	print("  挡住 第 ",side," 面 ",title,"　门前坐标 ",(facing.affine_inverse()*city.to_local(hit.get_position())).snappedf(0.01),"　",what)
	if form is CollisionShape3D and form.shape is BoxShape3D: print("    方块 ",form.shape.size.snappedf(0.01)," 在 ",city.to_local(form.global_position).snappedf(0.01))
	var key := "%d %s" % [side,what.get_slice("@",0)+node.name.get_slice("@",0)]
	walls[key] = walls.get(key,0)+1
	return false
