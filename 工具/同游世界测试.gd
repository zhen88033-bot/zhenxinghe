extends SceneTree
## DREAM_TEST=1 各用独立 HOME，先 host 再 join
var role := OS.get_cmdline_user_args()[0]
func _initialize():
	if not OS.has_environment("DREAM_TEST"):
		quit(2)
		return
	run.call_deferred()

func key(code: Key):
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)

func _process(_dt):
	if Time.get_ticks_msec() > 480000:
		print("FAIL timed out ",role)
		quit(1)
	return false

func run():
	change_scene_to_file("res://场景/封面.tscn")
	await scene_changed
	for b in current_scene._items:
		if b.text=="多人同游": b.pressed.emit()
	var panel = current_scene.get_node("同游入口")
	panel.port.text="99999"
	panel.host.pressed.emit()
	assert(not current_scene._loading)
	print("PASS bad port ",panel.message.text)
	panel.port.text="38437"
	if role=="host": panel.host.pressed.emit()
	else: panel.join.pressed.emit()
	await scene_changed
	print(role," entered ",current_scene.name)
	await process_frame
	var world = current_scene
	var ui = world.get_node("界面")
	var mode = world.get_node("同游")
	while not mode.started: await process_frame
	var player = mode.player
	print(role," ready ",mode.room.me," doors=",mode.leaves.size()," hour=",mode.day.hour)
	assert(not ui.autosave and not ui.Saves.save_game(world,ui.dream,ui.travel))
	assert(ui.Saves.restore(world,ui.dream,ui.travel).contains("同游"))
	key(KEY_F5)
	key(KEY_I)
	key(KEY_F)
	assert(not player.flying and not ui.daily.opened)
	print("PASS restricted save/load, inventory, flight")
	if role=="host":
		var nearest = mode.leaves[0]
		for door in mode.leaves:
			if door.global_position.distance_to(player.global_position)<nearest.global_position.distance_to(player.global_position): nearest=door
		print("nearest ",nearest.name," ",nearest.global_position," ",nearest.get_node("形状").global_position)
		var mid = nearest.get_node("形状").global_position
		player.global_position = mid + nearest.global_basis.z*1.6
		player.global_position.y = 0.15
		var dir = mid-player.eye()
		player.look_to(atan2(-dir.x,-dir.z),atan2(dir.y,Vector2(dir.x,dir.z).length()))
		await create_timer(1).timeout
		print("target ",player.target," at ",player.global_position)
	var original = mode.room.doors.duplicate()
	while is_instance_valid(mode) and mode.actors.is_empty(): await process_frame
	if not is_instance_valid(mode):
		print("FAILED no peer")
		quit(1)
		return
	assert(mode.room.count == 2)
	assert(mode.actors.size() == 1 and not mode.actors.has(mode.room.me))
	print(role," peer ",mode.actors.keys()," actor ",mode.actors.values()[0].body.name)
	if role=="join":
		player.look_to(1.2,0.1)
		player.touch_keys[KEY_D] = 1.0
		key(KEY_SPACE)
		await create_timer(.55).timeout
		player.touch_keys.clear()
	else:
		await create_timer(1).timeout
		print("pose ",mode.room.states," door target ",player.target)
		var received = mode.room.states[mode.actors.keys()[0]]
		assert(absf(received[3]-1.2)<.01 and absf(received[4]-.1)<.01)
		assert(mode.Room.position_of(received).distance_to(player.global_position)>.3)
		assert(player.target in mode.leaves)
		key(KEY_E)
	await create_timer(2).timeout
	print(role," door changed=",original != mode.room.doors," at ",player.global_position," actors=",mode.actors.size())
	assert(original != mode.room.doors and mode.actors.size() == 1)
	for i in mode.leaves.size(): assert(mode.leaves[i].is_open == bool(mode.room.doors[i]))
	if role=="host":
		await create_timer(1).timeout
		key(KEY_ESCAPE)
	await scene_changed
	assert(current_scene.name=="封面")
	print(role," returned ",current_scene.name," ",current_scene.get_node("状态").text)
	quit()
