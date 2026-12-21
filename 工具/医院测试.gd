extends SceneTree
const Care := preload("res://脚本/诊疗.gd")
const Survival := preload("res://脚本/生存.gd")
const Story := preload("res://脚本/人生档案.gd")
var failures := 0

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool,what: String) -> void:
	if not ok:
		failures += 1
		push_error(what)

func logic() -> void:
	var d := Survival.INITIAL.duplicate(true)
	d.story = Story.born(42,20000)
	d.story.injury = "发烧"
	d.cash = 0
	Care.visit(d,5,"挂号",20001)
	check(Care.next(d.visit)=="儿科","儿童分诊")
	for action in ["内科","手术室","挂号","药房"]:
		Care.visit(d,5,action,20001)
		check(Care.next(d.visit)=="儿科","不可跳步 "+action)
	for action in ["儿科","药房","服药"]: Care.visit(d,5,action,20001)
	check(d.story.injury=="" and d.cash==0 and not d.has("visit"),"儿科结疗")
	d.story.injury = "重伤"
	check(Care.visit(d,23,"挂号",20001).contains("现金不足") and not d.has("visit"),"余额不足")
	d.cash = 60
	Care.visit(d,23,"挂号",20001)
	Care.visit(d,23,"挂号",20001)
	check(d.cash==55 and Care.next(d.visit)=="急诊外科","重复挂号不扣钱")
	Care.visit(d,23,"急诊外科",20001)
	check(Survival.valid(d),"手术单合法")
	var restored := Survival.new()
	restored.restore({"life":d})
	d = restored.data
	check(Care.next(d.visit)=="手术室","读档继续手术")
	for action in ["手术室","复苏室","药房","服药"]: Care.visit(d,23,action,20001)
	check(d.story.injury=="" and d.cash==5 and Survival.valid(d),"术后结疗")
	d.visit = {"step":"错误"}
	check(not Survival.valid(d),"拒绝损坏的就诊单")

func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		quit(2)
		return
	logic()
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	var ui := current_scene.get_node("界面")
	var h: Node3D = ui.life_story.hospital
	var p: Player = ui.player
	for i in 40: await physics_frame
	ui.day_night.preview = 2
	ui.day_night.hour = 10
	await ui.travel.go(true,h.entry,"附属医院")
	if DisplayServer.get_name()!="headless":
		ui.hide()
		var camera := Camera3D.new()
		h.add_child(camera)
		camera.make_current()
		for view in [["外观",Vector3(20,12,47),Vector3(0,13,0)],["大厅",Vector3(0,1.65,9.7),Vector3(0,1.6,0)],["产房",Vector3(-21,1.6,-1.3),Vector3(-21,1,-7)],["手术室",Vector3(15,1.6,-1.3),Vector3(15,1.2,-7)]]:
			camera.position = view[1]
			camera.look_at(h.to_global(view[2]))
			for i in 4: await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.godot/医院%s.png"%view[0])
		camera.free()
		ui.show()
		p.cam.make_current()
	check(p.global_position.distance_to(h.entry.global_position)<1,"到达门诊入口")
	check(not p.test_move(p.global_transform.translated(Vector3.UP*.1),h.global_basis*Vector3(0,0,-13)),"门诊入口通畅")
	for i in 8:
		p.global_position = h.to_global(Vector3(i*6-21,.2,.5))
		check(not p.test_move(p.global_transform,h.global_basis*Vector3(0,0,-3.2)),h.ROOMS[i]+"入口通畅")
	var d := p.life.data
	d.story = Story.born(45,ui.day_night.date-8000)
	d.story.last = ui.day_night.date-1
	d.story.injury = "骨折"
	d.story.heal = 45.0
	d.needs[0] = 50.0
	d.cash = 150
	ui.life_story._restored()
	for words in ["挂号","骨科","确认手术","术后观察","处方取药","饮水服药","综合体检"]:
		var found := false
		for spot in h.get_children():
			if not spot.has_method("prompt") or not spot.prompt().begins_with(words): continue
			found = true
			p.global_position = spot.to_global(Vector3(0,.08,1.75))
			p.velocity = Vector3.ZERO
			p.look_to(h.global_rotation.y,0)
			for i in 3: await physics_frame
			check(p.target==spot,"可对准 "+words)
			spot.use()
		check(found,"有交互点 "+words)
	check(d.needs[0]==100 and d.story.injury=="" and d.cash==15,"实景治疗与体检费用")
	check(ui.life_story.opened and ui.life_story.page=="报告","体检报告")
	ui.life_story.close()
	unload_current_scene()
	await create_timer(.5).timeout
	print("医院测试失败数 ",failures)
	quit(int(failures>0))
