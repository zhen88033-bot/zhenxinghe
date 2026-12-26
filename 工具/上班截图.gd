extends SceneTree
## 便民店、剧场实拍。要开窗口，不能加 --headless：
##   DREAM_TEST=1 APPDATA=.godot/test/… godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/上班截图.gd -- 店外 店里 理货 收银 送货 剧场外 前厅 观众厅 后台 搬景 检票 追光
## 图存到 .godot/上班/。
const OUT := "res://.godot/上班/"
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

func look(from: Vector3, to: Vector3) -> void:
	p.velocity = Vector3.ZERO
	p.global_position = unit.to_global(from)
	await frames(14)
	aim(unit.to_global(to))
	await frames(6)

func aim(to: Vector3) -> void:
	var v := (to-p.eye()).normalized()
	p.look_to(atan2(-v.x,-v.z),asin(v.y))

func go(i: int, hour: float) -> void:
	if unit and post.duty: post.leave()
	unit = travel.city.units[i]
	post = unit.post
	ui.day_night.hour = hour
	p.global_position = unit.to_global(Vector3(0,1,19))
	await frames(90)

func on_duty(kind) -> void:
	post.row(true).on = true
	post.row(true).last = post.today()
	post.changed.emit()
	if not post.duty: post.locker()
	if post.piece: post._put_down()
	post._start(unit._piece(kind))
	await frames(4)

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	ui = current_scene.get_node("界面")
	p = ui.player
	travel = ui.travel
	ui.day_night.running = false
	ui.day_night.date = DayNight.day_of(2026,10,14)
	ui.day_night.hour = 11
	travel.arrange(true)
	await frames(60)
	for title in OS.get_cmdline_user_args(): await call("_"+title)
	quit()

func _店外() -> void:
	await go(1,11)
	await look(Vector3(-5,0.2,15),Vector3(0,1.8,3))
	await shot("店_外头")
	await look(Vector3(2.6,0.2,7.4),Vector3(1.9,1.6,4.2))
	await shot("店_红纸")

func _店里() -> void:
	await go(1,11)
	await look(Vector3(0.2,0.2,3.3),Vector3(-2.6,1.0,-1.5))
	await shot("店_货架")
	await look(Vector3(-0.4,0.2,3.0),Vector3(4.6,1.0,0.0))
	await shot("店_柜台")
	await look(Vector3(1.2,0.2,-2.5),Vector3(-4.0,0.8,-3.4))
	await shot("店_库房")

func _理货() -> void:
	await go(1,11)
	unit.stock["泡面"] = 2
	unit.stock["火腿肠"] = 1
	unit._show("泡面")
	unit._show("火腿肠")
	post.row(true).on = true
	post.locker()
	if post.piece: post._put_down()
	var job = unit._piece(unit.Work.Stock)
	job.names = ["泡面","火腿肠"]
	post._start(job)
	await frames(10)
	await look(Vector3(-3.9,0.2,-2.4),unit.boxes[0].position+Vector3(0,0.2,0))
	await shot("店_纸箱")
	unit.lift(unit.boxes[0])
	await look(Vector3(-2.6,0.2,-0.3),Vector3(-2.6,0.5,-1.7))
	await shot("店_理货")

func _收银() -> void:
	await go(1,11)
	await on_duty(unit.Work.Till)
	p.global_position = unit.to_global(Vector3(3.9,0.2,-0.2))
	for i in 60*45:
		if unit.laid.size(): break
		await physics_frame
	await look(Vector3(3.9,0.2,-0.2),Vector3(3.7,1.15,1.6))
	await shot("店_收银")
	for t in unit.laid.duplicate(): unit.scan(t)
	unit._take_money()
	await frames(20)
	await shot("店_找零")

func _送货() -> void:
	await go(1,11)
	await on_duty(unit.Work.Deliver)
	await look(Vector3(2.4,0.2,2.6),unit.BAG+Vector3(0,0.1,0))
	await shot("店_袋子")
	post.piece.pick()
	var s: Vector3 = post.piece.seat
	await look(s+Vector3(1.2,0.2,4.5),s+Vector3(0,1.0,0))
	await frames(20)
	await shot("店_送货")

func _剧场外() -> void:
	await go(2,11)
	await look(Vector3(-14,0.2,33),Vector3(0,4.5,14))
	await shot("剧场_外头")
	await look(Vector3(8,0.4,18.5),Vector3(10.6,1.9,14))
	await shot("剧场_红纸")

func _前厅() -> void:
	await go(2,11)
	await look(Vector3(2.5,0.4,12.8),Vector3(-7,1.6,8.4))
	await shot("剧场_前厅")

func _观众厅() -> void:
	await go(2,11)
	unit.dress()
	unit.opened = 1.0
	await look(Vector3(-6.9,0.4,7.2),Vector3(-1,2.0,-6))
	await shot("剧场_观众厅")

func _后台() -> void:
	await go(2,11)
	unit.bring(unit.show_now()[1])
	await look(Vector3(11,0.4,7.6),Vector3(12.2,1.0,0))
	await shot("剧场_过道")
	await look(Vector3(11.5,1.3,-6),Vector3(9.8,1.8,-12))
	await shot("剧场_存景")

func _搬景() -> void:
	await go(2,11)
	await on_duty(unit.Work.Scenery)
	unit.lift(unit.sets[0])
	await look(Vector3(-2.5,1.3,-7.0),unit.MARKS[0])
	await shot("剧场_搬景")

func _检票() -> void:
	await go(2,19)
	await on_duty(unit.Work.Tickets)
	p.global_position = unit.to_global(Vector3(-6.9,0.4,7.6))
	for i in 60*30:
		if unit.line().size()>=4 and unit.head_of_line(): break
		await physics_frame
	await look(Vector3(-6.9,0.4,7.9),unit.LINE[0]+Vector3(0,1.3,0))
	await shot("剧场_检票")
	unit._look_ticket(unit.head_of_line())
	await frames(20)
	await shot("剧场_看票")

func _追光() -> void:
	await go(2,19.5)
	for i in 10:
		var g = unit.guest(i,0)
		g.w.at = g.seat
		g.state = "坐"
	await on_duty(unit.Work.Show)
	unit.opened = 1.0
	await frames(5)
	await look(unit.LAMP+Vector3(0,0.1,0.75),unit.singer.at+Vector3(0,1.2,0))
	unit._grab_lamp()
	for i in 240:
		aim(unit.to_global(unit.singer.at+Vector3(0,1.15,0)))
		await physics_frame
	await shot("剧场_追光",1)
	await look(Vector3(-7,0.4,-1.9),unit.singer.at+Vector3(0,1.2,0))
	await shot("剧场_台前",1)

func _手机() -> void:
	ui.day_night.hour = 11
	unit = null
	var spot: Node3D = travel.city.get_node("进城的地方")
	p.global_position = spot.global_position
	p.look_to(spot.global_rotation.y,0)
	await frames(120)
	ui.phone.open()
	ui.phone.press(0)
	await shot("手机_求职",12)
