extends SceneTree
var failed := false
func _initialize():
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool, label: String):
	print(label," ",ok)
	if not ok:
		failed = true
		push_error(label)

func key(code: Key):
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event)

func click(at: Vector2, button := MOUSE_BUTTON_LEFT):
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.position = at
		event.pressed = down
		root.push_input(event,true)

func capture(label: String):
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/"+label+".png")

func run():
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var hud := current_scene.get_node("界面")
	var m = hud.atlas
	m.update_map(1,true)
	check(m.visible and m.size == Vector2(248,248),"小地图")
	await capture("mini")
	key(KEY_N)
	await process_frame
	check(paused and m.expanded and m.size == root.get_visible_rect().size,"打开地图")
	await capture("local")
	click(m.size/2+Vector2(200,80))
	check(m.destination == "自定义标记","自由选点")
	click(m.size/2,MOUSE_BUTTON_RIGHT)
	check(not m.target.is_finite(),"取消目标")
	for q in [["附属医院","医院"],["星华派出所","派出所"],["星华消防救援站","消防站"],["鸿雁医院","医院"]]:
		var mark: Array = m._marks.filter(func(k): return k[0]==q[0]).front()
		m.origin = mark[1]
		m.zoom = 1.3
		m.queue_redraw()
		await process_frame
		await process_frame
		check(m._shown.any(func(k): return k[0].distance_to(m.size/2)<1 and k[2]==q[1] and k[3]==q[0]),"地图标出"+q[0])
		click(m.size/2)
		check(m.destination==q[0] and m.target.distance_to(mark[1])<0.1,"点标记导航到"+q[0])
	m.zoom = 0.1
	for title in ["星华广场","星河中学","市政府","河畔营地"]:
		m.origin = m.stops.get(title,m.places[title])
		m.queue_redraw()
		await process_frame
		await process_frame
		check(m._labels.has(title),"拉远了还写着"+title)
		check(m._shown.any(func(k): return k[2]=="医院" and k[3]==""),"拉远了还有普通医院")
		var boxes: Array = m._labels.values()
		check(range(boxes.size()).all(func(i): return range(i).all(func(j): return not boxes[i].intersects(boxes[j]))),"图标和地名互不压")
	click(m.size/2,MOUSE_BUTTON_RIGHT)
	click(m._buttons.get_child(4).get_global_rect().get_center())
	print(m.path.size()," ",m.remaining)
	check(m.path.size()>100 and m.remaining>53000,"跨区路线")
	await capture("route")
	key(KEY_ESCAPE)
	check(not paused and not m.expanded,"退出地图")
	await capture("nav")
	hud.player.set_flying(true)
	m.update_map(1,true)
	check(m.path.is_empty() and m.remaining > 53000 and m.remaining < 55000,"飞行直线")
	hud.player.set_flying(false)
	m.update_map(1,true)
	check(m.path.size()>100,"着陆恢复道路")
	key(KEY_N)
	key(KEY_N)
	check(not paused and not m.expanded and m.target.is_finite(),"再次开关地图")
	var t: Travel = hud.travel
	# 先让村庄反射探针完成首轮渲染，再移出场景树。
	await create_timer(0.5).timeout
	var before := t.where()
	t.arrange(true)
	m.update_map(1,true)
	check(t.where().distance_to(before)<0.01 and m.path.size()>100,"切换坐标")
	t.player.global_position = Vector3.ZERO
	m.update_map(1,true)
	check(m.target.is_finite(),"到路口还未到广场")
	t.player.global_position = t.city.get_node("进城的地方").global_position
	await physics_frame
	await physics_frame
	m.update_map(1,true)
	check(not m.target.is_finite(),"到达")
	m._action("东院大门")
	check(m.path.size()>100,"回村路线")
	t.arrange(false)
	t.player.global_position = before
	m.update_map(1,false)
	check(not m.visible,"隐藏")
	for sound in current_scene.find_children("*","AudioStreamPlayer",true,false):
		sound.stop()
	await process_frame
	unload_current_scene()
	await create_timer(0.6).timeout
	quit(int(failed))
