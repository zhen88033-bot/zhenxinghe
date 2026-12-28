extends SceneTree
## 供货看板同机位实际渲染。可用改前工程 --path 调用本脚本。
const Hall := preload("res://脚本/厂房内景.gd")
const Supply := preload("res://脚本/供货链账.gd")
func _initialize() -> void: run.call_deferred()
func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui = current_scene.get_node("界面")
	var p: Player = ui.player
	var travel: Travel = ui.travel
	ui.day_night.running = false
	ui.day_night.date = DayNight.day_of(2026,9,14)
	ui.day_night.hour = 10.5
	ui.day_night.climate = Vector4.ZERO
	travel.arrange(true)
	p.life.data.enabled = false
	var unit = travel.city.units.filter(func(u): return u.name=="水岸乳品厂")[0]
	var at := Vector3(16.1,1.97,-22.95)
	var aim := Vector3(16.1,1.7,-25.83)
	p.set_flying(false)
	p.global_position = unit.to_global(at)-Vector3.UP*p._cam_y
	unit.finish_now()
	unit.post.reset()
	unit.orders.reset()
	unit.orders.chat = 999.0
	for w in unit.crew.crew: w.chat = 999.0
	var c = unit.crew
	c.raw=12
	c.wip=3
	c.passed=3
	c.boxes=4
	c.delivered=8
	c.player_delivered=2
	c.rejected=1
	unit.stack=2
	if "commercial" in c:
		# 测试夹具先正式签收来料；设置现存实际生产阶段与已入仓结果，供看板读取同一数据。
		var now: int = ui.day_night.date*24+10
		Supply.deposit(p.life,"c1","milk_raw",216,"screenshot-received",now)
		c.commercial.wip=2
		c.commercial.passed=3
		c.commercial.boxes=3
		c.commercial.stack=2
		Supply.convert(p.life,"c1","milk_raw",96,"milk_box",8,"screenshot-staged",now)
	unit._refresh()
	for i in 80:
		p.velocity=Vector3.ZERO
		p.global_position=unit.to_global(at)-Vector3.UP*p._cam_y
		await physics_frame
	var v: Vector3 = (unit.to_global(aim)-p.eye()).normalized()
	p.look_to(atan2(-v.x,-v.z),asin(v.y))
	for i in 12:
		p.velocity=Vector3.ZERO
		p.global_position=unit.to_global(at)-Vector3.UP*p._cam_y
		await RenderingServer.frame_post_draw
	var args := OS.get_cmdline_user_args()
	var out := args[0] if not args.is_empty() else "res://.godot/制造供货实拍.png"
	var result:=root.get_texture().get_image().save_png(out)
	print("制造供货实拍 ",out," result ",result)
	if args.size()>1 and "_farm_supply" in unit and unit._farm_supply:
		var farm_api: Variant = preload("res://脚本/农场账.gd")
		var now: int = ui.day_night.date*24+10
		Supply.deposit(p.life,"farm_milk","milk_raw",84,"screenshot-milk-source",now-4)
		var id := Supply.reserve(p.life,"milk_raw",84,"screenshot-milk-truck",now-4)
		Supply.loaded(p.life,id)
		Supply.depart(p.life,id,now-4,now-3)
		Supply.arrive(p.life,id,"c1",now-3,true)
		farm_api.book(p.life).milk.runs.append([float(now-3),84.0,0,id])
		at = Vector3(29.5,2.5,-37)
		aim = Vector3(24.0,1.2,-32.1)
		p.global_position = unit.to_global(at)-Vector3.UP*p._cam_y
		for tick in 600:
			p.velocity=Vector3.ZERO
			p.global_position=unit.to_global(at)-Vector3.UP*p._cam_y
			await physics_frame
			if unit._milk_phase==1 and unit._milk_wait>1.0: break
		v = (unit.to_global(aim)-p.eye()).normalized()
		p.look_to(atan2(-v.x,-v.z),asin(v.y))
		for i in 12:
			p.velocity=Vector3.ZERO
			p.global_position=unit.to_global(at)-Vector3.UP*p._cam_y
			await RenderingServer.frame_post_draw
		if not unit._milk_hose.visible or unit._milk_phase!=1:
			print("未进入工友实际接奶阶段")
			quit(1)
			return
		var npc_result:=root.get_texture().get_image().save_png(args[1])
		print("工友现场接奶实拍 ",args[1]," result ",npc_result)
		if npc_result!=OK: result=npc_result
	quit(0 if result==OK else 1)
