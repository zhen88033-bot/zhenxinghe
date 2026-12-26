extends Control

signal closed
signal arrived(message: String)
const Network := preload("res://脚本/路网.gd")
const PillowGuide := preload("res://脚本/寻枕.gd")
# 纸本地图：麻纸底、土色路、墨字；路线用搪瓷蓝，目标和虚线用压暗的灯泡黄，“我”是一枚红箭头。
const INK := Color("23201c")
const GOLD := Color("b8780f")
const MINT := Color("1f3e7a")
const PAPER := Color("efe6d2")
const SLIP := Color("f7f0e0")
const RED := Color("b8322a")
const MUTED := Color("5c5347")
const THEME := preload("res://资源/界面主题.tres")
const TEAL := Color("17706a")  # 公交站
const MINI := Vector2(248,248)
var network: Network
var travel: Travel
var expanded := false
var stops := {}
var places := {}
var _minor := {}   # 全市的幼儿园、实验小学太多，最后写，不抢站名、医院的地方
var shortcuts := {}
var target := Vector2.INF
var destination := ""
var path := PackedVector2Array()
var origin := Vector2.ZERO
var here := Vector2.ZERO
var preferences := {}
var zoom := 1.0
var yaw := 0.0
var remaining := 0.0
var _last := Vector2.INF
var _flying := false
var _age := 0.0
var _press := Vector2.INF
var _drag := false
var touch := preload("res://脚本/设置.gd").mobile()
var _buttons := HBoxContainer.new()
var _labels := {}
var _warning := ""
var _city: Vector2
var _campus: Node3D
var _campus_origin: Vector2
var guide: PillowGuide
var fleet            # 公交.gd，出行.gd 接上
var _halts := {}     # 图上写着名字的公交站
var _indoors := false
var _route_end := Vector2.INF

func flat(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)

func setup(world: Travel) -> void:
	network = Network.new()
	travel = world
	_city = flat(world.city.position)
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE
	var root := world.get_parent()
	guide = PillowGuide.new()
	get_parent().add_child(guide)
	guide.setup(world)
	world.dream.changed.connect(func(_asleep): if seeking_pillow(): clear())
	shortcuts = {"东院大门":flat(root.get_node("东院").to_global(Vector3(11.5,0,15))),
		"星河枕":flat(root.get_node("星河枕").position),"十字路口":flat(root.get_node("村子/地名/十字路口").global_position),
		"星华广场":_city+flat(world.city.get_node("进城的地方").position)}
	if travel.house:
		var gate: Node3D = travel.house.get_node("家楼下")
		shortcuts["城市的家"] = _city+flat(travel.house.transform*gate.position)
	var school: Node3D = travel.city.get_node("星河中学")
	shortcuts["星河中学"] = _city+flat(school.transform*(school.get_node("校门口") as Node3D).position)
	school = travel.city.get_node("星河高级中学")
	shortcuts["星河高级中学"] = _city+flat(school.transform*(school.get_node("校门口") as Node3D).position)
	_campus = travel.city.get_node("星河大学南校区")
	_campus_origin = _city+flat(_campus.position)
	shortcuts["星河大学北门"] = _campus_point(flat(_campus.get_node("北门").position))
	places = shortcuts.duplicate()
	var primary: Node3D = travel.city.get_node("星河小学")
	places["星河小学"] = _city+flat(primary.transform*(primary.get_node("校门口") as Node3D).position)
	for i in travel.city.schools.sites.size():
		places[travel.city.schools.sites[i].name] = _city+travel.city.schools.door(i)
		_minor[travel.city.schools.sites[i].name] = true
	var garden: Node3D = travel.city.get_node("星河幼儿园")
	places["星河幼儿园"] = _city+flat(garden.transform*(garden.get_node("园门口") as Node3D).position)
	for p: Dictionary in travel.city.juniors.campuses(travel.city.places):   # 各片补的初中、高中，指到校门外几步
		places[p.n] = _city+Vector2(p.gx,p.gz)+Vector2(sin(p.gyaw),cos(p.gyaw))*6
	for q in preload("res://脚本/幼儿园选址.gd").LIST:
		places[q[0]] = _city+Vector2(q[1],q[2])
		_minor[q[0]] = true
	for title in preload("res://脚本/街区.gd").DEST:
		places[title] = _city+preload("res://脚本/街区.gd").DEST[title]
	var landmarks := {"星河大学东门":Vector2(486,482),"卓越楼":Vector2(0,334),"南区食堂":Vector2(-75,248),
		"星河大学图书馆":Vector2(-104,487),"星河大学体育馆":Vector2(276,379),"交通楼":Vector2(-60,646),
		"艺术楼":Vector2(137,510),"创业楼":Vector2(-1018,77),"星河大学西院":Vector2(-396,175)}
	for title in landmarks: places[title] = _campus_point(landmarks[title])
	places["天隼起降点"] = flat(world.wild.get_node("天隼").position)
	for station in Network.DATA.get_meta("stations"):
		var title := Network.station_name(station[0])
		if places.has(title): continue
		places[title] = _city+Vector2(station[1],station[2])
	shortcuts["枕川东站"] = places["枕川东站"]
	var names: PackedStringArray = world.wild.get_meta("names")
	var spots: PackedVector2Array = world.wild.get_meta("spots")
	for i in names.size():
		if not places.has(names[i]): places[names[i]] = spots[i]
	theme = THEME
	add_child(_buttons)
	_buttons.add_theme_constant_override("separation",5)
	var labels := ["我的位置"] + shortcuts.keys() + ["查看全程","取消导航"]
	labels.append_array(["＋","－","返回"] if touch else ["返回  N"])
	for label in labels:
		var button := Button.new()
		button.text = " "+label+" " if touch else "  "+label+"  "
		if touch: button.custom_minimum_size = Vector2(70,55)
		button.focus_mode = FOCUS_NONE
		button.add_theme_font_size_override("font_size",19)
		for state in ["normal","hover","pressed","hover_pressed","disabled"]:
			var style: StyleBox = THEME.get_stylebox(state,"Button").duplicate()
			style.content_margin_left = 12
			style.content_margin_right = 12
			style.content_margin_top += 4
			style.content_margin_bottom += 4
			if state == "disabled": style.chipped = false
			button.add_theme_stylebox_override(state,style)
		if label == "取消导航": button.add_theme_color_override("font_color",RED)
		button.pressed.connect(_action.bind(label))
		_buttons.add_child(button)
	resized.connect(_layout)
	set_expanded(false)

func _layout() -> void:
	_buttons.position = Vector2((size.x-_buttons.size.x)/2,14)

func set_expanded(value: bool) -> void:
	_warning = ""
	expanded = value
	_press = Vector2.INF
	_buttons.visible = value
	if expanded:
		show()
		modulate.a = 1.0
		guide.hide()
		set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_action("我的位置")
	else:
		set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
		offset_left = -MINI.x-28
		offset_right = -28
		offset_top = 64
		offset_bottom = 64+MINI.y
		_age = 1
	_layout()
	queue_redraw()

func _action(label: String) -> void:
	match label:
		"返回  N","返回": closed.emit()
		"＋","－": zoom = clampf(zoom*(1.5 if label == "＋" else 1/1.5),0.005,18)
		"取消导航": clear()
		"我的位置":
			origin = here
			zoom = 14.0 if _indoors else (2.5 if here.length() < 1000 else 0.36)
		"查看全程":
			var end := target if target.is_finite() else _city
			var start := here if target.is_finite() else Vector2.ZERO
			var bounds := Rect2(start,Vector2.ZERO).expand(end)
			for p in path: bounds = bounds.expand(p)
			origin = bounds.get_center()
			zoom = minf(18 if _indoors else 10,minf((size.x-180)/maxf(1,bounds.size.x),(size.y-210)/maxf(1,bounds.size.y)))
		_:
			navigate(shortcuts[label],label)
			if _warning.is_empty() and target.is_finite(): _action("查看全程")
	queue_redraw()

func clear() -> void:
	_warning = ""
	target = Vector2.INF
	guide.reset()
	_indoors = false
	_route_end = Vector2.INF
	remaining = 0.0
	path.clear()
	destination = ""
	queue_redraw()

func navigate(p: Vector2, label: String) -> void:
	var player := travel.player
	var center := player.center+flat(travel.origin())
	if p.distance_to(center) > player.max_radius:
		_warning = "梦里只能在村内导航" if travel.dream.state != Dream.AWAKE else "目标超出活动范围"
		queue_redraw()
		return
	_warning = ""
	guide.reset()
	_indoors = false
	target = p
	destination = label
	_last = Vector2.INF
	path.clear()
	_route()
	queue_redraw()

func seeking_pillow() -> bool:
	return destination == "星河枕" and target == shortcuts["星河枕"]

func _route() -> void:
	if not target.is_finite(): return
	if travel.dream.state == Dream.DREAMING and target.distance_to(travel.player.center)>travel.player.max_radius:
		clear()
		return
	_route_end = target
	var flying := travel.player.flying or travel.player.riding is SkyFalcon
	if seeking_pillow():
		# 窗外和屋顶离枕头都不到三米，需真正能互动才算到达。
		if travel.player.target == guide.pillow and not travel.player.locked:
			var use := "对准星河枕点互动" if touch else "对准星河枕按 E"
			var wait := "点更多，按住快进拨到天黑" if touch else "天还亮着，按住 X 拨到天黑"
			arrived.emit(use if travel.dream.sleepy() else wait)
			clear()
			return
		var indoor_path := guide.route(here)
		if _indoors and indoor_path.is_empty(): path.clear()
		_indoors = not indoor_path.is_empty()
		if _indoors:
			_last = Vector2.INF
			path = indoor_path
			remaining = 0
			for i in path.size()-1: remaining += path[i].distance_to(path[i+1])
			return
		_route_end = guide.entry
	var direct := here.distance_to(_route_end)
	if not seeking_pillow() and direct <= (8 if travel.player.riding else 3) and (not flying or absf(travel.player.global_position.y) < 15):
		arrived.emit("已到达 · "+destination)
		clear()
		return
	if flying != _flying or _last.distance_to(here) >= (9 if travel.player.riding else 2):
		_last = here
		_flying = flying
		if flying or direct <= 18:
			path.clear()
		elif not _follow_path():
			path = network.route(here,_route_end)
	remaining = direct
	if not path.is_empty():
		remaining = here.distance_to(path[0])+_route_end.distance_to(path[-1])
		for i in path.size()-1: remaining += path[i].distance_to(path[i+1])
		if remaining > direct*3:
			path.clear()
			remaining = direct

# 沿原路线行进时只裁掉已走过的路段，偏离后才重新寻路。
func _follow_path() -> bool:
	var nearest := 12.0 if travel.player.riding else 4.0
	var segment := -1
	var snap := Vector2.ZERO
	for i in mini(12,path.size()-1):
		var p := Geometry2D.get_closest_point_to_segment(here,path[i],path[i+1])
		if here.distance_to(p) < nearest:
			nearest = here.distance_to(p)
			segment = i
			snap = p
	if segment < 0: return false
	path = path.slice(segment)
	path[0] = snap
	return true

func update_map(dt: float, hud: bool) -> void:
	visible = expanded or (hud and preferences.get("minimap", true))
	modulate.a = 1.0 if expanded else preferences.get("map_opacity", 100) / 100.0
	if not hud: guide.hide()
	_age += dt
	if _age < 0.08: return
	_age = 0
	var previous := here
	var angle := yaw
	var scale_before := zoom
	here = flat(travel.where())
	yaw = -travel.player.cam.global_rotation.y
	origin = here
	zoom = 1.65 if here.length() < 1000 else 0.47
	if travel.player.riding: zoom = minf(zoom,100/(110+absf(travel.player.riding.speed)*5))
	if travel.player.flying: zoom = minf(zoom,100/(80+absf(travel.player.position.y)))
	zoom *= preferences.get("map_zoom", 100) / 100.0
	if dt < 1 and previous == here and angle == yaw and scale_before == zoom and not target.is_finite(): return
	_route()
	guide.visible = preferences.get("marker", true) and hud and not expanded and guide.point.is_finite() and not travel.player.locked
	if _indoors: zoom = clampf(105 / maxf(1, remaining), 3.5, 14.0) * preferences.get("map_zoom", 100) / 100.0
	if visible: queue_redraw()

func screen(p: Vector2) -> Vector2:
	return (p-origin)*zoom+size/2

func _input(e: InputEvent) -> void:
	if not expanded: return
	if e is InputEventKey:
		if e.pressed and not e.echo:
			# 按键在这里就截住了，轮不到设置去翻译备用键，得自己认
			var code: Key = travel.player.secondary_keys.get(e.physical_keycode, e.physical_keycode)
			if code in [KEY_N, KEY_ESCAPE]: closed.emit()
			elif code == KEY_P:
				if seeking_pillow(): clear()
				else: _action("星河枕")
		get_viewport().set_input_as_handled()
		return
	if e is InputEventMouseMotion and _press.is_finite():
		_drag = _drag or e.position.distance_to(_press)>5
		if _drag:
			origin -= e.relative/zoom
			queue_redraw()
	if not e is InputEventMouseButton: return
	if e.position.y < 70 and not _press.is_finite(): return
	var cursor: Vector2 = e.position-size/2
	var p := origin+cursor/zoom
	match e.button_index:
		MOUSE_BUTTON_RIGHT: clear()
		MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN:
			zoom = clampf(zoom*(1.4 if (e.button_index == MOUSE_BUTTON_WHEEL_UP) != preferences.get("map_scroll", false) else 1/1.4),0.005,18)
			origin = p-cursor/zoom
		MOUSE_BUTTON_LEFT:
			if e.pressed:
				_press = e.position
				_drag = false
			else:
				if _press.is_finite() and not _drag and e.position.y > 70 and e.position.y < size.y-60:
					var label := "自定义标记"
					for key in _labels:
						if _labels[key].has_point(e.position):
							label = key
							p = _points[key]
							break
					navigate(p,label)
				_press = Vector2.INF
	get_viewport().set_input_as_handled()
	queue_redraw()

func distance_text(d: float) -> String:
	return "%.1f 公里" % (d/1000) if d >= 1000 else "%d 米" % roundi(d)

func caption(p: Vector2, s: String, color := INK, font_size := 16) -> void:
	var font := ThemeDB.fallback_font
	draw_string_outline(font,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,4,SLIP)
	draw_string(font,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,color)

func _terrain() -> void:
	var area := Rect2(origin-size/(2*zoom),size/zoom)
	var step := pow(10,round(log(90/zoom)/log(10)))
	var grid := Color("e2d5b8") if preferences.get("grid", true) else Color.TRANSPARENT
	for x in range(ceili(area.position.x/step),ceili(area.end.x/step)):
		draw_line(screen(Vector2(x*step,area.position.y)),screen(Vector2(x*step,area.end.y)),grid)
	for y in range(ceili(area.position.y/step),ceili(area.end.y/step)):
		draw_line(screen(Vector2(area.position.x,y*step)),screen(Vector2(area.end.x,y*step)),grid)
	if zoom > 0.5 and area.grow(900).has_point(Vector2.ZERO):
		var roofs := network.roofs
		for i in range(0,roofs.size(),4):
			if area.grow(45).has_point(roofs[i]):
				draw_colored_polygon([screen(roofs[i]),screen(roofs[i+1]),screen(roofs[i+2]),screen(roofs[i+3])],Color("d6c8aa"))
		var home := travel.get_node_or_null("../东院")
		if home:
			for r in [Rect2(-20,-14,38,29),Rect2(-6.5,-14,24.5,6),Rect2(0,10,18,4)]:
				var corners := PackedVector2Array()
				for v in [r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)]:
					corners.append(screen(flat(home.to_global(Vector3(v.x,0,v.y)))))
				draw_colored_polygon(corners,Color("dccfb2") if r.size.y > 10 else Color("a8977a"))
			if zoom >= 6 and area.grow(30).has_point(guide.entry):
				_draw_house(home)
	var bounds := area.grow(65)
	var low := Vector2i((bounds.position/Network.TILE).floor())
	var high := Vector2i((bounds.end/Network.TILE).floor())
	var batches := {}
	var keys := []
	if (high.x-low.x+1)*(high.y-low.y+1) > network.tiles.size():
		keys = network.tiles.keys()
	else:
		for x in range(low.x,high.x+1):
			for y in range(low.y,high.y+1): keys.append(Vector2i(x,y))
	for key in keys:
		if not network.tiles.has(key): continue
		for i in network.tiles[key]:
			var a := network.points[network.edges[i*2]]
			if not bounds.has_point(a): continue
			var w := network.widths[i]
			var width := maxi(1,roundi(w*zoom))
			var batch: Array = batches.get_or_add(width,[])
			batch.append(screen(a))
			batch.append(screen(network.points[network.edges[i*2+1]]))
	for q in network.lanes: draw_line(screen(q[0]),screen(q[1]),Color("b09e7c"),maxi(1,roundi(q[2]*zoom)),true)
	for width in batches:
		draw_multiline(PackedVector2Array(batches[width]),Color("b09e7c"),width,true)

# 近看东院时，在离地半米处切一张平面图。跟随真实墙体、门洞和家具，不把屋顶当成路面。
func _draw_house(home: Node3D) -> void:
	for box: CollisionShape3D in home.get_node("北房与东院").find_children("*", "CollisionShape3D", true, false):
		if not box.shape is BoxShape3D or box.get_parent() is Door: continue
		var half: Vector3 = box.shape.size * 0.5
		if absf(box.global_position.y - 0.5) > half.y: continue
		var corners := PackedVector2Array()
		for sign_xz in [Vector3(-1,0,-1),Vector3(1,0,-1),Vector3(1,0,1),Vector3(-1,0,1)]:
			corners.append(screen(flat(box.to_global(half * sign_xz))))
		# 墙和窗下矮墙都属于门脸，室内隔断则高过两米半，其余是家具。
		var wall := str(box.get_path()).contains("瓷砖门脸") or box.global_position.y + half.y > 2.6
		draw_colored_polygon(corners, INK if wall else Color("c9b99a"))

func _campus_point(p: Vector2) -> Vector2:
	return _campus_origin+p.rotated(-_campus.rotation.y)

func _draw_campus() -> void:
	if zoom<0.13 or not Rect2(origin-size/(2*zoom),size/zoom).grow(1300).has_point(_campus_origin): return
	const COLORS := {"campus":"e4dac2","building":"a89c86","grass":"c7cfa3","water":"9fb5c9","soccer":"b7c79a"}
	for item in _campus.get_meta("chart"):
		var line: bool = item[0] in ["service","cycleway","footway"]
		var points := PackedVector2Array()
		for p in item[1]: points.append(screen(_campus_point(p)))
		if line: draw_polyline(points,Color("b5a68a"),maxf(1,zoom*3))
		elif points.size()>=3: draw_colored_polygon(points,Color(COLORS.get(item[0],"cbb79a")))

# 小区、学校、商场这些地块。放大了才画，再大一点写名字
const PLOTS := {"板楼":"e3d3b4","高层":"dcc9a6","平房":"d9c4a4","商场":"e2b7a0","写字楼":"cfc4c9","小学":"e9d28f","中学":"e9d28f","幼儿园":"f0c98a","医院":"e6b3ad","公园":"bccf9c","厂房":"cfc9bd"}
var _near_shapes := []   # 小地图只从身边这些里挑，不用每次翻遍全城
var _near_names := []
var _near_at := Vector2.INF
var _near_reach := 0.0
var _near_count := 0
func _nearby() -> void:
	if expanded: return
	var need := size.length()/2/zoom+200
	if _near_at.distance_to(origin)+need<_near_reach and _near_count==places.size()+stops.size(): return
	_near_at = origin
	_near_reach = need*1.3+300
	_near_count = places.size()+stops.size()
	_near_shapes = _shapes.filter(func(q): return q[0].distance_to(origin)<_near_reach)
	_near_names = places.keys().filter(func(k): return (stops.get(k,places[k]) as Vector2).distance_to(origin)<_near_reach)

var _shapes := []   # [地块中心, 顶点, 三角形, 颜色]，都是地图坐标。地块不会动，切三角又费，只做一次
func _plots() -> void:
	if zoom<0.16: return
	var view := Rect2(origin-size/(2*zoom),size/zoom)
	if _shapes.is_empty():
		for p: Dictionary in travel.city.places:
			if p.poly.is_empty(): continue
			var shape := PackedVector2Array()
			for v: Vector2 in p.poly: shape.append(_city+v)
			var faces := Geometry2D.triangulate_polygon(shape)
			if not faces.is_empty(): _shapes.append([_city+Vector2(p.x,p.z),shape,faces,PackedColorArray([Color(PLOTS.get(p.k,"d9cdb4"))])])
	view = view.grow(160)
	_nearby()
	draw_set_transform(size/2-origin*zoom,0,Vector2.ONE*zoom)
	for q in _shapes if expanded else _near_shapes:
		if view.has_point(q[0]): RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),q[2],q[1],q[3])
	draw_set_transform(Vector2.ZERO)

func _plot_names() -> void:
	if zoom<0.75 or not expanded: return
	var used: Array[Rect2] = []
	for p: Dictionary in travel.city.places:
		if p.n=="" or p.has("quiet") or p.k=="医院": continue   # 医院另有标记
		var at := screen(_city+(Vector2(p.gx,p.gz) if p.k in ["菜市场","卫生站"] else Vector2(p.x,p.z)))
		if not Rect2(Vector2.ZERO,size).has_point(at): continue
		var box := Rect2(at-Vector2(p.n.length()*7,12),Vector2(p.n.length()*14,18))
		if used.any(func(q: Rect2) -> bool: return q.intersects(box)) or _labels.values().any(func(q: Rect2) -> bool: return q.intersects(box)): continue
		used.append(box)
		caption(at-Vector2(p.n.length()*7,0),p.n,MUTED,14)

## 医院、派出所、消防站：[名字, 地图坐标, 哪一类, 主角常去的]。常去的排前头，名字先占位置
const HELP := {"医院":RED,"派出所":MINT,"消防站":Color("d2601a"),"物流":Color("2f6fb0")}
var _marks := []
var _shown := []    # 这一帧画出来的 [屏幕坐标, 半径, 类, 名字，空的就不写]
var _beside := []   # 跟医院同名的地铁站，写成「附属医院站」：[屏幕坐标, 名字]
var _points := {}   # 图上能点的名字各指哪儿
func _find_marks() -> void:
	const Dest := preload("res://脚本/街区.gd").DEST
	for q in [["星华派出所","派出所"],["星华消防救援站","消防站"],["枕川物流园","物流"],["枕星驿站","物流"]]: _marks.append([q[0],_city+Dest[q[0]],q[1],q[1]!="物流"])
	for p: Dictionary in travel.city.places:
		if p.k!="医院" or p.n=="": continue
		var q := [p.n,_city+(Vector2(p.gx,p.gz) if p.has("gx") else Vector2(p.x,p.z)),"医院",p.n=="附属医院"]
		if q[3]: _marks.push_front(q)
		else: _marks.append(q)

func _marked(title: String) -> bool:
	return _marks.any(func(q): return q[0]==title)

# 先占好地方，后画的公交站、地名都让开它们。拉远了（倍率不到 0.3）反过来：普通医院等地名写完再挑空地画，见 _far_hospitals
func _place_marks(pad: float) -> void:
	if _marks.is_empty(): _find_marks()
	_shown.clear()
	_beside.clear()
	if zoom<0.05: return
	var area := Rect2(10,pad+12,size.x-20,size.y-pad*2-24)
	var radius := 11.0 if expanded and zoom>=0.3 else 8.0
	for q in _marks:
		if zoom<0.3 and not q[3]: continue
		var at := screen(q[1])
		if not area.has_point(at): continue
		var title: String = q[0]
		var icon := Rect2(at-Vector2.ONE*radius,Vector2.ONE*radius*2)
		var box := icon.merge(Rect2(at-Vector2(0,13),Vector2(radius+title.length()*16+6,26)))
		var named: bool = q[3] or zoom>=(1.2 if q[2]=="物流" and title!="枕川物流园" else 0.3)   # 驿站挨着星华广场，放大了才写名字
		if not expanded: named = named and preferences.get("map_labels", true)
		if named and _labels.values().any(func(other): return other.intersects(box)): named = false
		_labels[title] = box if named else icon
		_points[title] = q[1]
		_shown.append([at,radius,q[2],title if named else ""])
	if not expanded and not preferences.get("map_labels", true): return
	for q in _marks:
		if not stops.has(q[0]): continue
		var at := screen(stops[q[0]])
		var title: String = q[0]+"站"
		var box := Rect2(at-Vector2(8,13),Vector2(title.length()*16+24,26))
		if not area.has_point(at) or _labels.values().any(func(other): return other.intersects(box)): continue
		_labels[title] = box
		_points[title] = stops[q[0]]
		_beside.append([at,title])

func _far_hospitals(pad: float) -> void:
	if zoom<0.05 or zoom>=0.3: return
	var area := Rect2(10,pad+12,size.x-20,size.y-pad*2-24)
	for q in _marks:
		if q[3]: continue
		var at := screen(q[1])
		var icon := Rect2(at-Vector2.ONE*8,Vector2.ONE*16)
		if not area.has_point(at) or _labels.values().any(func(other): return other.intersects(icon)): continue
		_labels[q[0]] = icon
		_points[q[0]] = q[1]
		_shown.append([at,8.0,q[2],""])
		_badge(at,8,q[2])

func _badge(at: Vector2, r: float, kind: String) -> void:
	var tone: Color = HELP[kind]
	draw_circle(at,r+2,SLIP,true,-1,true)
	match kind:
		"医院":
			draw_circle(at,r,tone,true,-1,true)
			draw_rect(Rect2(at-Vector2(r*.62,r*.2),Vector2(r*1.24,r*.4)),Color.WHITE)
			draw_rect(Rect2(at-Vector2(r*.2,r*.62),Vector2(r*.4,r*1.24)),Color.WHITE)
		"派出所":
			_shape(at,r,[0,-1, .85,-.7, .8,.2, .5,.68, 0,1.02, -.5,.68, -.8,.2, -.85,-.7],tone)
			var star := []
			for i in 10:
				var tip := Vector2.UP.rotated(i*PI/5)*(.52 if i%2==0 else .22)
				star.append_array([tip.x,tip.y-.06])
			_shape(at,r,star,Color("f3cf5b"))
		"消防站":
			draw_circle(at,r,tone,true,-1,true)
			_shape(at,r,[.08,-.8, .5,-.2, .58,.2, .38,.58, 0,.72, -.38,.58, -.58,.2, -.42,-.22, -.2,.02],Color.WHITE)
			_shape(at,r,[.02,-.05, .26,.3, .16,.52, 0,.58, -.18,.52, -.26,.28],tone)

		"物流":   # 一只箱子
			draw_circle(at,r,tone,true,-1,true)
			_shape(at,r,[-.55,-.3, 0,-.6, .55,-.3, .55,.35, 0,.65, -.55,.35],Color.WHITE)
			draw_polyline(PackedVector2Array([at+Vector2(-.55,-.3)*r,at,at+Vector2(.55,-.3)*r]),tone,1.5,true)
			draw_line(at,at+Vector2(0,.65)*r,tone,1.5,true)

func _shape(at: Vector2, r: float, numbers: Array, tone: Color) -> void:
	var points := PackedVector2Array()
	for i in range(0,numbers.size(),2): points.append(at+Vector2(numbers[i],numbers[i+1])*r)
	draw_colored_polygon(points,tone)

func _draw_marks() -> void:
	for i in range(_shown.size()-1,-1,-1): _badge(_shown[i][0],_shown[i][1],_shown[i][2])
	for q in _beside: caption(q[0]+Vector2(9,6),q[1])
	for q in _shown: if q[3]!="": caption(q[0]+Vector2(q[1]+4,6),q[3],HELP[q[2]])

func _legend(pad: float) -> void:
	var at := Vector2(22,size.y-pad-42)
	draw_rect(Rect2(at,Vector2(348,32)),SLIP)
	draw_rect(Rect2(at,Vector2(348,32)),INK,false,1)
	var x := 18.0
	for kind: String in HELP:
		_badge(at+Vector2(x,16),9,kind)
		caption(at+Vector2(x+14,22),kind,INK,16)
		x += kind.length()*16+38

# 公交站放大了才画；正在引路时把要坐的那段线描出来
func _draw_buses() -> void:
	_halts.clear()
	if not fleet: return
	var area := Rect2(origin-size/(2*zoom),size/zoom)
	var ride: Dictionary = fleet.guide
	if not ride.is_empty():
		var line: Dictionary = fleet.lines[ride.line]
		var pts := PackedVector2Array()
		for i in line.track.size():
			if line.far[i]>line.at[ride.off]: break
			if area.grow(400).has_point(Vector2(line.track[i].x,line.track[i].z)): pts.append(screen(Vector2(line.track[i].x,line.track[i].z)))
			elif pts.size()>1:
				draw_polyline(pts,Color(TEAL,0.75),5,true)
				pts.clear()
			else: pts.clear()
		if pts.size()>1: draw_polyline(pts,Color(TEAL,0.75),5,true)
	if zoom<0.4: return
	var used: Array[Rect2] = []
	for q in fleet.stops.around(area.get_center(),area.size.length()/2):
		var at := screen(Vector2(fleet.spots[q[1]].x,fleet.spots[q[1]].z))
		if not Rect2(Vector2.ZERO,size).grow(-14).has_point(at): continue
		draw_rect(Rect2(at-Vector2.ONE*5,Vector2.ONE*10),TEAL)
		draw_rect(Rect2(at-Vector2(3,2.5),Vector2(6,4)),PAPER)
		var title: String = fleet.names[q[1]]
		if not expanded or zoom<1.0 or _halts.has(title) or places.has(title): continue
		var box := Rect2(at-Vector2(8,13),Vector2(title.length()*14+24,24))
		if used.any(func(r: Rect2) -> bool: return r.intersects(box)) or _labels.values().any(func(r: Rect2) -> bool: return r.intersects(box)): continue
		used.append(box)
		_halts[title] = Vector2(fleet.spots[q[1]].x,fleet.spots[q[1]].z)
		caption(at+Vector2(9,5),title,TEAL,14)

func _names(keys: Array, pad: int) -> void:
	for key in keys:
		if not expanded and not preferences.get("map_labels", true): break
		if not expanded and _indoors and key == "星河枕": continue
		if _marked(key): continue
		var pos := screen(stops.get(key,places[key]))
		var indent := 20 if pos.distance_to(screen(here)) < 16 else 0
		if not Rect2(10,pad+12,size.x-20,size.y-pad*2-24).has_point(pos): continue
		var box := Rect2(pos-Vector2(8,13),Vector2(key.length()*16+24+indent,26))
		var write := pos+Vector2(9+indent,6)
		if zoom<0.3 and not key.ends_with("B口") and _marks.any(func(q): return q[3] and _labels.has(q[0]) and _labels[q[0]].intersects(box)):
			# 右边被派出所这些标记占了，就写到点的上头
			box = Rect2(pos-Vector2(key.length()*8+2,37),Vector2(key.length()*16+4,22))
			write = pos-Vector2(key.length()*8,20)
		if _labels.values().any(func(other): return other.intersects(box)): continue
		_labels[key] = box
		_points[key] = stops.get(key,places[key])
		if not stops.has(key): draw_circle(pos,4,RED)
		caption(write,key)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),PAPER)
	_plots()
	_terrain()
	_draw_campus()
	if preferences.get("rail", true) and not stops.is_empty() and zoom >= 0.028:
		const Rail := preload("res://脚本/地铁线路.gd")
		for n in 2:
			var line := PackedVector2Array()
			for title in Rail.LINES[n]: line.append(screen(stops[title]))
			draw_polyline(line,Rail.COLORS[n],4,true)
			for p in line:
				draw_circle(p,6,Rail.COLORS[n])
				draw_circle(p,3,PAPER)

	var pad := 70 if expanded else 30
	_labels.clear()
	_points.clear()
	_place_marks(pad)
	_plot_names()
	_draw_buses()
	for key in _halts:
		_points[key] = _halts[key]
		_labels[key] = Rect2(screen(_halts[key])-Vector2(8,13),Vector2(key.length()*14+24,24))
	var active := target.is_finite()
	var end := screen(_route_end) if active else Vector2.ZERO
	if active:
		var line := PackedVector2Array()
		for p in path: line.append(screen(p))
		if line.size() >= 2:
			draw_polyline(line,SLIP,8,true)
			draw_polyline(line,GOLD if _indoors else MINT,4,true)
		# 只画可见的虚线，远距离高倍率时避免生成数万段。
		var rect := Rect2(Vector2.ZERO,size)
		for pair in [[screen(here),end]] if line.is_empty() else [[screen(here),line[0]],[end,line[-1]]]:
			var a: Vector2 = pair[0]
			var b: Vector2 = pair[1]
			if not rect.has_point(a) and not rect.has_point(b):
				var closest := Geometry2D.get_closest_point_to_segment(size/2,a,b)
				if closest.distance_to(size/2)>size.length(): continue
				a = closest+(a-closest).limit_length(size.length())
				b = closest+(b-closest).limit_length(size.length())
			elif not rect.has_point(a): a = b+(a-b).limit_length(size.length())
			elif not rect.has_point(b): b = a+(b-a).limit_length(size.length())
			if a.distance_to(b)>1: draw_dashed_line(a,b,GOLD,2,7)
	_draw_marks()
	_nearby()
	var names: Array = places.keys() if expanded else _near_names
	_names(names.filter(func(k): return not _minor.has(k)),pad)
	_far_hospitals(pad)
	_names(names.filter(func(k): return _minor.has(k)),pad)
	if active:
		var pin := end
		if not expanded:
			var delta := end-size/2
			pin = size/2+delta/maxf(1,maxf(absf(delta.x)/110,absf(delta.y)/80))
		draw_circle(pin,10,INK)
		draw_circle(pin,8,GOLD)
		draw_circle(pin,4,INK)
	var arrow := PackedVector2Array()
	for q in [Vector2(0,-14),Vector2(10,11),Vector2(0,6),Vector2(-10,11)]:
		arrow.append(screen(here)+q.rotated(yaw))
	draw_circle(screen(here),16,SLIP)
	draw_arc(screen(here),15,0,TAU,40,INK,2,true)
	draw_colored_polygon(arrow,RED)
	draw_rect(Rect2(0,0,size.x,pad),SLIP)
	draw_rect(Rect2(0,size.y-pad,size.x,pad),SLIP)
	draw_line(Vector2(0,pad),Vector2(size.x,pad),INK,1.5)
	draw_line(Vector2(0,size.y-pad),Vector2(size.x,size.y-pad),INK,1.5)
	var name_on_map := "东院大门" if seeking_pillow() and not _indoors else destination
	var status := name_on_map+" · "+distance_text(remaining) if active else ("地图与导航" if touch else "N  地图与导航")
	if expanded:
		caption(Vector2(180,size.y-26),_warning if _warning else status, RED if _warning else MINT,20)
		var hint := "左键标点或选地名　 拖动平移　 滚轮缩放　 右键取消　 红蓝地铁 · 绿方块公交站"
		if touch: hint = "点选地名或标点　 拖动平移　 ＋／－ 缩放　 红蓝地铁 · 绿方块公交站"
		if seeking_pillow():
			hint = "星河枕在东院西间　 从北房中间屋进，到隔断前左转　 " + ("点取消导航结束" if touch else "P 取消寻枕")
		caption(Vector2(530,size.y-26),hint,MUTED,18)
	else:
		caption(Vector2(12,21),"↑ 北",RED)
		var mode := "寻枕" if seeking_pillow() else ("沿路" if not path.is_empty() else "直线")
		caption(Vector2(82,21),mode if active else ("地图" if touch else "N  地图"))
		caption(Vector2(12,size.y-9),status if active else ("星兜沟" if here.length()<1000 else ("枕川" if here.distance_to(_city)<13000 else "旷野")),MINT)
	if expanded: _legend(pad)
	if expanded: caption(Vector2(22,106),"↑ 北",RED,20)
	var length := pow(10,floor(log(85/zoom)/log(10)))
	if length*zoom < 17: length *= 5
	var bar := Vector2(size.x-14,pad-6 if not expanded else 110)
	draw_line(bar-Vector2(length*zoom,0),bar,INK,2)
	caption(bar-Vector2(57,5),distance_text(length),INK,13)
	# 搪瓷蓝的厚边，里面再一道细线。
	draw_rect(Rect2(Vector2.ONE*3,size-Vector2.ONE*6),MINT,false,6)
	draw_rect(Rect2(Vector2.ONE*9,size-Vector2.ONE*18),MINT,false,1.5)
