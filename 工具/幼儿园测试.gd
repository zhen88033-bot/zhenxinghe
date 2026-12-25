extends SceneTree
## 全市的幼儿园：位置压没压着别的、每个小区多远有一所，挑几所走进去，把能玩的都玩一遍。
##   godot --headless --path . --script res://工具/幼儿园测试.gd [-- 园名 …]
## APPDATA 要指到 .godot/test/ 下的空目录。

var failed := false
var travel: Travel
var city: City
const Sites := preload("res://脚本/幼儿园选址.gd")
const Art := preload("res://脚本/幼儿园造型.gd")

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	print("  ✓ " if ok else "  ✗ ",message)
	if not ok:
		failed = true
		push_error(message)

func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		print("APPDATA 没有指到 .godot/test/")
		quit(2)
		return
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	travel = current_scene.get_node("远行")
	city = travel.city
	travel.arrange(true)
	travel.day_night.running = false
	travel.day_night.date = 20600   # 平常的星期三
	travel.day_night.preview = 2
	_plots()
	_reach()
	var names := OS.get_cmdline_user_args()
	if names.is_empty(): names = PackedStringArray(["青松幼儿园","蒲公英幼儿园",Sites.LIST[-1][0]])
	for n in names: await _visit(n)
	await _main()
	print("幼儿园测试 ","FAIL" if failed else "PASS")
	unload_current_scene()
	quit(int(failed))

## 园子底下不能有楼、围墙、别处的大门和车位
func _plots() -> void:
	var gone := []
	var hit := []
	for q: Array in Sites.LIST:
		var back: Transform3D = (load("res://脚本/幼儿园.gd").site(q) as Transform3D).affine_inverse()
		var inside := func(x: float, z: float, grow := 0.0) -> bool:
			var p := back*Vector3(x,0,z)
			return p.x>-grow and p.x<36+grow and p.z>-16-grow and p.z<27+grow
		for x in range(-1,2):
			for z in range(-1,2):
				var b: PackedFloat32Array = city.boxes.get(Vector2i(floori(q[1]/city.chunk)+x,floori(q[2]/city.chunk)+z),PackedFloat32Array())
				for i in range(0,b.size(),7):
					if b[i+2]<=0:
						if inside.call(b[i],b[i+1]) and not q[0]==Sites.OLD: gone.append(q[0])
						continue
					var u := Vector3(cos(b[i+4]),0,-sin(b[i+4]))
					var v := Vector3(sin(b[i+4]),0,cos(b[i+4]))
					for s in range(-8,9):
						for k: float in [-1.0,1.0]:
							var p: Vector3 = Vector3(b[i],0,b[i+1])+u*b[i+2]*s/8.0+v*b[i+3]*k
							if inside.call(p.x,p.z) and not q[0] in hit: hit.append(q[0])
		for p: Dictionary in city.places:
			if p.n==q[0]: continue
			if p.has("gx") and inside.call(p.gx,p.gz,2.0): hit.append(q[0]+" 压着大门 "+p.n)
			var park: PackedFloat32Array = p.get("park",PackedFloat32Array())
			for i in range(0,park.size(),2): if inside.call(park[i],park[i+1],2.5): hit.append(q[0]+" 压着车位")
	check(gone.is_empty(),"没拆掉别处的楼 %s" % [gone])
	check(hit.is_empty(),"%d 所都没压着东西 %s" % [Sites.LIST.size(),hit])

func _reach() -> void:
	var at := []
	for p: Dictionary in city.places: if p.k=="幼儿园": at.append(Vector2(p.x,p.z))
	check(at.size()==Sites.LIST.size()+1,"全市一共 %d 所" % at.size())
	var far := []
	for p: Dictionary in city.places:
		if not p.k in ["板楼","高层","平房"]: continue
		var best := INF
		for q: Vector2 in at: best = minf(best,q.distance_to(Vector2(p.x,p.z)))
		far.append(best)
	far.sort()
	check(far[-1]<Sites.REACH,"%d 个小区到最近一所：一半在 %d 米内，九成五在 %d 米内，最远 %d 米" % [far.size(),far[far.size()/2],far[int(far.size()*0.95)],far[-1]])
	var graph := {}
	var Net := preload("res://资源/地图.res")
	var pts: PackedVector2Array = Net.get_meta("points")
	var edges: PackedInt32Array = Net.get_meta("edges")
	var o := Vector2(travel._city_at.x,travel._city_at.z)
	for i in range(0,edges.size(),2):
		var a := pts[edges[i]]-o
		graph.get_or_add(Vector2i((a/100).floor()),[]).append([a,pts[edges[i+1]]-o])
	var lost := []
	for q: Array in Sites.LIST:
		if q[0]==Sites.OLD: continue   # 开在小区里头，门前是小区路
		var g := Vector2(q[1],q[2])
		var best := INF
		for x in range(-1,2): for y in range(-1,2):
			for e in graph.get(Vector2i((g/100).floor())+Vector2i(x,y),[]): best = minf(best,g.distance_to(Geometry2D.get_closest_point_to_segment(g,e[0],e[1])))
		if best>30: lost.append([q[0],best])
	check(lost.is_empty(),"园门都挨着马路 %s" % [lost])

func _visit(title: String) -> void:
	print(title)
	var q: Array = Sites.LIST.filter(func(v): return v[0]==title)[0]
	var at: Transform3D = load("res://脚本/幼儿园.gd").site(q)
	travel.day_night.hour = 15.5
	await travel.go(true,city,title)
	travel.player.global_position = city.to_global(at*Vector3(-4,0.3,0))
	travel._surround(true)
	var g
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec()-t<9000:
		await physics_frame
		var root_: Node = city.estates.get_node_or_null(title)
		g = root_.get_node_or_null(title) if root_ else null
		if g and g.done: break
	check(g!=null and g.done,"走近了就搭好，%d 毫秒" % (Time.get_ticks_msec()-t))
	if not g or not g.done: return
	_weeds(g)
	await _garden(g)
	travel.player.global_position = city.to_global(at*Vector3(-700,0.5,0))
	for i in 30: await physics_frame
	check(not is_instance_valid(g) or g.is_queued_for_deletion(),"走远了收起来")

## 旁边公园的野草不能从地砖里冒出来。不开窗口时读不到每丛草的位置，就数整块都落在园里的那几格
func _weeds(g: Node3D) -> void:
	var meadow: Node3D = travel.wild.get_node("草甸")
	var o := meadow.to_local(g.to_global(Vector3(18,0,5.5)))
	var yard := Rect2(0,-16,36,43)
	var inside := 0
	var tiles := 0
	for x in range(-2,3):
		for z in range(-2,3):
			var key := Vector2i(floori(o.x/meadow.SIZE)+x,floori(o.z/meadow.SIZE)+z)
			var whole := true
			for e: Vector2i in [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.ONE,Vector2i.DOWN]:
				var c: Vector2 = Vector2(key+e)*meadow.SIZE
				var q := g.to_local(meadow.to_global(Vector3(c.x,0,c.y)))
				if not yard.has_point(Vector2(q.x,q.z)): whole = false
			if not whole: continue
			tiles += 1
			var tile: Node3D = meadow._grow(key)
			if not tile: continue
			for m: MultiMeshInstance3D in tile.get_children(): inside += m.multimesh.instance_count
			tile.free()
	check(inside==0,"园里没有野草（查了 %d 格，%d 丛）" % [tiles,inside])

func _main() -> void:
	print("星河幼儿园")
	var g = city.get_node("星河幼儿园")
	travel.player.global_position = g.to_global(Vector3(-4,0.3,0))
	travel._surround(true)
	for i in 400:
		await physics_frame
		if g.done: break
	check(g.done,"搭好了")
	await _garden(g)

func _garden(g) -> void:
	var player := travel.player
	check(current_scene.get_node("界面")._find_zone(g.to_global(Vector3(18,1,20)))==g.title,"南边也报园名")
	var t := Time.get_ticks_msec()
	while g.daily._spawned<15 and Time.get_ticks_msec()-t<9000: await process_frame
	check(g.daily._spawned==15 and g.daily.what=="户外","小朋友和老师都来了，正在%s" % g.daily.what)
	# 用身子从马路边一路走到三间活动室、秋千边、菜地
	var space: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
	var body := CapsuleShape3D.new()
	body.radius = 0.28
	body.height = 1.5
	for goal: Vector3 in [Vector3(8,0,-7.8),Vector3(18,0,-7.8),Vector3(28,0,-7.8),Vector3(5.3,0,17.6),Vector3(28.2,0,21.4),Vector3(20.4,0,23.4),Vector3(30.55,0,18.3),Vector3(29,0,9)]:
		var bad := []
		var last := Vector3(-5.5,0,0)
		for p: Vector3 in [Vector3(0.3,0,0)]+g.way(Vector3(0.3,0,0),goal):
			var n := maxi(1,ceili(last.distance_to(p)/0.25))
			for i in n:
				var query := PhysicsShapeQueryParameters3D.new()
				query.shape = body
				var o := last.lerp(p,float(i)/n)
				query.transform = Transform3D(Basis.IDENTITY,g.to_global(Vector3(o.x,1.12,o.z)))
				query.collision_mask = 1
				query.exclude = [player.get_rid()]
				if not space.intersect_shape(query,1).is_empty(): bad.append(o.snapped(Vector3.ONE*0.1))
			last = p
		check(bad.is_empty(),"从门外走得到 %s %s" % [goal,bad.slice(0,4)])
	# 小朋友都不该站在东西里
	for i in 90: await process_frame
	var stuck := []
	for k in g.daily.kids:
		if g.daily._busy(k): continue
		var p: Vector3 = k.a.position
		if p.x<0 or p.x>36 or p.z<-16 or p.z>27: stuck.append(p)
	check(stuck.is_empty(),"小朋友都在院里 %s" % [stuck])
	# 每个座位坐一坐
	var toys = g.toys
	for kind: String in ["秋千","跷跷板","摇摇乐","转椅"]:
		var seat = null
		for i in 900:
			for s in toys.seats: if s.kind==kind and not s.guest: seat = s
			if seat: break
			await physics_frame
		if not seat:
			check(false,kind+"一直没空位")
			continue
		seat.spot.use()
		check(player.held and toys.mine==seat,"坐上"+kind)
		var moved := 0.0
		var first: Transform3D = seat.holder.transform
		player.touch_keys[KEY_W] = 1.0
		for i in 240:
			await physics_frame
			moved = maxf(moved,first.basis.x.distance_to(seat.holder.transform.basis.x)+first.basis.y.distance_to(seat.holder.transform.basis.y))
		player.touch_keys.erase(KEY_W)
		check(moved>0.08 or kind=="跷跷板","%s动了 %.2f" % [kind,moved])
		if kind=="跷跷板":
			for i in 1500:
				await physics_frame
				if toys.seats.any(func(s): return s.kind==kind and s!=seat and s.guest): break
			check(toys.seats.any(func(s): return s.kind==kind and s!=seat and s.guest),"有小朋友来坐另一头")
			var low := 1.0
			var high := -1.0
			player.touch_keys[KEY_W] = 1.0
			for i in 420:
				await physics_frame
				low = minf(low,toys._tilt)
				high = maxf(high,toys._tilt)
			player.touch_keys.erase(KEY_W)
			check(high-low>0.4,"一上一下，摆了 %.2f" % (high-low))
		toys.leave()
		for i in 12: await physics_frame
		check(not player.held and toys.mine==null,"下来了")
		var here: Vector3 = g.to_local(player.global_position)
		check(Vector2(here.x-seat.step.x,here.z-seat.step.z).length()<0.6 and absf(here.y)<0.4,"落在旁边的地上 %s" % here.snapped(Vector3.ONE*0.01))
	# 滑梯、浇菜、摸兔子、说话
	if not g.storied():
		toys.slide()
		for i in 110: await physics_frame
		var foot: Vector3 = g.to_local(player.global_position)
		check(not player.held and foot.x<21 and foot.y<0.5,"滑到底 %s" % foot.snapped(Vector3.ONE*0.01))
	var tall: float = toys._crops[1].scale.y
	toys.water(1)
	for i in 260: await physics_frame
	await create_timer(1.2).timeout
	check(toys._crops[1].scale.y>tall+0.1 and toys._pour<0,"浇了水，苗长高了")
	toys._pet(0)
	g.daily._chat(g.daily.kids[0])
	g.daily._teacher(g.daily.grown[0])
	# 一天里各个钟点都摆一遍
	for h in [7.2,7.8,8.6,10.2,11.5,13.0,15.0,16.4,18.0]:
		travel.day_night.hour = h
		for i in 3: await process_frame
		var seen: int = g.daily.kids.filter(func(k): return k.a.visible).size()
		check((seen>0)==(h<17),"%.1f 点 %s，%d 个小朋友" % [h,g.daily.what if g.daily.what else "没人",seen])
	travel.day_night.hour = 13.0
	g.daily.clear()
	t = Time.get_ticks_msec()
	while g.daily._spawned<10 and Time.get_ticks_msec()-t<6000: await process_frame
	await process_frame
	var beds: Array = g.daily.kids.filter(func(k): return k.a.position.y>0.5)
	check(beds.size()==10,"午睡都躺在小床上 %d" % beds.size())
	travel.day_night.hour = 15.5
