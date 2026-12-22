extends SceneTree
## 城区规划：楼离马路多远、有没有压到路、小区大门进不进得去、住处附近的配套齐不齐。
## Godot --headless --path . --script res://工具/城区规划测试.gd
var fails := 0

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	print(("通过  " if ok else "失败  ")+what)
	if not ok: fails += 1

func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	for i in 10: await physics_frame
	var ui := current_scene.get_node("界面")
	var travel: Travel = ui.travel
	var city := travel.city
	travel.arrange(true)
	travel.player.set_physics_process(false)
	var plan = load("res://工具/城区规划.gd").new()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://工具/数据/市区.json"))
	# 路按 120 米一格收好
	for r in data.roads:
		for i in r.p.size()-1:
			var a := Vector2(r.p[i][0],r.p[i][1])
			var b := Vector2(r.p[i+1][0],r.p[i+1][1])
			if a.distance_to(b)<0.05: continue
			var id: int = plan.roads.size()
			plan.roads.append([a,b,r.w/2.0,int(r.c),maxf(r.p[i][2],r.p[i+1][2])])
			for x in range(floori((minf(a.x,b.x)-60)/120),floori((maxf(a.x,b.x)+60)/120)+1):
				for y in range(floori((minf(a.y,b.y)-60)/120),floori((maxf(a.y,b.y)+60)/120)+1): plan.road_cells.get_or_add(Vector2i(x,y),[]).append(id)
	# 楼有没有盖到路上
	var bad := 0
	var total := 0
	for k in city.boxes:
		var b: PackedFloat32Array = city.boxes[k]
		for i in range(0,b.size(),7):
			if b[i+5]>0.5 or b[i+3]<1 or b[i+2]<1: continue
			total += 1
			var ux := Vector2(cos(b[i+4]),-sin(b[i+4]))
			var uz := Vector2(-ux.y,ux.x)
			for q in [Vector2(-1,-1),Vector2(0,-1),Vector2(1,-1),Vector2(1,1),Vector2(0,1),Vector2(-1,1)]:
				var near: Array = plan.near_road(Vector2(b[i],b[i+1])+ux*q.x*b[i+2]+uz*q.y*b[i+3])
				if near[0]<2.0 and plan.roads[near[1]][4]<0.5:
					bad += 1
					print("  压路 ",Vector2(b[i],b[i+1])," 半宽 ",Vector2(b[i+2],b[i+3])," 高 ",b[i+6]," 离路 ",near[0])
					break
	check(bad==0,"%d 栋楼没有压到马路或步道（压着 %d 栋）" % [total,bad])
	# 二环里的街：沿路抽样，10 米内有没有楼
	var hit := 0
	var seen := 0
	for r in plan.roads:
		if r[3]<2 or r[4]>0.5 or r[0].length()>3500 or r[0].distance_to(r[1])<60: continue
		var d: Vector2 = r[0].direction_to(r[1])
		for side: float in [-1.0,1.0]:
			var p: Vector2 = (r[0]+r[1])/2+d.orthogonal()*side*(r[2]+10)
			if plan.near_road(p)[0]<8: continue
			seen += 1
			if _inside(city,p): hit += 1
	print("二环里沿街有楼的地方占 %d%%（%d 处）" % [hit*100/maxi(seen,1),seen])
	check(hit*100/maxi(seen,1)>=60,"街两边大半有临街楼")
	# 大门：从门外走到花园，中间没有楼挡着；抽二十个小区真的走
	var estates := city.places.filter(func(p: Dictionary) -> bool: return p.k in ["板楼","高层"])
	var gated := estates.filter(func(p: Dictionary) -> bool: return p.has("gyaw"))
	print("小区 %d 个，有大门 %d 个" % [estates.size(),gated.size()])
	check(gated.size()*10>=estates.size()*8,"八成以上的小区有大门")
	var blocked := 0
	for p in gated:
		for i in 21:
			var v := Vector2(p.gx,p.gz).lerp(Vector2(p.x,p.z),i/20.0)
			if _inside(city,v):
				blocked += 1
				print("  被压 ",p.n," ",Vector2(p.gx,p.gz)," ",Vector2(p.x,p.z))
				break
	check(blocked==0,"大门到花园的路没被楼压住（%d 个被压）" % blocked)
	# 围墙有没有横在门口：从门外三米到门里六米，正中和左右两侧各查一道
	var walled := 0
	for p in gated:
		var out := Vector2(sin(p.gyaw),cos(p.gyaw))
		var hits := []
		for u: float in [-2.6,0.0,2.6]:
			for v in range(-6,4):
				for w in 4: if _inside(city,Vector2(p.gx,p.gz)+out*(v+w*0.25)+out.orthogonal()*u,0.35): hits.append(Vector2(u,v))
		if hits.is_empty(): continue
		walled += 1
		if walled<12: print("  门口有墙 ",p.n," ",p.k," ",Vector2(p.gx,p.gz)," ",hits)
	check(walled==0,"大门口没有围墙挡着（%d 个有）" % walled)
	var stuck := 0
	var player := travel.player
	var tried := 0
	for i in range(0,gated.size(),maxi(1,gated.size()/20)):
		var p: Dictionary = gated[i]
		var out := Vector3(sin(p.gyaw),0,cos(p.gyaw))
		player.global_position = city.to_global(Vector3(p.gx,0.15,p.gz)+out*3)
		city.follow(player.global_position)
		for k in 40:
			city.follow(player.global_position)
			await physics_frame
		tried += 1
		var side := Vector3(out.z,0,-out.x)
		# 从偏左的人行口进去
		var from := player.global_transform
		from.origin = city.to_global(Vector3(p.gx,0.2,p.gz)+out*3-side*2.2)
		var bump := KinematicCollision3D.new()
		if player.test_move(from,-out*14,bump):
			stuck += 1
			print("  走不进 ",p.n," ",Vector2(p.gx,p.gz)," 挡着的是 ",bump.get_collider().get_path()," ",city.to_local(bump.get_position()))
	check(stuck==0,"%d 个小区的大门都走得进去" % tried)
	# 配套
	for q in [["小学",["小学"],1300.0],["医院",["医院"],3200.0],["菜市场",["菜市场"],1300.0],["公园",["公园"],1500.0],["商场",["商场"],2600.0]]:
		var ok := 0
		var n := 0
		for i in range(0,estates.size(),7):
			var c := Vector2(estates[i].x,estates[i].z)
			if c.length()>4500: continue
			n += 1
			if not city.estates.nearest(c,q[1],q[2])[1].is_empty(): ok += 1
		check(ok*10>=n*8,"二环里外的小区 %d 米内有%s：%d/%d" % [q[2],q[0],ok,n])
	# 老存档站的地方盖了楼，要挪得出来
	var b: PackedFloat32Array = city.boxes[Vector2i(0,0)]
	var out := city.outside(Vector3(b[0],0.1,b[1]))
	check(not _inside(city,Vector2(out.x,out.z)),"落在楼里会被挪到外面")
	unload_current_scene()
	for i in 3: await process_frame
	print("城区规划测试完成，失败 %d 项" % fails)
	quit(mini(fails,1))

# 用市区自己 60 米一格的索引查，几万次也不慢
## pad 是给人留的半个身位；不给就只看楼，不看围墙
func _inside(city: City, p: Vector2, pad := 0.0) -> bool:
	var k := Vector2i((p/City.CELL).floor())
	for x in range(-2,3):
		for z in range(-2,3):
			for ref in _cell(city,k+Vector2i(x,z)):
				var b: PackedFloat32Array = city.boxes[ref[0]]
				var i: int = ref[1]
				if b[i+5]>0.5 or pad==0.0 and b[i+3]<1: continue
				var q := (p-Vector2(b[i],b[i+1])).rotated(b[i+4])
				if absf(q.x)<b[i+2]+pad and absf(q.y)<b[i+3]+pad: return true
	return false

func _cell(city: City, c: Vector2i) -> Array:
	for u in 2:
		for v in 2: city._sort(Vector2i((Vector2(c+Vector2i(u,v))*City.CELL/city.chunk).floor()))
	return city._grid.get(c,[])
