extends SceneTree
## 从项目封面选择自由探索。时钟和位置为测试夹具，移动、角色和存读档走主世界。
const Saves := preload("res://脚本/存档.gd")
const Npc := preload("res://脚本/NPC人生接入.gd")
var travel: Travel
var street
var day := DayNight.day_of(2026,9,7)
var passed := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print("通过 " if ok else "失败 ",label)
	if ok: passed += 1
	else: failures += 1

func tick(hour: float, at: Vector3, enabled := true, dt := .25) -> void:
	travel.day_night.hour = hour
	travel.player.global_position = at-travel.origin()
	street.tick(dt,at,enabled)

func find_person(title: String):
	for r in street.roster:
		if r.name == title: return r
	return null

func run() -> void:
	if OS.get_environment("DREAM_TEST")!="1" or not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		quit(2)
		return
	seed(17)
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	for button in current_scene._items:
		if button.text=="自由探索":
			button.pressed.emit()
			if not current_scene._loading: button.pressed.emit()
			break
	await scene_changed
	while preload("res://脚本/加载幕.gd").up(): await process_frame
	await physics_frame
	travel = current_scene.get_node("界面").travel
	travel.arrange(true)
	street = travel.get_node("街上").neighborhood
	travel.day_night.running = false
	travel.day_night.date = day
	var life = travel.player.life
	var plaza: Vector3 = street.sites["星华广场"].origin
	var far := plaza+Vector3.UP*5000
	tick(0,far)
	var student = find_person("林晴")
	var worker = find_person("郑秋")
	var senior = find_person("韩姨")
	var ids := {}
	for r in street.roster: ids[r.npc_profile.id] = true
	print("名册 ",street.roster.size()," 远景实体 ",street.residents.size())
	check(ids.size()==street.roster.size() and ids.size()>=50 and street.residents.is_empty(),"固定身份唯一，远处无实体")
	check(student.age in range(6,12) and worker.age>=18 and senior.age>=60,"年龄源自人物档案")
	var book: Dictionary = Npc.book(life,false).duplicate(true)
	var cash: int = life.data.cash
	var bank: int = life.data.bank
	for row in [[0.0,"睡觉","睡觉","睡觉"],[7.6,"上学","上班","晨练"],[8.4,"上课","上班","自由活动"],[10.0,"上课","办公",""],[12.0,"吃午饭","吃午饭",""],[12.8,"午休","自由活动",""],[16.2,"放学","办公","遛弯"],[17.2,"","下班","遛弯"],[19.5,"","", "广场舞"]]:
		tick(row[0],far)
		var ok: bool = street.residents.is_empty()
		for i in 3:
			var r = [student,worker,senior][i]
			var expected: String = row[i+1]
			if expected!="": ok = ok and r.event.get("action",r.action)==expected
		check(ok,"整日三代日程 "+str(row[0]))
	for i in 8: tick(8.4,plaza)
	check(senior.visible and senior.activity in ["远眺","舒展筋骨","歇脚"],"晨练结束后执行个人安排")
	tick(8.75,far)
	check(senior.action=="回家","老人上午回家")
	for i in 8: tick(12.8,plaza)
	check(worker.visible and worker.activity in ["活动肩膀","远眺","歇脚"],"饭后离开摊位活动")
	tick(13.05,plaza)
	check(worker.activity=="饭后散步" and worker.moving,"步行返回午餐点再返岗")
	tick(13.2,plaza)
	check(worker.activity=="返岗","下午沿原路线返岗")
	tick(10,far)
	street.actor_limit = 5
	street.spawn_budget = 2
	for i in 4:
		tick(10,plaza)
		check(street.residents.size()==mini(5,(i+1)*2),"入场预算和总上限 "+str(i))
	tick(10,far)
	street.actor_limit = 40
	street.enter_radius = 10
	street.exit_margin = 3
	var desk: Vector3 = street.sites["星华广场"]*Vector3(-32,0,25)
	tick(10,desk+Vector3.UP*9)
	var original = worker.actor
	check(worker.visible and worker.source=="现场实体" and worker.actor.position.is_equal_approx(desk),"实际岗位位置加载")
	for radius in [10.5,9.8,12.7,10.8]:
		tick(10,desk+Vector3.UP*radius)
		check(worker.actor==original and worker.visible,"边界保留 "+str(radius))
	worker.actor.use()
	tick(10,desk+Vector3.UP*14)
	check(not worker.actor and worker.source=="日程推演" and not original.collision_layer and not original.is_inside_tree(),"离开后没有碰撞及互动残留")
	tick(10,desk+Vector3.UP*11)
	check(not worker.actor,"滞回外圈不创建")
	tick(10,desk+Vector3.UP*8)
	check(worker.actor!=original and worker.actor.position.is_equal_approx(desk),"重入恢复坐标")
	check(book==Npc.book(life,false) and cash==life.data.cash and bank==life.data.bank,"远处喊话、换区、排班不伪造接触或结算")
	street.enter_radius = 110
	tick(7.7,far)
	for i in 8: tick(7.7,plaza)
	var before: Vector3 = worker.actor.position
	tick(7.701,plaza)
	var step := before.distance_to(worker.actor.position)
	check(step>0 and step<.2,"真实通勤沿折线连续移动")
	var saved: Vector3 = worker.actor.position
	var key: String = worker.npc_profile.id
	check(Saves.save_game(current_scene,travel.dream,travel),"实际磁盘存档")
	tick(23,far)
	Saves.restore(current_scene,travel.dream,travel)
	var restored_hour := travel.day_night.hour
	for i in 8: tick(restored_hour,plaza)
	check(worker.visible and worker.actor.position.is_equal_approx(saved) and worker.npc_profile.id==key and is_same(worker.npc_profile,Npc.get_(life,key)),"读档重建同一人和通勤进度")
	tick(23.99,far)
	travel.day_night.advance_time(.02)
	street.tick(.1,far,true)
	check(travel.day_night.date==day+1 and worker.action=="睡觉","午夜跨日")
	var n: int = street.batches
	var started := Time.get_ticks_usec()
	travel.day_night.date = day+365*30
	tick(10,far)
	print("30年排班跳转微秒 ",Time.get_ticks_usec()-started)
	check(street.batches==n+1 and street.residents.is_empty(),"跨三十年只计算目标时间一批")
	life.sync_npcs(travel.day_night.date)
	var ledger: Dictionary = Npc.book(life,false).duplicate(true)
	life.sync_npcs(travel.day_night.date)
	tick(10,far)
	check(ledger==Npc.book(life,false) and cash==life.data.cash and bank==life.data.bank,"推进不重复发钱")
	for where in [far,plaza]:
		for i in 20: street.tick(.016,where,true)
		n = street.batches
		started = Time.get_ticks_usec()
		for i in 1000: street.tick(.016,where,true)
		print("1000次街坊tick微秒 ",Time.get_ticks_usec()-started," 实体 ",street.residents.size()," 排班批次 ",street.batches-n)
		check(street.batches==n,"同一时段不重复排班")
	worker.npc_profile.alive = false
	travel.day_night.date += 1
	tick(10,plaza)
	check(not worker.actor and worker.action.is_empty(),"离世角色不会再出现")
	# 复原外部日历，避免把极端日期夹具传给下一帧的其他行业。
	travel.day_night.date = day
	print("SCHEDULE ",passed," passed / ",failures," failed")
	quit(int(failures>0))
