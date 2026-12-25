extends SceneTree
## DREAM_TEST=1，APPDATA 隔离后 --headless --fixed-fps 60 --script res://工具/沿街内景测试.gd
var fails := 0
var city: City
var actor := CharacterBody3D.new()
var cam: Camera3D
var render := DisplayServer.get_name()!="headless"
var shared
var spare := []   # 夹具里那栋楼的近景条目
var stream
var folder := "res://.godot/沿街实拍/"

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,msg: String) -> void:
	if not ok:
		fails += 1
		print("失败 ",msg)

func fixture(w: float,d: float,h: float,data: Color,theme := "") -> void:
	if city: city.free()
	city = City.new()
	var holder := Node3D.new()
	holder.name = "楼"
	city.add_child(holder)
	var mi := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true
	mm.mesh = city._details._mass()
	mm.instance_count = 1
	var center := Vector3(0,0,-d/2)
	mm.set_instance_transform(0,Transform3D(Basis(Vector3.UP,PI)*Basis.from_scale(Vector3(w,h,d)),center))
	mm.set_instance_color(0,Color("c9b79a"))
	mm.set_instance_custom_data(0,data)
	mm.custom_aabb = AABB(center-Vector3(w,h,d),Vector3(w,h,d)*2)
	mi.multimesh = mm
	holder.add_child(mi)
	city.boxes[Vector2i(0,-1)] = PackedFloat32Array([0,-d/2,w/2,d/2,PI,0,h])
	if data.r==7:
		city.places = [{k="商场",n="白桦商城",gx=0.0,gz=0.0,gyaw=0.0,w=w,h=h}]
	if theme!="": city.places = [{k=theme,n=theme,x=0,z=60,quiet=true}]
	root.add_child(city)
	stream = city._details.interiors
	if shared:
		stream.art = shared.art
		stream.mall = shared.mall
	else:
		stream.warm()
		shared = stream
	if not render:
		# Dummy 后端读不回运行时新建的 MultiMesh，直接提供同一份近景格输入。
		city._details.indexed[mi] = true
		city._details.cells[Vector2i(0,-1)] = [["楼",Transform3D(Basis.from_scale(Vector3(-w,h,-d)),center),data,mm,0,Transform3D(Basis.from_scale(Vector3(-w,h,-d)),center),Color.WHITE]]
		spare = city._details.cells[Vector2i(0,-1)][0]
	city.follow(Vector3(0,0,4))

## 过道正中的 x
func lane(b: Dictionary,side := 1.0) -> float: return preload("res://脚本/店铺添置.gd").lane(b,side,stream.art.widths)

func walk(to: Vector3) -> bool:
	for i in 600:
		var delta := to-actor.position
		delta.y = 0
		if delta.length()<0.055: return true
		actor.velocity = delta.normalized()*4+Vector3.DOWN*0.6
		var was := actor.position
		actor.move_and_slide()
		city.follow(actor.position)
		if actor.position.distance_squared_to(was)<0.000001: break
		await physics_frame
	print("停在 ",actor.position," 目标 ",to)
	return false

func shot(title: String,eye: Vector3,target: Vector3) -> void:
	if not render: return
	cam.look_at_from_position(eye,target)
	for i in 14: await RenderingServer.frame_post_draw
	var gpu := 0.0
	for i in 10:
		await RenderingServer.frame_post_draw
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())/10
	root.get_texture().get_image().save_png(folder+title+".png")
	print(title," GPU %.2f 绘制 %d 图元 %d" % [gpu,root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)])

func run() -> void:
	var floor_body := StaticBody3D.new()
	root.add_child(floor_body)
	preload("res://脚本/沿街陈设.gd").block(floor_body,0,-0.2,0,300,0.2,300)
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.shape.radius = 0.25
	shape.shape.height = 1.78
	shape.position.y = 0.89
	actor.add_child(shape)
	actor.floor_snap_length = 0.25
	root.add_child(actor)
	if render:
		DirAccess.make_dir_recursive_absolute(folder)
		cam = Camera3D.new()
		root.add_child(cam)
		cam.fov = 72
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
		RenderingServer.global_shader_parameter_set("weather_sky",Vector4(0,0,0,12))
	fixture(42.3,13,10.8,Color(2,3.6,0.31,0.35))
	await physics_frame
	for kind in stream.art.KINDS:
		var totals := []
		for close in [true,false]:
			var maximum := 0
			for v in 2:
				var mesh: Mesh = stream.art.model(kind,v,close)
				maximum = maxi(maximum,mesh.get_faces().size()/3)
			totals.append(maximum)
			check(maximum<=(70000 if close else 2400),"预算 %s %s" % [kind,maximum])
		print(kind," ",totals)
	var b: Dictionary = stream.active.values()[0]
	var entry: Vector3 = b.face*Vector3(b.door,0,0)
	print(b.title," ",entry)
	actor.position = entry+Vector3(0,0.02,2)
	await shot("门口",entry+Vector3(0,1.6,3),entry+Vector3(0,1.45,-3))
	check(await walk(entry+Vector3(0,0,-1)),"进店")
	check(await walk(b.face*Vector3(lane(b),0,-2)) and await walk(b.face*Vector3(lane(b),0,-4)),"进到店中")
	await shot("店内",b.face*Vector3(0,1.6,-0.5),b.face*Vector3(0,1.3,-6))
	stream.hour = 1
	city.follow(actor.position)
	check(stream.active.has(b.key),"打烊留人")
	check(await walk(b.face*Vector3(lane(b),0,-2)) and await walk(entry+Vector3(0,0,-1)),"回门口")
	check(await walk(entry+Vector3(0,0,2)),"离店")
	check(stream.active.is_empty(),"打烊关门")
	await physics_frame
	check(actor.test_move(actor.transform,Vector3(0,0,-3)),"打烊不能进")
	print("门脸峰值 ",stream.peak)
	var part := OS.get_cmdline_user_args()   # 不给就全跑
	if part.is_empty() or "店铺" in part:
		await shops()
		await four()
	for w in [118.0,39.2438888549805] if part.is_empty() or "商场" in part else []: await mall_walk(w)
	for key in ["果摊","花桶"]:
		var total: int = city._details.parts.model(key).get_faces().size()/3
		check(total<(3000 if key=="果摊" else 2000),key)
		print(key," ",total)
	print("沿街测试失败 ",fails)
	quit(int(fails>0))

func shops() -> void:
	var fronts := {}
	var types := {}
	var names := ["烟酒茶行","水果超市","便民大药房","文具图书","鲜花礼品","清汤拉面","奶茶甜品","网红火锅","运动鞋店","美发沙龙"]
	for i in names.size(): check(stream.layout(names[i])==i,"分类 "+names[i])
	for q in [["精品女装",10],["童装童鞋",10],["手机维修",11],["眼镜配镜",12],["洗衣干洗",13],["便捷宾馆",14],["宠物用品",15],["教育书店",16],["琴行舞蹈",17],["课后托管",18],["寿衣花圈",19],["鲜肉铺子",20],["茶叶专卖",21],["五金建材",22],["窗帘布艺",23],["打印复印",24]]:
		check(stream.layout(q[0])==q[1],"分类 "+q[0])
	for theme in ["","医院","商场"]:
		fixture(113.9,13,10.8,Color(2,3.6,0.0,0.35),theme)
		var cell: Node = city._details.live[Vector2i(0,-1)]
		var bays: Array = cell.get_meta("bays").filter(func(b): return b.side==2)
		for b in bays:
			if b.front>=8: continue   # 橱窗挑出来的老字号，下面 four() 单独走
			var again: int = floori(city._details._dice(b.seed_id+2,b.i)*8)
			check(b.front==again and b.index==bays.size()-1-b.i and b.layout==stream.layout(b.title),"种子、方向、分类")
			check(is_equal_approx(b.door,city._details.Parts.DOORS[again]*b.w/4.2),"门位")
			if fronts.has(b.front) and (types.has(b.layout) or types.size()>=16): continue
			fronts[b.front] = true
			types[b.layout] = true
			var entry: Vector3 = b.face*Vector3(b.door,0,0)
			actor.position = entry+Vector3(0,0.04,1.82)
			for j in 33: city.follow(actor.position)
			await physics_frame
			check(stream.active.has(b.key) and b.near,"近档 "+b.title)
			var near := 0
			var mid := 0
			for bay in stream.active.values():
				if bay.near: near += 1
				else: mid += 1
				check(budget(bay.root).y<=(8 if bay.near else 2) and (bay.near or bay.root.find_children("*","StaticBody3D",true,false).is_empty()),"中档无碰撞")
			check(near<=8 and mid<=24 and mid>0,"数量")
			var door := entry+Vector3(0,0,-0.87)
			# 有中岛的店从一边过道进去、绕到另一边出来
			var x := maxf(lane(b),0.23)
			var y := minf(lane(b,-1.0),-0.23)
			for target in [door,b.face*Vector3(0.23,0,-1.2),b.face*Vector3(x,0,-1.8),b.face*Vector3(x,0,-5.9),b.face*Vector3(y,0,-5.9),b.face*Vector3(y,0,-1.8),b.face*Vector3(-0.23,0,-1.2),door,entry+Vector3(0,0,1.8)]:
				check(await walk(target),"进出 "+b.title+" 门型 "+str(b.front))
			print("实走 ",b.title," 门型 ",b.front," 布局 ",b.layout)
		print("商铺分帧峰值 ",stream.peak)
	check(fronts.size()==8 and types.size()>=16,"门型布局覆盖 "+str([fronts.keys(),types.keys()]))
	var sample: Dictionary = city._details.live[Vector2i(0,-1)].get_meta("bays").filter(func(b): return b.side==2)[13]
	var at: Vector3 = sample.face*Vector3(0,0.15,-3)
	stream.clear()
	stream.hour = 2
	city.follow(at)
	check(city.outside(at)==at and stream.active.has(sample.key),"闭店读档")
	var before: Vector3 = sample.root.global_position
	city.position = Vector3(850,0,-430)
	city.follow(city.to_global(at))
	await physics_frame
	check(sample.root.global_position.is_equal_approx(before+city.position),"原点平移")
	check(stream.shells[sample.center].node.global_position==city.position and stream.shells[sample.center].cs.disabled,"开洞跟随")
	actor.position = city.to_global(at)
	check(actor.test_move(actor.transform,Vector3(3,0,0)) and not actor.test_move(actor.transform,Vector3(0,0,1)),"平移后侧墙与通道")
	city.position = Vector3.ZERO
	stream.hour = 12
	var far := Vector3(0,0,57)
	city.follow(far)
	await physics_frame
	var baseline := city.get_child_count()
	for i in 20:
		for j in 33: city.follow(Vector3(0,0,5))
		await physics_frame
		check(stream.active.size()>0,"重载")
		city.follow(far)
		await physics_frame
		check(stream.active.is_empty() and stream.shells.is_empty() and city.get_child_count()==baseline and not city.solid_at(sample.center).disabled,"回收 "+str(i))
	stream.fast = true
	city.follow(Vector3(0,0,4))
	check(stream.active.is_empty(),"飞行跳过")

func come_in(b: Dictionary,tag: String) -> void:
	var entry: Vector3 = b.face*Vector3(b.door,0,0)
	actor.position = b.face*Vector3(b.door,0.04,1.82)
	stream.last = Vector3.INF
	for j in 40: city.follow(actor.position)
	await physics_frame
	check(stream.active.has(b.key) and b.near,tag+" 近档 "+b.title)
	var door: Vector3 = b.face*Vector3(b.door,0,-0.87)
	var x := maxf(lane(b),0.23)
	for target: Vector3 in [door,b.face*Vector3(0.23,0,-1.2),b.face*Vector3(x,0,-1.8),b.face*Vector3(x,0,-5.9)]: check(await walk(target),tag+" 进 "+b.title)
	check(city.in_shop(actor.position) and actor.is_on_floor(),tag+" 站在店里 "+b.title)
	check(b.swing==0.0,tag+" 走进去以后门自己合上 "+str(b.swing))
	if stream.art.Extra.ISLE.has(b.layout): check(actor.test_move(Transform3D(actor.basis,b.face*Vector3(x,0.15,-3.7)),b.face.basis*Vector3(-x,0,0)),tag+" 中岛挡人 "+b.title)
	for j in 40: city.follow(b.face*Vector3(b.door,0.1,-0.9))
	check(absf(b.swing)==1.0,tag+" 走到跟前门推开 "+str(b.swing))
	check(actor.test_move(actor.transform,b.face.basis.x*3) and actor.test_move(actor.transform,-b.face.basis.x*3) and actor.test_move(actor.transform,-b.face.basis.z*4),tag+" 三面有墙 "+b.title)
	for target: Vector3 in [b.face*Vector3(x,0,-1.8),b.face*Vector3(0.23,0,-1.2),door,b.face*Vector3(b.door,0,1.8)]: check(await walk(target),tag+" 出 "+b.title)

## 四面的门脸都是真店：挨家走进去；楼角两面不同时开；贴着隔壁的那面不装店；老字号的橱窗走得进去
func four() -> void:
	stream.fast = false
	stream.hour = 12
	fixture(42.3,13,10.8,Color(2,3.6,0.31,0.35))
	stream.hour = 12
	var bays: Array = city._details.live[Vector2i(0,-1)].get_meta("bays")
	var count := [0,0,0,0]
	for b in bays: count[b.side] += 1
	check(count==[10,3,10,3],"四面开间 "+str(count))
	for b in bays:
		if b.side==2 and b.i>0: continue
		await come_in(b,"第 %d 面" % b.side)
	# 绕着楼走一圈：开着的店两两不叠，走到哪扇门跟前哪家就开着
	for k in 160:
		var a := k*TAU/160
		var p := Vector3(cos(a)*25,0,-6.5+sin(a)*10.5)
		for j in 6: city.follow(p)
		var plans := []
		for b in stream.active.values():
			for r: Rect2 in plans: check(not r.intersects(b.plan.grow(-0.05)),"两家叠在一起 "+b.title)
			plans.append(b.plan)
	for b in bays:
		city.follow(b.face*Vector3(b.door,0,1.2))
		for j in 40: city.follow(b.face*Vector3(b.door,0,1.2))
		check(stream.active.has(b.key) and b.near,"走到门口就开 %d %s" % [b.side,b.title])
	stream.clear()
	# 右边 1.2 米外、左边紧挨着各有一栋
	city._details.reset()
	city.boxes[Vector2i(0,-1)].append_array(PackedFloat32Array([21.15+1.2+10,-6.5,10,6.5,0,0,10, -21.15-0.05-10,-6.5,10,6.5,0,0,10]))
	city._sorted.clear()
	city._grid.clear()
	if not render: city._details.cells[Vector2i(0,-1)] = [spare]
	city._details.indexed[city.get_node("楼").get_child(0)] = true
	city._details.live[Vector2i(0,-1)] = city._details._build(city,Vector2i(0,-1))
	var cell: Node = city._details.live[Vector2i(0,-1)]
	var sides := {}
	for b in cell.get_meta("bays"): sides[b.side] = true
	check(sides.has(0) and sides.has(2) and not sides.has(1) and not sides.has(3),"夹缝里不装店 "+str(sides.keys()))
	check(cell.get_node("实墙").multimesh.instance_count==3,"走不开人的那面是实墙，紧挨着的不画")
	# 六种老字号
	var met := {}
	for n in 400:
		var seed_value := (n*173%65521+0.5)/65536.0
		var seed_id := floori(seed_value*65536)
		var d: Array = city._details._dress(seed_id,10,floori(seed_value*7),[0,0,0,0,0,0,0,0,0,0])
		if d.is_empty() or met.has(d[1]): continue
		met[d[1]] = true
		fixture(42.3,13,10.8,Color(2,3.6,seed_value,0.35))
		stream.hour = 12
		var list: Array = city._details.live[Vector2i(0,-1)].get_meta("bays").filter(func(b): return b.front>=8)
		check(list.size()==1 and list[0].title==d[1],"老字号 "+d[1])
		if list.size(): await come_in(list[0],"老字号")
	check(met.size()==6,"六种老字号 "+str(met.keys()))
	for q in [["月城烧麦",5],["草原奶食",0],["星河便利",0],["北疆书屋",16],["焙子铺",5],["青山药房",2]]: check(stream.layout(q[0])==q[1],"分类 "+q[0])
	# 写字楼裙楼：大堂和楼芯占掉的地方不开店，填的墙不堵大堂
	var size := Vector3(36,14,26)
	var holes: Array[Rect2] = stream.lobby(size,12.0)
	var room: Rect2 = city._details._plan(size,0,-10,4.2)
	holes.append(room)
	var area := 0.0
	for r: Rect2 in stream.fill(Rect2(-18,-13,36,26),holes):
		area += r.get_area()
		for h in holes: check(not r.grow(-0.01).intersects(h),"填墙压到空处")
	var core: float = holes[0].get_area()+holes[1].get_area()-holes[0].intersection(holes[1]).get_area()+room.get_area()
	check(absf(area-(36*26-core))<0.1,"填墙面积 %.2f" % area)

func budget(node: Node) -> Vector2i:
	var result := Vector2i.ZERO
	if node is MeshInstance3D: result = Vector2i(node.mesh.get_faces().size()/3,1)
	if node is MultiMeshInstance3D: result = Vector2i(node.multimesh.mesh.get_faces().size()/3*node.multimesh.instance_count,1)
	if node is Label3D: result = Vector2i(node.text.length()*4,1)
	for child in node.get_children(): result += budget(child)
	return result

func mall_walk(w: float) -> void:
	fixture(w,66 if w>40 else 39.6,31.2,Color(7,5.2,0.37,0.6))
	for i in 30:
		city.follow(Vector3(0,0,4))
		await physics_frame
	actor.position = Vector3(4.35,0.06,3)
	check(await walk(Vector3(4.35,0,-9.6)) and await walk(Vector3(1.2,0,-12.6)),"进商场")
	var mall = stream.mall
	var ways: Array = mall.steps.filter(func(q): return q.up)
	var back: Array = mall.steps.filter(func(q): return not q.up)
	back.reverse()
	for q in ways+back:   # 一层层坐到四楼，再一层层坐下来
		var a: Vector3 = q.low if q.up else q.high
		var z: Vector3 = q.high if q.up else q.low
		var out := Vector3(0,0,signf(a.z-z.z))
		check(await walk(a+out*1.45) and await walk(a-out*0.3),"走上扶梯 "+str(q))
		for i in 1500:   # 站着不动，扶梯自己送
			actor.velocity = Vector3.DOWN*0.6
			actor.move_and_slide()
			if absf(actor.position.y-z.y)<0.03 and i>300: break
		check(absf(actor.position.y-z.y)<0.1,"扶梯送到 %s 实际 %s" % [z,actor.position])
		check(await walk(z-out*1.45),"走下扶梯 "+str(q))
		check(absf(actor.position.y-z.y)<0.1,"到了 %d 层 %s" % [roundi(z.y/5.2)+1,actor.position])
	await shot("中庭",Vector3(6,6.9,-27),Vector3(0,5,-14))
	check(await walk(Vector3(4.35,0,-9)),"回门厅")
	check(await walk(Vector3(4.35,0,3)),"出商场")
	var counts := budget(stream.current.root)
	print(w," 米商场 预算 ",counts," 峰值 ",stream.peak)
	check(counts.x<=1150000 and counts.y<=620,"商场预算")   # 四层全铺开的总数；看不见的楼层、远处的铺子不画，实际画多少见 商场实拍.gd
	actor.position = Vector3(0.92,0.03,3)
	check(await walk(Vector3(0.92,0,-3)),"旋转门进入")
	check(await walk(Vector3(0.92,0,3)),"旋转门离开")
	city.follow(Vector3(0,0,75))
	check(not stream.current.is_empty(),"滞回")
	city.follow(Vector3(0,0,95))
	check(stream.current.is_empty() and stream.shells.is_empty(),"商场回收")
