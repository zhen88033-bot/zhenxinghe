extends SceneTree
## DREAM_TEST=1 --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/餐旅截图.gd -- 前/后
const OUT := "res://.godot/餐旅实拍/"
var w: Travel
var p: Player
var ui
var cam := Camera3D.new()
var stream
var folk

func _initialize() -> void:
	if DisplayServer.get_name()=="headless": quit(2); return
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	run.call_deferred()

func frames(n: int) -> void:
	for i in n: await physics_frame

func run() -> void:
	seed(7)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await frames(10)
	ui = current_scene.get_node("界面")
	w = ui.travel
	p = w.player
	ui.day_night.running = false
	w.arrange(true)
	w.day_night.set_season(1)
	w.day_night.preview = 2
	w.day_night.hour = 12
	p.life.data.enabled = true
	p.can_drive = true
	stream = w.city._details.interiors
	folk = stream.folk
	p.set_physics_process(false)
	current_scene.add_child(cam)
	cam.fov = 70
	cam.far = 6000
	cam.current = true
	ui.hide()
	var found := {}
	var spots := [Vector3(1200,0,-1300)]
	for kind in ["医院","小学","商场","菜市场"]:
		var list := w.city.places.filter(func(q): return q.k==kind)
		list.sort_custom(func(a,b): return Vector2(a.x-1200,a.z+1300).length()<Vector2(b.x-1200,b.z+1300).length())
		for q in list.slice(0,3): spots.append(Vector3(q.get("gx",q.x),0,q.get("gz",q.z)))
	for at in spots:
		await process_frame
		w.city.follow(w.city.to_global(at))
		for cell in w.city._details.live.values():
			if not cell or not cell.has_meta("bays"): continue
			for b in cell.get_meta("bays"):
				if b.layout in [5,6,7,14] and not found.has(b.layout) and stream.business(b.seed_id,b.index,12): found[b.layout]=b.face
		if found.size()==4: break
	print("实景门店=",found.keys())
	var tag: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args() else "后"
	for k in [5,6,7,14]:
		if found.has(k): await visit(k,found[k],tag)
	# H4 使用实际鸿雁医院住院层餐厅；复用医院楼层实景入口。
	await visit_canteen(tag)
	quit()

func visit(k: int,face: Transform3D,tag: String) -> void:
	p.global_position=w.city.global_transform*face*Vector3(0,.15,1.4)
	w._surround(true)
	await frames(45)
	p.global_position=w.city.global_transform*face*Vector3(0,.15,-2.1)
	var s := {}
	for i in 160:
		await physics_frame
		for q in folk.shops.values():
			if q.b.face.origin.distance_to(face.origin)<.5 and is_instance_valid(q.get("hospitality")): s=q
		if s: break
	if s.is_empty(): print("未打开店铺 ",k); return
	var u=s.hospitality
	print("实际店 ",s.b.title," 岗位 ",u.post.job)
	# 相机从店面中轴看实际内景及工作台，前后完全相同。
	p.global_position=s.root.to_global(Vector3(0,.15,-3.15))
	if tag=="前": u.room.hide()
	else:
		u.post._try()
		if u.post.piece:
			var piece=u.post.piece
			# 让相片同时展示物件和真实店内陈设。
			for i in 2: await physics_frame
	await snap(s.root,Vector3(0,1.72,-.55),Vector3(0,1.05,-5.9),str(k)+tag)
	if k==14:
		var bed: Vector3 = preload("res://脚本/沿街陈设.gd").spot(s.b,false,1.35,.53,.55)
		await snap(s.root,Vector3(0,1.65,-3.95),bed,"14客房"+tag)
	if tag=="后" and is_instance_valid(u.post.piece):
		var pos: Vector3 = s.root.to_local(u.post.piece.target.global_position)
		await snap(s.root,Vector3(0,1.67,pos.z+.6),pos+Vector3.UP*.08,str(k)+"工位")
	if tag=="前": u.room.show()
	else:
		if u.post.piece: u.post._abandon()

func visit_canteen(tag: String) -> void:
	var city: City = w.city
	var place := {}
	for q in city.places:
		if q.n=="鸿雁医院" and q.k=="医院": place=q; break
	if not place: return
	p.global_position=city.to_global(Vector3(place.gx,.3,place.gz))
	w._surround(true)
	await frames(35)
	var Ward := preload("res://脚本/户籍.gd")
	var o: Node3D
	for t in Ward.around(city,Vector2(place.gx,place.gz),130,"wards"):
		var info: Dictionary=city.tenants.ward_info(t)
		if info and info.kind=="住院":
			p.global_position=city.to_global(city.tenants._ward_step(info)+Vector3.UP*.3)
			await frames(40)
			o=city.tenants.ward
			break
	if not is_instance_valid(o): print("住院楼未打开"); return
	var core=o.core
	p.global_position=core.to_global(Vector3(2.4,core.levels[0]+.03,1.1))
	await frames(50)
	if not o.floors.has(1): print("医院一层未打开"); return
	var f=o.floors[1]
	f.finish(true)
	for r in f.rooms:
		if r.kind!="餐厅" or not is_instance_valid(r.get("hospitality")): continue
		p.global_position=r.node.to_global(Vector3(0,.14,-1))
		await frames(15)
		var u=r.hospitality
		if tag=="前": u.room.hide()
		else: u.post._try()
		await snap(r.node,Vector3(0,1.68,-.22),Vector3(0,1.05,-r.d+1.75),"4"+tag)
		if tag=="前": u.room.show()
		elif u.post.piece: u.post._abandon()
		print("真实医院食堂截图")
		break

func snap(n: Node3D,at: Vector3,to: Vector3,title: String) -> void:
	cam.look_at_from_position(n.to_global(at),n.to_global(to))
	cam.current=true
	for i in 15: await RenderingServer.frame_post_draw
	var err:=root.get_texture().get_image().save_png(OUT+title+".png")
	print("实拍 ",title," ",err)
