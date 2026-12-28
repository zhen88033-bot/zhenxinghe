extends SceneTree
## 供货农业实体实拍，实际世界NPC作业及真实发运阶段，窗口无焦点。
## DREAM_TEST=1，APPDATA=.godot/test/…，--windowed --resolution 1280x720
const Book := preload("res://脚本/农场账.gd")
var f
var p: Player
var travel: Travel
var ui
var cam := Camera3D.new()
var bad := 0
func _initialize()->void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()
func frames(n: int)->void:
	for i in n: await physics_frame
func until(done: Callable,max_frames: int)->bool:
	for i in max_frames:
		if done.call(): return true
		await physics_frame
	return false
func near(a, at: Vector3, hour: float)->void:
	travel.day_night.hour = hour
	p.global_position = a.to_global(at)
	f.book().last = f.now()
	await frames(5)
	await until(func(): return a.people.all(func(q): return q.actor!=null),900)
func shot(a, at: Vector3, to: Vector3, title: String)->void:
	cam.look_at_from_position(a.to_global(at),a.to_global(to))
	for i in 25: await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var err := image.save_jpg("res://.godot/农业供货实拍/"+title+".jpg",0.95)
	print(title," 保存 ",err)
	if err!=OK: bad+=1
func run()->void:
	if DisplayServer.get_name()=="headless" or not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		print("需隔离 APPDATA、实际窗口");quit(2);return
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	seed(7)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.godot/农业供货实拍/"))
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await frames(4)
	ui=current_scene.get_node("界面")
	travel=ui.travel
	p=travel.player
	f=current_scene.get_node("农场")
	ui.day_night.running=false
	p.life.data.enabled=true
	ui.hide()
	current_scene.add_child(cam)
	cam.far=9000
	cam.current=true
	p.set_physics_process(false)
	Engine.time_scale=4.0
	var green = f.areas["大棚"]
	var veg_before := Book.Supply.available(p.life,"farm_veg","veg")
	var cash_before: int = p.life.data.cash
	await near(green,Vector3(9,0.1,2),14.2)
	var harvesting := await until(func(): return green._npc_pick.size()>=2,3600)
	if harvesting:
		Engine.time_scale=1.0
		var at: Vector3=green.boss.at
		await shot(green,at+Vector3(2.2,1.6,2),at+Vector3(0,1,0),"01 段姨摘红果并抱筐")
		Engine.time_scale=4.0
	else: bad+=1;print("未见工友采摘")
	var done := await until(func(): return green.today().get("工友果箱",false),3600)
	if not done or Book.Supply.available(p.life,"farm_veg","veg")<=veg_before or p.life.data.cash!=cash_before: bad+=1;print("工友果箱未真实入账或误发玩家现金")
	var sheep = f.areas["羊圈"]
	var wool_before := Book.Supply.available(p.life,"farm_wool","wool")
	travel.day_night.set_season(0)
	await near(sheep,Vector3(9,0.1,4),14.3)
	var shearing := await until(func(): return sheep._crew_shear_time>0.7,3600)
	if shearing:
		Engine.time_scale=1.0
		var at: Vector3=sheep.boss.at
		await shot(sheep,at+Vector3(3.4,2.0,3.1),at+Vector3(0,0.7,0),"02 石大爷春季抓绒")
		Engine.time_scale=4.0
	else: bad+=1;print("未见抓绒")
	if not await until(func(): return Book.Supply.available(p.life,"farm_wool","wool")>wool_before,3600): bad+=1;print("工友抓绒未入账")
	var pond = f.areas["鱼塘"]
	var fish_before := Book.Supply.available(p.life,"farm_fish","fish")
	await near(pond,Vector3(24,0.1,-13),15.0)
	var netting := await until(func(): return pond.net=="工友拉网" and pond._pull>0,4800)
	if netting:
		Engine.time_scale=1.0
		await shot(pond,Vector3(25,7.6,-15),Vector3(3,0.5,2),"03 工友实际沿塘拉网")
		Engine.time_scale=4.0
	else: bad+=1;print("未见工友拉网")
	var loaded := await until(func(): return pond.net=="工友入桶",4800)
	if loaded:
		Engine.time_scale=1.0
		var mate = f.cooperation.sites["鱼塘"].worker
		var at: Vector3=mate.at
		await shot(pond,at+Vector3(4.8,2.4,-3.7),at+Vector3(0,0.9,0),"04 搬鲜鱼去暂养桶")
		Engine.time_scale=4.0
	else: bad+=1;print("未见鲜鱼搬运")
	if not await until(func(): return pond.today().get("活鱼入桶",false),3600) or Book.Supply.available(p.life,"farm_fish","fish")!=fish_before+8: bad+=1;print("NPC八条未真实入桶")
	var cow = f.areas["牧场"]
	travel.day_night.date+=1
	f.book().milk.last=travel.day_night.date*2-1
	await near(cow,Vector3(23,0.1,-6),10.1)
	var parked := await until(func(): return cow.truck.state=="停",4800)
	if parked:
		Engine.time_scale=1.0
		await shot(cow,Vector3(22.5,2.9,-1.0),Vector3(14.7,0.8,-6.5),"05 真实奶罐车与集奶")
	else: bad+=1;print("未见奶车")
	print("农业供货实拍失败数 ",bad)
	quit(bad)
