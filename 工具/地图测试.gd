extends SceneTree
const Icons := preload("res://脚本/地图图标.gd")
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

## 每处场所都有图标，每一类图标都不一样
func icons(m, city):
	var seen := {}
	for kind: String in Icons.LIST:
		var image := Image.new()
		if image.load_svg_from_string(Icons.svg(kind),2.0)!=OK:
			check(false,"图标加载失败 "+kind)
			continue
		var ink := {}
		for x in range(8,40,2): for y in range(8,40,2): ink[image.get_pixel(x,y).to_html()] = true
		if ink.size()<2: check(false,"图标是空的 "+kind)
		seen[hash(image.get_data())] = kind
	check(seen.size()==Icons.LIST.size(),"图标各不相同，共%d类"%seen.size())
	var plain: Array = m.places.keys().filter(func(k): return not m.stops.has(k) and Icons.kind(k)=="地点")
	check(plain.is_empty(),"每个地名都认得出是哪一类 "+str(plain))
	var got := {}
	for list in m.sites().values(): for q in list: got[q[1].round()] = q[2]
	var lost := []
	for p: Dictionary in city.places:
		if p.has("quiet") or p.k=="医院": continue
		var at := [Vector2(p.x,p.z)]
		if p.has("gx"): at.append(Vector2(p.gx,p.gz))
		if at.any(func(v): return got.has((m._city+v).round()) and got[(m._city+v).round()]!="地点"): continue
		if not (m.places.has(p.n) and m.places[p.n].distance_to(m._city+at[-1])<700): lost.append(p.k+p.n)
	check(lost.is_empty(),"市区地块全标上了 "+str(lost.slice(0,9)))
	check(Icons.SHOPS.size()==preload("res://脚本/沿街陈设.gd").KINDS and Icons.SHOPS.all(func(k): return Icons.LIST.has(k)),"沿街小店每种都有图标")

func press_tool(m, title: String):
	for button in m._buttons.get_children():
		if button.text.strip_edges() == title:
			click(button.get_global_rect().get_center())
			return
	check(false,"缺少地图按钮 "+title)

func run():
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var hud := current_scene.get_node("界面")
	var m = hud.atlas
	m.update_map(1,true)
	check(m.visible and m.size == Vector2(248,248),"小地图")
	await capture("mini")
	hud.set_process(false)
	var mine: Vector2 = m._city + Vector2(1750,-17500)
	for site in preload("res://脚本/远郊行业表.gd").SITES:
		if site[0] not in ["B4","B5","B6","B7"]: continue
		var goal: Vector2 = m._city + site[4]
		m.navigate(goal,site[1])
		check(m.target == goal and m.path.size()>100 and m.path[-1].distance_to(goal)<500,"村里直导航到"+site[1])
	m.navigate(mine+Vector2(1000,0),"离路超过五百米的标点")
	check(m.path.size()>100 and m.path[-1].distance_to(m.target)>500,"长途保留公路和末段接驳")
	m.navigate(m._city+Vector2(-3220,6300),"孤立路段")
	check(m.path.size()>100 and m.path[-1].distance_to(m.target)<1000,"孤立路段改接主路网")
	m.navigate(m._city+Vector2(-10000,-17500),"北山以外")
	check(not m._warning.is_empty(),"北山以外仍受原边界限制")
	m.navigate(m._city+Vector2(1750,-22000),"北山以北")
	check(not m._warning.is_empty(),"超出北山范围仍拒绝")
	m.clear()
	var saved_origin: Vector2 = m.origin
	var saved_zoom: float = m.zoom
	m.origin = m.stops["望山路"]
	m.zoom = 0.47
	m.queue_redraw()
	await process_frame
	await process_frame
	check(m._labels.has("望山路") and not m._labels.has("望山路夜市"),"小地图优先显示站名")
	m.origin = saved_origin
	m.zoom = saved_zoom
	hud.set_process(true)
	var previous_3d := root.disable_3d
	key(KEY_N)
	await process_frame
	check(paused and m.expanded and m.size == root.get_visible_rect().size,"打开地图")
	check(root.disable_3d,"大地图遮住世界时暂停渲染")
	await capture("local")
	check(m._buttons.get_child_count()==5 and not m._finder.visible,"默认只显示五个地图工具")
	press_tool(m,"找店铺")
	check(m._finder.visible,"展开店铺分类")
	await process_frame
	var shop_pos: Vector2 = m._finder.get_global_rect().get_center()
	press_tool(m,"找店铺")
	check(not m._finder.visible,"收起店铺分类")
	click(shop_pos)
	check(m.target.is_finite(),"收起后可在原位置标点")
	press_tool(m,"取消导航")
	check(not m.target.is_finite(),"工具栏取消导航")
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
	icons(m,hud.travel.city)
	m.origin = m.stops["望山路"]
	for scale in [0.47,0.7,1.3,2.2,4.0,12.0]:
		m.zoom = scale
		m.queue_redraw()
		await process_frame
		await process_frame
		if not m._labels.has("望山路"):
			for title in m._labels:
				if m._labels[title].grow(80).has_point(m.size/2): print(title," ",m._labels[title]," ",m.size/2)
		check(m._labels.has("望山路"),"望山路站名可见 %s"%scale)
		if scale>=2.2:
			check(m._labels.has("望山路夜市") and not m._labels["望山路"].intersects(m._labels["望山路夜市"]),"站名和夜市分开 %s"%scale)
	click(m.size/2)
	check(m.destination=="望山路" and m.target==m.origin,"站点可单独选择")
	for q in [["大昙寺",0.8],["望山路夜市",4.0],["农场苗圃",3.0],["农场大田",4.0],["东院菜园",8.0],["东篱石子料场",8.0],["枕钢热电厂",8.0],["枕钢热电厂煤场",8.0],["城南供电所",4.0],["城南自来水厂",4.0],["枕川公用事业园",4.0],["城南换热站",6.0],["公用园家属院",6.0],["城南光伏场",6.0],["城南风机",6.0],["便民药房",3.0],["银行",3.0],["星华广场外卖柜",2.0]]:
		m.origin = m.places[q[0]]
		m.zoom = q[1]
		m.queue_redraw()
		await process_frame
		await process_frame
		click(m.size/2)
		check(m.destination==q[0],"点图标导航到"+q[0])
	# 重名的地方各点各的
	var twins := {}
	for list in m.sites().values(): for q in list: twins.get_or_add(q[0],[]).append(q[1])
	var pair: Array = twins["北苑小学"]
	check(pair.size()>1,"城里有重名的小学")
	for at: Vector2 in pair:
		m.origin = at
		m.zoom = 0.36
		m.queue_redraw()
		await process_frame
		await process_frame
		click(m.size/2)
		check(m.destination=="北苑小学" and m.target.distance_to(at)<0.1,"重名的也点得准")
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
	m.navigate(m.places["星华广场"],"星华广场")
	press_tool(m,"查看全程")
	print(m.path.size()," ",m.remaining)
	check(m.path.size()>100 and m.remaining>53000,"跨区路线")
	await capture("route")
	key(KEY_ESCAPE)
	check(not paused and not m.expanded,"退出地图")
	check(root.disable_3d == previous_3d,"退出地图恢复原渲染状态")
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
	var old_goal: Vector2 = m.target
	var old_name: String = m.destination
	m.navigate(mine,"深沟金铜矿展巷")
	check(m.target == mine and m.path.size()>100,"切换原点仍能导航到北山")
	m.navigate(old_goal,old_name)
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
