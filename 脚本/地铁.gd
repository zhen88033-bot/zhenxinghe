extends Control
const Rail := preload("res://脚本/地铁线路.gd")
const Car := preload("res://脚本/地铁站.gd")
const Look := preload("res://脚本/界面样式.gd")
const Settings := preload("res://脚本/设置.gd")
enum Phase { STREET, CHOOSE, HALL, SCAN, PASS, LIFT, WAIT, BOARD, RUN, STOP, PLATFORM }
var staff
func work():
	return staff.post.piece if staff and staff.active() else null

var rail := Rail.new()
var world: Travel
var gates := {}
var second := {}
var exit_b := false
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
	var letter := "A"
	var title: String
	var metro: Control
	func prompt() -> String:
		return "地铁 · "+title+" "+letter+" 口　进入站厅"
	func use() -> void:
		metro.enter(title,letter == "B")

func setup(travel: Travel, atlas: Control) -> void:
	world = travel
	process_mode = Node.PROCESS_MODE_PAUSABLE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	var builder := preload("res://脚本/地铁车厢.gd").new()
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
		var other := Gate.new()
		other.title = title
		other.name = "地铁_"+title+"_B"
		other.letter = "B"
		other.metro = self
		other.position = rail.site(title,world,atlas.network,atlas.flat(gate.position))
		other.rotation.y = PI
		world.city.clear_site(other.transform,Vector2(7,8))
		builder.entrance(other,title,"B")
		world.city.add_child(other)
		second[title] = other
		atlas.places[title+" B口"] = atlas.flat(world.city.position+other.transform*Vector3(0,0,4))
		var exit := gate.transform*Vector3(0,0,4)
		atlas.stops[title] = atlas.flat(world.city.position+exit)
		if title != Rail.HUB: atlas.places[title] = atlas.stops[title]
	builder.free()
	atlas.places.erase("雁南纪念馆站")
	atlas.shortcuts["枕川东站"] = atlas.stops["枕川东站"]
	add_child(menu)
	menu.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	menu.color = Look.SHADE
	theme = Look.THEME
	add_child(status)
	status.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	status.grow_horizontal = GROW_DIRECTION_BOTH
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.grow_vertical = GROW_DIRECTION_BEGIN
	status.offset_bottom = -36
	status.add_theme_font_size_override("font_size",21)
	status.theme_type_variation = &"PaperSlip"
	status.mouse_filter = MOUSE_FILTER_IGNORE
	hide()

func label(parent: Control, words: String, size_px: int, tint := Look.INK) -> Label:
	var item := Label.new()
	item.text = words
	item.add_theme_font_size_override("font_size",size_px)
	item.add_theme_color_override("font_color",tint)
	parent.add_child(item)
	return item

func enter(title: String, via_b := false) -> void:
	var player := world.player
	if phase != Phase.STREET or player.locked or player.riding or not world.in_city or world._busy: return
	if player.flying: player.set_flying(false)
	exit_b = via_b
	player.locked = true
	station = title
	world.day_night.on_metro = true
	saved_mouse = Input.mouse_mode
	car = Car.new()
	world.add_child(car)
	car.build_station()
	car.carriage.position.x = -120
	car.configure(station,0 if station in Rail.LINES[0] else 1,"")
	car.motor.volume_db = -55
	car.tunnel.visible = not car.elevated
	car.skyline.visible = car.elevated
	show()
	menu.hide()
	zone = Zone.PUBLIC
	onboard = false
	arrived = false
	to_hall(15,0)
	capture_mouse()

func capture_mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Settings.free_mouse() else Input.MOUSE_MODE_CAPTURED

func choose() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	phase = Phase.CHOOSE
	show()
	status.hide()
	menu.show()
	var center := CenterContainer.new()
	menu.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"KangPanel"
	center.add_child(panel)
	var list := VBoxContainer.new()
	panel.add_child(list)
	list.add_theme_constant_override("separation",10)
	label(list,"枕川地铁　/　"+station+"　　"+world.day_night.clock(),28).add_theme_font_override("font",Look.bold())
	label(list,"选择目的站　 ·　 星华广场可换乘　 ·　 模拟运营 06:00 – 22:00",18,Look.MUTED)
	for n in 2:
		var line: Array = Rail.LINES[n]
		var header := label(list,"   %d 号线     %s   →   %s"%[n+1,line[0],line[-1]],21,Look.SLIP)
		var stripe := StyleBoxFlat.new()
		stripe.bg_color = Rail.COLORS[n]
		stripe.set_content_margin_all(6)
		header.add_theme_stylebox_override("normal",stripe)
		var grid := GridContainer.new()
		grid.columns = 6
		grid.add_theme_constant_override("h_separation",8)
		grid.add_theme_constant_override("v_separation",9)
		list.add_child(grid)
		for stop in line:
			var button := Look.enamel(Button.new(),17,6)
			button.text = stop if stop != station else "● "+stop
			button.custom_minimum_size = Vector2(171,40)
			button.disabled = stop == station
			button.pressed.connect(select.bind(stop))
			grid.add_child(button)
	info = label(list,"请选择下车站",20,Look.BLUE)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation",14)
	list.add_child(actions)
	for words in ["确认车票","返回站厅" if preload("res://脚本/设置.gd").mobile() else "返回站厅  Esc"]:
		var button := Look.enamel(Button.new(),20)
		actions.add_child(button)
		button.text = words
		button.custom_minimum_size = Vector2(220,46)
		if actions.get_child_count()==1:
			confirm = button
			confirm.disabled = true
			confirm.pressed.connect(board)
		else: button.pressed.connect(cancel_menu)

func select(stop: String) -> void:
	legs = rail.route(station,stop)
	var meters := 0.0
	for leg in legs: meters += leg.meters
	fare = 2
	for threshold in [5000,10000,15000,22000,29000,38000]:
		if meters>threshold: fare+=1
	var transfer := "直达" if legs[0].line==legs[-1].line else "星华广场换乘 %d 号线"%(legs[-1].line+1)
	info.text = "到 %s　 %d 号线往 %s　 %s　 %d 站　 约 %.1f 公里　 估价 %d 元"%[stop,legs[0].line+1,legs[0].toward,transfer,legs.size(),meters/1000,fare]
	confirm.disabled = world.day_night.hour < 6 or world.day_night.hour >= 22
	if confirm.disabled: info.text = "已停运　请返回街面，按住 X 或 Z 调至 06:00 – 22:00"

enum Zone { PUBLIC, CHECKED, PAID }
var zone := Zone.PUBLIC
var returning := false
var onboard := false
var target_height := 0.0
var origin_height := 0.0
var arrived := false
var motion_start := Vector3.ZERO
var motion_end := Vector3.ZERO

func cancel_menu() -> void:
	for child in menu.get_children(): child.queue_free()
	menu.hide()
	status.show()
	phase = Phase.HALL
	capture_mouse()

func to_hall(z: float, yaw: float) -> void:
	phase = Phase.HALL
	car.hall.show()
	car.platform.hide()
	car.carriage.hide()
	car.tunnel.hide()
	car.skyline.hide()
	car.lift.show()
	car.lift.position.y = car.hall_height
	car.camera.position = Vector3(0,car.hall_height+1.6,z)
	look(yaw)
	refresh()

func look(yaw: float) -> void:
	view = Vector2(yaw,0)
	car.camera.rotation = Vector3(0,yaw,0)

func board() -> void:
	if phase != Phase.CHOOSE or confirm.disabled: return
	cancel_menu()
	index = 0
	set_line()
	to_hall(10.6,0)
	cross_lane(true,false)

func set_line() -> void:
	car.configure(station,legs[index].line,legs[index].toward)
	car.display.text = "%d 号线    开往  %s"%[legs[index].line+1,legs[index].toward]

func cross_lane(security: bool, back: bool) -> void:
	returning = back
	phase = Phase.SCAN if security else Phase.PASS
	elapsed = 0
	duration = 1.9 if security and not back else 1.45
	motion_start = car.camera.position
	var z := 9.0 if security else 4.0
	motion_end = Vector3(0,motion_start.y,z+(1.65 if back else -1.65))
	car.scan.visible = security and not back
	car.ding()

func ride_lift(up_to_hall: bool, change := false) -> void:
	returning = up_to_hall
	if change: arrived = false
	origin_height = car.lift.position.y
	target_height = car.hall_height if returning else 0.0
	if change:
		index += 1
		# 以新站台为零点，保持同一站厅高度。
		var old := car.hall_height
		set_line()
		origin_height = car.hall_height-old
		car.lift.position.y = origin_height
	phase = Phase.LIFT
	duration = 3.2+absf(target_height-origin_height)*0.24
	elapsed = 0
	car.camera.position = Vector3(0,origin_height+1.6,-8.2)
	look(PI)
	car.motor.volume_db = -55
	car.indicator.text = ""
	car.level.text = "2F   站厅" if returning and car.elevated else ("B1   站厅" if returning else car.floor_name())
	car.ding()

func show_platform() -> void:
	car.hall.hide()
	car.platform.show()
	car.carriage.show()
	car.tunnel.visible = not car.elevated
	car.skyline.visible = car.elevated
	car.lift.position.y = 0
	car.lift.show()

func wait_train() -> void:
	show_platform()
	if arrived:
		step_off()
		return
	phase = Phase.WAIT
	elapsed = 0
	duration = 54
	onboard = false
	car.carriage.position.x = -112.5
	car.open_doors(0)
	car.platform.position.x = 0
	set_line()
	update_scene()

func step_off() -> void:
	arrived = true
	onboard = false
	phase = Phase.PLATFORM
	car.lift.position.y = 0
	car.lift.show()
	car.open_doors(1)
	look(0)

func needs_transfer() -> bool:
	return index+1 < legs.size() and legs[index+1].line != legs[index].line

func can_resume() -> bool:
	return phase == Phase.PLATFORM and index+1 < legs.size() and not needs_transfer()

func board_car() -> void:
	if can_resume():
		index += 1
		arrived = false
		phase = Phase.BOARD
		duration = 48
		elapsed = 0
		set_line()
	onboard = true

func interact() -> void:
	if work() and work().interact(): return
	var p := car.camera.position
	var middle := absf(p.x)<1.55
	match phase:
		Phase.HALL:
			if zone == Zone.PUBLIC and p.z >= 14: leave()
			elif zone == Zone.PUBLIC and middle and p.z <= 11.6: choose()
			elif zone == Zone.CHECKED and middle:
				if cos(view.x)<0: cross_lane(true,true)
				else: cross_lane(false,false)
			elif zone == Zone.PAID and middle:
				if p.z >= 1.4 and cos(view.x)<0: cross_lane(false,true)
				elif p.z <= -4.4: ride_lift(false)
		Phase.WAIT,Phase.BOARD,Phase.PLATFORM:
			if middle and p.z <= -4.4 and not onboard:
				ride_lift(true)
			elif (phase == Phase.BOARD or can_resume()) and absf(p.x)<5.8 and absf(p.x-roundf(p.x/5)*5)<0.86:
				if onboard:
					onboard = false
					car.camera.position.z = -2.8
				elif p.z >= -4.4:
					board_car()
					car.camera.position.z = -0.2
					look(0)
		Phase.STOP:
			if elapsed >= 0.4:
				car.camera.position.x = clampf(roundf(p.x/5)*5,-5,5)
				car.camera.position.z = -2.8
				step_off()

func _unhandled_input(event: InputEvent) -> void:
	if phase <= Phase.CHOOSE or (event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION): return
	if event is InputEventMouseMotion:
		var turn := world.player.look_delta(event.relative)
		view.x -= turn.x
		view.y = clampf(view.y-turn.y,-1.45,1.45)
		car.camera.rotation = Vector3(view.y,view.x,0)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and world.player.preferences.get("mouse_use", true):
		interact()
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_E: interact()
			KEY_SPACE: rate = 1.0 if rate == 12 else 12.0
			KEY_ENTER:
				if phase in [Phase.RUN,Phase.WAIT] or (phase == Phase.BOARD and onboard) or (phase == Phase.STOP and not needs_transfer() and index+1<legs.size()):
					if world.day_night.running: world.day_night.advance_time((duration-elapsed)/3600.0)
					elapsed = duration
					if phase == Phase.STOP: continue_trip()
			KEY_Q:
				if phase == Phase.HALL and zone == Zone.PUBLIC:
					exit_b = not exit_b
				if phase == Phase.PLATFORM and needs_transfer() and absf(car.camera.position.x)<1.55 and car.camera.position.z <= -4.4:
					ride_lift(false,true)

func walk(delta: Vector3) -> void:
	var p := car.camera.position
	var q := p+delta
	if phase == Phase.HALL:
		var low := [10.0,5.3,-6.55]
		var high := [17.25,8.3,2.7]
		q.z = clampf(q.z,low[zone],high[zone])
		q.x = clampf(q.x,-8.45,8.45)
		for axis in [0,2]:
			var candidate := p
			candidate[axis] = q[axis]
			var blocked := false
			for z in [-4,2,11]:
				if absf(absf(candidate.x)-4.6)<0.88 and absf(candidate.z-z)<0.88: blocked = true
			if candidate.x>1.4 and candidate.x<5.8 and absf(candidate.z-12)<0.8: blocked = true
			if candidate.x>-3.45 and candidate.x< -1 and absf(candidate.z-9)<2.5: blocked = true
			if not blocked: p = candidate
	elif phase in [Phase.WAIT,Phase.BOARD,Phase.STOP,Phase.RUN,Phase.PLATFORM]:
		var door := roundf(q.x/5)*5
		var aligned := absf(q.x-door)<0.56 and absf(door)<=5
		var opened := phase == Phase.BOARD or can_resume() or (phase == Phase.STOP and elapsed>=0.4)
		if not onboard:
			q.x = clampf(q.x,-54,54)
			q.z = clampf(q.z,-6.5 if absf(q.x)<1.7 else -6.15,-1.5 if opened and aligned else -2.05)
			if q.z >= -1.51:
				board_car()
				q.z = -1.28
		else:
			q.x = clampf(q.x,-9.3,9.3)
			q.z = clampf(q.z,(-1.55 if opened else -1.08) if aligned else -0.42,1.05 if aligned else 0.42)
			if q.z <= -1.54:
				q.z = -1.8
				onboard = false
				if phase == Phase.STOP: step_off()
		p = q
	car.camera.position = p

func _process(dt: float) -> void:
	if phase <= Phase.CHOOSE: return
	var player := world.player
	var f := player._key(KEY_W)-player._key(KEY_S)+player._key(KEY_UP)-player._key(KEY_DOWN)
	var s := player._key(KEY_D)-player._key(KEY_A)+player._key(KEY_RIGHT)-player._key(KEY_LEFT)
	var move := Basis(Vector3.UP,view.x)*Vector3(s,0,-f).limit_length()
	walk(move*minf(dt,0.08)*(player.run_speed if player.running_input() else player.walk_speed))
	if work(): work().place()
	var step := dt
	if phase in [Phase.RUN,Phase.WAIT,Phase.BOARD]: step *= rate
	if phase == Phase.BOARD and not onboard: step = 0
	if world.day_night.running: world.day_night.advance_time(step/3600.0)
	elapsed = minf(duration,elapsed+step)
	match phase:
		Phase.SCAN,Phase.PASS:
			var t := elapsed/duration
			car.camera.position = motion_start.lerp(motion_end,smoothstep(0.12,0.88,t))
			car.scan.position.y = 2.25*(1-t)
			if phase == Phase.PASS: car.slide_gate(smoothstep(0,0.22,t)*smoothstep(0,0.22,1-t))
			if t >= 1:
				car.scan.hide()
				if phase == Phase.SCAN: zone = Zone.PUBLIC if returning else Zone.CHECKED
				else: zone = Zone.CHECKED if returning else Zone.PAID
				phase = Phase.HALL
		Phase.LIFT:
			var left := duration-elapsed
			if elapsed >= 0.7 and left >= 0.7:
				car.hall.hide()
				car.tunnel.hide()
				car.skyline.hide()
				car.platform.hide()
				car.carriage.hide()
			elif left < 0.7:
				if returning: car.hall.show()
				else:
					show_platform()
					if not arrived: car.carriage.position.x = -112.5
			car.slide_lift(1-smoothstep(0,0.7,minf(elapsed,left)))
			car.lift.position.y = lerpf(origin_height,target_height,smoothstep(0.8,duration-0.8,elapsed))
			car.camera.position.y = car.lift.position.y+1.6
			car.indicator.text = car.level.text if left<=0.8 else ("↑" if target_height>origin_height else "↓")+"  %.1f m"%absf(target_height-car.lift.position.y)
			if left<=0:
				car.ding()
				if returning: to_hall(-6.3,PI)
				else:
					car.camera.position.z = -5.8
					wait_train()
		Phase.WAIT,Phase.BOARD,Phase.RUN,Phase.STOP:
			update_scene()
			if elapsed >= duration:
				match phase:
					Phase.WAIT:
						phase = Phase.BOARD
						duration = 48
						elapsed = 0
						car.ding()
					Phase.BOARD: depart()
					Phase.RUN:
						station = legs[index].end
						world.get_node("气象").announce()
						phase = Phase.STOP
						duration = 8
						elapsed = 0
						set_line()
						car.lift.show()
						car.ding()
					Phase.STOP:
						if index+1<legs.size() and not needs_transfer(): continue_trip()
	if phase not in [Phase.RUN,Phase.WAIT,Phase.BOARD,Phase.STOP]: refresh()
	elif elapsed == 0: update_scene()

func continue_trip() -> void:
	index += 1
	depart()

func depart() -> void:
	phase = Phase.RUN
	elapsed = 0
	car.lift.hide()
	var meters: float = legs[index].meters
	accel_time = minf(80/3.6,sqrt(meters))
	duration = meters/accel_time+accel_time
	car.open_doors(0)
	car.display.text = "下一站   "+legs[index].end
	car.camera.position.z = maxf(car.camera.position.z,-0.95)


func update_scene() -> void:
	var leg: Dictionary = legs[index]
	var left := duration-elapsed
	var message := ""
	var above := car.elevated
	speed = 0
	match phase:
		Phase.WAIT:
			message = ("候车" if index==0 else "星华广场 · 换乘")+"   %d 秒"%ceili(left)
			var approach := clampf(left-6,0,15)
			car.carriage.position.x = -0.5*approach*approach
			speed = approach if left<21 else 0.0
			car.open_doors(1.0-smoothstep(2,6,left))
		Phase.BOARD:
			message = ("已上车   回车发车   E 返回站台" if onboard else "请从 03 号车厢上车   ·   门前按 E 或直接走入")
			car.open_doors(1)
		Phase.RUN:
			speed = minf(accel_time,minf(elapsed,left))
			var distance := 0.5*speed*speed+accel_time*maxf(0,minf(elapsed,left)-accel_time)
			var arriving := elapsed>left
			car.platform.position.x = distance if arriving else -distance
			if arriving: car.board.text = leg.end
			var progress: float = leg.meters-distance if arriving else distance
			car.tunnel.position.x = fposmod(-progress,8)
			car.skyline.position.x = fposmod(-progress,55)
			above = leg.start in ["石兰黛","素塔西","素塔"] and leg.end in ["石兰黛","素塔西","素塔"]
			if leg.start=="石兰黛" and leg.end=="后木塔岚": above = progress<200
			if leg.end=="石兰黛" and leg.start=="后木塔岚": above = progress>leg.meters-200
			message = "下一站  %s　 %02d km/h　 约 %d 秒"%[leg.end,roundi(speed*3.6),ceili(left)]
		Phase.STOP:
			car.open_doors(smoothstep(0,0.4,elapsed))
			car.display.text = station+"   到站"
			message = station+"  到站    E 下车"
			if index+1 == legs.size(): message = station+"  已到达目的站，请走出车门或按 E 下车"
			elif legs[index+1].line != leg.line: message += "  ·  请下车换乘"
	car.tunnel.visible = not above
	car.skyline.visible = above
	car.motor.volume_db = lerpf(-48,-10,sqrt(speed/23.0))
	car.motor.pitch_scale = 0.55+speed/27.0
	var help := "WASD 走动    空格 ×%d    回车跳过"%int(rate)
	if phase in [Phase.WAIT,Phase.BOARD] and not onboard:
		var p := car.camera.position
		if absf(p.x)<1.55 and p.z<= -4.4:
			help = "W 向前走到车门    ·    E 乘直梯返回站厅"
		elif absf(p.x)>5.8: help = "沿站台回到中央车厢    距中心 %d 米"%roundi(absf(p.x))
	if phase == Phase.STOP:
		help = "WASD 走动" if needs_transfer() or index+1==legs.size() else "再停 %d 秒   回车继续"%ceili(left)
	if work() and work().prompt()!="": help = work().prompt()
	status.text = "%d 号线    往 %s    /    %s\n%s    ·    目的站 %s"%[leg.line+1,leg.toward,message,help,legs[-1].end]

	_touch_help()

func _touch_help() -> void:
	if preload("res://脚本/设置.gd").mobile():
		status.text = status.text.replace("WASD","摇杆").replace("W ","向前推 ").replace("E ","互动 ").replace("空格","变速").replace("回车","跳过").replace("Q 换乘","换乘").replace("Q 切换出口","出口／换乘 切换出口")

func refresh() -> void:
	var p := car.camera.position
	var words := ""
	var floor_text := "2F 站厅" if car.elevated else "B1 站厅"
	match phase:
		Phase.HALL:
			match zone:
				Zone.PUBLIC:
					words = "沿盲道到安检门选票    ·    Q 切换出口   E 从 %s 口出站"%("B" if exit_b else "A")
					if p.z >= 14: words = "W 前往安检门选票    ·    Q 切换出口   E 从 %s 口出站"%("B" if exit_b else "A")
					elif absf(p.x)<1.55 and p.z<=11.6: words = "E 选票并过安检"
				Zone.CHECKED:
					words = "靠近中央通道"
					if absf(p.x)<1.55: words = "E 通过安检口返回出口" if cos(view.x)<0 else "E 刷票进闸"
				Zone.PAID:
					words = "沿盲道前往直梯或返回闸机"
					if absf(p.x)<1.55:
						if p.z>=1.4 and cos(view.x)<0: words = "E 刷票出闸"
						elif p.z<= -4.4: words = "E 乘直梯前往 "+car.floor_name()
		Phase.SCAN: words = "返回出口" if returning else "安检中    请稍候"
		Phase.PASS: words = "出闸" if returning else "验票通过"
		Phase.LIFT:
			floor_text = "直梯"
			words = ("↑  " if target_height>origin_height else "↓  ")+car.level.text
		Phase.PLATFORM:
			floor_text = car.floor_name()
			words = "请前往站台中央直梯出站"
			if needs_transfer(): words += "或换乘"
			if can_resume(): words += "    ·    也可回到 03 车厢继续乘车"
			if absf(p.x)<1.55 and p.z<= -4.4:
				words = "E 乘直梯回站厅"
				if needs_transfer(): words += "    Q 换乘 %d 号线"%[legs[index+1].line+1]
	if work() and work().prompt()!="": words = work().prompt()
	status.text = station+"    /    "+floor_text+"\nWASD 走动    "+words
	_touch_help()

func leave() -> void:
	if phase != Phase.HALL or zone != Zone.PUBLIC: return
	var player := world.player
	car.queue_free()
	car = null
	player.cam.current = true
	var gate: Gate = second[station] if exit_b else gates[station]
	player.global_position = gate.to_global(Vector3(0,0.25,4))
	player.look_to(gate.global_rotation.y+PI,0)
	world.city.follow(player.global_position)
	world.notice.emit("地铁出站   "+station)
	legs.clear()
	phase = Phase.STREET
	world.day_night.on_metro = false
	player.locked = false
	Input.mouse_mode = saved_mouse
	hide()
