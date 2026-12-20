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
		ui.get_node("幕布").hide()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/life.png")
	panel.act(2)
	panel.act(0)
	check(life.data.cash == 48 and life.data.food == 2 and life.data.needs[1] == 100,"购买和吃饭")
	life.data.needs[3] = 5.0
	check(not life.can_run(),"虚弱")
	day.hour = 22
	panel.act(6)
	check(life.can_run() and is_equal_approx(day.hour,6.0),"跨夜休息")
	panel.act(4)
	panel.act(5)
	panel.act(7)
	panel.act(8)
	check(life.data.job == "十字路口" and ui.atlas.target.is_finite(),"接单与导航")
	panel.act(11)
	check(not paused and not panel.opened,"关闭面板")
	check(Saves.save_game(current_scene,ui.dream,ui.travel),"保存")
	var snap := life.data.duplicate(true)
	day.advance_time(3.1)
	check(life.data.bonus == 0 and life.data.job != "","超时仍可交付")
	ui._load_game()
	check(life.data == snap,"恢复订单、背包和需求")
	var dest: Vector2 = ui.atlas.places["十字路口"]
	p.position = Vector3(dest.x,0,dest.y)
	panel.show_menu(true)
	panel.act(8)
	check(life.data.orders == 1 and life.data.cash > 48 and life.data.job == "","送达")
	panel.act(10)
	var old := life.data.duplicate(true)
	day.advance_time(12)
	check(old == life.data,"自由探索")
	panel.act(10)
	life.data.cash = 2
	day.advance_time(30)
	check(life.data.cash == 0 and life.can_run(),"无负债急救")
	life.restore({})
	check(life.data == Life.INITIAL,"旧存档")
	life.data.needs[0] = NAN
	check(not Life.valid(life.data),"拒绝异常数值")
	life.restore({})
	ui.travel.arrange(true)
	p.global_position = ui.travel.city.get_node("进城的地方").global_position
	panel.show_menu(true)
	print("进城点 ",p.position," 最近补给点 ",panel.nearest," ",panel.near_distance)
	check(panel.stop == "新华广场","进城补给")
	for place in Life.STOPS:
		check(ui.atlas.places.has(place),"地图缺少"+place)
	panel.act(8)
	check(life.data.job in Life.STOPS and life.data.job != "新华广场","城市配送")
	ui.travel.arrange(false)
	print("生存测试失败数 ",failures)
	quit(int(failures>0))
