extends SceneTree
## APPDATA 指向项目 .godot/test 后运行，避免覆盖玩家存档。
const Saves := preload("res://脚本/存档.gd")
const Life := preload("res://脚本/生存.gd")
var failures := 0

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool, words: String) -> void:
	if not ok:
		push_error(words)
		failures += 1

func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		quit(2)
		return
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	var ui := current_scene.get_node("界面")
	var panel = ui.daily
	var p: Player = ui.player
	var life := p.life
	var day: DayNight = ui.day_night
	day.running = false
	for i in 45: await physics_frame
	var key := InputEventKey.new()
	key.physical_keycode = KEY_I
	key.pressed = true
	ui._input(key)
	check(paused and panel.opened and panel.home and panel.stop == "东院大门","开局在家打开生活面板")
	print("出生点 ",p.position," 补给点 ", panel.stop, " 画布 ", panel.size)
	if OS.has_environment("LIFE_CAPTURE"):
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/life.png")
	var acts = panel.actions
	var show = panel.showtime
	panel.act(0)
	acts.quick(1)
	check(show.action == "吃饭","按 1 吃便当")
	show.finish()
	check(life.data.cash == 48 and life.data.food == 2 and life.data.needs[1] == 100,"购买和吃饭")
	acts.quick(2)
	show.finish()
	check(life.data.water == 2 and life.data.needs[2] == 100,"按 2 喝水")
	acts.quick(2)
	check(show.action == "","不渴不喝")
	life.data.needs[3] = 5.0
	check(not life.can_run(),"虚弱")
	day.hour = 22
	panel.act(3)
	check(life.can_run() and is_equal_approx(day.hour,6.0),"跨夜休息")
	life.data.needs[1] = 30.0
	check(acts.prompt(acts.stoves[0]).begins_with("做饭"),"灶台提示")
	acts.use(acts.stoves[0])
	check(show.action == "做饭","灶台做饭")
	show.finish()
	check(life.data.needs[1] > 85 and is_equal_approx(day.hour,6.5),"做饭结算")
	panel.act(2)
	panel.act(4)
	var gate: Node3D = acts.lockers["东院大门"]
	check(acts.prompt(gate) == "接外卖单  ·  送往十字路口","外卖柜提示")
	acts.use(gate)
	check(show.action == "取件","外卖柜取件")
	show.finish()
	check(life.data.job == "十字路口" and ui.atlas.target.is_finite(),"接单与导航")
	acts.use(gate)
	check(show.action == "" and life.data.job == "十字路口","别处的柜子不重复接单")
	panel.act(8)
	check(not paused and not panel.opened,"关闭面板")
	check(Saves.save_game(current_scene,ui.dream,ui.travel),"保存")
	var snap := life.data.duplicate(true)
	day.advance_time(3.1)
	check(life.data.bonus == 0 and life.data.job != "","超时仍可交付")
	ui._load_game()
	check(life.data == snap,"恢复订单、背包和需求")
	var dest: Vector2 = ui.atlas.places["十字路口"]
	p.position = Vector3(dest.x,0,dest.y)
	for i in 4: await physics_frame
	var cross: Node3D = acts.lockers["十字路口"]
	check(cross.global_position.distance_to(p.global_position) < 10,"十字路口外卖柜在路口旁")
	check(acts.prompt(cross).begins_with("送达外卖"),"送达提示")
	acts.use(cross)
	check(show.action == "交付","交付动作")
	show.finish()
	check(life.data.orders == 1 and life.data.cash > 48 and life.data.job == "","送达")
	panel.show_menu(true)
	panel.act(7)
	var old := life.data.duplicate(true)
	day.advance_time(12)
	check(old == life.data,"自由探索")
	panel.act(7)
	life.data.cash = 2
	day.advance_time(30)
	check(life.data.cash == 0 and life.can_run(),"无负债急救")
	life.restore({})
	var blank := Life.INITIAL.duplicate(true)
	blank.phone = preload("res://脚本/手机账.gd").fresh()   # 读档时手机会建一份空的短信记录
	check(life.data == blank,"旧存档")
	life.data.needs[0] = NAN
	check(not Life.valid(life.data),"拒绝异常数值")
	life.restore({})
	ui.travel.arrange(true)
	p.global_position = ui.travel.city.get_node("进城的地方").global_position
	panel.show_menu(true)
	print("进城点 ",p.position," 最近补给点 ",panel.nearest," ",panel.near_distance)
	check(panel.stop == "星华广场","进城补给")
	for place in Life.STOPS:
		check(ui.atlas.places.has(place),"地图缺少"+place)
	for i in 4: await physics_frame
	show.finish()  # 先演完上面急救后的倒地
	check(acts.prompt(acts.lockers["星华广场"]).begins_with("接外卖单"),"城里外卖柜提示")
	acts.use(acts.lockers["星华广场"])
	check(show.action == "取件","城里取件")
	show.finish()
	check(life.data.job in Life.STOPS and life.data.job != "星华广场","城市配送")
	panel.show_menu(true)
	panel.act(5)
	panel.act(5)
	check(life.data.job == "","面板放弃配送")
	ui.travel.arrange(false)
	print("生存测试失败数 ",failures)
	quit(int(failures>0))
