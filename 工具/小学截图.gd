extends SceneTree
## 小学固定机位截图，改前改后各拍一次。要开窗口渲染，不能加 --headless：
##   DREAM_TEST=1 godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/小学截图.gd -- 改前 [机位名 …]
## 图存到 .godot/小学截图/<第一个参数>/。坐标是星河小学自己的；名字带「新校」的是全市新校的，坐标从大门算，+Z 朝外。[机位, 看哪, 几点]
const VIEWS := {
	"校门": [Vector3(-66,2.2,-1),Vector3(-50,3.2,-7),9.0],
	"鸟瞰": [Vector3(-62,42,58),Vector3(4,2,4),9.0],
	"教学楼": [Vector3(-30,2.4,14),Vector3(-16,8,-13),10.5],
	"操场": [Vector3(-36,2.6,40),Vector3(14,3,6),16.2],
	"旗台": [Vector3(-16,2.0,3),Vector3(-15.5,5,-14),10.5],
	"教室": [Vector3(-25.6,1.75,-13.8+-3),Vector3(-34,1.35,-21.5),10.5],
	"走廊": [Vector3(-20,1.75,-13.6),Vector3(-45,1.5,-13.7),10.5],
	"后院": [Vector3(-46,2.2,-29),Vector3(-15,4,-38),10.5],
	"看台": [Vector3(30,2.2,18),Vector3(58,2,12),15.5],
	"活动场": [Vector3(20.5,2.6,-4.5),Vector3(33,0.8,-16),9.6],
	"看台新": [Vector3(42,2.6,29),Vector3(54,0.7,42),15.6],
	"花园": [Vector3(7,2.6,-34.5),Vector3(-20,1.2,-32.5),10.5],
	"夜景": [Vector3(-44,3.0,10),Vector3(-12,6,-12),20.5],
}
const BRANCH := {
	"新校大门": [Vector3(4.5,2.0,7.5),Vector3(-3,5.5,-24),9.0],
	"新校鸟瞰": [Vector3(56,46,22),Vector3(0,2,-52),9.0],
	"新校院子": [Vector3(-8,2.3,-8),Vector3(-24,1.0,-17),9.6],
	"新校教室": [Vector3(-24.2,1.8,-34.4),Vector3(-31.5,1.1,-39.6),10.3],
	"新校球场": [Vector3(6,2.0,-7),Vector3(28,3,-26),9.45],
	"新校操场": [Vector3(-34,3.4,-61),Vector3(4,1,-86),16.0],
	"新校夜景": [Vector3(3.2,2.4,-2),Vector3(-6,6,-30),20.5],
	"新校门外": [Vector3(6,2.2,9),Vector3(-3,3,-20),9.6],
	"新校音乐室": [Vector3(-4.2,12.5,-35),Vector3(-12.5,11.8,-39.5),10.5],
}

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := "res://.godot/小学截图/%s/" % (args[0] if args.size() else "现在")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui := current_scene.get_node("界面")
	var travel: Travel = ui.travel
	ui.day_night.running = false
	travel.arrange(true)
	travel.player.set_physics_process(false)
	travel.day_night.set_season(1)
	travel.day_night.preview = 2
	while not preload("res://脚本/人生档案.gd").school_day(travel.day_night.date): travel.day_night.date += 1
	ui.hide()
	var cam := Camera3D.new()
	current_scene.add_child(cam)
	cam.far = 9000
	cam.current = true
	var school: Node3D = travel.city.get_node("星河小学")
	for title: String in VIEWS: await _shot(travel,cam,school,title,VIEWS[title],args,out)
	var all = travel.city.schools
	all.settle(all.sites[9].at*Vector3(0,0,-50))
	for title: String in BRANCH: await _shot(travel,cam,all.campus,title,BRANCH[title],args,out)
	# 点名「各校」就把每一所都从空中拍一张
	if "各校" in args:
		for q in all.sites:
			travel.player.global_position = travel.city.to_global(q.at*Vector3(0,1,5))
			travel.city.follow(travel.player.global_position)
			all.settle(q.at*Vector3(0,0,-50))
			await _shot(travel,cam,all.campus,q.name,[Vector3(48,40,28),Vector3(0,2,-48),9.6],[],out)
	quit()

func _shot(travel: Travel, cam: Camera3D, base: Node3D, title: String, v: Array, args: Array, out: String) -> void:
	if args.size()>1 and not title in args.slice(1): return
	travel.day_night.hour = v[2]
	travel.player.global_position = base.global_transform*Vector3(v[0].x,maxf(0.2,v[0].y-1.6),v[0].z)
	travel._surround(true)
	travel.city.follow(travel.player.global_position)
	for i in 3: await physics_frame   # 换到远处时城市的原点会挪，挪完再摆镜头
	cam.look_at_from_position(base.global_transform*v[0],base.global_transform*v[1])
	for i in 40: await RenderingServer.frame_post_draw
	for live in base.get_children():   # 等学生来齐，走到这个钟点该在的地方
		if not "kids" in live: continue
		for i in 400:
			if live.kids.size()>=live._plan.size() or live._outside_hours()>=2: break
			await physics_frame
		for k in live.kids: k.u = k.long if live._outside_hours()==0 else 0.0
		for i in 20: await RenderingServer.frame_post_draw
	await create_timer(3.0).timeout   # 等自动曝光稳下来
	root.get_texture().get_image().save_jpg(out+title+".jpg",0.92)
	print(title," 绘制 ",root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)," 图元 ",root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
