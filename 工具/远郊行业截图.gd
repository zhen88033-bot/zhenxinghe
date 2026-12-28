extends SceneTree
## DREAM_TEST=1 XDG_DATA_HOME="$PWD/.godot/test/远郊实拍" godot --windowed --resolution 1280x720 --audio-driver Dummy --path . --script res://工具/远郊行业截图.gd
const Data := preload("res://脚本/远郊行业表.gd")
const FONT := preload("res://资源/字体.tres")
var travel: Travel
var cam: Camera3D
var caption: Label
const OUT := "res://.godot/远郊行业实拍"

func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	if not OS.has_environment("DREAM_TEST") or DisplayServer.get_name()=="headless" or not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		printerr("窗口实拍需要 DREAM_TEST=1 并隔离测试档案")
		quit(2); return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui := current_scene.get_node("界面")
	travel = ui.travel
	ui.day_night.running=false
	ui.day_night.date=DayNight.day_of(2026,6,12)
	ui.day_night.hour=10.2
	ui.day_night.preview=2
	travel.arrange(true)
	travel.player.set_physics_process(false)
	for l: CanvasLayer in current_scene.find_children("*","CanvasLayer",true,false): l.hide()
	cam=Camera3D.new()
	current_scene.add_child(cam)
	cam.current=true
	cam.fov=64.0
	cam.far=6000
	var overlay := CanvasLayer.new()
	root.add_child(overlay)
	overlay.layer=127
	caption=Label.new()
	overlay.add_child(caption)
	caption.position=Vector2(30,30)
	caption.add_theme_font_override("font",FONT)
	caption.add_theme_font_size_override("font_size",30)
	caption.add_theme_color_override("font_color",Color("eae4d8"))
	caption.add_theme_color_override("font_outline_color",Color("30393c"))
	caption.add_theme_constant_override("outline_size",8)
	for u in travel.city.units:
		if not u.has_meta("行业编号") or not u.get_meta("行业编号") in Data.TASKS: continue
		travel._rebase(travel._base_for(u.position))
		await shot(u,"整体",Vector3(0,4.4,23.0),Vector3(0,1.0,-1.5),10.2)
		for i in u.targets.size():
			var v: Vector3 = u.targets[i].position
			await shot(u,"设备%d·待操作"%i,v+Vector3(0.45,1.7,2.35),v+Vector3(0,0.80,0),10.2)
			u.set_state(i,true)
			await shot(u,"设备%d·已验收"%i,v+Vector3(0.45,1.7,2.35),v+Vector3(0,0.80,0),10.2)
		if u.code=="N4": await shot(u,"夜间真实路灯",Vector3(-1.6,2.0,2.7),Vector3(-4.4,1.2,-4.7),20.7)
	unload_current_scene()
	await create_timer(0.4).timeout
	quit()

func shot(unit: Node3D,title: String,from: Vector3,to: Vector3,hour: float) -> void:
	travel.day_night.hour=hour
	caption.text = unit.code+"  ·  "+String(unit.name)+"  ·  "+title
	for i in 48:
		travel.player.global_position=unit.to_global(from)
		travel._bound()
		cam.global_position=unit.to_global(from)
		cam.look_at(unit.to_global(to))
		if i==8: travel._surround(true)
		await RenderingServer.frame_post_draw
	var path: String = OUT+"/"+String(unit.code)+"_"+title+".png"
	root.get_texture().get_image().save_png(path)
	print("实拍 ",path)
