extends SceneTree
## DREAM_TEST=1 --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/茶点测试.gd -- 前/后
const OUT := "res://.godot/餐旅实拍/"
var w: Travel
var p: Player
var ui
var cam := Camera3D.new()
var stream
var folk

func _initialize() -> void:
	if DisplayServer.get_name()=="headless": run.call_deferred(); return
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
				if b.layout==6 and "奶茶" in b.title and not found.has(b.layout) and stream.business(b.seed_id,b.index,12): found[b.layout]=b.face
		if found.size()==1: break
	print("实景门店=",found.keys())
	var tag: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args() else "后"
	if found.has(6): await visit(6,found[6],tag)
	check(found.has(6),"找到奶茶店")
	print("茶点失败数 ",failures)
	quit(int(failures>0))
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
	if s.is_empty(): failures+=1; print("未打开店铺 ",k); return
	var u=s.hospitality
	print("实际店 ",s.b.title," 岗位 ",u.post.job)
	# 相机从店面中轴看实际内景及工作台，前后完全相同。
	await frames(25)
	var mid:Vector3=folk.at(s,true,0,1.31,.4)
	print(mid,s.b.w)
	await snap(s.root,Vector3(-signf(mid.x)*.64,1.70,-3.88),mid,"茶"+tag)
	await exercise(s)

var failures := 0
func check(ok: bool,msg: String) -> void:
	if not ok:
		failures+=1
		push_error(msg)

func aim(pos: Vector3) -> void:
	var dir := (pos-p.cam.global_position).normalized()
	p.look_to(atan2(-dir.x,-dir.z),asin(dir.y))
	await frames(3)
	p._find_target()

func shot(tag: String) -> void:
	if DisplayServer.get_name()=="headless": return
	for i in 4: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT+"茶"+tag+".png")

func exercise(s: Dictionary) -> void:
	var bag=ui.bag
	var d:=p.life.data
	var tea:=preload("res://脚本/茶点.gd").MENU
	check(s.get("samples",{}).size()==6,"六个柜台样品")
	if not s.has("samples"): return
	d.cash=150
	p.cam.current=true
	p.set_physics_process(true)
	p.global_position=s.root.to_global(Vector3(0,.16,-3.8))
	await frames(15)
	print("落地 ",p.is_on_floor()," ",p.locked," ",p.cam.global_position)
	for key in tea:
		var spot=s.samples[key]
		await aim(spot.global_position+Vector3.UP*.17)
		check(p.target==spot,"瞄准"+key)
		var before:int=d.cash
		spot.use()
		check(d.cash==before-tea[key][0] and bag.count(key)==1,"购买"+key)
	await frames(5)
	check(d.in_hand=="珍珠奶茶" and is_instance_valid(p._treat),"手持")
	await shot("手持")
	p.third_person=true
	await frames(8)
	check(p._treat.is_visible_in_tree(),"第三人称手持")
	await shot("第三人称")
	p.third_person=false
	await frames(5)
	ui.show()
	bag.toggle()
	await shot("背包")
	check(bag.visible and bag.keys[bag.selected]=="珍珠奶茶","背包定位")
	bag.tap(bag.position+bag.HAND.get_center())
	check(d.in_hand=="","收回")
	bag.toggle()
	bag.tap(bag.position+bag.HAND.get_center())
	check(d.in_hand=="珍珠奶茶","取出")
	ui.hide()
	d.cash=0
	s.samples["珍珠奶茶"].use()
	check(bag.count("珍珠奶茶")==1,"余额不足")
	for table in [true,false]:
		var pos:Vector3=folk.at(s,false,.425,1.085,.50) if table else Vector3(0,.11,-2.5)
		await aim(s.root.to_global(pos))
		bag.selected=bag.keys.find("珍珠奶茶")
		if table:
			var event := InputEventKey.new()
			event.physical_keycode=KEY_SLASH
			event.pressed=true
			ui._input(event)
		else: print("放置 ",bag.put_down())
		await frames(4)
		check(bag.ground.size()==1 and bag.count("珍珠奶茶")==0,"放下")
		if not bag.ground: return
		var item=bag.ground[0]
		check(absf(s.root.to_local(item.global_position).y-pos.y)<.025,"高度")
		check(preload("res://脚本/生存.gd").valid(d),"存档校验")
		await aim(item.global_position+Vector3.UP*.14)
		check(p.target==item,"拾取射线")
		await shot("桌面" if table else "地面")
		item.use()
		item.use()
		check(bag.count("珍珠奶茶")==1 and not bag.ground,"只拾取一次")
	for key in tea:
		for i in [1,2,5]: d.needs[i]=20.0
		bag.selected=bag.keys.find(key)
		if key=="焦糖布丁":
			d.in_hand=key
			await frames(3)
			await shot("布丁")
			var event := InputEventKey.new()
			event.physical_keycode=KEY_PERIOD
			event.pressed=true
			ui._input(event)
		else: bag.consume()
		check(bag.count(key)==0 and d.needs[1]==20+tea[key][1] and d.needs[2]==20+tea[key][2] and d.needs[5]==20+tea[key][3],"食用"+key)

func snap(n: Node3D,at: Vector3,to: Vector3,title: String) -> void:
	if DisplayServer.get_name()=="headless": return
	cam.look_at_from_position(n.to_global(at),n.to_global(to))
	cam.current=true
	for i in 15: await RenderingServer.frame_post_draw
	var err:=root.get_texture().get_image().save_png(OUT+title+".png")
	print("实拍 ",title," ",err)
