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
