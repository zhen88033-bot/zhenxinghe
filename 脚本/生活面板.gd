extends Control
## 随身生活面板。配送、补给点统一用地图的全局坐标，跨区后仍可追踪。
const Life := preload("res://脚本/生存.gd")
const MapView := preload("res://脚本/地图.gd")
const GOLD := Color("ffcf83")
const MINT := Color("71efdb")
const PAPER := Color("ecf5fa")
const RED := Color("ff967d")
const FONT := preload("res://资源/字体.tres")
signal closed
var life: Life
var atlas: MapView
var world: Travel
var opened := false
var buttons: Array[Button] = []
var feedback := ""
var refresh := 0.0
var home := false
var stop := ""
var offer := ""
var nearest := ""
var near_distance := INF
var center := Vector2.ZERO
var showtime := preload("res://脚本/生活演出.gd").new()
var sleeping := false
var cancel_pending := false
var touch := preload("res://脚本/设置.gd").mobile()
var key := "点「生活」" if touch else "按 I "
var corner := Vector2(650,76) if touch else Vector2(24,66)  # 触屏左上角留给按钮

func setup(map: MapView) -> void:
	atlas = map
	world = map.travel
	life = world.player.life
	add_child(showtime)
	showtime.setup(world)
	life.message.connect(_notice)
	world.day_night.elapsed_hours.connect(_elapsed)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	for i in 12:
		var b := Button.new()
		b.size = Vector2(342, 49)
		b.focus_mode = FOCUS_NONE
		b.add_theme_font_override("font", FONT)
		b.add_theme_font_size_override("font_size", 18)
		for state in ["normal","hover","pressed","disabled"]:
			var style := StyleBoxFlat.new()
			style.set_corner_radius_all(8)
			style.bg_color = Color({"normal":"243b4c","hover":"376260","pressed":"407977","disabled":"182a38"}[state])
			b.add_theme_stylebox_override(state,style)
		b.pressed.connect(request.bind(i))
		b.hide()
		add_child(b)
		buttons.append(b)
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	center = (size - Vector2(780,680)) * 0.5
	for i in buttons.size():
		buttons[i].position = center + Vector2(36 + (i%2)*366, 220 + floori(i/2.0)*58)

func _notice(words: String) -> void:
	if opened: feedback = words
	else: world.player.notice.emit(words)
	if life.data.job == "" and atlas.destination.begins_with("配送 · "): atlas.clear()

func _elapsed(hours: float) -> void:
	if world.dream.state != Dream.AWAKE: return
	var p := world.player
	var run := not p.riding and not p.flying and not p.locked and Vector2(p.velocity.x,p.velocity.z).length() > p.walk_speed + 0.5
	life.advance(hours, run, sleeping)

func _point(title: String) -> Vector2:
	# 新华广场的地图中心在路口，接单和交付都在地铁口。
	return atlas.stops.get(title,atlas.places[title])

func _locate() -> void:
	var p := world.player
	var here := atlas.flat(world.where())
	home = world.house != null and world.in_city and world.house.at_home(p.global_position)
	if not world.in_city:
		var yard := world.get_parent().get_node("东院") as Node3D
		var local := yard.to_local(p.global_position)
		home = Rect2(0,-14,21,29).has_point(Vector2(local.x,local.z)) and absf(local.y) < 3
	near_distance = INF
	for title in Life.STOPS:
		var dist := here.distance_to(_point(title))
		if dist < near_distance:
			near_distance = dist
			nearest = title
	stop = nearest if near_distance <= (35 if world.in_city else 16) and absf(p.global_position.y) < 6 else ""
	offer = ""
	if stop != "":
		var index := Life.STOPS.find(stop)
		offer = Life.STOPS[1-index if index < 2 else 2+(index-2+1+life.data.orders%3)%4]

func show_menu(value: bool) -> void:
	opened = value
	cancel_pending = false
	mouse_filter = MOUSE_FILTER_STOP if value else MOUSE_FILTER_IGNORE
	feedback = ""
	for b in buttons: b.visible = value
	if value:
		show()
		_refresh()
	queue_redraw()

func tick(dt: float, hud: bool) -> void:
	visible = hud and life.data.enabled and world.dream.state == Dream.AWAKE
	refresh -= dt
	if visible and refresh <= 0:
		refresh = 0.25
		_locate()
		queue_redraw()

func _refresh() -> void:
	_locate()
	var d := life.data
	var n: Array = d.needs
	var shop := stop != ""
	var active: bool = d.job != ""
	var arrived: bool = active and stop == d.job
	var labels := [
		"吃便当  ×%d   ·   饱腹 +45" % d.food, "喝水  ×%d   ·   水分 +50" % d.water,
		"买便当   ¥12", "买水   ¥3",
		"做饭喝茶   ·   饱腹 +65  水分 +60", "在家洗漱   ·   卫生 +80",
		"睡一觉   ·   8 小时" if home else "就地休息   ·   1 小时", "给朋友打电话   ·   心情 +35",
		("送达外卖   +¥%d" % life.reward() if arrived else "确认放弃" if cancel_pending else "放弃配送") if active else ("接外卖单去 " + offer if shop else "到补给点接外卖单"),
		"导航去 " + (d.job if active else nearest),
		"切回自由探索" if d.enabled else "开启生存玩法", "返回游戏" if touch else "返回游戏     I / Esc"]
	var disabled := [d.food <= 0 or n[1]>=100, d.water <= 0 or n[2]>=100,
		not shop or d.cash<12 or d.food>=9, not shop or d.cash<3 or d.water>=9,
		not home or (n[1]>=100 and n[2]>=100), not home or n[4]>=100, false, n[5]>=100, not active and not shop, false, false, false]
	for i in buttons.size():
		buttons[i].text = labels[i]
		buttons[i].disabled = disabled[i] or (i<10 and not d.enabled)
	queue_redraw()

func _route(title: String, job: bool) -> void:
	atlas.update_map(1,true)
	atlas.navigate(_point(title), ("配送 · " if job else "补给 · ") + title)

func request(i: int) -> void:
	if not opened or buttons[i].disabled: return
	var title: String = {0:"吃饭",1:"喝水",4:"吃饭",5:"洗漱",6:"睡觉" if home else "休息",7:"电话"}.get(i,"")
	if i == 8 and life.data.city.route:
		feedback = "正在出车，请先在手机结束本趟"
		queue_redraw()
		return
	if i == 8:
		if life.data.job == "": title = "取件"
		elif life.data.job == stop: title = "交付"
	if not title:
		act(i)
		return
	closed.emit()
	showtime.start(title,_settle.bind(i))

func _settle(i: int) -> String:
	_apply(i)
	return feedback

func act(i: int) -> void:
	if not opened or buttons[i].disabled: return
	_apply(i)

func _apply(i: int) -> void:
	var d := life.data
	if i != 8: cancel_pending = false
	var hours := 0.0
	feedback = ""
	match i:
		0:
			d.food -= 1
			life.change(1,45)
		1:
			d.water -= 1
			life.change(2,50)
		2:
			d.cash -= 12
			d.food += 1
		3:
			d.cash -= 3
			d.water += 1
		4:
			hours = 0.5
			life.change(1,65)
			life.change(2,60)
			feedback = "热饭和茶水都备好了"
		5:
			hours = 0.25
			life.change(4,80)
			life.change(5,10)
		6:
			sleeping = true
			hours = 8 if home else 1
			feedback = "休息了 %d 小时" % hours
		7:
			hours = 0.5
			life.change(5,35)
		8:
			if d.job == "":
				d.job = offer
				d.bonus = 3.0
				_route(offer,true)
				feedback = "已接单，到%s附近下车%s交付" % [offer,key]
			else:
				if stop == d.job:
					var pay := life.reward()
					d.cash += pay
					d.orders += 1
					life.change(5,10)
					feedback = "送达%s，收入 ¥%d" % [stop,pay]
				elif not cancel_pending:
					cancel_pending = true
					feedback = "再按一次确认放弃，关闭面板可保留订单"
					_refresh()
					return
				else: feedback = "已放弃配送"
				cancel_pending = false
				d.job = ""
				d.bonus = 0.0
				if atlas.destination.begins_with("配送 · "): atlas.clear()
		9:
			_route(d.job if d.job else nearest, d.job != "")
			closed.emit()
			return
		10:
			d.enabled = not d.enabled
			feedback = "生存已开启" if d.enabled else "自由探索中，需求和订单计时已暂停"
		11:
			closed.emit()
			return
	if hours > 0: world.day_night.advance_time(hours)
	sleeping = false
	_refresh()

func _text(p: Vector2, words: String, color := PAPER, fs := 18) -> void:
	draw_string(FONT,p,words,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,color)

func _card(p: Vector2, extent: Vector2) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("101e2cf5")
	style.set_corner_radius_all(16)
	draw_style_box(style,Rect2(p,extent))

func _draw() -> void:
	var d := life.data
	if opened:
		draw_rect(Rect2(Vector2.ZERO,size),Color(0.01,0.035,0.065,0.68))
		_card(center,Vector2(780,680))
		_text(center+Vector2(36,52),"日常生活     " + world.day_night.clock(),PAPER,25)
		_text(center+Vector2(495,50),"¥ %d     已送 %d 单" % [d.cash,d.orders],GOLD,21)
		var place := ("家中  ·  " if home else "") + (stop+"补给点" if stop else "最近补给点  %s   %d m" % [nearest,near_distance])
		_text(center+Vector2(36,199),place,MINT)
		_text(center+Vector2(36,599),feedback if feedback else "东院和城里 13 层家中可免费做饭、洗漱和睡觉。背包每种限带 9 份。",GOLD)
		_text(center+Vector2(36,637),_order() if d.job else "配送限时 3 小时内加 ¥12，心情达到 70 再加 ¥5。卫生低会影响心情。",PAPER,17)
	else:
		_card(corner,Vector2(306,186 if d.job or not life.can_run() else 154))
		_text(corner+Vector2(18,30),("生活     ¥ %d" if touch else "[ I ]  生活     ¥ %d") % d.cash,GOLD)
		if stop: _text(corner+Vector2(190,30),"可补给",MINT,16)
		if d.job or not life.can_run(): _text(corner+Vector2(18,169),_order() if d.job else "虚弱  ·  %s补给或休息" % key,GOLD,16)
	for i in Life.NAMES.size():
		var value: float = d.needs[i]
		var pos := center+Vector2(36+i%3*244,97+floori(i/3.0)*48) if opened else corner+Vector2(18+i%2*142,62+floori(i/2.0)*34)
		var width := 218 if opened else 126
		var tint := RED if value < 25 else GOLD if value < 45 else MINT
		_text(pos,"%s   %d" % [Life.NAMES[i],roundi(value)],tint,16)
		draw_rect(Rect2(pos+Vector2(0,7),Vector2(width,4)),Color("365065"))
		draw_rect(Rect2(pos+Vector2(0,7),Vector2(width*value/100.0,4)),tint)

func _order() -> String:
	var d := life.data
	return "送往%s  ·  ¥%d  %s" % [d.job,life.reward(),"可交付" if stop == d.job else "加急 %d 分" % ceili(d.bonus*60) if d.bonus > 0 else "普通单"]
