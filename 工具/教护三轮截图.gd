extends SceneTree
## 实拍两轮同视角对比。请把本脚本放进第二轮 c7ab565 的独立临时 worktree，
## 在第二轮运行 -- 前 绝对输出目录；在第三轮分支运行 -- 后 同一输出目录。
## 两次均设 DREAM_TEST=1、隔离存档、--windowed --resolution 1280x720。
## 两边真实截图均存在后，--headless --script 脚本 -- 拼图 同一目录。
const FONT := preload("res://资源/字体.tres")
const VIEWS := ["课堂全景","讲台细节","实体答案卡","体检全景","仪表细节","虚构记录审核架","作业订正动态","模拟测量动态"]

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
			views=[[Vector3(.65,1.70,-2.2),Vector3(-1.35,1.25,-4.5),VIEWS[3]],[Vector3(-.85,1.47,-4.14),Vector3(-1.92,.92,-3.5),VIEWS[4]],[Vector3(.65,1.65,-5.45),Vector3(2.70,1.40,-6.05),VIEWS[5]]]
		else:
			views=[[Vector3(3.75,1.73,-1.2),Vector3(-3.85,1.45,-5.9),VIEWS[0]],[Vector3(-1.25,1.70,-4.0),Vector3(-3.68,1.13,-5.9),VIEWS[1]],[Vector3(-2.29,1.64,-4.42),Vector3(-3.67,1.07,-4.53),VIEWS[2]]]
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
		# 两版都使用实体 E 和计时逻辑。截图时只暂停派活器自动计时，
		# 在真实渲染窗口内固定相同的动作进度，不直接篡改画面或最终结果。
		var newer:bool=piece.has_method("step_count")
		var steps:=5 if newer else 3
		var before_action:=2 if u.care or not newer else 4
		u.post.set_physics_process(false)
		for _step in before_action: _finish_step(u,p,piece)
		var target:Node3D=u.pieces[piece.expected()]
		var world_at:Vector3=target.position
		var motion_view:Array
		if u.care: motion_view=[Vector3(-.85,1.52,-4.14),Vector3(-2.20,1.13,-3.5),VIEWS[7]]
		else: motion_view=[world_at+Vector3(-.95,.75,.50),world_at+Vector3(0,.04,0),VIEWS[6]]
		target.use()
		p.target=target
		p.touch_keys[KEY_E]=1.0
		piece.tick(.88)
		if not await _take(u,w,p,cam,title,tag,out,motion_view):
			quit(3)
			return
		saved+=1
		p.touch_keys.erase(KEY_E)
		piece.tick(.02) # 真实松手使本步进度、动态模型复位，再继续到同一校对完成状态。
		for _step in range(before_action,steps): _finish_step(u,p,piece)
		for v in views:
			if not await _take(u,w,p,cam,title,tag,out,v):
				quit(3)
				return
			saved+=1
		u.post.reset()
		u.post.set_physics_process(true)
	quit(0 if saved==8 else 3)

func _finish_step(u,p,piece) -> void:
	var target:Node3D=u.pieces[piece.expected()]
	target.use()
	p.target=target
	p.touch_keys[KEY_E]=1.0
	piece.tick(2.3)
	p.touch_keys.erase(KEY_E)

func _take(u,w,p,cam: Camera3D,title: Label,tag: String,out: String,v: Array) -> bool:
	title.text="改"+tag+" · "+v[2]
	var eye:Vector3=u.to_global(v[0])
	var aim:Vector3=u.to_global(v[1])
	var view:Vector3=(aim-eye).normalized()
	p.global_position=eye-Vector3.UP*p._cam_y
	p.look_to(atan2(-view.x,-view.z),asin(view.y))
	w._surround(true)
	cam.look_at_from_position(u.to_global(v[0]),u.to_global(v[1]))
	for i in 25:
		cam.look_at_from_position(u.to_global(v[0]),u.to_global(v[1]))
		await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	if im.get_width()!=1280 or im.get_height()!=720:
		push_error("窗口必须是1280×720")
		return false
	if im.save_png(out.path_join(v[2]+"-改"+tag+".png"))!=OK:
		push_error("保存实拍失败")
		return false
	return true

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
