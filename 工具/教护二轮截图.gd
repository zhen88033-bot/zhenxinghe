extends SceneTree
## 实拍两轮同视角对比。请把本脚本放进第一轮 db9cf28 的独立临时 worktree，
## 在第一轮运行 -- 前 绝对输出目录；在第二轮分支运行 -- 后 同一输出目录。
## 两次均设 DREAM_TEST=1、隔离存档、--windowed --resolution 1280x720。
## 两边真实截图均存在后，--headless --script 脚本 -- 拼图 同一目录。
const FONT := preload("res://资源/字体.tres")
const VIEWS := ["课堂全景","讲台细节","体检全景","仪表细节"]

func _initialize() -> void: run.call_deferred()

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if OS.get_environment("DREAM_TEST")!="1" or args.size()!=2:
		push_error("需要 DREAM_TEST=1；参数为 前/后/拼图 与同一个绝对输出目录")
		quit(2)
		return
	var tag:=args[0]
	var out:=args[1]
	if not out.is_absolute_path():
		push_error("必须使用同一个绝对输出目录")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(out)
	if tag=="拼图":
		combine(out)
		return
	if DisplayServer.get_name()=="headless" or not tag in ["前","后"]:
		push_error("截图需要真实窗口，不能使用 dummy 渲染")
		quit(2)
		return
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	seed(7)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	for i in 8: await physics_frame
	var ui=current_scene.get_node("界面")
	var w=ui.travel
	w.day_night.running=false
	w.day_night.date=20850
	w.day_night.hour=10.2
	w.arrange(true)
	var p=w.player
	p.life.data.enabled=true
	p.set_physics_process(false)
	var cam:=Camera3D.new()
	current_scene.add_child(cam)
	cam.current=true
	ui.hide()
	var overlay:=CanvasLayer.new()
	overlay.layer=50
	current_scene.add_child(overlay)
	var bar:=ColorRect.new()
	bar.color=Color("233d3b")
	bar.position=Vector2(16,16)
	bar.size=Vector2(300,48)
	overlay.add_child(bar)
	var title:=Label.new()
	title.position=Vector2(12,7)
	title.add_theme_font_override("font",FONT)
	title.add_theme_font_size_override("font_size",23)
	bar.add_child(title)
	var saved:=0
	for u in w.city.units:
		if not u.name in ["星河小学教学助理","附属医院护理助理"]: continue
		var views: Array
		if u.care:
			views=[[Vector3(.65,1.70,-2.2),Vector3(-1.35,1.25,-4.5),VIEWS[2]],[Vector3(-.85,1.47,-4.14),Vector3(-1.92,.92,-3.5),VIEWS[3]]]
		else:
			views=[[Vector3(3.75,1.73,-1.2),Vector3(-3.85,1.45,-5.9),VIEWS[0]],[Vector3(-1.25,1.70,-4.0),Vector3(-3.68,1.13,-5.9),VIEWS[1]]]
		var first: Array=views[0]
		p.global_position=u.to_global(first[0])
		w._surround(true)
		cam.look_at_from_position(u.to_global(first[0]),u.to_global(first[1]))
		for i in 35: await RenderingServer.frame_post_draw
		u.post._try()
		if u.post.piece==null:
			push_error("未进入工作站，无法实拍 "+String(u.name))
			quit(3)
			return
		var piece=u.post.piece
		# 与真实 E 共用实体交互和计时逻辑：拍教学板书完成、护理两项读取完成的状态。
		# 第一轮和第二轮都使用同样的工作步骤，不用直接设置画面结果。
		for _step in (3 if u.care else 2):
			var target:Node3D=u.pieces[piece.expected()]
			target.use()
			p.target=target
			p.touch_keys[KEY_E]=1.0
			piece.tick(2.3)
			p.touch_keys.erase(KEY_E)
		for v in views:
			title.text="改"+tag+" · "+v[2]
			p.global_position=u.to_global(v[0])
			w._surround(true)
			cam.look_at_from_position(u.to_global(v[0]),u.to_global(v[1]))
			for i in 25: await RenderingServer.frame_post_draw
			var im:=root.get_texture().get_image()
			if im.get_width()!=1280 or im.get_height()!=720:
				push_error("窗口必须是1280×720")
				quit(3)
				return
			var err:=im.save_png(out.path_join(v[2]+"-改"+tag+".png"))
			if err!=OK:
				push_error("保存实拍失败")
				quit(3)
				return
			saved+=1
		u.post.reset()
	quit(0 if saved==4 else 3)

func combine(out: String) -> void:
	for view in VIEWS:
		var before:=Image.load_from_file(out.path_join(view+"-改前.png"))
		var after:=Image.load_from_file(out.path_join(view+"-改后.png"))
		if before==null or after==null or before.get_size()!=Vector2i(1280,720) or after.get_size()!=Vector2i(1280,720):
			push_error("缺少同尺寸真实截图："+view)
			quit(4)
			return
		before.convert(Image.FORMAT_RGBA8)
		after.convert(Image.FORMAT_RGBA8)
		var both:=Image.create(2560,720,false,Image.FORMAT_RGBA8)
		both.blit_rect(before,Rect2i(Vector2i.ZERO,before.get_size()),Vector2i.ZERO)
		both.blit_rect(after,Rect2i(Vector2i.ZERO,after.get_size()),Vector2i(1280,0))
		if both.save_png(out.path_join(view+"-对比.png"))!=OK:
			push_error("对比图保存失败")
			quit(4)
			return
	quit()
