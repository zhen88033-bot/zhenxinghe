extends SceneTree
## 各片初中：全市覆盖、地块清干净了没有、校门走进教学楼能不能上楼、操场跑圈计时、踢球投篮。
## APPDATA 指向 .godot/test/ 下的空目录后，用 --headless --fixed-fps 60 运行。-- 覆盖 | 几所校名的头两个字，分开跑快一些。
const School := preload("res://脚本/片区校舍.gd")
const Motion := preload("res://脚本/初中动静.gd")
var failures := 0
var travel: Travel
var player: Player

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	print("  " if ok else "✗ ",what)
	if not ok: failures += 1

func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	var only: String = args[0] if args else ""
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	travel = current_scene.get_node("远行")
	player = travel.player
	travel.day_night.running = false
	travel.arrange(true)
	travel.day_night.date = travel.day_night.day_of(2026,9,8)
	travel.day_night.hour = 10.0
	if only in ["","覆盖"]: coverage()
	if only!="覆盖":
		for q in travel.city.juniors.list:
			if only=="" or q.name.left(2) in only: await campus(q)
	print("初中测试失败数 ",failures)
	unload_current_scene()
	for i in 30: await process_frame
	quit(int(failures>0))

func coverage() -> void:
	var city: City = travel.city
	var juniors = city.juniors
	check(juniors.list.size()==juniors.SITES.size() and juniors.list.size()==12,"十二处都找到了地 %d" % juniors.list.size())
	var names := {}
	for p: Dictionary in city.places: if p.k=="中学": names[p.n] = names.get(p.n,0)+1
	for q in juniors.list: check(names.get(q.name,0)==1,"校名不重 "+q.name)
	var schools := city.places.filter(func(p): return p.k=="中学").map(func(p): return Vector2(p.x,p.z))
	var far := 0.0
	var beyond := 0
	var count := 0
	for p: Dictionary in city.places:
		if not p.k in ["板楼","高层","平房"]: continue
		count += 1
		var d := INF
		for s: Vector2 in schools: d = minf(d,s.distance_to(Vector2(p.x,p.z)))
		far = maxf(far,d)
		beyond += int(d>1500)
	print("  小区 %d 个，中学 %d 所，最远的小区离学校 %d 米，超过 1500 米的 %d 个" % [count,schools.size(),roundi(far),beyond])
	check(far<1550,"全市覆盖")
	var atlas = current_scene.get_node("界面").atlas
	for q in juniors.list:
		check(atlas.places.has(q.name),"地图上能找到 "+q.name)
		check(juniors.fits(q.lot,0),"校园放得进地块 "+q.name)
		for p: Dictionary in city.places:
			if p.has("campus") or not p.has("gx") or not p.k in ["菜市场","卫生站"]: continue
			var v: Vector3 = q.at.affine_inverse()*Vector3(p.gx,0,p.gz)
			if Geometry2D.is_point_in_polygon(Vector2(v.x,v.z),q.lot): check(false,"%s 里压着 %s" % [q.name,p.n])

func campus(q: Dictionary) -> void:
	print(q.name)
	player.set_physics_process(false)
	player.global_position = travel.city.to_global(q.at*Vector3(0,0.3,6))
	for i in 2000:
		await physics_frame
		if q.node and q.job<0 and q.node.ready_now: break
	var school: Node3D = q.node
	check(school!=null and school.is_inside_tree(),"搭起来了")
	for i in 30: await physics_frame   # 树还要分几帧种完
	check(current_scene.get_node("界面")._find_zone(school.to_global(Vector3(0,1,-100)))==q.name,"报得出地名")
	var space := school.get_world_3d().direct_space_state
	# 跑道和前院上空没有旧厂房
	for z in [-108,-114,-126,-140,-147]:
		var hit := ray(space,school,Vector3(-34,3.2,z),Vector3(44,3.2,z))
		check(hit.is_empty(),"操场上空没有旧楼 z=%d %s" % [z,hit.get("collider","")])
	var gate := ray(space,school,Vector3(0,1,8),Vector3(0,1,-26))
	if gate:
		var owner_id: int = gate.collider.shape_find_owner(gate.shape)
		var cs = gate.collider.shape_owner_get_owner(owner_id)
		if cs is CollisionShape3D: print("  挡着的是 ",gate.collider.get_parent().get_path()," ",cs.shape.get("size")," 在 ",school.to_local(cs.global_position))
	check(gate.is_empty(),"校门口到旗台没挡着 %s %s" % [gate.get("collider",""),school.to_local(gate.position) if gate else ""])
	await walk(school,Vector3(4.2,0.3,8),Vector3(4.2,0,-41))
	await walk(school,Vector3(4.2,0.3,-39),Vector3(0.0,0,-42.6))
	for level in 3:
		await walk(school,Vector3(0,0.1+level*3.6,-45.6),Vector3(0,0,-55.4))
		check(absf(school.to_local(player.global_position).y-0.095-(level+1)*3.6)<0.2,"上到 %d 楼 %.2f" % [level+2,school.to_local(player.global_position).y])
	await walk(school,Vector3(0,0.3,-55.5),Vector3(0,0,-61))   # 穿过教学楼到花圃
	await walk(school,Vector3(34,0.3,-82),Vector3(47,0,-82))  # 综合楼
	await walk(school,Vector3(4.15,0.3,-45.6),Vector3(4.15,0,-49))   # 进一楼教室
	await play(school)

func ray(space: PhysicsDirectSpaceState3D, school: Node3D, a: Vector3, b: Vector3) -> Dictionary:
	var r := PhysicsRayQueryParameters3D.create(school.to_global(a),school.to_global(b),1)
	r.exclude = [player.get_rid()]
	return space.intersect_ray(r)

func play(school: Node3D) -> void:
	var m: Motion = school.get_node("动静")
	var t: Dictionary = m.spec.track
	var whole := Motion.length_of(t)
	check(absf(whole-200)<15,"一圈 %.0f 米" % whole)
	var said := []
	var hear := func(words: String) -> void: said.append(words)
	travel.notice.connect(hear)
	for i in 130:   # 贴着第二道跑一圈，一帧三米多，只看计时认不认得
		player.global_position = school.to_global(t.at*Motion.along(t,-6+i*1.7,1.8))
		player.velocity = Vector3(4,0,0)
		await process_frame
	check(said.any(func(w): return w.begins_with("一圈")),"跑完一圈报成绩 %s" % [said])
	said.clear()
	var foot: Dictionary = m.balls.filter(func(b): return b.kind=="足球")[0]
	var shot: Dictionary = m.balls.filter(func(b): return b.kind=="篮球")[0]
	player.velocity = Vector3.ZERO
	player.global_position = school.to_global(foot.node.position+Vector3(0,0,1.5))
	var from: Vector3 = foot.node.position
	m._use(foot)
	await create_timer(1.0).timeout
	check(foot.node.position.distance_to(from)>3,"足球踢得动")
	var hoop: Vector3 = m.spec.hoops.filter(func(h): return h.kind=="篮筐").reduce(func(a,b): return a if a.at.distance_to(shot.node.position)<b.at.distance_to(shot.node.position) else b).at
	var mid: Vector3 = shot.frame.origin
	var stand := hoop+(Vector3(mid.x,hoop.y,mid.z)-hoop).normalized()*4.5
	player.global_position = school.to_global(Vector3(stand.x,0.1,stand.z))
	var look := school.global_basis*(hoop-stand)
	player.look_to(atan2(-look.x,-look.z),0.2)
	for i in 4: await physics_frame
	for go in 12:
		if not shot.held: m._use(shot)
		await process_frame
		await process_frame
		m._use(shot)
		await create_timer(1.6).timeout   # 按秒等球落下来，按帧等的话机器一快球还在天上
		if m.score>0: break
	check(m.score>0,"投得进")
	travel.notice.disconnect(hear)
	check(m.runners.size()+m.hoopers.size()+m.paddlers.size()>0,"上学日操场上有学生")

func walk(school: Node3D, from: Vector3, to: Vector3) -> void:
	player.global_position = school.to_global(from)
	player.velocity = Vector3.ZERO
	var d := to-from
	d.y = 0
	var g := school.global_basis*d
	player.look_to(atan2(-g.x,-g.z),0)
	for i in ceili(d.length()*25)+60:
		player.step_move(1,0,0,false,1.0/60)
		await physics_frame
		var p := school.to_local(player.global_position)
		if (Vector3(p.x,0,p.z)-Vector3(from.x,0,from.z)).dot(d.normalized())>=d.length(): return
	check(false,"从 %s 走到 %s，卡在 %s" % [from,to,school.to_local(player.global_position)])
