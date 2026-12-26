extends SceneTree
## 环卫班实拍。要开窗口，不能加 --headless：
##   DREAM_TEST=1 APPDATA=.godot/test/… godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/环卫截图.gd -- [院子 红纸 应聘 扫街 铲 倒桶 同事 清早 雪天 手机]
## 图存到 .godot/环卫/。
const OUT := "res://.godot/环卫/"
var ui
var p: Player
var travel: Travel
var unit
var post

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func frames(n: int) -> void:
	for i in n: await physics_frame

func shot(title: String, wait := 4) -> void:
	for i in wait: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(OUT+title+".jpg",0.9)
	print("截图 ",title)

## 院子坐标：站在 from 看 to
func look(from: Vector3, to: Vector3) -> void:
	p.velocity = Vector3.ZERO
	p.global_position = unit.to_global(from)
	await frames(14)
	aim(unit.to_global(to))
	await frames(6)

func aim(to: Vector3) -> void:
	var v := (to-p.eye()).normalized()
	p.look_to(atan2(-v.x,-v.z),asin(v.y))

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	ui = current_scene.get_node("界面")
	p = ui.player
	travel = ui.travel
	unit = travel.city.sanitation
	post = unit.post
	ui.day_night.running = false
	ui.day_night.date = DayNight.day_of(2026,10,14)
	ui.day_night.hour = 9.5
	travel.arrange(true)
	p.global_position = unit.to_global(Vector3(0,1,8))
	await frames(120)
	var only := OS.get_cmdline_user_args()
	for title in only if only.size() else PackedStringArray(["院子","红纸","应聘","扫街","铲","倒桶","同事","清早","雪天"]):
		await call("_"+title)
	quit()

func _院子() -> void:
	await look(Vector3(7,0.2,21),Vector3(-1,1.6,-2))
	await shot("院子_街对面")
	await look(Vector3(5.5,0.3,8.2),Vector3(-3.5,1.0,-3))
	await shot("院子_里头")
	await look(Vector3(-4.3,0.3,-5.6),Vector3(-6.4,1.1,-9.4))
	await shot("院子_班房")

func _红纸() -> void:
	await look(Vector3(-6.3,0.2,12.3),Vector3(-6.4,1.5,9.4))
	await shot("红纸")

func _应聘() -> void:
	await look(Vector3(-2.0,0.3,3.6),unit.chief.at+Vector3(0,0.9,0))
	p.target = unit.chief.actor.get_meta("spot")
	p.target.use()
	await frames(90)
	await shot("应聘")
	ui.asks.close()

func _clock() -> void:
	post.row(true).on = true
	post.row(true).last = post.today()
	post.changed.emit()
	if not post.duty: post.locker()

func _扫街() -> void:
	_clock()
	if post.piece: post._put_down()
	var job = unit._sweep(false)
	job.twist = ""
	post._start(job)
	unit.tool.take("扫帚")
	var c: float = (job.span.x+job.span.y)/2
	p.global_position = unit.spot(job.e,job.span.x-0.4,1.6)
	await frames(8)
	aim(unit.spot(job.e,job.span.x+3.2,1.6))
	await frames(8)
	await shot("扫街_第一人称")
	for third in [false,true]:
		p.third_person = third
		p.global_position = unit.spot(job.e,job.span.x-0.4,1.6 if not third else 2.6)
		if third: p.third_person = true
		await frames(6)
		aim(unit.spot(job.e,job.span.x+5,1.6))
		if not third: aim(unit.spot(job.e,job.span.x+1.9,1.6))
		await frames(4)
		unit.tool.use()
		p.touch_keys[KEY_W] = 0.55
		p.touch_keys[KEY_E] = 1.0
		var from := p.global_position
		await frames(200)
		print("截图 走了 %.1f 米，扫了 %d 下，跟前一堆 %s，目标 %s 按着 %s"%[from.distance_to(p.global_position),unit.tool.strokes,unit.litter.heap(unit.tool.front(1.2),1.0),p.target,unit.tool._on])
		await shot("扫街_推着走"+("_第三人称" if third else ""),1)
		p.touch_keys.clear()
		await frames(30)
		if not third: aim(p.eye()+unit.tool.ahead()*1.1-Vector3.UP*1.2)
		await frames(6)
		await shot("扫街_一堆"+("_第三人称" if third else ""))
	p.third_person = false

func _铲() -> void:
	_clock()
	if not post.piece or not post.piece.get("span"):
		if post.piece: post._put_down()
		post._start(unit._sweep(false))
	var job = post.piece
	var c: Vector3 = unit.spot(job.e,(job.span.x+job.span.y)/2,1.9)
	unit.litter.spill(c,range(40).map(func(_i): return 0))
	unit.litter.pile(c)
	unit.trike.park(unit.global_transform.affine_inverse()*Transform3D(unit.global_basis,c+unit.global_basis*Vector3(3.6,0,1.6)))
	unit.tool.take("铁锹")
	p.global_position = c+unit.global_basis*Vector3(-1.0,0.1,0)
	await frames(8)
	aim(c+unit.global_basis*Vector3(0.6,0,0))
	await frames(4)
	await shot("铲_一堆")
	unit.tool.use()
	await frames(40)
	unit.trike.fill(85)
	aim(c+unit.global_basis*Vector3(1.6,0.2,0.6))
	await frames(8)
	await shot("铲_端着")
	p.third_person = true
	await frames(30)
	p.look_to(p._yaw+1.9,-0.25)
	await frames(10)
	await shot("铲_第三人称")
	p.third_person = false
	unit.tool.carried = []

func _倒桶() -> void:
	_clock()
	unit.tool.take("")
	var b = unit.bins[1]
	unit.trike.park(Transform3D(unit.BAY.basis,b.spot+Vector3(2.6,0,3.2)))
	await look(b.spot+Vector3(0.6,0.1,-2.2),b.spot+Vector3(0.4,0.7,0))
	await shot("倒桶_满桶")
	await look(b.spot+Vector3(0,0.1,-1.2),b.spot+Vector3(0,0.6,0))
	unit.grab(b)
	p.third_person = true
	await frames(50)
	await shot("倒桶_推着")
	p.third_person = false
	unit._rack()
	await look(b.spot+Vector3(-0.6,0.1,1.4),unit.trike.position+Vector3(0,1.0,-1.4))
	b.t = 0.0
	await frames(68)
	await shot("倒桶_倒",1)
	await frames(100)
	b.send_home()

func _同事() -> void:
	var m = unit.mates[1]
	m.state = "不在"
	m.goal = ""
	p.global_position = unit.to_global(Vector3(-66,0.3,12))
	await frames(200)
	var at: Vector3 = m.w.at
	await look(at+Vector3(2.6*m.dir,0.2,-1.8),at+Vector3(0,0.7,0))
	await shot("同事")

func _清早() -> void:
	post.reset()
	ui.day_night.date = DayNight.day_of(2026,11,20)
	ui.day_night.hour = 7.6
	for m in unit.mates:
		m.state = "不在"
		m.goal = ""
	unit.trike.park(unit.BAY)
	await look(Vector3(1.6,0.3,8.0),Vector3(-4.6,0.9,1.2))
	await frames(60)
	await shot("清早")

func _雪天() -> void:
	ui.day_night.date = DayNight.day_of(2027,1,15)
	ui.day_night.preview = 6
	ui.day_night.hour = 8.5
	unit.litter.patches.clear()
	await frames(60)
	_clock()
	if post.piece: post._put_down()
	var job = unit._sweep(false)
	job.twist = ""
	post._start(job)
	unit.tool.take("扫帚")
	p.global_position = unit.spot(job.e,job.span.x-0.6,1.9)
	await frames(8)
	aim(unit.spot(job.e,job.span.x+3.4,1.9))
	await frames(8)
	await shot("雪天")
	unit.tool.take("盐桶")
	unit.tool.use()
	p.touch_keys[KEY_W] = 0.6
	p.touch_keys[KEY_E] = 1.0
	await frames(120)
	p.touch_keys.clear()
	await shot("雪天_撒盐",1)

func _查() -> void:
	await look(Vector3(5.5,0.3,8.2),Vector3(-3.5,1.0,-3))
	await shot("查_1")
	for i in 200: await physics_frame
	await shot("查_2")
	aim(p.eye()+Vector3(0.3,1.0,0.3)*10)
	await shot("查_3天")
	unit.hide()
	await look(Vector3(5.5,0.3,8.2),Vector3(-3.5,1.0,-3))
	await shot("查_4藏院子")
	unit.show()
	var cam: Camera3D = root.get_camera_3d()
	print("截图 相机 ",cam.far," ",cam.cull_mask," 环境 ",cam.get_world_3d().environment, " 钟点 ",ui.day_night.hour," 天气 ",ui.day_night.weather_mode)
	for g in current_scene.find_children("*","GeometryInstance3D",true,false):
		if not g.is_visible_in_tree(): continue
		var b: AABB = g.global_transform*g.get_aabb()
		if b.size.y>14 and b.grow(3).has_point(p.global_position+Vector3.UP*4) and b.size.length()<900: print("截图 大东西 ",g.get_path()," ",b)

func _手机() -> void:
	await look(Vector3(0,0.3,8),Vector3(0,1.2,0))
	ui.phone.open()
	await shot("手机",10)
	ui.phone.press(0)
	await shot("手机_求职",12)
	ui.phone.close()

## 倒空了推回格子：远看、推着走、问班长
func _放桶() -> void:
	_clock()
	if post.piece: post._put_down()
	unit._last = ""
	for b in unit.bins:
		b.send_home()
		b.full = true
	post._start(unit.next_piece())
	unit.trike.park(Transform3D(unit.BAY.basis,Vector3(4.5,0.1,18.6)))
	var b = unit.bins[0]
	p.third_person = true
	for q in [["远",Vector3(-1.5,0.2,14.6)],["近",Vector3(-8.4,0.2,13.4)],["格子",Vector3(-14.6,0.2,14.6)]]:
		await look(q[1],b.spot+Vector3(0,0.2,0))
		if not unit.pushing: unit.grab(b)
		for k in unit.bins: k.full = false
		await frames(50)
		if q[0]=="远": post.boss_says(post.piece.step(),20)
		await frames(10)
		await shot("放桶_"+q[0])
	p.third_person = false
	unit.release()
	b.send_home()
