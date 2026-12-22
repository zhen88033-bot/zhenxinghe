extends Control
## 站牌、车站和行程使用市区局部坐标。只在查询路网和导航时转换到村庄坐标。
const Models := preload("res://脚本/交通设施.gd")
const Look := preload("res://脚本/界面样式.gd")
const GARAGE := Vector3(213,0.18,-127)
const AIR := Vector3(12950,0.16,-3870)
const WEST := Vector3(-185,0.16,-1030)
const EAST := Vector3(8230,0.16,-3190)
const HUBS := {"呼和浩特站":WEST,"呼和浩特东站":EAST,"白塔机场":AIR,"新华停车楼":GARAGE+Vector3(0,0,17)}
var world: Travel
var atlas
var flow
var models := Models.new()
var bikes := []
var list := VBoxContainer.new()
var scroll := ScrollContainer.new()
var previous_mouse: Input.MouseMode
var riding := false
var coach: Node3D
var camera := Camera3D.new()
var status := Button.new()
var kind := ""
var line := ""
var stops := []
var path := PackedVector3Array()
var segment := 0
var wait := 0.0
var distance := 0.0
var quick := false
var hailed: Node3D
var speed_now := 0.0
var leg_left := 0.0
var shade := ColorRect.new()
var base: Vector2
var bus_stops := []

func setup(travel: Travel, map: Control, traffic: Node) -> void:
	world = travel
	process_physics_priority = -50
	atlas = map
	flow = traffic
	base = flat(world.city.position)
	process_mode = PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()
	world.city.add_child(models)
	models.name = "交通设施"
	world.city.clear_site(Transform3D(Basis.IDENTITY,GARAGE),Vector2(33,32))
	models.garage(models,GARAGE)
	models.airport(models,AIR)
	for title in HUBS:
		atlas.places[title+" · 出行"] = base+flat(HUBS[title])
		if title != "新华停车楼": models.signpost(models,HUBS[title]+Vector3(-12,0,-4),title,"航站楼" if title=="白塔机场" else "铁路",open)
	var plaza: Node3D = world.city.get_node("进城的地方")
	for i in 2:
		var bike := models.bike(i==1)
		bike.transform = plaza.transform.translated_local(Vector3(-12-2*i,0,-18))
		models.add_child(bike)
		bikes.append(bike)
	models.add_child(camera)
	camera.far = 12000
	camera.current = false
	build_stops()
	theme = Look.THEME
	shade.color = Look.SHADE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var center := CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"KangPanel"
	center.add_child(panel)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation",12)
	panel.add_child(layout)
	var heading := Label.new()
	heading.text = "青城出行　/　呼和浩特"
	heading.add_theme_font_override("font",Look.bold())
	heading.add_theme_font_size_override("font_size",26)
	layout.add_child(heading)
	var rule := HSeparator.new()
	rule.add_theme_stylebox_override("separator",_rule())
	layout.add_child(rule)
	layout.add_child(scroll)
	scroll.add_child(list)
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",8)
	var back := Look.enamel(Button.new(),19)
	back.text = "关闭     P"
	back.custom_minimum_size.y = 48
	back.pressed.connect(close)
	layout.add_child(back)
	add_child(status)
	Look.enamel(status,20,22)
	status.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	status.grow_horizontal = GROW_DIRECTION_BOTH
	status.grow_vertical = GROW_DIRECTION_BEGIN
	status.offset_bottom = -36
	status.pressed.connect(skip)

func flat(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)

func here() -> Vector3:
	return world.city.to_local(world.player.global_position)

func _rule() -> StyleBoxLine:
	var line := StyleBoxLine.new()
	line.color = Look.WORN
	line.thickness = 2
	return line

func action(words: String, callback: Callable) -> void:
	var button := Look.enamel(Button.new(),19)
	button.text = words
	button.custom_minimum_size.y = 46
	button.pressed.connect(callback)
	list.add_child(button)

func section(words: String) -> void:
	list.add_child(Look.section(words,Look.BLUE))

func reset_list() -> void:
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	scroll.scroll_vertical = 0

func close() -> void:
	hide()
	get_tree().paused = false
	Input.mouse_mode = previous_mouse

func open() -> void:
	var player := world.player
	if player.locked or world.dream.state != Dream.AWAKE or atlas.expanded: return
	if player.flying or player.riding is SkyFalcon:
		world.notice.emit("请先落地、离机")
		return
	if player.riding and absf(player.riding.speed)>0.4:
		world.notice.emit("请先停稳车辆")
		return
	previous_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	scroll.custom_minimum_size = Vector2(minf(540,size.x-70),minf(540,size.y-185))
	get_tree().paused = true
	shade.show()
	status.hide()
	show()
	home()

func home() -> void:
	reset_list()
	var car := world.player.riding
	if car:
		section(car.model+"    /    车况 %d%%"%ceili(car.condition))
		action("道路救援   ·   维修与补能",service)
	if not world.in_city:
		section("市区交通   ·   按 G 进城后使用")
		return
	var delta := here()-GARAGE
	if absf(delta.x)<17 and absf(delta.z)<22:
		section("新华停车楼    /    人车升降机")
		for i in [-1,0,1,2]:
			action(["1F   街面","2F   停车","3F   停车","B1   地下停车场"][i],lift.bind(i))
		if absf(delta.y)>3: return
	if car:
		action("导航至新华停车楼",navigate.bind(HUBS["新华停车楼"],"新华停车楼"))
		return
	section("早晚高峰   ·   车流缓慢" if flow.rush() else "市区   ·   平峰")
	hailed = null
	action("手机打车   /   选择目的地",taxis)
	var taxi: Node3D = flow.nearby_taxi()
	if taxi: action("招手拦车    ·    附近有空车",hail.bind(taxi))
	for title in ["呼和浩特站","呼和浩特东站","白塔机场"]:
		if here().distance_to(HUBS[title])>110: continue
		if title == "白塔机场":
			action("白塔机场    /    大青山观光航班 · 往返",start.bind("飞机","观光航班",[["白塔机场",AIR]]))
		else:
			var dest := "呼和浩特东站" if title=="呼和浩特站" else "呼和浩特站"
			for train in ["普速","高铁"]:
				action(train+"    →    "+dest,start.bind(train,train,[[dest,HUBS[dest]]]))
	bus_menu()
	section("共享骑行    /    下车自动还车")
	for bike in bikes:
		action("解锁    "+bike.model,unlock.bind(bike))
	section("交通枢纽    /    步行导航")
	for title in HUBS: action(title,navigate.bind(HUBS[title],title))

func navigate(at: Vector3, title: String) -> void:
	close()
	atlas.navigate(base+flat(at),title)

func service() -> void:
	world.player.riding.service()
	close()
	world.notice.emit("维修完成，已补满能源")

var below := false
var underground_car: DriveVehicle

# 世界地面为无限平面。地下层单独采样楼板，读档和快速移动后也要恢复碰撞。
func _physics_process(_dt: float) -> void:
	if not world: return
	var delta := here()-GARAGE
	var inside := world.in_city and delta.y < -2 and absf(delta.x)<17 and absf(delta.z)<14
	var car := world.player.riding if inside else null
	if below == inside and underground_car == car: return
	var ground: StaticBody3D = world.wild.get_node("碰撞")
	if inside != below:
		if inside: world.player.add_collision_exception_with(ground)
		else: world.player.remove_collision_exception_with(ground)
	if underground_car and underground_car != car:
		underground_car.basement_ground = null
	if car:
		car.basement_ground = ground
		if not ground in car.get_collision_exceptions(): car.add_collision_exception_with(ground)
	underground_car = car
	below = inside

func lift(i: int) -> void:
	var car := world.player.riding
	var at := GARAGE+Vector3(0 if car else 4,5.5*i+0.08,0)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = BoxShape3D.new()
	q.shape.size = Vector3(4,3,7) if car else Vector3(0.9,2,0.9)
	q.transform.origin = world.city.to_global(at+Vector3.UP*1.6)
	var exclude: Array[RID] = [world.player.get_rid(),world.wild.get_node("碰撞").get_rid()]
	if car: exclude.append(car.get_rid())
	q.exclude = exclude
	if not world.player.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():
		section("升降台被占用，请先移开车辆")
		return
	close()
	if car:
		car.global_transform = Transform3D(Basis(Vector3.UP,-PI/2),world.city.to_global(at))
	world.player.global_position = world.city.to_global(at)
	world.player.look_to(PI,0)
	_physics_process(0)

func unlock(bike: DriveVehicle) -> void:
	var p := world.player
	if not p.is_on_floor() or absf(here().y)>1.2:
		section("请到街面解锁")
		return
	var at := Transform3D(Basis(Vector3.UP,p.cam.global_rotation.y+PI/2),p.global_position+Vector3.UP*0.07)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = bike.get_node("形状").shape
	q.transform = at*bike.get_node("形状").transform
	q.exclude = [p.get_rid(),bike.get_rid()]
	if not p.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():
		section("空间不足，请到开阔处解锁")
		return
	close()
	bike.global_transform = at
	bike.service()
	bike.use()

func hail(taxi: Node3D) -> void:
	hailed = taxi
	taxis()

func taxis() -> void:
	reset_list()
	action("‹   返回",home)
	section("街边扬招    /    选择目的地" if hailed else "出租车    /    可先在地图标记目的地")
	if atlas.target.is_finite() and (atlas.target-base).length()<21000:
		var q: Vector2 = atlas.target-base
		action("前往地图标记附近道路",start.bind("出租车","地图标记",[["地图标记",Vector3(q.x,0,q.y)]]))
	var choices := HUBS.duplicate()
	choices["新华广场"] = world.city.get_node("进城的地方").position
	for name_key in ["星河中学","星河高级中学","星河小学","星河幼儿园","城市的家","星河大学北门"]:
		if atlas.places.has(name_key):
			var pt: Vector2 = atlas.places[name_key]-base
			choices[name_key] = Vector3(pt.x,0.2,pt.y)
	for title in choices:
		action(title+"    %.1f km"%(here().distance_to(choices[title])/1000),start.bind("出租车",title,[[title,choices[title]]]))
	for stop in bus_stops:
		action("公交站    "+stop[0],start.bind("出租车",stop[0],[stop]))
const LINES := preload("res://脚本/公交线路.gd").LINES
var routes := {}

# 公交轨迹通常落在车道中，按道路宽度把站亭挪到顺行一侧的人行道上。
func shelter(point: Vector3, axis: Vector2) -> Vector3:
	var pos := base+flat(point)
	var center := Vector2i((pos/500.0).floor())
	var best := 35.0
	var result := point+Vector3(-axis.y,0,axis.x)*8
	for x in range(-1,2):
		for z in range(-1,2):
			for i in flow.net.tiles.get(center+Vector2i(x,z),[]):
				var e: int = i*2
				var dir: Vector2 = flow._direction(e)
				if dir.dot(axis)<0: dir = -dir
				if dir.dot(axis)<0.75 or flow.net.widths[i]<5.5: continue
				var closest := Geometry2D.get_closest_point_to_segment(pos,flow._start(e),flow._start(e^1))
				var score := pos.distance_to(closest)+10*(1-dir.dot(axis))
				if score>=best: continue
				best = score
				var p: Vector2 = closest-base-dir.orthogonal()*(flow.net.widths[i]*0.5+2)
				result = Vector3(p.x,0.12,p.y)
	return result

func build_stops() -> void:
	for title in LINES:
		var route := []
		var number: String = title.get_slice("(",0)
		for row in LINES[title]:
			var point := Vector3(row[1],0.22,row[2])
			var stop := [row[0],point,row[3]]
			route.append(stop)
			var key := "公交 · "+str(row[0])
			if not atlas.places.has(key): atlas.places[key] = base+flat(point)
			var shared := false
			for old in bus_stops:
				if old[1].distance_to(point)<10:
					shared = true
					break
			if shared: continue
			bus_stops.append(stop)
			var axis := Vector2.RIGHT
			if row[3].size()>=2: axis = Vector2(row[3][-2],row[3][-1]).direction_to(flat(point))
			elif LINES[title].size()>1:
				var next: Array = LINES[title][1]
				axis = flat(point).direction_to(Vector2(next[1],next[2]))
			var site := shelter(point,axis)
			if point.distance_to(AIR)<70: site = AIR+Vector3(22,0,16)
			world.city.clear_site(Transform3D(Basis.IDENTITY,site),Vector2(3,3))
			models.signpost(models,site,row[0],number,open,0.0 if site.distance_to(AIR)<70 else atan2(axis.y,-axis.x))
		routes[title] = route

func bus_menu() -> void:
	section("公交    /    300 米内可候车")
	var nearest: Array
	var best := INF
	for title in routes:
		var route: Array = routes[title]
		var found := -1
		var radius := 300.0
		for i in route.size()-1:
			var d := here().distance_to(route[i][1])
			if d < best:
				nearest = route[i]
				best = d
			if d < radius:
				found = i
				radius = d
		if found >= 0:
			action("%s  ·  %s  %d m   →  %s"%[title.get_slice("(",0),route[found][0],roundi(radius),route[-1][0]],destinations.bind(title,found))
	action("导航到最近车站    %s  %d m"%[nearest[0],roundi(best)],navigate.bind(nearest[1],nearest[0]))
	action("浏览全部线路",directory)

func directory() -> void:
	reset_list()
	action("‹   返回",home)
	for title in routes:
		action(title,stations.bind(title))

func stations(title: String) -> void:
	reset_list()
	action("‹   返回线路",directory)
	for stop in routes[title]:
		action("导航    "+stop[0],navigate.bind(stop[1],stop[0]))

func destinations(title: String, index: int) -> void:
	reset_list()
	action("‹   返回",home)
	var route: Array = routes[title]
	section(title+"    /    选择下车站")
	for j in range(index+1,route.size()):
		action("%d 站    %s"%[j-index,route[j][0]],board.bind(title,index,j))

func board(title: String, from: int, to: int) -> void:
	var route: Array = routes[title]
	world.player.global_position = world.city.to_global(route[from][1])
	start("公交",title.get_slice("(",0),route.slice(from+1,to+1))

func make_path() -> PackedVector3Array:
	var goal: Vector3 = stops[0][1]
	var points := PackedVector3Array()
	match kind:
		"公交":
			points.append(here())
			var coords: Array = stops[0][2]
			for i in range(0,coords.size(),2):
				points.append(Vector3(coords[i],0.18,coords[i+1]))
			points.append(goal)
		"出租车":
			var road: PackedVector3Array = flow.taxi_path(flat(hailed.position) if hailed else base+flat(here()),base+flat(goal))
			for pt in road:
				points.append(Vector3(pt.x-base.x,pt.y,pt.z-base.y))
			if points.size() > 0 and stops[0][0] == "地图标记": stops[0][1] = points[-1]
		"普速","高铁":
			# 取自市区京包铁路折线
			points = PackedVector3Array([Vector3(-185,0.3,-1097),Vector3(516,0.3,-1061),Vector3(750,0.3,-1075),Vector3(1452,0.3,-1261),Vector3(4231,0.3,-2065),Vector3(6719,0.3,-2794),Vector3(7549,0.3,-3073),Vector3(8191,0.3,-3278)])
			if goal == WEST: points.reverse()
		"飞机":
			points.append(AIR+Vector3(-750,2,-130))
			points.append(AIR+Vector3(-50,2,-130))
			# 向东起飞，绕至跑道西侧，接地后保留滑跑距离。
			for i in range(0,97):
				var a := i*TAU/96
				var altitude := 2+1150*sin(a/2)
				points.append(AIR+Vector3(-50+5100*sin(a),altitude,-130-5100*(1-cos(a))))
			points.append(AIR+Vector3(790,2,-130))
	return points

func start(mode: String, title: String, itinerary: Array) -> void:
	kind = mode
	line = title
	stops = itinerary
	path = make_path()
	if path.size()<2:
		section("附近没有连通的道路，请换一个上车点或目的地")
		return
	shade.hide()
	get_tree().paused = false
	riding = true
	world.player.locked = true
	coach = models.coach(kind,title)
	models.add_child(coach)
	camera.current = true
	status.show()
	quick = false
	distance = 0
	begin_leg()

func begin_leg() -> void:
	segment = 1
	speed_now = 0
	leg_left = 0
	for i in path.size()-1: leg_left += path[i].distance_to(path[i+1])
	wait = 2.5 if kind == "出租车" and not hailed else 1.5
	if kind == "出租车" and hailed: hailed.hide()
	hailed = null
	coach.position = path[0]
	for pt in path:
		if flat(path[0]).distance_to(flat(pt))>0.01:
			coach.look_at(models.to_global(pt))
			break
	follow()

func follow() -> void:
	world.player.global_position = coach.global_position
	var far_view := kind in ["普速","高铁","飞机"]
	var offset := Vector3(17,10,32) if far_view else Vector3(3.8,4.4,11)
	if kind in ["普速","高铁"]: offset = Vector3(22,12,-20)
	camera.position = coach.transform*offset
	camera.look_at(coach.global_position+Vector3.UP*1.5)

func skip() -> void:
	if riding: quick = true

func _process(dt: float) -> void:
	if not riding or get_tree().paused: return
	var speed: float = {"出租车":14,"公交":11,"普速":32,"高铁":72,"飞机":155}[kind]
	var road := kind in ["公交","出租车"]
	if road and flow.rush(): speed *= 0.6
	var word := ("下一站  " if kind=="公交" else "前往  ")+str(stops[0][0])
	if wait>0:
		wait -= dt
		word = "出租车接驾中" if kind=="出租车" else "停靠中    "+word
	var step := minf(dt,0.1)*4
	var limit := INF
	if road and not quick and wait<=0:
		limit = flow.stop_distance(world.where(),-coach.basis.z,5.0 if kind=="公交" else 2.2)
		speed = minf(speed,sqrt(10.0*limit))
		if limit<0.5: word = "等候信号灯    "+word
	var decel := 4.5 if road else (5.0 if kind=="飞机" else 1.8)
	speed = minf(speed,maxf(0.5,sqrt(2*decel*leg_left)))
	var accel := 3.0 if road else (4.5 if kind=="飞机" else 1.5)
	speed_now = move_toward(speed_now,speed if wait<=0 else 0.0,step*(decel if speed_now>speed else accel))
	var budget := INF if quick else minf(limit,speed_now*step)
	while segment < path.size() and budget>0:
		var target := path[segment]
		var meters := coach.position.distance_to(target)
		if meters>0.01:
			var heading := coach.position.direction_to(target)
			coach.rotation.y = rotate_toward(coach.rotation.y,atan2(-heading.x,-heading.z),dt*5)
			if kind == "飞机":
				coach.rotation.x = rotate_toward(coach.rotation.x,asin(heading.y),dt*0.45)
		coach.position = target if budget>=meters else coach.position.move_toward(target,budget)
		distance += minf(budget,meters)
		leg_left = maxf(0,leg_left-minf(budget,meters))
		budget -= meters
		if budget>=0: segment += 1
	follow()
	status.text = "  %s   ·   %s   /   %.1f km    %d km/h    点击或回车到下一站  "%[line,word,distance/1000,roundi(speed_now*3.6)]
	if segment < path.size(): return
	var stop: Array = stops.pop_front()
	quick = false
	if not stops.is_empty():
		path = make_path()
		begin_leg()
		return
	riding = false
	world.player.global_position = world.city.to_global(stop[1]+Vector3.UP*0.3)
	world.city.follow(world.player.global_position)
	world.player.cam.current = true
	world.player.locked = false
	coach.queue_free()
	coach = null
	Input.mouse_mode = previous_mouse
	hide()
	world.notice.emit("已到达   "+str(stop[0]))

