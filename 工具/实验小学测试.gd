extends SceneTree
## 全市实验小学：校址都对得上、铺开了、大门走得进教室，能坐下听课答题、荡秋千、踢球、跳绳、升旗。
## DREAM_TEST=1，APPDATA 指到 .godot/test/ 下的空目录：
## Godot --headless --fixed-fps 60 --script res://工具/实验小学测试.gd
var fails := 0
var travel: Travel
var p: Player
var schools
var campus

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	print(("通过  " if ok else "失败  ")+what)
	if not ok: fails += 1

func frames(n: int) -> void: for i in n: await physics_frame

func at(v: Vector3) -> void:
	p.global_position = campus.to_global(v)
	p.velocity = Vector3.ZERO

func me() -> Vector3: return campus.to_local(p.global_position)

# 照着几个点走过去，走到了没有
func walk(points: Array) -> bool:
	for goal: Vector3 in points:
		var ok := false
		for i in 900:
			var d := goal-me()
			d.y = 0
			if d.length()<0.3:
				ok = true
				break
			var v: Vector3 = campus.global_basis*d
			p.look_to(atan2(-v.x,-v.z),0)
			p.step_move(1,0,0,false,1.0/60)
			await physics_frame
		if not ok:
			print("  走不到 ",goal," 停在 ",me())
			return false
	return true

func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		quit(2)
		return
	var t := Time.get_ticks_msec()
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await frames(3)
	print("开局 ",Time.get_ticks_msec()-t," ms")
	var ui = current_scene.get_node("界面")
	travel = ui.travel
	p = travel.player
	var city := travel.city
	schools = city.schools
	campus = schools.campus
	travel.arrange(true)
	var day: DayNight = travel.day_night
	day.running = false
	day.preview = 0
	while not preload("res://脚本/人生档案.gd").school_day(day.date): day.date += 1
	p.set_physics_process(false)
	check(schools.sites.size()==schools.SITES.size(),"%d 所校址都在规划里找得到"%schools.sites.size())
	for i in schools.sites.size():
		var same := city.places.filter(func(q): return q.n==schools.sites[i].name).size()
		if same!=1: check(false,"%s 重名 %d 处"%[schools.sites[i].name,same])
	# 幼儿园占 x 0..36、z -16..27，别压在学校的地里
	var hits := 0
	for q in preload("res://脚本/幼儿园选址.gd").LIST:
		var g := Transform3D(Basis(Vector3.UP,q[3]),Vector3(q[1],0,q[2]))
		var yard := PackedVector2Array()
		for c: Vector2 in [Vector2(0,-16),Vector2(36,-16),Vector2(36,27),Vector2(0,27)]:
			var v := g*Vector3(c.x,0,c.y)
			yard.append(Vector2(v.x,v.z))
		for s in schools.sites:
			if not Geometry2D.intersect_polygons(yard,s.poly).is_empty():
				hits += 1
				print("  ",q[0]," 压着 ",s.name)
	check(hits==0,"实验小学跟幼儿园互不压着")
	# 覆盖
	var homes := city.places.filter(func(q): return q.k in ["板楼","高层","平房"])
	var spots: Array = schools.sites.map(func(q): return Vector2(q.at.origin.x,q.at.origin.z))+[Vector2(3158,-1496)]
	var near := 0
	for h in homes:
		if spots.any(func(v): return v.distance_to(Vector2(h.x,h.z))<3000): near += 1
	check(near==homes.size(),"三公里内有能进的小学：%d/%d 处住宅"%[near,homes.size()])
	for i in schools.sites.size():
		var q: Dictionary = schools.sites[i]
		if not ui.atlas.places.has(q.name): check(false,q.name+" 地图上没有")
	# 每一所：摆过去，从马路边一路通到楼门口
	var slow := 0
	var space := campus.get_world_3d().direct_space_state as PhysicsDirectSpaceState3D
	var open := 0
	for i in schools.sites.size():
		var q: Dictionary = schools.sites[i]
		p.global_position = city.to_global(q.at*Vector3(0,0.3,4))
		city.follow(p.global_position)
		t = Time.get_ticks_msec()
		schools.settle(q.at*Vector3(0,0,-50))
		slow = maxi(slow,Time.get_ticks_msec()-t)
		await frames(3)
		var ok: bool = campus.title==q.name and ui._find_zone(campus.to_global(Vector3(0,1,-10)))==q.name
		for x: float in [-1.2,0.0,1.2]:
			for y: float in [0.4,1.5]:
				var ray := PhysicsRayQueryParameters3D.create(campus.to_global(Vector3(x,y,3)),campus.to_global(Vector3(x,y,-33)),1,[p.get_rid()])
				var hit := space.intersect_ray(ray)
				if hit:
					ok = false
					print("  ",q.name," 挡在 ",campus.to_local(hit.position)," ",hit.collider.get_path())
		# 楼里、操场上没有剩下的旧楼
		for v: Vector2 in [Vector2(0,-37),Vector2(-28,-38),Vector2(28,-38),Vector2(0,-84),Vector2(-30,-84),Vector2(30,-84),Vector2(-25,-16),Vector2(25,-16)]:
			var c: Vector3 = q.at*Vector3(v.x,0,v.y)
			if not city.neighbours(Transform3D(Basis(),c),Vector3(4,3,4)).filter(func(b): return absf((Vector2(b[0],b[1])-Vector2(c.x,c.z)).rotated(b[4]).x)<b[2] and absf((Vector2(b[0],b[1])-Vector2(c.x,c.z)).rotated(b[4]).y)<b[3]).is_empty():
				ok = false
				print("  ",q.name," 还有旧楼压着 ",v)
		if ok: open += 1
	check(open==schools.sites.size(),"%d 所的大门都通到教学楼"%open)
	print("换一所学校最长 ",slow," ms")
	# 真走一遍：大门 → 教室
	var live = campus.live
	day.hour = 9.0
	at(Vector3(0,0.2,3))
	check(await walk([Vector3(0,0,-20),Vector3(0,0,-31.7),Vector3(-24.15,0,-31.7),Vector3(-24.15,0,-34.4),Vector3(-24.3,0,-41.5)]),"从大门走到一年级（1）班后排")
	check(await walk([Vector3(-24.15,0,-34.4),Vector3(-24.15,0,-31.7),Vector3(1.4,0,-31.7),Vector3(1.4,0,-33.5)]),"从教室走回楼梯口")
	at(Vector3(0,0.2,-31.6))
	check(await walk([Vector3(0,0,-41.5)]) and me().y>3.4,"走楼梯上二楼")
	await frames(90)
	check(live.kids.size()==live._plan.size(),"学生都来了 %d 个"%live.kids.size())
	for i in 40*60:
		if live.kids.all(func(k): return k.u==k.long): break
		await physics_frame
	check(live.kids.all(func(k): return k.u==k.long and k.a.visible),"上课时学生走回教室坐好")
	# 坐下、答题、起身
	at(Vector3(-29,0.2,-36))
	await frames(12)
	check(campus.teacher.visible and campus._question.size()>0,"老师在讲课，黑板上有题")
	var seat: Vector3 = campus.seats.aisles.keys()[0]
	p.set_physics_process(true)
	campus.seats.sit(seat,PI/2)
	await frames(30)
	check(p.held,"坐下听课")
	campus.seats.stand()
	await frames(20)
	check(not p.held and me().distance_to(seat)<2.0,"随时能起身")
	p.set_physics_process(false)
	at(Vector3(-24.15,0.2,-31.7))
	var asked: int = campus._asked
	campus._answer((campus._question.answer+1)%3)
	check(campus._asked==asked,"答错了还是这道题")
	campus._answer(campus._question.answer)
	check(campus._asked==asked+1,"答对了换下一题")
	# 课间：学生出来玩
	day.hour = 9.5
	for i in 40*60:
		if live.kids.all(func(k): return k.u==0): break
		await physics_frame
	check(live.kids.all(func(k): return k.u==0),"下课了学生走到院子里")
	# 跳绳
	at(live._rope_at+Vector3(0,0.1,0))
	await frames(10)
	for i in 420:
		var turn: float = fposmod(live._rope.rotation.x,TAU)
		at(live._rope_at+Vector3(0,0.45 if turn>TAU*0.85 or turn<0.3 else 0.02,0))
		await physics_frame
	check(live._best>=3,"踩准点跳长绳，跳了 %d 个"%live._best)
	# 踢球
	at(live._ball_home+Vector3(-3,0,0))
	p.look_to(campus.global_rotation.y-PI/2,0)
	live._kick()
	var far := 0.0
	var goal := false
	for i in 420:
		await physics_frame
		far = maxf(far,live._ball.position.distance_to(live._ball_home))
		goal = goal or live._goal_wait>0
	check(far>8 and live._field.grow(0.1).has_point(Vector2(live._ball.position.x,live._ball.position.z)),"大脚踢出 %.0f 米，球没滚丢"%far)
	# 秋千
	p.set_physics_process(true)
	live._ride(0)
	var high := 0.0
	Input.action_press("ui_up") if InputMap.has_action("ui_up") else null
	for i in 240:
		live._swings[0].speed += signf(live._swings[0].speed)*0.75/60 if absf(live._swings[0].angle)<0.9 else 0.0
		await physics_frame
		high = maxf(high,absf(live._swings[0].angle))
	Input.action_release("ui_up")
	check(p.held and high>0.35,"荡秋千，荡到 %.0f 度"%rad_to_deg(high))
	live._off()
	await frames(20)
	check(not p.held,"从秋千上下来")
	p.set_physics_process(false)
	at(Vector3(-6.6,0.3,-20))
	# 旗、钟、铃
	for i in 8: live._pull()
	check(live._want()==0.0,"拉绳把旗降下来")
	for i in 8: live._pull()
	check(live._want()==1.0,"再拉绳升到顶")
	check(absf(live._hands[0].rotation.z+9.5*TAU/12)<0.05,"墙上的钟走得准")
	day.hour = 9.84
	await frames(16)
	check(live._ringing>0,"到点打上课铃")
	day.hour = 21
	await frames(20)
	check(live.kids.is_empty() and not campus.teacher.visible,"放学后学生老师都走了")
	schools.settle(Vector3.INF)
	check(schools.here==-1 and not campus.visible and schools.sites.all(func(q): return q.far.visible),"走远了换回远景")
	print("实验小学测试完成，失败 %d 项"%fails)
	quit(mini(fails,1))
