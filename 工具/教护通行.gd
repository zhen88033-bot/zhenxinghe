extends RefCounted
## 从实际室内门缝出发，以成年默认胶囊（直径0.5，高1.75）在现有静态家具间搜索可达站位。
## 每个边的中点也校验胶囊，且必须从站位打到实体互动层，不允许穿墙。
const CELL := .10

static func _point(u: Node3D,origin: Vector2,cell: Vector2i) -> Vector3:
	var q:=origin+Vector2(cell)*CELL
	return u.to_global(Vector3(q.x,0,q.y))

static func _clear(space: PhysicsDirectSpaceState3D,shape: CapsuleShape3D,p: Player,at: Vector3) -> bool:
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=shape
	query.transform=Transform3D(Basis.IDENTITY,at+Vector3.UP*.915)
	query.collision_mask=1
	query.exclude=[p.get_rid()]
	return space.intersect_shape(query,1).is_empty()

static func spots_reachable(u: Node3D,p: Player) -> Array[bool]:
	var care:bool=u.care
	var origin:=Vector2(-2.5,-9.5) if care else Vector2(-4.6,-10.3)
	var ext:=Vector2i(51,82) if care else Vector2i(93,101)
	# 小学原室内双门，分别允许从走廊进入；保留两扇门和狭窄的课桌间行走路径。
	var doors:=[Vector2(0,-1.45)] if care else [Vector2(-3.85,-.43),Vector2(3.85,-.43)]
	var space:=p.get_world_3d().direct_space_state
	var shape:=CapsuleShape3D.new()
	shape.radius=.25
	shape.height=1.75
	var queue:Array[Vector2i]=[]
	var seen:Dictionary={}
	for x in ext.x:
		for y in ext.y:
			var cell:=Vector2i(x,y)
			if not doors.any(func(door:Vector2): return (origin+Vector2(cell)*CELL).distance_to(door)<=.42): continue
			if not _clear(space,shape,p,_point(u,origin,cell)): continue
			queue.append(cell)
			seen[cell]=true
	var index:=0
	var blocked:Dictionary={}
	while index<queue.size():
		var cell:=queue[index]
		index+=1
		var at:=_point(u,origin,cell)
		for step:Vector2i in [Vector2i.RIGHT,Vector2i.LEFT,Vector2i.UP,Vector2i.DOWN]:
			var n:=cell+step
			if n.x<0 or n.y<0 or n.x>=ext.x or n.y>=ext.y or seen.has(n) or blocked.has(n): continue
			var next:=_point(u,origin,n)
			if not _clear(space,shape,p,next):
				blocked[n]=true
				continue
			if not _clear(space,shape,p,at.lerp(next,.5)): continue
			seen[n]=true
			queue.append(n)
	var result:Array[bool]=[]
	for i in u.pieces.size():
		var spot:StaticBody3D=u.pieces[i]
		var target:=spot.to_global(spot.get_child(0).position)
		var reached:=false
		for cell in queue:
			var from:=_point(u,origin,cell)+Vector3.UP*1.60
			if from.distance_to(target)>2.7: continue
			var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(from,target,3,[p.get_rid()]))
			if hit.get("collider")==spot:
				reached=true
				break
		result.append(reached)
	if result.has(false): print("通行检查 ",u.name," 门洞可达格 ",queue.size()," 目标 ",result)
	return result
