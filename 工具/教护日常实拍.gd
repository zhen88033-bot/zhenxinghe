extends SceneTree
## 在有显示设备的电脑：DREAM_TEST=1 godot --windowed --resolution 1280x720 --script res://工具/教护日常实拍.gd
## 使用实际主场景、同一日常材料和真实状态推进；不生成伪造图。
func _initialize() -> void: run.call_deferred()
func frames(n:int) -> void:
	for i in n: await physics_frame
func shot(camera: Camera3D,u:Node3D,title:String,at:Vector3,look:Vector3) -> void:
	camera.current=true
	camera.look_at_from_position(u.to_global(at),u.to_global(look))
	for i in 10: await RenderingServer.frame_post_draw
	var out:=OS.get_environment("DREAM_SHOTS")
	if out.is_empty(): out="user://教护日常实拍"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	root.get_texture().get_image().save_png(out+"/"+title+".png")
	print("实际截图 ",title)
func run() -> void:
	if not OS.has_environment("DREAM_TEST") or DisplayServer.get_name()=="headless": quit(2);return
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed;await frames(8)
	var ui=current_scene.get_node("界面")
	var w:Travel=ui.travel
	var p:=w.player
	w.day_night.running=false
	w.day_night.hour=10.2
	w.day_night.set_season(1)
	w.day_night.climate=Vector4.ZERO
	w.arrange(true);ui.hide()
	var camera:=Camera3D.new();camera.far=9000;camera.fov=73;current_scene.add_child(camera)
	var units=w.city.units.filter(func(u): return u.name in ["星河小学教学助理","附属医院护理助理"])
	for u in units:
		p.global_position=u.to_global(Vector3(0,.1,-1.5));w._surround(true)
		await frames(18)
		if not u.daily_handoff: continue
		var a=u.daily_handoff
		p.global_position=u.to_global(Vector3(0,.1,3.5));await frames(8)
		u.set_physics_process(false)
		for k in 1200:
			a.update(.12,true)
			if a.phase=="交流": break
			if k%8==0: await physics_frame
		if a.phase=="交流":
			var at:=Vector3(.2,1.85,-1.40) if u.care else Vector3(-.5,1.85,-2.6)
			await shot(camera,u,"诊室文书实际交接" if u.care else "课堂师生练习册交接",at,a.recipient)
			for k in 1200:
				a.update(.12,true)
				if a.phase=="完成": break
				if k%8==0: await physics_frame
			if a.phase=="完成": await shot(camera,u,"诊室来访文书完成" if u.care else "课堂练习订正完成",at,a.source)
	quit()
