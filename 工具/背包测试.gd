extends SceneTree

const Life := preload("res://脚本/生存.gd")
const Saves := preload("res://脚本/存档.gd")
var ui
var failures := 0
var checks := 0

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func shot(title: String) -> void:
	if DisplayServer.get_name() == "headless": return
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/"+title+".png")

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	ui._input(event)

func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		quit(2)
		return
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	ui = current_scene.get_node("界面")
	ui.day_night.running = false
	for i in 48: await physics_frame
	ui._help(60)
	await shot("after")
	var p: Player = ui.player
	var bag = ui.bag
	var life := p.life
	ui.day_night.hour = 11
	p.look_to(p.cam.rotation.y,-.16)
	life.data.medicine = 1
	for title in ["苹果","香蕉","橙子","葡萄","番茄","鸡蛋","土豆","牛腱子","黄瓜","鲤鱼"]:
		life.data.pantry[title] = {"liang":3+life.data.pantry.size(),"fresh":.98-life.data.pantry.size()*.025}
	key(KEY_F2)
	check(bag.visible and not paused,"背包不暂停世界")
	await shot("bag")
	check(bag.pages()==2,"自动分页")
	bag.tap(bag.position+bag.NEXT.get_center())
	check(bag.page==1 and bag.selected==bag.rows[9],"翻页自动选中")
	bag.tap(bag.position+bag.category(2).get_center())
	check(bag.rows.size()==4 and bag.keys[bag.selected]=="苹果","筛选水果")
	await shot("fruit")
	bag.tap(bag.position+bag.category(0).get_center())
	bag.tap(bag.position+bag.cell(1).get_center())
	check(bag.selected == 1,"选中水")
	bag.tap(bag.position+bag.DROP.get_center())
	check(life.data.water == 2 and bag.ground.size()==1,"放下一瓶水")
	if bag.ground.is_empty():
		print("放置失败 ",bag.put_down(),p.global_position)
		quit(1)
		return
	var saved := life.data.duplicate(true)
	check(Life.valid(saved),"落地存档")
	var bad := saved.duplicate(true)
	bad.drops[0].at = Vector3.INF
	check(not Life.valid(bad),"无效位置")
	check(Saves.save_game(current_scene,ui.dream,ui.travel),"写入隔离存档")
	var disk := Saves.read_file(Saves.PATH)
	check(disk.get("life",{}).get("drops",[]) == saved.drops,"读回落地物品")
	life.restore(disk)
	check(bag.ground.size()==1 and bag.ground[0].position==saved.drops[0].at,"读档重建")
	var body = bag.ground[0]
	var delta: Vector3 = body.global_position+Vector3.UP*.14-p.cam.global_position
	p.look_to(p.cam.rotation.y,asin(delta.normalized().y))
	for i in 5: await physics_frame
	p._find_target()
	check(p.target==body,"准星能选中物品")
	await shot("pickup")
	life.data.water = 9
	body.use()
	check(bag.ground.size()==1 and life.data.water==9,"满格保留")
	life.data.water = 2
	body.use()
	body.use()
	check(bag.ground.is_empty() and life.data.water==3 and life.data.drops.is_empty(),"只拾取一次")
	await groceries(bag,life)
	bag.selected = 2
	bag.consume()
	check(life.data.medicine==1,"健康不消耗")
	life.data.needs[0] = 52.0
	bag.consume()
	check(life.data.medicine==0 and life.data.needs[0]==82,"服药")
	for i in 2:
		bag.selected = i
		var field: String = Life.SUPPLIES[i]
		var count: int = life.data[field]
		bag.consume()
		ui.daily.showtime.finish()
		check(life.data[field]==count-1,"食用"+field)
	saved.erase("drops")
	check(Life.valid(saved),"旧档有效")
	life.restore({"life":saved})
	check(life.data.drops.is_empty() and bag.ground.is_empty(),"旧档无落地物")
	key(KEY_F2)
	var start := p.global_position
	var walk := InputEventKey.new()
	walk.physical_keycode = KEY_W
	walk.pressed = true
	Input.parse_input_event(walk)
	for i in 10: await physics_frame
	walk.pressed = false
	Input.parse_input_event(walk)
	check(bag.visible and p.global_position.distance_to(start) > .1,"背包打开时可步行")
	key(KEY_ESCAPE)
	check(not paused and not bag.visible,"退出背包")
	print("背包检查 ",checks," 失败 ",failures)
	quit(int(failures>0))

func groceries(bag,life: Life) -> void:
	var d := life.data
	var original: Dictionary = d.pantry.duplicate(true)
	check(bag.keys.size()==39,"三种补给、三十种食材和六种茶点")
	d.treats={"焦糖布丁":2,"抹茶鲜奶":1}
	d.in_hand="抹茶鲜奶"
	bag.selected=bag.keys.find("焦糖布丁")
	bag.put_down()
	check(d.treats["焦糖布丁"]==1 and d.drops.size()==1,"放下一份布丁")
	check(Saves.save_game(current_scene,ui.dream,ui.travel),"保存茶点")
	var tea_save := Saves.read_file(Saves.PATH)
	check(tea_save.life.treats==d.treats and tea_save.life.in_hand=="抹茶鲜奶" and tea_save.life.drops==d.drops,"读回手持、背包和放下的茶点")
	var invalid := d.duplicate(true)
	invalid.in_hand="珍珠奶茶"
	check(not Life.valid(invalid),"拒绝凭空手持")
	invalid.in_hand=""
	invalid.treats["焦糖布丁"]=10
	check(not Life.valid(invalid),"拒绝超量茶点")
	if bag.ground: bag.ground[0].use()
	d.treats.clear()
	d.in_hand=""
	for title in bag.keys.slice(3):
		if title in Life.Tea.MENU: continue
		d.pantry[title] = {"liang":8,"fresh":.8}
		bag.selected = bag.keys.find(title)
		bag.put_down()
		check(bag.ground.size()==1 and d.pantry[title].liang==3,"分份放下"+title)
		if bag.ground.is_empty(): return
		var body = bag.ground[0]
		check(body.get_child_count()>=3 and Life.valid(d),"模型和存档 "+title)
		if title=="苹果":
			await physics_frame
			await shot("apple")
			d.pantry[title].liang = 998
			body.use()
			check(bag.ground.size()==1 and d.pantry[title].liang==998,"食材满格不丢失")
			d.pantry[title] = {"liang":3,"fresh":.4}
			var disk: Array = bytes_to_var(var_to_bytes(d.drops))
			check(disk[0].liang==5 and is_equal_approx(disk[0].fresh,.8),"重量和鲜度序列化")
			disk[0].fresh = NAN
			var malformed := d.duplicate(true)
			malformed.drops = disk
			check(not Life.valid(malformed),"拒绝异常鲜度")
		body.use()
		check(bag.ground.is_empty() and d.pantry[title].liang==8,"收回"+title)
		if title=="苹果": check(is_equal_approx(d.pantry[title].fresh,.65),"加权合并")
	d.pantry = original
	bag.selected = bag.keys.find("苹果")
	d.needs[1] = 50.0
	bag.consume()
	check(not d.pantry.has("苹果") and d.needs[1]==59.0,"不足五两按实吃完")
	bag.selected = bag.keys.find("番茄")
	var weight: int = d.pantry["番茄"].liang
	bag.consume()
	check(d.pantry["番茄"].liang==weight,"不能隔空做菜")
	check(life.dish("番茄")[0]=="番茄炒鸡蛋","指定组合菜")
	var home = ui.daily.actions.home_daily
	var p: Player = ui.player
	var start := p.global_position
	var basket: StaticBody3D = home.homes["老家"].spots["领菜"]
	p.global_position = current_scene.get_node("东院").to_global(Vector3(6.18,.22,-12.6))
	p.velocity = Vector3.ZERO
	for i in 12: await physics_frame
	var delta := basket.global_position+Vector3.UP*.05-p.eye()
	p.look_to(atan2(-delta.x,-delta.z),atan2(delta.y,Vector2(delta.x,delta.z).length()))
	for i in 3: await physics_frame
	p._find_target()
	check(home.basket_target()=="老家","准星对准厨房菜篮")
	key(KEY_F2)
	bag.tap(bag.position+bag.category(3).get_center())
	bag.tap(bag.position+bag.USE.get_center())
	check(home.held_type=="领菜" and d.pantry["番茄"].liang==weight-5 and d.home_daily["老家"].dish=="番茄炒鸡蛋","背包选择菜篮食材")
	home.drop()
	bag.close()
	p.global_position = start
	for i in 6: await physics_frame
