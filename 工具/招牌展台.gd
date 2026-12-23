extends SceneTree
## 把所有店名的招牌一排排摆出来看，不加载城市，几秒出图：
##   godot --path . --windowed --resolution 1600x900 --audio-driver Dummy --script res://工具/招牌展台.gd -- [夜里]
## 图存到 .godot/招牌展台/。
func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func run() -> void:
	var night := "夜里" in OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.godot/招牌展台"))
	RenderingServer.global_shader_parameter_set("lamp_night",1.0 if night else 0.0)
	RenderingServer.global_shader_parameter_set("weather_sky",Vector4(0,0,0,19.5 if night else 10.5))
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("a9b4bd") if not night else Color("0b0e16")
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("c8d4e4")
	world.environment.ambient_light_energy = 0.6 if not night else 0.06
	world.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment.glow_enabled = night
	root.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8,0.5,0)
	sun.light_energy = 1.2 if not night else 0.03
	root.add_child(sun)
	var near := preload("res://脚本/市区近景.gd")
	var signs := near.Signs.new()
	var began := Time.get_ticks_msec()
	for key: String in signs.names(): signs.model(key)
	var most := 0
	for key: String in signs.names(): most = maxi(most,signs.model(key).get_faces().size()/3)
	print("招牌模型 %d 种，搭了 %d ms，最多 %d 个三角" % [signs.names().size(),Time.get_ticks_msec()-began,most])
	var titles: Array = near.NAMES.duplicate()
	for q in near.THEMES: for t: String in q[2]: if not titles.has(t): titles.append(t)
	titles.append_array(["便利店","饭店","便民药房","汽修店","银行","网吧","酒店","超市","草原羊肉铺","修车铺","便民小卖部","小时候理发店"])
	var holder := Node3D.new()
	root.add_child(holder)
	for i in titles.size(): signs.mount(holder,Transform3D(Basis.IDENTITY,Vector3((i%5-2)*4.5,-(i/5)*1.75,0)),titles[i],4.2,0.97)
	for i in 4:
		var title: String = ["清汤拉面","五谷杂粮","奶茶甜品","手机维修"][i]
		var d := near.Signs.design(title,3)
		var at := Transform3D(Basis(Vector3.UP,PI/2-0.5),Vector3(30+i*1.7,0,0))
		signs._one(holder,at,"侧挂·"+near.Signs.blade(d),d)
		signs.blade_text(holder,at,title,d)
		if near.Signs.blade(d)=="圆牌": signs._one(holder,at*Transform3D(Basis(Vector3.UP,-PI/2),Vector3(-0.055,0,0.54)),"图标·"+d.icon,d)
	var kiosks := preload("res://脚本/小铺.gd")
	for i in 4:
		var kiosk := kiosks.new()
		kiosk.position = Vector3(60+i*5.4,0,0)
		root.add_child(kiosk)
		kiosk.set_process(false)
		kiosk.setup(null,kiosks.KINDS.keys()[[0,1,2,7][i]])
	var cam := Camera3D.new()
	cam.fov = 40
	root.add_child(cam)
	cam.make_current()
	var pages := ceili(titles.size()/35.0)
	for i in pages+2:
		cam.position = Vector3(0.8,-i*7*1.75-4.8,18) if i<pages else [Vector3(32.6,0,5),Vector3(68.1,2.2,13)][i-pages]
		cam.rotation = Vector3.ZERO
		for j in 5: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/招牌展台/%d%s.png" % [i,"夜" if night else ""])
	quit()
