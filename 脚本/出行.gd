extends Control
## 站牌、车站和行程使用市区局部坐标。只在查询路网和导航时转换到村庄坐标。
const Models := preload("res://脚本/交通设施.gd")
const Look := preload("res://脚本/界面样式.gd")
const GARAGE := Vector3(213,0.18,-127)
const AIR := Vector3(12950,0.16,-3870)
const WEST := Vector3(-185,0.16,-1030)
const EAST := Vector3(8230,0.16,-3190)
const HUBS := {"枕川站":WEST,"枕川东站":EAST,"素塔机场":AIR,"星华停车楼":GARAGE+Vector3(0,0,17)}
var world: Travel
var atlas
var flow
var models := Models.new()
var airport_service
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
var fleet            # 公交.gd
var planner
var railway: Node3D
var journey := {}    # 正在引路的行程：{legs, step, title, at}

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
	world.city.clear_site(Transform3D(Basis.IDENTITY,AIR+Vector3(18,0,-22)),Vector2(95,43))
	var port := models.airport(models,AIR)
	airport_service = preload("res://脚本/素塔机场.gd").new()
	airport_service.setup(world,atlas,port)
	for title in HUBS:
		atlas.places[title+" · 出行"] = base+flat(HUBS[title])
		if title != "星华停车楼": models.signpost(models,HUBS[title]+Vector3(-12,0,-4),title,"航站楼" if title=="素塔机场" else "铁路",open)
	var plaza: Node3D = world.city.get_node("进城的地方")
	for i in 2:
		var bike := models.bike(i==1)
		bike.transform = plaza.transform.translated_local(Vector3(-12-2*i,0,-18))
		models.add_child(bike)
		bikes.append(bike)
	models.add_child(camera)
	camera.far = 12000
	camera.current = false
	fleet = flow.buses
	planner = preload("res://脚本/公交查询.gd").new(fleet)
	atlas.fleet = fleet
	fleet.boarded.connect(_boarded)
	fleet.called.connect(_called)
	fleet.left_bus.connect(_alighted)
	railway = preload("res://脚本/铁路系统.gd").new()
	world.city.add_child(railway)
	railway.setup(world,atlas,world.player)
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
	heading.text = "月城出行　/　枕川"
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
	back.text = "关闭" if preload("res://脚本/设置.gd").mobile() else "关闭     P"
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
	if fleet.napping: return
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
		if not car: bus_menu()
		section("打车、骑行、铁路　·　进城后使用")
		return
	var delta := here()-GARAGE
	if absf(delta.x)<17 and absf(delta.z)<22:
		section("星华停车楼    /    人车升降机")
		for i in [-1,0,1,2]:
			action(["1F   街面","2F   停车","3F   停车","B1   地下停车场"][i],lift.bind(i))
		if absf(delta.y)>3: return
	if car:
		action("导航至星华停车楼",navigate.bind(HUBS["星华停车楼"],"星华停车楼"))
		return
	section("早晚高峰   ·   车流缓慢" if flow.rush() else "市区   ·   平峰")
	hailed = null
	action("手机打车   /   选择目的地",taxis)
	var taxi: Node3D = flow.nearby_taxi()
	if taxi: action("招手拦车    ·    附近有空车",hail.bind(taxi))
	for title in ["枕川站","枕川东站","素塔机场"]:
		if here().distance_to(HUBS[title])>110: continue
		if title == "素塔机场":
			action("素塔机场 · 本场观光往返（前往航站楼办理）",start.bind("飞机","观光航班",[["素塔机场",AIR]]))
		else:
			for train in ["普速","高铁"]:
				action(train+" · 步行前往实体售票厅",railway_guide.bind(title,train))
	bus_menu()
	section("共享骑行    /    下车自动还车")
	for bike in bikes:
		action("解锁    "+bike.model,unlock.bind(bike))
	section("交通枢纽    /    步行导航")
	for title in HUBS: action(title,navigate.bind(HUBS[title],title))

func railway_guide(origin: String, mode: String) -> void:
	close()
	railway.navigate(origin,mode)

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
	choices["星华广场"] = world.city.get_node("进城的地方").position
	for name_key in ["星河中学","星河高级中学","星河小学","星河幼儿园","城市的家","星河大学北门"]:
		if atlas.places.has(name_key):
			var pt: Vector2 = atlas.places[name_key]-base
			choices[name_key] = Vector3(pt.x,0.2,pt.y)
	for title in choices:
		action(title+"    %.1f km"%(here().distance_to(choices[title])/1000),start.bind("出租车",title,[[title,choices[title]]]))
	for q in near_stops(6):
		var at: Vector3 = fleet.spots[q[1]]
		action("公交站    "+fleet.names[q[1]],start.bind("出租车",fleet.names[q[1]],[[fleet.names[q[1]],Vector3(at.x-base.x,at.y,at.z-base.y)]]))

# ───────── 公交 ─────────
# 面板只管查和引路。车在街上按线路跑，要自己走到站台，等车来了从前门上。
func spot() -> Vector2: return flat(world.where())

func near_stops(count: int, reach := 1200.0) -> Array:
	var r := []
	var seen := {}
	for q in fleet.stops.around(spot(),reach):
		if seen.has(fleet.names[q[1]]): continue
		seen[fleet.names[q[1]]] = true
		r.append(q)
		if r.size()>=count: break
	return r

func note(words: String) -> void:
	var label := Label.new()
	label.text = words
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size",18)
	label.add_theme_color_override("font_color",Look.INK)
	list.add_child(label)

func numbers(ids: PackedInt32Array, most := 7) -> String:
	var names := []
	for id in ids:
		if not fleet.lines[id].n in names: names.append(fleet.lines[id].n)
	return "、".join(names.slice(0,most))+(" 等 %d 条"%names.size() if names.size()>most else "")

func bus_menu() -> void:
	section("公交    /    走到站台等车，前门上后门下")
	if not journey.is_empty(): action("结束引路    "+journey.title,stop_guide)
	action("怎么坐公交去…",ways)
	var near := near_stops(3)
	for q in near:
		action("走到  %s    %d m    %s"%[fleet.names[q[1]],roundi(q[0]),numbers(fleet.served[q[1]],3)],navigate_stop.bind(q[1]))
	if near.is_empty(): note("一公里内没有公交站")
	action("查线路、查站点",finder)

func navigate_stop(i: int) -> void:
	var at: Vector3 = fleet.stops.waiting_at(i)
	close()
	atlas.navigate(flat(at),fleet.names[i])

func ways() -> void:
	reset_list()
	action("‹   返回",home)
	section("坐公交去哪儿    /    也可以先在地图上标记")
	if atlas.target.is_finite() and journey.is_empty(): action("地图标记    "+atlas.destination,advise.bind(atlas.target,atlas.destination))
	var choices := {"星兜沟":Vector2(0,20)}
	for title in HUBS: choices[title] = base+flat(HUBS[title])
	for title in ["星华广场","出生的家","城市的家","星河幼儿园","星河小学","星河中学","星河高级中学","星河大学北门","附属医院","朔原博物院"]:
		if atlas.places.has(title): choices[title] = atlas.places[title]
	for title in choices:
		var d := spot().distance_to(choices[title])
		if d>300: action("%s    %.1f km"%[title,d/1000],advise.bind(choices[title],title))
	action("找别的站点",finder)

func finder() -> void:
	reset_list()
	action("‹   返回",home)
	section("线路和站点    /    %d 条线，%d 个站台"%[fleet.lines.size(),fleet.names.size()])
	var field := LineEdit.new()
	field.placeholder_text = "输入站名或几路车，比如 博物院、4路"
	field.add_theme_font_size_override("font_size",20)
	field.custom_minimum_size.y = 46
	var paper := StyleBoxFlat.new()
	paper.bg_color = Look.SLIP
	paper.border_color = Look.INK
	paper.set_border_width_all(2)
	paper.set_content_margin_all(10)
	for state in ["normal","focus"]: field.add_theme_stylebox_override(state,paper)
	field.add_theme_color_override("font_color",Look.INK)
	field.add_theme_color_override("font_placeholder_color",Look.WORN)
	field.add_theme_color_override("caret_color",Look.INK)
	list.add_child(field)
	var found := VBoxContainer.new()
	found.add_theme_constant_override("separation",8)
	list.add_child(found)
	field.text_changed.connect(_search.bind(found))
	field.grab_focus()

func _search(words: String, found: VBoxContainer) -> void:
	for child in found.get_children():
		found.remove_child(child)
		child.queue_free()
	var top := list
	list = found        # 借用 action、section 往结果栏里加
	var r: Dictionary = planner.search(words)
	for id in r.lines: action("%s    →  %s"%[fleet.lines[id].n,fleet.bound(fleet.lines[id])],route_page.bind(id))
	for i in r.stops: action("%s    %s"%[fleet.names[i],numbers(fleet.served[i],4)],advise.bind(flat(fleet.spots[i]),fleet.names[i]))
	if r.lines.is_empty() and r.stops.is_empty() and words.strip_edges(): note("没找到「%s」"%words.strip_edges())
	list = top

func route_page(id: int) -> void:
	reset_list()
	action("‹   返回",finder)
	var line: Dictionary = fleet.lines[id]
	section("%s    开往 %s"%[line.n,fleet.bound(line)])
	note("首班 %s　末班 %s　票价 %d 元　%d 站　%.1f 公里%s"%[fleet.stops.clock_text(line.from),fleet.stops.clock_text(line.to),line.fare,line.stops.size(),
		(line.at[-1]-line.at[0])/1000,"　补充线路，现实中没有" if line.own else ""])
	for other in fleet.lines.size():
		if other!=id and fleet.lines[other].n==line.n: action("看对向    →  "+fleet.bound(fleet.lines[other]),route_page.bind(other))
	for i in line.stops.size():
		action("%d    %s"%[i+1,fleet.names[line.stops[i]]],advise.bind(flat(fleet.spots[line.stops[i]]),fleet.names[line.stops[i]]))

func leg_text(leg: Dictionary) -> String:
	var line: Dictionary = fleet.lines[leg.line]
	return "%s（往 %s）　%s 上车　坐 %d 站　%s 下车　%d 元"%[line.n,fleet.bound(line),fleet.names[line.stops[leg.on]],leg.off-leg.on,fleet.names[line.stops[leg.off]],line.fare]

func advise(to: Vector2, title: String) -> void:
	reset_list()
	action("‹   返回",ways)
	section("去  "+title)
	var r: Dictionary = planner.plan(spot(),to)
	if r.is_empty():
		note("这会儿没有能到的公交。末班车多在晚上九点前后，天亮再来，或者先打车。")
		return
	if r.legs.is_empty():
		note("离得近，走过去更快，约 %d 分钟。"%maxi(1,roundi(r.walk/60)))
		action("步行导航",func() -> void:
			close()
			atlas.navigate(to,title))
		return
	var last := spot()
	for leg in r.legs:
		var line: Dictionary = fleet.lines[leg.line]
		var on := flat(fleet.spots[line.stops[leg.on]])
		note("步行 %d 米到 %s"%[roundi(last.distance_to(on)*1.2/10)*10,fleet.names[line.stops[leg.on]]])
		note("● "+leg_text(leg))
		last = flat(fleet.spots[line.stops[leg.off]])
	note("下车步行 %d 米到 %s"%[roundi(last.distance_to(to)*1.2/10)*10,title])
	note("全程约 %d 分钟，换乘 %d 次。车上可以坐下眯一会儿，睁眼就到。"%[maxi(1,roundi(r.seconds/60)),r.legs.size()-1])
	action("开始引路",begin_guide.bind(r.legs,to,title))

## 引路：先走到站台，上了车提醒在哪下，下了车接着指下一段
func begin_guide(legs: Array, to: Vector2, title: String) -> void:
	if visible: close()
	journey = {legs=legs,step=0,title=title,at=to}
	_lead()

func stop_guide() -> void:
	journey = {}
	fleet.guide = {}
	atlas.clear()
	if visible: home()

func _lead() -> void:
	if journey.step>=journey.legs.size():
		var goal := journey
		journey = {}
		fleet.guide = {}
		atlas.navigate(goal.at,goal.title)
		world.notice.emit("公交坐完了　走过去就是 "+goal.title)
		return
	var leg: Dictionary = journey.legs[journey.step]
	var line: Dictionary = fleet.lines[leg.line]
	fleet.guide = {line=leg.line,off=leg.off}
	atlas.navigate(flat(fleet.stops.waiting_at(line.stops[leg.on])),fleet.names[line.stops[leg.on]])
	world.notice.emit("去 %s 站台等 %s，往 %s 方向"%[fleet.names[line.stops[leg.on]],line.n,fleet.bound(line)])

func _boarded(line: Dictionary) -> void:
	if journey.is_empty(): return
	var leg: Dictionary = journey.legs[journey.step]
	var off: int = fleet.lines[leg.line].stops[leg.off]
	# 别的线也到那一站，一样算坐对了
	var id: int = fleet.aboard.id
	var index: int = line.stops.find(off,fleet.aboard.next)
	if index<0:
		world.notice.emit("这是 %s，不到 %s，下一站可以下车"%[line.n,fleet.names[off]])
		return
	fleet.guide = {line=id,off=index}
	atlas.navigate(flat(fleet.spots[off]),fleet.names[off])
	world.notice.emit("坐对了　%d 站后在 %s 下车"%[index-fleet.aboard.next+(0 if fleet.aboard.dwell>=0 else 1),fleet.names[off]])

func _called(platform: int) -> void:
	if journey.is_empty(): return
	var leg: Dictionary = journey.legs[journey.step]
	if platform==fleet.lines[leg.line].stops[leg.off]: world.notice.emit("%s 到了　该下车了，走后门"%fleet.names[platform])

func _alighted() -> void:
	if journey.is_empty(): return
	var leg: Dictionary = journey.legs[journey.step]
	var off: Vector3 = fleet.spots[fleet.lines[leg.line].stops[leg.off]]
	if spot().distance_to(flat(off))<90:
		journey.step += 1
		_lead()
	else:
		# 提前下了，或者坐过了：从这儿重新算
		var r: Dictionary = planner.plan(spot(),journey.at)
		if r.is_empty(): stop_guide()
		else: begin_guide(r.legs,journey.at,journey.title)

func make_path() -> PackedVector3Array:
	var goal: Vector3 = stops[0][1]
	var points := PackedVector3Array()
	match kind:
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
	# 历史面板/脚本入口同样只做实体客运导航，不能跳过买票、检票和上车。
	if mode in ["普速","高铁"]:
		if not world.in_city:
			close()
			world.notice.emit("进城后请到实体铁路站售票处办理。")
			return
		var origin := "枕川站" if here().distance_to(WEST)<=here().distance_to(EAST) else "枕川东站"
		railway_guide(origin,mode)
		return
	# 航班不再通过面板跳过现场流程，保留出行入口作实体机场导航。
	if mode == "飞机":
		close()
		airport_service.guide()
		return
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
	gaze = Vector2(0.12,-0.10)
	outside = false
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

## 打车坐在后排右边，鼠标转头看窗外，V 切到车外看
var gaze := Vector2.ZERO
var outside := false
func pan(delta: Vector2) -> void:
	gaze.x = wrapf(gaze.x-delta.x*0.0025,-PI,PI)
	gaze.y = clampf(gaze.y-delta.y*0.0025,-1.0,0.9)

func _input(e: InputEvent) -> void:
	if not riding or kind != "出租车" or get_tree().paused: return
	if e is InputEventMouseMotion:
		if e.device != InputEvent.DEVICE_ID_EMULATION: pan(e.relative)
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode==KEY_V:
		outside = not outside
		follow()
		get_viewport().set_input_as_handled()

func follow() -> void:
	world.player.global_position = coach.global_position
	if kind == "出租车" and not outside:
		camera.position = coach.transform*Vector3(0.345,1.13,0.86)
		camera.rotation = Vector3(gaze.y,coach.rotation.y+gaze.x,0)
		return
	var far_view := kind in ["普速","高铁","飞机"]
	var offset := Vector3(17,10,32) if far_view else Vector3(3.8,4.4,11)
	if kind in ["普速","高铁"]: offset = Vector3(22,12,-20)
	camera.position = coach.transform*offset
	camera.look_at(coach.global_position+Vector3.UP*1.5)

func skip() -> void:
	if riding: quick = true

func _process(dt: float) -> void:
	if not riding or get_tree().paused: return
	var speed: float = {"出租车":14,"普速":32,"高铁":72,"飞机":155}[kind]
	var road := kind == "出租车"
	if road and flow.rush(): speed *= 0.6
	var word := "前往  "+str(stops[0][0])
	if wait>0:
		wait -= dt
		word = "出租车接驾中" if kind=="出租车" else "停靠中    "+word
	var step := minf(dt,0.1)*4
	var limit := INF
	if road and not quick and wait<=0:
		limit = flow.stop_distance(world.where(),-coach.basis.z,2.2)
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
	status.text = "  %s   ·   %s   /   %.1f km    %d km/h    点击或回车到下一站%s  "%[line,word,distance/1000,roundi(speed_now*3.6),"    V 车内车外" if kind=="出租车" else ""]
	if preload("res://脚本/设置.gd").mobile():
		status.text = "  %s · %s / %.1f km · %d km/h  "%[line,word,distance/1000,roundi(speed_now*3.6)]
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

