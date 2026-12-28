extends SceneTree
## A 农林牧渔协作实拍：实际运行的工友、玩家物资交接、田间搬筐和喂鱼。
const OUT := "res://.godot/农场班组/"
var f
var p: Player
var travel: Travel
var ui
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

func put(a,at: Vector3) -> void:
	p.velocity = Vector3.ZERO
	p.global_position = a.to_global(at)
	await frames(10)

func shot(title: String,with_ui: bool=false,n: int=14) -> void:
	ui.visible = with_ui
	for i in n: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(OUT+title+".jpg",0.93)
	print("截图 ",title)

func aim(at: Vector3) -> void:
	var d := (at-p.eye()).normalized()
	p.look_to(atan2(-d.x,-d.z),asin(d.y))

func prepare(key: String) -> Dictionary:
	var s: Dictionary = f.cooperation.sites[key]
	await put(s.area,s.home+Vector3(2,0.1,2))
	await until(func(): return s.worker.actor!=null,20)
	f.cooperation.pause(key)
	var r: Dictionary = f.cooperation.record(key)
	r.ready = 0
	r.delivered = 0
	r.done = 0
	r.auto = 0
	return s

func handoff(s: Dictionary) -> void:
	await put(s.area,s.data.src+Vector3(0,0.1,1.45))
	f.cooperation._take(s.key)
	await put(s.area,s.data.drop+Vector3(0.85,0.1,1.45))
	f.cooperation._deliver(s.key)
	await put(s.area,s.home+Vector3(2,0.1,2))

func run() -> void:
	if DisplayServer.get_name()=="headless" or not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		quit(2)
		return
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await frames(3)
	ui = current_scene.get_node("界面")
	travel = ui.travel
	p = travel.player
	f = current_scene.get_node("农场")
	ui.day_night.running = false
	p.life.data.enabled = false
	ui.day_night.set_season(1)
	ui.day_night.hour = 10.0
	f.book().last = f.now()
	current_scene.add_child(cam)
	cam.far = 9000
	await frames(8)
	f.today()["草"] = 0
	var s := await prepare("羊圈")
	await put(s.area,s.data.src+Vector3(0,0.1,1.45))
	f.cooperation._take(s.key)
	await put(s.area,s.data.drop+Vector3(0.85,0.1,1.45))
	p.cam.current = true
	aim(s.area.to_global(s.data.drop+Vector3(0,0.35,0)))
	await shot("玩家交接草捆",true,75)
	f.cooperation._deliver(s.key)
	await put(s.area,s.home+Vector3(2,0.1,2))
	var got := await until(func(): return s.carrying and s.mode=="接力",45)
	if got:
		cam.current = true
		var at: Vector3 = s.worker.at
		cam.look_at_from_position(s.area.to_global(at+Vector3(2.5,1.75,1.7)),s.area.to_global(at+Vector3(0,0.95,0)))
		await shot("工友实际搬草")
	f.today()["喂"] = 0
	s = await prepare("鱼塘")
	await handoff(s)
	got = await until(func(): return f.cooperation.record("鱼塘").done>0,80)
	if got:
		cam.current = true
		var at: Vector3 = s.worker.at
		cam.look_at_from_position(s.area.to_global(at+Vector3(3.7,1.9,2.5)),s.area.to_global(at+Vector3(-0.7,0.4,0.5)))
		await shot("工友在塘口喂鱼")
	ui.day_night.set_season(2)
	ui.day_night.hour = 10.0
	f.book().last = f.now()
	await frames(8)
	var field = f.areas["大田"]
	await put(field,Vector3(-3,0.1,6))
	await until(func(): return field.crew.all(func(q): return q.actor!=null),20)
	field.reset_crew()
	var ledger: Dictionary = field.field()
	ledger.crew = 1.0
	var cell: Array = field.next_cell(ledger)
	if cell.is_empty():
		var data: PackedByteArray = ledger["玉米"]
		data[0] = 0
		ledger["玉米"] = data
		field.draw("玉米",0,0)
		cell = field.next_cell(ledger)
	if cell.size()==2:
		var pos: Vector3 = field.middle(cell[0],cell[1])
		field.crew[0].at = pos+Vector3(0.8,0,1.0)
		field.crew[1].at = Vector3(10,0.03,5)
		if await until(func(): return field.orders[0].stage=="干活",30):
			cam.current = true
			var at: Vector3 = field.crew[0].at
			cam.look_at_from_position(field.to_global(at+Vector3(2.6,1.8,2.1)),field.to_global(at+Vector3(0,0.75,0)))
			await shot("工友认领具体田片")
		if await until(func(): return field.orders[0].stage=="送拖斗",10):
			var at: Vector3 = field.crew[0].at
			cam.look_at_from_position(field.to_global(at+Vector3(2.5,1.85,1.5)),field.to_global(at+Vector3(0,0.9,0)))
			await shot("秋收工友抱篓入库")
	quit()
