extends SceneTree
## 真的走一遍、开一遍：主场景里让人跑步、开皮卡，沿几条原来会卡住的匝道和高架从头走到尾，
## 半路停住不动就算卡住。用 --headless 运行；末尾加 -- 37 320 只走这几条路，加 原样 用没接平过的高度（测旧场景）。
const Roads := preload("res://工具/桥面.gd")
const ROUTES := [37,61,320,140,372,404,125,157,56,518,377,418,12,505,596,683,780,882,821,1329]
var failed := false
var travel: Travel

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://工具/数据/市区.json"))
	var joints := Roads.new(data.roads)
	if not "原样" in args: joints.level()
	args.erase("原样")
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	travel = current_scene.get_node("界面").travel
	travel.get_node("街上").process_mode = Node.PROCESS_MODE_DISABLED
	travel.arrange(true)
	travel.player.set_physics_process(false)
	travel.set_physics_process(false)
	var car: DriveVehicle
	for v: DriveVehicle in get_nodes_in_group("载具") if has_group("载具") else current_scene.find_children("*","DriveVehicle",true,false):
		if v.name.contains("皮卡") and travel.city.is_ancestor_of(v): car = v
	for id: int in (args.map(func(a: String) -> int: return int(a)) if args else ROUTES):
		for who in ([null,car] if car else [null]):
			var through := false
			for side: float in [0.2,0.0,-0.2]:  # 靠右不通，换到中间、左边再试
				var path := _path(joints.roads[id],side)
				if path.size()<3 or await _go(id,path,who,side):
					through = true
					break
			if not through:
				failed = true
				print("路%d 三条道都不通" % id)
	if car==null: print("没找到市区的皮卡")
	quit(1 if failed else 0)

# 这条路最长的一段高架，每两米一点。offset 是往右偏路宽的几成
func _path(r: Dictionary, offset: float) -> Array:
	var best := []
	var now := []
	for j in r.p.size()-1:
		var a := Vector2(r.p[j][0],r.p[j][1])
		var b := Vector2(r.p[j+1][0],r.p[j+1][1])
		if maxf(r.p[j][2],r.p[j+1][2])<0.3: now = []
		else:
			var n := maxi(1,ceili(a.distance_to(b)/2.0))
			var side: Vector2 = -(b-a).normalized().orthogonal()*r.w*offset
			for t in n: now.append([a.lerp(b,float(t)/n)+side,lerpf(r.p[j][2],r.p[j+1][2],float(t)/n)])
		if now.size()>best.size(): best = now
	return best.slice(3,253)  # 从桥头往里几米起步，车尾才不悬空

func _go(id: int, path: Array, car: DriveVehicle, side: float) -> bool:
	var p := travel.player
	var city := travel.city
	var at := func(k: int) -> Vector3: return city.to_global(Vector3(path[k][0].x,path[k][1]+0.35,path[k][0].y))
	var start: Vector3 = at.call(0)
	city.follow(start)
	await physics_frame
	await physics_frame
	var who: Node3D = car if car else p
	var ahead: Vector3 = at.call(2)-start
	if car:
		car.global_transform = Transform3D(Basis(Vector3.UP,-atan2(ahead.z,ahead.x)),start)
		car.mount(p,false)
	else:
		p.global_position = start
		p.velocity = Vector3.ZERO
	var next := 1
	var idle := 0
	var lowest := INF
	for frame in 9000:
		var target: Vector3 = at.call(next)
		var d := target-who.global_position
		d.y = 0
		while next<path.size()-1 and d.length()<4.0:
			next += 1
			idle = 0
			target = at.call(next)
			d = target-who.global_position
			d.y = 0
		if next>=path.size()-1: break
		idle += 1
		if idle>240: break
		lowest = minf(lowest,who.global_position.y-target.y)
		if car:
			var turn := wrapf(-atan2(d.z,d.x)-car.global_rotation.y,-PI,PI)
			p._ride_move(1.0 if car.speed<9 else 0.0,clampf(-turn*3,-1,1),false,1.0/60)
		else:
			p.look_to(atan2(-d.x,-d.z),0)
			p.step_move(1,0,0,true,1.0/60)
		if frame%30==0:
			city.follow(who.global_position)
			await physics_frame
	var ok := next>=path.size()-1
	print("路%d %s%s 走了 %d / %d 米 %s" % [id,"开车" if car else "跑步",{0.2:"靠右",0.0:"居中",-0.2:"靠左"}[side],next*2,path.size()*2,"走通" if ok else "卡在 %s" % city.to_local(who.global_position).snappedf(0.1)])
	if not ok: _why(who,(at.call(next)-who.global_position) as Vector3)
	if car: car.release()
	return ok

# 卡住了，说说前面挡着的是什么
func _why(who: Node3D, way: Vector3) -> void:
	way.y = 0
	var ball := SphereShape3D.new()
	ball.radius = 0.9
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = ball
	ask.exclude = [who.get_rid()]
	for far: float in [0.8,2.4]:
		ask.transform = Transform3D(Basis.IDENTITY,who.global_position+way.normalized()*far+Vector3.UP*1.2)
		for h in root.world_3d.direct_space_state.intersect_shape(ask,4):
			var o: CollisionObject3D = h.collider
			var shape: Node = o.shape_owner_get_owner(o.shape_find_owner(h.shape))
			print("    前面 %.1f 米：%s %s %s" % [far,o.get_path(),shape.name,travel.city.to_local(shape.global_position).snappedf(0.1)])
