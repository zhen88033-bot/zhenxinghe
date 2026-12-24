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

## 自动门、扶梯、来看病的人、急诊门、二楼、售货机
func _moving(ui,h: Node3D,p: Player) -> void:
	var m = h.motion
	var put := func(at: Vector3) -> void:
		p.global_position = h.to_global(at)
		p.velocity = Vector3.ZERO
		p.reset_physics_interpolation()
	put.call(Vector3(-9,.2,.6))
	for i in 60: await process_frame
	await create_timer(.8).timeout
	check(m.open[2]>.95 and m.open[6]<.05,"走近诊室门就开，别的关着")
	check(not h.rooms[6].visible,"门关着的诊室不画")
	put.call(Vector3(0,.2,5))
	await create_timer(1.0).timeout
	check(m.open[2]<.05,"走开就关上")
	put.call(Vector3(0,.2,12))
	await create_timer(.8).timeout
	check(m._gates[0][4]>.95 and m._gates[1][4]<.05,"大门感应")
	# 急诊门进得去
	put.call(Vector3(18.65,.2,14.2))
	for i in 3: await physics_frame
	check(not p.test_move(p.global_transform,h.global_basis*Vector3(0,0,-6)),"急诊门走得进")
	# 扶梯把人送上去、送下来
	put.call(Vector3(-7.4,.3,7.6))
	var most := 0.0
	for i in 960:
		await physics_frame
		most = maxf(most,h.to_local(p.global_position).y)
		if most>3.9: break
	check(most>3.8,"上行扶梯到二楼 %.2f"%most)
	put.call(Vector3(-7.3,4.1,.8))
	for i in 10: await physics_frame
	check(absf(h.to_local(p.global_position).y-4)<.12,"站得住二楼")
	check(not p.test_move(p.global_transform.translated(Vector3.UP*.05),h.global_basis*Vector3(14.6,0,0)),"二楼回廊走得通")
	put.call(Vector3(7.4,3.75,2.8))
	var least := 9.0
	for i in 960:
		await physics_frame
		least = minf(least,h.to_local(p.global_position).y)
		if least<.35: break
	check(least<.4,"下行扶梯到一楼 %.2f"%least)
	for b in [8,9]:
		put.call(h.Art.chair(b,2)+Vector3(0,.1,.9))
		for i in 3: await physics_frame
		h._sit(b)
		for i in 20: await physics_frame
		check(h.seat.size()==2 and h.to_local(p.global_position).y>3.9,"二楼坐下 %d"%b)
		h.stand()
	# 叫到号的人起身进诊室，看完出来走掉；新来的走进来坐下
	put.call(Vector3(0,.2,5.8))
	for q in h.people.duplicate():
		if q.has("guest"):
			h.people.erase(q)
			m.walkers.erase(q)
			q.node.queue_free()
	m._busy.clear()
	h.seat = []
	h._patient([8,4,2])
	var who: Dictionary = h.people[-1]
	check(who.seat==[4,2],"坐着等")
	h._told = ""
	h._turn = 999.0
	h._next_guest_off = true
	m.called(4)
	check(who.seat.is_empty() and who in m.walkers,"叫到就起身")
	m.arrive(10,[1,3])
	var new: Dictionary = h.people[-1]
	var inside := false
	Engine.time_scale = 10.0
	for i in 6000:
		await process_frame
		h._turn = 999.0
		h._told = h.Care.next(p.life.data.get("visit",{}))
		var gone := not is_instance_valid(who.node)
		if gone and new.seat: break
		if not gone and who.wait>0:
			inside = true
			check(h._room_of(who.node.position)==4,"坐在骨科里")
			who.wait = minf(who.wait,.2)
	Engine.time_scale = 1.0
	check(inside and not is_instance_valid(who.node) and not who in h.people,"看完病走了")
	check(new.seat==[1,3] and not new in m.walkers,"新来的坐下了")
	h._next_guest_off = false
	var d := p.life.data
	var cash: int = d.cash
	var water: float = d.needs[2]
	d.cash = 5
	d.needs[2] = 50.0
	h._drink()
	h._drink()
	check(d.cash==2 and d.needs[2]==68.0,"售货机买水，钱不够不卖")
	d.cash = cash
	d.needs[2] = water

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
	h._choose()
	check(not h.pointer.visible,"看完病不再指路")
	# 候诊椅：坐得下、不坐到别人身上、迈一步就起身
	for b in 8:
		p.global_position = h.to_global(h.Art.chair(b,2)+Vector3(0,.1,.9))
		p.velocity = Vector3.ZERO
		for i in 3: await physics_frame
		h._sit(b)
		check(h.seat.size()==2 and p.shop_seated and not h._taken(h.seat[0],h.seat[1]),"坐下 %d"%b)
		for i in 30: await physics_frame
		check(h.seat.size()==2 and p.global_position.distance_to(h.to_global(h.Art.chair(b,h.seat[1])))<.3,"坐得住 %d"%b)
		p.velocity = h.global_basis*Vector3(0,0,1.5)
		h._sitting(.2)
		check(h.seat.is_empty() and not p.shop_seated,"起身 %d"%b)
		for i in 3: await physics_frame
		check(not p.test_move(p.global_transform.translated(Vector3.UP*.05),h.global_basis*Vector3(0,0,.4)),"起身后走得开 %d"%b)
	# 每间诊室从门口能走到桌前
	for i in 8:
		p.global_position = h.to_global(Vector3(i*6-20.4 if i in [0,6] else i*6-20.6,.2,-1.6))
		check(not p.test_move(p.global_transform,h.global_basis*Vector3(0,0,-1.1)),h.ROOMS[i]+"里头走得开")
	# 隔墙挡住的不画，门洞里看得见的要画
	check(h._sees(Vector3(-21,1.6,3),Vector3(-20.1,0,-8),.6) and not h._sees(Vector3(-21,1.6,3),Vector3(9.9,0,-8),.6),"隔着门看诊室")
	check(not h._sees(Vector3(-15,1.6,-5),Vector3(-20.1,0,-8),.6) and not h._sees(Vector3(0,20,-40),Vector3(4,0,4),.6),"隔墙和背面看不见")
	await _moving(ui,h,p)
	d.visit = {"ill":"骨折","acute":d.story.injury,"dept":"骨科","step":"就诊"}
	h._choose()
	check(h.pointer.visible and absf(h.pointer.position.x-3)<.1 and h.calls[0].text.contains("05 骨科"),"指到骨科门口")
	d.erase("visit")
	p.global_position = h.to_global(Vector3(0,.2,90))
	h._choose()
	check(not h.hall.visible and h.people.all(func(q): return q.seat.is_empty()),"走远了收起来")
	unload_current_scene()
	await create_timer(.5).timeout
	print("医院测试失败数 ",failures)
	quit(int(failures>0))
