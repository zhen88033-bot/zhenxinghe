extends SceneTree
## 物流园、枕星驿站、货车、骑手、手机页的固定机位截图。要开窗口渲染，不能加 --headless：
##   DREAM_TEST=1 godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/物流截图.gd -- [机位名 …]
## 图存到 .godot/物流/。坐标是园里、站里自己的。[在哪, 机位, 看哪, 几点]
const VIEWS := {
	"园区大门": ["园",Vector3(16,3.2,17),Vector3(-3,3.4,-12),10.5],
	"园区俯瞰": ["园",Vector3(46,40,34),Vector3(0,0,-24),10.5],
	"装卸口": ["园",Vector3(4,3.0,-9),Vector3(-10,2.0,-27),10.5],
	"可开的货车": ["园",Vector3(17,2.2,-15),Vector3(10.5,1.2,-23),10.5],
	"分拣线": ["园",Vector3(-15.0,3.0,-35.6),Vector3(-3,0.9,-42),10.5],
	"棚里": ["园",Vector3(15.5,3.4,-38),Vector3(-6,0.9,-34),10.5],
	"调度室": ["园",Vector3(17.6,1.9,-33.2),Vector3(22,1.1,-29.5),10.5],
	"园区夜里": ["园",Vector3(-18,3.4,-3),Vector3(4,3,-27),21.0],
	"驿站": ["站",Vector3(7,2.4,12),Vector3(-0.5,1.8,0),10.5],
	"驿站俯瞰": ["站",Vector3(16,22,22),Vector3(0,0,-4),10.5],
	"驿站里": ["站",Vector3(4.2,2.1,-0.8),Vector3(-1.8,1.1,-6.5),10.5],
	"驿站背后": ["站",Vector3(-14,4,-18),Vector3(0,1.5,-4),10.5],
	"出库仪": ["站",Vector3(1.2,1.9,-4.6),Vector3(4.2,1.1,-1.6),10.5],
	"驿站夜里": ["站",Vector3(-6,2.2,12),Vector3(1,1.8,0),21.0],
}
const PLAY := ["抱快递三人称","司机推货","无人车","骑手","骑手送到","首页","网购页","外卖页","地图"]
var f
var p: Player
var travel: Travel
var ui

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func shot(title: String, n := 20) -> void:
	for i in n: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("res://.godot/物流/"+title+".jpg",0.9)

func frames(n: int) -> void:
	for i in n: await physics_frame

func aim(at: Vector3) -> void:
	var v := (at-p.eye()).normalized()
	p.look_to(atan2(-v.x,-v.z),asin(v.y))

func village(v: Vector3) -> Vector3: return travel.city.to_global(v-travel._city_at)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.godot/物流/"))
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	ui = current_scene.get_node("界面")
	travel = ui.travel
	p = travel.player
	ui.day_night.running = false
	travel.arrange(true)
	travel.day_night.set_season(1)
	travel.day_night.climate = Vector4.ZERO
	f = ui.freight
	f.auto = false
	p.life.data.enabled = true
	p.life.data.cash = 500
	for i in 4: f.Book.post(p.life.data,f.Book.GOODS.keys()[i],0)
	f.arrive()
	for i in 4: for k in 3+i: f.depot.fill(i)
	ui.hide()
	var cam := Camera3D.new()
	current_scene.add_child(cam)
	cam.far = 9000
	cam.current = true
	p.set_physics_process(false)
	for title: String in VIEWS:
		if args.size() and not title in args: continue
		var v: Array = VIEWS[title]
		var n: Node3D = f.depot if v[0]=="园" else f.post
		travel.day_night.hour = v[3]
		p.global_position = n.to_global(Vector3(v[1].x,0.2,v[1].z))
		cam.look_at_from_position(n.to_global(v[1]),n.to_global(v[2]))
		travel._surround(true)
		await shot(title,60 if title=="分拣线" else 30)
	p.cam.current = true
	p.set_physics_process(true)
	ui.show()
	travel.day_night.hour = 10.5
	for title: String in PLAY:
		if args.size() and not title in args: continue
		await play(title,cam)
	quit()

func play(title: String, cam: Camera3D) -> void:
	p.third_person = title.ends_with("三人称")
	if title=="抱快递三人称":
		p.global_position = f.post.to_global(Vector3(0,0.3,3.4))
		f.carry.take({kind="快递",title="你的快递",tag="2-1-03",q=f.book.parcels[0],scanned=true,down_words="拆开快递",down=f.unbox})
		p.look_to(f.post.global_rotation.y+0.7,-0.1)
		await frames(40)
		await shot(title)
		f.carry.clear()
		return
	if title in ["司机推货","无人车"]:
		p.global_position = f.post.to_global(Vector3(-9,0.4,3.2))
		await frames(20)
		if not f.run:
			for id in f.STREET+f.PLAZA:
				for i in f.shop(id).stock: f.shop(id).stock[i] = 1
				f.E.order_goods(p.life.data.shops,id)
			f.depart()
			await frames(30)
			f.truck.at = f.truck._routes["去"].goal-30
		if title=="司机推货":
			for i in 60*25:
				if f.run and f.run.stage=="送进门": break
				await physics_frame
			await frames(50)
			if f.run and f.run.driver:
				var w = f.run.driver
				p.global_position = village(w.at+Basis(Vector3.UP,w.yaw)*Vector3(3.4,0.2,-3.0))
				await frames(3)
				aim(village(w.at+Vector3.UP*1.1))
		else:
			for i in 60*25:
				if f.bot and f.bot.stage=="走" and f.bot.t>3: break
				await physics_frame
			await frames(150)
			if f.bot:
				p.global_position = village(f.bot.at+Basis(Vector3.UP,f.bot.yaw)*Vector3(3.0,0.2,-2.6))
				await frames(3)
				aim(village(f.bot.at+Vector3.UP*0.8))
		await shot(title,6)
		return
	if title in ["骑手","骑手送到"]:
		p.global_position = f.post.to_global(Vector3(-9,0.4,3.2))
		travel.day_night.hour = 12.2
		await frames(20)
		if not f.meal: print(f.order("热菜套餐"))
		if title=="骑手":
			await frames(200)
			var r: Node3D = f.scooter.ride
			ui.hide()
			cam.current = true
			cam.look_at_from_position(village(r.transform*Vector3(3.2,1.8,-3.6)),village(r.transform*Vector3(0,1,0)))
			p.global_position = village(r.transform*Vector3(4.5,0.3,-4.5))
			await shot(title,3)
			p.cam.current = true
			ui.show()
		else:
			for i in 60*120:
				if f.meal.is_empty() or f.meal.stage=="送来": break
				await physics_frame
			for i in 60*30:
				if f.meal.is_empty() or f.meal.w and f.crew.far(f.meal.w.at,f.here())<2.0: break
				await physics_frame
			if f.meal: aim(f.crew.to_global(f.meal.w.at+Vector3.UP*1.1))
			await frames(4)
			await shot(title,6)
		return
	p.global_position = f.post.to_global(Vector3(0,0.3,5))
	await frames(20)
	if title=="地图":
		ui.atlas.show()
		ui.atlas.queue_redraw()
		await shot(title)
		ui.atlas.hide()
		return
	ui.phone.open()
	if title!="首页": ui.phone.press(ui.phone._slot(10 if title=="网购页" else 11))
	await shot(title)
	ui.phone.press(10)
	ui.phone.close()
