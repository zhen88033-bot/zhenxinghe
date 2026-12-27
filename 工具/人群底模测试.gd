extends SceneTree
## 无窗口也主动生成各类人群，检查换装、原有关节和骨架。
const Models := preload("res://脚本/街景造型.gd")
const Riding := preload("res://脚本/骑行造型.gd")
const Actor := preload("res://脚本/旅人.gd")
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func verify(actor: Actor) -> void:
	actor.suit.follow()
	if actor.find_children("*","Skeleton3D",true,false).size() != 1 or not actor.suit.face:
		errors += 1
	for joint in actor.suit._now.values():
		if not joint.is_finite(): errors += 1

func run() -> void:
	var player := Actor.new()
	root.add_child(player)
	for sex in ["男","女"]:
		for age in [5,18,46,68]:
			player.player_look({"sex":sex,"seed":17,"job":"小学老师"},age)
			player.sit(0)
			verify(player)
			if player.suit.adult != (age>=18) or player.male != (sex=="男"): errors += 1
	# 上初中、高中换成那个学段的模型；上班时先换工作服，下班换回来；毕业了就是大人
	var school_look := func(sex: String, stage: String, age: float) -> String:
		player.player_look({"sex":sex,"seed":17,"job":"小学老师"},age,stage)
		player.sit(0)
		verify(player)
		return player.suit._model.scene_file_path.get_file().get_basename()
	for q in [["女","初中",12.5,"初中女"],["男","初三复读",15.5,"初中男"],["女","高中",16,"高中女"],["男","高中",18.2,"高中男"],
		["男","小学",11,"男生"],["女","工作",17,"女生"],["女","大学",19,"成年女"],["男","工作",20,"成年男"]]:
		var got: String = school_look.call(q[0],q[1],q[2])
		if got != q[3]:
			errors += 1
			print(q," 换成了 ",got)
	# 坐下时裙子铺到腿上，站起来放下
	school_look.call("女","初中",13)
	var skirt: MeshInstance3D = player.suit._skirt
	for q in [[true,1.0],[false,0.0]]:
		if q[0]: player.sit(0)
		else: player.pose(0,0,0,false,false)
		player.suit.follow()
		if not is_equal_approx(skirt.get_blend_shape_value(skirt.find_blend_shape_by_name("坐下")),q[1]): errors += 1
	school_look.call("男","高中",16)
	player.uniform("消防员")
	if not player.suit.adult: errors += 1
	player.uniform("")
	if player.suit.adult or player.school != "高中" or player.coat != player.Modern.SLEEVES["高中"][1]: errors += 1
	school_look.call("男","工作",17)
	if player.coat != Color("386984"): errors += 1
	# 街上的学生按学段穿校服，双马尾只留给小学生和初中生
	for q in [["小学生",true,"双马尾","双马尾"],["初中生",true,"双马尾","双马尾"],["初中生",true,"长直发","初中女"],["初中生",false,"","初中男"],
		["高中生",true,"双马尾","高中女"],["高中生",false,"","高中男"],["大学生",false,"","男生"]]:
		var pupil := Models.walker(Color("3163a3"),q[1],q[0],Models.DARK,1).duplicate()
		if q[2]: pupil.style = q[2]
		var spot := Node3D.new()
		root.add_child(spot)
		Models.pedestrian(spot,pupil)
		var view = spot.get_node("人群底模")
		view.build()
		view.act()
		verify(view.actor)
		# 远处的手脚和骨架同一帧更新。刚装回来的、定格用的和近处的人不能等下一轮。
		var suit = view.actor.suit
		suit._gap = 4
		suit._turn = posmod(1-Engine.get_process_frames(),4)
		var old: Transform3D = view.actor.legs[0].transform
		view.limbs[1].rotation.x += 0.25
		view.act(false)
		if view.actor.legs[0].transform != old: errors += 1
		suit._turn = posmod(-Engine.get_process_frames(),4)
		view.act(false)
		if view.actor.legs[0].transform != view.limbs[1].transform: errors += 1
		suit._gap = 1
		view.limbs[1].rotation.x -= 0.25
		view.act(false)
		if view.actor.legs[0].transform != view.limbs[1].transform: errors += 1
		var got: String = view.actor.suit._model.scene_file_path.get_file().get_basename()
		if got != q[3]:
			errors += 1
			print(q," 换成了 ",got)
		spot.free()
	player.player_look({},0)
	player.pose(0,0,0,false,false)
	verify(player)
	var stage := Node3D.new()
	root.add_child(stage)
	for i in [0,1,4]:
		var bike := MeshInstance3D.new()
		stage.add_child(bike)
		var legs := Riding.assemble(bike,i)
		Riding.pedal(legs,.25)
	var park := preload("res://脚本/游园人.gd").new()
	for i in 7: park.figures.append(Models.walker(Color("537caa"),i%2==0,"",Models.DARK,i))
	park.seated(stage,0,true)
	park.free()
	var outfit := Models.walker(Color("346ca1"),false,"上班族")
	for pose in ["坐","站","开"]: preload("res://脚本/公交.gd").figure(stage,outfit,pose)
	for view in stage.find_children("人群底模","",true,false):
		view._process(0)
		verify(view.actor)
	if stage.find_children("*","Skeleton3D",true,false).size() != 7: errors += 1
	# 定格时人摆在原点，离镜头再远也得是完整的人
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(5000,0,5000)
	cam.make_current()
	var still := preload("res://脚本/定格.gd").new()
	root.add_child(still)
	var frozen: Mesh
	for i in 60:
		frozen = still.mesh(["坐"],preload("res://脚本/公交.gd")._alive.bind(outfit,"坐"))
		if frozen: break
		await process_frame
	if not frozen or frozen.get_surface_count() < 10:
		errors += 1
		print("定格的乘客不完整 ",frozen.get_surface_count() if frozen else -1)
	print("人群底模测试失败数 ",errors)
	quit(int(errors>0))
