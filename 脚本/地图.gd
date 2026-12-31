extends Control

signal closed
signal arrived(message: String)
const Network := preload("res://脚本/路网.gd")
const Icons := preload("res://脚本/地图图标.gd")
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
var _finder := VBoxContainer.new()
var _more := GridContainer.new()
var _result := HBoxContainer.new()
var _summary := Label.new()
var _hits := []
var _selected := 0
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
	const WC := preload("res://脚本/城市公厕.gd")
	for title in WC.SITES:
		var site: Array = WC.SITES[title]
		places[title] = _city+WC.entrance(site[0],site[1])
		_minor[title] = true
	for park: Dictionary in travel.city.places:
		if park.k!="公园" or park.has("quiet"): continue
		var title: String = park.n+"公厕"
		var number := 1
		while places.has(title):
			number += 1
			title = "%s%d号公厕" % [park.n,number]
		var at := Vector3(park.x,0,park.z)+WC.OFFSET.rotated(Vector3.UP,park.yaw)
		places[title] = _city+WC.entrance(at,park.yaw+PI/2)
		_minor[title] = true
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
	for title in ["大昙寺","小昙寺","七塔寺","清和大寺","落雁墓","万卷星塔","朔原自治区政府"]:
		places[title] = _city+flat(world.city.get_node("地名/"+title).position)
	places["大墨河滨河公园"] = _city+Vector2(447,9887)
	places["西院"] = flat(root.get_node("西院/地名/西院").global_position)
	for title in ["场面","村中空地"]: places[title] = flat(root.get_node("村子/地名/"+title).global_position)
	places["天隼起降点"] = flat(world.wild.get_node("天隼").position)
	for station in Network.DATA.get_meta("stations"):
		var title := Network.station_name(station[0])
		if title.is_empty() or places.has(title): continue
		places[title] = _city+Vector2(station[1],station[2])
	shortcuts["枕川东站"] = places["枕川东站"]
	var names: PackedStringArray = world.wild.get_meta("names")
	var spots: PackedVector2Array = world.wild.get_meta("spots")
	for i in names.size():
		if not names[i].is_empty() and not places.has(names[i]): places[names[i]] = spots[i]
	theme = THEME
	add_child(_buttons)
	_buttons.add_theme_constant_override("separation",5)
	var labels := ["我的位置","找店铺","查看全程","取消导航"]
	labels.append_array(["＋","－","返回"] if touch else ["返回  N"])
	for label in labels:
		var button := _map_button(label)
		if touch: button.custom_minimum_size = Vector2(78,64)
		if label == "取消导航": button.add_theme_color_override("font_color",RED)
		button.pressed.connect(_action.bind(label))
		_buttons.add_child(button)
	_setup_finder()
	resized.connect(_layout)
	visibility_changed.connect(_sync_world_rendering)
	tree_exiting.connect(_restore_world_rendering)
	if touch: _buttons.resized.connect(_layout)
	set_expanded(false)

func _map_button(label: String) -> Button:
	var button := Button.new()
	button.text = " "+label+" " if touch else "  "+label+"  "
	button.focus_mode = FOCUS_NONE
	button.add_theme_font_size_override("font_size",21 if touch else 19)
	for state in ["normal","hover","pressed","hover_pressed","disabled"]:
		var style: StyleBox = THEME.get_stylebox(state,"Button").duplicate()
		style.content_margin_left = 12
		style.content_margin_right = 12
		style.content_margin_top += 4
		style.content_margin_bottom += 4
		if state == "disabled": style.chipped = false
		button.add_theme_stylebox_override(state,style)
	return button

func _shop_button(row: Container,title: String,action: Callable) -> void:
	var button := _map_button(title)
	button.custom_minimum_size = Vector2(82,60 if touch else 44)
	button.pressed.connect(action)
	row.add_child(button)

func _setup_finder() -> void:
	add_child(_finder)
	_finder.position = Vector2(84,88 if touch else 80)
	_finder.mouse_filter = MOUSE_FILTER_STOP
	var quick := HBoxContainer.new()
	_finder.add_child(quick)
	for word in ["宾馆","药店","超市"]:
		_shop_button(quick,word,_find_shop.bind(word))
	_shop_button(quick,"更多店铺",func():
		_more.visible = not _more.visible
		_result.visible = not _more.visible and not _hits.is_empty()
		_finder.reset_size())
	_more.columns = 4
	_finder.add_child(_more)
	for word in ["便利店","早餐","面馆","奶茶","咖啡","火锅","烧麦","烤肉",
			"美发","洗衣","打印","手机","书店","文具","眼镜","鲜花",
			"服饰","鞋店","宠物","五金","茶叶","窗帘","托管","琴行"]:
		_shop_button(_more,word,_find_shop.bind(word))
	_more.hide()
	_finder.add_child(_result)
	var panel := PanelContainer.new()
	var paper := StyleBoxFlat.new()
	paper.bg_color = SLIP
	paper.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel",paper)
	panel.add_child(_summary)
	_summary.add_theme_color_override("font_color",INK)
	_summary.add_theme_font_size_override("font_size",18)
	_result.add_child(panel)
	_shop_button(_result,"下一家",func(): _show_shop((_selected+1)%_hits.size()))
	_shop_button(_result,"导航",_guide_shop)
	_shop_button(_result,"收起",_reset_finder)
	_result.hide()

func _reset_finder() -> void:
	_finder.hide()
	_hits.clear()
	_result.hide()
	_more.hide()
	_finder.reset_size()
	queue_redraw()

func _find_shop(label: String) -> void:
	_reset_finder()
	_warning = ""
	var word: String = {"药店":"药","便利店":"便利","面馆":"面","书店":"书"}.get(label,label)
	_hits = travel.city._details.find_shops(travel.city,here-_city,word)
	if _hits.is_empty():
		_warning = "没有找到附近的"+label
		return
	_show_shop(0)

func _show_shop(index: int) -> void:
	_selected = index
	var hit: Dictionary = _hits[index]
	origin = _city+hit.point
	zoom = 3.0
	_summary.text = "%s  %d/%d · 直线%s" % [hit.title,index+1,_hits.size(),distance_text(hit.distance)]
	_result.get_child(1).disabled = _hits.size()<2
	_result.show()
	_finder.show()
	_finder.reset_size()
	queue_redraw()

func _guide_shop() -> void:
	var hit: Dictionary = _hits[_selected]
	navigate(_city+hit.point,hit.title)
	if _warning.is_empty(): _reset_finder()

func _shop_pin() -> void:
	var hit: Dictionary = _hits[_selected]
	var at := screen(_city+hit.point)
	var box := Rect2(at-Vector2(65,76),Vector2(130,38))
	var pointer := PackedVector2Array([at,at+Vector2(-12,-23),at+Vector2(12,-23)])
	draw_colored_polygon(pointer,RED)
	draw_circle(at-Vector2(0,24),14,RED,true,-1,true)
	draw_circle(at-Vector2(0,24),6,SLIP,true,-1,true)
	draw_rect(box,SLIP)
	draw_rect(box,RED,false,2)
	draw_string(ThemeDB.fallback_font,box.position+Vector2(0,26),hit.title,HORIZONTAL_ALIGNMENT_CENTER,130,20,RED)
	_claim(hit.title,box.expand(at),_city+hit.point)

func _layout() -> void:
	var k := minf(1.0,(size.x-24)/maxf(1,_buttons.size.x)) if touch and expanded else 1.0
	_buttons.scale = Vector2.ONE*k
	_buttons.position = Vector2((size.x-_buttons.size.x*k)/2,8 if touch else 14)

func safe_layout(area: Rect2) -> void:
	cancel_touch()
	var margin := get_viewport_rect().size-area.end
	if expanded:
		offset_left = area.position.x
		offset_top = area.position.y
		offset_right = -margin.x
		offset_bottom = -margin.y
	else:
		offset_right = -28-margin.x
		offset_left = offset_right-MINI.x
		offset_top = 64+area.position.y
		offset_bottom = offset_top+MINI.y
	_layout()
	_sync_world_rendering()
	queue_redraw()

# 只接管完全被大地图挡住的视口；加载幕或测试已关闭 3D 时保持原状。
var _suspended_world := false

func _restore_world_rendering() -> void:
	if _suspended_world:
		get_viewport().disable_3d = false
		_suspended_world = false

func _sync_world_rendering() -> void:
	if not expanded or not is_visible_in_tree() or not get_global_rect().encloses(get_viewport_rect()):
		_restore_world_rendering()
	elif not get_viewport().disable_3d:
		get_viewport().disable_3d = true
		_suspended_world = true

func set_expanded(value: bool) -> void:
	_warning = ""
	expanded = value
	_press = Vector2.INF
	_buttons.visible = value
	_reset_finder()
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
	if touch: safe_layout(preload("res://脚本/设置.gd").safe_rect(get_viewport_rect().size))
	else: _layout()
	_sync_world_rendering()
	queue_redraw()

func _action(label: String) -> void:
	if label == "找店铺":
		if _finder.visible: _reset_finder()
		else: _finder.show()
		return
	if label not in ["＋","－"]: _reset_finder()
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
	if not travel.can_navigate_to(p):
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

var _points_down := {}

func cancel_touch() -> void:
	_points_down.clear()
	_press = Vector2.INF
	_drag = false

func _pick(pos: Vector2) -> void:
	var label := "自定义标记"
	var p := origin+(pos-size/2)/zoom
	for key in _labels:
		if _labels[key].has_point(pos):
			label = key.strip_edges()
			p = _points[key]
			break
	_reset_finder()
	navigate(p,label)

func _gesture(e: InputEvent) -> void:
	var pos: Vector2 = e.position-position
	var id: int = e.index
	if e is InputEventScreenTouch and e.pressed and not e.canceled:
		if _finder.visible and _finder.get_rect().has_point(pos): return
		if pos.y < 78 or pos.y > size.y-70 or not Rect2(Vector2.ZERO,size).has_point(pos): return
		if _points_down.size()>=2: return
		if _points_down.is_empty(): _press = pos
		_drag = not _points_down.is_empty()
		_points_down[id] = pos
	elif not _points_down.has(id): return
	elif e is InputEventScreenTouch:
		_points_down.erase(id)
		if not e.canceled and not _drag and pos.distance_to(_press)<12: _pick(pos)
		if _points_down.is_empty(): cancel_touch()
	else:
		var old: Vector2 = _points_down[id]
		if _points_down.size()==2:
			# 另一指下的地标保持不动；两指依次移动等价于平移加缩放。
			var other: Vector2 = _points_down.values()[1 if _points_down.keys()[0]==id else 0]
			var anchor := origin+(other-size/2)/zoom
			zoom = clampf(zoom*pos.distance_to(other)/maxf(1,old.distance_to(other)),0.005,18)
			origin = anchor-(other-size/2)/zoom
		else:
			_drag = _drag or pos.distance_to(_press)>=12
			if _drag: origin -= (pos-old)/zoom
		_points_down[id] = pos
	get_viewport().set_input_as_handled()
	queue_redraw()

func _input(e: InputEvent) -> void:
	if not expanded: return
	if touch and (e is InputEventScreenTouch or e is InputEventScreenDrag):
		_gesture(e)
		return
	if touch and e is InputEventMouse:
		if e.device == InputEvent.DEVICE_ID_EMULATION: return # 工具栏交给 GUI
		e = e.xformed_by(Transform2D(0,-position))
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
	if _finder.visible and _finder.get_rect().has_point(e.position) and not _press.is_finite(): return
	if e.position.y < (78 if touch else 70) and not _press.is_finite(): return
	var cursor: Vector2 = e.position-size/2
	var p := origin+cursor/zoom
	match e.button_index:
		MOUSE_BUTTON_RIGHT:
			_reset_finder()
			clear()
		MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN:
			zoom = clampf(zoom*(1.4 if (e.button_index == MOUSE_BUTTON_WHEEL_UP) != preferences.get("map_scroll", false) else 1/1.4),0.005,18)
			origin = p-cursor/zoom
		MOUSE_BUTTON_LEFT:
			if e.pressed:
				_press = e.position
				_drag = false
			else:
				if _press.is_finite() and not _drag and e.position.y > 70 and e.position.y < size.y-60:
					_pick(e.position)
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
	var keys := []
	if (high.x-low.x+1)*(high.y-low.y+1) > network.tiles.size():
		keys = network.tiles.keys()
	else:
		for x in range(low.x,high.x+1):
			for y in range(low.y,high.y+1): keys.append(Vector2i(x,y))
	var projection := Transform2D(0,Vector2.ONE*zoom,0,size/2-origin*zoom)
	var lane_area := area.grow(30)
	for q in network.lanes:
		if lane_area.intersects(Rect2(q[0],Vector2.ZERO).expand(q[1]),true):
			draw_line(screen(q[0]),screen(q[1]),Color("b09e7c"),maxi(1,roundi(q[2]*zoom)),true)
	# 路段最长 60 米，边缘多取 65 米，整格投影后由地图边界裁剪。
	# 分批提交，避免全城视角反复扩容同一个大数组。
	var batches := {}
	for key in keys:
		if not network.road_lines.has(key): continue
		var lines: Dictionary = network.road_lines[key]
		for w: float in lines:
			var width := maxi(1,roundi(w*zoom))
			if not batches.has(width): batches[width] = PackedVector2Array()
			batches[width].append_array(lines[w])
			if batches[width].size() >= 4096:
				draw_multiline(projection*batches[width],Color("b09e7c"),width,true)
				batches.erase(width)
	for width in batches:
		draw_multiline(projection*batches[width],Color("b09e7c"),width,true)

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
func remove_place(key:String) -> void:
	# 旧门店卸载后即使同帧新开了另一家，缓存中的店名也已失效。
	if places.erase(key): _near_count=-1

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
var _shape_tiles := {}

func _visible_shapes(view: Rect2) -> Array:
	var low := Vector2i((view.position/SITE_TILE).floor())
	var high := Vector2i((view.end/SITE_TILE).floor())
	var indices := []
	for x in range(low.x,high.x+1):
		for y in range(low.y,high.y+1):
			indices.append_array(_shape_tiles.get(Vector2i(x,y),[]))
	indices.sort() # 保留重叠地块原来的绘制顺序
	var shapes := []
	for i in indices: shapes.append(_shapes[i])
	return shapes

func _plots() -> void:
	if zoom<0.16: return
	var view := Rect2(origin-size/(2*zoom),size/zoom)
	if _shapes.is_empty():
		for p: Dictionary in travel.city.places:
			if p.poly.is_empty(): continue
			var shape := PackedVector2Array()
			for v: Vector2 in p.poly: shape.append(_city+v)
			var faces := Geometry2D.triangulate_polygon(shape)
			if faces.is_empty(): continue
			var center := _city+Vector2(p.x,p.z)
			_shape_tiles.get_or_add(Vector2i((center/SITE_TILE).floor()),[]).append(_shapes.size())
			_shapes.append([center,shape,faces,PackedColorArray([Color(PLOTS.get(p.k,"d9cdb4"))])])
	view = view.grow(160)
	_nearby()
	draw_set_transform(size/2-origin*zoom,0,Vector2.ONE*zoom)
	for q in _visible_shapes(view) if expanded else _near_shapes:
		if view.has_point(q[0]): RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),q[2],q[1],q[3])
	draw_set_transform(Vector2.ZERO)

## 图上占了地方的框，按格子记，几百个图标互相让也不慢
var _taken := {}
func _wipe() -> void:
	_labels.clear()
	_points.clear()
	_taken.clear()
	_mute.clear()

static func _cells(box: Rect2) -> Rect2i:
	var low := Vector2i((box.position/64).floor())
	return Rect2i(low,Vector2i((box.end/64).floor())-low+Vector2i.ONE)

func _free(box: Rect2) -> bool:
	if box.position.x<0 or box.end.x>size.x-8: return false
	var q := _cells(box)
	for x in range(q.position.x,q.end.x):
		for y in range(q.position.y,q.end.y):
			for other: Rect2 in _taken.get(Vector2i(x,y),[]): if other.intersects(box): return false
	return true

## 重名的（城里好几个「北苑小学」）后头垫空格，各点各的；认名字时去掉
func _claim(title: String, box: Rect2, at: Vector2) -> void:
	while _labels.has(title): title += " "
	_labels[title] = box
	_points[title] = at
	_reserve(box)

func _reserve(box: Rect2) -> void:
	var q := _cells(box)
	for x in range(q.position.x,q.end.x):
		for y in range(q.position.y,q.end.y): _taken.get_or_add(Vector2i(x,y),[]).append(box)

## 医院、派出所、消防站、物流，加上跟地铁站重名、楼却在别处的：[名字, 地图坐标, 哪一类, 主角常去的]。常去的排前头，名字先占位置
var _marks := []
var _shown := []    # 这一帧画出来的 [屏幕坐标, 半径, 类, 名字，空的就不写, 文字位置]
var _beside := []   # 跟这些地方同名的地铁站，写成「附属医院站」：[屏幕坐标, 名字]
var _points := {}   # 图上能点的名字各指哪儿
var _mute := {}     # 这一帧里只画了图标、没写名字的有哪几类，图例照着写
func _find_marks() -> void:
	const Dest := preload("res://脚本/街区.gd").DEST
	for title in ["星华派出所","星华消防救援站","枕川物流园","枕星驿站"]: _marks.append([title,_city+Dest[title],Icons.kind(title),title.begins_with("星华")])
	for title in ["镇北府署","枕川体育场"]: _marks.append([title,_city+flat(travel.city.get_node("地标/"+title).position),Icons.kind(title),true])
	for p: Dictionary in travel.city.places:
		if p.k!="医院" or p.n=="": continue
		var q := [p.n,_city+(Vector2(p.gx,p.gz) if p.has("gx") else Vector2(p.x,p.z)),"医院",p.n=="附属医院"]
		if q[3]: _marks.push_front(q)
		else: _marks.append(q)

var _known := {}
func _marked(title: String) -> bool:
	if _known.is_empty(): for q in _marks: _known[q[0]] = true
	return _known.has(title)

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
		if not _free(icon): continue
		var box := icon.merge(Rect2(at-Vector2(0,13),Vector2(radius+title.length()*16+6,26)))
		var named: bool = q[3] or zoom>=(1.2 if q[2]=="驿站" else 0.3)   # 驿站挨着星华广场，放大了才写名字
		if not expanded: named = named and preferences.get("map_labels", true)
		var text_at := at+Vector2(radius+4,6)
		if named and not _free(box):
			# 右侧靠边或被手机按钮遮挡时，先尝试左侧。
			box.position.x = at.x+radius-box.size.x
			text_at.x = box.position.x+2
			named = expanded and _free(box)
		_claim(title,box if named else icon,q[1])
		_shown.append([at,radius,q[2],title if named else "",text_at])
	if not expanded and not preferences.get("map_labels", true): return
	for q in _marks:
		if not stops.has(q[0]): continue
		var at := screen(stops[q[0]])
		var title: String = q[0]+"站"
		var box := Rect2(at-Vector2(8,13),Vector2(title.length()*16+24,26))
		if not area.has_point(at) or not _free(box): continue
		_claim(title,box,stops[q[0]])
		_beside.append([at,title])

func _far_hospitals(pad: float) -> void:
	if zoom<0.05 or zoom>=0.3: return
	var area := Rect2(10,pad+12,size.x-20,size.y-pad*2-24)
	for q in _marks:
		if q[3]: continue
		var at := screen(q[1])
		var icon := Rect2(at-Vector2.ONE*8,Vector2.ONE*16)
		if not area.has_point(at) or not _free(icon): continue
		_claim(q[0],icon,q[1])
		_shown.append([at,8.0,q[2],""])
		_badge(at,8,q[2])
		_mute[q[2]] = true

func _badge(at: Vector2, r: float, kind: String) -> void:
	Icons.draw(self,kind,at,r+2,_sharp())

## 图上一格合屏幕几个像素，图标照这个大小画才不糊
func _sharp() -> float: return clampf(get_viewport().get_screen_transform().get_scale().x,1,3)

func _draw_marks() -> void:
	for i in range(_shown.size()-1,-1,-1): _badge(_shown[i][0],_shown[i][1],_shown[i][2])
	for q in _beside: caption(q[0]+Vector2(9,6),q[1])
	for q in _shown:
		if q[3]=="": _mute[q[2]] = true
		else: caption(q[4],q[3],Icons.tone(q[2]))

## 画一个图标，挤得下就把名字写在右边。图标的地方也被占了就不画
func _spot(title: String, p: Vector2, kind: String, r: float, area: Rect2, named: bool, color: Color, font_size: int) -> void:
	var at := screen(p)
	if not area.has_point(at): return
	var icon := Rect2(at-Vector2.ONE*r,Vector2.ONE*r*2)
	if not _free(icon): return
	var box := icon.merge(Rect2(at-Vector2(0,font_size*0.75),Vector2(r+5+title.length()*font_size,font_size*1.5)))
	if named and not _free(box): named = false
	_claim(title if title else kind,box if named else icon,p)
	_badge(at,r-1,kind)
	if named: caption(at+Vector2(r+3,font_size*0.36),title,color,font_size)
	else: _mute[kind] = true

## 全城的学校、公园、市场、楼盘这些地块：500 米一格 -> [[名字, 地图坐标, 哪一类, 倍率多大才画], …]。places 里已经有的不重复记
var _sites := {}
const SITE_TILE := 500.0
func sites() -> Dictionary:
	if not _sites.is_empty(): return _sites
	for p: Dictionary in travel.city.places:
		if p.has("quiet") or p.k=="医院": continue
		var at := _city+(Vector2(p.gx,p.gz) if p.has("gx") and p.k in ["菜市场","卫生站","商场","小学","中学","厂房"] else Vector2(p.x,p.z))
		if places.has(p.n) and places[p.n].distance_to(at)<500: continue
		var kind := Icons.plot(p.k,p.n)
		_sites.get_or_add(Vector2i((at/SITE_TILE).floor()),[]).append([p.n,at,kind,0.75 if kind in ["小区","平房","停车场"] else 0.3])
	return _sites

func _plot_marks(pad: float) -> void:
	if zoom<0.3: return
	var area := Rect2(10,pad+12,size.x-20,size.y-pad*2-24)
	var all := sites()
	var low := Vector2i(((origin-size/2/zoom)/SITE_TILE).floor())
	var high := Vector2i(((origin+size/2/zoom)/SITE_TILE).floor())
	for homes in [false,true]:   # 住宅楼盘最多，排在后头
		if homes and (zoom<0.75 or not expanded): return
		for x in range(low.x,high.x+1):
			for y in range(low.y,high.y+1):
				for q in all.get(Vector2i(x,y),[]):
					if (q[3]>0.5)==homes: _spot(q[0],q[1],q[2],7.5 if homes else 9.0,area,expanded and zoom>=0.75 and q[0]!="",MUTED,14)

## 沿街的小店跟着人走近了才有，放得够大时画出身边这些
func _shop_marks(pad: float) -> void:
	if zoom<1.6 or not expanded: return
	var area := Rect2(10,pad+12,size.x-20,size.y-pad*2-24)
	for cell in travel.city._details.live.values():
		if not is_instance_valid(cell) or not cell.has_meta("bays"): continue
		for b in cell.get_meta("bays"):
			_spot(b.title,_city+flat(b.face.origin),Icons.SHOPS[b.layout],7.5,area,zoom>=2.4,MUTED,13)

## places 里名字没挤下的，补一个图标
func _leftovers(keys: Array, pad: float) -> void:
	if zoom<0.05: return
	var area := Rect2(10,pad+12,size.x-20,size.y-pad*2-24)
	for key in keys:
		if _labels.has(key) or stops.has(key) or _marked(key) or not _ripe(key): continue
		if not expanded and _indoors and key=="星河枕": continue
		_spot(key,places[key],_kind(key),9.0 if zoom>=0.3 else 7.0,area,false,INK,16)

## 地铁 B 口、外卖柜这些小地方，放大了才画
const RIPE := {"城南换热站":0.8,"公用园家属院":0.8,"城南风机":0.8,"城南光伏场":0.8,"地铁口":0.3,"外卖柜":1.0}
func _ripe(title: String) -> bool: return zoom>=RIPE.get(_kind(title),0.0)

var _kinds := {}
func _kind(title: String) -> String:
	if not _kinds.has(title): _kinds[title] = Icons.kind(title)
	return _kinds[title]

## 没写名字的图标各是什么，写在左下角
func _legend(pad: float) -> void:
	if _mute.is_empty(): return
	var list := []
	var wide := 12.0
	for kind: String in Icons.LIST:
		if not _mute.has(kind): continue
		var w := kind.length()*16+36.0
		if wide+w>size.x-44: break
		list.append(kind)
		wide += w
	var at := Vector2(22,size.y-pad-42)
	draw_rect(Rect2(at,Vector2(wide,32)),SLIP)
	draw_rect(Rect2(at,Vector2(wide,32)),INK,false,1)
	var x := 18.0
	for kind: String in list:
		_badge(at+Vector2(x,16),9,kind)
		caption(at+Vector2(x+14,22),kind,INK,16)
		x += kind.length()*16+36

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
	for q in fleet.stops.around(area.get_center(),area.size.length()/2):
		var at := screen(Vector2(fleet.spots[q[1]].x,fleet.spots[q[1]].z))
		if not Rect2(Vector2.ZERO,size).grow(-14).has_point(at): continue
		draw_rect(Rect2(at-Vector2.ONE*5,Vector2.ONE*10),TEAL)
		draw_rect(Rect2(at-Vector2(3,2.5),Vector2(6,4)),PAPER)

## 公交站名让着各处场所，等它们都写完再写
func _halt_names() -> void:
	if not fleet or not expanded or zoom<1.0: return
	for q in fleet.stops.around(origin,size.length()/2/zoom):
		var title: String = fleet.names[q[1]]
		if _halts.has(title) or places.has(title): continue
		var at := screen(Vector2(fleet.spots[q[1]].x,fleet.spots[q[1]].z))
		if not Rect2(Vector2.ZERO,size).grow(-14).has_point(at): continue
		var box := Rect2(at-Vector2(8,13),Vector2(title.length()*14+24,24))
		if not _free(box): continue
		_claim(title,box,Vector2(fleet.spots[q[1]].x,fleet.spots[q[1]].z))
		_halts[title] = Vector2(fleet.spots[q[1]].x,fleet.spots[q[1]].z)
		caption(at+Vector2(9,5),title,TEAL,14)

# 地铁 B 口比同名站点先注册，绘制时让站名先占位。
func _place_names(names: Array, pad: int) -> void:
	var stations := []
	var major := []
	var minor := []
	var visible_names := []
	var view := Rect2(origin-size/(2*zoom),size/zoom)
	for key: String in names:
		if not view.has_point(stops.get(key,places[key])): continue
		visible_names.append(key)
		if stops.has(key) and zoom>=0.3: stations.append(key)
		elif _minor.has(key) or key.ends_with(" B口"): minor.append(key)
		else: major.append(key)
	_names(stations,pad)
	_names(major,pad)
	_far_hospitals(pad)
	_names(minor,pad)
	_leftovers(visible_names,pad)
	_halt_names()
	_plot_marks(pad)
	_shop_marks(pad)

func _names(keys: Array, pad: int) -> void:
	for key in keys:
		if not expanded and not preferences.get("map_labels", true): break
		if not expanded and _indoors and key == "星河枕": continue
		if _marked(key) or not _ripe(key): continue
		var pos := screen(stops.get(key,places[key]))
		var indent := 20 if pos.distance_to(screen(here)) < 16 else 0
		if not Rect2(10,pad+12,size.x-20,size.y-pad*2-24).has_point(pos): continue
		var box := Rect2(pos-Vector2(8,13),Vector2(key.length()*16+27+indent,26))
		var write := pos+Vector2(9+indent if stops.has(key) else 12+indent,6)
		# 夜市在站东 9 米。拉近后把站名排在西侧，站点和摊位都能直接点。
		if stops.has(key) and ((key=="望山路" and zoom>=2.2) or not _free(box)):
			var width: int = key.length()*16+12+indent
			box = Rect2(pos-Vector2(width,13),Vector2(width+8,26))
			write = pos-Vector2(width-2,-6)
		if not _free(box) and (stops.has(key) or (zoom<0.3 and not key.ends_with("B口"))):
			# 右边被派出所这些标记占了，就写到点的上头
			box = Rect2(pos-Vector2(key.length()*8+2,37),Vector2(key.length()*16+4,22))
			write = pos-Vector2(key.length()*8,20)
		if not _free(box): continue
		_claim(key,box,stops.get(key,places[key]))
		if not stops.has(key): _badge(pos,8 if zoom>=0.3 else 6,_kind(key))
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

	var pad := (78 if touch else 70) if expanded else 30
	_wipe()
	if expanded and _hits:
		_reserve(Rect2(screen(_city+_hits[_selected].point)-Vector2(70,80),Vector2(140,88)))
	_place_marks(pad)
	_draw_buses()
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
	_place_names(names,pad)
	if active:
		var pin := end
		if not expanded:
			var delta := end-size/2
			pin = size/2+delta/maxf(1,maxf(absf(delta.x)/110,absf(delta.y)/80))
		draw_circle(pin,10,INK)
		draw_circle(pin,8,GOLD)
		draw_circle(pin,4,INK)
	if Rect2(Vector2.ZERO,size).grow(17).has_point(screen(here)):
		var arrow := PackedVector2Array()
		for q in [Vector2(0,-14),Vector2(10,11),Vector2(0,6),Vector2(-10,11)]:
			arrow.append(screen(here)+q.rotated(yaw))
		draw_circle(screen(here),16,SLIP)
		draw_arc(screen(here),15,0,TAU,40,INK,2,true)
		draw_colored_polygon(arrow,RED)
	if expanded and _hits: _shop_pin()
	draw_rect(Rect2(0,0,size.x,pad),SLIP)
	draw_rect(Rect2(0,size.y-pad,size.x,pad),SLIP)
	draw_line(Vector2(0,pad),Vector2(size.x,pad),INK,1.5)
	draw_line(Vector2(0,size.y-pad),Vector2(size.x,size.y-pad),INK,1.5)
	var name_on_map := "东院大门" if seeking_pillow() and not _indoors else destination
	var status := name_on_map+" · "+distance_text(remaining) if active else ("地图与导航" if touch else "N  地图与导航")
	if expanded:
		caption(Vector2(180,size.y-26),_warning if _warning else status, RED if _warning else MINT,20)
		var hint := "左键标点或选地名　 拖动平移　 滚轮缩放　 右键取消　 红蓝地铁 · 绿方块公交站"
		if touch: hint = "点选地名或标点　 单指平移　 双指缩放　 红蓝地铁 · 绿方块公交站"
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
