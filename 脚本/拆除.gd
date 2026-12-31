extends Node3D
## 所有坐标以市区为准，原点平移不影响破口。批量楼只在第一次受击时脱离原批次。
const Machine := preload("res://脚本/拆楼车.gd")
const Interior := preload("res://脚本/沿街内景.gd")
const Tiles := preload("res://脚本/分块.gd")
var city: City
var damaged := {}
var history := {}
var masonry: Mesh
var special_hits := {}
var removed := {}
var probe := SphereShape3D.new()

func setup(parent: City) -> void:
	city = parent
	name = "拆除作业"
	city.add_child(self)
	var plaza: Node3D = city.get_node("星华广场实景")
	for ball in [true,false]:
		var vehicle := Machine.new()
		vehicle.setup(ball,strike)
		vehicle.transform = plaza.transform.translated_local(Vector3(-29,0.17,30 if ball else 40)).rotated_local(Vector3.UP,PI)
		city.add_child(vehicle)
		vehicle.park(vehicle.transform)

func strike(world: Vector3,ball: bool) -> bool:
	var p := city.to_local(world)
	var reach := 0.95 if ball else 0.42
	var best := reach
	var target := Vector2.INF
	var near = city._details
	var c: Vector2i = near._cell_of(p)
	for x in range(c.x-2,c.x+3):
		for z in range(c.y-2,c.y+3):
			for item in near.cells.get(Vector2i(x,z),[]):
				if item[0] not in ["楼","平房"]: continue
				var t: Transform3D = item[1]
				var size := t.basis.get_scale()
				var q := t.orthonormalized().inverse()*p-Vector3.UP*size.y/2
				var gap := (q.abs()-size/2).max(Vector3.ZERO).length()
				if gap>best: continue
				best = gap
				target = Vector2(t.origin.x,t.origin.z)
	for at: Vector2 in damaged:
		var record: Dictionary = damaged[at]
		if record.down or at.distance_squared_to(Vector2(p.x,p.z))>160*160: continue
		for item in record.items:
			var t: Transform3D = item[1]
			var size := t.basis.get_scale()
			var q := t.orthonormalized().inverse()*p-Vector3.UP*size.y/2
			var gap := (q.abs()-size/2).max(Vector3.ZERO).length()
			if gap<=best:
				best = gap
				target = at
	if target!=Vector2.INF and (damaged.has(target) or _detach(target)):
		var record: Dictionary = damaged[target]
		var hits: Array = history.get_or_add(target,[])
		hits.append(Vector4(p.x,p.y,p.z,4 if ball else 1))
		_rebuild(record,hits)
		_dust(p,ball,record.down)
		return true
	return _special(world,reach,ball)

func _detach(at: Vector2) -> bool:
	var near = city._details
	var inside = near.interiors
	var tenants = city.tenants
	if tenants.house and tenants.house.b.at.distance_to(at)<0.3: tenants._close_house()
	if tenants.tower and tenants.tower.info.at.distance_to(at)<0.3: tenants._close_tower()
	if tenants.ward and tenants.ward.info.at.distance_to(at)<0.3: tenants._close_ward()
	for entry in [inside.current,inside.bazaar]:
		if not entry.has("center"): continue
		if Vector2(entry.center.x,entry.center.z).distance_to(at)<0.3:
			if is_same(entry,inside.current): inside.close_mall()
			else: inside.close_market()
	inside.leave(at)
	var key: Vector2i = near._cell_of(Vector3(at.x,0,at.y))
	var items := []
	for e in near.cells.get(key,[]):
		var o: Vector3 = e[1].origin
		if e[0] in ["楼","平房"] and Vector2(o.x,o.z).distance_to(at)<0.3: items.append(e)
	if items.is_empty(): return false
	var boxes := city.lift_box(at)
	if boxes.is_empty(): return false
	var record := {items=items,boxes=boxes,hidden=[],down=false,node=null,at=at,touched=[key]}
	for item in items:
		near._vanish(record,item)
		near.cells[key].erase(item)
	damaged[at] = record
	near._again(city,record)
	return true

func _rebuild(record: Dictionary,hits: Array) -> void:
	var previous: Node3D = record.node
	var root := Node3D.new()
	record.node = root
	add_child(root)
	var strength := 0
	for hit: Vector4 in hits: strength += int(hit.w)
	var size := Vector3.ZERO
	for section in record.items:
		size = size.max(section[1].basis.get_scale())
	record.down = strength>=clampi(ceili((size.x+size.z+size.y*0.3)/4),5,24)
	if previous:
		if record.down:
			# 撞断后外墙下坠，碰撞立即释放。镜头和车辆输入仍归玩家。
			for body in previous.find_children("*","StaticBody3D",true,false): body.collision_layer = 0
			var fall := previous.create_tween()
			fall.tween_property(previous,"position:y",-size.y-32,0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			fall.tween_callback(previous.queue_free)
		else:
			remove_child(previous)
			previous.queue_free()
	if record.down:
		_rubble(root,record.items[0][1])
		return
	for item in record.items: _walls(root,item,hits)

func _walls(root: Node3D,item: Array,hits: Array) -> void:
	var t: Transform3D = item[1]
	var size := t.basis.get_scale()
	var form := t.orthonormalized()
	var sections := {}
	var s := Shaper.quick()
	for side in 4:
		var frame := form.rotated_local(Vector3.UP,side*PI/2)
		var width := size.x if side%2==0 else size.z
		var deep := size.z if side%2==0 else size.x
		var holes: Array[Rect2] = []
		var power := 0.0
		for h: Vector4 in hits:
			var q := frame.inverse()*Vector3(h.x,h.y,h.z)
			if absf(q.z-deep/2)>2.5 or q.y< -2 or q.y>size.y+2: continue
			power += h.w
			var r := sqrt(power)*1.15
			# 缺口按断面切成条带，墙面和碰撞共用这一组轮廓。
			var area := Rect2(-width/2,0,width,size.y)
			for band in 7:
				var half: float = r*[0.58,0.83,0.96,1.0,0.91,0.78,0.54][band]
				var start := q.y-r+band*r*2/7
				var cut := Rect2(q.x-half,start,half*2,r*2/7+0.002).intersection(area)
				if cut.has_area(): holes.append(cut)
		var parts := Interior.fill(Rect2(-width/2,0,width,size.y),holes)
		sections[side] = []
		s.at(0,0,0,side*PI/2)
		for rect in parts:
			var a := rect.position
			var b := rect.end
			s.col(a.x,a.y,deep/2-0.24,b.x,b.y,deep/2)
			sections[side].append(Rect2(a/Vector2(width,size.y),rect.size/Vector2(width,size.y)))
			s.box(a.x,a.y,deep/2-0.26,b.x,b.y,deep/2-0.06,Shaper.CONCRETE,Color("756d63"))
			# 破口边缘露出骨料和断筋。
			if not holes: continue
			for edge: float in [a.x,b.x]:
				if absf(edge)>width/2-0.01 or b.y-a.y<0.12: continue
				var into := 1.0 if edge==b.x else -1.0
				var mid := Vector3(edge,(a.y+b.y)/2,deep/2-0.11)
				if not holes.any(func(h: Rect2): return h.has_point(Vector2(mid.x+into*0.03,mid.y))): continue
				s.box(edge-0.08,a.y,deep/2-0.28,edge+0.08,b.y,deep/2+0.03,Shaper.CONCRETE,Color("ae9880"))
				s.tube(mid,mid+Vector3(into*s.rnd(0.14,0.37),s.rnd(-0.16,0.12),0.11),0.025,0.019,6,Shaper.METAL,Color("6c4532"),true)
		s.pop()
	if form.origin.y<0.5:
		s.box(-size.x/2,0,-size.z/2,size.x/2,0.115,size.z/2,Shaper.CONCRETE,Color("716c65"))
	s.solid_box(-size.x/2,size.y-0.2,-size.z/2,size.x/2,size.y,size.z/2,Shaper.CONCRETE,Color("898580"))
	var core := s.build("残墙")
	core.transform = form
	root.add_child(core)
	if not masonry: masonry = city._details._mass()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = city._details.interiors.facade(masonry,sections)
	mm.instance_count = 1
	mm.set_instance_transform(0,t)
	mm.set_instance_color(0,item[3].get_instance_color(item[4]) if item[3].use_colors else Color("bdab91"))
	mm.set_instance_custom_data(0,item[2] if item[0]=="楼" else Color(0,3,0.2,0.5))
	var front := MultiMeshInstance3D.new()
	front.multimesh = mm
	root.add_child(front)

func _rubble(root: Node3D,t: Transform3D) -> void:
	var s := Shaper.quick()
	var size := t.basis.get_scale()
	for i in clampi(int(size.x*size.z*0.3),42,320):
		s.at(s.rnd(-0.46,0.46)*size.x,0,s.rnd(-0.46,0.46)*size.z,s.rnd(0,TAU))
		s.xf.basis = s.xf.basis.rotated(Vector3.RIGHT,s.rnd(-0.35,0.35))
		s.box(-0.48,0,-0.27,0.48,s.rnd(0.08,0.32),0.27,Shaper.CONCRETE,Color("988a79") if i%3 else Color("685d52"))
		s.pop()
	var debris := s.build("碎砖")
	debris.transform = t.orthonormalized()
	debris.position.y = 0.12
	root.add_child(debris)

func _dust(p: Vector3,ball: bool,down: bool) -> void:
	var fx := CPUParticles3D.new()
	fx.one_shot = true
	fx.amount = 72 if down else (30 if ball else 12)
	fx.lifetime = 1.1
	fx.explosiveness = 1
	fx.angular_velocity_min = -260
	fx.angular_velocity_max = 260
	fx.direction = Vector3.UP
	fx.spread = 85
	fx.initial_velocity_min = 1.8
	fx.initial_velocity_max = 9 if down else 5
	fx.gravity = Vector3.DOWN*12
	fx.scale_amount_min = 0.04
	fx.scale_amount_max = 0.42 if down else 0.2
	var chip := BoxMesh.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("a69582")
	chip.material = mat
	fx.mesh = chip
	fx.position = p
	add_child(fx)
	fx.finished.connect(fx.queue_free)
	fx.emitting = true


## 独立搭建的房屋按碰到的墙找所属模型，商圈的塔楼随下方裙楼一起拆。
func _special(world: Vector3,reach: float,ball: bool) -> bool:
	probe.radius = reach
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = probe
	query.transform.origin = world
	query.collision_mask = 1
	for touch in get_world_3d().direct_space_state.intersect_shape(query):
		var body := touch.collider as StaticBody3D
		if not body or not body.is_visible_in_tree() or is_ancestor_of(body): continue
		var target := body.get_parent() as Node3D
		if not target or target==city: continue
		if body.has_meta("building_path"): target = body.get_node(body.get_meta("building_path"))
		var owner_node: Node = target
		while owner_node and owner_node!=city:
			if owner_node.has_meta("building_shell"):
				target = owner_node
				break
			owner_node = owner_node.get_parent()
		if not target.get_parent(): continue
		if target.get_parent().has_meta("plot") or target.get_parent().name.begins_with("老街"):
			target = target.get_parent()
		if not target.has_meta("plot") and not target.has_meta("building_shell") and not target.has_meta("stores") and not target.name.begins_with("老街"):
			if not target is MeshInstance3D or not target.mesh: continue
			var shape := body.shape_owner_get_owner(body.shape_find_owner(touch.shape)) as CollisionShape3D
			if not shape or not shape.shape is BoxShape3D or shape.shape.size.y<1.0: continue
			var span: Vector3 = target.get_aabb().size
			if span.y<2.4 or minf(span.x,span.z)<3.0 or maxf(span.x,span.z)>300: continue
			if target.name in ["场地","广场","绿化","地面","院子","草地","树木","围墙","铺装"]: continue
		var key := _key(target)
		var effort: int = special_hits.get(key,0)+(4 if ball else 1)
		special_hits[key] = effort
		var done := effort>=(16 if target.has_meta("plot") else 8)
		_dust(city.to_local(world),ball,done)
		if done and target.has_meta("rehousing"):
			var old: Dictionary = target.info.home
			var at := Vector2(old.x,old.z)
			var relocate: Callable = target.get_meta("rehousing")
			relocate.call()
			city._details.update(city,city.to_local(world))
			if _detach(at):
				var p := city.to_local(world)
				history[at] = [Vector4(p.x,p.y,p.z,24)]
				_rebuild(damaged[at],history[at])
			special_hits.erase(key)
		elif done: _collapse(target,key)
		return true
	return false

# 小学复用同一座近景模型，按所在地点分别记账。初高中则会整个卸载重建。
func _key(target: Node3D) -> String:
	var key := str(city.get_path_to(target))
	if target.has_meta("building_shell"):
		var p := city.to_local(target.global_position)
		key += "|%d,%d"%[roundi(p.x),roundi(p.z)]
	return key

func release_building(target: Node3D) -> void:
	var key := _key(target)
	if not removed.has(key): return
	_undo(removed[key])
	removed.erase(key)

func resume_building(target: Node3D) -> void:
	var key := _key(target)
	if special_hits.get(key,0)<8: return
	if removed.has(key):
		if is_instance_valid(removed[key].nodes[0]): return
		removed[key].debris.queue_free()
		removed.erase(key)
	_collapse(target,key)

func _collapse(target: Node3D,key: String) -> void:
	if removed.has(key): return
	var pieces := [target]
	var shell := target as MeshInstance3D
	if target.has_meta("plot"):
		shell = target.get_node("外壳")
		var inside = city._details.interiors
		if inside.current.has("panel") and target.is_ancestor_of(inside.current.panel): inside.close_mall()
		var plot: PackedVector2Array = target.get_meta("plot")
		for other in target.get_parent().get_children():
			if not other.has_meta("plot") or other.get_meta("base")!=target.get_meta("top"): continue
			var top: PackedVector2Array = other.get_meta("plot")
			if not Geometry2D.intersect_polygons(plot,top).is_empty(): pieces.append(other)
	elif target.name.begins_with("老街"):
		shell = target.get_node("店屋")
	elif target.has_meta("building_shell"):
		shell = target.get_node(target.get_meta("building_shell"))
	elif target.has_meta("stores"):
		for title in target.get_meta("stores"):
			var room := target.get_parent().get_node_or_null(title)
			if room: pieces.append(room)
	elif shell:
		# 单独建模的室内陈设、窗扇、上层和灯光随外壳撤走，保留院子与地面。
		var bounds := (shell.global_transform*shell.get_aabb()).grow(0.8)
		for part in target.get_parent().get_children():
			if part==target or not part is Node3D or part is CharacterBody3D: continue
			if part is MeshInstance3D:
				var box: AABB = part.global_transform*part.get_aabb()
				if box.size.y>0.3 and bounds.encloses(box): pieces.append(part)
			elif part is Label3D or part is Light3D or part is Door:
				if bounds.has_point(part.global_position): pieces.append(part)
	if not shell: return
	var rec := {nodes=[],layers=[],debris=Node3D.new()}
	removed[key] = rec
	for part in pieces:
		if not part.visible: continue
		rec.nodes.append(part)
		part.hide()
		for b in [part]+part.find_children("*","CollisionObject3D",true,false):
			if b is CollisionObject3D and not b is CharacterBody3D:
				rec.layers.append([b,b.collision_layer])
				b.collision_layer = 0
	var area := shell.get_aabb()
	var t := city.global_transform.affine_inverse()*shell.global_transform
	t.origin = t*area.get_center()
	t.basis = t.basis.scaled_local(area.size.max(Vector3.ONE))
	add_child(rec.debris)
	_rubble(rec.debris,t)

func _undo(rec: Dictionary) -> void:
	for n in rec.nodes:
		if is_instance_valid(n): n.show()
	for pair in rec.layers:
		if is_instance_valid(pair[0]): pair[0].collision_layer = pair[1]
	rec.debris.queue_free()

func snapshot() -> Dictionary:
	return {blocks=history.duplicate(true),sites=special_hits.duplicate()}

func restore(data: Dictionary) -> void:
	if damaged.is_empty() and removed.is_empty() and special_hits.is_empty() and not data.get("blocks",{}) and not data.get("sites",{}): return
	city.unload_details()
	for record in damaged.values():
		for pair in record.hidden: Tiles.put(pair[0][3],pair[0][4],pair[1])
		city.drop_box(record.boxes)
		record.node.queue_free()
	for rec in removed.values(): _undo(rec)
	damaged.clear()
	removed.clear()
	special_hits.clear()
	history.clear()
	# 读取时按原坐标找到批量实例，不依赖玩家视距或存档时的浮动原点。
	var blocks: Dictionary = data.get("blocks",{})
	var near = city._details
	var matches := {}
	if not blocks.is_empty():
		for group in ["楼","平房"]:
			for mi: MultiMeshInstance3D in city.get_node(group).get_children():
				var mm := mi.multimesh
				var box := (mi.transform*mm.custom_aabb).grow(40)
				if not blocks.keys().any(func(a: Vector2): return box.has_point(Vector3(a.x,1,a.y))): continue
				for i in mm.instance_count:
					var t := mi.transform*mm.get_instance_transform(i)
					if t.basis.x.length()<0.01: continue
					var at := Vector2(t.origin.x,t.origin.z)
					if not blocks.has(at): continue
					var color := mm.get_instance_custom_data(i) if group=="楼" else Color.BLACK
					near.cells.get_or_add(near._cell_of(t.origin),[]).append([group,t,color,mm,i])
					matches[at] = true
		for at in matches:
			if not _detach(at): continue
			history[at] = blocks[at].duplicate()
			_rebuild(damaged[at],history[at])
		near.cells.clear()
	for key: String in data.get("sites",{}):
		if key.begins_with("/") or ".." in key: continue
		special_hits[key] = data.sites[key]
		var node := city.get_node_or_null(NodePath(key.get_slice("|",0))) as Node3D
		if node and node.has_meta("building_shell"):
			if not node.has_meta("rehousing"): resume_building(node)
			continue
		if not node or not (node is MeshInstance3D or node.has_meta("plot") or node.has_node("店屋")): continue
		if special_hits[key]>=(16 if node.has_meta("plot") else 8): _collapse(node,key)
	city.schools.restore_silhouettes(special_hits)
