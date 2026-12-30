extends "res://工具/生活动作测试.gd"
const Story := preload("res://脚本/人生档案.gd")

func frames(n: int) -> void:
	for i in n: await physics_frame

func run() -> void:
	if capture: DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	ui = current_scene.get_node("界面")
	p = ui.player
	ui.day_night.running = false
	ui.day_night.hour = 13
	await frames(20)
	var old := p.life.data.duplicate(true)
	old.erase("bladder")
	check(p.life.valid(old),"旧存档兼容")
	p.life.restore({"life":old})
	check(p.life.data.bladder == 25.0,"旧存档补初值")
	var a = ui.daily.actions
	var show = ui.daily.showtime
	var trainer = a.trainer
	p.third_person = false
	await face(trainer,trainer.global_position+Vector3.UP*1.05,.94)
	await frames(16)
	check(p.target == trainer,"准星选中陪练")
	print("对练 ",p.target," ",p.global_position," ",trainer.global_position)
	trainer.use()
	await frames(13)
	check(trainer.hits == 1 and not p.locked,"出拳命中且可走动")
	if capture:
		var cam := Camera3D.new()
		current_scene.add_child(cam)
		p.third_person = true
		cam.look_at_from_position(trainer.global_position+Vector3(2,1.46,1.2),trainer.global_position+Vector3(0,1.07,.5))
		cam.make_current()
		ui.hide()
		await frames(2)
		await shot("切磋")
		p.cam.make_current()
		ui.show()
	p.global_position.z += .8
	await frames(70)
	check(trainer.taken == 0,"后撤躲拳")
	p.global_position.z += 4
	await frames(3)
	check(trainer.hits == 0,"走远结束")
	p.third_person = true
	p.look_to(PI,0)
	var d: Dictionary = p.life.data
	var initial: float = d.bladder
	for n in [1,2]:
		var item := "food" if n == 1 else "water"
		var count: int = d[item]
		var spot: StaticBody3D = a.home_daily.homes["老家"].spots["餐" if n==1 else "水"]
		p.global_position = spot.global_position+Vector3(-.94,-.66,0)
		p.velocity = Vector3.ZERO
		await frames(14)
		var aim := spot.global_position+Vector3.UP*.12-p.eye()
		p.third_person = false
		p.look_to(atan2(-aim.x,-aim.z),asin(aim.normalized().y))
		await frames(4)
		check(p.target==spot,"餐桌准星"+item)
		spot.use()
		check(show.action == ("吃饭" if n==1 else "喝水"),"餐桌拿起"+item)
		p.touch_keys[KEY_W] = 1.0
		await frames(2)
		p.touch_keys.clear()
		check(not p.locked and d[item] == count,"走动停下，未扣"+item)
		await frames(5)
		p.third_person = true
		p.look_to(PI/2,0)
		a.quick(n)
		show.seconds = 1.3
		await frames(2)
		await shot("吃饭" if n == 1 else "喝水")
		show.finish()
		show.finish()
		check(d[item] == count-1,"只扣一次"+item)
		await frames(3)
	check(d.bladder > initial,"进食饮水增加尿意")
	ui.travel.arrange(true)
	p.third_person = false
	var city_coach = a.city_trainer
	await face(city_coach,city_coach.global_position+Vector3.UP*1.05,.95)
	await frames(15)
	print("营地 ",p.target," ",p.global_position," ",city_coach.global_position)
	check(p.target==city_coach and p.is_on_floor(),"营地陪练可达")
	city_coach.use()
	await frames(69)
	check(city_coach.taken==1,"站在原地被还击")
	var day: int = ui.day_night.date
	var story := Story.born(327,day-40*365)
	story.track = "待业"
	story.track_start = day
	d.story = story
	ui.life_story._restored()
	await frames(20)
	var home: Node3D = ui.travel.birth_home
	var toilet: Node3D = home.get_node("家庭日常实体/如厕")
	p.third_person = false
	p.global_position = toilet.to_global(Vector3(0,.04,-.84))
	p.velocity = Vector3.ZERO
	ui.travel._surround(true)
	await frames(12)
	for i in 180:
		if not paused and not p.locked and p.target!=city_coach and p.is_on_floor(): break
		await process_frame
	await frames(4)
	var delta_pos := toilet.global_position+Vector3.UP*.34-p.eye()
	p.look_to(atan2(-delta_pos.x,-delta_pos.z),asin(delta_pos.normalized().y))
	await frames(4)
	p._find_target()
	print("卫生间 ",p.target," ",toilet," ",toilet.to_local(p.global_position))
	check(p.target == toilet,"准星选中便器")
	p.third_person = true
	toilet.use()
	check(show.action=="如厕","启动如厕")
	show.interrupt()
	check(d.bladder > 0 and not p.locked,"提前离开")
	toilet.use()
	show.seconds = 1.45
	await frames(3)
	await shot("如厕")
	show.finish()
	check(d.bladder == 0 and not p.locked,"如厕完成")
	print("角色互动失败数 ",failures)
	quit(int(failures>0))
