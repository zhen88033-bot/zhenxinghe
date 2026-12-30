extends SceneTree
const Saves := preload("res://脚本/存档.gd")
var failed := false
var travel: Travel
var life
var flow

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool, title: String) -> void:
	print(title," ",ok)
	if not ok:
		failed = true
		push_error(title)

func visit(site: String, hour: float, seconds := 1.0) -> void:
	travel.day_night.hour = hour
	travel.player.global_position = life.sites[site].origin-travel.origin()
	life.seconds = seconds
	flow._physics_process(0.0)
	# 实体逐批入场，时钟和玩家位置保持不变。
	for i in ceili(float(life.actor_limit)/life.spawn_budget): life.tick(0,travel.where(),true)

func count(action: String) -> int:
	var n := 0
	for person in life.residents:
		if person.visible and person.activity == action: n += 1
	return n

func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		quit(2)
		return
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	travel = current_scene.get_node("界面").travel
	flow = travel.get_node("街上")
	life = flow.neighborhood
	travel.day_night.running = false
	travel.arrange(true)
	check(_crossing_covers(),"斑马线横跨双向车道")
	travel.day_night.date = travel.day_night.day_of(2026,9,7)
	for row in [["星河中学","许晴",16.85],["星河高级中学","孟晴",17.4],["星河大学北门","苏晴",16.65],["星河小学","林晴",15.82]]:
		var school: String = row[0]
		visit(school,7.5)
		var student = life.get_node(row[1])
		check(count("上学")==6 and count("看门")==1,school+" 进校")
		visit(school,7.1)
		var before: Vector3 = student.position
		visit(school,7.14)
		var step: Vector3 = student.position-before
		if school!="星河大学北门":
			visit(school,8.25)
			var seat: Vector3 = student.position
			check(count("上课")==6 and count("讲课")==1 and student.seated and student.subject!="" and student.limbs[1].rotation.x>1.4,school+" 课堂")
			visit(school,8.8)
			check(count("课间")==6 and not student.seated,school+" 课间起身")
			visit(school,14.25)
			check(student.position.is_equal_approx(seat) and student.activity=="上课",school+" 下午回到原位")
		visit(school,row[2]+.3)
		check(count("放学")==6,school+" 错峰放学")
		var finish: float = 18 if school=="星河大学北门" else row[2]+.75
		visit(school,finish-.06)
		before = student.position
		visit(school,finish-.02)
		check(step.dot(student.position-before)<0,school+" 放学反向")
		if school!="星河大学北门":
			var clear := true
			for pupil in life.roster:
				for event in pupil.schedule:
					if event.site!=school or event.action!="上学": continue
					var path: PackedVector3Array = event.points
					for k in range(1,path.size()):
						var from: Vector3 = life.sites[school]*path[k-1]-travel.origin()+Vector3.UP*1.05
						var to: Vector3 = life.sites[school]*path[k]-travel.origin()+Vector3.UP*1.05
						var query := PhysicsRayQueryParameters3D.create(from,to,1,[travel.player.get_rid()])
						var hit := travel.player.get_world_3d().direct_space_state.intersect_ray(query)
						if not hit.is_empty():
							print(school," 路线 ",k," ",hit.collider.get_path()," ",hit.position)
							clear = false
			check(clear,school+" 进教室不穿墙")
	visit("星华广场",6.8)
	check(count("散步")==6,"老人早起散步")
	visit("星华广场",10)
	check(count("办公")==6,"工作日到岗")
	travel.day_night.date += 5
	visit("星华广场",10.5)
	check(count("办公")==0 and count("跑步")==30,"周六休息")
	visit("星河小学",9)
	check(count("上课")==0,"周末停课")
	travel.day_night.date = travel.day_night.day_of(2026,7,15)
	visit("星河中学",9)
	check(count("上课")==0,"暑假停课")
	travel.day_night.date = travel.day_night.day_of(2026,9,7)
	visit("附属医院",10)
	check(count("出诊")==1,"医生")
	visit("城市的家",9)
	check(count("派件")==1,"快递")
	visit("星华广场",8)
	check(count("上班")==6 and count("清扫")==1,"早高峰")
	var worker = life.get_node("郑秋")
	travel.player.global_position = worker.global_position + Vector3.RIGHT
	worker.use()
	worker.use()
	var records: Dictionary = travel.player.life.data.neighbors
	check(records["郑秋"].score==1,"连续招呼不刷好感")
	visit("星华广场",12)
	check(count("吃午饭")==6 and count("送餐")==1 and count("上班")==0,"午饭")
	travel.player.global_position = worker.global_position + Vector3.RIGHT
	worker.last_chat -= 5000
	worker.use()
	check(records["郑秋"].score==2 and records["郑秋"].action=="吃午饭","记住上次相遇")
	check(Saves.save_game(current_scene,travel.dream,travel),"存档")
	records.clear()
	Saves.restore(current_scene,travel.dream,travel)
	check(travel.player.life.data.neighbors.get("郑秋",{}).get("score")==2,"读回好感")
	visit("星华广场",20)
	check(count("广场舞")==6 and count("逛街")==5 and count("买夜宵")==3 and life.stalls[2].visible,"夜市")
	var dancer = life.get_node("韩姨")
	travel.player.global_position = dancer.global_position+dancer.global_basis.z*1.9
	travel.player.look_to(dancer.global_rotation.y,-0.14)
	await physics_frame
	await physics_frame
	travel.player._find_target()
	check(travel.player.target == dancer,"互动射线")
	visit("广场公交站",8,4)
	check(count("等公交")==3 and count("等红灯")==2 and not life.stop_cars,"等车等灯")
	var car := Node3D.new()
	flow.add_child(car)
	car.transform = life.road.transform*Transform3D(Basis.IDENTITY,Vector3(2,0,12))
	check(is_inf(life.stop_distance(car)),"车辆通行")
	visit("广场公交站",8,12)
	check(count("过马路")==2 and is_finite(life.stop_distance(car)),"停车让行")
	car.transform = life.road.transform*Transform3D(Basis(Vector3.UP,PI),Vector3(-7,0,-12))
	check(is_finite(life.stop_distance(car)),"对向车道同样停车")
	var walker = life.get_node("徐青")
	var old_pos: Vector3 = walker.position
	life.tick(0.5,travel.where(),true)
	check((walker.position-old_pos).dot(-walker.basis.z)>0.7,"绿灯向前走")
	visit("广场公交站",8,12+13+(life.half*2+1.2)/1.48)
	old_pos = walker.position
	life.tick(0.5,travel.where(),true)
	check((walker.position-old_pos).dot(-walker.basis.z)>0.7,"返程朝向")
	car.free()
	visit("星华广场",23.5)
	check(not life.stalls[0].visible and count("广场舞")==0,"收摊")
	visit("城市的家",18.15)
	check(count("回家")>0,"居民到家")
	life.tick(0,travel.where(),false)
	for person in life.residents:
		if person.visible or person.collision_layer: failed = true
	unload_current_scene()
	await create_timer(0.5).timeout
	quit(int(failed))

## 斑马线两端要盖住旁边每一幅平行车道的外沿，至少两幅（双向）。不写死宽度，广场挪位后也适用。
func _crossing_covers() -> bool:
	var road: Node3D = life.road
	var c := Vector2(road.position.x,road.position.z)
	var axis := Vector2(road.basis.z.x,road.basis.z.z)
	var across := Vector2(road.basis.x.x,road.basis.x.z)
	var sides := {}
	for i in flow.net.widths.size():
		if flow.levels[i].abs().length()>0.4: continue
		var a: Vector2 = flow._start(i*2)
		var b: Vector2 = flow._start(i*2+1)
		if absf(a.direction_to(b).dot(axis))<0.98: continue
		var offset := Geometry2D.get_closest_point_to_segment(c,a,b)-c
		if absf(offset.dot(axis))>1 or offset.length()>30: continue
		var side := offset.dot(across)
		if absf(side)+flow.net.widths[i]*0.5>life.half+0.5: return false
		sides[signf(side) if absf(side)>1 else 0.0] = true
	return life.half>3 and life.half<25 and (sides.size()>=2 or sides.has(0.0))
