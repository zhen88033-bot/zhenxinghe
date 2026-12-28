extends SceneTree
## 第六轮新玩法的可复拍记录：真实运行场景中的 NPC 搬箱、交接批号、生产记录。
## DREAM_TEST=1，--windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/制造业班组实拍.gd
const Hall := preload("res://脚本/厂房内景.gd")
const Art := preload("res://脚本/制造业美术.gd")
const OUT := "res://.godot/制造六轮/"
var p: Player
var ui
var travel: Travel
var unit

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func frames(n: int) -> void:
	for i in n: await physics_frame

func aim(at: Vector3) -> void:
	var d: Vector3 = (unit.to_global(at)-p.eye()).normalized()
	p.look_to(atan2(-d.x,-d.z),asin(d.y))

func shot(title: String,at: Vector3,look: Vector3) -> void:
	p.set_flying(false)
	for i in 16:
		p.velocity = Vector3.ZERO
		p.global_position = unit.to_global(at)-Vector3.UP*p._cam_y
		aim(look)
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(OUT+title+".jpg",0.94)
	print("截图 ",title)

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	ui = current_scene.get_node("界面")
	p = ui.player
	travel = ui.travel
	ui.day_night.running = false
	ui.day_night.date = DayNight.day_of(2026,9,14)
	ui.day_night.hour = 10.5
	ui.day_night.climate = Vector4.ZERO
	travel.arrange(true)
	p.life.data.enabled = false
	unit = travel.city.units.filter(func(u): return u.name=="水岸乳品厂")[0]
	p.global_position = unit.to_global(Vector3(0,Hall.F,-9))
	await frames(90)
	unit.finish_now()
	var c = unit.crew
	c.setup()
	for i in unit.workers.size(): unit.workers[i][0].position = unit.workers[i][1]
	c.boxes = 3
	p.global_position = unit.to_global(Vector3(3.0,Hall.F,-35))
	var carrying := false
	for i in 60*30:
		await physics_frame
		if c.npc_box>0 and unit.workers[3][0].position.z<-34.0 and c.crew[3].held:
			carrying = true
			break
	if not carrying:
		push_error("没等到装箱工搬货")
		quit(1)
		return
	var at: Vector3 = unit.workers[3][0].position
	await shot("工友实际抱箱",at+Vector3(-2.1,1.75,1.2),at+Vector3(0,1.0,0))
	var post = unit.post
	post.row(true).on = true
	post.row(true).last = post.today()
	post.locker()
	if post.piece: post._put_down()
	c.boxes = 2
	unit.stack = 0
	unit._fill(unit.pallet,0)
	var job = unit._make("交接")
	post._start(job)
	p.global_position = unit.to_global(Vector3(6.9,Hall.F,-31.9))
	await frames(8)
	await shot("接过已封箱成品",Vector3(7.0,1.76,-31.9),Hall.OUTLET+Vector3(0,0.25,0))
	p.global_position = unit.to_global(Vector3(6.9,Hall.F,-31.9))
	job.lift(job.carton)
	p.global_position = unit.to_global(Vector3(-3.8,Hall.F,-45.2))
	await frames(8)
	job._check()
	await shot("交接核对批号",Vector3(-3.8,1.78,-45.2),Art.CHECK+Vector3(0,0.44,0))
	post._put_down()
	post.leave()
	await frames(42)
	await shot("班组生产记录",Vector3(16.1,1.85,-23.15),Vector3(16.1,2.08,-25.84))
	quit(0)
