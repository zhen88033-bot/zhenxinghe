extends Control
const Rail := preload("res://脚本/地铁线路.gd")
const Car := preload("res://脚本/地铁车厢.gd")
enum Phase { STREET, CHOOSE, WAIT, BOARD, RUN, STOP }
var rail := Rail.new()
var world: Travel
var gates := {}
var phase := Phase.STREET
var station := ""
var legs := []
var index := 0
var elapsed := 0.0
var duration := 0.0
var rate := 12.0
var car: Car
var menu := ColorRect.new()
var info: Label
var confirm: Button
var status := Label.new()
var saved_mouse: Input.MouseMode
var fare := 0
var speed := 0.0
var accel_time := 0.0
var view := Vector2.ZERO

class Gate extends StaticBody3D:
	var title: String
	var metro: Control
	func prompt() -> String:
		return "地铁 · "+title+"　进站选线"
	func use() -> void:
		metro.enter(title)

func setup(travel: Travel, atlas: Control) -> void:
	world = travel
	process_mode = Node.PROCESS_MODE_PAUSABLE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	var builder := Car.new()
	for title in rail.points:
		var gate := Gate.new()
		gate.title = title
		gate.name = "地铁_"+title
		gate.metro = self
		gate.position = rail.site(title,world,atlas.network)
		if title == Rail.HUB:
			gate.rotation.y = world.city.get_node("进城的地方").rotation.y
		else:
			world.city.clear_site(gate.transform,Vector2(7,8))
		builder.entrance(gate,title)
		world.city.add_child(gate)
		gates[title] = gate
		var exit := gate.transform*Vector3(0,0,4)
		atlas.stops[title] = atlas.flat(world.city.position+exit)
		if title != Rail.HUB: atlas.places[title] = atlas.stops[title]
	builder.free()
	atlas.places.erase("乌兰夫纪念馆站")
	atlas.shortcuts["呼和浩特东站"] = atlas.stops["呼和浩特东站"]
	add_child(menu)
	menu.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	menu.color = Color("081827f5")
	add_child(status)
	status.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	status.grow_horizontal = GROW_DIRECTION_BOTH
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.position.y = 48
	status.add_theme_font_size_override("font_size",23)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("091f32ed")
	bg.set_content_margin_all(14)
	status.add_theme_stylebox_override("normal",bg)
	status.mouse_filter = MOUSE_FILTER_IGNORE
	hide()

func label(parent: Control, words: String, size_px: int, tint := Color.WHITE) -> Label:
	var item := Label.new()
	item.text = words
	item.add_theme_font_size_override("font_size",size_px)
	item.add_theme_color_override("font_color",tint)
	parent.add_child(item)
	return item

func enter(title: String) -> void:
	var player := world.player
	if phase != Phase.STREET or player.locked or player.riding or not world.in_city or world._busy: return
	if player.flying: player.set_flying(false)
	player.locked = true
	station = title
	world.day_night.on_metro = true
	saved_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	phase = Phase.CHOOSE
	show()
	status.hide()
	menu.show()
	var center := CenterContainer.new()
	menu.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var list := VBoxContainer.new()
	center.add_child(list)
	list.add_theme_constant_override("separation",10)
	label(list,"呼和浩特地铁    /    "+title+"     "+world.day_night.clock(),30)
	label(list,"选择目的站　 ·　 新华广场可换乘　 ·　 模拟运营 06:00 – 22:00",19,Color("92cfda"))
	for n in 2:
		var line: Array = Rail.LINES[n]
		var header := label(list,"   %d 号线     %s   →   %s"%[n+1,line[0],line[-1]],21)
		var stripe := StyleBoxFlat.new()
		stripe.bg_color = Rail.COLORS[n]
		stripe.set_content_margin_all(6)
		header.add_theme_stylebox_override("normal",stripe)
		var grid := GridContainer.new()
		grid.columns = 6
		list.add_child(grid)
		for stop in line:
			var button := Button.new()
			button.text = stop if stop != station else "● "+stop
			button.custom_minimum_size = Vector2(171,42)
			button.add_theme_font_size_override("font_size",18)
			button.disabled = stop == station
			button.pressed.connect(select.bind(stop))
			grid.add_child(button)
	info = label(list,"请选择下车站",21,Color("ffd491"))
	var actions := HBoxContainer.new()
	list.add_child(actions)
	for words in ["进站乘车","返回街面  Esc"]:
		var button := Button.new()
		actions.add_child(button)
		button.text = words
		button.custom_minimum_size = Vector2(220,46)
		button.add_theme_font_size_override("font_size",21)
		if actions.get_child_count()==1:
			confirm = button
			confirm.disabled = true
			confirm.pressed.connect(board)
		else: button.pressed.connect(leave)

func select(stop: String) -> void:
	legs = rail.route(station,stop)
	var meters := 0.0
	for leg in legs: meters += leg.meters
	fare = 2
	for threshold in [5000,10000,15000,22000,29000,38000]:
		if meters>threshold: fare+=1
	var transfer := "直达" if legs[0].line==legs[-1].line else "新华广场换乘 %d 号线"%(legs[-1].line+1)
	info.text = "到 %s　 %d 号线往 %s　 %s　 %d 站　 约 %.1f 公里　 估价 %d 元"%[stop,legs[0].line+1,legs[0].toward,transfer,legs.size(),meters/1000,fare]
	confirm.disabled = world.day_night.hour < 6 or world.day_night.hour >= 22
	if confirm.disabled: info.text = "已停运　请返回街面，按住 X 或 Z 调至 06:00 – 22:00"

func board() -> void:
	if phase != Phase.CHOOSE or confirm.disabled: return
	menu.hide()
	status.show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if OS.has_environment("DREAM_TEST") else Input.MOUSE_MODE_CAPTURED
	car = Car.new()
	world.add_child(car)
	car.build()
	index = 0
	wait_train()

func wait_train() -> void:
	phase = Phase.WAIT
	elapsed = 0
	duration = 54 if index == 0 else 105
	view = Vector2.ZERO
	car.camera.position = Vector3(0,1.56,-4.5)
	car.camera.rotation = Vector3(0,PI,0)
	car.board.text = station
	car.platform.position.x = 0
	car.open_doors(0)
	car.display.text = "%d 号线    开往  %s"%[legs[index].line+1,legs[index].toward]
	update_scene()

func _unhandled_input(event: InputEvent) -> void:
	if phase <= Phase.CHOOSE: return
	if event is InputEventMouseMotion:
		view.x = clampf(view.x-event.relative.x*world.player.mouse_sense,-1.4,1.4)
		view.y = clampf(view.y-event.relative.y*world.player.mouse_sense,-0.85,0.8)
		car.camera.rotation = Vector3(view.y,view.x+(PI if phase == Phase.WAIT else 0.0),0)
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_E:
				if phase == Phase.STOP: leave()
			KEY_SPACE:
				rate = 1.0 if rate == 12 else 12.0
			KEY_ENTER:
				if world.day_night.running: world.day_night.hour += (duration-elapsed)/3600.0
				elapsed = duration

func _process(dt: float) -> void:
	if phase <= Phase.CHOOSE: return
	var step := minf(duration-elapsed,dt*rate)
	if world.day_night.running: world.day_night.hour += step/3600.0
	elapsed += step
	update_scene()
	if elapsed < duration: return
	elapsed = 0
	match phase:
		Phase.WAIT:
			phase = Phase.BOARD
			duration = 24
			car.camera.position = Vector3(0,1.48,0.63)
			view = Vector2.ZERO
			car.camera.rotation = Vector3.ZERO
			car.ding()
		Phase.BOARD: depart()
		Phase.RUN:
			station = legs[index].end
			phase = Phase.STOP
			duration = 36
			car.board.text = station
			car.ding()
		Phase.STOP:
			index += 1
			if index == legs.size(): leave()
			elif legs[index].line != legs[index-1].line: wait_train()
			else: depart()

func depart() -> void:
	phase = Phase.RUN
	var meters: float = legs[index].meters
	# 对称加减速，1 m/s²，最高 80 km/h
	accel_time = minf(80/3.6,sqrt(meters))
	duration = meters/accel_time+accel_time
	car.open_doors(0)
	car.display.text = "下一站   "+legs[index].end

func update_scene() -> void:
	var leg: Dictionary = legs[index]
	var left := duration-elapsed
	var message := ""
	var above := station in ["白塔西","白塔"]
	speed = 0
	match phase:
		Phase.WAIT:
			message = ("候车" if index==0 else "新华广场 · 换乘")+"   %d 秒"%ceili(left)
			var approach := clampf(left-6,0,15)
			car.carriage.position.x = -0.5*approach*approach
			speed = approach if left<21 else 0.0
			car.open_doors(1.0-smoothstep(2,6,left))
		Phase.BOARD:
			message = station+"   即将发车"
			car.open_doors(smoothstep(0,5,left))
		Phase.RUN:
			speed = minf(accel_time,minf(elapsed,left))
			var distance := 0.5*speed*speed+accel_time*maxf(0,minf(elapsed,left)-accel_time)
			var arriving := elapsed>left
			car.platform.position.x = distance if arriving else -distance
			if arriving: car.board.text = leg.end
			var progress: float = leg.meters-distance if arriving else distance
			car.tunnel.position.x = fposmod(-progress,8)
			car.skyline.position.x = fposmod(-progress,55)
			above = leg.start in ["什兰岱","白塔西","白塔"] and leg.end in ["什兰岱","白塔西","白塔"]
			if leg.start=="什兰岱": above = above and progress>200
			if leg.end=="什兰岱": above = above and progress<leg.meters-200
			message = "下一站  %s　 %02d km/h　 约 %d 秒"%[leg.end,roundi(speed*3.6),ceili(left)]
		Phase.STOP:
			car.open_doors(smoothstep(0,4,elapsed)*smoothstep(0,4,left))
			car.display.text = station+"   到站"
			message = station+"  到站    E 下车"
			if index+1 == legs.size(): message = station+"  已到达目的站，即将出站"
			elif legs[index+1].line != leg.line: message += "  ·  即将换乘"
	car.tunnel.visible = not above
	car.skyline.visible = above
	car.motor.volume_db = lerpf(-48,-10,sqrt(speed/23.0))
	car.motor.pitch_scale = 0.55+speed/27.0
	status.text = "%d 号线    往 %s    /    %s    ·    目的站 %s\n空格  切换速度 ×%d      回车  跳过当前阶段"%[leg.line+1,leg.toward,message,legs[-1].end,int(rate)]

func leave() -> void:
	var player := world.player
	if car:
		car.queue_free()
		car = null
		player.cam.current = true
		var gate: Gate = gates[station]
		player.global_position = gate.to_global(Vector3(0,0.25,4))
		player.look_to(gate.global_rotation.y,0)
		world.city.follow(player.global_position)
		world.notice.emit("地铁出站   "+station)
	for child in menu.get_children(): child.queue_free()
	legs.clear()
	phase = Phase.STREET
	world.day_night.on_metro = false
	player.locked = false
	Input.mouse_mode = saved_mouse
	hide()
