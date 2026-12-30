extends "res://工具/角色互动测试.gd"

func press(code: Key) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = code
	key.pressed = true
	root.push_input(key,true)

func run() -> void:
	if capture: DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	ui = current_scene.get_node("界面")
	p = ui.player
	ui.day_night.running = false
	ui.day_night.hour = 13
	await frames(25)
	var a = ui.daily.showtime
	var actor := p._avatar
	var original := p.life.data.duplicate(true)
	original.erase("outerwear")
	original.erase("inner")
	check(p.life.valid(original),"兼容旧穿着")
	var bad := original.duplicate(true)
	bad.outerwear = "1"
	check(not p.life.valid(bad),"非法穿着")
	p.third_person = true
	p.look_to(0,0)
	await frames(18)
	press(KEY_3)
	check(a.action=="脱衣","按3脱衣")
	p.touch_keys[KEY_W]=1.0
	await frames(2)
	p.touch_keys.clear()
	check(not p.locked and actor.outerwear,"取消脱衣")
	await frames(5)
	var cam := Camera3D.new()
	current_scene.add_child(cam)
	if capture:
		cam.look_at_from_position(p.global_position+Vector3(1.12,1.15,-1.66),p.global_position+Vector3.UP*.92)
		cam.make_current()
		ui.hide()
		await frames(4)
		await shot("穿着外套")
	press(KEY_3)
	a.seconds = 1.25
	await frames(3)
	check(not actor.outerwear and not actor.kit.visible and actor.coat==actor.SHIRT,"脱下后打底衫")
	await shot("手持外套")
	a.finish()
	await frames(5)
	await shot("脱下外套")
	p.cam.make_current()
	ui.show()
	var saved := p.life.data.duplicate(true)
	p.third_person = false
	press(KEY_3)
	check(a.action=="穿衣","第一人称穿衣")
	a.finish()
	check(actor.outerwear and actor.kit.visible,"恢复外套和行囊")
	p.life.restore({"life":saved})
	check(not actor.outerwear and not actor.kit.visible,"读档保持穿着")
	actor.uniform("消防员")
	press(KEY_3)
	check(a.action=="" and actor.duty=="消防员","上班保留制服")
	actor.uniform("")
	check(not actor.outerwear and actor.coat==actor.SHIRT,"下班恢复打底衫")
	p.life.restore({"life":original})
	check(actor.outerwear,"旧档默认穿外套")
	ui.travel.arrange(true)
	var story := Story.born(327,ui.day_night.date-40*365)
	story.track="待业"
	story.track_start=ui.day_night.date
	p.life.data.story=story
	ui.life_story._restored()
	await frames(20)
	var h: Node3D = ui.travel.birth_home
	var clothes: StaticBody3D = h.get_node("家庭日常实体/叠衣")
	var door = h.controls["衣柜门"]
	p.global_position=clothes.to_global(Vector3(.06,-.48,-.88))
	p.velocity=Vector3.ZERO
	ui.travel._surround(true)
	await frames(16)
	for i in 120:
		if p.is_on_floor() and not p.locked and not paused: break
		await process_frame
	var aim: Vector3 = door.to_global(door.handle)-p.eye()
	p.look_to(atan2(-aim.x,-aim.z),asin(aim.normalized().y))
	await frames(5)
	p._find_target()
	print("柜门 ",p.target," ",clothes.to_local(p.global_position))
	check(p.target==door and clothes.collision_layer==0,"关门时只能开门")
	press(KEY_E)
	for i in 50: await process_frame
	aim = clothes.global_position+Vector3.UP*.15-p.eye()
	p.look_to(atan2(-aim.x,-aim.z),asin(aim.normalized().y))
	await frames(4)
	p._find_target()
	print("叠衣 ",p.target," ",clothes.collision_layer," ",door.fraction)
	check(p.target==clothes,"开门后准星选中叠衣")
	press(KEY_E)
	check(a.action=="脱衣","衣柜换衣")
	a.finish()
	check(not actor.outerwear and actor.look.get("top")=="圆领","成人圆领衫")
	press(KEY_3)
	a.finish()
	check(actor.inner and actor.look.get("underwear",false) and not actor.kit.visible,"成人脱到贴身衣物")
	var inner_save := p.life.data.duplicate(true)
	actor.uniform("消防员")
	check(not actor.look.get("underwear",false),"工作服覆盖贴身衣物")
	actor.uniform("")
	check(actor.look.get("underwear",false),"下班恢复贴身衣物")
	press(KEY_3)
	a.finish()
	check(actor.outerwear and not actor.inner and not p.locked,"穿回日常服")
	p.life.restore({"life":inner_save})
	check(actor.inner and actor.look.get("underwear",false),"读档恢复贴身衣物")
	for sex in ["女","男"]:
		var info := story.duplicate(true)
		info.sex = sex
		actor.player_look(info,28)
		actor.reset_pose(true)
		check(actor.look.woman == (sex=="女") and actor.look.underwear and actor.hands[0].mesh != null,sex+"性贴身衣物及第一人称")
		actor.player_look(info,16,"高中")
		check(not actor.can_undress() and actor.look.is_empty(),"未成年保留校服模型")
	print("穿脱衣测试失败数 ",failures)
	quit(int(failures>0))
