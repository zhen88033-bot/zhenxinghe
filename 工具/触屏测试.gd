extends SceneTree

func _initialize():
	OS.set_environment("DREAM_TOUCH","1")
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func touch(id: int, pos: Vector2, down := true):
	var e := InputEventScreenTouch.new()
	e.index = id
	e.position = pos
	e.pressed = down
	root.push_input(e,true)

func run():
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var hud := current_scene.get_node("界面")
	var pad = hud.get_node("触控")
	for i in 40: await physics_frame
	touch(0,pad.buttons[KEY_P][0].get_center())
	assert(paused and hud.phone.visible)
	hud.phone.close()
	pad._process(0)
	touch(0,pad.buttons[KEY_I][0].get_center())
	assert(paused and hud.daily.opened)
	hud._pause(false)
	pad._process(0)
	var p = hud.player
	var yaw: float = p._yaw
	touch(0,pad.stick-Vector2(0,115))
	var pos := Vector2(960,420)
	touch(1,pos)
	var drag := InputEventScreenDrag.new()
	drag.index = 1
	drag.relative = Vector2(100,0)
	drag.position = pos+drag.relative
	root.push_input(drag,true)
	assert(p._key(KEY_W)>0.95 and p._key(KEY_SHIFT)>0 and yaw != p._yaw)
	touch(1,pos,false)
	touch(1,pad.buttons[KEY_F][0].get_center())
	assert(p.flying)
	touch(1,pos,false)
	touch(1,pad.buttons[KEY_SPACE][0].get_center())
	assert(p._key(KEY_SPACE)>0)
	touch(2,pad.buttons[KEY_ESCAPE][0].get_center())
	assert(paused and hud.settings.panel.visible and p.touch_keys.is_empty())
	hud.settings.close_menu()
	await process_frame
	touch(0,pad.buttons[KEY_N][0].get_center())
	assert(hud.atlas.expanded and paused)
	hud.toggle_map()
	assert(not paused)
	var before: float = hud.atlas.zoom
	hud.atlas._action("＋")
	assert(hud.atlas.zoom > before)
	hud.travel.arrange(true)
	var metro = hud.metro
	metro.enter("呼和浩特站")
	await process_frame
	pad._process(0)
	assert(pad.visible and pad.buttons.has(KEY_ENTER))
	metro.walk(Vector3.FORWARD*20)
	touch(1,pad.buttons[KEY_E][0].get_center())
	assert(metro.menu.visible and not pad.visible)
	metro.cancel_menu()
	pad._process(0)
	assert(pad.visible)
	print("TOUCH PASS")
	quit()

