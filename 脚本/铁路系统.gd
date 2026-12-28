extends Node3D
## 同一开放世界的铁路客运；所有行程从实体售票、检票、候车和步行登车开始。
const Journey := preload("res://脚本/人生旅行账.gd")
const Route := preload("res://脚本/铁路线路.gd")
const Train := preload("res://脚本/铁路车厢.gd")
const Station := preload("res://脚本/铁路站房.gd")
const FARES := [16,8]
var world
var atlas
var player: Player
var trains: Array = []
var stations: Array = []
var traveler_journeys: Array = []
var aboard
var seated_at: Variant = null
var ui_elapsed := 0.0
var door_notice := 0.0
var previous_local := Vector3.INF

func setup(travel, map, who: Player) -> void:
	world = travel
	atlas = map
	player = who
	name = "铁路系统"
	add_to_group("passenger_transit")
	# 先于玩家步行处理；携带的是车厢相对坐标，不切换玩家相机。
	process_physics_priority = -15
	for i in 2:
		var train := Train.new()
		add_child(train)
		train.build(self,i)
		trains.append(train)
	var routes := [trains[0].route,trains[1].route]
	for i in 2:
		var station := Station.new()
		add_child(station)
		station.build(self,i,routes)
		stations.append(station)
		atlas.places[Route.NAMES[i]+"售票处"] = map_position(i,0)
	for i in 2:
		var human: Node3D = stations[i].people.pop_front()
		traveler_journeys.append(preload("res://脚本/铁路旅客.gd").new(self,human,i))
	player.life.restored.connect(reset)

func map_position(index: int, track: int) -> Vector2:
	var station = stations[index]
	var at: Vector3 = station.transform*Vector3(station.kiosks[track].x,0,station.depth+1.6)
	return atlas._city+Vector2(at.x,at.z)

func navigate(origin: String, kind := "") -> void:
	var i := Route.NAMES.find(origin)
	if i<0: return
	var j := 1 if kind=="普速" else 0
	atlas.navigate(map_position(i,j),origin+"售票处")
	world.notice.emit("请走到实际候车厅，在实体售票机购票后检票进站。")

static func valid_ticket(raw: Variant) -> bool:
	return preload("res://脚本/铁路票账.gd").valid(raw)

static func validate_ticket(raw: Variant) -> Dictionary:
	return raw.duplicate() if valid_ticket(raw) else {}

func ticket() -> Dictionary:
	return validate_ticket(player.life.data.get("trade",{}).get("railway",{}))

func save_ticket(value: Dictionary) -> void:
	player.life.data.get_or_add("trade",{}).railway = value

func say(words: String) -> void: world.notice.emit(words)

func can_act(at: Vector3) -> bool:
	return world.in_city and not player.locked and not player.flying and not player.riding and player.global_position.distance_to(at)<3.4

func buy(index: int, track: int) -> bool:
	if not can_act(stations[index].to_global(stations[index].kiosks[track])): return false
	var old := ticket()
	if not old.is_empty() and old.state!="used":
		say("已有未完成的车票，可检票或在检票口退票。")
		return false
	var fare: int = FARES[track] if player.life.data.enabled else 0
	if player.life.data.cash<fare:
		say("余额不足，所需车费 ¥%d"%fare)
		return false
	player.life.data.cash -= fare
	save_ticket({origin=index,track=track,fare=fare,state="paid"})
	Foley.play(player,Foley.PAPER)
	say("已购 %s 车票：%s → %s。去后门检票口刷票。"%[trains[track].kind,Route.NAMES[index],Route.NAMES[1-index]])
	return true

func check_ticket(index: int) -> bool:
	if not can_act(stations[index].to_global(stations[index].gate)): return false
	var t := ticket()
	if t.is_empty() or t.state=="used" or t.origin!=index:
		say("本站没有可用车票，请先在售票机购票。")
		return false
	if t.state=="aboard": return false
	t.state = "checked"
	save_ticket(t)
	Foley.play(player,Foley.PAPER)
	say("检票通过。沿楼梯过天桥到站台，等 %s 停稳开门后步行上车。"%trains[t.track].kind)
	return true

func refund(index: int) -> bool:
	if not can_act(stations[index].to_global(stations[index].gate)): return false
	var t := ticket()
	if t.is_empty() or t.origin!=index or t.state not in ["paid","checked"]:
		say("没有本站可退的未使用车票。")
		return false
	player.life.data.cash += t.fare
	save_ticket({})
	say("已退票，退回 ¥%d。"%t.fare)
	return true

func valid_board(train) -> bool:
	var t := ticket()
	return not t.is_empty() and t.track==train.track and t.origin==train.station and t.state=="checked" and train.station>=0 and train.doors_open

func enter(train) -> void:
	var t := ticket()
	if not valid_board(train): return
	aboard = train
	t.state = "aboard"
	save_ticket(t)
	say("已登上%s，车厢内可以自由走动；下一站 %s。"%[train.kind,Route.NAMES[1-t.origin]])

func leave() -> void:
	if not aboard: return
	stand(false)
	var t := ticket()
	if not t.is_empty() and t.state=="aboard" and aboard.station==t.origin:
		t.state = "checked"
		say("仍在始发站，可重新登车或退票。")
	elif not t.is_empty():
		t.state = "used"
		say("铁路行程结束。沿站台楼梯出站，可在对面候车厅购买返程票。")
	save_ticket(t)
	aboard = null

func arrived(train) -> void:
	if aboard==train:
		var t := ticket()
		if not t.is_empty() and train.station!=t.origin and t.state=="aboard":
			t.state = "used"
			save_ticket(t)
			Journey.arrived(player.life,world.day_night.date,"铁路",Route.NAMES[train.station])
		say("%s 已到站，车门已开启，请自行走到站台。"%Route.NAMES[train.station])

func safe_saved_position() -> Variant:
	if not aboard: return null
	var idx: int = aboard.station if aboard.station>=0 else (1 if aboard.direction>0 else 0)
	var station = stations[idx]
	# 回到站厅入口内的平地，而不是停在运行中的轨道上；读档消化已乘车票。
	return station.transform*Vector3(0,.20,station.depth-2.0)

func reset() -> void:
	stand(false)
	aboard = null
	previous_local = Vector3.INF
	var t := ticket()
	if not t.is_empty() and t.state=="aboard":
		t.state = "used"
		save_ticket(t)

func sit(train, at: Vector3) -> bool:
	if aboard!=train or seated_at!=null or player.held or player.locked or player.global_position.distance_to(train.passenger_car.to_global(at))>2.2: return false
	seated_at = at
	player.held = true
	player.sunk = player._cam_y*.53-.50
	carry_seat(0.0,0.0)
	player.hint.emit("坐下 · E 或任意方向键起身")
	return true

func carry_seat(dt: float, turn: float) -> void:
	var at: Vector3 = seated_at
	at.y += .50+player._cam_y*.47
	player.carried(aboard.passenger_car.to_global(at),turn,dt)
	if not player.baby: player._avatar.hide()

func stand(place := true) -> void:
	if seated_at==null: return
	if place and aboard:
		var at: Vector3 = seated_at
		player.global_position = aboard.passenger_car.to_global(Vector3(at.x,.57,0))
		player.cam.position = Vector3(0,player._cam_y,0)
	seated_at = null
	player.held = false
	player.sunk = 0.0
	player.hint.emit("")

func _unhandled_key_input(event: InputEvent) -> void:
	if seated_at==null or get_tree().paused or not event is InputEventKey or not event.pressed or event.echo: return
	var key: Key = player.secondary_keys.get(event.physical_keycode,event.physical_keycode)
	if key in [KEY_E,KEY_W,KEY_A,KEY_S,KEY_D,KEY_SPACE,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]:
		stand()
		get_viewport().set_input_as_handled()

func npc_door_busy(train) -> bool:
	for traveler in traveler_journeys:
		if traveler.busy(train): return true
	return false

func _physics_process(dt: float) -> void:
	if not world or not world.in_city or world.dream.state!=Dream.AWAKE:
		if aboard: leave()
		return
	# 车体局部坐标每帧由真实玩家位置重新取得，兼容市区浮动原点。
	if aboard and (player.locked or player.riding or player.flying or (seated_at==null and not aboard.inside(player.global_position))):
		leave()
	if seated_at!=null:
		for key in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_SPACE,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]:
			if player.touch_keys.get(key,0.0)>0.0:
				stand()
				break
	var rel := Vector3.ZERO
	var before := 0.0
	if aboard:
		rel = aboard.passenger_car.to_local(player.global_position)
		before = aboard.passenger_car.global_rotation.y
	for traveler in traveler_journeys: traveler.tick(dt)
	for train in trains:
		# 票据只允许开启站台一侧的真实通行门；已登车者在到站时可自由下车。
		var allowed: bool = valid_board(train) or aboard==train
		if train.doors_open and not allowed and train.near_door(player.global_position):
			if door_notice<=0.0:
				door_notice = 2.5
				say("请持本站该车次的已检票车票登车。")
		for c in train.door_shapes:
			var disabled: bool = train.doors_open and (allowed or (train.near_door(player.global_position) and train.inside(player.global_position)))
			if c.disabled!=disabled: c.set_deferred("disabled",disabled)
		if not aboard and allowed and not player.held and train.inside(player.global_position):
			enter(train)
			rel = train.passenger_car.to_local(player.global_position)
			before = train.passenger_car.global_rotation.y
		train.tick(dt)
	if aboard:
		var turn: float = angle_difference(before,aboard.passenger_car.global_rotation.y)
		if seated_at!=null: carry_seat(dt,turn)
		else:
			player.global_position = aboard.passenger_car.to_global(rel)
			if absf(turn)>.00001:
				player._yaw += turn
				player.body_yaw += turn
				player._look()
	door_notice -= dt
	ui_elapsed += dt
	if ui_elapsed>=.3:
		for station in stations: station.tick(ui_elapsed)
		for train in trains: train.screen.text = train.caption()
		ui_elapsed = 0.0