extends "res://工具/商场实拍.gd"

func run() -> void:
	var out := "res://.godot/"+OS.get_cmdline_user_args()[0]
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui := current_scene.get_node("界面")
	travel = ui.travel
	ui.day_night.running = false
	travel.arrange(true)
	travel.player.set_physics_process(false)
	travel.day_night.set_season(1)
	travel.day_night.preview = 2
	ui.hide()
	current_scene.add_child(cam)
	cam.far = 9000
	cam.fov = 66
	cam.current = true
	var city := travel.city
	var malls := city.places.filter(func(p): return p.k=="商场" and not p.has("quiet") and not p.has("plot"))
	malls.sort_custom(func(a,b): return a.w>b.w or a.w==b.w and a.n<b.n)
	var m: Dictionary = malls.front()
	var big := Transform3D(Basis(Vector3.UP,m.gyaw),Vector3(m.gx,0,m.gz))
	await shot(out+"大厅",big*Vector3(0,1.65,-12),big*Vector3(10,1.5,-10),14)
	var stream = city._details.interiors
	for b in stream.mall.shops:
		if b.f or b.back or absf(b.x)>9+b.w: continue
		print(b.title,b.x)
		var key := "手机" if b.x<0 else "电脑"
		await shot(out+key,b.face*Vector3(1.12,1.61,-2.65),b.face*Vector3(0,1.05,-3.82),14)
		await shot(out+key+"近",b.face*Vector3(1.02,1.48,-3.69),b.face*Vector3(0,1.04,-3.78),14)
	unload_current_scene()
	await create_timer(0.2).timeout
	quit()
