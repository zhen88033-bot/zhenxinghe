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
	key(KEY_F2)
	check(bag.visible and not paused,"背包不暂停世界")
	await shot("bag")
	bag.tap(bag.position+Vector2(120,202))
	check(bag.selected == 1,"选中水")
	bag.tap(bag.position+Vector2(300,390))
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
