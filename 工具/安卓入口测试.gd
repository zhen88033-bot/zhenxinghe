extends SceneTree
## DREAM_TEST=1，XDG_DATA_HOME / APPDATA 放在 .godot/test/ 下的空目录。
const Cover := preload("res://脚本/加载幕.gd")
const Saves := preload("res://脚本/存档.gd")
var hud
var pad
var errors := 0

func _initialize():
	if OS.get_environment("DREAM_TEST")!="1" or not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/") or Saves.has_save():
		quit(2)
		return
	OS.set_environment("DREAM_TOUCH","1")
	run.call_deferred()

func check(ok: bool, label: String):
	print("PASS " if ok else "FAIL ",label)
	if not ok: errors+=1

func finger(id: int, pos: Vector2, down:=true, cancel:=false):
	var e := InputEventScreenTouch.new()
	e.index=id
	e.position=pos
	e.pressed=down
	e.canceled=cancel
	root.push_input(e,true)

func drag(id: int, pos: Vector2, by: Vector2):
	var e := InputEventScreenDrag.new()
	e.index=id
	e.position=pos+by
	e.relative=by
	root.push_input(e,true)

func tap(code: int):
	pad._process(0)
	if not pad.buttons.has(code):
		check(false,"缺少按钮 "+str(code))
		return
	var at: Vector2=pad.buttons[code][0].get_center()
	finger(3,at)
	finger(3,at,false)

func frames(n: int):
	for i in n: await process_frame

func run():
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	await frames(80)
	var free: Button=current_scene._items[1]
	check(free.text=="自由探索","封面")
	Input.emulate_mouse_from_touch=true
	for down in [true,false]:
		var event:=InputEventScreenTouch.new()
		event.position=root.get_final_transform()*free.get_global_rect().get_center()
		event.pressed=down
		Input.parse_input_event(event)
		await frames(3)
	if current_scene and current_scene.has_node("进入") and not current_scene._loading:
		check(false,"封面触屏")
		quit(1)
		return
	if not current_scene or not current_scene.has_node("界面"): await scene_changed
	while Cover.up(): await process_frame
	hud=current_scene.get_node("界面")
	pad=hud.touch
	var p: Player=hud.player
	await frames(40)
	check(not paused and pad.visible,"进入世界")
	var start:=p.global_position
	var yaw:=p._yaw
	finger(0,pad.stick-Vector2(0,115))
	var look:=Vector2(940,380)
	finger(1,look)
	drag(1,look,Vector2(70,0))
	finger(2,pad.buttons[KEY_E][0].get_center())
	await frames(8)
	check(start.distance_to(p.global_position)>.05 and p._yaw!=yaw and p._key(KEY_E)>0,"三指走、转、互动")
	finger(2,look,false,true)
	check(p._key(KEY_E)==0 and p._key(KEY_W)>0,"取消单指")
	hud.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(paused and hud.settings.panel.visible and p.touch_keys.is_empty(),"仅收到后台通知立刻暂停并松手")
	hud.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	check(paused,"恢复等待确认")
	if paused: hud.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	pad._reset()
	await frames(3)
	tap(KEY_N)
	await frames(3)
	var m=hud.atlas
	var before:Vector2=m.origin
	finger(1,look)
	drag(1,look,Vector2(100,20))
	finger(1,look,false)
	check(before!=m.origin,"地图原生触摸拖动")
	var zoom:float=m.zoom
	finger(0,look)
	finger(1,look+Vector2(150,0))
	drag(1,look+Vector2(150,0),Vector2(80,0))
	finger(0,look,false)
	finger(1,look+Vector2(230,0),false)
	check(m.zoom>zoom and not m.target.is_finite(),"双指缩放不误标点")
	finger(1,look)
	finger(1,look,false)
	check(m.target.is_finite(),"点地图导航")
	m.clear()
	hud.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await frames(2)
	var prefs=hud.settings
	check(prefs.v.scale==70 and Engine.max_fps==30,"移动默认")
	prefs.mobile_quality(0)
	check(is_equal_approx(root.scaling_3d_scale,.55) and not prefs.v.shadow,"省电")
	prefs.mobile_quality(2)
	check(Engine.max_fps==60 and prefs.v.scale==90,"清晰")
	prefs.mobile_quality(-1)
	check(prefs.v.scale==70 and Engine.max_fps==30 and prefs.v.shadow,"回退均衡")
	for view in [Vector2i(1600,900),Vector2i(2000,900),Vector2i(1600,1200)]:
		root.size=view
		await frames(3)
		var area:=Rect2(Vector2(96,42),Vector2(view)-Vector2(144,108))
		Engine.set_meta("test_safe_rect",area)
		await frames(4)
		var fits:bool=pad.size.is_equal_approx(Vector2(view))
		for button in pad.buttons.values(): fits = fits and area.encloses(button[0])
		check(fits and area.encloses(hud.atlas.get_global_rect()),"摇杆区、小地图及按钮 "+str(pad.size))
		tap(KEY_N)
		await frames(4)
		var bar=hud.atlas._buttons
		check(area.encloses(bar.get_global_rect()) and bar.scale.x*bar.size.y>=48,"地图工具栏 "+str(bar.get_global_rect()))
		hud.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		await frames(3)
		tap(KEY_Y)
		await frames(50)
		var phone=hud.phone
		check(phone.visible and area.has_point(phone._at(Vector2.ZERO)) and area.has_point(phone._at(Vector2.ONE)),"手持手机 "+str(view))
		finger(0,pad.stick-Vector2(0,115))
		finger(1,phone._at(Vector2(.5,.5)))
		check(phone._finger==1 and not pad.fingers.has(1) and p._key(KEY_W)>0,"手机独占屏内触点，摇杆可用")
		finger(1,look,false,true)
		finger(0,look,false)
		check(phone._finger==-1 and phone.screen._down.is_empty(),"取消手机触点")
		hud.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		await frames(6)
	Engine.remove_meta("test_safe_rect")
	await frames(5)
	hud.autosave=true
	var saved:=p.global_position
	hud.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(Saves.has_save() and paused,"隔离目录后台存档")
	hud.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	p.global_position+=Vector3(1,0,0)
	hud._ask_load()
	hud._ask_load()
	check(not paused and p.global_position.distance_to(saved)<.1,"确认读档恢复位置")
	hud.autosave=false
	await frames(6)
	var dozer=preload("res://脚本/推土机.gd").new()
	dozer._build()
	current_scene.add_child(dozer)
	dozer.global_position=p.global_position+Vector3(3,1,0)
	dozer.mount(p,false)
	pad._process(0)
	var lift:float=dozer.lift
	finger(1,pad.buttons[KEY_Q][0].get_center())
	await frames(8)
	check(dozer.lift>lift,"推土机按住抬铲")
	finger(1,look,false)
	dozer.release()
	dozer.queue_free()
	await frames(4)
	hud.travel.arrange(true)
	var home=hud.travel.house
	var city=hud.phone.city
	var furniture=home.furniture
	p.global_position=home.to_global(home.get_node("家").position+Vector3(4,.02,2.8))
	p.velocity=Vector3.ZERO
	city.a.lease=72.0
	await frames(5)
	var point:Vector3=furniture.purchase_point("矮凳")
	check(point.is_finite(),"公寓可摆放")
	if point.is_finite():
		city.a.items.append(["矮凳",point,0,0])
		city.sync()
		await frames(4)
		check(furniture.begin(0),"进入实体搬运")
		tap(KEY_R)
		check(furniture.yaw==1 and city.a.items[0][2]==0,"点旋转只改预览")
		tap(KEY_Q)
		check(not furniture.active() and p.spare==null,"点取消放回原处")
	print("ANDROID errors=",errors)
	quit(errors)
