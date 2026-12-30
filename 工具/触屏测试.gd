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

func key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	return e

func check(ok: bool, what: String) -> bool:
	if not ok:
		printerr("触屏测试失败：",what)
		quit(1)
	return ok

func run():
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var hud := current_scene.get_node("界面")
	var pad = hud.get_node("触控")
	for i in 40: await physics_frame
	touch(0,pad.buttons[KEY_Y][0].get_center())
	if not check(not paused and hud.phone.visible,"点「手机」掏出来，世界不停（%s %s %s）"%[paused,hud.phone.visible,hud.get_node("地名").text]): return
	hud.phone.close()
	hud.emergency.talk.dial("110")
	for i in 400:
		if hud.emergency.talk.asking(): break
		await process_frame
	pad._process(0)
	if not check(pad.buttons.has(KEY_1) and pad.buttons.has(KEY_3) and pad.buttons[KEY_3][1]=="3","打着电话有 1、2、3 可点"): return
	touch(0,pad.buttons[KEY_3][0].get_center())
	if not check(hud.emergency.talk.step=="交代","点 3 回答打错了"): return
	touch(0,pad.buttons[KEY_Y][0].get_center())
	if not check(hud.emergency.talk.num=="" and not paused,"点手机挂断"): return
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
	# 落地后打开生活面板，吃一份便当，中途跳过动画
	touch(0,Vector2.ZERO,false)
	touch(1,pos,false)
	touch(2,pos,false)
	if p.flying: p._unhandled_input(key(KEY_F))
	for i in 600:
		if p.is_on_floor(): break
		await physics_frame
	pad._process(0)
	var food: int = p.life.data.food
	touch(1,pad.buttons[KEY_I][0].get_center())
	touch(1,pos,false)
	if not check(hud.daily.opened and paused and not pad.visible,"生活按钮打开面板"): return
	hud.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	if not check(not hud.daily.opened and not paused,"返回键关闭面板"): return
	pad._process(0)
	p.life.data.needs[1] = 50.0
	if not check(pad.buttons.has(KEY_1) and pad.buttons.has(KEY_2),"吃饭喝水按钮"): return
	touch(1,pad.buttons[KEY_1][0].get_center())
	touch(1,pos,false)
	await physics_frame
	pad._process(0)
	if not check(hud.daily.showtime.action == "吃饭" and pad.visible and pad.buttons.keys() == [pad.SKIP,KEY_E] and pad.buttons[KEY_E][1]=="停下","吃饭时可以跳过或停下"): return
	touch(0,pad.stick)
	if not check(pad.fingers.is_empty(),"动画中摇杆无效"): return
	touch(0,pos,false)
	touch(1,pad.buttons[pad.SKIP][0].get_center())
	if not check(hud.daily.showtime.action == "" and not p.locked and p.life.data.food == food-1 and p._key(KEY_SPACE) == 0,"跳过后照常结算，不会起跳"): return
	touch(1,pos,false)
	pad._process(0)
	if not check(pad.buttons.has(KEY_I) and not pad.buttons.has(pad.SKIP),"按钮恢复"): return
	for title in ["脱衣","穿衣"]:
		if not check(pad.buttons.has(KEY_3) and pad.buttons[KEY_3][1]==title,"触屏显示"+title): return
		touch(1,pad.buttons[KEY_3][0].get_center())
		touch(1,pos,false)
		pad._process(0)
		if not check(hud.daily.showtime.action==title and pad.buttons.has(KEY_E),"触屏启动"+title):return
		touch(1,pad.buttons[pad.SKIP][0].get_center())
		touch(1,pos,false)
		pad._process(0)
		if not check(p.life.data.outerwear==(title=="穿衣") and not p.locked,"完成"+title):return
	hud.travel.arrange(true)
	hud.day_night.running=false
	hud.day_night.hour=12
	var street=hud.travel.city.get_node("星华商业街")
	var shop: Node3D=street.rooms["便利店"]
	var money: int=p.life.data.cash
	var water: int=p.life.data.water
	for action in ["饮料","收银"]:
		var node: Node3D=shop.get_node(action)
		p.global_position=shop.to_global(Vector3(3.45,.08,.34) if action=="饮料" else Vector3(0,.08,-1.1))
		p.velocity=Vector3.ZERO
		for i in 4: await physics_frame
		var v: Vector3=(node.global_position-p.eye()).normalized()
		p.look_to(atan2(-v.x,-v.z),asin(v.y))
		for i in 4: await physics_frame
		pad._process(0)
		if not check(p.target==node,"瞄准"+action): return
		touch(1,pad.buttons[KEY_E][0].get_center())
		touch(1,pos,false)
	for i in 200:
		if street.shopping.queue=="付款": break
		await physics_frame
	touch(1,pad.buttons[KEY_E][0].get_center())
	touch(1,pos,false)
	if not check(p.life.data.cash==money-3 and p.life.data.water==water+1,"触屏取货扫码付款"): return
	var metro = hud.metro
	metro.enter("枕川站")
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

