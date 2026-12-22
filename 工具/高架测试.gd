extends SceneTree
## 高架能不能一路走通：拿一个车大小的盒子，沿每条高架和匝道的左、中、右车道一步步扫过去，
## 撞上护栏、桥墩、别的桥板都算卡住；桥面缺了一块、桥外侧少了护栏也算错。用 --headless 运行。
##   godot --path . --headless --script res://工具/高架测试.gd
## 末尾加 -- 0/4 只扫四份里的第 0 份，四份可以同时跑。
const DATA := "res://工具/数据/市区.json"
const STEP := 3.0

var data: Dictionary
var city: Node3D
var space: PhysicsDirectSpaceState3D
var blocked := []

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func run() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	if not "原样" in OS.get_cmdline_user_args():
		var joints := preload("res://工具/桥面.gd").new(data.roads)
		joints.level()
		data.roads = joints.roads
	city = load("res://场景/市区.scn").instantiate()
	var boxes: Dictionary = city.boxes
	# 只要烘焙好的碰撞，不搭街区。地面另放一层，好单独量地高
	var solid := city.get_node("碰撞")
	var land := StaticBody3D.new()
	land.collision_layer = 2
	for c in solid.get_children():
		c.owner = null
		if String(c.name).begins_with("起伏"): c.reparent(land,false)
	solid.owner = null
	city.remove_child(solid)
	root.add_child(solid)
	root.add_child(land)
	city.free()
	var near := {}  # 只装高架附近的，几万栋全装太慢
	for r in data.roads:
		for j in r.p.size()-1:
			if maxf(r.p[j][2],r.p[j+1][2])<0.3: continue
			var a := Vector2(r.p[j][0],r.p[j][1])
			var b := Vector2(r.p[j+1][0],r.p[j+1][1])
			var n := maxi(1,ceili(a.distance_to(b)/50.0))
			for t in n+1:
				var c := Vector2i((a.lerp(b,float(t)/n)/100.0).floor())
				for x in 3:
					for y in 3: near[c+Vector2i(x-1,y-1)] = true
	var piers := Node3D.new()
	for k in boxes:
		var b: PackedFloat32Array = boxes[k]
		var body := StaticBody3D.new()  # 一片一个，全塞进一个的话退出要两分钟
		body.name = "楼和桥墩"
		for i in range(0,b.size(),7):
			if not near.has(Vector2i(floori(b[i]/100.0),floori(b[i+1]/100.0))): continue
			var s := BoxShape3D.new()
			s.size = Vector3(b[i+2]*2,b[i+6]-b[i+5],b[i+3]*2)
			var id := body.create_shape_owner(body)
			body.shape_owner_add_shape(id,s)
			body.shape_owner_set_transform(id,Transform3D(Basis(Vector3.UP,b[i+4]),Vector3(b[i],(b[i+5]+b[i+6])/2,b[i+1])))
		piers.add_child(body)
	root.add_child(piers)
	await physics_frame
	await physics_frame
	print("装好 %d 秒" % (Time.get_ticks_msec()/1000))
	space = root.world_3d.direct_space_state
	var probe := BoxShape3D.new()
	probe.size = Vector3(1.8,1.1,STEP)
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = probe
	ask.collision_mask = 1
	var args := OS.get_cmdline_user_args()
	var part := [0,1] if args.is_empty() else [int(args[0].get_slice("/",0)),int(args[0].get_slice("/",1))]
	var steps := 0
	var holes := []
	var shut := []  # 整幅路几条车道全堵死
	var kinds := {}
	for i in data.roads.size():
		if i%part[1]!=part[0]: continue
		var r: Dictionary = data.roads[i]
		for j in r.p.size()-1:
			var a := Vector2(r.p[j][0],r.p[j][1])
			var b := Vector2(r.p[j+1][0],r.p[j+1][1])
			var l := a.distance_to(b)
			if l<0.05: continue
			var d := (b-a)/l
			var n := Vector2(-d.y,d.x)
			for t in ceili(l/STEP):
				var f := minf((t+0.5)*STEP,l)/l
				var up := lerpf(r.p[j][2],r.p[j+1][2],f)
				if maxf(r.p[j][2],r.p[j+1][2])<0.3: continue
				var c := a.lerp(b,f)
				var land_at := _ground(c)
				var stuck := 0
				var lanes := 1 if r.w<6 else 3
				for lane: float in ([0.0] if r.w<6 else [-0.5,0.0,0.5]):
					var q: Vector2 = c+n*lane*(r.w/2-1.6)
					steps += 1
					var y := _floor(q,up+land_at)
					if is_nan(y):
						if up>0.5: holes.append([i,j,q,up])
						y = up+land_at
					# 盒子跟着坡面斜过来，不然上坡时头会扎进路面
					var ahead := _floor(q+d*1.2,y)
					var behind := _floor(q-d*1.2,y)
					var slope := 0.0 if is_nan(ahead) or is_nan(behind) else atan((ahead-behind)/2.4)
					ask.transform = Transform3D(Basis(Vector3.UP,-d.angle()-PI/2)*Basis(Vector3.RIGHT,slope),Vector3(q.x,y+0.95/cos(slope),q.y))
					var hit := space.intersect_shape(ask,4)
					if hit: stuck += 1
					for h in hit:
						var kind := _kind(h)
						kinds[kind] = kinds.get(kind,0)+1
						blocked.append([i,j,q,up,lane,kind])
				if stuck==lanes: shut.append([i,j,c,up])
	print("用了 %d 秒" % (Time.get_ticks_msec()/1000))
	print("扫了 %d 步，卡住 %d 处，缺桥面 %d 处 %s" % [steps,blocked.size(),holes.size(),kinds])
	var cracks := _cracks(part)
	print("接头裂缝 %d 处 %s" % [cracks.size(),cracks.slice(0,20)])
	var roads := {}
	for q: Array in blocked: roads.get_or_add(q[0],[]).append(q)
	print("整幅堵死 %d 处 %s" % [shut.size(),shut.slice(0,20)])
	print("缺桥面 ",holes.slice(0,12))
	print("有卡点的路 %d 条" % roads.size())
	for id in roads.keys().slice(0,40):
		var q: Array = roads[id][0]
		print("  路%d 第%d段 (%.1f, %.1f) 高%.1f 车道%.1f %s 共%d" % [id,q[1],q[2].x,q[2].y,q[3],q[4],q[5],roads[id].size()])
	quit(1 if blocked.size()+holes.size()+cracks.size()>0 else 0)

# 每个拐弯的接头，从一边到另一边细细探一遍：裂开一道缝，车轮就会掉下去
func _cracks(part: Array) -> Array:
	var out := []
	for i in data.roads.size():
		if i%part[1]!=part[0]: continue
		var r: Dictionary = data.roads[i]
		for j in range(1,r.p.size()-1):
			if minf(r.p[j-1][2],minf(r.p[j][2],r.p[j+1][2]))<1.0: continue
			var c := Vector2(r.p[j][0],r.p[j][1])
			var u := (c-Vector2(r.p[j-1][0],r.p[j-1][1])).normalized()
			var v := (Vector2(r.p[j+1][0],r.p[j+1][1])-c).normalized()
			if u.dot(v)>0.99999: continue
			var d := (u+v).normalized()
			var y: float = r.p[j][2]+_ground(c)
			var open := 0
			for k in range(-9,10):
				for s in range(-4,5):
					var q: Vector2 = c+d.orthogonal()*(r.w/2.0-0.2)*k/9.0+d*s*0.05
					if is_nan(_floor(q,y)): open += 1
			if open>0: out.append([i,j,c,open])
	return out

# 桥面在多高。正好打在两块三角形的接缝上会漏过去，落空或者打到桥板底面，挪一点再试
func _floor(p: Vector2, guess: float) -> float:
	var best := NAN
	for off: Vector2 in [Vector2.ZERO,Vector2(0.17,0.11),Vector2(-0.13,0.19)]:
		var q := p+off
		var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(q.x,guess+2.5,q.y),Vector3(q.x,guess-1.5,q.y),1))
		if not r: continue
		if is_nan(best) or r.position.y>best: best = r.position.y
		if best>guess-0.8: break
	return best

func _ground(p: Vector2) -> float:
	var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x,900,p.y),Vector3(p.x,-1,p.y),2))
	return maxf(0.0,r.position.y) if r else 0.0

func _kind(h: Dictionary) -> String:
	var o: Object = h.collider
	if o.name.begins_with("楼和桥墩") or String(o.name).contains("StaticBody"): return "桥墩或楼"
	return String((o.shape_owner_get_owner(o.shape_find_owner(h.shape)) as Node).name).left(2)
