extends SceneTree
## DREAM_TEST=1，APPDATA 指向项目内的 .godot/test/…，用 --windowed --resolution 1280x720 --fixed-fps 60 --script 启动。
const VIEWS := {
	"B1": [Vector3(14,10,21),Vector3(30,3,-19),10.2],
	"B2": [Vector3(22,12,-39),Vector3(-9,4,-63),10.2],
	"B3": [Vector3(0,4.65,10.8),Vector3(0,1.05,-4.8),10.2],
	"B4": [Vector3(0,4.65,10.8),Vector3(0,1.05,-4.8),10.2],
	"B5": [Vector3(-2.5,2.25,1.2),Vector3(-3.8,1.38,-5.6),19.4],
	"B6": [Vector3(0,4.65,10.8),Vector3(0,1.05,-4.8),10.2],
	"B7": [Vector3(0,4.65,10.8),Vector3(0,1.05,-4.8),10.2],
}
const DETAILS := {
	"B1": [Vector3(32.8,5.0,-19.2),Vector3(46.0,5.6,-35.5),19.55],
	"B2": [Vector3(24,3.0,-47.0),Vector3(-4,6.5,-66.0),9.8],
	"B5": [Vector3(-3.84,1.75,-3.18),Vector3(-3.74,1.24,-6.18),19.4],
	"B7": [Vector3(0.4,1.8,-4.4),Vector3(0,1.2,-6.55),10.2],
}

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if OS.get_environment("DREAM_TEST")!="1" or DisplayServer.get_name()=="headless" or not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		printerr("需要窗口渲染、DREAM_TEST=1 和隔离测试档案")
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	var close := "近景" in args
	var scenery := "场景" in args
	var out := "res://.godot/采矿对比/"+("本次" if args.is_empty() else args[0])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui := current_scene.get_node("界面")
	var travel: Travel = ui.travel
	ui.day_night.running = false
	ui.day_night.date = DayNight.day_of(2026,6,12)
	ui.day_night.preview = 2
	travel.arrange(true)
	travel.player.set_physics_process(false)
	for layer: CanvasLayer in current_scene.find_children("*","CanvasLayer",true,false): layer.hide()
	var cam := Camera3D.new()
	current_scene.add_child(cam)
	cam.current = true
	cam.fov = 65
	cam.far = 6000
	var sites := {"B2":travel.city.coal}
	for u in travel.city.units:
		if u.name=="苍岚山石料场": sites["B1"] = u
		var code: String = u.get_meta("行业编号","")
		if code in VIEWS: sites[code] = u
	var failed := false
	if "转运" in args:
		var mine = sites.B4
		var h: float = mine.mine_crew.yard_height
		var mill := travel.city.get_node("枕钢冶金联合厂")
		if "有货" in args:
			# 仅为实拍准备不同库存，走生产与签收接口，不修改玩家档案。
			const Supply := preload("res://脚本/供货链账.gd")
			for i in 4:
				var sku: String = Supply.ORES[i]
				Supply.deposit(travel.player.life,"b4",sku,5,"photo:"+sku,10)
				for j in i+1: Supply.receive_ore(travel.player.life,sku,11)
			mine.mine_crew.ore_dock.refresh()
			mill.ore_dock.refresh()
		var ok := await _shot(travel,cam,mine,[Vector3(-34,h+3.3,1.9),Vector3(-42,h+1.35,10),10.2],out+"/北山.png")
		var accepted := await _shot(travel,cam,mill,[Vector3(-3,3.05,-5),Vector3(-10,1.5,-14),10.2],out+"/枕钢.png")
		quit(0 if ok and accepted else 1)
		return
	for code in VIEWS:
		if args.size()>1 and not code in args.slice(1): continue
		var u: Node3D = sites[code]
		var view: Array = VIEWS[code]
		if close and code in ["B3","B4","B6","B7"]:
			view = [Vector3(0,3.2,2.85),Vector3(0,0.95,-4.55),view[2]]
		if scenery:
			match code:
				"B1": view = [Vector3(20,9.2,15),Vector3(40,4.1,-21),10.2]
				"B2": view = [Vector3(29,10.9,-43),Vector3(-7,3.5,-66),9.8]
				"B5": view = [Vector3(-2.5,2.38,2.8),Vector3(-3.9,1.44,-4.35),19.4]
				_: view = [Vector3(0.2,4.1,8.7),Vector3(0.2,1.2,-5.1),10.2]
		if "扩建" in args:
			view = [Vector3(-7,27,39),Vector3(26,3,0),10.2]
			if code=="B4": view = [Vector3(7,27,39),Vector3(-26,3,0),10.2]
			if code=="B1": view = [Vector3(14,14,60),Vector3(36,2,39),10.2]
			if code=="B2": view = [Vector3(6,13,60),Vector3(26,2,44),10.2]
		if "大区" in args:
			match code:
				"B1": view = [Vector3(0,24,60),Vector3(-28,5,33),10.2]
				"B2": view = [Vector3(-6,24,-39),Vector3(30,4,-5),10.2]
				"B4": view = [Vector3(10,78,93),Vector3(-74,4,0),10.2]
				"B5": view = [Vector3(18,44,-73),Vector3(69,2,-5),10.2]
				_: view = [Vector3(-4,87,99),Vector3(89,3,0),10.2]
		var ok := await _shot(travel,cam,u,view,out+"/"+code+".png")
		failed = failed or not ok
		if "生产线" in args:
			var p: Vector3 = u.mine_crew.lines.spots[0].position
			var eye := p+Vector3(-5,3,8)
			var focus := p+Vector3(3,1.6,-4)
			if code=="B4":
				eye = p+Vector3(6,5,8)
				focus = p+Vector3(-8,3,-8)
			if code=="B5": eye = p+Vector3(-6,2,3)
			if code=="B2": eye = p+Vector3(-3,2,5)
			ok = await _shot(travel,cam,u,[eye,focus,10.2],out+"/"+code+"-生产线.png")
			failed = failed or not ok
		if "货架" in args and code in ["B1","B4","B7"]:
			var point: Vector3 = u.mine_crew.goods_spots[0].position
			ok = await _shot(travel,cam,u,[point+Vector3(-3,1.7,5.5),point+Vector3(1.9,1.1,0),10.2],out+"/"+code+"-货架.png")
			failed = failed or not ok
		if "细部" in args and code in DETAILS:
			ok = await _shot(travel,cam,u,DETAILS[code],out+"/"+code+"-细部.png")
			failed = failed or not ok
	quit(1 if failed else 0)

func _shot(travel: Travel, cam: Camera3D, site: Node3D, view: Array, path: String) -> bool:
	travel.day_night.hour = view[2]
	travel.player.global_position = site.to_global(view[0])
	travel._rebase(travel._base_for(site.position))
	for i in 45:
		travel.player.global_position = site.to_global(view[0])
		travel._bound()
		cam.global_position = site.to_global(view[0])
		cam.look_at(site.to_global(view[1]))
		if i==8: travel._surround(true)
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var err := image.save_png(path)
	print("实拍 ",path," ",image.get_size()," ",err)
	return err==OK
