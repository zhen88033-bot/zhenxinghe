extends SceneTree
## B采矿业实体协作实际画面：安全样件工位，原工地可自由进入，非现实采矿控制。
const Book := preload("res://脚本/矿区班组账.gd")
const OUT := "res://.godot/采矿班组/"
var ui
var p: Player
var travel: Travel
var cam := Camera3D.new()

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func frames(n: int) -> void:
	for i in n: await physics_frame
func until(done: Callable,seconds: float) -> bool:
	for i in int(seconds*60):
		if done.call(): return true
		await physics_frame
	return done.call()
func aim(at: Vector3) -> void:
	var d := (at-p.eye()).normalized()
	p.look_to(atan2(-d.x,-d.z),asin(d.y))
func put(u: Node3D,at: Vector3) -> void:
	p.velocity = Vector3.ZERO
	p.global_position = u.to_global(at)
	travel._bound()
	await frames(12)
func shot(title: String,n := 24) -> void:
	for i in n: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(OUT+title+".jpg",0.94)
	print("截图 ",title)

func prepare(u: Node3D,hour := 10.2):
	ui.day_night.hour = hour
	travel._rebase(travel._base_for(u.position))
	var c = u.mine_crew
	await put(u,c.home()+Vector3(-1.2,0.25,1.25))
	await frames(50)
	await until(func(): return c.safe_now(),25)
	c.reset()
	await frames(2)
	var r: Dictionary = c.row()
	r.clear()
	r.merge(Book.fresh(ui.day_night.date))
	c.time = 0.1
	return c

func run() -> void:
	if DisplayServer.get_name()=="headless" or not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		quit(2)
		return
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	ui = current_scene.get_node("界面")
	travel = ui.travel
	p = travel.player
	ui.day_night.running = false
	ui.day_night.date = DayNight.day_of(2026,6,12)
	ui.day_night.preview = 2
	ui.day_night.hour = 10.2
	travel.arrange(true)
	p.life.data.enabled = false
	p.can_drive = true
	p.life.data.cash = 200
	current_scene.add_child(cam)
	cam.far = 6000
	cam.fov = 65
	var sites := {"B2":travel.city.coal}
	for u in travel.city.units:
		if u.name=="苍岚山石料场": sites["B1"] = u
		var code: String = u.get_meta("行业编号","")
		if code in Book.SITES: sites[code] = u
	ui.hide()
	cam.current = true
	for key in ["B1","B2","B7"]:
		var u: Node3D = sites[key]
		var c = await prepare(u,16.75 if key=="B7" else 10.2)
		if await until(func(): return c.phase=="核对记录" and c.inspected_model.visible,35):
			cam.look_at_from_position(u.to_global(c.anchor+Vector3(-2.65,2.15,0.3)),u.to_global(c.check_at()+Vector3(0,0.9,-0.30)))
			await shot(key+"-工友放样复核")
		if key=="B7":
			if await until(func(): return c.mode=="归档" and c.carrying and c.phase=="送档案盒",45):
				var at: Vector3 = c.worker.at
				cam.look_at_from_position(u.to_global(at+Vector3(-2.3,1.8,-1.6)),u.to_global(at+Vector3(0,0.9,0)))
				await shot("B7-工友自主归档")
	# 玩家亲自去公共交接台取样、在复核台核对，到正确的分类档案盒。
	var u: Node3D = sites["B4"]
	var c = await prepare(u)
	if not await until(func(): return c.row().ready.size()>0,35):
		quit(1)
		return
	await put(u,c.ready_at(0)+Vector3(0.15,0.25,0.99))
	c._pick(0)
	if not c.carry.held:
		quit(1)
		return
	await put(u,c.check_at()+Vector3(0.12,0.25,-1.0))
	p.cam.current = true
	ui.show()
	aim(u.to_global(c.check_at()+Vector3.UP*1.06))
	c._check()
	await shot("B4-玩家核对批次",75)
	var review: bool = Book.needs_review(c.code,c.held_day,c.held_id)
	await put(u,c.tray_at(review)+Vector3(0.12,0.25,-1.03))
	aim(u.to_global(c.tray_at(review)+Vector3.UP*1.0))
	await shot("B4-玩家实体分类交接",45)
	c._deliver(review)
	quit()
