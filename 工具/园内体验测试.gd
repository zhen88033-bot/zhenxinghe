extends SceneTree
## 幼儿园从家到园再回家，包含准星命中、同伴活动和画册存档。
## 用法（APPDATA 指向 .godot/test/roaming，不碰真存档）：
## $env:APPDATA="$PWD\.godot\test\roaming"; Godot --headless --fixed-fps 60 --script res://工具/园内体验测试.gd
## 截图时替换 --headless 为 --windowed --resolution 960x540。
const Story := preload("res://脚本/人生档案.gd")
const Saves := preload("res://脚本/存档.gd")
var fails := 0
var ui
var life
var p: Player
var shots := DisplayServer.get_name() != "headless"

func _initialize() -> void:
	OS.set_environment("DREAM_TEST", "1")
	run.call_deferred()

func check(value: bool, label: String) -> void:
	print(("通过  " if value else "失败  ") + label)
	if not value:
		push_error(label)
		fails += 1

func frames(n: int) -> void:
	for i in n: await physics_frame

func shot(title: String) -> void:
	if not shots: return
	await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://.godot/人生截图")
	root.get_texture().get_image().save_png("res://.godot/人生截图/%s.png" % title)

func look_at(target: Vector3) -> void:
	var to := target - p.eye()
	p.look_to(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
	await frames(5)

func run() -> void:
	if not OS.get_user_data_dir().replace("\\", "/").contains("/.godot/test/"):
		print("请把 APPDATA 指向 .godot/test/roaming 再跑，免得碰到真存档")
		quit(2)
		return
	Saves.fresh_life = true
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	ui = current_scene.get_node("界面")
	p = ui.player
	life = ui.life_story
	await frames(30)
	for i in 400:
		if life.active() and not p.locked: break
		await physics_frame
	while ui.travel._busy: await physics_frame
	var s: Dictionary = life.s
	var day: DayNight = ui.day_night
	# 4 岁上幼儿园
	while not Story.school_day(day.date) or Story.children_day(day.date): day.date += 1
	s.born = day.date - int(4.3 * 365.25)
	s.last = day.date - 1
	day.hour = 7.6
	life._restored()
	await frames(5)
	check(life.stage() == "幼儿园", "4 岁上幼儿园")
	life.kinder.home.go()
	await frames(3)
	check(life.kinder.home.companion.visible and not p.locked,"家长在身边送上学")
	var escort: int = life.household.escort
	check(escort>=0 and not life.family[escort].visible,"送园途中家里没有重复的家长")
	life.kinder.home.ride()
	await frames(160)
	var kg: Node3D = life.kinder
	check(kg.enabled, "幼儿园挂出来了")
	check(p.global_position.distance_to(ui.travel.city.get_node("星河幼儿园/园门口").global_position) < 3, "家长送到园门口")
	var garden_sign := false
	for label: Label3D in kg.get_parent().find_children("*", "Label3D", false, false):
		if label.text == "星 河 幼 儿 园": garden_sign = true
	check(garden_sign, "园门挂星河幼儿园的牌子")
	p.global_position = kg.to_global(Vector3(kg.room_x, 0.3, -2.0))
	check(kg.guardian.visible and kg.guardian.position.x<0,"送园家长在园门外等待")
	day.hour = 8.2
	await frames(10)
	check(kg.kids.size() == 9 and kg.activity == "早饭", "九个小朋友坐着吃早饭")
	check(kg.leaving and not kg.hand.collision_layer,"交接后挥手，不能重复牵手")
	check(kg.welcome.visible and kg.welcome.mask==0,"首日迎新")
	for i in [0,2,4,1,3,0]: kg.welcome.spots[i].use()
	check(kg.welcome.mask==63 and not p.locked,"自由顺序集花、挂牌")
	kg.room.eat(1)
	check(kg._ate and not kg.room.foods[1][0].visible,"自选早餐")
	day.hour = 8.55
	await frames(6)
	kg._teacher_talk()
	check(kg.yard.copied==kg.yard.exercise and not p.locked,"早操跟练")
	day.hour = 9.2
	await frames(4)
	p.global_position = kg.to_global(Vector3(16,.22,11))
	kg.kids[6][0].position = Vector3(16,.08,10.6)
	kg._acts.erase(kg.kids[6][0])
	kg._play_sand()
	for i in 120: kg._animate(.05)
	check(kg._castles[0].get_meta("层")==2,"伙伴参与建造沙堡")
	day.hour = 9.98
	await look_at(kg.to_global(Vector3(kg.room_x, 0.6, -8)))
	day.hour = 10.03
	p.global_position = kg.to_global(Vector3(kg.room_x, 0.25, -4.45))
	await frames(480)
	await look_at(kg.to_global(Vector3(kg.room_x, 1.0, -9)))
	await shot("园内")
	var r = kg.room
	var w = r.workshop
	check(kg.holding and kg.activity=="数学","进入托管数学课")
	check(r.mark.text.begins_with("林老师"),"课牌与任课老师一致")
	var teacher = kg.teacher
	r.answer((r.correct+1)%3)
	check(not r.solved,"可以答错再试")
	p.global_position = kg.to_global(Vector3(kg.room_x,.2,-10))
	await frames(12)
	var card = r.cards[r.correct][1]
	await look_at(card.global_position+Vector3.UP*.24)
	check(p.target==card,"准星能选中答题卡")
	card.use()
	check(r.solved and not p.locked,"主动回答")
	r.sit()
	await frames(12)
	check(r.seated and not p.locked,"坐下听课仍可走动")
	p.global_position = kg.to_global(Vector3(kg.room_x,.2,-7.8))
	await frames(4)
	check(not r.seated,"走开就起身")
	day.hour = 10.6
	await frames(3)
	check(kg.teacher!=teacher and kg.activity=="语文","语文换老师")
	day.hour = 11.3
	await frames(4)
	kg._play(3)
	check(r.shared,"午饭分享")
	kg._eat()
	day.hour = 12.2
	await frames(4)
	check(kg.kids.all(func(k): return k[0].visible) and r.cots.visible,"每个孩子有床位")
	kg._nap()
	await frames(12)
	check(r.rest.resting and day.hour<12.5 and not p.locked,"午睡不会瞬间跳到下午")
	var star_dir: Vector3 = r.rest.stars[0].global_position-p.cam.global_position
	p.look_to(atan2(-star_dir.x,-star_dir.z),atan2(star_dir.y,Vector2(star_dir.x,star_dir.z).length()))
	await frames(4)
	await process_frame
	check(p.target==r.rest.spots[0],"躺下后准星可以摘梦星")
	r.rest.spots[0].use()
	p.global_position.x += .55
	await frames(3)
	check(not r.rest.resting and not kg._napped,"午睡中途自由起身")
	kg._nap()
	check(r.rest.collected==1,"继续午睡保留梦星")
	for i in 350: r.rest.tick(.1)
	check(kg._napped and not r.rest.resting and day.hour>=14.49,"午睡逐步推进到下午")
	day.hour = 14.6
	await frames(3)
	p.global_position = kg.to_global(Vector3(kg.room_x-3.54,.21,-7.8))
	await frames(16)
	var cell = w.stacks[0][0]
	await look_at(cell.global_position+Vector3.UP*.025)
	check(p.target==cell,"准星能点中积木底板")
	cell.use()
	w.select(1)
	w.build(0)
	check(w.stacks[0][1].size()==2,"屋顶叠在积木上")
	w.select(5)
	w.build(0)
	check(w.stacks[0][1].size()==1,"拆积木")
	for plan in 3:
		for x in 3:
			for kind in w.PLANS[plan][x]:
				w.select(kind)
				w.build(9*plan+4+x)
		check(plan in w.won,"识别样板 "+w.TITLES[plan])
		w.next_plan()
	p.global_position = kg.to_global(Vector3(kg.room_x+3.55,.21,-7.8))
	await frames(14)
	await look_at(w.sheet.global_position+Vector3.UP*.44)
	check(p.target==w.sheet,"准星能画在纸上")
	w.sheet.use()
	check(w.previous.x>=0,"画笔落点跟随视线")
	w.stroke(Vector2i(210,125))
	w.save_art()
	check(s.get("画册",[]).size()==1,"收藏画作")
	p.global_position = kg.to_global(Vector3(kg.room_x-3.1,.22,-5.62))
	await frames(8)
	await look_at(w.supplies[0].global_position)
	check(p.target==w.tools[0],"准星能从架上拿番茄")
	for job in 4:
		w.stations[job].use()
		kg._play(2)
		w.stations[job].use()
		check(w.step==0,"跳过取工具不能完成")
		w.tools[job*2].use()
		if job==1: kg._play(2)
		else: w.stations[job].use()
		w.tools[job*2+1].use()
		if job==0: w.stations[job].use()
		kg._play(2)
		check(w.role==-1,"过家家完成交接 "+w.JOBS[job])
	p.global_position = kg.to_global(Vector3(16,.3,5))
	day.hour = 15.6
	await frames(4)
	for title in ["追逐","捉迷藏","跳绳","老鹰抓小鸡","踢球"]:
		kg.yard.start(title)
		await frames(3)
		check(kg.yard.game==title and not p.locked,title)
	var y = kg.yard
	y.start("跳绳")
	for j in 360: kg._animate(.05)
	p.global_position = kg.to_global(y.CENTER+Vector3.UP*.4)
	y.elapsed = 4
	y.rope_phase = TAU-.02
	y.tick(.02)
	check(y.jumps==1,"绳到脚下时跳起有效")
	y.start("捉迷藏")
	for j in 400: kg._animate(.05)
	y.elapsed = 16
	for i in 3:
		var at: Vector3 = y.HIDE[y.hiding[i]]
		p.global_position = kg.to_global(at-Vector3.BACK*1.1)
		y.interact(i)
		check(i not in y.found,"彩墙遮挡有效")
		p.global_position = kg.to_global(at+Vector3.BACK*.5)
		y.interact(i)
	check(y.seeking and y.found.size()==3,"找齐换人")
	for j in 400: kg._animate(.05)
	y.elapsed = 9
	kg.kids[0][0].position = Vector3(25,.08,6)
	p.global_position = kg.to_global(y.SAFE)
	y.tick(.05)
	check(y.game=="","回黄圈获胜")
	y.start("老鹰抓小鸡")
	for j in 400: kg._animate(.05)
	y.tick(.05)
	p.global_position = kg.kids[0][0].global_position
	y.guard_time = 0
	y.tick(.05)
	check(y.guard_time>1 and y.tail==4,"鸡妈妈挡住后继续游戏")
	for i in [4,3,2,1]:
		p.global_position = kg.kids[i][0].global_position
		y.guard_time = 0
		y.tick(.01)
		check(y.tail==i-1,"逐只抓队尾")
	check(y.game=="","抓完四只结束")
	p.global_position = kg.to_global(Vector3(16,.3,5))
	kg.yard.start("追逐")
	kg.yard.elapsed = 16
	kg.kids[0][0].position = Vector3(10,.08,6)
	await frames(4)
	check(kg.yard.game=="","躲开追逐能获胜")
	day.hour = 16.32
	await frames(3)
	life.run("回家")
	check(not p.locked and kg.holding and not kg.guardian.visible,"不能提前离园")
	day.hour = 16.55
	await frames(160)
	check(kg.guardian.visible and kg.inside(),"家长在园门等候")
	p.global_position = kg.to_global(Vector3(1.6,.2,-.4))
	kg.hand.use()
	await frames(5)
	check(kg.home.companion.visible and not p.locked and not kg.holding,"能和家长步行回家")
	kg.home.talk()
	kg.home.ride()
	await frames(180)
	check(life.household.escort == -1,"接回家后恢复家人作息")
	check(life.at_home() and not kg.holding,"与家长交接回家")
	kg.home.wash()
	kg.home.dress(1)
	kg.home.pack(0)
	kg.home.pack(1)
	kg.home.cartoon()
	kg.home.storytime()
	kg.home.push()
	day.hour = 20
	kg.home.eat()
	kg.home.sleep()
	await frames(3)
	check(day.hour<7 and kg.home.dreaming,"晚睡醒来捡梦")
	check(Saves.save_game(current_scene,ui.dream,ui.travel) and Saves.read_file(Saves.PATH).life.story.get("画册",[])==s.画册,"画册随人生存档")
	unload_current_scene()
	await frames(6)
	print("园内体验失败数 ",fails)
	quit(fails)
