extends SceneTree
## 公园能不能真的走、真的坐：亭子上得去、长椅坐得下起得来、步道和栈道一路走得通、路上没有树和灯挡着、夜里灯会亮。
##   godot --headless --path . --script res://工具/公园测试.gd      （APPDATA 指到 .godot/test/ 下的空目录）
const Make := preload("res://脚本/公园造型.gd")
var failed := false
var t: Travel

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool,title: String) -> void:
	print("通过 " if ok else "失败 ",title)
	if not ok:
		failed = true
		push_error(title)

func put(p: Vector2,y := 1.0) -> void:
	t.player.velocity = Vector3.ZERO
	t.player.global_position = t.city.to_global(Vector3(p.x,y,p.y))
	for i in 3: await physics_frame

func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	t = current_scene.get_node("界面").travel
	t.arrange(true)
	t.day_night.running = false
	t.day_night.preview = 2
	t.day_night.hour = 12
	var c := t.city
	var park := c.get_node_or_null("月城公园")
	check(park!=null and c.has_node("大墨河滨河公园"),"两座公园都在")
	if park==null:
		quit(1)
		return
	var walk := t.player.step_move
	for q in park.PAVILIONS:   # 从敞开的一面走进亭子
		var a: float = q[1][0]*PI/3+q[2]
		var d := Vector2(sin(a),cos(a))
		await put(q[0]+d*7.0)
		t.player.look_to(c.global_rotation.y+atan2(d.x,d.y),0)
		for i in 240:
			await physics_frame
			if Vector2(c.to_local(t.player.global_position).x,c.to_local(t.player.global_position).z).distance_to(q[0])<1.0: break
			walk.call(1.0,0.0,0.0,false,1.0/60)
		var p := c.to_local(t.player.global_position)
		check(Vector2(p.x,p.z).distance_to(q[0])<1.5 and p.y>0.2 and p.y<0.6,"走进亭子 %s 脚下 %.2f" % [q[0],p.y])
	# 坐下、起身
	var seats := park.get_children().filter(func(n: Node) -> bool: return n.has_method("prompt"))
	var benches := seats.filter(func(n: Node) -> bool: return n.prompt().begins_with("在长椅"))
	check(benches.size()>12 and seats.size()-benches.size()==12,"长椅 %d 条、亭子坐凳 %d 面" % [benches.size(),seats.size()-benches.size()])
	for n: Node3D in [benches[0],seats[0]]:
		await put(Vector2(n.position.x,n.position.z)+Vector2(1.5,1.5))
		n.use()
		await physics_frame
		await physics_frame
		check(t.player.held,"坐下："+n.prompt())
		park.stand()
		await physics_frame
		check(not t.player.held,"起身："+n.prompt())
	# 沿着两条步道每隔几米用胶囊探一遍，中间不能有东西挡着
	var space := c.get_world_3d().direct_space_state
	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.5
	var keep: Array = park.PAVILIONS.map(func(q: Array) -> Vector2: return q[0])
	for row in [["环湖步道",Make.smooth(park.LOOP,true,3.0,keep)],["南湖步道",Make.smooth(park.SOUTH,false,3.0,keep)]]:
		var bad := []
		for p: Vector2 in row[1]:
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = shape
			query.transform = Transform3D(Basis.IDENTITY,c.to_global(Vector3(p.x,1.3,p.y)))
			query.collision_mask = 1
			if not space.intersect_shape(query,1).is_empty(): bad.append(p)
		check(bad.is_empty(),"%s 没东西挡路 %s" % [row[0],bad])
		var trees := 0
		for mi: MultiMeshInstance3D in c.get_node("树").get_children():
			for i in mi.multimesh.instance_count:
				var o := mi.transform*mi.multimesh.get_instance_transform(i).origin
				if o.y>-10 and absf(o.x+90)<260 and absf(o.z-1550)<480 and park._away(Vector2(o.x,o.z),row[1])<2.2: trees += 1
		check(trees==0,"%s 上没有树 %d" % [row[0],trees])
	# 小区里的公园：长椅也能坐
	var best := {}
	for p: Dictionary in c.places:
		if p.k=="公园" and not p.has("quiet") and (best.is_empty() or Vector2(p.x,p.z).length()<Vector2(best.x,best.z).length()): best = p
	await put(Vector2(best.x,best.z))
	for i in 60: await physics_frame
	var spots := c.estates.find_children("*","StaticBody3D",true,false).filter(func(n: Node) -> bool: return n.has_method("prompt") and "坐会儿" in n.prompt())
	check(spots.size()>=11,"%s 能坐的地方 %d 处" % [best.n,spots.size()])
	if spots.size():
		spots[0].use()
		await physics_frame
		await physics_frame
		check(t.player.held,"小区公园坐下")
		spots[0].get_parent().stand()
		check(not t.player.held,"小区公园起身")
	# 灯
	var glow := park.get_node("园灯")
	await put(Vector2(-262,1312))
	for q in [[12.0,false],[22.0,true]]:
		t.day_night.hour = q[0]
		for i in 20: await process_frame
		await create_timer(0.25).timeout
		var on: int = glow._lights.filter(func(l: Light3D) -> bool: return l.visible and l.light_energy>0.1).size()
		check((on>0)==q[1],"%d 点亮着 %d 盏" % [q[0],on])
	print("公园测试 ",not failed)
	unload_current_scene()
	await create_timer(0.3).timeout
	quit(int(failed))
