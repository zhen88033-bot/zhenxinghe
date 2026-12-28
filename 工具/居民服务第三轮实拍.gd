extends SceneTree
## 真游戏、固定机位、同分辨率；DREAM_TEST=1 XDG_DATA_HOME="$PWD/.godot/test/o/data" godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/居民服务实拍.gd
## 第三轮严格比较第二轮提交 99e891f 的实际画面。把本脚本复制到独立的首轮 detached worktree，
## 分别在旧/新项目目录下用相同 --windowed --resolution 1280x720 --fixed-fps 60 --script 本文件 -- 改前/改后 <同一个绝对输出目录>。
## 两轮均用相同机位和相同实体工序起始/操作中状态；调用真实 E 工序，绝不隐藏岗位伪造改前。

var ui
var travel: Travel
var p: Player
var stream
var folk
var camera: Camera3D
var caption: Label
var out := "res://.godot/居民服务第三轮实拍/"
var comparison := "改后"
var failed := 0
func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()
func frames(n: int) -> void:
	for i in n: await physics_frame
func run() -> void:
	if DisplayServer.get_name()=="headless": quit(2); return
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	var args := OS.get_cmdline_user_args()
	if args.size()>0 and args[0] in ["改前","改后"]: comparison=args[0]
	if args.size()>1: out=args[1].trim_suffix("/")+"/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	seed(817)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	ui = current_scene.get_node("界面")
	travel = ui.travel
	p = travel.player
	ui.day_night.running = false
	ui.day_night.date = DayNight.day_of(2026,10,14)
	ui.day_night.hour = 12.0
	travel.arrange(true)
	travel.day_night.set_season(1)
	travel.day_night.preview = 2
	travel.day_night.hour = 12
	stream = travel.city._details.interiors
	folk = stream.folk
	# 真实店面数据与现有店面实拍工具采用同一搜索方式。
	var places := [Vector3(1200,0,-1300)]
	for kind in ["医院","小学","商场","菜市场"]:
		var list := travel.city.places.filter(func(q): return q.k==kind)
		list.sort_custom(func(a,b): return Vector2(a.x-1200,a.z+1300).length()<Vector2(b.x-1200,b.z+1300).length())
		for q in list.slice(0,4): places.append(Vector3(q.get("gx",q.x),0,q.get("gz",q.z)))
	var found := {}
	p.set_physics_process(false)
	for place in places:
		await process_frame
		travel.city.follow(travel.city.to_global(place))
		for cell in travel.city._details.live.values():
			if not cell or not cell.has_meta("bays"): continue
			for b in cell.get_meta("bays"):
				if preload("res://脚本/居民服务岗位.gd").supports(b) and not found.has(b.layout) and stream.business(b.seed_id,b.index,12.0): found[b.layout] = b.face
		if found.size()==3: break
	p.set_physics_process(true)
	camera = Camera3D.new()
	camera.far = 3500
	camera.fov = 68
	current_scene.add_child(camera)
	camera.current = true
	ui.hide()
	var marks := CanvasLayer.new()
	marks.layer = 99
	current_scene.add_child(marks)
	caption = Label.new()
	caption.add_theme_font_override("font",preload("res://资源/字体.tres"))
	caption.add_theme_font_size_override("font_size",38)
	caption.add_theme_color_override("font_outline_color",Color.BLACK)
	caption.add_theme_constant_override("outline_size",10)
	caption.position = Vector2(28,18)
	marks.add_child(caption)
	for kind in [9,13,11]:
		if not found.has(kind):
			print("未找到真实",kind,"店面")
			failed += 1
			continue
		var face: Transform3D = found[kind]
		p.global_position = travel.city.to_global(face*Vector3(0,.14,1.25))
		travel._surround(true)
		await frames(40)
		p.global_position = travel.city.to_global(face*Vector3(0,.14,-3.8))
		var s := {}
		for i in 240:
			await physics_frame
			for q in folk.shops.values():
				if q.b.face.origin.distance_to(face.origin)<.5: s = q
			if s and is_instance_valid(s.get("resident_work")): break
		if s.is_empty() or not is_instance_valid(s.get("resident_work")):
			failed += 1
			continue
		await shot(s.resident_work)
	var garage = travel.city.units.filter(func(u): return u.get_script() == preload("res://脚本/居民服务岗位.gd") and u.kind==3)
	if garage.size()==1:
		p.global_position = garage[0].to_global(Vector3(0,.16,5.9))
		travel._surround(true)
		await frames(35)
		p.global_position = garage[0].to_global(Vector3(3.9,.15,-2.5))
		await frames(10)
		await shot(garage[0])
	else: failed+=1
	quit(1 if failed else 0)
func shot(u) -> void:
	var title: String = u.post.job
	p.set_physics_process(false)
	u.post._try()
	if not u.post.piece:
		print(title,"无空工位")
		failed+=1
		p.set_physics_process(true)
		return
	var from := Vector3(0,1.72,-.8) if u.kind!=3 else Vector3(-3.2,1.8,4.2)
	var look := Vector3(0,1.13,-5.2) if u.kind!=3 else Vector3(.1,.86,.8)
	await pair(u,title,"全景",from,look)
	var a = u.post.piece
	var spot: Node3D = a.stage_spots[0]
	var target: Vector3 = u.to_local(spot.global_position+spot.get_meta("mid",Vector3.ZERO))
	var close_from := Vector3(0,1.62,clampf(target.z+1.0,-6.35,-1.0))
	if u.kind==3:
		close_from=Vector3(-2.45,1.40,2.7)
		target=Vector3(-1.17,.48,2.25)
	await pair(u,title,"工位",close_from,target)
	# 中途制成状态：洗剪吹实际修剪、洗衣实际熨衣、坏屏实际拆起、车轮实际卸螺帽。
	var stage: int={9:3,13:4,11:1,3:1}[u.kind]
	if not await approach_stage(u,stage):
		print(title,"未能到达真实操作状态")
		failed+=1
		u.post.reset()
		p.set_physics_process(true)
		return
	a=u.post.piece
	spot=a.stage_spots[stage]
	target=u.to_local(spot.global_position+spot.get_meta("mid",Vector3.ZERO))
	if not stand_for(spot,u):
		print(title,"准星无法指向工件")
		failed+=1
	else:
		p.target=spot
		p.touch_keys[KEY_E]=1.0
		spot.use()
		a.tick({9:1.1,13:.9,11:.62,3:.99}[u.kind])
		var act_from := Vector3(0.0,1.55,clampf(target.z+1.28,-6.30,-.9)) if u.kind!=3 else Vector3(-2.9,1.34,3.2)
		await pair(u,title,"操作中",act_from,target)
		p.touch_keys.erase(KEY_E)
		p.target=null
		# 手机与汽修还要拍实际卸件后的物件去向（第2阶段）。
		if u.kind in [11,3] and not a.over:
			p.touch_keys[KEY_E]=1.0
			p.target=spot
			spot.use()
			a.tick(3.5)
			p.touch_keys.erase(KEY_E)
			p.target=null
			if a.index==2: await pair(u,title,"卸件后",act_from,target)
	u.post.reset()
	p.third_person=false
	p.set_physics_process(true)
func pair(u,title: String,part: String,from: Vector3,look: Vector3) -> void:
	camera.look_at_from_position(u.to_global(from),u.to_global(look))
	caption.text=comparison+" · "+title+" · "+part
	var base:=out+title+"·"+part
	var now:=await capture(base+comparison+".png")
	if comparison!="改后": return
	var before:=Image.load_from_file(base+"改前.png") if FileAccess.file_exists(base+"改前.png") else null
	if not is_instance_valid(before) or before.get_size()!=now.get_size():
		print("没有对应旧版同机位图片：",base)
		failed+=1
		return
	var both:=Image.create_empty(before.get_width()*2,before.get_height(),false,before.get_format())
	both.blit_rect(before,Rect2i(Vector2i.ZERO,before.get_size()),Vector2i.ZERO)
	both.blit_rect(now,Rect2i(Vector2i.ZERO,now.get_size()),Vector2i(before.get_width(),0))
	both.save_png(base+"实景对比.png")
## 以真实玩家胶囊+准星找到能操作工位的正常站位，复用回归测试的开放世界判据。
func stand_for(spot:Node3D,u)->bool:
	var center:Vector3=spot.global_position+spot.get_meta("mid",Vector3.ZERO)
	var body:=p.get_node("身体") as CollisionShape3D
	var cs:=PhysicsShapeQueryParameters3D.new()
	cs.shape=body.shape
	cs.collision_mask=1
	cs.exclude=[p.get_rid()]
	p.third_person=false
	for r in [.8,1.1,1.45,1.8,2.1]:
		for i in 16:
			var at:=center+Vector3(cos(i*TAU/16)*r,0,sin(i*TAU/16)*r)
			at.y=u.global_position.y+.13
			var local:Vector3=u.to_local(at)
			if u.kind!=3 and (absf(local.x)>u.shop.b.w/2-.27 or local.z<-7.69 or local.z>-.2):continue
			if u.kind==3 and (absf(local.x)>5.1 or absf(local.z)>4.8):continue
			cs.transform=Transform3D(Basis.IDENTITY,at+Vector3.UP*body.position.y)
			if not p.get_world_3d().direct_space_state.intersect_shape(cs,1).is_empty():continue
			p.global_position=at
			var d:=center-p.eye()
			p.look_to(atan2(-d.x,-d.z),atan2(d.y,Vector2(d.x,d.z).length()))
			p._find_target()
			if p.target==spot:
				# 外部实拍镜头显示真实整个人，而非第一人称的浮手。
				p.third_person=true
				p._avatar.show()
				p._avatar.pose(p._yaw,0,0,false,false)
				p._avatar.position=Vector3.ZERO
				return true
	return false
func approach_stage(u,wanted:int)->bool:
	for i in 8:
		var a=u.post.piece
		if not a or a.over:return false
		if a.index==wanted:return true
		if u.kind==13 and a.index==3 and a.washing>0:a.tick(a.washing+.1)
		await frames(2)
		var sp:Node3D=a.stage_spots[a.index]
		if not stand_for(sp,u):return false
		p.target=sp
		p.touch_keys[KEY_E]=1.0
		var old:int=a.index
		sp.use()
		a.tick(4.0)
		p.touch_keys.erase(KEY_E)
		p.target=null
		if a.index==old:return false
	return false
func capture(path: String) -> Image:
	for i in 9: await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	im.save_png(path)
	print(path)
	return im
