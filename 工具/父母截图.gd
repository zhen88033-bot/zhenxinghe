extends SceneTree
## 给爸妈拍照，存到 .godot/父母截图/。要开窗口渲染，不能加 --headless；不锁鼠标、不开全屏。
## 用法（APPDATA 指向 .godot/test/ 下的空目录，不碰真存档；DREAM_TEST=1）：
## Godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/父母截图.gd -- 家里/0/2
## 「家里/第几份/共几份」：每种家庭投胎一次，在自家客厅里拍爸妈。
## 「名册」：每种职业各一个，排在一起拍正面；「近看」：拍几张脸和侧背面。
## 「抱孩子」：抱着看城市、逗着叫人、扶着学走路，再拍两个说话时的动作。
## 末尾再写一个词当文件名前缀，例如 改前。
const Story := preload("res://脚本/人生档案.gd")
const Place := preload("res://脚本/落户.gd")
const Actor := preload("res://脚本/旅人.gd")
const LOOKS := "res://脚本/父母造型.gd"
var prefix := ""

func _initialize() -> void:
	OS.set_environment("DREAM_TEST", "1")
	run.call_deferred()

func shot(title: String) -> void:
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://.godot/父母截图")
	root.get_texture().get_image().save_png("res://.godot/父母截图/%s%s.png" % [prefix, title])

func run() -> void:
	var want := OS.get_cmdline_user_args()
	if want.size() > 1: prefix = want[1] + "·"
	var what: String = want[0] if want else "名册"
	if what == "抱孩子": await cradle()
	elif what.begins_with("家里"):
		await homes(int(what.get_slice("/", 1)), maxi(1, int(what.get_slice("/", 2))) if what.contains("/") else 1)
	else:
		await studio(what)
	quit()

# ───────── 自家客厅 ─────────

func cradle() -> void:
	if not OS.get_user_data_dir().replace("\\", "/").contains("/.godot/test/"): return
	change_scene_to_file("res://场景/主场景.tscn")
	for i in 30: await physics_frame
	var ui = current_scene.get_node("界面")
	var life = ui.life_story
	var world: Travel = ui.travel
	world.day_night.hour = 11.0
	await world.go(true, world.city.get_node("进城的地方"))
	var st := Story.born(7, world.day_night.date)
	for i in 3000:
		st = Story.born(i, world.day_night.date)
		if st.mjob == "商场导购" and Story.family_of(st) == "工薪双职工": break
	st.born = world.day_night.date - 400
	st.last = world.day_night.date - 1
	st.home = Place.pick(world.city, st)
	ui.player.life.data.story = st
	life.hospital.dress(st)
	life._restored()
	await world.go(true, world.birth_home.entry)
	for i in 30: await physics_frame
	life.childhood.begin("妈妈")
	for scene in ["看城市", "叫人", "学走路"]:
		life.childhood.switch_to(scene)
		for i in 100: await process_frame
		await shot("抱孩子·" + scene)
	life.childhood.finish()
	life.close()
	for i in 20: await physics_frame
	ui.hide()
	for what in ["数落", "欢呼", "叹气"]:
		life.home_scenes.gesture(what, 1 if what == "数落" else 0)
		for i in 40: await process_frame
		await shot("动作·" + what)

## 每种家庭找一个爸妈都在家的投胎；留守的拍孩子上初中、爸妈回来以后
func homes(part: int, of: int) -> void:
	if not OS.get_user_data_dir().replace("\\", "/").contains("/.godot/test/"):
		print("请把 APPDATA 指向 .godot/test/ 再跑")
		return
	change_scene_to_file("res://场景/主场景.tscn")
	for i in 30: await physics_frame
	var ui = current_scene.get_node("界面")
	var life = ui.life_story
	var world: Travel = ui.travel
	world.day_night.hour = 11.0
	await world.go(true, world.city.get_node("进城的地方"))
	var kinds: Array = Story.FAMILIES.keys()
	for n in kinds.size():
		if n % of != part: continue
		var st := Story.born(n * 1000 + 7, world.day_night.date)
		for i in range(n * 1000, n * 1000 + 3000):
			st = Story.born(i, world.day_night.date)
			if Story.family_of(st) == kinds[n]: break
		st.born = world.day_night.date - int(8 * 365.25)
		st.last = world.day_night.date - 1
		if kinds[n] == "留守": st.away = [false, false]
		st.home = Place.pick(world.city, st)
		ui.player.life.data.story = st
		for f in life.family: f.queue_free()
		life.family.clear()
		life._restored()
		var room := world.birth_home
		await world.go(true, room.entry)
		for i in 30: await physics_frame
		var cam := Camera3D.new()
		room.add_child(cam)
		cam.fov = 44
		cam.position = Vector3(0, 1.4, 4.35)
		cam.look_at(room.to_global(Vector3(0, .98, 1.8)))
		cam.make_current()
		ui.hide()
		await shot("家里·%s" % kinds[n])
		print(kinds[n], "　", st.fjob, "　", st.mjob, "　家境 ", st.wealth, "　性子 ", Place.traits_of(st))
		ui.show()
		ui.player.cam.make_current()
		cam.queue_free()

# ───────── 影棚 ─────────

func _stage(size: float, at: Vector3, focus: Vector3) -> Camera3D:
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = size
	camera.position = at
	camera.look_at(focus)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("cfdfeb")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = .62
	camera.environment = env
	var light := DirectionalLight3D.new()
	root.add_child(light)
	light.rotation = Vector3(-.7, -2.55, 0)
	light.light_energy = 1.2
	light.shadow_enabled = true
	return camera

func _person(who: int, job: String, wealth: int, trait_no: int, seed_no: int, at: Vector3, yaw := 0.0) -> Node3D:
	var a := Actor.new()
	if ResourceLoader.exists(LOOKS):
		a.set("look", load(LOOKS).look(who, job, wealth, trait_no, 32, seed_no))
	else:
		a.gear = false
		a.long_hair = who == 1
		a.coat = [Color("4b5a6e"), Color("b0565a")][who]
		a.hair = [Color("2b2326"), Color("3a2722")][who]
	root.add_child(a)
	a.position = at
	a.pose(yaw, 0, 0, false, false)
	a.expression(1)
	a.head.rotation = Vector3.ZERO
	var label := Label3D.new()
	label.font = load("res://资源/字体.tres")
	label.text = job
	label.font_size = 48
	label.pixel_size = .0021
	label.modulate = Color("23324f")
	label.outline_size = 0
	label.rotation.y = PI
	label.position = at + Vector3(0, -.12, -.3)
	root.add_child(label)
	return a

func studio(what: String) -> void:
	var cam := _stage(4.7, Vector3(0, 0, -12), Vector3.ZERO)
	for who in 2:
		var jobs := []
		for f in Story.FAMILIES.values():
			for j in f[["dad", "mom"][who]]:
				if not j in jobs: jobs.append(j)
		if what == "近看": jobs = [["公务员", "建筑工人", "煤矿", "医生"], ["护士", "菜市场摊贩", "律师", "在家照顾你"]][who]
		var per := 4 if what == "近看" else 9
		for sheet in ceili(jobs.size() / float(per * 2)) if what != "近看" else 1:
			var made := []
			for i in range(sheet * per * 2, mini(jobs.size(), (sheet + 1) * per * 2)):
				var k: int = i - sheet * per * 2
				var wealth: int = 1
				for f in Story.FAMILIES.values():
					if jobs[i] in f[["dad", "mom"][who]]: wealth = f.wealth[-1]
				var x := (per - 1) * .5 - k % per
				made.append(_person(who, jobs[i], wealth, k % 4, i * 7 + who, Vector3(x * (.88 if what != "近看" else .78), .3 - (k / per) * 2.3, 0)))
			var who_name: String = ["爸爸", "妈妈"][who]
			if what == "近看":
				cam.size = 1.0
				for turn in 3:
					cam.size = [.72, 2.1, 2.1][turn]
					for i in made.size():
						made[i].visible = turn > 0 or i < 4
						made[i].rotation.y = [0.35, PI / 2, PI - .4][turn]
					if turn == 0:
						for i in made.size(): made[i].position.x = (1.5 - i) * .32
						for i in made.size(): made[i].arms[0].visible = false
					cam.position.y = .3 + [1.55, .95, .95][turn]
					if turn == 1:
						for i in made.size():
							made[i].position.x = (1.5 - i) * .8
							made[i].arms[0].visible = true
					await shot("近看·%s%d" % [who_name, turn])
			else:
				cam.position.y = -.05
				await shot("名册·%s%d" % [who_name, sheet])
			for a in made: a.free()
			for n in root.get_children():
				if n is Label3D: n.free()
