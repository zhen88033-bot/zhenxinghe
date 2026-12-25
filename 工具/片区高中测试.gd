extends "res://工具/初中测试.gd"
## 各片高中：选址覆盖、校门走进教学楼上到五楼、图书实验楼、食堂打饭坐下吃完还盘子、听课答题、操场跑圈投篮。
## APPDATA 指向 .godot/test/ 下的空目录后，用 --headless --fixed-fps 60 运行。-- 覆盖 | 几所校名的头两个字，分开跑快一些。
const Senior := preload("res://脚本/片区高中校舍.gd")
const Alive := preload("res://脚本/片区高中动静.gd")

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
		for q in travel.city.seniors.list:
			if only=="" or q.name.left(2) in only: await campus(q)
	print("片区高中测试失败数 ",failures)
	unload_current_scene()
	for i in 30: await process_frame
	quit(int(failures>0))

func coverage() -> void:
	var city: City = travel.city
	var all = city.seniors
	check(all.list.size()==12,"十二处都找到了地 %d" % all.list.size())
	check(city.juniors.list.size()==12,"初中还是十二所")
	var atlas = current_scene.get_node("界面").atlas
	var names := {}
	for p: Dictionary in city.places: if p.k=="中学": names[p.n] = names.get(p.n,0)+1
	for q in all.list:
		check(names.get(q.name,0)==1,"校名不重 "+q.name)
		check(atlas.places.has(q.name),"地图上能找到 "+q.name)
		check(all.fits(q.lot,0,Senior.HALF,Senior.LONG),"校园放得进地块 "+q.name)
		for p: Dictionary in city.places:
			if p.has("campus") or not p.has("gx") or not p.k in ["菜市场","卫生站"]: continue
			var v: Vector3 = q.at.affine_inverse()*Vector3(p.gx,0,p.gz)
			if Geometry2D.is_point_in_polygon(Vector2(v.x,v.z),q.lot): check(false,"%s 里压着 %s" % [q.name,p.n])
	var spots: Array = all.list.map(func(q): return Vector2(q.at.origin.x,q.at.origin.z))
	var old: Node3D = city.get_node("星河高级中学")
	spots.append(Vector2(old.position.x,old.position.z))
	var far := 0.0
	var sum := 0.0
	var count := 0
	for p: Dictionary in city.places:
		if not p.k in ["板楼","高层","平房"]: continue
		var d := INF
		for s: Vector2 in spots: d = minf(d,s.distance_to(Vector2(p.x,p.z)))
		far = maxf(far,d)
		sum += d
		count += 1
	print("  小区 %d 个，最远的离高中 %d 米，平均 %d 米" % [count,roundi(far),roundi(sum/count)])
	check(far<5200,"全市覆盖")

func campus(q: Dictionary) -> void:
	print(q.name)
	travel.day_night.hour = 10.0
	player.set_physics_process(false)
	player.global_position = travel.city.to_global(q.at*Vector3(0,0.3,6))
	for i in 3000:
		await physics_frame
		if q.node and q.job<0 and q.node.ready_now: break
	var school: Node3D = q.node
	check(school!=null and school.is_inside_tree() and school.ready_now,"搭起来了")
	for i in 60: await physics_frame
	check(current_scene.get_node("界面")._find_zone(school.to_global(Vector3(0,1,-140)))==q.name,"报得出地名")
	var space := school.get_world_3d().direct_space_state
	for z in [-118,-130,-146,-160,-174]:
		var hit := ray(space,school,Vector3(-60,3.2,z),Vector3(60,3.2,z))
		check(hit.is_empty(),"操场上空没有旧楼 z=%d %s" % [z,hit.get("collider","")])
	for x in [-5.5,0.0,5.5]:
		var gate := ray(space,school,Vector3(x,3,8),Vector3(x,3,-24))
		check(gate.is_empty(),"校门口没挡着 x=%.1f %s" % [x,school.to_local(gate.position) if gate else ""])
	await walk(school,Vector3(4.2,0.3,8),Vector3(4.2,0,-41))
	await walk(school,Vector3(4.2,0.3,-39),Vector3(0,0,-42.6))
	for level in 4:
		await walk(school,Vector3(0,0.1+level*3.6,-45.6),Vector3(0,0,-55.4))
		check(absf(school.to_local(player.global_position).y-0.095-(level+1)*3.6)<0.2,"教学楼上到 %d 楼 %.2f" % [level+2,school.to_local(player.global_position).y])
	await walk(school,Vector3(0,0.3,-55.5),Vector3(0,0,-62))
	await walk(school,Vector3(49,0.3,-88),Vector3(56,0,-88))
	await walk(school,Vector3(55.6,0.3,-88),Vector3(65.4,0,-88))
	check(absf(school.to_local(player.global_position).y-3.695)<0.2,"图书实验楼上到 2 楼")
	await canteen(school)
	await lesson(school)
	await play(school)

func settle(frames := 40) -> void:
	for i in frames: await process_frame

func canteen(school: Node3D) -> void:
	var m: Alive = school.get_node("动静")
	var t: Transform3D = Senior.hall()
	await walk(school,t*Vector3(9,0.3,4),t*Vector3(9,0,-17.4))   # 从东门走到窗口前
	check(m._window_words(1).contains("还没到饭点"),"没到点不开饭")
	m._serve(1)
	check(m.tray.is_empty(),"没到点打不着")
	travel.day_night.hour = 12.0
	for i in 400:
		await process_frame
		if m.diners.size()==6 and m.cooks.size()==3: break
	check(m.diners.size()==6 and m.cooks.size()==3,"饭点有师傅和吃饭的同学 %d %d" % [m.cooks.size(),m.diners.size()])
	player.global_position = school.to_global(t*Vector3(-7.1,0.1,-17.6))
	var look := school.global_basis*(t.basis*Vector3(0,0,-1))
	player.look_to(atan2(-look.x,-look.z),-0.2)
	for i in 6: await physics_frame
	player._find_target()
	check(player.target!=null and player.target.prompt().begins_with("打一份"),"对准窗口能打饭 %s" % [player.target.prompt() if player.target else "空"])
	if player.target: player.target.use()
	check(not m.tray.is_empty() and m.tray.held,"端上了餐盘")
	if m.tray.is_empty(): return
	var food: float = player.life.data.needs[1]
	var seat: Array = m._dishes[0]
	m.seats.sit(seat[0],atan2(-seat[1].x,-seat[1].z))
	check(player.held,"坐下了")
	await settle()
	check(not m.tray.held,"盘子搁到桌上")
	player.look_to(atan2(-(school.global_basis*seat[1]).x,-(school.global_basis*seat[1]).z),-0.95)
	for i in 6: await physics_frame
	check(player.target==m.tray.spot,"坐着低头对得准盘子 %s" % [player.target])
	for i in 5: m.tray.spot.use()
	check(m.tray.left==0 and (player.life.data.needs[1]>=food),"吃完了")
	m.tray.spot.use()
	check(not player.held and m.tray.held,"端起空盘起身")
	await settle(5)
	await walk(school,t*Vector3(10,0.3,-1.8),t*Vector3(15.6,0,-1.8))
	m._return()
	check(m.tray.is_empty(),"还了盘子")
	# 打了饭没吃就走远，盘子不跟着
	m._serve(0)
	player.global_position = school.to_global(Vector3(0,0.3,190))
	await settle(5)
	check(m.tray.is_empty(),"走远了盘子就没了")

func lesson(school: Node3D) -> void:
	var m: Alive = school.get_node("动静")
	travel.day_night.hour = 10.0
	await walk(school,Vector3(0,0.3,-46.2),Vector3(-3.9,0,-46.2))
	await walk(school,Vector3(-4.15,0.3,-46),Vector3(-4.15,0,-49.6))   # 后门进高一（4）班
	for i in 600:
		await process_frame
		if m.teacher and m.mates.size()==8: break
	check(m.teacher!=null and m.mates.size()==8,"有老师和同学 %d" % m.mates.size())
	check(m._board!=null and m._board.text.contains(m.question.get("text","？")),"黑板上写着题")
	var desk: Array = m._desks[2]
	m.seats.sit(desk[0],PI/2)
	await settle(20)
	check(player.held,"坐下听课")
	m.seats.stand()
	for i in 20: player.step_move(0,0,0,false,1.0/60)
	var at := school.to_local(player.global_position)
	check(not player.held and at.y<0.4,"上到一半能起身 %s" % at)
	var asked: int = m._asked
	m._answer((m.question.answer+1)%3)
	check(m._asked==asked,"答错还是这道题")
	m._answer(m.question.answer)
	check(m._asked==asked+1,"答对换下一题")
	check(Alive.BANK.all(func(q): return q.size()==6),"题库齐全")
	travel.day_night.hour = 20.0
	await settle(120)
	check(m.teacher==null and m.mates.size()>0,"晚自习只有同学")
	check(Alive.days_left(travel.day_night.day_of(2026,6,7))==0 and Alive.days_left(travel.day_night.day_of(2026,6,8))==364,"倒计时天数对")
	travel.day_night.hour = 10.0

func play(school: Node3D) -> void:
	var m: Motion = school.get_node("动静")
	var t: Dictionary = m.spec.track
	var whole := Motion.length_of(t)
	check(absf(whole-300)<5,"一圈 %.0f 米" % whole)
	var said := []
	var hear := func(words: String) -> void: said.append(words)
	travel.notice.connect(hear)
	for i in 195:
		player.global_position = school.to_global(t.at*Motion.along(t,-6+i*1.7,1.8))
		player.velocity = Vector3(4,0,0)
		await process_frame
	check(said.any(func(w): return w.begins_with("一圈")),"跑完一圈报成绩 %s" % [said])
	travel.notice.disconnect(hear)
	player.velocity = Vector3.ZERO
	var shot: Dictionary = m.balls.filter(func(b): return b.kind=="篮球")[0]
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
		await create_timer(1.6).timeout
		if m.score>0: break
	check(m.score>0,"投得进")
	check(m.runners.size()+m.hoopers.size()+m.paddlers.size()>0,"上学日操场上有学生")
