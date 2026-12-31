extends SceneTree

func _initialize() -> void:
	if not OS.has_environment("DREAM_TEST"): quit(2); return
	run.call_deferred()

func capture(cam: Camera3D,eye: Vector3,aim: Vector3,title: String) -> void:
	if DisplayServer.get_name()=="headless": return
	cam.look_at_from_position(eye,aim)
	for i in 15: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/"+title+".png")

func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui := current_scene.get_node("界面")
	var travel: Travel = ui.travel
	ui.day_night.running = false
	if DisplayServer.get_name()!="headless":
		for i in 10: await RenderingServer.frame_post_draw
	travel.arrange(true)
	travel.player.set_physics_process(false)
	travel.day_night.set_season(1)
	travel.day_night.preview = 2
	travel.day_night.hour = 14
	ui.hide()
	var city := travel.city
	var site = city.demolition
	var cam := Camera3D.new()
	current_scene.add_child(cam)
	cam.far = 9000
	cam.current = true
	var plaza: Node3D = city.get_node("星华广场实景")
	var point := plaza.to_global(Vector3(-29,1,35))
	travel.player.global_position = point
	travel._surround(true)
	city.follow(point)
	print("近景格 ",city._details.cells.size()," 位置 ",city.to_local(point))
	for i in 8: await physics_frame
	var excavator = city.get_node("破碎锤挖掘机")
	var parked: Transform3D = excavator.transform
	excavator.mount(travel.player,false)
	travel.player.touch_keys[KEY_Q] = 1.0
	for i in 40: excavator.drive(1,0,false,1.0/60)
	var drove: bool = excavator.position.distance_to(parked.origin)>0.25 and excavator.lift>0.3
	print("驾驶与升臂 ",drove)
	travel.player.touch_keys.clear()
	excavator.release()
	excavator.park(parked)
	print("拆楼设备 ",city.get_node("铁球吊车").position," ",city.get_node("破碎锤挖掘机").position)
	await capture(cam,plaza.to_global(Vector3(-43,6,48)),plaza.to_global(Vector3(-32,3.3,35)),"广场拆楼车")
	var dist := INF
	var face := Transform3D.IDENTITY
	var at := Vector2.ZERO
	for cell in city._details.cells.values():
		for e in cell:
			if e[0]!="楼" or e[1].origin.y>0.5: continue
			var t: Transform3D = e[1]
			var size := t.basis.get_scale()
			if size.x<9 or size.z<6: continue
			for side in 4:
				var f := t.orthonormalized().rotated_local(Vector3.UP,side*PI/2)
				f.origin += f.basis.z*(size.z if side%2==0 else size.x)/2
				var d := city.to_global(f.origin).distance_to(point)
				if d<dist:
					dist = d
					face = f
					at = Vector2(t.origin.x,t.origin.z)
	if dist==INF:
		print("未找到楼房 ",city._details.cells.size()," ",city.get_node("楼").get_child_count())
		quit(2)
		return
	face.origin += face.basis.x*3.6
	print("楼 ",at," 外墙 ",face)
	var hammer = city.get_node("破碎锤挖掘机")
	hammer.park(face.translated_local(Vector3(0,0.14,6.18)).rotated_local(Vector3.UP,PI/2))
	travel.player.global_position = hammer.global_position
	travel._surround(true)
	city.follow(hammer.global_position)
	for i in 10: await physics_frame
	var eye := city.to_global(face*Vector3(8,3.7,10))
	var aim := city.to_global(face*Vector3(0,2.4,2.5))
	await capture(cam,eye,aim,"拆楼改前")
	hammer.mount(travel.player,false)
	travel.player.touch_keys[KEY_R] = 1.0
	for i in 60: hammer.drive(0,0,true,1.0/60)
	print("破碎锤 ",site.history," 锤尖 ",face.inverse()*city.to_local(hammer.tip_node.to_global(Vector3(2.08,-1.29,0))))
	travel.player.touch_keys.clear()
	hammer.release()
	for i in 5: await physics_frame
	await capture(cam,eye,aim,"拆楼改后")
	var ray := PhysicsRayQueryParameters3D.create(city.to_global(face*Vector3(0,1,1)),city.to_global(face*Vector3(0,1,-1)),1)
	var success: bool = drove and site.damaged.has(at) and city.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
	print("可穿过缺口 ",success)
	var crane = city.get_node("铁球吊车")
	crane.park(face.translated_local(Vector3(0,0.14,9.0)).rotated_local(Vector3.UP,PI/2))
	hammer.park(plaza.transform.translated_local(Vector3(-29,0.17,40)))
	crane.mount(travel.player,false)
	travel.player.touch_keys[KEY_R] = 1.0
	for i in 800: crane.drive(0,0,true,1.0/60)
	travel.player.touch_keys.clear()
	crane.release()
	for i in 5: await physics_frame
	print("倒塌 ",site.history)
	await create_timer(1.0).timeout
	await capture(cam,eye,aim,"拆楼完成")
	city.unload_details()
	city.follow(point)
	city.follow(crane.global_position)
	success = success and not city.has_box(at) and site.damaged[at].down
	var store: Dictionary = bytes_to_var(var_to_bytes(site.snapshot()))
	site.restore({})
	success = success and city.has_box(at)
	site.restore(store)
	print("读档 ", site.damaged.keys())
	success = success and site.damaged.has(at) and not city.has_box(at)
	var shop := city.get_node("月下老街/老街2号1") as Node3D
	var neighbor := city.get_node("月下老街/老街3号1") as Node3D
	var hit := shop.to_global(Vector3(-22,2,8))
	for i in 3: site.strike(hit,true)
	print("独立店屋 ",site.special_hits," ",shop.visible," 邻居 ",neighbor.visible)
	success = success and not shop.visible and neighbor.visible
	var mall := city.get_node("望山商圈/地块971980269") as Node3D
	var polygon: PackedVector2Array = mall.get_meta("plot")
	var mid := (polygon[0]+polygon[1])/2
	for i in 5: site.strike(mall.to_global(Vector3(mid.x,2,mid.y)),true)
	print("商圈 ",site.special_hits," ",mall.visible)
	success = success and not mall.visible
	store = bytes_to_var(var_to_bytes(site.snapshot()))
	site.restore({})
	success = success and mall.visible and shop.visible
	site.restore(store)
	success = success and not mall.visible and not shop.visible
	var schools = city.schools
	schools.set_physics_process(false)
	var campus_at: Vector3 = schools.sites[0].at.origin
	schools.settle(campus_at)
	var block: Node3D = schools.campus.get_node("教学楼")
	await physics_frame
	await physics_frame
	for i in 3: site.strike(block.to_global(Vector3(14,1.4,0)),true)
	print("校舍 ",site.special_hits," ",block.visible)
	success = success and not block.visible
	schools.settle(schools.sites[1].at.origin)
	success = success and block.visible
	schools.settle(campus_at)
	success = success and not block.visible
	var street := city.find_child("星华商业街",true,false)
	if street:
		var building = street.get_node("星华商场中庭")
		for i in 3: site.strike(building.to_global(Vector3(0,2,-13.48)),true)
		print("商场 ",building.visible," 门店 ",street.get_node("超市").visible)
		success = success and not building.visible and not street.get_node("超市").visible
	else: print("未找到商业街")
	var life = ui.life_story
	if life:
		var state: Dictionary = preload("res://脚本/生存.gd").INITIAL.duplicate(true)
		state.story = preload("res://脚本/人生档案.gd").born(77,travel.day_night.date)
		travel.player.life.data = state
		life._restored()
		var old = travel.birth_home
		var address := Vector2(old.info.home.x,old.info.home.z)
		var wall = old.get_node("住宅楼/挡/碰撞")
		var center: Vector3 = wall.get_child(0).global_position
		city.follow(center)
		await physics_frame
		await physics_frame
		for i in 3: site.strike(center,true)
		print("原宅 ",address," 新居 ",travel.birth_home.info.home," 拆除 ",site.damaged.keys())
		success = success and travel.birth_home!=old and not city.has_box(address)
	var save := preload("res://脚本/存档.gd")
	if ProjectSettings.globalize_path(save.PATH).begins_with(ProjectSettings.globalize_path("res://.godot/test/")):
		var wrote := save.save_game(current_scene,travel.dream,travel)
		var data := save.read_file(save.PATH)
		print("隔离存档 ",wrote," ",data.get("demolition",{}).get("blocks",{}).size())
		success = success and wrote and data.get("demolition",{})==site.snapshot()
		if wrote:
			var result := save.restore(current_scene,travel.dream,travel)
			print("游戏读档 ",result," ",site.history.keys()," ",site.special_hits)
			success = success and result=="已读取存档" and not mall.visible and not shop.visible and not city.has_box(at)
	print("RESULT ",success)
	unload_current_scene()
	await create_timer(0.3).timeout
	quit(0 if success else 1)
