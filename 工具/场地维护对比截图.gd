extends SceneTree
## 同样的脚本复制到改前 daab14f 独立 worktree，在两份游戏分别执行：
## DREAM_TEST=1 XDG_DATA_HOME="$PWD/.godot/test/维护截图" godot --windowed --resolution 1280x720 --audio-driver Dummy --path . --script res://工具/场地维护对比截图.gd -- 改前 /absolute/output
## 改后命令换成 改后；若输出目录已有「改前」，会生成标注的左右对比图。
## Windows 用隔离 APPDATA 代替 XDG_DATA_HOME；窗口测试必须有 DREAM_TEST=1。
const FONT := preload("res://资源/字体.tres")
var travel: Travel
var cam: Camera3D
var phase := ""
var folder := ""
var caption: Label

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if not OS.has_environment("DREAM_TEST") or DisplayServer.get_name()=="headless":
		printerr("实拍需要 DREAM_TEST=1、窗口渲染")
		quit(2)
		return
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		printerr("将 APPDATA 或 XDG_DATA_HOME 隔离到 .godot/test/…")
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	if args.size()!=2 or not args[0] in ["改前","改后"]:
		printerr("参数：改前/改后 共用绝对输出路径")
		quit(2)
		return
	phase = args[0]
	folder = args[1]
	DirAccess.make_dir_recursive_absolute(folder.path_join(phase))
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui := current_scene.get_node("界面")
	travel = ui.travel
	ui.day_night.running = false
	ui.day_night.date = DayNight.day_of(2026,6,12)
	ui.day_night.hour = 10.2
	ui.day_night.preview = 2
	travel.arrange(true)
	travel.player.set_physics_process(false)
	for l: CanvasLayer in current_scene.find_children("*","CanvasLayer",true,false): l.hide()
	cam = Camera3D.new()
	current_scene.add_child(cam)
	cam.current = true
	cam.far = 5000.0
	cam.fov = 67.0
	var overlay := CanvasLayer.new()
	root.add_child(overlay)
	overlay.layer = 127
	var back := ColorRect.new()
	back.position = Vector2(24,24)
	back.size = Vector2(460,48)
	back.color = Color(0.035,0.055,0.062,0.88)
	overlay.add_child(back)
	caption = Label.new()
	caption.position = Vector2(36,29)
	caption.add_theme_font_override("font",FONT)
	caption.add_theme_font_size_override("font_size",29)
	caption.add_theme_color_override("font_color",Color("f0eee4"))
	overlay.add_child(caption)
	for u in travel.city.units:
		if u.trade=="房地产":
			await picture(u,"物业·班房",Vector3(0,1.85,4.5),Vector3(0,1.26,-0.4),10.2)
			await picture(u,"物业·门禁检验件",Vector3(-0.44,1.65,3.25),Vector3(-1.08,1.07,1.35),10.2)
			u._state(0,true)
			u._state(1,true)
			u._state(2,true)
			await picture(u,"物业·修复后夜灯",Vector3(1.7,1.8,3.65),Vector3(0,1.26,0.15),20.7)
		elif u.trade=="园林环境":
			await picture(u,"园林·总览",Vector3(0,3.5,7.8),Vector3(0,0.95,-0.5),10.2)
			await picture(u,"园林·灌溉检验池",Vector3(-2.65,1.72,-1.7),Vector3(-3.7,0.63,-3.3),10.2)
			await picture(u,"园林·待养护花床",Vector3(-2.1,1.7,2.0),Vector3(-3.2,0.43,0.4),10.2)
			u._state(0,true)
			u._state(1,true)
			u._state(2,true)
			await picture(u,"园林·养护后花床",Vector3(-2.1,1.7,2.0),Vector3(-3.2,0.43,0.4),10.2)
			await picture(u,"园林·修剪后绿篱",Vector3(3.0,1.65,0.4),Vector3(3.0,0.57,-2.4),10.2)
			travel.day_night.date = DayNight.day_of(2026,10,12)
			await picture(u,"园林·秋季边界",Vector3(3.8,1.85,4.85),Vector3(4.4,0.28,-0.7),10.2)
			travel.day_night.date = DayNight.day_of(2026,12,12)
			await picture(u,"园林·冬季边界",Vector3(3.8,1.85,4.85),Vector3(4.4,0.28,-0.7),10.2)
			travel.day_night.date = DayNight.day_of(2026,6,12)
	unload_current_scene()
	await create_timer(0.4).timeout
	quit()

func picture(unit: Node3D,title: String,from: Vector3,to: Vector3,hour: float) -> void:
	travel.day_night.hour = hour
	caption.text = phase+" · "+title
	for i in 48:
		travel.player.global_position = unit.to_global(from)
		cam.global_position = unit.to_global(from)
		cam.look_at(unit.to_global(to))
		if i==8: travel._surround(true)
		await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := folder.path_join(phase).path_join(title+".png")
	img.save_png(path)
	print("实拍 ",path)
	if phase=="改后":
		var before := Image.load_from_file(folder.path_join("改前").path_join(title+".png"))
		if before and before.get_size()==img.get_size():
			before.convert(Image.FORMAT_RGBA8)
			img.convert(Image.FORMAT_RGBA8)
			var paired := Image.create_empty(img.get_width()*2,img.get_height(),false,Image.FORMAT_RGBA8)
			paired.blit_rect(before,Rect2i(Vector2i.ZERO,before.get_size()),Vector2i.ZERO)
			paired.blit_rect(img,Rect2i(Vector2i.ZERO,img.get_size()),Vector2i(img.get_width(),0))
			var result := folder.path_join(title+"·改前改后.png")
			paired.save_png(result)
			print("对比 ",result)
