extends SceneTree
## 苍岚山石料场和枕钢热电厂煤场的实拍。要开窗口渲染，不能加 --headless：
##   DREAM_TEST=1 godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/石料场截图.gd -- [机位名 …]
## 图存到 .godot/采矿/。坐标是场子自己的：[哪儿, 机位, 看哪, 几点]
const VIEWS := {
	"远看": ["石",Vector3(-120,70,330),Vector3(0,10,-20),10.5],
	"俯瞰": ["石",Vector3(-40,48,85),Vector3(4,0,-8),10.5],
	"大门": ["石",Vector3(-2,2.2,76),Vector3(5,3.4,50),10.5],
	"后墙": ["石",Vector3(-6,2,2),Vector3(-10,9,-52),10.5],
	"破碎机": ["石",Vector3(14,3,14),Vector3(38,4,-14),10.5],
	"磅房": ["石",Vector3(2,2.2,44),Vector3(13,2.2,34),10.5],
	"磅房里": ["石",Vector3(14.6,1.8,37.4),Vector3(17.4,1.0,33.6),10.5],
	"装载机": ["石",Vector3(-20,2.6,20),Vector3(-29,1.4,12),10.5],
	"夜里": ["石",Vector3(-6,3,56),Vector3(12,2,30),18.2],
	"公路": ["石",Vector3(-60,14,190),Vector3(20,2,110),10.5],
	"公路往东": ["石",Vector3(140,14,150),Vector3(320,2,150),10.5],
	"煤场俯瞰": ["煤",Vector3(75,52,70),Vector3(-6,4,-6),10.5],
	"煤场大门": ["煤",Vector3(4,2.2,66),Vector3(-4,5,20),10.5],
	"煤堆": ["煤",Vector3(-6,2.2,2),Vector3(16,4,-30),10.5],
	"运煤列车": ["煤",Vector3(40,9.0,-52),Vector3(-6,3.0,-76),10.0],
	"验车": ["煤",Vector3(14,1.9,-68),Vector3(2,1.4,-74),10.0],
	"抓斗": ["煤",Vector3(4,1.8,-62),Vector3(-16,6,-72),10.0],
	"推土机": ["煤",Vector3(-22,2.0,-14),Vector3(-26,1.4,-22),10.5],
	"煤场夜里": ["煤",Vector3(-6,2.2,36),Vector3(10,8,-20),21.5],
	"石子仓": ["东",Vector3(-7,2.4,-2.2),Vector3(-21,1.0,-7.5),10.5],
	"煤多煤少": ["煤",Vector3(-6,3.2,6),Vector3(16,4,-30),10.5],
	"电厂冒汽": ["煤",Vector3(-12,60,-190),Vector3(-12,62,0),10.5],
	"电厂远看": ["煤",Vector3(-150,14,-260),Vector3(-6,42,0),17.0],
}
var p: Player
var travel: Travel
var ui
var unit
var coal
var post

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func shot(title: String, n := 14) -> void:
	for i in n: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("res://.godot/采矿/"+title+".jpg",0.9)

func frames(n: int) -> void:
	for i in n: await physics_frame

func aim(at: Vector3) -> void:
	var v := (at-p.eye()).normalized()
	p.look_to(atan2(-v.x,-v.z),asin(v.y))

func run() -> void:
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.godot/采矿/"))
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	ui = current_scene.get_node("界面")
	travel = ui.travel
	p = travel.player
	ui.day_night.running = false
	travel.arrange(true)
	ui.day_night.set_season(1)
	ui.day_night.climate = Vector4.ZERO
	p.life.data.enabled = false
	unit = travel.city.units.filter(func(u): return u.name=="苍岚山石料场")[0]
	coal = travel.city.get("coal")
	post = unit.post
	var last := ""
	for title in VIEWS:
		if not args.is_empty() and not title in args: continue
		var v: Array = VIEWS[title]
		var home: Node3D = {"石":unit,"煤":coal,"东":travel.city.gravel}[v[0]]
		if home==null: continue
		ui.day_night.hour = v[3]
		p.set_flying(true)
		p.global_position = home.to_global(v[1])-Vector3.UP*p._cam_y
		p.velocity = Vector3.ZERO
		await frames(500 if last!=v[0] else 50)
		p.global_position = home.to_global(v[1])-Vector3.UP*p._cam_y
		last = v[0]
		await frames(3)
		aim(home.to_global(v[2]))
		await frames(4)
		await shot(title)
	for title in ["洒水","过磅","装车","倒料","拉警戒","放炮","煤场搭话","卸石子","敲车轮","推煤","冒烟的煤"]:
		if not args.is_empty() and not title in args: continue
		p.set_flying(false)
		ui.day_night.hour = 10.5
		await call("_"+title)
	quit()

func on_duty() -> void:
	var r: Dictionary = post.row(true)
	r.on = true
	r.count = 8
	r.last = post.today()
	if not post.duty: post.locker()
	if post.piece: post._put_down()
	post._next = 9999

func stand(at: Vector3, look: Vector3) -> void:
	p.velocity = Vector3.ZERO
	p.global_position = unit.to_global(at)
	await frames(20)
	aim(unit.to_global(look))
	await frames(3)

func _洒水() -> void:
	await stand(Vector3(-9,0.3,8),Vector3(0,0.2,4))
	on_duty()
	post._start(unit._spray(false))
	unit._hose()
	await frames(20)
	p.touch_keys[KEY_E] = 1.0
	await frames(5)
	p.touch_keys.erase(KEY_E)
	await frames(5)
	p.touch_keys[KEY_E] = 1.0
	for i in 200:
		aim(unit.to_global(Vector3(-1+sin(i*0.04)*4,0.0,5+cos(i*0.03)*3)))
		await physics_frame
	await shot("洒水",1)
	p.third_person = true
	await frames(60)
	await shot("洒水_第三人称",1)
	p.third_person = false
	p.touch_keys.clear()
	post._put_down()

func _过磅() -> void:
	await stand(Vector3(11.0,0.3,31.2),Vector3(8,2,34))
	on_duty()
	post._start(unit._weigh(3))
	for i in 60*60:
		if unit.weighing and unit.weighing.waiting: break
		await physics_frame
	await stand(Vector3(4.4,0.3,42.5),Vector3(9.6,2.0,34))
	await shot("过磅")
	await stand(Vector3(10.9,0.3,34),Vector3(11.8,1.2,34))
	await shot("过磅_按灯")
	post._put_down()

func _drive_to(at: Vector3, yaw: float) -> void:
	unit.loader.park(Transform3D(Basis(Vector3.UP,yaw),at))

func _装车() -> void:
	await stand(Vector3(-20,0.3,14),Vector3(-28,1,12))
	on_duty()
	post._start(unit._load())
	unit.loader.use()
	await frames(60)
	_drive_to(Vector3(-15.5,0.02,-20),PI)
	unit.loader.lift = 0
	p.touch_keys[KEY_W] = 1.0
	await frames(120)
	p.touch_keys.clear()
	print("斗里 ",unit.loader.load_t," 位置 ",unit.loader.position)
	p.third_person = false
	await frames(30)
	await shot("装车_驾驶室")
	p.third_person = true
	p.look_to(p._yaw+0.9,-0.25)
	await frames(40)
	await shot("装车_铲")

func _倒料() -> void:
	for i in 60*40:
		if unit.hauls.any(func(h): return h.mine and h.body.there()): break
		await physics_frame
	unit.loader.load_t = 7.5
	unit.loader.lift = 1.0
	_drive_to(Vector3(-0.5,0.02,-21),0)
	await frames(20)
	p.touch_keys[KEY_R] = 1.0
	await frames(50)
	p.look_to(p._yaw+1.0,-0.2)
	await frames(20)
	await shot("倒料",1)
	p.touch_keys.clear()
	await frames(60)
	print("车里 ",unit.hauls.map(func(h): return h.body.load_t)," 斗尖 ",unit.to_local(unit.loader.lip()))
	unit.loader.release()
	unit.loader.park(unit.PARK)
	p.third_person = false
	post._put_down()

func _拉警戒() -> void:
	await stand(Vector3(-40,0.3,-8),Vector3(-42,1,-10))
	on_duty()
	post._start(unit._cordon())
	post.piece.post_used(0)
	post.piece.post_used(1)
	await stand(Vector3(4,0.3,-7),Vector3(-16,1.0,-10.5))
	await shot("拉警戒")

func _放炮() -> void:
	if not post.piece: await _拉警戒()
	post.piece.post_used(2)
	post.piece.post_used(3)
	unit.hiker_off()
	await stand(Vector3(-9,0.3,5),Vector3(-6,7,-50))
	post.piece.report()
	for i in 60*10:
		if post.piece.stage=="响": break
		await physics_frame
	await frames(34)
	await shot("放炮",1)
	await frames(70)
	await shot("放炮_烟",1)
	post._put_down()

func _煤场搭话() -> void:
	if coal==null: return
	p.global_position = coal.to_global(coal.INSPECT+Vector3(0,0.3,2.6))
	await frames(200)

func _卸石子() -> void:
	var g = travel.city.gravel
	p.set_flying(false)
	p.global_position = g.to_global(Vector3(-9.6,0.3,-12.0))
	p.velocity = Vector3.ZERO
	await frames(400)
	g._seen = 1
	g._arrive(27.4,true)
	g.truck.global_position = g.to_global(g.BACK[-1])
	g.truck.route(g.BACK)
	g.truck.back = true
	g.truck.along = g.truck.length()-0.5
	g.stage = "倒"
	for i in 900:
		await physics_frame
		if g.truck.tilt>0.72 and g._pour.emitting: break
	aim(g.to_global(Vector3(-17.5,1.9,-6.6)))
	await frames(10)
	print("卸料时 ",Engine.get_frames_per_second()," 帧")
	await shot("卸石子",4)

func _敲车轮() -> void:
	ui.day_night.hour = 9.3
	p.global_position = coal.to_global(Vector3(6,0.5,-68))
	await frames(300)
	coal.help.start_check()
	var q = coal.help.wheels.filter(func(w): return w[1])[0]
	var at: Vector3 = coal.to_local(q[0].global_position)
	p.global_position = coal.to_global(Vector3(at.x+1.0,0.4,at.z+1.7))
	await frames(20)
	aim(q[0].get_child(0).global_position)
	await frames(5)
	q[0].use()
	await frames(9)
	q[0].use()
	await frames(8)
	await shot("敲车轮",4)
	coal.help.drop_check("")

func _推煤() -> void:
	p.global_position = coal.to_global(Vector3(-30,0.5,-10))
	await frames(300)
	coal.help.start_push()
	var d = coal.help.dozer
	d.mount(p)
	await frames(70)
	p.touch_keys[KEY_C] = 1.0
	await frames(50)
	p.touch_keys.clear()
	p.touch_keys[KEY_W] = 1.0
	await frames(400)
	p.touch_keys.clear()
	p.look_to(d.yaw()+0.25,-0.16)
	await frames(6)
	await shot("推煤",4)
	d.release()
	coal.help.end_push()

func _冒烟的煤() -> void:
	p.global_position = coal.to_global(Vector3(-24.5,0.5,-1.5))
	await frames(100)
	coal.help.start_push()
	await frames(200)
	aim(coal.to_global(Vector3(-33,0.8,-14)))
	await frames(5)
	await shot("冒烟的煤",4)
	coal.help.end_push()
