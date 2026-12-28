extends SceneTree
## 从端到端测试真实游戏存档恢复实际看板数值，新场景无改前图。
const Saves:=preload("res://脚本/存档.gd")
const S:=preload("res://脚本/供货链账.gd")
const OUT:="C:/枕星河-Dot-Supply实拍/"
func _initialize()->void:run.call_deferred()
func frames(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await frames(8)
	var hud=current_scene.get_node("界面")
	var world:Travel=hud.travel
	var p:Player=world.player
	if Saves.restore(current_scene,world.dream,world)!="已读取存档":printerr("未找到隔离端到端存档");quit(1);return
	world.arrange(true)
	world.day_night.running=false
	world.day_night.hour=11.0
	world.day_night.climate=Vector4.ZERO
	hud.freight.auto=false
	hud.freight.supply.auto=false
	await frames(8)
	var board:Node3D=hud.freight.depot.get_node_or_null("十链供货观察牌")
	if not board or int(S.totals(p.life,"f3","food").used)<1:printerr("实际运输和消费存档缺失");quit(1);return
	p.global_position=board.to_global(Vector3(0,.2,5.3))
	p.velocity=Vector3.ZERO
	world._surround(true)
	await frames(14)
	board._refresh()
	if not board.rows[6].text.contains("已用"):printerr("看板未显示实际消费");quit(1);return
	hud.hide()
	var cam:=Camera3D.new()
	cam.fov=55
	current_scene.add_child(cam)
	cam.current=true
	cam.look_at_from_position(board.to_global(Vector3(0,1.85,4.4)),board.to_global(Vector3(0,1.85,.02)))
	for i in 24:await RenderingServer.frame_post_draw
	var result:=root.get_texture().get_image().save_jpg(OUT+"十条行业供货-实际端到端看板.jpg",.94)
	print("看板实拍结果 ",result)
	quit(0 if result==OK else 1)
